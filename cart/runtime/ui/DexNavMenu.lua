-- The DexNav's screen: the state and the keys (docs/dev/dexnav-plan.md,
-- PR 2).  Polished has no DexNav, so there is no ROM screen to match; the
-- area is drawn in pixels by ui/DexNavView.lua, as the bag is.
--
--   the area    the whole map on one screen: a line per way of meeting (the
--               land of the time of day shown, Surf, the rods in the bag,
--               Headbutt, Rock Smash), its tile and up to seven species;
--               a way with more goes on to a second line.  Four lines in
--               view, scrolling.
--   the cursor  left and right in the line, stopping at its ends; up and
--               down change line keeping the column (or the line's last
--               cell).  It opens on the land line, or Surf when surfing.
--   SELECT      the time of day shown: Morn, Day, Eve, Nite in a ring (the
--               land line and the rods' hour-bound rows).  Another hour
--               than now is look only (decision 8).
--   START       a random call (DexNav.pickRandom), as SELECT was.
--   A           opens the species' card (PR 3).
--   B           back to START.
--
--   the card    the species under the cursor: its picture, types, levels,
--               the times met, caught or not, the scaling's evolution, its
--               share at each time of day (the land) or on its way, the
--               chain's count and four rewards, and the Call button (grey
--               with the reason when it cannot be called).  A calls, left
--               and right go to the way's previous and next species, B goes
--               back to the area with the cursor on the species shown.
--               A row WILD SCALING evolved splits the button: "A Call" and
--               "SEL Base: Mareep", SELECT calling the slot's own species
--               at the scaled level (docs/dev/base-forms-plan.md).
--
-- The footer's state line (the card's button) shows for 60 frames the
-- reason a call was refused.
local MODULE = ...
local ROOT = MODULE:gsub("ui%.DexNavMenu$", "")
local PhoneMenu = require((MODULE:gsub("DexNavMenu$", "PhoneMenu")))

local DexNavMenu = {}
DexNavMenu.__index = DexNavMenu
DexNavMenu.isOpaque = true

DexNavMenu.LINES = 4
DexNavMenu.MESSAGE_FRAMES = 60
DexNavMenu.EMPTY = "Nothing lives here."
DexNavMenu.UNSEEN = "?????"
DexNavMenu.KEYS = "A Card  SEL Time  START Random"
DexNavMenu.CALL = "A Call"
DexNavMenu.BASE = "SEL Base: "
-- The chain's four rewards on the card, lit from DexNavChain.STEPS' counts.
DexNavMenu.CHAIN_PILLS = {
  { label = "IV", from = 5 }, { label = "2 IV", from = 10 },
  { label = "Egg", from = 20 }, { label = "Hidden", from = 30 },
}
DexNavMenu.REFUSALS = {
  page = "Can't call here!",
  hour = "Look only: not now",
  water = "Face the water!",
  tree = "Face a tree!",
  rock = "Face a rock!",
  headbutt = "Need Headbutt!",
  rocksmash = "Need Rock Smash!",
  nottree = "Not on this tree!",
  antenna = "Needs a Nav Antenna",
  party = "No one can fight!",
  unown = "It won't come out.",
  nothing = "Nothing came.",
}

local function DexNav() return require(ROOT .. "DexNav") end

-- The species' name and a variant's initial ("Rattata A").
function DexNavMenu.label(row, names)
  local name = (names and names[row.species]) or row.species
  local initial = DexNav().formInitial(row.species, row.form)
  if initial then name = name .. " " .. initial end
  return name
end

-- The share as printed: a whole percent, at least 1 for a row that has one.
function DexNavMenu.percent(share)
  local p = math.floor((share or 0) * 100 + 0.5)
  if p < 1 and (share or 0) > 0 then p = 1 end
  return p
end

-- "Lv 27" or "Lv 27-28".
function DexNavMenu.levels(row)
  local text = "Lv " .. tostring(row.min or 1)
  if (row.max or row.min) ~= row.min then text = text .. "-" .. tostring(row.max) end
  return text
end

-- The times met as shown ("Met ×3"), or nil at 0.
function DexNavMenu.metText(count)
  count = math.floor(tonumber(count) or 0)
  if count <= 0 then return nil end
  return "Met ×" .. tostring(math.min(count, 999))
end

