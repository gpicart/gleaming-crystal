-- Steps Polished's battle animations in the engine's runner and compares
-- every frame with the real ROM's (Polished's anims plan, PR 1:
-- docs/dev/polished-anims-plan.md, "The work").
--
--   python3 tools/rom/anim_frames.py ROM SYM frames.json      (the ROM side)
--   POLISHED_ROM=<rom> luajit tools/anim_compare.lua frames.json [IDS] [REPORT.md]
--
-- LUA_PATH needs this repository and the engine (scripts/test.sh sets it
-- that way: ./?.lua;.upstream/?.lua).  IDS filters the ROM entries ("33,153"
-- or "all").  The report is written to REPORT.md when given, and its summary
-- printed.  Both the frames and the report are ROM-derived and stay outside
-- the repository.
--
-- Two passes over each animation, both from the same dataset
-- (src/polished/BattleAnims.lua, read from POLISHED_ROM in memory):
--
--   1. As is.  The runner plays the script on its own; the first frame whose
--      object structs or sprites differ from the ROM's is the animation's
--      verdict: "matches", "differs at frame N", or "needs X" when the script
--      reaches a command, object function or BG effect the engine has no
--      entry for.  This is the worklist for PRs 2 to 5.
--   2. One step at a time.  Before each frame, every object struct is set to
--      the ROM's, so what differs after the frame is what that frame's object
--      function did.  This is what says, per object function, whether the
--      engine's entry moves an object the way Polished's does: the answer
--      gpicart gets before PR 2.
--
-- Only the motion fields judge a function (coordinates, offsets, jumptable
-- index, the three vars, param, frameset): duration and frame belong to the
-- frameset runner, which is compared in pass 1 through the sprites.
package.path = "./?.lua;./?/init.lua;" .. package.path
love = love or require("tests.love_stub")

local Json = require("src.link.Json")
local Extractor = require("src.polished.Extractor")
local AnimRunner = require("src.battle.gen2.AnimRunner")
local AnimObjects = require("src.battle.gen2.AnimObjects")
local Commands = require("cart.runtime.battle.anims.Commands")
local Runner = require("cart.runtime.battle.anims.Runner")
local Ready = require("cart.runtime.battle.anims.Ready")

local framesPath, idFilter, reportPath = arg[1], arg[2] or "all", arg[3]
assert(framesPath, "usage: luajit tools/anim_compare.lua frames.json [IDS] [REPORT.md]")

local function readAll(path, mode)
  local f = assert(io.open(path, mode or "r"))
  local s = f:read("*a")
  f:close()
  return s
end

-- ------------------------------------------------------------ the dataset

local manifest = Json.decode(readAll("tools/rom_manifest_polishedcrystal_3_3_0.json"))
local romPath = assert(os.getenv("POLISHED_ROM"), "POLISHED_ROM is not set")
local writer = { lua = function() end, png = function() end, bin = function() end }
local extractor = Extractor.new(readAll(romPath, "rb"), manifest, nil, manifest.romSha1, writer)
local data = extractor:extractPolishedBattleAnims()
local constants = data.constants
local moveOrder = manifest.constants.moveOrder

Commands.install(AnimRunner)

-- Crystal's frameset order, for the aliases Runner.polish gives the
-- engine's object functions.
local crystalManifest = Json.decode(readAll(".upstream/tools/rom_manifest_crystal.json"))
local crystalFramesets = crystalManifest.constants.battleAnimFramesetOrder

local function newRunner(animName, turn, param)
  local runner = AnimRunner.new({
    data = data, constants = constants, battleTurn = turn, animId = animName, param = param or 0,
  })
  return Runner.polish(runner, crystalFramesets)
end

local function scriptFor(id)
  if id >= 1 and id <= 0xff then
    local name = moveOrder[id]
    return data.moves[name], name
  end
  local name = constants.battleAnimIdOrder[id - 0xff]
  return data.ids[name], name
end

-- ------------------------------------------------------------ readiness

