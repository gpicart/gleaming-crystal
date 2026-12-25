-- The League, Kanto and Team Rocket's executives on Hard and Ultra
-- (boss-sets plan, PR 3): the Elite Four and Lance (both rounds), the
-- eight Kanto leaders' first battles, Red, Leaf, Giovanni's two battles and
-- the Rocket executives.  The format is BossSets.lua's.  gpicart validated
-- the teams before they were written (2026-12-02).
--
-- No early cap here (it ends at Morty), but Proton's Slowpoke Well team
-- (one badge).  Only tactics the AI plays (the plan's list); one sleep move
-- and one trap a team at most.  Red, Blue, Leaf, Giovanni and the
-- executives keep every species: their moves, items and abilities are ours.
local T = {}

-- ------------------------------------------------------------ the Elite Four and Lance

T.WILL1 = {
  badges = 8,
  plan = "Wyrdeer intimidates and paralyses, Jynx and Alakazam Calm Mind with Focus Blast for Dark,"
    .. " Exeggutor puts up Reflect and seeds, Slowbro burns, Xatu bounces status and Hazes",
  { "WYRDEER", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "THUNDER_WAVE", "ZEN_HEADBUTT", "BODY_SLAM", "EARTHQUAKE" } },
  { "JYNX", item = "WISE_GLASSES", ability = "DRY_SKIN", nature = "TIMID",
    moves = { "CALM_MIND", "ICE_BEAM", "PSYCHIC_M", "FOCUS_BLAST" } },
  { "EXEGGUTOR", item = "LIGHT_CLAY", ability = "HARVEST", nature = "BOLD",
    moves = { "REFLECT", "LEECH_SEED", "PSYCHIC_M", "GIGA_DRAIN" } },
  { "ALAKAZAM", item = "LIFE_ORB", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "DAZZLINGLEAM", "FOCUS_BLAST" } },
  { "SLOWBRO", item = "LEFTOVERS", ability = "REGENERATOR", nature = "BOLD",
    moves = { "CALM_MIND", "SCALD", "PSYCHIC_M", "FLAMETHROWER" } },
  { "XATU", item = "ROCKY_HELMET", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "PSYCHIC_M", "AIR_SLASH", "ROOST", "HAZE" } },
}

T.WILL2 = {
  badges = 16,
  plan = "Wyrdeer intimidates and paralyses, Jynx and Alakazam Calm Mind, Exeggutor puts up Reflect"
    .. " and the team's one sleep, Slowbro sets Trick Room for itself, Xatu bounces status and Hazes",
  { "WYRDEER", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "THUNDER_WAVE", "DOUBLE_EDGE", "ZEN_HEADBUTT", "EARTHQUAKE" } },
  { "JYNX", item = "WISE_GLASSES", ability = "DRY_SKIN", nature = "TIMID",
    moves = { "CALM_MIND", "ICE_BEAM", "PSYCHIC_M", "FOCUS_BLAST" } },
  { "EXEGGUTOR", item = "LIGHT_CLAY", ability = "HARVEST", nature = "BOLD",
    moves = { "REFLECT", "SLEEP_POWDER", "PSYCHIC_M", "GIGA_DRAIN" } },
  { "ALAKAZAM", item = "LIFE_ORB", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "SHADOW_BALL", "FOCUS_BLAST" } },
  { "SLOWBRO", item = "LEFTOVERS", ability = "REGENERATOR", nature = "RELAXED",
    moves = { "TRICK_ROOM", "SCALD", "PSYCHIC_M", "FLAMETHROWER" } },
  { "XATU", item = "ROCKY_HELMET", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "PSYCHIC_M", "AIR_SLASH", "ROOST", "HAZE" } },
}

-- Koga: he still poisons; no evasion (on main the AI chose his Double Team
-- and Minimize 0 times in 51 chances).
T.KOGA1 = {
  badges = 8,
  plan = "Venomoth pivots with U-turn, Clodsire Toxics behind Protect, Forretress lays Spikes, Muk"
    .. " curses up, Weezing burns and Hazes, Crobat cleans up fast",
  { "VENOMOTH", item = "WISE_GLASSES", ability = "TINTED_LENS", nature = "TIMID",
    moves = { "U_TURN", "BUG_BUZZ", "SLUDGE_BOMB", "PSYCHIC_M" } },
  { "CLODSIRE", item = "LEFTOVERS", ability = "UNAWARE", nature = "IMPISH",
    moves = { "TOXIC", "PROTECT", "EARTHQUAKE", "POISON_JAB" } },
  { "FORRETRESS", item = "ROCKY_HELMET", ability = "STURDY", nature = "RELAXED",
    moves = { "SPIKES", "GYRO_BALL", "EARTHQUAKE", "EXPLOSION" } },
  { "MUK", item = "SITRUS_BERRY", ability = "POISON_TOUCH", nature = "ADAMANT",
    moves = { "CURSE", "POISON_JAB", "FIRE_PUNCH", "SHADOW_CLAW" } },
  { "WEEZING", item = "BLACK_SLUDGE", ability = "LEVITATE", nature = "BOLD",
    moves = { "WILL_O_WISP", "SLUDGE_BOMB", "FLAMETHROWER", "HAZE" } },
  { "CROBAT", item = "LIFE_ORB", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "POISON_JAB", "U_TURN", "ROOST" } },
}

