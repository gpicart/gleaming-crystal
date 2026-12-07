-- The trade (docs/dev/moment-screens-plan.md, PR 4): the seven in-game
-- trades and the Wonder Trade.
--
-- The engine's TradeAnimView keeps its script, its timings, the tube, the
-- ball, the poof, the Game Boys, the sounds and the lines.  The cart:
--
--   * draws it under a teal "Trade" bar naming who the trade is with (the
--     Wonder Trade passes its own label), the scene moved 4 px down so the
--     bar covers none of it;
--   * draws the two stats panels as cards (name, gender, level, number, OT
--     and ID in the small font), sliding as the engine's do;
--   * closes it on one card with both Pokémon (decision 12): the one sent
--     in grey, the one received in colour with its level, gender, original
--     trainer and held item, and the farewell line.  B skips the animation
--     to that card; A or B closes it, and the engine's finish carries the
--     conversation on.
--
-- A patch of an engine module: docs/dev/cart-seams.md.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.TradeView"):gsub("ui%.TradeView$", "")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local MomentView = require(ROOT .. "ui.MomentView")

local TradeView = {}

TradeView.LABELS = {
  sent = "You sent", got = "You got", with = "with %s", lv = "Lv", ot = "OT %s", id = "ID %05d", no = "No.%03d",
  takeCare = "Take good care of %s!",
}
local TEXT = TradeView.LABELS

-- The engine's beats, by what each draws (src/ui/gen2/TradeAnim.lua).
TradeView.GIVE = { givemon_scroll = true, givemon_hold = true }
TradeView.TUBE = {
  tube_in = true, tube_hold = true, ball_rock = true, bulge = true, tube_in2 = true, tube_hold2 = true,
  tube_out = true, ball_wait = true,
}
TradeView.GET = { getmon_poof = true, getmon_hold = true, take_care = true }
TradeView.BOX = {
  sent_blank = true, sent_text = true, ot_sends_a = true, ot_sends_b = true, farewell_a = true, farewell_b = true,
  take_care = true,
}
TradeView.SCENE_Y = 4
TradeView.BALL_X, TradeView.BALL_Y = 80, 68
-- The stats panel: the engine's window at (24, 80), as a card.
TradeView.PANEL = { x = 24, y = 82, w = 112, h = 40 }
-- The closing card's two halves.
TradeView.HALF = { x = { 4, 84 }, y = 24, w = 72, h = 101 }
TradeView.GREY = { { 248, 248, 248 }, { 200, 202, 210 }, { 140, 144, 158 }, { 56, 60, 76 } }

