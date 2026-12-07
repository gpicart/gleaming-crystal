-- Prof. Elm's one battle in his lab, from Falkner's badge on (boss-sets
-- plan, PR 1).  Polished picks the team by the player's badges (PROF_ELM1
-- below two, 2 below four, 3 below eight, 4 from eight) and its levels
-- follow the badges; `badges` is the fewest each team meets.  The format is
-- BossSets.lua's.  The three starters are his: each team carries the line
-- of all three.  The first three teams' sixth slot (`add`, Hard from one
-- badge, Ultra always) is Togepi's line: the Egg he studies in the story.
local T = {}

T.PROF_ELM1 = {
  badges = 1,
  plan = "Hoothoot puts up Reflect, Jigglypuff sings, then the three starters, each with a move for"
    .. " the type it loses to",
  { "HOOTHOOT", item = "ORAN_BERRY", ability = "INSOMNIA", nature = "CALM",
    moves = { "REFLECT", "WING_ATTACK", "CONFUSION", "ROOST" } },
  { "JIGGLYPUFF", item = "SITRUS_BERRY", ability = "COMPETITIVE", nature = "MODEST",
    moves = { "SING", "DISARM_VOICE", "WATER_PULSE", "ICY_WIND" } },
  { "CYNDAQUIL", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "NAIVE",
    moves = { "EMBER", "QUICK_ATTACK", "AERIAL_ACE", "WILL_O_WISP" } },
  { "CHIKORITA", item = "MIRACLE_SEED", ability = "OVERGROW", nature = "BOLD",
    moves = { "LEECH_SEED", "RAZOR_LEAF", "POISONPOWDER", "ANCIENTPOWER" } },
  { "TOTODILE", item = "MYSTIC_WATER", ability = "SHEER_FORCE", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "AQUA_JET", "BITE", "METAL_CLAW" } },
  { "TOGEPI", add = 1, item = "EVIOLITE", ability = "SERENE_GRACE", nature = "CALM",
    moves = { "THUNDER_WAVE", "CHARM", "WATER_PULSE", "PROTECT" } },
}

T.PROF_ELM2 = {
  badges = 2,
  plan = "Aipom paralyses and knocks items off, Wigglytuff sings, Bayleef seeds behind Reflect,"
    .. " Quilava burns, Croconaw Dragon Dances",
  { "AIPOM", item = "SILK_SCARF", ability = "PICKUP", nature = "JOLLY",
    moves = { "THUNDER_WAVE", "KNOCK_OFF", "AERIAL_ACE", "SCRATCH" },
    up = { SCRATCH = { "HEADBUTT", "DOUBLE_EDGE" }, AERIAL_ACE = { "U_TURN" } } },
  { "WIGGLYTUFF", item = "SITRUS_BERRY", ability = "COMPETITIVE", nature = "MODEST",
    moves = { "SING", "DISARM_VOICE", "WATER_PULSE", "ICY_WIND" },
    up = { DISARM_VOICE = { "DAZZLINGLEAM", "MOONBLAST" } } },
  { "QUILAVA", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "NAIVE",
    moves = { "EMBER", "AERIAL_ACE", "WILL_O_WISP", "QUICK_ATTACK" },
    up = { EMBER = { "FLAMETHROWER" }, AERIAL_ACE = { "EXTRASENSORY" } } },
  { "BAYLEEF", item = "EVIOLITE", ability = "NATURAL_CURE", nature = "BOLD",
    moves = { "LEECH_SEED", "RAZOR_LEAF", "REFLECT", "ANCIENTPOWER" },
    up = { RAZOR_LEAF = { "SEED_BOMB" } } },
  { "CROCONAW", item = "MYSTIC_WATER", ability = "SHEER_FORCE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "AQUA_JET", "BITE", "METAL_CLAW" },
    up = { BITE = { "CRUNCH" }, METAL_CLAW = { "WATERFALL" } } },
  { "TOGEPI", add = 1, item = "ORAN_BERRY", ability = "SERENE_GRACE", nature = "CALM",
    moves = { "THUNDER_WAVE", "CHARM", "WATER_PULSE", "PROTECT" } },
}

T.PROF_ELM3 = {
  badges = 4,
  plan = "Ambipom paralyses and pivots, Wigglytuff sings, Meganium seeds behind Reflect, Typhlosion"
    .. " burns and hits both sides, Feraligatr Dragon Dances",
  { "AMBIPOM", item = "SILK_SCARF", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "U_TURN", "HEADBUTT", "KNOCK_OFF", "THUNDER_WAVE" } },
  { "WIGGLYTUFF", item = "LEFTOVERS", ability = "COMPETITIVE", nature = "MODEST",
    moves = { "SING", "DAZZLINGLEAM", "SHADOW_BALL", "ICY_WIND" } },
  { "TYPHLOSION", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "NAIVE",
    moves = { "LAVA_PLUME", "BULLDOZE", "EXTRASENSORY", "WILL_O_WISP" } },
  { "MEGANIUM", item = "ROCKY_HELMET", ability = "NATURAL_CURE", nature = "BOLD",
    moves = { "LEECH_SEED", "GIGA_DRAIN", "DAZZLINGLEAM", "REFLECT" } },
  { "FERALIGATR", item = "MYSTIC_WATER", ability = "SHEER_FORCE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "LIQUIDATION", "CRUNCH", "ICE_PUNCH" } },
  { "TOGETIC", add = 1, item = "EVIOLITE", ability = "SERENE_GRACE", nature = "CALM",
    moves = { "THUNDER_WAVE", "DAZZLINGLEAM", "FLAMETHROWER", "ROOST" } },
}

T.PROF_ELM4 = {
  badges = 8,
  plan = "Ambipom paralyses and pivots, Wigglytuff sings, Heracross breaks in with a Choice Scarf,"
    .. " Typhlosion and Feraligatr sweep, Meganium heals and seeds",
  { "AMBIPOM", item = "MUSCLE_BAND", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "U_TURN", "KNOCK_OFF", "AERIAL_ACE", "THUNDER_WAVE" } },
  { "WIGGLYTUFF", item = "LEFTOVERS", ability = "COMPETITIVE", nature = "MODEST",
    moves = { "SING", "MOONBLAST", "FLAMETHROWER", "THUNDERBOLT" } },
  { "HERACROSS", item = "CHOICE_SCARF", ability = "MOXIE", nature = "JOLLY",
    moves = { "X_SCISSOR", "LOW_KICK", "STONE_EDGE", "KNOCK_OFF" } },
  { "TYPHLOSION", item = "LIFE_ORB", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "LAVA_PLUME", "EARTH_POWER", "FOCUS_BLAST", "EXTRASENSORY" } },
  { "MEGANIUM", item = "ROCKY_HELMET", ability = "NATURAL_CURE", nature = "CALM",
    moves = { "LEECH_SEED", "GIGA_DRAIN", "DAZZLINGLEAM", "HEALINGLIGHT" } },
  { "FERALIGATR", item = "MYSTIC_WATER", ability = "SHEER_FORCE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "LIQUIDATION", "CRUNCH", "ICE_PUNCH" } },
}

return T
