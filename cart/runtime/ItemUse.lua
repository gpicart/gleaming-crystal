-- Polished's items used from the bag.
--
-- The engine uses a bag item on a party mon through the `item_effects`
-- registry, keyed by the item's engine id (src/core/gen2/ItemEffects.lua,
-- `recordFor`): a record is { action, use(ctx), field, battle, needsTarget },
-- where `action` is the family the party menu and the battle branch on
-- ("heal" animates the HP bar, "stone" opens the evolution) and `use` answers
-- { used, text }.  Its own records are Crystal's amounts.  Polished's are in
-- the item's attribute parameter (data/items/attributes.asm, the cache's
-- `heldParameter`), read by engine/items/item_effects.asm:
--
--   RestoreHPEffect     the parameter is the HP (255 is all of it), except
--                       the Sitrus Berry (a quarter of the max HP) and the
--                       Figy Berry (a third): GetHealingItemAmount
--   HealStatusEffect    the parameter is the status mask (1 << PSN, SLP_MASK,
--                       255 for every status): UseStatusHealer
--   EnergyPowder/Root   RestoreHPEffect with the bitter happiness drop
--   RestorePPEffect     10 PP for the Ether, the Elixir and the Leppa Berry,
--                       all of it for the Max ones (RestorePP); the PP Up
--                       adds one boost, the PP Max three
--   EvoStoneEffect      Polished's nine stones (Ice, Dusk and Shiny are new)
--   SweetHoney          SweetScent from the bag (engine/events/sweet_honey.asm)
--   AbilityCap/Patch    swap the two regular abilities, or a regular one and
--                       the hidden one, after "Change ability to X?"
--
-- So the cart registers one record per item whose amount or family differs
-- from Crystal's, over the engine's id, built from the cache's parameter.
-- The lines are Polished's own, from rom_text.lua by label.  The vitamins
-- are battle/Identity.lua's.  The trade items used like a stone
-- are PR 2's (Evolutions.lua), and the Old Rod's groups are Fishing.lua's.
--
-- Mechanisms: the `item_effects` registry (every record here); a wrap of
-- World:useFieldItem for the Sweet Honey (the engine's field-item switch has
-- no registry); a wrap of Game2:usePartyItem for the Ability Capsule and the
-- Ability Patch (a record answers at once, and these two ask YES/NO first),
-- listed in docs/dev/cart-seams.md.
local RUNTIME = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. "."
local Patch = require(RUNTIME .. "Patch")
local ItemUse = {}

-- Polished's routine family per Polished id (the .ItemEffects table of
-- engine/items/item_effects.asm), for the items the engine has a record of
-- its own or that the stretch gives.  Anything absent keeps the engine's.
ItemUse.FAMILY = {
  POTION = "hp", SUPER_POTION = "hp", HYPER_POTION = "hp", MAX_POTION = "hp",
  FRESH_WATER = "hp", SODA_POP = "hp", LEMONADE = "hp", MOOMOO_MILK = "hp",
  ORAN_BERRY = "hp", SITRUS_BERRY = "hp", FIGY_BERRY = "hp", BERRY_JUICE = "hp",
  ENERGYPOWDER = "bitterHp", ENERGY_ROOT = "bitterHp",
  ANTIDOTE = "status", BURN_HEAL = "status", PARALYZEHEAL = "status",
  AWAKENING = "status", ICE_HEAL = "status", FULL_HEAL = "status",
  RAGECANDYBAR = "status", PEWTERCRUNCH = "status", HEAL_POWDER = "bitterStatus",
  CHERI_BERRY = "status", CHESTO_BERRY = "status", PECHA_BERRY = "status",
  RAWST_BERRY = "status", ASPEAR_BERRY = "status", LUM_BERRY = "status",
  ETHER = "pp", MAX_ETHER = "pp", ELIXIR = "pp", MAX_ELIXIR = "pp", LEPPA_BERRY = "pp",
  PP_UP = "ppUp", PP_MAX = "ppUp",
  LEAF_STONE = "stone", FIRE_STONE = "stone", WATER_STONE = "stone",
  THUNDERSTONE = "stone", ICE_STONE = "stone", MOON_STONE = "stone",
  SUN_STONE = "stone", DUSK_STONE = "stone", SHINY_STONE = "stone",
  -- EvoStoneEffect too: the Alolan forms (Evolutions.forms gives the form)
  ODD_SOUVENIR = "stone",
}

