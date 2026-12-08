-- Playtest (2026-11-17): in 3D the Pokemon Center's healing machine showed
-- no balls while the nurse healed (they show in 2D).
--
-- Gmarc's lib/HealingMachine.lua draws the balls on the machine's tray at
-- slots it finds by looking for Crystal's machine in the map: tileset id
-- TILESET_POKECENTER and Crystal's tile grid (28-31 / 44-47 / 60-63 /
-- 76-79).  The cart's records are named GLEAMING_* and Polished draws the
-- machine with other tiles (in the Centers $04-$06, $14/$15, $24/$25,
-- $34/$35 and their mirrors: the grid reuse.lua stands his model on), so
-- it found none.
-- The cart answers the slots for its own records (HealingMachine.slots,
-- wrapped at run time) with his tray offsets: the reused model is his.
--
-- Playtest (2026-11-30): the Hall of Fame's machine showed no balls in 3D
-- either.  HealingMachine.draw returns early on world.healAnim.hof (the
-- HEALMACHINE_HALL_OF_FAME arm), and the mod's drawFx never draws the
-- engine's 2D overlay, so nothing came up.  The cart wraps draw as well:
-- on the Hall of Fame arm it answers its own six slots (VoxelHeal.hofSlots)
-- and lets his drawing run, solid balls and palette flashes included.
local VoxelHeal = {}

local M = 0x1000
-- Polished's machine, source tiles (M + tile when drawn X-flipped), per
-- tileset: the same drawing in four sheets (playtest, 2026-11-18:
-- Goldenrod's Pokemon Center, the Battle Tower's and the Battle Factory's
-- lobbies; reuse.lua stands his model on each).
VoxelHeal.GRIDS = {
  TILESET_POKECENTER = {
    { 0x04, 0x05, 0x06, M + 0x04 },
    { 0x14, 0x15, M + 0x15, M + 0x14 },
    { 0x24, 0x25, M + 0x25, M + 0x24 },
    { 0x34, 0x35, M + 0x35, M + 0x34 },
  },
  TILESET_POKECOM_CENTER = {
    { 0x2c, 0x2d, 0x2e, M + 0x2c },
    { 0x3c, 0x3d, M + 0x3d, M + 0x3c },
    { 0x4c, 0x4d, M + 0x4d, M + 0x4c },
    { 0x5c, 0x5d, M + 0x5d, M + 0x5c },
  },
  TILESET_BATTLE_TOWER_INSIDE = {
    { 0x20, 0x21, 0x0f, M + 0x20 },
    { 0x30, 0x31, M + 0x31, M + 0x30 },
    { 0x40, 0x41, M + 0x41, M + 0x40 },
    { 0x50, 0x51, M + 0x51, M + 0x50 },
  },
  -- Playtest (2026-12-08): Elm's machine (the cart's own model,
  -- voxel/props.lua lab_heal_machine), its tray in VoxelHeal.TRAYS.
  TILESET_LAB = {
    { 0x42, 0x43, 0x44, 0x45 },
    { 0x52, 0x53, M + 0x53, 0x54 },
    { 0x46, 0x00, 0x00, M + 0x46 },
    { 0x55, 0x56, M + 0x56, 0x57 },
  },
  TILESET_BATTLE_FACTORY = {
    { 0x10, 0x11, 0x12, M + 0x10 },
    { 0x20, 0x21, M + 0x21, M + 0x20 },
    { 0x30, 0x31, M + 0x31, M + 0x30 },
    { 0x40, 0x41, M + 0x41, M + 0x40 },
  },
}
-- His tray: six balls, three rows (z) of two (x), in voxels from the
-- grid's top-left corner, 10 voxels up (lib/HealingMachine.lua).
VoxelHeal.ROWS = { 10, 18, 26 }
VoxelHeal.COLUMNS = { 9, 22 }
VoxelHeal.HEIGHT = 10
-- A machine that is not his: its own tray, by tileset.  Elm's: the low
-- tray in the machine's mouth, between its pillars, 8 voxels up.
VoxelHeal.TRAYS = {
  TILESET_LAB = { rows = { 15, 22, 29 }, columns = { 11, 21 }, height = 8 },
}

-- A map tile as source tile (+ M when X-flipped), from its record.
local function sourceAt(map, record, tx, ty)
  local tile = map:tileAt(tx, ty)
  if tile == nil then return nil end
  local source = record.sources and record.sources[tile + 1] or tile
  local a = record.tileAttrs and record.tileAttrs[tile + 1]
  return source + ((a and a.xFlip) and M or 0)
