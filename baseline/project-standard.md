# 프로젝트 적용 표준

이 표준은 프로젝트에서 함께 지켜야 할 기준과 저장소 설정의 원본이다. 개인의 작업·보고 방식은 각 기기의 전역 지침에서 관리한다. 적용은 [`adopt-project`](../skills/adopt-project/SKILL.md), 프로젝트별 기준 작성은 [프로젝트 운영 기준 가이드](../docs/project-operating-guide.md)를 따른다.

| 구분 | 적용 기준 |
| --- | --- |
| 공통 관리 | `AGENTS.md`의 [관리 구역](agents-block.md), [.githooks](managed/.githooks), [PR 템플릿](managed/.github/pull_request_template.md)는 원본에 맞춘다. 훅은 클론마다 활성화한다. |
| 적용 대상에 필수 | 외부 PR을 받거나 PR을 필수로 쓰는 저장소는 [기여 검사](managed/.github/workflows/ysm-contribution.yml)를 적용한다. Dependabot이 지원하는 의존성 또는 외부 GitHub Actions를 실제로 쓰는 활성 저장소는 [Dependabot 설정](dependabot.yml)을 적용한다. 보관했거나 마지막 커밋이 1년을 넘긴 저장소는 제외한다. |
| 처음 적용하거나 프로젝트에 맞춤 | [초기 파일](seed)은 없을 때 만들고, 기존 파일의 차이를 확인한다. `.gitignore`에는 빠진 공통 규칙을 보탠다. Dependabot의 패키지 생태계·경로·대상 브랜치는 프로젝트에 맞추고, 허용된 업데이트 제외의 이유를 설정에 기록한다. |
| 프로젝트에서 선택 | [`develop`, 버전과 변경 이력, UI, 사용자 문구, 로컬 서버](conditional-rules.md)는 해당할 때만 적용한다. |

공통 작업 규칙의 **유지관리자 검토**는 유지관리자가 직접 검토하거나, 위임받은 담당자가 저장소별 승인 범위 안에서 PR마다 변경 범위·호환성·필수 검사 결과를 확인하는 경우를 포함한다. 보완은 해당 의존성 업데이트에 필요한 최소 변경으로 한정하고, 변경 후 검사를 다시 확인한다. **자동 병합 금지**는 GitHub의 자동 병합 기능이나 개별 검토 없는 일괄 병합을 사용하지 않는다는 뜻이다. 필요한 승인이나 검사를 충족하지 못한 PR은 병합하지 않는다.

## Git 예외와 프로젝트별 설정

