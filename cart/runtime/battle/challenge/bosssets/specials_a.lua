-- The special characters met during the story, on Hard and Ultra (boss-sets
-- plan, PR 5, first half): the Kimono Girls, Kiyo, Eusine, Jessie and
-- James, Piers, and the first battles of Lorelei, Marlon, Valerie, Anabel,
-- Cheryl, Marley, Rei, Walker and Yellow.  The format is BossSets.lua's.
--
-- Several of these teams are levelled by the player's badges in the ROM
-- (Polished's "badge levels": Kiyo, Piers's second battle, Cheryl, Marley,
-- Rei, Walker and Yellow's first, the three Kimono Girls of Polished's
-- own).  Their `badges` is the fewest the player can have where they stand
-- (the map and the HM it takes), their moves are legal at that level, and
-- an `up` list gives the stronger move a player with more badges meets.
-- No special character grows: none has an `add` row.
local T = {}

-- ------------------------------------------------------------ Kimono Girls
-- One Eeveelution each, one on one: every set wins a duel on its own.
-- The Dance Theatre's five are at 20 (Ecruteak: three badges, Morty's cap
-- of 80).

T.NAOKO = {
  badges = 3,
  plan = "Flareon burns the attacker, gains speed with Flame Charge and hits back with Bite and Rock Smash",
  { "FLAREON", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "ADAMANT",
    moves = { "FLAME_CHARGE", "BITE", "ROCK_SMASH", "WILL_O_WISP" } },
}

T.SAYO = {
  badges = 3,
  plan = "Espeon bounces status back, calms its mind and sweeps with Psybeam, Dazzling Gleam and Shadow Ball",
  { "ESPEON", item = "TWISTEDSPOON", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "CALM_MIND", "PSYBEAM", "DAZZLINGLEAM", "SHADOW_BALL" },
    up = { PSYBEAM = { "PSYCHIC_M" } } },
}

T.ZUKI = {
  badges = 3,
  plan = "Umbreon poisons and protects, confuses, and wears the player down behind Leftovers;"
    .. " past Morty's cap it hits with the player's own Attack (Foul Play)",
  { "UMBREON", item = "LEFTOVERS", ability = "SYNCHRONIZE", nature = "CAREFUL",
    moves = { "TOXIC", "PROTECT", "FEINT_ATTACK", "CONFUSE_RAY" },
    up = { FEINT_ATTACK = { "FOUL_PLAY" } } },
}

T.KUNI = {
  badges = 3,
  plan = "Vaporeon calms its mind and burns with Scald, Aurora Beam for Grass and Shadow Ball for Psychic",
  { "VAPOREON", item = "MYSTIC_WATER", ability = "WATER_ABSORB", nature = "BOLD",
    moves = { "CALM_MIND", "SCALD", "AURORA_BEAM", "SHADOW_BALL" },
    up = { SCALD = { "SURF" }, AURORA_BEAM = { "ICE_BEAM" } } },
}

T.MIKI = {
  badges = 3,
  plan = "Jolteon paralyses first and outruns everything, Shadow Ball and Bite for what resists Electric",
  { "JOLTEON", item = "MAGNET", ability = "VOLT_ABSORB", nature = "TIMID",
    moves = { "THUNDER_WAVE", "THUNDER_FANG", "SHADOW_BALL", "BITE" },
    up = { THUNDER_FANG = { "THUNDERBOLT" } } },
}

-- Polished's three, badge-levelled (ten over the badges' base level): met
-- after the Dance Theatre, so three badges at the fewest (26).
T.AMI = {
  badges = 3,
  plan = "Glaceon brings hail with Snow Warning, slows with Icy Wind and calms its mind",
  { "GLACEON", item = "NEVERMELTICE", ability = "SNOW_WARNING", nature = "MODEST",
    moves = { "CALM_MIND", "ICY_WIND", "SHADOW_BALL", "WATER_PULSE" },
    up = { ICY_WIND = { "ICE_BEAM" } } },
}

T.MAKO = {
  badges = 3,
  plan = "Leafeon swords-dances and hits with Seed Bomb, Knock Off and X-Scissor",
  { "LEAFEON", item = "MIRACLE_SEED", ability = "LEAF_GUARD", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "SEED_BOMB", "KNOCK_OFF", "X_SCISSOR" } },
}

