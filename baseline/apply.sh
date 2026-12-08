#!/bin/sh
# 베이스라인을 대상 프로젝트에 적용한다.
# 사용: apply.sh [--dry-run] [--with-contribution] [--keep-hooks|--replace-hooks] [--noreply-email] <대상 폴더>
#       apply.sh --check [--with-contribution] <대상 폴더>
#       apply.sh --refresh [--dry-run] <대상 폴더>
#   --with-contribution: 기여 검사 워크플로를 설치 대상으로 포함한다. 설치된 워크플로는 항상 점검한다.
#   --refresh: 이미 적용한 저장소에서 출처가 확인된 관리 파일만 갱신한다.
#   --keep-hooks: 기존 훅 파일과 설정은 유지하고 다른 베이스라인 항목만 적용한다.
#   --replace-hooks: 기존 훅을 검토하고 필요한 검사를 이관한 뒤 훅 경로를 전환한다.
#   --noreply-email: gh 로그인 계정의 GitHub noreply 주소를 이 프로젝트의 커밋 이메일로 설정하고
#                    pre-commit이 검사하게 한다(새 프로젝트용).
# 파일 종류:
#   managed/ 관리 파일(훅, PR 템플릿, 기여 검사). 커밋된 이전 표준 사본만 자동 갱신한다.
#   seed/    시드 파일. 없을 때만 만들고, 다르면 DIFFERS로 알린다(.gitignore만 빠진 줄을 추가).
#   agents-block.md  AGENTS.md의 마커 구역. 통째로 교체하고 시작 마커에 rev(이 파일의 체크섬)를 기록한다.
# 출력(한 줄에 하나): CREATED|SAME|UPDATED|DIFFERS|APPENDED|INFO <경로 또는 메시지>
#   DIFFERS = 덮어쓰지 않았으니 호출한 쪽이 읽고 병합한다.
# 포크(ysm-fork 구역이 있거나, 베이스라인 없이 upstream 원격이 있는 저장소)는 FORK를 출력하고
# 아무것도 바꾸지 않은 채 종료 코드 1로 끝낸다. 기준은 fork-standard.md를 따른다.
set -eu

dry=0
noreply=0
check=0
refresh=0
with_contribution=0
hook_mode=auto
while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run) dry=1 ;; --keep-hooks) hook_mode=keep ;; --replace-hooks) hook_mode=replace ;;
    --noreply-email) noreply=1 ;; --check) check=1 ;; --refresh) refresh=1 ;;
    --with-contribution) with_contribution=1 ;; *) break ;;
  esac
  shift
done
target="${1:-}"
[ "$#" = 1 ] || { echo "usage: apply.sh [--dry-run|--check] [--with-contribution] [--keep-hooks|--replace-hooks] [--noreply-email] <target-dir>" >&2; exit 2; }
[ "$refresh" = 0 ] || {
  [ "$check$noreply$with_contribution$hook_mode" = 000auto ] ||
    { echo "--refresh는 --dry-run과 함께 사용할 수 있다" >&2; exit 2; }
}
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
if [ "$refresh" = 1 ] && [ -L "$agents" ]; then
  echo "REVIEW AGENTS.md 링크"
  exit 1
fi
markers="$(marker_bounds "$agents" ysm-baseline)" || exit 2
if grep -qs '^<!-- ysm-fork:start -->' "$agents" ||
  { [ -z "$markers" ] && [ -e "$target/.git" ] && git -C "$target" config --get remote.upstream.url >/dev/null; }; then
  echo "FORK 포크에는 베이스라인을 적용하지 않는다. 포크 적용 표준(baseline/fork-standard.md)을 따른다"
  exit 1
fi
workflow='.github/workflows/ysm-contribution.yml'
managed_files="$(list managed)"
if [ "$with_contribution" = 0 ] && [ ! -e "$target/$workflow" ] && [ ! -L "$target/$workflow" ]; then
  if { [ "$check" = 0 ] && [ "$refresh" = 0 ]; } ||
    { ! git -C "$target" cat-file -e "HEAD:$workflow" 2>/dev/null &&
      ! git -C "$target" ls-files --error-unmatch -- "$workflow" >/dev/null 2>&1; }; then
    managed_files="$(printf '%s\n' "$managed_files" | grep -vxF "$workflow")"
  fi
fi

same() { [ "$refresh" = 1 ] || echo "SAME $1"; }
hook_executable() {
  case "$(git -C "$target" ls-files -s -- "$1" 2>/dev/null)" in
    100644*) return 1 ;;
    *) [ -x "$target/$1" ] ;;
  esac
}

