-- The tactics list's test teams (docs/dev/boss-sets-plan.md, "The tactics
-- list"): tools/boss_report.sh --probe tools/boss_tactics.lua --diff hard
-- fights each as Clair's first team (five ROM rows, seven badges: no early
-- cap) and tools/boss_report.py --tactics prints, per tactic move, how often
-- the AI picks it, how often it fails, the AI's HP when it does and how
-- often the player was boosted.  Not the game's teams: probes only.
--
-- NEW_MOVES and the two ARCHETYPES teams are the boss-sets touch-up's PR 2
-- (docs/dev/boss-sets-touchup-plan.md, decisions 7 and 9): the four new
-- moves the AI had never been measured on (Foul Play, Draco Meteor,
-- Phantom Force with its Power Herb, Triple Axel) and the jobs the new
-- moves open (the weakening attacker, the spreader, the Foul Play wall,
-- the revenge killer, the multi-hit breaker, the one-shot nuke).
local function team(rows)
  rows.badges = 7
  return { host = "CLAIR1", badges = 7, team = rows }
end

-- A probe team fought once per Pokemon, each time with that one leading
-- (NAME_1 .. NAME_5): the AI wins the probes with its first Pokemon or two,
-- so the last rows of a single order never reach the field.
local function rotations(out, name, rows)
  for lead = 1, #rows do
    local order = {}
    for i = 0, #rows - 1 do order[#order + 1] = rows[(lead - 1 + i) % #rows + 1] end
    out[name .. "_" .. lead] = team(order)
  end
end

local probes = {
  HAZARDS_SCREENS = team({
    { "SKARMORY", item = "ROCKY_HELMET", ability = "STURDY", nature = "IMPISH",
      moves = { "SPIKES", "ROAR", "DRILL_PECK", "ROOST" } },
    { "QWILFISH", item = "FOCUS_SASH", ability = "INTIMIDATE", nature = "JOLLY",
      moves = { "TOXIC_SPIKES", "WATERFALL", "POISON_JAB", "EXPLOSION" } },
    { "XATU", item = "LIGHT_CLAY", ability = "MAGIC_BOUNCE", nature = "CALM",
      moves = { "REFLECT", "LIGHT_SCREEN", "PSYCHIC_M", "U_TURN" } },
    { "MAGNETON", item = "CHOICE_SPECS", ability = "ANALYTIC", nature = "MODEST",
      moves = { "THUNDERBOLT", "FLASH_CANNON", "VOLT_SWITCH", "HIDDEN_POWER" } },
    { "GENGAR", item = "LIFE_ORB", ability = "CURSED_BODY", nature = "TIMID",
      moves = { "SHADOW_BALL", "SLUDGE_BOMB", "DESTINY_BOND", "SUBSTITUTE" } },
  }),
  WEATHER = team({
    { "POLITOED", item = "DAMP_ROCK", ability = "DAMP", nature = "BOLD",
      moves = { "RAIN_DANCE", "SURF", "ENCORE", "PERISH_SONG" } },
    { "KINGDRA", item = "LIFE_ORB", ability = "SWIFT_SWIM", nature = "MODEST",
      moves = { "SURF", "DRAGON_PULSE", "ICE_BEAM", "FOCUS_ENERGY" } },
    { "NINETALES", item = "HEAT_ROCK", ability = "FLASH_FIRE", nature = "TIMID",
      moves = { "SUNNY_DAY", "FLAMETHROWER", "SOLAR_BEAM", "WILL_O_WISP" } },
    { "VENUSAUR", item = "BLACK_SLUDGE", ability = "CHLOROPHYLL", nature = "MODEST",
      moves = { "SOLAR_BEAM", "SLUDGE_BOMB", "LEECH_SEED", "SLEEP_POWDER" } },
    { "TYRANITAR", item = "SMOOTH_ROCK", ability = "SAND_STREAM", nature = "ADAMANT",
      moves = { "SANDSTORM", "STONE_EDGE", "CRUNCH", "DRAGON_DANCE" } },
  }),
  SETUP_PRIORITY = team({
    { "SCIZOR", item = "LIFE_ORB", ability = "TECHNICIAN", nature = "ADAMANT",
      moves = { "SWORDS_DANCE", "BULLET_PUNCH", "X_SCISSOR", "U_TURN" } },
    { "CLOYSTER", item = "FOCUS_SASH", ability = "SKILL_LINK", nature = "ADAMANT",
      moves = { "SHELL_SMASH", "ICICLE_SPEAR", "ROCK_BLAST", "ICE_SHARD" } },
    { "AZUMARILL", item = "SITRUS_BERRY", ability = "HUGE_POWER", nature = "ADAMANT",
      moves = { "BELLY_DRUM", "AQUA_JET", "WATERFALL", "PLAY_ROUGH" } },
    { "ALAKAZAM", item = "WEAK_POLICY", ability = "MAGIC_GUARD", nature = "TIMID",
      moves = { "CALM_MIND", "PSYCHIC_M", "SHADOW_BALL", "COUNTER" } },
    { "DRAGONITE", item = "LEFTOVERS", ability = "MULTISCALE", nature = "ADAMANT",
      moves = { "DRAGON_DANCE", "EXTREMESPEED", "OUTRAGE", "EARTHQUAKE" } },
  }),
  STALL_TRAPS = team({
    { "UMBREON", item = "LEFTOVERS", ability = "SYNCHRONIZE", nature = "CALM",
      moves = { "TOXIC", "PROTECT", "CONFUSE_RAY", "FEINT_ATTACK" } },
    { "SNORLAX", item = "CHESTO_BERRY", ability = "THICK_FAT", nature = "CAREFUL",
      moves = { "CURSE", "REST", "SLEEP_TALK", "BODY_SLAM" } },
    { "SLOWBRO", item = "LEFTOVERS", ability = "REGENERATOR", nature = "RELAXED",
      moves = { "TRICK_ROOM", "SURF", "PSYCHIC_M", "REST" } },
    { "MR__MIME", item = "LEFTOVERS", ability = "FILTER", nature = "TIMID",
      moves = { "MIRROR_COAT", "DISABLE", "PSYCHIC_M", "DAZZLINGLEAM" } },
    { "WEEZING", item = "BLACK_SLUDGE", ability = "LEVITATE", nature = "BOLD",
      moves = { "HAZE", "WILL_O_WISP", "SLUDGE_BOMB", "PAIN_SPLIT" } },
  }),
}

