-- Phase 13, PR 5b: Celadon City (docs/dev/phase13-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/celadon.lua
--
-- 1. Erika's gym: the Rainbow Badge and TM19 Giga Drain.
-- 2. The Hotel's Room 2: Mr. Hyper trains one stat for a Bottle Cap
--    (Special_HyperTrain, the 3x2 stat menu).
-- 3. The Mansion's manager brews the mint tea: two flavors, a new nature
--    (Special_MintTeaPickMon, Special_MintTeaChangeNature).
-- 4. The Game Corner's prize room: a TM and an Eevee for coins
--    (Special_DisplayCoinCaseBalance, Special_GameCornerPrizeMonCheckDex).
-- 5. The Dept. Store, Home Decor and the University walked into.
-- 6. Eusine shows the beasts not caught yet (SpecialSeenMon).
--
-- Stand-ins, all logged: the party, the League beaten, the power restored
-- (PR 4), Route 7's Snorlax woken (PR 5a), the warp to Celadon's east edge,
-- a Bottle Cap and a Mint Leaf (Polished's Mint Leaf comes from the Battle
-- Factory, phase 14), the Coin Case and coins, Eusine come back from Tin
-- Tower (TinTower1F.asm clears his flag).
--
-- Chain mode (phase 31, tools/longrun.sh): from lavender.lua's save in
-- Celadon, past Route 7's Snorlax.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "celadon")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  TALKED_TO_MR_HYPER = 314, GOT_TM19_GIGA_DRAIN = 337, BEAT_ERIKA = 756,
  ROUTE_7_SNORLAX = 2023, FOUGHT_SUICUNE = 717,
}

