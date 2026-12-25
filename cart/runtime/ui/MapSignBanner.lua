-- Polished's map name sign: the sliding banner.
--
-- engine/events/map_name_sign.asm.  Crystal draws a board for a fixed time;
-- Polished slides a three-row window up from the bottom of the screen, framed
-- by the map's sign (wSign, the high nibble of the map header's environment
-- byte: SIGN_WOOD, SIGN_CITY, SIGN_FOREST, SIGN_CAVE, SIGN_ROUTE, SIGN_WATER
-- or SIGN_BUILDING), with the landmark's name centred in its middle row and
-- the sign's palette (SignPals) in PAL_BG_TEXT.
--
-- The timer, wLandmarkSignTimer, counts down once per overworld frame
-- (PlaceMapNameSign, from HandleMapBackground):
--   $73-$68  the old sign slides out (WY = 144 - 2 * (timer - $68))
--   $67-$65  the new sign's graphics load (InitMapNameFrame at $65)
--   $64-$59  the sign slides in (WY = 120 + 2 * (timer - $59))
--   $58-$0c  the sign stands at WY 120
--   $0b-$00  the sign slides out (WY = 144 - 2 * timer)
-- InitMapNameSign picks the timer a new sign starts at from where the old
-- one is, so a sign that is up slides out before the next slides in.  A
-- player event other than a connection or a turn on the spot zeroes the
-- timer (CheckPlayerState), which takes the sign down at once.
--
-- Which maps show a sign at all is MapSign.lua (InitMapNameSign's rules).
-- The engine's MapNameSign keeps the decision; the cart takes its board
-- away and draws this banner instead (cart-seams.md: MapNameSign.init,
-- .cancel, .frame and .draw are wrapped).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MapSignBanner = {}

MapSignBanner.SLIDEOLD = 0x74
MapSignBanner.LOADGFX = 0x68
MapSignBanner.SLIDEIN = 0x65
MapSignBanner.VISIBLE = 0x59
MapSignBanner.SLIDEOUT = 0x0c
MapSignBanner.SCREEN_H = 144
MapSignBanner.TOP = 144 - 3 * 8
MapSignBanner.NAME_TILES = 18
MapSignBanner.NOTE = "♪"

-- InitMapNameSign's .value_ok: the timer a new sign starts from, given the
-- timer now (0 when no sign is up).
function MapSignBanner.startTimer(t)
  t = t or 0
  local L, V, O = MapSignBanner.LOADGFX, MapSignBanner.VISIBLE, MapSignBanner.SLIDEOUT
  if t >= L then return t end                    -- the old one is sliding out already
  if t < O then return t + L end                  -- sliding out: carry on from there
  if t < V then return MapSignBanner.SLIDEOLD end -- standing: slide it out from the top
  local d = t - V
  if d < O then return MapSignBanner.SLIDEOLD - d end -- sliding in: turn back where it is
  return L                                        -- still loading: load again
end

-- One PlaceMapNameSign call.  `t` is the timer before it; returns the timer
-- after it, the window's WY (nil when the call leaves WY alone) and which
-- sign the window shows ("old" while the previous one slides out).
function MapSignBanner.place(t)
  local L = MapSignBanner.LOADGFX
  local H = MapSignBanner.SCREEN_H
  if t <= 0 then return 0, H, nil end
  local after = t - 1
  if t >= L then return after, H - 2 * (t - L), "old" end
  if t >= L - 1 then return after, nil, nil end
  if t > MapSignBanner.SLIDEIN then return after, nil, nil end -- LoadMapNameSignGFX
  local wy
  if after >= MapSignBanner.VISIBLE then
    wy = MapSignBanner.TOP + 2 * (after - MapSignBanner.VISIBLE)
  elseif after >= MapSignBanner.SLIDEOUT then
    wy = MapSignBanner.TOP
  else
    wy = H - 2 * after
  end
  return after, wy, "new"
end

-- InitMapNameFrame: the 20x3 tile layout.  Each cell is { tile, xflip }:
-- tile 0-7 is the sign's frame ($f3-$fa), "name" + n is the n-th name tile.
function MapSignBanner.layout()
  local rows = { {}, {}, {} }
  local function fill(row, first, second)
    -- .FillTopBottom from `first`: two of `second`, then four runs of two
    -- `first` and two `second`.
    local out = { second, second }
    for _ = 1, 4 do
      out[#out + 1] = first; out[#out + 1] = first
      out[#out + 1] = second; out[#out + 1] = second
    end
    for i, tile in ipairs(out) do rows[row][i] = { tile = tile } end
  end
  rows[1][0] = { tile = 0 }
  fill(1, 1, 2)
  rows[1][19] = { tile = 0, xflip = true }
  rows[2][0] = { tile = 3 }
  for i = 1, 18 do rows[2][i] = { name = i - 1 } end
  rows[2][19] = { tile = 4, xflip = true }
  rows[3][0] = { tile = 5 }
  fill(3, 6, 7)
  rows[3][19] = { tile = 5, xflip = true }
  return rows
end

-- LoadMapNameSignGFX's centring: the name's first tile within the 18.
function MapSignBanner.nameOffset(length)
  return math.floor(math.max(0, MapSignBanner.NAME_TILES - length) / 2)
end

-- The menu_gfx label of a sign's frame, by signOrder's name (Signs is a
-- pointer table, data/maps/map_name_signs.asm; eight 2bpp tiles each).
MapSignBanner.FRAMES = {
  SIGN_WOOD = "WoodSignGFX", SIGN_CITY = "CitySignGFX", SIGN_FOREST = "ForestSignGFX",
  SIGN_CAVE = "CaveSignGFX", SIGN_ROUTE = "RouteSignGFX", SIGN_WATER = "WaterSignGFX",
  SIGN_BUILDING = "BuildingSignGFX",
}
function MapSignBanner.frameLabel(sign)
  return MapSignBanner.FRAMES[sign] or MapSignBanner.FRAMES.SIGN_WOOD
end

-- The banner's timer: init, cancel and the frame clock.
function MapSignBanner.applyTimer(K)
  local MapNameSign, signOf = K.MapNameSign, K.signOf
  -- The banner's state lives beside the engine's: world.cartMapSign.
  local init = Patch.original(MapNameSign, "init")
  Patch.wrap(MapNameSign, "init", function(world, via, ...)
    local results = { init(world, via, ...) }
    if world then
      local s = world.cartMapSign or { timer = 0 }
      -- A warp, a fly or a continue is a player event: CheckPlayerState
      -- zeroes the timer before the new map loads.  A connection keeps it.
      if via ~= "connection" then s.timer, s.wy = 0, nil end
      if world.mapSign then
        s.old = s.current
        s.current = {
          name = world.mapSign.name or "",
          sign = signOf(world),
        }
        s.timer = MapSignBanner.startTimer(s.timer)
        world.mapSign = nil
      end
      world.cartMapSign = s
    end
    return unpack(results)
  end)

  local function cancel(world)
    local s = world and world.cartMapSign
    if s then s.timer, s.wy = 0, nil end
  end
  local cancelSign = Patch.original(MapNameSign, "cancel")
  Patch.wrap(MapNameSign, "cancel", function(world, ...)
    cancel(world)
    return cancelSign(world, ...)
  end)

  -- A text box or a running script is a player event's (talking, a
  -- trigger, a sign post): the timer goes to 0.  Checked on the frame clock,
  -- which runs while a text box holds the stack and the world's own update
  -- does not.
  local function interrupted(world)
    return world.textbox or (world.vm and world.vm.running and world.vm:running())
  end

  local frame = Patch.original(MapNameSign, "frame")
  Patch.wrap(MapNameSign, "frame", function(world, ...)
    local s = world and world.cartMapSign
    if s and (s.timer or 0) > 0 and interrupted(world) then cancel(world) end
    if s and (s.timer or 0) > 0 and not world.mapSetup then
      local after, wy, which = MapSignBanner.place(s.timer)
      s.timer = after
      if wy then s.wy = wy end
      if which then s.showing = which end
      if s.timer == 0 then s.wy = nil end
    end
    return frame(world, ...)
  end)
end

-- The banner drawn: the note glyph, the frame and the slide.
function MapSignBanner.applyDraw(K)
  local font, pals, cache, Log = K.font, K.pals, K.cache, K.Log
  local MapNameSign, Font, GbcPalette, LAYOUT = K.MapNameSign, K.Font, K.GbcPalette, K.LAYOUT
  local frameImage = K.frameImage
  -- The note's glyph from the cache's font sheet (its charmap's code, on a
  -- sheet that starts at mainBase).
  local noteImage, noteQuad
  local function noteGlyph()
    if noteImage ~= nil then return noteImage or nil, noteQuad end
    noteImage = false
    local code
    for _, entry in ipairs(font.charmap or {}) do
      if entry.seq == MapSignBanner.NOTE then code = entry.code end
    end
    if not (code and font.image) then return nil end
    local ok, img = pcall(function()
      local i = love.graphics.newImage(cache:assetPath(font.image))
      i:setFilter("nearest", "nearest")
      return i
    end)
    if not (ok and img) then return nil end
    local index = code - (font.mainBase or 0x80)
    local perRow = font.glyphsPerRow or 16
    local w, h = img:getDimensions()
    noteImage = img
    noteQuad = love.graphics.newQuad((index % perRow) * 8, math.floor(index / perRow) * 8, 8, 8, w, h)
    return noteImage, noteQuad
  end

  local function drawBanner(world, w, h, posLift)
    local s = world.cartMapSign
    local wy = s and s.wy
    if not wy or wy >= MapSignBanner.SCREEN_H or world.textbox then return end
    local shown = s.showing == "old" and s.old or s.current
    if not shown then return end
    local img, q = frameImage(shown.sign)
    if not img then return end
    local colors = pals[shown.sign]
    local G = love.graphics
    local scale = world:fitScale()
    local Playfield = require("src.render.Playfield")
    local ox = Playfield.snap((w - 160 * scale) / 2)
    local oy = Playfield.snap((h - 144 * scale) / 2) - (posLift or 0)
    G.push()
    G.translate(ox, oy)
    G.scale(scale, scale)
    local sx, sy, sw, sh = G.getScissor()
    G.intersectScissor(ox, oy, 160 * scale, 144 * scale)
    local name = shown.name or ""
    local length = #Font.encode(name)
    local function body()
      -- The name area is opaque space in colour 0.
      G.setColor(1, 1, 1, 1)
      G.rectangle("fill", 0, wy, 160, 24)
      for row = 1, 3 do
        for col = 0, 19 do
          local cell = LAYOUT[row][col]
          if cell and cell.tile then
            local x, y = col * 8, wy + (row - 1) * 8
            if cell.xflip then
              G.draw(img, q[cell.tile], x + 8, y, 0, -1, 1)
            else
              G.draw(img, q[cell.tile], x, y)
            end
          end
        end
      end
      local x = (1 + MapSignBanner.nameOffset(length)) * 8
      -- The song banner's note is Polished's glyph (the
      -- engine's charmap is Crystal's, which has none).
      local note = MapSignBanner.NOTE
      if name:sub(1, #note) == note then
        local img2, quad = noteGlyph()
        if img2 then G.draw(img2, quad, x, wy + 8) end
        name, x = name:sub(#note + 1), x + 8
      end
      Font.draw(name, x, wy + 8)
    end
    if colors and GbcPalette.available() then GbcPalette.with(colors, body) else body() end
    if sx then G.setScissor(sx, sy, sw, sh) else G.setScissor() end
    G.pop()
    G.setColor(1, 1, 1, 1)
  end

  local draw = Patch.original(MapNameSign, "draw")
  Patch.wrap(MapNameSign, "draw", function(world, w, h, posLift, ...)
    if world and world.cartMapSign then
      local ok, err = pcall(drawBanner, world, w, h, posLift)
      if not ok and not MapSignBanner.drawError then
        MapSignBanner.drawError = tostring(err)
        if Log then Log.say("map sign: draw failed: %s", MapSignBanner.drawError) end
      end
      return
    end
    return draw(world, w, h, posLift, ...)
  end)
end

function MapSignBanner.apply(_mod, cache, Log)
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  local font = load("font") or {}
  local pals = font.signPals or {}
  local graphics = (load("menu_gfx") or {}).graphics or {}
  local order = (load("constants") or {}).signOrder or {}
  if not next(pals) or not graphics.WoodSignGFX then
    if Log then Log.say("map sign: Crystal's board (no sign palettes in the cache)") end
    return false
  end
  local MapNameSign = require("src.world.gen2.MapNameSign")
  local Font = require("src.render.Font")
  local GbcPalette = require("src.render.GbcPalette")
  local LAYOUT = MapSignBanner.layout()

  local images, quads = {}, {}
  local function frameImage(sign)
    local label = MapSignBanner.frameLabel(sign)
    if images[label] ~= nil then return images[label] or nil, quads[label] end
    images[label] = false
    local record = graphics[label]
    if not (record and record.image) then return nil end
    local ok, img = pcall(function()
      local i = love.graphics.newImage(cache:assetPath(record.image))
      i:setFilter("nearest", "nearest")
      return i
    end)
    if ok and img then
      images[label] = img
      local w, h = img:getDimensions()
      local wide = math.floor(w / 8)
      quads[label] = {}
      for n = 0, 7 do
        quads[label][n] = love.graphics.newQuad((n % wide) * 8, math.floor(n / wide) * 8, 8, 8, w, h)
      end
    end
    return images[label] or nil, quads[label]
  end

  local function signOf(world)
    local def = world and world.map and world.map.def
    local sign = def and def.sign
    if type(sign) == "number" then sign = order[sign + 1] end
    return pals[sign] and sign or order[1]
  end
  -- The song banner frames itself with the map's sign.
  MapSignBanner.signOf = signOf

  local K = { font = font, pals = pals, graphics = graphics, order = order, cache = cache, Log = Log,
    MapNameSign = MapNameSign, Font = Font, GbcPalette = GbcPalette, LAYOUT = LAYOUT,
    frameImage = frameImage, signOf = signOf }
  MapSignBanner.applyTimer(K)
  MapSignBanner.applyDraw(K)
  if Log then Log.say("map sign: Polished's sliding banner (%d signs)", #order) end
  MapSignBanner.active = true
  return true
end

return MapSignBanner
