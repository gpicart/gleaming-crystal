-- Phase 14, PR 1: the debts (docs/dev/phase14-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debts14.lua
--
-- 1. Viridian's gym: the spin slide turns the player's sprite and squeaks
--    on every step (.spin: SFX_SQUEAK and a turning step).
-- 2. Silph Co. 3F: the employee's mart is MARTTYPE_SILPH, a buy list with
--    "company swag" and no SELL.
-- 3. The Fighting Dojo: the rematches gated by trainers of other phases
--    (Walker, Lorelei's rematch, Palmer, Yellow, Agatha) stand only once
--    their event is set, each on its weekday and time.
-- 4. Oak's Lab: with Ivy's Charmander taken, Oak gives Squirtle at L10
--    with a Sitrus Berry (EVENT_GOT_A_POKEMON_FROM_OAK).
--
-- Stand-ins, all logged: the party, the League beaten, the badges, Blue
-- beaten, the power back, the flights, the clock, Ivy's starter and the
-- Dojo's gating events.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "debts14")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  TALKED_TO_OAK_IN_KANTO = 343, BEAT_BLUE = 760,
  GOT_BULBASAUR_FROM_IVY = 734, GOT_CHARMANDER_FROM_IVY = 735, GOT_SQUIRTLE_FROM_IVY = 736,
  GOT_A_POKEMON_FROM_IVY = 737, GOT_A_POKEMON_FROM_OAK = 738,
  BEAT_PALMER = 1459, BEAT_LORELEI_AGAIN = 1462, BEAT_AGATHA = 1463,
  BEAT_YELLOW = 1488, BEAT_WALKER = 1489, OPENED_MT_SILVER = 1832,
}

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("debts14")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function set(name, on) game.world.events:set(EV[name], on ~= false) end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  P.input = function() if game.world.choicebox then return "a" end end
  local function goTo(to)
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
    return P.goTo(game, to)
  end

  K.party(game)
  K.afterHallOfFame(game)
  K.badges(save, K.KANTO)
  set("BEAT_BLUE")
  L.say("stand-in: the League beaten, sixteen badges, Blue beaten")

  -- 1. The spin slide.  Every step taken while sliding plays the squeak
  -- and turns the sprite.
  local squeaks, spins = 0, 0
  local world = game.world
  local playSfxNamed = world.playSfxNamed
  world.playSfxNamed = function(self, name, ...)
    if name == "Sfx_Squeak" then squeaks = squeaks + 1 end
    return playSfxNamed(self, name, ...)
  end
  local player = world.player
  local scriptSpin = player.scriptSpin
  player.scriptSpin = function(self, ...)
    spins = spins + 1
    return scriptSpin(self, ...)
  end
  L.say("stand-in: flown to Viridian")
  game.world:warpToMapId("VIRIDIAN_CITY", 32, 9, "down"); P.settle(game)
  goTo("VIRIDIAN_GYM")
  L.check(game.world.map.id == "VIRIDIAN_GYM", "Blue's gym (%s)", game.world.map.id)
  P.walkTo(game, 7, 4)
  P.settle(game)
  local p = game.world.player
  L.say("the slide: %d spin steps, %d squeaks, %d turns, at (%d,%d)", game.world.cartSpinSteps or 0,
    squeaks, spins, p.cellX, p.cellY)
  L.check((game.world.cartSpinSteps or 0) > 0, "the gym's floor slid the player")
  L.check(squeaks == game.world.cartSpinSteps, "a squeak on every slide step (SFX_SQUEAK)")
  L.check(spins == game.world.cartSpinSteps, "the sprite turns on every slide step (STEP_SPIN)")
  world.playSfxNamed, player.scriptSpin = nil, nil
  P.shot(game, "spin")

  -- 2. Silph Co. 3F's employee.
  K.restorePower(game)
  L.say("stand-in: warped into Silph Co. 3F")
  game.world:warpToMapId("SILPH_CO_3F", 13, 5, "down"); P.settle(game)
  local mart
  local function top() local t = game.stack:top() return t and t.martType and t end
  for _, at in ipairs({ { 14, 5, "up" }, { 13, 4, "right" }, { 15, 4, "left" }, { 14, 3, "down" } }) do
    if game.world.map:isWalkableCell(at[1], at[2]) and W.route(game.world, at[1], at[2]) then
      P.walkTo(game, at[1], at[2])
      game.world.player.facing = at[3]
      W.step(game, at[3], true)
      L.U.tap(game, "a")
      for _ = 1, 300 do
        mart = top()
        if mart then break end
        L.U.wait(4)
      end
      break
    end
  end
  L.check(mart ~= nil, "Silph's mart opens")
  if mart then
    L.say("Silph's mart: %s, phase %s", tostring(mart.martType), tostring(mart.phase))
    L.check(mart.martType == "SILPH", "the dialog is Silph's (%s)", tostring(mart.martType))
    local intro = mart.text and mart.text.intro
    local first = type(intro) == "table" and intro[1]
    local line = type(first) == "table" and table.concat(first, " ") or tostring(first)
    L.say("the intro: %s", line)
    L.check(line:find("Employees like me") ~= nil, "the employee's intro (SilphMartIntroText)")
    L.check(mart.phase ~= "top", "no BUY/SELL/QUIT: straight to the list")
    for _ = 1, 60 do
      if not top() then break end
      L.U.tap(game, "b")
      L.U.wait(8)
    end
    W.settle(game.world)
    L.check(not top(), "the mart closes")
  end

  -- 3. The Dojo.  Each gated leader is absent without the event, there
  -- with it.
  -- (The `rematch` macro takes y before x.)
  local cases = {
    { "WALKER", "BEAT_WALKER", 1, 22, 8, 4, "Monday night" },
    { "LORELEI", "BEAT_LORELEI_AGAIN", 2, 22, 6, 4, "Tuesday night" },
    { "PALMER", "BEAT_PALMER", 4, 14, 3, 6, "Thursday afternoon" },
    { "YELLOW", "BEAT_YELLOW", 5, 14, 6, 6, "Friday afternoon" },
    { "AGATHA", "BEAT_AGATHA", 6, 22, 2, 4, "Saturday night" },
  }
  local function enterDojo()
    game.world:warpToMapId("SAFFRON_CITY", 9, 30, "down"); P.settle(game)
    goTo("FIGHTING_DOJO")
  end
  for _, c in ipairs(cases) do
    game.world.clockDay, game.world.clockHour = c[3], c[4]
    set(c[2], false)
    enterDojo()
    local before = P.npcAt(game.world, c[5], c[6])
    set(c[2], true)
    enterDojo()
    local after = P.npcAt(game.world, c[5], c[6])
    L.say("stand-in: %s, EVENT_%s off then on: %s, %s", c[7], c[2], tostring(before ~= nil), tostring(after ~= nil))
    L.check(game.world.map.id == "FIGHTING_DOJO", "in the Dojo (%s)", game.world.map.id)
    L.check(not before and after, "%s stands on a %s only with EVENT_%s", c[1], c[7], c[2])
  end
  P.shot(game, "dojo")
  game.world.clockDay, game.world.clockHour = nil, nil

  -- 4. Oak with Ivy's Charmander taken: Squirtle.
  set("GOT_A_POKEMON_FROM_IVY"); set("GOT_CHARMANDER_FROM_IVY"); set("OPENED_MT_SILVER")
  set("TALKED_TO_OAK_IN_KANTO")
  L.say("stand-in: Ivy's Charmander taken, Mt. Silver open; flown to Pallet Town")
  while #save.party > 5 do table.remove(save.party) end
  game.world:warpToMapId("PALLET_TOWN", 5, 6, "down"); P.settle(game)
  goTo("OAKS_LAB")
  local count = #save.party
  local m = P.mark()
  P.talkAt(game, 4, 2, "Oak")
  P.settle(game)
  L.say("Oak: %s", short(text(m), 500))
  local new = save.party[count + 1]
  L.check(new ~= nil and new.species == "SQUIRTLE", "Oak gives Squirtle (%s)", tostring(new and new.species))
  L.check(new and new.level == 10, "at L10 (%s)", tostring(new and new.level))
  local Items = runtimeModule("Items")
  local sitrus = Items and Items.engineId and Items.engineId("SITRUS_BERRY") or "SITRUS_BERRY"
  L.check(new and new.item == sitrus, "holding a Sitrus Berry (%s)", tostring(new and new.item))
  L.check(ev("GOT_A_POKEMON_FROM_OAK"), "EVENT_GOT_A_POKEMON_FROM_OAK")
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.pass("phase 14's debts: the spin slide, Silph's mart, the Dojo's gates, Oak's Kanto starter")
end
