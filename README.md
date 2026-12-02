# ysm-skills

**Claude Code나 Codex로 만든 앱을 처음 보는 사람도 바로 실행하고 쓸 수 있게 돕습니다.**

프로젝트를 시작하고 관리할 때 쓰는 공통 작업 규칙과 스킬 모음입니다. 새 프로젝트에 Git과 문서 관리 기준을 한 번에 적용하거나, 기존 프로젝트를 같은 기준으로 맞출 수 있습니다.

![실무자가 청록색 AI의 도움을 받아 새 프로젝트 폴더에 공통 체크리스트를 넣는 모습](docs/images/readme-hero.png)

## 시작하기

작업할 프로젝트 폴더를 Claude Code나 Codex에서 열고, 아래 예시를 채팅에 붙여 넣으세요. 저장소 주소와 하고 싶은 일만 말하면 에이전트가 맞는 스킬을 고릅니다. 플러그인 없이도 쓸 수 있습니다.

프로젝트 설정에는 Git과 `sh`가 필요합니다(Windows에서는 Git Bash에 포함됩니다). GitHub 저장소 설정을 점검하거나, 커밋에 개인 이메일 대신 GitHub의 `noreply` 주소를 쓰도록 설정하려면 로그인한 [GitHub CLI](https://cli.github.com/)(`gh`)도 필요합니다.

### 새 프로젝트 시작

빈 폴더에서 요청하세요. 에이전트가 공통 파일과 Git 설정을 미리 보여 주고 승인받아 적용합니다.

```text
https://github.com/yimsemin/ysm-skills 저장소를 참고해서 새 프로젝트 기본 설정을 해줘.
```

`adopt-project` 스킬이 사용됩니다. 프로젝트의 목적이나 운영 방식을 먼저 정하려면 [프로젝트 운영 기준 가이드](docs/project-operating-guide.md)를 참고하세요.

### 기존 프로젝트 점검·갱신

처음 적용할 때와 이미 적용한 규칙을 갱신할 때 모두 아래처럼 요청하세요. 에이전트가 먼저 바뀔 파일과 설정을 보여 줍니다. 기존 훅과 충돌하면 실행 경로를 유지하면서 적용할 수 있는 항목부터 진행합니다. [이관 절차](baseline/project-standard.md#기존-프로젝트-이관)

```text
https://github.com/yimsemin/ysm-skills 저장소를 참고해서 이 프로젝트의 공통 규칙을 점검해줘.
```

`adopt-project` 스킬이 사용됩니다.

여러 저장소에 이미 적용했다면 같은 정본으로 관리 파일을 한 번에 비교할 수 있습니다. [일괄 갱신 절차](baseline/project-standard.md#적용한-저장소-일괄-갱신)

### 이 컴퓨터의 작업 지침 점검·갱신

어느 폴더에서든 요청할 수 있습니다. 에이전트가 이 컴퓨터의 전역 지침을 GitHub 최신본과 비교하고, 승인하면 지침 파일을 백업한 뒤 공통 구역만 갱신합니다.

```text
https://github.com/yimsemin/ysm-skills 저장소를 참고해서 이 컴퓨터의 작업 지침을 점검해줘.
```

`setup-machine` 스킬이 사용됩니다.

## 다른 작업에 쓰기

README 작성이나 문서 점검 같은 스킬도 프로젝트 폴더에서 자연어로 요청할 수 있습니다.

```text
https://github.com/yimsemin/ysm-skills 저장소를 참고해서 이 프로젝트의 README를 처음 보는 사람 기준으로 고쳐줘.
```

전체 기능과 적용 위치는 [로드맵](docs/roadmap.md)에서 확인하세요.

## Claude Code 플러그인 설치 (선택)

스킬을 자주 쓴다면 터미널에서 Claude Code를 열고 아래 두 명령을 한 줄씩 입력하세요. 설치 후 `/ysm:adopt-project`, `/ysm:audit-docs`처럼 스킬 이름으로 부를 수 있습니다.

```text
/plugin marketplace add yimsemin/ysm-skills
/plugin install ysm@ysm-skills
```

설치한 스킬을 최신으로 유지하려면 `/plugin`의 **Marketplaces**에서 `ysm-skills`를 선택해 자동 업데이트를 켜세요. 바로 갱신하려면 같은 메뉴에서 **Update marketplace**를 선택하세요.

## 라이선스

[MIT](LICENSE)
