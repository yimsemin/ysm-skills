#!/bin/sh
# 전역 지침(Claude·Codex)을 점검하고 적용한다. AI 토큰을 쓰지 않는다.
# 사용: apply-global.sh --check|--diff|--apply [--home DIR] [--only claude|codex]
#   --check: 파일마다 `STATUS <MISSING|UNMARKED|OLD|CURRENT|NOAPP> <경로>`를 출력한다.
#            NOAPP = 그 에이전트 폴더(~/.codex 등)가 없어 건드리지 않는다.
#            INVALID = 잘못된 마커 또는 지침과 설정이 같은 파일. 종료 코드 2를 반환한다.
#   --diff : 적용하면 바뀔 내용을 보여 준다.
#   --apply: 지침의 마커 구역(ysm-global)을 쓴다. 쓰기 전에 기존 지침 파일을 .bak-시각으로 백업한다.
#   UNMARKED = 마커 없이 사용자 줄만 있는 파일. 구역을 맨 위에 추가하며, 겹치는 옛 줄은 호출한 쪽이 정리한다.
set -eu

usage="usage: apply-global.sh --check|--diff|--apply [--home DIR] [--only claude|codex]"
mode=""
only=""
home="${HOME}"
while [ $# -gt 0 ]; do
  case "$1" in
    --check) mode=check ;;
    --diff) mode=diff ;;
    --apply) mode=apply ;;
    --home) shift; home="${1:-}" ;;
    --only) shift; only="${1:-}" ;;
    *) echo "$usage" >&2; exit 2 ;;
  esac
  shift
done
[ -n "$mode" ] || { echo "$usage" >&2; exit 2; }

here="$(cd "$(dirname "$0")" && pwd)"
. "$here/../tools/marker-block.sh"
body="$here/agents.md"
# 정본 내용의 체크섬. 지침이 바뀔 때만 달라지고, 대상의 시작 마커에 기록한다(baseline/apply.sh와 같은 방식).
rev="$(cksum < "$body" | cut -d' ' -f1)"
start="<!-- ysm-global:start rev=$rev -->"
end="<!-- ysm-global:end -->"
claude_md="$home/.claude/CLAUDE.md"
codex_md="$home/.codex/AGENTS.md"
case "$only" in
  "") set -- "$claude_md" "$codex_md" ;;
  claude) set -- "$claude_md" ;;
  codex) set -- "$codex_md" ;;
  *) echo "--only는 claude 또는 codex" >&2; exit 2 ;;
esac
# Codex 2번째 계정 폴더(.codex-second)는 있을 때만 같은 지침을 관리한다.
if [ "$only" != claude ] && [ -d "$home/.codex-second" ]; then set -- "$@" "$home/.codex-second/AGENTS.md"; fi

render() {
  f="$1"
  if [ ! -f "$f" ]; then
    { echo "$start"; cat "$body"; echo "$end"; }
  elif [ -n "$2" ]; then
    render_marker_block "$f" "$2" "$start" "$end" "$body"
  else
    { echo "$start"; cat "$body"; echo "$end"; echo; cat "$f"; }
  fi
}

md_status() {
  f="$1"
  if [ ! -f "$f" ] && [ ! -d "$(dirname "$f")" ]; then echo NOAPP
  elif [ ! -f "$f" ]; then echo MISSING
  elif [ -z "$2" ]; then echo UNMARKED
  else
    expected="$(render "$f" "$2")" || return 2
    if [ "$expected" = "$(cat "$f")" ]; then echo CURRENT; else echo OLD; fi
  fi
}

backup() {
  if [ -f "$1" ]; then cp -p "$1" "$1.bak-$(date +%Y%m%d%H%M%S)"; fi
}

# 변경하기 전에 선택한 입력을 모두 점검한다.
for f do
  if [ "$f" -ef "$home/.claude/settings.json" ]; then
    printf 'INVALID %s (지침이 Claude Code 설정과 같은 파일을 가리킨다)\n' "$f" >&2
    exit 2
  fi
  marker_bounds "$f" ysm-global >/dev/null || exit 2
done

for f do
  markers="$(marker_bounds "$f" ysm-global)" || exit 2
  s="$(md_status "$f" "$markers")"
  [ "$s" = NOAPP ] && { [ "$mode" = check ] && echo "STATUS NOAPP $f"; continue; }
  case "$mode" in
    check) echo "STATUS $s $f" ;;
    diff)
      [ "$s" = CURRENT ] && continue
      echo "--- $f ($s)"
      if [ -f "$f" ]; then
        render "$f" "$markers" | diff -u "$f" - | sed '1,2d'
      else
        render "$f" "$markers" | sed 's/^/+ /'
      fi
      ;;
    apply)
      [ "$s" = CURRENT ] && { echo "CURRENT $f"; continue; }
      mkdir -p "$(dirname "$f")"
      tmp="$(mktemp)"
      trap 'rm -f "$tmp"' EXIT
      render "$f" "$markers" > "$tmp"
      backup "$f"; cat "$tmp" > "$f"; rm -f "$tmp"
      trap - EXIT
      echo "APPLIED $s $f"
      ;;
  esac
done
