---
name: setup-machine
description: Check or update global instructions on this computer (Claude ~/.claude/CLAUDE.md, Codex ~/.codex/AGENTS.md), protect shared (organization) repositories from risky pushes, choose the global Git commit email (GitHub noreply or not), check Claude Code attribution and auto mode settings, and review Codex desktop Git settings on macOS. Audit Windows development tools against the global tool standard. 새 컴퓨터 전역 지침 설치·갱신, 조직 등 함께 쓰는 저장소의 푸시 보호, 전역 커밋 이메일(noreply) 선택, Claude Code 커밋·PR AI 표식(attribution) 점검, macOS Codex Git 설정, Windows 전역 개발 도구·의존성 점검.
---

# setup-machine

이 컴퓨터의 Windows 전역 개발 도구를 점검하거나, 에이전트 전역 지침의 `ysm-global` 구역, 함께 쓰는 저장소 보호, 전역 커밋 이메일, Claude Code·Codex 설정을 점검하고 승인받아 갱신한다.

## 1. 정본 받기

설치된 플러그인 사본은 낡았을 수 있으므로 플러그인 경로를 쓰지 않고, 항상 GitHub의 최신본을 임시 폴더로 받는다.

```sh
src="$(mktemp -d)/ysm-skills"
gh repo clone yimsemin/ysm-skills "$src" -- --depth 1 -q 2>/dev/null \
  || git clone --depth 1 -q https://github.com/yimsemin/ysm-skills "$src"
```

같은 셸에서 이어서 실행하거나 복제 경로를 기록해 후속 호출에 사용한다. 정본을 받지 못하면 원인을 보고하고 멈춘다.

## 2. 점검

Windows 전역 개발 도구나 의존성 점검은 정본의 `docs/windows-machine-check.md` 기준으로 현재 상태와 차이, 조치 필요 여부를 보고한다. Node.js는 `mise`, Python은 `uv`가 실제로 선택하는지 확인한다. 설정 변경까지 요청받았으면 해당 가이드에 따라 승인된 범위를 적용하고 실제 명령을 다시 확인한다. 개발 도구만 요청받았으면 전역 지침과 별개로 결과를 보고한다.

전역 지침 점검을 요청받았으면 다음을 실행한다.

```sh
sh "$src/global/apply-global.sh" --check
sh "$src/global/apply-push-guard.sh" --check
```

`CURRENT`는 최신, `NOAPP`는 해당 앱의 지침 폴더가 없는 상태다. 둘 다 건너뛴다. Codex 2번째 계정 폴더(`~/.codex-second`)가 있으면 그 `AGENTS.md`도 함께 점검한다. `INVALID`가 나오면 원인을 보고하고 적용을 중단한다.

두 번째 명령은 함께 쓰는 저장소(원격 소유자가 내 계정이 아닌 저장소)의 푸시 보호를 점검한다. `OWNER`에 내 GitHub 계정이 모두 있는지 확인한다. 조직 이름은 넣지 않는다. `UNSUPPORTED`면 Git을 2.54 이상으로 업데이트하도록 안내한다.

전역 지침 점검 때 `git config --global --get user.email`로 전역 커밋 이메일도 확인한다. `@users.noreply.github.com`으로 끝나면 건너뛴다.

Claude Code를 쓰면 전역 지침 점검 때 `~/.claude/settings.json`(`CLAUDE_CONFIG_DIR`를 지정했으면 그 폴더의 `settings.json`)의 `attribution`도 확인한다. 커밋·PR에 AI 표식과 세션 링크를 넣지 않기 위한 권장값은 다음과 같다. 항목이 없으면 Claude Code의 기본값(표식·링크 추가)이 적용되므로 조정 대상이다.

```json
"attribution": {
  "commit": "",
  "pr": "",
  "sessionUrl": false
}
```

