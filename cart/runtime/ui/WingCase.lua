-- The Wing Case's screen (PR 5b2): engine/items/item_effects.asm
-- WingCase and WingCase_MonSelected, over the engine's party menu.
--
--   UseItem_SelectMon_Loop   "Use on which <PK><MN>?"; an Egg is refused
--                            (CantUseOnEggMessage) and the party stays; every
--                            other pick comes back to it, B goes to the pack
--   .WingMenu                a full screen in the extras' look
--                            (docs/dev/extras-plan.md, PR 1, decisions
--                            2-5): the six-stat panel (ui/EVPanel.lua) with
--                            the mon's EVs and, in the last column, the
--                            wings of each stat; the mon in the bar.  The
--                            rows are the stats in the panel's order, not
--                            the ROM's wing menu, and there is no Cancel
--                            row: B leaves.  The cursor stops at the ends
--                            and opens on the first row
--   .DisplayWingDesc         the footer: the wing's name and what it gives
--   .YouDontHaveAny          the footer, a press, then the party
--   SelectWingQuantity       "Use how many?" in the footer, the quantity on
--                            the picked row: up and down wrap between 1 and
--                            the offer, left and right move by 10 and stop
--                            at the ends
--   CheckEVCap               "N will be applied. Proceed?" (or "Only N...")
--                            in the text box, the yes/no at (14,7); nothing
--                            that fits is WontHaveAnyEffectMessage
--   the use                  the EVs, the wings, UpdatePkmnStats, the Full
--                            Heal sound and "<species>'s <stat> rose."
--
-- The strings are the ROM's (the cache's wing_ui.lua and rom_text.lua).
local MODULE = ...
local ROOT = (MODULE or ""):gsub("ui%.WingCase$", "")
local HookOrder = require(ROOT .. "HookOrder")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")
local EVPanel = require(ROOT .. "ui.EVPanel")

local UI = {}

UI.HEADS = { ev = "EV", right = "Wings" }
UI.HELP = { menu = "A: use   B: back", qty = "Up/Down: 1   Left/Right: 10", none = "A: back" }
UI.EACH = "%s: %s +1 EV each."
UI.YESNO = { left = 14, top = 7, width = 6, height = 5 }

local function Chrome() return require("src.ui.gen2.Chrome") end

local function clean(text)
  return ((text or ""):gsub("{PROMPT}", ""):gsub("{DONE}", ""):gsub("%s+$", ""))
end

-- The rows: the six stats in the panel's order (EVPanel.ORDER), each with
-- its wing.
function UI.rows(state, WingCase, save)
  local wings = WingCase.amounts(save) or {}
  local wingOf = {}
  for i, key in ipairs(WingCase.STATS) do wingOf[key] = i end
  local rows = {}
  for i, key in ipairs(EVPanel.ORDER) do
    local wing = wingOf[key]
    rows[i] = { wing = wing, stat = key, name = state.names[wing], count = wings[wing] or 0 }
  end
  return rows
end

-- The footer's first line on a row: "Swift Wing: Speed +1 EV each."
function UI.each(state, row)
  if not row then return "" end
  local stat = (state.ui.stats or {})[row.wing] or "?"
  return UI.EACH:format(row.name or "?", stat)
end

-- The line at (1,16) under the menu.
function UI.description(state, row)
  local texts = state.ui.texts
  if not row then return clean(texts.cancel or "Don't use.") end
  local stat = (state.ui.stats or {})[row.wing] or "?"
  return (clean(texts.raises or "Raises {STRBUF}."):gsub("{STRBUF}", stat))
end

-- CheckEVCap's question.
function UI.applyText(state, quantity, clamped)
  local texts = state.ui.texts
  local body = clamped and (texts.only or "Only {NUM} will be\napplied. Proceed?")
    or (texts.will or "{NUM} will be\napplied. Proceed?")
  return (clean(body):gsub("{NUM}", tostring(quantity)))
end

-- SelectWingQuantity's steps.
function UI.step(quantity, max, dir)
  if dir == "up" then
    quantity = quantity + 1
    if quantity > max then quantity = 1 end
  elseif dir == "down" then
    quantity = quantity - 1
    if quantity < 1 then quantity = max end
  elseif dir == "left" then
    quantity = math.max(1, quantity - 10)
  elseif dir == "right" then
    quantity = math.min(max, quantity + 10)
  end
  return quantity
end

local Screen = {}
Screen.__index = Screen
Screen.isOpaque = true

function Screen:wantsFillScale() return true end

function Screen:playSfx(name)
  local data = self.game and self.game.data
  local ok, Sound = pcall(require, "src.core.Sound")
  if ok and data and data.audio and data.audio.sfx and data.audio.sfx[Sound.resolve(data, name)] then
    Sound.play(data, name)
  end
end

