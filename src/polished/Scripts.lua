-- Polished Crystal's script stages: std scripts, the map script walk with
-- its texts, and the new game's initial events (docs/dev/phase1-plan.md,
-- PR 4).
--
-- A mixin, like World.lua: Extractor.lua copies these methods onto itself.
-- The cache keeps Crystal's files and shapes -- std_scripts.lua, scripts.lua
-- (script key -> command list, plus `movements`), text.lua (text key ->
-- decoded text) and initial_events.lua -- and annotates maps.lua's events with
-- the keys they run.  Every command keeps its raw operand bytes in `args`;
-- the fields next to them (`script`, `text`, `event`, `species`...) are the
-- operands resolved, under the names Crystal's cache uses for the same
-- operand (CRYSTAL_FIELDS below), so upstream's Gen 2 VM finds them before
-- it falls back to bytes laid out the Crystal way.  A `map_id` is `group`
-- and `map` numbers plus `mapName`.  What Polished does differently, checked against
-- polishedcrystal v3.3.0 (macros/scripts/events.asm, engine/overworld/
-- scripting.asm, engine/overworld/events.asm, home/trainers.asm):
--
--   * Its own command table (src/polished/Opcodes.lua, from the manifest).
--   * Forward jumps with a one-byte distance (sjumpfwd and family), counted
--     from the end of the command.
--   * Text that sits right after the opcode (writethistext and family);
--     writethistext carries on after the text.
--   * StdScripts is a table of words in one bank; jumpstd takes a byte.
--   * `dp` operands: species low byte, then ext-species bit and form.
--   * Object types: a generic trainer (8-byte header, after-battle text
--     inline), a Pokemon (its pointer is a text), and a "command" object
--     whose own bytes are a one-command script.
--   * No InitializeEventsScript: three data tables seed a new game.
--
-- Neutral, like the rest of src/polished.

local PACKAGE = (...):match("^(.-)[^%.]+$") or ""
local Opcodes = require(PACKAGE .. "Opcodes")

local Scripts = {}

local MAX_COMMANDS = 512        -- per script, a guard against runaway walks
local MAX_MOVEMENT = 64
local MOVEMENT_ENDS = { [0x47] = true, [0x48] = true } -- step_end, remove_object
local MOVEMENT_REMOVE_OBJECT, MOVEMENT_TELEPORT_FROM = 0x48, 0x49
-- step_sleep, step_dig, step_shake, rock_smash, return_dig: a byte follows
local MOVEMENT_PARAMS = { [0x46] = true, [0x4c] = true, [0x52] = true, [0x54] = true, [0x55] = true }
local MAX_FLOORS = 16
local MAX_STONES = 16
local MAX_CALLTABLE = 32
local MENU_HEADER_BYTES = 8
local MAX_PALETTE_SWAPS = 8     -- one bit each in wPaletteSwapStates
local PALETTE_SWAP_BYTES = 9

-- object_event types (constants/script_constants.asm)
local OBJ_SCRIPT, OBJ_ITEMBALL, OBJ_TRAINER, OBJ_GENERIC = 0, 1, 2, 3
local OBJ_POKEMON, OBJ_COMMAND, OBJ_SCRIPT_SILENT = 4, 5, 6
local TRAINER_HEADER = 13       -- `trainer`: flag, class, id, 4 words, pal
local GENERIC_HEADER = 8        -- `generictrainer`: flag, class, id, 2 words
-- bg_event types
local BG_IFSET, BG_IFNOTSET, BG_JUMPTEXT, BG_JUMPSTD, BG_GROTTOITEM = 5, 6, 7, 8, 9

local key = Opcodes.key

local EGG_LEVEL = 1

-- Commands that carry a `map_id`, and the operand it starts at.
local MAP_ID_OPS = {
  setmapscene = 1, checkmapscene = 1, blackoutmod = 1, warp = 1, swarm = 2,
  warpmod = 2, warpfacing = 2, digmod = 2,
}

-- The field names Crystal's cache gives each command's operands (upstream's
-- RomExtractorGen2 scripts stage), which is what the Gen 2 script VM reads
-- before it falls back to the raw bytes.  One entry per operand byte, in
-- Polished's operand order (macros/scripts/events.asm); `false` skips a
-- byte.  Values stay Polished's own numbers: this names them, it does not
-- translate them (docs/dev/phase2-plan.md, "Names, not numbers").
local CRYSTAL_FIELDS = {
  pause = { "frames" }, wait = { "frames" },
  setscene = { "scene" },
  turnobject = { "object", "facing" },
  showemote = { "emote", "object", "frames" },
  setlasttalked = { "object" },
  appear = { "object" }, disappear = { "object" },
  moveobject = { "object", "x", "y" },
  follow = { "a", "b" }, faceobject = { "a", "b" }, follownotexact = { "a", "b" },
  readvar = { "var" }, writevar = { "var" }, loadvar = { "var", "value" },
  loadtrainer = { "class", "member" },
  -- Same order as Crystal: the class (group), the member, the buffer
  -- (HIKER 39, ANTHONY1 1).  ScriptLink also reads the bytes again for
  -- caches converted while this said the other way round.
  gettrainername = { "group", "trainer", "buffer" },
  gettrainerclassname = { "class", "buffer" },
  getlandmarkname = { "landmark", "buffer" },
  -- `dp` species takes two bytes before the buffer.
  getmonname = { false, false, "buffer" },
  getitemname = { "item", "buffer" },
  giveitem = { "item", "quantity" }, verbosegiveitem = { "item", "quantity" },
  takeitem = { "item", "quantity" }, checkitem = { "item" },
  addcellnum = { "phone" }, delcellnum = { "phone" }, checkcellnum = { "phone" },
  describedecoration = { "decoration" },
  musicfadeout = { "id", "fade" },
  pokemart = { "martType", "martId" },
  specialphonecall = { "call" },
  earthquake = { "param" },
  newloadmap = { "method" },
  variablesprite = { "slot", "sprite" },
  changeblock = { "x", "y", "block" },
}

