-- Polished's battle animations, read from the player's ROM (Polished's
-- anims plan, PR 1: docs/dev/polished-anims-plan.md).
--
-- The engine's animation runner (src/battle/gen2/AnimRunner.lua) plays the
-- Crystal cache's battle_anims.lua.  This stage writes Polished's tables to a
-- file of their own, `polished_battle_anims.lua`, in the same shape, so the
-- cart can hand the runner either dataset per animation.  Nothing here is
-- switched on yet: PR 1 only reads, and tools/anim_compare.lua measures.
--
-- What differs from Crystal's format (engine/battle_anims/*.asm, macros/
-- scripts/battle_anims.asm and oam_anims.asm at v3.3.0):
--
--   * Script commands start at $cf, not $d0: $cf is anim_statloop, so a wait
--     is 0..$ce.  Five opcodes changed meaning and five are renames of
--     Crystal's with the same code behind them (see COMMANDS).
--   * Every branch but anim_call is one signed byte (`dr`), counted from
--     its own address; anim_call keeps the two-byte address.
--   * anim_obj with an object id past 255 is opcode $eb (hiobj) plus the low
--     byte; the row is decoded as an `obj` row with the full id.
--   * Objects are six bytes (no tile offset byte).
--   * A frameset row is three bytes: a little-endian OAM set id (there are
--     283) and the duration byte.  The commands are words whose HIGH byte is
--     $ff (end), $fe (restart), $fd (wait) or $fc (delete); only the high byte
--     is checked (engine/battle_anims/helpers.asm GetBattleAnimFrame).
--   * Graphics rows are three bytes (count, address); the bank is fixed (the
--     "Battle Anim Graphics" section).
--   * 56 custom palettes (CustomBattlePalettes) that anim_setobjpal and
--     anim_setbgpal copy over a palette slot.
--
-- Names: the dataset uses the engine's spelling of Polished's constants
-- (ANIM_OBJ_X -> BATTLE_ANIM_OBJ_X, BATTLEANIMFUNC_X -> BATTLE_ANIM_FUNC_X,
-- ANIM_GFX_X -> BATTLE_ANIM_GFX_X, ANIM_BG_X -> BATTLE_BG_EFFECT_X), so a
-- name both games share reaches the engine's entry for it.  Sharing a name is
-- not sharing behaviour: tools/anim_compare.lua is what says whether the
-- engine's entry moves an object the way Polished's does.

local bit = require("bit")
local PACKAGE = (...):match("^(.-)[^%.]+$") or ""
local Lz = require(PACKAGE .. "Lz")

local BattleAnims = {}

