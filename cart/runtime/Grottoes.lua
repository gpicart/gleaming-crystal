-- Polished's hidden grottoes.
--
-- engine/events/hidden_grottoes.asm, engine/events/std_scripts.asm
-- (TreeGrottoScript, CaveGrottoScript), maps/HiddenTreeGrotto.asm and
-- maps/HiddenCaveGrotto.asm.  The data is the ROM's, in encounters.lua
-- (`hiddenGrottoes`, src/polished/Encounters.lua).
--
-- A grotto is a tree (or cave) bg_event: `jumpstd treegrotto, HIDDENGROTTO_*`.
-- The std script stores the grotto's id (wCurHiddenGrotto, from hScriptVar),
-- asks, backs up the map it stands on and warps into the shared grotto map.
-- The grotto map's NEWMAP callback runs InitializeHiddenGrotto:
--
--   * wBackupWarpNumber = the grotto's warp back (its exit warps are -1, so
--     they lead back to the backed-up map at that warp).
--   * Once a day every grotto is emptied (TryResetHiddenGrottoes on
--     ENGINE_ALL_HIDDEN_GROTTOES, a daily flag).  The cart keeps the day the
--     contents were rolled and rolls again on a new day, which is the same
--     test.
--   * A grotto already rolled (or emptied) keeps what it has.  Otherwise the
--     first grotto ever is a Pokemon (EVENT_SAW_FIRST_HIDDEN_GROTTO), and the
--     rest are 1 in 5 a Pokemon, 2 in 5 an item ball, 2 in 5 a hidden item.
--   * The Pokemon is one of the grotto's four (15, 15, 8 and 2 in 40); the
--     item and the hidden item come from the shared weighted tables, where
--     ITEM_FROM_MEM is the grotto's own rare item.
--   * hScriptVar = the content type, which the callback tests to show the mon,
--     the ball, or the hidden item (EVENT_TEMPORARY_UNTIL_MAP_RELOAD_1-3).
--
-- GetHiddenGrottoContents answers the item (the engine's index, since the
-- script's `giveitem ITEM_FROM_MEM` reads it); EmptiedHiddenGrotto marks the
-- grotto empty; `loadgrottomon` loads the mon at the grotto's level
-- (AdjustLevelForBadges for the LEVEL_FROM_BADGES ones) and plays its cry;
-- BATTLETYPE_GROTTO's mon has its hidden ability and is never shiny
-- (engine/pokemon/move_mon.asm), and the battle is an ordinary wild one
-- otherwise.  The engine's VAR_BATTLETYPE reads Crystal's numbers, where 9
-- is BATTLETYPE_TRAP (no running), so the cart loads NORMAL and keeps the
-- grotto on its own.  The mon's sprite (SPRITE_GROTTO_MON) is the mon's
-- icon, as the engine draws the Day Care's mons (World:breedmonSpriteDef).
-- The mon's form goes into the battle through Forms.lua.
local GameClock = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".GameClock")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local Addresses = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Addresses")
local MODULE = ...
local Forms = require((MODULE or "cart.runtime.Grottoes"):match("^(.-)[^%.]+$") .. "Forms")
local Grottoes = {}

-- The two routines the std script calls.
Grottoes.ASM = {
  [Addresses.routines["_HiddenGrottoInitScript.StoreCurHiddenGrotto"]] = "StoreCurHiddenGrotto",
  [Addresses.routines._HiddenGrottoBackupMap] = "BackupMap",
}
Grottoes.UNDEFINED, Grottoes.POKEMON, Grottoes.ITEM, Grottoes.HIDDEN_ITEM, Grottoes.EMPTY = 0, 1, 2, 3, 4
Grottoes.SPECIALS = { "InitializeHiddenGrotto", "GetHiddenGrottoContents", "EmptiedHiddenGrotto" }
Grottoes.SPRITE = "SPRITE_GROTTO_MON"
Grottoes.VAR_BATTLETYPE = 0x03      -- VAR_BATTLETYPE in both games
Grottoes.BATTLETYPE_GROTTO = 9      -- Polished's constants/battle_constants.asm
Grottoes.BATTLETYPE_NORMAL = 0
Grottoes.SAW_FIRST = 284            -- EVENT_SAW_FIRST_HIDDEN_GROTTO (manifest)

-- The cart's wHiddenGrottoContents, wCurHiddenGrotto and wBackupMap*, in
-- the save: { day, current, backMap, contents = { [id] = content } }.
function Grottoes.state(save)
  if type(save) ~= "table" then return nil end
  local st = save.cartGrottoes
  if type(st) ~= "table" then
    st = { contents = {} }
    save.cartGrottoes = st
  end
  st.contents = st.contents or {}
  return st
end

-- GetHiddenGrottoTableEntry: RandomRange(total), then the first row whose
-- running chance passes it.  `random(n)` answers 0..n-1.
function Grottoes.entry(tbl, random)
  if not (tbl and tbl.rows and tbl.total and tbl.total > 0) then return nil end
  local a = random(tbl.total)
  for _, row in ipairs(tbl.rows) do
    if a < row.chance then return row.value end
    a = a - row.chance
  end
  return nil
