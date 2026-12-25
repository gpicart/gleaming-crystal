-- The sixteen leaders' second battles on Hard and Ultra (boss-sets plan,
-- PR 4): the Johto and Kanto leaders' second rosters and Blue's, the teams
-- the gym rematches after Red (LeaderRematches.lua) and the Fighting Dojo
-- read.  The format is BossSets.lua's.  Every team is six from the ROM
-- (levels 70 to 75), fought after Red: no early limits (`badges = 16`).
-- The species are the ROM's; the sets are ours.  Morty's one trap is his
-- ace's Shadow Tag, Janine's is Ariados' Mean Look, and her Crobat keeps
-- the evasion BossSets.EVASION_KEPT allows her; Glaceon's Snow Warning
-- gives Pryce hail, Flareon's Drought gives Blaine the sun.
local T = {}

T.FALKNER2 = {
  badges = 16,
  plan = "Noctowl puts up Reflect, Gliscor and Dodrio hit what walls birds (Electric, Rock, Ice),"
    .. " Xatu paralyses and pivots, Honchkrow snowballs with Moxie, Pidgeot never misses a Hurricane",
  { "NOCTOWL", item = "LEFTOVERS", ability = "TINTED_LENS", nature = "CALM",
    moves = { "REFLECT", "AIR_SLASH", "SHADOW_BALL", "ROOST" } },
  { "GLISCOR", item = "SITRUS_BERRY", ability = "HYPER_CUTTER", nature = "JOLLY",
    moves = { "X_SCISSOR", "EARTHQUAKE", "STONE_EDGE", "ROOST" } },
  { "DODRIO", item = "MUSCLE_BAND", ability = "EARLY_BIRD", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "HI_JUMP_KICK", "KNOCK_OFF", "QUICK_ATTACK" } },
  { "XATU", was = "TOGEKISS", kept = true,
    why = "his Natu grown; Polished 3.3.0 gives the slot to Togekiss",
    item = "TWISTEDSPOON", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "THUNDER_WAVE", "PSYCHIC_M", "U_TURN", "ROOST" } },
  { "HONCHKROW", item = "LIFE_ORB", ability = "MOXIE", nature = "ADAMANT",
    moves = { "SUCKER_PUNCH", "BRAVE_BIRD", "NIGHT_SLASH", "ROOST" } },
  { "PIDGEOT", item = "SHARP_BEAK", ability = "NO_GUARD", nature = "TIMID",
    moves = { "HURRICANE", "FOCUS_BLAST", "HYPER_VOICE", "ROOST" } },
}

T.BUGSY2 = {
  order = { 2, 1, 3, 4, 5, 6 },
  badges = 16,
  plan = "Heracross leads on a Sash, Ledian puts up Reflect and Encores, Yanmega speeds up and"
    .. " drains Water, Parasect spores and seeds, Pinsir and Scyther set up;"
    .. " Stone Edge and Earthquake for Fire",
  { "HERACROSS", item = "FOCUS_SASH", ability = "MOXIE", nature = "JOLLY",
    moves = { "MEGAHORN", "CLOSE_COMBAT", "STONE_EDGE", "KNOCK_OFF" } },
  { "LEDIAN", item = "SITRUS_BERRY", ability = "IRON_FIST", nature = "JOLLY",
    moves = { "REFLECT", "ENCORE", "DRAIN_PUNCH", "ICE_PUNCH" } },
  { "YANMEGA", item = "WISE_GLASSES", ability = "SPEED_BOOST", nature = "MODEST",
    moves = { "GIGA_DRAIN", "BUG_BUZZ", "AIR_SLASH", "DRAGON_PULSE" } },
  { "PARASECT", item = "LEFTOVERS", ability = "DRY_SKIN", nature = "IMPISH",
    moves = { "SPORE", "LEECH_SEED", "PROTECT", "X_SCISSOR" } },
  { "PINSIR", item = "LIFE_ORB", ability = "MOXIE", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "X_SCISSOR", "STONE_EDGE", "EARTHQUAKE" } },
  { "SCYTHER", item = "EVIOLITE", ability = "TECHNICIAN", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "AERIAL_ACE", "BUG_BITE", "QUICK_ATTACK" } },
}

