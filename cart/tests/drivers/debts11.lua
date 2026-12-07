-- Phase 11, PR 1: the visual leftovers (docs/dev/phase11-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debts11.lua
--
-- 1. Polished's mart: Cherrygrove's clerk, Buy / Sell / Quit in Polished's
--    box, the buy list on the bag's cards (mart-plan.md, PR 1: the pill, the
--    money, five cards, how many you hold, no Cancel row), a Potion bought
--    (the count goes up); Polished's lines ("3 Potions will be ¥600.").
--    Every description of every mart fits its card.
-- 2. Goldenrod's 5F TM counter (TMMart): the welcome, the cards named after
--    the moves with "Owned" on a TM in the bag, one TM bought with its own
--    line, and "You already have that TM." for one in the bag.
-- 3. Surf from Cherrygrove's shore: "used Surf!", then the pokepic in the
--    Feraligatr's colours with its cry, then the surf.
-- 4. The Hall of Fame with a red Gyarados in its own colours, and the
--    credits' heading spelled "POKéMON".
--
-- Stand-ins, all logged: the party and the money, the warps into the marts.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "debts11")
local Mon = require("src.battle.gen2.Mon")

local DIRS = { { 0, 1, "down" }, { 0, -1, "up" }, { 1, 0, "right" }, { -1, 0, "left" } }

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

-- Stands next to the clerk, or across the counter from him, facing him.
local function faceClerk(game)
  local world = game.world
  local clerk
  for _, npc in ipairs(world.npcs or {}) do
    if npc.def and npc.def.sprite == "SPRITE_CLERK" and not npc.hidden then clerk = npc break end
  end
  L.check(clerk ~= nil, "the clerk is there")
  if not clerk then return false end
  for reach = 1, 2 do
    for _, d in ipairs(DIRS) do
      local sx, sy = clerk.cellX - d[1] * reach, clerk.cellY - d[2] * reach
      local here = world.player.cellX == sx and world.player.cellY == sy
      if here or (world.map:isWalkableCell(sx, sy) and not world:npcAt(sx, sy) and W.route(world, sx, sy)) then
        if not here then W.goTo(game, sx, sy) end
        game.world.player.facing = d[3]
        W.step(game, d[3], true)
        return true
      end
    end
  end
  L.fail("no cell to talk to the clerk from")
end

local function mart(game) local top = game.stack:top() return top and top.martType and top end

