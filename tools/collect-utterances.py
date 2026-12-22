# /// script
# requires-python = ">=3.14"
# ///
"""Claude Code·Codex 로컬 기록에서 내 발언과 직전 답변만 모은다.

결과는 저장소의 .local/agent-history/(Git 추적 제외)에 둔다.
  <컴퓨터명>.jsonl  그 컴퓨터에서 모은 기록. 원본 로그가 있는 세션은 새로 만들고,
                    원본이 지워진 세션은 이전에 모은 기록을 남긴다.
다른 컴퓨터의 파일은 이 폴더에 복사해 두면 된다.

  (인자 없음)  이 컴퓨터의 기록을 모은다.
  --review     마지막 분석 이후의 발언을 읽기 좋은 크기의 review/*.txt로 나눠 쓴다.
               분석한 적이 없는 컴퓨터의 기록은 최근 30일만 쓴다.
  --count 식…  정규식마다 발언·세션·프로젝트 수를 센다(기본은 전체 기간).
  --since 날짜 --review·--count의 시작일(이 컴퓨터 시간대의 YYYY-MM-DD 또는 all).
               --review에 쓰면 분석을 마친 발언도 다시 포함한다.
  --done       마지막 --review 범위를 분석 완료로 기록한다(analyzed.json).

원본 로그는 읽기만 한다. 비밀값 가리기는 흔한 형식만 처리하므로 공유 전에 확인한다.
"""
import argparse
import hashlib
import json
import os
import platform
import re
import subprocess
import unicodedata
from compression import zstd
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

HOME = Path.home()
CLAUDE_DIR = Path(os.environ.get("CLAUDE_CONFIG_DIR") or HOME / ".claude")
CODEX_DIR = Path(os.environ.get("CODEX_HOME") or HOME / ".codex")
OUT_DIR = Path(__file__).resolve().parent.parent / ".local" / "agent-history"

ANSWER_HEAD, ANSWER_TAIL = 500, 1500
CHUNK_CHARS = 20_000  # 에이전트가 한 번에 잘림 없이 읽는 크기
ENTRY_CHARS = 4_000  # 로그를 통째로 붙여 넣은 발언이 파일 하나를 차지하지 않게 한다
REVIEW_DAYS = 30
LONG_CHARS = 1_000  # 이보다 길면 에이전트가 쓴 지시문을 붙여 넣었을 수 있어 표시한다

SECRET = re.compile(
    r"sk-[A-Za-z0-9_-]{20,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_\w{20,}"
    r"|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{30,}|xox[abprs]-[A-Za-z0-9-]{10,}"
    r"|eyJ[\w-]{10,}\.[\w-]{10,}\.[\w-]{10,}"
    r"|-----BEGIN [A-Z ]*PRIVATE KEY-----.*?-----END [A-Z ]*PRIVATE KEY-----",
    re.S,
)
REMINDER = re.compile(r"<system-reminder[^>]*>.*?</system-reminder[^>]*>", re.S)
PASTED = re.compile(r"<pasted_content[^>]*>(.*?)</pasted_content[^>]*>", re.S)

# 사용자 자리에 기록되지만 앱이나 에이전트가 넣은 글
INJECTED = (
    "<task-notification", "<local-command", "<command-message", "<scheduled-task",
    "<environment_context", "<recommended_plugins", "<heartbeat", "<image",
    "</image", "<turn_aborted", "<external_codex_apps", "<in-app-browser-context",
    "# AGENTS.md instructions", "[Request interrupted", "[From ", "[User did not answer",
    "<side-sessions-event", "<cross-session-message",
    "Background (from the session that started this one):",
    "Task (from the session that started this one):",
    "Side conversation boundary.", "The app was quit while you were working.",
    "<create-pr-command",
)


def machine_name():
    # macOS의 호스트 이름은 연결한 네트워크에 따라 바뀌어 파일이 나뉠 수 있다.
    if platform.system() == "Darwin":
        found = subprocess.run(
            ["scutil", "--get", "LocalHostName"], capture_output=True, text=True, check=False
        ).stdout.strip()
        if found:
            return found
    return platform.node()