T.MINA = {
  badges = 3,
  plan = "Sylveon calms its mind, Shadow Ball for Steel; Pixilate turns Quick Attack into a Fairy finisher",
  { "SYLVEON", item = "FAIRYFEATHER", ability = "PIXILATE", nature = "MODEST",
    moves = { "CALM_MIND", "DAZZLINGLEAM", "SHADOW_BALL", "QUICK_ATTACK" },
    up = { DAZZLINGLEAM = { "HYPER_VOICE" } } },
}

-- ------------------------------------------------------------ Kiyo
-- Mt. Mortar B1F (Surf: four badges), badge-levelled (31 at four).  The
-- three Hitmons are who he is.
T.KIYO = {
  badges = 4,
  plan = "Hitmonlee breaks walls with High Jump Kick, Hitmonchan covers with its punches,"
    .. " Hitmontop intimidates, bulks up and closes with priority",
  { "HITMONLEE", item = "BLACK_BELT", ability = "RECKLESS", nature = "JOLLY",
    moves = { "HI_JUMP_KICK", "KNOCK_OFF", "ROCK_SLIDE", "MACH_PUNCH" } },
  { "HITMONCHAN", item = "MUSCLE_BAND", ability = "IRON_FIST", nature = "ADAMANT",
    moves = { "DRAIN_PUNCH", "ICE_PUNCH", "THUNDERPUNCH", "MACH_PUNCH" } },
  { "HITMONTOP", item = "LEFTOVERS", ability = "INTIMIDATE", nature = "IMPISH",
    moves = { "BULK_UP", "ROCK_SMASH", "SUCKER_PUNCH", "MACH_PUNCH" } },
}

-- ------------------------------------------------------------ Eusine
-- Cianwood (Surf: four badges).
T.EUSINE = {
  badges = 4,
  plan = "Drowzee paralyses, Haunter puts one to sleep and chips, Electrode sets Reflect and explodes,"
    .. " Alakazam calms its mind behind it",
  { "DROWZEE", item = "EVIOLITE", ability = "INSOMNIA", nature = "CALM",
    moves = { "THUNDER_WAVE", "PSYCHIC_M", "DAZZLINGLEAM", "SHADOW_BALL" } },
  { "HAUNTER", item = "SPELL_TAG", ability = "LEVITATE", nature = "TIMID",
    moves = { "HYPNOSIS", "SHADOW_BALL", "SLUDGE_BOMB", "GIGA_DRAIN" } },
  { "ELECTRODE", item = "MAGNET", ability = "AFTERMATH", nature = "HASTY",
    moves = { "THUNDERBOLT", "REFLECT", "EXPLOSION", "TOXIC" } },
  { "ALAKAZAM", item = "TWISTEDSPOON", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "SHADOW_BALL", "ENERGY_BALL" } },
}

-- ------------------------------------------------------------ Jessie & James
-- Route 48 (four badges).  Their five stay; Wobbuffet's Shadow Tag is the
-- team's one trap.
T.JESSIE_JAMES1 = {
  badges = 4,
  plan = "Weezing burns, Arbok paralyses with Glare and badly poisons with Poison Fang, Victreebel"
    .. " swords-dances, Wobbuffet traps and counters, Meowth pivots out with U-turn",
  { "WEEZING", item = "ROCKY_HELMET", ability = "LEVITATE", nature = "BOLD",
    moves = { "WILL_O_WISP", "SLUDGE_BOMB", "FLAMETHROWER", "PAIN_SPLIT" } },
  { "ARBOK", item = "POISON_BARB", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "GLARE", "POISON_FANG", "CRUNCH", "EARTHQUAKE" } },
  { "VICTREEBEL", item = "MIRACLE_SEED", ability = "CHLOROPHYLL", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "POWER_WHIP", "POISON_JAB", "SUCKER_PUNCH" } },
  { "WOBBUFFET", item = "LEFTOVERS", ability = "SHADOW_TAG", nature = "BOLD",
    moves = { "COUNTER", "MIRROR_COAT", "ENCORE", "DESTINY_BOND" } },
  { "MEOWTH", item = "EVIOLITE", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "BODY_SLAM", "BITE", "AERIAL_ACE", "U_TURN" } },
}