if [ "$check" = 1 ]; then
  [ -n "$markers" ] || { echo "UNKNOWN 적용된 베이스라인 구역이 없다"; exit 1; }
  stale=""
  expected="$(render_marker_block "$agents" "$markers" "$start" "$end" "$body")"
  [ "$expected" = "$(cat "$agents")" ] || stale="AGENTS.md 구역"
  if [ "$(git -C "$target" config --get core.hooksPath 2>/dev/null || true)" != .githooks ]; then
    stale="${stale:+$stale, }core.hooksPath"
  fi
  for rel in $managed_files; do
    cmp -s "$here/managed/$rel" "$target/$rel" || stale="${stale:+$stale, }$rel"
    case "$rel" in .githooks/*)
      hook_executable "$rel" || stale="${stale:+$stale, }$rel 실행 권한" ;;
    esac
  done
  [ -z "$stale" ] && { echo "CURRENT"; exit 0; }
  echo "STALE $stale. 갱신하려면 apply.sh를 실행한다"; exit 1
fi

copy() {
  [ "$dry" = 0 ] || return 0
  if [ "$refresh" = 1 ]; then
    cp "$1" "$2" && cmp -s "$1" "$2"
  else
    mkdir -p "$(dirname "$2")" && cp -p "$1" "$2"
  fi
}
# 커밋된 상태 그대로인 파일만 교체해도 git으로 되돌릴 수 있다.
clean() {
  git -C "$target" ls-files --error-unmatch -- "$1" >/dev/null 2>&1 &&
    git -C "$target" diff --quiet -- "$1" &&
    git -C "$target" diff --cached --quiet HEAD -- "$1" 2>/dev/null
}
known_managed() {
  committed="$(git -C "$target" show "HEAD:$1" 2>/dev/null | git -C "$here" hash-object --stdin)" || return 1
  grep -qxF "$1 $committed" "$here/managed-history.txt"
}
staged_change_reason() {
  status=0
  git -C "$target" diff --cached --quiet -- "$1" 2>/dev/null || status=$?
  case "$status" in
    0) ;;
    1) echo "스테이징된 변경" ;;
    *) echo "Git 스테이징 상태 조회 실패 (종료 코드 $status)"; return 2 ;;
  esac
}
managed_path_is_link() {
  path="$1"
  while :; do
    [ ! -L "$target/$path" ] || return 0
    case "$path" in */*) path="${path%/*}" ;; *) return 1 ;; esac
  done
}
refresh_file_reason() {
  if managed_path_is_link "$1"; then echo "파일 또는 상위 폴더가 링크"; return; fi
  staged="$(staged_change_reason "$1")" || { echo "$staged"; return 2; }
  if [ -n "$staged" ]; then echo "$staged"; return; fi
  if [ ! -f "$target/$1" ]; then echo "파일 누락"; return; fi
  local_blob="$(git -C "$here" hash-object --no-filters "$target/$1" 2>/dev/null)" || { echo "파일 읽기 실패"; return 2; }
  if grep -qxF "$1 $local_blob" "$here/managed-history.txt"; then return; fi
  if known_managed "$1" || git -C "$target" show "HEAD:$1" 2>/dev/null | cmp -s "$here/managed/$1" -; then
    echo "프로젝트에서 수정함"
  else echo "출처 미확인"; fi
}
replaceable() {
  clean "$1" || return 1
  case "$1" in .githooks/*) [ "$hook_mode" = replace ] && return 0 ;; esac
  known_managed "$1"
}

if [ "$refresh" = 1 ]; then
  if [ ! -e "$target/.git" ] || [ -z "$markers" ]; then
    echo "UNKNOWN 첫 적용이 필요하다"
    exit 1
  fi
  if ! git -C "$target" rev-parse --show-toplevel >/dev/null 2>&1; then
    echo "ERROR Git 작업 트리를 확인하지 못했다"
    exit 2
  fi
  review=""
  needs_refresh=0
  expected="$(render_marker_block "$agents" "$markers" "$start" "$end" "$body")"
  if [ "$expected" != "$(cat "$agents")" ]; then
    first=${markers% *}
    last=${markers#* }
    previous="$(sed -n "${first}s/^<!-- ysm-baseline:start rev=\([0-9][0-9]*\) -->$/\1/p" "$agents")"
    actual="$(sed -n "${first},${last}p" "$agents" | sed '1d;$d' | cksum | cut -d' ' -f1)"
    staged="$(staged_change_reason AGENTS.md)" || { echo "ERROR AGENTS.md ($staged)"; exit 2; }
    if [ -n "$staged" ]; then
      review="AGENTS.md ($staged)"
    elif [ "$previous" = "$actual" ] && grep -qxF "AGENTS.md rev=$actual" "$here/managed-history.txt"; then
      needs_refresh=1
    elif [ -n "$previous" ] && grep -qxF "AGENTS.md rev=$previous" "$here/managed-history.txt"; then
      review="AGENTS.md 관리 구역 (프로젝트에서 수정함)"
    else
      review="AGENTS.md 관리 구역 (출처 미확인)"
    fi
  fi
  for rel in $managed_files; do
    if managed_path_is_link "$rel"; then
      review="${review:+$review, }$rel (파일 또는 상위 폴더가 링크)"
      continue
    fi
    if ! cmp -s "$here/managed/$rel" "$target/$rel"; then
      reason="$(refresh_file_reason "$rel")" || { echo "ERROR $rel ($reason)"; exit 2; }
      if [ -z "$reason" ]; then needs_refresh=1
      else review="${review:+$review, }$rel ($reason)"; fi
    fi
    case "$rel" in .githooks/*)
      if [ -f "$target/$rel" ] && ! hook_executable "$rel"; then
        review="${review:+$review, }$rel (실행 권한 누락)"
      fi ;;
    esac
  done
  if [ -n "$review" ]; then echo "REVIEW $review"; exit 1; fi
  if [ "$needs_refresh" = 0 ]; then echo "CURRENT"; exit 0; fi
elif [ ! -e "$target/.git" ]; then
  echo "INFO git init (main)"
  [ "$dry" = 1 ] || git -C "$target" init -q -b main
fi

# 기존 훅의 실행 경로를 바꾸기 전에 이관 여부를 확인한다.
defer_hooks=0
[ "$hook_mode" != keep ] || defer_hooks=1
off() {
  echo "INFO 꺼지는 훅 $1: 기존 검사를 이관한 뒤 --replace-hooks로 전환한다"
  [ "$hook_mode" = replace ] || defer_hooks=1
}
old=""
if [ "$refresh" = 0 ] && [ -e "$target/.git" ]; then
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
if [ "$refresh" = 0 ] && [ "$old" != .githooks ]; then
  for src in "$here"/managed/.githooks/*; do
    rel=".githooks/${src##*/}"
    dst="$target/$rel"
    if [ -L "$dst" ] || { [ -e "$dst" ] && ! cmp -s "$src" "$dst" && ! replaceable "$rel"; }; then
      echo "DIFFERS $rel (훅 전환 전에 기존 변경을 확인한다)"
      defer_hooks=1
    fi
  done
