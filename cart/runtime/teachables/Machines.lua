-- PR 2 of docs/dev/tm-tutor-egg-plan.md: who learns TM77 to TM87 and the
-- four tutor moves after Signal Beam.  Drafted with tools/teach_draft.lua
-- from Pokemon Showdown's learnsets (2026-12-02): each move as a TM or
-- tutor move of the newest game the species is in, capped at the last
-- games that taught the move widely (Psycho Cut: Sword and Shield's TM;
-- Dual Chop: Ultra Sun and Ultra Moon's tutor), a species newer than those
-- games answering as the stage before it (Kleavor, Sneasler, Annihilape).
--
-- Ours (decision 7):
--   * Discharge and Lava Plume were never taught: every Electric type and
--     the Porygon line (which learn Discharge by level), and every Fire
--     type, plus Mew for both (it learns every TM and tutor move).
--   * Draco Meteor is the Dragons' move: this game's Dragon types learn it
--     (Ampharos, Charizard, Dudunsparce and Yanmega are ours), and Mew,
--     not a Dragon, does not.  Exeggutor learns it for its Alolan form.
--
-- A form reads its species' lists in this game, so a species learns a move
-- its regional form learns (Ninetales' Triple Axel, Weezing's Play Rough).
return {
  TM = {
    MUD_SHOT = {
      add = {
        "AIPOM", "AMBIPOM", "ARBOK", "AZUMARILL", "AZURILL", "BLASTOISE",
        "BONSLY", "CLODSIRE", "CLOYSTER", "DIGLETT", "DONPHAN", "DUDUNSPARCE",
        "DUGTRIO", "DUNSPARCE", "EKANS", "GEODUDE", "GLACEON", "GLIGAR",
        "GLISCOR", "GOLDEEN", "GOLDUCK", "GOLEM", "GRAVELER", "GRIMER",
        "HOUNDOOM", "HOUNDOUR", "KABUTO", "KABUTOPS", "KINGLER", "KRABBY",
        "LARVITAR", "LEAFEON", "MAGCARGO", "MAMOSWINE", "MARILL", "MEW", "MUK",
        "NIDOKING", "NIDOQUEEN", "OCTILLERY", "OMANYTE", "OMASTAR", "OVERQWIL",
        "PHANPY", "PILOSWINE", "POLITOED", "POLIWAG", "POLIWHIRL", "POLIWRATH",
        "PSYDUCK", "PUPITAR", "QUAGSIRE", "QWILFISH", "REMORAID", "RHYDON",
        "RHYHORN", "RHYPERIOR", "SANDSHREW", "SANDSLASH", "SEAKING",
        "SHELLDER", "SHUCKLE", "SLOWBRO", "SLOWKING", "SLOWPOKE", "SLUGMA",
        "SQUIRTLE", "SUDOWOODO", "SWINUB", "TENTACOOL", "TENTACRUEL",
        "TYRANITAR", "URSALUNA", "WARTORTLE", "WOOPER",
      },
    },
    SNARL = {
      add = {
        "ARBOK", "ARCANINE", "EKANS", "ENTEI", "FERALIGATR", "GRANBULL",
        "GRIMER", "GROWLITHE", "HONCHKROW", "HOUNDOOM", "HOUNDOUR", "LARVITAR",
        "MEOWTH", "MEW", "MOLTRES", "MUK", "MURKROW", "NINETALES", "PERSIAN",
        "PUPITAR", "RAIKOU", "RATICATE", "RATTATA", "SLOWKING", "SNEASEL",
        "SNUBBULL", "SUICUNE", "TYRANITAR", "UMBREON", "URSALUNA", "VULPIX",
        "WEAVILE",
      },
    },
    PSYCHO_CUT = {
      add = {
        "ALAKAZAM", "ARTICUNO", "CELEBI", "EXEGGUTOR", "JYNX", "KABUTOPS",
        "KADABRA", "KLEAVOR", "MEW", "MEWTWO", "RAPIDASH", "SCIZOR", "SCYTHER",
        "SNEASEL", "SNEASLER", "STARMIE", "WEAVILE",
      },
    },
    TRIPLE_AXEL = {
      add = {
        "AMBIPOM", "ARTICUNO", "BELLOSSOM", "DELIBIRD", "DEWGONG", "GLACEON",
        "HITMONTOP", "JYNX", "MEW", "MR__MIME", "MR__RIME", "NINETALES",
        "SANDSHREW", "SANDSLASH", "SEEL", "SNEASEL", "WEAVILE",
      },
    },
    FOUL_PLAY = {
      add = {
        "ABRA", "AIPOM", "ALAKAZAM", "AMBIPOM", "ARIADOS", "BONSLY",
        "DELIBIRD", "DIGLETT", "DROWZEE", "DUGTRIO", "ELECTRODE", "FARIGIRAF",
        "GASTLY", "GENGAR", "GIRAFARIG", "HAUNTER", "HONCHKROW", "HOUNDOOM",
        "HOUNDOUR", "HYPNO", "KADABRA", "MEOWTH", "MEW", "MEWTWO",
        "MISDREAVUS", "MISMAGIUS", "MOLTRES", "MR__MIME", "MR__RIME",
        "MURKROW", "NINETALES", "PERRSERKER", "PERSIAN", "PORYGON", "PORYGON2",
        "PORYGON_Z", "SLOWBRO", "SLOWKING", "SLOWPOKE", "SNEASEL", "SPINARAK",
        "SUDOWOODO", "TYRANITAR", "UMBREON", "VOLTORB", "VULPIX", "WEAVILE",
        "XATU",
      },
    },
    PLAY_ROUGH = {
      add = {
        "ARCANINE", "AZUMARILL", "BELLOSSOM", "CLEFABLE", "CLEFAIRY", "CLEFFA",
        "CYNDAQUIL", "DEWGONG", "DONPHAN", "FURRET", "GRANBULL", "GROWLITHE",
        "IGGLYBUFF", "JIGGLYPUFF", "MARILL", "MEOWTH", "MEW", "MILTANK",
        "NINETALES", "PERRSERKER", "PERSIAN", "PHANPY", "PICHU", "PIKACHU",
        "PONYTA", "QUILAVA", "RAICHU", "RAPIDASH", "SENTRET", "SNUBBULL",
        "SYLVEON", "TEDDIURSA", "TOGEKISS", "TOGEPI", "TOGETIC", "TYPHLOSION",
        "URSALUNA", "URSARING", "VULPIX", "WEEZING", "WIGGLYTUFF",
      },
    },
    PHANTOM_FORCE = {
      add = {
        "ANNIHILAPE", "GENGAR", "HAUNTER", "MEW", "MISDREAVUS", "MISMAGIUS",
      },
    },
    FIRE_FANG = {
      add = {
        "AERODACTYL", "ARBOK", "ARCANINE", "CHARIZARD", "CHARMANDER",
        "CHARMELEON", "CYNDAQUIL", "DONPHAN", "EKANS", "ENTEI", "FLAREON",
        "GLIGAR", "GLISCOR", "GRANBULL", "GROWLITHE", "HOUNDOOM", "HOUNDOUR",
        "MEW", "QUILAVA", "RHYDON", "RHYHORN", "RHYPERIOR", "SNUBBULL",
        "STEELIX", "TYPHLOSION", "TYRANITAR",
      },
    },
    ICE_FANG = {
      add = {
        "AERODACTYL", "ARBOK", "CROCONAW", "DONPHAN", "FERALIGATR", "GLACEON",
        "GLIGAR", "GLISCOR", "GRANBULL", "GYARADOS", "MAMOSWINE", "MEW",
        "PILOSWINE", "RHYDON", "RHYHORN", "RHYPERIOR", "SLOWBRO", "SNUBBULL",
        "STEELIX", "SUICUNE", "SWINUB", "TOTODILE", "TYRANITAR",
      },
    },
    THUNDER_FANG = {
      add = {
        "AERODACTYL", "ARBOK", "ARCANINE", "DONPHAN", "GLIGAR", "GLISCOR",
        "GRANBULL", "GROWLITHE", "HOUNDOOM", "HOUNDOUR", "JOLTEON", "MEW",
        "RAIKOU", "RHYDON", "RHYHORN", "RHYPERIOR", "SNUBBULL", "STEELIX",
        "TYRANITAR",
      },
    },
    DISCHARGE = {
      add = {
        "AMPHAROS", "CHINCHOU", "ELECTABUZZ", "ELECTIVIRE", "ELECTRODE",
        "ELEKID", "FLAAFFY", "JOLTEON", "LANTURN", "MAGNEMITE", "MAGNETON",
        "MAGNEZONE", "MAREEP", "MEW", "PICHU", "PIKACHU", "PORYGON",
        "PORYGON2", "PORYGON_Z", "RAICHU", "RAIKOU", "VOLTORB", "ZAPDOS",
      },
      ours = {
        "AMPHAROS", "CHINCHOU", "ELECTABUZZ", "ELECTIVIRE", "ELECTRODE",
        "ELEKID", "FLAAFFY", "JOLTEON", "LANTURN", "MAGNEMITE", "MAGNETON",
        "MAGNEZONE", "MAREEP", "MEW", "PICHU", "PIKACHU", "PORYGON",
        "PORYGON2", "PORYGON_Z", "RAICHU", "RAIKOU", "VOLTORB", "ZAPDOS",
      },
    },
  },
  TUTOR = {
    DUAL_CHOP = {
      add = {
        "ANNIHILAPE", "ELECTABUZZ", "ELECTIVIRE", "ELEKID", "MACHAMP",
        "MACHOKE", "MACHOP", "MAGBY", "MAGMAR", "MAGMORTAR", "MANKEY", "MEW",
        "POLIWRATH", "PRIMEAPE",
      },
    },
    DRACO_METEOR = {
      add = {
        "AMPHAROS", "CHARIZARD", "DRAGONAIR", "DRAGONITE", "DRATINI",
        "DUDUNSPARCE", "EXEGGUTOR", "KINGDRA", "YANMEGA",
      },
      ours = {
        "AMPHAROS", "CHARIZARD", "DUDUNSPARCE", "YANMEGA",
      },
    },
    VACUUM_WAVE = {
      add = {
        "ANNIHILAPE", "GOLDUCK", "HERACROSS", "HITMONCHAN", "HITMONLEE",
        "HITMONTOP", "KLEAVOR", "MEW", "POLIWRATH", "PRIMEAPE", "PSYDUCK",
        "SCIZOR", "SCYTHER", "SNEASEL", "SNEASLER", "TYROGUE", "URSALUNA",
      },
    },
    LAVA_PLUME = {
      add = {
        "ARCANINE", "CHARIZARD", "CHARMANDER", "CHARMELEON", "CYNDAQUIL",
        "ENTEI", "FLAREON", "GROWLITHE", "HOUNDOOM", "HOUNDOUR", "HO_OH",
        "MAGBY", "MAGCARGO", "MAGMAR", "MAGMORTAR", "MEW", "MOLTRES",
        "NINETALES", "OCTILLERY", "PONYTA", "QUILAVA", "RAPIDASH", "SLUGMA",
        "SUNFLORA", "TYPHLOSION", "VULPIX",
      },
      ours = {
        "ARCANINE", "CHARIZARD", "CHARMANDER", "CHARMELEON", "CYNDAQUIL",
        "ENTEI", "FLAREON", "GROWLITHE", "HOUNDOOM", "HOUNDOUR", "HO_OH",
        "MAGBY", "MAGCARGO", "MAGMAR", "MAGMORTAR", "MEW", "MOLTRES",
        "NINETALES", "OCTILLERY", "PONYTA", "QUILAVA", "RAPIDASH", "SLUGMA",
        "SUNFLORA", "TYPHLOSION", "VULPIX",
      },
    },
  },
  EGG = {},
}
