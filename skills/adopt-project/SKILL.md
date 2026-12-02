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
- 기존 프로젝트는 `git status`와 `AGENTS.md`의 프로젝트 구역·연결된 문서를 읽는다. 관리 구역에서 제거될 내용 중 프로젝트가 추가했거나 출처를 확인할 수 없는 기준을 따로 표시한다. 기존 훅이 교체·비활성화될 때는 전용 검사와 영향 범위를 확인한다. 커밋되지 않은 사용자 변경과 충돌하거나 `DIFFERS` 상태의 훅이 활성화될 수 있으면 그 범위의 자동 적용을 보류한다.
- 프로젝트 설치·실행 문서와 스크립트에서 의존성과 캐시가 프로젝트 폴더 아래로 가는지 확인한다. 전역 설치물은 지우기 전에 다른 프로젝트에서 쓰는지 확인할 항목으로 남긴다.
- 원격 GitHub 저장소가 있으면 `sh "$src/baseline/repo-settings.sh" <소유자/저장소>`로 설정을 점검한다. Dependabot 적용 대상이면 매니페스트와 워크플로를 기준으로 필요한 생태계와 경로를 확인하고 설정이 있으면 표준과 대조한다. 관리자 권한이나 첫 기여 검사 실행이 없어서 검증할 수 없는 부분은 미완료로 보고한다.
- 이미 정한 프로젝트 기준을 보존한다. 조건부 기준을 확인해 달라는 요청이나 이관이 필요한 기존 약속이 있는 경우 해당 절과 연결 문서만 읽는다. 전체 코드·문서 감사, 이력 검사, 배포는 별도 작업으로 다룬다.

점검만 요청받았으면 여기서 결과를 보고한다. 적용할 때는 바뀔 공통 파일, 기존 약속·훅의 이관, GitHub 설정 변경을 구분해 보여 주고 승인된 범위를 확인한다.

## 3. 승인된 범위 적용

1. **기존 내용 이관**. 구역을 교체하기 전에 승인된 프로젝트 고유 기준을 관리 구역 밖의 문단이나 `AGENTS.md`에서 연결하는 `docs/` 문서로 옮긴다. 승인된 전용 푸시 검사는 `.githooks/pre-push.local`로 옮긴다. 개인 기준의 전역 파일 반영은 기기별 `setup-machine` 작업이다.
2. **공통 파일과 로컬 설정**. `apply.sh`는 관리 파일·초기 파일·관리 구역·훅 설정을 함께 처리하므로 묶음이 승인된 경우 `sh "$src/baseline/apply.sh" .`을 실행한다. 훅 파일이 스테이징될 수 있으므로 미리 알린다. `noreply`를 요청받았으면 `--noreply-email`을 쓴다. 일부만 승인받았으면 승인된 파일과 설정만 직접 반영한다. `DIFFERS`는 비교하고 합의한 내용만 반영한다.
3. **의존성과 GitHub 설정**. 승인된 설치·실행 경로를 프로젝트 안으로 옮기고 검증한다. 기여 검사 워크플로를 추가한 뒤의 파일을 기준으로 Dependabot 적용 대상을 확정하고 원본의 주석에 맞춰 복사하거나 병합한다. GitHub 설정은 승인 범위에서 `repo-settings.sh --apply`로 반영한다. 기여 검사 워크플로는 기본 브랜치에 반영하고 정상 PR에서 성공해야 필수 검사로 등록할 수 있다. 지원하는 저장소에서 커밋 메타데이터를 제한하는 ruleset은 [적용 표준](../../baseline/project-standard.md#기여-검사-적용)에 따라 관리자와 확인한다. 스크립트가 관리하는 범위 전체가 승인되지 않았으면 승인 항목만 변경한다.

## 4. 검증과 보고

`apply.sh --check`를 다시 실행해 상태를 확인하고 `--dry-run`에 승인된 예외 외의 차이가 없는지 본다. GitHub 설정을 바꿨으면 읽기 전용으로 다시 확인한다. Dependabot을 적용했으면 실제 매니페스트·워크플로 및 대상 브랜치와 맞는지 대조한다. 기존 프로젝트의 테스트·빌드가 영향을 받았으면 프로젝트의 검증 명령을 실행한다. 아직 검증할 명령이 없는 새 폴더는 설정 확인 결과를 보고한다.