-- opcode -> { row name, argument bytes, branch }.  `branch` is the argument
-- position (1-based) of a branch target, the last argument: a relative byte,
-- or anim_call's address.  The reader follows it and rewrites it into a pool
-- key, as the engine's Crystal reader does.
local COMMANDS = {
  [0xcf] = { "statloop", 1, 1 },
  [0xd0] = { "obj", 4 },
  [0xd1] = { "1gfx", 1 }, [0xd2] = { "2gfx", 2 }, [0xd3] = { "3gfx", 3 },
  [0xd4] = { "4gfx", 4 }, [0xd5] = { "5gfx", 5 },
  [0xd6] = { "incobj", 1 }, [0xd7] = { "setobj", 2 },
  [0xd8] = { "incbgeffect", 1 },
  [0xd9] = { "battlergfx_2row", 0 }, [0xda] = { "battlergfx_1row", 0 },
  [0xdb] = { "checkpokeball", 0 }, [0xdc] = { "transform", 0 },
  [0xdd] = { "raisesub", 0 }, [0xde] = { "dropsub", 0 },
  [0xdf] = { "resetobp0", 0 },
  [0xe0] = { "sound", 2 }, [0xe1] = { "cry", 1 },
  -- Crystal's $e2 was minimizeopp.
  [0xe2] = { "checkcriticalcapture", 0 },
  [0xe3] = { "oamon", 0 }, [0xe4] = { "oamoff", 0 },
  [0xe5] = { "clearobjs", 0 }, [0xe6] = { "beatup", 0 },
  [0xe7] = { "clearopponenthud", 0 },
  [0xe8] = { "updateactorpic", 0 },
  [0xe9] = { "setbgpal", 2 }, [0xea] = { "setobjpal", 2 },
  -- $eb is read by the caller (hiobj); $ec/$ed and $f5-$f7 are DoNothing.
  [0xec] = { "nop", 0 }, [0xed] = { "nop", 0 },
  -- anim_jumpand: BattleAnimCmd_IfParamAnd, Crystal's if_param_and.
  [0xee] = { "if_param_and", 2, 2 },
  [0xef] = { "jumpuntil", 1, 1 },
  [0xf0] = { "bgeffect", 4 },
  [0xf1] = { "bgp", 1 }, [0xf2] = { "obp0", 1 }, [0xf3] = { "obp1", 1 },
  -- anim_clearsprites sets wBattleAnimFlags bit 3, which is what Crystal's
  -- anim_keepsprites sets: the sprites stay when the animation ends.
  [0xf4] = { "keepsprites", 0 },
  [0xf5] = { "nop", 0 }, [0xf6] = { "nop", 0 }, [0xf7] = { "nop", 0 },
  -- anim_jumpif / anim_jumpvar: BattleAnimCmd_IfParamEqual / IfVarEqual.
  [0xf8] = { "if_param_equal", 2, 2 },
  [0xf9] = { "setvar", 1 }, [0xfa] = { "incvar", 0 },
  [0xfb] = { "if_var_equal", 2, 2 },
  [0xfc] = { "jump", 1, 1 }, [0xfd] = { "loop", 2, 2 },
  [0xfe] = { "call", 2, 1 }, [0xff] = { "ret", 0 },
}
local HIOBJ = 0xeb
local FIRST_COMMAND = 0xcf
BattleAnims.COMMANDS = COMMANDS
BattleAnims.FIRST_COMMAND = FIRST_COMMAND

-- The commands Crystal's player does not have.  Everything else a decoded
-- row names is one of the engine's own AnimRunner.COMMANDS.
BattleAnims.NEW_COMMANDS = {
  statloop = true, checkcriticalcapture = true, clearopponenthud = true,
  setbgpal = true, setobjpal = true, nop = true,
}

--------------------------------------------------------------------------
-- Names
--------------------------------------------------------------------------

local PREFIXES = {
  object = { "^ANIM_OBJ_", "BATTLE_ANIM_OBJ_" },
  func = { "^BATTLEANIMFUNC_", "BATTLE_ANIM_FUNC_" },
  gfx = { "^ANIM_GFX_", "BATTLE_ANIM_GFX_" },
  bg = { "^ANIM_BG_", "BATTLE_BG_EFFECT_" },
}
-- Polished's names for what Crystal calls by another name.
local RENAMES = {
  BATTLE_ANIM_FUNC_PURSUIT = "BATTLE_ANIM_FUNC_BETA_PURSUIT",
  BATTLE_ANIM_FUNC_ANIM_OBJ_B0 = "BATTLE_ANIM_FUNC_BATTLE_ANIM_OBJ_B0",
  BATTLE_BG_EFFECT_PURSUIT = "BATTLE_BG_EFFECT_BETA_PURSUIT",
}
BattleAnims.RENAMES = RENAMES

function BattleAnims.engineName(kind, name)
  local rule = PREFIXES[kind]
  if not rule or type(name) ~= "string" then return name end
  local out = name:gsub(rule[1], rule[2])
  return RENAMES[out] or out
end

-- A pointer into a switchable bank: anything else is not a table row (a
-- blank or foreign image), and is read as empty rather than followed.
local function banked(address) return address >= 0x4000 and address < 0x8000 end
BattleAnims.banked = banked

local function engineList(kind, list)
  local out = {}
  for i, name in ipairs(list or {}) do out[i] = BattleAnims.engineName(kind, name) end
  return out
end

