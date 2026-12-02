---
name: write-roadmap
description: Create or maintain a project roadmap by documenting feature scope, status, and remaining work with completion criteria. Use to organize a feature inventory or update a roadmap as plans and implementation change. 로드맵 작성·갱신, 기능표 정리, 개발 상태와 남은 일 관리.
---

# write-roadmap

현재 쓸 수 있는 기능과 앞으로 개발할 일을 한 문서에서 찾을 수 있게 한다. 기능과 계획을 지속적으로 논의하는 프로젝트에서 `docs/roadmap.md`를 기본 위치로 쓴다. 이미 쓰는 로드맵이나 파일 경로가 있으면 유지한다.

1. 기존 로드맵과 프로젝트 지침을 읽고 구현·검증 결과와 확정된 계획을 대조한다. 제공 상태는 확인한 범위에 맞추고, 결정이 남은 후보는 계획으로 단정하지 않는다. 목표 구성을 먼저 설계하는 초안이라면 문서 서두에 그것을 명시한다.
2. 기능표는 기능, 제공 범위, 상태를 기본 열로 둔다. 기능 코드는 다른 문서나 테스트가 그 항목을 참조할 때 넣고, 기존 코드는 유지한다. 적용 위치나 사용 방법이 기능마다 달라 독자의 판단에 필요하면 열을 추가한다. 기능이 많으면 사용하는 대상이나 목적별로 나눈다.
3. ‘남은 일’에는 범위와 확인 가능한 완료 기준을 적는다. 작업이 끝나면 상태와 제공 범위를 갱신하고 완료된 상세 계획을 지운다. 기능이 바뀌거나 계획이 확정된 시점에 같은 변경에서 반영한다.
4. README에는 시작 방법을 두고 로드맵으로 한 번 연결한다. 기능표와 남은 일이 서로 일치하는지, 기능 코드와 링크가 유효한지 확인한다.
