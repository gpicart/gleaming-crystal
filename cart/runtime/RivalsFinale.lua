-- Cap and Laser's finale (docs/dev/phase28-plan.md).
--
-- Not in Polished Crystal 3.2.3: Cap and Laser are gpicart's characters
--.  After the player has beaten Red and won both rivals' last
-- story battles (Cap's in Vermilion, Laser's in Lavender):
--
--   * the calendar (gpicart, 2026-12-04: one day, not six): the first
--     day this holds is the finale's start; the day after, both have
--     beaten Red.  The marks are kept in save.gleamingFinale (`start`,
--     `beat`, then `invited`) with the day each was set;
--   * GLEAMING NEWS carries "Mt.Silver summit: / CAP&LASER beat RED" for
--     three days after the mark;
--   * the invitation: from that day both stand in the house's room,
--     whoever the day's visitor was (the visitor's cell and the cell
--     right of it, which phase 25's decorating no longer takes), and say
--     Scenes.invitation: that they beat Red, and the summit.  No battle
--     that day; the guest book counts a visit for each;
--   * the invitation by phone: a day later, if the player has not come
--     home, Cap calls with it (RivalPhone.lua, Calls.cap.invite); with no
--     house he calls on the first day.  Whichever comes first invites;
--   * the summit: from then on the two wait in Red's room (Mt. Silver's
--     top floor), either side of the way to Red's cell.  Talking to either
--     plays the two fights in a row: the first one's intro, his fight, the
--     second one's heal question (YES heals the party as a Center does),
--     his fight.  Both can be lost (BATTLETYPE_CANLOSE): no white-out, the
--     party healed, the two stay and it can be tried again at once.  Who
--     goes second alternates (Laser the first time).  The teams are their
--     last story parties, every level raised by the same amount so the
--     highest equals the higher of Red's highest and the player's highest;
--   * after the first win: the closing lines, a decoration not owned yet
--     from each (as a visitor's first-win prize), a Gold Bottle Cap (phase
--     30) and 10 BP; RECORDS 2's
--     SUMMIT mark, with a star if the two were ever won after answering NO;
--     Lavender's scene (Rivals.lua's scenes kind, ScenesPlaces.lavender);
--   * the rematch: seven days after the last win they wait at the summit
--     again (the AGENDA's week part: "Summit: Cap&Laser"), the same two
--     fights, 5 BP;
--   * their house visits after the finale have new ask lines.
--
-- All of it follows EXTRAS.  Mechanisms: DailyObjects (the summit's and
-- the room's two objects), a one-command script, the VM's loadtrainer +
-- startbattle with VAR_BATTLETYPE, HouseVisitors' trainer.party raise,
-- Rivals.playLines for the turns, the news station's info.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.RivalsFinale"):gsub("RivalsFinale$", "")

local Finale = {}

Finale.KEY = "gleamingFinale"
Finale.MAP = "SILVER_CAVE_ROOM_3"
-- Red stands at (10, 6); the way in comes up column 9 to row 8.
Finale.SUMMIT = {
  cap = { 7, 7, "right" },
  laser = { 12, 7, "left" },
}
-- How near the player must be (columns, rows) to either of the two before
-- the summit starts (Finale.stepStart).
Finale.SIGHT = { 5, 2 }
-- The house's room: the visitor's cell (HouseVisitors.CELL) and the next.
Finale.ROOM = {
  cap = { 8, 4, "down" },
  laser = { 9, 4, "down" },
}
Finale.DAYS = 1 -- from the start to the day both have beaten Red
Finale.CALL_DAYS = 1 -- from that day to the invitation by phone
Finale.WEEK = 7
Finale.WRAP = 140 -- BugContest.DAY_WRAP: the day counter folds every 20 weeks
Finale.NEWS_DAYS = 3
Finale.BP_FIRST = 10
Finale.BP_WEEK = 5
Finale.OP = "cart_finale"
Finale.SCRIPT = "cart:finale:summit"
Finale.ROOM_SCRIPT = "cart:finale:invitation"
Finale.TAG = "finale"
Finale.TEXT_WIN = "cart:finale:win"
Finale.TEXT_LOSS = "cart:finale:loss"
Finale.VAR_BATTLETYPE, Finale.BATTLETYPE_CANLOSE = 0x03, 1

Finale.NAMES = { cap = "CAP", laser = "LASER" }

Finale.TEXT = {
  bp = "{PLAYER} got\n%d BP!",
  item = "{PLAYER} received\n%s!",
  agenda = "Cap & Laser wait",
  newsTop = "Mt.Silver summit:",
  news = "CAP&LASER beat RED",
}

-- Their visit lines after the finale (the new battle they started).
Finale.ASK_AFTER = {
  cap = "We finished it!\nSo we started a\vnew one.\fWarm me up for\nit? Match!",
  laser = "Cap says he's\nwinning the new\vone.\fHe isn't. I need\npractice. Battle?",
}

local function other(who) return who == "cap" and "laser" or "cap" end
Finale.other = other

local function scenes() return require(ROOT .. "rivals.Scenes") end

-- ------------------------------------------------------------ the record

-- Whether the finale's calendar has started on this save (the GUIDE's mark).
function Finale.begun(save)
  return type(save) == "table" and type(save[Finale.KEY]) == "table" and save[Finale.KEY].start ~= nil or false
end

function Finale.record(save)
  if type(save) ~= "table" then return {} end
  if type(save[Finale.KEY]) ~= "table" then save[Finale.KEY] = {} end
  return save[Finale.KEY]
end

-- Days from `a` to `b` on the folded counter.
function Finale.since(a, b) return ((b or 0) - (a or 0)) % Finale.WRAP end

-- The calendar moved on to `day`; `ready`: Red beaten and both last story
-- battles won.  Answers the record.  `beat` is set once (the day counter
-- folds); a record of the six-day calendar gets it on its next update.
function Finale.update(save, day, _trainerId, ready)
  local rec = Finale.record(save)
  if not ready then return rec end
  if rec.start == nil then rec.start = day end
  if rec.beat == nil and (rec.first or rec.second or Finale.since(rec.start, day) >= Finale.DAYS) then
    rec.beat = day
  end
  return rec
end

-- Have the two beaten Red by `day`?  Brings the record up to that day as
-- Finale.now does, with the readiness read from the save.
function Finale.climbed(save, day, trainerId)
  return Finale.update(save, day, trainerId, Finale.readyIn(save)).beat ~= nil
end

-- "none", "climbing" (started, nobody up yet), "beaten" (both have beaten
-- Red, the invitation waits), "invited" (waiting at the summit), "won".
function Finale.stage(rec)
  if type(rec) ~= "table" or rec.start == nil then return "none" end
  if rec.won then return "won" end
  if rec.invited then return "invited" end
  if rec.beat ~= nil then return "beaten" end
  return "climbing"
end

-- The invitation by phone on `day`: its stamp, or nil.  A day after the
-- two came to the house; at once when there is no house to come to.
function Finale.callStamp(rec, day, hasHouse)
  if Finale.stage(rec) ~= "beaten" then return nil end
  if hasHouse and Finale.since(rec.beat, day) < Finale.CALL_DAYS then return nil end
  return "invite:" .. tostring(rec.beat)
end

-- The invitation given (in the room or by phone) on `day`.
function Finale.invite(rec, day)
  rec.invited = day
  return rec
end

-- At the summit on `day`: from the invitation until the first win, then a
-- week after each win.
function Finale.atSummit(rec, day)
  local stage = Finale.stage(rec)
  if stage == "invited" then return true end
  if stage == "won" then return Finale.since(rec.lastWin or rec.wonDay or day, day) >= Finale.WEEK end
  return false
end

-- Who goes second this time: Laser the first time, then in turn.
function Finale.secondOf(rec) return rec.secondNext or "laser" end

-- The levels' top: the higher of Red's highest and the player's highest.
function Finale.top(redTop, playerTop)
  return math.max(tonumber(redTop) or 0, tonumber(playerTop) or 0)
end

-- A summit line: Scenes.summit's row for `who:moment`.
function Finale.summitLine(who, moment)
  for _, row in ipairs(scenes().summit) do
    if row[1] == who .. ":" .. moment then return row[2] end
  end
end

-- The summit's closing lines: its rows with no moment.
function Finale.closing()
  local out = {}
  for _, row in ipairs(scenes().summit) do
    if not row[1]:find(":", 1, true) then out[#out + 1] = row end
  end
  return out
end

-- The ask line of `who`'s house visit, or nil to keep HouseVisitors' own:
-- the new lines after the finale.
function Finale.askLine(save, who)
  if who ~= "cap" and who ~= "laser" then return nil end
  if Finale.record(save).won then return Finale.ASK_AFTER[who] end
  return nil
end

-- The news rows: { { top, bottom } } for the three days after the mark.
function Finale.newsRows(rec, day)
  if rec.beat ~= nil and Finale.since(rec.beat, day) < Finale.NEWS_DAYS then
    return { { Finale.TEXT.newsTop, Finale.TEXT.news } }
  end
  return {}
end

-- The win recorded: answers whether it was the first.
function Finale.won(rec, day, answeredNo)
  local first = not rec.won
  rec.won = true
  rec.wonDay = rec.wonDay or day
  rec.lastWin = day
  rec.wins = (tonumber(rec.wins) or 0) + 1
  if answeredNo then rec.wonNo = true end
  rec.secondNext = other(Finale.secondOf(rec))
  return first
end

-- ------------------------------------------------------------ the running game

function Finale.ready(game) return Finale.readyIn(game and game.save) end

-- Red beaten and both last story battles won, read from the save.
function Finale.readyIn(save)
  if not (type(save) == "table" and save.gleamingRedBeaten) then return false end
  local Rivals = require(ROOT .. "Rivals")
  for _, key in ipairs({ "cap", "laser" }) do
    local r = Rivals.byKey(key)
    if not (r and Rivals.won(save, r, #r.battles)) then return false end
  end
  return true
end

local function on(game)
  local Options = require(ROOT .. "Options")
  local Rivals = require(ROOT .. "Rivals")
  return not Rivals.state.off and Options.extrasOn(game and game.save)
end
Finale.on = on

-- The record brought up to today.
function Finale.now(game)
  local DailyObjects = require(ROOT .. "DailyObjects")
  local save = game and game.save
  return Finale.update(save, DailyObjects.today(), DailyObjects.trainerId(save), Finale.ready(game)),
    DailyObjects.today()
end

local function rivalSprite(who) return require(ROOT .. "Rivals").byKey(who).sprite end

local function objectsFor(game, cells, script, tagPrefix)
  local DailyObjects = require(ROOT .. "DailyObjects")
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local out = {}
  for _, who in ipairs({ "cap", "laser" }) do
    local c = cells[who]
    local o = DailyObjects.object({ x = c[1], y = c[2], sprite = rivalSprite(who),
      movement = "STANDING_" .. c[3]:upper(), scriptKey = script, tag = tagPrefix .. who }, sprites)
    local Rivals = require(ROOT .. "Rivals")
    local r = Rivals.byKey(who)
    o.palette = r.spritePalette or o.palette
    o.paletteId = Rivals.PAL_OW[r.spritePalette] or o.paletteId
    out[#out + 1] = o
  end
  return out
end

-- The summit's two, while they wait.
function Finale.summitObjects(world, mapId)
  if mapId ~= Finale.MAP then return nil end
  local game = world and world.game
  if not (game and on(game)) then return nil end
  local rec, day = Finale.now(game)
  if not Finale.atSummit(rec, day) then return nil end
  return objectsFor(game, Finale.SUMMIT, Finale.SCRIPT, Finale.TAG .. ":summit:")
end

-- The two in the room on the invitation's day (HouseVisitors asks).
function Finale.roomObjects(game)
  return objectsFor(game, Finale.ROOM, Finale.ROOM_SCRIPT, Finale.TAG .. ":room:")
end

-- Whether the two wait in the room with the invitation, whoever the
-- day's visitor is.
function Finale.invites(game)
  if not on(game) then return false end
  return Finale.stage((Finale.now(game))) == "beaten"
end

-- The invitation by phone now: its stamp, or nil.
function Finale.calls(game)
  if not (game and game.save and on(game)) then return nil end
  local rec, day = Finale.now(game)
  local H = require(ROOT .. "House")
  return Finale.callStamp(rec, day, H.owned(game.save) and H.on(game.save) and true or false)
end

-- Whether `key` is kept out of the visitors' pool (waiting at the summit).
function Finale.away(game, key)
  if key ~= "cap" and key ~= "laser" then return false end
  if not on(game) then return false end
  return Finale.stage(Finale.now(game)) == "invited"
end

-- The actors on the current map: { { who, obj, facing } } by their tags.
function Finale.actors(world, prefix, cells)
  local out = {}
  local def = world and world.map and world.map.def
  for _, who in ipairs({ "cap", "laser" }) do
    for i, obj in ipairs(def and def.objects or {}) do
      if obj.cartDaily == prefix .. who then
        out[#out + 1] = { who = who, obj = obj.index or i, facing = cells[who][3], leave = {} }
      end
    end
  end
  return out
end

function Finale.agendaRows(game)
  if not (game and game.save and on(game)) then return {} end
  local rec, day = Finale.now(game)
  if Finale.atSummit(rec, day) then
    return { { icon = "mountain", title = "Mt. Silver", detail = Finale.TEXT.agenda, map = Finale.MAP } }
  end
  return {}
end

-- ------------------------------------------------------------ the scenes

local function sayFn(vm, save)
  local Visitors = require(ROOT .. "HouseVisitors")
  return function(text) vm:showRaw((text:gsub("{PLAYER}", Visitors.playerName(save)))) end
end

-- The invitation.  `env`: game, vm, run, freeFor, movements, aborted.
function Finale.invitation(env)
  local game, vm, run = env.game, env.vm, env.run
  local world = game.world
  local save = game.save
  local rec = Finale.record(save)
  local Rivals = require(ROOT .. "Rivals")
  local actors = Finale.actors(world, Finale.TAG .. ":room:", Finale.ROOM)
  if #actors < 2 then return "gone" end
  local done = Rivals.playLines(scenes().invitation, actors, { notice = 1, moveKey = Finale.ROOM_SCRIPT },
    run, world, { say = sayFn(vm, save), freeFor = env.freeFor, movements = env.movements, aborted = env.aborted })
  if not done then return "aborted" end
  local DailyObjects = require(ROOT .. "DailyObjects")
  Finale.invite(rec, DailyObjects.today())
  local Visitors = require(ROOT .. "HouseVisitors")
  local v = DailyObjects.daily(save).visitor
  if type(v) == "table" then v.done = true end
  Visitors.done(save, "cap", "visit")
  Visitors.done(save, "laser", "visit")
  return "invited"
end

-- One summit fight: answers "won", "lost" or "aborted".
local function fight(env, who)
  local Rivals = require(ROOT .. "Rivals")
  local Visitors = require(ROOT .. "HouseVisitors")
  local run, vm = env.run, env.vm
  local r = Rivals.byKey(who)
  local n = #r.battles
  env.classItems(r, r.battles[n].items)
  env.setLines(Finale.summitLine(who, "win"), Visitors.LINES[who].loss)
  Visitors.state.fight = { top = env.top() }
  -- Their summit song in place of their usual battle theme (gpicart,
  -- 2026-11-25: a champion theme each, Region's playBattleMusic reads it).
  local Region = require(ROOT .. "Region")
  Region.nextBattleSong = r.music and r.music.summit
  run("winlosstext", { winText = Finale.TEXT_WIN, lossText = Finale.TEXT_LOSS,
    args = { Finale.TEXT_WIN, Finale.TEXT_LOSS } })
  run("loadtrainer", { class = r.index, member = n, args = { r.index, n } })
  run("loadvar", { args = { Finale.VAR_BATTLETYPE, Finale.BATTLETYPE_CANLOSE } })
  run("startbattle", {})
  Visitors.state.fight = nil
  Region.nextBattleSong = nil
  if vm.aborted then return "aborted" end
  local lost = vm.battleOutcome == "lose"
  run(lost and "reloadmap" or "reloadmapafterbattle", {})
  if vm.aborted then return "aborted" end
  if lost then env.heal() end
  return lost and "lost" or "won"
end
Finale.fight = fight

-- The summit.  `env`: game, vm, run, freeFor, movements, aborted, yesNo,
-- heal, top, classItems, setLines, firstWin(key), day.
function Finale.summit(env)
  local game, vm, run = env.game, env.vm, env.run
  local save = game.save
  local rec = Finale.record(save)
  local Rivals = require(ROOT .. "Rivals")
  local say = sayFn(vm, save)
  local second = Finale.secondOf(rec)
  local first = other(second)
  local lineEnv = { say = say, freeFor = env.freeFor, movements = env.movements, aborted = env.aborted }
  local function speak(who, text)
    local actors = Finale.actors(game.world, Finale.TAG .. ":summit:", Finale.SUMMIT)
    return Rivals.playLines({ { who, text } }, actors, { noticed = true, stay = true }, run, game.world, lineEnv)
  end
  if not speak(first, Finale.summitLine(first, "first")) then return "aborted" end
  run("closetext", {})
  local result = fight(env, first)
  if result ~= "won" then return result end
  run("opentext", {})
  local ask = Finale.summitLine(second, "second")
  local actors = Finale.actors(game.world, Finale.TAG .. ":summit:", Finale.SUMMIT)
  -- The question: the last box of his line holds the YES/NO.
  local before, question = ask:match("^(.*)\f([^\f]*)$")
  if before then
    if not Rivals.playLines({ { second, before } }, actors, { noticed = true, stay = true }, run, game.world, lineEnv) then
      return "aborted"
    end
  else
    question = ask
  end
  local tab = require(ROOT .. "ui.SpeakerTab")
  local yes = tab.as(Rivals.speaker(second), env.yesNo,
    (question:gsub("{PLAYER}", require(ROOT .. "HouseVisitors").playerName(save))))
  if yes then env.heal() end
  tab.as(Rivals.speaker(second), say, Finale.summitLine(second, yes and "yes" or "no"))
  run("closetext", {})
  result = fight(env, second)
  if result ~= "won" then return result end
  run("opentext", {})
  local firstWin = Finale.won(rec, env.day, not yes)
  actors = Finale.actors(game.world, Finale.TAG .. ":summit:", Finale.SUMMIT)
  if firstWin then
    if not Rivals.playLines(Finale.closing(), actors, { noticed = true, stay = true }, run, game.world, lineEnv) then
      return "aborted"
    end
    env.firstWin("cap")
    env.firstWin("laser")
    -- A Gold Bottle Cap (GoldCap.lua) with the first win.
    if env.giveItem then say(Finale.TEXT.item:format((env.giveItem("GOLD_BOTTLE_CAP", 1)))) end
  end
  local bp = firstWin and Finale.BP_FIRST or Finale.BP_WEEK
  save.cartBattlePoints = math.min(65535, (tonumber(save.cartBattlePoints) or 0) + bp)
  say(Finale.TEXT.bp:format(bp))
  run("closetext", {})
  for _, a in ipairs(actors) do run("disappear", { object = a.obj, args = { a.obj } }) end
  return firstWin and "won" or "rematch"
end

-- ------------------------------------------------------------ the wiring

Finale.state = {}

-- The summit starts on the player's first step in Red's room with one of
-- the two in sight (Finale.SIGHT), while they wait (gpicart's playtest, 2026-11-17: a
-- rematch should not be walked past):
-- the one who speaks first notices the player and the summit plays.  Once
-- each time the player comes into the room, so a loss does not start it
-- again at once.
function Finale.stepStart(world)
  if not (world and world.map and world.map.id == Finale.MAP) then return false end
  local game = world.game
  if not (game and on(game)) then return false end
  local rec, day = Finale.now(game)
  if not Finale.atSummit(rec, day) then return false end
  local StepEvents = require(ROOT .. "StepEvents")
  if StepEvents.fired("summit") then return false end
  -- Only once one of the two is in sight (gpicart's playtest, 2026-12-07:
  -- the summit started on the stairs' first step, the two twenty rows north
  -- and out of sight).  Finale.SIGHT, not the screen's four rows: the 3D
  -- camera at its closest shows them only at its top edge from four rows
  -- off, so the way up column 9 starts it from the top of the stairs.
  local player = world.player
  local me = player and { player.cellX, player.cellY }
  if not me then return false end
  local seen = false
  for _, c in pairs(Finale.SUMMIT) do
    if math.abs(c[1] - me[1]) <= Finale.SIGHT[1] and math.abs(c[2] - me[2]) <= Finale.SIGHT[2] then seen = true end
  end
  if not seen then return false end
  local first = other(Finale.secondOf(rec))
  for i, obj in ipairs(world.map.def and world.map.def.objects or {}) do
    if obj.cartDaily == Finale.TAG .. ":summit:" .. first then
      StepEvents.once("summit")
      return require(ROOT .. "Rivals").startWalkIn(world, obj.index or i, Finale.SCRIPT, false)
    end
  end
  return false
end

function Finale.apply(mod, link, Log)
  local game = mod.game
  local DailyObjects = require(ROOT .. "DailyObjects")
  local Rivals = require(ROOT .. "Rivals")
  local Visitors = require(ROOT .. "HouseVisitors")
  DailyObjects.install()
  DailyObjects.register(Finale.TAG, Finale.summitObjects)
  local StepEvents = require(ROOT .. "StepEvents")
  StepEvents.install()
  StepEvents.register("summit", function(world) return Finale.stepStart(world) end)
  Rivals.CART.finaleWon = function(save) return Finale.record(save).won and true or false end
  -- Saffron's scene lapses the day the first of the two beats
  -- Red: the record brought up to today from the save alone.
  Rivals.CART.redClimbed = function(save)
    return Finale.climbed(save, DailyObjects.today(), DailyObjects.trainerId(save))
  end
  Visitors.finale = Finale
  local d = game and game.data
  if d and d.gen2Scripts then
    for _, key in ipairs({ Finale.SCRIPT, Finale.ROOM_SCRIPT }) do
      d.gen2Scripts[key] = { { op = "opentext" }, { op = Finale.OP, room = key == Finale.ROOM_SCRIPT },
        { op = "closetext" }, { op = "end" } }
    end
  end
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function()
    return { you = Finale.agendaRows(mod.game) }
  end
  local Wanderer = require(ROOT .. "Wanderer")
  local People = require(ROOT .. "GoldenrodPeople")
  local penv = People.env(mod)
  local Items = require(ROOT .. "Items")
  if link and link.OWN then
    link.OWN[Finale.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      local world = g and g.world
      if not (vm and world and g.save) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local S = require("src.script.gen2.Specials").shared
      local function giveItem(item, count)
        local Bag = require("src.inventory.Bag")
        local id = Items.engineId(item)
        local def = g.data and g.data.items and g.data.items[id]
        local name = (def and def.name) or item
        if Bag.add(g.save, id, count, g.data) then return name, false end
        Bag.pcAdd(g.save, id, count, g.data)
        return name, true
      end
      local env = {
        game = g, vm = vm, run = run, day = DailyObjects.today(),
        freeFor = function(npc) return Rivals.freeFn(world, npc) end,
        movements = vm.movements,
        aborted = function() return vm.aborted and true or false end,
        yesNo = function(text)
          S.showRawHeld(vm, text)
          return coroutine.yield({ kind = "yesorno" }) and true or false
        end,
        heal = function() if world.healParty then world:healParty() end end,
        top = function()
          local classes = g.data and g.data.trainers and g.data.trainers.classes
          local red = classes and classes.RED and classes.RED.trainers and classes.RED.trainers[1]
          local redTop = red and Wanderer.partyLevel(red.party) or 0
          return Finale.top(redTop, Wanderer.partyLevel(g.save.party))
        end,
        classItems = function(r, items) Rivals.setClassItems(g.data, r, items) end,
        setLines = function(win, loss)
          if g.data and g.data.gen2Text then
            g.data.gen2Text[Finale.TEXT_WIN] = win .. "{DONE}"
            g.data.gen2Text[Finale.TEXT_LOSS] = loss .. "{DONE}"
          end
        end,
        giveItem = giveItem,
        firstWin = function(key)
          Visitors.givePrize(g, vm, key, giveItem)
          if penv.sfx then penv.sfx("Sfx_Item") end
        end,
      }
      if cmd and cmd.room then
        Finale.state.last = Finale.invitation(env)
      else
        Finale.state.last = Finale.summit(env)
      end
      return nil
    end
  end
  if Log then Log.say("rivals finale: the summit in %s, the invitation, Lavender, the weekly rematch", Finale.MAP) end
  return true
end

return Finale
