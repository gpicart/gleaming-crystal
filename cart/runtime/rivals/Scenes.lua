-- The lines of Cap and Laser's two-person scenes (plan in
-- docs/dev/phase28-plan.md; Azalea and Saffron are phase 29's).  Not in Polished Crystal 3.2.3: Cap and
-- Laser are gpicart's characters.  gpicart's canon (2026-11-11): the
-- two have been rivals all their lives, both are from Lavender Town, both
-- beat Red in the end, and before the second fight at the summit the
-- second one asks, teasing, whether the player needs to heal first.  The
-- rest is the cart's writing on top of that, rewritten on 2026-11-18
-- (docs/dev/rival-dialogue-plan.md): Cap plans and outlasts, Laser
-- finishes fast; their first battle, at six, stopped when Laser's first
-- Pokemon fell ill, no battle of theirs has finished since, and they
-- finish it at the summit with the player watching.
--
-- The lines are lists; the scenes that Rivals.lua plays on a map (PR 2:
-- Ecruteak) also have a record in Scenes.places (below), the two-actor
-- kind beside the rivals' `battles`.  PR 3 adds the
-- invitation, the summit and Lavender.
--
-- Each scene is a list of { who, text } in the order said.  `who` is the
-- rival's key; at the summit a suffix says which moment the line is for
-- (`first`: the intro of whoever fights first; `win`: his line when he
-- loses there; `second`: the heal question before the second fight;
-- `yes`, `no`: his answer to the player's choice).  Text as in the
-- rivals' records: \n a new line, \f a new box, \v the text scrolls a
-- line; 18 glyphs a line at most, {PLAYER} counted as 7.
local Scenes = {}

-- Azalea, after Falkner's badge and before Whitney's: the
-- first time the player sees the two together, arguing over how to beat
-- the Bug Gym.
Scenes.azalea = {
  { "cap", "Three steps for\nthe Bug Gym. One:\vparalyze Scyther." },
  { "laser", "Or burn it. One\nstep." },
  { "cap", "And if it dodges?\nSee? You need\vstep two!" },
  { "laser", "It didn't dodge.\nI've got the\vbadge." },
  { "cap", "Oh! {PLAYER}!\fTell him! You\nthink first,\vright?" },
  { "laser", "The kid needs to\nhurry up.\fI'm off to Ilex\nForest. Don't\vfall behind." },
  { "cap", "The forest? Wait,\nI know a shortcut!\vSee ya, {PLAYER}!" },
}

-- Ecruteak's west gate, after Morty's badge and before Chuck's: the
-- player walks in on one of their battles, forty turns in, and it stops.
Scenes.ecruteak = {
  { "cap", "Hey! We weren't\ndone!" },
  { "laser", "It's been forty\nturns, Cap." },
  { "cap", "You always quit!\nRight when I've\vgot you!" },
  { "laser", "And somebody just\nwalked in. Like\valways." },
  { "cap", "Oh! {PLAYER}!\fYou saw it! I had\nhim, right?" },
  { "laser", "Leave the kid out\nof it.\fWe never finish\none. Not since\vwe were six.\fI'm off to\nOlivine. " ..
    "Don't\vfall behind." },
  { "cap", "Olivine? Then I'm\ngoing somewhere\velse! Not because\vof you!\fSee ya, {PLAYER}!" },
}

-- Saffron, once both last story battles are won and until the first of
-- them beats Red: both back in Kanto, on their way to Mt.
-- Silver.  The player beat each one with the other's way of battling.
Scenes.saffron = {
  { "laser", "Both beaten by the\nsame kid. Again." },
  { "cap", "The kid outlasted\nme! Me!" },
  { "laser", "And finished me\nin a hurry." },
  { "cap", "…Huh. Our own\nmoves. Used on\vus." },
  { "cap", "Oh! {PLAYER}!\fWe're both off to\nMt. Silver. To\vbeat Red!" },
  { "laser", "I'll be quick.\nWatch me." },
  { "cap", "I've studied him\nfor weeks! See\vya, {PLAYER}!" },
}

-- The scenes played on a map (Rivals.lua's `scenes` kind).  A record:
--   key, map           the scene's key (its lines are Scenes[key]) and map
--   actors             { who, at = {x, y}, facing, leave = {{x, y}...} }:
--                      each rival's cell and facing while he waits, and
--                      the cells he walks off to (the first one reachable)
--                      after his own last line, where he vanishes
--   triggers           the cells that start it when the player steps on one
--                      (talking to either actor starts it too)
--   when, lapse        Rivals.holds conditions, as a battle's
--   notice             the line at which they see the player: a "!" over
--                      that line's speaker, and both turn to the player
--   anywhere           true: the player's first step anywhere on the map
--                      starts it too (Rivals.sceneAnywhere)
--   music              true: their encounter song while it plays (phase
--                      29, gpicart); Lavender's quiet scene keeps the town's
-- Seen once (save.gleamingRivals.scenes[key]); gone once it lapses.
Scenes.places = {
  {
    -- Azalea, from Falkner's badge until Whitney's.  On the
    -- road west of the well's path, off every door and person; the
    -- trigger is the one cell (31,11) between Route 33's road and the
    -- town, which the player crosses on the way in.  Both go west, to
    -- Ilex Forest, Laser first.
    key = "azalea", map = "AZALEA_TOWN",
    actors = {
      { who = "cap", at = { 25, 9 }, facing = "right", leave = { { 14, 11 }, { 14, 10 } } },
      { who = "laser", at = { 26, 9 }, facing = "left", leave = { { 13, 10 }, { 13, 11 } } },
    },
    triggers = { { 31, 11 } },
    when = { event = 740 }, lapse = { event = 742 },
    notice = 5,
    music = true,
  },
  {
    -- Ecruteak's west gate, in the window of Laser's second battle
    -- (Morty's flag, before Chuck's; since 2026-11-18 he fights in
    -- Olivine's lighthouse, so the scene is talk only).  Inside the gatehouse (gpicart,
    -- 2026-11-18: in the town square it could be walked past, and in 3D
    -- the buildings hid it): the gate's corridor is rows 4 and 5, the
    -- only way between Ecruteak and Route 38, so the first step in from
    -- either door (columns 8 and 1) starts it, whichever way the player
    -- comes.  They wait on row 5; row 4 stays open.  Laser goes west, to
    -- Olivine; Cap back east.
    key = "ecruteak", map = "ROUTE_38_ECRUTEAK_GATE",
    actors = {
      { who = "cap", at = { 4, 5 }, facing = "right", leave = { { 9, 5 }, { 9, 4 } } },
      { who = "laser", at = { 5, 5 }, facing = "left", leave = { { 0, 4 }, { 0, 5 } } },
    },
    triggers = { { 8, 4 }, { 8, 5 }, { 1, 4 }, { 1, 5 } },
    when = { event = 743 }, lapse = { event = 745 },
    notice = 5,
    music = true,
  },
  {
    -- Lavender, after the summit, until seen: the two by
    -- the Soul House's street, where Laser's last battle was.  The same
    -- triggers as that battle; Laser goes to the Soul House, Cap east.
    key = "lavender", map = "LAVENDER_TOWN",
    actors = {
      { who = "laser", at = { 15, 16 }, facing = "right", leave = { { 13, 13 } } },
      { who = "cap", at = { 16, 16 }, facing = "left", leave = { { 19, 19 }, { 19, 20 } } },
    },
    triggers = { { 10, 13 }, { 11, 13 }, { 10, 14 }, { 10, 15 }, { 11, 15 } },
    when = { cart = "finaleWon" },
    notice = 1,
  },
  {
    -- Saffron, from the day both last story battles are won until the
    -- first of the two beats Red.  In the square south of
    -- Silph Co., off its door and the people; the triggers are the four
    -- gates' mouths and the station's door, every way into the city on
    -- foot or by train; and `anywhere`: the first step anywhere in the
    -- city starts it too (Fly, a building's door; gpicart, 2026-12-02).
    -- The square is off screen from all of them, so
    -- they walk in to the player first (Rivals.sceneWalkIn, gpicart's
    -- playtest 2026-12-02) and leave back the way they came.
    key = "saffron", map = "SAFFRON_CITY",
    actors = {
      { who = "cap", at = { 28, 24 }, facing = "right", leave = { { 2, 24 }, { 2, 23 } } },
      { who = "laser", at = { 29, 24 }, facing = "left", leave = { { 17, 32 }, { 16, 32 } } },
    },
    triggers = { { 16, 33 }, { 17, 33 }, { 38, 18 }, { 38, 19 }, { 1, 18 }, { 1, 19 },
      { 18, 3 }, { 19, 3 }, { 8, 5 }, { 9, 5 } },
    anywhere = true,
    when = { all = { { won = "cap" }, { won = "laser" } } }, lapse = { cart = "redClimbed" },
    notice = 5,
    music = true,
  },
}

-- The house, the day after the player beat Red (gpicart, 2026-12-04: one
-- visit, both together): they have beaten him too, each the other one's
-- way, and they want a witness who has beaten both, so nobody walks off.
Scenes.invitation = {
  { "cap", "{PLAYER}! Nice\nplace!" },
  { "laser", "Don't touch\nanything, Cap." },
  { "cap", "Guess what? We\nbeat Red! Both of\vus!" },
  { "laser", "The day after\nyou. I went first." },
  { "cap", "By an hour! My\nplan fell apart.\vI just attacked." },
  { "laser", "I couldn't rush\nhim. I had to\vwait. Fifty turns." },
  { "cap", "But we still\nhaven't finished\vours." },
  { "laser", "The one from\nLavender. When we\vwere six." },
  { "laser", "It needs someone\nwatching. So\vnobody walks off." },
  { "cap", "Someone who's\nbeaten us both!" },
  { "laser", "The Champion." },
  { "cap", "Come to the top of\nMt. Silver.\fFirst you fight\nus. One, then the\vother!" },
  { "laser", "Then you watch.\nDon't be late." },
}

-- Mt. Silver's summit: the two fights in a row, then the closing scene,
-- where they set out to finish their battle at last.
Scenes.summit = {
  { "cap:first", "Right on time,\n{PLAYER}!\fMe first, then\nLaser. No breaks!\fLet's go!" },
  { "laser:first", "Took you long\nenough.\fMe first. Cap's\nnext. Try to keep\vup." },
  { "cap:win", "Ugh! Even up here!" },
  { "laser:win", "Tch. Again." },
  { "cap:second", "My turn! Wait…\fWhat, can't you?\nNeed to heal\vfirst?" },
  { "cap:yes", "Ha! Go on, then.\nI'll wait." },
  { "cap:no", "No? Whoa. Okay,\nthat's cool. Bring\vit!" },
  { "laser:second", "My turn.\fWhat, can't you?\nNeed to heal\vfirst?" },
  { "laser:yes", "Figures. Go on.\nI'm not going\vanywhere." },
  { "laser:no", "No? Huh.\fFine. I respect\nthat. A little." },
  { "cap", "So… we both lost." },
  { "laser", "Same day. Same\nChampion." },
  { "cap", "Then it's our\nturn. Ready?" },
  { "laser", "Take your forty\nturns. I'll wait." },
  { "cap", "Ha! No stalling\ntoday. Promise!" },
  { "laser", "Heh. Stay and\nwatch, {PLAYER}.\fThis one we\nfinish." },
  { "cap", "Thanks, {PLAYER}.\nReally." },
  { "laser", "Come by Lavender\nsome time. We'll\vtell you who won." },
}

-- Lavender Town by the tower, once, after the summit: the first battle
-- of their childhood, told plainly for the only time.
Scenes.lavender = {
  { "laser", "You came.\fSee that tower?\nThat's where it\vstarted." },
  { "cap", "Our first battle.\nWe were six." },
  { "laser", "My first Pokémon\nfell ill halfway\vthrough." },
  { "cap", "We stopped. A\nweek later I left\vfor Johto." },
  { "laser", "And never said a\nword about it." },
  { "cap", "Neither did you." },
  { "laser", "…No." },
  { "cap", "That's why I kept\nturning up, you\vknow. Wherever you\vwent." },
  { "laser", "I know. That's\nwhy I let you." },
  { "laser", "It's not alone up\nthere. It has the\vghosts. And us." },
  { "cap", "You want to know\nwho won up\vthere?\fMe!" },
  { "laser", "Me.\fWe start again\ntomorrow.\fDon't fall\nbehind, {PLAYER}." },
}

return Scenes
