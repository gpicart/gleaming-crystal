-- Polished's play style screen (SetInitialOptions, engine/menus/
-- init_options.asm), drawn as the cart's OPTIONS screens
-- (docs/dev/options-plan.md, PR 2).
--
-- A new game shows it before Elm's speech: the ROM's _InitialOptionsText
-- in a text box, then the rows in one scrolling list (ui/OptionsView.lua):
-- the label at the left, the value at the right, an orange dot when it is
-- not the default, a short description in the footer with "SELECT: more"
-- at its right.  Up and down move (wrapping), left, right and A change the
-- value, SELECT prints the row's long description in the text box, START
-- or B leave with SFX_TRANSACTION.
--
-- The rows are the ones that do something in the cart (Options.rowsFor
-- "start"): Polished's Natures, EV gain, Experience gain and Perfect stats,
-- with the ROM's labels, values and long descriptions, then the cart's own.
local MODULE = ...
local function OptionsView() return require((MODULE:gsub("PlayStyle$", "OptionsView"))) end
local function Randomizer() return require((MODULE:gsub("ui%.PlayStyle$", "Randomizer"))) end
local function Starter() return require((MODULE:gsub("ui%.PlayStyle$", "Starter"))) end
local function StarterList() return require((MODULE:gsub("PlayStyle$", "StarterList"))) end

local PlayStyle = {}
PlayStyle.__index = PlayStyle
PlayStyle.isOpaque = true

PlayStyle.TITLE = "Play style"
PlayStyle.MORE = "SELECT: more"

-- The footer's short descriptions where the OPTIONS pages' do not fit this
-- screen: Polished's four rows (theirs are the ROM's long ones), the seed,
-- and the rows set here once (the pages say "Set at New Game").
PlayStyle.SHORT = {
  natures = "Natures raise one stat and lower another.",
  evs = "EVs: up to 510 in all, no cap, or none.",
  exp = "Old: the classic EXP. New: by the level gap.",
  perfectStats = "Every Pokémon with perfect stats.",
  seed = "The randomizer's seed. A: edit it.",
  nuzlocke = "One catch a route. A fainted mon is gone.",
  randomizer = "Shuffled wild Pokémon, or all of them.",
  starter = "Elm's three, or any first Pokémon.",
  challenge = "A rule for the whole run.",
  challengeType = "Monotype's type.",
}

-- The cart's rows' descriptions (Polished's have the ROM's).
PlayStyle.CART_TEXT = {
  difficulty = "Normal: Polished's\ntrainers.\fHard: sharper\nteams, items and\vAI. Bosses with\vmore EVs and DVs.\fUltra: Hard, and\nbosses 2 levels\vover you, maxed.\vEvery trainer\vwith 3 or more.{PROMPT}",
  expShare = "Who gets EXP.\fHeld: the Exp.\nShare item.\fGen 6: the whole\nteam, the rest at\vhalf.\fReduced: the rest\nat a quarter.{PROMPT}",
  expRate = "How much EXP.\nmons get.\f100% is Polished's\nrate.{PROMPT}",
  levelScaling = "Trainers' levels\nmatch your team's.\fHard and Ultra\nstart on All.{PROMPT}",
  wildScaling = "Wild mons' levels\nmatch your team's.{PROMPT}",
  scaleFrom = "Scaling reads your\nparty's top three,\for your party and\nboxes.{PROMPT}",
  extras = "Gleaming's extras\nthat find you:\frivals, the house,\nheists, missions,\vweather and\voutbreaks.{PROMPT}",
  nuzlocke = "One catch a map.\fA fainted mon is\ngone for good.{PROMPT}",
  randomizer = "Wild: the wild\nmons are mixed.\fAll: the starters\nand trainers too.{PROMPT}",
  challenge = "Monotype: one\ntype only.\fSolo: one Pokémon\nfights.\fNo Items: no bag\nin trainer fights.\fHardcore: Nuzlocke\nand level cap,\vno items, SET.\fInverse: every\nbattle on the\vinverse chart.{PROMPT}",
  challengeType = "The type of every\nPokémon you catch.{PROMPT}",
  seed = "The same seed is\nthe same mix.\fA: edit it.\nLeft/Right: new.{PROMPT}",
  starter = "Classic: Elm's\nthree.\fAny: A picks a\nfirst stage that\fevolves, not a\nlegend or baby.{PROMPT}",
}

-- LEVEL SCALING's default follows DIFFICULTY on this screen
-- (docs/dev/ai-trainers-difficulty-plan.md, PR 5): All on Hard and Ultra,
-- Off on Normal.  Picking a DIFFICULTY moves the row there until the
-- player sets LEVEL SCALING here by hand; then it stays the player's.
PlayStyle.LEVEL_SCALING_FOR = { normal = "off", hard = "all", ultra = "all" }

