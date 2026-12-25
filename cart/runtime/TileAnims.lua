-- Polished's tile animations on the converted tilesets
-- (docs/dev/tile-anims-plan.md; checked against polishedcrystal v3.3.0).
--
-- The extractor keeps each tileset's animation program as the ROM has it
-- (`animProgram`, src/polished/World.lua): one row a frame
-- (engine/tilesets/tileset_anims.asm, home/video.asm AnimateTileset).  The
-- engine animates a tileset from `tileset.anim` (World:pollTileAnim,
-- World:animLayers) and so does the voxel mod (WaterAnimation.specs), both
-- in Crystal's terms.  This turns a program into that table, for the tiles
-- of the converted tileset (Tilesets.lua: one id per VRAM tile and
-- attributes, `sources` naming each id's VRAM tile).
--
-- Two kinds of row move a tile in v3.3.0: the routines that copy a frame
-- over it, and the scroll of four tiles in a row.  Each animated tile gets a strip of eight rows, one a tick of
-- the engine's 0-7 timer, drawn by compat/TileAnimLayers.lua.
local TileAnims = {}

local TIMER = 8                   -- the engine's timer runs 0-7
local PILLAR = "^AnimateTowerPillarTiles"

-- How many passes of the program one tick of the engine's timer stands for.
-- One, but for Sprout Tower's pillars: their eight frames take four passes
-- each (`maskbits 8, 2`), and nothing else moves there.
function TileAnims.passes(program)
  for _, row in ipairs(program and program.rows or {}) do
    if row.func and row.func:match(PILLAR) then return 4 end
  end
  return 1
end

-- The engine's clock ticks once a period, and its 0-7 timer is what every
-- layer reads: a row of the program is a frame.
function TileAnims.period(program)
  return program and program.rows and #program.rows * TileAnims.passes(program) or 0
end

-- Which frame (1-based) a routine copies, by the ROM's timer
-- (wTileAnimationTimer) at the moment its row runs.
local FOUNTAIN = { 1, 2, 3, 4, 3, 4, 5, 1 }  -- AnimateFountainTile.FountainTilePointers
local TOWER = { 1, 2, 3, 4, 5, 4, 3, 2 }     -- .TowerPillarTiles1Pointers
local function fourSlow(t) return math.floor(t / 2) % 4 + 1 end          -- `maskbits 4, 1`
local function fourSlowAhead(t) return (math.floor(t / 2) + 2) % 4 + 1 end
local function four(t) return t % 4 + 1 end                              -- `maskbits 4`
local function eight(t) return t % 8 + 1 end                             -- `maskbits 8`
local function twoSlow(t) return math.floor(t / 2) % 2 + 1 end           -- `maskbits 2, 1`
local function two(t) return t % 2 + 1 end                               -- `maskbits 2`
local function pillar(t) return TOWER[math.floor(t / 4) % 8 + 1] end     -- `maskbits 8, 2`
TileAnims.FRAME = {
  AnimateWaterTile = fourSlow, AnimateCaveWaterTile = fourSlow, AnimateRockTiles = fourSlow,
  AnimateBuoyTiles = fourSlow, AnimateKantoFlowerTile = fourSlow, AnimateWhirlpoolTiles = fourSlow,
  AnimateLavaBubbleTile2 = fourSlow, AnimateBigStarTile2 = fourSlow, AnimateSmallStarsTile2 = fourSlow,
  AnimateLavaBubbleTile1 = fourSlowAhead, AnimateBigStarTile1 = fourSlowAhead,
  AnimateSmallStarsTile1 = fourSlowAhead,
  AnimateWaterfallTiles = four, AnimateFireTiles = four,
  AnimateKantoBuoyTiles = eight, AnimateRainTiles = eight, AnimateKantoWaterTile = eight,
  AnimateFarawayWaterTiles = eight, AnimateWaterBubbleTiles = eight, AnimateLCDTile = eight,
  AnimateJudgeMachineTiles = eight, -- noise by rDIV: the extractor's eight samples
  AnimateFountainTile = function(t) return FOUNTAIN[t % 8 + 1] end,
  AnimateFlowerTile = twoSlow, AnimateDoubleStarTile = twoSlow, AnimateTinyWaterTiles = twoSlow,
  AnimateTinyRockTiles = twoSlow, AnimateGameCornerTiles = twoSlow, AnimateFlagTiles1 = twoSlow,
  AnimateFlagTiles2 = twoSlow, AnimateTorchTile = twoSlow, AnimateSpinnerTile = twoSlow,
  AnimateForestTreeTiles = two,
  AnimateTowerPillarTiles1 = pillar, AnimateTowerPillarTiles2 = pillar,
  AnimateTowerPillarTiles3 = pillar, AnimateTowerPillarTiles4 = pillar,
}

-- The routines that read hVBlankCounter, not the timer: several of their rows
-- run in one pass, so their tiles move within it.  Their strip's eight rows
-- are a pass (TileAnimLayers.fastRow spreads them over it).
TileAnims.FAST = {
  AnimateTurbineTiles = two,          -- `maskbits 2`
  AnimateTubeLightTiles = twoSlow,    -- `and %10`
  AnimateLampLightTiles = twoSlow,
}

-- The routines that only animate behind a gate, and what the tile shows
-- while it is shut (a strip's ninth row): the spinner writes its first
-- frame unless wSpinning (the cart's `cartSpinning`, SpinTiles.lua); Ilex's
-- trees write nothing unless the forest is restless
-- (ENGINE_HAVE_EXAMINED_GS_BALL, wCelebiEvent bit 2) and the park's lamps
-- nothing but in the evening and at night, so the tileset's own tile stays.
-- compat/TileAnimLayers.lua reads the gates.
TileAnims.GATE = {
  AnimateSpinnerTile = { gate = "spinning", idle = 1 },
  AnimateForestTreeTiles = { gate = "restless", idle = "static" },
  AnimateLampLightTiles = { gate = "night", idle = "static" },
}

-- The rows that move the timer, once a pass.
local TICKS = { StandingTileFrame = true, StandingTileFrame8 = true }

local function newEntry(row, write)
  local gate = TileAnims.GATE[row.func]
  return { strip = write.strip, count = write.count, sequence = {},
    gate = gate and gate.gate, idle = gate and gate.idle, fast = TileAnims.FAST[row.func] and true or nil }
end

-- Notes that `row` leaves frame `frame` on its tiles at step `step`.
local function note(out, row, step, frame)
  for _, write in ipairs(row.writes or {}) do
    local entry = out[write.dest]
    if not entry then
      entry = newEntry(row, write)
      out[write.dest] = entry
    end
    entry.sequence[step] = math.min(frame, write.count or TIMER)
  end
end

-- The timer's routines over the eight ticks: each step shows the frame the
-- tile's last write of its first pass left, with the timer run from 0 the
-- way the ROM runs it.
local function timedFrames(out, program)
  local passes, t = TileAnims.passes(program), 0
  for pass = 0, TIMER * passes - 1 do
    for _, row in ipairs(program.rows) do
      local frame = TileAnims.FRAME[row.func]
      if TICKS[row.func] then
        t = t + 1
      elseif frame and pass % passes == 0 then
        note(out, row, pass / passes + 1, frame(t))
      end
    end
  end
end

-- The VBlank's routines over one pass: step k is what the first frame of
-- its eighth leaves, or the end of the pass before the first write.
local function fastFrames(out, program)
  for step = 1, TIMER do
    for index, row in ipairs(program.rows) do
      local frame = TileAnims.FAST[row.func]
      if frame and (index - 1) * TIMER < (step - 1) * #program.rows + TIMER then
        note(out, row, step, frame(index - 1))
      end
    end
  end
  for _, entry in pairs(out) do
    if entry.fast then
      for step = 1, TIMER do entry.sequence[step] = entry.sequence[step] or entry.sequence[TIMER] end
    end
  end
end

-- The frame each copied tile shows at each step: { [sheet index] = { strip,
-- count, sequence = { 8 frame numbers, 1-based }, gate, idle, fast } }.
function TileAnims.frames(program)
  local out = {}
  if not (program and program.rows) then return out end
  timedFrames(out, program)
  fastFrames(out, program)
  return out
end

-- The steady scrolls.  ScrollFourTilesUpDownLeftRight moves four tiles in a
-- row a pixel each, one each way, every time it runs and for good: Indigo
-- Plateau's currents and the caves', two pixels a pass.
-- { [sheet index] = { dx, dy } }, pixels a pass (right, down > 0).
local FOUR_WAYS = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }
function TileAnims.steady(program)
  local out = {}
  for _, row in ipairs(program and program.rows or {}) do
    if row.tile and row.func == "ScrollFourTilesUpDownLeftRight" then
      for i, step in ipairs(FOUR_WAYS) do
        local tile = row.tile + i - 1
        local s = out[tile] or { dx = 0, dy = 0 }
        s.dx, s.dy = s.dx + step[1], s.dy + step[2]
        out[tile] = s
      end
    end
  end
  return out
end

-- How many rows a strip has: one a timer value, and the gate's idle row.
function TileAnims.rows(entry)
  return entry.idle and 9 or 8
end

-- One converted id's strip, as { [row] = frame } plus its flips: the same
-- key for every id that would draw the same pixels.  A strip made of the
-- record's own tile (a steady scroll, a static idle row) is that record's
-- (`image`, `id`).
function TileAnims.stripKey(entry, attrs, image, id)
  local own = (entry.shift or entry.idle == "static") and ("%s#%d"):format(image or "?", id or -1) or ""
  return ("%s|%s|%s|%s|%s|%d%d"):format(entry.strip or "", table.concat(entry.sequence, ","),
    entry.shift and (entry.shift.dx .. "," .. entry.shift.dy) or "", tostring(entry.idle or ""), own,
    attrs and attrs.xFlip and 1 or 0, attrs and attrs.yFlip and 1 or 0)
end

-- Copies `entry`'s frames into an 8 x (8 * rows) ImageData, row p = pass
-- p's frame, flipped as the converted id draws (the engine draws an
-- animated cell unflipped, and the 3D atlas holds each id as the map shows
-- it).  `source` is the frames' strip; `tile` = { image, x, y }, the id's
-- own unflipped pixels in the converted record's image, for a steady
-- scroll (row p: the tile moved p - 1 passes) and a static idle row.
function TileAnims.buildStrip(entry, attrs, source, newImageData, tile)
  local rows = TileAnims.rows(entry)
  local out = newImageData(8, rows * 8)
  for p = 1, rows do
    local from, sx, sy, dx, dy
    sx, dx, dy = 0, 0, 0
    if p == 9 then
      if entry.idle == "static" then
        from, sx, sy = tile.image, tile.x, tile.y
      else
        from, sy = source, (entry.idle - 1) * 8
      end
    elseif entry.shift then
      from, sx, sy = tile.image, tile.x, tile.y
      dx, dy = entry.shift.dx * (p - 1), entry.shift.dy * (p - 1)
    else
      from, sy = source, ((entry.sequence[p] or 1) - 1) * 8
    end
    for y = 0, 7 do
      for x = 0, 7 do
        local fx = (attrs and attrs.xFlip) and (7 - x) or x
        local fy = (attrs and attrs.yFlip) and (7 - y) or y
        out:setPixel(x, (p - 1) * 8 + y, from:getPixel(sx + (fx - dx) % 8, sy + (fy - dy) % 8))
      end
    end
  end
  return out
end

-- Where a strip key's 8-row strip is written in the cart's cache: named by
-- a hash of the key, so every record drawing the same pixels shares it.
function TileAnims.sheetPath(dir, key)
  local h1, h2 = 5381, 52711
  for i = 1, #key do
    local c = key:byte(i)
    h1 = (h1 * 33 + c) % 4294967296
    h2 = (h2 * 31 + c) % 4294967291
  end
  return ("%sanim/%08x%08x.png"):format(dir, h1, h2)
end

-- The converted ids drawing VRAM tile `vram` (a sheet index): `sources` is
-- Tilesets.plan's, new id + 1 -> source sheet index (bank * 256 + tile).
function TileAnims.idsOf(sources, vram)
  local out = {}
  for i, source in ipairs(sources or {}) do
    if source == vram then out[#out + 1] = i - 1 end
  end
  return out
end

-- The cart's own layers of a converted tileset: { { tile = id, key = strip
-- key, entry = frames entry, attrs } ... } for every converted id of a
-- copied tile, or nil.  Convert writes each key's strip once
-- (TileAnims.layers' `sheet`), and compat/TileAnimLayers.lua draws them.
function TileAnims.layers(program, sources, tileAttrs, image)
  local out = {}
  local frames = TileAnims.frames(program)
  for vram, shift in pairs(TileAnims.steady(program)) do
    frames[vram] = frames[vram] or { shift = shift, sequence = { 1, 2, 3, 4, 5, 6, 7, 8 } }
  end
  local vrams = {}
  for vram in pairs(frames) do vrams[#vrams + 1] = vram end
  table.sort(vrams)
  for _, vram in ipairs(vrams) do
    local entry = frames[vram]
    if #entry.sequence == 8 then
      for _, id in ipairs(TileAnims.idsOf(sources, vram)) do
        local attrs = tileAttrs and tileAttrs[id + 1]
        out[#out + 1] = { tile = id, key = TileAnims.stripKey(entry, attrs, image, id), entry = entry, attrs = attrs }
      end
    end
  end
  return #out > 0 and out or nil
end

-- The engine-shaped `anim` of a converted tileset whose tiles animate
-- (`layers`, TileAnims.layers'), or nil: the engine's clock runs off its
-- period, and the cart's layers are all there is to draw.
function TileAnims.convert(program, layers)
  local period = TileAnims.period(program)
  if period == 0 or not layers then return nil end
  return { period = period, frames = {} }
end

return TileAnims
