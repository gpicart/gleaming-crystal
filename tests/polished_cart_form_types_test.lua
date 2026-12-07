-- The variant forms' types.  gpicart's playtest (2026-12-03): a Hisuian
-- Typhlosion's summary said FIRE/GROUND (Typhlosion's own types in
-- Polished) instead of FIRE/GHOST.  The ROM's data was right; the engine's
-- Mon.syncIdentity copied the species' types over the mon's on every
-- summary or party menu open, and the trainers' sets (Sets.lua and its
-- callers) read the species' record, not the form's.
--
--   1. The ROM's types (tests/fixtures/form_types_rom.lua) against the main
--      series' (CANON below), with the forms Polished made its own listed.
--   2. Mon.syncIdentity, patched by Forms.patch, keeps the form's types.
--   3. Sets.defOf / Sets.speciesDef / Sets.moves read the form's record.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- 1. The ROM against the main series (Bulbapedia's form pages): one type
-- is written twice, as BaseData does.
local CANON = {
  ["RATTATA/ALOLAN_FORM"] = { "DARK", "NORMAL" },
  ["RATICATE/ALOLAN_FORM"] = { "DARK", "NORMAL" },
  ["RAICHU/ALOLAN_FORM"] = { "ELECTRIC", "PSYCHIC" },
  ["SANDSHREW/ALOLAN_FORM"] = { "ICE", "STEEL" },
  ["SANDSLASH/ALOLAN_FORM"] = { "ICE", "STEEL" },
  ["VULPIX/ALOLAN_FORM"] = { "ICE", "ICE" },
  ["NINETALES/ALOLAN_FORM"] = { "ICE", "FAIRY" },
  ["DIGLETT/ALOLAN_FORM"] = { "GROUND", "STEEL" },
  ["DUGTRIO/ALOLAN_FORM"] = { "GROUND", "STEEL" },
  ["MEOWTH/ALOLAN_FORM"] = { "DARK", "DARK" },
  ["PERSIAN/ALOLAN_FORM"] = { "DARK", "DARK" },
  ["GEODUDE/ALOLAN_FORM"] = { "ROCK", "ELECTRIC" },
  ["GRAVELER/ALOLAN_FORM"] = { "ROCK", "ELECTRIC" },
  ["GOLEM/ALOLAN_FORM"] = { "ROCK", "ELECTRIC" },
  ["GRIMER/ALOLAN_FORM"] = { "POISON", "DARK" },
  ["MUK/ALOLAN_FORM"] = { "POISON", "DARK" },
  ["EXEGGUTOR/ALOLAN_FORM"] = { "GRASS", "DRAGON" },
  ["MAROWAK/ALOLAN_FORM"] = { "FIRE", "GHOST" },
  ["MEOWTH/GALARIAN_FORM"] = { "STEEL", "STEEL" },
  ["PONYTA/GALARIAN_FORM"] = { "PSYCHIC", "PSYCHIC" },
  ["RAPIDASH/GALARIAN_FORM"] = { "PSYCHIC", "FAIRY" },
  ["SLOWPOKE/GALARIAN_FORM"] = { "PSYCHIC", "PSYCHIC" },
  ["SLOWBRO/GALARIAN_FORM"] = { "POISON", "PSYCHIC" },
  ["FARFETCH_D/GALARIAN_FORM"] = { "FIGHTING", "FIGHTING" },
  ["WEEZING/GALARIAN_FORM"] = { "POISON", "FAIRY" },
  ["MR__MIME/GALARIAN_FORM"] = { "ICE", "PSYCHIC" },
  ["ARTICUNO/GALARIAN_FORM"] = { "PSYCHIC", "FLYING" },
  ["ZAPDOS/GALARIAN_FORM"] = { "FIGHTING", "FLYING" },
  ["MOLTRES/GALARIAN_FORM"] = { "DARK", "FLYING" },
  ["SLOWKING/GALARIAN_FORM"] = { "POISON", "PSYCHIC" },
  ["CORSOLA/GALARIAN_FORM"] = { "GHOST", "GHOST" },
  ["GROWLITHE/HISUIAN_FORM"] = { "FIRE", "ROCK" },
  ["ARCANINE/HISUIAN_FORM"] = { "FIRE", "ROCK" },
  ["VOLTORB/HISUIAN_FORM"] = { "ELECTRIC", "GRASS" },
  ["ELECTRODE/HISUIAN_FORM"] = { "ELECTRIC", "GRASS" },
  ["TYPHLOSION/HISUIAN_FORM"] = { "FIRE", "GHOST" },
  ["QWILFISH/HISUIAN_FORM"] = { "DARK", "POISON" },
  ["SNEASEL/HISUIAN_FORM"] = { "FIGHTING", "POISON" },
  ["WOOPER/PALDEAN_FORM"] = { "POISON", "GROUND" },
  ["TAUROS/PALDEAN_FORM"] = { "FIGHTING", "FIGHTING" },
  ["TAUROS/TAUROS_PALDEAN_FIRE_FORM"] = { "FIGHTING", "FIRE" },
  ["TAUROS/TAUROS_PALDEAN_WATER_FORM"] = { "FIGHTING", "WATER" },
  ["URSALUNA/URSALUNA_BLOODMOON_FORM"] = { "GROUND", "NORMAL" },
  ["GYARADOS/GYARADOS_RED_FORM"] = { "WATER", "FLYING" },
  ["DUDUNSPARCE/DUDUNSPARCE_THREE_SEGMENT_FORM"] = { "NORMAL", "NORMAL" },
}
-- Polished's own: forms with no main-series typing to hold them to, and
-- types Polished chose (kept: docs/extras.md, "Regional forms").
local POLISHED = {
  ["MEWTWO/MEWTWO_ARMORED_FORM"] = { "PSYCHIC", "STEEL" },
  -- Polished has no Cursola: its Galarian Corsola keeps Rock.
  ["CORSOLA/GALARIAN_FORM"] = { "GHOST", "ROCK" },
  -- Polished gives Dudunsparce Dragon (both forms).
  ["DUDUNSPARCE/DUDUNSPARCE_THREE_SEGMENT_FORM"] = { "NORMAL", "DRAGON" },
}

