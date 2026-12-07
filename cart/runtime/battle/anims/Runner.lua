-- What a runner of the engine (src/battle/gen2/AnimRunner.lua) needs to play
-- one of Polished's animations the way Polished's ROM does (Polished's anims
-- plan: docs/dev/polished-anims-plan.md).
--
-- Every change is made on the one runner it is given, never on the engine's
-- tables, so Crystal's animations keep playing as they do.  tools/anim_compare.lua
-- found each of these against the ROM (PR 1):
--
--   * `polished`: marks the runner as one of Polished's.  (Commands.lua's
--     loop count fix, keyed on it in PR 2 to 4, now holds for every runner.)
--   * Crystal's frameset names.  The engine's object functions reinit
--     framesets by Crystal's name (BATTLE_ANIM_FRAMESET_EMBER); Polished
--     numbers the same framesets in the same order, so each Crystal name
--     stands for its Crystal index.
--   * The sprite limit.  BattleAnimOAMUpdate sets carry as soon as the 40th
--     sprite is written, so BattleAnim_UpdateOAM_All runs no further object
--     that frame, its function included.  The engine stops at the next
--     sprite, after running that object's function.
--   * Rollout.  BattleBGEffect_Rollout writes the first struct's Y offset in
--     the BG pass, before the objects draw; the engine writes it after.
--   * anim_clearobjs clears all ten structs: Polished fixed Crystal's
--     6 2/3-struct loop that the engine keeps on purpose.
--   * Object functions: Functions.lua's ports of the ones that differ come
--     before the engine's.
--   * BG effects: Effects.lua's ports (PR 3) come before the engine's.
--   * Dynamic framesets (BattleAnimOAMUpdate.SetDynamicTileData): from
--     FIRST_DYNAMIC_FRAMESET on, VAR3 picks the sprite's flip, priority and
--     tile offset, so one sheet draws eight directions.
--   * The enemy-side Y nudge (InitBattleAnimBuffer): Polished nudges Psystrike
--     and Fresh Snack, Crystal Kinesis, Softboiled and Milk Drink.
--
-- Love-free.
local here = (...):match("^(.-)[^%.]+$")
local AnimRunner = require("src.battle.gen2.AnimRunner")
local Functions = require(here .. "Functions")
local Effects = require(here .. "Effects")

local Runner = {}
local lookup = Functions.lookup

local OAM_LIMIT = 40
local OAM_PRIO, OAM_YFLIP, OAM_XFLIP = 0x80, 0x40, 0x20

-- The first frameset VAR3 turns (FIRST_DYNAMIC_FRAMESET).
Runner.FIRST_DYNAMIC_FRAMESET = "BATTLEANIMFRAMESET_BUG_BUZZ"

-- .tile_data, by VAR3's low three bits: W NW N NE E SE S SW.
local TILE_DATA = {
  { OAM_XFLIP, 0 }, { OAM_XFLIP, 8 }, { OAM_YFLIP, 4 }, { 0, 8 },
  { OAM_YFLIP, 0 }, { OAM_YFLIP, 8 }, { OAM_XFLIP, 4 }, { OAM_XFLIP + OAM_YFLIP, 8 },
}

-- The flip bits and the tile offset VAR3 gives a struct on a dynamic
-- frameset, or nil.
local function dynamic(pool, st)
  local first = pool.firstDynamic
  if not first or st.framesetId < first then return nil end
  local var3 = st.var3 or 0
  local row = TILE_DATA[bit.band(var3, 7) + 1]
  local flags = row[1]
  if bit.band(var3, 8) ~= 0 then flags = bit.bor(flags, OAM_PRIO) end
  return flags, row[2]
end
Runner.dynamic = dynamic

-- Polished's InitBattleAnimBuffer .check_psystrike_freshsnack.
Runner.Y_NUDGE = { PSYSTRIKE = true, FRESH_SNACK = true }
local CRYSTAL_Y_NUDGE = { KINESIS = true, SOFTBOILED = true, MILK_DRINK = true }

