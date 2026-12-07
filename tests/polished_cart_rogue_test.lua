-- Trial Isle, first part (phase 15, PR 5: cart/runtime/Rogue.lua,
-- cart/runtime/rogue/Rules.lua and Lines.lua): the door rolls, the levels,
-- the points, the run's state, the bag's lock, the scenes on a fake VM.
-- With POKEPORT_POLISHED_CACHE set, also the four maps against Polished's
-- maps and collision, the bosses, the wild pool, the items and the tower's
-- sets.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Rogue = require("cart.runtime.Rogue")
local Rivals = require("cart.runtime.Rivals")
local R, L = Rogue.R, Rogue.L

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the rolls

do
  local a, b = R.rng(1234, 3, 1), R.rng(1234, 3, 1)
  local same = true
  for _ = 1, 50 do if a(1000) ~= b(1000) then same = false end end
  ok(same, "the generator is the seed's")
  local c = R.rng(1234, 4, 1)
  local differ = false
  for _ = 1, 10 do if a(1000) ~= c(1000) then differ = true end end
  ok(differ, "another floor, other rolls")
end

do
  eq(#R.rollDoors(7, 5), 1, "floor 5: one door")
  eq(R.rollDoors(7, 5)[1], "boss", "floor 5: the boss")
  eq(R.rollDoors(7, 10)[1], "boss", "floor 10: the boss")
  local counts, total3, threeHeals, noHealBefore = {}, 0, 0, 0
  for seed = 1, 3000 do
    for floor = 1, 9 do
      if floor ~= 5 then
        local doors = R.rollDoors(seed, floor)
        if #doors ~= 3 then ok(false, "three doors on floor " .. floor) end
        if R.count(doors, "heal") == 3 then threeHeals = threeHeals + 1 end
        if (floor == 4 or floor == 9) and R.count(doors, "heal") == 0 then noHealBefore = noHealBefore + 1 end
        if floor ~= 4 and floor ~= 9 then
          for _, d in ipairs(doors) do counts[d] = (counts[d] or 0) + 1 total3 = total3 + 1 end
        end
      end
    end
  end
  eq(threeHeals, 0, "never three heals")
  eq(noHealBefore, 0, "a heal on floors 4 and 9")
  for kind, want in pairs({ trainer = 40, wild = 20, heal = 15, item = 15, mystery = 10 }) do
    local share = 100 * (counts[kind] or 0) / total3
    ok(math.abs(share - want) < 3 or (kind == "heal" and math.abs(share - want) < 4),
      ("%s doors near their weight (%.1f%%)"):format(kind, share))
  end
  eq(R.rollDoors(99, 3)[2], R.rollDoors(99, 3)[2], "the same doors from the same seed (resume)")
end

do
  local s = { doors = { "trainer", "wild", "heal" } }
  local i, k = R.doorAt(s, 9)
  ok(i == 2 and k == "wild", "the middle door at x 9")
  ok(R.doorAt(s, 7) == nil, "x 7 is shut")
  local b = { doors = { "boss" } }
  i, k = R.doorAt(b, 9)
  ok(i == 1 and k == "boss", "the boss door at x 9")
  ok(R.doorAt(b, 5) == nil and R.doorAt(b, 13) == nil, "the side doors shut on a boss floor")
end

-- ------------------------------------------------------------ the levels

do
  local party = { { level = 50 }, { level = 40 }, { level = 31 }, { level = 70, isEgg = true }, { level = 10 } }
  eq(R.reference(party), 40, "the reference: the mean of the three highest, no egg")
  eq(R.trainerLevel(40, 1), 36, "trainer, floor 1: reference - 4")
  eq(R.trainerLevel(40, 9), 44, "trainer, floor 9: reference + 4")
  eq(R.wildLevel(40, 1), 37, "wild, floor 1: reference - 3")
  eq(R.wildLevel(40, 9), 41, "wild, floor 9: reference - 3 + 4")
  eq(R.bossLevel(40, 5), 42, "boss 5: reference + 2")
  eq(R.bossLevel(40, 10), 45, "boss 10: reference + 5")
  eq(R.bossLevel(99, 10), 100, "capped at 100")
  eq(R.trainerLevel(3, 1), 2, "never below 2")
  for floor = 1, 4 do eq(R.partySize(floor), 3, "three mons on floor " .. floor) end
  for floor = 6, 9 do eq(R.partySize(floor), 4, "four mons on floor " .. floor) end
  local rising = true
  for floor = 2, 10 do if R.tier(floor) < R.tier(floor - 1) then rising = false end end
  ok(rising and R.tier(1) == 0 and R.tier(9) == 3, "the tier rises with the floor")
end

do
  local rows = { { level = 73, species = "A", moves = { "M1" } }, { level = 75, species = "B", item = "X" } }
  local called = 0
  local up = R.bossParty(rows, 80, function(sp) called = called + 1 return sp .. "2" end)
  ok(up[2].level == 80 and up[1].level == 78, "the ace at the target, the rest as much")
  ok(up[1].species == "A2" and called == 2 and up[1].moves[1] == "M1" and up[2].item == "X",
    "raised: evolved, moves and items kept")
  called = 0
  local down = R.bossParty(rows, 42, function(sp) called = called + 1 return sp .. "2" end)
  ok(down[2].level == 42 and down[1].level == 40 and called == 0 and down[1].species == "A",
    "lowered: the same species")
end

-- ------------------------------------------------------------ the points

eq(R.points("trainer", 3, true), 2, "trainer 2")
eq(R.points("trainer", 3, false), 4, "trainer without the bag 4")
eq(R.points("wild", 3, true), 1, "wild 1")
eq(R.points("boss", 5, true), 5, "boss 5")
eq(R.points("boss", 10, false), 20, "boss 10 without the bag 20")
eq(R.outcome("win"), "win", "a win pays")
eq(R.outcome("caught"), "win", "a catch pays")
eq(R.outcome("run"), "cleared", "running clears without points")
eq(R.outcome("lose"), "lose", "a loss")

-- ------------------------------------------------------------ the state

do
  local save = { cartBattlePoints = 65530 }
  local s = R.start(save, false, 42)
  ok(s.active and s.floor == 1 and s.runs == 1 and #s.doors == 3 and s.best == 1, "a run started")
  R.enter(save, 2)
  eq(s.room.kind, s.doors[2], "the room is the door's")
  R.pay(save, 4)
  eq(save.cartBattlePoints, 65534, "points paid at once")
  R.pay(save, 10)
  eq(save.cartBattlePoints, 65535, "capped at 65535")
  eq(s.bp, 14, "the run's points")
  eq(R.cleared(save), "next", "a room cleared")
  ok(s.floor == 2 and s.best == 2 and s.room == nil and #s.doors == 3, "the next floor's doors")
  for _ = 2, 9 do R.cleared(save) end
  eq(s.floor, 10, "floor 10")
  eq(#s.doors, 1, "one door on floor 10")
  eq(R.cleared(save), "won", "floor 10 cleared: won")
  ok(not s.active and s.wins == 1 and s.noBag == 1 and s.best == 10 and s.mostBp == 14, "the records")
  R.start(save, true, 43)
  R.cleared(save)
  R.finish(save, "lost")
  ok(not s.active and s.last.how == "lost" and s.last.floor == 2 and s.runs == 2 and s.wins == 1, "lost on floor 2")
  R.start(save, true, 44)
  R.finish(save, "quit")
  ok(s.last.how == "quit" and s.runs == 3, "quit")
end

do
  ok(R.itemRefused("ESCAPE_ROPE", true, false, true), "the Escape Rope never works inside")
  ok(R.itemRefused("POTION", true, true, false), "no bag: no item on the run's maps")
  ok(not R.itemRefused("POTION", true, true, true), "the bag: items work")
  ok(not R.itemRefused("POTION", true, false, false), "the lobby: items work")
  ok(not R.itemRefused("ESCAPE_ROPE", false, false, false), "outside: the rope works")
end

do
  local allowed = {}
  for _, id in ipairs(R.ITEMS.high) do allowed[id] = true end
  for _, id in ipairs(R.ITEMS.low) do allowed[id] = true end
  local distinct, known, caps = true, true, 0
  for seed = 1, 200 do
    for floor = 1, 9 do
      local items = R.itemChoices(seed, floor)
      if #items ~= 3 or items[1] == items[2] or items[2] == items[3] or items[1] == items[3] then distinct = false end
      for _, id in ipairs(items) do
        if not allowed[id] then known = false end
        if (id == "BOTTLE_CAP" or id == "ABILITY_CAP") then
          caps = caps + 1
          if floor < R.HIGH_FLOOR then known = false end
        end
      end
    end
  end
  ok(distinct, "three distinct items")
  ok(known and caps > 0, "the caps only on the high floors")
end

do
  local tiers = {}
  for t = 1, 4 do
    tiers[t] = {}
    for i = 1, 20 do tiers[t][i] = { species = "S" .. (i % 7), item = "I" .. (i % 5) } end
  end
  local picks = R.setPicks(tiers, 9, 6, 4, 2)
  eq(#picks, 4, "four sets")
  local sp, it = {}, {}
  local clean = true
  for _, p in ipairs(picks) do
    local set = tiers[p.tier + 1][p.index + 1]
    if sp[set.species] or it[set.item] then clean = false end
    sp[set.species], it[set.item] = true, true
    if p.tier ~= 2 then clean = false end
  end
  ok(clean, "of the floor's tier, distinct species and items")
end

-- ------------------------------------------------------------ the lines

do
  local fills = { N = "10", KIND = "TRAINER", D1 = "TRAINER", D2 = "TRAINER", D3 = "TRAINER",
    ITEM = "Exp.Candy M", BP = "20", BEST = "10", RUNS = "65535", WINS = "65535", NOBAG = "65535",
    MOSTBP = "65535", MON = "ANNIHILAPE" }
  local all = {}
  for key, line in pairs(L) do
    if type(line) == "string" then all[key] = line end
  end
  -- The bosses' own two lines each (the entrance plan's decision 3).
  for class, lines in pairs(L.bosses) do
    all["bosses." .. class .. ".greeting"], all["bosses." .. class .. ".won"] = lines[1], lines[2]
  end
  for key, line in pairs(all) do
    local errs = Rivals.lineErrors(Rogue.fill(line, fills))
    eq(#errs, 0, ("line %s: 18 glyphs (%s)"):format(key, errs[1] or ""))
    ok(not Rogue.fill(line, fills):gsub("{PLAYER}", ""):find("{%u"), "line " .. key .. ": every field filled")
  end
  local missing = {}
  for class in pairs(Rogue.BOSS_SPRITES) do
    if not L.bosses[class] then missing[#missing + 1] = class end
  end
  eq(table.concat(missing, ","), "", "every boss has his own lines")
  local long = Rivals.lineErrors(Rogue.fill(L.got, { ITEM = "Sitrus Berry" }))
  eq(#long, 0, "the longest item fits")
end

-- ------------------------------------------------------------ the scenes

-- A fake VM, a fake run of script rows and a fake game.
local function scene(fn, opts, ...)
  local shown, rows = {}, {}
  local vm = { stringBuffer = "" }
  function vm:showRaw(body) shown[#shown + 1] = body end
  local save = opts.save or { party = { { level = 40, hp = 10, maxHp = 50 } } }
  local events, healed = {}, 0
  local maps = {}
  for _, spec in ipairs(Rogue.MAPS) do maps[spec.id] = { group = spec.group, map = spec.number } end
  maps[Rogue.GATE] = { group = 19, map = 10 }
  maps[Rogue.ROOM].objects = { {}, {}, {}, {} }
  local env = {
    save = function() return save end,
    maps = function() return maps end,
    sprites = function() return {} end,
    tower = function() return { trainers = { { name = "Ann", class = "LASS" } }, classSprites = { LASS = "SPRITE_LASS" } } end,
    setEvent = function(n, v) events[n] = v end,
    heal = function(only) healed = healed + 1 if only then only.hp = only.maxHp end end,
    knownSpecies = function(id) return id ~= "ANNIHILAPE" end,
    missingSpecies = function(id) return not (opts.caught and opts.caught[id]) end,
    speciesName = function(id) return id end,
    monName = function(mon) return mon.nickname or mon.species or "MON" end,
    givePrize = function(_, id, level)
      if opts.prize == false then return nil end
      save.given = { id = id, level = level }
      return opts.prize or "party"
    end,
    vendor = function(r) r("pokemart", { martType = 11, martId = Rogue.MART }) end,
    seed = function() return 777 end,
    wildPool = function() return { { species = "RATTATA", level = 3 } } end,
    evolve = function(sp) return sp end,
    itemName = function(id) return id end,
    giveItem = function() return true end,
    giveCandy = function() return true end,
    aborted = function() return false end,
    menu = function(_, text, labels) opts.menuText, opts.labels = text, labels return opts.choice or 1 end,
    hasKeyItem = function(name) return opts.items and opts.items[name] or false end,
    extras = function() return opts.extras ~= false end,
    towerBattle = function() return opts.battle or "win" end,
    wildBattle = function() return opts.battle or "win" end,
    bossMember = function() return 3, 4 end,
  }
  local function run(op, row) row.op = op rows[#rows + 1] = row
    if op == "startbattle" then vm.battleOutcome = opts.battle or "win" end
  end
  local co = coroutine.create(fn)
  local answers, n = opts.answers or {}, 0
  local args = { ... }
  local okr, req = coroutine.resume(co, vm, run, env, (table.unpack or unpack)(args))
  local result
  while okr and coroutine.status(co) == "suspended" do
    n = n + 1
    okr, req = coroutine.resume(co, answers[n])
  end
  if not okr then print("scene error: " .. tostring(req)) else result = req end
  return { shown = shown, rows = rows, save = save, events = events, healed = healed, result = result, vm = vm }
end
local function warped(out)
  for i = #out.rows, 1, -1 do
    local r = out.rows[i]
    if r.op == "warpfacing" then return r end
  end
end
local function has(list, text)
  for _, t in ipairs(list) do if t:find(text, 1, true) then return true end end
  return false
end

do
  local out = scene(Rogue.receptionistScene, { answers = { true, false } })
  local s = out.save.gleamingRogue
  ok(s and s.active and s.floor == 1 and not s.bag and s.seed == 777, "the receptionist starts a run without the bag")
  local w = warped(out)
  ok(w and w.group == 9 and w.map == 41 and w.x == 11 and w.y == 2, "to the hallway")
  ok(has(out.shown, "Floor 1 of 10."), "the floor's line")
  ok(out.healed == 1, "the team healed at the start")
  out = scene(Rogue.receptionistScene, { answers = { false } })
  ok(not (out.save.gleamingRogue and out.save.gleamingRogue.active), "no: no run")
  out = scene(Rogue.receptionistScene, { answers = { true }, save = { party = { { isEgg = true } } } })
  ok(has(out.shown, L.noMon), "an egg alone can't battle")
end

-- The Seagallop sailor's menu: one sailor for the ferry and Trial Isle.
do
  local o = { items = { ORANGETICKET = true, OLD_SEA_MAP = true }, choice = 2 }
  local out = scene(Rogue.ferryScene, o)
  eq(table.concat(o.labels, ","), "Shamouti Isle,Faraway Isle,Trial Isle,Cancel", "the places the tickets open, then Trial Isle")
  eq(o.menuText, L.ferryAsk, "the menu's question")
  eq(out.vm.scriptVar, 3, "Faraway Isle: Polished's Old Sea Map question")
  o = { items = { ORANGETICKET = true }, choice = 2 }
  eq(scene(Rogue.ferryScene, o).vm.scriptVar, Rogue.FERRY_TRIAL, "Trial Isle")
  o = { items = { ORANGETICKET = true, MYSTICTICKET = true, OLD_SEA_MAP = true }, choice = 5 }
  eq(scene(Rogue.ferryScene, o).vm.scriptVar, Rogue.FERRY_CANCEL, "Cancel")
  eq(#o.labels, 5, "all three tickets, Trial Isle and Cancel")
  o = { items = { ORANGETICKET = true }, choice = 0 }
  eq(scene(Rogue.ferryScene, o).vm.scriptVar, Rogue.FERRY_CANCEL, "B cancels")
  o = { items = { ORANGETICKET = true }, extras = false }
  out = scene(Rogue.ferryScene, o)
  eq(out.vm.scriptVar, 0, "EXTRAS off: Polished's own sailor")
  ok(o.labels == nil, "EXTRAS off: no menu of the cart's")
  o = { items = {} }
  eq(scene(Rogue.ferryScene, o).vm.scriptVar, Rogue.FERRY_TRIAL, "Trial Isle alone: its yes or no")
  ok(o.labels == nil, "one place: no menu")
  out = scene(Rogue.sailBackScene, { answers = { true } })
  local w = warped(out)
  ok(w and w.group == 19 and w.map == 10 and w.x == 6 and w.y == 5, "back on the gate's pier")
  local sceneRow
  for _, r in ipairs(out.rows) do if r.op == "setmapscene" then sceneRow = r end end
  ok(sceneRow and sceneRow.group == 19 and sceneRow.map == 10 and sceneRow.scene == 1,
    "the gate's arrival scene walks the player in")
end

local function running(kinds, bag, floor)
  local save = { party = { { level = 40, hp = 10, maxHp = 50 } } }
  local s = R.start(save, bag, 777)
  s.floor = floor or 1
  s.doors = kinds
  return save
end

-- The entrance plan (docs/dev/trial-isle-entrance-plan.md, PR 1): the
-- room seen after every warp (env.arrive), a beat, the opponent in by the
-- top door to the mark, the line and the battle, out by the door after a
-- win; nobody walks into a wild room.
local function order(kind, battle)
  local save = running({ kind, "heal", "item" }, false)
  local rows, events = {}, {}
  local out = scene(function(vm, run, env, x)
    env.arrive = function() events[#events + 1] = "arrive" end
    env.wait = function(_, n) events[#events + 1] = "wait" .. n end
    env.moveTo = function(obj, cell) events[#events + 1] = ("move%d:%d,%d"):format(obj, cell[1], cell[2]) end
    env.setMovement = function(key, bytes) rows[key] = bytes end
    local tb = env.towerBattle
    env.towerBattle = function(...)
      vm:showRaw("GREETING")
      events[#events + 1] = "battle"
      return tb(...)
    end
    local wb = env.wildBattle
    env.wildBattle = function(...) events[#events + 1] = "battle" return wb(...) end
    return Rogue.doorScene(vm, run, env, x)
  end, { save = save, answers = { true }, battle = battle }, 5)
  local ops = {}
  for _, r in ipairs(out.rows) do ops[#ops + 1] = r.op .. (r.movement and (":" .. r.movement) or "") end
  return table.concat(ops, ","), table.concat(events, ","), rows, out
end
do
  local ops, events, moves = order("trainer")
  ok(ops:find("warpfacing,appear,applymovement:" .. Rogue.WALK_IN .. ",applymovement:" .. Rogue.WALK_OUT
    .. ",disappear,closetext,warpfacing", 1, true), "a trainer: in, the battle, out, the hallway (" .. ops .. ")")
  ok(events:find("^arrive,wait" .. Rogue.BEAT .. ",move1:4,0,move1:4,2,battle,move1:4,2,arrive$"),
    "a trainer: the fade-in, the beat, from the door to the mark (" .. events .. ")")
  eq(#moves[Rogue.WALK_IN], 3, "two steps and the end")
  eq(moves[Rogue.WALK_IN][1], Rogue.STEP + Rogue.STEP_DOWN, "steps down")
  eq(moves[Rogue.WALK_OUT][1], Rogue.STEP + Rogue.STEP_UP, "steps up")
  ops = order("trainer", "lose")
  ok(ops:find("applymovement:" .. Rogue.WALK_IN, 1, true) and not ops:find(Rogue.WALK_OUT, 1, true),
    "a loss: nobody walks out (" .. ops .. ")")
  ops, events = order("boss")
  ok(ops:find("appear,applymovement:" .. Rogue.WALK_IN .. ",winlosstext", 1, true)
    and ops:find("reloadmap,applymovement:" .. Rogue.WALK_OUT .. ",disappear", 1, true),
    "the boss: in, the battle, out (" .. ops .. ")")
  ok(events:find("move1:4,2,wait" .. Rogue.BOSS_BEAT, 1, true), "the boss stands at the mark a moment (" .. events .. ")")
  local _, _, _, bossOut = order("boss")
  local class = R.bossPick(777, 1)
  local wl
  for _, r in ipairs(bossOut.rows) do if r.op == "winlosstext" then wl = r end end
  ok(has(bossOut.shown, L.bosses[class][1]), "the boss's own greeting (" .. class .. ")")
  eq(wl and wl.winText, Rogue.key("bossWin:" .. class), "the boss's own winning line")
  local _, out
  ops, _, _, out = order("wild")
  ok(not ops:find("appear", 1, true) and has(out.shown, L.wild), "a wild room: nobody walks in, its line (" .. ops .. ")")
end

do
  local save = running({ "trainer", "heal", "item" }, false)
  local out = scene(Rogue.doorScene, { save = save, answers = { true } }, 5)
  local s = save.gleamingRogue
  ok(s.floor == 2 and save.cartBattlePoints == 4 and s.active, "a trainer beaten without the bag: 4 BP, floor 2")
  ok(out.events[Rogue.FIRST_EVENT] == true and out.events[Rogue.FIRST_EVENT + 1] == true,
    "nobody there on arrival, the balls hidden")
  local w = warped(out)
  ok(w and w.map == 41, "back to the hallway")
  save = running({ "trainer", "heal", "item" }, true)
  out = scene(Rogue.doorScene, { save = save, answers = { true }, battle = "lose" }, 5)
  s = save.gleamingRogue
  ok(not s.active and s.last.how == "lost" and s.last.floor == 1, "a loss ends the run")
  w = warped(out)
  ok(w and w.map == 40 and w.x == 10 and w.y == 8, "to the lobby")
  ok(has(out.shown, "You reached\vfloor 1."), "the floor reached")
  ok(out.healed >= 1, "healed")
  save = running({ "trainer", "heal", "item" }, true)
  out = scene(Rogue.doorScene, { save = save, answers = { true } }, 9)
  ok(out.healed == 1 and save.gleamingRogue.floor == 2 and (save.cartBattlePoints or 0) == 0, "the heal room")
  save = running({ "trainer", "heal", "item" }, true)
  out = scene(Rogue.doorScene, { save = save, answers = { true }, choice = 2 }, 13)
  ok((has(out.shown, " got\n") or has(out.shown, "Candy Jar")) and save.gleamingRogue.floor == 2, "the item room")
  ok(out.events[Rogue.FIRST_EVENT + 1] == false and out.events[Rogue.FIRST_EVENT] == true, "the balls shown")
  save = running({ "wild", "heal", "item" }, true)
  out = scene(Rogue.doorScene, { save = save, answers = { true }, battle = "run" }, 5)
  ok(save.gleamingRogue.floor == 2 and (save.cartBattlePoints or 0) == 0, "a wild mon run from: no points")
  save = running({ "trainer", "heal", "item" }, true)
  out = scene(Rogue.doorScene, { save = save, answers = { false } }, 5)
  ok(save.gleamingRogue.floor == 1 and not warped(out), "no: the player stays")
  out = scene(Rogue.doorScene, { save = save, answers = {} }, 7)
  ok(has(out.shown, L.shut), "a shut door")
end

do
  local save = running({ "boss" }, true, 5)
  local out = scene(Rogue.doorScene, { save = save, answers = { true } }, 9)
  local ops = {}
  for _, r in ipairs(out.rows) do ops[#ops + 1] = r.op end
  local seq = table.concat(ops, " ")
  ok(seq:find("loadtrainer loadvar startbattle reloadmap", 1, true), "the boss: loadtrainer, CANLOSE, the battle, reloadmap")
  local lt
  for _, r in ipairs(out.rows) do if r.op == "loadtrainer" then lt = r end end
  ok(lt and lt.class == 4 and lt.member == 3, "the leader's class, the cart's member")
  ok(save.cartBattlePoints == 5 and save.gleamingRogue.floor == 6, "boss 5: 5 BP, floor 6")
  save = running({ "boss" }, false, 10)
  out = scene(Rogue.doorScene, { save = save, answers = { true } }, 9)
  local s = save.gleamingRogue
  ok(not s.active and s.wins == 1 and s.noBag == 1 and save.cartBattlePoints == 20, "boss 10 without the bag: won, 20 BP")
  ok(has(out.shown, L.won), "the win's line")
end

-- Phase 15, PR 6: the ??? rooms and the prize.
do
  local counts, n = {}, 0
  for seed = 1, 3000 do
    local k = R.mysteryKind(seed, 3, 2)
    counts[k] = (counts[k] or 0) + 1
    n = n + 1
  end
  for kind, want in pairs({ vendor = 25, hard = 25, strong = 20, trainee = 15, empty = 15 }) do
    local share = 100 * (counts[kind] or 0) / n
    ok(math.abs(share - want) < 3, ("??? %s near its weight (%.1f%%)"):format(kind, share))
  end
  eq(R.mysteryKind(5, 3, 2), R.mysteryKind(5, 3, 2), "the same ??? from the same seed, floor and door")
  eq(R.LABELS.mystery, "???", "the hallway calls it ???")
  eq(R.points("hard", 3, true), 4, "a hard trainer: twice a trainer")
  eq(R.points("strong", 3, false), 4, "a strong wild without the bag: twice twice")
  eq(R.hardSize(2), 4, "the hard trainer: a mon more (floors 1-4)")
  eq(R.hardSize(8), 5, "and on 6-9")
  eq(R.hardTier(9), 3, "the top tier at most")
  eq(R.hardEvs(1), 64, "three floors of EVs more")
  eq(R.strongLevel(40, 4), 44, "the strong wild: five levels over a wild")
  local choices = R.prizeChoices(9, function(id) return id ~= "ANNIHILAPE" end)
  eq(#choices, 3, "three prizes")
  ok(choices[1] ~= choices[2] and choices[2] ~= choices[3] and choices[1] ~= choices[3], "distinct")
  local skipped = true
  for seed = 1, 200 do
    for _, id in ipairs(R.prizeChoices(seed, function(x) return x ~= "ANNIHILAPE" end)) do
      if id == "ANNIHILAPE" then skipped = false end
    end
  end
  ok(skipped, "a species the cache lacks never offered")
  -- The starters: the third choice while the Pokedex lacks one.
  local known = function(x) return x ~= "ANNIHILAPE" end
  local plain = R.prizeChoices(9, known)
  local with = R.prizeChoices(9, known, function() return true end)
  ok(with[1] == plain[1] and with[2] == plain[2], "the first two prizes are the draw's own")
  ok(R.STARTER[with[3]] and #with == 3, "the third is a starter (" .. tostring(with[3]) .. ")")
  local seen, kinds = {}, 0
  for seed = 1, 300 do
    local id = R.prizeChoices(seed, known, function() return true end)[3]
    if not seen[id] then seen[id], kinds = true, kinds + 1 end
  end
  eq(kinds, #R.STARTERS, "every starter comes up")
  for seed = 1, 50 do
    eq(R.prizeChoices(seed, known, function(x) return x == "TOTODILE" end)[3], "TOTODILE", "only the one not caught")
  end
  local none = R.prizeChoices(9, known, function() return false end)
  ok(none[3] == plain[3] and not R.STARTER[none[3]], "all six caught: the three of the pool")
  ok(not R.STARTER[R.prizeChoices(9, function(x) return known(x) and x ~= "TOTODILE" end,
    function(x) return x == "TOTODILE" end)[3]], "a starter the cache lacks is never offered")
  -- Each ??? room through its door.
  local function mystery(kind, opts)
    local save = running({ "mystery", "heal", "item" }, not (opts and opts.bag == false))
    local mk = R.mysteryKind
    R.mysteryKind = function() return kind end
    local o = { save = save, answers = { true } }
    for k, v in pairs(opts or {}) do o[k] = v end
    local out = scene(Rogue.doorScene, o, 5)
    R.mysteryKind = mk
    return out, save
  end
  local out, save = mystery("vendor")
  local mart
  for _, r in ipairs(out.rows) do if r.op == "pokemart" then mart = r end end
  ok(mart and mart.martId == Rogue.MART and has(out.shown, "merchant"), "the vendor: his BP mart")
  ok(save.gleamingRogue.floor == 2 and (save.cartBattlePoints or 0) == 0, "the vendor: on up, no points")
  ok(out.events[Rogue.FIRST_EVENT] == true, "the vendor not there on arrival (" .. tostring(out.events[Rogue.FIRST_EVENT]) .. ")")
  local ops = {}
  for _, r in ipairs(out.rows) do ops[#ops + 1] = r.op .. (r.movement and (":" .. r.movement) or "") end
  local list = table.concat(ops, ",")
  ok(list:find("appear,applymovement:" .. Rogue.WALK_IN .. ",pokemart", 1, true),
    "the vendor walks in before his mart (" .. list .. ")")
  out, save = mystery("hard")
  ok(has(out.shown, L.hard) and save.cartBattlePoints == 4 and save.gleamingRogue.floor == 2, "the hard trainer: 4 BP")
  out, save = mystery("hard", { bag = false })
  eq(save.cartBattlePoints, 8, "the hard trainer without the bag: 8 BP")
  out, save = mystery("strong")
  ok(has(out.shown, L.strong) and save.cartBattlePoints == 2, "the strong wild: 2 BP")
  out, save = mystery("strong", { battle = "lose" })
  ok(not save.gleamingRogue.active and has(out.shown, L.lost), "a strong wild lost: the run over")
  out, save = mystery("trainee")
  ok(has(out.shown, "trainee") and save.party[1].hp == 50 and out.healed == 1, "the trainee: the one mon healed")
  ok(has(out.shown, "fully healed"), "her line")
  out, save = mystery("empty")
  ok(has(out.shown, L.empty) and save.gleamingRogue.floor == 2, "the empty room")
  ok(out.events[Rogue.FIRST_EVENT] == true, "nobody there")
  -- The prize on floor 10.
  save = running({ "boss" }, true, 10)
  out = scene(Rogue.doorScene, { save = save, answers = { true }, choice = 2 }, 9)
  local s = save.gleamingRogue
  ok(save.given and save.given.level == 10 and save.given.id == (s.prizeChoices or {})[2] or (save.given and not s.prize),
    "the prize: the second of three at L10")
  ok(not s.prize and has(out.shown, " received\n"), "taken")
  save = running({ "boss" }, true, 10)
  scene(Rogue.doorScene, { save = save, answers = { true }, choice = 3 }, 9)
  ok(save.given and R.STARTER[save.given.id] and save.given.level == 10, "the third prize: a starter at L10")
  save = running({ "boss" }, true, 10)
  out = scene(Rogue.doorScene, { save = save, answers = { true }, prize = "box" }, 9)
  ok(has(out.shown, "the PC."), "a full party: to the PC")
  save = running({ "boss" }, true, 10)
  out = scene(Rogue.doorScene, { save = save, answers = { true }, prize = false }, 9)
  s = save.gleamingRogue
  ok(s.prize and #s.prizeChoices == 3 and has(out.shown, L.prizeKeep), "no room anywhere: kept")
  local kept = table.concat(s.prizeChoices, ",")
  out = scene(Rogue.receptionistScene, { save = save, answers = {}, prize = false })
  ok(has(out.shown, L.prizeWait) and out.result == "kept" and table.concat(s.prizeChoices, ",") == kept,
    "the receptionist: still waiting, the same three")
  out = scene(Rogue.receptionistScene, { save = save, answers = { false } })
  ok(not s.prize and save.given and has(out.shown, L.hello), "then taken, and the challenge offered")
end

do
  local save = running({ "trainer", "heal", "item" }, true)
  save.gleamingRogue.bp = 6
  local out = scene(Rogue.clerkScene, { save = save, answers = { true } })
  ok(not save.gleamingRogue.active and save.gleamingRogue.last.how == "quit", "the clerk: quit")
  ok(has(out.shown, "You earned 6 BP."), "what was earned")
  save = running({ "trainer", "heal", "item" }, true)
  out = scene(Rogue.clerkScene, { save = save, answers = { false } })
  ok(save.gleamingRogue.active, "the clerk: stay")
end

-- ------------------------------------------------------------ the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/maps.lua")
if f then
  f:close()
  local M = dofile(root .. "/data/generated/maps.lua")
  local TS = dofile(root .. "/data/generated/tilesets.lua")
  local P = dofile(root .. "/data/generated/pokemon.lua")
  local I = dofile(root .. "/data/generated/items.lua")
  local TR = dofile(root .. "/data/generated/trainers.lua")
  local E = dofile(root .. "/data/generated/encounters.lua")
  local BT = dofile(root .. "/data/generated/battle_tower.lua")
  local SP = dofile(root .. "/data/generated/sprites.lua")
  for _, row in ipairs(R.VENDOR) do ok(I[row[1]] or (I.items and I.items[row[1]]), "the vendor's " .. row[1]) end
  local known = 0
  for _, id in ipairs(R.PRIZES) do if P[id] or (P.pokemon and P.pokemon[id]) then known = known + 1 end end
  ok(known >= 20, ("the prize list in the cache (%d of %d)"):format(known, #R.PRIZES))
  local Map = require("src.world.gen2.Map")
  local baseColl = TS[Rogue.TILESET].collision
  local before = {}
  for b, quad in ipairs(baseColl) do before[b] = table.concat(quad, ",") end
  local scripts, text = dofile(root .. "/data/generated/scripts.lua"), {}
  local parts = Rogue.ferryParts(M, scripts)
  ok(parts, "Polished's Seagallop sailor read")
  local router = parts and scripts[parts.router]
  local added = Rogue.install(M, scripts, text, SP, TS)
  ok(added >= 8, "the people on the maps (" .. added .. ")")
  local sailors = 0
  for _, o in ipairs(M[Rogue.GATE].objects) do if o.sprite == "SPRITE_SAILOR" then sailors = sailors + 1 end end
  eq(sailors, 1, "one sailor in Vermilion's ferry gate")
  if parts then
    local rows = scripts[parts.router]
    eq(rows[1].op, Rogue.OP, "the router asks the cart first")
    eq(scripts[Rogue.key("ferry:polished")], router, "Polished's router kept")
    eq(rows[#rows].op .. ":" .. rows[#rows].script, "sjump:" .. Rogue.key("ferry:polished"), "then Polished's own")
    for i, row in ipairs(Rogue.FERRY) do
      local target
      for _, r in ipairs(rows) do if r.op == "ifequal" and r.value == i then target = r.script end end
      local warpsTo
      for _, r in ipairs(scripts[target] or {}) do if r.op == "warp" then warpsTo = r.mapName end end
      eq(warpsTo, row.map, row.label .. ": Polished's question and warp")
      eq(scripts[target][1].op, "writetext", row.label .. ": asks first")
    end
    local trial = scripts[Rogue.key("ferry:trial")]
    ok(trial and trial[4].op == "scall" and trial[4].script == parts.departure, "Trial Isle: Polished's departure")
    ok(trial and trial[5].op == "warpfacing" and trial[5].group == M[Rogue.ISLE].group
      and trial[5].x == Rogue.AT.isleLanding[1], "then the isle's shore")
    ok(text[Rogue.key("ferry:trial")], "Trial Isle's question")
    eq(scripts[parts.refused][1].op, "jumpopenedtext", "Cancel: Polished's \"Come again!\"")
    Rogue.installFerry(M, scripts, text)
    eq(scripts[Rogue.key("ferry:polished")], router, "installed once")
  end
  eq(Rogue.makeMaps(M, TS), 0, "made once")
  local same = true
  for b, quad in ipairs(baseColl) do if table.concat(quad, ",") ~= before[b] then same = false end end
  ok(same, "the tower's own tileset untouched")
  local numbers = {}
  for id, def in pairs(M) do
    local k = def.group .. ":" .. def.map
    if numbers[k] then ok(false, ("%s and %s share %s"):format(id, numbers[k], k)) end
    numbers[k] = id
  end
  for _, spec in ipairs(Rogue.MAPS) do
    local def = M[spec.id]
    ok(def and def.source == "cart:" .. spec.template, spec.id .. " made from " .. spec.template)
    eq(def.landmark, M.VERMILION_CITY.landmark, spec.id .. ": Vermilion's landmark")
    for _, w in ipairs(def.warps) do
      local dest = M[w.destMap]
      ok(dest and dest.warps[w.destWarp] and w.destGroup == dest.group and w.destMapNum == dest.map,
        ("%s warp at %d,%d leads to %s %s"):format(spec.id, w.x, w.y, tostring(w.destMap), tostring(w.destWarp)))
    end
  end
  eq(#M[Rogue.HALL].warps, 0, "the hallway has no warp")
  eq(#M[Rogue.LOBBY].warps, 2, "the lobby: its two front doors")
  ok(M[Rogue.ISLE].warps[1].destMap == Rogue.LOBBY and M[Rogue.LOBBY].warps[1].destMap == Rogue.ISLE,
    "island and lobby lead to each other")
  local function coll(id, x, y)
    local def = M[id]
    local ts = TS[def.tileset]
    local block, quarter = Rogue.cellQuarter(def, x, y)
    return ts.collision[block + 1][quarter]
  end
  local function floor(id, x, y)
    local def = M[id]
    return x >= 0 and y >= 0 and x < def.width * 2 and y < def.height * 2
      and Map.defIsWalkableCell(def, TS[def.tileset], x, y)
  end
  eq(coll(Rogue.ISLE, 27, 13), 0x71, "the building's door")
  eq(coll(Rogue.ISLE, 28, 13), 0x71, "the building's door, right")
  local A = Rogue.AT
  ok(floor(Rogue.ISLE, A.isleLanding[1], A.isleLanding[2]), "the island's landing is floor")
  ok(floor(Rogue.ISLE, A.isleSailor[1], A.isleSailor[2]), "the island's sailor on floor")
  ok(floor(Rogue.GATE, A.gateLanding[1], A.gateLanding[2]), "the gate's landing is floor")
  eq(M[Rogue.HALL].tileset, Rogue.VARIANT, "the hallway on the variant")
  for _, x in ipairs(Rogue.DOOR_CELLS) do
    eq(coll(Rogue.HALL, x, 0), Rogue.COLL_WALL, "hallway door at x " .. x .. " is a wall")
  end
  eq(coll(Rogue.HALL, 11, 1), Rogue.COLL_WALL, "the elevator is a wall")
  eq(coll(Rogue.LOBBY, 10, 0), Rogue.COLL_WALL, "the lobby's elevator is a wall")
  eq(coll(Rogue.LOBBY, 0, 7), Rogue.COLL_WALL, "the lobby's stairs are a wall")
  eq(coll(Rogue.LOBBY, 10, 15), 0x70, "the lobby's front door")
  ok(floor(Rogue.ROOM, A.roomLanding[1], A.roomLanding[2]), "the room's landing is floor")
  ok(floor(Rogue.HALL, A.hallLanding[1], A.hallLanding[2]), "the hallway's landing is floor")
  ok(floor(Rogue.LOBBY, A.lobbyLanding[1], A.lobbyLanding[2]), "the lobby's landing is floor")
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
  local hall = reach(Rogue.HALL, A.hallLanding)
  for _, x in ipairs(R.DOOR_X) do ok(hall[x .. ",1"], "the door at x " .. x .. " is reached") end
  ok(hall["12,2"], "the hallway's clerk is reached")
  local lobby = reach(Rogue.LOBBY, { 10, 14 })
  ok(lobby["10,8"], "the receptionist is reached from the front door")
  ok(lobby["6,10"], "the nurse is reached over the counter")
  ok(lobby["9,8"], "the records sign is reached")
  local isle = reach(Rogue.ISLE, A.isleLanding)
  ok(isle["27,14"] and isle["29,16"], "the island's door and sign reached from the landing")
  ok(scripts[Rogue.key("door:9")] and scripts[Rogue.key("receptionist")] and text[Rogue.key("lost")], "the scripts and lines")

  -- The bosses, the wild pool, the items, the tower's sets.
  -- Cap's and Laser's classes go in at boot (Rivals.prepare).
  Rivals.prepare(TR)
  for floor2, list in pairs(R.BOSSES) do
    for _, id in ipairs(list) do
      local c = TR.classes[id]
      ok(c and c.trainers and (c.trainers[2] or c.trainers[1]) and Rogue.BOSS_SPRITES[id]
        and SP[Rogue.BOSS_SPRITES[id]], ("boss %s (floor %d): a team and a sprite"):format(id, floor2))
    end
  end
  local pool = R.wildPool(E)
  ok(#pool > 100, "the wild pool (" .. #pool .. " species)")
  local bad = 0
  for _, p in ipairs(pool) do if R.LEGENDARY[p.species] or not P[p.species] then bad = bad + 1 end end
  eq(bad, 0, "no legendary, every species known")
  local orange = {}
  for id, region in pairs(E.regions) do if region == "ORANGE" then orange[id] = true end end
  for _, kind in ipairs({ "R.ITEMS.low", "R.ITEMS.high" }) do
    local list = kind == "R.ITEMS.low" and R.ITEMS.low or R.ITEMS.high
    for _, id in ipairs(list) do
      ok(Rogue.CANDY_KIND[id] or (I.items or I)[id], kind .. ": " .. id .. " is an item")
    end
  end
  local picks = R.setPicks(BT.tiers, 5, 8, 4, R.tier(8))
  eq(#picks, 4, "four tower sets on floor 8")
  local sp = {}
  for _, p in ipairs(picks) do
    local set = BT.tiers[p.tier + 1][p.index + 1]
    ok(set and not sp[set.species], "a distinct set")
    if set then sp[set.species] = true end
  end
  ok(#BT.trainers > 100, "the tower's trainers")
  for _, t in ipairs(BT.trainers) do
    if not (BT.classSprites[t.class] and SP[BT.classSprites[t.class]]) then
      ok(false, "a sprite for " .. t.class)
      break
    end
  end
else
  print("(no POKEPORT_POLISHED_CACHE: the ROM's data is not checked)")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
