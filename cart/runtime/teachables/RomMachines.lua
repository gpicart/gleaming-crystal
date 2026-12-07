-- The plan's PR 3 (docs/dev/tm-tutor-egg-plan.md): who learns Polished's
-- 75 TMs and 6 HMs under MOVESETS GLEAMING, as rows against the ROM's lists.
-- Drafted with tools/teach_draft.lua --diff from Pokemon Showdown's
-- learnsets (2026-12-02): each species follows the newest game it is in,
-- read at the last generation that taught the move to a good part of the
-- Pokedex (the comment over each row).  Only the gains are taken: no
-- species loses a TM or HM the ROM gives it.
return {
  TM = {
    -- generation 9
    ACROBATICS = {
      add = {
        "CHARIZARD", "DELIBIRD", "DODRIO", "DODUO", "HONCHKROW", "HOOTHOOT",
        "KLEAVOR", "LUGIA", "MOLTRES", "MURKROW", "NOCTOWL", "SCYTHER",
        "SNEASLER", "ZAPDOS",
      },
    },
    -- generation 9
    AERIAL_ACE = {
      add = {
        "PERRSERKER", "PUPITAR",
      },
    },
    -- generation 9
    AVALANCHE = {
      add = {
        "MR__MIME", "NINETALES", "QUAGSIRE", "SANDSHREW", "SANDSLASH", "SEEL",
        "SLOWPOKE", "SWINUB", "TEDDIURSA", "WOOPER",
      },
    },
    -- generation 9
    BLIZZARD = {
      add = {
        "MR__MIME", "NINETALES", "SANDSHREW", "SANDSLASH", "SENTRET",
        "VULPIX",
      },
    },
    -- generation 9
    BULK_UP = {
      add = {
        "RATICATE", "SNEASEL", "ZAPDOS",
      },
    },
    -- generation 9
    BULLDOZE = {
      add = {
        "BONSLY", "EXEGGUTOR", "MARILL", "POLIWAG", "SLUGMA",
      },
    },
    -- generation 9
    CALM_MIND = {
      add = {
        "ARTICUNO", "CLEFFA", "EXEGGUTOR", "JIGGLYPUFF", "PONYTA", "RAPIDASH",
        "TYPHLOSION", "URSALUNA", "WIGGLYTUFF",
      },
    },
    -- generation 9
    DARK_PULSE = {
      add = {
        "GRIMER", "JIGGLYPUFF", "MAROWAK", "MEWTWO", "MOLTRES", "QWILFISH",
        "RATICATE", "RATTATA", "WIGGLYTUFF",
      },
    },
    -- generation 9
    DAZZLINGLEAM = {
      add = {
        "CLEFFA", "IGGLYBUFF", "MAREEP", "NINETALES", "PONYTA", "RAPIDASH",
        "SUNFLORA", "VULPIX", "WEEZING",
      },
    },
    -- generation 9
    DIG = {
      add = {
        "AMPHAROS", "DONPHAN", "FLAAFFY", "MAREEP", "MUNCHLAX", "PHANPY",
        "SNORLAX", "STANTLER", "TAUROS", "WYRDEER",
      },
    },
    -- generation 9
    DRAGON_PULSE = {
      add = {
        "EXEGGUTOR",
      },
    },
    -- generation 9
    DRAIN_PUNCH = {
      add = {
        "GRIMER", "MANKEY", "MUK", "PRIMEAPE", "QUAGSIRE", "SUDOWOODO",
      },
    },
    -- generation 3
    DYNAMICPUNCH = {
      add = {
        "WEAVILE",
      },
    },
    -- generation 9
    EARTHQUAKE = {
      add = {
        "BONSLY", "EXEGGUTOR", "LAPRAS", "SLUGMA",
      },
    },
    -- generation 9
    ENERGY_BALL = {
      add = {
        "ELECTRODE", "JIGGLYPUFF", "MISDREAVUS", "VENONAT", "VOLTORB",
        "WIGGLYTUFF",
      },
    },
    -- generation 9
    FALSE_SWIPE = {
      add = {
        "BULBASAUR", "CHARMANDER", "CHARMELEON", "IVYSAUR", "JOLTEON",
        "PERRSERKER", "SANDSHREW", "SANDSLASH", "VENUSAUR",
      },
    },
    -- generation 9
    FLAMETHROWER = {
      add = {
        "EXEGGUTOR",
      },
    },
    -- generation 9
    FLAME_CHARGE = {
      add = {
        "TAUROS",
      },
    },
    -- generation 9
    FLASH_CANNON = {
      add = {
        "DIGLETT", "DUGTRIO", "MEOWTH", "PERRSERKER", "SANDSHREW",
        "SANDSLASH",
      },
    },
    -- generation 9
    FOCUS_BLAST = {
      add = {
        "CHANSEY", "CHARMANDER", "CHARMELEON", "DROWZEE", "ELEKID",
        "GRAVELER", "HAUNTER", "SNEASEL", "SNEASLER",
      },
    },
    -- generation 9
    GIGA_DRAIN = {
      add = {
        "CORSOLA", "ELECTRODE", "VOLTORB",
      },
    },
    -- generation 9
    GIGA_IMPACT = {
      add = {
        "DELIBIRD", "DRAGONAIR", "DRATINI", "DUDUNSPARCE", "DUNSPARCE",
        "FARIGIRAF", "GIRAFARIG", "GRIMER", "HITMONCHAN", "HITMONLEE",
        "HITMONTOP", "LARVITAR", "MISDREAVUS", "MUNCHLAX", "MURKROW",
        "OVERQWIL", "PUPITAR", "QWILFISH", "SKARMORY", "SNEASEL", "SNEASLER",
        "SUDOWOODO", "SYLVEON",
      },
    },
    -- generation 9
    GYRO_BALL = {
      add = {
        "MEOWTH",
      },
    },
    -- generation 8
    HAIL = {
      add = {
        "MR__MIME", "NINETALES", "SANDSHREW", "SANDSLASH", "SNEASLER",
        "VULPIX", "ZAPDOS",
      },
    },
    -- generation 9
    HYPER_BEAM = {
      add = {
        "DELIBIRD", "DUDUNSPARCE", "DUNSPARCE", "FARIGIRAF", "GIRAFARIG",
        "GRIMER", "MISDREAVUS", "MURKROW", "OVERQWIL", "SKARMORY", "SNEASLER",
        "STANTLER", "SUDOWOODO", "WYRDEER",
      },
    },
    -- generation 9
    ICE_BEAM = {
      add = {
        "MR__MIME", "NINETALES", "SANDSHREW", "SANDSLASH", "VULPIX",
      },
    },
    -- generation 8
    IRON_TAIL = {
      add = {
        "EXEGGUTOR",
      },
    },
    -- generation 9
    LEECH_LIFE = {
      add = {
        "SANDSHREW", "SANDSLASH",
      },
    },
    -- generation 9
    LIGHT_SCREEN = {
      add = {
        "ARTICUNO", "HOPPIP", "JUMPLUFF", "SKIPLOOM", "UMBREON",
      },
    },
    -- generation 9
    POISON_JAB = {
      add = {
        "FORRETRESS", "GASTLY", "MAGBY", "MAGMAR", "MAGMORTAR", "PINECO",
        "SLOWBRO", "SLOWKING", "VENUSAUR", "WOOPER",
      },
    },
    -- generation 9
    PSYCHIC_M = {
      add = {
        "ARTICUNO", "PONYTA", "RAICHU", "RAPIDASH", "SYLVEON",
      },
    },
    -- generation 9
    RAIN_DANCE = {
      add = {
        "CLODSIRE", "DODRIO", "DODUO", "DONPHAN", "FORRETRESS", "HOPPIP",
        "HOUNDOOM", "HOUNDOUR", "JUMPLUFF", "MAROWAK", "NINETALES", "PHANPY",
        "PINECO", "SKIPLOOM", "SUNFLORA", "SUNKERN", "VULPIX",
      },
    },
    -- generation 9
    REFLECT = {
      add = {
        "AMPHAROS", "ELECTIVIRE", "FLAAFFY", "LAPRAS", "MAREEP", "PICHU",
        "SLOWKING", "UMBREON",
      },
    },
    -- generation 9
    ROAR = {
      add = {
        "AMPHAROS", "CHARMANDER", "CHARMELEON", "CYNDAQUIL", "EEVEE",
        "ESPEON", "FARIGIRAF", "FLAAFFY", "IVYSAUR", "MAGMAR", "MAGMORTAR",
        "SYLVEON", "UMBREON",
      },
    },
    -- generation 9
    ROCK_SLIDE = {
      add = {
        "ARCANINE", "GROWLITHE", "SLOWKING", "WOOPER",
      },
    },
    -- generation 6
    ROCK_SMASH = {
      add = {
        "CURSOLA",
      },
    },
    -- generation 7
    ROOST = {
      add = {
        "SIRFETCH_D",
      },
    },
    -- generation 9
    SANDSTORM = {
      add = {
        "ARCANINE", "DUDUNSPARCE", "DUNSPARCE", "GRIMER", "GROWLITHE",
        "JIGGLYPUFF", "KLEAVOR", "MAGNEMITE", "MAGNETON", "MAGNEZONE", "MUK",
        "SLOWBRO", "SLUGMA", "WIGGLYTUFF",
      },
    },
    -- generation 8
    SCALD = {
      add = {
        "CLODSIRE", "RAIKOU",
      },
    },
    -- generation 9
    SHADOW_BALL = {
      add = {
        "ANNIHILAPE", "ARTICUNO", "MAROWAK", "MOLTRES", "TAUROS",
        "TYPHLOSION",
      },
    },
    -- generation 9
    SHADOW_CLAW = {
      add = {
        "MANKEY", "PRIMEAPE", "RATICATE", "RATTATA",
      },
    },
    -- generation 9
    SLUDGE_BOMB = {
      add = {
        "RATICATE", "RATTATA", "SLOWBRO", "SLOWKING", "SNEASEL",
      },
    },
    -- generation 9
    SOLAR_BEAM = {
      add = {
        "ELECTRODE", "VOLTORB",
      },
    },
    -- generation 8
    STEEL_WING = {
      add = {
        "KLEAVOR",
      },
    },
    -- generation 9
    STONE_EDGE = {
      add = {
        "ARCANINE", "BONSLY", "DIGLETT", "DUDUNSPARCE", "DUNSPARCE",
        "FORRETRESS", "GRIMER", "GROWLITHE", "KABUTO", "MANKEY", "MUK",
        "PHANPY", "SANDSHREW", "SLUGMA", "SWINUB", "WOOPER",
      },
    },
    -- generation 6
    STRENGTH = {
      add = {
        "CURSOLA",
      },
    },
    -- generation 9
    SUNNY_DAY = {
      add = {
        "AMPHAROS", "FLAAFFY", "GYARADOS", "MAREEP",
      },
    },
    -- generation 9.  Pikachu's is PikachuForms' (in both modes, with its
    -- surfing form)
    SURF = {
      add = {
        "PICHU", "RAICHU",
      },
    },
    -- generation 9
    SWIFT = {
      add = {
        "ABRA", "ALAKAZAM", "BLISSEY", "CHANSEY", "CLEFABLE", "CLEFAIRY",
        "CLEFFA", "CUBONE", "DROWZEE", "GRIMER", "HYPNO", "IGGLYBUFF",
        "JIGGLYPUFF", "KADABRA", "MAROWAK", "MUK", "POLITOED", "POLIWAG",
        "POLIWHIRL", "POLIWRATH", "TENTACOOL", "TENTACRUEL", "VICTREEBEL",
        "WEEPINBELL", "WIGGLYTUFF",
      },
    },
    -- generation 9
    SWORDS_DANCE = {
      add = {
        "DIGLETT", "DUGTRIO", "HITMONCHAN", "HITMONLEE", "MEOWTH", "YANMA",
        "YANMEGA",
      },
    },
    -- generation 9
    THIEF = {
      add = {
        "BLISSEY", "CHANSEY", "CLEFABLE", "CLEFAIRY", "CROCONAW", "DONPHAN",
        "FERALIGATR", "GOLDUCK", "HOPPIP", "JIGGLYPUFF", "JUMPLUFF",
        "MOLTRES", "PHANPY", "PSYDUCK", "SKIPLOOM", "TAUROS", "TOTODILE",
        "UMBREON", "WIGGLYTUFF",
      },
    },
    -- generation 9
    THUNDER = {
      add = {
        "GEODUDE", "GOLEM", "GRAVELER", "MAROWAK", "SENTRET",
      },
    },
    -- generation 9
    THUNDERBOLT = {
      add = {
        "GEODUDE", "GOLEM", "GRAVELER", "MAROWAK",
      },
    },
    -- generation 9
    THUNDER_WAVE = {
      add = {
        "ESPEON", "FORRETRESS", "GENGAR", "GEODUDE", "GOLEM", "GRAVELER",
        "MEOWTH", "PERSIAN", "UMBREON",
      },
    },
    -- generation 9
    U_TURN = {
      add = {
        "HONCHKROW", "MURKROW",
      },
    },
    -- generation 9
    VENOSHOCK = {
      add = {
        "RATICATE", "SLOWBRO", "SLOWKING", "SNEASEL", "WOOPER",
      },
    },
    -- generation 9
    VOLT_SWITCH = {
      add = {
        "GEODUDE", "GOLEM", "GRAVELER", "MAREEP",
      },
    },
    -- generation 9
    WATERFALL = {
      add = {
        "CLODSIRE",
      },
    },
    -- generation 9
    WATER_PULSE = {
      add = {
        "CLODSIRE", "SNEASEL", "WEAVILE",
      },
    },
    -- generation 9
    WILD_CHARGE = {
      add = {
        "GEODUDE", "GOLEM", "GRAVELER",
      },
    },
    -- generation 9
    WILL_O_WISP = {
      add = {
        "CORSOLA", "MAROWAK", "TAUROS",
      },
    },
    -- generation 9
    X_SCISSOR = {
      add = {
        "MEOWTH", "PERRSERKER",
      },
    },
  },
  TUTOR = {},
  EGG = {},
}
