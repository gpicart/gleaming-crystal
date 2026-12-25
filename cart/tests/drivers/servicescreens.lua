-- The service screens (docs/dev/services-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/servicescreens.lua
--
-- PR 1:
-- 1. The Battle Tower's menu: Polished's specials have no
--    BattleTowerRoomMenu, so no script can open Crystal's level picker
--    (decision 16).
-- 2. The elevators: Goldenrod's department store (seven floors, from 1F),
--    Celadon's (five) and the Rocket Hideout's (no labels); every floor on
--    one opaque screen, the current one marked, a ride to 5F, picking the
--    current floor closes with no ride.
-- 3. The Bank of Mom: a deposit capped at what you hold, a withdrawal capped
--    at what you can carry, B gives nil.
--
-- PR 2:
-- 4. The contest's comparison: a Pinsir in stock and a Scyther just caught
--    on two cards, Switch and Keep (left and right move), Keep keeps.
-- 5. The decorations: the kinds with no Exit row (up from the first goes to
--    the last), a list with no Cancel row and "In room", B back to the same
--    kind, B out.
-- 6. The Day-Care's card: a Marill that grew three levels and a Togepi,
--    the fees and the bond; no card with nobody in.
--
-- PR 3:
-- 7. A letter read from the party: the sheet on the Flower Mail's paper, the
--    two lines, the author, the holder under it; A closes it.
-- 8. The mailbox with six letters: five cards in view, the sixth scrolls in,
--    the engine's submenu over the cards, READ MAIL opens the sheet.
--
-- PR 4:
-- 9. Writing a letter from the party's held-item menu: the holder and the
--    stationery, the keys, SELECT, B, START and End writes it.
-- 10. Writing from the PC's push, which passes the holder and the item.
--
-- Stand-ins, all logged: the elevator and the bank are opened from their
-- World calls (the script's `elevator` and Mom's special do the same), with
-- the floor you got in on and the money set by the driver.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "servicescreens")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

-- The `elevator` commands' floor lists, by their first destination map.
local function floorLists(data)
  local out, seen = {}, {}
  local function scan(t, depth)
    if depth > 9 or seen[t] then return end
    seen[t] = true
    local f = t.floors
    if type(f) == "table" and type(f[1]) == "table" and f[1].destMap ~= nil then
      for _, row in ipairs(f) do out[row.destMap] = f end
    end
    for _, v in pairs(t) do if type(v) == "table" then scan(v, depth + 1) end end
  end
  scan(data.gen2Scripts or {}, 0)
  return out
end

local Mon = require("src.battle.gen2.Mon")

local function top(game) return game.stack:top() end

-- Opens the elevator as if the player came in from `from`; answers the menu
-- and a box for what onDone got.
local function openElevator(game, lists, from)
  local world = game.world
  world.backupMapId = from
  local got = {}
  local ok = world:openElevator(lists[from], function(row) got.done = true got.row = row end)
  L.check(ok, "the elevator opens from %s", from)
  L.U.wait(10)
  return top(game), got
end

local function tap(game, key, n)
  for _ = 1, n or 1 do L.U.tap(game, key); L.U.wait(4) end
end

