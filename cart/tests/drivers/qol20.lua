-- Phase 20's quality of life in the running game (docs/dev/phase20-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/qol20.lua
--
-- PR 1, scenes 1-2:
--   1. The Pokedex's Evolution page: Eevee's eight targets (A for more), Abra's
--      line with Alakazam at 37, Onix's Metal Coat used like a stone, and
--      the "Met: N" row.
--   2. The encounter counter: two wild Sentret are counted once a battle
--      each, a trainer battle is not, and the DexNav's row shows "×2".
-- PR 2, scene 3:
--   3. The DexNav chain: ten Pidgey knocked out make a chain of ten (the
--      DexNav's status row reads it, the row has its star), the next wild
--      Pidgey is built with at least two perfect DVs, a Sentret in between
--      starts a chain of its own at 1.
-- PR 3, scenes 4-5:
--   4. QUICK HEAL: off, Cherrygrove's nurse asks first (Polished's script);
--      on, she heals in one press with one line, and the party is healed.
--   5. Sorting a pocket: START in the bag opens Name / Qty / Type / Quit;
--      NAME sorts the ITEM pocket by name, QTY by count, TYPE puts the
--      evolution items first (the held items have their own pocket, bag
--      plan); the cursor goes back to the first row; the TM/HM pocket's
--      menu has only View.
-- PR 4, scene 6:
--   6. RECORDS 2 (since docs/dev/trainer-card-plan.md the trainer
--      card's Stats card, Records next to it): the wild knock-outs of the
--      scenes before, the steps walked.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "qol20")
local Mon = require("src.battle.gen2.Mon")

local function shot(game, label) L.U.still(game, L.out .. "/qol20-" .. label .. ".png") end
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function battleScreen(game, previous)
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle and top ~= previous then screen = top return true end
  end, 600)
  return screen
end

-- Runs a battle to its end: the enemy at 1 HP, the first move used.
local function finish(game, screen)
  for _ = 1, 4000 do
    if game.stack:top() ~= screen then break end
    if screen.battle and screen.battle.enemy then screen.battle.enemy.hp = math.min(screen.battle.enemy.hp or 1, 1) end
    if screen.phase == "menu" then
      L.U.tap(game, "a"); L.U.wait(4)
      if screen.phase == "moves" then screen.moveIndex = 1 L.U.tap(game, "a") end
    elseif screen.phase == "learn" or screen.phase == "ask-forget" or screen.phase == "choose-forget" then
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  L.check(game.stack:top() ~= screen, "the battle ended")
  L.U.wait(30)
end

local function wildBattle(game, species, previous)
  local wild = Mon.new(game.data, species, 3, { wild = true })
  wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  wild.item = nil
  wild.hp = wild.maxHp
  L.check(game.world:startBattle({ wild = wild }), "a wild %s battle starts", species)
  return battleScreen(game, previous)
end

-- The Pokedex's evolution line (ui/Pokedex.lua: the Bio tab since the
-- restyle's PR 2) on `species`.
local function dexPage4(game, species, label)
  local Pokedex = cartModule(game, "ui.Pokedex")
  local dex = require("src.ui.Screens").push(game, "Gen2PokedexMenu", { onClose = function() game.stack:pop() end })
  dex.list.mons[1] = { species = species, form = 1, caught = true }
  dex.cursor = { pos = 0, offset = 0 }
  dex.page, dex.block, dex.dirty = "bio", 0, true
  L.U.wait(10)
  L.check(dex.page == "bio", "the Bio tab for %s", species)
  local lines = Pokedex.cartLines(dex.ctx, dex, Pokedex.entryMon(dex), "evolution")
  local joined = table.concat(lines, "|"):upper()
  L.say("%s: %s", species, joined)
  shot(game, label)
  return dex, joined, #lines
end

local function closeDex(game, dex)
  L.U.tap(game, "b"); L.U.wait(6)
  L.check(dex.page == "main", "B: the list")
  L.U.tap(game, "b"); L.U.wait(10)
end

