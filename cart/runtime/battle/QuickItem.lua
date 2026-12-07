-- The last item with SELECT.
--
-- On the battle's main menu (FIGHT / PKMN / PACK / RUN), SELECT uses again
-- the last item the player used from the bag in a battle
-- (`save.gleamingLastItem`): a ball is thrown at once, a healing item asks
-- which Pokemon as PACK does.  It goes through PACK's own door: the menu's
-- "item" choice with the pack swapped for the item, so every gate on the
-- way (the tutorial, the contest's Park Ball, the Battle Tower's refusal,
-- Trial Isle's locked bag) and every rule on `useItem` (the Nuzlocke, No
-- Items, Monotype, the full box) applies as from the pack.  None used yet,
-- or none left in the bag: "No last item."  No option.
--
-- The menu shows which item (docs/dev/quick-item-hint-plan.md): a chip
-- left of the Bag button on the battle cards (ui/BattleCards.lua), the key
-- cap, the count and the name in the classic box's empty left half in 2D
-- (ui/Hud.lua).  QuickItem.hint says what to show, or nil.
--
-- Mechanisms: a link on the `item.use` hook (the record; phase 36, PR 3: it
-- sits below the Nuzlocke's refusal, so a refused ball is not recorded, as
-- when both wrapped BattleState.useItem), BattleState.update
-- wrapped (SELECT on the menu), BattleState.openPack wrapped below Trial
-- Isle's wrap (applied before Rogue.lua's, so its gate runs first).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime.battle.QuickItem"):match("^(.-runtime%.)") .. "HookOrder")
local QuickItem = {}

QuickItem.KEY = "gleamingLastItem"
QuickItem.NONE = "No last item."

-- The item SELECT would use on `save`, or nil (none, or none left).
function QuickItem.item(save)
  local id = type(save) == "table" and save[QuickItem.KEY] or nil
  if type(id) ~= "string" then return nil end
  local count = tonumber(((save.inventory or {})[id])) or 0
  if count <= 0 then return nil end
  return id
end

-- Whether a use of `itemId` on this battle screen is the player's own from
-- the bag (not the tutorial's DUDE bag, not the contest's Park Ball).
function QuickItem.records(state, itemId)
  if type(itemId) ~= "string" then return false end
  if state.tutorial or state.contest then return false end
  local save = state.save
  return type(save) == "table" and (tonumber(((save.inventory or {})[itemId])) or 0) > 0
end

QuickItem.state = { uses = 0, refused = 0 }

-- The runtime's prefix ("cart.runtime."), for the gates of other modules
-- read only when they are loaded.
local RUNTIME = ((...) or "cart.runtime.battle.QuickItem"):match("^(.-runtime%.)") or "cart.runtime."

-- Whether the bag is closed for this battle by another module: Trial
-- Isle's locked bag (Rogue.lua, on openPack, before SELECT's) or No Items
-- in a trainer battle (challenge/Runs.lua, on `item.use`).  Read only when
-- those modules are loaded; a test sets QuickItem.closed.
function QuickItem.closed(state)
  local Rogue = package.loaded[RUNTIME .. "Rogue"]
  if type(Rogue) == "table" and Rogue.state and Rogue.state.noItems then return true end
  local Runs = package.loaded[RUNTIME .. "challenge.Runs"]
  local battle = state.battle
  if type(Runs) == "table" and Runs.noItems and battle and not battle.wild and not state.tutorial
      and Runs.noItems(state.save) then
    return true
  end
  return false
end

-- What the battle menu shows for SELECT: { id, name, count }, or nil when
-- SELECT would not use an item now.  The gates are SELECT's own (the menu,
-- the intro slide, the tutorial, the contest) and the pack's (the Battle
-- Tower, QuickItem.closed), so the chip never promises an item SELECT then
-- refuses.  Nil too while a message is on the menu or the bottom is hidden.
function QuickItem.hint(state)
  if type(state) ~= "table" or state.phase ~= "menu" then return nil end
  if state.tutorial or state.contest then return nil end
  if state.message ~= nil and state.message ~= "" then return nil end
  if (state.slideFrame or 0) < (state.cartSlideFrames or 0) then return nil end
  if state.bottomUIVisible and not state:bottomUIVisible() then return nil end
  if state.battle and state.battle.inBattleTowerBattle then return nil end
  if QuickItem.closed(state) then return nil end
  local id = QuickItem.item(state.save)
  if not id then return nil end
  local data = state.game and state.game.data
  local def = data and data.items and data.items[id]
  local name = (def and def.name) or (id:gsub("_", " "))
  return { id = id, name = name, count = math.floor(tonumber(state.save.inventory[id]) or 0) }
end

-- The record, on the battle's `item.use` (the pack's and SELECT's carry no
-- battle and are left alone).
function QuickItem.link(nextFn, game, battle, itemId, target, pack)
  if battle and QuickItem.records(battle, itemId) then battle.save[QuickItem.KEY] = itemId end
  return nextFn(game, battle, itemId, target, pack)
end

function QuickItem.patch(BattleState, mod)
  if BattleState.cartQuickItem then return end
  BattleState.cartQuickItem = true

  if mod and mod.hooks then
    mod.hooks:wrap("item.use", QuickItem.link, HookOrder.of("item.use", "QuickItem"))
  end

  local openPack = Patch.original(BattleState, "openPack")
  Patch.wrap(BattleState, "openPack", function(self, ...)
    local quick = self.cartQuickItemPending
    if quick then
      self.cartQuickItemPending = nil
      QuickItem.state.uses = QuickItem.state.uses + 1
      -- Cap's SELECT tip is found (Tips.lua).
      pcall(function() require(RUNTIME .. "Tips").use(self.save, "select") end)
      return self:useItem(quick)
    end
    return openPack(self, ...)
  end)

  local update = Patch.original(BattleState, "update")
  Patch.wrap(BattleState, "update", function(self, ...)
    local input = self.game and self.game.input
    if self.phase == "menu" and input and input:wasPressed("select")
        and (self.slideFrame or 0) >= (self.cartSlideFrames or 0) and not self.tutorial and not self.contest then
      local id = QuickItem.item(self.save)
      if not id then
        QuickItem.state.refused = QuickItem.state.refused + 1
        return self:refuseMenu(QuickItem.NONE)
      end
      self.cartQuickItemPending = id
      self:chooseMenu("item")
      self.cartQuickItemPending = nil
      return
    end
    return update(self, ...)
  end)
end

function QuickItem.apply(Log, mod)
  local ok, BattleState = Patch.require("src.ui.gen2.BattleState")
  if not ok then return false end
  -- The intro slide's length, so SELECT waits for the menu as A does.
  local okA, BattleAnimView = Patch.require("src.ui.gen2.BattleAnimView")
  BattleState.cartSlideFrames = okA and BattleAnimView.SLIDE_FRAMES or 0
  QuickItem.patch(BattleState, mod)
  if Log then Log.say("quick item: SELECT on the battle menu uses the last item again") end
  return true
end

return QuickItem
