# Cloudflare Workers 운영 기준

이 문서는 Workers를 사용하기로 결정한 서비스의 공통 절차를 다룬다. [배포 스킬](../skills/deploy-cloudflare-workers/SKILL.md)은 신규 배포·기존 업데이트·Pages 이전 중 해당 절차로 안내한다. 실제 서비스명, 경로 소유자, 배포 설정, 검증 기록은 해당 프로젝트의 운영 문서에 둔다. 공통 기준을 서비스 저장소나 전역 지침에 복제하지 않는다.

## Pages와 Workers 선택

| 상황 | 기준 |
|---|---|
| Pages의 Git 연동·브랜치 미리보기로 요구사항을 충족한다 | [Cloudflare Pages 배포 기준](cloudflare-pages.md)을 유지한다. |
| 서버 코드와 정적 파일을 함께 배포하거나 Worker의 경로 제어, 바인딩, 버전별 배포가 필요하다 | Worker의 운영 책임과 복구 비용까지 검토한다. 프로젝트에서 Workers 사용을 정한 뒤 이 절차를 적용한다. |

기존 서비스는 대상과 승인 범위를 확인하기 전에는 이전하지 않는다. 주소 변경만으로 저장소 통합이나 사용자 데이터 이전이 필요한 것은 아니다.

## 운영 기준선과 빌드

- 운영 계정·영역, Git 기준 커밋, 현재 배포 버전과 복구할 버전, 빌드 명령·출력 경로, 바인딩 이름을 확인한다. 이전할 때는 기존 Pages의 사용자 설정 도메인, DNS 레코드·프록시 상태, Worker Route, 리디렉션 목록도 기록한다. 확인하지 못한 설정은 없는 것으로 간주하지 않는다. 실계정 ID·인증값은 공유 문서에 적지 않는다.
- `wrangler.jsonc` 등 프로젝트 설정의 `assets.directory`는 실제 빌드 출력 폴더를 가리킨다. Pages Functions, 프레임워크 어댑터, `_headers`·`_redirects`, 404·SPA 폴백은 Worker의 요청 처리 방식과 맞는지 확인한다. 정적 배포에 불필요한 Worker 스크립트나 바인딩을 추가하지 않는다.
- 도메인 전체를 맡을지, 기존 호스트의 특정 경로만 맡을지 먼저 정한다. 경로 기반이면 대상 경로(예: `https://example.com/app/`), 슬래시 없는 주소, 정적 파일과 API 경계, 인접 경로를 확인한다. Route 일치만으로 URL의 경로가 자동 변환된다고 가정하지 않는다.
- 앱별로 고정된 빌드 명령으로 결과를 만들고 검증한 결과물을 승격한다. 오래 열린 탭이 이전 JS·CSS·동적 모듈을 나중에 요청할 수 있으므로 호환 기간 동안 필요한 버전별 자산과 복구용 결과물을 확인한다. 캐시에 남아 있다는 이유만으로 새 배포에서도 예전 파일이 제공된다고 보지 않는다.

## GitHub Actions로 배포할 때

- 기존 공용 액션을 우선 재사용한다. 후보 게시·운영 전환·복구는 공유하고, 빌드·바인딩·서비스별 확인 항목만 각 저장소에 둔다.
- 배포에 필요한 기술 검사는 운영 전환 전에 한 번만 실행한다. 배포 후에는 같은 검사를 반복하지 않고 운영 주소와 활성 버전을 확인한다.
- GitHub Deployments 기록은 기본으로 만들지 않는다(`environment.deployment: false`). 환경과 시크릿은 유지하며, 병합 조건이나 배포 보호 규칙에서 기록을 요구할 때만 예외로 둔다.

## 격리 검증부터 운영 승격까지

