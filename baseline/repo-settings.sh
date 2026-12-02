#!/bin/sh
# 저장소의 GitHub 병합 설정과 브랜치 보호를 베이스라인 표준과 비교한다. --apply일 때만 바꾼다.
# 사용: repo-settings.sh [--apply | --audit] [--only merge|security|protection|contribution]
#                      [--fork-approval first_time_contributors|all_external_contributors] [소유자/저장소]   (생략하면 현재 폴더의 원격 저장소)
# 표준:
#   병합 방식  squash 허용(커밋 메시지는 PR 제목+본문), rebase 금지, merge commit은 develop이 있을 때만 허용
#   보호 브랜치  기본 브랜치와 존재하는 main·develop: PR 필수, 관리자 포함, force push·삭제 금지
#               AGENTS.md에 `<!-- ysm:direct-main -->`가 있으면 main의 PR 필수는 빼고 나머지는 같다
#               기존 필수 상태 확인을 보존하고, PR 필수 브랜치에 기여 검사 결과를 연결한다
#   쓰기 권한자  정확히 한 명일 때만 `ysm:direct-main`이 유효하다. 조회 실패 시 예외가 선언된 main은 변경하지 않는다
#   기본 브랜치  main(다르면 INFO만. 바꾸기 전에 main에 필요한 파일이 있는지 사람이 확인한다)
#   보안  Dependabot 보안 알림 켬. 활성 저장소(보관 안 됨, 1년 안에 푸시)는 보안 업데이트도 켬
#   공개 저장소만  비밀값 스캔·푸시 보호 켬, 포크 PR 워크플로는 첫 기여자 승인 이상
# 출력(한 줄에 하나): SAME|DIFFERS|SET|INFO <항목>
#   무료 플랜의 비공개 저장소에서도 워크플로는 실행할 수 있지만 브랜치 보호와 필수 검사 연결은 지원되지 않는다.
set -eu

apply=0
audit=0
only=all
fork_approval=
while [ "$#" -gt 0 ]; do
  case "$1" in
    --apply) apply=1; shift ;;
    --audit) audit=1; shift ;;
    --only)
      case "${2:-}" in merge|security|protection|contribution) only="$2" ;;
        *) echo "--only에는 merge, security, protection, contribution 중 하나를 입력한다" >&2; exit 2 ;;
      esac
      shift 2 ;;
    --fork-approval)
      case "${2:-}" in first_time_contributors|all_external_contributors) fork_approval="$2" ;;
        *) echo "--fork-approval에는 first_time_contributors 또는 all_external_contributors를 입력한다" >&2; exit 2 ;;
      esac
      shift 2 ;;
    --*) echo "알 수 없는 옵션: $1" >&2; exit 2 ;;
    *) break ;;
  esac
done
[ "$#" -le 1 ] || exit 2
[ "$audit" = 0 ] || { [ "$apply" = 0 ] && [ "$only" = all ] || exit 2; }
repo="${1:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"

finding() {
  [ "$audit" = 0 ] || printf 'AUDIT\t%s\t%s\t%s\n' "$1" "${3:-$repo}" "$2"
}

info="$(gh api "repos/$repo" --jq '[.permissions.admin, .allow_squash_merge, .allow_merge_commit, .allow_rebase_merge, (.squash_merge_commit_title // "none"), (.squash_merge_commit_message // "none"), .default_branch, .visibility, (.archived == false and (now - ((.pushed_at // .created_at) | fromdateiso8601)) < 31536000), (.security_and_analysis.secret_scanning.status // "none"), (.security_and_analysis.secret_scanning_push_protection.status // "none")] | @tsv')" || {
  finding error 'GitHub 저장소 설정을 다시 조회합니다.'
  exit 2
}
IFS='	' read -r admin sq mc rb sqt sqm defb vis active ss sspp <<EOF
$info
EOF
[ "$admin" = "true" ] || {
  echo "INFO $repo: admin 권한이 없어 원격 정책을 확인·적용하지 못한다"
  finding error '관리자 권한이 있는 GitHub 인증으로 저장소 설정을 다시 조회합니다.'
  exit 1
}
if [ "$defb" != main ]; then
  echo "INFO 기본 브랜치가 main이 아니다: $defb"
  finding decide '기존 브랜치와 배포·자동화 의존성을 확인하고 기본 브랜치를 main으로 옮길지 결정합니다.'
