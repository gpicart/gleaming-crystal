-- The map's day icons.
--
-- Not Polished's: the cart's, on the Pokegear's map card (ui/Pokegear.lua).
-- Small 8x8 sprites at the landmarks that have something today:
--
--   * "!" at the outbreak's route, once Oak has told it (Outbreaks.lua);
--   * a drop, a sun or a snowflake at the day's weather routes
--     (DailyWeather.lua);
--   * a net at the National Park on a contest day;
--   * a badge at the towns whose leader's rematch is open and not yet
--     fought today (LeaderRematches.lua);
--   * a star at the facilities (the Battle Tower, the Battle Factory and
--     Trial Isle's annex) while a facility mission of the day is open
--     (Missions.lua);
--   * phase 22, PR 4: a crown at the alpha's route and a figure at the
--     wanderer's, while they stand there (Alpha.lua, Wanderer.lua);
--   * phase 24, PR 2: an R at Team Rocket's place while the squad holds it
--     (Heist.lua).
--
-- Each icon sits above and to the right of its landmark, unless that spot
-- covers another place's landmark or an icon already placed; then it takes
-- the first free one of right, above-left and left (OFFSETS), so a second
-- icon at the same landmark goes under the first.  The R sits centred just
-- above its landmark (OWN_OFFSET).  They take the OAM slots after the
-- cursor and the Fly sign, so both stay on top of them.  The tiles are the
-- cart's drawing, loaded at OBJ $20 from a sheet made here; the colours
-- are OBJ palettes 4 to 7, which the card leaves free.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.DayIcons"):gsub("ui%.DayIcons$", "")

local DayIcons = {}

DayIcons.OBJ_TILE = 0x20
DayIcons.ORDER = { "outbreak", "rain", "sun", "hail", "contest", "gym", "star", "alpha", "wanderer", "rocket" }
DayIcons.TILE = {}
for i, name in ipairs(DayIcons.ORDER) do DayIcons.TILE[name] = DayIcons.OBJ_TILE + i - 1 end
-- OBJ palette by icon.
DayIcons.PAL = { outbreak = 4, gym = 4, rain = 5, hail = 5, sun = 6, star = 6, contest = 7, alpha = 6,
  wanderer = 5, rocket = 4 }
local W, K = { 255, 255, 255 }, { 0, 0, 0 }
DayIcons.PALETTES = {
  [4] = { W, { 255, 200, 192 }, { 224, 48, 40 }, K },
  [5] = { W, { 200, 232, 255 }, { 48, 112, 232 }, K },
  [6] = { W, { 255, 240, 136 }, { 240, 152, 24 }, K },
  [7] = { W, { 192, 240, 160 }, { 56, 152, 56 }, K },
}
-- Where an icon goes from its landmark (the cursor's centre), in pixels,
-- the first free spot in this order: above and to the right (clear of the
-- player's icon, which the card draws over everything), right of the
-- landmark, above and to the left, then left of it.  A spot is taken when
-- the icon's 8x8 covers another place's square (LANDMARK_HALF around its
-- landmark; a town, a cave, a bay..., not a route, which is only a point
-- on its road) or an icon already placed: above-right of Route 32's coast fell on
-- Cherrygrove's dot (playtest 2026-11-27).  With no spot free, the first.
DayIcons.OFFSETS = { { 4, -14 }, { 4, -4 }, { -12, -14 }, { -12, -4 } }
DayIcons.LANDMARK_HALF = 4
-- An icon with its own place, whatever its turn at the landmark.  The R
-- marks a dungeon (Slowpoke Well, Union Cave...), whose small landmark
-- icon sits beside roads: above and to the right it fell on Route 32's
-- road and read as the route (playtest 2026-11-27).  It goes centred just
-- above its landmark instead; the player's icon, drawn over everything,
-- covers its lower half while the player is there.
DayIcons.OWN_OFFSET = { rocket = { -4, -11 } }
DayIcons.PER_LANDMARK = 2
DayIcons.MAX = 16

DayIcons.FACILITY_MAPS = { "BATTLE_TOWER_OUTSIDE", "BATTLE_FACTORY_1F" }
DayIcons.CONTEST_MAP = "NATIONAL_PARK"

-- 8x8 each: ' ' clear (colour 0), '.' light, '+' mid, '#' black.
DayIcons.ART = {
  outbreak = { "  ####  ", "  #++#  ", "  #++#  ", "  #++#  ", "   ##   ", "  ####  ", "  #++#  ", "  ####  " },
  rain = { "   ##   ", "   ##   ", "  #++#  ", "  #++#  ", " #+.++# ", " #+.++# ", "  #++#  ", "   ##   " },
  sun = { "#  ##  #", " # ## # ", "  #++#  ", "##+..+##", "##+..+##", "  #++#  ", " # ## # ", "#  ##  #" },
  hail = { "  ####  ", " #....# ", "#..+...#", "#.+++..#", "#..+..+#", "#....++#", " #..++# ", "  ####  " },
  contest = { " ####   ", "#+.+.#  ", "#.+.+#  ", "#+.+.#  ", " #####  ", "     #  ", "      # ", "       #" },
  gym = { " ###### ", " #++++# ", " #+..+# ", " #+..+# ", " #++++# ", "  #++#  ", "   ##   ", "        " },
  star = { "   ##   ", "   ##   ", "########", " #++++# ", "  #++#  ", " #+##+# ", " ##  ## ", "        " },
  alpha = { "        ", "#  ##  #", "##+..+##", "#+#..#+#", "#++++++#", "#+.++.+#", "########", "        " },
  wanderer = { "  ###   ", "  #.#   ", "  ###   ", " #+++#  ", "# +++ # ", "  +++   ", " ## ##  ", " #   #  " },
  rocket = { "####### ", "#+++++##", "#++##++#", "#+++++##", "#++++## ", "#++#++# ", "#++##++#", "####### " },
}
DayIcons.SHADES = { [" "] = 1, ["."] = 170 / 255, ["+"] = 85 / 255, ["#"] = 0 }

-- ------------------------------------------------------------ pure parts

-- The word the map's bar prints beside an icon (ui/MapBar.lua); the
-- outbreak's species and the leader's name replace theirs when known.
DayIcons.WORDS = { outbreak = "Outbreak", rain = "Rain", sun = "Sunny", hail = "Hail", contest = "Contest",
  gym = "Leader", star = "Mission", alpha = "Alpha", wanderer = "Wanderer", rocket = "Rockets" }

-- "SPRITE_LT_SURGE" or "LT_SURGE" -> "Lt Surge".
function DayIcons.nameOf(id)
  local words = {}
  for w in tostring(id or ""):gsub("^SPRITE_", ""):gmatch("[^_]+") do
    words[#words + 1] = w:sub(1, 1) .. w:sub(2):lower()
  end
  return table.concat(words, " ")
end

-- What has an icon today: { { map, icon, word } } in the order above.
-- `info`: { outbreak = map or nil, outbreakName, weather = { { map,
--   weather } }, contest = bool, gyms = { map, ... }, leaders = { [map] =
--   name }, facility = bool, facilityMaps = { map, ... } }.
function DayIcons.collect(info)
  local out = {}
  local function add(map, icon, word)
    out[#out + 1] = { map = map, icon = icon, word = word or DayIcons.WORDS[icon] }
  end
  if info.outbreak then add(info.outbreak, "outbreak", info.outbreakName) end
  for _, w in ipairs(info.weather or {}) do
    if DayIcons.TILE[w.weather] then add(w.map, w.weather) end
  end
  if info.contest then add(DayIcons.CONTEST_MAP, "contest") end
  for _, m in ipairs(info.gyms or {}) do add(m, "gym", (info.leaders or {})[m]) end
  if info.facility then
    for _, m in ipairs(info.facilityMaps or DayIcons.FACILITY_MAPS) do add(m, "star") end
  end
  if info.alpha then add(info.alpha, "alpha") end
  if info.wanderer then add(info.wanderer, "wanderer") end
  if info.rocket then add(info.rocket, "rocket") end
  return out
end

-- `list` (DayIcons.collect) with each row's landmark, the rows of
-- `region` only, one of a kind per landmark: { { map, icon, word,
-- landmark, x, y } } in the list's order.
function DayIcons.marks(list, mapLandmark, landmarks, regionOf, region)
  local out, seen = {}, {}
  for _, row in ipairs(list or {}) do
    local index = mapLandmark and mapLandmark[row.map]
    local entry = index ~= nil and landmarks and landmarks[index]
    local key = tostring(index) .. ":" .. row.icon
    if entry and entry.x and entry.y and not seen[key] and regionOf(index) == region then
      seen[key] = true
      out[#out + 1] = { map = row.map, icon = row.icon, word = row.word, landmark = index, x = entry.x,
        y = entry.y }
    end
  end
  return out
end

-- The marks at landmark `index`: { { icon, word } }.
function DayIcons.at(marks, index)
  local out = {}
  for _, m in ipairs(marks or {}) do
    if m.landmark == index then out[#out + 1] = { icon = m.icon, word = m.word } end
  end
  return out
end

-- The sprites for `list` (DayIcons.collect) on the map of `region`:
-- { { x, y, tile, pal } } in screen pixels (the sprite's top left).
-- `mapLandmark[map]` is the landmark index, `landmarks[index]` its entry
-- ({ x, y }), `regionOf(index)` its region.  One icon of a kind per
-- landmark, at most PER_LANDMARK per landmark and MAX in all.
-- Whether two boxes { x0, y0, x1, y1 } (inclusive) share a pixel.
local function overlaps(a, b)
  return a[1] <= b[3] and b[1] <= a[3] and a[2] <= b[4] and b[2] <= a[4]
end

-- Whether landmark `entry` blocks an icon: a place with its own square on
-- the map, not a route (no name: blocks).
function DayIcons.blocks(entry)
  local name = type(entry.name) == "string" and entry.name:upper() or ""
  return not name:match("^ROUTE")
end

-- The offset for an icon at `entry` (landmark `index`): the first of
-- OFFSETS whose 8x8 covers no other place of `region` (DayIcons.blocks)
-- and no box of `taken`; the first offset when none is free.
function DayIcons.spot(entry, index, landmarks, regionOf, region, taken)
  local half = DayIcons.LANDMARK_HALF
  for _, o in ipairs(DayIcons.OFFSETS) do
    local box = { entry.x + o[1], entry.y + o[2], entry.x + o[1] + 7, entry.y + o[2] + 7 }
    local free = true
    for _, t in ipairs(taken) do
      if overlaps(box, t) then free = false break end
    end
    if free then
      for i, other in pairs(landmarks) do
        if i ~= index and type(other) == "table" and other.x and other.y and other.x > 0
          and (other.x ~= entry.x or other.y ~= entry.y) and DayIcons.blocks(other) and regionOf(i) == region
          and overlaps(box, { other.x - half, other.y - half, other.x + half - 1, other.y + half - 1 }) then
          free = false
          break
        end
      end
    end
    if free then return o end
  end
  return DayIcons.OFFSETS[1]
end

function DayIcons.place(list, mapLandmark, landmarks, regionOf, region)
  local out, at, seen, taken = {}, {}, {}, {}
  for _, row in ipairs(list or {}) do
    local index = mapLandmark and mapLandmark[row.map]
    local entry = index ~= nil and landmarks and landmarks[index]
    local key = tostring(index) .. ":" .. row.icon
    if entry and entry.x and entry.y and not seen[key] and regionOf(index) == region then
      seen[key] = true
      local n = (at[index] or 0) + 1
      if n <= DayIcons.PER_LANDMARK and #out < DayIcons.MAX then
        at[index] = n
        local o = DayIcons.OWN_OFFSET[row.icon] or DayIcons.spot(entry, index, landmarks, regionOf, region, taken)
        local x, y = entry.x + o[1], entry.y + o[2]
        taken[#taken + 1] = { x, y, x + 7, y + 7 }
        out[#out + 1] = { x = x, y = y, tile = DayIcons.TILE[row.icon],
          pal = DayIcons.PAL[row.icon], icon = row.icon, landmark = index }
      end
    end
  end
  return out
end

-- ------------------------------------------------------------ the game

local function safe(f, ...)
  local ok, v = pcall(f, ...)
  if ok then return v end
  return nil
end

-- DayIcons.collect's info for a save (`world` for the alpha's and the
-- wanderer's first draw of the day).
function DayIcons.info(save, data, world)
  local info = { weather = {}, gyms = {} }
  if type(save) ~= "table" then return info end
  local Outbreaks = require(ROOT .. "Outbreaks")
  local o = safe(Outbreaks.today, save)
  local rec = type(save[Outbreaks.KEY]) == "table" and save[Outbreaks.KEY] or {}
  if o and rec.told == o.day then
    info.outbreak = o.map
    local def = type(data) == "table" and data.pokemon and data.pokemon[o.met]
    info.outbreakName = def and def.name or nil
  end
  local DailyWeather = require(ROOT .. "DailyWeather")
  info.weather = safe(DailyWeather.agenda, save) or {}
  local okB, BugContest = pcall(require, "src.core.gen2.BugContest")
  info.contest = okB and safe(BugContest.isContestDay) and true or false
  local Rematches = require(ROOT .. "LeaderRematches")
  if Rematches.open(save) then
    for _, row in ipairs(Rematches.LEADERS) do
      if not Rematches.foughtToday(save, row[1]) then
        info.gyms[#info.gyms + 1] = row[2]
        info.leaders = info.leaders or {}
        info.leaders[row[2]] = DayIcons.nameOf(row[3])
      end
    end
  end
  local Missions = require(ROOT .. "Missions")
  local mrec = safe(Missions.record, save, data)
  for _, row in ipairs(mrec and mrec.rows or {}) do
    if row.kind == "facility" and not row.done and (safe(Missions.progress, save, row) or 0) < row.n then
      info.facility = true
    end
  end
  local okR, Rogue = pcall(require, ROOT .. "Rogue")
  info.facilityMaps = { DayIcons.FACILITY_MAPS[1], DayIcons.FACILITY_MAPS[2] }
  if okR and Rogue.ISLE then info.facilityMaps[#info.facilityMaps + 1] = Rogue.ISLE end
  local okA, Alpha = pcall(require, ROOT .. "Alpha")
  local waiting, a = false, nil
  if okA then waiting, a = Alpha.waiting(save, world) end
  if waiting then info.alpha = a.map end
  local okW, Wanderer = pcall(require, ROOT .. "Wanderer")
  local w
  if okW then waiting, w = Wanderer.waiting(save, world) end
  if okW and waiting then info.wanderer = w.map end
  local okH, Heist = pcall(require, ROOT .. "Heist")
  local h
  if okH then waiting, h = Heist.active(save, world) end
  if okH and waiting then info.rocket = h.map end
  return info
end

-- The sprites for the Pokegear `gear` on `region`; `regionOf(index)`.
-- Second, every mark of the region with its landmark (DayIcons.marks).
function DayIcons.forGear(gear, region, regionOf)
  local save = gear.save or (gear.game and gear.game.save)
  local rd = gear.radioData and safe(gear.radioData, gear)
  if not rd then return {}, {} end
  local list = DayIcons.collect(DayIcons.info(save, gear.game and gear.game.data, gear.game and gear.game.world))
  return DayIcons.place(list, rd.mapLandmark, rd.landmarks, regionOf, region),
    DayIcons.marks(list, rd.mapLandmark, rd.landmarks, regionOf, region)
end

-- The sheet as PNG FileData, the icons in ORDER in one row (LOVE only).
function DayIcons.sheetFile()
  local n = #DayIcons.ORDER
  local data = love.image.newImageData(8 * n, 8)
  for i, name in ipairs(DayIcons.ORDER) do
    local art = DayIcons.ART[name]
    for y = 1, 8 do
      for x = 1, 8 do
        local v = DayIcons.SHADES[art[y]:sub(x, x)] or 1
        data:setPixel((i - 1) * 8 + x - 1, y - 1, v, v, v, 1)
      end
    end
  end
  return data:encode("png")
end

return DayIcons
