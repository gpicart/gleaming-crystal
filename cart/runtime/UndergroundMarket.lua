-- The Underground market.
--
-- Not Polished's: the cart's.  A seller in Goldenrod's Underground (the
-- shops' corridor, GOLDENROD_UNDERGROUND) with five rows a day, drawn from a
-- pool by the day number and the trainer ID (Outbreaks.hash), so a reload
-- does not reroll.  The shop is the engine's bargain shop flow (BargainShop:
-- the intro, the buy list, one of each, "sold out" for a row bought), with
-- the cart's lines, the cart's rows and the cart's record of what was sold
-- today (`save.gleamingMarket`), so the Underground's own bargain shop keeps
-- its flags.  The seller opens once the Radio Tower is cleared; before, he
-- says he is waiting for the Rockets to leave.
--
-- The pool: the items worth buying that no mart sells, at Polished's prices
-- (the evolution stones, the trade items Polished uses as stones, the
-- vitamins, PP Up and PP Max) and the cart's (Bottle Cap and Ability Cap
-- 10,000, Rare Candy 4,800).  No option.
--
-- Mechanisms: an object added to GOLDENROD_UNDERGROUND with a one-command
-- script (as GoldenrodPeople.lua adds its people), the script link's own
-- command, and MartMenu.new wrapped for the cart's rows and lines.
local GameClock = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".GameClock")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.UndergroundMarket"):gsub("UndergroundMarket$", "")

local Market = {}

Market.KEY = "gleamingMarket"
Market.ROWS = 5
Market.SALT = 900
Market.OP = "cart_market"
Market.SCRIPT = "cart:people:market"
Market.EVENT_CLEARED_RADIO_TOWER = 39
-- In the corridor below the counters, facing the passers-by.
Market.NPC = { map = "GOLDENROD_UNDERGROUND", x = 1, y = 23, sprite = "SPRITE_POKEFAN_M", movement = "STANDING_RIGHT" }

-- Polished's ids, with the cart's price where Polished's is not a buying
-- price (the caps sell to the shops for little) or not the tier's.
Market.POOL = {
  { "BOTTLE_CAP", 10000 }, { "ABILITY_CAP", 10000 }, { "RARE_CANDY", 4800 },
  { "PP_UP" }, { "PP_MAX" },
  { "HP_UP" }, { "PROTEIN" }, { "IRON" }, { "CARBOS" }, { "CALCIUM" }, { "ZINC" },
  { "FIRE_STONE" }, { "WATER_STONE" }, { "THUNDERSTONE" }, { "LEAF_STONE" }, { "MOON_STONE" },
  { "SUN_STONE" }, { "SHINY_STONE" }, { "DUSK_STONE" }, { "ICE_STONE" },
  { "DRAGON_SCALE" }, { "UPGRADE" }, { "DUBIOUS_DISC" }, { "PROTECTOR" }, { "ELECTIRIZER" },
  { "MAGMARIZER" }, { "RAZOR_CLAW" }, { "RAZOR_FANG" }, { "METAL_COAT" }, { "KINGS_ROCK" },
  { "OVAL_STONE" },
}

local function page(a, b) return { a, b } end
Market.TEXT = {
  closed = "Psst… I'll open\nmy stall once\vthose Rockets are\vgone from town.",
  intro = { page("Psst! Rare goods,", "new every day."), page("One of each, and", "no haggling!") },
  comeAgain = { page("New stock comes", "in tomorrow.") },
  thanks = { page("Pleasure doing", "business!") },
  soldOut = { page("That one's gone.", "Come back"), page("Come back", "tomorrow!") },
}

local function hash(...)
  return require(ROOT .. "Outbreaks").hash(...)
end

-- ------------------------------------------------------------ pure parts

