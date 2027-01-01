#!/bin/sh
# Codex에 작업 하나를 맡기고 마지막 답변과 남은 사용량만 출력한다.
# 사용: codex.sh [--account second] [--write] [--model 이름] [--effort 강도] [-C 폴더] --prompt-file 요청.md (또는 < 요청.md)
#       codex.sh [--account second] --check   로그인 상태 확인
#       codex.sh --account second --setup     2번째 계정 폴더 준비와 로그인 명령 안내
# 종료 코드: 2 사용법·환경 오류, 3 로그인 필요, 그 밖은 codex의 종료 코드.
# 확인한 버전: codex-cli 0.180.0. 다른 버전에서 실패하면 자동 검토 옵션과 debug models부터 확인한다.
# --account second가 없으면 2번째 계정 폴더를 읽지 않는다. 계정 설정 파일과 셸의 CODEX_HOME은 바꾸지 않는다.
set -eu

usage="usage: codex.sh [--account second] [--check|--setup] [--write] [--model NAME] [--effort LEVEL] [-C DIR] [--prompt-file FILE | < prompt]"
die() { echo "$1" >&2; exit "${2:-2}"; }

second="${CODEX_SECOND_HOME:-$HOME/.codex-second}"
account=default
action=run
sandbox=read-only
model=""
effort=medium
dir="."
while [ $# -gt 0 ]; do
  case "$1" in
    --account) [ $# -gt 1 ] && [ "$2" = second ] || die "$usage"; shift; account=second ;;
    --check) action=check ;;
    --setup) action=setup ;;
    --write) sandbox=workspace-write ;;
    --model) [ $# -gt 1 ] || die "$usage"; shift; model="$1" ;;
    --effort) [ $# -gt 1 ] || die "$usage"; shift; effort="$1" ;;
    --prompt-file) [ $# -gt 1 ] && [ -f "$2" ] || die "$usage"; shift; exec < "$1" ;;
    -C) [ $# -gt 1 ] || die "$usage"; shift; dir="$1" ;;
    *) die "$usage" ;;
  esac
  shift
done

# mise로 설치한 codex는 셸 설정을 읽지 않는 환경(PowerShell 등)의 PATH에 없어 shim 폴더도 찾는다.
if ! command -v codex >/dev/null 2>&1; then
  shims="$HOME/.local/share/mise/shims"
  [ -z "${LOCALAPPDATA:-}" ] || shims="$(cygpath -u "$LOCALAPPDATA")/mise/shims"
  PATH="$PATH:$shims"
fi
command -v codex >/dev/null 2>&1 || die "codex 명령이 없습니다. Codex CLI를 설치한 컴퓨터에서 실행하세요."

# 2번째 계정의 Codex 안에서 호출해도 옵션이 없으면 기본 계정을 쓴다.
if [ "$account" = second ]; then
  home="$second"
  label="2번째 계정"
elif [ -z "${CODEX_HOME:-}" ] || [ "$CODEX_HOME" = "$second" ]; then
  home="$HOME/.codex"
  label="기본 계정"
else
  home="$CODEX_HOME"
  label="기본 계정"
fi

login_guide() {
  if [ "$account" != second ]; then
    echo "Codex에 로그인되어 있지 않습니다. 터미널에서 codex login을 실행하세요."
    return
  fi
  cat <<EOF
2번째 계정에 로그인되어 있지 않습니다. 아래 명령을 직접 실행하고, 시크릿 창에서 2번째 계정으로 로그인하세요.
ChatGPT 보안 설정에서 기기 코드 로그인을 켜야 합니다.

  PowerShell: \$env:CODEX_HOME="\$HOME\\.codex-second"; codex login --device-auth; Remove-Item Env:CODEX_HOME
  macOS·Linux: CODEX_HOME="\$HOME/.codex-second" codex login --device-auth
EOF
}
logged_in() { [ -d "$home" ] && CODEX_HOME="$home" codex login status >/dev/null 2>&1; }

case "$action" in
  setup)
    [ "$account" = second ] || die "$usage"
    mkdir -p "$second"
    config="$second/config.toml"
    if ! grep -q '^[[:space:]]*cli_auth_credentials_store' "$config" 2>/dev/null; then
      # 최상위 키는 첫 표([...])보다 앞에 있어야 한다.
      tmp="$(mktemp)"
      { echo 'cli_auth_credentials_store = "file"'; if [ -f "$config" ]; then cat "$config"; fi; } > "$tmp"
      cat "$tmp" > "$config"
      rm -f "$tmp"
    fi
    echo "READY $second"
    logged_in && echo "LOGGED_IN" || login_guide
    exit 0 ;;
  check)
    logged_in || { login_guide; exit 3; }
    echo "LOGGED_IN $home"
    exit 0 ;;
esac

logged_in || { login_guide >&2; exit 3; }
[ ! -t 0 ] || die "$usage"
[ -d "$dir" ] || die "폴더가 없습니다: $dir"

