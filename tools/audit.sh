#!/usr/bin/env bash
# The repository's audit before it is made public (docs/dev/phase16-plan.md,
# PR 1).  The report of the last full run is docs/dev/audit.md.
#
#   tools/audit.sh            every check, on every ref's whole history
#
# What it checks, and where:
#
#   1. gen1recomp's Launcher (its LICENSE.MD, term 2: not GPL, may not be
#      copied into a fork): no path the term lists, in any commit of any ref.
#   2. ROMs, saves and anything extracted from a ROM, by path: no *.gb,
#      *.gbc, *.gba, save or state file, no .g1rcart, no baseroms/,
#      data/generated/, mod_cache/ or polished-v<N>/ folder, in any commit.
#   3. The same by content (tools/audit_scan.py), on every blob of every
#      ref: no Game Boy header, no cache marker file and, when the ROMs are
#      given, no 47 bytes or more of either ROM in a row.  With the cart's cache,
#      the blobs our own commits added are also searched for Polished
#      Crystal's text (dialogue, names, descriptions).
#
# Every finding is a line `KIND<TAB>path<TAB>blob<TAB>detail`.  A finding
# that was looked at and judged harmless is listed, with the reason, in
# tools/audit_allow.txt (KIND, path and blob); those print as ALLOWED.  The
# run fails on any finding not listed there.
#
# Environment (all optional; the checks that need them say they were
# skipped):
#   POLISHED_ROM    polishedcrystal-3.2.3.gbc, for the byte check
#   CRYSTAL_ROM     Crystal 1.1, for the byte check
#   POLISHED_CACHE  the cart's extracted cache (mod_cache/gleaming_crystal/
#                   polished-v<N>), for the text check
#   AUDIT_OURS      the last commit of gen1recomp's own history, under which
#                   every commit is upstream's (default: the fork point).
#                   "none": every commit is ours, as in the public repository,
#                   which starts from one commit of this tree (phase 37); it
#                   is also taken when the fork point is not in the clone.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# The fork point: gen1recomp's history up to its 2026-10-31 dev commit,
# with the Launcher's files filtered out (phase 0).  Everything after it is
# this project's.
OURS="${AUDIT_OURS:-089f8469}"
if [ -z "${AUDIT_OURS:-}" ] && ! git cat-file -e "$OURS^{commit}" 2>/dev/null; then
  echo "(the fork point $OURS is not in this history: every commit is ours)"
  OURS=none
fi
ALLOW="$ROOT/tools/audit_allow.txt"

if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  echo "error: a shallow clone has no history to audit (git fetch --unshallow)" >&2
  exit 2
fi
if [ "$OURS" = none ]; then NOT=(); else
  git cat-file -e "$OURS^{commit}" 2>/dev/null \
    || { echo "error: the fork point $OURS is not in this clone" >&2; exit 2; }
  NOT=(--not "$OURS")
fi

FINDINGS="$(mktemp)"
trap 'rm -f "$FINDINGS"' EXIT

# Every path ever added, with the blob, from every ref.
added() {
  git log --all --format= --raw --no-abbrev --diff-filter=A "$@" \
    | awk -F'\t' '{ split($1, f, " "); print f[4] "\t" $2 }'
}

echo "== 1. gen1recomp's Launcher (LICENSE.MD, term 2), whole history"
LAUNCHER='^(src/import/(LauncherView|LauncherSettings|OnlinePanel|CartLabelArt|CartShape|RomImporter)\.lua|src/mods/LauncherMods\.lua|assets/(launcher|labels)/)'
added | awk -F'\t' -v re="$LAUNCHER" '$2 ~ re { print "LAUNCHER\t" $2 "\t" $1 "\tlisted in term 2" }' \
  | sort -u >> "$FINDINGS"

echo "== 2. ROMs, saves and extracted data by path, whole history"
DATA='\.(gb|gbc|gba|sgb|sav|srm|sgm|state|ss[0-9]|g1rcart)$|(^|/)(baseroms|data/generated|mod_cache|polished-v[0-9]+)/'
added | awk -F'\t' -v re="$DATA" 'tolower($2) ~ re { print "ROM-PATH\t" $2 "\t" $1 "\ta ROM, save or extracted file" }' \
  | sort -u >> "$FINDINGS"
# The two local checkouts tools/upstream.sh and tools/drivers.sh make: a
# symlink to one was committed once (phase 14, #131, removed in #133).
added | awk -F'\t' '$2 ~ /^\.(upstream|instances)(\/|$)/ { print "CHECKOUT\t" $2 "\t" $1 "\ta local checkout of gen1recomp" }' \
  | sort -u >> "$FINDINGS"

echo "== 3. ROM bytes, cache markers and Polished's text by content"
SCAN=(python3 "$ROOT/tools/audit_scan.py" --ours "$OURS" --all)
for rom in "${POLISHED_ROM:-}" "${CRYSTAL_ROM:-}"; do
  [ -n "$rom" ] && SCAN+=(--rom "$rom")
done
[ -n "${POLISHED_ROM:-}${CRYSTAL_ROM:-}" ] || echo "   (no POLISHED_ROM or CRYSTAL_ROM: the byte check against the ROMs is skipped)"
if [ -n "${POLISHED_CACHE:-}" ]; then SCAN+=(--cache "$POLISHED_CACHE")
else echo "   (no POLISHED_CACHE: the text check is skipped)"; fi
"${SCAN[@]}" >> "$FINDINGS"

echo ""
FAILED=0
while IFS=$'\t' read -r kind path blob detail; do
  if [ -f "$ALLOW" ] && grep -qP "^\Q$kind\E\t\Q$path\E\t(\Q$blob\E|\*)(\t|$)" "$ALLOW"; then
    printf 'ALLOWED  %s  %s  %s\n' "$kind" "$path" "${blob:0:10}"
  else
    printf 'FINDING  %s  %s  %s  %s\n' "$kind" "$path" "${blob:0:10}" "$detail"
    FAILED=$((FAILED + 1))
  fi
done < <(sort -u "$FINDINGS")

echo ""
if [ "$FAILED" -eq 0 ]; then
  echo "AUDIT CLEAN ($(sort -u "$FINDINGS" | wc -l) findings, all allowed in tools/audit_allow.txt)"
else
  echo "AUDIT: $FAILED FINDINGS NOT IN tools/audit_allow.txt"
  exit 1
fi
