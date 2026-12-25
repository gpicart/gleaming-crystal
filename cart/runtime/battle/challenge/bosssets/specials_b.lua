-- The special characters after the League, on Hard and Ultra (boss-sets
-- plan, PR 5, second half): the Battle Tower's guests and their rematches,
-- the professors, the Pokemon League's old faces, the Kanto and Sevii
-- characters of Polished's (Cynthia, Steven, Lawrence...).  The format is
-- BossSets.lua's.  Every team keeps its species (each character's team is
-- who it is); the sets, items, natures and abilities are ours.
local T = {}

local function copy(team, over)
  local out = {}
  for k, v in pairs(team) do
    if type(k) ~= "number" then out[k] = v end
  end
  for i, row in ipairs(team) do
    local r = {}
    for k, v in pairs(row) do r[k] = v end
    out[i] = r
  end
  for k, v in pairs(over or {}) do out[k] = v end
  return out
end

-- ------------------------------------------------------------ Agatha
-- Soul House, Lavender; the rematch at the Fighting Dojo.  Misdreavus's
-- Perish Song with Mean Look is her one trap.
T.AGATHA1 = {
  badges = 8,
  plan = "Gengar burns and holds a Focus Sash, Crobat pivots, Misdreavus traps and sings the perish song,"
    .. " Marowak swords-dances and picks off with Shadow Sneak, Arbok paralyses, the last Gengar sweeps",
  { "GENGAR", item = "FOCUS_SASH", ability = "CURSED_BODY", nature = "TIMID",
    moves = { "WILL_O_WISP", "HEX", "SLUDGE_BOMB", "DESTINY_BOND" } },
  { "CROBAT", item = "SHARP_BEAK", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "POISON_JAB", "U_TURN", "ROOST" } },
  { "MISDREAVUS", item = "EVIOLITE", ability = "LEVITATE", nature = "BOLD",
    moves = { "PERISH_SONG", "MEAN_LOOK", "PROTECT", "PAIN_SPLIT" } },
  { "MAROWAK", item = "THICK_CLUB", ability = "ROCK_HEAD", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "FIRE_PUNCH", "SHADOW_SNEAK", "EARTHQUAKE" } },
  { "ARBOK", item = "POISON_BARB", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "GLARE", "GUNK_SHOT", "CRUNCH", "EARTHQUAKE" } },
  { "GENGAR", item = "LIFE_ORB", ability = "CURSED_BODY", nature = "TIMID",
    moves = { "SHADOW_BALL", "SLUDGE_BOMB", "FOCUS_BLAST", "THUNDERBOLT" } },
}
T.AGATHA2 = copy(T.AGATHA1, { badges = 16,
  plan = "Gengar burns and holds a Focus Sash, Crobat pivots, Mismagius traps and sings the perish song,"
    .. " Marowak swords-dances and picks off with Shadow Sneak, Arbok paralyses, the last Gengar sweeps" })
T.AGATHA2[4].form, T.AGATHA2[4].was, T.AGATHA2[4].kept = "ALOLAN_FORM", "TYPHLOSION", true
T.AGATHA2[4].why = "her Marowak of the first battle; 3.3.0 gives the slot to a Hisuian Typhlosion"
T.AGATHA2[3] = { "MISMAGIUS", item = "LEFTOVERS", ability = "LEVITATE", nature = "BOLD",
  moves = { "PERISH_SONG", "MEAN_LOOK", "PROTECT", "SHADOW_BALL" } }

-- ------------------------------------------------------------ Anabel
-- The Battle Tower's Salon Maiden, her second battle.
T.ANABEL2 = {
  order = { 2, 1, 3, 4, 5, 6 },
  badges = 16,
  plan = "Snorlax curses up, Slowking paralyses, Blastoise fires its launcher moves, Bellossom puts one"
    .. " to sleep and seeds, Politoed brings the rain, Mr. Mime calms its mind behind Filter",
  { "SNORLAX", item = "LEFTOVERS", ability = "THICK_FAT", nature = "CAREFUL",
    moves = { "CURSE", "BODY_SLAM", "EARTHQUAKE", "CRUNCH" } },
  { "SLOWKING", item = "MYSTIC_WATER", ability = "REGENERATOR", nature = "MODEST",
    moves = { "THUNDER_WAVE", "SCALD", "PSYCHIC_M", "FIRE_BLAST" } },
  { "BLASTOISE", item = "WISE_GLASSES", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "WATER_PULSE", "AURA_SPHERE", "DARK_PULSE", "ICE_BEAM" } },
  { "BELLOSSOM", item = "MIRACLE_SEED", ability = "CHLOROPHYLL", nature = "BOLD",
    moves = { "SLEEP_POWDER", "LEECH_SEED", "GIGA_DRAIN", "MOONBLAST" } },
  { "POLITOED", item = "DAMP_ROCK", ability = "DRIZZLE", nature = "MODEST",
    moves = { "SURF", "ICE_BEAM", "FOCUS_BLAST", "ENCORE" } },
  { "MR__MIME", item = "LIFE_ORB", ability = "FILTER", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "DAZZLINGLEAM", "FOCUS_BLAST" } },
}

-- ------------------------------------------------------------ Bill
-- Bill's House: the Eeveelutions and his Porygon2.
T.BILL_T1 = {
  badges = 16,
  plan = "Vaporeon stalls with Toxic and Hazes boosts, Jolteon paralyses fast, Flareon hits hard with"
    .. " a Choice Band, Leafeon swords-dances, Glaceon calms its mind, Porygon2 closes behind Eviolite",
  { "VAPOREON", item = "LEFTOVERS", ability = "WATER_ABSORB", nature = "BOLD",
    moves = { "SCALD", "TOXIC", "PROTECT", "HAZE" } },
  { "JOLTEON", item = "MAGNET", ability = "VOLT_ABSORB", nature = "TIMID",
    moves = { "THUNDER_WAVE", "THUNDERBOLT", "SHADOW_BALL", "HYPER_VOICE" } },
  { "FLAREON", item = "CHOICE_BAND", ability = "FLASH_FIRE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "DOUBLE_EDGE", "IRON_TAIL", "QUICK_ATTACK" } },
  { "LEAFEON", item = "MIRACLE_SEED", ability = "LEAF_GUARD", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "SEED_BOMB", "X_SCISSOR", "KNOCK_OFF" } },
  { "GLACEON", item = "NEVERMELTICE", ability = "ICE_BODY", nature = "MODEST",
    moves = { "CALM_MIND", "ICE_BEAM", "SHADOW_BALL", "WATER_PULSE" } },
  { "PORYGON2", item = "EVIOLITE", ability = "DOWNLOAD", nature = "MODEST",
    moves = { "TRI_ATTACK", "ICE_BEAM", "THUNDERBOLT", "RECOVER" } },
}

-- ------------------------------------------------------------ Blanche
-- Team Mystic's leader (the Rocket Hideout, Celadon University).
T.BLANCHE1 = {
  badges = 16,
  plan = "Vaporeon stalls, Lapras confuses and hits wide, Blastoise fires its launcher moves, Jynx sings"
    .. " one asleep, Starmie hits fast, Articuno sets Reflect and Roosts",
  { "VAPOREON", item = "LEFTOVERS", ability = "WATER_ABSORB", nature = "BOLD",
    moves = { "SCALD", "ICE_BEAM", "TOXIC", "PROTECT" } },
  { "LAPRAS", item = "EXPERT_BELT", ability = "WATER_ABSORB", nature = "MODEST",
    moves = { "SURF", "ICE_BEAM", "THUNDERBOLT", "CONFUSE_RAY" } },
  { "BLASTOISE", item = "WISE_GLASSES", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "WATER_PULSE", "AURA_SPHERE", "DARK_PULSE", "ICE_BEAM" } },
  { "JYNX", item = "TWISTEDSPOON", ability = "DRY_SKIN", nature = "TIMID",
    moves = { "SING", "ICE_BEAM", "PSYCHIC_M", "FOCUS_BLAST" } },
  { "STARMIE", item = "LIFE_ORB", ability = "ANALYTIC", nature = "TIMID",
    moves = { "HYDRO_PUMP", "PSYCHIC_M", "THUNDERBOLT", "RECOVER" } },
  { "ARTICUNO", item = "NEVERMELTICE", ability = "PRESSURE", nature = "MODEST",
    moves = { "ICE_BEAM", "AIR_SLASH", "REFLECT", "ROOST" } },
}

