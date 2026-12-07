-- The house's lot.
--
-- Not Polished's: the cart's.  While the house (House.lua) is owned, up to
-- four Pokemon from the player's boxes stand in the house's yard
-- (CART_HOUSE_YARD, its east meadow; on the town's street east of the house
-- until house-yard-plan.md), drawn with their party icons (MonIconObjects):
--
--   * which: every boxed Pokemon but the eggs is ranked by the hash of the
--     day, the trainer ID and the Pokemon itself (its species, DVs and
--     original trainer), and the first four stand on the lot.  The ranking
--     is per Pokemon, so a reload keeps the day's four, and one withdrawn or
--     released is gone at the next load of the map without moving the
--     others (the fifth takes its place);
--   * talking: its cry and a line by its happiness (the Name Rater's bands);
--     the middle band's line follows the game's clock (GameClock.lua through
--     MapPalettes.clockDaytime), so nobody enjoys the sun at night;
--     Once a day each, a small gain of happiness (Polished's HAPPINESS_STEP
--     row, the smallest step), on the boxed Pokemon;
--   * the find: one of the day's four, by the hash, has found something: a
--     common Berry three days in four, else one of a few common items.
--     Once a day.  A full bag sends it to the PC.
--
-- Nothing on the AGENDA; nothing differs in a Nuzlocke (the lot's Pokemon
-- are the player's own, already caught).
--
-- Until 2026-11-18 the Pokemon left at the house's Day Care took the
-- lot's first cells; they now stand in the house's second basement, with
-- the Day Care (HouseDayCare.lua), and the lot is the boxes' alone.
--
-- save.gleamingDaily.lot = { talked = { [identity] = true }, found = true }
-- (Daily.lua clears it on a new day).
--
-- Mechanisms: objects through DailyObjects (SPRITE_MON_ICON, the alpha's
-- shape), a one-command script per cell, as the garden's plots.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseLot"):gsub("HouseLot$", "")

local Lot = {}

Lot.OP = "cart_house_lot"
Lot.SCRIPT = "cart:houselot:"
Lot.TAG = "houselot"
Lot.SALT = 59
Lot.FIND_SALT = 61
-- Their home cells in the yard, on the grass round the field, outside the
-- garden pen (GardenPen.lua; the one at (19, 11) moved to the path south
-- of the field when the pen's fence took its row).  Each home's box of two
-- cells round it (where they walk) keeps off the door and the two cells
-- under it and the pen's gate, and with one of them anywhere in its box
-- every tree stays reachable (tests/polished_cart_house_test.lua's layout
-- rules).
Lot.CELLS = { { 10, 9 }, { 12, 16 }, { 8, 14 }, { 18, 15 } }
Lot.RADIUS = 2
Lot.COUNT = #Lot.CELLS
-- The find: a Berry three days in four.
Lot.BERRIES = { "ORAN_BERRY", "PECHA_BERRY", "CHERI_BERRY", "CHESTO_BERRY", "RAWST_BERRY",
  "ASPEAR_BERRY", "PERSIM_BERRY", "LEPPA_BERRY", "SITRUS_BERRY" }
Lot.ITEMS = { "TINYMUSHROOM", "STARDUST", "SILVER_LEAF", "SWEET_HONEY" }
Lot.ITEM_ODDS = 4

Lot.TEXT = {
  happy = "%s looks\nso happy to\vsee you!",
  -- The middle band's line by the part of the day (kinda .. the period of
  -- MapPalettes.clockDaytime; plain kinda when there is none).
  kinda = "%s is\nenjoying the sun.",
  kindaMORN = "%s is\nenjoying the\vmorning sun.",
  kindaDAY = "%s is\nenjoying the sun.",
  kindaEVE = "%s is\nenjoying the\vevening breeze.",
  kindaNITE = "%s is\nenjoying the\vcool night air.",
  unhappy = "%s glances\nat you warily.",
  found = "Oh? %s\nfound something!",
  got = "%s received\n%s.",
  toPc = "%s was\nsent to the PC.",
  gone = "Nobody's there.",
}

local function House() return require(ROOT .. "House") end
local function DailyObjects() return require(ROOT .. "DailyObjects") end
local function hash(...) return require(ROOT .. "challenge.Generated").hash(...) end

-- ------------------------------------------------------------ the draw

-- A number for a Pokemon that does not change while it is boxed: its
-- species, DVs and original trainer.
function Lot.identity(mon)
  if type(mon) ~= "table" then return 0 end
  local h = 7
  for c in tostring(mon.species or ""):gmatch(".") do h = (h * 31 + c:byte()) % 1000003 end
  local dvs = type(mon.dvs) == "table" and mon.dvs or {}
  local keys = {}
  for k in pairs(dvs) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  for _, k in ipairs(keys) do h = (h * 31 + (tonumber(dvs[k]) or 0)) % 1000003 end
  if type(mon.dvs) == "number" then h = (h * 31 + mon.dvs) % 1000003 end
  h = (h * 31 + (tonumber(mon.otId) or 0)) % 1000003
  if mon.shiny then h = (h * 31 + 1) % 1000003 end
  return h
end

-- Every boxed Pokemon but the eggs: { { box, slot, mon, id } }.
function Lot.candidates(save)
  local out = {}
  local boxes = type(save) == "table" and save.boxes or nil
  if type(boxes) ~= "table" then return out end
  local Storage = require(ROOT .. "Storage")
  for box = 1, Storage.NUM_BOXES do
    for slot, mon in ipairs(type(boxes[box]) == "table" and boxes[box] or {}) do
      if type(mon) == "table" and mon.species and not mon.isEgg then
        out[#out + 1] = { box = box, slot = slot, mon = mon, id = Lot.identity(mon) }
      end
    end
  end
  return out
end

-- The day's Pokemon, at most Lot.COUNT, in their cells' order.
function Lot.pick(save, day, tid)
  local out = {}
  local list = Lot.candidates(save)
  for _, c in ipairs(list) do c.key = hash(day or 0, tid or 0, c.id, Lot.SALT) end
  table.sort(list, function(a, b)
    if a.key ~= b.key then return a.key < b.key end
    if a.box ~= b.box then return a.box < b.box end
    return a.slot < b.slot
  end)
  for i = 1, #list do
    if #out >= Lot.COUNT then break end
    out[#out + 1] = list[i]
  end
  return out
end

-- Which of `n` picks found something today (1..n), or nil for none.
function Lot.finder(n, day, tid)
  if (n or 0) < 1 then return nil end
  return hash(day or 0, tid or 0, Lot.FIND_SALT) % n + 1
end

-- What was found today.
function Lot.find(day, tid)
  local h = hash(day or 0, tid or 0, Lot.FIND_SALT, 2)
  if h % Lot.ITEM_ODDS == 0 then
    return Lot.ITEMS[math.floor(h / Lot.ITEM_ODDS) % #Lot.ITEMS + 1]
  end
  return Lot.BERRIES[math.floor(h / Lot.ITEM_ODDS) % #Lot.BERRIES + 1]
end

function Lot.daily(save)
  local d = DailyObjects().daily(save)
  if type(d.lot) ~= "table" then d.lot = {} end
  if type(d.lot.talked) ~= "table" then d.lot.talked = {} end
  return d.lot
end

-- The line for a happiness value.
function Lot.band(happiness)
  local Engine = require("src.core.gen2.Happiness")
  return Engine.raterBand(happiness or 0)
end

-- The line for a happiness value at `hour` (the game's clock when nil).
function Lot.line(happiness, hour)
  local band = Lot.band(happiness)
  if band ~= "kinda" then return Lot.TEXT[band] end
  local MapPalettes = require(ROOT .. "MapPalettes")
  return Lot.TEXT["kinda" .. MapPalettes.clockDaytime(hour)] or Lot.TEXT.kinda
end

-- ------------------------------------------------------------ the objects

function Lot.shown(save)
  return House().owned(save) and House().on(save)
end

-- The DailyObjects provider.
function Lot.objects(world, mapId)
  local game = world and world.game
  local save = game and game.save
  if mapId ~= House().YARD or not Lot.shown(save) then return nil end
  local pokemon = game.data and game.data.pokemon or {}
  local picks = Lot.pick(save, DailyObjects().today(), DailyObjects().trainerId(save))
  local out = {}
  for i, p in ipairs(picks) do
    local def = pokemon[p.mon.species]
    if def and def.index then
      local cell = Lot.CELLS[i]
      local o = DailyObjects().object({ x = cell[1], y = cell[2], sprite = "SPRITE_MON_ICON", movement = "POKEMON",
        scriptKey = Lot.SCRIPT .. i, monIcon = { species = def.index, form = 0 }, tag = Lot.TAG })
      o.cartLotId = p.id
      -- PR 2: they walk round their home cell (MonIconObjects.wander).
      o.cartWander = { Lot.RADIUS, Lot.RADIUS }
      out[#out + 1] = o
    end
  end
  Lot.state.picks = picks
  return out
end

-- ------------------------------------------------------------ the scene

-- The scene of the lot's cell `i`.  `env`: save, today, tid, player,
-- hour (nil: the game's clock), name(mon), cry(mon), itemName(id),
-- raise(mon) (the happiness step),
-- give(id) -> "bag" or "pc" or nil, sfx(name).
function Lot.scene(vm, env, i)
  local T = Lot.TEXT
  local picks = Lot.pick(env.save, env.today, env.tid)
  local p = picks[i]
  if not p then vm:showRaw(T.gone) return "gone" end
  local mon = p.mon
  local name = env.name(mon)
  if env.cry then env.cry(mon) end
  local daily = Lot.daily(env.save)
  -- Lyra's lot tip is found (Tips.lua).
  pcall(function() require(ROOT .. "Tips").use(env.save, "lot") end)
  local raised = false
  if not daily.talked[p.id] then
    daily.talked[p.id] = true
    if env.raise then env.raise(mon) end
    raised = true
  end
  vm:showRaw(Lot.line(mon.happiness, env.hour):format(name))
  if daily.found or Lot.finder(#picks, env.today, env.tid) ~= i then return raised and "raised" or "talked" end
  local id = Lot.find(env.today, env.tid)
  local where = env.give(id)
  if not where then return raised and "raised" or "talked" end
  daily.found = true
  if env.sfx then env.sfx("Sfx_Item") end
  vm:showRaw(T.found:format(name))
  vm:showRaw(T.got:format(env.player, env.itemName(id)))
  if where == "pc" then vm:showRaw(T.toPc:format(env.itemName(id))) end
  return "found:" .. id
end

Lot.state = {}

function Lot.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  if data and data.gen2Scripts then
    for i = 1, Lot.COUNT do
      data.gen2Scripts[Lot.SCRIPT .. i] = {
        { op = "faceplayer" }, { op = "opentext" }, { op = Lot.OP, cell = i }, { op = "closetext" }, { op = "end" },
      }
    end
  end
  DailyObjects().install()
  DailyObjects().register(Lot.TAG, Lot.objects)
  local Items = require(ROOT .. "Items")
  if link and link.OWN then
    link.OWN[Lot.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save and cmd and cmd.cell) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local Bag = require("src.inventory.Bag")
      local save = g.save
      local function itemName(id)
        local def = g.data.items and (g.data.items[Items.engineId(id)] or g.data.items[id])
        return (def and def.name) or tostring(id)
      end
      Lot.state.last = Lot.scene(vm, {
        save = save,
        today = DailyObjects().today(),
        tid = DailyObjects().trainerId(save),
        player = tostring((save.player or {}).name or "You"),
        -- The game's clock (GameClock.lua), as the palettes read it.
        hour = g.world and g.world.hour and g.world:hour() or nil,
        name = function(mon)
          local def = g.data.pokemon and g.data.pokemon[mon.species]
          return mon.nickname or (def and def.name) or tostring(mon.species)
        end,
        cry = function(mon)
          local def = g.data.pokemon and g.data.pokemon[mon.species]
          if def and def.index then run("cry", { id = def.index, species = def.index, args = { def.index }, engineSpecies = true }) end
        end,
        itemName = itemName,
        raise = function(mon) require("src.core.gen2.Happiness").change(mon, "STEP") end,
        give = function(id)
          local eid = Items.engineId(id)
          if not (g.data.items and g.data.items[eid]) then return nil end
          if Bag.add(save, eid, 1, g.data) then return "bag" end
          Bag.pcAdd(save, eid, 1, g.data)
          return "pc"
        end,
        sfx = function(name)
          local w = g.world
          if w and w.playSfxNamed then w:playSfxNamed(name) end
        end,
      }, cmd.cell)
      return nil
    end
  end
  if Log then Log.say("house lot: up to %d boxed Pokemon a day in the house's yard", Lot.COUNT) end
  return true
end

return Lot
