---
name: setup-machine
description: Check or update global instructions on this computer (Claude ~/.claude/CLAUDE.md, Codex ~/.codex/AGENTS.md). Compare with the latest instructions in ysm-skills on GitHub from any folder and apply with approval. 새 컴퓨터 전역 지침 설치, 전역 지침 점검·갱신·업데이트.
---

# setup-machine

이 컴퓨터의 에이전트 전역 지침에서 `ysm-global` 구역을 점검하고, 승인받아 갱신한다.

## 1. 정본 받기

설치된 플러그인 사본은 낡았을 수 있으므로 플러그인 경로를 쓰지 않고, 항상 GitHub의 최신본을 임시 폴더로 받는다.

```sh
src="$(mktemp -d)/ysm-skills"
gh repo clone yimsemin/ysm-skills "$src" -- --depth 1 -q 2>/dev/null \
  || git clone --depth 1 -q https://github.com/yimsemin/ysm-skills "$src"
```

같은 셸에서 이어서 실행하거나 복제 경로를 기록해 후속 호출에 사용한다. 정본을 받지 못하면 원인을 보고하고 멈춘다.

## 2. 점검

Windows 개발 도구도 함께 점검해 달라는 요청이 있으면 정본의 `docs/windows-machine-check.md`를 읽고 별도로 점검한다.

```sh
sh "$src/global/apply-global.sh" --check
```

`CURRENT`는 최신, `NOAPP`는 해당 앱의 지침 폴더가 없는 상태다. 둘 다 건너뛴다. `INVALID`가 나오면 원인을 보고하고 적용을 중단한다.

## 3. 사용자에게 묻는다

`MISSING`, `OLD`, `UNMARKED`가 있으면 `sh "$src/global/apply-global.sh" --diff`를 실행한다. 변경 내용과 경로를 요약하고 적용 여부를 묻는다.

## 4. 적용

승인하면 `sh "$src/global/apply-global.sh" --apply`를 실행한다. 기존 파일은 `.bak-시각`으로 백업된다.

`UNMARKED`였던 파일은 새 구역 아래에 사용자 지침이 남는다. 새 구역과 겹치는 사용자 지침이 있으면 보고한다.

## 5. 보고

`--check`를 다시 실행해 결과를 확인하고, 바뀐 파일, 백업 위치, 건너뛴 항목을 보고한다.