-- BattleAnimCmd_BattlerGFX_1Row/_2Row write their two tile-dict entries
-- after the first free one without a bound check.  With one entry left (a
-- script that loaded four sheets and then the battlers twice, as Astonish
-- does), the second entry runs past wBattleAnimTileDict into the first
-- object struct: ANIM_GFX_ENEMYFEET lands in its INDEX, the tile in its
-- OAMFLAGS.  The struct then counts as taken (the next object goes in the
-- second one) and, after a clearobjs, plays frameset 0 from frame 0 and
-- deletes itself that same frame; the enemy feet are not in the dict.
-- The engine's loader stops there instead.
function Runner.overflowBattlerGfx(runner)
  local engineLoad = runner.loadBattlerGfx
  local entries = AnimRunner.NUM_TILEDICT_ENTRIES
  function runner:loadBattlerGfx(rows)
    local slot = 1
    while slot <= entries and self.tileDict[slot] do slot = slot + 1 end
    if slot ~= entries then return engineLoad(self, rows) end
    local tiles = rows == 2 and AnimRunner.BATTLER_TILES.twoRow or AnimRunner.BATTLER_TILES.oneRow
    self.tileDict[slot] = { gfx = "BATTLE_ANIM_GFX_PLAYERHEAD", tile = tiles.player }
    self.loaded[#self.loaded + 1] =
      { gfx = "BATTLE_ANIM_GFX_PLAYERHEAD", tile = tiles.player, tiles = rows * 7, battler = "enemy", rows = rows }
    self.loaded[#self.loaded + 1] =
      { gfx = "BATTLE_ANIM_GFX_ENEMYFEET", tile = tiles.enemy, tiles = rows * 6, battler = "player", rows = rows }
    local st = self.objects.structs[1]
    if st.index == 0 then
      st.frame, st.duration, st.framesetId, st.func = 0, 0, 0, 0
    end
    local feet = 0
    for index, name in ipairs(self.gfxOrder or {}) do
      if name == "BATTLE_ANIM_GFX_ENEMYFEET" then feet = index - 1 end
    end
    st.index = feet ~= 0 and feet or 0xff
    st.oamFlags = tiles.enemy
  end
end

-- `crystalFramesets` is Crystal's battleAnimFramesetOrder (the engine's
-- constants for Crystal's cache); without it the aliases are skipped.
function Runner.polish(runner, crystalFramesets)
  runner.polished = true
  runner.changedStat = runner.changedStat or 0
  local pool = runner.objects
  for index, name in ipairs(crystalFramesets or {}) do
    if pool.framesetIds[name] == nil then pool.framesetIds[name] = index - 1 end
  end

  function pool:clearObjs()
    for slot = 1, #self.structs do
      local st = self.structs[slot]
      for k in pairs(st) do st[k] = 0 end
      st.frame = 0xff
    end
  end

  for index, name in ipairs((runner.constants or {}).battleAnimFramesetOrder or {}) do
    if name == Runner.FIRST_DYNAMIC_FRAMESET then pool.firstDynamic = index - 1 end
  end

  local class = getmetatable(pool)
  local baseInit = class.initBuffer
  function pool:initBuffer(st)
    local env = self.env
    local real = env.animId
    if Runner.Y_NUDGE[real] then
      env.animId = "KINESIS"
    elseif CRYSTAL_Y_NUDGE[real] then
      env.animId = nil
    end
    local buf = baseInit(self, st)
    env.animId = real
    local _, tile = dynamic(self, st)
    if tile then buf.tileId = (buf.tileId + tile) % 256 end
    return buf
  end

  -- The frame's flags take the dynamic flip; updateOam masks and applies
  -- them as the ROM does (a xor before the mask is the same as after it).
  local baseFrame = class.getFrame
  function pool:getFrame(st)
    local name, flags = baseFrame(self, st)
    if name == nil or name == "wait" or name == "delete" then return name, flags end
    local extra = dynamic(self, st)
    if extra then flags = bit.bxor(flags or 0, extra) end
    return name, flags
  end

  Runner.overflowBattlerGfx(runner)

  local bgPool = runner.bg
  if bgPool then
    function bgPool:playFrame()
      for slot = 1, #self.effects do
        local st = self.effects[slot]
        if st.func then
          local fn = Effects.lookup(st.func)
          if fn then fn(self, st) else st.func = nil end
        end
      end
    end
  end

  function pool:playFrame()
    local oam = self.oamList
    if not oam then
      oam = {}
      self.oamList = oam
      self.oamPool = {}
    end
    for i = #oam, 1, -1 do oam[i] = nil end
    self.oam = oam
    local bg = self.hram
    if bg and bg.rolloutYOffset then self.structs[1].yOffset = bg.rolloutYOffset end
    for slot = 1, #self.structs do
      local st = self.structs[slot]
      if st.index ~= 0 then
        local fn = lookup(st.func)
        if fn then fn(self, st) end
        if self:updateOam(st) or #self.oam >= OAM_LIMIT then break end
      end
    end
    return self.oam
  end
  return runner
end

return Runner