-- opts: onClose(), info (DexNav.read's answer; read from the game when
-- absent), names (species -> name; from game.data when absent).  ctx: the
-- drawing's (Pokedex.context).
function DexNavMenu.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, DexNavMenu)
  self.ctx = ctx
  self.game = game
  self.onClose = opts.onClose
  self.info = opts.info or DexNav().read(game)
  -- Lyra's DexNav tip is found (Tips.lua).
  if game and game.save then pcall(function() require(ROOT .. "Tips").use(game.save, "dexnav") end) end
  self.info.why = self.info.why or {}
  self.info.now = self.info.now or (self.info.start or ""):match("^GRASS_(%u+)$") or "DAY"
  local pokemon = game and game.data and game.data.pokemon or {}
  self.names = opts.names or {}
  for _, pages in pairs(self.info.byTod or { self.info.pages or {} }) do
    for _, page in ipairs(pages) do
      for _, row in ipairs(page.rows) do
        if not self.names[row.species] then
          local def = pokemon[row.species]
          self.names[row.species] = (def and def.name) or row.species
        end
      end
    end
  end
  self.tod = self.info.now
  self.line, self.col, self.top = 1, 1, 0
  self:build()
  for i, line in ipairs(self.lines) do
    if line.first and self.ways[line.way].page.id == self.info.start then self.line = i break end
  end
  self:clamp()
  self.clock = 0
  self.message, self.messageFor = nil, 0
  self.dirty = true
  return self
end

-- The pages of the time of day shown.
function DexNavMenu:pages()
  local byTod = self.info.byTod
  return (byTod and byTod[self.tod]) or self.info.pages or {}
end

-- The ways and lines for the time of day shown.
function DexNavMenu:build()
  self.ways = DexNav().areaWays(self:pages(), self.tod, self.info.land)
  self.lines = DexNav().areaLines(self.ways)
end