MACHINE = machine_name()


def tidy(text):
    """macOS가 자모로 풀어 쓴 한글을 합치고, 줄이기 전에 비밀값을 가린다."""
    return SECRET.sub("[비밀값]", unicodedata.normalize("NFC", text or ""))


def read_jsonl(path):
    opener = zstd.open if path.suffix == ".zst" else open
    with opener(path, "rt", encoding="utf-8", errors="replace") as lines:
        for line in lines:
            try:
                yield json.loads(line)
            except json.JSONDecodeError:
                continue


def shorten_paste(match):
    body = match.group(1).strip()
    return f"[붙여넣은 내용 {len(body)}자: {body[:200]}]"


def clean_user(text):
    text = REMINDER.sub("", tidy(text)).replace("&#x20;", " ").strip()
    if text.startswith("<command-name>"):  # 직접 입력한 슬래시 명령
        name = re.search(r"<command-name>(.*?)</command-name>", text, re.S)
        args = re.search(r"<command-args>(.*?)</command-args>", text, re.S)
        return " ".join(m.group(1).strip() for m in (name, args) if m).strip()
    if text.startswith("<bash-input>"):  # 앱에서 직접 실행한 셸 명령. 출력은 뺀다.
        return "! " + text.removeprefix("<bash-input>").split("</bash-input>", 1)[0].strip()
    # Codex가 첨부·브라우저 정보를 앞에 붙인 경우 요청 부분만 남긴다.
    if text.startswith(("# Files ", "# In app browser", "<in-app-browser-context")):
        parts = re.split(r"^## My request(?: for Codex)?:\s*$", text, maxsplit=1, flags=re.M)
        text = parts[1].strip() if len(parts) == 2 else ""
    if text.startswith(INJECTED):
        return ""
    if text.startswith("PLEASE IMPLEMENT THIS PLAN:"):  # 본문은 에이전트가 쓴 계획
        return "PLEASE IMPLEMENT THIS PLAN: [계획 본문 생략]"
    whole = PASTED.fullmatch(text)
    if whole and "<pasted_content" not in whole.group(1):  # 써 둔 요청문만 붙여 넣은 경우
        return f"[붙여넣은 내용]\n{whole.group(1).strip()}"
    return PASTED.sub(shorten_paste, text).strip()


def shorten(text, head, tail):
    if len(text) <= head + tail:
        return text
    return f"{text[:head]}\n[... {len(text) - head - tail}자 생략 ...]\n{text[-tail:]}"


def record(agent, key, o, project, session, path, kind, user, answer):
    return {
        "id": f"{agent}:{key}",
        "time": o.get("timestamp", ""),
        "agent": agent,
        "machine": MACHINE,
        "project": unicodedata.normalize("NFC", project),
        "session": session,
        "source": str(path),
        "kind": kind,
        "previous_answer": shorten(tidy(answer), ANSWER_HEAD, ANSWER_TAIL),
        "user": user,
    }


def blocks(content):
    if isinstance(content, str):
        return [{"type": "text", "text": content}]
    return content or []