function Screen:close(after)
  if self.closed then return end
  self.closed = true
  local stack = self.game and self.game.stack
  if stack and stack:top() == self then stack:pop() end
  if after then after() end
end

function Screen:row() return self.rows[self.index] end

function Screen:choose()
  local row = self:row()
  if not row then return self:close() end
  if row.count <= 0 then
    self.phase = "none"
    return
  end
  self.wing = row.wing
  self.offer = self.WingCase.offer(row.count)
  self.quantity = 1
  self.phase = "qty"
end

function Screen:confirmQuantity()
  local Stats = self.Stats
  local key = self.WingCase.STATS[self.wing]
  local mon = self.mon
  local quantity, clamped = self.WingCase.evCap(mon.statExp, key, self.quantity, Stats)
  if clamped and quantity == 0 then
    -- `ld a, 1 / ret z`: WontHaveAnyEffectMessage, then the party.
    local text = clean(self.state.romText._ItemWontHaveEffectText or "It won't have any\neffect.")
    return self:close(function() self:partyText(text) end)
  end
  self.quantity = quantity
  self.question = UI.applyText(self.state, quantity, clamped)
  self.yes = true
  self.phase = "confirm"
end

function Screen:partyText(text)
  local party = self.party
  if party and party.showItemResult then party:showItemResult(nil, { text = text, delay = 0 }) end
end

function Screen:use()
  local mon, wing = self.mon, self.wing
  if not self.WingCase.use(self.game.save, mon, wing, self.quantity) then return self:close() end
  self.Identity.restat(mon, self.game.data)
  self:playSfx("Sfx_FullHeal")
  local def = self.game.data and self.game.data.pokemon and self.game.data.pokemon[mon.species]
  local species = (def and def.name) or mon.species or "?"
  local stat = (self.state.ui.stats or {})[wing] or "?"
  local body = clean(self.state.romText._ItemStatRoseText or "{STRBUF}'s\n{STRBUF} rose.")
  local i = 0
  self.rose = (body:gsub("{STRBUF}", function()
    i = i + 1
    return i == 1 and species or stat
  end))
  self.phase = "rose"
end

function Screen:update(_dt)
  local input = self.game and self.game.input
  if not input or self.closed then return end
  local function pressed(b) return input:wasPressed(b) end
  local phase = self.phase
  if phase == "menu" then
    if pressed("up") then
      self.index = math.max(1, self.index - 1)
    elseif pressed("down") then
      self.index = math.min(#self.rows, self.index + 1)
    elseif pressed("a") then
      self:playSfx("Sfx_ReadText2")
      self:choose()
    elseif pressed("b") then
      self:playSfx("Sfx_ReadText2")
      self:close()
    end
  elseif phase == "none" then
    if pressed("a") or pressed("b") then self:close() end
  elseif phase == "qty" then
    for _, dir in ipairs({ "up", "down", "left", "right" }) do
      if pressed(dir) then self.quantity = UI.step(self.quantity, self.offer, dir) end
    end
    if pressed("a") then
      self:confirmQuantity()
    elseif pressed("b") then
      self:close()
    end
  elseif phase == "confirm" then
    if pressed("up") then
      self.yes = true
    elseif pressed("down") then
      self.yes = false
    elseif pressed("a") then
      self:playSfx("Sfx_ReadText2")
      if self.yes then self:use() else self:close() end
    elseif pressed("b") then
      self:playSfx("Sfx_ReadText2")
      self:close()
    end
  elseif phase == "rose" then
    if pressed("a") or pressed("b") then self:close() end
  end
end

-- The two-line text box over the bottom of the screen (PrintText).
local function textBox(C, text)
  C.textbox(0, 12, 18, 4)
  local line = 14
  for part in tostring(text):gmatch("[^\n]+") do
    if line <= 16 then C.print(part, 1, line) end
    line = line + 2
  end
end

-- The screen's view: { name, level, evs, rows, index, phase, quantity,
-- mode } (Screen:view), and its draw list.
function UI.layout(state, view)
  local out = {}
  ExtrasBar.paper(out)
  local right = {}
  for _, row in ipairs(view.rows) do
    right[row.stat] = { text = "\xc3\x97" .. tostring(row.count), colour = row.count > 0 and ExtrasBar.COL.ink
      or ExtrasBar.COL.grey }
  end
  local Stats = require(ROOT .. "battle.Stats")
  local phase = view.phase
  EVPanel.layout(out, {
    evs = view.evs, cursor = view.index, total = Stats.evTotal(view.evs or {}), limit = view.limit,
    heads = UI.HEADS, right = right, qty = phase == "qty" and view.quantity or nil,
    hollow = phase == "confirm" or phase == "rose", hidden = view.evsHidden,
  })
  ExtrasBar.title(out, "X_WING")
  ExtrasBar.mon(out, { name = view.name, level = view.level })
  local row = view.rows[view.index]
  local texts = state.ui.texts or {}
  local lines
  if phase == "none" then
    lines = { clean(texts.none or "You don't have any."), UI.HELP.none }
  elseif phase == "qty" then
    lines = { clean(texts.howMany or "Use how many?"), UI.HELP.qty }
  else
    lines = { UI.each(state, row), UI.HELP.menu }
  end
  ExtrasBar.footer(out, lines)
  return out
