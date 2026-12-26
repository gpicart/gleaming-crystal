-- Phase 15, PR 5: Trial Isle, first part (docs/dev/phase15-plan.md;
-- cart/runtime/Rogue.lua, cart/runtime/rogue/Rules.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/rogue.lua
--
-- 1. The sailor in Vermilion's ferry gate sails to Trial Isle; into the
--    building by its door.
-- 2. A run with the bag: a trainer, a wild mon, an item, a heal, the floor 5
--    boss; the points paid room by room; saved in a hallway and resumed on
--    the same floor with the same doors; floors 6 to 9 and the floor 10
--    boss: won, and the records.
-- 3. A run without the bag lost on floor 1: the lobby, healed, the line.
-- 4. A run quit at the hallway's clerk.
-- 5. The sailor back to Vermilion.
-- Every room (since the entrance plan, docs/dev/trial-isle-entrance-plan.md,
-- PR 1): the room seen after the fade-in, empty; the opponent walks in by
-- the top door to the mark before the line, and out after a win.
--
-- Stand-ins, all logged: the party (strong, then weak for the loss), the
-- doors of each floor (the kind each step needs), the party's HP before the
-- heal room and after the floor 5 boss, the warp into the ferry gate, the
-- bosses 15 levels down.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "rogue")
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