-- ------------------------------------------------------------ Piers
-- The Warehouse Entrance, Goldenrod (two badges: Whitney's cap of 65).
T.PIERS1 = {
  badges = 2,
  plan = "Murkrow paralyses first with Prankster, Qwilfish lays Spikes, Muk stalls with Toxic,"
    .. " Raticate swords-dances and cleans up",
  { "MURKROW", item = "ORAN_BERRY", ability = "PRANKSTER", nature = "NAUGHTY",
    moves = { "THUNDER_WAVE", "WING_ATTACK", "PURSUIT", "HAZE" },
    up = { WING_ATTACK = { "DRILL_PECK" }, PURSUIT = { "SUCKER_PUNCH" } } },
  { "QWILFISH", item = "POISON_BARB", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "SPIKES", "WATER_PULSE", "VENOSHOCK", "ICY_WIND" },
    up = { WATER_PULSE = { "WATERFALL" }, VENOSHOCK = { "POISON_JAB" } } },
  { "MUK", item = "SITRUS_BERRY", ability = "POISON_TOUCH", nature = "CAREFUL",
    moves = { "TOXIC", "PROTECT", "VENOSHOCK", "THIEF" },
    up = { THIEF = { "FIRE_PUNCH" } } },
  { "RATICATE", item = "SILK_SCARF", ability = "HUSTLE", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "BITE", "CUT", "QUICK_ATTACK" },
    up = { BITE = { "SUCKER_PUNCH" }, CUT = { "HYPER_FANG" } } },
}

-- The second battle, badge-levelled: four badges at the fewest (32 to 39).
T.PIERS2 = {
  badges = 4,
  plan = "Honchkrow hits hard and threatens Sucker Punch, Overqwil lays Spikes, Muk curses up,"
    .. " Persian pivots, Girafarig calms its mind, Raticate swords-dances to finish",
  { "HONCHKROW", item = "SHARP_BEAK", ability = "MOXIE", nature = "ADAMANT",
    moves = { "BRAVE_BIRD", "SUCKER_PUNCH", "STEEL_WING", "ROOST" } },
  { "OVERQWIL", item = "POISON_BARB", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "SPIKES", "POISON_JAB", "WATERFALL", "PAIN_SPLIT" } },
  { "MUK", item = "LEFTOVERS", ability = "POISON_TOUCH", nature = "ADAMANT",
    moves = { "CURSE", "POISON_JAB", "FIRE_PUNCH", "PROTECT" } },
  { "PERSIAN", item = "SILK_SCARF", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "BODY_SLAM", "PLAY_ROUGH", "U_TURN", "BITE" } },
  { "GIRAFARIG", item = "TWISTEDSPOON", ability = "SAP_SIPPER", nature = "MODEST",
    moves = { "CALM_MIND", "PSYCHIC_M", "DARK_PULSE", "THUNDERBOLT" } },
  { "RATICATE", item = "MUSCLE_BAND", ability = "HUSTLE", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "DOUBLE_EDGE", "SUCKER_PUNCH", "CRUNCH" } },
}

-- ------------------------------------------------------------ Lorelei
-- Ice Path B3F (seven badges).
T.LORELEI1 = {
  badges = 7,
  plan = "Glaceon brings hail and fires Ice Beam behind Calm Mind, Dewgong stalls with Toxic, Cloyster"
    .. " lays Spikes and explodes, Slowbro sets Trick Room for the slow end, Jynx sings one asleep,"
    .. " Lapras finishes",
  { "GLACEON", item = "NEVERMELTICE", ability = "SNOW_WARNING", nature = "MODEST",
    moves = { "CALM_MIND", "ICE_BEAM", "SHADOW_BALL", "WATER_PULSE" } },
  { "DEWGONG", item = "LEFTOVERS", ability = "THICK_FAT", nature = "CALM",
    moves = { "TOXIC", "PROTECT", "ICE_BEAM", "SURF" } },
  { "CLOYSTER", item = "SITRUS_BERRY", ability = "SHELL_ARMOR", nature = "ADAMANT",
    moves = { "SPIKES", "WATERFALL", "ICE_SHARD", "EXPLOSION" } },
  { "SLOWBRO", item = "TWISTEDSPOON", ability = "REGENERATOR", nature = "QUIET",
    moves = { "TRICK_ROOM", "SCALD", "PSYCHIC_M", "ICE_BEAM" } },
  { "JYNX", item = "WISE_GLASSES", ability = "DRY_SKIN", nature = "MODEST",
    moves = { "SING", "ICE_BEAM", "PSYCHIC_M", "FOCUS_BLAST" } },
  { "LAPRAS", item = "MYSTIC_WATER", ability = "WATER_ABSORB", nature = "QUIET",
    moves = { "SURF", "ICE_BEAM", "THUNDERBOLT", "CONFUSE_RAY" } },
}