return function(game)
  L.open("servicescreens")
  L.game = game
  L.U.wait(30)
  local world, data = game.world, game.data
  L.check(world and world.map, "the world is up")

  -- 1. The Battle Tower's menu.
  local order = data.gen2Constants and data.gen2Constants.specialOrder
  L.check(type(order) == "table" and #order > 0, "Polished's specials are read (%d)", order and #order or 0)
  local towerMenu = false
  for _, name in ipairs(order or {}) do
    if name == "BattleTowerRoomMenu" then towerMenu = true end
  end
  L.check(not towerMenu, "no special opens Crystal's Battle Tower menu (BattleTowerRoomMenu)")

  -- 2. The elevators.
  local ElevatorView = runtimeModule("ElevatorView")
  L.check(ElevatorView and ElevatorView.rows, "the cart's elevator (ElevatorView)")
  local lists = floorLists(data)
  L.check(lists.GOLDENROD_DEPT_STORE_1F and lists.CELADON_DEPT_STORE_1F, "both stores' floor lists")
  world:warpToMapId("GOLDENROD_DEPT_STORE_1F", 7, 6, "up"); P.settle(game)
  L.say("stand-in: the elevator opened from World:openElevator, got in on 1F")
  local menu, got = openElevator(game, lists, "GOLDENROD_DEPT_STORE_1F")
  L.check(menu and menu.floors and menu.isOpaque, "the elevator is a full screen")
  local rows = ElevatorView.rows(menu)
  L.check(#rows == 7, "Goldenrod: seven floors (%d)", #rows)
  local here
  for _, r in ipairs(rows) do
    L.say("  %s %s%s", r.floor, tostring(r.label), r.here and " (here)" or "")
    if r.here then here = r end
    L.check(r.label ~= nil, "%s has a label", r.floor)
  end
  L.check(here and here.floor == "1F", "the current floor is 1F")
  L.check(ElevatorView.nowOn(menu) == "Now on 1F", "the bar says Now on 1F (%s)", tostring(ElevatorView.nowOn(menu)))
  P.shot(game, "1-elevator")
  local fifth
  for i, row in ipairs(menu.floors) do if row.destMap == "GOLDENROD_DEPT_STORE_5F" then fifth = i end end
  while menu.index < fifth do tap(game, "down") end
  while menu.index > fifth do tap(game, "up") end
  P.shot(game, "1-elevator-5f")
  tap(game, "a")
  L.U.wait(10)
  L.check(got.done and got.row and got.row.destMap == "GOLDENROD_DEPT_STORE_5F", "a ride to 5F")
  L.check(top(game) ~= menu, "the elevator closed")

  menu, got = openElevator(game, lists, "GOLDENROD_DEPT_STORE_1F")
  while menu.index < menu.origin do tap(game, "down") end
  while menu.index > menu.origin do tap(game, "up") end
  tap(game, "a")
  L.U.wait(10)
  L.check(got.done and got.row == nil, "picking the floor you are on: no ride")

  menu, got = openElevator(game, lists, "CELADON_DEPT_STORE_3F")
  rows = ElevatorView.rows(menu)
  L.check(#rows == 5, "Celadon: five floors (%d)", #rows)
  P.shot(game, "1-elevator-celadon")
  tap(game, "b")
  L.check(got.done and got.row == nil, "B closes the elevator")

  if lists.ROCKET_HIDEOUT_B1F then
    menu, got = openElevator(game, lists, "ROCKET_HIDEOUT_B1F")
    rows = ElevatorView.rows(menu)
    local none = true
    for _, r in ipairs(rows) do if r.label then none = false end end
    L.check(none, "the Rocket Hideout's floors: numbers only")
    P.shot(game, "1-elevator-hideout")
    tap(game, "b")
  end

  -- 3. The Bank of Mom.
  local BankView = runtimeModule("BankView")
  L.check(BankView and BankView.model, "the cart's bank (BankView)")
  world:warpToMapId("PLAYERS_HOUSE_1F", 7, 4, "up"); P.settle(game)
  L.say("stand-in: the keypad opened from World:bankOfMomAmount, 12300 saved and 3000 held")
  local amount, closed
  world:bankOfMomAmount("deposit", 12300, 3000, function(a) amount, closed = a, true end)
  L.U.wait(10)
  local bank = top(game)
  L.check(bank and bank.kind == "deposit", "the keypad is up")
  tap(game, "left", 3)
  tap(game, "up", 2)
  L.check(bank.amount == 2000, "2000 typed (%s)", tostring(bank.amount))
  P.shot(game, "1-bank-deposit")
  tap(game, "up", 3)
  L.check(bank.amount == 3000, "the deposit stops at what you hold (%s)", tostring(bank.amount))
  tap(game, "a")
  L.U.wait(6)
  L.check(closed and amount == 3000, "A deposits 3000 (%s)", tostring(amount))

  amount, closed = nil, nil
  world:bankOfMomAmount("withdraw", 5000, 999000, function(a) amount, closed = a, true end)
  L.U.wait(10)
  bank = top(game)
  tap(game, "left", 3)
  tap(game, "up")
  L.check(bank.amount == 999, "the withdrawal stops at what you can carry (%s)", tostring(bank.amount))
  P.shot(game, "1-bank-withdraw")
  tap(game, "b")
  L.U.wait(6)
  L.check(closed and amount == nil, "B gives nothing")

  -- 4. The contest's comparison.
  local ContestView = runtimeModule("ContestView")
  L.check(ContestView and ContestView.cards, "the cart's contest cards (ContestView)")
  local Screens = require("src.ui.Screens")
  local save = game.save
  save.bugContest = { balls = 14 }
  local stock, caught = Mon.new(data, "PINSIR", 14), Mon.new(data, "SCYTHER", 15)
  local kept
  L.say("stand-in: the comparison pushed with a Pinsir L14 in stock, a Scyther L15 caught, 14 Park Balls")
  Screens.push(game, "Gen2ContestMenu", { save = save, stock = stock, caught = caught,
    onClose = function(k) kept = k; game.stack:pop() end })
  L.U.wait(10)
  local contest = top(game)
  local cards = ContestView.cards(contest, data)
  L.check(cards[1].header == "In stock" and cards[1].mon == stock and cards[2].mon == caught, "the two cards")
  L.check(contest.choice == 1, "the cursor starts on Switch")
  P.shot(game, "2-contest")
  tap(game, "right")
  L.check(contest.choice == 2, "right: Keep")
  P.shot(game, "2-contest-keep")
  tap(game, "a")
  L.U.wait(6)
  L.check(kept == stock, "Keep keeps the one in stock")
  save.bugContest = nil

  -- 5. The decorations.
  local DecorView = runtimeModule("DecorView")
  L.check(DecorView and DecorView.kinds, "the cart's decorations (DecorView)")
  local Engine = require("src.core.gen2.Decorations")
  local ev = world.events
  world:warpToMapId("PLAYERS_HOUSE_2F", 3, 3, "up"); P.settle(game)
  save.decorations = { bed = 2, poster = 16 }
  for _, id in ipairs({ 17, 25, 27, 34, 42 }) do Engine.give(ev, id) end
  L.say("stand-in: the diploma, a console, a big doll and two dolls owned; the menu pushed")
  local changed
  Screens.push(game, "Gen2DecorationMenu", { save = save, events = ev,
    onDone = function(c) changed = c; game.stack:pop() end })
  L.U.wait(10)
  local deco = top(game)
  L.check(deco.isOpaque, "the decorations are a full screen")
  local n = #deco.categories
  tap(game, "up")
  L.check(deco.index == n, "up from the first kind: the last (no Exit row) (%d of %d)", deco.index, n)
  tap(game, "down")
  L.check(deco.index == 1, "down from the last: the first")
  local poster
  for i, c in ipairs(deco.categories) do
    for _, id in ipairs(c.members or {}) do if id == 17 then poster = i end end
  end
  while deco.index < poster do tap(game, "down") end
  local kinds = DecorView.kinds(deco, { Decorations = Engine, label = function(c) return tostring(c.id) end })
  L.check(kinds[poster].placed ~= nil, "the poster kind: one in the room (%s)", tostring(kinds[poster].placed))
  P.shot(game, "2-decor-kinds")
  tap(game, "a")
  L.check(deco.mode == "items", "the posters' list")
  L.check(deco.rows[#deco.rows] ~= 0, "no Cancel row")
  L.check(deco.rows[#deco.rows] == deco.category.id, "Put it away is the last row")
  local items = DecorView.items(deco, { Decorations = Engine })
  local inRoom = 0
  for _, r in ipairs(items) do if r.inRoom then inRoom = inRoom + 1 end end
  L.check(inRoom == 1, "one poster In room")
  tap(game, "down")
  P.shot(game, "2-decor-list")
  tap(game, "b")
  L.check(deco.mode == "category" and deco.index == poster, "B: back on the posters' kind (%d)", deco.index)
  tap(game, "b")
  L.U.wait(6)
  L.check(changed == false, "B out, nothing changed")

  -- 6. The Day-Care's card.
  local DayCareCard = runtimeModule("DayCareCard")
  L.check(DayCareCard and DayCareCard.model, "the cart's Day-Care card")
  world:warpToMapId("ROUTE_34", 13, 9, "up"); P.settle(game)
  save.dayCare = nil
  local Breeding = require("src.core.gen2.Breeding")
  local K = { Breeding = Breeding, name = function(mon) return ContestView.monName(data, mon) end }
  L.check(DayCareCard.model(save, data, K) == nil, "nobody in: no card")
  local marill = Mon.new(data, "MARILL", 18)
  local growth = data.growth_rates and data.pokemon.MARILL and data.pokemon.MARILL.growthRate
  local okExp, exp21 = pcall(Mon.experienceForLevel, growth, 21)
  if okExp and exp21 then marill.experience = exp21 end
  local togepi = Mon.new(data, "TOGEPI", 12)
  local dc = Breeding.dayCare(save)
  dc.man.mon, dc.lady.mon = marill, togepi
  L.say("stand-in: a Marill L18 with L21's experience and a Togepi L12 in the Day-Care")
  local m = DayCareCard.model(save, data, K)
  L.check(m and m.man and m.lady, "both sides on the card")
  L.say("  man %s Lv%d +%d fee %d; lady %s Lv%d +%d fee %d", m.man.name, m.man.level, m.man.grown, m.man.fee,
    m.lady.name, m.lady.level, m.lady.grown, m.lady.fee)
  L.check(m.man.fee == Breeding.retrievePrice(m.man.grown), "the man's fee")
  local closed2
  Screens.push(game, "Gen2DayCareMenu", { save = save, side = "lady", text = world.text,
    onClose = function() closed2 = true; game.stack:pop() end })
  L.U.wait(40)
  P.shot(game, "2-daycare")
  for _ = 1, 40 do
    if closed2 then break end
    tap(game, "b"); L.U.wait(6)
  end
  L.check(closed2, "the talk ends")
  save.dayCare = nil

  -- 7. A letter from the party.
  local MailView = runtimeModule("MailView")
  L.check(MailView and MailView.sheet, "the cart's mail (MailView)")
  local Mail = require("src.core.gen2.Mail")
  world:warpToMapId("PLAYERS_HOUSE_2F", 3, 3, "up"); P.settle(game)
  local butterfree = Mon.new(data, "BUTTERFREE", 20)
  butterfree.item = "FLOWER_MAIL"
  save.party = { butterfree }
  save.mail = nil
  Mail.set(save, 1, Mail.entry("FLOWER_MAIL", "Thanks for the\ntrade. Take care", "KENJI", 1, "BUTTERFREE"))
  L.say("stand-in: a Butterfree holding a Flower Mail from KENJI; the party's MAIL menu pushed, READ")
  Screens.push(game, "Gen2MailMenu", { save = save, slot = 1, onClose = function() game.stack:pop() end })
  L.U.wait(6)
  top(game):read()
  L.U.wait(10)
  local letter = top(game)
  L.check(letter and letter.entry and letter.cartHolder == butterfree, "the letter knows its holder")
  local sheet = MailView.sheet(letter.entry, { lines = Mail.lines, items = data.items, holder = letter.cartHolder })
  L.check(sheet.lines[1] == "Thanks for the" and sheet.lines[2] == "trade. Take care", "the two lines")
  L.check(sheet.author == "KENJI", "the author")
  L.say("  the stationery: %s", sheet.name)
  P.shot(game, "3-letter")
  tap(game, "a")
  L.U.wait(10)
  L.check(top(game) ~= letter, "A closes the letter")

  -- 8. The mailbox.
  local authors = { "KENJI", "MOM", "gpicart", "ELM", "LYRA", "BILL" }
  local kinds2 = { "FLOWER_MAIL", "SURF_MAIL", "MIRAGE_MAIL", "LITEBLUEMAIL", "LOVELY_MAIL", "MUSIC_MAIL" }
  local mstate = Mail.state(save)
  mstate.box = {}
  for i, who in ipairs(authors) do
    mstate.box[i] = Mail.entry(kinds2[i], ("Letter %d from\n%s, see you!"):format(i, who), who, i, "PIKACHU")
  end
  L.say("stand-in: six letters in the mailbox")
  local boxClosed
  Screens.push(game, "Gen2MailboxMenu", { save = save, text = world.text,
    onClose = function() boxClosed = true; game.stack:pop() end })
  L.U.wait(10)
  local mbox = top(game)
  L.check(mbox.isOpaque, "the mailbox is a full screen")
  local mcards = MailView.cards(mbox, mbox:box())
  L.check(#mcards == 5, "five cards in view (%d)", #mcards)
  L.check(mcards[1].author == "KENJI" and mcards[1].preview:find("Letter 1 from", 1, true),
    "a card's author and preview")
  P.shot(game, "3-mailbox")
  tap(game, "down", 5)
  L.check(mbox.index == 6 and mbox.scroll == 1, "the sixth scrolls in (index %d, scroll %d)", mbox.index, mbox.scroll)
  tap(game, "a")
  L.check(mbox.submenu ~= nil, "A: the engine's submenu")
  P.shot(game, "3-mailbox-submenu")
  tap(game, "a")
  L.U.wait(10)
  L.check(top(game) ~= mbox and top(game).entry and top(game).entry.author == "BILL", "READ MAIL opens BILL's letter")
  P.shot(game, "3-mailbox-letter")
  tap(game, "b")
  L.U.wait(6)
  tap(game, "b")
  L.U.wait(6)
  L.check(boxClosed, "B out of the mailbox")
  save.mail = nil

  -- 9. Writing a letter: the party's held-item menu gives the Flower Mail
  -- (GivePartyItem's tail), the board on the naming keys.
  L.say("stand-in: the Butterfree's held-item menu, a Flower Mail given; the compose screen")
  local heldClosed
  Screens.push(game, "Gen2HeldItemMenu", { save = save, slot = 1, text = world.text,
    onClose = function() heldClosed = true; game.stack:pop() end })
  L.U.wait(6)
  local held = top(game)
  held:composeIfMail("FLOWER_MAIL")
  L.U.wait(10)
  local compose = top(game)
  L.check(compose ~= held and compose.text ~= nil, "the compose screen is up")
  L.check(compose.cartHolder == butterfree and compose.cartItem == "FLOWER_MAIL",
    "it knows the holder and the stationery")
  -- H is row 0 col 7, I row 0 col 8 on the ROM's board.
  tap(game, "right", 7); tap(game, "a"); tap(game, "right"); tap(game, "a")
  L.check(compose.text == "HI", "typed on the keys (%s)", tostring(compose.text))
  local wstate = MailView.writeState(compose, Mail.characters)
  local wlist = MailView.writeLayout(wstate)
  local keysDrawn, entry = 0, 0
  for _, d in ipairs(wlist) do
    if d.key then keysDrawn = keysDrawn + 1 end
    if d.entry then entry = entry + 1 end
  end
  L.check(entry == 2, "two letters in the field")
  L.say("  %d keys with a glyph", keysDrawn)
  L.check(keysDrawn >= 40, "the board on the naming keys")
  P.shot(game, "4-write")
  tap(game, "select")
  L.check(compose.lower, "SELECT: lower case")
  tap(game, "b")
  L.check(compose.text == "H", "B deletes")
  tap(game, "down", 5)
  L.check(compose.row == 5, "the strip")
  P.shot(game, "4-write-strip")
  tap(game, "start")
  L.check(compose.row == 5 and compose:bottomTarget() == 3, "START parks on End")
  tap(game, "a")
  L.U.wait(20)
  local written = Mail.get(save, 1)
  L.check(written and written.message == "H", "End writes the letter (%s)", written and tostring(written.message))
  for _ = 1, 20 do
    if heldClosed then break end
    tap(game, "b"); L.U.wait(6)
  end
  save.mail = nil

  -- 10. From the PC: the cart's own push passes the holder and the item.
  local pcClosed
  Screens.push(game, "Gen2MailCompose", { holder = butterfree, item = "SURF_MAIL",
    onDone = function() pcClosed = true; game.stack:pop() end })
  L.U.wait(6)
  L.check(top(game).cartItem == "SURF_MAIL", "the PC's stationery")
  P.shot(game, "4-write-pc")
  tap(game, "start"); tap(game, "a"); L.U.wait(6)
  L.check(pcClosed, "End closes it")

  L.pass("the service screens: the Battle Tower menu unreachable, the elevators, the Bank of Mom, the contest, the decorations, the Day-Care card, the mail, writing")
end
