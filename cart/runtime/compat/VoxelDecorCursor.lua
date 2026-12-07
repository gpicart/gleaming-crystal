-- The house's decorating cursor in 3D (ui/HouseDecorMode.lua).
--
-- Playtest (gpicart, 2026-12-06: "I put the ornament on the lower part and
-- it showed up on top"): the mode drew its cursor with the flat camera's
-- arithmetic, over a 3D frame that the mod draws in perspective, so the
-- square stood about a cell below the cell it chose (more, further from
-- the middle of the screen).  In 3D the cursor is drawn by the frame itself
-- instead, through the projector the mod hands its field effects (the
-- mod's Gen2.worldCtx -> ctx.drawFx, as compat/VoxelCutTree.lua does): the
-- footprint's four corners on the ground, a quad in perspective.
--
-- The mode leaves its footprint on the world (world.cartDecorCursor =
-- { x, y, w, h, tint, top }, in cells) each frame it draws; the frame marks
-- it `drawn`, and the mode skips its flat square while that holds.  `top`:
-- the cell is a surface a doll stands on (a table's, a bookcase's), so the
-- square lies on that top, where the doll will stand (compat/VoxelSeats.lua
-- measures the same faces), not on the floor under the table.
local VoxelDecorCursor = {}

-- The footprint's corners projected: { x1, y1, ..., x4, y4 } in canvas
-- pixels, or nil (a corner behind the camera).  `height`: the ground's.
function VoxelDecorCursor.corners(c, project, height)
  local pts = {}
  for _, p in ipairs({ { c.x, c.y }, { c.x + c.w, c.y }, { c.x + c.w, c.y + c.h }, { c.x, c.y + c.h } }) do
    local sx, sy = project(p[1] * 16, p[2] * 16, height or 0)
    if not sx then return nil end
    pts[#pts + 1] = sx
    pts[#pts + 1] = sy
  end
  return pts
end

function VoxelDecorCursor.draw(world, project, scale, groundAt, topAt)
  local c = world and world.cartDecorCursor
  if not (c and project) then return false end
  local height = 0
  if groundAt and world.map then
    local ok, h = pcall(groundAt, world.map, c.x, c.y)
    if ok and type(h) == "number" then height = h end
  end
  if c.top and topAt and world.map then
    local ok, h = pcall(topAt, world.map, c.x, c.y)
    if ok and type(h) == "number" and h > height then height = h end
  end
  local pts = VoxelDecorCursor.corners(c, project, height)
  if not pts then return false end
  local G = love.graphics
  local t = c.tint or { 1, 1, 1, 0.45 }
  G.setColor(t[1], t[2], t[3], t[4])
  G.polygon("fill", pts)
  G.setColor(0.1, 0.1, 0.1, 1)
  G.setLineWidth(math.max(2, 2 * (scale or 1)))
  G.setLineJoin("miter")
  G.polygon("line", pts)
  G.setLineWidth(1)
  G.setColor(1, 1, 1, 1)
  c.drawn = true
  return true
end

-- Wraps the mod's Gen2.worldCtx (V: the mod's exported lib).
function VoxelDecorCursor.install(V)
  local ok, Gen2 = pcall(V.require, "Gen2")
  if not (ok and type(Gen2) == "table" and type(Gen2.worldCtx) == "function") then return false end
  if Gen2.cartDecorCursorWrapped then return true end
  local okScene, Scene = pcall(V.require, "VoxelScene")
  local groundAt = okScene and type(Scene) == "table" and Scene.groundAt or nil
  local okS, Structures = pcall(V.require, "Structures")
  local topAt
  if okS and type(Structures) == "table" and type(Structures.forMap) == "function" then
    local Seats = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
      :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelSeats")
    topAt = function(map, cx, cy)
      local S = Structures.forMap(map)
      return S and S.assetStamps and Seats.topAt(S.assetStamps, cx * 16 + 8, cy * 16 + 8)
    end
  end
  local original = Gen2.worldCtx
  Gen2.worldCtx = function(world, ...)
    local ctx = original(world, ...)
    if type(ctx) == "table" and type(ctx.drawFx) == "function" then
      local drawFx = ctx.drawFx
      ctx.drawFx = function(project, scale)
        drawFx(project, scale)
        if world and world.cartDecorCursor then
          pcall(VoxelDecorCursor.draw, world, project, scale, groundAt, topAt)
        end
      end
    end
    return ctx
  end
  Gen2.cartDecorCursorWrapped = true
  return true
end

return VoxelDecorCursor
