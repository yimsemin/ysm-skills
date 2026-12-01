---
name: release-project
description: Decide how a project versions and records changes, and run its whole release procedure - decide version, update CHANGELOG, verify, merge the release PR, create an annotated tag and GitHub Release, and clean up branches - when the user asks for a release. Use for "release", "릴리즈", "릴리스", "버전 올려서 배포", or to decide versioning or CHANGELOG policy; not for a plain merge. 릴리스 절차 전체 진행, 버전 운영·CHANGELOG 기준 정하기.
---

# release-project

버전 운영 방식을 정하거나 점검할 때는 1단계만 하고, **릴리스를 요청받으면** 절차 전체를 끝까지 진행한다. "병합해줘", "main에 반영해줘"는 릴리스가 아니다. 릴리스 요청에는 이 절차에 필요한 푸시·PR·병합·태그 승인이 포함된다. 절차에 없는 작업(force push 등)은 포함되지 않는다.

## 1. 버전 운영 방식을 확인한다

프로젝트 지침과 릴리스 문서를 따른다. 정해 둔 것이 없으면 태그·CHANGELOG·Release·배포 설정을 대조해 권장안을 제시하고, 확정된 방식과 이유를 프로젝트 구역에 짧게 적는다. 태그가 있다는 사실만으로 버전을 발행한다고 판단하지 않는다.

| 상황 | 변경 이력의 원본 | 발행 |
|---|---|---|
| 사용자가 항상 최신본을 쓴다 | 없음 | 하지 않는다. 기존 배포 방식만 쓰고 여기서 끝낸다 |
| 특정 버전의 설치·다운로드·재현이 필요하다 | `CHANGELOG.md`, 해당 버전 절을 Release 본문으로 쓴다 | 2~6단계 |
| 버전은 필요하고 변경 공지가 짧다 | GitHub Release 본문 | 2~6단계. CHANGELOG는 만들지 않는다 |

## 2. 현재 상태를 확인한다

현재 브랜치, 미커밋 변경, `develop`·`main`의 차이, 마지막 태그 이후 커밋, 버전 파일, CHANGELOG, CI 상태를 확인한다. `develop`이 없으면 릴리스 준비의 대상은 `main`이다. `main` 직행 예외를 쓰려면 프로젝트 구역에 `<!-- ysm:direct-main -->` 선언이 있고 쓰기 권한자가 한 명인지 확인한다. 미커밋 변경이 있으면 적용을 멈추고 변경의 소유자를 확인한다.

## 3. 버전과 내용을 정한다

- 마지막 태그 이후 변경이 프로젝트가 약속한 호환 범위(CLI 옵션, 설정·저장 파일 형식, 스킬 호출 방식처럼 사용자가 의존하는 것)에 주는 영향으로 SemVer 증분을 정한다. 호환을 깨면 major, 기능 추가는 minor, 수정은 patch. `0.x`의 호환성 변경과 태그 형식은 프로젝트 규칙을 따른다. 사용자가 버전을 줬으면 그대로 쓰고, 애매하면 권장안과 함께 묻는다.
- 변경 이력에는 새 기능, 달라진 동작, 체감되는 오류 수정, 호환성·보안 변경만 쓴다. 여러 커밋은 사용자가 보게 될 결과 한 줄로 합치고, 업데이트 후 할 일이 있으면 함께 쓴다. 프로젝트 형식이 없으면 Added·Changed·Fixed·Removed로 나눈다.
- CHANGELOG를 쓰면 `[Unreleased]`를 `[X.Y.Z] - 릴리스 날짜`로 바꾸고 새 `[Unreleased]`를 위에 둔다. 마지막 태그 이후 커밋과 대조해 빠진 항목을 채운다.
- 버전 파일과 CHANGELOG 변경은 릴리스 준비 커밋 하나로 한다(`chore(release): vX.Y.Z`). 작업 브랜치(`chore/release-vX.Y.Z`)에서 `develop`으로 PR을 연다. `develop`이 없으면 PR 대상은 `main`이다. 이 경우 유효한 직행 선언이 있는 프로젝트는 `main`에 직접 커밋할 수 있다.

## 4. 검증한다

프로젝트의 테스트·빌드·검증 명령(`AGENTS.md`의 "실행과 검증")을 새로 실행하고 출력 전체를 읽는다. 실패하면 릴리스를 멈추고 원인을 보고한다.

## 5. 반영한다

1. 준비 PR은 squash로 병합한다. `develop`을 쓰면 이어서 `develop` → `main` 릴리스 PR을 만들어 merge commit으로 병합한다. 각 PR은 CI가 있으면 통과를 확인한 뒤 병합한다. `main` 직행으로 준비했다면 검증을 마친 준비 커밋을 `main`에 푸시한다.
2. 원격 `main`에 반영된 릴리스 커밋에 annotated 태그를 만들어 푸시한다(형식이 `vX.Y.Z`면 `git tag -a vX.Y.Z -m "vX.Y.Z"`). 버전 파일과 CHANGELOG가 모두 없으면 준비 커밋·PR 없이 검증한 `main` 커밋에 태그한다.
3. 해당 버전의 CHANGELOG 절(없으면 3단계 기준으로 쓴 본문)로 GitHub Release를 만든다(`gh release create`). 태그만 만들고 Release를 빼지 않는다.
4. 병합이 끝난 작업 브랜치를 로컬·원격 모두 지운다(`main`·`develop` 제외).

## 6. 마무리 확인

- 로컬과 원격이 일치하고 미커밋 변경이 없는지, 태그가 원격에 있고 annotated인지(`git cat-file -t <태그>`가 `tag`), Release가 있는지, 쓰고 있는 버전 파일·CHANGELOG·태그가 같은 버전인지 확인한다.
- 보고는 "한 일 / 확인하지 못한 것 / 하지 않은 것"으로 나누고, 만든 버전·태그·릴리스 링크를 첫 줄에 쓴다.