- 쓰기 권한자가 한 명일 때만 `<!-- ysm:direct-main -->`과 이유를 프로젝트 구역에 둔다. 이 선언은 `main` 직접 커밋·푸시를 허용한다. 커밋·PR 제목 언어는 프로젝트별 작성 권장 사항으로 둔다. 커밋 훅은 제목 유형과 길이를 검사한다.
- 푸시한 작업 브랜치의 이력을 바꾸기로 했다면 `--force-with-lease`를 사용한다. 보호 브랜치·태그를 강제로 변경할 때는 팀이 정한 승인과 `YSM_ALLOW_FORCE=1`이 필요하다. 프로젝트의 전용 푸시 검사는 `.githooks/pre-push.local`에 두며 `noreply` 이메일 검사는 클론별로 선택한다.
- 작업 범위와 반영 대상이 승인되면 [전역 작업 지침](../global/agents.md#프로젝트에서-일할-때)에 따라 그 범위 안의 스테이징·커밋·푸시·PR·병합을 단계마다 다시 승인받지 않는다. 보호 규칙 변경·강제 변경·운영 배포·별도 릴리스는 각각의 승인 요건을 그대로 적용한다.
- `develop`을 쓰지 않는 저장소는 PR을 `main`에 squash 병합한다. `develop`을 쓰는 저장소는 [조건부 규칙](conditional-rules.md#develop-브랜치가-있는-프로젝트)의 `develop` 검증과 `develop` → `main` 릴리스 경로를 따른다. GitHub Actions에서는 `pull_request_target`을 쓰지 않는다.
- `develop`을 쓰더라도 기본 브랜치에서만 읽고 실행 동작에는 영향이 없는 설정은 운영 배포·별도 릴리스를 일으키지 않고 `develop`의 다른 변경을 포함하지 않는다고 확인한 경우, 해당 설정만 담은 PR로 기본 브랜치에 반영할 수 있다. Git 훅·필수 검사·승인은 유지하고, 필요한 `main` → `develop` 동기화는 저장소 규칙을 따른다.
- 저장소 내부 작업 브랜치에는 `feat/`, `fix/`, `docs/`, `chore/`, `ci/`와 kebab-case를 권장한다. 포크 브랜치 이름은 기여 검사에 영향을 주지 않는다. 병합된 작업 브랜치의 자동 삭제 여부는 프로젝트에서 정하고 장기 브랜치는 보호한다.

## 기여 검사 적용

- 로컬 훅은 커밋 메시지의 AI 작성 표식·트레일러·세션 링크를 정리한다. GitHub 기여 검사는 작성자와 봇 모두의 PR 제목·본문과 포함 커밋 전체에서 같은 종류의 표식을 확인한다. 250개 초과 PR과 merge queue는 GitHub 커밋 비교 API를 사용한다.
- `main`과 `develop`을 포함한 모든 대상 브랜치의 PR 제목은 `<type>(<선택 scope>): <요약>`으로 쓰고, 로컬 커밋 제목과 같이 72자 이내로 작성하며 끝에 마침표를 붙이지 않는다. squash 병합 시 PR 제목·본문을 사용하고, 병합 화면에서 메시지를 바꾸면 유지관리자가 최종 메시지를 확인한다.
- 릴리스 PR 제목은 `chore(release): v0.1.0`처럼 쓴다. Dependabot 보안 PR은 `target-branch`가 기본 브랜치와 다르면 해당 항목의 제목 접두사를 상속하지 않는다. 제목이 규칙에 맞지 않으면 유지관리자가 검토할 때 `fix(deps): Update example to 1.2.3`처럼 고치고 다시 실행된 검사를 확인한다.
- 첫 적용 때 `apply.sh --with-contribution`으로 Actions 탭에 표시되는 `Contribution` 워크플로를 설치한다. 외부 PR을 받지 않는 1인 직행 저장소는 로컬 훅을 기본으로 쓰며, 이미 설치한 워크플로는 계속 관리한다.
- `repo-settings.sh --only protection`으로 브랜치 보호를 먼저 점검한다. 기본 브랜치에 반영된 워크플로와 같은 정의를 사용한 정상 PR에서 최근 7일 이내에 검사가 성공하면, `--only contribution`으로 PR 필수 보호 브랜치에 필수 상태 검사 `ysm-contribution-policy`를 연결한다. 표시 이름도 워크플로 정의에 포함되므로, 연결에 필요한 성공 기록이 없다면 최신 워크플로가 포함된 PR에서 실행한다. 프로젝트의 기존 빌드·테스트 검사도 유지한다.
- `pull_request`는 PR 변경이 포함된 워크플로 정의를 사용한다. 독립 승인자가 실제로 있는 PR 필수 브랜치에서는 해당 브랜치의 [`CODEOWNERS`](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners)에 기여 검사 워크플로와 `CODEOWNERS` 자체를 지정하고 소유자 승인을 요구한다. `CODEOWNERS`에 지정된 사람이 해당 PR을 승인할 수 있는지 확인한다.
- 1인 저장소도 PR과 기여 검사를 유지할 수 있다. 사람의 필수 승인 수는 0으로 두고 코드 소유자 승인과 마지막 푸시의 독립 승인 요구는 해제한다. 유지관리자는 기여 검사 정의와 `CODEOWNERS`의 변경을 병합 전에 직접 검토한다. `repo-settings.sh --only protection`은 쓰기 권한자 수로 충족할 수 없는 기존 승인 설정을 표시한다. 기존 승인 요건의 완화는 별도 확인 후 적용한다.
- 공개 저장소의 포크 워크플로는 최소한 모든 첫 기여자에게 실행 승인을 요구한다. 이미 모든 외부 기여자에게 승인을 요구하면 그 정책을 유지한다. 승인 범위를 바꾸려면 `repo-settings.sh --only security --fork-approval`에 `first_time_contributors` 또는 `all_external_contributors`를 명시한다. 실행 승인과 PR 병합 검토는 별개다.
- `main` 직행에는 로컬 훅을 사용한다. 직접 푸시를 GitHub에서 커밋 메시지 기준으로 차단해야 하는 저장소는 지원 플랜에서 [커밋 메타데이터 ruleset](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/creating-rulesets-for-a-repository#adding-metadata-restrictions)을 필요한 보호 브랜치에 선택적으로 적용한다.

## 프로젝트 전용 의존성

- 설치 또는 실행에 필요한 버전·설정·잠금 파일은 프로젝트에서 관리한다. 프로젝트가 설치한 의존성·런타임 사본·가상환경·패키지 캐시·빌드 결과·로그는 프로젝트 폴더에 두고 생성 파일은 Git에서 제외한다. 기기별 절대 경로를 담은 설정을 생성한다면 기존 설치 안내에 재생성 명령을 적는다. 시스템에서 여러 프로젝트가 공유하는 도구와 런타임은 공용 설치의 수명 주기를 따른다.
- 설치·실행 문서와 스크립트는 모든 기여자가 같은 위치에 설치하도록 경로를 정한다. 예를 들어 npm은 `node_modules/`와 프로젝트 `.cache/npm/`을 쓰고, uv는 `.venv/`, 프로젝트 `.cache/uv/` 및 uv가 내려받는 런타임의 프로젝트 경로를 사용한다. npm의 `npm_config_cache`, uv의 `UV_CACHE_DIR`·`UV_PYTHON_INSTALL_DIR`은 프로젝트 실행 범위에서만 설정한다.
- 기존 전역 설치물과 공유 캐시는 다른 프로젝트에서도 쓸 수 있다. 먼저 프로젝트 경로에 다시 설치하고 검증한 뒤, 기존 항목의 제거 여부는 별도로 결정한다.

## 기존 프로젝트 이관

개인 작업 기준을 계속 적용하려는 사용자는 먼저 각 기기에서 `setup-machine`으로 전역 지침을 갱신한다. 프로젝트 이관은 별도로 승인받아 진행한다.

현재 관리 구역, `AGENTS.md`의 프로젝트 구역, 연결된 운영 문서, 훅을 비교한다. 관리 구역 안에 별도로 작성한 협업 약속이나 프로젝트 고유 제약은 구역 밖이나 연결 문서로 옮기는 변경을 승인받은 뒤 관리 구역을 교체한다. 출처를 확인하기 어려운 문장은 보존할 후보로 표시한다. 프로젝트 구역에 직접 적은 기존 내용과 전용 검사는 의미와 영향 범위를 확인하고 승인받아 정리한다.

커밋된 이전 표준 사본은 자동 갱신한다. 출처가 확인되지 않는 기존 훅·PR 템플릿·워크플로는 `DIFFERS`로 보고하고 보존한다.

Husky나 `.git/hooks`의 전용 훅이 있으면 기존 실행 경로를 유지하면서 문서와 공통 파일부터 적용할 수 있다. 이미 `.githooks`에 전용 검사를 직접 넣었다면 `apply.sh --keep-hooks`로 같은 방식으로 진행한다. 검사 이관과 검증을 마친 뒤 `--replace-hooks`로 전환한다.

## 적용한 저장소 일괄 갱신

이미 적용한 프로젝트는 “ysm-skills 보고 베이스라인 갱신해줘”라고 요청한다. 깨끗한 정본 체크아웃에서 `sh tools/refresh-projects.sh --update <폴더>...`로 기존 관리 파일의 사전 점검, 갱신, 적용 후 검증을 한 번에 진행한다. 실행 중 같은 정본 커밋을 사용하고, 스테이징하지 않은 `AGENTS.md` 관리 구역 밖 편집은 보존한다. 결과에는 갱신·최신 개수와, 해당하는 경우에만 충돌(`REVIEW`), 첫 적용 필요(`NONE`), 오류(`ERROR`)가 표시된다.

미리보기만 하려면 `--update`를 뺀다. 별도로 검토한 계획을 적용하려면 `--apply --source-commit <미리 본 정본 커밋>`을 붙인다. 기여 검사 최초 설치는 적용 범위를 확인한 뒤 `apply.sh --with-contribution`으로 진행한다. 훅 활성화, 초기 파일, Dependabot, GitHub 설정은 각각 해당 범위의 적용을 요청받았을 때 점검한다.

## GitHub 저장소 점검

- `sh tools/check-projects.sh [소유자/저장소 ...]`는 기본 브랜치의 관리 파일을 점검한다. `CURRENT`는 비교한 파일이 최신이라는 뜻이다. 베이스라인 적용 저장소에 기여 검사 워크플로가 없으면 `기여 검사 미설치`를 함께 표시한다. 브랜치 보호와 로컬 훅 활성화는 각각 아래 명령과 `apply.sh --check`로 확인한다.
- `sh baseline/repo-settings.sh <소유자/저장소>`는 GitHub 설정을 점검한다. 브랜치 보호는 변경이 필요한 항목과 현재값에서 목표값으로의 변화를 표시한다. `--only protection`이나 `--only contribution`으로 범위를 좁힐 수 있고, 실제 적용에는 `--apply`를 붙인다.

## 전체 조사에서 조치 판단

- 조사 기준은 프로젝트의 현재 상태다. 적용 대상인 공통 규칙·Git 훅·GitHub 정책을 충족하지 않는 경우에 조치를 권한다. 최초 적용 여부나 운영 방식의 선택이 필요하면 결정 항목으로 표시한다.
- 문구·양식·표시 이름이나 조사 도구 자체의 변경은 프로젝트에 필요한 조치가 있을 때만 요약에 나타난다. 파일 비교 결과는 갱신 미리보기에 참고할 수 있도록 근거에 남긴다.
- 기존 프로젝트에서 갱신이 필요한 배포본은 변경과 같은 커밋에서 [관리 파일 이력](managed-history.txt)에 `require <경로> <이전 식별자>`를 추가한다. 식별자는 Git blob ID 또는 `AGENTS.md`의 `rev=<본문 cksum>`이다. 알려진 이전 배포본은 해당 기록과 파일 상태를 기준으로 판단하며, 식별할 수 없는 사본은 확인 대상으로 표시한다.
