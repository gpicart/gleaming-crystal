-- MOVESETS GLEAMING's lists for batches C and D of the learnset audit
-- (docs/dev/learnset-audit-plan.md), written as one: the lines first met in
-- Johto from the Lake of Rage to the League, and the gift and Safari lines.
-- One of the data files of Learnsets.lua, in its format, written as batch
-- A's (learnsets/BatchA.lua).
-- Wynaut and Wobbuffet keep the ROM's lists (Counter and Mirror Coat are
-- all they do).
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

local PONYTA_GALAR = {
  { "TACKLE", 1, 1 },
  { "GROWL", 1, 1 },
  { "LEER", 4, 4 },
  { "CONFUSION", 8, 8 },
  { "PIXIE_SLAP", 12, 12 },
  { "STOMP", 16, 16 },
  { "PSYCHO_CUT", 20, 20 },
  { "DOUBLE_KICK", 24, 24 },
  { "HEALINGLIGHT", 28, 28 },
  { "AGILITY", 32, 32 },
  { "PLAY_ROUGH", 36, 36 },
  { "ZEN_HEADBUTT", 40, 40 },
  { "SPIRIT_BREAK", 45, 45 },
  { "EXTREMESPEED", 50, 50 },
  { "MEGAHORN", 55, 55 },
}

local DIGLETT_ALOLA = {
  { "METAL_CLAW", 1, 1 },
  { "MUD_SLAP", 1, 1 },
  { "GROWL", 4, 4 },
  { "ASTONISH", 7, 7 },
  { "BULLDOZE", 10, 10 },
  { "AGILITY", 14, 14 },
  { "SUCKER_PUNCH", 20, 20 },
  { "IRON_HEAD", 24, 24 },
  { "DIG", 28, 28 },
  { "SANDSTORM", 32, 32 },
  { "ROCK_SLIDE", 36, 36 },
  { "NIGHT_SLASH", 40, 40 },
  { "EARTHQUAKE", 45, 45 },
  { "STONE_EDGE", 50, 50 },
}