end

-- InitializeHiddenGrotto's roll for grotto `id`.  `sawFirst()` and
-- `setSawFirst()` are EVENT_SAW_FIRST_HIDDEN_GROTTO.  Returns the content.
function Grottoes.roll(data, id, random, sawFirst, setSawFirst)
  local grotto = data.grottoes and data.grottoes[id]
  if not grotto then return nil end
  local kind
  if not sawFirst() then
    kind = Grottoes.POKEMON
  else
    local a = random(5)
    if a == 0 then kind = Grottoes.POKEMON
    elseif a % 2 == 1 then kind = Grottoes.ITEM
    else kind = Grottoes.HIDDEN_ITEM end
  end
  if kind == Grottoes.POKEMON then
    setSawFirst()
    local slot = Grottoes.entry(data.mons, random) or 0
    local mon = grotto.mons and grotto.mons[slot + 1] or {}
    return { type = kind, species = mon.species, form = mon.form }
  end
  if kind == Grottoes.ITEM then
    local item = Grottoes.entry(data.items, random)
    if item == "ITEM_FROM_MEM" then item = grotto.item end
    return { type = kind, item = item }
  end
  return { type = kind, item = Grottoes.entry(data.hiddenItems, random) }
end

-- The whole special: the daily reset, the kept content or a new roll.
-- Returns the content type for hScriptVar, and the grotto's row.
function Grottoes.initialize(st, data, today, random, sawFirst, setSawFirst)
  local id = st.current
  local grotto = data.grottoes and id and data.grottoes[id]
  if not grotto then return Grottoes.UNDEFINED, nil end
  if st.day ~= today then
    st.contents = {}
    st.day = today
  end
  local content = st.contents[id]
  if not (content and content.type and content.type ~= Grottoes.UNDEFINED) then
    content = Grottoes.roll(data, id, random, sawFirst, setSawFirst)
    st.contents[id] = content
  end
  return content and content.type or Grottoes.UNDEFINED, grotto
end

function Grottoes.current(st)
  return st and st.current and st.contents[st.current] or nil
end

-- --------------------------------------------------------------- the cart

local function mathRandom(n) return math.random(0, n - 1) end
Grottoes.random = mathRandom

