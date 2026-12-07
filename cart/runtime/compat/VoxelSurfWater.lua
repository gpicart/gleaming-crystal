-- Surf's water body in 3D battles (gpicart's playtest, 2026-11-24).
--
-- Polished's Surf (like Crystal's) draws only the crest of the wave: one
-- row of 22 sprites (BATTLEANIMOAMSET_22) that rises over the screen and
-- falls again, over a background that wobbles by 2 pixels.  On the Game
-- Boy's white battle background that line reads as a wave.  In a battle
-- Gmarc's voxel mod stages in 3D, the same line floats over the grass like
-- a blue thread, with no water under it.  gpicart chose (decision card,
-- 2026-11-24) a translucent body of water under the crest, in 3D only: the
-- 2D battle keeps the ROM's picture.
--
-- How: the mod draws the move's objects into its effects texture (the GB
-- screen, 160 by 144) through BattleAnimView.drawObjects, inside its
-- GoldBattle.render.  While that render runs and a Surf object
-- (BATTLE_ANIM_FUNC_SURF) is alive, every pixel column under the crest is
-- filled from the crest's first drawn pixel down to the bottom of the
-- screen, in the crest's own light colour, BEFORE the sprites: the crest
-- is drawn over its water, and the water follows the crest up and down.
--
-- The mod draws that texture as a cut-out (its shader discards a texel
-- under half alpha and draws the rest opaque), so a translucent fill does
-- not show at all.  The water is a checkerboard of whole GB pixels
-- instead, the Game Boy's own way of "half seen through": every other
-- pixel is water, the field and the Pokemon show between them.
-- No change to the mod or the engine; anything unexpected leaves the
-- picture as it was (one log line).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local VoxelSurfWater = {}

VoxelSurfWater.FUNC = "BATTLE_ANIM_FUNC_SURF"
-- The palette entry the water takes: the crest's light blue (colour 1 of
-- PAL_BTLCUSTOM_WATER, the second of its four).
VoxelSurfWater.COLOR = 2
VoxelSurfWater.SCREEN_W, VoxelSurfWater.SCREEN_H = 160, 144
local OAM_X_BIAS, OAM_Y_BIAS = 8, 16
local OAM_YFLIP, OAM_XFLIP = 0x40, 0x20

VoxelSurfWater.state = { inRender = false, frames = 0 }

-- Whether `runner` has a Surf object alive.
function VoxelSurfWater.active(runner)
  local objects = type(runner) == "table" and runner.objects
  local structs = type(objects) == "table" and objects.structs
  if type(structs) ~= "table" then return false end
  for _, st in ipairs(structs) do
    if st.index ~= 0 and st.func == VoxelSurfWater.FUNC then return true end
  end
  return false
end

-- Where the water starts in each screen column: [x] = first row, for x in
-- 0..159, from the sprites in `oam` (the runner's OAM, entries with x, y,
-- attr).  `profileOf(obj)` answers the sprite's tile as [0..7] = the first
-- and last drawn row of each tile column ({ first, last }, nil when the
-- column is empty), or nil to skip the sprite.  Love-free.
function VoxelSurfWater.columns(oam, profileOf)
  local tops = {}
  for _, obj in ipairs(oam or {}) do
    local profile = profileOf(obj)
    if profile then
      local attr = obj.attr or 0
      local xflip = bit.band(attr, OAM_XFLIP) ~= 0
      local yflip = bit.band(attr, OAM_YFLIP) ~= 0
      local left, top = obj.x - OAM_X_BIAS, obj.y - OAM_Y_BIAS
      for col = 0, 7 do
        local rows = profile[xflip and 7 - col or col]
        local x = left + col
        if rows and x >= 0 and x < VoxelSurfWater.SCREEN_W then
          local first = yflip and 7 - rows[2] or rows[1]
          local y = math.max(0, top + first)
          if y < VoxelSurfWater.SCREEN_H and (tops[x] == nil or y < tops[x]) then tops[x] = y end
        end
      end
    end
  end
  return tops
end