-- Commands whose id Crystal's VM reads from `id`.
local CRYSTAL_ID = { playmusic = true, playsound = true, cry = true }

local function inWindow(bank, address)
  if not (bank and address) then return false end
  if bank == 0 then return address >= 0 and address < 0x4000 end
  return address >= 0x4000 and address < 0x8000
end

local function word(args, i)
  return (args[i] or 0) + (args[i + 1] or 0) * 256
end

-- `dp species, form` (macros/data.asm): the low byte, then the ext-species
-- bit (bit 5) and five form bits.
local function speciesForm(low, high)
  high = high or 0
  return low + (math.floor(high / 32) % 2) * 256, high % 32
end

local SCRIPT_JUMPS = {
  scall = true, sjump = true, iftrue = true, iffalse = true,
  sdefer = true, stopandsjump = true,
}
local VALUE_JUMPS = { ifequal = true, ifnotequal = true, ifgreater = true, ifless = true }
local FORWARD_JUMPS = { sjumpfwd = 1, iftruefwd = 1, iffalsefwd = 1 }
local NEAR_TEXT = {
  writetext = true, jumptext = true, jumptextfaceplayer = true,
  showtext = true, showtextfaceplayer = true, jumpopenedtext = true,
  iftrue_jumptext = true, iffalse_jumptext = true,
  iftrue_jumptextfaceplayer = true, iffalse_jumptextfaceplayer = true,
  iftrue_jumpopenedtext = true, iffalse_jumpopenedtext = true,
}
local FAR_TEXT = { farwritetext = true, farjumptext = true }
local EVENT_OPS = { checkevent = true, setevent = true, clearevent = true, toggleevent = true }
local FLAG_OPS = { checkflag = true, setflag = true, clearflag = true }
local MON_OPS = { checkpoke = true, giveegg = true, loadwildmon = true, pokepic = true, cry = true }

-- ---------------------------------------------------------------- std scripts

function Scripts:extractStdScripts()
  self:beginStage("Standard scripts")
  local consts = self.manifest.constants
  local order = consts.stdScriptOrder or {}
  local at = self:symbol("StdScripts")
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:StdScripts (one bank, a word per script)",
    order = order,
    names = consts.stdScriptNames,
    scripts = {},
    byId = {},
  }
  for index, label in ipairs(order) do
    local address = self.rom:word(at.bank, at.address + (index - 1) * 2)
    out.scripts[label] = {
      id = label,
      name = consts.stdScriptNames and consts.stdScriptNames[index],
      index = index - 1,
      bank = at.bank,
      address = address,
      key = key(at.bank, address),
    }
    out.byId[index - 1] = label
  end
  self:write("std_scripts", out)
  self:tick("Standard scripts", 1, 1)
  return out
end

-- ---------------------------------------------------------------- the walk

-- The walker: queues script addresses, decodes each one's commands until a
-- terminator, and gathers the texts and movements they name.
local Walker = {}
Walker.__index = Walker

