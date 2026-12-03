---
name: deploy-subproject-workers
description: Audit, preview, or migrate explicitly opted-in subproject.kr services to Cloudflare Workers. Do not use for other domains or Pages-only services. subproject.kr Workers 이전, 경로·도메인 검증, 프리뷰·복구 절차.
---

# deploy-subproject-workers

1. [subProject Workers 운영 기준](../../../docs/subproject-workers.md)을 읽는다. subproject 저장소의 서비스 목록과 사용자 승인 범위에서 대상이 명시됐는지 확인한다. 범위 밖이면 적용하지 않는다. 기존 Pages 운영은 `deploy-cloudflare-pages`의 대상이다.
2. 대상 저장소의 소스·규칙과 실제 Cloudflare 상태를 따로 확인하고, 운영 주소와 복구값을 먼저 기록한다. 운영·도메인 변경 없이 별도 Worker에서 빌드와 버전 URL 회귀 검사를 수행한다.
3. 격리 프리뷰, 운영 경로 리허설, 최종 전환을 구분한다. 운영 트래픽에 닿는 작업은 승인된 경로와 복구 방법을 확인한 뒤에만 수행한다. 리허설이나 검증 실패 시 다음 단계로 가지 않는다.
4. 대상의 훅·PR 규칙을 지키고 실제 작성자·커미터와 메시지를 확인한다. 범용 절차는 이 저장소에만, 서비스별 주소와 결과는 subproject 운영 문서에 기록한다.
5. 완료한 단계·진행 중인 작업·사용자가 해야 할 일을 구분해 보고한다. 남은 작업이 실행 중이 아니라면 대기 상태임을 밝힌다.
