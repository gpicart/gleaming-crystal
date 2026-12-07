-- Polished's MoveScreen (engine/pokemon/mon_menu.asm MoveScreenLoop) in
-- three of its modes, drawn as the summary's Moves tab through
-- ui/MovesView.lua (docs/dev/move-screens-plan.md):
--
--   reminder       MOVESCREEN_REMINDER (ChooseMoveToRelearn): the moves to
--                  relearn, each at its default PP; A answers the move's id
--                  (also the egg tutor's list, its tile "Teach")
--   newmove        MOVESCREEN_NEWMOVE (ChooseMoveToForget, learn.asm
--                  ForgetMove): the mon's moves at their current PP, then
--                  the move being learned as a fifth row at its default PP,
--                  all five in view; A on rows 1-4 answers the slot, A on
--                  the fifth row is ForgetMove's `cp 5` cancel, like B
--   deleter        MOVESCREEN_DELETER (ChooseMoveToDelete): the mon's moves
--                  at their current PP; A answers the slot
--
-- Input is MoveScreenLoop's for a mode other than NORMAL, with five rows in
-- view: up and down step (scrolling at the ends, no wrap), left goes to the
-- top row then a page up, right to the bottom row then a page down, A
-- picks (SFX_READ_TEXT_2), B leaves (SFX_READ_TEXT_2).  The cursor opens on
-- the first row.
--
-- RelearnList.source and RelearnList.drawMini stay for ui/EVEditor.lua,
-- which keeps the old tile frame (the plan's decision 10).
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local MODULE = ...
local Party = require((MODULE:gsub("RelearnList$", "Party")))
local MonCard = require((MODULE:gsub("RelearnList$", "MonCard")))
local MovesView = require((MODULE:gsub("RelearnList$", "MovesView")))
local VaryColors = require((MODULE:gsub("RelearnList$", "VaryColors")))
local Forms = require((MODULE:gsub("ui%.RelearnList$", "Forms")))
local okMon, Mon = pcall(require, "src.battle.gen2.Mon")
if not okMon then Mon = nil end

local RelearnList = {}
RelearnList.__index = RelearnList
RelearnList.isOpaque = true

local rgb = Util.rgb
local WHITE, BLACK = rgb(31, 31, 31), rgb(0, 0, 0)

RelearnList.ROWS = MovesView.ROWS
RelearnList.MINI_X, RelearnList.MINI_Y = 20, 2
RelearnList.MINI_FRAMES = 8

-- The move Game2:learnMoveOn is teaching while its forget list is up
-- ({ mon, move }), set by Relearn.lua's wrap: the engine's screen options
-- do not carry it.
RelearnList.state = {}

-- ------------------------------------------------------------ the cursor

-- MoveScreenLoop's arithmetic on (cursor 0-4, offset) for `n` moves.
function RelearnList.step(cursor, offset, n, key)
  local rows = RelearnList.ROWS
  if key == "up" then
    if cursor > 0 then return cursor - 1, offset end
    if offset > 0 then return cursor, offset - 1 end
  elseif key == "down" then
    if cursor == rows - 1 then
      if offset + rows < n then return cursor, offset + 1 end
      return cursor, offset
    end
    if cursor + 1 < n then return cursor + 1, offset end
  elseif key == "left" then
    if cursor ~= 0 then return 0, offset end
    return cursor, math.max(0, offset - rows)
  elseif key == "right" then
    if cursor == rows - 1 then
      return cursor, math.min(offset + rows, n - rows)
    end
    return math.min(n - 1, rows - 1), offset
  end
  return cursor, offset
end

-- ------------------------------------------------------------ the screen

function RelearnList:wantsFillScale() return true end
function RelearnList:drawsWidescreen() return true end

-- One row per move: { id, pp, maxPp }, pp nil for a move's default.
local function knownRows(entries, data)
  local rows = {}
  for _, entry in ipairs(entries or {}) do
    if type(entry) == "table" and entry.id then
      local maxPp = Mon and Mon.maxPpOf(entry, data) or entry.maxPp or entry.pp
      rows[#rows + 1] = { id = entry.id, pp = tonumber(entry.pp) or 0, maxPp = maxPp }
    end
  end
  return rows
end
RelearnList.knownRows = knownRows

-- opts: mon, mode ("reminder", "newmove" or "deleter"), onCancel(), and
--   reminder  moves (ids), onChoose(moveId)
--   newmove   newMove (the id being learned), known (the mon's move
--             entries, default mon.moves), onChoose(slot)
--   deleter   known (default mon.moves), onChoose(slot)
function RelearnList.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, RelearnList)
  self.ctx = ctx
  self.game = game
  self.mon = opts.mon
  self.mode = opts.mode or "reminder"
  local data = game and game.data
  if self.mode == "reminder" then
    self.rows = {}
    for i, id in ipairs(opts.moves or {}) do self.rows[i] = { id = id } end
  else
    self.rows = knownRows(opts.known or (type(self.mon) == "table" and self.mon.moves), data)
    self.knownCount = #self.rows
    if self.mode == "newmove" and opts.newMove then
      self.rows[#self.rows + 1] = { id = opts.newMove }
    end
  end
  self.ids = {}
  for i, row in ipairs(self.rows) do self.ids[i] = row.id end
  self.onChoose, self.onCancel = opts.onChoose, opts.onCancel
  self.cursor, self.offset = 0, 0
  self.clock = 0
  -- The bar's tile: the mode's, or the caller's (the egg tutor's Teach).
  self.tile = opts.tile
  return self
end

-- A row's PP as cur, max: its own for a known move, the default twice for
-- one not known.
function RelearnList.ppOf(row, default)
  if not row then return default, default end
  return row.pp or default, row.maxPp or default
end

function RelearnList:moveView(id, row)
  local ctx = self.ctx
  local m = (ctx.moves or {})[id] or {}
  local data = self.game and self.game.data
  local engineDef = data and data.moves and data.moves[id] or {}
  local category = m.category and tostring(m.category):upper() or "PHYSICAL"
  local moveType = m.type or engineDef.type or "NORMAL"
  -- Hidden Power: the mon's own type with the Type Prism, "???" without
  -- (docs/dev/info-unlocks-plan.md, decision 9).
  local Summary = require((MODULE:gsub("RelearnList$", "Summary")))
  local hp = Summary.hiddenPowerType(id, engineDef, self.mon, require((MODULE:gsub("ui%.RelearnList$",
    "battle.Stats"))), Summary.unlocked(self, "TYPE_PRISM"))
  if hp then moveType = hp end
  local pp, maxPp = RelearnList.ppOf(row, m.pp or engineDef.pp or 0)
  return {
    id = id, name = m.name or engineDef.name or id,
    pp = pp, maxPp = maxPp,
    category = category, categoryIndex = (ctx.categoryIndex or {})[category] or 0,
    type = moveType, typeName = moveType, typeIndex = (ctx.typeIndex or {})[moveType] or 0,
    power = m.power or engineDef.power, accuracy = m.accuracy,
    neverMiss = m.ignoresAccuracy or m.accuracyRaw == 255 or m.accuracy == nil,
    desc = m.description,
  }
end

function RelearnList:view()
  local mon = self.mon or {}
  local moves = {}
  for i, id in ipairs(self.ids) do moves[i] = self:moveView(id, self.rows and self.rows[i]) end
  return {
    mode = self.mode, tile = self.tile, knownCount = self.knownCount,
    name = mon.nickname or mon.name or mon.species or "?", level = mon.level,
    moves = moves, cursor = self.cursor, offset = self.offset,
    typeColours = (self.ctx.battleUi or {}).types or {},
    log = self.ctx.log,
  }
end

-- What A on row `index` (1-based) answers: the move's id (reminder), the
-- slot (newmove, deleter), or nil for the new move's row (ForgetMove's
-- `cp 5`, which is .cancel).
function RelearnList.answer(mode, index, id, knownCount)
  if mode == "reminder" then return id end
  if mode == "newmove" and index > (knownCount or 4) then return nil end
  return index
end

function RelearnList:playSfx(name)
  local world = self.game and self.game.world
  if world and world.playSfxNamed then world:playSfxNamed(name) end
end

function RelearnList:update(_dt)
  self.clock = self.clock + 1
  if self.done then return end
  local input = self.game and self.game.input
  if not input then return end
  if input:wasPressed("a") then
    local index = self.offset + self.cursor + 1
    local id = self.ids[index]
    if not id then return end
    self:playSfx("Sfx_ReadText2")
    self.done = true
    local answer = RelearnList.answer(self.mode, index, id, self.knownCount)
    if answer == nil then
      if self.onCancel then self.onCancel() end
    elseif self.onChoose then
      self.onChoose(answer)
    end
    return
  elseif input:wasPressed("b") then
    self:playSfx("Sfx_ReadText2")
    self.done = true
    if self.onCancel then self.onCancel() end
    return
  end
  for _, key in ipairs({ "up", "down", "left", "right" }) do
    if input:wasPressed(key) then
      local c, o = RelearnList.step(self.cursor, self.offset, #self.ids, key)
      if c ~= self.cursor or o ~= self.offset then
        self.cursor, self.offset = c, o
      end
      return
    end
  end
end

function RelearnList:source(name, label, path, perRow)
  local gbc = self.gbc
  if gbc.sources and gbc.sources[name] then return end
  local ctx = self.ctx
  local record = label and ctx.graphics[label]
  local image = path or (record and record.image)
  if not image then return end
  gbc:addSource(name, image, perRow or math.floor(((record and record.width) or 128) / 8),
    function(p) return ctx.cache:assetPath(p) end)
end

-- The mon's mini, as the party menu draws it (ui/Party.lua): Polished's
-- `mini`, in the mon's colours varied by its DVs.
function RelearnList:drawMini()
  local mon = self.mon
  if type(mon) ~= "table" then return end
  local icons = self.ctx.icons or {}
  local forms = icons.forms and icons.forms[mon.species]
  local entry = (forms and mon.form and forms[mon.form]) or (icons.species and icons.species[mon.species])
  local path = entry and (entry.mini or entry.icon)
  if not path then return end
  self.images = self.images or {}
  local image = self.images[path]
  if image == nil then
    local ok, img = pcall(love.graphics.newImage, self.ctx.cache:assetPath(path))
    image = ok and img or false
    if image then image:setFilter("nearest", "nearest") end
    self.images[path] = image
  end
  if not image then return end
  local G = love.graphics
  local GbcPalette = require("src.render.GbcPalette")
  local Palettes = require("src.world.gen2.Palettes")
  local data = self.game and self.game.data or {}
  local c = Palettes.monColors(data.gen2Palettes, mon.species, mon.shiny) or {}
  c = Forms.colors(data, mon, c) or c
  c = VaryColors.vary(c, mon.dvs, mon.species, VaryColors.paint) or c
  local colors = { WHITE, c[2] or WHITE, c[3] or BLACK, BLACK }
  local frame = math.floor(self.clock / RelearnList.MINI_FRAMES) % 2
  local iw, ih = image:getDimensions()
  if frame * 16 + 16 > ih then frame = 0 end
  self.quad = self.quad or G.newQuad(0, 0, 16, 16, iw, ih)
  self.quad:setViewport(0, frame * 16, 16, 16, iw, ih)
  local function body() G.draw(image, self.quad, RelearnList.MINI_X, RelearnList.MINI_Y) end
  G.setColor(1, 1, 1, 1)
  if GbcPalette.available() then GbcPalette.with(colors, body) else body() end
end

function RelearnList:drawPanel()
  local G = love.graphics
  local game = self.game
  local data = game and game.data or {}
  MonCard.draw(MovesView.layout(self:view()), {
    icon = function(d)
      if type(self.mon) == "table" then Party.drawMini(self.ctx, self.mon, data.gen2Palettes, data, d.x, d.y) end
    end,
  })
  G.setColor(1, 1, 1, 1)
end

function RelearnList:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function RelearnList:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

function RelearnList.context(cache)
  local ctx = Party.context(cache)
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  ctx.moves = load("moves") or {}
  local constants = load("constants") or {}
  ctx.typeIndex = {}
  for name, index in pairs(constants.types or {}) do ctx.typeIndex[name] = index end
  ctx.categoryIndex = {}
  for i, key in ipairs(constants.moveCategoryOrder or { "PHYSICAL", "SPECIAL", "STATUS" }) do
    ctx.categoryIndex[key] = i - 1
  end
  return ctx
end

function RelearnList.apply(mod, cache, Log)
  local ctx = RelearnList.context(cache)
  ctx.log = Log and Log.say
  local function build(game, opts) return RelearnList.new(ctx, game, opts) end
  RelearnList.build = build
  mod.content.screens:register("GleamingRelearn", { new = build })
  -- Game2:learnMoveOn's forget list (layout "forget") is MOVESCREEN_NEWMOVE;
  -- any other use of the engine's screen (the Ether pick) stays the
  -- engine's MoveDeleter.
  mod.content.screens:register("Gen2MoveDeleter", {
    new = function(game, opts)
      local pending = RelearnList.state.pending
      if type(opts) == "table" and opts.layout == "forget" and pending and pending.mon == opts.mon then
        return build(game, {
          mode = "newmove", mon = opts.mon, newMove = pending.move,
          onChoose = opts.onChoose, onCancel = opts.onCancel,
        })
      end
      return require("src.ui.gen2.MoveDeleter").new(game, opts)
    end,
  })
  if Log then Log.say("move screens: the summary's rows (reminder, new move, deleter)") end
end

return RelearnList