-- The day's rows: { { item, price } } (Polished ids), ROWS distinct rows of
-- `pool` in the pool's order.  `priceOf(id)` answers Polished's price.
function Market.draw(day, trainerId, pool, priceOf)
  pool = pool or Market.POOL
  local left = {}
  for i = 1, #pool do left[i] = i end
  local picked = {}
  for i = 1, math.min(Market.ROWS, #pool) do
    local k = hash(day, trainerId, Market.SALT + i) % #left + 1
    picked[#picked + 1] = table.remove(left, k)
  end
  table.sort(picked)
  local rows = {}
  for _, i in ipairs(picked) do
    local row = pool[i]
    local price = row[2] or (priceOf and priceOf(row[1])) or 0
    rows[#rows + 1] = { item = row[1], price = price }
  end
  return rows
end

-- Today's record: { day, sold = { [engine id] = true } }, a new one on a
-- new day.
function Market.record(save, day)
  local rec = save[Market.KEY]
  if type(rec) ~= "table" or rec.day ~= day then
    rec = { day = day, sold = {} }
    save[Market.KEY] = rec
  end
  rec.sold = type(rec.sold) == "table" and rec.sold or {}
  return rec
end

-- A save that is the player's for everything but `bargainShop`, which is
-- the market's sold set: the bargain flow marks a row there.
function Market.saveView(save, sold)
  return setmetatable({ bargainShop = sold }, {
    __index = save,
    __newindex = function(_, k, v) save[k] = v end,
  })
end

-- ------------------------------------------------------------ the game

Market.state = {}

local function today()
  return GameClock.today()
end

function Market.rowsFor(save, data, day)
  local Items = require(ROOT .. "Items")
  local items = data and data.items or {}
  local function priceOf(id)
    local def = items[Items.engineId(id)]
    return def and def.price or 0
  end
  local tid = tonumber(((save or {}).player or {}).id) or 0
  local rows = Market.draw(day or today(), tid, Market.POOL, priceOf)
  local out = {}
  for _, row in ipairs(rows) do
    local id = Items.engineId(row.item)
    -- Half with CASUAL.
    local price = require(ROOT .. "Options").price(save, row.price)
    if items[id] and row.price > 0 then out[#out + 1] = { item = id, price = price } end
  end
  return out
end

-- Opens the market's shop; `done()` when it closes.
function Market.open(mod, done)
  local game = mod.game
  local world = game and game.world
  if not (game and game.stack and world and game.save) then return done() end
  local day = today()
  local rec = Market.record(game.save, day)
  local rows = Market.rowsFor(game.save, game.data, day)
  Market.state.rows = rows
  require("src.ui.Screens").push(game, "Gen2MartMenu", {
    save = Market.saveView(game.save, rec.sold),
    items = game.data and game.data.items,
    marts = { bargain = rows },
    martType = "BARGAIN",
    martId = 0,
    text = world.text,
    cartMarket = true,
    onClose = function()
      game.stack:pop()
      done()
    end,
  })
end

function Market.install(maps, scripts, sprites)
  local People = require(ROOT .. "GoldenrodPeople")
  local def = maps and maps[Market.NPC.map]
  if type(def) ~= "table" then return 0 end
  def.objects = def.objects or {}
  for _, obj in ipairs(def.objects) do
    if obj.cartPerson == "market" then return 0 end
  end
  def.objects[#def.objects + 1] = People.object("market", Market.NPC, #def.objects + 1, sprites)
  if scripts then
    scripts[Market.SCRIPT] = {
      { op = "faceplayer" }, { op = "opentext" }, { op = Market.OP }, { op = "closetext" }, { op = "end" },
    }
  end
  return 1
end

function Market.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  local added = 0
  if data then
    added = Market.install(data.gen2Maps, data.gen2Scripts, rawget(data, "gen2Sprites") or data.sprites)
  end
  local MartMenu = require("src.ui.gen2.MartMenu")
  local new = Patch.original(MartMenu, "new")
  Patch.wrap(MartMenu, "new", function(g, opts, ...)
    local self = new(g, opts, ...)
    if opts and opts.cartMarket then
      self.cartMarket = true
      local T = Market.TEXT
      self.text = setmetatable({ intro = T.intro, comeAgain = T.comeAgain, thanks = T.thanks, soldOut = T.soldOut },
        { __index = self.text })
      self:say(self.text.intro, function() self:enterBuy() end)
    end
    return self
  end)
  if link and link.OWN then
    link.OWN[Market.OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      if not vm then return nil end
      local world = mod.game and mod.game.world
      local open = world and world.events and world.events:get(Market.EVENT_CLEARED_RADIO_TOWER)
      if not open then
        vm:showRaw(Market.TEXT.closed)
        Market.state.last = "closed"
        return nil
      end
      local S = require("src.script.gen2.Specials").shared
      S.block(vm, function(done) Market.open(mod, done) end)
      Market.state.last = "shop"
      return nil
    end
  end
  if Log then Log.say("underground market: %d seller (%d rows a day from %d)", added, Market.ROWS, #Market.POOL) end
  return added
end

return Market