-- ------------------------------------------------------------ Buck
-- Cinnabar Volcano, then the Battle Tower.  Forretress's Spikes and
-- Skarmory's Roar work together.
T.BUCK1 = {
  badges = 16,
  plan = "Umbreon poisons, confuses and hits with the foe's Attack (Foul Play), Golem (Alolan) hits and explodes,"
    .. " Poliwrath bulks up, Forretress lays Spikes, Skarmory Roars the player over them, Steelix curses"
    .. " up",
  { "UMBREON", item = "LEFTOVERS", ability = "INNER_FOCUS", nature = "CALM",
    moves = { "TOXIC", "PROTECT", "CONFUSE_RAY", "FOUL_PLAY" } },
  { "GOLEM", item = "HARD_STONE", ability = "STURDY", nature = "ADAMANT",
    moves = { "EARTHQUAKE", "STONE_EDGE", "THUNDERPUNCH", "EXPLOSION" } },
  { "POLIWRATH", item = "SITRUS_BERRY", ability = "WATER_ABSORB", nature = "ADAMANT",
    moves = { "BULK_UP", "WATERFALL", "DRAIN_PUNCH", "ICE_PUNCH" } },
  { "FORRETRESS", item = "ROCKY_HELMET", ability = "STURDY", nature = "RELAXED",
    moves = { "SPIKES", "IRON_HEAD", "RAPID_SPIN", "EXPLOSION" } },
  { "SKARMORY", item = "METAL_COAT", ability = "STURDY", nature = "IMPISH",
    moves = { "ROAR", "ROOST", "DRILL_PECK", "IRON_HEAD" } },
  { "STEELIX", item = "MUSCLE_BAND", ability = "STURDY", nature = "IMPISH",
    moves = { "CURSE", "IRON_HEAD", "EARTHQUAKE", "STONE_EDGE" } },
}
T.BUCK2 = {
  badges = 16,
  plan = "Golem hits and explodes, Poliwrath bulks up, Forretress lays Spikes, Skarmory Roars the player"
    .. " over them, Steelix curses up, Cloyster closes with Skill Link",
  copy({ T.BUCK1[2] })[1], copy({ T.BUCK1[3] })[1], copy({ T.BUCK1[4] })[1], copy({ T.BUCK1[5] })[1],
  copy({ T.BUCK1[6] })[1],
  { "CLOYSTER", item = "NEVERMELTICE", ability = "SKILL_LINK", nature = "ADAMANT",
    moves = { "ICICLE_CRASH", "ROCK_BLAST", "ICE_SHARD", "EXPLOSION" } },
}

-- ------------------------------------------------------------ Caitlin
-- Beautiful Beach's villa.
T.CAITLIN1 = {
  badges = 12,
  plan = "Espeon calms its mind behind Magic Bounce, Xatu sets Reflect, Starmie hits fast, Jynx sings"
    .. " one asleep, Alakazam fires a Choice Specs, Hypno paralyses",
  { "ESPEON", item = "TWISTEDSPOON", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "SHADOW_BALL", "DAZZLINGLEAM" } },
  { "XATU", item = "LEFTOVERS", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "REFLECT", "ROOST", "PSYCHIC_M", "AIR_SLASH" } },
  { "STARMIE", item = "EXPERT_BELT", ability = "ANALYTIC", nature = "TIMID",
    moves = { "HYDRO_PUMP", "PSYCHIC_M", "THUNDERBOLT", "RECOVER" } },
  { "JYNX", item = "NEVERMELTICE", ability = "DRY_SKIN", nature = "TIMID",
    moves = { "SING", "ICE_BEAM", "PSYCHIC_M", "FOCUS_BLAST" } },
  { "ALAKAZAM", item = "CHOICE_SPECS", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "PSYCHIC_M", "FOCUS_BLAST", "SHADOW_BALL", "ENERGY_BALL" } },
  { "HYPNO", item = "WISE_GLASSES", ability = "INNER_FOCUS", nature = "MODEST",
    moves = { "THUNDER_WAVE", "PSYCHIC_M", "SHADOW_BALL", "FOCUS_BLAST" } },
}

-- ------------------------------------------------------------ Candela
-- Team Valor's leader.
T.CANDELA1 = {
  badges = 16,
  plan = "Flareon hits hard with a Choice Band, Magmar burns, Charizard swords-dances, Dragonite"
    .. " dragon-dances behind Multiscale, Arcanine intimidates and strikes first, Moltres Roosts",
  { "FLAREON", item = "CHOICE_BAND", ability = "FLASH_FIRE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "DOUBLE_EDGE", "IRON_TAIL", "QUICK_ATTACK" } },
  { "MAGMAR", item = "EVIOLITE", ability = "FLAME_BODY", nature = "MODEST",
    moves = { "FLAMETHROWER", "FOCUS_BLAST", "PSYCHIC_M", "WILL_O_WISP" } },
  { "CHARIZARD", item = "LIFE_ORB", ability = "BLAZE", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "FLARE_BLITZ", "EARTHQUAKE", "DRAGON_CLAW" } },
  { "DRAGONITE", item = "LUM_BERRY", ability = "MULTISCALE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "OUTRAGE", "EXTREMESPEED", "EARTHQUAKE" } },
  { "ARCANINE", item = "CHARCOAL", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "CLOSE_COMBAT", "CRUNCH" } },
  { "MOLTRES", item = "SHARP_BEAK", ability = "PRESSURE", nature = "MODEST",
    moves = { "FLAMETHROWER", "AIR_SLASH", "ROOST", "ROAR" } },
}

-- ------------------------------------------------------------ Cheryl
-- The Battle Tower: the healer's team grown up.  Wobbuffet's Shadow Tag is
-- her one trap.
T.CHERYL2 = {
  badges = 12,
  plan = "Blissey stalls with Toxic and Seismic Toss, Nidoqueen hits wide with Sheer Force, Clefable"
    .. " Encores, Wigglytuff curses up, Azumarill hits hard with Huge Power, Wobbuffet traps and reflects",
  { "BLISSEY", item = "LEFTOVERS", ability = "NATURAL_CURE", nature = "BOLD",
    moves = { "SEISMIC_TOSS", "TOXIC", "PROTECT", "FRESH_SNACK" } },
  { "NIDOQUEEN", item = "LIFE_ORB", ability = "SHEER_FORCE", nature = "MODEST",
    moves = { "EARTH_POWER", "SLUDGE_BOMB", "ICE_BEAM", "FLAMETHROWER" } },
  { "CLEFABLE", item = "FAIRYFEATHER", ability = "MAGIC_GUARD", nature = "BOLD",
    moves = { "ENCORE", "DAZZLINGLEAM", "FLAMETHROWER", "HEALINGLIGHT" } },
  { "WIGGLYTUFF", item = "SITRUS_BERRY", ability = "COMPETITIVE", nature = "ADAMANT",
    moves = { "CURSE", "PLAY_ROUGH", "BODY_SLAM", "FIRE_PUNCH" } },
  { "AZUMARILL", item = "CHOICE_BAND", ability = "HUGE_POWER", nature = "ADAMANT",
    moves = { "AQUA_JET", "PLAY_ROUGH", "WATERFALL", "KNOCK_OFF" } },
  { "WOBBUFFET", item = "ROCKY_HELMET", ability = "SHADOW_TAG", nature = "BOLD",
    moves = { "COUNTER", "MIRROR_COAT", "ENCORE", "DESTINY_BOND" } },
}
T.CHERYL3 = copy(T.CHERYL2, { badges = 16 })