T.KOGA2 = {
  badges = 16,
  plan = "Tentacruel Hazes and burns, Forretress lays Spikes, Arbok intimidates and glares, Muk"
    .. " tanks with an Assault Vest, Weezing (Galarian) burns, Crobat cleans up",
  { "TENTACRUEL", item = "BLACK_SLUDGE", ability = "CLEAR_BODY", nature = "TIMID",
    moves = { "SCALD", "SLUDGE_BOMB", "ICE_BEAM", "HAZE" } },
  { "FORRETRESS", item = "LEFTOVERS", ability = "STURDY", nature = "RELAXED",
    moves = { "SPIKES", "GYRO_BALL", "EARTHQUAKE", "EXPLOSION" } },
  { "ARBOK", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "GLARE", "GUNK_SHOT", "EARTHQUAKE", "CRUNCH" } },
  { "MUK", item = "ASSAULT_VEST", ability = "POISON_TOUCH", nature = "ADAMANT",
    moves = { "POISON_JAB", "FIRE_PUNCH", "SHADOW_CLAW", "ICE_PUNCH" } },
  { "WEEZING", item = "ROCKY_HELMET", ability = "LEVITATE", nature = "BOLD",
    moves = { "WILL_O_WISP", "SLUDGE_BOMB", "MOONBLAST", "PAIN_SPLIT" } },
  { "CROBAT", item = "LIFE_ORB", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "POISON_JAB", "U_TURN", "ROOST" } },
}

-- Bruno: Rock Slide, Stone Edge and Ice Punch for the Flying types, Sucker
-- Punch and Knock Off for the Psychic ones.
T.BRUNO1 = {
  badges = 8,
  plan = "Hitmontop intimidates and bulks up, Sneasler sets up, Hitmonlee and Hitmonchan cover"
    .. " Flying and Psychic with priority, Onix roars and explodes, Machamp hits through with No"
    .. " Guard",
  { "HITMONTOP", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "BULK_UP", "CLOSE_COMBAT", "SUCKER_PUNCH", "MACH_PUNCH" } },
  { "SNEASLER", item = "LIFE_ORB", ability = "POISON_TOUCH", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "CLOSE_COMBAT", "POISON_JAB", "X_SCISSOR" } },
  { "HITMONLEE", item = "EXPERT_BELT", ability = "RECKLESS", nature = "JOLLY",
    moves = { "HI_JUMP_KICK", "ROCK_SLIDE", "SUCKER_PUNCH", "KNOCK_OFF" } },
  { "HITMONCHAN", item = "MUSCLE_BAND", ability = "IRON_FIST", nature = "ADAMANT",
    moves = { "DRAIN_PUNCH", "ICE_PUNCH", "THUNDERPUNCH", "MACH_PUNCH" } },
  { "ONIX", item = "LUM_BERRY", ability = "STURDY", nature = "IMPISH",
    moves = { "ROCK_SLIDE", "EARTHQUAKE", "ROAR", "EXPLOSION" } },
  { "MACHAMP", item = "LEFTOVERS", ability = "NO_GUARD", nature = "ADAMANT",
    moves = { "BULK_UP", "DYNAMICPUNCH", "STONE_EDGE", "KNOCK_OFF" } },
}

T.BRUNO2 = {
  badges = 16,
  plan = "Hitmontop intimidates, Sneasler sets up, Hitmonlee and an Assault Vest Hitmonchan cover"
    .. " Flying and Psychic, Steelix curses and roars, Machamp hits through with No Guard",
  { "HITMONTOP", item = "ROCKY_HELMET", ability = "INTIMIDATE", nature = "IMPISH",
    moves = { "BULK_UP", "CLOSE_COMBAT", "SUCKER_PUNCH", "STONE_EDGE" } },
  { "SNEASLER", item = "LIFE_ORB", ability = "POISON_TOUCH", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "CLOSE_COMBAT", "GUNK_SHOT", "X_SCISSOR" } },
  { "HITMONLEE", item = "EXPERT_BELT", ability = "RECKLESS", nature = "JOLLY",
    moves = { "HI_JUMP_KICK", "STONE_EDGE", "SUCKER_PUNCH", "KNOCK_OFF" } },
  { "HITMONCHAN", item = "ASSAULT_VEST", ability = "IRON_FIST", nature = "ADAMANT",
    moves = { "DRAIN_PUNCH", "ICE_PUNCH", "THUNDERPUNCH", "MACH_PUNCH" } },
  { "STEELIX", item = "LEFTOVERS", ability = "STURDY", nature = "IMPISH",
    moves = { "CURSE", "IRON_HEAD", "EARTHQUAKE", "ROAR" } },
  { "MACHAMP", item = "MUSCLE_BAND", ability = "NO_GUARD", nature = "ADAMANT",
    moves = { "BULK_UP", "DYNAMICPUNCH", "STONE_EDGE", "KNOCK_OFF" } },
}

-- Karen: Gengar, Honchkrow and Sludge Bomb for the Fighting and Fairy types.
T.KAREN1 = {
  badges = 8,
  plan = "Umbreon Toxics behind Protect and Moonlight and hits with your own Attack,"
    .. " Persian pivots, Weavile sets up and finishes"
    .. " with Ice Shard, Gengar burns, Honchkrow and Houndoom break (Sludge Bomb for Fairies)",
  { "UMBREON", item = "LEFTOVERS", ability = "MAGIC_GUARD", nature = "CALM",
    moves = { "TOXIC", "PROTECT", "HEALINGLIGHT", "FOUL_PLAY" } },
  { "PERSIAN", item = "MUSCLE_BAND", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "FEINT_ATTACK", "PLAY_ROUGH", "U_TURN", "AERIAL_ACE" } },
  { "WEAVILE", item = "NEVERMELTICE", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "NIGHT_SLASH", "ICICLE_CRASH", "ICE_SHARD" } },
  { "GENGAR", item = "WISE_GLASSES", ability = "CURSED_BODY", nature = "TIMID",
    moves = { "WILL_O_WISP", "SHADOW_BALL", "SLUDGE_BOMB", "FOCUS_BLAST" } },
  { "HONCHKROW", item = "EXPERT_BELT", ability = "MOXIE", nature = "ADAMANT",
    moves = { "BRAVE_BIRD", "SUCKER_PUNCH", "STEEL_WING", "ROOST" } },
  { "HOUNDOOM", item = "LIFE_ORB", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "FLAMETHROWER", "DARK_PULSE", "SLUDGE_BOMB", "ROAR" } },
}

