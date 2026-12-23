#!/bin/sh
# 함께 쓰는 저장소의 푸시 보호(push-guard.sh)를 이 컴퓨터의 전역 Git 설정에 설치하고 점검한다.
# 사용: apply-push-guard.sh --check|--apply [--owner 내_GitHub_계정]
#   --check: `STATUS <MISSING|OLD|CURRENT|UNSUPPORTED>`와 등록된 내 계정을 출력한다.
#            UNSUPPORTED = Git 2.54보다 낮아 설정 기반 훅을 쓸 수 없다.
#   --apply: ~/.config/ysm/push-guard.sh와 전역 Git 설정의 hook.ysm-push-guard를 쓴다.
#            ysm.owner가 없으면 --owner 값 또는 gh에 로그인한 계정을 넣는다. --owner는 기존 계정을 두고 추가한다.
# 제거: git config --global --remove-section hook.ysm-push-guard
# 종료 코드: 0 완료 | 1 지원하지 않는 Git 또는 계정 확인 실패 | 2 잘못된 사용법
set -eu
usage() { echo "사용법: apply-push-guard.sh --check|--apply [--owner 내_GitHub_계정]" >&2; exit 2; }
mode=
owner=
while [ "$#" -gt 0 ]; do
  case "$1" in
    --check|--apply) [ -z "$mode" ] || usage; mode="${1#--}" ;;
    --owner) [ -n "${2:-}" ] || usage; owner="$2"; shift ;;
    *) usage ;;
  esac
  shift
done
[ -n "$mode" ] || usage

source="$(cd "$(dirname "$0")" && pwd)/push-guard.sh"
target="$HOME/.config/ysm/push-guard.sh"
# Git이 실행할 때 $HOME을 펼치도록 글자 그대로 저장한다.
# shellcheck disable=SC2016
command='sh "$HOME/.config/ysm/push-guard.sh"'
key=hook.ysm-push-guard
get() { git config --global --get-all "$1" || true; }

supported() {
  git version | awk '{ split($3, v, "."); exit !(v[1] > 2 || (v[1] == 2 && v[2] >= 54)) }'
}
status() {
  if ! supported; then echo UNSUPPORTED
  elif [ ! -f "$target" ] && [ -z "$(get "$key.command")" ]; then echo MISSING
  elif cmp -s "$source" "$target" && [ "$(get "$key.command")" = "$command" ] &&
    [ "$(get "$key.event")" = pre-push ] && [ "$(git config --global --type=bool --default=true --get "$key.enabled")" = true ] &&
    [ -n "$(get ysm.owner)" ]; then echo CURRENT
  else echo OLD
  fi
}
report() {
  echo "STATUS $(status) $target"
  echo "OWNER $(get ysm.owner | paste -s -d ' ' -)"
}

[ "$mode" = apply ] || { report; exit 0; }
supported || { report; echo "Git 2.54 이상으로 업데이트한 뒤 다시 실행하세요." >&2; exit 1; }
if [ -z "$owner" ] && [ -z "$(get ysm.owner)" ]; then
  owner="$(gh api user --jq .login 2>/dev/null)" && [ -n "$owner" ] || {
    echo "내 GitHub 계정을 확인하지 못했습니다. gh에 로그인하거나 --owner로 지정하세요." >&2
    exit 1
  }
fi
mkdir -p "$(dirname "$target")"
cp "$source" "$target"
if [ -n "$owner" ] && ! get ysm.owner | grep -qixF -- "$owner"; then
  git config --global --add ysm.owner "$owner"
fi
git config --global --replace-all "$key.event" pre-push
git config --global --replace-all "$key.command" "$command"
git config --global --unset-all "$key.enabled" || true
report