return function(game)
  L.open("celadon")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local Items = require("mods.gleaming_crystal.runtime.Items")
  local Stats = require("mods.gleaming_crystal.runtime.battle.Stats")
  local CoinCase = require("src.core.gen2.CoinCase")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function count(id) return (game.save.inventory or {})[Items.engineId(id)] or 0 end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end

  -- The answers: script menu choices (a 2D menu's as {row, col}) and
  -- yes/no, in order; a yes/no with none queued is YES.
  local choices, yesno = {}, {}
  P.input = function(top)
    local id = top and top.screenId
    if game.world.choicebox then
      local yes = table.remove(yesno, 1)
      if yes == false then return "b" end
      return "a"
    end
    -- The prize screen (PrizeCorner.lua): the queued row on the shelf it
    -- opens on, its question, the lines; B once nothing is queued.
    if top and top.cartPrize then
      if top.message then return "a" end
      if top.confirm then
        if not top:yesNoVisible() then return nil end
        local yes = table.remove(yesno, 1)
        return yes == false and "b" or "a"
      end
      local want = choices[1]
      if want == nil then return "b" end
      if (top.index or 1) < want then return "down" end
      if (top.index or 1) > want then return "up" end
      table.remove(choices, 1)
      return "a"
    end
    if id == "Gen2ScriptMenu" then
      local want = choices[1]
      if want == nil then return "b" end
      local row, col = want, 1
      if type(want) == "table" then row, col = want[1], want[2] end
      if (top.row or 1) < row then return "down" end
      if (top.row or 1) > row then return "up" end
      if (top.col or 1) < col then return "right" end
      if (top.col or 1) > col then return "left" end
      table.remove(choices, 1)
      return "a"
    end
  end
  -- Celadon's cut tree (32,34) closes the gym's corner: cut on the way.
  local function goTo(to)
    if game.world.map.id == "CELADON_CITY" then K.cutTrees(game, W, P) end
    return P.goTo(game, to)
  end

  local chained = L.start(game, "celadon", {
    -- 318: EVENT_RESTORED_POWER_TO_KANTO.
    badges = K.JOHTO, events = { 318, EV.ROUTE_7_SNORLAX }, party = 1, level = 85, partyLevel = 85,
    settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
      K.restorePower(game)
      L.say("stand-in: Route 7's Snorlax woken (PR 5a)")
    end,
  })
  world, save = game.world, game.save
  P.reach(game, "CELADON_CITY", 43, 10, "left", "Celadon's east edge")
  local standInsBefore = #P.standIns
  P.shot(game, "celadon-city")

  -- 1. Erika.
  goTo("CELADON_GYM")
  L.check(game.world.map.id == "CELADON_GYM", "Erika's gym (%s)", game.world.map.id)
  K.cutTrees(game, W, P)
  K.heal(game)
  local m = P.mark()
  -- Phase 34, PR 3: a loss is fought again, healed (Hard's run lost here).
  P.boss(game, "Erika", {
    fight = function() P.talkAt(game, 5, 3, "Erika") end,
    won = function() return ev("BEAT_ERIKA") end,
  })
  L.say("Erika: %s", short(text(m), 500))
  L.check(ev("BEAT_ERIKA") and K.hasKanto(save, "RAINBOW"), "Erika beaten, the Rainbow Badge")
  L.check(ev("GOT_TM19_GIGA_DRAIN"), "TM19 Giga Drain")
  P.shot(game, "erika")
  goTo("CELADON_CITY")

  -- 2. Mr. Hyper: Speed (row 1, column 2) on the lead.
  -- In chain mode the run's own Bottle Cap, when it has one (phase 32).
  if not (chained and (save.inventory[Items.engineId("BOTTLE_CAP")] or 0) > 0) then
    save.inventory[Items.engineId("BOTTLE_CAP")] = 1
    L.say("stand-in: a Bottle Cap")
  else
    L.say("the run's own Bottle Cap (%d in the bag)", save.inventory[Items.engineId("BOTTLE_CAP")])
  end
  local capsBefore = count("BOTTLE_CAP")
  goTo("CELADON_HOTEL_1F")
  goTo("CELADON_HOTEL_2F")
  goTo("CELADON_HOTEL_ROOM_2")
  L.check(game.world.map.id == "CELADON_HOTEL_ROOM_2", "the Hotel's Room 2 (%s)", game.world.map.id)
  local lead = save.party[1]
  local before = lead.stats.speed
  choices, yesno = { { 1, 2 } }, { true, false }
  m = P.mark()
  P.talkAt(game, 3, 2, "Mr. Hyper")
  P.settle(game)
  local hyper = text(m)
  L.say("Mr. Hyper: %s", short(hyper, 600))
  local trained = lead.dvs and lead.dvs.hyperTrained or {}
  L.check(trained.speed and not trained.attack, "Speed alone Hyper Trained (%s)",
    table.concat((function() local t = {} for k in pairs(trained) do t[#t + 1] = k end return t end)(), ","))
  L.check(count("BOTTLE_CAP") == capsBefore - 1 and ev("TALKED_TO_MR_HYPER"), "the cap taken, Mr. Hyper met")
  L.check(hyper:find("improved", 1, true), "\"improved ...'s stats!\"")
  L.say("Speed %d -> %d", before, lead.stats.speed)
  goTo("CELADON_HOTEL_2F")
  goTo("CELADON_HOTEL_1F")
  goTo("CELADON_CITY")

  -- 3. The mint tea: Spicy liked, Sweet disliked is Brave (1 * 5 - 5 + 2).
  save.inventory[Items.engineId("MINT_LEAF")] = 1
  L.say("stand-in: a Mint Leaf (the Battle Factory's, phase 14)")
  goTo("CELADON_MANSION_1F")
  L.check(game.world.map.id == "CELADON_MANSION_1F", "the Mansion (%s)", game.world.map.id)
  local want = Stats.NATURES[(1 - 1) * 5 + (3 - 1) + 1]
  choices, yesno = { 1, 3 }, { true }
  m = P.mark()
  P.talkAt(game, 1, 5, "the Mansion's manager")
  P.settle(game)
  local tea = text(m)
  L.say("the manager: %s", short(tea, 600))
  L.check(lead.dvs.nature == want, "the lead is %s now (%s)", tostring(want), tostring(lead.dvs.nature))
  L.check(count("MINT_LEAF") == 0, "the Mint Leaf taken")
  L.check(tea:find("different somehow", 1, true), "\"looks different somehow!\"")
  P.shot(game, "mint-tea")
  goTo("CELADON_CITY")

  -- 4. The prize room: TM32 and an Eevee.
  save.inventory[Items.engineId("COIN_CASE")] = 1
  CoinCase.giveCoins(save, 9999)
  L.say("stand-in: the Coin Case and 9999 coins")
  goTo("CELADON_GAME_CORNER_PRIZE_ROOM")
  local coins0, party0 = CoinCase.coins(save), #save.party
  choices, yesno = { 1 }, { true }
  m = P.mark()
  P.talkFacing(game, 2, 2, "up", "the TM vendor") -- across the counter
  P.settle(game)
  L.say("the TM vendor: %s", short(text(m), 300))
  L.check(CoinCase.coins(save) < coins0, "a TM bought (%d coins left)", CoinCase.coins(save))
  CoinCase.giveCoins(save, 9999 - CoinCase.coins(save))
  L.say("stand-in: the coins topped up to 9999 (the Eevee is 6666)")
  choices, yesno = { 2 }, { true, false }
  m = P.mark()
  P.talkFacing(game, 5, 2, "up", "the Pokemon vendor")
  P.settle(game)
  L.say("the Pokemon vendor: %s", short(text(m), 300))
  local got = save.party[#save.party]
  L.check(#save.party == party0 + 1 and got.species == "EEVEE", "an Eevee from the prize room (%s)",
    tostring(got and got.species))
  P.shot(game, "prize-room")
  goTo("CELADON_CITY")

  -- The buildings with no new special: the Dept. Store, Home Decor, the
  -- University (its tutors are the engine's Special_MoveTutor).
  for _, map in ipairs({ "CELADON_DEPT_STORE_1F", "CELADON_HOME_DECOR_STORE_1F", "CELADON_UNIVERSITY_1F" }) do
    goTo(map)
    L.check(game.world.map.id == map, "into %s", map)
    goTo("CELADON_CITY")
  end

  -- 5. Eusine.
  -- 3.3.0 places him by the story (UpdateEusineVisibility): at home from
  -- Suicune's battle until he has seen the three beasts.
  world.events:set(EV.FOUGHT_SUICUNE, true)
  L.say("stand-in: Suicune fought, so Eusine is home")
  goTo("EUSINES_HOUSE")
  L.check(game.world.map.id == "EUSINES_HOUSE", "Eusine's house (%s)", game.world.map.id)
  local seen = save.pokedex and save.pokedex.seen or {}
  for _, beast in ipairs({ "RAIKOU", "ENTEI", "SUICUNE" }) do seen[beast] = nil end
  m = P.mark()
  P.talkAt(game, 2, 3, "Eusine")
  P.settle(game)
  L.say("Eusine: %s", short(text(m), 500))
  seen = save.pokedex and save.pokedex.seen or {}
  L.check(seen.RAIKOU and seen.ENTEI and seen.SUICUNE, "the three beasts seen (SpecialSeenMon)")
  goTo("CELADON_CITY")
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass((chained and "chain: " or "") .. "Celadon: Erika, Mr. Hyper, the mint tea, the prize room, Eusine")
end
