-- Polished's seam twins: one person written into two connected maps.
--
-- The Game Boy loads no object of a connected map, so Polished puts a copy
-- of a person who stands by a seam into BOTH maps' object_events, the
-- neighbour's copy outside its own map's bounds, on the cell that is the
-- other map's.  Route 38's Beauty Olivia is ROUTE_38 object 7 at (5, 8) and
-- ROUTE_39 object 14 at (25, 22), which is the same cell across Route 39's
-- east connection (offset 7); a fruit tree, a boulder, Route 7's Snorlax and
-- some forty more do the same (Route 25 and Cerulean Cape, Route 42 and
-- Violet Outskirts, Shamouti Island and its beaches...).
--
-- The engine draws a neighbour's objects too, as ghosts (World:rebuildPeople,
-- "visual-only ghosts on neighbor strips"), so near such a seam the live copy
-- and the neighbour's ghost stand on the same cell: two sprites on one,
-- each turning on its own.  In 3D they are two billboards in one place.  The
-- cart drops the ghost when a live object of the current map has the same
-- sprite on the same cell (both by their home cells, the object_event's),
-- so the one the player can talk to and battle is the one that is drawn.
-- Ghosts are only drawn and walked (World:updatePeople), nothing reads them
-- for collision or scripts, so dropping one changes nothing else.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local SeamTwins = {}

-- The sprite an object_event names.  A Pokemon on the map (SPRITE_MON_ICON,
-- cart/runtime/MonIconObjects.lua) reaches the world as a copy whose
-- `sprite` is the built def table, so its name is that def's id, and the
-- species from its `monIcon` tells one icon from another.  Comparing the
-- table itself never matched, so Route 42's Suicune (ROUTE_42 object 1 at
-- (26, 16) and VIOLET_OUTSKIRTS object 1 at (16, -2), the same cell) stood
-- twice and only the live one ran off.
local function spriteName(def)
  local sprite = def.sprite
  if type(sprite) == "table" then sprite = def.polishedSprite or sprite.id end
  local icon = def.monIcon
  if type(icon) == "table" and icon.species then
    return tostring(sprite) .. "#" .. tostring(icon.species) .. "/" .. tostring(icon.form or 0)
  end
  return tostring(sprite)
end

local function cellKey(def, x, y) return spriteName(def) .. "@" .. x .. "," .. y end

-- Removes from `ghosts` (World.ghosts: { npc, ox, oy, peers }) every ghost
-- that is a twin of one of `npcs` (World.npcs).  ox/oy are pixels, 16 a cell.
-- Answers how many went.
function SeamTwins.filter(npcs, ghosts)
  if type(ghosts) ~= "table" or #ghosts == 0 then return 0 end
  local live = {}
  for _, npc in ipairs(npcs or {}) do
    local def = npc.def
    if def and def.x and def.y then live[cellKey(def, def.x, def.y)] = true end
  end
  local dropped = 0
  for i = #ghosts, 1, -1 do
    local g = ghosts[i]
    local def = g.npc and g.npc.def
    if def and def.x and def.y then
      local x = def.x + math.floor((g.ox or 0) / 16)
      local y = def.y + math.floor((g.oy or 0) / 16)
      if live[cellKey(def, x, y)] then
        table.remove(ghosts, i)
        for j = #(g.peers or {}), 1, -1 do
          if g.peers[j] == g.npc then table.remove(g.peers, j) end
        end
        dropped = dropped + 1
      end
    end
  end
  return dropped
end

function SeamTwins.apply(Log)
  local World = require("src.world.gen2.World")
  local rebuild = Patch.original(World, "rebuildPeople")
  Patch.wrap(World, "rebuildPeople", function(self, ...)
    local a, b = rebuild(self, ...)
    SeamTwins.filter(self.npcs, self.ghosts)
    return a, b
  end)
  if Log then Log.say("seam twins: a neighbour's copy of a person by the seam is not drawn over the live one") end
end

return SeamTwins