# 모델을 지정하지 않으면 계정의 모델 목록에서 버전이 가장 높은 sol을 고른다.
if [ -z "$model" ]; then
  model="$(CODEX_HOME="$home" codex debug models 2>/dev/null |
    grep -oE '"slug": ?"gpt-[0-9]+(\.[0-9]+)?-sol"' |
    sed 's/.*"\(gpt-[^"]*\)"$/\1/' |
    awk -F- '{ split($2, v, "."); n = v[1] * 1000 + v[2]; if (n > best) { best = n; name = $0 } } END { print name }')"
  [ -n "$model" ] || die "모델 목록에서 sol 모델을 찾지 못했습니다. --model로 지정하세요."
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# 샌드박스 밖 실행 요청은 Codex의 자동 검토가 승인하거나 거부한다.
set -- exec -m "$model" -s "$sandbox" -C "$dir" --json -o "$work/answer" \
  -c "model_reasoning_effort=\"$effort\"" \
  -c 'approval_policy="on-request"' --approvals-reviewer auto_review
# Windows는 계정 폴더에 샌드박스 설정이 없으면 파일 읽기도 승인 대기 후 거부된다.
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) set -- "$@" -c 'windows.sandbox="unelevated"' ;;
esac
git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || set -- "$@" --skip-git-repo-check

# 승인이 없어 못 한 일은 답변의 표시 줄로 받아 직접 승인 방법을 안내한다.
cat > "$work/prompt"
cat >> "$work/prompt" <<'EOF'


승인이 거부되거나 사용자의 직접 승인이 필요해 끝내지 못한 일이 있으면, 우회하지 말고 답변 마지막 줄에 "NEEDS_APPROVAL: <못 한 일>"을 적는다. 없으면 적지 않는다.
EOF

# 과부하 재시도 같은 오류 알림은 끝나기 전에도 보이게 바로 출력한다.
{ CODEX_HOME="$home" codex "$@" - < "$work/prompt" 2> "$work/errors" || echo "$?" > "$work/status"; } |
  tee "$work/events" |
  { grep --line-buffered '^{"type":"error"' || true; } |
  while IFS= read -r event; do
    printf '%s\n' "$event" | sed 's/.*"message":"\(.*\)"}$/codex 알림: \1/' >&2
  done
status="$(cat "$work/status" 2>/dev/null || echo 0)"

if [ -s "$work/answer" ]; then cat "$work/answer"; echo; fi
if [ "$status" != 0 ]; then
  echo "--- codex 실패 (종료 코드 $status)" >&2
  grep -E '"(error|turn\.failed)"' "$work/events" | tail -3 >&2 || true
  tail -15 "$work/errors" >&2
fi

echo "---"
thread="$(sed -n 's/.*"thread_id":"\([0-9a-f-]*\)".*/\1/p' "$work/events" | head -1)"
echo "$label · 모델 $model · 추론 $effort · $sandbox${thread:+ · 세션 $thread}"
if [ -n "$thread" ] && grep -q '^NEEDS_APPROVAL:' "$work/answer" 2>/dev/null; then
  resume="codex resume $thread -a on-request -c approvals_reviewer=user"
  echo
  echo "직접 승인이 필요합니다. 터미널에서 아래 명령을 실행하고, 못 한 일을 다시 요청한 뒤 승인 창에서 허용 범위를 고르세요."
  ps_set=""; ps_unset=""; sh_set=""
  if [ "$account" = second ]; then
    ps_set='$env:CODEX_HOME="$HOME\.codex-second"; '
    ps_unset='; Remove-Item Env:CODEX_HOME'
    sh_set='CODEX_HOME="$HOME/.codex-second" '
  fi
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) printf '  PowerShell: %s%s -c windows.sandbox=unelevated -C "%s"%s\n' "$ps_set" "$resume" "$(cygpath -w "$(cd "$dir" && pwd)")" "$ps_unset" ;;
    *) printf '  %s%s -C "%s"\n' "$sh_set" "$resume" "$(cd "$dir" && pwd)" ;;
  esac
  echo
fi
record=""
[ -z "$thread" ] || record="$(find "$home/sessions" -name "*$thread.jsonl" 2>/dev/null | head -1)"
if [ -z "$record" ]; then
  echo "사용량 기록을 찾지 못했습니다."
  exit "$status"
fi
last="$(grep '"token_count"' "$record" | tail -1 || true)"
field() { printf '%s' "$last" | sed -n "s/.*\"$1\":{[^}]*\"$2\":\([0-9.]*\).*/\1/p"; }
for limit in primary secondary; do
  used="$(field $limit used_percent)"
  [ -n "$used" ] || continue
  minutes="$(field $limit window_minutes)"
  reset="$(field $limit resets_at)"
  when="$(date -d "@$reset" '+%m-%d %H:%M' 2>/dev/null || date -r "$reset" '+%m-%d %H:%M' 2>/dev/null || true)"
  awk -v m="$minutes" -v u="$used" -v w="$when" 'BEGIN {
    name = (m == 300) ? "5시간" : (m == 10080) ? "주간" : m "분"
    printf "남은 %s 한도 %g%%%s\n", name, 100 - u, (w == "" ? "" : " (초기화 " w ")")
  }'
done
exit "$status"
