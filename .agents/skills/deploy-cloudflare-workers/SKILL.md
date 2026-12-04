---
name: deploy-cloudflare-workers
description: Audit, preview, deploy, or migrate a service approved to use Cloudflare Workers. Cloudflare Workers 검증·배포, Pages 이전, 경로·도메인 전환과 롤백.
---

# deploy-cloudflare-workers

1. [Cloudflare Workers 운영 기준](../../../docs/cloudflare-workers.md)을 읽는다. 대상 프로젝트가 Workers를 쓰기로 했는지와 승인 범위를 확인한다. 기존 Pages 운영을 유지하는 작업은 `deploy-cloudflare-pages`로 처리한다.
2. 실제 계정·영역과 저장소 규칙을 확인하고, 빌드 결과·현재 연결·복구할 버전을 기록한다. 운영 자원을 쓰는 Version URL과 별도 자원을 쓰는 격리 환경을 구분한다.
3. 운영 연결 없이 동일한 빌드와 검사를 먼저 수행한다. 통과한 버전의 승격, Route·Custom Domain·DNS 변경은 각각 승인 범위 안에서만 한다. 검사에 실패하면 다음 단계로 넘어가지 않는다.
4. 배포 후 주소·자산·API와 기존 링크를 다시 확인한다. 문제가 있으면 원인에 따라 버전 또는 운영 연결을 복원한다. 서비스별 기록은 담당 저장소에 남긴다.
5. 대상의 Git 훅·PR 규칙을 지키고, 완료한 단계와 미검증·승인 대기 항목을 구분해 보고한다.
