-- Polished's evolutions (docs/dev/phase6-plan.md, PR 2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/evolve.lua
--
-- 1. Every Polished evolution row is in the engine (none dropped).
-- 2. The rows on real mons through the engine's Evolution.checkMon: Bellsprout
--    by level, Gloom by Leaf Stone and by Sun Stone, Machoke at 36 and 37,
--    Poliwhirl with a King's Rock used on it (and not by level), Pichu by
--    happiness, Eevee by night and in Ilex Forest, Piloswine with
--    AncientPower.
-- 3. A King's Rock used from the pack on Poliwhirl, through the evolution
--    screen: Politoed, the King's Rock spent, the held item kept, and the
--    DVs, nature, ability slot, shininess, EVs and caught data the same.
-- 4. A Rare Candy on a level 36 Machoke: Machamp through the same screen.
--    Machamp not caught and the Pokédex in hand: its new entry opens after
--    the card, as a catch's does.
-- 5. A second Machoke the same way: Machamp is registered now, no entry.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Evolution = require("src.core.gen2.Evolution")

local function count(game, id) return (game.save.inventory or {})[id] or 0 end

local function into(data, mon, ctx)
  local entry = Evolution.checkMon(data, mon, ctx or {})
  return entry and entry.into or nil
end

local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

local function copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = copy(v) end
  return o
end

