#!/bin/sh
# 관리 구역의 줄 번호를 읽는다. 마커가 없으면 빈 값, 잘못됐으면 파일과 줄 번호를 출력하고 실패한다.
marker_bounds() {
  [ ! -e "$1" ] && return 0
  bounds="$(awk -v marker="$2" '
    {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      sub(/[[:space:]]+$/, "", line)
      if (line ~ ("^<!--[[:space:]]*" marker ":start")) {
        if (first || last || line !~ ("^<!-- " marker ":start( rev=[0-9]+)? -->$")) {
          error = NR
          exit
        }
        first = NR
      } else if (line ~ ("^<!--[[:space:]]*" marker ":end")) {
        if (!first || last || line != "<!-- " marker ":end -->") {
          error = NR
          exit
        }
        last = NR
      }
    }
    END {
      if (error || (first && !last)) {
        print FILENAME ":" (error ? error : first)
        exit 2
      }
      if (first) print first, last
    }
  ' "$1")" || {
    [ -z "$bounds" ] || printf 'INVALID %s (%s 시작·종료 마커를 확인한다)\n' "$bounds" "$2" >&2
    return 2
  }
  printf '%s' "$bounds"
}

render_marker_block() {
  first=${2% *}
  last=${2#* }
  before="$((first - 1))"
  after="$((last + 1))"
  if [ "$before" -gt 0 ]; then head -n "$before" "$1" || return; fi
  printf '%s\n' "$3" &&
    cat "$5" &&
    printf '%s\n' "$4" &&
    tail -n "+$after" "$1"
}
