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
  "$@" > "$tmp/out" 2>&1 || actual=$?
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
expect 1 "일괄 점검도 훅 실행 권한 누락 감지" baseline --refresh --dry-run "$project"
expect 1 "작업 트리에서 실행 권한이 사라진 훅 감지" baseline --check "$project"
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
expect 0 "기본 적용에서 Claude 지침 설치" grep -Fx '## 전역 작업 지침 (ysm-global)' "$claude"

printf '%s\n' '{"custom":true,"permissions":{"ask":["Bash(gh issue create:*)"]}}' > "$settings"
cp "$settings" "$tmp/original"
expect 0 "기존 확인 규칙이 있는 상태에서 지침 적용" global --apply
expect 0 "기존 확인 규칙과 다른 설정을 그대로 보존" cmp "$tmp/original" "$settings"
rm "$claude"
ln -s settings.json "$claude"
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
  'api repos/example/fixture --jq '*) printf 'true\ttrue\tfalse\tfalse\tPR_TITLE\tPR_BODY\tmain\tprivate\tfalse\tnone\tnone\n' ;;
  'api repos/example/fixture/branches/develop') exit 1 ;;
  'api -H Accept: application/vnd.github.raw repos/example/fixture/contents/AGENTS.md')
    [ "${FIXTURE_DIRECT:-0}" = 1 ] && echo '<!-- ysm:direct-main -->'
    ;;
  'api --paginate repos/example/fixture/collaborators?'*)
    [ "${FIXTURE_WRITERS_ERROR:-0}" = 0 ] || exit 1
    printf 'fixture\tUser\n'
    if [ "${FIXTURE_DIRECT:-0}" = 0 ] && [ "${FIXTURE_SOLO:-0}" = 0 ]; then printf 'reviewer\tUser\n'; fi
    ;;
  'api repos/example/fixture/vulnerability-alerts') exit 0 ;;
  'api repos/example/fixture/contents/.github/workflows/ysm-contribution.yml --jq .sha')
    [ "${FIXTURE_WORKFLOW_MISSING:-0}" = 0 ] && echo "$FIXTURE_WORKFLOW_HASH"
    ;;
  'api repos/example/fixture/actions/workflows/ysm-contribution.yml --jq .state') echo active ;;
  'api repos/example/fixture/actions/workflows/ysm-contribution.yml/runs?'*)
    [ "${FIXTURE_WORKFLOW_NO_RUN:-0}" != 1 ] && echo 123
    ;;
  'api repos/example/fixture/check-suites/123/check-runs?'*) echo 15368 ;;
  'api repos/example/fixture/branches/main/protection --jq '*)
    [ "${FIXTURE_PROTECTION_ERROR:-0}" = 0 ] || exit 1
    jq -r "$4" "$FIXTURE_DIR/protection.json"
    ;;
  'api -X PUT repos/example/fixture/branches/main/protection --input -') cat > "$FIXTURE_DIR/payload" ;;
  'api -X PATCH repos/example/fixture/branches/main/protection/required_status_checks --input -') cat > "$FIXTURE_DIR/checks" ;;
  *) echo "unexpected gh call" >&2; exit 1 ;;
esac
SH
chmod +x "$tmp/bin/gh"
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
expect 0 "기여 검사만 별도로 등록" protect --only contribution
expect 1 "기여 검사만 등록할 때 브랜치 보호 PUT 없음" test -e "$tmp/payload"
expect 0 "기여 검사 등록 시 기존 상태 검사 보존" jq -e '
  .strict and (.checks | map(.context) == ["ci", "lint", "legacy", "ysm-contribution-policy"])
' "$tmp/checks"

[ "$fail" = 0 ] && echo "OK"
exit "$fail"