-- RestorePP: these two fill the move; the rest add 10.
ItemUse.PP_ALL = { MAX_ETHER = true, MAX_ELIXIR = true }
ItemUse.PP_EACH = { ELIXIR = true, MAX_ELIXIR = true }
-- RestorePPEffect .do_ppup: the PP Max loops three boosts.
ItemUse.PP_BOOSTS = { PP_UP = 1, PP_MAX = 3 }

-- EnergyPowderEnergyRootCommon and HealPowder: the Happiness event.
ItemUse.BITTER = { ENERGYPOWDER = "BITTERPOWDER", ENERGY_ROOT = "ENERGYROOT",
  HEAL_POWDER = "BITTERPOWDER" }

-- UseStatusHealer's mask, as the engine's status classes.
ItemUse.MASK = { [8] = "psn", [16] = "brn", [64] = "par", [32] = "frz", [7] = "slp", [255] = "all" }

-- PARTYMENUTEXT_HEAL_* (engine/pokemon/party_menu.asm), by class.
ItemUse.STATUS_LABEL = {
  psn = "_CuredOfPoisonText", par = "_RidOfParalysisText", brn = "_BurnWasHealedText",
  frz = "_WasDefrostedText", slp = "_WokeUpText", all = "_HealthReturnedText",
}

-- The engine's status spellings, folded as its own STATUS_CLASS does.
local STATUS_CLASS = {
  psn = "psn", poison = "psn", toxic = "psn", brn = "brn", burn = "brn",
  frz = "frz", freeze = "frz", par = "par", paralysis = "par", paralyze = "par",
  slp = "slp", sleep = "slp",
}

