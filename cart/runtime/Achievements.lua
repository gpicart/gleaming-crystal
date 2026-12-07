-- Achievements on the counters (docs/dev/category-prizes-plan.md, PR 2).
--
-- Not Polished's: the cart's.  Six of the counters of RECORDS 2
-- (Counters.lua) pay small themed sets at fixed tiers, each tier once in a
-- save, on the spot: two boxes ("Achievement!" and what was done), then the
-- items.  A full bag sends them to the PC, with a line.
--
--   Wild KOs  10, 50, 100, 250, 500       shop balls
--   Caught    10, 25, 50, 100, 200        Apricorn balls
--   Trainers  10, 50, 100, 250, 500       potions and status heals
--   Hatched   1, 5, 10, 25, 50            breeding items, Bottle Caps
--   Alphas    1, 5, 10, 25                Bottle Caps, a Gold Bottle Cap
--   Steps     1,000 to 100,000            Repels
--
-- No achievement for Shinies (luck), Time (leaving the game open), Tower,
-- Defenses or Cups (they pay BP already).  Achievements are not marks of
-- RECORDS and are no row of COMPLETION.
--
-- When.  The counters' own events only count; the boxes are shown from the
-- map, once the world has been idle for a few frames (Snapshot.settled):
-- after the battle, the hatch or the step, never inside a battle's screens.
-- Several tiers at once (an old save, two counters crossed) show one after
-- another in one script.
--
-- EXTRAS.  With EXTRAS Off nothing is paid; the tiers reached are paid once
-- EXTRAS is on again (the tier is remembered by the counter itself).  The
-- challenges' rules (NO ITEMS, Hardcore) already forbid using the items, so
-- they are given all the same.
--
-- Old saves: the counters already past a tier are paid, all in one go, the
-- first time the world is idle.
--
-- The Counters page shows the next tier after a counter's value ("37/50",
-- "1234/10k") while one is left and EXTRAS is on (pageValue).
--
-- save.gleamingAchievements = { wildKOs = 2, ... }: the tiers paid.
--
-- Mechanisms: Snapshot.onStep (the frame listener), a script of the cart's
-- in data.gen2Scripts started on the world's VM, the bag.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Achievements"):gsub("Achievements$", "")

local Achievements = {}

Achievements.KEY = "gleamingAchievements"
Achievements.SCRIPT = "cart:achievement"
Achievements.OP = "cart_achievement"
-- Frames the world must have been idle before the boxes show.
Achievements.IDLE_FRAMES = 12

local APRICORN = { "FRIEND_BALL", "LEVEL_BALL", "LURE_BALL", "FAST_BALL", "HEAVY_BALL", "MOON_BALL", "LOVE_BALL" }
local function each(list, n)
  local out = {}
  for i, id in ipairs(list) do out[i] = { id, n } end
  return out
end

-- In the page's order (Counters.LIST).  `items`: { id, count } in Polished's
-- names (Items.engineId maps the renamed ones).
Achievements.ORDER = { "trainerWins", "wildKOs", "caught", "hatched", "alphas", "steps" }
Achievements.TIERS = {
  wildKOs = {
    { at = 10, items = { { "POKE_BALL", 5 } } },
    { at = 50, items = { { "GREAT_BALL", 5 } } },
    { at = 100, items = { { "GREAT_BALL", 10 } } },
    { at = 250, items = { { "ULTRA_BALL", 10 } } },
    { at = 500, items = { { "ULTRA_BALL", 20 } } },
  },
  caught = {
    { at = 10, items = { { "FRIEND_BALL", 2 } } },
    { at = 25, items = { { "LEVEL_BALL", 2 }, { "LURE_BALL", 2 } } },
    { at = 50, items = { { "FAST_BALL", 2 }, { "HEAVY_BALL", 2 }, { "MOON_BALL", 2 } } },
    { at = 100, items = each(APRICORN, 2) },
    { at = 200, items = each(APRICORN, 3) },
  },
  trainerWins = {
    { at = 10, items = { { "POTION", 3 }, { "ANTIDOTE", 1 }, { "PARALYZEHEAL", 1 } } },
    { at = 50, items = { { "SUPER_POTION", 3 }, { "AWAKENING", 1 }, { "BURN_HEAL", 1 }, { "ICE_HEAL", 1 } } },
    { at = 100, items = { { "HYPER_POTION", 3 }, { "FULL_HEAL", 2 }, { "REVIVE", 1 } } },
    { at = 250, items = { { "MAX_POTION", 3 }, { "FULL_HEAL", 3 }, { "REVIVE", 2 } } },
    { at = 500, items = { { "FULL_RESTORE", 3 }, { "MAX_REVIVE", 1 } } },
  },
  hatched = {
    { at = 1, items = { { "EVERSTONE", 1 } } },
    { at = 5, items = { { "DESTINY_KNOT", 1 } } },
    { at = 10, items = { { "BOTTLE_CAP", 1 } } },
    { at = 25, items = { { "BOTTLE_CAP", 2 } } },
    { at = 50, items = { { "BOTTLE_CAP", 3 } } },
  },
  alphas = {
    { at = 1, items = { { "BOTTLE_CAP", 1 } } },
    { at = 5, items = { { "BOTTLE_CAP", 1 } } },
    { at = 10, items = { { "BOTTLE_CAP", 2 } } },
    { at = 25, items = { { "GOLD_BOTTLE_CAP", 1 } } },
  },
  steps = {
    { at = 1000, items = { { "REPEL", 3 } } },
    { at = 10000, items = { { "SUPER_REPEL", 3 } } },
    { at = 50000, items = { { "MAX_REPEL", 5 } } },
    { at = 100000, items = { { "MAX_REPEL", 10 } } },
  },
}

