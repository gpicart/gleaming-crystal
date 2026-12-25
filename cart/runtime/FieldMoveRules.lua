-- Polished's field moves.
--
-- The engine has every field move (src/world/gen2/FieldMoves.lua and
-- World:useFieldMove), from the menu and from the map, by Crystal's rules.
-- Polished changes who may use one on the map, two badge gates, the party
-- menu's rows, the steps, and the questions:
--
--   * CheckPartyMove (engine/events/overworld.asm): a non-egg mon that knows
--     the move, else, when the player has the move's TM or HM, the first
--     non-egg mon whose species can learn it (CanLearnTMHMMove).  Every map
--     arm asks it: TrySurfOW, TryStrengthOW, TryWaterfallOW, TryWhirlpoolOW,
--     TryHeadbuttOW (no TM: -1, so only a mon that knows it, or the cart's
--     Tree Mallet), HasRockSmash,
--     HasCutAvailable, TryFlashOW and the Pokegear's Fly.  The engine asks
--     all of them through `fieldmove.eligibility`, so one wrap covers them.
--   * The badges (each CheckBadge / CheckEngineFlag site): Cut the Hive
--     Badge, Surf the Fog Badge, Fly the Storm Badge, Strength the Plain
--     Badge, Whirlpool the Glacier Badge, Waterfall the Rising Badge.  Flash
--     needs none (Crystal's needed the Zephyr Badge) and Rock Smash none.
--   * The party menu (GetMonSubmenuItems, data/mon_menu.asm): a mon's field
--     moves are the ones it KNOWS, in its move slots' order, out of
--     MonMenuOptions' twelve (Cut, Fly, Surf, Strength, Flash, Waterfall,
--     Whirlpool, Dig, Teleport, Fresh Snack, Headbutt, Rock Smash).  A mon
--     that could learn an HM does not get its row: the HM-in-the-bag rule is
--     the map's only.  The engine lists Crystal's fourteen in a fixed order.
--   * The steps (.TranslateIntoMovement, engine/overworld/player_movement.asm):
--     walking 16 frames a tile, running (B held on foot, the B button
--     inverted by the Running Shoes option, off on a new game) 8, the
--     Bicycle 4 (walking speed off the downhill direction of a downhill
--     slope), surfing STEP_FAST, 8.  Measured on the ROM in PyBoy: 16, 8, 4
--     and 8.  The engine's are Crystal's: 16, the Bicycle 8, surfing 16.
--   * The questions: once Surf, Cut, Rock Smash, Headbutt, Whirlpool or
--     Waterfall has been used on a map, the next use on that map skips its
--     "Want to ...?" (ENGINE_AUTOSURF_ACTIVE and friends, in wOWState, which
--     ResetOWMapState clears on every new map).
--   * TryFlashOW (TryTileCollisionEvent, after TrySurfOW): A pressed at
--     anything on a dark map (DARKNESS_PALSET, Flash not used yet) with a
--     mon CheckPartyMove finds for Flash asks "It's pitch black. Want to use
--     Flash?" and YES runs Script_UseFlash.  No badge.  The engine has Flash
--     only from the menu; the cart adds the arm behind TrySurfOW.
--   * Whirlpool: Polished does not take the whirlpool away.
--     WhirlpoolBlockPointers (data/collision/field_move_blocks.asm) maps each
--     whirlpool block to itself, and Script_UsedWhirlpool, after its line,
--     plays SFX_OW_WHIRLPOOL and moves the player two slow steps through it
--     (Script_AutoWhirlpool), every time: the whirlpool is still there on the
--     way back.  Its blocks are Polished's ($07 in the traditional and the
--     overcast Johto tilesets, $83 in the modern one), so the engine's table
--     (Crystal's TILESET_JOHTO $07) never matched them and every whirlpool
--     said "It's a vicious whirlpool!".  Once used on a map, the next one
--     crosses with no question and no line (Script_AskWhirlpoolOW's
--     ENGINE_AUTOWHIRLPOOL_ACTIVE arm jumps straight to the crossing).
--   * The lines: the engine's are Crystal's (data/text/common_*.asm, in
--     capitals); Polished's are the same labels in mixed case, Rock Smash's
--     is Brick Break's (ROCK_SMASH is named "Brick Break"), and the boulder's
--     reads "A Pokémon".  gen1recomp v0.4.7 prints each line from the
--     ROM's text by the same label (FieldMoves.TEXT), and the cart's routing
--     already merges Polished's rom_text.lua over Crystal's, so the lines
--     are Polished's with no override.  TEXT below names them for the log
--     and the unit test.  (v0.4.2 printed Strings literals the cart
--     overrode one by one; phase 35, PR 3.)
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local FieldMoveRules = {}
local OPTIONS = (... or "cart.runtime.FieldMoveRules"):gsub("FieldMoveRules$", "Options")

-- The labels of the lines the engine prints (FieldMoves.TEXT and the
-- flash arm below), each Polished's by the same name.
FieldMoveRules.TEXT = {
  "_BadgeRequiredText", "_UseCutText", "_CutNothingText", "_AskCutText",
  "_CanCutText", "_BlindingFlashText", "_AskFlashText", "_UsedSurfText",
  "_CantSurfText", "_AlreadySurfingText", "_AskSurfText", "_UseWaterfallText",
  "_AskWaterfallText", "_UseStrengthText", "_AskStrengthText",
  "_BouldersMayMoveText", "_UseDigText", "_UseEscapeRopeText",
  "_UseWhirlpoolText", "_MayPassWhirlpoolText", "_AskWhirlpoolText",
  "_AskHeadbuttText", "_UseHeadbuttText",
}

-- A label's text as an engine line: the text box's own endings go.
function FieldMoveRules.line(text)
  if type(text) ~= "string" then return nil end
  return (text:gsub("{PROMPT}", ""):gsub("{DONE}", ""):gsub("[\f\v\n ]+$", ""))
end

-- CheckPartyMove's `e` at each site: the TM or HM that lets a mon that
-- can learn the move use it.  Headbutt's is -1 (the tutor's move).
FieldMoveRules.MACHINE = {
  CUT = "HM_CUT", FLY = "HM_FLY", SURF = "HM_SURF", STRENGTH = "HM_STRENGTH",
  WHIRLPOOL = "HM_WHIRLPOOL", WATERFALL = "HM_WATERFALL",
  FLASH = "TM_FLASH", ROCK_SMASH = "TM_ROCK_SMASH",
}

