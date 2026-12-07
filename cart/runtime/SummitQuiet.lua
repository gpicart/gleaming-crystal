-- Mt. Silver's summit is quiet (docs/dev/mt-silver-epic-plan.md, PR 2).
--
-- The cave's music stops when you step into Red's room (it fades out, as a
-- map change fades the music it replaces): the summit has no song of its
-- own, and Polished's sound bank has no wind to play instead.  Red's and
-- the rivals' encounter and battle themes still play; after a battle the
-- room is quiet again.  2D and 3D alike.
local SummitQuiet = {}

local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")

SummitQuiet.MAPS = { SILVER_CAVE_ROOM_3 = true }
SummitQuiet.FADE = 8   -- the fade's speed (Music.fadeOut's control)

function SummitQuiet.quiet(mapId) return type(mapId) == "string" and SummitQuiet.MAPS[mapId] == true end

function SummitQuiet.apply(Log)
  local World = require("src.world.gen2.World")
  local Music = require("src.core.Music")
  if SummitQuiet.applied then return end
  SummitQuiet.applied = true
  local setMapMusic = Patch.original(World, "setMapMusic")
  Patch.wrap(World, "setMapMusic", function(self, mapId, ...)
    if SummitQuiet.quiet(mapId) then
      Music.setMapSong(nil)
      Music.fadeOut(SummitQuiet.FADE)
      if self.prepareBattleMusic then self:prepareBattleMusic() end
      return
    end
    return setMapMusic(self, mapId, ...)
  end)
  local playMapMusic = Patch.original(World, "playMapMusic")
  Patch.wrap(World, "playMapMusic", function(self, ...)
    if self.map and SummitQuiet.quiet(self.map.id) then
      Music.setMapSong(nil)
      Music.stop()
      if self.prepareBattleMusic then self:prepareBattleMusic() end
      return
    end
    return playMapMusic(self, ...)
  end)
  local restoreMapMusic = Patch.original(World, "restoreMapMusic")
  Patch.wrap(World, "restoreMapMusic", function(self, ...)
    if self.map and SummitQuiet.quiet(self.map.id) then
      Music.setMapSong(nil)
      Music.stop()
      if self.prepareBattleMusic then self:prepareBattleMusic() end
      return
    end
    return restoreMapMusic(self, ...)
  end)
  if Log and Log.say then Log.say("summit: Red's room is quiet") end
end

return SummitQuiet
