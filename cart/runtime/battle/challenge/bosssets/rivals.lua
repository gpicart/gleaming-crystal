-- The rivals' battles on Hard and Ultra (boss-sets plan, PR 2): Silver's
-- eighteen rows and Lyra's fifteen.  The format is BossSets.lua's.
--
-- Silver and Lyra each fight with one of three teams, by the starter the
-- player picked: the starter (Silver's the one strong against the player's,
-- Lyra's the one weak to it) and, for Lyra, one more slot change; the rest
-- is shared.  `variants` below writes the shared rows once.
--
-- Silver plays to win: fast hitters, set-up, and the Gastly line's curses:
-- Mean Look and Curse in Azalea, Toxic and Curse in the Burned Tower, Mean
-- Look and Perish Song from the Underground on (his one trap a team).
-- Lyra plays to teach: paralysis and Reflect, burns, a Marill
-- line that hits hard, bulky Calm Minds; no traps, no sleep.
--
-- The team sizes are the ROM's (Silver's Burned Tower and Underground and
-- Lyra's Route 42 grow to six with their `add` row, as Bosses.EXTRA did):
-- Ultra does not grow a rival's earlier teams.
local T = {}

-- One team per starter: `shared` rows with the `slot` rows put in at their
-- place.  `slots` maps the trainer id to { [index] = row }.
local function variants(base, shared, slots)
  for id, own in pairs(slots) do
    local team = {}
    for k, v in pairs(base) do team[k] = v end
    local rows, n = {}, 0
    for i = 1, #shared + 6 do
      if own[i] then rows[#rows + 1] = own[i]
      elseif own[i] == nil then
        n = n + 1
        if shared[n] then rows[#rows + 1] = shared[n] end
      end
    end
    for i, r in ipairs(rows) do team[i] = r end
    if own.plan then team.plan = own.plan end
    T[id] = team
  end
end

-- ------------------------------------------------------------------ Silver

-- Azalea's exit, two badges (Whitney's cap, 65).  Gastly traps and curses,
-- Zubat poisons and stalls, Geodude curls up for Rollout against the Fire
-- and Flying a player brings.
local SILVER_AZALEA = {
  { "GASTLY", item = "ORAN_BERRY", ability = "LEVITATE", nature = "TIMID",
    moves = { "MEAN_LOOK", "CURSE", "VENOSHOCK", "PROTECT" },
    up = { VENOSHOCK = { "SLUDGE_BOMB" } } },
  { "ZUBAT", item = "SHARP_BEAK", ability = "INNER_FOCUS", nature = "JOLLY",
    moves = { "TOXIC", "PROTECT", "BITE", "AERIAL_ACE" },
    up = { BITE = { "POISON_JAB" } } },
  { "GEODUDE", item = "HARD_STONE", ability = "STURDY", nature = "ADAMANT",
    moves = { "DEFENSE_CURL", "ROLLOUT", "MAGNITUDE", "SEISMIC_TOSS" },
    up = { ROLLOUT = { "ROCK_SLIDE" }, MAGNITUDE = { "EARTHQUAKE" } } },
}
variants({ badges = 2 }, SILVER_AZALEA, {
  RIVAL1_4 = { plan = "Gastly traps and curses, Zubat poisons behind Protect, Geodude rolls out,"
      .. " Bayleef sets up Swords Dance",
    [4] = { "BAYLEEF", item = "EVIOLITE", ability = "OVERGROW", nature = "ADAMANT",
      moves = { "SWORDS_DANCE", "RAZOR_LEAF", "ANCIENTPOWER", "POISONPOWDER" },
      up = { RAZOR_LEAF = { "SEED_BOMB" } } } },
  RIVAL1_5 = { plan = "Gastly traps and curses, Zubat poisons behind Protect, Geodude rolls out,"
      .. " Quilava speeds up with Flame Charge",
    [4] = { "QUILAVA", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "NAIVE",
      moves = { "FLAME_CHARGE", "EMBER", "DOUBLE_KICK", "WILL_O_WISP" },
      up = { FLAME_CHARGE = { "FLAMETHROWER" }, DOUBLE_KICK = { "ROCK_SMASH" } } } },
  RIVAL1_6 = { plan = "Gastly traps and curses, Zubat poisons behind Protect, Geodude rolls out,"
      .. " Croconaw Swords Dances and finishes with Aqua Jet",
    [4] = { "CROCONAW", item = "MYSTIC_WATER", ability = "SHEER_FORCE", nature = "ADAMANT",
      moves = { "SWORDS_DANCE", "AQUA_JET", "BITE", "ANCIENTPOWER" },
      up = { BITE = { "CRUNCH" }, AQUA_JET = { "WATERFALL" } } } },
})

-- The Burned Tower, three badges (Morty's cap, 80); six on Hard (Sneasel,
-- his Underground one, a battle early).  No trap here: a leading Haunter
-- never used Mean Look (the boss report, 0 of 18).
local SILVER_TOWER = {
  { "HAUNTER", item = "SPELL_TAG", ability = "LEVITATE", nature = "TIMID",
    moves = { "NIGHT_SHADE", "CURSE", "SHADOW_BALL", "VENOSHOCK" },
    up = { VENOSHOCK = { "SLUDGE_BOMB" } } },
  { "MAGNEMITE", item = "MAGNET", ability = "ANALYTIC", nature = "MODEST",
    moves = { "THUNDER_WAVE", "THUNDERSHOCK", "FLASH_CANNON", "SONIC_BOOM" },
    up = { THUNDERSHOCK = { "THUNDERBOLT" } } },
  { "DROWZEE", item = "SITRUS_BERRY", ability = "INSOMNIA", nature = "CALM",
    moves = { "REFLECT", "SEISMIC_TOSS", "CONFUSION", "THUNDER_WAVE" },
    up = { CONFUSION = { "PSYCHIC_M" } } },
  { "ZUBAT", item = "POISON_BARB", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "CONFUSE_RAY", "POISON_JAB", "WING_ATTACK", "U_TURN" } },
  { "SNEASEL", add = 1, item = "BLACKGLASSES", ability = "INNER_FOCUS", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "ICE_PUNCH", "KNOCK_OFF", "ICE_SHARD" } },
}
variants({ badges = 3, six = true }, SILVER_TOWER, {
  RIVAL1_7 = { plan = "Haunter curses, Magnemite paralyses, Drowzee puts up Reflect, Zubat"
      .. " confuses and pivots, Sneasel and Bayleef set up Swords Dance",
    [6] = { "BAYLEEF", item = "EVIOLITE", ability = "OVERGROW", nature = "ADAMANT",
      moves = { "SWORDS_DANCE", "SEED_BOMB", "ANCIENTPOWER", "HEADBUTT" } } },
  RIVAL1_8 = { plan = "Haunter curses, Magnemite paralyses, Drowzee puts up Reflect, Zubat"
      .. " confuses and pivots, Sneasel sets up, Quilava speeds up and hits fast",
    [6] = { "QUILAVA", item = "CHARCOAL", ability = "FLASH_FIRE", nature = "NAIVE",
      moves = { "FLAME_CHARGE", "EXTRASENSORY", "ROCK_SMASH", "QUICK_ATTACK" },
      up = { FLAME_CHARGE = { "FLAMETHROWER" } } } },
  RIVAL1_9 = { plan = "Haunter curses, Magnemite paralyses, Drowzee puts up Reflect, Zubat"
      .. " confuses and pivots, Sneasel sets up, Croconaw Dragon Dances",
    [6] = { "CROCONAW", item = "MYSTIC_WATER", ability = "SHEER_FORCE", nature = "ADAMANT",
      moves = { "DRAGON_DANCE", "WATERFALL", "CRUNCH", "ICE_PUNCH" } } },
})

