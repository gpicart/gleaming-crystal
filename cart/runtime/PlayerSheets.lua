-- The player's running and fishing sheets, new in Polished 3.3.0.
--
-- Running (PLAYER_RUN, engine/overworld/player_movement.asm): a running step
-- wears the player's running sheet, and the walking one comes back when they
-- stop or walk.  The engine has no such state, so the state stays "normal"
-- and only the sheet changes.
--
-- Fishing (LoadFishingGFX, engine/events/fishing_gfx.asm): each player has a
-- pose of their own on land and another while surfing (FishingGFXTable and
-- SurfFishingGFXTable).  The engine's Player:drawFishing knows Crystal's one
-- sheet of 16x32, three poses and the rod; Polished's are 16x24 with the rod
-- on the overworld's own sheet.
local PREFIX = ((...) or "cart.runtime."):match("^(.-runtime%.)")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Players = require(PREFIX .. "Players")
local PlayerSheets = {}

local ASSETS = "assets/generated/gfx/overworld/"

-- The sheet's row by facing, and the loose rod tile (data/sprites/facings.asm,
-- FacingFish*): its place from the sprite's corner and which of the two.
PlayerSheets.FISH_ROW = { down = 0, up = 1, left = 2, right = 2 }
PlayerSheets.ROD = {
  down = { dx = 0, dy = 16, tile = 0 },
  up = { dx = 0, dy = -8, tile = 0 },
  left = { dx = -8, dy = 5, tile = 1, flip = true },
  right = { dx = 16, dy = 5, tile = 1 },
}
-- The rod's first tile on the overworld sheet (gfx/overworld/overworld.png).
PlayerSheets.ROD_SHEET = ASSETS .. "overworld.png"
PlayerSheets.ROD_TILE, PlayerSheets.ROD_SHEET_W, PlayerSheets.ROD_SHEET_H = 11, 128, 16

function PlayerSheets.fishSheet(key, state)
  return ASSETS .. Players.row(key).file .. (state == "surf" and "_surf_fish.png" or "_fish.png")
end

-- Which sheet the feet ask for: "run" while a running step goes on, or while
-- the next one is held; "normal" otherwise; nil leaves the sheet alone.
function PlayerSheets.stride(state, moving, running, held)
  if state ~= nil and state ~= "normal" then return nil end
  if running and (moving or held) then return "run" end
  return "normal"
end

-- Puts the stride's sheet on the player, if it is another.
function PlayerSheets.wear(world)
  local p = world.player
  if not (p and world.sprites) or p.fishing then return end
  local stride = PlayerSheets.stride(world.playerState, p.moving, p.cartRunning, world.heldDir ~= nil)
  local key = Players.key(world.game and world.game.save)
  local def = stride and world.sprites[Players.sprite(key, stride)]
  local other = stride and world.sprites[Players.sprite(key, stride == "run" and "normal" or "run")]
  -- Only between these two: a costume or a scripted sheet is not ours.
  if not def or p.spriteDef ~= other or def == other then return end
  p:setSprite(def)
  world:applySpritePalette(p)
end

local quads
local function fishQuads()
  if quads then return quads end
  local G = love.graphics
  quads = { pose = {}, rod = {} }
  for i = 0, 2 do quads.pose[i] = G.newQuad(0, i * 8, 16, 8, 16, 24) end
  for i = 0, 1 do
    quads.rod[i] = G.newQuad((PlayerSheets.ROD_TILE + i) * 8, 0, 8, 8, PlayerSheets.ROD_SHEET_W,
      PlayerSheets.ROD_SHEET_H)
  end
  return quads
end

-- Player:drawFishing with Polished's sheets.
function PlayerSheets.drawFishing(player, yOffset, rodPath)
  local sprite, facing = player.sprite, player.facing
  local py = player.py + yOffset
  sprite:draw(player.px, py, 0, 0, facing, 0, false, true)
  local q = fishQuads()
  local sx, sy = sprite:getScreenOrigin(player.px, py, 0, 0)
  sprite:drawTile(player.cartFishSheet, sx, sy + math.max(0, sprite.frameHeight - 8), facing == "right",
    q.pose[PlayerSheets.FISH_ROW[facing] or 0])
  local rod = PlayerSheets.ROD[facing] or PlayerSheets.ROD.down
  sprite:drawTile(rodPath, sx + rod.dx, sy + rod.dy, rod.flip, q.rod[rod.tile])
end

function PlayerSheets.apply(_mod, cache, Log)
  local World = require("src.world.gen2.World")
  local Player = require("src.world.gen2.Player")
  local stepBody = Patch.original(World, "stepBody")
  Patch.wrap(World, "stepBody", function(self, ...)
    local a, b, c = stepBody(self, ...)
    PlayerSheets.wear(self)
    return a, b, c
  end)
  local beginFishing = Patch.original(World, "beginFishing")
  Patch.wrap(World, "beginFishing", function(self, ...)
    beginFishing(self, ...)
    if self.player then
      local key = Players.key(self.game and self.game.save)
      self.player.cartFishSheet = cache:assetPath(PlayerSheets.fishSheet(key, self.playerState))
    end
  end)
  local rodPath = cache:assetPath(PlayerSheets.ROD_SHEET)
  local drawFishing = Patch.original(Player, "drawFishing")
  Patch.wrap(Player, "drawFishing", function(self, yOffset, ...)
    if not self.cartFishSheet then return drawFishing(self, yOffset, ...) end
    return PlayerSheets.drawFishing(self, yOffset, rodPath)
  end)
  if Log then Log.say("player sheets: each player's running and fishing poses") end
  return true
end

return PlayerSheets
