-- Polished's forms on the engine's mons.
--
-- Polished keeps a mon's form in the same byte as its gender and shininess
-- (MON_FORM, FORM_MASK %00011111 in constants/pokemon_data_constants.asm),
-- so a form is part of the mon, not of its species.  The engine has one
-- record per species and no form field, so the cart carries the form on the
-- mon and answers every read of the species record for that mon with the
-- form's record:
--
--   mon.form, mon.dvs.form   the form's name ("GYARADOS_RED_FORM",
--                            "ALOLAN_FORM"), nil for the plain form.  The
--                            copy in dvs is what Mon.stats sees (it gets the
--                            DVs, not the mon); both are written by
--                            Forms.set and nowhere else.
--
-- Where a form comes from (engine/battle/core.asm LoadEnemyWildmon and
-- engine/battle/random_wild_forms.asm GenerateWildForm):
--   * `loadwildmon GYARADOS, GYARADOS_RED_FORM, 35` and `givepoke` name it;
--   * an encounter slot can name it (`dp RATTATA, ALOLAN_FORM`, 211 slots);
--   * a hidden grotto's mon can name it (`dp EKANS, ARBOK_JOHTO_FORM`);
--   * a trainer's party row can name it (Trainers.lua keeps `form`);
--   * a wild mon with no form named rolls one for Magikarp (one of 20
--     patterns), Ekans and Arbok (Johto or Kanto) and Dunsparce and
--     Dudunsparce (the three-segment form one time in 25); Unown's letter
--     is the engine's own (Unown.lua);
--   * an evolution keeps it (the DVs travel, and so does the form).
--
-- What reads it:
--   * Mon.new (patch): a mon built with a form is built from the form's
--     record (its types, base stats, level-up moves, held items);
--   * Mon.stats (patch): a restat with the DVs of a mon with a form reads
--     the form's base stats;
--   * Mon.gainExperience (patch): the moves a level brings are the form's
--     (and under MOVESETS GLEAMING the line's too, InheritedMoves.lua);
--   * Battle.speciesDef (patch): every battle read of the species record
--     (types, catch rate, base experience, weight) gets the form's;
--   * `pokemon.sprite` (hook): the form's front and back pics on every
--     screen that names the mon (battle, summary, box, evolution, trade),
--     and its animation sheet;
--   * BattleState.animData and MonAnimView.animData (patch): the form's
--     own pic animation (Forms.animData);
--   * BattleState.cachedMonColors (patch), the summary and the party menu
--     (Forms.colors): a variant form's own palette.  A cosmetic form has
--     the species' palette, as in the ROM (PokemonPalettes has one row per
--     ext species, NUM_EXT_POKEMON, and none per cosmetic form);
--   * Identity.abilityOf: a variant form's own three abilities.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local EarlyMoves = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "EarlyMoves")
local InheritedMoves = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "InheritedMoves")
local ROOT = ((...) or "cart.runtime."):match("^(.-runtime%.)")
local Forms = {}

Forms.FORM_MASK = 0x1f
Forms.PLAIN_FORM = 1
-- random_wild_forms.asm: NUM_MAGIKARP is MAGIKARP_RAINDROP_FORM, 20.
Forms.NUM_MAGIKARP = 20
-- A species that shares another's forms (Ekans carries Arbok's, so an
-- evolved Ekans is the Arbok it was meant to be).
Forms.FAMILY = { EKANS = "ARBOK", DUNSPARCE = "DUDUNSPARCE" }

Forms.state = {
  records = {},   -- species -> form name -> the cache's form record
  numbers = {},   -- species -> form number -> name
  regional = {},  -- form number -> name (ALOLAN_FORM ...)
  defs = {},      -- species -> form name -> the engine-shaped record
  byBase = setmetatable({}, { __mode = "k" }), -- an engine baseStats table -> species
  pending = nil,  -- { species, form } for the next Mon.new of that species
  slotForms = nil, -- Encounters.build's forms of the wild slots
  assetPath = function(p) return p end,
  typeId = function(t) return t end,
}

