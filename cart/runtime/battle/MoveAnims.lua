-- Battle animations for Polished's moves that Crystal does not have
-- (gpicart's playtest, 2026-11-16: Aqua Jet played none).
--
-- The engine's animations are Crystal's (the Crystal cache's battle_anims,
-- keyed by move name), so 81 of Polished's 255 moves had no script: the
-- new ones (Aqua Jet, Dark Pulse...) and the ones Polished renamed
-- (BUBBLE_BEAM for BUBBLEBEAM...).  Polished draws the new ones with gfx and
-- objects of its own that the engine's animation runner does not know, so
-- each borrows the Crystal animation closest to it: the same move under its
-- Crystal name, or one of the same type and shape.
local MoveAnims = {}

MoveAnims.ALIASES = {
  -- Renamed, or merged by Polished: Crystal's own animation.
  BUBBLE_BEAM = "BUBBLEBEAM", DOUBLE_SLAP = "DOUBLESLAP", SOLAR_BEAM = "SOLARBEAM",
  SONIC_BOOM = "SONICBOOM", FEINT_ATTACK = "FAINT_ATTACK", FURY_STRIKES = "FURY_SWIPES",
  FRESH_SNACK = "MILK_DRINK", HEALINGLIGHT = "MOONLIGHT",
  -- New moves: the closest Crystal animation.
  ACROBATICS = "WING_ATTACK", AERIAL_ACE = "WING_ATTACK", AIR_SLASH = "GUST",
  AQUA_JET = "WATERFALL", AQUA_TAIL = "CRABHAMMER", ASTONISH = "LICK",
  AURA_SPHERE = "ZAP_CANNON", AVALANCHE = "BLIZZARD", BRAVE_BIRD = "SKY_ATTACK",
  BUG_BITE = "BITE", BUG_BUZZ = "SCREECH", BULK_UP = "MEDITATE", BULLDOZE = "MAGNITUDE",
  BULLET_PUNCH = "MACH_PUNCH", CALM_MIND = "AMNESIA", CLOSE_COMBAT = "CROSS_CHOP",
  DARK_PULSE = "NIGHT_SHADE", DAZZLINGLEAM = "FLASH", DISARM_VOICE = "SING",
  DRAGON_CLAW = "SLASH", DRAGON_DANCE = "SWORDS_DANCE", DRAGON_PULSE = "DRAGONBREATH",
  DRAINING_KISS = "SWEET_KISS", DRAIN_PUNCH = "MEGA_PUNCH", EARTH_POWER = "EARTHQUAKE",
  ENERGY_BALL = "PETAL_DANCE", EXTRASENSORY = "PSYCHIC_M", FACADE = "BODY_SLAM",
  FLAME_CHARGE = "FLAME_WHEEL", FLARE_BLITZ = "SACRED_FIRE", FLASH_CANNON = "HYPER_BEAM",
  FOCUS_BLAST = "DYNAMICPUNCH", GIGA_IMPACT = "DOUBLE_EDGE", GUNK_SHOT = "SLUDGE_BOMB",
  GYRO_BALL = "RAPID_SPIN", HAIL = "POWDER_SNOW", HEX = "NIGHTMARE", HONE_CLAWS = "SHARPEN",
  HURRICANE = "TWISTER", HYPER_VOICE = "ROAR", ICE_SHARD = "ICE_PUNCH", ICICLE_CRASH = "BLIZZARD",
  ICICLE_SPEAR = "SPIKE_CANNON", IRON_HEAD = "HEADBUTT", KNOCK_OFF = "SLAM",
  MOONBLAST = "MOONLIGHT", NASTY_PLOT = "MEDITATE", NIGHT_SLASH = "SLASH", PLAY_ROUGH = "COMET_PUNCH",
  POISON_JAB = "POISON_STING", POWER_GEM = "ANCIENTPOWER", POWER_WHIP = "VINE_WHIP",
  PSYSTRIKE = "PSYCHIC_M", ROCK_BLAST = "ROCK_THROW", ROOST = "RECOVER", SCALD = "WATER_GUN",
  SEED_BOMB = "EGG_BOMB", SHADOW_CLAW = "SLASH", SHELL_SMASH = "WITHDRAW", SKILL_SWAP = "PSYCH_UP",
  STONE_EDGE = "ROCK_SLIDE", SUCKER_PUNCH = "FAINT_ATTACK", TOXIC_SPIKES = "SPIKES",
  TRICK = "THIEF", TRICK_ROOM = "KINESIS", U_TURN = "QUICK_ATTACK", VENOSHOCK = "SLUDGE",
  VOLT_SWITCH = "THUNDERSHOCK", WATER_PULSE = "BUBBLEBEAM", WILD_CHARGE = "SPARK",
  WILL_O_WISP = "EMBER", X_SCISSOR = "FURY_CUTTER", ZEN_HEADBUTT = "HEADBUTT",
  -- The cart's own moves (NewMoves.lua).
  WAVE_CRASH = "WATERFALL", LIQUIDATION = "CRABHAMMER", LAVA_PLUME = "FLAMETHROWER",
  MUD_SHOT = "MUD_SLAP", POISON_FANG = "BITE", DISCHARGE = "THUNDERBOLT", LEAF_BLADE = "RAZOR_LEAF",
  SHADOW_SNEAK = "FAINT_ATTACK", DUAL_CHOP = "KARATE_CHOP", STRUGGLE_BUG = "SUPERSONIC",
  SIGNAL_BEAM = "PSYBEAM", SNARL = "SCREECH", MIRROR_SHOT = "FLASH", SPIRIT_BREAK = "TAKE_DOWN",
  PIXIE_SLAP = "POUND", PSYCHO_CUT = "SLASH", VACUUM_WAVE = "MACH_PUNCH",
  FIRE_FANG = "BITE", ICE_FANG = "BITE", THUNDER_FANG = "BITE", DRACO_METEOR = "DRAGON_RAGE",
  PHANTOM_FORCE = "FAINT_ATTACK", FOUL_PLAY = "CRUNCH",
  TRIPLE_AXEL = "TRIPLE_KICK",
}

-- Fills `anims.moves` (the engine's battle_anims) for the moves without a
-- script.  Answers how many were added and the aliases whose target is
-- missing too.
function MoveAnims.apply(anims)
  local moves = type(anims) == "table" and anims.moves
  if type(moves) ~= "table" then return 0, {} end
  local added, missing = 0, {}
  for id, target in pairs(MoveAnims.ALIASES) do
    if moves[id] == nil then
      if moves[target] ~= nil then
        moves[id] = moves[target]
        added = added + 1
      else
        missing[#missing + 1] = id .. "->" .. target
      end
    end
  end
  table.sort(missing)
  return added, missing
end

return MoveAnims
