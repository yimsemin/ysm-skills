# Windows 전역 개발 도구 기준과 점검

새 Windows PC를 준비하거나 개발 도구의 의존성을 점검할 때 아래 기준을 적용한다. 점검은 읽기 전용이다. 설치·제거, 업데이트, PATH나 권한 변경은 대상과 영향을 확인하고 승인된 범위에서 진행한다.

## 전역 기준

| 도구 | 설치·갱신 기준 |
| --- | --- |
| WinGet | Windows 앱 설치 관리자(App Installer)를 사용한다. 아래 공용 도구는 WinGet으로 설치하고 갱신한다. 기존 설치를 WinGet으로 식별하고 갱신할 수 있으면 계속 쓴다. |
| Git, Git Bash | `Git.Git`을 사용한다. Windows에서 `sh` 스크립트는 Git for Windows에 포함된 Git Bash로 실행한다. |
| PowerShell 실행 정책 | `CurrentUser` 범위를 [`RemoteSigned`](#powershell-실행-정책)로 둔다. |
| GitHub CLI | `GitHub.cli`를 사용한다. GitHub 인증은 사용자별로 관리한다. |
| mise, Node.js, npm | WinGet으로 `jdx.mise`를 설치·갱신한다. Node.js 설치와 버전 선택은 `mise`로 관리한다. 프로젝트에서는 `.node-version`을 따르고, 버전 선언이 없는 작업에서는 최신 LTS를 기본으로 선택한다. npm은 선택된 Node.js에 포함된 사본을 쓴다. |
| uv | `astral-sh.uv`를 사용한다. Python 배포판과 버전 선택은 `uv`로 관리한다. Windows 기본 Python이 필요한 경우에도 `uv`의 실행 파일을 사용한다. |
| Codex CLI | Codex CLI를 쓰는 PC에만 설치한다. [`mise`로 설치](#codex-cli)하고 버전은 `latest`로 둔다. |

버전 번호는 점검 결과에 기록한다. 전역 기준에는 안정 채널과 관리 도구를 정하고, 기기 간 버전 차이만으로 조치하지 않는다. 별도 패키지 관리자, `jq`, 컨테이너 도구와 언어별 SDK는 공통 설치 대상에서 제외한다. Node나 Python 버전 선언, 패키지 관리자, 잠금 파일, 가상환경, 테스트 도구는 필요한 프로젝트의 실행 안내를 따른다.

## PowerShell 실행 정책

Windows 기본값(`Restricted`)은 PowerShell 프로필과 `npm.ps1` 같은 `.ps1` 명령을 막는다. 아래 설정은 이 PC에서 만든 서명 없는 스크립트를 허용하므로 승인받고, 사용자가 직접 연 Windows PowerShell에서 실행한다.

```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

`MachinePolicy`나 `UserPolicy`에 값이 있으면 그룹 정책이 우선하므로 바꾸지 않고 보고한다.

## mise 적용

WinGet으로 `jdx.mise`를 설치한 뒤 새 PowerShell에서 사용자 설정을 적용한다.

```powershell
mise settings add idiomatic_version_file_enable_tools node
mise use --global node@lts
```

사용자 PowerShell 프로필에 `(& mise activate pwsh --shims) | Out-String | Invoke-Expression`을 넣고, Git Bash에서는 `~/.bashrc`에 `eval "$(mise activate bash --shims)"`를 넣는다. 로그인 셸을 쓰면 `~/.bash_profile`이 `~/.bashrc`를 읽는지 확인한다. 기존 프로필은 보존한다. [mise 셸 설정](https://mise.jdx.dev/shell-setup.html)

shim은 현재 폴더의 Node.js 버전을 선택한다. 프로젝트의 Node.js가 아직 없으면 프로젝트 폴더에서 승인된 설치 범위에 따라 `mise install node`를 실행한다. 프로필을 읽지 않는 셸과 자동화에서 프로젝트 Node.js를 실행할 때는 `mise exec -- node` 또는 `mise exec -- npm`을 사용한다. 기존 시스템 Node.js가 있다면 셸별 명령 우선순위를 확인하고, 제거 여부는 기존 사용처 확인 후 결정한다.

## Codex CLI

위의 Node.js를 준비한 뒤 설치한다.

```powershell
mise use --global npm:@openai/codex@latest
```

자동으로 업데이트되지 않는다. 최신 버전이 필요할 때 실행한다.

```powershell
mise upgrade npm:@openai/codex
```

- 버전 번호를 지정해 설치하면 고정되어 `mise upgrade`로 올라가지 않는다.
- WinGet의 `OpenAI.Codex`는 쓰지 않는다. 0.180.0에서는 설치에 성공해도 `codex` 명령이 만들어지지 않았다. 이미 설치했으면 제거한 뒤 설치한다. 제거 후에도 사용자 PATH에 패키지 폴더 항목이 남을 수 있다.
- Codex 데스크톱 앱과 CLI 기본 계정은 `~/.codex`를 함께 쓴다. `codex login status`로 확인하고 로그인되어 있지 않을 때만 로그인한다. 2번째 계정은 [`use-codex`](../skills/use-codex/SKILL.md)를 따른다.

## 점검과 보고

일반 PowerShell에서 실제로 선택되는 명령과 버전을 확인한다. Codex 등 에이전트 셸에서도 확인할 수 있으면 비교한다. 일반 PowerShell을 직접 확인하지 못했으면 보고에 명시한다.

```powershell
Get-Command winget, git, gh, mise, node, npm, uv, python, codex -All -ErrorAction SilentlyContinue |
    Select-Object Name, CommandType, Source
Get-ExecutionPolicy -List
```

- 실행 정책은 `CurrentUser` 값으로 판단한다. 에이전트 셸은 `Process` 범위가 다를 수 있다.
- 명령이 가리키는 경로와 `winget list`의 패키지 등록을 대조한다. `winget list`는 현재 등록을 보여 주므로 최초 설치 방법이 확인되지 않으면 추정하지 않는다. Git Bash는 Git for Windows 설치 경로에서 확인한다. 버전 관리자가 실행 중 런타임을 자동 설치할 수 있으면 설치 목록과 경로를 먼저 조회한다.
- 경로가 여러 개면 셸의 실제 선택, 저장된 사용자·시스템 PATH, 앱이 추가한 경로를 비교한다. 환경 변수를 펼친 경로를 확인한다. Git이 소유권 오류를 내면 실행 계정과 작업 폴더·`.git` 소유자를 확인한다.
- Node.js는 사용자 설정과 프로젝트의 `.node-version`을 확인한다. `mise list node`로 설치 상태를 확인한 뒤 `node -p 'process.execPath'`와 `node --version`으로 실제 선택을 확인한다. 프로젝트와 기본 LTS가 다르면 두 위치에서 각각 확인한다. Python이 필요한 프로젝트에서는 `uv`가 선택하는 관리 방식도 대조한다.
- 공통 도구별로 **기준 / 현재 관리 방식·경로·버전 / 차이 / 조치**를 보고한다. 미설치, 관리 방식 차이, 실제 명령 선택 차이, 확인 불가를 구분한다. 앱에 내장된 사본이나 추가 도구는 공용 명령의 선택이나 프로젝트 실행에 영향을 줄 때 보고한다. 저장소의 요구 사항 때문에 생긴 차이는 해당 프로젝트와 함께 적는다.

## 변경 전후 확인

공용 도구를 바꾸기 전에 영향받는 프로젝트의 버전 선언과 실행 안내를 확인한다. 설치가 겹치거나 기존 설치를 제거할 때는 사용처와 복구 방법을 확인한다. 변경 후에는 일반 PowerShell의 명령 경로·버전과 영향받은 프로젝트의 테스트·빌드 또는 대표 동작을 확인한다.
