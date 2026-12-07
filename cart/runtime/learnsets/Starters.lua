-- MOVESETS GLEAMING's starter lists (docs/dev/starter-movesets-plan.md),
-- one of the data files of Learnsets.lua.
--
-- The level-up lists of the six starter lines (Kanto's three and Johto's
-- three, and Hisuian Typhlosion's own): 19 learnsets.  They are our own
-- lists, written whole, so that each line's moves fit its stats (Typhlosion
-- and Venusaur special attackers, Feraligatr a physical one), with no row
-- after level 60 (#852; the cap for every list is 65 since the learnset
-- audit, docs/dev/learnset-audit-plan.md, and these stay at 60 until the
-- closing PR looks at them again).  No other game's levels are copied.
local M = {}

-- Each line: its three species, then its rows as { move, first, second,
-- final }, the level at each stage (nil: that stage does not learn it).
-- Rows at the same level keep the order written here; a level-1 evolution
-- move comes first, as in the ROM.
M.LINES = {
  {
    species = { "CYNDAQUIL", "QUILAVA", "TYPHLOSION" },
    rows = {
      { "FLAMETHROWER", nil, nil, 1 }, -- evolution move (was Fire Punch)
      { "TACKLE", 1, 1, 1 },
      { "LEER", 1, 1, 1 },
      { "SMOKESCREEN", 6, 6, 6 },
      { "EMBER", 10, 10, 10 },
      { "QUICK_ATTACK", 13, 13, 13 },
      { "SWIFT", 19, 20, 20 },
      { "FLAME_CHARGE", 22, 24, 24 },
      { "LAVA_PLUME", 26, 28, 28 },
      { "EXTRASENSORY", 28, 31, 31 },
      { "FLAMETHROWER", 33, 35, 35 },
      { "WILL_O_WISP", 37, 41, 42 },
      { "EARTH_POWER", 42, 46, 48 },
      { "SUNNY_DAY", 46, 50, 53 },
      { "SOLAR_BEAM", 50, 54, 56 },
      { "FIRE_BLAST", 55, 58, 60 },
    },
  },
  {
    species = { "TOTODILE", "CROCONAW", "FERALIGATR" },
    rows = {
      { "NIGHT_SLASH", nil, nil, 1 }, -- evolution move
      { "SCRATCH", 1, 1, 1 },
      { "LEER", 1, 1, 1 },
      { "WATER_GUN", 6, 6, 6 },
      { "AQUA_JET", 8, 8, 8 },
      { "BITE", 13, 13, 13 },
      { "SCARY_FACE", 15, 15, 15 },
      { "METAL_CLAW", 20, 21, 21 },
      { "REVERSAL", 22, 24, 24 },
      { "LIQUIDATION", 27, 30, 32 },
      { "CRUNCH", 29, 33, 37 },
      { "ICE_PUNCH", 34, 38, 42 },
      { "SLASH", 36, 42, 46 },
      { "DRAGON_DANCE", 41, 46, 50 },
      { "WAVE_CRASH", 45, 50, 54 },
      { "OUTRAGE", nil, nil, 57 },
      { "CLOSE_COMBAT", 50, 55, 60 },
    },
  },
  {
    species = { "BULBASAUR", "IVYSAUR", "VENUSAUR" },
    rows = {
      { "PETAL_DANCE", nil, nil, 1 }, -- evolution move
      { "OUTRAGE", nil, nil, 1 },
      { "TACKLE", 1, 1, 1 },
      { "GROWL", 3, 3, 3 },
      { "LEECH_SEED", 7, 7, 7 },
      { "VINE_WHIP", 9, 9, 9 },
      { "POISONPOWDER", 13, 13, 13 },
      { "SLEEP_POWDER", 13, 13, 13 },
      { "ACID", 15, 15, 15 },
      { "RAZOR_LEAF", 19, 20, 20 },
      { "VENOSHOCK", 21, 23, 23 },
      { "GROWTH", 25, 28, 28 },
      { "GIGA_DRAIN", 27, 31, 31 },
      { "SLUDGE_BOMB", 31, 36, 39 },
      { "HEALINGLIGHT", 33, 39, 45 },
      { "ENERGY_BALL", 37, 44, 50 },
      { "EARTH_POWER", 43, 50, 53 },
      { "SOLAR_BEAM", nil, nil, 60 },
    },
  },
  {
    species = { "CHARMANDER", "CHARMELEON", "CHARIZARD" },
    rows = {
      { "WING_ATTACK", nil, nil, 1 }, -- evolution move
      { "FLARE_BLITZ", nil, nil, 1 },
      { "DRAGONBREATH", nil, nil, 1 },
      { "DRAGON_CLAW", nil, nil, 1 },
      { "SHADOW_CLAW", nil, nil, 1 },
      { "AIR_SLASH", nil, nil, 1 },
      { "OUTRAGE", nil, nil, 1 },
      { "SCRATCH", 1, 1, 1 },
      { "GROWL", 1, 1, 1 },
      { "EMBER", 7, 7, 7 },
      { "SMOKESCREEN", 10, 10, 10 },
      { "METAL_CLAW", 16, 17, 17 },
      { "DRAGON_RAGE", 19, 21, 21 },
      { "DRAGONBREATH", 25, 28, 28 },
      { "FLAME_CHARGE", 28, 32, 32 },
      { "SLASH", 34, 39, 41 },
      { "FLAMETHROWER", 37, 43, 47 },
      { "DRAGON_PULSE", 43, 50, 51 },
      { "CRUNCH", 46, 54, 54 },
      { "FLARE_BLITZ", 52, 56, 57 },
      { "HURRICANE", nil, nil, 60 },
    },
  },
  {
    species = { "SQUIRTLE", "WARTORTLE", "BLASTOISE" },
    rows = {
      { "FLASH_CANNON", nil, nil, 1 }, -- evolution move
      { "AURA_SPHERE", nil, nil, 1 },
      { "ZAP_CANNON", nil, nil, 1 },
      { "OUTRAGE", nil, nil, 1 },
      { "TACKLE", 1, 1, 1 },
      { "LEER", 4, 4, 4 },
      { "WATER_GUN", 7, 7, 7 },
      { "DEFENSE_CURL", 10, 10, 10 },
      { "AQUA_JET", 13, 13, 13 },
      { "BITE", 16, 16, 16 },
      { "RAPID_SPIN", 19, 20, 20 },
      { "PROTECT", 22, 24, 24 },
      { "WATER_PULSE", 25, 28, 28 },
      { "AQUA_TAIL", 28, 32, 32 },
      { "DARK_PULSE", 31, 36, 39 },
      { "MIRROR_COAT", 34, 40, 46 },
      { "RAIN_DANCE", 37, 44, 50 },
      { "SHELL_SMASH", 40, 48, 53 },
      { "HYDRO_PUMP", 43, 52, 57 },
      { "IRON_HEAD", nil, nil, 60 },
    },
  },
  {
    species = { "CHIKORITA", "BAYLEEF", "MEGANIUM" },
    rows = {
      { "PETAL_DANCE", nil, nil, 1 }, -- evolution move
      { "TACKLE", 1, 1, 1 },
      { "GROWL", 1, 1, 1 },
      { "RAZOR_LEAF", 6, 6, 6 },
      { "POISONPOWDER", 9, 9, 9 },
      { "HEALINGLIGHT", 12, 12, 12 },
      { "REFLECT", 17, 18, 18 },
      { "LIGHT_SCREEN", 17, 18, 18 },
      { "DISARM_VOICE", 20, 22, 22 },
      { "ENERGY_BALL", 23, 26, 26 },
      { "GIGA_DRAIN", 28, 32, 34 },
      { "DAZZLINGLEAM", 31, 36, 40 },
      { "BODY_SLAM", 34, 40, 46 },
      { "SAFEGUARD", 39, 43, 50 },
      { "PLAY_ROUGH", 42, 47, 53 },
      { "SOLAR_BEAM", 45, 51, 55 },
      { "HEAL_BELL", 48, 54, 57 },
      { "MOONBLAST", 51, 58, 60 },
    },
  },
}

-- Lists written whole, keyed "SPECIES/FORM": Hisuian Typhlosion.
M.FORMS = {
  ["TYPHLOSION/HISUIAN_FORM"] = {
    { 1, "SHADOW_CLAW" }, -- evolution move
    { 1, "ASTONISH" },
    { 1, "TACKLE" },
    { 1, "LEER" },
    { 6, "SMOKESCREEN" },
    { 10, "EMBER" },
    { 13, "QUICK_ATTACK" },
    { 20, "SWIFT" },
    { 24, "FLAME_CHARGE" },
    { 28, "LAVA_PLUME" },
    { 31, "HEX" },
    { 35, "FLAMETHROWER" },
    { 42, "WILL_O_WISP" },
    { 48, "SHADOW_BALL" },
    { 54, "DARK_PULSE" },
    { 60, "FIRE_BLAST" },
  },
}

return M