-- What a script reaches that the engine has no entry for: commands, object
-- functions (through its objects) and BG effects, following calls and
-- branches (cart/runtime/battle/anims/Ready.lua, the game's own check).
local function needs(key)
  return Ready.needs(data, key)
end

-- ------------------------------------------------------------ the ROM side

local function bytes(hex)
  local out = {}
  for i = 1, #hex, 2 do out[#out + 1] = tonumber(hex:sub(i, i + 1), 16) end
  return out
end

local STRUCT_LEN = 0x18
-- battle_anim_struct (constants/battle_anim_constants.asm), 0-based offsets.
local FIELDS = {
  { "index", 0 }, { "oamFlags", 1 }, { "fixY", 2 }, { "framesetId", 3 }, { "func", 4 },
  { "palette", 5 }, { "tileId", 6 }, { "x", 7 }, { "y", 8 }, { "xOffset", 9 },
  { "yOffset", 10 }, { "param", 11 }, { "duration", 12 }, { "frame", 13 }, { "jt", 14 },
  { "var1", 15 }, { "var2", 16 },
}
local MOTION = { "x", "y", "xOffset", "yOffset", "jt", "var1", "var2", "param", "framesetId" }

local function romStructs(frame)
  local raw = bytes(frame.s)
  local out = {}
  for slot = 1, 10 do
    local st = {}
    for _, f in ipairs(FIELDS) do st[f[1]] = raw[(slot - 1) * STRUCT_LEN + f[2] + 1] end
    st.func = constants.battleAnimFuncOrder[st.func + 1] or st.func
    st.palette = constants.battleAnimObPaletteOrder[st.palette + 1] or st.palette
    st.var3 = raw[(slot - 1) * STRUCT_LEN + 17 + 1]
    out[slot] = st
  end
  return out
end

-- wShadowOAM as the engine's view sees it: tiles relative to the sheets
-- (BATTLEANIM_BASE_TILE off), the palette by name.  An all-zero entry is a
-- free one.
local function romOam(frame)
  local raw = bytes(frame.o)
  local out = {}
  for i = 0, 39 do
    local y, x, tile, attr = raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3], raw[i * 4 + 4]
    if y ~= 0 or x ~= 0 or tile ~= 0 or attr ~= 0 then
      out[#out + 1] = {
        y = y, x = x, tile = (tile - 49) % 256, attr = attr - attr % 16,
        palette = constants.battleAnimObPaletteOrder[attr % 8 + 1],
      }
    end
  end
  return out
end