T.WHITNEY2 = {
  order = { 1, 3, 2, 5, 4, 6 },
  badges = 16,
  plan = "Stantler intimidates, puts up Reflect and quakes Steel, Clefable calms its mind, Ursaring"
    .. " sets up, Wigglytuff sings, Tauros hits with Sheer Force, Miltank still curls and rolls out",
  { "STANTLER", was = "LICKILICKY", kept = true,
    why = "the team's Intimidate and Reflect lead",
    item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "REFLECT", "EARTHQUAKE", "DOUBLE_EDGE", "ZEN_HEADBUTT" } },
  { "CLEFABLE", item = "LIFE_ORB", ability = "MAGIC_GUARD", nature = "BOLD",
    moves = { "CALM_MIND", "MOONBLAST", "FLAMETHROWER", "FRESH_SNACK" } },
  { "URSARING", was = "GRANBULL", kept = true,
    why = "her Teddiursa grown",
    item = "SILK_SCARF", ability = "GUTS", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "DOUBLE_EDGE", "CLOSE_COMBAT", "CRUNCH" } },
  { "WIGGLYTUFF", item = "WISE_GLASSES", ability = "COMPETITIVE", nature = "MODEST",
    moves = { "SING", "HYPER_VOICE", "DAZZLINGLEAM", "ICE_BEAM" } },
  { "TAUROS", was = "CHANSEY", kept = true,
    why = "the attacker her first team already has",
    item = "MUSCLE_BAND", ability = "SHEER_FORCE", nature = "JOLLY",
    moves = { "BODY_SLAM", "EARTHQUAKE", "ROCK_SLIDE", "IRON_HEAD" } },
  { "MILTANK", item = "LEFTOVERS", ability = "THICK_FAT", nature = "IMPISH",
    moves = { "DEFENSE_CURL", "ROLLOUT", "BODY_SLAM", "FRESH_SNACK" } },
}

T.MORTY2 = {
  badges = 16,
  plan = "Gengar hits on a Sash and takes one down with Destiny Bond, Ninetales and Mismagius cover Water"
    .. " and Dark, Marowak sets up and picks off with Shadow Sneak, Noctowl sleeps and Hexes, the ace"
    .. " Gengar traps",
  { "GENGAR", was = "CURSOLA", kept = true, why = "his Gengar pair, the last one traps",
    item = "FOCUS_SASH", ability = "CURSED_BODY", nature = "TIMID",
    moves = { "SLUDGE_BOMB", "HEX", "DAZZLINGLEAM", "DESTINY_BOND" } },
  { "NINETALES", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "FLAMETHROWER", "SHADOW_BALL", "ENERGY_BALL", "HEALINGLIGHT" } },
  { "MAROWAK", item = "THICK_CLUB", ability = "LIGHTNING_ROD", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "BONEMERANG", "FIRE_PUNCH", "SHADOW_SNEAK" } },
  { "MISMAGIUS", item = "WISE_GLASSES", ability = "LEVITATE", nature = "TIMID",
    moves = { "CALM_MIND", "SHADOW_BALL", "DAZZLINGLEAM", "THUNDERBOLT" } },
  { "NOCTOWL", item = "LEFTOVERS", ability = "TINTED_LENS", nature = "MODEST",
    moves = { "HYPNOSIS", "HEX", "AIR_SLASH", "ROOST" } },
  { "GENGAR", item = "LIFE_ORB", ability = "SHADOW_TAG", nature = "TIMID",
    moves = { "SHADOW_BALL", "SLUDGE_BOMB", "FOCUS_BLAST", "THUNDERBOLT" } },
}

