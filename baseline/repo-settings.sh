#!/bin/sh
# 저장소의 GitHub 병합 설정과 브랜치 보호를 베이스라인 표준과 비교한다. --apply일 때만 바꾼다.
# 사용: repo-settings.sh [--apply] [소유자/저장소]   (생략하면 현재 폴더의 원격 저장소)
# 표준:
#   병합 방식  squash 허용(커밋 메시지는 PR 제목+본문), rebase 금지, merge commit은 develop이 있을 때만 허용
#   보호 브랜치  main(있으면 develop): PR 필수, 관리자 포함, force push·삭제 금지
#               AGENTS.md에 `<!-- ysm:direct-main -->`가 있으면 main의 PR 필수는 빼고 나머지는 같다
#               이미 걸려 있는 필수 상태 확인(required_status_checks)은 그대로 보존한다
#   쓰기 권한자  정확히 한 명일 때만 `ysm:direct-main`이 유효하다. 조회 실패 시 예외가 선언된 main은 변경하지 않는다
#   브랜치 자동 삭제  끔(develop 같은 장기 브랜치가 `main` 병합 때 지워지지 않게. 작업 브랜치 정리는 에이전트가 한다)
#   기본 브랜치  main(다르면 INFO만. 바꾸기 전에 main에 필요한 파일이 있는지 사람이 확인한다)
#   보안  Dependabot 보안 알림 켬. 활성 저장소(보관 안 됨, 1년 안에 푸시)는 보안 업데이트도 켬
#   공개 저장소만  비밀값 스캔·푸시 보호 켬, 외부 기여자의 포크 PR 워크플로는 승인 필요
# 출력(한 줄에 하나): SAME|DIFFERS|SET|INFO <항목>
#   비공개 저장소의 무료 플랜은 브랜치 보호를 걸 수 없다(INFO). 그 경우 로컬 훅만 작동한다.
set -eu

apply=0
[ "${1:-}" = "--apply" ] && { apply=1; shift; }
repo="${1:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"

info="$(gh api "repos/$repo" --jq '[.permissions.admin, .allow_squash_merge, .allow_merge_commit, .allow_rebase_merge, (.squash_merge_commit_title // "none"), (.squash_merge_commit_message // "none"), .delete_branch_on_merge, .default_branch, .visibility, (.archived == false and (now - (.pushed_at | fromdateiso8601)) < 31536000), (.security_and_analysis.secret_scanning.status // "none"), (.security_and_analysis.secret_scanning_push_protection.status // "none")] | @tsv')"
IFS='	' read -r admin sq mc rb sqt sqm del defb vis active ss sspp <<EOF
$info
EOF
[ "$admin" = "true" ] || { echo "INFO $repo: admin 권한이 없어 건너뛴다"; exit 0; }
[ "$defb" = "main" ] || echo "INFO 기본 브랜치가 main이 아니다: $defb"

has_develop=false
gh api "repos/$repo/branches/develop" >/dev/null 2>&1 && has_develop=true
direct_main=false
gh api -H "Accept: application/vnd.github.raw" "repos/$repo/contents/AGENTS.md" 2>/dev/null | grep -q '^<!-- ysm:direct-main -->' && direct_main=true
# 쓰기 권한자 수(소유자 포함). 조회 실패는 확인된 0명과 구분한다.
if logins="$(gh api --paginate "repos/$repo/collaborators?per_page=100" --jq '.[] | select(.permissions.push) | .login' 2>/dev/null)"; then
  writers="$(printf '%s
' "$logins" | grep -c .)" || writers=0
else
  writers=""
  echo "INFO 쓰기 권한자 조회 실패"
fi
if [ -n "$writers" ] && [ "$writers" -ne 1 ] && [ "$direct_main" = true ]; then
  echo "DIFFERS ysm:direct-main 선언: 쓰기 권한자가 ${writers}명이다. AGENTS.md에서 선언을 지운다"
  direct_main=false
fi

# 1) 병합 방식
want_mc="$has_develop"
diff=0
check() { # 항목 현재값 목표값
  if [ "$2" = "$3" ]; then echo "SAME $1=$2"; else echo "DIFFERS $1: $2 -> $3"; diff=1; fi
}
check allow_squash_merge "$sq" true
check allow_merge_commit "$mc" "$want_mc"
check allow_rebase_merge "$rb" false
check squash_merge_commit_title "$sqt" PR_TITLE
check squash_merge_commit_message "$sqm" PR_BODY
check delete_branch_on_merge "$del" false
if [ "$diff" = 1 ] && [ "$apply" = 1 ]; then
  gh api -X PATCH "repos/$repo" \
    -F allow_squash_merge=true -F "allow_merge_commit=$want_mc" -F allow_rebase_merge=false \
    -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=PR_BODY \
    -F delete_branch_on_merge=false >/dev/null
  echo "SET 병합 방식"
fi

