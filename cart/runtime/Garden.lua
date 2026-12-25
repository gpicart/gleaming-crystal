-- The house's garden.
--
-- Not Polished's: the cart's.  Eight plots in the house's yard (House.lua,
-- CART_HOUSE_YARD; on the south row of Cherrygrove's flower field until
-- house-yard-plan.md), usable once the house is owned:
--
--   * A on an empty plot: "Plant something?", then a Berry from the bag's
--     Berries pocket or an Apricorn from the Apricorn Box; one is taken and
--     planted;
--   * the plot is ripe from the next day (the day counter, the engine's
--     monotone wCurDay: the bed, which moves the hour only, does not ripen
--     it).  A picks it: 3 to 5 of what was planted, by the hash of the day
--     planted, the plot and the trainer ID, one more if watered; the plot is
--     empty again.  A full bag (or a full Apricorn Box) leaves the fruit on
--     the tree;
--   * A on a growing plot with the Squirtbottle: "Water it?", once per
--     planting;
--   * the AGENDA's YOU page: `Garden: 3 ripe`, else `Garden: 5 growing`.
--
-- The gardener (docs/dev/house-life-plan.md, decisions 5 and 6; the
-- GARDENER upgrade, HouseServices.lua): a person by the field
-- (Garden.GARDENER).  He does the round, not the growing:
--
--   * each day he waters every growing plot.  A plot grows on the day it
--     is planted only (ripe from the next), so a plot planted on a day he
--     was already hired counts as watered (save.gleamingHouse.gardenerDay,
--     the first day the yard was loaded with him hired);
--   * talking to him picks every ripe plot at once (Berries into the bag,
--     Apricorns into the Apricorn Box; what does not fit stays on its
--     tree) and, with YES, plants each picked plot again with one of its
--     own fruit.  A plot still gives one harvest a planting and still waits
--     when ripe: days away pile nothing up.
--
-- The plots are objects of the cart's (DailyObjects), one per plot while the
-- house is owned, on the fruit tree sheets (FruitTrees.lua): a mound of
-- soft soil for an empty plot, the small tree while it grows, the tree with its fruit
-- when ripe.  The ROM's fruit tree flags and the daily missions know nothing
-- of them.  save.gleamingHouse.plots[i] = { item, apricorn, day, watered }.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Garden"):gsub("Garden$", "")

local Garden = {}

Garden.OP = "cart_garden"
Garden.SCRIPT = "cart:garden:"
Garden.TAG = "garden"
-- The plots, berry trees in the yard's tilled field (Tilesets.lua's $100,
-- $101), the way a Harvest Moon field is laid (gpicart, 2026-11-18/19):
-- the field's top and bottom rows, six trees each, a free cell between
-- two trees so they stand evenly apart, with two tilled rows between the
-- rows to walk in.  Every tree is picked from any side.  The first eight
-- are the four west trees of each row; the GARDEN upgrade
-- (HouseServices.lua) adds the last four, two at each row's east end, so
-- both rows always hold as many.  The numbers are the save's
-- (save.gleamingHouse.plots[i]), so what is planted stays planted wherever
-- the plots stand.
Garden.CELLS = {
  { 9, 12 }, { 11, 12 }, { 13, 12 }, { 15, 12 },
  { 9, 15 }, { 11, 15 }, { 13, 15 }, { 15, 15 },
  { 17, 12 }, { 19, 12 }, { 17, 15 }, { 19, 15 },
}
Garden.PLOTS = 8
Garden.MAX_PLOTS = #Garden.CELLS
Garden.MIN, Garden.MAX = 3, 5
Garden.SALT = 53
Garden.APRICORNS = { "RED_APRICORN", "BLU_APRICORN", "YLW_APRICORN", "GRN_APRICORN",
  "WHT_APRICORN", "BLK_APRICORN", "PNK_APRICORN" }
Garden.APRICORN_NAMES = { "Red Apricorn", "Blue Apricorn", "Yellow Apricorn", "Green Apricorn",
  "White Apricorn", "Black Apricorn", "Pink Apricorn" }

