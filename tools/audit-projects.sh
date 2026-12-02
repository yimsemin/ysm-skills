#!/bin/sh
# 사용: sh tools/audit-projects.sh [소유자/저장소 ...]
# 기본 브랜치의 관리 파일과 GitHub 설정을 읽고 로컬 Markdown 리포트를 만든다.
# 종료 코드: 0 조회 완료(차이 포함) | 2 일부 조회 실패 또는 실행 불가
set -eu
[ -z "${GITHUB_ACTIONS:-}" ] || { echo "GitHub Actions에서는 실행하지 않습니다." >&2; exit 2; }
root="$(cd "$(dirname "$0")/.." && pwd)"
umask 077

if [ "$#" -eq 0 ]; then
  repos="$(gh api --paginate 'user/repos?affiliation=owner&visibility=all&per_page=100' \
    --jq '.[] | select(.archived == false) | .full_name')" || {
    echo '소유한 저장소 목록을 읽지 못했습니다. gh auth status로 로그인을 확인합니다.' >&2
    exit 2
  }
else
  repos="$(printf '%s\n' "$@")"
fi
repos="$(printf '%s\n' "$repos" | LC_ALL=C sort -fu)"
if [ -n "$repos" ] && printf '%s\n' "$repos" | grep -qEv '^[a-zA-Z0-9-]+/[a-zA-Z0-9_.-]+$'; then
  echo '저장소를 소유자/저장소 형식으로 입력합니다.' >&2
  exit 2
fi

if ! git -C "$root" check-ignore -q .cache/ysm-project-audit/report.md; then
  echo '리포트를 쓰려면 .cache/가 Git 추적에서 제외되어야 합니다.' >&2
  exit 2
fi
mkdir -p "$root/.cache"
out="$(mktemp -d "$root/.cache/ysm-project-audit.XXXXXX")"
report="$out/report.md"
work="$out/work"
mkdir "$work"
trap 'rm -rf "$work"' EXIT
trap 'exit 2' HUP INT TERM
tab="$(printf '\t')"

if [ -n "$repos" ]; then
  # 소유자/저장소는 위에서 검증했다. 작업자는 저장소마다 별도 로그를 쓴다.
  sh "$root/tools/check-projects.sh" --audit $repos > "$work/files" 2>&1 &
  files_pid=$!
  printf '%s\n' "$repos" | xargs -P 4 -I '{}' sh -c '
    name=$3
    file="$2/settings.${name%/*}.${name#*/}"
    if ! sh "$1/baseline/repo-settings.sh" --audit "$name" > "$file" 2>&1 &&
      ! grep -q "^AUDIT$(printf "\t")error$(printf "\t")" "$file"; then
      printf "AUDIT\terror\t%s\tGitHub 설정 조회가 중단되었습니다. 설정을 다시 조회합니다.\n" "$name" >> "$file"
    fi
  ' sh "$root" "$work" '{}' || echo 'GitHub 설정 조회 작업이 중단되었습니다.' > "$work/worker-error"
  file_rc=0
  wait "$files_pid" || file_rc=$?
  if [ "$file_rc" -gt 1 ] && ! grep -q "^AUDIT${tab}error${tab}" "$work/files"; then
    printf 'AUDIT\terror\t조사 전체\t관리 파일 조회가 중단되었습니다. 조사를 다시 실행합니다.\n' >> "$work/files"
  fi
else
  : > "$work/files"
fi

{
  awk -F '\t' '$1 == "AUDIT"' "$work/files"
  for repo in $repos; do
    settings="$work/settings.${repo%/*}.${repo#*/}"
    if [ -f "$settings" ]; then
      awk -F '\t' '$1 == "AUDIT"' "$settings"
    else
      printf 'AUDIT\terror\t%s\tGitHub 저장소 설정을 다시 조회합니다.\n' "$repo"
    fi
  done
  if [ -f "$work/worker-error" ]; then
    printf 'AUDIT\terror\t조사 전체\tGitHub 설정 조회가 중단되었습니다. 조사를 다시 실행합니다.\n'
  fi
} | LC_ALL=C sort -u > "$work/findings"

repo_count="$(printf '%s\n' "$repos" | awk 'NF {n++} END {print n+0}')"
baseline_status="$(git -C "$root" rev-parse --short HEAD)"
if ! git -C "$root" diff --quiet HEAD -- baseline; then
  baseline_status="$baseline_status + 로컬 기준 변경"
fi

awk -F '\t' '
  $2 == "act" || $2 == "decide" {
    repo = $3
    sub(/ .*/, "", repo)
    count[repo, $2]++
    total[repo]++
  }
  END {
    for (repo in total) {
      printf "%d\t%s\t%d\t%d\n", total[repo], repo, count[repo, "act"], count[repo, "decide"]
    }
  }
' "$work/findings" | LC_ALL=C sort -t "$tab" -k1,1nr -k2,2f > "$work/issues"

