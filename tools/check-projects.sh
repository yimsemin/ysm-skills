#!/bin/sh
# GitHub 기본 브랜치의 공통 규칙 구역, Git 훅, PR 양식과 설치된 기여 검사 파일을 비교한다.
# 사용: sh tools/check-projects.sh [--audit] [소유자/저장소 ...]
# 저장소 목록을 생략하면 로그인한 계정의 저장소(보관·포크 제외)를 확인한다.
# 기준은 이 폴더의 baseline/이다. 로컬 훅 활성화 여부와 GitHub 설정은 보지 않는다.
# 읽기 전용이며 결과는 화면에만 출력한다. 공개 로그에 비공개 저장소 이름이 남지 않게 GitHub Actions에서는 실행하지 않는다.
# 상태: CURRENT 최신 | STALE 낡음 | NONE 미적용 | ERROR 조회 실패
# 종료 코드: 0 낡은 저장소 없음 | 1 STALE 있음 | 2 ERROR 또는 실행 불가
set -u
audit=0
if [ "${1:-}" = --audit ]; then audit=1; shift; fi
[ -z "${GITHUB_ACTIONS:-}" ] || { echo "GitHub Actions에서는 실행하지 않는다" >&2; exit 2; }
root="$(cd "$(dirname "$0")/.." && pwd)"
body="$root/baseline/agents-block.md"
history="$root/baseline/managed-history.txt"
rev="$(cksum < "$body" | cut -d' ' -f1)"
expected="$(printf '<!-- ysm-baseline:start rev=%s -->\n' "$rev"; cat "$body"; echo '<!-- ysm-baseline:end -->')"
tab="$(printf '\t')"
finding() {
  [ "$audit" = 0 ] || printf 'AUDIT\t%s\t%s\t%s\n' "$1" "$repo" "$2"
}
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
    { echo "ERROR   $repo (파일 목록)"; finding error '기본 브랜치의 파일 목록을 다시 조회합니다.'; error_found=1; continue; }
  if ! printf '%s\n' "$tree" | grep -q "${tab}AGENTS\.md\$"; then
    echo "NONE    $repo"
    finding baseline absent
    finding decide 'ysm 베이스라인을 처음 적용할지 결정합니다.'
    continue
  fi
  agents="$(gh api -H 'Accept: application/vnd.github.raw' "repos/$repo/contents/AGENTS.md" 2>/dev/null)" ||
    { echo "ERROR   $repo (AGENTS.md)"; finding error '기본 브랜치의 AGENTS.md를 다시 조회합니다.'; error_found=1; continue; }
  block="$(printf '%s\n' "$agents" | sed -n '/^<!-- ysm-baseline:start/,/^<!-- ysm-baseline:end -->/p')"
  if [ -z "$block" ]; then
    echo "NONE    $repo"
    finding baseline absent
    finding decide 'ysm 베이스라인을 처음 적용할지 결정합니다.'
    continue
  fi

  stale=""
  workflow_note=""
  if ! printf '%s\n' "$tree" | cut -f3 | grep -qxF "$workflow"; then
    workflow_note=' (기여 검사 미설치)'
  fi
  [ "$block" = "$expected" ] || stale="공통 규칙"
  legacy=0
  below=0
  review=0
  minimum_update=0
  if [ "$audit" = 1 ] && [ -n "$stale" ]; then
    block_rev="$(printf '%s\n' "$block" | sed '1d;$d' | cksum | cut -d' ' -f1)"
    if grep -qxF "require AGENTS.md rev=$block_rev" "$history"; then
      minimum_update=1
    # 버전 표기가 없는 이전 형식의 이관도 안내한다.
    elif ! printf '%s\n' "$block" | grep -qF '/baseline/project-standard.md' &&
      printf '%s\n' "$block" | grep -qFx '### Git' &&
      printf '%s\n' "$block" | grep -qF 'release-project'; then
      legacy=1
    elif [ "$block_rev" != "$rev" ] && ! grep -qxF "AGENTS.md rev=$block_rev" "$history"; then
      review=1
      printf 'FILE %s AGENTS.md 배포본 확인 필요\n' "$repo"
    fi
  fi
  while IFS= read -r want; do
    rel="${want##*"$tab"}"
    if [ "$rel" = "$workflow" ] && [ -n "$workflow_note" ]; then continue; fi
    if ! printf '%s\n' "$tree" | grep -qxF "$want"; then
      stale="${stale:+$stale, }$rel"
      if [ "$audit" = 1 ]; then
        actual="$(printf '%s\n' "$tree" | awk -F '\t' -v rel="$rel" '$3 == rel {print; exit}')"
        if [ -z "$actual" ]; then
          printf 'FILE %s %s 누락\n' "$repo" "$rel"
        else
          if [ "${actual%%"$tab"*}" != "${want%%"$tab"*}" ]; then
            printf 'FILE %s %s 파일 모드 %s → %s\n' "$repo" "$rel" "${actual%%"$tab"*}" "${want%%"$tab"*}"
          fi
          if [ "${actual#*"$tab"}" != "${want#*"$tab"}" ]; then
            hash="${actual#*"$tab"}"
            hash="${hash%%"$tab"*}"
            if grep -qxF "require $rel $hash" "$history"; then
              minimum_update=1
              printf 'FILE %s %s 최소 기준 미달\n' "$repo" "$rel"
            elif grep -qxF "$rel $hash" "$history"; then
              printf 'FILE %s %s 이전 배포본 사용\n' "$repo" "$rel"
            else
              review=1
              printf 'FILE %s %s 배포본 확인 필요\n' "$repo" "$rel"
            fi
          fi
        fi
        case "$rel" in
          .githooks/*)
            if [ -z "$actual" ]; then
              below=1
              finding act '누락된 공통 Git 훅을 확인하고, 프로젝트 전용 검사를 보존하며 복구합니다.'
            elif [ "${actual%%"$tab"*}" != 100755 ]; then
              below=1
              finding act '공통 Git 훅의 실행 권한을 확인하고 Git 파일 모드를 100755로 맞춥니다.'
            fi ;;
          .github/pull_request_template.md)
            if [ -z "$actual" ]; then
              below=1
              finding act '누락된 공통 PR 템플릿을 복구합니다.'
            fi ;;
        esac
      fi
    fi
  done <<EOF
$expected_files
EOF
  if [ "$legacy" = 1 ]; then
    below=1
    finding act '이전 공통 규칙과 Git 훅을 현재 베이스라인으로 이관합니다. 갱신 미리보기에서 프로젝트 고유 규칙과 훅을 확인합니다.'
  elif [ "$minimum_update" = 1 ]; then
    below=1
    finding act '최소 기준에 미달한 관리 파일을 갱신합니다. 갱신 미리보기에서 대상 파일을 확인합니다.'
  fi
  if [ "$below" = 1 ]; then
    finding baseline below
  elif [ "$review" = 1 ]; then
    finding baseline review
  else
    finding baseline met
  fi
  if [ -z "$stale" ]; then
    printf 'CURRENT %s%s\n' "$repo" "$workflow_note"
  else
    printf 'STALE   %s (%s)%s\n' "$repo" "$stale" "$workflow_note"
    stale_found=1
  fi
done

[ "$error_found" = 0 ] || exit 2
exit "$stale_found"
