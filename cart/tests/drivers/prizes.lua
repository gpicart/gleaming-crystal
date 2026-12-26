-- Phase 29, PR 4, and the category prizes: COMPLETION's prizes in the
-- running game (docs/dev/phase29-plan.md,
-- docs/dev/category-prizes-plan.md, cart/runtime/CompletionPrizes.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/prizes.lua
--
--   1. Nothing reached: Prof. Elm says his own lines, no prize; the AGENDA
--      has no prize row.
--   2. The lab: Trainers at 26%: the AGENDA says "Elm: a prize"; talked to,
--      Elm hands over Trainers' 25% (3 PP Up) after his own lines.
--   3. The call: the Pokedex at 30% and the Story at 2 of 4: out in New
--      Bark the cart's call is in the engine's slot; a few steps and Elm
--      rings with both prizes (the four stones, 5 Rare Candies), the slot
--      cleared.  Another load: silent.
--   4. The total at 80%: nothing (only 100% pays now).  At 100%: 50 BP, a
--      Gold Bottle Cap and the ★ on the trainer card's first page.
--   5. Phase 30: a save from before the phase is owed two gold caps
--      (GoldCap.owed): the AGENDA row, Elm's line, the two caps, once.
--
-- Stand-ins, all logged: the Hall of Fame, the lab's scene, the COMPLETION
-- total and rows (CompletionPrizes.total, CompletionPrizes.rows), the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "prizes")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("prizes")
  L.U.wait(30)
  local save = game.save
  local Prizes = runtimeModule("CompletionPrizes")
  local Items = runtimeModule("Items")
  local Agenda = runtimeModule("ui.Agenda")
  L.check(Prizes and Items and Agenda, "the cart's modules are loaded")
  local function count(id) return (save.inventory or {})[Items.engineId(id)] or 0 end
  local function agendaHas(line)
    for _, source in ipairs(Agenda.sources) do
      local ok, r = pcall(source, save)
      for _, row in ipairs(ok and type(r) == "table" and r.you or {}) do
        if type(row) == "table" and row.detail == line then return true end
      end
    end
    return false
  end

  -- Chain mode (phase 32, the long run's extras): the run's save, its own
  -- COMPLETION total while it is under a quarter, the walk to the lab; the
  -- run's points come back after.
  local chained = L.start(game, "prizes", {
    badges = { "ZEPHYR" }, party = 1, settle = W.settle,
    set = function() K.afterHallOfFame(game) end,
  })
  save = game.save
  local pointsBefore = chained and (save.cartBattlePoints or 0) or 0
  -- A long run gets some of Elm's prizes on its own: put aside for the
  -- checks below, back at the end.
  local ownPrizes = chained and save[Prizes.KEY] or nil
  for key, marks in pairs(ownPrizes and ownPrizes.rows or {}) do
    for mark in pairs(marks) do L.say("chain: Elm paid %s at %s%% during the run", key, tostring(mark)) end
  end
  save[Prizes.KEY] = nil
  save.cartBattlePoints = 0
  local GoldCap = runtimeModule("GoldCap")
  local caps0 = save[GoldCap.KEY]
  if not (chained and caps0 and caps0.counted and (caps0.owed or 0) == 0) then
    save[GoldCap.KEY] = { counted = true, owed = 0 }
    L.say("stand-in: no gold caps owed")
  end
  P.input = function() if game.world.choicebox then return "b" end end
  local total = Prizes.total
  local pct = 10
  local ok, own = pcall(total, game)
  L.say("the run's COMPLETION total: %s%%", tostring(own))
  if chained and ok and tonumber(own) and own < 25 then
    pct = own
  else
    L.say("stand-in: the COMPLETION total at %d%%", pct)
  end
  Prizes.total = function() return pct end

  -- A resumed save may still hold the lab at its first scene (the intro,
  -- whose question loops on a NO): the lab's quiet scene, as after the
  -- starter.
  if game.world.mapScenes.ELMS_LAB ~= 2 then
    game.world.mapScenes.ELMS_LAB = 2
    L.say("stand-in: the lab at its quiet scene (2)")
  end
  local function elm(label)
    game.world.mapScenes.ELMS_LAB = 2
    if chained then
      P.reach(game, Prizes.MAP, 4, 3, "up", "Elm's lab")
    else
      game.world:warpToMapId(Prizes.MAP, 4, 3, "up")
    end
    P.settle(game)
    Prizes.state.last = nil
    local m = P.mark()
    P.talkAt(game, 5, 2, label)
    P.settle(game)
    return P.joined(P.since(m))
  end

  -- The rows, stood in: { key = { done, all } }; the rest at 0 of 10.
  local rowsOf = Prizes.rows
  -- What a map load pays to ask whether a prize is owed.
  local t0 = os.clock()
  for _ = 1, 10 do rowsOf(game) end
  L.say("COMPLETION's rows: %.2f ms a map load", (os.clock() - t0) * 100)
  local stub = {}
  Prizes.rows = function()
    local out = {}
    for _, key in ipairs(Prizes.ROW_ORDER) do
      local r = stub[key] or { 0, 10 }
      out[#out + 1] = { key = key, done = r[1], all = r[2], pct = math.floor(100 * r[1] / r[2]) }
    end
    return out
  end
  local Phone = require("src.core.gen2.Phone")
  Phone.clearSpecialCall(save)

  -- 1. Nothing yet.
  L.check(not agendaHas(Prizes.TEXT.agenda), "nothing reached: no prize row in the AGENDA")
  local said = elm("Elm, nothing reached")
  L.say("Elm: %s", said:sub(1, 300))
  L.check(Prizes.state.last == nil and Prizes.state.rowsGiven == nil and not said:find("trainer card", 1, true),
    "no prize")
  L.check(#said > 0, "his own lines")

  -- 2. In the lab: a category prize handed over.
  stub = { trainers = { 26, 100 } }
  L.say("stand-in: Trainers at 26%%")
  L.check(agendaHas(Prizes.TEXT.agenda), "the AGENDA: %s", Prizes.TEXT.agenda)
  local ppUp = count("PP_UP")
  said = elm("Elm, Trainers' 25%")
  L.say("Elm: %s", said:sub(1, 400))
  local given = Prizes.state.rowsGiven or {}
  L.check(#given == 1 and given[1].key == "trainers" and given[1].mark == 25, "Trainers' 25%% given (%d)", #given)
  L.check(count("PP_UP") == ppUp + 3, "3 PP Up (%d)", count("PP_UP") - ppUp)
  L.check(said:find("trainers", 1, true) ~= nil, "his line names the row")
  L.check(not agendaHas(Prizes.TEXT.agenda), "the AGENDA row gone")
  L.check(Phone.specialCallVar(save) ~= Prizes.CALL_ID, "no call left in the slot")
  -- The line's "%" prints (TextGlyphs: Polished's glyph, not a blank).
  local Font = require("src.render.Font")
  local codes = Font.encode("25%")
  L.check(#codes == 3 and codes[3] ~= 0x7F, "\"%%\" has a glyph in the text box (%s)", tostring(codes[3]))
  do
    local line = Prizes.ROW_TEXT.trainers:format(25)
    local shown = false
    game.world:showText(line, function() shown = true end)
    L.U.wait(90)
    P.shot(game, "prize-percent")
    for _ = 1, 20 do
      if shown then break end
      L.U.tap(game, "a"); L.U.wait(8)
    end
    P.settle(game)
  end

  -- 3. Elm's call.
  stub = { trainers = { 26, 100 }, dex = { 30, 100 }, story = { 2, 4 } }
  L.say("stand-in: the Pokedex at 30%%, the Story at 2 of 4")
  local fire, candy = count("FIRE_STONE"), count("RARE_CANDY")
  Prizes.state.queued, Prizes.state.called = nil, nil
  game.world.mapScenes.ELMS_LAB = 2
  local m = P.mark()
  P.reach(game, "NEW_BARK_TOWN", 6, 5, "down", "New Bark, out of the lab")
  P.settle(game)
  -- The phone rings on a step, which the walk out can already have given.
  L.check(Prizes.state.queued and (Prizes.state.called or Phone.specialCallVar(save) == Prizes.CALL_ID),
    "Elm's call in the engine's slot (%d)", Phone.specialCallVar(save))
  local _, x0, y0 = W.where(game.world)
  for i = 1, 6 do
    if Prizes.state.called then break end
    W.step(game, i % 2 == 1 and "down" or "up", true)
    P.settle(game)
  end
  local _, x1, y1 = W.where(game.world)
  said = P.joined(P.since(m))
  L.say("walked from (%d,%d) to (%d,%d); the call: %s", x0, y0, x1, y1, said:gsub("\n", " "):sub(1, 500))
  local called = Prizes.state.called or {}
  L.check(#called == 2, "Elm rang with two prizes (%d)", #called)
  L.check(count("FIRE_STONE") == fire + 1, "the Pokedex's 25%%: the stones")
  L.check(count("RARE_CANDY") == candy + 5, "the Story's 50%%: 5 Rare Candies (%d)", count("RARE_CANDY") - candy)
  L.check(Phone.specialCallVar(save) == 0, "the slot cleared")
  P.shot(game, "prize-call")
  Prizes.state.queued = nil
  game.world:warpToMapId("NEW_BARK_TOWN", 6, 5, "down")
  P.settle(game)
  L.check(not Prizes.state.queued and Phone.specialCallVar(save) == 0, "another load: silent")

  -- 4. The total: 80% pays nothing now.
  pct = 80
  L.say("stand-in: the COMPLETION total at %d%%", pct)
  L.check(not agendaHas(Prizes.TEXT.agenda), "80%%: no prize row")
  said = elm("Elm, the total at 80%")
  L.check(Prizes.state.last == nil and not said:find("trainer card", 1, true), "80%%: nothing")
  local gold = count("GOLD_BOTTLE_CAP")

  -- 4b. Everything.
  pct = 100
  L.say("stand-in: the COMPLETION total at %d%%", pct)
  said = elm("Elm, the last prize")
  L.say("Elm: %s", said:sub(1, 400))
  L.check(Prizes.state.last == 100, "the 100%% prize (%s)", tostring(Prizes.state.last))
  L.check(save.cartBattlePoints == 50, "50 BP (%d in all)", save.cartBattlePoints)
  L.check(Prizes.given(save, 100) and said:find("star", 1, true), "the star")
  L.check(count("GOLD_BOTTLE_CAP") == gold + 1, "and a Gold Bottle Cap")
  -- The card's first page with the star.
  local Screens = require("src.ui.Screens")
  local ok2 = pcall(Screens.push, game, "Gen2TrainerCard", {})
  L.check(ok2, "the trainer card opens")
  L.U.wait(20)
  local top = game.stack:top()
  L.check(top and top.cartView and top.cartView.rank.completion, "Completion's rank star on the licence")
  P.shot(game, "card-star")
  if game.stack and game.stack:top() then game.stack:pop() end
  P.settle(game)

  -- 5. The gold caps owed to a save from before phase 30.
  save[GoldCap.KEY] = { counted = true, owed = 2 }
  L.say("stand-in: two gold caps owed (an old save's cups)")
  L.check(agendaHas(Prizes.TEXT.agenda), "owed: the AGENDA row")
  local g0 = count("GOLD_BOTTLE_CAP")
  said = elm("Elm, the caps owed")
  L.say("Elm: %s", said:sub(1, 400))
  L.check(count("GOLD_BOTTLE_CAP") == g0 + 2, "two Gold Bottle Caps (%d)", count("GOLD_BOTTLE_CAP") - g0)
  L.check(said:find("GOLD", 1, true) and Prizes.state.owed == 2, "with his line")
  elm("Elm, nothing owed")
  L.check(count("GOLD_BOTTLE_CAP") == g0 + 2 and not agendaHas(Prizes.TEXT.agenda), "once")

  Prizes.total = total
  Prizes.rows = rowsOf
  P.input = nil
  if chained then
    save[Prizes.KEY] = ownPrizes
    save.cartBattlePoints = pointsBefore + (save.cartBattlePoints or 0)
    L.say("chain: the run's %d points and the prizes': %d", pointsBefore, save.cartBattlePoints)
  end
  L.pass((chained and "chain: " or "") .. "COMPLETION's prizes: a category in the lab, two by Elm's call, nothing at 80%%, the star at 100, the gold caps owed")
end
