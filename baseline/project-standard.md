# 프로젝트 적용 표준

이 표준은 프로젝트에서 함께 지켜야 할 기준과 저장소 설정의 원본이다. 개인의 작업·보고 방식은 각 기기의 전역 지침에서 관리한다. 적용은 [`adopt-project`](../skills/adopt-project/SKILL.md), 프로젝트별 기준 작성은 [프로젝트 운영 기준 가이드](../docs/project-operating-guide.md)를 따른다.

| 구분 | 적용 기준 |
| --- | --- |
| 공통 관리 | `AGENTS.md`의 [관리 구역](agents-block.md), [.githooks](managed/.githooks), [PR 템플릿](managed/.github/pull_request_template.md), [기여 검사](managed/.github/workflows/ysm-contribution.yml)는 원본에 맞춘다. 훅은 클론마다 활성화한다. |
| 적용 대상에 필수 | 매니페스트나 워크플로가 있는 활성 GitHub 저장소는 [Dependabot 설정](dependabot.yml)을 적용한다. 보관했거나 마지막 커밋이 1년을 넘긴 저장소는 제외한다. GitHub 저장소의 병합·보호·보안 설정은 [`repo-settings.sh`](repo-settings.sh)로 확인한다. |
| 처음 적용하거나 프로젝트에 맞춤 | [초기 파일](seed)은 없을 때 만들고, 기존 파일의 차이를 확인한다. `.gitignore`에는 빠진 공통 규칙을 보탠다. Dependabot의 패키지 생태계·경로·대상 브랜치는 프로젝트에 맞추고, 허용된 업데이트 제외의 이유를 설정에 기록한다. |
| 프로젝트에서 선택 | [`develop`, 버전과 변경 이력, UI, 사용자 문구, 로컬 서버](conditional-rules.md)는 해당할 때만 적용한다. |

## Git 예외와 프로젝트별 설정

