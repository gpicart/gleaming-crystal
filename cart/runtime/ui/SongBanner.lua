-- The song banner and the map sign's second line.
--
-- Not Polished's: the cart's, on Polished's sliding sign
-- (ui/MapSignBanner.lua).  Two kinds of banner are queued here and shown
-- one at a time in the sign's own window, with the sign's own timer
-- (wLandmarkSignTimer's slide in, stand and slide out) and its rules (a
-- player event other than a connection takes it down):
--
--   * the song banner: "♪ <title>" when a station of the cart's
--     (radio/Stations.lua) starts a song.  Only the latest song waits, and
--     only on the settled map: a song that changes in a menu, in the
--     Pokegear or in a battle shows its banner when the map is back.
--   * the sign's second line: when the map sign slides in for a map that
--     has something today, the next banner says it ("Yanma outbreak" for
--     the day's outbreak once Oak has told it; the daily weather adds its
--     own line in PR 4).  A new map's sign drops the old map's lines.
--
-- A banner never cuts the map sign short: a queued one waits until the sign
-- in the window has slid out.
--
-- Mechanisms: MapNameSign.init and .frame wrapped again over
-- MapSignBanner.lua's wraps (cart-seams.md); the window is
-- world.cartMapSign, which MapSignBanner draws.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.SongBanner"):gsub("ui%.SongBanner$", "")

local SongBanner = {}

SongBanner.WIDTH = 18
SongBanner.NOTE = "♪"

-- The queue: { text, kind } rows, kind "song" or "line".
SongBanner.queue = {}
-- Functions (world, game) -> text or nil, asked when a map sign rises.
SongBanner.followers = {}

local function utf8len(s)
  local _, n = tostring(s or ""):gsub("[^\128-\191]", "")
  return n
end
SongBanner.length = utf8len

-- ------------------------------------------------------------ pure parts

function SongBanner.songText(title)
  return SongBanner.NOTE .. " " .. tostring(title or "")
end

-- The outbreak's line: "<Name> outbreak", or "<Name> swarm" when that does
-- not fit the sign's 18 tiles.
function SongBanner.outbreakText(name)
  name = tostring(name or "")
  local text = name .. " outbreak"
  if utf8len(text) <= SongBanner.WIDTH then return text end
  return name .. " swarm"
end

-- A song replaces the song already waiting (only the latest one is shown);
-- a line goes after the others.
function SongBanner.push(queue, text, kind)
  if kind == "song" then
    for i = #queue, 1, -1 do
      if queue[i].kind == "song" then table.remove(queue, i) end
    end
  end
  queue[#queue + 1] = { text = text, kind = kind }
  return queue
end

-- A new map's sign: the lines of the map before are dropped.
function SongBanner.dropLines(queue)
  for i = #queue, 1, -1 do
    if queue[i].kind == "line" then table.remove(queue, i) end
  end
  return queue
end

-- The next banner to show: the map's lines first (they follow the sign
-- that just slid out), then the song.
function SongBanner.take(queue)
  for i, row in ipairs(queue) do
    if row.kind == "line" then return table.remove(queue, i) end
  end
  return table.remove(queue, 1)
end

-- ------------------------------------------------------------ the game

-- The map is settled enough for a banner: nothing over it, no battle, no
-- text, no script, no warp, no map setup.
local function free(game, world)
  if not (game and world and world.map) or game.phase ~= "play" then return false end
  if game.world ~= world then return false end
  if game.stack and game.stack.top and game.stack:top() ~= nil then return false end
  if world.battleActive or world.pendingWarp ~= nil or world.mapSetup or world.textbox then return false end
  if world.vm and world.vm.running and world.vm:running() then return false end
  return true
end

function SongBanner.song(title)
  SongBanner.push(SongBanner.queue, SongBanner.songText(title), "song")
end

function SongBanner.line(text)
  if text and text ~= "" then SongBanner.push(SongBanner.queue, text, "line") end
end

-- The day's outbreak on its route, once Oak has told it.
function SongBanner.outbreakLine(world, game, Outbreaks)
  local save = game and game.save
  if not (Outbreaks and save and world and world.map) then return nil end
  local o = Outbreaks.today(save)
  if not (o and o.map == world.map.id) then return nil end
  local rec = save[Outbreaks.KEY]
  if not (type(rec) == "table" and rec.told == o.day) then return nil end
  local def = game.data and game.data.pokemon and game.data.pokemon[o.met]
  return SongBanner.outbreakText(def and def.name or o.met)
end

function SongBanner.apply(mod, Log)
  local MapSignBanner = require(ROOT .. "ui.MapSignBanner")
  if not MapSignBanner.active then
    if Log then Log.say("song banner: off (no sliding sign)") end
    return false
  end
  local MapNameSign = require("src.world.gen2.MapNameSign")
  local Outbreaks = require(ROOT .. "Outbreaks")
  SongBanner.followers[#SongBanner.followers + 1] = function(world, game)
    return SongBanner.outbreakLine(world, game, Outbreaks)
  end

  local init = Patch.original(MapNameSign, "init")
  Patch.wrap(MapNameSign, "init", function(world, via, ...)
    local before = world and world.cartMapSign and world.cartMapSign.current
    local results = { init(world, via, ...) }
    local s = world and world.cartMapSign
    if s and s.current ~= before and s.current and not s.current.cartBanner then
      SongBanner.dropLines(SongBanner.queue)
      local game = mod.game
      for _, fn in ipairs(SongBanner.followers) do
        local ok, text = pcall(fn, world, game)
        if ok then SongBanner.line(text)
        elseif Log then Log.say("song banner: %s", tostring(text)) end
      end
    end
    return unpack(results)
  end)

  local frame = Patch.original(MapNameSign, "frame")
  Patch.wrap(MapNameSign, "frame", function(world, ...)
    local r = { frame(world, ...) }
    if #SongBanner.queue > 0 and world then
      local s = world.cartMapSign
      if (not s or (s.timer or 0) == 0) and free(mod.game, world) then
        local row = SongBanner.take(SongBanner.queue)
        s = s or { timer = 0 }
        local sign = (s.current and s.current.sign) or (MapSignBanner.signOf and MapSignBanner.signOf(world))
        s.old = s.current
        s.current = { name = row.text, sign = sign, cartBanner = row.kind }
        s.timer = MapSignBanner.startTimer(0)
        s.wy = nil
        world.cartMapSign = s
        SongBanner.shown = row
      end
    end
    return unpack(r)
  end)

  if mod.events then
    mod.events:on("save.loaded", function()
      for i = #SongBanner.queue, 1, -1 do SongBanner.queue[i] = nil end
    end)
  end
  if Log then Log.say("song banner: on the map sign's window, and the sign's second line") end
  return true
end

return SongBanner