-- Goldenrod's Underground, seven badges; six on Hard (Alakazam, his
-- Victory Road one, a battle early).
local SILVER_UNDERGROUND = {
  { "GOLBAT", item = "EVIOLITE", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "CONFUSE_RAY", "BRAVE_BIRD", "ROOST", "TOXIC" } },
  { "MAGNETON", item = "MAGNET", ability = "ANALYTIC", nature = "MODEST",
    moves = { "THUNDERBOLT", "FLASH_CANNON", "TRI_ATTACK", "EXPLOSION" } },
  { "HAUNTER", item = "LEFTOVERS", ability = "LEVITATE", nature = "TIMID",
    moves = { "MEAN_LOOK", "PERISH_SONG", "PROTECT", "SHADOW_BALL" } },
  { "SNEASEL", item = "LIFE_ORB", ability = "INNER_FOCUS", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "ICICLE_CRASH", "KNOCK_OFF", "ICE_SHARD" } },
  { "ALAKAZAM", add = 1, item = "TWISTEDSPOON", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "SHADOW_BALL", "DAZZLINGLEAM" } },
}
-- The starters of the Underground on: one row each, at its own level.
local function meganium(item)
  return { "MEGANIUM", item = item, ability = "OVERGROW", nature = "ADAMANT",
    moves = { "BODY_SLAM", "SEED_BOMB", "PLAY_ROUGH", "EARTHQUAKE" } }