def claude_utterances(o):
    """기록 한 줄에서 (종류, 발언, 질문) 목록을 꺼낸다."""
    attachment = o.get("attachment") or {}
    if attachment.get("type") == "queued_command":  # 작업 중에 보낸 메시지
        if (attachment.get("origin") or {}).get("kind") == "human":
            prompt = attachment.get("prompt")
            text = "\n".join(b.get("text", "") for b in blocks(prompt))
            yield "message", clean_user(text), None
        return
    if o.get("type") != "user" or o.get("isMeta") or o.get("isCompactSummary"):
        return
    content = blocks((o.get("message") or {}).get("content"))
    results = [b for b in content if b.get("type") == "tool_result"]
    if results:
        answered = o.get("toolUseResult")
        if isinstance(answered, dict) and isinstance(answered.get("answers"), dict):
            for question, reply in answered["answers"].items():
                yield "question_answer", clean_user(str(reply)), question
        for b in results:  # 도구 실행을 거절하며 남긴 말
            body = str(b.get("content", ""))
            if body.startswith("The user doesn't want to proceed") and "the user said:\n" in body:
                said = body.split("the user said:\n", 1)[1].split("\n\nNote:", 1)[0]
                yield "rejection", clean_user(said), None
        return
    if (o.get("origin") or {}).get("kind") not in (None, "human"):
        return
    if o.get("promptSource") == "system" or o.get("entrypoint") == "sdk-cli":
        return
    text = "\n".join(b.get("text", "") for b in content if b.get("type") == "text")
    yield "message", clean_user(text), None


def claude_logs():
    return sorted(CLAUDE_DIR.glob("projects/*/*.jsonl"))  # 하위 에이전트 폴더 제외


def collect_claude():
    for path in claude_logs():
        answer = project = ""
        for o in read_jsonl(path):
            # 작업 중에 하위 폴더로 옮겨 가도 세션을 시작한 폴더를 프로젝트로 본다.
            project = project or o.get("cwd") or ""
            if o.get("isSidechain"):
                continue
            if o.get("type") == "assistant":
                for b in blocks((o.get("message") or {}).get("content")):
                    if b.get("type") == "text" and b.get("text", "").strip():
                        answer = b["text"].strip()
                continue
            for index, (kind, user, question) in enumerate(claude_utterances(o)):
                if user:
                    yield record(
                        "claude", f"{o.get('uuid')}:{index}", o, project,
                        o.get("sessionId", path.stem), path, kind, user, question or answer,
                    )


def codex_utterances(text):
    text = (text or "").strip()
    if text.startswith("<send_user_message_question_reply>"):
        body = text.split(">", 1)[1].rsplit("</", 1)[0]
        try:
            for item in json.loads(body):
                yield "question_answer", clean_user(str(item.get("answer", ""))), item.get("question")
        except (json.JSONDecodeError, AttributeError):
            return
        return
    yield "message", clean_user(text), None


def codex_logs():
    return sorted(CODEX_DIR.glob("*sessions/**/rollout-*.jsonl*"))


def codex_parents():
    """분기한 세션이 어느 세션에서 갈라졌는지 모은다."""
    parents = {}
    for path in codex_logs():
        first = next(read_jsonl(path), {})
        meta = first.get("payload") or {}
        if first.get("type") == "session_meta" and meta.get("forked_from_id"):
            parents[meta.get("id")] = meta["forked_from_id"]
    return parents


def is_codex_user_session(meta):
    # thread_source가 없는 기록은 source로 구분한다. 하위 에이전트는 문자열이 아니다.
    if meta.get("thread_source") is None:
        return isinstance(meta.get("source"), str)
    return meta["thread_source"] == "user"


def collect_codex():
    parents = codex_parents()
    for path in codex_logs():
        meta, answer = None, ""
        for o in read_jsonl(path):
            payload = o.get("payload") or {}
            if o.get("type") == "session_meta" and meta is None:
                meta = payload
                if not is_codex_user_session(meta):  # 하위 에이전트·자동 검토 세션
                    break
                root, visited = meta.get("id", path.stem), set()
                while root in parents and root not in visited:
                    visited.add(root)
                    root = parents[root]
                continue
            if meta is None or o.get("type") != "response_item" or payload.get("type") != "message":
                continue
            content = payload.get("content") or []
            if payload.get("role") == "assistant":
                text = "\n".join(b.get("text", "") for b in content).strip()
                answer = text or answer
            elif payload.get("role") == "user":
                for b in content:
                    if b.get("type") != "input_text":
                        continue
                    for kind, user, question in codex_utterances(b.get("text")):
                        if not user:
                            continue
                        before = question or answer
                        # 분기한 세션에 복사된 대화는 한 번만 남기고, 여러 프로젝트에
                        # 따로 보낸 같은 요청은 모두 남긴다.
                        key = hashlib.sha1(f"{root}\0{user}\0{before}".encode()).hexdigest()
                        yield record(
                            "codex", key, o, meta.get("cwd", ""),
                            meta.get("id", path.stem), path, kind, user, before,
                        )


