#!/usr/bin/env bash
# Writes the public repository's tree (gpicart/gleaming-crystal) from a
# commit of this one, into a local folder.  It pushes nothing, commits
# nothing and touches no remote: the move itself is done by hand
# (docs/dev/publishing.md).
#
#   tools/publish_tree.sh [--with-phase-docs] [--no-release] <commit> <out dir>
#
# What goes in (phase 37, PR 3): cart/, src/, tools/, tests/, scripts/,
# docs/ (the player's documents), .github/, README.md, CHANGELOG.md,
# LICENSE.md (one name in both repositories, phase 38), and .gitignore and
# .luacheckrc (so a clone ignores .upstream/, ROMs and dist/, and
# tools/lint.sh reads the same rules).  Of docs/dev/
# only the reference notes (cart-seams.md, audit.md, share-back.md,
# economy.md) and the features' plans (*-plan.md but phase*) go in, the
# plans without their mock-up pictures, with an index written here; the
# phase plans and reports, the shot folders and docs/playtest.md (my own
# checklist) stay private unless --with-phase-docs is given.
#
# Then it checks the tree it wrote, and fails (exit 1) on a finding:
#   * the English scan (tools/english_scan.py, gpicart 2026-11-16: everything
#     in the public repository is in English);
#   * not the author's nickname (public text says gpicart);
#   * no ROM, save, state, cartridge or extracted data by path, as
#     tools/audit.sh's check 2, and neither of the two ROM fixtures;
#   * no file over 1 MiB;
#   * tools/release.sh runs in it (a copy made a git repository of one
#     commit, with this repository's .upstream): the public repository can
#     build its own Release (phase 38, the audit's M3).  --no-release skips
#     it.
# The history check is not here: the public repository starts from one
# commit of this tree, and tools/audit.sh runs there as it runs here.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PHASE_DOCS=0
RELEASE=1
while [ "${1:-}" = "--with-phase-docs" ] || [ "${1:-}" = "--no-release" ]; do
  [ "$1" = "--with-phase-docs" ] && PHASE_DOCS=1
  [ "$1" = "--no-release" ] && RELEASE=0
  shift
done
COMMIT="${1:?usage: tools/publish_tree.sh [--with-phase-docs] [--no-release] <commit> <out dir>}"
OUT="${2:?usage: tools/publish_tree.sh [--with-phase-docs] [--no-release] <commit> <out dir>}"

cd "$ROOT"
COMMIT="$(git rev-parse --verify "$COMMIT^{commit}")"
if [ -e "$OUT" ] && [ -n "$(ls -A "$OUT" 2>/dev/null)" ]; then
  echo "error: $OUT is not empty" >&2
  exit 2
fi
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

PATHS=(cart src tools tests scripts docs .github README.md CHANGELOG.md LICENSE.md .gitignore .luacheckrc)
git archive --format=tar "$COMMIT" -- "${PATHS[@]}" | tar -x -C "$OUT"

# The two fixtures read from the ROM by emulation (tools/rom/boss_parties.py,
# tools/rom/exp_parity.py) are the ROM's data: they stay here, and the
# public tree's tests skip without them (phase 38, the audit's M5).
rm -f "$OUT/tests/fixtures/boss_parties_rom.lua" "$OUT/tests/fixtures/exp_parity_rom.lua"

# docs/dev: the reference notes, the features' plans, and an index of what
# is there.
# index-listing/: tools/release.sh writes the mod index entries from it.
KEEP=(cart-seams.md audit.md share-back.md economy.md index-listing)
if [ "$PHASE_DOCS" = 0 ]; then
  rm -f "$OUT/docs/playtest.md"
  PLANS=()
  for f in "$OUT"/docs/dev/*; do
    name="${f##*/}"
    keep=0
    for k in "${KEEP[@]}"; do [ "$name" = "$k" ] && keep=1; done
    case "$name" in phase*) ;; *-plan.md) keep=1; PLANS+=("$name") ;; esac
    # Some notes are folders of shots (docs/dev/bag/...): those go too.
    [ "$keep" = 1 ] || rm -r -f -- "$OUT/docs/dev/$name"
  done
  # The plans' mock-ups lived in those folders, and some notes link the
  # phase documents: a picture of a file not published goes, a link to one
  # keeps its text.
  for f in "$OUT"/docs/dev/*.md; do
    python3 -I - "$f" <<'PY'
import os, re, sys
p = sys.argv[1]
here = os.path.dirname(p)
def gone(target):
    target = target.split("#")[0]
    return target and ":" not in target and not os.path.exists(os.path.join(here, target))
s = open(p, encoding="utf-8").read()
s = re.sub(r"!\[[^\]]*\]\(([^)]*)\)[ \t]*", lambda m: "" if gone(m.group(1)) else m.group(0), s)
s = re.sub(r"(?m)^[ \t]*\n(?=[ \t]*\n)", "", s)
s = re.sub(r"\[([^\]]*)\]\(([^)]*)\)", lambda m: m.group(1) if gone(m.group(2)) else m.group(0), s)
open(p, "w", encoding="utf-8").write(s)
PY
  done
  {
  cat <<'EOF'
# Engineering notes

Gleaming Crystal was built in internal phases, each with a plan and a
report. Those are my working notes and are not published; code comments
still name them ("phase 29, PR 5", "docs/dev/phase29-plan.md") as a record
of where each piece came from. What each phase added is in the
[CHANGELOG](../../CHANGELOG.md).

The notes kept here are the ones a reader of the code needs:

- [cart-seams.md](cart-seams.md): every place the cart reaches past
  gen1recomp's mod API, and the seam that would retire it.
- [share-back.md](share-back.md): what the project found in Polished
  Crystal's code and what it would ask of gen1recomp.
- [audit.md](audit.md): the check that the repository holds no launcher, no
  ROM data and no Polished text.
- [economy.md](economy.md): every price and prize of the mod's extras.

## The features' plans

Each feature was brainstormed, then planned in writing before any code.
These are those plans, with the decisions taken and the changes made while
coding:

EOF
  for name in "${PLANS[@]}"; do
    title="$(sed -n '1s/^# *//p' "$OUT/docs/dev/$name")"
    echo "- [${title:-$name}]($name)"
  done
  } > "$OUT/docs/dev/README.md"