-- What was done, after "Achievement!": { one, many }, "%s" the tier.
Achievements.TEXT = {
  title = "Achievement!",
  trainerWins = { "%s trainer\nbattle won!", "%s trainer\nbattles won!" },
  wildKOs = { "%s wild\nPokémon defeated!", "%s wild\nPokémon defeated!" },
  caught = { "%s Pokémon\ncaught!", "%s Pokémon\ncaught!" },
  hatched = { "%s Egg\nhatched!", "%s Eggs\nhatched!" },
  alphas = { "%s alpha\nPokémon caught!", "%s alpha\nPokémon caught!" },
  steps = { "%s step\nwalked!", "%s steps\nwalked!" },
  item = "{PLAYER} received\n%s!",
  items = "{PLAYER} received\n%d %s!",
  full = "The bag is full.\nIt was sent to\vthe PC.",
}

-- 1000 -> "1,000".
function Achievements.number(n)
  local s = tostring(math.floor(n))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

local function options() return require(ROOT .. "Options") end
local function counters() return require(ROOT .. "Counters") end

function Achievements.record(save)
  if type(save) ~= "table" then return {} end
  if type(save[Achievements.KEY]) ~= "table" then save[Achievements.KEY] = {} end
  return save[Achievements.KEY]
end

function Achievements.paid(save, key)
  local r = type(save) == "table" and save[Achievements.KEY]
  return type(r) == "table" and math.floor(tonumber(r[key]) or 0) or 0
end

