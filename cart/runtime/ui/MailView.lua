-- The mail, drawn in the bag's look (docs/dev/services-plan.md, PR 3).
--
-- The engine keeps the model of each screen: MailRead (a letter), MailboxMenu
-- (the bedroom PC's MAILBOX, its submenu and questions).  This module draws:
--
--   the letter   the bag's bar with a pink tile, "Mail" and the stationery's
--                name; a white sheet on the stationery's paper colour,
--                ruled, the message in the ROM's two lines of sixteen in the
--                game's font, "From" and the author at the bottom right, the
--                item's icon at the bottom left; the holder's mini and name
--                under the sheet when the letter is read from the party.
--                The ten stationeries' art is not in the cache (decision 12)
--   the mailbox  the bag's cards, five in view: the mail's icon, the author,
--                the start of the message in the small font; "3/10" in the
--                bar.  The engine's submenu, lines and yes/no are drawn by
--                the engine over the cards (decision 13)
--   writing      (PR 4) the bar as the letter's; a card with the holder's
--                mini and the letter's two lines of sixteen cells; the
--                mail's ten by five board on the naming screen's keys and
--                its three buttons (ui/Naming.lua's painters, shared).  The
--                engine's MailCompose keeps its input whole (decision 14)
--
-- The pure parts (the sheet, the cards, the scroll, the writing screen's
-- draw list) work without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.MailView"):gsub("ui%.MailView$", "")
local BagView = require(ROOT .. "ui.BagView")
local SmallFont = require(ROOT .. "ui.SmallFont")

local MailView = {}

MailView.TITLE, MailView.BOX_TITLE = "Mail", "Mailbox"
MailView.FROM = "From"
MailView.HELD_BY = "Held by "
MailView.CAPACITY = 10
MailView.ROWS = 5
MailView.SHEET = { x = 6, y = 27, w = 148, h = 93 }
MailView.LINE_X, MailView.LINE_Y, MailView.LINE_STEP = 16, 42, 14
MailView.PREVIEW_W = 118
-- The paper colour of each stationery (the cart's: the art is not in the
-- cache), by the mail item's id.
MailView.PAPER = {
  FLOWER_MAIL = { 248, 224, 228 }, SURF_MAIL = { 208, 228, 248 }, LITEBLUEMAIL = { 216, 236, 248 },
  PORTRAITMAIL = { 244, 232, 200 }, LOVELY_MAIL = { 248, 212, 224 }, EON_MAIL = { 232, 220, 244 },
  MORPH_MAIL = { 228, 220, 248 }, BLUESKY_MAIL = { 204, 232, 248 }, MUSIC_MAIL = { 220, 240, 212 },
  MIRAGE_MAIL = { 248, 240, 204 },
}
MailView.DEFAULT_PAPER = { 244, 232, 200 }
MailView.COLOURS = { pink = { 232, 104, 152 }, rule = { 232, 208, 216 }, shadow = { 150, 140, 120 } }

-- The stationery's name: the item's, else its id in words.
function MailView.itemName(items, id)
  local def = items and items[id]
  if def and def.name then return def.name end
  local s = tostring(id or ""):gsub("_", " "):lower()
  return (s:gsub("(%a)([%w]*)", function(a, b) return a:upper() .. b end))
end

-- What a letter shows: { lines = { top, bottom }, author, paper, item,
-- name, holder }.  `lines(entry)` is the engine's Mail.lines.
function MailView.sheet(entry, opts)
  opts = opts or {}
  entry = entry or {}
  local top, bottom = "", ""
  if opts.lines then top, bottom = opts.lines(entry) end
  local out = { lines = {}, author = entry.author or "", item = entry.type,
    paper = MailView.PAPER[entry.type or ""] or MailView.DEFAULT_PAPER,
    name = MailView.itemName(opts.items, entry.type), holder = opts.holder }
  if top and top ~= "" then out.lines[#out.lines + 1] = top end
  if bottom and bottom ~= "" then out.lines[#out.lines + 1] = bottom end
  return out
end

-- A letter's message on one line, for a card's preview.
function MailView.plain(message)
  return (tostring(message or ""):gsub("[\n\f]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- The mailbox's cards in view: { index, entry, author, preview, item, y,
-- picked }.
function MailView.cards(menu, box)
  local out = {}
  for k = 1, MailView.ROWS do
    local i = (menu.scroll or 0) + k
    local entry = box[i]
    if not entry then break end
    local preview = SmallFont.fit(MailView.plain(entry.message), MailView.PREVIEW_W)
    out[#out + 1] = { index = i, entry = entry, author = entry.author or "", preview = preview, item = entry.type,
      y = BagView.CARD_Y + (k - 1) * BagView.CARD_H, picked = i == menu.index }
  end
  return out
end

-- The engine's clampIndex on five rows (the mart's rule).
function MailView.clampIndex(menu, total)
  if total == 0 then
    menu.index, menu.scroll = 1, 0
    return
  end
  if menu.index > total then menu.index = total end
  if menu.index < 1 then menu.index = 1 end
  if menu.index <= menu.scroll then
    menu.scroll = menu.index - 1
  elseif menu.index > menu.scroll + MailView.ROWS then
    menu.scroll = menu.index - MailView.ROWS
  end
  menu.scroll = math.max(0, math.min(menu.scroll, math.max(0, total - MailView.ROWS)))
end

-- "3/10".
function MailView.count(total)
  return ("%d/%d"):format(total, MailView.CAPACITY)
end

-- ------------------------------------------------------------ writing

MailView.WRITE = {
  card = { x = 3, y = 23, w = 154, h = 31 }, mini = { x = 7, y = 26 },
  lineX = 26, lineY = { 27, 41 }, cell = 8, lineLength = 16,
  keyX = 6, keyY = 57, keyW = 13, keyH = 12, keyDX = 15, keyDY = 14, cols = 10, rows = 5,
  buttonY = 129, buttonH = 13, buttonW = 48, buttonX = { 6, 56, 106 },
}
MailView.NAVY = { 32, 40, 64 }
MailView.WRITE_BUTTONS = {
  { label = "lower", hint = "SEL", colour = MailView.NAVY, hintColour = { 196, 204, 224 } },
  { label = "Del", hint = "B", colour = MailView.NAVY, hintColour = { 196, 204, 224 } },
  { label = "End", hint = "START", colour = { 56, 160, 88 } },
}

-- What the writing screen shows, from the engine's MailCompose: { chars,
-- lower, rows, row, col, bottom (1..3 on the strip, else nil), holder,
-- item }.  `characters` is the engine's Mail.characters.
function MailView.writeState(menu, characters)
  local bottom = menu.row == 5 and menu.bottomTarget and menu:bottomTarget() or nil
  return { chars = characters(menu.text or ""), lower = menu.lower, rows = menu:rows(), row = menu.row,
    col = menu.col, bottom = bottom, holder = menu.cartHolder, item = menu.cartItem }
end

function MailView.keyRect(col, row)
  local W = MailView.WRITE
  return { x = W.keyX + col * W.keyDX, y = W.keyY + row * W.keyDY, w = W.keyW, h = W.keyH }
end

-- The writing screen below the bar as a draw list (ui/MonCard.lua's
-- format; { call = "glyph" } and { call = "mini" } for the game's font and
-- the holder).
function MailView.writeLayout(state)
  local Naming = require(ROOT .. "ui.Naming")
  local NC = Naming.COLOURS
  local W = MailView.WRITE
  local out = {}
  local c = W.card
  Naming.box(out, c.x, c.y, c.w, c.h, NC.key, NC.navy, 3)
  if state.holder then out[#out + 1] = { call = "mini", x = W.mini.x, y = W.mini.y, mon = state.holder } end
  local chars = state.chars or {}
  for line = 1, 2 do
    for i = 1, W.lineLength do
      local index = (line - 1) * W.lineLength + i
      local x, y = W.lineX + (i - 1) * W.cell, W.lineY[line]
      local ch = chars[index]
      if ch then
        out[#out + 1] = { call = "glyph", ch = ch, x = x, y = y, paper = NC.key, ink = NC.ink, entry = index }
      elseif index == #chars + 1 then
        out[#out + 1] = { rect = NC.outline, x = x, y = y + 8, w = 7, h = 2, next = index }
      else
        out[#out + 1] = { rect = NC.rule, x = x, y = y + 9, w = 7, h = 1 }
      end
    end
  end
  local rows = state.rows or {}
  for r = 1, W.rows do
    local line = rows[r] or {}
    for col = 1, W.cols do
      local ch = line[col]
      if ch == "" or ch == " " then ch = nil end -- the ROM's blanks type nothing
      local picked = not state.bottom and state.row == r - 1 and state.col == col - 1
      Naming.key(out, MailView.keyRect(col - 1, r - 1), ch, picked)
    end
  end
  for t, b in ipairs(MailView.WRITE_BUTTONS) do
    if t == 1 then
      b = { label = state.lower and "UPPER" or "lower", hint = b.hint, colour = b.colour, hintColour = b.hintColour }
    end
    Naming.button(out, { x = W.buttonX[t], y = W.buttonY, w = W.buttonW, h = W.buttonH }, b, state.bottom == t)
  end
  return out
end

-- ------------------------------------------------------------ drawing

local COL = BagView.COLOURS
local MC = MailView.COLOURS
local function P() return BagView.paint end

function MailView.drawBar(title, right)
  local p = P()
  p.fill(COL.bar, 0, 0, BagView.W, BagView.BAR_H)
  p.fill(COL.barRule, 0, BagView.BAR_H - 1, BagView.W, 1)
  local w = BagView.NAME_DX + SmallFont.width(title) + 5
  BagView.drawTile("MAIL", BagView.BAR_X, BagView.TILE_Y, w, true, nil, title)
  if right then SmallFont.print(right, BagView.RIGHT - SmallFont.width(right), 6, COL.dimGlyph) end
end

-- ctx.icon(itemId, x, y, paper), ctx.mini(mon, x, y, paper), ctx.monName(mon).
function MailView.drawSheet(s, ctx)
  local p = P()
  p.fill(s.paper, 0, 0, BagView.W, BagView.H)
  MailView.drawBar(MailView.TITLE, s.name)
  local b = MailView.SHEET
  p.fill(MC.shadow, b.x + 1, b.y + 2, b.w, b.h, 4)
  p.fill(COL.bar, b.x, b.y, b.w, b.h, 4)
  p.fill(COL.paper, b.x + 1, b.y + 1, b.w - 2, b.h - 2, 3)
  for i = 0, 3 do p.fill(MC.rule, b.x + 8, 52 + i * MailView.LINE_STEP, b.w - 16, 1) end
  for i, line in ipairs(s.lines) do
    p.text(line, MailView.LINE_X, MailView.LINE_Y + (i - 1) * MailView.LINE_STEP, COL.paper, COL.ink)
  end
  if ctx and ctx.icon and s.item then ctx.icon(s.item, b.x + 6, b.y + 63, COL.paper) end
  if s.author ~= "" then
    local right = b.x + b.w - 8
    SmallFont.print(MailView.FROM, right - SmallFont.width(MailView.FROM), b.y + 70, COL.grey)
    p.text(s.author, right - p.textWidth(s.author), b.y + 79, COL.paper, COL.ink)
  end
  if s.holder and ctx then
    if ctx.mini then ctx.mini(s.holder, 6, 124, s.paper) end
    local name = ctx.monName and ctx.monName(s.holder) or ""
    SmallFont.print(MailView.HELD_BY .. name, 26, 129, COL.grey)
  end
  love.graphics.setColor(1, 1, 1, 1)
end

function MailView.drawBox(menu, box, ctx)
  local p = P()
  p.fill(COL.paper, 0, 0, BagView.W, BagView.H)
  MailView.drawBar(MailView.BOX_TITLE, MailView.count(#box))
  local hollow = menu.submenu ~= nil or menu.message ~= nil or menu.confirm ~= nil
  for k, card in ipairs(MailView.cards(menu, box)) do
    local y = card.y
    local paper = card.picked and COL.picked or COL.paper
    if card.picked then p.fill(COL.picked, 0, y, BagView.W, BagView.CARD_H)
    elseif k > 1 then p.fill(COL.rule, 8, y, BagView.W - 16, 1) end
    if ctx and ctx.icon then ctx.icon(card.item, BagView.ICON_X, y, paper) end
    p.text(card.author, BagView.TEXT_X, y + 3, paper, COL.ink)
    SmallFont.print(card.preview, BagView.TEXT_X, y + 14, card.picked and COL.pickedGrey or COL.grey)
    if card.picked then p.cursor(0, y + 8, hollow) end
  end
  if (menu.scroll or 0) > 0 then p.arrow(0, BagView.CARD_Y + 1, true) end
  if (menu.scroll or 0) + MailView.ROWS < #box then p.arrow(0, 140, false) end
  love.graphics.setColor(1, 1, 1, 1)
end

-- ctx.glyph(d), ctx.mini(mon, x, y, paper), ctx.items.
function MailView.drawWrite(state, ctx)
  local p = P()
  local Naming = require(ROOT .. "ui.Naming")
  local MonCard = require(ROOT .. "ui.MonCard")
  p.fill(Naming.COLOURS.paper, 0, 0, BagView.W, BagView.H)
  MailView.drawBar(MailView.TITLE, state.item and MailView.itemName(ctx and ctx.items, state.item) or nil)
  MonCard.draw(MailView.writeLayout(state), {
    glyph = function(d) Naming.drawGlyph({}, d.ch, d.x, d.y, d.paper, d.ink) end,
    mini = function(d) if ctx and ctx.mini then ctx.mini(d.mon, d.x, d.y, Naming.COLOURS.key) end end,
  })
  love.graphics.setColor(1, 1, 1, 1)
end

-- ------------------------------------------------------------ the patch

function MailView.apply(Patch, Log, mod, cache)
  local okR, MailRead = Patch.require("src.ui.gen2.MailRead")
  local okB, MailboxMenu = Patch.require("src.ui.gen2.MailboxMenu")
  local okM, MailMenu = Patch.require("src.ui.gen2.MailMenu")
  if not (okR and okB and okM and type(MailRead) == "table" and type(MailboxMenu) == "table") then
    if Log then Log.say("mail: no MailRead or MailboxMenu in the engine") end
    return false
  end
  local Chrome = require("src.ui.gen2.Chrome")
  local Mail = require("src.core.gen2.Mail")
  local ItemIcon = require(ROOT .. "ui.ItemIcon")
  local GbcPalette = require("src.render.GbcPalette")
  local MonPic = require(ROOT .. "ui.MonPic")
  local ContestView = require(ROOT .. "ui.ContestView")
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  local summaryUi, moves = load("summary_ui") or {}, load("moves") or {}
  local iconCtx = { cache = cache, graphics = (load("menu_gfx") or {}).graphics or {} }
  local function data() return (mod and mod.game and mod.game.data) or {} end
  local pics
  local ctx = {
    icon = function(itemId, x, y, paper)
      local def = data().items and data().items[itemId]
      local f = def and ItemIcon.lookup(summaryUi, moves, def)
      local img = f and ItemIcon.image(iconCtx, f.label)
      if not img then return end
      local colours = { paper, f.colors[2], f.colors[3], f.colors[4] }
      local G = love.graphics
      G.setColor(1, 1, 1, 1)
      local function body() G.draw(img, x, y) end
      if GbcPalette.available() then GbcPalette.with(colours, body) else body() end
    end,
    mini = function(mon, x, y, paper)
      pics = pics or MonPic.new(mod and mod.game, cache)
      pics:mini(mon, x, y, paper)
    end,
    monName = function(mon) return ContestView.monName(data(), mon) end,
  }

  -- The letter.  Read from the party (MailMenu's READ), the holder is the
  -- mon in the menu's slot.
  local newRead = Patch.original(MailRead, "new")
  Patch.wrap(MailRead, "new", function(game, opts)
    local self = newRead(game, opts)
    local below = game and game.stack and game.stack:top()
    if below and getmetatable(below) == MailMenu and below.save and below.slot then
      self.cartHolder = below.save.party and below.save.party[below.slot]
    end
    return self
  end)
  local function drawLetter(self)
    MailView.drawSheet(MailView.sheet(self.entry, { lines = Mail.lines, items = data().items,
      holder = self.cartHolder }), ctx)
  end
  Patch.replace(MailRead, "drawPanel", drawLetter)
  Patch.replace(MailRead, "drawWidescreen", function(self, winW, winH)
    local paper = MailView.PAPER[self.entry and self.entry.type or ""] or MailView.DEFAULT_PAPER
    Chrome.withPanel(winW, winH, paper[1] / 255, paper[2] / 255, paper[3] / 255, function() drawLetter(self) end)
  end)

  -- The mailbox: five cards, a full screen while it holds a letter.
  Patch.replace(MailboxMenu, "clampIndex", function(self) MailView.clampIndex(self, self:count()) end)
  local newBox = Patch.original(MailboxMenu, "new")
  Patch.wrap(MailboxMenu, "new", function(...)
    local self = newBox(...)
    if self:count() > 0 then self.isOpaque = true end
    return self
  end)
  Patch.replace(MailboxMenu, "drawList", function() end)
  local drawPanel = Patch.original(MailboxMenu, "drawPanel")
  local function drawMailbox(self)
    if self.isOpaque then MailView.drawBox(self, self:box(), ctx) end
    return drawPanel(self)
  end
  Patch.replace(MailboxMenu, "drawPanel", drawMailbox)
  Patch.add(MailboxMenu, "drawWidescreen", function(self, winW, winH)
    Chrome.withPanel(winW, winH, COL.paper[1] / 255, COL.paper[2] / 255, COL.paper[3] / 255,
      function() drawMailbox(self) end)
  end)

  -- Writing (PR 4): the holder and the stationery come from the caller's
  -- opts (the cart's PC passes them) or from the party's held-item menu
  -- underneath (the engine's GivePartyItem passes neither).
  local okC, MailCompose = Patch.require("src.ui.gen2.MailCompose")
  local okH, HeldItemMenu = Patch.require("src.ui.gen2.HeldItemMenu")
  local writing = okC and type(MailCompose) == "table" and MailCompose.drawPanel ~= nil
  if writing then
    local newCompose = Patch.original(MailCompose, "new")
    Patch.wrap(MailCompose, "new", function(game, opts)
      local self = newCompose(game, opts)
      self.cartHolder, self.cartItem = opts and opts.holder, opts and opts.item
      local below = game and game.stack and game.stack:top()
      if not self.cartHolder and okH and below and getmetatable(below) == HeldItemMenu and below.mon then
        local okM2, mon = pcall(below.mon, below)
        if okM2 and mon then self.cartHolder, self.cartItem = mon, self.cartItem or mon.item end
      end
      return self
    end)
    local writeCtx = { mini = ctx.mini }
    local function drawCompose(self)
      writeCtx.items = data().items
      MailView.drawWrite(MailView.writeState(self, Mail.characters), writeCtx)
    end
    Patch.replace(MailCompose, "drawPanel", drawCompose)
    Patch.replace(MailCompose, "drawWidescreen", function(self, winW, winH)
      local paper = require(ROOT .. "ui.Naming").COLOURS.paper
      Chrome.withPanel(winW, winH, paper[1] / 255, paper[2] / 255, paper[3] / 255, function() drawCompose(self) end)
    end)
  elseif Log then
    Log.say("mail: no MailCompose in the engine, writing keeps its look")
  end
  if Log then Log.say("mail: the letter as a sheet, the mailbox as the bag's cards, writing on the naming keys") end
  return true
end

return MailView