Garden.TEXT = {
  notOwned = "Soft soil. It\nbelongs to the\vhouse for sale.",
  plant = "Soft soil.\nPlant something?",
  which = "Plant what?",
  none = "There's nothing\nto plant.",
  planted = "%s planted\nthe %s!",
  growing = "The %s\nis growing.",
  water = "The %s\nis growing.\vWater it?",
  watered = "%s watered\nthe %s.",
  picked = "%s picked\n%d %s!",
  full = "There's no room\nfor it. The fruit\vstays on the\ntree.",
}
Garden.KINDS = { "BERRY", "APRICORN", "CANCEL" }

-- The gardener: on the grass west of the field's top row, facing it.
Garden.GARDENER = { x = 8, y = 11, sprite = "SPRITE_GRAMPS", movement = "STANDING_DOWN" }
Garden.GARDENER_SCRIPT = "cart:garden:gardener"
Garden.GARDENER_TEXT = {
  hello = "Morning! I gave\nevery sapling a\vgood drink today.",
  none = "Nothing's ripe\nyet. Patience is\vhalf of gardening!",
  picked = "I picked what was\nripe for you!\f%s",
  pickedList = "I picked what was\nripe for you!",
  full = "Your bag's full,\nso some fruit\vstays on the\ntrees.",
  replant = "Shall I plant\nthem again, one\vof each fruit?",
  replanted = "Done! They'll be\nripe tomorrow.",
  short = "Some had no fruit\nleft to plant.",
  bye = "Come by tomorrow!",
}

local function House() return require(ROOT .. "House") end
local function DailyObjects() return require(ROOT .. "DailyObjects") end

function Garden.cell(i)
  local c = Garden.CELLS[i]
  if not c then return nil end
  return c[1], c[2]
end

-- How many plots `save`'s garden has: 8, or 12 with the upgrade.
function Garden.count(save)
  local ok, Services = pcall(require, ROOT .. "HouseServices")
  if ok and Services.has(save, "garden") then return Garden.MAX_PLOTS end
  return Garden.PLOTS
end

-- The plot `i` of `save` (nil when empty).
function Garden.plot(save, i)
  local plots = House().record(save).plots
  local p = plots[i]
  if type(p) == "table" and p.item then return p end
  return nil
end

-- "empty", "growing" or "ripe" on `today`.
function Garden.status(plot, today)
  if not plot then return "empty" end
  if (today or 0) > (plot.day or 0) then return "ripe" end
  return "growing"
end

-- Whether the gardener is hired, and the day his rounds began (nil until
-- the yard was loaded with him hired; `today` sets it then).
function Garden.gardenerDay(save, today)
  local ok, Services = pcall(require, ROOT .. "HouseServices")
  if not (ok and Services.has(save, "gardener")) then return nil end
  local rec = House().record(save)
  if rec.gardenerDay == nil and today then rec.gardenerDay = today end
  return rec.gardenerDay
end

-- Whether `plot` was watered: by the Squirtbottle, or by the gardener's
-- round on the day it was planted.
function Garden.watered(save, plot)
  if not plot then return false end
  if plot.watered then return true end
  local day = Garden.gardenerDay(save)
  return day ~= nil and day <= (plot.day or 0)
end

-- The yield of `plot` (planted on plot.day) in slot `i` for trainer `tid`;
-- `save` counts the gardener's watering.
function Garden.yield(plot, i, tid, save)
  if not plot then return 0 end
  local h = require(ROOT .. "challenge.Generated").hash(plot.day or 0, i, tid or 0, Garden.SALT)
  local n = Garden.MIN + h % (Garden.MAX - Garden.MIN + 1)
  if plot.watered or (save and Garden.watered(save, plot)) then n = n + 1 end
  return n
end

-- The apricorn index of a plot's item, or nil.
local function apricornIndex(item)
  for k, id in ipairs(Garden.APRICORNS) do if id == item then return k end end
end

