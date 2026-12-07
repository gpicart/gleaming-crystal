-- The Candy Jar's screen: engine/items/item_effects.asm
-- CandyJar and CandyJar_MonSelected, over the engine's party menu.
--
--   UseItem_SelectMon_Loop   "Use on which <PK><MN>?"; an Egg is refused and
--                            the party stays; every pick comes back to it, B
--                            goes to the pack
--   MON_LEVEL = MAX_LEVEL    WontHaveAnyEffectMessage, then the party
--   .CandyMenu               a full screen in the extras' look
--                            (docs/dev/extras-plan.md, PR 1, decisions
--                            4-7): five cards, XS to XL, each with the
--                            candy's icon, its name, "Gives N Exp." and the
--                            count (grey at zero); no Cancel row, B leaves.
--                            The mon in the bar; the footer has its level,
--                            its experience bar and the level the picked
--                            candy reaches (new: UI.reach)
--   .DisplayCandyDesc        the card's second line
--   .YouDontHaveAny          the footer, a press, then the party
--   SelectCandyQuantity      the quantity on the picked card: up and down
--                            wrap between 1 and the offer (at most 99), left
--                            and right move by 10; the footer reads the
--                            level that many reach
--   CalcCandies              "N will be applied. Proceed?" (or "Only N...")
--                            in the text box, the yes/no at (14,7)
--   the use                  the candies out, the exp in (capped at the max
--                            level's); no new level is the party again
--                            without a word; a new level is the stats, the
--                            happiness, "<mon> grew to level N!" with its
--                            fanfare, PrintStatDifferences' box (each
--                            stat and "+" what it gained, then the stats
--                            alone, a press each), the moves of every level
--                            passed and the evolution (Game2:afterRareCandy,
--                            the engine's Rare Candy tail)
--
-- The strings are the ROM's (candy_ui.lua, wing_ui.lua for the shared
-- XWillBeAppliedText and rom_text.lua).
local MODULE = ...
local ROOT = (MODULE or ""):gsub("ui%.CandyJar$", "")
local HookOrder = require(ROOT .. "HookOrder")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")
local SmallFont = require(ROOT .. "ui.SmallFont")

local UI = {}

UI.CARD_Y, UI.CARD_H, UI.ICON_X, UI.TEXT_X = 21, 19, 6, 32
UI.REACHES, UI.NO_LEVEL, UI.ONE, UI.TO = "%s: reaches Lv%d", "%s: no new level", "One %s", "%d to Lv%d"
UI.YESNO = { left = 14, top = 7, width = 6, height = 5 }

local function Chrome() return require("src.ui.gen2.Chrome") end

local function clean(text)
  return ((text or ""):gsub("{PROMPT}", ""):gsub("{DONE}", ""):gsub("%s+$", ""))
end

-- The rows: the five sizes (no Cancel: B leaves).
function UI.rows(CandyJar, save)
  local candies = CandyJar.amounts(save) or {}
  local rows = {}
  for i = 1, CandyJar.COUNT do
    rows[i] = { kind = i, name = CandyJar.SHORT[i], count = candies[i] or 0 }
  end
  return rows
end

-- The level `exp` more experience takes the mon to (capped as the use
-- caps it), and the experience it then has.  `Mon` is the engine's Mon,
-- `growth` its curve.
function UI.reach(Mon, growth, mon, exp, maxLevel)
  local maxExp = Mon.experienceForLevel(growth, maxLevel)
  local total = math.min((mon.experience or 0) + (exp or 0), maxExp)
  return math.min(Mon.levelForExperience(growth, total), maxLevel), total
end

-- The footer's experience line: { level, frac (of the level's bar), text
-- ("380 to Lv13", nil at the top) }.
function UI.expLine(Mon, growth, mon, maxLevel)
  local level = mon.level or 1
  if level >= maxLevel then return { level = level, frac = 1 } end
  local lo = Mon.experienceForLevel(growth, level)
  local hi = Mon.experienceForLevel(growth, level + 1)
  local exp = mon.experience or lo
  local frac = hi > lo and math.max(0, math.min(1, (exp - lo) / (hi - lo))) or 0
  return { level = level, frac = frac, text = UI.TO:format(math.max(0, hi - exp), level + 1) }
end

