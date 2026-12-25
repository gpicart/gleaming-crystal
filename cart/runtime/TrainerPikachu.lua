-- Red's, Yellow's and Spark's Pikachu, obtainable
-- (docs/dev/trainer-pikachu-plan.md, gpicart 2026-11-25).
--
-- Polished has three Pikachu forms only trainers own: Red's (Mt. Silver),
-- Yellow's "Chuchu" (Yellow Forest) and Spark's (Rocket Hideout B4F).  Here
-- each of the three gives one, once, after being beaten:
--
--   * a Pikachu in the trainer's form at level 10, with the sex, the
--     ability and the nature of the trainer's own (Red's has its hidden
--     Lightning Rod), no held item, the player's OT, the nickname question;
--   * with the form's signature moves (Red's and Spark's Surf, Yellow's
--     Surf and Fly) next to the level 10 set.  The HMs teach them again and
--     RELEARN offers them (PikachuForms.MOVES_OF);
--   * the three forms do not evolve (a Thunder Stone is NOT ABLE, as for
--     the spiky-eared Pichu: Evolutions.lua asks TrainerPikachu.isForm) and
--     Wonder Trade refuses them (WonderTrade.lua);
--   * eggs stay the plain Pichu (DayCare.lua never passes a form on).
--
-- When: Yellow gives hers right after the Light Ball, in the same talk;
-- Spark right after the Malign Lure; Red after the Mystic Ticket, before he
-- disappears.  The cart's own flag per trainer (save.gleamingTrainerPikachu)
-- says the gift was received, so a save that beat them before this existed
-- gets it on the next talk (Yellow, Spark) or after the next battle (Red).
-- With a full party the Pikachu goes to a box, as Polished's GivePoke does;
-- with every box full too the trainer says so and the gift waits.
-- EXTRAS Off: no gift (the forms stay trainer-only, as in Polished).
--
-- The rows go into the trainers' scripts once, at load
-- (TrainerPikachu.patchScripts), found by what the ROM's scripts do (the
-- event, the key item), not by address.  A script not where Polished
-- has it is skipped and logged.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.TrainerPikachu"):gsub("TrainerPikachu$", "")
local FLAGS = require(ROOT .. "RomPlaces").flags
local TrainerPikachu = {}

TrainerPikachu.KEY = "gleamingTrainerPikachu"
TrainerPikachu.OP = "cart_trainer_pikachu"
TrainerPikachu.SPECIES = "PIKACHU"
TrainerPikachu.LEVEL = 10

-- Polished's numbers the anchors read (constants/event_flags.asm,
-- constants/engine_flags.asm).
TrainerPikachu.EVENT_GOT_LIGHT_BALL_FROM_YELLOW = 2194
TrainerPikachu.EVENT_BEAT_SPARK = 1476
TrainerPikachu.ENGINE_RED_IN_MOUNT_SILVER = FLAGS.ENGINE_RED_IN_MOUNT_SILVER

