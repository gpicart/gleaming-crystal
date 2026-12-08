-- The healing machine's balls in 3D: compat/VoxelHeal.lua finds Polished's
-- machine on the cart's Pokemon Center record and answers his tray slots.
-- Ecruteak's arch trees: compat/VoxelDecor.lua leaves Polished's 2D
-- decoration objects out of the 3D frame.
-- Cut's split tree: compat/VoxelCutTree.lua draws it in the 3D frame's
-- field effects.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelHeal = dofile("cart/runtime/compat/VoxelHeal.lua")
local VoxelDecor = dofile("cart/runtime/compat/VoxelDecor.lua")
local VoxelCutTree = dofile("cart/runtime/compat/VoxelCutTree.lua")
local VoxelProps = dofile("cart/runtime/compat/VoxelProps.lua")
local props = dofile("cart/runtime/voxel/props.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A record: tile id n - 1 is source sources[n], X-flipped when tileAttrs says so.
local sources, attrs, idOf = {}, {}, {}
local function id(t)
  if idOf[t] == nil then
    sources[#sources + 1] = t % 0x1000
    attrs[#attrs + 1] = { xFlip = t >= 0x1000 }
    idOf[t] = #sources - 1
  end
  return idOf[t]
end
local floor = id(0x01)
local function gridOf(base)
  local grid = {}
  for r, row in ipairs(VoxelHeal.GRIDS[base] or VoxelHeal.GRIDS.TILESET_POKECENTER) do
    grid[r] = {}
    for c, t in ipairs(row) do grid[r][c] = id(t) end
  end
  return grid
end
local function mapWith(base, gx, gy, drawn)
  local grid = gridOf(drawn or base)
  local record = { id = "GLEAMING_POKECENTER", base = base, sources = sources, tileAttrs = attrs }
  return { tileset = record, def = { width = 5, height = 4 },
    tileAt = function(_, x, y)
      local r, c = y - gy + 1, x - gx + 1
      if grid[r] and grid[r][c] then return grid[r][c] end
      return floor
    end }
end

local slots = VoxelHeal.slots(mapWith("TILESET_POKECENTER", 6, 2))
eq(slots and #slots, 6, "six slots")
eq(slots and slots[1].x, 6 * 8 + 9 + 0.5, "first slot x on his tray")
eq(slots and slots[1].z, 2 * 8 + 10 + 0.5, "first slot z")
eq(slots and slots[6].z, 2 * 8 + 26 + 0.5, "last row z")
eq(VoxelHeal.slots(mapWith("TILESET_MART", 6, 2)), nil, "not a Pokemon Center")
-- Playtest (2026-11-18): the same machine in Goldenrod's Center and the
-- Battle Tower's and Battle Factory's lobbies, each sheet its own tiles.
for _, base in ipairs({ "TILESET_POKECOM_CENTER", "TILESET_BATTLE_TOWER_INSIDE", "TILESET_BATTLE_FACTORY" }) do
  local found = VoxelHeal.slots(mapWith(base, 3, 1))
  eq(found and #found, 6, base .. ": six slots")
  eq(found and found[1].x, 3 * 8 + 9 + 0.5, base .. ": first slot x")
  eq(found and found[1].z, 1 * 8 + 10 + 0.5, base .. ": first slot z")
end
-- Playtest (2026-12-08): Elm's machine, the cart's own model with its own
-- tray (VoxelHeal.TRAYS), in the labs' sheet.
do
  local found = VoxelHeal.slots(mapWith("TILESET_LAB", 0, 2))
  local tray = VoxelHeal.TRAYS.TILESET_LAB
  eq(found and #found, 6, "Elm's lab: six slots")
  eq(found and found[1].x, tray.columns[1] + 0.5, "Elm's lab: first slot x on the tray")
  eq(found and found[1].z, 2 * 8 + tray.rows[1] + 0.5, "Elm's lab: first slot z")
  eq(found and found[1].y, tray.height, "Elm's lab: on the tray, not his height")
  local machine
  for _, p in ipairs(props.TILESET_LAB) do if p.id == "lab_heal_machine" then machine = p end end
  local same = machine ~= nil
  for r, row in ipairs(VoxelHeal.GRIDS.TILESET_LAB) do
    for c, t in ipairs(row) do same = same and machine.tiles[r][c] == t end
  end
  eq(same, true, "Elm's lab: the slots look for the drawing the prop models")
end
eq(VoxelHeal.slots(mapWith("TILESET_BATTLE_TOWER_INSIDE", 3, 1, "TILESET_POKECENTER")), nil,
  "another sheet's tiles: no machine")

-- install: his answer first, then the cart's, once per map
local his = nil
local F = { slots = function() return his end }
eq(VoxelHeal.install({ require = function() return F end }), true, "installed")
eq(VoxelHeal.install({ require = function() return F end }), true, "installed once")
local map = mapWith("TILESET_POKECENTER", 0, 0)
eq(#F.slots(map), 6, "the cart's slots")
his = { "his" }
eq(F.slots(map)[1], "his", "his slots win")
eq(F.slots(nil), his, "nil map: his answer")

-- the Hall of Fame's fan: his draw skips healAnim.hof, the cart answers it
do
  local HOF = { { 73, 44 }, { 78, 44 }, { 69, 43 }, { 82, 43 }, { 65, 41 }, { 85, 41 } }
  local ha = { hof = true, px = 64, py = 48, lit = 6, layout = { balls = HOF } }
  local s = VoxelHeal.hofSlots(ha)
  eq(s and #s, 6, "hof: six slots")
  eq(s[5].x < s[3].x and s[3].x < s[1].x and s[1].x < s[2].x and s[2].x < s[4].x and s[4].x < s[6].x, true,
    "hof: the layout's left-to-right order")
  eq(s[2].x - s[1].x, VoxelHeal.HOF_SPACING, "hof: evenly spaced")
  eq((s[5].x + s[6].x) / 2, 452 / 6 + 4, "hof: centred on the fan")
  eq(s[1].z, -16 + 44 + 4 + VoxelHeal.HOF_FORWARD, "hof: the middle row forward")
  eq(s[5].z < s[1].z, true, "hof: the arc (outer balls further back)")
  eq(s[1].y, VoxelHeal.HOF_HEIGHT, "hof: on the deck")
  eq(VoxelHeal.hofSlots({ layout = {} }), nil, "hof: no layout, no slots")

  local seen
  local G = { slots = function() return nil end }
  G.draw = function(world)
    if world.healAnim.hof then return end
    seen = G.slots(world.map)
  end
  VoxelHeal.install({ require = function() return G end })
  local world = { healAnim = ha, map = mapWith("TILESET_MART", 0, 0) }
  G.draw(world)
  eq(seen and #seen, 6, "hof: his draw runs with the cart's slots")
  eq(ha.hof, true, "hof: the flag put back")
  eq(G.slots(world.map), nil, "hof: the slots only during the draw")
  seen = nil
  G.draw({ healAnim = { lit = 1 }, map = mapWith("TILESET_POKECENTER", 0, 0) })
  eq(seen and #seen, 6, "a Pokemon Center: his draw as before")
  local boom = { slots = function() return nil end, draw = function() error("boom") end }
  VoxelHeal.install({ require = function() return boom end })
  local ha2 = { hof = true, px = 0, py = 0, layout = { balls = HOF } }
  eq(pcall(boom.draw, { healAnim = ha2 }), false, "hof: an error goes through")
  eq(ha2.hof, true, "hof: the flag put back after an error")
end

-- decoration objects: out of the frame, back after it
do
  local tree = { def = { polishedMovement = "SPRITEMOVEDATA_ARCH_TREE_LEFT" } }
  local girl = { def = { polishedMovement = "SPRITEMOVEDATA_WALK_UP_DOWN" } }
  local player = {}
  local list = { girl, tree, player }
  eq(VoxelDecor.hidden(tree), true, "the arch tree is hidden")
  eq(VoxelDecor.hidden(girl), false, "a person is not")
  local shown = VoxelDecor.filter(list)
  eq(#shown, 2, "two left")
  eq(shown[2], player, "the player kept")
  local only = { girl }
  eq(VoxelDecor.filter(only), only, "nothing hidden: the same list")
  local seen
  local Scene = { render = function(state) seen = #state.entities; return "drawn" end }
  eq(VoxelDecor.install({ require = function() return Scene end }), true, "decor installed")
  local state = { entities = list }
  eq(Scene.render(state), "drawn", "render's answer")
  eq(seen, 2, "rendered without the tree")
  eq(state.entities, list, "the list put back")
  Scene.cartDecorWrapped = nil
  local failing = { render = function() error("boom") end }
  VoxelDecor.install({ require = function() return failing end })
  local okRender = pcall(failing.render, state)
  eq(okRender, false, "an error goes through")
  eq(state.entities, list, "the list put back after an error")
end

-- the torii: a frame prop, posts standing, the beam on top of them
do
  local torii
  for _, p in ipairs(props.TILESET_ECRUTEAK_SHRINE) do if p.id == "torii" then torii = p end end
  local m = VoxelProps.model(torii, function(t) return t % 256 end)
  eq(m and m.id, "gleaming_prop_torii", "the torii's model")
  local top, postTop, minZ, maxZ = 0, 0, 99, 0
  for _, c in ipairs(m and m.voxelEdits or {}) do
    top = math.max(top, c.y)
    if c.x == 3 then postTop = math.max(postTop, c.y) end
    minZ, maxZ = math.min(minZ, c.z), math.max(maxZ, c.z)
  end
  eq(top, 35, "the top beam 35 voxels up (foot row 38, beam row 3)")
  eq(postTop, 35, "the post reaches the beam")
  eq(minZ, 21, "in the posts' cells")
  eq(maxZ, 26, "six voxels deep")
end

-- Ilex Forest's shrine: a box under a pointed roof, a row back from the
-- walkable row its foot is drawn on
do
  local shrine
  for _, p in ipairs(props.TILESET_FOREST) do if p.id == "ilex_shrine" then shrine = p end end
  local m = VoxelProps.model(shrine, function(t) return t % 256 end)
  eq(m and m.id, "gleaming_prop_ilex_shrine", "the shrine's model")
  local maxZ, top, bodyMin, bodyMax = 0, 0, 99, 0
  for _, c in ipairs(m and m.voxelEdits or {}) do
    maxZ, top = math.max(maxZ, c.z), math.max(top, c.y)
    if c.y == 0 then bodyMin, bodyMax = math.min(bodyMin, c.x), math.max(bodyMax, c.x) end
  end
  eq(maxZ, 23, "its front a tile row back from the grid's bottom edge")
  eq(top, 17, "the ridge 9 voxels over the 8-voxel body (the slope stops a voxel short of `rise`)")
  eq(bodyMin, 8, "the body between the posts (left)")
  eq(bodyMax, 23, "the body between the posts (right)")
end

-- one prop for every tileset that draws it (VoxelShapes.expandProps)
do
  local VoxelShapes = dofile("cart/runtime/compat/VoxelShapes.lua")
  local a, b = { id = "a", tilesets = { "T2" } }, { id = "b" }
  local out = VoxelShapes.expandProps({ T1 = { a }, T2 = { b } })
  eq(#out.T1, 1, "T1 keeps its own")
  eq(#out.T2, 2, "T2 gets the shared one")
  eq(out.T2[1], b, "after its own")
  eq(out.T2[2], a, "the shared one last")
  local both = VoxelShapes.expandProps(props)
  local function has(tileset, name)
    for _, p in ipairs(both[tileset] or {}) do if p.id == name then return true end end
    return false
  end
  eq(has("TILESET_JOHTO_TRADITIONAL", "torii"), true, "Ecruteak gets the torii")
  eq(has("TILESET_ECRUTEAK_SHRINE", "cherry_tree"), true, "the shrine gets the cherry tree")
end

do
  -- The foot: the tree cell's centre at its ground height.
  local seen
  local function ground(_, cx, cy) seen = cx .. "," .. cy return 16 end
  local wx, wz, h = VoxelCutTree.foot({ px = 32, py = 48 }, ground, {})
  eq(wx, 40, "foot x"); eq(wz, 56, "foot z"); eq(h, 16, "foot height"); eq(seen, "2,3", "the tree's cell")
  local _, _, h0 = VoxelCutTree.foot({ px = 0, py = 0 }, nil, nil)
  eq(h0, 0, "no ground: height 0")

  -- The wrapped worldCtx: the mod's drawFx still runs, then the split.
  local calls = {}
  local G = {
    push = function() calls[#calls + 1] = "push" end,
    pop = function() calls[#calls + 1] = "pop" end,
    translate = function(x, y) calls[#calls + 1] = ("t%g,%g"):format(x, y) end,
    scale = function(x) calls[#calls + 1] = ("s%g"):format(x) end,
  }
  _G.love = { graphics = G }
  local Gen2 = { worldCtx = function() return { drawFx = function() calls[#calls + 1] = "emote" end } end }
  local V = { require = function(name)
    if name == "Gen2" then return Gen2 end
    if name == "VoxelScene" then return { groundAt = function() return 0 end } end
    error(name)
  end }
  local loaded = package.loaded["cart.runtime.CutTreeAnim"]
  local drawn
  package.loaded["cart.runtime.CutTreeAnim"] = { draw = function(_, s, billboard)
    drawn = s
    billboard(10, 20, function() calls[#calls + 1] = "body" end)
  end }
  eq(VoxelCutTree.install(V), true, "installs on Gen2.worldCtx")
  eq(VoxelCutTree.install(V), true, "once")
  local world = { map = {} }
  local ctx = Gen2.worldCtx(world)
  ctx.drawFx(function() return 100, 50, 2 end, 3)
  eq(table.concat(calls, " "), "emote", "no split: the mod's effects only")
  calls = {}
  world.cartCutTree = { px = 0, py = 0, frame = 10 }
  ctx.drawFx(function(x, z, height) return x * 10, z * 10 + height, 2 end, 3)
  eq(drawn, 1, "the split drawn at scale 1")
  eq(table.concat(calls, " "), "emote push t80,80 s6 t-10,-20 body pop",
    "the foot lands on the projected point, scaled")
  calls = {}
  ctx.drawFx(function() return nil end, 3)
  eq(table.concat(calls, " "), "emote", "behind the camera: not drawn")
  package.loaded["cart.runtime.CutTreeAnim"] = loaded
  _G.love = nil
end

do
  -- Ecruteak's Dance Theatre: the front elevation with its outline, pushed back.
  local VoxelHouses = dofile("cart/runtime/compat/VoxelHouses.lua")
  local open = { { 0, 0 }, { 1, 0 } }
  local surfaces, cells = VoxelHouses.elevation(2, 2, 1, { { 1, 1 } }, open)
  eq(#surfaces, 1, "one surface")
  local at = {}
  for _, c in ipairs(cells) do if not c.remove then at[c.x .. "," .. c.y .. "," .. c.z] = c.i end end
  eq(at["3,15,15"], nil, "the open top row stands nothing")
  eq(at["3,7,15"], (15 - 7) * 16 + 3, "the front wears its pixel")
  eq(at["0,7,8"], (15 - 7) * 16 + 0, "the back too (depth 1 tile: z 8)")
  eq(at["0,3,12"] ~= nil, true, "the side edge runs back")
  eq(at["5,3,12"], nil, "the inside is hollow")
  eq(at["5,7,12"], (15 - 7 + VoxelHouses.SKIN) * 16 + 5, "the top runs back in the colour SKIN rows in")
  eq(at["12,6,15"], nil, "the door panel is set back")
  eq(at["12,6," .. (15 - VoxelHouses.DOOR_DEPTH)] ~= nil, true, "to DOOR_DEPTH")
  local model = VoxelHouses.model({ tiles = { { 1, 2 }, { 3, 4 } }, tower = 1, open = open },
    1, function(t) return t end)
  eq(model and model.id, "gleaming_house_1", "a tower with open tiles is an elevation")

  -- HouseScan carries a big building's open tiles to the list.
  local HouseScan = dofile("cart/runtime/voxel/HouseScan.lua")
  local listed = HouseScan.list({ T = { a = { n = 1, rows = { { 1 } }, roofRows = 0, tower = 1, open = open } } })
  eq(listed.T[1].open, open, "listed with its open tiles")
  eq(HouseScan.encode({ T = { a = { n = 1, rows = { { 1 } }, roofRows = 0, tower = 1, open = open, map = "M" } } })
    :find("open = { { 0, 0 }, { 1, 0 } }", 1, true) ~= nil, true, "and written")
end

-- the cafes' round tables: an octagonal top 12 voxels up, its edge
-- hanging under it, a pedestal, the shadow on the floor
do
  for _, name in ipairs({ "cafe_table", "cafe_table_plate" }) do
    local tbl
    for _, p in ipairs(props.TILESET_GAME_CORNER) do if p.id == name then tbl = p end end
    local m = VoxelProps.model(tbl, function(t) return t % 256 end)
    eq(m and m.id, "gleaming_prop_" .. name, name .. "'s model")
    local top, corner, centreTop, under, laid = 0, false, 0, 0, 0
    for _, c in ipairs(m and m.voxelEdits or {}) do
      top = math.max(top, c.y)
      if c.y == 11 and c.x == 0 and c.z == 7 then corner = true end
      if c.y == 11 and c.x == 16 and c.z == 17 then centreTop = c.i end
      if c.y > 0 and c.y < 7 and c.x == 16 and c.z == 17 then under = under + 1 end
      if c.y == 0 then laid = laid + 1 end
    end
    eq(top, 11, name .. ": the top 12 voxels up")
    eq(corner, false, name .. ": its back corner cut off")
    eq(centreTop, 10 * 32 + 16, name .. ": the top wears the drawing 1:1")
    eq(under, 6, name .. ": the pedestal under the middle")
    eq(laid, 32 * 32, name .. ": the floor laid under it")
  end
end

-- Playtest (2026-12-07): Cherrygrove Bay's Great Tree, the cherry tree's
-- tiles over 3x3 cells with its edges in other palettes: one round tree,
-- each cell asking for its own palette.
do
  local great
  for _, p in ipairs(props.TILESET_JOHTO_TRADITIONAL) do if p.id == "great_tree" then great = p end end
  eq(great ~= nil, true, "Johto's sheet has the Great Tree")
  eq(#great.tiles, 6, "six tile rows")
  eq(#great.palettes, 6, "a palette row for each")
  for r = 1, 6 do
    eq(#great.tiles[r], 6, "tile row " .. r .. " is six wide")
    eq(#great.palettes[r], 6, "palette row " .. r .. " is six wide")
  end
  local asked = {}
  local m = VoxelProps.model(great, function(t, _, _, r, c)
    if r then asked[#asked + 1] = { r, c } end
    return t % 256
  end)
  eq(m ~= nil and m.groundTile, 0x02, "a round tree on the grass")
  eq(#asked, 36, "every cell numbered")
  eq(asked[8][1] == 2 and asked[8][2] == 2, true, "with its row and column")
end

print(("polished_cart_voxel_objects_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
