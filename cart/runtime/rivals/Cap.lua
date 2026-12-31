-- Cap, the first of gpicart's extra rivals.  Not in Polished
-- Crystal 3.2.3: gpicart's addition, designed for his port as "Alex"
-- (gpicart's earlier port's plan for Cap: the cells, the triggers,
-- the six moments of the story) and remade as Cap on 2026-11-09 (the name,
-- the Tower Tycoon's picture with the coat in blue, the character and the
-- team; docs/dev/phase15-plan.md).
--
-- The record's shape is the one Rivals.lua reads; see the header there.
-- Events are Polished's numbers (read off the scripts that set them):
-- 740 EVENT_BEAT_FALKNER, 742 _WHITNEY, 743 _MORTY, 746 _PRYCE, 747
-- _CLAIR, 38 EVENT_JASMINE_RETURNED_TO_GYM, 73 EVENT_BEAT_ELITE_FOUR.
local Cap = {}

Cap.key = "cap"
Cap.class = "CAP"
-- From $E8 up, past Polished's 147 classes (Rivals.FIRST_INDEX).
Cap.index = 0xE8
Cap.className = "Rival"
Cap.trainerName = "Cap"
-- The Tower Tycoon's picture (Palmer's), class $73.
Cap.pic = "TOWERTYCOON"
-- The battle palette: Palmer's light tone (skin and white hair, RGB555
-- 27,20,15) kept, the dark tone (the coat) in blue, RGB555 8,14,28.
Cap.palette = { { 222, 165, 123 }, { 66, 115, 231 } }
-- RIVAL1's AI layers, item use, DVs, EVs and money.
Cap.base = "RIVAL1"
Cap.sprite = "SPRITE_PALMER"
Cap.spritePalette = "PAL_OW_BLUE"
-- His own songs (audio/CapSongs.lua; gpicart, 2026-12-31, in place of
-- Zinnia's encounter, the XY rival theme and Hoenn's champion theme): he
-- walks up to the player to his encounter song and leaves to it.  The full
-- team's version is his song from the Route 26 battle, the last before the
-- League, on: Vermilion, the house and Mt. Silver's summit (gpicart,
-- 2026-11-25 the summit; 2026-11-30 from the League's door).
Cap.music = {
  encounter = "Music_GleamingCapEncounter",
  departure = "Music_GleamingCapEncounter",
  battle = "Music_GleamingCapBattle",
  summit = "Music_GleamingCapChampion",
  summitFrom = 5,
}
-- He waits three or more steps away and walks up with the song playing,
-- as Laser does (gpicart, 08:09).
Cap.walkUp = true

local function mon(level, species, moves, item, extra)
  local row = { level = level, species = species, moves = moves, item = item }
  for k, v in pairs(extra or {}) do row[k] = v end
  return row
end

-- Vaporeon's second ability is Drizzle (Polished's non-Faithful build): it
-- brings the rain in, for Blastoise and Ampharos' Thunder (gpicart,
-- 2026-11-26: Blissey, Seismic Toss lost to the scaling bug, let a Swords
-- Dance reach +6; a tank that sets the rain, with Haze and Recover, takes
-- its place and the Lighthouse Chansey's).  The nature only carries the
-- slot (Rivals.classRecord reads both together).
local VAPOREON = { nature = "BOLD", abilitySlot = 2 }

