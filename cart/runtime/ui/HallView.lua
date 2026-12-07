-- The Hall of Fame (docs/dev/moment-screens-plan.md, PR 3).
--
-- The engine's HallOfFame keeps the slides (the scroll registers), the
-- cries, the music, the timings and the roster.  The cart:
--
--   * draws every phase under a gold "Hall of Fame" bar: the slides on the
--     stage with no card (the engine's scrolled pictures, moved onto it and
--     cut to it), each Pokémon's card in the text box's place (nickname,
--     gender, shiny star, level, types, number, species and ID: what an
--     entry stores, decision 13), "1/6" at the bar's right;
--   * ends the induction on the team's photo in place of the player's panel
--     (decision 14): the party around the player, the name, "Champion", the
--     play time, the badges and the Pokédex count, "No.n" at the bar's right.
--     It stays up until A or B;
--   * opens each team of the PC's viewer on its photo: A walks the Pokémon
--     and comes back to the photo after the last, A again or START goes to
--     the next team, B leaves.
--
-- The photo's caption is what the player had when the team was inducted:
-- `Core.buildParty` is wrapped to keep it on the entry (`cartPlayer`).
-- A patch of an engine module: docs/dev/cart-seams.md.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.HallView"):gsub("ui%.HallView$", "")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local MomentView = require(ROOT .. "ui.MomentView")

local HallView = {}

HallView.LABELS = {
  count = "%d/%d", no = "No.%d", dex = "No.%03d", id = "ID %05d", lv = "Lv", champion = "Champion",
  time = "Time %d:%02d", line = "%d badges, Pok\xc3\xa9dex %d", date = "%d %s %d",
}
HallView.MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

-- An entry's date, { year, month, day }, as "26 Nov 2026" (nil: none kept).
function HallView.dateText(date)
  if type(date) ~= "table" or not tonumber(date.year) then return nil end
  return HallView.LABELS.date:format(tonumber(date.day) or 1, HallView.MONTHS[tonumber(date.month) or 1] or "", date.year)
end
local TEXT = HallView.LABELS

-- Where the engine's pictures go on the stage: its front pictures sit in a
-- 56 px box at (48,40), its back pictures end at y 104, the player's front
-- picture at (96,40).  The stage's box is at (52,30).
HallView.SHIFT = {
  front = { 4, -10 }, back = { 4, -18 }, player = { -44, -10 },
}
HallView.STAGE = { 0, MomentView.STAGE_Y, MomentView.W, MomentView.STAGE_BOTTOM - MomentView.STAGE_Y }

-- The card in the text box's place.
HallView.CARD = { x = 2, y = 98, w = 154, h = 42 }
-- The photo: its frame, the inside the pictures are cut to, the two rows.
HallView.FRAME = { x = 3, y = 23, w = 154, h = 87 }
HallView.INSIDE = { 4, 24, 151, 85 }
HallView.BACK_Y, HallView.FRONT_Y = 26, 50
HallView.PLAYER_X = 52
HallView.FRONT_X = { 12, 94 }
HallView.BACK_STEP = 64

local function mixed(s)
  s = tostring(s or "")
  if s:upper() ~= s then return s end
  return (s:lower():gsub("^%l", string.upper))
end
HallView.mixed = mixed

-- ------------------------------------------------------------ the photo

