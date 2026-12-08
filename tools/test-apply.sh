#!/bin/sh
# 적용·점검 회귀 테스트. GitHub는 모의 gh를 쓴다(jq 필요).
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
command -v jq >/dev/null || {
  echo "FAIL jq가 필요하다" >&2
  exit 1
}
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
fail=0

expect() {
  status="$1"; label="$2"; shift 2
  actual=0
  "$@" > "$tmp/next-out" 2>&1 || actual=$?
  mv "$tmp/next-out" "$tmp/out"
  if [ "$actual" = "$status" ]; then
    echo "ok   $label"
  else
    echo "FAIL $label (종료 코드 $actual, 기대값 $status)"
    cat "$tmp/out"
    fail=1
  fi
}

baseline() { sh "$root/baseline/apply.sh" "$@"; }
global() { sh "$root/global/apply-global.sh" "$@" --home "$fixture_home"; }
protect() { env PATH="$tmp/bin:$PATH" sh "$root/baseline/repo-settings.sh" --apply "$@" example/fixture; }

project="$tmp/project"
mkdir "$project"
baseline --with-contribution "$project" >/dev/null
git -C "$project" add .
git -C "$project" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm "chore: initialize fixture"
git clone -q "$project" "$tmp/clone"
expect 1 "새 클론의 비활성 훅 감지" baseline --check "$tmp/clone"
expect 0 "정상 설치 상태는 CURRENT" baseline --check "$project"
chmod -x "$project/.githooks/pre-commit"
if [ -x "$project/.githooks/pre-commit" ]; then
  # Windows에서는 chmod가 Unix 실행 권한을 끄지 못하므로 인덱스의 모드를 확인한다.
  git -C "$project" update-index --chmod=-x -- .githooks/pre-commit
  expect 1 "일괄 점검도 훅 실행 권한 누락 감지" baseline --refresh --dry-run "$project"
  expect 1 "인덱스에서 실행 권한이 사라진 훅 감지" baseline --check "$project"
  git -C "$project" update-index --chmod=+x -- .githooks/pre-commit
else
  expect 1 "일괄 점검도 훅 실행 권한 누락 감지" baseline --refresh --dry-run "$project"
  expect 1 "작업 트리에서 실행 권한이 사라진 훅 감지" baseline --check "$project"
fi
chmod +x "$project/.githooks/pre-commit"
sed 's/^## 공통 작업 규칙$/## 수동으로 수정한 규칙/' "$project/AGENTS.md" > "$tmp/edited"
cp "$tmp/edited" "$project/AGENTS.md"
expect 1 "rev가 같아도 수정된 규칙 구역 감지" baseline --check "$project"
printf '\n%s' '프로젝트 고유 지침' >> "$project/AGENTS.md"
expect 0 "정상 마커 구역 갱신" baseline "$project"
printf '%s' '프로젝트 고유 지침' > "$tmp/outside"
tail -n 1 "$project/AGENTS.md" > "$tmp/footer"
expect 0 "정상 갱신 후 줄바꿈까지 마커 밖 내용 보존" cmp "$tmp/outside" "$tmp/footer"
expect 0 "갱신 후 프로젝트 지침이 있어도 CURRENT" baseline --check "$project"

# Simulate Git refusing an unnecessary .git/config write.
touch "$project/.git/config.lock"
expect 0 "같은 hooksPath는 다시 쓰지 않음" baseline "$project"
rm "$project/.git/config.lock"

mkdir "$tmp/local only"
expect 0 "기여 워크플로 없이 로컬 베이스라인 적용" baseline "$tmp/local only"
expect 1 "기본 적용에서 기여 워크플로를 만들지 않음" test -e "$tmp/local only/.github/workflows/ysm-contribution.yml"
expect 0 "로컬 범위는 기여 워크플로 없이 CURRENT" baseline --check "$tmp/local only"
expect 1 "협업 범위 점검은 빠진 기여 워크플로를 감지" baseline --check --with-contribution "$tmp/local only"
git -C "$project" rm -q .github/workflows/ysm-contribution.yml
expect 1 "삭제 대기 중인 기존 기여 워크플로 감지" baseline --check "$project"
expect 1 "일괄 갱신에서 기존 기여 워크플로 삭제 보존" baseline --refresh "$project"
expect 1 "삭제 대기 중인 워크플로를 다시 만들지 않음" test -e "$project/.github/workflows/ysm-contribution.yml"
git -C "$project" restore --source=HEAD --staged --worktree .github/workflows/ysm-contribution.yml

