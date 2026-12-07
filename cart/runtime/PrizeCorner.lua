-- The Game Corners' prize counter (docs/dev/prize-corner-plan.md, PRs 1
-- and 2).
--
-- Both corners (GOLDENROD_GAME_CORNER, CELADON_GAME_CORNER_PRIZE_ROOM) have
-- two vendors, one for TMs and one for Pokemon.  Their scripts are the
-- ROM's: the hello, the Coin Case check, "Which prize would you like?", then
-- a loop of `special Special_DisplayCoinCaseBalance` / `loadmenu` /
-- `verticalmenu` with three rows and Cancel.  The cart keeps the scripts and
-- answers the loop's menu with one screen (ui/PrizeView.lua, the shop's
-- cards):
--
--   * the shelves (PrizeCorner.CORNERS): TMs, Pokemon and items, as tabs on
--     the bar; left and right change the shelf.  An item asks how many on
--     the shop's panel.  A prize Pokemon comes at the level of the wild
--     Pokemon for the badges, never below the ROM's (PrizeCorner.level).  The TM vendor opens it on the
--     TMs, the Pokemon vendor on the Pokemon.
--   * a TM already owned is "Owned"; a species already caught has a small
--     ball beside its name; a price the coins do not reach is red.
--   * A picks a prize: the corner's own "Is that right?" with yes/no, then
--     the corner's "Here you go!".  A Pokemon goes to the party (the
--     nickname question), to the PC box when the party is full, and the
--     corner's "no room" line when every box is full too.
--   * B leaves: the verticalmenu answers 0 and the script says its own
--     goodbye.
--
-- The vendors' lines are read from the scripts themselves (PrizeCorner.lines):
-- each text the loop's branches print, found by what the branch does.
-- TmSources.lua still reads the TM prizes from the same scripts.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.PrizeCorner"):gsub("PrizeCorner$", "")

local PrizeCorner = {}

PrizeCorner.SHELVES = { "tm", "mon", "item" }
PrizeCorner.SHELF_NAMES = { tm = "TMs", mon = "Pok\xc3\xa9mon", item = "Items" }

-- The prizes as the ROM has them (maps/GoldenrodGameCorner.asm,
-- maps/CeladonGameCornerPrizeRoom.asm).
PrizeCorner.CORNERS = {
  GOLDENROD_GAME_CORNER = {
    tm = {
      { item = "TM_FLAMETHROWER", coins = 4000 },
      { item = "TM_THUNDERBOLT", coins = 4000 },
      { item = "TM_ICE_BEAM", coins = 4000 },
    },
    mon = {
      { species = "ABRA", level = 5, coins = 200 },
      { species = "CUBONE", level = 10, coins = 800 },
      { species = "CLEFAIRY", level = 15, coins = 1500 },
    },
    -- The cart's own shelf (PR 2): held items the game otherwise sells only
    -- for Battle Points, and the PP raisers.
    item = {
      { item = "RARE_CANDY", coins = 500 },
      { item = "PP_UP", coins = 1000 },
      { item = "WIDE_LENS", coins = 1500 },
      { item = "SCOPE_LENS", coins = 2500 },
      { item = "MUSCLE_BAND", coins = 3000 },
      { item = "WISE_GLASSES", coins = 3000 },
    },
  },
  CELADON_GAME_CORNER_PRIZE_ROOM = {
    tm = {
      { item = "TM_DOUBLE_TEAM", coins = 3500 },
      { item = "TM_TOXIC", coins = 5500 },
      { item = "TM_GIGA_IMPACT", coins = 7500 },
    },
    mon = {
      { species = "MR__MIME", level = 10, coins = 3333 },
      { species = "EEVEE", level = 20, coins = 6666 },
      { species = "PORYGON", level = 30, coins = 9999 },
    },
    item = {
      { item = "ZOOM_LENS", coins = 1500 },
      { item = "PP_MAX", coins = 3000 },
      { item = "METRONOME_I", coins = 3000 },
      { item = "EXPERT_BELT", coins = 4000 },
      { item = "LUCKY_EGG", coins = 8000 },
    },
  },
}

PrizeCorner.MAX_COINS = 50000

-- ------------------------------------------------------------ the menu

