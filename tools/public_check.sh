#!/usr/bin/env bash
# The checks the old tools/publish_tree.sh (retired) made on the public tree, run on this
# repository itself, on every pull request (docs/dev/public-development-plan.md,
# PR 1).  Development happens here now, so the tree is checked where it is
# written and cannot drift between two releases.
#
#   tools/public_check.sh [--no-release] [<repository>]    (default: this one)
#
# What is checked is the files git would commit: the tracked ones and the
# untracked ones not ignored (git ls-files --cached --others
# --exclude-standard).  An ignored file (a ROM fixture written by
# tools/rom/*.py, .upstream/, dist/) is the developer's own and never seen.
#
# It fails (exit 1) on a finding:
#   * the English scan (tools/english_scan.py, with the tree's own
#     tools/english_allow.txt): everything here is in English;
#   * the author's nickname, as a whole word in any case: the public name
#     is gpicart;
#   * a ROM, save, state, cartridge or extracted data by path, as
#     tools/audit.sh's check 2, and the two ROM fixtures, which are local
#     files now (.gitignore);
#   * a file over 1 MiB;
#   * tools/release.sh not building the zip (it needs .upstream at the
#     pinned commit: tools/upstream.sh).  --no-release skips it.
set -euo pipefail
TOOLS="$(cd "$(dirname "$0")" && pwd)"
RELEASE=1
if [ "${1:-}" = "--no-release" ]; then RELEASE=0; shift; fi
REPO="${1:-$TOOLS/..}"
REPO="$(cd "$REPO" && git rev-parse --show-toplevel)"
cd "$REPO"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
TREE="$WORK/tree"
mkdir -p "$TREE"
# A tracked file deleted in the working tree is listed but gone: skipped.
git ls-files -z --cached --others --exclude-standard \
  | python3 -I -c 'import os, sys
names = sorted(set(n for n in sys.stdin.buffer.read().split(b"\0") if n and os.path.isfile(n)))
sys.stdout.buffer.write(b"\0".join(names))' \
  | tar -c --null -T - -f - | tar -x -C "$TREE"
echo "checking $(find "$TREE" -type f | wc -l) files of $REPO"

FAIL=0
echo "== English"
ALLOW="$TREE/tools/english_allow.txt"
[ -f "$ALLOW" ] || ALLOW="$TOOLS/english_allow.txt"
python3 -I "$TOOLS/english_scan.py" --allow "$ALLOW" "$TREE" || FAIL=1

echo "== The author's nickname (the public name is gpicart)"
NICK="ca""pi"  # split, so this line does not match itself
nick="$(cd "$TREE" && grep -rnIiw "$NICK" . | sed 's|^\./||' || true)"
if [ -n "$nick" ]; then echo "$nick"; FAIL=1; else echo "none"; fi

echo "== ROMs, saves and extracted data by path"
DATA='\.(gb|gbc|gba|sgb|sav|srm|sgm|state|ss[0-9]|g1rcart)$|(^|/)(baseroms|data/generated|mod_cache|polished-v[0-9]+)/'
hits="$(cd "$TREE" && find . -type f | sed 's|^\./||' | awk -v re="$DATA" 'tolower($0) ~ re')"
for f in tests/fixtures/boss_parties_rom.lua tests/fixtures/exp_parity_rom.lua cart/runtime/voxel/houses.lua; do
  [ -e "$TREE/$f" ] && hits="$hits $f"
done
if [ -n "$hits" ]; then echo "$hits"; FAIL=1; else echo "none"; fi

echo "== Files over 1 MiB"
big="$(cd "$TREE" && find . -type f -size +1024k | sed 's|^\./||')"
if [ -n "$big" ]; then echo "$big"; FAIL=1; else echo "none"; fi

echo "== tools/release.sh"
if [ "$RELEASE" = 1 ]; then
  # release.sh builds from HEAD (git archive), into a folder of its own here.
  if tools/release.sh "$WORK/dist" >"$WORK/release.log" 2>&1 \
      && ls "$WORK/dist"/gleaming_crystal-*.zip >/dev/null 2>&1; then
    echo "ok: $(cd "$WORK/dist" && ls | tr '\n' ' ')"
  else
    echo "release.sh failed:"; tail -20 "$WORK/release.log"; FAIL=1
  fi
else
  echo "skipped (--no-release)"
fi

if [ "$FAIL" = 1 ]; then
  echo "public_check: FAILED" >&2
  exit 1
fi
echo "public_check: ok"
