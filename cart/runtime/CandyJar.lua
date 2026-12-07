-- Polished's Candy Jar and the Exp. Candies.
--
-- Polished keeps the five Exp. Candies out of the bag: wCandyAmounts holds a
-- count, at most 99, of each (constants/item_constants.asm, EXP_CANDY_XS 1
-- to EXP_CANDY_XL 5), behind the Candy Jar key item the Underground's candy
-- man gives (WarehouseEntrance.asm: `verbosegivekeyitem CANDY_JAR`, then
-- `setval 1 / writemem wExpCandySAmount`, one S candy).  The cart keeps them
-- in the save (save.polishedCandies, in candy order) and answers the places
-- that touch them:
--
--   * the candy man's `writemem` and any `readmem` of wCandyAmounts;
--   * engine/items/mart.asm ExpCandyMart: the intro, the buy menu with the
--     standard mart's lines, ReceiveExpCandy (the count goes up unless it
--     would reach 100, which is the "no room" line), the come-again;
--   * engine/items/item_effects.asm CandyJar: FixPlayerEVsAndStats, the
--     party, CandyJar_MonSelected (a L100 mon has no effect; the candy menu;
--     "You don't have any."; how many, at most 99; CalcCandies; "N will be
--     applied. Proceed?"; the candies out, the exp in up to the max level's,
--     the level, the stats, the moves of each level passed and evolution).
--     ui/CandyJar.lua is the screen.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local CandyJar = {}

CandyJar.COUNT = 5
CandyJar.CAP = 99
CandyJar.MAX_USE = 99
CandyJar.MAX_LEVEL = 100
CandyJar.IDS = { "EXP_CANDY_XS", "EXP_CANDY_S", "EXP_CANDY_M", "EXP_CANDY_L", "EXP_CANDY_XL" }
-- .CandyNames: the menu's rows.
CandyJar.SHORT = { "XS", "S", "M", "L", "XL" }
-- polishedcrystal-3.2.3.sym: wCandyAmounts (wExpCandyXSAmount) and the four after.
CandyJar.ADDRESS = 0xdbc8
-- CandyJar_MonSelected.CandyExpAmounts, read again from the ROM (candy_ui).
CandyJar.AMOUNTS = { 100, 800, 3000, 10000, 30000 }
-- CalcCandies' divisors before the last /100: XS none, S /8, M /30, L /100,
-- XL /100 then /3 (.CandyDivisionAmounts and the XL arm).
CandyJar.DIVISORS = { {}, { 8 }, { 30 }, { 100 }, { 100, 3 } }

function CandyJar.amounts(save)
  if not save then return nil end
  local candies = save.polishedCandies
  if type(candies) ~= "table" then
    candies = {}
    save.polishedCandies = candies
  end
  for i = 1, CandyJar.COUNT do candies[i] = tonumber(candies[i]) or 0 end
  return candies
end

-- ReceiveExpCandy: false when the count would reach 100.
function CandyJar.receive(save, kind, quantity)
  local candies = CandyJar.amounts(save)
  if not (candies and candies[kind]) then return false end
  local total = candies[kind] + quantity
  if total >= 100 then return false end
  candies[kind] = total
  return true
end

-- .have_candy: how many the quantity box offers.
function CandyJar.offer(count)
  return math.min(count or 0, CandyJar.MAX_USE)
end

