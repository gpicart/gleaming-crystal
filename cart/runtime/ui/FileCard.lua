-- The file card (docs/dev/moment-screens-plan.md, "Saving and
-- continuing"): the one card the save screen and the main menu share.
--
--   the bust      the player's front picture, its top 44x44, in a framed box
--   the name      in the game's font, the place under it (the map's
--                 landmark, as its sign names it) in the small font
--   three rows    Badges, Pokédex, Time
--   the party     the minis along the bottom, eggs as eggs
--   pills         "A Play" on the main menu's lit card, "Saved" once SAVE
--                 has written, "DEBUG" in red on a save a dev build's debug
--                 menu changed (save.gleamingDebug, docs/dev/debug-menu.md)
--
-- FileCard.view reads a save (with the engine's Save.summary, handed in);
-- FileCard.layout answers the draw list (ui/MonCard.lua's format, plus
-- { call = "bust" } and { call = "mini", slot } for what the screen draws).
-- Pure: tested without LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.FileCard"):gsub("ui%.FileCard$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local MomentView = require(ROOT .. "ui.MomentView")

local FileCard = {}

FileCard.X, FileCard.Y, FileCard.W, FileCard.H = 4, 24, 152, 70
FileCard.BUST_X, FileCard.BUST_Y, FileCard.BUST = 9, 29, 44
FileCard.TEXT_X, FileCard.VALUE_RIGHT = 58, 112
FileCard.ROW_Y, FileCard.ROW_STEP = 50, 8
FileCard.RULE_Y = 76
FileCard.MINI_X, FileCard.MINI_Y, FileCard.MINI_STEP = 9, 77, 16
FileCard.PILL_X = 117

FileCard.LABELS = { badges = "Badges", dex = "Pok\xc3\xa9dex", time = "Time", play = "A Play", saved = "Saved",
  debug = "DEBUG" }
FileCard.DEBUG_COLOUR = { 208, 56, 48 }
local TEXT = FileCard.LABELS

local function isEgg(mon)
  return type(mon) == "table" and (mon.isEgg == true or mon.species == "EGG")
end

-- "23:41".
function FileCard.time(hours, minutes)
  return ("%d:%02d"):format(math.floor(tonumber(hours) or 0), math.floor(tonumber(minutes) or 0))
end

-- What the card shows: { name, place, badges, caught, hours, minutes,
-- party = { { mon, egg }... } }.  `summary` is Save.summary(save) (nil
-- without a save: the view is nil); `place` the landmark's name or nil.
function FileCard.view(save, summary, place)
  if type(save) ~= "table" or type(summary) ~= "table" then return nil end
  local view = {
    name = summary.name or "", badges = summary.badges or 0, caught = summary.caught or 0,
    hours = summary.hours or 0, minutes = summary.minutes or 0,
    place = type(place) == "string" and (place:gsub("\n", " ")) or nil, party = {},
    debug = save.gleamingDebug == true,
  }
  for _, mon in ipairs(type(save.party) == "table" and save.party or {}) do
    if type(mon) == "table" and #view.party < 6 then
      view.party[#view.party + 1] = { mon = mon, egg = isEgg(mon) }
    end
  end
  return view
end

-- The landmark's name for a map, as its sign shows it: `maps` and
-- `landmarks` are the cache's (data.gen2Maps, data.gen2Landmarks).  A map
-- with no landmark, or a SPECIAL_MAP one, has none.
function FileCard.place(mapId, maps, landmarks)
  local def = type(maps) == "table" and mapId and maps[mapId]
  local id = type(def) == "table" and def.landmark
  if type(id) == "number" then
    local order = type(landmarks) == "table" and landmarks.order
    id = order and order[id + 1]
  end
  if type(id) ~= "string" or id == "SPECIAL_MAP" then return nil end
  local entry = type(landmarks) == "table" and type(landmarks.landmarks) == "table" and landmarks.landmarks[id]
  local name = type(entry) == "table" and entry.name
  if type(name) ~= "string" or name == "" then return nil end
  return (name:gsub("\n", " "))
end

-- The card's draw list.  opts.lit: the main menu's picked card (orange
-- outline, "A Play"); opts.saved: the "Saved" pill.
function FileCard.layout(view, opts, out)
  out = out or {}
  opts = opts or {}
  local C = MomentView.COL
  local x, y = FileCard.X, FileCard.Y
  MomentView.card(out, x, y, FileCard.W, FileCard.H, C.paper, opts.lit and C.outline or C.bar)
  if opts.lit then
    out[#out + 1] = { outline = C.outline, x = x + 1, y = y + 1, w = FileCard.W - 2, h = FileCard.H - 2 }
  end
  local bx, by, b = FileCard.BUST_X, FileCard.BUST_Y, FileCard.BUST
  out[#out + 1] = { rect = C.rule, x = bx - 1, y = by - 1, w = b + 2, h = b + 2, r = 3 }
  out[#out + 1] = { rect = C.panel, x = bx, y = by, w = b, h = b, r = 2 }
  out[#out + 1] = { call = "bust", x = bx, y = by, w = b, h = b }
  local tx = FileCard.TEXT_X
  out[#out + 1] = { text = view.name or "", x = tx, y = y + 5, paper = C.paper, ink = C.ink }
  if view.place then
    out[#out + 1] = { small = MonCard.fit(view.place, 151 - tx), x = tx, y = y + 16, colour = C.grey }
  end
  local rows = {
    { TEXT.badges, tostring(view.badges or 0) },
    { TEXT.dex, tostring(view.caught or 0) },
    { TEXT.time, FileCard.time(view.hours, view.minutes) },
  }
  for i, r in ipairs(rows) do
    local ry = FileCard.ROW_Y + (i - 1) * FileCard.ROW_STEP
    out[#out + 1] = { small = r[1], x = tx, y = ry, colour = C.grey }
    out[#out + 1] = { small = r[2], x = FileCard.VALUE_RIGHT - SmallFont.width(r[2]), y = ry, colour = C.ink }
  end
  out[#out + 1] = { rect = C.rule, x = x + 4, y = FileCard.RULE_Y, w = FileCard.W - 8, h = 1 }
  for i, slot in ipairs(view.party or {}) do
    out[#out + 1] = { call = "mini", x = FileCard.MINI_X + (i - 1) * FileCard.MINI_STEP, y = FileCard.MINI_Y,
      slot = slot }
  end
  if opts.lit then
    local w = SmallFont.width(TEXT.play) + 8
    out[#out + 1] = { rect = C.outline, x = FileCard.PILL_X, y = y + 4, w = w, h = 12, r = 4 }
    out[#out + 1] = { small = TEXT.play, x = FileCard.PILL_X + 4, y = y + 6, colour = C.white }
  end
  if opts.saved then
    MomentView.pill(out, TEXT.saved, FileCard.PILL_X, FileCard.MINI_Y + 2, C.green)
  end
  if view.debug then
    MomentView.pill(out, TEXT.debug, FileCard.PILL_X, FileCard.ROW_Y, FileCard.DEBUG_COLOUR)
  end
  return out
end

-- ------------------------------------------------------------ drawing

-- DrawIntroPlayerPic's classes, as ui/NewGame.lua's PIC_CLASS.
FileCard.PIC_CLASS = { male = "CAL", female = "CARRIE", enby = "JACKY" }
-- Where the bust is cut from the 56x56 picture.
FileCard.BUST_CUT_X = 6

local images = {}

function FileCard.gender(save)
  local g = type(save) == "table" and type(save.player) == "table" and save.player.gender
  if g == "female" or g == "enby" then return g end
  return "male"
end

-- The player's front picture for a save, and its colours with the box's
-- panel as colour 0.  `cache` is the cart's (root), `palettes` the engine's
-- data.gen2Palettes.
function FileCard.picture(cache, palettes, save)
  local class = FileCard.PIC_CLASS[FileCard.gender(save)]
  local path = (cache and cache.root or "") .. "assets/generated/battle/trainers/" .. class:lower() .. ".png"
  local image = images[path]
  if image == nil then
    local ok, img = pcall(function() return require("src.render.Assets").image(path) end)
    image = ok and img or false
    images[path] = image
  end
  local colours
  local ok, Palettes = pcall(require, "src.world.gen2.Palettes")
  local c = ok and Palettes.trainerColors(palettes, class)
  if c then colours = { MomentView.COL.panel, c[2], c[3], c[4] } end
  return image or nil, colours
end

local function paint(colours, body)
  local GbcPalette = require("src.render.GbcPalette")
  love.graphics.setColor(1, 1, 1, 1)
  if colours and GbcPalette.available() then GbcPalette.with(colours, body) else body() end
end

-- Draws a layout.  env: cache, palettes (data.gen2Palettes), data (the
-- engine's game.data), party (ui/Party.lua's context, for the minis), save.
function FileCard.draw(list, env)
  local G = love.graphics
  MonCard.draw(list, {
    bust = function(d)
      local image, colours = FileCard.picture(env.cache, env.palettes, env.save)
      if not image then return end
      local iw, ih = image:getDimensions()
      local quad = G.newQuad(FileCard.BUST_CUT_X, 0, math.min(d.w, iw), math.min(d.h, ih), iw, ih)
      paint(colours, function() G.draw(image, quad, d.x, d.y) end)
    end,
    mini = function(d)
      local Party = require(ROOT .. "ui.Party")
      local mon = d.slot and d.slot.mon
      if mon and env.party then Party.drawMini(env.party, mon, env.palettes, env.data, d.x, d.y) end
    end,
  })
end

return FileCard