1. **격리 환경부터 검사한다.** 운영 Route·Custom Domain 없는 별도 Worker 또는 서비스가 지원하는 격리 Previews를 사용한다. 환경변수·바인딩이 운영 자원과 분리됐는지 확인하고 테스트 데이터만 쓴다. 별도 Worker가 아직 없다면 승인된 계정에서 운영 연결 없는 설정(예: `workers_dev: false`)을 확인하고 최초 배포한다. 테스트에 Version URL이 필요하면 `preview_urls: true`로 설정하고, 공개를 허용하지 않는 경우 접근을 먼저 제한한다. 운영 Worker의 Version URL은 그 버전의 설정과 자원을 그대로 사용하므로 격리 환경을 대신하지 않는다.
2. **변경에 필요한 동작만 검사한다.** 격리 환경에서 영향을 받는 경로와 정적 파일·헤더·API를 확인한다. 주소 이전이면 리디렉션과 기존 주소의 호환성을, PWA 변경이면 기존 설치와 오프라인 동작을 확인한다. 출처가 바뀌면 웹 저장소·로그인은 자동 이전되지 않으며, 같은 출처의 하위 경로끼리는 저장소를 공유할 수 있다.
3. **검증한 버전만 승격한다.** 이미 존재하는 Worker에 `wrangler versions upload`로 새 버전을 올리는 작업은 운영 트래픽에 그 버전을 할당하는 일과 다르다. 승인된 운영 전환에서 대시보드 또는 `wrangler versions deploy`로 검증한 버전에만 트래픽을 할당한다. Route·Custom Domain·DNS 변경은 버전 승격과 분리하고, 필요한 연결만 승인 범위에서 바꾼다. 이미 쓰고 있는 Pages와 DNS 복구 자료는 전환이 확인될 때까지 보존한다.
4. **복구할 계층을 구분한다.** Worker 코드·자산 문제면 대시보드 또는 `wrangler rollback`으로 이전 정상 버전을 복구한다. Route·Custom Domain·DNS 문제면 기존 연결값을 복원하고, Pages 이전이었다면 기존 연결과 응답도 다시 확인한다. 버전 롤백은 데이터나 외부 자원 변경을 되돌리지 않는다. 기존 주소는 임시 리디렉션과 실제 사용하는 API 클라이언트·설치 앱부터 검증한다. Pages 도메인을 옮길 때 필요하면 기존 연결을 유지한 채 정확한 호스트에 임시 Worker Route를 붙여 검증한다. 이때 Route 제거로 Pages에 복귀할 수 있다. 실제 도메인 전환 후에는 이전 Pages가 없어도 리디렉션의 DNS·TLS·Worker 연결이 유지되는지 확인하고, 미리보기 사용처와 복구 경로를 점검한 뒤에만 기존 서비스를 정리한다.

단계별로 버전 ID, 검사 명령 또는 재현 절차, 기대·실제 결과, 미검증 항목, 복구 조건을 남긴다. 격리 검증 통과와 운영 전환 완료를 구분한다.

## 권한과 Git

Wrangler OAuth 또는 승인된 최소 권한 인증을 사용한다. 읽기·버전 업로드와 DNS·운영 연결 변경에 필요한 권한을 구분한다. 토큰·시크릿을 대화·문서·커밋·실행 기록에 출력하지 않는다. 코드나 설정을 바꾼 저장소마다 기존 Git 훅과 브랜치·PR 규칙을 적용하고, 작성자·커미터와 커밋 메시지를 확인한다.

## 공식 참고

- [Pages에서 Workers로 이전](https://developers.cloudflare.com/workers/static-assets/migration-guides/migrate-from-pages/)
- [Worker Route 매칭](https://developers.cloudflare.com/workers/configuration/routing/routes/#matching-behavior)
- [Version URL과 격리 환경의 차이](https://developers.cloudflare.com/workers/versions-and-deployments/version-urls/)
- [버전 간 정적 자산 호환성](https://developers.cloudflare.com/workers/versions-and-deployments/version-skew/)
- [Worker 버전 롤백](https://developers.cloudflare.com/workers/versions-and-deployments/rollbacks/)