-- The crest spans the whole width (x -88 to +95 around the screen's middle),
-- so a column with no crest over it is one whose sprites rose above the
-- top of the screen: the wave has passed over it, it is water from row 0.
-- With no crest pixel on screen at all, the whole screen is water only
-- while the crest rests at the top (`atTop`: the Surf object's third
-- state, between rising and falling); otherwise nothing is drawn.
function VoxelSurfWater.complete(tops, atTop)
  if next(tops) == nil and not atTop then return tops end
  for x = 0, VoxelSurfWater.SCREEN_W - 1 do
    if tops[x] == nil then tops[x] = 0 end
  end
  return tops
end

-- Whether the Surf object rests at the top of the screen (its jumptable's
-- third state, DoNothing, until anim_incobj sends it down).
function VoxelSurfWater.atTop(runner)
  for _, st in ipairs(runner.objects.structs) do
    if st.index ~= 0 and st.func == VoxelSurfWater.FUNC then return st.jt == 2 end
  end
  return false
end

-- The runs of columns that share a first row, left to right:
-- { x, width, y } each, so the fill is a few rectangles and not 160.
function VoxelSurfWater.runs(tops)
  local runs, current = {}, nil
  for x = 0, VoxelSurfWater.SCREEN_W - 1 do
    local y = tops[x]
    if y and current and current[3] == y and current[1] + current[2] == x then
      current[2] = current[2] + 1
    elseif y then
      current = { x, 1, y }
      runs[#runs + 1] = current
    else
      current = nil
    end
  end
  return runs
end

-- Which loaded sheet a tile id falls in (the engine view's sheetForTile).
local function sheetForTile(runner, tile)
  local loaded = runner.loaded or {}
  for i = #loaded, 1, -1 do
    local entry = loaded[i]
    if tile >= entry.tile and tile < entry.tile + math.max(entry.tiles, 1) then
      return entry, tile - entry.tile
    end
  end
  return nil
end

-- A tile's drawn rows per column, read once from its sheet's pixels: a
-- pixel is drawn when it is not colour 0 (white in the cache's grey sheets).
local profiles = {}
local function profileFor(view, runner, obj, Assets)
  local entry, index = sheetForTile(runner, obj.tile or 0)
  if not entry or entry.battler then return nil end
  local sheet = (view.data and view.data.gfx or {})[entry.gfx]
  if not sheet or not sheet.image then return nil end
  local key = sheet.image .. "#" .. index
  local cached = profiles[key]
  if cached ~= nil then return cached or nil end
  local ok, data = pcall(Assets.imageData, sheet.image)
  if not ok or not data then
    profiles[key] = false
    return nil
  end
  local wide = sheet.wide or 8
  local tx, ty = (index % wide) * 8, math.floor(index / wide) * 8
  local w, h = data:getDimensions()
  local profile = {}
  if tx + 8 <= w and ty + 8 <= h then
    for col = 0, 7 do
      for row = 0, 7 do
        local r, g, b, a = data:getPixel(tx + col, ty + row)
        if a > 0 and (r < 1 or g < 1 or b < 1) then
          local rows = profile[col]
          if rows then rows[2] = row else profile[col] = { row, row } end
        end
      end
    end
  end
  profiles[key] = profile
  return profile
end

-- The 2 by 2 checkerboard, white where the water is drawn, repeating.
local checkerImage
local function checker()
  if checkerImage then return checkerImage end
  local data = love.image.newImageData(2, 2, "rgba8")
  data:setPixel(0, 0, 1, 1, 1, 1)
  data:setPixel(1, 1, 1, 1, 1, 1)
  checkerImage = love.graphics.newImage(data)
  checkerImage:setFilter("nearest", "nearest")
  checkerImage:setWrap("repeat", "repeat")
  return checkerImage
end

-- The water under the crest, in the effects texture's GB coordinates.
function VoxelSurfWater.draw(view, runner, battle, Assets)
  local oam = runner:oam() or {}
  local tops = VoxelSurfWater.columns(oam, function(obj)
    return profileFor(view, runner, obj, Assets)
  end)
  VoxelSurfWater.complete(tops, VoxelSurfWater.atTop(runner))
  local first = oam[1]
  local colors = first and view.objPalette and view:objPalette(first.palette, battle)
  -- With no crest sprite on screen, the colour the crest last had.
  local c = colors and colors[VoxelSurfWater.COLOR] or VoxelSurfWater.state.color
  if not c then return false end
  VoxelSurfWater.state.color = c
  local G = love.graphics
  local image = checker()
  local shader = G.getShader()
  local r, g, b, a = G.getColor()
  G.setShader()
  G.setColor((c[1] or 0) / 255, (c[2] or 0) / 255, (c[3] or 0) / 255, 1)
  -- The quad's viewport is in screen pixels over the repeating 2 by 2
  -- pattern, so every run lines up with the same checkerboard.
  local quad = VoxelSurfWater.quad
  for _, run in ipairs(VoxelSurfWater.runs(tops)) do
    local h = VoxelSurfWater.SCREEN_H - run[3]
    if quad then quad:setViewport(run[1], run[3], run[2], h, 2, 2)
    else
      quad = G.newQuad(run[1], run[3], run[2], h, 2, 2)
      VoxelSurfWater.quad = quad
    end
    G.draw(image, quad, run[1], run[3])
  end
  G.setColor(r, g, b, a)
  G.setShader(shader)
  return true
end

-- `V` is the mod's library.  Returns true when installed.
function VoxelSurfWater.install(V, Log, BattleAnimView, Assets)
  local okB, GoldBattle = pcall(V.require, "GoldBattle")
  if not (okB and type(GoldBattle) == "table" and type(GoldBattle.render) == "function") then
    if Log then Log.say("voxel: Surf's water off (the mod's GoldBattle changed)") end
    return false
  end
  if GoldBattle.cartSurfWater then return false end
  GoldBattle.cartSurfWater = true
  BattleAnimView = BattleAnimView or require("src.ui.gen2.BattleAnimView")
  Assets = Assets or require("src.render.Assets")
  local state = VoxelSurfWater.state

  local render = GoldBattle.render
  GoldBattle.render = function(...)
    local before = state.inRender
    state.inRender = true
    local ok, a, b = pcall(render, ...)
    state.inRender = before
    if not ok then error(a, 0) end
    return a, b
  end

  local said = false
  local drawObjects = Patch.original(BattleAnimView, "drawObjects")
  Patch.wrap(BattleAnimView, "drawObjects", function(self, runner, battle, ...)
    if state.inRender and runner and VoxelSurfWater.active(runner) then
      local ok, drawn = pcall(VoxelSurfWater.draw, self, runner, battle, Assets)
      if ok and drawn then state.frames = state.frames + 1
      elseif not ok and not said and Log then
        said = true
        Log.say("voxel: Surf's water not drawn (%s)", tostring(drawn))
      end
    end
    return drawObjects(self, runner, battle, ...)
  end)
  return true
end

return VoxelSurfWater
