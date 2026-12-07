-- Cap and Laser in the Pokegear's phone (docs/dev/rival-phone-plan.md,
-- PR 2).  Not Polished's: gpicart's characters.
--
--   * the number: after the first battle fought against each, won or lost,
--     he gives his number in a box of his own and the register jingle
--     plays.  No yes or no.  A save already past that battle gets it on its
--     next load, without the box (decision 7);
--   * the row: a contact of the engine's book on a slot well past
--     Polished's (60, 61), his map sprite in his colour, "Cap" over
--     "Rival".  During the story the row says no place and has no mark
--     (option C: the ambushes stay a surprise);
--   * after his last story battle the row's place is "Your house" the day
--     he waits there and Mt. Silver while the summit waits, with the
--     swords; RivalPhone.waiting answers both, for the row, the call out
--     and (PR 3) the calls in;
--   * calling him: with a rematch waiting he says his call's line, with
--     nothing waiting a short line in character (rivals/Calls.lua);
--   * he calls (PR 3), after the story only: once on a day he waits at the
--     house, once each time the summit is ready (the one who fights first
--     there), and Cap once with the finale's invitation when the player
--     has not come home for it (kind "invite": the call itself invites,
--     and the summit's first call is not made on top of it).  As Lyra's calls
--     (Announce.lua): a row of the cart's in the engine's special calls (202
--     Cap, 203 Laser), a queue of the cart's, rung on a map load with the
--     slot empty, outside only (so never from the house or the summit); a
--     call whose reason is gone before it rings is dropped;
--   * the number cannot be deleted (as Mom's and Elm's);
--   * all of it follows EXTRAS: with EXTRAS Off nothing is registered and
--     a row already in the book shows no swords.
--
-- save.gleamingRivalPhone = { registered = { cap = true },
--   told = { cap = { house = stamp, summit = stamp } },
--   waiting = { { key, kind, stamp }... } }.  A stamp names one reason: the
--   day of a visit, the summit's readiness ("invited:day", "won:day").
--
-- Mechanisms: two rows put back into the engine's Phone.CONTACTS after
-- each fold (PhoneNames.reslot, wrapped here), a wrap of Phone.canDelete,
-- one script per callee and per caller in data.gen2Scripts, two rows in
-- Phone.SPECIAL_CALLS queued through Phone.queueSpecialCall, `map.entered`.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.RivalPhone"):gsub("RivalPhone$", "")

local RivalPhone = {}

RivalPhone.KEY = "gleamingRivalPhone"
RivalPhone.CONTACT = { cap = 60, laser = 61 }
RivalPhone.KEYS = { "cap", "laser" }
RivalPhone.OP = "cart_rivalphone"
RivalPhone.SCRIPT_PREFIX = "cart:rivalphone:"
-- The engine's ANYTIME (MORN | DAY | NITE).
RivalPhone.ANYTIME = 7
RivalPhone.PLACE = { house = "Your house", summit = "Mt. Silver" }
-- The special calls: past Announce's 200 and CompletionPrizes' 201, within
-- the save's byte.
RivalPhone.CALL_ID = { cap = 202, laser = 203 }

RivalPhone.state = {}

local function rivals() return require(ROOT .. "Rivals") end
local function calls() return require(ROOT .. "rivals.Calls") end

function RivalPhone.keyOf(id)
  for key, cid in pairs(RivalPhone.CONTACT) do
    if cid == id then return key end
  end
end

function RivalPhone.scriptKey(key) return RivalPhone.SCRIPT_PREFIX .. key .. ":out" end
function RivalPhone.callScriptKey(key) return RivalPhone.SCRIPT_PREFIX .. key .. ":in" end

-- The contact row of `key`'s rival, in Phone.CONTACTS' shape.
function RivalPhone.row(key)
  local rival = rivals().byKey(key)
  return {
    index = RivalPhone.CONTACT[key], class = rival.class, member = rival.class .. "_1",
    calleeTime = RivalPhone.ANYTIME, callerTime = 0,
    calleeKey = RivalPhone.scriptKey(key), cartRival = key,
    -- His random call (Tips.lua adds him to the engine's draw while he has
    -- a tip; callerTime 0 keeps him out of it otherwise).
    callerKey = "cart:tips:" .. key .. ":in",
  }
end

-- Puts the two rows into `contacts` (Phone.CONTACTS).  Answers how many.
function RivalPhone.addRows(contacts)
  if type(contacts) ~= "table" then return 0 end
  local n = 0
  for _, key in ipairs(RivalPhone.KEYS) do
    local id = RivalPhone.CONTACT[key]
    local old = contacts[id]
    local row = RivalPhone.row(key)
    -- The map the refresh set, kept across a fold.
    if type(old) == "table" and old.cartRival == key then row.map = old.map end
    contacts[id] = row
    n = n + 1
  end
  return n
end

-- ------------------------------------------------------------ the record

function RivalPhone.record(save)
  if type(save) ~= "table" then return { registered = {} } end
  local rec = save[RivalPhone.KEY]
  if type(rec) ~= "table" then
    rec = {}
    save[RivalPhone.KEY] = rec
  end
  if type(rec.registered) ~= "table" then rec.registered = {} end
  if type(rec.told) ~= "table" then rec.told = {} end
  if type(rec.waiting) ~= "table" then rec.waiting = {} end
  return rec
end

-- Has the player fought `rival` at least once (won or lost)?
function RivalPhone.met(save, rival)
  local R = rivals()
  for n = 1, #rival.battles do
    if R.won(save, rival, n) then return true end
  end
  return false
end

-- His number into the book.  Answers true when it was not there before.
-- `phone` is the engine's Phone.
function RivalPhone.register(save, key, phone)
  local rec = RivalPhone.record(save)
  local id = RivalPhone.CONTACT[key]
  if not id then return false end
  local had = phone.hasContact(save, id)
  rec.registered[key] = true
  if had then return false end
  local ok = phone.addContact(save, id)
  return ok and true or false
end

-- His number after a battle (Rivals.scene's goodbye): registered when
-- EXTRAS is on and it was not in the book.  Answers true when new.
function RivalPhone.offer(game, key)
  local phone = RivalPhone.state.phone
  if not (phone and game and game.save) then return false end
  if not RivalPhone.envFor(game).extras() then return false end
  return RivalPhone.register(game.save, key, phone)
end

-- A save past the first battle gets the numbers, silently.  Answers the
-- keys registered now.
function RivalPhone.seed(save, phone)
  local out = {}
  for _, rival in ipairs(rivals().list()) do
    local id = RivalPhone.CONTACT[rival.key]
    if id and RivalPhone.met(save, rival) and not phone.hasContact(save, id) then
      if RivalPhone.register(save, rival.key, phone) then out[#out + 1] = rival.key end
    end
  end
  return out
end

-- ------------------------------------------------------------ what waits

-- What waits for the player from `key`, the first that holds:
-- { kind = "house" } (the day's visitor is him, or the invitation, not
-- fought), { kind = "summit" } (the two wait on Mt. Silver), or nil.
-- `env`: house() -> the visitor's key or nil; summit() -> boolean;
-- extras() -> boolean; fights(key) -> whether his visit today is a
-- battle (HouseVisitors.mode).  Before his last story battle he comes as
-- a friend with a gift, not a rematch: no place, no swords, no call
-- (gpicart's playtest, 2026-11-27: Laser called to battle, then gave an
-- item).
local function houseVisitor(env)
  local visitor = env.house and env.house()
  if (visitor == "cap" or visitor == "laser") and env.fights and not env.fights(visitor) then
    return nil
  end
  return visitor
end
RivalPhone.houseVisitor = houseVisitor

function RivalPhone.waiting(key, env)
  if env.extras and not env.extras() then return nil end
  local visitor = houseVisitor(env)
  if visitor == key or visitor == "invitation" then return { kind = "house" } end
  if env.summit and env.summit() then return { kind = "summit" } end
  return nil
end

-- ------------------------------------------------------------ the calls in

-- The reasons to call now, each { key, kind, stamp }.  `env` as waiting's,
-- plus day() -> today, summitStamp() -> the readiness's name or nil,
-- first() -> who fights first at the summit, invite() -> the stamp of the
-- finale's invitation by phone or nil.  The invitation waiting in the
-- room is a surprise: no call that day.
function RivalPhone.reasons(env)
  local out = {}
  if env.extras and not env.extras() then return out end
  local visitor = houseVisitor(env)
  local day = env.day and env.day()
  if (visitor == "cap" or visitor == "laser") and day then
    out[#out + 1] = { key = visitor, kind = "house", stamp = "day:" .. day }
  end
  local invite = env.invite and env.invite()
  if invite then out[#out + 1] = { key = "cap", kind = "invite", stamp = invite } end
  local stamp = env.summit and env.summit() and env.summitStamp and env.summitStamp()
  if stamp then
    out[#out + 1] = { key = (env.first and env.first()) or "cap", kind = "summit", stamp = stamp }
  end
  return out
end

local function holds(reasons, e)
  for _, r in ipairs(reasons) do
    if r.key == e.key and r.kind == e.kind and r.stamp == e.stamp then return true end
  end
  return false
end

-- The queue brought up to date: a reason not told nor waiting goes in (when
-- his number is in the book); a waiting call whose reason is gone goes out.
-- `has(key)`: his number is in the book.  Answers the queue.
function RivalPhone.update(save, reasons, has)
  local rec = RivalPhone.record(save)
  local kept = {}
  for _, e in ipairs(rec.waiting) do
    if type(e) == "table" and holds(reasons, e) then kept[#kept + 1] = e end
  end
  rec.waiting = kept
  for _, r in ipairs(reasons) do
    local told = rec.told[r.key]
    if not (told and told[r.kind] == r.stamp) and not holds(rec.waiting, r) and (not has or has(r.key)) then
      rec.waiting[#rec.waiting + 1] = { key = r.key, kind = r.kind, stamp = r.stamp }
    end
  end
  return rec.waiting
end

-- Into the engine's slot when it is empty: answers the call queued or nil.
-- A call of his still in the slot whose reason is gone is taken out first.
function RivalPhone.ring(save, phone)
  local rec = RivalPhone.record(save)
  local queued = phone.specialCallVar and phone.specialCallVar(save) or 0
  local mine = false
  for _, id in pairs(RivalPhone.CALL_ID) do if queued == id then mine = true end end
  if mine then
    local head = rec.waiting[1]
    if head and RivalPhone.CALL_ID[head.key] == queued then return nil end
    phone.clearSpecialCall(save)
  end
  local head = rec.waiting[1]
  if not head or phone.hasSpecialCall(save) then return nil end
  phone.queueSpecialCall(save, RivalPhone.CALL_ID[head.key])
  return head
end

-- The call itself: the first waiting, told.  Answers it.
function RivalPhone.take(save)
  local rec = RivalPhone.record(save)
  local e = table.remove(rec.waiting, 1)
  if not e then return nil end
  rec.told[e.key] = rec.told[e.key] or {}
  rec.told[e.key][e.kind] = e.stamp
  return e
end

-- The env of the running game.
function RivalPhone.envFor(game)
  local Visitors = require(ROOT .. "HouseVisitors")
  local Finale = require(ROOT .. "RivalsFinale")
  local Options = require(ROOT .. "Options")
  return {
    extras = function() return not rivals().state.off and Options.extrasOn(game and game.save) end,
    house = function() return Visitors.waitingFor(game) end,
    fights = function(key) return Visitors.mode(key, Visitors.poolEnv(game)) == "fight" end,
    summit = function()
      if not (game and game.save) then return false end
      local rec, day = Finale.now(game)
      return Finale.atSummit(rec, day)
    end,
    day = function() return require(ROOT .. "DailyObjects").today() end,
    summitStamp = function()
      local rec = Finale.record(game and game.save)
      local stage = Finale.stage(rec)
      if stage == "invited" then return "invited:" .. tostring(rec.invited) end
      if stage == "won" then return "won:" .. tostring(rec.lastWin or rec.wonDay) end
      return nil
    end,
    first = function()
      local second = Finale.secondOf(Finale.record(game and game.save))
      return second == "cap" and "laser" or "cap"
    end,
    invite = function() return Finale.calls(game) end,
    accept = function()
      Finale.invite(Finale.record(game.save), require(ROOT .. "DailyObjects").today())
    end,
  }
end

-- The map a row names while something waits (the place on the row, and
-- the engine's "on this very map" for a call out).
function RivalPhone.mapOf(w)
  if not w then return nil end
  if w.kind == "house" then return require(ROOT .. "House").ROOM end
  if w.kind == "summit" then return require(ROOT .. "RivalsFinale").MAP end
end

-- The rows' maps brought up to date.
function RivalPhone.refresh(game, phone)
  local env = RivalPhone.envFor(game)
  for _, key in ipairs(RivalPhone.KEYS) do
    local contact = phone.CONTACTS[RivalPhone.CONTACT[key]]
    if type(contact) == "table" then contact.map = RivalPhone.mapOf(RivalPhone.waiting(key, env)) end
  end
end

-- The row's facts for the list and the SELECT page (ui/Pokegear.lua's
-- state.phoneInfo asks this first for a contact with `cartRival`).
function RivalPhone.info(game, contact, base)
  local key = contact.cartRival
  local rival = rivals().byKey(key)
  local w = RivalPhone.waiting(key, RivalPhone.envFor(game))
  base = base or {}
  base.name, base.className = rival.trainerName, rival.className
  base.place = w and RivalPhone.PLACE[w.kind] or nil
  base.marks = w and { { kind = "rematch" } } or {}
  -- A tip to tell (Tips.lua): the news mark, after the swords.
  if game and game.save then
    local Tips = require(ROOT .. "Tips")
    pcall(Tips.addMark, base.marks, game.save, key, Tips.envFor(game))
  end
  base.sprite = RivalPhone.sprite(key)
  -- The team he last fought: his latest story battle fought (PhoneInfo.teamOf
  -- shows team member + count, and the member is CLASS_1).
  local last = 1
  local save = game and game.save
  for n = #rival.battles, 1, -1 do
    if rivals().won(save, rival, n) then last = n break end
  end
  base.count = last - 1
  base.flags = nil
  return base
end

function RivalPhone.sprite(key)
  local R = rivals()
  local rival = R.byKey(key)
  return rival and { name = rival.sprite, palette = R.PAL_OW[rival.spritePalette] } or nil
end

-- The finale's invitation taken by phone: the two wait at the summit from
-- now, and the summit's own first call counts as made.  `env` as
-- reasons', plus accept() -> marks the finale's record invited.  Answers Cap's line.
function RivalPhone.invited(save, env, hasHouse)
  local rec = RivalPhone.record(save)
  if env.accept then env.accept() end
  local stamp = env.summitStamp and env.summitStamp()
  local first = (env.first and env.first()) or "cap"
  if stamp then
    rec.told[first] = rec.told[first] or {}
    rec.told[first].summit = stamp
  end
  local lines = calls().cap
  return hasHouse and lines.invite or lines.inviteNoHouse
end

-- His answer when the player calls: the line of what waits, else idle.
function RivalPhone.answer(key, w)
  local lines = calls()[key]
  if not lines then return nil end
  return w and lines[w.kind] or lines.idle
end

-- ------------------------------------------------------------ the wiring

-- The two special-call rows, put back before each ring: Phone.useExtracted
-- overlays the cache's rows on every load (as for Announce's).
function RivalPhone.install(Phone)
  for key, id in pairs(RivalPhone.CALL_ID) do
    local name = "SPECIALCALL_GLEAMING_" .. key:upper()
    Phone.SPECIAL_CALLS[id] = { name = name, condition = "outside", contact = RivalPhone.CONTACT[key],
      scriptKey = RivalPhone.callScriptKey(key) }
    Phone.SPECIALCALL[name] = id
  end
end

-- On a map load: the numbers of a save past the first battles, the rows'
-- places, the queue, the ring.  Answers the call queued, or nil.
function RivalPhone.check(game, Phone)
  local save = game and game.save
  if type(save) ~= "table" then return nil end
  local env = RivalPhone.envFor(game)
  local on = env.extras()
  if on then RivalPhone.seed(save, Phone) end
  RivalPhone.refresh(game, Phone)
  local reasons = on and RivalPhone.reasons(env) or {}
  RivalPhone.update(save, reasons, function(key) return Phone.hasContact(save, RivalPhone.CONTACT[key]) end)
  RivalPhone.install(Phone)
  return RivalPhone.ring(save, Phone)
end

-- `opts.sfxOrder`: the engine's sfx names, for the register jingle's id.
function RivalPhone.apply(mod, link, Log, opts)
  local ok, Phone = Patch.require("src.core.gen2.Phone")
  if not ok then return false end
  RivalPhone.state.phone = Phone
  for i, name in ipairs((opts and opts.sfxOrder) or {}) do
    if name == "Sfx_RegisterPhoneNumber" then RivalPhone.state.sfx = i - 1 end
  end
  local PhoneNames = require(ROOT .. "PhoneNames")
  -- PhoneNames.reslot runs after each fold of the book: the rows go back
  -- in before it sizes the book.
  if not RivalPhone.state.reslotWrapped then
    RivalPhone.state.reslotWrapped = true
    local reslot = PhoneNames.reslot
    PhoneNames.reslot = function(P, data)
      RivalPhone.addRows(P.CONTACTS)
      local n = reslot(P, data)
      RivalPhone.addRows(P.CONTACTS)
      PhoneNames.unlimit(P)
      return n
    end
  end
  RivalPhone.addRows(Phone.CONTACTS)
  PhoneNames.unlimit(Phone)
  local canDelete = Patch.original(Phone, "canDelete")
  Patch.wrap(Phone, "canDelete", function(id, ...)
    if RivalPhone.keyOf(tonumber(id)) then return false end
    return canDelete(id, ...)
  end)
  local game = mod.game
  local data = game and game.data
  if data and data.gen2Scripts then
    for _, key in ipairs(RivalPhone.KEYS) do
      data.gen2Scripts[RivalPhone.scriptKey(key)] = { { op = RivalPhone.OP, who = key }, { op = "end" } }
      data.gen2Scripts[RivalPhone.callScriptKey(key)] = { { op = RivalPhone.OP, who = key, incoming = true },
        { op = "end" } }
    end
  end
  RivalPhone.install(Phone)
  mod.events:on("map.entered", function()
    local done, queued = pcall(RivalPhone.check, mod.game, Phone)
    if done and queued then RivalPhone.state.queued = queued end
  end)
  if link and link.OWN then
    link.OWN[RivalPhone.OP] = function(_, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save and cmd) then return nil end
      -- His call: the first waiting, told; the slot cleared, as every ROM
      -- caller script does.  He says what waits now (his idle line if the
      -- reason went while the phone rang).
      local w = RivalPhone.waiting(cmd.who, RivalPhone.envFor(g))
      if cmd.incoming then
        local e = RivalPhone.take(g.save)
        Phone.clearSpecialCall(g.save)
        RivalPhone.state.last = e
        if e and e.kind == "invite" then
          -- The invitation, if it still waits (not given in the room
          -- while the phone rang).
          local env = RivalPhone.envFor(g)
          if env.invite() == e.stamp then
            local H = require(ROOT .. "House")
            local text = RivalPhone.invited(g.save, env, H.owned(g.save) and H.on(g.save))
            local name = require(ROOT .. "HouseVisitors").playerName(g.save)
            vm:showRaw((text:gsub("{PLAYER}", function() return name end)))
            return nil
          end
        elseif e and w then
          w = { kind = e.kind }
        end
      end
      -- The player calls with nothing waiting: his next tip first
      -- (Tips.lua; a rematch's line wins over a tip).
      if not cmd.incoming and not w then
        local Tips = require(ROOT .. "Tips")
        local okT, text = pcall(Tips.callOut, g, cmd.who)
        if okT and text then
          Tips.show(vm, g, text)
          return nil
        end
      end
      local line = RivalPhone.answer(cmd.who, w)
      if line then
        local name = require(ROOT .. "HouseVisitors").playerName(g.save)
        vm:showRaw((line:gsub("{PLAYER}", function() return name end)))
      end
      return nil
    end
  end
  if Log then
    Log.say("rival phone: Cap and Laser on contacts %d and %d, %d slots, special calls %d and %d",
      RivalPhone.CONTACT.cap, RivalPhone.CONTACT.laser, Phone.CONTACT_LIST_SIZE, RivalPhone.CALL_ID.cap,
      RivalPhone.CALL_ID.laser)
  end
  return true
end

return RivalPhone