M.LINES = {
  {
    -- Primeape evolves knowing Outrage (45).
    species = { "MANKEY", "PRIMEAPE", "ANNIHILAPE" },
    rows = {
      { "SCRATCH", 1, 1, 1 },
      { "LEER", 1, 1, 1 },
      { "LOW_KICK", 1, 1, 1 },
      { "SHADOW_CLAW", nil, nil, 1 },
      { "FOCUS_ENERGY", 4, 4, 4 },
      { "KARATE_CHOP", 8, 8, 8 },
      { "FURY_STRIKES", 12, 12, 12 },
      { "SEISMIC_TOSS", 15, 15, 15 },
      { "SCREECH", 19, 19, 19 },
      { "ROCK_SMASH", 22, 22, 22 },
      { "BULK_UP", 26, 26, 26 },
      { "KNOCK_OFF", 30, 30, 30 },
      { "U_TURN", 34, 34, 34 },
      { "ROCK_SLIDE", 38, 38, 38 },
      { "PHANTOM_FORCE", nil, nil, 41 },
      { "OUTRAGE", 45, 45, 45 },
      { "CLOSE_COMBAT", 50, 50, 50 },
    },
  },
  {
    species = { "PONYTA", "RAPIDASH" },
    rows = {
      { "TACKLE", 1, 1 },
      { "GROWL", 1, 1 },
      { "LEER", 4, 4 },
      { "EMBER", 8, 8 },
      { "FLAME_CHARGE", 12, 12 },
      { "STOMP", 16, 16 },
      { "FIRE_FANG", 20, 20 },
      { "DOUBLE_KICK", 24, 24 },
      { "TAKE_DOWN", 28, 28 },
      { "AGILITY", 32, 32 },
      { "PLAY_ROUGH", 36, 36 },
      { "POISON_JAB", 40, 40 },
      { "FLARE_BLITZ", 45, 45 },
      { "EXTREMESPEED", 50, 50 },
      { "MEGAHORN", 55, 55 },
    },
  },
  {
    species = { "DODUO", "DODRIO" },
    rows = {
      { "PECK", 1, 1 },
      { "GROWL", 1, 1 },
      { "QUICK_ATTACK", 5, 5 },
      { "FURY_STRIKES", 9, 9 },
      { "AERIAL_ACE", 13, 13 },
      { "DOUBLE_KICK", 17, 17 },
      { "AGILITY", 21, 21 },
      { "TAKE_DOWN", 25, 25 },
      { "DRILL_PECK", 29, 29 },
      { "BULLDOZE", 33, 33 },
      { "SWORDS_DANCE", 37, 37 },
      { "STEEL_WING", 41, 41 },
      { "BRAVE_BIRD", 45, 45 },
      { "DOUBLE_EDGE", 50, 50 },
    },
  },
  {
    -- Lickitung evolves knowing Rollout (17).
    species = { "LICKITUNG", "LICKILICKY" },
    rows = {
      { "LICK", 1, 1 },
      { "TACKLE", 1, 1 },
      { "SUPERSONIC", 5, 5 },
      { "DEFENSE_CURL", 9, 9 },
      { "KNOCK_OFF", 13, 13 },
      { "ROLLOUT", 17, 17 },
      { "STOMP", 21, 21 },
      { "DISABLE", 25, 25 },
      { "BODY_SLAM", 29, 29 },
      { "AMNESIA", 33, 33 },
      { "SCREECH", 37, 37 },
      { "TOXIC", 41, 41 },
      { "POWER_WHIP", 45, 45 },
      { "REST", 49, 49 },
      { "SLEEP_TALK", 53, 53 },
    },
  },
  {
    species = { "RHYHORN", "RHYDON", "RHYPERIOR" },
    rows = {
      { "TACKLE", 1, 1, 1 },
      { "MUD_SLAP", 1, 1, 1 },
      { "LEER", 1, 1, 1 },
      { "IRON_HEAD", nil, nil, 1 },
      { "HORN_ATTACK", 4, 4, 4 },
      { "ROCK_THROW", 8, 8, 8 },
      { "SCARY_FACE", 12, 12, 12 },
      { "BULLDOZE", 16, 16, 16 },
      { "ROCK_SLIDE", 20, 20, 20 },
      { "TAKE_DOWN", 24, 24, 24 },
      { "DIG", 28, 28, 28 },
      { "ROCK_BLAST", 32, 32, 32 },
      { "POISON_JAB", 36, 36, 36 },
      { "CRUNCH", 40, 40, 40 },
      { "EARTHQUAKE", 45, 45, 45 },
      { "STONE_EDGE", 50, 50, 50 },
      { "MEGAHORN", 55, 55, 55 },
      { "DOUBLE_EDGE", 60, 60, 60 },
    },
  },
  {
    -- Tangela evolves knowing Ancient Power (24).
    species = { "TANGELA", "TANGROWTH" },
    rows = {
      { "WRAP", 1, 1 },
      { "SLEEP_POWDER", 4, 4 },
      { "VINE_WHIP", 7, 7 },
      { "ABSORB", 10, 10 },
      { "POISONPOWDER", 14, 14 },
      { "MEGA_DRAIN", 17, 17 },
      { "KNOCK_OFF", 20, 20 },
      { "ANCIENTPOWER", 24, 24 },
      { "STUN_SPORE", 28, 28 },
      { "GIGA_DRAIN", 32, 32 },
      { "LEECH_SEED", 36, 36 },
      { "ENERGY_BALL", 40, 40 },
      { "SLUDGE_BOMB", 44, 44 },
      { "POWER_WHIP", 48, 48 },
      { "HEALINGLIGHT", 52, 52 },
    },
  },
  {
    species = { "DRATINI", "DRAGONAIR", "DRAGONITE" },
    rows = {
      { "WRAP", 1, 1, 1 },
      { "LEER", 1, 1, 1 },
      { "WING_ATTACK", nil, nil, 1 },
      { "FIRE_PUNCH", nil, nil, 1 },
      { "THUNDER_WAVE", 5, 5, 5 },
      { "DRAGON_RAGE", 9, 9, 9 },
      { "DUAL_CHOP", 13, 13, 13 },
      { "AQUA_JET", 17, 17, 17 },
      { "HEADBUTT", 21, 21, 21 },
      { "AGILITY", 25, 25, 25 },
      { "DRAGON_CLAW", 29, 29, 29 },
      { "AQUA_TAIL", 33, 33, 33 },
      { "DRAGON_DANCE", 37, 37, 37 },
      { "EXTREMESPEED", 41, 41, 41 },
      { "OUTRAGE", 45, 45, 45 },
      { "EARTHQUAKE", 50, 50, 50 },
    },
  },
  {
    species = { "SMOOCHUM", "JYNX" },
    rows = {
      { "LICK", 1, 1 },
      { "SWEET_KISS", 1, 1 },
      { "CONFUSION", 4, 4 },
      { "SING", 8, 8 },
      { "ICY_WIND", 12, 12 },
      { "PSYBEAM", 16, 16 },
      { "DRAINING_KISS", 20, 20 },
      { "ICE_PUNCH", 24, 24 },
      { "AURORA_BEAM", 28, 28 },
      { "MEAN_LOOK", 32, 32 },
      { "PSYCHIC_M", 36, 36 },
      { "NASTY_PLOT", 40, 40 },
      { "ICE_BEAM", 44, 44 },
      { "FOCUS_BLAST", 48, 48 },
    },
  },
  {
    species = { "DIGLETT", "DUGTRIO" },
    rows = {
      { "SCRATCH", 1, 1 },
      { "MUD_SLAP", 1, 1 },
      { "GROWL", 4, 4 },
      { "ASTONISH", 7, 7 },
      { "BULLDOZE", 10, 10 },
      { "AGILITY", 14, 14 },
      { "SUCKER_PUNCH", 20, 20 },
      { "SLASH", 24, 24 },
      { "DIG", 28, 28 },
      { "SANDSTORM", 32, 32 },
      { "ROCK_SLIDE", 36, 36 },
      { "NIGHT_SLASH", 40, 40 },
      { "EARTHQUAKE", 45, 45 },
      { "STONE_EDGE", 50, 50 },
    },
  },
  {
    species = { "KANGASKHAN" },
    rows = {
      { "TACKLE", 1 },
      { "LEER", 1 },
      { "GROWL", 4 },
      { "BITE", 8 },
      { "STOMP", 12 },
      { "FOCUS_ENERGY", 16 },
      { "HEADBUTT", 20 },
      { "SUCKER_PUNCH", 24 },
      { "DIZZY_PUNCH", 28 },
      { "CRUNCH", 32 },
      { "BODY_SLAM", 36 },
      { "ENDURE", 40 },
      { "DOUBLE_EDGE", 45 },
      { "OUTRAGE", 50 },
      { "EARTHQUAKE", 55 },
    },
  },
  {
    species = { "CLEFFA", "CLEFAIRY", "CLEFABLE" },
    rows = {
      { "TACKLE", 1, 1, 1 },
      { "GROWL", 1, 1, 1 },
      { "SING", 4, 4, 4 },
      { "DISARM_VOICE", 7, 7, 7 },
      { "ENCORE", 10, 10, 10 },
      { "SWEET_KISS", 13, 13, 13 },
      { "METRONOME", 16, 16, 16 },
      { "DRAINING_KISS", 19, 19, 19 },
      { "REFLECT", 22, 22, 22 },
      { "HEALINGLIGHT", 25, 25, 25 },
      { "DAZZLINGLEAM", 28, 28, 28 },
      { "CALM_MIND", 32, 32, 32 },
      { "FLAMETHROWER", 36, 36, 36 },
      { "MOONBLAST", 40, 40, 40 },
      { "HEAL_BELL", 44, 44, 44 },
    },
  },
  {
    species = { "TOGEPI", "TOGETIC", "TOGEKISS" },
    rows = {
      { "GROWL", 1, 1, 1 },
      { "CHARM", 1, 1, 1 },
      { "DISARM_VOICE", 4, 4, 4 },
      { "METRONOME", 8, 8, 8 },
      { "SWEET_KISS", 12, 12, 12 },
      { "ENCORE", 16, 16, 16 },
      { "ANCIENTPOWER", 20, 20, 20 },
      { "AIR_SLASH", 24, 24, 24 },
      { "DAZZLINGLEAM", 28, 28, 28 },
      { "FRESH_SNACK", 32, 32, 32 },
      { "EXTRASENSORY", 36, 36, 36 },
      { "AURA_SPHERE", 40, 40, 40 },
      { "MOONBLAST", 44, 44, 44 },
      { "NASTY_PLOT", 48, 48, 48 },
    },
  },
  {
    -- Soft-Boiled (Fresh Snack) comes last (52).
    species = { "HAPPINY", "CHANSEY", "BLISSEY" },
    rows = {
      { "TACKLE", 1, 1, 1 },
      { "DEFENSE_CURL", 1, 1, 1 },
      { "GROWL", 4, 4, 4 },
      { "SWEET_KISS", 8, 8, 8 },
      { "ROLLOUT", 12, 12, 12 },
      { "DISARM_VOICE", 16, 16, 16 },
      { "SING", 20, 20, 20 },
      { "LIGHT_SCREEN", 24, 24, 24 },
      { "SWIFT", 28, 28, 28 },
      { "HEAL_BELL", 32, 32, 32 },
      { "TRI_ATTACK", 36, 36, 36 },
      { "THUNDER_WAVE", 40, 40, 40 },
      { "HYPER_VOICE", 44, 44, 44 },
      { "TOXIC", 48, 48, 48 },
      { "FRESH_SNACK", 52, 52, 52 },
    },
  },
}

M.FORMS = {
  ["PONYTA/GALARIAN_FORM"] = stage(PONYTA_GALAR, 1),
  ["RAPIDASH/GALARIAN_FORM"] = stage(PONYTA_GALAR, 2),
  ["DIGLETT/ALOLAN_FORM"] = stage(DIGLETT_ALOLA, 1),
  ["DUGTRIO/ALOLAN_FORM"] = stage(DIGLETT_ALOLA, 2),
}

return M