end
local function typhlosion(item)
  return { "TYPHLOSION", item = item, ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "LAVA_PLUME", "EARTH_POWER", "EXTRASENSORY", "THUNDERPUNCH" } }
end
local function feraligatr(item)
  return { "FERALIGATR", item = item, ability = "SHEER_FORCE", nature = "ADAMANT",
    moves = { "DRAGON_DANCE", "LIQUIDATION", "CRUNCH", "ICE_PUNCH" } }
end
local SILVER_LATE = " Golbat confuses and poisons, Magneton explodes when cornered, the Gengar line"
  .. " traps with Perish Song, the Sneasel line and Alakazam set up"
variants({ badges = 7, six = true }, SILVER_UNDERGROUND, {
  RIVAL1_10 = { plan = "Meganium paralyses with Body Slam;" .. SILVER_LATE, [6] = meganium("SITRUS_BERRY") },
  RIVAL1_11 = { plan = "Typhlosion hits both sides;" .. SILVER_LATE, [6] = typhlosion("WISE_GLASSES") },
  RIVAL1_12 = { plan = "Feraligatr Dragon Dances;" .. SILVER_LATE, [6] = feraligatr("SITRUS_BERRY") },
})

-- Victory Road, eight badges.  No more King's Rock or BrightPowder.
local SILVER_ROAD = {
  { "WEAVILE", item = "LIFE_ORB", ability = "TECHNICIAN", nature = "JOLLY",
    moves = { "SWORDS_DANCE", "ICICLE_CRASH", "KNOCK_OFF", "ICE_SHARD" } },
  { "GOLBAT", item = "EVIOLITE", ability = "INFILTRATOR", nature = "JOLLY",
    moves = { "CONFUSE_RAY", "BRAVE_BIRD", "ROOST", "TOXIC" } },
  { "MAGNETON", item = "MAGNET", ability = "ANALYTIC", nature = "MODEST",
    moves = { "THUNDERBOLT", "FLASH_CANNON", "TRI_ATTACK", "EXPLOSION" } },
  { "GENGAR", item = "LEFTOVERS", ability = "CURSED_BODY", nature = "TIMID",
    moves = { "MEAN_LOOK", "PERISH_SONG", "PROTECT", "SHADOW_BALL" } },
  { "ALAKAZAM", item = "TWISTEDSPOON", ability = "MAGIC_GUARD", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "SHADOW_BALL", "DAZZLINGLEAM" } },
}
variants({ badges = 8 }, SILVER_ROAD, {
  RIVAL1_13 = { plan = "Meganium paralyses with Body Slam;" .. SILVER_LATE, [6] = meganium("SITRUS_BERRY") },
  RIVAL1_14 = { plan = "Typhlosion hits both sides;" .. SILVER_LATE, [6] = typhlosion("WISE_GLASSES") },
  RIVAL1_15 = { plan = "Feraligatr Dragon Dances;" .. SILVER_LATE, [6] = feraligatr("SITRUS_BERRY") },
})

