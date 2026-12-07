-- Phase 15, PR 4: the Orange Islands' talks, the trainer card's Orange row
-- and the leaders' rematches (docs/dev/phase15-plan.md;
-- cart/runtime/OrangeTalk.lua, cart/runtime/ui/OrangeCard.lua,
-- cart/runtime/OrangeGyms.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/islanders.lua
--
-- 1. The fourteen islanders, each talked to, and the Tourist Center's guide
--    naming the gyms still missing with no badge and with Rudy's.
-- 2. 3.2.3's TODO lines: Darach and Caitlin by day, Darach, the plant and
--    the diary at night, Warm Beach's grandparents, Faith and Charity.
-- 3. The trainer card's Badges card: no Orange row with no badge; with
--    two, the row with those two, the cursor on Danny's (a shot).
-- 4. Rudy's rematch: none before Red; Red beaten, a battle at 73-75, then
--    "tomorrow"; the next day, a battle again.
--
-- Stand-ins, all logged: the party, the badges, the warps to each house,
-- the clock's hour, Red beaten (EVENT_BEAT_RED), the day moved.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "islanders")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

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
    for j, id in ipairs(t[2]) do m.moves[j] = mv(id) end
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
  L.open("islanders")
  L.U.wait(30)
  local save, data = game.save, game.data
  L.check(game.world and game.world.map, "the world is up")
  local G = module("runtime.OrangeGyms", "leaderScene")
  local T = module("runtime.OrangeTalk", "guideScene")
  L.check(G and T, "the cart's OrangeGyms and OrangeTalk are loaded")
  local I = T.data()
  local function at(id) return game.world.map.id == id end
  P.input = function() if game.world.choicebox then return "a" end end
  save.player.badges = save.player.badges or {}
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }) do
    save.player.badges[b] = true
  end
  save.gleamingOrangeBadges = {}
  save.gleamingRedBeaten = nil
  save.gleamingDaily = nil
  game.world.events:set(G.EVENT_BEAT_RED, false)
  game.save.party = strong(data, 90)
  P.smartMoves = true
  L.say("stand-in: eight badges, the team at L90, no Orange badge, Red not beaten")

  local function into(map, x, y)
    game.world:warpToMapId(map, x, y, "up"); P.settle(game)
    L.check(at(map), "on %s (%s)", map, game.world.map.id)
  end
  local function landing(map)
    local def = game.data.gen2Maps[map]
    local w = def.warps[1]
    -- On the door, as a player walking in lands.
    return w.x, w.y
  end
  local function talk(x, y, label)
    local m = P.mark()
    P.talkAt(game, x, y, label)
    P.settle(game)
    return P.joined(P.since(m))
  end
  local function firstWords(line)
    return (line:gsub("[\n\f\v]", " ")):match("^(%S+ %S+)")
  end

  -- 1. The islanders.
  for _, p in ipairs(I.people) do
    local x, y = landing(p.map)
    into(p.map, x, y)
    L.check(P.npcAt(game.world, p.at[1], p.at[2]), "%s stands at (%d,%d) on %s", p.key, p.at[1], p.at[2], p.map)
    local text = talk(p.at[1], p.at[2], p.key)
    local want = p.text and firstWords(p.text) or firstWords(I.guide.start)
    L.check(text:gsub("\n", " "):find(want, 1, true), "%s: %q (%s)", p.key, want, text:sub(1, 120))
    if p.guide then P.shot(game, "guide") end
  end
  save.gleamingOrangeBadges.rudy = true
  L.say("stand-in: Rudy's badge")
  into("SHAMOUTI_TOURIST_CENTER", landing("SHAMOUTI_TOURIST_CENTER"))
  local guide = talk(4, 1, "the guide again")
  -- Any order: the guide names the three gyms still missing, not Rudy's.
  local flat = guide:gsub("\n", " ")
  for _, who in ipairs({ "Luana", "Danny", "Cissy" }) do
    L.check(flat:find(who, 1, true), "with Rudy's badge the guide names %s (%s)", who, flat:sub(1, 160))
  end
  L.check(not flat:find("Rudy's gym", 1, true), "and not Rudy's gym (%s)", flat:sub(1, 160))

  -- 2. The TODO lines.
  local function todo(map, object)
    for _, t in ipairs(I.todo) do
      if t.map == map and t.object == object and t.field ~= "seenText" and t.field ~= "winText" then return t end
    end
  end
  local function hear(map, object, label)
    local def = game.data.gen2Maps[map]
    local o = def.objects[object]
    local t = todo(map, object)
    local text = talk(o.x, o.y, label)
    local want = firstWords(t.text)
    L.check(text:gsub("\n", " "):find(want, 1, true) and not text:find("TODO", 1, true),
      "%s: %q, no TODO (%s)", label, want, text:sub(1, 100))
  end
  game.world.clockHour = 14
  L.say("stand-in: the clock at 14:00")
  into("BEAUTIFUL_BEACH_VILLA", landing("BEAUTIFUL_BEACH_VILLA"))
  hear("BEAUTIFUL_BEACH_VILLA", 1, "Darach by day")
  hear("BEAUTIFUL_BEACH_VILLA", 3, "Caitlin")
  game.world.clockHour = 23
  L.say("stand-in: the clock at 23:00")
  into("BEAUTIFUL_BEACH_VILLA", landing("BEAUTIFUL_BEACH_VILLA"))
  hear("BEAUTIFUL_BEACH_VILLA", 2, "Darach at night")
  hear("BEAUTIFUL_BEACH_VILLA", 4, "the night plant")
  hear("BEAUTIFUL_BEACH_VILLA", 5, "the diary")
  game.world.clockHour = nil
  into("WARM_BEACH_HOUSE", landing("WARM_BEACH_HOUSE"))
  hear("WARM_BEACH_HOUSE", 1, "the grandfather")
  hear("WARM_BEACH_HOUSE", 2, "the grandmother")
  into("IVYS_HOUSE", landing("IVYS_HOUSE"))
  hear("IVYS_HOUSE", 1, "Faith")
  hear("IVYS_HOUSE", 2, "Charity")

  -- 3. The trainer card: Orange's row on the Badges card (the trainer card
  -- plan; it was a page of its own).
  local function badges()
    local c
    c = require("src.ui.Screens").push(game, "Gen2TrainerCard", {
      onClose = function() if game.stack:top() == c then game.stack:pop() end end,
    })
    L.U.wait(10)
    L.U.tap(game, "a") L.U.wait(8)
    return c
  end
  local function orangeRow(c)
    for _, row in ipairs(c.cartView.badges.rows) do if row.region == "orange" then return row end end
  end
  local function shut(c)
    for _ = 1, 3 do if game.stack:top() == c then L.U.tap(game, "b") L.U.wait(8) end end
  end
  save.gleamingOrangeBadges = {}
  local c0 = badges()
  L.check(orangeRow(c0) == nil, "no Orange badge: no Orange row")
  shut(c0)
  save.gleamingOrangeBadges = { rudy = true, danny = true }
  local c = badges()
  local row = orangeRow(c)
  L.check(row and row.won == 2 and #row.slots == 4 and row.slots[1].won and row.slots[3].won,
    "two Orange badges: Orange's row, Rudy's and Danny's")
  -- The cursor on Danny's badge: his head and the island in the footer.
  L.U.tap(game, "up") L.U.wait(4)
  L.U.tap(game, "right") L.U.tap(game, "right") L.U.wait(10)
  local cur = c.cartView.cursor
  L.check(c.cartView.badges.rows[cur.row].region == "orange" and cur.col == 3, "the cursor on Danny's badge")
  P.shot(game, "card-orange")
  shut(c)
  L.check(game.stack:top() ~= c, "the card closed")

  -- 4. Rudy's rematch.
  save.gleamingOrangeBadges = { rudy = true }
  local rudy = G.gym("rudy")
  local class = (data.gen2Trainers or data.trainers).classes.ORANGE_RUDY
  local party2 = class and class.trainers and class.trainers[2] and class.trainers[2].party or {}
  L.check(#party2 == 5 and party2[1].level == 73 and party2[5].level == 75,
    "Rudy's rematch team in the engine, 73 to 75")
  local function rudyTalk(label)
    into("SHAMOUTI_GYM", 4, 14)
    K.heal(game)
    local m = P.mark()
    local before = game.save.player.money
    -- The rematch ends on the "tomorrow" line: the same text again must
    -- count as a new page.
    game.world.lastText = nil
    P.talkAt(game, rudy.leader.at[1], rudy.leader.at[2], label)
    P.settle(game)
    return P.joined(P.since(m)), (game.save.player.money or 0) - (before or 0)
  end
  local text = rudyTalk("Rudy before Red")
  L.check(text:find("Every trick", 1, true), "before Red: his line after (%s)", text:sub(1, 80))
  game.world.events:set(G.EVENT_BEAT_RED, true)
  L.say("stand-in: Red beaten (EVENT_BEAT_RED)")
  into("SHAMOUTI_ISLAND", 10, 14)
  game.world.events:set(G.EVENT_BEAT_RED, false)
  L.check(save.gleamingRedBeaten, "noted on the next map, and kept when the event is cleared")
  local gained
  -- Phase 34, PR 3: a lost rematch (Hard's report run lost it) is fought
  -- again; rudyTalk heals and walks back into the gym.
  P.boss(game, "Rudy's rematch", {
    fight = function() text, gained = rudyTalk("Rudy's rematch") end,
    won = function() return P.log[#P.log] and P.log[#P.log].outcome == "win" end,
  })
  L.check(text:find("learned new", 1, true), "Red beaten: Rudy's rematch line (%s)", text:sub(1, 80))
  L.check(G.foughtToday(save, "rudy"), "the rematch fought today")
  L.check(gained > 0, "the prize money again (%d)", gained)
  L.check(not text:find("Thunder Wave", 1, true), "no TM twice")
  P.shot(game, "rematch")
  text = rudyTalk("Rudy the same day")
  L.check(text:find("tomorrow", 1, true), "the same day: tomorrow (%s)", text:sub(1, 80))
  save.dailyReset = save.dailyReset or {}
  save.dailyReset.day = (save.dailyReset.day or 0) - 1
  save.dailyReset.remaining = 1
  L.say("stand-in: the clock moved a day")
  game.world:checkTimeEvents()
  L.check(not G.foughtToday(save, "rudy"), "the daily reset clears the rematch")
  P.boss(game, "Rudy the next day", {
    fight = function() text = rudyTalk("Rudy the next day") end,
    won = function() return P.log[#P.log] and P.log[#P.log].outcome == "win" end,
  })
  L.check(text:find("learned new", 1, true) and G.foughtToday(save, "rudy"), "the next day, a rematch again")

  L.pass("the islanders, the TODO lines, the Orange row and Rudy's daily rematch")
end