-- 0..n-1.  Tests replace it.
function Forms.random(n)
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end

-- The cache's tables in.  `pokemon` is pokemon.lua, `constants` constants.lua.
function Forms.index(pokemon, constants)
  local st = Forms.state
  st.records, st.numbers, st.regional, st.defs = {}, {}, {}, {}
  for species, mon in pairs(pokemon or {}) do
    if type(mon) == "table" and type(mon.forms) == "table" then
      st.records[species] = mon.forms
    end
  end
  local forms = constants and constants.forms or {}
  for species, list in pairs(forms.bySpecies or {}) do
    local byNumber = {}
    for _, row in ipairs(list) do byNumber[row.form] = row.name end
    st.numbers[species] = byNumber
  end
  for _, row in ipairs(forms.regional or {}) do st.regional[row.form] = row.name end
end

local function family(species) return Forms.FAMILY[species] or species end

-- A form number (the low five bits of the extspecies/form byte) as a name;
-- nil for no form (0) and the plain form (1).
function Forms.nameOf(species, number)
  number = (number or 0) % 32
  if number <= Forms.PLAIN_FORM then return nil end
  local st = Forms.state
  local own = st.numbers[family(species)]
  return (own and own[number]) or st.regional[number]
end

-- The form's number, for the summary, the dex and the tests.
function Forms.numberOf(species, name)
  if not name then return Forms.PLAIN_FORM end
  local own = Forms.state.numbers[family(species)] or {}
  for n, v in pairs(own) do if v == name then return n end end
  for n, v in pairs(Forms.state.regional) do if v == name then return n end end
  return nil
end

function Forms.of(mon)
  return type(mon) == "table" and (mon.form or (type(mon.dvs) == "table" and mon.dvs.form)) or nil
end

-- The cache's record of a species' form, or nil.
function Forms.record(species, name)
  local forms = name and Forms.state.records[species]
  return forms and forms[name] or nil
end

function Forms.isVariant(species, name)
  local rec = Forms.record(species, name)
  return rec ~= nil and rec.kind == "variant"
end

-- GenerateWildForm for a wild mon with no form named.  Returns a name or nil.
function Forms.randomWild(species, random)
  random = random or Forms.random
  local n
  if species == "MAGIKARP" then
    n = random(Forms.NUM_MAGIKARP) + 1
  elseif species == "EKANS" or species == "ARBOK" then
    -- ARBOK_JOHTO_FORM == 1 && ARBOK_KANTO_FORM == 2
    n = random(2) + 1
  elseif species == "DUNSPARCE" or species == "DUDUNSPARCE" then
    n = random(25) == 0 and 2 or 1
    -- Dudunsparce's two-segment form is its form 1, which is a named form
    -- (DUDUNSPARCE_TWO_SEGMENT_FORM), not the plain one.
    if n == 1 then
      local own = Forms.state.numbers.DUDUNSPARCE or {}
      return own[1]
    end
  else
    return nil
  end
  return Forms.nameOf(species, n)
end

-- A form's sheet (its cache path) and its animation row, which names the
-- species' sheet; nil without frames of its own.
local function formAnim(rec, base)
  if type(rec.anim) ~= "table" or not rec.anim.sheet then return nil, nil end
  local sheet = Forms.state.assetPath(rec.anim.sheet)
  local plain = type(base.anim) == "table" and base.anim.sheet or sheet
  return sheet, setmetatable({ sheet = plain }, { __index = rec.anim })
end

