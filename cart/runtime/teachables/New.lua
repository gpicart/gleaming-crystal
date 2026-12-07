-- The TMs and tutor moves the cart adds (docs/dev/tm-tutor-egg-plan.md,
-- decisions 1 and 2).  Who learns each is in the data files beside this
-- one (Teachables.SOURCES); these rows make the items and the Tutor
-- Master's rows.
--
--   * MACHINES: { number, move, ours }: TM<number> teaching <move>, after
--     Polished's TM75.  `ours`: not a TM in the newer games.
--   * TUTORS: { move, leader, ours }: a tutor move the Tutor Master teaches
--     once <leader>'s badge is held (TutorMaster.MOVES' leaders).  `ours`:
--     not a tutor move in the newer games.
-- Each TM also has a place in the world (TmPlaces.lua) and each tutor move
-- a person who teaches it for free (NewTutors.lua); the house's TM counter
-- sells the TMs by badge count and the Tutor Master teaches the tutor
-- moves by badge (docs/dev/tutor-sprite-and-places-plan.md).
return {
  MACHINES = {
    { number = 76, move = "LIQUIDATION" },
    { number = 77, move = "MUD_SHOT" },
    { number = 78, move = "SNARL" },
    { number = 79, move = "PSYCHO_CUT" },
    { number = 80, move = "TRIPLE_AXEL" },
    { number = 81, move = "FOUL_PLAY" },
    { number = 82, move = "PLAY_ROUGH" },
    { number = 83, move = "PHANTOM_FORCE" },
    { number = 84, move = "FIRE_FANG" },
    { number = 85, move = "ICE_FANG" },
    { number = 86, move = "THUNDER_FANG" },
    { number = 87, move = "DISCHARGE", ours = true },
  },
  TUTORS = {
    -- Bugsy's: the Bug gym's leader.
    { move = "SIGNAL_BEAM", leader = "BUGSY" },
    -- Clair's, the Dragon gym's (Blackthorn taught Draco Meteor in the
    -- newer games).
    { move = "DUAL_CHOP", leader = "CLAIR" },
    { move = "DRACO_METEOR", leader = "CLAIR" },
    -- Chuck's, the Fighting gym's.
    { move = "VACUUM_WAVE", leader = "CHUCK" },
    -- Blaine's, the Fire gym's.
    { move = "LAVA_PLUME", leader = "BLAINE", ours = true },
  },
}
