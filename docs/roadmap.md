# 로드맵

기능표는 `ysm-skills` 개편 후의 목표 구성을 보여 준다. 구현할 항목은 [남은 일](#남은-일)에 정리한다. 현재 사용 방법과 요청 예시는 [README](../README.md)에 있다.

## 기능표

### 1. 개인 작업환경

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| [컴퓨터 전역 지침](../global/agents.md) | 응답 언어, 소통·보고, 승인 판단, 검증, 파일 작업 방식. GitHub 최신본과 비교하고 승인 후 관리 구역을 갱신한다. | 기기별 Claude Code의 `~/.claude/CLAUDE.md`, Codex의 `~/.codex/AGENTS.md` | [`setup-machine`](../skills/setup-machine/SKILL.md) |
| 웹 채팅용 지침 | 대화와 답변 기준을 계정에 적용한다. | Claude·ChatGPT 계정 설정 | [Claude용](../global/chat-claude.md) · [ChatGPT용](../global/chat-chatgpt.md) 문구 붙여 넣기 |

### 2. 프로젝트 공통 기준과 설정

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| 프로젝트 공통 설정 적용·점검 | 아래 공통 항목을 한 번에 점검하고 적용한다. 빈 폴더에는 기본 파일을 만들고, 기존 프로젝트에는 차이와 충돌을 먼저 보여 준 뒤 승인된 항목을 갱신한다. | 대상 프로젝트와 GitHub 저장소 설정 | [`adopt-project`](../skills/adopt-project/SKILL.md) |
| [프로젝트 공통 지침](../baseline/agents-block.md) | Git 협업, 보안, 문서, 검증 등 협업자가 공유할 최소 기준을 담는다. `AGENTS.md`가 없으면 [뼈대](../baseline/agents-skeleton.md)에서 만든다. | 프로젝트 `AGENTS.md`의 `ysm-baseline` 구역 | `adopt-project` |
| [Git 훅](../baseline/managed/.githooks) | 로컬 커밋·푸시에서 AI 표식·트레일러 제거, 제목 형식, 비밀값, 보호 브랜치·태그 규칙을 검사한다. `noreply` 이메일은 설정한 클론에서 검사한다. | 프로젝트 `.githooks/`와 로컬 Git의 `core.hooksPath` | `adopt-project` |
| [PR 템플릿](../baseline/managed/.github/pull_request_template.md) | PR 작성에 쓰는 공통 양식을 복사해 갱신한다. | 프로젝트 `.github/pull_request_template.md` | `adopt-project` |
| [초기 설정 파일](../baseline/seed) | `.gitignore`, `.editorconfig`, `.gitattributes`, `.claude/settings.json`, `CLAUDE.md`를 만든다. 기존 파일의 차이를 알리고 `.gitignore`에는 빠진 규칙을 추가한다. | 프로젝트의 각 설정 파일 | `adopt-project` |
| [Dependabot 설정](../baseline/dependabot.yml) | 매니페스트나 워크플로가 있는 활성 저장소에 적용한다. 업데이트 주기, PR 묶음과 한도는 공통 기준을 따르고 패키지 생태계와 경로는 프로젝트에 맞춘다. | 프로젝트 `.github/dependabot.yml` | `adopt-project` |
| [GitHub 저장소 설정](../baseline/repo-settings.sh) | 원격 저장소의 병합 방식, 브랜치 보호, 보안 설정을 점검하고 승인 후 맞춘다. 기본 브랜치의 현재 값도 확인한다. | GitHub 저장소 설정 | `adopt-project` 또는 `repo-settings.sh` |

### 3. 프로젝트 조건부 규칙

UI·사용자 문구·로컬 서버의 프로젝트별 기준은 항목마다 기록 방식을 고른다. 간단한 기준은 `AGENTS.md`에 짧은 문단으로 적고, 구체적인 절차나 예시가 필요하면 `docs/` 아래에 개별 문서를 두고 `AGENTS.md`에서 링크한다.

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| [`develop` 운영](../baseline/conditional-rules.md#develop-브랜치가-있는-프로젝트) | `develop`을 쓰는 프로젝트의 작업 브랜치 시작점과 미리보기·프로덕션 병합 흐름을 정한다. | 프로젝트 `AGENTS.md`의 브랜치 운영 규칙 | 프로젝트에서 채택한 브랜치 흐름에 적용 |
| [버전과 변경 이력](../baseline/conditional-rules.md#버전을-발행하는-프로젝트) | 버전 발행 시점과 변경 이력의 위치를 정한다. `CHANGELOG.md`를 쓰면 사용자에게 영향을 주는 변경을 `[Unreleased]`에 묶고, 발행 시 버전·날짜를 붙인 뒤 새 `[Unreleased]`를 만든다. | 프로젝트 지침, 릴리스 문서나 CI, `CHANGELOG.md` 또는 Release 본문 | 기존 양식을 따른다. 양식이 없으면 `Added`·`Changed`·`Fixed`·`Removed`를 쓸 수 있다. |
| [UI 설계 기준](../baseline/conditional-rules.md#ui가-있는-프로젝트) | 화면의 진행·완료 상태 표현, 글자 크기와 간격, 글꼴 기준을 정한다. | `AGENTS.md`의 UI 기준 또는 연결된 `docs/` 문서 | 화면을 만들거나 수정할 때 참고 |
| [사용자 문구 기준](../baseline/conditional-rules.md#사용자-문구가-있는-프로젝트) | 용어를 통일하고 표시 문구와 동작을 분리한다. 다국어 지원이 확정되면 메시지 카탈로그를 도입한다. | `AGENTS.md`의 문구 기준 또는 연결된 `docs/` 문서 | UI·CLI·오류 등 사용자 문구를 쓰거나 수정할 때 참고 |
| [로컬 서버 실행 환경 설정 가이드](../baseline/conditional-rules.md#로컬-서버가-있는-프로젝트) | 실행 파일에 더블클릭 실행, 브라우저 자동 열기, 종료, 중복 실행 및 포트 충돌 처리를 반영한다. 실행·검증 방법과 프로젝트 고유 제약을 기록한다. | 프로젝트 실행 파일과 실행 안내(`AGENTS.md` 또는 연결된 `docs/` 문서) | 실행 파일을 만들거나 바꿀 때 가이드를 참고하고, 서버를 쓸 때 프로젝트의 실행 안내를 따른다. |

### 4. 프로젝트 작업 지원

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| 프로젝트 운영 기준 정리 | 프로젝트의 목적, 사용자, 성공 기준과 협업 방식을 정하고 적용할 조건부 규칙을 고른다. | 프로젝트 `AGENTS.md`의 관리 구역 밖 | 프로젝트 운영 기준 가이드 |
| README 작성 | 처음 온 독자에게 프로젝트가 무엇이며 어떻게 시작하는지 안내한다. | 대상 프로젝트의 `README.md` | [`write-readme`](../skills/write-readme/SKILL.md) |
| 로드맵 작성·관리 | 개별 기능의 제공 범위와 상태, 앞으로 개발할 항목과 완료 기준을 정리한다. 제공 범위나 계획이 바뀌면 갱신한다. | 로드맵을 운영하는 프로젝트의 `docs/roadmap.md` | `write-roadmap` |
| 문서 점검 | 여러 문서와 스킬을 실제 구현 및 설정과 대조해 낡은 정보, 중복, 모순, 불필요한 설명을 정리한다. | 대상 프로젝트의 기존 문서와 스킬 | [`audit-docs`](../skills/audit-docs/SKILL.md) |
| 코드 정리 | 기존 동작을 유지하며 미사용 코드·스타일·의존성과 중복 구현을 정리한다. | 대상 프로젝트의 코드·스타일·의존성 | [`tidy-code`](../skills/tidy-code/SKILL.md) |
| 테스트 정리 | 중요한 동작과 회귀를 검증하는 범위를 유지하며 중복되거나 실효성이 낮은 테스트를 정리한다. | 대상 프로젝트의 테스트와 관련 설정 | `tidy-tests` |
| 사용자·에이전트 문구 점검 | 화면·명령줄·오류·에이전트 안내를 실제 동작과 대조하고, 혼동되는 용어를 용어집으로 통일한다. 다국어 지원 시 메시지 카탈로그를 설계하고 언어별 번역 키·변수·안내 내용이 일치하는지 점검한다. | 대상 프로젝트의 문구, 용어집, 다국어 메시지 카탈로그 | [`audit-messages`](../skills/audit-messages/SKILL.md) · [용어집 양식](../skills/audit-messages/templates/glossary.md) |
| 성찰 공유 | 해결한 문제의 원인, 해당 여부를 확인하는 방법, 해결 절차를 뽑아 다른 프로젝트에서 재사용할 안내로 정리한다. | 다른 작업에 붙여 넣을 안내문 | [`share-lesson`](../skills/share-lesson/SKILL.md) |
| 리소그래프풍 일러스트 제작 | 화풍과 캐릭터가 일관된 리소그래프풍 이미지를 만든다. | 웹·문서 등에서 쓸 이미지 | [`riso-illustration`](../skills/riso-illustration/SKILL.md) |

### 5. `ysm-skills` 운영

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| [Cloudflare Pages 배포](cloudflare-pages.md) | GitHub 저장소를 연결하고 프로덕션·미리보기 브랜치, 빌드·출력 경로, 도메인을 설정하고 검증한다. | Cloudflare의 Pages 프로젝트 설정 | `ysm-skills` 전용 [`deploy-cloudflare-pages`](../.agents/skills/deploy-cloudflare-pages/SKILL.md) |
| [여러 저장소 적용 상태 점검](../tools/check-projects.sh) | GitHub 저장소의 기본 브랜치에서 `AGENTS.md` 공통 구역과 Git 훅을 원본과 비교한다. | 저장소별 점검 결과 | `ysm-skills`에서 `sh tools/check-projects.sh` |
| [Claude Code 플러그인 배포](../.claude-plugin/marketplace.json) | 재사용 스킬을 마켓플레이스에서 설치하고 업데이트할 수 있도록 배포한다. | `ysm-skills` 마켓플레이스와 설치된 `ysm` 플러그인 | [플러그인 설치 안내](../README.md#claude-code-플러그인-설치-선택) |
| [저장소 자체 검증](../.github/workflows/validate.yml) | 스킬·셸 형식과 관리 파일의 일치를 확인하고, 훅과 베이스라인 적용 흐름의 회귀를 검사한다. | `ysm-skills`의 로컬 검증과 GitHub Actions | `sh tools/validate.sh` 및 [회귀 테스트](../AGENTS.md#실행과-검증) |

## 남은 일

### 개인 전역 지침과 프로젝트 지침 재구성

- **개인 작업 방식은 기기 전역 지침으로 모은다.** 공통 지침을 검토해 개인의 소통·판단·작업 방식을 전역으로 옮기고, 프로젝트에는 실행·검증 방법과 협업자가 공유해야 할 약속, 프로젝트 고유 예외를 남긴다. 상황에 따라 채택하는 기준은 조건부 규칙에서 찾을 수 있게 한다.
- **필수 표준과 프로젝트별 선택 범위를 정한다.** Git 훅과 적용 대상의 Dependabot 설정은 필수로 유지하는 방향이다. 공통으로 유지할 항목, 허용 조건과 이유를 기록할 예외, 생태계·경로처럼 프로젝트에서 정할 값을 구체화한다.
- **기존 프로젝트의 이관 절차를 정한다.** 프로젝트에 남은 개인 작업 규칙의 사본을 정리하면서 협업 약속과 자동 검사를 보존한다. 이후 개인 작업 방식 변경을 기기 전역 지침 갱신만으로 반영할 수 있는지 확인한다.
- **UI·사용자 문구·로컬 서버 기준의 기록 방식을 정리한다.** 항목별로 짧은 `AGENTS.md` 문단이나 연결된 `docs/` 문서를 선택할 수 있게 한다. 로컬 서버의 공통 설정 기준은 `ysm-skills`에서 가이드로 제공하고, 프로젝트에서는 실행 파일에 동작을 구현하고 실행·검증 방법과 고유 제약을 기록한다.

### 프로젝트 운영 기준 정리와 공통 설정 적용

- **‘프로젝트 운영 기준 정리’ 가이드를 작성한다.** 목적·사용자·성공 기준을 정리하고 프로젝트에 맞는 조건부 규칙을 고르는 방법을 문서로 만든다. 확정한 기준은 프로젝트의 `AGENTS.md`에 기록한다.
- **`new-project`의 공통 설정 적용을 `adopt-project`에 통합한다.** 빈 폴더에서는 기본 파일과 공통 설정을 적용한다. 기존 프로젝트에서는 차이와 충돌을 읽기 전용으로 점검한 뒤 승인된 항목을 반영한다. Git 훅과 적용 대상의 Dependabot 설정을 두 경우 모두 챙긴다.
- **두 작업을 각각 요청할 수 있게 한다.** 운영 기준이 이미 정해졌으면 `adopt-project`만 쓸 수 있어야 하고, 방향을 논의 중이면 운영 기준 정리만 요청할 수 있어야 한다. 로드맵 확정 후 구현하고, 통합이 끝나면 `new-project`와 관련 안내를 정리한다.

### 코드 정리와 테스트 정리 분리

- `tidy-code`의 테스트 정리 절차를 `tidy-tests`로 옮긴다. 각 스킬의 호출 조건, 수정 범위, 검증 기준과 두 작업을 함께 요청했을 때의 진행 방식을 로드맵 확정 후 정한다.

### 로드맵 작성·관리 가이드

- `write-roadmap`에서 로드맵을 도입할 조건, 기능표·남은 일의 구성과 갱신 시점, README에서 연결하는 방법을 정한다.
- `hwpilot` 로드맵의 기능 코드·기능명·설명·상태 구성을 참고한다. 이 로드맵의 적용 위치·사용 방법 열과 기능 코드·상태를 어떻게 조합할지, 프로젝트에 따라 어느 열을 선택하게 할지 정한다.
