-- Which 3D shape every sign the player can read takes (2026-12-02): each
-- BGEVENT_READ cell of every map, its four source tiles and how the voxel
-- mod's scene builder draws them.  Writes sign-audit.tsv.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end
local function keyOf(tx, ty) return (ty + 64) * 4096 + (tx + 64) end

local function describe(S, k)
  local s = S.shapeAt[k]
  if S.skip[k] then
    local v = S.skip[k]
    if type(v) == "table" then v = v.id or v.name or v.kind or "t" end
    return "model:" .. tostring(v)
  end
  if S.runs[k] then return "box:" .. tostring(s and s.class) end
  if not s or s.flat then return "flat:" .. tostring(s and s.class) end
  return (s.authored and "pinned:" or "box:") .. tostring(s.class)
end

return function(game)
  L.open("signaudit")
  L.game = game
  L.U.wait(30)
  local world = game.world
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod") end
  local V = Voxel.state.exports.lib
  local Structures = V.require("Structures")
  local Map = require("src.world.Map")
  local ids = {}
  for id, def in pairs(world.maps) do
    if type(def) == "table" and def.tileset and world.tilesets[def.tileset]
        and id >= (os.getenv("SIGN_AUDIT_FROM") or "") then ids[#ids + 1] = id end
  end
  table.sort(ids)
  local f = assert(io.open(L.out .. "/sign-audit.tsv", "w"))
  f:write("map\ttileset\tx\ty\tscript\tsources\tshapes\n")
  local failed = 0
  for n, id in ipairs(ids) do
    local def = world.maps[id]
    local record = world.tilesets[def.tileset]
    local ok, err = pcall(function()
      local evs = def.bgEvents or {}
      if #evs == 0 then return end
      local map = Map.new(def, record)
      local S = Structures.forMap(map)
      for _, ev in ipairs(evs) do
        if type(ev.x) == "number" and type(ev.y) == "number" then
          local src, shp = {}, {}
          for dy = 0, 1 do
            for dx = 0, 1 do
              local tx, ty = ev.x * 2 + dx, ev.y * 2 + dy
              local tile = map:tileAt(tx, ty)
              if tile then
                local a = record.tileAttrs and record.tileAttrs[tile + 1]
                local source = (record.sources and record.sources[tile + 1] or tile) + ((a and a.xFlip) and 0x1000 or 0)
                src[#src + 1] = ("%04x"):format(source)
              else src[#src + 1] = "----" end
              shp[#shp + 1] = describe(S, keyOf(tx, ty))
            end
          end
          f:write(("%s\t%s\t%d\t%d\t%s\t%s\t%s\n"):format(id, record.base or def.tileset, ev.x, ev.y,
            tostring(ev.scriptKey or ev.script or ev.event), table.concat(src, ","), table.concat(shp, ",")))
        end
      end
    end)
    if not ok then failed = failed + 1; L.say("failed %s: %s", id, tostring(err)) end
    pcall(Structures.invalidate, id)
    collectgarbage("collect")
    if n % 50 == 0 then L.say("%d of %d", n, #ids); L.U.wait(1) end
  end
  f:close()
  L.pass("%d maps, %d failed: sign-audit.tsv", #ids, failed)
end
