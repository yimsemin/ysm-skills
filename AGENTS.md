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
sh tools/check-projects.sh                 # 내 GitHub 저장소들의 공통 규칙·Git 훅 최신 여부 조회
sh tools/test-hooks.sh                     # 훅 회귀 테스트(임시 저장소에서 차단·허용, 실행 권한 설치 확인)
sh tools/test-apply.sh                     # 규칙 적용·점검 회귀 테스트(jq 필요, 없으면 CI 결과로 확인)
```

## 작업 방식

- 작업 브랜치 없이 `main`에서 바로 커밋한다(베이스라인의 보호 브랜치 규칙 예외 선언, 쓰기 권한자가 한 명인 저장소). 외부 기여는 포크한 저장소의 PR로 받는다.
<!-- ysm:direct-main -->
<!-- ysm:commit-lang=en -->
- `main`에 푸시하거나 PR을 열면 GitHub Actions가 검증·훅 테스트를 macOS와 Windows에서, 적용 테스트를 macOS에서 실행한다. 푸시한 뒤 결과를 확인한다.
- 이 저장소는 버전을 쓰지 않는다. `.claude-plugin/`의 두 매니페스트에 `version`을 넣지 않는다(넣으면 설치된 플러그인이 커밋마다 갱신되지 않는다).

## 파일 구조

- `skills/<name>/SKILL.md`: 플러그인으로 배포해 어느 프로젝트에서나 쓰는 오픈 표준 스킬. 폴더명 = `name`(영문 kebab-case), `description`은 한영 키워드 병기, 본문은 한국어. 로컬 저장소나 설치된 플러그인 사본(낡을 수 있다)에 기대지 않고, 이 저장소의 파일이 필요하면 GitHub 최신본을 임시 폴더에 받아 쓴다(`ysm-locate` 블록은 스킬마다 동일).
- `.agents/skills/<name>/SKILL.md`: 이 저장소에서만 쓰는 스킬의 정본(Codex가 읽는 위치). Claude Code는 `.claude/skills/`를 읽으므로 같은 내용을 복사해 두고, 정본을 고친 뒤 `cp -R .agents/skills/. .claude/skills/`로 맞춘다(`validate.sh`가 일치를 검사한다). 명령은 저장소 루트 기준으로 쓴다.
- `baseline/`: 프로젝트에 적용하는 저장소 규칙의 정본. 파일 종류별 처리는 `apply.sh` 머리 주석을 따른다. `agents-skeleton.md`는 AGENTS.md가 없을 때의 뼈대, `conditional-rules.md`는 해당 프로젝트가 자기 지침에 옮겨 쓰는 규칙, `dependabot.yml`은 복사해 고쳐 쓰는 표준이다. `repo-settings.sh`는 GitHub 설정을 점검·적용하며 복사하지 않고 `$src`에서 실행한다.
- `global/`: `agents.md`는 전역 지침의 정본이다. 사용자 승인 후 `apply-global.sh`가 `~/.claude/CLAUDE.md`와 `~/.codex/AGENTS.md`의 마커 구역만 갱신한다. `chat-claude.md`(claude.ai)와 `chat-chatgpt.md`(ChatGPT, 1500자 이내)는 계정 설정에 붙여넣는 대화용 지침이며, `agents.md`와 겹치는 줄은 허용하되 바꿀 때 함께 확인한다. 직업·자기소개 같은 개인 칸은 저장소에 두지 않는다.
- `.claude-plugin/`: Claude Code 마켓플레이스·플러그인 매니페스트.
- `docs/references.md`: 참고한 외부 자료와 가져온 원칙.

## 저장소 규칙

- 이 저장소를 언급하며 새 프로젝트의 기본 셋팅 요청이 오면 `skills/new-project/SKILL.md`를 따른다. 대상은 사용자가 에이전트를 연 작업 폴더이고 이 저장소의 사본이 아니다.
- Cloudflare 배포·관리는 이 저장소에서만 한다(API 토큰은 환경변수나 이 저장소의 `.env`에 둔다). 대상 저장소의 Pages 배포를 요청받으면 `.agents/skills/deploy-cloudflare-pages/SKILL.md`를 따른다. 기준의 정본은 `docs/cloudflare-pages.md`이며 이 내용은 이 저장소에만 두고 `baseline/`·`global/`·대상 저장소 문서로 복사하지 않는다.
- 스킬 이름으로 바꾸는 범위를 구분한다. `*-project` 스킬은 그 프로젝트의 파일·설정만, `*-machine` 스킬(`setup-machine`)은 이 컴퓨터의 전역 파일만 바꾼다. 전역 지침 점검·갱신은 사용자가 `setup-machine`을 부를 때만 한다.
- 전역과 베이스라인에 같은 규칙을 두지 않는다. 판단 기준은 "저장소 없이도 성립하는가"이고, 성립하면 전역이다. 어느 쪽을 고치든 겹치는 문장이 없는지 에이전트가 직접 확인한다.
- 루트의 `.githooks/`, `.claude/settings.json`, `.github/pull_request_template.md`, `.gitignore`, `.editorconfig`, `.gitattributes`, `CLAUDE.md`와 이 파일의 마커 구역은 baseline의 사본이다. 직접 고치지 말고 `baseline/`을 고친 뒤 `sh baseline/apply.sh .`로 갱신한다.
- 공개 저장소이므로 회사 전용 정보는 어디에도 넣지 않는다.
- 셸 스크립트의 출력 문구는 [조건부 규칙](baseline/conditional-rules.md)의 "사용자 문구가 있는 프로젝트" 절을 따른다.

<!-- ysm-baseline:start rev=3530293322 -->
## 공통 작업 규칙

이 구역은 공통 규칙을 적용할 때 자동 갱신된다. 이 구역과 관리 파일(`.githooks/`의 `commit-msg`·`pre-commit`·`pre-push`, PR 템플릿)의 변경·점검은 [출처 저장소](https://github.com/yimsemin/ysm-skills)에 요청한다. 프로젝트 고유 규칙은 마커 밖에 쓴다. `develop`·UI·사용자 문구·로컬 서버가 있으면 출처의 [조건부 규칙](https://github.com/yimsemin/ysm-skills/blob/main/baseline/conditional-rules.md) 중 필요한 내용을 마커 밖에 둔다. 충돌하면 공통 규칙을 우선하되, 프로젝트 규칙에 분명한 이점이 있으면 유지하고 애매하면 사용자에게 묻는다. Git 예외는 이 구역에 정한 선언에 한정한다. 소통·판단·검증은 전역 지침을 따른다. 스킬은 설치되어 있으면 쓰고, 없으면 이 규칙을 따른다. 스킬 절차를 프로젝트 문서에 복사하지 않는다.

### Git

#### 승인과 보호

- stage·commit·push·PR·merge는 사용자가 요청할 때만 한다. 승인은 그 요청에만 유효하며, 프로젝트 구역에 선언한 상시 승인은 예외다. 사용자 소유가 아닌 브랜치에 푸시하려면 사용자 요청이 필요하다.
- force push, 푸시한 이력 수정, 브랜치·태그 강제 삭제, 공유 브랜치의 `reset --hard`는 사용자가 이 대화에서 직접 요청해야 한다. 보호 브랜치·태그에는 `YSM_ALLOW_FORCE=1`이 필요하다. 이미 푸시한 작업 브랜치의 재작성은 `--force-with-lease`로만 한다. 푸시 전 로컬 amend·fixup은 가능하다. `--no-verify`로 훅을 우회하지 않는다.
- `main`과 `develop`(있는 경우)은 PR로만 갱신한다. 첫 커밋과 아래 직행 선언이 `main`의 예외다. 커밋·푸시 전에 `core.hooksPath`를 확인하고 필요하면 `git config core.hooksPath .githooks`를 실행한다. 전용 푸시 검사는 `.githooks/pre-push.local`에 둔다.
- Git 예외는 프로젝트 구역에 한 줄씩 선언한다. `<!-- ysm:direct-main -->`과 이유는 쓰기 권한자가 한 명인 저장소에만 둔다. 이 선언은 `main` 직접 커밋·푸시만 허용한다. 커밋·PR 제목 언어는 `<!-- ysm:commit-lang=ko -->` 또는 `<!-- ysm:commit-lang=en -->`로 선언한다(봇 제외).

#### 작업 브랜치와 병합

- 작업 브랜치(`feat/`·`fix/`·`docs/`·`chore/`·`ci/` + kebab-case)는 대상 저장소의 최신 대상 브랜치에서 만든다. 병렬 작업은 브랜치마다 `git worktree`로 분리한다. PR을 열거나 갱신하기 전에 대상 브랜치의 최신 상태를 반영해 검증한다.
- `develop`은 Cloudflare Pages로 배포하거나 사용자가 요청할 때 두고 이유를 프로젝트 구역에 쓴다. 있으면 작업 브랜치를 만들거나 병합하기 전에 프로젝트 구역(없으면 조건부 규칙)의 `develop` 규칙을 확인한다.
- `develop`이 없으면 `main`에 squash 병합한다. squash 메시지는 PR 제목과 본문을 쓴다. rebase 병합은 금지한다. 끝난 작업 브랜치는 로컬·원격에서 지우고 장기 브랜치는 유지한다. 푸시·병합까지 맡으면 로컬·원격이 일치하고 미커밋 변경이 없는 상태로 마친다.

#### 커밋·PR·릴리스

- 커밋은 의미 단위로 만들고, 같은 목적의 후속 수정은 푸시 전에 amend·fixup으로 합친다.
- 제목은 `<type>(<선택 scope>): <요약>`, 72자 이내로 쓰고 마침표로 끝내지 않는다. 허용 type은 `.githooks/commit-msg`를 따른다. 호환을 깨는 변경은 콜론 앞에 `!`를 붙인다. 필요한 이유는 커밋 본문에 쓴다. GitHub 병합에는 로컬 훅이 실행되지 않으므로 PR 제목에도 같은 기준을 확인한다.
- PR 본문은 `.github/pull_request_template.md`를 따르고 생성 후 확인한다. 커밋 메시지와 PR 본문에서 AI 생성 표식과 co-author 트레일러를 뺀다.
- 버전은 설치·다운로드·재현·배포에 구분이 필요할 때만 쓰고, 아니면 태그·CHANGELOG·GitHub Release를 두지 않는다. 쓰는 프로젝트는 변경 이력의 원본(`CHANGELOG.md` 또는 Release 본문)을 프로젝트 구역에 정한다. `CHANGELOG.md`면 사용자가 알아야 할 변경을 그 PR(직행이면 커밋)에서 `[Unreleased]`에 적는다.
- `main` 병합만으로는 릴리스가 아니다. 버전 변경과 릴리스는 사용자가 요청할 때만 하고 버전·변경 이력·annotated 태그(기존 형식, 없으면 `vX.Y.Z`)·GitHub Release를 함께 반영한다(`release-project`).

### 안전

- 공개 가능한 저장소를 유지한다. `.env`, 키·토큰, 개인정보, 개인 절대경로, 개인 취향·운영 데이터, 실제 업무 문서를 저장소에 넣거나 읽어 출력하지 않는다. 환경변수 예시는 값이 없는 `.env.example`만 둔다.
- GitHub Actions는 최상위에 `permissions: contents: read`를 두고 필요한 job에만 쓰기 권한을 준다. `pull_request_target` 사용과 포크 PR에 시크릿 노출을 금지한다.

### 문서

- 루트에는 `README.md`·`AGENTS.md`·`LICENSE`처럼 관례상 필요한 파일만 두고 나머지 문서(사용자가 넣은 입력 문서 포함)는 `docs/`에 둔다.
- 규칙과 사실은 한 곳에 쓰고, 다른 곳에서는 필요할 때만 링크한다. 문서 역할을 나누고 기존 문서에 합치는 것을 우선한다. README는 개요·사용법을, 로드맵은 남은 일만 담되, 전체 기능표(완료·개발 예정·계획 없음)는 둘 수 있고 그 아래 세부 설명은 개발 예정만 쓴다. 날짜를 붙인 현재 수준 표는 두지 않는다.
- `CONTRIBUTING.md`는 외부 기여자용 최소 안내만 둔다.
- 다음에도 쓸 교훈만 문서나 스킬에 남긴다.

### 코드와 테스트

- 중요한 동작과 회귀를 테스트한다. 극단 상황·중복·구현 세부 테스트는 제외하며 빠른 실행만으로 테스트를 남길 이유가 되지 않는다. 통과를 위해 기대값을 현재 결과에 맞추지 않는다.
- 변경으로 쓰지 않게 된 코드·스타일·의존성·테스트는 함께 지운다.

### 의존성과 환경

- 의존성·가상환경·캐시·데이터·설정·로그·결과물을 프로젝트 안에 두어 폴더만으로 복원할 수 있게 한다. 전역·스크래치패드·에이전트 메모리 등 폴더 밖 저장은 사용자가 명시적으로 고른 경우만 허용한다. 작업 중 만들고 지우는 임시 파일은 예외다. 개인·운영 데이터는 폴더 안에 두되 Git에서 제외한다.
- Node 도구는 `package.json`의 `devDependencies`와 `npx`, Python은 `uv`와 프로젝트 `.venv`를 쓴다. 런타임 버전은 `.node-version`과 `.python-version`에만 고정한다. Node는 새로 정할 때 최신 LTS 메이저, Python은 의존성이 모두 지원하는 최신 안정 마이너까지 적는다. 최신 패치는 설치 도구가 받는다. `mise.toml`은 두지 않는다.
- 매니페스트나 워크플로가 있는 활성 저장소에는 출처의 `baseline/dependabot.yml`을 복사해 `.github/dependabot.yml`을 둔다(보관했거나 1년 넘게 커밋이 없으면 제외). Dependabot PR은 요청 시에만 병합하고 해당 브랜치를 지운다. 자동 병합은 금지한다.
- macOS와 Windows에서 동작하는 경로와 LF를 쓴다(`.cmd`는 CRLF).

### 점검

- 방향 전환·큰 변경·커밋 묶음·릴리스 뒤에는 요청이 없어도 바뀐 범위의 문서(낡은 정보·중복·모순·사족, `audit-docs`), 코드·테스트(구조·중복·미사용, 단언 없거나 항상 통과하는 테스트, `tidy-code`), 사용자 문구(`audit-messages`)를 점검한다. 이번 변경이 만든 문제는 고쳐 보고하고, 그 밖의 문제는 제안만 한다. 언어 추가 전에도 문구를 점검한다.
<!-- ysm-baseline:end -->
