-- The Gold Bottle Cap (docs/dev/phase30-plan.md).
--
-- Not Polished's: the cart's, and the first item the cart adds that
-- Polished 3.2.3 does not have.  It enters the engine's `items` registry as
-- Polished's items do (Items.records, Items.EXTRA), with the Bottle Cap's
-- icon in a gold palette (ui/ItemIcon.lua) and the Bottle Cap's price.
--
-- The rule, the same everywhere: a Gold Bottle Cap trains all six stats at
-- once; with CASUAL on (Options.casual) any Bottle Cap does.  Who takes it:
--
--   * Celadon's Mr. Hyper (Specials.lua's Special_HyperTrain): with a cap
--     that trains six in the bag, he first asks whether to train them all
--     (his own level or effort rule still holds, stat by stat);
--   * the house's trainer (HouseServices.lua) and, with CASUAL, Goldenrod's
--     Mr. Hyper's brother (GoldenrodPeople.lua).
--
-- With CASUAL an ordinary cap is spent before a gold one.
--
-- Where it comes from, always rare: every weekly cup won (Cup.lua), COMPLETION
-- at 75% and 100% (CompletionPrizes.lua), Cap and Laser's summit, the first
-- win (RivalsFinale.lua).  A save that took one of those prizes before this
-- phase is owed the difference (GoldCap.owed), which Prof. Elm hands over
-- with his prizes (CompletionPrizes.lua).
--
-- save.gleamingGoldCaps = { counted = true, owed = n }.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.GoldCap"):gsub("GoldCap$", "")

local GoldCap = {}

GoldCap.ID = "GOLD_BOTTLE_CAP"
GoldCap.CAP = "BOTTLE_CAP"
GoldCap.KEY = "gleamingGoldCaps"
-- Its record, name and icon colours: Items.EXTRA.

local function options() return require(ROOT .. "Options") end

-- The item a six-stat training spends from a bag with `count(id)`, or nil:
-- with CASUAL an ordinary cap first, then a gold one.
function GoldCap.spendFor(save, count)
  if options().casual(save) and (count(GoldCap.CAP) or 0) > 0 then return GoldCap.CAP end
  if (count(GoldCap.ID) or 0) > 0 then return GoldCap.ID end
  return nil
end

-- ------------------------------------------------------------ old saves

function GoldCap.record(save)
  if type(save) ~= "table" then return {} end
  if type(save[GoldCap.KEY]) ~= "table" then save[GoldCap.KEY] = {} end
  return save[GoldCap.KEY]
end

-- The gold caps a save already earned before this phase: one a weekly cup
-- won, COMPLETION's 75% and 100%, the summit's first win.
function GoldCap.earned(save)
  if type(save) ~= "table" then return 0 end
  local n = 0
  local cup = save.gleamingCup
  if type(cup) == "table" then n = n + math.max(0, math.floor(tonumber(cup.wins) or 0)) end
  local prizes = save.gleamingPrizes
  if type(prizes) == "table" then
    if prizes[75] then n = n + 1 end
    if prizes[100] then n = n + 1 end
  end
  local finale = save.gleamingFinale
  if type(finale) == "table" and finale.won then n = n + 1 end
  return n
end

-- Counted once, on the first load with this phase: what is owed.
function GoldCap.count(save)
  if type(save) ~= "table" then return 0 end
  local rec = GoldCap.record(save)
  if not rec.counted then
    rec.counted = true
    rec.owed = GoldCap.earned(save)
  end
  return tonumber(rec.owed) or 0
end

function GoldCap.owed(save)
  local rec = type(save) == "table" and save[GoldCap.KEY]
  return type(rec) == "table" and (tonumber(rec.owed) or 0) or 0
end

function GoldCap.paid(save)
  GoldCap.record(save).owed = 0
end

-- Mr. Hyper's scripts (CeladonHotelRoom2.asm): their `checkitem
-- BOTTLE_CAP` and `takeitem BOTTLE_CAP` become the cart's, so a gold cap
-- alone lets him start and the cap spent is the one his special picked
-- (vm.cartHyperSpend, Specials.lua).  Answers how many rows changed.
GoldCap.CHECK_OP = "cart_hyper_check"
GoldCap.TAKE_OP = "cart_hyper_take"
function GoldCap.patchScripts(scripts)
  local n = 0
  for _, list in pairs(scripts or {}) do
    local hyper = false
    if type(list) == "table" then
      for _, row in ipairs(list) do
        if type(row) == "table" and row.op == "special" and row.special == "Special_HyperTrain" then hyper = true end
      end
    end
    if hyper then
      for i, row in ipairs(list) do
        if type(row) == "table" and (row.op == "checkitem" or row.op == "takeitem") then
          list[i] = { op = row.op == "checkitem" and GoldCap.CHECK_OP or GoldCap.TAKE_OP, cartFrom = row }
          n = n + 1
        end
      end
    end
  end
  return n
end

function GoldCap.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  local patched = GoldCap.patchScripts(data and data.gen2Scripts)
  local People = require(ROOT .. "GoldenrodPeople")
  local function env() return People.state.env or People.env(mod) end
  if link and link.OWN then
    link.OWN[GoldCap.CHECK_OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      if not vm then return nil end
      local e = env()
      local save = e.save and e.save()
      local has = e.count(GoldCap.CAP) > 0 or GoldCap.spendFor(save, e.count) ~= nil
      vm.scriptVar = has and 1 or 0
      return nil
    end
    link.OWN[GoldCap.TAKE_OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      if not vm then return nil end
      env().take(vm.cartHyperSpend or GoldCap.CAP)
      vm.cartHyperSpend = nil
      return nil
    end
  end
  mod.events:on("save.loaded", function(p)
    local save = p and p.save
    if type(save) == "table" then GoldCap.count(save) end
  end)
  -- A new game counts nothing: mark it before anything is won.
  mod.events:on("game.ready", function()
    local save = mod.game and mod.game.save
    if type(save) == "table" then GoldCap.count(save) end
  end)
  if Log then Log.say("gold cap: %s, six stats a cap; %d rows of Mr. Hyper's", GoldCap.ID, patched) end
end

return GoldCap
