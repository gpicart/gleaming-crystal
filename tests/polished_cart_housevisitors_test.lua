-- The house's visitors (phase 26, PR 3; cart/runtime/HouseVisitors.lua):
-- the pool by story state, the day's draw (no repeat, the empty days,
-- stable across a reload), the party's scaling, the gifts, the counts.
-- The visitors in the running game are the visitors driver's.
--   luajit tests/polished_cart_housevisitors_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house visitors")
local check, eq = S.check, S.eq

local House = require("cart.runtime.House")
local V = require("cart.runtime.HouseVisitors")
local Rivals = require("cart.runtime.Rivals")

local function envWith(o)
  o = o or {}
  local events = o.events or {}
  return {
    owned = o.owned ~= false, hof = o.hof or false,
    event = function(n) return events[n] == true end,
    scene = function(m) return (o.scenes or {})[m] or 0 end,
    rivalDone = function(k) return (o.rivals or {})[k] == true end,
  }
end

-- ---------------------------------------------------------------- the pool

-- docs/dev/house-life-plan.md, PR 3: Elm, Oak and Lyra from the purchase.
local BASE = "mom,elm,oak,lyra"
eq(table.concat(V.pool(envWith()), ","), BASE, "a new house: Mom, Elm, Oak, Lyra")
eq(#V.pool(envWith({ owned = false })), 0, "no house: nobody")
local noDex = envWith()
noDex.pokedex = false
eq(table.concat(V.pool(noDex), ","), "mom,elm,lyra", "no Pokedex yet: no Oak")
eq(table.concat(V.pool(envWith({ events = { [673] = true } })), ","), BASE .. ",silver", "Mt. Moon won: Silver")
eq(table.concat(V.pool(envWith({ events = { [49] = true, [83] = true } })), ","), "mom,elm,oak,lyra,kurt,bill",
  "the Slowpoke Well cleared and Bill met: Kurt and Bill")
eq(table.concat(V.pool(envWith({ rivals = { cap = true, laser = true } })), ","), BASE .. ",cap,laser", "Cap and Laser")
do
  local e = envWith()
  e.rivalStarted = function(k) return k == "cap" end
  eq(table.concat(V.pool(e), ","), BASE .. ",cap", "Cap's first battle won: Cap, as a friend")
  eq(V.mode("cap", e), "friend", "before his last battle: a friend's visit")
  eq(V.mode("cap", envWith({ rivals = { cap = true } })), "fight", "after it: a battle")
end
eq(V.mode("lyra", envWith({ events = { [15] = true }, scenes = { NEW_BARK_TOWN = 1 } })), "friend",
  "Dragon's Den done, New Bark's scene 1: Lyra's last battle still ahead, a friend")
eq(V.mode("lyra", envWith({ scenes = { NEW_BARK_TOWN = 2 } })), "friend",
  "New Bark's scene 2 before Dragon's Den: only her intro, a friend")
eq(V.mode("lyra", envWith({ events = { [15] = true }, scenes = { NEW_BARK_TOWN = 2 } })), "fight",
  "her final battle fought: a battle")
eq(V.mode("silver", envWith()), "fight", "Silver always fights")
eq(V.mode("oak", envWith()), "gift", "Oak brings a gift")

-- ---------------------------------------------------------------- the draw

local pool = { "mom", "elm", "silver", "lyra", "cap", "laser" }
local empty, seen, repeats = 0, {}, 0
local prev
for day = 1, 400 do
  local k = V.draw(day, 12345, pool, prev)
  if not k then empty = empty + 1 else seen[k] = (seen[k] or 0) + 1 end
  if k and k == prev then repeats = repeats + 1 end
  prev = k or nil
end
check(empty > 60 and empty < 140, "about one day in four nobody comes (" .. empty .. "/400)")
eq(repeats, 0, "never the same visitor two days running")
for _, k in ipairs(pool) do check((seen[k] or 0) > 20, k .. " comes (" .. tostring(seen[k]) .. ")") end
eq(V.draw(5, 1, pool, nil), V.draw(5, 1, pool, nil), "the same day, the same draw")
local onlyMom = 0
for day = 1, 50 do if V.draw(day, 7, { "mom" }, "mom") then onlyMom = onlyMom + 1 end end
eq(onlyMom, 0, "Mom alone, here yesterday: nobody today")

-- stable across a reload: the daily record
local save = { [House.KEY] = { owned = true, plots = {} }, player = { id = 777 } }
local env = envWith({ hof = true, rivals = { cap = true } })
local first
for day = 10, 40 do
  save.gleamingDaily = nil
  local v = V.today(save, day, 777, env)
  if v.key then first = { day = day, key = v.key } break end
end
check(first ~= nil, "somebody comes within a month")
local again = V.today(save, first.day, 777, envWith({ hof = true, rivals = { cap = true, laser = true } }))
eq(again.key, first.key, "the story moving on the same day does not change who came")
eq(save[House.KEY].lastVisitor.key, first.key, "yesterday's visitor kept")
save.gleamingDaily = nil
local nextDay = V.today(save, first.day + 1, 777, env)
check(nextDay.key ~= first.key, "the next day: someone else or nobody")

-- ---------------------------------------------------------------- the fight

local levels = V.scaled({ 61, 62, 61, 63, 63, 65 }, 80)
eq(table.concat(levels, ","), "76,77,76,78,78,80", "raised so the highest is the player's highest")
eq(table.concat(V.scaled({ 61, 65 }, 40), ","), "61,65", "never lowered")
eq(table.concat(V.scaled({ 90, 98 }, 100), ","), "92,100", "at most 100")
local party = { { level = 10 }, { level = 12 } }
local restats = 0
V.raise(party, 20, function(m) restats = restats + 1 m.stats = { hp = m.level * 3 } end)
eq(party[2].level, 20, "the engine's party raised in place")
eq(restats, 2, "each restatted")
eq(party[1].hp, 54, "full HP at the new level")
eq(party[1].cartRaisedFrom, 10, "a raised visitor's mon keeps its level (TrainerBag.lua)")

-- A raised visitor evolves on the way (Silver's Haunter at 80 was a
-- Haunter; gpicart's playtest, 2026-11-18), its moves its own.
local dex = {
  GASTLY = { name = "GASTLY", evolutions = { { method = "EVOLVE_LEVEL", level = 25, into = "HAUNTER" } } },
  HAUNTER = { name = "HAUNTER", types = { "GHOST", "POISON" },
    evolutions = { { method = "EVOLVE_TRADE", item = "LINKING_CORD", into = "GENGAR" } } },
  GENGAR = { name = "GENGAR", types = { "GHOST", "POISON" } },
  GOLBAT = { name = "GOLBAT", evolutions = { { method = "EVOLVE_HAPPINESS", into = "CROBAT" } } },
  CROBAT = { name = "CROBAT", types = { "POISON", "FLYING" } },
  KADABRA = { name = "KADABRA", evolutions = { { method = "EVOLVE_TRADE", item = "LINKING_CORD", into = "ALAKAZAM" } } },
  ALAKAZAM = { name = "ALAKAZAM" },
}
local evolver = V.evolver({ pokemon = dex }, 1, 1)
check(type(evolver) == "function", "an evolver on the engine's data")
check(V.evolver(nil, 1, 1) == nil, "none without data")
party = {
  { species = "HAUNTER", name = "HAUNTER", level = 35, moves = { { id = "HEX" } } },
  { species = "GOLBAT", name = "GOLBAT", level = 33 },
  { species = "KADABRA", name = "KADABRA", level = 36, item = "EVERSTONE" },
}
V.raise(party, 80, function(m) m.stats = { hp = m.level * 3 } end, evolver)
eq(party[1].species .. ":" .. party[1].level, "GENGAR:79", "the Haunter raised to 79 is a Gengar")
eq(party[1].name, "GENGAR", "named as the new species")
eq(party[1].moves[1].id, "HEX", "its moves its own")
eq(party[1].cartScaledEvolved, "HAUNTER", "marked")
eq(party[2].species, "CROBAT", "the Golbat past 34 is a Crobat (one target)")
eq(party[3].species, "KADABRA", "an Everstone keeps it")
party = { { species = "GASTLY", name = "GASTLY", level = 10 }, { species = "HAUNTER", level = 12 } }
V.raise(party, 20, function() end, evolver)
eq(party[1].species, "GASTLY", "Gastly raised to 18: still a Gastly")

local function ev(t) return function(n) return t[n] == true end end
eq(V.starter(ev({ [29] = true })), "totodile", "Totodile taken")
eq(V.starter(ev({ [30] = true })), "chikorita", "Chikorita taken")
eq(V.starter(ev({})), "other", "else Cyndaquil")
local c, i, m = V.trainerOf(V.person("silver"), ev({ [29] = true }))
check(c == "RIVAL2" and i == nil and m == 1, "Silver with Totodile taken: RIVAL2 1 (Meganium)")
c, i, m = V.trainerOf(V.person("lyra"), ev({}))
check(c == "LYRA1" and m == 10, "Lyra with Cyndaquil taken: LYRA1 10 (Meganium)")
local cap = Rivals.byKey("cap")
c, i, m = V.trainerOf(V.person("cap"), ev({}))
check(c == cap.class and i == cap.index and m == #cap.battles, "Cap: his last battle")

-- ---------------------------------------------------------------- the gifts and counts

local berries, candy = 0, 0
for day = 1, 200 do
  local g = V.gift("mom", day, 3)
  if g.count == 3 and g.item:find("BERRY") then berries = berries + 1 end
  local e = V.gift("elm", day, 3)
  if e.item == "RARE_CANDY" then candy = candy + 1 end
  check(e.count == 1, "Elm: one item")
end
eq(berries, 200, "Mom: three Berries of one kind")
check(candy > 20 and candy < 70, "Elm: a Rare Candy about one visit in five (" .. candy .. "/200)")
local s2 = { [House.KEY] = { owned = true } }
check(V.done(s2, "lyra", "won"), "the first win")
check(not V.done(s2, "lyra", "won"), "the second is not the first")
V.done(s2, "lyra", "lost")
V.done(s2, "mom", "gift")
local gl = V.guest(s2, "lyra")
check(gl.visits == 3 and gl.wins == 2 and gl.losses == 1 and gl.firstWin, "Lyra: 3 visits, 2 wins, 1 loss")
eq(V.guest(s2, "mom").visits, 1, "Mom: one visit")

-- ---------------------------------------------------------------- the scene (a gift)

local shown, ops = {}, {}
local vm = { showRaw = function(_, t) shown[#shown + 1] = t end }
local run = function(op) ops[#ops + 1] = op end
local s3 = { [House.KEY] = { owned = true }, player = { id = 1 } }
local Options = require("cart.runtime.Options")
local gave
local day
for d = 1, 60 do
  s3.gleamingDaily = nil
  local v = V.today(s3, d, 1, envWith())
  if v.key == "mom" then day = d break end
end
check(day ~= nil, "Mom comes within two months")
local r = V.scene(vm, run, { save = s3, day = day, trainerId = 1, pool = envWith(),
  giveItem = function(item, n) gave = item .. "x" .. n return "Berry", false end })
eq(r, "gift", "Mom's visit: a gift")
check(gave and gave:find("x3$"), "three of them (" .. tostring(gave) .. ")")
eq(ops[#ops], "disappear", "she leaves")

-- With a world she warps out (DailyObjects.teleportOut): the warp sound,
-- teleport_from on the talked-to object, then gone.
do
  local DO = require("cart.runtime.DailyObjects")
  local rows, jingles = {}, 0
  local vmW = { showRaw = function() end, lastTalked = 4 }
  local world = { sfxIdNamed = function(_, name, fb) return name == "Sfx_WarpFrom" and 42 or fb end }
  local s4 = { [House.KEY] = { owned = true }, player = { id = 1 } }
  V.today(s4, day, 1, envWith())
  eq(V.scene(vmW, function(op, row) rows[#rows + 1] = { op = op, row = row } end,
    { save = s4, day = day, trainerId = 1, pool = envWith(), world = world,
      giveItem = function() return "Berry", false end,
      itemSfx = function() jingles = jingles + 1 end }), "gift", "a gift, with a world")
  eq(jingles, 1, "the gift's jingle, once")
  local n = #rows
  eq(rows[n].op, "disappear", "then gone")
  eq(rows[n - 1].op, "applymovementlasttalked", "teleport_from on the visitor")
  eq(rows[n - 1].row.movement, DO.TELEPORT_OUT, "the cart's movement key")
  eq(vmW.movements[DO.TELEPORT_OUT][1], 0x4c, "teleport_from")
  eq(vmW.movements[DO.TELEPORT_OUT][2], 0x47, "step_end")
  eq(rows[n - 2].op, "playsound", "the warp sound first")
  eq(rows[n - 2].row.id, 42, "SFX_WARP_FROM by name")
end
eq(V.scene(vm, run, { save = s3, day = day, trainerId = 1, pool = envWith() }), "gone", "and not twice a day")

-- ---------------------------------------------------------------- the first win (PR 4)

local p1 = V.prize("lyra", 12345, { 10, 20, 30 })
check(p1.kind == "deco" and (p1.flag == 10 or p1.flag == 20 or p1.flag == 30), "an unowned decoration")
eq(V.prize("lyra", 12345, { 10, 20, 30 }).flag, p1.flag, "the same pick on a reload")
eq(V.prize("lyra", 1, {}).item, "RARE_CANDY", "every decoration owned: a Rare Candy")
eq(V.prize("silver", 1, nil).kind, "item", "no list: an item")

-- ---------------------------------------------------------------- the guest book (PR 4)

local Book = require("cart.runtime.ui.GuestBook")
local brows = Book.rows(V.PEOPLE, {
  mom = { visits = 2 }, lyra = { visits = 3, wins = 2, losses = 1 }, silver = { visits = 0 }, nobody = { visits = 9 },
})
eq(#brows, 2, "two people have visited (a zero and an unknown key left out)")
eq(brows[1].name .. "," .. brows[2].name, "Mom,Lyra", "in the people's order, in mixed case")
eq(Book.mixed("PROF.ELM"), "Prof.Elm", "a name with a stop")
eq(brows[2].sprite, "SPRITE_LYRA", "with the visitor's sprite")
check(brows[1].wins == nil, "Mom has no record")
local n1, n2, rec = Book.lines(brows[2])
eq(n2, "Visits 3", "the visits line")
eq(rec, "W2 L1", "the record")
check(#n1 <= 10, "the name fits before the record")
eq(Book.step(0, 10, "down"), 1, "down")
eq(Book.step(0, 10, "up"), 0, "up at the top stays")
eq(Book.step(0, 10, "right"), 5, "right: a page")
eq(Book.step(0, 8, "right"), 3, "held at the last page")
eq(Book.step(0, 3, "down"), 0, "a short list does not scroll")
eq(#Book.rows(V.PEOPLE, nil), 0, "no guests: an empty book")
do
  local list = Book.layout({ rows = brows, offset = 0, total = #V.PEOPLE })
  local function find(pred) for _, d in ipairs(list) do if pred(d) then return d end end end
  check(find(function(d) return d.tile == "X_GUEST" end) ~= nil, "the guest book's tile")
  check(find(function(d) return d.small == "2/" .. #V.PEOPLE .. " guests" end) ~= nil,
    "the count in the bar, out of everybody")
  check(find(function(d) return d.call == "sprite" and d.row == brows[1] end) ~= nil, "Mom's sprite")
  check(find(function(d) return d.small == "W2" end) ~= nil and find(function(d) return d.small == "L1" end) ~= nil,
    "Lyra's record as two pills")
  check(find(function(d) return d.small == "W2" end).x > 100, "at the card's right")
  list = Book.layout({ rows = {}, offset = 0 })
  check(find(function(d) return d.small == Book.EMPTY end) ~= nil, "an empty book says so")
end
for _, p in ipairs(V.PEOPLE) do
  check(#p.name <= 9, p.key .. "'s name fits the row (" .. p.name .. ")")
end

-- ---------------------------------------------------------------- the table's menu (PR 4)

do
  local shown2 = {}
  local vm2 = { showRaw = function(_, t) shown2[#shown2 + 1] = t end }
  local function tableScene(choice)
    local opened = {}
    local env2 = {
      save = { gleamingHouse = { owned = true, plots = {} } },
      decorate = function() opened.decorate = true return true end,
      guestBook = function() opened.book = true end,
      trophies = function() opened.trophies = true end,
      tableMenu = function(text, labels) opened.text, opened.labels = text, labels return choice end,
      yesNo = function() error("no yes/no with the menu") end,
    }
    local _, r3 = House.scene(vm2, function() end, env2, "table")
    return r3, opened
  end
  local r2, o = tableScene(1)
  eq(r2, "decorated", "DECORATE")
  eq(table.concat(o.labels, ","), "DECORATE,GUEST BOOK,TROPHIES,CANCEL", "the menu's rows")
  check(o.text == House.TEXT.table, "the note stays above the menu")
  r2, o = tableScene(2)
  check(r2 == "guestbook" and o.book, "GUEST BOOK")
  r2, o = tableScene(0)
  check(r2 == "table" and not o.book and not o.decorate, "B: nothing")
  r2, o = tableScene(3)
  check(r2 == "trophies" and o.trophies, "TROPHIES")
  r2, o = tableScene(4)
  eq(r2, "table", "CANCEL")
end

-- ---------------------------------------------------------------- the new guests (PR 3)

do
  -- The draw by group, the ones who never came first.
  local pool9 = { "mom", "elm", "oak", "lyra", "kurt", "bill", "silver", "cap", "laser" }
  local came = {}
  local order, prev2 = {}, nil
  for d = 1, 200 do
    local k = V.draw(d, 99, pool9, prev2, function(key) return came[key] == true end)
    if k then
      if not came[k] then order[#order + 1] = k end
      came[k] = true
    end
    prev2 = k or nil
    if #order == #pool9 then break end
  end
  eq(#order, #pool9, "everybody comes once (" .. table.concat(order, ",") .. ")")
  -- Nobody comes a second time before everyone came once.
  local seen2, second = {}, false
  local firstAll
  prev2 = nil
  for k2 in pairs(came) do came[k2] = nil end
  for d = 1, 200 do
    local k = V.draw(d, 99, pool9, prev2, function(key) return came[key] == true end)
    if k then
      if came[k] and not firstAll then second = true end
      came[k] = true
      local n = 0
      for _ in pairs(came) do n = n + 1 end
      if n == #pool9 and not firstAll then firstAll = d end
      seen2[k] = (seen2[k] or 0) + 1
    end
    prev2 = k or nil
  end
  check(not second, "no second visit before everyone's first (all by day " .. tostring(firstAll) .. ")")
  -- Then by group: the family (3) and the friends (3) come about as often as
  -- the rivals (3) as groups, not by head count.
  local byGroup = {}
  prev2 = nil
  for d = 1, 900 do
    local k = V.draw(d, 99, pool9, prev2, function() return true end)
    if k then byGroup[V.group(k)] = (byGroup[V.group(k)] or 0) + 1 end
    prev2 = k or nil
  end
  for _, g in ipairs({ "family", "friends", "rivals" }) do
    check((byGroup[g] or 0) > 150, g .. " comes about a third of the visits (" .. tostring(byGroup[g]) .. ")")
  end
  -- A big group does not crowd out Mom: four rivals, Mom alone in hers.
  local momDays = 0
  prev2 = nil
  for d = 1, 900 do
    local k = V.draw(d, 99, { "mom", "silver", "cap", "laser" }, prev2, function() return true end)
    if k == "mom" then momDays = momDays + 1 end
    prev2 = k or nil
  end
  check(momDays > 200, "Mom alone in her group: a third or more, not a quarter (" .. momDays .. ")")

  -- The gifts.
  local early, rareBerry = {}, 0
  for d = 1, 200 do
    local g = V.gift("elm", d, 3, { hof = false })
    early[g.item] = true
    check(g.item ~= "RARE_CANDY" and g.item ~= "BOTTLE_CAP", "Elm before the Hall of Fame: no candy, no cap")
    if g.item:find("BERRY") then
      rareBerry = rareBerry + 1
      check(g.count == 5, "five of a rarer Berry")
    end
  end
  check(early.PP_UP and early.ETHER and rareBerry > 20, "Elm early: PP Up, Ether, rarer Berries")
  eq(V.gift("oak", 1, 3, { caught = 10 }).item, "POKE_BALL", "Oak, 10 caught: Poké Balls")
  eq(V.gift("oak", 1, 3, { caught = 50 }).item, "GREAT_BALL", "Oak, 50: Great Balls")
  eq(V.gift("oak", 1, 3, { caught = 100 }).item, "ULTRA_BALL", "Oak, 100: Ultra Balls")
  local top = V.gift("oak", 1, 3, { caught = 200 })
  check(top.count == 5 and top.more and top.more[1].count == 2, "Oak, 200: five Ultra Balls and two rare balls")
  for d = 1, 60 do
    local k = V.gift("kurt", d, 3)
    check(k.count == 3 and k.item:find("_BALL$") and k.more[1].apricorn and k.more[1].count == 3,
      "Kurt: three balls and three Apricorns")
    local ball
    for i2, b in ipairs(V.KURT_BALLS) do if b == k.item then ball = i2 end end
    check(ball and ball ~= k.more[1].apricorn, "of another kind")
    local b = V.gift("bill", d, 3)
    check(b.count == 1 and b.item:find("STONE"), "Bill: a stone")
  end
  local function items(key, badges)
    local out = {}
    for d = 1, 120 do out[V.gift(key, d, 3, { badges = badges }).item] = true end
    return out
  end
  check(items("laser", 2).X_ATTACK and not items("laser", 2).PROTEIN, "Laser early: X items")
  check(items("laser", 5).PROTEIN and not items("laser", 5).X_ATTACK, "Laser from four: vitamins")
  check(items("cap", 1).REVIVE, "Cap early: Revives")
  check(items("cap", 7).MAX_REVIVE, "Cap late: Max Revive")
  check(items("lyra", 1).POKE_BALL and items("lyra", 9).ULTRA_BALL, "Lyra: balls growing with the badges")

  -- A friend's visit: her lines, an item, no battle.
  local shownF, opsF = {}, {}
  local vmF = { showRaw = function(_, t) shownF[#shownF + 1] = t end }
  local sF = { [House.KEY] = { owned = true }, player = { id = 1 } }
  local dF
  for d = 1, 200 do
    sF.gleamingDaily = nil
    local v = V.today(sF, d, 1, envWith())
    if v.key == "lyra" then dF = d break end
  end
  check(dF ~= nil, "Lyra comes as a friend")
  local gaveF
  local rF = V.scene(vmF, function(op) opsF[#opsF + 1] = op end, { save = sF, day = dF, trainerId = 1,
    pool = envWith(), badges = 5, caught = 20,
    giveItem = function(item, n) gaveF = item .. "x" .. n return item, false end })
  eq(rF, "friend", "a friend's visit")
  check(table.concat(shownF, "|"):find("5 badges", 1, true) ~= nil, "she talks about the badges")
  check(gaveF ~= nil, "an item (" .. tostring(gaveF) .. ")")
  for _, op in ipairs(opsF) do check(op ~= "startbattle", "no battle") end
  eq(V.guest(sF, "lyra").visits, 1, "counted in the guest book")
  -- Kurt's Apricorns into the box.
  local sK = { [House.KEY] = { owned = true }, player = { id = 1 } }
  local dK
  local ek = envWith({ events = { [49] = true } })
  for d = 1, 400 do
    sK.gleamingDaily = nil
    local v = V.today(sK, d, 1, ek)
    if v.key == "kurt" then dK = d break end
  end
  check(dK ~= nil, "Kurt comes")
  local apr
  eq(V.scene(vmF, function() end, { save = sK, day = dK, trainerId = 1, pool = ek,
    giveItem = function(item) return item, false end,
    giveApricorn = function(n, c2) apr = n .. "x" .. c2 return "APRICORNS" end }), "gift", "Kurt's gift")
  check(apr and apr:find("x3$"), "three Apricorns (" .. tostring(apr) .. ")")

  -- The guest book's count.
  local Book2 = require("cart.runtime.ui.GuestBook")
  eq(Book2.countText(3, #V.PEOPLE), "3/25 guests", "the count out of the total (nine and the sixteen leaders)")
  eq(Book2.countText(1, 9), "1/9 guests", "one")
end

-- ---------------------------------------------------------------- the lines

local function linesOf(prefix, t)
  for k, text in pairs(t) do
    if type(text) == "table" then
      linesOf(prefix .. k .. ".", text)
    else
      local errs = Rivals.lineErrors((text:gsub("{N}", "251")))
      check(#errs == 0, prefix .. k .. " fits (" .. table.concat(errs, " | ") .. ")")
    end
  end
end
linesOf("", V.LINES)
for k, text in pairs(V.TEXT_PRIZE) do
  local errs = Rivals.lineErrors((text:gsub("{PLAYER}", "PPPPPPP"):gsub("%%s", "RARE CANDY")))
  check(#errs == 0, "prize " .. k .. " fits (" .. table.concat(errs, " | ") .. ")")
end
for k, text in pairs(V.TEXT) do if k ~= "agenda" then
  local errs = Rivals.lineErrors((text:gsub("{PLAYER}", "PPPPPPP"):gsub("%%d", "3"):gsub("%%s", "SITRUS BERRY")))
  check(#errs == 0, k .. " fits (" .. table.concat(errs, " | ") .. ")") end
end
check(Options ~= nil, "options load")

-- ---------------------------------------------------------------- the leaders (plan PR 4)
do
  eq(#V.LEADERS, 16, "sixteen leaders")
  local function withBadges(set)
    local e = envWith()
    e.badge = function(name) return set[name] == true end
    return e
  end
  eq(table.concat(V.pool(withBadges({})), ","), BASE, "no badge: no leader")
  eq(table.concat(V.pool(withBadges({ ZEPHYR = true, BOULDER = true })), ","), BASE .. ",falkner,brock",
    "Falkner and Brock from their badges")
  eq(V.mode("falkner", envWith()), "fight", "a leader fights")
  eq(V.group("blue"), "leaders", "the leaders' own group")
  eq(V.person("lt_surge").tab, "Surge", "Surge's tab, as REMATCH's")
  eq(V.person("lt_surge").name, "LT.SURGE", "his name")
  local c3, i3, m2 = V.trainerOf(V.person("clair"), ev({}), false)
  check(c3 == "CLAIR" and i3 == nil and m2 == 1, "before Red: the first roster")
  c3, i3, m2 = V.trainerOf(V.person("clair"), ev({}), true)
  check(m2 == 2, "after Red: the second (the Dojo's)")
  for _, l in ipairs(V.LEADERS) do
    local L = V.LINES[l[1]:lower()]
    check(L and L.ask and L.later and L.win and L.loss and L.after, l[1] .. " has every line")
    for k, line in pairs(L or {}) do
      eq(#Rivals.lineErrors(line), 0, l[1] .. "'s " .. k .. " fits")
    end
  end
  -- Their group is a quarter of the visits once there are leaders.
  local all = {}
  for _, l in ipairs(V.LEADERS) do all[l[2]] = true end
  local pool2 = V.pool(withBadges(all))
  local byGroup, prev3 = {}, nil
  for d = 1, 1200 do
    local k = V.draw(d, 99, pool2, prev3, function() return true end)
    if k then byGroup[V.group(k)] = (byGroup[V.group(k)] or 0) + 1 end
    prev3 = k or nil
  end
  check((byGroup.leaders or 0) > 150 and (byGroup.leaders or 0) < 350,
    "sixteen leaders, one group: about a quarter (" .. tostring(byGroup.leaders) .. ")")

  -- A leader's battle: won, 3 BP, no money, no decoration.
  local sL = { [House.KEY] = { owned = true }, player = { id = 1 } }
  local eL = withBadges({ ZEPHYR = true })
  eL.redBeaten = true
  local dL
  for d = 1, 200 do
    sL.gleamingDaily = nil
    local v = V.today(sL, d, 1, eL)
    if v.key == "falkner" then dL = d break end
  end
  check(dL ~= nil, "Falkner comes")
  local opsL, loaded, noMoney, decorated = {}, nil, nil, false
  local vmL = { showRaw = function() end, battleOutcome = "win" }
  local rL = V.scene(vmL, function(op, row)
    opsL[#opsL + 1] = op
    if op == "loadtrainer" then loaded = row.member end
    if op == "startbattle" then noMoney = V.state.fight and V.state.fight.noMoney end
  end, { save = sL, day = dL, trainerId = 1, pool = eL, yesNo = function() return true end,
    data = { trainers = { classes = { FALKNER = { index = 52 } } } }, playerTop = function() return 40 end,
    firstWin = function() decorated = true end })
  eq(rL, "won", "Falkner's battle won")
  eq(loaded, 2, "after Red: his second roster")
  check(noMoney == true, "no money for it")
  eq(sL.cartBattlePoints, V.BP, "the BP")
  check(not decorated, "no first-win decoration")
end

-- ---------------------------------------------------------------- Cap and Laser as friends

-- gpicart's playtest, 2026-11-27: Laser visited as a friend, gave an item
-- and left without a battle.  Now the gift, then a battle with the party
-- of the last story battle fought; NO keeps him for the day, and talking
-- again only asks.
do
  local laser = Rivals.byKey("laser")
  local sX = { [House.KEY] = { owned = true }, player = { id = 1 } }
  local eX = envWith()
  eX.rivalDone = function() return false end
  eX.rivalStarted = function(k) return k == "laser" end
  eX.rivalLast = function(k) return k == "laser" and 3 or nil end
  local dX
  for d = 1, 400 do
    sX.gleamingDaily = nil
    local v = V.today(sX, d, 1, eX)
    if v.key == "laser" then dX = d break end
  end
  check(dX ~= nil, "Laser comes")
  eq(V.mode("laser", eX), "friend", "before his last battle: a friend")
  local shown3, ops2, gave2, loaded, asked = {}, {}, 0, nil, {}
  local vmX = { showRaw = function(_, t) shown3[#shown3 + 1] = t end, battleOutcome = "win" }
  local answer = false
  local function envX()
    return { save = sX, day = dX, trainerId = 1, pool = eX, badges = 6,
      giveItem = function(item) gave2 = gave2 + 1 return item, false end,
      yesNo = function(t) asked[#asked + 1] = t return answer end,
      data = { trainers = { classes = {} } }, playerTop = function() return 50 end }
  end
  local run2 = function(op, row)
    ops2[#ops2 + 1] = op
    if op == "loadtrainer" then loaded = row end
  end
  eq(V.scene(vmX, run2, envX()), "later", "the gift, then NO: he stays")
  eq(gave2, 1, "the gift given")
  eq(asked[1], V.LINES.friendAsk.laser, "he asks for a battle after the gift")
  eq(V.guest(sX, "laser").visits, 1, "the visit counted once")
  eq(V.waiting(sX, dX, 1, eX), "laser", "still there after NO")
  answer = true
  eq(V.scene(vmX, run2, envX()), "won", "talked to again: the battle")
  eq(gave2, 1, "no second gift")
  eq(#asked, 2, "asked again")
  check(loaded and loaded.class == laser.index and loaded.member == 3,
    "his party: the last story battle fought (3)")
  eq(V.guest(sX, "laser").visits, 1, "still one visit")
  eq(V.guest(sX, "laser").wins, 1, "the win counted")
  eq(sX.cartBattlePoints, V.BP, "the BP")
  eq(V.waiting(sX, dX, 1, eX), nil, "then he leaves")
  -- After his last battle: the rematch with his last party, no gift.
  local c4, i4, m3 = V.trainerOf(V.person("laser"), function() return false end, false, nil)
  check(c4 == laser.class and m3 == #laser.battles, "a rematch: his last party")
end

S.finish()
