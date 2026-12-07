-- Polished's script commands on Crystal's script VM.
--
-- The engine's VM (src/script/gen2/Vm.lua) runs the cache's rows by op name
-- and hands every row to the public `script.command` hook first.  A link on
-- that hook can rewrite a row's operands on the way down, run other
-- commands through the `next` it receives, or answer a command itself
-- without calling `next`.  The link here does all three, and copies no VM
-- code:
--
--   * Polished's shorthands, as the commands they stand for (the spike's
--     50-line link, docs/dev/cart-spike.md): the forward jumps, the
--     text forms, the fused test-and-text forms, and `continue`, the
--     cache's own link between the lists it split at a label.
--   * `VAR_*` ids by name (`readvar`, `writevar`, `loadvar`): Polished
--     dropped DEXCAUGHT, DEXSEEN and BT_WIN_STREAK, so from BADGES on its
--     numbers are lower than Crystal's.  VAR_TIMEOFDAY, which Polished
--     counts with EVE, and Polished's own four variables are answered here.
--   * `checktime` on Polished's period bits (EVE is 8).
--   * Movement steps: Polished's bytes $00-$59 are Crystal's; $5a-$67
--     (run, fast and stairs steps, the Exeggutor shake, the paired step) are
--     Polished's own.  `steps` gives them as the nearest Crystal step.  The
--     movement lists in scripts.lua are translated once at load
--     (translateMovements); `applyonemovement` goes through the same table.
--   * The Polished-only commands the house, town and lab scripts use,
--     measured with cart/tests/vm_probe.lua limited to those
--     four maps: `givespecialitem` (Mom's Pokegear) and `setval16`.
--   * Since phase 3: species, items, key items, TMs/HMs and marts by name
--     (below).  Other Polished-only commands still reach the VM's unknown
--     arm.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local GiftBox = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "GiftBox")
local ScriptLink = {}
local cutTreeAnim = ((...) or "cart.runtime."):match("^(.-runtime%.)") .. "CutTreeAnim"
local TEACHABLES = ((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Teachables"

-- ---------------------------------------------------------------- shorthands

local function seq(...)
  local names = { ... }
  return function(next, ctx, args, cmd)
    for _, name in ipairs(names) do
      if name == "end" then return "end" end
      local jump = next(ctx, name, args, cmd)
      if jump == "end" then return "end" end
    end
  end
end

local function when(test, body)
  return function(next, ctx, args, cmd)
    if test(ctx.vm.scriptVar or 0) then return body(next, ctx, args, cmd) or "end" end
  end
end

local function isTrue(v) return v ~= 0 end
local function isFalse(v) return v == 0 end

local OPENED = seq("writetext", "waitbutton", "closetext", "end")

ScriptLink.SHORTHANDS = {
  -- The cache split each list at the target of a forward jump and named the
  -- rest, so a forward jump is a plain jump, and `continue` is an sjump.
  iftruefwd = seq("iftrue"), iffalsefwd = seq("iffalse"),
  ifequalfwd = seq("ifequal"), ifnotequalfwd = seq("ifnotequal"),
  sjumpfwd = seq("sjump"), continue = seq("sjump"),
  -- text with the pointer inline (the cache resolved it to a key)
  writethistext = seq("writetext"), jumpthistext = seq("jumptext"),
  jumpthistextfaceplayer = seq("jumptextfaceplayer"),
  -- the text forms
  showtext = seq("opentext", "writetext", "waitbutton", "closetext"),
  showtextfaceplayer = seq("faceplayer", "opentext", "writetext", "waitbutton", "closetext"),
  jumpopenedtext = OPENED, jumpthisopenedtext = OPENED,
  endtext = seq("closetext", "end"), waitendtext = seq("waitbutton", "closetext", "end"),
  -- the fused test-and-text forms
  iftrue_jumptext = when(isTrue, seq("jumptext")),
  iffalse_jumptext = when(isFalse, seq("jumptext")),
  iftrue_jumptextfaceplayer = when(isTrue, seq("jumptextfaceplayer")),
  iffalse_jumptextfaceplayer = when(isFalse, seq("jumptextfaceplayer")),
  iftrue_jumpopenedtext = when(isTrue, OPENED),
  iffalse_jumpopenedtext = when(isFalse, OPENED),
  iftrue_endtext = when(isTrue, seq("closetext", "end")),
  iffalse_endtext = when(isFalse, seq("closetext", "end")),
}

-- ---------------------------------------------------------------- variables

-- Polished's VAR_* numbers (constants/script_constants.asm in Polished's
-- disassembly) by name, and Crystal's for the same name.
ScriptLink.POLISHED_VARS = {
  [0x00] = "STRINGBUFFER2", [0x01] = "PARTYCOUNT", [0x02] = "BATTLERESULT",
  [0x03] = "BATTLETYPE", [0x04] = "TIMEOFDAY", [0x05] = "BADGES",
  [0x06] = "MOVEMENT", [0x07] = "FACING", [0x08] = "HOUR", [0x09] = "WEEKDAY",
  [0x0a] = "MAPGROUP", [0x0b] = "MAPNUMBER", [0x0c] = "UNOWNCOUNT",
  [0x0d] = "ENVIRONMENT", [0x0e] = "BOXSPACE", [0x0f] = "CONTESTMINUTES",
  [0x10] = "XCOORD", [0x11] = "YCOORD", [0x12] = "SPECIALPHONECALL",
  [0x13] = "KURT_APRICORNS", [0x14] = "CALLERID", [0x15] = "BLUECARDBALANCE",
  [0x16] = "BUENASPASSWORD", [0x17] = "KENJI_BREAK", [0x18] = "PKMN_JOURNALS",
  [0x19] = "TRAINER_STARS", [0x1a] = "LANDMARK", [0x1b] = "PLAYERGENDER",
}
ScriptLink.CRYSTAL_VARS = {
  STRINGBUFFER2 = 0x00, PARTYCOUNT = 0x01, BATTLERESULT = 0x02,
  BATTLETYPE = 0x03, TIMEOFDAY = 0x04, DEXCAUGHT = 0x05, DEXSEEN = 0x06,
  BADGES = 0x07, MOVEMENT = 0x08, FACING = 0x09, HOUR = 0x0a, WEEKDAY = 0x0b,
  MAPGROUP = 0x0c, MAPNUMBER = 0x0d, UNOWNCOUNT = 0x0e, ENVIRONMENT = 0x0f,
  BOXSPACE = 0x10, CONTESTMINUTES = 0x11, XCOORD = 0x12, YCOORD = 0x13,
  SPECIALPHONECALL = 0x14, BT_WIN_STREAK = 0x15, KURT_APRICORNS = 0x16,
  CALLERID = 0x17, BLUECARDBALANCE = 0x18, BUENASPASSWORD = 0x19,
  KENJI_BREAK = 0x1a,
}
-- SFX_KEY_ITEM in Crystal's effect order (Polished's is one higher), the
-- fallback when the cache names no Sfx_KeyItem.
ScriptLink.SFX_KEY_ITEM = 0x91

-- Polished's wTimeOfDay numbers.
ScriptLink.PERIOD_NUMBER = { MORN = 0, DAY = 1, NITE = 2, EVE = 3 }
ScriptLink.PERIOD_BIT = { MORN = 1, DAY = 2, NITE = 4, EVE = 8 }

-- ---------------------------------------------------------------- movement

-- Polished's own step bytes as the nearest Crystal step.  Run, fast and
-- stairs steps are walked; the Exeggutor shake is a one-frame sleep.
local STEP, SLEEP_1 = 0x0c, 0x3e
ScriptLink.STEPS = {
  [0x5a] = STEP, [0x5b] = STEP + 1, [0x5c] = STEP + 2, [0x5d] = STEP + 3, -- run_step
  [0x5e] = STEP, [0x5f] = STEP + 1, [0x60] = STEP + 2, [0x61] = STEP + 3, -- fast_step
  [0x62] = STEP, [0x63] = STEP + 1, [0x64] = STEP + 2, [0x65] = STEP + 3, -- stairs_step
  [0x66] = SLEEP_1,                                                     -- exeggutor_shake
  [0x67] = STEP + 3,                                                    -- paired_step_right
}
-- step_sleep ($46) and step_shake ($55) take a parameter byte, which is
-- not a step and is not translated.
local WITH_PARAM = { [0x46] = true, [0x55] = true }

-- Translates one movement list in place; returns how many bytes changed.
function ScriptLink.translateSteps(bytes)
  local changed, i = 0, 1
  while bytes[i] do
    local b = bytes[i]
    if WITH_PARAM[b] then
      i = i + 2
    else
      local to = ScriptLink.STEPS[b]
      if to then bytes[i] = to; changed = changed + 1 end
      i = i + 1
    end
  end
  return changed
end

function ScriptLink.translateMovements(movements)
  local lists, bytes = 0, 0
  for _, list in pairs(movements or {}) do
    if type(list) == "table" then
      local n = ScriptLink.translateSteps(list)
      if n > 0 then lists, bytes = lists + 1, bytes + n end
    end
  end
  return lists, bytes
end

-- ---------------------------------------------------------------- the link

local function copyRow(cmd, fields)
  local row = {}
  for k, v in pairs(cmd or {}) do row[k] = v end
  for k, v in pairs(fields) do row[k] = v end
  return row
end

