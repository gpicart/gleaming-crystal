-- The role of each fully evolved Pokemon, which its MOVESETS GLEAMING list
-- follows (docs/dev/learnset-audit-plan.md, decision 3).  Data for
-- tools/learnset_report.lua and the tests; the game does not read it.
--
-- Each entry is { role, side, set-up move }:
--   * role: "attacker", "defensive" (its recovery, a status or hazard move
--     and one reliable attack of its type), "support" (powders, screens,
--     sleep early, and an attack so it is not helpless), "setup" (an
--     attacker whose plan is the set-up move, learned by level 45), or
--     "fixed" (a Pokemon whose moves are its gimmick: Ditto, Unown,
--     Smeargle, Wobbuffet; its list is not checked);
--   * side: "physical", "special" or "mixed", the side its attacks of its
--     type should be on (Attack and Sp. Attack 20 or more apart, unless
--     overruled);
--   * the set-up move, for "setup".
-- The first draft was guessed from the base stats (bulk is the average of
-- HP, Defense and Sp. Defense) and the ROM's level-up moves, then read by
-- hand; gpicart overrules any of them in the batch tables.  The earlier
-- stages carry the same moves at the same level or earlier, so only the
-- final stage has a role.  Keys are "SPECIES" or "SPECIES/FORM", in
-- Polished's species order.
return {
  VENUSAUR = { "attacker", "special" }, -- Atk 87, SpA 103, bulk 88, Spe 80
  CHARIZARD = { "attacker", "mixed" }, -- Atk 101, SpA 109, bulk 75, Spe 100
  BLASTOISE = { "attacker", "mixed" }, -- Atk 83, SpA 90, bulk 95, Spe 78
  BUTTERFREE = { "support", "special" }, -- Atk 45, SpA 100, bulk 72, Spe 90
  BEEDRILL = { "attacker", "physical" }, -- Atk 105, SpA 55, bulk 68, Spe 85
  PIDGEOT = { "attacker", "special" }, -- Atk 60, SpA 115, bulk 74, Spe 101
  RATICATE = { "attacker", "physical" }, -- Atk 92, SpA 50, bulk 63, Spe 108
  ["RATICATE/ALOLAN_FORM"] = { "attacker", "physical" }, -- Atk 82, SpA 40, bulk 77, Spe 88
  FEAROW = { "attacker", "physical" }, -- Atk 95, SpA 61, bulk 76, Spe 100
  ARBOK = { "attacker", "physical" }, -- Atk 110, SpA 55, bulk 70, Spe 80
  RAICHU = { "attacker", "mixed" }, -- Atk 100, SpA 100, bulk 65, Spe 120
  ["RAICHU/ALOLAN_FORM"] = { "attacker", "mixed" }, -- Atk 95, SpA 105, bulk 65, Spe 120
  SANDSLASH = { "attacker", "physical" }, -- Atk 100, SpA 45, bulk 80, Spe 65
  ["SANDSLASH/ALOLAN_FORM"] = { "attacker", "physical" }, -- Atk 100, SpA 25, bulk 87, Spe 65
  NIDOQUEEN = { "attacker", "mixed" }, -- Atk 82, SpA 95, bulk 87, Spe 76
  NIDOKING = { "attacker", "physical" }, -- Atk 112, SpA 85, bulk 78, Spe 85
  CLEFABLE = { "attacker", "special" }, -- Atk 70, SpA 95, bulk 86, Spe 60
  NINETALES = { "setup", "special", "NASTY_PLOT" }, -- Atk 67, SpA 91, bulk 79, Spe 109
  ["NINETALES/ALOLAN_FORM"] = { "setup", "mixed", "NASTY_PLOT" }, -- Atk 67, SpA 81, bulk 83, Spe 109
  WIGGLYTUFF = { "support", "special" }, -- Atk 60, SpA 95, bulk 88, Spe 45
  VILEPLUME = { "attacker", "special" }, -- Atk 80, SpA 120, bulk 87, Spe 50
  PARASECT = { "support", "physical" }, -- Atk 115, SpA 55, bulk 83, Spe 30
  VENOMOTH = { "support", "special" }, -- Atk 65, SpA 110, bulk 68, Spe 90
  DUGTRIO = { "attacker", "physical" }, -- Atk 100, SpA 50, bulk 52, Spe 120
  ["DUGTRIO/ALOLAN_FORM"] = { "attacker", "physical" }, -- Atk 100, SpA 50, bulk 55, Spe 110
  PERSIAN = { "attacker", "physical" }, -- Atk 80, SpA 75, bulk 63, Spe 115
  ["PERSIAN/ALOLAN_FORM"] = { "attacker", "special" }, -- Atk 70, SpA 85, bulk 63, Spe 115
  GOLDUCK = { "attacker", "special" }, -- Atk 82, SpA 95, bulk 79, Spe 85
  ARCANINE = { "attacker", "mixed" }, -- Atk 110, SpA 100, bulk 83, Spe 95
  ["ARCANINE/HISUIAN_FORM"] = { "attacker", "physical" }, -- Atk 115, SpA 95, bulk 85, Spe 90
  POLIWRATH = { "attacker", "physical" }, -- Atk 105, SpA 60, bulk 92, Spe 70
  ALAKAZAM = { "setup", "special", "CALM_MIND" }, -- Atk 50, SpA 135, bulk 68, Spe 120
  MACHAMP = { "attacker", "physical" }, -- Atk 130, SpA 65, bulk 85, Spe 60
  VICTREEBEL = { "attacker", "mixed" }, -- Atk 115, SpA 110, bulk 72, Spe 70
  TENTACRUEL = { "defensive", "special" }, -- Atk 70, SpA 80, bulk 88, Spe 100
  GOLEM = { "attacker", "physical" }, -- Atk 120, SpA 55, bulk 95, Spe 50
  ["GOLEM/ALOLAN_FORM"] = { "attacker", "physical" }, -- Atk 120, SpA 55, bulk 95, Spe 50
  RAPIDASH = { "attacker", "physical" }, -- Atk 100, SpA 80, bulk 72, Spe 105
  ["RAPIDASH/GALARIAN_FORM"] = { "attacker", "physical" }, -- Atk 100, SpA 80, bulk 72, Spe 105
  SLOWBRO = { "defensive", "special" }, -- Atk 75, SpA 100, bulk 98, Spe 30
  ["SLOWBRO/GALARIAN_FORM"] = { "attacker", "mixed" }, -- Atk 100, SpA 100, bulk 90, Spe 30
  FARFETCH_D = { "attacker", "physical" }, -- Atk 90, SpA 58, bulk 56, Spe 60
  ["FARFETCH_D/GALARIAN_FORM"] = { "attacker", "physical" }, -- Atk 95, SpA 58, bulk 56, Spe 55
  DODRIO = { "attacker", "physical" }, -- Atk 110, SpA 60, bulk 63, Spe 110
  DEWGONG = { "defensive", "special" }, -- Atk 70, SpA 80, bulk 88, Spe 70
  MUK = { "attacker", "physical" }, -- Atk 105, SpA 65, bulk 93, Spe 50
  ["MUK/ALOLAN_FORM"] = { "attacker", "physical" }, -- Atk 105, SpA 65, bulk 93, Spe 50
  CLOYSTER = { "setup", "mixed", "SHELL_SMASH" }, -- Atk 95, SpA 85, bulk 92, Spe 70
  GENGAR = { "attacker", "special" }, -- Atk 60, SpA 130, bulk 70, Spe 110
  HYPNO = { "support", "mixed" }, -- Atk 73, SpA 73, bulk 92, Spe 62
  KINGLER = { "attacker", "physical" }, -- Atk 130, SpA 50, bulk 73, Spe 75
  ELECTRODE = { "attacker", "special" }, -- Atk 50, SpA 80, bulk 70, Spe 150
  ["ELECTRODE/HISUIAN_FORM"] = { "attacker", "special" }, -- Atk 50, SpA 80, bulk 70, Spe 150
  EXEGGUTOR = { "attacker", "special" }, -- Atk 95, SpA 125, bulk 85, Spe 55
  ["EXEGGUTOR/ALOLAN_FORM"] = { "attacker", "special" }, -- Atk 105, SpA 125, bulk 85, Spe 45
  MAROWAK = { "attacker", "physical" }, -- Atk 80, SpA 50, bulk 83, Spe 70
  ["MAROWAK/ALOLAN_FORM"] = { "attacker", "physical" }, -- Atk 80, SpA 50, bulk 83, Spe 70
  HITMONLEE = { "attacker", "physical" }, -- Atk 120, SpA 35, bulk 71, Spe 87
  HITMONCHAN = { "attacker", "physical" }, -- Atk 105, SpA 35, bulk 80, Spe 76
  WEEZING = { "attacker", "mixed" }, -- Atk 90, SpA 85, bulk 85, Spe 60
  ["WEEZING/GALARIAN_FORM"] = { "attacker", "mixed" }, -- Atk 90, SpA 85, bulk 85, Spe 60
  KANGASKHAN = { "attacker", "physical" }, -- Atk 95, SpA 40, bulk 88, Spe 90
  SEAKING = { "attacker", "physical" }, -- Atk 112, SpA 55, bulk 75, Spe 83
  STARMIE = { "attacker", "special" }, -- Atk 75, SpA 100, bulk 77, Spe 115
  MR__MIME = { "support", "special" }, -- Atk 35, SpA 110, bulk 75, Spe 95
  ["MR__MIME/GALARIAN_FORM"] = { "support", "special" }, -- Atk 70, SpA 90, bulk 68, Spe 100
  JYNX = { "attacker", "special" }, -- Atk 43, SpA 120, bulk 79, Spe 96
  PINSIR = { "attacker", "physical" }, -- Atk 125, SpA 55, bulk 78, Spe 85
  TAUROS = { "attacker", "physical" }, -- Atk 110, SpA 40, bulk 80, Spe 110
  ["TAUROS/TAUROS_PALDEAN_WATER_FORM"] = { "attacker", "physical" }, -- Atk 110, SpA 40, bulk 83, Spe 100
  ["TAUROS/TAUROS_PALDEAN_FIRE_FORM"] = { "attacker", "physical" }, -- Atk 110, SpA 40, bulk 83, Spe 100
  ["TAUROS/PALDEAN_FORM"] = { "attacker", "physical" }, -- Atk 120, SpA 30, bulk 83, Spe 100
  GYARADOS = { "setup", "physical", "DRAGON_DANCE" }, -- Atk 125, SpA 60, bulk 91, Spe 81
  ["GYARADOS/GYARADOS_RED_FORM"] = { "setup", "physical", "DRAGON_DANCE" }, -- Atk 125, SpA 60, bulk 91, Spe 81
  LAPRAS = { "attacker", "mixed" }, -- Atk 85, SpA 85, bulk 102, Spe 60
  DITTO = { "fixed", "mixed" }, -- Atk 28, SpA 28, bulk 58, Spe 108
  VAPOREON = { "defensive", "special" }, -- Atk 65, SpA 110, bulk 95, Spe 65
  JOLTEON = { "attacker", "special" }, -- Atk 65, SpA 110, bulk 73, Spe 130
  FLAREON = { "attacker", "physical" }, -- Atk 130, SpA 65, bulk 78, Spe 95
  OMASTAR = { "setup", "special", "SHELL_SMASH" }, -- Atk 60, SpA 115, bulk 88, Spe 55
  KABUTOPS = { "attacker", "physical" }, -- Atk 115, SpA 65, bulk 78, Spe 80
  AERODACTYL = { "attacker", "physical" }, -- Atk 105, SpA 60, bulk 73, Spe 130
  SNORLAX = { "setup", "physical", "BELLY_DRUM" }, -- Atk 110, SpA 65, bulk 112, Spe 30
  ARTICUNO = { "defensive", "special" }, -- Atk 85, SpA 95, bulk 105, Spe 85
  ["ARTICUNO/GALARIAN_FORM"] = { "attacker", "special" }, -- Atk 85, SpA 125, bulk 92, Spe 95
  ZAPDOS = { "attacker", "special" }, -- Atk 90, SpA 125, bulk 88, Spe 100
  ["ZAPDOS/GALARIAN_FORM"] = { "attacker", "physical" }, -- Atk 125, SpA 85, bulk 90, Spe 100
  MOLTRES = { "attacker", "special" }, -- Atk 100, SpA 125, bulk 88, Spe 90
  ["MOLTRES/GALARIAN_FORM"] = { "setup", "special", "NASTY_PLOT" }, -- Atk 85, SpA 100, bulk 102, Spe 90
  DRAGONITE = { "setup", "physical", "DRAGON_DANCE" }, -- Atk 134, SpA 100, bulk 95, Spe 80
  MEWTWO = { "setup", "special", "NASTY_PLOT" }, -- Atk 110, SpA 154, bulk 95, Spe 130
  ["MEWTWO/MEWTWO_ARMORED_FORM"] = { "setup", "special", "NASTY_PLOT" }, -- Atk 110, SpA 134, bulk 102, Spe 130
  MEW = { "setup", "mixed", "NASTY_PLOT" }, -- Atk 100, SpA 100, bulk 100, Spe 100
  MEGANIUM = { "defensive", "mixed" }, -- Atk 82, SpA 93, bulk 93, Spe 80
  TYPHLOSION = { "attacker", "special" }, -- Atk 84, SpA 110, bulk 80, Spe 100
  ["TYPHLOSION/HISUIAN_FORM"] = { "attacker", "special" }, -- Atk 84, SpA 120, bulk 79, Spe 95
  FERALIGATR = { "attacker", "physical" }, -- Atk 110, SpA 69, bulk 89, Spe 88
  FURRET = { "attacker", "physical" }, -- Atk 85, SpA 45, bulk 70, Spe 105
  NOCTOWL = { "attacker", "special" }, -- Atk 50, SpA 96, bulk 82, Spe 70
  LEDIAN = { "support", "physical" }, -- Atk 95, SpA 50, bulk 73, Spe 85
  ARIADOS = { "support", "physical" }, -- Atk 90, SpA 60, bulk 70, Spe 90
  CROBAT = { "attacker", "physical" }, -- Atk 90, SpA 70, bulk 82, Spe 130
  LANTURN = { "attacker", "special" }, -- Atk 58, SpA 91, bulk 90, Spe 67
  XATU = { "attacker", "special" }, -- Atk 65, SpA 105, bulk 72, Spe 95
  AMPHAROS = { "attacker", "special" }, -- Atk 75, SpA 125, bulk 93, Spe 65
  BELLOSSOM = { "attacker", "special" }, -- Atk 80, SpA 100, bulk 93, Spe 50
  AZUMARILL = { "attacker", "special" }, -- Atk 50, SpA 90, bulk 87, Spe 50
  SUDOWOODO = { "attacker", "physical" }, -- Atk 115, SpA 30, bulk 97, Spe 30
  POLITOED = { "attacker", "special" }, -- Atk 75, SpA 90, bulk 90, Spe 75
  JUMPLUFF = { "support", "special" }, -- Atk 55, SpA 75, bulk 80, Spe 110
  SUNFLORA = { "attacker", "special" }, -- Atk 75, SpA 105, bulk 78, Spe 60
  QUAGSIRE = { "defensive", "physical" }, -- Atk 95, SpA 65, bulk 85, Spe 35
  ESPEON = { "attacker", "special" }, -- Atk 65, SpA 130, bulk 73, Spe 110
  UMBREON = { "defensive", "mixed" }, -- Atk 65, SpA 60, bulk 112, Spe 65
  SLOWKING = { "setup", "special", "NASTY_PLOT" }, -- Atk 75, SpA 100, bulk 98, Spe 30
  ["SLOWKING/GALARIAN_FORM"] = { "setup", "special", "NASTY_PLOT" }, -- Atk 65, SpA 110, bulk 98, Spe 30
  UNOWN = { "fixed", "mixed" }, -- Atk 72, SpA 72, bulk 48, Spe 72
  WOBBUFFET = { "fixed", "mixed" }, -- Atk 33, SpA 33, bulk 102, Spe 33
  FORRETRESS = { "defensive", "physical" }, -- Atk 90, SpA 60, bulk 92, Spe 40
  STEELIX = { "defensive", "physical" }, -- Atk 105, SpA 45, bulk 113, Spe 30
  GRANBULL = { "attacker", "physical" }, -- Atk 120, SpA 60, bulk 75, Spe 45
  QWILFISH = { "attacker", "physical" }, -- Atk 95, SpA 55, bulk 68, Spe 85
  ["QWILFISH/HISUIAN_FORM"] = { "attacker", "physical" }, -- Atk 95, SpA 55, bulk 68, Spe 85
  SCIZOR = { "attacker", "physical" }, -- Atk 130, SpA 55, bulk 83, Spe 65
  SHUCKLE = { "defensive", "mixed" }, -- Atk 10, SpA 10, bulk 160, Spe 5
  HERACROSS = { "attacker", "physical" }, -- Atk 125, SpA 40, bulk 83, Spe 85
  MAGCARGO = { "setup", "special", "SHELL_SMASH" }, -- Atk 50, SpA 110, bulk 103, Spe 30
  CORSOLA = { "defensive", "special" }, -- Atk 55, SpA 65, bulk 85, Spe 35
  ["CORSOLA/GALARIAN_FORM"] = { "defensive", "special" }, -- Atk 55, SpA 65, bulk 87, Spe 30
  OCTILLERY = { "attacker", "mixed" }, -- Atk 110, SpA 110, bulk 77, Spe 45
  DELIBIRD = { "support", "mixed" }, -- Atk 85, SpA 85, bulk 62, Spe 85
  MANTINE = { "defensive", "special" }, -- Atk 40, SpA 80, bulk 98, Spe 70
  SKARMORY = { "defensive", "physical" }, -- Atk 80, SpA 40, bulk 98, Spe 70
  HOUNDOOM = { "setup", "special", "NASTY_PLOT" }, -- Atk 90, SpA 110, bulk 68, Spe 95
  KINGDRA = { "setup", "mixed", "DRAGON_DANCE" }, -- Atk 95, SpA 95, bulk 88, Spe 85
  DONPHAN = { "attacker", "physical" }, -- Atk 120, SpA 60, bulk 90, Spe 50
  SMEARGLE = { "fixed", "mixed" }, -- Atk 20, SpA 20, bulk 45, Spe 100
  HITMONTOP = { "attacker", "physical" }, -- Atk 95, SpA 35, bulk 85, Spe 70
  MILTANK = { "defensive", "physical" }, -- Atk 80, SpA 40, bulk 90, Spe 100
  BLISSEY = { "defensive", "special" }, -- Atk 10, SpA 75, bulk 133, Spe 55
  RAIKOU = { "setup", "special", "CALM_MIND" }, -- Atk 85, SpA 115, bulk 88, Spe 115
  ENTEI = { "attacker", "physical" }, -- Atk 115, SpA 90, bulk 92, Spe 100
  SUICUNE = { "setup", "special", "CALM_MIND" }, -- Atk 75, SpA 90, bulk 110, Spe 85
  TYRANITAR = { "attacker", "physical" }, -- Atk 134, SpA 95, bulk 103, Spe 61
  LUGIA = { "defensive", "mixed" }, -- Atk 90, SpA 90, bulk 130, Spe 110
  HO_OH = { "attacker", "physical" }, -- Atk 130, SpA 110, bulk 117, Spe 90
  CELEBI = { "setup", "mixed", "NASTY_PLOT" }, -- Atk 100, SpA 100, bulk 100, Spe 100
  AMBIPOM = { "attacker", "physical" }, -- Atk 105, SpA 68, bulk 69, Spe 115
  MISMAGIUS = { "attacker", "special" }, -- Atk 60, SpA 110, bulk 77, Spe 110
  HONCHKROW = { "attacker", "physical" }, -- Atk 125, SpA 105, bulk 70, Spe 71
  WEAVILE = { "attacker", "physical" }, -- Atk 120, SpA 45, bulk 73, Spe 125
  MAGNEZONE = { "attacker", "special" }, -- Atk 70, SpA 130, bulk 92, Spe 60
  LICKILICKY = { "defensive", "mixed" }, -- Atk 85, SpA 80, bulk 100, Spe 50
  RHYPERIOR = { "attacker", "physical" }, -- Atk 140, SpA 55, bulk 103, Spe 40
  TANGROWTH = { "attacker", "mixed" }, -- Atk 100, SpA 110, bulk 92, Spe 50
  ELECTIVIRE = { "attacker", "physical" }, -- Atk 123, SpA 95, bulk 76, Spe 105
  MAGMORTAR = { "attacker", "special" }, -- Atk 95, SpA 125, bulk 79, Spe 93
  TOGEKISS = { "attacker", "special" }, -- Atk 50, SpA 120, bulk 98, Spe 80
  YANMEGA = { "attacker", "special" }, -- Atk 76, SpA 116, bulk 76, Spe 95
  LEAFEON = { "attacker", "physical" }, -- Atk 110, SpA 60, bulk 87, Spe 95
  GLACEON = { "attacker", "special" }, -- Atk 60, SpA 130, bulk 80, Spe 95
  GLISCOR = { "attacker", "physical" }, -- Atk 95, SpA 45, bulk 92, Spe 95
  MAMOSWINE = { "attacker", "physical" }, -- Atk 130, SpA 70, bulk 83, Spe 80
  PORYGON_Z = { "setup", "special", "NASTY_PLOT" }, -- Atk 80, SpA 135, bulk 77, Spe 90
  SYLVEON = { "attacker", "special" }, -- Atk 65, SpA 110, bulk 97, Spe 60
  PERRSERKER = { "attacker", "physical" }, -- Atk 110, SpA 50, bulk 80, Spe 60
  CURSOLA = { "attacker", "special" }, -- Atk 95, SpA 145, bulk 80, Spe 30
  SIRFETCH_D = { "attacker", "physical" }, -- Atk 135, SpA 68, bulk 80, Spe 65
  MR__RIME = { "support", "special" }, -- Atk 85, SpA 110, bulk 85, Spe 70
  WYRDEER = { "setup", "mixed", "CALM_MIND" }, -- Atk 105, SpA 105, bulk 83, Spe 65
  KLEAVOR = { "attacker", "physical" }, -- Atk 135, SpA 45, bulk 78, Spe 85
  URSALUNA = { "attacker", "physical" }, -- Atk 140, SpA 45, bulk 105, Spe 50
  ["URSALUNA/URSALUNA_BLOODMOON_FORM"] = { "attacker", "special" }, -- Atk 70, SpA 135, bulk 99, Spe 52
  SNEASLER = { "attacker", "physical" }, -- Atk 130, SpA 40, bulk 73, Spe 120
  OVERQWIL = { "attacker", "physical" }, -- Atk 115, SpA 65, bulk 82, Spe 85
  DUDUNSPARCE = { "setup", "mixed", "DRAGON_DANCE" }, -- Atk 100, SpA 85, bulk 93, Spe 55
  -- Atk 100, SpA 85, bulk 93, Spe 55
  ["DUDUNSPARCE/DUDUNSPARCE_THREE_SEGMENT_FORM"] = { "setup", "mixed", "DRAGON_DANCE" },
  FARIGIRAF = { "setup", "special", "NASTY_PLOT" }, -- Atk 95, SpA 115, bulk 87, Spe 70
  CLODSIRE = { "defensive", "physical" }, -- Atk 85, SpA 45, bulk 100, Spe 20
  ANNIHILAPE = { "attacker", "physical" }, -- Atk 115, SpA 50, bulk 93, Spe 90
}
