-- Celebi at the Ilex Forest shrine.
--
-- The chain: after the Elite Four Kurt shows the GS Ball, it shakes, and he
-- gives it outside with the spiky-eared Pichu (KurtGsBall.lua; Polished
-- had it from a Wonder Trade), and the shrine's script takes it, runs `special Special_CelebiShrineEvent`, then
-- loads Celebi at 30 and starts the battle.  The ROM's special
-- (DoCelebiEvent) lets Celebi float down to the shrine, swaying left and
-- right, for $a0 loops of DelayFrames 2 (320 frames) while the music plays.
-- The cart had it as a no-op; here it draws Celebi's party icon (icons.lua,
-- two frames, in its own colours) on the map, from above the screen down
-- to the tile above the player, swaying, for the same 320 frames, and the
-- script goes on to the battle.
--
-- Mechanisms: Specials.HANDLERS.CelebiShrineEvent (blocks the
-- script), and MapNameSign.frame and .draw wrapped (the frame clock that
-- runs while the script holds the world, and a layer on the map).
--
-- The trip to the past (Route22Past, Polished's maps/Route22Past.asm):
-- Giovanni walks two steps left and Silver nine down, and the ROM leaves
-- them there, out of the Game Boy's screen.  The cart's wider view (and the
-- 3D camera) still shows them, stuck at the edge (playtest 2026-12-07), so
-- each one's `disappear` follows his walk out (Celebi.installPast).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Celebi"):gsub("Celebi$", "")

local Celebi = {}

Celebi.FRAMES = 320
Celebi.SPECIES = "CELEBI"
-- In GB pixels: the player's sprite is at (64, 60); Celebi ends one tile
-- above, coming from above the screen.
Celebi.X, Celebi.FROM_Y, Celebi.TO_Y = 64, -16, 44
Celebi.SWAY = 8

-- Where Celebi is at frame `t` (0 .. FRAMES): x, y and the icon frame.
function Celebi.place(t)
  t = math.max(0, math.min(Celebi.FRAMES, t or 0))
  local k = t / Celebi.FRAMES
  local y = math.floor(Celebi.FROM_Y + (Celebi.TO_Y - Celebi.FROM_Y) * k + 0.5)
  -- The sway dies down as Celebi lands.
  local sway = math.floor(math.sin(t / 16) * Celebi.SWAY * (1 - k) + 0.5)
  return Celebi.X + sway, y, math.floor(t / 8) % 2
end

Celebi.state = {}

-- Whether Celebi is in the Pokedex as caught (the GUIDE's mark for the
-- shrine's second visit).
function Celebi.caught(save)
  local dex = type(save) == "table" and save.pokedex
  return type(dex) == "table" and type(dex.caught) == "table" and dex.caught[Celebi.SPECIES] == true or false
end

-- The special: starts the show on `world`, blocks until it is over.
function Celebi.handler(getWorld)
  return function(vm)
    local world = getWorld()
    if not world then return end
    local S = require("src.script.gen2.Specials")
    S.block(vm, function(done)
      world.cartCelebi = { t = 0, done = done }
      Celebi.state.started = (Celebi.state.started or 0) + 1
    end)
    world.cartCelebi = nil
    Celebi.state.finished = (Celebi.state.finished or 0) + 1
  end
end

-- Route22Past's walks out: Giovanni's (two slow steps left) and Silver's
-- (nine steps down), found by the map's object the walk moves and its
-- length, so a moved address does not matter.
Celebi.PAST_MAP = "ROUTE_22_PAST"
Celebi.PAST_LEAVERS = { SPRITE_GIOVANNI = 2, SPRITE_RIVAL = 9 }

local function stepCount(movement)
  if type(movement) ~= "table" then return 0 end
  local n = 0
  for _, b in ipairs(movement) do
    if b == 0x47 then break end -- step_end
    n = n + 1
  end
  return n
end

-- Adds a `disappear` after Giovanni's and Silver's walks out of the past.
-- Answers how many were added (0 when already done or not found).
function Celebi.installPast(maps, scripts, movements)
  local def = type(maps) == "table" and maps[Celebi.PAST_MAP]
  if type(def) ~= "table" or type(scripts) ~= "table" then return 0 end
  local leaver = {}
  for i, o in ipairs(def.objects or {}) do
    local steps = Celebi.PAST_LEAVERS[o.sprite]
    if steps then leaver[o.index or i] = steps end
  end
  local added = 0
  for _, scene in pairs(def.sceneScripts or {}) do
    local defer = type(scene) == "table" and scripts[scene.scriptKey]
    local key = type(defer) == "table" and defer[1] and defer[1].script
    local rows = key and scripts[key]
    if type(rows) == "table" then
      local i = 1
      while i <= #rows do
        local row = rows[i]
        local want = row.op == "applymovement" and leaver[row.object]
        if want and not (rows[i + 1] and rows[i + 1].cartCelebiPast) then
          local moves = movements and movements[row.movement]
          if moves == nil or stepCount(moves) >= want then
            table.insert(rows, i + 1, { op = "disappear", object = row.object, args = { row.object },
              cartCelebiPast = true })
            added = added + 1
            i = i + 1
          end
        end
        i = i + 1
      end
    end
  end
  return added
end

function Celebi.apply(mod, cache, Log)
  local data = mod and mod.game and mod.game.data
  if data then
    local n = Celebi.installPast(data.gen2Maps, data.gen2Scripts,
      data.gen2Scripts and data.gen2Scripts.movements)
    if Log then Log.say("celebi: the past's leavers disappear (%d)", n) end
  end
  local Specials = require(ROOT .. "Specials")
  -- The VM names it without the `Special_` prefix.
  Specials.HANDLERS.CelebiShrineEvent = Celebi.handler(function()
    return mod.game and mod.game.world
  end)
  local MapNameSign = require("src.world.gen2.MapNameSign")
  local frame = Patch.original(MapNameSign, "frame")
  Patch.wrap(MapNameSign, "frame", function(world, ...)
    local c = world and world.cartCelebi
    if c and c.t < Celebi.FRAMES then
      c.t = c.t + 1
      if c.t >= Celebi.FRAMES and c.done then
        local d = c.done
        c.done = nil
        d()
      end
    end
    return frame(world, ...)
  end)

  local image, colors
  local function load(world)
    if image ~= nil then return image or nil end
    image = false
    local icons = (select(2, pcall(cache.data, cache, "icons"))) or {}
    local entry = icons.species and icons.species[Celebi.SPECIES]
    local path = entry and (entry.icon or entry.mini)
    if not path then return nil end
    local ok, img = pcall(love.graphics.newImage, cache:assetPath(path))
    if not (ok and img) then return nil end
    img:setFilter("nearest", "nearest")
    image = img
    local Palettes = require("src.world.gen2.Palettes")
    local data2 = world.data or (mod.game and mod.game.data)
    local c = Palettes.monColors(data2 and data2.gen2Palettes, Celebi.SPECIES, false) or {}
    colors = { { 255, 255, 255 }, c[2] or { 255, 255, 255 }, c[3] or { 0, 0, 0 }, { 0, 0, 0 } }
    return image
  end

  local function drawCelebi(world, w, h, posLift)
    local c = world.cartCelebi
    local img = load(world)
    if not img then return end
    local G = love.graphics
    local scale = world:fitScale()
    local Playfield = require("src.render.Playfield")
    local ox = Playfield.snap((w - 160 * scale) / 2)
    local oy = Playfield.snap((h - 144 * scale) / 2) - (posLift or 0)
    local x, y, f = Celebi.place(c.t)
    local iw, ih = img:getDimensions()
    local q = G.newQuad(0, f * 16, 16, 16, iw, ih)
    G.push()
    G.translate(ox, oy)
    G.scale(scale, scale)
    local sx, sy, sw, sh = G.getScissor()
    G.intersectScissor(ox, oy, 160 * scale, 144 * scale)
    G.setColor(1, 1, 1, 1)
    local GbcPalette = require("src.render.GbcPalette")
    if GbcPalette.available() then
      local previous = G.getShader()
      GbcPalette.use(colors)
      G.draw(img, q, x, y)
      G.setShader(previous)
    else
      G.draw(img, q, x, y)
    end
    if sx then G.setScissor(sx, sy, sw, sh) else G.setScissor() end
    G.pop()
    Celebi.state.drawn = (Celebi.state.drawn or 0) + 1
  end

  local draw = Patch.original(MapNameSign, "draw")
  Patch.wrap(MapNameSign, "draw", function(world, w, h, posLift, ...)
    local out = draw(world, w, h, posLift, ...)
    if world and world.cartCelebi then
      local ok, err = pcall(drawCelebi, world, w, h, posLift)
      if not ok and not Celebi.drawError then
        Celebi.drawError = tostring(err)
        if Log then Log.say("celebi: draw failed: %s", Celebi.drawError) end
      end
    end
    return out
  end)
  if Log then Log.say("celebi: the shrine's descent (%d frames) before the battle", Celebi.FRAMES) end
  return true
end

return Celebi
