---
name: setup-machine
description: Check and install the ysm global instructions (Claude ~/.claude/CLAUDE.md, Codex ~/.codex/AGENTS.md) on this computer with user approval. Works from any folder and checks against the latest ysm-skills on GitHub. Use to set up instructions on a new computer or check and update existing global instructions. 새 컴퓨터 전역 지침 설치, 전역 지침 점검·갱신·업데이트.
---

# setup-machine

개인의 소통·판단·프로젝트 작업 기준을 이 컴퓨터에서 사용하는 에이전트에 적용한다. 어느 폴더에서나 전역 지침의 `ysm-global` 구역을 점검하고 사용자 승인 후 갱신할 수 있다. 적용 범위는 전역 지침 파일과 그 백업이다.

## 1. 정본 받기

설치된 플러그인 사본은 낡았을 수 있으므로 플러그인 경로를 쓰지 않고, 항상 GitHub의 최신본을 임시 폴더로 받는다.

```sh
src="$(mktemp -d)/ysm-skills"
gh repo clone yimsemin/ysm-skills "$src" -- --depth 1 -q 2>/dev/null \
  || git clone --depth 1 -q https://github.com/yimsemin/ysm-skills "$src"
```

셸 변수는 명령 호출 사이에 유지되지 않는다. 위 블록과 `$src`를 쓰는 명령은 한 번의 실행으로 묶거나, 출력한 경로를 이후 명령에 직접 적는다. 받지 못하면(네트워크·권한) 그 사실을 알리고 멈춘다.

## 2. 점검

```sh
sh "$src/global/apply-global.sh" --check
```

| 상태 | 뜻 | 처리 |
|---|---|---|
| `CURRENT` | 최신 | 해당 파일 유지 |
| `MISSING` | 파일 없음 | 3단계 |
| `OLD` | 구역이 낡음 | 3단계 |
| `UNMARKED` | 사용자 줄만 있고 구역 없음 | 3단계 |
| `INVALID` | 지침 마커 오류 또는 지침·설정 파일이 같은 파일을 가리킴 | 해당 파일을 보고하고 갱신을 멈춘다 |
| `NOAPP` | 그 에이전트 폴더가 없음 | 해당 파일 건너뜀 |

갱신할 파일이 있으면 3단계로 간다. 모든 대상이 최신이면 그 사실을 알린다.

## 3. 사용자에게 묻는다

`sh "$src/global/apply-global.sh" --diff`로 바뀔 내용을 파일별 한 줄로 요약하고, 전역 파일을 바꾼다는 사실과 경로를 밝혀 "적용 / 건너뛰기"를 묻는다.

## 4. 적용

승인하면 `sh "$src/global/apply-global.sh" --apply`를 실행한다. 기존 파일은 `.bak-시각`으로 백업된다.

`UNMARKED`였던 파일은 새 구역 아래에 사용자 지침이 남는다. 새 구역과 겹치는 사용자 지침이 있으면 보고한다.

## 5. 보고

`--check`를 다시 실행해 결과를 확인하고, 바뀐 파일, 백업 위치, 건너뛴 항목을 보고한다.