-- Polished's effect id as an id in `order` (the engine's sfxOrder,
-- Audio.sfxOrder), by label; nil when the id has no label there.
function ScriptLink.sfxId(polishedId, polishedOrder, order)
  local name = polishedOrder and polishedOrder[(polishedId or 0) + 1]
  if not name then return nil end
  for i, other in ipairs(order or {}) do
    if other == name then return i - 1 end
  end
end

-- Polished's routines a `callasm` reaches that the cart answers, by
-- bank * $10000 + address (polishedcrystal-3.2.3.sym).  The engine's
-- callasm is a no-op that leaves wScriptVar alone, so without these a
-- script's test after the call reads a stale value.
ScriptLink.ASM = {
  [0x0351fc] = "HasCutAvailable", -- AskCutTreeScript, the cut trees
  [0x1c69b6] = "Kurt1.CheckHaveAnyApricorns", -- KurtsHouse.asm
  [0x234080] = "FadeInPalettes", -- Route36NationalParkGate.asm, after the judging's fade to black
  -- The S.S. Aqua's captain's cabin and Lt. Surge's gym.
  [0x23407c] = "FadeInPalettes_EnableDynNoApply", -- FastShipCabins_SE_SSE_CaptainsCabin.asm
  [0x3e78bd] = "DisableDynPalUpdates", -- the same scene
  [0x000afe] = "SetBlackObjectPals", -- the same scene
  [0x1074d6] = "SampleVermilionGymTrashCans", -- VermilionGym.asm
  [0x107541] = "CheckVermilionGymTrashCan", -- VermilionGym.asm
  -- The game designer's diploma (CeladonMansion3F.asm).
  [0x034397] = "Diploma",
  -- Route 19's rocks (AskRockSmashScript, RockSmashScript).
  [0x034fee] = "HasRockSmash",
  [0x034d88] = "PrepareOverworldMove",
  -- Script_CutTree and AutoCutTreeScript: the tree splits (CutTreeAnim.lua).
  [0x0348a2] = "CutDownTree",
  -- RockSmashScript's mon (engine/events/treemons.asm).
  [0x2e4441] = "RockMonEncounter",
  -- And its item when no mon came out (the same file).
  [0x2e43e0] = "RockItemEncounter",
  -- The Great Tree of Cherrygrove Bay (CherrygroveBay.asm): which lures the
  -- bag holds, and the menu that picks one (engine/events/lures.asm).
  [0x784000] = "CheckForLures",
  [0x78402f] = "SetUpLureMenu",
}

-- CheckForLures' bits in hScriptVar, and SetUpLureMenu's answers: the lure's
-- row here (1 Harsh, Moltres; 2 Potent, Articuno; 3 Malign, Zapdos), or 0
-- when B closes the menu.
ScriptLink.LURES = { "HARSH_LURE", "POTENT_LURE", "MALIGN_LURE" }

-- CheckForLures: bit n - 1 set for each LURES[n] the bag holds.  `has(id)`
-- answers whether the bag holds the item.
function ScriptLink.lureMask(has)
  local mask = 0
  for i, id in ipairs(ScriptLink.LURES) do
    if has(id) then mask = mask + 2 ^ (i - 1) end
  end
  return mask
end

-- SetUpLureMenu's rows for a CheckForLures mask, in LURES' order (its
-- WhichLures table): { n = the answer, id = the item }.
function ScriptLink.lureRows(mask)
  local rows = {}
  for i, id in ipairs(ScriptLink.LURES) do
    if math.floor((mask or 0) / 2 ^ (i - 1)) % 2 == 1 then rows[#rows + 1] = { n = i, id = id } end
  end
  return rows
end

-- RockItems (data/items/rock_items.asm): RockItemEncounter's `call Random`
-- (0-255) walked down the chance column until it borrows.  The weights sum
-- to 256, so the table's -1 is never reached; NO_ITEM's band is 206-255.
ScriptLink.ROCK_ITEMS = {
  { 1, "HELIX_FOSSIL" }, { 1, "DOME_FOSSIL" }, { 1, "OLD_AMBER" }, { 1, "BIG_NUGGET" },
  { 2, "RARE_BONE" }, { 4, "NUGGET" }, { 6, "STAR_PIECE" }, { 12, "BIG_PEARL" },
  { 18, "STARDUST" }, { 24, "HARD_STONE" }, { 24, "SOFT_SAND" }, { 48, "PEARL" },
  { 64, "BRICK_PIECE" }, { 50, false },
}

-- The item a roll of 0-255 finds in a smashed rock, or nil for none.
function ScriptLink.rockItem(roll)
  local left = roll or 0
  for _, row in ipairs(ScriptLink.ROCK_ITEMS) do
    left = left - row[1]
    if left < 0 then return row[2] or nil end
  end
  return nil
end

-- wTempWildMonSpecies in polishedcrystal-3.2.3.sym (01:d234): RockSmashScript
-- reads RockMonEncounter's mon back from there with `readmem`.  The engine
-- answers that read at Crystal's address (01:d22e), so the cart moves it.
ScriptLink.TEMP_WILD_MON_SPECIES = 0xd234

-- HasCutAvailable (engine/events/overworld.asm): a party mon (not an egg)
-- knows Cut, or the HM is in the bag and one can learn it (Polished's
-- CheckPartyMove); and the Hive Badge.  True when Cut can be used.
function ScriptLink.canCut(save, pokemon, hasBadge)
  if not (save and hasBadge and hasBadge(save, "HIVE")) then return false end
  local hm = (save.inventory and save.inventory.HM_CUT or 0) > 0
  for _, mon in ipairs(save.party or {}) do
    if not (mon.egg or mon.isEgg) then
      for _, move in ipairs(mon.moves or {}) do
        if (type(move) == "table" and move.id or move) == "CUT" then return true end
      end
      local okT, Teachables = pcall(require, TEACHABLES)
      local def = hm and pokemon and (okT and Teachables.defFor(pokemon, mon) or pokemon[mon.species])
      for _, m in ipairs(def and def.tmhm or {}) do
        if m == "CUT" then return true end
      end
    end
  end
  return false
end

-- The engine flag `givebadge n` sets: Johto 0-7, Kanto $10-$17.
function ScriptLink.badgeFlag(n)
  if n >= 0x10 then n = n - 0x08 end
  return n + 0x21
end

-- wCurBadge for `givebadge n`: Johto 0-7, Kanto ($10-$17) 8-15.
function ScriptLink.badgeIndex(n)
  if n >= 0x10 then return n - 0x08 end
  return n
end

-- GiveBadgeScript's line for `givebadge n`, or nil without the text or the
-- name.  `names` is summary_ui's badgeNames (badge i is row i + 1).
function ScriptLink.badgeLine(romText, names, n)
  local text = type(romText) == "table" and romText._ReceivedTheBadgeText
  local name = type(names) == "table" and names[ScriptLink.badgeIndex(n) + 1]
  if type(text) ~= "string" or type(name) ~= "string" then return nil end
  return (text:gsub("{DONE}", ""):gsub("{STRBUF}", function() return name end))
end

-- A Polished sound effect's id by its label ("Sfx_GetBadge": its row in
-- audio.sfxOrder, from 0), or nil.
function ScriptLink.sfxIndex(order, label)
  for i, name in ipairs(order or {}) do
    if name == label then return i - 1 end
  end
end

-- Object ids in scripts.  Polished's `object_const_def` starts at 1 (the
-- map's first object_event is 1), Crystal's at 2, and the engine finds an
-- object as id - 1 into the map's list (World:disappearObject).  Read as
-- Crystal's, every Polished operand named the object before it: Lyra's
-- walk at the lab door moved the rival, and Lyra never appeared (gpicart,
-- 2026-11-03).  0 is the player in both, and $F0 and up are the special
-- ids (LAST_TALKED $FE, -1), the same in both: those stay.  The fields
-- each op carries its ids in, and their operand positions:
ScriptLink.OBJECT_OPERANDS = {
  appear = { { "object", 1 } }, disappear = { { "object", 1 } },
  applymovement = { { "object", 1 } }, applyonemovement = { { "object", 1 } },
  turnobject = { { "object", 1 } }, moveobject = { { "object", 1 } },
  setlasttalked = { { "object", 1 } }, showemote = { { "object", 2 } },
  faceobject = { { "a", 1 }, { "b", 2 } }, follow = { { "a", 1 }, { "b", 2 } },
  setmapobjectmovedata = { { "object", 1 } }, setmapobjectpal = { { "object", 1 } },
}

function ScriptLink.objectId(n)
  if type(n) ~= "number" or n == 0 or n >= 0xF0 then return n end
  return n + 1
end

-- A copy of the row and its operands with Crystal's object ids.
function ScriptLink.renumberObjects(op, cmd, args)
  local row = {}
  for k, v in pairs(cmd) do row[k] = v end
  local newArgs = {}
  for i, v in ipairs(args or cmd.args or {}) do newArgs[i] = v end
  for _, slot in ipairs(ScriptLink.OBJECT_OPERANDS[op]) do
    local field, pos = slot[1], slot[2]
    local polished = cmd[field]
    if polished == nil then polished = newArgs[pos] end
    local crystal = ScriptLink.objectId(polished)
    if cmd[field] ~= nil then row[field] = crystal end
    if newArgs[pos] ~= nil then newArgs[pos] = crystal end
  end
  row.args = newArgs
  return row, newArgs