-- ------------------------------------------------------------ Marlon
-- Route 41 (Surf: four badges).
T.MARLON1 = {
  badges = 4,
  plan = "Quagsire ignores boosts and recovers, Tentacruel Hazes them away, Blastoise brings the rain,"
    .. " Mantine swims fast in it, Starmie closes",
  { "QUAGSIRE", item = "LEFTOVERS", ability = "UNAWARE", nature = "IMPISH",
    moves = { "ICE_PUNCH", "RECOVER", "EARTHQUAKE", "WATERFALL" } },
  { "TENTACRUEL", item = "POISON_BARB", ability = "CLEAR_BODY", nature = "TIMID",
    moves = { "HAZE", "SLUDGE_BOMB", "SURF", "GIGA_DRAIN" } },
  { "BLASTOISE", item = "DAMP_ROCK", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "RAIN_DANCE", "WATER_PULSE", "AURA_SPHERE", "DARK_PULSE" } },
  { "MANTINE", item = "MYSTIC_WATER", ability = "SWIFT_SWIM", nature = "MODEST",
    moves = { "SURF", "ICE_BEAM", "ACROBATICS", "ROOST" } },
  { "STARMIE", item = "WISE_GLASSES", ability = "ANALYTIC", nature = "TIMID",
    moves = { "SURF", "PSYCHIC_M", "THUNDERBOLT", "PAIN_SPLIT" } },
}

-- ------------------------------------------------------------ Valerie
-- Bellchime Trail (six badges).
T.VALERIE1 = {
  badges = 6,
  plan = "Clefable paralyses, Mr. Mime sets Reflect, Azumarill hits hard and finishes with Aqua Jet,"
    .. " Togetic hits with Serene Grace, Sylveon calms its mind and sweeps",
  { "CLEFABLE", item = "LEFTOVERS", ability = "MAGIC_GUARD", nature = "BOLD",
    moves = { "THUNDER_WAVE", "DAZZLINGLEAM", "FLAMETHROWER", "HEALINGLIGHT" } },
  { "MR__MIME", item = "TWISTEDSPOON", ability = "FILTER", nature = "TIMID",
    moves = { "REFLECT", "PSYCHIC_M", "DAZZLINGLEAM", "FOCUS_BLAST" } },
  { "AZUMARILL", item = "MUSCLE_BAND", ability = "HUGE_POWER", nature = "ADAMANT",
    moves = { "AQUA_JET", "PLAY_ROUGH", "WATERFALL", "KNOCK_OFF" } },
  { "TOGETIC", item = "EVIOLITE", ability = "SERENE_GRACE", nature = "CALM",
    moves = { "DAZZLINGLEAM", "FRESH_SNACK", "EXTRASENSORY", "SHADOW_BALL" } },
  { "SYLVEON", item = "FAIRYFEATHER", ability = "PIXILATE", nature = "MODEST",
    moves = { "CALM_MIND", "HYPER_VOICE", "SHADOW_BALL", "QUICK_ATTACK" } },
}

