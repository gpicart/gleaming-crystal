-- The Trial Isle annex's lines: the Battle Hall's and the Battle
-- Arcade's desks, the nurse, the records sign and the shut door.  The cart's
-- own writing, at most 18 glyphs a line.  {N}, {BP}, {MON}, {TYPE} and the
-- records' numbers are filled in when shown.
return {
  -- The island.
  sign = "BATTLE ANNEX\fBattle Hall and\nBattle Arcade.",
  shut = "The annex is\nclosed.",
  -- The lobby.
  nurse = "Shall I heal your\nPokémon?",
  nurseDone = "Your Pokémon are\nfully healed!",
  nurseNo = "Take care!",
  hallHello = "Welcome to the\nBattle Hall!",
  arcadeHello = "Welcome to the\nBattle Arcade!",
  -- The Battle Hall.
  hallRules = "Enter one Pokémon.\nBefore each of ten\vbattles, pick a\ntype to face.\fEach win raises\nthat type's rank,\vand the foes get\ntougher.",
  hallAsk = "Would you like to\ntry the challenge?",
  hallChoose = "Choose 1 <PK><MN>",
  hallReset = "The ranks belong\nto another <PK><MN>.\v{MON} would\nstart them over.\fIs that OK?",
  hallGone = "The <PK><MN> you\nentered isn't in\vyour party.\fYour challenge\nis over.",
  hallNext = "Battle {N} of 10:\n{TYPE}, Lv.{LV}!",
  hallRankUp = "{TYPE} is now\nrank {N}! +{BP} BP",
  hallSaved = "Your challenge is\nsaved. See you!",
  hallLost = "Your <PK><MN> can't\nbattle any more...",
  hallWon = "You won all ten\nbattles!",
  hallBp = "You earned {BP} BP.",
  got = "{PLAYER} received\n{ITEM}!",
  full = "Your Bag is full.\nCome back for it!",
  prizeWait = "Your prize is\nwaiting for you!",
  records = "BATTLE ANNEX\fHALL\nStreak: {HCUR}\vRecord: {HTOP}\fThe ranks belong\nto {HMON}.\fA foe's set never\nrepeats within\vthree battles.\fHall Matron:\n{HBRAIN}.\fARCADE\nStreak: {ACUR}\vRecord: {ATOP}\fArcade Star:\n{ABRAIN}.",
  -- The records' brain marks.
  brainNone = "not yet beaten",
  brainSilver = "silver beaten",
  brainGold = "silver and gold",
  -- Argenta, the Hall Matron (PR 3): her greeting (again when the medal's
  -- flag is set), her line when she wins and when she loses.
  hallBrain = "Battle {N} of 10:\nthe Hall Matron!",
  brainBeat = "{PLAYER} beat the\nHall Matron!",
  argenta = {
    silver = {
      greeting = "I am Argenta, the\nHall Matron.\fFifty wins with\none Pokémon...\vShow me that bond!",
      again = "Fifty wins once\nmore! Shall we?",
      won = "That bond needs\nmore time, dear.",
      lost = "Such a bond! The\nsilver is yours.",
    },
    gold = {
      greeting = "One hundred and\nseventy wins...\fI'll hold nothing\nback this time!",
      again = "Back for the gold\nagain? Very well!",
      won = "Not quite there,\ndear. Try again!",
      lost = "Splendid! The gold\nis yours, dear.",
    },
  },
  -- The Battle Arcade (PR 4).
  arcadeRules = "Enter three\nPokémon for seven\vbattles.\fBefore each one,\na roulette picks\van effect for\nthat battle.",
  arcadeAsk = "Would you like to\ntry the challenge?",
  arcadeGone = "A <PK><MN> you\nentered isn't in\vyour party.\fYour challenge\nis over.",
  arcadeNext = "Battle {N} of 7!",
  arcadeStop = "The roulette stops\non {LABEL}!",
  arcadeSaved = "Your challenge is\nsaved. See you!",
  arcadeLost = "Your <PK><MN> can't\nbattle any more...",
  arcadeWon = "You won all seven\nbattles!",
  arcadeBp = "You earned {BP} BP.",
  arcadeWin = "+{BP} BP!",
  -- What a panel does: "{WHO}:" over the effect, or the field's line.
  who = { player = "Your Pokémon:", foe = "The foe's Pokémon:", both = "All Pokémon:" },
  lead = { player = "Your lead:", foe = "The foe's lead:" },
  effect = {
    HP_DOWN = "half HP!",
    POISON = "poisoned!",
    BURN = "burned!",
    PARALYZE = "paralyzed!",
    SLEEP = "asleep!",
    BERRY = "Sitrus Berries!",
    LEVEL_UP = "Lv.55!",
    LEVEL_DOWN = "Lv.45!",
    ATK_UP = "Attack +1!",
    DEF_UP = "Defense +1!",
    SPEED_UP = "Speed +1!",
    SUN = "The sun shines\nfor five turns!",
    RAIN = "Rain falls for\nfive turns!",
    SAND = "A sandstorm blows\nfor five turns!",
    HAIL = "Hail falls for\nfive turns!",
    BP_UP = "Your points so far\ngo up by 3!",
    BP_DOWN = "Your points so far\ngo down by 3!",
    SWAP = "You battle with\nthe foe's team!",
    NOTHING = "Nothing happens!",
  },
  -- The roulette's board (PR 5): whom a panel hits.
  whom = { player = "YOU", foe = "FOE", both = "ALL" },
  boardStop = "A: stop!",
  boardBattle = "Battle {N} of 7",
  -- Dahlia, the Arcade Star (PR 5), as Argenta's.
  arcadeBrain = "Battle 7 of 7:\nthe Arcade Star!",
  arcadeBeat = "{PLAYER} beat the\nArcade Star!",
  dahlia = {
    silver = {
      greeting = "I'm Dahlia, the\nArcade Star!\fLuck is a skill,\nyou know. Let's\vsee yours!",
      again = "Back for another\nspin? Let's go!",
      won = "Luck wasn't with\nyou this time!",
      lost = "What a spin! The\nsilver is yours!",
    },
    gold = {
      greeting = "Again you made it\nto me! This time,\vI'm all in!",
      again = "The gold again?\nSpin it, then!",
      won = "The wheel picked\nme today!",
      lost = "Amazing! The gold\nis yours!",
    },
  },
}
