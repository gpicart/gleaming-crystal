-- The party in the debug menu (docs/dev/debug-menu-plan.md, decision 6).
--
-- The root's row "Party" opens the party's page: a row a Pokemon, "Add a
-- Pokemon" and "Copy a trainer's team".  A Pokemon's page edits it:
--
--   Species     every species of the cart and every form (a variant's own
--               types, stats and moves; a cosmetic one its look); the
--               level, DVs, EVs, nature, ability slot, shiny and item stay,
--               the moves become the new species' level-up moves
--   Level       1 to 100; the stats and the experience follow, the moves
--               stay (the moves' page has "Level-up moves" to reset them);
--               the level cap is not applied
--   Moves       four slots: a slot picks from the species' whole pool
--               (level-up, TM/HM, egg and tutor moves; the "All" tab any
--               move), "Remove" empties it and the ones under move up, so
--               the list never has a hole
--   Held item   any item ("Held" tab: the ones with a held effect)
--   Ability     the species' (or form's) three; the third is the hidden one
--   Nature      the 25, with what each raises and lowers
--   Shiny, Gender, Happiness
--   EVs         the EV editor of the game (ui/EVEditor.lua), free
--   DVs         the six, 0 to 15 each, and "All 15"
--   Summary     the game's summary of the Pokemon
--   First / Remove   to the front of the party / out of it (not the last)
--
-- "Copy a trainer's team": a trainer class (the bosses first), then one of
-- its battles; the party becomes that battle's team as the game builds it
-- for a battle now (Battle.new, so the difficulty, the level scaling and
-- the boss sets apply), healed, with the player as its trainer.
--
-- Every change marks the save DEBUG first (Debug.protect), and the
-- Pokedex counts every species that joins the party as caught.
local MODULE = ...
local BASE = (MODULE or "cart.debug.PartyEdit"):gsub("debug%.PartyEdit$", "")
local DebugList = require(BASE .. "debug.DebugList")
local DebugNumber = require(BASE .. "debug.DebugNumber")

local PartyEdit = {}