-- ------------------------------------------------------------ Anabel
-- Outside the Battle Tower (Route 40: four badges).
T.ANABEL1 = {
  badges = 4,
  plan = "Espeon sets Reflect, Snorlax curses up, Slowking paralyses, Bellossom seeds,"
    .. " Politoed brings the rain, Alakazam calms its mind and finishes",
  { "ESPEON", item = "TWISTEDSPOON", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "REFLECT", "PSYCHIC_M", "SHADOW_BALL", "DAZZLINGLEAM" } },
  { "SNORLAX", item = "LEFTOVERS", ability = "THICK_FAT", nature = "CAREFUL",
    moves = { "CURSE", "BODY_SLAM", "EARTHQUAKE", "FIRE_PUNCH" } },
  { "SLOWKING", item = "MYSTIC_WATER", ability = "REGENERATOR", nature = "MODEST",
    moves = { "THUNDER_WAVE", "SCALD", "PSYCHIC_M", "FIRE_BLAST" } },
  { "BELLOSSOM", item = "MIRACLE_SEED", ability = "CHLOROPHYLL", nature = "BOLD",
    moves = { "LEECH_SEED", "GIGA_DRAIN", "DAZZLINGLEAM", "PROTECT" } },
  { "POLITOED", item = "DAMP_ROCK", ability = "DRIZZLE", nature = "MODEST",
    moves = { "SURF", "ICE_BEAM", "ENCORE", "PROTECT" } },
  { "ALAKAZAM", item = "WISE_GLASSES", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "SHADOW_BALL", "ENERGY_BALL" } },
}

-- ------------------------------------------------------------ badge-levelled
-- Cheryl, the Murky Swamp (off Union Cave: one badge, Falkner's cap of 60
-- for the 12 to 16 she has there).  The healer: Chansey and Wobbuffet stay.
T.CHERYL1 = {
  badges = 1,
  plan = "Chansey stalls with Toxic, Nidorina hits and badly poisons with Poison Fang, Clefable paralyses"
    .. " and Encores, Azumarill curls and rolls, Wobbuffet traps and reflects",
  { "CHANSEY", item = "EVIOLITE", ability = "NATURAL_CURE", nature = "BOLD",
    moves = { "TOXIC", "PROTECT", "REST", "SEISMIC_TOSS" } },
  { "NIDORINA", item = "POISON_BARB", ability = "POISON_POINT", nature = "ADAMANT",
    moves = { "POISON_FANG", "AERIAL_ACE", "CUT", "PROTECT" },
    up = { POISON_FANG = { "POISON_JAB" }, CUT = { "SUCKER_PUNCH" } } },
  { "CLEFABLE", item = "ORAN_BERRY", ability = "MAGIC_GUARD", nature = "BOLD",
    moves = { "THUNDER_WAVE", "ENCORE", "FRESH_SNACK", "WATER_PULSE" },
    up = { WATER_PULSE = { "DAZZLINGLEAM" } } },
  { "AZUMARILL", item = "SITRUS_BERRY", ability = "HUGE_POWER", nature = "ADAMANT",
    moves = { "AQUA_JET", "ROLLOUT", "DEFENSE_CURL", "BULLDOZE" },
    up = { BULLDOZE = { "WATERFALL", "PLAY_ROUGH" } } },
  { "WOBBUFFET", item = "SITRUS_BERRY", ability = "SHADOW_TAG", nature = "BOLD",
    moves = { "COUNTER", "MIRROR_COAT", "ENCORE", "DESTINY_BOND" } },
}

-- Marley, Quiet Cave B3F (from Route 47: four badges, 25 to 28).
T.MARLEY1 = {
  badges = 4,
  plan = "Arcanine intimidates and burns, Raichu calms its mind and paralyses, Crobat pivots with U-turn,"
    .. " Electrode explodes, Weavile swords-dances behind Ice Shard",
  { "ARCANINE", item = "CHARCOAL", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "CRUNCH", "WILL_O_WISP" } },
  { "RAICHU", item = "MAGNET", ability = "LIGHTNING_ROD", nature = "TIMID",
    moves = { "CALM_MIND", "THUNDERBOLT", "FOCUS_BLAST", "THUNDER_WAVE" } },
  { "CROBAT", item = "SHARP_BEAK", ability = "INNER_FOCUS", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "POISON_JAB", "U_TURN", "ROOST" } },
  { "ELECTRODE", item = "SITRUS_BERRY", ability = "AFTERMATH", nature = "HASTY",
    moves = { "THUNDERBOLT", "REFLECT", "EXPLOSION", "TOXIC" } },
  { "WEAVILE", item = "NEVERMELTICE", ability = "PICKPOCKET", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "KNOCK_OFF", "ICE_PUNCH", "ICE_SHARD" } },
}