T.KAREN2 = {
  badges = 16,
  plan = "Umbreon Toxics behind Protect and hits with your own Attack,"
    .. " Weavile sets up, Gengar burns, Honchkrow breaks, Tyranitar"
    .. " Dragon Dances in its own sand, Houndoom finishes",
  { "UMBREON", item = "LEFTOVERS", ability = "MAGIC_GUARD", nature = "CALM",
    moves = { "TOXIC", "PROTECT", "HEALINGLIGHT", "FOUL_PLAY" } },
  { "WEAVILE", item = "LIFE_ORB", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "NIGHT_SLASH", "ICICLE_CRASH", "ICE_SHARD" } },
  { "GENGAR", item = "WISE_GLASSES", ability = "CURSED_BODY", nature = "TIMID",
    moves = { "WILL_O_WISP", "SHADOW_BALL", "SLUDGE_BOMB", "FOCUS_BLAST" } },
  { "HONCHKROW", item = "EXPERT_BELT", ability = "MOXIE", nature = "ADAMANT",
    moves = { "BRAVE_BIRD", "SUCKER_PUNCH", "STEEL_WING", "ROOST" } },
  { "TYRANITAR", item = "LUM_BERRY", ability = "SAND_STREAM", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "STONE_EDGE", "CRUNCH", "FIRE_PUNCH" } },
  { "HOUNDOOM", item = "FOCUS_SASH", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "FIRE_BLAST", "DARK_PULSE", "SLUDGE_BOMB", "ROAR" } },
}

-- Lance: Iron Head, Fire and Stone Edge for the Ice and Fairy types.
T.LANCE = {
  badges = 8,
  plan = "Gyarados intimidates and Dragon Dances, Dragonite paralyses with Fire for Ice and Steel"
    .. " and Draco Meteor last,"
    .. " Kingdra brings its own rain, Aerodactyl roars from a Sash, Charizard roosts, Dragonite"
    .. " Dragon Dances and Extremespeeds",
  { "GYARADOS", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "WATERFALL", "EARTHQUAKE", "CRUNCH" } },
  { "DRAGONITE", item = "EXPERT_BELT", ability = "MULTISCALE", nature = "MODEST",
    moves = { "THUNDER_WAVE", "DRACO_METEOR", "FLAMETHROWER", "ICE_BEAM" } },
  { "KINGDRA", item = "DAMP_ROCK", ability = "SWIFT_SWIM", nature = "MODEST",
    moves = { "RAIN_DANCE", "SURF", "DRAGON_PULSE", "ICE_BEAM" } },
  { "AERODACTYL", item = "FOCUS_SASH", ability = "TOUGH_CLAWS", nature = "JOLLY",
    moves = { "STONE_EDGE", "EARTHQUAKE", "CRUNCH", "ROAR" } },
  { "CHARIZARD", item = "WISE_GLASSES", ability = "BLAZE", nature = "TIMID",
    moves = { "FLAMETHROWER", "AIR_SLASH", "DRAGON_PULSE", "ROOST" } },
  { "DRAGONITE", item = "LEFTOVERS", ability = "MULTISCALE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "DRAGON_CLAW", "EXTREMESPEED", "IRON_HEAD" } },
}

T.LANCE2 = {
  badges = 16,
  plan = "Gyarados Dragon Dances, Exeggutor (Alolan) opens with Draco Meteor, drains"
    .. " and recycles its Sitrus, Kingdra fires"
    .. " Specs, Aerodactyl bands, Charizard covers Steel with Fire and Rock with Focus Blast,"
    .. " Dragonite Dragon Dances",
  { "GYARADOS", item = "LUM_BERRY", ability = "MOXIE", nature = "JOLLY",
    moves = { "DRAGON_DANCE", "WATERFALL", "EARTHQUAKE", "CRUNCH" } },
  { "EXEGGUTOR", item = "SITRUS_BERRY", ability = "HARVEST", nature = "MODEST",
    moves = { "DRACO_METEOR", "GIGA_DRAIN", "FLAMETHROWER", "EARTH_POWER" } },
  { "KINGDRA", item = "CHOICE_SPECS", ability = "SNIPER", nature = "MODEST",
    moves = { "HYDRO_PUMP", "SCALD", "ICE_BEAM", "DRAGON_PULSE" } },
  { "AERODACTYL", item = "CHOICE_BAND", ability = "TOUGH_CLAWS", nature = "JOLLY",
    moves = { "STONE_EDGE", "BRAVE_BIRD", "IRON_HEAD", "EARTHQUAKE" } },
  { "CHARIZARD", item = "LIFE_ORB", ability = "BLAZE", nature = "TIMID",
    moves = { "FIRE_BLAST", "AIR_SLASH", "DRAGON_PULSE", "FOCUS_BLAST" } },
  { "DRAGONITE", item = "WEAK_POLICY", ability = "MULTISCALE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "EXTREMESPEED", "OUTRAGE", "EARTHQUAKE" } },
}

-- ------------------------------------------------------------ Kanto's leaders
-- Their levels are the ROM's (61 to 70), fought from the eighth badge.

T.BROCK1 = {
  badges = 8,
  plan = "Golem leads on Sturdy and explodes, Rhydon sets up with Megahorn for Grass, Omastar lays"
    .. " Spikes, Onix curses and roars, Kabutops sets up with Aqua Jet, Aerodactyl hits Grass and"
    .. " Fighting from a Sash",
  { "GOLEM", item = "ROCKY_HELMET", ability = "STURDY", nature = "ADAMANT",
    moves = { "STONE_EDGE", "EARTHQUAKE", "FIRE_PUNCH", "EXPLOSION" } },
  { "RHYDON", item = "EVIOLITE", ability = "SOLID_ROCK", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "EARTHQUAKE", "STONE_EDGE", "MEGAHORN" } },
  { "OMASTAR", item = "LEFTOVERS", ability = "SHELL_ARMOR", nature = "MODEST",
    moves = { "SPIKES", "SURF", "ICE_BEAM", "EARTH_POWER" } },
  { "ONIX", item = "SITRUS_BERRY", ability = "STURDY", nature = "IMPISH",
    moves = { "CURSE", "STONE_EDGE", "EARTHQUAKE", "ROAR" } },
  { "KABUTOPS", item = "LIFE_ORB", ability = "BATTLE_ARMOR", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "WATERFALL", "STONE_EDGE", "AQUA_JET" } },
  { "AERODACTYL", item = "FOCUS_SASH", ability = "TOUGH_CLAWS", nature = "JOLLY",
    moves = { "STONE_EDGE", "EARTHQUAKE", "AERIAL_ACE", "CRUNCH" } },
}

