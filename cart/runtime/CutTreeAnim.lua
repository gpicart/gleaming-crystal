-- Polished's Cut tree animation: the tree splits in half and the halves
-- slide apart (gpicart's playtest, 2026-11-17: ported on request).
--
-- Polished's cut trees are objects.  Script_CutTree and AutoCutTreeScript
-- (engine/events/overworld.asm) do `disappear -2` and then
-- `callasm CutDownTree`, which plays SFX_PLACE_PUZZLE_PIECE_DOWN and runs
-- OWCutAnimation with type 0 (engine/events/field_moves.asm): one
-- SPRITE_ANIM_INDEX_CUT_TREE struct on the tree's tiles, held for 32 frames
-- by Cut_WaitAnimSFX.  The engine's callasm is a no-op, so the tree just
-- vanished.  Here:
--
--   * World.disappearObject keeps the object it hides (the tree's NPC is
--     still in the pool after the rebuild).
--   * ScriptLink's CutDownTree (by Polished's address) renders that NPC's
--     sprite into a canvas, starts the animation and holds the script for
--     its frames, as the ROM's loop does.
--   * World.stepBody ticks it and World.drawFlyAnim draws it, the overlay
--     slot the heal machine and Fly use, so the 3D mode billboards it too.
--
-- The frames follow Frameset_CutTree over OAMData_Tree and
-- OAMData_CutTree2-4: the whole tree for 2 frames, the halves 2 px apart
-- for 16, then 4 and 8 px apart in turn until the wait ends.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")

local CutTreeAnim = {}

-- How many splits played (the fieldmoves driver reads it).
CutTreeAnim.state = { played = 0 }

-- 2 frames whole, 16 split, then Cut_WaitAnimSFX's 32-frame counter
-- running out.
CutTreeAnim.FRAMES = 2 + 32

-- How far each half stands from where it stood in the whole tree, in pixels.
function CutTreeAnim.offset(frame)
  if frame < 2 then return 0 end
  if frame < 18 then return 2 end
  return frame % 2 == 0 and 4 or 8
end

-- The NPC the pool keeps for map object `obj` (World:pooledNpc's key).
function CutTreeAnim.npcFor(world, obj)
  local pool = world and world.npcPool
  local map = world and world.map
  if not (pool and map and obj) then return nil end
  return pool[string.format("%s_obj_%d", map.id, obj.index or 0)]
end

-- The tree's 16x16 sprite on a 32x32 canvas, 8 px in from each side.
local function render(npc)
  local G = love and love.graphics
  if not (G and G.newCanvas and npc and npc.draw) then return nil end
  local ok, canvas = pcall(function()
    local c = G.newCanvas(32, 32)
    c:setFilter("nearest", "nearest")
    G.push("all")
    G.setCanvas(c)
    G.clear(0, 0, 0, 0)
    G.origin()
    G.setColor(1, 1, 1, 1)
    npc:draw(8 - (npc.px or 0), 8 - (npc.py or 0), 1)
    G.pop()
    return c
  end)
  if not ok then
    pcall(function() G.setCanvas() G.pop() end)
    return nil
  end
  return canvas
end

-- Starts the split on the object the script hid last.  Answers whether it
-- started.
function CutTreeAnim.start(world)
  local gone = world and world.cartLastHidden
  local npc = gone and gone.npc
  if not npc then return false end
  local canvas = render(npc)
  if not canvas then return false end
  CutTreeAnim.state.played = CutTreeAnim.state.played + 1
  world.cartCutTree = { frame = 0, px = npc.px or 0, py = npc.py or 0, canvas = canvas }
  if world.playSfxNamed then world:playSfxNamed("Sfx_PlacePuzzlePieceDown", 30) end
  return true
end

function CutTreeAnim.step(world)
  local anim = world and world.cartCutTree
  if not anim then return end
  anim.frame = anim.frame + 1
  if anim.frame >= CutTreeAnim.FRAMES then world.cartCutTree = nil end
end

local quads
function CutTreeAnim.draw(world, s, billboard)
  local anim = world and world.cartCutTree
  local cam = world and world.camera
  if not (anim and cam) then return end
  local G = love.graphics
  quads = quads or {
    left = G.newQuad(0, 0, 16, 32, 32, 32),
    right = G.newQuad(16, 0, 16, 32, 32, 32),
  }
  local d = CutTreeAnim.offset(anim.frame)
  local x = math.floor((anim.px - 8 - cam.x) * s)
  local y = math.floor((anim.py - 8 - cam.y) * s)
  local function body()
    G.setColor(1, 1, 1, 1)
    G.draw(anim.canvas, quads.left, x - d * s, y, 0, s, s)
    G.draw(anim.canvas, quads.right, x + (16 + d) * s, y, 0, s, s)
  end
  if billboard then
    billboard(math.floor((anim.px + 8 - cam.x) * s), math.floor((anim.py + 16 - cam.y) * s), body)
  else
    body()
  end
end

-- The callasm: start the split and hold the script for it.
function CutTreeAnim.run(world, vm)
  if not CutTreeAnim.start(world) then return false end
  if vm and vm.waitFrames then vm:waitFrames(CutTreeAnim.FRAMES) end
  return true
end

function CutTreeAnim.apply(Log)
  local World = require("src.world.gen2.World")
  local disappear = Patch.original(World, "disappearObject")
  Patch.wrap(World, "disappearObject", function(self, objectId, ...)
    local def = self.map and self.map.def
    local obj = objectId and objectId ~= 0 and def and def.objects and def.objects[objectId - 1]
    if obj then self.cartLastHidden = { obj = obj, npc = CutTreeAnim.npcFor(self, obj) } end
    return disappear(self, objectId, ...)
  end)
  local stepBody = Patch.original(World, "stepBody")
  Patch.wrap(World, "stepBody", function(self, ...)
    if self.cartCutTree then CutTreeAnim.step(self) end
    return stepBody(self, ...)
  end)
  local drawFly = Patch.original(World, "drawFlyAnim")
  Patch.wrap(World, "drawFlyAnim", function(self, s, billboard, ...)
    if self.cartCutTree then
      local ok, err = pcall(CutTreeAnim.draw, self, s, billboard)
      if not ok then
        self.cartCutTree = nil
        if Log and Log.say then Log.say("CutTreeAnim: %s", tostring(err)) end
      end
    end
    return drawFly(self, s, billboard, ...)
  end)
end

return CutTreeAnim
