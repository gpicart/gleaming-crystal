-- The four Orange Island gyms' data: gpicart's design
-- (gpicart's earlier port's Orange Islands plan; docs/dev/phase15-plan.md).
-- OrangeGyms.lua reads it.
--
-- Each gym: where it is (a new map from a ROM gym, or a shrine's roof), its
-- leader (a class of his own with a ROM class's picture), three trainers
-- (a new party at the end of a ROM class), the badge, the TM by its move,
-- and the lines, in English at 18 glyphs a line (\n a new line, \f a new
-- box, \v a scroll).
local G = {}

local function mon(level, species, moves, item, extra)
  local row = { level = level, species = species, moves = moves, item = item }
  for k, v in pairs(extra or {}) do row[k] = v end
  return row
end
G.mon = mon

-- Form ids as Polished's trainer parties carry them.
local ALOLAN = { form = "ALOLAN_FORM", formId = 2 }
local GALARIAN = { form = "GALARIAN_FORM", formId = 3 }
local HISUIAN = { form = "HISUIAN_FORM", formId = 4 }

-- From $EA up, after Cap's and Laser's classes.
G.FIRST_INDEX = 0xEA
-- The cart's own event flags for the gym trainers, past Polished's.
G.FIRST_EVENT = 4000

G.gyms = {
  {
    key = "rudy", island = "SHAMOUTI_ISLAND", badge = "SPIKE_SHELL", badgeName = "Spike Shell",
    -- A new map through the Merchant's door (Shamouti's warp 6, an empty
    -- building in Polished): Azalea Gym's tileset, palette and song, but
    -- blocks of its own (gpicart's pick, 2026-12-03, "Trovita's lagoon"):
    -- walkways zigzag over the water, a trainer on each one, Rudy on his
    -- round platform at the back.  7 by 10 blocks, the walkways of 3.3.0's
    -- wood: $24 water, $1f the wall over the water, $40 / $41 the platform
    -- (the court's circle), $4e the planks, $6f the door; the cart's own
    -- (Tilesets.EXTRA_BLOCKS) are $100 / $101, the statues on planks, and
    -- $102, the water under a walkway's edge with its piles.
    map = { id = "SHAMOUTI_GYM", template = "AZALEA_GYM", group = 31, number = 40,
      door = { map = "SHAMOUTI_ISLAND", warp = 6 },
      width = 7, height = 10,
      blocks = {
        0x1f, 0x1f, 0x1f, 0x1f, 0x1f, 0x1f, 0x1f,
        0x24, 0x24, 0x24, 0x40, 0x24, 0x24, 0x24,
        0x24, 0x4e, 0x4e, 0x41, 0x4e, 0x4e, 0x24,
        0x24, 0x4e, 0x102, 0x102, 0x102, 0x102, 0x24,
        0x24, 0x4e, 0x4e, 0x4e, 0x4e, 0x4e, 0x24,
        0x24, 0x102, 0x102, 0x102, 0x102, 0x4e, 0x24,
        0x24, 0x4e, 0x4e, 0x4e, 0x4e, 0x4e, 0x24,
        0x24, 0x4e, 0x102, 0x102, 0x102, 0x102, 0x24,
        0x24, 0x100, 0x4e, 0x4e, 0x4e, 0x101, 0x24,
        0x24, 0x4e, 0x4e, 0x6f, 0x4e, 0x4e, 0x24,
      },
      warps = { { 6, 19 }, { 7, 19 } },
      guide = { 9, 18 }, statues = { { 2, 17 }, { 11, 17 } } },
    sign = { map = "SHAMOUTI_ISLAND", x = 10, y = 13 },
    leader = {
      class = "ORANGE_RUDY", name = "Rudy", pic = "KUKUI", face = { 12, 0 }, sprite = "SPRITE_KUKUI",
      at = { 6, 3 }, facing = "down", tm = "THUNDER_WAVE",
      party = {
        mon(54, "SMEARGLE", { "SPORE", "SPIKES", "BELLY_DRUM", "BATON_PASS" }, "FOCUS_SASH"),
        mon(55, "XATU", { "PSYCHIC_M", "ROOST", "THUNDER_WAVE", "U_TURN" }, "LEFTOVERS"),
        mon(55, "PORYGON2", { "TRI_ATTACK", "RECOVER", "THUNDER_WAVE", "ICE_BEAM" }, "EVIOLITE"),
        mon(56, "SLOWKING", { "SLUDGE_BOMB", "PSYCHIC_M", "TRICK_ROOM", "FLAMETHROWER" }, "SITRUS_BERRY", GALARIAN),
        mon(57, "EXEGGUTOR", { "POWER_WHIP", "OUTRAGE", "EARTHQUAKE", "HYPNOSIS" }, "SITRUS_BERRY", ALOLAN),
      },
    },
    trainers = {
      { class = "JUGGLER", name = "Fritz", sprite = "SPRITE_JUGGLER", at = { 3, 12 }, facing = "right", sight = 4,
        party = {
          mon(52, "MAGNETON", { "THUNDERBOLT", "FLASH_CANNON", "THUNDER_WAVE", "TRI_ATTACK" }),
          mon(53, "SLOWBRO", { "PSYCHIC_M", "WATER_PULSE", "AMNESIA", "ZEN_HEADBUTT" }),
        } },
      { class = "SUPER_NERD", name = "Gil", sprite = "SPRITE_SUPER_NERD", at = { 10, 8 }, facing = "left", sight = 4,
        party = {
          mon(53, "GIRAFARIG", { "PSYCHIC_M", "CRUNCH", "AGILITY", "BATON_PASS" }),
          mon(53, "JYNX", { "ICE_PUNCH", "PSYBEAM", "SING", "BODY_SLAM" }),
        } },
      { class = "PSYCHIC_T", name = "Ines", sprite = "SPRITE_PSYCHIC", at = { 2, 4 }, facing = "right", sight = 3,
        party = {
          mon(52, "WOBBUFFET", { "COUNTER", "MIRROR_COAT", "ENCORE", "SAFEGUARD" }),
          mon(53, "MR__MIME", { "PSYCHIC_M", "BARRIER", "CALM_MIND", "CONFUSE_RAY" }),
          mon(54, "ELECTRODE", { "THUNDERBOLT", "SCREECH", "EXPLOSION", "LIGHT_SCREEN" }),
        } },
    },
    lines = {
      before = "Hey, a challenger!\fI'm Rudy, the\nShamouti Gym's\vleader.\fI love a good\ntrick. Spore,\vspikes, rooms\vthat turn time\varound…\fLet's see which of\nmine fool you!",
      win = "Ha! You saw\nthrough them all!",
      badge = "Take the Spike\nShell Badge. You\vearned it.",
      tm = "And this TM is\nThunder Wave.\fA slow foe is an\neasy foe. Use it\vwell!",
      after = "Every trick has a\nkey. You found\vmine!\fLuana's gym is on\nValencia Island.\fThe ferry at\nBeautiful Beach\vsails there, once\vProf. Ivy has met\vyou.",
      rematch = "Back again? I've\nlearned new\vtricks since!",
      rematchWin = "Ha! Still sharp,\nI see.",
      tomorrow = "That's enough\ntricks for today.\vCome back\vtomorrow!",
    },
    trainerLines = {
      { seen = "Catch! Juggle!\nBattle!", win = "I dropped them\nall!", after = "Rudy juggles\nmoves, not balls." },
      { seen = "I've worked out\nevery type chart.", win = "My numbers were\nwrong?!", after = "Rudy loves odd\nmoves. Stay alert." },
      { seen = "I saw you coming\nin my dreams.", win = "I didn't see\nthat, though.", after = "Our leader turns\ntime around." },
    },
    guide = "Yo, champ in the\nmaking!\fRudy plays tricks.\nPut his mons to\vsleep before they\vset up!",
  },
  {
    key = "luana", island = "VALENCIA_ISLAND", badge = "JADE_STAR", badgeName = "Jade Star",
    -- Violet Gym's blocks behind the locked door at (13,5).
    map = { id = "VALENCIA_GYM", template = "VIOLET_GYM", group = 33, number = 40,
      door = { map = "VALENCIA_ISLAND", x = 13, y = 5 },
      guide = { 7, 15 }, statues = { { 3, 15 }, { 6, 15 } } },
    -- The "Gone Fishing" sign becomes the gym's; the "locked" one goes.
    sign = { map = "VALENCIA_ISLAND", x = 11, y = 5, replace = true },
    unlock = { map = "VALENCIA_ISLAND", x = 13, y = 5 },
    leader = {
      class = "ORANGE_LUANA", name = "Luana", pic = "VALERIE", face = { 12, 0 }, sprite = "SPRITE_VALERIE",
      at = { 5, 2 }, facing = "down", tm = "TOXIC",
      party = {
        mon(58, "QUAGSIRE", { "SCALD", "EARTHQUAKE", "RECOVER", "TOXIC" }, "LEFTOVERS"),
        mon(58, "FORRETRESS", { "SPIKES", "RAPID_SPIN", "GYRO_BALL", "TOXIC" }, "LEFTOVERS"),
        mon(59, "LANTURN", { "SCALD", "THUNDERBOLT", "THUNDER_WAVE", "RECOVER" }, "LEFTOVERS"),
        mon(59, "UMBREON", { "MEAN_LOOK", "TOXIC", "HEALINGLIGHT", "PROTECT" }, "LEFTOVERS"),
        mon(60, "BLISSEY", { "FRESH_SNACK", "SEISMIC_TOSS", "TOXIC", "ICE_BEAM" }, "LEFTOVERS"),
      },
    },
    trainers = {
      { class = "SAILOR", name = "Kai", sprite = "SPRITE_SAILOR", at = { 7, 7 }, facing = "left", sight = 3,
        party = {
          mon(56, "LAPRAS", { "SURF", "ICE_BEAM", "BODY_SLAM", "CONFUSE_RAY" }),
          mon(57, "AZUMARILL", { "AQUA_TAIL", "PLAY_ROUGH", "AQUA_JET", "RAIN_DANCE" }),
        } },
      { class = "SWIMMERF", name = "Nalu", sprite = "SPRITE_SWIMMER_GIRL", at = { 2, 11 }, facing = "right", sight = 3,
        party = {
          mon(57, "GYARADOS", { "WATERFALL", "CRUNCH", "DRAGON_DANCE", "AQUA_TAIL" }),
          mon(57, "QWILFISH", { "SPIKES", "POISON_JAB", "AQUA_TAIL", "PAIN_SPLIT" }),
        } },
      { class = "FISHER", name = "Ono", sprite = "SPRITE_FISHER", at = { 5, 4 }, facing = "down", sight = 1,
        party = {
          mon(57, "POLIWRATH", { "DYNAMICPUNCH", "BUBBLE_BEAM", "HYPNOSIS", "BELLY_DRUM" }),
          mon(58, "HITMONTOP", { "RAPID_SPIN", "CLOSE_COMBAT", "COUNTER", "PROTECT" }),
        } },
    },
    lines = {
      before = "Oh… Um, hello.\fI'm Luana. I'm\nnot very good at\vtalking…\fBut my Pokémon\nare good at\vstanding firm.\fP-please don't\nhold back.",
      win = "You got through\nall of them…",
      badge = "Here… the Jade\nStar Badge. It's\vyours.",
      tm = "And… Toxic. It\nwears anyone\vdown, slowly.",
      after = "You were strong.\nKind, too.\fDanny's gym is on\nFire Island. He's\vloud!\fShamouti's tunnel\nleads to Warm\vBeach. Fire Island\vlies off the coast\vsouth of it.",
      rematch = "You've grown\nstrong. Let's see\vhow strong!",
      rematchWin = "You've earned your\nplace, champion.",
      tomorrow = "Rest now. I'll be\nhere tomorrow.",
    },
    trainerLines = {
      { seen = "Ahoy! The sea\nmade me tough!", win = "Swamped!", after = "Luana is shy,\nbut her team\visn't." },
      { seen = "I swim here every\nmorning!", win = "Out of breath…", after = "Her mons just\nwon't go down." },
      { seen = "The fish aren't\nbiting. You are!", win = "Got away again.", after = "Bring something\nthat hits hard." },
    },
    guide = "Yo, champ in the\nmaking!\fLuana wears you\ndown. Hit hard and\vdon't let her\vheal!",
  },
  {
    key = "danny", island = "FIRE_ISLAND_ROOF", badge = "SEA_RUBY", badgeName = "Sea Ruby",
    -- The shrine's roof: the cave is the trial.
    roof = true,
    leader = {
      class = "ORANGE_DANNY", name = "Danny", pic = "MARLON", face = { 16, 0 }, sprite = "SPRITE_MARLON",
      at = { 6, 1 }, facing = "down", tm = "VOLT_SWITCH",
      party = {
        mon(63, "JOLTEON", { "THUNDERBOLT", "SHADOW_BALL", "VOLT_SWITCH", "CALM_MIND" }, "LIFE_ORB"),
        mon(63, "HERACROSS", { "CLOSE_COMBAT", "MEGAHORN", "STONE_EDGE", "KNOCK_OFF" }, "CHOICE_BAND"),
        mon(64, "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "FOCUS_BLAST", "THUNDERBOLT" }, "SPELL_TAG"),
        mon(64, "STARMIE", { "HYDRO_PUMP", "THUNDERBOLT", "ICE_BEAM", "RAPID_SPIN" }, "SITRUS_BERRY"),
        mon(64, "TYPHLOSION", { "SHADOW_BALL", "FLAMETHROWER", "FOCUS_BLAST", "WILL_O_WISP" }, "WISE_GLASSES", HISUIAN),
        mon(65, "KINGDRA", { "DRAGON_DANCE", "WATERFALL", "OUTRAGE", "IRON_HEAD" }, "LUM_BERRY"),
      },
    },
    trainers = {
      { class = "FIREBREATHER", name = "Ike", sprite = "SPRITE_FIREBREATHER", at = { 8, 8 }, facing = "left", sight = 2,
        party = {
          mon(60, "HOUNDOOM", { "FLAMETHROWER", "CRUNCH", "WILL_O_WISP", "NASTY_PLOT" }),
          mon(61, "RAPIDASH", { "FLARE_BLITZ", "MEGAHORN", "EXTREMESPEED", "DOUBLE_KICK" }),
        } },
      { class = "BATTLE_GIRL", name = "Lani", sprite = "SPRITE_BATTLE_GIRL", at = { 4, 4 }, facing = "right", sight = 3,
        party = {
          mon(61, "HITMONLEE", { "HI_JUMP_KICK", "BULK_UP", "ROCK_SLIDE", "BULLET_PUNCH" }),
          mon(61, "SCIZOR", { "BULLET_PUNCH", "X_SCISSOR", "SWORDS_DANCE", "IRON_HEAD" }),
        } },
      { class = "BLACKBELT_T", name = "Koa", sprite = "SPRITE_BLACK_BELT", at = { 7, 6 }, facing = "left", sight = 2,
        party = {
          mon(62, "MACHAMP", { "CROSS_CHOP", "BULLET_PUNCH", "KNOCK_OFF", "BULK_UP" }),
          mon(62, "DONPHAN", { "EARTHQUAKE", "RAPID_SPIN", "KNOCK_OFF", "ICE_SHARD" }),
        } },
    },
    lines = {
      before = "Yeah! You made it\nthrough the cave!\fI'm Danny! Here\nwe don't defend.\vWe hit!\fFirst one to fall\nloses. Let's GO!",
      win = "WHOA! What a\nrush!",
      badge = "That's the Sea\nRuby Badge! Wear\vit proud!",
      tm = "Take Volt Switch,\ntoo. Hit and get\vout. My style!",
      after = "Man, that was\nfun!\fCissy's on\nLightning Island.\fShe only fights\nwho has the other\vthree badges.",
      rematch = "Yeah! A rematch!\nNo holding back\vthis time!",
      rematchWin = "Whoa! That was a\nreal fight!",
      tomorrow = "My team needs a\nbreak. Tomorrow!",
    },
    trainerLines = {
      { seen = "Feel the heat of\nthe island!", win = "Burned out…", after = "Danny hits first,\nalways." },
      { seen = "Hi-yah! Show me\nyour guard!", win = "Broken through!", after = "Speed wins here.\nOr power." },
      { seen = "My fists and my\nmons, as one!", win = "Ugh… Respect.", after = "The leader never\nholds back." },
    },
  },
  {
    key = "cissy", island = "LIGHTNING_ISLAND_ROOF", badge = "CORAL_EYE", badgeName = "Coral-Eye",
    roof = true,
    -- She refuses a player without the other three badges.
    needs = 3,
    leader = {
      class = "ORANGE_CISSY", name = "Cissy", pic = "CANDELA", face = { 14, 0 }, sprite = "SPRITE_CANDELA",
      at = { 6, 1 }, facing = "down", tm = "EARTHQUAKE",
      party = {
        mon(66, "SKARMORY", { "SPIKES", "BRAVE_BIRD", "ROOST", "TOXIC" }, "LEFTOVERS"),
        mon(66, "CLOYSTER", { "SHELL_SMASH", "ICICLE_SPEAR", "ROCK_BLAST", "SPIKES" }, "WHITE_HERB"),
        mon(67, "NIDOKING", { "EARTHQUAKE", "ICE_BEAM", "THUNDERBOLT", "SLUDGE_BOMB" }, "LIFE_ORB"),
        mon(67, "SNORLAX", { "CURSE", "BODY_SLAM", "EARTHQUAKE", "REST" }, "CHESTO_BERRY"),
        mon(68, "TYRANITAR", { "DRAGON_DANCE", "CRUNCH", "STONE_EDGE", "EARTHQUAKE" }, "LUM_BERRY"),
        mon(69, "DRAGONITE", { "DRAGON_DANCE", "OUTRAGE", "EXTREMESPEED", "EARTHQUAKE" }, "SITRUS_BERRY"),
      },
    },
    trainers = {
      { class = "COOLTRAINERM", name = "Reed", sprite = "SPRITE_ACE_TRAINER_M", at = { 8, 8 }, facing = "left", sight = 2,
        party = {
          mon(64, "STEELIX", { "IRON_HEAD", "EARTHQUAKE", "STONE_EDGE", "CURSE" }),
          mon(65, "AMPHAROS", { "THUNDERBOLT", "POWER_GEM", "DRAGON_PULSE", "THUNDER_WAVE" }),
          mon(65, "EXEGGUTOR", { "PSYCHIC_M", "SOLAR_BEAM", "SLEEP_POWDER", "LEECH_SEED" }),
        } },
      { class = "COOLTRAINERF", name = "Mele", sprite = "SPRITE_ACE_TRAINER_F", at = { 4, 4 }, facing = "right", sight = 3,
        party = {
          mon(65, "ESPEON", { "PSYCHIC_M", "SHADOW_BALL", "POWER_GEM", "HEALINGLIGHT" }),
          mon(65, "VAPOREON", { "SCALD", "ICE_BEAM", "RECOVER", "HAZE" }),
          mon(65, "JUMPLUFF", { "SLEEP_POWDER", "LEECH_SEED", "U_TURN", "GIGA_DRAIN" }),
        } },
      { class = "VETERANM", name = "Hale", sprite = "SPRITE_VETERAN_M", at = { 7, 6 }, facing = "left", sight = 2,
        party = {
          mon(65, "MAROWAK", { "BONEMERANG", "KNOCK_OFF", "ROCK_SLIDE", "SWORDS_DANCE" }),
          mon(66, "CROBAT", { "AIR_SLASH", "CRUNCH", "CONFUSE_RAY", "HAZE" }),
          mon(66, "ELECTABUZZ", { "THUNDERBOLT", "CROSS_CHOP", "THUNDERPUNCH", "LIGHT_SCREEN" }),
        } },
    },
    lines = {
      refuse = "Only {N} Orange\nBadges?\fCome back when you\nhave the other\vthree. I don't\vwaste my time.",
      before = "So you got the\nother three.\fI'm Cissy. I don't\nplay tricks. I\vdon't hide.\fThe classics.\nThat's all I\vneed. Ready?",
      win = "…Fine. You're the\nreal thing.",
      badge = "The Coral-Eye\nBadge. Don't make\vme regret it.",
      tm = "And Earthquake.\nThe strongest\vclassic of all.",
      after = "Four Orange\nBadges.\fNot bad for a\ntourist.",
      rematch = "So, you beat the\none on Mt. Silver.\vProve it to me.",
      rematchWin = "Fine. You're the\nreal thing.",
      tomorrow = "Once a day. Come\nback tomorrow.",
    },
    trainerLines = {
      { seen = "Only the best get\nthis far.", win = "You are the best,\nthen.", after = "Cissy plays the\nclassics. All of\vthem." },
      { seen = "The roof's the\nlast test before\vher.", win = "You passed.", after = "She sets up and\nsweeps. Stop it\vearly!" },
      { seen = "I've battled here\nfor forty years.", win = "Still got a lot\nto learn.", after = "Watch her\nDragonite." },
    },
  },
}

-- Drake, the Orange League's champion, on Ice Island's roof
-- (docs/dev/orange-treasures-plan.md, PR 2).  Not a gym: no badge, no TM,
-- no statues.  He fights once the four Orange badges are won; beating him
-- is `save.gleamingOrangeChampion` (RECORDS 2's DRAKE and a trophy).  His
-- class sits past Amelia's ($F0); his two trainers' beaten flags follow the
-- four gyms' (FIRST_EVENT + 12, + 13).  Pi's sprite and picture
-- (gpicart's choice).  Levels 70 to 73, the rematch at 78 to 80.
G.champion = {
  key = "drake", island = "ICE_ISLAND_ROOF", roof = true, champion = true, needs = 4,
  index = 0xF1, rematchLow = 78, rematchHigh = 80,
  -- His prize after the money: three Max Revives.
  prize = { item = "MAX_REVIVE", quantity = 3 },
  leader = {
    class = "ORANGE_DRAKE", name = "Drake", className = "Champion", pic = "PI", sprite = "SPRITE_PI",
    at = { 6, 1 }, facing = "down",
    party = {
      mon(70, "DITTO", { "TRANSFORM" }, "CHOICE_SCARF"),
      mon(71, "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "FOCUS_BLAST", "THUNDERBOLT" }, "LIFE_ORB"),
      mon(71, "STEELIX", { "EARTHQUAKE", "IRON_HEAD", "STONE_EDGE", "CURSE" }, "LEFTOVERS"),
      mon(72, "VENUSAUR", { "GIGA_DRAIN", "SLUDGE_BOMB", "SLEEP_POWDER", "LEECH_SEED" }, "BLACK_SLUDGE"),
      mon(72, "ELECTIVIRE", { "THUNDERPUNCH", "ICE_PUNCH", "CROSS_CHOP", "EARTHQUAKE" }, "EXPERT_BELT"),
      mon(73, "DRAGONITE", { "DRAGON_DANCE", "OUTRAGE", "EXTREMESPEED", "EARTHQUAKE" }, "LUM_BERRY"),
    },
  },
  trainers = {
    { class = "SKIER", name = "Frida", sprite = "SPRITE_SKIER", at = { 7, 6 }, facing = "left", sight = 2,
      party = {
        mon(64, "JYNX", { "ICE_BEAM", "PSYCHIC_M", "SING", "FOCUS_BLAST" }),
        mon(65, "LAPRAS", { "SURF", "ICE_BEAM", "THUNDERBOLT", "CONFUSE_RAY" }),
      } },
    { class = "BOARDER", name = "Sven", sprite = "SPRITE_BOARDER", at = { 8, 8 }, facing = "left", sight = 2,
      party = {
        mon(65, "MAMOSWINE", { "EARTHQUAKE", "ICICLE_CRASH", "ICE_SHARD", "STONE_EDGE" }),
        mon(66, "WEAVILE", { "KNOCK_OFF", "ICE_PUNCH", "LOW_KICK", "SWORDS_DANCE" }),
      } },
  },
  lines = {
    refuse = "I'm Drake, the\nOrange League's\vchampion.\fYou have {N}\nOrange Badges.\fWin all four, then\ncome back to me.",
    before = "Four Orange\nBadges. So you're\vthe one.\fI'm Drake, the\nOrange League's\vchampion.\fNobody has beaten\nmy six in years.\vShow me why you\vmight!",
    win = "That's it, then.\nYou're the best\vthe islands have\vseen.",
    trophy = "This is the Orange\nLeague's trophy.\fIt belongs to the\nchampion. Now\vthat's you.",
    after = "Come back to the\nroof any time.\fI'll be training\nfor our rematch.",
    rematch = "So you beat Red\non Mt. Silver.\fThen don't hold\nback. I won't!",
    rematchWin = "Still the\nchampion. Good.",
    tomorrow = "One battle a day.\nCome back\vtomorrow.",
  },
  trainerLines = {
    { seen = "The champion's\nroof is no place\vfor tourists!", win = "Wiped out!", after = "Drake's Ditto\ncopies your lead.\vChoose it well!" },
    { seen = "Ice is the last\nwall before Drake!", win = "Cracked!", after = "Watch his\nDragonite. It\vsets up fast." },
  },
}
G.champion.received = "{PLAYER} got the\nOrange League's\vtrophy!"

-- The statues in the two buildings and the gym signs.
G.statue = "{GYM} GYM\nLEADER: {LEADER}\fWINNING TRAINERS:\n{PLAYER}"
G.statueBefore = "{GYM} GYM\nLEADER: {LEADER}"
G.signs = {
  rudy = "SHAMOUTI ISLAND\nPOKéMON GYM\fLEADER: RUDY\fThe trickster of\nthe islands!",
  luana = "VALENCIA ISLAND\nPOKéMON GYM\fLEADER: LUANA\fThe steady shield\nof the islands!",
}
G.received = "{PLAYER} got the\n{BADGE} Badge!"

return G
