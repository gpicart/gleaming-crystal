-- MOVESETS GLEAMING's lists for batch E of the learnset audit
-- (docs/dev/learnset-audit-plan.md): the lines met only after the League
-- (Kanto), the gifts, the fossils and the legendary Pokemon.  One of the
-- data files of Learnsets.lua, in its format, written as batch A's
-- (learnsets/BatchA.lua).  The starters of both regions are in Starters.lua.
local M = {}

-- A form's list from rows in the line format, at one stage of it.
local function stage(rows, n)
  local keyed = {}
  for i, row in ipairs(rows) do
    local level = row[n + 1]
    if level then keyed[#keyed + 1] = { level, row[1], i } end
  end
  table.sort(keyed, function(a, b)
    if a[1] ~= b[1] then return a[1] < b[1] end
    return a[3] < b[3]
  end)
  local out = {}
  for i, r in ipairs(keyed) do out[i] = { r[1], r[2] } end
  return out
end

-- Each Eevee evolution: Eevee's first three moves, then its own.  An
-- evolution that shares a move of Eevee's learns it at Eevee's level or
-- later.
local function eeveelution(first, own)
  local rows = { { "TACKLE", 1 }, { "GROWL", 1 }, { first, 1 }, { "QUICK_ATTACK", 5 } }
  for _, r in ipairs(own) do rows[#rows + 1] = { r[2], r[1] } end
  return rows
end

-- Mewtwo, and its armored form.
local MEWTWO = {
  { "CONFUSION", 1, 1 },
  { "DISABLE", 1, 1 },
  { "SWIFT", 6, 6 },
  { "PSYBEAM", 12, 12 },
  { "AGILITY", 18, 18 },
  { "AMNESIA", 21, 21 },
  { "BARRIER", 24, 24 },
  { "SHADOW_BALL", 27, nil },
  { "FLASH_CANNON", nil, 27 },
  { "PSYCHIC_M", 30, 30 },
  { "POWER_GEM", 36, 36 },
  { "NASTY_PLOT", 40, 40 },
  { "AURA_SPHERE", 44, 44 },
  { "RECOVER", 48, 48 },
  { "PSYSTRIKE", 52, 52 },
}

M.LINES = {
  {
    species = { "LAPRAS" },
    rows = {
      { "WATER_GUN", 1 }, { "GROWL", 1 }, { "SING", 1 },
      { "ICE_SHARD", 4 }, { "BITE", 6 }, { "CONFUSE_RAY", 8 }, { "WATER_PULSE", 12 }, { "ICY_WIND", 16 },
      { "BODY_SLAM", 20 }, { "RAIN_DANCE", 24 }, { "PERISH_SONG", 28 }, { "ICE_BEAM", 32 }, { "SURF", 36 },
      { "DRAGON_PULSE", 40 }, { "THUNDERBOLT", 44 },
    },
  },
  {
    species = { "EEVEE" },
    rows = {
      { "TACKLE", 1 }, { "GROWL", 1 }, { "QUICK_ATTACK", 5 }, { "SWIFT", 9 }, { "BITE", 13 },
      { "DOUBLE_KICK", 17 }, { "TAKE_DOWN", 21 }, { "CHARM", 25 }, { "HEAL_BELL", 29 }, { "BATON_PASS", 33 },
      { "DOUBLE_EDGE", 37 },
    },
  },
  { species = { "JOLTEON" }, rows = eeveelution("THUNDERSHOCK", {
    { 9, "THUNDER_WAVE" }, { 13, "PIN_MISSILE" }, { 17, "DOUBLE_KICK" }, { 19, "SWIFT" }, { 21, "VOLT_SWITCH" },
    { 25, "AGILITY" }, { 29, "DISCHARGE" }, { 33, "LIGHT_SCREEN" }, { 37, "THUNDERBOLT" }, { 41, "SHADOW_BALL" },
    { 45, "THUNDER" },
  }) },
  { species = { "VAPOREON" }, rows = eeveelution("WATER_GUN", {
    { 9, "HAZE" }, { 13, "WATER_PULSE" }, { 17, "AURORA_BEAM" }, { 21, "BITE" }, { 25, "SCALD" },
    { 29, "RAIN_DANCE" }, { 33, "ICE_BEAM" }, { 37, "SURF" }, { 41, "TOXIC" }, { 45, "RECOVER" },
    { 49, "HYDRO_PUMP" },
  }) },
  { species = { "FLAREON" }, rows = eeveelution("EMBER", {
    { 9, "SMOKESCREEN" }, { 13, "FLAME_CHARGE" }, { 17, "BITE" }, { 21, "FIRE_FANG" }, { 25, "SCARY_FACE" },
    { 29, "CRUNCH" }, { 33, "WILL_O_WISP" }, { 37, "LAVA_PLUME" }, { 41, "SWORDS_DANCE" }, { 45, "FLARE_BLITZ" },
    { 50, "DOUBLE_EDGE" },
  }) },
  { species = { "ESPEON" }, rows = eeveelution("CONFUSION", {
    { 9, "SWIFT" }, { 13, "PSYBEAM" }, { 17, "HEALINGLIGHT" }, { 21, "LIGHT_SCREEN" }, { 25, "SHADOW_BALL" },
    { 29, "PSYCHIC_M" }, { 33, "REFLECT" }, { 37, "DAZZLINGLEAM" }, { 41, "CALM_MIND" }, { 45, "POWER_GEM" },
    { 50, "FUTURE_SIGHT" },
  }) },
  { species = { "UMBREON" }, rows = eeveelution("PURSUIT", {
    { 9, "CONFUSE_RAY" }, { 13, "SNARL" }, { 17, "FEINT_ATTACK" }, { 21, "SCREECH" }, { 25, "BITE" },
    { 29, "MEAN_LOOK" }, { 33, "DARK_PULSE" }, { 37, "FOUL_PLAY" }, { 41, "TOXIC" }, { 45, "HEALINGLIGHT" },
    { 49, "BATON_PASS" },
  }) },
  { species = { "LEAFEON" }, rows = eeveelution("RAZOR_LEAF", {
    { 9, "LEECH_SEED" }, { 13, "BITE" }, { 17, "GROWTH" }, { 21, "SEED_BOMB" }, { 25, "HEALINGLIGHT" },
    { 29, "X_SCISSOR" }, { 33, "SWORDS_DANCE" }, { 37, "LEAF_BLADE" }, { 41, "KNOCK_OFF" }, { 45, "DOUBLE_EDGE" },
    { 50, "POWER_WHIP" },
  }) },
  { species = { "GLACEON" }, rows = eeveelution("ICY_WIND", {
    { 9, "SWIFT" }, { 11, "ICE_SHARD" }, { 13, "BITE" }, { 17, "AURORA_BEAM" }, { 21, "HAIL" },
    { 25, "SHADOW_BALL" }, { 29, "MIRROR_COAT" }, { 33, "ICE_BEAM" }, { 37, "BARRIER" }, { 41, "CALM_MIND" },
    { 45, "BLIZZARD" },
  }) },
  { species = { "SYLVEON" }, rows = eeveelution("DISARM_VOICE", {
    { 9, "SWIFT" }, { 13, "SWEET_KISS" }, { 17, "DRAINING_KISS" }, { 21, "LIGHT_SCREEN" }, { 25, "SKILL_SWAP" },
    { 29, "DAZZLINGLEAM" }, { 33, "HEAL_BELL" }, { 37, "CALM_MIND" }, { 41, "SHADOW_BALL" }, { 45, "MOONBLAST" },
    { 50, "HYPER_VOICE" },
  }) },
  {
    species = { "PORYGON", "PORYGON2", "PORYGON_Z" },
    rows = {
      { "TACKLE", 1, 1, 1 },
      { "CONVERSION", 1, 1, 1 },
      { "DEFENSE_CURL", 4, 4, 4 },
      { "SWIFT", 8, 8, 8 },
      { "PSYBEAM", 12, 12, 12 },
      { "AGILITY", 16, 16, 16 },
      { "RECOVER", 20, 20, 20 },
      { "AURORA_BEAM", 24, 24, 24 },
      { "TRI_ATTACK", 28, 28, 28 },
      { "THUNDER_WAVE", 32, 32, 32 },
      { "NASTY_PLOT", 36, 36, 36 },
      { "THUNDERBOLT", 40, 40, 40 },
      { "ICE_BEAM", 44, 44, 44 },
      { "HYPER_BEAM", 48, 48, 48 },
    },
  },
  {
    species = { "OMANYTE", "OMASTAR" },
    rows = {
      { "WRAP", 1, 1 },
      { "DEFENSE_CURL", 1, 1 },
      { "WATER_GUN", 5, 5 },
      { "LEER", 9, 9 },
      { "MUD_SHOT", 13, 13 },
      { "BUBBLE_BEAM", 17, 17 },
      { "ANCIENTPOWER", 21, 21 },
      { "PROTECT", 25, 25 },
      { "SPIKES", 29, 29 },
      { "SURF", 33, 33 },
      { "POWER_GEM", 37, 37 },
      { "SHELL_SMASH", 41, 41 },
      { "HYDRO_PUMP", 45, 45 },
      { "ICE_BEAM", 50, 50 },
    },
  },
  {
    species = { "KABUTO", "KABUTOPS" },
    rows = {
      { "SCRATCH", 1, 1 },
      { "DEFENSE_CURL", 1, 1 },
      { "AQUA_JET", 5, 5 },
      { "MUD_SLAP", 9, 9 },
      { "ROCK_THROW", 13, 13 },
      { "LEER", 17, 17 },
      { "ROCK_SLIDE", 21, 21 },
      { "SLASH", 25, 25 },
      { "WATERFALL", 29, 29 },
      { "KNOCK_OFF", 33, 33 },
      { "SWORDS_DANCE", 37, 37 },
      { "LIQUIDATION", 41, 41 },
      { "STONE_EDGE", 45, 45 },
      { "X_SCISSOR", 50, 50 },
    },
  },
  {
    species = { "AERODACTYL" },
    rows = {
      { "WING_ATTACK", 1 }, { "SCARY_FACE", 1 },
      { "SUPERSONIC", 5 }, { "ROAR", 9 }, { "ROCK_THROW", 13 }, { "BITE", 17 }, { "AGILITY", 21 },
      { "ROCK_SLIDE", 25 }, { "CRUNCH", 29 }, { "IRON_HEAD", 33 }, { "TAKE_DOWN", 37 }, { "FIRE_FANG", 41 },
      { "STONE_EDGE", 45 }, { "BRAVE_BIRD", 50 }, { "EARTHQUAKE", 55 },
    },
  },
  {
    species = { "ARTICUNO" },
    rows = {
      { "GUST", 1 }, { "ICY_WIND", 1 },
      { "ICE_SHARD", 5 }, { "SAFEGUARD", 10 }, { "AGILITY", 15 }, { "ANCIENTPOWER", 20 }, { "REFLECT", 25 },
      { "AIR_SLASH", 28 }, { "EXTRASENSORY", 32 }, { "ICE_BEAM", 35 }, { "HAIL", 40 }, { "BLIZZARD", 45 },
      { "ROOST", 50 }, { "HURRICANE", 55 },
    },
  },
  {
    species = { "ZAPDOS" },
    rows = {
      { "PECK", 1 }, { "THUNDERSHOCK", 1 },
      { "THUNDER_WAVE", 5 }, { "PROTECT", 10 }, { "AGILITY", 15 }, { "ANCIENTPOWER", 20 }, { "VOLT_SWITCH", 25 },
      { "DISCHARGE", 30 }, { "AIR_SLASH", 33 }, { "LIGHT_SCREEN", 35 }, { "THUNDERBOLT", 40 }, { "ROOST", 45 },
      { "HURRICANE", 50 }, { "THUNDER", 55 },
    },
  },
  {
    species = { "MOLTRES" },
    rows = {
      { "WING_ATTACK", 1 }, { "EMBER", 1 },
      { "FIRE_SPIN", 5 }, { "SAFEGUARD", 10 }, { "AGILITY", 15 }, { "ANCIENTPOWER", 20 }, { "LAVA_PLUME", 25 },
      { "AIR_SLASH", 30 }, { "WILL_O_WISP", 33 }, { "SUNNY_DAY", 36 }, { "FLAMETHROWER", 40 }, { "ROOST", 45 },
      { "HURRICANE", 50 }, { "FIRE_BLAST", 55 },
    },
  },
  { species = { "MEWTWO" }, rows = (function()
    local out = {}
    for _, r in ipairs(MEWTWO) do if r[2] then out[#out + 1] = { r[1], r[2] } end end
    return out
  end)() },
  {
    -- Sketch at 1 stays (the ROM's).
    species = { "MEW" },
    rows = {
      { "TACKLE", 1 }, { "TRANSFORM", 1 }, { "SKETCH", 1 },
      { "CONFUSION", 5 }, { "METRONOME", 10 }, { "SWIFT", 15 }, { "HEADBUTT", 20 }, { "BARRIER", 25 },
      { "AMNESIA", 28 }, { "PSYBEAM", 30 }, { "ANCIENTPOWER", 35 }, { "NASTY_PLOT", 40 }, { "AURA_SPHERE", 45 },
      { "SHADOW_BALL", 50 }, { "PSYCHIC_M", 55 },
    },
  },
  {
    -- Tyrogue becomes one of the three at 20.
    species = { "TYROGUE", "HITMONCHAN", "HITMONLEE", "HITMONTOP" },
    rows = {
      { "TACKLE", 1, 1, 1, 1 },
      { "FORESIGHT", 1, 1, 1, 1 },
      { "MACH_PUNCH", nil, 1, nil, nil },
      { "DOUBLE_KICK", nil, nil, 1, nil },
      { "QUICK_ATTACK", nil, nil, nil, 1 },
      { "FOCUS_ENERGY", 5, 5, 5, 5 },
      { "BULLET_PUNCH", nil, 9, nil, nil },
      { "LOW_KICK", nil, nil, 9, nil },
      { "DOUBLE_KICK", nil, nil, nil, 9 },
      { "AGILITY", nil, 13, 13, nil },
      { "RAPID_SPIN", nil, nil, nil, 13 },
      { "PROTECT", nil, 17, nil, 41 },
      { "STOMP", nil, nil, 17, nil },
      { "PURSUIT", nil, nil, nil, 17 },
      { "DRAIN_PUNCH", nil, 21, nil, nil },
      { "ROCK_SMASH", nil, nil, 21, 21 },
      { "COUNTER", nil, 25, nil, 25 },
      { "BULK_UP", nil, 29, 25, 29 },
      { "KNOCK_OFF", nil, nil, 29, nil },
      { "THUNDERPUNCH", nil, 33, nil, nil },
      { "ENDURE", nil, nil, 33, nil },
      { "GYRO_BALL", nil, nil, nil, 33 },
      { "ICE_PUNCH", nil, 37, nil, nil },
      { "REVERSAL", nil, nil, 37, 50 },
      { "SUCKER_PUNCH", nil, nil, 41, 37 },
      { "FIRE_PUNCH", nil, 41, nil, nil },
      { "HI_JUMP_KICK", nil, nil, 45, nil },
      { "CLOSE_COMBAT", nil, 45, 50, 45 },
      { "DYNAMICPUNCH", nil, 50, nil, nil },
    },
  },
  {
    species = { "RAIKOU" },
    rows = {
      { "LEER", 1 }, { "THUNDERSHOCK", 1 },
      { "ROAR", 5 }, { "QUICK_ATTACK", 10 }, { "BITE", 15 }, { "SPARK", 20 }, { "VOLT_SWITCH", 25 },
      { "REFLECT", 30 }, { "EXTRASENSORY", 34 }, { "CALM_MIND", 38 }, { "THUNDERBOLT", 42 }, { "CRUNCH", 47 },
      { "AURA_SPHERE", 52 }, { "THUNDER", 57 },
    },
  },
  {
    species = { "ENTEI" },
    rows = {
      { "LEER", 1 }, { "EMBER", 1 },
      { "ROAR", 5 }, { "BITE", 10 }, { "FLAME_CHARGE", 15 }, { "STOMP", 20 }, { "FIRE_SPIN", 22 },
      { "FIRE_FANG", 25 }, { "CRUNCH", 30 }, { "IRON_HEAD", 35 }, { "EXTREMESPEED", 40 }, { "SACRED_FIRE", 45 },
      { "EARTHQUAKE", 50 }, { "FLARE_BLITZ", 55 },
    },
  },
  {
    species = { "SUICUNE" },
    rows = {
      { "LEER", 1 }, { "WATER_GUN", 1 },
      { "GUST", 5 }, { "BITE", 10 }, { "BUBBLE_BEAM", 15 }, { "RAIN_DANCE", 20 }, { "AURORA_BEAM", 25 },
      { "SCALD", 30 }, { "MIRROR_COAT", 33 }, { "EXTRASENSORY", 36 }, { "CALM_MIND", 40 }, { "SURF", 45 },
      { "ICE_BEAM", 50 }, { "HYDRO_PUMP", 55 },
    },
  },
  {
    species = { "LUGIA" },
    rows = {
      { "ROAR", 1 }, { "GUST", 1 },
      { "WATER_GUN", 6 }, { "DRAGONBREATH", 12 }, { "SAFEGUARD", 18 }, { "EXTRASENSORY", 24 }, { "RAIN_DANCE", 30 },
      { "SURF", 35 }, { "DRAGON_PULSE", 38 }, { "REFLECT", 40 }, { "AEROBLAST", 45 }, { "CALM_MIND", 50 },
      { "RECOVER", 55 }, { "HYDRO_PUMP", 60 },
    },
  },
  {
    species = { "HO_OH" },
    rows = {
      { "ROAR", 1 }, { "PECK", 1 },
      { "EMBER", 6 }, { "FLAME_CHARGE", 12 }, { "WING_ATTACK", 18 }, { "SAFEGUARD", 22 }, { "EXTRASENSORY", 26 },
      { "SUNNY_DAY", 30 }, { "DRILL_PECK", 33 }, { "ANCIENTPOWER", 35 }, { "RECOVER", 40 }, { "SACRED_FIRE", 45 },
      { "EARTHQUAKE", 50 }, { "BRAVE_BIRD", 55 },
    },
  },
  {
    species = { "CELEBI" },
    rows = {
      { "LEECH_SEED", 1 }, { "CONFUSION", 1 }, { "RECOVER", 1 },
      { "MEGA_DRAIN", 6 }, { "SAFEGUARD", 12 }, { "HEAL_BELL", 14 }, { "LIGHT_SCREEN", 16 }, { "GIGA_DRAIN", 20 },
      { "ANCIENTPOWER", 26 }, { "BATON_PASS", 32 }, { "DAZZLINGLEAM", 36 }, { "NASTY_PLOT", 40 },
      { "ENERGY_BALL", 44 }, { "PSYCHIC_M", 48 }, { "MOONBLAST", 52 },
    },
  },
  {
    -- Bonsly evolves knowing Rock Throw (8).
    species = { "BONSLY", "SUDOWOODO" },
    rows = {
      { "TACKLE", 1, 1 },
      { "CHARM", 1, nil },
      { "LOW_KICK", 5, 5 },
      { "ROCK_THROW", 8, 8 },
      { "FEINT_ATTACK", 12, 12 },
      { "PROTECT", 16, 16 },
      { "ROCK_SLIDE", 20, 20 },
      { "COUNTER", 24, 24 },
      { "SUCKER_PUNCH", 28, 28 },
      { "DRAIN_PUNCH", 32, 32 },
      { "SCREECH", 36, 36 },
      { "IRON_HEAD", 40, 40 },
      { "STONE_EDGE", 45, 45 },
      { "DOUBLE_EDGE", 50, 50 },
    },
  },
}

M.FORMS = {
  ["MEWTWO/MEWTWO_ARMORED_FORM"] = stage(MEWTWO, 2),
  ["ARTICUNO/GALARIAN_FORM"] = {
    { 1, "GUST" }, { 1, "CONFUSION" }, { 5, "PSYBEAM" }, { 10, "HYPNOSIS" }, { 15, "AGILITY" },
    { 20, "ANCIENTPOWER" }, { 25, "REFLECT" }, { 28, "AIR_SLASH" }, { 32, "EXTRASENSORY" }, { 36, "SHADOW_BALL" },
    { 40, "PSYCHIC_M" }, { 45, "DREAM_EATER" }, { 50, "RECOVER" }, { 55, "HURRICANE" },
  },
  ["ZAPDOS/GALARIAN_FORM"] = {
    { 1, "PECK" }, { 1, "ROCK_SMASH" }, { 5, "FOCUS_ENERGY" }, { 10, "PROTECT" }, { 15, "AERIAL_ACE" },
    { 20, "COUNTER" }, { 22, "DOUBLE_KICK" }, { 25, "DRILL_PECK" }, { 30, "BULK_UP" }, { 35, "U_TURN" },
    { 40, "KNOCK_OFF" }, { 45, "CLOSE_COMBAT" }, { 50, "BRAVE_BIRD" }, { 55, "HI_JUMP_KICK" },
  },
  ["MOLTRES/GALARIAN_FORM"] = {
    { 1, "GUST" }, { 1, "LEER" }, { 5, "SNARL" }, { 10, "SAFEGUARD" }, { 15, "AGILITY" },
    { 20, "ANCIENTPOWER" }, { 25, "HEX" }, { 30, "AIR_SLASH" }, { 33, "MEAN_LOOK" }, { 36, "SHADOW_BALL" },
    { 40, "NASTY_PLOT" }, { 45, "DARK_PULSE" }, { 50, "HURRICANE" }, { 55, "PAIN_SPLIT" },
  },
}

return M
