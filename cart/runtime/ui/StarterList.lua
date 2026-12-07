-- ANY STARTER's list: the species a new game may start with (Starter.list),
-- opened by A on the play style screen's STARTER row (and the practice
-- dummy's list).  Not Polished's; drawn in the extras' look
-- (docs/dev/extras-plan.md, PR 2, decisions 11-12), the party menu's
-- split:
--
--   the bar   the starter tile with the title, "<n>/<total>" at the right
--   the list  96 px, six rows of 20 px: the mini (the species' colours), the
--             name in the small font, a colour mark per type
--   the card  64 px on the panel: the picture, the types' pills (cut to
--             three letters when two do not fit), the first ability, and
--             the six base stats as bars (full at 120)
--
-- Up and down step (scrolling, no wrap), left and right a page, A picks,
-- B leaves without a pick.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.StarterList"):gsub("ui%.StarterList$", "")
local Party = require(ROOT .. "ui.Party")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")

local StarterList = {}
StarterList.__index = StarterList
StarterList.isOpaque = true

StarterList.ROWS = 6
StarterList.TITLE = "Choose a starter"
StarterList.ROW_Y, StarterList.ROW_H, StarterList.LIST_W = 21, 20, 96
StarterList.ICON_X, StarterList.NAME_X = 6, 24
StarterList.CARD_X = 96
StarterList.STAT_MAX, StarterList.STAT_W = 120, 40
StarterList.STATS = { { "hp", "HP" }, { "attack", "AT" }, { "defense", "DF" }, { "specialAttack", "SA" },
  { "specialDefense", "SD" }, { "speed", "SP" } }
StarterList.STAT_COLOUR = { 64, 144, 248 }

-- The cursor and the offset after `key` on a list of `n`.
function StarterList.step(cursor, offset, n, key)
  local rows = StarterList.ROWS
  local at = offset + cursor
  if key == "up" then at = at - 1
  elseif key == "down" then at = at + 1
  elseif key == "left" then at, offset = at - rows, offset - rows
  elseif key == "right" then at, offset = at + rows, offset + rows end
  at = math.max(0, math.min(n - 1, at))
  if at < offset then offset = at end
  if at >= offset + rows then offset = at - rows + 1 end
  offset = math.max(0, math.min(offset, math.max(0, n - rows)))
  return at - offset, offset
end

-- The types' pills on one line of `w` px: the names, or their first three
-- letters when the two do not fit.
function StarterList.pillLabels(types, w)
  local labels, total = {}, 0
  for i, t in ipairs(types or {}) do
    labels[i] = MonCard.typeName(t)
    total = total + MonCard.pillWidth(labels[i]) + (i > 1 and 2 or 0)
  end
  if total <= w then return labels end
  for i, l in ipairs(labels) do labels[i] = l:sub(1, 3) end
  return labels
end

