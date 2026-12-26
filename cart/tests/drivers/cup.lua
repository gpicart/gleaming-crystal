-- Phase 28, PR 4: the weekly cup in the running game
-- (docs/dev/phase28-plan.md, cart/runtime/Cup.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/cup.lua
--
--   1. A LITTLE week: the steward at the Indigo Plateau's Pokemon Center;
--      the AGENDA's week part names the rule.  Three picked on the Tower's
--      screen with a Tyranitar among them: refused, the week not spent.
--   2. Three first stages: three fights at level 50, won: 8 BP, a Bottle
--      Cap, RECORDS 2's CUPS at 1, the AGENDA row gone, the party at its own
--      levels.  Talked to again: the week's cup is done.
--   3. The next week: MONOTYPE.  Three with no shared type refused; the
--      Rock line entered and won: a second Bottle Cap, CUPS at 2.
--   Phase 29:
--   4. NO ITEMS: a Scyther holding a Leftovers entered; no Pokemon on either
--      side holds anything in the three fights; won: a third Bottle Cap.
--   5. RENTAL: six offered on the Tower's screen, three picked and fought
--      with, the party not used; won: a fourth Bottle Cap.
--   6. Both rivals' last battles won, a rival week: Cap waits in the final
--      (his class and name in the battle), beaten; Laser's turn next.
--   7. RESULTS from the steward's menu: a line per rule and the final won
--      against Cap.
--
-- Stand-ins, all logged: the Hall of Fame, the party, the day counter
-- (DailyObjects.today), the foes' level (20: the flow is driven, not the
-- AI), the rivals' last battles won.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "cup")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("cup")
  L.U.wait(30)
  local save, data = game.save, game.data
  local Cup = runtimeModule("Cup")
  local DailyObjects = runtimeModule("DailyObjects")
  local Counters = runtimeModule("Counters")
  local Items = runtimeModule("Items")
  local T = runtimeModule("TowerChallenge")
  L.check(Cup and DailyObjects and Counters and Items and T, "the cart's modules are loaded")
  local ScriptMenu = require("src.ui.gen2.ScriptMenu")
  local function count(id) return (save.inventory or {})[Items.engineId(id)] or 0 end

  -- Chain mode (phase 32, the long run's extras): the run's save, its Hall
  -- of Fame, the walk to the steward; the party is lent (the rules want
  -- these five) and the run's points come back after.
  local chained = L.start(game, "cup", {
    badges = K.JOHTO, party = 1, settle = W.settle,
    set = function()
      K.afterHallOfFame(game)
      game.save.hallOfFame = game.save.hallOfFame or {}
      game.save.hallOfFame.entered = true
    end,
  })
  save = game.save
  L.check((save.hallOfFame or {}).entered, "the Hall of Fame entered")
  local pointsBefore = chained and (save.cartBattlePoints or 0) or 0
  L.lendParty(game, "Scyther, Larvitar, Dratini L50, Tyranitar L70, Pupitar L60", function()
  save.party = {
    K.mon(data, "SCYTHER", 50, { "X_SCISSOR", "AERIAL_ACE", "SWORDS_DANCE", "QUICK_ATTACK" }),
    K.mon(data, "LARVITAR", 50, { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "AERIAL_ACE" }),
    K.mon(data, "DRATINI", 50, { "EXTREMESPEED", "THUNDERBOLT", "FLAMETHROWER", "ICE_BEAM" }),
    K.mon(data, "TYRANITAR", 70, { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "ICE_BEAM" }),
    K.mon(data, "PUPITAR", 60, { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "AERIAL_ACE" }),
  }
  K.heal(game)
  end)
  local levels = {}
  for i, m in ipairs(save.party) do levels[i] = m.level end

  local today = DailyObjects.today
  local day = 35
  DailyObjects.today = function() return day end
  L.say("stand-in: the day counter at %d (a LITTLE week)", day)
  L.check(Cup.ruleFor(save, day) == "LITTLE", "day %d: LITTLE", day)
  local foeTeam, rivalTeam = Cup.foeTeam, Cup.rivalTeam
  Cup.foeTeam = function(...)
    local team = foeTeam(...)
    for _, m in ipairs(team) do m.level = 20 end
    return team
  end
  Cup.rivalTeam = function(...)
    local team = rivalTeam(...)
    for _, m in ipairs(team) do m.level = 20 end
    return team
  end
  L.say("stand-in: the foes at level 20")
  P.smartMoves = true
  save.cartBattlePoints = 0

  local WANT = { 1, 2, 4 }
  local MENU = 1
  local entered = {}
  P.input = function(top)
    if top and top.cartLabel then
      if top.itemResult or top.submenu then return "a" end
      for n, slot in ipairs(WANT) do
        if top.cartLabel(slot, top.party[slot]) ~= T.LABELS[n] then
          if top.index < slot then return "down" end
          if top.index > slot then return "up" end
          entered[#entered + 1] = slot
          return "a"
        end
      end
      return "a"
    end
    if top and getmetatable(top) == ScriptMenu then
      local want = MENU or 1
      if (top.row or 1) < want then return "down" end
      if (top.row or 1) > want then return "up" end
      return "a"
    end
    if game.world and game.world.choicebox then return "a" end
  end

  local function steward(label)
    if chained then
      P.reach(game, Cup.MAP, Cup.X, Cup.Y + 2, "up", "the cup's steward")
    else
      game.world:warpToMapId(Cup.MAP, Cup.X, Cup.Y + 2, "up")
    end
    P.settle(game)
    entered = {}
    local m = P.mark()
    P.talkAt(game, Cup.X, Cup.Y, label)
    P.settle(game)
    return P.joined(P.since(m))
  end

  -- ------------------------------------------------ 1: refused
  local week = Cup.agendaRows(save, day)
  L.check(L.agendaText(week[1]) == "Weekly Cup: Little rules", "the AGENDA's row: %s", L.agendaText(week[1]))
  local said = steward("LITTLE, with a Tyranitar")
  L.say("the steward: %s", said:sub(1, 300))
  L.check(said:find("LITTLE", 1, true), "the week's rule named")
  L.check(Cup.state.last == "refused" and said:find("evolved", 1, true), "refused (%s)", tostring(Cup.state.last))
  L.check(#entered == 3, "three picked on the Tower's screen (%d)", #entered)
  L.check(not Cup.entered(Cup.record(save), day), "the week not spent")

  -- ------------------------------------------------ 2: LITTLE won
  WANT = { 1, 2, 3 }
  local caps = count(Cup.PRIZE)
  local points = tonumber(save.cartBattlePoints) or 0
  said = steward("LITTLE")
  L.say("the cup: %s", said:sub(1, 400))
  L.check(Cup.state.last == "won", "the LITTLE cup won (%s, %s wins)", tostring(Cup.state.last),
    tostring(Cup.state.wins))
  L.check(said:find("Fight 3 of 3", 1, true), "three fights")
  L.check((tonumber(save.cartBattlePoints) or 0) == points + Cup.BP_CUP, "8 BP (%s)", tostring(save.cartBattlePoints))
  L.check(count(Cup.PRIZE) == caps + 1, "a Bottle Cap (%d -> %d)", caps, count(Cup.PRIZE))
  L.check(Counters.value(save, "cups") == "1", "RECORDS 2: CUPS 1")
  L.check(#Cup.agendaRows(save, day) == 0, "the AGENDA row gone")
  for i, m in ipairs(save.party) do
    L.check(m.level == levels[i], "%s at its own level (%d)", m.species, m.level)
  end
  MENU = 2
  said = steward("the same week")
  MENU = 1
  L.check(Cup.state.last == "done" and said:find("next", 1, true), "the week's cup done (%s)",
    tostring(Cup.state.last))

  -- ------------------------------------------------ 3: MONOTYPE
  day = day + 7
  L.say("stand-in: the day counter at %d", day)
  L.check(Cup.ruleFor(save, day) == "MONOTYPE", "next week: MONOTYPE")
  L.check(L.agendaText(Cup.agendaRows(save, day)[1]) == "Weekly Cup: Monotype rules", "the AGENDA: %s",
    L.agendaText(Cup.agendaRows(save, day)[1]))
  WANT = { 1, 2, 3 }
  said = steward("MONOTYPE, mixed")
  L.check(Cup.state.last == "refused" and said:find("share a type", 1, true), "three with no type shared: refused")
  WANT = { 2, 4, 5 }
  caps = count(Cup.PRIZE)
  said = steward("MONOTYPE, Rock")
  L.say("the cup: %s", said:sub(1, 400))
  L.check(Cup.state.last == "won", "the MONOTYPE cup won (%s, %s wins)", tostring(Cup.state.last),
    tostring(Cup.state.wins))
  L.check(count(Cup.PRIZE) == caps + 1, "a second Bottle Cap (the first MONOTYPE cup)")
  L.check(Counters.value(save, "cups") == "2", "RECORDS 2: CUPS 2")
  L.check((tonumber(save.cartBattlePoints) or 0) == points + 2 * Cup.BP_CUP, "16 BP in all")
  P.shot(game, "cup")

  -- What each battle held: the trainer, and every item on both sides.
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  local battles = {}
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      local row = { trainer = b.trainer, items = {}, mine = {} }
      for _, m in ipairs(b.party or {}) do
        row.mine[#row.mine + 1] = m.species
        if m.item and m.item ~= 0 then row.items[#row.items + 1] = tostring(m.item) end
      end
      for _, m in ipairs(b.enemyParty or {}) do
        if m.item and m.item ~= 0 then row.items[#row.items + 1] = tostring(m.item) end
      end
      battles[#battles + 1] = row
    end
    return b
  end

  -- ------------------------------------------------ 4: NO ITEMS
  day = 56
  L.say("stand-in: the day counter at %d", day)
  L.check(Cup.ruleFor(save, day) == "NO_ITEMS", "day %d: NO ITEMS", day)
  save.party[1].item = Items.engineId("LEFTOVERS")
  L.say("stand-in: the Scyther holds a Leftovers")
  WANT, battles = { 1, 2, 3 }, {}
  caps = count(Cup.PRIZE)
  said = steward("NO ITEMS")
  L.say("the cup: %s", said:sub(1, 400))
  L.check(Cup.state.last == "won", "the NO ITEMS cup won (%s)", tostring(Cup.state.last))
  L.check(said:find("without", 1, true), "the steward says the items stay out")
  L.check(#battles == 3, "three battles (%d)", #battles)
  for i, b in ipairs(battles) do
    L.check(#b.items == 0, "fight %d: nobody holds anything (%s)", i, table.concat(b.items, ","))
  end
  L.check(save.party[1].item == Items.engineId("LEFTOVERS"), "the Scyther keeps its Leftovers")
  L.check(count(Cup.PRIZE) == caps + 1, "a third Bottle Cap (the first NO ITEMS cup)")

  -- ------------------------------------------------ 5: RENTAL
  day = 63
  L.say("stand-in: the day counter at %d", day)
  L.check(Cup.ruleFor(save, day) == "RENTAL", "day %d: RENTAL", day)
  WANT, battles = { 1, 3, 5 }, {}
  caps = count(Cup.PRIZE)
  said = steward("RENTAL")
  L.say("the cup: %s", said:sub(1, 400))
  L.check(Cup.state.last == "won", "the RENTAL cup won (%s)", tostring(Cup.state.last))
  L.check(#entered == 3, "three picked of the six (%d)", #entered)
  local partySpecies = {}
  for _, m in ipairs(save.party) do partySpecies[m.species] = true end
  local rented = battles[1] and battles[1].mine or {}
  L.say("rented: %s", table.concat(rented, ", "))
  local fromParty = 0
  for _, sp in ipairs(rented) do if partySpecies[sp] then fromParty = fromParty + 1 end end
  L.check(#rented == 3 and fromParty < 3, "three rentals, not the party's three")
  L.check(count(Cup.PRIZE) == caps + 1, "a fourth Bottle Cap (the first RENTAL cup)")

  -- ------------------------------------------------ 6: a rival in the final
  local Rivals = runtimeModule("Rivals")
  -- The long run's save may hold rival finals of its own already.
  local capWins = (Cup.record(save).rivalWins or {}).cap or 0
  local lent = {}
  for _, key in ipairs({ "cap", "laser" }) do
    local r = Rivals.byKey(key)
    if not Rivals.won(save, r, #r.battles) then
      lent[#lent + 1] = key
      Rivals.setWon(save, r, #r.battles)
    end
  end
  if #lent > 0 then L.say("stand-in: %s's last story battles won", table.concat(lent, " and ")) end
  day = 91
  L.say("stand-in: the day counter at %d (a rival week)", day)
  L.check(Cup.rivalWeek(day) and Cup.ruleFor(save, day) == "NO_ITEMS", "day %d: NO ITEMS, a rival week", day)
  L.check(L.agendaText(Cup.agendaRows(save, day)[1]) == "Weekly Cup: No Items rules",
    "the AGENDA does not name him: %s",
    L.agendaText(Cup.agendaRows(save, day)[1]))
  WANT, battles = { 1, 2, 3 }, {}
  said = steward("NO ITEMS, a rival week")
  L.say("the cup: %s", said:sub(1, 500))
  L.check(Cup.state.last == "won" and Cup.state.rival == "cap", "won against Cap in the final (%s, %s)",
    tostring(Cup.state.last), tostring(Cup.state.rival))
  local final = battles[3] and battles[3].trainer or {}
  L.check(final.classId == "CAP" and tostring(final.name):find("Cap", 1, true), "the final's trainer is Cap (%s)",
    tostring(final.name))
  L.check(said:find("see me", 1, true), "his line before the final")
  L.check(#(battles[3] and battles[3].items or {}) == 0, "his team holds nothing either")
  L.check(Cup.record(save).rivalNext == "laser", "Laser's turn next")

  -- ------------------------------------------------ 7: RESULTS
  day = 98
  MENU = 2
  said = steward("RESULTS")
  L.say("the results: %s", said:sub(1, 400))
  MENU = 1
  L.check(Cup.state.last == "results", "RESULTS (%s)", tostring(Cup.state.last))
  for _, w in ipairs({ "LITTLE 1", "MONOTYPE 1", "NO ITEMS 2", "RENTAL 1", "VS Cap: " .. (capWins + 1) }) do
    L.check(said:find(w, 1, true), "the results say %q", w)
  end
  L.check(not Cup.entered(Cup.record(save), day), "RESULTS spends no entry")
  P.shot(game, "results")

  Battle.new = newBattle
  P.input = nil
  DailyObjects.today = today
  Cup.foeTeam, Cup.rivalTeam = foeTeam, rivalTeam
  if chained then
    save.cartBattlePoints = pointsBefore + (save.cartBattlePoints or 0)
    L.say("chain: the run's %d points and the cups': %d", pointsBefore, save.cartBattlePoints)
  end
  L.pass((chained and "chain: " or "") .. "the weekly cup: a refusal, LITTLE, MONOTYPE, NO ITEMS and RENTAL won, Cap in the final, RESULTS")
end