T.CHUCK2 = {
  badges = 16,
  plan = "Annihilape pivots with U-turn, Sirfetch'd knocks off, Poliwrath sets up, the Hitmons cover"
    .. " Flying, Psychic and Fairy, Hitmontop intimidates",
  { "ANNIHILAPE", item = "BLACK_BELT", ability = "DEFIANT", nature = "JOLLY",
    moves = { "U_TURN", "CLOSE_COMBAT", "SHADOW_CLAW", "STONE_EDGE" } },
  { "SIRFETCH_D", item = "LEEK", ability = "SCRAPPY", nature = "ADAMANT",
    moves = { "KNOCK_OFF", "CLOSE_COMBAT", "BRAVE_BIRD", "POISON_JAB" } },
  { "HITMONCHAN", item = "ASSAULT_VEST", ability = "IRON_FIST", nature = "ADAMANT",
    moves = { "DRAIN_PUNCH", "ICE_PUNCH", "THUNDERPUNCH", "BULLET_PUNCH" } },
  { "HITMONLEE", item = "LIFE_ORB", ability = "RECKLESS", nature = "JOLLY",
    moves = { "HI_JUMP_KICK", "SUCKER_PUNCH", "STONE_EDGE", "KNOCK_OFF" } },
  { "HITMONTOP", item = "ROCKY_HELMET", ability = "INTIMIDATE", nature = "IMPISH",
    moves = { "CLOSE_COMBAT", "SUCKER_PUNCH", "MACH_PUNCH", "TOXIC" } },
  { "POLIWRATH", item = "LEFTOVERS", ability = "WATER_ABSORB", nature = "ADAMANT",
    moves = { "BULK_UP", "WATERFALL", "DRAIN_PUNCH", "ICE_PUNCH" } },
}

T.JASMINE2 = {
  order = { 2, 3, 1, 4, 5 },
  badges = 16,
  plan = "Skarmory lays Spikes, Magnezone floats over Ground and explodes, Forretress"
    .. " poisons and explodes, Rhyperior and Steelix hit Fire with Earthquake, Scizor sets up with priority",
  { "SKARMORY", item = "ROCKY_HELMET", ability = "STURDY", nature = "IMPISH",
    moves = { "SPIKES", "STEEL_WING", "ROOST", "BRAVE_BIRD" } },
  { "MAGNEZONE", item = "WISE_GLASSES", ability = "LEVITATE", nature = "MODEST",
    moves = { "THUNDERBOLT", "FLASH_CANNON", "EXPLOSION", "TRI_ATTACK" } },
  { "FORRETRESS", item = "SITRUS_BERRY", ability = "STURDY", nature = "RELAXED",
    moves = { "GYRO_BALL", "EARTHQUAKE", "TOXIC", "EXPLOSION" } },
  { "RHYPERIOR", item = "ASSAULT_VEST", ability = "SOLID_ROCK", nature = "ADAMANT",
    moves = { "EARTHQUAKE", "STONE_EDGE", "MEGAHORN", "ICE_PUNCH" } },
  { "SCIZOR", add = 1, item = "LIFE_ORB", ability = "TECHNICIAN", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "BULLET_PUNCH", "X_SCISSOR", "KNOCK_OFF" } },
  { "STEELIX", item = "LEFTOVERS", ability = "SHEER_FORCE", nature = "ADAMANT",
    moves = { "CURSE", "IRON_HEAD", "EARTHQUAKE", "ROCK_SLIDE" } },
}

