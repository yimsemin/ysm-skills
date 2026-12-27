# 로드맵

`ysm-skills`의 기능과 적용 위치를 정리한다. 처음 쓰는 방법과 요청 예시는 [README](../README.md)에 있다.

## 기능표

### 1. 개인 작업환경

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| [컴퓨터 전역 지침](../global/agents.md) | 응답 언어, 소통·보고, 승인 판단, 검증, 파일 작업 방식. GitHub 최신본과 비교하고 승인 후 관리 구역을 갱신한다. | 기기별 Claude Code의 `~/.claude/CLAUDE.md`, Codex의 `~/.codex/AGENTS.md`(2번째 계정 `~/.codex-second`가 있으면 그 `AGENTS.md`도) | [`setup-machine`](../skills/setup-machine/SKILL.md) |
| 에이전트 앱 설정 점검 | Claude Code의 커밋·PR AI 표식 설정(`attribution`)과 macOS Codex 데스크톱의 Git 설정을 점검하고 승인 후 맞춘다. | 기기별 Claude Code `settings.json`, Codex 앱 설정 | [`setup-machine`](../skills/setup-machine/SKILL.md) |
| [함께 쓰는 저장소 보호](../global/push-guard.sh) | 원격 소유자가 내 계정이 아닌 저장소에서 `main`·`master` 푸시, 강제 푸시, 브랜치 삭제, 태그 삭제·이동을 막는다. Claude Code 자동 모드에는 GitHub 설정과 운영 서버 변경을 막는 규칙을 더한다. | 기기별 전역 Git 설정(Git 2.54 이상), Claude Code `settings.json` | [`setup-machine`](../skills/setup-machine/SKILL.md) |
| 전역 커밋 이메일 선택 | 커밋 이메일이 GitHub `noreply` 주소가 아니면 바꿀지 묻고, 고른 경우에만 바꾼다. 프로젝트별 설정은 바꾸지 않는다. | 기기별 전역 Git 설정 | [`setup-machine`](../skills/setup-machine/SKILL.md) |
| 웹 채팅용 지침 | 대화와 답변 기준을 계정에 적용한다. | Claude·ChatGPT 계정 설정 | [Claude용](../global/chat-claude.md) · [ChatGPT용](../global/chat-chatgpt.md) 문구 붙여 넣기 |

