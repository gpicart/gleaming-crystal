-- The speaker's name on a tab over the text box, and the picked row of a
-- yes/no box highlighted (docs/dev/text-box-plan.md, PR 2).
--
-- The ROM does not say who speaks.  Two things do:
--   * 616 of its 6914 texts start with a name and a colon ("Lyra: ",
--     "Prof.Oak: ", "{PLAYER}: "), and some change speaker at a paragraph.
--     A wrap of TextBox.new takes the name off the text (so the line is just
--     shorter: nothing re-flows, the texts are broken by hand) and keeps it
--     on the box, page by page.
--   * A trainer's lines: the script VM's `trainertext` arms the tab with
--     the trainer's class and name for the box it opens, as ItemIcon arms an
--     icon.
--   * The story's people (docs/dev/text-box-plan.md, "Story speakers"): a
--     table of text keys, SpeakerNames.lua for Polished's texts (made by
--     tools/speaker_table.lua) and SpeakerTab.register for the cart's own
--     (Cap and Laser, the Orange leaders, the leaders' rematches); a wrap of
--     the VM's showText arms the tab with the name for the box the text
--     opens.  A line shown without a key (Vm:showRaw) is armed by its caller
--     with SpeakerTab.as.
-- Everyone else gets no tab.  The tab shows with any FRAME.
local Patch = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local here = ((...) or "cart.runtime.ui.SpeakerTab"):match("^(.-)[^%.]+$")
local SmallFont = require(here .. "SmallFont")

local SpeakerTab = {}

SpeakerTab.BAR = { 32, 36, 56 }
SpeakerTab.TEXT = { 248, 248, 248 }
SpeakerTab.HIGHLIGHT = { 255, 232, 160 }
SpeakerTab.HEIGHT = 12
SpeakerTab.X = 7      -- from the box's left edge
SpeakerTab.LIFT = 5   -- how far above the box's top edge it starts
SpeakerTab.PAD = 5    -- the name's margin inside the tab
SpeakerTab.CORNER = { 2, 1 }
-- The longest name the tab holds: the box's width less the tab's margins.
SpeakerTab.MAX_WIDTH = 160 - 2 * SpeakerTab.X - 2 * SpeakerTab.PAD

-- Prefixes that are not people, from a sweep of every text of 3.2.3
-- (tests/polished_cart_speakertab_test.lua lists what the sweep finds):
-- the Week's day lists, the gyms' signs ("Leader: Morty"), the Battle
-- Tower's streak, a diary's pages.  A prefix with a digit (the store's "1F: ") never counts.
SpeakerTab.DENY = {
  Monday = true, Tuesday = true, Wednesday = true, Thursday = true,
  Friday = true, Saturday = true, Sunday = true,
  Leader = true, Streak = true, Record = true, Diary = true,
}

SpeakerTab.armed = nil

-- Text key -> who says it ("Lyra", "{RIVAL}"): SpeakerNames.lua, and the
-- cart's own lines through SpeakerTab.register.
local okNames, storyNames = pcall(require, here .. "SpeakerNames")
SpeakerTab.byKey = {}
if okNames and type(storyNames) == "table" then
  for k, v in pairs(storyNames) do SpeakerTab.byKey[k] = v end
end

function SpeakerTab.register(key, name)
  if key ~= nil and type(name) == "string" and name ~= "" then SpeakerTab.byKey[key] = name end
end

-- fn(...) with the tab armed with `name` for the box it opens (a line shown
-- through Vm:showRaw, which has no key).  An armed name already there wins.
function SpeakerTab.as(name, fn, ...)
  if not name or SpeakerTab.armed then return fn(...) end
  SpeakerTab.armed = name
  local a, b, c = fn(...)
  if SpeakerTab.armed == name then SpeakerTab.armed = nil end
  return a, b, c
end

-- ------------------------------------------------------------ pure parts

-- The name a paragraph starts with, and the paragraph without it; or nil.
-- A name is the player's or the rival's token, or a capital and up to 13
-- more of letters, '.', ''', '&', 'é' and single spaces.
function SpeakerTab.split(paragraph)
  if type(paragraph) ~= "string" then return nil end
  local token, rest = paragraph:match("^({PLAYER}): (.*)$")
  if not token then token, rest = paragraph:match("^({RIVAL}): (.*)$") end
  if token then return token, rest end
  local name
  name, rest = paragraph:match("^(%u[^:\n\v\f{}]-): (.*)$")
  if not name then return nil end
  if #name > 16 or name:find("%d") or name:find("  ", 1, true) or SpeakerTab.DENY[name] then return nil end
  -- Letters, '.', ''', '&', spaces and UTF-8 bytes (é) only.
  if name:find("[^%a%.'& \128-\255]") then return nil end
  if name:find(" $") then return nil end
  -- Every word a capital ("Amy & Mimi", not a sign's "Best floor"), and no
  -- number after the colon (a record: "Wins: 2", "Streak: {NUM} wins").
  for word in name:gmatch("[^ ]+") do
    if word ~= "&" and not word:find("^%u") then return nil end
  end
  if rest:find("^%d") or rest:find("^{NUM") then return nil end
  return name, rest
end

-- `text` with the names taken off every paragraph that starts with one:
-- the text, and a list with each paragraph's name (or false), in order.
function SpeakerTab.parse(text)
  if type(text) ~= "string" then return text, {} end
  local out, names = {}, {}
  local any = false
  for paragraph in (text .. "\f"):gmatch("(.-)\f") do
    local name, rest = SpeakerTab.split(paragraph)
    if name then any = true end
    out[#out + 1] = name and rest or paragraph
    names[#names + 1] = name or false
  end
  if not any then return text, names end
  return table.concat(out, "\f"), names
end

-- A trainer's tab: "Youngster Joey".  Either part may be missing.
function SpeakerTab.trainerName(className, name)
  local parts = {}
  for _, p in ipairs({ className, name }) do
    p = p and tostring(p):gsub("<PK><MN>", "PKMN"):gsub("<PKMN>", "PKMN"):gsub("^%s+", ""):gsub("%s+$", "")
    if p and p ~= "" and p ~= "?" then parts[#parts + 1] = p end
  end
  if #parts == 0 then return nil end
  return table.concat(parts, " ")
end

-- The tab's rectangle for a box at tile (tx, ty) and a name `width` pixels
-- wide: x, y, w, h.
function SpeakerTab.rect(tx, ty, width)
  return tx * 8 + SpeakerTab.X, ty * 8 - SpeakerTab.LIFT, width + 2 * SpeakerTab.PAD, SpeakerTab.HEIGHT
end

-- The yes/no highlight for a choice box at tile (tx, ty, tw), on the row
-- `row` tiles down: x, y, w, h.
function SpeakerTab.highlightRect(tx, ty, tw, row)
  return tx * 8 + 5, (ty + row) * 8 - 2, tw * 8 - 12, 12
end

-- ------------------------------------------------------------ LOVE

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

local function rounded(x, y, w, h, insets)
  local n = #insets
  for r = 1, n do
    local i = insets[r]
    love.graphics.rectangle("fill", x + i, y + r - 1, w - 2 * i, 1)
    love.graphics.rectangle("fill", x + i, y + h - r, w - 2 * i, 1)
  end
  love.graphics.rectangle("fill", x, y + n, w, h - 2 * n)
end
SpeakerTab.rounded = rounded

-- The name shown over `box` now (its page), or nil.
function SpeakerTab.current(box)
  local at = box.cartSpeakerAt
  if at then
    local name = at[box.pageIndex or 1]
    if name then return name end
    return nil
  end
  return box.cartSpeaker
end

local warned = {}
function SpeakerTab.draw(box, name)
  local text = SmallFont.fit(name, SpeakerTab.MAX_WIDTH)
  if text ~= name and not warned[name] then
    warned[name] = true
    if SpeakerTab.log then SpeakerTab.log("speaker tab: %q cut to %q", name, text) end
  end
  local x, y, w, h = SpeakerTab.rect(box.boxTx or 0, box.boxTy or 12, SmallFont.width(text))
  local G = love.graphics
  local shader = G.getShader and G.getShader() or nil
  if shader then G.setShader() end
  setColour(SpeakerTab.BAR)
  rounded(x, y, w, h, SpeakerTab.CORNER)
  SmallFont.print(text, x + SpeakerTab.PAD, y + 2, SpeakerTab.TEXT)
  if shader then G.setShader(shader) end
  G.setColor(1, 1, 1, 1)
end

-- ------------------------------------------------------------ the patches

-- The names of each page of `box` from its paragraphs' names: a paragraph
-- may fill more than one page.
local function pageNames(TextBox, game, box, paragraphs, names)
  local at, page = {}, 0
  for i, paragraph in ipairs(paragraphs) do
    local ok, pages = pcall(TextBox.paginate, TextBox.strip(TextBox.substitute(game, paragraph)), box.maxCols)
    local n = ok and type(pages) == "table" and math.max(#pages, 1) or 1
    for _ = 1, n do
      page = page + 1
      at[page] = names[i] or false
    end
  end
  return at
end

function SpeakerTab.patch(TextBox, ChoiceBox, Font)
  local new = Patch.original(TextBox, "new")
  Patch.wrap(TextBox, "new", function(game, text, onDone, opts, ...)
    local armed = SpeakerTab.armed
    SpeakerTab.armed = nil
    local stripped, names = SpeakerTab.parse(text)
    local box = new(game, stripped, onDone, opts, ...)
    if type(box) ~= "table" then return box end
    local any = false
    for _, n in ipairs(names) do if n then any = true end end
    if any then
      local resolved = {}
      for i, n in ipairs(names) do
        resolved[i] = n and TextBox.substitute(game, n) or false
      end
      local paragraphs = {}
      for p in (stripped .. "\f"):gmatch("(.-)\f") do paragraphs[#paragraphs + 1] = p end
      if #paragraphs == 1 then
        box.cartSpeaker = resolved[1]
      else
        box.cartSpeakerAt = pageNames(TextBox, game, box, paragraphs, resolved)
      end
    elseif armed then
      if armed:find("{", 1, true) then
        local ok, sub = pcall(TextBox.substitute, game, armed)
        if ok and type(sub) == "string" then armed = sub end
      end
      box.cartSpeaker = armed
    end
    return box
  end)
  local draw = Patch.original(TextBox, "draw")
  Patch.wrap(TextBox, "draw", function(self, ...)
    local a, b = draw(self, ...)
    local name = SpeakerTab.current(self)
    if name then
      local UIVisibility = require("src.battle.UIVisibility")
      if UIVisibility.bottomVisible(self, true) then pcall(SpeakerTab.draw, self, name) end
    end
    return a, b
  end)
  -- The highlight goes between the box and its labels: ChoiceBox.draw draws
  -- its box first, so the highlight rides on that Font.drawBox call.
  local drawBox = Patch.original(Font, "drawBox")
  Patch.wrap(Font, "drawBox", function(...)
    local after = SpeakerTab.afterBox
    SpeakerTab.afterBox = nil
    local a, b = drawBox(...)
    if after then pcall(after) end
    return a, b
  end)
  local choiceDraw = Patch.original(ChoiceBox, "draw")
  Patch.wrap(ChoiceBox, "draw", function(self, ...)
    local row = (self.firstItem or 1) + ((self.index == 1) and 0 or 2)
    SpeakerTab.afterBox = function()
      local x, y, w, h = SpeakerTab.highlightRect(self.tx, self.ty, self.tw, row)
      local G = love.graphics
      local r, g, b, al = G.getColor()
      local shader = G.getShader and G.getShader() or nil
      if shader then G.setShader() end
      setColour(SpeakerTab.HIGHLIGHT)
      rounded(x, y, w, h, SpeakerTab.CORNER)
      if shader then G.setShader(shader) end
      G.setColor(r, g, b, al)
    end
    local ok, a, b = pcall(choiceDraw, self, ...)
    SpeakerTab.afterBox = nil
    if not ok then error(a, 0) end
    return a, b
  end)
end

-- The story's people: the VM's showText arms the tab with the name of the
-- text it shows, unless something armed it already (a trainer's line).
function SpeakerTab.patchVm(Vm)
  local showText = Patch.original(Vm, "showText")
  Patch.wrap(Vm, "showText", function(self, textKey, ...)
    local name = textKey ~= nil and SpeakerTab.byKey[textKey] or nil
    if not name or SpeakerTab.armed then return showText(self, textKey, ...) end
    SpeakerTab.armed = name
    local a, b = showText(self, textKey, ...)
    if SpeakerTab.armed == name then SpeakerTab.armed = nil end
    return a, b
  end)
end

-- The trainer the VM is talking to, by name.
function SpeakerTab.trainerOf(vm, game)
  local obj = vm and vm.trainerObject
  if type(obj) ~= "table" or not obj.class then return nil end
  local TrainerHouse = require("src.world.gen2.TrainerHouse")
  local data = game and game.data
  local ok, record = pcall(TrainerHouse.lookup, data and data.trainers, game and game.save, obj.class, obj.member)
  if not (ok and record) then return nil end
  local name = SpeakerTab.trainerName(record.className, record.name)
  if name and game then
    local TextBox = require("src.render.TextBox")
    local okS, s = pcall(TextBox.substitute, game, name)
    if okS and type(s) == "string" then name = s end
  end
  return name
end

function SpeakerTab.apply(mod, Log)
  SpeakerTab.log = Log and Log.say
  SpeakerTab.patch(require("src.render.TextBox"), require("src.ui.ChoiceBox"), require("src.render.Font"))
  SpeakerTab.patchVm(require("src.script.gen2.Vm"))
  mod.hooks:wrap("script.command", function(nextFn, scriptCtx, op, args, cmd)
    if op ~= "trainertext" then return nextFn(scriptCtx, op, args, cmd) end
    local vm = scriptCtx and scriptCtx.vm
    local name = SpeakerTab.trainerOf(vm, mod.game)
    SpeakerTab.armed = name
    local a, b, c = nextFn(scriptCtx, op, args, cmd)
    if SpeakerTab.armed == name then SpeakerTab.armed = nil end
    return a, b, c
  end, HookOrder.of("script.command", "SpeakerTab"))
  if Log then
    local n = 0
    for _ in pairs(SpeakerTab.byKey) do n = n + 1 end
    Log.say("speaker tab: names from the texts' prefixes, the trainers and %d story texts, the yes/no highlight", n)
  end
end

return SpeakerTab
