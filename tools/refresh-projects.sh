#!/bin/sh
# 정본 한 벌로 지정한 로컬 저장소의 관리 파일을 확인한다.
# 사용: refresh-projects.sh [--update | --apply --source-commit <미리 본 정본 커밋>] <폴더>...
# 기본은 미리보기다. --update는 한 실행에서 정본을 고정하고 안전한 갱신과 검증을 마친다.
# 종료 코드: 0 완료 | 1 첫 적용·충돌·포크로 보류 | 2 조회·실행·검증 오류
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
mode=preview
expected_commit=
usage() { echo "사용법: refresh-projects.sh [--update | --apply --source-commit <미리 본 정본 커밋>] <폴더>..." >&2; exit 2; }
while [ "$#" -gt 0 ]; do
  case "$1" in
    --apply|--update) [ "$mode" = preview ] || usage; mode="${1#--}"; shift ;;
    --source-commit) [ -n "${2:-}" ] || usage; expected_commit="$2"; shift 2 ;;
    --) shift; break ;;
    --*) usage ;;
    *) break ;;
  esac
done
[ "$#" -gt 0 ] || usage
[ "$mode" != apply ] || [ -n "$expected_commit" ] || usage
source_commit="$(git -C "$root" rev-parse HEAD)" || exit 2
if [ -n "$expected_commit" ] && [ "$expected_commit" != "$source_commit" ]; then
  echo "ERROR 미리 본 정본($expected_commit)과 현재 정본($source_commit)이 다르다. 다시 미리 본다" >&2
  exit 2
fi
dirty="$(git -C "$root" status --porcelain --untracked-files=all -- baseline tools/marker-block.sh tools/refresh-projects.sh)" || exit 2
if [ -n "$dirty" ]; then
  echo "ERROR 정본 폴더에 로컬 변경이 있다. 깨끗한 체크아웃에서 다시 실행한다" >&2
  exit 2
fi
# 실행 중 작업 폴더가 바뀌어도 모든 대상에 같은 커밋의 파일을 쓴다.
snapshot="$(mktemp -d)" || exit 2
trap 'rm -rf -- "$snapshot"' EXIT
git -C "$root" archive -o "$snapshot/source.tar" "$source_commit" baseline tools/marker-block.sh &&
  tar -xf "$snapshot/source.tar" -C "$snapshot" || exit 2
echo "정본 $source_commit"

result=0
current=0
updated=0
dry=
[ "$mode" != preview ] || dry=--dry-run
for project do
  if report="$(sh "$snapshot/baseline/apply.sh" --refresh ${dry:+"$dry"} "$project" 2>&1)"; then
    if [ "$report" = CURRENT ]; then
      current=$((current + 1))
      continue
    fi
    if [ "$mode" = preview ]; then
      files="$(printf '%s\n' "$report" | sed 's/^UPDATED //' | paste -s -d ',' -)"
      printf 'PLAN %s (%s)\n' "$project" "$files"
      continue
    fi
    if ! verification="$(sh "$snapshot/baseline/apply.sh" --refresh --dry-run "$project" 2>&1)" || [ "$verification" != CURRENT ]; then
      printf 'ERROR %s (갱신 후 검증 실패. %s)\n' "$project" "$(printf '%s\n' "${verification:-적용된 파일을 확인한다}" | paste -s -d ' ' -)"
      result=2
      continue
    fi
    updated=$((updated + 1))
    if [ "$mode" = apply ]; then
      files="$(printf '%s\n' "$report" | sed 's/^UPDATED //' | paste -s -d ',' -)"
      printf 'UPDATED %s (%s)\n' "$project" "$files"
    fi
  else
    case "$report" in
      FORK\ *) state=FORK; report="${report#FORK }"; code=1 ;;
      UNKNOWN\ *) state=NONE; report="${report#UNKNOWN }"; code=1 ;;
      REVIEW\ *) state=REVIEW; report="${report#REVIEW }"; code=1 ;;
      INVALID\ *) state=REVIEW; report="${report#INVALID }"; code=1 ;;
      *) state=ERROR; report="${report#ERROR }"; code=2 ;;
    esac
    printf '%s %s (%s)\n' "$state" "$project" "$(printf '%s\n' "${report:-갱신 실패}" | paste -s -d ' ' -)"
    if [ "$code" -gt "$result" ]; then result="$code"; fi
  fi
done
[ "$mode" = preview ] || printf 'UPDATED %s개 (검증 완료)\n' "$updated"
printf 'CURRENT %s개\n' "$current"
exit "$result"