-- The ENGINE_*BADGE at each site, by the engine's badge names; false: none.
FieldMoveRules.BADGE = {
  CUT = "HIVE", SURF = "FOG", FLY = "STORM", STRENGTH = "PLAIN",
  WHIRLPOOL = "GLACIER", WATERFALL = "RISING", FLASH = false,
}

-- MonMenuOptions' field moves.  Fresh Snack is Polished's Softboiled and
-- Milk Drink (MonMenu_FreshSnack: at least MaxHP / 5 left, half of it to
-- another mon), the engine's softboiled arm.
FieldMoveRules.MENU_MOVES = {
  CUT = true, FLY = true, SURF = true, STRENGTH = true, FLASH = true,
  WATERFALL = true, WHIRLPOOL = true, DIG = true, TELEPORT = true,
  FRESH_SNACK = true, HEADBUTT = true, ROCK_SMASH = true,
}

-- constants/collision_constants.asm.
FieldMoveRules.COLL_WATERFALL = 0x33

-- TryTileCollisionEvent's waterfall arm (engine/overworld/events.asm):
-- COLL_WATERFALL alone.  Crystal's CheckWaterfallTile also claims
-- COLL_CURRENT_DOWN; on Polished an A press facing a down current from the
-- shore falls through to TrySurfOW (the Scary Cave).
function FieldMoveRules.claimsWaterfall(coll)
  return coll == FieldMoveRules.COLL_WATERFALL
end

-- The wOWState flags Polished's field-move scripts set after the first use
-- on a map (constants/engine_flags.asm).  Strength, the forced bike and the
-- downhill are the engine's and the map callbacks' own.
FieldMoveRules.AUTO_FLAGS = {
  "ENGINE_AUTOSURF_ACTIVE", "ENGINE_ROCK_SMASH_ACTIVE", "ENGINE_HEADBUTT_ACTIVE",
  "ENGINE_AUTOWHIRLPOOL_ACTIVE", "ENGINE_AUTOWATERFALL_ACTIVE", "ENGINE_AUTOCUT_ACTIVE",
}