function Scripts:newWalker(stdScripts)
  local consts = self.manifest.constants
  return setmetatable({
    ex = self,
    rom = self.rom,
    banks = math.floor(#self.rom.data / 0x4000),
    opcodes = Opcodes.fromManifest(self.manifest),
    consts = consts,
    std = stdScripts or { scripts = {}, byId = {} },
    scripts = { generation = 2, engine = "polished" },
    text = { generation = 2, engine = "polished" },
    -- The RAM each `text_ram` of a text reads, in order, for the texts
    -- that read two different ones (text_buffers.lua; the engine's VM has
    -- one {STRBUF}).
    textBuffers = { generation = 2, engine = "polished" },
    movements = {},
    queue = {},
    queued = {},
    unknown = 0,
    truncated = 0,
  }, Walker)
end

function Walker:byte(bank, address)
  if not inWindow(bank, address) or bank >= self.banks then return nil end
  return self.rom:byte(bank, address)
end

function Walker:word(bank, address)
  local lo, hi = self:byte(bank, address), self:byte(bank, address + 1)
  return lo and hi and lo + hi * 256 or nil
end

-- A bridge's routine (Route 47, the Yellow Forest): `changebridgeblock x,
-- y, block, MAP` (macros/code.asm) is `ld hl, wOverworldMapBlocks + n` and
-- `ld [hl], block`, n counted over the map's blocks with a three-block
-- border; a trigger's inline asm (`callthisasm`) then loads 0 or 1 and
-- writes it to wWalkingOnBridge and to the map's scene, and every one ends
-- in `jp BufferScreen` or `jp GenericFinishBridge`.  The engine cannot run
-- the asm, so the walk follows it here, `jr`s included: {blocks = {{offset,
-- block}, ...}, scene = n or nil}, or nil for any other routine.
function Walker:bridge(bank, address)
  local sym = self.ex and self.ex.symbols or {}
  local base, onBridge = sym.wOverworldMapBlocks, sym.wWalkingOnBridge
  local stops = { sym.BufferScreen, sym.GenericFinishBridge }
  if not (base and onBridge and stops[1] and stops[2]) then return nil end
  local blocks, a, scene, sawBridge = {}, nil, nil, false
  local pc = address
  for _ = 1, 64 do
    local op = self:byte(bank, pc)
    if op == 0x21 and self:byte(bank, pc + 3) == 0x36 then -- ld hl, n16; ld [hl], n8
      local at = self:word(bank, pc + 1)
      if not at or at < base[2] or at >= base[2] + 0x500 then return nil end
      blocks[#blocks + 1] = { at - base[2], self:byte(bank, pc + 4) }
      pc = pc + 5
    elseif op == 0xaf then a = 0; pc = pc + 1 -- xor a
    elseif op == 0x3e then a = self:byte(bank, pc + 1); pc = pc + 2 -- ld a, n8
    elseif op == 0xea then -- ld [n16], a
      local at = self:word(bank, pc + 1)
      if at == onBridge[2] then sawBridge = true else scene = a end
      pc = pc + 3
    elseif op == 0x18 then -- jr e8
      local e = self:byte(bank, pc + 1) or 0
      pc = pc + 2 + (e >= 0x80 and e - 0x100 or e)
    elseif op == 0xc3 then -- jp n16
      local at = self:word(bank, pc + 1)
      for _, stop in ipairs(stops) do
        if stop[1] == 0 and at == stop[2] then
          if #blocks == 0 and not sawBridge then return nil end
          return { blocks = blocks, scene = sawBridge and scene or nil }
        end
      end
      return nil
    else
      return nil
    end
  end
  return nil
end

-- Queues a script; returns its key, or nil for an address that is not one.
function Walker:enqueue(bank, address)
  if not inWindow(bank, address) or address == 0 then return nil end
  local k = key(bank, address)
  if not self.queued[k] then
    self.queued[k] = true
    self.queue[#self.queue + 1] = { bank = bank, address = address, key = k }
  end
  return k
end

-- A script pointer in a map's bank: below $4000 it is home bank code (the
-- shared ObjectEvent line), visible from every bank.
function Walker:enqueueFrom(bank, address)
  if address and address < 0x4000 then return self:enqueue(0, address) end
  return self:enqueue(bank, address)
end

-- Decodes a text once; returns its key and the address after it.
function Walker:ensureText(bank, address)
  if not inWindow(bank, address) then return nil end
  local k = key(bank, address)
  local buffers = {}
  local ok, decoded, after = pcall(self.ex.text.text, self.ex.text, bank, address, buffers)
  if self.text[k] == nil then
    self.text[k] = ok and decoded or ""
    local distinct = {}
    for _, a in ipairs(buffers) do distinct[a] = true end
    if ok and next(distinct, next(distinct)) ~= nil then self.textBuffers[k] = buffers end
  end
  return k, ok and after or nil
end

-- v3.3.0 dropped Crystal's step_resume, step_loop and step_4b, so its
-- commands from remove_object on sit lower.  The cache keeps Crystal's
-- numbers, which the engine's movement player reads; what Polished adds
-- follows them, as it did in v3.2.3.
local function crystalMovement(byte)
  if byte == MOVEMENT_REMOVE_OBJECT then return byte + 1 end
  if byte >= MOVEMENT_TELEPORT_FROM then return byte + 3 end
  return byte
end

function Walker:readMovement(bank, address)
  local bytes, isParam = {}, false
  for i = 0, MAX_MOVEMENT - 1 do
    local b = self:byte(bank, address + i)
    if b == nil then break end
    bytes[#bytes + 1] = isParam and b or crystalMovement(b)
    if MOVEMENT_ENDS[b] and not isParam then break end
    isParam = not isParam and MOVEMENT_PARAMS[b] or false
  end
  return bytes
end

function Walker:ensureMovement(bank, address)
  if not inWindow(bank, address) then return nil end
  local k = key(bank, address)
  self.movements[k] = self.movements[k] or self:readMovement(bank, address)
  return k
end

function Walker:string(bank, address)
  if not inWindow(bank, address) then return nil end
  local ok, value = pcall(self.ex.text.string, self.ex.text, bank, address, 32)
  return ok and value or nil
end

function Walker:mapName(group, map)
  return self.ex:mapNameByIds(group, map)
end

-- `stonetable`: db warp, db object, dw script; ends with db -1.
function Walker:stoneTable(bank, address)
  local rows = {}
  for i = 0, MAX_STONES - 1 do
    local row = address + i * 4
    local warp = self:byte(bank, row)
    if warp == nil or warp == 0xff then break end
    local script = self:word(bank, row + 2)
    rows[#rows + 1] = {
      warp = warp, object = self:byte(bank, row + 1),
      scriptKey = script and self:enqueue(bank, script),
    }
  end
  return rows
end

-- One side of a `paletteswap` row: a tileset palette, a map group's roof, a
-- list of eight palettes (four times of day, then the same overcast), or nil
-- to leave the palette as it is.
function Walker:swapTarget(low, high)
  if high == 1 then return { bg = low } end
  if high == 2 then return { roof = low } end
  if high == 0 then return nil end
  local at = self.ex:symbol("TilesetBGPalette")
  return { palettes = self.ex:palettes(at.bank, low + high * 256, 8) }
end

-- `usepaletteswap`: rows of an x range, a y range, the palette they change,
-- and what it becomes with the player outside and inside; db -1 ends them.
function Walker:paletteSwaps(bank, address)
  local rows = {}
  for i = 0, MAX_PALETTE_SWAPS - 1 do
    local at = address + i * PALETTE_SWAP_BYTES
    if not inWindow(bank, at + PALETTE_SWAP_BYTES - 1) or self:byte(bank, at) == 0xff then break end
    local raw = self.rom:bytes(bank, at, PALETTE_SWAP_BYTES)
    rows[#rows + 1] = {
      x = { raw[1], raw[2] }, y = { raw[3], raw[4] }, palette = raw[5],
      outside = self:swapTarget(raw[6], raw[7]),
      inside = self:swapTarget(raw[8], raw[9]),
    }
  end
  return rows
end

-- `elevator`: db floors, then `elevfloor floor, warp, map` rows.
function Walker:floors(bank, address)
  local count = self:byte(bank, address)
  if not count or count == 0 or count > MAX_FLOORS then return nil end
  local floors = {}
  for i = 0, count - 1 do
    local row = address + 1 + i * 4
    local floor = self:byte(bank, row)
    local group, map = self:byte(bank, row + 2), self:byte(bank, row + 3)
    if floor == nil or map == nil then break end
    floors[#floors + 1] = {
      floorId = floor,
      floor = self.consts.floorOrder and self.consts.floorOrder[floor + 1],
      destWarp = self:byte(bank, row + 1),
      destGroup = group, destMapNum = map,
      destMap = self:mapName(group, map),
    }
  end
  return floors
end

-- `scalltable`: words indexed by the script variable, no count.  The table
-- sits before the scripts it names, so it ends where the first of them
-- starts, or at the first word that is not a script address.
function Walker:callTable(bank, address)
  local rows, first = {}, 0x8000
  for i = 0, MAX_CALLTABLE - 1 do
    local at = address + i * 2
    if at >= first then break end
    local target = self:word(bank, at)
    if not (target and inWindow(bank, target)) then break end
    if target < first and target > address then first = target end
    rows[#rows + 1] = self:enqueue(bank, target)
  end
  return rows
end

-- A menu header (LoadMenuHeader): flags, top, left, bottom, right, dw data,
-- then the data: flags, item count and the item strings.
function Walker:menu(bank, address)
  if not inWindow(bank, address + MENU_HEADER_BYTES - 1) then return nil end
  local raw = self.rom:bytes(bank, address, MENU_HEADER_BYTES)
  local header = {
    key = key(bank, address), flags = raw[1],
    top = raw[2], left = raw[3], bottom = raw[4], right = raw[5],
  }
  local data = raw[6] + raw[7] * 256
  local count = self:byte(bank, data + 1)
  if count and count > 0 and count <= 16 then
    header.dataFlags = self:byte(bank, data)
    local items, cursor = {}, data + 2
    for _ = 1, count do
      if not inWindow(bank, cursor) then break end
      local ok, value, after = pcall(self.ex.text.string, self.ex.text, bank, cursor, 24)
      if not ok then break end
      items[#items + 1] = value
      cursor = after
    end
    header.items = items
  end
  return header
end

-- One command at pc.  `read(offset)` reads the operand byte at pc + 1 +
-- offset, so an object's inline command can be decoded from its own bytes.
-- Returns the command and the address of the next one (nil: none follows).
function Walker:decode(bank, pc, opcode, read)
  local info = self.opcodes[opcode]
  if not info then return { op = "unknown", code = opcode }, nil end
  local size = Opcodes.size(info, read)
  local args = {}
  for i = 0, size - 1 do
    local b = read(i)
    if b == nil then return { op = "truncated", reason = "args", code = opcode }, nil end
    args[i + 1] = b
  end
  local name = info.name
  local cmd = { op = name }
  if size > 0 then cmd.args = args end
  local nextPc = pc + 1 + size

  if SCRIPT_JUMPS[name] then
    cmd.script = self:enqueue(bank, word(args, 1))
  elseif VALUE_JUMPS[name] then
    cmd.value = args[1]
    cmd.script = self:enqueue(bank, word(args, 2))
  elseif FORWARD_JUMPS[name] then
    cmd.script = self:enqueue(bank, nextPc + args[1])
  elseif name == "ifequalfwd" then
    cmd.value = args[1]
    cmd.script = self:enqueue(bank, nextPc + args[2])
  elseif name == "farscall" or name == "farsjump" then
    cmd.script = self:enqueue(args[1], word(args, 2))
  elseif name == "scalltable" then
    cmd.scripts = self:callTable(bank, word(args, 1))
  elseif name == "jumpstd" or name == "callstd" then
    cmd.id = args[1]
    local label = self.std.byId[args[1]]
    local entry = label and self.std.scripts[label]
    if entry then
      cmd.std = label
      cmd.script = self:enqueue(entry.bank, entry.address)
    end
  elseif name == "special" then
    cmd.id = args[1]
    cmd.special = self.consts.specialOrder and self.consts.specialOrder[args[1] + 1]
  elseif name == "callasm" or name == "changemapblocks" then
    cmd.target = { bank = args[1], address = word(args, 2) }
    if name == "callasm" then cmd.bridge = self:bridge(args[1], word(args, 2)) end
    -- Polished's blockdata is LZ-compressed (ChangeMap decompresses it), so
    -- a raw pointer means nothing to the engine's World:changeMapBlocks:
    -- the blocks go along, decompressed (the rainy Azalea Town and Route 33).
    if name == "changemapblocks" and self.ex and self.ex.lzAt and inWindow(args[1], word(args, 2)) then
      local ok, blocks = pcall(self.ex.lzAt, self.ex, args[1], word(args, 2))
      if ok and type(blocks) == "table" and #blocks > 0 then cmd.blocks = blocks end
    end
  elseif EVENT_OPS[name] then
    cmd.event = word(args, 1)
  elseif FLAG_OPS[name] then
    cmd.flag = word(args, 1)
  elseif NEAR_TEXT[name] then
    cmd.text = self:ensureText(bank, word(args, 1))
  elseif FAR_TEXT[name] then
    cmd.text = self:ensureText(args[1], word(args, 2))
  elseif Opcodes.INLINE_TEXT[name] then
    local k, after = self:ensureText(bank, nextPc)
    cmd.text = k
    if name == "writethistext" then
      if not after then return cmd, nil end
      nextPc = after
    end
  elseif name == "showcrytext" then
    cmd.text = self:ensureText(bank, word(args, 1))
    cmd.species, cmd.form = speciesForm(args[3], args[4])
  elseif name == "winlosstext" then
    cmd.winText = self:ensureText(bank, word(args, 1))
    cmd.lossText = self:ensureText(bank, word(args, 3))
  elseif name == "applymovement" then
    cmd.object = args[1]
    cmd.movement = self:ensureMovement(bank, word(args, 2))
  elseif name == "applymovementlasttalked" then
    cmd.movement = self:ensureMovement(bank, word(args, 1))
  elseif name == "applyonemovement" then
    cmd.object = args[1]
    cmd.steps = { crystalMovement(args[2]), crystalMovement(args[3]) }
  elseif name == "getstring" then
    cmd.string = self:string(bank, word(args, 1))
    cmd.buffer = args[3]
  elseif name == "loadmenu" then
    cmd.menu = self:menu(bank, word(args, 1))
  elseif name == "usestonetable" then
    cmd.stones = self:stoneTable(bank, word(args, 1))
  elseif name == "usepaletteswap" then
    cmd.swaps = self:paletteSwaps(bank, word(args, 1))
  elseif name == "elevator" then
    cmd.floors = self:floors(bank, word(args, 1))
  elseif MON_OPS[name] then
    if args[1] ~= 0 or size > 1 then
      cmd.species, cmd.form = speciesForm(args[1], args[2])
    end
    if name == "loadwildmon" then cmd.level = args[3] end
    -- `giveegg` has no level byte: every egg is EGG_LEVEL
    -- (constants/battle_constants.asm).
    if name == "giveegg" then cmd.level = EGG_LEVEL end
  elseif name == "givepoke" then
    cmd.species, cmd.form = speciesForm(args[1], args[2])
    cmd.level, cmd.item, cmd.ball, cmd.move = args[3], args[4], args[5], args[6]
    -- Crystal's VM reads `trainer` first and falls back to the 4th raw
    -- byte, which here is the item: without it every gift holding an item
    -- would take the trainer arm.  `name` is the field it copies the
    -- nickname from.
    cmd.trainer = args[7]
    if size > 7 then
      cmd.nickname = self:string(bank, word(args, 8))
      cmd.name = cmd.nickname
      cmd.otName = self:string(bank, word(args, 10))
      cmd.otId = args[12] * 256 + args[13] -- bigdw
    end
  elseif name == "getmonname" then
    cmd.species, cmd.form = speciesForm(args[1], args[2])
  elseif MAP_ID_OPS[name] then
    -- `map_id` is group, then number.  `map` is the number, as Crystal's
    -- VM reads it; `mapName` is the constant.
    local at = MAP_ID_OPS[name]
    cmd.group, cmd.map = args[at], args[at + 1]
    cmd.mapName = self:mapName(args[at], args[at + 1])
    if name == "setmapscene" or name == "checkmapscene" then cmd.scene = args[3] end
    if name == "warpmod" or name == "digmod" then cmd.warp = args[1] end
    if name == "warp" then cmd.x, cmd.y = args[3], args[4] end
    if name == "warpfacing" then
      cmd.facing = args[1]
      cmd.x, cmd.y = args[4], args[5]
    end
  end
  local names = CRYSTAL_FIELDS[name]
  if names then
    for i, field in ipairs(names) do
      if field ~= false and cmd[field] == nil then cmd[field] = args[i] end
    end
  end
  if CRYSTAL_ID[name] and cmd.id == nil then cmd.id = cmd.species or args[1] end
  if Opcodes.TERMINATORS[name] then nextPc = nil end
  return cmd, nextPc
end

-- Three `loadmem`s in a row to one address and the next two lay down a far
-- pointer (bank, low, high) for a later `memcall` (the fossils' scientist,
-- AskResurrectFossilScript).  Nothing else names the script it points at, so
-- the walk follows the values.
function Walker:followMemPointer(commands)
  local n = #commands
  local bytes, first = {}, nil
  for i = 1, 3 do
    local cmd = commands[n - 3 + i]
    if not (cmd and cmd.op == "loadmem") then return nil end
    local address = word(cmd.args, 1)
    first = first or address
    if address ~= first + i - 1 then return nil end
    bytes[i] = cmd.args[3]
  end
  return self:enqueue(bytes[1], word(bytes, 2))
end

function Walker:walk(item)
  local bank, pc = item.bank, item.address
  local commands = {}
  for _ = 1, MAX_COMMANDS do
    local opcode = self:byte(bank, pc)
    if opcode == nil then
      commands[#commands + 1] = { op = "truncated", reason = "pc" }
      self.truncated = self.truncated + 1
      break
    end
    local at = pc
    local cmd, nextPc = self:decode(bank, pc, opcode, function(offset)
      return self:byte(bank, at + 1 + offset)
    end)
    commands[#commands + 1] = cmd
    if cmd.op == "loadmem" then self:followMemPointer(commands) end
    if cmd.op == "unknown" then
      cmd.source = "ROM:" .. key(bank, pc)
      self.unknown = self.unknown + 1
      break
    end
    if cmd.op == "truncated" then
      self.truncated = self.truncated + 1
      break
    end
    if nextPc == nil then break end
    -- Falling into code another walk already started: link to it and stop,
    -- so each script body is decoded once.
    local nextKey = key(bank, nextPc)
    if self.queued[nextKey] and nextKey ~= item.key then
      commands[#commands + 1] = { op = "continue", script = nextKey }
      break
    end
    pc = nextPc
  end
  self.scripts[item.key] = commands
end

function Walker:run(progress)
  local index = 1
  while self.queue[index] do
    self:walk(self.queue[index])
    if progress and index % 256 == 0 then progress(index, #self.queue) end
    index = index + 1
  end
  return index - 1
end

-- ---------------------------------------------------------------- map events

function Walker:annotateObject(bank, object)
  local kind, pointer = object.typeId, object.script
  if kind == OBJ_SCRIPT or kind == OBJ_SCRIPT_SILENT then
    object.scriptKey = self:enqueueFrom(bank, pointer)
  elseif kind == OBJ_ITEMBALL then
    object.scriptKey = nil
  elseif kind == OBJ_TRAINER or kind == OBJ_GENERIC then
    object.scriptKey = nil
    if not inWindow(bank, pointer + GENERIC_HEADER - 1) then return end
    local raw = self.rom:bytes(bank, pointer, GENERIC_HEADER)
    local trainer = {
      eventFlag = word(raw, 1),
      class = raw[3], id = raw[4],
      seenText = self:ensureText(bank, word(raw, 5)),
      winText = self:ensureText(bank, word(raw, 7)),
    }
    if kind == OBJ_GENERIC then
      -- The after-battle line follows the header (LoadTrainer_continue
      -- stashes the copy's end as the text to show).
      trainer.afterText = self:ensureText(bank, pointer + GENERIC_HEADER)
    elseif inWindow(bank, pointer + TRAINER_HEADER - 1) then
      local more = self.rom:bytes(bank, pointer + GENERIC_HEADER, TRAINER_HEADER - GENERIC_HEADER)
      trainer.lossText = self:ensureText(bank, word(more, 1))
      trainer.afterScript = self:enqueue(bank, word(more, 3))
      trainer.palette = more[5]
      object.scriptKey = trainer.afterScript
    end
    object.trainer = trainer
  elseif kind == OBJ_POKEMON then
    -- TryObjectEvent .pokemon builds `showcrytext pointer, species`.
    object.scriptKey = nil
    object.text = self:ensureText(bank, pointer)
  elseif kind == OBJ_COMMAND then
    -- The sight byte is the command and the next three bytes its operands
    -- (TryObjectEvent .command copies four bytes and calls them).
    object.scriptKey = nil
    local bytes = { pointer % 256, math.floor(pointer / 256), (object.eventFlag or 0xffff) % 256 }
    object.command = self:decode(bank, 0, object.sight, function(offset) return bytes[offset + 1] end)
  else
    object.scriptKey = nil
  end
end

function Walker:annotateMap(map)
  local bank = map.scripts and map.scripts.bank
  if not bank or bank == 0 then return end
  for _, object in ipairs(map.objects or {}) do self:annotateObject(bank, object) end
  for _, ev in ipairs(map.bgEvents or {}) do
    if ev.kind == BG_JUMPTEXT then
      ev.text = self:ensureText(bank, ev.script)
      ev.scriptKey = nil
    elseif ev.kind == BG_JUMPSTD then
      local label = self.std.byId[ev.std]
      local entry = label and self.std.scripts[label]
      ev.scriptKey = entry and self:enqueue(entry.bank, entry.address)
    elseif ev.script then
      ev.scriptKey = self:enqueue(bank, ev.script)
    end
    if ev.kind == BG_IFSET or ev.kind == BG_IFNOTSET or ev.kind == BG_GROTTOITEM then
      ev.conditional = true
    end
  end
  for _, ev in ipairs(map.coordEvents or {}) do ev.scriptKey = self:enqueue(bank, ev.script) end
  for _, scene in pairs(map.sceneScripts or {}) do scene.scriptKey = self:enqueue(bank, scene.script) end
  for _, callback in ipairs(map.callbacks or {}) do
    callback.scriptKey = self:enqueue(bank, callback.script)
  end
end

function Scripts:extractScripts(results)
  self:beginStage("Map scripts")
  local maps = results and results.maps or {}
  local walker = self:newWalker(results and results.stdScripts)

  -- Std scripts first: only jumpstd/callstd ids reach them.
  for _, entry in pairs(walker.std.scripts) do walker:enqueue(entry.bank, entry.address) end
  local objectEvent = self.symbols.ObjectEvent
  if objectEvent then walker:enqueue(objectEvent[1], objectEvent[2]) end

  local names = {}
  for name in pairs(maps) do if type(maps[name]) == "table" then names[#names + 1] = name end end
  table.sort(names)
  for _, name in ipairs(names) do walker:annotateMap(maps[name]) end
  -- The phone and decoration scripts: no map points at them.
  local events = self:readEventTables(walker)

  local count = walker:run(function(done, total) self:tick("Map scripts", done, total) end)
  walker.scripts.movements = walker.movements
  self.scriptStats = { scripts = count, unknown = walker.unknown, truncated = walker.truncated }

  self:write("maps", maps)
  self:write("scripts", walker.scripts)
  self:write("text", walker.text)
  self:write("text_buffers", walker.textBuffers)
  self:write("events", events)
  self:tick("Map scripts", 1, 1)
  return { scripts = walker.scripts, text = walker.text, events = events }
end

-- ---------------------------------------------------------------- phone and decorations

-- The side tables whose scripts no map points at (PR 6): the phone book,
-- the special calls, the phone engine's own scripts and the five
-- decoration descriptions.  Their scripts are queued on the walker, and the
-- rows keep the keys, as Crystal's events.lua does.
--
--   * PhoneContacts rows (PHONE_CONTACT_SIZE): trainer class and number,
--     `map_id`, then two `db time / dba script` halves; the first is the
--     script that runs when you call them, the second when they call you.
--   * SpecialPhoneCallList rows (SPECIALCALL_SIZE): `dw condition`, the
--     contact, `dba script`.  The condition is one of two routines, named.
--   * describedecoration's arms are code that picks a script: the poster
--     table (`dbw decoration, script` to $ff) with its empty fallback, the
--     ornament and console scripts, and the giant doll's.
function Scripts:readEventTables(walker)
  local consts = self.manifest.constants
  local layout = consts.trainerLayout
  local function scriptRef(bank, address)
    return { script = walker:enqueue(bank, address), scriptBank = bank, scriptAddress = address }
  end
  local out = { generation = 2, engine = "polished" }

  local contacts = self:symbol("PhoneContacts")
  out.phone = {}
  for row = 0, #consts.phoneContactOrder - 1 do
    local raw = self.rom:bytes(contacts.bank, contacts.address + row * layout.phoneContactSize,
      layout.phoneContactSize)
    local callee = scriptRef(raw[6], raw[7] + raw[8] * 256)
    local caller = scriptRef(raw[10], raw[11] + raw[12] * 256)
    out.phone[row] = {
      id = row,
      contact = consts.phoneContactOrder[row + 1],
      -- Crystal's cache keeps the class byte (Phone.lua indexes
      -- trainerClassOrder with it); the name rides beside it.
      trainerClass = raw[1],
      trainerClassName = consts.trainerClassOrder[raw[1] + 1],
      number = raw[2],
      map = raw[3] ~= 0xff and self:mapNameByIds(raw[3], raw[4]) or nil,
      calleeTime = raw[5], callee = callee.script,
      calleeBank = callee.scriptBank, calleeAddress = callee.scriptAddress,
      callerTime = raw[9], caller = caller.script,
      callerBank = caller.scriptBank, callerAddress = caller.scriptAddress,
    }
  end

  local conditions = {}
  for label, name in pairs({ SpecialCallOnlyWhenOutside = "ONLY_WHEN_OUTSIDE",
      SpecialCallWhereverYouAre = "WHEREVER_YOU_ARE" }) do
    local at = self.symbols[label]
    if at then conditions[at[2]] = name end
  end
  local special = self:symbol("SpecialPhoneCallList")
  out.specialCalls = {}
  for row = 0, #consts.specialCallOrder - 2 do
    local raw = self.rom:bytes(special.bank, special.address + row * layout.specialCallSize,
      layout.specialCallSize)
    local condition = raw[1] + raw[2] * 256
    local ref = scriptRef(raw[4], raw[5] + raw[6] * 256)
    out.specialCalls[row + 1] = {
      id = row + 1,      -- SPECIALCALL_NONE is 0: row 0 is call 1
      call = consts.specialCallOrder[row + 2],
      condition = conditions[condition] or condition,
      contact = raw[3],  -- the byte, as in Crystal's cache
      contactName = consts.phoneContactOrder[raw[3] + 1],
      script = ref.script, scriptBank = ref.scriptBank, scriptAddress = ref.scriptAddress,
    }
  end

  -- data/phone/non_trainer_names.asm: a pointer per number, read until the
  -- first name in this bank (row 0 points at a dash string in bank 0).
  -- gen1recomp v0.4.7 reads them from events.lua (Phone's readNames); the
  -- numbers are Polished's (its Lyra and its order), so Crystal's will not
  -- do (phase 35, PR 2).
  local names = self:symbol("NonTrainerCallerNames")
  out.phoneNames = {}
  local first
  for row = 0, 31 do
    local cursor = names.address + row * 2
    if first and cursor >= first then break end
    local pointer = self.rom:word(names.bank, cursor)
    if pointer >= 0x4000 then first = math.min(first or pointer, pointer) end
    -- The second line as Crystal's cache spells it (Phone's splitName
    -- splits on "<LF>").
    local text = self.text:string(pointer >= 0x4000 and names.bank or 0, pointer)
    out.phoneNames[row] = (text:gsub("\n%s*", "<LF>   "))
  end

  out.phoneScripts = {}
  for name, label in pairs({ WrongNumberScript = "WrongNumber.script",
      PhoneOutOfAreaScript = "PhoneOutOfAreaScript",
      PhoneScript_JustTalkToThem = "PhoneScript_JustTalkToThem" }) do
    local at = self:symbol(label)
    out.phoneScripts[name] = scriptRef(at.bank, at.address)
  end

  local posterAt = self:symbol("DecorationDesc_PosterPointers")
  local posters = {}
  for i = 0, 15 do
    local row = posterAt.address + i * 3
    local deco = self.rom:byte(posterAt.bank, row)
    if deco == 0xff then break end
    local ref = scriptRef(posterAt.bank, self.rom:word(posterAt.bank, row + 1))
    ref.decoration = deco
    posters[#posters + 1] = ref
  end
  local function labelRef(label)
    local at = self:symbol(label)
    return scriptRef(at.bank, at.address)
  end
  local poster = labelRef("DecorationDesc_NullPoster")
  poster.posters = posters
  out.decorations = {
    DECODESC_POSTER = poster,
    DECODESC_LEFT_DOLL = labelRef("DecorationDesc_Ornament.OrnamentScript"),
    DECODESC_RIGHT_DOLL = labelRef("DecorationDesc_Ornament.OrnamentScript"),
    DECODESC_BIG_DOLL = labelRef("DecorationDesc_GiantOrnament.BigDollScript"),
    DECODESC_CONSOLE = labelRef("DecorationDesc_Console.ConsoleScript"),
  }
  out.decorationOrder = consts.decoDescOrder
  return out
end

-- ---------------------------------------------------------------- initial events

-- engine/events/initialize_events.asm InitializeEvents: InitialEvents and
-- InitialEngineFlags are words ending in $ffff; InitialVariableSpritesAnd-
-- MapScenes is `dwb address, value` rows ending the same way.  An address in
-- wVariableSprites is a variable sprite; any other is a map's scene byte,
-- named through MapScenes (`map_id`, `dw address`, ending in $ff).
function Scripts:readWords(label)
  local at = self:symbol(label)
  local out = {}
  for i = 0, 1023 do
    local value = self.rom:word(at.bank, at.address + i * 2)
    if value == 0xffff then break end
    out[#out + 1] = value
  end
  return out
end

function Scripts:extractInitialEvents()
  self:beginStage("Initial events")
  local consts = self.manifest.constants
  local events = self:readWords("InitialEvents")
  local engineFlags = self:readWords("InitialEngineFlags")

  local scenesAt = self:symbol("MapScenes")
  local mapsByScene = {}
  for i = 0, 1023 do
    local row = scenesAt.address + i * 4
    local group = self.rom:byte(scenesAt.bank, row)
    if group == 0xff then break end
    local address = self.rom:word(scenesAt.bank, row + 2)
    local list = mapsByScene[address] or {}
    list[#list + 1] = self:mapNameByIds(group, self.rom:byte(scenesAt.bank, row + 1))
    mapsByScene[address] = list
  end

  local sprites, scenes = {}, {}
  local varSprites = self:symbol("wVariableSprites").address
  local slots = 256 - consts.spriteVars
  local at = self:symbol("InitialVariableSpritesAndMapScenes")
  for i = 0, 255 do
    local row = at.address + i * 3
    local address = self.rom:word(at.bank, row)
    if address == 0xffff then break end
    local value = self.rom:byte(at.bank, row + 2)
    if address >= varSprites and address < varSprites + slots then
      sprites[#sprites + 1] = {
        slot = address - varSprites,
        spriteId = value,
        sprite = consts.spriteOrder[value + 1],
      }
    else
      scenes[#scenes + 1] = { address = address, scene = value, maps = mapsByScene[address] or {} }
    end
  end

  local data = {
    generation = 2,
    engine = "polished",
    source = "ROM:InitialEvents/InitialEngineFlags/InitialVariableSpritesAndMapScenes",
    flags = events,
    engineFlags = engineFlags,
    sprites = sprites,
    scenes = scenes,
  }
  self:write("initial_events", data)
  self:tick("Initial events", 1, 1)
  return data
end

return Scripts
