---
name: deploy-cloudflare-workers
description: Set up a service on Cloudflare Workers, preview or release an existing Worker version, or migrate a Pages service to Workers. Use for Workers static assets, routes, custom domains, and rollback; not for maintaining Pages. Cloudflare Workers 신규 배포·미리보기·버전 업데이트·롤백, Pages에서 Workers로 이전.
---

# deploy-cloudflare-workers

Workers를 쓰기로 한 서비스가 대상이다. 기존 Pages만 운영하거나 복구하는 요청은 [Pages 배포 기준](https://github.com/yimsemin/ysm-skills/blob/main/docs/cloudflare-pages.md)을 따른다. 플랫폼이 정해지지 않았다면 두 방식의 적합성을 비교하고, 기존 운영 방식을 임의로 바꾸지 않는다.

## 정본과 대상 확인

<!-- ysm-locate:start -->
```sh
src="$(mktemp -d)/ysm-skills"
gh repo clone yimsemin/ysm-skills "$src" -- --depth 1 -q 2>/dev/null \
  || git clone --depth 1 -q https://github.com/yimsemin/ysm-skills "$src"
```
<!-- ysm-locate:end -->

한 작업에서 한 번만 정본을 받아 `$src/docs/cloudflare-workers.md`의 절차를 읽는다. 정본을 읽지 못하면 운영 변경을 하지 않는다. 대상 저장소의 지침과 배포 설정을 먼저 읽고, 계정·서비스·환경·공개 주소와 승인된 작업 범위를 확인한다. 기존 설정이 있을 때 새 설정 파일로 덮지 않는다.

## 작업 갈래

| 요청 | 진행 방법 | 이 단계에서 하지 않는 일 |
| --- | --- | --- |
| 신규 서비스 | 기존 빌드 명령·출력 경로를 확인하고, 정적 자산만으로 충분하면 Worker 코드를 추가하지 않는다. 운영 자원과 연결되지 않은 환경에서 먼저 확인한다. | 미리보기만 요청받았으면 운영 도메인이나 DNS를 연결하지 않는다. |
| 기존 Worker 업데이트 | 대상과 직전 정상 버전을 확인한다. 코드·자산을 바꿀 때 승인 범위 안에서 검증용 버전을 올리고, 확인한 동일 버전만 운영에 배포한다. | 코드 배포에 필요 없는 Route·DNS·바인딩은 바꾸지 않는다. |
| Pages에서 Workers로 이전 | 기존 주소·동작·복구 설정을 기록한다. 격리 환경에서 비교한 후 승인된 연결만 전환한다. 기존 주소·API·미리보기 의존을 확인하고 복구가 가능한 상태에서 진행한다. | 리디렉션과 복구 경로가 확인되기 전에 이전 Pages 프로젝트를 삭제하지 않는다. |

운영 연결이나 환경에 영향을 주는 실패가 있으면 승격을 멈춘다. 성공한 검사, 실제 운영에 반영한 범위와 버전, 남은 확인 및 되돌리는 방법을 구분해 기록한다.
