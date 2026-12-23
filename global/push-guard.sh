#!/bin/sh
# 함께 쓰는 저장소(원격 소유자가 내 계정이 아닌 저장소)로 보내는 위험한 푸시를 막는다.
#   막는 것: main·master 푸시, 강제 푸시, 브랜치 삭제, 태그 삭제·이동
#   막지 않는 것: 내 저장소, 이 컴퓨터 안의 저장소(폴더 경로), 그 밖의 일반 푸시
# 내 계정은 전역 Git 설정 ysm.owner에서 읽는다(여러 개 가능). 없으면 모든 원격을 함께 쓰는 저장소로 본다.
# SSH 별칭(git@별칭:소유자/저장소)도 쓸 수 있도록 호스트가 아닌 소유자 이름만 비교한다.
# 한 번만 허용: git -c hook.ysm-push-guard.enabled=false push ...
# 설치·점검은 apply-push-guard.sh가 한다. Git이 pre-push 훅으로 실행하며 프로젝트의 훅도 따로 실행된다.
url="${2:-}"
case "$url" in
  file://*|[A-Za-z]:[/\\]*) exit 0 ;;
  *://*) path="${url#*://}"; path="${path#*/}" ;;
  *:*)
    case "${url%%:*}" in */*) exit 0 ;; esac
    path="${url#*:}"; path="${path#/}" ;;
  *) exit 0 ;;
esac
lower() { printf '%s\n' "$1" | tr '[:upper:]' '[:lower:]'; }
owner="$(lower "${path%%/*}")"
mine="$(git config --global --get-all ysm.owner)"
[ -n "$owner" ] && lower "$mine" | grep -qxF -- "$owner" && exit 0

fail=0
deny() { echo "푸시 차단: $1" >&2; fail=1; }
is_zero() { printf '%s' "$1" | grep -qE '^0+$'; }
while read -r _ lsha rref rsha; do
  case "$rref" in
    refs/heads/*)
      b="${rref#refs/heads/}"
      if is_zero "$lsha"; then deny "$b 브랜치 삭제"
      elif ! is_zero "$rsha" && ! git merge-base --is-ancestor "$rsha" "$lsha" 2>/dev/null; then deny "$b 강제 푸시"
      else
        case "$b" in main|master) deny "$b 직접 푸시" ;; esac
      fi ;;
    refs/tags/*)
      if is_zero "$lsha"; then deny "태그 ${rref#refs/tags/} 삭제"
      elif ! is_zero "$rsha" && [ "$rsha" != "$lsha" ]; then deny "태그 ${rref#refs/tags/} 이동"
      fi ;;
  esac
done
if [ "$fail" = 1 ]; then
  echo "함께 쓰는 저장소입니다(소유자: $owner). 배포 등 영향을 확인하고, 사용자가 이 작업을 구체적으로 요청한 경우에만 이번 명령을 git -c hook.ysm-push-guard.enabled=false push ... 형태로 실행하세요." >&2
  [ -n "$mine" ] || echo "내 계정이 설정되지 않았습니다. 내 저장소라면 git config --global ysm.owner <GitHub 계정>을 실행하세요." >&2
fi
exit "$fail"