-- The trainers' rows (data/trainers/parties.asm).  `slot` is the ability
-- slot (abilities_for PIKACHU, STATIC, STATIC, LIGHTNING_ROD); a row with
-- no nature (Spark's) is the neutral one a trainer's mon gets.  Lines: \n
-- the second line, \11 a scroll, \12 a new box.
TrainerPikachu.ROWS = {
  { id = "YELLOW", form = "PIKACHU_YELLOW_FORM", female = true, slot = 1, nature = "HASTY",
    moves = { "SURF", "FLY" },
    intro = "Yellow: Oh, wait!\nOne more thing!\12This Pikachu\nfollows Chuchu\11everywhere.\12"
      .. "It looks just like\nher! Will you take\11care of it?{DONE}",
    after = "Yellow: It can\nSurf and Fly,\11just like Chuchu!{DONE}",
    noRoom = "Yellow: Oh, you\nhave no room…\12Come back for it\nlater, OK?{DONE}" },
  { id = "SPARK", form = "PIKACHU_SPARK_FORM", female = false, slot = 1, nature = "HARDY",
    moves = { "SURF" },
    intro = "Hey, one more\nthing! Take this\11little buddy too.\12"
      .. "It looks just like\nmine. My gut says\11it's for you!{DONE}",
    after = "It even knows\nSurf, like mine!{DONE}",
    noRoom = "No room for it?\nCome back later,\11it'll wait!{DONE}" },
  { id = "RED", form = "PIKACHU_RED_FORM", female = false, slot = 3, nature = "NAIVE",
    moves = { "SURF" },
    intro = "……\n……{DONE}",
    after = "……{DONE}",
    noRoom = "……\n……{DONE}" },
}
TrainerPikachu.BY_ID, TrainerPikachu.BY_FORM = {}, {}
for _, row in ipairs(TrainerPikachu.ROWS) do
  TrainerPikachu.BY_ID[row.id] = row
  TrainerPikachu.BY_FORM[row.form] = row
end

TrainerPikachu.TEXT = {
  received = "{PLAYER} received\n{MON}!",
  toBox = "{MON} was\nsent to the PC.",
  noTrade = "This Pikachu was\na gift from a\11friend.\12It's too precious\nto trade away!{DONE}",
}

-- ------------------------------------------------------------ the rules

-- Whether `mon` is a Pikachu in one of the three forms.
function TrainerPikachu.isForm(mon)
  return type(mon) == "table" and mon.species == TrainerPikachu.SPECIES
    and TrainerPikachu.BY_FORM[mon.form or (type(mon.dvs) == "table" and mon.dvs.form) or ""] ~= nil
end

function TrainerPikachu.state(save)
  if type(save) ~= "table" then return {} end
  if type(save[TrainerPikachu.KEY]) ~= "table" then save[TrainerPikachu.KEY] = {} end
  return save[TrainerPikachu.KEY]
end

-- Whether the trainer's gift was received on `save`.
function TrainerPikachu.given(save, id)
  local s = type(save) == "table" and save[TrainerPikachu.KEY]
  return type(s) == "table" and s[id] == true
end

function TrainerPikachu.markGiven(save, id)
  TrainerPikachu.state(save)[id] = true
end

-- The gift's moves: the signature moves after the level set's latest ones
-- (four in all).  `levelMoves` is the ids the built mon knows, oldest first.
function TrainerPikachu.giftMoves(levelMoves, signature)
  local out, keep = {}, 4 - #signature
  local rest = {}
  for _, id in ipairs(levelMoves or {}) do
    local dup = false
    for _, s in ipairs(signature) do if s == id then dup = true end end
    if not dup then rest[#rest + 1] = id end
  end
  for i = math.max(1, #rest - keep + 1), #rest do out[#out + 1] = rest[i] end
  for _, id in ipairs(signature) do out[#out + 1] = id end
  return out
end

-- The gift's move list on `mon`: the level set it was built with, then the
-- signature moves; a move it already had keeps its PP.
function TrainerPikachu.moveList(mon, row, moves)
  local ids, had = {}, {}
  for _, m in ipairs(mon.moves or {}) do
    if type(m) == "table" and m.id then
      ids[#ids + 1] = m.id
      had[m.id] = m
    end
  end
  local list = {}
  for i, id in ipairs(TrainerPikachu.giftMoves(ids, row.moves)) do
    local def = moves and moves[id]
    local pp = (def and tonumber(def.pp)) or 10
    list[i] = had[id] or { id = id, pp = pp, maxPp = pp }
  end
  return list
end

-- The trainer's sex, ability slot and nature, the signature moves and the
-- form on a built mon.  `env`: moves (the move records), restat(mon),
-- gender(mon) (the engine's answer for the DVs).
function TrainerPikachu.dress(mon, row, env)
  if type(mon) ~= "table" then return mon end
  env = env or {}
  mon.form = row.form
  mon.dvs = type(mon.dvs) == "table" and mon.dvs or {}
  mon.dvs.form = row.form
  mon.dvs.female = row.female and true or false
  mon.dvs.abilitySlot = row.slot
  mon.dvs.nature = row.nature
  if env.gender then mon.gender = env.gender(mon) or mon.gender end
  if env.restat then env.restat(mon) end
  mon.moves = TrainerPikachu.moveList(mon, row, env.moves)
  return mon
end

local function fill(text, values)
  return (text:gsub("{(%u+)}", function(k)
    local v = values and values[k]
    if v == nil then return nil end
    return tostring(v)
  end))
end
TrainerPikachu.fill = fill

-- The gift, inside the trainer's talk.  `env`:
--   save()            the save
--   extrasOn()        EXTRAS
--   room()            "party", "box" or nil
--   give(row, where)  builds and dresses the mon, into the party (with the
--                     nickname question) or the box; answers the mon
--   name(mon)         its nickname or species name
--   jingle()          SFX_CAUGHT_MON, waited on
--   player()          the player's name
-- Answers "given", "box", "no room" or nil (nothing to give).
function TrainerPikachu.scene(vm, env, id)
  local row = TrainerPikachu.BY_ID[id]
  local save = env.save()
  if not row or not env.extrasOn() or TrainerPikachu.given(save, id) then return nil end
  vm:showRaw(row.intro)
  local where = env.room()
  if not where then
    vm:showRaw(row.noRoom)
    return "no room"
  end
  local species = env.speciesName and env.speciesName() or "Pikachu"
  vm:showRaw(fill(TrainerPikachu.TEXT.received, { PLAYER = env.player(), MON = species:upper() }),
    vm.canHoldStayed and vm:canHoldStayed() or nil)
  env.jingle()
  local mon = env.give(row, where)
  if not mon then return nil end
  TrainerPikachu.markGiven(save, id)
  if where == "box" then
    vm:showRaw(env.boxLine and env.boxLine(mon) or fill(TrainerPikachu.TEXT.toBox, { MON = env.name(mon) }))
  end
  vm:showRaw(row.after)
  return where == "box" and "box" or "given"
end

-- ------------------------------------------------------------ the wild ones

-- Yellow Forest's grass, once a trainer's gift was received (PR 2): each
-- unlocked form is one in WILD_ODDS of the grass's Pikachu; the rest stay
-- plain (half of them taught Fly, UniqueWildMoves.lua).  A wild one has the
-- signature moves (TrainerPikachu.wildMoves) and a random sex, ability and
-- nature.  The water's surfing Pikachu does not change.
TrainerPikachu.WILD_MAP = "YELLOW_FOREST"
TrainerPikachu.WILD_ODDS = 8

-- 0..n-1.  Tests replace it.
function TrainerPikachu.random(n)
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end

-- The forms unlocked on `save`, in the rows' order.
function TrainerPikachu.unlocked(save)
  local out = {}
  for _, row in ipairs(TrainerPikachu.ROWS) do
    if TrainerPikachu.given(save, row.id) then out[#out + 1] = row.form end
  end
  return out
end

-- The form a wild roll gives, or nil.  `enc` is the encounter (species,
-- form, slot), `ctx` the roll's (kind, terrain, mapId), `slotForm` the
-- slot's own form (Forms.slotForm).  One draw: each unlocked form takes one
-- value of WILD_ODDS.
function TrainerPikachu.wildForm(enc, ctx, save, extrasOn, slotForm, random)
  random = random or TrainerPikachu.random
  if type(enc) ~= "table" or type(ctx) ~= "table" or not extrasOn then return nil end
  if ctx.kind ~= "wild" and ctx.kind ~= "sweet_scent" then return nil end
  if ctx.terrain ~= "grass" or ctx.mapId ~= TrainerPikachu.WILD_MAP then return nil end
  if enc.species ~= TrainerPikachu.SPECIES or enc.form ~= nil or slotForm ~= nil then return nil end
  local forms = TrainerPikachu.unlocked(save)
  if #forms == 0 then return nil end
  local r = random(TrainerPikachu.WILD_ODDS)
  return forms[r + 1]
end

-- A wild Pikachu in one of the three forms gets its signature moves, by the
-- gift's rule (the level set's latest, then the signature moves).
function TrainerPikachu.wildMoves(mon, moves)
  if not TrainerPikachu.isForm(mon) then return false end
  local row = TrainerPikachu.BY_FORM[mon.form or mon.dvs.form]
  mon.moves = TrainerPikachu.moveList(mon, row, moves)
  return true
end

-- ------------------------------------------------------------ the scripts

local function arg1(cmd)
  return type(cmd.args) == "table" and cmd.args[1] or nil
end

local function opRow(id) return { op = TrainerPikachu.OP, trainer = id } end

local function hasGift(list)
  for _, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == TrainerPikachu.OP then return true end
  end
  return false
end

-- Inserts the gift after the first `waitbutton` past row `from`.
local function afterWait(list, from, id)
  for j = from + 1, #list do
    local cmd = list[j]
    if type(cmd) == "table" and cmd.op == "waitbutton" then
      table.insert(list, j + 1, opRow(id))
      return true
    end
  end
  return false
end

-- Yellow (YellowTryGiveLightBallScript and YellowBattleAfterBallScript):
-- after `setevent EVENT_GOT_LIGHT_BALL_FROM_YELLOW` and her goodbye's
-- `waitbutton`.  Her talk once the ball is given
-- (`jumpopenedtext YellowForestYellowGoodbyeText`) says the goodbye, then
-- the gift.
function TrainerPikachu.patchYellow(list)
  if hasGift(list) then return false end
  local event = TrainerPikachu.EVENT_GOT_LIGHT_BALL_FROM_YELLOW
  for i, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == "setevent" and (cmd.event or arg1(cmd)) == event then
      return afterWait(list, i, "YELLOW")
    end
  end
  local checked = false
  for i, cmd in ipairs(list) do
    if type(cmd) == "table" then
      if cmd.op == "checkevent" and cmd.event == event then checked = true end
      if checked and cmd.op == "jumpopenedtext" then
        local rows = { { op = "writetext", text = cmd.text }, { op = "waitbutton" }, opRow("YELLOW"),
          { op = "closetext" }, { op = "end" } }
        table.remove(list, i)
        for k = #rows, 1, -1 do table.insert(list, i, rows[k]) end
        return true
      end
    end
  end
  return false
end

TrainerPikachu.SPARK_AFTER = "cart:trainer_pikachu_spark"

-- Spark (RocketHideoutB4FSparkScript): after the Malign Lure and his
-- `waitbutton`; his talk once beaten (`iftrue_jumptext .AfterText2`) says
-- the line, then the gift.  `link.keyItem(n)` names a key item number;
-- `scripts` takes the new talk.
function TrainerPikachu.patchSpark(list, link, scripts)
  if hasGift(list) then return false end
  local changed = false
  for i, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == "verbosegivekeyitem" and link and link.keyItem then
      local _, id = link.keyItem(arg1(cmd))
      if id == "MALIGN_LURE" then changed = afterWait(list, i, "SPARK") or changed break end
    end
  end
  for i, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == "checkevent" and cmd.event == TrainerPikachu.EVENT_BEAT_SPARK then
      local nextCmd = list[i + 1]
      if type(nextCmd) == "table" and nextCmd.op == "iftrue_jumptext" and type(scripts) == "table" then
        scripts[TrainerPikachu.SPARK_AFTER] = { { op = "opentext" }, { op = "writetext", text = nextCmd.text },
          { op = "waitbutton" }, opRow("SPARK"), { op = "closetext" }, { op = "end" } }
        list[i + 1] = { op = "iftrue", script = TrainerPikachu.SPARK_AFTER }
        changed = true
      end
      break
    end
  end
  return changed
end

-- Red (SilverCaveRoom3's Red, after the Mystic Ticket): before the
-- `closetext` of the list that sends him away (`setflag
-- ENGINE_RED_IN_MOUNT_SILVER`), which every battle with him reaches.
function TrainerPikachu.patchRed(list)
  if hasGift(list) then return false end
  local away = false
  for _, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == "setflag"
        and (cmd.flag or arg1(cmd)) == TrainerPikachu.ENGINE_RED_IN_MOUNT_SILVER then away = true end
  end
  if not away then return false end
  for i, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == "closetext" then
      table.insert(list, i, opRow("RED"))
      return true
    end
  end
  return false
end

-- Every trainer's script.  Answers { id = count of lists changed }.
function TrainerPikachu.patchScripts(scripts, link)
  local placed = { YELLOW = 0, SPARK = 0, RED = 0 }
  if type(scripts) ~= "table" then return placed end
  local keys = {}
  for key, list in pairs(scripts) do
    if type(list) == "table" and key ~= "movements" then keys[#keys + 1] = key end
  end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, key in ipairs(keys) do
    local list = scripts[key]
    if TrainerPikachu.patchYellow(list) then placed.YELLOW = placed.YELLOW + 1 end
    if TrainerPikachu.patchSpark(list, link, scripts) then placed.SPARK = placed.SPARK + 1 end
    if TrainerPikachu.patchRed(list) then placed.RED = placed.RED + 1 end
  end
  return placed
end

-- ------------------------------------------------------------ the game

function TrainerPikachu.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  local placed = TrainerPikachu.patchScripts(data and data.gen2Scripts, link)

  if link and link.OWN then
    link.OWN[TrainerPikachu.OP] = function(_, ctx, _, _, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      local world = g and g.world
      if not (vm and world and g.save and g.data and cmd) then return nil end
      local Options = require(ROOT .. "Options")
      local Forms = require(ROOT .. "Forms")
      local Identity = require(ROOT .. "battle.Identity")
      local Boxes = require("src.core.gen2.Boxes")
      local Mon = require("src.battle.gen2.Mon")
      local EngineSpecials = require("src.script.gen2.Specials")
      local function def() return g.data.pokemon and g.data.pokemon[TrainerPikachu.SPECIES] end
      local function name(mon)
        local d = def()
        return mon.nickname or (d and d.name) or TrainerPikachu.SPECIES
      end
      local function freeBox()
        local save = g.save
        local current = math.max(1, math.min(Boxes.NUM_BOXES, math.floor(tonumber(save.currentBox) or 1)))
        if not Boxes.isFull(save, current) then return current end
        for i = 1, Boxes.NUM_BOXES do
          if not Boxes.isFull(save, i) then return i end
        end
        return nil
      end
      local result = TrainerPikachu.scene(vm, {
        save = function() return g.save end,
        extrasOn = function() return Options.extrasOn(g.save) end,
        player = function() return g.save.player and g.save.player.name or "" end,
        speciesName = function() local d = def() return d and d.name or "Pikachu" end,
        name = name,
        boxLine = function(mon) return require(ROOT .. "GiftBox").lineOf(g.data, g.save, mon) end,
        room = function()
          g.save.party = g.save.party or {}
          if #g.save.party < Boxes.PARTY_SIZE then return "party" end
          return freeBox() and "box" or nil
        end,
        jingle = function()
          if world.playSfxNamed then
            require("src.core.Sound").waitSfxDone()
            world:playSfxNamed("Sfx_CaughtMon", 2)
          end
          if vm:holdStayed("sfx") then vm:holdStayed("button") end
        end,
        give = function(row, where)
          local d = def()
          local give = vm.givePokeFn or (world.scriptHooks and world.scriptHooks.givePoke)
          if not (d and d.index and give) then return nil end
          local save = g.save
          local box = where == "box" and freeBox() or nil
          Forms.pend(TrainerPikachu.SPECIES, row.form)
          local mon = give(d.index, TrainerPikachu.LEVEL, 0)
          Forms.take(TrainerPikachu.SPECIES)
          if type(mon) ~= "table" then return nil end
          TrainerPikachu.dress(mon, row, {
            moves = g.data.moves,
            restat = function(m) Identity.restat(m, g.data) end,
            gender = function(m)
              return Mon.gender(d, m.dvs, { species = m.species, level = m.level })
            end,
          })
          local okD, DexForms = pcall(require, ROOT .. "DexForms")
          if okD then pcall(DexForms.markMon, save, mon, "caught") end
          if where == "party" then
            EngineSpecials.askNickname(vm, mon)
            return mon
          end
          for i = #(save.party or {}), 1, -1 do if save.party[i] == mon then table.remove(save.party, i) end end
          table.insert(Boxes.box(save, box), 1, mon)
          Boxes.enterBox(mon, g.data)
          return mon
        end,
      }, cmd.trainer)
      if Log and result then Log.say("trainer pikachu: %s %s", tostring(cmd.trainer), result) end
      return nil
    end
  end

  -- The wild draw: inside Forms' link, which pends the form it reads off
  -- the encounter; after WILD SCALING, so a Pikachu it evolved is a Raichu
  -- and draws nothing, and a form Pikachu is never evolved.
  local HookOrder = require(ROOT .. "HookOrder")
  local Forms = require(ROOT .. "Forms")
  local Options = require(ROOT .. "Options")
  if mod.hooks then
    mod.hooks:wrap("encounter.roll", function(nextFn, tables, ctx)
      local enc = nextFn(tables, ctx)
      local g = mod.game
      local save = g and g.save
      if type(enc) == "table" and save then
        local form = TrainerPikachu.wildForm(enc, ctx, save, Options.extrasOn(save),
          Forms.slotForm(ctx, enc.slot))
        if form then
          enc.form = form
          if Log then Log.say("trainer pikachu: a wild %s", form) end
        end
      end
      return enc
    end, HookOrder.of("encounter.roll", "TrainerPikachu"))
  end
  local Patch = require(ROOT .. "Patch")
  local Mon = require("src.battle.gen2.Mon")
  local new = Patch.original(Mon, "new")
  Patch.wrap(Mon, "new", function(d, species, level, opts)
    local mon = new(d, species, level, opts)
    if mon and opts and opts.wild and species == TrainerPikachu.SPECIES then
      local gd = mod.game and mod.game.data or d
      TrainerPikachu.wildMoves(mon, gd and gd.moves)
    end
    return mon
  end)

  if Log then
    Log.say("trainer pikachu: gifts placed (Yellow %d, Spark %d, Red %d)", placed.YELLOW, placed.SPARK, placed.RED)
  end
  return placed
end

return TrainerPikachu