-- Misty: her own rain; Quagsire and Lanturn take Electric and Grass.
T.MISTY1 = {
  badges = 8,
  plan = "Golduck brings rain, Quagsire Toxics behind Protect, Lapras Thunders in the rain, Kingler"
    .. " sets up, Lanturn absorbs Electric, Starmie hits fast and recovers",
  { "GOLDUCK", item = "DAMP_ROCK", ability = "SWIFT_SWIM", nature = "TIMID",
    moves = { "RAIN_DANCE", "SURF", "PSYCHIC_M", "ICE_BEAM" } },
  { "QUAGSIRE", item = "LEFTOVERS", ability = "UNAWARE", nature = "IMPISH",
    moves = { "TOXIC", "PROTECT", "SCALD", "EARTHQUAKE" } },
  { "LAPRAS", item = "WISE_GLASSES", ability = "HYDRATION", nature = "MODEST",
    moves = { "HYDRO_PUMP", "ICE_BEAM", "THUNDER", "PROTECT" } },
  { "KINGLER", item = "MUSCLE_BAND", ability = "HYPER_CUTTER", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "CRABHAMMER", "X_SCISSOR", "ROCK_SLIDE" } },
  { "LANTURN", item = "SITRUS_BERRY", ability = "VOLT_ABSORB", nature = "MODEST",
    moves = { "THUNDER", "SCALD", "ICE_BEAM", "THUNDER_WAVE" } },
  { "STARMIE", item = "LIFE_ORB", ability = "NATURAL_CURE", nature = "TIMID",
    moves = { "HYDRO_PUMP", "THUNDERBOLT", "ICE_BEAM", "RECOVER" } },
}

-- Lt. Surge: two Electrodes made one; Lanturn's Scald and Ice Beam answer
-- the Ground type everyone brings against him.
T.LT_SURGE1 = {
  order = { 6, 2, 3, 4, 5, 1 },
  badges = 8,
  plan = "Electabuzz punches Ground with Ice, Electrode paralyses, screens and explodes, Magnezone"
    .. " tanks with an Assault Vest, Lanturn hits Ground with Water"
    .. " and paralyses with Discharge, Jolteon Calm Minds, Raichu"
    .. " Encores and finishes with Focus Blast and Knock Off",
  { "ELECTABUZZ", item = "EVIOLITE", ability = "VITAL_SPIRIT", nature = "JOLLY",
    moves = { "THUNDERPUNCH", "ICE_PUNCH", "FIRE_PUNCH", "LOW_KICK" } },
  { "ELECTRODE", item = "LIGHT_CLAY", ability = "AFTERMATH", nature = "TIMID",
    moves = { "THUNDER_WAVE", "REFLECT", "THUNDERBOLT", "EXPLOSION" } },
  { "MAGNEZONE", item = "ASSAULT_VEST", ability = "ANALYTIC", nature = "MODEST",
    moves = { "THUNDERBOLT", "FLASH_CANNON", "TRI_ATTACK", "HIDDEN_POWER" } },
  { "LANTURN", was = "ELECTRODE", why = "two Electrodes; Scald and Ice Beam answer the Ground type",
    item = "LEFTOVERS", ability = "VOLT_ABSORB", nature = "CALM",
    moves = { "SCALD", "DISCHARGE", "ICE_BEAM", "PROTECT" } },
  { "JOLTEON", item = "WISE_GLASSES", ability = "VOLT_ABSORB", nature = "TIMID",
    moves = { "CALM_MIND", "THUNDERBOLT", "SHADOW_BALL", "HIDDEN_POWER" } },
  { "RAICHU", item = "LIFE_ORB", ability = "LIGHTNING_ROD", nature = "TIMID",
    moves = { "THUNDERBOLT", "FOCUS_BLAST", "KNOCK_OFF", "ENCORE" } },
}