-- The gardener's round of picking: every ripe plot at once.  `env`:
-- today, tid, addBerry(id, qty) -> bool, addApricorn(n, qty) -> bool.
-- Answers { { plot, item, apricorn, n } } picked (the plots cleared) and
-- whether something stayed on its tree.
function Garden.pickAll(save, env)
  local picked, full = {}, false
  for i = 1, Garden.count(save) do
    local plot = Garden.plot(save, i)
    if Garden.status(plot, env.today) == "ripe" then
      local n = Garden.yield(plot, i, env.tid, save)
      local ok
      if plot.apricorn then
        local idx = apricornIndex(plot.item)
        ok = idx and env.addApricorn(idx, n)
      else
        ok = env.addBerry(plot.item, n)
      end
      if ok then
        picked[#picked + 1] = { plot = i, item = plot.item, apricorn = plot.apricorn, n = n }
        Garden.clear(save, i)
      else
        full = true
      end
    end
  end
  return picked, full
end

-- Plants each picked plot again with one of its own fruit.  `env`:
-- today, count(item, apricorn) -> how many are held, take(item, apricorn).
-- Answers how many were planted and how many had no fruit left.
function Garden.replant(save, picked, env)
  local planted, short = 0, 0
  for _, p in ipairs(picked) do
    if Garden.plot(save, p.plot) == nil and (env.count(p.item, p.apricorn) or 0) > 0 then
      env.take(p.item, p.apricorn)
      Garden.plant(save, p.plot, p.item, p.apricorn, env.today)
      planted = planted + 1
    else
      short = short + 1
    end
  end
  return planted, short
end

-- What was picked, a row a kind in the order first picked: { item,
-- apricorn, n (the Apricorn's number), name, count }.  `env`: itemName,
-- apricornName.
function Garden.pickedRows(picked, env)
  local rows, byItem = {}, {}
  for _, p in ipairs(picked) do
    local row = byItem[p.item]
    if not row then
      row = { item = p.item, apricorn = p.apricorn and true or false, n = p.apricorn and apricornIndex(p.item) or nil,
        name = Garden.name(p, env), count = 0 }
      byItem[p.item] = row
      rows[#rows + 1] = row
    end
    row.count = row.count + p.n
  end
  return rows
end

-- What was picked, in words, a kind a line ("8 Oran Berries"), two lines
-- a page (without the list's window).  `env`: itemName, apricornName,
-- plural.
function Garden.pickedWords(picked, env)
  local text = ""
  for k, row in ipairs(Garden.pickedRows(picked, env)) do
    if k > 1 then text = text .. (k % 2 == 0 and "\n" or "\f") end
    text = text .. ("%d %s"):format(row.count, env.plural(row.name, row.count))
  end
  return text
end

-- The gardener's talk.  `env`: Garden.pickAll's and Garden.replant's, the
-- names', yesNo(text).  Answers "none", "picked", "replanted".
function Garden.talkGardener(vm, env)
  local T = Garden.GARDENER_TEXT
  local save = env.save
  local picked, full = Garden.pickAll(save, env)
  if #picked == 0 then
    vm:showRaw(full and T.full or T.none)
    return full and "full" or "none"
  end
  if env.sfx then env.sfx("Sfx_Item") end
  -- The list's window with each kind's icon (ui/HarvestList.lua), else
  -- the words.
  if env.showPicked then
    env.showPicked(T.pickedList, Garden.pickedRows(picked, env))
  else
    vm:showRaw(T.picked:format(Garden.pickedWords(picked, env)))
  end
  if full then vm:showRaw(T.full) end
  if not env.yesNo(T.replant) then
    vm:showRaw(T.bye)
    return "picked"
  end
  local planted, short = Garden.replant(save, picked, env)
  if planted > 0 and env.sfx then env.sfx("Sfx_GrassRustle") end
  if short > 0 then vm:showRaw(T.short) end
  vm:showRaw(planted > 0 and T.replanted or T.bye)
  return planted > 0 and "replanted" or "picked"
end

function Garden.plant(save, i, item, apricorn, today)
  House().record(save).plots[i] = { item = item, apricorn = apricorn and true or false, day = today, watered = false }
  -- Lyra's garden tip is found (Tips.lua).
  pcall(function() require(ROOT .. "Tips").use(save, "garden") end)
end

function Garden.water(save, i)
  local p = Garden.plot(save, i)
  if not p or p.watered then return false end
  p.watered = true
  return true
end

function Garden.clear(save, i) House().record(save).plots[i] = nil end

-- The counts for the AGENDA: ripe, growing.
function Garden.counts(save, today)
  local ripe, growing = 0, 0
  for i = 1, Garden.count(save) do
    local s = Garden.status(Garden.plot(save, i), today)
    if s == "ripe" then ripe = ripe + 1 elseif s == "growing" then growing = growing + 1 end
  end
  return ripe, growing
end

-- The YOU page's row, or nil.
function Garden.agendaRow(save, today)
  if not (House().owned(save) and House().on(save)) then return nil end
  local ripe, growing = Garden.counts(save, today)
  local town = House().TOWN
  if ripe > 0 then
    return { icon = "sprout", title = "Garden", detail = ("%d ripe"):format(ripe), count = ripe, map = town }
  end
  if growing > 0 then
    return { icon = "sprout", title = "Garden", detail = ("%d growing"):format(growing), map = town }
  end
  return nil
end

-- The sheet a plot wears.
function Garden.sprite(plot, today)
  local FruitTrees = require(ROOT .. "FruitTrees")
  local s = Garden.status(plot, today)
  if s == "empty" then return FruitTrees.spriteName("SOIL") end
  if s == "growing" then return FruitTrees.spriteName("GROWING") end
  return FruitTrees.spriteName(plot.apricorn and "GARDEN_APRICORN" or "GARDEN_BERRY")
end

-- The DailyObjects provider: the plots in the yard while owned.
function Garden.objects(world, mapId)
  local game = world and world.game
  local save = game and game.save
  if mapId ~= House().YARD or not (House().owned(save) and House().on(save)) then return nil end
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local today = DailyObjects().today()
  local out = {}
  for i = 1, Garden.count(save) do
    local x, y = Garden.cell(i)
    local sprite = Garden.sprite(Garden.plot(save, i), today)
    -- palette 0: no override, so each sheet wears its own palette (the
    -- soil's brown, the trees' green) as Garden.dress swaps them.
    local o = DailyObjects().object({ x = x, y = y, sprite = sprite, movement = "STILL", palette = 0,
      scriptKey = Garden.SCRIPT .. i, tag = Garden.TAG }, sprites)
    o.cartGardenPlot = i
    out[#out + 1] = o
  end
  -- The gardener, once hired; his rounds count from the first day the yard
  -- is loaded with him.
  if Garden.gardenerDay(save, today) then
    local G = Garden.GARDENER
    out[#out + 1] = DailyObjects().object({ x = G.x, y = G.y, sprite = G.sprite, movement = G.movement,
      scriptKey = Garden.GARDENER_SCRIPT, tag = Garden.TAG }, sprites)
  end
  return out
end

-- Puts the right sheet on one plot's npc.
function Garden.dress(world, npc)
  local obj = npc and npc.def
  local i = obj and obj.cartGardenPlot
  if not i then return end
  local save = world.game and world.game.save
  local want = Garden.sprite(Garden.plot(save, i), DailyObjects().today())
  if npc.cartGardenShown == want then return end
  local def = world.sprites and world.sprites[want]
  if not def then return end
  npc.sprite = require("src.render.SpriteRenderer").new(def, npc.id)
  npc.cartGardenShown = want
  if world.applySpritePalette then world:applySpritePalette(npc) end
end

function Garden.refresh(world)
  for _, npc in ipairs(world and world.npcs or {}) do Garden.dress(world, npc) end
end

-- The name of what a plot holds.
function Garden.name(plot, env)
  if not plot then return "" end
  if plot.apricorn then
    for n, id in ipairs(Garden.APRICORNS) do
      if id == plot.item then return env.apricornName(n) end
    end
  end
  return env.itemName(plot.item)
end

-- The scene of plot `i`, inside its one-command script.  `env`: save,
-- today, tid, player, itemName(id), apricornName(n), yesNo(text),
-- choose(text, labels) -> row or 0, pickBerry() -> item id or nil,
-- apricorns() -> { {n, count} }, takeBerry(id), takeApricorn(n),
-- addBerry(id, qty) -> bool, addApricorn(n, qty) -> bool,
-- hasSquirtbottle(), sfx(name).
function Garden.scene(vm, env, i)
  local T = Garden.TEXT
  local save = env.save
  if not House().owned(save) then vm:showRaw(T.notOwned) return "notOwned" end
  local plot = Garden.plot(save, i)
  local status = Garden.status(plot, env.today)
  if status == "empty" then
    if not env.yesNo(T.plant) then return "no" end
    local apricorns = env.apricorns()
    local labels, kinds = { "BERRY" }, { "berry" }
    if #apricorns > 0 then labels[#labels + 1] = "APRICORN" kinds[#kinds + 1] = "apricorn" end
    labels[#labels + 1] = "CANCEL"
    local row = env.choose(T.which, labels)
    local kind = kinds[row]
    if kind == "berry" then
      local id = env.pickBerry()
      if not id then return "no" end
      env.takeBerry(id)
      Garden.plant(save, i, id, false, env.today)
    elseif kind == "apricorn" then
      local names = {}
      for k, a in ipairs(apricorns) do names[k] = env.apricornName(a.n):upper():sub(1, 12) end
      names[#names + 1] = "CANCEL"
      local pick = apricorns[env.choose(T.which, names)]
      if not pick then return "no" end
      env.takeApricorn(pick.n)
      Garden.plant(save, i, Garden.APRICORNS[pick.n], true, env.today)
    else
      return "no"
    end
    if env.sfx then env.sfx("Sfx_GrassRustle") end
    vm:showRaw(T.planted:format(env.player, Garden.name(Garden.plot(save, i), env)))
    return "planted"
  elseif status == "growing" then
    local name = Garden.name(plot, env)
    if Garden.watered(save, plot) or not env.hasSquirtbottle() then
      vm:showRaw(T.growing:format(name))
      return "growing"
    end
    if not env.yesNo(T.water:format(name)) then return "growing" end
    Garden.water(save, i)
    if env.sfx then env.sfx("Sfx_WaterGun") end
    vm:showRaw(T.watered:format(env.player, name))
    return "watered"
  end
  local n = Garden.yield(plot, i, env.tid, save)
  local ok
  if plot.apricorn then
    local idx
    for k, id in ipairs(Garden.APRICORNS) do if id == plot.item then idx = k end end
    ok = idx and env.addApricorn(idx, n)
  else
    ok = env.addBerry(plot.item, n)
  end
  if not ok then vm:showRaw(T.full) return "full" end
  local name = Garden.name(plot, env)
  Garden.clear(save, i)
  if env.sfx then env.sfx("Sfx_Item") end
  vm:showRaw(T.picked:format(env.player, n, env.plural(name, n)))
  return "picked"
end

Garden.state = {}

function Garden.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  if data and data.gen2Scripts then
    for i = 1, Garden.MAX_PLOTS do
      data.gen2Scripts[Garden.SCRIPT .. i] = {
        { op = "opentext" }, { op = Garden.OP, plot = i }, { op = "closetext" }, { op = "end" },
      }
    end
    data.gen2Scripts[Garden.GARDENER_SCRIPT] = {
      { op = "faceplayer" }, { op = "opentext" }, { op = Garden.OP, gardener = true }, { op = "closetext" },
      { op = "end" },
    }
  end
  DailyObjects().install()
  DailyObjects().register(Garden.TAG, Garden.objects)
  local World = require("src.world.gen2.World")
  local pooled = Patch.original(World, "pooledNpc")
  Patch.wrap(World, "pooledNpc", function(self, mapId, obj, ...)
    local npc = pooled(self, mapId, obj, ...)
    if npc and obj and obj.cartGardenPlot then Garden.dress(self, npc) end
    return npc
  end)
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function(save)
    return { you = { Garden.agendaRow(save, DailyObjects().today()) } }
  end
  local People = require(ROOT .. "GoldenrodPeople")
  local penv = People.env(mod)
  local Items = require(ROOT .. "Items")
  local ApricornBox = require(ROOT .. "ApricornBox")
  if link and link.OWN then
    link.OWN[Garden.OP] = function(_next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save and g.world and cmd and (cmd.plot or cmd.gardener)) then return nil end
      local S = require("src.script.gen2.Specials").shared
      local Bag = require("src.inventory.Bag")
      local save = g.save
      local function itemName(id)
        local def = g.data.items and (g.data.items[id] or g.data.items[Items.engineId(id)])
        return (def and def.name) or tostring(id)
      end
      local env = {
        save = save,
        today = DailyObjects().today(),
        tid = DailyObjects().trainerId(save),
        player = tostring((save.player or {}).name or "You"),
        itemName = itemName,
        apricornName = function(n)
          local Specials = require(ROOT .. "Specials")
          local names = Specials.state and Specials.state.apricornNames
          return (names and names[n]) or Garden.APRICORN_NAMES[n]
        end,
        plural = ApricornBox.plural,
        yesNo = function(text)
          S.showRawHeld(vm, text)
          return coroutine.yield({ kind = "yesorno" }) and true or false
        end,
        choose = function(text, labels)
          return S.block(vm, function(done) penv.menu(text, People.menuHeader(labels), done) end) or 0
        end,
        pickBerry = function()
          return S.block(vm, function(done)
            local Screens = require("src.ui.Screens")
            Screens.push(g, "Gen2PackMenu", {
              save = save, give = true, pocket = "BERRIES",
              onChoose = function(itemId)
                g.stack:pop()
                local def = g.data.items and g.data.items[itemId]
                if def and def.pocket == "BERRIES" then return done(itemId) end
                done(nil)
              end,
              onClose = function() g.stack:pop() done(nil) end,
            })
          end)
        end,
        apricorns = function() return ApricornBox.list(save) end,
        takeBerry = function(id) Bag.remove(save, id, 1, g.data) end,
        takeApricorn = function(n) ApricornBox.take(save, n, 1) end,
        addBerry = function(id, qty) return Bag.add(save, id, qty, g.data) end,
        addApricorn = function(n, qty) return ApricornBox.add(save, n, qty) end,
        hasSquirtbottle = function() return penv.count("SQUIRTBOTTLE") > 0 end,
        sfx = function(name) penv.sfx(name) end,
      }
      env.showPicked = function(text, rows)
        local Specials = require(ROOT .. "Specials")
        local Pack = require(ROOT .. "ui.Pack")
        local ItemIcon = require(ROOT .. "ui.ItemIcon")
        local function icon(row, x, y)
          if row.apricorn then
            if row.n then Specials.apricornIcon(row.n, x, y) end
            return
          end
          local def = g.data.items and (g.data.items[row.item] or g.data.items[Items.engineId(row.item)])
          if def and Pack.icon then Pack.icon(def, x, y, ItemIcon.WHITE) end
        end
        S.block(vm, function(done)
          local TextBox = require("src.render.TextBox")
          local box = TextBox.new(g, text, nil, { instant = true, stay = {} })
          g.stack:push(box)
          if g.world then g.world.lastText = text end
          local HarvestList = require(ROOT .. "ui.HarvestList")
          g.stack:push(HarvestList.new(g, { rows = rows, icon = icon, onDone = function()
            if g.stack:top() == box then g.stack:pop() end
            done(true)
          end }))
        end)
      end
      env.count = function(item, apricorn)
        if apricorn then
          local idx = apricornIndex(item)
          for _, a in ipairs(ApricornBox.list(save)) do if a.n == idx then return a.count end end
          return 0
        end
        return tonumber((save.inventory or {})[item]) or 0
      end
      env.take = function(item, apricorn)
        if apricorn then return ApricornBox.take(save, apricornIndex(item), 1) end
        Bag.remove(save, item, 1, g.data)
      end
      if cmd.gardener then
        Garden.state.last = Garden.talkGardener(vm, env)
      else
        Garden.state.last = Garden.scene(vm, env, cmd.plot)
      end
      Garden.refresh(g.world)
      return nil
    end
  end
  if Log then Log.say("garden: %d plots in the house's yard", Garden.PLOTS) end
  return true
end

return Garden
