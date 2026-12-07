-- The boot and the new game's defaults.
--
-- The copyright, the GAME FREAK splash, the intro movie and the title run as
-- the engine's Crystal boot on Polished's own data (the cache's `title` and
-- `intro`).  NEW GAME runs the engine's Oak speech with
-- Polished's data and beats (NewGame.lua).

-- The clock: the game keeps its own (GameClock.lua).  The hook starts a new
-- game on day 1, a Monday, at 10:00, unless a driver pinned the hour with
-- POKEPORT_GOLD_HOUR; NEW GAME's own clock screen sets the hour again.
--
-- The name: Polished's default male name (data/default_player_names.asm in
-- Polished's disassembly) through the public save.new_game hook, only when
-- the save still carries the engine's default, so a name a later naming
-- screen collects is never overwritten.
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local TitleCredit = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "TitleCredit")
local GameClock = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "GameClock")
local Boot = {}

Boot.DEFAULT_NAME = "Chris"

-- Polished's wEventFlags is 288 bytes (NUM_EVENTS 2304: $da5a to wCurBox at
-- $db7a in polishedcrystal-3.2.3.sym), Crystal's 256.  The engine's load
-- (Save.validate, scrubEvents) drops every byte past Save.EVENT_BYTES as
-- one the cart could not have written, so without this a CONTINUE lost
-- flags 2048 to 2303, the ones Polished's new game sets among them (phase
-- 31, PR 1: the free round-trip check found it).  The cart's own flags
-- live past Polished's, from 4000 (orange/Gyms.lua's trainers 4000-4011,
-- Rogue.lua 4100-4103, Annex.lua 4110-4111, TmPlaces.lua 4120-4128,
-- ObjectEventLines.lua 4130), and
-- were dropped the same way: 520 bytes keep flags 0 to 4159.
Boot.POLISHED_EVENT_BYTES = 288
Boot.EVENT_BYTES = 520

-- Polished's title and intro movie in place of Crystal's: Game2:load read
-- Crystal's (game.titleData, data.gen2Intro) before the mods loaded, and the
-- boot screens take them from there when they are pushed.
function Boot.routeMovie(game, cache, rebase)
  local routed = {}
  for _, route in ipairs({ { file = "title" }, { file = "intro" } }) do
    local ok, value = pcall(cache.data, cache, route.file)
    if ok and type(value) == "table" and next(value) then
      value = rebase and rebase(value, cache.root) or value
      if route.file == "title" then game.titleData = value
      else game.data = game.data or {}; game.data.gen2Intro = value end
      routed[#routed + 1] = route.file
    end
  end
  return routed
end

function Boot.apply(mod, cache, rebase)
  local game = mod.game
  if not game then return false end
  if cache then
    Boot.routeMovie(game, cache, rebase)
    -- Gleaming Crystal's credit under Rangi42's on the title (TitleCredit.lua).
    local ok, Assets = pcall(require, "src.render.Assets")
    if ok and TitleCredit.apply(game.titleData, Assets, mod.version) then
      local found, TitleState = pcall(require, "src.ui.gen2.TitleState")
      if found then TitleCredit.patchTitle(TitleState) end
    end
  end
  local Save = require("src.core.gen2.Save")
  local Clock = require("src.core.gen2.Clock")
  if (Save.EVENT_BYTES or 0) < Boot.EVENT_BYTES then Save.EVENT_BYTES = Boot.EVENT_BYTES end

  mod.hooks:wrap("save.new_game", function(nextFn, save)
    save = nextFn(save)
    local player = save and save.player
    -- v0.4.7 reads the preset names from the ROM's text (data.text).
    local ok, default = pcall(Save.defaultPlayerName, game.data, "male")
    if player and ok and player.name == default then
      player.name = Boot.DEFAULT_NAME
    end
    -- The game's own clock (GameClock.lua) starts on day 1, a Monday, at
    -- InitClock's 10:00 (or a driver's POKEPORT_GOLD_HOUR); the opening's
    -- hour card sets the hour.  Nothing is read from the PC's clock.
    if save then
      local forced = tonumber(os.getenv("POKEPORT_GOLD_HOUR") or "")
      save.gameClock = GameClock.new(forced or Clock.DEFAULT_HOUR, Clock.DEFAULT_MINUTE)
    end
    return save
  end, HookOrder.of("save.new_game", "Boot"))
  return true
end

return Boot
