# AGENTS.md

## 프로젝트

- **의도**: 여러 컴퓨터와 새 프로젝트에서 에이전트(Claude Code, Codex) 작업환경을 같은 기준으로 자동 세팅하는 스킬·베이스라인 저장소.
- **사용자**: 이 저장소를 쓰는 개인과 팀(비개발자 포함). git 사용을 권장한다.
- **성공 기준**: 빈 폴더에서 `new-project` 한 번으로 베이스라인이 적용되고, 기존 프로젝트는 `adopt-project`로 안전하게 맞춰진다.
- **하지 않을 것**: 등급·권한 체계, 회사 전용 자료(스킬에 넣지 않는다), ChatGPT 웹용 내보내기.

## 실행과 검증

```sh
sh tools/validate.sh                       # 스킬 형식·셸 문법·루트 사본 일치·비밀값 검사
sh baseline/apply.sh --dry-run <폴더>      # 베이스라인 적용 미리보기
sh baseline/apply.sh --check <폴더>        # 공통 규칙과 Git 훅의 적용 상태
sh global/apply-global.sh --check          # 이 컴퓨터의 전역 지침 상태
sh baseline/repo-settings.sh <소유자/저장소>   # GitHub 병합 방식·브랜치 보호·보안 설정 점검(--apply로 맞춤)
sh tools/test-hooks.sh                     # 훅 회귀 테스트(임시 저장소에서 차단·허용, 실행 권한 설치 확인)
sh tools/test-apply.sh                     # 규칙 적용·점검 회귀 테스트(Python 3, jq 필요)
```

## 작업 방식

- 작업 브랜치 없이 `main`에서 바로 커밋한다(베이스라인의 보호 브랜치 규칙 예외 선언, 쓰기 권한자가 한 명인 저장소). 외부 기여는 포크한 저장소의 PR로 받는다.
<!-- ysm:direct-main -->
<!-- ysm:commit-lang=en -->
- 패키지 매니페스트와 워크플로가 없어 GitHub의 Dependabot 보안 알림만 켜 둔다.
- 이 저장소는 버전을 쓰지 않는다. `.claude-plugin/`의 두 매니페스트에 `version`을 넣지 않는다(넣으면 설치된 플러그인이 커밋마다 갱신되지 않는다). 베이스라인·전역 지침 구역은 시작 마커의 `rev`에 정본 체크섬을 기록하며, 점검할 때 실제 내용도 비교한다.

## 파일 구조

- `skills/<name>/SKILL.md`: 플러그인으로 배포해 어느 프로젝트에서나 쓰는 오픈 표준 스킬. 폴더명 = `name`(영문 kebab-case), `description`은 한영 키워드 병기, 본문은 한국어. 로컬 저장소를 가정하지 않고 플러그인 경로(`CLAUDE_PLUGIN_ROOT`)나 임시 폴더에 받은 원격 저장소를 쓴다(스킬마다 동일한 `ysm-locate` 블록). `setup-machine`만은 그 블록 없이 항상 GitHub 최신본을 받는다.
- `.agents/skills/<name>/SKILL.md`: 이 저장소에서만 쓰는 스킬의 정본(Codex가 읽는 위치). Claude Code는 `.claude/skills/`를 읽으므로 같은 내용을 복사해 두고, 정본을 고친 뒤 `cp -R .agents/skills/. .claude/skills/`로 맞춘다(`validate.sh`가 일치를 검사한다). 명령은 저장소 루트 기준으로 쓴다.
- `baseline/`: 프로젝트로 **복사**되는 저장소 규칙의 정본. `managed/`는 관리 파일(훅·PR 템플릿, 대상에서 정본으로 교체), `seed/`는 시드 파일(없을 때만 생성, 다르면 병합), `agents-block.md`는 AGENTS.md의 마커 구역에 삽입, `agents-skeleton.md`는 AGENTS.md가 없을 때 만드는 뼈대, `dependabot.yml`은 매니페스트가 있는 프로젝트가 복사해 고쳐 쓰는 표준. `repo-settings.sh`는 GitHub 병합 방식·브랜치 보호·보안 설정을 점검·적용하며 복사되지 않고 스킬이 `$src`에서 실행한다.
- `global/`: `agents.md`(전역 지침)와 `settings.json`(`gh issue` 쓰기를 항상 확인하게 하는 설정)의 정본. `apply-global.sh`가 `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`의 마커 구역과 `~/.claude/settings.json`에만 쓰고, 승인 없이 쓰지 않는다. `chat-claude.md`(claude.ai)와 `chat-chatgpt.md`(ChatGPT, 1500자 이내)는 계정 설정에 붙여넣는 대화용 지침이며, `agents.md`와 겹치는 줄은 허용하되 바꿀 때 함께 확인한다. 직업·자기소개 같은 개인 칸은 저장소에 두지 않는다.
- `.claude-plugin/`: Claude Code 마켓플레이스·플러그인 매니페스트.
- `docs/references.md`: 참고한 외부 자료와 가져온 원칙.