-- ------------------------------------------------------------ Cynthia
-- The Mystri Stage, then the Sinjoh Ruins' house.
T.CYNTHIA1 = {
  badges = 16,
  plan = "Togekiss paralyses and flinches with Serene Grace, Leafeon swords-dances, Electivire hits"
    .. " wide, Yanmega speeds up behind Protect, Ursaluna bulks up, Gliscor swords-dances and Roosts",
  { "TOGEKISS", item = "LEFTOVERS", ability = "SERENE_GRACE", nature = "TIMID",
    moves = { "AIR_SLASH", "AURA_SPHERE", "THUNDER_WAVE", "FRESH_SNACK" } },
  { "LEAFEON", item = "LIFE_ORB", ability = "LEAF_GUARD", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "SEED_BOMB", "X_SCISSOR", "KNOCK_OFF" } },
  { "ELECTIVIRE", item = "EXPERT_BELT", ability = "MOTOR_DRIVE", nature = "ADAMANT",
    moves = { "THUNDERPUNCH", "CROSS_CHOP", "ICE_PUNCH", "EARTHQUAKE" } },
  { "YANMEGA", item = "WISE_GLASSES", ability = "SPEED_BOOST", nature = "MODEST",
    moves = { "PROTECT", "BUG_BUZZ", "AIR_SLASH", "ANCIENTPOWER" } },
  { "URSALUNA", item = "MUSCLE_BAND", ability = "GUTS", nature = "ADAMANT",
    moves = { "BULK_UP", "EARTHQUAKE", "PLAY_ROUGH", "CRUNCH" } },
  { "GLISCOR", item = "SOFT_SAND", ability = "HYPER_CUTTER", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "EARTHQUAKE", "KNOCK_OFF", "ROOST" } },
}
T.CYNTHIA2 = copy(T.CYNTHIA1)
T.CYNTHIA2.plan = "Togekiss paralyses and flinches with Serene Grace, Leafeon swords-dances, Electivire hits"
  .. " wide, Yanmega speeds up behind Protect, Kingdra dragon-dances, Gliscor swords-dances and Roosts"
T.CYNTHIA2[5] = { "KINGDRA", item = "LUM_BERRY", ability = "SNIPER", nature = "ADAMANT",
  moves = { "DRAGON_DANCE", "OUTRAGE", "WATERFALL", "IRON_HEAD" } }

-- ------------------------------------------------------------ Darach
-- Beautiful Beach's villa, Caitlin's butler.
T.DARACH1 = {
  badges = 12,
  plan = "Nidoqueen hits wide with Sheer Force, Heracross hits hard with a Choice Band, Blastoise fires"
    .. " its launcher moves, Farfetch'd swords-dances with its Leek, Mismagius burns, Houndoom closes",
  { "NIDOQUEEN", item = "EXPERT_BELT", ability = "SHEER_FORCE", nature = "MODEST",
    moves = { "EARTH_POWER", "SLUDGE_BOMB", "ICE_BEAM", "FLAMETHROWER" } },
  { "HERACROSS", item = "CHOICE_BAND", ability = "GUTS", nature = "JOLLY",
    moves = { "CLOSE_COMBAT", "MEGAHORN", "STONE_EDGE", "KNOCK_OFF" } },
  { "BLASTOISE", item = "WISE_GLASSES", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "WATER_PULSE", "AURA_SPHERE", "DARK_PULSE", "ICE_BEAM" } },
  { "FARFETCH_D", item = "LEEK", ability = "INNER_FOCUS", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "BRAVE_BIRD", "HI_JUMP_KICK", "KNOCK_OFF" } },
  { "MISMAGIUS", item = "LEFTOVERS", ability = "LEVITATE", nature = "TIMID",
    moves = { "SHADOW_BALL", "DAZZLINGLEAM", "WILL_O_WISP", "PAIN_SPLIT" } },
  { "HOUNDOOM", item = "LIFE_ORB", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "FIRE_BLAST", "DARK_PULSE", "SLUDGE_BOMB", "SUCKER_PUNCH" } },
}

-- ------------------------------------------------------------ Flannery
-- The Safari Zone's rest house.
T.FLANNERY1 = {
  badges = 16,
  plan = "Magcargo walls, burns with Lava Plume and Recovers, Arcanine intimidates and hits with a Choice"
    .. " Band, Houndoom hits specially, Rapidash swords-dances, Ninetales brings the sun for Solar Beam,"
    .. " Magmortar closes",
  { "MAGCARGO", item = "LEFTOVERS", ability = "FLAME_BODY", nature = "MODEST",
    moves = { "LAVA_PLUME", "EARTH_POWER", "ANCIENTPOWER", "RECOVER" } },
  { "ARCANINE", item = "CHOICE_BAND", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "CLOSE_COMBAT", "CRUNCH" } },
  { "HOUNDOOM", item = "LIFE_ORB", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "FIRE_BLAST", "DARK_PULSE", "SLUDGE_BOMB", "SUCKER_PUNCH" } },
  { "RAPIDASH", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "FLARE_BLITZ", "MEGAHORN", "PLAY_ROUGH" } },
  { "NINETALES", item = "WISE_GLASSES", ability = "DROUGHT", nature = "TIMID",
    moves = { "FIRE_BLAST", "SOLAR_BEAM", "SHADOW_BALL", "WILL_O_WISP" } },
  { "MAGMORTAR", item = "EXPERT_BELT", ability = "FLAME_BODY", nature = "MODEST",
    moves = { "FIRE_BLAST", "THUNDERBOLT", "FOCUS_BLAST", "PSYCHIC_M" } },
}
T.FLANNERY2 = copy(T.FLANNERY1)

-- ------------------------------------------------------------ Imakuni?
-- Celadon University.  His six stay, odd as they are.
T.IMAKUNI1 = {
  badges = 16,
  plan = "Golduck calms its mind, Slowbro sets Trick Room, Hypno paralyses, Farfetch'd swords-dances,"
    .. " Dodrio hits with a Choice Band, Wobbuffet traps and reflects",
  { "GOLDUCK", item = "WISE_GLASSES", ability = "CLOUD_NINE", nature = "MODEST",
    moves = { "CALM_MIND", "SCALD", "PSYCHIC_M", "ICE_BEAM" } },
  { "SLOWBRO", item = "TWISTEDSPOON", ability = "REGENERATOR", nature = "QUIET",
    moves = { "TRICK_ROOM", "SCALD", "PSYCHIC_M", "FIRE_BLAST" } },
  { "HYPNO", item = "SITRUS_BERRY", ability = "INNER_FOCUS", nature = "CALM",
    moves = { "THUNDER_WAVE", "PSYCHIC_M", "SHADOW_BALL", "FOCUS_BLAST" } },
  { "FARFETCH_D", item = "LEEK", ability = "INNER_FOCUS", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "BRAVE_BIRD", "HI_JUMP_KICK", "KNOCK_OFF" } },
  { "DODRIO", item = "CHOICE_BAND", ability = "EARLY_BIRD", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "HI_JUMP_KICK", "KNOCK_OFF", "QUICK_ATTACK" } },
  { "WOBBUFFET", item = "LEFTOVERS", ability = "SHADOW_TAG", nature = "BOLD",
    moves = { "COUNTER", "MIRROR_COAT", "ENCORE", "DESTINY_BOND" } },
}

