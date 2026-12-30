-- luacheck's settings for the cart, the extractor, the tests and the tools
-- (phase 38, PR 1).  tools/lint.sh runs it and holds the count of each
-- warning under a ceiling that only moves down (tests/golden/lint_ceiling.txt).
std = "luajit"
-- LOVE's table: the engine provides it, and the cart and the drivers read
-- it and set fields on it.
globals = { "love" }
max_line_length = 120
max_cyclomatic_complexity = 25
exclude_files = {
  ".upstream/**",
  ".instances/**",
  -- Gmarc's mod as tools/voxel_mod.sh caches it.
  ".voxel-mod/**",
  -- mGBA's scripting API (emu, console, callbacks, socket), not LOVE's.
  "tools/mgba/**",
}
-- The tests and the drivers are scripts read top to bottom: a long run of
-- checks in one chunk is their shape, not a tangle, so the complexity limit
-- (W561) is for the cart and the tools only.
files["tests/**"] = { max_cyclomatic_complexity = false }
-- Its lines are Papermon's own, quoted to be found (docs/dev/papermon.md).
files["cart/runtime/compat/papermon/edits.lua"] = { max_line_length = false }
-- The drivers hand state to each other through globals (the story chain).
files["cart/tests/drivers/**"] = {
  max_cyclomatic_complexity = false,
  globals = { "CART_DRIVER_CHAIN", "VIOLET_CHAIN", "AZALEA_CHAIN", "GOLDENROD_CHAIN",
    "ANYSTARTER_RIVAL", "ANYSTARTER_SPECIES", "VOXEL_STORY", "DRIVER_GAME" },
}
