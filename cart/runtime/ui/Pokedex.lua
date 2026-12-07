-- Polished Crystal's own Pokedex (docs/dev/pokedex-plan.md), redrawn
-- in the cart's own look (docs/dev/pokedex-restyle-plan.md).
--
-- The model is Polished's, transcribed from engine/pokedex/pokedex.asm: the
-- list and its orders (pokedex/DexList.lua), the forms, the search, the
-- area index, the shiny view, the new entry after a catch.  The screens:
--
--   the list   pokedex/ListView.lua (restyle PR 1): the bar, a grid of
--              five by six minis and the species' card; the mode menu is a
--              card box over it (Chrome)
--   the entry  pokedex/EntryView.lua (restyle PR 2): a tab bar and the
--              Info, Stats, Bio and Moves tabs
--   Area       Polished's map and nests on the tile compositor (ui/Gbc.lua,
--              pokedex/Area.lua) inside pokedex/AreaView.lua's frame
--   the rest   the search (pokedex/SearchView.lua) and the Unown Dex
--              (ListView.unown), restyle PR 3
--
-- PR 6 of the port made it the game's Pokedex (main.lua), in place of the
-- engine's Crystal one.
local MODULE = ...
local Gbc = require((MODULE:gsub("Pokedex$", "Gbc")))
local MiniKey = require((MODULE:gsub("Pokedex$", "MiniKey")))
local DexList = require((MODULE:gsub("Pokedex$", "pokedex.DexList")))
local Info = require((MODULE:gsub("Pokedex$", "pokedex.Info")))
local Pages = require((MODULE:gsub("Pokedex$", "pokedex.Pages")))
local Area = require((MODULE:gsub("Pokedex$", "pokedex.Area")))
local Mode = require((MODULE:gsub("Pokedex$", "pokedex.Mode")))
local Search = require((MODULE:gsub("Pokedex$", "pokedex.Search")))
local ListView = require((MODULE:gsub("Pokedex$", "pokedex.ListView")))
local EntryView = require((MODULE:gsub("Pokedex$", "pokedex.EntryView")))
local PicLoop = require((MODULE:gsub("ui%.Pokedex$", "battle.PicLoop")))
local AreaView = require((MODULE:gsub("Pokedex$", "pokedex.AreaView")))
local SearchView = require((MODULE:gsub("Pokedex$", "pokedex.SearchView")))
local RUNTIME = MODULE:gsub("ui%.Pokedex$", "")

local Pokedex = {}

-- Tile numbers the Area map's VRAM uses (constants/pokedex_constants.asm).
Pokedex.T = {
  SPACE = 0x7f,
  GRID_FIRST = 0x70,                   -- vTiles0's block under the list rows
  GRID_SHEET = 0x38,                   -- ... which are pokedex.png's $38-$3f
  LIST_BLOCK = 0x100,                  -- the list rows' tile ids, offset
}
local T = Pokedex.T

local function rgb(r, g, b)
  local function s(v) return math.floor(v * 255 / 31 + 0.5) end
  return { s(r), s(g), s(b) }
end
local WHITE, BLACK = rgb(31, 31, 31), rgb(0, 0, 0)
Pokedex.WHITE, Pokedex.BLACK = WHITE, BLACK

-- ------------------------------------------------------------ the data

local function load(cache, name)
  local ok, value = pcall(cache.data, cache, name)
  return ok and value or nil
end

function Pokedex.context(cache)
  local ctx = { cache = cache }
  ctx.ui = load(cache, "pokedex_ui")
  ctx.dex = load(cache, "pokedex") or {}
  ctx.icons = load(cache, "icons") or {}
  ctx.font = load(cache, "font") or {}
  ctx.constants = load(cache, "constants") or {}
  ctx.graphics = (load(cache, "menu_gfx") or {}).graphics or {}
  ctx.pokemon = load(cache, "pokemon") or {}
  ctx.names = load(cache, "names") or {}
  ctx.summaryUi = load(cache, "summary_ui") or {}
  ctx.landmarks = load(cache, "landmarks") or {}
  ctx.moves = load(cache, "moves") or {}
  return Pokedex.index(ctx)
end

