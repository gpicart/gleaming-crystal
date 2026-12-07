-- The honey tree.
--
-- Not Polished's: the cart's.  A tree in the house's yard (CART_HOUSE_YARD),
-- inside the garden pen (GardenPen.lua, garden-pen-plan.md), from the day
-- the house is owned (no upgrade).  docs/dev/garden-honey-plan.md:
--
--   * A opens the tree's menu (ui/HoneyMenu.lua): Sweet Honey from the bag
--     (free, any rare group) and a honey per rare group (GardenPen.HONEYS),
--     bought for money once its group is reached;
--   * picked, a yes/no; with honey already on the tree the new one takes
--     its place (the old is lost);
--   * honey lasts the pen's next three arrivals: their rare chance doubled,
--     and with a group's honey a rare one is of that group;
--   * the tree wears its fruit while honey is on it.
--
-- save.gleamingHouse.pen.honey (GardenPen.honey).
--
-- Mechanisms: an object through DailyObjects with a one-command script (the
-- garden's sheets: the small tree, with fruit while the honey is on it).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HoneyTree"):gsub("HoneyTree$", "")

local Honey = {}

Honey.OP = "cart_honey_tree"
Honey.SCRIPT = "cart:honeytree"
Honey.TAG = "honeytree"
-- In the pen's north grass against the fence, its front (17, 8) free.
Honey.CELL = { 17, 7 }

Honey.TEXT = {
  sweet = "Spread some\nSweet Honey?",
  buy = "%s:\n¥%s. Spread it?",
  still = "The %s\nhas %d %s left.\fA new honey takes\nits place.\f",
  spread = "%s spread\nthe %s!\fThe next three\nvisitors may be\vrare ones!",
  group = "%s spread\nthe %s!\fRare ones will be\nof its group for\vthe next three!",
}

local function House() return require(ROOT .. "House") end
local function DailyObjects() return require(ROOT .. "DailyObjects") end
local function Pen() return require(ROOT .. "GardenPen") end

-- ------------------------------------------------------------ the state

-- "plain" or "honey" (spread, lasting the next arrivals).
function Honey.status(save)
  if type(save) ~= "table" then return "plain" end
  return Pen().honey(save) and "honey" or "plain"
end

function Honey.spread(save, kind) return Pen().spreadHoney(save, kind or "sweet") end
function Honey.clear(save) Pen().record(save).honey = nil end

-- The menu's rows (ui/HoneyMenu.lua).  `ctx`: reached (GardenPen.reached),
-- chosen (the player's starter), bag (Sweet Honey's count), name(entry)
-- -> the species' name, or nil while unseen.
function Honey.menuRows(save, ctx)
  local P = Pen()
  ctx = ctx or {}
  local on = P.honey(save)
  local reached = ctx.reached or { start = true }
  local out = {}
  for _, h in ipairs(P.HONEYS) do
    local r = { key = h.key, label = h.label, colour = h.colour, price = h.price,
      locked = not P.honeyOpen(h, reached) or nil }
    if h.item then r.bag = tonumber(ctx.bag) or 0 end
    if on and on.kind == h.key then r.left = on.left end
    if not h.stages then
      r.draws = "Any rare visitor"
    elseif not r.locked then
      local names = {}
      for _, e in ipairs(P.honeyPool(h.key, reached, ctx.chosen)) do
        names[#names + 1] = (ctx.name and ctx.name(e)) or "???"
      end
      r.draws = table.concat(names, ", ")
    end
    out[#out + 1] = r
  end
  return out
end

-- ------------------------------------------------------------ the object

function Honey.sprite(save)
  local FruitTrees = require(ROOT .. "FruitTrees")
  if Honey.status(save) == "honey" then return FruitTrees.spriteName("GARDEN_BERRY") end
  return FruitTrees.spriteName("GROWING")
end

function Honey.object(world, mapId)
  local game = world and world.game
  local save = game and game.save
  if mapId ~= House().YARD or not (House().owned(save) and House().on(save)) then return nil end
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local o = DailyObjects().object({ x = Honey.CELL[1], y = Honey.CELL[2], sprite = Honey.sprite(save),
    movement = "STILL", scriptKey = Honey.SCRIPT, tag = Honey.TAG }, sprites)
  o.cartHoneyTree = true
  return o
end

function Honey.dress(world, npc)
  if not (npc and npc.def and npc.def.cartHoneyTree) then return end
  local want = Honey.sprite(world.game and world.game.save)
  if npc.cartHoneyShown == want then return end
  local def = world.sprites and world.sprites[want]
  if not def then return end
  npc.sprite = require("src.render.SpriteRenderer").new(def, npc.id)
  npc.cartHoneyShown = want
  if world.applySpritePalette then world:applySpritePalette(npc) end
end

-- ------------------------------------------------------------ the scene

-- `env`: save, player, menu() -> the honey picked or nil, count() (Sweet
-- Honey in the bag), takeHoney(), money(), pay(n), yesNo(text), sfx(name).
-- Answers "no" (B or NO), "poor", "none" (no Sweet Honey) or "spread".
function Honey.scene(vm, _run, env)
  local T = Honey.TEXT
  local P = Pen()
  local save = env.save
  local kind = env.menu()
  local honey = kind and P.HONEY_BY_KEY[kind]
  if not honey then return "no" end
  local q = honey.item and T.sweet or T.buy:format(honey.label, Honey.yenDigits(honey.price))
  local on = P.honey(save)
  if on then
    local old = P.HONEY_BY_KEY[on.kind]
    q = T.still:format(old.label, on.left, on.left == 1 and "visit" or "visits") .. q
  end
  if not env.yesNo(q) then return "no" end
  if honey.item then
    if env.count() <= 0 then return "none" end
    env.takeHoney()
  else
    if env.money() < honey.price then return "poor" end
    env.pay(honey.price)
  end
  P.spreadHoney(save, kind)
  if env.sfx then env.sfx(honey.item and "Sfx_GrassRustle" or "Sfx_Transaction") end
  vm:showRaw((honey.item and T.spread or T.group):format(env.player, honey.label))
  return "spread"
end

function Honey.yenDigits(n)
  local s = tostring(math.floor(n or 0))
  return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

Honey.state = {}

function Honey.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  if data and data.gen2Scripts then
    data.gen2Scripts[Honey.SCRIPT] = { { op = "opentext" }, { op = Honey.OP }, { op = "closetext" }, { op = "end" } }
  end
  DailyObjects().install()
  DailyObjects().register(Honey.TAG, Honey.object)
  local World = require("src.world.gen2.World")
  local pooled = Patch.original(World, "pooledNpc")
  Patch.wrap(World, "pooledNpc", function(self, mapId, obj, ...)
    local npc = pooled(self, mapId, obj, ...)
    if npc and obj and obj.cartHoneyTree then Honey.dress(self, npc) end
    return npc
  end)
  local People = require(ROOT .. "GoldenrodPeople")
  local penv = People.env(mod)
  if link and link.OWN then
    link.OWN[Honey.OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save and g.world) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local S = require("src.script.gen2.Specials").shared
      local save = g.save
      local P = Pen()
      local events = g.world and g.world.events
      local chosen = P.chosenStarter(events and function(n) return events:get(n) end)
      local reached = P.reached(P.progress(save))
      local DexNav = require(ROOT .. "DexNav")
      local okF, DexForms = pcall(require, ROOT .. "DexForms")
      local GuestBook = require(ROOT .. "ui.GuestBook")
      local function name(e)
        local seen
        if e.form and okF and DexForms.status then seen = DexForms.status(save, e.species, e.form) ~= nil
        else seen = DexNav.isSeen(save, e.species) end
        if not seen then return nil end
        local def = g.data.pokemon and g.data.pokemon[e.species]
        return GuestBook.mixed((def and def.name) or tostring(e.species))
      end
      Honey.state.result = Honey.scene(vm, run, {
        save = save,
        player = tostring((save.player or {}).name or "You"),
        menu = function()
          if not g.stack then return nil end
          local HoneyMenu = require(ROOT .. "ui.HoneyMenu")
          run("closetext", {})
          return S.block(vm, function(done)
            local screen = HoneyMenu.new(g, {
              rows = function()
                return Honey.menuRows(save, { reached = reached, chosen = chosen,
                  bag = penv.count("SWEET_HONEY"), name = name })
              end,
              money = penv.money,
              rare = P.rareChance(P.odds(save), true),
              sfx = penv.sfx,
              onClose = function(key)
                Honey.state.screen = nil
                done(key or false)
              end,
            })
            Honey.state.screen = screen
            g.stack:push(screen)
          end) or nil
        end,
        count = function() return penv.count("SWEET_HONEY") end,
        takeHoney = function() penv.take("SWEET_HONEY") end,
        money = penv.money,
        pay = penv.pay,
        yesNo = function(text)
          S.showRawHeld(vm, text)
          return coroutine.yield({ kind = "yesorno" }) and true or false
        end,
        sfx = penv.sfx,
      })
      for _, npc in ipairs(g.world.npcs or {}) do Honey.dress(g.world, npc) end
      return nil
    end
  end
  if Log then Log.say("honey tree: in the garden pen, %d honeys for rare visitors", #Pen().HONEYS) end
  return true
end

return Honey
