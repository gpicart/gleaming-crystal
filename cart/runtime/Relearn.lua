-- RELEARN, the Move Maniac and the HM rule.
--
-- Polished 3.2.3's move reminder is the Move Maniac of Cianwood
-- (maps/MoveManiacsHouse.asm): `checkitem GOLD_LEAF`, `setval NO_MOVE`,
-- `special Special_MoveTutor`, and `takeitem GOLD_LEAF` when it answers 0
-- (the cart makes him free: FreeTutors.lua).
-- Special_MoveTutor (engine/events/move_tutor.asm) with hScriptVar 0 opens
-- the party under PARTYMENUACTION_MOVE_RELEARNER ("Tutor which <PK><MN>?",
-- each mon "Able" or "Not able" by GetForgottenMoves, an egg refused with
-- SFX_WRONG), then ChooseMoveToRelearn (MoveScreen in MOVESCREEN_REMINDER,
-- ui/RelearnList.lua); no move to offer is SFX_WRONG and
-- MoveReminderNoMovesText; a move learned is HAPPINESS_LEARNMOVE and 0;
-- B on the party list is -1.
--
-- GetForgottenMoves (engine/pokemon/mon_menu.asm): the level-up moves of
-- the mon's species and form at or below its level, in the table's order,
-- minus the moves it knows.  Its duplicate check sits behind a `jr` and never
-- runs; the cart drops repeats (gpicart's choice in his earlier port).
--
-- The cart's additions (gpicart, his earlier port's relearn plan):
--   * RELEARN under SWITCH in the party submenu, outside battle and not on an
--     egg; free and with no friendship (forget and relearn would otherwise
--     be endless friendship).  Nothing to offer: the same SFX_WRONG and
--     text as the Move Maniac.
--   * An HM move can always be forgotten when a move is learned (level up,
--     TM, tutor, RELEARN, in battle).  Polished keeps a failsafe for Fly,
--     Surf, Strength and Whirlpool when the HM is not in the bag; gpicart asked
--     for "always".  The engine's refusal reads a file-local HM table in
--     Game2.lua and BattleState.lua; the cart empties those two tables
--     (a patch, docs/dev/cart-seams.md).
--
-- The forget list (docs/dev/move-info-plan.md): wherever a move must
-- be forgotten, Polished's ForgetMove opens ChooseMoveToForget, MoveScreen in
-- MOVESCREEN_NEWMOVE, and the Move Deleter opens ChooseMoveToDelete,
-- MoveScreen in MOVESCREEN_DELETER (ui/RelearnList.lua's newmove and
-- deleter modes).  The engine has three places that ask:
--   * Game2:learnMoveOn (TM, tutors, RELEARN, the egg tutor, evolution, Rare
--     Candy) pushes Gen2MoveDeleter with layout "forget": the cart's screen
--     under that id answers, and a wrap of learnMoveOn tells it the move;
--   * a level-up in battle: BattleState:answerForgetPrompt's YES pushes the
--     list over the battle instead of the inline four-name box;
--   * the Move Deleter: World:chooseMoveToDelete.
-- The texts around the list stay the engine's.
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local Forms = require((MODULE:gsub("Relearn$", "Forms")))
local InheritedMoves = require((MODULE:gsub("Relearn$", "InheritedMoves")))

local Relearn = {}

-- MoveReminderNoMovesText (maps/MoveManiacsHouse.asm), a `prompt`, from
-- the ROM (RomLines).
local LINES = require((MODULE:gsub("Relearn$", "RomLines"))).table({ noMoves = "MoveReminderNoMovesText" })
Relearn.LINES = LINES
-- PartyMenuStrings' TutorWhichPKMNString.
Relearn.PROMPT = "Tutor which <PK><MN>?"
Relearn.LABEL = "Relearn"
-- GetMonSubmenuItems' NUM_MONMENU_ITEMS.
Relearn.MAX_ROWS = 8

Relearn.state = {}

local isEgg = Util.isEgg
Relearn.isEgg = isEgg

