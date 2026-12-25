-- The Orange Islands' three treasures and Melody's song
-- (docs/dev/orange-treasures-plan.md, PR 1): the data.  The code is
-- OrangeTreasures.lua.
--
-- Each roof has a guardian beside its shrine, one cell off the ring around
-- it: a gym trainer stands on the ring's other side (4,4), and the two
-- together shut the way to the leader behind the shrine.  Until that island's bird has
-- been caught or defeated, the guardian says where it is; after, he gives
-- the island's treasure (a key item of Items.EXTRA), once.  The shrine
-- itself reads as a sign, shut until the treasure is in the bag.  Melody, in
-- the Shamouti Shrine Ruins, plays the song with the three: Lugia at level
-- 75 when it is not caught, else her Shell Bell and a Master Ball.
local T = {}

-- The birds' "fought" flags are Polished's object flags of the three
-- legendaries (constants/event_flags.asm, counted from 0): the bird's
-- object on Cinnabar Volcano B2F, Seafoam Islands B4F and Route 10 North,
-- set when the battle ends whatever its outcome.  The caught flags are the
-- ENGINE_PLAYER_CAUGHT_* engine flags.
T.roofs = {
  {
    key = "fire", map = "FIRE_ISLAND_ROOF", item = "FIRE_RELIC", bird = "MOLTRES", fought = 2049,
    guardian = { 8, 3 },
    -- the shrine's two front cells: the player reads it from the row under them
    shrine = { { 5, 3 }, { 6, 3 } },
    lines = {
      where = "I guard the\nshrine of fire.\fIts guardian,\nMoltres, nests in\vCinnabar Volcano.\fMeet it there,\nthen come back to\vme.",
      open = "So you have met\nMoltres. The\vshrine opens for\vyou.\fTake what it has\nkept for you.",
      shut = "A small shrine to\nthe guardian of\vfire.\fIts doors are shut\ntight.",
    },
  },
  {
    key = "ice", map = "ICE_ISLAND_ROOF", item = "ICE_RELIC", bird = "ARTICUNO", fought = 2046,
    guardian = { 8, 3 },
    shrine = { { 5, 3 }, { 6, 3 } },
    lines = {
      where = "I guard the\nshrine of ice.\fIts guardian,\nArticuno, rests\vdeep in the\vSeafoam Islands.\fMeet it there,\nthen come back to\vme.",
      open = "So you have met\nArticuno. The\vshrine opens for\vyou.\fTake what it has\nkept for you.",
      shut = "A small shrine to\nthe guardian of\vice.\fIts doors are shut\ntight.",
    },
  },
  {
    key = "lightning", map = "LIGHTNING_ISLAND_ROOF", item = "VOLT_RELIC", bird = "ZAPDOS", fought = 2048,
    guardian = { 8, 3 },
    shrine = { { 5, 3 }, { 6, 3 } },
    lines = {
      where = "I guard the\nshrine of\vlightning.\fIts guardian,\nZapdos, waits on\vRoute 10 by the\vPower Plant.\fMeet it there,\nthen come back to\vme.",
      open = "So you have met\nZapdos. The\vshrine opens for\vyou.\fTake what it has\nkept for you.",
      shut = "A small shrine to\nthe guardian of\vlightning.\fIts doors are shut\ntight.",
    },
  },
}

T.guardianSprite = "SPRITE_SAGE"
-- The guardian's line once the treasure is given, the same on the three roofs.
T.melodyHint = "Take the three\ntreasures to\vMelody.\fShe waits in the\nShrine Ruins on\vShamouti Island."
-- The shrine once its treasure is in the bag.
T.shrineOpen = "The shrine's doors\nstand open.\fIts altar is\nempty now."

-- Melody, near the altar of the Shamouti Shrine Ruins, off the gramps'
-- (10,17), the lady's (14,13) and Lawrence's (8,11) cells.
T.melody = {
  map = "SHAMOUTI_SHRINE_RUINS", at = { 9, 10 }, facing = "down", sprite = "SPRITE_KIMONO_GIRL",
  name = "Melody",
  lugia = { species = "LUGIA", level = 75,
    -- Polished's EVENT_FOUGHT_LUGIA and the Whirl Islands chamber's Lugia
    -- object flag: set when Melody's Lugia is caught, so the chamber's is
    -- gone too (Beasts.ONE_OFFS lists the same two).
    events = { 672, 1813 } },
  gifts = { { item = "SHELL_BELL", quantity = 1 }, { item = "MASTER_BALL", quantity = 1 } },
  lines = {
    legend = "I'm Melody. I\nplay the song of\vthe festival.\fFire, ice and\nlightning. Three\vguardians keep\vthe sea calm.\fWhen they clash,\nthe beast of the\vsea rises to\vstill them.\fBring me the three\ntreasures of the\vshrines and I'll\vplay for you.",
    count = "You have {N} of\nthe three.",
    play = "The three\ntreasures! Then\vlisten…",
    rises = "The beast of the\nsea answers the\vsong!",
    spent = "My song is spent\nfor today. Come\vback tomorrow.",
    gift = "Lugia is with you\nalready?\fThen the song has\nno one to call.\fTake these. They\nwere my gift to\vthe festival.",
    after = "The guardians are\ncalm again.\fThank you,\n{PLAYER}.",
  },
}

return T
