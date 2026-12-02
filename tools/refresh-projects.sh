#!/bin/sh
# 정본 한 벌로 지정한 로컬 저장소의 관리 파일을 확인한다.
# 사용: refresh-projects.sh [--apply] <폴더>...
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
mode=--dry-run
if [ "${1:-}" = --apply ]; then mode=""; shift; fi
[ "$#" -gt 0 ] || { echo "사용법: refresh-projects.sh [--apply] <폴더>..." >&2; exit 2; }
source_commit="$(git -C "$root" rev-parse HEAD)" || exit 2
echo "정본 $source_commit"
if ! git -C "$root" diff HEAD --quiet -- baseline tools/marker-block.sh; then
  echo "INFO 정본 폴더의 로컬 변경도 사용한다"
fi

result=0
current=0
for project do
  if report="$(sh "$root/baseline/apply.sh" --refresh ${mode:+"$mode"} "$project" 2>&1)"; then
    if [ "$report" = CURRENT ]; then
      current=$((current + 1))
    else
      if [ "$mode" = --dry-run ]; then state=PLAN; else state=UPDATED; fi
      files="$(printf '%s\n' "$report" | sed 's/^UPDATED //' | paste -s -d ',' -)"
      printf '%s %s (%s)\n' "$state" "$project" "$files"
    fi
  else
    code=$?
    report="${report#REVIEW }"
    report="${report#UNKNOWN }"
    printf 'REVIEW %s (%s)\n' "$project" "$report"
    if [ "$code" -gt "$result" ]; then result="$code"; fi
  fi
done
printf 'CURRENT %s개\n' "$current"
exit "$result"
