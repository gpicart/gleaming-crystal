-- The decorations with Polished's table (PR 1).
--
-- The engine (src/core/gen2/Decorations.lua) carries Crystal's
-- data/decorations/attributes.asm: 53 rows (0 to 52), with Crystal's event
-- flags, Crystal's blocks and sprites, and three fixed lists written with
-- Crystal's numbers: the seven category menus (`CATEGORIES`), the give order
-- (`DECORATION_IDS`, behind `idForFlag`) and the four object slots' and the
-- poster's event flags (`OBJECT_SLOTS`, `EVENT_PLAYERS_ROOM_POSTER`).
--
-- Polished's table has 63 rows.  Rows 1 to 16 agree with Crystal's in kind
-- and order; row 17 is Polished's extra poster (the diploma) and every row
-- after it is another decoration than Crystal's under the same number.
-- Phase 2 patched the leading run only (rows 1 to 16).  Phase 25 gives the
-- engine the whole table:
--
--   * Every row of the ROM's table goes into the `decorations` registry
--     under its own number (rows 1 to 52 patched, 53 to 62 registered),
--     with the engine's field names and the ROM's name for it
--     (DecorationNames and the species' names, as GetDecoName spells them).
--   * `CATEGORIES` gets the seven lists built from each row's command, in
--     place (the menu reads the table every time).
--   * `idForFlag` is wrapped: the engine's callers name a Crystal DECOFLAG;
--     the Crystal row it means is answered with Polished's row of the same
--     kind and name.
--   * `name` is wrapped to answer the ROM's spelling ("Feathery Bed",
--     "Pikachu Doll"), not the engine's upper-case templates.
--   * `OBJECT_SLOTS` and `EVENT_PLAYERS_ROOM_POSTER` get Polished's flags,
--     read from PLAYERS_HOUSE_2F's own objects and poster in the cache.
--     Crystal's numbers are other events in Polished: every bedroom load set
--     EVENT_KOJI_ALLOWS_YOU_PASSAGE_TO_TIN_TOWER (716) and four object flags
--     of Goldenrod and Route 36 (1857-1860).  `Decorations.repair` undoes
--     the one that matters, once per save.
--   * The species dolls (sprite byte SPRITE_MON_DOLL_1, the species in the
--     name byte) stand in the bedroom as the species' icon
--     (MonIconObjects.defFor).
--   * Mom's two shopping lists are Polished's (MomShopping.ITEMS_1/ITEMS_2,
--     from the ROM): her dolls are rows of this table.
--   * A save from before phase 25 keeps its room: a slot holding a number
--     from 17 on held Crystal's row, and is translated once by kind and name
--     (`migrate`).
--
-- Mechanisms: the `decorations` registry, module tables replaced in place
-- and module functions wrapped; listed in cart-seams.md.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Decorations"):gsub("Decorations$", "")

local Decorations = {}

-- DoDecorationAction2.DecoActions order: the command byte, from 1.
Decorations.COMMANDS = {
  "SET_UP_BED", "PUT_AWAY_BED", "SET_UP_CARPET", "PUT_AWAY_CARPET",
  "SET_UP_PLANT", "PUT_AWAY_PLANT", "SET_UP_POSTER", "PUT_AWAY_POSTER",
  "SET_UP_CONSOLE", "PUT_AWAY_CONSOLE", "SET_UP_BIG_DOLL", "PUT_AWAY_BIG_DOLL",
  "SET_UP_DOLL", "PUT_AWAY_DOLL",
}

-- constants/deco_constants.asm decoration types.
Decorations.KIND = { PLANT = 1, BED = 2, CARPET = 3, POSTER = 4, DOLL = 5, BIGDOLL = 6 }
local K = Decorations.KIND

-- DecorationNames' suffix and prefix entries (_BED, _CARPET, _POSTER, _DOLL,
-- BIG_ in deco_constants.asm), by index from 0.
Decorations.NAME_BED, Decorations.NAME_CARPET = 14, 15
Decorations.NAME_POSTER, Decorations.NAME_DOLL, Decorations.NAME_BIG = 16, 17, 18

-- SPRITE_MON_DOLL_1: a doll drawn from the species in the row's name byte.
Decorations.MON_DOLL = "SPRITE_MON_DOLL_1"
Decorations.MON_DOLL_2 = "SPRITE_MON_DOLL_2"

