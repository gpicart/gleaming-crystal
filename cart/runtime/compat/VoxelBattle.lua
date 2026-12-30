-- Battles staged on the map by Gmarc's Gen 2 Voxel Mod (PR 5;
-- docs/dev/phase23-plan.md).  The battle on the map is the mod's; the
-- cart's part is to fit in it.  Only installed when the mod is there
-- (compat/Voxel.lua).
--
--   * The back view (3D BACK PIC, off by default: gpicart prefers the mod's
--     front).  The mod draws both sides with front pictures: while it captures the player's side it replaces
--     the screen's `pic` with one that asks for the front.  The battle's own
--     drawPic is what it calls with back = true, so the cart answers there:
--     while the mod's `pic` is on the screen and the side is the player's,
--     the picture is the back one, cut out the way the mod cuts out its
--     own.  A Black/White animated front (the mod's BTL SPRITES) is replaced
--     the same way; with the option off the mod's choice stands.
--   * The animated sprites.  The mod asks its Black/White provider for the
--     species record's `dex`, or its `index` when there is none; Polished's
--     species past Celebi are numbered in Polished's own order (Azurill is
--     252), so the lookup would land on the wrong Pokemon.  The cart puts a
--     provider of its own in front of the mod's (registerBattleSpriteProvider
--     under the same source, which the mod asks first): it answers with the
--     national number, and with nothing (Polished's picture stays) for a
--     species newer than Black/White and for a mon with a form, regional or
--     cosmetic, whose art Black/White does not have.
--   * The HUD.  The mod lays its glass panels out by its own rule
--     (GoldBattleHud.layout): the player's panel covers columns 9 to 18 of
--     the GB screen, Crystal's HUD; Polished's starts a column later and
--     puts the star on column 19 (Hud.playerLayout).  On the map the cart's
--     player HUD is drawn a column to the left, inside the panel.  With
--     BATTLE HUD 3D the cart draws the HUD itself, as cards
--     (ui/BattleCards.lua, docs/dev/battle-hud-plan.md): the mod's
--     GoldBattleHud.draw is replaced, with the mod's own as the fall back.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local VoxelBattle = {}
VoxelBattle.Cards = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".ui.BattleCards")

-- How far the player's HUD moves on the map, in pixels.
VoxelBattle.PLAYER_HUD_DX = -8

function VoxelBattle.installHud(BattleState)
  if BattleState.cartVoxelHud then return false end
  BattleState.cartVoxelHud = true
  local drawPlayerHud = Patch.original(BattleState, "drawPlayerHud")
  Patch.wrap(BattleState, "drawPlayerHud", function(self, ...)
    -- The battle cards place their own card (ui/BattleCards.lua).
    if self:bgMode() ~= "voxel" or VoxelBattle.Cards.on(self) then return drawPlayerHud(self, ...) end
    local G = love.graphics
    G.push()
    G.translate(VoxelBattle.PLAYER_HUD_DX, 0)
    local ok, err = pcall(drawPlayerHud, self, ...)
    G.pop()
    if not ok then error(err, 0) end
  end)
  return true
end

-- The national number of each of Polished's species past Celebi that
-- Black/White has (Gen 3 and 4); the rest of them are newer.
VoxelBattle.NATIONAL = {
  AZURILL = 298, WYNAUT = 360, AMBIPOM = 424, MISMAGIUS = 429, HONCHKROW = 430, BONSLY = 438,
  MIME_JR_ = 439, HAPPINY = 440, MUNCHLAX = 446, MANTYKE = 458, WEAVILE = 461, MAGNEZONE = 462,
  LICKILICKY = 463, RHYPERIOR = 464, TANGROWTH = 465, ELECTIVIRE = 466, MAGMORTAR = 467,
  TOGEKISS = 468, YANMEGA = 469, LEAFEON = 470, GLACEON = 471, GLISCOR = 472, MAMOSWINE = 473,
  PORYGON_Z = 474,
}
VoxelBattle.LAST_BW = 649
VoxelBattle.SOURCE = "gen5_bw"

-- The national number to ask Black/White for, or nil to keep Polished's
-- picture.  `def` is the species record, `form` the mon's form (Forms.of).
function VoxelBattle.national(species, def, form)
  if form ~= nil then return nil end
  local n = VoxelBattle.NATIONAL[species]
  if n == nil then
    local index = def and def.index
    -- Polished's first 251 are the national order.
    if type(index) ~= "number" or index < 1 or index > 251 then return nil end
    n = index
  end
  if n > VoxelBattle.LAST_BW then return nil end
  return n
end

-- A provider in front of `inner` (the mod's own for the source): the same
-- contract, the national number in the request, nil for what it refuses.
function VoxelBattle.provider(inner, formOf)
  local p = { apiVersion = inner.apiVersion, capabilities = inner.capabilities, cart = true }
  p.frame = function(request)
    local mon = type(request) == "table" and request.mon
    if type(mon) ~= "table" then return nil end
    local data = request.battleId and request.battleId.game and request.battleId.game.data
    local def = data and data.pokemon and data.pokemon[mon.species]
    local n = VoxelBattle.national(mon.species, def, formOf(mon))
    if not n then return nil end
    local copy = {}
    for k, v in pairs(request) do copy[k] = v end
    copy.dex = n
    return inner.frame(copy)
  end
  if type(inner.status) == "function" then p.status = function(...) return inner.status(...) end end
  if type(inner.update) == "function" then p.update = function(...) return inner.update(...) end end
  return p
end

function VoxelBattle.installSprites(V, register, formOf)
  local ok, inner = pcall(V.require, "ImportedBattleSprites")
  if not (ok and type(inner) == "table" and type(inner.frame) == "function") then return false end
  return register(VoxelBattle.SOURCE, "BLACK/WHITE", VoxelBattle.provider(inner, formOf)) == true
end

-- The middle of the player's picture box, in GB pixels (40: hlcoord 2, 6
-- and six tiles wide).
function VoxelBattle.backAxis(BattleState)
  return (BattleState.PLAYER_PIC_TILE_X or 2) * 8 + (BattleState.PLAYER_PIC_TILES or 6) * 4
end