printf '%s\n' '#!/bin/sh' '# Project-specific check' > "$project/.githooks/pre-commit"
printf '%s\n' '# Project PR template' > "$project/.github/pull_request_template.md"
printf '%s\n' '# Project workflow' > "$project/.github/workflows/ysm-contribution.yml"
git -C "$project" add .githooks .github
git -C "$project" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm "chore: add project policies"
expect 0 "전용 파일이 있는 저장소에 일반 적용" baseline "$project"
expect 0 "커밋된 전용 훅 보존" grep -Fx '# Project-specific check' "$project/.githooks/pre-commit"
expect 0 "커밋된 전용 PR 양식 보존" grep -Fx '# Project PR template' "$project/.github/pull_request_template.md"
expect 0 "커밋된 전용 워크플로 보존" grep -Fx '# Project workflow' "$project/.github/workflows/ysm-contribution.yml"
expect 1 "보존한 전용 파일은 CURRENT가 아님" baseline --check "$project"
expect 0 "검토한 전용 훅의 명시적 전환" baseline --replace-hooks "$project"
expect 0 "전환한 훅이 표준과 동일함" cmp "$root/baseline/managed/.githooks/pre-commit" "$project/.githooks/pre-commit"
expect 1 "일괄 갱신에서 전용 파일이 있는 저장소는 검토로 분류" baseline --refresh "$project"
expect 0 "일괄 갱신에서도 전용 PR 양식 보존" grep -Fx '# Project PR template' "$project/.github/pull_request_template.md"
expect 0 "일괄 갱신은 Git 설정이 다른 클론의 관리 파일만 확인" baseline --refresh --dry-run "$tmp/clone"

git init -q "$tmp/fork"
git -C "$tmp/fork" remote add upstream https://example.invalid/original.git
expect 1 "upstream 원격이 있는 첫 적용은 중단" baseline "$tmp/fork"
expect 0 "포크 중단 사유 표시" grep -q '^FORK ' "$tmp/out"
expect 1 "포크에 파일을 만들지 않음" test -e "$tmp/fork/AGENTS.md"
git -C "$tmp/fork" remote remove upstream
printf '%s
' '<!-- ysm-fork:start -->' '<!-- ysm-fork:end -->' > "$tmp/fork/AGENTS.md"
cp "$tmp/fork/AGENTS.md" "$tmp/fork-agents"
expect 1 "포크 구역이 있으면 원격 없이도 중단" baseline "$tmp/fork"
expect 0 "포크의 AGENTS.md 보존" cmp "$tmp/fork-agents" "$tmp/fork/AGENTS.md"
git -C "$tmp/clone" remote add upstream https://example.invalid/original.git
expect 0 "이미 적용한 저장소는 upstream 원격이 있어도 점검" baseline --refresh --dry-run "$tmp/clone"
git -C "$tmp/clone" remote remove upstream

mkdir -p "$tmp/source/tools" "$tmp/failing-git"
cp -R "$root/baseline" "$tmp/source/baseline"
cp "$root/tools/marker-block.sh" "$root/tools/refresh-projects.sh" "$tmp/source/tools/"
git -C "$tmp/source" init -q
git -C "$tmp/source" add .
git -C "$tmp/source" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm "chore: initialize source"
refresh() { sh "$tmp/source/tools/refresh-projects.sh" "$@"; }
source_commit="$(git -C "$tmp/source" rev-parse HEAD)"
expect 0 "깨끗한 정본 커밋으로 일괄 점검" refresh --source-commit "$source_commit" "$tmp/clone"
expect 0 "미리 보고한 커밋과 체크 결과 확인" grep -Fx 'CURRENT 1개' "$tmp/out"
expect 2 "미리 본 정본을 지정하지 않으면 적용 중단" refresh --apply "$tmp/clone"
expect 2 "미리 본 정본이 다르면 적용 중단" refresh --apply --source-commit unexpected "$tmp/clone"
printf '# local edit\n' >> "$tmp/source/baseline/agents-block.md"
expect 2 "정본의 로컬 변경이 있으면 적용 중단" refresh --apply --source-commit "$source_commit" "$tmp/clone"
expect 0 "정본 오류를 대상 충돌과 구분" grep -F '정본 폴더에 로컬 변경이 있다' "$tmp/out"
printf 'AGENTS.md rev=%s\n' "$(cksum < "$root/baseline/agents-block.md" | cut -d' ' -f1)" >> "$tmp/source/baseline/managed-history.txt"
git -C "$tmp/source" add baseline
git -C "$tmp/source" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm "docs: update fixture rules"
source_commit="$(git -C "$tmp/source" rev-parse HEAD)"
cp "$tmp/clone/AGENTS.md" "$tmp/before-refresh"
expect 0 "새 정본의 변경 내용을 미리 봄" refresh "$tmp/clone"
expect 0 "미리보기에 변경 파일 표시" grep -F 'AGENTS.md 관리 구역' "$tmp/out"
expect 0 "미리보기에서 대상은 수정하지 않음" cmp "$tmp/clone/AGENTS.md" "$tmp/before-refresh"
expect 0 "미리 본 정본의 변경 내용 적용" refresh --apply --source-commit "$source_commit" "$tmp/clone"
expect 0 "적용한 정본의 구역 내용 확인" grep -Fx '# local edit' "$tmp/clone/AGENTS.md"
expect 0 "정본을 적용한 대상은 CURRENT" refresh "$tmp/clone"
expect 0 "정본 적용 뒤 변경이 남지 않음" grep -Fx 'CURRENT 1개' "$tmp/out"
cp "$tmp/before-refresh" "$tmp/clone/AGENTS.md"