## 저장소 규칙

- 이 저장소를 언급하며 새 프로젝트의 기본 셋팅 요청이 오면 `skills/new-project/SKILL.md`를 따른다. 대상은 사용자가 에이전트를 연 작업 폴더이고 이 저장소의 사본이 아니다.
- Cloudflare 배포·관리는 이 저장소에서만 한다(API 토큰은 이 저장소 `.env`에만 둔다). 대상 저장소의 Pages 배포를 요청받으면 `.agents/skills/deploy-cloudflare-pages/SKILL.md`를 따른다. 기준의 정본은 `docs/cloudflare-pages.md`이며 이 내용은 이 저장소에만 두고 `baseline/`·`global/`·대상 저장소 문서로 복사하지 않는다.
- 스킬 이름으로 바꾸는 범위를 구분한다. `*-project` 스킬은 그 프로젝트의 파일·설정만, `*-machine` 스킬(`setup-machine`)은 이 컴퓨터의 전역 파일만 바꾼다. 전역 지침 점검·갱신은 사용자가 `setup-machine`을 부를 때만 한다.
- 전역과 베이스라인에 같은 규칙을 두지 않는다. 판단 기준은 "저장소 없이도 성립하는가"이고, 성립하면 전역이다. 어느 쪽을 고치든 겹치는 문장이 없는지 에이전트가 직접 확인한다.
- 루트의 `.githooks/`, `.claude/`, `.github/`, `.gitignore`, `.editorconfig`, `.gitattributes`, `CLAUDE.md`와 이 파일의 마커 구역은 baseline의 사본이다. 직접 고치지 말고 `baseline/`을 고친 뒤 `sh baseline/apply.sh .`로 갱신한다.
- 공개 저장소이므로 회사 전용 정보는 어디에도 넣지 않는다.

<!-- ysm-baseline:start rev=2059887442 -->
## 공통 작업 규칙

