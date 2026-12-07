-- Cursors with memory.
--
-- Not Polished's: Crystal (and Polished) put the move list back on the first
-- move at every send-out (SendOutPlayerMon zeroes wCurMoveNum), and clear the
-- bag's pocket cursors in CleanUpBattleRAM; WRAM keeps none of them past a
-- reload.  With CURSOR MEMORY on:
--   * FIGHT opens on the move each party Pokemon last used, remembered by its
--     party slot and species (a Pokemon swapped into the slot does not take
--     the last one's cursor), clamped to its moves.  The main menu still
--     opens on FIGHT.
--   * The bag's pocket cursors, scrolls and last pocket survive the end of a
--     battle and a reload.
-- Both live in save.gleamingCursors ({ fight = { [slot] = { species, index } },
-- pack = the engine's game.packCursor table }), so SAVE keeps them.  Off is
-- the engine's behaviour: nothing is read or kept.
--
-- Mechanism (patches, docs/dev/cart-seams.md): BattleState:chooseMenu
-- (FIGHT) and BattleState:chooseMove (the remembered move),
-- BattleState:clearMenuCursors (the bag's clear after a battle), and
-- PackMenu.new (the engine's cursor store bound to the save's).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Cursors = {}

Cursors.state = { options = nil }

function Cursors.enabled(save)
  local Options = Cursors.state.options
  if not Options then return true end
  return Options.get(save, "cursorMemory") ~= false
end

function Cursors.store(save)
  if type(save) ~= "table" then return nil end
  local t = save.gleamingCursors
  if type(t) ~= "table" then
    t = {}
    save.gleamingCursors = t
  end
  if type(t.fight) ~= "table" then t.fight = {} end
  return t
end

-- Remember move `index` for the Pokemon of species `species` in party slot
-- `slot`.
function Cursors.remember(save, slot, species, index)
  local t = Cursors.store(save)
  if not (t and slot and species and index) then return end
  t.fight[slot] = { species = species, index = index }
end

-- The move to open FIGHT on: the remembered one when the slot still holds
-- the same species, clamped to `count` moves; nil when there is none.
function Cursors.recall(save, slot, species, count)
  local t = type(save) == "table" and type(save.gleamingCursors) == "table" and save.gleamingCursors
  local entry = t and type(t.fight) == "table" and t.fight[slot]
  if type(entry) ~= "table" or entry.species ~= species then return nil end
  local index = tonumber(entry.index)
  if not index then return nil end
  count = math.max(1, count or 4)
  return math.max(1, math.min(index, count))
end

-- The bag's cursor table, kept in the save: the engine's own shape
-- ({ cursor = {}, scroll = {}, pocket }).
function Cursors.pack(save)
  local t = Cursors.store(save)
  if not t then return nil end
  local p = t.pack
  if type(p) ~= "table" then
    p = {}
    t.pack = p
  end
  if type(p.cursor) ~= "table" then p.cursor = {} end
  if type(p.scroll) ~= "table" then p.scroll = {} end
  return p
end

-- Points the engine's session store at the save's (or back to a session
-- table of its own when the option is off).
function Cursors.bindPack(game)
  if not (game and type(game.save) == "table") then return end
  if Cursors.enabled(game.save) then
    local p = Cursors.pack(game.save)
    if game.packCursor ~= p then
      -- What the session already holds (a bag opened before the save had a
      -- table) goes in first.
      local old = game.packCursor
      if type(old) == "table" then
        for k, v in pairs(old.cursor or {}) do if p.cursor[k] == nil then p.cursor[k] = v end end
        for k, v in pairs(old.scroll or {}) do if p.scroll[k] == nil then p.scroll[k] = v end end
        if p.pocket == nil then p.pocket = old.pocket end
      end
      game.packCursor = p
    end
  elseif type(game.save.gleamingCursors) == "table" and game.packCursor == game.save.gleamingCursors.pack then
    game.packCursor = nil
  end
end

local function slotOf(state)
  local battle = state and state.battle
  return battle and battle.playerIndex, battle and battle.player
end

function Cursors.patch(BattleState, PackMenu)
  if BattleState.cartCursorsPatched then return end
  BattleState.cartCursorsPatched = true

  local chooseMenu = Patch.original(BattleState, "chooseMenu")
  Patch.wrap(BattleState, "chooseMenu", function(self, choice)
    local save = self.game and self.game.save
    if choice == "fight" and self.phase == "menu" and not self.link and Cursors.enabled(save) then
      local slot, mon = slotOf(self)
      if slot and mon then
        local index = Cursors.recall(save, slot, mon.species, #self:playerMoves())
        if index then self.moveIndex = index end
      end
    end
    return chooseMenu(self, choice)
  end)

  local chooseMove = Patch.original(BattleState, "chooseMove")
  Patch.wrap(BattleState, "chooseMove", function(self, index)
    local save = self.game and self.game.save
    if self.phase == "moves" and not self.link and Cursors.enabled(save) then
      local slot, mon = slotOf(self)
      if slot and mon and self:playerMoves()[index] then
        Cursors.remember(save, slot, mon.species, index)
      end
    end
    return chooseMove(self, index)
  end)

  local clear = Patch.original(BattleState, "clearMenuCursors")
  Patch.wrap(BattleState, "clearMenuCursors", function(self)
    local game = self.game
    if game and Cursors.enabled(game.save) then
      -- The party cursor and the switch cursors as the engine clears them;
      -- the bag's are kept.
      self.shiftIndex, self.shiftSwitchIndex = nil, nil
      game.partyMenuCursor = nil
      return
    end
    return clear(self)
  end)

  if PackMenu and not PackMenu.cartCursorsPatched then
    PackMenu.cartCursorsPatched = true
    local new = Patch.original(PackMenu, "new")
    Patch.wrap(PackMenu, "new", function(game, ...)
      Cursors.bindPack(game)
      return new(game, ...)
    end)
  end
end

function Cursors.apply(mod, Options, Log)
  Cursors.state.options = Options
  local BattleState = require("src.ui.gen2.BattleState")
  local PackMenu = require("src.ui.gen2.PackMenu")
  Cursors.patch(BattleState, PackMenu)
  -- A reload starts the session store from the save's.
  mod.events:on("save.loaded", function()
    if mod.game then
      mod.game.packCursor = nil
      Cursors.bindPack(mod.game)
    end
  end)
  if Log then Log.say("cursors: FIGHT and the bag remember their cursors (CURSOR MEMORY)") end
end

return Cursors
