-- The animations of the cart's own moves (cart/runtime/NewMoves.lua) after
-- Wave Crash (docs/dev/learnset-audit-plan.md, PR 2).  Play.lua puts them
-- into Play.COMPOSED: each is a script written from Polished's own pieces
-- (objects, gfx, palettes, background effects and sounds of its ROM), the
-- same way as Wave Crash's and Earth Power's.
--
-- The second wave (docs/dev/new-moves-wave2-plan.md) adds its own below.
--
-- Each entry answers the rows from `name(kind, constant)`, the dataset's
-- index of a constant (Play.compose).  Coordinates are the player's side,
-- as in Polished's scripts: the user stands near (48, 92), the foe near
-- (136, 56); the runner mirrors them when the foe uses the move.
local A = {}

-- Sounds, as Polished's scripts play them ({ the row's two numbers }).
local S = {
  BITE = { 1, 70 }, CUT = { 1, 57 }, VINE_WHIP = { 0, 61 }, VINE_WHIP_FAR = { 66, 61 },
  EMBER = { 1, 81 }, EMBER_NEAR = { 26, 81 }, BURST = { 0, 92 }, CRASH = { 1, 92 },
  THUNDERSHOCK = { 1, 87 }, ZAP_CANNON = { 0, 137 }, SPARK = { 0, 116 }, THUNDER = { 1, 78 },
  BUBBLE = { 1, 128 }, SPLASH = { 1, 82 }, SURF = { 1, 84 }, WATER_HIT = { 1, 76 },
  MUD = { 26, 82 }, POISON = { 1, 74 }, SPEED = { 0, 6 }, HIT = { 1, 52 }, SHADOW = { 1, 88 },
  TACKLE_IN = { 0, 56 },
  -- The second wave's.
  KARATE = { 1, 74 }, SLAP = { 1, 69 }, BUZZ = { 26, 60 }, BUZZ_END = { 26, 79 }, BEAM = { 1, 181 },
  BEAM_HIT = { 1, 128 }, PSYBEAM = { 26, 85 }, SHINE = { 1, 134 }, GLINT = { 0, 106 }, CHARGE = { 0, 103 },
  CANNON = { 0, 115 }, FLASH = { 1, 170 }, MOON = { 1, 171 }, STARS = { 1, 90 }, KISS = { 1, 125 },
  SWIRL = { 1, 132 }, AURA = { 1, 53 }, CALM = { 0, 135 }, ROCK_SMASH = { 26, 95 },
  ICE = { 1, 95 }, KICK = { 1, 62 },
}