PartyEdit.ORDER = 20
PartyEdit.MAX_PARTY = 6
PartyEdit.MAX_MOVES = 4
PartyEdit.MAX_DV = 15
PartyEdit.MAX_HAPPINESS = 255
PartyEdit.NEW_LEVEL = 5
PartyEdit.DV_ORDER = { "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }
PartyEdit.STAT_SHORT = { hp = "HP", attack = "Atk", defense = "Def", speed = "Spe",
  specialAttack = "SpA", specialDefense = "SpD" }
PartyEdit.DV_LABEL = { hp = "HP", attack = "Attack", defense = "Defense", speed = "Speed",
  specialAttack = "Sp. Atk", specialDefense = "Sp. Def" }
-- Fields a battle puts on a trainer's mon that a party mon does not carry.
PartyEdit.BATTLE_FIELDS = { "volatile", "cartRow", "status", "sleepTurns", "toxicCounter" }

local function rt(name) return require(BASE .. "runtime." .. name) end
local function Mon() return require("src.battle.gen2.Mon") end

-- ------------------------------------------------------------ names

local function cap(word)
  return word:sub(1, 1):upper() .. word:sub(2):lower()
end

-- "ALOLAN_FORM" -> "Alolan", "GYARADOS_RED_FORM" -> "Red",
-- "ARBOK_KANTO_FORM" -> "Kanto".
function PartyEdit.formLabel(species, form)
  if not form then return nil end
  local s = tostring(form):gsub("_FORM$", "")
  if species and s:sub(1, #species + 1) == species .. "_" then s = s:sub(#species + 2) end
  local words = {}
  for w in s:gmatch("[^_]+") do words[#words + 1] = cap(w) end
  return table.concat(words, " ")
end

function PartyEdit.speciesName(data, species, form)
  local def = data and data.pokemon and data.pokemon[species]
  local name = def and def.name or tostring(species)
  local f = PartyEdit.formLabel(species, form)
  return f and (name .. " " .. f) or name
end

function PartyEdit.moveName(data, id)
  local def = data and data.moves and data.moves[id]
  return def and def.name or tostring(id)
end

-- A move's type and power for its row: "Water 90", "Psychic -".
function PartyEdit.moveInfo(m)
  local t = m and m.type and cap((tostring(m.type):gsub("_TYPE$", ""))) or ""
  local power = m and tonumber(m.power) or 0
  return t .. " " .. (power > 0 and tostring(power) or "-")
end

function PartyEdit.itemName(data, id)
  if not id then return "None" end
  local def = data and data.items and data.items[id]
  return def and def.name or tostring(id)
end

-- "ADAMANT" -> "Adamant", and "+Atk -SpA" (nil for a neutral one).
function PartyEdit.natureText(nature)
  local Stats = rt("battle.Stats")
  local up, down = Stats.natureStats(nature)
  local effect = up and ("+" .. PartyEdit.STAT_SHORT[up] .. " -" .. PartyEdit.STAT_SHORT[down]) or nil
  return cap(tostring(nature or "?")), effect
end

function PartyEdit.abilityName(id)
  if not id then return "?" end
  local ok, A = pcall(rt, "battle.Abilities")
  local names = ok and A.state and A.state.names or {}
  return names[id] or PartyEdit.formLabel(nil, id .. "_FORM")
end

-- ------------------------------------------------------------ lists

-- Every species and form, in the Pokedex's order: { species, form, name,
-- dex }.  `forms` answers a species' form records (Forms.state.records).
function PartyEdit.speciesRows(pokemon, forms)
  local out = {}
  for species, def in pairs(pokemon or {}) do
    if type(def) == "table" and def.baseStats and (def.dex or def.index) then
      local dex = tonumber(def.dex) or tonumber(def.index) or 9999
      out[#out + 1] = { species = species, dex = dex, name = def.name or species }
      local names = {}
      for form in pairs((forms and forms[species]) or {}) do names[#names + 1] = form end
      table.sort(names)
      for _, form in ipairs(names) do
        out[#out + 1] = { species = species, form = form, dex = dex,
          name = (def.name or species) .. " " .. PartyEdit.formLabel(species, form) }
      end
    end
  end
  table.sort(out, function(a, b)
    if a.dex ~= b.dex then return a.dex < b.dex end
    if (a.form ~= nil) ~= (b.form ~= nil) then return a.form == nil end
    return a.name < b.name
  end)
  return out
end

-- The species' (or form's) record: Forms.def for a form.
function PartyEdit.defOf(data, species, form)
  local def = data and data.pokemon and data.pokemon[species]
  if form then
    local ok, Forms = pcall(rt, "Forms")
    local fdef = ok and Forms.def(data, species, form)
    if fdef then return fdef end
  end
  return def
end

-- The moves a species can learn: level-up, TM/HM, egg and tutor, each
-- once, by name.  `moves` is data.moves (a move it does not have is left
-- out).
function PartyEdit.movePool(def, moves)
  local seen, out = {}, {}
  local function add(id)
    if type(id) == "string" and not seen[id] and (not moves or moves[id]) then
      seen[id] = true
      out[#out + 1] = id
    end
  end
  for _, e in ipairs((def and def.levelMoves) or {}) do add(type(e) == "table" and e.move or e) end
  for _, key in ipairs({ "tmhm", "eggMoves", "tutorMoves" }) do
    for _, id in ipairs((def and def[key]) or {}) do add(id) end
  end
  local function name(id) return moves and moves[id] and moves[id].name or id end
  table.sort(out, function(a, b) return name(a) < name(b) end)
  return out
end

-- Every move, by name.
function PartyEdit.allMoves(moves)
  local out = {}
  for id, def in pairs(moves or {}) do
    if type(def) == "table" and def.name and id ~= "NO_MOVE" and id ~= "STRUGGLE" then out[#out + 1] = id end
  end
  table.sort(out, function(a, b) return moves[a].name < moves[b].name end)
  return out
end

-- The items worth holding: Polished's own (not the engine's leftover
-- slots), by name; `held` only the ones with a held effect.
function PartyEdit.itemRows(items, held)
  local out = {}
  for id, def in pairs(items or {}) do
    if type(def) == "table" and def.polishedId and def.name and def.name ~= "?" then
      if not held or (def.heldEffect and def.heldEffect ~= "HELD_NONE") then out[#out + 1] = id end
    end
  end
  table.sort(out, function(a, b) return items[a].name < items[b].name end)
  return out
end

-- ------------------------------------------------------------ the edits (pure but for the engine's Mon)

-- Puts `id` in slot `slot` (a new slot past the last is added at the
-- end); nil removes the slot and the ones under it move up.  A move the
-- mon knows in another slot is refused.  Answers whether it changed.
function PartyEdit.setMove(mon, slot, id, moves)
  mon.moves = mon.moves or {}
  local list = mon.moves
  if id == nil then
    if #list <= 1 or not list[slot] then return false end
    table.remove(list, slot)
    return true
  end
  for i, m in ipairs(list) do
    if i ~= slot and m.id == id then return false, "already known" end
  end
  local pp = moves and moves[id] and moves[id].pp or 0
  local entry = { id = id, pp = pp, maxPp = pp }
  if slot > #list then
    if #list >= PartyEdit.MAX_MOVES then return false end
    list[#list + 1] = entry
  else
    list[slot] = entry
  end
  return true
end

-- The stats again after an edit, the HP full; the name, types, gender and
-- shiny from the species (Mon.syncIdentity), and a form's types.
function PartyEdit.restat(mon, data)
  Mon().syncIdentity(mon, data)
  local form = mon.form or (mon.dvs and mon.dvs.form)
  if form then
    local def = PartyEdit.defOf(data, mon.species, form)
    if def and def.types then mon.types = def.types end
  end
  local Identity = rt("battle.Identity")
  mon.hp = nil
  Identity.restat(mon, data)
  mon.hp = mon.maxHp
  return mon
end

function PartyEdit.setLevel(mon, data, level)
  local M = Mon()
  level = math.max(1, math.min(M.MAX_LEVEL or 100, math.floor(level)))
  local def = data.pokemon[mon.species]
  mon.level = level
  mon.experience = M.experienceForLevel(M.growthFor(data, def and def.growthRate), level)
  PartyEdit.restat(mon, data)
  return mon
end

-- The level-up moves at the mon's level (its form's).
function PartyEdit.levelMoves(mon, data)
  local def = PartyEdit.defOf(data, mon.species, mon.form or (mon.dvs and mon.dvs.form))
  mon.moves = Mon().movesAtLevel(def, mon.level or 1, data.moves)
  return mon
end

local function copy(t)
  local out = {}
  for k, v in pairs(t or {}) do out[k] = v end
  return out
end

-- Another species or form, built by the engine's Mon.new from the mon's
-- own DVs, nature, ability slot, shiny, EVs, level, item and happiness;
-- the trainer and catch data stay; the nickname goes.
function PartyEdit.setSpecies(mon, data, species, form)
  local dvs = copy(mon.dvs)
  dvs.form = form
  local fresh = Mon().new(data, species, mon.level or 5, {
    dvs = dvs, statExp = copy(mon.statExp), item = mon.item, happiness = mon.happiness,
    shiny = dvs.shiny or nil,
  })
  if not fresh then return false end
  for _, key in ipairs({ "species", "name", "experience", "dvs", "statExp", "stats", "hp", "maxHp", "types",
    "moves", "gender", "shiny", "unownLetter" }) do
    mon[key] = fresh[key]
  end
  mon.nickname = nil
  rt("Forms").set(mon, form)
  PartyEdit.restat(mon, data)
  return true
end

-- A new mon for the party, the player's.
function PartyEdit.newMon(data, save, species, form, level)
  local opts = {}
  local Forms = rt("Forms")
  if form then Forms.pend(species, form) end
  local mon = Mon().new(data, species, level or PartyEdit.NEW_LEVEL, opts)
  if form then Forms.pend(nil) end
  if not mon then return nil end
  Mon().stampOT(save, mon)
  return mon
end

-- The Pokedex: caught (and seen).
function PartyEdit.markDex(save, species)
  if type(save) ~= "table" or not species then return end
  save.pokedex = save.pokedex or {}
  save.pokedex.caught = save.pokedex.caught or {}
  save.pokedex.seen = save.pokedex.seen or {}
  save.pokedex.caught[species] = true
  save.pokedex.seen[species] = true
end

-- A trainer's mon as a party mon: a deep copy without what the battle put
-- on it, healed, the player's.
local function deepCopy(v, seen)
  if type(v) ~= "table" then return v end
  seen = seen or {}
  if seen[v] then return seen[v] end
  local out = {}
  seen[v] = out
  for k, x in pairs(v) do out[k] = deepCopy(x, seen) end
  return setmetatable(out, getmetatable(v))
end

function PartyEdit.asPartyMon(mon, save, data)
  local out = deepCopy(mon)
  for _, key in ipairs(PartyEdit.BATTLE_FIELDS) do out[key] = nil end
  out.hp = out.maxHp or (out.stats and out.stats.hp) or out.hp
  if data then Mon().restoreAllPp(out, data) end
  out.ot, out.otName, out.otId = nil, nil, nil
  if save then Mon().stampOT(save, out) end
  return out
end

-- ------------------------------------------------------------ the trainers

-- The trainer classes, the bosses first, then by name: { classId, class,
-- name, boss, members = { { member, trainer } } }.
function PartyEdit.trainerClasses(classes, isBoss)
  local out = {}
  for classId, class in pairs(classes or {}) do
    if type(class) == "table" and type(class.trainers) == "table" then
      local members = {}
      for member, tr in pairs(class.trainers) do
        if type(tr) == "table" and #(tr.party or {}) > 0 then
          members[#members + 1] = { member = member, trainer = tr }
        end
      end
      if #members > 0 then
        table.sort(members, function(a, b) return (tonumber(a.member) or 0) < (tonumber(b.member) or 0) end)
        local names = {}
        for _, m in ipairs(members) do names[m.trainer.name or "?"] = true end
        local only = next(names)
        local single = only and next(names, only) == nil
        local className = rt("Trainers").displayName(class.name or classId)
        local label = single and only ~= className and (className .. " " .. only) or className
        local boss = isBoss and isBoss(class) and true or false
        out[#out + 1] = { classId = classId, class = class, name = label, boss = boss, members = members }
      end
    end
  end
  table.sort(out, function(a, b)
    if a.boss ~= b.boss then return a.boss end
    if a.name ~= b.name then return a.name < b.name end
    return a.classId < b.classId
  end)
  return out
end

-- The team of a trainer's battle as the game builds it now (the engine's
-- Trainers.party, then Battle.new, where the trainer.party hook puts the
-- cart's DVs, sets, scaling and difficulty on it).  Answers the battle's
-- enemy party, or nil and why.
function PartyEdit.battleTeam(game, class, member)
  local Trainers = require("src.world.gen2.Trainers")
  local Battle = require("src.battle.gen2.Battle")
  local data, save = game.data, game.save
  local ok, record = pcall(Trainers.lookup, data.trainers, class.index, member)
  if not (ok and record) then return nil, "no such trainer" end
  local okP, party = pcall(Trainers.party, data, record)
  if not (okP and type(party) == "table") then return nil, tostring(party) end
  -- The player's party as it is (the level scaling reads it), a copy: the
  -- battle puts its own fields on the mons it is given.
  local mine = {}
  for i, mon in ipairs(save.party or {}) do mine[i] = deepCopy(mon) end
  local okB, b = pcall(Battle.new, { data = data, party = mine, save = save,
    trainer = { class = record.class, classId = record.classId, memberId = record.id, name = record.name,
      party = party, baseMoney = record.baseMoney, items = record.items, attributes = record.attributes } })
  if not (okB and type(b) == "table" and type(b.enemyParty) == "table") then return nil, tostring(b) end
  return b.enemyParty
end

-- The party becomes the trainer's team.  Answers the new party or nil, why.
function PartyEdit.copyTeam(game, class, member)
  local team, why = PartyEdit.battleTeam(game, class, member)
  if not team then return nil, why end
  local party = {}
  for i = 1, math.min(#team, PartyEdit.MAX_PARTY) do
    party[i] = PartyEdit.asPartyMon(team[i], game.save, game.data)
    PartyEdit.markDex(game.save, party[i].species)
  end
  if #party == 0 then return nil, "an empty team" end
  game.save.party = party
  return party
end

-- ------------------------------------------------------------ the pages

PartyEdit.Debug = nil

local function protect(game)
  local Debug = PartyEdit.Debug
  if Debug and Debug.protect then
    local done = Debug.protect(game and game.save)
    if Debug.log and done ~= "marked" then Debug.log("debug: save marked DEBUG (%s)", done) end
  end
end

local function log(fmt, ...)
  local Debug = PartyEdit.Debug
  if Debug and Debug.log then Debug.log(fmt, ...) end
end

local function party(game) return (game.save and game.save.party) or {} end

local function monLabel(data, mon)
  local name = mon.nickname or PartyEdit.speciesName(data, mon.species, mon.form)
  return name
end

local function monValue(mon)
  return "Lv " .. tostring(mon.level or "?") .. (mon.shiny and " *" or "")
end

-- A picker: rows of { label, value, pick }, the cursor on `current`; A
-- picks, the page closes and the page under it reads its rows again.
local function picker(game, parent, opts)
  local list
  list = DebugList.new(game, {
    title = opts.title, tabs = opts.tabs, tab = opts.tab, onTab = opts.onTab,
    hint = opts.hint or "A Pick   B Back",
    rows = function(l)
      local out = {}
      for _, r in ipairs(opts.rows(l)) do
        out[#out + 1] = { label = r.label, value = r.value, colour = r.colour, src = r,
          action = function(me)
            local ok, why = r.pick(me)
            if ok == false then
              me:say(why or "Cannot", DebugList.COL.red)
              return
            end
            me:close()
            if parent then parent:refresh() if why then parent:say(why) end end
          end }
      end
      return out
    end,
  })
  if opts.current then
    for i, r in ipairs(list.rows) do
      if opts.current(r.src, i) then list.index = i break end
    end
    list:refresh()
    list.scroll = DebugList.scrollFor(list.index, math.max(0, list.index - 3), #list.rows, list:view())
  end
  game.stack:push(list)
  return list
end

PartyEdit.state = { moveTab = 1, itemTab = 1 }

function PartyEdit.openSpecies(game, parent, current, onPick, title)
  local data = game.data
  local Forms = rt("Forms")
  local rows = PartyEdit.speciesRows(data.pokemon, Forms.state.records)
  return picker(game, parent, {
    title = title or "Species",
    hint = "A Pick   L/R Page   B Back",
    rows = function()
      local out = {}
      for _, r in ipairs(rows) do
        out[#out + 1] = { label = r.name, value = string.format("%03d", r.dex), species = r.species, form = r.form,
          pick = function() return onPick(r.species, r.form) end }
      end
      return out
    end,
    current = current and function(r) return r.species == current.species and r.form == current.form end,
  })
end

function PartyEdit.openMoveSlot(game, parent, mon, slot)
  local data = game.data
  local def = PartyEdit.defOf(data, mon.species, mon.form)
  local pool = PartyEdit.movePool(def, data.moves)
  local all
  local known = mon.moves[slot] and mon.moves[slot].id
  return picker(game, parent, {
    title = "Move " .. slot,
    tabs = { "Learns", "All" }, tab = PartyEdit.state.moveTab,
    onTab = function(i) PartyEdit.state.moveTab = i end,
    hint = "A Pick   SEL Tab   B Back",
    rows = function(l)
      local out = {}
      if mon.moves[slot] and #mon.moves > 1 then
        out[#out + 1] = { label = "Remove", colour = DebugList.COL.red, pick = function()
          protect(game)
          PartyEdit.setMove(mon, slot, nil, data.moves)
          return true, "Move removed"
        end }
      end
      local ids = pool
      if l.tab == 2 then all = all or PartyEdit.allMoves(data.moves) ids = all end
      for _, id in ipairs(ids) do
        local m = data.moves[id]
        out[#out + 1] = { label = m.name, value = PartyEdit.moveInfo(m),
          id = id, pick = function()
            protect(game)
            local ok, why = PartyEdit.setMove(mon, slot, id, data.moves)
            if not ok then return false, why end
            log("debug: %s learns %s (slot %d)", mon.species, id, slot)
            return true, m.name
          end }
      end
      return out
    end,
    current = known and function(r) return r.id == known end,
  })
end

function PartyEdit.openMoves(game, parent, mon)
  local data = game.data
  local list = DebugList.new(game, {
    title = "Moves",
    rows = function()
      local out = {}
      for i = 1, PartyEdit.MAX_MOVES do
        local m = mon.moves[i]
        if m then
          out[#out + 1] = { label = i .. " " .. PartyEdit.moveName(data, m.id),
            value = tostring(m.pp or 0) .. "/" .. tostring(m.maxPp or 0) .. " PP",
            action = function(l) PartyEdit.openMoveSlot(game, l, mon, i) end }
        elseif i == #mon.moves + 1 then
          out[#out + 1] = { label = i .. " -", value = "Add", dim = true,
            action = function(l) PartyEdit.openMoveSlot(game, l, mon, i) end }
        end
      end
      out[#out + 1] = { label = "Level-up moves", value = "Lv " .. tostring(mon.level),
        action = function(l)
          protect(game)
          PartyEdit.levelMoves(mon, data)
          l:say("The level-up moves")
        end }
      return out
    end,
    onClose = function() if parent then parent:refresh() end end,
  })
  game.stack:push(list)
  return list
end

function PartyEdit.openItem(game, parent, mon)
  local data = game.data
  local lists = {}
  return picker(game, parent, {
    title = "Held item",
    tabs = { "Held", "All" }, tab = PartyEdit.state.itemTab,
    onTab = function(i) PartyEdit.state.itemTab = i end,
    hint = "A Pick   SEL Tab   B Back",
    rows = function(l)
      lists[l.tab] = lists[l.tab] or PartyEdit.itemRows(data.items, l.tab == 1)
      local out = { { label = "None", id = false, pick = function()
        protect(game) mon.item = nil return true, "No item" end } }
      for _, id in ipairs(lists[l.tab]) do
        out[#out + 1] = { label = data.items[id].name, id = id, pick = function()
          protect(game) mon.item = id return true, data.items[id].name end }
      end
      return out
    end,
    current = function(r) return r.id == (mon.item or false) end,
  })
end

function PartyEdit.openAbility(game, parent, mon)
  local data = game.data
  local Identity = rt("battle.Identity")
  local list = Identity.abilitiesOf(mon) or {}
  return picker(game, parent, {
    title = "Ability",
    rows = function()
      local out = {}
      for slot = 1, 3 do
        if list[slot] then
          out[#out + 1] = { label = PartyEdit.abilityName(list[slot]),
            value = slot == 3 and "Hidden" or ("Slot " .. slot),
            slot = slot, pick = function()
              protect(game)
              mon.dvs.abilitySlot = slot
              PartyEdit.restat(mon, data)
              return true, PartyEdit.abilityName(list[slot])
            end }
        end
      end
      return out
    end,
    current = function(r) return r.slot == (mon.dvs.abilitySlot or 1) end,
  })
end

function PartyEdit.openNature(game, parent, mon)
  local data = game.data
  local Stats = rt("battle.Stats")
  return picker(game, parent, {
    title = "Nature",
    rows = function()
      local out = {}
      for _, nature in ipairs(Stats.NATURES) do
        local name, effect = PartyEdit.natureText(nature)
        out[#out + 1] = { label = name, value = effect or "Neutral", nature = nature, pick = function()
          protect(game)
          mon.dvs.nature = nature
          PartyEdit.restat(mon, data)
          return true, name
        end }
      end
      return out
    end,
    current = function(r) return r.nature == mon.dvs.nature end,
  })
end

function PartyEdit.openDVs(game, parent, mon)
  local data = game.data
  local function set(key, v)
    protect(game)
    mon.dvs[key] = v
    if key == "specialAttack" then mon.dvs.special = v end
    PartyEdit.restat(mon, data)
  end
  local list = DebugList.new(game, {
    title = "DVs",
    rows = function()
      local out = {}
      for _, key in ipairs(PartyEdit.DV_ORDER) do
        out[#out + 1] = { label = PartyEdit.DV_LABEL[key], value = tostring(mon.dvs[key] or 0),
          action = function(l)
            DebugNumber.open(game, { title = "DVs", label = PartyEdit.DV_LABEL[key], value = mon.dvs[key] or 0,
              min = 0, max = PartyEdit.MAX_DV, big = 5,
              onDone = function(v) set(key, v) l:refresh() end })
          end }
      end
      out[#out + 1] = { label = "All 15", action = function(l)
        for _, key in ipairs(PartyEdit.DV_ORDER) do set(key, PartyEdit.MAX_DV) end
        l:say("All DVs 15")
      end }
      return out
    end,
    onClose = function() if parent then parent:refresh() end end,
  })
  game.stack:push(list)
  return list
end

function PartyEdit.openEVs(game, parent, mon)
  local Screens = require("src.ui.Screens")
  local ok = pcall(Screens.push, game, "GleamingEVEditor", {
    mon = mon,
    onDone = function(evs)
      if game.stack:top() and game.stack:top() ~= parent then game.stack:pop() end
      if evs then
        protect(game)
        rt("GoldenrodPeople").applyEVs(mon, evs, game.data)
        PartyEdit.restat(mon, game.data)
        parent:say("EVs set")
      end
      parent:refresh()
    end,
  })
  if not ok then parent:say("No EV editor", DebugList.COL.red) end
end

function PartyEdit.openSummary(game, parent, index)
  local Screens = require("src.ui.Screens")
  local screen
  local ok, why = pcall(function()
    screen = Screens.push(game, "Gen2SummaryMenu", {
      party = party(game), index = index,
      -- The engine's summary asks its opener to close it.
      onClose = function()
        if screen and game.stack:top() == screen then game.stack:pop() end
        parent:refresh()
      end,
    })
  end)
  if not ok then parent:say("No summary: " .. tostring(why), DebugList.COL.red) end
end

local function genderText(mon)
  if mon.gender == "female" then return "Female" end
  if mon.gender == "male" then return "Male" end
  return "-"
end

local function fixedGender(mon)
  local Identity = rt("battle.Identity")
  local def = Identity.state.species[mon.species] or {}
  local r = def.gender
  return r == "GENDER_UNKNOWN" or r == "GENDER_F0" or r == "GENDER_F100"
end

local function sum(t, keys)
  local n = 0
  for _, k in ipairs(keys) do n = n + (tonumber(t and t[k]) or 0) end
  return n
end

-- One Pokemon's page.
function PartyEdit.openMon(game, parent, index)
  local data = game.data
  local list
  list = DebugList.new(game, {
    title = "Party",
    rows = function(l)
      local mon = party(game)[index]
      if not mon then return {} end
      l.title = monLabel(data, mon) .. " " .. monValue(mon)
      local nature = PartyEdit.natureText(mon.dvs and mon.dvs.nature)
      local Identity = rt("battle.Identity")
      local out = {
        { label = "Species", value = PartyEdit.speciesName(data, mon.species, mon.form), action = function(me)
          PartyEdit.openSpecies(game, me, { species = mon.species, form = mon.form }, function(species, form)
            protect(game)
            if not PartyEdit.setSpecies(mon, data, species, form) then return false, "Cannot build it" end
            PartyEdit.markDex(game.save, species)
            log("debug: party %d is now %s%s", index, species, form and (" " .. form) or "")
            return true, PartyEdit.speciesName(data, species, form)
          end)
        end },
        { label = "Level", value = tostring(mon.level), action = function(me)
          DebugNumber.open(game, { title = "Level", label = monLabel(data, mon), value = mon.level, min = 1, max = 100,
            onDone = function(v)
              protect(game)
              PartyEdit.setLevel(mon, data, v)
              log("debug: party %d to level %d", index, v)
              me:refresh()
            end })
        end },
        { label = "Moves", value = (function()
            local first = mon.moves and mon.moves[1]
            if not first then return "-" end
            return PartyEdit.moveName(data, first.id) .. (#mon.moves > 1 and (" +" .. (#mon.moves - 1)) or "")
          end)(),
          action = function(me) PartyEdit.openMoves(game, me, mon) end },
        { label = "Held item", value = PartyEdit.itemName(data, mon.item),
          action = function(me) PartyEdit.openItem(game, me, mon) end },
        { label = "Ability", value = PartyEdit.abilityName(Identity.abilityOf(mon)),
          action = function(me) PartyEdit.openAbility(game, me, mon) end },
        { label = "Nature", value = nature, action = function(me) PartyEdit.openNature(game, me, mon) end },
        { label = "Shiny", value = mon.shiny and "Yes" or "No", colour = mon.shiny and DebugList.COL.gold or nil,
          action = function()
            protect(game)
            local on = not mon.shiny
            mon.shiny, mon.dvs.shiny = on, on
            PartyEdit.restat(mon, data)
          end },
        { label = "Gender", value = genderText(mon), dim = fixedGender(mon), action = function(me)
            if fixedGender(mon) then return me:say("Its gender is fixed", DebugList.COL.red) end
            protect(game)
            mon.dvs.female = mon.gender ~= "female"
            PartyEdit.restat(mon, data)
          end },
        { label = "Happiness", value = tostring(mon.happiness or 0), action = function(me)
          DebugNumber.open(game, { title = "Happiness", label = monLabel(data, mon), value = mon.happiness or 0,
            min = 0, max = PartyEdit.MAX_HAPPINESS,
            onDone = function(v) protect(game) mon.happiness = v me:refresh() end })
        end },
        { label = "EVs", value = tostring(sum(mon.statExp, PartyEdit.DV_ORDER)) .. " total",
          action = function(me) PartyEdit.openEVs(game, me, mon) end },
        { label = "DVs", value = (function()
            local t = {}
            for _, k in ipairs(PartyEdit.DV_ORDER) do t[#t + 1] = tostring(mon.dvs and mon.dvs[k] or 0) end
            return table.concat(t, " ")
          end)(),
          action = function(me) PartyEdit.openDVs(game, me, mon) end },
        { label = "Summary", action = function(me) PartyEdit.openSummary(game, me, index) end },
      }
      if index > 1 then
        out[#out + 1] = { label = "Move to first", action = function(me)
          protect(game)
          local p = party(game)
          table.insert(p, 1, table.remove(p, index))
          index = 1
          me:say("First in the party")
        end }
      end
      if #party(game) > 1 then
        out[#out + 1] = { label = "Remove from party", colour = DebugList.COL.red, value = "", action = function(me)
          protect(game)
          table.remove(party(game), index)
          me:close()
          if parent then parent:refresh() parent:say("Removed") end
        end }
      end
      return out
    end,
    onClose = function() if parent then parent:refresh() end end,
  })
  game.stack:push(list)
  return list
end

-- A class's battles, then the copy.
function PartyEdit.openTrainers(game, parent)
  local Scaling = rt("battle.Scaling")
  local classes = PartyEdit.trainerClasses(game.data.trainers and game.data.trainers.classes,
    function(c) local ok, b = pcall(Scaling.isBoss, c) return ok and b end)
  local list = DebugList.new(game, {
    title = "Copy a team",
    hint = "A Open   L/R Page   B Back",
    rows = function()
      local out = {}
      for _, c in ipairs(classes) do
        out[#out + 1] = { label = c.name, value = #c.members > 1 and (#c.members .. " battles") or nil,
          colour = c.boss and DebugList.COL.gold or nil,
          action = function(me)
            if #c.members == 1 then
              return PartyEdit.copyFrom(game, me, parent, c, c.members[1])
            end
            local sub = DebugList.new(game, {
              title = c.name,
              rows = function()
                local rows = {}
                for _, m in ipairs(c.members) do
                  local top = 0
                  for _, row in ipairs(m.trainer.party or {}) do top = math.max(top, tonumber(row.level) or 0) end
                  rows[#rows + 1] = { label = (m.trainer.name or "?") .. " " .. tostring(m.member),
                    value = #m.trainer.party .. " Pkmn, Lv " .. top,
                    action = function(s) PartyEdit.copyFrom(game, s, parent, c, m) end }
                end
                return rows
              end,
            })
            game.stack:push(sub)
          end }
      end
      return out
    end,
  })
  game.stack:push(list)
  return list
end

-- The copy, and back to the party's page.
function PartyEdit.copyFrom(game, list, partyPage, c, m)
  protect(game)
  local team, why = PartyEdit.copyTeam(game, c.class, m.member)
  if not team then return list:say("Cannot: " .. tostring(why), DebugList.COL.red) end
  log("debug: party copied from %s %s (%d)", c.classId, tostring(m.member), #team)
  while game.stack:top() and game.stack:top() ~= partyPage do game.stack:pop() end
  if partyPage then
    partyPage:refresh()
    partyPage:say((m.trainer.name or "Trainer") .. "'s team")
  end
end

-- The party's page.
function PartyEdit.open(game)
  local data = game.data
  local list
  list = DebugList.new(game, {
    title = "Party",
    rows = function()
      local out = {}
      for i, mon in ipairs(party(game)) do
        out[#out + 1] = { label = i .. " " .. monLabel(data, mon), value = monValue(mon),
          colour = mon.shiny and DebugList.COL.gold or nil,
          action = function(me) PartyEdit.openMon(game, me, i) end }
      end
      if #party(game) < PartyEdit.MAX_PARTY then
        out[#out + 1] = { label = "Add a Pok\xc3\xa9mon", action = function(me)
          local level = PartyEdit.NEW_LEVEL
          for _, mon in ipairs(party(game)) do level = math.max(level, mon.level or 0) end
          PartyEdit.openSpecies(game, me, nil, function(species, form)
            protect(game)
            local mon = PartyEdit.newMon(data, game.save, species, form, level)
            if not mon then return false, "Cannot build it" end
            local p = party(game)
            game.save.party = p
            p[#p + 1] = mon
            PartyEdit.markDex(game.save, species)
            log("debug: %s added at level %d", species, level)
            return true, PartyEdit.speciesName(data, species, form) .. " added"
          end, "Add a Pok\xc3\xa9mon")
        end }
      end
      out[#out + 1] = { label = "Copy a trainer's team", action = function(me) PartyEdit.openTrainers(game, me) end }
      return out
    end,
  })
  game.stack:push(list)
  return list
end

function PartyEdit.register(Debug)
  PartyEdit.Debug = Debug
  Debug.addRow({
    order = PartyEdit.ORDER, label = "Party",
    value = function(game) return #party(game) .. " Pok\xc3\xa9mon" end,
    action = function(_, game) PartyEdit.open(game) end,
  })
end

return PartyEdit
