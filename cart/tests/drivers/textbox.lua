-- The text box as a card (docs/dev/text-box-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/textbox.lua
--
-- 1. FRAME is "Gleaming" (0) after the cart's first boot, and OPTIONS'
--    FRAME row cycles Gleaming, Type 1 ... Type 8.
-- 2. Shots on the card: a line with the "more" arrow, a plain last page,
--    a yes/no question, a mart, the party screen (a tile screen), OPTIONS,
--    a wild battle's menu and a message.
-- 3. The same dialogue and party screen on Polished's frame 1.
--
-- Stand-ins, all logged: the texts are pushed by hand, the party is lent.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local TextBox = require("src.render.TextBox")
local Font = require("src.render.Font")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(name)
  for key, mod in pairs(package.loaded) do
    if type(key) == "string" and key:find("ui%." .. name .. "$") and type(mod) == "table" then return mod end
  end
  return nil
end

local function martScene(game, world)
  -- A mart.
  local MartMenu = require("src.ui.gen2.MartMenu")
  local mart = MartMenu.new(game, { martId = 1, onClose = function() game.stack:pop() end })
  game.stack:push(mart)
  L.U.wait(30)
  L.U.still(game, L.out .. "/textbox-card-mart.png")
  L.U.tap(game, "a"); L.U.wait(30)
  L.U.still(game, L.out .. "/textbox-card-mart-buy.png")
  for _ = 1, 10 do
    if game.stack:top() ~= mart and not (game.stack:top() or {}).isTextBox then break end
    L.U.tap(game, "b"); L.U.wait(10)
  end
  for _ = 1, 10 do
    local top = game.stack:top()
    if top == nil or top == world or (top.isTextBox == nil and top ~= mart and not top.martType) then break end
    L.U.tap(game, "b"); L.U.wait(10)
  end
  L.U.wait(10)
end

local function battleScene(game, world)
  -- A wild battle: the menu, then a message.
  local wild = Mon.new(game.data, "PIDGEY", 3, { wild = true })
  wild.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
  L.check(world:startBattle({ wild = wild }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  L.U.wait(110)
  L.U.still(game, L.out .. "/textbox-card-battle-message.png")
  L.waitFor("the battle menu", function()
    if screen.phase == "menu" then return true end
    L.U.tap(game, "a")
    return false
  end, 2500)
  L.U.wait(20)
  L.U.still(game, L.out .. "/textbox-card-battle-menu.png")
  L.U.tap(game, "a"); L.U.wait(20)
  L.U.still(game, L.out .. "/textbox-card-battle-moves.png")
  L.U.tap(game, "b"); L.U.wait(10)
  -- Run.
  L.U.tap(game, "right"); L.U.wait(4); L.U.tap(game, "down"); L.U.wait(4); L.U.tap(game, "a")
  L.waitFor("the battle's end", function()
    local top = game.stack:top()
    if top and top.battle then L.U.tap(game, "a") return false end
    return true
  end, 2500)
  L.U.wait(30)
end

local function speakerScenes(game)
  local SpeakerTab = cartModule("SpeakerTab")
  L.check(SpeakerTab ~= nil, "the cart's SpeakerTab is loaded")
  local function show(text, shot, armed)
    SpeakerTab.armed = armed
    local done = false
    local box = TextBox.new(game, text, function() done = true end)
    game.stack:push(box)
    L.waitFor("the text", function() return box.waiting or box.done end, 400)
    L.U.wait(4)
    if shot then L.U.still(game, ("%s/textbox-%s.png"):format(L.out, shot)) end
    return box, function()
      for _ = 1, 40 do
        if done then return end
        L.U.tap(game, "a"); L.U.wait(4)
      end
    end
  end
  -- The player's own token, and a speaker change at a paragraph.
  local box, close = show("{PLAYER}: Hi! Do\nyou like it?\fBill: Uh, no, I\njust asked you.", "speaker-player")
  local player = game.save.player and game.save.player.name
  L.check(box.cartSpeakerAt and box.cartSpeakerAt[1] == player and box.cartSpeakerAt[2] == "Bill",
    "the player's name, then Bill (%s)", tostring(box.cartSpeakerAt and box.cartSpeakerAt[1]))
  L.U.tap(game, "a"); L.U.wait(30)
  L.U.still(game, L.out .. "/textbox-speaker-change.png")
  close()
  -- A plain line: no tab.
  box, close = show("This is a sign.", "speaker-none")
  L.check(SpeakerTab.current(box) == nil, "a plain line has no tab")
  close()
  -- A gym's sign: "Leader: Morty" is not a person.
  box, close = show("Ecruteak City\nGym\fLeader: Morty\fThe Mystic Seer", nil)
  L.check(not (box.cartSpeakerAt and box.cartSpeakerAt[2]), "a gym sign's Leader gets no tab")
  close()
  -- A trainer's line: the class and name of Route 30's Joey.
  local class
  for id, def in pairs(game.data.trainers.classes or {}) do
    if id == "YOUNGSTER" then class = def.index end
  end
  local name = SpeakerTab.trainerOf({ trainerObject = { class = class, member = 1 } }, game)
  L.check(type(name) == "string" and name:find("Joey", 1, true) ~= nil, "Youngster 1 is %s", tostring(name))
  box, close = show("A line of a test,\nin two boxes for\fthe trainer tab.", "speaker-trainer", name)
  L.check(box.cartSpeaker == name, "the trainer's line wears %s", tostring(name))
  close()
  -- A long name, cut to the tab.
  local _, closeTwo = show("Amy & Mimi: We're\ntwins!", "speaker-two")
  closeTwo()
end

local function instantScene(game)
  local OptionsMenu = require("src.ui.OptionsMenu")
  local options = game.options
  local row
  for _, r in ipairs(OptionsMenu.new(game).rows or {}) do
    if r.key == "textSpeed" then row = r end
  end
  L.check(row and row.values[1] == "INSTANT" and #row.values == 4, "TEXT SPEED starts with INSTANT")
  local kept = options.textSpeed
  local function frames(speed)
    options.textSpeed = speed
    local box = TextBox.new(game, "Instant text puts\nthe page up whole.", function() end)
    game.stack:push(box)
    local n = 0
    while not (box.done or box.waiting) and n < 600 do
      L.U.wait(1)
      n = n + 1
    end
    for _ = 1, 20 do
      if game.stack:top() ~= box then break end
      L.U.tap(game, "a"); L.U.wait(3)
    end
    return n
  end
  local slow, fast = frames("MID"), frames("INSTANT")
  L.check(fast <= 3 and slow > 20, "INSTANT puts a page up in %d frames (MID: %d)", fast, slow)
  options.textSpeed = kept
end

return function(game)
  L.open("textbox")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local BoxCard = cartModule("BoxCard")
  L.check(BoxCard ~= nil, "the cart's BoxCard is loaded")
  local options = game.options
  L.check(options.frame == 0 and options.gleamingFrame == true, "FRAME is Gleaming (frame %s)", tostring(options.frame))
  L.check(Font.frameIndex() == 0, "the font's frame is 0")
  local info = debug.getinfo(Font.drawBox, "S")
  L.check(info and info.source:find("gleaming_crystal/runtime/ui/", 1, true),
    "Font.drawBox is the cart's (%s)", info and info.source)

  -- OPTIONS' FRAME row.
  local OptionsMenu = require("src.ui.OptionsMenu")
  local menu = OptionsMenu.new(game)
  local row
  for _, r in ipairs(menu.rows or {}) do
    if r.key == "frame" then row = r end
  end
  L.check(row ~= nil and row.cycle ~= nil and not row.frame, "the FRAME row is the cart's")
  if row then
    local seen = { row.text(options) }
    for _ = 1, 9 do
      row.cycle(options, 1, game)
      seen[#seen + 1] = row.text(options)
    end
    L.check(seen[1] == "Gleaming" and seen[2] == "Type 1" and seen[9] == "Type 8" and seen[10] == "Gleaming",
      "FRAME cycles %s", table.concat(seen, ", "))
    row.cycle(options, -1, game)
    L.check(options.frame == 8 and Font.frameIndex() == 8, "left from Gleaming is Type 8")
    row.cycle(options, 1, game)
  end
  L.check(options.frame == 0, "back on Gleaming")

  local function say(text, opts)
    local done = false
    local box = TextBox.new(game, text, function() done = true end, opts)
    game.stack:push(box)
    return box, function() return done end
  end
  local function close(isDone)
    for _ = 1, 40 do
      if isDone() then return end
      L.U.tap(game, "a"); L.U.wait(4)
    end
  end

  local function scenes(tag)
    -- A line with more to come: the arrow.
    local box, done = say("Lyra: Wow, you're\ngetting really\fgood at this!")
    L.waitFor("the first page", function() return box.waiting end, 400)
    L.check(box.cartSpeakerAt and box.cartSpeakerAt[1] == "Lyra" and box.cartSpeakerAt[2] == false,
      "%s: Lyra's tab on page 1 only", tag)
    L.check(box.pages[1][1] == "Wow, you're", "%s: the name left the text (%s)", tag, tostring(box.pages[1][1]))
    L.U.wait(4)
    L.U.still(game, ("%s/textbox-%s-dialog.png"):format(L.out, tag))
    close(done)
    L.U.wait(5)
    -- A yes/no question.
    local answered
    box = say("Elm: Cyndaquil, the\nfire #MON?", { choice = function(yes) answered = yes end })
    L.waitFor("the yes/no box", function() return box.choicePushed end, 400)
    L.U.wait(6)
    L.check(box.cartSpeaker == "Elm", "%s: Elm's tab on the question", tag)
    L.U.still(game, ("%s/textbox-%s-yesno.png"):format(L.out, tag))
    L.waitFor("the answer", function()
      if answered ~= nil then return true end
      L.U.tap(game, "a")
      return false
    end, 200)
    L.check(answered == true, "%s: YES answers yes", tag)
    L.U.wait(6)
    -- The party screen, a tile screen.
    local PartyMenu = require("src.ui.gen2.PartyMenu")
    local party = PartyMenu.new(game, {})
    game.stack:push(party)
    L.U.wait(20)
    L.U.still(game, ("%s/textbox-%s-party.png"):format(L.out, tag))
    game.stack:pop()
    L.U.wait(5)
  end

  local lead = Mon.new(game.data, "CYNDAQUIL", 12)
  local second = Mon.new(game.data, "PIDGEY", 9)
  local kept = save.party
  save.party = { lead, second }
  L.say("stand-in: a Cyndaquil and a Pidgey lent")

  scenes("card")
  speakerScenes(game)
  instantScene(game)

  martScene(game, world)

  -- OPTIONS.
  menu = OptionsMenu.new(game)
  game.stack:push(menu)
  L.U.wait(10)
  L.U.still(game, L.out .. "/textbox-card-options.png")
  game.stack:pop()
  L.U.wait(5)

  battleScene(game, world)

  -- Polished's frame 1.
  options.frame = 1
  Font.setFrame(1)
  scenes("frame1")
  options.frame = 0
  Font.setFrame(0)

  save.party = kept
  L.pass("the text box is a card on FRAME Gleaming, Polished's frames on 1-8")
end