이 구역은 공통 규칙을 적용할 때 자동 갱신된다. 이 구역과 관리 파일(`.githooks/`의 `commit-msg`·`pre-commit`·`pre-push`, PR 템플릿)의 변경·점검은 [출처 저장소](https://github.com/yimsemin/ysm-skills)에 요청한다. 프로젝트 고유 규칙은 마커 밖에 쓴다. 충돌하면 공통 규칙을 우선하되, 프로젝트 규칙에 분명한 이점이 있으면 유지하고 애매하면 사용자에게 묻는다. Git 예외는 이 구역에 정한 선언에 한정한다. 소통·판단·검증은 전역 지침을 따른다. 스킬은 설치되어 있으면 쓰고, 없으면 이 규칙을 따른다. 스킬 절차를 프로젝트 문서에 복사하지 않는다.

### Git

#### 승인과 보호

- stage·commit·push·PR·merge는 사용자가 요청할 때만 한다. 승인은 그 요청에만 유효하며, 프로젝트 구역에 선언한 상시 승인은 예외다. 사용자 소유가 아닌 브랜치에 푸시하려면 사용자 요청이 필요하다.
- force push, 푸시한 이력 수정, 브랜치·태그 강제 삭제, 공유 브랜치의 `reset --hard`는 사용자가 이 대화에서 직접 요청해야 한다. 보호 브랜치·태그에는 `YSM_ALLOW_FORCE=1`이 필요하다. 이미 푸시한 작업 브랜치의 재작성은 `--force-with-lease`로만 한다. 푸시 전 로컬 amend·fixup은 가능하다. `--no-verify`로 훅을 우회하지 않는다.
- `main`과 `develop`(있는 경우)은 PR로만 갱신한다. 첫 커밋과 아래 직행 선언이 `main`의 예외다. 커밋·푸시 전에 `core.hooksPath`를 확인하고 필요하면 `git config core.hooksPath .githooks`를 실행한다. 전용 푸시 검사는 `.githooks/pre-push.local`에 둔다.
- Git 예외는 프로젝트 구역에 한 줄씩 선언한다. `<!-- ysm:direct-main -->`과 이유는 쓰기 권한자가 한 명인 저장소에만 둔다. 이 선언은 `main` 직접 커밋·푸시만 허용한다. 커밋·PR 제목 언어는 `<!-- ysm:commit-lang=ko -->` 또는 `<!-- ysm:commit-lang=en -->`로 선언한다(봇 제외).

#### 작업 브랜치와 병합

- 작업 브랜치(`feat/`·`fix/`·`docs/`·`chore/`·`ci/` + kebab-case)는 대상 저장소의 최신 대상 브랜치에서 만든다. 병렬 작업은 브랜치마다 `git worktree`로 분리한다. PR을 열거나 갱신하기 전에 대상 브랜치의 최신 상태를 반영해 검증한다.
- `develop`은 Cloudflare Pages로 배포하거나 사용자가 요청할 때 두고 이유를 프로젝트 구역에 쓴다. 있으면 작업 브랜치를 `develop`에서 따고 미리보기용으로 그곳에 squash 병합한다. `main`은 `develop` 릴리스 PR을 merge commit으로 받아 갱신한다. 릴리스 병합으로 생긴 이력 차이는 유지하고, `develop`을 거치지 않은 변경이 `main`에 생겼을 때만 `main` → `develop` PR을 만든다.
- `develop`이 없으면 `main`에 squash 병합한다. squash 메시지는 PR 제목과 본문을 쓴다. rebase 병합은 금지한다. 끝난 작업 브랜치는 로컬·원격에서 지우고 장기 브랜치는 유지한다. 푸시·병합까지 맡으면 로컬·원격이 일치하고 미커밋 변경이 없는 상태로 마친다.

#### 커밋·PR·릴리스

- 커밋은 의미 단위로 만들고, 같은 목적의 후속 수정은 푸시 전에 amend·fixup으로 합친다.
- 제목은 `<type>(<선택 scope>): <요약>`, 72자 이내로 쓰고 마침표로 끝내지 않는다. 허용 type은 `.githooks/commit-msg`를 따른다. 호환을 깨는 변경은 콜론 앞에 `!`를 붙인다. 필요한 이유는 커밋 본문에 쓴다. GitHub 병합에는 로컬 훅이 실행되지 않으므로 PR 제목에도 같은 기준을 확인한다.
- PR 본문은 `.github/pull_request_template.md`를 따르고 생성 후 확인한다. 커밋 메시지와 PR 본문에서 AI 생성 표식과 co-author 트레일러를 뺀다.
- 버전을 쓰는 프로젝트는 병합할 때 `CHANGELOG.md`의 `[Unreleased]`에 변경을 기록한다. 버전 변경과 릴리스는 사용자가 별도로 요청할 때만 한다. 릴리스할 때 버전·CHANGELOG·annotated 태그 `vX.Y.Z`·GitHub Release를 한 번에 반영한다(`release-project`). 버전을 쓰지 않으면 태그·CHANGELOG·GitHub Release를 두지 않는다.

### 안전

- 공개 가능한 저장소를 유지한다. `.env`, 키·토큰, 개인정보, 개인 절대경로, 개인 취향·운영 데이터, 실제 업무 문서를 저장소에 넣거나 읽어 출력하지 않는다. 환경변수 예시는 값이 없는 `.env.example`만 둔다.
- GitHub Actions는 최상위에 `permissions: contents: read`를 두고 필요한 job에만 쓰기 권한을 준다. `pull_request_target` 사용과 포크 PR에 시크릿 노출을 금지한다.

### 문서

- 루트에는 `README.md`·`AGENTS.md`·`LICENSE`처럼 관례상 필요한 파일만 두고 나머지 문서(사용자가 넣은 입력 문서 포함)는 `docs/`에 둔다.
- 규칙과 사실은 한 곳에 쓰고 다른 곳에서 링크한다. 문서 역할을 나누고 기존 문서에 합치는 것을 우선한다. README는 개요·사용법을, 로드맵은 남은 일만 담는다. 날짜를 붙인 현재 수준 표는 두지 않는다.
- `CONTRIBUTING.md`는 외부 기여자용 최소 안내만 둔다. CHANGELOG는 Added·Changed·Fixed·Removed로 나누고 같은 주제를 한 줄로 합친다.
- 다음에도 쓸 교훈만 문서나 스킬에 남긴다.

### 코드와 테스트

- 중요한 동작과 회귀를 테스트한다. 극단 상황·중복·구현 세부 테스트는 제외하며 빠른 실행만으로 테스트를 남길 이유가 되지 않는다. 통과를 위해 기대값을 현재 결과에 맞추지 않는다.
- 변경으로 쓰지 않게 된 코드·스타일·의존성·테스트는 함께 지운다.

### 의존성과 환경

- 의존성·가상환경·캐시·데이터·설정·로그·결과물을 프로젝트 안에 두어 폴더만으로 복원할 수 있게 한다. 전역·스크래치패드·에이전트 메모리 등 폴더 밖 저장은 사용자가 명시적으로 고른 경우만 허용한다.
- Node 도구는 `package.json`의 `devDependencies`와 `npx`, Python은 `uv`와 프로젝트 `.venv`를 쓴다. 런타임 버전은 `.node-version`과 `.python-version`에만 고정한다. Node는 새로 정할 때 최신 LTS 메이저, Python은 의존성이 모두 지원하는 최신 안정 마이너까지 적는다. 최신 패치는 설치 도구가 받는다. `mise.toml`은 두지 않는다.
- 매니페스트나 워크플로가 있는 활성 저장소에는 출처의 `baseline/dependabot.yml`을 복사해 `.github/dependabot.yml`을 둔다(보관했거나 1년 넘게 커밋이 없으면 제외). Dependabot PR은 요청 시에만 병합하고 해당 브랜치를 지운다. 자동 병합은 금지한다.
- macOS와 Windows에서 동작하는 경로와 LF를 쓴다(`.cmd`는 CRLF).

### 점검

- 방향 전환·큰 변경·커밋 묶음·릴리스 뒤에는 요청이 없어도 바뀐 범위의 문서(낡은 정보·중복·모순·사족, `audit-docs`), 코드·테스트(구조·중복·미사용, 단언 없거나 항상 통과하는 테스트, `tidy-code`), 사용자 문구(`audit-messages`)를 점검하고 수정 사항을 보고한다. 언어 추가 전에도 문구를 점검한다.

### UI가 있는 프로젝트

- 첫 방문자가 지금 무엇이 진행 중인지 알 수 있도록 하고 진행도·완료·결과 없음 상태를 보여 준다. 내부 용어는 감추고 용어와 단위는 통일한다.
- 박스 사용을 줄이고 글자 크기·굵기와 일관된 간격으로 영역을 구분한다. 글자는 12pt 이상, 한국어는 어절 단위로 줄바꿈하고 외부 폰트·CDN 없이 로컬 자산을 쓴다.

### 사용자 문구가 있는 프로젝트

UI·CLI·오류 안내와 앱이 에이전트에게 보내는 요청문·안내를 다룬다. 개발자 로그·진단 문구, 테스트, 에이전트 지침 파일은 제외한다.

- 한 개념에는 한 단어, 한 단어에는 한 뜻을 쓴다. 혼동된 용어만 `docs/`의 한 용어집에 정리한다. 버튼·메뉴·명령은 실제 이름을 인용하고, 에이전트용 문구는 받는 에이전트에 맞는 언어로 쓴다.
- 분기·재시도·화면 선택은 표시 문구와 분리하고 오류는 안정적인 영문 종류 코드나 종료 코드로 구분한다.
- 두 번째 언어가 있거나 추가가 확정되면 사용자 문구 전체를 카탈로그에 둔다. 여러 곳에서 반복하다 어긋난 경우는 반복 문구만 옮긴다. 그 외에는 코드에 직접 쓴다.

### 로컬 서버가 있는 프로젝트

- 비개발자가 주소·명령어 없이 쓰도록 루트에 더블클릭 실행 파일(Windows `.cmd`, macOS `.command`)을 둔다. 서버는 그 창에서만 실행해 닫으면 꺼지게 하고 창 제목으로 알린다. 백그라운드·분리 실행은 금지한다.
- 같은 프로젝트의 서버는 하나만 켠다. 이미 켜져 있으면 기존 주소를 브라우저에서 열고 알린다. 새로 시작할 때는 프로젝트별 포트를 쓰고 다른 프로세스가 사용 중이면 다음 포트를 고른다. 본인 전용이면 외부 접속을 막고, 다른 기기는 필요한 범위에만 허용한다. 서버를 켜면 브라우저를 자동으로 연다.
- 런타임이 없으면 설치를 안내하고 멈춘다. 종료 시 서버가 꺼졌음을 알린다.
<!-- ysm-baseline:end -->