-- The footer's preview: "One Exp.Candy S: reaches Lv14", "×5 ...".
function UI.preview(name, quantity, level, reached)
  local who = quantity and quantity > 1 and ("\xc3\x97" .. quantity .. " " .. name) or UI.ONE:format(name)
  if reached > level then return UI.REACHES:format(who, reached) end
  return UI.NO_LEVEL:format(who)
end

-- The line at (1,16) under the menu.
function UI.description(state, CandyJar, row)
  local texts = state.ui.texts
  if not row then return clean(texts.cancel or "Don't use.") end
  local amount = CandyJar.AMOUNTS[row.kind] or 0
  return (clean(texts.givesExp or "Gives {NUM} Exp."):gsub("{NUM}", tostring(amount)))
end

-- XWillBeAppliedText / OnlyXWillBeAppliedText.
function UI.applyText(state, quantity, clamped)
  local texts = state.applyTexts or {}
  local body = clamped and (texts.only or "Only {NUM} will be\napplied. Proceed?")
    or (texts.will or "{NUM} will be\napplied. Proceed?")
  return (clean(body):gsub("{NUM}", tostring(quantity)))
end

-- _GrewToLevelText.
function UI.grewText(state, name, level)
  local body = clean(state.romText._GrewToLevelText or "{STRBUF} grew to\nlevel {NUM}!")
  return (body:gsub("{STRBUF}", function() return name end):gsub("{NUM}", tostring(level)))
end

