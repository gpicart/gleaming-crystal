-- Phase 26, PR 3: the house's visitors in the running game
-- (docs/dev/phase26-plan.md, cart/runtime/HouseVisitors.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/visitors.lua
--
--   1. Mom waits beside the table; the AGENDA's YOU rows say so; A: her
--      line and three Berries; she leaves and does not come back that day.
--   2. Lyra waits: NO leaves her there; YES, a fight against her last story
--      party raised to the player's highest level, won: 3 BP, the guest's
--      record, the party healed, a decoration for the first win.
--   3. Silver, a fight lost with a weak party: no white-out, still in the
--      house, the party healed, a loss counted.
--   1b. docs/dev/house-life-plan.md, PR 3: Prof. Oak rates the Pokédex
--      and leaves balls; Kurt leaves three balls and three Apricorns (into
--      the box); Cap, before his last battle, comes as a friend: his
--      lines, an item, then he asks for a battle (gpicart, 2026-11-27):
--      NO keeps him there, talked to again he only asks, YES fights
--      (won or lost, one visit in the guest book).
--   3b. docs/dev/house-life-plan.md, PR 4: with the Zephyr and Earth
--      badges, Falkner and Blue in the pool; Blue after Red, lost; Falkner
--      before Red, won: 3 BP, no money, no decoration.
--   4. The guest book from the table's menu: the eight who came, out of
--      everybody.
--   5. The next day: a fresh draw (not yesterday's visitor).
--
-- Stand-ins, all logged: the house owned, the day's visitor set by hand,
-- the parties, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "visitors")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

-- Records what a scene does on the way out: SFX_WARP_FROM and a
-- teleport_from movement (DailyObjects.teleportOut).
local function warpProbe(world)
  local seen = { sfx = false, teleport = false }
  local warpId = world:sfxIdNamed("Sfx_WarpFrom", 20)
  local move, sfx = world.beginMovement, world.playSfx
  world.beginMovement = function(self, obj, bytes, done)
    for _, b in ipairs(bytes or {}) do if b == 0x4c then seen.teleport = true end end
    return move(self, obj, bytes, done)
  end
  world.playSfx = function(self, id, ...)
    if id == warpId then seen.sfx = true end
    return sfx(self, id, ...)
  end
  function seen.stop() world.beginMovement, world.playSfx = nil, nil end
  return seen
end

return function(game)
  L.open("visitors")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local House = module("runtime.House", "makeMaps")
  local V = module("runtime.HouseVisitors", "draw")
  local DailyObjects = module("runtime.DailyObjects", "daily")
  L.check(House and V and DailyObjects, "the cart's modules are loaded")
  save.gleamingHouse = { owned = true, plots = {} }
  L.say("stand-in: the house owned")
  local day = DailyObjects.today()
  local C = V.CELL
  local function visitor(key)
    DailyObjects.daily(save).visitor = { key = key, day = day }
    save.gleamingHouse.lastVisitor = { key = key, day = day }
    L.say("stand-in: today's visitor is %s", key)
    game.world:warpToMapId(House.ROOM, C[1] - 1, C[2], "right")
    P.settle(game)
  end
  local function here() return P.npcAt(game.world, C[1], C[2]) end

  -- ------------------------------------------------ 1: Mom
  save.party = { Mon.new(data, "QUILAVA", 30) }
  visitor("mom")
  L.check(here(), "Mom beside the table at (%d,%d)", C[1], C[2])
  local rows = V.agendaRows(game)
  L.check(L.agendaText(rows[1]) == "Visitor: MOM at home", "the AGENDA: %s", L.agendaText(rows[1]))
  P.shot(game, "mom")
  local before = 0
  for id, n in pairs(save.inventory or {}) do if tostring(id):find("BERRY") then before = before + n end end
  local probe = warpProbe(game.world)
  local said = P.joined(P.talkAt(game, C[1], C[2], "Mom"))
  probe.stop()
  L.check(probe.sfx and probe.teleport, "she warps out: sound %s, teleport_from %s",
    tostring(probe.sfx), tostring(probe.teleport))
  local after = 0
  for id, n in pairs(save.inventory or {}) do if tostring(id):find("BERRY") then after = after + n end end
  L.check(V.state.last == "gift", "Mom's visit (%s)", tostring(V.state.last))
  L.check(after - before == 3 or said:find("PC", 1, true), "three Berries (%d)", after - before)
  game.world:warpToMapId(House.ROOM, C[1] - 1, C[2], "right")
  P.settle(game)
  L.check(not here(), "she has gone for the day")
  L.check(#V.agendaRows(game) == 0, "and the AGENDA says nothing")
  L.check(V.guest(save, "mom").visits == 1, "one visit counted")

  -- ------------------------------------------------ 1b: the new guests
  local Items = module("runtime.Items", "engineId")
  local function count(id) return tonumber((save.inventory or {})[Items.engineId(id)]) or 0 end
  visitor("oak")
  L.check(here(), "Oak beside the table")
  local balls0 = count("POKE_BALL") + count("GREAT_BALL") + count("ULTRA_BALL")
  said = P.joined(P.talkAt(game, C[1], C[2], "Oak"))
  L.check(V.state.last == "gift", "Oak's visit (%s)", tostring(V.state.last))
  L.check(said:find("caught", 1, true) ~= nil, "he rates the Pokédex (%s)", said)
  L.check(count("POKE_BALL") + count("GREAT_BALL") + count("ULTRA_BALL") == balls0 + 5 or said:find("PC", 1, true),
    "five balls")
  visitor("kurt")
  local box0 = 0
  for _, n in ipairs(save.polishedApricorns or {}) do box0 = box0 + n end
  said = P.joined(P.talkAt(game, C[1], C[2], "Kurt"))
  local box1 = 0
  for _, n in ipairs(save.polishedApricorns or {}) do box1 = box1 + n end
  L.check(V.state.last == "gift", "Kurt's visit (%s)", tostring(V.state.last))
  L.check(box1 == box0 + 3, "three Apricorns into the box (%d -> %d)", box0, box1)
  L.check(said:find("BALL", 1, true) ~= nil, "and his balls (%s)", said)
  local Rivals = module("runtime.Rivals", "byKey")
  Rivals.setWon(save, Rivals.byKey("cap"), 1)
  Rivals.setWon(save, Rivals.byKey("cap"), 2)
  L.say("stand-in: Cap's battles 1 and 2 fought")
  visitor("cap")
  L.check(here(), "Cap beside the table")
  local P_in = P.input
  P.input = function() if game.world.choicebox then return "b" end end
  said = P.joined(P.talkAt(game, C[1], C[2], "Cap, a friend, NO"))
  P.settle(game)
  L.check(V.state.last == "later", "Cap before his last battle: the gift, then NO (%s)", tostring(V.state.last))
  L.check(said:find("badges", 1, true) ~= nil and said:find("received", 1, true) ~= nil,
    "his lines and an item (%s)", said)
  L.check(said:find("match", 1, true) ~= nil, "then he asks for a battle (%s)", said)
  L.check(here(), "NO: he stays")
  P.shot(game, "friend")
  P.input = function() if game.world.choicebox then return "a" end end
  said = P.joined(P.talkAt(game, C[1], C[2], "Cap, a friend, YES"))
  P.settle(game)
  P.input = P_in
  L.check(said:find("received", 1, true) == nil, "talked to again: no second gift (%s)", said)
  L.check(V.state.last == "won" or V.state.last == "lost", "the battle fought (%s)", tostring(V.state.last))
  local gc = V.guest(save, "cap")
  L.check(gc.visits == 1 and (gc.wins or 0) + (gc.losses or 0) == 1, "one visit, one battle in the book (%d, %d/%d)",
    gc.visits or 0, gc.wins or 0, gc.losses or 0)
  game.world:warpToMapId(House.ROOM, C[1] - 1, C[2], "right")
  P.settle(game)
  L.check(not here(), "then he has gone for the day")

  -- ------------------------------------------------ 2: Lyra, won
  game.world.events:set(V.EVENT.DRAGON_PULSE, true)
  game.world.mapScenes = game.world.mapScenes or {}
  game.world.mapScenes.NEW_BARK_TOWN = 2
  L.say("stand-in: Lyra's last battle fought (Dragon Pulse given, New Bark's scene 2)")
  local team = {}
  local fighters = {
    { "TYRANITAR", { "CRUNCH", "EARTHQUAKE", "STONE_EDGE", "FIRE_PUNCH" } },
    { "SCIZOR", { "BULLET_PUNCH", "X_SCISSOR", "U_TURN", "AERIAL_ACE" } },
  }
  for i = 1, 6 do
    local species, moves = unpack(fighters[(i - 1) % #fighters + 1])
    local m = Mon.new(data, species, 50)
    m.moves = {}
    for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 30, maxPp = 30 } end
    team[#team + 1] = m
  end
  save.party = team
  L.say("stand-in: six at level 50, three Tyranitar and three Scizor")
  visitor("lyra")
  L.check(here(), "Lyra beside the table")
  local P_input = P.input
  P.input = function() if game.world.choicebox then return "b" end end
  P.talkAt(game, C[1], C[2], "Lyra, NO")
  P.settle(game)
  P.input = P_input
  L.check(V.state.last == "later", "NO: she waits (%s)", tostring(V.state.last))
  game.world:warpToMapId(House.ROOM, C[1] - 1, C[2], "right")
  P.settle(game)
  L.check(here(), "still there")
  local bp
  -- Phase 34, PR 3: a loss (Hard's report run lost this fight) is fought
  -- again, the team healed and Lyra called back as today's visitor.
  P.boss(game, "Lyra's visit", {
    fight = function()
      bp = tonumber(save.cartBattlePoints) or 0
      P.input = function() if game.world.choicebox then return "a" end end
      said = P.joined(P.talkAt(game, C[1], C[2], "Lyra, YES"))
      P.settle(game)
      P.input = nil
    end,
    won = function() return V.state.last == "won" end,
    back = function() visitor("lyra") end,
  })
  L.check(V.state.raised and V.state.raised >= 3, "her party raised by %s levels (47 -> 50)", tostring(V.state.raised))
  L.check(V.state.last == "won", "the fight won (%s)", tostring(V.state.last))
  L.check((tonumber(save.cartBattlePoints) or 0) == bp + 3, "3 BP (%d -> %d)", bp, tonumber(save.cartBattlePoints) or 0)
  local g = V.guest(save, "lyra")
  L.check(g.wins == 1 and g.visits >= 1 and g.firstWin, "the guest's record: a win (%d visits)", g.visits or 0)
  local prize = V.state.prize
  L.check(prize and prize.name, "the first win's prize: %s (%s)", tostring(prize and prize.name),
    tostring(prize and prize.kind))
  if prize and prize.kind == "deco" then
    L.check(game.world.events:get(prize.flag), "the decoration owned (flag %d)", prize.flag)
  end
  L.check(game.world.map.id == House.ROOM, "still in the house")
  local healthy = true
  for _, mon in ipairs(save.party) do if mon.hp ~= (mon.maxHp or mon.stats.hp) then healthy = false end end
  L.check(healthy, "the party healed")
  P.shot(game, "after-lyra")

  -- ------------------------------------------------ 3: Silver, lost
  save.party = { Mon.new(data, "MAGIKARP", 5) }
  L.say("stand-in: a level 5 Magikarp")
  visitor("silver")
  P.input = function() if game.world.choicebox then return "a" end end
  P.joined(P.talkAt(game, C[1], C[2], "Silver, YES"))
  P.settle(game)
  P.input = nil
  L.check(V.state.last == "lost", "the fight lost (%s)", tostring(V.state.last))
  L.check(game.world.map.id == House.ROOM, "no white-out: still in the house (%s)", game.world.map.id)
  L.check(save.party[1].hp == (save.party[1].maxHp or save.party[1].stats.hp), "the party healed")
  L.check(V.guest(save, "silver").losses == 1, "a loss counted")

  -- ------------------------------------------------ 3b: the leaders
  -- docs/dev/house-life-plan.md, PR 4: Blue after Red, lost; Falkner
  -- before Red, won: 3 BP, no money, no decoration.
  save.player.badges = save.player.badges or {}
  save.player.kantoBadges = save.player.kantoBadges or {}
  save.player.badges.ZEPHYR = true
  save.player.kantoBadges.EARTH = true
  L.say("stand-in: the Zephyr and Earth badges")
  local pool = V.pool(V.poolEnv(game))
  local inPool = {}
  for _, k in ipairs(pool) do inPool[k] = true end
  L.check(inPool.falkner and inPool.blue and not inPool.clair, "Falkner and Blue in the pool, not Clair (%s)",
    table.concat(pool, ","))
  save.gleamingRedBeaten = true
  L.say("stand-in: Red beaten")
  visitor("blue")
  L.check(here(), "Blue beside the table")
  P.input = function() if game.world.choicebox then return "a" end end
  said = P.joined(P.talkAt(game, C[1], C[2], "Blue, YES"))
  P.settle(game)
  P.input = nil
  L.say("Blue: %s", said:sub(1, 200))
  L.check(said:find("show me", 1, true) ~= nil, "his house line")
  L.check(V.state.last == "lost", "Blue's fight lost (%s)", tostring(V.state.last))
  L.check(game.world.map.id == House.ROOM, "no white-out (%s)", game.world.map.id)
  L.check(V.guest(save, "blue").losses == 1, "a loss counted")
  save.gleamingRedBeaten = nil
  L.say("stand-in: Red not beaten")
  save.party = team
  for _, mon in ipairs(team) do mon.hp = mon.maxHp or mon.stats.hp end
  L.say("stand-in: the six back")
  local money0, bp0 = game.world:money(0), tonumber(save.cartBattlePoints) or 0
  local deco0 = V.state.prize
  visitor("falkner")
  P.boss(game, "Falkner's visit", {
    fight = function()
      money0, bp0 = game.world:money(0), tonumber(save.cartBattlePoints) or 0
      P.input = function() if game.world.choicebox then return "a" end end
      P.joined(P.talkAt(game, C[1], C[2], "Falkner, YES"))
      P.settle(game)
      P.input = nil
    end,
    won = function() return V.state.last == "won" end,
    back = function() visitor("falkner") end,
  })
  L.check(V.state.last == "won", "Falkner's fight won (%s)", tostring(V.state.last))
  L.check((tonumber(save.cartBattlePoints) or 0) == bp0 + 3, "3 BP (%d -> %d)", bp0,
    tonumber(save.cartBattlePoints) or 0)
  L.check(game.world:money(0) == money0, "no money (%d -> %d)", money0, game.world:money(0))
  L.check(V.state.prize == deco0, "no decoration for a leader")
  L.check(V.guest(save, "falkner").wins == 1, "a win counted")

  -- ------------------------------------------------ 4: the guest book
  local House_ = House
  local T = House_.TABLE[1]
  game.world:warpToMapId(House_.ROOM, T[1], T[2] - 1, "down")
  P.settle(game)
  local bookSeen
  P.input = function(top)
    local id = top and top.screenId
    if id == "Gen2ScriptMenu" then
      if (top.row or 1) < 2 then return "down" end
      return "a"
    end
    if id == "GleamingGuestBook" then
      if not bookSeen then
        bookSeen = {}
        for _, r in ipairs(top.rowsList or {}) do bookSeen[#bookSeen + 1] = r end
        L.U.wait(10)
        L.U.still(game, L.out .. "/visitors-guestbook.png")
      end
      return "a"
    end
  end
  P.talkAt(game, T[1], T[2], "the table, GUEST BOOK")
  P.settle(game)
  P.input = nil
  L.check(bookSeen ~= nil, "the guest book opened")
  L.check(House_.state.last == "guestbook", "GUEST BOOK (%s)", tostring(House_.state.last))
  local names = {}
  for _, r in ipairs(bookSeen or {}) do names[#names + 1] = ("%s %d %s/%s"):format(r.name, r.visits, tostring(r.wins), tostring(r.losses)) end
  L.say("the book: %s", table.concat(names, "; "))
  L.check(#(bookSeen or {}) == 8, "eight guests: Mom, Oak, Lyra, Kurt, Silver, Cap, Falkner, Blue (%d)",
    #(bookSeen or {}))
  L.check(game.stack:top() == nil or game.stack:top().screenId ~= "GleamingGuestBook", "A closes it")

  -- ------------------------------------------------ 5: the next day
  save.gleamingDaily = nil
  local v = V.today(save, day + 1, DailyObjects.trainerId(save), V.poolEnv(game))
  L.check(v.key ~= "silver", "the next day: not yesterday's visitor (%s)", tostring(v.key))

  L.pass("the house's visitors: Mom's gift, the AGENDA, Lyra's fight won and its prize, Silver's lost, " ..
    "the leaders, the guest book, the next day's draw")
end
