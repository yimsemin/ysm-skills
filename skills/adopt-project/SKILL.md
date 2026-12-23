---
name: adopt-project
description: Apply, inspect or update common project settings in an empty folder, an existing repository or a fork. Use for “ysm-skills 보고 베이스라인 갱신해줘” and similar requests. 새 프로젝트 기본 설정, 기존 프로젝트 공통 규칙 적용·점검, 베이스라인 갱신·이관, 포크(fork) 저장소 작업 규칙.
---

# adopt-project

사용자가 작업하는 프로젝트 폴더의 공통 설정을 적용·점검한다. 프로젝트 목적, 스택, 조건부 규칙을 먼저 정하고 싶다면 [프로젝트 운영 기준 가이드](../../docs/project-operating-guide.md)를 별도로 사용한다.

## GitHub 저장소 전체 조사

`ysm-skills` 폴더에서 “내 GitHub 저장소의 ysm-skills 적용 상태를 전체 조사해줘”라고 하면 이 체크아웃의 기준을 사용해 `sh tools/audit-projects.sh`를 실행한다. 대상이 지정되면 `소유자/저장소`를 인수로 넘긴다. 대상이 없으면 로그인한 계정이 소유한 미보관 저장소를 조회한다. 관리 파일과 GitHub 설정을 읽고, 조치와 결정 항목을 저장소의 `.cache/` 아래 Markdown 리포트에 쓴다. 채팅에는 스크립트가 출력한 요약과 리포트 링크를 전달한다. 특정 근거를 따로 요청받았을 때 해당 부분을 읽는다.

## 1. 정본과 대상 확인

<!-- ysm-locate:start -->
```sh
src="$(mktemp -d)/ysm-skills"
gh repo clone yimsemin/ysm-skills "$src" -- --depth 1 -q 2>/dev/null \
  || git clone --depth 1 -q https://github.com/yimsemin/ysm-skills "$src"
```
<!-- ysm-locate:end -->

한 요청에서 정본은 한 번만 받는다. 셸 호출 사이에는 절대 경로를 재사용하고, 같은 배치의 모든 대상에 같은 커밋을 사용한다. 정본을 받지 못하면 보고하고 적용을 멈춘다.

대상에 `upstream` 원격이나 `AGENTS.md`의 `ysm-fork` 구역이 있거나, GitHub에서 포크로 확인되면(`gh repo view --json isFork,parent`) 4번을 따른다. 이미 `ysm-baseline` 구역이 있고 `ysm-fork` 구역이 없는 저장소는 2·3번을 따른다.

원격 소유자가 로그인한 계정(`gh api user --jq .login`)이 아니면 함께 쓰는 저장소다. 아직 베이스라인이 없으면 팀이 도입에 합의했는지 사용자에게 확인하고, 합의 전에는 미리보기까지만 한다. 적용할 때는 팀의 기존 지침·브랜치 흐름·커밋 형식과 충돌하는 항목을 먼저 알린다.

## 2. 이미 적용한 프로젝트 갱신