-- Erika: no sun (the AI never sets Sunny Day): seeds, drains, one sleep.
T.ERIKA1 = {
  badges = 8,
  plan = "Sunflora seeds and hits Ice and Bug with Fire, Tangela puts one to sleep, Politoed"
    .. " Encores, Victreebel sets up with Sucker Punch, Vileplume paralyses, Bellossom drains and"
    .. " heals",
  { "SUNFLORA", item = "SITRUS_BERRY", ability = "EARLY_BIRD", nature = "MODEST",
    moves = { "LEECH_SEED", "GIGA_DRAIN", "FLAMETHROWER", "EARTH_POWER" } },
  { "TANGELA", item = "EVIOLITE", ability = "REGENERATOR", nature = "BOLD",
    moves = { "SLEEP_POWDER", "GIGA_DRAIN", "LEECH_SEED", "SLUDGE_BOMB" } },
  { "POLITOED", item = "EXPERT_BELT", ability = "WATER_ABSORB", nature = "MODEST",
    moves = { "SCALD", "ENERGY_BALL", "ICE_BEAM", "ENCORE" } },
  { "VICTREEBEL", add = 1, item = "LIFE_ORB", ability = "GLUTTONY", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "LEAF_BLADE", "SUCKER_PUNCH", "POISON_JAB" } },
  { "VILEPLUME", item = "BLACK_SLUDGE", ability = "EFFECT_SPORE", nature = "CALM",
    moves = { "STUN_SPORE", "GIGA_DRAIN", "SLUDGE_BOMB", "EARTH_POWER" } },
  { "BELLOSSOM", item = "LEFTOVERS", ability = "OWN_TEMPO", nature = "MODEST",
    moves = { "MOONBLAST", "GIGA_DRAIN", "SLUDGE_BOMB", "HEALINGLIGHT" } },
}

-- Janine: Spikes, poison and her one trap; no evasion.
T.JANINE1 = {
  badges = 8,
  plan = "Crobat halves with Super Fang and pivots, Ariados traps and Toxics, Qwilfish lays Spikes"
    .. " from a Sash, Nidoqueen and Weezing poison and burn, Venomoth puts one to sleep",
  { "CROBAT", item = "LEFTOVERS", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "SUPER_FANG", "BRAVE_BIRD", "U_TURN", "ROOST" } },
  { "ARIADOS", item = "SITRUS_BERRY", ability = "INSOMNIA", nature = "IMPISH",
    moves = { "MEAN_LOOK", "TOXIC", "PROTECT", "SUCKER_PUNCH" } },
  { "QWILFISH", item = "FOCUS_SASH", ability = "INTIMIDATE", nature = "JOLLY",
    moves = { "SPIKES", "AQUA_TAIL", "POISON_JAB", "EXPLOSION" } },
  { "NIDOQUEEN", item = "ROCKY_HELMET", ability = "SHEER_FORCE", nature = "MODEST",
    moves = { "TOXIC", "EARTH_POWER", "SLUDGE_BOMB", "ICE_BEAM" } },
  { "WEEZING", item = "BLACK_SLUDGE", ability = "LEVITATE", nature = "BOLD",
    moves = { "WILL_O_WISP", "SLUDGE_BOMB", "FLAMETHROWER", "PAIN_SPLIT" } },
  { "VENOMOTH", item = "WISE_GLASSES", ability = "TINTED_LENS", nature = "TIMID",
    moves = { "SLEEP_POWDER", "BUG_BUZZ", "SLUDGE_BOMB", "PSYCHIC_M" } },
}

-- Sabrina: Wobbuffet is her one trap; Focus Blast, Dazzling Gleam and
-- Shadow Ball for the Dark, Bug and Ghost types.
T.SABRINA1 = {
  badges = 8,
  plan = "Espeon bounces status and hits, Girafarig paralyses, Mr. Mime puts up Reflect, Hypno puts"
    .. " one to sleep, Wobbuffet traps and counters, Alakazam breaks with Magic Guard",
  { "ESPEON", item = "WISE_GLASSES", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "SHADOW_BALL", "DAZZLINGLEAM" } },
  { "GIRAFARIG", item = "LEFTOVERS", ability = "INNER_FOCUS", nature = "MODEST",
    moves = { "THUNDER_WAVE", "PSYCHIC_M", "THUNDERBOLT", "SHADOW_BALL" } },
  { "MR__MIME", item = "LIGHT_CLAY", ability = "FILTER", nature = "TIMID",
    moves = { "REFLECT", "PSYCHIC_M", "DAZZLINGLEAM", "FOCUS_BLAST" } },
  { "HYPNO", item = "SITRUS_BERRY", ability = "INSOMNIA", nature = "CALM",
    moves = { "HYPNOSIS", "PSYCHIC_M", "FIRE_PUNCH", "PROTECT" } },
  { "WOBBUFFET", item = "FOCUS_SASH", ability = "SHADOW_TAG", nature = "BOLD",
    moves = { "COUNTER", "MIRROR_COAT", "ENCORE", "SAFEGUARD" } },
  { "ALAKAZAM", item = "LIFE_ORB", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "PSYCHIC_M", "SHADOW_BALL", "FOCUS_BLAST", "RECOVER" } },
}