local function engineOam(runner)
  local out = {}
  for _, o in ipairs(runner:oam()) do
    out[#out + 1] = { y = o.y, x = o.x, tile = o.tile, attr = o.attr - o.attr % 16, palette = o.palette }
  end
  return out
end

local function structDiff(a, b, fields)
  local diff = {}
  for _, f in ipairs(fields) do
    if a[f] ~= b[f] then diff[#diff + 1] = ("%s %s/%s"):format(f, tostring(b[f]), tostring(a[f])) end
  end
  return diff
end

local ALL_FIELDS = {}
for _, f in ipairs(FIELDS) do if f[1] ~= "tileId" then ALL_FIELDS[#ALL_FIELDS + 1] = f[1] end end

local function sameOam(a, b)
  if #a ~= #b then return false, ("%d sprites/%d"):format(#b, #a) end
  for i = 1, #a do
    local d = structDiff(a[i], b[i], { "y", "x", "tile", "attr", "palette" })
    if #d > 0 then return false, ("sprite %d: %s"):format(i, table.concat(d, ", ")) end
  end
  return true
end

-- ------------------------------------------------------------ pass 1

-- The screen-wide values the BG effects and the bgp/obp commands write:
-- wBGP, wOBP0, wOBP1 (the DMG bytes BattleAnimRequestPals turns into
-- colours) and hSCX, hSCY.  Judged apart from the objects, because the
-- engine draws the battlers' fades through its own per-battler state on CGB
-- (BgEffects monShade), so a byte here can differ with nothing wrong on
-- screen; the report lists them for PR 4 to look at.
local function bgDiff(frame, runner)
  local p, c = bytes(frame.p), bytes(frame.c)
  local bg = runner.bg
  local rom = { bgp = p[1], obp0 = p[2], obp1 = p[3], scx = c[1], scy = c[2] }
  local engine = { bgp = bg.bgp, obp0 = bg.obp0, obp1 = bg.obp1, scx = bg.scx % 256, scy = bg.scy % 256 }
  local d = structDiff(rom, engine, { "bgp", "obp0", "obp1", "scx", "scy" })
  return #d > 0 and table.concat(d, ", ") or nil
end

local function pass1(key, name, turn, param, frames)
  local runner = newRunner(name, turn, param):start(key)
  local bgFirst = nil
  for n, frame in ipairs(frames) do
    local ok, err = pcall(runner.step, runner)
    if not ok then return ("error at frame %d: %s"):format(n, tostring(err)) end
    if not bgFirst then
      local d = bgDiff(frame, runner)
      if d then bgFirst = ("frame %d: %s"):format(n, d) end
    end
    local rom = romStructs(frame)
    for slot = 1, 10 do
      local r, e = rom[slot], runner.objects.structs[slot]
      if r.index ~= 0 or e.index ~= 0 then
        local d = structDiff(r, e, ALL_FIELDS)
        if #d > 0 then
          return ("differs at frame %d: slot %d (%s) %s"):format(n, slot,
            tostring(r.index ~= 0 and r.func or e.func), table.concat(d, ", ")), bgFirst
        end
      end
    end
    -- The engine empties the sprites on the frame the script ends; the ROM
    -- does it after that frame's snapshot (RunBattleAnimScript's .done).
    local same, why = true, nil
    if not runner:done() then same, why = sameOam(romOam(frame), engineOam(runner)) end
    if not same then return ("differs at frame %d: oam %s"):format(n, why), bgFirst end
  end
  local extra = runner:done() and 0 or 1
  if extra > 0 then
    local more = 0
    while not runner:done() and more < 4000 do
      local ok = pcall(runner.step, runner)
      if not ok then break end
      more = more + 1
    end
    return ("differs at the end: the engine runs %d frames longer"):format(more), bgFirst
  end
  return "matches", bgFirst
end

-- ------------------------------------------------------------ pass 2

-- funcStats[name] = { frames = n, differ = n, example = "..." }
local funcStats = {}
local function stat(name)
  local s = funcStats[name]
  if not s then
    s = { frames = 0, differ = 0, anims = {}, differAnims = {} }
    funcStats[name] = s
  end
  return s
end

local function setStruct(st, r)
  for _, f in ipairs(FIELDS) do st[f[1]] = r[f[1]] end
end

local function pass2(key, name, turn, param, frames, label)
  local runner = newRunner(name, turn, param):start(key)
  local prev = nil
  for n, frame in ipairs(frames) do
    if prev then
      for slot = 1, 10 do setStruct(runner.objects.structs[slot], prev[slot]) end
    end
    local ok = pcall(runner.step, runner)
    if not ok then break end
    local rom = romStructs(frame)
    if prev then
      for slot = 1, 10 do
        local before, r, e = prev[slot], rom[slot], runner.objects.structs[slot]
        -- The same object on both sides of the frame, in the ROM.
        if before.index ~= 0 and r.index == before.index and type(before.func) == "string" then
          local s = stat(before.func)
          s.frames = s.frames + 1
          s.anims[label] = true
          -- An object the engine deleted on this frame went through an
          -- `oamdelete` in its frameset: the frameset runner's doing, which
          -- pass 1 judges, not the function's.
          local d = e.index == r.index and structDiff(r, e, MOTION) or {}
          if e.index ~= r.index then s.deleted = (s.deleted or 0) + 1 end
          if #d > 0 then
            s.differ = s.differ + 1
            s.differAnims[label] = true
            s.example = s.example or ("%s frame %d: %s"):format(label, n, table.concat(d, ", "))
          end
        end
      end
    end
    prev = rom
  end
end

-- ------------------------------------------------------------ run

local wanted = nil
if idFilter ~= "all" then
  wanted = {}
  for part in idFilter:gmatch("[^,]+") do wanted[tonumber(part)] = true end
end

io.stderr:write("reading ", framesPath, "\n")
local rom = Json.decode(readAll(framesPath))
local entries = {}
for k, v in pairs(rom.ids) do
  local id, turn, param = k:match("^(%d+)/(%d)/(%d+)$")
  id, turn, param = tonumber(id), tonumber(turn), tonumber(param)
  if not wanted or wanted[id] then entries[#entries + 1] = { id = id, turn = turn, param = param, rom = v } end
end
table.sort(entries, function(a, b)
  if a.id ~= b.id then return a.id < b.id end
  if a.param ~= b.param then return a.param < b.param end
  return a.turn < b.turn
end)

local verdicts, counts = {}, { matches = 0, differs = 0, needs = 0, missing = 0, unfinished = 0 }
for _, entry in ipairs(entries) do
  local key, name = scriptFor(entry.id)
  local label = ("%s/%d"):format(name or ("#" .. entry.id), entry.turn)
  if entry.param ~= 0 then label = label .. (" param %d"):format(entry.param) end
  local verdict
  if not key then
    verdict, counts.missing = "no script", counts.missing + 1
  elseif not entry.rom.done then
    verdict, counts.unfinished = "the ROM did not finish it", counts.unfinished + 1
  else
    local lacking = needs(key)
    if #lacking > 0 then
      verdict, counts.needs = "needs " .. table.concat(lacking, ", "), counts.needs + 1
    else
      local bgFirst
      verdict, bgFirst = pass1(key, name, entry.turn, entry.param, entry.rom.frames)
      if bgFirst then
        counts.bg = (counts.bg or 0) + 1
        verdict = verdict .. "; screen values differ at " .. bgFirst
      end
      if verdict:match("^matches") then counts.matches = counts.matches + 1 else counts.differs = counts.differs + 1 end
    end
    pass2(key, name, entry.turn, entry.param, entry.rom.frames, label)
  end
  verdicts[#verdicts + 1] = { label = label, verdict = verdict }
end

-- ------------------------------------------------------------ report

local shared, polishedOnly = {}, {}
for _, name in ipairs(constants.battleAnimFuncOrder) do
  if AnimObjects.FUNCTIONS[name] then shared[#shared + 1] = name else polishedOnly[#polishedOnly + 1] = name end
end
local same, differ, unseen = {}, {}, {}
for _, name in ipairs(shared) do
  local s = funcStats[name]
  if not s or s.frames == 0 then unseen[#unseen + 1] = name
  elseif s.differ > 0 then differ[#differ + 1] = name
  else same[#same + 1] = name end
end

local lines = {}
local function say(fmt, ...) lines[#lines + 1] = fmt:format(...) end
say("# Polished's animations against the ROM")
say("")
say("Animations: %d (each id once per turn and param). Matches: %d. Differs: %d. Needs something the engine lacks: %d. No script: %d. ROM did not finish: %d.",
  #verdicts, counts.matches, counts.differs, counts.needs, counts.missing, counts.unfinished)
say("")
say("Of those that run, screen values (wBGP, wOBP0/1, hSCX/Y) differ somewhere in: %d.", counts.bg or 0)
say("")
say("Object functions both games name: %d. Same motion on every frame seen: %d. Differs: %d. Not reached by any animation: %d. Polished's own: %d.",
  #shared, #same, #differ, #unseen, #polishedOnly)
say("")
say("## Object functions that differ")
say("")
for _, name in ipairs(differ) do
  local s = funcStats[name]
  local n = 0
  for _ in pairs(s.differAnims) do n = n + 1 end
  local total = 0
  for _ in pairs(s.anims) do total = total + 1 end
  say("- %s: %d of %d frames, %d of %d animations; first: %s", name, s.differ, s.frames, n, total, s.example)
end
say("")
say("## Object functions that match")
say("")
for _, name in ipairs(same) do say("- %s (%d frames)", name, funcStats[name].frames) end
say("")
say("## Not reached")
say("")
for _, name in ipairs(unseen) do say("- %s", name) end
say("")
say("## Polished's own object functions")
say("")
for _, name in ipairs(polishedOnly) do say("- %s", name) end
say("")
say("## Animations")
say("")
for _, v in ipairs(verdicts) do say("- %s: %s", v.label, v.verdict) end

local text = table.concat(lines, "\n") .. "\n"
if reportPath then
  local f = assert(io.open(reportPath, "w"))
  f:write(text)
  f:close()
end
for i = 1, 6 do print(lines[i]) end
