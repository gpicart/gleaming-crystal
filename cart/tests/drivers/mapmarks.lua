-- Phase 22, PR 6: the map card's completion marks in the running game
-- (docs/dev/phase22-plan.md, cart/runtime/MapMarks.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/mapmarks.lua
--
--   1. The cursor on Route 30, not visited: no marks.
--   2. Visited: "TRAINERS n/N" and "ITEMS n/N" from the cache's objects,
--      the beaten trainers and the taken balls counted by their flags.
--   3. Every trainer beaten: the trainers' row gets its star.
--   4. A town with no trainer and no ball: no marks.
--   The bar under the map (pokegear-map-radio-plan.md, PR 1) shows the
--   same numbers by icon, green when complete.
--
-- Stand-ins, all logged: the visited set, the trainers' and the balls'
-- flags, the Pokegear's cards.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function shot(game, label) L.U.still(game, L.out .. "/mapmarks-" .. label .. ".png") end
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("mapmarks")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local Screens = require("src.ui.Screens")
  local MapMarks = cartModule(game, "MapMarks")
  save.pokegearFlags = { map = true, phone = true, radio = true }
  save.gleamingVisited = nil
  local index = world.maps.ROUTE_30.landmark
  local entry = MapMarks.state.totals[index]
  L.check(entry and #entry.trainers > 0 and #entry.items > 0, "Route 30's totals: %d trainers, %d balls",
    entry and #entry.trainers or 0, entry and #entry.items or 0)
  for _, f in ipairs(entry.trainers) do world.events:set(f, false) end
  for _, f in ipairs(entry.items) do world.events:set(f, false) end

  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    currentLandmark = world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.gearOpen(game, gear, "map")
  L.check(gear:card().id == "map", "the map card")
  local function marks(landmark)
    gear.mapCursor = landmark
    gear.polishedSig = nil
    gear:drawPanel()
    return gear.polishedView and gear.polishedView.marks
  end

  -- The bar's name and counts in one line.
  local function barText()
    local bar = gear.polishedView.bar or {}
    local out = { bar.name or "" }
    for _, c in ipairs(bar.counts or {}) do out[#out + 1] = c.icon .. " " .. c.text .. (c.done and " done" or "") end
    if bar.star then out[#out + 1] = "star" end
    return table.concat(out, "|")
  end

  -- ------------------------------------------------ 1: not visited
  L.check(marks(index) == nil, "Route 30 not visited: no marks")

  -- ------------------------------------------------ 2: visited
  save.gleamingVisited = { ROUTE_30 = true }
  world.events:set(entry.trainers[1], true)
  L.say("stand-in: Route 30 visited, its first trainer beaten (flag %d)", entry.trainers[1])
  local rows = marks(index)
  L.check(rows and rows[1] == ("TRAINERS 1/%d"):format(#entry.trainers), "the trainers' row (%s)",
    rows and rows[1] or "none")
  L.check(rows and rows[2] == ("ITEMS 0/%d"):format(#entry.items), "the items' row (%s)", rows and rows[2] or "none")
  -- The bar under the map (ui/MapBar.lua): the same numbers by icon.
  L.check(barText() == ("Route 30|cap 1/%d|ball 0/%d"):format(#entry.trainers, #entry.items),
    "the bar: name, trainers, items (%s)", barText())
  L.U.wait(4)
  shot(game, "1-route30")

  -- ------------------------------------------------ 3: all beaten
  for _, f in ipairs(entry.trainers) do world.events:set(f, true) end
  L.say("stand-in: every trainer of Route 30 beaten")
  rows = marks(index)
  L.check(rows and rows[1] == ("TRAINERS %d/%d★"):format(#entry.trainers, #entry.trainers), "the star (%s)",
    rows and rows[1] or "none")
  L.check(barText() == ("Route 30|cap %d/%d done|ball 0/%d"):format(#entry.trainers, #entry.trainers, #entry.items),
    "the trainers green, the items not (%s)", barText())
  L.U.wait(4)
  shot(game, "2-star")

  -- ------------------------------------------------ 4: a town
  local town = world.maps.NEW_BARK_TOWN.landmark
  save.gleamingVisited.NEW_BARK_TOWN = true
  L.check(marks(town) == nil, "New Bark Town: no marks")
  L.check(barText() == "New Bark Town", "and no counts in the bar (%s)", barText())
  L.gearClose(game, gear, 20)
  if game.stack:top() == gear then game.stack:pop() end

  L.pass("the map's marks: Route 30's trainers and balls by their flags, the star, nothing on a town")
end