-- Blaine: Ninetales and Flareon bring their own sun (Drought); Solar Beam
-- and Wild Charge for the Water a player brings.
T.BLAINE1 = {
  order = { 2, 3, 4, 1, 5, 6 },
  badges = 8,
  plan = "Magcargo burns with Will-O-Wisp and Lava Plume,"
    .. " Magmar covers Water with Thunderbolt, Arcanine intimidates and roars,"
    .. " Ninetales brings sun and Solar Beams, Flareon keeps the sun, Rapidash sets up and finishes",
  { "MAGCARGO", item = "LEFTOVERS", ability = "FLAME_BODY", nature = "CALM",
    moves = { "WILL_O_WISP", "LAVA_PLUME", "EARTH_POWER", "ROCK_SLIDE" } },
  { "MAGMAR", item = "EVIOLITE", ability = "FLAME_BODY", nature = "MODEST",
    moves = { "FLAMETHROWER", "THUNDERBOLT", "FOCUS_BLAST", "PSYCHIC_M" } },
  { "ARCANINE", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "WILD_CHARGE", "ROAR" } },
  { "NINETALES", item = "HEAT_ROCK", ability = "DROUGHT", nature = "TIMID",
    moves = { "FIRE_BLAST", "SOLAR_BEAM", "SHADOW_BALL", "PROTECT" } },
  { "FLAREON", item = "MUSCLE_BAND", ability = "DROUGHT", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "DOUBLE_EDGE", "IRON_TAIL", "QUICK_ATTACK" } },
  { "RAPIDASH", item = "LIFE_ORB", ability = "FLASH_FIRE", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "FLARE_BLITZ", "PLAY_ROUGH", "MEGAHORN" } },
}

-- Blue, the Viridian leader (fifteen badges at the least).
T.BLUE1 = {
  badges = 15,
  plan = "Pidgeot never misses a Hurricane from its Sash, Umbreon stalls, Exeggutor sets Trick Room and"
    .. " explodes, Rhyperior hits under it, Arcanine bands, Blastoise fires pulses with Mega Launcher",
  { "PIDGEOT", item = "FOCUS_SASH", ability = "NO_GUARD", nature = "TIMID",
    moves = { "HURRICANE", "FOCUS_BLAST", "U_TURN", "ROOST" } },
  { "UMBREON", item = "LEFTOVERS", ability = "MAGIC_GUARD", nature = "CAREFUL",
    moves = { "TOXIC", "PROTECT", "HEALINGLIGHT", "FOUL_PLAY" } },
  { "EXEGGUTOR", item = "SITRUS_BERRY", ability = "HARVEST", nature = "QUIET",
    moves = { "TRICK_ROOM", "PSYCHIC_M", "GIGA_DRAIN", "EXPLOSION" } },
  { "RHYPERIOR", item = "ASSAULT_VEST", ability = "SOLID_ROCK", nature = "ADAMANT",
    moves = { "STONE_EDGE", "EARTHQUAKE", "MEGAHORN", "ICE_PUNCH" } },
  { "ARCANINE", item = "CHOICE_BAND", ability = "INTIMIDATE", nature = "JOLLY",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "WILD_CHARGE", "CRUNCH" } },
  { "BLASTOISE", item = "WISE_GLASSES", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "WATER_PULSE", "AURA_SPHERE", "DARK_PULSE", "ICE_BEAM" } },
}

-- ------------------------------------------------------------ Red and Leaf
-- gpicart: "Red's Pokemon cannot change, his moves and his strategy can".
-- His ROM rows have Venusaur and Blastoise (battle/BossEdits.lua: Crystal's
-- three Kanto starters, gpicart 2026-12-04), so the "*" icon keeps them.

T.RED1 = {
  order = { 2, 3, 5, 1, 4, 6 },
  badges = 16,
  plan = "Pikachu Encores and hits Ground with Surf, Espeon puts up Reflect, Snorlax curses up with"
    .. " Body Slam, Venusaur puts one to sleep, Blastoise Shell Smashes into its launcher moves,"
    .. " Charizard Dragon Dances",
  { "PIKACHU", form = "PIKACHU_RED_FORM", item = "LIGHT_BALL", ability = "LIGHTNING_ROD", nature = "TIMID",
    moves = { "THUNDERBOLT", "SURF", "KNOCK_OFF", "ENCORE" } },
  { "ESPEON", item = "LIGHT_CLAY", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "REFLECT", "PSYCHIC_M", "DAZZLINGLEAM", "CALM_MIND" } },
  { "SNORLAX", item = "LEFTOVERS", ability = "THICK_FAT", nature = "CAREFUL",
    moves = { "CURSE", "BODY_SLAM", "EARTHQUAKE", "CRUNCH" } },
  { "VENUSAUR", item = "BLACK_SLUDGE", ability = "THICK_FAT", nature = "MODEST",
    moves = { "SLEEP_POWDER", "GIGA_DRAIN", "SLUDGE_BOMB", "EARTH_POWER" } },
  { "BLASTOISE", item = "WISE_GLASSES", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "SHELL_SMASH", "WATER_PULSE", "DARK_PULSE", "AURA_SPHERE" } },
  { "CHARIZARD", item = "LIFE_ORB", ability = "TOUGH_CLAWS", nature = "JOLLY",
    moves = { "DRAGON_DANCE", "FLARE_BLITZ", "DRAGON_CLAW", "EARTHQUAKE" } },
}

