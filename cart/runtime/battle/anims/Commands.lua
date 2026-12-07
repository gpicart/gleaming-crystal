-- The animation commands Polished has and Crystal's player does not
-- (Polished's anims plan: docs/dev/polished-anims-plan.md).
--
-- src/polished/BattleAnims.lua decodes Polished's scripts into the engine's
-- row shape and names the commands that are only renames of Crystal's by
-- Crystal's name (jumpif is if_param_equal, clearsprites is keepsprites...).
-- What is left is here, as entries for the engine's AnimRunner.COMMANDS
-- table, which dispatches by row name.  Crystal's scripts never name them,
-- so adding them changes nothing for Crystal's animations.
--
-- PR 1 installs them only in tools/anim_compare.lua; PR 2 installs them in
-- the game, with the view's side of the palette commands.
--
-- Love-free.  What the screen has to act on is recorded on the runner:
--   runner.palettes      { { kind = "bg"|"obj", slot, palette }, ... } in order
--   runner.obPals        the custom palette on each object palette slot
--   runner.picTint       the custom palette on each battler's pic, by side
--   runner.hudCleared    the side whose HUD anim_clearopponenthud cleared
local Commands = {}

local function u8(value) return value % 256 end

-- engine/battle_anims/anim_commands.asm DoBattleAnimLoop, which both
-- anim_loop and anim_statloop jump into with the count in a.  On the first
-- pass the count is stored minus one and the "continue" test runs at once,
-- so the body runs `count` times in all (the pass before the loop command
-- included).  A count of 0 loops forever.
function Commands.doLoop(runner, count, target)
  if not runner.inLoop then
    if count == 0 then
      runner:jumpTo(target)
      return
    end
    runner.inLoop = true
    runner.loops = u8(count - 1)
  end
  if runner.loops == 0 then
    runner.inLoop = false
    return
  end
  runner.loops = runner.loops - 1
  runner:jumpTo(target)
end

-- The command itself, for every runner.
function Commands.loop(self, row)
  return Commands.doLoop(self, row[2] or 0, row[3])
end

local C = {}

-- BattleAnimCmd_StatLoop: wChangedStat's high nibble plus one is the count
-- (the stat animation repeats once per stage changed).
C.statloop = function(self, row)
  local changed = self.changedStat or 0
  local count = math.floor(changed / 16) % 16 + 1
  Commands.doLoop(self, count, row[2])
end

-- BattleAnimCmd_CheckCriticalCapture: bit 4 of wBuffer2 (set by the ball
-- code for a critical capture) into wBattleAnimVar.
C.checkcriticalcapture = function(self)
  local critical = self.hooks.criticalCapture and self.hooks.criticalCapture()
  self.var = critical and 0x10 or 0
end

-- BattleAnimCmd_ClearOpponentHUD: the target's HUD, by hBattleTurn.
C.clearopponenthud = function(self)
  self.hudCleared = (self.env.battleTurn or 0) == 0 and "enemy" or "player"
end

-- BattleAnimCmd_SetBgPal / SetObjPal: copy a custom palette (or the default
-- one for $ff) over a palette slot.  Slots 8 and 9 (PAL_BATTLE_BG_USER and
-- _TARGET) name a battler, resolved by hBattleTurn when drawn.
--
-- The palettes in force are kept by name as well, for the view:
--   runner.obPals[PAL_BATTLE_OB_x] / runner.bgPals[slot] = PAL_BTLCUSTOM_y,
-- nil again after a $ff (the default palette).
local DEFAULT_PALETTE = 0xff
local PAL_USER, PAL_TARGET = 8, 9
-- A battler's pic: PAL_BATTLE_BG_USER and _TARGET by hBattleTurn (from
-- either command), or setbgpal's PAL_BATTLE_BG_PLAYER and _ENEMY.  On USER
-- and TARGET the ROM also writes the battler's object palette (the head or
-- the feet).
local function tintPic(self, slot, custom)
  local side
  if slot == PAL_USER or slot == PAL_TARGET then
    local playerTurn = (self.env and self.env.battleTurn or 0) == 0
    side = ((slot == PAL_USER) == playerTurn) and "player" or "enemy"
  elseif slot == 0 then
    side = "player"
  elseif slot == 1 then
    side = "enemy"
  end
  if not side then return end
  self.picTint = self.picTint or {}
  self.picTint[side] = custom
  if slot >= PAL_USER then
    self.obPals = self.obPals or {}
    self.obPals[side == "player" and "PAL_BATTLE_OB_PLAYER" or "PAL_BATTLE_OB_ENEMY"] = custom
  end
end

local function setPal(kind)
  return function(self, row)
    local slot, palette = row[2] or 0, row[3] or DEFAULT_PALETTE
    self.palettes = self.palettes or {}
    self.palettes[#self.palettes + 1] = { kind = kind, slot = slot, palette = palette }
    local constants = self.constants or {}
    local custom = palette ~= DEFAULT_PALETTE
      and (constants.battleAnimCustomPaletteOrder or {})[palette + 1] or nil
    if kind == "obj" and slot < 8 then
      local name = (constants.battleAnimObPaletteOrder or {})[slot + 1]
      if name then
        self.obPals = self.obPals or {}
        self.obPals[name] = custom
      end
      return
    end
    self.bgPals = self.bgPals or {}
    self.bgPals[slot] = custom
    tintPic(self, slot, custom)
  end
end
C.setbgpal = setPal("bg")
C.setobjpal = setPal("obj")

-- $ec, $ed, $f5-$f7: DoNothing.
C.nop = function() end

Commands.COMMANDS = C

-- Adds the entries to the engine's command table (AnimRunner.COMMANDS).
-- An entry the engine already has is left alone.  Answers how many it added.
--
-- `loop` is the one shared command replaced rather than added: the engine's
-- (gen1recomp v0.4.7) jumps back on the pass that sets the counter without
-- testing it, so a body runs count + 1 times where the ROM's
-- DoBattleAnimLoop runs it count times (Hypnosis' three waves come out as
-- four).  Crystal's DoBattleAnimLoop is the same code as Polished's, so the
-- fix holds for every runner, Crystal's animations included.
--
-- `Patch` (cart/runtime/Patch.lua) is the game's: with it each change is
-- checked and recorded as every other engine patch is.  The tools and the
-- tests pass none and the table is written directly.
function Commands.install(AnimRunner, Patch)
  local table_ = AnimRunner and AnimRunner.COMMANDS
  if type(table_) ~= "table" then return 0 end
  local added = 0
  local names = {}
  for name in pairs(C) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    if table_[name] == nil then
      if Patch then Patch.add(table_, name, C[name]) else table_[name] = C[name] end
      added = added + 1
    end
  end
  if table_.loop and table_.loop ~= Commands.loop then
    if Patch then Patch.replace(table_, "loop", Commands.loop) else table_.loop = Commands.loop end
  end
  return added
end

return Commands
