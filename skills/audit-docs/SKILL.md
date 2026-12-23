---
name: audit-docs
description: Audit a project's documents and skills for missing, stale or duplicated information, contradictions and filler, merge or delete documents that no longer earn their place, fix them so only the current state remains, and report what was changed per category. Use after a batch of commits, a direction change, a release, or when the user asks to check or clean up docs, including when the check is part of a commit, PR or merge request (“문서 점검하고 커밋해줘”). 문서 점검, 누락·낡은 정보·중복·모순·사족 정리, 문서 통폐합, 문서 최종본 정리.
---

# audit-docs

문서와 스킬에 **현재 상태만** 남긴다.

## 1. 범위

`git ls-files '*.md'`와 프로젝트의 스킬 파일을 본다. `AGENTS.md`·`CLAUDE.md` 같은 에이전트 지침 파일도 여기서 점검한다. 화면·CLI·오류 문구는 [`audit-messages`](../audit-messages/SKILL.md)를 따른다. 입력 문서·로그·생성물은 제외하고, 사용자가 범위를 줬으면 그것만 본다.

## 2. 점검

코드·설정·명령과 대조해 확인한 것만 판정한다.

- **누락**: 구현·설정에는 있는데 문서에 없어 독자가 사용하거나 판단하지 못하는 것. 최근 변경(`git log`)에서 바뀐 기능·명령·의존성·제약이 해당 문서에 반영됐는지 본다. 없어도 막히지 않는 내용은 채우지 않는다.
- **낡은 정보**: 없어진 파일·명령·옵션, 바뀐 버전·경로, 끝났는데 남은 로드맵 항목(전체 기능표의 완료 표시는 제외), `origin`이 생겼는데 남은 `<!-- ysm:pre-remote -->` 줄. 작은 변경에도 틀려지는 개수·버전·목록은 정본 링크나 확인 명령으로 바꾼다.
- **중복**: 같은 규칙·사실이 둘 이상에 있는 것(전역·베이스라인과 겹치는 문장 포함). 한 곳만 남기고 링크한다.
- **모순**: 문서끼리, 또는 문서와 실제 동작이 다른 것. 실제 동작을 확인해 맞는 쪽으로 고친다.
- **사족**: 경위, 폐기한 안, "~하지 않기로 함", 일반론, 반복. 지운다.
- **통폐합**: 독자와 쓰임이 같은 문서, 다른 문서로 보내기만 하는 문서, 앞으로 쓸 일이 없는 문서. 남길 내용을 역할이 맞는 문서로 옮긴 뒤 합치거나 지우고, 들어오는 링크를 고친다.

문서 위치는 베이스라인 "문서" 구역을 따른다.

## 3. 수정

기본은 고치는 것까지 한다. 요청 없이 하는 작업 후 점검은 고치는 범위를 대상 `AGENTS.md`의 점검 규칙에 맞춘다. "있는지 봐줘"처럼 확인만 요청했으면 목록과 제안만 보고한다. 의미가 바뀌는 수정(규칙 삭제, 방향 해석, 하나뿐인 내용이 사라지는 문서 삭제)은 결정 항목으로 남긴다. 커밋은 사용자가 요청할 때 한다. 같은 요청에 커밋·병합이 있으면 점검과 수정을 마친 뒤 이어서 진행한다.

## 4. 보고

사용자가 결정할 항목을 맨 위에 두고, 이어서 **누락 / 낡은 정보 / 중복 / 모순 / 사족 / 통폐합별로 무엇을 어떻게 고쳤는지** 파일 단위로 쓴다. 해당 없는 분류는 "없음"이라고 쓴다. 확인하지 못한 것과 하지 않은 것도 쓴다.