print_findings() {
  awk -F '\t' -v category="$1" -v target="$2" '
    function escape_html(value) {
      gsub(/&/, "\\&amp;", value)
      gsub(/</, "\\&lt;", value)
      gsub(/>/, "\\&gt;", value)
      return value
    }
    $2 == category {
      repo = $3
      sub(/ .*/, "", repo)
      if (target != "" && target != repo) next
      action = $4
      if (!(action in scopes)) order[++count] = action
      scope = (target == "" ? $3 : substr($3, length(repo) + 1))
      if (target != "") {
        sub(/^ \(/, "", scope)
        sub(/\)$/, "", scope)
      }
      if (scope != "") {
        scopes[action] = (scopes[action] ? scopes[action] ", " : "") "<code>" escape_html(scope) "</code>"
      } else if (!(action in scopes)) scopes[action] = ""
    }
    END {
      for (i = 1; i <= count; i++) {
        action = order[i]
        scope = scopes[action]
        if (scope != "") scope = (target == "" ? "\n  " scope : " (" scope ")")
        printf "- %s%s\n", action, scope
      }
    }' "$work/findings"
}

print_details() {
  for repo in "$@"; do
    printf '<details>\n<summary>%s</summary>\n\n' "$repo"
    for category in act decide; do
      details="$(print_findings "$category" "$repo")"
      if [ -n "$details" ]; then
        case "$category" in act) title='조치 권장' ;; decide) title='운영 방식 결정' ;; esac
        printf '**%s**\n\n%s\n\n' "$title" "$details"
      fi
    done
    printf '**점검 근거**\n\n'
    awk -v target="$repo" '$1 ~ /^(CURRENT|STALE|NONE|ERROR|FILE)$/ && $2 == target {print "    " $0}' "$work/files"
    settings="$work/settings.${repo%/*}.${repo#*/}"
    if [ -f "$settings" ]; then
      awk -F '\t' '$1 != "AUDIT" {print "    " $0}' "$settings"
    fi
    printf '\n</details>\n\n'
  done
}

{
  printf '# ysm-skills 저장소 조사\n\n'
  printf '%s · 정본 `%s` · 저장소 %s개\n\n' "$(date -u '+%Y-%m-%d %H:%M UTC')" "$baseline_status" "$repo_count"
  printf '기본 브랜치의 공통 규칙과 관리 파일, GitHub 병합·보안·브랜치 보호·기여 검사 설정을 조회했습니다. 로컬 훅 활성화와 프로젝트별 Dependabot 설정 파일은 별도 점검 대상입니다.\n\n'
  printf '## 저장소별 이슈\n\n'
  if [ -s "$work/issues" ]; then
    printf '브랜치별로 적용하는 항목은 브랜치마다 한 건씩 집계합니다.\n\n'
    printf '| 저장소 | 조치 권장 | 운영 방식 결정 | 합계 |\n|---|---:|---:|---:|\n'
    awk -F '\t' '{
      printf "| `%s` | %d | %d | %d |\n", $2, $3, $4, $1
      total += $1; actions += $3; decisions += $4
    }
    END {printf "| **합계** | **%d** | **%d** | **%d** |\n", actions, decisions, total}' "$work/issues"
    printf '\n## 저장소별 상세\n\n'
    print_details $(cut -f2 "$work/issues")
  else
    printf '해당 항목 없음.\n\n'
  fi
  printf '## 베이스라인 적용 상태\n\n'
  awk -F '\t' '
    $2 == "baseline" {n[$4]++}
    END {
      printf "- 최소 기준 충족 %d개\n- 최소 기준 미달 %d개\n- 베이스라인 미적용 %d개\n- 확인 필요 %d개\n\n", n["met"], n["below"], n["absent"], n["review"]
    }
  ' "$work/findings"
  limits="$(print_findings limit '')"
  if [ -n "$limits" ]; then
    printf '<details>\n<summary>플랜 제한</summary>\n\n%s\n\n</details>\n\n' "$limits"
  fi
  printf '## 조회 실패\n\n'
  errors="$(print_findings error '')"
  printf '%s\n\n' "${errors:-해당 항목 없음.}"
  other="$(printf '%s\n' "$repos" | awk -F '\t' 'FILENAME != "-" {listed[$2]=1; next} NF && !listed[$1]' "$work/issues" -)"
  if [ -n "$other" ]; then
    printf '## 조치 항목이 없는 저장소의 점검 근거\n\n'
    print_details $other
  fi
} > "$work/report.md"
mv "$work/report.md" "$report"

awk -F '\t' '
  {n[$2]++}
  END {printf "조사 %d개 | 조치 권장 %d건 | 결정 %d건 | 조회 실패 %d건\n",
    repos, n["act"], n["decide"], n["error"]}
' repos="$repo_count" "$work/findings"
printf '리포트 %s\n' "$report"
if grep -q "^AUDIT${tab}error${tab}" "$work/findings"; then exit 2; fi
