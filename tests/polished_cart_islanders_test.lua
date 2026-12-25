-- The Orange Islands' talks, the trainer card's ORANGE page and the
-- leaders' rematches (phase 15, PR 4: cart/runtime/OrangeTalk.lua,
-- cart/runtime/ui/OrangeCard.lua, cart/runtime/OrangeGyms.lua).  With
-- POKEPORT_POLISHED_CACHE set, also against Polished's maps, texts and
-- collision.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys

local OrangeGyms = require("cart.runtime.OrangeGyms")
local OrangeTalk = require("cart.runtime.OrangeTalk")
local OrangeCard = require("cart.runtime.ui.OrangeCard")
local Daily = require("cart.runtime.Daily")
local D = OrangeGyms.data()
local I = OrangeTalk.data()

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the lines

eq(#I.people, 14, "fourteen islanders")
local todoObjects = {}
for _, t in ipairs(I.todo) do todoObjects[t.map .. ":" .. t.object] = true end
local n = 0
for _ in pairs(todoObjects) do n = n + 1 end
eq(n, 11, "the TODO lines of eleven people and things (villa 5, Warm Beach 2, Ivy's 2, Cy and Vi)")
for _, t in ipairs(I.todo) do
  local errs = OrangeGyms.lineErrors(t.text)
  eq(#errs, 0, ("%s: 18 glyphs (%s)"):format(t.who, errs[1] or ""))
  ok(not t.text:find("TODO", 1, true), t.who .. ": no TODO left")
end
for _, p in ipairs(I.people) do
  if p.text then
    local errs = OrangeGyms.lineErrors(p.text)
    eq(#errs, 0, ("%s: 18 glyphs (%s)"):format(p.key, errs[1] or ""))
  end
end
for what, line in pairs(I.guide) do
  local errs = OrangeGyms.lineErrors(line)
  eq(#errs, 0, ("the guide's %s: 18 glyphs (%s)"):format(what, errs[1] or ""))
end
for _, g in ipairs(D.gyms) do
  for _, what in ipairs({ "rematch", "rematchWin", "tomorrow" }) do
    ok(g.lines[what], g.key .. ": a " .. what .. " line")
  end
end

-- ------------------------------------------------------------ the guide

local function has(save, key) return OrangeGyms.hasBadge(save, key) end
local save = {}
local function list(t) return table.concat(t, ",") end
eq(list(OrangeTalk.guideFor(save, D.gyms, has)), "start,rudy,luana,danny,cissy", "no badge: all four")
OrangeGyms.badges(save).luana = true
eq(list(OrangeTalk.guideFor(save, D.gyms, has)), "more,rudy,danny,cissy", "Luana first: the other three")
OrangeGyms.badges(save).danny = true
eq(list(OrangeTalk.guideFor(save, D.gyms, has)), "more,rudy,cissy", "any order: the missing ones")
OrangeGyms.badges(save).rudy = true
OrangeGyms.badges(save).cissy = true
eq(list(OrangeTalk.guideFor(save, D.gyms, has)), "done", "all four: done")
for what, line in pairs(I.guide) do
  ok(not line:find("[Nn]ext") and not line:find("last,"), "the guide's " .. what .. " names no order")
end

-- ------------------------------------------------------------ the install

local maps = {}
for _, p in ipairs(I.people) do maps[p.map] = maps[p.map] or { objects = {} } end
local scripts, text = {}, {}
local added = OrangeTalk.install(maps, scripts, text, {}, OrangeGyms)
eq(added, 14, "fourteen objects")
eq(OrangeTalk.install(maps, scripts, text, {}, OrangeGyms), 0, "once")
eq(scripts[OrangeTalk.key("guide")][1].op, OrangeGyms.OP, "the guide's scene")
eq(scripts[OrangeTalk.key("guide")][1].what, "guide", "the guide's what")
eq(scripts[OrangeTalk.key("oranges")][1].op, "jumptextfaceplayer", "an islander's line")
ok(text[OrangeTalk.key("oranges")]:find("Valencia", 1, true), "the oranges' line")
ok(text[PLACE["DarachMornDayText"]]:find("Darach", 1, true), "Darach's TODO replaced")
ok(text[PLACE["GenericTrainerSightseersCyandvi1.SeenText"]]:find("^Cy:"), "Cy's seen line")
ok(text[OrangeTalk.key("guide:done")], "the guide's lines")

local ops = {}
local which = OrangeTalk.guideScene(function(op, row) ops[#ops + 1] = op .. ":" .. tostring(row.text) end,
  { gleamingOrangeBadges = { rudy = true } }, D.gyms, has)
eq(list(which), "more,luana,danny,cissy", "the guide names the three missing")
eq(ops[2], "showtext:" .. OrangeTalk.key("guide:more"), "her opening line")
eq(ops[3], "showtext:" .. OrangeTalk.key("guide:luana"), "then Luana's")
eq(#ops, 5, "one line for each missing gym")

-- ------------------------------------------------------------ the rematches

local rudy = OrangeGyms.gym("rudy")
local rows = OrangeGyms.rematchParty(rudy.leader.party)
eq(#rows, #rudy.leader.party, "the rematch keeps the team")
eq(rows[1].level, 73, "from 73")
eq(rows[#rows].level, 75, "to 75, the ace")
for i, row in ipairs(rows) do
  ok(row.level >= 73 and row.level <= 75, "within 73-75")
  eq(row.species, rudy.leader.party[i].species, "the same mon")
  eq(row.item, rudy.leader.party[i].item, "the same item")
  eq(row.form, rudy.leader.party[i].form, "the same form")
  eq(table.concat(row.moves, ","), table.concat(rudy.leader.party[i].moves, ","), "the same moves")
  if i > 1 then ok(row.level >= rows[i - 1].level, "rising") end
end

local trainers = { classes = { BROCK = { index = 1 }, KUKUI = { index = 2, pic = "k.png" },
  VALERIE = { index = 3 }, MARLON = { index = 4 }, CANDELA = { index = 5 } }, palettes = {} }
OrangeGyms.prepare(trainers)
eq(#trainers.classes.ORANGE_RUDY.trainers, 2, "a second member: the rematch")
eq(trainers.classes.ORANGE_RUDY.trainers[2].party[1].level, 73, "at 73")

local function scene(gym, s)
  local list2 = {}
  local env = { save = s, text = {}, aborted = function() return false end, setEvent = function() end,
    classIndex = function() return 0xEA end, machine = function() return 72 end }
  local r = OrangeGyms.leaderScene(gym, function(op, row)
    list2[#list2 + 1] = op .. (op == "loadtrainer" and (":" .. row.member) or "")
  end, env)
  return r, table.concat(list2, ",")
end
local s = { gleamingOrangeBadges = { rudy = true } }
local r, list3 = scene(rudy, s)
eq(r, "after", "the badge and no Red: his line after")
local events = { get = function(_, n2) return n2 == OrangeGyms.EVENT_BEAT_RED end }
ok(OrangeGyms.noteRed(s, events), "Red beaten is noted")
ok(OrangeGyms.noteRed(s, { get = function() return false end }), "and stays when the event is cleared")
r, list3 = scene(rudy, s)
eq(r, "rematch", "Red beaten: the rematch")
ok(list3:find("loadtrainer:2", 1, true) and not list3:find("verbosegivetmhm", 1, true)
  and not list3:find("playsound", 1, true), "member 2, no TM, no badge jingle (" .. list3 .. ")")
r = scene(rudy, s)
eq(r, "tomorrow", "once a day")
ok(OrangeGyms.foughtToday(s, "rudy"), "the day's mark")
-- The daily reset clears it (Daily.apply's wrapper, over a stand-in engine).
package.loaded["src.core.gen2.Apricorns"] = { dailyReset = function() return true end,
  tryResetFruitTrees = function() end }
Daily.apply({}, { data = function() return { engineFlagOrder = { "ENGINE_KURT_MAKING_BALLS" } } end })
require("src.core.gen2.Apricorns").dailyReset(s, nil)
ok(not OrangeGyms.foughtToday(s, "rudy"), "the daily reset clears it")
r = scene(rudy, s)
eq(r, "rematch", "and the next day he fights again")

-- ------------------------------------------------------------ the card

for _, g in ipairs(D.gyms) do
  local art = OrangeCard.ART[g.key]
  ok(art and #OrangeCard.artErrors(art) == 0, g.key .. ": a 16x16 badge")
  ok(OrangeCard.COLORS[g.key] and #OrangeCard.COLORS[g.key] == 3, g.key .. ": three colours")
  ok(g.leader.face, g.key .. ": where the face is")
end

-- ------------------------------------------------------------ the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/maps.lua")
if f then
  f:close()
  local M = dofile(root .. "/data/generated/maps.lua")
  local T = dofile(root .. "/data/generated/tilesets.lua")
  local TX = dofile(root .. "/data/generated/text.lua")
  local S = dofile(root .. "/data/generated/scripts.lua")
  local Map = require("src.world.gen2.Map")
  -- The TODO keys still read TODO and still belong to their object.
  for _, t in ipairs(I.todo) do
    local raw = TX[t.key]
    raw = type(raw) == "table" and (raw.text or raw[1]) or raw
    ok(type(raw) == "string" and raw:find("TODO", 1, true), t.who .. ": Polished's line is TODO (" .. t.key .. ")")
    local o = M[t.map] and M[t.map].objects[t.object]
    local found
    if o then
      if t.field == "command" then found = o.command and o.command.text == t.key
      elseif t.field == "script" then
        for _, row in ipairs(S[o.scriptKey] or {}) do if row.text == t.key then found = true end end
      else found = o.trainer and o.trainer[t.field] == t.key end
    end
    ok(found, ("%s: the key is %s's object %d"):format(t.who, t.map, t.object))
  end
  -- Every islander on a floor cell, off the warps and the cells in front of
  -- them, no two on a cell, none on a ROM person.
  for _, p in ipairs(I.people) do
    local def = M[p.map]
    ok(def ~= nil, p.key .. ": " .. p.map .. " is Polished's")
    if def then
      local ts = T[def.tileset]
      ok(Map.defIsWalkableCell(def, ts, p.at[1], p.at[2]), ("%s: a floor cell (%d,%d)"):format(p.key, p.at[1], p.at[2]))
      for _, w in ipairs(def.warps or {}) do
        local dx, dy = math.abs(w.x - p.at[1]), math.abs(w.y - p.at[2])
        ok(dx + dy > 1, ("%s: off the door (%d,%d)"):format(p.key, w.x, w.y))
      end
      for _, o in ipairs(def.objects or {}) do
        ok(not (o.x == p.at[1] and o.y == p.at[2]), p.key .. ": not on a ROM person")
      end
      for _, q in ipairs(I.people) do
        if q ~= p and q.map == p.map then
          ok(not (q.at[1] == p.at[1] and q.at[2] == p.at[2]), p.key .. ": one a cell")
        end
      end
    end
  end
else
  print("(no POKEPORT_POLISHED_CACHE: the ROM's data is not checked)")
end

print(("polished_cart_islanders_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
