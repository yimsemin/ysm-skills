# ysm-skills

Claude Code와 Codex에서 프로젝트 공통 설정과 이 컴퓨터의 작업 지침을 적용하는 스킬 모음입니다.

## 시작하기

Claude Code나 Codex에서 아래 예시를 채팅에 붙여 넣으세요. 에이전트가 이름만으로 찾기 어려우면 [이 저장소 주소](https://github.com/yimsemin/ysm-skills)를 함께 보내세요. 플러그인 없이도 쓸 수 있습니다.

### 새 프로젝트 시작

빈 폴더를 열고 요청하세요. 적용 전에 바뀔 공통 파일과 Git 설정을 확인할 수 있습니다.

```text
ysm-skills 기준으로 새 프로젝트 기본 설정을 해줘.
```

### 기존 프로젝트 점검·갱신

이미 베이스라인을 적용한 프로젝트 폴더에서 아래처럼 요청하세요.

```text
ysm-skills 보고 베이스라인 갱신해줘
```

처음 적용하는 기존 프로젝트는 “베이스라인을 처음 적용해줘”라고 요청하세요. [일괄 갱신](baseline/project-standard.md#적용한-저장소-일괄-갱신) · [첫 적용](baseline/project-standard.md#기존-프로젝트-이관)

### 포크한 저장소 설정

남의 저장소를 포크한 폴더에서 요청하세요. 원본 지침과 파일은 유지하고, 원본에 아무것도 보내지 않는 규칙을 `AGENTS.md` 위쪽에 더합니다. [포크 적용 표준](baseline/fork-standard.md)

```text
ysm-skills 기준으로 이 포크의 작업 규칙을 설정해줘.
```

### 내 GitHub 저장소 전체 조사·일괄 반영

GitHub CLI에 로그인한 뒤 `ysm-skills` 폴더에서 “내 GitHub 저장소의 ysm-skills 적용 상태를 전체 조사해줘”라고 요청하거나 `sh tools/audit-projects.sh`를 실행하세요. 기본 대상은 로그인한 계정이 소유한 미보관 저장소입니다. 특정 저장소만 조사하려면 명령 뒤에 `소유자/저장소`를 붙이세요.

조치할 항목과 점검 근거는 `.cache/` 아래의 Markdown 리포트에서 확인하세요. 채팅이나 터미널에는 요약과 리포트 경로가 나옵니다.

일괄 배포까지 하려면 같은 채팅에서 요청하세요.

```text
내가 소유한 아카이브되지 않은 GitHub 저장소에 ysm-skills 베이스라인을 일괄 배포해줘.
먼저 점검하고, 제외할 저장소와 변경 범위를 확인한 뒤 각 저장소의 기본 브랜치에 반영해줘.
```

프로젝트 고유 규칙과 충돌하거나 CI 실패처럼 개별 판단이 필요한 경우에는 해당 저장소 채팅에서 따로 다루세요.

### 이 컴퓨터의 작업 지침 점검·갱신

어느 폴더에서든 요청할 수 있습니다. 갱신을 승인하면 지침 파일을 백업한 뒤 관리 구역을 갱신합니다. 조직 저장소처럼 내 계정 소유가 아닌 저장소에 실수로 `main`을 푸시하거나 이력을 덮어쓰지 않도록 막는 설정도 함께 점검합니다.

```text
ysm-skills 기준으로 이 컴퓨터의 작업 지침을 점검해줘.
```

Windows에서 새 개발 환경을 준비하거나 공용 개발 도구를 바꿀 때는 [Windows 개발 환경 점검 가이드](docs/windows-machine-check.md)를 사용하세요.

프로젝트 설정에는 Git과 `sh`가 필요합니다. Windows에서는 Git Bash를 쓰세요. GitHub 저장소 설정을 확인하거나 커밋 이메일을 GitHub `noreply` 주소로 설정하려면 [GitHub CLI](https://cli.github.com/)에 로그인하세요.

## Cloudflare Workers 작업

Workers를 쓰기로 한 프로젝트에서 요청하세요. [Workers 스킬](skills/deploy-cloudflare-workers/SKILL.md)은 신규 배포, 기존 Worker 업데이트, Pages에서 Workers로 이전을 구분합니다.

```text
ysm-skills 기준으로 이 프로젝트를 Cloudflare Workers 미리보기에만 올려줘. 운영 주소는 바꾸지 마.
```

기존 Pages 운영을 유지할 때는 [Pages 배포 기준](docs/cloudflare-pages.md)을 참고하세요.

## 다른 작업에 쓰기

README 작성, 문서 점검을 비롯한 스킬은 [로드맵](docs/roadmap.md)에서 확인하세요. 프로젝트 목적과 운영 방식을 정하려면 [프로젝트 운영 기준 가이드](docs/project-operating-guide.md)를 참고하세요.

![실무자가 청록색 AI의 도움을 받아 새 프로젝트 폴더에 공통 체크리스트를 넣는 모습](docs/images/readme-hero.png)

## Claude Code 플러그인 설치 (선택)

스킬을 자주 쓴다면 터미널에서 Claude Code를 열고 아래 두 명령을 한 줄씩 입력하세요. 설치 후 `/ysm:adopt-project`, `/ysm:audit-docs`처럼 스킬 이름으로 부를 수 있습니다.

```text
/plugin marketplace add yimsemin/ysm-skills
/plugin install ysm@ysm-skills
```

설치한 스킬을 최신으로 유지하려면 `/plugin`의 **Marketplaces**에서 `ysm-skills`를 선택해 자동 업데이트를 켜세요. 바로 갱신하려면 같은 메뉴에서 **Update marketplace**를 선택하세요.

## Codex 플러그인 설치 (선택)

터미널에서 `codex` 명령을 쓸 수 있다면 아래 명령을 한 줄씩 실행하세요.

```sh
codex plugin marketplace add yimsemin/ysm-skills
codex plugin add ysm@ysm-skills
```

설치 후 Codex에서 작업할 프로젝트를 열고 새 채팅이나 CLI 세션을 시작하세요. 같은 컴퓨터의 다른 프로젝트에서도 “동작을 유지하면서 미사용 코드와 중복 구현을 찾아줘”처럼 작업을 설명하면 Codex가 요청에 맞는 스킬을 선택할 수 있습니다. 직접 고르려면 입력창에 `$`를 입력하고 `ysm:tidy-code`, `ysm:audit-docs` 같은 스킬을 검색하세요.

Codex는 앱이나 CLI를 시작할 때 등록한 GitHub 마켓플레이스의 변경을 확인하고 설치된 플러그인을 자동으로 갱신합니다. 갱신 대상은 GitHub에 올라간 변경입니다. 앱을 켜 둔 상태에서 바로 최신본을 쓰려면 터미널에서 `codex plugin marketplace upgrade ysm-skills`를 실행한 뒤 새 채팅이나 CLI 세션을 시작하세요. [Codex 마켓플레이스 명령](https://learn.chatgpt.com/docs/developer-commands#codex-plugin-marketplace)

## 라이선스

[MIT](LICENSE)