-- A row's default on this screen (LEVEL SCALING's by DIFFICULTY).
function PlayStyle.defaultOf(save, Options, key)
  if key == "levelScaling" then
    local follow = PlayStyle.LEVEL_SCALING_FOR[Options.get(save, "difficulty")]
    if follow then return follow end
  end
  return Options.default(key)
end

-- The ROM's description of each Polished row (title.lua initOptions.texts).
PlayStyle.ROM_TEXT_KEY = { natures = "Natures", evs = "EVs", exp = "Experience", perfectStats = "PerfectIVs" }

-- One page with every row: the list scrolls (options plan, decision 12);
-- the page structure stays for the drivers that look for a row.
function PlayStyle.pages(rows)
  local page = {}
  for i, row in ipairs(rows) do page[i] = { row = row } end
  return { page }
end

-- InitialOptionsControl: down from the last slot to the first, up from the
-- first to the last, a blank slot skipped.
function PlayStyle.moveCursor(page, index, delta)
  local n = #page
  local i = index
  for _ = 1, n do
    i = (i - 1 + delta) % n + 1
    if page[i] and not page[i].blank then return i end
  end
  return index
end

-- A text's boxes, two lines each: "\f" (para) starts a new box, "\n" goes
-- to the second line, "\v" (cont) scrolls the second line up.
function PlayStyle.boxes(text)
  text = tostring(text or ""):gsub("{PROMPT}", ""):gsub("{DONE}", ""):gsub("@", "")
  text = text:gsub("\012", "\f"):gsub("\011", "\v")
  local out = {}
  for para in (text .. "\f"):gmatch("(.-)\f") do
    local lines = {}
    for piece, sep in (para .. "\0"):gmatch("([^\n\v%z]*)([\n\v%z])") do
      lines[#lines + 1] = { text = piece, cont = sep == "\v" }
    end
    local first, second = lines[1] and lines[1].text or "", nil
    local i = 2
    -- Each line after the second scrolls: a new box with the previous
    -- second line on top.
    while i <= #lines do
      local line = lines[i]
      if second == nil then
        second = line.text
      else
        out[#out + 1] = { first, second }
        first, second = second, line.text
      end
      i = i + 1
    end
    if first ~= "" or second then out[#out + 1] = { first, second or "" } end
  end
  return out
end

function PlayStyle:wantsFillScale() return true end
function PlayStyle:drawsWidescreen() return true end

function PlayStyle.new(game, opts)
  local self = setmetatable({}, PlayStyle)
  self.game = game
  self.opts = opts
  self.Options = opts.Options
  self.save = opts.save
  self.ui = opts.ui or {}
  self:rebuild()
  self.page, self.index = 1, 1
  -- What ui/OptionsView.lua reads of a screen (with visible and describeRow).
  self.sub, self.cartTitle, self.cartTileId, self.footerRight = true, PlayStyle.TITLE, "gleaming.modes", PlayStyle.MORE
  self.dirty = true
  -- The ROM's _InitialOptionsText (NewGame passes it); the cache has it.
  self:say(opts.introText or "{PROMPT}")
  return self
end

-- The rows for the save as it stands: SEED shows while RANDOMIZER is not
-- Off.
function PlayStyle:rebuild()
  local rows = Randomizer().startRows(self.Options.rowsFor("start", self.save or {}), self.save)
  self.pages = PlayStyle.pages(rows)
  self.page = 1
  if self.index and self.index > #self.pages[1] then self.index = #self.pages[1] end
end

-- The rows, for ui/OptionsView.lua.
function PlayStyle:visible()
  local out = {}
  for i, slot in ipairs(self.pages[1]) do out[i] = slot.row end
  return out
end

-- A row as the OPTIONS screens draw it: the value as this screen prints
-- it, the dot against the default, the short description; STARTER is
-- locked while RANDOMIZER All forces it.
function PlayStyle:describeRow(row)
  local Options = self.Options
  local out = { label = row.label, kind = "value", desc = PlayStyle.SHORT[row.key] or Options.DESC[row.key] }
  if row.custom then
    out.text = self.editing and table.concat(self.editing.digits) or self:valueOf(row)
    out.desc = PlayStyle.SHORT.seed
    return out
  end
  local value = Options.get(self.save, row.key)
  out.desc = PlayStyle.SHORT[row.key] or Options.describe(row.key, value)
  out.text = self:valueOf(row)
  out.changed = value ~= PlayStyle.defaultOf(self.save, Options, row.key)
  if Options.locked(self.save, row.key) then out.kind = "locked"
  elseif (out.text == "On" or out.text == "Off") and #(Options.BY_KEY[row.key].values or {}) == 2 then
    out.kind, out.on = "switch", out.text == "On"
  end
  return out
end

-- A row's value as printed.
function PlayStyle:valueOf(row)
  if row.custom then return Randomizer().seedText(Randomizer().seed(self.save)) end
  -- STARTER on Any shows the species picked.
  if row.key == "starter" and self.Options.get(self.save, "starter") == "any" then
    local id = Starter().chosen(self.save)
    local st = self.opts.starter
    local def = id and st and st.listCtx and st.listCtx.pokemon[id]
    if def and def.name then return def.name end
  end
  return self.Options.showValue(row.key, self.Options.get(self.save, row.key))
end

-- The SEED row's editor: LEFT and RIGHT pick a digit, UP and DOWN change
-- it, A, B or START end.
function PlayStyle:editSeed(input)
  local e = self.editing
  local digits = e.digits
  if input:wasPressed("a") or input:wasPressed("b") or input:wasPressed("start") then
    Randomizer().setSeed(self.save, tonumber(table.concat(digits)))
    self.editing = nil
  elseif input:wasPressed("left") then e.at = math.max(1, e.at - 1)
  elseif input:wasPressed("right") then e.at = math.min(#digits, e.at + 1)
  elseif input:wasPressed("up") then digits[e.at] = (digits[e.at] + 1) % 10
  elseif input:wasPressed("down") then digits[e.at] = (digits[e.at] + 9) % 10
  else return end
  self.dirty = true
end

function PlayStyle:say(text)
  self.message = PlayStyle.boxes(text)
  self.messageAt = 1
end

function PlayStyle:slot()
  return self.pages[self.page][self.index]
end

function PlayStyle:description(slot)
  local texts = self.ui.texts or {}
  if slot.next then return texts.NextPage or "Go to the next\npage.{PROMPT}" end
  if slot.previous then return texts.PrevPage or "Go to the previous\npage.{PROMPT}" end
  if not slot.row then return nil end
  local key = PlayStyle.ROM_TEXT_KEY[slot.row.key]
  if key and texts[key] then return texts[key] end
  return PlayStyle.CART_TEXT[slot.row.key]
end

function PlayStyle:leave()
  local data = self.game and self.game.data
  pcall(function() require("src.core.Sound").play(data, "Sfx_Transaction") end)
  if self.opts.onDone then self.opts.onDone() end
end

function PlayStyle:update(_dt)
  local input = self.game and self.game.input
  if not input then return end
  if self.editing then return self:editSeed(input) end
  if self.message then
    if input:wasPressed("a") or input:wasPressed("b") then
      self.messageAt = self.messageAt + 1
      if self.messageAt > #self.message then self.message = nil end
      self.dirty = true
    end
    return
  end
  if input:wasPressed("select") then
    local text = self:description(self:slot())
    if text then self:say(text) end
    self.dirty = true
    return
  end
  if input:wasPressed("start") or input:wasPressed("b") then
    return self:leave()
  end
  local page = self.pages[self.page]
  if input:wasPressed("up") then
    self.index = PlayStyle.moveCursor(page, self.index, -1)
    self.dirty = true
    return
  elseif input:wasPressed("down") then
    self.index = PlayStyle.moveCursor(page, self.index, 1)
    self.dirty = true
    return
  end
  local delta
  if input:wasPressed("left") then delta = -1
  elseif input:wasPressed("right") or input:wasPressed("a") then delta = 1 end
  if not delta then return end
  local slot = self:slot()
  if slot.next then
    self.page = math.min(#self.pages, self.page + 1)
  elseif slot.previous then
    self.page = math.max(1, self.page - 1)
  elseif slot.row and slot.row.custom then
    if input:wasPressed("a") then
      local digits = {}
      for ch in Randomizer().seedText(Randomizer().seed(self.save)):gmatch("%d") do
        digits[#digits + 1] = tonumber(ch)
      end
      self.editing = { digits = digits, at = 1 }
    else
      Randomizer().setSeed(self.save, Randomizer().roll())
    end
  elseif slot.row and slot.row.key == "starter" then
    self:stepStarter(input:wasPressed("a"))
  elseif slot.row then
    self.Options.step(self.save, slot.row.key, delta)
    if slot.row.key == "randomizer" or slot.row.key == "challenge" then self:rebuild() end
    if slot.row.key == "levelScaling" then self.levelScalingSet = true end
    if slot.row.key == "difficulty" and not self.levelScalingSet then
      self.Options.set(self.save, "levelScaling", PlayStyle.defaultOf(self.save, self.Options, "levelScaling"))
    end
  end
  self.dirty = true
end

-- STARTER.  Left and right switch Classic and Any; A on
-- Any (or a switch to Any with no species yet) opens the list; B there
-- keeps what was (Classic when nothing was picked).  Forced to Classic
-- under RANDOMIZER All, it does not move.
function PlayStyle:stepStarter(pressedA)
  local Options, save = self.Options, self.save
  if Options.locked(save, "starter") then return end
  local value = Options.get(save, "starter")
  if not pressedA then
    if value == "any" then Options.set(save, "starter", "classic") return end
    Options.set(save, "starter", "any")
    if Starter().chosen(save) then return end
  end
  self:openStarterList()
end

function PlayStyle:openStarterList()
  local st = self.opts.starter
  if not (st and st.list and #st.list > 0 and self.game and self.game.stack) then return end
  local Options, save = self.Options, self.save
  local list
  list = StarterList().new(st.listCtx, self.game, {
    species = st.list, current = Starter().chosen(save),
    onChoose = function(id)
      save[Starter().KEY] = id
      Options.set(save, "starter", "any")
      if self.game.stack:top() == list then self.game.stack:pop() end
      self.dirty = true
    end,
    onCancel = function()
      if not Starter().chosen(save) then Options.set(save, "starter", "classic") end
      if self.game.stack:top() == list then self.game.stack:pop() end
      self.dirty = true
    end,
  })
  self.game.stack:push(list)
end

-- The rows as the OPTIONS screens (ui/OptionsView.lua), the seed's digit
-- being edited underlined, and the text box over the footer while a text
-- is up (the intro, SELECT's description).
function PlayStyle:drawPanel()
  local G = love.graphics
  self.dirty = false
  local View = OptionsView()
  local model = View.draw(self)
  if self.editing then
    for _, item in ipairs(model.items) do
      if item.row and item.row.custom then
        local SmallFont = require((MODULE:gsub("PlayStyle$", "SmallFont")))
        local text = item.text
        local right = View.RIGHT - 6
        local x = right - SmallFont.width(text) + SmallFont.width(text:sub(1, self.editing.at - 1))
          + (self.editing.at > 1 and SmallFont.SPACING or 0)
        local w = SmallFont.width(text:sub(self.editing.at, self.editing.at))
        G.setColor(248 / 255, 128 / 255, 16 / 255, 1)
        G.rectangle("fill", x, item.y + item.h - 3, w, 1)
      end
    end
  end
  if self.message then
    local Chrome = require("src.ui.gen2.Chrome")
    local box = self.message[self.messageAt] or { "", "" }
    Chrome.textbox(0, 12, 18, 4)
    Chrome.print(box[1] or "", 1, 14)
    Chrome.print(box[2] or "", 1, 16)
  end
  G.setColor(1, 1, 1, 1)
end

function PlayStyle:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function PlayStyle:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

-- The new game's beat, before Elm's speech (NewGame.steps).
function PlayStyle.run(speech, ctx, done)
  local game = speech and speech.game
  local save = game and game.save
  if not (game and game.stack and save) then return done() end
  speech.busy = true
  -- SetInitialOptions fades the music out (wMusicFade, MUSIC_NONE); Elm's
  -- speech starts its own after.
  if speech.silenceMusic then pcall(speech.silenceMusic, speech) end
  local screen
  screen = PlayStyle.new(game, {
    Options = ctx.Options, save = save, ui = ctx.ui, cache = ctx.cache,
    introText = ctx.introText, starter = ctx.starter,
    onDone = function()
      if game.stack:top() == screen then game.stack:pop() end
      speech.busy = false
      done()
    end,
  })
  game.stack:push(screen)
  return screen
end

-- What the screen reads from the cache, gathered once.
function PlayStyle.context(cache, Options)
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  local title = load("title") or {}
  local init = title.initOptions or {}
  local font = load("font") or {}
  local graphics = (load("menu_gfx") or {}).graphics or {}
  local tiles = graphics["OptionsShared_LoadEdgeTiles.BGTiles"]
  local romText = load("rom_text") or {}
  -- ANY STARTER's list.
  local listCtx = StarterList().context(cache)
  PlayStyle.lastContext = {
    Options = Options, cache = cache,
    starter = { list = Starter().list(listCtx.pokemon), listCtx = listCtx },
    introText = romText._InitialOptionsText,
    ui = {
      colors = init.colors, texts = init.texts or {},
      charmap = font.charmap, fontImage = font.image, fontPerRow = font.glyphsPerRow,
      tiles = tiles and tiles.image,
    },
  }
  return PlayStyle.lastContext
end

return PlayStyle
