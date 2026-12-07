-- Polished's seam twins (cart/runtime/SeamTwins.lua): a person written into
-- both maps at a seam is drawn once.  Route 38's Beauty Olivia is ROUTE_38
-- object 7 at (5, 8) and ROUTE_39 object 14 at (25, 22); Route 38 sits
-- 20 cells east and 14 cells south of Route 39's origin.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local SeamTwins = dofile("cart/runtime/SeamTwins.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local function npc(mapId, index, sprite, x, y)
  return { mapId = mapId, def = { index = index, sprite = sprite, x = x, y = y }, cellX = x, cellY = y }
end

-- 1. On Route 39: the live copy out of bounds at (25, 22), Route 38's ghost
-- at (5, 8) with the map 320 px east and 224 px south.  The Bird Keeper at
-- (12, 15) on Route 38 stays.
local olivia39 = npc("ROUTE_39", 14, "SPRITE_BEAUTY", 25, 22)
local olivia38 = npc("ROUTE_38", 7, "SPRITE_BEAUTY", 5, 8)
local keeper = npc("ROUTE_38", 3, "SPRITE_BIRD_KEEPER", 12, 15)
local peers = { olivia38, keeper }
local ghosts = {
  { npc = olivia38, ox = 320, oy = 224, peers = peers },
  { npc = keeper, ox = 320, oy = 224, peers = peers },
}
local npcs = { npc("ROUTE_39", 9, "SPRITE_PSYCHIC", 13, 21), olivia39 }
eq(SeamTwins.filter(npcs, ghosts), 1, "one ghost dropped on Route 39")
eq(#ghosts, 1, "one ghost left")
eq(ghosts[1].npc, keeper, "the Bird Keeper is still drawn")
eq(#peers, 1, "Olivia's ghost is out of its peers too")
eq(peers[1], keeper, "the peer left is the Bird Keeper")
eq(#npcs, 2, "the live people are untouched")

-- 2. Across the seam on Route 38: Route 39 is 320 px west and 224 px north,
-- its out-of-bounds copy lands on (5, 8) again.
ghosts = { { npc = olivia39, ox = -320, oy = -224, peers = { olivia39 } } }
eq(SeamTwins.filter({ olivia38, keeper }, ghosts), 1, "Route 39's copy dropped on Route 38")
eq(#ghosts, 0, "no ghost left")

-- 3. The home cell decides, not where the live one has walked to.
local walker = npc("ROUTE_38", 7, "SPRITE_BEAUTY", 5, 8)
walker.cellX, walker.cellY = 6, 8
ghosts = { { npc = olivia39, ox = -320, oy = -224, peers = {} } }
eq(SeamTwins.filter({ walker }, ghosts), 1, "a live twin that moved still hides the ghost")

-- 4. Another sprite on that cell, or the same sprite one cell off, is not a twin.
ghosts = { { npc = olivia39, ox = -320, oy = -224, peers = {} } }
eq(SeamTwins.filter({ npc("ROUTE_38", 1, "SPRITE_LASS", 5, 8) }, ghosts), 0, "another sprite keeps the ghost")
eq(SeamTwins.filter({ npc("ROUTE_38", 7, "SPRITE_BEAUTY", 5, 9) }, ghosts), 0, "one cell off keeps the ghost")
eq(#ghosts, 1, "the ghost is still there")

-- 5. Pokemon on the map: the live one carries MonIconObjects' built sprite
-- table, the neighbour's copy its own.  Route 42's Suicune is ROUTE_42
-- object 1 at (26, 16) and VIOLET_OUTSKIRTS object 1 at (16, -2), Violet
-- Outskirts 10 cells west and 18 cells north of Route 42's origin.
local function icon(mapId, index, species, x, y)
  local n = npc(mapId, index, { id = "SPRITE_MON_ICON" }, x, y)
  n.def.polishedSprite, n.def.monIcon = "SPRITE_MON_ICON", { species = species, form = 0 }
  return n
end
local suicune42 = icon("ROUTE_42", 1, 245, 26, 16)
local suicuneVo = icon("VIOLET_OUTSKIRTS", 1, 245, 16, -2)
suicuneVo.def.monIcon.form = nil
ghosts = { { npc = suicuneVo, ox = 160, oy = 288, peers = {} } }
eq(SeamTwins.filter({ suicune42 }, ghosts), 1, "Suicune's Violet Outskirts copy dropped on Route 42")
ghosts = { { npc = icon("VIOLET_OUTSKIRTS", 1, 241, 16, -2), ox = 160, oy = 288, peers = {} } }
eq(SeamTwins.filter({ suicune42 }, ghosts), 0, "another species on that cell keeps its ghost")

-- 6. Nothing to do: no ghosts, no people.
eq(SeamTwins.filter({ olivia38 }, {}), 0, "no ghosts")
eq(SeamTwins.filter(nil, nil), 0, "nil lists")
eq(SeamTwins.filter(nil, { { npc = olivia38, ox = 0, oy = 0 } }), 0, "no live people")

-- 7. apply wraps World.rebuildPeople and filters after it.
local World = require("src.world.gen2.World")
local saved = World.rebuildPeople
World.rebuildPeople = function(self)
  self.npcs = { olivia39 }
  self.ghosts = { { npc = olivia38, ox = 320, oy = 224, peers = {} } }
  return "built"
end
SeamTwins.apply(nil)
local world = setmetatable({}, { __index = World })
eq(world:rebuildPeople(), "built", "the engine's rebuild runs and answers")
eq(#world.ghosts, 0, "the twin's ghost is gone after a rebuild")
World.rebuildPeople = saved

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
