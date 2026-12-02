---
name: adopt-project
description: Apply, inspect or update the ysm project baseline in an empty folder or an existing repository. Covers Git hooks, the AGENTS.md managed block, seed files, applicable Dependabot and GitHub settings. 새 프로젝트 기본 설정, 기존 프로젝트 공통 규칙 적용·점검·갱신, 베이스라인 이관.
---

# adopt-project

사용자가 작업하는 프로젝트 폴더의 공통 설정을 적용·점검한다. 프로젝트 목적, 스택, 조건부 규칙을 먼저 정하고 싶다면 [프로젝트 운영 기준 가이드](../../docs/project-operating-guide.md)를 별도로 사용한다.

## 1. 정본과 대상 확인

<!-- ysm-locate:start -->
```sh
src="$(mktemp -d)/ysm-skills"
gh repo clone yimsemin/ysm-skills "$src" -- --depth 1 -q 2>/dev/null \
  || git clone --depth 1 -q https://github.com/yimsemin/ysm-skills "$src"
```
<!-- ysm-locate:end -->

한 요청에서 정본은 한 번만 받는다. 셸 호출 사이에는 절대 경로를 재사용하고, 같은 배치의 모든 대상에 같은 커밋을 사용한다. 정본을 받지 못하면 보고하고 적용을 멈춘다.

## 2. 이미 적용한 프로젝트 갱신

- `sh "$src/tools/refresh-projects.sh" <폴더>...`로 지정된 로컬 저장소를 미리 본다. 최신 저장소는 `CURRENT` 개수로 표시한다. `PLAN`은 승인 범위에서 같은 명령에 `--apply`를 붙여 갱신한다. `REVIEW`는 표시된 항목만 직접 검토한다. 잘못된 마커는 해당 저장소에서 쓰기를 보류한다.
- GitHub 기본 브랜치의 관리 파일만 조회하려면 `sh "$src/tools/check-projects.sh" <소유자/저장소>...`를 쓴다. 로컬 훅 활성화가 요청 범위라면 해당 대상에서 `apply.sh --check`로 확인한다.
- 관리 파일만 갱신할 때는 설치 경로, Dependabot, GitHub 정책을 재점검할 필요가 없다. 결과는 정본 커밋, 갱신·최신 개수, 별도 검토 대상을 중심으로 정리한다.

## 3. 첫 적용 또는 충돌 처리

1. 대상이 저장소 루트인지, 새 폴더인지 확인한다. `apply.sh --dry-run`으로 차이를 보고, 바뀌는 파일의 사용자 변경과 프로젝트 고유 기준을 확인한다. 필요한 규칙을 관리 구역 밖으로 옮긴 뒤 적용한다.
2. 전용 훅을 보존하려면 `--keep-hooks`를 쓴다. 검사 이관을 마친 뒤 `--replace-hooks`로 전환한다. 외부 PR을 받거나 PR이 필수인 저장소에 기여 검사를 처음 설치할 때는 `--with-contribution`을 쓴다. 이미 설치한 워크플로는 기본 갱신 대상이다.
3. [프로젝트 적용 표준](../../baseline/project-standard.md)에 따라 실제 사용 의존성과 외부 Actions에 Dependabot을 맞춘다. 기여 검사 파일만 추가된 경우에는 정기 업데이트 항목을 새로 만들 필요가 없다. 의존성 설치·실행 경로가 바뀌면 프로젝트 폴더 아래에 생성되는지 확인한다.
4. GitHub 설정은 요청받은 항목만 `repo-settings.sh --only <항목>`으로 확인하고 승인된 경우 `--apply`를 붙인다. PR 필수 브랜치에서는 기여 검사 정의를 보호하고 첫 정상 PR 실행 뒤 필수 검사를 연결한다.
5. 바꾼 항목을 다시 확인한다. 로컬 파일과 훅은 `apply.sh --check`로 확인하고, 처음 설치한 기여 검사까지 요구하려면 `--with-contribution`을 함께 쓴다. 실행·빌드에 영향이 있는 변경은 프로젝트 검증 명령으로 확인한다.
