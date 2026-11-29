#!/bin/sh
# 적용·점검 회귀 테스트. GitHub는 모의 gh를 쓴다(Python 3와 jq 필요).
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
command -v python3 >/dev/null && command -v jq >/dev/null || {
  echo "FAIL Python 3와 jq가 필요하다" >&2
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
protect() { env PATH="$tmp/bin:$PATH" sh "$root/baseline/repo-settings.sh" --apply example/fixture; }

project="$tmp/project"
mkdir "$project"
baseline "$project" >/dev/null
git -C "$project" add .
git -C "$project" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm "chore: initialize fixture"
git clone -q "$project" "$tmp/clone"
expect 1 "새 클론의 비활성 훅 감지" baseline --check "$tmp/clone"
expect 0 "정상 설치 상태는 CURRENT" baseline --check "$project"
chmod -x "$project/.githooks/pre-commit"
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
expect 2 "잘못된 JSON의 점검 실패가 전달됨" global --check --only settings
expect 2 "잘못된 JSON의 적용 실패가 전달됨" global --apply
cp "$tmp/out" "$tmp/invalid-output"
expect 1 "실패한 설정을 APPLIED로 보고하지 않음" grep -q '^APPLIED' "$tmp/invalid-output"
expect 1 "설정에 오류가 있으면 지침 파일도 쓰지 않음" test -e "$claude"
expect 0 "잘못된 JSON 원본 보존" cmp "$tmp/original" "$settings"
printf '%s\n' '{"custom":true,"permissions":{"ask":["custom"]}}' > "$settings"
expect 0 "유효한 JSON에 확인 규칙 병합" global --apply --only settings
expect 0 "기존 설정을 보존하며 확인 규칙을 추가" jq -e --slurpfile want "$root/global/settings.json" '
  .custom and (.permissions.ask[0] == "custom")
  and (.permissions.ask[1:] == $want[0].permissions.ask)
' "$settings"

mkdir "$tmp/bin"
export FIXTURE_DIR="$tmp"
cat > "$tmp/bin/gh" <<'SH'
#!/bin/sh
case "$*" in
  'api repos/example/fixture --jq '*) printf 'true\ttrue\tfalse\tfalse\tPR_TITLE\tPR_BODY\tfalse\tmain\tprivate\tfalse\tnone\tnone\n' ;;
  'api repos/example/fixture/branches/develop') exit 1 ;;
  'api -H Accept: application/vnd.github.raw repos/example/fixture/contents/AGENTS.md')
    [ "${FIXTURE_DIRECT:-0}" = 1 ] && echo '<!-- ysm:direct-main -->'
    ;;
  'api --paginate repos/example/fixture/collaborators?'*)
    [ "${FIXTURE_WRITERS_ERROR:-0}" = 0 ] && echo fixture
    ;;
  'api repos/example/fixture/vulnerability-alerts') exit 0 ;;
  'api repos/example/fixture/branches/main/protection --jq '*)
    [ "${FIXTURE_PROTECTION_ERROR:-0}" = 0 ] || exit 1
    jq -r "$4" "$FIXTURE_DIR/protection.json"
    ;;
  'api -X PUT repos/example/fixture/branches/main/protection --input -') cat > "$FIXTURE_DIR/payload" ;;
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
    "contexts": ["ci", "lint"],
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
expect 0 "필수 검사 App 지정, PR 리뷰, 푸시 제한 보존" jq -e '
  .enforce_admins and .required_status_checks.strict
  and (.required_status_checks.checks | map(.app_id) == [42, -1])
  and (.required_pull_request_reviews.required_approving_review_count == 1)
  and .required_pull_request_reviews.require_code_owner_reviews
  and (.restrictions.users == ["fixture"]) and .required_conversation_resolution
' "$tmp/payload"

[ "$fail" = 0 ] && echo "OK"
exit "$fail"
