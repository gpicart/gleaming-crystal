-- Polished's capture in the running game (docs/dev/phase7-plan.md, PR 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/balls.lua
--
-- 1. The hook and the Friend Ball's 150 are the cart's.
-- 2. A real wild battle against a Pidgey at full HP: Poke Balls thrown from
--    the battle screen until one holds; each throw's rate is Polished's
--    GetModifiedCaptureRate for the real mon (tools/rom/capture_rate.py runs
--    the same case on the ROM), and the ball rocks as often as the roll says.
-- 3. The odds over many throws through the `catch.rate` chain: a Poke Ball on
--    a full-HP Pidgey holds (208/256)^4 of the time, near 44% (Crystal's
--    single roll gave 33%), and a Heavy Ball on a Snorlax at its rate.
-- 4. A Heal Ball catch heals the mon into the party; a Friend Ball catch has
--    happiness 150.
-- 5. A critical capture (the roll forced): four little stars fly out of the
--    ball as its halves close, and "A critical capture!"
--    comes before "Gotcha!".  CRIT_FRAMES=1 also writes a frame every 2
--    steps of the throw (crit-NNN.png) for a GIF.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Catching = require("src.battle.gen2.Catching")
local Runtime = require("src.mods.Runtime")

return function(game)
  L.open("balls")
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up (%s)", tostring(world and world.map and world.map.id))
  local data, save = game.data, game.save
  local Balls
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("battle%.Balls$") then Balls = mod end
  end
  L.check(Balls ~= nil, "the cart's Balls module is loaded")
  L.check(Runtime.wantsHook("catch.rate"), "the catch.rate hook is installed")
  L.check(Catching.FRIEND_BALL_HAPPINESS == 150, "the Friend Ball gives 150 (%s)",
    tostring(Catching.FRIEND_BALL_HAPPINESS))

  local lead = Mon.new(data, "CYNDAQUIL", 30)
  lead.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
  lead.item = nil
  save.party = { lead }
  save.pokedex = { seen = {}, caught = {} }
  save.inventory = save.inventory or {}
  save.inventory.POKE_BALL = 30
  save.inventory.HEAL_BALL = 3
  save.inventory.FRIEND_BALL = 3

  local function battleWith(wild)
    L.check(world:startBattle({ wild = wild }), "a wild battle with %s starts", wild.species)
    local screen
    L.waitFor("the battle screen", function()
      local top = game.stack:top()
      if top and top.battle then screen = top return true end
    end, 600)
    L.waitFor("the battle menu", function()
      if screen.phase == "menu" then return true end
      L.U.tap(game, "a")
      return false
    end, 2500)
    return screen
  end

  -- Waits for the throw to play out: the menu again, or the battle gone.
  local function settle(screen)
    for _ = 1, 3000 do
      if game.stack:top() ~= screen and not (screen.battle and not screen.battle.over) then return "over" end
      if game.stack:top() == screen and screen.phase == "menu" then return "menu" end
      if screen.phase == "naming" or (game.stack:top() ~= screen) then L.U.tap(game, "b") else L.U.tap(game, "a") end
      L.U.wait(2)
    end
    return "stuck"
  end

  -- 2. Poke Balls at a full-HP Pidgey.
  local pidgey = Mon.new(data, "PIDGEY", 3, { wild = true })
  pidgey.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
  pidgey.item, pidgey.status = nil, nil
  local screen = battleWith(pidgey)
  local enemy = screen.battle.enemy
  local want = Balls.modifiedRate({ ball = "POKE_BALL", hp = enemy.hp, maxHp = enemy.maxHp, catchRate = 255, types = {} })
  L.say("Pidgey L3 %d/%d HP: Polished's rate %d (for the ROM: tools/rom/capture_rate.py)", enemy.hp, enemy.maxHp, want)
  -- 2b. Phase 24, PR 1: CATCH RATE.  The bag opened over this wild battle,
  -- on the Balls pocket: off shows nothing; Percent and Marks show the
  -- chance Balls.probability gives for this Pidgey; a trainer battle shows
  -- nothing.
  do
    local Options, CatchRate
    for name, mod in pairs(package.loaded) do
      if type(name) == "string" and name:find("runtime%.Options$") then Options = mod end
      if type(name) == "string" and name:find("ui%.CatchRate$") then CatchRate = mod end
    end
    L.check(Options and CatchRate, "the CATCH RATE modules are loaded")
    L.check(Options.get(save, "catchRate") == "off", "CATCH RATE is Off by default")
    local pBall = Balls.probability(want, 0, false)
    screen:openPack()
    local pack = game.stack:top()
    L.check(pack and pack.drawList, "the bag is open over the battle")
    for _ = 1, 6 do
      if pack:pocket().id == "BALL" then break end
      pack:switchPocket(1)
    end
    L.check(pack:pocket().id == "BALL", "the Balls pocket")
    L.check(CatchRate.target(CatchRate.state) == screen, "the bag knows the battle it is over")
    local pv = CatchRate.preview(screen, "POKE_BALL")
    L.check(pv and math.abs(pv.chance - pBall) < 1e-9, "the Poke Ball's preview %.1f%% (Balls.probability %.1f%%)",
      (pv and pv.chance or 0) * 100, pBall * 100)
    L.check(Balls.preview(screen.battle, "MASTER_BALL", enemy, data.pokemon.PIDGEY, {}).certain,
      "the Master Ball is certain")
    L.U.wait(10); L.U.still(game, L.out .. "/catchrate-off.png")
    -- The numbers open once Kurt is back from the Slowpoke Well (event 49).
    local events = game.world.events
    events:set(CatchRate.KURT_EVENT, false)
    L.check(CatchRate.openNow() == false, "before Kurt: no numbers")
    events:set(CatchRate.KURT_EVENT, true)
    L.check(CatchRate.openNow() == true, "Kurt is home: the numbers")
    Options.set(save, "catchRate", "percent")
    L.U.wait(10); L.U.still(game, L.out .. "/catchrate-percent.png")
    L.say("CATCH RATE Percent: Poke Ball %s", tostring(CatchRate.text("percent", pv)))
    -- The bag's cards ask CatchRate.forMenu (the old list's drawList is not drawn).
    local tagFor = CatchRate.forMenu(pack, "percent")
    L.check(tagFor and tagFor("POKE_BALL") == CatchRate.text("percent", pv),
      "the bag's tag for the Poke Ball: %s", tostring(tagFor and tagFor("POKE_BALL")))
    save.gleamingBagView = "grid"
    L.U.wait(10); L.U.still(game, L.out .. "/catchrate-percent-grid.png")
    save.gleamingBagView = nil
    Options.set(save, "catchRate", "marks")
    L.U.wait(10); L.U.still(game, L.out .. "/catchrate-marks.png")
    L.say("CATCH RATE Marks: Poke Ball %s", tostring(CatchRate.text("marks", pv)))
    L.check(CatchRate.forMenu(pack, "off") == nil, "no tag with CATCH RATE Off")
    L.check(CatchRate.target({ battle = { wild = false, enemy = enemy } }) == nil, "nothing in a trainer battle")
    L.check(CatchRate.target({ tutorial = true, battle = screen.battle }) == nil, "nothing in the catching lesson")
    Options.set(save, "catchRate", "off")
    L.U.tap(game, "b")
    L.waitFor("the battle menu again", function()
      if game.stack:top() == screen and screen.phase == "menu" then return true end
      L.U.tap(game, "b")
      return false
    end, 600)
  end

  local throws, caught, shotWobble = 0, false, false
  while throws < 12 and not caught do
    throws = throws + 1
    enemy.hp = enemy.maxHp
    screen:useItem("POKE_BALL")
    local last = Balls.last or {}
    L.check(last.rate == want, "throw %d: rate %d (%s)", throws, want, tostring(last.rate))
    local cart = screen.battle.cartBallThrow or {}
    if not shotWobble and screen.anim then
      L.U.wait(40); L.U.still(game, L.out .. "/balls-wobble.png"); shotWobble = true
    end
    local wobbles = 0
    local finished = settle(screen)
    wobbles = screen.ballThrow and screen.ballThrow.wobble or 0
    L.say("throw %d: %s, critical %s, %d wobble checks passed, the ball rocked %d times", throws,
      last.caught and "caught" or "broke free", tostring(last.critical), last.shakes or -1, math.max(0, wobbles - 1))
    caught = last.caught
    if not caught then L.check(finished == "menu", "a broken ball goes back to the menu (%s)", finished) end
  end
  L.check(caught, "a Poke Ball held within %d throws", throws)
  L.U.wait(30)
  local got = save.party[2]
  L.check(got and got.species == "PIDGEY", "Pidgey joined the party")

  -- 3. The odds through the hook chain (no catch tail).
  local function odds(species, level, ball, n)
    local mon = Mon.new(data, species, level, { wild = true })
    local def = data.pokemon[species]
    local hits, rate = 0, nil
    for _ = 1, n do
      -- a fresh battle per throw: the Heavy Ball's change stays for a battle
      local fake = { save = { pokedex = { caught = {} }, inventory = {} }, player = lead, turn = 0,
        random = function(k) return love.math.random(k) - 1 end }
      local ok, r = Runtime.call("catch.rate", function() return false, 0 end, ball, mon, def,
        { battle = fake, random = fake.random, maxHp = mon.maxHp })
      if ok then hits = hits + 1 end
      rate = r
    end
    return hits / n, rate
  end
  local p, r = odds("PIDGEY", 3, "POKE_BALL", 4000)
  local expect = (Balls.wobbleChance(r) / 256) ^ 4
  L.check(math.abs(p - expect) < 0.03, "Poke Ball on a full Pidgey: %.1f%% (rate %d, Polished's %.1f%%)", p * 100, r,
    expect * 100)
  local snorlax = data.pokemon.SNORLAX
  L.say("Snorlax: catch rate %s, weight %s hg", tostring(snorlax and snorlax.catchRate),
    tostring((Balls.cache:data("pokedex").entries.SNORLAX or {}).weight))
  p, r = odds("SNORLAX", 30, "HEAVY_BALL", 2000)
  L.check(r == 21, "Heavy Ball on a full Snorlax: rate 21 as on the ROM (%s), %.1f%% held", tostring(r), p * 100)
  -- The cartridge's quirk: HeavyBallMultiplier adds into wEnemyMonCatchRate,
  -- so a second Heavy Ball in the same battle starts from the raised rate.
  local m = Mon.new(data, "SNORLAX", 30, { wild = true })
  local same = { save = { pokedex = { caught = {} }, inventory = {} }, player = lead, turn = 0, random = function() return 255 end }
  local _, r1 = Balls.attempt(same, "HEAVY_BALL", m, snorlax, { maxHp = m.maxHp })
  local _, r2 = Balls.attempt(same, "HEAVY_BALL", m, snorlax, { maxHp = m.maxHp })
  L.check(r1 == 21 and r2 == 35, "two Heavy Balls in one battle: rates %s then %s (65, then 105 in wEnemyMonCatchRate)",
    tostring(r1), tostring(r2))

  -- 4. A Heal Ball and a Friend Ball, both made to hold.
  local function sureThrow(species, ball, hurt)
    local mon = Mon.new(data, species, 4, { wild = true })
    mon.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
    mon.item = nil
    local s = battleWith(mon)
    if hurt then s.battle.enemy.hp, s.battle.enemy.status = 1, "poison" end
    s.battle.random = function() return 0 end
    s:useItem(ball)
    settle(s)
    L.U.wait(30)
    return save.party[#save.party]
  end
  local healed = sureThrow("RATTATA", "HEAL_BALL", true)
  L.check(healed and healed.species == "RATTATA" and healed.hp == healed.maxHp and healed.status == nil,
    "a Heal Ball's Rattata joins at full HP, cured (%s/%s, %s)", tostring(healed and healed.hp),
    tostring(healed and healed.maxHp), tostring(healed and healed.status))
  local friend = sureThrow("SENTRET", "FRIEND_BALL", false)
  L.check(friend and friend.species == "SENTRET" and friend.happiness == 150,
    "a Friend Ball's Sentret has happiness 150 (%s)", tostring(friend and friend.happiness))
  L.U.still(game, L.out .. "/balls-after.png")

  -- 5. A critical capture.
  do
    local mon = Mon.new(data, "HOOTHOOT", 4, { wild = true })
    mon.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
    mon.item = nil
    local s = battleWith(mon)
    s.battle.random = function() return 0 end
    local threshold = Balls.criticalThreshold
    Balls.criticalThreshold = function() return 256 end
    game.driverSpeed = 1
    s:useItem("POKE_BALL")
    Balls.criticalThreshold = threshold
    L.check(s.battle.cartBallThrow and s.battle.cartBallThrow.critical, "the throw is a critical capture")
    L.check(s.anim and s.anim.cartCriticalStars, "its runner plays the stars")
    local stars, frames, n = 0, os.getenv("CRIT_FRAMES") == "1", 0
    for i = 1, 260 do
      local runner = s.anim
      if not runner then break end
      local count = 0
      for _, st in ipairs(runner.objects and runner.objects.structs or {}) do
        if st.index ~= 0 and st.objectId == "CART_CRITICAL_STAR" then count = count + 1 end
      end
      stars = math.max(stars, count)
      if frames and i % 2 == 0 then
        n = n + 1
        L.U.still(game, ("%s/crit-%03d.png"):format(L.out, n))
      end
      if count == 4 and not frames and stars == 4 and i % 2 == 0 then
        L.U.still(game, L.out .. "/crit-stars.png")
      end
      L.U.wait(1)
    end
    L.check(stars == 4, "four stars out of the ball (%d)", stars)
    local seen
    for _ = 1, 600 do
      if s.message and tostring(s.message):find("critical capture", 1, true) then seen = true break end
      if s.messagePages and s.messagePages[1] and tostring(s.messagePages[1]):find("critical capture", 1, true) then
        seen = true break
      end
      L.U.wait(1)
    end
    L.check(seen, "the line says it: %q", Balls.CRITICAL_LINE)
    L.U.wait(120)
    L.U.still(game, L.out .. "/crit-line.png")
    game.driverSpeed = nil
    settle(s)
    L.U.wait(30)
    local hoot = save.party[#save.party]
    L.check(hoot and hoot.species == "HOOTHOOT", "and the Hoothoot is caught")
  end

  L.pass("Polished's capture")
end