fi

branch_exists() {
  if branch_response="$(gh api "repos/$repo/branches/$1" 2>&1)"; then return 0; fi
  if [ "$audit" = 1 ]; then
    case "$branch_response" in
      *'Branch not found (HTTP 404)'*|*'Not Found (HTTP 404)'*) ;;
      *)
        echo "INFO $1 브랜치 조회 실패"
        finding error '브랜치 존재 여부를 다시 조회합니다.' "$repo ($1)"
        return 2 ;;
    esac
  fi
  return 1
}

has_develop=false
if [ "$only" != security ]; then
  if branch_exists develop; then has_develop=true; elif [ "$?" = 2 ]; then has_develop=unknown; fi
fi
direct_main=false
if [ "$only" != merge ] && [ "$only" != security ]; then
  if agents="$(gh api -H "Accept: application/vnd.github.raw" "repos/$repo/contents/AGENTS.md" 2>&1)"; then
    printf '%s\n' "$agents" | grep -q '^<!-- ysm:direct-main -->' && direct_main=true
  elif [ "$audit" = 1 ]; then
    case "$agents" in
      *'Not Found (HTTP 404)'*|*'This repository is empty. (HTTP 404)'*) ;;
      *)
        echo "INFO main 직행 선언 조회 실패"
        finding error 'AGENTS.md의 main 직행 선언을 다시 조회합니다.'
        direct_main=unknown ;;
    esac
  fi
  # 쓰기 권한자 수(소유자 포함). 조회 실패는 확인된 0명과 구분한다.
  if logins="$(gh api --paginate "repos/$repo/collaborators?per_page=100" --jq '.[] | select(.permissions.push) | [.login, .type] | @tsv' 2>/dev/null)"; then
    writers="$(printf '%s\n' "$logins" | awk 'NF { count++ } END { print count+0 }')"
    human_writers="$(printf '%s\n' "$logins" | awk '$2 == "User" { count++ } END { print count+0 }')"
  else
    writers=""
    human_writers=""
    echo "INFO 쓰기 권한자 조회 실패"
    finding error '쓰기 권한자 수를 다시 확인합니다.'
  fi
  if [ -n "$writers" ] && [ "$writers" -ne 1 ] && [ "$direct_main" = true ]; then
    echo "DIFFERS ysm:direct-main 선언: 쓰기 권한자가 ${writers}명이다. AGENTS.md에서 선언을 지운다"
    finding decide '쓰기 권한자를 확인하고 main 직행 예외를 정리합니다.'
    direct_main=false
  fi
fi

# 1) 병합 방식
check() { # 항목 현재값 목표값
  if [ "$2" = "$3" ]; then echo "SAME $1=$2"; else echo "DIFFERS $1: $2 -> $3"; diff=1; fi
}
if [ "$only" = all ] || [ "$only" = merge ]; then
  want_mc="$has_develop"
  diff=0
  check allow_squash_merge "$sq" true
  [ "$want_mc" = unknown ] || check allow_merge_commit "$mc" "$want_mc"
  check allow_rebase_merge "$rb" false
  check squash_merge_commit_title "$sqt" PR_TITLE
  check squash_merge_commit_message "$sqm" PR_BODY
  [ "$diff" = 0 ] || finding act 'GitHub 병합 방식과 squash 메시지 설정을 표준에 맞춥니다.'
  if [ "$diff" = 1 ] && [ "$apply" = 1 ]; then
    gh api -X PATCH "repos/$repo" \
      -F allow_squash_merge=true -F "allow_merge_commit=$want_mc" -F allow_rebase_merge=false \
      -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=PR_BODY >/dev/null
    echo "SET 병합 방식"
  fi
