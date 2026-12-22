# /// script
# requires-python = ">=3.14"
# ///
"""collect-utterances.py 회귀 테스트. 임시 폴더의 가짜 로그만 쓴다."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unicodedata
import unittest
from compression import zstd
from datetime import datetime, timedelta, timezone
from pathlib import Path

SCRIPT = Path(__file__).with_name("collect-utterances.py")
TOKEN = "ghp_" + "a1B2" * 9
NOW = datetime.now(timezone.utc)


def ago(days, minutes=0):
    time = NOW - timedelta(days=days) + timedelta(minutes=minutes)
    return time.strftime("%Y-%m-%dT%H:%M:%S.000Z")


def claude(key, time, text, cwd="/w/repo"):
    return {"type": "user", "uuid": key, "timestamp": time, "cwd": cwd, "sessionId": "s",
            "origin": {"kind": "human"}, "message": {"content": text}}


def codex(session, messages, cwd="/w/a", **meta):
    first = {"id": session, "cwd": cwd, "source": "vscode", **meta}
    return [{"type": "session_meta", "payload": first}] + [
        {"type": "response_item", "timestamp": time, "payload": {
            "type": "message", "role": "user", "content": [{"type": "input_text", "text": text}]}}
        for time, text in messages
    ]


class CollectTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        (self.root / "tools").mkdir()
        shutil.copy(SCRIPT, self.root / "tools")
        self.claude = self.root / "claude" / "projects" / "p"
        self.codex = self.root / "codex" / "sessions" / "2026"
        self.claude.mkdir(parents=True)
        self.codex.mkdir(parents=True)
        self.data = self.root / ".local" / "agent-history"

    def run_tool(self, *args, code=0):
        env = os.environ | {"CLAUDE_CONFIG_DIR": str(self.root / "claude"),
                            "CODEX_HOME": str(self.root / "codex"), "PYTHONUTF8": "1"}
        done = subprocess.run([sys.executable, self.root / "tools" / SCRIPT.name, *args],
                              env=env, capture_output=True, encoding="utf-8")
        self.assertEqual(done.returncode, code, done.stderr)
        return done.stdout + done.stderr

    def write(self, path, rows):
        text = "\n".join(json.dumps(row) for row in rows)
        with (zstd.open if path.suffix == ".zst" else open)(path, "wt", encoding="utf-8") as out:
            out.write(text)

    def collect(self):
        self.run_tool()
        (path,) = self.data.glob("*.jsonl")
        return [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines()]

    def review(self, *args):
        self.run_tool("--review", *args)
        return "".join(p.read_text(encoding="utf-8") for p in sorted(self.data.glob("review/*.txt")))

    def test_same_request_to_many_projects_is_kept_but_fork_copy_is_not(self):
        user = {"thread_source": "user"}
        self.write(self.codex / "rollout-a.jsonl.zst", codex("A", [(ago(3), "공통 요청")], **user))
        self.write(self.codex / "rollout-b.jsonl",
                   codex("B", [(ago(3, 1), "공통 요청")], cwd="/w/b", **user))
        self.write(self.codex / "rollout-c.jsonl", codex(
            "C", [(ago(3, 2), "공통 요청"), (ago(3, 3), "분기 뒤")], forked_from_id="A", **user))
        self.assertEqual([r["user"] for r in self.collect()], ["공통 요청", "공통 요청", "분기 뒤"])
        self.assertIn("2회 | 프로젝트 2곳\n공통 요청", self.review())

    def test_codex_session_kinds(self):
        self.write(self.codex / "rollout-old.jsonl", codex("O", [(ago(3), "옛 형식")]))
        self.write(self.codex / "rollout-sub.jsonl",
                   codex("S", [(ago(3), "하위")], thread_source="subagent"))
        self.write(self.codex / "rollout-oldsub.jsonl",
                   codex("T", [(ago(3), "옛 하위")], source={"subagent": "review"}))
        self.assertEqual([r["user"] for r in self.collect()], ["옛 형식"])

    def test_text_is_cleaned_and_secrets_never_survive_shortening(self):
        answer = {"type": "assistant", "message": {"content": [
            {"type": "text", "text": "가" * 490 + TOKEN + "나" * 3000}]}}
        paste = f"<pasted_content>{'b' * 190}{TOKEN}</pasted_content>"
        self.write(self.claude / "s.jsonl", [
            claude("1", ago(3), unicodedata.normalize("NFD", "한글 요청")), answer,
            claude("2", ago(3, 1), "이거 봐줘 " + paste),
            claude("3", ago(3, 2), f"<pasted_content>{'요청문' * 200}</pasted_content>"),
            claude("4", ago(3, 3), "<bash-input>ls</bash-input><bash-stdout>x</bash-stdout>"),
            claude("5", ago(3, 4), "The app was quit while you were working. Please continue."),
        ])
        rows = self.collect()
        self.assertNotIn("ghp_", json.dumps(rows))
        self.assertEqual(rows[0]["user"], "한글 요청")
        self.assertIn("요청문" * 200, rows[2]["user"])
        self.assertEqual([r["user"] for r in rows[3:]], ["! ls"])

    def test_worktree_and_subfolder_belong_to_the_project(self):
        tree = "/w/repo/.claude/worktrees/x-1"
        self.write(self.claude / "s.jsonl",
                   [claude("1", ago(3), "하나", tree), claude("2", ago(3, 1), "둘", tree + "/src")])
        self.collect()
        self.assertEqual(self.review().count("| repo |"), 2)

    def test_history_survives_deleted_and_archived_logs(self):
        self.write(self.claude / "s.jsonl", [claude("1", ago(3), "지워질 로그")])
        log = self.codex / "rollout-a.jsonl"
        self.write(log, codex("A", [(ago(2), "보관될 로그")], thread_source="user"))
        before = [r["user"] for r in self.collect()]
        (self.claude / "s.jsonl").unlink()
        archive = self.root / "codex" / "archived_sessions"
        archive.mkdir()
        log.rename(archive / log.name)
        self.assertEqual([r["user"] for r in self.collect()], before)

    def test_review_leaves_no_gap_after_done(self):
        rows = [claude("1", ago(100), "아주 오래전"), claude("2", ago(60), "분석함"),
                claude("3", ago(45), "쉬는 동안"), claude("4", ago(1), "최근")]
        self.write(self.claude / "s.jsonl", rows)
        name = self.collect() and next(self.data.glob("*.jsonl")).name
        first = self.review()
        self.assertNotIn("쉬는 동안", first)  # 처음에는 최근 30일만
        state = self.data / "analyzed.json"
        state.write_text(json.dumps({name: rows[1]["timestamp"]}), encoding="utf-8")
        text = self.review()
        self.assertIn("쉬는 동안", text)
        self.assertNotIn("분석함", text)
        self.run_tool("--done")
        self.assertEqual(self.review(), "")
        finished = state.read_text(encoding="utf-8")
        self.assertIn("아주 오래전", self.review("--since", "all"))
        (self.data / "review" / "pending.json").write_text(
            json.dumps({name: rows[0]["timestamp"]}), encoding="utf-8")
        self.run_tool("--done")  # 완료 시점은 뒤로 가지 않는다
        self.assertEqual(state.read_text(encoding="utf-8"), finished)

    def test_since_uses_local_midnight(self):
        midnight = (datetime.now().astimezone() - timedelta(days=5)).replace(
            hour=0, minute=0, second=0, microsecond=0)
        stamp = lambda t: t.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")
        self.write(self.claude / "s.jsonl", [
            claude("1", stamp(midnight - timedelta(minutes=1)), "전날"),
            claude("2", stamp(midnight + timedelta(minutes=1)), "당일")])
        self.collect()
        day = midnight.date().isoformat()
        text = self.review("--since", day)
        self.assertNotIn("전날", text)
        self.assertIn(f"{day} | repo | 1회\n당일", text)

    def test_bad_pattern_is_explained(self):
        self.assertIn("정규식을 확인하세요", self.run_tool("--count", "(", code=1))


if __name__ == "__main__":
    unittest.main()