local function sameTypes(a, b)
  local function set(t) local s = {} for _, v in ipairs(t) do s[v] = true end return s end
  local sa, sb = set(a), set(b)
  for k in pairs(sa) do if not sb[k] then return false end end
  for k in pairs(sb) do if not sa[k] then return false end end
  return true
end

local rom = dofile("tests/fixtures/form_types_rom.lua")
eq(#rom, 46, "the ROM has 46 variant forms")
for _, row in ipairs(rom) do
  local key = row.species .. "/" .. row.form
  local want = POLISHED[key] or CANON[key]
  check(want ~= nil, key .. " is in the table")
  if want then
    check(sameTypes(row.types, want), ("%s is %s/%s (ROM %s/%s)"):format(key, want[1], want[2],
      row.types[1], row.types[2]))
  end
end
local typh
for _, row in ipairs(rom) do if row.species == "TYPHLOSION" then typh = row end end
check(typh and typh.plain[2] == "GROUND", "Polished's plain Typhlosion is FIRE/GROUND (what the summary showed)")

-- 2. The engine's Mon.syncIdentity, through Forms.patch.
local Forms = dofile("cart/runtime/Forms.lua")
local pokemon = {
  TYPHLOSION = { index = 157, forms = {
    HISUIAN_FORM = { kind = "variant", types = { "FIRE", "GHOST" },
      baseStats = { hp = 73, attack = 84, defense = 78, speed = 95, specialAttack = 119, specialDefense = 85 },
      abilities = { "BLAZE", "FLASH_FIRE", "FRISK" },
      levelMoves = { { level = 1, move = "SHADOW_BALL" }, { level = 1, move = "EMBER" } } } } },
}
Forms.index(pokemon, { forms = { bySpecies = {}, regional = { { form = 4, name = "HISUIAN_FORM" } } } })
local engine = {
  pokemon = {
    TYPHLOSION = { name = "TYPHLOSION", types = { "FIRE", "GROUND" },
      baseStats = { hp = 78, attack = 84, defense = 78, speed = 100, specialAttack = 109, specialDefense = 85 },
      abilities = { "BLAZE", "FLASH_FIRE", "SOLAR_POWER" },
      levelMoves = { { level = 1, move = "EARTH_POWER" }, { level = 1, move = "EMBER" } } },
  },
  moves = {
    SHADOW_BALL = { type = "GHOST", power = 80, category = "SPECIAL", accuracy = 100, pp = 15 },
    EARTH_POWER = { type = "GROUND", power = 90, category = "SPECIAL", accuracy = 100, pp = 10 },
    EMBER = { type = "FIRE", power = 40, category = "SPECIAL", accuracy = 100, pp = 25 },
  },
}
Forms.state.gameData = function() return engine end
local FakeMon = {
  new = function(data, species) return { species = species, types = data.pokemon[species].types } end,
  stats = function(base) return { hp = base.hp } end,
  gainExperience = function() end,
  syncIdentity = function(mon, data)
    local def = data.pokemon[mon.species]
    mon.types = def.types
    return mon
  end,
}
Forms.patch(FakeMon, nil, nil, function() return engine end)

local hisui = { species = "TYPHLOSION", dvs = { form = "HISUIAN_FORM" }, form = "HISUIAN_FORM", types = { "FIRE", "GROUND" } }
FakeMon.syncIdentity(hisui, engine)
eq(hisui.types[1], "FIRE", "a Hisuian Typhlosion is Fire")
eq(hisui.types[2], "GHOST", "and Ghost after a summary open (not Ground)")
local onlyDvs = { species = "TYPHLOSION", dvs = { form = "HISUIAN_FORM" } }
FakeMon.syncIdentity(onlyDvs, engine)
eq(onlyDvs.types[2], "GHOST", "a form only in the DVs counts too")
local plain = { species = "TYPHLOSION", dvs = {} }
FakeMon.syncIdentity(plain, engine)
eq(plain.types[2], "GROUND", "a plain Typhlosion keeps the species' types")

-- 3. The trainers' sets read the form's record.
local Sets = dofile("cart/runtime/battle/challenge/Sets.lua")
package.loaded["cart.runtime.Forms"] = Forms
eq(Sets.defOf(engine, hisui).types[2], "GHOST", "Sets.defOf: the form's types")
eq(Sets.defOf(engine, plain).types[2], "GROUND", "and the species' for a plain mon")
eq(Sets.speciesDef(engine, "TYPHLOSION", "HISUIAN_FORM").baseStats.hp, 73, "Sets.speciesDef: the form's stats")
local ids = Sets.moves("TYPHLOSION", 50, 0, engine, { form = "HISUIAN_FORM" }) or {}
local has = {}
for _, id in ipairs(ids) do has[id] = true end
check(has.SHADOW_BALL and not has.EARTH_POWER, "a Hisuian Typhlosion's set comes from the form's moves")
ids = Sets.moves("TYPHLOSION", 50, 0, engine) or {}
has = {}
for _, id in ipairs(ids) do has[id] = true end
check(has.EARTH_POWER and not has.SHADOW_BALL, "a plain one's from the species'")

print(("polished cart form types: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