-- The four new moves, each where a boss would carry it.
rotations(probes, "NEW_MOVES", {
    -- The Foul Play wall: a poor Attack that hits with the player's.
    { "UMBREON", item = "LEFTOVERS", ability = "SYNCHRONIZE", nature = "CALM",
      moves = { "FOUL_PLAY", "TOXIC", "PROTECT", "MOONLIGHT" } },
    -- The one-shot nuke: Draco Meteor beside a Dragon move that does not
    -- drop (does the AI switch to it once its Sp. Atk has fallen?).
    { "KINGDRA", item = "LIFE_ORB", ability = "SWIFT_SWIM", nature = "MODEST",
      moves = { "DRACO_METEOR", "DRAGON_PULSE", "SURF", "ICE_BEAM" } },
    -- Phantom Force with its Power Herb (BossSets.TWO_TURN): one free
    -- strike, then a two-turn move like Fly.
    { "MAROWAK", form = "ALOLAN_FORM", item = "POWER_HERB", ability = "ROCK_HEAD", nature = "ADAMANT",
      moves = { "PHANTOM_FORCE", "FLARE_BLITZ", "EARTHQUAKE", "SWORDS_DANCE" } },
    -- Triple Axel beside a one-hit Ice move and a priority one.
    { "WEAVILE", item = "LIFE_ORB", ability = "PRESSURE", nature = "JOLLY",
      moves = { "TRIPLE_AXEL", "NIGHT_SLASH", "ICE_SHARD", "SWORDS_DANCE" } },
    -- A special Dragon whose Draco Meteor is its only Dragon move.
    { "DRAGONITE", item = "LEFTOVERS", ability = "MULTISCALE", nature = "MODEST",
      moves = { "DRACO_METEOR", "FLAMETHROWER", "THUNDERBOLT", "ROOST" } },
})
-- Decision 9's archetypes, part one: the weakening attackers and the
-- spreaders that still attack.
rotations(probes, "ARCHETYPES_A", {
    { "HOUNDOOM", item = "LIFE_ORB", ability = "FLASH_FIRE", nature = "TIMID",
      moves = { "SNARL", "FLAMETHROWER", "SLUDGE_BOMB", "WILL_O_WISP" } },
    { "YANMEGA", item = "WISE_GLASSES", ability = "SPEED_BOOST", nature = "MODEST",
      moves = { "STRUGGLE_BUG", "AIR_SLASH", "SHADOW_BALL", "PROTECT" } },
    { "QUAGSIRE", item = "LEFTOVERS", ability = "UNAWARE", nature = "BOLD",
      moves = { "MUD_SHOT", "SCALD", "TOXIC", "RECOVER" } },
    { "MAGNETON", item = "LEFTOVERS", ability = "STURDY", nature = "MODEST",
      moves = { "DISCHARGE", "FLASH_CANNON", "TRI_ATTACK", "PROTECT" } },
    { "MAGMORTAR", item = "EXPERT_BELT", ability = "FLAME_BODY", nature = "MODEST",
      moves = { "LAVA_PLUME", "THUNDERBOLT", "FOCUS_BLAST", "VACUUM_WAVE" } },
})
-- Part two: the revenge killers, the multi-hit breakers, a second Foul
-- Play wall.
rotations(probes, "ARCHETYPES_B", {
    { "PERSIAN", form = "ALOLAN_FORM", item = "LEFTOVERS", ability = "TECHNICIAN", nature = "TIMID",
      moves = { "FOUL_PLAY", "DARK_PULSE", "HYPNOSIS", "U_TURN" } },
    { "ARIADOS", item = "FOCUS_SASH", ability = "SNIPER", nature = "ADAMANT",
      moves = { "SHADOW_SNEAK", "POISON_JAB", "X_SCISSOR", "TOXIC" } },
    { "DRAGONITE", item = "LUM_BERRY", ability = "MULTISCALE", nature = "ADAMANT",
      moves = { "DUAL_CHOP", "FIRE_PUNCH", "EARTHQUAKE", "DRAGON_DANCE" } },
    { "CLOYSTER", item = "FOCUS_SASH", ability = "SKILL_LINK", nature = "ADAMANT",
      moves = { "SHELL_SMASH", "TRIPLE_AXEL", "ROCK_BLAST", "ICE_SHARD" } },
    { "MISMAGIUS", item = "LIFE_ORB", ability = "LEVITATE", nature = "TIMID",
      moves = { "SHADOW_BALL", "SHADOW_SNEAK", "DAZZLINGLEAM", "THUNDERBOLT" } },
})

return probes
