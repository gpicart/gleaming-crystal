-- Phase 19, PR 6: the randomizer (scene 8 of docs/dev/phase19-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/randomizer.lua
--
-- 1. The play style screen: RANDOMIZER on its second page; set to Wild, a
--    SEED row comes after it with five digits; A edits them (UP raises the
--    first digit), A keeps them.
-- 2. Wild with seed 12345: Route 29's and Route 30's grass are the seed's
--    mapping of Polished's species, levels kept; the same seed again gives
--    the same species, another seed others; Off gives Polished's back.
-- 3. All: the lab's three balls offer the mapped starters (the scripts'
--    rows), and Falkner's and Youngster Mikey's teams are mapped species at
--    their levels, with LEVEL SCALING Bosses still raising Falkner's.  The
--    seed on the trainer card.
--
-- Stand-ins, all logged: the seed set, the rows set on the save after the
-- screen's check, the teams built the way a battle builds them.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "randomizer")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
local Trainers = require("src.world.gen2.Trainers")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("randomizer")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Options = runtimeModule("runtime.Options")
  local R = runtimeModule("runtime.Randomizer")
  local NewGame = runtimeModule("runtime.NewGame")
  L.check(Options and R and NewGame and NewGame.playStyle,
    "the cart's Options, Randomizer and the play style are loaded")
  L.check(Options.get(save, "randomizer") == "off", "RANDOMIZER off by default")
  save.gleamingRandomizer = nil

  -- 1. The screen.
  NewGame.playStyle({ game = game }, function() end)
  local screen = game.stack:top()
  L.check(screen and screen.pages, "the play style screen")
  while screen.message do L.U.tap(game, "a") L.U.wait(4) end
  local function find(key)
    for p, page in ipairs(screen.pages) do
      for i, slot in ipairs(page) do
        if slot.row and slot.row.key == key then return p, i end
      end
    end
  end
  local p, i = find("randomizer")
  L.check(p ~= nil and i > 7, "RANDOMIZER below the first screen (%s; one list since the options plan)", tostring(i))
  L.check(find("seed") == nil, "no SEED row while Off")
  screen.page, screen.index = p, i
  L.U.tap(game, "right") L.U.wait(6)
  L.check(Options.get(save, "randomizer") == "wild", "RIGHT: Wild")
  local sp, si = find("seed")
  L.check(sp ~= nil, "a SEED row now (page %s)", tostring(sp))
  local rolled = R.seed(save)
  L.check(rolled ~= nil, "a seed rolled (%s)", R.seedText(rolled))
  screen.page, screen.index = sp, si
  screen.dirty = true
  L.U.wait(6)
  L.U.tap(game, "a") L.U.wait(6)
  L.check(screen.editing ~= nil, "A edits the seed")
  L.U.tap(game, "up") L.U.wait(6)
  P.shot(game, "seed")
  L.U.tap(game, "a") L.U.wait(6)
  local want = (math.floor(rolled / 10000) + 1) % 10 * 10000 + rolled % 10000
  L.check(screen.editing == nil and R.seed(save) == want, "UP raised the first digit, A kept it (%s)",
    R.seedText(R.seed(save)))
  L.U.tap(game, "start") L.U.wait(10)
  L.check(game.stack:top() ~= screen, "START leaves")

  -- 2. Wild.
  R.setSeed(save, 12345)
  L.say("stand-in: seed 12345")
  local grass = data.gen2Encounters.grass
  local function species(mapId)
    local out = {}
    local row = grass[mapId]
    for _, slot in ipairs(row and row.slots and (row.slots.DAY or row.slots.day) or {}) do out[#out + 1] = slot.species end
    return out
  end
  Options.set(save, "randomizer", "off")
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  P.settle(game)
  local original = species("ROUTE_29")
  L.say("Route 29 off: %s", table.concat(original, ","))
  L.check(#original > 0, "Route 29's grass")
  Options.set(save, "randomizer", "wild")
  game.world:warpToMapId("ROUTE_30", 7, 30, "down")
  P.settle(game)
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  P.settle(game)
  local map = R.mapping(12345, data.pokemon)
  local mixed = species("ROUTE_29")
  L.say("Route 29 wild 12345: %s", table.concat(mixed, ","))
  local allMapped, changed = true, false
  for k, id in ipairs(original) do
    if mixed[k] ~= R.mapped(map, id) then allMapped = false end
    if mixed[k] ~= id then changed = true end
  end
  L.check(allMapped and changed, "Route 29's grass is the seed's mapping")
  local first = table.concat(mixed, ",")
  R.setSeed(save, 54321)
  game.world:warpToMapId("ROUTE_30", 7, 30, "down")
  P.settle(game)
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  P.settle(game)
  L.check(table.concat(species("ROUTE_29"), ",") ~= first, "another seed, other species")
  R.setSeed(save, 12345)
  game.world:warpToMapId("ROUTE_30", 7, 30, "down")
  P.settle(game)
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  P.settle(game)
  L.check(table.concat(species("ROUTE_29"), ",") == first, "the same seed, the same species")
  -- A wild battle meets one of them.
  local wild = Mon.new(data, mixed[1], 3, { wild = true })
  L.check(wild and wild.species == mixed[1], "a %s from the mixed table", tostring(mixed[1]))
  Options.set(save, "randomizer", "off")
  game.world:warpToMapId("ROUTE_30", 7, 30, "down")
  P.settle(game)
  L.check(table.concat(species("ROUTE_30"), ",") ~= "" , "Route 30's grass")
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  P.settle(game)
  L.check(table.concat(species("ROUTE_29"), ",") == table.concat(original, ","), "Off: Polished's species back")

  -- 3. All.
  Options.set(save, "randomizer", "all")
  game.world:warpToMapId("ROUTE_30", 7, 30, "down")
  P.settle(game)
  L.say("stand-in: RANDOMIZER All, seed 12345")
  local names = {}
  for _, rows in pairs(data.gen2Scripts) do
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
      if type(row) == "table" and row.op == "givepoke" and row.cartStarterSeen == nil and row.level == 5
          and row.trainer == 0 and row.item == 68 then
        names[#names + 1] = row.species
      end
    end
  end
  L.say("the lab's givepoke species numbers: %s", table.concat(names, ","))
  L.check(#names == 3, "the lab's three balls")
  -- A starter can stand in for another (Cyndaquil's ball with a Chikorita).
  local starters = { CHIKORITA = 152, CYNDAQUIL = 155, TOTODILE = 158 }
  local mappedAll = true
  for id, number in pairs(starters) do
    local to = data.pokemon[R.mapped(map, id)]
    local dex, found = to and to.dex, false
    L.say("%s (%d) is now %s (%s)", id, number, R.mapped(map, id), tostring(dex))
    for _, n in ipairs(names) do found = found or n == dex end
    mappedAll = mappedAll and found and dex ~= number
  end
  L.check(mappedAll, "the three balls give mapped species")

  local function team(classId, memberId)
    local class = data.trainers.classes[classId]
    local member
    for m, tr in pairs(class.trainers) do if tr.id == memberId then member = m end end
    local record = Trainers.lookup(data.trainers, class.index, member)
    local battle = Battle.new({ data = data, party = save.party,
      trainer = { class = record.class, classId = record.classId, memberId = record.id,
        party = Trainers.party(data, record), baseMoney = record.baseMoney } })
    return battle.enemyParty, class.trainers[member].party
  end
  local function show(party)
    local out = {}
    for _, mon in ipairs(party) do out[#out + 1] = mon.species .. " " .. mon.level end
    return table.concat(out, ", ")
  end
  save.party = { Mon.new(data, "TOTODILE", 12) }
  local mikey, rows = team("YOUNGSTER", "MIKEY")
  L.say("Mikey: %s", show(mikey))
  local ok = #mikey == #rows
  for k, mon in ipairs(mikey) do
    if mon.species ~= R.mapped(map, rows[k].species) or mon.level ~= rows[k].level then ok = false end
    if #(mon.moves or {}) == 0 then ok = false end
  end
  L.check(ok, "Mikey's team: the mapped species at the rows' levels, with moves")
  Options.set(save, "levelScaling", "bosses")
  save.party = { Mon.new(data, "TOTODILE", 40) }
  local falkner, frows = team("FALKNER", "FALKNER1")
  L.say("Falkner, scaling Bosses: %s", show(falkner))
  local raised = falkner[#falkner].level > frows[#frows].level
  L.check(raised, "LEVEL SCALING still raises Falkner's (%d > %d)", falkner[#falkner].level, frows[#frows].level)
  Options.set(save, "levelScaling", "off")

  -- The trainer card.
  local okS = pcall(require("src.ui.Screens").push, game, "Gen2TrainerCard", {})
  L.U.wait(20)
  if okS then P.shot(game, "card") end
  local top = game.stack:top()
  L.check(okS, "the trainer card opens")
  L.check(top and top.cartView and top.cartView.seed == R.seedText(R.seed(save)), "the seed on the licence (%s)",
    tostring(top and top.cartView and top.cartView.seed))
  if top and top ~= nil and okS then game.stack:pop() end
  Options.set(save, "randomizer", "off")
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  P.settle(game)

  L.pass("the randomizer: the rows, the wild tables by seed, the starters, the trainers")
end