fi

# The CI runs by hand only while this repository is private; the public one
# gets its triggers back (docs/dev/publishing.md).
python3 -I - "$OUT/.github/workflows/ci.yml" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
new = re.sub(r"(?ms)^#\n# OFF while the repository is private.*?^on:\n  workflow_dispatch:\n",
             "on:\n  push:\n    branches: [main]\n  pull_request:\n    branches: [main]\n  workflow_dispatch:\n", s)
if new == s:
    sys.exit("publish_tree: ci.yml's triggers were not found")
open(p, "w", encoding="utf-8").write(new)
PY

echo "wrote $OUT from $COMMIT ($(find "$OUT" -type f | wc -l) files)"

# ---------------------------------------------------------------- checks
FAIL=0
echo "== English"
python3 -I "$ROOT/tools/english_scan.py" --allow "$OUT/tools/english_allow.txt" "$OUT" || FAIL=1

echo "== The author's nickname (the public name is gpicart)"
NICK="ca""pi"  # split, so this line does not match itself
nick="$(grep -rnIiw "$NICK" "$OUT" || true)"
if [ -n "$nick" ]; then echo "$nick"; FAIL=1; else echo "none"; fi

echo "== ROMs, saves and extracted data by path"
DATA='\.(gb|gbc|gba|sgb|sav|srm|sgm|state|ss[0-9]|g1rcart)$|(^|/)(baseroms|data/generated|mod_cache|polished-v[0-9]+)/'
hits="$(cd "$OUT" && find . -type f | sed 's|^\./||' | awk -v re="$DATA" 'tolower($0) ~ re')"
for f in tests/fixtures/boss_parties_rom.lua tests/fixtures/exp_parity_rom.lua cart/runtime/voxel/houses.lua; do
  [ -e "$OUT/$f" ] && hits="$hits $f"
done
if [ -n "$hits" ]; then echo "$hits"; FAIL=1; else echo "none"; fi

echo "== Files over 1 MiB"
big="$(cd "$OUT" && find . -type f -size +1024k | sed 's|^\./||')"
if [ -n "$big" ]; then echo "$big"; FAIL=1; else echo "none"; fi

echo "== tools/release.sh in the tree"
if [ "$RELEASE" = 1 ]; then
  REL="$(mktemp -d)"
  cp -a "$OUT/." "$REL/tree"
  ln -s "$ROOT/.upstream" "$REL/tree/.upstream"
  if (cd "$REL/tree" && git init -q && git add -A . \
        && git rm -q -r --cached --ignore-unmatch .upstream \
        && git -c user.name=publish -c user.email=publish@localhost commit -q -m tree \
        && tools/release.sh "$REL/dist" >"$REL/release.log" 2>&1) \
      && ls "$REL/dist"/gleaming_crystal-*.zip >/dev/null 2>&1; then
    echo "ok: $(cd "$REL/dist" && ls)"
  else
    echo "release.sh failed in the tree:"; tail -20 "$REL/release.log" 2>/dev/null; FAIL=1
  fi
  rm -rf "$REL"
else
  echo "skipped (--no-release)"
fi

if [ "$FAIL" = 1 ]; then
  echo "publish_tree: FAILED (the tree is in $OUT; nothing was pushed)" >&2
  exit 1
fi
echo "publish_tree: ok ($(du -sh "$OUT" | cut -f1)); nothing was pushed"