-- Mt. Moon and the Indigo Plateau after the League (RIVAL2): the same
-- team, grown (Magnezone, then Crobat).
local function silverKanto(bat)
  local batRow = bat == "CROBAT"
    and { "CROBAT", item = "SHARP_BEAK", ability = "INFILTRATOR", nature = "JOLLY",
      moves = { "CONFUSE_RAY", "BRAVE_BIRD", "ROOST", "TOXIC" } }
    or { "GOLBAT", item = "EVIOLITE", ability = "INFILTRATOR", nature = "JOLLY",
      moves = { "CONFUSE_RAY", "BRAVE_BIRD", "ROOST", "TOXIC" } }
  return {
    { "WEAVILE", item = "LIFE_ORB", ability = "TECHNICIAN", nature = "JOLLY",
      moves = { "SWORDS_DANCE", "ICICLE_CRASH", "KNOCK_OFF", "ICE_SHARD" } },
    batRow,
    { "MAGNEZONE", item = "MAGNET", ability = "ANALYTIC", nature = "MODEST",
      moves = { "THUNDERBOLT", "FLASH_CANNON", "TRI_ATTACK", "EXPLOSION" } },
    { "GENGAR", item = "LEFTOVERS", ability = "CURSED_BODY", nature = "TIMID",
      moves = { "MEAN_LOOK", "PERISH_SONG", "PROTECT", "SHADOW_BALL" } },
    { "ALAKAZAM", item = "TWISTEDSPOON", ability = "MAGIC_GUARD", nature = "TIMID",
      moves = { "CALM_MIND", "PSYCHIC_M", "SHADOW_BALL", "DAZZLINGLEAM" } },
  }
end
variants({ badges = 8 }, silverKanto("GOLBAT"), {
  RIVAL21 = { plan = "Meganium paralyses with Body Slam;" .. SILVER_LATE, [6] = meganium("SITRUS_BERRY") },
  RIVAL22 = { plan = "Typhlosion hits both sides;" .. SILVER_LATE, [6] = typhlosion("WISE_GLASSES") },
  RIVAL23 = { plan = "Feraligatr Dragon Dances;" .. SILVER_LATE, [6] = feraligatr("SITRUS_BERRY") },
})
variants({ badges = 8 }, silverKanto("CROBAT"), {
  RIVAL24 = { plan = "Meganium paralyses with Body Slam;" .. SILVER_LATE, [6] = meganium("SITRUS_BERRY") },
  RIVAL25 = { plan = "Typhlosion hits both sides;" .. SILVER_LATE, [6] = typhlosion("WISE_GLASSES") },
  RIVAL26 = { plan = "Feraligatr Dragon Dances;" .. SILVER_LATE, [6] = feraligatr("SITRUS_BERRY") },
})

-- -------------------------------------------------------------------- Lyra

-- Her first battle, no badge: her starter alone, its first moves.
T.LYRA1_1 = { badges = 0, plan = "Her starter alone: two first moves, a bred one and Protect",
  { "CHIKORITA", item = "ORAN_BERRY", ability = "OVERGROW", nature = "BOLD", moves = { "TACKLE", "GROWL", "VINE_WHIP", "PROTECT" } } }
T.LYRA1_2 = { badges = 0, plan = "Her starter alone: two first moves, a bred one and Protect",
  { "CYNDAQUIL", item = "ORAN_BERRY", ability = "BLAZE", nature = "HASTY", moves = { "TACKLE", "LEER", "DEFENSE_CURL", "PROTECT" } } }
T.LYRA1_3 = { badges = 0, plan = "Her starter alone: two first moves, a bred one and Protect",
  { "TOTODILE", item = "ORAN_BERRY", ability = "TORRENT", nature = "ADAMANT", moves = { "SCRATCH", "LEER", "PROTECT", "ENDURE" } } }

