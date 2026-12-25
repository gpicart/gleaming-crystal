-- The eight Johto leaders' first battles on Hard and Ultra (boss-sets plan,
-- PR 1).  The format is BossSets.lua's.  Each team: its plan in one line,
-- then the rows in battle order; `add = n` rows are the bigger team's
-- slots (Hard grows one a Johto badge, Ultra is six).
local T = {}

-- Falkner, no badge yet: nothing over 60 power (BossSets.POWER_CAP), berries
-- and type items.  `up`: the stronger moves a player over his level meets.
T.FALKNER1 = {
  badges = 0,
  plan = "Natu paralyses and bounces status moves back, Hoothoot weakens from behind Roost,"
    .. " Pidgeotto cleans up with Aerial Ace and Quick Attack",
  { "NATU", item = "ORAN_BERRY", ability = "MAGIC_BOUNCE", nature = "HASTY",
    moves = { "THUNDER_WAVE", "AERIAL_ACE", "NIGHT_SHADE", "CONFUSION" },
    up = { CONFUSION = { "PSYCHIC_M" } } },
  { "HOOTHOOT", item = "SITRUS_BERRY", ability = "TINTED_LENS", nature = "CALM",
    moves = { "NIGHT_SHADE", "CONFUSION", "WING_ATTACK", "ROOST" },
    up = { CONFUSION = { "PSYCHIC_M" }, WING_ATTACK = { "HYPER_VOICE" } } },
  { "DODUO", add = 1, item = "SHARP_BEAK", ability = "EARLY_BIRD", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "AERIAL_ACE", "FEINT_ATTACK", "QUICK_ATTACK" },
    up = { FEINT_ATTACK = { "KNOCK_OFF" }, AERIAL_ACE = { "BRAVE_BIRD" } } },
  { "MURKROW", add = 2, item = "BLACKGLASSES", ability = "PRANKSTER", nature = "NAUGHTY",
    moves = { "CONFUSE_RAY", "WING_ATTACK", "PURSUIT", "ROOST" },
    up = { WING_ATTACK = { "DRILL_PECK" }, PURSUIT = { "SUCKER_PUNCH" } } },
  { "GLIGAR", add = 3, item = "ORAN_BERRY", ability = "HYPER_CUTTER", nature = "IMPISH",
    moves = { "SWORDS_DANCE", "BULLDOZE", "AERIAL_ACE", "ROOST" },
    up = { BULLDOZE = { "EARTHQUAKE" } } },
  { "PIDGEOTTO", item = "SHARP_BEAK", ability = "KEEN_EYE", nature = "JOLLY",
    moves = { "AERIAL_ACE", "QUICK_ATTACK", "FEINT_ATTACK", "ROOST" },
    up = { FEINT_ATTACK = { "U_TURN" }, AERIAL_ACE = { "BRAVE_BIRD" } } },
}

-- Bugsy, one badge: 60 power at most.  Heracross is the first added slot:
-- Rock Blast is the team's answer to the Fire type a player brings against
-- Bug.  Scyther's Technician lifts its 60s, as a player's can.
T.BUGSY1 = {
  order = { 2, 3, 4, 1 },
  badges = 1,
  plan = "Butterfree puts one to sleep, Beedrill and Yanma hit fast, Heracross answers Fire with"
    .. " Rock Blast, Scyther sets up and finishes with Technician's Aerial Ace and Quick Attack",
  { "BUTTERFREE", item = "TWISTEDSPOON", ability = "COMPOUND_EYES", nature = "MODEST",
    moves = { "SLEEP_POWDER", "CONFUSION", "GUST", "ROOST" },
    up = { CONFUSION = { "PSYCHIC_M" }, GUST = { "GIGA_DRAIN" } } },
  { "BEEDRILL", item = "BLACKGLASSES", ability = "SWARM", nature = "ADAMANT",
    moves = { "BUG_BITE", "THIEF", "AERIAL_ACE", "TOXIC" },
    up = { THIEF = { "KNOCK_OFF" }, BUG_BITE = { "X_SCISSOR" }, AERIAL_ACE = { "POISON_JAB" } } },
  { "YANMA", item = "ORAN_BERRY", ability = "SPEED_BOOST", nature = "JOLLY",
    moves = { "PROTECT", "STRUGGLE_BUG", "AERIAL_ACE", "QUICK_ATTACK" },
    up = { STRUGGLE_BUG = { "LEECH_LIFE" } } },
  { "HERACROSS", add = 1, item = "SITRUS_BERRY", ability = "GUTS", nature = "ADAMANT",
    moves = { "BULK_UP", "ROCK_BLAST", "BUG_BITE", "SEISMIC_TOSS" },
    up = { SEISMIC_TOSS = { "ROCK_SMASH" } } },
  { "PARAS", add = 2, item = "ORAN_BERRY", ability = "DRY_SKIN", nature = "IMPISH",
    moves = { "LEECH_SEED", "STUN_SPORE", "ABSORB", "PROTECT" },
    up = { ABSORB = { "GIGA_DRAIN" } } },
  { "SCYTHER", item = "SHARP_BEAK", ability = "TECHNICIAN", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "AERIAL_ACE", "QUICK_ATTACK", "PURSUIT" },
    up = { PURSUIT = { "X_SCISSOR" } } },
}

