-- Trial Isle's annex (phase 17, PR 1: cart/runtime/Annex.lua and
-- annex/Lines.lua): the scenes on a fake VM, the lines, the shut door.  With
-- POKEPORT_POLISHED_CACHE set, also the three maps and the island's second
-- building against Polished's maps and collision.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Annex = require("cart.runtime.Annex")
local Rogue = require("cart.runtime.Rogue")
local Rivals = require("cart.runtime.Rivals")
local L = Annex.L

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the scenes

-- A fake VM: what is shown, and the yes/no answers in order.
local function fakeVm(answers)
  local vm = { shown = {} }
  function vm:showRaw(text) self.shown[#self.shown + 1] = text end
  return vm, answers or {}
end

local function runScene(scene, env, answers)
  local vm = fakeVm()
  local Specials = require("src.script.gen2.Specials")
  local shared = Specials.shared
  local held = shared.showRawHeld
  shared.showRawHeld = function(v, text) v:showRaw(text) end
  local co = coroutine.create(function() return scene(vm, function() end, env) end)
  local i = 0
  local okc, req = coroutine.resume(co)
  while okc and coroutine.status(co) == "suspended" do
    i = i + 1
    okc, req = coroutine.resume(co, answers and answers[i])
  end
  shared.showRawHeld = held
  ok(okc, "the scene ran (" .. tostring(req) .. ")")
  return table.concat(vm.shown, "|")
end

do
  local save = {}
  local healed = 0
  local env = { save = function() return save end, heal = function() healed = healed + 1 end }
  local text = runScene(Annex.recordsScene, env)
  ok(text:find("Streak: 0", 1, true) and text:find("ARCADE", 1, true), "the records, empty")
  save.gleamingHall = { streak = 12, record = 30 }
  save.gleamingArcade = { streak = 7, record = 21 }
  text = runScene(Annex.recordsScene, env)
  ok(text:find("Streak: 12", 1, true) and text:find("Record: 30", 1, true)
    and text:find("Streak: 7", 1, true) and text:find("Record: 21", 1, true), "the records, filled")
  text = runScene(Annex.nurseScene, env, { true })
  eq(healed, 1, "the nurse heals on yes")
  ok(text:find("fully healed", 1, true), "the nurse's line")
  runScene(Annex.nurseScene, env, { false })
  eq(healed, 1, "and not on no")
  text = runScene(Annex.arcadeDeskScene, env)
  ok(text:find("Battle Arcade", 1, true), "the Arcade's desk answers")
end

-- ------------------------------------------------------------ the gate

do
  local changed = {}
  local base = { cellCollision = function(_, _x, _y) return 0x71 end }
  local world = { map = base }
  function world:changeBlock(x, y, b) changed[#changed + 1] = { x, y, b } return true end
  eq(Annex.shutDoor(world), 2, "the two door blocks swapped")
  eq(changed[1][3], 0x68, "the left door block: the front's window")
  eq(changed[2][3], 0x69, "the right door block: the front's window")
  eq(world.map:cellCollision(33, 23), Annex.COLL_WALL, "the left door cell is a wall")
  eq(world.map:cellCollision(34, 23), Annex.COLL_WALL, "the right door cell is a wall")
  eq(world.map:cellCollision(33, 13), 0x71, "Trial Isle's own door is not")
  Annex.shutDoor(world)
  eq(world.map:cellCollision(26, 23), 0x71, "shut twice: one wrapper")
end

-- ------------------------------------------------------------ the lines

do
  local fills = { HCUR = "65535", HTOP = "65535", ACUR = "65535", ATOP = "65535", N = "10", TYPE = "ELECTRIC",
    LV = "55", BP = "50", HMON = "ANNIHILAPE", MON = "ANNIHILAPE", ITEM = "Bottle Cap", HBRAIN = L.brainGold, ABRAIN = L.brainGold, LABEL = "SPD UP" }
  -- Every line, the brains' nested ones too.
  local lines = {}
  local function walk(t, prefix)
    for k, v in pairs(t) do
      if type(v) == "table" then walk(v, prefix .. k .. ".") else lines[prefix .. k] = v end
    end
  end
  walk(L, "")
  for key, line in pairs(lines) do
    local body = Rogue.fill(line, fills):gsub("<PK><MN>", "PM"):gsub("{PLAYER}", "PPPPPPP")
    local errs = Rivals.lineErrors(body)
    eq(#errs, 0, ("line %s: 18 glyphs (%s)"):format(key, errs[1] or ""))
    ok(not body:find("{%u"), "line " .. key .. ": every field filled")
  end
end

-- ------------------------------------------------------------ the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/maps.lua")
if f then
  f:close()
  local M = dofile(root .. "/data/generated/maps.lua")
  local TS = dofile(root .. "/data/generated/tilesets.lua")
  local SP = dofile(root .. "/data/generated/sprites.lua")
  local Map = require("src.world.gen2.Map")
  local before = {}
  for i, b in ipairs(M.LUCKY_ISLAND.blocks) do before[i] = b end
  local scripts, text = {}, {}
  Rogue.install(M, scripts, text, SP, TS)
  local isleBefore = {}
  for i, b in ipairs(M[Rogue.ISLE].blocks) do isleBefore[i] = b end
  local added = Annex.install(M, scripts, text, SP, TS)
  eq(added, 5, "the people on the maps")
  eq(Annex.makeMaps(M, TS), 0, "made once")
  eq(Annex.install(M, scripts, text, SP, TS), 0, "installed once")
  local same = true
  for i, b in ipairs(M.LUCKY_ISLAND.blocks) do if before[i] ~= b then same = false end end
  ok(same, "Lucky Island's own blocks untouched")
  local numbers = {}
  for id, def in pairs(M) do
    local k = def.group .. ":" .. def.map
    if numbers[k] then ok(false, ("%s and %s share %s"):format(id, numbers[k], k)) end
    numbers[k] = id
  end
  for _, spec in ipairs(Annex.MAPS) do
    local def = M[spec.id]
    ok(def and def.source == "cart:" .. spec.template, spec.id .. " made from " .. spec.template)
    eq(def.landmark, M[Rogue.ISLE].landmark, spec.id .. ": the island's landmark")
    eq(def.tileset, Rogue.VARIANT, spec.id .. ": the tower's variant")
    eq(def.baseTileset, "TILESET_BATTLE_TOWER_INSIDE", spec.id .. ": the tower's palettes")
  end
  for _, id in ipairs({ Rogue.ISLE, Annex.LOBBY, Annex.HALL_ROOM, Annex.ARCADE_ROOM }) do
    for _, w in ipairs(M[id].warps) do
      local dest = M[w.destMap]
      ok(dest and dest.warps[w.destWarp] and w.destGroup == dest.group and w.destMapNum == dest.map,
        ("%s warp at %d,%d leads to %s %s"):format(id, w.x, w.y, tostring(w.destMap), tostring(w.destWarp)))
    end
  end
  local isle = M[Rogue.ISLE]
  eq(#isle.warps, 4, "the island: two doors of two warps")
  eq(isle.warps[3].destMap, Annex.LOBBY, "the island's third warp into the annex")
  eq(M[Annex.LOBBY].warps[1].destWarp, 3, "the annex's door back to the island's third warp")
  eq(#M[Annex.LOBBY].warps, 2, "the annex: its two front doors")
  -- The paste: only the building's and path's blocks changed, all on land.
  local changed, outside = 0, 0
  for i, b in ipairs(isle.blocks) do
    if b ~= isleBefore[i] then
      changed = changed + 1
      local x, y = (i - 1) % isle.width, math.floor((i - 1) / isle.width)
      if not (y >= 9 and y <= 12 and x >= 14 and x <= 19) then outside = outside + 1 end
    end
  end
  ok(changed > 0 and outside == 0, ("the paste in blocks 14-19 of rows 9-12 (%d changed, %d outside)")
    :format(changed, outside))
  for y = 9, 12 do
    for x = 13, 20 do
      local b = isleBefore[y * isle.width + x + 1]
      ok(b ~= 0x43, ("block %d,%d under or beside the paste was land"):format(x, y))
    end
  end
  local function coll(id, x, y)
    local def = M[id]
    local block, quarter = Rogue.cellQuarter(def, x, y)
    return TS[def.tileset].collision[block + 1][quarter]
  end
  local function floor(id, x, y)
    local def = M[id]
    return x >= 0 and y >= 0 and x < def.width * 2 and y < def.height * 2
      and Map.defIsWalkableCell(def, TS[def.tileset], x, y)
  end
  eq(coll(Rogue.ISLE, 33, 23), 0x71, "the annex's door")
  eq(coll(Rogue.ISLE, 34, 23), 0x71, "the annex's door, right")
  eq(coll(Rogue.ISLE, 33, 13), 0x71, "Trial Isle's own door still there")
  for _, s in ipairs(Annex.SHUT) do
    eq(isle.blocks[s[2] * isle.width + s[1] + 1], s[3], ("the door block at %d,%d"):format(s[1], s[2]))
  end
  -- Who can be reached from where the player lands.
  local DIR = { { 0, 1 }, { 0, -1 }, { -1, 0 }, { 1, 0 } }
  local function reach(id, from)
    local def = M[id]
    local blocked = {}
    for _, o in ipairs(def.objects or {}) do blocked[o.x .. "," .. o.y] = true end
    local seen, queue, head = { [from[1] .. "," .. from[2]] = true }, { from }, 1
    while queue[head] do
      local c = queue[head]; head = head + 1
      for _, d in ipairs(DIR) do
        local nx, ny = c[1] + d[1], c[2] + d[2]
        local k = nx .. "," .. ny
        if not seen[k] and not blocked[k] and floor(id, nx, ny) then
          seen[k] = true
          queue[#queue + 1] = { nx, ny }
        end
      end
    end
    return seen
  end
  local seen = reach(Rogue.ISLE, Rogue.AT.isleLanding)
  ok(seen["33,14"] and seen["34,14"], "Trial Isle's door still reached from the landing")
  ok(seen["33,24"] and seen["34,24"], "the annex's door reached from the landing")
  ok(not floor(Rogue.ISLE, Annex.AT.isleSign[1], Annex.AT.isleSign[2]), "the island's annex sign on a wall cell")
  local A = Annex.AT
  local lobby = reach(Annex.LOBBY, A.lobbyLanding)
  ok(lobby["14,10"], "the Hall's desk is reached over the counter")
  ok(lobby["18,10"], "the Arcade's desk is reached over the counter")
  ok(lobby["6,10"], "the nurse is reached over the counter")
  ok(lobby["9,8"], "the records sign is reached")
  ok(not lobby["10,0"], "the elevator is shut")
  for _, at in ipairs({ A.hallDesk, A.arcadeDesk, A.nurse }) do
    ok(floor(Annex.LOBBY, at[1], at[2]), ("someone on floor at %d,%d"):format(at[1], at[2]))
  end
  for _, id in ipairs({ Annex.HALL_ROOM, Annex.ARCADE_ROOM }) do
    ok(floor(id, A.roomLanding[1], A.roomLanding[2]), id .. ": the landing is floor")
    ok(floor(id, A.opponent[1], A.opponent[2]), id .. ": the opponent's cell is floor")
    eq(#M[id].objects, 1, id .. ": one opponent")
    ok(M[id].objects[1].eventFlag, id .. ": hidden by a flag")
  end
  ok(SP[Annex.DESK_SPRITE] and SP[Annex.NURSE_SPRITE], "the desks' and the nurse's sprites")
  ok(scripts[Annex.key("hallDesk")] and scripts[Annex.key("records")] and text[Annex.key("sign")],
    "the scripts and lines")
else
  print("(no POKEPORT_POLISHED_CACHE: the ROM's data is not checked)")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