-- Fallback lines, for a cache without the label (they are Polished's).
local FALLBACK = {
  _RecoveredSomeHPText = "{STRBUF}\nrecovered {NUM}HP!",
  _CuredOfPoisonText = "{STRBUF}'s\ncured of poison.",
  _RidOfParalysisText = "{STRBUF}'s\nrid of paralysis.",
  _BurnWasHealedText = "{STRBUF}'s\nburn was healed.",
  _WasDefrostedText = "{STRBUF}\nwas defrosted.",
  _WokeUpText = "{STRBUF}\nwoke up.",
  _HealthReturnedText = "{STRBUF}'s\nhealth returned.",
  _ItemLooksBitterText = "It looks bitter…",
  _PPRestoredText = "PP was restored.",
  Text_PPIsMaxedOut = "{STRBUF}'s PP\nis maxed out.",
  Text_PPsIncreased = "{STRBUF}'s PP\nincreased.",
  Text_PPsMaximized = "{STRBUF}'s PP\nmaximized.",
  ChangeAbilityToText = "Change ability to\n{STRBUF}?",
  AbilityChangedText = "The ability was\nchanged!",
  _UseSweetHoneyText = "{PLAYER} spread\nthe Sweet Honey!",
  _SweetHoneyNothingText = "Looks like there's\nnothing here…",
}
ItemUse.NO_EFFECT = "It won't have any\neffect."

-- A label's text with its slots filled in order: {STRBUF} and {NUM} take the
-- next value, {PLAYER} stays for the text box, the endings go.
function ItemUse.line(romText, label, ...)
  local text = romText and romText[label]
  if type(text) ~= "string" then text = FALLBACK[label] or label end
  text = text:gsub("{PROMPT}", ""):gsub("{DONE}", ""):gsub("[\f\v\n ]+$", "")
  local values, i = { ... }, 0
  return (text:gsub("{(%u+)}", function(slot)
    if slot == "STRBUF" or slot == "NUM" then
      i = i + 1
      return tostring(values[i] == nil and "" or values[i])
    end
    return nil
  end))
end

local function monName(mon)
  return (mon and (mon.nickname or mon.name or mon.species)) or "?"
end

local function maxHpOf(mon)
  return mon.maxHp or (mon.stats and mon.stats.hp) or 0
end

local function fainted(mon) return (mon.hp or 0) <= 0 end

local function clearStatus(mon)
  mon.status, mon.statusTurns, mon.toxicCounter = nil, nil, nil
end

local function happiness(mon, event)
  if not event then return end
  local ok, Happiness = pcall(require, "src.core.gen2.Happiness")
  if ok and Happiness.change then Happiness.change(mon, event) end
end

-- GetHealingItemAmount: the HP the item restores on `mon`.
function ItemUse.healAmount(polishedId, param, mon)
  local maxHp = maxHpOf(mon)
  if polishedId == "SITRUS_BERRY" then return math.max(1, math.floor(maxHp / 4)) end
  if polishedId == "FIGY_BERRY" then return math.max(1, math.floor(maxHp / 3)) end
  if param == 255 then return 999 end
  return param or 0
end

-- The record for one Polished item: nil when the family is not one this
-- module answers.  `param` is the cache's heldParameter, `romText` the
-- cache's rom_text.lua.
function ItemUse.record(polishedId, param, romText)
  local family = ItemUse.FAMILY[polishedId]
  if not family then return nil end
  local function noEffect() return { used = false, text = ItemUse.NO_EFFECT } end
  local bitter = ItemUse.BITTER[polishedId]

  if family == "hp" or family == "bitterHp" then
    return { action = "heal", field = true, needsTarget = true, use = function(ctx)
      local mon = ctx.mon or ctx.target
      if type(mon) ~= "table" or mon.isEgg then return noEffect() end
      local maxHp = maxHpOf(mon)
      -- ItemRestoreHP: a fainted or full mon refuses.
      if fainted(mon) or (mon.hp or 0) >= maxHp then return noEffect() end
      local before = mon.hp or 0
      mon.hp = math.min(maxHp, before + ItemUse.healAmount(polishedId, param, mon))
      happiness(mon, bitter)
      local text = ItemUse.line(romText, "_RecoveredSomeHPText", monName(mon), mon.hp - before)
      if bitter then text = text .. "\f" .. ItemUse.line(romText, "_ItemLooksBitterText") end
      return { used = true, text = text }
    end }
  end

  if family == "status" or family == "bitterStatus" then
    local class = ItemUse.MASK[param or 0]
    if not class then return nil end
    return { action = "status", field = true, needsTarget = true, use = function(ctx)
      local mon = ctx.mon or ctx.target
      if type(mon) ~= "table" or mon.isEgg or fainted(mon) then return noEffect() end
      local have = STATUS_CLASS[tostring(mon.status or ""):lower()]
      if not have or (class ~= "all" and have ~= class) then return noEffect() end
      clearStatus(mon)
      happiness(mon, bitter)
      local text = ItemUse.line(romText, ItemUse.STATUS_LABEL[class == "all" and "all" or have], monName(mon))
      if bitter then text = text .. "\f" .. ItemUse.line(romText, "_ItemLooksBitterText") end
      return { used = true, text = text }
    end }
  end

  if family == "pp" then
    local all, each = ItemUse.PP_ALL[polishedId], ItemUse.PP_EACH[polishedId]
    return { action = "pp", field = true, needsTarget = true, use = function(ctx)
      local mon = ctx.mon or ctx.target
      local Mon = require("src.battle.gen2.Mon")
      local moves = Mon.partyMoves(mon)
      local function restore(move)
        if type(move) ~= "table" or not move.id then return false end
        local maxPp = Mon.maxPpOf(move, ctx.data)
        if (move.pp or 0) >= maxPp then return false end
        move.pp = all and maxPp or math.min(maxPp, (move.pp or 0) + 10)
        return true
      end
      local any = false
      if each then
        for _, move in ipairs(moves) do if restore(move) then any = true end end
      else
        any = restore(moves[ctx.slot])
      end
      if not any then return noEffect() end
      return { used = true, text = ItemUse.line(romText, "_PPRestoredText") }
    end }
  end

  if family == "ppUp" then
    local boosts = ItemUse.PP_BOOSTS[polishedId]
    return { action = "pp", field = true, battle = false, needsTarget = true, use = function(ctx)
      local mon = ctx.mon or ctx.target
      local Mon = require("src.battle.gen2.Mon")
      local move = Mon.partyMoves(mon)[ctx.slot]
      if type(move) ~= "table" or not move.id then return noEffect() end
      local row = ((ctx.data and ctx.data.moves) or {})[move.id]
      local name = (row and row.name) or move.id
      local ups = Mon.ppUpsOf(move, ctx.data)
      local base = (row and row.pp) or move.maxPp
      if move.id == "SKETCH" or ups >= 3 or not base then
        return { used = false, text = ItemUse.line(romText, "Text_PPIsMaxedOut", name) }
      end
      -- ApplyPPUp: each boost adds a fifth of the base (at most 7) to the
      -- max and to the current PP.
      local bonus = math.min(math.floor(base / 5), 7)
      local added = math.min(boosts, 3 - ups)
      move.ppUps = ups + added
      move.maxPp = base + move.ppUps * bonus
      move.pp = (move.pp or 0) + added * bonus
      happiness(mon, "USEDITEM")
      local label = polishedId == "PP_UP" and "Text_PPsIncreased" or "Text_PPsMaximized"
      return { used = true, text = ItemUse.line(romText, label, name) }
    end }
  end

  if family == "stone" then return ItemUse.stoneRecord() end
  return nil
end

-- EvoStoneEffect: an Everstone refuses, then the forced evolution with the
-- item (Evolution.checkMon with `force` and `item`).
function ItemUse.stoneRecord()
  return { action = "stone", field = true, battle = false, needsTarget = true, use = function(ctx)
    local mon = ctx.mon or ctx.target
    if type(mon) ~= "table" or mon.isEgg or mon.item == "EVERSTONE" then
      return { used = false, text = ItemUse.NO_EFFECT }
    end
    local Evolution = require("src.core.gen2.Evolution")
    local entry = Evolution.checkMon(ctx.data, mon, { force = true, item = ctx.item or ctx.itemId })
    if not entry then return { used = false, text = ItemUse.NO_EFFECT } end
    return { used = true, evolution = entry }
  end }
end

-- Every record, as { id = engine id, record }, from the cache's items.lua.
-- `engineId` maps a Polished id to the engine's (Items.engineId).
function ItemUse.records(polishedItems, romText, engineId)
  local out = {}
  for polishedId in pairs(ItemUse.FAMILY) do
    local def = polishedItems and polishedItems[polishedId]
    if type(def) == "table" then
      local rec = ItemUse.record(polishedId, def.heldParameter, romText)
      if rec then out[#out + 1] = { id = engineId(polishedId), polishedId = polishedId, record = rec } end
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- ---------------------------------------------------------------- Sweet Honey

-- _SweetHoney's script, queued for the first frame the overworld owns after
-- the bag closes (SweetHoneyScript): the line, then the encounter (the
-- engine's own SweetScentEncounter, the same CanEncounterWildMon gate and
-- ChooseWildEncounter), or the "nothing here" line.  The item is used up
-- only when a battle starts (_UseDisposableItemIfEffectSucceeded).
ItemUse.SWEET_HONEY_OP = "cart_sweet_honey"

function ItemUse.sweetHoneyScript(romText)
  return {
    { op = "opentext" },
    { op = "rawtext", text = ItemUse.line(romText, "_UseSweetHoneyText") },
    { op = "waitbutton" },
    { op = "closetext" },
    { op = ItemUse.SWEET_HONEY_OP },
    { op = "end" },
  }
end

-- The script command: the encounter, or the nothing line.  `takeOne()`
-- removes one Sweet Honey from the bag.
function ItemUse.runSweetHoney(world, romText, takeOne)
  if world and world.sweetScentEncounter and world:sweetScentEncounter() then
    takeOne()
    return true
  end
  if world and world.showText then world:showText(ItemUse.line(romText, "_SweetHoneyNothingText")) end
  return false
end

-- ---------------------------------------------------------------- Basement Key

-- _BasementKey (engine/events/basement_key.asm): on the Goldenrod Underground,
-- facing the door's cell (16, 6), the bag closes and the door's own script
-- runs (BasementDoorScript, the sign there); anywhere else the key does
-- nothing.  Reading the door does the same, so the bag is a second way in.
ItemUse.BASEMENT_DOOR = { map = "GOLDENROD_UNDERGROUND", x = 16, y = 6 }

-- The door's script key when the player faces it, else nil.
function ItemUse.basementDoorScript(world)
  local door = ItemUse.BASEMENT_DOOR
  local map, p = world and world.map, world and world.player
  if not (map and p and map.id == door.map) then return nil end
  local d = ({ up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } })[p.facing or "down"]
  if not d or p.cellX + d[1] ~= door.x or p.cellY + d[2] ~= door.y then return nil end
  for _, ev in ipairs((map.def and map.def.bgEvents) or {}) do
    if ev.x == door.x and ev.y == door.y and ev.scriptKey then return ev.scriptKey end
  end
  return nil
end

function ItemUse.patchWorld(World, romText)
  local useFieldItem = Patch.original(World, "useFieldItem")
  Patch.wrap(World, "useFieldItem", function(self, itemId, ...)
    if itemId == "BASEMENT_KEY" then
      local key = not self.battleActive and not (self.busy and self:busy()) and ItemUse.basementDoorScript(self)
      if not key then return "nowhere" end
      self.queuedScript = { { op = "sjump", script = key } }
      return "basement_key"
    end
    if itemId ~= "SWEET_HONEY" then return useFieldItem(self, itemId, ...) end
    if self.battleActive or (self.busy and self:busy()) then return "nowhere" end
    self.queuedScript = ItemUse.sweetHoneyScript(romText)
    return "sweet_honey"
  end)
end

-- --------------------------------------------- the Poke Doll, "isn't the time"

-- Key items whose effect in Polished is IsntTheTimeMessage (the tickets, the
-- Old Sea Map, the Silph Scope 2).  The engine has no arm for them, so its
-- pack handed them to Game2:useFieldItem, which opened the party menu.
ItemUse.NOT_NOW = { MYSTICTICKET = true, ORANGETICKET = true, OLD_SEA_MAP = true, SILPHSCOPE2 = true }

-- PokeDoll (engine/items/item_effects.asm): in a wild battle the battle ends
-- (wBattleEnded, a DRAW) after "<PLAYER> used the Poke Doll."; in a trainer
-- battle the item is not used (the engine's "isn't the time" stands in for
-- ItemNotUsed_ExitMenu).  `screen` is the BattleState.  Answers true when
-- the doll was used.
function ItemUse.usePokeDoll(screen, itemId, romText, playerName, itemName)
  local battle = screen and screen.battle
  if not (battle and battle.wild) or battle.over then return false end
  if screen.consumeItem then screen:consumeItem(itemId) end
  local line = ItemUse.line(romText, "_ItemUsedText", itemName or "Poké Doll")
  line = line:gsub("{PLAYER}", playerName or "")
  screen.queue = {}
  battle:emit({ kind = "run", text = line })
  battle:endBattle("run")
  screen:pushAll(battle:takeEvents())
  screen.message, screen.messageTimer = nil, 0
  screen.phase = "resolving"
  screen:advanceQueue()
  return true
end

-- Whether a field use left nothing behind: the pack still on top as it was,
-- with no line, no quantity box and no menu over it.
function ItemUse.silent(game, pack, topBefore)
  local stack = game and game.stack
  if not (stack and stack:top() == pack and topBefore == pack) then return false end
  if pack.message or pack.qtyState or pack.submenu then return false end
  local world = game.world
  if world and (world.textbox or world.choicebox or (world.vm and world.vm.running and world.vm:running())) then
    return false
  end
  return true
end

-- The Apricorn Box's screen (ui/ApricornBoxView.lua) over the pack: the
-- box's counts, the Apricorns' names and icons (Specials.apricornIcon's),
-- and the ball Kurt makes from each, by name and icon.
function ItemUse.apricornBoxView(game, engineId)
  local Box = require(RUNTIME .. "ApricornBox")
  local Specials = require(RUNTIME .. "Specials")
  local View = require(RUNTIME .. "ui.ApricornBoxView")
  local Pack = require(RUNTIME .. "ui.Pack")
  local state = Specials.state or {}
  local ui = state.apricornUi or {}
  local items = (game.data and game.data.items) or {}
  local box = Box.box(game.save) or {}
  local counts, names, balls = {}, {}, {}
  for n = 1, Box.COUNT do
    counts[n] = box[n] or 0
    names[n] = (state.apricornNames or {})[n] or (Box.SHORT[n] .. " Apricorn")
    local def = items[engineId(Box.BALLS[n])]
    balls[n] = (def and def.name) or Box.BALLS[n]
  end
  local function icon(n, x, y, paper, dim)
    local pair = (ui.apricornColors or {})[n]
    if not (pair and ui.apricornIcon and Pack.iconLabel) then return end
    if dim then pair = { View.grey(pair[1]), View.grey(pair[2]) } end
    Pack.iconLabel(ui.apricornIcon, pair, x, y, paper)
  end
  local function ballIcon(n, x, y, paper)
    local id = Box.BALLS[n]
    local label, pair = (ui.itemIcons or {})[id], (ui.itemColors or {})[id]
    if label and pair and Pack.iconLabel then Pack.iconLabel(label, pair, x, y, paper) end
  end
  return View.new(game, { counts = counts, names = names, balls = balls, icon = icon, ballIcon = ballIcon })
end

-- The `item.use` link: the doll in battle, the "isn't the time" key items in
-- the field pack, the Apricorn Box's counts, and "isn't the time" for any
-- field use that did nothing at all.  `engineId` maps a Polished id to the engine's.
function ItemUse.hookUse(mod, engineId, romText, HookOrder)
  local notNow = {}
  for id in pairs(ItemUse.NOT_NOW) do notNow[engineId(id)] = true end
  local doll = engineId("POKE_DOLL")
  local apricornBox = engineId("APRICORN_BOX")
  mod.hooks:wrap("item.use", function(nextFn, game, battle, itemId, target, pack)
    if not battle and pack and pack.showMessage then
      if notNow[itemId] then return pack:showMessage(pack:romText("_OakThisIsntTheTimeText")) end
      if itemId == apricornBox and game and game.stack then
        return game.stack:push(ItemUse.apricornBoxView(game, engineId))
      end
    end
    if battle and itemId == doll then
      local save = game and game.save
      local items = game and game.data and game.data.items
      local def = items and items[itemId]
      if ItemUse.usePokeDoll(battle, itemId, romText, save and save.player and save.player.name,
          def and def.name) then
        return
      end
    end
    local top = game and game.stack and game.stack:top()
    local result = nextFn(game, battle, itemId, target, pack)
    if not battle and pack and pack.showMessage and ItemUse.silent(game, pack, top) then
      -- UseItem's default: DoItemEffect's jumptable sends every item it has
      -- no arm for, and every field item that did not succeed (the Card Key
      -- away from its slot), to IsntTheTimeMessage.  The engine's pack goes
      -- quiet there instead (the pinch berries, the Oval Stone, the charms).
      pack:showMessage(pack:romText("_OakThisIsntTheTimeText"))
    end
    return result
  end, HookOrder.of("item.use", "ItemUse"))
end

-- ------------------------------------------------- Ability Capsule and Patch

-- AbilityCap and AbilityPatch (engine/items/item_effects.asm), by Polished id.
ItemUse.ABILITY_ITEMS = { ABILITY_CAP = true, ABILITYPATCH = true }

-- The slot (1, 2, 3 = hidden) the item gives `mon`, or nil for "It won't
-- have any effect."  `abilities` is the species' (or form's) three by name.
--   ABILITY_CAP   a hidden ability refuses, so do two equal regular ones;
--                 otherwise 1 and 2 swap (`xor ABILITY_1 | ABILITY_2`).
--   ABILITYPATCH  1 and the hidden one swap (`xor ABILITY_2`); 2 goes to the
--                 hidden one.  Polished keeps that last one as a fourth value
--                 that reads as the hidden ability and patches back to 2; the
--                 cart has slots 1..3 only, so a hidden one patches to 1.
-- Polished asks even when the new ability is the same one; here that
-- refuses too, so a patch is never spent on nothing.
function ItemUse.abilityTarget(polishedId, mon, abilities)
  if type(mon) ~= "table" or mon.isEgg or type(mon.dvs) ~= "table" then return nil end
  if type(abilities) ~= "table" then return nil end
  local slot = mon.dvs.abilitySlot or 1
  local to
  if polishedId == "ABILITYPATCH" then
    to = slot == 3 and 1 or 3
  elseif polishedId == "ABILITY_CAP" then
    if slot == 3 then return nil end
    to = slot == 1 and 2 or 1
  else
    return nil
  end
  local now = abilities[slot] or abilities[1]
  if not abilities[to] or abilities[to] == now then return nil end
  return to
end

-- The party list under "Use on which PKMN?", then the item's routine on the
-- pick: a refusal stays on the list (`.loopnext`), NO stays on it too, YES
-- writes the slot, spends the item and closes the list after the line.
-- `deps`: polishedId, romText, abilitiesOf(mon), abilityName(id).
function ItemUse.useAbilityItem(game, itemId, deps)
  local Screens = require("src.ui.Screens")
  local TextBox = require("src.render.TextBox")
  local Strings = require("src.core.Strings")
  local romText = deps.romText
  local party = (game.save and game.save.party) or {}
  if #party == 0 then return game:say(Strings("You don't have a\n#MON!")) end
  Screens.push(game, "Gen2PartyMenu", {
    prompt = "useItem",
    onCancel = function() game.stack:pop() end,
    onChoose = function(_, mon)
      local abilities = deps.abilitiesOf(mon)
      local to = ItemUse.abilityTarget(deps.polishedId, mon, abilities)
      if not to then return game:say(ItemUse.NO_EFFECT) end
      local name = deps.abilityName(abilities[to])
      game.stack:push(TextBox.new(game, ItemUse.line(romText, "ChangeAbilityToText", name), nil, {
        choice = function(yes)
          if not yes then return end
          mon.dvs.abilitySlot = to
          game:consumeItem(itemId)
          game:say(ItemUse.line(romText, "AbilityChangedText"), function() game.stack:pop() end)
        end,
      }))
    end,
  })
end

function ItemUse.patchGame2(Game2, deps)
  local usePartyItem = Patch.original(Game2, "usePartyItem")
  Patch.wrap(Game2, "usePartyItem", function(self, itemId, ...)
    local polishedId = deps.polishedOf[itemId]
    if not polishedId then return usePartyItem(self, itemId, ...) end
    return ItemUse.useAbilityItem(self, itemId, {
      polishedId = polishedId, romText = deps.romText,
      abilitiesOf = deps.abilitiesOf, abilityName = deps.abilityName,
    })
  end)
end

-- An ability's name: the ROM's, by its index in constants.abilityOrder.
function ItemUse.abilityNamer(constants, names)
  local index = {}
  for i, id in ipairs((constants or {}).abilityOrder or {}) do index[id] = i - 1 end
  local list = (names or {}).abilities or {}
  return function(id) return list[index[id] or -1] or tostring(id or "?") end
end

-- `Identity` is main.lua's battle/Identity.lua (abilitiesOf).
function ItemUse.apply(mod, cache, Items, Log, Identity)
  local romText = cache:data("rom_text") or {}
  local polished = cache:data("items") or {}
  local effects = mod.content.item_effects
  local registered, failed = 0, {}
  for _, entry in ipairs(ItemUse.records(polished, romText, Items.engineId)) do
    local exists = effects:get(entry.id) ~= nil
    local ok, err = pcall(exists and effects.override or effects.register, effects, entry.id, entry.record)
    if ok then registered = registered + 1 else failed[#failed + 1] = entry.id .. ": " .. tostring(err) end
  end
  ItemUse.patchWorld(require("src.world.gen2.World"), romText)
  if mod.hooks then ItemUse.hookUse(mod, Items.engineId, romText, require(RUNTIME .. "HookOrder")) end
  local polishedOf = {}
  for polishedId in pairs(ItemUse.ABILITY_ITEMS) do polishedOf[Items.engineId(polishedId)] = polishedId end
  Identity = Identity or require(RUNTIME .. "battle.Identity")
  ItemUse.patchGame2(require("src.core.Game2"), {
    polishedOf = polishedOf, romText = romText, abilitiesOf = Identity.abilitiesOf,
    abilityName = ItemUse.abilityNamer(cache:data("constants"), cache:data("names")),
  })
  ItemUse.state = { romText = romText }
  if Log then
    Log.say("items: %d of Polished's bag effects registered (%d refused)", registered, #failed)
    for _, line in ipairs(failed) do Log.say("  item effect refused: %s", line) end
  end
  return { registered = registered, failed = failed }
end

-- The Sweet Honey's script command, once ScriptLink's link exists.
function ItemUse.link(link, mod)
  link.OWN[ItemUse.SWEET_HONEY_OP] = function(_, _ctx)
    local game = mod.game
    local world = game and game.world
    local romText = ItemUse.state and ItemUse.state.romText
    ItemUse.runSweetHoney(world, romText, function()
      local inv = game and game.save and game.save.inventory
      if inv and inv.SWEET_HONEY then
        inv.SWEET_HONEY = inv.SWEET_HONEY > 1 and inv.SWEET_HONEY - 1 or nil
      end
    end)
    return nil
  end
end

return ItemUse