-- Whitney, two badges: 65 power at most, no Leftovers yet.  Still the
-- Rollout of her Miltank; Munchlax is a small Snorlax (Curse and Rest).
T.WHITNEY1 = {
  badges = 2,
  plan = "Clefairy paralyses and Encores, Teddiursa sets up, Tauros and Stantler hit,"
    .. " Munchlax curses up and rests, Miltank curls and rolls out",
  { "CLEFAIRY", item = "EVIOLITE", ability = "MAGIC_GUARD", nature = "BOLD",
    moves = { "THUNDER_WAVE", "ENCORE", "DISARM_VOICE", "FRESH_SNACK" },
    up = { DISARM_VOICE = { "DAZZLINGLEAM" } } },
  { "TEDDIURSA", item = "BLACKGLASSES", ability = "QUICK_FEET", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "FEINT_ATTACK", "BULLDOZE", "METAL_CLAW" },
    up = { FEINT_ATTACK = { "CRUNCH" }, METAL_CLAW = { "HEADBUTT", "PLAY_ROUGH" } } },
  { "MUNCHLAX", item = "SITRUS_BERRY", ability = "THICK_FAT", nature = "IMPISH",
    moves = { "CURSE", "TACKLE", "BULLDOZE", "REST" },
    up = { TACKLE = { "HEADBUTT", "BODY_SLAM" }, BULLDOZE = { "EARTHQUAKE" } } },
  { "STANTLER", add = 1, item = "TWISTEDSPOON", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "DOUBLE_KICK", "BITE", "STOMP", "BULLDOZE" },
    up = { BITE = { "ZEN_HEADBUTT" }, STOMP = { "BODY_SLAM" } } },
  { "TAUROS", add = 2, item = "MUSCLE_BAND", ability = "SHEER_FORCE", nature = "JOLLY",
    moves = { "HORN_ATTACK", "PURSUIT", "BULLDOZE", "BULK_UP" },
    up = { HORN_ATTACK = { "HEADBUTT", "DOUBLE_EDGE" }, PURSUIT = { "ROCK_SLIDE", "STONE_EDGE" },
      BULLDOZE = { "EARTHQUAKE" } } },
  { "MILTANK", item = "LUM_BERRY", ability = "THICK_FAT", nature = "IMPISH",
    moves = { "DEFENSE_CURL", "ROLLOUT", "STOMP", "FRESH_SNACK" },
    up = { STOMP = { "BODY_SLAM" } } },
}