-- The cursor inside the lines; the scroll keeps it in view.
function DexNavMenu:clamp()
  local n = #self.lines
  if n == 0 then self.line, self.col, self.top = 1, 1, 0 return end
  self.line = math.max(1, math.min(self.line, n))
  local line = self.lines[self.line]
  self.col = math.max(1, math.min(self.col, #line.rows))
  if self.line <= self.top then self.top = self.line - 1 end
  if self.line > self.top + DexNavMenu.LINES then self.top = self.line - DexNavMenu.LINES end
  self.top = math.max(0, math.min(self.top, math.max(0, n - DexNavMenu.LINES)))
end

function DexNavMenu:currentPage()
  local line = self.lines[self.line]
  return line and self.ways[line.way].page
end

function DexNavMenu:currentRow()
  local line = self.lines[self.line]
  return line and line.rows[self.col]
end

-- The cursor as the way's index and the row's place in it.
function DexNavMenu:wayIndex()
  local line = self.lines[self.line]
  if not line then return nil end
  return line.way, line.from + self.col - 1
end

-- Puts the cursor on the way's i-th row.  Returns true when it moved.
function DexNavMenu:setWayIndex(w, i)
  for k, line in ipairs(self.lines) do
    if line.way == w and i >= line.from and i < line.from + #line.rows then
      if k == self.line and i - line.from + 1 == self.col then return false end
      self.line, self.col = k, i - line.from + 1
      self:clamp()
      return true
    end
  end
  return false
end

-- Puts the cursor on the first row of a page that passes `test` (any row
-- when nil).  Returns the row.
function DexNavMenu:select(pageId, test)
  for i, line in ipairs(self.lines) do
    if self.ways[line.way].page.id == pageId then
      for c, row in ipairs(line.rows) do
        if not test or test(row) then
          self.line, self.col = i, c
          self:clamp()
          self.dirty = true
          return row
        end
      end
    end
  end
end

-- What one cell shows.
function DexNavMenu:cellView(row, chain, outbreak)
  local save = self.game and self.game.save
  local MetCounter = require(ROOT .. "MetCounter")
  return {
    species = row.species, form = row.form, caught = row.caught,
    seen = row.caught or DexNav().isSeen(save, row.species),
    evolved = row.evolvedFrom ~= nil,
    chained = chain ~= nil and chain.species == row.species,
    outbreak = outbreak ~= nil and outbreak.map == self.info.mapId and outbreak.met == row.species and not row.form,
    met = MetCounter.get(save, row.species),
    row = row,
  }
end

DexNavMenu.COMPLETE = "★ You caught every Pokémon here!"

-- Whether every species of the area is caught.
function DexNavMenu:complete()
  local total = self.info.total
  return total ~= nil and total > 0 and (self.info.caught or 0) >= total
end

-- The footer's state line: a refusal, then the outbreak, the chain, the
-- scaling's evolution, the complete area (docs/dev/dexnav-complete-plan.md).
-- Returns the text and its kind ("refusal", "outbreak", "chain", "evolved",
-- "complete"), or nil.
function DexNavMenu:stateLine(cell, chain)
  if self.message then return self.message, "refusal" end
  if not cell then return nil end
  if cell.outbreak then return "Outbreak today", "outbreak" end
  if cell.chained and chain then return "Chain ×" .. tostring(chain.count), "chain" end
  if cell.evolved then return "Evolved by Wild Scaling", "evolved" end
  if self:complete() then return DexNavMenu.COMPLETE, "complete" end
  return nil
end

-- The whole view: { place, tod, now (the hour shown is now), caught,
-- total, lines (the four in view: { tile or nil, cells }), cursor = { line
-- (1-4), col }, up, down (more lines), empty, footer = { name, evolved,
-- levels, share, percent, met, state, stateKind, keys } }.
function DexNavMenu:view()
  if self.card then
    local card = self:cardView()
    if card then return card end
    self.card = false
  end
  local save = self.game and self.game.save
  local chain = require(ROOT .. "DexNavChain").active(save)
  local outbreak = require(ROOT .. "Outbreaks").today(save)
  local v = {
    place = self.info.place or "DexNav", tod = DexNav().TOD_NAMES[self.tod] or self.tod,
    now = self.tod == self.info.now, caught = self.info.caught, total = self.info.total,
    lines = {}, cursor = { line = self.line - self.top, col = self.col },
    up = self.top > 0, down = self.top + DexNavMenu.LINES < #self.lines, empty = #self.lines == 0,
  }
  local picked
  for k = 1, DexNavMenu.LINES do
    local line = self.lines[self.top + k]
    if not line then break end
    local out = { tile = line.first and self.ways[line.way].tile or nil, cells = {} }
    for c, row in ipairs(line.rows) do
      out.cells[c] = self:cellView(row, chain, outbreak)
      if self.top + k == self.line and c == self.col then picked = out.cells[c] end
    end
    v.lines[k] = out
  end
  if picked then
    local row = picked.row
    local state, kind = self:stateLine(picked, chain)
    v.footer = {
      name = picked.seen and DexNavMenu.label(row, self.names) or DexNavMenu.UNSEEN,
      evolved = picked.evolved, levels = DexNavMenu.levels(row), share = row.share or 0,
      percent = DexNavMenu.percent(row.share) .. "%", met = DexNavMenu.metText(picked.met),
      state = state, stateKind = kind, keys = DexNavMenu.KEYS,
    }
  elseif self.message then
    v.footer = { state = self.message, stateKind = "refusal", keys = DexNavMenu.KEYS }
  end
  return v
end

-- The card's types, or none when the drawing's context is missing.
function DexNavMenu:types(row)
  local ctx = self.ctx
  if not (ctx and ctx.pokemon) then return {} end
  local t1, t2 = require(ROOT .. "ui.Pokedex").types(ctx, row.species, row.form)
  return { t1, (t2 ~= t1) and t2 or nil }
end

-- The card's "Where": the land's four times of day, or the row's way.
function DexNavMenu:where(page, row, wayName)
  local Nav = DexNav()
  if not Nav.LAND_TOD[page.id] then
    return { { label = wayName, share = row.share or 0, percent = DexNavMenu.percent(row.share) .. "%", shown = true } }
  end
  local out = {}
  for _, s in ipairs(Nav.todShares(self.info.byTod or { [self.tod] = self:pages() }, row.species, row.form)) do
    out[#out + 1] = { label = Nav.TOD_NAMES[s.tod], share = s.share, percent = DexNavMenu.percent(s.share) .. "%",
      shown = s.tod == self.tod }
  end
  return out
end

-- The card's button: "A Call", or the reason it cannot.
function DexNavMenu:button(page, row)
  if self.message then return { label = self.message, ok = false } end
  local why = self:refusal(page, row)
  if why then return { label = DexNavMenu.REFUSALS[why] or DexNavMenu.REFUSALS.nothing, ok = false } end
  return { label = DexNavMenu.CALL, ok = true }
end

-- The card's chain row: { text, pills = { { label, lit } } } for a count
-- (nil: no chain).  None without the Nav Booster (cardView).
function DexNavMenu.chainRow(count)
  local pills = {}
  for i, p in ipairs(DexNavMenu.CHAIN_PILLS) do
    pills[i] = { label = p.label, lit = count ~= nil and count >= p.from }
  end
  return { text = count and ("Chain ×" .. tostring(count)) or "No chain", pills = pills }
end

-- The card's view: { card = true, place, way = { tile, name }, species,
-- form, seen, name, evolved, types (none when never seen), levels, met,
-- caught, caughtText, evolvedText, where = { { label, share, percent,
-- shown } }, chain = DexNavMenu.chainRow or nil, button = {
-- label, ok } }, or nil without a row.
function DexNavMenu:cardView()
  local page, row = self:currentPage(), self:currentRow()
  if not (page and row) then return nil end
  local Nav = DexNav()
  local save = self.game and self.game.save
  local Chain = require(ROOT .. "DexNavChain")
  local chain = Chain.active(save)
  local cell = self:cellView(row, chain, nil)
  local way = self.ways[self.lines[self.line].way]
  local wayName = Nav.LAND_TOD[page.id] and (self.info.land or "Grass")
    or Nav.TITLES[page.id] or page.title
  return {
    card = true, place = self.info.place or "DexNav", way = { tile = way.tile, name = wayName },
    species = row.species, form = row.form, seen = cell.seen,
    name = cell.seen and DexNavMenu.label(row, self.names) or DexNavMenu.UNSEEN,
    evolved = cell.evolved, types = cell.seen and self:types(row) or {},
    levels = DexNavMenu.levels(row), met = DexNavMenu.metText(cell.met),
    caught = row.caught and true or false, caughtText = row.caught and "Caught" or "Not caught yet",
    evolvedText = cell.evolved and "Evolved by Wild Scaling" or nil,
    where = self:where(page, row, wayName),
    chain = Chain.on(save) and DexNavMenu.chainRow(cell.chained and chain.count or nil) or nil,
    button = self:button(page, row),
    base = self:baseButton(row),
  }
end

-- The species table, for the base form's lowest stage.
function DexNavMenu:pokemon()
  return self.game and self.game.data and self.game.data.pokemon
end

-- The card's second button, on a row WILD SCALING evolved: { species,
-- seen, label ("SEL Base: Mareep", "?????" when never seen) }, or nil.
function DexNavMenu:baseButton(row)
  local base = DexNav().baseOf(row, self:pokemon())
  if not base then return nil end
  local seen = DexNav().isSeen(self.game and self.game.save, base)
  local name = DexNavMenu.UNSEEN
  if seen then
    local def = (self:pokemon() or {})[base]
    name = self.names[base] or (def and def.name) or base
  end
  return { species = base, seen = seen, label = DexNavMenu.BASE .. name }