-- The shelf a script menu stands for, or nil: on a corner's map, a menu of
-- three prizes and Cancel whose first row is a TM ("TM35    4000") is the
-- TM vendor's, any other the Pokemon vendor's.
function PrizeCorner.shelfOf(mapId, header)
  if not PrizeCorner.CORNERS[mapId] then return nil end
  local items = type(header) == "table" and header.items
  if type(items) ~= "table" or #items ~= 4 then return nil end
  if not tostring(items[4]):match("^Cancel") then return nil end
  if tostring(items[1]):match("^TM%d") then return "tm" end
  return "mon"
end

-- ------------------------------------------------------------ the lines

local function rows(scripts, key)
  local list = type(key) == "string" and scripts and scripts[key]
  return type(list) == "table" and list or {}
end

local function firstText(scripts, key)
  for _, row in ipairs(rows(scripts, key)) do
    if row.text then return row.text end
  end
end

local JUMPS = { sjump = true, sjumpfwd = true }
local LESS = { ifequal = true, ifequalfwd = true }
local OWNED = { iftrue = true, iftruefwd = true }

-- The text keys a vendor's loop prints, from the rows after its
-- `verticalmenu` (`list` from `index`):
--   quit       the goodbye after the ladder of `ifequal`s (B or Cancel)
--   confirm    the `scall`ed question ("{STRBUF}. Is that right?")
--   thanks     "Here you go!" (inline, or behind the TM branch's last jump)
--   short      not enough coins (the HAVE_LESS branch)
--   owned      the TM already in the bag (the `iftrue` after `checktmhm`)
--   noRoom     the `iffalse` after `givepoke`
function PrizeCorner.lines(scripts, list, index)
  local out = {}
  local first
  for i = (index or 1) + 1, #(list or {}) do
    local row = list[i]
    if LESS[row.op] and row.value == 1 and not first then first = row.script end
    if row.text and (row.op == "jumpopenedtext" or row.op == "jumptext") then
      out.quit = row.text
      break
    end
  end
  local branch = rows(scripts, first)
  local gave = false
  for _, row in ipairs(branch) do
    local op = row.op
    if OWNED[op] then out.owned = firstText(scripts, row.script)
    elseif LESS[op] and row.value == 2 then out.short = firstText(scripts, row.script)
    elseif op == "scall" then out.confirm = firstText(scripts, row.script)
    elseif op == "writetext" and not out.thanks then out.thanks = row.text
    elseif op == "givepoke" then gave = true
    elseif gave and row.text and op:match("^iffalse") and not out.noRoom then out.noRoom = row.text
    elseif JUMPS[op] and not out.thanks then
      for _, r in ipairs(rows(scripts, row.script)) do
        if r.op == "writetext" then out.thanks = r.text break end
      end
    end
  end
  return out
end

-- ------------------------------------------------------------ the shelves

local function coins(save)
  return (save and save.player and save.player.coins) or 0
end
PrizeCorner.coins = coins

function PrizeCorner.setCoins(save, amount)
  if not save then return end
  save.player = save.player or {}
  save.player.coins = math.max(0, math.min(math.floor(amount or 0), PrizeCorner.MAX_COINS))
end

-- The shelves a corner has, in the bar's order.
function PrizeCorner.shelves(corner)
  local def = PrizeCorner.CORNERS[corner] or {}
  local out = {}
  for _, key in ipairs(PrizeCorner.SHELVES) do
    if def[key] and #def[key] > 0 then out[#out + 1] = key end
  end
  return out
end

-- The level a prize Pokemon comes at (PR 2): the wild Pokemon's for the
-- badges (Encounters' badge table, the level of a LEVEL_FROM_BADGES slot),
-- never below the ROM's.
function PrizeCorner.level(romLevel, badges, baseLevels)
  local base = baseLevels and (baseLevels[math.min(badges or 0, 16)] or baseLevels[0])
  if type(base) ~= "number" then return romLevel end
  return math.max(romLevel, math.min(base, 100))
end

-- The badges held, Johto's and Kanto's.
function PrizeCorner.badges(save)
  local player = save and save.player
  local n = 0
  for _, set in ipairs({ player and player.badges, player and player.kantoBadges }) do
    for _, has in pairs(set or {}) do if has then n = n + 1 end end
  end
  return n
end

-- An item's engine id from Polished's (Items.engineId), by itself without
-- the cart (the tests).
local function engineItem(id)
  local ok, Items = pcall(require, ROOT .. "Items")
  return ok and Items and Items.engineId and Items.engineId(id) or id
end

-- The rows of a shelf as the mart's entries: { kind, id, name, price, ... }.
-- `data` is the engine's (items, pokemon, moves); `opts.badges` and
-- `opts.baseLevels` set the Pokemon's levels.
function PrizeCorner.entries(corner, shelf, data, opts)
  opts = opts or {}
  local def = PrizeCorner.CORNERS[corner]
  local out = {}
  data = data or {}
  for _, row in ipairs(def and def[shelf] or {}) do
    if shelf == "tm" then
      local item = data.items and data.items[row.item]
      local move = item and item.teaches and data.moves and data.moves[item.teaches]
      out[#out + 1] = { kind = "tm", id = row.item, price = row.coins,
        name = (move and move.name) or (item and item.name) or row.item,
        label = item and item.tmLabel }
    elseif shelf == "mon" then
      local mon = data.pokemon and data.pokemon[row.species]
      out[#out + 1] = { kind = "mon", id = row.species, species = row.species, price = row.coins,
        level = PrizeCorner.level(row.level, opts.badges, opts.baseLevels), romLevel = row.level,
        name = (mon and mon.name) or row.species }
    elseif shelf == "item" then
      local id = engineItem(row.item)
      local item = data.items and data.items[id]
      out[#out + 1] = { kind = "item", id = id, price = row.coins, name = (item and item.name) or row.item }
    end
  end
  return out
end

-- A TM already in the bag.
function PrizeCorner.owned(save, entry)
  if not (entry and entry.kind == "tm") then return false end
  local inventory = save and save.inventory
  return (inventory and inventory[entry.id] or 0) > 0
end

-- A species already caught.
function PrizeCorner.caught(save, entry)
  if not (entry and entry.kind == "mon") then return false end
  local dex = save and save.pokedex
  return dex and dex.caught and dex.caught[entry.species] == true or false
end

-- What A on a row does: "owned", "short" (the coins do not reach it) or
-- "ask".  The ROM's order: the TM first, then the coins.
function PrizeCorner.pick(save, entry)
  if PrizeCorner.owned(save, entry) then return "owned" end
  if coins(save) < (entry and entry.price or 0) then return "short" end
  return "ask"
end

-- An item's name with its count, for the question: "Rare Candy", "3 Rare
-- Candy" ("x3" would not read in the vendors' lines).
function PrizeCorner.quantityName(name, qty)
  if (qty or 1) <= 1 then return name end
  return ("%d %s"):format(qty, name)
end

-- The name the question shows: "TM35 Flamethrower", or the species.
function PrizeCorner.askName(entry)
  if entry.kind == "tm" and entry.label then return entry.label .. " " .. entry.name end
  return entry.name
end

-- The Pokemon's line on its card: its types and its kind ("Psychic. The Psi
-- Pokémon.").  `def` is the species' record, `entry` the pokedex's.
function PrizeCorner.monLine(def, dexEntry, typeName)
  local types = {}
  for _, t in ipairs(def and def.types or {}) do
    local name = typeName and typeName(t) or t
    if name and name ~= types[1] then types[#types + 1] = name end
  end
  local out = table.concat(types, "/")
  if out ~= "" then out = out .. "." end
  local kind = dexEntry and dexEntry.kind
  if type(kind) == "string" and kind ~= "" then
    out = (out ~= "" and out .. " " or "") .. "The " .. kind .. " Pok\xc3\xa9mon."
  end
  return out
end

-- Where a prize Pokemon goes: "party", "box" (with the box's number) or nil
-- (no room anywhere).  `Boxes` is the engine's src.core.gen2.Boxes.
function PrizeCorner.room(save, Boxes)
  save.party = save.party or {}
  if #save.party < (Boxes.PARTY_SIZE or 6) then return "party" end
  local current = math.max(1, math.min(Boxes.NUM_BOXES, math.floor(tonumber(save.currentBox) or 1)))
  if not Boxes.isFull(save, current) then return "box", current end
  for i = 1, Boxes.NUM_BOXES do
    if not Boxes.isFull(save, i) then return "box", i end
  end
  return nil
end

-- The box's line (TrainerPikachu's, the cart's own).
PrizeCorner.TO_BOX = "{MON} was\nsent to the PC."

-- ------------------------------------------------------------ the screen

PrizeCorner.state = nil

local function engineSay(menu, text, onDone)
  local CommonText = require("src.core.gen2.CommonText")
  menu:say(CommonText.pages(text) or { { text } }, onDone)
end

-- {STRBUF} filled with `name`, with "a" before it made "an" before a vowel
-- (Celadon's "OK, so you wanted a Eevee?").
function PrizeCorner.fill(s, name)
  name = tostring(name or "")
  if name:match("^%d") then
    s = s:gsub("(%f[%a][Aa])%s+{STRBUF}", "{STRBUF}")
  elseif name:match("^[AEIOUaeiou]") then
    s = s:gsub("(%f[%a][Aa])(%s+){STRBUF}", "%1n%2{STRBUF}")
  end
  return (s:gsub("{STRBUF}", (name:gsub("%%", "%%%%"))))
end

-- The lines' text by key, {STRBUF} filled.
local function textOf(world, key, fill)
  local t = world and world.text
  local s = key and t and t[key]
  if type(s) ~= "string" then return nil end
  if fill then s = PrizeCorner.fill(s, fill) end
  return s
end

-- Opens the screen on `shelf` and blocks the script until it closes.
-- Answers { entry } for a Pokemon picked (the script gives it), or nil.
function PrizeCorner.openScreen(game, opts)
  local EngineSpecials = require("src.script.gen2.Specials")
  local Screens = require("src.ui.Screens")
  return EngineSpecials.block(opts.vm, function(done)
    Screens.push(game, "Gen2MartMenu", {
      save = game.save, items = game.data and game.data.items, martType = "BITTER",
      text = game.world and game.world.text,
      cartPrize = { corner = opts.corner, shelf = opts.shelf, index = opts.index, lines = opts.lines },
      onClose = function(result)
        game.stack:pop()
        done(result or false)
      end,
    })
  end)
end

-- The give of a Pokemon picked, in the script's coroutine.
function PrizeCorner.giveMon(vm, game, entry, lines)
  local world = game.world
  local save = game.save
  local Boxes = require("src.core.gen2.Boxes")
  local where, box = PrizeCorner.room(save, Boxes)
  if not where then
    if lines.noRoom then vm:showText(lines.noRoom) end
    return false
  end
  local def = game.data.pokemon and game.data.pokemon[entry.species]
  local give = vm.givePokeFn
  if not (def and def.index and give) then return false end
  pcall(function() require("src.core.Sound").play(game.data, "Sfx_Transaction") end)
  if lines.thanks then vm:showText(lines.thanks) end
  local mon = give(def.index, entry.level, 0)
  if type(mon) ~= "table" then return false end
  local okD, DexForms = pcall(require, ROOT .. "DexForms")
  if okD then pcall(DexForms.markMon, save, mon, "caught") end
  PrizeCorner.setCoins(save, coins(save) - entry.price)
  if where == "party" then
    local inParty = false
    for _, m in ipairs(save.party or {}) do if m == mon then inParty = true end end
    if inParty then require("src.script.gen2.Specials").askNickname(vm, mon) return true end
  end
  for i = #(save.party or {}), 1, -1 do if save.party[i] == mon then table.remove(save.party, i) end end
  table.insert(Boxes.box(save, box), 1, mon)
  if Boxes.enterBox then Boxes.enterBox(mon, game.data) end
  if vm.showRaw then
    local okG, GiftBox = pcall(require, ROOT .. "GiftBox")
    vm:showRaw(okG and GiftBox.lineOf(game.data, save, mon)
      or (PrizeCorner.TO_BOX:gsub("{MON}", mon.nickname or def.name or entry.name)))
  end
  return true
end

-- The menu answered by the screen: blocks until B, giving each Pokemon
-- picked on the way.
function PrizeCorner.run(vm, game, corner, shelf, lines, Log)
  local index = 1
  while true do
    local result = PrizeCorner.openScreen(game, { vm = vm, corner = corner, shelf = shelf, index = index,
      lines = lines })
    if type(result) ~= "table" or not result.entry then break end
    shelf, index = "mon", result.index or 1
    local ok = PrizeCorner.giveMon(vm, game, result.entry, lines)
    if Log then Log.say("prize corner: %s %s", result.entry.species, ok and "given" or "not given") end
    if vm.closeStayed then vm:closeStayed() end
  end
  vm.scriptVar = 0
end

-- ------------------------------------------------------------ the model

-- The patches on the engine's MartMenu for a menu opened with `cartPrize`.
function PrizeCorner.patchMenu(MartMenu, Patch, ctx)
  local PrizeView = require(ROOT .. "ui.PrizeView")
  local Bag = require("src.inventory.Bag")
  local CommonText = require("src.core.gen2.CommonText")
  local function prize(self) return self.cartPrize end

  local function load(self, shelf, index)
    local p = self.cartPrize
    p.shelf = shelf
    local data = self.game and self.game.data or {}
    local state = PrizeCorner.state or {}
    self.entries = PrizeCorner.entries(p.corner, shelf, data,
      { badges = PrizeCorner.badges(self.save), baseLevels = state.baseLevels })
    self.index = math.max(1, math.min(index or 1, #self.entries))
    self.scroll = 0
    self:ensureVisible()
  end

  local new = Patch.original(MartMenu, "new")
  Patch.wrap(MartMenu, "new", function(game, opts, ...)
    local self = new(game, opts, ...)
    local p = opts and opts.cartPrize
    if not p then return self end
    self.cartPrize = { corner = p.corner, shelf = p.shelf, lines = p.lines or {},
      shelves = PrizeCorner.shelves(p.corner) }
    self.message = nil
    self.phase = "buy"
    self.cartPriceText = function(n) return tostring(n) .. " coins" end
    self.cartMoneyText = self.cartPriceText
    self.isOpaque = true
    load(self, p.shelf, p.index)
    return self
  end)

  local money = Patch.original(MartMenu, "money")
  Patch.wrap(MartMenu, "money", function(self, ...)
    if prize(self) then return coins(self.save) end
    return money(self, ...)
  end)
  local setMoney = Patch.original(MartMenu, "setMoney")
  Patch.wrap(MartMenu, "setMoney", function(self, amount, ...)
    if prize(self) then return PrizeCorner.setCoins(self.save, amount) end
    return setMoney(self, amount, ...)
  end)

  local ensureVisible = Patch.original(MartMenu, "ensureVisible")
  Patch.wrap(MartMenu, "ensureVisible", function(self, ...)
    if not prize(self) then return ensureVisible(self, ...) end
    local rows2 = PrizeView.ROWS
    if self.index <= self.scroll then self.scroll = self.index - 1
    elseif self.index > self.scroll + rows2 then self.scroll = self.index - rows2 end
    self.scroll = math.max(0, math.min(self.scroll, math.max(0, #self.entries - rows2)))
  end)

  -- Left and right: the shelf before or after (no wrap, as the bag).
  local updateBuy = Patch.original(MartMenu, "updateBuy")
  Patch.wrap(MartMenu, "updateBuy", function(self, input, ...)
    local p = prize(self)
    if not p then return updateBuy(self, input, ...) end
    for _, key in ipairs({ "left", "right" }) do
      if input:wasPressed(key) then
        local at = 1
        for i, s in ipairs(p.shelves) do if s == p.shelf then at = i end end
        local to = at + (key == "left" and -1 or 1)
        if p.shelves[to] then
          pcall(function() require("src.core.Sound").play(self.game and self.game.data, "Sfx_SwitchPockets") end)
          load(self, p.shelves[to], 1)
        end
        return
      end
    end
    return updateBuy(self, input, ...)
  end)

  local leaveBuy = Patch.original(MartMenu, "leaveBuy")
  Patch.wrap(MartMenu, "leaveBuy", function(self, ...)
    if not prize(self) then return leaveBuy(self, ...) end
    self.isOpaque = nil
    if self.onClose then self.onClose(nil) end
  end)

  local function line(self, key, fill)
    local world = self.game and self.game.world
    return textOf(world, self.cartPrize.lines[key], fill)
  end

  local offer = Patch.original(MartMenu, "offerToBuy")
  Patch.wrap(MartMenu, "offerToBuy", function(self, ...)
    local p = prize(self)
    if not p then return offer(self, ...) end
    local entry = self:selected()
    if not entry then return end
    local what = PrizeCorner.pick(self.save, entry)
    if what == "owned" then
      return engineSay(self, line(self, "owned") or "You already have\nthat TM.")
    elseif what == "short" then
      return engineSay(self, line(self, "short") or "You need more\ncoins.")
    end
    if entry.kind == "item" then
      -- How many, on the shop's panel; the ceiling is what the coins pay.
      self.qtyItem, self.qty = entry, 1
      self.qtyMax = math.max(1, math.min(99, math.floor(self:money() / entry.price)))
      self.phase = "buyQuantity"
      return
    end
    local question = line(self, "confirm", PrizeCorner.askName(entry))
      or (PrizeCorner.askName(entry) .. "?\nIs that right?")
    self.qtyItem, self.qty, self.qtyMax = entry, 1, 1
    self:ask(CommonText.pages(question) or { { question } }, function()
      if entry.kind == "mon" then
        -- The give needs the script (the nickname, the box line).
        self.isOpaque = nil
        if self.onClose then self.onClose({ entry = entry, index = self.index }) end
        return
      end
      if not Bag.add(self.save, entry.id, 1, self.game and self.game.data) then
        return engineSay(self, "You have no room\nfor it.")
      end
      self:playTransaction()
      self:setMoney(self:money() - entry.price)
      engineSay(self, line(self, "thanks") or "Here you go!")
    end, function() self:cancelPurchase() end)
  end)

  -- An item's question after the quantity, and its purchase.
  local confirm = Patch.original(MartMenu, "confirmPurchase")
  Patch.wrap(MartMenu, "confirmPurchase", function(self, ...)
    if not prize(self) then return confirm(self, ...) end
    local entry, qty = self.qtyItem, self.qty or 1
    local name = PrizeCorner.quantityName(entry.name, qty)
    local question = line(self, "confirm", name) or (name .. "?\nIs that right?")
    local total = entry.price * qty
    self:ask(CommonText.pages(question) or { { question } }, function()
      self.phase = "buy"
      if self:money() < total then return engineSay(self, line(self, "short") or "You need more\ncoins.") end
      if not Bag.add(self.save, entry.id, qty, self.game and self.game.data) then
        return engineSay(self, "You have no room\nfor it.")
      end
      self:playTransaction()
      self:setMoney(self:money() - total)
      engineSay(self, line(self, "thanks") or "Here you go!")
    end, function() self:cancelPurchase() end)
  end)

  local drawUnder = Patch.original(MartMenu, "drawUnder")
  Patch.wrap(MartMenu, "drawUnder", function(self, ...)
    if prize(self) and (self.phase == "buy" or self.phase == "buyQuantity") then
      require("src.ui.gen2.Chrome").clear()
      return PrizeView.draw(self, ctx)
    end
    return drawUnder(self, ...)
  end)
end

-- ------------------------------------------------------------ apply

function PrizeCorner.apply(mod, link, cache, Log)
  local Patch = require(ROOT .. "Patch")
  local ok, MartMenu = Patch.require("src.ui.gen2.MartMenu")
  if not (ok and type(MartMenu) == "table" and link and link.OWN) then
    if Log then Log.say("prize corner: no MartMenu or script link") end
    return false
  end
  local function load(name)
    local okL, value = pcall(cache.data, cache, name)
    return okL and value or nil
  end
  local Mart = require(ROOT .. "ui.Mart")
  local ctx = { cache = cache, log = Log and Log.say, pokedex = (load("pokedex") or {}).entries or {},
    icon = function(...) if Mart.icon then return Mart.icon(...) end end, party = require(ROOT .. "ui.Party").context(cache) }
  PrizeCorner.patchMenu(MartMenu, Patch, ctx)
  PrizeCorner.state = { ctx = ctx, baseLevels = (load("encounters") or {}).badgeBaseLevels or {} }

  local function mapId(c)
    local world = mod.game and mod.game.world
    return (c and c.mapId) or (world and world.map and world.map.id)
  end
  local function scripts()
    local data = mod.game and mod.game.data
    local s = data and data.gen2Scripts
    return s and (s.scripts or s) or {}
  end

  -- The coin box before the menu: the screen's bar has the coins.
  local special = link.OWN.special
  link.OWN.special = function(next, c, op, args, cmd)
    local vm = c and c.vm
    if cmd and cmd.special == "Special_DisplayCoinCaseBalance" and vm and vm.cmdList then
      local after = vm.cmdList[(vm.cmdIndex or 0) + 1]
      if after and after.op == "loadmenu" and PrizeCorner.shelfOf(mapId(c), after.menu) then return nil end
    end
    return special(next, c, op, args, cmd)
  end

  local vertical = link.OWN.verticalmenu
  link.OWN.verticalmenu = function(next, c, op, args, cmd)
    local vm = c and c.vm
    local game = mod.game
    local corner = mapId(c)
    local shelf = vm and PrizeCorner.shelfOf(corner, vm.menuHeader)
    if not (shelf and game and game.stack and game.world) then
      if vertical then return vertical(next, c, op, args, cmd) end
      return next(c, op, args, cmd)
    end
    local lines = PrizeCorner.lines(scripts(), vm.cmdList, vm.cmdIndex)
    PrizeCorner.run(vm, game, corner, shelf, lines, Log)
    return nil
  end
  if Log then Log.say("prize corner: the Game Corners' prizes on the shop's cards") end
  return true
end

return PrizeCorner