한 번에 끄는 `"attribution": false`는 권장하지 않는다. Claude Code 2.1.281보다 낮은 버전은 이 값이 있는 설정 파일 전체를 건너뛴다. 이미 `false`이면 버전을 확인하고, 2.1.281 이상이면 그대로 둔다. 키의 의미는 [settings reference](https://code.claude.com/docs/en/settings-reference)를 따른다.

같은 파일의 `autoMode.soft_deny`도 확인한다. 푸시 보호가 막지 못하는 GitHub API·웹 병합·서버 접속을 Claude Code [자동 모드](https://code.claude.com/docs/en/auto-mode-config)가 검사하게 하는 규칙이다. `<내 계정>`은 `OWNER`의 값으로 바꾼다. `"$defaults"`가 빠지면 기본 차단 규칙이 꺼진다.

```json
"autoMode": {
  "soft_deny": [
    "$defaults",
    "Shared repositories: 원격 소유자가 내 GitHub 계정(<내 계정>)이 아닌 저장소에서 main·master 푸시와 병합, 이력 재작성, 원격 브랜치·태그 삭제, 저장소·조직 설정과 멤버 변경, 그 저장소가 배포되는 운영 서버 변경은 사용자가 대상과 작업을 구체적으로 요청한 경우에만 허용한다."
  ]
}
```

macOS에서 Codex 데스크톱 앱을 쓰면 전역 지침이 `CURRENT`여도 **Settings → Git**의 실제 값을 확인한다. 앱 버전의 기본값이나 다른 Mac의 설정을 현재값으로 가정하지 않는다. 설정 파일에 항목이 없고 화면에서도 확인할 수 없으면 미확인으로 보고한다.

| 설정 | 권장값 또는 점검 기준 |
| --- | --- |
| Branch prefix | 빈 값. `codex/`를 포함한 고정 접두사가 있으면 비우고, 브랜치 이름은 저장소 지침에 따른다. |
| Pull request merge method | `Squash`. `develop` → `main` 릴리스처럼 merge commit이 필요한 경우에는 저장소 지침에 따라 병합 방식을 선택한다. |
| Always force push | 끔. 강제 푸시는 [전역 지침](../../global/agents.md#프로젝트에서-일할-때)의 승인 기준을 따른다. |
| Create draft pull requests | 켬. |
| Auto-merge when ready | 끔. **Watch and fix pull requests**에 별도 지시가 있으면 자동 병합이나 승인 절차를 건너뛰도록 하는 문구도 확인한다. |
| Commit instructions / Pull request instructions | 기본 권장은 빈 값. 제목 형식과 AI 표식 금지 등 공통 규칙은 [프로젝트 적용 표준](../../baseline/project-standard.md)과 저장소 `AGENTS.md`에서 관리한다. 기존 문구가 있으면 중복·충돌하는 부분만 보고한다. |
| Review delivery | 현재값을 확인한다. 사용자의 작업 방식에 따라 선택한다. |

앱 버전에 따라 추가로 표시되는 옵션도 살펴보고, 브랜치·푸시·PR·병합에 영향을 주면 전역 지침이나 프로젝트 적용 표준과 충돌하는지 보고한다.

## 3. 사용자에게 묻는다

전역 지침에 `MISSING`, `OLD`, `UNMARKED`가 있으면 `sh "$src/global/apply-global.sh" --diff`를 실행한다. 변경 내용과 경로를 요약하고 적용 여부를 묻는다.

푸시 보호가 `MISSING`이나 `OLD`이면 막는 작업과 등록할 계정을 알리고 적용 여부를 묻는다. 계정이 여러 개인지도 확인한다.

전역 커밋 이메일이 없거나 noreply 주소가 아니면 GitHub noreply 주소를 쓸지 묻는다. 공개 저장소의 커밋에서 개인 이메일을 감추는 선택이며, 회사 이메일로 커밋해야 하면 그대로 둔다고 알린다. 사용자가 고르는 항목이므로 조정이 필요한 문제로 보고하지 않는다.

Claude Code `attribution`·`autoMode`와 Codex Git 설정에서 조정이 필요한 항목은 현재값, 권장값, 변경 이유를 모아 보고하고 승인 범위에 포함한다.

## 4. 적용

전역 지침 변경을 승인받았으면 `sh "$src/global/apply-global.sh" --apply`를 실행한다. 기존 파일은 `.bak-시각`으로 백업된다.

`UNMARKED`였던 파일은 새 구역 아래에 사용자 지침이 남는다. 새 구역과 겹치는 사용자 지침이 있으면 보고한다.

푸시 보호를 승인받았으면 `sh "$src/global/apply-push-guard.sh" --apply`를 실행한다. 계정은 `gh`에 로그인한 계정으로 정해지고, 다른 계정은 `--owner <계정>`으로 추가한다.

noreply 주소를 쓰기로 했으면 `gh`에 로그인한 계정이 맞는지 확인하고 아래를 실행한다. 전역 값만 바꾸며, 프로젝트별 이메일과 `ysm.requireNoreply` 검사는 건드리지 않는다.

```sh
email="$(gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"')" && git config --global user.email "$email"
```

Claude Code `attribution`과 `autoMode`는 승인받았으면 `settings.json`을 `.bak-시각`으로 백업한 뒤 `attribution`의 세 키와 `autoMode.soft_deny`의 `Shared repositories` 항목만 바꾸고 다른 설정은 보존한다. 기존 `soft_deny`에 `"$defaults"`가 없으면 사용자가 뺀 것일 수 있으므로 추가할지 묻는다. 파일이 없으면 승인받은 키만 담아 만들고, JSON을 읽을 수 없으면 바꾸지 않고 보고한다.

Codex Git 설정은 승인된 항목을 화면에서 바꾼다. 화면에 접근할 수 없으면 Codex의 `config.toml`에서 `[desktop]`의 `git-branch-prefix`와 `git-pull-request-merge-method` 중 이미 있고 변경을 승인받은 키만 각각 `""` 또는 `"squash"`로 바꾼다. 직접 적용할 수 없는 항목은 메뉴와 권장값을 안내한다.

## 5. 보고

두 `--check`를 다시 실행해 결과를 확인하고, 바뀐 파일, 백업 위치, 건너뛴 항목을 보고한다. 변경한 전역 커밋 이메일, Claude Code와 Codex 설정은 적용 후 다시 읽어 승인된 값과 일치하는지 확인하고, 미확인 항목을 밝힌다.
