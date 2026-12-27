# AGENTS.md

## 프로젝트

- **의도**: 여러 컴퓨터와 새 프로젝트에서 에이전트(Claude Code, Codex) 작업환경을 같은 기준으로 자동 세팅하는 스킬·베이스라인 저장소.
- **사용자**: 이 저장소를 쓰는 개인과 팀(비개발자 포함). git 사용을 권장한다.
- **성공 기준**: `adopt-project`로 빈 폴더에 공통 설정을 적용하고 기존 프로젝트는 변경 범위를 확인해 안전하게 갱신한다.
- **하지 않을 것**: 등급·권한 체계, 회사 전용 자료(스킬에 넣지 않는다), ChatGPT 웹용 내보내기.

## 실행과 검증

```sh
sh tools/validate.sh                       # 스킬 형식·셸 문법·루트 사본 일치·비밀값 검사
uv run tools/collect-utterances.py          # 내 발언과 직전 답변 수집(분석 절차는 analyze-utterances 스킬)
uv run tools/collect-utterances.test.py     # 발언 수집 회귀 테스트(임시 폴더 사용)
node --test tools/ci-scope.test.mjs       # CI 변경 범위 분류 회귀 테스트
sh baseline/apply.sh --dry-run <폴더>      # 베이스라인 적용 미리보기
sh baseline/apply.sh --check <폴더>        # 공통 규칙과 Git 훅의 적용 상태
sh global/apply-global.sh --check          # 이 컴퓨터의 전역 지침 상태
sh global/apply-push-guard.sh --check      # 이 컴퓨터의 함께 쓰는 저장소 푸시 보호 상태
sh baseline/repo-settings.sh <소유자/저장소>   # GitHub 병합 방식·브랜치 보호·보안 설정 점검(--apply로 맞춤)
sh tools/check-projects.sh                 # GitHub 기본 브랜치의 관리 파일 점검
sh tools/refresh-projects.sh <폴더>...      # 기존 관리 파일 일괄 미리보기 (--update로 갱신)
sh tools/test-hooks.sh                     # 훅 회귀 테스트(임시 저장소에서 차단·허용, 실행 권한 설치 확인)
sh tools/test-apply.sh                     # 규칙 적용·점검 회귀 테스트(jq 필요, 없으면 CI 결과로 확인)
```

## 작업 방식

- 작업 브랜치 없이 `main`에서 바로 커밋한다(베이스라인의 보호 브랜치 규칙 예외 선언, 쓰기 권한자가 한 명인 저장소). 외부 기여는 포크한 저장소의 PR로 받는다.
<!-- ysm:direct-main -->
- 커밋·PR 제목은 영어로 쓰는 것을 권장한다.
- 기술 CI는 `main` 반영 후 한 번 실행한다. 설명·지침 문구만 바뀌면 기술 검사를 생략한다. 설치·적용·훅 동작을 바꾸면 Windows에서도 회귀 검사를 실행하고, macOS는 필요할 때 Mac에서 직접 확인한다.
- 이 저장소는 버전을 쓰지 않는다. Claude Code가 Git 커밋을 기준으로 플러그인을 갱신하도록 `.claude-plugin/`의 두 매니페스트에서 `version`을 생략한다.

## 파일 구조

- `skills/<name>/SKILL.md`: 플러그인으로 배포해 어느 프로젝트에서나 쓰는 오픈 표준 스킬. 폴더명 = `name`(영문 kebab-case), `description`은 한영 키워드 병기, 본문은 한국어. 로컬 저장소나 설치된 플러그인 사본(낡을 수 있다)에 기대지 않고, 이 저장소의 파일이 필요하면 GitHub 최신본을 임시 폴더에 받아 쓴다(`ysm-locate` 블록은 스킬마다 동일).
- `.agents/skills/<name>/SKILL.md`: 이 저장소에서만 쓰는 스킬의 정본(Codex가 읽는 위치). Claude Code는 `.claude/skills/`를 읽으므로 같은 내용을 복사해 두고, 정본을 고친 뒤 `cp -R .agents/skills/. .claude/skills/`로 맞춘다(`validate.sh`가 일치를 검사한다). 명령은 저장소 루트 기준으로 쓴다.
- `baseline/`: [프로젝트 적용 표준](baseline/project-standard.md), 공통 설정, 조건부 규칙의 정본. 파일 적용 방식은 `apply.sh` 머리 주석을 따른다. `repo-settings.sh`는 GitHub 설정을 점검·적용하며 `$src`에서 실행한다.
- `global/`: `agents.md`는 전역 지침의 정본이다. 사용자 승인 후 `apply-global.sh`가 `~/.claude/CLAUDE.md`와 `~/.codex/AGENTS.md`(`~/.codex-second`가 있으면 그 `AGENTS.md`도)의 마커 구역만 갱신한다. `push-guard.sh`는 함께 쓰는 저장소(원격 소유자가 내 계정이 아닌 저장소)로 보내는 위험한 푸시를 막는 훅이고, `apply-push-guard.sh`가 전역 Git 설정에 설치한다. `chat-claude.md`(claude.ai)와 `chat-chatgpt.md`(ChatGPT, 1500자 이내)는 계정 설정에 붙여넣는 대화용 지침이며, `agents.md`와 겹치는 줄은 허용하되 바꿀 때 함께 확인한다. 직업·자기소개 같은 개인 칸은 저장소에 두지 않는다.
- `.claude-plugin/`: Claude Code와 Codex가 함께 읽는 마켓플레이스·플러그인 매니페스트. 저장소 루트의 `skills/`를 배포한다.
- `docs/references.md`: 참고한 외부 자료와 가져온 원칙.

