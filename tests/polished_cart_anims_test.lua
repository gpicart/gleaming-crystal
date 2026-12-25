-- Polished's battle animations (docs/dev/polished-anims-plan.md): the
-- ROM reader (src/polished/BattleAnims.lua) on hand-written bytes, and the
-- cart's pieces (cart/runtime/battle/anims/) on the engine's runner: the
-- commands, the runner's rules, the ported object functions, the readiness
-- check and the game's wrap.  No ROM: tools/anim_compare.lua is the test
-- against it.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BattleAnims = require("src.polished.BattleAnims")
local AnimRunner = require("src.battle.gen2.AnimRunner")
local Commands = require("cart.runtime.battle.anims.Commands")
local Runner = require("cart.runtime.battle.anims.Runner")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A bank as a byte list at $4000.
local function bank(list)
  local mem = {}
  for i, b in ipairs(list) do mem[0x4000 + i - 1] = b end
  return function(address) return mem[address] or 0xff end, mem
end

local function read(list)
  local byte = bank(list)
  local pool, order = {}, {}
  local key = BattleAnims.readScript(byte, 0x4000, pool, order)
  return pool, order, key
end

-- ------- 1. the script reader

-- Every command's size: one script that names each opcode once (the branch
-- commands point at the trailing `ret` so the walk ends there).
do
  local list, sizes = {}, {}
  local ops = {}
  for op in pairs(BattleAnims.COMMANDS) do
    if op ~= 0xff and op ~= 0xfc then ops[#ops + 1] = op end
  end
  table.sort(ops)
  for _, op in ipairs(ops) do
    local spec = BattleAnims.COMMANDS[op]
    list[#list + 1] = op
    for _ = 1, spec[2] do list[#list + 1] = 0x00 end
    sizes[#sizes + 1] = { op = op, name = spec[1], args = spec[3] or spec[2] }
  end
  local retAt = 0x4000 + #list
  -- Patch every branch to point at the final ret.
  local at = 1
  for _, op in ipairs(ops) do
    local spec = BattleAnims.COMMANDS[op]
    if spec[3] then
      local slot = at + spec[3]
      if spec[1] == "call" then
        list[slot], list[slot + 1] = retAt % 256, math.floor(retAt / 256)
      else
        list[slot] = retAt - (0x4000 + slot - 1)
        check(list[slot] < 0x80, spec[1] .. " reaches the ret forwards")
      end
    end
    at = at + 1 + spec[2]
  end
  list[#list + 1] = 0xff
  local pool, order, key = read(list)
  local rows = pool[key]
  eq(#rows, #ops + 1, "one row per command, then ret")
  for i, s in ipairs(sizes) do
    eq(rows[i][1], s.name, ("$%02x reads as %s"):format(s.op, s.name))
    eq(#rows[i] - 1, s.args, ("$%02x carries %d arguments"):format(s.op, s.args))
  end
  eq(rows[#rows][1], "ret", "the script ends at ret")
  eq(order[1], key, "the entry script is walked first")
  check(pool[("%04x"):format(retAt)] ~= nil, "a branch target is in the pool under its address")
end

-- The wait rule: anything under $cf is a wait, $cf itself is statloop.
do
  local pool, _, key = read({ 0x00, 0x08, 0xce, 0xff })
  local rows = pool[key]
  eq(rows[1][1], "wait", "$00 is a wait")
  eq(rows[2][2], 8, "a wait carries its length")
  eq(rows[3][1], "wait", "$ce is still a wait")
  eq(rows[3][2], 0xce, "$ce waits $ce frames")
  pool, _, key = read({ 0xcf, 0x03, 0xff, 0xff, 0xff })
  eq(pool[key][1][1], "statloop", "$cf is anim_statloop, not a wait")
  eq(pool[key][1][2], "4004", "statloop's distance is from its own byte")
end

-- hiobj: the object id is $100 + the byte; anim_obj stays below $100.
do
  local pool, _, key = read({ 0xd0, 0x05, 10, 20, 1, 0xeb, 0x05, 30, 40, 2, 0xff })
  local rows = pool[key]
  eq(rows[1][1], "obj", "anim_obj")
  eq(rows[1][2], 5, "anim_obj's object id")
  eq(rows[2][1], "obj", "hiobj decodes as obj")
  eq(rows[2][2], 0x105, "hiobj's object id is $100 + the byte")
  eq(rows[2][3], 30, "hiobj's x")
  eq(rows[2][5], 2, "hiobj's param")
end

-- The renamed commands keep Crystal's names; the new ones their own.
do
  local pool, _, key = read({
    0xf8, 0x01, 0x0e, -- jumpif $1, $4010
    0xfb, 0x02, 0x0b, -- jumpvar $2, $4010
    0xee, 0x04, 0x08, -- jumpand $4, $4010
    0xf4,             -- clearsprites
    0xe2, 0xe7,       -- checkcriticalcapture, clearopponenthud
    0xff,
  })
  local rows = pool[key]
  eq(rows[1][1], "if_param_equal", "anim_jumpif is Crystal's if_param_equal")
  eq(rows[1][2], 1, "jumpif's value")
  eq(rows[1][3], "4010", "jumpif's target")
  eq(rows[2][1], "if_var_equal", "anim_jumpvar is if_var_equal")
  eq(rows[2][3], "4010", "jumpvar's target")
  eq(rows[3][1], "if_param_and", "anim_jumpand is if_param_and")
  eq(rows[3][3], "4010", "jumpand's target")
  eq(rows[4][1], "keepsprites", "anim_clearsprites sets the keep-sprites flag")
  eq(rows[5][1], "checkcriticalcapture", "$e2 is checkcriticalcapture in Polished")
  eq(rows[6][1], "clearopponenthud", "$e7 is clearopponenthud")
end

-- A jump ends a run; its target is walked as its own script.
do
  local pool, order, key = read({ 0xfc, 0x03, 0x00, 0x00, 0x01, 0xff })
  eq(#pool[key], 1, "nothing after an unconditional jump is read")
  eq(order[2], "4004", "the jump's target is walked next")
  eq(pool["4004"][1][2], 1, "the target's first row")
end

-- anim_call is the one branch that keeps a two-byte address.
do
  local pool, _, key = read({ 0xfe, 0x05, 0x40, 0x02, 0xff, 0x01, 0xff })
  eq(pool[key][1][2], "4005", "anim_call's address")
  eq(pool[key][2][2], 2, "the command after it")
  eq(pool["4005"][1][2], 1, "and its target's first row")
end

-- A self-loop terminates (the key is claimed before the walk); its distance
-- is negative.
do
  local pool, _, key = read({ 0x01, 0xfd, 0x03, 0xfd, 0xff })
  eq(pool[key][2][1], "loop", "anim_loop")
  eq(pool[key][2][3], "4000", "the loop names its own start")
end

-- A pointer outside a switchable bank reads as an empty script.
do
  local pool, order = {}, {}
  local key = BattleAnims.readScript(function() return 0 end, 0x0000, pool, order)
  eq(#pool[key], 0, "a blank pointer is an empty script")
end

-- ------- 2. framesets, OAM sets, names

do
  local byte = bank({
    0x01, 0x00, 0x06,       -- frame OAMSET_01, 6
    0x02, 0x01, 0x83,       -- frame $102, 3, X flip (bit 7 of the duration)
    0xff, 0xfd, 0x10,       -- wait 16
    0xff, 0xfc,             -- delete
  })
  local oamsets = {}
  oamsets[2] = "OAMSET_01"
  oamsets[0x103] = "OAMSET_102"
  local frames = BattleAnims.readFrameset(byte, 0x4000, oamsets)
  eq(#frames, 4, "three rows and the delete")
  eq(frames[1][2], "OAMSET_01", "a frame names its OAM set")
  eq(frames[1][3], 6, "and its duration")
  eq(frames[2][2], "OAMSET_102", "OAM set ids are words (283 sets)")
  eq(frames[2][3], 3, "the duration without the flip bits")
  eq(frames[2][4], 0x40, "the flip bits, one bit down")
  eq(frames[3][1], "wait", "$fd high byte is a wait")
  eq(frames[3][2], 0x10, "the wait's length")
  eq(frames[4][1], "delete", "$fc high byte is a delete")
  local ends = BattleAnims.readFrameset(bank({ 0x00, 0xff, 0x00 }), 0x4000, {})
  eq(ends[1][1], "end", "$ff high byte is end")
  local restarts = BattleAnims.readFrameset(bank({ 0x00, 0xfe, 0x00 }), 0x4000, {})
  eq(restarts[1][1], "restart", "$fe high byte is restart")
end

do
  local _, mem = bank({ 0x04, 0x02, 0x10, 0x40 })
  mem[0x4010], mem[0x4011], mem[0x4012], mem[0x4013] = 0xf8, 0xfc, 0x01, 0x20
  mem[0x4014], mem[0x4015], mem[0x4016], mem[0x4017] = 0x00, 0x00, 0x02, 0x00
  local function bytes(address, n)
    local out = {}
    for i = 0, n - 1 do out[i + 1] = mem[address + i] or 0 end
    return out
  end
  local set = BattleAnims.readOamset(bytes, 0x4000)
  eq(set.vtile, 4, "an OAM set's tile offset")
  eq(#set.sprites, 2, "and its sprite count")
  eq(set.sprites[1].y, 0xf8, "dbsprite's first byte is y")
  eq(set.sprites[1].attr, 0x20, "and its attributes")
end

eq(BattleAnims.engineName("object", "ANIM_OBJ_EMBER"), "BATTLE_ANIM_OBJ_EMBER", "object names in the engine's spelling")
eq(BattleAnims.engineName("func", "BATTLEANIMFUNC_EMBER"), "BATTLE_ANIM_FUNC_EMBER", "function names")
eq(BattleAnims.engineName("func", "BATTLEANIMFUNC_PURSUIT"), "BATTLE_ANIM_FUNC_BETA_PURSUIT",
  "Polished's Pursuit is Crystal's BETA_PURSUIT")
eq(BattleAnims.engineName("bg", "ANIM_BG_SHAKE_MON_X"), "BATTLE_BG_EFFECT_SHAKE_MON_X", "BG effect names")
eq(BattleAnims.engineName("gfx", "ANIM_GFX_HIT"), "BATTLE_ANIM_GFX_HIT", "graphics names")

-- ------- 3. the commands on the engine's runner

Commands.install(AnimRunner)
check(AnimRunner.COMMANDS.setobjpal ~= nil, "install adds Polished's commands to the engine's table")
eq(Commands.install(AnimRunner), 0, "a second install adds nothing")

-- A tiny dataset: a body that waits a frame, looped 3 times.
local function loopData(cmd, count)
  -- anim_statloop carries only the address; the count is wChangedStat's.
  local function row()
    if cmd == "statloop" then return { cmd, "0002" } end
    return { cmd, count, "0002" }
  end
  return {
    scripts = {
      ["0001"] = {
        { "setvar", 0 },
        { "incvar" }, { "wait", 0 },
        row(),
        { "ret" },
      },
      ["0002"] = { { "incvar" }, { "wait", 0 }, row(), { "ret" } },
    },
  }
end

local function runLoop(cmd, count, polished, changed)
  local runner = AnimRunner.new({ data = loopData(cmd, count) })
  runner.polished = polished
  runner.changedStat = changed
  runner:start("0001")
  for _ = 1, 20 do if not runner:step() then break end end
  return runner.var
end

eq(runLoop("loop", 3, true), 3, "a Polished loop of 3 runs its body 3 times (DoBattleAnimLoop)")
eq(runLoop("loop", 3, false), 3, "Crystal's scripts loop the ROM's count too (same DoBattleAnimLoop)")
eq(runLoop("loop", 0, false) > 3, true, "a loop of 0 loops until the frames run out")
eq(runLoop("loop", 1, true), 1, "a loop of 1 runs once")
eq(runLoop("statloop", 0, true, 0x20), 3, "statloop's count is wChangedStat's high nibble + 1")

do
  local runner = AnimRunner.new({ data = { scripts = { ["0001"] = {
    { "setobjpal", 4, 0x0b }, { "setbgpal", 8, 0xff }, { "clearopponenthud" },
    { "checkcriticalcapture" }, { "wait", 0 }, { "ret" } } } },
    battleTurn = 1, hooks = { criticalCapture = function() return true end } })
  runner:start("0001")
  runner:step()
  eq(#runner.palettes, 2, "palette commands are recorded in order")
  eq(runner.palettes[1].kind, "obj", "setobjpal records an OBJ slot")
  eq(runner.palettes[1].palette, 0x0b, "and the custom palette")
  eq(runner.palettes[2].slot, 8, "setbgpal keeps the USER sentinel for the view")
  eq(runner.obPals.PAL_BATTLE_OB_PLAYER, nil, "USER on the enemy's turn is not the player")
  eq(runner.picTint.enemy, nil, "and $ff is the enemy pic's own colours")
  eq(runner.hudCleared, "player", "on the enemy's turn the player's HUD is cleared")
  eq(runner.var, 0x10, "a critical capture sets bit 4 of the var")
end

-- ------- 4. the runner's Polished rules

local function dataset(objectCount)
  local objects, order = {}, {}
  for i = 1, objectCount do
    order[i] = "OBJ_" .. i
    objects[order[i]] = { frameset = "FS", func = "BATTLE_ANIM_FUNC_NULL", gfx = "G", flags = 1, fixY = 0x90 }
  end
  return {
    data = {
      objects = objects,
      framesets = { FS = { { "frame", "SET", 10, 0 }, { "end" } } },
      oamsets = { SET = { vtile = 0, sprites = (function()
        local s = {}
        for i = 1, 8 do s[i] = { y = 0, x = i * 8, tile = 0, attr = 0 } end
        return s
      end)() } },
    },
    constants = { battleAnimObjectOrder = order, battleAnimFramesetOrder = { "FS" } },
  }
end

do
  local d = dataset(10)
  local runner = AnimRunner.new({ data = d.data, constants = d.constants })
  Runner.polish(runner, { "BATTLE_ANIM_FRAMESET_HIT_BIG" })
  eq(runner.objects.framesetIds.BATTLE_ANIM_FRAMESET_HIT_BIG, 0, "a Crystal frameset name stands for its Crystal index")
  check(runner.polished, "the runner is marked Polished")
  for i = 1, 10 do runner.objects:queue(i - 1, 10, 10, 0) end
  runner.objects:playFrame()
  eq(#runner:oam(), 40, "five 8-sprite objects fill the 40 sprites")
  -- Struct 6 never ran: BattleAnimOAMUpdate's carry stops the pass.
  eq(runner.objects.structs[6].frame, 0xff, "the object after the 40th sprite does not run that frame")
  runner.objects:clearObjs()
  local live = 0
  for _, st in ipairs(runner.objects.structs) do if st.index ~= 0 then live = live + 1 end end
  eq(live, 0, "anim_clearobjs clears all ten structs (Polished fixed Crystal's 6 2/3)")
end

do
  local d = dataset(1)
  local function y(animId)
    local runner = AnimRunner.new({ data = d.data, constants = d.constants, battleTurn = 1, animId = animId })
    Runner.polish(runner)
    local st = runner.objects:queue(0, 40, 20, 0)
    return runner.objects:initBuffer(st).y
  end
  eq(y("TACKLE") - y("PSYSTRIKE"), 8, "Psystrike's object sits a tile higher on the enemy's side")
  eq(y("FRESH_SNACK"), y("PSYSTRIKE"), "Fresh Snack too")
  eq(y("KINESIS"), y("TACKLE"), "Crystal's Kinesis nudge is not Polished's")
end

-- setobjpal names the palette in force on each slot, for the view.
do
  local constants = {
    battleAnimObPaletteOrder = { "PAL_BATTLE_OB_ENEMY", "PAL_BATTLE_OB_PLAYER", "PAL_BATTLE_OB_GRAY" },
    battleAnimCustomPaletteOrder = { "PAL_BTLCUSTOM_GRAY", "PAL_BTLCUSTOM_BUBBLE" },
  }
  local runner = AnimRunner.new({ constants = constants, data = { scripts = { ["0001"] = {
    { "setobjpal", 2, 1 }, { "setobjpal", 0, 0 }, { "wait", 0 },
    { "setobjpal", 2, 0xff }, { "setobjpal", 9, 1 }, { "wait", 0 }, { "ret" } } } } })
  runner:start("0001")
  runner:step()
  eq(runner.obPals.PAL_BATTLE_OB_GRAY, "PAL_BTLCUSTOM_BUBBLE", "setobjpal puts a custom palette on a slot")
  eq(runner.obPals.PAL_BATTLE_OB_ENEMY, "PAL_BTLCUSTOM_GRAY", "slot 0 is the enemy's palette")
  runner:step()
  eq(runner.obPals.PAL_BATTLE_OB_GRAY, nil, "$ff puts the default back")
  eq(runner.bgPals[9], "PAL_BTLCUSTOM_BUBBLE", "slots 8 and 9 (the battlers' pictures) are BG palettes")
end

-- The pics' palettes: USER and TARGET by the turn, from either command.
do
  local constants = {
    battleAnimObPaletteOrder = { "PAL_BATTLE_OB_ENEMY", "PAL_BATTLE_OB_PLAYER" },
    battleAnimCustomPaletteOrder = { "PAL_BTLCUSTOM_GRAY", "PAL_BTLCUSTOM_FIRE" },
  }
  local runner = AnimRunner.new({ constants = constants, battleTurn = 0, data = { scripts = { ["0001"] = {
    { "setbgpal", 8, 1 }, { "setobjpal", 9, 0 }, { "wait", 0 },
    { "setbgpal", 8, 0xff }, { "wait", 0 }, { "ret" } } } } })
  runner:start("0001")
  runner:step()
  eq(runner.picTint.player, "PAL_BTLCUSTOM_FIRE", "USER on the player's turn tints the player's pic")
  eq(runner.picTint.enemy, "PAL_BTLCUSTOM_GRAY", "TARGET the enemy's, through setobjpal too")
  eq(runner.obPals.PAL_BATTLE_OB_PLAYER, "PAL_BTLCUSTOM_FIRE", "and the battler's object palette with it")
  runner:step()
  eq(runner.picTint.player, nil, "$ff gives the pic its own colours back")
end

do -- The view's side: drawPic's colours are the tint while the side has one.
  local Play = require("cart.runtime.battle.anims.Play")
  Play.data = { customPalettes = { PAL_BTLCUSTOM_FIRE = "fire" } }
  local state = { anim = { cartPolished = true, picTint = { enemy = "PAL_BTLCUSTOM_FIRE" } } }
  eq(Play.tintFor(state, false), "fire", "the enemy's pic draws in the tint")
  eq(Play.tintFor(state, true), nil, "the player's in its own colours")
  state.anim.cartPolished = nil
  eq(Play.tintFor(state, false), nil, "a Crystal animation tints nothing")
end

-- ------- 5. the ported object functions

local Functions = require("cart.runtime.battle.anims.Functions")
local AnimObjects = require("src.battle.gen2.AnimObjects")

local function struct(fields)
  local st = { jt = 0, var1 = 0, var2 = 0, x = 0, y = 0, xOffset = 0, yOffset = 0, fixY = 0,
    param = 0, index = 1, frame = 0, duration = 0, framesetId = 0 }
  for k, v in pairs(fields or {}) do st[k] = v end
  return st
end
local pool = { framesetIds = { BATTLEANIMFRAMESET_22 = 0x22, BATTLEANIMFRAMESET_57 = 0x57,
  BATTLEANIMFRAMESET_58 = 0x58, BATTLEANIMFRAMESET_28 = 0x28, BATTLEANIMFRAMESET_29 = 0x29 } }
function pool:framesetId(name) return self.framesetIds[name] end

for _, name in ipairs({ "BUBBLE", "SURF", "LEECH_SEED", "PETAL_DANCE", "SPIKES", "BETA_PURSUIT", "WATER_GUN" }) do
  local full = "BATTLE_ANIM_FUNC_" .. name
  check(Functions.FUNCTIONS[full] ~= nil, full .. " is ported")
  check(Functions.lookup(full) ~= AnimObjects.FUNCTIONS[full], full .. ": the port comes before the engine's")
end
eq(Functions.lookup("BATTLE_ANIM_FUNC_NULL"), AnimObjects.FUNCTIONS.BATTLE_ANIM_FUNC_NULL,
  "a function with no port is the engine's")

do -- Bubble: the frame its rise ends it already drifts (.next falls into .two).
  local st = struct({ jt = 1, var1 = 0, x = 0x40, y = 0x50, param = 0x10 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_BUBBLE(pool, st)
  eq(st.jt, 2, "Bubble moves on to its drift")
  eq(st.framesetId, 0x22, "with Polished's frameset $22")
  eq(st.var1, 0x60, "and drifts on the same frame")
end

do -- Leech Seed and Spikes: the arc's sine is of VAR2 before the decrement.
  local st = struct({ jt = 1, var2 = 0x30, param = 0x10 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_SPIKES(pool, st)
  eq(st.var2, 0x2f, "VAR2 counts down")
  eq(st.yOffset, AnimObjects.sine(0x30, 0x20), "the sine is VAR2's value before it")
  st = struct({ jt = 1, var2 = 0x1f })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_LEECH_SEED(pool, st)
  eq(st.framesetId, 0x57, "Leech Seed lands with frameset $57")
  eq(st.var2, 0x40, "and waits $40 frames")
end

do -- Petal Dance: VAR2 grows by 2 every 4 frames and stops at $30.
  local st = struct({ var1 = 3, var2 = 0x10 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_PETAL_DANCE(pool, st)
  eq(st.var2, 0x12, "every fourth frame the spiral widens by 2")
  st = struct({ var1 = 3, var2 = 0x30 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_PETAL_DANCE(pool, st)
  eq(st.index, 0, "at $30 the petal is gone")
end

do -- Surf: the wave stops climbing when the one-byte sum is under $10.
  local hram = {}
  local surfPool = { hram = hram }
  local st = struct({ jt = 1, y = 0x04, param = 0, var1 = 0x30 })
  local offset = AnimObjects.sine(0x30, 0x10)
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_SURF(surfPool, st)
  local sum = (offset + 3) % 256
  if sum < 0x10 then
    eq(st.var1, 0x30, "a sum under $10 stops the climb")
  else
    eq(hram.lyStart, sum - 0x10, "the wave's top is the one-byte sum minus $10")
  end
end

do -- Water Gun: 3.3.0's stream lands at $2c, not at Crystal's $30.
  local waterGun = Functions.FUNCTIONS.BATTLE_ANIM_FUNC_WATER_GUN
  local st = struct({ jt = 1, y = 0x2c, param = 0x08, oamFlags = 0xff })
  waterGun(pool, st)
  eq(st.jt, 1, "at $2c it still flies")
  st = struct({ jt = 1, y = 0x2b, yOffset = 5, oamFlags = 0xff })
  waterGun(pool, st)
  eq(st.y, 0x2c, "past it, it lands there")
  eq(st.framesetId, 0x28, "with frameset $28")
  eq(st.oamFlags, 1, "keeping only the first flag")
  eq(st.yOffset, 1, "and runs down on the same frame")
  st.yOffset = 0x18
  waterGun(pool, st)
  eq(st.framesetId, 0x29, "until $18, where it splashes")
end

do -- Pursuit on a switch-out: the first frame already moves.
  local st = struct({ param = 1, yOffset = 0 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_BETA_PURSUIT(nil, st)
  eq(st.jt, 2, "param 1 goes to the rise")
  eq(st.yOffset, 0xfc, "and rises 4 on the same frame")
end

-- PR 3: Polished's own functions.
check(#(function()
  local missing = {}
  for _, name in ipairs({ "HIDDEN_POWER_FAST", "PAUSE_THEN_RUSH", "ROCK_TOMB", "POWER_GEM", "BUBBLE_SPLASH",
      "AIR_CUTTER", "RADIAL_MOVE_OUT", "RADIAL_MOVE_OUT_SLOW", "RADIAL_MOVE_OUT_VERY_SLOW", "RADIAL_MOVE_OUT_FAST",
      "RADIAL_MOVE_OUT_SPORE", "RADIAL_MOVE_OUT_STATS", "POWER_UP", "ROOST", "LAST_RESORT", "DARK_PULSE",
      "SPIRAL_DESCENT_FAST", "RADIAL_MOVE_IN", "NIGHT_SLASH" }) do
    if not Functions.FUNCTIONS["BATTLE_ANIM_FUNC_" .. name] then missing[#missing + 1] = name end
  end
  return missing
end)() == 0, "Polished's new object functions are ported (Moon and the ball's wait for PR 5)")

do -- RadialMoveOut: VAR3 takes the direction, the radius grows by speed/2.
  local st = struct({ param = 0x10 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_RADIAL_MOVE_OUT(pool, st)
  eq(st.var3, AnimObjects.swap(0x20), "the direction is `add a; swap a` of PARAM")
  eq(st.var1 * 256 + st.var2, 12 * 0x80, "and the radius grows by 6 pixels")
  eq(st.yOffset, AnimObjects.sine(0x10, 0), "drawn at the radius before the step")
  st = struct({ jt = 1, var1 = 79, param = 0 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_RADIAL_MOVE_OUT(pool, st)
  eq(st.index, 0, "it is gone at radius 80")
end

do -- RadialMoveIn: from radius 40 down 4.5 a frame; under 4.5 it is gone.
  local st = struct({ param = 0x08 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_RADIAL_MOVE_IN(pool, st)
  eq(st.var1 * 256 + st.var2, 40 * 256 - 0x480, "the radius shrinks by 4.5")
  st = struct({ jt = 1, var1 = 4, var2 = 0x7f })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_RADIAL_MOVE_IN(pool, st)
  eq(st.index, 0, "under 4.5 it is gone")
end

do -- Bubble Splash: the rightward speed band reads PARAM whole.
  local st = struct({ param = 0x50, x = 0x40 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_BUBBLE_SPLASH(pool, st)
  eq(st.x, 0x41, "PARAM $50 drifts a pixel a frame (ScatterHorizontal's $100)")
  st = struct({ param = 0xd0, x = 0x40 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_BUBBLE_SPLASH(pool, st)
  eq(st.x, 0x3e, "leftward, PARAM is masked to its radius first ($200)")
end

do -- Dark Pulse: the upper half sits behind the mon (VAR3 bit 3).
  local st = struct({ param = 0x30 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_DARK_PULSE(pool, st)
  check(bit.band(st.var3, 8) ~= 0, "NW to NE take priority")
  st = struct({ param = 0x38, var1 = 0x40 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_DARK_PULSE(pool, st)
  eq(bit.band(st.var3, 8), 0, "NE drops it once out far enough")
  st = struct({ param = 0x20, var1 = 0x40 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_DARK_PULSE(pool, st)
  eq(st.index, 0, "W ends early")
end

do -- Power Gem: YOFFSET:VAR1 falls by $80 a frame (hPushOAM is $ff80).
  local st = struct({ yOffset = 0x10, var1 = 0 })
  Functions.FUNCTIONS.BATTLE_ANIM_FUNC_POWER_GEM(pool, st)
  eq(st.yOffset * 256 + st.var1, 0x0f80, "half a pixel up")
end

-- The BG effects.
local Effects = require("cart.runtime.battle.anims.Effects")
do
  local BgEffects = require("src.battle.gen2.BgEffects")
  local bg = BgEffects.new({}, { battleTurn = 0 })
  local st = { func = "BATTLE_BG_EFFECT_SHAKE_MON_X", jt = 0, turn = 0x20, param = 3 }
  Effects.EFFECTS.BATTLE_BG_EFFECT_SHAKE_MON_X(bg, st)
  eq(st.jt, 1, "Shake Mon X starts")
  eq(st.turn, 0x22, "its timer is the turn byte's high nybble")
  eq(bg.lcdc, "SCX", "on the mon's rows' horizontal scroll")
  Effects.EFFECTS.BATTLE_BG_EFFECT_SHAKE_MON_X(bg, st)
  eq(bg.lyBackup[bg.lyStart], 3, "the rows move PARAM pixels")
  Effects.EFFECTS.BATTLE_BG_EFFECT_SHAKE_MON_X(bg, st)
  eq(st.param, 0xfd, "and swing the other way when the timer runs out")
  local y = { func = "BATTLE_BG_EFFECT_SHAKE_MON_Y", jt = 1, turn = 0x11, param = 2 }
  Effects.EFFECTS.BATTLE_BG_EFFECT_SHAKE_MON_Y(bg, y)
  eq(y.param, 0x82, "Shake Mon Y toggles to its rest half")
  local full = { func = "BATTLE_BG_EFFECT_CYCLE_OBPALS_GRAY_AND_YELLOW_FULL_SHIFT", jt = 0, turn = 0, param = 1 }
  Effects.EFFECTS.BATTLE_BG_EFFECT_CYCLE_OBPALS_GRAY_AND_YELLOW_FULL_SHIFT(bg, full)
  eq(bg.obp0, 2 * 64 + 1 * 16 + 0 * 4 + 3, "the full shift's second step: dc 2, 1, 0, 3")
end

-- Dynamic framesets: VAR3 picks the flip, the priority and the tile.
do
  local d = dataset(1)
  d.constants.battleAnimFramesetOrder = { "FS", "BATTLEANIMFRAMESET_BUG_BUZZ" }
  d.data.framesets.BATTLEANIMFRAMESET_BUG_BUZZ = d.data.framesets.FS
  local runner = AnimRunner.new({ data = d.data, constants = d.constants })
  Runner.polish(runner)
  eq(runner.objects.firstDynamic, 1, "the first dynamic frameset is found by name")
  local st = runner.objects:queue(0, 40, 20, 0)
  st.framesetId = 1
  st.var3 = 0x0a -- N, behind the mon
  local flags, tile = Runner.dynamic(runner.objects, st)
  eq(flags, 0x80 + 0x40, "N is a Y flip, and bit 3 adds the priority")
  eq(tile, 4, "with the sheet's N tile")
  st.framesetId = 0
  eq(Runner.dynamic(runner.objects, st), nil, "a frameset before the first dynamic one is left alone")
end

-- ------- 6. readiness (decision 3)

local Ready = require("cart.runtime.battle.anims.Ready")
do
  local data = {
    constants = { battleAnimObjectOrder = { "OBJ_OK", "OBJ_NEW" }, battleBgEffectOrder = { "BATTLE_BG_EFFECT_NEW" } },
    objects = { OBJ_OK = { func = "BATTLE_ANIM_FUNC_NULL" }, OBJ_NEW = { func = "BATTLE_ANIM_FUNC_NOT_PORTED" } },
    scripts = {
      ok = { { "obj", 0, 0, 0, 0 }, { "setobjpal", 2, 1 }, { "wait", 1 }, { "ret" } },
      branch = { { "if_param_equal", 1, "sub" }, { "ret" } },
      sub = { { "obj", 1, 0, 0, 0 }, { "ret" } },
      effect = { { "bgeffect", 0, 0, 0, 0 }, { "ret" } },
      pic = { { "setobjpal", 8, 1 }, { "setbgpal", 9, 1 }, { "setbgpal", 0, 1 }, { "ret" } },
      bg = { { "setbgpal", 7, 1 }, { "ret" } },
      whole = { { "setbgpal", 0, 1 }, { "setbgpal", 1, 1 }, { "setbgpal", 2, 1 }, { "setbgpal", 3, 1 },
        { "setbgpal", 4, 1 }, { "setbgpal", 5, 1 }, { "setbgpal", 6, 1 }, { "call", "rest" }, { "ret" } },
      rest = { { "setbgpal", 7, 1 }, { "ret" } },
      mixed = { { "setbgpal", 0, 1 }, { "setbgpal", 1, 1 }, { "setbgpal", 2, 1 }, { "setbgpal", 3, 1 },
        { "setbgpal", 4, 1 }, { "setbgpal", 5, 1 }, { "setbgpal", 6, 1 }, { "setbgpal", 7, 2 }, { "ret" } },
    },
  }
  eq(#Ready.needs(data, "ok", { view = true }), 0, "a script of known pieces is ready")
  eq(Ready.needs(data, "branch")[1], "BATTLE_ANIM_FUNC_NOT_PORTED",
    "a function reached only through a branch is missing too")
  eq(Ready.needs(data, "effect")[1], "BATTLE_BG_EFFECT_NEW", "a missing BG effect is missing")
  eq(#Ready.needs(data, "pic"), 0, "a picture tint is fine for the comparison")
  eq(#Ready.needs(data, "pic", { view = true }), 0, "and for the view since PR 4")
  eq(Ready.needs(data, "bg", { view = true })[1], "setbgpal on the HUD", "the HUD's palettes are not tinted")
  eq(#Ready.needs(data, "whole", { view = true }), 0,
    "all eight BG palettes on one palette (Dazzling Gleam) is drawable, through a call too")
  eq(Ready.needs(data, "mixed", { view = true })[1], "setbgpal on the HUD",
    "eight BG palettes on two palettes is not")
end

-- ------- 7. the game's side (Play)

local Play = require("cart.runtime.battle.anims.Play")
do
  local data = {
    constants = { battleAnimObjectOrder = {}, battleBgEffectOrder = {} },
    objects = {},
    scripts = { a = { { "wait", 1 }, { "ret" } }, b = { { "setbgpal", 2, 1 }, { "ret" } } },
    moves = { AQUA_JET = "a", DAZZLINGLEAM = "b", TACKLE = "a", ASTONISH = "a" },
  }
  eq(next(Play.DIFFERS), nil, "no move differs from the ROM any more")
  Play.DIFFERS.ASTONISH = "differs from the ROM"
  local playing, fallback, keys = Play.choose(data)
  Play.DIFFERS.ASTONISH = nil
  eq(table.concat(playing, ","), "AQUA_JET,TACKLE", "every ready move plays (PR 4: the classic ones too)")
  eq(keys.AQUA_JET, "a", "from its own script")
  eq(#fallback, 2, "the others keep their fallback")
  eq(fallback[1].move, "ASTONISH", "listed by name")
  check(fallback[1].why:find("differs") ~= nil, "a move the comparison found different says so")
  check(fallback[2].why:find("setbgpal") ~= nil, "a move that is not ready says what it needs")
end

do -- A borrowed script (gpicart's playtest: Bulldoze read as no animation).
  local data = {
    constants = { battleAnimObjectOrder = {}, battleBgEffectOrder = {} },
    objects = {},
    scripts = { quake = { { "wait", 1 }, { "ret" } }, rocks = { { "wait", 2 }, { "ret" } } },
    moves = { BULLDOZE = "quake", MAGNITUDE = "rocks", EARTHQUAKE = "quake" },
  }
  eq(Play.BORROWED.BULLDOZE, "MAGNITUDE", "Bulldoze borrows Magnitude's script")
  local _, _, keys = Play.choose(data)
  eq(keys.BULLDOZE, "rocks", "Bulldoze plays Magnitude's script")
  eq(keys.MAGNITUDE, "rocks", "Magnitude keeps its own")
  eq(keys.EARTHQUAKE, "quake", "and the other moves theirs")
  eq(data.moves.BULLDOZE, "quake", "the dataset itself is left as it is")
end

do -- A composed script (gpicart's playtest: Earth Power, lava geysers).
  local function order(prefix, names)
    local out = {}
    for i, n in ipairs(names) do out[i] = prefix .. n end
    return out
  end
  local constants = {
    battleAnimObjectOrder = order("BATTLE_ANIM_OBJ_", { "HIT", "EMBER", "HYDRO_PUMP" }),
    battleBgEffectOrder = order("BATTLE_BG_EFFECT_",
      { "NONE", "SHOW_MON", "NIGHT_SHADE", "BATTLEROBJ_2ROW", "SHAKE_SCREEN_X" }),
    battleAnimGfxOrder = order("BATTLE_ANIM_GFX_", { "HIT", "FIRE", "WATER" }),
    battleAnimObPaletteOrder = order("PAL_BATTLE_OB_", { "ENEMY", "PLAYER", "GRAY", "YELLOW", "RED", "GREEN", "BLUE" }),
    battleAnimCustomPaletteOrder = order("PAL_BTLCUSTOM_", { "GRAY", "FIRE" }),
  }
  local data = {
    constants = constants, objects = {},
    scripts = { own = { { "wait", 1 }, { "ret" } } },
    moves = { EARTH_POWER = "own", TACKLE = "own" },
  }
  local map = Play.moveScripts(data)
  local key = Play.composedKey("EARTH_POWER")
  eq(map.EARTH_POWER, key, "Earth Power plays the cart's script")
  eq(map.TACKLE, "own", "the other moves keep theirs")
  eq(data.moves.EARTH_POWER, "own", "the dataset's move table is left as it is")
  local rows = data.scripts[key]
  eq(rows[1][1], "setobjpal", "it starts on the fire palette")
  eq(rows[1][2], 6, "over OB BLUE (the columns)")
  eq(rows[1][3], 1, "with PAL_BTLCUSTOM_FIRE")
  local columns, embers = 0, 0
  for _, row in ipairs(rows) do
    if row[1] == "obj" and row[2] == 2 then columns = columns + 1 end
    if row[1] == "obj" and row[2] == 1 then embers = embers + 1 end
  end
  eq(columns, 7, "seven lava columns")
  eq(embers, 3, "with embers at their foot")
  eq(rows[#rows][1], "ret", "and it ends")
  Play.moveScripts(data)
  eq(data.scripts[key], rows, "composed once")

  -- In a battle staged in 3D, the same rows without the dark background.
  local rows3d = data.scripts[Play.composedKey3d("EARTH_POWER")]
  local function count(list, cmd)
    local n = 0
    for _, row in ipairs(list) do if row[1] == cmd then n = n + 1 end end
    return n
  end
  eq(count(rows, "bgp"), 1, "the 2D script darkens the background")
  eq(count(rows3d, "bgp"), 0, "the 3D one does not")
  eq(#rows3d, #rows - 1, "and is otherwise the same")
  local saved = Play.data
  Play.data = data
  local voxel = { bgMode = function() return "voxel" end }
  local flat = { bgMode = function() return "gbc" end }
  eq(Play.stagedKey(voxel, key), Play.composedKey3d("EARTH_POWER"), "3D battles play the 3D version")
  eq(Play.stagedKey(flat, key), key, "2D battles the 2D one")
  eq(Play.stagedKey(voxel, "own"), "own", "Polished's own scripts are left alone")
  eq(Play.stagedKey({}, key), key, "a battle without a mode plays the 2D one")
  Play.data = saved

  -- Earthquake: rocks under both sides while the screen shakes both ways.
  constants.battleAnimObjectOrder[#constants.battleAnimObjectOrder + 1] = "BATTLE_ANIM_OBJ_ROCK_SMASH"
  constants.battleBgEffectOrder[#constants.battleBgEffectOrder + 1] = "BATTLE_BG_EFFECT_SHAKE_SCREEN_Y"
  constants.battleAnimGfxOrder[#constants.battleAnimGfxOrder + 1] = "BATTLE_ANIM_GFX_ROCKS"
  local quake = { constants = constants, objects = {},
    scripts = { own = { { "ret" } } }, moves = { EARTHQUAKE = "own" } }
  eq(Play.moveScripts(quake).EARTHQUAKE, Play.composedKey("EARTHQUAKE"), "Earthquake plays the cart's script")
  local qrows = quake.scripts[Play.composedKey("EARTHQUAKE")]
  local shakes, foe, player = {}, 0, 0
  for _, row in ipairs(qrows) do
    if row[1] == "bgeffect" then shakes[#shakes + 1] = row[2] end
    if row[1] == "obj" and row[4] == 72 then foe = foe + 1 end
    if row[1] == "obj" and row[4] == 104 then player = player + 1 end
  end
  eq(#shakes, 2, "two shakes")
  check(shakes[1] ~= shakes[2], "one per axis")
  check(foe > 0 and player > 0, "rocks under both sides")

  -- Dazzling Gleam: a ring around the user, a stream of sparkles to the
  -- foe, the screen pink and a second ring around the foe.
  local objs = constants.battleAnimObjectOrder
  for _, n in ipairs({ "DAZZLE", "PULSING_SPARKLE", "GLIMMER", "HIT_BIG_YFIX" }) do
    objs[#objs + 1] = "BATTLE_ANIM_OBJ_" .. n
  end
  local bgs = constants.battleBgEffectOrder
  for _, n in ipairs({ "ALTERNATE_HUES", "CYCLE_OBPALS_GRAY_AND_YELLOW", "FLASH_INVERTED",
    "CYCLE_MON_LIGHT_DARK_REPEATING" }) do
    bgs[#bgs + 1] = "BATTLE_BG_EFFECT_" .. n
  end
  for _, n in ipairs({ "HIT_2", "SHINE", "SPEED" }) do
    constants.battleAnimGfxOrder[#constants.battleAnimGfxOrder + 1] = "BATTLE_ANIM_GFX_" .. n
  end
  for _, n in ipairs({ "TRI_COLOR", "VERY_BRIGHT_PINK" }) do
    constants.battleAnimCustomPaletteOrder[#constants.battleAnimCustomPaletteOrder + 1] = "PAL_BTLCUSTOM_" .. n
  end
  local index = {}
  for i, n in ipairs(objs) do index[n] = i - 1 end
  local gleam = { constants = constants, objects = {},
    scripts = { own = { { "ret" } } }, moves = { DAZZLINGLEAM = "own" } }
  eq(Play.moveScripts(gleam).DAZZLINGLEAM, Play.composedKey("DAZZLINGLEAM"), "Dazzling Gleam plays the cart's script")
  local grows = gleam.scripts[Play.composedKey("DAZZLINGLEAM")]
  local userRing, foeRing, stream, pinkSlots = 0, 0, 0, {}
  local pink = #constants.battleAnimCustomPaletteOrder - 1
  for _, row in ipairs(grows) do
    if row[1] == "obj" and row[2] == index.BATTLE_ANIM_OBJ_DAZZLE then
      if row[3] < 80 then userRing = userRing + 1 else foeRing = foeRing + 1 end
    end
    if row[1] == "obj" and row[2] == index.BATTLE_ANIM_OBJ_PULSING_SPARKLE and row[5] > 0 then stream = stream + 1 end
    if row[1] == "setbgpal" and row[3] == pink then pinkSlots[#pinkSlots + 1] = row[2] end
  end
  eq(userRing, 8, "a ring of eight sparkles around the user")
  check(stream >= 6, "a stream of moving sparkles to the foe")
  eq(foeRing, 8, "and a ring around the foe")
  eq(table.concat(pinkSlots, ","), "0,1,2,3,4,5,6,7", "every BG palette goes pink")
  eq(grows[#grows][1], "ret", "and it ends")

  -- A dataset without one of its pieces keeps Polished's own script.
  local bare = { constants = { battleAnimObjectOrder = {} }, objects = {},
    scripts = { own = { { "ret" } } }, moves = { EARTH_POWER = "own" } }
  eq(Play.moveScripts(bare).EARTH_POWER, "own", "a missing piece falls back to the move's own script")
end

do -- The tile dict's overflow into the first object struct (Astonish).
  local runner = AnimRunner.new({ data = { scripts = {} },
    constants = { battleAnimGfxOrder = { "BATTLE_ANIM_GFX_HIT", "BATTLE_ANIM_GFX_ENEMYFEET" } } })
  Runner.polish(runner, nil)
  runner:loadGfx({ "BATTLE_ANIM_GFX_HIT", "BATTLE_ANIM_GFX_HIT" })
  runner:loadBattlerGfx(1)
  eq(runner.objects.structs[1].index, 0, "with room in the dict the objects are untouched")
  runner:loadBattlerGfx(1)
  local st = runner.objects.structs[1]
  eq(runner.tileDict[5].gfx, "BATTLE_ANIM_GFX_PLAYERHEAD", "the last dict entry takes the player's head")
  eq(st.index, 1, "the enemy's feet land in the first struct's INDEX")
  eq(st.oamFlags, AnimRunner.BATTLER_TILES.oneRow.enemy, "and their tile in its OAMFLAGS")
  eq(st.frame, 0, "a cleared struct reads frame 0")
end

do -- The animations that are not moves (PR 5).
  local data = {
    constants = { battleAnimObjectOrder = {}, battleBgEffectOrder = {} },
    objects = {},
    scripts = { a = { { "wait", 1 }, { "ret" } }, b = { { "setbgpal", 2, 1 }, { "ret" } } },
    ids = { ANIM_STAT_UP = "a", ANIM_THROW_POKE_BALL = "a", ANIM_HUD = "b" },
  }
  local playing, fallback, keys = Play.chooseIds(data)
  eq(table.concat(playing, ","), "ANIM_STAT_UP,ANIM_THROW_POKE_BALL", "every ready id plays (the ball throw too)")
  eq(keys.ANIM_STAT_UP, "a", "from its own script")
  eq(#fallback, 1, "the HUD tint does not")
  Play.keys, Play.idKeys = { TACKLE = "t" }, keys
  eq(Play.keyForStart({ isMove = true, animId = "TACKLE" }), "t", "a move's start finds the move's script")
  eq(Play.keyForStart({ animId = "ANIM_STAT_UP" }), "a", "an id's start finds the id's script")
  eq(Play.keyForStart({ isMove = true, animId = "ANIM_STAT_UP" }), nil, "a move is never looked up as an id")
  eq(Play.keyForStart({ animId = "ANIM_WOBBLE" }), nil, "an id Polished lacks keeps Crystal's")
  eq(Play.changedStat("speed", 2), 0x12, "wChangedStat: stages minus one, then the stat")
  eq(Play.changedStat("attack", -1), 0x00, "a fall of one")
  eq(Play.changedStat("attack", 12), 0xb0, "a maxed stat")
  eq(Play.statAnimsOn(), false, "stat animations need both scripts")
  Play.idKeys.ANIM_STAT_DOWN = "a"
  eq(Play.statAnimsOn(), true, "and play with both")
  local started
  local state = {
    turnFor = function(_, side) return side == "enemy" and 1 or 0 end,
    startAnim = function(self, key, o) started = { key = key, o = o } self.anim = {} return true end,
  }
  eq(Play.startStatAnim(state, { kind = "stage", side = "enemy", stat = "defense", stages = -2 }), true,
    "a stat change starts its animation")
  eq(started.o.animId, "ANIM_STAT_DOWN", "a fall plays ANIM_STAT_DOWN")
  eq(started.o.turn, 1, "on the side whose stat changed")
  eq(started.o.param, 1, "with the stat as the param")
  eq(state.anim.changedStat, 0x11, "and the stages in wChangedStat")
  state.game = { options = { battleScene = false } }
  eq(Play.startStatAnim(state, { kind = "stage", side = "enemy", stat = "defense", stages = 1 }), false,
    "none with BATTLE SCENE off")
  Play.keys, Play.idKeys = nil, nil
end

do -- The ball throw (PR 5).
  eq(Play.ballParam(0, "GREAT_BALL"), 0xff, "a blocked ball is Polished's -1")
  eq(Play.ballParam(1, "MASTER_BALL"), 4, "the Master Ball is Polished's MASTER_BALL")
  eq(Play.ballParam(2, "GREAT_BALL"), 1, "any other ball takes the plain branch")
  eq(Play.ballSheet("GREAT_BALL"), "assets/generated/gfx/battle_balls/great_ball.png", "the ball's own sheet")
  eq(Play.ballSheet("PARK_BALL"), "assets/generated/gfx/battle_balls/park_ball.png", "the Park Ball's")
  eq(Play.ballSheet("POTION"), "assets/generated/gfx/battle_balls/poke_ball.png", "a non-ball draws the Poke Ball")
  local W, K = { 255, 255, 255 }, { 0, 0, 0 }
  local colors = Play.ballColors("GREAT_BALL", { GREAT_BALL = { "a", "b" } },
    { PAL_BATTLE_OB_RED = { W, "r1", "r2", K }, PAL_BATTLE_OB_GREEN = { W, "g1", "g2", K } })
  eq(colors.PAL_BATTLE_OB_RED[2] .. colors.PAL_BATTLE_OB_RED[3], "ab", "RED takes the ball's two colours")
  eq(colors.PAL_BATTLE_OB_GREEN[2][1], 255, "GREEN's second colour turns white")
  eq(colors.PAL_BATTLE_OB_GREEN[3], "g2", "and keeps the rest")
  eq(Play.ballColors("GREAT_BALL", nil, {}), nil, "no colours without the item palettes")
  local view = { runner = { cartBallColors = colors } }
  eq(Play.objPalette(view, "PAL_BATTLE_OB_RED")[2], "a", "the view draws the ball's colours")

  -- The critical capture's stars: a patched copy of the critical arm and
  -- the common tail, for one runner only.
  local scripts = {
    ["41f2"] = { { "3gfx", 11, 81, 7 }, { "checkcriticalcapture" }, { "if_var_equal", 16, "4209" },
      { "jump", "420c" } },
    ["4209"] = { { "sound", 25, 210 }, { "obj", 21, 68, 92, 64 }, { "jump", "428c" } },
    ["420c"] = { { "obj", 21, 68, 92, 64 }, { "jump", "428c" } },
    ["428c"] = { { "bgeffect", 13, 0, 0, 0 }, { "wait", 8 }, { "incobj", 3 }, { "incobj", 4 },
      { "wait", 16 }, { "sound", 1, 21 }, { "incobj", 1 }, { "ret" } },
  }
  local animConstants = { battleAnimGfxOrder = {} }
  for i = 1, 18 do animConstants.battleAnimGfxOrder[i] = "GFX" .. i end
  animConstants.battleAnimGfxOrder[18] = "BATTLE_ANIM_GFX_SPEED"
  local arm, tail = Play.criticalBlocks(scripts, animConstants, Play.criticalArm(scripts["41f2"]))
  eq(Play.criticalArm(scripts["420c"]), nil, "no critical arm in a block without the test")
  eq(arm[#arm][2], Play.CRITICAL_TAIL, "the critical arm jumps to the copied tail")
  eq(#tail, 12, "the tail gains four stars")
  eq(tail[7][1] .. tail[7][2], "obj" .. Play.STAR_OBJECT, "right as the halves shut")
  eq(tail[6][1] .. tail[6][3], "sound21", "(on the click after incobj 3 and 4)")
  eq(#scripts["428c"], 8, "the shared tail is untouched")
  local objects = { BATTLE_ANIM_OBJ_MASTER_BALL_SPARKLE = { gfx = "BATTLE_ANIM_GFX_SPEED", func = "BATTLE_ANIM_FUNC_RECOVER",
    frameset = "BATTLEANIMFRAMESET_30", palette = "PAL_BATTLE_OB_BROWN" } }
  local critRunner = AnimRunner.new({ data = { scripts = scripts, objects = objects }, constants = animConstants })
  critRunner:start("41f2")
  check(Play.criticalStars(critRunner), "a critical throw gets the stars")
  local starObj = objects[Play.STAR_OBJECT]
  eq(starObj and starObj.func, "CART_FUNC_STAR_BURST", "the star is the sparkle flying out")
  eq(starObj.frameset .. starObj.palette, "BATTLEANIMFRAMESET_30PAL_BATTLE_OB_BROWN", "with the sparkle's look")
  eq(objects.BATTLE_ANIM_OBJ_MASTER_BALL_SPARKLE.func, "BATTLE_ANIM_FUNC_RECOVER", "the Master Ball's own is untouched")
  local burst = Functions.lookup("CART_FUNC_STAR_BURST")
  local star = { jt = 0, param = 0, index = 1, xOffset = 0, yOffset = 0 }
  local far = 0
  for _ = 1, 30 do
    if star.index == 0 then break end
    burst(nil, star)
    local x, y = star.xOffset, star.yOffset
    if x > 127 then x = x - 256 end
    if y > 127 then y = y - 256 end
    far = math.max(far, math.abs(x) + math.abs(y))
  end
  check(far > 20, "the star flies out (%d)", far)
  eq(star.index, 0, "and is gone at radius 24")
  local armRows = critRunner:scriptRows("4209")
  eq(armRows[1][1] .. armRows[1][5], "4gfx17", "the arm loads the sparkle's sheet as the fourth gfx")
  eq(#critRunner:scriptRows(Play.CRITICAL_TAIL), 12, "and reads the copied tail")
  eq(#scripts["4209"], 3, "the shared arm is untouched")
  local plainRunner = AnimRunner.new({ data = { scripts = scripts, objects = objects }, constants = animConstants })
  plainRunner:start("41f2")
  eq(plainRunner:scriptRows(Play.CRITICAL_TAIL), nil, "another runner never sees the copy")
  eq(Play.criticalBlocks({ ["4209"] = { { "ret" } } }, animConstants, "4209"), nil,
    "an unknown shape plays the ROM's throw")

  local ballPool = { framesetId = function(_, name) return name == "BATTLEANIMFRAMESET_0C" and 12 or 9 end, env = {} }
  local st = { jt = 12, var3 = 0, xOffset = 0 }
  Functions.lookup("BATTLE_ANIM_FUNC_POKEBALL")(ballPool, st)
  eq(st.jt, 13, "row 12 starts the critical shake")
  eq(st.var3, 0x10, "for $10 frames")
  eq(st.framesetId, 12, "on frameset $0c")
  st.jt = 14
  Functions.lookup("BATTLE_ANIM_FUNC_POKEBALL")(ballPool, st)
  eq(st.var3, 0x0f, "row 14 counts down")
  eq(st.xOffset, require("src.battle.gen2.AnimObjects").sine(0, 2), "and rocks on the sine")
  st.var3 = 0
  Functions.lookup("BATTLE_ANIM_FUNC_POKEBALL")(ballPool, st)
  eq(st.jt, 15, "then stops")
  eq(st.framesetId, 9, "back on frameset $09")
  local bg = { jt = 0 }
  Functions.lookup("BATTLE_ANIM_FUNC_POKE_BALL_BG")(ballPool, bg)
  eq(bg.palette, "PAL_BATTLE_OB_GREEN", "the ball's white half starts GREEN")
  eq(bg.jt, 1, "and moves on")
  check(Functions.lookup("BATTLE_ANIM_FUNC_MOON") ~= nil, "MOON is Strength's code")
  local runner = { list = { "a", "b", "c" }, other = 7 }
  function runner:oam() return self.list end
  local drawn = Play.inPriority(runner)
  eq(table.concat(drawn:oam(), ""), "cba", "the view gets the OAM last to first (lower index in front)")
  eq(drawn.other, 7, "and the rest of the runner as it is")
end

do
  Play.data = { customPalettes = { PAL_BTLCUSTOM_BUBBLE = "bubble" }, obPalettes = { PAL_BATTLE_OB_GRAY = "gray" } }
  local view = { engineObjPalette = function(_, name) return "engine " .. name end }
  view.runner = { obPals = { PAL_BATTLE_OB_GRAY = "PAL_BTLCUSTOM_BUBBLE" } }
  eq(Play.objPalette(view, "PAL_BATTLE_OB_GRAY"), "bubble", "a slot setobjpal changed draws its custom palette")
  view.runner = { obPals = {} }
  eq(Play.objPalette(view, "PAL_BATTLE_OB_GRAY"), "gray", "otherwise Polished's own block")
  eq(Play.objPalette(view, "PAL_BATTLE_OB_ENEMY"), "engine PAL_BATTLE_OB_ENEMY",
    "the battlers' colours are the engine's")
end

do -- The whole background on one palette (Dazzling Gleam).
  local GbcPalette = require("src.render.GbcPalette")
  local pink = { { 255, 255, 255 }, { 248, 160, 200 }, { 200, 80, 140 }, { 0, 0, 0 } }
  Play.data = { customPalettes = { PAL_BTLCUSTOM_PINK = pink } }
  local runner = { cartPolished = true, bgPals = {} }
  for slot = 0, 7 do runner.bgPals[slot] = "PAL_BTLCUSTOM_PINK" end
  eq(Play.wholeBgTint(runner), pink, "all eight BG palettes on one palette tint the whole background")
  runner.bgPals[5] = nil
  eq(Play.wholeBgTint(runner), nil, "seven do not")
  runner.bgPals[5] = "PAL_BTLCUSTOM_PINK"
  eq(Play.wholeBgTint({ bgPals = runner.bgPals }), nil, "nor an engine runner")
  local grey = { { 1, 1, 1 }, { 2, 2, 2 }, { 3, 3, 3 }, { 4, 4, 4 } }
  local mode = GbcPalette.mode
  GbcPalette.mode = "gbc"
  local seen = Play.withBgRamp(pink, function() return GbcPalette.resolve(grey) end)
  eq(seen, pink, "while it is drawn every BG palette resolves to it")
  eq(GbcPalette.customRamp, nil, "and the ramp is cleared after")
  eq(Play.withBgRamp(nil, function() return GbcPalette.resolve(grey) end), grey, "no tint draws as before")
  local ok = pcall(Play.withBgRamp, pink, function() error("boom") end)
  check(not ok and GbcPalette.customRamp == nil, "an error while drawing still clears the ramp")
  GbcPalette.mode = "dmg"
  eq(Play.withBgRamp(pink, function() return GbcPalette.customRamp end), nil,
    "the DMG colours keep their own ramp")
  GbcPalette.mode = mode
  Play.data = nil
end

do -- An error inside a Polished animation ends it, not the battle.
  local logged = {}
  Play.log = { say = function(fmt, ...) logged[#logged + 1] = fmt:format(...) end }
  local runner = AnimRunner.new({ data = { scripts = { ["0001"] = { { "nosuchcommand" }, { "ret" } } } },
    animId = "AQUA_JET" })
  runner.step = function() error("boom") end
  Play.polish(runner, nil)
  eq(runner:step(), false, "the animation ends")
  check(runner.cartPolished, "the runner is marked as the game's Polished one")
  eq(#logged, 1, "and says why once")
  runner:step()
  eq(#logged, 1, "not once per frame")
  Play.log = nil
end

print(("polished cart anims: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
