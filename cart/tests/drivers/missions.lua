-- Phase 21, PR 3: the daily missions in the running game
-- (docs/dev/phase21-plan.md, cart/runtime/Missions.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/missions.lua
--
-- The day is the drivers' fixed clock (tools/driver_seed.lua).
--   1. With the Pokegear, today's three missions are drawn, the same after
--      a reload of the record.
--   2. The board in Cherrygrove's, Violet's and Ecruteak's Pokemon Center
--      (the picture left of the Pokemon Journal) reads them.
--   3. The AGENDA card shows "Missions: 0/3" and a row each.
--   4. A mission made true (the counters moved by stand-ins) is paid at
--      the next settled moment: the box, the item and 3 BP; the AGENDA reads
--      it done.
--   5. The next day draws three new ones, at zero.
--
-- Stand-ins, all logged: the Pokegear, the warps, the counters, the day.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local function shot(game, label) L.U.still(game, L.out .. "/missions-" .. label .. ".png") end
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("missions")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Missions = cartModule(game, "Missions")
  local Counters = cartModule(game, "Counters")
  local Screens = require("src.ui.Screens")

  -- ------------------------------------------------ 1: the draw
  save[Missions.KEY] = nil
  L.check(Missions.record(save, data) == nil or save.pokegearReceived or save.pokegearFlags,
    "no missions before the Pokegear (or the save has one)")
  save.pokegearFlags = { map = true, phone = true, radio = true }
  save.pokegearReceived = true
  L.say("stand-in: the Pokegear")
  local rec = Missions.record(save, data)
  L.check(rec and #rec.rows == 3, "three missions today")
  for _, row in ipairs(rec.rows) do
    L.say("mission: %s n=%s type=%s item=%s base=%s",
      row.kind, tostring(row.n), tostring(row.type), row.item, tostring(row.base))
  end
  local kinds = rec.rows[1].kind .. rec.rows[2].kind .. rec.rows[3].kind
  save[Missions.KEY] = nil
  local again = Missions.record(save, data)
  L.check(again.rows[1].kind .. again.rows[2].kind .. again.rows[3].kind == kinds, "the same three when drawn again")
  rec = again

  -- ------------------------------------------------ 2: the boards
  local pagesWant = Missions.boardText(save, data)
  for _, m in ipairs({ "CHERRYGROVE_POKECENTER_1F", "VIOLET_POKECENTER_1F", "ECRUTEAK_POKECENTER_1F" }) do
    world:warpToMapId(m, 9, 2, "up")
    L.U.wait(90)
    L.check(world.map and world.map.id == m, "in %s", m)
    W.goTo(game, 9, 1)
    local pages = W.talkTo(game, "up", m .. "'s board", m == "CHERRYGROVE_POKECENTER_1F" and (L.out .. "/missions-2-board.png") or nil)
    local joined = table.concat(pages, " | ")
    L.say("%s: %s", m, joined)
    L.check(joined:find("DAILY MISSIONS", 1, true), "%s: the board's header", m)
    L.check(#pages >= #pagesWant, "%s: every page (%d)", m, #pages)
  end

  -- ------------------------------------------------ 3: the AGENDA
  local function agendaRows()
    local gear = Screens.push(game, "Gen2Pokegear", {
      onClose = function() game.stack:pop() end,
      currentLandmark = world:currentLandmarkId(),
    })
    L.U.wait(20)
    -- The missions are on the AGENDA's You page, one row each with its
    -- progress ("Trainers: Today's mission 0/5").
    L.check(L.agendaPage(game, gear, "you"), "the AGENDA's You page")
    local rows = gear.polishedView and gear.polishedView.agenda or {}
    return gear, rows
  end
  local function missionRows(rows)
    local out, done = {}, 0
    for _, r in ipairs(rows) do
      if r:find("^[^:]+: Today's mission %d+/%d+") or r:find("^[^:]+: Done %d+/%d+") then
        out[#out + 1] = r
        if r:find(": Done", 1, true) then done = done + 1 end
      end
    end
    return out, done
  end
  local gear, rows = agendaRows()
  L.say("agenda: %s", table.concat(rows, " / "))
  local ms, doneCount = missionRows(rows)
  L.check(#ms == 3 and doneCount == 0, "the AGENDA: a row for each of the three missions, none done (%d, %d)",
    #ms, doneCount)
  gear.polishedSig = nil
  L.U.wait(4)
  shot(game, "3-agenda")
  L.gearClose(game, gear, 20)

  -- ------------------------------------------------ 4: a mission done
  local row = rec.rows[1]
  local bp = tonumber(save.cartBattlePoints) or 0
  local before = (save.inventory or {})[row.item] or 0
  local k = Missions.KINDS[row.kind]
  if k.own then
    local c = Missions.counts(save)
    if row.kind == "type" then c.types[row.type] = (c.types[row.type] or 0) + row.n
    else c[row.kind] = (c[row.kind] or 0) + row.n end
  else
    Counters.add(save, k.counter, row.n)
  end
  L.say("stand-in: the %s counter moved by %d", row.kind, row.n)
  local pages = W.talkThrough(game, "the reward", 900, L.out .. "/missions-4-reward.png")
  L.say("reward: %s", table.concat(pages, " | "))
  L.check(table.concat(pages, " "):find("Mission complete!", 1, true), "the box")
  L.check(row.done, "the mission is done")
  L.check((tonumber(save.cartBattlePoints) or 0) == bp + 3, "3 BP (%s)", tostring(save.cartBattlePoints))
  local Items = cartModule(game, "Items")
  local inBag = require("src.inventory.Bag").rows and true
  L.say("item %s (engine id %s): bag %s, PC %s", row.item, tostring(Items.engineId(row.item)),
    tostring((save.inventory or {})[Items.engineId(row.item)]), tostring((save.pcItems or {})[Items.engineId(row.item)]))
  local jar = row.item:match("^EXP_CANDY")
  L.check(jar or ((save.inventory or {})[Items.engineId(row.item)] or 0) > before or ((save.pcItems or {})[Items.engineId(row.item)] or 0) > 0,
    "the item in the bag or the PC")
  gear, rows = agendaRows()
  L.say("agenda: %s", table.concat(rows, " / "))
  ms, doneCount = missionRows(rows)
  L.check(#ms == 3 and doneCount == 1, "the AGENDA counts it (%d done)", doneCount)
  L.gearClose(game, gear, 20)

  -- ------------------------------------------------ 5: the next day
  local nextRec = Missions.record(save, data, rec.day + 1)
  L.check(nextRec.day == rec.day + 1 and #nextRec.rows == 3, "the next day's three")
  local zero = true
  for _, r in ipairs(nextRec.rows) do if Missions.progress(save, r) ~= 0 or r.done then zero = false end end
  L.check(zero, "at zero")
  save[Missions.KEY] = nil

  L.pass("the daily missions: the draw, the boards, the AGENDA, a reward, the next day")
end
