-- CASUAL's prices and pay (docs/dev/phase30-plan.md).
--
-- Not Polished's: the cart's, gpicart's option for a player with little time
-- (Options.casual).  With it on:
--
--   * everything the cart charges in money is half (Options.price): the
--     house's upgrades, the TM counter's rows the cart priced, the
--     Underground market, the mint tea, the EV editor, the Egg moves.  Each
--     of those asks Options.price where it charges and where it says the
--     price.  The ROM's marts and prices are not touched (the catalogue
--     and the TM counter's rows at a ROM price included), nor is BP;
--   * trainers pay double: the engine's prize (Prize.award, which every
--     trainer battle pays through: the ROM's, the wanderer's, the heist's,
--     the rematches') is computed from a doubled base, before the Amulet
--     Coin's own doubling.
--
-- Mechanisms: a wrap of Prize.award (cart-seams.md); MartMenu.new and
-- MartMenu:buildEntries wrapped for the TM counter's halved rows, armed by
-- the counter's own command just before it opens (Casual.armMart).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Casual"):gsub("Casual$", "")

local Casual = {}

Casual.state = {}

local function options() return require(ROOT .. "Options") end

-- The award's options with CASUAL's base: a copy, the base doubled.
function Casual.awardOpts(save, opts)
  local factor = options().payFactor(save)
  if factor == 1 or type(opts) ~= "table" then return opts end
  local out = {}
  for k, v in pairs(opts) do out[k] = v end
  out.baseMoney = math.floor(tonumber(opts.baseMoney) or 0) * factor
  return out
end

-- The next mart to open halves the rows whose ids are in `ids` (a set),
-- for `save`.  Nothing with CASUAL off.
function Casual.armMart(save, ids)
  if options().casual(save) and type(ids) == "table" and next(ids) then
    Casual.state.pending = { save = save, ids = ids }
  else
    Casual.state.pending = nil
  end
end

-- An entry list with the armed rows halved (in place).
function Casual.halve(entries, armed)
  if not armed then return entries end
  for _, e in ipairs(entries or {}) do
    if armed.ids[e.id] and not e.cartHalved then
      e.price = options().price(armed.save, e.price)
      e.cartHalved = true
    end
  end
  return entries
end

function Casual.apply(_mod, Log)
  local Prize = require("src.battle.gen2.Prize")
  local award = Patch.original(Prize, "award")
  Patch.wrap(Prize, "award", function(save, opts, ...)
    return award(save, Casual.awardOpts(save, opts), ...)
  end)
  local MartMenu = require("src.ui.gen2.MartMenu")
  local build = Patch.original(MartMenu, "buildEntries")
  Patch.wrap(MartMenu, "buildEntries", function(self, ...)
    local r = build(self, ...)
    if self.cartHalve then Casual.halve(self.entries, self.cartHalve) end
    return r
  end)
  local new = Patch.original(MartMenu, "new")
  Patch.wrap(MartMenu, "new", function(g, opts, ...)
    local armed = Casual.state.pending
    Casual.state.pending = nil
    local self = new(g, opts, ...)
    if armed and type(self) == "table" then
      self.cartHalve = armed
      if self.entries then Casual.halve(self.entries, armed) end
    end
    return self
  end)
  if Log then Log.say("casual: half the cart's prices, trainers' pay x%d (with CASUAL on)", options().PAY_FACTOR) end
end

return Casual