mkdir "$tmp/not installed"
cp "$project/.github/pull_request_template.md" "$tmp/before-conflict"
printf '\n%s' '배치 갱신에서도 보존할 프로젝트 지침' >> "$tmp/clone/AGENTS.md"
expect 1 "한 번에 안전한 저장소를 갱신·검증하고 충돌과 미적용은 보류" refresh --update -- "$tmp/clone" "$project" "$tmp/not installed"
cp "$tmp/out" "$tmp/batch-summary"
expect 0 "검증한 갱신 건수만 표시" grep -Fx 'UPDATED 1개 (검증 완료)' "$tmp/batch-summary"
expect 1 "정상 갱신의 저장소별 파일 목록 생략" grep -F "UPDATED $tmp/clone (" "$tmp/batch-summary"
expect 0 "프로젝트 충돌 출력" grep -F "REVIEW $project (" "$tmp/batch-summary"
expect 0 "미적용 저장소를 충돌과 구분" grep -F "NONE $tmp/not installed (" "$tmp/batch-summary"
expect 0 "충돌 저장소의 기존 파일 보존" cmp "$tmp/before-conflict" "$project/.github/pull_request_template.md"
expect 0 "관리 구역 밖 프로젝트 지침 보존" grep -Fx '배치 갱신에서도 보존할 프로젝트 지침' "$tmp/clone/AGENTS.md"
expect 0 "관리 파일을 스테이징하지 않음" git -C "$tmp/clone" diff --cached --quiet
expect 0 "같은 저장소에 짧은 갱신 경로 재실행" refresh --update "$tmp/clone"
expect 0 "재실행 시 갱신 없음" grep -Fx 'UPDATED 0개 (검증 완료)' "$tmp/out"
cp "$tmp/before-refresh" "$tmp/clone/AGENTS.md"

export FIXTURE_REAL_GIT="$(command -v git)"
cat > "$tmp/failing-git/git" <<'SH'
#!/bin/sh
if [ "${3:-}" = diff ] && [ "${4:-}" = --cached ]; then exit 128; fi
exec "$FIXTURE_REAL_GIT" "$@"
SH
chmod +x "$tmp/failing-git/git"
printf '# local edit\n' > "$tmp/clone/.github/pull_request_template.md"
expect 2 "Git 인덱스 조회 실패 시 일괄 갱신 보류" env PATH="$tmp/failing-git:$PATH" sh "$tmp/source/tools/refresh-projects.sh" --update "$tmp/clone"
cp "$tmp/out" "$tmp/git-error"
expect 0 "Git 조회 실패를 ERROR로 분류" grep -F "ERROR $tmp/clone (" "$tmp/git-error"
expect 0 "Git 조회 실패를 스테이징된 변경과 구분" grep -F 'Git 스테이징 상태 조회 실패 (종료 코드 128)' "$tmp/git-error"

mkdir "$tmp/broken"
printf '%s\n' '<!-- ysm-baseline:start rev=1 -->' '프로젝트 고유 지침' > "$tmp/broken/AGENTS.md"
cp "$tmp/broken/AGENTS.md" "$tmp/original"
expect 2 "점검에서 닫히지 않은 마커 거부" baseline --check "$tmp/broken"
expect 2 "미리보기에서 닫히지 않은 마커 거부" baseline --dry-run "$tmp/broken"
expect 2 "적용에서 닫히지 않은 마커 거부" baseline "$tmp/broken"
expect 0 "손상된 파일 원본 보존" cmp "$tmp/original" "$tmp/broken/AGENTS.md"
expect 1 "마커 오류 전에 Git 초기화도 하지 않음" test -e "$tmp/broken/.git"
printf '%s\n' '<!-- ysm-baseline:end -->' '<!-- ysm-baseline:start -->' '<!-- ysm-baseline:end -->' >> "$tmp/broken/AGENTS.md"
expect 2 "마커가 두 쌍이면 갱신 차단" baseline "$tmp/broken"

fixture_home="$tmp/home with spaces"
mkdir -p "$fixture_home/.claude" "$fixture_home/.codex"
codex="$fixture_home/.codex/AGENTS.md"
claude="$fixture_home/.claude/CLAUDE.md"
settings="$fixture_home/.claude/settings.json"
printf '%s\n' '전역 사용자 지침' > "$codex"
expect 0 "공백이 있는 경로에 전역 지침 적용" global --apply --only codex
expect 0 "공백이 있는 경로의 전역 지침 확인" grep -Fx '전역 사용자 지침' "$codex"
printf '%s\n' '<!-- ysm-global:end -->' '<!-- ysm-global:start rev=1 -->' > "$claude"
cp "$claude" "$tmp/original"
expect 2 "순서가 뒤집힌 전역 마커를 거부" global --apply
expect 0 "전역 마커 오류 시 원본 보존" cmp "$tmp/original" "$claude"
rm "$claude"

printf '{broken\n' > "$settings"
cp "$settings" "$tmp/original"
expect 0 "설정 JSON이 잘못돼도 지침 점검 성공" global --check
expect 0 "설정 JSON이 잘못돼도 지침 미리보기 성공" global --diff
expect 0 "설정 JSON이 잘못돼도 지침 적용 성공" global --apply
expect 0 "잘못된 JSON도 원본 그대로 보존" cmp "$tmp/original" "$settings"
expect 0 "기본 적용에서 Claude 지침 설치" grep -Fx '## 전역 작업 지침' "$claude"

printf '%s\n' '{"custom":true,"permissions":{"ask":["Bash(gh issue create:*)"]}}' > "$settings"
cp "$settings" "$tmp/original"
expect 0 "기존 확인 규칙이 있는 상태에서 지침 적용" global --apply
expect 0 "기존 확인 규칙과 다른 설정을 그대로 보존" cmp "$tmp/original" "$settings"
rm "$claude"
if ! (cd "$(dirname "$claude")" && MSYS=winsymlinks:nativestrict ln -s settings.json CLAUDE.md 2>/dev/null); then
  ln "$settings" "$claude"