-- view: { rows = { { id, name, types (constants), ability, base } },
-- cursor, offset, title, typeColours }.  The draw list (ui/MonCard.lua's
-- format; the minis and the picture are { call } entries).
function StarterList.layout(view)
  local out = {}
  local COL = MonCard.COL
  local rows = view.rows or {}
  local offset, cursor = view.offset or 0, view.cursor or 0
  local colours = view.typeColours or {}
  ExtrasBar.paper(out)
  for k = 0, StarterList.ROWS - 1 do
    local r = rows[offset + k + 1]
    if not r then break end
    local y = StarterList.ROW_Y + k * StarterList.ROW_H
    if k == cursor then
      out[#out + 1] = { rect = COL.picked, x = 0, y = y, w = StarterList.LIST_W, h = StarterList.ROW_H }
      out[#out + 1] = { glyph = ExtrasBar.CURSOR, x = 1, y = y + 6, colour = COL.ink }
    elseif k > 0 and k - 1 ~= cursor then
      out[#out + 1] = { rect = COL.rule, x = 4, y = y, w = StarterList.LIST_W - 8, h = 1 }
    end
    out[#out + 1] = { call = "mini", id = r.id, x = StarterList.ICON_X, y = y + 2 }
    out[#out + 1] = { small = MonCard.fit(r.name or "?", StarterList.LIST_W - StarterList.NAME_X - 3),
      x = StarterList.NAME_X, y = y + 3, colour = COL.ink }
    for j, t in ipairs(r.types or {}) do
      out[#out + 1] = { rect = colours[t] or COL.grey, x = StarterList.NAME_X + (j - 1) * 15, y = y + 12,
        w = 13, h = 4, r = 2 }
    end
  end
  if offset > 0 then out[#out + 1] = { glyph = ExtrasBar.UP, x = 86, y = 22, colour = COL.ink } end
  if offset + StarterList.ROWS < #rows then
    out[#out + 1] = { glyph = ExtrasBar.DOWN, x = 86, y = 139, colour = COL.ink }
  end
  -- The card.
  local x0 = StarterList.CARD_X
  out[#out + 1] = { rect = COL.panel, x = x0, y = ExtrasBar.BAR_H, w = ExtrasBar.W - x0, h = ExtrasBar.H - ExtrasBar.BAR_H }
  out[#out + 1] = { rect = COL.rule, x = x0, y = ExtrasBar.BAR_H, w = 1, h = ExtrasBar.H - ExtrasBar.BAR_H }
  local r = rows[offset + cursor + 1]
  if r then
    local left = x0 + 4
    out[#out + 1] = { rect = COL.rule, x = left - 1, y = 22, w = 58, h = 58, r = 4 }
    out[#out + 1] = { rect = COL.paper, x = left, y = 23, w = 56, h = 56, r = 3 }
    out[#out + 1] = { call = "pic", id = r.id, x = left, y = 23 }
    local labels = StarterList.pillLabels(r.types, ExtrasBar.W - left - 2)
    local x = left
    for j, t in ipairs(r.types or {}) do
      x = x + MonCard.pill(out, labels[j], x, 83, colours[t] or COL.grey) + 2
    end
    if r.ability then
      out[#out + 1] = { small = MonCard.fit(r.ability, ExtrasBar.W - left - 2), x = left, y = 96, colour = COL.ink }
    end
    local base = r.base or {}
    for j, stat in ipairs(StarterList.STATS) do
      local sy = 105 + (j - 1) * 6
      out[#out + 1] = { small = stat[2], x = left, y = sy, colour = COL.grey }
      local v = tonumber(base[stat[1]]) or 0
      local frac = math.max(0, math.min(1, v / StarterList.STAT_MAX))
      out[#out + 1] = { rect = COL.rule, x = left + 13, y = sy + 1, w = StarterList.STAT_W, h = 3 }
      local w = math.floor(StarterList.STAT_W * frac + 0.5)
      if w > 0 then
        out[#out + 1] = { rect = v >= StarterList.STAT_MAX and COL.gold or StarterList.STAT_COLOUR,
          x = left + 13, y = sy + 1, w = w, h = 3 }
      end
    end
  end
  ExtrasBar.title(out, "X_STARTER", view.title or StarterList.TITLE,
    ("%d/%d"):format(math.min(#rows, offset + cursor + 1), #rows))
  return out
end

function StarterList:wantsFillScale() return true end
function StarterList:drawsWidescreen() return true end

-- opts: species (ids, in order), current (id or nil), onChoose(id), onCancel(),
-- title (the default StarterList.TITLE)
function StarterList.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, StarterList)
  self.ctx = ctx
  self.game = game
  self.ids = opts.species or {}
  self.onChoose, self.onCancel = opts.onChoose, opts.onCancel
  -- The practice dummy's list has its own title.
  self.title = opts.title
  self.cursor, self.offset = 0, 0
  for i, id in ipairs(self.ids) do
    if id == opts.current then
      local at = i - 1
      self.offset = math.max(0, math.min(at, #self.ids - StarterList.ROWS))
      self.cursor = at - self.offset
    end
  end
  return self
end

function StarterList:defOf(id)
  local pokemon = self.ctx.pokemon or {}
  local data = self.game and self.game.data
  return pokemon[id] or (data and data.pokemon and data.pokemon[id]) or {}
end

-- A species' ability name (its first: decision 11).
function StarterList:abilityName(def)
  local id = def.abilities and def.abilities[1]
  if not id then return nil end
  local index = (self.ctx.abilityIndex or {})[id]
  local names = (self.ctx.names or {}).abilities or {}
  return (index and names[index]) or MonCard.typeName(id)
end

function StarterList:view()
  local rows = {}
  for i, id in ipairs(self.ids) do
    local def = self:defOf(id)
    local types = {}
    for _, t in ipairs(def.types or {}) do if t ~= types[1] then types[#types + 1] = t end end
    rows[i] = { id = id, name = def.name or id, types = types }
  end
  local r = rows[self.offset + self.cursor + 1]
  if r then
    local def = self:defOf(r.id)
    r.ability, r.base = self:abilityName(def), def.baseStats
  end
  return { rows = rows, cursor = self.cursor, offset = self.offset, title = self.title,
    typeColours = (self.ctx.battleUi or {}).types }
end

function StarterList:current() return self.ids[self.offset + self.cursor + 1] end

function StarterList:playSfx(name)
  local data = self.game and self.game.data
  pcall(function() require("src.core.Sound").play(data, name) end)
end

function StarterList:update(_dt)
  if self.done then return end
  local input = self.game and self.game.input
  if not input then return end
  if input:wasPressed("a") then
    local id = self:current()
    if not id then return end
    self:playSfx("Sfx_ReadText2")
    self.done = true
    if self.onChoose then self.onChoose(id) end
    return
  elseif input:wasPressed("b") then
    self:playSfx("Sfx_ReadText2")
    self.done = true
    if self.onCancel then self.onCancel() end
    return
  end
  for _, key in ipairs({ "up", "down", "left", "right" }) do
    if input:wasPressed(key) then
      local c, o = StarterList.step(self.cursor, self.offset, #self.ids, key)
      self.cursor, self.offset = c, o
      return
    end
  end
end

function StarterList:image(path)
  self.images = self.images or {}
  local image = self.images[path]
  if image == nil then
    local ok, img = pcall(love.graphics.newImage, self.ctx.cache:assetPath(path))
    image = ok and img or false
    if image then image:setFilter("nearest", "nearest") end
    self.images[path] = image
  end
  return image or nil
end

-- A species' mini, its first frame, in its colours.
function StarterList:drawMini(id, x, y)
  local G = love.graphics
  local GbcPalette = require("src.render.GbcPalette")
  local Palettes = require("src.world.gen2.Palettes")
  local data = self.game and self.game.data or {}
  local icons = self.ctx.icons or {}
  local entry = id and icons.species and icons.species[id]
  local path = entry and (entry.mini or entry.icon)
  local image = path and self:image(path)
  if not image then return end
  local c = Palettes.monColors(data.gen2Palettes, id, false) or {}
  local paper = MonCard.COL.paper
  local colors = { paper, c[2] or paper, c[3] or { 0, 0, 0 }, { 0, 0, 0 } }
  local iw, ih = image:getDimensions()
  self.quad = self.quad or G.newQuad(0, 0, 16, 16, iw, ih)
  self.quad:setViewport(0, 0, 16, 16, iw, ih)
  local function body() G.draw(image, self.quad, x, y) end
  G.setColor(1, 1, 1, 1)
  if GbcPalette.available() then GbcPalette.keyedWith(colors, body) else body() end
end

-- The species' picture, as the party menu's card draws a mon's.
function StarterList:drawPic(id, x, y)
  local G = love.graphics
  local Palettes = require("src.world.gen2.Palettes")
  local SummaryMenu = require("src.ui.gen2.SummaryMenu")
  local data = self.game and self.game.data or {}
  self.picHost = self.picHost or { game = self.game, pokemon = data.pokemon, picCache = {} }
  local mon = { species = id, dvs = {} }
  local ok, path, trueColor = pcall(SummaryMenu.picPath, self.picHost, mon)
  local image = ok and SummaryMenu.picImage(self.picHost, path) or nil
  if not image then return end
  local c = Palettes.monColors(data.gen2Palettes, id, false) or {}
  local paper = MonCard.COL.paper
  G.push()
  G.translate(x, y)
  SummaryMenu.drawPicBlock(self.picHost, image, { paper, c[2] or paper, c[3] or { 0, 0, 0 }, { 0, 0, 0 } }, nil, nil,
    trueColor)
  G.pop()
  G.setColor(1, 1, 1, 1)
end

function StarterList:drawPanel()
  ExtrasBar.draw(StarterList.layout(self:view()), {
    mini = function(d) self:drawMini(d.id, d.x, d.y) end,
    pic = function(d) self:drawPic(d.id, d.x, d.y) end,
  })
end

function StarterList:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function StarterList:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

function StarterList.context(cache)
  local ctx = Party.context(cache)
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and type(value) == "table" and value or nil
  end
  local pokemon = load("pokemon") or {}
  ctx.pokemon = pokemon.pokemon or pokemon
  ctx.names = load("names") or {}
  ctx.abilityIndex = {}
  for i, id in ipairs((load("constants") or {}).abilityOrder or {}) do ctx.abilityIndex[id] = i - 1 end
  return ctx
end

return StarterList
