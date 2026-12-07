#!/usr/bin/env bash
# Checks out unmodified gen1recomp at the commit the cart is pinned to, in
# .upstream/ (ignored by git: it is never committed, launcher included), and
# installs a fresh build of the cart into its mods/ folder.  That build is a
# dev build (cart/build.sh --dev): the drivers and the hand tests have the
# debug menu; the release (tools/release.sh) does not.
#
#   tools/upstream.sh            clone or update, then build the cart
#   tools/upstream.sh --cart     only rebuild the cart into the checkout
#
# The commit does not move during a phase (docs/dev/phase2-plan.md,
# "Upstream pinned").  Moving it is a PR of its own that reruns the drivers
# and counts which patches in docs/dev/cart-seams.md broke.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UPSTREAM_URL="${UPSTREAM_URL:-https://github.com/bryanthaboi/gen1recomp.git}"
# A release tag and the commit it names; the commit is what is checked out,
# the tag says which release that is (phase 16, PR 2: v0.4.2; phase 35, PR 2:
# v0.4.7).  tools/upstream_diff.sh OLD NEW lists what a move breaks.
UPSTREAM_REF="v0.4.7"
UPSTREAM_COMMIT="b4bb2876c2579dc1f659584d251406cc7e8fb2f4"
DIR="$ROOT/.upstream"

if [ "${1:-}" != "--cart" ]; then
  if [ ! -d "$DIR/.git" ]; then
    git clone --no-tags --filter=blob:none "$UPSTREAM_URL" "$DIR"
  fi
  if ! git -C "$DIR" cat-file -e "$UPSTREAM_COMMIT^{commit}" 2>/dev/null; then
    git -C "$DIR" fetch --no-tags origin "refs/tags/$UPSTREAM_REF:refs/tags/$UPSTREAM_REF"
  fi
  git -C "$DIR" checkout -q --detach "$UPSTREAM_COMMIT"
fi

head="$(git -C "$DIR" rev-parse HEAD)"
if [ "$head" != "$UPSTREAM_COMMIT" ]; then
  echo "warning: .upstream is at $head, the cart is pinned to $UPSTREAM_COMMIT" >&2
fi
# Untracked files are expected (the cart, LOVE's own); edits to upstream's
# tracked files are not: the cart must run on gen1recomp as it is.
if [ -n "$(git -C "$DIR" status --porcelain --untracked-files=no)" ]; then
  echo "error: .upstream has local changes to gen1recomp's own files:" >&2
  git -C "$DIR" status --short --untracked-files=no >&2
  exit 1
fi
"$ROOT/cart/build.sh" --dev "$DIR/mods"
