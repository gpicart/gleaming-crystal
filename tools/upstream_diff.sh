#!/usr/bin/env bash
# What moving the gen1recomp pin from OLD to NEW breaks for the cart:
# patched engine symbols that changed, `strings` ids that are gone, engine
# symbols the cart reads that are gone (phase 35, PR 2).
#
#   tools/upstream_diff.sh OLD NEW
#
# OLD and NEW are gen1recomp checkouts, or two refs of .upstream (then each
# is checked out read-only into a temporary worktree).  See
# tools/upstream_diff.py for what is counted and how.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -eq 2 ] || { sed -n '2,10p' "$0"; exit 2; }
TMP=""
cleanup() { [ -n "$TMP" ] && { git -C "$ROOT/.upstream" worktree remove --force "$TMP/a" 2>/dev/null || true
  git -C "$ROOT/.upstream" worktree remove --force "$TMP/b" 2>/dev/null || true; rm -rf "$TMP"; }; }
trap cleanup EXIT
side() {
  if [ -d "$1" ]; then echo "$1"; return; fi
  [ -n "$TMP" ] || TMP="$(mktemp -d)"
  local dir="$TMP/$2"
  git -C "$ROOT/.upstream" fetch -q --no-tags origin "refs/tags/$1:refs/tags/$1" 2>/dev/null || true
  git -C "$ROOT/.upstream" worktree add -q --detach "$dir" "$1"
  echo "$dir"
}
OLD="$(side "$1" a)"
NEW="$(side "$2" b)"
python3 "$ROOT/tools/upstream_diff.py" "$OLD" "$NEW"