-- Route 34's side of Goldenrod, two badges (Whitney's cap, 65).
local LYRA_PIDGEY = { "PIDGEY", item = "SHARP_BEAK", ability = "KEEN_EYE", nature = "JOLLY",
  moves = { "AERIAL_ACE", "FEINT_ATTACK", "ROOST", "TOXIC" },
  up = { AERIAL_ACE = { "AIR_SLASH" } } }
local LYRA_MAREEP = { "MAREEP", item = "MAGNET", ability = "STATIC", nature = "MODEST",
  moves = { "THUNDER_WAVE", "REFLECT", "THUNDERSHOCK", "CONFUSE_RAY" },
  up = { THUNDERSHOCK = { "THUNDERBOLT" } } }
local LYRA_GOLDENROD = "Pidgey poisons and roosts, Mareep paralyses and puts up Reflect, "
variants({ badges = 2 }, { LYRA_PIDGEY, LYRA_MAREEP }, {
  LYRA1_4 = { plan = LYRA_GOLDENROD .. "Marill's Huge Power, Bayleef seeds and heals",
    [2] = { "MARILL", item = "EVIOLITE", ability = "HUGE_POWER", nature = "ADAMANT",
      moves = { "AQUA_JET", "SEISMIC_TOSS", "DEFENSE_CURL", "ROLLOUT" },
      up = { ROLLOUT = { "WATERFALL" } } },
    [4] = { "BAYLEEF", item = "ORAN_BERRY", ability = "OVERGROW", nature = "BOLD",
      moves = { "LEECH_SEED", "RAZOR_LEAF", "HEALINGLIGHT", "ANCIENTPOWER" },
      up = { RAZOR_LEAF = { "SEED_BOMB" } } } },
  LYRA1_5 = { plan = LYRA_GOLDENROD .. "Sunflora seeds, Quilava burns and speeds up",
    [2] = { "SUNFLORA", was = "SUNKERN", why = "Sunkern (30 in every stat) can do nothing at 17; Lyra's"
        .. " Sunflora of the next battles, a Sun Stone early",
      item = "MIRACLE_SEED", ability = "EARLY_BIRD", nature = "MODEST",
      moves = { "LEECH_SEED", "RAZOR_LEAF", "EMBER", "PROTECT" },
      up = { RAZOR_LEAF = { "GIGA_DRAIN", "ENERGY_BALL" }, EMBER = { "FLAMETHROWER" } } },
    [4] = { "QUILAVA", item = "ORAN_BERRY", ability = "FLASH_FIRE", nature = "NAIVE",
      moves = { "FLAME_CHARGE", "WILL_O_WISP", "QUICK_ATTACK", "EMBER" },
      up = { FLAME_CHARGE = { "FLAMETHROWER" } } } },
  LYRA1_6 = { plan = LYRA_GOLDENROD .. "Growlithe intimidates and roars, Croconaw lowers Speed and hits",
    [2] = { "GROWLITHE", item = "CHARCOAL", ability = "INTIMIDATE", nature = "ADAMANT",
      moves = { "FLAME_CHARGE", "BITE", "ROAR", "WILL_O_WISP" },
      up = { BITE = { "CRUNCH" }, FLAME_CHARGE = { "FLAMETHROWER" } } },
    [4] = { "CROCONAW", item = "ORAN_BERRY", ability = "SHEER_FORCE", nature = "ADAMANT",
      moves = { "ICY_WIND", "AQUA_JET", "BITE", "ANCIENTPOWER" },
      up = { BITE = { "CRUNCH" }, AQUA_JET = { "WATERFALL" } } } },
})

