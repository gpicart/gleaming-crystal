-- Cap and Laser in the Pokegear's phone (cart/runtime/RivalPhone.lua,
-- docs/dev/rival-phone-plan.md PR 2): the rows, the number given after
-- the first battle (and on load for a save past it), what waits, the row's
-- facts, the answers, the lines' width.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Rivals = require("cart.runtime.Rivals")
local RivalPhone = require("cart.runtime.RivalPhone")
local Calls = require("cart.runtime.rivals.Calls")
local PhoneBook = require("cart.runtime.PhoneBook")
local PhoneInfo = require("cart.runtime.ui.PhoneInfo")
local Cap = require("cart.runtime.rivals.Cap")

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- A phone with the engine's book calls: a list of ids.
local function fakePhone()
  local P = { CONTACTS = {} }
  RivalPhone.addRows(P.CONTACTS)
  function P.hasContact(save, id) return save.book and save.book[id] or false end
  function P.addContact(save, id)
    if not P.CONTACTS[id] then return false end
    save.book = save.book or {}
    if save.book[id] then return false end
    save.book[id] = true
    return true
  end
  return P
end

-- ------------------------------------------------------------ the rows

do
  local contacts = { [5] = { index = 5 } }
  eq(RivalPhone.addRows(contacts), 2, "two rows")
  local c = contacts[RivalPhone.CONTACT.cap]
  eq(c.class, Cap.class, "Cap's row has his class")
  eq(c.member, "CAP_1", "and his first team")
  eq(c.calleeKey, RivalPhone.scriptKey("cap"), "a call to him runs his script")
  eq(c.callerTime, 0, "he never rings on his own (calls in come in PR 3)")
  eq(c.cartRival, "cap", "the row says whose it is")
  ok(contacts[5] ~= nil, "the other rows stay")
  c.map = "PLAYERS_HOUSE_ROOM"
  RivalPhone.addRows(contacts)
  eq(contacts[RivalPhone.CONTACT.cap].map, "PLAYERS_HOUSE_ROOM", "a fold keeps the place the refresh set")
  eq(RivalPhone.keyOf(61), "laser", "61 is Laser's")
  eq(RivalPhone.keyOf(5), nil, "5 is nobody's")
end

-- PhoneBook's key strips "_1" as well as "1".
eq(PhoneBook.key({ member = "CAP_1" }), "CAP", "CAP_1 -> CAP")
eq(PhoneBook.key({ member = "JOEY1" }), "JOEY", "JOEY1 -> JOEY")

-- ------------------------------------------------------------ the number