-- ------------------------------------------------------------ Larry
-- Shamouti Island's Tourist Center (3.3.0 put him in Katy's place): the
-- Normal type, plain and well covered.
T.LARRY1 = {
  badges = 12,
  plan = "Tauros covers what walls Normal with Sheer Force, Fearow dives and pivots, Arcanine bands,"
    .. " Raticate and Ursaring swords-dance, Dudunsparce paralyses and dances",
  { "TAUROS", item = "LIFE_ORB", ability = "SHEER_FORCE", nature = "JOLLY",
    moves = { "BODY_SLAM", "EARTHQUAKE", "ROCK_SLIDE", "ZEN_HEADBUTT" } },
  { "FEAROW", item = "SHARP_BEAK", ability = "SNIPER", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "DOUBLE_EDGE", "U_TURN", "ROOST" } },
  { "ARCANINE", item = "CHOICE_BAND", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "WILD_CHARGE", "CLOSE_COMBAT" } },
  { "RATICATE", item = "SITRUS_BERRY", ability = "THICK_FAT", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "CRUNCH", "BODY_SLAM", "SUCKER_PUNCH" } },
  { "URSARING", item = "EVIOLITE", ability = "GUTS", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "BODY_SLAM", "EARTHQUAKE", "CRUNCH" } },
  { "DUDUNSPARCE", item = "LEFTOVERS", ability = "SERENE_GRACE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "BODY_SLAM", "EARTHQUAKE", "ROOST" } },
}
T.LARRY2 = copy(T.LARRY1, { badges = 16 })
T.LARRY2[5] = { "URSALUNA", item = "MUSCLE_BAND", ability = "GUTS", nature = "ADAMANT",
  moves = { "SWORDS_DANCE", "BODY_SLAM", "EARTHQUAKE", "CRUNCH" } }

-- ------------------------------------------------------------ Kukui
-- Route 22, his Alolan team.
T.KUKUI1 = {
  badges = 16,
  plan = "Marowak swords-dances, Ninetales brings hail and calms its mind, Magnezone traps Steel"
    .. " with Magnet Pull, Snorlax curses up, Raticate hits first, Exeggutor sets Trick Room and closes",
  { "MAROWAK", item = "THICK_CLUB", ability = "ROCK_HEAD", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "EARTHQUAKE", "STONE_EDGE", "FIRE_PUNCH" } },
  { "NINETALES", item = "NEVERMELTICE", ability = "SNOW_WARNING", nature = "TIMID",
    moves = { "CALM_MIND", "ICE_BEAM", "DAZZLINGLEAM", "SHADOW_BALL" } },
  { "MAGNEZONE", item = "MAGNET", ability = "MAGNET_PULL", nature = "MODEST",
    moves = { "THUNDERBOLT", "FLASH_CANNON", "THUNDER_WAVE", "TRI_ATTACK" } },
  { "SNORLAX", item = "LEFTOVERS", ability = "THICK_FAT", nature = "CAREFUL",
    moves = { "CURSE", "BODY_SLAM", "EARTHQUAKE", "CRUNCH" } },
  { "RATICATE", item = "MUSCLE_BAND", ability = "HUSTLE", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "SUCKER_PUNCH", "DOUBLE_EDGE", "CRUNCH" } },
  { "EXEGGUTOR", item = "LIFE_ORB", ability = "HARVEST", nature = "MODEST",
    moves = { "TRICK_ROOM", "DRAGON_PULSE", "ENERGY_BALL", "FLAMETHROWER" } },
}
T.KUKUI2 = copy(T.KUKUI1)
T.KUKUI2[5] = { "MUK", item = "BLACKGLASSES", ability = "POISON_TOUCH", nature = "ADAMANT",
  moves = { "CURSE", "GUNK_SHOT", "KNOCK_OFF", "FIRE_PUNCH" } }
T.KUKUI2.plan = "Marowak swords-dances, Ninetales brings hail, Magnezone paralyses and hits, Snorlax"
  .. " curses up, Muk curses too, Exeggutor closes"

-- ------------------------------------------------------------ Lawrence
-- Shamouti's Shrine Ruins, then Faraway Island.  The legendary birds stay.
T.LAWRENCE1 = {
  badges = 16,
  plan = "Articuno sets Reflect and Roosts, Charizard swords-dances, Dragonite dragon-dances behind"
    .. " Multiscale, Tyranitar hits hard, Honchkrow threatens Sucker Punch, Zapdos closes",
  { "ARTICUNO", item = "LEFTOVERS", ability = "PRESSURE", nature = "BOLD",
    moves = { "REFLECT", "ROOST", "ICE_BEAM", "AIR_SLASH" } },
  { "CHARIZARD", item = "LIFE_ORB", ability = "BLAZE", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "FLARE_BLITZ", "DRAGON_CLAW", "EARTHQUAKE" } },
  { "DRAGONITE", item = "LUM_BERRY", ability = "MULTISCALE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "OUTRAGE", "EXTREMESPEED", "EARTHQUAKE" } },
  { "TYRANITAR", item = "CHOICE_BAND", ability = "SAND_STREAM", nature = "ADAMANT",
    moves = { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
  { "HONCHKROW", item = "SHARP_BEAK", ability = "MOXIE", nature = "ADAMANT",
    moves = { "BRAVE_BIRD", "SUCKER_PUNCH", "PURSUIT", "ROOST" } },
  { "ZAPDOS", item = "MAGNET", ability = "PRESSURE", nature = "TIMID",
    moves = { "THUNDERBOLT", "EXTRASENSORY", "ANCIENTPOWER", "ROOST" } },
}
T.LAWRENCE2 = copy(T.LAWRENCE1)
T.LAWRENCE2[5] = { "PORYGON_Z", item = "CHOICE_SPECS", ability = "ADAPTABILITY", nature = "TIMID",
  moves = { "TRI_ATTACK", "DARK_PULSE", "THUNDERBOLT", "ICE_BEAM" } }
T.LAWRENCE2.plan = "Articuno sets Reflect and Roosts, Charizard swords-dances, Dragonite dragon-dances behind"
  .. " Multiscale, Tyranitar hits hard, Porygon-Z fires a Choice Specs, Zapdos closes"

-- ------------------------------------------------------------ Lorelei
-- Her rematches: the Ice Path again, and the Fighting Dojo.  As her first
-- team, grown: hail, Toxic, Spikes, Trick Room, one sleep.
T.LORELEI3 = {
  badges = 12,
  plan = "Dewgong stalls with Toxic, Cloyster lays Spikes and explodes, Slowbro sets Trick Room,"
    .. " Glaceon brings hail and fires Ice Beam behind Calm Mind, Jynx sings one asleep, Lapras finishes",
  { "DEWGONG", item = "LEFTOVERS", ability = "THICK_FAT", nature = "CALM",
    moves = { "TOXIC", "PROTECT", "ICE_BEAM", "SURF" } },
  { "CLOYSTER", item = "SITRUS_BERRY", ability = "SKILL_LINK", nature = "ADAMANT",
    moves = { "SPIKES", "ICICLE_CRASH", "ROCK_BLAST", "EXPLOSION" } },
  { "SLOWBRO", item = "TWISTEDSPOON", ability = "REGENERATOR", nature = "QUIET",
    moves = { "TRICK_ROOM", "SCALD", "PSYCHIC_M", "ICE_BEAM" } },
  { "GLACEON", item = "NEVERMELTICE", ability = "SNOW_WARNING", nature = "MODEST",
    moves = { "CALM_MIND", "ICE_BEAM", "SHADOW_BALL", "WATER_PULSE" } },
  { "JYNX", item = "WISE_GLASSES", ability = "DRY_SKIN", nature = "MODEST",
    moves = { "SING", "ICE_BEAM", "PSYCHIC_M", "FOCUS_BLAST" } },
  { "LAPRAS", item = "MYSTIC_WATER", ability = "WATER_ABSORB", nature = "QUIET",
    moves = { "SURF", "ICE_BEAM", "THUNDERBOLT", "CONFUSE_RAY" } },
}
T.LORELEI2 = copy(T.LORELEI3, { badges = 16 })

-- ------------------------------------------------------------ Marley
-- The Battle Tower.
T.MARLEY2 = {
  badges = 12,
  plan = "Arcanine intimidates and burns, Pidgeot never misses a Hurricane, Raichu paralyses and hits, Crobat"
    .. " pivots, Electrode explodes, Aerodactyl hits hard to finish",
  { "ARCANINE", item = "CHARCOAL", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "CLOSE_COMBAT", "WILL_O_WISP" } },
  { "PIDGEOT", item = "SHARP_BEAK", ability = "NO_GUARD", nature = "TIMID",
    moves = { "HURRICANE", "HYPER_VOICE", "U_TURN", "ROOST" } },
  { "RAICHU", item = "MAGNET", ability = "LIGHTNING_ROD", nature = "TIMID",
    moves = { "THUNDER_WAVE", "THUNDERBOLT", "FOCUS_BLAST", "ENCORE" } },
  { "CROBAT", item = "LIFE_ORB", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "POISON_JAB", "U_TURN", "ROOST" } },
  { "ELECTRODE", item = "SITRUS_BERRY", ability = "AFTERMATH", nature = "HASTY",
    moves = { "THUNDERBOLT", "REFLECT", "EXPLOSION", "TOXIC" } },
  { "AERODACTYL", item = "CHOICE_BAND", ability = "ROCK_HEAD", nature = "JOLLY",
    moves = { "STONE_EDGE", "DOUBLE_EDGE", "EARTHQUAKE", "CRUNCH" } },
}
T.MARLEY3 = copy(T.MARLEY2, { badges = 16 })