### 2. 프로젝트 공통 기준과 설정

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| 프로젝트 공통 설정 적용·점검 | 공통 설정을 처음 적용하거나 관리 파일을 갱신한다. | 대상 프로젝트의 로컬 설정과 요청한 GitHub 저장소 설정 | [`adopt-project`](../skills/adopt-project/SKILL.md) |
| [포크 작업 규칙](../baseline/fork-standard.md) | 원본 지침과 파일을 유지하면서 원본 전송 금지, 원본 파일 수정 최소화 규칙을 더한다. 일반 베이스라인 적용은 포크에서 중단된다. | 포크의 `AGENTS.md` 위쪽 `ysm-fork` 구역과 로컬 Git·`gh` 설정 | `adopt-project` |
| [프로젝트 공통 지침](../baseline/project-standard.md) | Git 협업과 보안 등 협업자가 공유할 최소 기준과 프로젝트별 설정 범위를 정한다. `AGENTS.md`가 없으면 [뼈대](../baseline/agents-skeleton.md)에서 만든다. | 프로젝트 `AGENTS.md`의 `ysm-baseline` 구역 | `adopt-project` |
| [Git 훅](../baseline/managed/.githooks) | 로컬 커밋·푸시에서 AI 표식·트레일러 제거, 제목 형식, 비밀값, 보호 브랜치·태그 규칙을 검사한다. `noreply` 이메일은 설정한 클론에서 검사한다. | 프로젝트 `.githooks/`와 로컬 Git의 `core.hooksPath` | `adopt-project` |
| [초기 설정 파일](../baseline/seed) | `.gitignore`, `.editorconfig`, `.gitattributes`, `.claude/settings.json`, `CLAUDE.md`를 만든다. 기존 파일의 차이를 알리고 `.gitignore`에는 빠진 규칙을 추가한다. | 프로젝트의 각 설정 파일 | `adopt-project` |
| [Dependabot 설정](../baseline/dependabot.yml) | Dependabot이 지원하는 의존성 또는 외부 GitHub Actions를 실제로 쓰는 활성 저장소에 적용한다. 업데이트 주기와 PR 묶음은 공통 기준을 따르고 패키지 생태계와 경로는 프로젝트에 맞춘다. | 프로젝트 `.github/dependabot.yml` | `adopt-project` |
| [프로젝트 전용 의존성](../baseline/project-standard.md#프로젝트-전용-의존성) | 의존성·가상환경·캐시·생성물을 프로젝트 폴더 안에 두어 폴더와 함께 정리할 수 있게 한다. | 프로젝트 설치·실행 설정과 생성 파일 위치 | 설치 문서와 스크립트에서 관리 |
| [GitHub 저장소 설정](../baseline/repo-settings.sh) | 원격 저장소의 병합 방식, 병합된 브랜치 자동 삭제, 브랜치 보호, 보안 설정을 점검하고 승인 후 맞춘다. 기본 브랜치의 현재 값도 확인한다. | GitHub 저장소 설정 | `adopt-project` 또는 `repo-settings.sh` |

### 3. 프로젝트 조건부 규칙

UI·사용자 문구·로컬 서버의 프로젝트별 기준은 항목마다 기록 방식을 고른다. 간단한 기준은 `AGENTS.md`에 짧은 문단으로 적고, 구체적인 절차나 예시가 필요하면 `docs/` 아래에 개별 문서를 두고 `AGENTS.md`에서 링크한다.

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| [`develop` 운영](../baseline/conditional-rules.md#develop-브랜치가-있는-프로젝트) | `develop`을 쓰는 프로젝트의 작업 브랜치 시작점과 미리보기·프로덕션 병합 흐름을 정한다. | 프로젝트 `AGENTS.md`의 브랜치 운영 규칙 | 프로젝트에서 채택한 브랜치 흐름에 적용 |
| [버전과 변경 이력](../baseline/conditional-rules.md#버전을-발행하는-프로젝트) | 버전 발행 시점과 변경 이력의 위치를 정한다. `CHANGELOG.md`를 쓰면 사용자에게 영향을 주는 변경을 `[Unreleased]`에 묶고, 발행 시 버전·날짜를 붙인 뒤 새 `[Unreleased]`를 만든다. | 프로젝트 지침, 릴리스 문서나 CI, `CHANGELOG.md` 또는 Release 본문 | 기존 양식을 따른다. 양식이 없으면 `Added`·`Changed`·`Fixed`·`Removed`를 쓸 수 있다. |
| [UI 설계 기준](../baseline/conditional-rules.md#ui가-있는-프로젝트) | 화면의 진행·완료 상태 표현, 글자 크기와 간격, 글꼴 기준을 정한다. | `AGENTS.md`의 UI 기준 또는 연결된 `docs/` 문서 | 화면을 만들거나 수정할 때 참고 |
| [사용자 문구 기준](../baseline/conditional-rules.md#사용자-문구가-있는-프로젝트) | 용어를 통일하고 표시 문구와 동작을 분리한다. 다국어 지원이 확정되면 메시지 카탈로그를 도입한다. | `AGENTS.md`의 문구 기준 또는 연결된 `docs/` 문서 | UI·CLI·오류 등 사용자 문구를 쓰거나 수정할 때 참고 |
| [로컬 서버 실행 환경 설정 가이드](../baseline/conditional-rules.md#로컬-서버가-있는-프로젝트) | 실행·종료, 중복 실행, 포트 충돌 처리를 정한다. 고정 주소나 브라우저 열기가 필요한 경우 프로젝트의 사용자 진입 흐름을 따른다. | 프로젝트 실행 파일과 실행 안내(`AGENTS.md` 또는 연결된 `docs/` 문서) | 실행 파일을 만들거나 바꿀 때 가이드를 참고하고, 서버를 쓸 때 프로젝트의 실행 안내를 따른다. |

### 4. 프로젝트 작업 지원

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| 프로젝트 운영 기준 정리 | 프로젝트의 목적, 사용자, 성공 기준과 협업 방식을 정하고 적용할 조건부 규칙을 고른다. | 프로젝트 `AGENTS.md`의 관리 구역 밖과 연결 문서 | [프로젝트 운영 기준 가이드](project-operating-guide.md) |
| README 작성 | 사용자가 고른 핵심 메시지를 바탕으로 프로젝트가 무엇이고 왜 쓰며 어떻게 시작하는지 안내한다. | 대상 프로젝트의 `README.md`, `AGENTS.md`의 프로젝트 소개 | [`write-readme`](../skills/write-readme/SKILL.md) |
| 로드맵 작성·관리 | 개별 기능의 제공 범위와 상태, 앞으로 개발할 항목과 완료 기준을 정리한다. 남은 일은 에이전트가 진행할 일과 사용자가 필요한 일로 나눈다. 제공 범위나 계획이 바뀌면 갱신한다. | 로드맵을 운영하는 프로젝트의 `docs/roadmap.md` | [`write-roadmap`](../skills/write-roadmap/SKILL.md) |
| 문서 점검 | 여러 문서와 스킬을 실제 구현 및 설정과 대조해 누락, 낡은 정보, 중복, 모순, 불필요한 설명을 정리하고 필요 없는 문서를 합치거나 지운다. | 대상 프로젝트의 기존 문서와 스킬 | [`audit-docs`](../skills/audit-docs/SKILL.md) |
| 코드 정리 | 기존 동작을 유지하며 미사용 코드·스타일·의존성과 중복 구현을 정리한다. | 대상 프로젝트의 코드·스타일·의존성 | [`tidy-code`](../skills/tidy-code/SKILL.md) |
| 테스트 정리 | 중요한 동작과 회귀를 검증하는 범위를 유지하며 중복되거나 실효성이 낮은 테스트를 정리한다. | 대상 프로젝트의 테스트와 관련 설정 | [`tidy-tests`](../skills/tidy-tests/SKILL.md) |
| 사용자·에이전트 문구 점검 | 화면·명령줄·오류·에이전트 안내를 실제 동작과 대조하고, 혼동되는 용어를 용어집으로 통일한다. 다국어 지원 시 메시지 카탈로그를 설계하고 언어별 번역 키·변수·안내 내용이 일치하는지 점검한다. | 대상 프로젝트의 문구, 용어집, 다국어 메시지 카탈로그 | [`audit-messages`](../skills/audit-messages/SKILL.md) · [용어집 양식](../skills/audit-messages/templates/glossary.md) |
| 화면 사용성 점검 | 실제 사용자 입장에서 대표 작업과 예상 밖 상황을 직접 조작하며 막히는 곳, 정보가 나오는 시점, 단계 수, 중복 정보, 누른 뒤의 반응, 화면 일관성을 점검하고 고친다. 새 화면은 사용자에게 보여 주기 전에 점검한다. | 대상 프로젝트의 화면 | [`review-ux`](../skills/review-ux/SKILL.md) |
| 교훈 공유·작업 인계 | 해결한 문제를 다른 프로젝트에서 재사용할 안내로 정리하거나, 하던 작업을 다른 에이전트나 새 세션이 이어받을 요청문으로 정리한다. | 다른 작업에 붙여 넣을 안내문 | [`share-lesson`](../skills/share-lesson/SKILL.md) |
| Codex 위임 | 요청한 작업을 Codex에 맡기고 답변과 남은 5시간·주간 한도를 알린다. 2번째 계정은 지정할 때만 쓴다. 기본은 읽기 전용이며 승인은 Codex 자동 검토가 처리한다. 로그인이나 직접 승인이 필요하면 안내한다. Computer Use가 필요한 일은 맡기지 않는다. | 기본 계정 또는 `~/.codex-second` 계정으로 실행한 결과 | [`use-codex`](../skills/use-codex/SKILL.md) |
| Antigravity 위임 | 사용자가 요청했거나 지침으로 허용한 작업을 Antigravity에 맡기고 답변과 남은 한도를 알린다. 기본은 읽기 전용이며 명령 실행은 맡기지 않는다. | Antigravity CLI에 로그인한 계정으로 실행한 결과 | [`use-antigravity`](../skills/use-antigravity/SKILL.md) |
| 리소그래프풍 일러스트 제작 | 화풍과 캐릭터가 일관된 리소그래프풍 이미지를 만든다. | 웹·문서 등에서 쓸 이미지 | [`riso-illustration`](../skills/riso-illustration/SKILL.md) |

### 5. 저장소 운영

| 기능 | 내용 | 적용 위치 또는 결과 | 사용 방법 |
| --- | --- | --- | --- |
| [Cloudflare Pages 배포](cloudflare-pages.md) | GitHub 저장소를 연결하고 프로덕션·미리보기 브랜치, 빌드·출력 경로, 도메인을 설정하고 검증한다. | Cloudflare의 Pages 프로젝트 설정 | `ysm-skills` 전용 [`deploy-cloudflare-pages`](../.agents/skills/deploy-cloudflare-pages/SKILL.md) |
| [Cloudflare Workers 운영](cloudflare-workers.md) | 신규 배포·기존 버전 업데이트·Pages에서 Workers로 이전할 때 검증하고 복구 경로를 확인한다. | Workers로 운영하기로 정한 서비스 | [`deploy-cloudflare-workers`](../skills/deploy-cloudflare-workers/SKILL.md) |
| [여러 저장소 적용 상태 점검](../tools/check-projects.sh) | GitHub 기본 브랜치의 관리 파일을 확인한다. | 저장소별 상태 | [GitHub 저장소 점검](../baseline/project-standard.md#github-저장소-점검) |
| [GitHub 저장소 전체 조사](../tools/audit-projects.sh) | 기본 브랜치 관리 파일과 GitHub 병합·보안·브랜치 보호 설정을 함께 조회한다. | 조치 권장과 결정 항목을 담은 Markdown 리포트 | [조사 방법](../README.md#내-github-저장소-전체-조사) |
| [기존 로컬 저장소 일괄 갱신](../tools/refresh-projects.sh) | 기존 관리 파일을 한 번에 갱신한다. | 갱신·최신 개수와 확인할 대상 | [일괄 갱신 절차](../baseline/project-standard.md#적용한-저장소-일괄-갱신) |
| [Claude Code·Codex 플러그인 배포](../.claude-plugin/marketplace.json) | 하나의 마켓플레이스에서 재사용 스킬을 설치하고 여러 프로젝트에서 쓸 수 있게 배포한다. | `ysm-skills` 마켓플레이스와 사용자 환경에 설치한 `ysm` 플러그인 | [Claude Code 설치](../README.md#claude-code-플러그인-설치-선택) · [Codex 설치](../README.md#codex-플러그인-설치-선택) |
| [저장소 자체 검증](../.github/workflows/validate.yml) | 스킬·셸 형식과 관리 파일의 일치를 확인하고, 훅과 베이스라인 적용 흐름의 회귀를 검사한다. | 로컬 검증과 GitHub Actions의 `CI` | `sh tools/validate.sh` 및 [회귀 테스트](../AGENTS.md#실행과-검증) |

## 남은 일

- **현행 베이스라인의 실제 프로젝트 이관 검증.** [기존 프로젝트 이관 절차](../baseline/project-standard.md#기존-프로젝트-이관)에 따라 승인받은 프로젝트 한 곳에서 적용 전후를 대조한다. 프로젝트 고유의 협업 규칙과 Dependabot 대상·예외가 유지되고, 공통 훅과 기존 전용 검사가 실행되는지 확인한다. 사용한 기준 커밋과 결과를 남긴다.
- **기능별 검증표 정리.** [검증 기록 가이드](../skills/write-roadmap/references/verification-guide.md)에 따라 현재 제공 기능을 로드맵 순서로 정리한다. 재실행 방법과 통과 기준을 적고, 기존 회귀 검사·CI에서 확인한 범위와 추가 검증이 필요한 범위를 기능별로 표시한다.
- **에이전트 간 위임 확장.** 도구별 `use-<도구>` 스킬로 위임 경로를 넓힌다. `use-codex`·`use-antigravity`를 쓰면서 필요한 것부터 하나씩 더한다.
  - `use-claude`: Codex에서 Claude에게 맡긴다. Claude Code CLI를 설치한 컴퓨터에서 만들고 검증한다.
  - 2번째 계정: `use-claude`와 `use-antigravity`에 `--account second`를 더한다. 계정을 분리해 쓰는 방법을 실제 계정으로 확인한 뒤 넣는다.
  - 공통 기준: 사용자가 지정하거나 지침으로 허용한 경우에만 맡기고, 맡겨진 쪽은 다시 맡기지 않으며, 같은 파일은 한 에이전트만 고친다. 결과에는 답변, 남은 한도(확인할 수 있으면), 직접 승인 안내를 담는다.
  - 범위: 도구별 위임 스킬까지 만든다. 작업 대기열·상태 관리 같은 관리 시스템은 만들지 않는다.
  - 완료 기준: 경로마다 실제 계정으로 읽기·수정 작업과 승인이 필요한 상황을 확인한다.
- **위임 스크립트의 남은 확인(사용자 필요).** Mac에서 두 스크립트를 실행해 본다. 승인이 필요해 안내가 나오면 터미널에서 안내된 명령을 실행해 승인 창이 뜨는지 확인한다.
