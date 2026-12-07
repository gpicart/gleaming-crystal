-- Phase 9, PR 2: Route 42 to the Lake of Rage (docs/dev/phase9-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/mahogany.lua
--
-- 1. Route 42 from Ecruteak's gate: Lyra's battle by the gate (scene 1, set
--    by Jasmine's win) and HM Whirlpool from her.
-- 2. Mt. Mortar's B1F: Kiyo's battle and his Tyrogue (in a Premier Ball).
-- 3. Mahogany Town: the Rage Candy Bar merchant who blocks the way east,
--    the mart's two Rockets, the Pokemon Center.
-- 4. Route 43 and its gate: the Rockets' toll.
-- 5. The Lake of Rage: Lance's ask (the mart's scene for PR 3), the Hidden
--    Power guru (TM10 and the type of a mon), the Magikarp guru's house
--    (the history, then a Magikarp measured against Ralph's record), the
--    house's sign, and wild Magikarp's lengths at the Lake.
--
-- Stand-ins, all logged: the party, the six badges and Jasmine's win (the
-- phase 8 drivers stop at Olivine), the warps that start each part, the
-- Rocket Hideout cleared for the Magikarp guru's second step (PR 3 clears
-- it for real).
--
-- Chain mode (phase 31, tools/longrun.sh): from jasmine.lua's save in
-- Olivine's gym, walking to each part; the party and money are the
-- story's, Kiyo's Tyrogue goes to the box.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "mahogany")
local Mon = require("src.battle.gen2.Mon")

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  GOT_HM05_WHIRLPOOL = 20, CLEARED_ROCKET_HIDEOUT = 40, LAKE_OF_RAGE_EXPLAINED_WEIRD_MAGIKARP = 63,
  LAKE_OF_RAGE_ASKED_FOR_MAGIKARP = 64, GOT_TM10_HIDDEN_POWER = 93, DECIDED_TO_HELP_LANCE = 99,
  GOT_TYROGUE_FROM_KIYO = 100, BEAT_JASMINE = 744, BEAT_KIYO = 1458, LYRA_ROUTE_42 = 1668,
  ROUTE_43_GATE_ROCKETS = 1709,
}

local function runtimeModule(suffix)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("runtime%." .. suffix .. "$") then return mod end
  end
end

local function itemId(polished)
  local Items = runtimeModule("Items")
  return Items and Items.engineId and Items.engineId(polished) or polished
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function objectAt(game, pred)
  for i, obj in ipairs(game.world.map.def.objects or {}) do
    if pred(obj) then return obj, i end
  end
end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

