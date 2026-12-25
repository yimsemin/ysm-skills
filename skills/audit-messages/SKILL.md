---
name: audit-messages
description: Audit and fix user-facing text (UI, CLI, errors) and agent-facing text (prompts and CLI guidance the app sends) so wording agrees with itself and with actual behavior - wrong commands, nonexistent button names, contradictions, mixed languages, internal terms, inconsistent terminology, filler - and move error handling from message text to error kinds, adding a message catalog only when the project needs one. Use when the user asks to check or clean up messages, wording, error text or i18n, or before adding a language. Not for screen flow or layout, or for documents and agent instruction files. 사용자 문구·오류 문구·다국어(i18n) 점검, 용어 통일, 문구 구조 개선.
---

# audit-messages

사용자와 에이전트에게 보이는 문구가 서로, 그리고 실제 동작과 어긋나지 않게 점검하고 고친다. 저장소별 지침(`AGENTS.md`의 UI·문구 규칙)이 있으면 그것을 우선한다. 예시에 나오는 이름은 설명용이며 규칙이 아니다.

화면 흐름·배치는 [`review-ux`](../review-ux/SKILL.md), 문서와 `AGENTS.md` 같은 에이전트 지침 파일은 [`audit-docs`](../audit-docs/SKILL.md)를 따른다.

대상 `AGENTS.md`의 프로젝트 구역과 거기서 연결한 문구 가이드를 읽는다. 프로젝트 기준이 없으면 아래로 받아 `$src/baseline/conditional-rules.md`의 "사용자 문구가 있는 프로젝트" 절을 참고한다.

<!-- ysm-locate:start -->
```sh
src="$(mktemp -d)/ysm-skills"
gh repo clone yimsemin/ysm-skills "$src" -- --depth 1 -q 2>/dev/null \
  || git clone --depth 1 -q https://github.com/yimsemin/ysm-skills "$src"
```
<!-- ysm-locate:end -->

## 1. 범위와 진행

- UI·CLI·오류·안내처럼 사용자에게 보이는 문구와 앱이 에이전트에게 보내는 요청문·안내가 대상이다. 개발자용 로그·진단 문구와 테스트의 문자열은 제외한다.
- 문구 카탈로그는 이미 있거나 위 문구 규칙의 카탈로그 조건에 해당할 때만 요구한다. 그 외에는 코드에 직접 쓴 문구가 결함이 아니다.
- 이 스킬로 처음 점검하는 저장소와 확인만 요청받은 경우에는 파일을 바꾸지 않고 결과와 제안을 먼저 보고한다. 그 외에는 고치는 것까지 한다.
- 요청 없이 하는 작업 후 점검은 고치는 범위를 대상 `AGENTS.md`의 점검 규칙에 맞춘다.

## 2. 빠뜨리지 말 것

찾는 방법과 순서는 스스로 정한다. 확인하지 못한 항목은 통과로 치지 말고 보고에 남긴다.

- [ ] 문구를 일부만 검색하지 않고 언어별로 전부 나열해 끝까지 읽었다. `scripts/scan-hardcoded.sh`의 출력은 후보일 뿐 결함 수가 아니다.
- [ ] 합성 데이터로 실제 화면을 처음부터 끝까지 실행해 앞뒤 화면 안에서 문구를 봤다. 언어가 여럿이면 모두 실행했다.
- [ ] 안내된 명령·옵션·경로를 실제로 실행하거나 코드와 대조했다. 삭제·전송·결제처럼 영향이 남는 명령은 실행하지 않았다.
- [ ] 문구에 인용한 버튼·메뉴 이름이 화면과 글자까지 같다.
- [ ] 문구가 말한 결과와 실제 동작이 같다.
- [ ] 같은 대상을 한 가지 말로 부르고, 내부 이름·상태 코드가 사용자에게 보이지 않는다.
- [ ] 화면에 이미 보이는 것의 반복, 일반론, 변명이 없다.
- [ ] 에이전트에게 보내는 요청문과 CLI 안내도 같은 기준으로 봤다.
- [ ] 문구의 정규식·`includes`로 오류 종류, 재시도, 화면 분기를 정하는 코드를 찾았다.
- [ ] 언어가 여럿이면 누락·미사용 키와 변수가 맞고, 경고와 단계의 정보량이 언어마다 같다.

## 3. 수정

- 사용자가 잘못된 행동을 하게 만드는 것(틀린 명령, 없는 버튼, 동작과 모순)부터 고친다. 문구와 동작 중 어느 쪽이 의도인지 확인할 수 없으면 결정 항목으로 남긴다.
- 문구로 오류를 구분하는 코드는 종류 코드로 바꾼 뒤 문구를 고친다. 순서를 바꾸면 문구 수정이 동작을 깨뜨린다.
- 조각을 이어 붙인 문장은 변수가 든 완성 문장 하나로 바꾼다. 다국어 서비스의 서버 오류는 문장 대신 키와 변수를 보내 화면에서 번역한다.
- 헷갈린 용어가 있으면 [용어집 양식](templates/glossary.md)으로 정한다. 카탈로그가 있으면 키·변수 일치, 금지어, 언어 혼입을 자동 검사로 막는다. 문구 한 줄마다 테스트를 만들지는 않는다.
- 고친 뒤 해당 화면과 명령을 다시 확인하고 저장소의 테스트·빌드를 실행한다. 커밋은 사용자가 요청할 때 한다.

## 4. 보고

사용자가 결정할 항목을 맨 위에 둔다. 이어서 발견·수정 내용을 파일·키 단위로 쓰고, 실행하지 못한 화면·언어를 밝힌다.
