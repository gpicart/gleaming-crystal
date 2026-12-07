-- PR 4 of docs/dev/tm-tutor-egg-plan.md: who learns the ROM's 31 tutor
-- moves under MOVESETS GLEAMING, as the differences against the ROM.
-- Drafted with tools/teach_tutors.lua from Pokemon Showdown's learnsets
-- (2026-12-02): per move, the newest generation that teaches it (as a TM
-- or a tutor move) and that the species is in; the generation is noted on
-- each row.  A species in none of those generations keeps the ROM's list.
--
-- Gains only: no species loses a tutor move the ROM gives it (my choice
-- on the tables, 2026-12-02), so the draft's drops are not written.
-- Nothing is added that the newer games do not give, so nothing here is
-- ours.
--
-- Sandshrew, Sandslash, Vulpix and Ninetales gain moves for their Alolan
-- forms: a form reads its species' lists in this game.
return {
  TUTOR = {
    AGILITY = { -- generation 9
      add = {
        "KLEAVOR",
      },
    },
    AQUA_TAIL = { -- generation 7
      add = {
        "LICKILICKY", "LICKITUNG", "NINETALES", "SANDSHREW", "SANDSLASH",
        "VULPIX",
      },
    },
    BATON_PASS = { -- generation 9
      add = {
        "HITMONCHAN", "HITMONLEE", "HITMONTOP", "KLEAVOR", "SYLVEON",
        "WEAVILE",
      },
    },
    BODY_SLAM = { -- generation 9
      add = {
        "BONSLY", "CLOYSTER", "DELIBIRD", "EXEGGUTOR", "GLACEON", "HO_OH",
        "KOFFING", "LEAFEON", "MAGNEZONE", "NOCTOWL", "SYLVEON", "WEEPINBELL",
        "WEEZING",
      },
    },
    CHARM = { -- generation 9
      add = {
        "BAYLEEF", "CHIKORITA", "DEWGONG", "MEGANIUM", "SEEL", "SYLVEON",
      },
    },
    DOUBLE_EDGE = { -- generation 9
      add = {
        "ELECTRODE", "VOLTORB", "WEEZING",
      },
    },
    DREAM_EATER = { -- generation 7
      add = {
        "MAROWAK",
      },
    },
    EARTH_POWER = { -- generation 9
      add = {
        "DUDUNSPARCE", "DUNSPARCE", "FORRETRESS", "NIDORAN_F", "NIDORAN_M",
        "NIDORINA", "NIDORINO", "STANTLER", "WYRDEER",
      },
    },
    FIRE_PUNCH = { -- generation 9
      add = {
        "SLOWKING",
      },
    },
    HYPER_VOICE = { -- generation 9
      add = {
        "ARTICUNO", "DUNSPARCE", "MAGMORTAR", "MOLTRES",
      },
    },
    ICE_PUNCH = { -- generation 9
      add = {
        "AMPHAROS", "FLAAFFY", "SANDSHREW", "SANDSLASH",
      },
    },
    ICY_WIND = { -- generation 9
      add = {
        "NINETALES", "SANDSHREW", "SANDSLASH", "TYRANITAR", "VULPIX",
      },
    },
    IRON_HEAD = { -- generation 9
      add = {
        "CLODSIRE", "CYNDAQUIL", "DIGLETT", "DONPHAN", "DRAGONAIR", "DRATINI",
        "DUGTRIO", "EXEGGUTOR", "FARIGIRAF", "GRAVELER", "MAGNEMITE",
        "MAGNETON", "MEOWTH", "PHANPY", "QUILAVA", "SANDSHREW", "SANDSLASH",
        "TYPHLOSION",
      },
    },
    KNOCK_OFF = { -- generation 9
      add = {
        "ARBOK", "ARIADOS", "BAYLEEF", "DEWGONG", "DROWZEE", "EKANS",
        "ELECTABUZZ", "ELECTIVIRE", "ELEKID", "EXEGGUTOR", "GOLDUCK",
        "GRIMER", "HITMONCHAN", "HYPNO", "MAGMAR", "MAGMORTAR", "MEGANIUM",
        "MEWTWO", "MUK", "POLIWRATH", "PSYDUCK", "RATICATE", "SPINARAK",
        "TYRANITAR", "ZAPDOS",
      },
    },
    PAY_DAY = { -- generation 8
      add = {
        "NIDOKING", "NIDOQUEEN",
      },
    },
    SEED_BOMB = { -- generation 9
      add = {
        "ELECTRODE", "FORRETRESS", "FURRET", "PINECO", "SENTRET", "VOLTORB",
      },
    },
    SKILL_SWAP = { -- generation 9
      add = {
        "ARTICUNO", "CLEFABLE", "CLEFAIRY", "GOLDUCK", "HOOTHOOT",
        "JIGGLYPUFF", "NOCTOWL", "PSYDUCK", "RAICHU", "UMBREON", "WIGGLYTUFF",
      },
    },
    THUNDERPUNCH = { -- generation 9
      add = {
        "SLOWKING",
      },
    },
    TRICK = { -- generation 9
      add = {
        "ARTICUNO", "BLISSEY", "EXEGGCUTE", "EXEGGUTOR", "STANTLER",
        "WYRDEER",
      },
    },
    TRICK_ROOM = { -- generation 9
      add = {
        "ARTICUNO", "MISDREAVUS", "MISMAGIUS", "RAPIDASH",
      },
    },
    ZEN_HEADBUTT = { -- generation 9
      add = {
        "CLODSIRE", "CYNDAQUIL", "EXEGGCUTE", "FURRET", "GRIMER",
        "JIGGLYPUFF", "MEGANIUM", "MUK", "PONYTA", "QUILAVA", "RAPIDASH",
        "TYPHLOSION", "WIGGLYTUFF",
      },
    },
  },
}