fi

# 1) 관리 파일
for rel in $managed_files; do
  case "$rel" in .githooks/*) [ "$defer_hooks" = 0 ] || continue ;; esac
  src="$here/managed/$rel"; dst="$target/$rel"
  if [ "$refresh" = 1 ]; then
    if managed_path_is_link "$rel" || ! cmp -s "$src" "$dst"; then
      reason="$(refresh_file_reason "$rel")" || { echo "ERROR $rel ($reason)"; exit 2; }
      if [ -n "$reason" ]; then echo "REVIEW $rel ($reason)"; exit 1; fi
      copy "$src" "$dst"
      echo "UPDATED $rel (이전 정본과 일치)"
    fi
    continue
  fi
  if [ -L "$dst" ]; then echo "DIFFERS $rel (기존 링크를 보존한다)"
  elif [ ! -e "$dst" ]; then echo "CREATED $rel"; copy "$src" "$dst"
  elif cmp -s "$src" "$dst"; then same "$rel"
  elif replaceable "$rel"; then
    echo "UPDATED $rel"
    copy "$src" "$dst"
  else echo "DIFFERS $rel (프로젝트 변경을 보존한다)"
  fi
done

# 2) 시드 파일
if [ "$refresh" = 0 ]; then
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
fi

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
    same "AGENTS.md (baseline block)"
  else
    if [ "$refresh" = 1 ]; then
      if [ -L "$agents" ]; then echo "REVIEW AGENTS.md 링크"; exit 1; fi
      staged="$(staged_change_reason AGENTS.md)" || { echo "ERROR AGENTS.md ($staged)"; exit 2; }
      if [ -n "$staged" ]; then echo "REVIEW AGENTS.md ($staged)"; exit 1; fi
    fi
    [ "$dry" = 1 ] || { cat "$tmp" > "$agents" && cmp -s "$tmp" "$agents"; }
    if [ "$refresh" = 1 ]; then echo "UPDATED AGENTS.md 관리 구역 (이전 정본과 일치)"
    else echo "UPDATED AGENTS.md (baseline block)"; fi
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
[ "$refresh" = 0 ] || exit 0
if [ "$defer_hooks" = 1 ]; then
  echo "INFO 훅 이관 보류: 기존 훅 파일과 실행 경로를 유지한다"
  [ "$noreply" = 0 ] || echo "INFO noreply-email SKIPPED: 훅 이관 뒤 적용한다"
  exit 0
fi
[ "$dry" = 1 ] || [ "$old" = .githooks ] || git -C "$target" config --local core.hooksPath .githooks
# git에 실행 권한(100755) 없이 기록된 훅은 macOS에서 실행되지 않는다. core.filemode=false(Windows)에서는
# chmod가 git에 남지 않으므로 인덱스에 직접 기록한다. 이미 추적 중인 파일은 권한만 바꾸고 내용은 스테이지하지 않는다.
filemode="$(git -C "$target" config --bool core.filemode 2>/dev/null || true)"
for rel in $managed_files; do
  case "$rel" in .githooks/*) ;; *) continue ;; esac
  dst="$target/$rel"
  [ -f "$dst" ] && [ ! -L "$dst" ] || continue
  src="$here/managed/$rel"
  if ! cmp -s "$src" "$dst" && ! known_managed "$rel" &&
    ! git -C "$target" show ":$rel" 2>/dev/null | cmp -s "$src" -; then continue; fi
  [ "$dry" = 1 ] || chmod +x "$dst"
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