T.LEAF1 = {
  badges = 16,
  plan = "Gengar burns from its Sash, Kangaskhan hits twice behind an Assault Vest, Moltres brings sun"
    .. " and Solar Beams, Venusaur puts one to sleep and seeds, Sylveon Calm Minds, Mew Calm Minds with"
    .. " Magic Guard",
  { "GENGAR", item = "FOCUS_SASH", ability = "LEVITATE", nature = "TIMID",
    moves = { "WILL_O_WISP", "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT" } },
  { "KANGASKHAN", item = "ASSAULT_VEST", ability = "PARENTAL_BOND", nature = "ADAMANT",
    moves = { "BODY_SLAM", "EARTHQUAKE", "CRUNCH", "ICE_PUNCH" } },
  { "MOLTRES", item = "WISE_GLASSES", ability = "DROUGHT", nature = "MODEST",
    moves = { "FIRE_BLAST", "AIR_SLASH", "SOLAR_BEAM", "ROOST" } },
  { "VENUSAUR", item = "BLACK_SLUDGE", ability = "THICK_FAT", nature = "CALM",
    moves = { "SLEEP_POWDER", "GIGA_DRAIN", "SLUDGE_BOMB", "LEECH_SEED" } },
  { "SYLVEON", item = "LEFTOVERS", ability = "PIXILATE", nature = "MODEST",
    moves = { "CALM_MIND", "HYPER_VOICE", "SHADOW_BALL", "PROTECT" } },
  { "MEW", item = "LIFE_ORB", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "AURA_SPHERE", "ICE_BEAM" } },
}

-- ------------------------------------------------------------ Team Rocket
-- #651's species stay (Ariana's are the ROM's).  `strict`: the team is
-- written only over the rows it expects, so with EXTRAS Off (the ROM's
-- Rocket rows) the old path plays.

-- Proton at the Slowpoke Well: one badge, 60 power at most.
T.PROTON2 = {
  badges = 1, strict = true,
  plan = "Zubat confuses and bites, Qwilfish lays Spikes, Koffing poisons behind Protect",
  { "ZUBAT", item = "ORAN_BERRY", ability = "INNER_FOCUS", nature = "JOLLY",
    moves = { "SUPERSONIC", "BITE", "ABSORB", "ASTONISH" } },
  { "QWILFISH", item = "ORAN_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "SPIKES", "POISON_STING", "WATER_PULSE", "TACKLE" } },
  { "KOFFING", item = "SITRUS_BERRY", ability = "LEVITATE", nature = "BOLD",
    moves = { "TOXIC", "ACID", "TACKLE", "PROTECT" } },
}

T.ARCHER2 = {
  badges = 5, strict = true,
  plan = "Haunter confuses and drains, Sneasel sets up with Ice Shard, Pupitar Dragon Dances,"
    .. " Houndoom roars and breaks",
  { "HAUNTER", item = "EVIOLITE", ability = "LEVITATE", nature = "TIMID",
    moves = { "SHADOW_BALL", "SLUDGE_BOMB", "GIGA_DRAIN", "CONFUSE_RAY" } },
  { "SNEASEL", item = "NEVERMELTICE", ability = "INNER_FOCUS", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "ICICLE_CRASH", "KNOCK_OFF", "ICE_SHARD" } },
  { "PUPITAR", item = "SITRUS_BERRY", ability = "SHED_SKIN", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "ROCK_SLIDE", "EARTHQUAKE", "IRON_HEAD" } },
  { "HOUNDOOM", item = "WISE_GLASSES", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "FLAMETHROWER", "DARK_PULSE", "SLUDGE_BOMB", "ROAR" } },
}

-- Petrel: his Ditto becomes your lead (Imposter); Weezing poisons and
-- doubles Venoshock.
T.PETREL2 = {
  badges = 6, strict = true,
  plan = "Ditto copies your lead (Imposter), Muk curses up, Raticate sets up, Weezing Toxics and"
    .. " Venoshocks",
  { "DITTO", item = "QUICK_POWDER", ability = "IMPOSTER", nature = "JOLLY",
    moves = { "TRANSFORM" } },
  { "MUK", item = "SITRUS_BERRY", ability = "POISON_TOUCH", nature = "ADAMANT",
    moves = { "CURSE", "KNOCK_OFF", "POISON_JAB", "FIRE_PUNCH" } },
  { "RATICATE", item = "LIFE_ORB", ability = "THICK_FAT", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "CRUNCH", "HYPER_FANG", "SUCKER_PUNCH" } },
  { "WEEZING", item = "BLACK_SLUDGE", ability = "LEVITATE", nature = "BOLD",
    moves = { "TOXIC", "VENOSHOCK", "PROTECT", "EXPLOSION" } },
}

T.ARIANA2 = {
  badges = 6, strict = true,
  plan = "Arbok intimidates, glares and poisons, Gloom puts one to sleep and drains, Murkrow paralyses first"
    .. " with Prankster",
  { "ARBOK", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "GLARE", "POISON_FANG", "CRUNCH", "EARTHQUAKE" } },
  { "GLOOM", item = "EVIOLITE", ability = "CHLOROPHYLL", nature = "CALM",
    moves = { "SLEEP_POWDER", "GIGA_DRAIN", "SLUDGE_BOMB", "HEALINGLIGHT" } },
  { "MURKROW", item = "LUM_BERRY", ability = "PRANKSTER", nature = "ADAMANT",
    moves = { "THUNDER_WAVE", "DRILL_PECK", "FEINT_ATTACK", "ROOST" } },
}

T.PROTON1 = {
  badges = 7, strict = true,
  plan = "Crobat halves and confuses, Overqwil lays Spikes, Octillery covers Grass and Ice, Weezing"
    .. " burns and explodes when it is done",
  { "CROBAT", item = "LEFTOVERS", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "SUPER_FANG", "POISON_JAB", "BRAVE_BIRD", "CONFUSE_RAY" } },
  { "OVERQWIL", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "SPIKES", "CRUNCH", "POISON_JAB", "PAIN_SPLIT" } },
  { "OCTILLERY", item = "WISE_GLASSES", ability = "SNIPER", nature = "MODEST",
    moves = { "SURF", "FLAMETHROWER", "ICE_BEAM", "POWER_WHIP" } },
  { "WEEZING", item = "ROCKY_HELMET", ability = "LEVITATE", nature = "BOLD",
    moves = { "WILL_O_WISP", "SLUDGE_BOMB", "FIRE_BLAST", "EXPLOSION" } },
}