def merge(records, into):
    for r in records:
        old = into.get(r["id"])
        if old is None or r["time"] < old["time"]:
            into[r["id"]] = r


def write(path, records):
    rows = sorted(records.values(), key=lambda r: (r["time"], r["id"]))
    temp = path.with_suffix(".tmp")
    with temp.open("w", encoding="utf-8", newline="\n") as out:
        for r in rows:
            out.write(json.dumps(r, ensure_ascii=False) + "\n")
    temp.replace(path)
    print(f"{path.name}: {len(rows)}건, {path.stat().st_size / 1024 / 1024:.1f}MB")


def log_name(source):
    """Codex가 로그를 보관 폴더로 옮기거나 압축해도 같은 이름을 돌려준다."""
    return re.split(r"[\\/]", str(source))[-1].removesuffix(".zst")


def collect():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    ignore = OUT_DIR.parent / ".gitignore"
    if not ignore.exists():
        ignore.write_text("*\n", encoding="utf-8")

    mine = OUT_DIR / f"{MACHINE}.jsonl"
    records = {}
    if mine.exists():
        available = {log_name(path) for path in [*claude_logs(), *codex_logs()]}
        merge((r for r in read_jsonl(mine) if log_name(r["source"]) not in available), records)
    merge(collect_claude(), records)
    merge(collect_codex(), records)
    write(mine, records)


def load_json(path):
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}


def all_records():
    """모든 컴퓨터의 기록을 중복 없이 (파일명, 줄번호, 기록)으로 돌려준다."""
    seen = set()
    for path in sorted(OUT_DIR.glob("*.jsonl")):
        for number, r in enumerate(read_jsonl(path), 1):
            if r["id"] not in seen:
                seen.add(r["id"])
                yield path.name, number, r


def project_name(r):
    folder = re.split(r"[\\/]\.claude[\\/]worktrees[\\/]", r["project"])[0]
    return re.split(r"[\\/]", folder.rstrip("\\/"))[-1]


def utc_start(day):
    """기록 시각(UTC)과 비교할 수 있게 이 컴퓨터 시간대의 0시를 UTC로 바꾼다."""
    if not day:
        return ""
    return datetime.fromisoformat(day).astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")


def local_day(time):
    return datetime.fromisoformat(time).astimezone().date().isoformat() if time else ""


