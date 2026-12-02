#!/bin/sh
# 베이스라인을 대상 프로젝트에 적용한다.
# 사용: apply.sh [--dry-run] [--keep-hooks|--replace-hooks] [--noreply-email] <대상 폴더>
#       apply.sh --check <대상 폴더>   적용 상태(CURRENT|STALE|UNKNOWN, 잘못된 마커는 INVALID)
#   --keep-hooks: 기존 훅 파일과 설정은 유지하고 다른 베이스라인 항목만 적용한다.
#   --replace-hooks: 기존 훅을 검토하고 필요한 검사를 이관한 뒤 훅 경로를 전환한다.
#   --noreply-email: gh 로그인 계정의 GitHub noreply 주소를 이 프로젝트의 커밋 이메일로 설정하고
#                    pre-commit이 검사하게 한다(새 프로젝트용).
# 파일 종류:
#   managed/ 관리 파일(훅, PR 템플릿). 프로젝트가 고치지 않으므로 정본으로 교체한다.
#            단 git에 커밋되지 않은 변경이 있으면 교체하지 않고 DIFFERS로 알린다(되돌릴 수 없으므로).
#   seed/    시드 파일. 없을 때만 만들고, 다르면 DIFFERS로 알린다(.gitignore만 빠진 줄을 추가).
#   agents-block.md  AGENTS.md의 마커 구역. 통째로 교체하고 시작 마커에 rev(이 파일의 체크섬)를 기록한다.
# 출력(한 줄에 하나): CREATED|SAME|UPDATED|DIFFERS|APPENDED|INFO <경로 또는 메시지>
#   DIFFERS = 덮어쓰지 않았으니 호출한 쪽이 읽고 병합한다.
set -eu

dry=0
noreply=0
check=0
hook_mode=auto
while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run) dry=1 ;; --keep-hooks) hook_mode=keep ;; --replace-hooks) hook_mode=replace ;;
    --noreply-email) noreply=1 ;; --check) check=1 ;; *) break ;;
  esac
  shift
done
target="${1:-}"
[ -n "$target" ] || { echo "usage: apply.sh [--dry-run] [--keep-hooks|--replace-hooks] [--noreply-email] [--check] <target-dir>" >&2; exit 2; }
[ -d "$target" ] || { echo "폴더가 아니다: $target" >&2; exit 2; }

here="$(cd "$(dirname "$0")" && pwd)"
. "$here/../tools/marker-block.sh"
target="$(cd "$target" && pwd)"
rev="$(cksum < "$here/agents-block.md" | cut -d' ' -f1)"
list() { (cd "$here/$1" && find . -type f | sed 's|^\./||' | sort); }
agents="$target/AGENTS.md"
body="$here/agents-block.md"
start="<!-- ysm-baseline:start rev=$rev -->"
end="<!-- ysm-baseline:end -->"
markers="$(marker_bounds "$agents" ysm-baseline)" || exit 2