local function sound(rows, s) rows[#rows + 1] = { "sound", s[1], s[2] } end
local function add(rows, list) for _, row in ipairs(list) do rows[#rows + 1] = row end end

-- The user lunges at the foe and back (Spark's and Flare Blitz's charge).
local function lunge(name, rows, hitSound)
  add(rows, {
    { "battlergfx_2row" },
    { "bgeffect", name("bg", "BATTLEROBJ_1ROW"), 0, 0, 0 },
    { "wait", 6 },
    { "bgeffect", name("bg", "TACKLE"), 0, 1, 0 },
  })
  if hitSound then sound(rows, hitSound) end
  add(rows, {
    { "wait", 8 },
    { "bgeffect", name("bg", "SHOW_MON"), 0, 0, 0 },
    { "wait", 1 },
  })
end

-- Liquidation: water gathers round the user in rising bubbles, it charges,
-- and the foe is crushed under a slam of water (Crabhammer's crash, two
-- bursts of splashes, the screen jolting down).
A.LIQUIDATION = function(name)
  local bubble, splash = name("obj", "RISING_BUBBLE"), name("obj", "BUBBLE_SPLASH")
  local hit, big = name("obj", "HIT_YFIX"), name("obj", "HIT_BIG_YFIX")
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "WATER") },
    { "setobjpal", name("ob", "BLUE"), name("custom", "BUBBLE") },
    { "2gfx", name("gfx", "HIT"), name("gfx", "BUBBLE") },
  }
  for i, x in ipairs({ 36, 60, 48, 28, 68 }) do
    if i % 2 == 1 then sound(rows, S.BUBBLE) end
    rows[#rows + 1] = { "obj", bubble, x, 108, 0 }
    rows[#rows + 1] = { "wait", 5 }
  end
  rows[#rows + 1] = { "wait", 12 }
  rows[#rows + 1] = { "clearobjs" }
  lunge(name, rows, S.SPLASH)
  add(rows, {
    { "clearobjs" },
    { "bgeffect", name("bg", "SHAKE_SCREEN_Y"), 48, 2, 32 },
    { "sound", S.CRASH[1], S.CRASH[2] },
    { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 6, 3 },
  })
  -- Water falls on the foe from above (Crabhammer's column), then bursts.
  for _, y in ipairs({ 16, 24, 32, 40, 48 }) do
    rows[#rows + 1] = { "obj", hit, 136, y, 0 }
    rows[#rows + 1] = { "wait", 1 }
  end
  for _, at in ipairs({ { 136, 56 }, { 128, 64 }, { 144, 48 } }) do
    rows[#rows + 1] = { "obj", big, at[1], at[2], 0 }
    for _, param in ipairs({ 92, 232, 208, 80 }) do
      rows[#rows + 1] = { "obj", splash, at[1] + 4, at[2] + 8, param }
    end
    sound(rows, S.WATER_HIT)
    rows[#rows + 1] = { "wait", 10 }
  end
  rows[#rows + 1] = { "wait", 24 }
  rows[#rows + 1] = { "clearobjs" }
  rows[#rows + 1] = { "ret" }
  return rows
end

-- Lava Plume: the user glows red-hot while the ground rumbles, two rings
-- of flames roll out of it one after the other (Flare Blitz's radial
-- flames) and the flames wash over the foe, embers at its feet.  (Lava
-- columns beside the user were tried first: gpicart kept only the ring.)
A.LAVA_PLUME = function(name)
  local ember, radial = name("obj", "EMBER"), name("obj", "RADIAL_FLAME")
  local cycle = name("bg", "CYCLE_MON_LIGHT_DARK_REPEATING")
  local rows = {
    { "setobjpal", name("ob", "RED"), name("custom", "FIRE") },
    { "setobjpal", name("ob", "YELLOW"), name("custom", "FIRE") },
    { "setobjpal", name("ob", "GRAY"), name("custom", "FIRE") },
    { "1gfx", name("gfx", "FIRE") },
    { "bgp", 27 },
    { "battlergfx_2row" },
    { "bgeffect", cycle, 0, 1, 32 },
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 40, 2, 16 },
    { "sound", S.BURST[1], S.BURST[2] },
    { "wait", 24 },
    { "sound", S.EMBER_NEAR[1], S.EMBER_NEAR[2] },
    { "wait", 12 },
    { "incbgeffect", cycle },
    { "wait", 1 },
    { "bgeffect", name("bg", "SHOW_MON"), 0, 0, 0 },
    { "wait", 1 },
  }
  -- Two rings rolling out of the user.
  for ring = 1, 2 do
    for i, param in ipairs({ 0, 40, 48, 56, 32, 8, 24, 4, 43, 20, 59, 36, 11 }) do
      rows[#rows + 1] = { "obj", radial, 48, 92, param }
      if i % 2 == 0 then rows[#rows + 1] = { "wait", 1 } end
    end
    sound(rows, S.EMBER)
    rows[#rows + 1] = { "wait", ring == 1 and 10 or 18 }
  end
  -- The wave reaches the foe.
  add(rows, {
    { "bgeffect", name("bg", "CYCLE_BGPALS_INVERTED"), 0, 4, 0 },
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 40, 2, 0 },
  })
  for i, param in ipairs({ 0, 40, 48, 56, 32, 8, 24, 4, 43, 20, 59, 36, 11 }) do
    rows[#rows + 1] = { "obj", radial, 136, 56, param }
    if i % 2 == 0 then rows[#rows + 1] = { "wait", 1 } end
  end
  sound(rows, S.EMBER)
  rows[#rows + 1] = { "wait", 8 }
  for _, x in ipairs({ 120, 132, 144 }) do rows[#rows + 1] = { "obj", ember, x, 68, 48 } end
  sound(rows, S.EMBER)
  rows[#rows + 1] = { "wait", 32 }
  rows[#rows + 1] = { "clearobjs" }
  rows[#rows + 1] = { "ret" }
  return rows
end

-- Mud Shot: the user spits a stream of mud balls (Gunk Shot's mud shots on
-- their own brown) and each lands in a splash of mud on the foe, which
-- slows down under it (Octazooka's darkening).
A.MUD_SHOT = function(name)
  local shot, splash = name("obj", "MUD_SHOT"), name("obj", "INK_SPLASH")
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "BROWN") },
    { "setobjpal", name("ob", "BROWN"), name("custom", "BROWN") },
    { "2gfx", name("gfx", "POISON"), name("gfx", "SAND") },
    -- The mud is drawn in the darkest shade, black on every palette: one
    -- shade lighter, it is the brown palette's brown.
    { "obp0", 0x94 },
  }
  for i = 1, 6 do
    if i % 2 == 1 then sound(rows, S.MUD) end
    rows[#rows + 1] = { "obj", shot, 64, 92, 4 }
    rows[#rows + 1] = { "wait", 5 }
  end
  rows[#rows + 1] = { "wait", 8 }
  add(rows, {
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 32, 2, 0 },
    { "bgeffect", name("bg", "FADE_MON_TO_BLACK_REPEATING"), 0, 0, 64 },
  })
  for _, at in ipairs({ { 136, 56 }, { 128, 48 }, { 144, 64 } }) do
    sound(rows, S.MUD)
    for _, param in ipairs({ 92, 232, 208, 80 }) do rows[#rows + 1] = { "obj", splash, at[1], at[2], param } end
    rows[#rows + 1] = { "wait", 8 }
  end
  rows[#rows + 1] = { "wait", 32 }
  rows[#rows + 1] = { "incbgeffect", name("bg", "FADE_MON_TO_BLACK_REPEATING") }
  rows[#rows + 1] = { "wait", 8 }
  rows[#rows + 1] = { "clearobjs" }
  rows[#rows + 1] = { "obp0", 0xe4 }
  rows[#rows + 1] = { "ret" }
  return rows
end

-- Poison Fang: the fangs of Crunch close on the foe on the poison palette,
-- twice, and bubbles of poison rise from it (Poison Jab's sludge).
A.POISON_FANG = function(name)
  local bite, big, sludge = name("obj", "BITE"), name("obj", "HIT_BIG_YFIX"), name("obj", "SLUDGE")
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "PURPLE") },
    { "setobjpal", name("ob", "BLUE"), name("custom", "PURPLE") },
    { "3gfx", name("gfx", "CUT"), name("gfx", "HIT"), name("gfx", "POISON") },
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 32, 2, 0 },
    { "obj", bite, 136, 56, 168 },
    { "obj", bite, 136, 56, 40 },
    { "wait", 8 },
  }
  sound(rows, S.BITE)
  add(rows, { { "obj", big, 144, 48, 24 }, { "wait", 16 } })
  sound(rows, S.BITE)
  add(rows, { { "obj", big, 128, 64, 24 }, { "wait", 10 }, { "clearobjs" }, { "wait", 2 } })
  -- The poison bubbles are drawn in the darkest shade: one lighter, purple.
  rows[#rows + 1] = { "obp0", 0x94 }
  rows[#rows + 1] = { "bgeffect", name("bg", "VIBRATE_MON"), 0, 0, 0 }
  for _ = 1, 2 do
    for _, x in ipairs({ 132, 116, 148 }) do
      sound(rows, S.BUBBLE)
      rows[#rows + 1] = { "obj", sludge, x, 72, 0 }
      rows[#rows + 1] = { "wait", 8 }
    end
  end
  rows[#rows + 1] = { "wait", 24 }
  rows[#rows + 1] = { "bgeffect", name("bg", "SHOW_MON"), 0, 0, 0 }
  rows[#rows + 1] = { "wait", 4 }
  rows[#rows + 1] = { "clearobjs" }
  rows[#rows + 1] = { "obp0", 0xe4 }
  rows[#rows + 1] = { "ret" }
  return rows
end

-- Discharge: the user lights up and sparks burst from it all around
-- (Thunderbolt's ring of sparks on the user, the screen flashing), then
-- three bolts fall on the foe (Thunder's) and the sparks ring it too.
A.DISCHARGE = function(name)
  local cycle = name("bg", "CYCLE_MON_LIGHT_DARK_REPEATING")
  local flash = name("bg", "FLASH_INVERTED")
  local rows = {
    { "2gfx", name("gfx", "LIGHTNING"), name("gfx", "EXPLOSION") },
    { "bgeffect", name("bg", "CYCLE_OBPALS_GRAY_AND_YELLOW"), 0, 2, 0 },
    { "battlergfx_2row" },
    { "bgeffect", cycle, 0, 1, 32 },
    { "sound", S.ZAP_CANNON[1], S.ZAP_CANNON[2] },
    { "obj", name("obj", "SPARKS_CIRCLE"), 48, 92, 0 },
    { "wait", 16 },
    { "bgeffect", flash, 0, 4, 3 },
    { "sound", S.THUNDERSHOCK[1], S.THUNDERSHOCK[2] },
    { "obj", name("obj", "SPARKS_CIRCLE_BIG"), 48, 92, 0 },
    { "wait", 40 },
    { "incbgeffect", cycle },
    { "wait", 1 },
    { "clearobjs" },
    { "bgeffect", name("bg", "SHOW_MON"), 0, 0, 0 },
    { "wait", 1 },
    { "bgeffect", flash, 0, 6, 32 },
  }
  for _, bolt in ipairs({ { "THUNDER2", 120 }, { "THUNDER3", 152 }, { "THUNDER1", 136 } }) do
    sound(rows, S.THUNDER)
    rows[#rows + 1] = { "obj", name("obj", bolt[1]), bolt[2], 68, 0 }
    rows[#rows + 1] = { "wait", 10 }
  end
  add(rows, {
    { "clearobjs" },
    { "sound", S.SPARK[1], S.SPARK[2] },
    { "bgeffect", flash, 0, 4, 2 },
    { "obj", name("obj", "SPARKS_CIRCLE_BIG"), 136, 56, 0 },
    { "wait", 40 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

-- Leaf Blade: leaves whirl round the user (Razor Leaf's), it charges, and
-- two long green cuts cross on the foe (X-Scissor's, on the plant palette)
-- with a hit, the leaves scattering after.
A.LEAF_BLADE = function(name)
  local leaf, big = name("obj", "RAZOR_LEAF"), name("obj", "HIT_BIG_YFIX")
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "GREEN") },
    { "3gfx", name("gfx", "PLANT"), name("gfx", "CUT"), name("gfx", "HIT") },
    { "sound", S.VINE_WHIP[1], S.VINE_WHIP[2] },
  }
  for _, param in ipairs({ 40, 92, 16, 232, 156, 208 }) do rows[#rows + 1] = { "obj", leaf, 48, 80, param } end
  rows[#rows + 1] = { "wait", 32 }
  rows[#rows + 1] = { "clearobjs" }
  lunge(name, rows, nil)
  add(rows, {
    { "clearobjs" },
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 16, 2, 0 },
    { "sound", S.CUT[1], S.CUT[2] },
    { "obj", name("obj", "CUT_LONG_DOWN_LEFT"), 150, 40, 0 },
    { "wait", 6 },
    { "sound", S.CUT[1], S.CUT[2] },
    { "obj", name("obj", "CUT_LONG_DOWN_RIGHT"), 118, 40, 0 },
    { "wait", 8 },
    { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 4, 2 },
    { "obj", big, 136, 52, 0 },
    { "wait", 24 },
    { "ret" },
  })
  return rows
end

-- Shadow Sneak: the user sinks into its shadow (fades to black and is
-- gone), the shadow streaks over the ground (Quick Attack's speed lines on
-- the Shadow Ball palette) and strikes the foe from below, a column of
-- dark hits rising up it, before the user comes back.
A.SHADOW_SNEAK = function(name)
  local line, hit = name("obj", "SPEED_LINE"), name("obj", "HIT_YFIX")
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "SHADOW_BALL") },
    { "setobjpal", name("ob", "BLUE"), name("custom", "SHADOW_BALL") },
    { "2gfx", name("gfx", "SPEED"), name("gfx", "HIT") },
    { "sound", S.SHADOW[1], S.SHADOW[2] },
    { "bgeffect", name("bg", "FADE_MON_TO_BLACK_REPEATING"), 0, 1, 64 },
    { "wait", 24 },
    { "incbgeffect", name("bg", "FADE_MON_TO_BLACK_REPEATING") },
    { "wait", 1 },
    { "bgeffect", name("bg", "HIDE_MON"), 0, 1, 0 },
    { "wait", 4 },
    { "sound", S.SPEED[1], S.SPEED[2] },
  }
  -- The shadow streaking along the ground to the foe.
  for _, x in ipairs({ 40, 64, 88, 112 }) do
    for _, param in ipairs({ 2, 1, 0 }) do rows[#rows + 1] = { "obj", line, x + param * 8, 100 - math.floor((x - 40) / 3), param } end
    rows[#rows + 1] = { "wait", 3 }
  end
  rows[#rows + 1] = { "bgeffect", name("bg", "SHAKE_SCREEN_Y"), 24, 2, 32 }
  for i, y in ipairs({ 72, 64, 56, 48, 40 }) do
    if i % 2 == 1 then sound(rows, S.HIT) end
    rows[#rows + 1] = { "obj", hit, 136, y, 0 }
    rows[#rows + 1] = { "wait", 3 }
  end
  add(rows, {
    { "wait", 16 },
    { "clearobjs" },
    { "bgeffect", name("bg", "SHOW_MON"), 0, 1, 0 },
    { "wait", 8 },
    { "ret" },
  })
  return rows
end

-- The second wave (docs/dev/new-moves-wave2-plan.md, PR 1).

-- Dual Chop: dragon flames rise round the user (Dragon Claw's), it
-- charges, and two chops come down on the foe one after the other (Rock
-- Smash's chop, on the Dragon palette), each with a hit and a jolt.
A.DUAL_CHOP = function(name)
  local flame, chop = name("obj", "FLARE_BLITZ"), name("obj", "VERTICAL_CHOP")
  local rows = {
    { "setobjpal", name("ob", "YELLOW"), name("custom", "DRAGONBREATH") },
    { "setobjpal", name("ob", "GRAY"), name("custom", "DRAGONBREATH") },
    { "3gfx", name("gfx", "FIRE"), name("gfx", "HIT"), name("gfx", "CUT") },
    { "bgeffect", name("bg", "FADE_MON_TO_LIGHT"), 0, 1, 64 },
  }
  sound(rows, S.AURA)
  for _, x in ipairs({ 44, 36, 52, 28, 60, 20, 68 }) do
    rows[#rows + 1] = { "obj", flame, x, 108, 6 }
    rows[#rows + 1] = { "wait", 2 }
  end
  add(rows, {
    { "wait", 12 },
    { "incbgeffect", name("bg", "FADE_MON_TO_LIGHT") },
    { "wait", 1 },
    { "clearobjs" },
  })
  lunge(name, rows, nil)
  for i, x in ipairs({ 128, 144 }) do
    add(rows, {
      { "obj", chop, x, 82, 48 },
      { "wait", 8 },
    })
    sound(rows, S.KARATE)
    add(rows, {
      { "bgeffect", name("bg", "SHAKE_SCREEN_Y"), 8, 2, 0 },
      { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 4, 2 },
      { "obj", name("obj", "HIT_YFIX"), x, 56, 0 },
      { "wait", i == 1 and 14 or 24 },
      { "clearobjs" },
    })
  end
  rows[#rows + 1] = { "ret" }
  return rows
end

-- Struggle Bug: the user shakes and buzzes (Bug Buzz's glow and waves,
-- shorter), and the buzz rolls over to the foe in waves (Supersonic's, on
-- the same pale green) while it shivers: a special move, no blow lands.
A.STRUGGLE_BUG = function(name)
  local buzz, wave = name("obj", "BUG_BUZZ"), name("obj", "WAVE")
  local rows = {
    { "setobjpal", name("ob", "YELLOW"), name("custom", "PALE_LIME") },
    { "setobjpal", name("ob", "GRAY"), name("custom", "PALE_LIME") },
    { "3gfx", name("gfx", "MID_GLOW_CLEAR"), name("gfx", "BUG_BUZZ"), name("gfx", "PSYCHIC") },
    { "battlergfx_2row" },
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 40, 1, 0 },
    { "obj", name("obj", "MID_GLOW_SHRINKING"), 48, 96, 0 },
  }
  for i = 1, 4 do
    sound(rows, S.BUZZ)
    rows[#rows + 1] = { "obj", buzz, 32, 84, 40 }
    rows[#rows + 1] = { "obj", buzz, 64, 84, 56 }
    rows[#rows + 1] = { "wait", i == 4 and 8 or 4 }
  end
  rows[#rows + 1] = { "clearobjs" }
  sound(rows, S.BUZZ_END)
  for i = 1, 8 do
    rows[#rows + 1] = { "obj", wave, 64, 88, 2 }
    if i == 4 then rows[#rows + 1] = { "bgeffect", name("bg", "VIBRATE_MON"), 0, 0, 0 } end
    if i % 3 == 0 then sound(rows, S.BUZZ) end
    rows[#rows + 1] = { "wait", 4 }
  end
  add(rows, {
    { "wait", 32 },
    { "bgeffect", name("bg", "SHOW_MON"), 0, 0, 0 },
    { "wait", 4 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

-- Signal Beam: a beam of lights, red and blue in turn (Polished's Signal
-- Beam palettes and its beam of glows), streams to the foe while the
-- screen flickers, and bursts on it.
A.SIGNAL_BEAM = function(name)
  local beam = name("obj", "SIGNAL_BEAM_R")
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "SIGNAL_BEAM_RED") },
    { "setobjpal", name("ob", "YELLOW"), name("custom", "SIGNAL_BEAM_BLUE") },
    { "2gfx", name("gfx", "GLOW"), name("gfx", "HIT") },
    { "bgeffect", name("bg", "CYCLE_OBPALS_GRAY_AND_YELLOW"), 0, 2, 0 },
    { "bgeffect", name("bg", "CYCLE_BGPALS_INVERTED"), 0, 6, 0 },
    { "obj", name("obj", "SMALL_GLOW"), 48, 96, 0 },
  }
  sound(rows, S.PSYBEAM)
  rows[#rows + 1] = { "wait", 12 }
  for i = 1, 8 do
    if i % 2 == 1 then sound(rows, S.BEAM) end
    rows[#rows + 1] = { "obj", beam, 64, 92, 2 }
    rows[#rows + 1] = { "wait", 4 }
  end
  rows[#rows + 1] = { "wait", 16 }
  for _, at in ipairs({ { 136, 56 }, { 144, 44 }, { 128, 64 } }) do
    sound(rows, S.BEAM_HIT)
    rows[#rows + 1] = { "obj", name("obj", "HIT_YFIX"), at[1], at[2], 0 }
    rows[#rows + 1] = { "wait", 5 }
  end
  add(rows, {
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 16, 2, 0 },
    { "wait", 24 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

-- Snarl: the user lets out a cry and dark sound waves roll out of it
-- (Hyper Voice's, on Dark Pulse's palette), and the foe shivers under
-- them, small dark hits on it.
A.SNARL = function(name)
  local sound1, wave = name("obj", "SOUND"), name("obj", "HYPER_VOICE")
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "DARK_PULSE") },
    { "setobjpal", name("ob", "YELLOW"), name("custom", "DARK_PULSE") },
    { "3gfx", name("gfx", "NOISE"), name("gfx", "PSYCHIC"), name("gfx", "HIT") },
    { "cry", 0 },
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 48, 2, 0 },
  }
  for _ = 1, 3 do
    add(rows, {
      { "obj", sound1, 64, 76, 0 },
      { "obj", sound1, 64, 88, 1 },
      { "obj", sound1, 64, 100, 2 },
      { "obj", wave, 64, 88, 2 },
      { "wait", 12 },
    })
  end
  rows[#rows + 1] = { "bgeffect", name("bg", "VIBRATE_MON"), 0, 0, 0 }
  for _, at in ipairs({ { 128, 48 }, { 144, 60 }, { 136, 40 } }) do
    sound(rows, S.BITE)
    rows[#rows + 1] = { "obj", name("obj", "HIT_SMALL_YFIX"), at[1], at[2], 0 }
    rows[#rows + 1] = { "wait", 8 }
  end
  add(rows, {
    { "wait", 16 },
    { "bgeffect", name("bg", "SHOW_MON"), 0, 0, 0 },
    { "wait", 4 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

-- Mirror Shot: the user gathers a gleam (Flash Cannon's charge, on the
-- metal palette), a glint flies to the foe and bursts in a blinding flash
-- (Flash's white rays on a dark screen).
A.MIRROR_SHOT = function(name)
  local charge = name("obj", "FLASH_CANNON_CHARGE")
  local rows = {
    { "setobjpal", name("ob", "YELLOW"), name("custom", "BRIGHT") },
    { "setobjpal", name("ob", "GRAY"), name("custom", "METALLIC") },
    { "4gfx", name("gfx", "GLOW"), name("gfx", "CHARGE"), name("gfx", "SPEED"), name("gfx", "SHINE") },
    { "bgeffect", name("bg", "CYCLE_OBPALS_GRAY_AND_YELLOW"), 0, 4, 0 },
    { "obj", name("obj", "SMALL_GLOW"), 48, 96, 0 },
  }
  for i, param in ipairs({ 0, 48, 12, 36, 24 }) do
    if i > 1 then sound(rows, S.CHARGE) end
    rows[#rows + 1] = { "obj", charge, 48, 96, param }
    rows[#rows + 1] = { "wait", 5 }
  end
  add(rows, {
    { "wait", 12 },
    { "clearobjs" },
    { "wait", 1 },
  })
  sound(rows, S.SHINE)
  add(rows, {
    { "obj", name("obj", "FLASH_CANNON"), 48, 96, 4 },
    { "wait", 20 },
    { "clearobjs" },
  })
  sound(rows, S.FLASH)
  -- Flash's burst: the screen dark, white rays, the screen flashing.
  rows[#rows + 1] = { "bgp", 27 }
  rows[#rows + 1] = { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 8, 32 }
  for param = 0, 56, 8 do
    rows[#rows + 1] = { "obj", name("obj", "FLASH"), 136, 56, param }
    rows[#rows + 1] = { "wait", 3 }
  end
  sound(rows, S.GLINT)
  add(rows, {
    { "obj", name("obj", "GLIMMER_YFIX"), 124, 44, 0 },
    { "wait", 4 },
    { "obj", name("obj", "GLIMMER_YFIX"), 148, 60, 0 },
    { "wait", 24 },
    { "bgp", 228 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

-- Spirit Break: the user glows pink, rushes in (Play Rough's speed lines)
-- and lands one heavy blow: a big hit with hearts and stars bursting out
-- of it, the screen shaking and the foe flashing.
A.SPIRIT_BREAK = function(name)
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "BRIGHT_PINK") },
    { "setobjpal", name("ob", "YELLOW"), name("custom", "PINK") },
    { "3gfx", name("gfx", "SPEED"), name("gfx", "GLOW"), name("gfx", "HIT") },
    { "bgeffect", name("bg", "CYCLE_MON_LIGHT_DARK_REPEATING"), 0, 1, 32 },
    { "obj", name("obj", "SMALL_GLOW"), 48, 96, 0 },
  }
  sound(rows, S.KISS)
  add(rows, {
    { "wait", 24 },
    { "incbgeffect", name("bg", "CYCLE_MON_LIGHT_DARK_REPEATING") },
    { "wait", 1 },
    { "clearobjs" },
    { "bgeffect", name("bg", "HIDE_MON"), 0, 1, 0 },
  })
  sound(rows, S.SPEED)
  for i, param in ipairs({ 2, 1, 0, 128, 129, 130 }) do
    rows[#rows + 1] = { "obj", name("obj", "SPEED_LINE"), 16 + i * 8, 88, param }
  end
  add(rows, {
    { "wait", 12 },
    { "3gfx", name("gfx", "STARS"), name("gfx", "HIT"), name("gfx", "HEARTS") },
    { "bgeffect", name("bg", "SHAKE_SCREEN_Y"), 32, 3, 0 },
    { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 4, 3 },
  })
  sound(rows, S.KARATE)
  rows[#rows + 1] = { "obj", name("obj", "HIT_BIG_YFIX"), 136, 56, 0 }
  for i, param in ipairs({ 92, 232, 208, 80, 16, 156 }) do
    rows[#rows + 1] = { "obj", name("obj", i % 2 == 1 and "HEART_BURST" or "STAR_BURST"), 136, 56, param }
  end
  sound(rows, S.STARS)
  add(rows, {
    { "wait", 32 },
    { "clearobjs" },
    { "bgeffect", name("bg", "SHOW_MON"), 0, 1, 0 },
    { "wait", 8 },
    { "ret" },
  })
  return rows
end

-- Pixie Slap: sparkles twinkle round the user (pink), then two quick
-- slaps on the foe (Double Slap's palm) with a little twinkle on each.
A.PIXIE_SLAP = function(name)
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "BRIGHT_PINK") },
    { "setobjpal", name("ob", "YELLOW"), name("custom", "VERY_BRIGHT_PINK") },
    { "2gfx", name("gfx", "HIT"), name("gfx", "SHINE") },
  }
  sound(rows, S.KISS)
  for _, at in ipairs({ { 36, 84 }, { 60, 92 }, { 44, 104 } }) do
    rows[#rows + 1] = { "obj", name("obj", "GLIMMER_YFIX"), at[1], at[2], 0 }
    rows[#rows + 1] = { "wait", 6 }
  end
  rows[#rows + 1] = { "wait", 12 }
  rows[#rows + 1] = { "clearobjs" }
  for _, at in ipairs({ { 144, 48 }, { 128, 60 } }) do
    sound(rows, S.SLAP)
    add(rows, {
      { "obj", name("obj", "PALM"), at[1], at[2], 0 },
      { "wait", 6 },
      { "obj", name("obj", "HIT_YFIX"), at[1], at[2], 0 },
      { "obj", name("obj", "GLIMMER_YFIX"), at[1] - 8, at[2] - 12, 0 },
      { "wait", 10 },
      { "clearobjs" },
    })
  end
  rows[#rows + 1] = { "wait", 16 }
  rows[#rows + 1] = { "ret" }
  return rows
end

-- Psycho Cut: the screen darkens and psychic light gathers round the user
-- (Zen Headbutt's, on its blue), then blades of it fly at the foe (Air
-- Slash's) and two long cuts cross on it.
A.PSYCHO_CUT = function(name)
  local particle, blade = name("obj", "ZEN_HEADBUTT_PARTICLE"), name("obj", "AIR_SLASH")
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "SIGNAL_BEAM_BLUE") },
    { "setobjpal", name("ob", "YELLOW"), name("custom", "SIGNAL_BEAM_BLUE") },
    { "2gfx", name("gfx", "GLOW"), name("gfx", "SHINE") },
    { "bgeffect", name("bg", "CYCLE_OBPALS_GRAY_AND_YELLOW"), 0, 6, 0 },
    { "bgp", 27 },
    { "obj", name("obj", "ZEN_HEADBUTT"), 44, 104, 48 },
  }
  sound(rows, S.PSYBEAM)
  for _, param in ipairs({ 92, 232, 208, 80 }) do
    rows[#rows + 1] = { "obj", particle, 44, 96, param }
    rows[#rows + 1] = { "wait", 6 }
  end
  add(rows, {
    { "wait", 8 },
    { "clearobjs" },
    { "2gfx", name("gfx", "CUT"), name("gfx", "WHIP") },
    { "wait", 1 },
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 16, 2, 0 },
  })
  sound(rows, S.CUT)
  for _, at in ipairs({ { 144, 40 }, { 136, 48 }, { 128, 56 } }) do
    rows[#rows + 1] = { "obj", blade, at[1], at[2], 40 }
    rows[#rows + 1] = { "obj", blade, at[1] + 8, at[2] + 8, 8 }
    rows[#rows + 1] = { "wait", 4 }
  end
  sound(rows, S.CUT)
  add(rows, {
    { "obj", name("obj", "CUT_LONG_DOWN_LEFT"), 152, 40, 0 },
    { "wait", 6 },
  })
  sound(rows, S.CUT)
  add(rows, {
    { "obj", name("obj", "CUT_LONG_DOWN_RIGHT"), 120, 40, 0 },
    { "wait", 32 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

-- Vacuum Wave: the user spins the air into a swirl (Aura Sphere's, on the
-- pale blue), the swirl darts at the foe (speed lines) and lands as a
-- punch of air, a ring closing in on the hit.
A.VACUUM_WAVE = function(name)
  local rows = {
    { "setobjpal", name("ob", "YELLOW"), name("custom", "BUBBLE") },
    { "setobjpal", name("ob", "GRAY"), name("custom", "BUBBLE") },
    { "4gfx", name("gfx", "SWIRL"), name("gfx", "WIND_BG"), name("gfx", "HIT"), name("gfx", "BIG_RINGS") },
  }
  sound(rows, S.SWIRL)
  for _ = 1, 3 do
    rows[#rows + 1] = { "obj", name("obj", "SWIRL_SHORT"), 44, 96, 0 }
    rows[#rows + 1] = { "wait", 6 }
  end
  add(rows, {
    { "wait", 4 },
    { "clearobjs" },
    { "obj", name("obj", "AGILITY"), 8, 24, 16 },
    { "obj", name("obj", "AGILITY"), 8, 48, 2 },
    { "obj", name("obj", "AGILITY"), 8, 80, 4 },
  })
  sound(rows, S.SPEED)
  add(rows, {
    { "wait", 4 },
    { "obj", name("obj", "AGILITY"), 8, 56, 12 },
    { "obj", name("obj", "AGILITY"), 8, 104, 14 },
    { "wait", 10 },
    { "clearobjs" },
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 16, 2, 0 },
    { "obj", name("obj", "SHRINKING_RING_BIG"), 136, 56, 0 },
  })
  sound(rows, S.KARATE)
  add(rows, {
    { "obj", name("obj", "PUNCH"), 136, 56, 0 },
    { "wait", 6 },
    { "obj", name("obj", "HIT_YFIX"), 136, 56, 0 },
    { "wait", 24 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

-- The second wave's PR 2.

-- The elemental fangs: Crunch's fangs close on the foe twice, on the
-- element's palette, and the element bursts on it: flames (Ember's), ice
-- (Icicle Crash's splashes) or a ring of sparks (Thunderbolt's).
local FANGS = {
  FIRE = { pal = { { "RED", "FIRE" }, { "GRAY", "FIRE" } }, gfx = "FIRE", sound = S.EMBER },
  ICE = { pal = { { "BLUE", "ICE" }, { "GRAY", "ICE" } }, gfx = "ICE", sound = S.CRASH },
  THUNDER = { pal = { { "GRAY", "YELLOW" } }, gfx = "LIGHTNING", sound = S.THUNDERSHOCK },
}

local function fang(kind)
  local f = FANGS[kind]
  return function(name)
    local bite = name("obj", "BITE")
    local rows = {}
    for _, p in ipairs(f.pal) do rows[#rows + 1] = { "setobjpal", name("ob", p[1]), name("custom", p[2]) } end
    add(rows, {
      { "3gfx", name("gfx", "CUT"), name("gfx", "HIT"), name("gfx", f.gfx) },
      { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 32, 2, 0 },
      { "obj", bite, 136, 56, 168 },
      { "obj", bite, 136, 56, 40 },
      { "wait", 8 },
    })
    sound(rows, S.BITE)
    add(rows, { { "obj", name("obj", "HIT_BIG_YFIX"), 144, 48, 24 }, { "wait", 16 } })
    sound(rows, S.BITE)
    add(rows, { { "obj", name("obj", "HIT_BIG_YFIX"), 128, 64, 24 }, { "wait", 8 }, { "clearobjs" } })
    sound(rows, f.sound)
    if kind == "FIRE" then
      for _, x in ipairs({ 120, 136, 152, 128, 144 }) do
        rows[#rows + 1] = { "obj", name("obj", "EMBER"), x, 68, 48 }
        rows[#rows + 1] = { "wait", 2 }
      end
      rows[#rows + 1] = { "bgeffect", name("bg", "CYCLE_MON_LIGHT_DARK_REPEATING"), 0, 0, 24 }
    elseif kind == "ICE" then
      for _, at in ipairs({ { 128, 56 }, { 144, 48 }, { 136, 64 } }) do
        rows[#rows + 1] = { "obj", name("obj", "ICE_SPLASH"), at[1], at[2], 40 }
        rows[#rows + 1] = { "obj", name("obj", "ICE_SPLASH"), at[1], at[2], 156 }
        rows[#rows + 1] = { "wait", 4 }
      end
      rows[#rows + 1] = { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 4, 2 }
    else
      add(rows, {
        { "bgeffect", name("bg", "CYCLE_OBPALS_GRAY_AND_YELLOW"), 0, 2, 0 },
        { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 4, 2 },
        { "obj", name("obj", "SPARKS_CIRCLE_BIG"), 136, 56, 0 },
      })
    end
    add(rows, { { "wait", 32 }, { "clearobjs" }, { "ret" } })
    return rows
  end
end
A.FIRE_FANG = fang("FIRE")
A.ICE_FANG = fang("ICE")
A.THUNDER_FANG = fang("THUNDER")

-- Draco Meteor: the user glows with dragon fire (Dragon Pulse's colours),
-- a bolt of it shoots up off the screen, the sky darkens and meteors rain
-- down on the foe from the upper left (Avalanche's falling rocks, on the
-- dragon palette),
-- each one bursting in a hit as the screen shakes.
A.DRACO_METEOR = function(name)
  local cycle = name("bg", "CYCLE_MON_LIGHT_DARK_REPEATING")
  local rows = {
    { "setobjpal", name("ob", "YELLOW"), name("custom", "DRAGON_PULSE") },
    { "setobjpal", name("ob", "BLUE"), name("custom", "DRAGON_PULSE") },
    { "setobjpal", name("ob", "BROWN"), name("custom", "DRAGON_FIRE") },
    { "setobjpal", name("ob", "GRAY"), name("custom", "DRAGON_FIRE") },
    { "3gfx", name("gfx", "GLOW"), name("gfx", "ROCKS"), name("gfx", "HIT") },
    { "battlergfx_2row" },
    { "bgeffect", cycle, 0, 1, 32 },
    { "obj", name("obj", "SMALL_GLOW"), 48, 96, 0 },
  }
  sound(rows, S.CANNON)
  add(rows, {
    { "wait", 24 },
    { "incbgeffect", cycle },
    { "wait", 1 },
    { "clearobjs" },
    { "bgeffect", name("bg", "SHOW_MON"), 0, 0, 0 },
    { "wait", 1 },
  })
  sound(rows, S.SHINE)
  add(rows, {
    { "obj", name("obj", "RISING_SPARKLE"), 48, 88, 6 },
    { "obj", name("obj", "RISING_SPARKLE"), 40, 96, 6 },
    { "obj", name("obj", "RISING_SPARKLE"), 56, 96, 6 },
    { "wait", 16 },
    { "bgp", 144 },
    { "bgeffect", name("bg", "SHAKE_SCREEN_Y"), 96, 1, 0 },
  })
  -- Falling from the upper left onto the foe: the rocks move out at an
  -- angle (64 to a turn, 16 straight down; 10 is down and to the right),
  -- so each starts 42 pixels left of where it lands.
  for i, m in ipairs({ { "AVALANCHE_BIG", 136, 10 }, { "AVALANCHE_SMALL", 120, 10 }, { "AVALANCHE_BIG", 152, 10 },
      { "AVALANCHE_SMALL", 128, 10 }, { "AVALANCHE_BIG", 144, 10 } }) do
    sound(rows, S.CRASH)
    rows[#rows + 1] = { "obj", name("obj", m[1]), m[2] - 42, 250, m[3] }
    rows[#rows + 1] = { "wait", 6 }
    if i >= 2 then
      rows[#rows + 1] = { "obj", name("obj", "HIT_BIG_YFIX"), ({ 136, 120, 152, 128, 144 })[i - 1], 60, 0 }
    end
  end
  add(rows, {
    { "wait", 6 },
    { "obj", name("obj", "HIT_BIG_YFIX"), 144, 60, 0 },
    { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 6, 3 },
    { "wait", 32 },
    { "bgp", 228 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

-- Phantom Force, on Fly's two turns (the engine plays the move with param
-- 1 on the first turn, 0 on the second, 2 when the second is cut short):
-- first the user fades into the dark and is gone in a puff of shadow;
-- then it strikes out of nowhere, dark slashes crossing on the foe, and
-- comes back.
A.PHANTOM_FORCE_CHARGE = function(name)
  local fade = name("bg", "FADE_MON_TO_BLACK_REPEATING")
  local rows = {
    { "setobjpal", name("ob", "GRAY"), name("custom", "SHADOW_BALL") },
    { "1gfx", name("gfx", "SMOKE") },
    { "bgeffect", fade, 0, 1, 64 },
  }
  sound(rows, S.SHADOW)
  add(rows, {
    { "wait", 24 },
    { "incbgeffect", fade },
    { "wait", 1 },
    { "bgeffect", name("bg", "HIDE_MON"), 0, 1, 0 },
    { "obj", name("obj", "SMOKE"), 44, 100, 0 },
    { "obj", name("obj", "SMOKE"), 52, 92, 0 },
    { "wait", 40 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

A.PHANTOM_FORCE_RETURN = function(name)
  return { { "bgeffect", name("bg", "SHOW_MON"), 0, 1, 0 }, { "wait", 32 }, { "ret" } }
end

A.PHANTOM_FORCE = function(name)
  local rows = {
    { "if_param_equal", 1, "cart:PHANTOM_FORCE_CHARGE" },
    { "if_param_equal", 2, "cart:PHANTOM_FORCE_RETURN" },
    { "setobjpal", name("ob", "GRAY"), name("custom", "SHADOW_BALL") },
    { "setobjpal", name("ob", "BLUE"), name("custom", "SHADOW_BALL") },
    { "2gfx", name("gfx", "CUT"), name("gfx", "HIT") },
    { "bgp", 27 },
    { "wait", 8 },
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 32, 2, 0 },
  }
  sound(rows, S.CUT)
  rows[#rows + 1] = { "obj", name("obj", "CUT_LONG_DOWN_LEFT"), 152, 40, 0 }
  rows[#rows + 1] = { "wait", 6 }
  sound(rows, S.CUT)
  rows[#rows + 1] = { "obj", name("obj", "CUT_LONG_DOWN_RIGHT"), 120, 40, 0 }
  rows[#rows + 1] = { "wait", 8 }
  sound(rows, S.HIT)
  add(rows, {
    { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 4, 2 },
    { "obj", name("obj", "HIT_BIG_YFIX"), 136, 52, 0 },
    { "wait", 24 },
    { "bgp", 228 },
    { "clearobjs" },
    { "bgeffect", name("bg", "SHOW_MON"), 0, 1, 0 },
    { "wait", 16 },
    { "ret" },
  })
  return rows
end

-- Foul Play: the screen goes dark (Crunch's dark) and stays so while
-- the user lunges and the blow
-- lands in a burst of dark pulses round the foe (Dark Pulse's pieces).
A.FOUL_PLAY = function(name)
  local rows = {
    { "setobjpal", name("ob", "YELLOW"), name("custom", "DARK_PULSE") },
    { "2gfx", name("gfx", "OBJECTS_2"), name("gfx", "HIT") },
    { "bgp", 27 },
    { "bgeffect", name("bg", "CYCLE_OBPALS_GRAY_AND_YELLOW"), 0, 2, 0 },
  }
  sound(rows, S.SHADOW)
  rows[#rows + 1] = { "wait", 20 }
  lunge(name, rows, nil)
  sound(rows, S.CRASH)
  add(rows, {
    { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 32, 2, 0 },
    { "obj", name("obj", "HIT_BIG_YFIX"), 136, 56, 0 },
  })
  local dirs = { "E", "SE", "S", "SW", "W", "NW", "N", "NE" }
  for i, d in ipairs(dirs) do
    rows[#rows + 1] = { "obj", name("obj", "DARK_PULSE_" .. d), 136, 56, (i - 1) * 8 }
  end
  sound(rows, S.BITE)
  add(rows, {
    { "wait", 40 },
    { "bgp", 228 },
    { "clearobjs" },
    { "ret" },
  })
  return rows
end

-- Triple Axel: the user spins on the spot (Rapid Spin's whirl) with ice
-- glittering round it, then three kicks land on the foe, each one harder:
-- a hit and a splash of ice, a bigger one, and a last big hit with the
-- screen shaking and flashing.
A.TRIPLE_AXEL = function(name)
  local ice, splash = name("obj", "ICE"), name("obj", "ICE_SPLASH")
  local rows = {
    { "setobjpal", name("ob", "BLUE"), name("custom", "ICE") },
    { "setobjpal", name("ob", "GRAY"), name("custom", "ICE") },
    { "3gfx", name("gfx", "WIND"), name("gfx", "HIT"), name("gfx", "ICE") },
    { "obp0", 228 },
  }
  sound(rows, S.SPEED)
  for i, at in ipairs({ { 40, 84 }, { 60, 100 }, { 32, 104 }, { 64, 82 }, { 48, 112 } }) do
    rows[#rows + 1] = { "obj", name("obj", "RAPID_SPIN"), 44, 112, 0 }
    rows[#rows + 1] = { "obj", ice, at[1], at[2], 0 }
    if i % 2 == 1 then sound(rows, S.ICE) end
    rows[#rows + 1] = { "wait", 4 }
  end
  -- The kicks and hits draw in shade 3 (black); 0x94 shows them in the
  -- ice palette's blue.
  add(rows, { { "wait", 12 }, { "clearobjs" }, { "obp0", 0x94 } })
  local kicks = {
    { 128, 64, "HIT_YFIX" },
    { 144, 48, "HIT_YFIX" },
    { 136, 56, "HIT_BIG_YFIX" },
  }
  for k, kick in ipairs(kicks) do
    rows[#rows + 1] = { "obj", name("obj", "KICK"), kick[1], kick[2], 0 }
    sound(rows, S.KICK)
    rows[#rows + 1] = { "wait", 6 }
    if k == 3 then
      add(rows, {
        { "bgeffect", name("bg", "SHAKE_SCREEN_X"), 32, 2, 0 },
        { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 4, 2 },
      })
      sound(rows, S.CRASH)
    end
    rows[#rows + 1] = { "obj", name("obj", kick[3]), kick[1], kick[2], 0 }
    for n = 1, k do
      rows[#rows + 1] = { "obj", splash, kick[1], kick[2], n % 2 == 1 and 40 or 156 }
    end
    sound(rows, S.ICE)
    rows[#rows + 1] = { "wait", k == 3 and 32 or 12 }
    if k < 3 then rows[#rows + 1] = { "clearobjs" } end
  end
  add(rows, { { "clearobjs" }, { "resetobp0" }, { "ret" } })
  return rows
end

return A
