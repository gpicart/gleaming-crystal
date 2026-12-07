-- The party menu in the running game (docs/dev/party-summary-plan.md,
-- PR 1; first written for phase 5, PR 5).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/party.lua
--
-- A shiny Cyndaquil with Leftovers at 45 of 88, a poisoned female
-- Butterfree (two types, a ten-letter name next to a badge), a fainted
-- Sentret, an egg, a paralysed level 100 Mareep holding mail at 5 of 200
-- and an asleep Hoothoot.  The list and its card, the submenu on a mon and
-- on the egg, the switch's held row, an item's message, a TM's labels, the
-- battle's submenu and an empty party.  The view (Party.view) is checked
-- along the way: no Cancel row, the card's types, the prompt in the bar.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Screens = require("src.ui.Screens")

return function(game)
  L.open("party")
  L.U.wait(30)
  local data, save = game.data, game.save
  L.check(game.world and game.world.map, "the world is up")
  local function mk(species, level, hp, maxHp, extra)
    local mon = Mon.new(data, species, level)
    mon.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
    mon.item, mon.status, mon.shiny, mon.gender = nil, nil, false, "male"
    for k, v in pairs(extra or {}) do mon[k] = v end
    mon.stats = mon.stats or {}
    mon.stats.hp = maxHp
    mon.maxHp, mon.hp = maxHp, hp
    return mon
  end
  local egg = mk("TOGEPI", 5, 0, 0)
  egg.isEgg, egg.eggSteps = true, 5
  local cyndaquil = mk("CYNDAQUIL", 30, 45, 88, { item = "LEFTOVERS", shiny = true })
  cyndaquil.moves = {
    { id = "EMBER", pp = 25, maxPp = 25 }, { id = "QUICK_ATTACK", pp = 30, maxPp = 30 },
    { id = "SMOKESCREEN", pp = 20, maxPp = 20 }, { id = "FLAME_CHARGE", pp = 20, maxPp = 20 },
  }
  save.party = {
    cyndaquil,
    mk("BUTTERFREE", 12, 30, 34, { gender = "female", status = "poison" }),
    mk("SENTRET", 8, 0, 25),
    egg,
    mk("MAREEP", 100, 5, 200, { gender = "female", status = "paralysis", item = "FLOWER_MAIL" }),
    mk("HOOTHOOT", 15, 20, 40, { status = "sleep" }),
  }
  save.party[2].nickname = "Butterfree"
  local refresh = Mon.refreshStats
  Mon.refreshStats = function() end
  local stack = game.stack
  local function push(opts)
    opts.onCancel = opts.onCancel or function() stack:pop() end
    Screens.push(game, "Gen2PartyMenu", opts)
    return stack:top()
  end
  local function shot(name)
    L.U.wait(30)
    L.U.still(game, L.out .. "/party-" .. name .. ".png")
    L.say("shot %s", name)
  end
  local function tap(key, frames)
    L.U.tap(game, key)
    L.U.wait(frames or 6)
  end
  local function view(screen) return screen.polishedView or {} end

  game.partyMenuCursor = 1
  local screen = push({ submenu = true })
  shot("list")
  L.check(screen:count() == 6, "no Cancel row: the count is the party's (%s)", tostring(screen:count()))
  local v = view(screen)
  L.check(v.card and #v.card.types == 1 and v.card.types[1] == "FIRE",
    "a single type is one pill (%s)", v.card and table.concat(v.card.types, ",") or "no card")
  L.check(v.card.itemName ~= nil and #v.card.moves == 4, "the card has the item and four moves")
  L.check(v.prompt and not tostring(v.prompt):find("Cancel"), "the prompt is in the bar")
  tap("up")
  L.check(screen.index == 6, "up from the first row wraps to the last mon, not to Cancel")
  tap("down")
  tap("a"); shot("submenu")
  -- Switch: the second row of Summary, Switch, ...
  tap("down"); tap("a"); tap("down"); tap("down"); shot("switch")
  L.check(view(screen).held == 1, "the switch's held row")
  tap("b")
  L.check(stack:top() == screen and not screen.switchFrom, "B drops the held row and stays")
  screen.index = 2; L.U.wait(4); shot("two-types")
  v = view(screen)
  L.check(v.card and #v.card.types == 2, "Butterfree's card has two types")
  screen.index = 4; L.U.wait(4); shot("egg")
  L.check(view(screen).card and view(screen).card.egg, "the egg's card")
  tap("a"); shot("egg-submenu")
  tap("b")
  screen.index = 1
  screen:showItemResult(1, { text = "Cyndaquil's HP was\nrestored.", delay = 0 })
  shot("message")
  tap("a")
  L.check(not screen.itemResult, "the message goes with A")
  stack:pop()

  -- A TM: Able, Not able, Learned on the rows.
  cyndaquil.moves[1] = { id = "FLAMETHROWER", pp = 15, maxPp = 15 }
  screen = push({ tmhm = { move = "FLAMETHROWER" } })
  shot("tm")
  v = view(screen)
  L.check(v.rows[1].tmhm == "Learned", "Cyndaquil knows it (%s)", tostring(v.rows[1].tmhm))
  stack:pop()

  -- The battle's submenu.
  screen = push({ battleSubmenu = true })
  tap("a"); shot("battle-submenu")
  stack:pop()

  -- No Pokémon: the prompt says so, A leaves.
  local depth = #stack.states
  screen = push({ party = {}, submenu = true })
  shot("empty")
  tap("a")
  L.check(#stack.states == depth, "A on an empty party leaves")

  Mon.refreshStats = refresh
  L.pass("the party menu is the cart's")
end