-- ------------------------------------------------------------ Marlon
-- Route 41's rematches.  Rain as in his first battle.
T.MARLON2 = {
  badges = 12,
  plan = "Quagsire ignores boosts and stalls, Tentacruel Hazes them away, Blastoise brings the rain,"
    .. " Mantine swims fast in it, Starmie hits fast, Cloyster closes with Skill Link",
  { "QUAGSIRE", item = "LEFTOVERS", ability = "UNAWARE", nature = "IMPISH",
    moves = { "TOXIC", "RECOVER", "EARTHQUAKE", "WATERFALL" } },
  { "TENTACRUEL", item = "POISON_BARB", ability = "CLEAR_BODY", nature = "TIMID",
    moves = { "HAZE", "SLUDGE_BOMB", "SURF", "GIGA_DRAIN" } },
  { "BLASTOISE", item = "DAMP_ROCK", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "RAIN_DANCE", "WATER_PULSE", "AURA_SPHERE", "DARK_PULSE" } },
  { "MANTINE", item = "MYSTIC_WATER", ability = "SWIFT_SWIM", nature = "MODEST",
    moves = { "HYDRO_PUMP", "ICE_BEAM", "AIR_SLASH", "ROOST" } },
  { "STARMIE", item = "LIFE_ORB", ability = "ANALYTIC", nature = "TIMID",
    moves = { "HYDRO_PUMP", "PSYCHIC_M", "THUNDERBOLT", "RECOVER" } },
  { "CLOYSTER", item = "NEVERMELTICE", ability = "SKILL_LINK", nature = "ADAMANT",
    moves = { "ICICLE_CRASH", "ROCK_BLAST", "ICE_SHARD", "EXPLOSION" } },
}
T.MARLON3 = copy(T.MARLON2, { badges = 16, order = { 2, 3, 4, 5, 6, 1 } })

-- ------------------------------------------------------------ Maylene
-- The Celadon Cafe.  The Hitmons and Machamp.
T.MAYLENE1 = {
  badges = 16,
  plan = "Hitmontop intimidates and spins, Hitmonlee breaks walls, Hitmonchan bulks up behind its"
    .. " punches, Electivire and Magmortar cover the Psychic and Flying answers, Machamp closes",
  { "HITMONTOP", item = "LEFTOVERS", ability = "INTIMIDATE", nature = "IMPISH",
    moves = { "BULK_UP", "CLOSE_COMBAT", "SUCKER_PUNCH", "RAPID_SPIN" } },
  { "HITMONLEE", item = "LIFE_ORB", ability = "RECKLESS", nature = "JOLLY",
    moves = { "HI_JUMP_KICK", "KNOCK_OFF", "STONE_EDGE", "MACH_PUNCH" } },
  { "HITMONCHAN", item = "MUSCLE_BAND", ability = "IRON_FIST", nature = "ADAMANT",
    moves = { "BULK_UP", "DRAIN_PUNCH", "ICE_PUNCH", "MACH_PUNCH" } },
  { "ELECTIVIRE", item = "EXPERT_BELT", ability = "MOTOR_DRIVE", nature = "ADAMANT",
    moves = { "THUNDERPUNCH", "CROSS_CHOP", "ICE_PUNCH", "EARTHQUAKE" } },
  { "MAGMORTAR", item = "WISE_GLASSES", ability = "FLAME_BODY", nature = "MODEST",
    moves = { "FIRE_BLAST", "THUNDERBOLT", "FOCUS_BLAST", "PSYCHIC_M" } },
  { "MACHAMP", item = "BLACK_BELT", ability = "NO_GUARD", nature = "ADAMANT",
    moves = { "DYNAMICPUNCH", "STONE_EDGE", "KNOCK_OFF", "BULLET_PUNCH" } },
}
T.MAYLENE2 = copy(T.MAYLENE1)

-- ------------------------------------------------------------ Mira
-- Scary Cave, then the Battle Tower.
T.MIRA1 = {
  badges = 12,
  plan = "Togekiss paralyses and flinches, Alakazam calms its mind, Magmortar burns, Vileplume puts one"
    .. " to sleep and seeds, Magnezone hits, Porygon-Z fires a Choice Specs",
  { "TOGEKISS", item = "LEFTOVERS", ability = "SERENE_GRACE", nature = "TIMID",
    moves = { "AIR_SLASH", "DAZZLINGLEAM", "THUNDER_WAVE", "FRESH_SNACK" } },
  { "ALAKAZAM", item = "TWISTEDSPOON", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "FOCUS_BLAST", "SHADOW_BALL" } },
  { "MAGMORTAR", item = "EXPERT_BELT", ability = "FLAME_BODY", nature = "MODEST",
    moves = { "FIRE_BLAST", "THUNDERBOLT", "FOCUS_BLAST", "WILL_O_WISP" } },
  { "VILEPLUME", item = "MIRACLE_SEED", ability = "CHLOROPHYLL", nature = "BOLD",
    moves = { "SLEEP_POWDER", "LEECH_SEED", "GIGA_DRAIN", "SLUDGE_BOMB" } },
  { "MAGNEZONE", item = "MAGNET", ability = "ANALYTIC", nature = "MODEST",
    moves = { "THUNDERBOLT", "FLASH_CANNON", "TRI_ATTACK", "MIRROR_COAT" } },
  { "PORYGON_Z", item = "CHOICE_SPECS", ability = "ADAPTABILITY", nature = "TIMID",
    moves = { "TRI_ATTACK", "ICE_BEAM", "THUNDERBOLT", "DARK_PULSE" } },
}
T.MIRA2 = {
  badges = 16,
  plan = "Alakazam calms its mind, Gengar burns, Vileplume puts one to sleep and seeds, Magmortar hits"
    .. " wide, Porygon-Z fires a Choice Specs, Magnezone closes",
  copy({ T.MIRA1[2] })[1],
  { "GENGAR", item = "LIFE_ORB", ability = "CURSED_BODY", nature = "TIMID",
    moves = { "SHADOW_BALL", "SLUDGE_BOMB", "FOCUS_BLAST", "WILL_O_WISP" } },
  copy({ T.MIRA1[4] })[1],
  { "MAGMORTAR", item = "EXPERT_BELT", ability = "FLAME_BODY", nature = "MODEST",
    moves = { "FIRE_BLAST", "THUNDERBOLT", "FOCUS_BLAST", "PSYCHIC_M" } },
  copy({ T.MIRA1[6] })[1],
  copy({ T.MIRA1[5] })[1],
}