end

-- The six slots of the first machine on `map` (nil when none or when the
-- map's record has no machine).
function VoxelHeal.slots(map)
  local record = map and map.tileset
  if type(record) ~= "table" then return nil end
  local g = VoxelHeal.GRIDS[record.base or record.cartId]
  if not g then return nil end
  local def = map.def or {}
  local tw, th = (def.width or 0) * 4, (def.height or 0) * 4
  for y = 0, th - #g do
    for x = 0, tw - #g[1] do
      local hit = true
      for r = 1, #g do
        for c = 1, #g[r] do
          if sourceAt(map, record, x + c - 1, y + r - 1) ~= g[r][c] then hit = false break end
        end
        if not hit then break end
      end
      if hit then
        local slots = {}
        local tray = VoxelHeal.TRAYS[record.base or record.cartId] or {}
        for _, z in ipairs(tray.rows or VoxelHeal.ROWS) do
          for _, sx in ipairs(tray.columns or VoxelHeal.COLUMNS) do
            slots[#slots + 1] = { x = x * 8 + sx + 0.5, y = tray.height or VoxelHeal.HEIGHT, z = y * 8 + z + 0.5 }
          end
        end
        return slots
      end
    end
  end
  return nil
end

-- The Hall of Fame's fan in 3D: the engine's .HOF_OAM layout
-- (healAnim.layout.balls, Game Boy screen positions with the player's cell
-- corner at (64, 64)), with the same arc (each ball's own row) but the six
-- spread evenly HOF_SPACING voxels apart around the fan's centre, in the
-- layout's left-to-right order: at the 2D's 4 px they melt into one red
-- blob.  HOF_FORWARD voxels toward the camera and HOF_HEIGHT up they rest
-- on the machine's deck, in front of its mouth.  The player always stands
-- on the machine's talk cell, so the layout lands on the machine.
VoxelHeal.HOF_SPACING = 7
VoxelHeal.HOF_FORWARD = 8
VoxelHeal.HOF_HEIGHT = 16

function VoxelHeal.hofSlots(ha)
  local balls = ha and ha.layout and ha.layout.balls
  if type(balls) ~= "table" or #balls == 0 then return nil end
  local ox, oy = (ha.px or 0) - 64, (ha.py or 0) - 64
  local cx, order = 0, {}
  for i, b in ipairs(balls) do
    cx = cx + b[1]
    order[i] = i
  end
  cx = cx / #balls
  table.sort(order, function(a, b)
    if balls[a][1] ~= balls[b][1] then return balls[a][1] < balls[b][1] end
    return a < b
  end)
  local slots, middle = {}, (#balls + 1) / 2
  for rank, i in ipairs(order) do
    slots[i] = {
      -- +4: the centre of the 8x8 OBJ
      x = ox + cx + 4 + (rank - middle) * VoxelHeal.HOF_SPACING,
      y = VoxelHeal.HOF_HEIGHT,
      z = oy + balls[i][2] + 4 + VoxelHeal.HOF_FORWARD,
    }
  end
  return slots
end

-- Wraps the mod's HealingMachine.slots (V: the mod's exported lib); his
-- answer stands when he finds a machine.
function VoxelHeal.install(V)
  local ok, F = pcall(V.require, "HealingMachine")
  if not (ok and type(F) == "table" and type(F.slots) == "function") then return false end
  if F.cartHealWrapped then return true end
  local original = F.slots
  local cache = setmetatable({}, { __mode = "k" })
  local hof = nil
  F.slots = function(map)
    if hof then return hof end
    local his = original(map)
    if his then return his end
    if map == nil then return nil end
    local got = cache[map]
    if got == nil then
      got = VoxelHeal.slots(map) or false
      cache[map] = got
    end
    return got or nil
  end
  if type(F.draw) == "function" then
    local draw = F.draw
    F.draw = function(world, ...)
      local ha = world and world.healAnim
      if not (ha and ha.hof) then return draw(world, ...) end
      hof = VoxelHeal.hofSlots(ha)
      if not hof then return end
      ha.hof = nil
      local drawn, err = pcall(draw, world, ...)
      ha.hof = true
      hof = nil
      if not drawn then error(err, 0) end
    end
  end
  F.cartHealWrapped = true
  return true
end

return VoxelHeal
