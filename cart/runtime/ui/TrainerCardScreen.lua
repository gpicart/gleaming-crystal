-- The trainer card (docs/dev/trainer-card-plan.md).
--
-- The engine's TrainerCard (src/ui/gen2/TrainerCard.lua) stays the screen
-- the START menu opens: this module registers a subclass of it as
-- Gen2TrainerCard, which keeps its constructor (the save, the player's
-- picture sheet and palettes, onClose) and replaces its input and drawing:
--
--   hub       the licence and three buttons; left and right pick one, A
--             opens it, B (or START) closes the card
--   badges    a cursor over the badges shown (CardView.move), B back
--   records   the marks; A opens the memorial when the run has fallen
--   memorial  the fallen, up and down scroll, B back to the marks
--   stats     the counters and Completion, B back
--
-- B on a card comes back to the licence with that card's button picked.
-- The numbers are read from the save when the screen opens
-- (TrainerCardScreen.view); the play time's colon blinks as the engine's
-- does.  The pictures are drawn here: the engine's portrait tiles, the
-- badges out of Polished's BadgeGFX and BadgeGFX2 in their own palettes
-- (as ItemIcon's badge box), the Orange badges' art (ui/OrangeCard.lua),
-- the leaders' faces out of Polished's LeaderGFX and LeaderGFX2 (the
-- nine tiles TrainerCard_Page2_3_PlaceLeadersFaces lays out under the gym's
-- number) and the Orange leaders' heads out of their pictures.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.TrainerCardScreen"):gsub("ui%.TrainerCardScreen$", "")
local CardView = require(ROOT .. "ui.CardView")
local MonCard = require(ROOT .. "ui.MonCard")

local TrainerCardScreen = {}

-- The gyms, in the order the badges are shown: the badge's save name (the
-- engine's FieldMoves names), the leader, his class (for his colours), the
-- gym, its type, and the face's row in LeaderGFX (Johto) or LeaderGFX2
-- (Kanto): Polished numbers its faces by gym, Kanto's from Lt. Surge.
TrainerCardScreen.JOHTO = {
  { badge = "ZEPHYR", leader = "Falkner", class = "FALKNER", town = "Violet City", type = "FLYING", face = 1 },
  { badge = "HIVE", leader = "Bugsy", class = "BUGSY", town = "Azalea Town", type = "BUG", face = 2 },
  { badge = "PLAIN", leader = "Whitney", class = "WHITNEY", town = "Goldenrod City", type = "NORMAL", face = 3 },
  { badge = "FOG", leader = "Morty", class = "MORTY", town = "Ecruteak City", type = "GHOST", face = 4 },
  { badge = "STORM", leader = "Chuck", class = "CHUCK", town = "Cianwood City", type = "FIGHTING", face = 5 },
  { badge = "MINERAL", leader = "Jasmine", class = "JASMINE", town = "Olivine City", type = "STEEL", face = 6 },
  { badge = "GLACIER", leader = "Pryce", class = "PRYCE", town = "Mahogany Town", type = "ICE", face = 7 },
  { badge = "RISING", leader = "Clair", class = "CLAIR", town = "Blackthorn City", type = "DRAGON", face = 8 },
}
TrainerCardScreen.KANTO = {
  { badge = "BOULDER", leader = "Brock", class = "BROCK", town = "Pewter City", type = "ROCK", face = 6 },
  { badge = "CASCADE", leader = "Misty", class = "MISTY", town = "Cerulean City", type = "WATER", face = 3 },
  { badge = "THUNDER", leader = "Lt. Surge", class = "LT_SURGE", town = "Vermilion City", type = "ELECTRIC",
    face = 1 },
  { badge = "RAINBOW", leader = "Erika", class = "ERIKA", town = "Celadon City", type = "GRASS", face = 4 },
  { badge = "SOUL", leader = "Janine", class = "JANINE", town = "Fuchsia City", type = "POISON", face = 5 },
  { badge = "MARSH", leader = "Sabrina", class = "SABRINA", town = "Saffron City", type = "PSYCHIC", face = 2 },
  -- Polished's Blaine keeps his gym in the Seafoam Islands (SEAFOAM_GYM).
  { badge = "VOLCANO", leader = "Blaine", class = "BLAINE", town = "Seafoam Islands", type = "FIRE", face = 7 },
  -- Blue's gym has no type.
  { badge = "EARTH", leader = "Blue", class = "BLUE", town = "Viridian City", face = 8 },
}
-- The engine's bit order of each store (FieldMoves.JOHTO_BADGES and
-- KANTO_BADGES), for a save that keys a badge by its slot.
TrainerCardScreen.BITS = {
  badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "MINERAL", "STORM", "GLACIER", "RISING" },
  kantoBadges = { "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" },
}
TrainerCardScreen.ORANGE_TOWNS = {
  rudy = "Shamouti Island", luana = "Valencia Island", danny = "Fire Island", cissy = "Lightning Island",
}
TrainerCardScreen.REGIONS = { johto = "Johto", kanto = "Kanto", orange = "Orange Islands" }

