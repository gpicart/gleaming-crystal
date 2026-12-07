-- Cap and Laser in the Pokegear's phone (docs/dev/rival-phone-plan.md,
-- PR 2; cart/runtime/RivalPhone.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/rivalphone.lua
--
-- 1. A save past Cap's first battle (gpicart's): on the next map load his
--    number is in the book, without a box; Laser's is not.
-- 2. The phone card: Cap's row (his name over "Rival", no place, no mark
--    during the story, his sprite); his SELECT page with the team he last
--    fought; Delete is refused.
-- 3. Calling him with nothing waiting: his idle line.
-- 4. The day he visits the house as a friend (before his last story
--    battle): no place, no swords, his idle line.  The day he visits for a
--    rematch: the row says "Your house" with the swords, and the call is
--    his house line.
-- 5. EXTRAS Off: no swords.
-- 6. He calls (PR 3): the day he visits, on entering a town his call is in
--    the engine's slot; a few steps and he rings with his house line; told,
--    not again that day.  Laser, past the summit's readiness, calls once.
-- 7. A tip (docs/dev/rival-tips-plan.md, PR 1; Tips.lua): with the first
--    badge Cap has two; his row shows the blue news mark, his SELECT page
--    "Has a tip for you!", the dock does not count it; calling him says a
--    greeting and the tip, twice; then the mark goes and the next call is
--    his idle line.
-- 8. Lyra (Polished's contact 5) with a tip: her greeting and the tip; with
--    none, Polished's own answer.
-- (The number box after the first battle is laser.lua's battle 1.)
--
-- Stand-ins, all logged: the battle flags, the house visitor of the day
-- (HouseVisitors.waitingFor), the option.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "rivalphone")
local Screens = require("src.ui.Screens")

local function module(suffix)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" then return value end
  end
end

local function shot(game, name) L.U.shot(game, L.out .. "/rivalphone-" .. name .. ".png") end

-- Cap's row on the card as drawn.
local function capRow(gear)
  gear:drawPanel()
  for _, r in ipairs(gear.polishedView.phone.rows) do
    if r.id == 60 then return r end
  end
end

-- A call to Cap: A on his row, Call; the pages the VM shows (world.lastText)
-- until the script ends, then B hangs up.
local function call(game, gear, label, who)
  local world = game.world
  -- Cleared first: the same line twice in a row (his idle one) is still seen.
  world.lastText = nil
  local seen, last = {}, nil
  L.gearCall(game, gear, who or "Cap")
  for _ = 1, 60 do
    if world.lastText ~= nil and world.lastText ~= last then
      last = world.lastText
      seen[#seen + 1] = last
    end
    if game.stack:top() ~= gear then L.U.tap(game, "a") end
    L.U.wait(6)
    if game.stack:top() == gear and not world.vm:running() and #seen > 0 then break end
  end
  local text = table.concat(seen, " / ")
  if gear.call and gear.call.text then text = text .. " / " .. tostring(gear.call.text) end
  L.say("%s: %s", label, text)
  if gear.call then L.U.tap(game, "b"); L.U.wait(6) end
  return text
end

-- 1. The seed.
local function seed(game, Rivals, Phone)
  local save = game.save
  L.check(not Phone.hasContact(save, 60), "a new game: no Cap")
  local cap = Rivals.byKey("cap")
  Rivals.setWon(save, cap, 1)
  Rivals.setWon(save, cap, 2)
  L.say("stand-in: Cap's battles 1 and 2 fought")
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  L.U.wait(80)
  L.check(Phone.hasContact(save, 60), "the next map load: Cap's number in the book")
  L.check(not Phone.hasContact(save, 61), "Laser not fought: not his")
  L.check(not game.world.vm:running(), "and no box on the map")
end

-- 2. The row and the SELECT page.
local function rowAndPage(game, gear, Rivals, Phone)
  L.check(L.gearCall(game, gear, "Cap", true) == 60, "the cursor on Cap")
  local row = capRow(gear)
  L.check(row and row.name == "Cap" and row.className == "Rival", "his row: Cap over Rival (%s / %s)",
    tostring(row and row.name), tostring(row and row.className))
  L.check(row and row.place == nil and #row.marks == 0, "no place and no mark during the story")
  L.check(row and row.sprite and row.sprite.name == Rivals.byKey("cap").sprite, "his map sprite")
  L.check(not Phone.canDelete(60), "his number cannot be deleted")
  shot(game, "row")
  L.U.tap(game, "select"); L.U.wait(8)
  gear:drawPanel()
  local info = gear.polishedView.phone.info
  L.check(gear.phoneInfo == 60 and info ~= nil, "SELECT: Cap's page")
  local team = info and info.page.team
  if info then
    local rows = {}
    for _, r in ipairs(info.page.rows) do rows[#rows + 1] = r.text end
    L.say("Cap's page: %s, team %s", table.concat(rows, " | "), tostring(team and team.id))
  end
  L.check(team and team.id == "CAP_2", "the team he last fought: battle 2's (%s)", tostring(team and team.id))
  shot(game, "page")
  L.U.tap(game, "b"); L.U.wait(8)
end

-- 4. and 5. The day he visits the house; EXTRAS Off.
local function house(game, gear, Rivals, Visitors)
  local waitingFor = Visitors.waitingFor
  Visitors.waitingFor = function() return "cap" end
  L.say("stand-in: today's house visitor is Cap, as a friend (battles 1 and 2 fought)")
  local row = capRow(gear)
  L.check(row and row.place == nil and #row.marks == 0, "a friend's visit: no place, no swords (%s)",
    tostring(row and row.place))
  L.check(call(game, gear, "the call, Cap visiting as a friend"):find("miss me", 1, true),
    "a friend's visit: his idle line, no battle promised")
  local mode = Visitors.mode
  Visitors.mode = function(key, env) if key == "cap" then return "fight" end return mode(key, env) end
  L.say("stand-in: his visit is a rematch (last story battle won)")
  row = capRow(gear)
  L.check(row and row.place == "Your house", "the row: Your house (%s)", tostring(row and row.place))
  L.check(row and row.marks[1] and row.marks[1].kind == "rematch", "with the swords")
  shot(game, "house")
  L.check(call(game, gear, "the call, Cap at the house"):find("at your house", 1, true), "his house line")
  Rivals.state.off = true
  row = capRow(gear)
  L.check(row and #row.marks == 0 and row.place == nil, "EXTRAS Off: no swords, no place")
  Rivals.state.off = false
  Visitors.waitingFor = waitingFor
  Visitors.mode = mode
end

-- 7. The tips.
local function tips(game, gear, Tips)
  local save = game.save
  save.player = save.player or {}
  save.player.badges = save.player.badges or {}
  save.player.badges.ZEPHYR = true
  L.say("stand-in: the Zephyr Badge")
  local row = capRow(gear)
  local mark = row and row.marks[#row.marks]
  L.check(mark and mark.kind == "news" and mark.tip, "Cap's row: the news mark (%s)", tostring(mark and mark.kind))
  shot(game, "tip-row")
  L.U.tap(game, "select"); L.U.wait(8)
  gear:drawPanel()
  local page = gear.polishedView.phone.info
  local said = {}
  for _, r in ipairs(page and page.page.marks or {}) do said[#said + 1] = r.text end
  L.say("Cap's page, marks: %s", table.concat(said, " | "))
  L.check(table.concat(said, " | "):find("Has a tip for you!", 1, true), "his page: Has a tip for you!")
  shot(game, "tip-page")
  L.U.tap(game, "b"); L.U.wait(8)
  local first = call(game, gear, "the call, a tip")
  L.check(first:find("Cap here! Perfect", 1, true) and first:find("EFFECTIVENESS", 1, true),
    "a greeting, then his first tip (EFFECTIVENESS)")
  local second = call(game, gear, "the call, the next tip")
  L.check(second:find("Oh, it's you!", 1, true) and second:find("START", 1, true),
    "the next greeting, then the bag's tip")
  row = capRow(gear)
  L.check(row and #row.marks == 0, "both told: no mark")
  L.check(call(game, gear, "the call, nothing left"):find("miss me", 1, true), "nothing left: his idle line")
  L.check(Tips.record(save).told.effect and Tips.record(save).told.sort, "both told in the save")
end

-- 8. Lyra's tip, then Polished's own answer (last: her ROM call talks on).
local function lyraTip(game, gear, Tips)
  local save = game.save
  -- Lyra (Polished's contact 5): the Pokégear opened her gift tip.
  local Phone = require("src.core.gen2.Phone")
  Phone.addContact(save, Tips.CONTACT.lyra)
  L.say("stand-in: Lyra's number in the book")
  local lyra = call(game, gear, "the call to Lyra, a tip", "Lyra")
  L.check(lyra:find("Good", 1, true) and lyra:find("GIFT on it", 1, true), "Lyra: a greeting, the gift's tip")
  for _, t in ipairs(Tips.LIST) do if t.who == "lyra" then Tips.record(save).told[t.key] = true end end
  L.say("stand-in: all of Lyra's tips told")
  local own = call(game, gear, "the call to Lyra, nothing left", "Lyra")
  L.check(own:find("Where are you", 1, true) and not own:find("GIFT on it", 1, true),
    "nothing left: Polished's own answer")
end

-- 6. The calls in.
local function callsIn(game, RivalPhone, Visitors, Phone, House)
  local save = game.save
  local function town()
    RivalPhone.state.queued = nil
    game.world:warpToMapId(House.TOWN, House.DOOR[1], House.DOOR[2] + 2, "down")
    P.settle(game)
  end
  local function walk()
    local m = P.mark()
    for _, dir in ipairs({ "left", "right", "left", "right", "left", "right" }) do
      W.step(game, dir, true)
      P.settle(game)
    end
    return P.joined(P.since(m))
  end
  P.input = function() if game.world.choicebox then return "b" end end
  Phone.clearSpecialCall(save)
  local waitingFor = Visitors.waitingFor
  Visitors.waitingFor = function() return "cap" end
  L.say("stand-in: today's house visitor is Cap as a friend, the warp into %s", House.TOWN)
  town()
  L.check(RivalPhone.state.queued == nil and Phone.specialCallVar(save) == 0,
    "a friend's visit: no call queued")
  local mode = Visitors.mode
  Visitors.mode = function(key, env) if key == "cap" then return "fight" end return mode(key, env) end
  L.say("stand-in: his visit is a rematch")
  town()
  local q = RivalPhone.state.queued
  L.check(q and q.key == "cap" and q.kind == "house", "his call queued on entering the town")
  L.check(Phone.specialCallVar(save) == RivalPhone.CALL_ID.cap, "in the engine's slot (%d)", Phone.specialCallVar(save))
  local said = walk()
  L.say("his call: %s", said)
  L.check(said:find("at your house", 1, true), "Cap rang with his house line")
  L.check(Phone.specialCallVar(save) == 0, "the slot cleared")
  town()
  L.check(RivalPhone.state.queued == nil and Phone.specialCallVar(save) == 0, "not again today")
  Visitors.waitingFor = waitingFor
  Visitors.mode = mode
  -- Laser: the summit's readiness, as RivalPhone's env reads it.
  Phone.addContact(save, RivalPhone.CONTACT.laser)
  local envFor = RivalPhone.envFor
  RivalPhone.envFor = function(g)
    local e = envFor(g)
    e.house = function() return nil end
    e.summit = function() return true end
    e.summitStamp = function() return "won:1" end
    e.first = function() return "laser" end
    return e
  end
  L.say("stand-in: the summit ready, Laser first")
  town()
  said = walk()
  L.say("his call: %s", said)
  L.check(said:find("Laser here", 1, true), "Laser rang with his summit line")
  town()
  L.check(RivalPhone.state.queued == nil, "once for that week")
  RivalPhone.envFor = envFor
  -- The finale's invitation by phone: the two beat Red the day before
  -- yesterday and the player never came home (gpicart, 2026-12-04).
  local Finale = module("runtime.RivalsFinale")
  local today = select(2, Finale.now(game))
  local kept = save[Finale.KEY]
  save[Finale.KEY] = { start = (today - 2) % Finale.WRAP, beat = (today - 1) % Finale.WRAP }
  L.say("stand-in: Cap and Laser beat Red yesterday, the invitation not given")
  town()
  q = RivalPhone.state.queued
  L.check(q and q.key == "cap" and q.kind == "invite", "the invitation queued (%s)", tostring(q and q.kind))
  said = walk()
  L.say("his call: %s", said)
  L.check(said:find("Big news", 1, true) and said:find("summit", 1, true), "Cap rang with the invitation")
  L.check(Finale.stage(Finale.record(save)) == "invited", "invited by phone (%s)", Finale.stage(Finale.record(save)))
  town()
  L.check(RivalPhone.state.queued == nil and Phone.specialCallVar(save) == 0,
    "no summit call on top of the invitation")
  save[Finale.KEY] = kept
  P.input = nil
end

return function(game)
  L.open("rivalphone")
  L.U.wait(30)
  local Rivals = module("runtime.Rivals")
  local RivalPhone = module("runtime.RivalPhone")
  local Visitors = module("runtime.HouseVisitors")
  local Phone = require("src.core.gen2.Phone")
  L.check(Rivals and RivalPhone and Visitors, "the cart's Rivals, RivalPhone and HouseVisitors are loaded")
  L.check(Phone.CONTACTS[60] and Phone.CONTACTS[60].cartRival == "cap", "contact 60 is Cap's")
  L.check(Phone.CONTACTS[61] and Phone.CONTACTS[61].cartRival == "laser", "contact 61 is Laser's")
  L.check(Phone.CONTACT_LIST_SIZE >= 61, "the book has their slots (%d)", Phone.CONTACT_LIST_SIZE)

  seed(game, Rivals, Phone)

  game.save.pokegearFlags = { map = true, phone = true, radio = true }
  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    onCall = function(c) return game:runPokegearCall(c) end,
    currentLandmark = game.world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.check(L.gearOpen(game, gear, "phone"), "the phone card")
  rowAndPage(game, gear, Rivals, Phone)

  -- 3. Calling him.
  L.check(call(game, gear, "the call, nothing waiting"):find("miss me", 1, true), "nothing waits: his idle line")

  house(game, gear, Rivals, Visitors)
  tips(game, gear, module("runtime.Tips"))
  game.stack:pop()
  L.U.wait(10)

  callsIn(game, RivalPhone, Visitors, Phone, module("runtime.House"))

  gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    onCall = function(c) return game:runPokegearCall(c) end,
    currentLandmark = game.world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.check(L.gearOpen(game, gear, "phone"), "the phone card again")
  lyraTip(game, gear, module("runtime.Tips"))

  L.pass("Cap and Laser in the phone: the number on load, the row and page, the calls out and in, "
    .. "not deletable, EXTRAS Off, a tip told")
end
