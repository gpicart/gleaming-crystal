-- Polished's tile animations on the converted tilesets
-- (docs/dev/tile-anims-plan.md).
--
-- The extractor keeps each tileset's animation program as the ROM has it
-- (`animProgram`, src/polished/World.lua): one row a frame, in VRAM bank 0
-- (engine/tilesets/tileset_anims.asm, home/video.asm AnimateTileset).  The
-- engine animates a tileset from `tileset.anim` (World:pollTileAnim,
-- World:animLayers) and so does the voxel mod (WaterAnimation.specs), both
-- in Crystal's terms.  This turns a program into that table, for the tiles
-- of the converted tileset (Tilesets.lua: one id per VRAM tile and
-- attributes, `sources` naming each id's VRAM tile).
--
-- PR 1: the buffer scrolls.  A WriteTileToBuffer / ScrollTile* /
-- ReadTileFromBuffer run rotates one tile a pass: the waterfalls
-- (ScrollTileDown three times) and the side-to-side water
-- (ScrollTileRightLeft).  Crystal's `WriteTileFromAnimBuffer` row with
-- `scroll = { h, v }` is the same thing, and both the engine and the mod
-- draw it.
local TileAnims = {}

-- The engine's clock ticks once a period, and its 0..7 timer is what every
-- layer reads.  The period is the whole pass: one tick per pass of the
-- program, so a scroll moves as many pixels a tick as the ROM's pass does.
function TileAnims.period(program)
  return program and program.rows and #program.rows or 0
end

-- The scrolled buffers of a program: { [vram tile] = { h, v } }.  `v` is
-- pixels down a pass (negative: up); `h` counts the ScrollTileRightLeft
-- swings.  A run that moves nothing (the Tunnel's $30 and $31) is left out.
function TileAnims.scrolls(program)
  local out = {}
  local pending, tile = nil, nil
  for _, row in ipairs(program and program.rows or {}) do
    local f = row.func
    if f == "WriteTileToBuffer" and row.tile then
      pending, tile = { h = 0, v = 0 }, row.tile
    elseif pending and not row.tile and f == "ScrollTileDown" then
      pending.v = pending.v + 1
    elseif pending and not row.tile and f == "ScrollTileUp" then
      pending.v = pending.v - 1
    elseif pending and not row.tile and f == "ScrollTileRightLeft" then
      pending.h = pending.h + 1
    elseif f == "ReadTileFromBuffer" then
      if pending and row.tile == tile and (pending.h ~= 0 or pending.v ~= 0) then
        out[tile] = pending
      end
      pending, tile = nil, nil
    end
  end
  return out
end

-- PR 2: the routines that copy a frame into a tile.  The extractor puts on
-- each such row the tile it writes (`dest`), the strip of its frames
-- (`strip`, `count`).  Which frame a routine copies depends on the ROM's
-- 0-7 timer (wTileAnimationTimer) at the moment its row runs:
local FOUNTAIN = { 1, 2, 3, 4, 3, 4, 5, 1 }  -- AnimateFountain.FountainTilePointers
local TOWER = { 1, 2, 3, 4, 5, 4, 3, 2 }     -- .TowerPillarTileFrameIndexes / $10
local function half(t) return math.floor((t % 8) / 2) end -- `maskbits 4, 1`
TileAnims.FRAME = {
  AnimateWaterTile = function(t) return half(t) + 1 end,
  AnimateKantoWaterTile = function(t) return half(t) + 1 end,
  AnimateKantoFlowerTile = function(t) return half(t) + 1 end,
  LavaBubbleAnim2 = function(t) return half(t) + 1 end,
  LavaBubbleAnim4 = function(t) return half(t) + 1 end,
  LavaBubbleAnim1 = function(t) return (half(t) + 2) % 4 + 1 end, -- phase shift 2
  LavaBubbleAnim3 = function(t) return (half(t) + 2) % 4 + 1 end,
  AnimateRainPuddleTile = function(t) return t % 8 + 1 end,
  AnimateRainWaterTile = function(t) return t % 8 + 1 end,
  AnimateFarawayWaterTile = function(t) return t % 8 + 1 end,
  AnimateLCDTile = function(t) return t % 8 + 1 end,
  AnimateFountain = function(t) return FOUNTAIN[t % 8 + 1] end,
  AnimateFlowerTile = function(t) return math.floor(t / 2) % 2 + 1 end,  -- `maskbits 2, 1`
  AnimateTinyWaterTile = function(t) return math.floor(t / 2) % 2 + 1 end,
  AnimateWhirlpoolTile = function(t) return t % 4 + 1 end,
  AnimateTowerPillarTile = function(t) return TOWER[t % 8 + 1] end,
  -- PR 3: the gated ones.  The spinner `maskbits 2, 1`; Ilex's trees
  -- `maskbits 2`, the *2 rows a frame apart (`xor 1`), and those come
  -- later in the pass, so theirs is the frame the pass leaves.
  SpinnerAnimation = function(t) return math.floor(t / 2) % 2 + 1 end,
  ForestTreeLeftAnimation = function(t) return t % 2 + 1 end,
  ForestTreeRightAnimation = function(t) return t % 2 + 1 end,
  ForestTree2LeftAnimation = function(t) return t % 2 + 1 end,
  ForestTree2RightAnimation = function(t) return t % 2 + 1 end,
  ForestTreeLeftAnimation2 = function(t) return (t + 1) % 2 + 1 end,
  ForestTreeRightAnimation2 = function(t) return (t + 1) % 2 + 1 end,
  ForestTree2LeftAnimation2 = function(t) return (t + 1) % 2 + 1 end,
  ForestTree2RightAnimation2 = function(t) return (t + 1) % 2 + 1 end,
}

-- The routines that only animate behind a gate, and what the tile shows
-- while it is shut (a strip's ninth row): the spinner writes its first
-- frame unless wSpinning (the cart's `cartSpinning`, SpinTiles.lua); Ilex's
-- trees write nothing unless the forest is restless
-- (ENGINE_HAVE_EXAMINED_GS_BALL, wCelebiEvent bit 2), so the tileset's own
-- tile stays.  compat/TileAnimLayers.lua reads the gates.
local RESTLESS = { gate = "restless", idle = "static" }
TileAnims.GATE = {
  SpinnerAnimation = { gate = "spinning", idle = 1 },
  ForestTreeLeftAnimation = RESTLESS, ForestTreeRightAnimation = RESTLESS,
  ForestTree2LeftAnimation = RESTLESS, ForestTree2RightAnimation = RESTLESS,
  ForestTreeLeftAnimation2 = RESTLESS, ForestTreeRightAnimation2 = RESTLESS,
  ForestTree2LeftAnimation2 = RESTLESS, ForestTree2RightAnimation2 = RESTLESS,
}

-- The rows that move the timer: StandingTileFrame(8) once a pass, and
-- ScrollTileRightLeft, which moves it too (Cave, Ice Path, Tunnel).
local TICKS = { StandingTileFrame = true, StandingTileFrame8 = true, ScrollTileRightLeft = true }

-- The frame each copied tile shows over eight passes: { [vram tile] =
-- { strip, count, sequence = { 8 frame numbers, 1-based } } }.  The
-- engine's clock moves once a pass (TileAnims.period), so pass p shows the
-- frame the tile's last write of that pass left in VRAM, with the timer
-- run from 0 the way the ROM runs it.
function TileAnims.frames(program)
  local out = {}
  local rows = program and program.rows or {}
  local t = 0
  for pass = 1, 8 do
    for _, row in ipairs(rows) do
      if TICKS[row.func] then
        t = (t + 1) % 8
      else
        local frame = row.dest and row.strip and TileAnims.FRAME[row.func]
        if frame then
          local entry = out[row.dest]
          if not entry then
            entry = { strip = row.strip, count = row.count, sequence = {} }
            out[row.dest] = entry
          end
          entry.strip, entry.count = row.strip, row.count
          local gate = TileAnims.GATE[row.func]
          entry.gate, entry.idle = gate and gate.gate, gate and gate.idle
          entry.sequence[pass] = math.min(frame(t), row.count or 8)
        end
      end
    end
  end
  return out
end

-- PR 3: the steady scrolls.  ScrollTileUp/Down/Left/Right on a VRAM tile
-- itself (not on wTileAnimBuffer) move it a pixel each, every pass and for
-- good: Kanto's currents $10-$13 and the caves' $4e $4f $5e $5f, two pixels
-- a pass.  { [vram tile] = { dx, dy } }, pixels a pass (right, down > 0).
local STEP = { ScrollTileUp = { 0, -1 }, ScrollTileDown = { 0, 1 },
  ScrollTileLeft = { -1, 0 }, ScrollTileRight = { 1, 0 } }
function TileAnims.steady(program)
  local out = {}
  for _, row in ipairs(program and program.rows or {}) do
    local step = row.tile and STEP[row.func]
    if step then
      local s = out[row.tile] or { dx = 0, dy = 0 }
      s.dx, s.dy = s.dx + step[1], s.dy + step[2]
      out[row.tile] = s
    end
  end
  for tile, s in pairs(out) do
    if s.dx % 8 == 0 and s.dy % 8 == 0 then out[tile] = nil end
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

-- The converted ids drawing VRAM tile `vram` (bank 0): `sources` is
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

-- The engine-shaped `anim` of a converted tileset, or nil when nothing of
-- it moves.  `layers` (optional, TileAnims.layers with each one's `sheet`
-- set) makes a tileset with only copied tiles animate too: the engine's
-- clock runs off `anim.period`.
function TileAnims.convert(program, sources, layers)
  local period = TileAnims.period(program)
  if period == 0 then return nil end
  local frames = {}
  local scrolls = TileAnims.scrolls(program)
  local vrams = {}
  for vram in pairs(scrolls) do vrams[#vrams + 1] = vram end
  table.sort(vrams)
  for _, vram in ipairs(vrams) do
    local s = scrolls[vram]
    for _, id in ipairs(TileAnims.idsOf(sources, vram)) do
      frames[#frames + 1] = { func = "WriteTileFromAnimBuffer", tile = id, scroll = { h = s.h, v = s.v } }
    end
  end
  if #frames == 0 and not layers then return nil end
  return { period = period, frames = frames }
end

return TileAnims