fi

# 2) 보안
if [ "$only" = all ] || [ "$only" = security ]; then
  if alerts_response="$(gh api "repos/$repo/vulnerability-alerts" 2>&1)"; then
    alerts=true
  else
    case "$alerts_response" in
      *'Vulnerability alerts are disabled.'*) alerts=false ;;
      *) alerts=unknown ;;
    esac
  fi
  diff=0
  if [ "$alerts" = unknown ]; then
    echo "INFO Dependabot 보안 알림 조회 실패"
    finding error 'Dependabot 보안 알림 상태를 다시 조회합니다.'
  else
    check vulnerability_alerts "$alerts" true
    [ "$diff" = 0 ] || finding act 'Dependabot 보안 알림을 켭니다.'
  fi
  [ "$diff" = 1 ] && [ "$apply" = 1 ] && gh api -X PUT "repos/$repo/vulnerability-alerts" >/dev/null && echo "SET vulnerability_alerts"
  if [ "$active" = true ]; then
    fixes="$(gh api "repos/$repo/automated-security-fixes" --jq .enabled 2>/dev/null)" || fixes=unknown
    diff=0
    case "$fixes" in
      true|false)
        check automated_security_fixes "$fixes" true
        [ "$diff" = 0 ] || finding act 'Dependabot 자동 보안 업데이트를 켭니다.' ;;
      *)
        echo "INFO Dependabot 자동 보안 업데이트 조회 실패"
        finding error 'Dependabot 자동 보안 업데이트 상태를 다시 조회합니다.' ;;
    esac
    [ "$diff" = 1 ] && [ "$apply" = 1 ] && gh api -X PUT "repos/$repo/automated-security-fixes" >/dev/null && echo "SET automated_security_fixes"
  else
    echo "INFO 보관했거나 1년 넘게 푸시가 없는 저장소라 보안 업데이트는 점검하지 않는다"
  fi
  if [ "$vis" = public ]; then
    diff=0; check secret_scanning "$ss" enabled; check secret_scanning_push_protection "$sspp" enabled
    [ "$diff" = 0 ] || finding act '공개 저장소의 비밀값 스캔과 푸시 보호 설정을 확인하고 표준에 맞춥니다.'
    if [ "$diff" = 1 ] && [ "$apply" = 1 ]; then
      gh api -X PATCH "repos/$repo" --input - >/dev/null <<'EOF'
{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}
EOF
      echo "SET 비밀값 스캔"
    fi
    fork="$(gh api "repos/$repo/actions/permissions/fork-pr-contributor-approval" --jq .approval_policy)" || {
      [ "$audit" = 1 ] || exit 1
      fork=unknown
    }
    fork_target="$fork_approval"
    if [ -z "$fork_target" ]; then
      case "$fork" in
        first_time_contributors_new_to_github) fork_target=first_time_contributors ;;
        first_time_contributors|all_external_contributors) fork_target="$fork" ;;
        *)
          echo "INFO fork_pr_approval: 현재 승인 정책을 확인하지 못했다"
          finding error '포크 PR 워크플로 실행 승인 정책을 다시 조회합니다.' ;;
      esac
    fi
    diff=0
    if [ -n "$fork_target" ]; then check fork_pr_approval "$fork" "$fork_target"; fi
    [ "$diff" = 0 ] || finding act '포크 PR 워크플로에 모든 첫 기여자 이상으로 실행 승인을 요구합니다.'
    if [ "$diff" = 1 ] && [ "$apply" = 1 ]; then
      gh api -X PUT "repos/$repo/actions/permissions/fork-pr-contributor-approval" -f "approval_policy=$fork_target" >/dev/null
      echo "SET fork_pr_approval"
    fi
  else
    echo "INFO 비공개 저장소라 비밀값 스캔·포크 PR 설정은 건너뛴다(공개로 바꾸면 다시 실행한다)"
  fi