T.PRYCE2 = {
  badges = 16,
  plan = "Dewgong poisons and heals in the hail, Cloyster lays Spikes and explodes, Weavile sets up and"
    .. " breaks Sashes with a Technician Triple Axel, Ice Shard to finish, Glaceon brings hail and"
    .. " Blizzards, Lapras hits Poison with Psychic, Mamoswine sweeps",
  { "DEWGONG", was = "NINETALES", kept = true,
    why = "his Seel grown; Glaceon already brings the hail",
    item = "LEFTOVERS", ability = "ICE_BODY", nature = "CALM",
    moves = { "TOXIC", "PROTECT", "ICE_BEAM", "SURF" } },
  { "CLOYSTER", item = "FOCUS_SASH", ability = "SKILL_LINK", nature = "ADAMANT",
    moves = { "SPIKES", "ICICLE_SPEAR", "ROCK_BLAST", "EXPLOSION" } },
  { "WEAVILE", item = "NEVERMELTICE", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "TRIPLE_AXEL", "KNOCK_OFF", "ICE_SHARD" } },
  { "GLACEON", item = "WISE_GLASSES", ability = "SNOW_WARNING", nature = "MODEST",
    moves = { "CALM_MIND", "BLIZZARD", "SHADOW_BALL", "WATER_PULSE" } },
  { "LAPRAS", item = "MYSTIC_WATER", ability = "WATER_ABSORB", nature = "MODEST",
    moves = { "PSYCHIC_M", "SURF", "BLIZZARD", "THUNDERBOLT" } },
  { "MAMOSWINE", item = "LIFE_ORB", ability = "THICK_FAT", nature = "ADAMANT",
    moves = { "EARTHQUAKE", "ICICLE_CRASH", "STONE_EDGE", "ICE_SHARD" } },
}

T.CLAIR2 = {
  badges = 16,
  plan = "Gyarados intimidates and Roars, Exeggutor eats its berry twice and hits Fairy,"
    .. " Dragonite Dragon Dances behind Multiscale, Ampharos and Dragonair hit Ice and Fairy,"
    .. " Ampharos and Kingdra (in its rain) close with Draco Meteor",
  { "GYARADOS", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "IMPISH",
    moves = { "CRUNCH", "WATERFALL", "EARTHQUAKE", "ROAR" } },
  { "EXEGGUTOR", item = "SITRUS_BERRY", ability = "HARVEST", nature = "QUIET",
    moves = { "SLUDGE_BOMB", "GIGA_DRAIN", "DRAGON_PULSE", "PSYCHIC_M" } },
  { "DRAGONITE", item = "LUM_BERRY", ability = "MULTISCALE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "OUTRAGE", "EXTREMESPEED", "IRON_HEAD" } },
  { "AMPHAROS", item = "ASSAULT_VEST", ability = "STATIC", nature = "MODEST",
    moves = { "THUNDERBOLT", "DRACO_METEOR", "FOCUS_BLAST", "FLASH_CANNON" } },
  { "DRAGONAIR", item = "EVIOLITE", ability = "MARVEL_SCALE", nature = "CALM",
    moves = { "ICE_BEAM", "FLAMETHROWER", "DRAGON_PULSE", "HAZE" } },
  { "KINGDRA", item = "LIFE_ORB", ability = "SWIFT_SWIM", nature = "MODEST",
    moves = { "RAIN_DANCE", "HYDRO_PUMP", "DRACO_METEOR", "ICE_BEAM" } },
}

T.BROCK2 = {
  badges = 16,
  plan = "Onix holds on with Sturdy and explodes, Omastar lays Spikes, Kabutops sets up,"
    .. " Rhyperior hits Fairy with Iron Head, Aerodactyl hits Grass and Fighting from the air,"
    .. " Golem curses up",
  { "ONIX", item = "EVIOLITE", ability = "STURDY", nature = "IMPISH",
    moves = { "STONE_EDGE", "EARTHQUAKE", "IRON_TAIL", "EXPLOSION" } },
  { "RHYPERIOR", item = "HARD_STONE", ability = "SOLID_ROCK", nature = "ADAMANT",
    moves = { "IRON_HEAD", "EARTHQUAKE", "STONE_EDGE", "MEGAHORN" } },
  { "OMASTAR", item = "SITRUS_BERRY", ability = "SWIFT_SWIM", nature = "MODEST",
    moves = { "SPIKES", "SURF", "ICE_BEAM", "EARTH_POWER" } },
  { "KABUTOPS", item = "LIFE_ORB", ability = "SWIFT_SWIM", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "WATERFALL", "STONE_EDGE", "AQUA_JET" } },
  { "AERODACTYL", item = "EXPERT_BELT", ability = "TOUGH_CLAWS", nature = "JOLLY",
    moves = { "STONE_EDGE", "EARTHQUAKE", "AERIAL_ACE", "CRUNCH" } },
  { "GOLEM", item = "LEFTOVERS", ability = "STURDY", nature = "ADAMANT",
    moves = { "CURSE", "EARTHQUAKE", "STONE_EDGE", "FIRE_PUNCH" } },
}

