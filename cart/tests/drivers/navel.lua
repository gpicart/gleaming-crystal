-- Phase 14, PR 4: Navel Rock, Leaf, Faraway and Mew (docs/dev/phase14-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/navel.lua
--
-- 1. Vermilion's Seagallop gate: the Mystic Ticket's crossing to Navel Rock;
--    the rock's outside, its maze of warps, the Sacred Ash and the Master
--    Ball.
-- 2. The roof with Red beaten: Leaf's battle, the ending (Leaf gone, the
--    player's sprite), EVENT_BEAT_LEAF, EVENT_BEAT_RED cleared and the
--    credits; back home after them (SpawnAfterLeaf).
-- 3. The day after: Polished's daily reset clears ENGINE_RED_IN_MOUNT_SILVER
--    and keeps the fly points; Red stands in Mt. Silver again, Leaf is not on
--    the roof.
-- 4. The Old Sea Map's crossing to Faraway Island: Lawrence's rematch,
--    EVENT_BEAT_LAWRENCE_AGAIN; the jungle's Mew caught with the Master
--    Ball (ENGINE_PLAYER_CAUGHT_MEW); the ferry home.
--
-- Stand-ins, all logged: Leaf's Pokemon at 1 HP, the party, the League beaten, the badges, Red
-- beaten today (phase 13), Lawrence beaten at the Shrine Ruins (PR 3), the
-- Mystic Ticket and the Old Sea Map (phase 13), a repel, the flights, the
-- clock moved a day, the warp into Mt. Silver's last room.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "navel")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  GOT_ORANGE_TICKET = 350, BEAT_RED = 761, BEAT_LEAF = 762,
  BEAT_LAWRENCE = 1491, BEAT_LAWRENCE_AGAIN = 1492,
}

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("navel")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function set(name, on) game.world.events:set(EV[name], on ~= false) end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local function at(id) return game.world.map.id == id end
  local function flag(name)
    local id = game.world:engineFlagId(name)
    return id and save.engineFlags and save.engineFlags[id] and true or false
  end
  local function setFlag(name, on)
    local id = game.world:engineFlagId(name)
    save.engineFlags = save.engineFlags or {}
    save.engineFlags[id] = on ~= false or nil
  end
  local Items = runtimeModule("Items")
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local ScriptMenu = require("src.ui.gen2.ScriptMenu")
  local yes = function() if game.world.choicebox then return "a" end end
  P.input = yes
  local S = K.sea(game, W, P)
  local function goTo(to)
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
    return S.goTo(to)
  end
  -- Picks row `n` (1-based) of the next script menu.
  local function menuRow(n)
    local keys
    P.input = function(top)
      if top and getmetatable(top) == ScriptMenu then
        keys = keys or {}
        if #keys == 0 and not keys.done then
          for _ = 2, n do keys[#keys + 1] = "down" end
          keys[#keys + 1] = "a"
          keys.done = true
        end
        return table.remove(keys, 1)
      end
      if game.world.choicebox then return "a" end
    end
  end
  -- A mon at L100 with perfect DVs and full stat experience.
  local Mon = require("src.battle.gen2.Mon")
  local function party(list, label)
    save.party = {}
    for i, m in ipairs(list) do
      local mon = K.mon(game.data, m[1], 100, m[2])
      mon.dvs = { attack = 15, defense = 15, speed = 15, special = 15 }
      mon.statExp = { hp = 65535, attack = 65535, defense = 65535, speed = 65535, special = 65535 }
      mon.hp = nil
      Mon.refreshStats(mon, game.data)
      save.party[i] = mon
    end
    K.heal(game)
    L.say("stand-in: %s", label)
  end

  -- Leaf's L95-100 team (Lapras, Venusaur, Moltres, Sylveon, Aerodactyl,
  -- Mew) beats a party that uses one move all battle long: each turn's move
  -- is picked against the foe in front (P.smartMoves), and the party is
  -- picked against hers.
  P.smartMoves = true
  party({
    { "TYRANITAR", { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "ROCK_SLIDE" } },
    { "MEWTWO", { "PSYCHIC_M", "AURA_SPHERE", "ICE_BEAM", "THUNDERBOLT" } },
    { "SCIZOR", { "IRON_HEAD", "X_SCISSOR", "BULLET_PUNCH", "SWORDS_DANCE" } },
    { "MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "ICE_PUNCH", "THUNDERPUNCH" } },
    { "LAPRAS", { "ICE_BEAM", "SURF", "THUNDERBOLT", "PSYCHIC_M" } },
    { "ALAKAZAM", { "PSYCHIC_M", "SHADOW_BALL", "THUNDERPUNCH", "FIRE_PUNCH" } },
  }, "a Tyranitar, a Mewtwo, a Scizor, a Machamp, a Lapras and an Alakazam L100, perfect DVs, full stat experience")
  K.afterHallOfFame(game)
  K.badges(save, K.KANTO)
  save.repelSteps = 99999
  set("GOT_ORANGE_TICKET")
  save.inventory[itemId("ORANGETICKET")] = 1
  set("BEAT_RED"); setFlag("ENGINE_RED_IN_MOUNT_SILVER")
  set("BEAT_LAWRENCE")
  save.inventory[itemId("MYSTICTICKET")] = 1
  save.inventory[itemId("OLD_SEA_MAP")] = 1
  L.say("stand-in: the League, the badges, a repel; Red beaten today (phase 13), Lawrence at the Shrine Ruins (PR 3)")
  L.say("stand-in: the Orange and Mystic Tickets and the Old Sea Map (phases 13 and 14)")
  -- The fly points the engine's reset used to clear (Crystal's numbers).
  local FLY = { "ENGINE_FLYPOINT_MAHOGANY", "ENGINE_FLYPOINT_YELLOW_FOREST", "ENGINE_FLYPOINT_LAKE_OF_RAGE",
    "ENGINE_FLYPOINT_SHAMOUTI" }
  for _, name in ipairs(FLY) do setFlag(name) end
  setFlag("ENGINE_FOUGHT_PSYCHIC_INVER")
  L.say("stand-in: the fly points of Mahogany, the Yellow Forest, the Lake of Rage and Shamouti; Inver fought today")

  local songs = {}
  local World = require("src.world.gen2.World")
  local playBattleMusic = World.playBattleMusic
  World.playBattleMusic = function(self, opts)
    local song = playBattleMusic(self, opts)
    local who = opts and (opts.trainer and opts.trainer.classId or opts.wild and opts.wild.species) or "?"
    songs[who] = song
    return song
  end
  local pushed = {}
  local pushScreen = World.pushScreen
  World.pushScreen = function(self, id, ...)
    pushed[id] = (pushed[id] or 0) + 1
    return pushScreen(self, id, ...)
  end

  -- 1. To Navel Rock.
  L.say("stand-in: flown to Vermilion")
  game.world:warpToMapId("VERMILION_CITY", 10, 6, "up"); P.settle(game)
  goTo("SEAGALLOP_FERRY_VERMILION_GATE")
  menuRow(2)
  local m = P.mark()
  P.talkAt(game, 6, 4, "the ferry's sailor")
  P.settle(game)
  P.input = yes
  L.say("the ferry: %s", short(text(m), 500))
  L.check(at("SEAGALLOP_FERRY_NAVEL_GATE"), "the Mystic Ticket sails to Navel Rock's gate (%s)", game.world.map.id)
  P.shot(game, "navel-gate")
  goTo("NAVEL_ROCK_OUTSIDE")
  L.check(at("NAVEL_ROCK_OUTSIDE"), "Navel Rock (%s)", game.world.map.id)
  L.check(flag("ENGINE_FLYPOINT_NAVEL"), "Navel Rock's fly point (ENGINE_FLYPOINT_NAVEL)")
  P.shot(game, "outside")
  goTo("NAVEL_ROCK_INSIDE")
  L.check(at("NAVEL_ROCK_INSIDE"), "inside the rock (%s)", game.world.map.id)
  -- The two item balls, each from a node of the maze next to it.
  local function nextTo(x, y)
    return function()
      for _, d in ipairs({ { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }) do
        local nx, ny = x + d[1], y + d[2]
        if game.world.map:isWalkableCell(nx, ny) and W.route(game.world, nx, ny) then return true end
      end
    end
  end
  -- The map is its own neighbour to the north, 11 blocks over: up column `x`
  -- and off its top row, the corridor goes on from its bottom row.
  local function offTheTop(x)
    K.maze(game, P, function() return W.route(game.world, x, 0) ~= nil end, "the top of column " .. x)
    P.walkTo(game, x, 0)
    W.step(game, "up", true)
    P.settle(game)
    local p = game.world.player
    L.check(at("NAVEL_ROCK_INSIDE") and p.cellX == x - 22 and p.cellY > 40,
      "off the top of column %d, on from the bottom (%d,%d)", x, p.cellX, p.cellY)
  end
  for _, ball in ipairs({ { 2, 12, "SACRED_ASH", tops = { 49, 37 } }, { 27, 12, "MASTER_BALL", tops = {} } }) do
    local id = itemId(ball[3])
    local before = (save.inventory or {})[id] or 0
    for _, x in ipairs(ball.tops) do offTheTop(x) end
    K.maze(game, P, nextTo(ball[1], ball[2]), ball[3])
    P.talkAt(game, ball[1], ball[2], ball[3])
    P.settle(game)
    L.check(((save.inventory or {})[id] or 0) > before, "the %s on Navel Rock", ball[3])
  end
  K.maze(game, P, "NAVEL_ROCK_ROOF")
  L.check(at("NAVEL_ROCK_ROOF"), "up to the roof (%s)", game.world.map.id)

  -- 2. Leaf.
  local leaf = P.npcAt(game.world, 8, 8)
  L.check(leaf ~= nil, "Leaf stands on the roof with Red beaten")
  P.shot(game, "roof")
  m = P.mark()
  P.stop = function() return pushed.Gen2Credits end
  -- Her Lapras' Rest and Sleep Talk could outlast the party on some seeds:
  -- her Pokemon start at 1 HP (the battle's flow, not its rolls, is what
  -- this driver checks), and a lost battle is still healed and tried again.
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      for _, mon in ipairs(b.enemyParty or {}) do mon.hp = math.min(mon.hp or 1, 1) end
      L.say("stand-in: Leaf's Pokemon at 1 HP (the win is made sure)")
    end
    return b
  end
  for try = 1, 3 do
    -- When her last Pokemon and the player's go down on the same turn, the
    -- battle is won but the forced "Which PKMN?" list still opens over it
    -- (a flag `battle = true`, no battle table, so the driver's fight loop
    -- is done with it): the cursor goes down to a Pokemon that can fight and
    -- A picks it, as a player would.  Her Pokemon come in Polished's
    -- switch-score order since 2026-11-15, which made that turn more likely.
    -- Since phase 34 (battle/DoubleFaint.lua) the cart drops that list when
    -- the end of the turn wins; the cursor move stays as a safety net.
    P.input = function(top)
      if top and top.screenId == "Gen2PartyMenu" and top.battle == true and top.promptKey == "which" then
        local mon = (game.save.party or {})[top.index or 1]
        if mon and not (mon.isEgg or mon.egg) and (mon.hp or 0) > 0 then return "a" end
        return "down"
      end
      return yes(top)
    end
    P.talkAt(game, 8, 8, "Leaf")
    P.input = yes
    -- A won battle's lines can still be running when the talk returns
    -- (phase 34's Hard run: the win read as a loss, and the retry walked
    -- into the credits): wait for the event or the credits first.
    local last = P.log[#P.log]
    if last and last.outcome == "win" then
      for _ = 1, 400 do
        if ev("BEAT_LEAF") or pushed.Gen2Credits then break end
        L.U.tap(game, "a") L.U.wait(10)
      end
    end
    if ev("BEAT_LEAF") or pushed.Gen2Credits then break end
    L.say("no ending after the battle: %s", L.worldState())
    -- Phase 36, PR 2: what holds the script after the win.
    do
      local top = game.stack:top()
      local names = {}
      for i, s in ipairs(game.stack.items or game.stack.stack or {}) do
        names[#names + 1] = tostring(s.screenId or s.name or s.kind or i)
      end
      L.say("  stack: %s; top %s", table.concat(names, " > "), tostring(top and (top.screenId or top.name)))
      P.shot(game, "leaf-no-ending-" .. try)
    end
    if try < 3 then
      K.heal(game)
      L.say("stand-in: the battle lost, healed and back on the roof (try %d)", try + 1)
      game.world:warpToMapId("NAVEL_ROCK_ROOF", 9, 15, "up"); P.settle(game)
    end
  end
  P.stop = nil
  Battle.new = newBattle
  L.check(ev("BEAT_LEAF"), "EVENT_BEAT_LEAF before the roll")
  local home, frames = nil, 0
  for _ = 1, 20000 do
    local w = game.world
    if pushed.Gen2Credits and frames % 300 == 0 then P.shot(game, "credits-" .. frames) end
    if w and w.map and pushed.Gen2Credits and w.map.id ~= "NAVEL_ROCK_ROOF" and not P.busy(w) then
      home = w.map.id
      break
    end
    L.U.tap(game, "a")
    L.U.wait(5)
    frames = frames + 5
  end
  L.say("the credits: %d frames", frames)
  P.settle(game)
  P.input = yes
  L.say("Leaf: %s", short(text(m), 600))
  L.check(songs.LEAF ~= nil, "Leaf's battle (%s)", tostring(songs.LEAF))
  L.check(ev("BEAT_LEAF"), "EVENT_BEAT_LEAF")
  L.check(not ev("BEAT_RED"), "EVENT_BEAT_RED cleared: Red comes back")
  L.check(pushed.Gen2Credits == 1, "the credits roll")
  L.check(home == "PLAYERS_HOUSE_2F", "home after the credits (%s)", tostring(home))
  L.check(save.spawnAfterChampion == nil, "the spawn byte read (%s)", tostring(save.spawnAfterChampion))
  L.check(not game.world.playerHidden, "the player seen again at home")
  P.shot(game, "home")

  -- 3. The next day.
  L.check(flag("ENGINE_RED_IN_MOUNT_SILVER"), "Red still gone today (ENGINE_RED_IN_MOUNT_SILVER)")
  game.world:warpToMapId("SILVER_CAVE_ROOM_3", 7, 28, "up"); P.settle(game)
  L.say("stand-in: warped into Mt. Silver's last room")
  L.check(P.npcAt(game.world, 8, 6) == nil, "no Red the same day")
  save.dailyReset = save.dailyReset or {}
  save.dailyReset.day = (save.dailyReset.day or 0) - 1
  save.dailyReset.remaining = 1
  L.say("stand-in: the clock moved a day")
  game.world:checkTimeEvents()
  L.check(not flag("ENGINE_RED_IN_MOUNT_SILVER"), "the daily reset clears ENGINE_RED_IN_MOUNT_SILVER")
  L.check(not flag("ENGINE_FOUGHT_PSYCHIC_INVER"), "and ENGINE_FOUGHT_PSYCHIC_INVER")
  for _, name in ipairs(FLY) do L.check(flag(name), "and keeps %s", name) end
  game.world:warpToMapId("SILVER_CAVE_ROOM_3", 7, 28, "up"); P.settle(game)
  L.check(P.npcAt(game.world, 8, 6) ~= nil, "Red stands in Mt. Silver again")
  P.shot(game, "red-back")
  game.world:warpToMapId("NAVEL_ROCK_ROOF", 9, 15, "up"); P.settle(game)
  L.say("stand-in: warped onto Navel Rock's roof")
  L.check(P.npcAt(game.world, 8, 8) == nil, "Leaf is not on the roof until Red is beaten again")

  -- 4. Faraway Island.
  L.say("stand-in: flown to Vermilion")
  game.world:warpToMapId("VERMILION_CITY", 10, 6, "up"); P.settle(game)
  goTo("SEAGALLOP_FERRY_VERMILION_GATE")
  menuRow(3)
  m = P.mark()
  P.talkAt(game, 6, 4, "the ferry's sailor")
  P.settle(game)
  P.input = yes
  L.say("the ferry: %s", short(text(m), 500))
  L.check(at("FARAWAY_ISLAND_SOUTH"), "the Old Sea Map sails to Faraway Island (%s)", game.world.map.id)
  P.shot(game, "faraway")
  local lawrence = P.npcAt(game.world, 3, 7)
  L.check(lawrence ~= nil, "Lawrence waits on Faraway Island")
  -- The island is a maze over two maps, its corridors crossing the seam: the
  -- two as one grid, the south below the north, and the way through it.
  local Map = require("src.world.gen2.Map")
  local NORTH = "FARAWAY_ISLAND_NORTH"
  local seam = game.data.gen2Maps[NORTH].height * 2
  local function open(x, y)
    local def = game.data.gen2Maps[y < seam and NORTH or "FARAWAY_ISLAND_SOUTH"]
    local cy = y < seam and y or y - seam
    if x < 0 or cy < 0 or x >= def.width * 2 or cy >= def.height * 2 then return false end
    return Map.defIsWalkableCell(def, game.data.gen2Tilesets[def.tileset], x, cy)
  end
  local function islandWay(sx, sy, gx, gy)
    local from, queue, head = { [sy * 64 + sx] = {} }, { { sx, sy } }, 1
    while queue[head] do
      local x, y = queue[head][1], queue[head][2]
      if x == gx and y == gy then break end
      head = head + 1
      for dir, d in pairs(Map.DELTA) do
        local nx, ny = x + d[1], y + d[2]
        if not from[ny * 64 + nx] and open(nx, ny) then
          from[ny * 64 + nx] = { y * 64 + x, dir }
          queue[#queue + 1] = { nx, ny }
        end
      end
    end
    local path, step = {}, from[gy * 64 + gx]
    while step and step[1] do
      table.insert(path, 1, step[2])
      step = from[step[1]]
    end
    return path
  end
  local function islandTo(map, gx, gy)
    local goal = map == NORTH and gy or gy + seam
    for _ = 1, 20 do
      local id, x, y = W.where(game.world)
      if id == map and x == gx and y == gy then return true end
      for _, dir in ipairs(islandWay(x, id == NORTH and y or y + seam, gx, goal)) do
        W.step(game, dir, true)
        if P.busy(game.world) or P.inBattle(game) then P.settle(game) break end
      end
    end
  end
  L.check(islandTo("FARAWAY_ISLAND_SOUTH", 3, 6), "through the island's maze to Lawrence")
  m = P.mark()
  P.talkAt(game, 3, 7, "Lawrence")
  P.settle(game)
  L.say("Lawrence: %s", short(text(m), 600))
  L.check(ev("BEAT_LAWRENCE_AGAIN"), "EVENT_BEAT_LAWRENCE_AGAIN")
  L.check(songs.LAWRENCE == "Music_ZinniaBattleORAS", "his song (%s)", tostring(songs.LAWRENCE))
  L.check(P.npcAt(game.world, 3, 7) == nil, "Lawrence is gone")
  L.check(islandTo(NORTH, 22, 9), "and back to the jungle's mouth")
  goTo("FARAWAY_JUNGLE")
  L.check(at("FARAWAY_JUNGLE"), "the jungle (%s)", game.world.map.id)
  local function findMew()
    for _, o in ipairs(game.world.npcs or {}) do
      local sprite = tostring(o.def and o.def.sprite)
      if sprite:find("MEW") and not o.hidden then return o end
    end
  end
  L.check(findMew() ~= nil, "Mew wanders in the jungle")
  P.shot(game, "jungle")
  table.remove(save.party) -- room for Mew
  local count = #save.party
  m = P.mark()
  local screen
  P.stop = function()
    local t = game.stack:top()
    if t and t.battle then screen = t return true end
  end
  for _ = 1, 40 do
    local mew = findMew()
    if not mew or screen then break end
    P.talkAt(game, mew.cellX, mew.cellY, "Mew")
    L.U.wait(4)
  end
  P.stop = nil
  L.check(screen ~= nil, "Mew's battle")
  if screen then
    L.waitFor("the battle menu", function()
      if screen.phase == "menu" then return true end
      L.U.tap(game, "a")
      return false
    end, 2500)
    L.check(screen.battle.enemy and screen.battle.enemy.species == "MEW", "a wild Mew (%s)",
      tostring(screen.battle.enemy and screen.battle.enemy.species))
    screen:useItem(itemId("MASTER_BALL"))
    local NamingScreen = require("src.ui.gen2.NamingScreen")
    for _ = 1, 4000 do
      local top = game.stack:top()
      if top and getmetatable(top) == NamingScreen then
        L.U.tap(game, "start"); L.U.wait(4); L.U.tap(game, "a")
      elseif not game.world.battleActive and top ~= screen then
        break
      elseif top ~= screen then
        L.U.tap(game, "b")
      else
        L.U.tap(game, "a")
      end
      L.U.wait(2)
    end
    P.settle(game)
  end
  P.input = yes
  L.say("Mew: %s", short(text(m), 300))
  L.check(songs.MEW ~= nil, "Mew's battle (%s)", tostring(songs.MEW))
  local caught = save.party[count + 1]
  L.check(caught and caught.species == "MEW", "Mew caught (%s)", tostring(caught and caught.species))
  L.check(caught and caught.level == 30, "at L30 (%s)", tostring(caught and caught.level))
  L.check(flag("ENGINE_PLAYER_CAUGHT_MEW"), "ENGINE_PLAYER_CAUGHT_MEW")
  goTo(NORTH)
  islandTo("FARAWAY_ISLAND_SOUTH", 12, 11)
  P.mark()
  P.talkAt(game, 12, 12, "the sailor")
  P.settle(game)
  L.check(at("SEAGALLOP_FERRY_VERMILION_GATE"), "the ferry home (%s)", game.world.map.id)
  World.playBattleMusic = playBattleMusic
  World.pushScreen = pushScreen
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.pass("Navel Rock, Leaf and the credits home, Red back the next day, Faraway's Lawrence and Mew")
end