-- ------------------------------------------------------------ Prof. Ivy
-- Her lab on Valencia Island.  Gyarados is her ace.
T.PROF_IVY1 = {
  badges = 16,
  plan = "Butterfree puts one to sleep, Politoed calms its mind, Victreebel swords-dances, Rhyperior"
    .. " hits hard, Nidoqueen hits wide with Sheer Force, Gyarados dragon-dances",
  { "BUTTERFREE", item = "WISE_GLASSES", ability = "TINTED_LENS", nature = "TIMID",
    moves = { "SLEEP_POWDER", "BUG_BUZZ", "PSYCHIC_M", "ENERGY_BALL" } },
  { "POLITOED", item = "SITRUS_BERRY", ability = "WATER_ABSORB", nature = "MODEST",
    moves = { "CALM_MIND", "SURF", "ICE_BEAM", "FOCUS_BLAST" } },
  { "VICTREEBEL", item = "MIRACLE_SEED", ability = "CHLOROPHYLL", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "POWER_WHIP", "POISON_JAB", "SUCKER_PUNCH" } },
  { "RHYPERIOR", item = "CHOICE_BAND", ability = "SOLID_ROCK", nature = "ADAMANT",
    moves = { "STONE_EDGE", "EARTHQUAKE", "MEGAHORN", "ICE_PUNCH" } },
  { "NIDOQUEEN", item = "LIFE_ORB", ability = "SHEER_FORCE", nature = "MODEST",
    moves = { "EARTH_POWER", "SLUDGE_BOMB", "ICE_BEAM", "FLAMETHROWER" } },
  { "GYARADOS", item = "LEFTOVERS", ability = "INTIMIDATE", nature = "JOLLY",
    moves = { "DRAGON_DANCE", "WATERFALL", "EARTHQUAKE", "CRUNCH" } },
}

-- ------------------------------------------------------------ Prof. Oak
-- His lab, after Red.  The three Kanto starters and his old team.
T.PROF_OAK1 = {
  badges = 16,
  plan = "Tauros scarfs and hits first, Dodrio strikes, Venusaur seeds and poisons, Charizard"
    .. " dragon-dances, Blastoise fires its launcher moves, Nidoking closes with Sheer Force",
  { "TAUROS", item = "CHOICE_SCARF", ability = "INTIMIDATE", nature = "JOLLY",
    moves = { "DOUBLE_EDGE", "EARTHQUAKE", "ZEN_HEADBUTT", "STONE_EDGE" } },
  { "DODRIO", item = "SHARP_BEAK", ability = "EARLY_BIRD", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "HI_JUMP_KICK", "KNOCK_OFF", "QUICK_ATTACK" } },
  { "VENUSAUR", item = "BIG_ROOT", ability = "CHLOROPHYLL", nature = "CALM",
    moves = { "LEECH_SEED", "TOXIC", "GIGA_DRAIN", "PROTECT" } },
  { "CHARIZARD", item = "LIFE_ORB", ability = "BLAZE", nature = "JOLLY",
    moves = { "DRAGON_DANCE", "FLARE_BLITZ", "DRAGON_CLAW", "EARTHQUAKE" } },
  { "BLASTOISE", item = "WISE_GLASSES", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "WATER_PULSE", "AURA_SPHERE", "DARK_PULSE", "ICE_BEAM" } },
  { "NIDOKING", item = "EXPERT_BELT", ability = "SHEER_FORCE", nature = "MODEST",
    moves = { "EARTH_POWER", "SLUDGE_BOMB", "ICE_BEAM", "THUNDERBOLT" } },
}

-- ------------------------------------------------------------ Rei
-- The Ecruteak Shrine's rematches.
T.REI2 = {
  badges = 12,
  plan = "Flareon hits hard with a Choice Band, Honchkrow threatens Sucker Punch, Noctowl hexes,"
    .. " Alakazam paralyses and hits, Rapidash swords-dances, Ninetales burns and closes",
  { "FLAREON", item = "CHOICE_BAND", ability = "FLASH_FIRE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "DOUBLE_EDGE", "IRON_TAIL", "QUICK_ATTACK" } },
  { "HONCHKROW", item = "BLACKGLASSES", ability = "MOXIE", nature = "ADAMANT",
    moves = { "BRAVE_BIRD", "SUCKER_PUNCH", "PURSUIT", "ROOST" } },
  { "NOCTOWL", item = "SPELL_TAG", ability = "TINTED_LENS", nature = "MODEST",
    moves = { "SHADOW_BALL", "PSYCHIC_M", "HURRICANE", "ROOST" } },
  { "ALAKAZAM", item = "WISE_GLASSES", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "THUNDER_WAVE", "PSYCHIC_M", "FOCUS_BLAST", "SHADOW_BALL" } },
  { "RAPIDASH", item = "LIFE_ORB", ability = "FLASH_FIRE", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "FLARE_BLITZ", "MEGAHORN", "POISON_JAB" } },
  { "NINETALES", item = "LEFTOVERS", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "WILL_O_WISP", "FLAMETHROWER", "SHADOW_BALL", "CALM_MIND" } },
}
T.REI3 = copy(T.REI2, { badges = 16 })

-- ------------------------------------------------------------ Riley
-- Dim Cave, then the Battle Tower.
T.RILEY1 = {
  badges = 12,
  plan = "Machamp hits through anything with No Guard, Dragonite dragon-dances behind Multiscale,"
    .. " Rhyperior swords-dances, Nidoking hits wide, Electivire covers, Mamoswine closes with Ice Shard",
  { "MACHAMP", item = "BLACK_BELT", ability = "NO_GUARD", nature = "ADAMANT",
    moves = { "DYNAMICPUNCH", "STONE_EDGE", "KNOCK_OFF", "BULLET_PUNCH" } },
  { "DRAGONITE", item = "LUM_BERRY", ability = "MULTISCALE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "OUTRAGE", "EXTREMESPEED", "EARTHQUAKE" } },
  { "RHYPERIOR", item = "LEFTOVERS", ability = "SOLID_ROCK", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "STONE_EDGE", "EARTHQUAKE", "MEGAHORN" } },
  { "NIDOKING", item = "LIFE_ORB", ability = "SHEER_FORCE", nature = "MODEST",
    moves = { "EARTH_POWER", "SLUDGE_BOMB", "ICE_BEAM", "THUNDERBOLT" } },
  { "ELECTIVIRE", item = "EXPERT_BELT", ability = "MOTOR_DRIVE", nature = "ADAMANT",
    moves = { "THUNDERPUNCH", "CROSS_CHOP", "ICE_PUNCH", "EARTHQUAKE" } },
  { "MAMOSWINE", item = "NEVERMELTICE", ability = "THICK_FAT", nature = "ADAMANT",
    moves = { "EARTHQUAKE", "ICICLE_CRASH", "ICE_SHARD", "STONE_EDGE" } },
}
T.RILEY2 = copy(T.RILEY1, { badges = 16 })