end

function DexNavMenu:openCard()
  if not self:currentRow() then return false end
  self.card = true
  self.message, self.messageFor = nil, 0
  self:playSfx("Sfx_ReadText2")
  self.dirty = true
  return true
end

-- Left and right on the card: the way's previous and next species.
function DexNavMenu:cardStep(delta)
  local w, i = self:wayIndex()
  if not w then return false end
  if not self:setWayIndex(w, i + delta) then return false end
  self.message, self.messageFor = nil, 0
  return true
end

function DexNavMenu:playSfx(name)
  local world = self.game and self.game.world
  if world and world.playSfxNamed then world:playSfxNamed(name) end
end

function DexNavMenu:say(reason)
  self.message = DexNavMenu.REFUSALS[reason] or DexNavMenu.REFUSALS.nothing
  self.messageFor = DexNavMenu.MESSAGE_FRAMES
  self:playSfx("Sfx_Wrong")
  self.dirty = true
end

-- The battle: the DexNav and START close first.
function DexNavMenu:closeAll()
  if self.closed then return end
  self.closed = true
  local game = self.game
  local stack = game and game.stack
  if not stack then return end
  stack:pop()
  local StartMenu = package.loaded["src.ui.gen2.StartMenu"]
  local top = stack.top and stack:top()
  if StartMenu and PhoneMenu.isStartMenu(top) then
    StartMenu.lastIndex = top.list and top.list.index or StartMenu.lastIndex
    stack:pop()
  end
end

-- Why a call of `row` on `page` is refused, or nil.
function DexNavMenu:refusal(page, row)
  if page and not DexNav().canCall(self.game and self.game.save) then return "antenna" end
  if page and self.tod ~= self.info.now then return "hour" end
  return DexNav().refusal(page, row, self.info.callable, self.info.why, self.info)