fi
expect 2 "지침이 설정에 연결된 경우 미리보기 차단" global --diff
expect 2 "지침이 설정에 연결된 경우 쓰기 차단" global --apply
expect 0 "연결된 설정 원본 보존" cmp "$tmp/original" "$settings"
rm "$claude"
rm "$settings"
expect 0 "설정 파일 없이 전역 지침 적용" global --apply
expect 1 "기본 적용도 설정 파일을 만들지 않음" test -e "$settings"

mkdir "$tmp/bin"
export FIXTURE_DIR="$tmp"
export FIXTURE_WORKFLOW_HASH="$(git hash-object "$root/baseline/managed/.github/workflows/ysm-contribution.yml")"
cat > "$tmp/bin/gh" <<'SH'
#!/bin/sh
case "$*" in
  'api repos/example/fixture --jq '*) printf 'true\ttrue\tfalse\tfalse\tPR_TITLE\tPR_BODY\tmain\t%s\tfalse\tenabled\tenabled\n' "${FIXTURE_VISIBILITY:-private}" ;;
  'api --paginate user/repos?'*) jq -nr '[{full_name:"example/fixture", archived:false}, {full_name:"example/archived", archived:true}] | '"$5" ;;
  'api repos/example/fixture/branches/develop') echo 'gh: Branch not found (HTTP 404)' >&2; exit 1 ;;
  'api repos/example/fixture/git/trees/HEAD?recursive=1 --jq '*)
    if [ "${FIXTURE_REMOTE_WORKFLOW:-0}" = 1 ]; then
      cat "$FIXTURE_DIR/tree"
    else
      sed '/\.github\/workflows\/ysm-contribution\.yml$/d' "$FIXTURE_DIR/tree"
    fi
    ;;
  'api -H Accept: application/vnd.github.raw repos/example/fixture/contents/AGENTS.md')
    if [ "${FIXTURE_DIRECT:-0}" = 1 ]; then echo '<!-- ysm:direct-main -->'
    else cat "$FIXTURE_DIR/remote-agents"; fi
    ;;
  'api --paginate repos/example/fixture/collaborators?'*)
    [ "${FIXTURE_WRITERS_ERROR:-0}" = 0 ] || exit 1
    printf 'fixture\tUser\n'
    if [ "${FIXTURE_DIRECT:-0}" = 0 ] && [ "${FIXTURE_SOLO:-0}" = 0 ]; then printf 'reviewer\tUser\n'; fi
    ;;
  'api repos/example/fixture/vulnerability-alerts')
    if [ "${FIXTURE_ALERTS_ERROR:-0}" = 1 ]; then echo 'gh: Forbidden (HTTP 403)' >&2; exit 1; fi
    exit 0 ;;
  'api repos/example/fixture/actions/permissions/fork-pr-contributor-approval --jq .approval_policy') echo "$FIXTURE_FORK_POLICY" ;;
  'api -X PUT repos/example/fixture/actions/permissions/fork-pr-contributor-approval -f '*) printf '%s\n' "$6" > "$FIXTURE_DIR/fork-policy" ;;
  'api repos/example/fixture/contents/.github/workflows/ysm-contribution.yml --jq .sha')
    [ "${FIXTURE_WORKFLOW_MISSING:-0}" = 0 ] && echo "$FIXTURE_WORKFLOW_HASH"
    ;;
  'api repos/example/fixture/actions/workflows/ysm-contribution.yml --jq .state') echo active ;;
  'api repos/example/fixture/actions/workflows/ysm-contribution.yml/runs?'*)
    [ "${FIXTURE_WORKFLOW_NO_RUN:-0}" != 1 ] || exit 0
    jq -nr "now | todateiso8601 as \$today | {workflow_runs: [{id: 12, run_attempt: 2, html_url: \"https://example.invalid/runs/12\", updated_at: \$today}]} | $4"
    ;;
  'api repos/example/fixture/actions/runs/12/attempts/2/jobs --jq '*)
    jq -nr --arg age "${FIXTURE_JOB_AGE:-0}" --arg sha "$FIXTURE_WORKFLOW_SHA" "
      {jobs: [{name: \"ysm-contribution-policy\", conclusion: \"success\", completed_at: ((now - (\$age | tonumber)) | todateiso8601),
        check_run_url: \"https://api.example.invalid/check-runs/123\",
        steps: [{name: (\"Check contribution metadata (\" + \$sha + \")\"), conclusion: \"success\"}]}]} | $4"
    ;;
  "api repos/example/fixture/contents/.github/workflows/ysm-contribution.yml?ref=$FIXTURE_WORKFLOW_SHA --jq .sha")
    if [ "${FIXTURE_WRONG_DEFINITION:-0}" = 1 ]; then echo bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
    else echo "$FIXTURE_WORKFLOW_HASH"; fi
    ;;
  'api repos/example/fixture/check-runs/123 --jq '*)
    printf '%s\n' '{"name":"ysm-contribution-policy","conclusion":"success","app":{"slug":"github-actions","id":15368,"node_id":"A_fixture"}}' | jq -r "$4"
    ;;
  'api repos/example/fixture/branches/main/protection --jq '*)
    [ "${FIXTURE_PROTECTION_ERROR:-0}" = 0 ] || exit 1
    jq -r "$4" "$FIXTURE_DIR/protection.json"
    ;;
  'api --paginate repos/example/fixture/rules/branches/main?'*)
    if [ "${FIXTURE_RULESETS:-0}" = 1 ]; then echo required_status_checks; fi ;;
  'api -X PUT repos/example/fixture/branches/main/protection --input -') cat > "$FIXTURE_DIR/payload" ;;
  'api -X PATCH repos/example/fixture/branches/main/protection/required_status_checks --input -')
    if jq -e '.required_status_checks == null' "$FIXTURE_DIR/protection.json" >/dev/null; then
      echo 'gh: Required status checks not enabled (HTTP 404)' >&2
      exit 1
    fi
    cat > "$FIXTURE_DIR/checks"
    ;;
  'api graphql -f owner=example -f name=fixture -f ref=refs/heads/main -f query='*)
    jq -r --arg pattern "${FIXTURE_RULE_PATTERN:-main}" '
      {data: {repository: {ref: {branchProtectionRule: {
        id: "BPR_fixture", pattern: $pattern, requiresStatusChecks: (.required_status_checks != null)
      }}}}}
    ' "$FIXTURE_DIR/protection.json" | jq -r "${12}"
    ;;
  'api graphql -f rule=BPR_fixture -f app=A_fixture -f query='*)
    mutation="$(printf '%s' "$8" | tr -d '[:space:]')"
    expected="$(tr -d '[:space:]' <<'GRAPHQL'
