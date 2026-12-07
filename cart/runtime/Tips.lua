-- Lyra, Cap and Laser tell you what there is (docs/dev/rival-tips-plan.md).
--
-- Not Polished's: the cart's.  A list of tips, each owned by one of the
-- three friends (Tips.LIST, the lines in rivals/TipLines.lua):
--
--   * a tip OPENS with the story (`opens`: a badge, a place, the house) and
--     is FOUND once the player has used the thing on their own (`found`); a
--     tip found is never told (it is marked told, silently);
--   * a friend's PENDING tip is their first open tip not told, in the order
--     the tips opened (two opened together in the list's order, decision
--     6); `rec.opened` keeps that order;
--   * calling a friend tells it: a greeting (three per friend and way, in
--     turn, decision 7), then the tip; told once (decision 8).  With none,
--     the friend says what they said before;
--   * the phone row gets the blue news mark while a tip is pending
--     (RivalPhone.info for Cap and Laser, ui/Pokegear.lua's phoneInfo for
--     Lyra), "Has a tip for you!" on the SELECT page; the mark carries
--     `tip`, so the dock's count leaves it out (decision 9);
--   * first-use marks (Tips.use) for the things nothing in the save records:
--     the DexNav opened, a summary's START, the map's Today, a cart station
--     tuned, a pocket sorted, SELECT on the battle menu, the egg-move tutor,
--     Kurt's Apricorns, a plot planted, the lot, the pen, the mint tea and
--     the stone clerk;
--   * with EXTRAS Off nothing is pending (a tip opened then waits);
--   * a save past many things (decision 10): the first load with this
--     feature tells every found tip silently.
--
-- save.gleamingTips = { seeded = true, seq = n, opened = { key = n },
--   told = { key = true }, used = { key = true }, turn = { "lyra:in" = n } }.
--
-- Lyra's contact is Polished's (5): her row's calleeKey is pointed at a
-- script of the cart's that tells her tip or, with none, runs Polished's
-- own callee script (Tips.lyraRow, after each fold of the book).
--
-- Mechanisms: a wrap of PhoneNames.reslot (Lyra's row), a script in
-- data.gen2Scripts with an op of the cart's, `map.entered`.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Tips"):gsub("Tips$", "")

local Tips = {}

Tips.KEY = "gleamingTips"
Tips.WHO = { "lyra", "cap", "laser" }
Tips.CONTACT = { lyra = 5, cap = 60, laser = 61 }
Tips.OP = "cart_tips"
Tips.LYRA_SCRIPT = "cart:tips:lyra:out"
-- The three's random calls (PR 2): cart:tips:<who>:in.
function Tips.callerScript(who) return "cart:tips:" .. who .. ":in" end
Tips.MARK_TEXT = "Has a tip for you!"

Tips.EVENT_KURT_HOME = 49    -- EVENT_CLEARED_SLOWPOKE_WELL (CatchRate.KURT_EVENT)
Tips.PHOTO = "cart_champion_photo"
Tips.MAP = {
  route34 = "ROUTE_34", goldenrod = "GOLDENROD_CITY", trial = "CART_TRIAL_ISLE",
  annex = "CART_TRIAL_ISLE_ANNEX", shamouti = "SHAMOUTI_ISLAND",
}

Tips.state = {}

local function lines() return require(ROOT .. "rivals.TipLines") end

-- ------------------------------------------------------------ the list

-- `e` is the env (Tips.envFor): each fact a function, so a test answers
-- only the ones it needs.
local function used(key) return function(e) return e.used(key) end end
local function badges(n) return function(e) return e.badges() >= n end end
local function house(n) return function(e) return e.house() and e.badges() >= (n or 0) end end
local function upgrade(key) return function(e) return e.upgrade(key) end end
local function visited(map) return function(e) return e.visited(map) end end
local function hofHouse(e) return e.hof() and e.house() end

Tips.LIST = {
  -- Lyra
  { key = "gift", who = "lyra", opens = function(e) return e.gear() end, found = function(e) return e.gift() end },
  { key = "dexnav", who = "lyra", opens = function(e) return e.pokedex() end, found = used("dexnav") },
  { key = "sumdex", who = "lyra", opens = function(e) return e.pokedex() end, found = used("sumdex") },
  { key = "today", who = "lyra", opens = function(e) return e.card("map") end, found = used("today") },
  { key = "radio", who = "lyra", opens = function(e) return e.card("radio") end, found = used("radio") },
  { key = "mallet", who = "lyra", opens = function(e) return e.badge("HIVE", 2) end,
    found = function(e) return e.mallet() end },
  { key = "eggtutor", who = "lyra", opens = visited(Tips.MAP.route34), found = used("eggtutor") },
  { key = "apricorn", who = "lyra", opens = function(e) return e.event(Tips.EVENT_KURT_HOME) end,
    found = used("apricorn") },
  { key = "catchrate", who = "lyra", opens = function(e) return e.event(Tips.EVENT_KURT_HOME) end,
    found = function(e) return e.option("catchRate") ~= "off" end },
  { key = "garden", who = "lyra", opens = house(), found = used("garden") },
  { key = "lot", who = "lyra", opens = function(e) return e.house() and e.boxed() end, found = used("lot") },
  { key = "pen", who = "lyra", opens = house(), found = used("pen") },
  { key = "daycare", who = "lyra", opens = house(3), found = upgrade("daycare") },
  { key = "chain", who = "lyra", opens = function(e) return e.navBooster() end,
    found = function(e) return e.chainBest() >= 5 end },
  { key = "photo", who = "lyra", opens = hofHouse, found = function(e) return e.photo() end },
  -- Cap
  { key = "effect", who = "cap", opens = badges(1), found = function(e) return e.option("effectiveness") == true end },
  { key = "sort", who = "cap", opens = badges(1), found = used("sort") },
  { key = "select", who = "cap", opens = function(e) return e.lastItem() end, found = used("select") },
  { key = "tea", who = "cap", opens = visited(Tips.MAP.goldenrod), found = used("tea") },
  { key = "stones", who = "cap", opens = visited(Tips.MAP.goldenrod), found = used("stones") },
  { key = "dummy", who = "cap", opens = house(3), found = upgrade("dummy") },
  { key = "tms", who = "cap", opens = house(4), found = upgrade("tms") },
  { key = "tutor", who = "cap", opens = house(4), found = upgrade("tutor") },
  { key = "shop", who = "cap", opens = house(6), found = upgrade("shop") },
  { key = "trainer", who = "cap", opens = hofHouse, found = upgrade("trainer") },
  -- Laser
  { key = "rematch", who = "laser", opens = badges(1), found = function(e) return e.option("rematch") == true end },
  { key = "hard", who = "laser", opens = badges(2),
    found = function(e) local d = e.option("difficulty") return d ~= nil and d ~= "normal" end },
  { key = "trial", who = "laser", opens = function(e) return e.hof() end, found = visited(Tips.MAP.trial) },
  { key = "arcade", who = "laser", opens = visited(Tips.MAP.trial), found = visited(Tips.MAP.annex) },
  { key = "orange", who = "laser", opens = visited(Tips.MAP.shamouti),
    found = function(e) return e.orangeBadges() > 0 end },
}
Tips.BY_KEY = {}
for i, t in ipairs(Tips.LIST) do
  t.index = i
  Tips.BY_KEY[t.key] = t
end

-- ------------------------------------------------------------ the record

function Tips.record(save)
  if type(save) ~= "table" then return { opened = {}, told = {}, used = {}, turn = {}, seq = 0 } end
  local rec = save[Tips.KEY]
  if type(rec) ~= "table" then
    rec = {}
    save[Tips.KEY] = rec
  end
  for _, k in ipairs({ "opened", "told", "used", "turn" }) do
    if type(rec[k]) ~= "table" then rec[k] = {} end
  end
  rec.seq = tonumber(rec.seq) or 0
  return rec
end

-- The first-use mark of `key` (a thing nothing else records).
function Tips.use(save, key)
  if type(save) ~= "table" or type(key) ~= "string" then return false end
  local rec = Tips.record(save)
  if rec.used[key] then return false end
  rec.used[key] = true
  return true
end

function Tips.used(save, key)
  local rec = type(save) == "table" and save[Tips.KEY]
  return type(rec) == "table" and type(rec.used) == "table" and rec.used[key] == true or false
end

local function ask(f, env)
  local ok, v = pcall(f, env)
  return ok and v and true or false
end

-- The record brought up to date with `env`: the first time, every found
-- tip is told silently (decision 10); the tips that opened since get their
-- place in the order; an open tip found is told.  Answers the record.
function Tips.update(save, env)
  local rec = Tips.record(save)
  if not rec.seeded then
    rec.seeded = true
    for _, t in ipairs(Tips.LIST) do
      if ask(t.found, env) then rec.told[t.key] = true end
    end
  end
  for _, t in ipairs(Tips.LIST) do
    if not rec.opened[t.key] and ask(t.opens, env) then
      rec.seq = rec.seq + 1
      rec.opened[t.key] = rec.seq
    end
    if rec.opened[t.key] and not rec.told[t.key] and ask(t.found, env) then rec.told[t.key] = true end
  end
  return rec
end

-- `who`'s next tip: open, not told, not found; the first opened.  nil with
-- EXTRAS Off.  Answers the tip's row.
function Tips.pending(save, who, env)
  if type(save) ~= "table" or (env.extras and not env.extras()) then return nil end
  local rec = Tips.update(save, env)
  local best
  for _, t in ipairs(Tips.LIST) do
    if t.who == who and rec.opened[t.key] and not rec.told[t.key] then
      if not best or rec.opened[t.key] < rec.opened[best.key] then best = t end
    end
  end
  return best
end

-- The greeting of `who` for `way` ("in": they call, "out": the player
-- calls), in turn.
function Tips.greeting(save, who, way)
  local list = lines().GREETINGS[who] and lines().GREETINGS[who][way]
  if not list or #list == 0 then return nil end
  local rec = Tips.record(save)
  local slot = who .. ":" .. way
  local n = (tonumber(rec.turn[slot]) or 0) % #list + 1
  rec.turn[slot] = n
  return list[n]
end

-- Tells `who`'s pending tip: the greeting's box, then the tip's boxes, in
-- the text engine's form; the tip is told.  Answers the text and the key,
-- or nil when nothing is pending.
function Tips.tell(save, who, way, env)
  local t = Tips.pending(save, who, env)
  if not t then return nil end
  local L = lines()
  local text = L.format(Tips.greeting(save, who, way) or "") .. "\f" .. L.format(L.TIPS[t.key])
  Tips.record(save).told[t.key] = true
  Tips.state.last = t.key
  return text, t.key
end

-- The phone row's mark while `who` has a tip.
function Tips.mark()
  return { kind = "news", text = Tips.MARK_TEXT, whole = true, tip = true }
end

-- `marks` with the tip's mark added when `who` has one.  Answers `marks`.
function Tips.addMark(marks, save, who, env)
  marks = marks or {}
  if Tips.pending(save, who, env) then marks[#marks + 1] = Tips.mark() end
  return marks
end

-- ------------------------------------------------------------ the game

-- Lyra's row's marks in the running `game` (ui/Pokegear.lua's phoneInfo).
function Tips.lyraMark(game, marks)
  if not (game and game.save) then return marks end
  return Tips.addMark(marks, game.save, "lyra", Tips.envFor(game))
end

local function has(set, name, position)
  if type(set) ~= "table" then return false end
  return set[name] == true or set[name .. "BADGE"] == true or set[position] == true
end

local function soft(name)
  local ok, m = pcall(require, ROOT .. name)
  return ok and type(m) == "table" and m or nil
end

-- The env of `game` (its save and world).
function Tips.envFor(game)
  local save = game and game.save or {}
  local world = game and game.world
  local e = {}
  function e.extras()
    if Tips.state.off then return false end
    local Rivals = soft("Rivals")
    if Rivals and Rivals.state and Rivals.state.off then return false end
    return require(ROOT .. "Options").extrasOn(save)
  end
  function e.used(key) return Tips.used(save, key) end
  function e.badges()
    local ok, Whiteout = pcall(require, ROOT .. "battle.Whiteout")
    return ok and Whiteout.badgeCount(save) or 0
  end
  function e.badge(name, position) return has((save.player or {}).badges, name, position) end
  function e.gear() return require(ROOT .. "Missions").started(save) and true or false end
  function e.pokedex() return save.pokedexReceived == true end
  function e.card(id)
    local ok, Pokegear = pcall(require, "src.ui.gen2.Pokegear")
    if not (ok and Pokegear.flags) then
      return type(save.pokegearFlags) == "table" and save.pokegearFlags[id] == true
    end
    local okF, flags = pcall(Pokegear.flags, { save = save })
    return okF and type(flags) == "table" and flags[id] == true or false
  end
  function e.gift() return type(save.gleamingGift) == "table" end
  function e.mallet() return require(ROOT .. "TreeMallet").has(save) end
  function e.visited(map) return require(ROOT .. "Visited").has(save, map) end
  function e.event(id)
    if not (world and world.events) then return false end
    local ok, on = pcall(function() return world.events:get(id) end)
    return ok and on and true or false
  end
  function e.house() return require(ROOT .. "House").owned(save) and true or false end
  function e.boxed()
    local Lot = soft("HouseLot")
    return Lot and #Lot.candidates(save) > 0 or false
  end
  function e.upgrade(key) return require(ROOT .. "HouseServices").has(save, key) end
  function e.hof() return require(ROOT .. "DailyObjects").hofEntered(save) and true or false end
  function e.navBooster()
    local U = require(ROOT .. "InfoUnlocks")
    return U.owned(save, U.NAV_BOOSTER)
  end
  function e.chainBest() return require(ROOT .. "DexNavChain").best(save) end
  function e.photo()
    local rec = type(save.gleamingHouse) == "table" and save.gleamingHouse
    local decor = rec and type(rec.decor) == "table" and rec.decor
    for _, p in ipairs(decor and type(decor.pieces) == "table" and decor.pieces or {}) do
      if type(p) == "table" and p.id == Tips.PHOTO then return true end
    end
    return false
  end
  function e.option(key) return require(ROOT .. "Options").get(save, key) end
  function e.lastItem() return type(save.gleamingLastItem) == "string" end
  function e.orangeBadges()
    local O = soft("OrangeGyms")
    local ok, n = pcall(function() return O and O.badgeCount(save) or 0 end)
    return ok and n or 0
  end
  return e
end

-- The running game's env (Tips.state.game, set by apply).
function Tips.env() return Tips.envFor(Tips.state.game) end

-- For the other modules' one-line marks: the running game's save.
function Tips.useNow(key)
  local game = Tips.state.game
  return Tips.use(game and game.save, key)
end

-- Lyra's row (Phone.CONTACTS[5]): its callee and caller scripts are the
-- cart's, which run Polished's own (kept in Tips.state.lyraCallee and
-- lyraCaller) when she has no tip.  Her callerTime stays Polished's: the
-- draw takes her only through Tips.addCallers.
function Tips.lyraRow(contacts)
  local row = type(contacts) == "table" and contacts[Tips.CONTACT.lyra]
  if type(row) ~= "table" then return false end
  if row.calleeKey ~= Tips.LYRA_SCRIPT then
    Tips.state.lyraCallee = row.calleeKey
    row.calleeKey = Tips.LYRA_SCRIPT
  end
  local caller = Tips.callerScript("lyra")
  if row.callerKey ~= caller then
    Tips.state.lyraCaller = row.callerKey
    row.callerKey = caller
  end
  return true
end

-- The engine's random draw (Phone.availableCallers, wrapped): the three
-- added while they have a tip, their number in the book, off this map.
-- EXTRAS Off leaves them out (Tips.pending).  The draw, the countdown, the
-- coin flip and the signal stay the engine's.  Answers `callers`.
function Tips.addCallers(callers, save, ctx, phone, env)
  callers = callers or {}
  if type(save) ~= "table" or not phone then return callers end
  for _, who in ipairs(Tips.WHO) do
    local id = Tips.CONTACT[who]
    local listed = false
    for _, c in ipairs(callers) do if c == id then listed = true end end
    local contact = phone.CONTACTS and phone.CONTACTS[id]
    if not listed and contact and phone.hasContact(save, id) and Tips.pending(save, who, env)
        and not (phone.onSameMap and phone.onSameMap(contact, ctx or {})) then
      callers[#callers + 1] = id
    end
  end
  return callers
end

-- The text a friend says when the player calls and they have a tip, or nil.
function Tips.callOut(game, who)
  if not (game and game.save) then return nil end
  return Tips.tell(game.save, who, "out", Tips.envFor(game))
end

local function show(vm, game, text)
  local name = require(ROOT .. "HouseVisitors").playerName(game.save)
  vm:showRaw((text:gsub("{PLAYER}", function() return name end)))
end
Tips.show = show

function Tips.apply(mod, link, Log)
  Tips.state.game = mod.game
  local Phone = require("src.core.gen2.Phone")
  local PhoneNames = require(ROOT .. "PhoneNames")
  if not Tips.state.reslotWrapped then
    Tips.state.reslotWrapped = true
    local reslot = PhoneNames.reslot
    PhoneNames.reslot = function(P, data)
      local n = reslot(P, data)
      Tips.lyraRow(P.CONTACTS)
      return n
    end
  end
  Tips.lyraRow(Phone.CONTACTS)
  local available = Patch.original(Phone, "availableCallers")
  Patch.wrap(Phone, "availableCallers", function(save, ctx, ...)
    local out = available(save, ctx, ...)
    local ok, more = pcall(Tips.addCallers, out, save, ctx, Phone, Tips.env())
    return ok and more or out
  end)
  local data = mod.game and mod.game.data
  if data and data.gen2Scripts then
    data.gen2Scripts[Tips.LYRA_SCRIPT] = { { op = Tips.OP, who = "lyra" }, { op = "end" } }
    for _, who in ipairs(Tips.WHO) do
      data.gen2Scripts[Tips.callerScript(who)] = { { op = Tips.OP, who = who, incoming = true }, { op = "end" } }
    end
  end
  mod.events:on("map.entered", function()
    local g = mod.game
    Tips.state.game = g
    if g and g.save then pcall(Tips.update, g.save, Tips.envFor(g)) end
  end)
  if link and link.OWN then
    link.OWN[Tips.OP] = function(nextFn, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save and cmd) then return nil end
      -- A first-use mark from a script (the stone clerk's).
      if cmd.use then
        Tips.use(g.save, cmd.use)
        return nil
      end
      local text
      if cmd.incoming then
        text = Tips.tell(g.save, cmd.who, "in", Tips.envFor(g))
      else
        text = Tips.callOut(g, cmd.who)
      end
      if text then
        show(vm, g, text)
        return nil
      end
      -- No tip (it went between the draw and the ring): the usual line,
      -- Polished's own script for Lyra, the idle line for Cap and Laser.
      if cmd.who == "lyra" then
        local own = cmd.incoming and Tips.state.lyraCaller or Tips.state.lyraCallee
        if own and nextFn then return nextFn(ctx, "scall", {}, { op = "scall", script = own }) end
        return nil
      end
      local line = require(ROOT .. "RivalPhone").answer(cmd.who, nil)
      if line then show(vm, g, line) end
      return nil
    end
  end
  if Log then
    Log.say("tips: %d tips for Lyra, Cap and Laser; Lyra's callee %s", #Tips.LIST, tostring(Tips.state.lyraCallee))
  end
  return true
end

return Tips