-- The tables the list walks, from the cache's: species ids, the national
-- order, the forms each species has in CosmeticSpeciesAndFormTable order,
-- the regional numbers.
function Pokedex.index(ctx)
  local consts = ctx.constants or {}
  ctx.speciesId, ctx.national, ctx.regional = {}, {}, {}
  ctx.nationalOrder = {}
  for id, species in ipairs(consts.speciesOrder or {}) do
    ctx.speciesId[species] = id
    if not species:match("^UNUSED") and species ~= "EGG" then
      ctx.national[species] = DexList.national(id)
      ctx.nationalOrder[#ctx.nationalOrder + 1] = species
    end
  end
  table.sort(ctx.nationalOrder, function(a, b) return ctx.national[a] < ctx.national[b] end)
  for i, entry in ipairs(ctx.dex.newOrder or {}) do
    local species = type(entry) == "table" and entry.species or entry
    ctx.regional[species] = i
  end
  ctx.formsOf = {}
  for _, row in ipairs(consts.formRows or {}) do
    local species = (consts.speciesOrder or {})[row.species]
    if species then
      ctx.formsOf[species] = ctx.formsOf[species] or {}
      table.insert(ctx.formsOf[species], row.form)
    end
  end
  return ctx
end

-- Pokemon:formName's lookup: a species' own form names, then the regional ones.
-- `form` is the dex's form number or, from the DexNav's rows, the form's name
-- ("ALOLAN_FORM"): either answers the name.
function Pokedex.formName(ctx, species, form)
  if not form or form == DexList.PLAIN then return nil end
  local forms = (ctx.constants or {}).forms or {}
  for _, row in ipairs((forms.bySpecies or {})[species] or {}) do
    if row.form == form or row.name == form then return row.name end
  end
  for _, row in ipairs(forms.regional or {}) do
    if row.form == form or row.name == form then return row.name end
  end
  return nil
end

function Pokedex.listInfo(ctx, status)
  return {
    order = function(mode)
      if mode == DexList.NATIONAL then return ctx.nationalOrder end
      if mode == DexList.ALPHA then
        local out = {}
        for _, e in ipairs(ctx.dex.alphabeticalOrder or {}) do out[#out + 1] = type(e) == "table" and e.species or e end
        return out
      end
      local out = {}
      for _, e in ipairs(ctx.dex.newOrder or {}) do out[#out + 1] = type(e) == "table" and e.species or e end
      return out
    end,
    number = function(species, mode)
      if mode == DexList.NATIONAL then return ctx.national[species] end
      return ctx.regional[species]
    end,
    forms = function(species) return ctx.formsOf[species] end,
    status = status,
  }
end

-- The dex number shown for a species: regional or national, by mode.
function Pokedex.dexNumber(ctx, species, mode)
  if mode == DexList.NATIONAL then return ctx.national[species] end
  return ctx.regional[species]
end

-- The mini and the pic colours of a species' form: the form's own (a
-- variant's), else the species'.
function Pokedex.monRecord(ctx, species, form)
  local def = ctx.pokemon[species]
  local name = Pokedex.formName(ctx, species, form)
  local formDef = name and def and def.forms and def.forms[name]
  return def, formDef, name
end

function Pokedex.colors(ctx, species, form, shiny)
  local def, formDef = Pokedex.monRecord(ctx, species, form)
  local pals = (formDef and formDef.palettes) or (def and def.palettes) or {}
  local p = (shiny and pals.shiny) or pals.normal or {}
  return { p[1] or WHITE, p[2] or BLACK }
end

function Pokedex.miniPath(ctx, species, form)
  local name = Pokedex.formName(ctx, species, form)
  local forms = ctx.icons.forms and ctx.icons.forms[species]
  local entry = (name and forms and forms[name]) or (ctx.icons.species and ctx.icons.species[species])
  return entry and (entry.mini or entry.icon) or nil
end

function Pokedex.types(ctx, species, form)
  local def, formDef = Pokedex.monRecord(ctx, species, form)
  local t = (formDef and formDef.types) or (def and def.types) or {}
  return t[1], t[2]
end

function Pokedex.footprint(ctx, species, form)
  local ui = ctx.ui or {}
  local name = Pokedex.formName(ctx, species, form)
  local forms = ui.footprintForms and ui.footprintForms[species]
  return (name and forms and forms[name]) or (ui.footprints and ui.footprints[species]) or nil
end

-- ------------------------------------------------------------ the main page

-- The view of the list page (pokedex/ListView.lua's):
--   list, cursor        DexList's
--   cells[row][col]     { number, species, form, caught, mini, colors } or
--                       { number } for a blank slot, nil past the list
--   pick                the cursor's { row, col }
--   current             the slot under the cursor: { species, form, caught,
--                       name, number, kind, height, weight, types = { t1,
--                       t2 }, pic = { colors } }, { number } on a blank slot
--   seen, owned         the counts; results on a search list
--   mode, rows, offset, metric
function Pokedex.mainView(ctx, state)
  local list, cursor = state.list, state.cursor
  -- A results list counts its results; the bar keeps the whole dex's.
  local counts = (list.search and state.counts) or list
  local view = {
    list = list, cursor = cursor, cells = {}, seen = counts.seen, owned = counts.owned,
    results = list.search and Search.count(list) or nil, mode = list.mode == "search" and state.mode or list.mode,
    rows = list.rows, offset = cursor.offset, metric = state.metric,
    pick = { row = math.floor(cursor.pos / 16), col = cursor.pos % 16 },
  }
  for row = 0, DexList.ROWS - 1 do
    view.cells[row] = {}
    for col = 0, DexList.COLS - 1 do
      local number = DexList.numberAt(cursor, row, col)
      local mon = list.mons[number]
      if mon then
        view.cells[row][col] = {
          number = Pokedex.dexNumber(ctx, mon.species, list.mode) or number,
          species = mon.species, form = mon.form, caught = mon.caught,
          mini = Pokedex.miniPath(ctx, mon.species, mon.form),
          colors = Pokedex.colors(ctx, mon.species, mon.form, false),
        }
      elseif DexList.blankNumber(list, number) then
        view.cells[row][col] = { number = number }
      end
    end
  end
  local number = DexList.cursorNumber(cursor)
  local mon = list.mons[number]
  if mon then
    local def = ctx.pokemon[mon.species]
    local t1, t2 = Pokedex.types(ctx, mon.species, mon.form)
    local entry = Info.entry(ctx.dex, mon.species, Pokedex.formName(ctx, mon.species, mon.form)) or {}
    local colors = Pokedex.colors(ctx, mon.species, mon.form, state.shiny)
    view.current = {
      species = mon.species, form = mon.form, caught = mon.caught,
      name = def and def.name or mon.species,
      number = Pokedex.dexNumber(ctx, mon.species, list.mode) or number,
      kind = entry.kind, height = entry.height, weight = entry.weight,
      types = { t1, (t2 ~= t1) and t2 or nil },
      pic = { colors = { WHITE, colors[1], colors[2], BLACK } },
    }
  elseif DexList.blankNumber(list, number) then
    view.current = { number = number }
  end
  return view
end

-- The ROM's tilemap into the screen: rows 0-18, the list rows' tiles
-- moved to their own ids (vTiles0 under LCDC's other tile block).
function Pokedex.placeTilemap(screen, map, width)
  width = width or 32
  for y = 0, 18 do
    for x = 0, width - 1 do
      local i = y * width + x + 1
      local tile, attr = map.tiles[i] or T.SPACE, map.attrs[i] or 0
      screen:put("bg", x, y, tile)
      screen:attr("bg", x, y, attr)
    end
  end
end

-- VRAM as StackDexGraphics leaves it.
function Pokedex.loadVram(screen)
  screen:load(0, 0x00, "dex", 0x00, 0x3d)         -- pokedex0 -> vTiles2
  screen:load(0, 0x80, "font", 0, 128)             -- the font, vTiles1
  screen:load(1, 0x00, "dex", 0x40, 0x3a)          -- pokedex1 -> vTiles5
  -- The list rows' block: vTiles0 $70-$77 are pokedex.png's $38-$3f.
  screen:load(0, T.LIST_BLOCK + T.GRID_FIRST, "dex", T.GRID_SHEET, 8)
  screen:loadObj(0, 0x00, "oam", 0, 31)            -- PokedexObjLZ -> vTiles0
  screen:loadObj(1, 0x00, "dex", 0x80, 0x40)       -- the area tiles -> vTiles3 (the (A) sprite)
  screen:load(0, 0x7d, "extras", 0, 2)             -- the gender symbols (BattleExtrasGFX)
end

function Pokedex.palettes(screen, ui)
  local pals = ui.pals or {}
  for slot, p in pairs(pals.bg or {}) do screen.bgPals[slot] = p end
  for slot, p in pairs(pals.ob or {}) do screen.obPals[slot] = p end
end

-- ------------------------------------------------------------ the entry

-- The mon an entry page shows: the slot under the cursor, the new entry's
-- catch, or the summary's mon (Pokedex.new's opts.pinned).
function Pokedex.entryMon(state)
  if state.newEntry then return state.newEntry end
  if state.pinned then return state.pinned end
  return state.list.mons[DexList.cursorNumber(state.cursor)]
end

Pokedex.Info = Info
Pokedex.Pages = Pages

-- The ring of an entry's tabs (restyle decision 1): Info, Stats, Bio,
-- Moves, Area; Area's RIGHT is Info and Info's LEFT is Area.  Stats only
-- for a caught species (decision 6).
Pokedex.RING = { "info", "stats", "bio", "moves", "area" }
Pokedex.CAUGHT_ONLY = { stats = true }
Pokedex.RING_INDEX = {}
for i, page in ipairs(Pokedex.RING) do Pokedex.RING_INDEX[page] = i end
Pokedex.MOVE_ROWS = EntryView.MOVE_ROWS
Pokedex.EVO_ROWS = EntryView.EVO_ROWS

-- Whether `page` opens only for a caught species: Stats always, Moves
-- without the Move Chip (InfoUnlocks.lua, docs/dev/info-unlocks-plan.md,
-- decision 8).
function Pokedex.needsCatch(page)
  if Pokedex.CAUGHT_ONLY[page] then return true end
  return page == "moves" and not Pokedex.moveChip()
end

function Pokedex.moveChip()
  return require(RUNTIME .. "InfoUnlocks").current("MOVE_CHIP")
end

-- The highest level in the party (eggs left out), the Moves tab's limit
-- without the Move Chip.
function Pokedex.partyLevel(save)
  local best = 1
  for _, mon in ipairs(type(save) == "table" and save.party or {}) do
    if type(mon) == "table" and not mon.isEgg and mon.species ~= "EGG" then
      best = math.max(best, tonumber(mon.level) or 1)
    end
  end
  return best
end

-- The page LEFT (-1) or RIGHT (+1) goes to from `page`.
function Pokedex.turn(page, delta, caught)
  local ring = Pokedex.RING
  local at
  for i, p in ipairs(ring) do if p == page then at = i end end
  if not at then return nil end
  local i = at
  repeat
    i = (i - 1 + delta) % #ring + 1
  until not (Pokedex.needsCatch(ring[i]) and not caught)
  return ring[i]
end

local function formRecord(ctx, mon)
  local def, formDef, name = Pokedex.monRecord(ctx, mon.species, mon.form)
  local function field(key)
    if formDef and formDef[key] ~= nil then return formDef[key] end
    return def and def[key]
  end
  return def, field, name, formDef
end

-- Bio's base experience: GetNewBaseExp's with EXP "New", else the base
-- data's.
function Pokedex.baseExp(ctx, state, mon)
  if not state.newExp then return nil end
  local ok, Experience = pcall(require, RUNTIME .. "battle.Experience")
  if not ok then return nil end
  local def, _, _, formDef = formRecord(ctx, mon)
  local useDef = (formDef and formDef.baseStats) and formDef or def
  local okExp, exp = pcall(Experience.newBaseExp, ctx.pokemon, mon.species, mon.form, useDef)
  return okExp and exp or nil
end

-- An ability's name (the ROM's, by its index) and description.
function Pokedex.abilityName(ctx, ability)
  local index
  for i, id in ipairs((ctx.constants or {}).abilityOrder or {}) do
    if id == ability then index = i - 1 end
  end
  return ((ctx.names or {}).abilities or {})[index or -1] or ability
end

local function infoTab(ctx, state, mon, view)
  local formName = Pokedex.formName(ctx, mon.species, mon.form)
  local entry = Info.entry(ctx.dex, mon.species, formName) or {}
  local t1, t2 = Pokedex.types(ctx, mon.species, mon.form)
  view.kind = entry.kind
  view.types = { t1, (t2 ~= t1) and t2 or nil }
  view.height = ListView.height(entry.height, state.metric)
  view.weight = ListView.weight(entry.weight, state.metric)
  view.lines = EntryView.textLines(entry.text, entry.text2)
  view.footprint = mon.caught and Pokedex.footprint(ctx, mon.species, mon.form) or nil
  view.charm = state.charm
  view.otherForms = not state.newEntry and not state.pinned and state.status ~= nil
    and Info.hasOtherForms(ctx.formsOf[mon.species], function(f) return state.status(mon.species, f) end, mon.form)
end

local function statsTab(ctx, state, mon, view)
  local _, field = formRecord(ctx, mon)
  view.stats = field("baseStats") or {}
  view.evs = field("evYield") or {}
  view.abilitySlot = state.abilitySlot or 0
  view.abilities = {}
  for i, id in ipairs(field("abilities") or {}) do view.abilities[i] = Pokedex.abilityName(ctx, id) end
  local ability = (field("abilities") or {})[view.abilitySlot + 1]
  if ability then view.abilityDesc = ((ctx.summaryUi or {}).abilities or {})[ability] end
end

-- The Bio tab's evolution line: { stages } for a straight line (each with
-- its mini), else { lines, more } paged by A (state.block).
function Pokedex.evolutionView(ctx, state, mon)
  local DexEvolution = require(RUNTIME .. "ui.DexEvolution")
  DexEvolution.state.pokemon = DexEvolution.state.pokemon or ctx.pokemon
  local pokemon = ctx.pokemon
  local shim = {
    game = state.game, save = state.save,
    current = function() return { species = mon.species } end,
    monName = function(_, id) local d = pokemon[id]; return d and d.name or tostring(id) end,
  }
  local ok, stages = pcall(DexEvolution.stagesFor, shim, 3)
  if ok and stages then
    local okF, Forms = pcall(require, RUNTIME .. "Forms")
    for _, st in ipairs(stages) do
      local form = st.form and okF and Forms.numberOf(st.species, st.form) or nil
      local c = Pokedex.colors(ctx, st.species, form, false)
      st.mini = Pokedex.miniPath(ctx, st.species, form)
      st.colors = { WHITE, c[1], c[2], BLACK }
    end
    return { stages = stages }
  end
  local okL, rows = pcall(DexEvolution.linesFor, shim)
  local all = {}
  for _, line in ipairs(okL and rows or {}) do
    all[#all + 1] = { text = (line.text or ""):gsub("^%s", ""), mark = line.mark }
  end
  local lines, block, blocks = Pages.block(all, state.block or 0, EntryView.EVO_ROWS)
  return { lines = lines, more = blocks > 1, block = block }
end

local function bioTab(ctx, state, mon, view)
  local _, field = formRecord(ctx, mon)
  local strings = (ctx.ui or {}).strings or {}
  view.catchRate = field("catchRate") or 0
  view.baseExp = Pokedex.baseExp(ctx, state, mon) or field("baseExp") or 0
  view.gender = field("gender")
  local groups = field("eggGroups") or {}
  local names = strings.eggGroups or {}
  local list = { names[groups[1] or ""] or groups[1] }
  if groups[2] and groups[2] ~= groups[1] then list[2] = names[groups[2]] or groups[2] end
  view.eggGroups = table.concat(list, ", ")
  local hatch = field("hatch")
  local none = groups[1] == "EGG_NONE" and (groups[2] == nil or groups[2] == "EGG_NONE")
  view.hatch = (not none and hatch ~= "HATCH_UNKNOWN") and (strings.hatchRates or {})[hatch or ""] or ""
  view.growth = (strings.growthRates or {})[field("growthRate") or ""]
  view.evolution = Pokedex.evolutionView(ctx, state, mon)
  local okMet, MetCounter = pcall(require, RUNTIME .. "MetCounter")
  view.met = okMet and MetCounter.get(state.save, mon.species) or 0
end

-- The Moves tab's rows (state.block's eleven): level, name, type,
-- category, power.  The list is the one in use (Pokedex.levelMoves).
function Pokedex.moveRows(ctx, state, mon)
  local data = state.game and state.game.data or {}
  local all = {}
  for _, row in ipairs(Pokedex.levelMoves(ctx, state, mon)) do
    local m = (ctx.moves or {})[row.move] or {}
    local e = (data.moves or {})[row.move] or {}
    all[#all + 1] = { level = tonumber(row.level) or 1, name = m.name or e.name or tostring(row.move),
      type = m.type or e.type or "NORMAL", category = m.category or e.category, power = m.power or e.power }
  end
  return all
end

local function movesTab(ctx, state, mon, view)
  local all = Pokedex.moveRows(ctx, state, mon)
  -- Without the Move Chip: the moves up to the party's highest level.
  if not Pokedex.moveChip() then
    local cap = Pokedex.partyLevel(state.save or (state.game and state.game.save))
    local kept = {}
    for _, r in ipairs(all) do if r.level <= cap then kept[#kept + 1] = r end end
    view.moveCap, view.movesHidden = cap, #all - #kept
    all = kept
  end
  local rows, block, blocks = Pages.block(all, state.block or 0, EntryView.MOVE_ROWS)
  view.moves, view.moveCount, view.moveFirst = {}, #all, block * EntryView.MOVE_ROWS + 1
  for _, r in ipairs(rows) do view.moves[#view.moves + 1] = r end
  view.moreMoves = blocks > 1
end

Pokedex.TABS = { info = infoTab, stats = statsTab, bio = bioTab, moves = movesTab }

-- The view of an entry tab (pokedex/EntryView.lua's).  state: page, mode,
-- shiny, newEntry, charm, metric, status, abilitySlot, block, game, save.
function Pokedex.entryView(ctx, state, mon)
  local def = ctx.pokemon[mon.species]
  local colors = Pokedex.colors(ctx, mon.species, mon.form, state.shiny)
  local view = {
    page = state.page, species = mon.species, form = mon.form, caught = mon.caught,
    name = def and def.name or mon.species, newEntry = state.newEntry ~= nil,
    number = Pokedex.dexNumber(ctx, mon.species, state.mode) or 0,
    mini = Pokedex.miniPath(ctx, mon.species, mon.form),
    miniColors = { WHITE, colors[1], colors[2], BLACK },
    picColors = { WHITE, colors[1], colors[2], BLACK },
    can = function(page) return not (Pokedex.needsCatch(page) and not mon.caught) end,
  }
  local tab = Pokedex.TABS[state.page]
  if tab then tab(ctx, state, mon, view) end
  return view
end

-- The level-up moves in use (the game's data: MOVESETS GLEAMING moves weak
-- upgrades down and adds the line's rows, EarlyMoves.lua and
-- InheritedMoves.lua), else the cache's.
function Pokedex.levelMoves(ctx, state, mon)
  local data = state.game and state.game.data or {}
  local _, field, formName = formRecord(ctx, mon)
  local levelMoves
  if data.pokemon and data.pokemon[mon.species] then
    local ok, InheritedMoves = pcall(require, RUNTIME .. "InheritedMoves")
    if ok then levelMoves = InheritedMoves.rowsForSpecies(data, mon.species, formName) end
  end
  return levelMoves or field("levelMoves") or {}
end

-- The Moves and evolution lines as text (the cart's pages before the
-- restyle; the drivers read them): "%3d Move" rows, or the evolution
-- line's rows with "→".
function Pokedex.cartLines(ctx, state, mon, page)
  if page == "moves" then
    local DexMoves = require(RUNTIME .. "ui.DexMoves")
    local data = state.game and state.game.data or {}
    local lines = {}
    for _, row in ipairs(DexMoves.rows({ levelMoves = Pokedex.levelMoves(ctx, state, mon) }, data.moves)) do
      lines[#lines + 1] = DexMoves.line(row)
    end
    return lines
  end
  local DexEvolution = require(RUNTIME .. "ui.DexEvolution")
  DexEvolution.state.pokemon = DexEvolution.state.pokemon or ctx.pokemon
  local pokemon = ctx.pokemon
  local shim = {
    game = state.game, save = state.save,
    current = function() return { species = mon.species } end,
    monName = function(_, id) local d = pokemon[id]; return d and d.name or tostring(id) end,
  }
  local ok, rows = pcall(DexEvolution.linesFor, shim)
  local lines = {}
  for _, line in ipairs(ok and rows or {}) do lines[#lines + 1] = line.text or "" end
  if #lines == 0 then lines[1] = DexEvolution.NONE end
  return lines
end

-- ------------------------------------------------------------ Area

Pokedex.Area = Area

-- The landmark marks Area.regionOf compares against, and landmarks by
-- index.
function Pokedex.landmarks(ctx)
  if ctx.landmarkIndex then return ctx.landmarkIndex, ctx.landmarkMarks end
  local byIndex, marks = {}, {}
  for id, rec in pairs((ctx.landmarks or {}).landmarks or {}) do
    if rec.index then byIndex[rec.index] = rec end
    if id == "PALLET_TOWN" or id == "SHAMOUTI_ISLAND" then marks[id] = rec.index end
  end
  ctx.landmarkIndex, ctx.landmarkMarks = byIndex, marks
  return byIndex, marks
end

-- The fish group a map fishes from, the swarm swapped in (DexNav.read's).
local function fishGroupOf(enc, def, mapId, swarm)
  local group = (def and def.fishGroup) or (enc.fishMaps or {})[mapId]
  if not group or group == 0 or group == "FISHGROUP_NONE" or not enc.fishGroups then return nil end
  local okEnc, Encounter = pcall(require, "src.battle.gen2.Encounter")
  local ok, key = pcall(function() return okEnc and Encounter.fishGroupFor(enc, group, swarm) or group end)
  return enc.fishGroups[ok and key or group]
end

-- The maps with a wild list of any kind, sorted.
local function wildMaps(enc)
  local ids, seen = {}, {}
  for _, key in ipairs({ "grass", "water", "fishMaps", "trees", "rocks" }) do
    for id in pairs(enc[key] or {}) do
      if type(id) == "string" and not seen[id] then
        seen[id] = true
        ids[#ids + 1] = id
      end
    end
  end
  table.sort(ids)
  return ids
end

-- Every place each species lives (Area.collect) from the tables the
-- encounters roll from: World's (the randomizer and the outbreak already
-- written in), the swarms of each map, the roamers where they are now.
function Pokedex.areaIndex(ctx, game)
  local world = game and game.world
  local save = (game and game.save) or {}
  local enc = (world and world.encounters) or (game and game.data and game.data.gen2Encounters) or {}
  local maps = (world and world.maps) or ctx.maps or {}
  local byIndex, marks = Pokedex.landmarks(ctx)
  local DexNav = require(RUNTIME .. "DexNav")
  local okR, Roamers = pcall(require, "src.core.gen2.Roamers")
  local Swarm = okR and Roamers and Roamers.Swarm
  local swarm
  if Swarm and Swarm.fishing and world and world.engineFlagResolver then
    local ok, value = pcall(Swarm.fishing, save, world:engineFlagResolver())
    swarm = ok and value or nil
  end
  local tod = world and world.tod
  return Area.collect({
    maps = wildMaps(enc),
    pages = function(mapId)
      local tables = enc
      if Swarm and Swarm.tables then
        local ok, t = pcall(Swarm.tables, save, enc, mapId)
        if ok and t then tables = t end
      end
      local ok, pages = pcall(DexNav.pages, { tables = tables, encounters = enc, mapId = mapId,
        fishGroup = fishGroupOf(enc, maps[mapId], mapId, swarm), tod = tod })
      return ok and pages or {}
    end,
    landmark = function(mapId)
      local def = maps[mapId]
      return def and def.landmark and byIndex[def.landmark] or nil
    end,
    regionOf = function(index) return Area.regionOf(index, marks) end,
    tableRegion = function(mapId) return Area.REGION_OF[(enc.regions or {})[mapId] or ""] end,
    contest = enc.bugContest,
    roamers = type(save.roamers) == "table" and save.roamers or {},
  })
end

-- The regions SELECT may show: Kanto after the Hall of Fame, the Orange
-- Islands once Shamouti has been seen as well.
function Pokedex.areaUnlocked(game)
  local save = (game and game.save) or {}
  local world = game and game.world
  local hof = require((MODULE:gsub("Pokedex$", "Pokegear"))).hofEntered(save)
  local shamouti = false
  if world and world.engineFlag and world.engineFlagId then
    local ok, on = pcall(function() return world:engineFlag(world:engineFlagId("ENGINE_SEEN_SHAMOUTI_ISLAND")) end)
    shamouti = ok and on == true
  end
  return { true, hof, hof and shamouti }
end

-- The variant a mon's form is, for the match (nil for a plain or cosmetic
-- form).
function Pokedex.areaMatch(ctx, mon)
  local name = Pokedex.formName(ctx, mon.species, mon.form)
  local okF, Forms = pcall(require, RUNTIME .. "Forms")
  local variant = name and okF and Forms.isVariant(mon.species, name) and name or nil
  return Area.matcher(mon.species, variant, Info.COSMETIC[mon.species] == true)
end

-- Pokedex_Area's start: the player's region and the hour's list (Day in
-- the evening).
function Pokedex.areaMode(ctx, game)
  local world = game and game.world
  local mapId = world and world.map and world.map.id
  local def = mapId and world.maps and world.maps[mapId]
  local _, marks = Pokedex.landmarks(ctx)
  local tod = world and world.tod
  if tod == "DARK" then tod = "NITE" end
  local t = Area.TOD_TYPE[tod or "DAY"] or 2
  return { region = Area.regionOf(def and def.landmark or 0, marks), type = t, last = t, unknown = false }
end

-- The Area tab's view: the entry bar's (Pokedex.entryView) and the map's
-- (Area.layout), the footer's (AreaView.list).  state: areaIndex,
-- areaMode, areaUnlocked, playerMap and the entry's.
function Pokedex.areaView(ctx, state, mon)
  local view = Pokedex.entryView(ctx, state, mon)
  view.ui, view.charmap = ctx.ui, ctx.font and ctx.font.charmap
  local mode = state.areaMode
  local match = Pokedex.areaMatch(ctx, mon)
  local valid = Area.valid(state.areaIndex or {}, match, state.areaUnlocked or { true })
  view.region, view.unknown = mode.region, mode.unknown
  view.showSel = Area.count(valid, nil) > 0
  if not mode.unknown then
    view.nests, view.highlight = Area.nests(state.areaIndex or {}, mode.type, mode.region, match, state.playerMap)
    view.showA = Area.count(valid, mode.region) > 1
    view.typeName = Area.TYPES[mode.type]
  end
  return view, valid
end

-- ------------------------------------------------------------ the screen

local Screen = {}
Screen.__index = Screen
Screen.isOpaque = true

function Screen.wantsFillScale() return true end
function Screen.drawsWidescreen() return true end

function Pokedex.status(save)
  local DexForms = require(RUNTIME .. "DexForms")
  return function(species, form) return DexForms.status(save, species, form) end
end

function Pokedex.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, Screen)
  self.ctx, self.game, self.opts = ctx, game, opts
  self.save = opts.save or (game and game.save) or {}
  self.onClose = opts.onClose or opts.onCancel
  local DexForms = require(RUNTIME .. "DexForms")
  DexForms.fill(self.save)
  DexForms.syncOwned(self.save)
  self.mode = self.save.gleamingDexMode == DexList.NATIONAL and DexList.NATIONAL or DexList.REGIONAL
  self.searchFields = Search.fresh()
  self.searchRanges = Search.ranges(ctx.constants)
  self:rebuild()
  self.page = "main"
  self.charm = Pokedex.hasCharm(self.save)
  self.metric = Pokedex.metric(self.save)
  self.newExp = Pokedex.newExp(self.save)
  self.status = Pokedex.status(self.save)
  if opts.newEntry and opts.entrySpecies then
    -- NewPokedexEntry: the catch, caught, in its form (an evolution names
    -- its own: opts.entryForm).
    self.newEntry = { species = opts.entrySpecies, caught = true,
      form = opts.entryForm or Pokedex.caughtForm(game, opts.entrySpecies) }
    self.page = "info"
    self.cry = opts.entrySpecies
  elseif type(opts.pinned) == "table" and opts.pinned.species then
    -- One species' entry, opened from the summary (START): its form, owned,
    -- on the page asked for when it opens (Moves), else Info.
    self.pinned = { species = opts.pinned.species, form = opts.pinned.form or DexList.PLAIN, caught = true }
    local page = opts.pinned.page or "info"
    -- Area needs its index read first (enterArea): not a page to open on.
    if not Pokedex.RING_INDEX[page] or page == "area" then page = "info" end
    self.page, self.block = page, 0
  end
  local MenuRepeat = require("src.ui.MenuRepeat")
  self.hold = MenuRepeat.new(MenuRepeat.GEN2_DELAY, MenuRepeat.GEN2_RATE)
  self.gbc = Gbc.new()
  self.images = {}
  self.dirty = true
  return self
end

function Pokedex.hasCharm(save)
  local inventory = type(save) == "table" and save.inventory
  return type(inventory) == "table" and (inventory.SHINY_CHARM or 0) > 0
end

function Pokedex.newExp(save)
  local ok, Options = pcall(require, RUNTIME .. "Options")
  return ok and Options.get(save, "exp") == "new" or false
end

function Pokedex.metric(save)
  local ok, Options = pcall(require, RUNTIME .. "Options")
  return ok and Options.get(save, "dexUnits") == "metric" or false
end

-- The form of the mon the battle under the dex just caught.
function Pokedex.caughtForm(game, species)
  local DexForms = require(RUNTIME .. "DexForms")
  local states = game and game.stack and game.stack.states or {}
  for i = #states, 1, -1 do
    local st = states[i]
    local latch = type(st) == "table" and st.enemyHudLatch
    local mon = (latch and latch.mon) or (type(st) == "table" and st.battle and st.battle.enemy)
    if type(mon) == "table" and mon.species == species then return DexForms.formOf(mon) end
  end
  return DexList.PLAIN
end

function Screen:rebuild()
  self.list = self:listFor()
  -- wDexPrevCursorPos / wDexPrevOffset: the place the dex was left, for the
  -- length of the game session.
  local prev = self.game and self.game.gleamingDexCursor
  if prev and prev.mode == self.mode then
    self.cursor = { pos = prev.pos, offset = math.max(0, math.min(prev.offset, DexList.maxOffset(self.list))) }
  else
    self.cursor = { pos = 0, offset = 0 }
  end
end

function Screen:close()
  if self.game then
    self.game.gleamingDexCursor = { mode = self.mode, pos = self.cursor.pos, offset = self.cursor.offset }
  end
  self.save.gleamingDexMode = self.mode
  if self.onClose then self.onClose() end
end

function Screen:update(_dt)
  self:stepPicLoop()
  local input = self.game and self.game.input
  if not input then return end
  if self.cry then
    local ok, Sound = pcall(require, "src.core.Sound")
    local data = self.game and self.game.data
    if ok and data and data.audio and data.audio.cries and data.audio.cries[self.cry] then
      pcall(Sound.playCry, data, self.cry)
    end
    self.cry = nil
  end
  if self.page == "mode" then return self:updateMode(input) end
  if self.page == "unown" then return self:updateUnown(input) end
  if self.page == "search" then return self:updateSearch(input) end
  if self.page ~= "main" then return self:updateInfo(input) end
  if input:wasPressed("b") then
    -- In search mode B goes back to the search.
    if self.searchMode then return self:openSearch() end
    self:close()
    return
  end
  if input:wasPressed("start") then return self:openSearch() end
  if input:wasPressed("select") then return self:openMode() end
  if input:wasPressed("a") then
    local mon = self.list.mons[DexList.cursorNumber(self.cursor)]
    if mon then
      -- Opening an entry plays the species' cry (Crystal's dex does).
      self.page, self.block, self.dirty = "info", 0, true
      self.cry = mon.species
    end
    return
  end
  local MenuRepeat = require("src.ui.MenuRepeat")
  local dir = MenuRepeat.direction(self.hold, input)
  local delta = ({ left = -1, right = 1, up = -16, down = 16 })[dir or ""]
  if delta and DexList.move(self.cursor, self.list, delta) then self.dirty = true end
end

-- Pokedex_ScrollPageMon: the previous or next slot with a species in it
-- (caught only on Bio and Stats).  False, the cursor unmoved, at the end.
function Screen:scrollMon(delta, caughtOnly)
  local pos, offset = self.cursor.pos, self.cursor.offset
  while true do
    if not DexList.move(self.cursor, self.list, delta) then break end
    local mon = self.list.mons[DexList.cursorNumber(self.cursor)]
    if mon and (mon.caught or not caughtOnly) then return true end
  end
  self.cursor.pos, self.cursor.offset = pos, offset
  return false
end

-- Pokedex_ChangeForm: START on an entry page.
function Screen:changeForm(caughtOnly)
  local number = DexList.cursorNumber(self.cursor)
  local mon = self.list.mons[number]
  if not mon then return false end
  local species = mon.species
  local status = function(f)
    local st = self.status(species, f)
    if caughtOnly and st ~= "caught" and not (Info.COSMETIC[species] and st) then return nil end
    return st
  end
  local form = Info.nextForm(self.ctx.formsOf[species], status, mon.form)
  if not form then return false end
  local caught = status(form) == "caught"
  if Info.COSMETIC[species] then caught = mon.caught end
  self.list.mons[number] = { species = species, form = form, caught = caught }
  return true
end

-- The next ability slot A shows on Stats: the next slot with another
-- ability (a species with one ability twice has two pills, not three).
function Pokedex.nextAbility(abilities, slot)
  abilities = abilities or {}
  local current = abilities[(slot or 0) + 1]
  for step = 1, 3 do
    local next = ((slot or 0) + step) % 3
    local a = abilities[next + 1]
    if a and a ~= current then
      local first = true
      for k = 1, next do if abilities[k] == a then first = false end end
      if first then return next end
    end
  end
  return slot or 0
end

-- A on an entry page: Info's cry (restyle decision 3), Stats' next
-- ability, Bio's and Moves' next rows.
function Screen:pressA(mon)
  local page = self.page
  if page == "info" then
    self.cry = mon and mon.species
  elseif page == "stats" then
    local _, field = formRecord(self.ctx, mon)
    self.abilitySlot, self.dirty = Pokedex.nextAbility(field("abilities"), self.abilitySlot), true
  else
    self.block, self.dirty = (self.block or 0) + 1, true
  end
end

function Screen:updateInfo(input)
  if self.newEntry then
    -- The new entry after a catch: one page now; A or B leaves.
    if input:wasPressed("a") or input:wasPressed("b") then
      if self.onClose then self.onClose() end
    end
    return
  end
  local mon = Pokedex.entryMon(self)
  local page = self.page
  local caughtOnly = Pokedex.needsCatch(page)
  if page == "area" and self:updateArea(input, mon) then return end
  if self.pinned then return self:updatePinned(input, mon) end
  if input:wasPressed("b") then
    self.page, self.dirty = "main", true
  elseif input:wasPressed("a") then
    self:pressA(mon)
  elseif input:wasPressed("select") then
    if self.charm then self.shiny, self.dirty = not self.shiny, true end
  elseif input:wasPressed("start") then
    if self:changeForm(caughtOnly) then
      self.block, self.dirty = 0, true
      if page == "area" then self:resetArea(Pokedex.entryMon(self)) end
    end
  else
    self:movePage(input, mon, caughtOnly)
  end
end

-- The summary's entry: one species, so no UP/DOWN and no START (the
-- form is the mon's); B goes back to the summary.
function Screen:updatePinned(input, mon)
  if input:wasPressed("b") then
    if self.onClose then self.onClose() end
  elseif input:wasPressed("a") then
    self:pressA(mon)
  elseif input:wasPressed("select") then
    if self.charm then self.shiny, self.dirty = not self.shiny, true end
  else
    local MenuRepeat = require("src.ui.MenuRepeat")
    local dir = MenuRepeat.direction(self.hold, input)
    if dir == "left" or dir == "right" then
      local to = Pokedex.turn(self.page, dir == "left" and -1 or 1, mon and mon.caught)
      if to then
        if to == "stats" then self.abilitySlot = 0 end
        if to == "area" then self:enterArea(mon) end
        self.page, self.block, self.dirty = to, 0, true
      end
    end
  end
end

-- The D-pad on an entry page: UP and DOWN the next species, LEFT and RIGHT
-- the ring.
function Screen:movePage(input, mon, caughtOnly)
  local page = self.page
  local MenuRepeat = require("src.ui.MenuRepeat")
  local dir = MenuRepeat.direction(self.hold, input)
  if dir == "up" or dir == "down" then
    if self:scrollMon(dir == "up" and -1 or 1, caughtOnly) then
      self.block, self.dirty = 0, true
      -- The next species' cry, as when it is opened from the list.
      local next = Pokedex.entryMon(self)
      self.cry = next and next.species
      if page == "area" then self:resetArea(Pokedex.entryMon(self)) end
    end
  elseif dir == "left" or dir == "right" then
    local to = Pokedex.turn(page, dir == "left" and -1 or 1, mon and mon.caught)
    if to then
      -- Pokedex_Stats from another page starts on the first ability.
      if to == "stats" then self.abilitySlot = 0 end
      if to == "area" then self:enterArea(mon) end
      self.page, self.block, self.dirty = to, 0, true
    end
  end
end

-- Pokedex_Area: the player's region and the hour's list, then the first
-- list with nests from there.
function Screen:enterArea(mon)
  self.areaIndex = self.areaIndex or Pokedex.areaIndex(self.ctx, self.game)
  self.areaUnlocked = Pokedex.areaUnlocked(self.game)
  local world = self.game and self.game.world
  self.playerMap = world and world.map and world.map.id
  self.areaMode = Pokedex.areaMode(self.ctx, self.game)
  self:resetArea(mon)
end

-- Pokedex_Area_ResetLocationData: a new species or form keeps the region
-- and the last list used.
function Screen:resetArea(mon)
  if not (mon and self.areaMode) then return end
  local valid = Area.valid(self.areaIndex or {}, Pokedex.areaMatch(self.ctx, mon), self.areaUnlocked or { true })
  Area.reset(valid, self.areaMode)
  self.dirty = true
end

-- Area's own buttons: A the next list, SELECT the next region.  True when
-- the button was Area's.  START (the next form) and UP and DOWN (the next
-- seen species) are the other pages', then the lists are read again.
function Screen:updateArea(input, mon)
  if not (mon and self.areaMode) then return false end
  local function valid()
    return Area.valid(self.areaIndex or {}, Pokedex.areaMatch(self.ctx, mon), self.areaUnlocked)
  end
  if input:wasPressed("a") then
    if Area.pressA(valid(), self.areaMode) then self.dirty = true end
    return true
  elseif input:wasPressed("select") then
    if Area.pressSelect(valid(), self.areaMode, self.areaUnlocked) then self.dirty = true end
    return true
  end
  return false
end

-- ------------------------------------------------------------ Mode, Search, Unown

-- ENGINE_UNOWN_DEX: the Ruins of Alph researcher's upgrade.
function Pokedex.unownDex(game)
  local world = game and game.world
  if world and world.engineFlag and world.engineFlagId then
    local ok, on = pcall(function() return world:engineFlag(world:engineFlagId("ENGINE_UNOWN_DEX")) end)
    if ok then return on and true or false end
  end
  local flags = game and game.save and game.save.engineFlags
  return type(flags) == "table" and flags.ENGINE_UNOWN_DEX == true or false
end

-- The Unown Dex's view (ListView.unown).
function Pokedex.unownView(ctx, state)
  local caught = {}
  for form = 1, Mode.UNOWN_FORMS do
    if state.status and state.status("UNOWN", form) == "caught" then caught[form] = true end
  end
  local form = Mode.unownForm(state.unownCursor or 0)
  local colors = Pokedex.colors(ctx, "UNOWN", form, state.shiny)
  return {
    caught = caught, form = form, charm = state.charm,
    word = (((ctx.ui or {}).strings or {}).unownWords or {})[form],
    pic = { colors = { WHITE, colors[1], colors[2], BLACK } },
  }
end

-- A type or egg group field's value (fields 2 to 5).
local function searchValue(consts, strings, fields, i)
  local isType = i <= 3
  local key = (isType and Search.typeName or Search.groupName)(consts, fields[i])
  if not key then return { kind = "any" } end
  local names = (isType and strings.types or strings.eggGroups) or {}
  return { kind = isType and "type" or "text", key = key, text = names[key] or key }
end

-- The search page's view (SearchView.list): each field's value.
function Pokedex.searchView(ctx, state)
  local consts = ctx.constants or {}
  local ui = ctx.ui or {}
  local strings = ui.strings or {}
  local fields = state.searchFields or Search.fresh()
  local values = { { kind = "text", text = fields[1] == 1 and "A to Z" or "Number" } }
  for i = 2, 5 do values[i] = searchValue(consts, strings, fields, i) end
  local color = Search.colorName(consts, fields[6])
  local ink = color and ((ui.pals or {}).bodyColors or {})[color] or nil
  values[6] = color and { kind = "color", text = (strings.bodyColors or {})[color] or color, ink = ink }
    or { kind = "any" }
  local shape = Search.shapeName(consts, fields[7])
  values[7] = shape and { kind = "shape", ink = ink or BLACK,
    path = "assets/generated/gfx/shapes/" .. shape:gsub("^SHAPE_", ""):lower() .. ".png" } or { kind = "any" }
  return { cursor = state.searchCursor or 0, values = values, tick = state.searchTick, none = state.searchNone }
end

-- What a search compares: a form's own types and egg groups, its body data.
function Pokedex.searchRecord(ctx)
  return function(species, form)
    local def, field, formName = formRecord(ctx, { species = species, form = form })
    if not def then return nil end
    local t1, t2 = Pokedex.types(ctx, species, form)
    local entry = Info.entry(ctx.dex, species, formName) or {}
    return { types = { t1, t2 }, groups = field("eggGroups") or {}, color = entry.color, shape = entry.shape }
  end
end

function Screen:listFor()
  local info = Pokedex.listInfo(self.ctx, Pokedex.status(self.save))
  local whole = DexList.build(info, self.mode)
  self.counts = { seen = whole.seen, owned = whole.owned }
  if not self.searchMode then return whole end
  local fields = self.searchFields
  local order = fields[1] == 1 and DexList.ALPHA or self.mode
  local match = Search.matcher(self.ctx.constants, fields, Pokedex.searchRecord(self.ctx))
  return Search.results(info, order, self.mode, Search.isNull(fields), match)
end

function Screen:toMain(resetCursor)
  if resetCursor then self.cursor = { pos = 0, offset = 0 } end
  self.page, self.dirty = "main", true
end

-- Pokedex_Mode: the row of the mode in use.
function Screen:openMode()
  self.page, self.dirty = "mode", true
  self.modeRow = self.mode == DexList.NATIONAL and Mode.NATIONAL or Mode.REGIONAL
  self.unownDex = Pokedex.unownDex(self.game)
end

function Screen:updateMode(input)
  if input:wasPressed("a") then
    local row = self.modeRow
    if row == Mode.REGIONAL or row == Mode.NATIONAL then
      self.mode = row == Mode.NATIONAL and DexList.NATIONAL or DexList.REGIONAL
      self.list = self:listFor()
      self:toMain(true)
    elseif row == Mode.UNOWN then
      self.page, self.unownCursor, self.dirty = "unown", 0, true
    else
      self:toMain(false)
    end
    return
  end
  if input:wasPressed("b") or input:wasPressed("select") then return self:toMain(false) end
  local MenuRepeat = require("src.ui.MenuRepeat")
  local dir = MenuRepeat.direction(self.hold, input)
  if dir == "up" or dir == "down" then
    self.modeRow = Mode.step(self.modeRow, dir == "up" and -1 or 1, self.unownDex)
    self.dirty = true
  end
end

function Screen:updateUnown(input)
  if input:wasPressed("b") then
    self.page, self.dirty = "mode", true
    return
  end
  if input:wasPressed("select") then
    if self.charm then self.shiny, self.dirty = not self.shiny, true end
    return
  end
  local MenuRepeat = require("src.ui.MenuRepeat")
  local dir = MenuRepeat.direction(self.hold, input)
  if dir then
    self.unownCursor = Mode.moveUnown(self.unownCursor or 0, dir)
    self.dirty = true
  end
end

-- Pokedex_Search: the fields stay while in search mode.
function Screen:openSearch()
  if not self.searchMode then self.searchFields = Search.fresh() end
  self.searchCursor, self.page, self.dirty = 0, "search", true
end

function Screen:startSearch()
  self.searchMode = true
  self.list = self:listFor()
  self.searchFound = self.list.final > 0
  self.searchTick, self.dirty = 0, true
end

-- The 81 frames of the slowpoke, then the results or Sfx_Wrong.
function Screen:searching()
  self.searchTick, self.dirty = self.searchTick + 1, true
  if self.searchTick < Search.WAIT then return end
  self.searchTick = nil
  if self.searchFound then return self:toMain(true) end
  self.searchNone = true
  local world = self.game and self.game.world
  if world and world.playSfxNamed then pcall(world.playSfxNamed, world, "Sfx_Wrong") end
end

function Screen:updateSearch(input)
  if self.searchTick then return self:searching() end
  local row = self.searchCursor or 0
  for _, key in ipairs({ "a", "b", "start", "select", "up", "down", "left", "right" }) do
    if self.searchNone and input:wasPressed(key) then self.searchNone, self.dirty = nil, true end
  end
  if input:wasPressed("a") and row < Search.START then
    if Search.cycle(self.searchFields, row, 1, self.searchRanges) then self.dirty = true end
    return
  elseif input:wasPressed("a") or input:wasPressed("start") then
    return self:startSearch()
  elseif input:wasPressed("b") then
    if self.searchMode then
      self.searchMode = false
      self.list = self:listFor()
      return self:toMain(true)
    end
    return self:toMain(false)
  elseif input:wasPressed("select") then
    self.searchFields, self.dirty = Search.fresh(), true
    return
  end
  local MenuRepeat = require("src.ui.MenuRepeat")
  local dir = MenuRepeat.direction(self.hold, input)
  if dir == "up" or dir == "down" then
    self.searchCursor, self.dirty = Search.moveCursor(row, dir == "up" and -1 or 1), true
  elseif dir == "left" or dir == "right" then
    if Search.cycle(self.searchFields, row, dir == "left" and -1 or 1, self.searchRanges) then self.dirty = true end
  end
end

function Screen:source(name, path, perRow)
  local gbc = self.gbc
  if gbc.sources and gbc.sources[name] and gbc.sources[name].path == path then return end
  local cache = self.ctx.cache
  gbc:addSource(name, path, perRow, function(p) return cache:assetPath(p) end)
end

function Screen:image(path)
  if not path then return nil end
  local cached = self.images[path]
  if cached == nil then
    local ok, image = pcall(love.graphics.newImage, self.ctx.cache:assetPath(path))
    cached = ok and image or false
    if cached then cached:setFilter("nearest", "nearest") end
    self.images[path] = cached
  end
  return cached or nil
end

local function paint(colors, body)
  local GbcPalette = require("src.render.GbcPalette")
  if GbcPalette.available() then GbcPalette.with(colors, body) else body() end
end

function Screen:drawPic(item)
  local G = love.graphics
  local SummaryMenu = require("src.ui.gen2.SummaryMenu")
  self.picHost = self.picHost or { game = self.game, pokemon = self.game and self.game.data and self.game.data.pokemon,
    picCache = {} }
  local host = self.picHost
  local image, trueColor
  if item.kind == "question" then
    image = self:image((self.ctx.graphics.QuestionMarkLZ or {}).image)
  else
    local mon = { species = item.species }
    local name = Pokedex.formName(self.ctx, item.species, item.form)
    if item.species == "UNOWN" then mon.unownLetter = item.form end
    if name then mon.form = name; mon.dvs = { form = name } end
    local ok, path, tc, vanilla = pcall(SummaryMenu.picPath, host, mon)
    if ok then
      image, trueColor = SummaryMenu.picImage(host, path), tc
      local view = image and self:picLoopFor(host, mon, item, path, vanilla)
      local sheet, quad, size
      if view then sheet, quad, size = view:frame() end
      if sheet then
        G.push()
        G.translate(item.x, item.y)
        SummaryMenu.drawPicBlock(host, sheet, item.colors, quad, size, view.trueColor)
        G.pop()
        return
      end
    end
  end
  if not image then return end
  G.push()
  G.translate(item.x, item.y)
  SummaryMenu.drawPicBlock(host, image, item.colors, nil, nil, trueColor)
  G.pop()
end

-- Still frames before the shown pic's first pass, so the list's card does
-- not start a pass on every species the cursor runs over.
Pokedex.PIC_FIRST = 30

-- PIC LOOP (docs/dev/classic-pic-loop-plan.md, PR 4): the shown pic's
-- loop (battle/PicLoop.lua's View), made here when the pic changes and
-- stepped by update (Screen:stepPicLoop), not here: a frame is not always
-- drawn.  Crystal's Pokédex never animates; with
-- PIC LOOP on the classic pics move here as in battle.  The sheet comes
-- the summary's way (MonAnimView.start: the form's row, a replaced pic with
-- its sheet not replaced stays still); its own pass is not played.
function Screen:picLoopFor(host, mon, item, path, vanilla)
  local key = ("%s/%s@%s,%s"):format(tostring(item.species), tostring(item.form), tostring(item.x), tostring(item.y))
  local slot = self.picLoop
  if not (slot and slot.key == key) then
    slot = { key = key }
    self.picLoop = slot
    if PicLoop.state.on() then
      local MonAnimView = require("src.render.MonAnimView")
      local Sprites = require("src.pokemon.Sprites")
      local SummaryMenu = require("src.ui.gen2.SummaryMenu")
      local ok, engine = pcall(MonAnimView.start, host.pokemon and host.pokemon[mon.species], mon, "menu",
        function(p) return SummaryMenu.picImage(host, p) end, nil, {
          resolve = function(sheet) return Sprites.pic(sheet, SummaryMenu.picCtx(host, mon, "summary_anim")) end,
          staticReplaced = MonAnimView.replaced(vanilla, path),
        })
      if ok and engine and engine.runner and engine.runner.data then
        slot.view = PicLoop.View.new(nil, engine.runner.data, engine.sheet, engine.size, Pokedex.PIC_FIRST)
      end
    end
  end
  slot.drawnAt = self.picUpdates or 0
  return slot.view
end

-- One frame of the shown pic's loop.  A pic not drawn for half a second
-- (another page) is dropped, so it starts still when it is back.
function Screen:stepPicLoop()
  self.picUpdates = (self.picUpdates or 0) + 1
  local slot = self.picLoop
  if not slot then return end
  if self.picUpdates - (slot.drawnAt or 0) > 30 then
    self.picLoop = nil
    return
  end
  if slot.view and slot.view:step() then slot.view = nil end
end

-- A mini cut out by its mask (ui/MiniKey.lua): its ground clear, the white
-- inside kept.
function Screen:keyedImage(path, image)
  return MiniKey.image(function(p) return self.ctx.cache:assetPath(p) end, path) or image
end

-- The pages drawn by pokedex/ListView.lua rather than the tile compositor.
Pokedex.LIST_PAGES = { main = true, mode = true }

-- A mini (its first 16x16 frame) in `colors`, its ground clear.
function Screen:drawMini(path, colors, x, y)
  local image = self:image(path)
  if not image then return end
  local G = love.graphics
  local iw, ih = image:getDimensions()
  self.miniQuad = self.miniQuad or G.newQuad(0, 0, 16, 16, iw, ih)
  self.miniQuad:setViewport(0, 0, 16, 16, iw, ih)
  G.setColor(1, 1, 1, 1)
  local keyed = self:keyedImage(path, image)
  paint(colors, function() G.draw(keyed, self.miniQuad, x, y) end)
end

-- The mode menu over the list (restyle decision 9): a card box at the
-- right with the modes, the row's description in the text box card.
Pokedex.MODE_LABELS = { "Johto", "National", "Unown", "Cancel" }
Pokedex.MODE_BOX = { x0 = 9, y0 = 1, x1 = 19 }

function Screen:drawModeMenu()
  local Chrome = require("src.ui.gen2.Chrome")
  local b = Pokedex.MODE_BOX
  local rows = {}
  for row = 0, #Mode.ROWS - 1 do
    if row ~= Mode.UNOWN or self.unownDex then rows[#rows + 1] = row end
  end
  Chrome.box(b.x0, b.y0, b.x1 - b.x0 + 1, #rows * 2 + 1)
  for i, row in ipairs(rows) do
    local y = b.y0 + i * 2 - 1
    if row == (self.modeRow or 0) then Chrome.cursor(b.x0 + 1, y) end
    Chrome.print(Pokedex.MODE_LABELS[row + 1], b.x0 + 2, y)
  end
  local strings = (self.ctx.ui or {}).strings or {}
  local text = (strings.modeDescriptions or {})[(self.modeRow or 0) + 1]
  Chrome.box(0, 12, 20, 6)
  local i = 0
  for line in tostring(text or ""):gmatch("[^\n]+") do
    i = i + 1
    if i <= 2 then Chrome.print(line, 1, 12 + i * 2) end
  end
end

function Screen:drawList()
  local G = love.graphics
  self.view = Pokedex.mainView(self.ctx, self)
  local MonCard = require(RUNTIME .. "ui.MonCard")
  MonCard.draw(ListView.list(self.view, self:typeColours()), self:drawCalls())
  if self.page == "mode" then self:drawModeMenu() end
  self.dirty = false
  G.setColor(1, 1, 1, 1)
end

-- Pokedex_QuestionMarkPal.
function Screen:questionColors()
  local q = ((self.ctx.ui or {}).pals or {}).questionMark or {}
  return { WHITE, q[1] or WHITE, q[2] or BLACK, BLACK }
end

-- The battle UI's type colours (the pills), read once.
function Screen:typeColours()
  if self.battleUi == nil then
    local ok, value = pcall(self.ctx.cache.data, self.ctx.cache, "battle_ui")
    self.battleUi = ok and value or false
  end
  return (self.battleUi or {}).types or {}
end

-- A footprint (16x16, ink on white) at (x, y).
function Screen:drawFootprint(path, x, y)
  local image = self:image(path)
  if not image then return end
  local G = love.graphics
  local keyed = self:keyedImage(path, image)
  G.setColor(BLACK[1] / 255, BLACK[2] / 255, BLACK[3] / 255, 1)
  G.draw(keyed, x, y)
end

-- An entry tab (pokedex/EntryView.lua), in place of the tile layouts.
function Screen:drawEntry(mon)
  local G = love.graphics
  if self.dirty or not self.view or self.view.page ~= self.page then
    self.view = Pokedex.entryView(self.ctx, self, mon)
    self.entryList = EntryView.list(self.view, self:typeColours())
    self.dirty = false
  end
  local MonCard = require(RUNTIME .. "ui.MonCard")
  MonCard.draw(self.entryList, self:drawCalls())
  G.setColor(1, 1, 1, 1)
end

-- An image's ink (its dark pixels) in `colour`, the rest clear: the
-- search's shape, the Unown font.
function Screen:inkImage(path)
  self.inked = self.inked or {}
  local hit = self.inked[path]
  if hit ~= nil then return hit or nil end
  local ok, data = pcall(love.image.newImageData, self.ctx.cache:assetPath(path))
  if not ok then self.inked[path] = false return nil end
  data:mapPixel(function(_, _, r, _, _, a)
    if a < 0.5 or r > 0.5 then return 1, 1, 1, 0 end
    return 1, 1, 1, 1
  end)
  local image = love.graphics.newImage(data)
  image:setFilter("nearest", "nearest")
  self.inked[path] = image
  return image
end

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

-- The search's Slowpoke (PokedexSlowpokeLZ: five 24x24 frames side by
-- side) in OBJ 0's colours.
function Screen:drawSlowpoke(frame, x, y)
  local path = (self.ctx.graphics.PokedexSlowpokeLZ or {}).image
  local image = path and self:image(path)
  if not image then return end
  local G = love.graphics
  local iw, ih = image:getDimensions()
  self.slowQuad = self.slowQuad or G.newQuad(0, 0, 24, 24, iw, ih)
  self.slowQuad:setViewport(frame * 24, 0, 24, 24, iw, ih)
  local ob = (((self.ctx.ui or {}).pals or {}).ob or {})[0]
  G.setColor(1, 1, 1, 1)
  local keyed = self:keyedImage(path, image)
  paint(ob or { WHITE, WHITE, BLACK, BLACK }, function() G.draw(keyed, self.slowQuad, x, y) end)
end

-- A letter of the Unown font (FontUnown, 16 to a row) in `colour`.
function Screen:drawUnownGlyph(index, x, y, colour)
  local path = (self.ctx.graphics.FontUnown or {}).image
  local image = path and self:inkImage(path)
  if not image then return end
  local G = love.graphics
  local iw, ih = image:getDimensions()
  self.unownQuad = self.unownQuad or G.newQuad(0, 0, 8, 8, iw, ih)
  self.unownQuad:setViewport(index % 16 * 8, math.floor(index / 16) * 8, 8, 8, iw, ih)
  setColour(colour or BLACK)
  G.draw(image, self.unownQuad, x, y)
end

-- The draw calls the views leave to the screen.
function Screen:drawCalls()
  if self.calls then return self.calls end
  self.calls = {
    mini = function(d) self:drawMini(d.path, d.colors, d.x, d.y) end,
    pic = function(d) self:drawPic({ x = d.x, y = d.y, species = d.species, form = d.form, colors = d.colors }) end,
    question = function(d) self:drawPic({ kind = "question", x = d.x, y = d.y, colors = self:questionColors() }) end,
    footprint = function(d) self:drawFootprint(d.path, d.x, d.y) end,
    shape = function(d)
      local image = self:inkImage(d.path)
      if image then setColour(d.ink or BLACK) love.graphics.draw(image, d.x, d.y) end
    end,
    slowpoke = function(d) self:drawSlowpoke(d.frame, d.x, d.y) end,
    unown = function(d) self:drawUnownGlyph(d.index, d.x, d.y, d.colour) end,
  }
  return self.calls
end

-- The Area tab: the map and its nests on the tile compositor, the frame
-- (AreaView) over it.
function Screen:drawArea(mon)
  local G = love.graphics
  if self.dirty or not self.view or self.view.page ~= "area" then
    self.gbc:reset()
    self.view = Pokedex.areaView(self.ctx, self, mon)
    Area.layout(self.view, self.gbc, Pokedex)
    local g = self.ctx.graphics
    self:source("dex", (g.PokedexTileLZ or {}).image, 16)
    self:source("oam", (g.PokedexObjLZ or {}).image, 16)
    self:source("extras", (g.BattleExtrasGFX or {}).image, 16)
    self:source("font", self.ctx.font.image, self.ctx.font.glyphsPerRow or 16)
    self.gbc:refresh(19, 1, 21)
    self.areaList = AreaView.list(self.view)
    self.dirty = false
  end
  G.setColor(1, 1, 1, 1)
  self.gbc:render(function() end)
  local MonCard = require(RUNTIME .. "ui.MonCard")
  MonCard.draw(self.areaList, self:drawCalls())
  G.setColor(1, 1, 1, 1)
end

function Screen:drawPanel()
  local G = love.graphics
  if Pokedex.LIST_PAGES[self.page] then return self:drawList() end
  local MonCard = require(RUNTIME .. "ui.MonCard")
  if self.page == "search" then
    self.view = Pokedex.searchView(self.ctx, self)
    MonCard.draw(SearchView.list(self.view, self:typeColours()), self:drawCalls())
  elseif self.page == "unown" then
    self.view = Pokedex.unownView(self.ctx, self)
    MonCard.draw(ListView.unown(self.view), self:drawCalls())
  else
    local mon = Pokedex.entryMon(self)
    if mon and self.page == "area" then return self:drawArea(mon) end
    if mon and EntryView.PAGES[self.page] then return self:drawEntry(mon) end
  end
  self.dirty = false
  G.setColor(1, 1, 1, 1)
end

function Screen:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function Screen:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

Pokedex.Screen = Screen

-- Registers the screen over the engine's Gen2PokedexMenu (the start menu's
-- POKEDEX row and the new entry after a catch both push that id).
function Pokedex.apply(mod, cache, Log)
  local ctx = Pokedex.context(cache)
  if not ctx.ui then
    if Log then Log.say("pokedex stays the engine's: no pokedex_ui in the cache") end
    return false
  end
  require(RUNTIME .. "DexForms").apply(mod, Log)
  mod.content.screens:register("Gen2PokedexMenu", {
    new = function(game, opts) return Pokedex.new(ctx, game, opts) end,
  })
  if Log then Log.say("pokedex: Polished's (the list)") end
  return true
end

return Pokedex