-- ------------------------------------------------------------ Spark
-- Team Instinct's leader.
T.SPARK_T1 = {
  badges = 16,
  plan = "Jolteon paralyses fast, Electabuzz hits wide behind Eviolite, Venusaur seeds and poisons,"
    .. " Snorlax curses up, Pikachu hits hard with its Light Ball, Zapdos Roosts and closes",
  { "JOLTEON", item = "MAGNET", ability = "VOLT_ABSORB", nature = "TIMID",
    moves = { "THUNDER_WAVE", "THUNDERBOLT", "SHADOW_BALL", "HYPER_VOICE" } },
  { "ELECTABUZZ", item = "EVIOLITE", ability = "STATIC", nature = "MODEST",
    moves = { "THUNDERBOLT", "FOCUS_BLAST", "PSYCHIC_M", "ICE_PUNCH" } },
  { "VENUSAUR", item = "BIG_ROOT", ability = "CHLOROPHYLL", nature = "CALM",
    moves = { "LEECH_SEED", "TOXIC", "GIGA_DRAIN", "PROTECT" } },
  { "SNORLAX", item = "LEFTOVERS", ability = "THICK_FAT", nature = "CAREFUL",
    moves = { "CURSE", "BODY_SLAM", "EARTHQUAKE", "CRUNCH" } },
  { "PIKACHU", form = "PIKACHU_SPARK_FORM", item = "LIGHT_BALL", ability = "LIGHTNING_ROD", nature = "HASTY",
    moves = { "THUNDERBOLT", "IRON_TAIL", "KNOCK_OFF", "QUICK_ATTACK" } },
  { "ZAPDOS", item = "MAGNET", ability = "PRESSURE", nature = "TIMID",
    moves = { "THUNDERBOLT", "EXTRASENSORY", "THUNDER_WAVE", "ROOST" } },
}

-- ------------------------------------------------------------ Steven
-- The Embedded Tower.  Skarmory's Spikes and the Steel and Rock wall.
T.STEVEN1 = {
  badges = 16,
  plan = "Skarmory lays Spikes and Roosts, Forretress spins and explodes, Blastoise fires its launcher"
    .. " moves, Sandslash swords-dances, Aerodactyl hits first, Steelix curses up",
  { "SKARMORY", item = "LEFTOVERS", ability = "STURDY", nature = "IMPISH",
    moves = { "SPIKES", "ROOST", "DRILL_PECK", "ROAR" } },
  { "FORRETRESS", item = "ROCKY_HELMET", ability = "STURDY", nature = "RELAXED",
    moves = { "RAPID_SPIN", "IRON_HEAD", "EARTHQUAKE", "EXPLOSION" } },
  { "BLASTOISE", item = "WISE_GLASSES", ability = "MEGA_LAUNCHER", nature = "MODEST",
    moves = { "WATER_PULSE", "AURA_SPHERE", "DARK_PULSE", "ICE_BEAM" } },
  { "SANDSLASH", item = "NEVERMELTICE", ability = "SLUSH_RUSH", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "ICICLE_CRASH", "IRON_HEAD", "EARTHQUAKE" } },
  { "AERODACTYL", item = "CHOICE_BAND", ability = "ROCK_HEAD", nature = "JOLLY",
    moves = { "STONE_EDGE", "DOUBLE_EDGE", "EARTHQUAKE", "IRON_HEAD" } },
  { "STEELIX", item = "MUSCLE_BAND", ability = "STURDY", nature = "IMPISH",
    moves = { "CURSE", "IRON_HEAD", "EARTHQUAKE", "STONE_EDGE" } },
}
T.STEVEN2 = copy(T.STEVEN1)
T.STEVEN2.plan = "Skarmory lays Spikes and Roosts, Rhyperior swords-dances, Magnezone hits and explodes,"
  .. " Sandslash swords-dances, Aerodactyl hits first, Steelix curses up"
T.STEVEN2[2] = { "RHYPERIOR", item = "SITRUS_BERRY", ability = "SOLID_ROCK", nature = "ADAMANT",
  moves = { "SWORDS_DANCE", "STONE_EDGE", "EARTHQUAKE", "MEGAHORN" } }
T.STEVEN2[3] = { "MAGNEZONE", add = 1, item = "MAGNET", ability = "ANALYTIC", nature = "MODEST",
  moves = { "THUNDERBOLT", "FLASH_CANNON", "TRI_ATTACK", "EXPLOSION" } }

-- ------------------------------------------------------------ Valerie
-- Bellchime Trail's rematches.
T.VALERIE2 = {
  badges = 12,
  plan = "Clefable paralyses, Mr. Mime sets Reflect, Azumarill hits hard and finishes with Aqua Jet,"
    .. " Rapidash swords-dances, Togekiss flinches with Serene Grace, Sylveon calms its mind",
  { "CLEFABLE", item = "LEFTOVERS", ability = "MAGIC_GUARD", nature = "BOLD",
    moves = { "THUNDER_WAVE", "MOONBLAST", "FLAMETHROWER", "HEALINGLIGHT" } },
  { "MR__MIME", item = "TWISTEDSPOON", ability = "FILTER", nature = "TIMID",
    moves = { "REFLECT", "PSYCHIC_M", "DAZZLINGLEAM", "FOCUS_BLAST" } },
  { "AZUMARILL", item = "CHOICE_BAND", ability = "HUGE_POWER", nature = "ADAMANT",
    moves = { "AQUA_JET", "PLAY_ROUGH", "WATERFALL", "KNOCK_OFF" } },
  { "RAPIDASH", item = "FAIRYFEATHER", ability = "PASTEL_VEIL", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "PLAY_ROUGH", "ZEN_HEADBUTT", "MEGAHORN" } },
  { "TOGEKISS", item = "WISE_GLASSES", ability = "SERENE_GRACE", nature = "TIMID",
    moves = { "AIR_SLASH", "DAZZLINGLEAM", "AURA_SPHERE", "FRESH_SNACK" } },
  { "SYLVEON", item = "SITRUS_BERRY", ability = "PIXILATE", nature = "MODEST",
    moves = { "CALM_MIND", "HYPER_VOICE", "SHADOW_BALL", "QUICK_ATTACK" } },
}
T.VALERIE3 = copy(T.VALERIE2, { badges = 16 })

-- ------------------------------------------------------------ Victor
-- The Route 19 beach house: one Surfing Pikachu.
T.VICTOR1 = {
  badges = 16,
  plan = "A lone Surfing Pikachu: it paralyses, surfs and strikes first with ExtremeSpeed",
  { "PIKACHU", form = "PIKACHU_SURF_FORM", item = "LIGHT_BALL", ability = "LIGHTNING_ROD", nature = "HASTY",
    moves = { "SURF", "THUNDERBOLT", "THUNDER_WAVE", "EXTREMESPEED" } },
}