-- Morty, three badges: 80 power at most, the last capped gym.  He still
-- curses and traps: Gastly's Mean Look and Perish Song (one trap only, gpicart).
T.MORTY1 = {
  badges = 3,
  plan = "Haunter burns, Noctowl sleeps and Hexes, Gastly traps with Perish Song, Misdreavus and"
    .. " Mismagius set up, Gengar poisons and hits with Venoshock; three hit Dark",
  { "HAUNTER", item = "EVIOLITE", ability = "LEVITATE", nature = "TIMID",
    moves = { "WILL_O_WISP", "SHADOW_BALL", "VENOSHOCK", "CONFUSE_RAY" },
    up = { VENOSHOCK = { "SLUDGE_BOMB" } } },
  { "NOCTOWL", item = "LEFTOVERS", ability = "TINTED_LENS", nature = "CALM",
    moves = { "HYPNOSIS", "HEX", "ROOST", "CALM_MIND" } },
  { "MISDREAVUS", item = "SPELL_TAG", ability = "LEVITATE", nature = "TIMID",
    moves = { "CALM_MIND", "SHADOW_BALL", "DAZZLINGLEAM", "DESTINY_BOND" } },
  { "GASTLY", add = 1, item = "FOCUS_SASH", ability = "LEVITATE", nature = "TIMID",
    moves = { "MEAN_LOOK", "PERISH_SONG", "PROTECT", "SHADOW_BALL" } },
  { "MISMAGIUS", add = 2, item = "WISE_GLASSES", ability = "LEVITATE", nature = "MODEST",
    moves = { "THUNDER_WAVE", "SHADOW_BALL", "DAZZLINGLEAM", "PSYBEAM" } },
  { "GENGAR", item = "SITRUS_BERRY", ability = "CURSED_BODY", nature = "TIMID",
    moves = { "TOXIC", "SHADOW_BALL", "VENOSHOCK", "DAZZLINGLEAM" },
    up = { VENOSHOCK = { "SLUDGE_BOMB" } } },
}

-- Chuck, four or five badges.  Rock Slide, Ice Punch and Aerial Ace for
-- the Flying types, Sucker Punch and Knock Off for the Psychic ones.
T.CHUCK1 = {
  badges = 4,
  plan = "Primeape pivots out with U-turn, Farfetch'd and Hitmontop set up, Machoke and Hitmonlee"
    .. " cover Flying and Psychic, Poliwrath bulks up and drains",
  { "PRIMEAPE", item = "BLACK_BELT", ability = "DEFIANT", nature = "JOLLY",
    moves = { "U_TURN", "ROCK_SMASH", "ROCK_SLIDE", "NIGHT_SLASH" } },
  { "FARFETCH_D", item = "LEEK", ability = "STEADFAST", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "ROCK_SMASH", "KNOCK_OFF", "BODY_SLAM" } },
  { "HITMONTOP", item = "LEFTOVERS", ability = "INTIMIDATE", nature = "IMPISH",
    moves = { "BULK_UP", "ROCK_SMASH", "SUCKER_PUNCH", "MACH_PUNCH" } },
  { "MACHOKE", add = 1, item = "EVIOLITE", ability = "GUTS", nature = "ADAMANT",
    moves = { "ROCK_SMASH", "BULLET_PUNCH", "THUNDERPUNCH", "KNOCK_OFF" } },
  { "HITMONLEE", add = 2, item = "EXPERT_BELT", ability = "LIMBER", nature = "JOLLY",
    moves = { "ROCK_SMASH", "ROCK_SLIDE", "MACH_PUNCH", "SUCKER_PUNCH" } },
  { "POLIWRATH", item = "SITRUS_BERRY", ability = "WATER_ABSORB", nature = "ADAMANT",
    moves = { "BULK_UP", "WATERFALL", "DRAIN_PUNCH", "ICE_PUNCH" } },
}

-- Jasmine, five or six badges.  Earthquake and Rock Slide for the Fire
-- type a player brings.
T.JASMINE1 = {
  badges = 5,
  plan = "Skarmory lays Spikes and Roars, Magneton paralyses with Thunder Wave and Discharge,"
    .. " Forretress and Steelix hit Fire with"
    .. " Earthquake, Scizor and Perrserker set up and finish with priority",
  { "SKARMORY", item = "ROCKY_HELMET", ability = "STURDY", nature = "IMPISH",
    moves = { "SPIKES", "DRILL_PECK", "ROOST", "ROAR" } },
  { "MAGNETON", item = "EVIOLITE", ability = "ANALYTIC", nature = "MODEST",
    moves = { "DISCHARGE", "FLASH_CANNON", "TRI_ATTACK", "THUNDER_WAVE" } },
  { "FORRETRESS", item = "SITRUS_BERRY", ability = "STURDY", nature = "RELAXED",
    moves = { "GYRO_BALL", "EARTHQUAKE", "TOXIC", "EXPLOSION" } },
  { "SCIZOR", item = "LIFE_ORB", ability = "TECHNICIAN", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "BULLET_PUNCH", "X_SCISSOR", "KNOCK_OFF" } },
  { "PERRSERKER", add = 1, item = "EXPERT_BELT", ability = "TOUGH_CLAWS", nature = "ADAMANT",
    moves = { "IRON_HEAD", "NIGHT_SLASH", "SEED_BOMB", "U_TURN" } },
  { "STEELIX", item = "LEFTOVERS", ability = "SHEER_FORCE", nature = "ADAMANT",
    moves = { "CURSE", "IRON_HEAD", "EARTHQUAKE", "ROCK_SLIDE" } },
}