-- The engine-shaped record for `species` in form `name`: the base record
-- with a variant form's own fields over it, built once.  nil when the form
-- has no record (a cosmetic form with no pic of its own, or no form).
-- The form's own TM, tutor and egg lists (the ROM's: an Alolan Vulpix
-- learns Blizzard, not Flamethrower), then the cart's (Teachables).
local function ownLists(def, rec, data, species, name)
  if type(rec.tmhm) ~= "table" then return end
  local moves = data.moves or {}
  for _, field in ipairs({ "tmhm", "tutorMoves", "eggMoves" }) do
    local list = {}
    for _, m in ipairs(rec[field] or {}) do
      if moves[m] then list[#list + 1] = m end
    end
    def[field] = list
  end
  local okT, Teachables = pcall(require, ROOT .. "Teachables")
  if okT then Teachables.trackForm(def, species, name) end
end

function Forms.def(data, species, name)
  if not (name and species) then return nil end
  local st = Forms.state
  local bySpecies = st.defs[species]
  if bySpecies and bySpecies[name] ~= nil then return bySpecies[name] or nil end
  bySpecies = bySpecies or {}
  st.defs[species] = bySpecies
  if not (data and data.pokemon) then data = st.gameData and st.gameData() end
  local base = data and data.pokemon and data.pokemon[species]
  local rec = Forms.record(species, name)
  if not rec then
    bySpecies[name] = false
    return nil
  end
  -- No species record to build on yet (a screen with no game data): try
  -- again next time rather than remember a miss.
  if not base then return nil end
  local def = setmetatable({ form = name }, { __index = base })
  if rec.spriteFront then def.spriteFront = st.assetPath(rec.spriteFront) end
  if rec.spriteBack then def.spriteBack = st.assetPath(rec.spriteBack) end
  if rec.picSize then def.picSize = rec.picSize end
  -- The form's own pic animation (classic pic loop plan, PR 1).  The row
  -- names the species' plain sheet and the `pokemon.sprite` hook answers it
  -- with the form's: the engine plays a sheet only when the hook replaced
  -- it along with the front pic (BattleState.frontPicReplaced,
  -- MonAnimView.start's staticReplaced), as an asset pack would.
  def.animSheet, def.animRow = formAnim(rec, base)
  if rec.kind == "variant" then
    if rec.types then
      local types = {}
      for i, t in ipairs(rec.types) do types[i] = st.typeId(t) end
      def.types = types
    end
    if rec.baseStats then def.baseStats = rec.baseStats end
    if rec.catchRate then def.catchRate = rec.catchRate end
    if rec.baseExp then def.baseExp = math.min(255, rec.baseExp) end
    if rec.abilities then def.abilities = rec.abilities end
    if rec.levelMoves then
      local moves = data.moves or {}
      local list = {}
      for _, row in ipairs(rec.levelMoves) do
        if moves[row.move] then list[#list + 1] = { level = math.max(1, row.level), move = row.move } end
      end
      -- MOVESETS: the list in use (EarlyMoves.lua), the ROM's kept aside.
      def.levelMoves = EarlyMoves.track(def, list, species, name)
    end
    if rec.palettes then def.formPalettes = rec.palettes end
    ownLists(def, rec, data, species, name)
  end
  bySpecies[name] = def
  return def
end

-- The animation row a mon's front pic plays: its form's own; none for a
-- form with a pic of its own and no frames (the species' frames would be
-- drawn over another pic); the species' (`base`) for a mon with no form.
function Forms.animData(data, mon, base)
  local name = Forms.of(mon)
  if not name then return base end
  local def = Forms.def(data, mon.species, name)
  if not def then return base end
  local own = rawget(def, "animRow")
  if own then return own end
  if rawget(def, "spriteFront") then return nil end
  return base
end

-- The record a mon is read through: its form's, else its species'.
function Forms.defFor(data, mon)
  local base = data and data.pokemon and type(mon) == "table" and data.pokemon[mon.species]
  return Forms.def(data, mon and mon.species, Forms.of(mon)) or base
end

-- A mon with a variant form carries its form's types (mon.types is what
-- the summary, the party menu and the cart's own readers show).
function Forms.syncTypes(data, mon)
  local name = Forms.of(mon)
  if not name then return end
  local def = Forms.def(data, mon.species, name)
  local types = def and rawget(def, "types")
  if types then mon.types = types end
end

-- `data` with `species` answered by its form's record.  The engine's
-- builders read data.pokemon[species]; this hands them the form instead,
-- without touching the engine's own table.
function Forms.proxy(data, species, def)
  local pokemon = setmetatable({ [species] = def }, { __index = data.pokemon })
  return setmetatable({ pokemon = pokemon }, { __index = data })
end

-- Puts form `name` on `mon` (nil: the plain form).
function Forms.set(mon, name)
  if type(mon) ~= "table" then return end
  mon.form = name or nil
  if type(mon.dvs) == "table" then mon.dvs.form = name or nil end
end

-- The species of an engine baseStats table (Mon.stats gets the table, not
-- the species).
local function speciesOfBase(data, baseStats)
  local st = Forms.state
  if type(baseStats) ~= "table" then return nil end
  local hit = st.byBase[baseStats]
  if hit then return hit end
  for id, def in pairs((data and data.pokemon) or {}) do
    if type(def) == "table" and def.baseStats then st.byBase[def.baseStats] = id end
  end
  return st.byBase[baseStats]
end
Forms.speciesOfBase = speciesOfBase

-- The base stats Mon.stats should use for these DVs.
function Forms.baseStats(data, baseStats, dvs)
  local name = type(dvs) == "table" and dvs.form
  if not name then return baseStats end
  local species = speciesOfBase(data, baseStats)
  local def = species and Forms.def(data, species, name)
  return (def and rawget(def, "baseStats")) or baseStats
end

-- A wild (or scripted) mon's form, named ahead of its Mon.new.  `form` is a
-- name, false for "the plain form, no roll", or nil for "none named".
function Forms.pend(species, form)
  Forms.state.pending = species and { species = species, form = form } or nil
end

function Forms.take(species)
  local p = Forms.state.pending
  if p and p.species == species then
    Forms.state.pending = nil
    return true, p.form
  end
  return false, nil
end

-- The form of slot `index` of the roll `ctx` made (World:rollEncounter's
-- ctx: mapId, terrain "grass" or "water", daytime).  Swarm rows are the
-- grass rows' kind "swarmGrass".
function Forms.slotForm(ctx, index)
  local forms = Forms.state.slotForms
  if not (forms and ctx and index) then return nil end
  local function look(kind)
    local byMap = forms[kind] and forms[kind][ctx.mapId]
    if not byMap then return nil end
    if kind == "water" then return byMap.ANY and byMap.ANY[index] end
    local key = (ctx.daytime == "DARK") and "NITE" or (ctx.daytime or "DAY")
    local list = byMap[key] or byMap.DAY
    return list and list[index]
  end
  if ctx.terrain == "water" then return look("water") end
  return look("grass")
end

-- The rods' and the Headbutt trees' forms (`fishentry QWILFISH,
-- HISUIAN_FORM`, `tree_mon 10, VOLTORB, HISUIAN_FORM`): Polished names a
-- species' form per list, and a list never holds the same species in two
-- forms, so { group or set -> species -> form } (Encounters.apply).
Forms.state.fishForms = Forms.state.fishForms or {}
Forms.state.treeForms = Forms.state.treeForms or {}

-- The form a fish group gives `species`, or nil.
function Forms.fishForm(group, species)
  local byGroup = group and Forms.state.fishForms[group]
  return byGroup and species and byGroup[species] or nil
end

-- The form a tree or rock set gives `species`, or nil.
function Forms.treeForm(set, species)
  local bySet = set and Forms.state.treeForms[set]
  return bySet and species and bySet[species] or nil
end

-- The form to pend on a rolled encounter whose list named `form` for
-- `base` (the species before WILD SCALING; `species` the one rolled): the
-- form when the species is the base or has that form too, else nil.
function Forms.carried(species, base, form)
  if not form then return nil end
  if species == base or Forms.record(species, form) then return form end
  return nil
end

-- The 4-colour palette of a mon with a variant form, or nil.  `base` is
-- the species' palette in the engine's shape ({ white, light, dark, black }).
function Forms.colors(data, mon, base)
  local def = Forms.def(data, mon and mon.species, Forms.of(mon))
  local pals = def and rawget(def, "formPalettes")
  if not pals then return nil end
  -- The cache's pair: { { r, g, b } light, { r, g, b } dark }, 8-bit.
  local p = (mon.shiny and pals.shiny) or pals.normal
  if not (type(p) == "table" and type(p[1]) == "table" and type(p[2]) == "table") then return nil end
  local white = base and base[1] or { 255, 255, 255 }
  local black = base and base[4] or { 0, 0, 0 }
  return { white, { p[1][1], p[1][2], p[1][3] }, { p[2][1], p[2][2], p[2][3] }, black }
end

-- Installs the patches.  `Mon`, `Battle` and `BattleState` are the engine's
-- modules (tests pass their own).
function Forms.patch(Mon, Battle, BattleState, gameData, MonAnimView)
  local st = Forms.state
  local newMon = Patch.original(Mon, "new")
  Patch.wrap(Mon, "new", function(data, species, level, opts)
    local named, form = Forms.take(species)
    if not named or form == nil then
      form = opts and type(opts.dvs) == "table" and opts.dvs.form or nil
      if form == nil and opts and opts.wild then form = Forms.randomWild(species) end
    end
    form = form or nil
    local def = form and Forms.def(data, species, form)
    local mon = newMon(def and Forms.proxy(data, species, def) or data, species, level, opts)
    if mon and form then Forms.set(mon, form) end
    return mon
  end)
  local stats = Patch.original(Mon, "stats")
  Patch.wrap(Mon, "stats", function(baseStats, dvs, ...)
    return stats(Forms.baseStats(gameData(), baseStats, dvs), dvs, ...)
  end)
  local gain = Patch.original(Mon, "gainExperience")
  Patch.wrap(Mon, "gainExperience", function(mon, amount, data)
    -- Under GLEAMING, the record with the line's rows (a mon of the
    -- player's: the battle's EXP, a candy, the Day Care).
    local full = InheritedMoves.dataFor(data, mon)
    if full then return gain(mon, amount, full) end
    local def = data and Forms.def(data, mon and mon.species, Forms.of(mon))
    if def then data = Forms.proxy(data, mon.species, def) end
    return gain(mon, amount, data)
  end)
  -- Mon.syncIdentity copies the species record's types onto the mon, and
  -- Mon.refreshStats runs it on every summary and party menu open and at
  -- every battle's start: a mon with a variant form gets its form's types
  -- back (a Hisuian Typhlosion is FIRE/GHOST, not Typhlosion's FIRE/GROUND).
  if Mon.syncIdentity then
    local sync = Patch.original(Mon, "syncIdentity")
    Patch.wrap(Mon, "syncIdentity", function(mon, data, ...)
      local out = sync(mon, data, ...)
      Forms.syncTypes(data, mon)
      return out
    end)
  end
  if Battle and Battle.speciesDef then
    local speciesDef = Patch.original(Battle, "speciesDef")
    Patch.wrap(Battle, "speciesDef", function(self, mon)
      local base = speciesDef(self, mon)
      local name = Forms.of(mon)
      if not (base and name) then return base end
      return Forms.def(self.data, mon.species, name) or base
    end)
  end
  -- The form's own frames: the battle's front pic and the engine's other
  -- screens (evolution, hatching, trades, the Hall of Fame, the summary).
  if BattleState and BattleState.animData then
    local animData = Patch.original(BattleState, "animData")
    Patch.wrap(BattleState, "animData", function(self, mon)
      return Forms.animData(gameData(), mon, animData(self, mon))
    end)
  end
  if MonAnimView and MonAnimView.animData then
    local viewData = Patch.original(MonAnimView, "animData")
    Patch.wrap(MonAnimView, "animData", function(def, mon)
      return Forms.animData(gameData(), mon, viewData(def, mon))
    end)
  end
  if BattleState and BattleState.cachedMonColors then
    local cached = Patch.original(BattleState, "cachedMonColors")
    Patch.wrap(BattleState, "cachedMonColors", function(self, species, shiny, ...)
      local colors = cached(self, species, shiny, ...)
      local mon = self.cartVaryMon
      if mon and mon.species == species and Forms.of(mon) then
        return Forms.colors(gameData(), mon, colors) or colors
      end
      return colors
    end)
  end
end

-- The `pokemon.sprite` hook's body: the form's pic for a mon with one.
function Forms.sprite(data, path, ctx)
  local mon = ctx and ctx.mon
  local name = Forms.of(mon)
  if not name then return path end
  local def = Forms.def(data, mon.species, name)
  if not def then return path end
  if ctx.kind and ctx.kind:find("_anim$") then return rawget(def, "animSheet") or path end
  local own = ctx.side == "back" and rawget(def, "spriteBack") or rawget(def, "spriteFront")
  return own or path
end

-- The Hall of Fame.  Polished's GetHallOfFameParty keeps
-- MON_PERSONALITY, so the screen's pic and colours are the form's
-- (_CGB_PlayerOrMonFrontpicPals through GetPlayerOrMonPalettePointer with
-- wTempMonPersonality).  The engine's row keeps the mon's `dvs` table, where
-- Forms.set leaves the form, so the pic already goes through the
-- `pokemon.sprite` hook; the colours are the species' own, and a row packed
-- from a mon whose form is only on `mon.form` loses it.
function Forms.patchHallOfFame(Screen, gameData)
  local okCore, Core = pcall(require, "src.core.gen2.HallOfFame")
  if okCore and type(Core) == "table" and Core.buildParty and not Core.cartForms then
    Core.cartForms = true
    local buildParty = Patch.original(Core, "buildParty")
    Patch.wrap(Core, "buildParty", function(save, party, ...)
      local entry = buildParty(save, party, ...)
      local mons = entry and entry.mons or {}
      local n = 0
      for _, mon in ipairs(party or (save and save.party) or {}) do
        if mon and not Core.isEgg(mon) then
          n = n + 1
          local row = mons[n]
          local name = Forms.of(mon)
          if row and name then
            row.form = name
            if type(row.dvs) == "table" then
              local dvs = {}
              for k, v in pairs(row.dvs) do dvs[k] = v end
              dvs.form = name
              row.dvs = dvs
            end
          end
        end
      end
      return entry
    end)
  end
  if type(Screen) == "table" and Screen.monColors and not Screen.cartForms then
    Screen.cartForms = true
    local monColors = Patch.original(Screen, "monColors")
    Patch.wrap(Screen, "monColors", function(self, mon, ...)
      local colors = monColors(self, mon, ...)
      if mon and Forms.of(mon) then
        return Forms.colors(gameData and gameData() or self.data, mon, colors) or colors
      end
      return colors
    end)
  end
end

function Forms.apply(mod, cache, Species, Log)
  local st = Forms.state
  local okC, constants = pcall(cache.data, cache, "constants")
  Forms.index(cache:data("pokemon"), okC and constants or nil)
  st.assetPath = function(p) return cache:assetPath(p) end
  st.typeId = Species and Species.typeId or st.typeId
  local function gameData() return mod.game and mod.game.data end
  st.gameData = gameData
  local okBS, BattleState = Patch.require("src.ui.gen2.BattleState")
  local okMV, MonAnimView = Patch.require("src.render.MonAnimView")
  Forms.patch(require("src.battle.gen2.Mon"), require("src.battle.gen2.Battle"),
    okBS and BattleState or nil, gameData, okMV and MonAnimView or nil)
  local okH, HallOfFameScreen = Patch.require("src.ui.gen2.HallOfFame")
  Forms.patchHallOfFame(okH and HallOfFameScreen or nil, gameData)
  mod.hooks:wrap("pokemon.sprite", function(nextFn, path, ctx)
    local out = nextFn(path, ctx)
    return Forms.sprite(gameData(), out or path, ctx)
  end, HookOrder.of("pokemon.sprite", "Forms"))
  -- Named forms in scripts: `loadwildmon`'s and `givepoke`'s dp pair.  The
  -- extractor reads both bytes (cmd.species, cmd.form); ScriptLink keeps the
  -- species and the engine's VM drops the form, so it is named here, ahead
  -- of the Mon.new the battle or the gift makes.
  local polished = cache:data("pokemon") or {}
  local byIndex = {}
  for id, mon in pairs(polished) do
    if type(mon) == "table" and mon.index then byIndex[mon.index] = id end
  end
  mod.hooks:wrap("script.command", function(nextFn, ctx, op, args, cmd)
    if (op == "loadwildmon" or op == "givepoke" or op == "giveegg") and type(cmd) == "table"
        and cmd.form ~= nil and cmd.species then
      local species = byIndex[cmd.species]
      if species then
        local name = type(cmd.form) == "string" and cmd.form or Forms.nameOf(species, cmd.form)
        -- `loadwildmon` with two arguments is PLAIN_FORM: no roll.
        if name then Forms.pend(species, name)
        elseif (tonumber(cmd.form) or 0) % 32 == Forms.PLAIN_FORM then Forms.pend(species, false)
        else Forms.pend(species, nil) end
      end
    end
    return nextFn(ctx, op, args, cmd)
  end, HookOrder.of("script.command", "Forms"))
  -- An encounter slot's form: the roll answers the slot's index, and the
  -- slot is found again in the tables the roll read.
  mod.hooks:wrap("encounter.roll", function(nextFn, tables, ctx)
    local enc = nextFn(tables, ctx)
    if type(enc) == "table" and enc.species then
      local form = enc.form or Forms.slotForm(ctx, enc.slot)
      if form then Forms.pend(enc.species, form) end
    end
    return enc
  end, HookOrder.of("encounter.roll", "Forms"))
  -- A rod's bite: the group's form for the species WILD SCALING started
  -- from (Scaling's link sits inside this one and marks cartScaledFrom).
  mod.hooks:wrap("encounter.fishing", function(nextFn, rod, mapId, candidates, ctx)
    local enc = nextFn(rod, mapId, candidates, ctx)
    if type(enc) == "table" and enc.species then
      local group = (ctx and ctx.fishGroup) or (type(candidates) == "table" and candidates.id) or nil
      local base = enc.cartScaledFrom or enc.species
      local form = Forms.carried(enc.species, base, Forms.fishForm(group, base))
      if form then Forms.pend(enc.species, form) end
    end
    return enc
  end, HookOrder.of("encounter.fishing", "Forms"))
  -- Headbutt: the tree set's form.  Forms.apply runs after battle.Scaling
  -- (cart/main.lua), so this wrapper sits outside the scaling's and sees
  -- the evolved roll with its cartScaledFrom.
  local Encounter = require("src.battle.gen2.Encounter")
  if not Encounter.cartFormsWrapped then
    Encounter.cartFormsWrapped = true
    local treeSlot = Patch.original(Encounter, "treeSlot")
    Patch.wrap(Encounter, "treeSlot", function(encounters, mapId, ...)
      local roll = treeSlot(encounters, mapId, ...)
      if type(roll) == "table" and roll.species then
        local set = Encounter.treeSet and Encounter.treeSet(encounters, mapId)
        local base = roll.cartScaledFrom or roll.species
        local form = Forms.carried(roll.species, base, Forms.treeForm(set, base))
        if form then Forms.pend(roll.species, form) end
      end
      return roll
    end)
  end
  -- A pending form that no Mon.new took (a refused gift, an aborted
  -- battle) does not wait for the next mon of that species.
  mod.events:on("battle.ended", function() st.pending = nil end)
  mod.events:on("map.entered", function() st.pending = nil end)

  local variants, cosmetic = 0, 0
  for _, forms in pairs(st.records) do
    for _, rec in pairs(forms) do
      if rec.kind == "variant" then variants = variants + 1 else cosmetic = cosmetic + 1 end
    end
  end
  if Log then Log.say("forms: %d variant and %d cosmetic forms on the mons", variants, cosmetic) end
  return { variants = variants, cosmetic = cosmetic }
end

return Forms
