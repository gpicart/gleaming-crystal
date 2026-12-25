-- Phase 11, PR 3: Polished's new game, without the ROM.  The real run is
-- cart/tests/drivers/newgame.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local NewGame = dofile("cart/runtime/NewGame.lua")

-- data/default_player_names.asm and DrawIntroPlayerPic's classes.
eq(NewGame.DEFAULT_NAMES.male, "Chris", "Chris")
eq(NewGame.DEFAULT_NAMES.female, "Kris", "Kris")
eq(NewGame.DEFAULT_NAMES.enby, "Crys", "Crys")
eq(NewGame.PIC_CLASS.enby, "JACKY", "Crys's pic is JACKY's")
eq(NewGame.DEFAULT_NAMES.beta, "Krys", "Krys")
eq(NewGame.PIC_CLASS.beta, "EUNA", "Krys's pic is EUNA's")
eq(NewGame.gender({ player = { gender = "enby" } }), "enby", "the third player")
eq(NewGame.gender({ player = { gender = "beta" } }), "beta", "the fourth player")
eq(NewGame.gender({ player = { gender = "female" } }), "female", "the second")
eq(NewGame.gender({ player = {} }), "male", "no gender is the first")

-- The players' sheets by state, and their numbers (wPlayerGender).
local Players = dofile("cart/runtime/Players.lua")
eq(Players.sprite("male", "surf"), "SPRITE_CHRIS_SURF", "Chris surfs on SPRITE_CHRIS_SURF")
eq(Players.sprite("beta", "surf"), "SPRITE_BETA_SURF", "Krys surfs on SPRITE_BETA_SURF")
eq(Players.sprite("enby", "run"), "SPRITE_CRYS_RUN", "Crys runs on SPRITE_CRYS_RUN")
eq(Players.sprite(nil, "normal"), "SPRITE_CHRIS", "no gender walks as the first")
eq(Players.sprite("male", "surf_pika"), nil, "the surfing Pikachu stays the engine's")
for i, key in ipairs({ "male", "female", "enby", "beta" }) do
  eq(Players.of({ player = { gender = key } }).number, i - 1, key .. " is the byte " .. i - 1)
  eq(Players.isGirl(key), i % 2 == 0, key .. ": the byte's low bit is the pronoun")
end
eq(Players.key({ player = { gender = "nobody" } }), "male", "an unknown player is Chris")

-- The speech's data: Elm's texts under Oak's keys, from the cache's root.
local romText = { _ElmText1 = "Hello!{PROMPT}", _ElmText7 = "{PLAYER}, are you\nready?{DONE}",
  Text_SoThisIsYou = "So this is you?{DONE}" }
local data = NewGame.speechData({ root = "mods/x/" }, romText)
eq(data.text._OakText1, "Hello!{PROMPT}", "ElmText1 as OakText1")
eq(data.text._OakText7, "{PLAYER}, are you\nready?{DONE}", "ElmText7 as OakText7")
eq(data.text._OakText2, nil, "a text the cache lacks stays the engine's")
eq(data.oakPic, "mods/x/assets/generated/battle/trainers/prof_elm.png", "Elm's pic")
eq(data.playerPics.enby, "mods/x/assets/generated/battle/trainers/jacky.png", "Crys's pic")
eq(data.playerPics.beta, "mods/x/assets/generated/battle/trainers/euna.png", "Krys's pic")
eq(data.demoSpecies, "GLACEON", "Glaceon")
eq(data.soThisIsYou, "So this is you?{DONE}", "So this is you?")

-- ProfElmSpeech's beats.
local steps = NewGame.steps(function() end)
local ids = {}
for i, step in ipairs(steps) do ids[i] = step.id end
eq(table.concat(ids, ","),
  "init_clock,oak_welcome,demo_mon,world_spiel,oak_study,gender_select,ask_player_name,name_player,legend,shrink",
  "the beats in Polished's order")
eq(steps[3].cry, "GLACEON", "Glaceon's cry")
eq(steps[6].kind, "fn", "the photo is the cart's")

-- A species' colours from the cache's base data.
local c = NewGame.monColors({ palettes = { normal = { { 115, 173, 230 }, { 41, 90, 222 } } } })
eq(c and c[2][1], 115, "the light colour")
eq(c and c[3][3], 222, "the dark colour")
eq(c and c[1][1], 255, "white first")
eq(NewGame.monColors({}), nil, "no colours")

-- The photo menu.
local okP, PhotoMenu = pcall(dofile, "cart/runtime/ui/PhotoMenu.lua")
if okP then
  eq(PhotoMenu.move(1, "left", 4), 1, "Left stops at Chris")
  eq(PhotoMenu.move(1, "right", 4), 2, "Right to Kris")
  eq(PhotoMenu.move(4, "right", 4), 4, "Right stops at Krys")
  eq(PhotoMenu.move(3, "left", 4), 2, "Left back to Kris")
  local cards = PhotoMenu.cards(4, 4)
  eq(#cards, 4, "a card a player")
  eq(cards[1].x - 2 >= 0 and cards[4].x + cards[4].w + 2 <= 160, true, "the four fit with the gold edge")
  -- ApplyWhiteTransparency: 31 stays 31, 0 goes to 16.
  local w = PhotoMenu.whiten({ 255, 0, 132 })
  eq(w[1], 255, "white stays white")
  eq(w[2], 132, "black goes halfway (16/31)")
  local lines = PhotoMenu.lines("Which photo is on\nyour Trainer Card?{DONE}")
  eq(#lines, 2, "two lines")
  eq(lines[2], "your Trainer Card?", "without the control code")
else
  print("PhotoMenu did not load: " .. tostring(PhotoMenu))
  eq(okP, true, "PhotoMenu loads")
end

print(("polished_cart_newgame_test: %d/%d"):format(passed, total))
os.exit(passed == total and 0 or 1)