T.MISTY2 = {
  badges = 16,
  plan = "Golduck brings rain and Encores, Quagsire recovers behind Unaware, Kingler"
    .. " sets up, Lanturn paralyses, Octillery burns Grass, Starmie recovers",
  { "GOLDUCK", item = "DAMP_ROCK", ability = "SWIFT_SWIM", nature = "TIMID",
    moves = { "RAIN_DANCE", "HYDRO_PUMP", "ICE_BEAM", "ENCORE" } },
  { "QUAGSIRE", item = "LEFTOVERS", ability = "UNAWARE", nature = "RELAXED",
    moves = { "ICE_BEAM", "RECOVER", "EARTHQUAKE", "SCALD" } },
  { "KINGLER", item = "LIFE_ORB", ability = "HYPER_CUTTER", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "CRABHAMMER", "X_SCISSOR", "AQUA_JET" } },
  { "LANTURN", item = "SITRUS_BERRY", ability = "VOLT_ABSORB", nature = "MODEST",
    moves = { "THUNDERBOLT", "SCALD", "ICE_BEAM", "THUNDER_WAVE" } },
  { "OCTILLERY", item = "EXPERT_BELT", ability = "SNIPER", nature = "MODEST",
    moves = { "HYDRO_PUMP", "FIRE_BLAST", "ICE_BEAM", "ENERGY_BALL" } },
  { "STARMIE", item = "WISE_GLASSES", ability = "NATURAL_CURE", nature = "TIMID",
    moves = { "HYDRO_PUMP", "PSYCHIC_M", "THUNDERBOLT", "RECOVER" } },
}

T.LT_SURGE2 = {
  badges = 16,
  plan = "Electivire punches Ground with Ice Punch, Electrode puts up Reflect, paralyses and explodes,"
    .. " Jolteon calms its mind, Magnezone floats, poisons and paralyses with Discharge, Lanturn surfs"
    .. " on Ground, Raichu cleans up",
  { "ELECTIVIRE", item = "EXPERT_BELT", ability = "MOTOR_DRIVE", nature = "ADAMANT",
    moves = { "WILD_CHARGE", "CROSS_CHOP", "ICE_PUNCH", "FIRE_PUNCH" } },
  { "ELECTRODE", item = "FOCUS_SASH", ability = "AFTERMATH", nature = "TIMID",
    moves = { "REFLECT", "THUNDER_WAVE", "THUNDERBOLT", "EXPLOSION" } },
  { "JOLTEON", item = "MAGNET", ability = "VOLT_ABSORB", nature = "TIMID",
    moves = { "CALM_MIND", "THUNDERBOLT", "SHADOW_BALL", "HYPER_VOICE" } },
  { "MAGNEZONE", item = "LEFTOVERS", ability = "LEVITATE", nature = "CALM",
    moves = { "TOXIC", "PROTECT", "DISCHARGE", "FLASH_CANNON" } },
  { "LANTURN", item = "ASSAULT_VEST", ability = "VOLT_ABSORB", nature = "MODEST",
    moves = { "SCALD", "ICE_BEAM", "THUNDERBOLT", "DAZZLINGLEAM" } },
  { "RAICHU", item = "LIFE_ORB", ability = "LIGHTNING_ROD", nature = "HASTY",
    moves = { "THUNDERBOLT", "FOCUS_BLAST", "EXTREMESPEED", "ENCORE" } },
}

