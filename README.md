# ysm-skills

Claude Code와 Codex에서 프로젝트 공통 설정과 이 컴퓨터의 작업 지침을 적용하는 스킬 모음입니다.

## 시작하기

Claude Code나 Codex에서 아래 예시를 채팅에 붙여 넣으세요. 에이전트가 이름만으로 찾기 어려우면 [이 저장소 주소](https://github.com/yimsemin/ysm-skills)를 함께 보내세요. 플러그인 없이도 쓸 수 있습니다.

### 새 프로젝트 시작

빈 폴더를 열고 요청하세요. 적용 전에 바뀔 공통 파일과 Git 설정을 확인할 수 있습니다.

```text
ysm-skills 기준으로 새 프로젝트 기본 설정을 해줘.
```

### 기존 프로젝트 점검·갱신

이미 베이스라인을 적용한 프로젝트 폴더에서 아래처럼 요청하세요.

```text
ysm-skills 보고 베이스라인 갱신해줘
```

처음 적용하는 기존 프로젝트는 “베이스라인을 처음 적용해줘”라고 요청하세요. [일괄 갱신](baseline/project-standard.md#적용한-저장소-일괄-갱신) · [첫 적용](baseline/project-standard.md#기존-프로젝트-이관)

### 내 GitHub 저장소 전체 조사

`ysm-skills` 폴더에서 “내 GitHub 저장소의 ysm-skills 적용 상태를 전체 조사해줘”라고 요청하거나 `sh tools/audit-projects.sh`를 실행하세요. 로그인한 계정이 소유한 미보관 저장소의 기본 브랜치 관리 파일과 GitHub 병합·보안·브랜치 보호·기여 검사 설정을 조회합니다. `소유자/저장소`를 지정하면 그 저장소만 조사합니다.

현재 저장소에서 조치하거나 결정할 일과 점검 근거는 Git 추적에서 제외된 `.cache/` 아래의 Markdown 리포트에 기록됩니다. 채팅이나 터미널에는 짧은 요약과 리포트 경로가 나옵니다.

### 이 컴퓨터의 작업 지침 점검·갱신

어느 폴더에서든 요청할 수 있습니다. 갱신을 승인하면 지침 파일을 백업한 뒤 관리 구역을 갱신합니다.

```text
ysm-skills 기준으로 이 컴퓨터의 작업 지침을 점검해줘.
```

프로젝트 설정에는 Git과 `sh`가 필요합니다. Windows에서는 Git Bash를 쓰세요. GitHub 저장소 설정을 확인하거나 커밋 이메일을 GitHub `noreply` 주소로 설정하려면 [GitHub CLI](https://cli.github.com/)에 로그인하세요.

## 다른 작업에 쓰기

README 작성, 문서 점검을 비롯한 스킬은 [로드맵](docs/roadmap.md)에서 확인하세요. 프로젝트 목적과 운영 방식을 정하려면 [프로젝트 운영 기준 가이드](docs/project-operating-guide.md)를 참고하세요.

![실무자가 청록색 AI의 도움을 받아 새 프로젝트 폴더에 공통 체크리스트를 넣는 모습](docs/images/readme-hero.png)

## Claude Code 플러그인 설치 (선택)

스킬을 자주 쓴다면 터미널에서 Claude Code를 열고 아래 두 명령을 한 줄씩 입력하세요. 설치 후 `/ysm:adopt-project`, `/ysm:audit-docs`처럼 스킬 이름으로 부를 수 있습니다.

```text
/plugin marketplace add yimsemin/ysm-skills
/plugin install ysm@ysm-skills
```

설치한 스킬을 최신으로 유지하려면 `/plugin`의 **Marketplaces**에서 `ysm-skills`를 선택해 자동 업데이트를 켜세요. 바로 갱신하려면 같은 메뉴에서 **Update marketplace**를 선택하세요.

## 라이선스

[MIT](LICENSE)