-- The places of `count` Pokémon (1 to 6) and the player, in drawing order:
-- { { x, y, mon = index } or { x, y, player = true } }.  The first and the
-- last stand in front beside the player, the others in a row behind,
-- centred (decision 15).
function HallView.places(count)
  count = math.max(0, math.min(6, math.floor(tonumber(count) or 0)))
  local out = {}
  local back = math.max(0, count - 2)
  local step = back > 1 and math.min(HallView.BACK_STEP, 100 / (back - 1)) or 0
  for i = 1, back do
    out[#out + 1] = { x = math.floor(HallView.PLAYER_X + (i - (back + 1) / 2) * step + 0.5), y = HallView.BACK_Y,
      mon = i + 1 }
  end
  if count == 1 then
    out[#out + 1] = { x = 30, y = HallView.FRONT_Y, mon = 1 }
    out[#out + 1] = { x = 74, y = HallView.FRONT_Y, player = true }
    return out
  end
  if count >= 2 then
    out[#out + 1] = { x = HallView.FRONT_X[1], y = HallView.FRONT_Y, mon = 1 }
    out[#out + 1] = { x = HallView.FRONT_X[2], y = HallView.FRONT_Y, mon = count }
  end
  out[#out + 1] = { x = HallView.PLAYER_X, y = HallView.FRONT_Y, player = true }
  return out
end

-- What the player had when the team was inducted, for the photo's caption.
-- `now` is os.date("*t")'s (the real day of the induction).
function HallView.playerOf(summary, now)
  if type(summary) ~= "table" then return nil end
  now = now or os.date("*t")
  return { name = summary.name, badges = summary.badges or 0, caught = summary.caught or 0,
    hours = summary.hours or 0, minutes = summary.minutes or 0,
    date = { year = now.year, month = now.month, day = now.day } }
end

-- The photo's draw list: the bar ("No.n"), the frame and its shadow, a
-- { call = "photo" } for the pictures, the caption.  `player` is the
-- entry's cartPlayer (a name alone when the entry has none).
function HallView.photo(winCount, player, next)
  local out = {}
  local C, colour = MomentView.COL, MomentView.COLOURS.hall
  out[#out + 1] = { rect = C.paper, x = 0, y = 0, w = MomentView.W, h = MomentView.H }
  MomentView.bar(out, "hall", nil, TEXT.no:format(tonumber(winCount) or 1))
  local F = HallView.FRAME
  MomentView.card(out, F.x, F.y, F.w, F.h, MomentView.tint(colour, 4), colour, false)
  out[#out + 1] = { call = "ellipse", colour = MomentView.tint(colour, 2), x = 10, y = 86, w = 139, h = 20 }
  out[#out + 1] = { call = "photo" }
  player = player or {}
  local name = tostring(player.name or "")
  out[#out + 1] = { text = name, x = 6, y = 114, paper = C.paper, ink = C.ink }
  local BattleCards = require(ROOT .. "ui.BattleCards")
  MomentView.pill(out, TEXT.champion, 6 + BattleCards.measure(name) + 4, 113, colour)
  if player.hours then
    local time = TEXT.time:format(math.floor(player.hours), math.floor(player.minutes or 0))
    out[#out + 1] = { small = time, x = 156 - SmallFont.width(time), y = 115, colour = C.ink }
    local date = HallView.dateText(player.date)
    local room = 112
    if date then
      local w = SmallFont.width(date)
      out[#out + 1] = { small = date, x = 156 - w, y = 124, colour = C.grey }
    end
    out[#out + 1] = { small = MonCard.fit(TEXT.line:format(player.badges or 0, player.caught or 0), room), x = 6,
      y = 128, colour = C.grey }
  end
  if next ~= false then
    out[#out + 1] = { small = MomentView.NEXT, x = 156 - SmallFont.width(MomentView.NEXT), y = 134,
      colour = C.outline }
  end
  return out
end

-- ------------------------------------------------------------ one Pokémon

-- The bar and the stage, with `note` at the bar's right.
function HallView.stage(note)
  local out = {}
  out[#out + 1] = { rect = MomentView.COL.paper, x = 0, y = 0, w = MomentView.W, h = MomentView.H }
  MomentView.bar(out, "hall", nil, note)
  MomentView.stage(out, "hall")
  return out
end

-- The card's view from a stored entry's row and its species row.
function HallView.view(mon, def, typeColours)
  mon, def = mon or {}, def or {}
  local types = {}
  for _, t in ipairs(def.types or {}) do
    if t ~= types[1] then types[#types + 1] = t end
  end
  return {
    name = mixed(mon.nickname or mon.name or def.name or mon.species), gender = mon.gender,
    shiny = mon.shiny and true or false, level = tonumber(mon.level) or 1, types = types,
    typeColours = typeColours or {}, dex = tonumber(def.dex), species = mixed(def.name or mon.species),
    id = tonumber(mon.otId) or 0,
  }
end

-- The card: name, gender and star, level; the types and the number; the
-- species and the ID.
function HallView.card(view, out)
  out = out or {}
  local C, K = MomentView.COL, HallView.CARD
  MomentView.card(out, K.x, K.y, K.w, K.h, C.paper, MomentView.COLOURS.hall)
  local x, right = K.x + 6, K.x + K.w - 6
  local BattleCards = require(ROOT .. "ui.BattleCards")
  out[#out + 1] = { text = view.name or "", x = x, y = 104, paper = C.paper, ink = C.ink }
  local nx = x + BattleCards.measure(view.name or "")
  local mark, markColour = MonCard.gender(view.gender)
  if mark then
    out[#out + 1] = { small = mark, x = nx + 1, y = 105, colour = markColour }
    nx = nx + 1 + SmallFont.width(mark)
  end
  if view.shiny then out[#out + 1] = { star = true, x = nx + 2, y = 104 } end
  local lv = TEXT.lv .. tostring(view.level or 1)
  out[#out + 1] = { small = lv, x = right - SmallFont.width(lv), y = 104, colour = C.ink }
  local dex = view.dex and TEXT.dex:format(view.dex) or ""
  MonCard.typePills(out, view.types or {}, view.typeColours or {}, x, 115, right - SmallFont.width(dex) - 4)
  if dex ~= "" then out[#out + 1] = { small = dex, x = right - SmallFont.width(dex), y = 117, colour = C.grey } end
  local id = TEXT.id:format(view.id or 0)
  out[#out + 1] = { small = MonCard.fit(view.species or "", right - x - SmallFont.width(id) - 10), x = x, y = 130,
    colour = C.grey }
  out[#out + 1] = { small = id, x = x + math.max(SmallFont.width(view.species or "") + 10, 44), y = 130,
    colour = C.grey }
  return out
end

-- "1/6": which Pokémon of the team.
function HallView.countNote(index, entry)
  local n = entry and entry.mons and #entry.mons or 0
  if n == 0 then return nil end
  return TEXT.count:format(index or 1, n)
end

-- ------------------------------------------------------------ the viewer

-- The viewer's A, START and B on the photo and on a Pokémon.  Answers what
-- the screen does: "out", "team" (the next team), "first" (its first
-- Pokémon), "photo" (back to the photo), "prev" (the team before, left on
-- a photo), "stay" or nil (the engine's own step).  Right on a photo is
-- the next team, but on the last one (`team` of `count`), where it stays.
function HallView.viewStep(phase, closing, index, entry, input, team, count)
  local function pressed(k) return input and input:wasPressed(k) end
  if phase == "photo" then
    if pressed("b") then return "out" end
    if pressed("left") then return (team or 1) > 1 and "prev" or "stay" end
    if pressed("right") then
      if count and (team or 1) >= count then return "stay" end
      return "team"
    end
    if pressed("start") or (pressed("a") and closing) then return "team" end
    if pressed("a") then return "first" end
    return "stay"
  end
  if phase == "display" and pressed("a") and not pressed("b") and not pressed("start") then
    local mons = entry and entry.mons or {}
    if index + 1 > 6 or not mons[index + 1] then return "photo" end
  end
  return nil
end

-- ------------------------------------------------------------ the patches

local function picColours(palettes, save)
  local FileCard = require(ROOT .. "ui.FileCard")
  local ok, Palettes = pcall(require, "src.world.gen2.Palettes")
  return ok and Palettes.trainerColors(palettes, FileCard.PIC_CLASS[FileCard.gender(save)]) or nil
end

-- The player's pictures are opaque, their white background included: a copy
-- with the white reached from the edges made clear, so the photo's
-- Pokémon and the stage show around the player.  Cached by path.
local cutouts = {}
function HallView.clearEdges(data)
  local w, h = data:getDimensions()
  local r0, g0, b0 = data:getPixel(0, 0)
  local seen, stack = {}, {}
  local function push(x, y)
    if x < 0 or y < 0 or x >= w or y >= h then return end
    local k = y * w + x
    if seen[k] then return end
    seen[k] = true
    local r, g, b, a = data:getPixel(x, y)
    if a > 0 and r == r0 and g == g0 and b == b0 then stack[#stack + 1] = k end
  end
  for x = 0, w - 1 do push(x, 0); push(x, h - 1) end
  for y = 0, h - 1 do push(0, y); push(w - 1, y) end
  while #stack > 0 do
    local k = table.remove(stack)
    local x, y = k % w, math.floor(k / w)
    data:setPixel(x, y, r0, g0, b0, 0)
    push(x + 1, y); push(x - 1, y); push(x, y + 1); push(x, y - 1)
  end
  return data
end

function HallView.cutout(path)
  if not path then return nil end
  local image = cutouts[path]
  if image == nil then
    local ok, made = pcall(function()
      local Assets = require("src.render.Assets")
      return love.graphics.newImage(HallView.clearEdges(Assets.imageData(path)))
    end)
    image = ok and made or false
    cutouts[path] = image
  end
  return image or nil
end

-- Draws an image in a 56 px box at (x, y), bottom-aligned and centred.
local function drawBoxed(image, colours, trueColor, x, y)
  MomentView.drawPic(image, nil, nil, colours, trueColor, x, y)
end

local function drawPhoto(self)
  local entry = self.entry or {}
  local mons = entry.mons or {}
  MomentView.clipped(HallView.INSIDE[1], HallView.INSIDE[2], HallView.INSIDE[3], HallView.INSIDE[4], function()
    for _, place in ipairs(HallView.places(#mons)) do
      if place.player then
        drawBoxed(HallView.cutout(self.trainerPicPath) or self:image(self.trainerPicPath),
          picColours(self.palettes, self.save), false, place.x, place.y)
      else
        local mon = mons[place.mon]
        local image, trueColor = self:monPic(mon, false)
        drawBoxed(image, self:monColors(mon), trueColor, place.x, place.y)
      end
    end
  end)
end

-- The engine's scrolled picture for this phase, moved onto the stage and
-- cut to it.  The slides keep their sideways scroll; the vertical one
-- (hSCY $d0, the picture coming in at the screen's foot) is left out.
local function drawSlide(self, shift, body)
  local G = love.graphics
  local scy = self.scy
  self.scy = 0
  MomentView.clipped(HallView.STAGE[1], HallView.STAGE[2], HallView.STAGE[3], HallView.STAGE[4], function()
    G.translate(shift[1], shift[2])
    body()
  end)
  self.scy = scy
end

local function drawMon(self, back)
  local mon = self:currentMon()
  if back then
    local image, trueColor = self:monPic(mon, true)
    return self:drawScrolled(image, 6, 6, self:monColors(mon), nil, nil, trueColor)
  end
  local sheet, quad, size = self:picAnimFrame()
  if sheet then
    return self:drawScrolled(sheet, 6, 5, self:monColors(mon), quad, size, self.picAnim.trueColor)
  end
  local image, trueColor = self:monPic(mon, false)
  self:drawScrolled(image, 6, 5, self:monColors(mon), nil, nil, trueColor)
end

function HallView.apply(_mod, cache, Log)
  local okH, HallOfFame = Patch.require("src.ui.gen2.HallOfFame")
  if not (okH and type(HallOfFame) == "table" and HallOfFame.drawPanel) then
    if Log then Log.say("hall of fame screen: no HallOfFame in the engine") end
    return false
  end
  local okC, Core = pcall(require, "src.core.gen2.HallOfFame")
  local okS, Save = pcall(require, "src.core.gen2.Save")
  local typeColours

  if okC and type(Core) == "table" and Core.buildParty then
    local buildParty = Patch.original(Core, "buildParty")
    Patch.wrap(Core, "buildParty", function(save, ...)
      local entry = buildParty(save, ...)
      if type(entry) == "table" and okS and Save.summary then
        entry.cartPlayer = HallView.playerOf(Save.summary(save))
      end
      return entry
    end)
  end

  -- The viewer: each team opens on its photo.
  local enterView = Patch.original(HallOfFame, "enterView")
  Patch.wrap(HallOfFame, "enterView", function(self, ...)
    if self.cartMonNext or (self.index or 1) ~= 1 or not (okC and Core.team) then
      self.cartMonNext = nil
      return enterView(self, ...)
    end
    local entry = Core.team(self.save, self.team)
    if not (entry and entry.mons and entry.mons[1]) then return enterView(self, ...) end
    self.entry, self.phase, self.cartClosing, self.picAnim = entry, "photo", false, nil
    self.scx, self.scy = 0, 0
  end)

  local viewInput = Patch.original(HallOfFame, "viewInput")
  Patch.wrap(HallOfFame, "viewInput", function(self, input, ...)
    local count = okC and Core.teamCount and Core.teamCount(self.save) or nil
    local step = HallView.viewStep(self.phase, self.cartClosing, self.index or 1, self.entry, input, self.team, count)
    if step == "out" then return self:finish() end
    if step == "prev" then
      self.team, self.index = math.max(1, (self.team or 1) - 1), 1
      return self:enterView()
    end
    if step == "team" then
      self.team, self.index = (self.team or 1) + 1, 1
      return self:enterView()
    end
    if step == "first" then
      self.cartMonNext, self.index = true, 1
      return self:enterView()
    end
    if step == "photo" then
      self.phase, self.cartClosing, self.picAnim = "photo", true, nil
      return
    end
    if step == "stay" then return end
    return viewInput(self, input, ...)
  end)

  -- The induction's photo stays up until A or B.
  local step = Patch.original(HallOfFame, "step")
  Patch.wrap(HallOfFame, "step", function(self, ...)
    if self.phase == "player" and not self.done and (self.timer or 0) <= 1 then
      self.timer = 0
      local input = self.game and self.game.input
      if input and (input:wasPressed("a") or input:wasPressed("b")) then self:finish() end
      return self.done
    end
    return step(self, ...)
  end)

  Patch.replace(HallOfFame, "drawPanel", function(self)
    local G = love.graphics
    local phase = self.phase
    if phase == "player" or phase == "photo" then
      local entry = self.entry or {}
      local player = entry.cartPlayer or { name = self.save and self.save.player and self.save.player.name }
      MomentView.draw(HallView.photo(entry.winCount, player), { photo = function() drawPhoto(self) end })
      G.setColor(1, 1, 1, 1)
      return
    end
    local note = nil
    if phase == "backpic" or phase == "frontpic" or phase == "display" then
      note = HallView.countNote(self.index, self.entry)
    end
    MomentView.draw(HallView.stage(note))
    if phase == "backpic" then
      drawSlide(self, HallView.SHIFT.back, function() drawMon(self, true) end)
    elseif phase == "frontpic" or phase == "display" then
      drawSlide(self, HallView.SHIFT.front, function() drawMon(self, false) end)
    elseif phase == "playerBack" then
      drawSlide(self, HallView.SHIFT.back, function()
        self:drawScrolled(HallView.cutout(self.playerBackPath) or self:image(self.playerBackPath), 6, 6, nil)
      end)
    elseif phase == "playerFront" then
      drawSlide(self, HallView.SHIFT.player, function()
        local cut = HallView.cutout(self.trainerPicPath)
        if not cut then return self:drawPortrait(12, 5) end
        self:drawScrolled(cut, 12, 5, picColours(self.palettes, self.save))
      end)
    end
    if phase == "display" then
      local mon = self:currentMon()
      if not typeColours then
        local okB, battleUi = pcall(function() return cache:data("battle_ui") end)
        typeColours = (okB and type(battleUi) == "table" and battleUi.types) or {}
      end
      MomentView.draw(HallView.card(HallView.view(mon, mon and self:speciesDef(mon.species), typeColours)))
    end
    G.setColor(1, 1, 1, 1)
  end)

  if Log then Log.say("hall of fame screen: the stage, the cards, the team's photo") end
  return true
end

return HallView