-- The orders the runner indexes, in the keys its `constants` argument uses.
function BattleAnims.orders(manifestAnims)
  local m = manifestAnims or {}
  return {
    battleAnimObjectOrder = engineList("object", m.battleAnimObjectOrder),
    battleAnimFuncOrder = engineList("func", m.battleAnimFuncOrder),
    battleAnimFramesetOrder = m.battleAnimFramesetOrder or {},
    battleAnimOamsetOrder = m.battleAnimOamsetOrder or {},
    battleBgEffectOrder = engineList("bg", m.battleBgEffectOrder),
    battleAnimGfxOrder = engineList("gfx", m.battleAnimGfxOrder),
    battleAnimObPaletteOrder = m.battleAnimObPaletteOrder or {},
    battleAnimBgPaletteOrder = m.battleAnimBgPaletteOrder or {},
    battleAnimCustomPaletteOrder = m.battleAnimCustomPaletteOrder or {},
    battleAnimIdOrder = m.battleAnimIdOrder or {},
  }
end

--------------------------------------------------------------------------
-- Scripts
--------------------------------------------------------------------------

-- The target of a branch argument at `at`: `size` 1 is `dr` (signed, from the
-- byte's own address: BattleAnimCmd_Jump), 2 is `dw` (BattleAnimCmd_Call).
local function branchTarget(byte, at, size)
  local low = byte(at)
  if size == 2 then return low + byte(at + 1) * 256 end
  return at + (low >= 0x80 and low - 0x100 or low)
end

-- One command's row (the opcode already read; `at` is its first argument)
-- and the address of its branch, if it has one.
local function commandRow(byte, at, spec)
  local name, size, branch = spec[1], spec[2], spec[3]
  local row = { name }
  for i = 1, (branch or size + 1) - 1 do row[i + 1] = byte(at + i - 1) end
  if not branch then return row end
  local target = branchTarget(byte, at + branch - 1, size - branch + 1)
  row[branch + 1] = ("%04x"):format(target)
  return row, target
end

-- Disassembles the script at `address` and every script a branch reaches,
-- into `pool` (key -> rows) in walk order (`order`).  `byte(address)` reads
-- the scripts' bank.  Same shape as the engine's Crystal reader
-- (RomExtractorGen2:readBattleAnimScript): a wait is { "wait", n }, a branch
-- target is the pool key of the address, and a run stops at `ret` or `jump`.
function BattleAnims.readScript(byte, address, pool, order)
  local key = ("%04x"):format(address)
  if pool[key] then return key end
  local rows = {}
  pool[key] = rows
  order[#order + 1] = key
  if not banked(address) then return key end
  local at = address
  local pending = {}
  for _ = 1, 4096 do
    local op = byte(at)
    at = at + 1
    if op < FIRST_COMMAND then
      rows[#rows + 1] = { "wait", op }
    elseif op == HIOBJ then
      -- BattleAnimCmd_HiObj: `ld d, 1` before the shared reader, so the
      -- object id is $100 + the byte.
      local row = { "obj", 0x100 + byte(at), byte(at + 1), byte(at + 2), byte(at + 3) }
      at = at + 4
      rows[#rows + 1] = row
    else
      local spec = COMMANDS[op]
      local row, target = commandRow(byte, at, spec)
      at = at + spec[2]
      pending[#pending + 1] = target
      rows[#rows + 1] = row
      if spec[1] == "ret" or spec[1] == "jump" then break end
    end
  end
  for _, target in ipairs(pending) do
    BattleAnims.readScript(byte, target, pool, order)
  end
  return key
end

--------------------------------------------------------------------------
-- Tables
--------------------------------------------------------------------------

-- BattleAnimObjects: six bytes a row (battleanimobj in data/battle_anims/
-- objects.asm): flags, enemy Y fix, frameset, function, palette, gfx.
function BattleAnims.readObjects(bytes, address, orders)
  local out = {}
  for index, name in ipairs(orders.battleAnimObjectOrder) do
    local row = bytes(address + (index - 1) * 6, 6)
    out[name] = {
      flags = row[1],
      fixY = row[2],
      frameset = orders.battleAnimFramesetOrder[row[3] + 1] or row[3],
      func = orders.battleAnimFuncOrder[row[4] + 1] or row[4],
      palette = orders.battleAnimObPaletteOrder[row[5] + 1] or row[5],
      gfx = orders.battleAnimGfxOrder[row[6] + 1] or row[6],
    }
  end
  return out
end

-- One frameset: three-byte rows until end, restart or delete.  Rows have the
-- engine's shape: { "frame", oamset, duration, flip flags } and the
-- pseudo-rows "wait", "end", "restart", "delete".
function BattleAnims.readFrameset(byte, address, oamsets)
  local frames = {}
  if not banked(address) then return frames end
  local at = address
  for _ = 1, 64 do
    local low, high, extra = byte(at), byte(at + 1), byte(at + 2)
    at = at + 3
    if high == 0xff then
      frames[#frames + 1] = { "end" }
      break
    elseif high == 0xfe then
      frames[#frames + 1] = { "restart" }
      break
    elseif high == 0xfd then
      frames[#frames + 1] = { "wait", extra }
    elseif high == 0xfc then
      frames[#frames + 1] = { "delete" }
      break
    else
      local id = low + high * 256
      -- The duration's top two bits are the flips, one bit above the OAM
      -- flags they become (`and OAM_YFLIP << 1 | OAM_XFLIP << 1; srl a`).
      frames[#frames + 1] = {
        "frame", oamsets[id + 1] or id,
        bit.band(extra, 0x3f),
        bit.rshift(bit.band(extra, 0xc0), 1),
      }
    end
  end
  return frames
end

-- BattleAnimOAMData: `battleanimoam <vtile>, <length>, <pointer>` and the
-- pointed-at dbsprite rows (y, x, tile, attributes).
function BattleAnims.readOamset(bytes, address)
  local row = bytes(address, 4)
  local at = row[3] + row[4] * 256
  local sprites = {}
  for i = 1, banked(at) and row[2] or 0 do
    local entry = bytes(at + (i - 1) * 4, 4)
    sprites[i] = { y = entry[1], x = entry[2], tile = entry[3], attr = entry[4] }
  end
  return { vtile = row[1], sprites = sprites }
end

--------------------------------------------------------------------------
-- The stage
--------------------------------------------------------------------------

BattleAnims.FILE = "polished_battle_anims"
BattleAnims.GFX_DIR = "battle_anims_polished/"
local NUM_CUSTOM_PALETTES_COLORS = 4

-- Mixed into the extractor (src/polished/Extractor.lua).
local Stage = {}

function Stage:extractPolishedBattleAnims()
  self:beginStage("Battle animations")
  local orders = BattleAnims.orders(self.manifest.battleAnims)
  local rom = self.rom

  -- Scripts.  Row 0 is BattleAnim_0, rows 1..$ff the moves, then the ANIM_*
  -- ids from $100.
  local tableAt = self:symbol("BattleAnimations")
  local scriptBank = self:symbol("BattleAnim_0").bank
  local function scriptByte(address) return rom:byte(scriptBank, address) end
  local moveOrder = (self.manifest.constants or {}).moveOrder or {}
  local pool, order, moves, ids = {}, {}, {}, {}
  local function row(index)
    local base = tableAt.address + index * 2
    return rom:byte(tableAt.bank, base) + rom:byte(tableAt.bank, base + 1) * 256
  end
  for index = 1, #moveOrder do
    moves[moveOrder[index]] = BattleAnims.readScript(scriptByte, row(index), pool, order)
  end
  for i, name in ipairs(orders.battleAnimIdOrder) do
    ids[name] = BattleAnims.readScript(scriptByte, row(0xff + i), pool, order)
  end
  self:tick("Battle animations", 1, 5)

  local objectsAt = self:symbol("BattleAnimObjects")
  local function objectBytes(address, n) return rom:bytes(objectsAt.bank, address, n) end
  local objects = BattleAnims.readObjects(objectBytes, objectsAt.address, orders)

  local framesAt = self:symbol("BattleAnimFrameData")
  local function frameByte(address) return rom:byte(framesAt.bank, address) end
  local framesets = {}
  for index, name in ipairs(orders.battleAnimFramesetOrder) do
    local base = framesAt.address + (index - 1) * 2
    local address = frameByte(base) + frameByte(base + 1) * 256
    framesets[name] = BattleAnims.readFrameset(frameByte, address, orders.battleAnimOamsetOrder)
  end
  self:tick("Battle animations", 2, 5)

  local oamAt = self:symbol("BattleAnimOAMData")
  local function oamBytes(address, n) return rom:bytes(oamAt.bank, address, n) end
  local oamsets = {}
  for index, name in ipairs(orders.battleAnimOamsetOrder) do
    oamsets[name] = BattleAnims.readOamset(oamBytes, oamAt.address + (index - 1) * 4)
  end
  self:tick("Battle animations", 3, 5)

  local gfx = self:readPolishedAnimGfx(orders)
  self:tick("Battle animations", 4, 5)

  local custom = {}
  local palAt = self:symbol("CustomBattlePalettes")
  for index, name in ipairs(orders.battleAnimCustomPaletteOrder) do
    custom[name] = self:colors(palAt.bank, palAt.address + (index - 1) * 8,
      NUM_CUSTOM_PALETTES_COLORS)
  end
  -- BattleObjectPals: six palettes from PAL_BATTLE_OB_GRAY (slot 2) on.
  local obPalettes = {}
  local obAt = self:symbol("BattleObjectPals")
  for slot = 0, 5 do
    local name = orders.battleAnimObPaletteOrder[slot + 3]
    if name then obPalettes[name] = self:colors(obAt.bank, obAt.address + slot * 8, 4) end
  end

  local scripts = {}
  for _, key in ipairs(order) do scripts[key] = pool[key] end
  local data = {
    generation = 2,
    engine = "polished",
    source = "ROM:BattleAnimations + data/battle_anims/* (Polished)",
    bank = scriptBank,
    scripts = scripts,
    scriptOrder = order,
    moves = moves,
    ids = ids,
    objects = objects,
    framesets = framesets,
    oamsets = oamsets,
    gfx = gfx,
    customPalettes = custom,
    obPalettes = obPalettes,
    -- The runner's `constants` argument for this dataset.
    constants = orders,
  }
  self:write(BattleAnims.FILE, data)
  self:tick("Battle animations", 5, 5)
  return data
end

-- AnimObjGFX: `battleanimgfx <tiles>, <label>`, three bytes a row; row 0 and
-- the Poke Ball row are NULL (the ball's sheet is the item's, LoadBattleAnimGFX
-- .GetBall).  Each sheet is LZ-compressed in the "Battle Anim Graphics" bank,
-- which is the bank of the first sheet the manifest has a label for.
function Stage:readPolishedAnimGfx(orders)
  local at = self:symbol("AnimObjGFX")
  local hit = self.symbols.AnimObjHitGFX
  local bank = hit and hit[1]
  local out = {}
  for index, name in ipairs(orders.battleAnimGfxOrder) do
    local row = self.rom:bytes(at.bank, at.address + (index - 1) * 3, 3)
    local tiles, address = row[1], row[2] + row[3] * 256
    if tiles > 0 and address ~= 0 and bank then
      local ok, pixels = pcall(function()
        return Lz.decompress(self.rom:bytes(bank, address, 0x8000 - address))
      end)
      if ok and pixels then
        local wide = math.min(tiles, 8)
        local high = math.ceil(tiles / wide)
        local need = wide * high * 16
        while #pixels < need do pixels[#pixels + 1] = 0 end
        while #pixels > need do pixels[#pixels] = nil end
        local rel = BattleAnims.GFX_DIR .. name:lower() .. ".png"
        self:write2bpp(pixels, wide * 8, high * 8, rel, true)
        out[name] = { tiles = tiles, wide = wide, image = "assets/generated/" .. rel }
      end
    end
  end
  return out
end

BattleAnims.Stage = Stage

return BattleAnims
