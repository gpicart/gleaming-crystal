-- The Champion's challenger.
--
-- Not Polished's: the cart's.  Once Red is beaten (save.gleamingRedBeaten,
-- the mark the leaders' rematches use), one stranger a day waits in the
-- Indigo Plateau's Pokemon Center to take the Champion's title:
--
--   * a class and a name of the wanderer's pool (Wanderer.CLASSES and
--     NAMES), drawn from the day and the trainer ID;
--   * a generated team of six (challenge/Generated) at the higher of 70
--     and the party's highest level, plus one per defense of the streak,
--     up to 100; fully evolved species with Hard's sets from the start,
--     three perfect DVs each and no berry from five defenses, six perfect
--     DVs and a pseudo-legendary from ten, a legendary from twenty (never
--     Ho-Oh or Lugia);
--   * the battle can be lost (BATTLETYPE_CANLOSE, as the facilities): no
--     white-out, no money lost, the party healed after the fight either
--     way.  A win adds one to the streak and pays 3 BP plus one for every
--     five defenses, up to 10; a loss sets the streak to 0.  A day without
--     a fight keeps the streak.  One fight a day.
--
-- save.gleamingChallenger = { streak, best }; the day's fight is marked in
-- save.gleamingDaily.challenger (Daily.lua clears it).  RECORDS 2 shows the
-- streak and the best (Counters' `challenger`), the AGENDA's YOU page
-- "Challenger waiting".  It follows EXTRAS.
--
-- Mechanisms: DailyObjects (the World:setMap wrap), a one-command script,
-- the VM's `startbattle` with a trainer record of the cart's and the
-- `trainer.party` hook (as Wanderer.lua), `loadvar VAR_BATTLETYPE`.
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Challenger"):gsub("Challenger$", "")

local Generated = require(ROOT .. "challenge.Generated")
local DailyObjects = require(ROOT .. "DailyObjects")

local Challenger = {}

Challenger.OP = "cart_challenger"
Challenger.SCRIPT = "cart:challenger"
Challenger.TAG = "challenger"
Challenger.MEMBER = "GLEAMING_CHALLENGER"
Challenger.KEY = "gleamingChallenger"
Challenger.MAP = "INDIGO_PLATEAU_POKECENTER_1F"
Challenger.X, Challenger.Y = 13, 11
Challenger.SALT = 67
Challenger.SIZE = 6
Challenger.FLOOR = 70
Challenger.TIERS = { 20, 10, 5, 0 }
Challenger.BP, Challenger.BP_EVERY, Challenger.BP_MAX = 3, 5, 10
Challenger.VAR_BATTLETYPE, Challenger.BATTLETYPE_CANLOSE = 0x03, 1

Challenger.GREETING = "So you're the\nChampion! I came\vfor your title.\nLet's battle!"
Challenger.WIN = "You really are\nthe Champion…"
Challenger.LOSS = "The title is mine!\nI'll defend it\vuntil tomorrow!"
Challenger.TEXT_WIN = "cart:challenger:win"
Challenger.TEXT_LOSS = "cart:challenger:loss"
Challenger.WON = "Defenses in a row:\n%d. Here, %d BP!"
Challenger.LOST = "Your streak is\nover. Come back\vtomorrow!"

-- ------------------------------------------------------------ the rules

function Challenger.record(save)
  if type(save) ~= "table" then return { streak = 0, best = 0 } end
  local t = save[Challenger.KEY]
  if type(t) ~= "table" then
    t = { streak = 0, best = 0 }
    save[Challenger.KEY] = t
  end
  t.streak, t.best = tonumber(t.streak) or 0, tonumber(t.best) or 0
  return t
end

-- The tier for a streak: 0, 5, 10 or 20.
function Challenger.tier(streak)
  for _, t in ipairs(Challenger.TIERS) do
    if (streak or 0) >= t then return t end
  end
  return 0
end

function Challenger.level(partyTop, streak)
  return math.min(100, math.max(Challenger.FLOOR, partyTop or 1) + (streak or 0))
end

-- The BP for a win that makes the streak `streak`.
function Challenger.points(streak)
  return math.min(Challenger.BP_MAX, Challenger.BP + math.floor((streak or 0) / Challenger.BP_EVERY))
end

function Challenger.noteWin(save)
  local r = Challenger.record(save)
  r.streak = r.streak + 1
  r.best = math.max(r.best, r.streak)
  return r.streak, Challenger.points(r.streak)
end

function Challenger.noteLoss(save)
  Challenger.record(save).streak = 0
end

local function options() return require(ROOT .. "Options") end

-- Open: after Red, with EXTRAS on.
function Challenger.open(save)
  return type(save) == "table" and save.gleamingRedBeaten and options().extrasOn(save) and true or false
end

-- The day's challenger: { class, sprite, name, seed, done } or nil.
function Challenger.today(save)
  if not Challenger.open(save) then return nil end
  local daily = DailyObjects.daily(save)
  if type(daily.challenger) == "table" then return daily.challenger end
  local Wanderer = require(ROOT .. "Wanderer")
  local h = Generated.hash(DailyObjects.today(), DailyObjects.trainerId(save), Challenger.SALT)
  local row = Wanderer.CLASSES[Generated.hash(h, 1) % #Wanderer.CLASSES + 1]
  local names = Wanderer.NAMES[row[3]]
  local c = { class = row[1], sprite = row[2], name = names[Generated.hash(h, 2) % #names + 1], seed = h }
  daily.challenger = c
  return c
end

function Challenger.waiting(save)
  local c = Challenger.today(save)
  return c ~= nil and not c.done, c
end

function Challenger.agendaRows(save)
  if not Challenger.open(save) then return {} end
  local waiting = Challenger.waiting(save)
  local r = Challenger.record(save)
  local detail = waiting and "Waiting" or "Done"
  if r.streak > 0 then detail = detail .. (" - %d defense%s"):format(r.streak, r.streak == 1 and "" or "s") end
  return { { icon = "swords", title = "Challenger", detail = detail, done = not waiting or nil,
    map = Challenger.MAP } }
end

-- RECORDS 2's value: "streak/best".
function Challenger.recordsValue(save)
  local r = type(save) == "table" and type(save[Challenger.KEY]) == "table" and save[Challenger.KEY] or {}
  return ("%d/%d"):format(math.floor(tonumber(r.streak) or 0), math.floor(tonumber(r.best) or 0))
end

-- The team: `env` = { save, data, newMon, restat, itemId }.
function Challenger.party(c, env)
  local save = env.save
  local Wanderer = require(ROOT .. "Wanderer")
  local r = Challenger.record(save)
  local tier = Challenger.tier(r.streak)
  local team = Generated.team({
    size = Challenger.SIZE, level = Challenger.level(Wanderer.partyLevel(save.party), r.streak),
    pool = Wanderer.pool(true), pokemon = Wanderer.state.pokemon, seed = c.seed, tier = tier,
  })
  local classes = env.data and env.data.trainers and env.data.trainers.classes or {}
  local class = classes[c.class] or {}
  local badges = 16
  return Generated.dress(team, {
    data = env.data, badges = badges, seed = c.seed, tier = tier,
    difficulty = options().get(save, "difficulty"),
    itemId = env.itemId, newMon = env.newMon, restat = env.restat, cls = class.index,
  }), class
end

-- ------------------------------------------------------------ the wiring

function Challenger.object(world, mapId)
  if mapId ~= Challenger.MAP then return nil end
  local game = world and world.game
  local waiting, c = Challenger.waiting(game and game.save)
  if not waiting then return nil end
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  return DailyObjects.object({ x = Challenger.X, y = Challenger.Y, sprite = c.sprite, movement = "STANDING_LEFT",
    scriptKey = Challenger.SCRIPT, tag = Challenger.TAG }, sprites)
end

Challenger.state = { party = nil }

function Challenger.scene(vm, run, env)
  local save = env.save
  local waiting, c = Challenger.waiting(save)
  if not waiting then return "gone" end
  run("faceplayer", {})
  vm:showRaw(Challenger.GREETING)
  run("closetext", {})
  local party, class = Challenger.party(c, env)
  if #party == 0 or not class.index then return "gone" end
  c.done = true
  Challenger.state.party = party
  run("winlosstext", { winText = Challenger.TEXT_WIN, lossText = Challenger.TEXT_LOSS,
    args = { Challenger.TEXT_WIN, Challenger.TEXT_LOSS } })
  run("loadvar", { args = { Challenger.VAR_BATTLETYPE, Challenger.BATTLETYPE_CANLOSE } })
  local roster = {}
  for i, mon in ipairs(party) do roster[i] = { species = mon.species, level = mon.level } end
  vm.trainer = {
    class = class.index, classId = c.class, className = class.name, member = Challenger.MEMBER,
    id = Challenger.MEMBER, name = c.name, roster = roster,
    attributes = class.attributes, items = {}, baseMoney = class.baseMoney,
  }
  run("startbattle", {})
  Challenger.state.party = nil
  if vm.aborted then return "aborted" end
  local lost = vm.battleOutcome == "lose"
  -- Script_reloadmapafterbattle sends a loss to the white-out whatever the
  -- battle type; a fight that can be lost goes on with `reloadmap`, as
  -- Cherrygrove's rival does.
  run(lost and "reloadmap" or "reloadmapafterbattle", {})
  if vm.aborted then return "aborted" end
  if env.heal then env.heal() end
  run("opentext", {})
  local result
  if lost then
    Challenger.noteLoss(save)
    vm:showRaw(Challenger.LOST)
    result = "lost"
  else
    local streak, points = Challenger.noteWin(save)
    save.cartBattlePoints = math.min(65535, (tonumber(save.cartBattlePoints) or 0) + points)
    vm:showRaw(Challenger.WON:format(streak, points))
    result = "won"
  end
  run("closetext", {})
  run("disappear", { object = 0xfe })
  return result
end

function Challenger.apply(mod, link, Log)
  DailyObjects.install()
  DailyObjects.register(Challenger.TAG, Challenger.object)
  local game = mod.game
  local d = game and game.data
  if d and d.gen2Scripts then
    d.gen2Scripts[Challenger.SCRIPT] = {
      { op = "opentext" }, { op = Challenger.OP }, { op = "closetext" }, { op = "end" },
    }
  end
  if d and d.gen2Text then
    d.gen2Text[Challenger.TEXT_WIN] = Challenger.WIN .. "{DONE}"
    d.gen2Text[Challenger.TEXT_LOSS] = Challenger.LOSS .. "{DONE}"
  end
  mod.hooks:wrap("trainer.party", function(nextFn, classId, memberId, party)
    if memberId == Challenger.MEMBER and Challenger.state.party then return Challenger.state.party end
    return nextFn(classId, memberId, party)
  end, HookOrder.of("trainer.party", "Challenger"))
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function(save)
    return { you = Challenger.agendaRows(save) }
  end
  local Items = require(ROOT .. "Items")
  local Identity = require(ROOT .. "battle.Identity")
  if link and link.OWN then
    link.OWN[Challenger.OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      local world = g and g.world
      if not (vm and world and g.save) then return nil end
      -- Red beaten is noted on the way in (OrangeGyms.noteRed), as the
      -- leaders' rematches do.
      require(ROOT .. "OrangeGyms").noteRed(g.save, world.events)
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local Mon = require("src.battle.gen2.Mon")
      Challenger.state.last = Challenger.scene(vm, run, {
        save = g.save, world = world, data = g.data,
        newMon = function(species, level) return Mon.new(g.data, species, level, {}) end,
        restat = function(mon) Identity.restat(mon, g.data) end,
        itemId = function(id) return Items.engineId and Items.engineId(id) or id end,
        heal = function() if world.healParty then world:healParty() end end,
      })
      return nil
    end
  end
  if Log then Log.say("challenger: one stranger a day at the Indigo Plateau after Red, with a streak") end
  return true
end

return Challenger