-- The pixels of a picture to make solid white: the clear ones the
-- outline encloses, i.e. clear and not reached from the border through
-- clear or white pixels (`background(w, h, pixel)`, the mod's cutout
-- flood, gives those reached).  Keys are y * w + x.
function VoxelBattle.enclosedClear(w, h, pixel, background)
  local outside = background(w, h, pixel)
  local fill = {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local key = y * w + x
      local _, _, _, a = pixel(x, y)
      if a == 0 and not outside[key] then fill[#fill + 1] = key end
    end
  end
  return fill
end

-- The player's back picture with its enclosed white solid, made once per
-- picture; the picture itself when it cannot be read.
local solidBacks = setmetatable({}, { __mode = "k" })
function VoxelBattle.solidBack(Cutout, image, path)
  if not image or not path then return image end
  if solidBacks[image] then return solidBacks[image] end
  local ok, made = pcall(function()
    local data = require("src.render.Assets").imageData(path)
    local w, h = data:getDimensions()
    local fill = VoxelBattle.enclosedClear(w, h, function(x, y) return data:getPixel(x, y) end, Cutout.background)
    for _, key in ipairs(fill) do data:setPixel(key % w, math.floor(key / w), 1, 1, 1, 1) end
    local out = love.graphics.newImage(data)
    out:setFilter("nearest", "nearest")
    return out
  end)
  solidBacks[image] = ok and made or image
  return solidBacks[image]
end

-- The player's side as the mod captures it with a front pic: the engine
-- draws that side with back = true, which never asks frontAnimFrame, so
-- PIC LOOP's frame (battle/PicLoop.lua) would not show.  When the screen's
-- frontAnimFrame (the mod's, which cuts the sheet out, and answers nothing
-- for a Black/White sprite) has a frame for the mon, the frame is drawn on
-- a canvas of its own and handed to drawPic as the mon's picture, with
-- the static pic's path and flags (its scale and colours).
local frameCanvases = setmetatable({}, { __mode = "k" })
function VoxelBattle.frameImage(sheet, quad, size)
  local byQuad = frameCanvases[sheet]
  if not byQuad then
    byQuad = setmetatable({}, { __mode = "k" })
    frameCanvases[sheet] = byQuad
  end
  local canvas = byQuad[quad]
  if canvas then return canvas end
  local G = love.graphics
  local ok, made = pcall(G.newCanvas, size, size, { dpiscale = 1 })
  if not ok or not made then return nil end
  made:setFilter("nearest", "nearest")
  G.push("all")
  G.setCanvas(made)
  G.origin()
  G.setScissor()
  G.setShader()
  G.setColor(1, 1, 1, 1)
  G.clear(0, 0, 0, 0)
  G.draw(sheet, quad, 0, 0)
  G.pop()
  byQuad[quad] = made
  return made
end

function VoxelBattle.drawFrontFrame(self, mon, back, drawPic)
  if not self.frontAnimFrame then return drawPic(self, mon, back) end
  local sheet, quad, size = self:frontAnimFrame(mon)
  local frame = sheet and quad and VoxelBattle.frameImage(sheet, quad, size)
  if not frame then return drawPic(self, mon, back) end
  local modPic = rawget(self, "pic")
  self.pic = function(s, m, isBack)
    local image, trueColor, path = modPic(s, m, isBack)
    if m == mon and image then return frame, trueColor, path end
    return image, trueColor, path
  end
  local ok, err = pcall(drawPic, self, mon, back)
  self.pic = modPic
  if not ok then error(err, 0) end
end

-- `V` is the mod's library (exports.lib, its V.require); `backPic()` says
-- whether the option is on.
function VoxelBattle.installBackPic(BattleState, V, backPic)
  if BattleState.cartVoxelBackPic then return false end
  BattleState.cartVoxelBackPic = true
  local Cutout = V.require("BattleCutout")
  local classPic, classScale = BattleState.pic, BattleState.picScale
  local drawPic = Patch.original(BattleState, "drawPic")
  Patch.wrap(BattleState, "drawPic", function(self, mon, back)
    -- The player's own back picture, before the send-out (playtest
    -- 2026-11-18: the shirt, the hand and the ball showed the floor and the
    -- picture's shadow through them).  Polished's ChrisBackpic and its
    -- sisters key their white transparent, which the 2D battle's white page
    -- hides; on the mod's clear capture every white pixel is a hole.  The
    -- capture draws it with the white enclosed by the outline put back.
    if back and self.showPlayerTrainer and rawget(self, "pic") ~= nil and self.playerBackImage
        and self:bgMode() == "voxel" then
      local own = self.playerBackImage
      self.playerBackImage = VoxelBattle.solidBack(Cutout, own, self.playerBackPath)
      local ok, err = pcall(drawPic, self, mon, back)
      self.playerBackImage = own
      if not ok then error(err, 0) end
      return
    end
    local staged = back and rawget(self, "pic") ~= nil and not self.showPlayerTrainer
      and self:bgMode() == "voxel" and backPic()
    if not staged then
      if back and rawget(self, "pic") ~= nil and not self.showPlayerTrainer and self:bgMode() == "voxel" then
        return VoxelBattle.drawFrontFrame(self, mon, back, drawPic)
      end
      return drawPic(self, mon, back)
    end
    local modPic, modScale = rawget(self, "pic"), rawget(self, "picScale")
    self.pic = function(s, m, isBack)
      if m ~= mon then return modPic(s, m, isBack) end
      local image, trueColor, path = classPic(s, m, true)
      return Cutout.image(image, path, trueColor), trueColor, path
    end
    -- A Black/White frame comes with its own scale for the front; the back
    -- picture keeps the battle's.
    if modScale then self.picScale = classScale end
    -- The mod mirrors the player's side so that a front faces the foe; a
    -- back picture already does, so it is mirrored first, about the box's
    -- middle (the mod's anchor).
    local G = love.graphics
    G.push()
    G.translate(2 * VoxelBattle.backAxis(BattleState), 0)
    G.scale(-1, 1)
    local ok, err = pcall(drawPic, self, mon, back)
    G.pop()
    self.pic, self.picScale = modPic, modScale
    if not ok then error(err, 0) end
  end)
  return true
end

-- Playtest (2026-11-16): the mod draws a battle with its wireframe ON
-- whatever the player's V-GRID row says (BattleScene sets
-- VoxelGrid.override = true for its own draw, on purpose).  The cart lets
-- the row decide: an override that only turns the grid on is ignored when
-- the row is OFF.  The row itself is never written to.
function VoxelBattle.installGrid(V)
  local ok, VoxelGrid = pcall(V.require, "VoxelGrid")
  if not (ok and type(VoxelGrid) == "table" and type(VoxelGrid.enabled) == "function") then return false end
  if VoxelGrid.cartFollowsRow then return false end
  VoxelGrid.cartFollowsRow = true
  local enabled = Patch.original(VoxelGrid, "enabled")
  Patch.wrap(VoxelGrid, "enabled", function(...)
    if VoxelGrid.override == true and type(VoxelGrid.setting) == "table" then
      local okRow, on = pcall(VoxelGrid.setting.get, VoxelGrid.setting)
      if okRow then return on and true or false end
    end
    return enabled(...)
  end)
  return true
end

-- Playtest (2026-11-16): battles staged on another level of the ground.
-- The mod looks for the nearest patch of open cells (BattleArena.search)
-- and stands both mons at the height of the player's cell.  Open is the walk
-- test, which every level of Polished's redrawn ground passes (a raised
-- cave floor and the floor below it, the terraces of Route 33), so a patch
-- could climb a step, with one mon in the air, or sit on a terrace above the
-- player's own ground.  The cart keeps the mod's arena when it is level and
-- at the player's height; otherwise it searches the same way, first for a
-- level patch at the player's height, then for any level patch, and when
-- there is none the mod's choice stands.

-- The height of a cell when its four tiles stand at one height (the mod's
-- groundAt, which reads the top-left tile, and the tile shapes of the
-- rest), else nil.
function VoxelBattle.cellHeight(V, map, cx, cy)
  local VS, T = V.require("VoxelScene"), V.require("TileShape")
  local ok, h = pcall(VS.groundAt, map, cx, cy)
  if not ok then return nil end
  h = h or 0
  local shapes = T.forMap(map)
  for dy = 0, 1 do
    for dx = 0, 1 do
      local tx, ty = cx * 2 + dx, cy * 2 + dy
      local s = T.at(map, shapes, map:tileAt(tx, ty), tx, ty)
      local th = (s and s.h and s.h > 0 and s.art ~= "stair") and s.h or 0
      -- the top-left tile may be lifted by an authored platform
      if not (dx == 0 and dy == 0) and th ~= h then return nil end
    end
  end
  return h
end

-- The height of an arena whose footprint is all at one height, else nil.
function VoxelBattle.level(map, arena, heightAt)
  local first
  for cy = arena.y, arena.y + arena.h - 1 do
    for cx = arena.x, arena.x + arena.w - 1 do
      local h = heightAt(map, cx, cy)
      if h == nil then return nil end
      if first == nil then first = h elseif h ~= first then return nil end
    end
  end
  return first
end

-- BattleArena.search with the level condition (and the height `want` when
-- given), the nearest to (fromX, fromY).  Two things more than the mod's
-- search: each shape is also tried a quarter turn round (the mod turns only
-- authored arenas; a path running east-west takes the arena lying down,
-- with the camera looking along it rather than across the trees beside
-- it), and with `clearOnly` only an arena the camera can see is taken.
VoxelBattle.TURNS = { 0, 90, 180, 270 }

function VoxelBattle.levelSearch(BA, heightAt, map, fromX, fromY, surfing, clearOnly, want)
  local w, h = map.widthCells, map.heightCells
  local open = {}
  for cy = 0, h - 1 do
    for cx = 0, w - 1 do open[cy * w + cx] = BA.openCell(map, cx, cy, surfing) end
  end
  local function fits(x, y, sw, sh)
    for cy = y, y + sh - 1 do
      for cx = x, x + sw - 1 do
        if not open[cy * w + cx] then return false end
      end
    end
    return true
  end
  local env = map.def and map.def.environment
  local turns = type(BA.extent) == "function" and VoxelBattle.TURNS or { 0 }
  for _, shape in ipairs(BA.SHAPES) do
    local best, bestD
    for _, turn in ipairs(turns) do
      local sw, sh = shape.w, shape.h
      if turn ~= 0 then sw, sh = BA.extent(shape, turn) end
      for y = 0, h - sh do
        for x = 0, w - sw do
          local mx, my = x + (sw - 1) / 2 - fromX, y + (sh - 1) / 2 - fromY
          local d = mx * mx + my * my
          if (not bestD or d < bestD) and fits(x, y, sw, sh) then
            local cand = BA.at(x, y, shape.id, turn ~= 0 and turn or nil)
            if env and env ~= "ROUTE" and env ~= "TOWN" then cand.cam = "wide" end
            local lv = VoxelBattle.level(map, cand, heightAt)
            if lv ~= nil and (want == nil or lv == want)
              and (not clearOnly or BA.clearance(map, cand)) then
              best, bestD = cand, d
            end
          end
        end
      end
    end
    if best then return best end
  end
  return nil
end

-- `heightAt(map, cx, cy)` is VoxelBattle.cellHeight unless a test gives one.
-- The order: the mod's arena when it is level at the player's height; a
-- clear one at the player's height; one at the player's height the camera
-- may see through something; the mod's when it is level; any level one.
function VoxelBattle.installArena(V, heightAt)
  local okA, BA = pcall(V.require, "BattleArena")
  if not (okA and type(BA) == "table" and type(BA.search) == "function"
    and type(BA.openCell) == "function" and type(BA.at) == "function"
    and type(BA.clearance) == "function" and type(BA.SHAPES) == "table") then
    return false
  end
  if BA.cartLevelArena then return false end
  BA.cartLevelArena = true
  heightAt = heightAt or function(map, cx, cy) return VoxelBattle.cellHeight(V, map, cx, cy) end
  local search = Patch.original(BA, "search")
  Patch.wrap(BA, "search", function(map, fromX, fromY, surfing, wantClear, ...)
    local found = search(map, fromX, fromY, surfing, wantClear, ...)
    local ok, better = pcall(function()
      local want = heightAt(map, math.floor(fromX + 0.5), math.floor(fromY + 0.5))
      local lv = found and VoxelBattle.level(map, found, heightAt)
      if found and lv ~= nil and (want == nil or lv == want) then return found end
      local function find(clearOnly, height)
        return VoxelBattle.levelSearch(BA, heightAt, map, fromX, fromY, surfing, clearOnly, height)
      end
      if want ~= nil then
        local pick = find(true, want) or (not wantClear and find(false, want))
        if pick then return pick end
      end
      if found and lv ~= nil then return found end
      return find(true) or (not wantClear and find(false)) or nil
    end)
    return (ok and better) or found
  end)
  return true
end

-- Playtest (2026-11-17): Espeon stood in a 3D battle with a white patch
-- between its body and its tail.  Gmarc's cutout (lib/BattleCutout.lua)
-- clears the white page only where it reaches the picture's border, which
-- keeps a trainer's white clothes; a gap the outline closes off (Espeon's
-- tail, a Persian's curled tail, Stantler's antlers) stays white paper.
-- Polished's pics draw those gaps in the same white as the white parts of
-- a body (Seel, Electrode, a Magikarp's fins), so no rule on the pixels
-- tells them apart: the gaps are listed by hand, from a look at every
-- enclosed white region of 30 px or more in every front and back pic
-- (2026-11-17), then (2026-11-18, Charizard's white between its belly, wing
-- and thigh) at every enclosed white region of 6 px or more whose edge is
-- mostly the outline, in each pic's own colours over a dark ground.  The
-- list keeps only the clear gaps (between a tail, an arm or a branch and
-- the body, inside a loop); white that may be a body part (a beak, a fin, a
-- blade, an eye) stays.  Each is { x, y }, a pixel of the gap in the pic's
-- first frame (40, 48 or 56 px square, its top left corner at 0, 0); the
-- cutout also clears the white connected to it.  Black/White sprites
-- (the mod's own, when they apply) have real transparency and skip this.
-- A gap a back pic opens to its cut bottom edge (under Moltres' neck,
-- between Magneton's magnets) is listed too: the import keeps every white
-- that touches that edge as body (src/polished/Pokemon.lua matteBack).
VoxelBattle.PIC_GAPS = {
  ["back/aerodactyl"] = { { 27, 47 } },
  ["back/ambipom"] = { { 17, 28 } },
  ["back/charmeleon"] = { { 24, 29 } },
  ["back/crobat"] = { { 27, 47 } },
  ["back/dodrio"] = { { 26, 25 } },
  ["back/glaceon"] = { { 35, 42 } },
  ["back/gligar"] = { { 27, 47 } },
  ["back/hitmontop"] = { { 33, 21 } },
  ["back/houndoom"] = { { 8, 43 } },
  ["back/jynx"] = { { 32, 46 } },
  ["back/kingler"] = { { 28, 23 }, { 24, 42 }, { 11, 45 } },
  ["back/ledian"] = { { 22, 47 } },
  ["back/magneton"] = { { 17, 46 } },
  ["back/meowth"] = { { 31, 40 } },
  ["back/meowth_alolan"] = { { 31, 40 } },
  ["back/mew"] = { { 31, 23 } },
  ["back/mewtwo"] = { { 15, 27 } },
  ["back/moltres"] = { { 26, 39 } },
  ["back/moltres_galarian"] = { { 24, 33 } },
  ["back/nidoking"] = { { 17, 46 } },
  ["back/oddish"] = { { 25, 45 } },
  ["back/paras"] = { { 36, 40 } },
  ["back/persian"] = { { 7, 28 } },
  ["back/persian_alolan"] = { { 7, 28 } },
  ["back/pichu"] = { { 14, 39 } },
  ["back/pichu_spiky_eared"] = { { 14, 39 } },
  ["back/scyther"] = { { 27, 47 } },
  ["back/sneasel"] = { { 14, 27 } },
  ["back/sneasel_hisuian"] = { { 12, 29 } },
  ["back/sneasler"] = { { 6, 14 } },
  ["back/sudowoodo"] = { { 33, 23 }, { 17, 46 } },
  ["back/sylveon"] = { { 30, 8 }, { 30, 14 } },
  ["back/tauros"] = { { 39, 27 } },
  ["back/tyrogue"] = { { 27, 35 } },
  ["back/victreebel"] = { { 8, 12 } },
  ["back/wooper"] = { { 10, 31 } },
  ["back/wynaut"] = { { 33, 38 } },
  ["front/aipom"] = { { 8, 18 } },
  ["front/ambipom"] = { { 33, 34 }, { 13, 33 } },
  ["front/articuno"] = { { 29, 10 }, { 40, 27 } },
  ["front/articuno_galarian"] = { { 41, 37 } },
  ["front/azurill"] = { { 30, 37 } },
  ["front/charizard"] = { { 34, 29 }, { 50, 45 } },
  ["front/charmeleon"] = { { 34, 19 } },
  ["front/doduo"] = { { 27, 27 } },
  ["front/dragonite"] = { { 17, 33 } },
  ["front/electabuzz"] = { { 38, 29 } },
  ["front/espeon"] = { { 25, 23 } },
  ["front/gligar"] = { { 19, 30 } },
  ["front/machamp"] = { { 16, 31 } },
  ["front/mankey"] = { { 29, 8 } },
  ["front/marill"] = { { 28, 30 } },
  ["front/meowth"] = { { 27, 25 } },
  ["front/mewtwo"] = { { 17, 25 }, { 16, 36 }, { 30, 16 }, { 18, 32 }, { 31, 30 }, { 32, 32 } },
  ["front/mr__rime"] = { { 38, 29 } },
  ["front/pikachu"] = { { 28, 19 } },
  ["front/pikachu_yellow"] = { { 28, 29 } },
  ["front/pikachu_fly"] = { { 33, 30 } },
  ["front/pikachu_red"] = { { 36, 30 }, { 27, 33 } },
  ["front/pikachu_spark"] = { { 38, 28 } },
  -- Surfing Pikachu: the gap above its head and the one between its hand
  -- and its belly, over the board's tip (playtest 2026-11-25: a white
  -- square by the board).  {37, 35} is white in all five frames.
  ["front/pikachu_surf"] = { { 34, 21 }, { 37, 35 } },
  ["front/primeape"] = { { 13, 14 } },
  ["front/rattata_alolan"] = { { 25, 19 } },
  ["front/smeargle"] = { { 16, 45 } },
  ["front/sneasel"] = { { 40, 41 } },
  ["front/sneasler"] = { { 34, 18 } },
  ["front/squirtle"] = { { 23, 25 } },
  ["front/stantler"] = { { 1, 13 }, { 6, 10 }, { 23, 23 } },
  ["front/sudowoodo"] = { { 16, 15 }, { 32, 19 } },
  ["front/suicune"] = { { 27, 31 } },
  ["front/sylveon"] = { { 29, 7 }, { 19, 32 } },
  ["front/victreebel"] = { { 22, 9 } },
  ["front/wynaut"] = { { 29, 36 } },
  -- Clair's trainer pic (playtest 2026-11-27, after PIC_TINT): the white
  -- band over her shoulders, on her cape, read as a piece of page; cleared
  -- at gpicart's choice (the floor shows through it).
  ["trainers/clair"] = { { 27, 17 }, { 27, 20 }, { 32, 21 } },
  -- Will's trainer pic (playtest 2026-11-30): the trail his Poke Ball
  -- draws, a thin light line, closes a ring over his shoulder with his
  -- head; the page inside it stayed as a white disc behind him.  An audit
  -- of every trainer pic for white closed off by such a thin line (not by
  -- the outline of the body or the clothes) found one more: Yellow's,
  -- between her cape and the line that runs from her hat to the ball.
  ["trainers/will"] = { { 9, 12 } },
  -- { 21, 24 }: the page between her rod and her arm (playtest 2026-12-03).
  ["trainers/yellow"] = { { 44, 33 }, { 21, 24 } },
  -- Bruno's pic (playtest 2026-11-30): the page between his arms and his
  -- body showed as two white patches.  A second audit of every trainer pic,
  -- for enclosed white of 12 px or more whose edge is at least 80% the
  -- outline, looked at each one in its own colours: these are the gaps
  -- between an arm, a leg, a net, a cane, a guitar or a board and the body.
  -- Kept: white clothes (aprons, gis, coats' linings, skirts, belts, hats),
  -- and the doubtful ones (Archer's wrist, Misty, the Soldier's pack, the
  -- female Teacher, Piers).  gpicart's review added Mira's left pigtail, the
  -- Engineer's saluting arm, the Nurse's hair loops on both sides, Rei's
  -- gaps by her fan and Cubone's eye socket.
  ["trainers/agatha"] = { { 25, 26 } },
  ["trainers/bird_keeper"] = { { 34, 36 } },
  ["trainers/bruno"] = { { 17, 32 }, { 37, 32 } },
  ["trainers/bug_catcher"] = { { 32, 25 } },
  ["trainers/bugsy"] = { { 24, 17 } },
  ["trainers/cooltrainerf"] = { { 23, 37 } },
  ["trainers/couple"] = { { 36, 18 } },
  ["trainers/cowgirl"] = { { 16, 35 } },
  ["trainers/cynthia"] = { { 35, 25 } },
  ["trainers/cubone_armor"] = { { 27, 24 } },
  ["trainers/engineer"] = { { 35, 25 }, { 20, 12 }, { 17, 14 }, { 12, 15 } },
  ["trainers/factoryhead"] = { { 32, 21 } },
  ["trainers/falkner"] = { { 33, 29 } },
  ["trainers/guitaristf"] = { { 36, 20 }, { 14, 22 }, { 24, 23 } },
  ["trainers/guitaristm"] = { { 26, 40 } },
  ["trainers/medium"] = { { 13, 5 }, { 17, 26 } },
  ["trainers/mira"] = { { 38, 13 }, { 20, 11 }, { 18, 9 }, { 23, 14 } },
  ["trainers/nurse"] = { { 35, 16 }, { 23, 13 }, { 22, 17 } },
  ["trainers/pi"] = { { 22, 25 } },
  ["trainers/proton"] = { { 34, 10 } },
  ["trainers/pryce"] = { { 31, 24 } },
  ["trainers/rei"] = { { 20, 23 }, { 18, 29 } },
  ["trainers/scientist"] = { { 38, 22 } },
  ["trainers/skier"] = { { 33, 29 } },
  ["trainers/swimmerm"] = { { 37, 11 } },
  ["trainers/teacher_m"] = { { 14, 25 } },
  ["trainers/victor"] = { { 31, 38 } },
}

-- "front/espeon" from a pic's path, or nil.
function VoxelBattle.picKey(path)
  if type(path) ~= "string" then return nil end
  local side, name = path:match("([^/\\]+)[/\\]([^/\\]+)%.png$")
  return side and (side .. "/" .. name) or nil
end

-- The seeds of `key` in a picture `w` x `h`.  A pic's animation sheet
-- ("anim/<pic>", docs/dev/classic-pic-loop-plan.md, PR 3) is a column of
-- whole pictures `w` square, base first: each frame gets the front pic's
-- seeds, placed in that frame (a seed that lands on the body in a frame is
-- skipped by addGaps, which floods paper only), and the seeds
-- PIC_GAPS_FRAMES lists for that frame alone.
function VoxelBattle.seedsFor(key, w, h)
  if not key then return nil end
  local name = key:match("^anim/(.+)$")
  if not name then return VoxelBattle.PIC_GAPS[key] end
  local front = VoxelBattle.PIC_GAPS["front/" .. name]
  local extra = VoxelBattle.PIC_GAPS_FRAMES["front/" .. name]
  if not (front or extra) or w <= 0 then return nil end
  local out = {}
  for frame = 0, math.floor(h / w) - 1 do
    for _, seed in ipairs(front or {}) do out[#out + 1] = { seed[1], seed[2] + frame * w } end
    for _, seed in ipairs(extra and extra[frame] or {}) do out[#out + 1] = { seed[1], seed[2] + frame * w } end
  end
  return out
end

-- Seeds for one frame of a pic's animation (frame 1 is the first after the
-- base picture), where the gap moved off the first frame's seed: { x, y }
-- inside that frame, as PIC_GAPS.  From the PR 3 measurement (2026-11-20):
-- of the 36 seeded front pics, 19 have frames where a seed lands on the
-- body; in 8 of those frames the gap closes.  The other 31 were looked at
-- one by one in the pic's own frames: 19 are the same gap moved and get a
-- seed here; 12 are white of the body and stay (Mr. Rime's glove and shoe,
-- Smeargle's tail stripe, Stantler's antlers, a 3-pixel speck on Dragonite,
-- Spark Pikachu's mouth, and the 3- to 6-pixel pieces beside a kept seed).
VoxelBattle.PIC_GAPS_FRAMES = {
  ["front/ambipom"] = { [4] = { { 14, 33 } } },
  ["front/articuno"] = { [3] = { { 28, 15 }, { 30, 13 }, { 25, 13 } } },
  ["front/azurill"] = { [1] = { { 33, 37 }, { 33, 34 } } },
  ["front/espeon"] = { [3] = { { 26, 25 } }, [4] = { { 26, 25 } }, [5] = { { 27, 21 } } },
  ["front/meowth"] = { [2] = { { 27, 26 } }, [3] = { { 27, 26 } } },
  ["front/pikachu_fly"] = { [3] = { { 34, 31 } }, [4] = { { 34, 31 } } },
  ["front/pikachu_red"] = { [1] = { { 27, 34 } }, [2] = { { 36, 31 }, { 30, 36 } } },
  -- 2026-12-03: the gap between the tail and the body, smaller where the
  -- tail swings up (the sheet was first cut then, see ownSheet).
  ["front/pikachu_spark"] = { [1] = { { 36, 37 } }, [2] = { { 36, 37 } } },
  ["front/pikachu_surf"] = { [2] = { { 34, 23 } }, [3] = { { 34, 23 } } },
  ["front/rattata_alolan"] = { [1] = { { 26, 20 } } },
}

-- Adds the listed gaps of `key` to the cutout's mask: the white (or
-- already clear) pixels connected to each seed.
function VoxelBattle.addGaps(mask, w, h, pixel, key)
  local seeds = VoxelBattle.seedsFor(key, w, h)
  if not seeds then return mask end
  local function paper(x, y)
    local r, g, b, a = pixel(x, y)
    return a == 0 or (r > .83 and g > .83 and b > .83)
  end
  for _, seed in ipairs(seeds) do
    local sx, sy = seed[1], seed[2]
    if sx < w and sy < h and paper(sx, sy) and not mask[sy * w + sx] then
      local queue, head = { sy * w + sx }, 1
      mask[sy * w + sx] = true
      while head <= #queue do
        local key0 = queue[head]; head = head + 1
        local x, y = key0 % w, math.floor(key0 / w)
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local nx, ny = x + d[1], y + d[2]
          local k = ny * w + nx
          if nx >= 0 and ny >= 0 and nx < w and ny < h and not mask[k] and paper(nx, ny) then
            mask[k] = true
            queue[#queue + 1] = k
          end
        end
      end
    end
  end
  return mask
end

-- Playtest (2026-11-27): Clair's pic in a 3D battle read as if bits of its
-- white page were left on her.  They are not gaps: her eyes, hair clips,
-- collar, cape shine, glove and the shine on her legs are drawn in the
-- page's white (shade 0), which the 2D battle's white ground hides and the
-- 3D floor shows as paper.  The pics listed here draw shade 0 in the given
-- colour (0..255) in 3D: the cutout has cleared the page around them, so
-- only the white it keeps changes.  The pics are drawn through the GBC
-- palette shader, which reads a pixel's shade from its red channel, so the
-- colour goes in the palette, not in the pixels.  Kept to the pics asked
-- for: most trainers' enclosed white is white clothes (Archer's suit, an
-- apron) that must stay white.
VoxelBattle.PIC_TINT = {
  ["trainers/clair"] = { 222, 214, 196 },
  -- Cowgirl (playtest 2026-11-30): the white shines on her face, arms and
  -- legs read as holes in her skin on the 3D field; light skin, gpicart's
  -- pick (her shirt's white goes with it).
  ["trainers/cowgirl"] = { 248, 216, 176 },
}

-- `colors` (a pic's four palette entries) with shade 0 as `tint`: a copy.
function VoxelBattle.tintColors(colors, tint)
  if type(colors) ~= "table" or not tint then return colors end
  local out = {}
  for i, c in ipairs(colors) do out[i] = c end
  out[1] = { tint[1], tint[2], tint[3] }
  return out
end

-- The 3D cutouts of PIC_TINT pics, and their tint.  The mod hands the
-- cutout to the battle screen as enemyTrainerImage only while it draws the
-- 3D card, so the 2D screen's own pic (on its white ground) never matches.
local tintedCutouts = setmetatable({}, { __mode = "k" })

-- The battle screen's trainer colours: a tinted cutout's shade 0 repainted.
function VoxelBattle.installTint(BattleState)
  if type(BattleState) ~= "table" or type(BattleState.cachedTrainerColors) ~= "function" then
    return false
  end
  local colorsOf = Patch.original(BattleState, "cachedTrainerColors")
  Patch.wrap(BattleState, "cachedTrainerColors", function(self, row, ...)
    local colors = colorsOf(self, row, ...)
    local tint = self and self.enemyTrainerImage and tintedCutouts[self.enemyTrainerImage]
    if tint and row ~= nil and row == self.enemyTrainerClass then
      return VoxelBattle.tintColors(colors, tint)
    end
    return colors
  end)
  return true
end

-- Playtest (2026-12-03): Yellow's Pikachu showed its white gaps (between
-- the tail and the body) in the frames of its loop, though its still pic
-- was cut.  A form's animation sheet is the cart's own (Forms answers the
-- `pokemon.sprite` hook with the form's sheet), and the engine reads any
-- answer to that hook as a replaced sheet (BattleState:animSheetPath), which
-- the mod's cutout leaves whole, as it does a true-colour picture.  The
-- cart's sheets are palette pics like the species' own, so they are cut.
-- True when `path` is one of the cart's generated animation sheets.
function VoxelBattle.ownSheet(path)
  if type(path) ~= "string" then return false end
  local p = path:gsub("\\", "/")
  return p:find("mod_cache/gleaming_crystal/", 1, true) ~= nil
    and p:find("/assets/generated/battle/anim/[^/]+%.png$") ~= nil
end

-- Wraps the mod's BattleCutout: image() notes the pic's key, background()
-- adds that pic's gaps to the border's paper; a PIC_TINT pic's cutout is
-- noted for installTint; the cart's own sheets are cut (ownSheet).
function VoxelBattle.installCutout(V)
  local ok, Cutout = pcall(V.require, "BattleCutout")
  if not (ok and type(Cutout) == "table" and type(Cutout.image) == "function"
      and type(Cutout.background) == "function") then return false end
  if Cutout.cartGaps then return true end
  Cutout.cartGaps = true
  local image, background = Cutout.image, Cutout.background
  local current
  Cutout.image = function(original, path, trueColor)
    if trueColor and VoxelBattle.ownSheet(path) then trueColor = false end
    current = VoxelBattle.picKey(path)
    local tint = current and VoxelBattle.PIC_TINT[current]
    local okImage, result = pcall(image, original, path, trueColor)
    current = nil
    if not okImage then error(result, 0) end
    if tint and result and result ~= original and not trueColor then tintedCutouts[result] = tint end
    return result
  end
  Cutout.background = function(w, h, pixel)
    return VoxelBattle.addGaps(background(w, h, pixel), w, h, pixel, current)
  end
  return true
end

-- Playtest (2026-11-17): Thunder Wave's bolts, Dizzy Punch's hit and
-- Growl's waves over the player's Pokemon were drawn behind its card.  The
-- mod stands the move effects on one billboard at the arena's midpoint
-- (BattleScene.fxCard), depth-tested like everything else, so the card of
-- whichever Pokemon stands nearer the camera than that midpoint covers the
-- effects aimed at it.  The cart pulls that billboard toward the eye
-- (Voxel3D.draw's camera-ward pull, which moves each vertex along its own
-- ray, so nothing moves on the screen) by how much nearer the nearer
-- Pokemon is, plus half a card: the effects then sit in front of both
-- cards and still behind a tree or a ledge between the camera and the
-- arena.
VoxelBattle.FX_MARGIN = 8
-- The effects billboard without the sun's cast shadows (see installFx).
VoxelBattle.FX_UNSHADED = true

local function distance(eye, x, y, z)
  local dx, dy, dz = x - eye[1], y - eye[2], z - eye[3]
  return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Playtest (2026-11-18): Tri Attack's fire and ice over a Pokemon went
-- behind it, or under the ground, with the camera raised (the battle
-- camera's pitch, up to 45 degrees over the rig's seat).  Both cards and
-- the billboard stand upright, so along any ray the gap between the
-- billboard and the nearer card grows with the ray's slope: the distance
-- measured at the cards' middle (the first fix) is enough for the low seat
-- and too short for a raised one.  The pull is now taken along the
-- steepest ray onto the nearer card, the one to its feet: there the ray
-- runs `t` to the card and t * dMid / dNear to the billboard (dMid, dNear:
-- how far the two upright planes stand from the eye), so pulling by
-- t * (dMid / dNear - 1) puts the billboard in front of every point of
-- that card, and of the ground under it, for every ray above the feet.
-- The planes are taken square to the eye's bearing on the midpoint, as the
-- mod yaws them; the margin covers the few degrees a card is off that.

-- The pull for the effects billboard: `base` (the mod's own), plus the gap
-- above along the ray to the nearer cell's feet, plus FX_MARGIN.
-- `arena.player`/`arena.enemy` are {x, z}; `groundY` the ground's height.
-- (`height` is no longer used; kept for callers.)
function VoxelBattle.fxPull(eye, arena, groundY, base, _height)
  base = base or 0
  if type(eye) ~= "table" or not (arena and arena.player and arena.enemy) then return base end
  local P, E = arena.player, arena.enemy
  local mx, mz = (P[1] + E[1]) / 2, (P[2] + E[2]) / 2
  local nx, nz = eye[1] - mx, eye[3] - mz
  local dMid = math.sqrt(nx * nx + nz * nz)
  if dMid < 1e-6 then return base + VoxelBattle.FX_MARGIN end
  nx, nz = nx / dMid, nz / dMid
  -- How far an upright plane through a cell, square to that bearing,
  -- stands from the eye.
  local function plane(c) return (eye[1] - c[1]) * nx + (eye[3] - c[2]) * nz end
  local near = plane(P) <= plane(E) and P or E
  local dNear = plane(near)
  local extra = 0
  if dNear > 1e-6 and dMid > dNear then
    extra = distance(eye, near[1], groundY or 0, near[2]) * (dMid / dNear - 1)
  end
  return base + extra + VoxelBattle.FX_MARGIN
end

-- Wraps the mod's BattleScene.fxCard (notes the billboard's matrix and its
-- pull) and Voxel3D.draw (the draw of that matrix gets the pull).
function VoxelBattle.installFx(V)
  local okS, Scene = pcall(V.require, "BattleScene")
  local okV, Voxel3D = pcall(V.require, "Voxel3D")
  if not (okS and okV and type(Scene) == "table" and type(Voxel3D) == "table"
      and type(Scene.fxCard) == "function" and type(Voxel3D.draw) == "function") then
    return false
  end
  if Scene.cartFxPull then return false end
  Scene.cartFxPull = true
  local okB, Billboard = pcall(V.require, "BattleBillboard")
  local height = okB and type(Billboard) == "table" and tonumber(Billboard.FULL_W) and Billboard.FULL_W / 2 or 8
  local fxCard, draw = Scene.fxCard, Voxel3D.draw
  Scene.fxCard = function(arena, groundY, anchors, ...)
    local model = fxCard(arena, groundY, anchors, ...)
    VoxelBattle.fxModel = model
    local ok, pull = pcall(VoxelBattle.fxPull, Voxel3D.eye, arena, groundY, 0, height)
    VoxelBattle.fxExtra = ok and pull or nil
    return model
  end
  -- Playtest (2026-11-18): Tri Attack's flames over the player's Pokemon
  -- came out dark, as if behind it.  The billboard took the sun's shadows
  -- like the ground does, and the player's card casts its shadow across the
  -- midpoint the billboard stands on.  Move effects are light, drawn over
  -- the screen on the Game Boy: the billboard is drawn through the mod's
  -- Voxel3D.drawAmbient (no cast shadows; the hour's light still applies),
  -- which calls back into this wrap with the pull it dropped.
  local ambient = nil
  Voxel3D.draw = function(mesh, texture, model, pull, ...)
    if model ~= nil and model == VoxelBattle.fxModel and VoxelBattle.fxExtra then
      if not ambient and VoxelBattle.FX_UNSHADED and type(Voxel3D.drawAmbient) == "function" then
        ambient = { pull = pull or 0 }
        local ok, err = pcall(Voxel3D.drawAmbient, mesh, texture, model)
        local done = ambient.done
        ambient = nil
        if not ok then error(err, 0) end
        if done then return end
      end
      pull = (ambient and ambient.pull or pull or 0) + VoxelBattle.fxExtra
      if ambient then ambient.done = true end
      VoxelBattle.fxPulls = (VoxelBattle.fxPulls or 0) + 1
    end
    return draw(mesh, texture, model, pull, ...)
  end
  return true
end

-- Playtest (2026-11-18): with Gen 5 sprites on, some Pokemon on the map
-- were blocky, with broken lines.  The mod draws each side on a 160x144
-- canvas, the GB screen, and fits a Black/White frame in the 56-pixel box
-- (BattleSprites.withFrame: scale min(1, 56 / w, 56 / h)), nearest
-- filtered: a 96-pixel frame loses about two pixels in five before the
-- card is stood up and enlarged.  Frames that fit the box were drawn one to
-- one, hence the "sometimes".  For a frame bigger than the box the cart
-- hands the mod a canvas as many times bigger as the frame is bigger than
-- the box, with the GB coordinates scaled to it: every pixel of the frame
-- is one pixel of the canvas.  The card's size comes from the GB frame
-- (BattleScene.monMatrix), not from the canvas, so the Pokemon stands where
-- and as big as before.
VoxelBattle.PIC_BOX = 56
VoxelBattle.GB_W, VoxelBattle.GB_H = 160, 144
-- Off only for a driver's before/after shots (cart/tests/drivers/voxelsprites.lua).
VoxelBattle.SHARP = true
-- The canvas each side was last drawn on, "WxH", or nil on the mod's own.
VoxelBattle.sharpLast = {}

-- Playtest (2026-12-07): with BLACK/WHITE sprites Lugia stood tiny next to
-- a Vaporeon.  The mod fits every frame in the 56-pixel box by its longer
-- side, and a Black/White frame is as wide as its whole animation sweeps:
-- Lugia's is 153x92 (the wings), so it kept 37 % of its size, Ho-Oh 52 %,
-- Gyarados 54 %, Steelix 60 %, while Vaporeon's 50x58 kept 97 %.  The
-- battle camera (the mod's BattleCam) is solved for pictures 56 pixels
-- tall, so a taller one runs off the top of the screen: the cart fits a
-- frame by its height alone, TRUE_HEIGHT, and lets it be as wide as it is.
-- A frame that wide does not fit around the foe's classic anchor (36
-- pixels from the right edge of the GB screen), so the side is drawn moved
-- on its canvas until its feet are at TRUE_ANCHOR, and the card is told
-- the new anchor: it stands on the same cell, at the same pixel size.
-- Off only for a driver's before/after shots (cart/tests/drivers/voxelbwsize.lua).
VoxelBattle.TRUE_SIZE = true
-- The tallest a Black/White frame stands, in GB pixels; nil draws every
-- frame at its own size (Lugia 92 tall: its wings leave the screen).
VoxelBattle.TRUE_HEIGHT = 56
-- Where a Black/White frame's feet go on the side's 160x144 canvas: 80 to
-- either side and 112 above, room for the widest (Lugia, 153) and the
-- tallest (Moltres, 104) frames at their own size.
VoxelBattle.TRUE_ANCHOR = { 80, 112 }
-- The mod's anchors (GoldBattle.sideTexture): the column the pic is centred
-- on and the row its feet are on.
VoxelBattle.ANCHORS = { enemy = { 124, 56 }, player = { 40, 96 } }
-- side -> { ax, ay } for the side drawn last this frame, or nil.
VoxelBattle.trueAnchor = {}

-- The scale a `fw` x `fh` Black/White frame is drawn at.
function VoxelBattle.frameScale(fw, fh)
  if VoxelBattle.TRUE_SIZE then
    if VoxelBattle.TRUE_HEIGHT then return math.min(1, VoxelBattle.TRUE_HEIGHT / fh) end
    return 1
  end
  return math.min(1, VoxelBattle.PIC_BOX / fw, VoxelBattle.PIC_BOX / fh)
end

-- The canvas for a `fw` x `fh` frame and the scale from GB pixels to it,
-- or nil when the frame is drawn at its size or smaller (the mod's own
-- canvas is right).
function VoxelBattle.sharpSize(fw, fh)
  if type(fw) ~= "number" or type(fh) ~= "number" or fw < 1 or fh < 1 then return nil end
  local k = VoxelBattle.frameScale(fw, fh)
  if k >= 1 then return nil end
  local cw = math.ceil(VoxelBattle.GB_W / k - 1e-6)
  local ch = math.ceil(VoxelBattle.GB_H / k - 1e-6)
  return cw, ch, cw / VoxelBattle.GB_W, ch / VoxelBattle.GB_H
end

-- How far `side` is moved on its canvas for a Black/White frame, in GB
-- pixels: its classic anchor onto TRUE_ANCHOR.
function VoxelBattle.trueShift(side)
  local from = VoxelBattle.ANCHORS[side]
  if not from then return 0, 0 end
  return VoxelBattle.TRUE_ANCHOR[1] - from[1], VoxelBattle.TRUE_ANCHOR[2] - from[2]
end

-- Runs `draw` (the mod's capture of one side) on `canvas` instead of the
-- mod's GB-sized one: the first GB-sized canvas it binds is swapped for
-- `canvas` (kept when `canvas` is nil), and the origin it then resets to
-- is scaled by sx, sy and moved by dx, dy GB pixels.  Gives back `canvas`
-- when the swap happened, the mod's own result otherwise.
function VoxelBattle.drawSharp(G, canvas, sx, sy, draw, dx, dy)
  local setCanvas, origin = G.setCanvas, G.origin
  local bound = false
  local function restore() G.setCanvas, G.origin = setCanvas, origin end
  G.setCanvas = function(c, ...)
    if not bound and (type(c) == "userdata" or type(c) == "table") and c.getWidth
        and c:getWidth() == VoxelBattle.GB_W and c:getHeight() == VoxelBattle.GB_H then
      bound = true
      if canvas then return setCanvas(canvas) end
    end
    return setCanvas(c, ...)
  end
  G.origin = function(...)
    origin(...)
    if bound then
      restore()
      if sx ~= 1 or sy ~= 1 then G.scale(sx, sy) end
      if (dx or 0) ~= 0 or (dy or 0) ~= 0 then G.translate(dx or 0, dy or 0) end
    end
  end
  local ok, result = pcall(draw)
  restore()
  if not ok then error(result, 0) end
  if bound and canvas then return canvas end
  return result
end

-- `backPic()` says whether 3D BACK PIC is on: then the player's side shows
-- Polished's back picture, GB art the mod's canvas already fits.
function VoxelBattle.installSharpFrames(V, backPic)
  local ok, Sprites = pcall(V.require, "BattleSprites")
  if not (ok and type(Sprites) == "table" and type(Sprites.frame) == "function"
      and type(Sprites.withFrame) == "function") then return false end
  if Sprites.cartSharp then return false end
  Sprites.cartSharp = true
  local frame, withFrame = Sprites.frame, Sprites.withFrame
  local last
  Sprites.frame = function(...)
    local f = frame(...)
    last = f
    return f
  end
  local canvases = setmetatable({}, { __mode = "k" })
  Sprites.withFrame = function(state, side, draw)
    last = nil
    VoxelBattle.trueAnchor[side] = nil
    return withFrame(state, side, function()
      local f = last
      last = nil
      VoxelBattle.sharpLast[side] = nil
      local G = love and love.graphics
      if type(f) ~= "table" or not G or (side == "player" and backPic and backPic()) then
        return draw()
      end
      -- The mod has just put its own fit-the-box scale on the frame's mon.
      local k = VoxelBattle.frameScale(f.width, f.height)
      local modScale = state.picScale
      local mon = state.activeMon and state:activeMon(side)
      if VoxelBattle.TRUE_SIZE and type(modScale) == "function" and mon then
        state.picScale = function(self, path, m, back)
          if m == mon then return k end
          return modScale(self, path, m, back)
        end
      end
      local dx, dy = 0, 0
      if VoxelBattle.TRUE_SIZE then dx, dy = VoxelBattle.trueShift(side) end
      local cw, ch, sx, sy
      if VoxelBattle.SHARP and G.newCanvas then cw, ch, sx, sy = VoxelBattle.sharpSize(f.width, f.height) end
      local canvas
      if cw then
        local own = canvases[state] or {}
        canvases[state] = own
        canvas = own[side]
        if not canvas or canvas:getWidth() ~= cw or canvas:getHeight() ~= ch then
          if canvas then canvas:release() end
          local made, c = pcall(G.newCanvas, cw, ch, { dpiscale = 1 })
          if made and c then
            c:setFilter("nearest", "nearest")
            canvas = c
            own[side] = c
          else
            canvas, own[side] = nil, nil
          end
        end
      end
      if not canvas then sx, sy = 1, 1 end
      local okDraw, out
      if canvas or dx ~= 0 or dy ~= 0 then
        okDraw, out = pcall(VoxelBattle.drawSharp, G, canvas, sx, sy, draw, dx, dy)
      else
        okDraw, out = pcall(draw)
      end
      state.picScale = modScale
      if not okDraw then error(out, 0) end
      if canvas and out == canvas then VoxelBattle.sharpLast[side] = cw .. "x" .. ch end
      if dx ~= 0 or dy ~= 0 then
        local a = VoxelBattle.ANCHORS[side]
        VoxelBattle.trueAnchor[side] = { a[1] + dx, a[2] + dy }
      end
      return out
    end)
  end
  return true
end

-- The card a side stands on follows the anchor its texture reports
-- (BattleScene's monMatrix): a side drawn moved for a Black/White frame
-- reports where its feet went.
function VoxelBattle.installTrueSize(V)
  local ok, Scene = pcall(V.require, "BattleScene")
  if not (ok and type(Scene) == "table" and type(Scene.render) == "function") then return false end
  if Scene.cartTrueSize then return false end
  Scene.cartTrueSize = true
  local render = Scene.render
  Scene.render = function(state, arena, textures, ...)
    if type(textures) == "table" then
      for side, at in pairs(VoxelBattle.trueAnchor) do
        local tex = textures[side]
        if type(tex) == "table" and tex.canvas and not tex.trainer then
          tex.ax, tex.ay = at[1], at[2]
        end
      end
    end
    return render(state, arena, textures, ...)
  end
  return true
end

function VoxelBattle.install(V, exports, Options, Forms, Log)
  local BattleState = require("src.ui.gen2.BattleState")
  local backPic = function()
    return Options.current and Options.current("voxelBackPic") == true
  end
  VoxelBattle.installBackPic(BattleState, V, backPic)
  -- PIC LOOP: the player's side loops too where it shows a front pic.
  local okLoop, PicLoop = pcall(require, (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]")
    or "cart/runtime"):gsub("^%./", ""):gsub("[/\\]", ".") .. ".battle.PicLoop")
  if okLoop and PicLoop then
    PicLoop.state.sides = function(self)
      local staged = self and self.bgMode and self:bgMode() == "voxel"
      return { enemy = true, player = (staged and not backPic()) and true or false }
    end
  end
  VoxelBattle.installSharpFrames(V, backPic)
  VoxelBattle.installTrueSize(V)
  VoxelBattle.installHud(BattleState)
  VoxelBattle.Cards.installVoxel(V, Options, Log)
  VoxelBattle.installGrid(V)
  VoxelBattle.installArena(V)
  VoxelBattle.installCutout(V)
  VoxelBattle.installTint(BattleState)
  VoxelBattle.installFx(V)
  -- Shakes, flashes, the pink tint and the waves on the whole 3D picture
  -- (docs/dev/voxel-screen-effects-plan.md).
  local top = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".")
  local okFx, errFx = pcall(function()
    local Play = require(top .. ".battle.anims.Play")
    require(top .. ".compat.VoxelScreenFx").install(V, function()
      return not (Options.current and Options.current("fieldFx") == false)
    end, Play.wholeBgTint, Log)
  end)
  if not okFx and Log then Log.say("voxel: full-screen move effects off (%s)", tostring(errFx)) end
  -- Surf's water under its crest, in 3D only (compat/VoxelSurfWater.lua).
  local okSurf, errSurf = pcall(function() require(top .. ".compat.VoxelSurfWater").install(V, Log) end)
  if not okSurf and Log then Log.say("voxel: Surf's water off (%s)", tostring(errSurf)) end
  require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelFruit").install(V)
  require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelStairs").install(V)
  -- Dense tall grass as clumps with ragged tips, not slabs (compat/VoxelGrass.lua).
  require(top .. ".compat.VoxelGrass").install(V)
  -- Ice Path's ladders up, free-standing (compat/VoxelIceLadders.lua).
  require(top .. ".compat.VoxelIceLadders").install(V)
  -- The mountain floors at their own heights (docs/dev/mountain-levels-plan.md).
  require(top .. ".compat.VoxelLevels").install(V, Log)
  -- Mountain rock you walk on stays flat; only the rest rises
  -- (compat/VoxelWalkRock.lua).
  require(top .. ".compat.VoxelWalkRock").install(V)
  -- The League rooms' arenas, landings and doors (compat/VoxelRooms.lua).
  require(top .. ".compat.VoxelRooms").install(V)
  -- The Bell Tower's roof falling away from its walkway (compat/VoxelTinRoof.lua).
  require(top .. ".compat.VoxelTinRoof").install(V)
  -- The towers' stairs down as a flight into a stairwell (compat/VoxelTowerStairs.lua).
  require(top .. ".compat.VoxelTowerStairs").install(V)
  -- A tree at a cliff's foot stands on the ground's floor, not the rock's
  -- (compat/VoxelTreeGround.lua).
  require(top .. ".compat.VoxelTreeGround").install(V)
  require(top .. ".compat.VoxelWoodsLod").install(V)
  -- The view from Snowtop's summit, sunk below its edge (compat/VoxelVista.lua).
  require(top .. ".compat.VoxelVista").install(V)
  -- A building drawn over two maps: its roof flat under the whole house
  -- (compat/VoxelSplit.lua).
  require(top .. ".compat.VoxelSplit").install(V, function()
    return require(top .. ".compat.VoxelShapes").houses()
  end)
  -- The sea past a map's edge at the level of the sea inside
  -- (compat/VoxelEdges.lua).
  require(top .. ".compat.VoxelEdges").installSea(V, require("src.world.gen2.Permissions").isWater)
  -- Clouds in the 3D sky and in the water (compat/VoxelClouds.lua).
  require(top .. ".compat.VoxelClouds").install(V, Options, Log)
  -- Mt. Silver's summit in the open air: sky, sea of clouds, snow
  -- (compat/VoxelSummit.lua).
  require(top .. ".compat.VoxelSummit").install(V, Options, Log)
  require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelHeal").install(V)
  require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelDecor").install(V)
  require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelCutTree").install(V)
  -- The house's decorating cursor in perspective (compat/VoxelDecorCursor.lua).
  require(top .. ".compat.VoxelDecorCursor").install(V)
  require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelFly").install(V)
  require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelSeats").install(V)
  -- Windows and pictures on the walls' front only, not again on their top
  -- (compat/VoxelWallTops.lua).
  require(top .. ".compat.VoxelWallTops").install(V)
  -- Hidden people stay hidden in 3D (compat/VoxelHidden.lua).
  require(top .. ".compat.VoxelHidden").install(V)
  -- The doors cut into a wall at floor level (compat/VoxelDoors.lua).
  require(top .. ".compat.VoxelDoors").install(V)
  -- Far maps the connections place on top of this one stay out of the 3D
  -- scene (compat/VoxelNeighbors.lua).
  require(top .. ".compat.VoxelNeighbors").install(V)
  -- A wall-top tile painted as a shadow on a floor you walk on lies flat
  -- (compat/VoxelWalkFlat.lua).
  require(top .. ".compat.VoxelWalkFlat").install(V)
  require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelAtlas").install(V)
  local sprites = type(exports.registerBattleSpriteProvider) == "function"
    and VoxelBattle.installSprites(V, exports.registerBattleSpriteProvider, Forms.of)
  if Log then
    Log.say("voxel: battles on the map (3D BACK PIC; Black/White by national number %s)", sprites and "on" or "off")
  end
end

return VoxelBattle
