-- The colours of the move animations in Papermon's 3D scenes
-- (docs/dev/papermon.md).
--
-- A Game Boy move flashes by permuting palettes, against a white screen.
-- Papermon applies the same bytes to a painted arena, where they read
-- differently: "the background goes black" turns the whole world into its
-- negative, a Pokemon that melts into the white screen becomes a white
-- cut-out, and the white of a bubble (colour 0) is a hole.  And its shake
-- keeps the colours of the last flash (Wave Crash after Psychic shook a
-- negative arena).
--
-- So, while it prepares a frame of an animation: the arena goes dark or
-- light by the byte's background, the Pokemon keep their colours (a tint of
-- their own is a veil over them) and the bubbles are filled.  The 2D screen
-- and the battle's rules see nothing.
local ROOT = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. "."
local Patch = require(ROOT .. "Patch")
local PapermonFx = {}

PapermonFx.IDENTITY = 0xE4
-- How far the arena goes: the brightest its black and the darkest its white
-- get, so that the scene is always there.
PapermonFx.LIGHT, PapermonFx.DARK = 0.75, 0.3
-- How far a Pokemon's veil goes to white and to black.
PapermonFx.MON_LIGHT, PapermonFx.MON_DARK = 0.7, 0.75
-- How much of a palette put on a Pokemon shows.
PapermonFx.MON_TINT = 0.55
-- How solid the white in a bubble is.
PapermonFx.BUBBLE = 0.6

-- Whether a frame of an animation is being prepared; `ask`: the next range
-- asked is the arena's.
PapermonFx.state = { on = false, ask = false, byte = nil, shake = false }

-- ------------------------------------------------------------ the colours

-- The shade (0 white to 3 black) that `byte` gives colour `i`.
local function shadeOf(byte, i)
  return math.floor(byte / 4 ^ i) % 4
end

-- What black and white become in the arena under the palette byte `byte`.
-- A palette darker at its white end than at its black one is a negative:
-- its background is what counts.
function PapermonFx.arena(byte)
  local white, black = shadeOf(byte, 0), shadeOf(byte, 3)
  local v0 = 1 - (1 - PapermonFx.DARK) * white / 3
  if white > 0 and white >= black then return 0, v0 end
  return PapermonFx.LIGHT * (1 - black / 3), v0
end

-- -1 (all white) to 1 (all black): how far `byte` moves the four shades.
function PapermonFx.veil(byte)
  local sum = 0
  for i = 0, 3 do sum = sum + shadeOf(byte, i) - i end
  return sum / 6
end

-- `colors` (0 to 255) with `k` (0 to 1) of what `to(i)` answers for each.
local function mixed(colors, k, to)
  local out = {}
  for i, c in ipairs(colors) do
    local t = to(i)
    out[i] = { c[1] + (t[1] - c[1]) * k, c[2] + (t[2] - c[2]) * k, c[3] + (t[3] - c[3]) * k }
  end
  return out
end

local WHITE, BLACK = { 255, 255, 255 }, { 0, 0, 0 }
-- `colors` under the veil of `byte`.
function PapermonFx.veiled(colors, byte)
  if not colors then return colors end
  local veil = PapermonFx.veil(byte)
  if veil < 0 then return mixed(colors, -veil * PapermonFx.MON_LIGHT, function() return WHITE end) end
  return mixed(colors, veil * PapermonFx.MON_DARK, function() return BLACK end)
end

-- `colors` with a palette a move puts on the whole Pokemon (Dazzling Gleam's
-- pink) halfway in.
function PapermonFx.tinted(colors, tint)
  if not colors then return tint end
  return mixed(colors, PapermonFx.MON_TINT, function(i) return tint[i] or colors[i] end)
end

-- ------------------------------------------------------------ the bubbles

local TILE = 8
local LIGHT_GREY = 170 / 255