-- Route 42, four badges; six on Hard (Girafarig, her eight-badge one, a
-- battle early).
local LYRA_42 = {
  pidgeotto = { "PIDGEOTTO", item = "EVIOLITE", ability = "KEEN_EYE", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "STEEL_WING", "ROOST", "TOXIC" } },
  growlithe = { "GROWLITHE", item = "CHARCOAL", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "CRUNCH", "ROAR", "WILL_O_WISP" } },
  sunflora = { "SUNFLORA", item = "MIRACLE_SEED", ability = "EARLY_BIRD", nature = "MODEST",
    moves = { "GIGA_DRAIN", "FLAMETHROWER", "EARTH_POWER", "GROWTH" } },
  azumarill = { "AZUMARILL", item = "LEFTOVERS", ability = "HUGE_POWER", nature = "ADAMANT",
    moves = { "AQUA_JET", "PLAY_ROUGH", "WATERFALL", "KNOCK_OFF" } },
  flaaffy = { "FLAAFFY", item = "MAGNET", ability = "STATIC", nature = "MODEST",
    moves = { "THUNDER_WAVE", "REFLECT", "THUNDERBOLT", "POWER_GEM" } },
  girafarig = { "GIRAFARIG", add = 1, item = "TWISTEDSPOON", ability = "INNER_FOCUS", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "DAZZLINGLEAM", "THUNDERBOLT" } },
}
local function lyra42(second, third, starter)
  return { badges = 4, six = true, LYRA_42.pidgeotto, LYRA_42[second], LYRA_42[third], LYRA_42.flaaffy,
    LYRA_42.girafarig, starter }
end
T.LYRA1_7 = lyra42("growlithe", "azumarill", { "BAYLEEF", item = "SITRUS_BERRY", ability = "OVERGROW",
  nature = "BOLD", moves = { "CALM_MIND", "ENERGY_BALL", "DAZZLINGLEAM", "LEECH_SEED" } })
T.LYRA1_8 = lyra42("sunflora", "azumarill", { "QUILAVA", item = "SITRUS_BERRY", ability = "FLASH_FIRE",
  nature = "TIMID", moves = { "LAVA_PLUME", "EXTRASENSORY", "WILL_O_WISP", "PROTECT" } })
T.LYRA1_9 = lyra42("sunflora", "growlithe", { "CROCONAW", item = "SITRUS_BERRY", ability = "SHEER_FORCE",
  nature = "ADAMANT", moves = { "SWORDS_DANCE", "LIQUIDATION", "CRUNCH", "AQUA_JET" } })
local LYRA_42_PLAN = "Pidgeotto hits and roosts, Flaaffy paralyses and puts up Reflect, Girafarig Calm Minds, "
T.LYRA1_7.plan = LYRA_42_PLAN .. "Growlithe burns and roars, Azumarill's Huge Power, Bayleef Calm Minds"
T.LYRA1_8.plan = LYRA_42_PLAN .. "Sunflora grows and drains, Azumarill's Huge Power, Quilava burns"
T.LYRA1_9.plan = LYRA_42_PLAN .. "Sunflora grows and drains, Growlithe burns and roars, Croconaw Swords Dances"

-- Eight badges, before the League; and the post-game (LYRA2).
local function lyraLate(badges, rows, plan)
  rows.badges, rows.plan = badges, plan
  return rows