T.ERIKA2 = {
  badges = 16,
  plan = "Sunflora hits Fairy with Sludge Bomb, Tangrowth sleeps and regenerates, Victreebel sets up,"
    .. " Leafeon crits with Leaf Blade and covers Ice and Rock, Vileplume heals; Earthquake, Rock Slide"
    .. " and Earth Power for Fire and Poison",
  { "SUNFLORA", item = "LEFTOVERS", ability = "EARLY_BIRD", nature = "MODEST",
    moves = { "SLUDGE_BOMB", "GIGA_DRAIN", "FLAMETHROWER", "EARTH_POWER" } },
  { "TANGROWTH", item = "ROCKY_HELMET", ability = "REGENERATOR", nature = "RELAXED",
    moves = { "SLEEP_POWDER", "GIGA_DRAIN", "EARTHQUAKE", "ROCK_SLIDE" } },
  { "VICTREEBEL", item = "LIFE_ORB", ability = "CHLOROPHYLL", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "POWER_WHIP", "POISON_JAB", "SUCKER_PUNCH" } },
  { "LEAFEON", item = "EXPERT_BELT", ability = "LEAF_GUARD", nature = "JOLLY",
    moves = { "LEAF_BLADE", "X_SCISSOR", "IRON_TAIL", "KNOCK_OFF" } },
  { "VILEPLUME", item = "SITRUS_BERRY", ability = "EFFECT_SPORE", nature = "BOLD",
    moves = { "SLUDGE_BOMB", "GIGA_DRAIN", "MOONBLAST", "HEALINGLIGHT" } },
  { "BELLOSSOM", item = "WISE_GLASSES", ability = "OWN_TEMPO", nature = "MODEST",
    moves = { "MOONBLAST", "ENERGY_BALL", "EARTH_POWER", "HEALINGLIGHT" } },
}

T.JANINE2 = {
  badges = 16,
  plan = "Crobat strikes and dodges (her signature evasion), Ariados traps and poisons, Qwilfish lays"
    .. " Spikes and explodes, Nidoqueen hits Steel and Psychic, Weezing burns and Hazes,"
    .. " Venomoth puts one to sleep",
  { "CROBAT", item = "POISON_BARB", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "POISON_JAB", "U_TURN", "DOUBLE_TEAM" } },
  { "ARIADOS", item = "LEFTOVERS", ability = "INSOMNIA", nature = "IMPISH",
    moves = { "MEAN_LOOK", "TOXIC", "PROTECT", "POISON_JAB" } },
  { "QWILFISH", item = "FOCUS_SASH", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "SPIKES", "POISON_JAB", "WATERFALL", "EXPLOSION" } },
  { "NIDOQUEEN", item = "LIFE_ORB", ability = "SHEER_FORCE", nature = "MODEST",
    moves = { "EARTH_POWER", "SLUDGE_BOMB", "ICE_BEAM", "SHADOW_BALL" } },
  { "WEEZING", item = "ROCKY_HELMET", ability = "LEVITATE", nature = "BOLD",
    moves = { "WILL_O_WISP", "SLUDGE_BOMB", "FLAMETHROWER", "HAZE" } },
  { "VENOMOTH", item = "WISE_GLASSES", ability = "TINTED_LENS", nature = "TIMID",
    moves = { "SLEEP_POWDER", "BUG_BUZZ", "SLUDGE_BOMB", "ROOST" } },
}