if [ "$check" = 1 ]; then
  [ -n "$markers" ] || { echo "UNKNOWN 적용된 베이스라인 구역이 없다"; exit 1; }
  stale=""
  expected="$(render_marker_block "$agents" "$markers" "$start" "$end" "$body")"
  [ "$expected" = "$(cat "$agents")" ] || stale="AGENTS.md 구역"
  if [ "$(git -C "$target" config --get core.hooksPath 2>/dev/null || true)" != .githooks ]; then
    stale="${stale:+$stale, }core.hooksPath"
  fi
  for rel in $(list managed); do
    cmp -s "$here/managed/$rel" "$target/$rel" || stale="${stale:+$stale, }$rel"
    case "$rel" in .githooks/*)
      case "$(git -C "$target" ls-files -s -- "$rel" 2>/dev/null)" in
        100644*) stale="${stale:+$stale, }$rel 실행 권한" ;;
        *) [ -x "$target/$rel" ] || stale="${stale:+$stale, }$rel 실행 권한" ;;
      esac ;;
    esac
  done
  [ -z "$stale" ] && { echo "CURRENT"; exit 0; }
  echo "STALE $stale. 갱신하려면 apply.sh를 실행한다"; exit 1
fi

if [ ! -e "$target/.git" ]; then
  echo "INFO git init (main)"
  [ "$dry" = 1 ] || git -C "$target" init -q -b main
fi

copy() { [ "$dry" = 1 ] || { mkdir -p "$(dirname "$2")"; cp -p "$1" "$2"; }; }
# 커밋된 상태 그대로인 파일만 교체해도 git으로 되돌릴 수 있다.
clean() {
  git -C "$target" ls-files --error-unmatch -- "$1" >/dev/null 2>&1 &&
    git -C "$target" diff --quiet -- "$1" &&
    git -C "$target" diff --cached --quiet HEAD -- "$1" 2>/dev/null
}

# 기존 훅의 실행 경로를 바꾸기 전에 이관 여부를 확인한다.
defer_hooks=0
[ "$hook_mode" != keep ] || defer_hooks=1
off() {
  echo "INFO 꺼지는 훅 $1: 기존 검사를 이관한 뒤 --replace-hooks로 전환한다"
  [ "$hook_mode" = replace ] || defer_hooks=1
}
old=""
if [ -e "$target/.git" ]; then
  old="$(git -C "$target" config core.hooksPath || true)"
  case "$old" in
    .githooks) ;;
    "") common="$(cd "$target" && cd "$(git rev-parse --git-common-dir)" && pwd)"
        for h in "$common"/hooks/*; do
          case "$h" in *.sample) continue ;; esac
          [ ! -f "$h" ] || off "$h"
        done ;;
    *) off "$old (core.hooksPath)" ;;
  esac
fi
if [ "$old" != .githooks ]; then
  for src in "$here"/managed/.githooks/*; do
    rel=".githooks/${src##*/}"
    dst="$target/$rel"
    if [ -e "$dst" ] && ! cmp -s "$src" "$dst" && ! clean "$rel"; then
      echo "DIFFERS $rel (훅 전환 전에 기존 변경을 확인한다)"
      defer_hooks=1
    fi
  done
fi

