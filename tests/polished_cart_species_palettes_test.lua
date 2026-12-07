-- Polished's battle colours for every species (cart/runtime/Species.lua):
-- the new species had none and were drawn grey (Sylveon, playtest
-- 2026-11-16).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Species = require("cart.runtime.Species")
local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local mons = {
  SYLVEON = { baseStats = {}, palettes = { normal = { { 255, 140, 165 }, { 49, 156, 206 } },
    shiny = { { 99, 156, 214 }, { 255, 140, 165 } } } },
  NOSHINY = { baseStats = {}, palettes = { normal = { { 1, 2, 3 }, { 4, 5, 6 } } } },
  EGG = { palettes = { normal = { { 1, 1, 1 }, { 2, 2, 2 } } } },
  BARE = { baseStats = {} },
}
local pals = Species.palettes(mons)
eq(pals.SYLVEON.normal[2][3], 206, "Sylveon's normal pair")
eq(pals.SYLVEON.shiny[1][1], 99, "and its shiny pair")
check(pals.SYLVEON.normal ~= mons.SYLVEON.palettes.normal, "copies, not the cache's tables")
eq(pals.NOSHINY.shiny[1][1], 1, "no shiny pair: the normal one")
eq(pals.EGG, nil, "not a species: none")
eq(pals.BARE, nil, "no palettes: none")

print(("polished cart species palettes: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