end
local LYRA = {
  pidgeot = { "PIDGEOT", item = "SHARP_BEAK", ability = "KEEN_EYE", nature = "JOLLY",
    moves = { "BRAVE_BIRD", "STEEL_WING", "ROOST", "TOXIC" } },
  girafarig = { "GIRAFARIG", item = "EVIOLITE", ability = "INNER_FOCUS", nature = "TIMID",
    moves = { "CALM_MIND", "PSYCHIC_M", "DAZZLINGLEAM", "THUNDERBOLT" } },
  arcanine = { "ARCANINE", item = "CHARCOAL", ability = "INTIMIDATE", nature = "ADAMANT",
    moves = { "FLARE_BLITZ", "EXTREMESPEED", "CRUNCH", "WILL_O_WISP" } },
  sunflora = { "SUNFLORA", item = "WISE_GLASSES", ability = "EARLY_BIRD", nature = "MODEST",
    moves = { "GIGA_DRAIN", "FLAMETHROWER", "EARTH_POWER", "GROWTH" } },
  azumarill = { "AZUMARILL", item = "LEFTOVERS", ability = "HUGE_POWER", nature = "ADAMANT",
    moves = { "AQUA_JET", "PLAY_ROUGH", "WATERFALL", "KNOCK_OFF" } },
  ampharos = { "AMPHAROS", item = "MAGNET", ability = "STATIC", nature = "MODEST",
    moves = { "THUNDER_WAVE", "THUNDERBOLT", "DRAGON_PULSE", "FOCUS_BLAST" } },
  farigiraf = { "FARIGIRAF", item = "TWISTEDSPOON", ability = "ARMOR_TAIL", nature = "MODEST",
    moves = { "CALM_MIND", "PSYCHIC_M", "DARK_PULSE", "THUNDERBOLT" } },
  meganium = { "MEGANIUM", item = "SITRUS_BERRY", ability = "OVERGROW", nature = "BOLD",
    moves = { "CALM_MIND", "ENERGY_BALL", "DAZZLINGLEAM", "EARTH_POWER" } },
  typhlosion = { "TYPHLOSION", item = "SITRUS_BERRY", ability = "FLASH_FIRE", nature = "TIMID",
    moves = { "LAVA_PLUME", "EARTH_POWER", "EXTRASENSORY", "WILL_O_WISP" } },
  feraligatr = { "FERALIGATR", item = "SITRUS_BERRY", ability = "SHEER_FORCE", nature = "ADAMANT",
    moves = { "SWORDS_DANCE", "LIQUIDATION", "CRUNCH", "AQUA_JET" } },
}
local LYRA_LATE = "Pidgeot hits and roosts, Ampharos paralyses, "
T.LYRA1_10 = lyraLate(8, { LYRA.pidgeot, LYRA.girafarig, LYRA.arcanine, LYRA.azumarill, LYRA.ampharos,
  LYRA.meganium }, LYRA_LATE .. "Girafarig and Meganium Calm Mind, Arcanine burns, Azumarill's Huge Power")
T.LYRA1_11 = lyraLate(8, { LYRA.pidgeot, LYRA.girafarig, LYRA.sunflora, LYRA.azumarill, LYRA.ampharos,
  LYRA.typhlosion }, LYRA_LATE .. "Girafarig Calm Minds, Sunflora drains, Azumarill's Huge Power,"
  .. " Typhlosion burns")
T.LYRA1_12 = lyraLate(8, { LYRA.pidgeot, LYRA.girafarig, LYRA.sunflora, LYRA.arcanine, LYRA.ampharos,
  LYRA.feraligatr }, LYRA_LATE .. "Girafarig Calm Minds, Sunflora drains, Arcanine burns, Feraligatr"
  .. " Swords Dances")
T.LYRA21 = lyraLate(8, { LYRA.pidgeot, LYRA.arcanine, LYRA.azumarill, LYRA.ampharos, LYRA.farigiraf,
  LYRA.meganium }, LYRA_LATE .. "Farigiraf (Armor Tail stops priority) and Meganium Calm Mind, Arcanine"
  .. " burns, Azumarill's Huge Power")
T.LYRA22 = lyraLate(8, { LYRA.pidgeot, LYRA.sunflora, LYRA.azumarill, LYRA.ampharos, LYRA.farigiraf,
  LYRA.typhlosion }, LYRA_LATE .. "Farigiraf Calm Minds, Sunflora drains, Azumarill's Huge Power,"
  .. " Typhlosion burns")
T.LYRA23 = lyraLate(8, { LYRA.pidgeot, LYRA.sunflora, LYRA.arcanine, LYRA.ampharos, LYRA.farigiraf,
  LYRA.feraligatr }, LYRA_LATE .. "Farigiraf Calm Minds, Sunflora drains, Arcanine burns, Feraligatr"
  .. " Swords Dances")

return T