T.SABRINA2 = {
  badges = 16,
  plan = "Espeon bounces status and puts up Reflect, Mr. Mime Encores and paralyses, Farigiraf blocks"
    .. " priority, Hypno sleeps and hits Psychics, Slowking regenerates, Alakazam calms its mind",
  { "ESPEON", item = "TWISTEDSPOON", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "REFLECT", "PSYCHIC_M", "SHADOW_BALL", "DAZZLINGLEAM" } },
  { "MR__MIME", item = "SITRUS_BERRY", ability = "FILTER", nature = "TIMID",
    moves = { "ENCORE", "THUNDER_WAVE", "PSYCHIC_M", "DAZZLINGLEAM" } },
  { "FARIGIRAF", item = "ASSAULT_VEST", ability = "ARMOR_TAIL", nature = "MODEST",
    moves = { "HYPER_VOICE", "PSYCHIC_M", "SHADOW_BALL", "THUNDERBOLT" } },
  { "HYPNO", item = "SITRUS_BERRY", ability = "INSOMNIA", nature = "CALM",
    moves = { "HYPNOSIS", "PSYCHIC_M", "FOCUS_BLAST", "SHADOW_BALL" } },
  { "SLOWKING", item = "LEFTOVERS", ability = "REGENERATOR", nature = "SASSY",
    moves = { "SCALD", "PSYCHIC_M", "FLAMETHROWER", "RECOVER" } },
  { "ALAKAZAM", item = "LIFE_ORB", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "FOCUS_BLAST", "RECOVER" } },
}

T.BLAINE2 = {
  badges = 16,
  plan = "Magcargo burns with Will-O-Wisp and Lava Plume and recovers, Magmortar and Arcanine hit Water"
    .. " with Thunderbolt and Wild Charge, Flareon brings the sun, Typhlosion hits Rock with Earth"
    .. " Power, Rapidash sets up",
  { "MAGCARGO", item = "LEFTOVERS", ability = "FLAME_BODY", nature = "BOLD",
    moves = { "WILL_O_WISP", "RECOVER", "LAVA_PLUME", "EARTH_POWER" } },
  { "MAGMORTAR", item = "EXPERT_BELT", ability = "FLAME_BODY", nature = "MODEST",
    moves = { "FIRE_BLAST", "FOCUS_BLAST", "THUNDERBOLT", "PSYCHIC_M" } },
  { "ARCANINE", item = "CHARCOAL", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "WILD_CHARGE", "CLOSE_COMBAT" } },
  { "FLAREON", item = "MUSCLE_BAND", ability = "DROUGHT", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "IRON_TAIL", "QUICK_ATTACK", "PROTECT" } },
  { "TYPHLOSION", item = "WISE_GLASSES", ability = "FLASH_FIRE", nature = "MODEST",
    moves = { "FIRE_BLAST", "EARTH_POWER", "FOCUS_BLAST", "EXTRASENSORY" } },
  { "RAPIDASH", item = "LIFE_ORB", ability = "FLASH_FIRE", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "FLARE_BLITZ", "PLAY_ROUGH", "WILD_CHARGE" } },
}

T.BLUE2 = {
  badges = 16,
  plan = "Pidgeot never misses a Hurricane from its Sash, Umbreon heals, hits Ghost and Fighting and turns"
    .. " a strong attacker's Attack on it with Foul Play, Exeggutor sleeps, Tyranitar tanks in its own"
    .. " sand, Arcanine intimidates, Blastoise fires Mega Launcher pulses",
  { "PIDGEOT", item = "FOCUS_SASH", ability = "NO_GUARD", nature = "TIMID",
    moves = { "HURRICANE", "FOCUS_BLAST", "U_TURN", "ROOST" } },
  { "UMBREON", item = "LEFTOVERS", ability = "MAGIC_GUARD", nature = "CALM",
    moves = { "SHADOW_BALL", "PSYCHIC_M", "HEALINGLIGHT", "FOUL_PLAY" } },
  { "EXEGGUTOR", item = "SITRUS_BERRY", ability = "HARVEST", nature = "MODEST",
    moves = { "SLEEP_POWDER", "PSYCHIC_M", "GIGA_DRAIN", "SLUDGE_BOMB" } },
  { "TYRANITAR", item = "ASSAULT_VEST", ability = "SAND_STREAM", nature = "ADAMANT",
    moves = { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
  { "ARCANINE", item = "CHARCOAL", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "WILD_CHARGE", "CLOSE_COMBAT" } },
  { "BLASTOISE", item = "WISE_GLASSES", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "WATER_PULSE", "AURA_SPHERE", "DARK_PULSE", "ICE_BEAM" } },
}

return T
