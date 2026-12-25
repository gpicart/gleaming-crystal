-- Plays a move's animation from Polished's data when it is switched on and
-- ready (Polished's anims plan: docs/dev/polished-anims-plan.md).
--
-- The engine's BattleState builds one AnimRunner per animation from
-- `self.anims` (Crystal's battle_anims).  For a move switched on here, the
-- wrap on BattleState.startAnim hands that one runner Polished's dataset
-- (the cache's polished_battle_anims, PR 1) and Polished's sound ids, and
-- Runner.polish makes it play the way Polished's ROM does.  The view draws
-- its objects from a second BattleAnimView over Polished's sheets, with
-- Polished's object palettes and the custom ones `setobjpal` puts on them.
-- Every other animation is played as before.
--
-- A move is played from Polished's data only when (decision 3):
--   * it is in this PR's stage (Play.stage), and
--   * Ready.needs finds nothing missing, the view's side included.
-- tools/anim_fallback.lua prints the moves on the fallback and why.
--
-- An error inside a Polished animation ends that animation (logged once)
-- rather than the battle.
local here = (...):match("^(.-)[^%.]+$")
local Ready = require(here .. "Ready")
local Runner = require(here .. "Runner")
local Commands = require(here .. "Commands")

local Play = {}

-- The moves switched on, by stage of the plan: every move since PR 4 (PR 2
-- and 3 had only the moves of MoveAnims.ALIASES).
function Play.stage(move)
  return move ~= nil
end

-- Moves whose animation tools/anim_compare.lua found to differ from the
-- ROM, with what differs: decision 4 keeps them on their fallback.
-- (Astonish was here until Runner.overflowBattlerGfx: empty since.)
Play.DIFFERS = {}

-- Which entries of `map` (name -> script key) play from `data`, and why
-- each other one does not; `skip` answers a reason to hold a name back.
local function chooseFrom(data, map, skip)
  local playing, fallback, keys = {}, {}, {}
  local names = {}
  for name in pairs(map or {}) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local key = map[name]
    local why = skip(name)
    if not why then
      local needs = Ready.needs(data, key, { view = true })
      if #needs > 0 then why = "needs " .. table.concat(needs, ", ") end
    end
    if why then
      fallback[#fallback + 1] = { move = name, why = why }
    else
      playing[#playing + 1] = name
      keys[name] = key
    end
  end
  return playing, fallback, keys
end

-- Moves that play another move's Polished script instead of their own
-- (gpicart's playtest, 2026-11-18).  Polished's Bulldoze has no object at
-- all: the user's pic jitters a few pixels for a second, then the screen
-- shakes three pixels, so in play it reads as no animation.  It takes
-- Magnitude's (rocks thrown up while the screen shakes), as it had before
-- the cart played Polished's scripts (MoveAnims.ALIASES).
Play.BORROWED = { BULLDOZE = "MAGNITUDE" }

-- Moves that play a script the cart writes from Polished's own pieces
-- (gpicart's playtest, 2026-11-25).  Polished's Earth Power is three small
-- bursts of rocks and an ember at the foe's feet.  The cart's: the screen
-- rumbles as in Earthquake, then seven columns of lava (Hydro Pump's water
-- columns on the fire palette) burst up under the target, which ripples
-- as in Hydro Pump, with embers at their foot.  The rumble lasts to the
-- end, with a second quake sound halfway (gpicart: it read as a Fire move
-- once the shake stopped before the geysers).
-- Each entry answers the rows from `name(kind, constant)`, the dataset's
-- index of a constant; a name the dataset does not have leaves the move on
-- its own script.
local SHAKE_SCREEN_X, SOUND_QUAKE, SOUND_BURST = "SHAKE_SCREEN_X", { 1, 81 }, { 0, 92 }
-- Earthquake shakes 96 frames; this one through the geysers (127: in
-- Polished's ROM a longer one stopped no later).
local QUAKE_FRAMES = 127
-- Dazzling Gleam's sounds: SFX_MOONLIGHT, SFX_SHINE and SFX_FLASH (ROM ids).
local SOUND_MOONLIGHT, SOUND_SHINE, SOUND_FLASH = { 1, 176 }, { 1, 95 }, { 1, 170 }
-- Wave Crash's: Surf's wave, Waterfall's bubble and its splash (ROM ids).
local SOUND_SURF, SOUND_BUBBLE, SOUND_SPLASH = { 1, 84 }, { 1, 128 }, { 1, 82 }
Play.COMPOSED = {
  EARTH_POWER = function(name)
    local hydro, ember = name("obj", "HYDRO_PUMP"), name("obj", "EMBER")
    local rows = {
      -- The columns (OB BLUE) and the embers (OB RED) on Polished's fire palette.
      { "setobjpal", name("ob", "BLUE"), name("custom", "FIRE") },
      { "setobjpal", name("ob", "RED"), name("custom", "FIRE") },
      { "2gfx", name("gfx", "WATER"), name("gfx", "FIRE") },
      { "bgp", 27 },
      { "bgeffect", name("bg", SHAKE_SCREEN_X), QUAKE_FRAMES, 4, 16 },
      { "sound", SOUND_QUAKE[1], SOUND_QUAKE[2] },
      { "wait", 24 },
      -- Hydro Pump's ripple on the target.
      { "battlergfx_1row" },
      { "bgeffect", name("bg", "BATTLEROBJ_2ROW"), 0, 1, 0 },
      { "wait", 2 },
      { "bgeffect", name("bg", "NIGHT_SHADE"), 0, 0, 8 },
      { "sound", SOUND_BURST[1], SOUND_BURST[2] },
    }
    -- x of each column, whether an ember and a burst sound go with it, and
    -- whether the quake sound comes again.
    local columns = {
      { 132, 132 }, { 124 }, { 140, 140, true }, { 116, nil, false, true }, { 148, 120, true }, { 108 }, { 156 },
    }
    for i, c in ipairs(columns) do
      rows[#rows + 1] = { "obj", hydro, c[1], 72, 58 }
      if c[4] then rows[#rows + 1] = { "sound", SOUND_QUAKE[1], SOUND_QUAKE[2] } end
      if c[2] then rows[#rows + 1] = { "obj", ember, c[2], 68, 48 } end
      if c[3] then rows[#rows + 1] = { "sound", SOUND_BURST[1], SOUND_BURST[2] } end
      rows[#rows + 1] = { "wait", i == #columns and 32 or 8 }
    end
    -- Hydro Pump's ending: the ripple stops and the target's pic comes back.
    local tail = {
      { "incbgeffect", name("bg", "NIGHT_SHADE") },
      { "wait", 1 },
      { "bgeffect", name("bg", "SHOW_MON"), 0, 1, 0 },
      { "wait", 4 },
      { "incobj", 1 },
      { "wait", 1 },
      -- and the ground still shakes as it settles.
      { "bgeffect", name("bg", SHAKE_SCREEN_X), 24, 4, 16 },
      { "wait", 16 },
      { "ret" },
    }
    for _, row in ipairs(tail) do rows[#rows + 1] = row end
    return rows
  end,

  -- Polished's Earthquake only shakes the screen.  The cart's shakes harder
  -- and on both axes, and the ground bursts into rocks under both sides in
  -- turn (the positions are the screen's, so it reads the same whichever
  -- side uses it).
  EARTHQUAKE = function(name)
    local rock, shakeX, shakeY = name("obj", "ROCK_SMASH"), name("bg", SHAKE_SCREEN_X), name("bg", "SHAKE_SCREEN_Y")
    local rows = {
      { "1gfx", name("gfx", "ROCKS") },
      { "bgeffect", shakeX, QUAKE_FRAMES, 6, 16 },
      { "bgeffect", shakeY, QUAKE_FRAMES, 2, 32 },
    }
    -- The foe's feet, the player's, and back.
    local spots = { { 132, 72 }, { 56, 104 }, { 148, 72 }, { 40, 104 }, { 116, 72 } }
    for _, at in ipairs(spots) do
      rows[#rows + 1] = { "sound", SOUND_QUAKE[1], SOUND_QUAKE[2] }
      for _, param in ipairs({ 92, 232, 156, 80, 40, 208 }) do
        rows[#rows + 1] = { "obj", rock, at[1], at[2], param }
      end
      rows[#rows + 1] = { "wait", 24 }
      rows[#rows + 1] = { "clearobjs" }
    end
    rows[#rows + 1] = { "wait", 8 }
    rows[#rows + 1] = { "ret" }
    return rows
  end,

  -- Polished's Dazzling Gleam: a ring of sparkles around the user, then the
  -- screen turns pink with a hit and four glimmers on the foe; in play it
  -- read as flashes only (gpicart's playtest, 2026-11-25).  The cart's keeps
  -- the ring and the pink, and in between shoots a stream of sparkles from
  -- the user to the foe; on the hit a second ring bursts around the foe.
  DAZZLINGLEAM = function(name)
    local dazzle, sparkle, glimmer = name("obj", "DAZZLE"), name("obj", "PULSING_SPARKLE"), name("obj", "GLIMMER")
    local hues = name("bg", "ALTERNATE_HUES")
    local pink = name("custom", "VERY_BRIGHT_PINK")
    local rows = {
      { "3gfx", name("gfx", "HIT_2"), name("gfx", "SHINE"), name("gfx", "SPEED") },
      { "setobjpal", name("ob", "YELLOW"), name("custom", "TRI_COLOR") },
      { "setobjpal", name("ob", "GRAY"), name("custom", "TRI_COLOR") },
      { "sound", SOUND_MOONLIGHT[1], SOUND_MOONLIGHT[2] },
      { "bgeffect", name("bg", "CYCLE_OBPALS_GRAY_AND_YELLOW"), 0, 2, 0 },
      { "bgeffect", hues, 0, 2, 0 },
    }
    -- The ring around the user (Polished's own opening).
    for param = 0, 0x38, 8 do rows[#rows + 1] = { "obj", dazzle, 44, 88, param } end
    rows[#rows + 1] = { "wait", 40 }
    rows[#rows + 1] = { "clearobjs" }
    -- The stream: sparkles flying to the foe (param 4: their speed).
    for i, y in ipairs({ 88, 80, 96, 84, 92, 76, 100, 88 }) do
      if i % 2 == 1 then rows[#rows + 1] = { "sound", SOUND_SHINE[1], SOUND_SHINE[2] } end
      rows[#rows + 1] = { "obj", sparkle, 56, y, 4 }
      rows[#rows + 1] = { "wait", 4 }
    end
    rows[#rows + 1] = { "wait", 12 }
    -- The hit: every BG palette pink (pics, HUD, text box), as Polished's.
    for slot = 0, 7 do rows[#rows + 1] = { "setbgpal", slot, pink } end
    local hit = {
      { "incbgeffect", hues },
      { "sound", SOUND_FLASH[1], SOUND_FLASH[2] },
      { "bgeffect", name("bg", "FLASH_INVERTED"), 0, 6, 0x20 },
      { "obj", name("obj", "HIT_BIG_YFIX"), 136, 56, 0 },
      { "wait", 4 },
      { "bgeffect", name("bg", "CYCLE_MON_LIGHT_DARK_REPEATING"), 0, 1, 0x20 },
    }
    for _, row in ipairs(hit) do rows[#rows + 1] = row end
    -- The ring again, around the foe, and glimmers over it.
    for param = 0, 0x38, 8 do rows[#rows + 1] = { "obj", dazzle, 132, 52, param } end
    rows[#rows + 1] = { "wait", 6 }
    for _, at in ipairs({ { 112, 32 }, { 156, 64 }, { 120, 72 } }) do
      rows[#rows + 1] = { "obj", glimmer, at[1], at[2], 0 }
      rows[#rows + 1] = { "wait", 6 }
    end
    rows[#rows + 1] = { "wait", 30 }
    rows[#rows + 1] = { "ret" }
    return rows
  end,

  -- Wave Crash, the cart's own move (NewMoves.lua), from the pieces of
  -- Surf, Waterfall and Flare Blitz: the user glows while bubbles rise all
  -- around it and Surf's wave rolls in under it, then it charges (Flare
  -- Blitz's lunge) and the hit bursts into a column of splashes on the foe
  -- (Waterfall's ending, wider) while the screen shakes.
  WAVE_CRASH = function(name)
    local bubble, splash, hit = name("obj", "RISING_BUBBLE"), name("obj", "BUBBLE_SPLASH"), name("obj", "HIT_YFIX")
    local cycle = name("bg", "CYCLE_MON_LIGHT_DARK_REPEATING")
    local rows = {
      -- Waterfall's colours: the hit on the water palette, the bubbles on the bubble one.
      { "setobjpal", name("ob", "GRAY"), name("custom", "WATER") },
      { "setobjpal", name("ob", "BLUE"), name("custom", "BUBBLE") },
      { "2gfx", name("gfx", "HIT"), name("gfx", "BUBBLE") },
      { "battlergfx_2row" },
      { "bgeffect", cycle, 0, 1, 32 },
      { "sound", SOUND_SURF[1], SOUND_SURF[2] },
    }
    -- The bubbles: three rings rising around the user.
    for loop = 1, 3 do
      for i, x in ipairs({ 40, 64, 24, 52, 72, 32 }) do
        if i % 3 == 1 then rows[#rows + 1] = { "sound", SOUND_BUBBLE[1], SOUND_BUBBLE[2] } end
        rows[#rows + 1] = { "obj", bubble, x + (loop - 2) * 4, 108, 0 }
        rows[#rows + 1] = { "wait", 3 }
      end
    end
    local charge = {
      { "wait", 12 },
      { "incbgeffect", cycle },
      { "wait", 1 },
      { "clearobjs" },
      -- Flare Blitz's lunge.
      { "bgeffect", name("bg", "BATTLEROBJ_1ROW"), 0, 0, 0 },
      { "bgeffect", name("bg", "TACKLE"), 0, 1, 0 },
      { "wait", 8 },
      { "bgeffect", name("bg", "SHOW_MON"), 0, 0, 0 },
      { "wait", 1 },
      { "bgeffect", name("bg", SHAKE_SCREEN_X), 48, 3, 0 },
      { "sound", SOUND_SPLASH[1], SOUND_SPLASH[2] },
    }
    for _, row in ipairs(charge) do rows[#rows + 1] = row end
    -- The crash: a column of hits with splashes both ways, bottom to top.
    for i, y in ipairs({ 72, 64, 56, 48, 40, 32 }) do
      rows[#rows + 1] = { "obj", hit, 136, y, 0 }
      for _, param in ipairs({ 208, 80, 176, 112 }) do rows[#rows + 1] = { "obj", splash, 140, y, param } end
      if i == 3 then rows[#rows + 1] = { "sound", SOUND_SURF[1], SOUND_SURF[2] } end
      rows[#rows + 1] = { "wait", 3 }
    end
    rows[#rows + 1] = { "wait", 24 }
    rows[#rows + 1] = { "clearobjs" }
    rows[#rows + 1] = { "ret" }
    return rows
  end,
}

-- The cart's other moves (NewMoves.lua): Liquidation, Lava Plume, Mud
-- Shot, Poison Fang, Discharge, Leaf Blade and Shadow Sneak.
for move, build in pairs(require(here .. "NewMoveAnims")) do Play.COMPOSED[move] = build end

-- The orders a composed script's names are looked up in, with the prefix
-- the dataset spells them with.
local ORDERS = {
  obj = { "battleAnimObjectOrder", "BATTLE_ANIM_OBJ_" },
  bg = { "battleBgEffectOrder", "BATTLE_BG_EFFECT_" },
  gfx = { "battleAnimGfxOrder", "BATTLE_ANIM_GFX_" },
  ob = { "battleAnimObPaletteOrder", "PAL_BATTLE_OB_" },
  custom = { "battleAnimCustomPaletteOrder", "PAL_BTLCUSTOM_" },
}

-- The pool key of a composed script, and of its version for a battle the
-- voxel mod stages in 3D: the same rows without `bgp`.  On the 3D field the
-- cart turns Earth Power's dark background (bgp 27, an inversion) into an
-- inversion of the whole 3D picture, cards included (compat/VoxelScreenFx),
-- so the lava came out cyan; there the field stays as it is.
function Play.composedKey(move) return "cart:" .. move end
function Play.composedKey3d(move) return "cart:" .. move .. ":3d" end

-- The key to play for `key` in `battle`: a composed script's 3D version
-- when the battle is staged in 3D.
function Play.stagedKey(battle, key)
  local move = type(key) == "string" and key:match("^cart:([%w_]+)$")
  if not move then return key end
  local ok, mode = pcall(function() return battle.bgMode and battle:bgMode() end)
  local key3d = Play.composedKey3d(move)
  if ok and mode == "voxel" and Play.data and Play.data.scripts and Play.data.scripts[key3d] then
    return key3d
  end
  return key
end

-- Puts each composed script into `data.scripts` under Play.composedKey
-- (once); a script naming something the dataset lacks is left out.
function Play.compose(data)
  local constants = data and data.constants
  local scripts = data and data.scripts
  if not (constants and scripts) then return end
  local index = {}
  local function name(kind, constant)
    local order = ORDERS[kind]
    local cache = index[kind]
    if not cache then
      cache = {}
      for i, n in ipairs(constants[order[1]] or {}) do cache[n] = i - 1 end
      index[kind] = cache
    end
    local at = cache[order[2] .. constant]
    if at == nil then error("no " .. order[2] .. constant, 0) end
    return at
  end
  for move, build in pairs(Play.COMPOSED) do
    local key = Play.composedKey(move)
    if not scripts[key] then
      local ok, rows = pcall(build, name)
      if ok then
        scripts[key] = rows
        local flat = {}
        for _, row in ipairs(rows) do
          if row[1] ~= "bgp" then flat[#flat + 1] = row end
        end
        scripts[Play.composedKey3d(move)] = flat
      end
    end
  end
end

-- `data.moves` with the borrowed and composed scripts in place.
function Play.moveScripts(data)
  local moves = data and data.moves
  if not moves then return nil end
  Play.compose(data)
  local map = {}
  for move, key in pairs(moves) do
    local from = Play.BORROWED[move]
    local composed = Play.COMPOSED[move] and Play.composedKey(move)
    if composed and not data.scripts[composed] then composed = nil end
    map[move] = composed or (from and moves[from]) or key
  end
  -- The cart's own moves (NewMoves.lua) have no ROM script: only their
  -- composed one.
  for move in pairs(Play.COMPOSED) do
    local composed = Play.composedKey(move)
    if map[move] == nil and data.scripts[composed] then map[move] = composed end
  end
  return map
end

-- Which moves play from `data`, and why each other one does not.
-- Answers the sorted list of moves played, the sorted list of
-- { move, why } on the fallback, and move -> script key for the played.
function Play.choose(data)
  return chooseFrom(data, Play.moveScripts(data), function(move)
    if not Play.stage(move) then return "not switched on yet (a later PR of the plan)" end
    return Play.DIFFERS[move]
  end)
end

-- The animations that are not moves, held back with the reason (none
-- since the ball throw, PR 5).
Play.IDS_LATER = {}

-- The same for the `ANIM_*` ids (the shared animations: the damage shake,
-- status, weather, the send-out, the stat changes).  An id the engine asks
-- for that Polished has no script for (ANIM_WOBBLE, ANIM_IN_NIGHTMARE, ...)
-- is not in `data.ids` and keeps Crystal's.
function Play.chooseIds(data)
  return chooseFrom(data, data and data.ids, function(id)
    return Play.IDS_LATER[id] or Play.DIFFERS[id]
  end)
end

-- The colours of an object palette in a Polished animation: the thrown
-- ball's (Play.ballThrow), else the custom palette `setobjpal` put on the
-- slot, else Polished's own block
-- (BattleObjectPals) for GRAY to BROWN, else the engine's answer (the
-- battlers' own colours).
function Play.objPalette(view, name, battle)
  local data = Play.data or {}
  local runner = view.runner
  local ball = runner and runner.cartBallColors and runner.cartBallColors[name]
  if ball then return ball end
  local custom = runner and runner.obPals and runner.obPals[name]
  local colors = custom and data.customPalettes and data.customPalettes[custom]
  if colors then return colors end
  colors = data.obPalettes and data.obPalettes[name]
  if colors then return colors end
  return view.engineObjPalette(view, name, battle)
end

local function say(fmt, ...)
  if Play.log then Play.log.say(fmt, ...) end
end

-- One line per kind of failure, not one per frame.
local said = {}
local function sayOnce(what, err)
  local line = what .. ": " .. tostring(err)
  if said[line] then return end
  said[line] = true
  say("polished anims: %s", line)
end

-- The runner as the view should draw it: the view draws the OAM in order,
-- each sprite over the last, while the Game Boy shows the sprite with the
-- LOWER OAM index in front.  The ball throw is where it shows (the ball
-- over its white half, PR 5): the OAM is handed over last to first.
function Play.inPriority(runner)
  local oam = runner:oam() or {}
  local reversed = {}
  for i = #oam, 1, -1 do reversed[#reversed + 1] = oam[i] end
  return setmetatable({ oam = function() return reversed end }, { __index = runner })
end

-- Every animation's objects in that priority, Crystal's included: a wrap
-- on BattleAnimView.drawObjects, installed at load (row AnimPriority).
function Play.applyPriority(Patch)
  local BattleAnimView = require("src.ui.gen2.BattleAnimView")
  if BattleAnimView.cartPriority then return end
  BattleAnimView.cartPriority = true
  local drawObjects = Patch.original(BattleAnimView, "drawObjects")
  Patch.wrap(BattleAnimView, "drawObjects", function(self, runner, battle, ...)
    if not runner then return drawObjects(self, runner, battle, ...) end
    return drawObjects(self, Play.inPriority(runner), battle, ...)
  end)
end

-- Gives the battle's view a second view over Polished's sheets, used for a
-- runner Play started.
function Play.attachView(state, BattleAnimView, Patch)
  local view = state.animView
  if not view or rawget(view, "cartPolishedView") then return end
  local polishedView = BattleAnimView.new(Play.data, state.palettes)
  polishedView.engineObjPalette = BattleAnimView.objPalette
  polishedView.objPalette = Play.objPalette
  view.cartPolishedView = polishedView
  local draw = Patch.original(view, "drawObjects")
  Patch.add(view, "drawObjects", function(self, runner, battle)
    if not (runner and runner.cartPolished) then return draw(self, runner, battle) end
    polishedView.runner = runner
    local G = love.graphics
    local shader = G.getShader and G.getShader() or nil
    local ok, err = pcall(polishedView.drawObjects, polishedView, runner, battle)
    if not ok then
      if G.setShader then G.setShader(shader) end
      sayOnce("drawing " .. tostring(runner.animId), err)
    end
  end)
end

-- What the runner Play started needs on top of what startAnim gave it.
function Play.polish(runner, crystalConstants)
  Runner.polish(runner, crystalConstants and crystalConstants.battleAnimFramesetOrder)
  runner.cartPolished = true
  if Play.sfxOrder then runner.sfxOrder = Play.sfxOrder end
  local step = runner.step
  runner.step = function(self, ...)
    local ok, more = pcall(step, self, ...)
    if ok then return more end
    sayOnce("playing " .. tostring(self.animId), more)
    self.stopped = true
    return false
  end
  return runner
end

-- A Polished animation's tint of a battler's pic (runner.picTint, set by
-- setbgpal and setobjpal on the pics' palettes): drawPic asks
-- cachedMonColors for the pic's colours, which answer the custom palette
-- while that side is tinted.  Installed after the cart's other wraps of
-- cachedMonColors (VaryColors, Forms), so the tint is what is drawn.
function Play.tintFor(state, back)
  local anim = state.anim
  local tint = anim and anim.cartPolished and anim.picTint and anim.picTint[back and "player" or "enemy"]
  local data = Play.data
  return tint and data and data.customPalettes and data.customPalettes[tint] or nil
end

-- The whole background on one custom palette (Dazzling Gleam: setbgpal on
-- all eight BG palettes, the pics, the HUD and the text box): its colours
-- while every slot 0 to 7 holds the same custom palette, else nil.
function Play.wholeBgTint(runner)
  local pals = runner and runner.cartPolished and runner.bgPals
  local name = pals and pals[0]
  if not name then return nil end
  for slot = 1, 7 do
    if pals[slot] ~= name then return nil end
  end
  local data = Play.data
  return data and data.customPalettes and data.customPalettes[name] or nil
end

-- Runs `body` with every BG palette drawn as `colors`: GbcPalette.resolve
-- answers its custom ramp for every palette, which is what loading the same
-- palette into all eight BG slots does on the ROM.  Only in the GBC colours
-- (a DMG or a custom COLOR mode keeps its own ramp).
function Play.withBgRamp(colors, body, ...)
  local GbcPalette = require("src.render.GbcPalette")
  if not colors or GbcPalette.customRamp ~= nil or GbcPalette.mode ~= "gbc" then return body(...) end
  GbcPalette.customRamp = colors
  local ok, a, b = pcall(body, ...)
  GbcPalette.customRamp = nil
  if not ok then error(a, 0) end
  return a, b
end

function Play.applyTint(Patch)
  local BattleState = require("src.ui.gen2.BattleState")
  if BattleState.cartPolishedTint then return end
  BattleState.cartPolishedTint = true
  -- The whole-background tint: the panel (BattleAnimView.present) and the
  -- pics lifted over it (drawLiftedRows), never the objects.
  local BattleAnimView = require("src.ui.gen2.BattleAnimView")
  local present = Patch.original(BattleAnimView, "present")
  Patch.wrap(BattleAnimView, "present", function(self, runner, ...)
    return Play.withBgRamp(Play.wholeBgTint(runner), present, self, runner, ...)
  end)
  local lifted = Patch.original(BattleState, "drawLiftedRows")
  Patch.wrap(BattleState, "drawLiftedRows", function(self, ...)
    return Play.withBgRamp(Play.wholeBgTint(self.anim), lifted, self, ...)
  end)
  local drawPic = Patch.original(BattleState, "drawPic")
  Patch.wrap(BattleState, "drawPic", function(self, mon, back, ...)
    local tint = Play.tintFor(self, back)
    if not tint then return drawPic(self, mon, back, ...) end
    local before = self.cartPicTint
    self.cartPicTint = tint
    local ok, a, b = pcall(drawPic, self, mon, back, ...)
    self.cartPicTint = before
    if not ok then error(a, 0) end
    return a, b
  end)
  local cached = Patch.original(BattleState, "cachedMonColors")
  Patch.wrap(BattleState, "cachedMonColors", function(self, ...)
    if self.cartPicTint then return self.cartPicTint end
    return cached(self, ...)
  end)
end

-- The script key Polished's data has for `move`, when it is played.
function Play.keyFor(move)
  return move ~= nil and Play.keys and Play.keys[move] or nil
end

-- The same for an `ANIM_*` id.
function Play.keyForId(id)
  return id ~= nil and Play.idKeys and Play.idKeys[id] or nil
end

-- The script key for one start of BattleState.startAnim: a move's when the
-- start is a move's, else the id's.
function Play.keyForStart(startOpts)
  if not startOpts then return nil end
  if startOpts.isMove then return Play.keyFor(startOpts.animId) end
  return Play.keyForId(startOpts.animId)
end

-- Polished's stat change animation (engine/battle/stats.asm
-- PlayStatChangeAnim): before the "rose"/"fell" line of every stat change,
-- ANIM_STAT_UP or ANIM_STAT_DOWN on the side whose stat changed, with
-- wBattleAnimParam the stat and wChangedStat's high nybble the stages
-- changed minus one (the stat's count of loops).  Crystal has no such
-- animation; its stat-lowering moves play ANIM_ENEMY_STAT_DOWN or
-- ANIM_WOBBLE after the move, which Polished replaced with this.
Play.STAT_INDEX = {
  attack = 0, defense = 1, speed = 2, specialAttack = 3, specialDefense = 4, accuracy = 5, evasion = 6,
}

function Play.changedStat(stat, stages)
  local count = math.min(math.abs(stages or 1), 16)
  if count < 1 then count = 1 end
  return (count - 1) * 16 + (Play.STAT_INDEX[stat] or 0)
end

-- Whether Polished's stat animations take the place of Crystal's after-anim.
function Play.statAnimsOn()
  return Play.keyForId("ANIM_STAT_UP") ~= nil and Play.keyForId("ANIM_STAT_DOWN") ~= nil
end

-- Starts the animation for one "stage" event; answers whether it started.
function Play.startStatAnim(state, event)
  if not (event and event.side and event.stages and event.stages ~= 0) then return false end
  if Play.STAT_INDEX[event.stat] == nil or not Play.statAnimsOn() then return false end
  -- CheckBattleEffects: none with BATTLE SCENE off.
  local options = state.game and state.game.options
  if options and options.battleScene == false then return false end
  local id = event.stages > 0 and "ANIM_STAT_UP" or "ANIM_STAT_DOWN"
  local started = state:startAnim(nil, {
    turn = state:turnFor(event.side), animId = id, param = Play.STAT_INDEX[event.stat],
  })
  if started and state.anim then state.anim.changedStat = Play.changedStat(event.stat, event.stages) end
  return started and true or false
end

-- The queue: a "stage" event at its head waits for its animation first, as
-- the faint slide puts its event back (the line goes up once the animation
-- is done).  Not while a send-out is due or another animation runs.
function Play.applyStatAnims(Patch)
  local BattleState = require("src.ui.gen2.BattleState")
  if BattleState.cartPolishedStats then return end
  BattleState.cartPolishedStats = true
  local advanceQueue = Patch.original(BattleState, "advanceQueue")
  Patch.wrap(BattleState, "advanceQueue", function(self, ...)
    local event = self.queue and self.queue[1]
    if event and event.kind == "stage" and not event.cartStatAnim and not self.pendingSendOut and not self.anim then
      event.cartStatAnim = true
      if Play.startStatAnim(self, event) then
        self.messagePages, self.messageCarry, self.messageDone = nil, nil, nil
        return
      end
    end
    return advanceQueue(self, ...)
  end)
  local afterAnimFor = Patch.original(BattleState, "afterAnimFor")
  Patch.wrap(BattleState, "afterAnimFor", function(self, side, kind)
    if kind == "statdown" and Play.statAnimsOn() then return nil end
    return afterAnimFor(self, side, kind)
  end)
end

-- The ball throw (PR 5).  Polished draws the thrown ball from the ball's
-- own sheet (AnimBallObjGFX, gfx/battle_balls/*.png, which the import
-- already writes) in place of ANIM_GFX_POKE_BALL, and loads the ball's two
-- item colours into PAL_BATTLE_OB_RED and white into PAL_BATTLE_OB_GREEN
-- (LoadBattleAnimGFX's .GetBall, engine/battle_anims/helpers.asm).  Its
-- script tests wBattleAnimParam for -1 (a trainer blocked the ball) and
-- MASTER_BALL (4): the engine passes Crystal's ball index, 0 for blocked.
Play.MASTER_BALL, Play.BLOCKED = 4, 0xff

function Play.ballSheet(itemId)
  local name = (itemId and itemId ~= "NO_ITEM") and itemId:lower() or "park_ball"
  if not name:find("_ball$") then name = "poke_ball" end
  return "assets/generated/gfx/battle_balls/" .. name .. ".png"
end

-- The 4 colours of RED and GREEN for a throw of `itemId`.
function Play.ballColors(itemId, itemColors, obPalettes)
  local pair = itemColors and (itemColors[itemId] or (itemId == "PARK_BALL" and itemColors.NO_ITEM)
    or itemColors.POKE_BALL)
  local red = obPalettes and obPalettes.PAL_BATTLE_OB_RED
  local green = obPalettes and obPalettes.PAL_BATTLE_OB_GREEN
  if not (pair and red and green) then return nil end
  local white = { 255, 255, 255 }
  return {
    PAL_BATTLE_OB_RED = { red[1], pair[1], pair[2], red[4] },
    PAL_BATTLE_OB_GREEN = { green[1], white, green[3], green[4] },
  }
end

-- The param Polished's script reads for the engine's `param`.
function Play.ballParam(param, itemId)
  if param == 0 then return Play.BLOCKED end
  if itemId == "MASTER_BALL" then return Play.MASTER_BALL end
  return 1
end

-- Readies Polished's data and the runner for one throw.
function Play.ballThrow(state, runner, itemId)
  local data = Play.data
  local sheet = data and data.gfx and data.gfx.BATTLE_ANIM_GFX_POKE_BALL_BG
  if sheet then
    data.gfx.BATTLE_ANIM_GFX_POKE_BALL = { image = (Play.root or "") .. Play.ballSheet(itemId), tiles = 10, wide = 2 }
  end
  runner.env.ballPalette = "PAL_BATTLE_OB_RED"
  runner.cartBallColors = Play.ballColors(itemId, Play.itemColors, data and data.obPalettes)
  runner.hooks = runner.hooks or {}
  runner.hooks.criticalCapture = function()
    local throw = state.battle and state.battle.cartBallThrow
    return throw and throw.critical or false
  end
  local throw = state.battle and state.battle.cartBallThrow
  if throw and throw.critical then Play.criticalStars(runner) end
end

-- The critical capture's stars (Gleaming, not the ROM's).  Polished marks
-- a critical capture only by its sound (Sfx_CriticalCapture, the
-- critical branch of BattleAnim_ThrowPokeBall) and the one sideways shake;
-- here four little stars also fly out of the ball the moment its halves
-- shut over the mon.  They are the Master Ball sparkle's object (its
-- sheet, frameset and palette) run by Functions' CART_FUNC_STAR_BURST,
-- which moves them out instead of in.  The runner reads a patched copy of
-- two of the script's blocks: the critical arm also loads
-- BATTLE_ANIM_GFX_SPEED (the sparkle's sheet, the Master Ball arm's
-- fourth gfx) and jumps to a copy of the common tail with the stars on
-- the click of the halves shutting (the `sound` after their `incobj`).  Only this runner sees the copies.
Play.CRITICAL_VAR = 16               -- BattleAnim_ThrowPokeBall's `jumpvar $10, .CriticalSFX`
Play.CRITICAL_TAIL = "cart:critical" -- the copy of the common tail
Play.STAR_OBJECT = "CART_CRITICAL_STAR"
Play.STAR_ROWS = {
  { "obj", Play.STAR_OBJECT, 136, 60, 0 },
  { "obj", Play.STAR_OBJECT, 136, 60, 2 },
  { "obj", Play.STAR_OBJECT, 136, 60, 4 },
  { "obj", Play.STAR_OBJECT, 136, 60, 6 },
}

-- The star's object: the sparkle's, with the burst function.
function Play.starObject(objects)
  if not objects then return nil end
  if objects[Play.STAR_OBJECT] then return objects[Play.STAR_OBJECT] end
  local sparkle = objects.BATTLE_ANIM_OBJ_MASTER_BALL_SPARKLE
  if type(sparkle) ~= "table" then return nil end
  local star = {}
  for k, v in pairs(sparkle) do star[k] = v end
  star.func = "CART_FUNC_STAR_BURST"
  objects[Play.STAR_OBJECT] = star
  return star
end

-- The critical arm's key, off the throw's own rows: its address moves with
-- each version of the ROM.
function Play.criticalArm(rows)
  for _, row in ipairs(rows or {}) do
    if row[1] == "if_var_equal" and row[2] == Play.CRITICAL_VAR then return row[3] end
  end
  return nil
end

-- The two patched blocks out of the script data, or nil when the data is
-- not the shape the patch expects (it then plays the ROM's throw).
function Play.criticalBlocks(scripts, constants, armKey)
  local arm = scripts and armKey and scripts[armKey]
  if type(arm) ~= "table" then return nil end
  local last = arm[#arm]
  local tailKey = last and last[1] == "jump" and last[2]
  local tail = tailKey and scripts[tailKey]
  if type(tail) ~= "table" then return nil end
  -- The halves close: the first `incobj 3` / `incobj 4` pair of the tail
  -- starts them, and the `sound` after it (the click) is when they meet.
  local at
  for i, row in ipairs(tail) do
    if not at and row[1] == "incobj" and row[2] == 4 and tail[i - 1] and tail[i - 1][1] == "incobj" then
      at = -1
    elseif at == -1 and row[1] == "sound" then
      at = i break
    end
  end
  if at == -1 then at = nil end
  if not at then return nil end
  local speed
  for i, n in ipairs(constants and constants.battleAnimGfxOrder or {}) do
    if n == "BATTLE_ANIM_GFX_SPEED" then speed = i - 1 break end
  end
  if not speed then return nil end
  local newTail = {}
  for i, row in ipairs(tail) do
    newTail[#newTail + 1] = row
    if i == at then
      for _, star in ipairs(Play.STAR_ROWS) do newTail[#newTail + 1] = star end
    end
  end
  local newArm = {}
  for i = 1, #arm - 1 do newArm[i] = arm[i] end
  newArm[#newArm + 1] = { "jump", Play.CRITICAL_TAIL }
  return newArm, newTail, speed
end

-- Points `runner` at the patched blocks for this throw.
function Play.criticalStars(runner)
  local data = runner.data
  local throw = data and data.scripts and data.scripts[runner.address and runner.address.key or ""]
  local armKey = Play.criticalArm(throw)
  local arm, tail, speed = Play.criticalBlocks(data and data.scripts, runner.constants, armKey)
  if not (arm and Play.starObject(data.objects)) then return false end
  -- The throw's `3gfx` row (the entry script's, before the critical
  -- test), with the sparkle's sheet added as the fourth.
  local gfx
  for _, row in ipairs(throw) do
    if row[1] == "3gfx" then gfx = { "4gfx", row[2], row[3], row[4], speed } break end
  end
  if not gfx then return false end
  table.insert(arm, 1, gfx)
  local rows = runner.scriptRows
  runner.scriptRows = function(self, key)
    if key == armKey then return arm end
    if key == Play.CRITICAL_TAIL then return tail end
    return rows(self, key)
  end
  runner.cartCriticalStars = true
  return true
end

-- Installs it.  `data` is the cache's polished_battle_anims (its image
-- paths already on the cart's root), `sfxOrder` Polished's effect order.
-- Answers the number of moves played from Polished's data.
function Play.apply(opts)
  local AnimRunner = require("src.battle.gen2.AnimRunner")
  local BattleState = require("src.ui.gen2.BattleState")
  local BattleAnimView = require("src.ui.gen2.BattleAnimView")
  local Patch = opts.Patch
  Play.log = opts.Log
  Play.data = opts.data
  Play.sfxOrder = opts.sfxOrder
  Play.root = opts.root
  Play.itemColors = opts.itemColors
  Commands.install(AnimRunner, Patch)
  local playing, fallback, keys = Play.choose(Play.data)
  Play.keys = keys
  local _, _, idKeys = Play.chooseIds(Play.data)
  Play.idKeys = idKeys
  Play.applyStatAnims(Patch)
  require(here:match("^(.-)anims%.$") .. "StatusAnims").patchState(BattleState, Patch)
  if BattleState.cartPolishedAnims then return #playing, #fallback end
  BattleState.cartPolishedAnims = true

  -- The ball being thrown, which startAnim is not told.
  local startBallAnim = Patch.original(BattleState, "startBallAnim")
  Patch.wrap(BattleState, "startBallAnim", function(self, param, itemId, ...)
    self.cartBallItem = itemId
    local ok, a = pcall(startBallAnim, self, param, itemId, ...)
    self.cartBallItem = nil
    if not ok then error(a, 0) end
    return a
  end)

  local startAnim = Patch.original(BattleState, "startAnim")
  Patch.wrap(BattleState, "startAnim", function(self, key, startOpts)
    local polishedKey = Play.keyForStart(startOpts)
    if not polishedKey then return startAnim(self, key, startOpts) end
    polishedKey = Play.stagedKey(self, polishedKey)
    local anims, constants = self.anims, self.animConstants
    local throw = startOpts.animId == "ANIM_THROW_POKE_BALL"
    local engineParam = startOpts.param
    if throw then startOpts.param = Play.ballParam(engineParam, self.cartBallItem) end
    self.anims, self.animConstants = Play.data, Play.data.constants
    local ok, started = pcall(startAnim, self, polishedKey, startOpts)
    startOpts.param = engineParam
    self.anims, self.animConstants = anims, constants
    if not ok then error(started, 0) end
    if started and self.anim then
      Play.polish(self.anim, constants)
      if throw then Play.ballThrow(self, self.anim, self.cartBallItem) end
      Play.attachView(self, BattleAnimView, Patch)
    end
    return started
  end)
  return #playing, #fallback
end

return Play
