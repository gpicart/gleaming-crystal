-- The summary in the running game (docs/dev/party-summary-plan.md,
-- PR 2; first written for phase 5, PRs 3 and 4).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/summary.lua
--
-- The party the ROM comparison uses (docs/dev/phase5.md): a shiny,
-- Adamant Cyndaquil with its hidden ability, Leftovers and four moves, at 45
-- of its HP, a poisoned female Pidgey and an egg.  Each tab in turn (Info,
-- Stats, Moves), the moves' cursor and a swap, the next mon, and B out.
-- Then the met lines (a catch, a hatch, a trade) and two eggs; and the
-- caught data the engine's setters write.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Screens = require("src.ui.Screens")

return function(game)
  L.open("summary")
  L.U.wait(30)
  local data, save = game.data, game.save
  L.check(game.world and game.world.map, "the world is up")

  local lead = Mon.new(data, "CYNDAQUIL", 30)
  lead.moves = {
    { id = "TACKLE", pp = 16, maxPp = 35 },
    { id = "EMBER", pp = 16, maxPp = 25 },
    { id = "SWIFT", pp = 16, maxPp = 20 },
    { id = "SMOKESCREEN", pp = 16, maxPp = 20 },
  }
  lead.item = "LEFTOVERS"
  lead.shiny, lead.gender, lead.status = true, "male", nil
  lead.experience = 22000
  lead.otName, lead.otId = "Kris", 50360
  lead.dvs = lead.dvs or {}
  lead.dvs.nature, lead.dvs.abilitySlot = "ADAMANT", 3
  -- The ROM run's stats (party.py writes them as they are), kept through
  -- the screen's refreshStats so the two screens can be laid over each other.
  lead.stats = { hp = 88, attack = 55, defense = 50, speed = 66, specialAttack = 70, specialDefense = 52 }
  lead.maxHp, lead.hp = 88, 45
  local second = Mon.new(data, "PIDGEY", 12)
  second.moves = { { id = "TACKLE", pp = 35, maxPp = 35 }, { id = "GUST", pp = 35, maxPp = 35 } }
  second.item, second.gender, second.status = nil, "female", "poison"
  second.otName, second.otId = "Kris", 50360
  second.stats = { hp = 34, attack = 55, defense = 50, speed = 66, specialAttack = 70, specialDefense = 52 }
  second.maxHp, second.hp = 34, 30
  local egg = Mon.new(data, "TOGEPI", 5)
  egg.isEgg, egg.eggSteps = true, 10
  save.party = { lead, second, egg }
  local refresh = Mon.refreshStats
  Mon.refreshStats = function() end

  local closed = false
  local screen = Screens.push(game, "Gen2SummaryMenu", {
    party = save.party, index = 1,
    onClose = function() closed = true; game.stack:pop() end,
  })
  L.check(screen.polishedPage ~= nil, "the summary is the cart's")
  local function shot(name)
    L.U.wait(12)
    L.U.still(game, L.out .. "/summary-" .. name .. ".png")
    L.say("shot %s", name)
  end
  local function tap(key, frames)
    L.U.tap(game, key)
    L.U.wait(frames or 6)
  end

  shot("info")
  tap("right"); shot("stats")
  tap("right"); shot("moves")
  L.check(screen.polishedPage == 2, "the third tab is Moves")
  tap("right")
  L.check(screen.polishedPage == 0, "right wraps from Moves to Info")
  tap("left")
  L.check(screen.polishedPage == 2, "left wraps from Info to Moves")
  tap("a")
  L.check(screen.polishedInfo ~= nil, "A on Moves puts the cursor on the moves")
  shot("moves-tackle")
  tap("down"); shot("moves-ember")
  tap("a")
  L.check(screen.polishedInfo.swap == 1, "A picks Ember up to swap")
  tap("down"); tap("down"); shot("moves-swap")
  tap("a")
  L.U.wait(40)
  L.check(lead.moves[4].id == "EMBER" and lead.moves[2].id == "SMOKESCREEN", "Ember and Smokescreen swapped (%s, %s)",
    lead.moves[2].id, lead.moves[4].id)
  tap("up"); tap("up"); tap("up")
  L.check(screen.polishedInfo.index == 0, "up wraps within the moves")
  tap("b")
  L.check(screen.polishedInfo == nil, "B leaves the moves")
  shot("moves-swapped")
  tap("down")
  L.check(screen.mon == second, "down shows the next mon")
  tap("left"); tap("left")
  shot("pidgey")
  tap("right"); shot("pidgey-stats")
  tap("down")
  L.check(screen.mon == egg, "down reaches the egg")
  shot("egg")
  tap("down")
  L.check(screen.mon == egg, "down stops at the last mon")
  tap("up")
  L.check(screen.mon == second and screen.polishedPage == 1, "up goes back, on the same page")
  shot("pidgey-back")
  tap("b")
  L.check(closed, "B closes the summary")

  -- PR 4: the orange page's characteristic and met line, the egg page.
  local function dvs(hp, atk, def, spe, sat, sdf, base)
    base.hp, base.attack, base.defense, base.speed = hp, atk, def, spe
    base.specialAttack, base.specialDefense = sat, sdf
    return base
  end
  lead.moves = { { id = "TACKLE", pp = 16, maxPp = 35 }, { id = "EMBER", pp = 16, maxPp = 25 } }
  dvs(2, 12, 4, 14, 13, 3, lead.dvs)
  lead.shiny = false
  lead.caught = { time = 1, level = 5, location = 1, ball = "POKE_BALL" }
  second.dvs = second.dvs or {}
  dvs(15, 5, 5, 15, 5, 5, second.dvs)
  second.dvs.nature = "ADAMANT"
  second.status = nil
  second.caught = { time = 2, level = 255, location = 2, ball = "GREAT_BALL" }
  local third = Mon.new(data, "SENTRET", 8)
  third.dvs = third.dvs or {}
  dvs(1, 1, 1, 1, 8, 1, third.dvs)
  third.dvs.nature = "ADAMANT"
  third.gender, third.status, third.item = "male", nil, nil
  third.stats = { hp = 25, attack = 55, defense = 50, speed = 66, specialAttack = 70, specialDefense = 52 }
  third.maxHp, third.hp = 25, 20
  third.caught = { time = 3, level = 0, location = 0, ball = "POKE_BALL" }
  local soon = Mon.new(data, "TOGEPI", 5)
  soon.isEgg, soon.eggSteps = true, 5
  local long = Mon.new(data, "TOGEPI", 5)
  long.isEgg, long.eggSteps = true, 50
  save.party = { lead, second, third, soon, long }
  closed = false
  screen = Screens.push(game, "Gen2SummaryMenu", {
    party = save.party, index = 1,
    onClose = function() closed = true; game.stack:pop() end,
  })
  L.check(screen.polishedPage == 0, "a new summary opens on Info")
  shot("info-caught")
  L.check(screen.cartView.characteristic == "Quick to\nflee", "Speed 14: Quick to flee (%s)",
    tostring(screen.cartView.characteristic))
  L.check(screen.cartView.metPlace == "New Bark Town", "met in New Bark Town (%s)", tostring(screen.cartView.metPlace))
  tap("down"); shot("info-hatched")
  L.check(screen.cartView.met and screen.cartView.met.how == "from Egg", "Pidgey came from an egg")
  tap("down"); shot("info-traded")
  L.check(screen.cartView.met and screen.cartView.met.how == "by trade" and screen.cartView.metPlace == nil,
    "Sentret by trade, no place")
  tap("down"); shot("egg-soon")
  L.check(screen.cartView.egg and screen.cartView.eggStatus:find("hatch soon") ~= nil, "the egg is close (%s)",
    tostring(screen.cartView.eggStatus))
  local page = screen.polishedPage
  tap("left"); tap("right"); tap("a")
  L.check(screen.polishedPage == page and screen.polishedInfo == nil, "an egg takes only up, down and B")
  tap("down"); shot("egg-long")
  L.check(screen.cartView.eggStatus:find("lot more time") ~= nil, "the other needs a lot more time")
  tap("up"); tap("up")
  L.check(screen.mon == third and screen.cartView.egg == nil, "up leaves the eggs, on the Info tab")
  tap("b")
  L.check(closed, "B closes it again")

  -- The caught data the engine's setters write (CaughtData.lua).
  local Catching = require("src.battle.gen2.Catching")
  local Breeding = require("src.core.gen2.Breeding")
  local world = game.world
  local wild = Mon.new(data, "SENTRET", 4)
  wild.caughtBall = "GREAT_BALL"
  Catching.stampCaughtData(wild, world:caughtDataOpts())
  local c = wild.caught or {}
  L.check(c.level == 4 and c.ball == "GREAT_BALL" and wild.caughtBall == nil,
    "a catch keeps its level and the thrown ball (%s, %s)", tostring(c.level), tostring(c.ball))
  L.check(c.location == world.map.def.landmark, "and the map's landmark (%s, %s)", tostring(c.location),
    tostring(world.map.def.landmark))
  local MapPalettes = require("mods.gleaming_crystal.runtime.MapPalettes")
  local period = MapPalettes.clockDaytime(world:hour())
  local want = ({ EVE = 0, MORN = 1, DAY = 2, NITE = 3 })[period]
  L.check(c.time == want, "and Polished's period, %s (%s)", period, tostring(c.time))
  local gift = Mon.new(data, "SHUCKLE", 15)
  Mon.setGiftCaughtData(gift, "unknown")
  L.check(gift.caught and gift.caught.level == 0 and gift.caught.location == 0, "a gift with an OT is by trade")
  local hatchEgg = Mon.new(data, "TOGEPI", 5)
  hatchEgg.isEgg, hatchEgg.eggSteps = true, 0
  hatchEgg.caught = { time = 2, level = 1, location = 1, ball = "LOVE_BALL" }
  save.party = { lead, hatchEgg }
  local hatched = Breeding.hatch(data, save, 2, nil, world:caughtDataOpts())
  hatched = type(hatched) == "table" and hatched or save.party[2]
  local hc = hatched and hatched.caught or {}
  L.check(hc.level == 255 and hc.ball == "LOVE_BALL" and hc.location == world.map.def.landmark,
    "a hatch is from Egg, in the egg's ball, here (%s, %s, %s)", tostring(hc.level), tostring(hc.ball),
    tostring(hc.location))
  Mon.refreshStats = refresh
  L.pass("the summary is the cart's: Info, Stats, Moves, the egg")
end