-- Chain mode's lent team is trained to the full (DVs and stat experience):
-- the battles' rolls there are not the stand-in run's, and the driver
-- picks moves, it does not play (the first try lost floor 6's trainer).
local TRAINED = false

local function strong(data, level)
  local team = {
    { "TYPHLOSION", { "FLAMETHROWER", "EARTHQUAKE", "CRUNCH", "THUNDERPUNCH" } },
    { "FERALIGATR", { "SURF", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
    { "TYRANITAR", { "CRUNCH", "EARTHQUAKE", "STONE_EDGE", "FIRE_PUNCH" } },
    { "MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "KNOCK_OFF", "BULLET_PUNCH" } },
    { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" } },
    { "STARMIE", { "SURF", "THUNDERBOLT", "ICE_BEAM", "PSYCHIC_M" } },
  }
  local party = {}
  for i, t in ipairs(team) do
    local m = Mon.new(data, t[1], level)
    m.moves = {}
    for j, id in ipairs(t[2]) do m.moves[j] = mv(id, 40) end
    if TRAINED then
      m.dvs = { attack = 15, defense = 15, speed = 15, special = 15 }
      m.statExp = { hp = 65535, attack = 65535, defense = 65535, speed = 65535, special = 65535 }
      Mon.refreshStats(m, data)
      m.hp = m.maxHp
    end
    party[i] = m
  end
  return party
end

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("rogue")
  L.U.wait(30)
  local save, data = game.save, game.data
  L.check(game.world and game.world.map, "the world is up")
  local Rogue = module("runtime.Rogue", "doorScene")
  L.check(Rogue, "the cart's Rogue is loaded")
  local R = Rogue.R
  local function at(id) return game.world.map.id == id end
  local function rogue() return save.gleamingRogue or {} end
  P.input = function() if game.world.choicebox then return "a" end end
  -- Chain mode (phase 32, the long run's extras): the run's save, walked
  -- to the ferry gate; the party is lent (levels on a level: the team at
  -- 60) and the run's points come back after.
  local chained = L.start(game, "rogue", {
    badges = { "ZEPHYR" }, party = 1, settle = W.settle, set = function() end,
  })
  save = game.save
  TRAINED = chained
  L.lendParty(game, chained and "the team at L60, fully trained" or "the team at L60", function() game.save.party = strong(data, 60) end)
  local pointsBefore = chained and (save.cartBattlePoints or 0) or 0
  L.check(not chained or save.gleamingRogue == nil, "no Trial Isle records in the run yet")
  save.gleamingRogue = nil
  save.cartBattlePoints = 0
  P.smartMoves = true
  L.say("stand-in: no Trial Isle records, 0 BP")
  -- The driver picks moves, it does not play: the bosses come 15 levels
  -- down, so both are beaten.
  local env = Rogue.state.env
  -- Chain mode: the trainers 15 levels down too (the run's rolls are not
  -- the stand-in run's; a lost room ends the run before the floor's check).
  local towerBattle = env.towerBattle
  if chained then
    env.towerBattle = function(vm, plan, level, ...)
      return towerBattle(vm, plan, level - 15, ...)
    end
    L.say("stand-in: the floors' trainers 15 levels down")
  end
  local bossMember = env.bossMember
  env.bossMember = function(class, target)
    L.say("stand-in: %s at L%d instead of L%d", class, target - 15, target)
    return bossMember(class, target - 15)
  end

  local function into(map, x, y)
    game.world:warpToMapId(map, x, y, "up"); P.settle(game)
    L.check(at(map), "on %s (%s)", map, game.world.map.id)
  end
  local function talk(x, y, label)
    local m = P.mark()
    P.talkAt(game, x, y, label)
    P.settle(game)
    return P.joined(P.since(m))
  end
  local function doors(list, label)
    local s = rogue()
    s.doors = list
    L.say("stand-in: floor %d's doors %s (%s)", s.floor or 0, table.concat(list, ", "), label)
  end
  -- The room as the player sees it (the entrance plan, PR 1): `seen` is
  -- what was there on the first frame after the fade-in, `atLine` where
  -- the opponent stood when the room's first line came up, `last` whether
  -- he was still there on the room's last frame.
  local seen
  local function watcher(inner)
    return function(top)
      local w = game.world
      if w and w.map and w.map.id == Rogue.ROOM and not w.battle and not w.battleActive then
        local opp = w:objectEntity(Rogue.OPPONENT + 1)
        local cell = opp and (opp.cellX .. "," .. opp.cellY) or nil
        if not w.mapSetup then
          if seen.arrival == false then seen.arrival = cell or "nobody" end
          local text = w.lastText
          if text and text ~= seen.doorText and seen.atLine == nil and seen.arrival then
            seen.atLine, seen.line = cell or "nobody", text
          end
          seen.last = cell or "nobody"
        end
      elseif w and w.map and w.map.id ~= Rogue.ROOM and seen.arrival == false and w.lastText then
        seen.doorText = w.lastText
      end
      return inner and inner(top)
    end
  end
  local function door(x, label)
    local bp = save.cartBattlePoints or 0
    local floor = rogue().floor
    seen = { arrival = false }
    local input = P.input
    P.input = watcher(input)
    local text = talk(x, 0, label)
    P.input = input
    L.say("%s: on arrival %s, at the line %s (%s), at the end %s", label, tostring(seen.arrival),
      tostring(seen.atLine), tostring(seen.line and seen.line:gsub("\n", " ")), tostring(seen.last))
    return text, (save.cartBattlePoints or 0) - bp, floor
  end
  -- Somebody walked in for the room: nobody on arrival, at the mark for
  -- the line, gone (out by the door) after the win.
  local function walkedIn(label)
    L.check(seen.arrival == "nobody", "%s: the room empty on arrival (%s)", label, tostring(seen.arrival))
    L.check(seen.atLine == "4,2", "%s: at the mark for the line (%s)", label, tostring(seen.atLine))
    L.check(seen.last == "nobody", "%s: out by the door after the win (%s)", label, tostring(seen.last))
  end

  -- 1. To the island.
  if chained then
    P.reach(game, "SEAGALLOP_FERRY_VERMILION_GATE", 6, 1, "up", "the ferry gate")
  else
    into("SEAGALLOP_FERRY_VERMILION_GATE", 6, 1)
    L.say("stand-in: into the ferry gate")
  end
  -- One sailor, Polished's Seagallop one: Trial Isle is a row of his menu.
  local menuRows, menuShot
  P.input = function(top)
    if game.world.choicebox then return "a" end
    if top and top.screenId == "Gen2ScriptMenu" then
      local items = (top.header and top.header.items) or {}
      menuRows = table.concat(items, ",")
      local want = 1
      for i, label in ipairs(items) do if label == Rogue.FERRY_TRIAL_LABEL then want = i end end
      if not menuShot then menuShot = true; P.shot(game, "ferry-menu") end
      if (top.row or 1) < want then return "down" end
      if (top.row or 1) > want then return "up" end
      return "a"
    end
  end
  local text = talk(6, 4, "the Seagallop sailor")
  P.input = function() if game.world.choicebox then return "a" end end
  -- (Navel Rock and Faraway Island between them, with their tickets.)
  L.check(menuRows and menuRows:find("Shamouti Isle,.*Trial Isle,Cancel"), "the ferry's menu (%s)",
    tostring(menuRows))
  L.check(text:find("Trial Isle", 1, true), "the sailor asks (%s)", text:sub(1, 60))
  L.check(at(Rogue.ISLE), "on Trial Isle (%s)", game.world.map.id)
  L.check(game.world.player.cellX == 35 and game.world.player.cellY == 27, "on the south shore")
  P.shot(game, "isle")
  P.walkTo(game, 33, 14)
  W.step(game, "up", true)
  P.settle(game)
  L.check(at(Rogue.LOBBY), "through the building's door into the lobby (%s)", game.world.map.id)
  P.shot(game, "lobby")
  text = talk(9, 7, "the records")
  L.check(text:find("Best floor: 0", 1, true), "the records, empty (%s)", text:sub(1, 80))

  -- 2. A run with the bag.
  text = talk(10, 7, "the receptionist")
  L.check(text:find("Use items", 1, true), "the bag's question")
  L.check(at(Rogue.HALL) and rogue().active and rogue().bag and rogue().floor == 1, "a run with the bag, floor 1")
  L.check(text:find("Floor 1 of 10.", 1, true), "the floor's line (%s)", text:sub(-80))
  P.shot(game, "hall")
  doors({ "trainer", "wild", "heal" }, "a trainer")
  local gained, floor
  text, gained = door(5, "floor 1, the trainer")
  L.check(at(Rogue.HALL) and rogue().floor == 2, "floor 1 cleared: floor 2")
  L.check(gained == 2, "a trainer: 2 BP (%d)", gained)
  walkedIn("floor 1's trainer")
  doors({ "wild", "item", "heal" }, "a wild mon")
  text, gained = door(5, "floor 2, the wild mon")
  L.check(rogue().floor == 3 and gained == 1, "a wild mon: 1 BP, floor 3 (%d)", gained)
  L.check(seen.arrival == "nobody" and seen.atLine == "nobody", "the wild room: nobody walks in")
  L.check(text:find("A wild Pokémon", 1, true), "the wild room's line")
  doors({ "heal", "trainer", "item" }, "an item")
  local before = {}
  for id, n in pairs(save.inventory or {}) do before[id] = n end
  local candies = (save.polishedCandies or {})[2] or 0
  text = door(13, "floor 3, the item")
  local got = text:find("got", 1, true) or text:find("Candy Jar", 1, true)
  L.check(got and rogue().floor == 4, "an item taken (%s)", text:sub(-60))
  for _, mon in ipairs(save.party) do mon.hp = math.floor((mon.maxHp or 2) / 2) end
  L.say("stand-in: the team at half HP")
  doors({ "trainer", "heal", "item" }, "the heal")
  door(9, "floor 4, the heal")
  local full = true
  for _, mon in ipairs(save.party) do if mon.hp ~= mon.maxHp then full = false end end
  L.check(full and rogue().floor == 5, "healed, floor 5")
  L.check(#rogue().doors == 1, "one door on floor 5")
  text, gained = door(9, "floor 5, the boss")
  L.check(rogue().floor == 6 and gained == 5, "the boss beaten: 5 BP, floor 6 (%d)", gained)
  walkedIn("floor 5's boss")

  -- Saved in the hallway, resumed.
  local doors6 = table.concat(rogue().doors, ",")
  L.saveCheckpoint(game, "rogue-hall")
  L.loadCheckpoint(game, "rogue-hall", W.settle)
  save = game.save
  L.check(at(Rogue.HALL) and rogue().active and rogue().floor == 6, "resumed on floor 6 (%s)", game.world.map.id)
  L.check(table.concat(rogue().doors, ",") == doors6, "the same doors (%s)", doors6)
  P.input = function() if game.world.choicebox then return "a" end end

  -- The boss's damage is not what this step checks: a trainer of four at
  -- the party's level beats a worn team on some rolls.
  for _, mon in ipairs(save.party) do mon.hp, mon.status = mon.maxHp, nil end
  L.say("stand-in: the team healed after the boss")
  doors({ "trainer", "heal", "heal" }, "a trainer of four")
  -- Since the trainers send their best matchup after a faint (Polished's
  -- own pick, 2026-11-15) a trainer of four at the party's level beats the
  -- driver's move picks on most rolls: this one comes 15 levels down.
  local floor6Battle = env.towerBattle
  if not chained then
    env.towerBattle = function(vm, plan, level, ...)
      return floor6Battle(vm, plan, level - 15, ...)
    end
    L.say("stand-in: floor 6's trainer 15 levels down")
  end
  text, gained = door(5, "floor 6, the trainer")
  env.towerBattle = floor6Battle
  L.check(rogue().floor == 7 and gained == 2, "floor 6: 2 BP")
  for f = 7, 9 do
    doors({ "heal", "heal", "item" }, "a heal")
    door(5, "floor " .. f .. ", a heal")
  end
  L.check(rogue().floor == 10, "floor 10")
  text, gained = door(9, "floor 10, the boss")
  L.check(at(Rogue.LOBBY) and not rogue().active, "won: back in the lobby (%s)", game.world.map.id)
  L.check(gained == 10 and rogue().wins == 1 and rogue().best == 10, "boss 10: 10 BP, a win")
  L.check(text:find("cleared all", 1, true), "the win's line")
  L.check(save.cartBattlePoints == 20, "20 BP in all (%d)", save.cartBattlePoints or 0)

  -- 3. A run without the bag, lost.
  P.input = function()
    if game.world.choicebox then
      -- Yes to the challenge and the door, no to the bag.
      local last = game.world.lastText or ""
      return last:find("your Bag", 1, true) and "b" or "a"
    end
  end
  talk(10, 7, "the receptionist, no bag")
  L.check(at(Rogue.HALL) and rogue().active and not rogue().bag, "a run without the bag")
  local weak = Mon.new(data, "MAGIKARP", 5)
  weak.moves = { mv("SPLASH") }
  local keep = save.party
  save.party = { weak }
  L.say("stand-in: a lone Magikarp at L5")
  doors({ "trainer", "trainer", "trainer" }, "a trainer to lose to")
  text = door(5, "floor 1, the loss")
  L.check(at(Rogue.LOBBY) and not rogue().active and rogue().last and rogue().last.how == "lost",
    "lost: back in the lobby (%s)", game.world.map.id)
  L.check(text:find("You reached", 1, true), "the floor reached (%s)", text:sub(-80))
  L.check(weak.hp == weak.maxHp, "the team healed")
  L.check(save.player.money ~= nil, "no white-out")
  save.party = keep
  for _, mon in ipairs(save.party) do mon.hp = mon.maxHp end
  L.say("stand-in: the strong team again")

  -- 4. A run quit at the clerk.
  P.input = function() if game.world.choicebox then return "a" end end
  talk(10, 7, "the receptionist again")
  L.check(at(Rogue.HALL) and rogue().active, "a third run")
  talk(12, 1, "the clerk")
  L.check(at(Rogue.LOBBY) and rogue().last.how == "quit" and rogue().runs == 3, "quit at the clerk")
  text = talk(9, 7, "the records again")
  L.check(text:find("Best floor: 10", 1, true) and text:find("Wins: 1", 1, true), "the records (%s)", text:sub(1, 120))

  -- 5. Back to Vermilion.
  if chained then
    P.reach(game, Rogue.ISLE, 35, 26, "down", "the island's south shore")
  else
    into(Rogue.ISLE, 35, 26)
  end
  talk(35, 28, "the sailor back")
  L.check(at("SEAGALLOP_FERRY_VERMILION_GATE"), "back in Vermilion's ferry gate (%s)", game.world.map.id)
  P.settle(game)
  L.check(game.world.player.cellX == 6 and game.world.player.cellY == 2, "walked in from the pier (%d,%d)",
    game.world.player.cellX, game.world.player.cellY)

  env.towerBattle = towerBattle
  if chained then
    save.cartBattlePoints = pointsBefore + (save.cartBattlePoints or 0)
    L.say("chain: the run's %d points and this run's: %d", pointsBefore, save.cartBattlePoints)
  end
  L.pass((chained and "chain: " or "") .. "Trial Isle: the boat, a run of ten floors won, saved and resumed, a loss, a quit")
end
