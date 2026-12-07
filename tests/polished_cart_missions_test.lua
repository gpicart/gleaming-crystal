-- Phase 21, PR 3: the daily missions (cart/runtime/Missions.lua), without
-- LOVE: the draw, the counters, the progress, the reward, the board and the
-- AGENDA's rows, the board's bg event.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Missions = require("cart.runtime.Missions")
local Counters = require("cart.runtime.Counters")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
local function len(s) local _, n = tostring(s):gsub("[^\128-\191]", "") return n end

-- ------------------------------------------------------------ the draw
local full = { rod = true, facility = true, types = { "BUG", "ELECTRIC", "FIGHTING", "WATER" },
  berries = { "ORAN_BERRY", "SITRUS_BERRY" } }
local seenKinds, seenItems = {}, {}
for day = 0, 139 do
  for _, tid in ipairs({ 0, 12345, 54321 }) do
    local rows = Missions.draw(day, tid, full)
    eq(#rows, 3, "three missions")
    local kinds = {}
    for _, r in ipairs(rows) do
      check(not kinds[r.kind], "distinct kinds on day " .. day)
      kinds[r.kind] = true
      seenKinds[r.kind] = true
      seenItems[r.item] = true
      local ok = false
      for _, n in ipairs(Missions.KINDS[r.kind].ns) do if n == r.n then ok = true end end
      check(ok, "an N of the kind's: " .. r.kind .. " " .. tostring(r.n))
      if r.kind == "type" then check(r.type ~= nil, "a type") end
    end
  end
end
for _, kind in ipairs(Missions.ORDER) do check(seenKinds[kind], "the pool draws " .. kind) end
check(seenItems.NUGGET and seenItems.RARE_CANDY and (seenItems.ORAN_BERRY or seenItems.SITRUS_BERRY), "rewards drawn")
check(not seenItems.BERRY, "a berry is a real berry")
do
  local a, b = Missions.draw(17, 777, full), Missions.draw(17, 777, full)
  for i = 1, 3 do eq(a[i].kind .. a[i].n .. a[i].item, b[i].kind .. b[i].n .. b[i].item, "the same day draws the same") end
  local none = {}
  for day = 0, 139 do
    for _, r in ipairs(Missions.draw(day, 1, { types = {} })) do none[r.kind] = true end
  end
  check(not none.fish, "no fishing without a rod")
  check(not none.facility, "no facility before the Tower")
  check(not none.type, "no type without wild types")
end

-- ------------------------------------------------------------ texts
for _, kind in ipairs(Missions.ORDER) do
  local k = Missions.KINDS[kind]
  for _, n in ipairs(k.ns) do
    local line = kind == "type" and k.line:format("Electric") or k.line:format(n)
    check(len(line) <= 18, "the board's line fits: " .. line)
    local label = kind == "type" and k.label:format("Electric") or k.label
    check(len(("%s %d/%d"):format(label, n, n)) <= 18, "the AGENDA's row fits: " .. label)
    check(len(label .. " ★") <= 18, "and done: " .. label)
  end
end
for line in (Missions.TEXT.header .. "\n" .. Missions.TEXT.none .. "\n" .. Missions.TEXT.sofar:format(2000, 2000)):gmatch("[^\n]+") do
  check(len(line) <= 18, "a line fits: " .. line)
end
eq(Missions.typeName("FIGHTING"), "Fighting", "a type's name")
eq(Missions.typeName("PSYCHIC_TYPE"), "Psychic", "Polished's PSYCHIC_TYPE")

-- ------------------------------------------------------------ progress and reward
do
  local save = { pokegearReceived = true, player = { id = 4242 }, inventory = { OLD_ROD = 1 } }
  local data = { items = { NUGGET = { name = "Nugget" } } }
  local rec = Missions.record(save, data, 33)
  local off = { pokegearReceived = true, player = { id = 4242 }, gleamingOptions = { extras = false } }
  eq(Missions.record(off, data, 33), nil, "EXTRAS off: no missions (phase 38)")
  eq(Missions.boardText(off, data, 33)[1], Missions.TEXT.off, "and the board says why")
  for line in Missions.TEXT.off:gmatch("[^\n]+") do check(len(line) <= 18, "a line fits: " .. line) end
  eq(rec.day, 33, "today's record")
  eq(#rec.rows, 3, "three rows")
  check(Missions.record(save, data, 33) == rec, "the same day keeps the record")
  -- force known rows
  rec.rows = {
    { kind = "trainers", n = 3, item = "NUGGET" },
    { kind = "fish", n = 2, item = "NUGGET" },
    { kind = "type", n = 1, type = "BUG", item = "NUGGET" },
  }
  for _, row in ipairs(rec.rows) do row.base = Missions.counter(save, row) end
  Counters.add(save, "trainerWins", 2)
  eq(Missions.progress(save, rec.rows[1]), 2, "two trainer wins since the draw")
  Missions.onCaught(save, { types = { "BUG", "FLYING" } }, true)
  eq(Missions.progress(save, rec.rows[2]), 1, "one fishing catch")
  eq(Missions.progress(save, rec.rows[3]), 1, "one Bug catch")
  local bag, pc = {}, {}
  local boxes = Missions.pay(save, data, function(id) bag[#bag + 1] = id return true end,
    function(id) pc[#pc + 1] = id end, 33)
  eq(#boxes, 1, "one mission complete")
  eq(save.cartBattlePoints, 3, "3 BP")
  eq(#bag, 1, "the item in the bag")
  check(boxes[1]:find("Nugget", 1, true), "the box names the item")
  boxes = Missions.pay(save, data, function() return true end, function() end, 33)
  eq(#boxes, 0, "paid once")
  Counters.add(save, "trainerWins", 5)
  boxes = Missions.pay(save, data, function() return false end, function(id) pc[#pc + 1] = id end, 33)
  eq(#boxes, 1, "the trainers' mission")
  eq(#pc, 1, "a full bag sends it to the PC")
  check(boxes[1]:find("PC", 1, true), "and says so")
  eq(Missions.progress(save, rec.rows[1]), 3, "progress stops at N")
  local list = Missions.agendaList(save, data, 33)
  eq(#list, 3, "three AGENDA rows")
  eq(list[1].label, "Trainers", "the AGENDA's first row")
  check(list[1].done and list[1].p == 3 and list[1].n == 3, "done, at 3/3")
  eq(list[2].label, "Fishing", "the second")
  check(not list[2].done and list[2].p == 1 and list[2].n == 2, "at 1/2")
  local done = 0
  for _, r in ipairs(list) do if r.done then done = done + 1 end end
  eq(done, 2, "two done")
  local pages = Missions.boardText(save, data, 33)
  eq(#pages, 4, "the board: the header and three")
  eq(pages[3], "Fish up 2 Pokémon.\nSo far: 1/2.", "a board page")
  -- the next day
  local rec2 = Missions.record(save, data, 34)
  check(rec2 ~= rec and rec2.day == 34, "a new day draws anew")
  for _, row in ipairs(rec2.rows) do eq(Missions.progress(save, row), 0, "nothing carries over: " .. row.kind) end
  eq(Missions.record({ player = {} }, data, 34), nil, "no missions before the Pokegear")
end

-- ------------------------------------------------------------ the board
do
  local maps = {
    CHERRYGROVE_POKECENTER_1F = { bgEvents = { { x = 10, y = 1, kind = 0, scriptKey = "j" } } },
    INDIGO_PLATEAU_POKECENTER_1F = { bgEvents = { { x = 13, y = 7, kind = 0 } } },
    ROUTE_29 = { bgEvents = { { x = 10, y = 1, kind = 0 } } },
  }
  local scripts = {}
  eq(Missions.install(maps, scripts), 1, "one Center with the Journal at (10,1)")
  local bg = maps.CHERRYGROVE_POKECENTER_1F.bgEvents[2]
  eq(bg.x, 9, "the board's x")
  eq(bg.y, 0, "the board's y")
  eq(bg.kind, 1, "read facing up")
  eq(bg.scriptKey, Missions.SCRIPT, "its script")
  check(scripts[Missions.SCRIPT] and scripts[Missions.SCRIPT][2].op == Missions.OP, "the one-command script")
  eq(Missions.install(maps, scripts), 0, "installed once")
  check(Missions.facilityMap("BATTLE_TOWER_BATTLE_ROOM"), "the Tower's room is a facility")
  check(not Missions.facilityMap("ROUTE_29"), "a route is not")
end


-- Playtest (2026-11-16): Exp. Candies only with the Candy Jar, by badges.
do
  local function items(ctx)
    local seen = {}
    for day = 0, 199 do
      for _, r in ipairs(Missions.draw(day, 4242, ctx)) do seen[r.item] = true end
    end
    return seen
  end
  local noJar = items({ types = {}, berries = { "ORAN_BERRY" }, badges = 9 })
  check(not (noJar.EXP_CANDY_S or noJar.EXP_CANDY_M or noJar.EXP_CANDY_L or noJar.EXP_CANDY),
    "no candy without the Candy Jar")
  check(noJar.POTION and noJar.POKE_BALL, "a Potion or a Poke Ball instead")
  local early = items({ types = {}, berries = { "ORAN_BERRY" }, candyJar = true, badges = 1 })
  check(early.EXP_CANDY_S and not early.EXP_CANDY_M and not early.EXP_CANDY_L, "under 4 badges: S only")
  local mid = items({ types = {}, berries = { "ORAN_BERRY" }, candyJar = true, badges = 5 })
  check(mid.EXP_CANDY_M and not mid.EXP_CANDY_S and not mid.EXP_CANDY_L, "4 to 7 badges: M only")
  local late = items({ types = {}, berries = { "ORAN_BERRY" }, candyJar = true, badges = 8 })
  check(late.EXP_CANDY_M and late.EXP_CANDY_L and not late.EXP_CANDY_S, "8 badges on: M or L")
  eq(Missions.candyFor(0, 0), "EXP_CANDY_S", "candyFor 0")
  eq(Missions.candyFor(16, 1), "EXP_CANDY_L", "candyFor 16")
  local ctx = Missions.context({ inventory = { CANDY_JAR = 1 },
    player = { badges = { ZEPHYR = true, HIVE = true, PLAIN = false }, kantoBadges = { BOULDER = true } } }, nil)
  check(ctx.candyJar, "the context sees the jar")
  eq(ctx.badges, 3, "and counts the badges")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