-- PrintStatDifferences (ui/StatDiff.lua, shared with the battle's).
local StatDiff = require(ROOT .. "ui.StatDiff")
UI.STAT_ROWS = StatDiff.ROWS
UI.statDifferences = StatDiff.rows
local statsOf = StatDiff.statsOf

-- The stats box over the party, with the level line still under it.
local StatsBox = {}
StatsBox.__index = StatsBox
StatsBox.isOpaque = false
function StatsBox:wantsFillScale() return true end
function StatsBox:update(_dt)
  local input = self.game and self.game.input
  if not input or self.closed then return end
  if input:wasPressed("a") or input:wasPressed("b") then
    if self.phase == "diff" then
      self.phase = "totals"
    else
      self.closed = true
      local stack = self.game.stack
      if stack and stack:top() == self then stack:pop() end
      if self.onDone then self.onDone() end
    end
  end
end
function StatsBox:draw()
  local C = Chrome()
  C.textbox(0, 12, 18, 4)
  local line = 14
  for part in tostring(self.text or ""):gmatch("[^\n]+") do
    if line <= 16 then C.print(part, 1, line) end
    line = line + 2
  end
  StatDiff.draw(self.rows, self.width, self.phase)
end

function UI.newStatsBox(game, old, new, text, onDone)
  local self = setmetatable({}, StatsBox)
  self.game, self.text, self.onDone = game, text, onDone
  self.rows, self.width = UI.statDifferences(old, new)
  self.phase = "diff"
  return self
end

local function WingUI() return require(ROOT .. "ui.WingCase") end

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

function Screen:growth()
  local Mon = require("src.battle.gen2.Mon")
  local data = self.game.data
  local def = data and data.pokemon and data.pokemon[self.mon.species]
  return Mon, Mon.growthFor(data, def and def.growthRate), def
end

function Screen:choose()
  local row = self:row()
  if not row then return self:close() end
  if row.count <= 0 then
    self.phase = "none"
    return
  end
  self.kind = row.kind
  self.offer = self.CandyJar.offer(row.count)
  self.quantity = 1
  self.phase = "qty"
end

function Screen:confirmQuantity()
  local Mon, growth = self:growth()
  local maxExp = Mon.experienceForLevel(growth, self.CandyJar.MAX_LEVEL)
  local used = self.CandyJar.calc(self.mon.experience or 0, maxExp, self.kind, self.quantity)
  local clamped = used ~= self.quantity
  self.quantity = used
  self.question = UI.applyText(self.state, used, clamped)
  self.yes = true
  self.phase = "confirm"
end

function Screen:use()
  local game, mon = self.game, self.mon
  local Mon, growth, def = self:growth()
  local before, after = self.CandyJar.use(game.save, mon, self.kind, self.quantity, Mon, growth)
  if not before then return self:close() end
  if after == before then return self:close() end
  mon.level = after
  local old = statsOf(mon)
  self.Identity.restat(mon, game.data)
  local new = statsOf(mon)
  local ok, Happiness = pcall(require, "src.core.gen2.Happiness")
  if ok and Happiness.change then
    Happiness.change(mon, "USEDVITAMIN")
    Happiness.change(mon, "GAINLEVEL")
  end
  local name = mon.nickname or (def and def.name) or mon.species or "?"
  -- The mon's own record (its form's; under MOVESETS GLEAMING with its
  -- line's rows, InheritedMoves.lua).
  local okI, InheritedMoves = pcall(require, ROOT .. "InheritedMoves")
  local learnset = okI and InheritedMoves.defFor(game.data, mon) or def
  local learned = self.CandyJar.learned(learnset, before, after)
  local party = self.party
  local text = UI.grewText(self.state, name, after)
  local function tail()
    if game.afterRareCandy then game:afterRareCandy(mon, { learned = learned }) end
  end
  local function stats()
    game.stack:push(UI.newStatsBox(game, old, new, text, tail))
  end
  self:close(function()
    if not (party and party.showItemResult) then return stats() end
    party:showItemResult(nil, { text = text, sfx = "Sfx_DexFanfare5079", delay = 0, onDone = stats })
  end)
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
      if pressed(dir) then self.quantity = WingUI().step(self.quantity, self.offer, dir) end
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

-- view: { name, level, rows, index, phase, quantity, names (the candies'
-- item names), exp = UI.expLine, preview (the footer's second line) }.
function UI.layout(state, CandyJar, view)
  local out = {}
  local COL = ExtrasBar.COL
  ExtrasBar.paper(out)
  local phase = view.phase
  for i, row in ipairs(view.rows) do
    local y = UI.CARD_Y + (i - 1) * UI.CARD_H
    local hot = i == view.index
    if hot then
      ExtrasBar.hot(out, y, UI.CARD_H, phase == "confirm")
    elseif i > 1 and i - 1 ~= view.index then
      ExtrasBar.rule(out, y)
    end
    local paper = hot and COL.picked or COL.paper
    local empty = row.count <= 0
    out[#out + 1] = { call = "icon", x = UI.ICON_X, y = y, kind = row.kind, paper = paper, h = UI.CARD_H }
    local name = (view.names or {})[row.kind] or row.name
    out[#out + 1] = { text = name, x = UI.TEXT_X, y = y + 2, paper = paper, ink = empty and COL.grey or COL.ink }
    out[#out + 1] = { small = UI.description(state, CandyJar, row), x = UI.TEXT_X, y = y + 11,
      colour = hot and COL.pickedGrey or COL.grey }
    if hot and phase == "qty" then
      ExtrasBar.quantity(out, view.quantity, ExtrasBar.RIGHT, y + 4)
    else
      local count = "\xc3\x97" .. tostring(row.count)
      out[#out + 1] = { small = count, x = ExtrasBar.RIGHT - SmallFont.width(count), y = y + 6,
        colour = empty and COL.grey or COL.ink }
    end
  end
  ExtrasBar.title(out, "X_CANDY")
  ExtrasBar.mon(out, { name = view.name, level = view.level })
  local texts = state.ui.texts or {}
  local second = view.preview
  if phase == "none" then second = clean(texts.none or "You don't have any.") end
  ExtrasBar.footer(out, { nil, second })
  -- The first line: the level, the experience bar, what is left to the next.
  local e = view.exp or { level = view.level or 1, frac = 0 }
  local y0 = ExtrasBar.FOOT_Y + 4
  local lv = "Lv" .. tostring(e.level)
  out[#out + 1] = { small = lv, x = 5, y = y0, colour = COL.ink }
  local bx = 5 + 22
  out[#out + 1] = { rect = COL.rule, x = bx, y = y0 + 1, w = 62, h = 5, r = 2 }
  local fill = math.floor(60 * (e.frac or 0) + 0.5)
  if fill > 0 then out[#out + 1] = { rect = COL.blue, x = bx + 1, y = y0 + 2, w = fill, h = 3 } end
  if e.text then ExtrasBar.right(out, e.text, ExtrasBar.RIGHT, y0, COL.grey) end
  return out
end

function Screen:view()
  local mon = self.mon or {}
  local Mon, growth, def = self:growth()
  local max = self.CandyJar.MAX_LEVEL
  local row = self:row()
  local preview
  if row then
    local quantity = self.phase == "qty" and self.quantity or 1
    local reached = UI.reach(Mon, growth, mon, (self.CandyJar.AMOUNTS[row.kind] or 0) * quantity, max)
    preview = UI.preview((self.state.names or {})[row.kind] or row.name, quantity, mon.level or 1, reached)
  end
  return {
    name = mon.nickname or (def and def.name) or mon.species or "?", level = mon.level,
    rows = self.rows, index = self.index, phase = self.phase, quantity = self.quantity,
    names = self.state.names, exp = UI.expLine(Mon, growth, mon, max), preview = preview,
  }
end

-- A candy's icon (candy_ui's ExpCandyIconPointers and ExpCandyIconPalette,
-- drawn as the bag draws an item's: ui/Pack.lua), cropped to its card.
function Screen:drawIcon(d)
  local Pack = require(ROOT .. "ui.Pack")
  local ui = self.state.ui or {}
  local label = (ui.icons or {})[d.kind]
  if not (Pack.iconLabel and label and ui.colors) then return end
  local G = love.graphics
  local sx, sy = G.transformPoint(d.x, d.y)
  local ex, ey = G.transformPoint(d.x + 24, d.y + d.h)
  local px, py, pw, ph = G.getScissor()
  G.intersectScissor(math.floor(sx), math.floor(sy), math.max(1, math.ceil(ex - sx)), math.max(1, math.ceil(ey - sy)))
  Pack.iconLabel(label, ui.colors, d.x, d.y - 2, d.paper)
  if px then G.setScissor(px, py, pw, ph) else G.setScissor() end
end

function Screen:draw()
  local C = Chrome()
  local data = self.game and self.game.data
  if not self.partyCtx then
    local Party = require(ROOT .. "ui.Party")
    self.partyCtx = self.state.cache and Party.context(self.state.cache) or {}
  end
  ExtrasBar.draw(UI.layout(self.state, self.CandyJar, self:view()), {
    mini = function(d)
      require(ROOT .. "ui.Party").drawMini(self.partyCtx, self.mon, data and data.gen2Palettes, data, d.x, d.y)
    end,
    icon = function(d) self:drawIcon(d) end,
  })
  if self.phase == "confirm" then
    textBox(C, self.question)
    local y = UI.YESNO
    C.box(y.left, y.top, y.width, y.height)
    C.print("Yes", y.left + 2, y.top + 1)
    C.print("No", y.left + 2, y.top + 3)
    C.cursor(y.left + 1, self.yes and y.top + 1 or y.top + 3)
  end
  love.graphics.setColor(1, 1, 1, 1)
end

function UI.newScreen(ctx, party, mon)
  local self = setmetatable({}, Screen)
  self.game, self.state, self.CandyJar = ctx.game, ctx.state, ctx.CandyJar
  self.Identity = ctx.Identity
  self.party, self.mon = party, mon
  self.rows = UI.rows(ctx.CandyJar, ctx.game.save)
  self.index = 1
  self.phase = "menu"
  return self
end

-- CandyJar: FixPlayerEVsAndStats, then the party.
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
      if (mon.level or 1) >= ctx.CandyJar.MAX_LEVEL then
        party:showItemResult(nil, { text = clean(romText._ItemWontHaveEffectText
          or "It won't have any\neffect."), delay = 0 })
        return
      end
      game.stack:push(UI.newScreen(ctx, party, mon))
    end,
  })
  return party
end

function UI.patch(state, CandyJar, Log, mod)
  local Items = require(ROOT .. "Items")
  local ctx = {
    state = state, CandyJar = CandyJar,
    Stats = require(ROOT .. "battle.Stats"), Identity = require(ROOT .. "battle.Identity"),
  }
  UI.ctx = ctx
  local id = Items.engineId("CANDY_JAR")
  if not id then
    if Log then Log.say("candy jar: no CANDY_JAR item, the jar does not open") end
    return false
  end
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
  end, HookOrder.of("item.use", "CandyJar"))
  return true
end

return UI