- **“ysm-skills 보고 베이스라인 갱신해줘”**는 기존 관리 파일의 로컬 갱신 요청이다. 대상이 따로 지정되지 않았으면 현재 작업 폴더의 Git 루트(`git rev-parse --show-toplevel`)를 대상으로 한다. 여러 로컬 저장소를 지정했으면 한 번의 호출에 모두 넘긴다.
- `sh "$src/tools/refresh-projects.sh" --update -- <저장소 루트>...`를 실행한다. 갱신 요청은 안전한 기존 관리 파일 교체를 승인한 것으로 본다. 스크립트가 정본 고정, 사전 점검, 적용, 적용 후 검증을 한다. 단순 점검·미리보기 요청에는 `--update`를 빼고, 사용자가 미리 본 계획의 적용을 따로 요청한 경우에만 `--apply --source-commit <미리 본 정본 커밋>`을 쓴다.
- 정상 대상은 갱신·최신 개수만 보고한다. `REVIEW`, `NONE`, `FORK`, `ERROR`가 있을 때만 해당 저장소와 원인을 추가한다. `REVIEW`에서 충돌이 난 저장소는 보류하고, 다른 대상은 계속 처리한다. `NONE`을 첫 설치로 이어서 실행하거나 일반 `apply.sh`로 충돌을 덮어쓰지 않는다. 정상 대상의 파일을 다시 읽거나 별도 개선 검토를 하지 않는다.
- 로컬 훅 활성화, 초기 파일, Dependabot, GitHub 설정, 커밋·푸시는 각각 해당 작업을 요청받았을 때 다룬다. GitHub 기본 브랜치의 관리 파일은 [GitHub 저장소 점검](../../baseline/project-standard.md#github-저장소-점검)에 따라 `sh "$src/tools/check-projects.sh" <소유자/저장소>...`로 확인한다.

- 저장소 운영도 함께 점검할 때는 [자동 검증 범위](../../docs/project-operating-guide.md#자동-검증-범위-정하기)를 따라 중복 검사를 먼저 찾는다. 일반 베이스라인 갱신은 기술 워크플로를 바꾸지 않는다.

## 3. 첫 적용 또는 충돌 처리

1. 대상이 저장소 루트인지, 새 폴더인지 확인한다. `apply.sh --dry-run`으로 차이를 보고, 바뀌는 파일의 사용자 변경과 프로젝트 고유 기준을 확인한다. 필요한 규칙을 관리 구역 밖으로 옮긴 뒤 적용한다. 첫 적용 미리보기에는 [자동 검증 범위](../../docs/project-operating-guide.md#자동-검증-범위-정하기)를 확인해 재사용할 명령과 보완이 필요한 검사만 알린다. 기술 검사 파일이나 필수 상태 검사는 해당 변경을 요청받았을 때 적용한다.
2. 전용 훅을 보존하려면 `--keep-hooks`를 쓴다. 검사 이관을 마친 뒤 `--replace-hooks`로 전환한다.
3. [프로젝트 적용 표준](../../baseline/project-standard.md)에 따라 실제로 쓰는 지원 의존성과 외부 Actions에 Dependabot을 맞춘다. 의존성 설치·실행 경로가 바뀌면 프로젝트 폴더 아래에 생성되는지 확인한다.
4. GitHub 설정은 요청받은 항목만 `repo-settings.sh --only <항목>`으로 확인하고 승인된 경우 `--apply`를 붙인다.
5. `origin`이 없는 프로젝트(원격 저장소를 만들기 전의 초벌 작업)에는 `AGENTS.md`의 프로젝트 구역에 `<!-- ysm:pre-remote -->` 줄과 함께 "원격 저장소를 만들거나 첫 푸시를 하기 전에 `adopt-project`로 베이스라인을 최신으로 갱신하고 점검한다. 끝나면 이 줄을 지운다."를 넣는다. 훅은 `origin`이 없는 동안 `main` 커밋을 허용한다. 원격을 만들 때 갱신과 점검을 마치면 줄을 지운다.
6. 바꾼 항목을 다시 확인한다. 로컬 파일과 훅은 `apply.sh --check`로 확인하고, 실행·빌드에 영향이 있는 변경은 프로젝트 검증 명령으로 확인한다.

## 4. 포크 적용·갱신

[포크 적용 표준](../../baseline/fork-standard.md)을 `$src`의 최신본으로 읽고 따른다. `apply.sh`와 `refresh-projects.sh`는 쓰지 않는다.

1. 원본 저장소, 원본 `AGENTS.md`·`CLAUDE.md`, 현재 브랜치와 사용자 변경을 확인한다. "이 포크의 규칙"에 넣을 값은 저장소에서 확인하고, 알 수 없는 것만 묻는다.
2. 바꿀 파일과 로컬 설정을 미리 보인 뒤 적용한다. 이미 같은 목적의 포크 규칙이 있으면 더 엄격한 규칙과 고유 내용을 "이 포크의 규칙"으로 옮기는 방안을 먼저 승인받는다.
3. 공통 구역이 `$src/baseline/fork-block.md`와 같은지, 원본 부분이 원본 `AGENTS.md`와 같은지, `upstream` 푸시 주소가 `DISABLED`인지 확인한다.
4. 원본에는 아무것도 보내지 않는다. 표준의 예외 선언은 사용자가 요청할 때만 넣는다.
