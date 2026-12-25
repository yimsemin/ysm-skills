---
name: audit-docs
description: Audit a project's documents and skills for missing, stale or duplicated information, contradictions and filler, merge or delete documents that no longer earn their place, fix them so only the current state remains, and report what was changed per category. Use after a batch of commits, a direction change, a release, or when the user asks to check or clean up docs, including when the check is part of a commit, PR or merge request (“문서 점검하고 커밋해줘”). 문서 점검, 누락·낡은 정보·중복·모순·사족 정리, 문서 통폐합, 문서 최종본 정리.
---

# audit-docs

문서에 **현재 상태만** 남긴다. 찾는 방법과 순서는 스스로 정하고, 아래 항목은 빠뜨리지 않는다.

## 1. 범위

저장소의 모든 문서와 에이전트 지침(`AGENTS.md`·`CLAUDE.md`·스킬)을 본다. 사용자가 범위를 줬으면 그것만 본다. 입력 문서·로그·생성물은 제외한다. 화면·CLI·오류 문구는 [`audit-messages`](../audit-messages/SKILL.md)를 따른다.

## 2. 빠뜨리지 말 것

- [ ] 문서의 명령·옵션·경로·기본값·버전·링크를 코드·설정과 하나씩 대조했다. 작은 변경에도 틀려지는 개수·버전·목록은 정본 링크나 확인 명령으로 바꿨다.
- [ ] 최근 커밋에서 생긴 기능·제약·위험이 문서에 있다. 없어도 독자가 막히지 않는 내용은 채우지 않았다.
- [ ] 로드맵의 기능표와 남은 일이 구현과 맞는다. 끝난 일은 남은 일에서 뺐고, 없는 기능을 제공한다고 쓰지 않았다.
- [ ] 앞으로 할 일과 사용자가 결정할 일이 대화나 커밋에만 있지 않고 문서에 있다. 점검하다 찾은 코드 문제도 포함한다.
- [ ] 같은 대상을 문서마다 다른 말로 부르지 않는다.
- [ ] 같은 사실은 한 곳에만 있고(전역·베이스라인과 겹치는 문장 포함), 독자와 쓰임이 같은 문서는 합쳤다. 하나뿐인 내용을 옮기고 들어오는 링크를 고쳤다.
- [ ] 경위, 폐기한 안, 일반론을 지웠다. 지금도 판단에 필요한 이유와 변경 이력의 과거 기록은 남겼다.
- [ ] `origin`이 있는데 남은 `<!-- ysm:pre-remote -->` 줄이 없고, 문서는 관례상 루트에 두는 파일이 아니면 `docs/`에 있다. 프로젝트가 정한 위치가 있으면 그것을 따랐다.

## 3. 수정

- 기본은 고치는 것까지 한다. "있는지 봐줘"처럼 확인만 요청했으면 목록과 제안만 보고한다. 요청 없이 하는 작업 후 점검은 고치는 범위를 대상 `AGENTS.md`의 점검 규칙에 맞춘다.
- 규칙이나 하나뿐인 내용이 사라지는 수정, 어느 쪽이 맞는지 코드로 정할 수 없는 모순은 결정 항목으로 남긴다. 코드 수정은 함께 요청받았을 때만 한다.
- 커밋은 사용자가 요청할 때 한다. 같은 요청에 커밋·병합이 있으면 점검과 수정을 마친 뒤 이어서 진행한다.

## 4. 보고

사용자가 결정할 항목을 맨 위에 두고, 고친 내용과 확인하지 못한 것을 파일 단위로 쓴다.
