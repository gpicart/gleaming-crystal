-- Classic pic loop plan, PR 1 (docs/dev/classic-pic-loop-plan.md): the pic
-- animations reach the engine.  Species.anim puts the cache's row on the
-- engine's species record with the sheet's cache path; Forms.animData gives a
-- mon with a form its form's frames (none for a form with its own pic and no
-- frames); the `pokemon.sprite` hook answers the `*_anim` kinds with the
-- form's sheet, so the engine, which plays a sheet only when the hook
-- replaced it along with the front pic, plays the form's.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Forms = dofile("cart/runtime/Forms.lua")
local Species = require("cart.runtime.Species")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local function animRow(name, count)
  local frames = {}
  for i = 1, count do frames[i] = { bitmask = 1, tiles = { 25 + i } } end
  return { tiles = 7, count = count, frames = frames, bitmasks = { { 1, 0, 0, 0, 0, 0, 0 } },
    play = { { 1, 8 }, { 0, 4 } }, idle = {}, sheet = "assets/generated/battle/anim/" .. name .. ".png" }
end

-- The cache's shape, cut down.
local pokemon = {
  MEWTWO = { index = 150, anim = animRow("mewtwo", 3), forms = {
    MEWTWO_ARMORED_FORM = { kind = "cosmetic", form = 2, anim = animRow("mewtwo_armored", 5),
      spriteFront = "assets/generated/battle/front/mewtwo_armored.png" } } },
  PIKACHU = { index = 25, anim = animRow("pikachu", 4), forms = {
    -- A form with a pic of its own whose frames did not read back.
    PIKACHU_FLY_FORM = { kind = "cosmetic", form = 2,
      spriteFront = "assets/generated/battle/front/pikachu_fly.png" } } },
}
local constants = { forms = { bySpecies = {
  MEWTWO = { { form = 2, name = "MEWTWO_ARMORED_FORM" } },
  PIKACHU = { { form = 2, name = "PIKACHU_FLY_FORM" } },
}, regional = {} } }
Forms.index(pokemon, constants)
Forms.state.assetPath = function(p) return "/cache/" .. p end

-- 1. Species.anim: the engine's record.
local cache = { assetPath = function(_, p) return "/cache/" .. p end }
local plain = Species.anim(cache, pokemon.MEWTWO.anim)
eq(plain.sheet, "/cache/assets/generated/battle/anim/mewtwo.png", "the sheet's path in the cache")
eq(plain.count, 3, "the rest of the row as it is")
eq(plain.play, pokemon.MEWTWO.anim.play, "the scripts as they are")
eq(pokemon.MEWTWO.anim.sheet, "assets/generated/battle/anim/mewtwo.png", "the cache's row is not changed")
eq(Species.anim(cache, nil), nil, "no row: no animation")

-- 2. Forms.animData.
local engine = { pokemon = {
  MEWTWO = { name = "MEWTWO", anim = plain, spriteFront = "/cache/mewtwo.png" },
  PIKACHU = { name = "PIKACHU", anim = Species.anim(cache, pokemon.PIKACHU.anim), spriteFront = "/cache/pikachu.png" },
} }
local mew = { species = "MEWTWO" }
eq(Forms.animData(engine, mew, plain), plain, "no form: the species' row")
local armored = { species = "MEWTWO", form = "MEWTWO_ARMORED_FORM" }
local row = Forms.animData(engine, armored, plain)
eq(row and row.count, 5, "a form: its own frames")
eq(row and #row.frames, 5, "its own frame list")
eq(row and row.sheet, plain.sheet, "naming the species' sheet, which the hook replaces")
eq(Forms.animData(engine, { species = "PIKACHU", form = "PIKACHU_FLY_FORM" },
  engine.pokemon.PIKACHU.anim), nil, "a form with its own pic and no frames stays still")
eq(Forms.animData(engine, { species = "MEWTWO", form = "MEWTWO_UNKNOWN_FORM" }, plain), plain,
  "a form with no record: the species' row")

-- 3. The hook.
local ctx = { mon = armored, side = "front", kind = "battle_anim" }
eq(Forms.sprite(engine, plain.sheet, ctx), "/cache/assets/generated/battle/anim/mewtwo_armored.png",
  "battle_anim: the form's sheet")
ctx.kind = "summary_anim"
eq(Forms.sprite(engine, plain.sheet, ctx), "/cache/assets/generated/battle/anim/mewtwo_armored.png",
  "and on the other screens")
ctx.kind = "battle"
eq(Forms.sprite(engine, "/cache/mewtwo.png", ctx), "/cache/assets/generated/battle/front/mewtwo_armored.png",
  "the front pic as before")
eq(Forms.sprite(engine, plain.sheet, { mon = mew, side = "front", kind = "battle_anim" }), plain.sheet,
  "no form: the sheet is not touched")
eq(Forms.sprite(engine, "/cache/x.png", { mon = { species = "PIKACHU", form = "PIKACHU_FLY_FORM" },
  side = "front", kind = "battle_anim" }), "/cache/x.png", "a form with no frames: the sheet is not touched")

print(("%d/%d passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