do
  local P = fakePhone()
  RivalPhone.state.phone = P
  local save = {}
  eq(#RivalPhone.seed(save, P), 0, "a new save: no numbers")
  Rivals.setWon(save, Cap, 1)
  local got = RivalPhone.seed(save, P)
  eq(#got, 1, "past Cap's first battle: one number on load")
  eq(got[1], "cap", "his")
  ok(P.hasContact(save, RivalPhone.CONTACT.cap), "and it is in the book")
  ok(RivalPhone.record(save).registered.cap, "the record says so")
  eq(#RivalPhone.seed(save, P), 0, "a second load adds nothing")
  ok(not RivalPhone.register(save, "cap", P), "registering again is not new")
  ok(RivalPhone.register(save, "laser", P), "Laser's number, new")

  -- After a battle (Rivals.scene): only with EXTRAS on.
  local save2 = {}
  local game = { save = save2 }
  local envFor = RivalPhone.envFor
  RivalPhone.envFor = function() return { extras = function() return false end } end
  ok(not RivalPhone.offer(game, "cap"), "EXTRAS Off: no number")
  RivalPhone.envFor = function() return { extras = function() return true end } end
  ok(RivalPhone.offer(game, "cap"), "EXTRAS On: his number")
  ok(not RivalPhone.offer(game, "cap"), "once")
  RivalPhone.envFor = envFor
end

-- The scene: the number box after the first battle's goodbye, the jingle
-- between the two boxes; nothing when it was already in the book.
do
  local saved = Rivals.state.objects
  Rivals.state.objects = { ["cap:1"] = 3 }
  local world = {
    player = { cellX = 4, cellY = 4 },
    objectEntity = function() return { cellX = 4, cellY = 3 } end,
  }
  local function play(isNew)
    local rows = {}
    local run = function(op, row) rows[#rows + 1] = { op, row } end
    Rivals.scene(Cap, 1, false, run, world, {
      free = function() return true end, movements = {}, aborted = function() return false end,
      setWon = function() end, music = function() end, mapMusic = function() end,
      classItems = function() end, lost = function() return false end,
      register = function() return isNew end, registerSfx = 77,
    })
    return rows
  end
  local rows = play(true)
  local texts, sfx = {}, nil
  for i, r in ipairs(rows) do
    if r[1] == "showtext" then texts[#texts + 1] = r[2].text end
    if r[1] == "playsound" then sfx = { i = i, id = r[2].id } end
  end
  eq(texts[#texts - 2], Rivals.textKey(Cap, 1, "after"), "his goodbye first")
  eq(texts[#texts - 1], Rivals.textKey(Cap, 0, "number"), "then his number")
  eq(texts[#texts], Rivals.textKey(Cap, 0, "registered"), "then the register line")
  eq(sfx and sfx.id, 77, "the register jingle plays")
  local after = 0
  for _, r in ipairs(play(false)) do
    if r[1] == "showtext" and r[2].text == Rivals.textKey(Cap, 0, "number") then after = after + 1 end
  end
  eq(after, 0, "already in the book: no box")
  Rivals.state.objects = saved
end

-- The texts go in the table.
do
  local txt = {}
  Rivals.state.objects = nil
  Rivals.install({}, {}, txt, {})
  ok(txt[Rivals.textKey(Cap, 0, "number")] ~= nil, "Cap's number box is a text")
  ok(tostring(txt[Rivals.textKey(Cap, 0, "registered")]):find("Cap's number", 1, true),
    "the register line names him")
  Rivals.state.objects = nil
end

-- ------------------------------------------------------------ what waits

do
  local function env(visitor, summit, extras)
    return {
      extras = function() return extras ~= false end,
      house = function() return visitor end,
      summit = function() return summit end,
    }
  end
  eq(RivalPhone.waiting("cap", env(nil, false)), nil, "nothing waits")
  eq(RivalPhone.waiting("cap", env("cap", false)).kind, "house", "the day he visits: the house")
  eq(RivalPhone.waiting("laser", env("cap", false)), nil, "Cap's day is not Laser's")
  eq(RivalPhone.waiting("laser", env("invitation", false)).kind, "house", "the invitation is both")
  eq(RivalPhone.waiting("laser", env(nil, true)).kind, "summit", "the summit")
  eq(RivalPhone.waiting("cap", env("cap", true)).kind, "house", "the house first")
  eq(RivalPhone.waiting("cap", env("cap", true, false)), nil, "EXTRAS Off: nothing")
  -- Before his last story battle he visits as a friend, with a gift.
  local friend = env("laser", false)
  friend.fights = function() return false end
  eq(RivalPhone.waiting("laser", friend), nil, "a friend's visit: no place")
  friend.fights = function() return true end
  eq(RivalPhone.waiting("laser", friend).kind, "house", "a rematch visit: the house")
  eq(RivalPhone.mapOf(nil), nil, "no place while nothing waits")
  eq(RivalPhone.mapOf({ kind = "house" }), require("cart.runtime.House").ROOM, "the house's room")
  eq(RivalPhone.mapOf({ kind = "summit" }), require("cart.runtime.RivalsFinale").MAP, "the summit's map")
end

-- The answers.
eq(RivalPhone.answer("cap", nil), Calls.cap.idle, "nothing waits: his idle line")
eq(RivalPhone.answer("cap", { kind = "house" }), Calls.cap.house, "the house's")
eq(RivalPhone.answer("laser", { kind = "summit" }), Calls.laser.summit, "the summit's")

-- The row's facts: his name, no place or mark during the story, his team.
do
  local envFor = RivalPhone.envFor
  local waits = nil
  RivalPhone.envFor = function()
    return { extras = function() return true end, house = function() return waits end,
      summit = function() return false end }
  end
  local save = {}
  Rivals.setWon(save, Cap, 1)
  Rivals.setWon(save, Cap, 2)
  local contact = { cartRival = "cap", member = "CAP_1" }
  local f = RivalPhone.info({ save = save }, contact, { member = "CAP_1", flags = { day = {} } })
  eq(f.name, "Cap", "his name")
  eq(f.className, "Rival", "over Rival")
  eq(f.place, nil, "no place during the story")
  eq(#f.marks, 0, "and no mark")
  eq(f.flags, nil, "no rematch day")
  ok(f.sprite and f.sprite.name == Cap.sprite, "his map sprite")
  local rows = { { id = "CAP_1" }, { id = "CAP_2" }, { id = "CAP_3" } }
  eq(select(2, PhoneInfo.teamOf(f.member, f.count, rows)), 2, "the team he last fought: battle 2's")
  waits = "cap"
  f = RivalPhone.info({ save = save }, contact, {})
  eq(f.place, "Your house", "the day he visits: Your house")
  eq(f.marks[1] and f.marks[1].kind, "rematch", "with the swords")
  RivalPhone.envFor = envFor
end

-- ------------------------------------------------------------ the lines

for _, key in ipairs(RivalPhone.KEYS) do
  for _, which in ipairs({ "number", "registered", "house", "summit", "idle" }) do
    local line = Calls[key][which]
    ok(type(line) == "string" and line ~= "", ("%s has a %s line"):format(key, which))
    local errs = Rivals.lineErrors(line or "")
    eq(#errs, 0, ("%s %s: lines of 18 glyphs (%s)"):format(key, which, errs[1] or ""))
  end
end
for _, which in ipairs({ "invite", "inviteNoHouse" }) do
  local line = Calls.cap[which]
  ok(type(line) == "string" and line:find("Mt.", 1, true), "Cap has the " .. which .. " line")
  local errs = Rivals.lineErrors(line or "")
  eq(#errs, 0, ("cap %s: lines of 18 glyphs (%s)"):format(which, errs[1] or ""))
end

-- ------------------------------------------------------------ the calls in (PR 3)

-- Their special calls are their own: not Lyra's (Announce) nor Elm's prizes'.
do
  local ids = { [require("cart.runtime.Announce").ID] = "announce",
    [require("cart.runtime.CompletionPrizes").CALL_ID] = "prizes" }
  for key, id in pairs(RivalPhone.CALL_ID) do
    eq(ids[id], nil, key .. "'s call id is free (" .. id .. ")")
    ids[id] = key
    ok(id < 256, key .. "'s call id fits the save's byte")
  end
end

do
  local function env(t)
    return {
      extras = function() return t.extras ~= false end,
      house = function() return t.visitor end,
      summit = function() return t.summit ~= nil end,
      summitStamp = function() return t.summit end,
      first = function() return t.first or "cap" end,
      day = function() return t.day or 10 end,
      invite = function() return t.invite end,
    }
  end
  local r = RivalPhone.reasons(env({ visitor = "cap" }))
  eq(#r, 1, "Cap visits: one reason")
  eq(r[1].key .. ":" .. r[1].kind .. ":" .. r[1].stamp, "cap:house:day:10", "his house call, today's")
  r = RivalPhone.reasons(env({ visitor = "invitation" }))
  eq(#r, 0, "the invitation in the room: a surprise, no call")
  r = RivalPhone.reasons(env({ visitor = "invitation", invite = "invite:4" }))
  eq(r[1] and (r[1].key .. ":" .. r[1].kind .. ":" .. r[1].stamp), "cap:invite:invite:4",
    "a day later: Cap calls with the invitation")
  eq(#RivalPhone.reasons(env({ invite = "invite:4" })), 1, "with no house too")
  -- The call taken: the record invited, the summit's own first call told.
  do
    local sv, accepted = {}, false
    local e = env({ invite = "invite:4", summit = "invited:5", first = "cap" })
    e.accept = function() accepted = true end
    eq(RivalPhone.invited(sv, e, true), Calls.cap.invite, "the invitation's line")
    ok(accepted, "the finale's record is marked")
    eq(RivalPhone.record(sv).told.cap.summit, "invited:5", "the summit's first call is not made on top")
    eq(RivalPhone.invited({}, e, false), Calls.cap.inviteNoHouse, "no house: the other opening")
    eq(#RivalPhone.update(sv, RivalPhone.reasons(env({ summit = "invited:5", first = "cap" })),
      function() return true end), 0, "no summit call after it")
  end
  r = RivalPhone.reasons(env({ visitor = "lyra" }))
  eq(#r, 0, "somebody else visits: no call")
  r = RivalPhone.reasons(env({ summit = "won:3", first = "laser" }))
  eq(r[1] and (r[1].key .. ":" .. r[1].kind), "laser:summit", "the summit: who fights first calls")
  eq(#RivalPhone.reasons(env({ visitor = "cap", summit = "won:3", extras = false })), 0, "EXTRAS Off: none")
  -- gpicart's playtest, 2026-11-27: Laser called to battle, then came as a
  -- friend with a gift.  A friend's visit rings no call.
  local friend = env({ visitor = "laser" })
  friend.fights = function(k) return k ~= "laser" end
  eq(#RivalPhone.reasons(friend), 0, "Laser's friend visit: no call")
  friend.fights = function() return true end
  eq(#RivalPhone.reasons(friend), 1, "Laser's rematch visit: his call")

  -- The queue.
  local save = {}
  local has = function() return true end
  local reasons = RivalPhone.reasons(env({ visitor = "cap" }))
  eq(#RivalPhone.update(save, reasons, has), 1, "queued")
  eq(#RivalPhone.update(save, reasons, has), 1, "once")
  eq(#RivalPhone.update(save, reasons, function() return false end), 1,
    "kept while waiting (no new one without the number)")
  local save2 = {}
  eq(#RivalPhone.update(save2, reasons, function() return false end), 0, "no number: no call")

  -- The ring: into an empty slot, never over another call.
  local slot = 0
  local P = {
    specialCallVar = function() return slot end,
    hasSpecialCall = function() return slot ~= 0 end,
    queueSpecialCall = function(_, id) slot = id end,
    clearSpecialCall = function() slot = 0 end,
  }
  slot = 200
  eq(RivalPhone.ring(save, P), nil, "Lyra's call in the slot: he waits")
  slot = 0
  local rung = RivalPhone.ring(save, P)
  eq(rung and rung.key, "cap", "the slot empty: his call")
  eq(slot, RivalPhone.CALL_ID.cap, "on id 201")
  eq(RivalPhone.ring(save, P), nil, "rung already: nothing more")
  eq(slot, RivalPhone.CALL_ID.cap, "and his call stays")

  -- Taken: told, not again the same day; again the next day he visits.
  local e = RivalPhone.take(save)
  eq(e and e.kind, "house", "the call taken")
  slot = 0
  eq(#RivalPhone.update(save, reasons, has), 0, "told today: not again")
  eq(#RivalPhone.update(save, RivalPhone.reasons(env({ visitor = "cap", day = 11 })), has), 1,
    "another day he visits: a new call")

  -- A reason gone before the ring: dropped, and his call out of the slot.
  RivalPhone.ring(save, P)
  eq(slot, RivalPhone.CALL_ID.cap, "queued for day 11")
  eq(#RivalPhone.update(save, {}, has), 0, "the day over: dropped")
  eq(RivalPhone.ring(save, P), nil, "nothing to ring")
  eq(slot, 0, "and the slot cleared")

  -- The summit: once per readiness.
  local sr = RivalPhone.reasons(env({ summit = "won:3" }))
  eq(#RivalPhone.update(save, sr, has), 1, "the summit ready: a call")
  RivalPhone.take(save)
  eq(#RivalPhone.update(save, sr, has), 0, "the same week: not again")
  eq(#RivalPhone.update(save, RivalPhone.reasons(env({ summit = "won:10" })), has), 1, "the next readiness: again")
end

print(("polished_cart_rivalphone_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
