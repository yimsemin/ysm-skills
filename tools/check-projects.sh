#!/bin/sh
# 로그인한 계정의 GitHub 저장소(보관·포크 제외)에서 공통 규칙 구역, Git 훅과 기여 검사 파일이 최신인지 조회한다.
# 사용: sh tools/check-projects.sh
# 기준은 이 폴더의 baseline/이고, 대상은 각 저장소의 기본 브랜치다. 조건부 규칙과 로컬 클론의 설정은 보지 않는다.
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
workflow_hash="$(git -C "$root" hash-object "$root/baseline/managed/$workflow")"
limit=200

repos="$(gh repo list --source --no-archived --limit "$limit" --json nameWithOwner --jq '.[].nameWithOwner')" ||
  { echo "저장소 목록을 읽지 못했다. gh auth status 로 로그인을 확인한다" >&2; exit 2; }
[ "$(printf '%s\n' "$repos" | grep -c .)" -lt "$limit" ] || echo "INFO 저장소를 ${limit}개까지만 조회한다" >&2

stale_found=0
error_found=0
for repo in $(printf '%s\n' "$repos" | sort); do
  # 첫 줄은 목록이 잘렸는지 여부, 이후는 "권한 해시 경로"다.
  tree="$(gh api "repos/$repo/git/trees/HEAD?recursive=1" --jq '.truncated, (.tree[] | select(.path == "AGENTS.md" or .path == ".github/workflows/ysm-contribution.yml" or (.path | startswith(".githooks/"))) | [.mode, .sha, .path] | @tsv)' 2>/dev/null)" &&
    [ "$(printf '%s\n' "$tree" | head -n 1)" = false ] ||
    { echo "ERROR   $repo (파일 목록)"; error_found=1; continue; }
  printf '%s\n' "$tree" | grep -q "${tab}AGENTS\.md\$" || { echo "NONE    $repo"; continue; }
  agents="$(gh api -H 'Accept: application/vnd.github.raw' "repos/$repo/contents/AGENTS.md" 2>/dev/null)" ||
    { echo "ERROR   $repo (AGENTS.md)"; error_found=1; continue; }
  block="$(printf '%s\n' "$agents" | sed -n '/^<!-- ysm-baseline:start/,/^<!-- ysm-baseline:end -->/p')"
  [ -n "$block" ] || { echo "NONE    $repo"; continue; }

  stale=""
  [ "$block" = "$expected" ] || stale="공통 규칙"
  for file in "$root"/baseline/managed/.githooks/*; do
    rel=".githooks/${file##*/}"
    want="100755$tab$(git -C "$root" hash-object "$file")$tab$rel"
    printf '%s\n' "$tree" | grep -qxF "$want" || stale="${stale:+$stale, }$rel"
  done
  printf '%s\n' "$tree" | grep -qxF "100644$tab$workflow_hash$tab$workflow" || stale="${stale:+$stale, }$workflow"
  if [ -z "$stale" ]; then
    echo "CURRENT $repo"
  else
    echo "STALE   $repo ($stale)"
    stale_found=1
  fi
done

[ "$error_found" = 0 ] || exit 2
exit "$stale_found"
