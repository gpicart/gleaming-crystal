-- Made by tools/teach_forms.lua from Pokemon Showdown's learnsets and the
-- rows of the other files here (Teachables.SPLIT): each row split between a
-- species and its regional forms.  Do not edit by hand; run the tool again
-- after a data file changes.
--   * a plain species in `drop`: only its form learns the move;
--   * a form ("SPECIES/FORM") in `add`: it learns the move;
--   * a form in `drop`: it does not take its species' row.
return {
  TM = {
    AERIAL_ACE = {
      add = {
        "MEOWTH/GALARIAN_FORM",
      },
    },
    AVALANCHE = {
      add = {
        "SANDSHREW/ALOLAN_FORM", "SANDSLASH/ALOLAN_FORM",
      },
      drop = {
        "MR__MIME", "NINETALES", "SANDSHREW", "SANDSLASH",
        "WOOPER/PALDEAN_FORM",
      },
    },
    BLIZZARD = {
      drop = {
        "MR__MIME", "NINETALES", "SANDSHREW", "SANDSLASH", "VULPIX",
      },
    },
    BULK_UP = {
      drop = {
        "RATICATE", "SNEASEL", "ZAPDOS",
      },
    },
    BULLDOZE = {
      add = {
        "TYPHLOSION/HISUIAN_FORM",
      },
    },
    CALM_MIND = {
      add = {
        "TYPHLOSION/HISUIAN_FORM",
      },
      drop = {
        "ARTICUNO", "PONYTA", "RAPIDASH", "TYPHLOSION", "URSALUNA",
      },
    },
    DARK_PULSE = {
      add = {
        "GRIMER/ALOLAN_FORM",
      },
      drop = {
        "GRIMER", "MAROWAK", "MOLTRES", "QWILFISH", "RATICATE", "RATTATA",
      },
    },
    DAZZLINGLEAM = {
      add = {
        "PONYTA/GALARIAN_FORM", "RAPIDASH/GALARIAN_FORM", "VULPIX/ALOLAN_FORM",
      },
      drop = {
        "NINETALES", "PONYTA", "RAPIDASH", "VULPIX", "WEEZING",
      },
    },
    DIG = {
      add = {
        "TYPHLOSION/HISUIAN_FORM",
      },
    },
    DRAGON_PULSE = {
      drop = {
        "EXEGGUTOR",
      },
    },
    EARTHQUAKE = {
      add = {
        "TYPHLOSION/HISUIAN_FORM",
      },
    },
    ENERGY_BALL = {
      drop = {
        "ELECTRODE", "VOLTORB",
      },
    },
    FALSE_SWIPE = {
      add = {
        "MEOWTH/GALARIAN_FORM",
      },
      drop = {
        "SANDSHREW/ALOLAN_FORM",
      },
    },
    FLAMETHROWER = {
      drop = {
        "EXEGGUTOR",
      },
    },
    FLAME_CHARGE = {
      drop = {
        "TAUROS",
      },
    },
    FLASH_CANNON = {
      add = {
        "MEOWTH/GALARIAN_FORM", "SANDSHREW/ALOLAN_FORM",
        "SANDSLASH/ALOLAN_FORM",
      },
      drop = {
        "DIGLETT", "DUGTRIO", "MEOWTH", "SANDSHREW", "SANDSLASH",
      },
    },
    FOCUS_BLAST = {
      add = {
        "SNEASEL/HISUIAN_FORM",
      },
      drop = {
        "SNEASEL",
      },
    },
    FOUL_PLAY = {
      add = {
        "MOLTRES/GALARIAN_FORM",
      },
      drop = {
        "MOLTRES", "SNEASEL/HISUIAN_FORM",
      },
    },
    GIGA_DRAIN = {
      drop = {
        "CORSOLA", "ELECTRODE", "VOLTORB",
      },
    },
    GIGA_IMPACT = {
      add = {
        "GRIMER/ALOLAN_FORM",
      },
      drop = {
        "GRIMER",
      },
    },
    GYRO_BALL = {
      drop = {
        "MEOWTH",
      },
    },
    HAIL = {
      drop = {
        "MR__MIME", "NINETALES", "SANDSHREW", "SANDSLASH", "VULPIX",
        "ZAPDOS/GALARIAN_FORM",
      },
    },
    HYPER_BEAM = {
      add = {
        "GRIMER/ALOLAN_FORM", "WEEZING/GALARIAN_FORM",
      },
      drop = {
        "GRIMER",
      },
    },
    ICE_BEAM = {
      drop = {
        "MR__MIME", "NINETALES", "SANDSHREW", "SANDSLASH", "VULPIX",
      },
    },
    ICE_FANG = {
      add = {
        "SLOWBRO/GALARIAN_FORM",
      },
      drop = {
        "SLOWBRO",
      },
    },
    IRON_TAIL = {
      add = {
        "EXEGGUTOR/ALOLAN_FORM",
      },
      drop = {
        "EXEGGUTOR",
      },
    },
    LIQUIDATION = {
      add = {
        "TAUROS/TAUROS_PALDEAN_WATER_FORM",
      },
      drop = {
        "TAUROS",
      },
    },
    MUD_SHOT = {
      add = {
        "URSALUNA/URSALUNA_BLOODMOON_FORM",
      },
      drop = {
        "SANDSHREW/ALOLAN_FORM", "SANDSLASH/ALOLAN_FORM", "URSALUNA",
      },
    },
    PLAY_ROUGH = {
      add = {
        "NINETALES/ALOLAN_FORM", "VULPIX/ALOLAN_FORM", "WEEZING/GALARIAN_FORM",
      },
      drop = {
        "ARCANINE/HISUIAN_FORM", "GROWLITHE/HISUIAN_FORM", "NINETALES",
        "URSALUNA/URSALUNA_BLOODMOON_FORM", "VULPIX", "WEEZING",
      },
    },
    POISON_JAB = {
      drop = {
        "SLOWBRO", "SLOWKING", "WOOPER",
      },
    },
    PSYCHIC_M = {
      drop = {
        "ARTICUNO", "PONYTA", "RAICHU", "RAPIDASH",
      },
    },
    PSYCHO_CUT = {
      add = {
        "ARTICUNO/GALARIAN_FORM", "RAPIDASH/GALARIAN_FORM",
      },
      drop = {
        "ARTICUNO", "EXEGGUTOR/ALOLAN_FORM", "RAPIDASH",
        "SNEASEL/HISUIAN_FORM",
      },
    },
    RAIN_DANCE = {
      add = {
        "ARTICUNO/GALARIAN_FORM", "MOLTRES/GALARIAN_FORM",
        "TAUROS/PALDEAN_FORM", "TAUROS/TAUROS_PALDEAN_FIRE_FORM",
        "WOOPER/PALDEAN_FORM", "ZAPDOS/GALARIAN_FORM",
      },
      drop = {
        "MAROWAK", "NINETALES", "VULPIX",
      },
    },
    REFLECT = {
      drop = {
        "SLOWKING/GALARIAN_FORM",
      },
    },
    ROCK_SLIDE = {
      add = {
        "TAUROS/PALDEAN_FORM", "TAUROS/TAUROS_PALDEAN_FIRE_FORM",
        "TAUROS/TAUROS_PALDEAN_WATER_FORM", "TYPHLOSION/HISUIAN_FORM",
      },
      drop = {
        "ARCANINE", "GROWLITHE", "SLOWKING/GALARIAN_FORM",
      },
    },
    SANDSTORM = {
      add = {
        "ARCANINE/HISUIAN_FORM", "GROWLITHE/HISUIAN_FORM",
        "MOLTRES/GALARIAN_FORM", "SLOWBRO/GALARIAN_FORM",
        "TAUROS/PALDEAN_FORM", "TAUROS/TAUROS_PALDEAN_FIRE_FORM",
        "TAUROS/TAUROS_PALDEAN_WATER_FORM", "ZAPDOS/GALARIAN_FORM",
      },
      drop = {
        "ARCANINE", "GROWLITHE", "SLOWBRO",
      },
    },
    SHADOW_BALL = {
      drop = {
        "ARTICUNO", "MAROWAK", "MOLTRES", "TAUROS/PALDEAN_FORM",
        "TAUROS/TAUROS_PALDEAN_FIRE_FORM", "TAUROS/TAUROS_PALDEAN_WATER_FORM",
      },
    },
    SHADOW_CLAW = {
      drop = {
        "RATICATE", "RATTATA",
      },
    },
    SLUDGE_BOMB = {
      drop = {
        "RATICATE", "RATTATA", "SLOWBRO", "SLOWKING", "SNEASEL",
      },
    },
    SNARL = {
      add = {
        "GRIMER/ALOLAN_FORM", "MOLTRES/GALARIAN_FORM", "MUK/ALOLAN_FORM",
        "RATICATE/ALOLAN_FORM", "RATTATA/ALOLAN_FORM",
        "SLOWKING/GALARIAN_FORM", "URSALUNA/URSALUNA_BLOODMOON_FORM",
      },
      drop = {
        "GRIMER", "GROWLITHE/HISUIAN_FORM", "MEOWTH/GALARIAN_FORM", "MOLTRES",
        "MUK", "NINETALES/ALOLAN_FORM", "RATICATE", "RATTATA", "SLOWKING",
        "SNEASEL/HISUIAN_FORM", "URSALUNA", "VULPIX/ALOLAN_FORM",
      },
    },
    SOLAR_BEAM = {
      drop = {
        "ELECTRODE", "VOLTORB",
      },
    },
    STONE_EDGE = {
      add = {
        "TAUROS/PALDEAN_FORM", "TAUROS/TAUROS_PALDEAN_FIRE_FORM",
        "TAUROS/TAUROS_PALDEAN_WATER_FORM",
      },
      drop = {
        "ARCANINE", "GRIMER", "GROWLITHE", "MUK", "SANDSHREW/ALOLAN_FORM",
      },
    },
    SUNNY_DAY = {
      add = {
        "ARTICUNO/GALARIAN_FORM", "MOLTRES/GALARIAN_FORM",
        "TAUROS/PALDEAN_FORM", "ZAPDOS/GALARIAN_FORM",
      },
    },
    SURF = {
      add = {
        "TAUROS/PALDEAN_FORM",
      },
    },
    SWIFT = {
      add = {
        "GRIMER/ALOLAN_FORM",
      },
      drop = {
        "GRIMER",
      },
    },
    SWORDS_DANCE = {
      drop = {
        "MEOWTH",
      },
    },
    THIEF = {
      drop = {
        "MOLTRES",
      },
    },
    THUNDER = {
      add = {
        "GRIMER/ALOLAN_FORM", "MUK/ALOLAN_FORM",
      },
      drop = {
        "GEODUDE", "GOLEM", "GRAVELER", "MAROWAK",
      },
    },
    THUNDERBOLT = {
      add = {
        "GRIMER/ALOLAN_FORM", "MUK/ALOLAN_FORM",
      },
      drop = {
        "GEODUDE", "GOLEM", "GRAVELER", "MAROWAK",
      },
    },
    THUNDER_WAVE = {
      drop = {
        "GEODUDE", "GOLEM", "GRAVELER", "MEOWTH/GALARIAN_FORM",
      },
    },
    TRIPLE_AXEL = {
      add = {
        "MR__MIME/GALARIAN_FORM", "NINETALES/ALOLAN_FORM",
        "SANDSHREW/ALOLAN_FORM", "SANDSLASH/ALOLAN_FORM",
      },
      drop = {
        "ARTICUNO/GALARIAN_FORM", "MR__MIME", "NINETALES", "SANDSHREW",
        "SANDSLASH", "SNEASEL/HISUIAN_FORM",
      },
    },
    VENOSHOCK = {
      drop = {
        "RATICATE", "SLOWBRO", "SLOWKING", "SNEASEL", "WOOPER",
      },
    },
    VOLT_SWITCH = {
      drop = {
        "GEODUDE", "GOLEM", "GRAVELER",
      },
    },
    WATERFALL = {
      add = {
        "WOOPER/PALDEAN_FORM",
      },
    },
    WATER_PULSE = {
      add = {
        "WOOPER/PALDEAN_FORM",
      },
      drop = {
        "SNEASEL/HISUIAN_FORM",
      },
    },
    WILD_CHARGE = {
      drop = {
        "GEODUDE", "GOLEM", "GRAVELER",
      },
    },
    WILL_O_WISP = {
      add = {
        "TAUROS/TAUROS_PALDEAN_FIRE_FORM",
      },
      drop = {
        "CORSOLA", "MAROWAK", "TAUROS",
      },
    },
    X_SCISSOR = {
      add = {
        "MEOWTH/GALARIAN_FORM",
      },
      drop = {
        "MEOWTH",
      },
    },
  },
  TUTOR = {
    AQUA_TAIL = {
      add = {
        "NINETALES/ALOLAN_FORM", "SANDSHREW/ALOLAN_FORM",
        "SANDSLASH/ALOLAN_FORM", "VULPIX/ALOLAN_FORM",
      },
      drop = {
        "NINETALES", "SANDSHREW", "SANDSLASH", "VULPIX",
      },
    },
    DOUBLE_EDGE = {
      add = {
        "WEEZING/GALARIAN_FORM",
      },
      drop = {
        "WEEZING",
      },
    },
    DRACO_METEOR = {
      add = {
        "EXEGGUTOR/ALOLAN_FORM",
      },
      drop = {
        "EXEGGUTOR",
      },
    },
    DREAM_EATER = {
      drop = {
        "MAROWAK",
      },
    },
    HYPER_VOICE = {
      add = {
        "ARTICUNO/GALARIAN_FORM", "MOLTRES/GALARIAN_FORM",
      },
      drop = {
        "ARTICUNO", "MOLTRES",
      },
    },
    ICE_PUNCH = {
      drop = {
        "SANDSHREW", "SANDSLASH",
      },
    },
    ICY_WIND = {
      add = {
        "SANDSHREW/ALOLAN_FORM", "SANDSLASH/ALOLAN_FORM",
      },
      drop = {
        "NINETALES", "SANDSHREW", "SANDSLASH", "VULPIX",
      },
    },
    IRON_HEAD = {
      add = {
        "EXEGGUTOR/ALOLAN_FORM",
      },
      drop = {
        "DIGLETT", "DUGTRIO", "EXEGGUTOR", "GRAVELER/ALOLAN_FORM", "MEOWTH",
        "SANDSHREW", "SANDSLASH",
      },
    },
    KNOCK_OFF = {
      add = {
        "EXEGGUTOR/ALOLAN_FORM", "RATICATE/ALOLAN_FORM",
      },
      drop = {
        "EXEGGUTOR", "GRIMER", "RATICATE", "ZAPDOS",
      },
    },
    SEED_BOMB = {
      add = {
        "ELECTRODE/HISUIAN_FORM", "VOLTORB/HISUIAN_FORM",
      },
      drop = {
        "ELECTRODE", "VOLTORB",
      },
    },
    SIGNAL_BEAM = {
      drop = {
        "ARTICUNO/GALARIAN_FORM", "ELECTRODE/HISUIAN_FORM",
        "MR__MIME/GALARIAN_FORM", "QWILFISH/HISUIAN_FORM",
        "SLOWBRO/GALARIAN_FORM", "SLOWKING/GALARIAN_FORM",
        "SLOWPOKE/GALARIAN_FORM", "VOLTORB/HISUIAN_FORM",
        "ZAPDOS/GALARIAN_FORM",
      },
    },
    SKILL_SWAP = {
      add = {
        "RAICHU/ALOLAN_FORM",
      },
      drop = {
        "ARTICUNO", "RAICHU",
      },
    },
    TRICK = {
      add = {
        "ARTICUNO/GALARIAN_FORM",
      },
      drop = {
        "ARTICUNO",
      },
    },
    TRICK_ROOM = {
      drop = {
        "ARTICUNO", "RAPIDASH",
      },
    },
    VACUUM_WAVE = {
      add = {
        "SNEASEL/HISUIAN_FORM", "URSALUNA/URSALUNA_BLOODMOON_FORM",
      },
      drop = {
        "SNEASEL", "URSALUNA",
      },
    },
    ZEN_HEADBUTT = {
      drop = {
        "PONYTA", "RAPIDASH",
      },
    },
  },
  EGG = {
    AGILITY = {
      add = {
        "VULPIX/ALOLAN_FORM",
      },
    },
    AQUA_TAIL = {
      add = {
        "QWILFISH/HISUIAN_FORM",
      },
      drop = {
        "QWILFISH",
      },
    },
    BUBBLE_BEAM = {
      add = {
        "QWILFISH/HISUIAN_FORM",
      },
    },
    COUNTER = {
      add = {
        "GEODUDE/ALOLAN_FORM", "SANDSHREW/ALOLAN_FORM", "SNEASEL/HISUIAN_FORM",
      },
      drop = {
        "FARFETCH_D", "GEODUDE", "GOLEM/ALOLAN_FORM", "GRAVELER/ALOLAN_FORM",
      },
    },
    CURSE = {
      add = {
        "MEOWTH/GALARIAN_FORM", "SANDSHREW/ALOLAN_FORM",
      },
      drop = {
        "CORSOLA/GALARIAN_FORM", "EXEGGUTOR/ALOLAN_FORM", "GOLEM/ALOLAN_FORM",
        "GRAVELER/ALOLAN_FORM", "MAROWAK/ALOLAN_FORM", "MEOWTH",
        "MUK/ALOLAN_FORM", "PERSIAN/ALOLAN_FORM", "SANDSHREW",
        "SANDSLASH/ALOLAN_FORM", "TYPHLOSION/HISUIAN_FORM",
        "WEEZING/GALARIAN_FORM",
      },
    },
    DESTINY_BOND = {
      add = {
        "CORSOLA/GALARIAN_FORM",
      },
      drop = {
        "CORSOLA",
      },
    },
    DOUBLE_EDGE = {
      add = {
        "FARFETCH_D/GALARIAN_FORM", "MEOWTH/GALARIAN_FORM",
      },
      drop = {
        "ARCANINE/HISUIAN_FORM", "FARFETCH_D", "MEOWTH", "PERSIAN/ALOLAN_FORM",
        "RAPIDASH/GALARIAN_FORM", "URSALUNA/URSALUNA_BLOODMOON_FORM",
      },
    },
    DYNAMICPUNCH = {
      drop = {
        "GEODUDE/ALOLAN_FORM", "GOLEM/ALOLAN_FORM", "GRAVELER/ALOLAN_FORM",
      },
    },
    ENCORE = {
      add = {
        "VULPIX/ALOLAN_FORM",
      },
    },
    ENDURE = {
      add = {
        "DIGLETT/ALOLAN_FORM", "SANDSHREW/ALOLAN_FORM",
      },
      drop = {
        "GOLEM/ALOLAN_FORM", "GRAVELER/ALOLAN_FORM",
      },
    },
    HAZE = {
      add = {
        "QWILFISH/HISUIAN_FORM", "WOOPER/PALDEAN_FORM",
      },
      drop = {
        "WOOPER",
      },
    },
    HONE_CLAWS = {
      drop = {
        "DUGTRIO/ALOLAN_FORM", "SANDSLASH/ALOLAN_FORM",
      },
    },
    ICE_SHARD = {
      add = {
        "SANDSHREW/ALOLAN_FORM",
      },
      drop = {
        "SANDSHREW", "SANDSLASH/ALOLAN_FORM",
      },
    },
    LEECH_SEED = {
      add = {
        "VOLTORB/HISUIAN_FORM",
      },
      drop = {
        "ELECTRODE/HISUIAN_FORM", "VOLTORB",
      },
    },
    MIRROR_COAT = {
      add = {
        "SANDSHREW/ALOLAN_FORM",
      },
      drop = {
        "SANDSHREW", "SANDSLASH/ALOLAN_FORM",
      },
    },
    MOONBLAST = {
      add = {
        "VULPIX/ALOLAN_FORM",
      },
      drop = {
        "NINETALES/ALOLAN_FORM", "VULPIX",
      },
    },
    MUD_SLAP = {
      drop = {
        "SANDSHREW/ALOLAN_FORM", "SANDSLASH/ALOLAN_FORM",
      },
    },
    NIGHT_SLASH = {
      add = {
        "SNEASEL/HISUIAN_FORM",
      },
      drop = {
        "SNEASEL",
      },
    },
    POISONPOWDER = {
      drop = {
        "EXEGGUTOR/ALOLAN_FORM",
      },
    },
    SLEEP_POWDER = {
      drop = {
        "EXEGGUTOR/ALOLAN_FORM",
      },
    },
    STUN_SPORE = {
      drop = {
        "EXEGGUTOR/ALOLAN_FORM",
      },
    },
    THRASH = {
      add = {
        "DIGLETT/ALOLAN_FORM",
      },
      drop = {
        "DIGLETT", "DUGTRIO/ALOLAN_FORM",
      },
    },
    ZAP_CANNON = {
      add = {
        "GEODUDE/ALOLAN_FORM",
      },
      drop = {
        "GEODUDE", "GOLEM/ALOLAN_FORM", "GRAVELER/ALOLAN_FORM",
      },
    },
  },
}
