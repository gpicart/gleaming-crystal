-- The bosses' icons (boss-sets plan, decision 4): the species a boss is
-- known for, which no written team of ours drops.  For gpicart's review in
-- PR 1, for every boss class of the game, before any wave changes a
-- species.
--
-- class id -> list.  An entry is a species ("MILTANK": that species, as
-- many as the ROM's team has) or a line ("~CLEFAIRY": any Pokemon of
-- Clefairy's line, one at least).  "*" locks the whole team: every species
-- the ROM's team has stays.  An icon binds only the teams whose ROM rows
-- have it (Morty's Gengar line binds both of his teams; Lance's Dragonite
-- binds his first team twice, his rematch once).
-- tests/polished_cart_boss_sets_test.lua checks every written team.
return {
  -- Polished's four player characters: their starters.
  CARRIE = { "MEGANIUM", "TYPHLOSION", "FERALIGATR" },
  CAL = { "MEGANIUM", "TYPHLOSION", "FERALIGATR" },
  JACKY = { "MEGANIUM", "TYPHLOSION", "FERALIGATR" },
  EUNA = { "MEGANIUM", "TYPHLOSION", "FERALIGATR" },

  -- The Johto leaders.
  FALKNER = { "~PIDGEY" },
  BUGSY = { "SCYTHER" },
  WHITNEY = { "MILTANK", "~CLEFAIRY" },
  MORTY = { "~GASTLY" },
  CHUCK = { "POLIWRATH", "~PRIMEAPE" },
  JASMINE = { "STEELIX", "~MAGNEMITE" },
  PRYCE = { "~SWINUB", "~SEEL" },
  CLAIR = { "KINGDRA", "~DRATINI" },

  -- The Elite Four and Lance.
  WILL = { "XATU", "JYNX", "EXEGGUTOR", "SLOWBRO" },
  KOGA = { "CROBAT", "MUK", "WEEZING", "VENOMOTH" },
  BRUNO = { "MACHAMP", "HITMONTOP", "HITMONLEE", "HITMONCHAN", "~ONIX" },
  KAREN = { "HOUNDOOM", "UMBREON", "~GASTLY", "~MURKROW" },
  CHAMPION = { "DRAGONITE", "GYARADOS", "CHARIZARD", "AERODACTYL" },

  -- The Kanto leaders.
  BROCK = { "~ONIX", "~GEODUDE", "~OMANYTE", "~KABUTO" },
  MISTY = { "STARMIE", "~PSYDUCK", "LAPRAS" },
  LT_SURGE = { "RAICHU", "~VOLTORB", "~ELECTABUZZ", "~MAGNEMITE" },
  ERIKA = { "BELLOSSOM", "VICTREEBEL", "~TANGELA" },
  JANINE = { "VENOMOTH", "ARIADOS", "WEEZING", "CROBAT" },
  SABRINA = { "ALAKAZAM", "ESPEON", "MR__MIME" },
  BLAINE = { "RAPIDASH", "~MAGMAR", "MAGCARGO" },

  -- Blue, Red and Leaf: all six (gpicart: "Red's Pokemon cannot change").
  BLUE = { "*" },
  RED = { "*" },
  LEAF = { "*" },

  -- Silver: his whole team is his story.
  RIVAL1 = { "~CHIKORITA", "~CYNDAQUIL", "~TOTODILE", "~SNEASEL", "~GASTLY", "~ZUBAT", "~MAGNEMITE",
    "ALAKAZAM" },
  RIVAL2 = { "~CHIKORITA", "~CYNDAQUIL", "~TOTODILE", "~SNEASEL", "~GASTLY", "~ZUBAT", "~MAGNEMITE",
    "ALAKAZAM" },
  -- Lyra: her starter and Marill's line.
  LYRA1 = { "~CHIKORITA", "~CYNDAQUIL", "~TOTODILE", "~MARILL" },
  LYRA2 = { "~CHIKORITA", "~CYNDAQUIL", "~TOTODILE", "~MARILL" },

  -- The Kimono Girls: each one's Eeveelution is who she is.
  KIMONO_GIRL = { "*" },

  -- Team Rocket: #651's species stay, moves and items only.
  PROTON = { "*" },
  PETREL = { "*" },
  ARCHER = { "*" },
  ARIANA = { "*" },
  GIOVANNI = { "*" },

  -- The professors and Polished's named characters: the ace and the best
  -- known (a team from the character's own game: those of it that are here).
  PROF_OAK = { "VENUSAUR", "CHARIZARD", "BLASTOISE" },
  PROF_ELM = { "~CHIKORITA", "~CYNDAQUIL", "~TOTODILE" },
  PROF_IVY = { "GYARADOS" },
  MYSTICALMAN = { "~DROWZEE", "~GASTLY", "~VOLTORB" },
  KARATE_KING = { "*" },
  JESSIE_JAMES = { "*" },
  LORELEI = { "LAPRAS", "DEWGONG", "CLOYSTER", "JYNX", "SLOWBRO" },
  AGATHA = { "GENGAR", "ARBOK", "~ZUBAT" },
  STEVEN = { "STEELIX", "SKARMORY" },
  CYNTHIA = { "TOGEKISS", "GLISCOR" },
  CHERYL = { "~CHANSEY" },
  RILEY = { "MAMOSWINE" },
  BUCK = { "STEELIX" },
  MARLEY = { "ARCANINE" },
  MIRA = { "ALAKAZAM" },
  ANABEL = { "SNORLAX", "ALAKAZAM" },
  DARACH = { "HOUNDOOM" },
  CAITLIN = { "ESPEON", "ALAKAZAM" },
  CANDELA = { "MOLTRES" },
  BLANCHE = { "ARTICUNO" },
  SPARK_T = { "ZAPDOS", "JOLTEON" },
  FLANNERY = { "MAGCARGO" },
  MAYLENE = { "MACHAMP" },
  MARLON = { "STARMIE" },
  VALERIE = { "MR__MIME", "SYLVEON" },
  KUKUI = { "NINETALES", "MAGNEZONE", "SNORLAX" },
  PIERS = { "RATICATE" },
  LARRY = { "DUDUNSPARCE", "~TEDDIURSA" },
  VICTOR = { "*" },
  BILL_T = { "*" },
  YELLOW = { "*" },
  WALKER = { "~PIDGEY" },
  IMAKUNI = { "*" },
  LAWRENCE = { "ARTICUNO", "ZAPDOS" },
  REI = { "NINETALES" },
}
