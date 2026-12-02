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

셸 호출 사이에 변수는 유지되지 않는다. 명령을 묶거나 출력한 임시 경로를 다음 호출에 명시한다. 정본을 받지 못하면 보고하고 적용을 멈춘다. `$src/baseline/project-standard.md`에서 필수 항목과 예외를 확인한다.

대상 폴더에 코드나 Git 이력이 있으면 기존 프로젝트로 처리한다. 이미 적용한 관리 구역이 없으면 첫 적용이다. 파일이 없는 새 폴더는 기본 파일을 놓을 대상으로 처리한다. 작업 폴더가 Git 저장소의 하위 폴더면 루트와 적용 대상이 일치하는지 확인한다.

## 2. 읽기 전용 점검

- `sh "$src/baseline/apply.sh" --dry-run .`으로 바뀔 항목을 확인한다. 관리 구역이 있으면 `--check`도 실행한다. 마커가 `INVALID`이면 다른 쓰기 작업에 앞서 오류를 보고하고 멈춘다.
- 기존 프로젝트는 `git status`와 `AGENTS.md`의 프로젝트 구역·연결된 문서를 읽는다. 관리 구역에서 제거될 내용 중 프로젝트가 추가했거나 출처를 확인할 수 없는 기준은 이관 후보로 표시한다. `DIFFERS`나 훅 이관 보류가 나오면 기존 검사와 실행 경로를 확인한다. 커밋되지 않은 사용자 변경과 같은 파일을 바꿔야 하면 해당 파일의 자동 적용을 보류한다.
- 프로젝트 설치·실행 문서와 스크립트에서 의존성과 캐시가 프로젝트 폴더 아래로 가는지 확인한다. 전역 설치물은 지우기 전에 다른 프로젝트에서 쓰는지 확인할 항목으로 남긴다.
- 원격 GitHub 저장소가 있으면 `sh "$src/baseline/repo-settings.sh" <소유자/저장소>`로 설정을 점검한다. 필수 기여 검사를 추가하기 전 열린 PR과 Dependabot의 제목이 [적용 표준](../../baseline/project-standard.md#기여-검사-적용)에 맞는지 확인한다. Dependabot 설정은 매니페스트와 워크플로에 맞게 대조한다. 관리자 권한이나 첫 기여 검사 실행이 없어서 검증할 수 없는 부분은 미완료로 보고한다.
- 이미 정한 프로젝트 기준을 보존한다. 조건부 기준을 확인해 달라는 요청이나 이관이 필요한 기존 약속이 있는 경우 해당 절과 연결 문서만 읽는다. 전체 코드·문서 감사, 이력 검사, 배포는 별도 작업으로 다룬다.

점검만 요청받았으면 여기서 결과를 보고한다. 적용할 때는 공통 파일, 기존 약속·훅 이관, GitHub 설정을 구분해 보여 준다. 요청이 이미 명확하게 승인한 변경은 진행하고, 충돌을 해결하는 선택과 원격에서 새로 필요한 변경만 따로 확인한다. 로컬 베이스라인 갱신과 GitHub 설정 적용은 별도로 다룬다.

## 3. 승인된 범위 적용

1. **기존 내용 이관**. 구역을 교체하기 전에 승인된 프로젝트 고유 기준을 관리 구역 밖의 문단이나 `AGENTS.md`에서 연결하는 `docs/` 문서로 옮긴다. 승인된 전용 푸시 검사는 `.githooks/pre-push.local`로 옮긴다. 개인 기준의 전역 파일 반영은 기기별 `setup-machine` 작업이다.
2. **공통 파일과 로컬 설정**. `apply.sh`는 관리 파일·초기 파일·관리 구역·훅 설정을 함께 처리하므로 묶음에 충돌이 없으면 `sh "$src/baseline/apply.sh" .`을 실행한다. 커밋된 이전 표준 사본은 자동 갱신하고, 출처를 확인할 수 없는 훅·PR 템플릿·워크플로는 보존한다. 훅 전체를 먼저 보존하려면 `--keep-hooks`를 쓴다. 전용 훅을 이관하고 검증한 뒤 `--replace-hooks`로 전환한다. 훅 전환 시 훅 파일이 스테이징될 수 있음을 알린다. `noreply`를 요청받았으면 `--noreply-email`을 쓴다. 일부만 적용할 수 있으면 승인된 파일과 설정만 직접 반영한다.
3. **의존성과 GitHub 설정**. 승인된 설치·실행 경로를 프로젝트 안으로 옮기고 검증한다. 기여 검사 워크플로를 추가한 뒤의 파일을 기준으로 Dependabot 적용 대상을 확정하고 원본의 주석에 맞춰 복사하거나 병합한다. GitHub 설정은 승인 범위에 맞춰 `repo-settings.sh --apply --only`의 `merge`, `security`, `protection`, `contribution` 중 해당 항목을 반영한다. PR 필수 브랜치는 기여 검사와 `CODEOWNERS`를 보호하고, 정상 PR 실행 후 기여 검사를 필수로 연결한다. 공개 저장소의 포크 승인 범위와 직접 푸시 정책은 [적용 표준](../../baseline/project-standard.md#기여-검사-적용)을 따른다.

## 4. 검증과 보고

`apply.sh --check`를 다시 실행하고, 남은 차이에서 훅 이관 보류와 의도적인 예외를 구분해 보고한다. GitHub 설정을 바꿨으면 읽기 전용으로 다시 확인한다. 워크플로 파일 반영과 필수 검사 등록은 각각 확인한다. Dependabot을 적용했으면 실제 매니페스트·워크플로 및 대상 브랜치와 맞는지 대조한다. 기존 프로젝트의 테스트·빌드가 영향을 받았으면 프로젝트의 검증 명령을 실행한다. 아직 검증할 명령이 없는 새 폴더는 설정 확인 결과를 보고한다.