-- GetForgottenMoves on a species record: `levelMoves` rows { level, move }.
function Relearn.forgotten(def, level, known)
  local have = {}
  for _, entry in ipairs(known or {}) do
    local id = type(entry) == "table" and entry.id or entry
    if id then have[id] = true end
  end
  local out, seen = {}, {}
  level = tonumber(level) or 1
  for _, row in ipairs((def and def.levelMoves) or {}) do
    if (row.level or 1) <= level and row.move and not have[row.move] and not seen[row.move] then
      seen[row.move] = true
      out[#out + 1] = row.move
    end
  end
  return out
end

-- The list for a party mon: its form's record, else its species'; under
-- MOVESETS GLEAMING with its line's rows (InheritedMoves.lua).
function Relearn.movesFor(data, mon)
  if type(mon) ~= "table" or isEgg(mon) then return {} end
  local def = InheritedMoves.defFor(data, mon) or Forms.defFor(data, mon)
  return Relearn.forgotten(def, mon.level, mon.moves)
end

-- RELEARN needs the Move Journal, Chuck's gift (InfoUnlocks.lua; INFO All
-- opens it too).  The Move Maniac does not ask for it.
function Relearn.allowed(save)
  return require((MODULE:gsub("Relearn$", "InfoUnlocks"))).has(save, "MOVE_JOURNAL")
end