- 쓰기 권한자가 한 명일 때만 `<!-- ysm:direct-main -->`과 이유를 프로젝트 구역에 둔다. 이 선언은 `main` 직접 커밋·푸시를 허용한다. 커밋·PR 제목 언어는 `<!-- ysm:commit-lang=ko -->` 또는 `<!-- ysm:commit-lang=en -->`으로 정할 수 있다. 커밋 훅은 제목 유형과 길이도 검사한다.
- 푸시한 작업 브랜치의 이력을 바꾸기로 했다면 `--force-with-lease`를 사용한다. 보호 브랜치·태그를 강제로 변경할 때는 팀이 정한 승인과 `YSM_ALLOW_FORCE=1`이 필요하다. 프로젝트의 전용 푸시 검사는 `.githooks/pre-push.local`에 두며 `noreply` 이메일 검사는 클론별로 선택한다.
- `develop` 없이 PR을 병합할 때는 squash를 사용한다. `develop`을 쓰는 경우 [조건부 규칙](conditional-rules.md#develop-브랜치가-있는-프로젝트)을 따른다. GitHub Actions에서는 `pull_request_target`을 쓰지 않는다.
- 작업 브랜치는 `feat/`, `fix/`, `docs/`, `chore/`, `ci/` 뒤에 소문자·숫자·하이픈을 쓰는 kebab-case로 정한다. 같은 저장소에서 `develop`과 `main` 또는 기본 브랜치 사이를 동기화하거나 Dependabot이 `dependabot/` 브랜치를 만들면 운영용 이름을 쓴다. 프로젝트에서 이미 쓰는 릴리스·자동화 브랜치는 승인 후 `.github/ysm-contribution.json`에 등록한다.

## 기여 검사 적용

커밋 메시지의 AI 트레일러 금지는 모든 기여자에게 적용한다. GitHub에서 커밋 메시지 제한을 지원하면 관리자가 [커밋 메타데이터 ruleset](https://docs.github.com/en/enterprise-cloud@latest/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/creating-rulesets-for-a-repository#using-regular-expressions-for-commit-metadata)을 적용한다. 저장소 전체 브랜치를 대상으로 하고 우회 대상을 비워 둔다. 규칙은 관리 `commit-msg` 훅이 다루는 AI 표식·트레일러와 맞춘다.

보호 브랜치에서는 `ysm-contribution-policy`를 GitHub Actions의 필수 검사로 둔다. 워크플로를 기본 브랜치에 반영하고 정상 PR에서 한 번 실행한 뒤 `repo-settings.sh`로 점검·적용한다. PR 제목·본문, 커밋 메시지, 작업 브랜치 이름을 검사하며 포크 PR에서 가져온 코드의 실행 없이 GitHub 메타데이터를 읽는다. 250개를 넘는 PR과 merge queue는 GitHub 커밋 비교 API로 전체 커밋 메시지를 확인한다.

브랜치 예외가 필요한 경우 아래처럼 대상 브랜치에 설정을 반영한다. `branchPrefixes`는 작업에 필요한 추가 접두사, `botBranches`는 자동화 계정별 접두사다. 접두사는 `/`를 빼고 적는다. 워크플로는 PR이 대상으로 삼은 커밋의 설정을 읽는다. AI 검사는 작성자·봇 모두에게 적용한다.

```json
{
  "branchPrefixes": ["release", "hotfix"],
  "botBranches": { "renovate[bot]": "renovate" }
}
```

PR 검사의 강제 범위는 PR을 필수로 둔 보호 브랜치다. 커밋 메타데이터 제한이 없는 저장소에서는 직접 푸시와 일반 병합의 최종 메시지를 로컬 훅과 병합 전 확인으로 보완한다. 기여 검사나 브랜치 예외 파일을 변경하는 PR은 유지관리자가 그 변경도 검토한다. 첫 적용 때 열린 PR과 자동화 브랜치를 확인하고, merge queue를 쓰면 대기열에서도 검사 결과가 보고되는지 확인한다.

## 프로젝트 전용 의존성

- 설치 또는 실행에 필요한 버전·설정·잠금 파일은 프로젝트에서 관리한다. 프로젝트가 설치한 의존성·런타임 사본·가상환경·패키지 캐시·빌드 결과·로그는 프로젝트 폴더에 두고 생성 파일은 Git에서 제외한다. 시스템에서 여러 프로젝트가 공유하는 도구와 런타임은 공용 설치의 수명 주기를 따른다.
- 설치·실행 문서와 스크립트는 모든 기여자가 같은 위치에 설치하도록 경로를 정한다. 예를 들어 npm은 `node_modules/`와 프로젝트 `.cache/npm/`을 쓰고, uv는 `.venv/`, 프로젝트 `.cache/uv/` 및 uv가 내려받는 런타임의 프로젝트 경로를 사용한다. npm의 `npm_config_cache`, uv의 `UV_CACHE_DIR`·`UV_PYTHON_INSTALL_DIR`은 프로젝트 실행 범위에서만 설정한다.
- 기존 전역 설치물과 공유 캐시는 다른 프로젝트에서도 쓸 수 있다. 먼저 프로젝트 경로에 다시 설치하고 검증한 뒤, 기존 항목의 제거 여부는 별도로 결정한다.

## 기존 프로젝트 이관

개인 작업 기준을 계속 적용하려는 사용자는 먼저 각 기기에서 `setup-machine`으로 전역 지침을 갱신한다. 프로젝트 이관은 별도로 승인받아 진행한다.

현재 관리 구역, `AGENTS.md`의 프로젝트 구역, 연결된 운영 문서, 훅을 비교한다. 관리 구역 안에 별도로 작성한 협업 약속이나 프로젝트 고유 제약은 구역 밖이나 연결 문서로 옮기는 변경을 승인받은 뒤 관리 구역을 교체한다. 출처를 확인하기 어려운 문장은 보존할 후보로 표시한다. 프로젝트 구역에 직접 적은 기존 내용과 전용 검사는 의미와 영향 범위를 확인하고 승인받아 정리한다.

Husky나 `.git/hooks`의 전용 훅이 있으면 기존 실행 경로를 유지하면서 문서와 공통 파일부터 적용할 수 있다. 이미 `.githooks`에 전용 검사를 직접 넣었다면 `apply.sh --keep-hooks`로 같은 방식으로 진행한다. 검사 이관과 검증을 마친 뒤 `--replace-hooks`로 전환한다. GitHub에서 PR을 요구하는 브랜치는 최신 기여 검사 워크플로가 반영되고 첫 PR 검사가 성공하기 전까지 기존 보호 설정을 유지한다.