end

-- A `usestonetable` row list in the engine's queue shape.  The object is
-- Polished's (a map's objects counted from 1); the engine's queue names the
-- cart's ids, counted from 2 like every object operand (ScriptLink.objectId).
function ScriptLink.stoneRows(cmd)
  local rows = {}
  for _, row in ipairs(cmd and cmd.stones or {}) do
    if row.warp and row.object and row.scriptKey then
      rows[#rows + 1] = { warp = row.warp, object = ScriptLink.objectId(row.object), script = row.scriptKey }
    end
  end
  return rows
end

-- GivePoke's special move (engine/pokemon/move_mon.asm): into the first
-- empty move slot, or over the first move when all four are taken, with
-- the move's full PP.
function ScriptLink.addSpecialMove(mon, id, pp)
  mon.moves = mon.moves or {}
  local slot = #mon.moves < 4 and #mon.moves + 1 or 1
  mon.moves[slot] = { id = id, pp = pp or 0, maxPp = pp or 0 }
  return slot
end

-- The engine's queue entry for a map whose MAPCALLBACK_STONETABLE runs
-- `usestonetable` (World:extractedCmdQueue's shape), or nil.
function ScriptLink.stoneTableEntry(world, kind)
  local key = world.mapCallbackScript and world:mapCallbackScript("MAPCALLBACK_STONETABLE")
  for _, cmd in ipairs(key and world.scripts and world.scripts[key] or {}) do
    if cmd.op == "usestonetable" then
      local rows = ScriptLink.stoneRows(cmd)
      if #rows > 0 then
        return { kind = kind, rows = rows, mapId = world.map and world.map.id, extracted = true }
      end
    end
  end
  return nil
end

-- `env` gives the link what it reads besides the row:
--   period()        Polished's period now ("MORN", "DAY", "EVE", "NITE")
--   world()         the World, or nil
--   names           the cache's names.lua (specialItems)
--   romText         the cache's rom_text.lua
--   items           the engine's item table (game.data.items)
--   engineItems(), pokemon()   the engine's items and species, read late
--   polishedPokemon the cache's pokemon.lua
--   itemNumbering   Items.numbering: Polished's item, key item and machine
--                   numbers -> engine ids
--   itemsModule, marts()   the cart's Items module and game.data.gen2Marts
--   pokedexFlag     Polished's number for ENGINE_POKEDEX
--   polishedSpecialCalls  Polished's SPECIALCALL_* names, by id + 1
--   engineSpecialCalls    the engine's { name -> id } (Phone.SPECIALCALL)
--   cmdQueue        the engine's CmdQueue module (usestonetable)
--   polishedSfxOrder  Polished's SFX_* labels, by id + 1 (playsound)
--   badgeNames      summary_ui's badgeNames (givebadge's line)
--   engineAudio()   game.data.audio, read late (its sfxOrder)
--   hasBadge(save, name)  FieldMoves.hasBadge (callasm HasCutAvailable)
--   specials        the cart's Specials module (`special` by name)
--   note(fmt, ...)  a log line, once per distinct message
-- ScriptLink.new's first handlers: variables, the clock, one-step movements,
-- 16-bit values and special items.
function ScriptLink.ownCore(K)
  local env, OWN, answer, readPolishedOnly = K.env, K.OWN, K.answer, K.readPolishedOnly
  local giftChecks = {}
  local function variable(next, ctx, op, args, cmd)
    local polished = cmd.var or (args and args[1]) or 0
    local name = ScriptLink.POLISHED_VARS[polished]
    local crystal = name and ScriptLink.CRYSTAL_VARS[name]
    if op == "readvar" and (name == "TIMEOFDAY" or not crystal) then
      answer(ctx, readPolishedOnly(name))
      return nil
    end
    if not crystal then
      env.note("%s of Polished's VAR %s dropped", op, tostring(name or polished))
      return nil
    end
    local newArgs = args
    if args and args[1] ~= nil then
      newArgs = {}
      for i, v in ipairs(args) do newArgs[i] = v end
      newArgs[1] = crystal
    end
    local row = copyRow(cmd, { var = crystal, args = newArgs })
    local result = next(ctx, op, newArgs, row)
    -- A gift's own party check (Bill's Eevee): a box with room is room.
    if op == "readvar" and name == "PARTYCOUNT" then
      local world = env.world and env.world()
      local game = world and world.game
      if game and GiftBox.passes(giftChecks, game.data and game.data.gen2Scripts, cmd, game.save) then
        answer(ctx, GiftBox.PARTY_SIZE - 1)
      end
    end
    return result
  end
  OWN.readvar, OWN.writevar, OWN.loadvar = variable, variable, variable

  function OWN.checktime(_, ctx, _, args, _cmd)
    local mask = (args and args[1]) or 0
    local bit = ScriptLink.PERIOD_BIT[env.period()] or 0
    answer(ctx, (bit ~= 0 and math.floor(mask / bit) % 2 == 1) and 1 or 0)
  end

  function OWN.applyonemovement(next, ctx, _, args, cmd)
    local bytes = {}
    for i, b in ipairs(cmd.steps or {}) do bytes[i] = b end
    if bytes[#bytes] ~= 0x47 then bytes[#bytes + 1] = 0x47 end
    ScriptLink.translateSteps(bytes)
    local key = "cart:one:" .. table.concat(bytes, ",")
    ctx.vm.movements[key] = bytes
    local row = { op = "applymovement", object = cmd.object, movement = key,
      args = { cmd.object or (args and args[1]) or 0 } }
    return next(ctx, "applymovement", row.args, row)
  end

  -- Script_setval16: the low byte is wScriptVar; the high byte goes to
  -- hScriptVar+1, which only Polished's 16-bit specials read.
  function OWN.setval16(_, ctx, _, args)
    answer(ctx, (args and args[1]) or 0)
    ctx.vm.cartScriptVarHigh = (args and args[2]) or 0
  end

  -- Script_givespecialitem: the item's name into the string buffer, then
  -- GiveSpecialItemScript (_GotTheItemText, SFX_ITEM, waitsfx).  Pokegear,
  -- map card and the rest are engine flags the script sets itself after.
  function OWN.givespecialitem(next, ctx, _, args)
    local n = (args and args[1]) or 0
    local names = env.names and env.names.specialItems or {}
    local vm = ctx.vm
    vm:setStringBuffer(names[n] or "?")
    vm:showRaw(env.romText and env.romText._GotTheItemText or "{PLAYER} received\n{STRBUF}.")
    next(ctx, "playsound", { 0x01 }, { op = "playsound", id = 0x01, args = { 0x01 } })
    next(ctx, "waitsfx", {}, { op = "waitsfx" })
  end
end

-- ScriptLink.new's handlers that renumber: species and items by name,
-- machines, and the Pokedex's engine flag.
function ScriptLink.ownNumbers(K)
  local env, link, OWN, answer = K.env, K.link, K.OWN, K.answer
  -- Species by name.  The extractor already reads
  -- Polished's two-byte `dp` operands into `cmd.species` (its own index,
  -- 1-291); the engine gave the species it did not have the next free
  -- indices, so an operand past Crystal's 251 is renumbered through the
  -- name.  Resolved on first use, after the registries are in.
  local speciesMap
  function link.species(n)
    if n == nil then return nil end
    if not speciesMap then
      speciesMap = {}
      local engine = env.pokemon and env.pokemon() or {}
      for id, mon in pairs(env.polishedPokemon or {}) do
        if type(mon) == "table" and mon.index then
          local def = engine[id]
          speciesMap[mon.index] = type(def) == "table" and def.index or false
        end
      end
    end
    local mapped = speciesMap[n]
    if mapped == nil then return n end -- not a species Polished numbers (0, a variable)
    return mapped or nil
  end

  -- Items by name.  Polished numbers items, key items and
  -- machines in three spaces (Items.lua); `env.itemNumbering` maps each
  -- to an engine id, and the engine's items give the index the VM reads.
  local numbering = env.itemNumbering or { regular = {}, key = {}, machine = {} }
  local function indexOf(id)
    local items = env.engineItems and env.engineItems() or env.items or {}
    local def = id and items[id]
    return type(def) == "table" and def.index or nil
  end
  K.indexOf = indexOf
  function link.item(n)
    if not n or n == 0 then return 0 end
    local id = numbering.regular[n]
    return indexOf(id), id
  end
  function link.keyItem(n)
    local id = numbering.key[n]
    return indexOf(id), id
  end
  function link.machine(n)
    local id = numbering.machine[n]
    return indexOf(id), id
  end

  local ITEM_FROM_MEM = 0xff
  local GIVES = { giveitem = true, verbosegiveitem = true, verbosegiveitemvar = true }

  -- Runs `op` (a Crystal item command) on the engine's index for Polished's
  -- item `n` in `space`.  An item the engine lacks is a note, and the
  -- command answers FALSE.
  local function itemRow(next, ctx, op, cmd, space, n, quantity)
    local index, id = link[space](n)
    if not index then
      env.note("%s %s: not an item in the engine", op, tostring(id or n))
      answer(ctx, 0)
      return nil
    end
    local args = { index }
    local row = copyRow(cmd, { op = op, item = index, args = args })
    if op == "verbosegiveitemvar" then
      -- The variable is Polished's VAR_* number (VAR_KURT_APRICORNS is
      -- $13 there, $16 in Crystal).
      local var = cmd.var or (cmd.args and cmd.args[2]) or 0
      local name = ScriptLink.POLISHED_VARS[var]
      args[2] = name and ScriptLink.CRYSTAL_VARS[name] or var
      row.var = args[2]
    elseif op == "getitemname" then
      args[2] = cmd.buffer or (cmd.args and cmd.args[2]) or 0
    elseif op ~= "checkitem" then
      row.quantity = quantity or cmd.quantity or (cmd.args and cmd.args[2]) or 1
      args[2] = row.quantity
    end
    return next(ctx, op, args, row)
  end

  -- The engine runs scripts of its own through the same VM and hook: the
  -- item ball and hidden item pickups (src/world/gen2/HiddenItems.lua), the
  -- bike shop.  Their rows already hold engine indices and carry no `args`;
  -- every row from the cache carries the operand bytes in `args`.  So only
  -- rows with `args` are Polished's to renumber.
  local function itemCommand(next, ctx, op, args, cmd)
    if cmd.args == nil then return next(ctx, op, args, cmd) end
    local n = cmd.item or (args and args[1]) or 0
    local pending = link.pendingItem
    if pending and (n == ITEM_FROM_MEM and GIVES[op] or n == 0 and op == "getitemname") then
      if op ~= "getitemname" then link.pendingItem = nil end
      local rowArgs = { pending, (cmd.args or {})[2] }
      return next(ctx, op, rowArgs, copyRow(cmd, { op = op, item = pending, args = rowArgs }))
    end
    if n == ITEM_FROM_MEM and GIVES[op] then return next(ctx, op, args, cmd) end
    -- An item maniac's `readmem wCurItem` / `takeitem ITEM_FROM_MEM`: the
    -- item Special_ChooseItem left (Specials.lua, ItemManiacs.lua).
    if n == ITEM_FROM_MEM and op == "takeitem" then
      local state = env.specials and env.specials.state
      local chosen = state and state.chosenItem
      local index = chosen and indexOf(chosen.id)
      if index then
        state.chosenItem = nil
        local rowArgs = { index, (cmd.args or {})[2] or 1 }
        return next(ctx, op, rowArgs, copyRow(cmd, { item = index, args = rowArgs }))
      end
    end
    return itemRow(next, ctx, op, cmd, "item", n)
  end
  for _, op in ipairs({ "giveitem", "verbosegiveitem", "verbosegiveitemvar", "takeitem",
      "checkitem", "getitemname" }) do
    OWN[op] = itemCommand
  end

  -- Item numbers made by arithmetic: the Department Store
  -- 5F twin's daily Berry is `random NUM_BERRIES`, `addval FIRST_BERRY`,
  -- then `getitemname USE_SCRIPT_VAR` and `verbosegiveitem ITEM_FROM_MEM`,
  -- which read the script variable as an item.  The sum is Polished's
  -- number, so it is turned into the engine's index right there.  No other
  -- script adds FIRST_BERRY.
  local firstBerry
  local function findFirstBerry()
    if firstBerry == nil then
      firstBerry = false
      for n, id in pairs(numbering.regular or {}) do
        -- Cheri Berry, under the engine's name for it (Items.lua).
        if id == "PRZCUREBERRY" or id == "CHERI_BERRY" then firstBerry = n end
      end
    end
    return firstBerry
  end
  -- The engine's index can pass 255, which the script variable cannot
  -- hold, so the rows that read it get the index itself (as BugContest.lua
  -- does for the officer's prize).
  function OWN.addval(next, ctx, op, args, cmd)
    local r = next(ctx, op, args, cmd)
    local vm = ctx and ctx.vm
    link.pendingItem = nil
    if vm and args and findFirstBerry() and args[1] == firstBerry then
      link.pendingItem = link.item(vm.scriptVar)
    end
    return r
  end

  local function spaceCommand(space, crystalOp, quantity)
    return function(next, ctx, _, args, cmd)
      return itemRow(next, ctx, crystalOp, cmd, space, (args and args[1]) or 0, quantity)
    end
  end
  -- Key items: one each.
  OWN.checkkeyitem = spaceCommand("keyItem", "checkitem")
  OWN.takekeyitem = spaceCommand("keyItem", "takeitem", 1)
  -- Polished's GiveKeyItemScript rings SFX_KEY_ITEM (`playsound`), where
  -- the engine's give rings `specialsound`, SFX_ITEM for anything but a
  -- machine.  The running VM's specialSound is swapped for the length of
  -- the row, as verbosegivetmhm swaps its first line; the drain before it
  -- is the engine's own (World:specialSound, Sound.waitSfxDone).
  local giveKeyItem = spaceCommand("keyItem", "verbosegiveitem", 1)
  function OWN.verbosegivekeyitem(next, ctx, op, args, cmd)
    local vm = ctx and ctx.vm
    local world = env.world and env.world()
    if not (vm and world and world.playSfxNamed) then return giveKeyItem(next, ctx, op, args, cmd) end
    vm.specialSound = function()
      require("src.core.Sound").waitSfxDone()
      world:playSfxNamed("Sfx_KeyItem", ScriptLink.SFX_KEY_ITEM)
    end
    local results = { giveKeyItem(next, ctx, op, args, cmd) }
    vm.specialSound = nil
    return unpack(results)
  end
  OWN.givekeyitem = spaceCommand("keyItem", "giveitem", 1)
  -- TMs and HMs: the operand is the machine's 0-based constant.
  OWN.checktmhm = spaceCommand("machine", "checkitem")
  OWN.givetmhm = spaceCommand("machine", "giveitem", 1)
  -- Polished's GiveTMHMScript opens with _GainedItemText ("<PLAYER> gained
  -- HM05."), not the item's "received": the VM's first
  -- line of the give is swapped for the length of the row, through a field
  -- on the running VM (no patch of the Vm class).
  local giveMachine = spaceCommand("machine", "verbosegiveitem", 1)
  function OWN.verbosegivetmhm(next, ctx, op, args, cmd)
    local vm = ctx and ctx.vm
    local gained = env.romText and env.romText._GainedItemText
    if not (vm and type(gained) == "string") then return giveMachine(next, ctx, op, args, cmd) end
    gained = gained:gsub("{DONE}", "")
    local first = true
    vm.showRaw = function(self, body, ...)
      if first and type(body) == "string" and body:find(" received\n", 1, true) then
        first = false
        local name = body:match(" received\n(.-)%.$") or self.stringBuffer or ""
        body = gained:gsub("{STRBUF}", function() return name end)
      end
      return require("src.script.gen2.Vm").showRaw(self, body, ...)
    end
    local results = { giveMachine(next, ctx, op, args, cmd) }
    vm.showRaw = nil
    return unpack(results)
  end
  OWN.gettmhmname = spaceCommand("machine", "getitemname")

  -- `gettrainername` is class, member, buffer in Polished's bytes, as in
  -- Crystal (HIKER 39, ANTHONY1 1 for Anthony's number; MORTY 7 for the
  -- Ecruteak statue).  Caches converted before the cart's fix name the first
  -- two the other way round, so the VM looked up member 39 of class 1 and
  -- printed "<PLAYER> registered\n's number.".  The operands are read again
  -- from the bytes, whatever the cache says.
  -- `loadtrainerwithpal class, id, palette` (Script_loadtrainerwithpal):
  -- `loadtrainer` plus wTrainerPal, the Kimono Girls' own colours in their
  -- rematches (Sprout Tower 1F, Dragon's Den B1F, Snowtop Mountain).  The
  -- engine has no such op, so the battle never loaded (tools/coverage.lua's
  -- first report).  It runs as `loadtrainer`; the palette is not kept: the
  -- engine colours a trainer's pic by class only, as it does every Kimono
  -- Girl's.
  function OWN.loadtrainerwithpal(next, ctx, _, args, cmd)
    local raw = cmd.args or args or {}
    local class, member = cmd.class or raw[1], cmd.member or raw[2]
    local row = copyRow(cmd, { op = "loadtrainer", class = class, member = member, args = { class, member } })
    return next(ctx, "loadtrainer", row.args, row)
  end

  function OWN.gettrainername(next, ctx, op, args, cmd)
    local raw = cmd.args or args
    if type(raw) == "table" and raw[1] and raw[2] then
      local fixed = {}
      for k, v in pairs(cmd) do fixed[k] = v end
      fixed.group, fixed.trainer = raw[1], raw[2]
      fixed.buffer = raw[3] or cmd.buffer
      cmd = fixed
    end
    return next(ctx, op, args, cmd)
  end

  -- ENGINE_POKEDEX is Polished's engine flag 10 and Crystal's 11.  The
  -- engine finds most engine flags by name in `constants.engineFlagOrder`,
  -- which is Polished's (DataRouting merges it), so they need nothing; but
  -- the start menu and the battle read the Pokedex flag as a literal 11,
  -- which in Polished's order is ENGINE_UNOWN_DEX.  Both also honour
  -- `save.pokedexReceived`, so the cart sets that beside the flag.
  local function engineFlag(next, ctx, op, args, cmd)
    local id = cmd.flag or (args and args[1])
    if id ~= nil and id == env.pokedexFlag then
      local world = env.world and env.world()
      local save = world and world.game and world.game.save
      if save then save.pokedexReceived = (op == "setflag") end
    end
    return next(ctx, op, args, cmd)
  end
  OWN.setflag, OWN.clearflag = engineFlag, engineFlag
end

-- ScriptLink.new's handlers for Polished's own commands.
function ScriptLink.ownCommands(K)
  local env, link, OWN, answer = K.env, K.link, K.OWN, K.answer
  -- Polished's own commands outside the milestone's route (PR 5;
  -- the facts file, "Otros comandos propios").  Each one either runs as the
  -- Crystal command it stands for, or answers what the engine has to give;
  -- the visual ones the engine has no counterpart for are a note and a
  -- no-op, so the script goes on.

  -- `givebadge n`: Johto's eight are 0-7 and Kanto's $10-$17; the engine
  -- flag is the badge (Kanto's from 8) plus ENGINE_ZEPHYRBADGE ($21).
  --
  -- Then Polished's GiveBadgeScript, which Crystal's gym
  -- scripts wrote out themselves: "<PLAYER> received the <badge> Badge."
  -- (_ReceivedTheBadgeText, with GetBadgeName's name in wStringBuffer4), the
  -- badge's icon in the box (ItemIcon.lua arms it for the line), SFX_GET_BADGE
  -- and waitsfx with the box standing, then the script's next text page.
  function OWN.givebadge(next, ctx, _, args)
    local n = (args and args[1]) or 0
    local flag = ScriptLink.badgeFlag(n)
    local results = { next(ctx, "setflag", { flag }, { op = "setflag", flag = flag, args = { flag } }) }
    local vm = ctx and ctx.vm
    local line = ScriptLink.badgeLine(env.romText, env.badgeNames, n)
    if vm and line then
      -- ItemIcon.lua sets this: the badge's icon for the box showRaw opens.
      if ScriptLink.armBadgeIcon then ScriptLink.armBadgeIcon(n) end
      vm:showRaw(line, true)
      local sfx = ScriptLink.sfxIndex(env.polishedSfxOrder, "Sfx_GetBadge")
      if sfx then OWN.playsound(next, ctx, "playsound", { sfx }, { op = "playsound", id = sfx, args = { sfx } }) end
      next(ctx, "waitsfx", {}, { op = "waitsfx" })
    end
    return unpack(results)
  end

  -- `scalltable table`: the scripts table, indexed by wScriptVar.
  function OWN.scalltable(next, ctx, _, _, cmd)
    local target = (cmd.scripts or {})[(ctx.vm.scriptVar or 0) + 1]
    if not target then
      env.note("scalltable: no script for %s", tostring(ctx.vm.scriptVar))
      return nil
    end
    return next(ctx, "scall", {}, { op = "scall", script = target })
  end

  -- `showcrytext text, species`: the text, then the species' cry.
  function OWN.showcrytext(next, ctx, _, _, cmd)
    next(ctx, "writetext", {}, { op = "writetext", text = cmd.text })
    local species = link.species(cmd.species) or cmd.species
    next(ctx, "cry", { species }, { op = "cry", id = species, species = species, args = { species } })
    return next(ctx, "waitsfx", {}, { op = "waitsfx" })
  end

  -- `battletowertext n`: the Battle Tower opponent's line,
  -- by TowerChallenge.lua.  The engine's arm is Crystal's tower, which has
  -- no opponent here.
  function OWN.battletowertext(_, ctx, _, args, cmd)
    local n = (args and args[1]) or (cmd.args and cmd.args[1]) or cmd.which or 1
    if ScriptLink.battleTowerText then return ScriptLink.battleTowerText(ctx.vm, n) end
    env.note("battletowertext: no Battle Tower opponent (a no-op)")
  end

  -- `checkegg`: any egg in the party (Crystal's special looks at the first).
  function OWN.checkegg(_, ctx)
    local world = env.world and env.world()
    local party = world and world.game and world.game.save and world.game.save.party or {}
    local any = false
    for _, mon in ipairs(party) do if mon.isEgg then any = true end end
    answer(ctx, any and 1 or 0)
  end

  -- `setquantity`: wScriptVar is the number the next line prints, its
  -- {NUM} (the text_decimal) and the quantity its {PLURAL} reads.
  function OWN.setquantity(_, ctx)
    ctx.vm:setStringBuffer(tostring(ctx.vm.scriptVar or 0))
    ctx.vm.cartNum = ctx.vm.scriptVar or 0
  end

  -- `keyitemnotify`: the put-in-the-pocket line, as `itemnotify`.
  function OWN.keyitemnotify(next, ctx)
    return next(ctx, "itemnotify", {}, { op = "itemnotify" })
  end

  -- Battle Points (wBattlePoints), kept in save.cartBattlePoints: the
  -- Trainer House gives one a win; the Battle Tower spends
  -- them.  `checkbp` answers as `checkmoney`: HAVE_MORE 0,
  -- HAVE_AMOUNT 1, HAVE_LESS 2.  No imperial units, no darkness.
  local function bpSave()
    local world = env.world and env.world()
    return world and world.game and world.game.save
  end
  local function bpArg(args, cmd)
    local a = args or (cmd and cmd.args) or {}
    return (a[1] or 0) + (a[2] or 0) * 256
  end
  function OWN.checkbp(_, ctx, _, args, cmd)
    local save = bpSave()
    local have, price = save and save.cartBattlePoints or 0, bpArg(args, cmd)
    answer(ctx, have > price and 0 or have == price and 1 or 2)
  end
  function OWN.givebp(_, _, _, args, cmd)
    local save = bpSave()
    if save then save.cartBattlePoints = math.min(65535, (save.cartBattlePoints or 0) + bpArg(args, cmd)) end
  end
  function OWN.takebp(_, _, _, args, cmd)
    local save = bpSave()
    if save then save.cartBattlePoints = math.max(0, (save.cartBattlePoints or 0) - bpArg(args, cmd)) end
  end
  function OWN.checkunits(_, ctx) answer(ctx, 0) end
end

-- ScriptLink.new's handlers for Polished's own commands, continued: the
-- darkness, stone tables, what the engine cannot show, fruit trees, gyms
-- and marts.
function ScriptLink.ownCommands2(K)
  local env, link, OWN, ASM, answer, indexOf = K.env, K.link, K.OWN, K.ASM, K.answer, K.indexOf
  -- Script_checkdarkness: TRUE unless Flash is on (wStatusFlags bit 2),
  -- whatever the map.  Falkner's Dark Cave scene reads it: no Flash and no
  -- TM70 sends the player back to Sprout Tower.
  function OWN.checkdarkness(_, ctx)
    local world = env.world and env.world()
    answer(ctx, (world and world.flashUsed) and 0 or 1)
  end

  -- `usestonetable table`, in a map's CMDQUEUE callback: Polished hands
  -- the table straight over, where Crystal's `writecmdqueue` points at a
  -- queue entry that points at it.  The same entry goes into the engine's
  -- queue, which is what drops a boulder down a hole.
  function OWN.usestonetable(_, _, _, _, cmd)
    local world = env.world and env.world()
    local CmdQueue = env.cmdQueue
    if not (world and world.cmdQueue and world.map and CmdQueue) then return nil end
    local rows = ScriptLink.stoneRows(cmd)
    if #rows > 0 then
      CmdQueue.write(world.cmdQueue, { kind = CmdQueue.STONETABLE, rows = rows,
        mapId = world.map.id, extracted = true })
    end
  end

  -- What the engine cannot show: a trainer class's pic in the pokepic box,
  -- the Unown typeface, an object's palette or movement changed mid-script,
  -- a grotto's mon.  Noted once each; the script goes on.
  for _, op in ipairs({ "trainerpic", "paintingpic", "unowntypeface", "restoretypeface",
      "setmapobjectpal", "setmapobjectmovedata", "loadgrottomon" }) do
    OWN[op] = function()
      env.note("%s: not shown by the engine (a no-op)", op)
    end
  end

  -- `fruittree tree, fruit`: Polished's FruitTreeScript (ApricornBox.lua).
  -- The tree carries its fruit, an Apricorn's number (1-7) or an item's,
  -- where Crystal's looks it up in FruitTreeItems.  The tree's flag is the
  -- engine's (its daily refill and its check), set for any of Polished's
  -- trees, whose object then goes bare (FruitTrees.lua).
  function OWN.fruittree(next, ctx, _op, args, cmd)
    local tree = (args and args[1]) or cmd.tree or 0
    local fruit = (args and args[2]) or 0
    local vm = ctx.vm
    local world = env.world and env.world()
    local save = world and world.game and world.game.save
    local Box = env.apricornBox
    local index = fruit > Box.COUNT and link.item(fruit) or nil
    if fruit == 0 or (fruit > Box.COUNT and (not index or index == 0)) then
      env.note("fruittree %s: fruit %s is not in the engine", tostring(tree), tostring(fruit))
      return "end"
    end
    local T = env.romText or {}
    local mulch = indexOf("MULCH")
    local box = indexOf("APRICORN_BOX")
    local io = {
      text = T, save = save,
      show = function(body, stay) vm:showRaw(body, stay) end,
      buffer = function(name) vm:setStringBuffer(name) end,
      yesNo = function() return coroutine.yield({ kind = "yesorno" }) and true or false end,
      reset = function() if vm.fruitTreeResetFn then vm.fruitTreeResetFn() end end,
      picked = function()
        return (vm.fruitTreePickedFn and vm.fruitTreePickedFn(tree))
          or (save and save.fruitTrees and save.fruitTrees[tree]) or false
      end,
      pick = function()
        if vm.fruitTreePickFn then vm.fruitTreePickFn(tree) end
        if save then
          save.fruitTrees = save.fruitTrees or {}
          save.fruitTrees[tree] = true
        end
        if env.fruitPicked then env.fruitPicked(world) end
      end,
      unpick = function()
        if save and save.fruitTrees then save.fruitTrees[tree] = nil end
        if env.fruitPicked then env.fruitPicked(world) end
      end,
      hasBox = function() return box and vm.hasItemFn and vm.hasItemFn(box) or false end,
      hasMulch = function() return mulch and vm.hasItemFn and vm.hasItemFn(mulch) or false end,
      takeMulch = function() if vm.takeItemFn then vm.takeItemFn(mulch, 1) end end,
      apricornName = function(n) return (env.names and env.names.apricorns or {})[n] or "Apricorn" end,
      fruitName = function() return vm.getItemNameFn and vm.getItemNameFn(index) or "Berry" end,
      giveItem = function(q) return vm.giveItemFn and vm.giveItemFn(index, q) ~= false end,
      sound = function() vm:specialSound(index or box) end,
      notify = function()
        vm.curItem = index
        next(ctx, "itemnotify", {}, { op = "itemnotify", args = {} })
      end,
    }
    Box.fruitTree(io, tree, fruit)
    return "end"
  end

  -- Kurt1.CheckHaveAnyApricorns: TRUE when the Apricorn Box holds any.
  ASM["Kurt1.CheckHaveAnyApricorns"] = function(ctx)
    local world = env.world and env.world()
    answer(ctx, env.apricornBox.any(world and world.game and world.game.save) and 1 or 0)
  end

  -- FadeInPalettes (engine/tilesets/timeofday_pals.asm): FadePalettes from
  -- the screen as it is to the map's.  Its one `callasm` follows
  -- Special_FadeBlackQuickly at the contest's north gate, so the screen
  -- comes back from black.
  ASM["FadeInPalettes"] = function(ctx)
    local fn = ctx and ctx.vm and require("src.script.gen2.Vm").SPECIALS.FadeInFromBlack
    if fn then fn(ctx.vm) end
  end

  -- FadeInPalettes_EnableDynNoApply: the captain's cabin fades back in from
  -- the black of Special_FadeBlackQuickly, as FadeInPalettes does.
  ASM["FadeInPalettes_EnableDynNoApply"] = ASM["FadeInPalettes"]
  -- DisableDynPalUpdates and SetBlackObjectPals keep the cabin's sprites
  -- black while the screen comes back (the granddaughter walks in as a
  -- silhouette); the engine has no dynamic palettes to hold, so both are
  -- answered and do nothing, leaving wScriptVar alone.
  ASM["DisableDynPalUpdates"] = function() end
  ASM["SetBlackObjectPals"] = function() end

  -- Lt. Surge's trash cans (VermilionGym.lua).  The two cans are kept on
  -- the save, as the ROM keeps them in WRAM: the map's callback samples
  -- them again on every entry.
  local SWITCH_1 = 354 -- EVENT_VERMILION_GYM_SWITCH_1
  local function gymCans(world)
    local save = world and world.game and world.game.save
    if not save then return {} end
    save.gleamingVermilionCans = save.gleamingVermilionCans or {}
    return save.gleamingVermilionCans
  end
  -- Diploma (engine/events/specials.asm): _Diploma's page, the engine's
  -- `special Diploma` screen.
  ASM["Diploma"] = function(ctx)
    local fn = require("src.script.gen2.Vm").SPECIALS.Diploma
    if fn and ctx and ctx.vm then fn(ctx.vm) end
  end
  -- HasRockSmash (1 when no party mon can: AskRockSmashScript's
  -- `ifequal 1, .no`) and PrepareOverworldMove (GetPartyNickname: the
  -- mon's name for "... used Brick Break!") are the engine's own routines
  -- under Polished's addresses, run with the World as their context.
  -- Without them the smash read a stale wScriptVar and the line a stale
  -- name (the last TM given).
  ASM["HasRockSmash"] = function(ctx)
    local world = env.world and env.world()
    local value = world and require("src.script.gen2.CallAsm").run(world, "HasRockSmash")
    if value then answer(ctx, value) end
  end
  ASM["PrepareOverworldMove"] = function()
    local world = env.world and env.world()
    if world then require("src.script.gen2.CallAsm").run(world, "GetPartyNickname") end
  end
  -- CutDownTree: Polished's split tree, held for its frames.
  ASM["CutDownTree"] = function(ctx)
    local world = env.world and env.world()
    if world then require(cutTreeAnim).run(world, ctx and ctx.vm) end
  end
  -- RockMonEncounter: the engine's World:rockMonEncounter (the rock's 40 %,
  -- its list; WILD SCALING's wrap), whose mon the script's `readmem` and
  -- `randomwildmon` then read.  Unanswered before (DexNav plan, PR 1): a
  -- smashed rock never held a Pokemon.
  ASM["RockMonEncounter"] = function()
    local world = env.world and env.world()
    if world and world.rockMonEncounter then world:rockMonEncounter() end
  end
  -- RockItemEncounter: the rock's item when no mon came out (playtest
  -- 2026-11-27: unanswered, the script's `iffalse .no_item` read
  -- HasRockSmash's 0, so a rock never held anything).  hScriptVar is the
  -- item; the engine's index can pass 255, so it waits in pendingItem for
  -- the `verbosegiveitem ITEM_FROM_MEM` after it, and the variable only
  -- says there is one.  `world.rockItemRandom` pins the roll for a driver.
  ASM["RockItemEncounter"] = function(ctx)
    local world = env.world and env.world()
    local roll
    if world and world.rockItemRandom then
      roll = world.rockItemRandom(256)
    elseif love and love.math and love.math.random then
      roll = love.math.random(256) - 1
    else
      roll = math.random(256) - 1
    end
    local id = ScriptLink.rockItem(roll)
    local index = id and indexOf(id)
    if id and not index then env.note("RockItemEncounter %s: not an item in the engine", id) end
    link.pendingItem = index or nil
    answer(ctx, index and 1 or 0)
  end
  -- CheckForLures and SetUpLureMenu (playtest 2026-12-07): unanswered, the
  -- Great Tree's `iffalse_endtext` read a stale 0, so with the three lures
  -- in the bag it only said its name.  The menu lists the lures the bag
  -- holds (Polished's LureMenu: top left, B cancels) and answers the
  -- chosen one's row, which the script's ifequal ladder sends to its bird.
  local function bagHas(vm)
    return function(id)
      local index = indexOf(id)
      return index and vm and vm.hasItemFn and vm.hasItemFn(index) and true or false
    end
  end
  ASM["CheckForLures"] = function(ctx)
    answer(ctx, ScriptLink.lureMask(bagHas(ctx.vm)))
  end
  ASM["SetUpLureMenu"] = function(ctx)
    local vm = ctx.vm
    local rows = ScriptLink.lureRows(vm.scriptVar or 0)
    if #rows == 0 then return end
    local items = {}
    for i, row in ipairs(rows) do
      local index = indexOf(row.id)
      items[i] = (index and vm.getItemNameFn and vm.getItemNameFn(index)) or row.id
    end
    local header = { left = 0, top = 0, right = 15, bottom = #rows * 2 + 1, dataFlags = 0x80, items = items, cursor = 1 }
    local choice = tonumber(coroutine.yield({ kind = "menu", style = "vertical", header = header })) or 0
    answer(ctx, rows[choice] and rows[choice].n or 0)
  end
  ASM["SampleVermilionGymTrashCans"] = function()
    local cans = gymCans(env.world and env.world())
    cans.can1, cans.can2 = env.vermilionGym.sample(function() return math.random(0, 255) end)
  end
  ASM["CheckVermilionGymTrashCan"] = function(ctx)
    local world = env.world and env.world()
    local player = world and world.player
    local face = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
    local d = player and face[player.facing] or { 0, 0 }
    local can = player and env.vermilionGym.canAt(player.cellX + d[1], player.cellY + d[2])
    local first = world and world.events and world.events:get(SWITCH_1) and true or false
    answer(ctx, env.vermilionGym.check(gymCans(world), first, can) and 1 or 0)
  end

  -- `pokemart type, mart`: the dialog by MARTTYPE_* name, and the mart in
  -- the engine's 34 slots (Items.martFor stages a later one in the last).
  function OWN.pokemart(next, ctx, op, args, cmd)
    local items = env.itemsModule
    local state = items and items.state
    if not state then return next(ctx, op, args, cmd) end
    local typeNumber = cmd.martType or (args and args[1]) or 0
    local martId = cmd.martId or ((args and args[2]) or 0) + ((args and args[3]) or 0) * 256
    local typeName = state.martTypes[typeNumber + 1]
    local world = env.world and env.world()
    local save = world and world.game and world.game.save
    local dialog, slot = items.martFor(state, typeName, martId, function(n, ids)
      local marts = env.marts and env.marts()
      if marts then
        marts.lists = marts.lists or {}
        local copy = {}
        for i, id in ipairs(ids) do copy[i] = id end
        marts.lists[n + 1] = copy
      end
    end, save)
    if not dialog then
      env.note("pokemart %s %s: %s", tostring(typeName), tostring(martId), tostring(slot))
      return nil
    end
    local newArgs = { dialog, slot % 256, math.floor(slot / 256) }
    return next(ctx, op, newArgs, copyRow(cmd, { martType = dialog, martId = slot, args = newArgs }))
  end
end

-- ScriptLink.new's last handlers: species commands, callasm, map blocks and
-- specials.
function ScriptLink.ownSpecies(K)
  local env, link, OWN, ASM, answer = K.env, K.link, K.OWN, K.ASM, K.answer
  local function currentSave()
    local world = env.world and env.world()
    return world and world.game and world.game.save
  end

  local function gameData()
    local world = env.world and env.world()
    return world and world.game and world.game.data
  end
  -- A gift into `box`, and the line that says so.
  local giftPlaces = {}
  local function sendToBox(vm, save, mon, box, cmd)
    local data = gameData()
    GiftBox.store(save, data, mon, box)
    vm.cartGiftBoxed = mon
    if GiftBox.saysItself(giftPlaces, data and data.gen2Scripts, cmd) then return end
    if vm.showRaw then vm:showRaw(GiftBox.line(data, save, mon, box)) end
  end

  local function speciesCommand(next, ctx, op, args, cmd)
    -- The cart's own scenes (the garden pen, the house's dummy, the Orange
    -- treasures) name the engine's index already (`engineSpecies`): read as
    -- Polished's, a species past Crystal's 251 became another one (the
    -- pen's Munchlax fought as a Happiny).
    if cmd.engineSpecies then return next(ctx, op, args, cmd) end
    local polished = cmd.species
    if polished == nil and op == "cry" then polished = cmd.id end
    -- `pokepic 0` and `cry 0` (Script_pokepic, Script_cry): the current
    -- party mon, the one a special picked (Specials.massage).
    if polished == 0 and (op == "pokepic" or op == "cry") and ctx.vm and ctx.vm.cartCurSpecies then
      local id = ctx.vm.cartCurSpecies
      return next(ctx, op, { id }, copyRow(cmd, { species = id, id = op == "cry" and id or cmd.id, args = { id } }))
    end
    local species = link.species(polished)
    if polished ~= nil and species == nil then
      env.note("%s: Polished's species %s is not in the engine", op, tostring(polished))
      if op == "checkpoke" then answer(ctx, 0) end
      return nil
    end
    if species == polished then return next(ctx, op, args, cmd) end
    local row = copyRow(cmd, { species = species })
    if op == "cry" then row.id = species end
    return next(ctx, op, args, row)
  end
  for _, op in ipairs({ "giveegg", "getmonname", "pokepic", "checkpoke", "loadwildmon", "cry" }) do
    OWN[op] = speciesCommand
  end

  -- `givepoke`: the species and held item by name, and Polished's result
  -- in wScriptVar (Script_givepoke: 0 when there was no room, 1 into the
  -- party, 2 into the box), which the engine's VM does not write.  The
  -- engine's givepoke never boxes (Party.add refuses a full party), so a
  -- full party is GiftBox's: the mon the engine built goes to the first box
  -- with room and "<MON> was sent to <BOX>." says so, after the nickname
  -- question; with no room anywhere nothing is built.
  function OWN.givepoke(next, ctx, op, args, cmd)
    local species = link.species(cmd.species)
    if not species then
      env.note("givepoke: Polished's species %s is not in the engine", tostring(cmd.species))
      answer(ctx, 0)
      return nil
    end
    local item, itemId = link.item(cmd.item)
    if not item then
      env.note("givepoke: held item %s is not in the engine, given without it", tostring(itemId or cmd.item))
      item = 0
    end
    local save = currentSave()
    local vm = ctx.vm
    local box = GiftBox.room(save)
    vm.cartGiftBoxed = nil
    if box == false then
      answer(ctx, 0)
      return nil
    end
    local before = save and #(save.party or {}) or 0
    local row = copyRow(cmd, { species = species, item = item })
    -- The mon the engine builds, read on its way back to the VM (a full
    -- party keeps it out of save.party).
    local built
    local giveFn = vm.givePokeFn
    if box and giveFn then
      vm.givePokeFn = function(...)
        local mon, named = giveFn(...)
        built = built or mon
        return mon, named
      end
    end
    local result = next(ctx, op, args, row)
    if box and giveFn then vm.givePokeFn = giveFn end
    save = currentSave()
    local party = save and save.party or {}
    local mon = #party > before and party[#party]
    if box and not mon and type(built) == "table" then mon = built end
    if save then answer(ctx, mon and (box and 2 or 1) or 0) end
    -- The trainer arm's ID (Kirk's Shuckie: KIRK_SHUCKIE_ID, which
    -- ReturnShuckie checks); the engine gives every such gift Randy's.
    if mon and cmd.trainer and cmd.trainer ~= 0 and cmd.otId then mon.otId = cmd.otId end
    -- The special move (wCurPlayerMove: the Shrine's Dratini and its
    -- Extreme Speed), which the engine's givepoke has no operand for.
    if mon and cmd.move and cmd.move ~= 0 then
      local id = env.moveOrder and env.moveOrder[cmd.move]
      local moves = env.moves and env.moves()
      if id and moves and moves[id] then
        ScriptLink.addSpecialMove(mon, id, moves[id].pp)
      else
        env.note("givepoke: Polished's move %s is not in the engine", tostring(id or cmd.move))
      end
    end
    -- wGiftMonBall, givepoke's own byte: the ball on the summary's pink
    -- page (CaughtData.lua writes the rest of the caught data).
    if mon and type(mon.caught) == "table" and cmd.ball and cmd.ball ~= 0 then
      local _, ballId = link.item(cmd.ball)
      if ballId then mon.caught.ball = ballId end
    end
    if mon and box then sendToBox(vm, save, mon, box, cmd) end
    return result
  end

  -- `giveegg`: as `givepoke`, an Egg with a full party goes to a box
  -- (Polished's GiveEgg; the engine's refuses a full party).  2 either way,
  -- as Script_giveegg answers, 0 with no room anywhere.
  function OWN.giveegg(next, ctx, op, args, cmd)
    local save = currentSave()
    local box = GiftBox.room(save)
    if not box then
      if box == false then
        answer(ctx, 0)
        return nil
      end
      return speciesCommand(next, ctx, op, args, cmd)
    end
    local result
    local egg = GiftBox.eggToBox(save, gameData(), box, function()
      result = speciesCommand(next, ctx, op, args, cmd)
    end)
    answer(ctx, egg and 2 or 0)
    if egg then sendToBox(ctx.vm, save, egg, box, cmd) end
    return result
  end

  -- `givepokemail` after a gift that went to a box: its letter goes to the
  -- PC's Mailbox (GivePokeMail hangs it on the last PARTY member, which is
  -- not the gift).
  function OWN.givepokemail(next, ctx, op, args, cmd)
    local boxed = ctx.vm and ctx.vm.cartGiftBoxed
    if not boxed then return next(ctx, op, args, cmd) end
    ctx.vm.cartGiftBoxed = nil
    GiftBox.mailToPc(currentSave(), boxed, cmd.mail)
    return nil
  end

  -- `specialphonecall` by name: Polished added four calls after Crystal's.
  function OWN.specialphonecall(next, ctx, op, args, cmd)
    local polished = cmd.call or (args and args[1]) or 0
    local name = env.polishedSpecialCalls and env.polishedSpecialCalls[polished + 1]
    local id = name and env.engineSpecialCalls and env.engineSpecialCalls[name]
    if not id then
      env.note("specialphonecall %s: no such call in the engine", tostring(name or polished))
      return nil
    end
    return next(ctx, op, { id, 0 }, copyRow(cmd, { call = id, args = { id, 0 } }))
  end

  -- Song ids need no renumbering since phase 3: audio.musicOrder is
  -- Polished's (Audio.lua).  audio.sfxOrder is Crystal's with Polished's
  -- own effects after it, so `playsound` is renamed by label.
  -- A row the engine builds itself (an item ball's pickup, the itemfinder,
  -- a warp) has no operand bytes and already names the engine's id
  -- (World:sfxIdNamed): read as Polished's, every effect past Polished's
  -- first new one (Sfx_Thunder_OW, 37) played its neighbour, and a TM
  -- ball's Sfx_GetTm played Sfx_ChooseACard (playtest, 2026-11-16).
  function OWN.playsound(next, ctx, op, args, cmd)
    if cmd.args == nil and cmd.id ~= nil then
      -- A TM ball's SFX_GET_TM (Items.lua) drains the effect still going
      -- first, as the engine's give does: PlaySFX drops an effect whose id
      -- is above the one sounding, and SFX_GET_TM's is high.
      if cmd.drainSfx then require("src.core.Sound").waitSfxDone() end
      return next(ctx, op, args, cmd)
    end
    local polished = cmd.id or (args and args[1]) or 0
    local audio = env.engineAudio and env.engineAudio()
    local id = ScriptLink.sfxId(polished, env.polishedSfxOrder, audio and audio.sfxOrder)
    if not id then
      env.note("playsound %s: no such effect in the engine", tostring(polished))
      return nil
    end
    return next(ctx, op, { id }, copyRow(cmd, { id = id, args = { id } }))
  end

  -- `callasm`: the routines in ScriptLink.ASM write wScriptVar as
  -- Polished's would; any other is the engine's no-op.
  -- HasCutAvailable's answer.  The fieldmove.eligibility chain's user
  -- (CheckPartyMove, wCurPartyMon) names the mon on "... used Cut!"
  -- (PrepareOverworldMove reads curPartyMon) and carries FREE HMS
  -- (FieldMoveRules.freeUser).
  local function hasCut()
    local world = env.world and env.world()
    local save = world and world.game and world.game.save
    local ok = ScriptLink.canCut(save, env.polishedPokemon, env.hasBadge)
    local user = world and world.partyMoveUser and env.hasBadge and save
      and env.hasBadge(save, "HIVE") and world:partyMoveUser("CUT")
    if user then
      world.curPartyMon = user
      ok = true
    end
    return ok
  end

  function OWN.callasm(next, ctx, op, args, cmd)
    -- A bridge's routine (Bridges.lua): the blocks and the scene it writes.
    if cmd.bridge then
      if env.bridges then env.bridges.run(env.world and env.world(), ctx.vm, cmd.bridge) end
      return nil
    end
    local a = args or cmd.args or {}
    local at = ((a[1] or 0) * 0x10000) + (a[2] or 0) + (a[3] or 0) * 0x100
    -- The Trainer House's three routines (TrainerHouseB1F.lua).
    local house = env.trainerHouse and env.trainerHouse.handlers
    if house and house[at] then
      house[at](ctx)
      return nil
    end
    local name = ScriptLink.ASM[at]
    if name and ASM[name] then
      ASM[name](ctx)
      return nil
    end
    if name == "HasCutAvailable" then
      answer(ctx, hasCut() and 0 or 1)
      return nil
    end
    return next(ctx, op, args, cmd)
  end

  -- Script_changemapblocks: Polished's blockdata is compressed, so the cache
  -- carries the blocks and the wrapped World:blockdataAt answers from them
  -- (Overcast.lua).
  function OWN.changemapblocks(next, ctx, op, args, cmd)
    if env.overcast then env.overcast.registerBlocks(cmd) end
    return next(ctx, op, args, cmd)
  end

  -- `special` by name: the cart's Specials.HANDLERS answer the ones the
  -- engine's table lacks (Specials.lua); the rest are the engine's.
  function OWN.special(next, ctx, op, args, cmd)
    local vm = ctx and ctx.vm
    local id = cmd.id
    if id == nil then id = (args or cmd.args or {})[1] end
    local name = vm and vm.specialName and vm:specialName(id)
    local fn = env.specials and env.specials.handler(name)
    if not fn then return next(ctx, op, args, cmd) end
    vm.lastSpecial = name
    fn(vm)
    return nil
  end
end

function ScriptLink.new(env)
  local link = { env = env, counts = {} }

  local function answer(ctx, value)
    ctx.vm.scriptVar = value % 256
  end

  local function readPolishedOnly(name)
    local world = env.world and env.world()
    if name == "TIMEOFDAY" then return ScriptLink.PERIOD_NUMBER[env.period()] or 1 end
    if name == "LANDMARK" then
      return world and world.map and world.map.def and world.map.def.landmark or 0
    end
    if name == "PLAYERGENDER" then
      local save = world and world.game and world.game.save
      local gender = save and save.player and save.player.gender
      return gender == "female" and 1 or 0
    end
    return 0 -- PKMN_JOURNALS, TRAINER_STARS: not kept yet
  end

  local OWN = {}
  -- The cart's `callasm` routines by ScriptLink.ASM name (OWN.callasm).
  local ASM = {}
  local K = { env = env, link = link, OWN = OWN, ASM = ASM, answer = answer, readPolishedOnly = readPolishedOnly }
  ScriptLink.ownCore(K)
  ScriptLink.ownNumbers(K)
  ScriptLink.ownCommands(K)
  ScriptLink.ownCommands2(K)
  ScriptLink.ownSpecies(K)

  link.OWN = OWN

  -- The hook body: (next, ctx, op, args, cmd), as script.command passes it.
  function link.call(next, ctx, op, args, cmd)
    -- Object ids first: every handler below, and the engine, then see
    -- Crystal's numbering (ScriptLink.OBJECT_OPERANDS).
    if cmd and cmd.args and ScriptLink.OBJECT_OPERANDS[op] then
      cmd, args = ScriptLink.renumberObjects(op, cmd, args)
    end
    local fn = OWN[op]
    if fn then
      link.counts[op] = (link.counts[op] or 0) + 1
      return fn(next, ctx, op, args, cmd or {})
    end
    local short = ScriptLink.SHORTHANDS[op]
    if short then
      link.counts[op] = (link.counts[op] or 0) + 1
      return short(next, ctx, args, cmd)
    end
    return next(ctx, op, args, cmd)
  end

  return link
end

-- Plugs the link into the hook.  `cache` is the cart's Cache; `daytime` is
-- the cart's clock (MapPalettes.clockDaytime); `Items` is the cart's Items
-- module once Items.apply ran (its numbering and marts).
function ScriptLink.apply(mod, cache, daytime, Log, Items)
  local game = mod.game
  local data = game and game.data
  local seen = {}
  local link = ScriptLink.new({
    period = function()
      local world = game and game.world
      return daytime(world and world.hour and world:hour() or nil)
    end,
    world = function() return game and game.world end,
    names = cache:data("names"),
    romText = cache:data("rom_text"),
    items = data and data.items,
    engineItems = function() return game and game.data and game.data.items end,
    pokemon = function() return game and game.data and game.data.pokemon end,
    moves = function() return game and game.data and game.data.moves end,
    moveOrder = (cache:data("constants") or {}).moveOrder,
    polishedPokemon = cache:data("pokemon"),
    itemNumbering = Items and Items.state and Items.state.numbering,
    itemsModule = Items,
    pokedexFlag = (function()
      for i, name in ipairs((cache:data("constants") or {}).engineFlagOrder or {}) do
        if name == "ENGINE_POKEDEX" then return i - 1 end
      end
    end)(),
    marts = function() return game and game.data and game.data.gen2Marts end,
    polishedSpecialCalls = (cache:data("constants") or {}).specialCallOrder,
    polishedSfxOrder = (cache:data("audio") or {}).sfxOrder,
    badgeNames = (function()
      local ok, ui = pcall(cache.data, cache, "summary_ui")
      return ok and type(ui) == "table" and ui.badgeNames or nil
    end)(),
    engineAudio = function() return game and game.data and game.data.audio end,
    fruitPicked = function(world)
      if world then require(mod.path:gsub("[/\\]", ".") .. ".runtime.FruitTrees").refresh(world) end
    end,
    hasBadge = function(save, name) return require("src.world.gen2.FieldMoves").hasBadge(save, name) end,
    engineSpecialCalls = require("src.core.gen2.Phone").SPECIALCALL,
    cmdQueue = require("src.world.gen2.CmdQueue"),
    specials = require(mod.path:gsub("[/\\]", ".") .. ".runtime.Specials"),
    apricornBox = require(mod.path:gsub("[/\\]", ".") .. ".runtime.ApricornBox"),
    overcast = require(mod.path:gsub("[/\\]", ".") .. ".runtime.Overcast"),
    bridges = require(mod.path:gsub("[/\\]", ".") .. ".runtime.Bridges"),
    vermilionGym = require(mod.path:gsub("[/\\]", ".") .. ".runtime.VermilionGym"),
    trainerHouse = require(mod.path:gsub("[/\\]", ".") .. ".runtime.TrainerHouseB1F"),
    note = function(fmt, ...)
      local line = fmt:format(...)
      if not seen[line] then seen[line] = true; Log.say("script: %s", line) end
    end,
  })
  -- The stone tables.  The engine does not run a map's
  -- MAPCALLBACK_CMDQUEUE: World:writeCmdQueue reads the callback's
  -- `writecmdqueue` (World:extractedCmdQueue), else falls back to its own
  -- hand-ported tables (CmdQueue.STONE_TABLES, the Ice Path's B1F and
  -- Blackthorn's gym).  Polished's callback is MAPCALLBACK_STONETABLE with
  -- `usestonetable`, so the engine found none and used its fallback, whose
  -- scripts clear Crystal's event numbers (other flags in Polished's
  -- numbering): the B2F twins of the Ice Path's boulders never appeared.
  -- The cart reads `usestonetable` the way the engine reads `writecmdqueue`.
  do
    local World = require("src.world.gen2.World")
    local CmdQueue = require("src.world.gen2.CmdQueue")
    local extracted = Patch.original(World, "extractedCmdQueue")
    Patch.wrap(World, "extractedCmdQueue", function(self, ...)
      local entry = extracted(self, ...)
      if entry then return entry end
      return ScriptLink.stoneTableEntry(self, CmdQueue.STONETABLE)
    end)
    Patch.replace(World, "tempWildMonSpeciesAddress", function() return ScriptLink.TEMP_WILD_MON_SPECIES end)
  end
  local scripts = data and data.gen2Scripts
  local lists, bytes = ScriptLink.translateMovements(scripts and scripts.movements)
  mod.hooks:wrap("script.command", link.call, HookOrder.of("script.command", "ScriptLink"))
  return link, lists, bytes
end

return ScriptLink