-- The clear pixels joined to (x, y) in its tile, and whether they touch the
-- light grey that lines a bubble inside its black edge.
local function region(data, x, y, seen)
  local w = data:getWidth()
  local left, top = x - x % TILE, y - y % TILE
  local cells, stack, inside = {}, { { x, y } }, false
  while #stack > 0 do
    local px, py = unpack(table.remove(stack))
    local key = py * w + px
    if px >= left and px < left + TILE and py >= top and py < top + TILE and not seen[key] then
      local r, _, _, a = data:getPixel(px, py)
      if a == 0 then
        seen[key] = true
        cells[#cells + 1] = { px, py }
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          stack[#stack + 1] = { px + d[1], py + d[2] }
        end
      elseif math.abs(r - LIGHT_GREY) < 0.1 then
        inside = true
      end
    end
  end
  return cells, inside
end

-- Fills the inside of the bubbles of a sheet, tile by tile.  Returns it.
function PapermonFx.fillBubbles(data)
  local w, h = data:getDimensions()
  local seen = {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local cells, inside = region(data, x, y, seen)
      if inside then
        for _, at in ipairs(cells) do data:setPixel(at[1], at[2], 1, 1, 1, PapermonFx.BUBBLE) end
      end
    end
  end
  return data
end

local filled = {}
-- The filled sheet at `path`, or nil when it is not the bubbles' (or cannot
-- be read: the sheet as it is).
function PapermonFx.bubbles(path)
  if type(path) ~= "string" or not path:find("battle_anim_gfx_bubble%.png$") then return nil end
  if filled[path] == nil then
    local ok, image = pcall(function()
      local data = PapermonFx.fillBubbles(require("src.render.Assets").imageData(path))
      return love.graphics.newImage(data)
    end)
    filled[path] = ok and image or false
  end
  return filled[path] or nil
end

-- ------------------------------------------------------------ installing

-- Runs `prepare(state, ...)` with the animation's palette byte put away.  The
-- fade at a battle's end is Papermon's.
function PapermonFx.frame(prepare, battle, ...)
  local bg = type(battle) == "table" and battle.anim and battle.anim.bg
  if not bg or (battle.exitFadeBgp and battle:exitFadeBgp()) then return prepare(battle, ...) end
  local st, byte = PapermonFx.state, bg.bgp
  st.on, st.ask, st.byte = true, true, byte
  st.shake = (bg.scx or 0) ~= 0 or (bg.scy or 0) ~= 0
  bg.bgp = nil
  local result = { pcall(prepare, battle, ...) }
  bg.bgp = byte
  st.on, st.ask, st.byte = false, false, nil
  if not result[1] then error(result[2], 0) end
  return unpack(result, 2)
end

-- What the scene asks of a byte: first the arena's (nil: put away by
-- `frame`), then an animated sprite's own.
function PapermonFx.range(own, byte)
  local st = PapermonFx.state
  if not st.on then return own(byte) end
  if st.ask then
    st.ask = false
    if st.byte and st.byte ~= PapermonFx.IDENTITY then
      local v3, v0 = PapermonFx.arena(st.byte)
      return v3, v0, false
    end
    -- A shake is drawn through the swatch: it is written again.
    return 0, 1, not st.shake
  end
  if not byte or byte == PapermonFx.IDENTITY then return own(byte) end
  local veil = PapermonFx.veil(byte)
  return 0, 1 - math.max(0, veil) * PapermonFx.MON_DARK, false
end

-- The Pokemon's colours and the effects' sheets, only while a frame is on.
local function installPatches()
  local View, BattleState = require("src.ui.gen2.BattleAnimView"), require("src.ui.gen2.BattleState")
  local shade, image = Patch.original(View, "shadeColors"), Patch.original(View, "image")
  Patch.wrap(View, "shadeColors", function(colors, byte)
    if PapermonFx.state.on and byte then return PapermonFx.veiled(colors, byte) end
    return shade(colors, byte)
  end)
  Patch.wrap(View, "image", function(self, path)
    return PapermonFx.state.on and PapermonFx.bubbles(path) or image(self, path)
  end)
  local cached = Patch.original(BattleState, "cachedMonColors")
  Patch.wrap(BattleState, "cachedMonColors", function(self, ...)
    local tint = PapermonFx.state.on and self.cartPicTint
    if not tint then return cached(self, ...) end
    self.cartPicTint = nil
    local ok, colors = pcall(cached, self, ...)
    self.cartPicTint = tint
    if not ok then error(colors, 0) end
    return PapermonFx.tinted(colors, tint)
  end)
end

function PapermonFx.install(scene)
  if scene.gleamingFx or type(scene.bgpRange) ~= "function" then return false end
  scene.gleamingFx = true
  local prepare, range = scene.prepare, scene.bgpRange
  scene.prepare = function(...) return PapermonFx.frame(prepare, ...) end
  scene.bgpRange = function(byte) return PapermonFx.range(range, byte) end
  installPatches()
  return true
end

return PapermonFx