return function(game)
  L.open("mahogany")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local chained = L.start(game, "mahogany", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL" }, events = { EV.BEAT_JASMINE },
    party = 1, level = 55, partyLevel = 48, settle = W.settle,
    set = function()
      local lead = Mon.new(game.data, "TYPHLOSION", 75)
      lead.moves = { mv("FLAMETHROWER"), mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("THUNDERPUNCH") }
      local second = Mon.new(game.data, "FERALIGATR", 75)
      second.moves = { mv("SURF"), mv("CRUNCH"), mv("ICE_PUNCH") }
      game.save.party = { lead, second }
      game.save.player.money = 20000
      game.world.mapScenes.ROUTE_42 = 1
      L.say("stand-in: a Typhlosion L75 and a Feraligatr L75, Route 42's scene 1, 20000 money")
    end,
    chain = function() game.save.repelSteps = 99999 end,
  })
  local world, data, save = game.world, game.data, game.save
  if chained then
    L.check((game.world.mapScenes.ROUTE_42 or 0) == 1, "Jasmine's win set Route 42's scene (%s)",
      tostring(game.world.mapScenes.ROUTE_42))
  end

  -- 1. Route 42 and Lyra.  The mark goes first: a walk that surfs comes
  -- into Route 42 from the water by the gate and meets Lyra on the way.
  local m = P.mark()
  P.reach(game, "ROUTE_42_ECRUTEAK_GATE", 8, 4, "right", "Route 42's gate from Ecruteak")
  P.goTo(game, "ROUTE_42")
  L.check(game.world.map.id == "ROUTE_42", "Route 42 (%s)", game.world.map.id)
  P.walkTo(game, 12, 7)
  P.settle(game)
  local lyra = P.joined(P.since(m))
  L.say("Lyra's scene: %s", lyra:sub(1, 300))
  L.check(#P.log > 0 and P.log[#P.log].outcome == "win", "Lyra's battle by the gate")
  L.check(ev("GOT_HM05_WHIRLPOOL"), "HM Whirlpool from Lyra")
  L.check(P.has(game, itemId("HM_WHIRLPOOL")) or lyra:find("Whirlpool", 1, true), "Whirlpool is in the bag")
  L.check(lyra:find("gained\nHM05.", 1, true) ~= nil, "Polished's line: \"<PLAYER> gained HM05.\"")
  L.check((game.world.mapScenes.ROUTE_42 or 0) ~= 1, "the scene is over (%s)", tostring(game.world.mapScenes.ROUTE_42))
  P.shot(game, "route42")
  heal(game)

  -- 2. Mt. Mortar's B1F: Kiyo.
  P.reach(game, "MOUNT_MORTAR_B1F", 17, 4, "left", "Mt. Mortar's B1F, by Kiyo")
  world = game.world
  local kiyo = objectAt(game, function(o) return o.sprite == "SPRITE_BLACK_BELT" end)
  L.check(kiyo ~= nil, "Kiyo is on B1F")
  L.say("on %s at (%d,%d); Kiyo at (%d,%d), npc %s", game.world.map.id, game.world.player.cellX or -1,
    game.world.player.cellY or -1, kiyo.x, kiyo.y, tostring(P.npcAt(game.world, kiyo.x, kiyo.y) ~= nil))
  local before = #game.save.party
  -- Beside him (his ledge is reached the long way round).
  -- No nickname.
  P.input = function()
    if game.world.choicebox and (game.world.lastText or ""):find("nickname", 1, true) then return "b" end
  end
  local talk = P.talkFacing(game, kiyo.x, kiyo.y, "left", "Kiyo")
  P.input = nil
  L.say("Kiyo: %s", P.joined(talk):sub(1, 300))
  L.check(P.joined(talk):find("the Tyrogue you", 1, true) ~= nil, "the nickname line names Tyrogue by its name")
  L.check(ev("BEAT_KIYO"), "Kiyo's battle")
  L.check(ev("GOT_TYROGUE_FROM_KIYO"), "his Tyrogue")
  local tyrogue = game.save.party[#game.save.party]
  L.check(#game.save.party == before + 1 and tyrogue.species == "TYROGUE", "Tyrogue joins the party (%s)",
    tostring(tyrogue and tyrogue.species))
  local ball = tyrogue and ((tyrogue.caught and tyrogue.caught.ball) or tyrogue.caughtBall)
  L.say("Tyrogue: L%s, ball %s, HP %s/%s", tostring(tyrogue and tyrogue.level), tostring(ball),
    tostring(tyrogue and tyrogue.hp), tostring(tyrogue and (tyrogue.maxHp or (tyrogue.stats and tyrogue.stats.hp))))
  L.check(tyrogue and (tyrogue.hp or 0) > 0, "Tyrogue comes with its HP")
  L.check(tyrogue and tyrogue.level == 10, "at L10")
  P.shot(game, "kiyo")
  -- Tyrogue L10 waits in the box: the battles ahead are no place for it.
  L.putAway(game, #game.save.party, "Tyrogue L10 waits in the box")
  heal(game)

  -- 3. Mahogany Town.
  P.reach(game, "MAHOGANY_TOWN", 17, 9, "right")
  L.check(game.world.map.id == "MAHOGANY_TOWN", "Mahogany Town (%s)", game.world.map.id)
  P.shot(game, "town")
  local money = game.save.player.money
  P.input = function() if game.world.choicebox then return "a" end end
  m = P.mark()
  P.walkTo(game, 18, 9)
  W.step(game, "right", true)
  P.settle(game)
  P.input = nil
  local candy = P.joined(P.since(m))
  L.say("the merchant: %s", candy:sub(1, 300))
  L.check(candy:find("Savor it", 1, true) ~= nil, "the merchant sells a Rage Candy Bar")
  L.check(P.has(game, itemId("RAGECANDYBAR")), "the Rage Candy Bar is in the bag")
  L.check(game.save.player.money == money - 300, "for 300 (%d -> %d)", money, game.save.player.money)
  P.goTo(game, "MAHOGANY_MART_1F")
  L.check(game.world.map.id == "MAHOGANY_MART_1F", "the mart (%s)", game.world.map.id)
  -- The Rockets' clerk: MART_MAHOGANY_1 (Tiny Mushroom, Slowpoke Tail,
  -- Great Ball, Super Potion).
  local clerk
  for _, n in ipairs(game.world.npcs or {}) do
    if n.def and n.def.sprite == "SPRITE_PHARMACIST" and not n.hidden then clerk = n end
  end
  L.check(clerk ~= nil, "the Rockets' clerk stands at the counter")
  P.walkTo(game, clerk.cellX, clerk.cellY + 1)
  game.world.player.facing = "up"
  W.step(game, "up", true)
  L.U.tap(game, "a")
  L.waitFor("the mart to open", function()
    local top = game.stack:top()
    return top and top.martType
  end, 600)
  local mart = game.stack:top()
  local stock = {}
  for _, e in ipairs(mart.entries or {}) do stock[#stock + 1] = tostring(e.id) end
  L.say("the Rockets' mart: %s", table.concat(stock, ", "))
  L.check(#stock == 4 and stock[2] == tostring(itemId("SLOWPOKETAIL")), "Polished's MART_MAHOGANY_1")
  P.shot(game, "mart")
  for _ = 1, 40 do
    local top = game.stack:top()
    if not (top and top.martType) then break end
    L.U.tap(game, "b")
    L.U.wait(8)
  end
  W.settle(game.world)
  P.goTo(game, "MAHOGANY_TOWN")
  P.goTo(game, "MAHOGANY_POKECENTER_1F")
  P.nurse(game)
  P.goTo(game, "MAHOGANY_TOWN")

  -- 4. Route 43 and the toll.
  P.goTo(game, "ROUTE_43_MAHOGANY_GATE")
  P.goTo(game, "ROUTE_43")
  L.check(game.world.map.id == "ROUTE_43", "Route 43 (%s)", game.world.map.id)
  -- Up to the gate's door first: the trainers on the way pay their prizes.
  P.walkTo(game, 17, 36)
  heal(game)
  money = game.save.player.money
  m = P.mark()
  P.goTo(game, "ROUTE_43_GATE")
  P.goTo(game, "ROUTE_43")
  local toll = P.joined(P.since(m))
  L.say("the gate: %s", toll:sub(1, 300))
  L.check(game.save.player.money == money - 1000, "the Rockets' toll is 1000 (%d -> %d)", money, game.save.player.money)

  -- 5. The Lake of Rage.
  heal(game)
  P.goTo(game, "LAKE_OF_RAGE")
  L.check(game.world.map.id == "LAKE_OF_RAGE", "the Lake of Rage (%s)", game.world.map.id)
  P.shot(game, "lake")
  -- The red Gyarados first (debts9.lua checks the battle): Lance appears
  -- after it (`appear LAKEOFRAGE_LANCE`).
  L.check(not (function()
    for _, n in ipairs(game.world.npcs or {}) do
      if n.def and n.def.sprite == "SPRITE_LANCE" and not n.hidden then return true end
    end
  end)(), "Lance is not there before the Gyarados")
  L.say("stand-in: onto the lake's water below the Gyarados, surfing")
  game.world:warpToMapId("LAKE_OF_RAGE", 18, 23, "up"); P.settle(game)
  game.world:applyPlayerState("surf")
  game.world.player.facing = "up"
  local since = game.world.lastText or false
  L.U.tap(game, "a")
  L.U.wait(10)
  local gy = P.through(game, "the red Gyarados", since)
  L.check(P.has(game, itemId("RED_SCALE")) or P.joined(gy):find("Red Scale", 1, true), "the Red Scale")
  game.world:warpToMapId("LAKE_OF_RAGE", 20, 30, "up"); P.settle(game)
  local npc
  for _, n in ipairs(game.world.npcs or {}) do
    if n.def and n.def.sprite == "SPRITE_LANCE" and not n.hidden then npc = n end
  end
  L.check(npc ~= nil, "Lance stands by the lake")
  P.input = function() if game.world.choicebox then return "a" end end
  local ask = P.talkAt(game, npc.cellX, npc.cellY, "Lance")
  P.input = nil
  L.say("Lance: %s", P.joined(ask):sub(1, 300))
  L.check(ev("DECIDED_TO_HELP_LANCE"), "Lance's ask, answered yes")
  L.check((game.world.mapScenes.MAHOGANY_MART_1F or 0) == 1, "the mart's scene for the Hideout")

  -- The Hidden Power guru.
  P.goTo(game, "LAKE_OF_RAGE_HIDDEN_POWER_HOUSE")
  local PartyMenu = require("src.ui.gen2.PartyMenu")
  local shotGuru
  P.input = function(top)
    if game.world.choicebox then return "a" end
    local mt = top and getmetatable(top)
    if mt == PartyMenu or (top and top.partyMenu) then return "a" end
    -- The line's second page ("has a Hidden Power / of <TYPE>!").
    if (shotGuru or 0) < 4 and game.world.textbox and (game.world.lastText or ""):find("has a Hidden Power", 1, true) then
      shotGuru = (shotGuru or 0) + 1
      L.U.wait(60)
      P.shot(game, "guru-line-" .. shotGuru)
      return "a"
    end
  end
  local guru = objectAt(game, function(o) return o.sprite == "SPRITE_FAT_GUY" end)
  local said = P.talkAt(game, guru.x, guru.y, "the Hidden Power guru")
  P.input = nil
  local joined = P.joined(said)
  L.say("the guru: %s", joined:sub(1, 400))
  L.check(ev("GOT_TM10_HIDDEN_POWER"), "TM10 Hidden Power from the guru")
  local Stats = runtimeModule("battle%.Stats")
  local typeId = Stats and Stats.hiddenPowerType(game.save.party[1].dvs)
  L.say("the lead's Hidden Power: %s", tostring(typeId))
  L.check(joined:find("has a Hidden Power", 1, true) and not joined:find("{STRBUF}", 1, true),
    "the guru names the lead's Hidden Power")
  local typeName = typeId and (typeId:sub(1, 1) .. typeId:sub(2):lower()) or "?"
  L.check(joined:find(typeName, 1, true) ~= nil, "as %s", typeName)
  local leadDef = game.data.pokemon[game.save.party[1].species] or {}
  local leadName = tostring(game.save.party[1].nickname or leadDef.name or game.save.party[1].species)
  L.check(joined:find("Your " .. leadName, 1, true) ~= nil or joined:find("Your " .. leadName:upper(), 1, true) ~= nil,
    "and names the mon (%s)", leadName)
  P.shot(game, "guru")
  P.goTo(game, "LAKE_OF_RAGE")

  -- The Magikarp guru: the history first.
  P.goTo(game, "LAKE_OF_RAGE_MAGIKARP_HOUSE")
  local fisher = objectAt(game, function(o) return o.sprite == "SPRITE_FISHING_GURU" end)
  local history = P.talkAt(game, fisher.x, fisher.y, "the Magikarp guru")
  L.check(ev("LAKE_OF_RAGE_EXPLAINED_WEIRD_MAGIKARP"), "the Lake's history")
  L.say("stand-in: the Rocket Hideout cleared%s", chained and " (for this talk only)" or "")
  game.world.events:set(EV.CLEARED_ROCKET_HIDEOUT, true)
  P.talkAt(game, fisher.x, fisher.y, "the Magikarp guru, after the Hideout")
  L.check(ev("LAKE_OF_RAGE_ASKED_FOR_MAGIKARP"), "he asks for a big Magikarp")
  -- A Magikarp of the player's whose length is known (Magikarp.lua).
  local Magikarp = runtimeModule("Magikarp")
  local karp = Mon.new(game.data, "MAGIKARP", 20)
  local id = game.save.player.id
  local best = { mm = -1 }
  for _ = 1, 200 do
    local c = Mon.new(game.data, "MAGIKARP", 20)
    local mm = Magikarp.lengthMm(id, c.dvs)
    if mm > best.mm then best = { mm = mm, mon = c } end
  end
  karp = best.mon
  karp.otId, karp.ot, karp.traded = id, game.save.player.name, nil
  table.insert(game.save.party, 1, karp)
  L.say("stand-in: a Magikarp of %d mm (%s) at the head of the party", best.mm, Magikarp.text(best.mm))
  local shotKarp
  P.input = function(top)
    local mt = top and getmetatable(top)
    if mt == PartyMenu or (top and top.partyMenu) then return "a" end
    -- The line's second page ("…Hm, it measures / 1′8″.").
    if (shotKarp or 0) < 6 and game.world.textbox and (game.world.lastText or ""):find("measures", 1, true) then
      shotKarp = (shotKarp or 0) + 1
      L.U.wait(60)
      P.shot(game, "measure-line-" .. shotKarp)
      return "a"
    end
  end
  local measured = P.talkAt(game, fisher.x, fisher.y, "the Magikarp guru, measuring")
  P.input = nil
  local mj = P.joined(measured)
  L.say("measured: %s", mj:sub(1, 400))
  L.check(mj:find("measures", 1, true) and mj:find(Magikarp.text(best.mm), 1, true), "he measures it at %s",
    Magikarp.text(best.mm))
  if best.mm > 1066 then
    local rec = game.save.cartMagikarpRecord
    L.check(rec and rec.mm == best.mm, "a new record (%s)", tostring(rec and rec.mm))
    L.check(mj:find("Elixir", 1, true) ~= nil or P.has(game, itemId("ELIXIR")), "an Elixir for it")
  else
    L.check(not game.save.cartMagikarpRecord, "Ralph's record stands")
  end
  P.shot(game, "magikarp")
  if chained then
    -- The measured Magikarp away (the flag goes back after the sign).
    for i, mon in ipairs(game.save.party) do
      if mon == karp then L.putAway(game, i, "the measured Magikarp"); break end
    end
  end
  P.goTo(game, "LAKE_OF_RAGE")

  -- The house's sign: the record and its holder (after the Hideout).
  local Specials = runtimeModule("Specials")
  -- bg_event 25, 31, BGEVENT_READ, LakeOfRageFishingGuruSign.
  local sign = { x = 25, y = 31 }
  local pages = P.talkFacing(game, sign.x, sign.y, "up", "the Fishing Guru's sign")
  if pages then
    local sj = P.joined(pages)
    L.say("the sign: %s", sj:sub(1, 200))
    L.check(sj:find("Current Record", 1, true) ~= nil, "the sign shows the record")
  else
    L.say("the sign: its cell could not be reached")
    local v = { specials = { world = game.world } }
    function v:setStringBuffer(s) self.stringBuffer = s end
    function v:showRaw(s) self.shown = s end
    Specials.HANDLERS.MagikarpHouseSign(v)
    L.check(v.shown and v.shown:find("Current Record", 1, true), "the sign's special shows the record (%s)",
      tostring(v.shown))
  end
  -- The story's Hideout is hideout.lua's: its flag back.
  if chained then game.world.events:set(EV.CLEARED_ROCKET_HIDEOUT, false) end

  -- Wild Magikarp at the Lake: CheckValidMagikarpLength floors them.
  local short, n = 0, 600
  for _ = 1, n do
    local c = Mon.new(game.data, "MAGIKARP", 15, { wild = true })
    if Magikarp.lengthMm(id, c.dvs) < 1024 then short = short + 1 end
  end
  L.say("wild Magikarp at the Lake: %d of %d under 1024 mm", short, n)
  -- 90.9% of lengths are under 1024 mm; the Lake's floor keeps 40% of
  -- those and rolls the rest again, so 80.0% end short (Magikarp.invalid).
  L.check(short > n * 0.74 and short < n * 0.86, "the Lake's floor: about 80%% short, not 91%% (%d of %d)", short, n)

  L.pass("Route 42 to the Lake of Rage: Lyra and Whirlpool, Kiyo, Mahogany, the toll, Lance, the two gurus")
end