-- Rei, Ecruteak Shrine (three badges, Morty's cap of 80; 18 to 20).
T.REI1 = {
  badges = 3,
  plan = "Kadabra paralyses, Noctowl hits from the Ghost side, Murkrow confuses first with Prankster,"
    .. " Ninetales burns (Will-O-Wisp, Lava Plume) and closes",
  { "KADABRA", item = "EVIOLITE", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "THUNDER_WAVE", "CONFUSION", "SHADOW_BALL", "DAZZLINGLEAM" },
    up = { CONFUSION = { "PSYCHIC_M" } } },
  { "NOCTOWL", item = "SPELL_TAG", ability = "TINTED_LENS", nature = "MODEST",
    moves = { "SHADOW_BALL", "ZEN_HEADBUTT", "AERIAL_ACE", "ROOST" } },
  { "MURKROW", item = "BLACKGLASSES", ability = "PRANKSTER", nature = "NAUGHTY",
    moves = { "CONFUSE_RAY", "DRILL_PECK", "SUCKER_PUNCH", "ROOST" } },
  { "NINETALES", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "WILL_O_WISP", "LAVA_PLUME", "SHADOW_BALL", "EXTRASENSORY" },
    up = { LAVA_PLUME = { "FLAMETHROWER" } } },
}

-- Walker, Yellow Forest (four badges, 25 to 28).
T.WALKER1 = {
  badges = 4,
  plan = "Noctowl hexes, Pidgeotto pivots and strikes first with ExtremeSpeed, Aerodactyl hits hard,"
    .. " Skarmory lays Spikes and Roosts",
  { "NOCTOWL", item = "SPELL_TAG", ability = "TINTED_LENS", nature = "MODEST",
    moves = { "SHADOW_BALL", "PSYCHIC_M", "HYPER_VOICE", "ROOST" } },
  { "PIDGEOTTO", item = "SHARP_BEAK", ability = "BIG_PECKS", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "EXTREMESPEED", "U_TURN", "ROOST" } },
  { "AERODACTYL", item = "HARD_STONE", ability = "ROCK_HEAD", nature = "JOLLY",
    moves = { "ROCK_SLIDE", "DOUBLE_EDGE", "EARTHQUAKE", "AERIAL_ACE" } },
  { "SKARMORY", item = "LEFTOVERS", ability = "STURDY", nature = "IMPISH",
    moves = { "SPIKES", "DRILL_PECK", "ROOST", "ROAR" } },
}

-- Yellow, Yellow Forest (four badges, 23 to 28).  Her six stay.
T.YELLOW1 = {
  badges = 4,
  plan = "Rattata hits first, Butterfree paralyses and covers Grass and Dark with Signal Beam, Doduo"
    .. " swords-dances, Graveler sets up and explodes, Omanyte lays Spikes, Pikachu surfs and finishes",
  { "RATTATA", item = "SILK_SCARF", ability = "GUTS", nature = "ADAMANT",
    moves = { "HYPER_FANG", "SUCKER_PUNCH", "SUPER_FANG", "QUICK_ATTACK" } },
  { "BUTTERFREE", item = "TWISTEDSPOON", ability = "TINTED_LENS", nature = "MODEST",
    moves = { "STUN_SPORE", "PSYCHIC_M", "GIGA_DRAIN", "SIGNAL_BEAM" } },
  { "DODUO", item = "SHARP_BEAK", ability = "EARLY_BIRD", nature = "HASTY",
    moves = { "SWORDS_DANCE", "BRAVE_BIRD", "BODY_SLAM", "QUICK_ATTACK" } },
  { "GRAVELER", item = "EVIOLITE", ability = "STURDY", nature = "ADAMANT",
    moves = { "ROCK_SLIDE", "EARTHQUAKE", "SUCKER_PUNCH", "EXPLOSION" } },
  { "OMANYTE", item = "MYSTIC_WATER", ability = "SWIFT_SWIM", nature = "MODEST",
    moves = { "SPIKES", "SURF", "ICE_BEAM", "EARTH_POWER" } },
  { "PIKACHU", form = "PIKACHU_YELLOW_FORM", item = "LIGHT_BALL", ability = "STATIC", nature = "HASTY",
    moves = { "SURF", "THUNDERBOLT", "QUICK_ATTACK", "THUNDER_WAVE" } },
}

return T