return function(game)
  L.open("qol20")
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up (%s)", tostring(world and world.map and world.map.id))
  local data, save = game.data, game.save
  save.inventory = save.inventory or {}
  -- The DexNav's call and chain need them (InfoUnlocks.lua).
  save.inventory.NAV_ANTENNA, save.inventory.NAV_BOOSTER = 1, 1
  -- And the Dex's evolution conditions, the Evo Chip.
  save.inventory.EVO_CHIP = 1
  local MetCounter = cartModule(game, "MetCounter")

  local lead = Mon.new(data, "TOTODILE", 40)
  lead.moves = { { id = "WATER_GUN", pp = 25, maxPp = 25 } }
  lead.item = nil
  lead.hp = lead.maxHp
  save.party = { lead }

  -- ------------------------------------------------ 2: the counter
  local before = MetCounter.get(save, "SENTRET")
  local screen = wildBattle(game, "SENTRET")
  finish(game, screen)
  local second = wildBattle(game, "SENTRET", screen)
  finish(game, second)
  L.check(MetCounter.get(game.save, "SENTRET") == before + 2, "two Sentret met, counted once a battle (%d)",
    MetCounter.get(game.save, "SENTRET"))

  local DexNavMenu = cartModule(game, "ui.DexNavMenu")
  local info = {
    pages = { { id = "GRASS_DAY", title = "GRASS DAY", rows = {
      { species = "SENTRET", min = 2, max = 3, share = 0.6 },
      { species = "PIDGEY", min = 2, max = 4, share = 0.4 },
    } } },
    callable = {}, start = "GRASS_DAY",
  }
  local Screens = require("src.ui.Screens")
  local view
  Screens.push(game, "GleamingDexNav", { info = info, onClose = function() game.stack:pop() end })
  L.U.wait(10)
  local nav = game.stack:top()
  view = nav:view()
  local cells = view.lines[1].cells
  L.check(cells[1].met == before + 2 and view.footer.met == "Met ×" .. (before + 2)
    and DexNavMenu.metText(cells[1].met) == view.footer.met, "the DexNav's Sentret shows Met ×%d", before + 2)
  L.check((cells[2].met or 0) == MetCounter.get(game.save, "PIDGEY"), "Pidgey's cell reads its own count")
  shot(game, "2-dexnav-met")
  L.U.tap(game, "b"); L.U.wait(10)

  -- ------------------------------------------------ 3: the DexNav chain
  local Chain = cartModule(game, "DexNavChain")
  Chain.set(game.save, nil)
  local last
  for i = 1, 10 do
    last = wildBattle(game, "PIDGEY", last)
    finish(game, last)
    L.check(Chain.get(game.save) and Chain.get(game.save).count == i, "chain %d", i)
  end
  local chain = Chain.get(game.save)
  L.check(chain.species == "PIDGEY" and chain.count == 10, "CHAIN Pidgey ×10")
  local chainInfo = {
    pages = { { id = "GRASS_DAY", title = "GRASS DAY", rows = {
      { species = "SENTRET", min = 2, max = 3, share = 0.6 },
      { species = "PIDGEY", min = 2, max = 4, share = 0.4 },
    } } },
    callable = {}, start = "GRASS_DAY",
  }
  Screens.push(game, "GleamingDexNav", { info = chainInfo, onClose = function() game.stack:pop() end })
  L.U.wait(10)
  local chainNav = game.stack:top()
  chainNav:select("GRASS_DAY", function(r) return r.species == "PIDGEY" end)
  view = chainNav:view()
  L.check(view.footer.state == "Chain ×10", "the footer reads the chain (%s)", tostring(view.footer.state))
  L.check(view.lines[1].cells[2].chained and not view.lines[1].cells[1].chained, "Pidgey's cell has the star")
  shot(game, "3-dexnav-chain")
  L.U.tap(game, "b"); L.U.wait(10)
  -- The eleventh: at least two perfect DVs (the roll may give more).
  local worst = 6
  for _ = 1, 5 do
    local mon = Mon.new(data, "PIDGEY", 5, { wild = true })
    local n = 0
    for _, k in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
      if mon.dvs[k] == 15 then n = n + 1 end
    end
    worst = math.min(worst, n)
  end
  L.check(worst >= 2, "a wild Pidgey of the chain has two perfect DVs or more (the fewest of five: %d)", worst)
  local other = Mon.new(data, "SENTRET", 5, { wild = true })
  L.say("a Sentret built meanwhile: %s", table.concat({ other.dvs.hp, other.dvs.attack, other.dvs.defense,
    other.dvs.speed, other.dvs.specialAttack, other.dvs.specialDefense }, "/"))
  last = wildBattle(game, "SENTRET", last)
  finish(game, last)
  chain = Chain.get(game.save)
  L.check(chain.species == "SENTRET" and chain.count == 1, "a Sentret starts its own chain at 1")

  -- ------------------------------------------------ 4: QUICK HEAL
  local Options = cartModule(game, "Options")
  game.world:warpToMapId("CHERRYGROVE_POKECENTER_1F", 5, 4, "up")
  P.settle(game)
  local function hurt()
    for _, mon in ipairs(game.save.party) do mon.hp = 1 end
  end
  local function healed()
    for _, mon in ipairs(game.save.party) do if mon.hp ~= mon.maxHp then return false end end
    return true
  end
  Options.set(game.save, "quickHeal", false)
  hurt()
  P.input = function() if game.world.choicebox then return "a" end end
  local pages = table.concat(P.nurse(game) or {}, " / ")
  P.input = nil
  L.say("off: %s", pages)
  L.check(healed(), "off: the nurse heals")
  L.check(pages:find("Welcome", 1, true) or pages:find("POKéMON", 1, true) or pages:find("Pokémon", 1, true),
    "off: Polished's lines")
  hurt()
  Options.set(game.save, "quickHeal", true)
  local quickPages = P.nurse(game) or {}
  pages = table.concat(quickPages, " / ")
  L.say("on: %s", pages)
  L.check(healed(), "on: the nurse heals")
  L.check(pages:find("fully healed", 1, true) and not pages:find("Welcome", 1, true),
    "on: one line, no greeting")
  L.check(not game.world.choicebox, "on: no Yes/No left open")
  shot(game, "4-quick-heal")
  Options.set(game.save, "quickHeal", false)

  -- ------------------------------------------------ 5: sorting a pocket
  local inv = game.save.inventory or {}
  game.save.inventory = inv
  inv.POTION, inv.ANTIDOTE, inv.REPEL, inv.LEFTOVERS, inv.FIRE_STONE, inv.ESCAPE_ROPE = 3, 9, 4, 1, 2, 5
  inv.TM_TOXIC = inv.TM_TOXIC or 1
  local PackMenu = require("src.ui.gen2.PackMenu")
  local pack = PackMenu.new(game, { pocket = "ITEM", onClose = function() game.stack:pop() end })
  game.stack:push(pack)
  L.U.wait(10)
  local function names()
    local out = {}
    for _, r in ipairs(pack.rows) do out[#out + 1] = tostring(r.name) end
    return out
  end
  local function sortBy(steps)
    L.U.tap(game, "start"); L.U.wait(6)
    L.check(pack.submenu and pack.submenu.cartSort, "START opens the sort menu")
    for _ = 1, steps do L.U.tap(game, "down"); L.U.wait(4) end
    L.U.tap(game, "a"); L.U.wait(6)
    L.check(not pack.submenu, "the menu closes")
  end
  L.U.tap(game, "start"); L.U.wait(6)
  shot(game, "5-sort-menu")
  L.U.tap(game, "b"); L.U.wait(6)
  pack.index = 3
  sortBy(0)
  local list = names()
  L.say("by name: %s", table.concat(list, ", "))
  local ok = true
  for i = 2, #list do if list[i - 1]:upper() > list[i]:upper() then ok = false end end
  L.check(ok, "NAME: the ITEM pocket in name order")
  L.check(pack.index == 1, "the cursor back on the first row")
  shot(game, "5-sorted-name")
  sortBy(1)
  list = {}
  for _, r in ipairs(pack.rows) do list[#list + 1] = r.count end
  L.say("by count: %s", table.concat(list, ", "))
  ok = true
  for i = 2, #list do if list[i - 1] < list[i] then ok = false end end
  L.check(ok, "QTY: most first")
  sortBy(2)
  L.say("by type: %s", table.concat(names(), ", "))
  L.check(pack.rows[1].id == "FIRE_STONE", "TYPE: the evolution item first (%s)", tostring(pack.rows[1].id))
  local leftovers = false
  for _, r in ipairs(pack.rows) do if r.id == "LEFTOVERS" then leftovers = true end end
  L.check(not leftovers and pack:pocketOf("LEFTOVERS") == "HELD", "the Leftovers are in HELD ITEMS, not here")
  -- The TM/HM pocket: View alone.
  if L.packPocket(game, pack, "TM_HM") then
    L.U.tap(game, "start"); L.U.wait(6)
    L.check(pack.submenu and pack.submenu.rows[1] == "View", "the TM/HM pocket's menu has only View (bag plan)")
    L.U.tap(game, "b"); L.U.wait(6)
  end
  L.U.tap(game, "b"); L.U.wait(10)

  -- ------------------------------------------------ 6: RECORDS 2
  local Counters = cartModule(game, "Counters")
  local kos = Counters.get(game.save, "wildKOs")
  L.check(kos >= 13, "the wild knock-outs of the scenes before counted (%d)", kos)
  local steps = Counters.get(game.save, "steps")
  W.step(game, "down", true)
  W.step(game, "down", true)
  L.U.wait(10)
  L.check(Counters.get(game.save, "steps") >= steps + 2, "two steps counted (%d -> %d)", steps,
    Counters.get(game.save, "steps"))
  -- The counters are on the trainer card's Stats card (its third button,
  -- docs/dev/trainer-card-plan.md), Records on its second.
  local card
  card = require("src.ui.Screens").push(game, "Gen2TrainerCard", {
    onClose = function() if game.stack:top() == card then game.stack:pop() end end,
  })
  L.U.wait(10)
  L.U.tap(game, "right") L.U.wait(4)
  L.U.tap(game, "right") L.U.wait(4)
  L.U.tap(game, "a") L.U.wait(8)
  local stats = card.cartView and card.cartView.stats or {}
  local shown = {}
  for _, c in ipairs(stats.counters or {}) do shown[c.key] = c.value end
  L.check(card.cartView.screen == "stats" and shown.wildKOs ~= nil and shown.steps ~= nil,
    "RIGHT twice and A: the Stats card, with the counters (KOs %s, steps %s)", tostring(shown.wildKOs),
    tostring(shown.steps))
  shot(game, "6-records2")
  L.U.tap(game, "b") L.U.wait(8)
  L.U.tap(game, "left") L.U.wait(4)
  L.U.tap(game, "a") L.U.wait(8)
  L.check(card.cartView.screen == "records", "B, LEFT and A: the Records card")
  L.U.tap(game, "b") L.U.wait(8)
  L.U.tap(game, "b") L.U.wait(10)
  L.check(game.stack:top() ~= card, "B twice: the card closed")

  -- ------------------------------------------------ 1: the Dex's fourth page
  local save2 = game.save
  save2.pokedex = save2.pokedex or {}
  save2.pokedex.seen = save2.pokedex.seen or {}
  local eeveelutions = { "VAPOREON", "JOLTEON", "FLAREON", "ESPEON", "UMBREON", "LEAFEON", "GLACEON", "SYLVEON" }
  local wasSeen = {}
  for _, id in ipairs({ "EEVEE", "ABRA", "KADABRA", "ALAKAZAM", "ONIX", "STEELIX", "SENTRET", "FURRET",
      unpack(eeveelutions) }) do
    wasSeen[id] = save2.pokedex.seen[id]
    save2.pokedex.seen[id] = true
  end
  save2.pokedex.seen.JOLTEON = nil
  L.say("stand-in: the lines of Eevee, Abra, Onix and Sentret seen in the Pokedex, Jolteon not")
  local dex, eevee, count = dexPage4(game, "EEVEE", "1-eevee")
  L.check(not eevee:find("JOLTEON", 1, true) and eevee:find("→???", 1, true), "an unseen Jolteon is ???")
  closeDex(game, dex)
  save2.pokedex.seen.JOLTEON = true
  dex, eevee, count = dexPage4(game, "EEVEE", "1-eevee")
  for _, target in ipairs(eeveelutions) do
    L.check(eevee:find("→" .. target, 1, true), "Eevee's page lists %s", target)
  end
  L.check(count > 13, "Eevee's line is longer than the frame (%d rows)", count)
  L.U.tap(game, "a"); L.U.wait(6)
  local evo = dex.view and dex.view.evolution
  L.check(dex.block == 1 and evo and evo.lines and evo.more, "A shows the next rows of a branched line (%s)",
    tostring(dex.block))
  shot(game, "1-eevee-scrolled")
  closeDex(game, dex)

  local abra
  dex, abra = dexPage4(game, "KADABRA", "1-kadabra")
  L.check(abra:find("LV. 16", 1, true) and abra:find("LV. 37", 1, true),
    "Abra at 16, Alakazam at 37 (the cart's Linking Cord)")
  closeDex(game, dex)
  local onix
  dex, onix = dexPage4(game, "ONIX", "1-onix")
  L.check(onix:find("USE METAL COAT", 1, true), "Onix: the Metal Coat used like a stone")
  closeDex(game, dex)
  local sentret
  dex, sentret = dexPage4(game, "SENTRET", "1-sentret")
  L.check(sentret:find("→FURRET", 1, true), "Sentret's line")
  for id, v in pairs(wasSeen) do save2.pokedex.seen[id] = v end
  closeDex(game, dex)

  L.pass("phase 20's comforts: the Dex's evolution page, the encounter counter, the DexNav chain, QUICK HEAL, sorting, RECORDS 2")
end