fi
[ "$only" != merge ] && [ "$only" != security ] || exit 0

# 3) 브랜치 보호
protection_difference() {
  [ "$3" != "$4" ] || return 0
  case "$4" in
    true) change='꺼짐 → 켜짐' ;;
    false) change='켜짐 → 꺼짐' ;;
  esac
  printf 'DIFFERS %s 보호 — %s: %s\n' "$1" "$2" "$change"
}

# 먼저 워크플로가 실제 PR에서 성공해야 GitHub Actions를 검사 결과의 출처로 지정할 수 있다.
policy_app=0
policy_app_node=
policy_run=
workflow_note='기본 브랜치에 최신 ysm-contribution.yml을 반영하고 활성화한다'
workflow_action='기본 브랜치에 최신 ysm-contribution.yml을 반영하거나 활성화한 뒤 PR에서 실행합니다.'
workflow_unverified=false
workflow_path='.github/workflows/ysm-contribution.yml'
here="$(cd "$(dirname "$0")" && pwd)"
workflow_hash="$(git hash-object "$here/managed/$workflow_path")"
workflow_value() {
  if value="$(gh api "repos/$repo/$1" --jq "$2" 2>&1)"; then
    printf '%s' "$value"
  elif [ "$audit" = 1 ]; then
    case "$value" in *'Not Found (HTTP 404)'*) ;; *) printf '%s' unknown ;; esac
  fi
}
workflow_remote=
workflow_state=
if [ "$only" != protection ]; then
  workflow_remote="$(workflow_value "contents/$workflow_path" .sha)"
  if [ "$workflow_remote" = "$workflow_hash" ]; then
    workflow_state="$(workflow_value "actions/workflows/ysm-contribution.yml" .state)"
  fi
  if [ "$workflow_remote" = unknown ] || [ "$workflow_state" = unknown ]; then
    workflow_unverified=true
  fi
fi
if [ "$only" != protection ] &&
  [ "$workflow_remote" = "$workflow_hash" ] && [ "$workflow_state" = active ]; then
  workflow_note='최근 7일 이내에 현재 정의로 성공한 검사를 확인하지 못했다. 최신 워크플로가 포함된 PR에서 새로 실행한 뒤 다시 점검한다'
  workflow_action='최신 기여 검사로 PR에서 성공 기록을 만든 뒤 필수 검사 연결을 다시 점검합니다.'
  runs="$(gh api "repos/$repo/actions/workflows/ysm-contribution.yml/runs?event=pull_request&status=success&per_page=100" --jq '
    .workflow_runs[] | select((.updated_at | fromdateiso8601) >= now - 604800)
    | [.id, .run_attempt, .html_url] | @tsv' 2>/dev/null)" || { runs=; workflow_unverified=true; }
  while IFS='	' read -r run attempt run_url; do
    case "$run:$attempt" in :*|*:|*[!0-9:]*) continue ;; esac
    # PR 실행의 head_sha 대신 해당 실행 시도가 기록한 워크플로 커밋을 확인한다.
    job="$(gh api "repos/$repo/actions/runs/$run/attempts/$attempt/jobs" --jq '
      .jobs[] | select(.name == "ysm-contribution-policy" and .conclusion == "success"
        and ((.completed_at | fromdateiso8601) >= now - 604800))
      | .check_run_url as $check
      | .steps[] | select(.conclusion == "success" and (.name | test("^Check contribution metadata \\([0-9a-f]{40}\\)$")))
      | [(.name[-41:-1]), ($check | split("/") | last)] | @tsv' 2>/dev/null)" || { workflow_unverified=true; continue; }
    IFS='	' read -r workflow_sha check_run <<EOF