function Grottoes.apply(mod, cache, Log)
  local ok, encounters = pcall(cache.data, cache, "encounters")
  local data = ok and encounters and encounters.hiddenGrottoes
  if not (data and data.grottoes) then
    Log.say("hidden grottoes: none in the cache")
    return false
  end
  local polishedPokemon = cache:data("pokemon") or {}
  local polishedItems = cache:data("items") or {}
  local baseLevels = encounters.badgeBaseLevels or {}
  local runtime = (MODULE or ""):gsub("Grottoes$", "")
  local Specials = require(runtime .. "Specials")
  local Encounters = require(runtime .. "Encounters")
  local Identity = require(runtime .. "battle.Identity")

  local function game() return mod.game end
  local function save() local g = game() return g and g.save end
  local function world() local g = game() return g and g.world end
  local function answer(vm, v) vm.scriptVar = v end
  -- The grotto's leaves take the colours of the map it was entered from.
  require(runtime .. "MapPalettes").grottoEntrance = function()
    local st = Grottoes.state(save())
    return st and st.backMap
  end
  -- The item's number in Polished's own numbering, as the cartridge leaves
  -- it in hScriptVar: the cart's items past 255 (Mulch is 288) do not fit
  -- the byte, so the script's ITEM_FROM_MEM and USE_SCRIPT_VAR rows get the
  -- number written in, and ScriptLink translates it as any item operand.
  local function itemIndex(id)
    local def = id and polishedItems[id]
    return type(def) == "table" and def.index or 0
  end
  local grottoItem = nil
  local function badges()
    local player = save() and save().player
    local n = 0
    for _, set in ipairs({ player and player.badges, player and player.kantoBadges }) do
      for _, has in pairs(set or {}) do if has then n = n + 1 end end
    end
    return n
  end

  Specials.HANDLERS.InitializeHiddenGrotto = function(vm)
    local st = Grottoes.state(save())
    if not st then return answer(vm, Grottoes.UNDEFINED) end
    local events = vm.events
    local kind, grotto = Grottoes.initialize(st, data, GameClock.today(), Grottoes.random,
      function() return events and events:get(Grottoes.SAW_FIRST) end,
      function() if events then events:set(Grottoes.SAW_FIRST, true) end end)
    local w = world()
    if grotto and w and st.backMap then
      w.backupWarp = { map = st.backMap, warp = grotto.warp }
    end
    answer(vm, kind)
  end
  Specials.HANDLERS.GetHiddenGrottoContents = function(vm)
    local content = Grottoes.current(Grottoes.state(save()))
    grottoItem = content and content.item and itemIndex(content.item) or 0
    answer(vm, grottoItem)
  end
  Specials.HANDLERS.EmptiedHiddenGrotto = function()
    local st = Grottoes.state(save())
    -- Only the type byte changes: the species stays, and the script's
    -- `loadgrottomon` right after the special still reads it.
    if st and st.current then
      local kept = {}
      for k, v in pairs(st.contents[st.current] or {}) do kept[k] = v end
      kept.type = Grottoes.EMPTY
      st.contents[st.current] = kept
    end
  end

  -- The battle's mon: its hidden ability, never shiny (Stats.roll's
  -- "grotto" battle type), for the one wild mon `loadgrottomon` set up.
  local pending = false
  local rollContext = Patch.original(Identity, "rollContext")
  Patch.wrap(Identity, "rollContext", function(species, opts, ...)
    local ctx = rollContext(species, opts, ...)
    if pending and type(ctx) == "table" then
      pending = false
      ctx.wild = true
      ctx.battleType = "grotto"
    end
    return ctx
  end)
  mod.events:on("battle.ended", function() pending = false end)

  mod.hooks:wrap("script.command", function(nextFn, ctx, op, args, cmd)
    local vm = ctx and ctx.vm
    if op == "callasm" and vm then
      local name = Grottoes.ASM[Addresses.far(args or (cmd and cmd.args))]
      if name == "StoreCurHiddenGrotto" then
        local st = Grottoes.state(save())
        if st then st.current = vm.scriptVar end
        return nil
      elseif name == "BackupMap" then
        local st = Grottoes.state(save())
        local w = world()
        if st and w and w.map then st.backMap = w.map.id end
        return nil
      end
    elseif grottoItem and cmd and (op == "giveitem" and cmd.item == 0xff or op == "getitemname" and cmd.item == 0) then
      -- GetHiddenGrottoContents' item, written in (see itemIndex above).
      local row = {}
      for k, v in pairs(cmd) do row[k] = v end
      row.item = grottoItem
      row.args = { grottoItem, (cmd.args or {})[2] }
      if op == "giveitem" then grottoItem = nil end
      return nextFn(ctx, op, row.args, row)
    elseif op == "loadgrottomon" and vm then
      local content = Grottoes.current(Grottoes.state(save()))
      local grotto = data.grottoes[Grottoes.state(save()).current or 0]
      local mon = content and content.species and polishedPokemon[content.species]
      if not (grotto and mon and mon.index) then return nil end
      local level = Encounters.level(grotto.level, badges(), baseLevels)
      nextFn(ctx, "cry", nil, { op = "cry", id = mon.index })
      pending = true
      -- The grotto's form: `dp EKANS, ARBOK_JOHTO_FORM`; a mon
      -- with no form named rolls one as any wild mon does.
      Forms.pend(content.species, content.form or nil)
      return nextFn(ctx, "loadwildmon", nil, { op = "loadwildmon", species = mon.index, level = level })
    elseif op == "loadvar" and cmd and cmd.args and pending then
      local var = cmd.var or cmd.args[1]
      local value = cmd.value or cmd.args[2]
      if var == Grottoes.VAR_BATTLETYPE and value == Grottoes.BATTLETYPE_GROTTO then
        local row = {}
        for k, v in pairs(cmd) do row[k] = v end
        row.value, row.args = Grottoes.BATTLETYPE_NORMAL, { var, Grottoes.BATTLETYPE_NORMAL }
        return nextFn(ctx, op, row.args, row)
      end
    end
    return nextFn(ctx, op, args, cmd)
  end, HookOrder.of("script.command", "Grottoes"))

  -- SPRITE_GROTTO_MON: the content's mon as its icon (GetMonSprite.GrottoMon).
  local World = require("src.world.gen2.World")
  local okUi, ui = pcall(cache.data, cache, "summary_ui")
  ui = okUi and ui or {}
  local okC, consts = pcall(cache.data, cache, "constants")
  local colors = { owPals = ui.overworldIconPals, owLights = ui.overworldIconLights,
    owOrder = okC and consts and consts.owPaletteOrder }
  local paint = require(runtime .. "MonIconObjects").paint
  local grottoDefs = {}
  local resolveSprite = Patch.original(World, "resolveSprite")
  Patch.wrap(World, "resolveSprite", function(self, sprite, ...)
    if sprite == Grottoes.SPRITE then
      local content = Grottoes.current(Grottoes.state(self.game and self.game.save))
      if not (content and content.type == Grottoes.POKEMON and content.species) then return nil end
      local def = self:breedmonSpriteDef(content.species)
      if not def then return nil end
      -- GetOverworldMonIconPalette: the mon's own colours (the engine's
      -- breedmon sprite is always PAL_OW_RED, as Crystal's Day Care mons).
      if not grottoDefs[content.species] then
        local copy = {}
        for k, v in pairs(def) do copy[k] = v end
        paint(copy, colors, content.species, false)
        grottoDefs[content.species] = copy
      end
      return grottoDefs[content.species]
    end
    return resolveSprite(self, sprite, ...)
  end)

  Log.say("hidden grottoes: %d, with Polished's contents", #data.grottoes)
  return true
end

return Grottoes