-- Pryce, six or seven badges.
T.PRYCE1 = {
  badges = 6,
  plan = "Dewgong poisons and stalls, Sneasel (Triple Axel through a Sash) and Cloyster set up"
    .. " and break, Jynx answers Fighting,"
    .. " Lapras sings, Mamoswine sweeps with Earthquake and Ice Shard",
  { "DEWGONG", item = "LEFTOVERS", ability = "THICK_FAT", nature = "CALM",
    moves = { "TOXIC", "PROTECT", "SURF", "ICE_BEAM" } },
  { "SNEASEL", item = "EVIOLITE", ability = "INNER_FOCUS", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "TRIPLE_AXEL", "KNOCK_OFF", "ICE_SHARD" } },
  { "CLOYSTER", item = "FOCUS_SASH", ability = "SKILL_LINK", nature = "ADAMANT",
    moves = { "SHELL_SMASH", "ICICLE_SPEAR", "ROCK_BLAST", "WATERFALL" } },
  { "JYNX", add = 1, item = "WISE_GLASSES", ability = "DRY_SKIN", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "ICE_BEAM", "FOCUS_BLAST" } },
  { "LAPRAS", item = "MYSTIC_WATER", ability = "WATER_ABSORB", nature = "MODEST",
    moves = { "SING", "SURF", "ICE_BEAM", "THUNDERBOLT" } },
  { "MAMOSWINE", item = "LIFE_ORB", ability = "THICK_FAT", nature = "ADAMANT",
    moves = { "EARTHQUAKE", "ICICLE_CRASH", "STONE_EDGE", "ICE_SHARD" } },
}

-- Clair, seven badges: a rain team.  Iron Head, Iron Tail, Flamethrower
-- and Focus Blast for the Ice and Fairy types a player brings.
T.CLAIR1 = {
  order = { 1, 2, 4, 3, 5, 6 },
  badges = 7,
  plan = "Gyarados brings rain, Yanmega speeds up behind Protect, Ampharos Thunders in the rain,"
    .. " one Dragonair paralyses and fires Draco"
    .. " Meteor, the other Extremespeeds, Kingdra Dragon Dances in the rain",
  { "GYARADOS", item = "DAMP_ROCK", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "RAIN_DANCE", "WATERFALL", "EARTHQUAKE", "CRUNCH" } },
  { "YANMEGA", item = "WISE_GLASSES", ability = "SPEED_BOOST", nature = "MODEST",
    moves = { "PROTECT", "DRAGON_PULSE", "GIGA_DRAIN", "SHADOW_BALL" } },
  { "AMPHAROS", item = "LEFTOVERS", ability = "STATIC", nature = "MODEST",
    moves = { "THUNDER", "DRAGON_PULSE", "FOCUS_BLAST", "DAZZLINGLEAM" } },
  { "DRAGONAIR", item = "EVIOLITE", ability = "MARVEL_SCALE", nature = "MODEST",
    moves = { "THUNDER_WAVE", "DRACO_METEOR", "ICE_BEAM", "FLAMETHROWER" } },
  { "DRAGONAIR", item = "SILK_SCARF", ability = "SHED_SKIN", nature = "ADAMANT",
    moves = { "AGILITY", "EXTREMESPEED", "WATERFALL", "IRON_TAIL" } },
  { "KINGDRA", item = "LIFE_ORB", ability = "SWIFT_SWIM", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "WATERFALL", "OUTRAGE", "IRON_HEAD" } },
}

return T