$job
EOF
    [ -n "$workflow_sha" ] || continue
    case "$check_run" in ''|*[!0-9]*) continue ;; esac
    run_hash="$(workflow_value "contents/$workflow_path?ref=$workflow_sha" .sha)"
    [ "$run_hash" != unknown ] || workflow_unverified=true
    [ "$run_hash" = "$workflow_hash" ] || continue
    app_info="$(gh api "repos/$repo/check-runs/$check_run" --jq '
      select(.name == "ysm-contribution-policy" and .conclusion == "success" and .app.slug == "github-actions")
      | [.app.id, .app.node_id] | @tsv' 2>/dev/null)" || { workflow_unverified=true; continue; }
    IFS='	' read -r app app_node <<EOF
$app_info
EOF
    case "$app" in ''|0|*[!0-9]*) continue ;; esac
    policy_app="$app"
    policy_app_node="$app_node"
    policy_run="$run_url"
    break
  done <<EOF
$runs
EOF
fi
[ -z "$policy_run" ] || echo "INFO 기여 검사 등록 근거: $policy_run"

# 현재 상태와 PUT에 보존할 설정을 동일한 응답에서 얻는다.
protection_settings() {
  gh api "repos/$repo/branches/$1/protection" --jq '
    def actors:
      {users: [.users[]?.login], teams: [.teams[]?.slug], apps: [.apps[]?.slug]};
    def reviews:
      {required_approving_review_count, dismiss_stale_reviews, require_code_owner_reviews,
       require_last_push_approval,
       dismissal_restrictions: (.dismissal_restrictions | if . then actors else null end),
       bypass_pull_request_allowances: (.bypass_pull_request_allowances | if . then actors else null end)}
      | with_entries(select(.value != null));
    def existing_checks:
      {strict, contexts}
      + (if .checks then {checks: [.checks[] | {context, app_id: (.app_id // -1)}]} else {} end);
    def policy_checks($app):
      (.checks // []) as $existing
      | {strict: (.strict // false), checks:
          (([$existing[] | {context, app_id: (.app_id // -1)}]
             + [(.contexts // [])[] | . as $context | select(all($existing[]; .context != $context)) | {context: $context, app_id: -1}])
            | map(select(.context != "ysm-contribution-policy"))
            + [{context: "ysm-contribution-policy", app_id: $app}])};
    ('"$2"') as $need_pr
    | ('"$3"') as $policy_app
    | if (.enforce_admins.enabled | type) != "boolean" then error("invalid protection response") else . end
    | ([
      (.enforce_admins.enabled // false), (.allow_force_pushes.enabled // false),
      (.allow_deletions.enabled // false), (.required_pull_request_reviews != null),
      ($policy_app == 0 or any(.required_status_checks.checks[]?; .context == "ysm-contribution-policy" and .app_id == $policy_app)),
      (.required_pull_request_reviews.required_approving_review_count // 0),
      (.required_pull_request_reviews | (.require_code_owner_reviews == true or .require_last_push_approval == true)),
      (any(.required_status_checks.checks[]?; .context == "ysm-contribution-policy" and .app_id > 0)),
      (.required_status_checks != null)
    ] | @tsv),
    ({
      required_status_checks: (.required_status_checks | if $policy_app != 0 then policy_checks($policy_app) elif . then existing_checks else null end),
      required_pull_request_reviews:
        (if $need_pr then (.required_pull_request_reviews | if . then reviews else {required_approving_review_count: 0} end)
         else null end),
      restrictions: (.restrictions | if . then actors else null end),
      enforce_admins: true, allow_force_pushes: false, allow_deletions: false
    } + ({
      required_linear_history: .required_linear_history.enabled,
      required_conversation_resolution: .required_conversation_resolution.enabled,
      block_creations: .block_creations.enabled, lock_branch: .lock_branch.enabled,
      allow_fork_syncing: .allow_fork_syncing.enabled
    } | with_entries(select(.value != null))) | @json),
    (if $policy_app == 0 then empty else (.required_status_checks | policy_checks($policy_app) | @json) end)
  '
}

# 필수 상태 검사가 비활성화된 규칙에는 REST PATCH 대신 검사 설정만 활성화한다.
enable_policy_check() {
  [ -n "$policy_app_node" ] || {
    echo "INFO $1 기여 검사: GitHub Actions 앱 ID를 확인하지 못했다" >&2
    return 1
  }
  rule="$(gh api graphql -f owner="${repo%%/*}" -f name="${repo#*/}" -f ref="refs/heads/$1" -f query='
    query($owner: String!, $name: String!, $ref: String!) {
      repository(owner: $owner, name: $name) {
        ref(qualifiedName: $ref) {
          branchProtectionRule { id pattern requiresStatusChecks }
        }
      }
    }' --jq '
    .data.repository.ref.branchProtectionRule
    | select(.requiresStatusChecks == false) | [.pattern, .id] | @tsv')" || return 1
  IFS='	' read -r pattern rule_id <<EOF
$rule
EOF
  [ "$pattern" = "$1" ] && [ -n "$rule_id" ] || {
    echo "INFO $1 기여 검사: 필수 상태 검사가 꺼진 브랜치 전용 보호 규칙을 확인하지 못했다" >&2
    return 1
  }
  gh api graphql -f rule="$rule_id" -f app="$policy_app_node" -f query='
    mutation($rule: ID!, $app: ID!) {
      updateBranchProtectionRule(input: {
        branchProtectionRuleId: $rule
        requiresStatusChecks: true
        requiresStrictStatusChecks: false
        requiredStatusChecks: [{context: "ysm-contribution-policy", appId: $app}]
      }) { branchProtectionRule { id } }
    }' >/dev/null
}

audit_branch() {
  [ "$audit" = 1 ] || return 0
  target="$repo ($b)"
  if ! rules="$(gh api --paginate "repos/$repo/rules/branches/$branch_ref?per_page=100" --jq '.[] | .type')"; then
    finding error '브랜치에 적용되는 Rulesets를 다시 조회합니다.' "$target"
    return 0
  fi
  if [ -n "$rules" ]; then
    echo "INFO $b 적용 중인 Rulesets 규칙: $(printf '%s\n' "$rules" | paste -s -d ',' -)"
    finding decide '활성 Rulesets와 기존 브랜치 보호를 함께 검토해 실제로 강제되는 규칙을 확인합니다.' "$target"
    return 0
  fi
  if [ "$need_pr" = true ] && [ "$approval_conflict" = true ]; then
    finding decide '실제로 승인할 수 있는 담당자를 두거나, 현재 운영 인원에 맞게 PR 승인 조건을 조정합니다.' "$target"
  fi
  protection_fields="$(printf '%s\n' "$cur" | cut -f1-4)"
  if [ "$protection_fields" != "true	false	false	$need_pr" ]; then
    if [ "$approval_conflict" = true ] || [ "$cur" = none ] ||
      [ "$(printf '%s\n' "$cur" | cut -f4)" != "$need_pr" ]; then
      finding decide '직접 푸시·PR 운영 방식과 승인 조건을 먼저 확인한 뒤 브랜치 보호를 맞춥니다.' "$target"
    else
      finding act '관리자 포함, 강제 푸시 금지, 삭제 금지 기준에 맞게 브랜치 보호를 조정합니다.' "$target"
    fi
  fi
  if [ "$need_pr" = true ]; then
    if [ "$check_app" != 0 ]; then
      if [ "$cur" = none ] || [ "$(printf '%s\n' "$cur" | cut -f4)" != true ]; then
        finding decide 'PR을 필수로 하는 브랜치 보호를 먼저 확인한 뒤 기여 검사를 필수 검사로 연결합니다.' "$target"
      elif [ "$(printf '%s\n' "$cur" | cut -f5)" != true ]; then
        finding act '성공한 기록이 있는 ysm-contribution-policy를 필수 검사로 연결하고 기존 필수 검사를 유지합니다.' "$target"
      fi
    elif [ "$(printf '%s\n' "$cur" | cut -f8)" != true ]; then
      if [ "$workflow_unverified" = true ]; then
        finding error '기여 검사 워크플로 상태와 최근 성공 실행을 다시 조회합니다.' "$target"
      elif [ "$cur" = none ] || [ "$(printf '%s\n' "$cur" | cut -f4)" != true ]; then
        finding decide 'PR을 필수로 운영하기로 결정하면 기여 검사 워크플로를 점검하고 필수 검사로 연결합니다.' "$target"
      else
        finding act "$workflow_action" "$target"
      fi
    fi
  fi
}

branches="$defb"
[ "$defb" = main ] || ! branch_exists main || branches="$branches main"
[ "$has_develop" != true ] || [ "$defb" = develop ] || branches="$branches develop"
protection_error=0
for b in $branches; do
  need_pr=true
  approval_conflict=false
  check_app="$policy_app"
  [ "$b" != main ] || [ "$direct_main" != unknown ] || continue
  if [ "$b" = main ] && [ "$direct_main" = true ]; then
    if [ -z "$writers" ]; then
      echo "INFO main 보호: 쓰기 권한자 수를 확인할 때까지 변경을 건너뛴다"
      protection_error=1
      continue
    fi
    need_pr=false
    check_app=0
    echo "INFO main 직행은 PR 기여 검사의 적용 범위에서 제외된다"
  fi
  if [ "$only" = contribution ] && [ "$need_pr" = false ]; then continue; fi
  branch_ref="$b"
  case "$branch_ref" in
    *[!a-zA-Z0-9._-]*) branch_ref="$(printf '%s' "$b" | LC_ALL=C od -An -v -tu1 | awk '{for (i = 1; i <= NF; i++) printf "%%%02X", $i}')" ;;
  esac
  if snapshot="$(protection_settings "$branch_ref" "$need_pr" "$check_app" 2>&1)"; then
    cur="$(printf '%s\n' "$snapshot" | sed -n '1p')"
    payload="$(printf '%s\n' "$snapshot" | sed -n '2p')"
    if [ "$need_pr" = true ] && [ "$only" != protection ] && [ "$check_app" = 0 ]; then
      if [ "$(printf '%s\n' "$cur" | cut -f8)" = true ]; then
        echo "INFO $b 기존 기여 검사 유지: 새로 연결하려면 $workflow_note"
      else
        echo "INFO $b 기여 검사 미등록: $workflow_note"
        protection_error=1
      fi
      [ "$only" != contribution ] || continue
    fi
    if [ "$only" = contribution ]; then
      if [ "$(printf '%s\n' "$cur" | cut -f4)" != true ]; then
        echo "INFO $b 기여 검사: PR 필수 브랜치 보호를 먼저 적용한다"
        protection_error=1
      elif [ "$(printf '%s\n' "$cur" | cut -f5)" = true ]; then
        echo "SAME $b 기여 검사"
      else
        echo "DIFFERS $b 기여 검사"
        if [ "$apply" = 1 ]; then
          if [ "$(printf '%s\n' "$cur" | cut -f9)" = true ]; then
            checks="$(printf '%s\n' "$snapshot" | sed -n '3p')"
            gh api -X PATCH "repos/$repo/branches/$branch_ref/protection/required_status_checks" --input - >/dev/null <<EOF
$checks
EOF
          elif ! enable_policy_check "$b"; then
            protection_error=1
            continue
          fi
          echo "SET $b 기여 검사"
        fi
      fi
      continue
    fi
    if [ "$need_pr" = true ] && [ -n "$human_writers" ]; then
      approvals="$(printf '%s\n' "$cur" | cut -f6)"
      independent="$(printf '%s\n' "$cur" | cut -f7)"
      if { [ "$approvals" -gt 0 ] && [ "$approvals" -ge "$human_writers" ]; } ||
        { [ "$human_writers" -eq 1 ] && [ "$independent" = true ]; }; then
        echo "DIFFERS $b PR 승인: 쓰기 권한자가 작성한 PR은 독립 승인을 충족할 수 없다. 승인 설정을 검토한다"
        approval_conflict=true
        protection_error=1
      fi
    fi
  else
    case "$snapshot" in
      *"Upgrade to GitHub Pro"*)
        echo "INFO $b 보호: 무료 플랜의 비공개 저장소는 브랜치 보호와 필수 검사 연결을 지원하지 않는다. 설치된 워크플로는 실행할 수 있다"
        finding limit '현재 플랜에서는 비공개 저장소 브랜치 보호와 필수 검사 연결을 지원하지 않습니다.'
        if [ "${writers:-0}" -gt 1 ]; then
          echo "INFO $b: 쓰기 권한자 ${writers}명의 병합과 직접 변경을 GitHub가 막지 못한다"
          finding decide '쓰기 권한자가 여러 명입니다. 브랜치 보호를 강제할 운영 방식이 필요한지 결정합니다.' "$repo ($b)"
        fi
        protection_error=1
        continue ;;
      *"Branch not protected"*)
        if [ "$only" = contribution ]; then
          echo "INFO $b 기여 검사: 브랜치 보호를 먼저 적용한다"
          protection_error=1
          continue
        fi
        if [ "$need_pr" = true ] && [ "$only" != protection ] && [ "$check_app" = 0 ]; then
          echo "INFO $b 기여 검사 미등록: $workflow_note"
          protection_error=1
        fi
        cur=none
        pr=null
        required=null
        [ "$need_pr" = false ] || pr='{"required_approving_review_count":0}'
        [ "$check_app" = 0 ] || required="{\"strict\":false,\"checks\":[{\"context\":\"ysm-contribution-policy\",\"app_id\":$check_app}]}"
        payload="{\"required_status_checks\":$required,\"enforce_admins\":true,\"required_pull_request_reviews\":$pr,\"restrictions\":null,\"allow_force_pushes\":false,\"allow_deletions\":false}"
        ;;
      *)
        echo "INFO $b 보호: 조회 실패"
        finding error '브랜치 보호 설정을 다시 조회합니다.' "$repo ($b)"
        protection_error=1
        continue ;;
    esac
  fi
  audit_branch
  cur="$(printf '%s\n' "$cur" | cut -f1-5)"
  want="true	false	false	$need_pr	true"
  if [ "$cur" = "$want" ]; then
    echo "SAME $b 보호"
  else
    if [ "$cur" = none ]; then
      echo "DIFFERS $b 보호 — 브랜치 보호 추가"
    else
      IFS='	' read -r current_admin current_force current_delete current_pr current_check <<EOF
$cur
EOF
      protection_difference "$b" "관리자에게도 규칙 적용" "$current_admin" true
      protection_difference "$b" "강제 푸시 허용" "$current_force" false
      protection_difference "$b" "브랜치 삭제 허용" "$current_delete" false
      protection_difference "$b" "PR 필수" "$current_pr" "$need_pr"
      protection_difference "$b" "기여 검사 연결" "$current_check" true
    fi
    if [ "$apply" = 1 ]; then
      [ -n "$payload" ] || { echo "INFO $b 보호: 변경에 필요한 설정을 확인하지 못했다"; protection_error=1; continue; }
      gh api -X PUT "repos/$repo/branches/$branch_ref/protection" --input - >/dev/null <<EOF
$payload
EOF
      echo "SET $b 보호"
    fi
  fi
done
[ "$audit" = 0 ] || exit 0
exit "$protection_error"