## 저장소 규칙

- 새 패키지의 추가·업데이트가 필요해지면 설치 명령 전에 [패키지 설치 전 점검](.agents/skills/review-package-install/SKILL.md)을 적용한다. 빌드·테스트를 고치다가 설치가 필요해진 경우도 같다. 기존 잠금 파일의 버전 그대로 설치하거나 소스만 읽을 때는 생략한다.
- 새 프로젝트의 기본 설정이나 기존 프로젝트의 규칙 갱신 요청에는 `skills/adopt-project/SKILL.md`를 따른다. 대상은 사용자가 작업하는 프로젝트 폴더다. 목적과 운영 기준을 정하는 요청에는 [프로젝트 운영 기준 가이드](docs/project-operating-guide.md)를 쓴다.
- Cloudflare Pages 배포·관리는 이 저장소의 [Pages 기준](docs/cloudflare-pages.md)과 `deploy-cloudflare-pages` 스킬을 따른다. Workers로 운영하기로 정한 서비스는 [Workers 기준](docs/cloudflare-workers.md)과 설치형 [`deploy-cloudflare-workers` 스킬](skills/deploy-cloudflare-workers/SKILL.md)을 따른다. 두 기준은 `baseline/`·`global/`·대상 저장소로 복제하지 않고, 서비스별 설정과 검증 기록은 담당 저장소에 둔다.
- 과거 대화나 수집한 발언을 참고하라는 요청("참고해서 해줘" 등)에는 `.agents/skills/analyze-utterances/SKILL.md`를 따른다.
- 스킬 이름으로 바꾸는 범위를 구분한다. `*-project` 스킬은 그 프로젝트의 파일·설정만, `*-machine` 스킬(`setup-machine`)은 이 컴퓨터의 전역 파일만 바꾼다. 전역 지침 점검·갱신은 사용자가 `setup-machine`을 부를 때만 한다.
- 내 기기에서 소통·판단·작업하는 방식은 전역 지침에 두고, 협업자 모두가 지켜야 할 기준과 자동화는 프로젝트 적용 표준에 둔다. 어느 쪽을 고치든 중복 여부를 확인한다.
- 관리 파일을 갱신할 때 이전 정본의 경로와 Git blob ID를 `baseline/managed-history.txt`에 남긴다. `agents-block.md`는 이전 본문의 `cksum` 값을 기록한다. 루트의 `.githooks/`, `.claude/settings.json`, `.gitignore`, `.editorconfig`, `.gitattributes`, `CLAUDE.md`와 이 파일의 마커 구역은 baseline의 사본이다. `baseline/`의 원본을 고친 뒤 `sh baseline/apply.sh .`로 갱신한다.
- 공개 저장소이므로 회사 전용 정보는 어디에도 넣지 않는다.
- 셸 스크립트의 출력 문구는 [조건부 규칙](baseline/conditional-rules.md)의 "사용자 문구가 있는 프로젝트" 절을 따른다.

<!-- ysm-baseline:start rev=3136399305 -->
## 공통 작업 규칙

이 구역은 [`ysm-skills` 프로젝트 적용 표준](https://github.com/yimsemin/ysm-skills/blob/main/baseline/project-standard.md)에 따라 갱신한다. 프로젝트 고유 규칙과 채택한 [조건부 기준](https://github.com/yimsemin/ysm-skills/blob/main/baseline/conditional-rules.md)은 관리 구역 밖에 둔다.

- Git 훅은 `core.hooksPath=.githooks`로 활성화한다. 커밋 메시지와 PR 제목·본문에는 기여자와 봇 모두 AI 표식·트레일러를 넣지 않는다.
- 저장소 내부 작업 브랜치는 `feat/`, `fix/`, `docs/`, `chore/`, `ci/` 뒤에 kebab-case를 권장한다. 커밋·PR 제목은 `<type>(<선택 scope>): <요약>` 형식을 따른다.
- `main`과 `develop`은 PR로 갱신한다. `main`의 첫 커밋과 쓰기 권한자가 한 명인 저장소의 직행 선언은 예외다. 보호 브랜치와 태그의 강제 변경은 팀의 승인과 [표준에 명시된 보호 절차](https://github.com/yimsemin/ysm-skills/blob/main/baseline/project-standard.md#git-예외와-프로젝트별-설정)를 따른다.
- Dependabot이 지원하는 의존성 또는 외부 GitHub Actions를 실제로 사용하는 활성 저장소에는 Dependabot을 설정한다. Dependabot PR은 유지관리자가 검토 후 승인해 병합하고 작업 브랜치를 정리한다. 자동 병합은 금지한다.
- 프로젝트 전용 의존성, 가상환경, 캐시와 생성물을 프로젝트 폴더에 둔다. 폴더를 삭제하면 프로젝트 전용 설치물과 파일도 함께 삭제되는 구성을 유지한다.
- 기술 CI는 [자동 검증 범위](https://github.com/yimsemin/ysm-skills/blob/main/docs/project-operating-guide.md#자동-검증-범위-정하기)에 따라 최소로 실행한다. 문서와 설명 문구만 바뀌면 생략하고, 같은 검사를 PR·병합·태그마다 반복하지 않는다.
- 비밀값과 개인·운영 데이터는 Git에 넣지 않는다. GitHub Actions는 기본 읽기 권한을 쓰고 필요한 작업에만 쓰기 권한을 준다. 포크 PR에 시크릿을 노출하지 않는다.
<!-- ysm-baseline:end -->
