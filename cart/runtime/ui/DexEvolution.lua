-- The Pokedex's evolution page.
--
-- Not Polished's: the cart's Evolution page (ui/Pokedex.lua, between Moves
-- and Area; phase 20, then the Pokedex plan's PR 3): the species' whole
-- evolution line as the cart evolves it, and how many times the player has
-- met the species in the wild (MetCounter.lua).  The lines, one stage a
-- row:
--   " CHARMANDER"       the base form (▶ in column 1 marks the entry's
--   " →CHARMELEON"      species wherever it is)
--   "  Lv. 16"          the condition, under the target, always at column 3
--   "  →CHARIZARD"      (wrapped at 18) and one more column a stage for →
--   "  Lv. 36"
-- A branch (Eevee) lists every target under its stage.  Several rows into
-- one target (Leafeon by the Leaf Stone or at Ilex Forest) are one
-- condition joined by "or".  A variant form is its own line, its name
-- followed by the form's initial as the DexNav writes it ("MEOWTH G"): the
-- base species' plain line first, then each of its variant forms that
-- evolves.
--
-- The conditions follow the cart's rules, not the ROM's text: a Linking
-- Cord row is "Lv. 37" (Evolutions.CORD_LEVEL), a trade-item row is "use
-- METAL COAT" like a stone (Evolutions.TRADE_ITEMS), and the rest read the
-- row: "friendship, morn/day", "hold RAZOR FANG, lv up, night", "at ILEX
-- FOREST", "knows ROLLOUT", "with REMORAID in party", "Lv. 20, Atk>Def",
-- "3 crits in a battle".  A stage the player has not seen is "???" (gpicart,
-- 2026-11-10); its condition is still shown.  Without the Evo Chip
-- (InfoUnlocks.lua) every condition is "???".
--
-- The rows are the cache's (pokemon.lua): the engine's species rows drop
-- the landmark, the move, the partner and the target's form, which the page
-- needs, so the line is built from the cache once, at the first draw.
--
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.DexEvolution"):gsub("ui%.DexEvolution$", "")

local DexEvolution = {}

DexEvolution.WIDTH = 18     -- columns 1..18 of the frame's interior
DexEvolution.ROWS = 13      -- rows 2..14; row 15 is the counter
DexEvolution.FIRST_ROW = 2
DexEvolution.COND_INDENT = 2 -- the conditions start at column 3, whatever the stage
DexEvolution.MET_ROW = 15
DexEvolution.TITLE = "EVOLVE"
DexEvolution.NONE = "Does not evolve."

DexEvolution.state = {
  pokemon = nil,     -- the cache's pokemon table
  landmarks = {},    -- landmark id -> its name as the map shows it
  graph = nil,       -- built once (DexEvolution.build)
}

local function Evolutions() return require(ROOT .. "Evolutions") end

-- ------------------------------------------------------------ the graph
--
-- A node is a species and a form: "MEOWTH" for the plain form,
-- "MEOWTH/GALARIAN_FORM" for a variant.  ctx: { formName(species, number)
-- -> a variant's name or nil, isVariant(species, name), known(species) }.

function DexEvolution.key(species, form)
  if form then return species .. "/" .. form end
  return species
end

function DexEvolution.split(key)
  local species, form = key:match("^([^/]+)/(.+)$")
  if species then return species, form end
  return key, nil
end

-- The target form of a row: an explicit regional number names it; else a
-- variant source carries its form to a target that has it.
local function targetForm(row, sourceForm, ctx)
  local n = tonumber(row.form) or 0
  if n >= 2 then
    local name = ctx.formName and ctx.formName(row.into, n)
    if name and (not ctx.isVariant or ctx.isVariant(row.into, name)) then return name end
    return nil
  end
  if sourceForm and ctx.isVariant and ctx.isVariant(row.into, sourceForm) then return sourceForm end
  return nil
end

-- Every node's edges, grouped by target in the rows' order, and every
-- node's predecessor.  Returns { edges = key -> { { to, rows } },
-- prev = key -> key, forms = species -> { variant names with edges } }.
function DexEvolution.build(pokemon, ctx)
  ctx = ctx or {}
  local graph = { edges = {}, prev = {}, forms = {} }
  local function add(fromKey, sourceForm, rows)
    local list, byTarget = {}, {}
    for _, row in ipairs(rows or {}) do
      if type(row) == "table" and row.into and row.method and (not ctx.known or ctx.known(row.into)) then
        local to = DexEvolution.key(row.into, targetForm(row, sourceForm, ctx))
        local edge = byTarget[to]
        if not edge then
          edge = { to = to, rows = {} }
          byTarget[to] = edge
          list[#list + 1] = edge
        end
        edge.rows[#edge.rows + 1] = row
        if to ~= fromKey and graph.prev[to] == nil then graph.prev[to] = fromKey end
      end
    end
    if #list > 0 then graph.edges[fromKey] = list end
    return #list > 0
  end
  local species = {}
  for id, def in pairs(pokemon or {}) do
    if type(def) == "table" then species[#species + 1] = id end
  end
  table.sort(species) -- the first predecessor found is stable
  for _, id in ipairs(species) do
    local def = pokemon[id]
    add(id, nil, def.evolutions)
    local names = {}
    for name in pairs(type(def.forms) == "table" and def.forms or {}) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      local rec = def.forms[name]
      if type(rec) == "table" and (not ctx.isVariant or ctx.isVariant(id, name))
          and add(DexEvolution.key(id, name), name, rec.evolutions) then
        graph.forms[id] = graph.forms[id] or {}
        table.insert(graph.forms[id], name)
      end
    end
  end
  return graph
end

-- The base species of a species' line (walking the predecessors back).
function DexEvolution.base(graph, species)
  local key, seen = species, {}
  while graph.prev[key] and not seen[key] do
    seen[key] = true
    key = graph.prev[key]
  end
  return (DexEvolution.split(key))
end

-- ------------------------------------------------------------ the texts

local PERIODS = { TR_MORNDAY = "morn/day", TR_EVENITE = "night", MORNDAY = "morn/day", NITE = "night" }
local COMPARISONS = { ATK_GT_DEF = "Atk>Def", ATK_LT_DEF = "Atk<Def", ATK_EQ_DEF = "Atk=Def" }

local function pretty(id)
  return (tostring(id or "?"):gsub("__", ". "):gsub("_", " "))
end

-- One row's condition.  names: { item(id), move(id), mon(id),
-- landmark(id) }, each returning the name as the game prints it.
function DexEvolution.condition(row, names)
  names = names or {}
  local item = names.item or pretty
  local move = names.move or pretty
  local mon = names.mon or pretty
  local landmark = names.landmark or pretty
  local period = PERIODS[row.time]
  local function withPeriod(s) return period and (s .. ", " .. period) or s end
  local m = row.method
  if m == "EVOLVE_LEVEL" then return withPeriod("Lv. " .. tostring(row.level or "?")) end
  if m == "EVOLVE_ITEM" then return "use " .. item(row.item) end
  if m == "EVOLVE_TRADE" then
    if row.item == nil or row.item == Evolutions().LINKING_CORD then
      return "Lv. " .. tostring(Evolutions().CORD_LEVEL)
    end
    return "use " .. item(row.item)
  end
  if m == "EVOLVE_HAPPINESS" then return withPeriod("friendship") end
  if m == "EVOLVE_HOLDING" then return withPeriod("hold " .. item(row.item) .. ", lv up") end
  if m == "EVOLVE_LOCATION" then return "at " .. landmark(row.landmark) end
  if m == "EVOLVE_MOVE" then return "knows " .. move(row.move) end
  if m == "EVOLVE_PARTY" then return "with " .. mon(row.party) .. " in party" end
  if m == "EVOLVE_STAT" then
    return ("Lv. %s, %s"):format(tostring(row.level or "?"), COMPARISONS[row.comparison] or "Atk?Def")
  end
  if m == "EVOLVE_CRIT" then return "3 crits in a battle" end
  return pretty(m):gsub("^EVOLVE ", ""):lower()
end

-- Words wrapped to `width`, each line prefixed with `indent` spaces.
function DexEvolution.wrap(text, indent, width)
  local pad = (" "):rep(indent)
  local room = math.max(1, width - indent)
  local out, line = {}, ""
  for word in tostring(text):gmatch("%S+") do
    if line == "" then
      line = word
    elseif #line + 1 + #word <= room then
      line = line .. " " .. word
    else
      out[#out + 1] = pad .. line
      line = word
    end
    while #line > room do
      out[#out + 1] = pad .. line:sub(1, room)
      line = line:sub(room + 1)
    end
  end
  if line ~= "" then out[#out + 1] = pad .. line end
  return out
end

-- ------------------------------------------------------------ the lines

-- The page's lines for `species`: { text, mark } in order, each text at
-- most WIDTH long; `mark` is true on a line of the entry's species (the ▶
-- in column 1, drawn by the page).  names as in condition, plus
-- label(species, form) for a node's name.
function DexEvolution.lines(graph, species, names)
  names = names or {}
  local label = names.label or function(s, form)
    if form then return pretty(s) .. " " .. form:sub(1, 1) end
    return pretty(s)
  end
  local out = {}
  local base = DexEvolution.base(graph, species)
  local function walk(key, depth, seen)
    for _, edge in ipairs(graph.edges[key] or {}) do
      if not seen[edge.to] then
        seen[edge.to] = true
        local s, form = DexEvolution.split(edge.to)
        local indent = depth - 1
        out[#out + 1] = { text = (" "):rep(indent + 1) .. "→" .. label(s, form), mark = s == species }
        local parts = {}
        for _, row in ipairs(edge.rows) do
          local text = DexEvolution.condition(row, names)
          local dup = false
          for _, p in ipairs(parts) do if p == text then dup = true end end
          if not dup then parts[#parts + 1] = text end
        end
        local text = names.hidden and DexEvolution.HIDDEN or table.concat(parts, " or ")
        for _, line in ipairs(DexEvolution.wrap(text, DexEvolution.COND_INDENT, DexEvolution.WIDTH)) do
          out[#out + 1] = { text = line }
        end
        walk(edge.to, depth + 1, seen)
      end
    end
  end
  local roots = { DexEvolution.key(base) }
  for _, form in ipairs(graph.forms[base] or {}) do roots[#roots + 1] = DexEvolution.key(base, form) end
  local any = false
  for i, key in ipairs(roots) do
    if i == 1 or graph.edges[key] then
      if i > 1 then out[#out + 1] = { text = "" } end
      local s, form = DexEvolution.split(key)
      out[#out + 1] = { text = " " .. label(s, form), mark = s == species }
      if graph.edges[key] then any = true end
      walk(key, 1, { [key] = true })
    end
  end
  if not any then out[#out + 1] = { text = " " .. DexEvolution.NONE } end
  return out
end

-- A straight line for the Bio tab (docs/dev/pokedex-restyle-plan.md,
-- decision 1): the stages from the base, each { species, form, rows (the
-- rows into it, nil for the base) }, or nil when the line branches, has a
-- variant form's own line, or is longer than `most` stages.
function DexEvolution.stages(graph, species, most)
  local base = DexEvolution.base(graph, species)
  if graph.forms[base] and #graph.forms[base] > 0 then return nil end
  local out = { { species = base } }
  local key, seen = DexEvolution.key(base), { [DexEvolution.key(base)] = true }
  while graph.edges[key] do
    local edges = graph.edges[key]
    if #edges > 1 then return nil end
    local edge = edges[1]
    if seen[edge.to] then break end
    seen[edge.to] = true
    local s, form = DexEvolution.split(edge.to)
    out[#out + 1] = { species = s, form = form, rows = edge.rows }
    if #out > (most or 3) then return nil end
    key = edge.to
  end
  return out
end

-- What a condition reads without the Evo Chip (InfoUnlocks.lua,
-- docs/dev/info-unlocks-plan.md, decision 7).
DexEvolution.HIDDEN = "???"

-- The condition of a stage's rows joined by "or" (the page's wording);
-- "???" with names.hidden.
function DexEvolution.conditionOf(rows, names)
  if names and names.hidden then return DexEvolution.HIDDEN end
  local parts = {}
  for _, row in ipairs(rows or {}) do
    local text = DexEvolution.condition(row, names)
    local dup = false
    for _, p in ipairs(parts) do if p == text then dup = true end end
    if not dup then parts[#parts + 1] = text end
  end
  return table.concat(parts, " or ")
end

-- The counter's row.
function DexEvolution.metLine(count)
  return "Met: " .. tostring(math.floor(tonumber(count) or 0))
end

function DexEvolution.clampScroll(scroll, count)
  local most = math.max(0, count - DexEvolution.ROWS)
  return math.max(0, math.min(scroll or 0, most))
end

-- ------------------------------------------------------------ the game

local function graphOf()
  local st = DexEvolution.state
  if st.graph then return st.graph end
  local Forms = require(ROOT .. "Forms")
  local game = st.game
  local pokemon = game and game.data and game.data.pokemon
  st.graph = DexEvolution.build(st.pokemon or {}, {
    formName = Forms.nameOf,
    isVariant = Forms.isVariant,
    known = function(id) return pokemon == nil or pokemon[id] ~= nil end,
  })
  return st.graph
end

-- A stage's name for a species the player has not seen.
DexEvolution.UNSEEN = "???"

-- Has the player seen `species` (the engine's Pokedex flags)?  With no
-- save to read, everything counts as seen.
function DexEvolution.isSeen(save, species)
  local seen = type(save) == "table" and type(save.pokedex) == "table" and save.pokedex.seen
  if type(seen) ~= "table" then return true end
  return seen[species] == true
end

local function namesFor(menu)
  local data = menu.game and menu.game.data or {}
  local Items = require(ROOT .. "Items")
  local DexNav = require(ROOT .. "DexNav")
  -- Polished prints names in mixed case ("Eevee", "Thunderstone").
  local function named(s) return s and tostring(s) or nil end
  local save = menu.save or (menu.game and menu.game.save)
  return {
    -- The conditions need the Evo Chip (or INFO All).
    hidden = not require(ROOT .. "InfoUnlocks").has(save, "EVO_CHIP"),
    item = function(id)
      local def = data.items and data.items[Items.engineId(id)]
      return named(def and def.name) or pretty(id)
    end,
    move = function(id)
      local def = data.moves and data.moves[id]
      return named(def and def.name) or pretty(id)
    end,
    mon = function(id) return menu:monName(id) end,
    landmark = function(id) return named(DexEvolution.state.landmarks[id]) or pretty(id) end,
    label = function(s, form)
      local current = menu:current()
      if not (current and current.species == s) and not DexEvolution.isSeen(menu.save, s) then
        return DexEvolution.UNSEEN
      end
      local name = menu:monName(s)
      local initial = form and DexNav.formInitial(s, form)
      if initial then name = name .. " " .. initial end
      return name
    end,
  }
end

function DexEvolution.linesFor(menu)
  local row = menu:current()
  if not row then return {} end
  DexEvolution.state.game = menu.game
  return DexEvolution.lines(graphOf(), row.species, namesFor(menu))
end

-- The stages of the entry's line with their names and conditions: each {
-- species, form, label, seen, condition }; nil when the line is not a
-- straight one (DexEvolution.stages).
function DexEvolution.stagesFor(menu, most)
  local row = menu:current()
  if not row then return nil end
  DexEvolution.state.game = menu.game
  local stages = DexEvolution.stages(graphOf(), row.species, most)
  if not stages then return nil end
  local names = namesFor(menu)
  for _, st in ipairs(stages) do
    st.label = names.label(st.species, st.form)
    st.seen = st.label ~= DexEvolution.UNSEEN
    st.current = st.species == row.species
    if st.rows then st.condition = DexEvolution.conditionOf(st.rows, names) end
  end
  return stages
end

function DexEvolution.apply(cache, Log)
  local st = DexEvolution.state
  local okP, pokemon = pcall(cache.data, cache, "pokemon")
  st.pokemon = okP and pokemon or {}
  local okL, landmarks = pcall(cache.data, cache, "landmarks")
  for id, rec in pairs(okL and landmarks and landmarks.landmarks or {}) do
    if type(rec) == "table" and rec.name then st.landmarks[id] = rec.name end
  end
  st.graph = nil
  if Log then Log.say("pokedex: the evolution lines for the Evolution page") end
end

return DexEvolution