query=mutation($rule: ID!, $app: ID!) {
  updateBranchProtectionRule(input: {
    branchProtectionRuleId: $rule
    requiresStatusChecks: true
    requiresStrictStatusChecks: false
    requiredStatusChecks: [{context: "ysm-contribution-policy", appId: $app}]
  }) { branchProtectionRule { id } }
}
GRAPHQL
)"
    [ "$mutation" = "$expected" ] || exit 1
    printf '%s\n' "$mutation" >> "$FIXTURE_DIR/mutations"
    jq '.required_status_checks = {
      strict: false, checks: [{context: "ysm-contribution-policy", app_id: 15368}]
    }' "$FIXTURE_DIR/protection.json" > "$FIXTURE_DIR/updated-protection.json"
    mv "$FIXTURE_DIR/updated-protection.json" "$FIXTURE_DIR/protection.json"
    echo '{"data":{"updateBranchProtectionRule":{"branchProtectionRule":{"id":"BPR_fixture"}}}}'
    ;;
  *) echo "unexpected gh call" >&2; exit 1 ;;
esac
SH
chmod +x "$tmp/bin/gh"
export FIXTURE_WORKFLOW_SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
{
  printf 'false\n100644\tfixture\tAGENTS.md\n'
  git -C "$root" ls-files baseline/managed | while IFS= read -r file; do
    rel="${file#baseline/managed/}"
    case "$rel" in .githooks/*) mode=100755 ;; *) mode=100644 ;; esac
    printf '%s\t%s\t%s\n' "$mode" "$(git hash-object "$root/$file")" "$rel"
  done
} > "$tmp/tree"
{
  printf '<!-- ysm-baseline:start rev=%s -->\n' "$(cksum < "$root/baseline/agents-block.md" | cut -d' ' -f1)"
  cat "$root/baseline/agents-block.md"
  echo '<!-- ysm-baseline:end -->'
} > "$tmp/remote-agents"
remote_check() { env GITHUB_ACTIONS= PATH="$tmp/bin:$PATH" sh "$root/tools/check-projects.sh" example/fixture; }
expect 0 "기여 검사 없이도 관리 파일 상태 점검" remote_check
expect 0 "최신 관리 파일과 기여 검사 미설치를 함께 표시" grep -Fx 'CURRENT example/fixture (기여 검사 미설치)' "$tmp/out"
export FIXTURE_REMOTE_WORKFLOW=1
expect 0 "설치된 기여 검사 파일도 최신으로 확인" remote_check
expect 0 "설치된 기여 검사에 미설치 안내를 표시하지 않음" grep -Fx 'CURRENT example/fixture' "$tmp/out"

cat > "$tmp/protection.json" <<'JSON'
{
  "enforce_admins": {"enabled": false},
  "allow_force_pushes": {"enabled": false},
  "allow_deletions": {"enabled": false},
  "required_status_checks": {
    "strict": true,
    "contexts": ["ci", "lint", "legacy"],
    "checks": [{"context": "ci", "app_id": 42}, {"context": "lint", "app_id": null}]
  },
  "required_pull_request_reviews": {"required_approving_review_count": 1, "require_code_owner_reviews": true},
  "restrictions": {"users": [{"login": "fixture"}], "teams": [], "apps": []},
  "required_conversation_resolution": {"enabled": true}
}
JSON
export FIXTURE_DIRECT=1 FIXTURE_WRITERS_ERROR=1
expect 1 "쓰기 권한자 조회 실패 시 직행 예외를 적용하지 않음" protect
expect 1 "쓰기 권한자 조회 실패 시 브랜치 보호 PUT 없음" test -e "$tmp/payload"
export FIXTURE_DIRECT=0 FIXTURE_WRITERS_ERROR=0 FIXTURE_PROTECTION_ERROR=1
expect 1 "브랜치 보호 조회 실패가 전달됨" protect
expect 1 "보호 조회 실패 시 브랜치 보호 PUT 없음" test -e "$tmp/payload"
export FIXTURE_PROTECTION_ERROR=0
expect 0 "현재 설정을 읽은 뒤 브랜치 보호를 갱신" protect
expect 0 "브랜치 보호에서 다른 항목만 이름과 함께 표시" sh -c '
  [ "$(grep -F "DIFFERS main 보호" "$1")" = "DIFFERS main 보호 — 관리자에게도 규칙 적용: 꺼짐 → 켜짐
DIFFERS main 보호 — 기여 검사 연결: 꺼짐 → 켜짐" ]
' sh "$tmp/out"
expect 0 "기여 검사 App 지정, 기존 검사·PR 리뷰·푸시 제한 보존" jq -e '
  .enforce_admins and .required_status_checks.strict
  and (.required_status_checks.checks == [
    {context: "ci", app_id: 42}, {context: "lint", app_id: -1},
    {context: "legacy", app_id: -1}, {context: "ysm-contribution-policy", app_id: 15368}
  ])
  and (.required_pull_request_reviews.required_approving_review_count == 1)
  and .required_pull_request_reviews.require_code_owner_reviews
  and (.restrictions.users == ["fixture"]) and .required_conversation_resolution
' "$tmp/payload"

export FIXTURE_SOLO=1
expect 1 "1인 저장소에서 충족할 수 없는 승인 요건 감지" protect --only protection
expect 0 "기존 승인 요건을 자동으로 낮추지 않음" jq -e '.required_pull_request_reviews.require_code_owner_reviews' "$tmp/payload"
cp "$tmp/protection.json" "$tmp/team-protection.json"
jq '.required_pull_request_reviews = {required_approving_review_count: 0}' "$tmp/team-protection.json" > "$tmp/protection.json"
expect 0 "1인 저장소에도 PR과 기여 검사 유지" protect
expect 0 "독립 승인 없이 PR과 기여 검사 설정 보존" jq -e '
  .required_pull_request_reviews.required_approving_review_count == 0
  and any(.required_status_checks.checks[]; .context == "ysm-contribution-policy")
' "$tmp/payload"
mv "$tmp/team-protection.json" "$tmp/protection.json"
export FIXTURE_SOLO=0

export FIXTURE_WORKFLOW_MISSING=0 FIXTURE_WORKFLOW_NO_RUN=1 FIXTURE_DIRECT=1
expect 0 "main 직행 저장소는 워크플로가 활성화되어 있으면 첫 PR을 요구하지 않음" protect
expect 0 "main 직행 설정에는 PR 필수 검사를 추가하지 않음" jq -e '
  .required_pull_request_reviews == null
  and all(.required_status_checks.checks[]; .context != "ysm-contribution-policy")
' "$tmp/payload"

export FIXTURE_DIRECT=0
rm "$tmp/payload"
expect 1 "첫 성공 전에는 기여 검사 등록 보류" protect --only contribution
expect 1 "첫 성공 전에는 필수 검사 PATCH 없음" test -e "$tmp/checks"
export FIXTURE_WORKFLOW_MISSING=1
expect 0 "워크플로와 별도로 브랜치 보호 적용" protect --only protection
expect 0 "브랜치 보호에서 기존 필수 검사 보존" jq -e '
  .enforce_admins and (.required_status_checks.contexts == ["ci", "lint", "legacy"])
  and (.required_pull_request_reviews.required_approving_review_count == 1)
' "$tmp/payload"

rm "$tmp/payload"
export FIXTURE_WORKFLOW_MISSING=0 FIXTURE_WORKFLOW_NO_RUN=0
export FIXTURE_WRONG_DEFINITION=1
expect 1 "이전 정의의 성공으로 필수 검사 등록 안 함" protect --only contribution
expect 1 "이전 정의일 때 필수 검사 PATCH 없음" test -e "$tmp/checks"
export FIXTURE_WRONG_DEFINITION=0 FIXTURE_JOB_AGE=604810
expect 1 "7일이 지난 성공으로 필수 검사 등록 안 함" protect --only contribution
expect 1 "오래된 성공일 때 필수 검사 PATCH 없음" test -e "$tmp/checks"
export FIXTURE_JOB_AGE=0
expect 0 "기여 검사만 별도로 등록" protect --only contribution
expect 0 "등록 근거로 확인된 실행 URL 표시" grep -F 'https://example.invalid/runs/12' "$tmp/out"
expect 1 "기여 검사만 등록할 때 브랜치 보호 PUT 없음" test -e "$tmp/payload"
expect 0 "기여 검사 등록 시 기존 상태 검사 보존" jq -e '
  .strict and (.checks == [
    {context: "ci", app_id: 42}, {context: "lint", app_id: -1},
    {context: "legacy", app_id: -1}, {context: "ysm-contribution-policy", app_id: 15368}
  ])
' "$tmp/checks"
expect 1 "기존 상태 검사 갱신 시 GraphQL 변경 없음" test -e "$tmp/mutations"
rm "$tmp/checks"

jq '.enforce_admins.enabled = true | .required_status_checks = null' "$tmp/protection.json" > "$tmp/before-first-registration.json"
cp "$tmp/before-first-registration.json" "$tmp/protection.json"
export FIXTURE_RULE_PATTERN='*'
expect 1 "다른 브랜치에도 적용될 수 있는 보호 규칙은 변경하지 않음" protect --only contribution
expect 1 "브랜치 전용 규칙을 확인하지 못하면 GraphQL 변경 없음" test -e "$tmp/mutations"
unset FIXTURE_RULE_PATTERN
expect 0 "필수 상태 검사가 꺼진 브랜치에 기여 검사 최초 등록" protect --only contribution
expect 0 "기여 검사 최초 등록 결과 표시" grep -Fx 'SET main 기여 검사' "$tmp/out"
expect 0 "최초 등록 시 앱 연결과 기존 보호 설정 보존" jq -e --slurpfile before "$tmp/before-first-registration.json" '
  . == ($before[0] | .required_status_checks = {
    strict: false, checks: [{context: "ysm-contribution-policy", app_id: 15368}]
  })
' "$tmp/protection.json"
expect 1 "최초 등록 시 브랜치 보호 PUT 없음" test -e "$tmp/payload"
expect 0 "이미 연결된 기여 검사는 그대로 유지" protect --only contribution
expect 0 "재실행 시 기여 검사가 연결되어 있음을 표시" grep -Fx 'SAME main 기여 검사' "$tmp/out"
expect 1 "재실행 시 필수 상태 검사 PATCH 없음" test -e "$tmp/checks"
expect 0 "최초 등록과 재실행에서 GraphQL 변경은 한 번만 호출" awk 'END { exit (NR != 1) }' "$tmp/mutations"

export FIXTURE_VISIBILITY=public FIXTURE_FORK_POLICY=all_external_contributors
expect 0 "기존의 더 엄격한 포크 승인 유지" protect --only security
expect 1 "기존 포크 승인 정책에 PUT 없음" test -e "$tmp/fork-policy"
expect 0 "포크 승인 범위 완화를 명시할 때만 적용" protect --only security --fork-approval first_time_contributors
expect 0 "명시한 포크 승인 범위 확인" grep -Fx 'approval_policy=first_time_contributors' "$tmp/fork-policy"
rm "$tmp/fork-policy"
export FIXTURE_FORK_POLICY=first_time_contributors_new_to_github
expect 0 "최소 기준보다 약한 기존 포크 승인은 강화" protect --only security
expect 0 "포크 승인 최소 기준 확인" grep -Fx 'approval_policy=first_time_contributors' "$tmp/fork-policy"

audit_source="$tmp/audit source"
mkdir -p "$audit_source/tools" "$audit_source/baseline"
cp "$root/.gitignore" "$audit_source/"
cp "$root/tools/audit-projects.sh" "$root/tools/check-projects.sh" "$audit_source/tools/"
cp "$root/baseline/agents-block.md" "$root/baseline/managed-history.txt" "$root/baseline/repo-settings.sh" "$audit_source/baseline/"
cp -R "$root/baseline/managed" "$audit_source/baseline/"
git -C "$audit_source" init -q
git -C "$audit_source" add .
git -C "$audit_source" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm "chore: initialize audit fixture"
{
  printf '<!-- ysm-baseline:start rev=%s -->\n' "$(cksum < "$root/baseline/agents-block.md" | cut -d' ' -f1)"
  cat "$root/baseline/agents-block.md"
  echo '<!-- ysm-baseline:end -->'
} > "$tmp/remote-agents"
{
  printf 'false\n100644\t%s\tAGENTS.md\n' "$(git hash-object "$tmp/remote-agents")"
  for rel in .githooks/commit-msg .githooks/pre-commit .githooks/pre-push .github/pull_request_template.md .github/workflows/ysm-contribution.yml; do
    case "$rel" in .githooks/commit-msg|.githooks/pre-push) mode=100755 ;; *) mode=100644 ;; esac
    printf '%s\t%s\t%s\n' "$mode" "$(git hash-object "$root/baseline/managed/$rel")" "$rel"
  done
} > "$tmp/tree"
audit_projects() (
  unset GITHUB_ACTIONS
  PATH="$tmp/bin:$PATH" sh "$audit_source/tools/audit-projects.sh" "$@"
)
export FIXTURE_FORK_POLICY=first_time_contributors FIXTURE_ALERTS_ERROR=1 FIXTURE_REMOTE_WORKFLOW=1
cp "$tmp/before-first-registration.json" "$tmp/protection.json"
rm "$tmp/mutations"
rm -f "$tmp/checks" "$tmp/fork-policy" "$tmp/payload"
expect 2 "전체 조사는 보안 알림 조회 실패를 반환하면서 리포트를 남김" audit_projects
cp "$tmp/out" "$tmp/audit-output"
audit_report="$(sed -n 's/^리포트 //p' "$tmp/out")"
expect 0 "리포트는 Git 추적에서 제외됨" git -C "$audit_source" check-ignore -q "$audit_report"
expect 0 "보관한 저장소를 제외하고 한 곳만 조회" grep -F '조사 1개 |' "$tmp/audit-output"
expect 1 "표준 출력에 저장소 이름을 공개하지 않음" grep -F 'example/fixture' "$tmp/audit-output"
expect 0 "저장소별 조치·결정 건수를 표에 표시" grep -Fx '| `example/fixture` | 2 | 0 | 2 |' "$audit_report"
expect 0 "표 아래에 저장소별 상세와 점검 근거 제공" grep -F '<summary>example/fixture</summary>' "$audit_report"
expect 0 "실행 권한 누락을 최소 기준 미달로 표시" grep -Fx -- '- 최소 기준 미달 1개' "$audit_report"
expect 0 "훅 내용이 같아도 실행 권한을 조치로 안내" grep -F '파일 모드 100644 → 100755' "$audit_report"
expect 0 "성공 기록이 있는 기여 검사의 필수 연결을 안내" grep -F '성공한 기록이 있는 ysm-contribution-policy를 필수 검사로 연결' "$audit_report"
expect 0 "보안 알림 조회 실패는 재조회로 안내" grep -F 'Dependabot 보안 알림 상태를 다시 조회' "$audit_report"
expect 1 "조회 실패를 보안 기능 꺼짐으로 보고하지 않음" grep -F 'Dependabot 보안 알림을 켭니다.' "$audit_report"
expect 1 "전체 조사에서 브랜치 보호 PUT 없음" test -e "$tmp/payload"
expect 1 "전체 조사에서 필수 검사 PATCH 없음" test -e "$tmp/checks"
expect 1 "전체 조사에서 GraphQL 변경 없음" test -e "$tmp/mutations"

export FIXTURE_ALERTS_ERROR=0 FIXTURE_RULESETS=1
expect 0 "차이는 있어도 전체 조회는 정상 완료" audit_projects example/fixture
audit_report="$(sed -n 's/^리포트 //p' "$tmp/out")"
expect 0 "활성 Rulesets는 실제 보호 정책 검토로 안내" grep -F '활성 Rulesets와 기존 브랜치 보호를 함께 검토' "$audit_report"
expect 1 "Rulesets가 있으면 기존 브랜치 보호만 보고 필수 검사 누락으로 판단하지 않음" grep -F '성공한 기록이 있는 ysm-contribution-policy를 필수 검사로 연결' "$audit_report"

audit_files() (
  unset GITHUB_ACTIONS
  PATH="$tmp/bin:$PATH" sh "$audit_source/tools/check-projects.sh" --audit example/fixture
)
# 알려진 이전 배포본은 갱신 요건에 해당할 때만 조치로 표시한다.
awk -F '\t' 'BEGIN {OFS="\t"}
  $3 == ".githooks/pre-commit" {$1 = "100755"}
  $3 == ".github/pull_request_template.md" {$2 = "a79e5bb08dc17f86baf36192e5bec1090b9f3669"}
  $3 == ".github/workflows/ysm-contribution.yml" {$2 = "b5dceca3e4496e03f2ad256b93343ac1d9508035"}
  {print}' "$tmp/tree" > "$tmp/updated-tree"
mv "$tmp/updated-tree" "$tmp/tree"
expect 1 "파일 내용 차이를 상세 근거에 남김" audit_files
cp "$tmp/out" "$tmp/audit-file-output"
expect 0 "알려진 이전 템플릿을 상세 근거에 표시" grep -F 'pull_request_template.md 이전 배포본 사용' "$tmp/audit-file-output"
expect 1 "내용 차이만으로 조치나 결정 항목을 만들지 않음" grep -Eq '^AUDIT[[:space:]]+(act|decide)' "$tmp/audit-file-output"
expect 0 "이전 템플릿과 워크플로도 최소 기준 충족" grep -Eq 'baseline[[:space:]]+example/fixture[[:space:]]+met$' "$tmp/audit-file-output"
awk -F '\t' 'BEGIN {OFS="\t"} $3 == ".githooks/pre-push" {$2 = "8e05c25b949e9d010743ba8735fcbe1943caafb7"} {print}' "$tmp/tree" > "$tmp/updated-tree"
mv "$tmp/updated-tree" "$tmp/tree"
expect 1 "최소 기준에 미달한 이전 훅 감지" audit_files
expect 0 "AGENTS.md가 최신이어도 필요한 훅 갱신을 안내" grep -F '최소 기준에 미달한 관리 파일을 갱신합니다.' "$tmp/out"
awk -F '\t' 'BEGIN {OFS="\t"} $3 == ".githooks/pre-push" {$2 = "unknown"} {print}' "$tmp/tree" > "$tmp/updated-tree"
mv "$tmp/updated-tree" "$tmp/tree"
expect 1 "출처를 모르는 훅 감지" audit_files
expect 0 "출처 미확인 파일은 확인 필요로 표시" grep -Eq 'baseline[[:space:]]+example/fixture[[:space:]]+review$' "$tmp/out"

cat > "$tmp/remote-agents" <<'MARKDOWN'
<!-- ysm-baseline:start -->
## 공통 작업 규칙
### Git
릴리스에는 release-project를 사용한다.
<!-- ysm-baseline:end -->
MARKDOWN
expect 1 "이전 공통 규칙 형식을 감지" audit_files
expect 0 "이전 공통 규칙과 Git 훅 이관을 안내" grep -F '이전 공통 규칙과 Git 훅을 현재 베이스라인으로 이관' "$tmp/out"

[ "$fail" = 0 ] && echo "OK"
exit "$fail"