-- ------------------------------------------------------------ Walker
-- The Fighting Dojo rematch: his birds grown.
T.WALKER2 = {
  badges = 16,
  plan = "Skarmory lays Spikes and Roars, Noctowl hexes, Pidgeot never misses a Hurricane and pivots, Aerodactyl"
    .. " hits hard, Charizard dragon-dances, Xatu sets Reflect and closes",
  { "SKARMORY", item = "LEFTOVERS", ability = "STURDY", nature = "IMPISH",
    moves = { "SPIKES", "ROAR", "DRILL_PECK", "ROOST" } },
  { "NOCTOWL", item = "SPELL_TAG", ability = "TINTED_LENS", nature = "MODEST",
    moves = { "SHADOW_BALL", "PSYCHIC_M", "HURRICANE", "ROOST" } },
  { "PIDGEOT", item = "SHARP_BEAK", ability = "NO_GUARD", nature = "TIMID",
    moves = { "HURRICANE", "FOCUS_BLAST", "U_TURN", "ROOST" } },
  { "AERODACTYL", item = "CHOICE_BAND", ability = "ROCK_HEAD", nature = "JOLLY",
    moves = { "STONE_EDGE", "DOUBLE_EDGE", "EARTHQUAKE", "IRON_HEAD" } },
  { "CHARIZARD", item = "LIFE_ORB", ability = "BLAZE", nature = "JOLLY",
    moves = { "DRAGON_DANCE", "FLARE_BLITZ", "DRAGON_CLAW", "EARTHQUAKE" } },
  { "XATU", item = "TWISTEDSPOON", ability = "MAGIC_BOUNCE", nature = "TIMID",
    moves = { "REFLECT", "PSYCHIC_M", "AIR_SLASH", "ROOST" } },
}

-- ------------------------------------------------------------ Yellow
-- The Fighting Dojo rematch.  Her six stay.
T.YELLOW2 = {
  badges = 16,
  plan = "Omastar lays Spikes, Raticate hits first, Butterfree puts one to sleep, Dodrio swords-dances,"
    .. " Golem hits and explodes, Pikachu surfs and finishes",
  { "OMASTAR", item = "MYSTIC_WATER", ability = "SWIFT_SWIM", nature = "MODEST",
    moves = { "SPIKES", "SCALD", "ICE_BEAM", "EARTH_POWER" } },
  { "RATICATE", item = "MUSCLE_BAND", ability = "GUTS", nature = "ADAMANT",
    moves = { "SUCKER_PUNCH", "DOUBLE_EDGE", "CRUNCH", "U_TURN" } },
  { "BUTTERFREE", item = "WISE_GLASSES", ability = "TINTED_LENS", nature = "MODEST",
    moves = { "SLEEP_POWDER", "BUG_BUZZ", "PSYCHIC_M", "ENERGY_BALL" } },
  { "DODRIO", item = "SHARP_BEAK", ability = "EARLY_BIRD", nature = "HASTY",
    moves = { "SWORDS_DANCE", "BRAVE_BIRD", "HI_JUMP_KICK", "QUICK_ATTACK" } },
  { "GOLEM", item = "HARD_STONE", ability = "STURDY", nature = "ADAMANT",
    moves = { "EARTHQUAKE", "STONE_EDGE", "SUCKER_PUNCH", "EXPLOSION" } },
  { "PIKACHU", form = "PIKACHU_YELLOW_FORM", item = "LIGHT_BALL", ability = "STATIC", nature = "HASTY",
    moves = { "SURF", "THUNDERBOLT", "QUICK_ATTACK", "THUNDER_WAVE" } },
}

-- ------------------------------------------------------------ the other players
-- Polished's four player characters (CAL, CARRIE, JACKY, EUNA): the one the
-- player is not, met after the League.  The three starters are the icons;
-- the other three are each one's own.
local TYPHLOSION = { "TYPHLOSION", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "ADAMANT",
  moves = { "FLARE_BLITZ", "EARTHQUAKE", "THUNDERPUNCH", "ROCK_SLIDE" } }
local MEGANIUM = { "MEGANIUM", item = "SITRUS_BERRY", ability = "NATURAL_CURE", nature = "CALM",
  moves = { "LEECH_SEED", "GIGA_DRAIN", "MOONBLAST", "PROTECT" } }
local FERALIGATR = { "FERALIGATR", item = "MYSTIC_WATER", ability = "SHEER_FORCE", nature = "ADAMANT",
  moves = { "SWORDS_DANCE", "WATERFALL", "CRUNCH", "ICE_PUNCH" } }
T.CAL1 = {
  badges = 16,
  plan = "Typhlosion hits hard, Meganium seeds and walls, Feraligatr swords-dances, Steelix curses up,"
    .. " Weavile swords-dances behind Ice Shard, Clefable calms its mind behind Magic Guard",
  TYPHLOSION, MEGANIUM, FERALIGATR,
  { "STEELIX", item = "LEFTOVERS", ability = "STURDY", nature = "IMPISH",
    moves = { "CURSE", "IRON_HEAD", "EARTHQUAKE", "STONE_EDGE" } },
  { "WEAVILE", item = "NEVERMELTICE", ability = "PICKPOCKET", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "KNOCK_OFF", "ICICLE_CRASH", "ICE_SHARD" } },
  { "CLEFABLE", item = "LIFE_ORB", ability = "MAGIC_GUARD", nature = "MODEST",
    moves = { "CALM_MIND", "MOONBLAST", "THUNDERBOLT", "HEALINGLIGHT" } },
}
T.CARRIE1 = {
  badges = 16,
  plan = "Meganium seeds and walls, Typhlosion hits hard, Feraligatr swords-dances, Skarmory lays Spikes"
    .. " and Roars, Houndoom burns and saps Sp. Atk with Snarl,"
    .. " Wigglytuff closes",
  MEGANIUM, TYPHLOSION, FERALIGATR,
  { "SKARMORY", item = "ROCKY_HELMET", ability = "STURDY", nature = "IMPISH",
    moves = { "SPIKES", "ROOST", "DRILL_PECK", "ROAR" } },
  { "HOUNDOOM", item = "BLACKGLASSES", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "FLAMETHROWER", "SNARL", "SLUDGE_BOMB", "WILL_O_WISP" } },
  { "WIGGLYTUFF", item = "SILK_SCARF", ability = "CUTE_CHARM", nature = "MODEST",
    moves = { "HYPER_VOICE", "DAZZLINGLEAM", "FIRE_BLAST", "PROTECT" } },
}
T.JACKY1 = {
  badges = 16,
  plan = "Feraligatr swords-dances, Meganium seeds and walls, Typhlosion hits hard, Magneton traps Steel"
    .. " and paralyses, Overqwil swords-dances, Togekiss hits with Serene Grace",
  FERALIGATR, MEGANIUM, TYPHLOSION,
  { "MAGNETON", item = "EVIOLITE", ability = "MAGNET_PULL", nature = "MODEST",
    moves = { "THUNDERBOLT", "FLASH_CANNON", "THUNDER_WAVE", "REFLECT" } },
  { "OVERQWIL", item = "LEFTOVERS", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "CRUNCH", "POISON_JAB", "WATERFALL" } },
  { "TOGEKISS", item = "FAIRYFEATHER", ability = "SERENE_GRACE", nature = "MODEST",
    moves = { "AIR_SLASH", "DAZZLINGLEAM", "FLAMETHROWER", "SHADOW_BALL" } },
}
T.EUNA1 = {
  badges = 16,
  plan = "Meganium seeds and walls, Typhlosion hits hard, Feraligatr swords-dances, Ampharos paralyses,"
    .. " Donphan picks off with Ice Shard, Slowking plots and closes",
  MEGANIUM, TYPHLOSION, FERALIGATR,
  { "AMPHAROS", item = "MAGNET", ability = "STATIC", nature = "MODEST",
    moves = { "THUNDER_WAVE", "THUNDERBOLT", "DRAGON_PULSE", "POWER_GEM" } },
  { "DONPHAN", item = "ROCKY_HELMET", ability = "STURDY", nature = "ADAMANT",
    moves = { "EARTHQUAKE", "ICE_SHARD", "KNOCK_OFF", "STONE_EDGE" } },
  { "SLOWKING", item = "LEFTOVERS", ability = "REGENERATOR", nature = "MODEST",
    moves = { "NASTY_PLOT", "SCALD", "PSYCHIC_M", "FIRE_BLAST" } },
}

return T