-- _PlayerDecorationMenu's category strings (engine/overworld/decorations.asm,
-- code strings), in .owned_pointers order, each with the command of its
-- SET_UP row.
Decorations.CATEGORY_LABELS = {
  { command = 1, label = "Bed", rom = "_PlayerDecorationMenu.bed" },
  { command = 3, label = "Carpet", rom = "_PlayerDecorationMenu.carpet" },
  { command = 5, label = "Plant", rom = "_PlayerDecorationMenu.plant" },
  { command = 7, label = "Poster", rom = "_PlayerDecorationMenu.poster" },
  { command = 9, label = "Game Console", rom = "_PlayerDecorationMenu.game" },
  { command = 13, label = "Ornament", rom = "_PlayerDecorationMenu.ornament" },
  { command = 11, label = "Big Doll", rom = "_PlayerDecorationMenu.big_doll" },
}

-- The same file's other code strings, through the strings registry.
Decorations.STRINGS = {
  { id = "EXIT", text = "Exit" },
}

-- gen1recomp v0.4.7 prints the menu's strings from the ROM's text by label
-- (DecorationMenu's CATEGORY_LABELS, EXIT and SIDES); the same words, through
-- the rom_text registry.  Phase 35.
Decorations.ROM_STRINGS = {
  { label = "_PlayerDecorationMenu.exit", text = "Exit" },
  { label = "DecoSideMenuHeader.MenuData#1", text = "Right side" },
  { label = "DecoSideMenuHeader.MenuData#2", text = "Left side" },
}

-- The kinds whose name byte is a species.
local SPECIES_KIND = { [K.POSTER] = true, [K.DOLL] = true, [K.BIGDOLL] = true }

-- ------------------------------------------------------------ pure parts

-- GetDecoName: the row's display name.  `names` is DecorationNames from 0;
-- `speciesName(index)` answers a species' name.  Also answers the base
-- (the colour, the plant, the species) the row is matched by.
function Decorations.label(row, names, speciesName)
  if not row then return nil end
  names = names or {}
  local base
  if SPECIES_KIND[row.type] then
    base = speciesName and speciesName(row.name) or tostring(row.name)
  else
    base = names[row.name] or tostring(row.name)
  end
  if row.type == K.BED then return base .. (names[Decorations.NAME_BED] or " Bed"), base end
  if row.type == K.CARPET then return base .. (names[Decorations.NAME_CARPET] or " Carpet"), base end
  if row.type == K.POSTER then return base .. (names[Decorations.NAME_POSTER] or " Poster"), base end
  if row.type == K.DOLL then return base .. (names[Decorations.NAME_DOLL] or " Doll"), base end
  if row.type == K.BIGDOLL then return (names[Decorations.NAME_BIG] or "Big ") .. base, base end
  return base, base
end

-- The engine's records for the ROM's rows, and the cart's notes on each
-- ({ label, base, species }).  `speciesKey(index)` answers a species' key.
function Decorations.records(rows, names, speciesName, speciesKey)
  local recs, notes = {}, {}
  for id = 0, #rows do
    local row = rows[id]
    if row then
      local label, base = Decorations.label(row, names, speciesName)
      recs[id] = {
        type = row.type, name = label,
        action = Decorations.COMMANDS[row.command],
        flag = row.flag, sprite = row.sprite,
      }
      notes[id] = { label = label, base = base,
        species = SPECIES_KIND[row.type] and speciesKey and speciesKey(row.name) or nil }
    end
  end
  return recs, notes
end

-- The seven category menus from the rows: each category's own id is its
-- PUT IT AWAY row (the command after the SET_UP one), and the members are
-- the rows with the SET_UP command, in row order.
function Decorations.categories(rows)
  local out = {}
  for _, c in ipairs(Decorations.CATEGORY_LABELS) do
    local cat = { label = c.label, members = {} }
    for id = 1, #rows do
      local row = rows[id]
      if row and row.command == c.command + 1 and not cat.id then cat.id = id end
      if row and row.command == c.command then cat.members[#cat.members + 1] = id end
    end
    out[#out + 1] = cat
  end
  return out
end

local function key(s)
  return (tostring(s or ""):upper():gsub("[^%w]", ""))
end

-- Polished's row for one of Crystal's (`attr` is the engine's own Crystal
-- record): the row with the same command whose base or label matches.
-- nil when Polished has none (Crystal's NES and Virtual Boy).
-- A Crystal row's name.  gen1recomp v0.4.7's rows name a label of the
-- ROM's text ("DecorationNames#19") instead of carrying "FEATHERY"; the
-- label is read from the game's text (Decorations.state.text, set by apply),
-- which keeps Crystal's DecorationNames (Polished's cache has no rows by
-- those labels).  Phase 35, PR 2.
function Decorations.crystalName(name)
  if type(name) == "string" and name:find("^DecorationNames#%d+$") then
    local text = Decorations.state.text
    return text and text[name] or name
  end
  return name
end

function Decorations.translate(attr, recs, notes)
  if not (attr and attr.action) then return nil end
  local want = key(Decorations.crystalName(attr.name))
  for id = 1, #recs do
    local rec, note = recs[id], notes[id]
    if rec and rec.action == attr.action and note
        and (key(note.base) == want or key(note.label) == want) then
      return id
    end
  end
  return nil
end

-- The SET_UP action that may stand in each slot.
Decorations.SLOT_ACTIONS = {
  bed = "SET_UP_BED", carpet = "SET_UP_CARPET", plant = "SET_UP_PLANT",
  poster = "SET_UP_POSTER", console = "SET_UP_CONSOLE", bigDoll = "SET_UP_BIG_DOLL",
  leftOrnament = "SET_UP_DOLL", rightOrnament = "SET_UP_DOLL",
}

-- A save's slots, once: numbers from 17 on are Crystal's rows (the only
-- rows phase 2 had registered past the aligned run), translated to
-- Polished's; one with no counterpart is emptied.  Answers the changes.
Decorations.MIGRATED = "gleamingDecoRows"
Decorations.FIRST_SHIFTED = 17

function Decorations.migrate(save, crystalRow, recs, notes)
  if type(save) ~= "table" or save[Decorations.MIGRATED] then return {} end
  save[Decorations.MIGRATED] = 1
  local state = save.decorations
  local changes = {}
  if type(state) ~= "table" then return changes end
  for slot in pairs(Decorations.SLOT_ACTIONS) do
    local id = state[slot]
    if type(id) == "number" and id >= Decorations.FIRST_SHIFTED then
      local to = Decorations.translate(crystalRow(id), recs, notes)
      state[slot] = to or 0
      changes[#changes + 1] = { slot = slot, from = id, to = to or 0 }
    end
  end
  return changes
end

-- A slot whose row is not of the slot's kind is emptied (the guard phase 2
-- kept: a block is never painted from a row of another kind).
function Decorations.sanitize(state, attributes)
  if type(state) ~= "table" then return 0 end
  local n = 0
  for slot, action in pairs(Decorations.SLOT_ACTIONS) do
    local id = state[slot]
    if type(id) == "number" and id ~= 0 then
      local attr = attributes(id)
      if not (attr and attr.action == action) then
        state[slot] = 0
        n = n + 1
      end
    end
  end
  return n
end

-- The bedroom's object and poster flags from PLAYERS_HOUSE_2F's map record:
-- { console =, leftOrnament =, rightOrnament =, bigDoll = }, poster.
Decorations.OBJECT_SPRITES = {
  SPRITE_CONSOLE = "console", SPRITE_DOLL_1 = "leftOrnament",
  SPRITE_DOLL_2 = "rightOrnament", SPRITE_BIG_DOLL = "bigDoll",
}

function Decorations.roomFlags(map)
  local slots, poster = {}, nil
  for _, obj in ipairs(map and map.objects or {}) do
    local slot = Decorations.OBJECT_SPRITES[obj.sprite]
    if slot and obj.eventFlag then slots[slot] = obj.eventFlag end
  end
  for _, bg in ipairs(map and map.bgEvents or {}) do
    -- MapEvents.lua turns the row into the engine's (`kind` 5, the flag in
    -- `event`); either shape names the poster.
    if (bg.event == "BGEVENT_IFSET" or bg.kind == 5) and bg.eventFlag then poster = bg.eventFlag end
  end
  return slots, poster
end

-- Story flags a wrong number set, and the event that says the story has
-- really passed that point (then the flag stays).  716 by every bedroom
-- load since phase 2; the gift's are in MysteryGift.lua.
Decorations.ROOM_REPAIR = {
  { flag = 716, name = "EVENT_KOJI_ALLOWS_YOU_PASSAGE_TO_TIN_TOWER",
    keepIf = 1153, keepName = "EVENT_BEAT_ELDER_KOJI" },
}
Decorations.REPAIRED = "gleamingRoomRepair"

-- Once per save: answers the flags cleared.
function Decorations.repair(save, events, rules)
  if type(save) ~= "table" or not events or save[Decorations.REPAIRED] then return {} end
  save[Decorations.REPAIRED] = 1
  local cleared = {}
  for _, r in ipairs(rules or Decorations.ROOM_REPAIR) do
    if events:get(r.flag) and not (r.keepIf and events:get(r.keepIf)) then
      events:set(r.flag, false)
      cleared[#cleared + 1] = r.flag
    end
  end
  return cleared
end

-- Mom's lists as the engine's `momitem` rows: an item row names the
-- engine's item id (`itemId(index)`), a doll row a DECO row.
function Decorations.momRows(raw, itemId)
  local out = {}
  for i, r in ipairs(raw or {}) do
    local item = r.item
    if r.kind == 1 then item = itemId(r.item) end
    if item == nil then return nil end
    out[i] = { trigger = r.trigger, cost = r.cost, kind = r.kind, item = item }
  end
  return out
end

-- ------------------------------------------------------------ the game

Decorations.state = { recs = nil, notes = nil, count = 0, text = nil }

-- Answers the number of rows registered, and why not.
function Decorations.apply(mod, cache, Log)
  local registry = mod.content.decorations
  if not registry then return -1, "no decorations registry" end
  local data = cache:data("decorations") or {}
  local rows = data.rows or {}
  if not rows[1] then return -1, "no rows in the cache" end
  local Engine = require("src.core.gen2.Decorations")
  local ok, pokemon = pcall(cache.data, cache, "pokemon")
  local byIndex = {}
  for name, def in pairs(ok and pokemon or {}) do
    if type(def) == "table" and def.index then byIndex[def.index] = { key = name, name = def.name } end
  end
  local recs, notes = Decorations.records(rows, data.names,
    function(i) return byIndex[i] and byIndex[i].name or nil end,
    function(i) return byIndex[i] and byIndex[i].key or nil end)
  for id = 1, #recs do
    if registry:get(Engine.idFor(id)) ~= nil then
      registry:patch(Engine.idFor(id), recs[id])
    else
      registry:register(Engine.idFor(id), recs[id], "gleaming_crystal")
    end
  end
  Decorations.state.recs, Decorations.state.notes, Decorations.state.count = recs, notes, #recs
  Decorations.state.text = mod.game and mod.game.data and mod.game.data.text

  -- The categories, in place.
  local cats = Decorations.categories(rows)
  for i = #Engine.CATEGORIES, 1, -1 do Engine.CATEGORIES[i] = nil end
  for i, c in ipairs(cats) do Engine.CATEGORIES[i] = c end
  -- v0.4.7's menu names each category by its Crystal id; Polished's ids
  -- differ, so the label table is rebuilt on the cart's ids.
  local okM, Menu = Patch.require("src.ui.gen2.DecorationMenu")
  local labels = okM and type(Menu) == "table" and Menu.CATEGORY_LABELS
  local romText = mod.content and mod.content.rom_text
  if type(labels) == "table" then
    for k in pairs(labels) do labels[k] = nil end
    for i, c in ipairs(cats) do
      local def = Decorations.CATEGORY_LABELS[i]
      if c.id and def.rom then
        labels[c.id] = def.rom
        if romText then romText:override(def.rom, def.label) end
      end
    end
  end
  if romText then
    for _, s in ipairs(Decorations.ROM_STRINGS) do romText:override(s.label, s.text) end
  end

  -- The names.
  local name = Patch.original(Engine, "name")
  Patch.wrap(Engine, "name", function(decoId, monName)
    local note = notes[decoId]
    if note and note.label then return note.label end
    return name(decoId, monName)
  end)
  for _, s in ipairs(Decorations.STRINGS) do mod.content.strings:override(s.id, s.text) end

  -- The give order: Crystal's DECOFLAG -> Crystal's row -> Polished's.
  local CRYSTAL = Engine.ATTRIBUTES
  local idForFlag = Patch.original(Engine, "idForFlag")
  Patch.wrap(Engine, "idForFlag", function(decoFlag)
    local crystal = idForFlag(decoFlag)
    return crystal and Decorations.translate(CRYSTAL[crystal], recs, notes) or nil
  end)

  -- The bedroom's flags.
  local maps = cache:data("maps") or {}
  local slots, poster = Decorations.roomFlags(maps.PLAYERS_HOUSE_2F)
  for _, row in ipairs(Engine.OBJECT_SLOTS) do
    if slots[row.slot] then row.flag = slots[row.slot] end
  end
  if poster then Engine.EVENT_PLAYERS_ROOM_POSTER = poster end

  -- Mom's lists.
  local Items = require(ROOT .. "Items")
  local items = cache:data("items") or {}
  local itemByIndex = {}
  for id, def in pairs(items) do
    if type(def) == "table" and def.index then itemByIndex[def.index] = Items.engineId(id) end
  end
  local MomShopping = require("src.core.gen2.MomShopping")
  local mom1 = Decorations.momRows(data.momItems1, function(i) return itemByIndex[i] end)
  local mom2 = Decorations.momRows(data.momItems2, function(i) return itemByIndex[i] end)
  if mom1 and mom2 and #mom1 > 0 and #mom2 > 0 then
    for i = #MomShopping.ITEMS_1, 1, -1 do MomShopping.ITEMS_1[i] = nil end
    for i, r in ipairs(mom1) do MomShopping.ITEMS_1[i] = r end
    for i = #MomShopping.ITEMS_2, 1, -1 do MomShopping.ITEMS_2[i] = nil end
    for i, r in ipairs(mom2) do MomShopping.ITEMS_2[i] = r end
  end

  -- The world: the dolls as icons, the slots checked on every bedroom
  -- load, the save's slots and the wrong flag once.
  local World = require("src.world.gen2.World")
  local resolveSprite = Patch.original(World, "resolveSprite")
  Patch.wrap(World, "resolveSprite", function(self, sprite, ...)
    local out = resolveSprite(self, sprite, ...)
    if out == Decorations.MON_DOLL or out == Decorations.MON_DOLL_2 then
      local state = Engine.state(self.game and self.game.save)
      local slot = (sprite == "SPRITE_DOLL_2" or sprite == 0xf2) and "rightOrnament" or "leftOrnament"
      local note = notes[state[slot] or 0]
      local MonIconObjects = require(ROOT .. "MonIconObjects")
      local def = note and note.species and MonIconObjects.defFor(self, note.species)
      return def or nil
    end
    return out
  end)
  local function migrate(save)
    if type(save) ~= "table" or save[Decorations.MIGRATED] then return end
    local changes = Decorations.migrate(save, function(id) return CRYSTAL[id] end, recs, notes)
    for _, c in ipairs(changes) do
      if Log then Log.say("decorations: %s slot %d (Crystal's) -> %d", c.slot, c.from, c.to) end
    end
  end
  -- The bedroom's NEWMAP callback runs before map.entered: the old save's
  -- slots are translated first, then any slot of the wrong kind emptied.
  local visibility = Patch.original(World, "toggleDecorationsVisibility")
  Patch.wrap(World, "toggleDecorationsVisibility", function(self, ...)
    local save = self.game and self.game.save
    migrate(save)
    Decorations.sanitize(Engine.state(save), Engine.attributes)
    return visibility(self, ...)
  end)
  local function settle()
    local game = mod.game
    local save = game and game.save
    if type(save) ~= "table" then return end
    migrate(save)
    local events = game.world and game.world.events
    if events and not save[Decorations.REPAIRED] then
      local cleared = Decorations.repair(save, events)
      if #cleared > 0 then Log.say("decorations: cleared %s (set by the bedroom's old flags)", table.concat(cleared, ", ")) end
    end
  end
  mod.events:on("save.loaded", settle)
  mod.events:on("game.ready", settle)
  mod.events:on("map.entered", settle)

  if Log then
    Log.say("decorations: %d rows (%s), %d categories, names %s, Mom %s, room flags %s/%s",
      #recs, tostring(data.source), #cats, tostring(data.namesSource),
      tostring(data.momSource), tostring(slots.console), tostring(poster))
  end
  return #recs
end

return Decorations