local function openMart(game, label)
  faceClerk(game)
  L.U.tap(game, "a")
  local m
  for _ = 1, 600 do
    m = mart(game)
    if m then break end
    if game.world.textbox or game.world.lastText then L.U.tap(game, "a") end
    L.U.wait(4)
  end
  if not m then
    local top = game.stack:top()
    local p = game.world.player
    L.say("%s: top %s, text %s, at (%d,%d) facing %s", label, tostring(top and (top.name or top.id or top.kind)),
      tostring(game.world.lastText), p.cellX, p.cellY, tostring(p.facing))
    for _, npc in ipairs(game.world.npcs or {}) do
      L.say("  npc %s at (%d,%d) hidden %s",
        tostring(npc.def and npc.def.sprite), npc.cellX, npc.cellY, tostring(npc.hidden))
    end
    for y = 4, 8 do
      local row = {}
      for x = 5, 11 do row[#row + 1] = game.world.map:isWalkableCell(x, y) and "." or "#" end
      L.say("  row %d: %s", y, table.concat(row))
    end
  end
  L.check(m ~= nil, "%s opens", label)
  return m
end

local function closeMart(game)
  for _ = 1, 60 do
    if not mart(game) then break end
    L.U.tap(game, "b")
    L.U.wait(8)
  end
  W.settle(game.world)
end

-- Taps a key and lets the screen catch up.
local function key(game, k, frames) L.U.tap(game, k) L.U.wait(frames or 12) end

local function waitPhase(game, phase, frames)
  for _ = 1, frames or 300 do
    local m = mart(game)
    if m and m.phase == phase and not m.message and not m.confirm then return m end
    if m and (m.message or m.confirm) then L.U.tap(game, "a") end
    L.U.wait(4)
  end
  local m = mart(game)
  L.fail("the mart never reached %s (at %s)", phase, tostring(m and m.phase))
end

return function(game)
  L.open("debts11")
  L.game = game
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  local Mart = runtimeModule("Mart")
  L.check(Mart and Mart.state, "the cart's mart screens are on")
  local MartView = runtimeModule("MartView")
  L.check(MartView and MartView.card, "the cart's buy screen (MartView)")
  local paint = runtimeModule("BagView").paint
  local function cardOf(m, e)
    return MartView.card(m, e, { log = L.say,
      priceWidth = function(c) return c.tag and MartView.tagWidth(c.tag.label) or paint.textWidth(c.price) end })
  end
  local Items = runtimeModule("Items")
  local POTION = Items and Items.engineId and Items.engineId("POTION") or "POTION"

  save.party = { Mon.new(data, "CYNDAQUIL", 20) }
  save.player.money = 30000
  save.inventory = save.inventory or {}
  save.inventory[POTION] = nil
  L.say("stand-in: a Cyndaquil L20, 30000 money, no Potion")

  -- 1. Cherrygrove's mart.
  world:warpToMapId("CHERRYGROVE_MART", 3, 6, "up"); P.settle(game)
  L.say("stand-in: warped into Cherrygrove's mart")
  local m = openMart(game, "Cherrygrove's mart")
  if not m then return L.fail("no mart") end
  L.U.wait(40)
  P.shot(game, "1-top")
  L.check(m.phase == "top", "Buy / Sell / Quit first (%s)", tostring(m.phase))
  key(game, "a", 30)
  m = waitPhase(game, "buy")
  L.U.wait(10)
  P.shot(game, "2-buy-potion")
  local entry = m:selected()
  L.check(entry and entry.id == POTION, "the Potion first (%s)", tostring(entry and entry.id))
  L.check(MartView.pill(m).name == "Pok\xc3\xa9 Mart", "the pill: %s", MartView.pill(m).name)
  L.check(cardOf(m, entry).held == nil, "no Potion held: no count")
  -- Every description of every mart in its two lines (plan, decision 6).
  local marts = data.gen2Marts or {}
  local seen, rows = {}, 0
  local lists = {}
  for _, list in ipairs(marts.lists or {}) do lists[#lists + 1] = list end
  if marts.default then lists[#lists + 1] = marts.default end
  for _, list in ipairs(lists) do
    for _, id in ipairs(list) do
      local def = data.items[id]
      if def and not seen[id] then
        seen[id] = true
        rows = rows + 1
        cardOf(m, { id = id, name = def.name, price = def.price or 0 })
      end
    end
  end
  for _, row in ipairs(marts.bargain or {}) do
    local id = row.item or row.id or row[1]
    local def = id and data.items[id]
    if def then cardOf(m, { id = id, name = def.name, price = row.price or row[2] or 0 }) end
  end
  local cut = {}
  for text in pairs(MartView.cut) do cut[#cut + 1] = text end
  L.say("descriptions checked: %d items of %d lists", rows, #lists)
  L.check(#cut == 0, "every description fits its card (%d cut: %s)", #cut, table.concat(cut, " | "))
  key(game, "down")
  P.shot(game, "3-buy-antidote")
  key(game, "up")
  -- Buy three Potions.
  key(game, "a", 30)
  m = waitPhase(game, "buyQuantity")
  key(game, "up") key(game, "up")
  L.check(m.qty == 3, "three Potions (%d)", m.qty)
  P.shot(game, "4-quantity")
  key(game, "a", 20)
  for _ = 1, 200 do
    if m.confirm and m:yesNoVisible() then break end
    if m.confirm or m.message then L.U.tap(game, "a") end
    L.U.wait(4)
  end
  P.shot(game, "5-confirm")
  key(game, "a", 30)
  m = waitPhase(game, "buy")
  L.check((save.inventory[POTION] or 0) == 3, "three Potions in the bag (%d)", save.inventory[POTION] or 0)
  L.U.wait(10)
  P.shot(game, "6-bag-3")
  L.check(cardOf(m, m.entries[1]).held == 3, "the card holds three")
  for _ = 1, #m.entries + 2 do key(game, "down", 8) end
  L.check(m.index == #m.entries and not m:isCancel(), "the last row is the last item, no Cancel (%d of %d)",
    m.index, #m.entries)
  L.check(m.scroll == math.max(0, #m.entries - 5), "five rows in view (scroll %d)", m.scroll)
  L.U.wait(10)
  P.shot(game, "7-last")
  -- Left and right turn a page (ui/PageJump.lua).  This mart has four
  -- rows, so the list is padded with copies of them for the check.
  local kept = m.entries
  if #m.entries <= 5 then
    local long = {}
    for i = 1, 12 do long[i] = kept[(i - 1) % #kept + 1] end
    m.entries = long
    L.say("stand-in: the %d rows repeated to 12 for the page", #kept)
  end
  m.index = #m.entries; m:ensureVisible()
  local last = m.index
  key(game, "left", 8)
  L.check(m.index == last - 5 and m.phase == "buy", "left: a page up (%d from %d)", m.index, last)
  key(game, "right", 8)
  L.check(m.index == last and m.scroll == #m.entries - 5, "right: back to the last (%d, scroll %d)",
    m.index, m.scroll)
  m.index = 1; m:ensureVisible()
  key(game, "right", 8)
  L.check(m.index == 6 and m.scroll == 5, "right from the top: the sixth (%d, scroll %d)", m.index, m.scroll)
  L.U.wait(10)
  P.shot(game, "7a-page")
  m.entries = kept
  -- The panel's ceiling (mart plan, PR 2): what the money pays for.
  m.index = 1; m:ensureVisible()
  local kept2 = save.player.money
  save.player.money = 1000
  L.say("stand-in: 1000 money for the ceiling")
  key(game, "a", 30)
  m = waitPhase(game, "buyQuantity")
  L.check(m.qtyMax == 5, "the ceiling is what 1000 pays for at 200 (%d)", m.qtyMax)
  key(game, "down")
  L.check(m.qty == 5, "down from 1: as many as you can pay for (%d)", m.qty)
  P.shot(game, "7b-panel-ceiling")
  key(game, "b", 20)
  save.player.money = kept2
  -- Ten Balls: the Premier Ball line.
  local ballAt
  for i, e in ipairs(m.entries) do
    local d = m.items[e.id]
    if d and d.pocket == "BALL" and not ballAt then ballAt = i end
  end
  if not ballAt then
    local id = Items and Items.engineId and Items.engineId("POKE_BALL") or "POKE_BALL"
    local d = m.items[id]
    if d then
      table.insert(m.entries, 1, { id = id, name = d.name, price = d.price or 200 })
      ballAt = 1
      L.say("stand-in: a Pok\xc3\xa9 Ball row at the top of the list for the Premier Ball line")
    end
  end
  if ballAt then
    m.index = ballAt; m:ensureVisible()
    key(game, "a", 30)
    m = waitPhase(game, "buyQuantity")
    key(game, "right")
    L.check(m.qty == 11, "right: ten more (%d)", m.qty)
    P.shot(game, "7e-premier")
    key(game, "b", 20)
    if m.entries[1] and m.entries[1].id ~= POTION then table.remove(m.entries, 1) end
    m.index = 1; m:ensureVisible()
  else
    L.say("no Ball at this mart: no Premier Ball shot")
  end
  -- Selling: the bag with the clerk's price on each card, then the panel.
  key(game, "b", 30)
  m = waitPhase(game, "top")
  key(game, "down") key(game, "a", 30)
  for _ = 1, 100 do if m.pack then break end L.U.wait(4) end
  local pack = m.pack
  L.check(pack and pack.cartSellPrice, "SELL opens the bag with the sell prices")
  if pack then
    L.packPocket(game, pack, "MEDICINE")
    L.U.wait(10)
    local tag = pack.cartSellPrice(POTION)
    L.say("a Potion's sell tag: %s", tostring(tag))
    L.check(tag == "\xc2\xa5" .. tostring(math.floor((m.items[POTION].price or 0) / 2)), "half its price (%s)",
      tostring(tag))
    P.shot(game, "7c-sell-tags")
    for i, row in ipairs(pack.rows or {}) do if row.id == POTION then pack.index = i end end
    pack:ensureVisible()
    key(game, "a", 30)
    for _ = 1, 60 do
      if m.phase == "sellQuantity" then break end
      if pack.submenu then L.U.tap(game, "a") end
      L.U.wait(4)
    end
    L.check(m.phase == "sellQuantity", "a Potion picked: the panel (%s)", tostring(m.phase))
    key(game, "up")
    L.check(m.qty == 2, "two to sell (%d)", m.qty)
    P.shot(game, "7d-sell-panel")
    key(game, "b", 20)
    key(game, "b", 30)
  end
  closeMart(game)
  L.check(not mart(game), "the mart closes")

  -- 2. Goldenrod's TM counter: Owned and Unowned.
  world = game.world
  world:warpToMapId("GOLDENROD_DEPT_STORE_5F", 8, 3, "down"); P.settle(game)
  L.say("stand-in: warped onto Goldenrod's Department Store 5F")
  m = openMart(game, "the TM counter")
  if m then
    m = waitPhase(game, "buy") or m
    local first = m:selected()
    local def = first and m.items[first.id]
    L.say("TM counter: %s (%s)", tostring(first and first.id), tostring(def and def.pocket))
    if first then save.inventory[first.id] = 1 end
    L.U.wait(10)
    P.shot(game, "8-tm-owned")
    L.check(MartView.pill(m).name == "TM Corner", "the pill: %s", MartView.pill(m).name)
    local c1 = def and cardOf(m, first)
    L.check(c1 and c1.tag and c1.tag.label == "Owned", "a TM in the bag is Owned")
    local move = def and data.moves[def.teaches]
    L.check(c1 and move and c1.name == move.name and c1.corner == def.tmLabel, "named after its move: %s, %s",
      tostring(c1 and c1.name), tostring(c1 and c1.corner))
    key(game, "down")
    local second = m:selected()
    local def2 = second and m.items[second.id]
    local c2 = def2 and cardOf(m, second)
    L.check(c2 and not c2.tag and c2.price ~= "", "one not in the bag has its price (%s)", tostring(c2 and c2.price))
    P.shot(game, "9-tm-price")
    -- Buy the second one: one at a time, the TM's line.
    local money = save.player.money
    key(game, "a", 20)
    for _ = 1, 200 do
      if m.confirm and m:yesNoVisible() then break end
      L.U.wait(4)
    end
    local line = m.confirm and table.concat((m.confirm.pages or {})[m.confirm.page] or {}, " ") or ""
    L.say("the TM's line: %s", line)
    L.check(line:find(second.id and m.items[second.id].name or "?", 1, true) ~= nil and line:find("will be", 1, true) ~= nil,
      "TMMartCostsThisMuchText")
    P.shot(game, "10-tm-confirm")
    key(game, "a", 30)
    m = waitPhase(game, "buy")
    L.check((save.inventory[second.id] or 0) == 1, "the TM is in the bag")
    L.check(money - save.player.money == second.price, "paid %d", money - save.player.money)
    -- Again: "You already have that TM."
    key(game, "a", 30)
    local already = m.message and table.concat((m.message.pages or {})[m.message.page] or {}, " ") or ""
    L.say("again: %s", already)
    L.check(already:find("already have", 1, true) ~= nil, "a TM in the bag is not sold again")
    P.shot(game, "11-tm-already")
    closeMart(game)
  end

  -- 3. Surf from Cherrygrove's shore: the line, then the pokepic in the
  -- mon's colours with its cry (FieldMovePokepicScript), then the surf.
  local lead = Mon.new(data, "FERALIGATR", 40)
  lead.nickname = "FERALIGATR"
  lead.moves = { { id = "SURF", pp = 15, maxPp = 15 } }
  save.party = { lead }
  save.player.badges = save.player.badges or {}
  save.player.badges.FOG = true
  save.inventory.HM_SURF = 1
  L.say("stand-in: a Feraligatr with Surf, the Fog Badge and HM Surf; warped to Cherrygrove's shore")
  game.world:warpToMapId("CHERRYGROVE_CITY", 7, 13, "right"); P.settle(game)
  L.U.wait(10)
  local sawPic, picColors, usedFirst = false, nil, false
  P.input = function()
    local w = game.world
    if w.textbox and (w.lastText or ""):find("used", 1, true) and not sawPic then usedFirst = true end
    if w.cartPokepic and w.pokePic and not sawPic then
      sawPic = true
      picColors = w.pokePicColors
      w.cartPokepic.frames = -60 -- hold it up for the capture
      P.shot(game, "12-surf-pokepic")
    end
    if w.choicebox then return "a" end
  end
  L.U.tap(game, "a"); L.U.wait(4)
  P.through(game, "the shore")
  P.settle(game)
  P.input = nil
  L.check(usedFirst, "the line comes first")
  L.check(sawPic, "the pokepic shows after \"used Surf!\"")
  L.check(picColors and picColors[2] and picColors[2][1] ~= nil, "in the mon's colours")
  L.check(game.world.playerState == "surf", "and the Feraligatr surfs (%s)", tostring(game.world.playerState))
  L.check(not game.world.pokePic, "the window is down")

  -- 4. The Hall of Fame keeps a form (a red Gyarados in its own colours),
  -- and the credits spell "POKéMON".  The screens are pushed on their own:
  -- the whole ceremony and roll are league.lua's.
  local Screens = require("src.ui.Screens")
  local Core = require("src.core.gen2.HallOfFame")
  local Forms = runtimeModule("Forms")
  local red = Mon.new(data, "GYARADOS", 40)
  if Forms and Forms.set then Forms.set(red, "GYARADOS_RED_FORM") end
  save.party = { red }
  L.say("stand-in: a red Gyarados L40, the Hall of Fame and the credits pushed on their own")
  local entry2 = Core.buildParty(save, save.party)
  L.check(entry2 and entry2.mons[1] and entry2.mons[1].form == "GYARADOS_RED_FORM", "the roster keeps the form (%s)",
    tostring(entry2 and entry2.mons[1] and entry2.mons[1].form))
  local hof = Screens.push(game, "Gen2HallOfFame", {
    save = save, mode = "induct", text = game.world.text, entry = entry2,
    onDone = function() game.stack:pop() end,
  })
  local shotHof = false
  for _ = 1, 400 do
    local mon = hof:currentMon()
    if mon and hof.phase == "display" and not shotHof then
      L.U.wait(20)
      P.shot(game, "13-hall-of-fame")
      shotHof = true
      local plain = require("src.world.gen2.Palettes").monColors(hof.palettes, mon.species, mon.shiny)
      local colors = hof:monColors(mon)
      L.check(mon.form == "GYARADOS_RED_FORM", "the Hall of Fame's mon is the red form (%s)", tostring(mon.form))
      L.check(colors and plain and colors[2] and plain[2] and
        (colors[2][1] ~= plain[2][1] or colors[2][2] ~= plain[2][2] or colors[2][3] ~= plain[2][3]),
        "in the red form's colours, not the plain ones")
      break
    end
    L.U.wait(4)
  end
  L.check(shotHof, "the Hall of Fame's screen")
  for _ = 1, 30 do
    if game.stack:top() ~= hof then break end
    game.stack:pop()
  end
  local credits = Screens.push(game, "Gen2Credits", { allowSkip = true, onDone = function() end })
  local C = require("src.ui.gen2.Credits")
  local staff = C.STRINGS[C.ID.STAFF]
  staff = type(staff) == "table" and staff[1] or staff
  L.check(type(staff) == "string" and staff:find("POK\xc3\xa9MON", 1, true) ~= nil,
    "the credits' heading is spelled POKéMON (%s)", tostring(staff))
  for i = 1, 90 do
    L.U.wait(10)
    if i % 15 == 0 then P.shot(game, "14-credits-" .. i) end
  end
  if game.stack:top() == credits then game.stack:pop() end

  L.pass("phase 11's leftovers: the mart, the field moves' pokepic, the Hall of Fame's forms, the credits")
end