end

function Screen:view()
  local mon = self.mon or {}
  local Stats = self.Stats
  local evs = Stats and Stats.isEVs and Stats.isEVs(mon.statExp) and mon.statExp or {}
  local def = self.game and self.game.data and self.game.data.pokemon and self.game.data.pokemon[mon.species]
  return {
    name = mon.nickname or (def and def.name) or mon.species or "?", level = mon.level,
    evs = evs, rows = self.rows, index = self.index, phase = self.phase, quantity = self.quantity,
    limit = Stats and Stats.evLimit and Stats.evLimit() or nil,
    -- The EV numbers need the Stat Scope (InfoUnlocks.lua).
    evsHidden = not require(ROOT .. "InfoUnlocks").has(self.game and self.game.save, "STAT_SCOPE"),
  }
end

function Screen:draw()
  local C = Chrome()
  local data = self.game and self.game.data
  if not self.partyCtx then
    local Party = require(ROOT .. "ui.Party")
    self.partyCtx = self.state.cache and Party.context(self.state.cache) or {}
  end
  ExtrasBar.draw(UI.layout(self.state, self:view()), {
    mini = function(d)
      require(ROOT .. "ui.Party").drawMini(self.partyCtx, self.mon, data and data.gen2Palettes, data, d.x, d.y)
    end,
  })
  local phase = self.phase
  if phase == "confirm" then
    textBox(C, self.question)
    local y = UI.YESNO
    C.box(y.left, y.top, y.width, y.height)
    C.print("Yes", y.left + 2, y.top + 1)
    C.print("No", y.left + 2, y.top + 3)
    C.cursor(y.left + 1, self.yes and y.top + 1 or y.top + 3)
  elseif phase == "rose" then
    textBox(C, self.rose)
  end
  love.graphics.setColor(1, 1, 1, 1)
end

function UI.newScreen(ctx, party, mon)
  local self = setmetatable({}, Screen)
  self.game, self.state, self.WingCase = ctx.game, ctx.state, ctx.WingCase
  self.Stats, self.Identity = ctx.Stats, ctx.Identity
  self.party, self.mon = party, mon
  self.rows = UI.rows(ctx.state, ctx.WingCase, ctx.game.save)
  self.index = 1
  self.phase = "menu"
  return self
end

-- WingCase: FixPlayerEVsAndStats, then the party.
function UI.open(ctx, pack)
  local game = ctx.game
  local save = pack.save or game.save
  local partyList = (save and save.party) or {}
  local romText = ctx.state.romText
  if #partyList == 0 then
    pack:showMessage(clean(romText.Text_YouDontHaveAPkmn or "You don't have a\nPokémon!"))
    return
  end
  local Stats, Identity = ctx.Stats, ctx.Identity
  for _, mon in ipairs(partyList) do
    if not mon.isEgg then
      if not Stats.isEVs(mon.statExp) then mon.statExp = Stats.evView(mon.statExp) end
      Stats.fixEVs(mon.statExp)
      Identity.restat(mon, game.data)
    end
  end
  local Screens = require("src.ui.Screens")
  local party
  party = Screens.push(game, "Gen2PartyMenu", {
    save = save,
    prompt = "useItem",
    onCancel = function()
      game.stack:pop()
      pack:rebuild()
    end,
    onChoose = function(_slot, mon)
      if not mon then return end
      if mon.isEgg then
        party:showItemResult(nil, { text = clean(romText._ItemCantUseOnEggText
          or "That can't be used\non an Egg."), delay = 0 })
        return
      end
      game.stack:push(UI.newScreen(ctx, party, mon))
    end,
  })
  return party
end

function UI.patch(state, WingCase, _Log, mod)
  local Items = require(ROOT .. "Items")
  local ctx = {
    state = state, WingCase = WingCase,
    Stats = require(ROOT .. "battle.Stats"), Identity = require(ROOT .. "battle.Identity"),
  }
  UI.ctx = ctx
  local id = Items.engineId("WING_CASE")
  -- The field pack's `item.use` (it wrapped
  -- PackMenu.useSelected before): the pack has already stored its cursor
  -- and turned away the give and the battle.  SELECT's use carries no pack
  -- and goes on to the engine, as before.
  mod.hooks:wrap("item.use", function(nextFn, game, battle, itemId, target, pack)
    if id and itemId == id and not battle and pack and game then
      ctx.game = game
      UI.open(ctx, pack)
      return
    end
    return nextFn(game, battle, itemId, target, pack)
  end, HookOrder.of("item.use", "WingCase"))
end

return UI