local function owned(store, name, bits)
  if type(store) ~= "table" then return false end
  if store[name] then return true end
  for slot, n in ipairs(bits or {}) do
    if n == name and store[slot] then return true end
  end
  return false
end

local function anyOwned(store)
  for _, v in pairs(type(store) == "table" and store or {}) do if v then return true end end
  return false
end

local function mixed(name)
  return name:sub(1, 1) .. name:sub(2):lower()
end

-- The sheet a Johto or Kanto leader's face is cut from: LeaderGFX2 holds
-- Kanto's, LeaderGFX Johto's.  The slot's region is the row's ("kanto"),
-- never the save's store ("kantoBadges"): reading the store's name drew
-- Johto's faces over Kanto's badges (Blue showed Clair).
function TrainerCardScreen.faceSheet(slot)
  return slot.region == "kanto" and "LeaderGFX2" or "LeaderGFX"
end

-- The badge rows: { label, won, slots = { { won, region, leader, class,
-- gym, town, badge, type, face, index | orange }... } }, and the totals.
-- `env`: save, orange ({ gyms } of
-- orange/Gyms.lua), orangeHas(key).
function TrainerCardScreen.badgeRows(env)
  local save = env.save or {}
  local player = save.player or {}
  local rows, won, all = {}, 0, 0
  local function addRow(region, slots)
    local n = 0
    for _, s in ipairs(slots) do if s.won then n = n + 1 end end
    rows[#rows + 1] = { region = region, label = TrainerCardScreen.REGIONS[region], won = n, slots = slots }
    won, all = won + n, all + #slots
  end
  local function region(list, store, key, regionName)
    local slots = {}
    local bits = TrainerCardScreen.BITS[key]
    for _, g in ipairs(list) do
      -- BadgeGFX and BadgeGFX2 (and their palettes) are in the engine's bit
      -- order; BadgeNames swaps Soul and Marsh, so the name is the save's.
      local index
      for slot, n in ipairs(bits) do if n == g.badge then index = (key == "kantoBadges" and 8 or 0) + slot - 1 end end
      local name = mixed(g.badge)
      slots[#slots + 1] = {
        won = owned(store, g.badge, TrainerCardScreen.BITS[key]), region = regionName, leader = g.leader,
        class = g.class, town = g.town, gym = g.town .. CardView.LABELS.gymSuffix,
        badge = name .. CardView.LABELS.badgeSuffix, type = g.type, face = g.face, index = index,
      }
    end
    return slots
  end
  addRow("johto", region(TrainerCardScreen.JOHTO, player.badges, "badges", "johto"))
  if anyOwned(player.kantoBadges) then
    addRow("kanto", region(TrainerCardScreen.KANTO, player.kantoBadges, "kantoBadges", "kanto"))
  end
  local orange = env.orange and env.orange.gyms or {}
  local has = env.orangeHas or function() return false end
  local any = false
  for _, g in ipairs(orange) do if has(g.key) then any = true end end
  if any then
    local slots = {}
    for _, g in ipairs(orange) do
      local town = TrainerCardScreen.ORANGE_TOWNS[g.key] or ""
      slots[#slots + 1] = {
        won = has(g.key), region = "orange", leader = g.leader and g.leader.name, orange = g.key,
        class = g.leader and g.leader.class, town = town, gym = town, badge = g.badgeName,
        facePic = g.leader and g.leader.face,
      }
    end
    addRow("orange", slots)
  end
  return { rows = rows, won = won, all = all }
end

-- The marks: { list = { { label, met }... }, met1, list2, met2 }.
function TrainerCardScreen.marks(Records, marks, marks2)
  local out = { list = {}, list2 = {}, met1 = 0, met2 = 0 }
  for _, e in ipairs(Records.LIST) do
    local met = (marks or {})[e[1]] and true or false
    out.list[#out.list + 1] = { key = e[1], label = e[2], met = met }
    if met then out.met1 = out.met1 + 1 end
  end
  for _, e in ipairs(Records.LIST2) do
    local met = (marks2 or {})[e[1]] and true or false
    out.list2[#out.list2 + 1] = { key = e[1], label = e[2], met = met }
    if met then out.met2 = out.met2 + 1 end
  end
  return out
end

-- Summit's star: Cap and Laser beaten after answering NO.
function TrainerCardScreen.summitStar(save)
  return type(save) == "table" and type(save.gleamingFinale) == "table" and save.gleamingFinale.wonNo and true
    or false
end

-- Counters.LIST without "Time" (the licence shows the play time), each
-- value with its next achievement tier when there is one.
TrainerCardScreen.SKIP_COUNTERS = { playTime = true }
function TrainerCardScreen.counters(Counters, save, tier)
  local out = {}
  for _, e in ipairs(Counters.LIST) do
    if not TrainerCardScreen.SKIP_COUNTERS[e[1]] then
      local value = Counters.value(save, e[1])
      if tier then value = tier(e[1], value, e[2]) end
      out[#out + 1] = { key = e[1], label = e[2], value = value }
    end
  end
  return out
end

-- ------------------------------------------------------------ the screen

local Screen = {}

local function sfx(card, name)
  local data = card.game and card.game.data
  local ok, Sound = pcall(require, "src.core.Sound")
  if ok and data and Sound and Sound.play then pcall(Sound.play, data, name) end
end

local function try(f, ...)
  local ok, value = pcall(f, ...)
  if ok then return value end
  return nil
end

-- The Records card's marks, or nil without Records.lua.
function TrainerCardScreen.recordsView(ctx, card)
  local Records = ctx.Records
  if not Records then return nil end
  local save = card.save or {}
  local env = try(Records.env, card.game) or {}
  local out = TrainerCardScreen.marks(Records, try(Records.compute, save, env), try(Records.compute2, save))
  for _, e in ipairs(out.list2) do
    if e.key == "summit" and e.met then e.star = TrainerCardScreen.summitStar(save) end
  end
  out.fallen = try(Records.memorial, save) or {}
  return out
end

-- The Stats card: the counters, Completion's parts and total.
function TrainerCardScreen.statsView(ctx, card)
  local save = card.save or {}
  local stats = { counters = {}, parts = {}, total = 0 }
  local Counters, Achievements, Options = ctx.Counters, ctx.Achievements, ctx.Options
  if Counters then
    local extras = not Options or try(Options.extrasOn, save) ~= false
    local tier = Achievements and function(key, value, label)
      return try(Achievements.pageValue, save, key, value, label, extras) or value
    end
    stats.counters = TrainerCardScreen.counters(Counters, save, tier)
  end
  local Completion = ctx.Completion
  if Completion then
    local env = try(Completion.env, card.game, ROOT)
    local rows = env and try(Completion.rows, env) or {}
    for _, r in ipairs(rows) do
      stats.parts[#stats.parts + 1] = { key = r.key, label = r.label, done = r.done, all = r.all,
        full = Completion.full(r) }
    end
    stats.total = #rows > 0 and Completion.total(rows) or 0
  end
  return stats
end

-- The rank stars (docs/dev/trainer-card-plan.md, PR 3): the Hall of
-- Fame entered (Records' Champion), the sixteen badges (Records' Badges),
-- the full Pokédex (Records' Pokédex) and Completion at 100% (its total,
-- or the prize already given).
function TrainerCardScreen.rank(view, star100)
  local met = {}
  for _, e in ipairs((view.records or {}).list or {}) do met[e.key] = e.met end
  return {
    hof = met.champion or false, badges = met.badges or false, dex = met.dex or false,
    completion = star100 or ((view.stats or {}).total or 0) >= 100,
  }
end

-- Everything the cards show, read once when the screen opens.
function TrainerCardScreen.view(ctx, card)
  local save = card.save or {}
  local player = save.player or {}
  local view = { screen = "hub", pick = 1, cursor = { row = 1, col = 1 } }
  view.name = player.name or card.defaultName or ""
  view.id = player.id or 0
  view.money = player.money or 0
  view.dex = card:caughtCount()
  local time = save.playTime or {}
  view.hours, view.minutes = time.hours or 0, time.minutes or 0
  local R = ctx.Randomizer
  local seed = R and try(R.seed, save)
  if seed and R.mode(save) ~= "off" then view.seed = R.seedText(seed) end
  local Prizes = ctx.CompletionPrizes
  local star100 = Prizes and try(Prizes.given, save, 100) and true or false
  view.typeColours = (ctx.battleUi or {}).types or {}
  local OrangeGyms = ctx.OrangeGyms
  view.badges = TrainerCardScreen.badgeRows({
    save = save,
    orange = OrangeGyms and try(OrangeGyms.data),
    orangeHas = OrangeGyms and function(key) return OrangeGyms.hasBadge(save, key) end,
  })
  view.records = TrainerCardScreen.recordsView(ctx, card)
  view.stats = TrainerCardScreen.statsView(ctx, card)
  view.rank = TrainerCardScreen.rank(view, star100)
  return view
end

local SCREENS = { "badges", "records", "stats" }

-- One page: the cards are not pages (the old patches count theirs on the class).
function Screen.pages() return 1 end

-- The hub: left and right pick a button, A opens its card, B closes.
function Screen:updateHub(input, view)
  if input:wasPressed("b") or input:wasPressed("start") then
    if self.onClose then self.onClose() end
  elseif input:wasPressed("left") then
    view.pick = view.pick > 1 and view.pick - 1 or #SCREENS
  elseif input:wasPressed("right") then
    view.pick = view.pick < #SCREENS and view.pick + 1 or 1
  elseif input:wasPressed("a") then
    sfx(self, "Sfx_ReadText2")
    view.screen = SCREENS[view.pick]
    view.cursor = { row = 1, col = 1 }
  end
end

-- A card: B back (the memorial to its marks), START closes; the badges'
-- cursor, the memorial and its scroll.
function Screen:updateCard(input, view)
  local screen = view.screen
  if input:wasPressed("b") then
    view.screen = screen == "memorial" and "records" or "hub"
    return
  end
  if input:wasPressed("start") then
    if self.onClose then self.onClose() end
    return
  end
  local count = #((view.records or {}).fallen or {})
  if screen == "records" then
    if input:wasPressed("a") and count > 0 then
      sfx(self, "Sfx_ReadText2")
      view.screen, view.scroll = "memorial", 0
    end
  elseif screen == "memorial" then
    if input:wasPressed("up") then view.scroll = CardView.clampScroll((view.scroll or 0) - 1, count)
    elseif input:wasPressed("down") then view.scroll = CardView.clampScroll((view.scroll or 0) + 1, count) end
  elseif screen == "badges" then
    local counts = {}
    for i, row in ipairs(view.badges.rows) do counts[i] = #row.slots end
    for _, dir in ipairs({ "left", "right", "up", "down" }) do
      if input:wasPressed(dir) then
        view.cursor = CardView.move(view.cursor, counts, dir)
        break
      end
    end
  end
end

function Screen:update(_dt)
  self.frames = (self.frames or 0) + 1
  local input = self.game and self.game.input
  local view = self.cartView
  if not (input and view) then return end
  if view.screen == "hub" then return self:updateHub(input, view) end
  return self:updateCard(input, view)
end

-- An image from the cache, nearest-filtered, or nil.
function Screen:cacheImage(path)
  self.cartImages = self.cartImages or {}
  local cached = self.cartImages[path]
  if cached == nil then
    local ok, image = pcall(function()
      local img = love.graphics.newImage(self.cartCtx.cache:assetPath(path))
      img:setFilter("nearest", "nearest")
      return img
    end)
    cached = ok and image or false
    self.cartImages[path] = cached
  end
  return cached or nil
end

local BLACK = { 0, 0, 0 }

local function withColours(colours, body)
  local GbcPalette = require("src.render.GbcPalette")
  love.graphics.setColor(1, 1, 1, 1)
  if colours and GbcPalette.available() then GbcPalette.with(colours, body) else body() end
end

-- The engine's 5x7 portrait, in its own palette, the white as the paper.
function Screen:drawPortrait(x, y)
  local sheet = self.card
  local image = sheet and sheet:image()
  if not image then return end
  local pal = self:colorsAt(14, 1)
  local colours = pal and { CardView.COL.paper, pal[2], pal[3], pal[4] } or nil
  local wide = self.gfx.portraitWide
  local high = math.floor(self.gfx.portraitTiles / wide)
  withColours(colours, function()
    for row = 0, high - 1 do
      for col = 0, wide - 1 do
        local quad = sheet:quad(row * wide + col)
        if quad then love.graphics.draw(image, quad, x + col * 8, y + row * 8) end
      end
    end
  end)
end

-- A leader's class colours: { panel, light, dark, black }.
function Screen:leaderColours(class)
  local classes = self.cartClasses
  local def = classes and classes[class]
  local pal = def and def.palette
  if not (pal and pal[1] and pal[2]) then
    local pals = self.palettes and self.palettes.trainers
    pal = pals and pals[class]
  end
  if not (pal and pal[1] and pal[2]) then return nil end
  return { CardView.COL.panel, pal[1], pal[2], BLACK }
end

function Screen:drawFace(slot, x, y)
  local G = love.graphics
  local colours = self:leaderColours(slot.class)
  if slot.orange then
    local def = self.cartClasses and self.cartClasses[slot.class]
    local image = def and def.pic and self:cacheImage(def.pic)
    if not image then return end
    local at = slot.facePic or { 12, 0 }
    local quad = G.newQuad(at[1] + 4, at[2], 24, 24, image:getDimensions())
    withColours(colours, function() G.draw(image, quad, x, y) end)
    return
  end
  local label = TrainerCardScreen.faceSheet(slot)
  local record = (self.cartCtx.graphics or {})[label]
  local image = record and record.image and self:cacheImage(record.image)
  if not image then return end
  local row = (slot.face or 1) - 1
  local w, h = image:getDimensions()
  withColours(colours, function()
    -- Tiles 1-9 of the face's row: three across, three down (tile 0 is the
    -- gym's number).
    for t = 1, 9 do
      local quad = G.newQuad(t * 8, row * 8, 8, 8, w, h)
      local cx, cy = (t - 1) % 3, math.floor((t - 1) / 3)
      G.draw(image, quad, x + cx * 8, y + cy * 8)
    end
  end)
end

function Screen:drawBadge(slot, x, y)
  local G = love.graphics
  if slot.orange then
    local OrangeCard = require(ROOT .. "ui.OrangeCard")
    OrangeCard.drawArt(G, OrangeCard.ART[slot.orange], OrangeCard.COLORS[slot.orange], x, y)
    return
  end
  local index = slot.index
  if not index then return end
  local label = index < 8 and "BadgeGFX" or "BadgeGFX2"
  local record = (self.cartCtx.graphics or {})[label]
  local image = record and record.image and self:cacheImage(record.image)
  local pal = ((self.cartCtx.ui or {}).badgeColors or {})[index + 1]
  if not image then return end
  local colours = pal and { CardView.COL.paper, pal[2], pal[3], pal[4] } or nil
  local quad = G.newQuad(0, (index % 8) * 16, 16, 16, image:getDimensions())
  withColours(colours, function() G.draw(image, quad, x, y) end)
end

function Screen:drawPanel()
  local G = love.graphics
  local view = self.cartView
  if not view then return end
  view.colon = math.floor((self.frames or 0) / 32) % 2 == 0
  MonCard.draw(CardView.layout(view), {
    portrait = function(d) self:drawPortrait(d.x, d.y) end,
    face = function(d) self:drawFace(d.slot, d.x, d.y) end,
    badge = function(d) self:drawBadge(d.slot, d.x, d.y) end,
  })
  G.setColor(1, 1, 1, 1)
end

function Screen:draw() self:drawPanel() end

function TrainerCardScreen.new(ctx, game, opts)
  local TrainerCard = require("src.ui.gen2.TrainerCard")
  local self = TrainerCard.new(game, opts)
  local class = setmetatable({ base = TrainerCard }, { __index = TrainerCard })
  for k, v in pairs(Screen) do class[k] = v end
  class.__index = class
  setmetatable(self, class)
  self.cartCtx = ctx
  -- The cache's classes: Polished's palettes and pictures, and the Orange
  -- leaders' classes (OrangeGyms.prepare).
  local data = game and game.data or {}
  local trainers = (ctx.trainers and ctx.trainers.classes and ctx.trainers) or data.gen2Trainers or data.trainers
  self.cartClasses = trainers and trainers.classes
  self.cartView = TrainerCardScreen.view(ctx, self)
  return self
end

TrainerCardScreen.Screen = Screen

-- Registers the screen.  `deps`: the runtime modules the cards read
-- (Records, Counters, Completion, CompletionPrizes, Achievements, Options,
-- OrangeGyms, Randomizer).
function TrainerCardScreen.apply(mod, cache, Log, deps)
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  local ctx = { cache = cache }
  ctx.ui = load("summary_ui") or {}
  ctx.battleUi = load("battle_ui") or {}
  ctx.graphics = (load("menu_gfx") or {}).graphics or {}
  ctx.trainers = load("trainers") or {}
  for k, v in pairs(deps or {}) do ctx[k] = v end
  mod.content.screens:register("Gen2TrainerCard", {
    new = function(game, opts) return TrainerCardScreen.new(ctx, game, opts) end,
  })
  if Log then Log.say("trainer card: the cart's (licence, Badges, Records, Stats)") end
  return true
end

return TrainerCardScreen
