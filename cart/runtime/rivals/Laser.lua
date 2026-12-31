-- Laser, the second of gpicart's extra rivals.  Not in
-- Polished Crystal 3.2.3: gpicart's addition, designed for his port
-- (his earlier port's rival-laser plan: the character, the
-- team, the cells, the walk-up and the Walker's picture in purple;
-- docs/dev/phase15-plan.md).
--
-- The record's shape is the one Rivals.lua reads; see the header there.
-- Events are Polished's numbers: 743 EVENT_BEAT_MORTY, 745 _CHUCK, 73
-- EVENT_BEAT_ELITE_FOUR; "RISING" is the badge on the trainer card (Clair
-- gives it after the Dragon's Den, not when she is beaten).
local Laser = {}

Laser.key = "laser"
Laser.class = "LASER"
-- After Cap's $E8.
Laser.index = 0xE9
Laser.className = "Rival"
-- Without the accent: Polished's charmap has "á" at $CA, but the engine's
-- text boxes, on the map and in battle, draw it as a blank ("L ser", seen
-- in both), so the plan's fallback stands.
Laser.trainerName = "Laser"
-- The Walker's picture, class $90.
Laser.pic = "WALKER"
-- The battle palette: the Walker's skin (RGB555 28,17,14) kept, his navy
-- jacket (2,9,23) in purple, RGB555 16,6,22.
Laser.palette = { { 230, 140, 115 }, { 132, 49, 181 } }
-- RIVAL1's AI layers, item use, DVs, EVs and money.
Laser.base = "RIVAL1"
Laser.sprite = "SPRITE_WALKER"
Laser.spritePalette = "PAL_OW_PURPLE"
-- His own songs (audio/LaserSongs.lua; gpicart, 2026-12-31, in place of
-- Zinnia's two and Sinnoh's champion theme).  The encounter plays again
-- when he leaves (gpicart, 2026-11-02).  The full team's version is his
-- song from the Blackthorn battle, the last before the League, on:
-- Lavender, the house and Mt. Silver's summit (gpicart, 2026-11-25 the
-- summit; 2026-11-30 from the League's door).
Laser.music = {
  encounter = "Music_GleamingLaserEncounter",
  departure = "Music_GleamingLaserEncounter",
  battle = "Music_GleamingLaserBattle",
  summit = "Music_GleamingLaserChampion",
  summitFrom = 4,
}
-- He waits three or more steps away, mostly off screen, and walks up with
-- his music already playing.
Laser.walkUp = true

local function mon(level, species, moves, item, extra)
  local row = { level = level, species = species, moves = moves, item = item }
  for k, v in pairs(extra or {}) do row[k] = v end
  return row
end

-- The cells are gpicart's (rival-laser-plan.md, "he walks up and
-- shows off"; the lighthouse and the Cliff Cave since 2026-11-18),
-- checked against Polished's collision: Route 33's sign
-- (11, 11) is no trigger.  Blackthorn's trigger
-- cells are the pond's shores where a player surfing back from the
-- Dragon's Den lands: the west pond's south edge (row 14), its east edge
-- (16, 12-13) and the east arm's south edge (row 12).
Laser.battles = {
  {
    map = "ROUTE_33", at = { 13, 15 }, facing = "up",
    triggers = { { 10, 10 }, { 11, 10 }, { 12, 10 }, { 13, 10 },
      { 10, 11 }, { 12, 11 }, { 13, 11 }, { 13, 12 } },
    leave = { 0, 15 },
    when = { always = true }, lapse = { event = 743 }, canLose = true,
    items = { "POTION" }, evs = 40,
    party = {
      mon(11, "CHARMANDER", { "SCRATCH", "GROWL", "EMBER", "SMOKESCREEN" }),
      mon(13, "GASTLY", { "LICK", "HYPNOSIS", "DISABLE", "MEAN_LOOK" }, "ORAN_BERRY"),
    },
  },
  {
    -- Inside Olivine's lighthouse, by its door (gpicart, 2026-11-18: one
    -- step out of the Ecruteak gate, right after Morty, was cruel; here
    -- Olivine's Pokemon Center is on the way).  The door's corridor,
    -- (10-11,16), is the only way from the door to either stair; he
    -- waits by the east stairs and goes up them, where Cap is.
    map = "OLIVINE_LIGHTHOUSE_1F", at = { 13, 13 }, facing = "down",
    triggers = { { 10, 16 }, { 11, 16 } },
    leave = { 16, 13 },
    when = { event = 743 }, lapse = { event = 745 },
    items = { "SUPER_POTION" },
    -- Six from Ecruteak on (gpicart, 2026-11-18): the Croconaw and the
    -- Dratini of his later teams.
    party = {
      mon(24, "UMBREON", { "FEINT_ATTACK", "CONFUSE_RAY", "QUICK_ATTACK", "TOXIC" }),
      mon(23, "DRATINI", { "DRAGON_RAGE", "AQUA_JET", "THUNDER_WAVE", "HEADBUTT" }),
      mon(23, "LARVITAR", { "ROCK_SLIDE", "BITE", "SCARY_FACE", "BULLDOZE" }),
      mon(24, "CROCONAW", { "BITE", "WATER_PULSE", "METAL_CLAW", "SCARY_FACE" }),
      mon(25, "CHARMELEON", { "EMBER", "METAL_CLAW", "DRAGON_RAGE", "SMOKESCREEN" }),
      mon(28, "HAUNTER", { "NIGHT_SHADE", "CONFUSE_RAY", "SUCKER_PUNCH", "HYPNOSIS" }, "ORAN_BERRY"),
    },
  },
  {
    -- The Cliff Cave, in the room the west ladder climbs to, on the way to
    -- the Yellow Forest and HM Fly (gpicart, 2026-11-18: at Cianwood's
    -- Gym door, right after Chuck, was cruel).  Column 5, rows 4 and 5, is
    -- the only way from the ladder (3,3) to the north mouth (7,9); it is
    -- out of the Rocket's sight at (9,5), who looks left three cells.
    map = "CLIFF_CAVE", at = { 8, 8 }, facing = "up",
    triggers = { { 5, 4 }, { 5, 5 } }, leave = { 7, 9 },
    when = { event = 745 }, lapse = { badge = "RISING" },
    items = { "SUPER_POTION" },
    party = {
      mon(32, "UMBREON", { "FEINT_ATTACK", "CONFUSE_RAY", "TOXIC", "PROTECT" }),
      mon(31, "CROCONAW", { "BITE", "WATER_PULSE", "METAL_CLAW", "AGILITY" }),
      mon(31, "PUPITAR", { "ROCK_SLIDE", "BITE", "EARTHQUAKE", "THRASH" }),
      mon(32, "DRAGONAIR", { "DRAGONBREATH", "AQUA_TAIL", "AGILITY", "THUNDER_WAVE" }, "DRAGON_FANG"),
      mon(33, "CHARMELEON", { "FLAME_CHARGE", "METAL_CLAW", "DRAGON_RAGE", "SCARY_FACE" }),
      mon(35, "HAUNTER", { "SHADOW_BALL", "SUCKER_PUNCH", "CONFUSE_RAY", "HYPNOSIS" }, "SITRUS_BERRY"),
    },
  },
  {
    map = "BLACKTHORN_CITY", at = { 17, 15 }, facing = "up",
    -- (20, 0): the step north of the Den's door, the way round the pond on
    -- foot (the top row, then column 27; the chokepoint test, 2026-11-17).
    -- He cannot walk there from the shore, so he comes in from a cell near
    -- the player (Rivals.dropCell).
    triggers = { { 12, 14 }, { 13, 14 }, { 14, 14 }, { 15, 14 }, { 16, 12 }, { 16, 13 },
      { 22, 12 }, { 23, 12 }, { 24, 12 }, { 25, 12 }, { 20, 0 } },
    leave = { 13, 17 },
    when = { badge = "RISING" }, lapse = { event = 73 },
    -- A player who flies off with the badge meets him on Route 26 instead,
    -- past the heal house, so the party can rest first (gpicart,
    -- 2026-11-30).  Up the narrow path north of it, he walks down to
    -- the player; the path is the one way on to the League's gate.
    also = {
      map = "ROUTE_26", at = { 9, 46 }, facing = "down",
      triggers = { { 8, 51 }, { 9, 51 } }, leave = { 7, 41 },
    },
    items = { "HYPER_POTION" },
    party = {
      mon(45, "UMBREON", { "DARK_PULSE", "TOXIC", "HEALINGLIGHT", "PROTECT" }, "LEFTOVERS"),
      mon(46, "TYRANITAR", { "CRUNCH", "ROCK_SLIDE", "EARTHQUAKE", "DRAGON_DANCE" }, "HARD_STONE"),
      mon(46, "DRAGONITE", { "DRAGON_CLAW", "AQUA_TAIL", "FIRE_PUNCH", "EXTREMESPEED" }, "DRAGON_FANG"),
      mon(46, "FERALIGATR", { "WATERFALL", "CRUNCH", "ICE_PUNCH", "DRAGON_DANCE" }, "MYSTIC_WATER"),
      mon(47, "CHARIZARD", { "FLAMETHROWER", "AIR_SLASH", "DRAGON_PULSE", "ROOST" }, "CHARCOAL"),
      mon(49, "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "HYPNOSIS" }, "SPELL_TAG"),
    },
  },
  {
    map = "LAVENDER_TOWN", at = { 16, 16 }, facing = "left",
    -- The street west of the Soul House, but not (11, 14): the one way to
    -- its door, where he would have nowhere to stand.
    triggers = { { 10, 13 }, { 11, 13 }, { 10, 14 }, { 10, 15 }, { 11, 15 } },
    leave = { 13, 13 },
    when = { event = 73 },
    items = { "FULL_RESTORE" },
    party = {
      mon(56, "UMBREON", { "DARK_PULSE", "TOXIC", "HEALINGLIGHT", "PROTECT" }, "LEFTOVERS",
        { nature = "CALM", evs = { hp = 252, sdf = 252, def = 4 } }),
      mon(56, "FERALIGATR", { "WATERFALL", "CRUNCH", "ICE_PUNCH", "DRAGON_DANCE" }, "MYSTIC_WATER",
        { nature = "ADAMANT", evs = { atk = 252, spe = 252, hp = 4 } }),
      mon(57, "TYRANITAR", { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "DRAGON_DANCE" }, "HARD_STONE",
        { nature = "ADAMANT", evs = { hp = 252, atk = 252, sdf = 4 } }),
      mon(57, "DRAGONITE", { "OUTRAGE", "EXTREMESPEED", "FIRE_PUNCH", "DRAGON_DANCE" }, "SITRUS_BERRY",
        { nature = "ADAMANT", evs = { atk = 252, spe = 252, hp = 4 } }),
      mon(57, "CHARIZARD", { "FLAMETHROWER", "AIR_SLASH", "FOCUS_BLAST", "ROOST" }, "CHARCOAL",
        { nature = "TIMID", evs = { sat = 252, spe = 252, hp = 4 } }),
      mon(60, "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "FOCUS_BLAST", "HYPNOSIS" }, "LIFE_ORB",
        { nature = "TIMID", evs = { sat = 252, spe = 252, hp = 4 } }),
    },
  },
}

-- The lines: dry, few words, no patience; he wants every battle over
-- fast, and says goodbye with "Don't fall behind." (rival-dialogue-plan.md,
-- 2026-11-18, replacing rival-laser-plan.md's).  \n a new line, \f a new box,
-- \v the text scrolls a line; 18 glyphs a line at most.
Laser.lines = {
  {
    before = "You. Out of the\ncave at last.\fName's Laser.\nFrom Lavender\vTown, in Kanto.\fI don't do " ..
      "long\nbattles. Three\vturns. Done.\fMet a loud guy\ncalled Cap yet?\fMy rival. He\nslows you down\vand " ..
      "waits.\fWe started a\nbattle when we\vwere six.\fIt never ended.\nLong story.\fYou'll be a\nshort one. " ..
      "Let's\vgo.",
    win = "What? That fast?",
    loss = "Quick. Told you.",
    after = "Fine. You're\nquick. Good.\fDid Cap fight you\nyet? Let me guess.\fIt took all day.\fDon't fall\nbehind.",
    afterLoss = "Too easy.\fCome back when\nyou can keep up.\fDon't fall\nbehind.",
  },
  {
    before = "{PLAYER}. You saw\nthat, at the gate.\fEvery battle we\nstart gets cut\vshort. Always.\fHe stalls. I " ..
      "get\nbored. Somebody\vwalks in.\fMorty? Gone\nbefore he blinked.\fYou won't last\nlonger. Begin.",
    win = "…That took too\nlong.",
    after = "You don't fight\nlike him. Or like\vme.\fInteresting.\fDon't fall\nbehind.",
  },
  {
    before = "Took the long way,\nhuh?\fI saw Cap on the\nway. He asked how\vyou fight.\fI said: like him,\nbut you " ..
      "finish.\fHe laughed. He\nalways laughs.\fI don't have all\nday. You're\vnext.",
    win = "Tch. Too slow.\nMe, I mean.",
    after = "You waited for\nyour moment. I\vnever do.\fCap does that.\nAnnoying.\fDon't fall\nbehind.",
  },
  {
    before = "Back from the Den,\n{PLAYER}?\fI got that badge\nages ago. Well,\vyesterday.\fLyra tried to\nstop me " ..
      "on the\vway. Didn't take\vlong.\fMy team's fully\ngrown. Nothing\vslows it down.\fCap would call\nthat a " ..
      "dare.\vTake it.",
    win = "You slowed it\ndown. How?",
    after = "…You set that up\nturns ago. I\vdidn't see it.\fCap's kind of\nmove. Hm.\fSee you at the\nLeague. " ..
      "Don't\vfall behind.",
  },
  {
    before = "Oh. It's you.\fThis is my town.\nMy first Pokémon\vrests in that\vtower.\fThat's why I\ntrain ghosts. " ..
      "So\vit's never alone.\fIt fell ill in\nthe middle of a\vbattle. With Cap.\fWe stopped. We\nnever picked " ..
      "it\vback up.\fEnough. Take all\nthe turns you\vwant.\fShow me a\nChampion!",
    win = "Heh… Worth every\nturn.",
    after = "You earned it,\n{PLAYER}.\fI'll be up there\nfor a while.\fCap's back in\nKanto. I'll have\vto face " ..
      "him.\fDon't fall\nbehind.",
  },
}

-- His opening when he catches up with a battle the player walked past
-- (rival-phone-plan.md, approved by gpicart 2026-11-17).
Laser.late = "You. Slowpoke.\fI waited for you.\nI hate waiting.\fNobody skips me.\nBattle. Now."

return Laser
