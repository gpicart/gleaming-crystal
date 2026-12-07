-- The Orange Islands' guardians, treasures and Melody's song
-- (docs/dev/orange-treasures-plan.md, PR 1: cart/runtime/OrangeTreasures.lua,
-- cart/runtime/orange/Treasures.lua) and the roof shrine's 3D model
-- (cart/runtime/compat/VoxelProps.lua's gableShrine).  With
-- POKEPORT_POLISHED_CACHE set, also against Polished's maps and collision.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local OrangeGyms = require("cart.runtime.OrangeGyms")
local OT = require("cart.runtime.OrangeTreasures")
local Items = require("cart.runtime.Items")
local D = OT.data()

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the lines

local function lines(where, t)
  for what, line in pairs(t) do
    local errs = OrangeGyms.lineErrors(line)
    eq(#errs, 0, ("%s %s: 18 glyphs (%s)"):format(where, what, errs[1] or ""))
  end
end
for _, r in ipairs(D.roofs) do lines(r.key, r.lines) end
lines("melody", D.melody.lines)
lines("guardian", { hint = D.melodyHint })
lines("shrine", { open = D.shrineOpen })
lines("count", { n = (D.melody.lines.count:gsub("{N}", "3")) })

-- ------------------------------------------------------------ the items

local extra = {}
for _, e in ipairs(Items.EXTRA) do extra[e.id] = e end
for _, r in ipairs(D.roofs) do
  local e = extra[r.item]
  ok(e ~= nil, r.item .. " is one of the cart's items")
  if e then
    eq(e.pocket, "KEY_ITEM", r.item .. ": a key item")
    ok(#e.name <= 12, r.item .. ": a name of 12 at most")
    for l in (e.description .. "\n"):gmatch("([^\n]*)\n") do
      ok(#l <= 18, r.item .. ": a description line of 18 at most (" .. l .. ")")
    end
  end
end

-- ------------------------------------------------------------ the states

local function env(save, opts)
  opts = opts or {}
  return {
    save = save, text = {},
    event = function(n) return opts.events and opts.events[n] or false end,
    caught = function(s) return opts.caught and opts.caught[s] or false end,
  }
end
local fire = OT.roof("fire")
local save = { inventory = {} }
eq(OT.guardianState(fire, env(save)), "where", "the bird not met: where it is")
eq(OT.guardianState(fire, env(save, { events = { [2049] = true } })), "give", "Moltres fought: the treasure")
eq(OT.guardianState(fire, env(save, { caught = { MOLTRES = true } })), "give", "Moltres caught: the treasure")
save.inventory.FIRE_RELIC = 1
eq(OT.guardianState(fire, env(save, { events = { [2049] = true } })), "given", "in the bag: never twice")
eq(OT.guardianState(OT.roof("ice"), env(save, { events = { [2049] = true } })), "where", "each roof its own bird")

eq(OT.count(save), 1, "one of the three")
eq(OT.melodyState(env(save)), "legend", "Melody with one: the legend")
save.inventory.ICE_RELIC, save.inventory.VOLT_RELIC = 1, 1
eq(OT.melodyState(env(save)), "play", "all three, Lugia free: the song")
save.gleamingDaily = { [OT.DAILY] = true }
eq(OT.melodyState(env(save)), "spent", "played today: tomorrow")
eq(OT.melodyState(env(save, { caught = { LUGIA = true } })), "gift", "Lugia caught: the gift")
save.gleamingMelodyGift = true
eq(OT.melodyState(env(save, { caught = { LUGIA = true } })), "after", "the gift once")

-- ------------------------------------------------------------ the scenes

local function recorder()
  local log = {}
  return log, function(op, row)
    log[#log + 1] = op .. (row.text and (":" .. row.text) or "")
  end
end

-- The guardian gives the treasure once the bird is met.
do
  local s = { inventory = {} }
  local e = env(s, { events = { [2048] = true } })
  local given
  e.giveKeyItem = function(id) given = id; s.inventory[id] = 1; return true end
  local log, run = recorder()
  eq(OT.guardianScene(OT.roof("lightning"), run, e), "give", "the guardian's scene gives")
  eq(given, "VOLT_RELIC", "the Volt Relic")
  eq(log[#log], "showtext:" .. OT.key("hint"), "then he sends you to Melody")
  local log2, run2 = recorder()
  eq(OT.shrineScene(OT.roof("lightning"), run2, e), "open", "the shrine stands open after")
  eq(log2[1], "showtext:" .. OT.key("open"), "its open line")
  local log3, run3 = recorder()
  eq(OT.shrineScene(OT.roof("fire"), run3, e), "shut", "another shrine is still shut")
  eq(log3[1], "showtext:" .. OT.key("fire:shut"), "its shut line")
end

-- Melody's song: Lugia at 75, caught sets the flags; the song is spent.
do
  local s = { inventory = { FIRE_RELIC = 1, ICE_RELIC = 1, VOLT_RELIC = 1 } }
  local e = env(s)
  local fought, caughtSet, events = nil, nil, {}
  e.battle = function(species, level) fought = species .. ":" .. level; return "caught" end
  e.setCaught = function(sp) caughtSet = sp end
  e.setEvent = function(n) events[#events + 1] = n end
  local _, run = recorder()
  eq(OT.melodyScene(run, e), "caught", "the song's battle")
  eq(fought, "LUGIA:75", "Lugia at level 75")
  eq(caughtSet, "LUGIA", "caught: its caught flag")
  eq(table.concat(events, ","), "672,1813", "and the Whirl Islands' Lugia is gone")
  ok(OT.playedToday(s), "the song is spent for today")
  local s2 = { inventory = { FIRE_RELIC = 1, ICE_RELIC = 1, VOLT_RELIC = 1 } }
  local e2 = env(s2)
  e2.battle = function() return "run" end
  e2.setCaught = function() error("not caught") end
  local _, run2 = recorder()
  eq(OT.melodyScene(run2, e2), "run", "fled: no flag")
  eq(OT.melodyState(e2), "spent", "and the song waits for tomorrow")
end

-- The gift: Shell Bell and Master Ball, once.
do
  local s = { inventory = { FIRE_RELIC = 1, ICE_RELIC = 1, VOLT_RELIC = 1 } }
  local e = env(s, { caught = { LUGIA = true } })
  local gifts = {}
  e.giveItem = function(id, q) gifts[#gifts + 1] = id .. "x" .. q end
  local _, run = recorder()
  eq(OT.melodyScene(run, e), "gift", "the gift")
  eq(table.concat(gifts, ","), "SHELL_BELLx1,MASTER_BALLx1", "Shell Bell and Master Ball")
  ok(s.gleamingMelodyGift, "noted on the save")
  eq(OT.melodyScene(run, e), "after", "once")
end

-- The legend's count line.
do
  local s = { inventory = { ICE_RELIC = 1 } }
  local e = env(s)
  local log, run = recorder()
  eq(OT.melodyScene(run, e), "legend", "the legend")
  local key = OT.key("melody:count:1")
  eq(log[#log], "showtext:" .. key, "and the count")
  ok(e.text[key] and e.text[key]:find("You have 1 of", 1, true), "one of the three")
end

-- ------------------------------------------------------------ the install

do
  local maps = {
    FIRE_ISLAND_ROOF = { objects = {}, bgEvents = {} }, ICE_ISLAND_ROOF = { objects = {}, bgEvents = {} },
    LIGHTNING_ISLAND_ROOF = { objects = {}, bgEvents = {} }, SHAMOUTI_SHRINE_RUINS = { objects = {} },
  }
  local scripts, text = {}, {}
  eq(OT.install(maps, scripts, text, {}, OrangeGyms.object), 4, "three guardians and Melody")
  eq(OT.install(maps, scripts, text, {}, OrangeGyms.object), 0, "once")
  for _, r in ipairs(D.roofs) do
    local def = maps[r.map]
    eq(#def.objects, 1, r.map .. ": one guardian")
    eq(def.objects[1].sprite, "SPRITE_SAGE", r.map .. ": a sage")
    eq(#def.bgEvents, 2, r.map .. ": the shrine's two cells")
    eq(scripts[def.objects[1].scriptKey][1].op, OT.OP, r.map .. ": the guardian's scene")
    ok(text[OT.key(r.key .. ":where")], r.map .. ": his line")
  end
  eq(maps.SHAMOUTI_SHRINE_RUINS.objects[1].sprite, "SPRITE_KIMONO_GIRL", "Melody")
end

-- ------------------------------------------------------------ the shrine's model

do
  local VoxelProps = require("cart.runtime.compat.VoxelProps")
  local props = require("cart.runtime.voxel.props")
  local spec
  for _, p in ipairs(props.TILESET_SHAMOUTI_ISLAND or {}) do if p.id == "island_shrine" then spec = p end end
  ok(spec ~= nil, "the island shrine's prop")
  if spec then
    eq(#spec.tiles, 4, "the shrine's four tile rows, its foot included")
    local _, cells = VoxelProps.gableShrine(#spec.tiles[1], #spec.tiles, spec, function(x, y) return y * 32 + x end)
    local maxY, maxZ = 0, 0
    for _, c in ipairs(cells) do
      maxY = math.max(maxY, c.y)
      maxZ = math.max(maxZ, c.z)
    end
    ok(maxY >= spec.bodyHeight + spec.rise - 1, ("it stands %d voxels high"):format(maxY + 1))
    -- the box ends on its cells: the row in front of it is walkable
    ok(maxZ <= 23, ("nothing reaches the walkable row in front (z %d)"):format(maxZ))
  end
end

-- ------------------------------------------------------------ the ROM's maps

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/maps.lua")
if f then
  f:close()
  local M = dofile(root .. "/data/generated/maps.lua")
  local T = dofile(root .. "/data/generated/tilesets.lua")
  local Map = require("src.world.gen2.Map")
  local function floor(id, x, y, who)
    local def = M[id]
    ok(def ~= nil, who .. ": " .. id .. " is Polished's")
    if not def then return end
    ok(Map.defIsWalkableCell(def, T[def.tileset], x, y), ("%s: a floor cell (%d,%d)"):format(who, x, y))
    for _, o in ipairs(def.objects or {}) do
      ok(not (o.x == x and o.y == y), who .. ": not on a ROM person")
    end
  end
  for _, r in ipairs(D.roofs) do
    floor(r.map, r.guardian[1], r.guardian[2], r.key .. "'s guardian")
    for _, c in ipairs(r.shrine) do
      local def = M[r.map]
      ok(not Map.defIsWalkableCell(def, T[def.tileset], c[1], c[2]), ("%s: the shrine's cell (%d,%d) is solid"):format(r.key, c[1], c[2]))
      ok(Map.defIsWalkableCell(def, T[def.tileset], c[1], c[2] + 1), ("%s: read from (%d,%d)"):format(r.key, c[1], c[2] + 1))
    end
    -- off the leaders' and their trainers' cells
    for _, g in ipairs(OrangeGyms.all()) do
      if g.island == r.map then
        ok(not (g.leader.at[1] == r.guardian[1] and g.leader.at[2] == r.guardian[2]), r.key .. ": off the leader")
        for _, t in ipairs(g.trainers) do
          ok(not (t.at[1] == r.guardian[1] and t.at[2] == r.guardian[2]), r.key .. ": off a trainer")
        end
      end
    end
  end
  floor(D.melody.map, D.melody.at[1], D.melody.at[2], "Melody")
else
  print("(no POKEPORT_POLISHED_CACHE: the ROM's data is not checked)")
end

print(("polished_cart_orangetreasures_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