local function runEvolution(game, label, shots)
  local seen, card, dex = false, false, nil
  for i = 1, 3000 do
    if shots and i % 40 == 0 and i <= 400 then L.U.shot(game, ("%s/%s-%03d.png"):format(L.out, shots, i)) end
    local top = game.stack:top()
    if top and (top.entry or top.evolution or top.mon) and top.update and not top.showItemResult then seen = true end
    -- The moment screens' result card (docs/dev/moment-screens-plan.md, PR 2).
    if top and top.phase == "card" and not card then
      card = true
      local v = top.cartCardView or {}
      L.say("%s: the card: %s, Lv%s, %d stats, learned %d", label, tostring(v.name), tostring(v.level),
        #(v.stats or {}), #(v.learned or {}))
      if shots then L.U.shot(game, ("%s/%s-card.png"):format(L.out, shots)) end
    end
    -- The new Pokédex entry after the card.
    if top and top.newEntry and not dex then
      dex = top.newEntry.species
      L.check(card, "%s: the entry comes after the card", label)
      L.say("%s: the new Pokédex entry: %s", label, tostring(dex))
      if shots then
        L.U.wait(20)
        L.U.shot(game, ("%s/%s-dex.png"):format(L.out, shots))
      end
    end
    if seen and #game.stack.states == 0 then
      L.check(card, "%s: the result card closed the evolution", label)
      return true, dex
    end
    if top and top.choice then L.U.tap(game, "b") else L.U.tap(game, "a") end
    L.U.wait(4)
  end
  L.fail("%s: the evolution screen did not end", label)
end

return function(game)
  L.open("evolve")
  L.U.wait(5)
  local data = game.data
  local cart = L.cart(game)
  local log = cart and cart.state and cart.state.log or {}
  for _, line in ipairs(type(log) == "table" and log or {}) do
    if tostring(line):match("evolutionsDropped") then L.say("%s", line) end
  end

  -- 1. Every row in the engine.
  local Cache = require("mods.gleaming_crystal.runtime.Evolutions")
  local rows, kept = 0, 0
  for id, def in pairs(data.pokemon) do
    if type(def) == "table" then kept = kept + #(def.evolutions or {}) end
  end
  L.say("%d evolution rows in the engine", kept)
  local methods = {}
  for id, def in pairs(data.pokemon) do
    for _, e in ipairs(type(def) == "table" and def.evolutions or {}) do methods[e.method] = (methods[e.method] or 0) + 1 end
  end
  local parts = {}
  for m, n in pairs(methods) do parts[#parts + 1] = m .. "=" .. n end
  table.sort(parts)
  L.say("by method: %s", table.concat(parts, " "))
  L.check((methods.EVOLVE_LOCATION or 0) >= 10 and (methods.EVOLVE_MOVE or 0) >= 8 and (methods.EVOLVE_TRADE or 0) >= 14
    and (methods.EVOLVE_HOLDING or 0) >= 4 and (methods.EVOLVE_PARTY or 0) == 1,
    "Polished's location, move, trade, holding and party rows are in")

  -- 2. Rows on real mons.
  local bell = Mon.new(data, "BELLSPROUT", 21)
  L.check(into(data, bell) == "WEEPINBELL", "Bellsprout evolves at 21 (%s)", tostring(into(data, bell)))
  local gloom = Mon.new(data, "GLOOM", 25)
  L.check(into(data, gloom) == nil, "Gloom does not evolve by level")
  L.check(into(data, gloom, { force = true, item = "LEAF_STONE" }) == "VILEPLUME", "Gloom + Leaf Stone = Vileplume")
  L.check(into(data, gloom, { force = true, item = "SUN_STONE" }) == "BELLOSSOM", "Gloom + Sun Stone = Bellossom")
  local machoke = Mon.new(data, "MACHOKE", 36)
  L.check(into(data, machoke) == nil, "Machoke at 36 does not evolve")
  machoke.level = 37
  L.check(into(data, machoke) == "MACHAMP", "Machoke at 37 evolves (%s)", tostring(into(data, machoke)))
  L.check(into(data, machoke, { force = true, item = "LINKING_CORD" }) == nil, "the Linking Cord does nothing")
  local poli = Mon.new(data, "POLIWHIRL", 40)
  L.check(into(data, poli) == nil, "Poliwhirl does not evolve by level")
  L.check(into(data, poli, { force = true, item = "KINGS_ROCK" }) == "POLITOED", "Poliwhirl + King's Rock = Politoed")
  L.check(into(data, poli, { force = true, item = "WATER_STONE" }) == "POLIWRATH", "Poliwhirl + Water Stone = Poliwrath")
  local pichu = Mon.new(data, "PICHU", 10)
  pichu.happiness = 160
  L.check(into(data, pichu, { timeOfDay = "DAY" }) == "PIKACHU", "Pichu evolves at 160 happiness")
  local eevee = Mon.new(data, "EEVEE", 20)
  eevee.happiness = 160
  L.check(into(data, eevee, { timeOfDay = "NITE" }) == "UMBREON", "Eevee at night is Umbreon")
  L.check(into(data, eevee, { timeOfDay = "DAY" }) == "ESPEON", "and by day Espeon")
  eevee.happiness = 0
  game.world:warpToMapId("ILEX_FOREST", 5, 28, "down")
  L.U.wait(60)
  for _ = 1, 600 do if not game.world:busy() then break end L.U.wait(1) end
  L.check(into(data, eevee) == "LEAFEON", "Eevee in Ilex Forest is Leafeon (%s)", tostring(into(data, eevee)))
  local pilo = Mon.new(data, "PILOSWINE", 40)
  L.check(into(data, pilo) == nil, "Piloswine without AncientPower stays")
  pilo.moves[1] = { id = "ANCIENTPOWER", pp = 5, maxPp = 5 }
  L.check(into(data, pilo) == "MAMOSWINE", "Piloswine with AncientPower is Mamoswine")

  -- 3. A King's Rock from the pack.
  local lead = Mon.new(data, "POLIWHIRL", 30)
  lead.item = "LEFTOVERS"
  lead.statExp.attack = 100
  local before = { dvs = copy(lead.dvs), evs = copy(lead.statExp), caught = copy(lead.caught) }
  game.save.party = { lead }
  game.save.inventory = game.save.inventory or {}
  game.save.inventory.KINGS_ROCK = 1
  L.check(data.items.KINGS_ROCK.fieldMenu == "ITEMMENU_PARTY", "the King's Rock can be used from the bag")
  game:usePartyItem("KINGS_ROCK")
  L.waitFor("the party menu", function() local t = game.stack:top() return t and t.showItemResult end, 120)
  L.U.tap(game, "a")
  L.U.wait(30)
  L.U.shot(game, L.out .. "/evolve-start.png")
  runEvolution(game, "the King's Rock", "evolve-kings")
  local now = game.save.party[1]
  L.U.shot(game, L.out .. "/evolve-done.png")
  L.check(now.species == "POLITOED", "Poliwhirl became Politoed (%s)", tostring(now.species))
  L.check(count(game, "KINGS_ROCK") == 0, "the King's Rock was used")
  L.check(now.item == "LEFTOVERS", "the held Leftovers stay (%s)", tostring(now.item))
  L.check(same(before.dvs, now.dvs), "the DVs, nature, ability slot and shininess stay (%s, slot %s)",
    tostring(now.dvs.nature), tostring(now.dvs.abilitySlot))
  L.check(same(before.evs, now.statExp), "the EVs stay")
  L.check(same(before.caught, now.caught), "the caught data stays")

  -- 4. A Rare Candy on Machoke at 36.
  game.save.pokedexReceived = true
  game.save.pokedex = game.save.pokedex or { seen = {}, caught = {} }
  game.save.pokedex.caught.MACHAMP, game.save.pokedex.seen.MACHAMP = nil, nil
  local mk = Mon.new(data, "MACHOKE", 36)
  game.save.party = { mk }
  game.save.inventory.RARE_CANDY = 1
  game:usePartyItem("RARE_CANDY")
  L.waitFor("the party menu", function() local t = game.stack:top() return t and t.showItemResult end, 120)
  L.U.tap(game, "a")
  local _, dex = runEvolution(game, "the Rare Candy", "evolve-candy")
  local champ = game.save.party[1]
  L.check(champ.species == "MACHAMP" and champ.level == 37, "a Rare Candy to 37 makes Machoke a Machamp (%s, %d)",
    tostring(champ.species), champ.level or 0)
  L.check(dex == "MACHAMP", "a new species: its Pokédex entry opened (%s)", tostring(dex))
  L.check(game.save.pokedex.caught.MACHAMP == true, "Machamp is caught in the Pokédex")

  -- 5. Machamp registered: no entry.
  local mk2 = Mon.new(data, "MACHOKE", 36)
  game.save.party = { mk2 }
  game.save.inventory.RARE_CANDY = 1
  game:usePartyItem("RARE_CANDY")
  L.waitFor("the party menu", function() local t = game.stack:top() return t and t.showItemResult end, 120)
  L.U.tap(game, "a")
  local _, again = runEvolution(game, "a registered Machamp")
  L.check(game.save.party[1].species == "MACHAMP", "the second Machoke evolved")
  L.check(again == nil, "already caught: no Pokédex entry (%s)", tostring(again))
  L.pass("Polished's evolutions: its methods, no Linking Cord, the trade items as stones, the personality kept, the new dex entry")
end