T.PETREL1 = {
  badges = 7, strict = true,
  plan = "Ditto copies your lead, Weezing (Galarian) burns and Hazes, Muk curses up, Weezing Toxics"
    .. " and Venoshocks, Persian pivots",
  { "DITTO", item = "QUICK_POWDER", ability = "IMPOSTER", nature = "JOLLY",
    moves = { "TRANSFORM" } },
  { "WEEZING", item = "ROCKY_HELMET", ability = "LEVITATE", nature = "BOLD",
    moves = { "WILL_O_WISP", "DAZZLINGLEAM", "SLUDGE_BOMB", "HAZE" } },
  { "MUK", item = "LEFTOVERS", ability = "POISON_TOUCH", nature = "ADAMANT",
    moves = { "CURSE", "KNOCK_OFF", "POISON_JAB", "FIRE_PUNCH" } },
  { "WEEZING", item = "BLACK_SLUDGE", ability = "LEVITATE", nature = "BOLD",
    moves = { "TOXIC", "VENOSHOCK", "PROTECT", "EXPLOSION" } },
  { "PERSIAN", item = "MUSCLE_BAND", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "FEINT_ATTACK", "AERIAL_ACE", "U_TURN", "PLAY_ROUGH" } },
}

T.ARCHER1 = {
  badges = 7, strict = true,
  plan = "Weavile sets up with Ice Shard, Honchkrow breaks, Gengar burns, Houndoom covers Fairy,"
    .. " Tyranitar Dragon Dances in its own sand",
  { "WEAVILE", item = "LIFE_ORB", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "NIGHT_SLASH", "ICICLE_CRASH", "ICE_SHARD" } },
  { "HONCHKROW", item = "EXPERT_BELT", ability = "MOXIE", nature = "ADAMANT",
    moves = { "BRAVE_BIRD", "SUCKER_PUNCH", "STEEL_WING", "ROOST" } },
  { "GENGAR", item = "WISE_GLASSES", ability = "CURSED_BODY", nature = "TIMID",
    moves = { "WILL_O_WISP", "SHADOW_BALL", "SLUDGE_BOMB", "PAIN_SPLIT" } },
  { "HOUNDOOM", item = "SITRUS_BERRY", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "FLAMETHROWER", "DARK_PULSE", "SLUDGE_BOMB", "WILL_O_WISP" } },
  { "TYRANITAR", item = "LUM_BERRY", ability = "SAND_STREAM", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "ROCK_SLIDE", "CRUNCH", "EARTHQUAKE" } },
}

T.ARIANA1 = {
  badges = 7, strict = true,
  plan = "Arbok intimidates, glares and poisons, Vileplume puts one to sleep and drains, Honchkrow breaks",
  { "ARBOK", item = "SITRUS_BERRY", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "GLARE", "POISON_FANG", "CRUNCH", "EARTHQUAKE" } },
  { "VILEPLUME", item = "BLACK_SLUDGE", ability = "CHLOROPHYLL", nature = "CALM",
    moves = { "SLEEP_POWDER", "GIGA_DRAIN", "SLUDGE_BOMB", "DAZZLINGLEAM" } },
  { "HONCHKROW", item = "EXPERT_BELT", ability = "MOXIE", nature = "ADAMANT",
    moves = { "BRAVE_BIRD", "SUCKER_PUNCH", "STEEL_WING", "ROOST" } },
}

-- Giovanni's armored Mewtwo: Calm Mind for Nasty Plot (not played).
T.GIOVANNI1 = {
  badges = 4, strict = true,
  plan = "Mewtwo in its armor Calm Minds and breaks",
  { "MEWTWO", item = "ARMOR_SUIT", ability = "PRESSURE", nature = "TIMID",
    moves = { "CALM_MIND", "PSYSTRIKE", "SHADOW_BALL", "AURA_SPHERE" } },
}

T.GIOVANNI2 = {
  badges = 16, strict = true,
  plan = "Nidoking breaks with Sheer Force, Tyranitar tanks with an Assault Vest, Honchkrow"
    .. " paralyses and breaks, Kangaskhan hits twice, Rhydon sets up, Nidoqueen finishes",
  { "NIDOKING", item = "LIFE_ORB", ability = "SHEER_FORCE", nature = "MODEST",
    moves = { "EARTH_POWER", "SLUDGE_BOMB", "ICE_BEAM", "THUNDERBOLT" } },
  { "TYRANITAR", item = "ASSAULT_VEST", ability = "SAND_STREAM", nature = "ADAMANT",
    moves = { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "FIRE_PUNCH" } },
  { "HONCHKROW", item = "FOCUS_SASH", ability = "MOXIE", nature = "ADAMANT",
    moves = { "BRAVE_BIRD", "SUCKER_PUNCH", "STEEL_WING", "THUNDER_WAVE" } },
  { "KANGASKHAN", item = "SITRUS_BERRY", ability = "PARENTAL_BOND", nature = "ADAMANT",
    moves = { "BODY_SLAM", "EARTHQUAKE", "SUCKER_PUNCH", "ICE_PUNCH" } },
  { "RHYDON", item = "EVIOLITE", ability = "SOLID_ROCK", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "EARTHQUAKE", "STONE_EDGE", "MEGAHORN" } },
  { "NIDOQUEEN", item = "LEFTOVERS", ability = "SHEER_FORCE", nature = "MODEST",
    moves = { "EARTH_POWER", "SLUDGE_BOMB", "ICE_BEAM", "FLAMETHROWER" } },
}

return T