-- The tiers reached and not paid: { { key, tier, at, items }... } in the
-- page's order, the lower tiers first.  `extras` false: none.
function Achievements.owed(save, extras)
  local out = {}
  if extras == false or type(save) ~= "table" then return out end
  for _, key in ipairs(Achievements.ORDER) do
    local value = counters().get(save, key)
    local paid = Achievements.paid(save, key)
    for i, tier in ipairs(Achievements.TIERS[key]) do
      if i > paid and value >= tier.at then
        out[#out + 1] = { key = key, tier = i, at = tier.at, items = tier.items }
      end
    end
  end
  return out
end

-- The boxes of one tier.
function Achievements.lines(key, at)
  local t = Achievements.TEXT[key]
  return Achievements.TEXT.title .. "\f" .. (at == 1 and t[1] or t[2]):format(Achievements.number(at))
end

-- Pays one tier: marked paid, its boxes, the items.  `env`: say(text),
-- giveItem(id, count) -> name, inBag, plural(name, n) (optional).
function Achievements.give(save, o, env)
  if Achievements.paid(save, o.key) >= o.tier then return nil end
  Achievements.record(save)[o.key] = o.tier
  env.say(Achievements.lines(o.key, o.at))
  local plural = env.plural or function(name) return name end
  for _, row in ipairs(o.items) do
    local name, inBag = env.giveItem(row[1], row[2])
    if row[2] > 1 then env.say(Achievements.TEXT.items:format(row[2], plural(name, row[2])))
    else env.say(Achievements.TEXT.item:format(name)) end
    if inBag == false then env.say(Achievements.TEXT.full) end
  end
  return o
end

-- Everything owed, in order.  Answers the list paid.
function Achievements.giveAll(save, extras, env)
  local paid = {}
  for _, o in ipairs(Achievements.owed(save, extras)) do
    if Achievements.give(save, o, env) then paid[#paid + 1] = o end
  end
  return paid
end

-- The next tier after the counter's value, or nil (all paid, or a counter
-- without tiers).  Paid tiers count: a counter past a tier still unpaid
-- (EXTRAS Off) shows the next one after its value.
function Achievements.nextTier(save, key)
  local tiers = Achievements.TIERS[key]
  if not tiers then return nil end
  local value = counters().get(save, key)
  for _, tier in ipairs(tiers) do
    if value < tier.at then return tier.at end
  end
  return nil
end

local function short(n)
  if n >= 1000 and n % 1000 == 0 then return math.floor(n / 1000) .. "k" end
  return tostring(n)
end

-- The Counters page's value: "37/50" while a tier is left and EXTRAS is on
-- and the row still fits its 16 glyphs (`label` and a space before it);
-- else `value` as it was.
function Achievements.pageValue(save, key, value, label, extras)
  if extras == false then return value end
  local nextAt = Achievements.nextTier(save, key)
  if not nextAt then return value end
  local text = tostring(value) .. "/" .. short(nextAt)
  local glyphs = 0
  for _ in tostring(label or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do glyphs = glyphs + 1 end
  if glyphs + 1 + #text > 16 then return value end
  return text
end

-- ------------------------------------------------------------ the game

-- state.off: no box at all (tools/driver_seed.lua sets it for the drivers
-- written before the achievements).  state.idle: frames idle in a row.
Achievements.state = { idle = 0 }

-- The frame listener: once the world has been idle long enough and a tier
-- is owed, the cart's script.
function Achievements.step(game)
  local state = Achievements.state
  if state.off then return end
  local Snapshot = require(ROOT .. "Snapshot")
  if not Snapshot.settled(game) then
    state.idle = 0
    return
  end
  state.idle = state.idle + 1
  if state.idle < Achievements.IDLE_FRAMES then return end
  local save = game.save
  local extras = options().extrasOn(save)
  if #Achievements.owed(save, extras) == 0 then return end
  local world = game.world
  if not (world and world.vm and game.data and game.data.gen2Scripts) then return end
  state.idle = 0
  world.talkNpc = nil
  world.vm:start(Achievements.SCRIPT)
end

function Achievements.apply(mod, link, Log)
  local game = mod.game
  local d = game and game.data
  if d and d.gen2Scripts then
    d.gen2Scripts[Achievements.SCRIPT] = {
      { op = "opentext" }, { op = Achievements.OP }, { op = "closetext" }, { op = "end" },
    }
  end
  local Items = require(ROOT .. "Items")
  local Visitors = require(ROOT .. "HouseVisitors")
  local plural = require(ROOT .. "ApricornBox").plural
  local penv = require(ROOT .. "GoldenrodPeople").env(mod)
  if link and link.OWN then
    link.OWN[Achievements.OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save) then return nil end
      local env = {
        say = function(text) vm:showRaw((text:gsub("{PLAYER}", Visitors.playerName(g.save)))) end,
        plural = plural,
        giveItem = function(item, count)
          local Bag = require("src.inventory.Bag")
          local id = Items.engineId(item)
          local def = g.data and g.data.items and g.data.items[id]
          local name = (def and def.name) or item
          local inBag = Bag.add(g.save, id, count, g.data) and true or false
          if not inBag then Bag.pcAdd(g.save, id, count, g.data) end
          if penv.sfx then penv.sfx("Sfx_Item") end
          return name, inBag
        end,
      }
      Achievements.state.last = Achievements.giveAll(g.save, options().extrasOn(g.save), env)
      return nil
    end
  end
  require(ROOT .. "Snapshot").onStep(Achievements.step)
  if Log then Log.say("achievements: %d counters with tiers, paid on the spot", #Achievements.ORDER) end
  return true
end

return Achievements
