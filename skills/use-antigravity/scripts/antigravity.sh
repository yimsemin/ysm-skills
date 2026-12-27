#!/bin/sh
# Antigravity CLI(agy)에 작업 하나를 맡기고 답변과 남은 사용량만 출력한다.
# 사용: antigravity.sh [--write] [--model 이름] [--effort 강도] [-C 폴더] --prompt-file 요청.md (또는 < 요청.md)
#       antigravity.sh --check   로그인 상태 확인
# 종료 코드: 1 작업 실패, 2 사용법·환경 오류, 3 로그인 필요.
# 확인한 버전: agy 1.6.4. agy는 해석하지 못하는 권한 규칙을 무시하므로, 새 버전에서는 금지 규칙부터 시험한다.
# agy의 설정 파일은 바꾸지 않고 이 호출에만 권한 규칙을 건다.
set -eu

usage="usage: antigravity.sh [--check] [--write] [--model NAME] [--effort LEVEL] [-C DIR] [--prompt-file FILE | < prompt]"
die() { echo "$1" >&2; exit "${2:-2}"; }

action=run
access=read-only
model=""
effort=medium
dir="."
while [ $# -gt 0 ]; do
  case "$1" in
    --check) action=check ;;
    --write) access=write ;;
    --model) [ $# -gt 1 ] || die "$usage"; shift; model="$1" ;;
    --effort) [ $# -gt 1 ] || die "$usage"; shift; effort="$1" ;;
    --prompt-file) [ $# -gt 1 ] && [ -f "$2" ] || die "$usage"; shift; exec < "$1" ;;
    -C) [ $# -gt 1 ] || die "$usage"; shift; dir="$1" ;;
    *) die "$usage" ;;
  esac
  shift
done

# 설치 직후의 셸은 PATH가 갱신되기 전이라 기본 설치 위치도 찾는다.
agy="$(command -v agy || true)"
for candidate in "${LOCALAPPDATA:-}/agy/bin/agy.exe" "$HOME/.local/bin/agy"; do
  [ -n "$agy" ] || { [ -x "$candidate" ] && agy="$candidate"; } || true
done
[ -n "$agy" ] || die "agy 명령이 없습니다. 설치 안내: https://antigravity.google/docs/getting-started?tab=cli"

if ! "$agy" login --status </dev/null 2>&1 | grep -q 'Signed in'; then
  echo "Antigravity에 로그인되어 있지 않습니다. 터미널에서 agy를 실행해 로그인하세요." >&2
  exit 3
fi
[ "$action" != check ] || { echo "LOGGED_IN"; exit 0; }

[ ! -t 0 ] || die "$usage"
cd "$dir" 2>/dev/null || die "폴더가 없습니다: $dir"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

prompt="$(cat)

명령 실행이나 승인이 막혀 끝내지 못한 일이 있으면, 우회하지 말고 답변 마지막 줄에 \"NEEDS_APPROVAL: <못 한 일>\"을 적는다. 없으면 적지 않는다."
# 요청은 명령줄 인자로 전달되므로 Windows 길이 제한을 넘지 않아야 한다.
[ "$(printf '%s' "$prompt" | wc -c)" -le 30000 ] || die "요청이 너무 깁니다. 긴 자료는 작업 폴더의 파일로 두고 경로를 적으세요."

# 기본 설정은 승인 없이 명령을 실행하므로 항상 금지하고, 읽기 전용은 파일 쓰기도 금지한다.
if [ "$access" = write ]; then
  rules='"command(*)","mcp(*)"'
  set -- --mode accept-edits
else
  rules='"write_file(*)","command(*)","mcp(*)"'
  set --
fi
[ -z "$model" ] || set -- "$@" --model "$model"

status=0
MSYS2_ARG_CONV_EXCL='*' "$agy" "$@" --effort "$effort" --sandbox --disable-slash-commands \
  --settings "{\"permissions\":{\"deny\":[$rules]}}" --output-format json -p "$prompt" \
  </dev/null > "$work/result" 2> "$work/errors" || status=$?

# JSON 문자열 필드 하나를 풀어서 출력한다(jq 없이 동작해야 한다).
json_field() {
  awk -v key="\"$1\":\"" '
    { text = text $0 }
    END {
      start = index(text, key)
      if (!start) exit
      for (i = start + length(key); i <= length(text); i++) {
        c = substr(text, i, 1)
        if (c == "\"") break
        if (c != "\\") { printf "%s", c; continue }
        c = substr(text, ++i, 1)
        if (c == "n") printf "\n"
        else if (c == "t") printf "\t"
        else if (c == "r") continue
        else if (c == "u") {
          code = substr(text, i + 1, 4); i += 4
          if (code == "003c") printf "<"
          else if (code == "003e") printf ">"
          else if (code == "0026") printf "&"
          else printf "\\u%s", code
        } else printf "%s", c
      }
      printf "\n"
    }' "$work/result"
}

json_field response > "$work/answer"
cat "$work/answer"
if [ "$status" != 0 ] || [ "$(json_field status)" != SUCCESS ]; then
  echo "--- agy 실패 (종료 코드 $status)" >&2
  json_field error >&2
  tail -15 "$work/errors" >&2
  status=1
fi

echo "---"
session="$(json_field conversation_id)"
echo "모델 ${model:-기본값} · 추론 $effort · $access${session:+ · 세션 $session}"
if [ -n "$session" ] && grep -q '^NEEDS_APPROVAL:' "$work/answer"; then
  resume="agy --conversation $session --mode accept-edits"
  echo
  echo "직접 승인이 필요합니다. 터미널에서 아래 명령을 실행하고, 못 한 일을 다시 요청한 뒤 승인 창에서 허용 범위를 고르세요."
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) echo "  PowerShell: Set-Location \"$(cygpath -w "$PWD")\"; $resume" ;;
    *) echo "  cd \"$PWD\" && $resume" ;;
  esac
  echo
fi

# 출력 형식: 모델 묶음<TAB>Weekly Limit Remaining<TAB>90%<TAB>초기화 시각(UTC)
"$agy" usage </dev/null 2>/dev/null | tr -d '\r' | grep 'Limit Remaining' > "$work/usage" || true
[ -s "$work/usage" ] || echo "남은 사용량을 확인하지 못했습니다."
tab="$(printf '\t')"
while IFS="$tab" read -r group kind left reset; do
  case "$kind" in
    Weekly*) name="주간" ;;
    Five*|5*) name="5시간" ;;
    *) name="${kind% Limit Remaining}" ;;
  esac
  [ "$group" = "Gemini Models" ] || name="$group $name"
  # macOS date 형식을 먼저 시도한다. GNU date는 -j를 거부하므로 ISO 시각을 바로 읽는다.
  if epoch="$(date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$reset" +%s 2>/dev/null)"; then
    when="$(date -r "$epoch" '+%m-%d %H:%M')"
  else
    when="$(date -d "$reset" '+%m-%d %H:%M' 2>/dev/null || true)"
  fi
  echo "남은 $name 한도 $left${when:+ (초기화 $when)}"
done < "$work/usage"
exit "$status"
