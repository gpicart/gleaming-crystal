-- The garden pen (docs/dev/garden-pen-plan.md).
--
-- Not Polished's: the cart's.  A fenced pen in the house's yard
-- (CART_HOUSE_YARD), its inside the cells (15..20, 7..10), its gate at
-- (14, 9) on the west fence, free with the house.  Wild Pokémon come to
-- stay in it:
--
--   * one arrives each part of the day (morning, day, night: the clock's
--     MORN, DAY and NITE; a night's hours after midnight are the night of
--     the day before), so at most three a day.  Up to three stay at once;
--     with three in the pen the next arrival takes the place of the one
--     that came first.  Missed parts of the day (the game off) bring at most
--     three arrivals, the last ones: older ones would have been pushed out;
--   * each arrival is rare with the pen's chance (Pen.LEVELS), common
--     otherwise.  The common ones go by the part of the day
--     (Pen.COMMON); the rare ones grow with the story (Pen.STAGES), each
--     stage adding to the ones before.  Honey on the yard's tree
--     (HoneyTree.lua, docs/dev/garden-honey-plan.md) doubles the rare
--     chance of the next three arrivals (Pen.HONEY_ARRIVALS); a group's
--     honey (Pen.HONEYS) also makes a rare arrival one of its group's;
--   * the level is the ROM's level from badges (encounters'
--     badgeBaseLevels, the one the Noisy Forest's set reads), raised by
--     WILD SCALING when it is on;
--   * shininess is drawn on arrival (the map's icon shows it), with the
--     pen's odds in place of the game's (the Shiny Charm does not stack),
--     plus the SHINY ODDS option's extra roll as everywhere else
--     (Options.extraShiny; "always" makes every visitor shiny, the ones
--     already in the pen too);
--     the perfect DVs (the pen's count, at random among the six stats) are
--     set when the battle builds the mon; a rare one of Red's or the
--     summit's stage always has its hidden ability (gpicart, 2026-11-26:
--     those forms are wild elsewhere too, so the pen's are special);
--   * A on one: its cry, a line, a normal wild battle.  Caught or knocked
--     out, it leaves; run from, or a lost battle, it stays.  In a Nuzlocke
--     the pen is a place of its own (CART_HOUSE_PEN);
--   * the AGENDA's YOU page: `Wild Pokémon`, how many are in the pen.
--
-- save.gleamingHouse.pen = { last = the last part of the day handled,
-- count = arrivals so far, honey = { kind (a Pen.HONEYS key), left (the
-- arrivals it still lasts) } while the tree has honey,
-- visitors = { { id, cell, species, form, level, shiny, rare, hidden } } }.
--
-- Mechanisms: objects through DailyObjects (SPRITE_MON_ICON, the lot's
-- shape, walking round their home cell; `cartMon` gives the icon its form
-- and shiny colours, MonIconObjects.lua), a one-command script per cell,
-- `loadwildmon` + `startbattle` as the alpha's, Identity.state.wildBonus
-- for the DVs, the shininess and the ability, Forms.pend for the form.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.GardenPen"):gsub("GardenPen$", "")

local Pen = {}

Pen.OP = "cart_garden_pen"
Pen.SCRIPT = "cart:gardenpen:"
Pen.TAG = "gardenpen"
Pen.SALT = 71
Pen.NUZLOCKE_KEY = "CART_HOUSE_PEN"
-- The pen's inside, its gate and the visitors' home cells, each with the
-- box it walks in ({ x, y } cells either side): one along the south fence,
-- two up and down the east half, so none walks into the gate, its inner
-- cell (15, 9) or the honey tree's front (17, 8).
Pen.INSIDE = { x1 = 15, y1 = 7, x2 = 20, y2 = 10 }
Pen.GATE = { 14, 9 }
Pen.CELLS = { { 16, 10, 1, 0 }, { 18, 9, 0, 1 }, { 20, 9, 0, 1 } }
Pen.MAX = #Pen.CELLS
-- The clock's parts of the day (MORN_HOUR, DAY_HOUR, NITE_HOUR: 4, 10, 18;
-- src/world/gen2/Palettes.lua) and the day counter's wrap (wCurDay, 140).
Pen.PERIODS = { "MORN", "DAY", "NITE" }
Pen.MORN_HOUR, Pen.DAY_HOUR, Pen.NITE_HOUR = 4, 10, 18
Pen.DAY_WRAP = 140
-- The level within the badges' base: + 0..2.
Pen.LEVEL_SPREAD = 3

-- The pen's levels: the base and the estate agent's PEN LVL 1-3
-- (HouseServices.UPGRADES pen1..pen3; decision 13): the rare chance in
-- percent, the perfect DVs, the shiny odds (one in `shiny`).
Pen.LEVELS = {
  { key = "base", rare = 10, perfect = 3, shiny = 512 },
  { key = "pen1", label = "PEN LVL 1", rare = 15, perfect = 4, shiny = 128 },
  { key = "pen2", label = "PEN LVL 2", rare = 20, perfect = 5, shiny = 32 },
  { key = "pen3", label = "PEN LVL 3", rare = 30, perfect = 6, shiny = 6 },
}
Pen.RARE_MAX = 60

-- The common visitors by the part of the day.
Pen.COMMON = {
  MORN = { "SPEAROW", "AIPOM", "LEDYBA", "EXEGGCUTE", "PINECO", "HERACROSS" },
  DAY = { "SPEAROW", "AIPOM", "LEDYBA", "EXEGGCUTE", "PINECO", "HERACROSS" },
  NITE = { "HOOTHOOT", "SPINARAK", "MURKROW", "VENONAT", "PINECO" },
}

-- The rare ones by stage, in the story's order; each stage adds to the
-- ones before.  An entry is a species or { species, form }.  `starters`:
-- the Johto starters the player did not choose.  `hidden`: the stage's
-- visitors have their hidden ability.
Pen.STAGES = {
  { key = "start", label = "From the start",
    list = { "TOGEPI", "PICHU", "CLEFFA", "IGGLYBUFF", "SMOOCHUM", "ELEKID", "MAGBY", "TYROGUE", "HAPPINY" } },
  { key = "johto4", label = "4 Johto badges",
    list = { "EEVEE", "CHANSEY", "DITTO", "MUNCHLAX", "MAREEP", "PHANPY" } },
  { key = "johto8", label = "8 Johto badges",
    list = { "DRATINI", "LARVITAR", "LAPRAS", "PORYGON", "SCYTHER", "PINSIR" } },
  { key = "league", label = "The Elite Four", starters = true, list = {} },
  { key = "kanto4", label = "4 Kanto badges",
    list = { "BULBASAUR", "CHARMANDER", "SQUIRTLE" } },
  { key = "kanto8", label = "8 Kanto badges",
    list = { "KABUTO", "OMANYTE", "AERODACTYL", "SNEASEL", "KANGASKHAN" } },
  { key = "red", label = "Red", hidden = true,
    list = { { "VULPIX", "ALOLAN_FORM" }, { "SANDSHREW", "ALOLAN_FORM" }, { "PONYTA", "GALARIAN_FORM" },
      { "FARFETCH_D", "GALARIAN_FORM" }, { "GROWLITHE", "HISUIAN_FORM" } } },
  { key = "summit", label = "The summit", hidden = true,
    list = { { "PICHU", "PICHU_SPIKY_EARED_FORM" }, { "SLOWPOKE", "GALARIAN_FORM" }, { "CORSOLA", "GALARIAN_FORM" },
      { "TAUROS", "PALDEAN_FORM" }, { "QWILFISH", "HISUIAN_FORM" } } },
}
Pen.JOHTO_STARTERS = { "CHIKORITA", "CYNDAQUIL", "TOTODILE" }

-- The honeys (docs/dev/garden-honey-plan.md): Sweet Honey, the plain one,
-- from the bag (any rare group); the group honeys, bought at the tree for
-- money only, each for its `stages` (offered once the first is reached).
-- In the story's order.  `colour`: the menu's drop.
Pen.HONEY_ARRIVALS = 3
Pen.HONEYS = {
  { key = "sweet", label = "Sweet Honey", item = "SWEET_HONEY", colour = { 232, 176, 40 } },
  { key = "baby", label = "Baby Honey", stages = { "start" }, price = 500, colour = { 240, 152, 176 } },
  { key = "meadow", label = "Meadow Honey", stages = { "johto4" }, price = 1000, colour = { 96, 184, 72 } },
  { key = "wild", label = "Wild Honey", stages = { "johto8" }, price = 1500, colour = { 64, 120, 216 } },
  { key = "starter", label = "Starter Honey", stages = { "league", "kanto4" }, price = 2500,
    colour = { 216, 72, 56 } },
  { key = "amber", label = "Amber Honey", stages = { "kanto8" }, price = 2000, colour = { 184, 112, 40 } },
  { key = "exotic", label = "Exotic Honey", stages = { "red" }, price = 3000, colour = { 152, 88, 200 } },
  { key = "summit", label = "Summit Honey", stages = { "summit" }, price = 3000, colour = { 80, 192, 200 } },
}
Pen.HONEY_BY_KEY = {}
for _, h in ipairs(Pen.HONEYS) do Pen.HONEY_BY_KEY[h.key] = h end
-- EVENT_GOT_*_FROM_ELM (Elm's three balls' setevent; Starter.collectLab).
Pen.STARTER_EVENTS = { CYNDAQUIL = 28, TOTODILE = 29, CHIKORITA = 30 }

Pen.TEXT = {
  meet = "%s\nwants to battle!",
  gone = "Nobody's there.",
}

local function House() return require(ROOT .. "House") end
local function DailyObjects() return require(ROOT .. "DailyObjects") end
local function Options() return require(ROOT .. "Options") end
local function hash(...) return require(ROOT .. "challenge.Generated").hash(...) end

-- ------------------------------------------------------------ the state

function Pen.record(save)
  local rec = House().record(save)
  if type(rec.pen) ~= "table" then rec.pen = {} end
  local pen = rec.pen
  if type(pen.visitors) ~= "table" then pen.visitors = {} end
  pen.count = tonumber(pen.count) or 0
  return pen
end

function Pen.shown(save)
  return House().owned(save) and House().on(save)
end

-- The pen's level: 1 the base, then one per upgrade bought in order.
function Pen.level(save)
  local up = type(save) == "table" and type(save.gleamingHouse) == "table" and save.gleamingHouse.upgrades
  local level = 1
  for i = 2, #Pen.LEVELS do
    if not (type(up) == "table" and up[Pen.LEVELS[i].key]) then break end
    level = i
  end
  return level
end

function Pen.odds(save)
  return Pen.LEVELS[Pen.level(save)] or Pen.LEVELS[1]
end

-- ------------------------------------------------------------ the honey

-- The honey on the tree: { kind, left } or nil.
function Pen.honey(save)
  if type(save) ~= "table" then return nil end
  local pen = Pen.record(save)
  local h = pen.honey
  if type(h) ~= "table" or not Pen.HONEY_BY_KEY[h.kind] or (tonumber(h.left) or 0) <= 0 then
    pen.honey = nil
    return nil
  end
  return h
end

-- Spreads `kind` (a Pen.HONEYS key): it takes the place of any honey on.
function Pen.spreadHoney(save, kind)
  if not Pen.HONEY_BY_KEY[kind] then return nil end
  local h = { kind = kind, left = Pen.HONEY_ARRIVALS }
  Pen.record(save).honey = h
  return h
end

-- A group honey is offered once its first stage is reached.
function Pen.honeyOpen(honey, reached)
  if not honey then return false end
  if not honey.stages then return true end
  return (reached or {})[honey.stages[1]] and true or false
end

-- A group honey's rare pool: its stages reached ({} for Sweet Honey).
function Pen.honeyPool(kind, reached, chosen)
  local honey = Pen.HONEY_BY_KEY[kind]
  local out = {}
  if not (honey and honey.stages) then return out end
  local want = {}
  for _, k in ipairs(honey.stages) do want[k] = true end
  for _, stage in ipairs(Pen.STAGES) do
    if want[stage.key] and (reached or {})[stage.key] then
      for _, e in ipairs(Pen.stageList(stage, chosen)) do out[#out + 1] = e end
    end
  end
  return out
end

-- ------------------------------------------------------------ the clock

-- The part of the day for an hour: "MORN", "DAY" or "NITE".
function Pen.periodOf(hour)
  hour = math.floor(tonumber(hour) or 12) % 24
  if hour < Pen.MORN_HOUR then return "NITE" end
  if hour < Pen.DAY_HOUR then return "MORN" end
  if hour < Pen.NITE_HOUR then return "DAY" end
  return "NITE"
end

-- The number of a part of the day: day * 3 + 0, 1, 2, wrapping with the
-- day counter.  The hours after midnight belong to the day before's night.
function Pen.periodIndex(day, hour)
  local p = Pen.periodOf(hour)
  day = tonumber(day) or 0
  if p == "NITE" and (math.floor(tonumber(hour) or 12) % 24) < Pen.MORN_HOUR then day = day - 1 end
  local k = p == "MORN" and 0 or (p == "DAY" and 1 or 2)
  return (day * 3 + k) % (Pen.DAY_WRAP * 3)
end

function Pen.periodName(index)
  return Pen.PERIODS[(tonumber(index) or 0) % 3 + 1]
end

-- ------------------------------------------------------------ the draw

-- The stages reached: { key -> true }.  `progress`: johto (badge count),
-- kanto (badge count), league, red, summit (booleans).
function Pen.reached(progress)
  progress = progress or {}
  local johto, kanto = tonumber(progress.johto) or 0, tonumber(progress.kanto) or 0
  return {
    start = true,
    johto4 = johto >= 4,
    johto8 = johto >= 8,
    league = progress.league and true or false,
    kanto4 = kanto >= 4,
    kanto8 = kanto >= 8,
    red = progress.red and true or false,
    summit = progress.summit and true or false,
  }
end

-- The species of a stage: { { species, form, hidden } }.  `chosen` is the
-- Johto starter the player took (nil: all three count as not chosen).
function Pen.stageList(stage, chosen)
  local out = {}
  if stage.starters then
    for _, id in ipairs(Pen.JOHTO_STARTERS) do
      if id ~= chosen then out[#out + 1] = { species = id } end
    end
  end
  for _, e in ipairs(stage.list or {}) do
    local species, form = e, nil
    if type(e) == "table" then species, form = e[1], e[2] end
    out[#out + 1] = { species = species, form = form, hidden = stage.hidden or nil }
  end
  return out
end

-- The rare pool for the stages reached.
function Pen.rarePool(reached, chosen)
  local out = {}
  for _, stage in ipairs(Pen.STAGES) do
    if reached[stage.key] then
      for _, e in ipairs(Pen.stageList(stage, chosen)) do out[#out + 1] = e end
    end
  end
  return out
end

-- The rare chance for the pen's odds, doubled by honey (Pen.RARE_MAX at most).
function Pen.rareChance(odds, honey)
  local rare = tonumber(odds and odds.rare) or 0
  if honey then rare = math.min(Pen.RARE_MAX, rare * 2) end
  return rare
end

-- One arrival: { species, form, level, shiny, rare, hidden }.  `env`:
-- tid, odds, honey (the kind on the tree, or nil), reached, chosen,
-- baseLevel, known(species) (optional: a species the game has).
function Pen.draw(index, env)
  local h = hash(index or 0, env.tid or 0, Pen.SALT)
  local rare = (h % 100) < Pen.rareChance(env.odds, env.honey)
  local function kept(pool)
    if not env.known then return pool end
    local out = {}
    for _, e in ipairs(pool) do if env.known(e.species) then out[#out + 1] = e end end
    return out
  end
  local pool
  if rare then
    local reached = env.reached or { start = true }
    -- A group's honey: its group's (the whole pool if the game has none).
    if type(env.honey) == "string" then pool = kept(Pen.honeyPool(env.honey, reached, env.chosen)) end
    if not pool or #pool == 0 then pool = kept(Pen.rarePool(reached, env.chosen)) end
  else
    pool = {}
    for _, id in ipairs(Pen.COMMON[Pen.periodName(index)] or {}) do pool[#pool + 1] = { species = id } end
    pool = kept(pool)
  end
  if #pool == 0 then return nil end
  local pick = pool[hash(h, 1) % #pool + 1]
  local level = (tonumber(env.baseLevel) or 5) + hash(h, 2) % Pen.LEVEL_SPREAD
  local shinyOdds = tonumber(env.odds and env.odds.shiny) or 512
  local shiny = hash(h, 3) % shinyOdds == 0
  if not shiny and env.shinyOption ~= nil then
    shiny = Options().extraShiny(env.shinyOption, function(n) return hash(h, 4) % n end) and true or false
  end
  return {
    species = pick.species, form = pick.form, level = math.max(2, math.min(100, level)),
    shiny = shiny, rare = rare or nil, hidden = pick.hidden,
  }
end

-- The arrivals due since the last part of the day handled, up to `now`
-- (a period index).  Returns how many came.  `env` as Pen.draw's, honey
-- read from the record (each arrival takes one off it).
function Pen.update(save, now, env)
  local pen = Pen.record(save)
  -- SHINY ODDS "always": the ones already in the pen are shiny too.
  if env and env.shinyOption == "always" then
    for _, v in ipairs(pen.visitors) do v.shiny = true end
  end
  local wrap = Pen.DAY_WRAP * 3
  local last = tonumber(pen.last)
  local due
  if last == nil then
    due = 1
  else
    due = (now - last) % wrap
  end
  if due <= 0 then return 0 end
  -- Only the last three can still be in the pen.
  if due > Pen.MAX then due = Pen.MAX end
  local came = 0
  for k = due - 1, 0, -1 do
    local index = (now - k) % wrap
    local e = {}
    for key, v in pairs(env or {}) do e[key] = v end
    local honey = Pen.honey(save)
    e.honey = honey and honey.kind or nil
    local v = Pen.draw(index, e)
    if v then
      if honey then
        honey.left = honey.left - 1
        if honey.left <= 0 then pen.honey = nil end
      end
      pen.count = pen.count + 1
      v.id = pen.count
      v.period = index
      Pen.arrive(pen, v)
      came = came + 1
    end
  end
  pen.last = now
  return came
end

-- Puts a visitor in a free cell, or in the place of the one that came first.
function Pen.arrive(pen, v)
  local used = {}
  for _, o in ipairs(pen.visitors) do used[o.cell] = true end
  for cell = 1, Pen.MAX do
    if not used[cell] then
      v.cell = cell
      pen.visitors[#pen.visitors + 1] = v
      return v
    end
  end
  local oldest = 1
  for i, o in ipairs(pen.visitors) do
    if (tonumber(o.id) or 0) < (tonumber(pen.visitors[oldest].id) or 0) then oldest = i end
  end
  v.cell = pen.visitors[oldest].cell
  pen.visitors[oldest] = v
  return v
end

function Pen.visitorAt(save, cell)
  for i, v in ipairs(Pen.record(save).visitors) do
    if v.cell == cell then return v, i end
  end
  return nil
end

function Pen.leave(save, cell)
  local pen = Pen.record(save)
  for i, v in ipairs(pen.visitors) do
    if v.cell == cell then table.remove(pen.visitors, i) return v end
  end
  return nil
end

-- The DVs of a visitor's battle mon: `perfect` random stats at 15, the
-- shininess drawn on arrival, the hidden ability when the stage gives it.
-- `random(n)` -> 0..n-1.
Pen.STATS = { "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }
function Pen.applyDVs(dvs, v, perfect, abilities, random)
  if type(dvs) ~= "table" or type(v) ~= "table" then return dvs end
  random = random or function(n) return math.random(0, n - 1) end
  local open = {}
  for _, key in ipairs(Pen.STATS) do open[#open + 1] = key end
  for _ = 1, math.min(#open, tonumber(perfect) or 0) do
    local i = random(#open) + 1
    dvs[open[i]] = 15
    table.remove(open, i)
  end
  if dvs.specialAttack ~= nil and dvs.special ~= nil then dvs.special = dvs.specialAttack end
  dvs.shiny = v.shiny and true or false
  if v.hidden and type(abilities) == "table" and abilities[3] then dvs.abilitySlot = 3 end
  return dvs
end

function Pen.agendaRow(save)
  if not Pen.shown(save) then return nil end
  local n = #Pen.record(save).visitors
  if n == 0 then return nil end
  return { icon = "ball", title = "Wild Pokémon", detail = ("%d in your garden"):format(n), map = House().TOWN }
end

-- ------------------------------------------------------------ the sign

-- The sign outside the gate (docs/dev/garden-pen-plan.md, decision 16):
-- in the yard's grass west of the pen, read from the gate's path.
Pen.SIGN = { 13, 10 }
Pen.SIGN_SCRIPT = "cart:gardenpen:sign"
Pen.SIGN_TEXT = "The garden pen:\nwho may visit."
Pen.COMMON_LABELS = { { "MORN", "Morning and day" }, { "NITE", "Night" } }

-- The list's rows, in its order: the common ones by the part of the day,
-- then each stage.  A row is { label, locked, rare, hidden, honey, mons }
-- (`honey`: the group honey on the tree draws this stage's); a mon
-- { species, form, seen }.  `opts`: progress (Pen.progress), chosen (the
-- player's starter), seen(species, form), honey (the kind on the tree).
function Pen.listRows(opts)
  opts = opts or {}
  local seen = opts.seen or function() return false end
  local function mons(list)
    local out = {}
    for _, e in ipairs(list) do
      out[#out + 1] = { species = e.species, form = e.form, seen = seen(e.species, e.form) and true or false }
    end
    return out
  end
  local rows = {}
  for _, c in ipairs(Pen.COMMON_LABELS) do
    local list = {}
    for _, id in ipairs(Pen.COMMON[c[1]] or {}) do list[#list + 1] = { species = id } end
    rows[#rows + 1] = { key = c[1], label = c[2], mons = mons(list) }
  end
  local reached = Pen.reached(opts.progress)
  local honeyed = {}
  local honey = Pen.HONEY_BY_KEY[opts.honey or ""]
  for _, k in ipairs(honey and honey.stages or {}) do honeyed[k] = true end
  for _, stage in ipairs(Pen.STAGES) do
    local locked = not reached[stage.key]
    rows[#rows + 1] = { key = stage.key, label = stage.label, locked = locked, rare = true,
      hidden = stage.hidden or nil, honey = (honeyed[stage.key] and not locked) or nil,
      mons = locked and {} or mons(Pen.stageList(stage, opts.chosen)) }
  end
  return rows
end

-- The chances' line: "Rare 10%  Shiny 1/512".
function Pen.oddsText(save, honey)
  local o = Pen.odds(save)
  local rare = Pen.rareChance(o, honey)
  local text = ("Rare %d%%  Shiny 1/%d"):format(rare, o.shiny)
  if o.label then text = o.label .. "  " .. text end
  return text
end

-- The progress for Pen.reached from a save; `events(n)` reads an event.
function Pen.progress(save)
  local function count(set)
    local n = 0
    for _, v in pairs(type(set) == "table" and set or {}) do if v then n = n + 1 end end
    return n
  end
  local player = type(save) == "table" and save.player or {}
  return {
    johto = count(player.badges), kanto = count(player.kantoBadges),
    league = DailyObjects().hofEntered(save),
    red = type(save) == "table" and save.gleamingRedBeaten and true or false,
    summit = type(save) == "table" and type(save.gleamingFinale) == "table" and save.gleamingFinale.won and true or false,
  }
end

-- The Johto starter the player took (Elm's ball's event), or nil.
function Pen.chosenStarter(events)
  if not events then return nil end
  for _, id in ipairs(Pen.JOHTO_STARTERS) do
    local n = Pen.STARTER_EVENTS[id]
    if n and events(n) then return id end
  end
  return nil
end

-- ------------------------------------------------------------ the objects

Pen.state = {}

-- The arrivals due now, for the game in play.
function Pen.refresh(game)
  local save = game and game.save
  if not Pen.shown(save) then return 0 end
  local data = game.data
  local enc = Pen.state.encounters or {}
  local badges = 0
  local p = Pen.progress(save)
  badges = p.johto + p.kanto
  local base = enc.badgeBaseLevels and (enc.badgeBaseLevels[math.min(badges, 16)] or enc.badgeBaseLevels[0]) or 5
  local events = game.world and game.world.events
  local okC, BugContest = pcall(require, "src.core.gen2.BugContest")
  local now = okC and BugContest.now and BugContest.now() or { day = 0, hour = 12 }
  return Pen.update(save, Pen.periodIndex(now.day, now.hour), {
    tid = DailyObjects().trainerId(save), odds = Pen.odds(save),
    shinyOption = Options().get(save, "shinyOdds"),
    reached = Pen.reached(p), chosen = Pen.chosenStarter(events and function(n) return events:get(n) end),
    baseLevel = base,
    known = function(id) return data and data.pokemon and data.pokemon[id] ~= nil end,
  })
end

-- The DailyObjects provider.
function Pen.objects(world, mapId)
  local game = world and world.game
  local save = game and game.save
  if mapId ~= House().YARD or not Pen.shown(save) then return nil end
  Pen.refresh(game)
  local pokemon = game.data and game.data.pokemon or {}
  local out = {}
  for _, v in ipairs(Pen.record(save).visitors) do
    local def = pokemon[v.species]
    local cell = Pen.CELLS[v.cell]
    if def and def.index and cell then
      local o = DailyObjects().object({ x = cell[1], y = cell[2], sprite = "SPRITE_MON_ICON", movement = "POKEMON",
        scriptKey = Pen.SCRIPT .. v.cell, monIcon = { species = def.index, form = 0 }, tag = Pen.TAG })
      o.cartMon = { species = v.species, form = v.form, shiny = v.shiny }
      o.cartWander = { cell[3] or 0, cell[4] or 0 }
      out[#out + 1] = o
    end
  end
  return out
end

-- ------------------------------------------------------------ the scene

-- The scene of the pen's cell `cell`.  `env`: save, speciesIndex(id),
-- speciesName(id), level(v) -> level, perfect.
function Pen.scene(vm, run, env, cell)
  local v = Pen.visitorAt(env.save, cell)
  local index = v and env.speciesIndex(v.species)
  if not index then vm:showRaw(Pen.TEXT.gone) return "gone" end
  run("cry", { id = index, species = index, args = { index }, engineSpecies = true })
  vm:showRaw(Pen.TEXT.meet:format(env.speciesName(v.species)))
  run("closetext", {})
  local level = env.level and env.level(v) or v.level
  -- Lyra's pen tip is found (Tips.lua).
  pcall(function() require(ROOT .. "Tips").use(env.save, "pen") end)
  Pen.state.pending = { species = v.species, visitor = v, perfect = env.perfect }
  Pen.state.battle = true
  if env.pendForm then env.pendForm(v.species, v.form or false) end
  run("loadwildmon", { species = index, level = level, args = { index, level }, engineSpecies = true })
  run("startbattle", {})
  Pen.state.battle = nil
  Pen.state.pending = nil
  if vm.aborted then return "lost" end
  local outcome = vm.battleOutcome
  run("reloadmapafterbattle", {})
  if outcome == "caught" or outcome == "win" then
    Pen.leave(env.save, cell)
    if not vm.aborted then run("disappear", { object = 0xfe }) end
    return outcome
  end
  return tostring(outcome or "lost")
end

-- The pen's looks for its level (Tilesets.PEN_LEVELS): the blocks a level
-- recomposes, as { blockX, blockY, id }; none at the base.
function Pen.levelBlocks(level)
  local Tilesets = require(ROOT .. "Tilesets")
  local out = {}
  if (level or 1) < 2 then return out end
  for i, b in ipairs(Tilesets.PEN_LEVEL_BLOCKS) do
    out[#out + 1] = { b[1], b[2], Tilesets.penLevelId(level, i) }
  end
  return out
end

-- The yard as loaded: the pen's blocks for its level.  Returns the level.
function Pen.dress(world)
  local game = world and world.game
  local map = world and world.map
  if not (map and map.id == House().YARD and game and House().owned(game.save)) then return nil end
  local level = Pen.level(game.save)
  for _, b in ipairs(Pen.levelBlocks(level)) do world:changeBlock(b[1], b[2], b[3]) end
  return level
end

-- The sign: its line, then the list over the yard until A or B.
function Pen.signScene(g, vm, link, next, ctx, cache)
  local S = require("src.script.gen2.Specials").shared
  local function run(op, row)
    row.op = op
    return link.call(next, ctx, op, row.args or {}, row)
  end
  vm:showRaw(Pen.SIGN_TEXT)
  if not (g.stack and cache) then return nil end
  local PenList = require(ROOT .. "ui.PenList")
  Pen.state.listCtx = Pen.state.listCtx or require(ROOT .. "ui.Party").context(cache)
  local save = g.save
  local okF, DexForms = pcall(require, ROOT .. "DexForms")
  local DexNav = require(ROOT .. "DexNav")
  local events = g.world and g.world.events
  local rows = Pen.listRows({
    progress = Pen.progress(save),
    chosen = Pen.chosenStarter(events and function(n) return events:get(n) end),
    honey = (Pen.honey(save) or {}).kind,
    seen = function(species, form)
      if form and okF and DexForms.status then return DexForms.status(save, species, form) ~= nil end
      return DexNav.isSeen(save, species)
    end,
  })
  local function name(m)
    local def = g.data.pokemon and g.data.pokemon[m.species]
    local n = (def and def.name) or tostring(m.species)
    return require(ROOT .. "ui.GuestBook").mixed(n)
  end
  run("closetext", {})
  S.block(vm, function(done)
    local list
    list = PenList.new(Pen.state.listCtx, g, {
      rows = rows, odds = Pen.oddsText(save, Pen.honey(save)), names = name,
      onClose = function()
        if g.stack:top() == list then g.stack:pop() end
        Pen.state.screen = nil
        done(true)
      end,
    })
    Pen.state.screen = list
    g.stack:push(list)
  end)
  return rows
end

function Pen.apply(mod, link, Log, cache, Identity)
  local game = mod.game
  local data = game and game.data
  if data and data.gen2Scripts then
    for i = 1, Pen.MAX do
      data.gen2Scripts[Pen.SCRIPT .. i] = {
        { op = "opentext" }, { op = Pen.OP, cell = i }, { op = "closetext" }, { op = "end" },
      }
    end
  end
  if data and data.gen2Scripts then
    data.gen2Scripts[Pen.SIGN_SCRIPT] = {
      { op = "opentext" }, { op = Pen.OP, sign = true }, { op = "closetext" }, { op = "end" },
    }
  end
  local yard = data and data.gen2Maps and data.gen2Maps[House().YARD]
  if yard then
    yard.bgEvents = yard.bgEvents or {}
    local have = false
    for _, e in ipairs(yard.bgEvents) do if e.scriptKey == Pen.SIGN_SCRIPT then have = true end end
    if not have then
      yard.bgEvents[#yard.bgEvents + 1] = { x = Pen.SIGN[1], y = Pen.SIGN[2], event = "BGEVENT_READ", kind = 0,
        scriptKey = Pen.SIGN_SCRIPT }
    end
  end
  local okE, enc = pcall(function() return cache:data("encounters") end)
  Pen.state.encounters = okE and type(enc) == "table" and enc or {}
  DailyObjects().install()
  DailyObjects().register(Pen.TAG, Pen.objects)
  if mod.events then
    mod.events:on("map.entered", function()
      local g = mod.game
      Pen.state.dressed = Pen.dress(g and g.world)
    end)
  end
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function(save)
    return { you = { Pen.agendaRow(save) } }
  end
  -- The visitor's DVs, shininess and ability on the one wild mon the
  -- scene loads.
  if Identity and Identity.state then
    local wildBonus = Identity.state.wildBonus
    Identity.state.wildBonus = function(species, dvs, opts, save)
      local b = wildBonus and wildBonus(species, dvs, opts, save)
      local p = Pen.state.pending
      if p and p.species == species then
        Pen.state.pending = nil
        local def = Identity.state.species and Identity.state.species[species]
        Pen.applyDVs(dvs, p.visitor, p.perfect, def and def.abilities)
      end
      return b
    end
  end
  -- The Nuzlocke: the pen is a place of its own.
  local okN, Nuzlocke = pcall(require, ROOT .. "Nuzlocke")
  if okN and Nuzlocke.mapKey and not Nuzlocke.cartPenWrapped then
    Nuzlocke.cartPenWrapped = true
    local mapKey = Patch.original(Nuzlocke, "mapKey")
    Patch.wrap(Nuzlocke, "mapKey", function(mapId, ...)
      if Pen.state.battle then return Pen.NUZLOCKE_KEY end
      return mapKey(mapId, ...)
    end)
  end
  if link and link.OWN then
    link.OWN[Pen.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      if vm and g and g.save and cmd and cmd.sign then
        Pen.state.list = Pen.signScene(g, vm, link, next, ctx, cache)
        return nil
      end
      if not (vm and g and g.save and cmd and cmd.cell) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local Scaling = require(ROOT .. "battle.Scaling")
      local Forms = require(ROOT .. "Forms")
      Pen.state.last = Pen.scene(vm, run, {
        save = g.save,
        perfect = Pen.odds(g.save).perfect,
        speciesIndex = function(id)
          local def = g.data.pokemon and g.data.pokemon[id]
          return def and def.index
        end,
        speciesName = function(id)
          local def = g.data.pokemon and g.data.pokemon[id]
          return (def and def.name) or tostring(id)
        end,
        level = function(v)
          local ref = Scaling.state and Scaling.state.wildReference and Scaling.state.wildReference()
          if ref and Scaling.wildLevel then return Scaling.wildLevel(v.level, v.level, ref) end
          return v.level
        end,
        pendForm = function(species, form) Forms.pend(species, form) end,
      }, cmd.cell)
      return nil
    end
  end
  if Log then Log.say("garden pen: up to %d wild Pokemon in the house's yard", Pen.MAX) end
  return true
end

return Pen