local function mixed(s)
  s = tostring(s or "")
  if s:upper() ~= s then return s end
  return (s:lower():gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end
TradeView.mixed = mixed

-- ------------------------------------------------------------ the pieces

-- The bar: `label` ("Trade", or the Wonder Trade's own) and "with <partner>".
function TradeView.bar(out, label, partner)
  local note = partner and partner ~= "" and TEXT.with:format(mixed(partner)) or nil
  MomentView.bar(out, "trade", label, note and MonCard.fit(note, 150 - MomentView.tileWidth(label or "Trade") - 8))
end

-- One side's view: { name, gender, level, dex, ot, id, item }.  `mon` is the
-- party record (may be nil), `record` the engine's (TradeAnim.records).
function TradeView.side(mon, record, itemName)
  mon, record = mon or {}, record or {}
  local name = mon.nickname or mon.name or record.name or mon.species or record.species
  return {
    name = mixed(name), gender = mon.gender, level = tonumber(mon.level), dex = tonumber(record.dex),
    ot = mixed(record.otName or mon.otName or ""), id = tonumber(record.id or mon.otId) or 0,
    item = mon.item and (itemName or mixed((tostring(mon.item)):gsub("_", " "))) or nil,
    shiny = (mon.shiny or record.shiny) and true or false,
  }
end

-- "Lv12 ♂": the level and the gender mark as two entries from (x, y).
local function levelLine(out, side, x, y, colour)
  local lv = side.level and (TEXT.lv .. side.level) or ""
  if lv ~= "" then out[#out + 1] = { small = lv, x = x, y = y, colour = colour } end
  local mark, markColour = MonCard.gender(side.gender)
  if mark then
    local mx = x + (lv ~= "" and SmallFont.width(lv) + 3 or 0)
    out[#out + 1] = { small = mark, x = mx, y = y, colour = colour == MomentView.COL.grey and colour or markColour }
    return mx + SmallFont.width(mark)
  end
  return x + SmallFont.width(lv)
end

-- The stats panel in the engine's window place, at (dx, dy).
function TradeView.panel(side, dx, dy)
  local out = {}
  local C, P = MomentView.COL, TradeView.PANEL
  local x, y = P.x + (dx or 0), P.y + (dy or 0)
  MomentView.card(out, x, y, P.w, P.h, C.paper, MomentView.COLOURS.trade)
  local BattleCards = require(ROOT .. "ui.BattleCards")
  out[#out + 1] = { text = side.name or "", x = x + 6, y = y + 5, paper = C.paper, ink = C.ink }
  local nx = x + 6 + BattleCards.measure(side.name or "")
  if side.shiny then out[#out + 1] = { star = true, x = nx + 2, y = y + 5 } end
  if side.dex then
    local no = TEXT.no:format(side.dex)
    out[#out + 1] = { small = no, x = x + P.w - 6 - SmallFont.width(no), y = y + 6, colour = C.grey }
  end
  levelLine(out, side, x + 6, y + 17, C.ink)
  local ot = MonCard.fit(TEXT.ot:format(side.ot or ""), P.w - 60)
  out[#out + 1] = { small = ot, x = x + 6, y = y + 27, colour = C.grey }
  local id = TEXT.id:format(side.id or 0)
  out[#out + 1] = { small = id, x = x + P.w - 6 - SmallFont.width(id), y = y + 27, colour = C.grey }
  return out
end

-- The closing card.  view: given, received (sides), partner, label, line.
function TradeView.card(view)
  local out = {}
  local C, H, teal = MomentView.COL, TradeView.HALF, MomentView.COLOURS.trade
  out[#out + 1] = { rect = C.paper, x = 0, y = 0, w = MomentView.W, h = MomentView.H }
  TradeView.bar(out, view.label, view.partner)
  local BattleCards = require(ROOT .. "ui.BattleCards")
  for i, key in ipairs({ "given", "received" }) do
    local side, x, got = view[key] or {}, H.x[i], i == 2
    MomentView.card(out, x, H.y, H.w, H.h, got and C.paper or C.panel, got and teal or C.rule, false)
    out[#out + 1] = { small = got and TEXT.got or TEXT.sent, x = x + 5, y = H.y + 4, colour = got and teal or C.grey }
    out[#out + 1] = { call = "pic", side = key, x = x + 8, y = H.y + 12 }
    local name = side.name or ""
    if BattleCards.measure(name) > H.w - 8 then name = name:sub(1, 7) end
    out[#out + 1] = { text = name, x = x + 5, y = H.y + 71, paper = got and C.paper or C.panel,
      ink = got and C.ink or C.grey }
    local lx = levelLine(out, side, x + 5, H.y + 81, got and C.ink or C.grey)
    if got then
      local ot = MonCard.fit(TEXT.ot:format(side.ot or ""), x + H.w - 4 - lx - 6)
      out[#out + 1] = { small = ot, x = x + H.w - 4 - SmallFont.width(ot), y = H.y + 81, colour = C.grey }
      if side.item then
        MonCard.glyph(out, MonCard.POUCH, x + 5, H.y + 90, C.grey)
        out[#out + 1] = { small = MonCard.fit(side.item, H.w - 18), x = x + 12, y = H.y + 90, colour = C.ink }
      end
    end
  end
  out[#out + 1] = { call = "arrow", x = 77, y = 66, colour = teal }
  local line = view.line or TEXT.takeCare:format((view.received or {}).name or "")
  out[#out + 1] = { small = MonCard.fit(line, 150 - SmallFont.width(MomentView.NEXT) - 6), x = 6, y = 132,
    colour = C.ink }
  out[#out + 1] = { small = MomentView.NEXT, x = 156 - SmallFont.width(MomentView.NEXT), y = 132,
    colour = C.outline }
  return out
end

-- The farewell line from the engine's "take good care" lines, or ours.
function TradeView.farewell(lines, name)
  if type(lines) == "table" and #lines > 0 then
    local s = table.concat(lines, " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if s ~= "" then return s end
  end
  return TEXT.takeCare:format(name or "")
end

-- ------------------------------------------------------------ the patches

local function drawTriangle(d)
  local G = love.graphics
  local c = d.colour
  G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
  G.polygon("fill", d.x, d.y, d.x, d.y + 12, d.x + 6, d.y + 6)
  G.setColor(1, 1, 1, 1)
end

function TradeView.apply(_mod, cache, Log)
  local okT, TradeAnimView = Patch.require("src.ui.gen2.TradeAnim")
  if not (okT and type(TradeAnimView) == "table" and TradeAnimView.drawPanel) then
    if Log then Log.say("trade screen: no TradeAnim in the engine") end
    return false
  end
  local Anim = require("src.core.gen2.TradeAnim")
  local Chrome = require("src.ui.gen2.Chrome")
  local Palettes = require("src.world.gen2.Palettes")
  local items

  local function itemName(id)
    if not id then return nil end
    if not items then
      local ok, value = pcall(function() return cache:data("items") end)
      items = ok and type(value) == "table" and value or {}
    end
    local item = items[id]
    return item and item.name and mixed(item.name) or nil
  end

  local function sideOf(self, key)
    local mon = key == "given" and self.cartGiven or self.cartReceived
    return TradeView.side(mon, key == "given" and self.give or self.get, itemName(mon and mon.item))
  end

  local new = Patch.original(TradeAnimView, "new")
  Patch.wrap(TradeAnimView, "new", function(game, opts, ...)
    local self = new(game, opts, ...)
    opts = opts or {}
    self.cartGiven, self.cartReceived, self.cartLabel = opts.given, opts.received, opts.cartLabel
    return self
  end)

  local finish = Patch.original(TradeAnimView, "finish")
  Patch.wrap(TradeAnimView, "finish", function(self, ...)
    if not self.cartCarded and not self.done then
      self.cartCarded = true
      local ok, view = pcall(function()
        local received = sideOf(self, "received")
        local okL, lines = pcall(self.lines, self, "take_care")
        return { given = sideOf(self, "given"), received = received, partner = self.get and self.get.senderName,
          label = self.cartLabel, line = TradeView.farewell(okL and lines or nil, received.name) }
      end)
      if ok then
        self.cartCardView, self.picAnim = view, nil
        return
      end
      if Log then Log.say("trade card: %s", tostring(view)) end
    end
    return finish(self, ...)
  end)

  local update = Patch.original(TradeAnimView, "update")
  Patch.wrap(TradeAnimView, "update", function(self, dt, ...)
    if self.done then return end
    local input = self.game and self.game.input
    if self.cartCardView then
      if input and (input:wasPressed("a") or input:wasPressed("b")) then finish(self) end
      return
    end
    if input and input:wasPressed("b") then return self:finish() end
    return update(self, dt, ...)
  end)

  Patch.replace(TradeAnimView, "drawStats", function(self, record, offset)
    local key = record == self.give and "given" or "received"
    MomentView.draw(TradeView.panel(sideOf(self, key), offset or 0, 0))
  end)

  local function picOf(self, key)
    local record = key == "given" and self.give or self.get
    local image, trueColor = self:pic(record)
    local colours = key == "given" and TradeView.GREY
      or Palettes.monColors(self.palettes, record.species, record.shiny)
    return image, colours, trueColor and key ~= "given"
  end

  Patch.replace(TradeAnimView, "drawPanel", function(self)
    local G = love.graphics
    Chrome.clear()
    if self.cartCardView then
      MomentView.draw(TradeView.card(self.cartCardView), {
        pic = function(d)
          local image, colours, trueColor = picOf(self, d.side)
          MomentView.drawPic(image, nil, nil, colours, trueColor, d.x, d.y)
        end,
        arrow = drawTriangle,
      })
      G.setColor(1, 1, 1, 1)
      return
    end
    local id = (self.beat or {}).id
    local t = self.offset or 0
    local Font = require("src.render.Font")
    local wasBattle = Font.useBattleExtra(true)
    G.push()
    G.translate(0, TradeView.SCENE_Y)
    if TradeView.GIVE[id] then
      local offset = (id == "givemon_scroll") and Anim.givemonOffset(t) or 0
      self:drawPic(self.give, offset)
      G.pop()
      self:drawStats(self.give, offset)
      G.push()
    elseif TradeView.TUBE[id] then
      self:drawTubeBeat(id, t)
    elseif TradeView.GET[id] then
      self:drawPic(self.get, 0)
      if id == "getmon_poof" then self:drawPoof(TradeView.BALL_X, TradeView.BALL_Y, t) end
      if id == "getmon_hold" then
        G.pop()
        self:drawStats(self.get, 0)
        G.push()
      end
    else
      -- The pans keep the engine's places: their strip ends at the screen's
      -- foot, so only the Game Boy's top edge is under the bar.
      G.pop()
      local pan = Anim.pan(id, t)
      if pan then self:drawPanBeat(id, t, pan) end
      G.push()
    end
    G.pop()
    if TradeView.BOX[id] then
      Chrome.box(0, 12, 20, 6)
      for index, line in ipairs(self:lines(id) or {}) do Chrome.print(line, 1, 14 + (index - 1) * 2) end
    end
    Font.useBattleExtra(wasBattle)
    local out = {}
    TradeView.bar(out, self.cartLabel, self.get and self.get.senderName)
    MomentView.draw(out)
    G.setColor(1, 1, 1, 1)
  end)

  if Log then Log.say("trade screen: the bar, the panels as cards, the closing card") end
  return true
end

return TradeView
