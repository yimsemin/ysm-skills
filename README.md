# ysm-skills

**Claude Code나 Codex로 만든 앱을 처음 보는 사람도 바로 실행하고 쓸 수 있게 돕습니다.**

프로젝트를 시작하고 관리할 때 쓰는 공통 작업 규칙과 스킬 모음입니다. 새 프로젝트에 Git과 문서 관리 기준을 한 번에 적용하거나, 기존 프로젝트를 같은 기준으로 맞출 수 있습니다.

![실무자가 청록색 AI의 도움을 받아 새 프로젝트 폴더에 공통 체크리스트를 넣는 모습](docs/images/readme-hero.png)

## 시작하기

작업할 프로젝트 폴더를 Claude Code나 Codex에서 열고, 아래 예시를 채팅에 붙여 넣으세요. 저장소 주소와 하고 싶은 일만 말하면 에이전트가 맞는 스킬을 고릅니다. 플러그인 없이도 쓸 수 있습니다.

프로젝트 설정에는 Git과 `sh`가 필요합니다(Windows에서는 Git Bash에 포함됩니다). GitHub 저장소 설정을 점검하거나, 커밋에 개인 이메일 대신 GitHub의 `noreply` 주소를 쓰도록 설정하려면 로그인한 [GitHub CLI](https://cli.github.com/)(`gh`)도 필요합니다.

### 새 프로젝트 시작

빈 폴더에서 요청하세요. 에이전트가 무엇을 만들지 확인하고 공통 규칙과 Git 설정을 적용합니다.

```text
https://github.com/yimsemin/ysm-skills 저장소를 참고해서 새 프로젝트 기본 설정을 해줘.
```

`new-project` 스킬이 사용됩니다.

### 기존 프로젝트 점검·갱신

처음 적용할 때와 이미 적용한 규칙을 갱신할 때 모두 아래처럼 요청하세요. 에이전트가 먼저 바뀔 파일과 설정을 보여 주고, 승인한 항목만 적용합니다.

```text
https://github.com/yimsemin/ysm-skills 저장소를 참고해서 이 프로젝트의 공통 규칙을 점검해줘.
```

`adopt-project` 스킬이 사용됩니다.

### 이 컴퓨터의 작업 지침 점검·갱신

어느 폴더에서든 요청할 수 있습니다. 에이전트가 이 컴퓨터의 전역 지침을 GitHub 최신본과 비교하고, 승인하면 지침 파일을 백업한 뒤 공통 구역만 갱신합니다.

```text
https://github.com/yimsemin/ysm-skills 저장소를 참고해서 이 컴퓨터의 작업 지침을 점검해줘.
```

`setup-machine` 스킬이 사용됩니다.

## 제공 기능과 적용 위치

| 기능 | 들어가는 내용 | 사용 방식과 남는 위치 |
| --- | --- | --- |
| [컴퓨터 전역 지침](global/agents.md) | 응답 언어, 소통·보고, 승인 판단, 검증, 파일 작업 방식 | **컴퓨터에 적용.** `setup-machine`이 Claude Code의 `~/.claude/CLAUDE.md`와 Codex의 `~/.codex/AGENTS.md`에서 관리 구역을 갱신합니다. |
| 웹 채팅용 지침 | Claude·ChatGPT 웹에서 쓰는 대화 및 답변 기준 | **계정 설정에 붙여넣기.** [Claude용](global/chat-claude.md)과 [ChatGPT용](global/chat-chatgpt.md) 문구를 각 서비스 설정에 넣습니다. |
| [프로젝트 공통 지침](baseline/agents-block.md) | Git 승인·브랜치·병합·릴리스, 보안, 문서, 코드·테스트, 의존성, 점검 기준 | **프로젝트에 복사·갱신.** `AGENTS.md`의 `ysm-baseline` 구역에 넣습니다. 파일이 없으면 [뼈대](baseline/agents-skeleton.md)로 만들고, 프로젝트 고유 지침은 관리 구역 밖에 작성합니다. |
| [조건부 프로젝트 지침](baseline/conditional-rules.md) | `develop` 병합 흐름, UI, 사용자 문구, 로컬 서버 기준 | **원본을 참고해 프로젝트에 작성.** 해당하는 내용만 `AGENTS.md`의 관리 구역 밖에 옮기고 베이스라인을 적용하거나 갱신할 때 대조합니다. |
| [Git 훅](baseline/managed/.githooks) | 커밋 제목·AI 표식, 비밀값·작성자, 보호 브랜치·태그 검사 | **프로젝트에 복사·갱신하고 로컬 Git에서 활성화.** `.githooks/`에 파일을 두고 `core.hooksPath`를 설정합니다. 설치 중 훅 파일이 다음 커밋에 포함할 목록에 추가될 수 있습니다. |
| [PR 템플릿](baseline/managed/.github/pull_request_template.md) | PR을 열 때 작성하는 공통 양식 | **프로젝트에 복사·갱신.** `.github/pull_request_template.md`에 둡니다. |
| [초기 설정 파일](baseline/seed) | `.gitignore`, `.editorconfig`, `.gitattributes`, `.claude/settings.json`, `AGENTS.md`를 연결하는 `CLAUDE.md` | **프로젝트에 처음 생성.** 기존 파일은 차이를 보여 주고, `.gitignore`에는 빠진 규칙을 추가합니다. |
| [Dependabot 설정](baseline/dependabot.yml) | 의존성 업데이트 주기, 묶음, PR 한도, 대상 생태계 | **해당 프로젝트에 복사해 조정.** `new-project`와 `adopt-project`가 프로젝트에 맞게 `.github/dependabot.yml`을 작성하거나 병합합니다. |
| [GitHub 저장소 설정](baseline/repo-settings.sh) | 병합 방식, 브랜치 보호, 기본 브랜치 점검, Dependabot 보안 기능, 공개 저장소의 비밀값 검사·포크 PR 승인 | **원본 스크립트를 실행하고 설정은 GitHub에 저장.** `repo-settings.sh`로 점검하고, 적용이 필요하면 `--apply`로 설정합니다. |
| [재사용 스킬](skills) | 프로젝트 시작·도입, 전역 지침 적용, README 작성, 문서·문구·코드 점검, 릴리스, 교훈 공유, 일러스트 제작 | **작업할 때 참고하거나 Claude Code 플러그인으로 호출.** 베이스라인 등 원본 파일이 필요한 스킬은 GitHub 최신본을 임시로 받아 사용합니다. |
| [Cloudflare Pages 배포](docs/cloudflare-pages.md) | 프로덕션·미리보기 브랜치, 빌드·출력 경로, 도메인 연결과 검증 | **`ysm-skills` 폴더에서 실행하고 설정은 Cloudflare에 저장.** 필요한 [API 토큰 권한과 보관 위치](docs/cloudflare-pages.md#토큰)를 확인하고, 이 폴더에서 배포할 GitHub 저장소를 알려 주세요. |
| [여러 저장소 적용 상태 점검](tools/check-projects.sh) | 각 GitHub 저장소 기본 브랜치의 `AGENTS.md` 공통 구역과 Git 훅을 원본과 비교 | **`ysm-skills`에서 읽기 전용으로 실행.** `sh tools/check-projects.sh`가 저장소별 적용 상태를 출력합니다. |

README 작성이나 문서 점검 같은 스킬도 프로젝트 폴더에서 자연어로 요청할 수 있습니다.

```text
https://github.com/yimsemin/ysm-skills 저장소를 참고해서 이 프로젝트의 README를 처음 보는 사람 기준으로 고쳐줘.
```

## Claude Code 플러그인 설치 (선택)

스킬을 자주 쓴다면 터미널에서 Claude Code를 열고 아래 두 명령을 한 줄씩 입력하세요. 설치 후 `/ysm:new-project`, `/ysm:audit-docs`처럼 스킬 이름으로 부를 수 있습니다.

```text
/plugin marketplace add yimsemin/ysm-skills
/plugin install ysm@ysm-skills
```

설치한 스킬을 최신으로 유지하려면 `/plugin`의 **Marketplaces**에서 `ysm-skills`를 선택해 자동 업데이트를 켜세요. 바로 갱신하려면 같은 메뉴에서 **Update marketplace**를 선택하세요.

## 라이선스

[MIT](LICENSE)