# 2) 보안
if gh api "repos/$repo/vulnerability-alerts" >/dev/null 2>&1; then alerts=true; else alerts=false; fi
diff=0; check vulnerability_alerts "$alerts" true
[ "$diff" = 1 ] && [ "$apply" = 1 ] && gh api -X PUT "repos/$repo/vulnerability-alerts" >/dev/null && echo "SET vulnerability_alerts"
if [ "$active" = true ]; then
  fixes="$(gh api "repos/$repo/automated-security-fixes" --jq .enabled 2>/dev/null || echo false)"
  diff=0; check automated_security_fixes "$fixes" true
  [ "$diff" = 1 ] && [ "$apply" = 1 ] && gh api -X PUT "repos/$repo/automated-security-fixes" >/dev/null && echo "SET automated_security_fixes"
else
  echo "INFO 보관했거나 1년 넘게 푸시가 없는 저장소라 보안 업데이트는 점검하지 않는다"
fi
if [ "$vis" = public ]; then
  diff=0; check secret_scanning "$ss" enabled; check secret_scanning_push_protection "$sspp" enabled
  if [ "$diff" = 1 ] && [ "$apply" = 1 ]; then
    gh api -X PATCH "repos/$repo" --input - >/dev/null <<'EOF'
{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}
EOF
    echo "SET 비밀값 스캔"
  fi
  fork="$(gh api "repos/$repo/actions/permissions/fork-pr-contributor-approval" --jq .approval_policy 2>/dev/null || echo unknown)"
  diff=0; check fork_pr_approval "$fork" all_external_contributors
  [ "$diff" = 1 ] && [ "$apply" = 1 ] && gh api -X PUT "repos/$repo/actions/permissions/fork-pr-contributor-approval" -f approval_policy=all_external_contributors >/dev/null && echo "SET fork_pr_approval"
else
  echo "INFO 비공개 저장소라 비밀값 스캔·포크 PR 설정은 건너뛴다(공개로 바꾸면 다시 실행한다)"
fi

# 3) 브랜치 보호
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
    def checks:
      {strict, contexts}
      + (if .checks then {checks: [.checks[] | {context, app_id: (.app_id // -1)}]} else {} end);
    ('"$2"') as $need_pr
    | if (.enforce_admins.enabled | type) != "boolean" then error("invalid protection response") else . end
    | ([
      (.enforce_admins.enabled // false), (.allow_force_pushes.enabled // false),
      (.allow_deletions.enabled // false), (.required_pull_request_reviews != null)
    ] | @tsv),
    ({
      required_status_checks: (.required_status_checks | if . then checks else null end),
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
    } | with_entries(select(.value != null))) | @json)
  '
}
branches="main"
[ "$has_develop" = true ] && branches="main develop"
protection_error=0
for b in $branches; do
  need_pr=true
  if [ "$b" = main ] && [ "$direct_main" = true ]; then
    if [ -z "$writers" ]; then
      echo "INFO main 보호: 쓰기 권한자 수를 확인할 때까지 변경을 건너뛴다"
      protection_error=1
      continue
    fi
    need_pr=false
  fi
  if snapshot="$(protection_settings "$b" "$need_pr" 2>&1)"; then
    cur="$(printf '%s\n' "$snapshot" | sed -n '1p')"
    payload="$(printf '%s\n' "$snapshot" | sed -n '2p')"
  else
    case "$snapshot" in
      *"Upgrade to GitHub Pro"*)
        echo "INFO $b 보호: 무료 플랜의 비공개 저장소라 걸 수 없다(로컬 훅만 작동)"
        [ "${writers:-0}" -gt 1 ] && echo "INFO $b: 쓰기 권한자 ${writers}명의 병합과 직접 변경을 GitHub가 막지 못한다"
        continue ;;
      *"Branch not protected"*)
        cur=none
        pr=null
        [ "$need_pr" = false ] || pr='{"required_approving_review_count":0}'
        payload="{\"required_status_checks\":null,\"enforce_admins\":true,\"required_pull_request_reviews\":$pr,\"restrictions\":null,\"allow_force_pushes\":false,\"allow_deletions\":false}"
        ;;
      *) echo "INFO $b 보호: 조회 실패"; protection_error=1; continue ;;
    esac
  fi
  want="true	false	false	$need_pr"
  if [ "$cur" = "$want" ]; then
    echo "SAME $b 보호"
  else
    echo "DIFFERS $b 보호: 현재 [$(printf '%s' "$cur" | tr '\t' ' ')] 목표 [enforce_admins force_push deletions pr_required = $(printf '%s' "$want" | tr '\t' ' ')]"
    if [ "$apply" = 1 ]; then
      [ -n "$payload" ] || { echo "INFO $b 보호: 변경에 필요한 설정을 확인하지 못했다"; protection_error=1; continue; }
      gh api -X PUT "repos/$repo/branches/$b/protection" --input - >/dev/null <<EOF
$payload
EOF
      echo "SET $b 보호"
    fi
  fi
done
exit "$protection_error"