def review(since, again):
    """분석할 발언을 모은다. 같은 발언은 횟수를 붙여 한 번만 쓴다."""
    done = {} if again else load_json(OUT_DIR / "analyzed.json")
    start = utc_start(since)
    count, pending, groups = 0, {}, {}
    for name, number, r in all_records():
        # 분석한 적이 있으면 시작일과 관계없이 그 뒤를 모두 읽어 빠지는 기간이 없게 한다.
        if r["time"] <= done[name] if name in done else r["time"] < start:
            continue
        count += 1
        pending[name] = max(r["time"], pending.get(name, ""))
        # 선택지 답은 질문이 있어야 뜻을 알 수 있다.
        question = r["previous_answer"] if r["kind"] == "question_answer" else ""
        group = groups.setdefault((question, r["user"]), {"count": 0, "projects": set()})
        group["count"] += 1
        group["projects"].add(project_name(r))
        if r["time"] >= group.get("time", ""):  # 가장 최근 사례를 남긴다.
            group.update(time=r["time"], ref=f"{name}:{number}", project=project_name(r))

    out = OUT_DIR / "review"
    out.mkdir(parents=True, exist_ok=True)
    for old in [*out.glob("*.txt"), *out.glob("notes.md")]:  # 이전 범위의 파일과 메모
        old.unlink()
    chunks, size = [[]], 0
    for (question, user), g in sorted(groups.items(), key=lambda item: item[1]["time"]):
        head = f"## {g['ref']} | {local_day(g['time'])} | {g['project']} | {g['count']}회"
        if len(g["projects"]) > 1:
            head += f" | 프로젝트 {len(g['projects'])}곳"
        if len(user) >= LONG_CHARS:
            head += f" | 긴 글 {len(user):,}자(작성자 확인)"
        user = shorten(user, ENTRY_CHARS // 2, ENTRY_CHARS // 2)
        body = f"질문: {question[:300]}\n답: {user}" if question else user
        entry = f"{head}\n{body}\n\n"
        if chunks[-1] and size + len(entry) > CHUNK_CHARS:
            chunks.append([])
            size = 0
        chunks[-1].append(entry)
        size += len(entry)
    if groups:
        for index, chunk in enumerate(chunks, 1):
            (out / f"{index:03}.txt").write_text("".join(chunk), encoding="utf-8")
    (out / "pending.json").write_text(json.dumps(pending), encoding="utf-8")
    total = sum(len(entry) for chunk in chunks for entry in chunk)
    scope = f"{since or '전체 기간'}부터 발언" if again else "분석 전 발언"
    print(f"{scope} {count}건(서로 다른 발언 {len(groups)}개), "
          f"파일 {len(chunks) if groups else 0}개, {total:,}자: {out}")


def count_matches(patterns, since):
    try:
        for pattern in patterns:
            re.compile(pattern)
    except re.PatternError as error:
        raise SystemExit(f"정규식을 확인하세요: {error.pattern} ({error})") from None
    start = utc_start(since)
    records = [r for _, _, r in all_records() if r["time"] >= start]
    print(f"{since or '전체 기간'}부터 {len(records)}건에서 센 값(발언 / 세션 / 프로젝트)")
    for pattern in patterns:
        found = [r for r in records if re.search(pattern, r["user"])]
        print(f"{pattern}: {len(found)} / {len({r['session'] for r in found})}"
              f" / {len({project_name(r) for r in found})}")


def mark_done():
    pending = load_json(OUT_DIR / "review" / "pending.json")
    if not pending:
        raise SystemExit("기록할 범위가 없습니다. 먼저 --review를 실행하세요.")
    state = OUT_DIR / "analyzed.json"
    done = load_json(state)
    for name, time in pending.items():  # 옛 기간을 다시 봐도 완료 시점은 뒤로 가지 않는다.
        done[name] = max(time, done.get(name, ""))
    state.write_text(json.dumps(done, indent=2), encoding="utf-8")
    print(f"분석 완료로 기록했습니다: {state}")


def main():
    parser = argparse.ArgumentParser(description="내 발언 기록 수집·분석 준비")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--review", action="store_true", help="분석 전 발언을 나눠 쓴다")
    mode.add_argument("--count", nargs="+", metavar="정규식", help="발언·세션·프로젝트 수를 센다")
    mode.add_argument("--done", action="store_true", help="마지막 분석 범위를 완료로 기록한다")
    parser.add_argument("--since", help="시작일 YYYY-MM-DD 또는 all")
    args = parser.parse_args()
    if args.since and not (args.review or args.count):
        parser.error("--since는 --review나 --count와 함께 씁니다")
    since = "" if args.since == "all" else args.since
    if since:
        try:
            date.fromisoformat(since)
        except ValueError:
            parser.error("--since는 YYYY-MM-DD 또는 all이어야 합니다")
    if args.review:
        again = since is not None
        if since is None:
            since = (date.today() - timedelta(days=REVIEW_DAYS)).isoformat()
        review(since, again)
    elif args.count:
        count_matches(args.count, since or "")
    elif args.done:
        mark_done()
    else:
        collect()


if __name__ == "__main__":
    main()
