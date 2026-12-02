#!/bin/sh
# GitHub 기본 브랜치의 공통 규칙 구역, Git 훅, PR 양식과 설치된 기여 검사 파일을 비교한다.
# 사용: sh tools/check-projects.sh [소유자/저장소 ...]
# 저장소 목록을 생략하면 로그인한 계정의 저장소(보관·포크 제외)를 확인한다.
# 기준은 이 폴더의 baseline/이다. 로컬 훅 활성화 여부와 GitHub 설정은 보지 않는다.
# 읽기 전용이며 결과는 화면에만 출력한다. 공개 로그에 비공개 저장소 이름이 남지 않게 GitHub Actions에서는 실행하지 않는다.
# 상태: CURRENT 최신 | STALE 낡음 | NONE 미적용 | ERROR 조회 실패
# 종료 코드: 0 낡은 저장소 없음 | 1 STALE 있음 | 2 ERROR 또는 실행 불가
set -u
[ -z "${GITHUB_ACTIONS:-}" ] || { echo "GitHub Actions에서는 실행하지 않는다" >&2; exit 2; }
root="$(cd "$(dirname "$0")/.." && pwd)"
body="$root/baseline/agents-block.md"
rev="$(cksum < "$body" | cut -d' ' -f1)"
expected="$(printf '<!-- ysm-baseline:start rev=%s -->\n' "$rev"; cat "$body"; echo '<!-- ysm-baseline:end -->')"
tab="$(printf '\t')"
workflow='.github/workflows/ysm-contribution.yml'
expected_files="$(
  cd "$root/baseline/managed" || exit 2
  find . -type f | LC_ALL=C sort | while IFS= read -r file; do
    rel="${file#./}"
    if [ "${rel#.githooks/}" != "$rel" ]; then mode=100755; else mode=100644; fi
    printf '%s\t%s\t%s\n' "$mode" "$(git -C "$root" hash-object "$root/baseline/managed/$rel")" "$rel"
  done
)" || exit 2
limit=200

if [ "$#" -gt 0 ]; then
  repos="$(printf '%s\n' "$@")"
else
  repos="$(gh repo list --source --no-archived --limit "$limit" --json nameWithOwner --jq '.[].nameWithOwner')" ||
    { echo "저장소 목록을 읽지 못했다. gh auth status 로 로그인을 확인한다" >&2; exit 2; }
  [ "$(printf '%s\n' "$repos" | grep -c .)" -lt "$limit" ] || echo "INFO 저장소를 ${limit}개까지만 조회한다" >&2
fi
echo "INFO GitHub 기본 브랜치의 관리 파일만 확인합니다. 브랜치 보호와 로컬 훅 활성화는 별도 점검 대상입니다."

stale_found=0
error_found=0
for repo in $(printf '%s\n' "$repos" | sort -u); do
  # 첫 줄은 목록이 잘렸는지 여부, 이후는 "권한 해시 경로"다.
  tree="$(gh api "repos/$repo/git/trees/HEAD?recursive=1" --jq '.truncated, (.tree[] | select(.path == "AGENTS.md" or .path == ".github/pull_request_template.md" or .path == ".github/workflows/ysm-contribution.yml" or (.path | startswith(".githooks/"))) | [.mode, .sha, .path] | @tsv)' 2>/dev/null)" &&
    [ "$(printf '%s\n' "$tree" | head -n 1)" = false ] ||
    { echo "ERROR   $repo (파일 목록)"; error_found=1; continue; }
  printf '%s\n' "$tree" | grep -q "${tab}AGENTS\.md\$" || { echo "NONE    $repo"; continue; }
  agents="$(gh api -H 'Accept: application/vnd.github.raw' "repos/$repo/contents/AGENTS.md" 2>/dev/null)" ||
    { echo "ERROR   $repo (AGENTS.md)"; error_found=1; continue; }
  block="$(printf '%s\n' "$agents" | sed -n '/^<!-- ysm-baseline:start/,/^<!-- ysm-baseline:end -->/p')"
  [ -n "$block" ] || { echo "NONE    $repo"; continue; }

  stale=""
  workflow_note=""
  if ! printf '%s\n' "$tree" | cut -f3 | grep -qxF "$workflow"; then
    workflow_note=' (기여 검사 미설치)'
  fi
  [ "$block" = "$expected" ] || stale="공통 규칙"
  while IFS= read -r want; do
    rel="${want##*"$tab"}"
    if [ "$rel" = "$workflow" ] && [ -n "$workflow_note" ]; then continue; fi
    printf '%s\n' "$tree" | grep -qxF "$want" || stale="${stale:+$stale, }$rel"
  done <<EOF
$expected_files
EOF
  if [ -z "$stale" ]; then
    printf 'CURRENT %s%s\n' "$repo" "$workflow_note"
  else
    printf 'STALE   %s (%s)%s\n' "$repo" "$stale" "$workflow_note"
    stale_found=1
  fi
done

[ "$error_found" = 0 ] || exit 2
exit "$stale_found"
