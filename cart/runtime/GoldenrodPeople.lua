-- Goldenrod's new people: the mint tea in the Flower Shop,
-- the stone clerk in Dept. Store 4F, Mr. Hyper's brother and Mr. Efficient
-- in the PokeCom Center 1F.  None of the four is in Polished 3.2.3; they are
-- gpicart's additions (his earlier port's mints plan and IV/EV plan), with the
-- decisions of phase12-plan.md:
--
--   * The tea: ¥500, from the start, brewed on the spot (no Mint Leaf).  A
--     mon (an egg refused with Celadon's "tea egg" line), then the nature:
--     the stat it raises, then one of that row's five natures by name.  The
--     nature it already has costs nothing; B anywhere costs nothing.  The
--     lines are Celadon's (maps/CeladonMansion1F.asm) where they fit.
--   * The clerk: Leaf, Fire, Water, Thunder, Ice, Moon, Sun, Dusk and Shiny
--     Stone at their ROM price (¥3000); no Linking Cord (the phase 6 rule:
--     the Cord's rows evolve at level 37).
--   * Mr. Hyper's brother: BUY (Bottle Caps, ¥100, the ROM's price) / TRAIN
--     / QUIT.  One cap trains every stat at once (Hyper Training: the stat
--     reads DV 15, the stored DV, Hidden Power and breeding stay), with no
--     level requirement.  Refused for an egg and for a mon whose six stats
--     already read 15.  The lines are Mr. Hyper's (CeladonHotelRoom2.asm)
--     where they fit.  His shop also sells the Ability Capsule and the
--     Ability Patch at their ROM price (¥1000 each; gpicart, 2026-11-18:
--     a comfort for the players short of time, beside the caps).
--   * Mr. Efficient: ¥500 for the EV editor (ui/EVEditor.lua): steps of 4,
--     SELECT to 0, 252 a stat and 510 in all with Modern EVs, 252 and no
--     total with Classic, closed with EVs Off.  Charged only when a change
--     is confirmed.
--
-- The four are objects with a one-command script ("cart:people:<who>")
-- whose command runs the conversation below in the script VM.  The tea and
-- the clerk are added to their maps when the data is routed.
--
-- Phase 30, PR 1 (gpicart's): Mr. Hyper's brother and Mr. Efficient are there
-- only with CASUAL on (Options.casual), decided on each load of the map
-- (DailyObjects' providers); without it a Bottle Cap no longer trains six
-- stats (GoldCap.lua), so the brother would have nothing to sell.  What
-- they did for a save stays done.
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or ""):gsub("GoldenrodPeople$", "")

local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local People = {}

People.TEA_PRICE = 500
People.EDIT_PRICE = 500

-- The prices with CASUAL (Options.price), and the lines
-- that say them ({PRICE}).
local function thousands(n)
  local s = tostring(math.floor(n))
  return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
People.thousands = thousands
function People.price(save, base) return require(ROOT .. "Options").price(save, base) end
function People.priced(text, price)
  return (text:gsub("{PRICE}", function() return thousands(price) end))
end
local function saveOf(env) return env.save and env.save() or nil end
People.OP = "cart_people"
People.SCRIPT_PREFIX = "cart:people:"

People.STONES = {
  "LEAF_STONE", "FIRE_STONE", "WATER_STONE", "THUNDERSTONE", "ICE_STONE",
  "MOON_STONE", "SUN_STONE", "DUSK_STONE", "SHINY_STONE",
}
People.CAPS = { "BOTTLE_CAP", "ABILITY_CAP", "ABILITYPATCH" }
-- Polished's marts are 0..43; the cart's two lists sit past them, staged
-- into the engine's last slot when opened (Items.martFor).
People.STONE_MART = 200
People.CAP_MART = 201

-- The objects.  Cells read from the ROM's .ablk and collision (and seen in
-- PyBoy): each is floor, off the counters and the walls, and leaves the
-- maps' paths open.  `face` is the cell the player talks from.
People.NPCS = {
  mintTea = {
    map = "GOLDENROD_FLOWER_SHOP", x = 4, y = 1, sprite = "SPRITE_AROMA_LADY",
    movement = "STANDING_DOWN",
  },
  stones = {
    map = "GOLDENROD_DEPT_STORE_4F", x = 15, y = 5, sprite = "SPRITE_CLERK",
    movement = "STANDING_UP",
  },
  hyper = {
    map = "GOLDENROD_POKECOM_CENTER_1F", x = 31, y = 8, sprite = "SPRITE_POKEFAN_M",
    movement = "STANDING_LEFT",
  },
  efficient = {
    map = "GOLDENROD_POKECOM_CENTER_1F", x = 31, y = 6, sprite = "SPRITE_GENTLEMAN",
    movement = "STANDING_LEFT",
  },
}
People.ORDER = { "mintTea", "stones", "hyper", "efficient" }
-- The two only with CASUAL.
People.CASUAL = { hyper = true, efficient = true }
People.TAG = "goldenrodcasual"

-- ------------------------------------------------------------ the lines
-- {PROMPT} waits for A before the next box; the last line of a talk too.

local RomLines = require(ROOT .. "RomLines")

-- The lines that are Polished's: Celadon's mint tea lady and Mr. Hyper, by
-- their texts' labels (RomPlaces.lua), from the ROM (RomLines).
local TEA_AND_HYPER = {
  -- A greeting that puts Celadon's line between the cart's.
  teaHello = function()
    local line = RomLines.line(PLACE["CeladonMansionManagerScript.Done#1"])
    return "Oh, hello,\ndearie.\f" .. line .. "\fA cup is ¥{PRICE}.\nCare for one?"
  end,
  teaWhich = PLACE["CeladonMansionManagerScript.AcceptedText"],
  teaEgg = PLACE["CeladonMansionManagerScript.Egg#1"],
  teaServe = PLACE["CeladonMansionManagerScript.TeaIsReadyText"],
  teaChanged = PLACE["CeladonMansionManagerScript.MonLooksDifferentText"],
  teaBye = PLACE["CeladonMansionManagerScript.RefusedText"],
  hyperWhich = PLACE["MrHyperScript.TextTrainWho"],
  hyperDone = PLACE["MrHyperScript.TextGotStronger"],
  -- His first box, then the brother's own.
  hyperNoCaps = function()
    local line = RomLines.line(PLACE["MrHyperScript.TextNoBottleCaps"])
    return (line:match("^(.-)\f") or line) .. "\fI sell them right\nhere, you know!"
  end,
}

People.TEXT = RomLines.table(TEA_AND_HYPER, {
  -- The cart's own: the tea's price and menus.
  teaNoMoney = "Oh my, you don't\nhave enough money,\vdearie.",
  teaRaise = "What should the\ntea bring out?",
  teaNature = "And which nature\nwould suit it?",
  teaSame = "{STRBUF} already\nhas that nature!\fThis cup is on\nthe house, dearie.",
  -- Mr. Hyper's brother's own (his goodbye is after MrHyperScript's).
  hyperHello = "I'm Mr. Hyper's\nbrother!\fHe trains Pokémon\nin Kanto, but I\vdo it right here!\fOne Bottle Cap and\nI'll Hyper Train\vall stats at once!\fI sell caps, and\nAbility Capsules\vand Patches too!",
  hyperAsk = "So, what'll it be?",
  hyperMore = "Anything else?",
  hyperEgg = "An Egg can't do\nany training!",
  hyperMaxed = "{STRBUF}'s stats\nare already maxed\vout!",
  hyperBye = "Come back anytime!\nThe Hyper brothers\vwill always be\vhyped up to see\vyou!",
  -- Mr. Efficient's own.
  effHello = "I'm Mr. Efficient.\fFor ¥{PRICE} I can\nset a Pokémon's\veffort just the\vway you like it.\fShall I?",
  effOff = "I'm Mr. Efficient.\fHm… Pokémon don't\nseem to put in any\veffort these days.\fCome back if that\never changes.",
  effNoMoney = "You don't have\nenough money.",
  effWhich = "Which Pokémon?",
  effEgg = "An Egg hasn't put\nin any effort yet.",
  effConfirm = "Those EVs cost\n¥{PRICE}. Shall I\vset them?",
  effDone = "Done! {STRBUF}\nis all set.",
  effNone = "Nothing changed,\nso no charge.",
  effBye = "Efficiency is\neverything!",
  -- Without the Stat Scope (InfoUnlocks.lua): the numbers they work on
  -- cannot be read yet.
  hyperScope = "Hyper Training?\nYou couldn't even\vsee the results!"
    .. "\fCome back with a\nStat Scope. The\vGym Leader here\vhas one, I hear!",
  effScope = "I'm Mr. Efficient.\fYou can't read\nEVs yet, so this\vwould be wasted."
    .. "\fCome back with a\nStat Scope. The\vGym Leader here\vhas one, I hear!",
})

-- Whether the save can read IVs and EVs (the Stat Scope, or INFO All).
function People.canRead(env)
  return require(ROOT .. "InfoUnlocks").has(saveOf(env), "STAT_SCOPE")
end

People.MENU_HYPER = { "Buy", "Train", "Quit" }
People.RAISE_LABELS = { "Attack", "Defense", "Speed", "Sp.Atk", "Sp.Def" }
People.SHORT = { "Atk", "Def", "Spe", "SpA", "SpD" }

-- ------------------------------------------------------------ the tea

local function Stats() return require(ROOT .. "battle.Stats") end

local isEgg = Util.isEgg
People.isEgg = isEgg

-- "ADAMANT" -> "Adamant".
function People.natureLabel(name)
  name = tostring(name or "")
  return name:sub(1, 1) .. name:sub(2):lower()
end

-- The five natures that raise stat `row` (1 Attack .. 5 Sp.Def), in
-- nature_constants order: the lowered stat is the column.  The neutral one
-- (row = column) raises and lowers the same stat.
function People.natureRow(row)
  local out = {}
  for col = 1, 5 do out[col] = Stats().NATURES[(row - 1) * 5 + col] end
  return out
end

-- The menu labels of a row: the name and the stat it lowers.
function People.natureLabels(row)
  local out = {}
  for col, name in ipairs(People.natureRow(row)) do
    if col == row then
      out[col] = People.natureLabel(name)
    else
      local label = People.natureLabel(name)
      out[col] = label .. string.rep(" ", 8 - #label) .. "-" .. People.SHORT[col]
    end
  end
  return out
end

local function restat(mon, data)
  require(ROOT .. "battle.Identity").restat(mon, data)
end

-- The tea: "egg", "same" (nothing to charge) or "changed".
function People.brew(mon, nature, data)
  if isEgg(mon) then return "egg" end
  local S = Stats()
  if type(mon.dvs) ~= "table" or not S.isPolished(mon.dvs) then return "egg" end
  if mon.dvs.nature == nature then return "same" end
  if not S.natureIndex(nature) then return "same" end
  mon.dvs.nature = nature
  restat(mon, data)
  return "changed"
end

-- ------------------------------------------------------------ Hyper Training

-- The stats a cap would still raise: those that do not read 15 yet.
function People.untrained(mon)
  local S = Stats()
  local d = S.view(mon.dvs)
  local hyper = type(mon.dvs) == "table" and mon.dvs.hyperTrained or {}
  local out = {}
  for _, key in ipairs(S.ORDER) do
    if not (hyper and hyper[key]) and (d[key] or 0) < S.MAX_DV then out[#out + 1] = key end
  end
  return out
end

-- nil when a cap can train the mon, else "egg" or "maxed".
function People.trainRefusal(mon)
  if isEgg(mon) or type(mon) ~= "table" then return "egg" end
  if #People.untrained(mon) == 0 then return "maxed" end
  return nil
end

-- One cap: every stat below 15 is Hyper Trained.  The HP lost stays lost.
function People.train(mon, data)
  if People.trainRefusal(mon) then return false end
  local keys = People.untrained(mon)
  mon.dvs.hyperTrained = mon.dvs.hyperTrained or {}
  for _, key in ipairs(keys) do mon.dvs.hyperTrained[key] = true end
  restat(mon, data)
  return true, keys
end

-- ------------------------------------------------------------ the EV editor

People.EV_STEP = 4

-- The editor's limits for an EV mode: per stat and in all (nil: none), or
-- nil when the EVs are off.
function People.evLimits(mode)
  local S = Stats()
  if mode == "modern" then return S.MAX_EV, S.EV_LIMIT end
  if mode == "classic" then return S.MAX_EV, nil end
  return nil
end

function People.evMode()
  local s = Stats().settings() or {}
  return s.evs or "modern"
end

-- The mon's EVs as a copy in the six-key shape.
function People.evsOf(mon)
  local S = Stats()
  local view = S.evView(mon.statExp)
  local out = S.newEVs()
  for _, key in ipairs(S.ORDER) do out[key] = view[key] or 0 end
  return out
end

-- One step of `key` by `delta` (+4 or -4): down to 0, up to the stat's cap
-- and what the total leaves.  A value off the grid of 4 lands on it.
function People.step(evs, key, delta, mode)
  local per, total = People.evLimits(mode)
  if not per then return evs[key] end
  local value = evs[key] or 0
  if delta < 0 then
    value = value % People.EV_STEP ~= 0 and value - value % People.EV_STEP or value + delta
    value = math.max(0, value)
  else
    local room = per
    if total then
      local others = Stats().evTotal(evs) - (evs[key] or 0)
      room = math.min(per, total - others)
    end
    value = math.min(room, value - value % People.EV_STEP + delta)
    value = math.max(value, math.min(evs[key] or 0, room))
  end
  evs[key] = value
  return value
end

function People.sameEVs(a, b)
  for _, key in ipairs(Stats().ORDER) do
    if (a[key] or 0) ~= (b[key] or 0) then return false end
  end
  return true
end

function People.applyEVs(mon, evs, data)
  local S = Stats()
  local out = S.newEVs()
  for _, key in ipairs(S.ORDER) do out[key] = evs[key] or 0 end
  mon.statExp = out
  restat(mon, data)
end

-- The stats the edited EVs would give (the editor's preview).
function People.preview(mon, evs, data)
  local S = Stats()
  local def = data and data.pokemon and data.pokemon[mon.species]
  if not (def and def.baseStats) then return mon.stats or {} end
  local Forms = require(ROOT .. "Forms")
  return S.calc(Forms.baseStats(data, def.baseStats, mon.dvs), mon.dvs, mon.level or 1, evs)
end

-- ------------------------------------------------------------ the objects

-- Polished's object_event shape after Objects.normalize: Crystal's movement
-- number, the hours mask, a script of our own.
function People.object(who, npc, index, sprites)
  local Objects = require(ROOT .. "Objects")
  local sprite = sprites and sprites[npc.sprite]
  return {
    index = index,
    x = npc.x, y = npc.y,
    sprite = npc.sprite,
    spriteId = sprite and sprite.index or nil,
    palette = sprite and sprite.palette or "PAL_OW_RED",
    paletteId = sprite and sprite.paletteId or 0,
    movement = Objects.CRYSTAL_MOVEMENT[npc.movement],
    polishedMovement = "SPRITEMOVEDATA_" .. npc.movement,
    hours = { -1, -1 },
    timeOfDay = 255,
    polishedTimeOfDay = 255,
    radius = { x = 0, y = 0 },
    sight = 0,
    type = "OBJECTTYPE_SCRIPT", typeId = 0,
    scriptKey = People.SCRIPT_PREFIX .. who,
    cartPerson = who,
  }
end

function People.script(who)
  return {
    { op = "faceplayer" },
    { op = "opentext" },
    { op = People.OP, who = who },
    { op = "closetext" },
    { op = "end" },
  }
end

-- Adds the tea and the clerk to the maps once, and every script.  Returns
-- how many were added.
function People.install(maps, scripts, sprites)
  local added = 0
  for _, who in ipairs(People.ORDER) do
    local npc = People.NPCS[who]
    local def = maps and maps[npc.map]
    if scripts then scripts[People.SCRIPT_PREFIX .. who] = People.script(who) end
    if type(def) == "table" and not People.CASUAL[who] then
      def.objects = def.objects or {}
      local present = false
      for _, obj in ipairs(def.objects) do
        if obj.cartPerson == who then present = true end
      end
      if not present then
        def.objects[#def.objects + 1] = People.object(who, npc, #def.objects + 1, sprites)
        added = added + 1
      end
    end
  end
  return added
end

-- The CASUAL pair for `mapId` on `save` (DailyObjects' provider shape).
function People.casualObjects(save, mapId, sprites)
  if not require(ROOT .. "Options").casual(save) then return nil end
  local out = {}
  for _, who in ipairs(People.ORDER) do
    local npc = People.NPCS[who]
    if People.CASUAL[who] and npc.map == mapId then
      local obj = People.object(who, npc, 0, sprites)
      obj.cartDaily = People.TAG
      out[#out + 1] = obj
    end
  end
  return #out > 0 and out or nil
end

function People.provider(world, mapId)
  local game = world and world.game
  local data = game and game.data
  return People.casualObjects(game and game.save, mapId, data and (rawget(data, "gen2Sprites") or data.sprites))
end

-- ------------------------------------------------------------ the talks

-- The VM side, so the talks can be tested with a fake: vm:showRaw,
-- coroutine.yield for yes/no and menus, selectMon, block.
local function S() return require("src.script.gen2.Specials").shared end

local function setName(vm, mon, env)
  vm:setStringBuffer(env.name(mon))
end

local function yesNo(vm, text)
  S().showRawHeld(vm, text)
  return coroutine.yield({ kind = "yesorno" }) and true or false
end

-- A cart menu row in Polished's case: "GUEST BOOK" -> "Guest Book".  A
-- row with a lowercase letter is already written as shown; short codes
-- (TM, BP, ...) stay in capitals.
People.KEEP_CAPS = { TM = true, HM = true, BP = true, IV = true, EV = true, PC = true, HP = true, ID = true, ["3D"] = true }
function People.mixedCase(label)
  if type(label) ~= "string" or label:find("%l") then return label end
  return (label:gsub("[^ ]+", function(word)
    if People.KEEP_CAPS[word] then return word end
    return word:sub(1, 1) .. word:sub(2):lower()
  end))
end

-- A vertical menu at the right of the screen, the text left standing; 0 on B.
function People.menuHeader(items, width)
  width = width or 0
  local shown = {}
  for i, label in ipairs(items) do shown[i] = People.mixedCase(label) end
  items = shown
  for _, label in ipairs(items) do width = math.max(width, #label) end
  local right = 19
  local left = right - width - 2
  return {
    top = 0, left = left, right = right, bottom = #items * 2 + 1,
    dataFlags = 0x80, items = items,
  }
end

-- The question stays in the text box under the menu.  The VM takes a
-- standing box down before any request but text and yes/no, so with a game
-- the box and the menu are pushed together (env.menu); a bare VM (the
-- tests) gets the plain `verticalmenu` request.
local function menu(vm, text, items, env)
  if env and env.menu then
    local body = text:gsub("{STRBUF}", (vm.stringBuffer or ""):gsub("%%", "%%%%"))
    return S().block(vm, function(done) env.menu(body, People.menuHeader(items), done) end) or 0
  end
  S().showRawHeld(vm, text)
  return coroutine.yield({ kind = "menu", style = "vertical", header = People.menuHeader(items) }) or 0
end

local function money(env) return env.money() end

-- The tea.  `own` (the house's trainer, HouseServices.lua): lines in
-- place of the lady's, by TEXT key without "tea" ({ hello, which, egg,
-- serve, changed, bye, noMoney, same }).  Answers what happened: "no",
-- "poor", "none", "egg", "same", "changed" (nil when the brew failed).
function People.talkTea(vm, env, own)
  local T = People.TEXT
  own = own or {}
  local function line(key) return own[key] or T["tea" .. key:sub(1, 1):upper() .. key:sub(2)] end
  local price = People.price(saveOf(env), People.TEA_PRICE)
  if not yesNo(vm, People.priced(line("hello"), price)) then vm:showRaw(line("bye")) return "no" end
  if money(env) < price then vm:showRaw(line("noMoney")) return "poor" end
  vm:showRaw(line("which"))
  local _, mon = S().selectMon(vm, "choose")
  if not mon then vm:showRaw(line("bye")) return "none" end
  if isEgg(mon) then vm:showRaw(line("egg")) return "egg" end
  setName(vm, mon, env)
  local row = menu(vm, T.teaRaise, People.RAISE_LABELS, env)
  if row < 1 or row > 5 then vm:showRaw(line("bye")) return "none" end
  local col = menu(vm, T.teaNature, People.natureLabels(row), env)
  if col < 1 or col > 5 then vm:showRaw(line("bye")) return "none" end
  local nature = People.natureRow(row)[col]
  if mon.dvs and mon.dvs.nature == nature then vm:showRaw(line("same")) return "same" end
  vm:showRaw(line("serve"))
  if People.brew(mon, nature, env.data()) ~= "changed" then return nil end
  -- Cap's mint tea tip is found (Tips.lua).
  pcall(function() require(ROOT .. "Tips").use(saveOf(env), "tea") end)
  env.pay(price)
  if env.sfx then env.sfx("Sfx_Transaction") end
  vm:showRaw(line("changed"))
  return "changed"
end

-- The brother's TRAIN: a cap, a Pokemon, every stat.  Also the house's
-- trainer's HYPER TRAIN (HouseServices.lua), with `noCaps` for
-- the line when there is no cap (he sells none).  Answers what happened.
-- The cap is GoldCap's rule (a Gold Bottle Cap, or with CASUAL
-- any cap, an ordinary one first).
function People.hyperTrain(vm, env, noCaps)
  local T = People.TEXT
  local GoldCap = require(ROOT .. "GoldCap")
  local cap = GoldCap.spendFor(env.save and env.save() or nil, env.count)
  if not cap then
    vm:showRaw(noCaps or T.hyperNoCaps)
    return "nocaps"
  end
  vm:showRaw(T.hyperWhich)
  local _, mon = S().selectMon(vm, "choose")
  if not mon then return "none" end
  local why = People.trainRefusal(mon)
  if why == "egg" then
    vm:showRaw(T.hyperEgg)
    return "egg"
  end
  setName(vm, mon, env)
  if why == "maxed" then
    vm:showRaw(T.hyperMaxed)
    return "maxed"
  end
  People.train(mon, env.data())
  env.take(cap)
  vm:showRaw(T.hyperDone)
  return "trained"
end

function People.talkHyper(vm, env)
  local T = People.TEXT
  vm:showRaw(T.hyperHello)
  local prompt = T.hyperAsk
  while true do
    local choice = menu(vm, prompt, People.MENU_HYPER, env)
    prompt = T.hyperMore
    if choice == 1 then
      S().block(vm, function(done) env.shop(People.CAP_MART, done) end)
    elseif choice == 2 and not People.canRead(env) then
      vm:showRaw(T.hyperScope)
    elseif choice == 2 then
      People.hyperTrain(vm, env)
    else
      return vm:showRaw(T.hyperBye)
    end
  end
end

-- `own` (the house's trainer): lines in place of his greeting,
-- his goodbye and his "EVs Off" line ({ hello, bye, off }).
function People.talkEfficient(vm, env, own)
  local T = People.TEXT
  own = own or {}
  if not People.evLimits(People.evMode()) then return vm:showRaw(own.off or T.effOff) end
  if not own.hello and not People.canRead(env) then return vm:showRaw(T.effScope) end
  local price = People.price(saveOf(env), People.EDIT_PRICE)
  if not yesNo(vm, People.priced(own.hello or T.effHello, price)) then return vm:showRaw(own.bye or T.effBye) end
  if money(env) < price then return vm:showRaw(T.effNoMoney) end
  vm:showRaw(T.effWhich)
  local _, mon = S().selectMon(vm, "choose")
  if not mon then return vm:showRaw(own.bye or T.effBye) end
  if isEgg(mon) then return vm:showRaw(T.effEgg) end
  setName(vm, mon, env)
  local evs = S().block(vm, function(done) env.editor(mon, done) end)
  if type(evs) ~= "table" or People.sameEVs(evs, People.evsOf(mon)) then return vm:showRaw(T.effNone) end
  if not yesNo(vm, People.priced(T.effConfirm, price)) then return vm:showRaw(T.effNone) end
  People.applyEVs(mon, evs, env.data())
  env.pay(price)
  if env.sfx then env.sfx("Sfx_Transaction") end
  vm:showRaw(T.effDone)
end

People.TALKS = {
  mintTea = People.talkTea,
  hyper = People.talkHyper,
  efficient = People.talkEfficient,
}

-- ------------------------------------------------------------ the wiring

function People.env(mod)
  local Items = require(ROOT .. "Items")
  local function game() return mod.game end
  local env = {}
  function env.data() return game() and game().data end
  function env.save() return game() and game().save end
  function env.money()
    local w = game() and game().world
    return w and w:money(0) or 0
  end
  function env.pay(amount)
    local w = game() and game().world
    if w then w:setMoney(0, math.max(0, w:money(0) - amount)) end
  end
  function env.count(id)
    local save = game() and game().save
    return save and save.inventory and save.inventory[Items.engineId(id)] or 0
  end
  function env.take(id)
    local g = game()
    if g and g.save then require("src.inventory.Bag").remove(g.save, Items.engineId(id), 1, g.data) end
  end
  function env.name(mon)
    local data = env.data()
    local def = data and data.pokemon and data.pokemon[mon.species]
    return mon.nickname or (def and def.name) or tostring(mon.species)
  end
  function env.sfx(name)
    local w = game() and game().world
    if w and w.playSfxNamed then w:playSfxNamed(name) end
  end
  -- The cap shop: the standard mart's buy list straight away.
  function env.shop(martId, done)
    local g = game()
    local w = g and g.world
    if not (w and w.openMart) then return done() end
    People.state.buyOnly = true
    People.stage(g, martId)
    w:openMart(0, Items.STAGE_SLOT, function() done() end)
  end
  -- `style`: "vertical" (the default) or "2d" (a header with a grid).
  function env.menu(text, header, done, style)
    local g = game()
    local w = g and g.world
    if not (g and g.stack and w and w.openScriptMenu) then return done(0) end
    local TextBox = require("src.render.TextBox")
    local box = TextBox.new(g, text, nil, { instant = true, stay = {} })
    g.stack:push(box)
    w.lastText = text
    w:openScriptMenu(header, style or "vertical", function(index)
      if g.stack:top() == box then g.stack:pop() end
      done(index or 0)
    end)
  end
  function env.editor(mon, done)
    local g = game()
    local ok = g and pcall(require("src.ui.Screens").push, g, "GleamingEVEditor", {
      mon = mon,
      onDone = function(evs)
        g.stack:pop()
        done(evs or false)
      end,
    })
    if not ok then done(false) end
  end
  return env
end

People.state = {}

-- The cart's lists into the engine's staging slot.
function People.stage(game, martId)
  local Items = require(ROOT .. "Items")
  local marts = game and game.data and game.data.gen2Marts
  local list = Items.state and Items.state.lists and Items.state.lists[martId]
  if marts and list then
    marts.lists = marts.lists or {}
    local copy = {}
    for i, id in ipairs(list) do copy[i] = id end
    marts.lists[Items.STAGE_SLOT + 1] = copy
  end
end

function People.lists()
  local Items = require(ROOT .. "Items")
  local function ids(list)
    local out = {}
    for i, id in ipairs(list) do out[i] = Items.engineId(id) end
    return out
  end
  return { [People.STONE_MART] = ids(People.STONES), [People.CAP_MART] = ids(People.CAPS) }
end

function People.apply(mod, link, Log)
  local Items = require(ROOT .. "Items")
  local game = mod.game
  local data = game and game.data
  local added = 0
  if data then
    added = People.install(data.gen2Maps, data.gen2Scripts, rawget(data, "gen2Sprites") or data.sprites)
  end
  if Items.state and Items.state.lists then
    for id, list in pairs(People.lists()) do Items.state.lists[id] = list end
  end
  -- The clerk is a plain `pokemart`: STANDARD, the stone list.
  if data and data.gen2Scripts then
    data.gen2Scripts[People.SCRIPT_PREFIX .. "stones"] = {
      { op = "faceplayer" }, { op = "opentext" },
      -- Cap's stone tip is found (Tips.lua's op).
      { op = "cart_tips", use = "stones" },
      { op = "pokemart", martType = 0, martId = People.STONE_MART, args = { 0, People.STONE_MART % 256, 0 } },
      { op = "closetext" }, { op = "end" },
    }
  end
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register(People.TAG, People.provider)
  local env = People.env(mod)
  People.state.env = env
  if link and link.OWN then
    link.OWN[People.OP] = function(_, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local talk = cmd and People.TALKS[cmd.who]
      if vm and talk then talk(vm, env) end
      return nil
    end
  end
  -- The cap shop opens on its buy list (no BUY / SELL / QUIT).
  local MartMenu = require("src.ui.gen2.MartMenu")
  local newMart = Patch.original(MartMenu, "new")
  Patch.wrap(MartMenu, "new", function(g, opts, ...)
    local self = newMart(g, opts, ...)
    if People.state.buyOnly then
      People.state.buyOnly = nil
      if self.martType == "STANDARD" and self.phase == "top" then
        self.cartCapShop = true
        self:enterBuy()
      end
    end
    return self
  end)
  if Log then
    Log.say("goldenrod people: %d added (the mint tea, the stone clerk; Mr. Hyper's brother and Mr. Efficient with CASUAL)", added)
  end
  return added
end

return People
