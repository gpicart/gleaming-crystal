-- The house's decorating mode.
--
-- Not Polished's: the cart's own screen, in the manner of Gen 3's secret
-- bases.  Opened from the house's table ("Decorate the room?"), it sits
-- over the overworld (not opaque: the room stays drawn and the player
-- stands still, since only the top of the stack updates):
--
--   * a cursor the size of a cell moves over the room with the pad; the
--     cell under it is tinted free (green), taken (yellow) or not allowed
--     (red), and it never goes onto the player's own cell;
--   * a line at the bottom names what is under the cursor (playtest,
--     2026-11-23: it no longer counts the floor pieces, a number left from
--     the old twelve-piece limit; the only limit is the cells, and a piece
--     that would cut the way from the door is refused, "That would block
--     the way.");
--   * A on a free cell or anchor: the owned decorations that fit there,
--     grouped as the bedroom's menu groups them, and the one chosen is set
--     up; A on a piece: SET UP (on the carpet, a floor piece over it), MOVE
--     (the piece follows the cursor, A drops it, B puts it back), PUT AWAY,
--     CANCEL;
--   * SELECT puts everything away after a yes/no; B leaves, and
--     onClose(changed) says whether the room has to load again.
--
-- The model is HouseDecor.lua's; this file is the input and the drawing.
-- `press(key)` is the whole input, so the unit test drives it without a
-- window.  env: layout, attrOf(id), name(id), owns(id), categories
-- ({ label, members }), player ({ x, y }), cursor ({ x, y }), sfx(name).
local MODULE = ...
local PREFIX = (MODULE or "cart.runtime.ui.HouseDecorMode"):gsub("ui%.HouseDecorMode$", "")

local Mode = {}
Mode.__index = Mode
Mode.isOpaque = false

Mode.TEXT = {
  nothing = "There's nothing\nto set up here.",
  limit = "The room can't\nhold any more.",
  noFit = "It won't fit\nthere.",
  blocked = "That would block\nthe way.",
  setUp = "Set up the\n%s.",
  putAway = "Put away the\n%s.",
  clearAsk = "Put everything\naway?",
  cleared = "Everything was\nput away.",
  empty = "There's nothing\nto put away.",
  riders = "Take off what's\non it first.",
}
-- Why a greyed row won't go on the cursor (HouseDecor.why): the line at
-- the bottom while it is picked, and the message when it is chosen.
Mode.WHY = {
  floor = { line = "Goes on the floor", say = "That goes on\nthe floor." },
  wall = { line = "Goes on the wall", say = "That goes on\nthe wall." },
  taken = { line = "Something's there", say = "Something's\nalready there." },
  blocked = { line = "Blocks the way", say = "That would block\nthe way." },
  limit = { line = "The room is full", say = "The room can't\nhold any more." },
  player = { line = "You're standing here", say = "You're standing\nthere." },
}
-- A greyed row: the paper over it at this alpha (BoxView's DIM_ALPHA).
Mode.DIM_ALPHA = 0.6
Mode.ACTIONS = { setup = "Set Up", move = "Move", away = "Put Away", cancel = "Cancel" }
Mode.TINTS = {
  free = { 0.25, 0.85, 0.35, 0.45 },
  taken = { 0.95, 0.80, 0.20, 0.45 },
  no = { 0.90, 0.25, 0.20, 0.45 },
}
Mode.VISIBLE = 6

local function HD() return require(PREFIX .. "HouseDecor") end

function Mode.new(game, env)
  local self = setmetatable({}, Mode)
  self.game = game
  self.env = env
  local c = env.cursor or { env.player[1], env.player[2] - 1 }
  self.x, self.y = c[1], c[2]
  if self:isPlayer(self.x, self.y) then self.x, self.y = self:stepFrom(self.x, self.y, 0, -1) end
  self.changed = false
  self.menu = nil     -- { title, labels, index, scroll, onPick(i), onCancel() }
  self.message = nil  -- text; A or B dismisses
  self.ask = nil      -- { text, index, onAnswer(yes) }
  self.moving = nil   -- { index, x, y } the piece being moved, where it was
  self.delay = 10
  self.screenId = "GleamingHouseDecor"
  return self
end

function Mode:isPlayer(x, y)
  local p = self.env.player
  return p and p[1] == x and p[2] == y
end

-- One step of the cursor from (x, y) by (dx, dy), over the player's cell,
-- inside the room; the same cell when there is nowhere to go.
function Mode:stepFrom(x, y, dx, dy)
  local W, H = HD().W, HD().H
  local nx, ny = x + dx, y + dy
  if self:isPlayer(nx, ny) then nx, ny = nx + dx, ny + dy end
  if nx < 0 or ny < 0 or nx >= W or ny >= H then return x, y end
  return nx, ny
end

function Mode:sfx(name) if self.env.sfx then self.env.sfx(name) end end

-- A change made: the room redrawn under the mode.
function Mode:touched()
  self.changed = true
  if self.env.refresh then self.env.refresh() end
end

function Mode:say(text) self.message = text end

-- The line at the bottom: what is under the cursor, or in a list why the
-- greyed row picked won't go there.
function Mode:status()
  local env, H = self.env, HD()
  local m = self.menu
  local note = m and m.notes and m.notes[m.index]
  if note then return (Mode.WHY[note] or Mode.WHY.taken).line end
  local name = ""
  if self.moving then
    local p = H.pieces(env.layout)[self.moving.index]
    name = p and env.name(p.id) or ""
  else
    local i = H.at(env.layout, env.attrOf, self.x, self.y)
    local p = i and H.pieces(env.layout)[i]
    if p then name = env.name(p.id) end
  end
  return name
end

function Mode:tint()
  local env, H = self.env, HD()
  if self.moving then
    local p = H.pieces(env.layout)[self.moving.index]
    local ok = p and H.fitsAt(env.layout, env.attrOf, p.id, self.x, self.y, self.moving.index, env.player)
    return ok and "free" or "no"
  end
  return H.tint(env.layout, env.attrOf, self.x, self.y)
end

-- `notes` (optional): per row, nil when it can be picked, else why not
-- (Mode.WHY's key, or true for a group with nothing that fits): drawn grey.
local function openMenu(self, labels, onPick, onCancel, notes)
  self.menu = { labels = labels, index = 1, scroll = 0, onPick = onPick, onCancel = onCancel, notes = notes }
end

-- The list of everything owned: what fits on the cursor as before, the
-- rest grey with why at the bottom (playtest 2026-11-27), when something
-- fits there at all.  One group
-- straight to its rows, several as the categories first.
function Mode:openSetUp()
  local env, H = self.env, HD()
  -- Nothing fits here at all: said as before, not a list all grey.
  local fit, why = H.candidates(env.layout, env.attrOf, env.categories, env.owns, self.x, self.y, env.player)
  if #fit == 0 then
    self:sfx("Sfx_Wrong")
    return self:say((why == "limit" and Mode.TEXT.limit) or (why == "blocked" and Mode.TEXT.blocked)
      or Mode.TEXT.nothing)
  end
  local groups = H.offers(env.layout, env.attrOf, env.categories, env.owns, self.x, self.y, env.player)
  local x, y = self.x, self.y
  local function rows(g, back)
    local labels, notes = {}, {}
    for i, r in ipairs(g.rows) do
      labels[i] = env.name(r.id)
      if not r.ok then notes[i] = r.why end
    end
    labels[#labels + 1] = Mode.ACTIONS.cancel
    openMenu(self, labels, function(i)
      local r = g.rows[i]
      if not r then return back() end
      if not r.ok then
        self:sfx("Sfx_Wrong")
        return self:say((Mode.WHY[r.why] or Mode.WHY.taken).say)
      end
      local ok, _, tx, ty, swap = H.fitsAt(env.layout, env.attrOf, r.id, x, y, nil, env.player)
      if ok and H.place(env.layout, env.attrOf, r.id, tx, ty, swap) then
        self:touched()
        self.menu = nil
        self:sfx("Sfx_ReadText2")
        return self:say(Mode.TEXT.setUp:format(env.name(r.id)))
      end
      self.menu = nil
      self:sfx("Sfx_Wrong")
      self:say(Mode.TEXT.noFit)
    end, back, notes)
  end
  local function close() self.menu = nil end
  if #groups == 1 then return rows(groups[1], close) end
  local labels, notes = {}, {}
  for i, g in ipairs(groups) do
    labels[i] = g.label
    if not g.ok then notes[i] = g.rows[1].why end
  end
  labels[#labels + 1] = Mode.ACTIONS.cancel
  local function categories()
    openMenu(self, labels, function(i)
      if not groups[i] then return close() end
      rows(groups[i], categories)
    end, close, notes)
  end
  categories()
end

function Mode:openPiece(index)
  local env, H = self.env, HD()
  local p = H.pieces(env.layout)[index]
  local kind = H.kind(env.attrOf(p.id))
  local items = {}
  -- On the carpet a floor piece may still go: the carpet's own menu offers
  -- it first.  So under a wall piece, on a floor cell its mask leaves free.
  local free = (kind == "carpet" or kind == "rug") and H.isAllowed(self.x, self.y)
  if (kind == "wall" or kind == "furniture") and H.isAllowed(self.x, self.y) then
    free = true
    for _, c in ipairs(H.cells(kind, 1, p.x, p.y, env.attrOf(p.id), p.swap)) do
      if c[1] == self.x and c[2] == self.y then free = false end
    end
  end
  -- And on its top (furniture, PR 3: dolls on a table).
  for _, c in ipairs(H.mask(env.attrOf(p.id), "surface", p.x, p.y, p.swap)) do
    if c[1] == self.x and c[2] == self.y then free = true end
  end
  if free then items[#items + 1] = "setup" end
  items[#items + 1] = "move"
  items[#items + 1] = "away"
  items[#items + 1] = "cancel"
  local labels = {}
  for i, a in ipairs(items) do labels[i] = Mode.ACTIONS[a] end
  openMenu(self, labels, function(i)
    local a = items[i]
    self.menu = nil
    if a == "setup" then return self:openSetUp() end
    local riders = H.riders(env.layout, env.attrOf, index)
    if a == "move" then
      -- What stands on it does not ride along.
      if #riders > 0 then
        self:sfx("Sfx_Wrong")
        return self:say(Mode.TEXT.riders)
      end
      self.moving = { index = index, x = p.x, y = p.y, swap = p.swap }
      return
    end
    if a == "away" then
      -- What stands on it is put away with it (still owned).
      local before = 0
      for _, r in ipairs(riders) do if r < index then before = before + 1 end end
      for k = #riders, 1, -1 do H.remove(env.layout, riders[k]) end
      H.remove(env.layout, index - before)
      self:touched()
      self:sfx("Sfx_ReadText2")
      return self:say(Mode.TEXT.putAway:format(env.name(p.id)))
    end
  end, function() self.menu = nil end)
end

local function menuKey(self, key)
  local m = self.menu
  local n = #m.labels
  if key == "up" then
    m.index = m.index > 1 and m.index - 1 or n
  elseif key == "down" then
    m.index = m.index < n and m.index + 1 or 1
  elseif key == "a" then
    return m.onPick(m.index)
  elseif key == "b" then
    return m.onCancel()
  end
  if m.index <= m.scroll then m.scroll = m.index - 1 end
  if m.index > m.scroll + Mode.VISIBLE then m.scroll = m.index - Mode.VISIBLE end
end

-- One key: "up", "down", "left", "right", "a", "b", "select".
function Mode:press(key)
  local env, H = self.env, HD()
  if self.message then
    if key == "a" or key == "b" then self.message = nil end
    return
  end
  if self.ask then
    local q = self.ask
    if key == "up" or key == "down" then q.index = q.index == 1 and 2 or 1 return end
    if key == "a" or key == "b" then
      self.ask = nil
      return q.onAnswer(key == "a" and q.index == 1)
    end
    return
  end
  if self.menu then return menuKey(self, key) end
  local d = ({ up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } })[key]
  if d then
    self.x, self.y = self:stepFrom(self.x, self.y, d[1], d[2])
    return
  end
  if self.moving then
    if key == "a" then
      local p = H.pieces(env.layout)[self.moving.index]
      local ok, _, tx, ty, swap = H.fitsAt(env.layout, env.attrOf, p.id, self.x, self.y, self.moving.index, env.player)
      if ok then
        H.move(env.layout, env.attrOf, self.moving.index, tx, ty, swap)
        if tx ~= self.moving.x or ty ~= self.moving.y or swap ~= self.moving.swap then self:touched() end
        self.moving = nil
        self:sfx("Sfx_ReadText2")
      else
        self:sfx("Sfx_Wrong")
        self:say(Mode.TEXT.noFit)
      end
    elseif key == "b" then
      self.moving = nil
    end
    return
  end
  if key == "a" then
    local i = H.at(env.layout, env.attrOf, self.x, self.y)
    if i then return self:openPiece(i) end
    return self:openSetUp()
  elseif key == "select" then
    if #H.pieces(env.layout) == 0 then return self:say(Mode.TEXT.empty) end
    self.ask = { text = Mode.TEXT.clearAsk, index = 2, onAnswer = function(yes)
      if not yes then return end
      H.clear(env.layout)
      self:touched()
      self:say(Mode.TEXT.cleared)
    end }
  elseif key == "b" then
    self.done = true
  end
end

Mode.KEYS = { "up", "down", "left", "right", "a", "b", "select" }

function Mode:update(_dt)
  if self.done then return end
  if self.delay > 0 then
    self.delay = self.delay - 1
    return
  end
  local input = self.game and self.game.input
  if not input then return end
  for _, k in ipairs(Mode.KEYS) do
    if input:wasPressed(k) then
      self:press(k)
      break
    end
  end
  if self.done then
    local stack = self.game.stack
    if stack and stack:top() == self then stack:pop() end
    if self.env.onClose then self.env.onClose(self.changed) end
  end
end

-- ------------------------------------------------------------ drawing

-- The cell (x, y) on the window, from the world's camera (World:draw's own
-- arithmetic: (pixel - camera) * zoom / ratio).  nil off the flat path.
function Mode:cellRect(x, y, w, h)
  local world = self.game and self.game.world
  local cam = world and world.camera
  if not (cam and world.pixelZoomScale) then return nil end
  local d = require("src.render.Playfield").ratio()
  local s = world:pixelZoomScale() / d
  return (x * 16 - cam.x) * s, (y * 16 - cam.y) * s, 16 * (w or 1) * s, 16 * (h or 1) * s
end

-- While moving: the cells the piece would be drawn on (playtest
-- 2026-11-25: a bed or a palm is drawn on one column of its block, so the
-- whole block's square was not where it shows).
function Mode:footprint()
  local env, H = self.env, HD()
  if not self.moving then return 1, 1, self.x, self.y end
  local p = H.pieces(env.layout)[self.moving.index]
  local attr = env.attrOf(p.id)
  local kind, size = H.kind(attr)
  if kind == "floor" then return size, size, self.x, self.y end
  local tx, ty, swap = H.target(env.attrOf, p.id, self.x, self.y)
  if not tx then return 1, 1, self.x, self.y end
  local cells = H.mask(attr, "art", tx, ty, swap)
  if kind == "carpet" or #cells == 0 then return 2, 2, tx, ty end
  local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
  for _, c in ipairs(cells) do
    x0, y0 = math.min(x0, c[1]), math.min(y0, c[2])
    x1, y1 = math.max(x1, c[1]), math.max(y1, c[2])
  end
  return x1 - x0 + 1, y1 - y0 + 1, x0, y0
end

-- In 3D the frame draws the cursor in perspective (compat/VoxelDecorCursor.lua):
-- the footprint is left on the world for it, and the flat square below is
-- drawn only while the frame did not (2D, or the 3D off).
function Mode:drawCursor()
  local G = love.graphics
  local w, h, x, y = self:footprint()
  local world = self.game and self.game.world
  if world then
    local last = world.cartDecorCursor
    local env, H = self.env, HD()
    local top = w == 1 and h == 1 and env.layout and H.surfaces(env.layout, env.attrOf)[x .. "," .. y] ~= nil
    world.cartDecorCursor = { x = x, y = y, w = w, h = h, top = top or nil,
      tint = Mode.TINTS[self:tint()] or Mode.TINTS.no }
    -- (`perspective`: the last frame drew it, read by the tests.)
    self.perspective = last ~= nil and last.drawn == true
    if self.perspective then return end
  end
  local rx, ry, rw, rh = self:cellRect(x, y, w, h)
  if not rx then return end
  G.push()
  G.origin()
  local c = Mode.TINTS[self:tint()] or Mode.TINTS.no
  G.setColor(c[1], c[2], c[3], c[4])
  G.rectangle("fill", rx, ry, rw, rh)
  local t = math.max(2, math.floor(rw / 16 / w * 1.5))
  G.setColor(0.1, 0.1, 0.1, 1)
  G.setLineWidth(t)
  G.rectangle("line", rx + t / 2, ry + t / 2, rw - t, rh - t)
  G.setLineWidth(1)
  G.pop()
  G.setColor(1, 1, 1, 1)
end

local function drawList(Chrome, x, y, w, labels, index, scroll, notes)
  local rows = math.min(#labels, Mode.VISIBLE)
  Chrome.box(x, y, w, rows * 2 + 2)
  for row = 1, rows do
    local i = row + scroll
    local ty = y + row * 2 - 1 + 1
    if i == index then Chrome.cursor(x + 1, ty) end
    Chrome.print(labels[i], x + 2, ty)
    if notes and notes[i] then
      love.graphics.setColor(248 / 255, 248 / 255, 248 / 255, Mode.DIM_ALPHA)
      love.graphics.rectangle("fill", (x + 2) * 8, ty * 8, #labels[i] * 8, 8)
      love.graphics.setColor(1, 1, 1, 1)
    end
  end
end

function Mode:drawPanel()
  local Chrome = require("src.ui.gen2.Chrome")
  local Strings = require("src.core.Strings")
  if self.message or self.ask then
    Chrome.box(0, 12, 20, 6)
    local line = 14
    for part in (((self.message or self.ask.text) or "") .. "\n"):gmatch("(.-)\n") do
      Chrome.print(part, 1, line)
      line = line + 2
    end
    if self.ask then
      Chrome.box(14, 7, 6, 5)
      Chrome.print(Strings("YES"), 16, 8)
      Chrome.print(Strings("NO"), 16, 10)
      Chrome.cursor(15, self.ask.index == 1 and 8 or 10)
    end
  else
    Chrome.box(0, 15, 20, 3)
    Chrome.print(self:status(), 1, 16)
  end
  if self.menu then
    local m = self.menu
    local w = 2
    for _, l in ipairs(m.labels) do w = math.max(w, #l + 3) end
    w = math.min(20, w)
    drawList(Chrome, 20 - w, 0, w, m.labels, m.index, m.scroll, m.notes)
  end
  love.graphics.setColor(1, 1, 1, 1)
end

function Mode:draw()
  self:drawCursor()
  self:drawPanel()
end

-- The camera follows the cursor while the mode is up (the room is wider
-- than the screen), and the player again after: an instance field over
-- Camera:follow, taken off on the way out.
function Mode:enter()
  local cam = self.game and self.game.world and self.game.world.camera
  if not cam then return end
  local Camera = getmetatable(cam) and getmetatable(cam).__index
  local follow = type(Camera) == "table" and Camera.follow
  if not follow then return end
  local mode = self
  rawset(cam, "follow", function(c, _px, _py, vw, vh)
    return follow(c, mode.x * 16, mode.y * 16, vw, vh)
  end)
  self.camera = cam
end

function Mode:exit()
  local world = self.game and self.game.world
  if world then world.cartDecorCursor = nil end
  if self.camera then rawset(self.camera, "follow", nil) end
  self.camera = nil
end

-- Pushes the mode over the overworld.
function Mode.push(game, env)
  local mode = Mode.new(game, env)
  game.stack:push(mode)
  return mode
end

return Mode