-- Their ids in Polished's engine flag order (counted from 0).
function FieldMoveRules.flagIds(order)
  local want, ids = {}, {}
  for _, name in ipairs(FieldMoveRules.AUTO_FLAGS) do want[name] = true end
  for i, name in ipairs(order or {}) do
    if want[name] then ids[#ids + 1] = i - 1 end
  end
  return ids
end

-- The steps, in frames per tile.
FieldMoveRules.STEP = { WALK = 16, RUN = 8, BIKE = 4, SURF = 8 }

-- The field moves whose question is skipped after the first use on a map,
-- by the engine's result.action.
FieldMoveRules.AUTO = {
  surf = true, cut = true, rocksmash = true, headbutt = true,
  whirlpool = true, waterfall = true,
}

-- WhirlpoolBlockPointers: Polished's tileset -> { [block] = replacement }.
FieldMoveRules.WHIRLPOOL_BLOCKS = {
  TILESET_JOHTO_TRADITIONAL = { [0x07] = 0x07 },
  TILESET_JOHTO_COAST = { [0x07] = 0x07 },
  TILESET_JOHTO_OUTLANDS = { [0x07] = 0x07 },
  TILESET_JOHTO_SACRED = { [0x07] = 0x07 },
}

-- CheckOverworldTileArrays over WhirlpoolBlockPointers.  The cart's tileset
-- names carry a roof variant after "@" (Tilesets.VARIANT_SEPARATOR).
function FieldMoveRules.whirlpoolBlock(tileset, block)
  if type(tileset) ~= "string" or not block then return nil end
  local rows = FieldMoveRules.WHIRLPOOL_BLOCKS[tileset:match("^([^@]+)")]
  return rows and rows[block] or nil
end

-- Script_AutoWhirlpool's movement: two slow steps the way the player faces
-- (slow_step is $08 plus the direction: down, up, left, right).
local SLOW_STEP = { down = 0x08, up = 0x09, left = 0x0a, right = 0x0b }
function FieldMoveRules.whirlpoolMovement(facing)
  local b = SLOW_STEP[facing]
  if not b then return nil end
  return { b, b, 0x47 }
end

local function knows(mon, moveId)
  for _, move in ipairs(mon.moves or {}) do
    if (type(move) == "table" and move.id or move) == moveId then return true end
  end
  return false
end

local function isEgg(mon) return mon.egg or mon.isEgg end

-- CheckPartyMove.  `canLearn(mon, moveId)` is CanLearnTMHMMove; `has(item)`
-- answers whether the bag holds the TM or HM.  Returns the mon and its slot.
function FieldMoveRules.partyMove(party, moveId, has, canLearn)
  for index, mon in ipairs(party or {}) do
    if not isEgg(mon) and knows(mon, moveId) then return mon, index end
  end
  local machine = FieldMoveRules.MACHINE[moveId]
  if not (machine and has and has(machine)) then return nil end
  for index, mon in ipairs(party or {}) do
    if not isEgg(mon) and canLearn(mon, moveId) then return mon, index end
  end
  return nil
end

-- FREE HMS (Options, off by default): after CheckPartyMove finds nobody,
-- a move with a machine (MACHINE: the six HMs, TM Flash and TM Rock
-- Smash) is used by the first party mon that is not an egg, when the bag
-- holds that machine.  The badge checks stay where they are (each arm and
-- the Pokegear's Fly).  Headbutt has no machine, so it never gets one.
function FieldMoveRules.freeUser(party, moveId, has, on)
  if not on then return nil end
  local machine = FieldMoveRules.MACHINE[moveId]
  if not (machine and has and has(machine)) then return nil end
  for index, mon in ipairs(party or {}) do
    if not isEgg(mon) then return mon, index end
  end
  return nil
end

-- The Tree Mallet (TreeMallet.lua): after everything above finds nobody
-- for HEADBUTT, the first party mon that is not an egg, when the bag holds
-- the mallet.  The engine wants a mon to carry the action; a mon that does
-- not know Headbutt is how the world tells a mallet use from the move's
-- (FieldMoveRules.malletUse).  No other move.
FieldMoveRules.MALLET = "TREE_MALLET"
function FieldMoveRules.malletUser(party, moveId, has)
  if moveId ~= "HEADBUTT" or not (has and has(FieldMoveRules.MALLET)) then return nil end
  for index, mon in ipairs(party or {}) do
    if not isEgg(mon) then return mon, index end
  end
  return nil
end

-- Whether a Headbutt by `mon` is the mallet's: the mon does not know it.
function FieldMoveRules.malletUse(mon)
  return mon ~= nil and not knows(mon, "HEADBUTT")
end

-- CanLearnTMHMMove over a species' TM/HM list (a form's own, when it has
-- one: Teachables.defFor).
function FieldMoveRules.learner(species)
  local okT, Teachables = pcall(require, OPTIONS:gsub("Options$", "Teachables"))
  return function(mon, moveId)
    local def = okT and Teachables.defFor(species, mon) or (species and species[mon.species])
    for _, m in ipairs((def and def.tmhm) or {}) do
      if m == moveId then return true end
    end
    return false
  end
end

-- GetMonSubmenuItems: the rows the engine built, with its field rows
-- replaced by the mon's known field moves in slot order.  `name(moveId)`
-- gives the row's label.
function FieldMoveRules.submenu(items, mon, name)
  if type(items) ~= "table" or not mon or isEgg(mon) then return items end
  local out = {}
  for _, move in ipairs(mon.moves or {}) do
    local id = type(move) == "table" and move.id or move
    if id and FieldMoveRules.MENU_MOVES[id] then
      out[#out + 1] = { id = id, label = name(id), fieldMove = true }
    end
  end
  for _, item in ipairs(items) do
    if not item.fieldMove then out[#out + 1] = item end
  end
  return out
end

-- .TranslateIntoMovement's step for the player's state.  `ctx` is the
-- engine's movement.speed ctx, `frames` the engine's step (Bike.stepFrames
-- already chose walking speed off a slope's downhill direction); `bHeld`
-- whether B is down; `runningShoes` the option.  Returns nil to keep the
-- engine's.
function FieldMoveRules.step(ctx, frames, bHeld, runningShoes)
  local S = FieldMoveRules.STEP
  if ctx.surfing then return S.SURF end
  if ctx.onBike then
    if ctx.downhill and (frames or 0) >= S.WALK then return S.WALK end
    return S.BIKE
  end
  local state = ctx.playerState
  if state == nil or state == "normal" then
    if (bHeld and true or false) ~= (runningShoes and true or false) then return S.RUN end
  end
  return nil
end

-- TryFlashOW: the field-move result for a dark map, or nil.  `partyMove`
-- is the engine's FieldMoves.partyMoveUser (the wrapped eligibility chain).
function FieldMoveRules.flashOW(ctx, partyMove, ask)
  if not (ctx and ctx.dark) then return nil end
  local mon = partyMove(ctx.party, "FLASH", ctx)
  if not mon then return nil end
  return {
    ok = true, took = true, action = "flash", mon = mon, ask = ask or "_AskFlashText",
    text = "_BlindingFlashText",
  }
end

-- RockSmashFromMenuScript falls through into RockSmashScript (the line,
-- the mon's picture, ENGINE_ROCK_SMASH_ACTIVE).  The engine finds that
-- script as AskRockSmashScript's first `iftrue`, Crystal's only one;
-- Polished's AskRockSmashScript has `checkflag ENGINE_ROCK_SMASH_ACTIVE /
-- iftrue AutoRockSmashScript` first, so from the menu the rock broke with
-- no line.  The answer is the `iftrue` right after the `yesorno`.
function FieldMoveRules.askedScript(ask)
  local asked = false
  for _, cmd in ipairs(ask or {}) do
    if cmd.op == "yesorno" then asked = true
    elseif asked and cmd.op == "iftrue" and cmd.script then return cmd.script end
  end
  return nil
end

function FieldMoveRules.apply(mod, cache, Log)
  local FieldMoves = require("src.world.gen2.FieldMoves")
  local PartyMenu = require("src.ui.gen2.PartyMenu")
  local species = cache:data("pokemon") or {}
  local canLearn = FieldMoveRules.learner(species)

  -- The lines.
  local romText = cache:data("rom_text") or {}
  local lines = 0
  for _, label in ipairs(FieldMoveRules.TEXT) do
    if type(romText[label]) == "string" then lines = lines + 1 end
  end
  FieldMoveRules.lines = lines

  -- The badges.
  for move, badge in pairs(FieldMoveRules.BADGE) do
    FieldMoves.BADGE[move] = badge or nil
  end
  -- Fresh Snack from the menu is the engine's Softboiled.
  FieldMoves.FROM_MENU.FRESH_SNACK = FieldMoves.FROM_MENU.FRESH_SNACK or FieldMoves.FROM_MENU.SOFTBOILED
  PartyMenu.FIELD_MOVES = {
    "CUT", "FLY", "SURF", "STRENGTH", "FLASH", "WATERFALL", "WHIRLPOOL", "DIG",
    "TELEPORT", "FRESH_SNACK", "HEADBUTT", "ROCK_SMASH",
  }

  -- CheckPartyMove.
  mod.hooks:wrap("fieldmove.eligibility", function(nextFn, moveId, ctx)
    local mon, slot = nextFn(moveId, ctx)
    if mon then return mon, slot end
    local save = ctx and ctx.save or (mod.game and mod.game.save)
    local inventory = save and save.inventory or {}
    local party = (ctx and ctx.party) or (save and save.party) or {}
    local function has(item) return (tonumber(inventory[item]) or 0) > 0 end
    local user, at = FieldMoveRules.partyMove(party, moveId, has, canLearn)
    if user then return user, at end
    local Options = package.loaded[OPTIONS]
    user, at = FieldMoveRules.freeUser(party, moveId, has, Options and Options.get(save, "freeHms") == true)
    if user then return user, at end
    return FieldMoveRules.malletUser(party, moveId, has)
  end, HookOrder.of("fieldmove.eligibility", "FieldMoveRules"))

  -- The party menu's rows.
  mod.hooks:wrap("ui.party.submenu", function(nextFn, game, items, mon, ctx)
    local rows = nextFn(game, items, mon, ctx)
    if ctx and ctx.battle then return rows end
    local moves = game and game.data and game.data.moves or {}
    return FieldMoveRules.submenu(rows, mon, function(id)
      local def = moves[id]
      return (def and def.name) or id
    end)
  end, HookOrder.of("ui.party.submenu", "FieldMoveRules"))

  -- The steps.
  mod.hooks:wrap("movement.speed", function(nextFn, frames, ctx)
    local engine = nextFn(frames, ctx)
    local input = ctx and ctx.input
    local bHeld = input and input.isDown and input:isDown("b") or false
    local save = ctx and ctx.save
    local shoes = save and save.options and save.options.runningShoes or false
    -- AUTORUN on the GLEAMING page.
    if not shoes and save then
      local Options = package.loaded[OPTIONS]
      shoes = Options and Options.get(save, "autorun") or false
    end
    local step = FieldMoveRules.step(ctx or {}, frames, bHeld, shoes)
    -- PlayerSheets.lua puts the running sheet on for it.
    if ctx and ctx.player then ctx.player.cartRunning = step == FieldMoveRules.STEP.RUN and not ctx.onBike end
    return step or engine
  end, HookOrder.of("movement.speed", "FieldMoveRules"))

  -- The questions.
  local World = require("src.world.gen2.World")
  local runOverworld = Patch.original(World, "runOverworldFieldMove")
  Patch.wrap(World, "runOverworldFieldMove", function(self, result, ...)
    local auto = self.cartAutoFieldMoves
    if result and result.ok and result.ask and result.action
        and FieldMoveRules.AUTO[result.action] and auto and auto[result.action] then
      result.ask = nil
      -- Script_AskWhirlpoolOW jumps to Script_AutoWhirlpool: no line either.
      if result.action == "whirlpool" then result.cartAuto = true end
    end
    return runOverworld(self, result, ...)
  end)
  local runFieldMove = Patch.original(World, "runFieldMove")
  Patch.wrap(World, "runFieldMove", function(self, result, ...)
    if result and result.ok and result.action and FieldMoveRules.AUTO[result.action] then
      self.cartAutoFieldMoves = self.cartAutoFieldMoves or {}
      self.cartAutoFieldMoves[result.action] = true
    end
    return runFieldMove(self, result, ...)
  end)
  local rockSmashKey = Patch.original(FieldMoves, "rockSmashScriptKey")
  Patch.wrap(FieldMoves, "rockSmashScriptKey", function(stdScripts, scripts, ...)
    local entry = stdScripts and stdScripts.scripts and stdScripts.scripts.SmashRockScript
    local smash = entry and entry.key and scripts and scripts[entry.key]
    local jump = smash and smash[1]
    local ask = jump and jump.op == "farsjump" and jump.script and scripts[jump.script]
    return FieldMoveRules.askedScript(ask) or rockSmashKey(stdScripts, scripts, ...)
  end)

  -- Whirlpool: Polished's blocks, and the crossing in place of the swap.
  local Permissions = require("src.world.gen2.Permissions")
  local Strings = require("src.core.Strings")
  Patch.replace(FieldMoves, "somethingToWhirlpool", function(ctx)
    if not (ctx and Permissions.isWhirlpool(ctx.facingColl)) then return nil end
    local replacement = FieldMoveRules.whirlpoolBlock(ctx.tileset, ctx.facingBlock)
    if replacement then return replacement, 0 end
    return nil
  end)
  Patch.replace(World, "runWhirlpool", function(self, result)
    local function cross()
      local bytes = FieldMoveRules.whirlpoolMovement(self.player and self.player.facing)
      self:playSfxNamed("Sfx_OWWhirlpool", 0xd5)
      if bytes then self:beginMovement(0, bytes) end
    end
    if result and result.cartAuto then return cross() end
    self:setNickname(result and result.mon)
    -- v0.4.7: result.text is the ROM label (_UseWhirlpoolText).
    self:showText(self.romLine and self:romLine(result.text) or Strings(result.text), cross)
  end)

  -- The waterfall arm: COLL_WATERFALL only (claimsWaterfall).
  local tryWaterfall = Patch.original(World, "tryWaterfallOW")
  Patch.wrap(World, "tryWaterfallOW", function(self, ...)
    if not FieldMoveRules.claimsWaterfall(self:fieldContext().facingColl) then return false end
    return tryWaterfall(self, ...)
  end)

  -- TryFlashOW, the arm after TrySurfOW.
  local askFlash = "_AskFlashText"
  local trySurf = Patch.original(World, "trySurfOW")
  Patch.wrap(World, "trySurfOW", function(self, ...)
    local took = trySurf(self, ...)
    if took then return took end
    local result = FieldMoveRules.flashOW(self:fieldContext(), FieldMoves.partyMoveUser, askFlash)
    if not result then return false end
    return self:runOverworldFieldMove(result)
  end)

  -- ResetOWMapState (engine/overworld/warp_connection.asm) zeroes wOWState
  -- on every new map: the auto flags Polished's own scripts set after the
  -- first use (AskCutTreeScript's ENGINE_AUTOCUT_ACTIVE, the rocks'
  -- ENGINE_ROCK_SMASH_ACTIVE...).  The engine keeps engine flags in the
  -- save, so without this the first Cut of the game skipped the question,
  -- the "used Cut!" line and the pokepic on every tree after it (gpicart's
  -- playtest, 2026-11-17).
  local autoIds = FieldMoveRules.flagIds((cache and cache:data("constants") or {}).engineFlagOrder)
  mod.events:on("map.entered", function(ev)
    local world = mod.game and mod.game.world
    if world and not (ev and ev.via == "continue") then
      world.cartAutoFieldMoves = nil
      if world.setEngineFlag then
        for _, id in ipairs(autoIds) do world:setEngineFlag(id, false) end
      end
    end
  end)

  if Log then
    Log.say("field moves: Polished's CheckPartyMove (an HM in the bag), badges, menu rows, steps, questions and %d lines", lines)
  end
  return true
end

return FieldMoveRules