# 1) 관리 파일
for rel in $(list managed); do
  case "$rel" in .githooks/*) [ "$defer_hooks" = 0 ] || continue ;; esac
  src="$here/managed/$rel"; dst="$target/$rel"
  if [ ! -e "$dst" ]; then echo "CREATED $rel"; copy "$src" "$dst"
  elif cmp -s "$src" "$dst"; then echo "SAME $rel"
  elif clean "$rel"; then
    echo "UPDATED $rel"
    case "$rel" in
      .githooks/*) echo "INFO $rel: 교체되는 훅에 프로젝트 전용 검사가 있었는지 이전 내용(git show HEAD:$rel)과 비교한다. 전용 푸시 검사만 .githooks/pre-push.local 로 옮기고, 옛 베이스라인이나 정본과 겹치는 검사는 옮기지 않는다" ;;
    esac
    copy "$src" "$dst"
  else echo "DIFFERS $rel (관리 파일인데 커밋되지 않은 변경이 있다)"
  fi
done

# 2) 시드 파일
for rel in $(list seed); do
  src="$here/seed/$rel"; dst="$target/$rel"
  if [ ! -e "$dst" ]; then echo "CREATED $rel"; copy "$src" "$dst"
  elif cmp -s "$src" "$dst"; then echo "SAME $rel"
  elif [ "$rel" = ".gitignore" ]; then
    # 뒤의 줄이 앞을 덮으므로 빠진 규칙은 맨 앞에, 예외(!)는 맨 뒤에 넣어 프로젝트의 예외를 지킨다.
    rules=""; exceptions=""
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      case "$line" in \#*) continue ;; esac
      grep -qxF -- "$line" "$dst" && continue
      case "$line" in
        !*) exceptions="$exceptions$line
" ;;
        *) rules="$rules$line
" ;;
      esac
    done < "$src"
    if [ -z "$rules$exceptions" ]; then echo "SAME $rel"
    else
      echo "APPENDED $rel"
      if [ "$dry" = 0 ]; then
        merged="$(mktemp)"
        { printf '%s' "$rules"
          cat "$dst"
          [ -z "$(tail -c 1 "$dst")" ] || echo
          printf '%s' "$exceptions"
        } > "$merged"
        cat "$merged" > "$dst"
        rm -f "$merged"
      fi
    fi
  else echo "DIFFERS $rel"
  fi
done

# 3) AGENTS.md: 베이스라인 구역(마커 사이)만 만들거나 교체한다. 프로젝트 고유 내용은 건드리지 않는다.
if [ ! -e "$agents" ]; then
  echo "CREATED AGENTS.md"
  if [ "$dry" = 0 ]; then
    skeleton="$here/agents-skeleton.md"
    skeleton_markers="$(marker_bounds "$skeleton" ysm-baseline)"
    [ -n "$skeleton_markers" ] || exit 2
    render_marker_block "$skeleton" "$skeleton_markers" "$start" "$end" "$body" > "$agents"
  fi
elif [ -n "$markers" ]; then
  tmp="$(mktemp)"
  trap 'rm -f "$tmp"' EXIT
  render_marker_block "$agents" "$markers" "$start" "$end" "$body" > "$tmp"
  if cmp -s "$tmp" "$agents"; then
    echo "SAME AGENTS.md (baseline block)"
  else
    echo "UPDATED AGENTS.md (baseline block)"
    [ "$dry" = 1 ] || cat "$tmp" > "$agents"
  fi
  rm -f "$tmp"
  trap - EXIT
else
  echo "APPENDED AGENTS.md (baseline block)"
  if [ "$dry" = 0 ]; then
    { printf '\n%s\n' "$start"; cat "$here/agents-block.md"; printf '%s\n' "$end"; } >> "$agents"
  fi
fi

# 4) 훅 활성화
if [ "$defer_hooks" = 1 ]; then
  echo "INFO 훅 이관 보류: 기존 훅 파일과 실행 경로를 유지한다"
  [ "$noreply" = 0 ] || echo "INFO noreply-email SKIPPED: 훅 이관 뒤 적용한다"
  exit 0
fi
if [ "$dry" = 0 ]; then
  [ -d "$target/.githooks" ] && chmod +x "$target"/.githooks/* 2>/dev/null || true
  git -C "$target" config core.hooksPath .githooks
fi
# git에 실행 권한(100755) 없이 기록된 훅은 macOS에서 실행되지 않는다. core.filemode=false(Windows)에서는
# chmod가 git에 남지 않으므로 인덱스에 직접 기록한다. 이미 추적 중인 파일은 권한만 바꾸고 내용은 스테이지하지 않는다.
filemode="$(git -C "$target" config --bool core.filemode 2>/dev/null || true)"
for rel in $(list managed); do
  case "$rel" in .githooks/*) ;; *) continue ;; esac
  entry="$(git -C "$target" ls-files -s -- "$rel" 2>/dev/null || true)"
  case "$entry" in
    100644*) oid="$(printf '%s' "$entry" | cut -d' ' -f2)" ;;
    "") [ "$filemode" = false ] && [ "$dry" = 0 ] && cmp -s "$here/managed/$rel" "$target/$rel" || continue
        oid="$(git -C "$target" hash-object -w --path="$rel" -- "$rel")" ;;
    *) continue ;;
  esac
  [ "$dry" = 1 ] || git -C "$target" update-index --add --cacheinfo "100755,$oid,$rel"
  echo "INFO $rel: 실행 권한을 git 인덱스에 기록한다(스테이지됨). 커밋해야 다른 컴퓨터에 전달된다"
done
if [ "$noreply" = 1 ]; then
  login="$(gh api user -q .login 2>/dev/null || true)"
  uid="$(gh api user -q .id 2>/dev/null || true)"
  if [ -n "$login" ] && [ -n "$uid" ]; then
    if [ "$dry" = 0 ]; then
      git -C "$target" config --local user.email "$uid+$login@users.noreply.github.com"
      git -C "$target" config --local ysm.requireNoreply true
    fi
    echo "INFO commit email -> $uid+$login@users.noreply.github.com"
  else
    echo "INFO noreply-email SKIPPED: gh 로그인(gh auth login) 후 다시 실행한다"
  fi
fi
echo "INFO hooksPath=.githooks"