-- The party submenu with RELEARN after SWITCH.  A list already at
-- NUM_MONMENU_ITEMS loses its CANCEL first (GetMonSubmenuItems only adds
-- CANCEL while the list is short; B still backs out).
function Relearn.submenu(items, mon)
  if type(items) ~= "table" or type(mon) ~= "table" or isEgg(mon) then return items end
  local out, placed = {}, false
  for _, item in ipairs(items) do
    out[#out + 1] = item
    if item.id == "SWITCH" and not placed then
      out[#out + 1] = { id = "RELEARN", label = Relearn.LABEL, onSelect = Relearn.fromMenu }
      placed = true
    end
  end
  if not placed then return items end
  -- The cart's party menu drops the engine's MOVE row after this hook
  -- (ui/Party.lua), so MOVE does not count.
  local shown = 0
  for _, item in ipairs(out) do
    if item.id ~= "MOVE" then shown = shown + 1 end
  end
  if shown > Relearn.MAX_ROWS and out[#out].id == "CANCEL" then out[#out] = nil end
  return out
end

-- ------------------------------------------------------------ the flows

local function playSfx(game, name)
  local world = game and game.world
  if world and world.playSfxNamed then return world:playSfxNamed(name) end
  local data = game and game.data
  local ok, Sound = pcall(require, "src.core.Sound")
  if ok and Sound and Sound.play and data then pcall(Sound.play, data, name) end
end

local function say(game, text, onDone)
  if game and game.say then return game:say(text, onDone) end
  if onDone then onDone() end
end

local function push(game, id, opts)
  local Screens = require("src.ui.Screens")
  local ok, inst = pcall(Screens.push, game, id, opts)
  if not ok then
    if Relearn.state.log then Relearn.state.log.say("relearn: %s did not open: %s", id, tostring(inst)) end
    return nil
  end
  return inst
end

-- ChooseMoveToRelearn and LearnMove for one mon.  opts.onDone(learned) runs
-- once: true after a move is learned, false when the list is left with B
-- (or there was nothing to offer).  opts.tutor: the Move Maniac's
-- HAPPINESS_LEARNMOVE; opts.retry: back to the list when the learning is
-- declined (the menu's RELEARN) rather than out of it (the Move Maniac,
-- whose .didnt_learn goes back to the party).
function Relearn.open(game, mon, opts)
  opts = opts or {}
  local function finish(learned)
    if opts.onDone then opts.onDone(learned) end
  end
  local data = game and game.data
  local moves = Relearn.movesFor(data, mon)
  if #moves == 0 then
    playSfx(game, "Sfx_Wrong")
    return say(game, LINES.noMoves, function() finish(false) end)
  end
  local stack = game and game.stack
  local list
  list = push(game, "GleamingRelearn", {
    mon = mon, moves = moves,
    onCancel = function()
      if stack then stack:pop() end
      finish(false)
    end,
    onChoose = function(moveId)
      if stack then stack:pop() end
      if not (game and game.learnMoveOn) then return finish(false) end
      game:learnMoveOn(mon, moveId, function(learned)
        if learned then
          if opts.tutor then require("src.core.gen2.Happiness").change(mon, "LEARNMOVE") end
          return finish(true)
        end
        if opts.retry then return Relearn.open(game, mon, opts) end
        finish(false)
      end)
    end,
  })
  if not list then finish(false) end
end

-- The party submenu's RELEARN row (PartyMenu runs onSelect(mon, game)).
function Relearn.fromMenu(mon, game)
  Relearn.open(game, mon, { retry = true })
end

-- Special_MoveTutor with 0: the party list, then the reminder.  onDone(0)
-- after a move is learned, onDone(255) on B.
function Relearn.tutor(game, onDone)
  local stack = game and game.stack
  local done = false
  local function finish(value)
    if done then return end
    done = true
    if onDone then onDone(value) end
  end
  local list = push(game, "Gen2PartyMenu", {
    prompt = Relearn.PROMPT,
    relearner = function(mon) return #Relearn.movesFor(game.data, mon) > 0 end,
    onCancel = function()
      if stack then stack:pop() end
      finish(255)
    end,
    onChoose = function(_, mon)
      if isEgg(mon) then return playSfx(game, "Sfx_Wrong") end
      Relearn.open(game, mon, {
        tutor = true,
        onDone = function(learned)
          if not learned then return end
          if stack then stack:pop() end
          finish(0)
        end,
      })
    end,
  })
  if not list then finish(255) end
end

-- ------------------------------------------------------------ the HM rule

-- The table named `name` among fn's upvalues, or nil.
function Relearn.upvalueTable(fn, name)
  if type(fn) ~= "function" or not (debug and debug.getupvalue) then return nil end
  for i = 1, 255 do
    local key, value = debug.getupvalue(fn, i)
    if key == nil then return nil end
    if key == name and type(value) == "table" then return value end
  end
  return nil
end

-- Empties IsHMMove's table behind the engine's two "HM moves can't be
-- forgotten now." checks.  Returns how many tables were emptied.
function Relearn.unlockHMs(Game2, BattleState)
  local count = 0
  -- gen1recomp v0.4.7's battle asks BattleState:isHMMove (home/hm_moves.asm
  -- IsHMMove over pokemon.lua's tmhmMoves) instead of an HM_MOVES upvalue
  -- of update; the cart answers no.
  if BattleState and type(BattleState.isHMMove) == "function" then
    Patch.replace(BattleState, "isHMMove", function() return false end)
    count = count + 1
  end
  -- Game2.learnMoveOn's HM_MOVES is the one the pinned engine has: a miss
  -- stops the load (Patch.upvalue; the audit's B10).  BattleState.update's
  -- is an older engine's, looked for and not required.
  local tables = {}
  if Game2 then
    tables[1] = Patch.upvalue(Game2.learnMoveOn, "HM_MOVES", "src.core.Game2.learnMoveOn")
  end
  tables[#tables + 1] = BattleState and Relearn.upvalueTable(BattleState.update, "HM_MOVES") or nil
  for _, t in ipairs(tables) do
    if type(t) == "table" then
      for k in pairs(t) do t[k] = nil end
      count = count + 1
    end
  end
  return count
end

-- ------------------------------------------------------------ the forget list

local function listModule()
  return require((MODULE:gsub("Relearn$", "ui.RelearnList")))
end

-- Game2:learnMoveOn, with the move it teaches kept for the forget list
-- (RelearnList.state.pending) until it finishes; a learn inside a learn
-- puts the outer one back.
function Relearn.wrapLearnMoveOn(Game2)
  local learnMoveOn = Patch.original(Game2, "learnMoveOn")
  Patch.wrap(Game2, "learnMoveOn", function(self, mon, moveId, onDone, ...)
    local state = listModule().state
    local outer = state.pending
    state.pending = { mon = mon, move = moveId }
    return learnMoveOn(self, mon, moveId, function(...)
      state.pending = outer
      if onDone then return onDone(...) end
    end, ...)
  end)
end

-- BattleState:answerForgetPrompt: YES on "Delete an older move?" opens
-- MOVESCREEN_NEWMOVE over the battle (ChooseMoveToForget's screen, which
-- reloads the battle scene when it closes).  A slot does what the engine's
-- inline list does on A; the new move's row and B are askStopLearning, the
-- inline list's B (ForgetMove's .cancel).
function Relearn.wrapBattleForget(BattleState)
  local answer = Patch.original(BattleState, "answerForgetPrompt")
  Patch.wrap(BattleState, "answerForgetPrompt", function(self, yes, ...)
    local learn = self.pendingLearn
    local game = self.game
    local stack = game and game.stack
    if not (self.phase == "ask-forget" and yes and learn and stack and self.battle) then
      return answer(self, yes, ...)
    end
    local battle = self.battle
    local mon = battle.party and battle.party[learn.index]
    local known = battle.partyMoves and battle:partyMoves(mon) or (mon and mon.moves)
    local list = push(game, "GleamingRelearn", {
      mode = "newmove", mon = mon, known = known,
      newMove = learn.move and learn.move.id,
      onCancel = function()
        stack:pop()
        self:askStopLearning()
      end,
      onChoose = function(slot)
        stack:pop()
        battle:resolveForget(learn.index, slot, learn.move, learn.moveName)
        self.pendingLearn = nil
        self.phase = "resolving"
        self:pushFront(battle:takeEvents())
        self:advanceQueue()
      end,
    })
    if not list then return answer(self, yes, ...) end
    -- The phase the engine gives every screen it pushes over the battle.
    self.phase = "submenu"
    self.messageTimer = 0
  end)
end

-- World:chooseMoveToDelete (the Blackthorn Move Deleter): MOVESCREEN_DELETER,
-- with the engine's contract (onDone(slot) or onDone(nil) on B).
function Relearn.wrapMoveDeleter(World)
  local choose = Patch.original(World, "chooseMoveToDelete")
  Patch.wrap(World, "chooseMoveToDelete", function(self, mon, onDone, ...)
    local game = self.game
    if not (game and game.stack and type(mon) == "table") then return choose(self, mon, onDone, ...) end
    local finished = false
    local function finish(slot)
      if finished then return end
      finished = true
      game.stack:pop()
      if onDone then onDone(slot) end
    end
    local list = push(game, "GleamingRelearn", {
      mode = "deleter", mon = mon,
      onChoose = function(slot) finish(slot) end,
      onCancel = function() finish(nil) end,
    })
    if not list then return choose(self, mon, onDone, ...) end
    return true
  end)
end

function Relearn.apply(mod, Specials, Log)
  Relearn.state.log = Log
  mod.hooks:wrap("ui.party.submenu", function(nextFn, game, items, mon, ctx)
    local rows = nextFn(game, items, mon, ctx)
    if ctx and ctx.battle then return rows end
    if not Relearn.allowed(game and game.save) then return rows end
    return Relearn.submenu(rows, mon)
  end, HookOrder.of("ui.party.submenu", "Relearn"))
  if Specials then
    Specials.relearner = function(vm)
      local S = require("src.script.gen2.Specials").shared
      local game = mod.game
      if not game then return 255 end
      return S.block(vm, function(done) Relearn.tutor(game, done) end)
    end
  end
  local ok, Game2 = Patch.require("src.core.Game2")
  local okB, BattleState = Patch.require("src.ui.gen2.BattleState")
  local n = Relearn.unlockHMs(ok and Game2 or nil, okB and BattleState or nil)
  -- After unlockHMs: it reads HM_MOVES off the engine's own learnMoveOn.
  Relearn.wrapLearnMoveOn(Game2)
  Relearn.wrapBattleForget(BattleState)
  local _, World = Patch.require("src.world.gen2.World")
  Relearn.wrapMoveDeleter(World)
  if Log then
    Log.say("relearn: RELEARN row, the Move Maniac; HM moves forgettable (%d of 2 checks); "
      .. "MoveScreen to forget and delete", n)
  end
end

return Relearn