end

-- opts.base: the row's base form (SELECT on the card).
function DexNavMenu:call(page, row, opts)
  local why = self:refusal(page, row)
  if why then return self:say(why) end
  self:playSfx("Sfx_ReadText2")
  local ok, reason = DexNav().call(self.game, self.info, row, function() self:closeAll() end, opts)
  if not ok and not self.closed then self:say(reason) end
end

function DexNavMenu:pickRandom()
  if not DexNav().canCall(self.game and self.game.save) then return self:say("antenna") end
  if self.tod ~= self.info.now then return self:say("hour") end
  local page, row = DexNav().pickRandom(self:pages(), self.info.callable)
  if not page then return self:say("nothing") end
  return self:call(page, row)
end

-- SELECT: the next time of day, the cursor on the same line and column.
function DexNavMenu:nextTod()
  self.tod = DexNav().nextTod(self.tod)
  self:build()
  self:clamp()
  self.dirty = true
end

-- One arrow.  Returns true when the view changed.
function DexNavMenu:press(key)
  local line = self.lines[self.line]
  if not line then return false end
  if key == "left" then
    if self.col <= 1 then return false end
    self.col = self.col - 1
  elseif key == "right" then
    if self.col >= #line.rows then return false end
    self.col = self.col + 1
  elseif key == "up" then
    if self.line <= 1 then return false end
    self.line = self.line - 1
  elseif key == "down" then
    if self.line >= #self.lines then return false end
    self.line = self.line + 1
  else
    return false
  end
  self:clamp()
  return true
end

function DexNavMenu:close()
  if self.closed then return end
  self.closed = true
  if self.onClose then self.onClose() end
end

function DexNavMenu:update(_dt)
  self.clock = self.clock + 1
  if self.closed then return end
  if self.messageFor > 0 then
    self.messageFor = self.messageFor - 1
    if self.messageFor == 0 then self.message = nil; self.dirty = true end
  end
  local input = self.game and self.game.input
  if not input then return end
  if self.card then return self:updateCard(input) end
  if input:wasPressed("b") then
    self:playSfx("Sfx_ReadText2")
    return self:close()
  elseif input:wasPressed("a") then
    return self:openCard()
  elseif input:wasPressed("select") then
    self:playSfx("Sfx_ReadText2")
    return self:nextTod()
  elseif input:wasPressed("start") then
    return self:pickRandom()
  end
  for _, key in ipairs({ "up", "down", "left", "right" }) do
    if input:wasPressed(key) then
      if self:press(key) then self.dirty = true end
      return
    end
  end
end

-- The card's keys: B back to the area, A calls, SELECT calls the base
-- form (an evolved row only), left and right.
function DexNavMenu:updateCard(input)
  if input:wasPressed("b") then
    self:playSfx("Sfx_ReadText2")
    self.card = false
    self.message, self.messageFor = nil, 0
    self.dirty = true
  elseif input:wasPressed("a") then
    self:call(self:currentPage(), self:currentRow())
  elseif input:wasPressed("select") then
    local row = self:currentRow()
    if row and DexNav().baseOf(row, self:pokemon()) then
      self:call(self:currentPage(), row, { base = true })
    end
  elseif input:wasPressed("left") then
    if self:cardStep(-1) then self.dirty = true end
  elseif input:wasPressed("right") then
    if self:cardStep(1) then self.dirty = true end
  end
end

function DexNavMenu:wantsFillScale() return true end
function DexNavMenu:drawsWidescreen() return true end

function DexNavMenu:drawPanel()
  require(ROOT .. "ui.DexNavView").draw(self:view(), self.ctx, self.game)
end

function DexNavMenu:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function DexNavMenu:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

function DexNavMenu.apply(mod, cache, Log)
  local ctx
  local function context()
    if not ctx then
      ctx = require(ROOT .. "ui.Pokedex").context(cache)
      ctx.log = Log and Log.say
      local ok, battleUi = pcall(cache.data, cache, "battle_ui")
      ctx.battleUi = ok and battleUi or nil
    end
    return ctx
  end
  mod.content.screens:register("GleamingDexNav", {
    new = function(game, opts) return DexNavMenu.new(context(), game, opts) end,
  })
  if Log then Log.say("dexnav: the screen (the area)") end
end

return DexNavMenu