-- CalcCandies: of `selected` candies of `kind`, how many the mon can use
-- before its exp reaches `maxExp`.  The ROM divides (maxExp - exp) by the
-- kind's divisors and then by 100; only that last remainder rounds up.  A
-- quotient past a byte uses them all, and the round-up of 255 wraps to 0
-- (the byte's `inc a`).
function CandyJar.calc(exp, maxExp, kind, selected)
  local q = math.max(0, (maxExp or 0) - (exp or 0))
  for _, d in ipairs(CandyJar.DIVISORS[kind] or {}) do q = math.floor(q / d) end
  local quotient, remainder = math.floor(q / 100), q % 100
  if quotient >= 256 then return selected end
  local a = quotient
  if remainder ~= 0 then a = (a + 1) % 256 end
  if a >= selected then return selected end
  return a
end

-- Every row of the mart a candy: the candy man's shop.
function CandyJar.isShop(entries, byEngineId)
  if type(entries) ~= "table" or #entries == 0 then return false end
  for _, entry in ipairs(entries) do
    if not byEngineId[entry.id] then return false end
  end
  return true
end

-- The use: the candies out, the exp in (capped at the max level's), the
-- level from the exp.  `growth` is Mon.growthFor's curve.  Returns the old
-- level and the new one.
function CandyJar.use(save, mon, kind, quantity, Mon, growth, amounts)
  local candies = CandyJar.amounts(save)
  if not (candies and mon and candies[kind] and candies[kind] >= quantity) then return nil end
  candies[kind] = candies[kind] - quantity
  local per = (amounts or CandyJar.AMOUNTS)[kind] or 0
  local maxExp = Mon.experienceForLevel(growth, CandyJar.MAX_LEVEL)
  local exp = (mon.experience or 0) + per * quantity
  if exp > maxExp then exp = maxExp end
  mon.experience = exp
  local before = mon.level or 1
  local after = Mon.levelForExperience(growth, exp)
  if after > CandyJar.MAX_LEVEL then after = CandyJar.MAX_LEVEL end
  return before, after
end

-- The moves of every level from `from` + 1 to `to` (LearnLevelMoves in
-- .move_level_loop), in order.
function CandyJar.learned(def, from, to)
  local out = {}
  for level = from + 1, to do
    for _, entry in ipairs((def and def.levelMoves) or {}) do
      if entry.level == level then out[#out + 1] = entry.move end
    end
  end
  return out
end

-- The candy man's `writemem wExpCandySAmount`, and any read of the jar.
local function jarSlot(cmd)
  local a = cmd and cmd.args or {}
  local address = (a[1] or 0) + (a[2] or 0) * 0x100
  local slot = address - CandyJar.ADDRESS + 1
  if slot >= 1 and slot <= CandyJar.COUNT then return slot end
end

function CandyJar.hookScript(mod)
  mod.hooks:wrap("script.command", function(nextFn, ctx, op, args, cmd)
    if op == "writemem" or op == "readmem" then
      local slot = jarSlot(cmd)
      local vm = ctx and ctx.vm
      local save = mod.game and mod.game.save
      if slot and vm and save then
        local candies = CandyJar.amounts(save)
        if op == "writemem" then
          candies[slot] = math.min(CandyJar.CAP, (vm.scriptVar or 0) % 256)
        else
          vm.scriptVar = candies[slot] % 256
        end
        return
      end
    end
    return nextFn(ctx, op, args, cmd)
  end, HookOrder.of("script.command", "CandyJar"))
end

function CandyJar.apply(mod, cache, Log)
  local ROOT = (MODULE or ""):gsub("CandyJar$", "")
  local ok, ui = pcall(cache.data, cache, "candy_ui")
  if not (ok and type(ui) == "table" and ui.texts) then
    if Log then Log.say("candy jar: none (no candy_ui in the cache)") end
    return false
  end
  local okI, items = pcall(cache.data, cache, "items")
  items = okI and type(items) == "table" and items or {}
  local okT, romText = pcall(cache.data, cache, "rom_text")
  romText = okT and romText or {}
  local candyNames = {}
  for i, id in ipairs(CandyJar.IDS) do
    local def = (items.candies or {})[id]
    candyNames[i] = type(def) == "table" and def.name or ("Exp.Candy " .. CandyJar.SHORT[i])
  end
  if #(ui.amounts or {}) == CandyJar.COUNT then CandyJar.AMOUNTS = ui.amounts end
  local okW, wingUi = pcall(cache.data, cache, "wing_ui")
  local applyTexts = okW and type(wingUi) == "table" and wingUi.texts or {}
  local state = { cache = cache, ui = ui, romText = romText, names = candyNames, applyTexts = applyTexts }
  CandyJar.state = state

  local Items = require(ROOT .. "Items")
  local Bag = require("src.inventory.Bag")

  -- The shop's rows are the candies by name (Items registers them, never in
  -- a pocket): bought, they go into the jar.
  local byEngineId = {}
  for i, id in ipairs(CandyJar.IDS) do
    local engineId = Items.engineId(id)
    if engineId then byEngineId[engineId] = i end
  end
  state.byEngineId = byEngineId
  local add = Patch.original(Bag, "add")
  Patch.wrap(Bag, "add", function(save, id, quantity, ...)
    local kind = byEngineId[id]
    if kind then return CandyJar.receive(save, kind, quantity or 1) end
    return add(save, id, quantity, ...)
  end)

  -- ExpCandyMart: the intro, the buy menu, the come-again.  Items opens
  -- MARTTYPE_EXP_CANDY as the engine's BITTER flow (no BUY/SELL/QUIT); the
  -- lines between are the standard mart's (.ExpCandyMartPointers).
  local MartMenu = require("src.ui.gen2.MartMenu")
  local CommonText = require("src.core.gen2.CommonText")
  local newMart = Patch.original(MartMenu, "new")
  Patch.wrap(MartMenu, "new", function(game, opts, ...)
    local self = newMart(game, opts, ...)
    if self.martType ~= "STANDARD" and CandyJar.isShop(self.entries, byEngineId) then
      local std = newMart(game, { martType = "STANDARD", text = self.textData, marts = self.marts,
        items = self.items, save = self.save, martId = self.martId })
      self.text = setmetatable({
        intro = CommonText.pages(ui.texts.intro) or std.text.welcome,
        comeAgain = CommonText.pages(ui.texts.comeAgain) or std.text.comeAgain,
      }, { __index = std.text })
      self.candyShop = true
      self:say(self.text.intro, function() self:enterBuy() end)
    end
    return self
  end)

  CandyJar.hookScript(mod)

  require(ROOT .. "ui.CandyJar").patch(state, CandyJar, Log, mod)
  if Log then Log.say("candy jar: the five Exp. Candies in the jar, its shop and its use") end
  return true
end

return CandyJar