-- The cells are gpicart's (his rival plan in his earlier port, "the six battles"), checked
-- against Polished's collision.  `at`: where Cap stands; `facing`: which
-- way; `triggers`: the cells that start the scene; `leave`: the cell he
-- walks off to before he vanishes.  `items`: the class's items for that
-- battle (the AI's Potions), as RIVAL1's grow with the story.
Cap.battles = {
  {
    map = "ROUTE_31_VIOLET_GATE", at = { 1, 3 }, facing = "right",
    triggers = { { 3, 4 }, { 4, 4 }, { 3, 5 }, { 4, 5 } }, leave = { 0, 4 },
    when = { always = true }, lapse = { event = 740 }, canLose = true,
    -- No potion and no raise (TrainerBag.EMPTY, Scaling.NO_RAISE).
    items = {}, evs = 40,
    party = {
      mon(7, "MAREEP", { "TACKLE", "GROWL", "THUNDER_WAVE" }),
      mon(8, "SQUIRTLE", { "TACKLE", "LEER", "WATER_GUN" }, "ORAN_BERRY"),
    },
  },
  {
    -- Up the path north of the trigger row, so he walks down to the player.
    map = "ROUTE_36", at = { 17, 5 }, facing = "down",
    triggers = { { 18, 9 }, { 19, 9 }, { 20, 9 } }, leave = { 16, 2 },
    when = { event = 742 }, lapse = { event = 743 },
    items = { "SUPER_POTION" },
    party = {
      mon(20, "KADABRA", { "CONFUSION", "DISABLE", "THUNDER_WAVE", "REFLECT" }),
      mon(21, "FLAAFFY", { "SPARK", "DAZZLINGLEAM", "THUNDER_WAVE", "HEAL_BELL" }),
      mon(23, "WARTORTLE", { "BITE", "WATER_PULSE", "RAPID_SPIN", "AQUA_JET" }, "ORAN_BERRY"),
    },
  },
  {
    -- On the east side, away from Amphy, so he walks round to the player.
    map = "OLIVINE_LIGHTHOUSE_6F", at = { 15, 11 }, facing = "left",
    -- The walk round Amphy and Jasmine: every cell next to them.
    triggers = { { 7, 7 }, { 8, 7 }, { 9, 7 }, { 10, 7 }, { 7, 8 }, { 10, 8 },
      { 8, 9 }, { 9, 9 }, { 10, 9 } },
    leave = { 9, 14 },
    when = { event = 742 }, lapse = { event = 38 },
    items = { "SUPER_POTION" },
    -- Six from Ecruteak on (gpicart, 2026-11-18): the Vaporeon of his rain
    -- team (Roar by TM: Haze comes at 33) and the Dratini his Dragonite
    -- comes from.
    party = {
      mon(30, "VAPOREON", { "WATER_PULSE", "AURORA_BEAM", "ROAR", "RECOVER" }, "MYSTIC_WATER", VAPOREON),
      mon(29, "SCYTHER", { "SLASH", "WING_ATTACK", "AGILITY", "U_TURN" }),
      mon(29, "DRATINI", { "THUNDER_WAVE", "AGILITY", "DRAGON_RAGE", "AQUA_JET" }),
      mon(30, "KADABRA", { "PSYBEAM", "NIGHT_SHADE", "THUNDER_WAVE", "REFLECT" }),
      -- Power Gem for Fire Punch: special, and at 80 inside the cap of a
      -- player who may still be before Morty (boss-sets plan, PR 2; it was
      -- Dragon Pulse, 85, since the physical-special plan's PR 1).
      -- ThunderPunch stays: below Thunderbolt the special Electric attack
      -- is ThunderShock, which deals less.  Wartortle's Aqua Tail (90) is
      -- Waterfall (80) for the same cap.
      mon(31, "AMPHAROS", { "THUNDERPUNCH", "POWER_GEM", "CONFUSE_RAY", "THUNDER_WAVE" }),
      mon(33, "WARTORTLE", { "WATERFALL", "BITE", "RAPID_SPIN", "PROTECT" }, "SITRUS_BERRY"),
    },
  },
  {
    -- He comes in from Route 44: out of sight at the road's east edge
    -- until a trigger, then he walks in along it, and leaves the same way
    -- (gpicart, 2026-11-26: standing at (19, 10), the rock's TOP_WALL rim
    -- above the Center, he looked as if he stood on the mountain in 3D).
    -- (18, 16) and (18, 17): the south field's way east to Route 44, past
    -- the Gym and the Center (the chokepoint test, 2026-11-17).
    map = "MAHOGANY_TOWN", at = { 19, 9 }, facing = "left", hidden = true,
    triggers = { { 16, 8 }, { 16, 9 }, { 18, 16 }, { 18, 17 } }, leave = { 19, 9 },
    when = { event = 746 }, lapse = { event = 747 },
    items = { "HYPER_POTION" },
    party = {
      mon(39, "VAPOREON", { "SCALD", "ICE_BEAM", "HAZE", "RECOVER" }, "LEFTOVERS", VAPOREON),
      mon(39, "DRAGONAIR", { "DRAGON_PULSE", "AQUA_TAIL", "THUNDER_WAVE", "AGILITY" }, "DRAGON_FANG"),
      mon(39, "SCIZOR", { "BULLET_PUNCH", "X_SCISSOR", "SWORDS_DANCE", "ROOST" }, "METAL_COAT"),
      mon(40, "ALAKAZAM", { "PSYCHIC_M", "SHADOW_BALL", "CALM_MIND", "RECOVER" }, "TWISTEDSPOON"),
      mon(40, "AMPHAROS", { "THUNDER", "DRAGON_PULSE", "POWER_GEM", "THUNDER_WAVE" }, "MAGNET"),
      mon(42, "BLASTOISE", { "AQUA_TAIL", "ICE_BEAM", "EARTHQUAKE", "RAPID_SPIN" }, "SITRUS_BERRY"),
    },
  },
  {
    map = "ROUTE_26", at = { 9, 7 }, facing = "down",
    triggers = { { 12, 10 }, { 13, 10 } }, leave = { 8, 6 },
    when = { event = 747 }, lapse = { event = 73 },
    items = { "HYPER_POTION" },
    party = {
      mon(46, "DRAGONAIR", { "DRAGON_PULSE", "AQUA_TAIL", "THUNDER_WAVE", "AGILITY" }, "DRAGON_FANG"),
      mon(46, "VAPOREON", { "SCALD", "ICE_BEAM", "HAZE", "RECOVER" }, "LEFTOVERS", VAPOREON),
      mon(47, "SCIZOR", { "BULLET_PUNCH", "X_SCISSOR", "SWORDS_DANCE", "ROOST" }, "METAL_COAT"),
      mon(47, "ALAKAZAM", { "PSYCHIC_M", "SHADOW_BALL", "FOCUS_BLAST", "CALM_MIND" }, "TWISTEDSPOON",
        { nature = "TIMID" }),
      mon(48, "AMPHAROS", { "THUNDER", "FOCUS_BLAST", "POWER_GEM", "THUNDER_WAVE" }, "MAGNET",
        { nature = "MODEST" }),
      mon(50, "BLASTOISE", { "SURF", "ICE_BEAM", "EARTHQUAKE", "RAPID_SPIN" }, "SITRUS_BERRY",
        { nature = "MODEST" }),
    },
  },
  {
    map = "VERMILION_CITY", at = { 21, 25 }, facing = "left",
    triggers = { { 18, 26 }, { 19, 26 } }, leave = { 26, 24 },
    when = { event = 73 },
    items = { "FULL_RESTORE" },
    party = {
      mon(61, "VAPOREON", { "SCALD", "ICE_BEAM", "HAZE", "RECOVER" }, "LEFTOVERS",
        { nature = "BOLD", abilitySlot = 2, evs = { hp = 252, def = 252, sdf = 4 } }),
      mon(62, "DRAGONITE", { "DRAGON_DANCE", "OUTRAGE", "EXTREMESPEED", "FIRE_PUNCH" }, "LUM_BERRY",
        { nature = "ADAMANT", evs = { atk = 252, spe = 252, hp = 4 } }),
      mon(62, "SCIZOR", { "BULLET_PUNCH", "X_SCISSOR", "SWORDS_DANCE", "ROOST" }, "LIFE_ORB",
        { nature = "ADAMANT", evs = { hp = 252, atk = 252, sdf = 4 } }),
      mon(63, "ALAKAZAM", { "PSYCHIC_M", "SHADOW_BALL", "FOCUS_BLAST", "CALM_MIND" }, "FOCUS_SASH",
        { nature = "TIMID", evs = { sat = 252, spe = 252, hp = 4 } }),
      mon(63, "AMPHAROS", { "THUNDER", "FOCUS_BLAST", "THUNDER_WAVE", "POWER_GEM" }, "SITRUS_BERRY",
        { nature = "MODEST", evs = { hp = 252, sat = 252, sdf = 4 } }),
      mon(66, "BLASTOISE", { "HYDRO_PUMP", "ICE_BEAM", "EARTHQUAKE", "RAPID_SPIN" }, "LIFE_ORB",
        { nature = "MODEST", evs = { hp = 252, sat = 252, spe = 4 } }),
    },
  },
}

-- The lines: energetic and defiant, a cool air (gpicart, 2026-11-09 06:53);
-- since 2026-11-18 a cheerful strategist who slows the foe down and
-- outlasts it (rival-dialogue-plan.md).
-- \n a new line, \f a new box, \v the text scrolls a line; 18 glyphs a
-- line at most.  `before` before the battle, `win` his line when he loses,
-- `loss` when the player loses (the can-lose battle only), `after` once
-- it is over, `afterLoss` instead when the player lost.
Cap.lines = {
  {
    before = "Hey! You there!\fYou're the new\ntrainer from New\vBark, right?\fI'm Cap. I never\nrush a battle.\fI " ..
      "slow you down,\nwear you out,\vthen I strike!\fMy rival Laser\njust hits things.\vNo patience.\fWe both grew " ..
      "up\nin Lavender Town.\fSome red-haired\nkid shoved past me\vback there.\fNo one shoves Cap.\nI'll warm up " ..
      "on\vyou instead!",
    win = "Whoa! My tactic\ndidn't work!",
    loss = "Ha! Worked like a\ncharm, rookie!",
    after = "You've got some\nfire. I like that.\fI'll figure you\nout by next time!\fIf you meet a guy\ncalled " ..
      "Laser…\fPurple jacket.\nAlways in a hurry.\fTell him Cap says\nhi! See ya!",
    afterLoss = "Told you! Brains\nbeat a rush!\fTrain up a bit\nmore, rookie.\fIf you meet a guy\ncalled Laser, " ..
      "tell\vhim Cap says hi!\fSee ya!",
  },
  {
    before = "Yo, {PLAYER}! Took\nyou long enough!\fThat red-haired\nguy says Pokémon\vare just tools.\fLaser says " ..
      "I'd\nwin more if I\vjust attacked.\fAttack first?\nWhere's the fun\vin that?\fWatch. First I\nslow you " ..
      "down.\vGo!",
    win = "Tch! You got\nlucky!",
    after = "I had you all\nfigured out! How\vdid you do that?\fBack to the\ndrawing board.\vSee ya!",
  },
  {
    before = "{PLAYER}! So you\ncame up here too.\fAmphy looks awful.\nGood thing mine's\vin top shape.\fI've been " ..
      "reading\nyour battles. I\vknow your tricks.\fLet's see if I\nread you right.\vBring it!",
    win = "No way… You're\nthe real deal.",
    after = "Fine. You win\nthis round.\fGo get Amphy's\nmedicine. I'll\vtrain while you\vrun errands!",
  },
  {
    before = "There you are!\fI've got the same\nbadges you do.\vStep for step!\fI tried Laser's\nway once. " ..
      "All\vout, no setup.\fLost in four\nturns. Never\vagain!\fMy team's all\nevolved now. No\vmore warm-ups!",
    win = "Seriously?!\nAgain?",
    after = "Okay. You're good.\nReally good.\fYou think AND you\nhit hard. That's\vcheating!\fI'll see you at\nthe " ..
      "League!",
  },
  {
    before = "Took your sweet\ntime, {PLAYER}!\fThat red-haired\nguy, Lyra, Laser…\vAll up ahead.\fLaser left me " ..
      "a\nnote. Three\vwords.\fIt says: just\nattack, Cap.\f…I might try\nit. Once. Don't\vtell him!\fYou and me. " ..
      "One\nmore time!",
    win = "Argh! So close!",
    after = "Go on. Win it all.\fIf you don't, I'll\nbe really mad!",
  },
  {
    before = "Hey, Champion\n{PLAYER}!\fHa! Has a nice\nring to it.\fFirst time back in\nKanto since I was\va " ..
      "kid.\fLavender's just\nup the road.\fLaser's already\nthere. He went\vhome first.\fWe left a battle\nthere. " ..
      "Half done.\vA long time ago.\fThis is my best\nteam ever. No\vholding back!",
    win = "That's it. You're\nthe best, Champ.",
    after = "Heh. I lost, but\nI'm not done.\fOne day I'll beat\nyou. Count on it!\fNow, Lavender.\nI've put it " ..
      "off\vlong enough.\fSee you around,\n{PLAYER}!",
  },
}

-- His opening when he catches up with a battle the player walked past
-- (rival-phone-plan.md, approved by gpicart 2026-11-17).
Cap.late = "There you are!\fYou walked right\npast me back\vthere!\fNobody skips Cap.\nWe do this now!"

return Cap
