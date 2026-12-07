-- Phase 20, PR 5: the daily outbreaks in the running game
-- (docs/dev/phase20-plan.md, cart/runtime/Outbreaks.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/outbreak.lua
--
-- The day is the drivers' fixed clock (tools/driver_seed.lua).
--   1. Today's outbreak, from the day and the trainer ID: a Johto route
--      with grass and a species that route has not; on that route the
--      third grass slot holds it, morning, day and night.
--   2. The DexNav on that route: the outbreak's row has its "!", and the
--      footer reads "Outbreak today" with the cursor on it.
--   3. The engine's grass roll on that route meets it (the third slot, 20%)
--      within 200 rolls.
--   4. Oak's Pokemon Talk names it first, with its route.
--   5. Leaving the day: another day's outbreak, the route's slot back.
--   6. Catching one marks RECORDS 2's OUTBREAK.
--
-- Stand-ins, all logged: the warps, the party, the radio's time of day, the
-- caught event (emitted as the battle screen emits it).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function shot(game, label) L.U.still(game, L.out .. "/outbreak-" .. label .. ".png") end
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("outbreak")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  save.inventory = save.inventory or {}
  save.inventory.NAV_ANTENNA = 1  -- the DexNav's call needs it (InfoUnlocks.lua)
  local Outbreaks = cartModule(game, "Outbreaks")
  local Screens = require("src.ui.Screens")
  save.party = { Mon.new(data, "QUILAVA", 40) }
  save.pokedexReceived = true

  -- ------------------------------------------------ 1: today's outbreak
  local o = Outbreaks.today(save)
  L.check(o, "an outbreak today")
  L.say("today (day %d, ID %s): %s on %s", o.day, tostring(save.player and save.player.id), o.species, o.map)
  local pools = Outbreaks.state.pools
  local johto = false
  for _, m in ipairs(pools.routes.johto) do if m == o.map then johto = true end end
  L.check(johto, "a Johto route before the Hall of Fame (%s)", o.map)
  L.check(not pools.onRoute[o.map][o.species], "a species %s does not have", o.map)
  game.world:warpToMapId(o.map, 10, 10, "down")
  L.U.wait(80)
  L.check(game.world.map.id == o.map, "warped to %s", o.map)
  L.say("stand-in: warped to %s", o.map)
  local grass = data.gen2Encounters.grass[o.map]
  for _, tod in ipairs({ "MORN", "DAY", "NITE" }) do
    L.check(grass.slots[tod][3].species == o.met, "the third slot by %s is %s (%s)", tod, o.met,
      tostring(grass.slots[tod][3].species))
  end
  L.check(grass.slots.DAY[2].species ~= o.met or pools.onRoute[o.map][o.met], "the other slots kept")

  -- ------------------------------------------------ 2: the DexNav
  Screens.push(game, "GleamingDexNav", { onClose = function() game.stack:pop() end })
  L.U.wait(10)
  local nav = game.stack:top()
  local found = nav:select(nav:currentPage() and nav:currentPage().id or "GRASS_DAY",
    function(r) return r.species == o.met end)
  local listed = {}
  for _, r in ipairs(nav:currentPage() and nav:currentPage().rows or {}) do
    listed[#listed + 1] = r.species .. (r.form and ("/" .. r.form) or "")
  end
  L.say("the DexNav's %s: %s", tostring(nav:currentPage() and nav:currentPage().id), table.concat(listed, ", "))
  L.check(found, "the DexNav's grass lists %s", o.met)
  nav.dirty = true
  L.U.wait(6)
  local view = nav:view()
  local name = data.pokemon[o.met].name or o.met
  local picked = view.lines[view.cursor.line].cells[view.cursor.col]
  L.check(picked and picked.outbreak, "its cell has the outbreak's mark")
  L.check(view.footer.state == "Outbreak today", "the footer: %s", tostring(view.footer.state))
  local marked = 0
  for _, line in ipairs(view.lines) do
    for _, cell in ipairs(line.cells) do if cell.outbreak then marked = marked + 1 end end
  end
  L.check(marked == 1, "one cell marked (%d)", marked)
  shot(game, "2-dexnav")
  L.U.tap(game, "b"); L.U.wait(10)
  if game.stack:top() == nav then game.stack:pop() end

  -- ------------------------------------------------ 3: the grass roll
  local Encounter = require("src.battle.gen2.Encounter")
  local tables = game.world:wildTables()
  local hits = 0
  for _ = 1, 200 do
    local roll = Encounter.grassSlot(tables, o.map, "DAY")
    if roll and roll.species == o.met then hits = hits + 1 end
  end
  L.check(hits >= 15 and hits <= 70, "the grass meets it about one time in five (%d of 200)", hits)

  -- ------------------------------------------------ 4: Oak's talk
  Outbreaks.record(save).told = nil
  save.pokegearFlags = { map = true, phone = true, radio = true }
  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    currentLandmark = game.world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.gearOpen(game, gear, "radio")
  L.check(gear:card().id == "radio", "the radio")
  gear.timeOfDay = 1
  L.say("stand-in: the radio by day (Oak's talk on 4.5)")
  -- The dial steps from station to station (the radio card's dial): down
  -- until Oak's Pokemon Talk.
  local function station() local row = gear:currentStation() return row and row.station end
  for _ = 1, 16 do
    if station() == "OAKS_POKEMON_TALK" then break end
    -- Below the lowest station the radio is OFF (knob 0): up from there is 4.5.
    L.U.tap(game, gear.tuningKnob == 0 and "up" or "down"); L.U.wait(3)
  end
  L.check(station() == "OAKS_POKEMON_TALK", "tuned to Oak's Pokemon Talk (%s)", tostring(station()))
  L.U.wait(500)
  local heard = table.concat((gear.radio and gear.radio.log) or {}, " / ")
  L.say("radio: %s", heard:sub(1, 240))
  local oak = heard:match("Oak: ([^/]+)")
  L.check(oak and oak:gsub("%s+$", "") == name, "Oak names the outbreak first (%s)", tostring(oak))
  L.check(Outbreaks.record(save).told == o.day, "told today")
  shot(game, "4-radio")
  L.gearClose(game, gear, 20)
  if game.stack:top() == gear then game.stack:pop() end

  -- ------------------------------------------------ 5: another day
  local real = Outbreaks.today
  local nextDay
  for d = 1, 20 do
    local n = real(save, (o.day + d) % 140)
    if n and n.map ~= o.map then nextDay = n break end
  end
  L.check(nextDay, "another day, another route")
  local original = grass.slots.DAY
  Outbreaks.today = function() return nextDay end
  Outbreaks.refresh(game)
  L.check(original[3].species ~= o.met and not original[3].outbreak, "the route's slot back (%s)",
    tostring(original[3].species))
  L.check(data.gen2Encounters.grass[nextDay.map].slots.DAY[3].species == nextDay.met, "the next route's slot")
  Outbreaks.today = real
  Outbreaks.refresh(game)
  L.check(data.gen2Encounters.grass[o.map].slots.DAY[3].species == o.met, "today's again")

  -- ------------------------------------------------ 6: the catch
  save.gleamingOutbreak.caught = nil
  local wild = Mon.new(data, o.met, 5, { wild = true })
  require("src.mods.Runtime").emit("pokemon.caught", { mon = wild, species = o.met, game = game })
  L.say("stand-in: the caught event for a wild %s", o.met)
  L.check(save.gleamingOutbreak.caught == true, "RECORDS 2's OUTBREAK")
  local Records = cartModule(game, "Records")
  L.check(Records.compute2(save).outbreak, "the mark on RECORDS 2")

  L.pass("the daily outbreak: %s on %s, in the grass, the DexNav, Oak's talk and RECORDS 2", name, o.map)
end
