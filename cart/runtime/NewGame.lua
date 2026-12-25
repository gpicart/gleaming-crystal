-- Polished's new game: the main menu's rows, Elm's speech,
-- the photos, the default names and the players past the engine's two.
--
-- NewGame (engine/menus/intro_menu.asm) is SetInitialOptions, then
-- ProfElmSpeech: InitClock, Elm (PROF_ELM's pic) with ElmText1, Glaceon with
-- ElmText2 (its cry) and ElmText4, Elm again with ElmText5, InitGender ("Which
-- photo is on your Trainer Card?": Chris, Kris, Crys or Krys, then "So this
-- is you?", No asks again), ElmText6, NamePlayer (the naming screen, no preset
-- list), the player's pic with ElmText7, and ShrinkPlayer.  Every pic stands
-- on the cart's stage (NewGame.drawStage, last-screens-plan.md) where
-- Polished has InitIntroGradient's three rows.
--
-- The engine runs Crystal's Oak speech (src/ui/gen2/OakSpeech.lua), which is
-- data and beats: the cart hands it Polished's data (game.oakSpeechData: the
-- texts by Oak's keys, the pics) and Polished's beats through the public
-- intro.oak_speech.build hook.  SetInitialOptions (the play style screen)
-- comes first since phase 12 (ui/PlayStyle.lua, set as NewGame.playStyle).
--
-- The players: the engine knows two of Polished's four (Players.lua), so the
-- others' sprites, colours and pics are given here.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local HERE = (... or ""):match("^(.-)[^%.]+$") or ""
local Players = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Players")
local NewGame = {}

NewGame.DEFAULT_NAMES = Players.map("name")
-- DrawIntroPlayerPic and the photo menu: the player's trainer pic.
NewGame.PIC_CLASS = Players.map("class")
NewGame.GENDERS = Players.ORDER
-- The speech's texts under the keys Oak's steps read.
NewGame.TEXTS = {
  _OakText1 = "_ElmText1", _OakText2 = "_ElmText2", _OakText4 = "_ElmText4",
  _OakText5 = "_ElmText5", _OakText6 = "_ElmText6", _OakText7 = "_ElmText7",
}
NewGame.DEMO_SPECIES = "GLACEON"
NewGame.MENU_LABELS = { continue = "Continue", new = "New Game", option = "Options", exit = "Exit Game" }

local ASSETS = "assets/generated/"

NewGame.gender = Players.key

-- The speech's data: Oak's shape, Polished's content.
-- A species' own two colours between white and black, from the cache's
-- base data (Crystal's palette table has no row for a Polished species).
function NewGame.monColors(def)
  local pair = def and def.palettes and def.palettes.normal
  if not (pair and pair[1] and pair[2]) then return nil end
  return { { 255, 255, 255 }, { pair[1][1], pair[1][2], pair[1][3] }, { pair[2][1], pair[2][2], pair[2][3] }, { 0, 0, 0 } }
end

function NewGame.speechData(cache, romText)
  local root = cache and cache.root or ""
  local function asset(path) return root .. ASSETS .. path end
  local text = {}
  for key, label in pairs(NewGame.TEXTS) do
    if romText and type(romText[label]) == "string" then text[key] = romText[label] end
  end
  -- gen1recomp v0.4.7's OakSpeech.new loads the demo mon's front pic from
  -- the data itself (`marillPic`); the beat still shows it through the
  -- intro.oak_speech.build hook below, in its own colours.
  local pics = {}
  for key, class in pairs(NewGame.PIC_CLASS) do pics[key] = asset("battle/trainers/" .. class:lower() .. ".png") end
  local demo = cache and cache.data and (cache:data("pokemon") or {})[NewGame.DEMO_SPECIES]
  local demoPic = demo and demo.spriteFront and cache.assetPath and cache:assetPath(demo.spriteFront) or nil
  return {
    marillPic = demoPic,
    generation = 2,
    source = "cart: Polished's ProfElmSpeech (_ElmText1-7, PROF_ELM, GLACEON, CAL, CARRIE, JACKY, EUNA)",
    music = "Music_Route30",
    demoSpecies = NewGame.DEMO_SPECIES,
    oakPic = asset("battle/trainers/prof_elm.png"),
    playerPic = pics.male,
    playerPicFemale = pics.female,
    playerPics = pics,
    shrink1 = asset("gfx/new_game/shrink1.png"),
    shrink2 = asset("gfx/new_game/shrink2.png"),
    gradient = asset("gfx/new_game/intro_gradient.png"),
    text = text,
    soThisIsYou = romText and romText.Text_SoThisIsYou,
    whichPhoto = romText and romText.Text_AreYouABoyOrAreYouAGirl,
  }
end

-- ProfElmSpeech's beats, in the engine's step kinds.
function NewGame.steps(photo, glaceon, playStyle)
  glaceon = glaceon or { type = "pokemon", id = NewGame.DEMO_SPECIES }
  local steps = {
    { id = "init_clock", kind = "initclock" },
    { id = "oak_welcome", kind = "say", textKey = "_OakText1", pic = "oak", reveal = "rotate", fadeOut = true },
    { id = "demo_mon", kind = "say", textKey = "_OakText2", pic = glaceon, reveal = "rotate", cry = NewGame.DEMO_SPECIES },
    { id = "world_spiel", kind = "say", textKey = "_OakText4", fadeOut = true },
    { id = "oak_study", kind = "say", textKey = "_OakText5", pic = "oak", reveal = "rotate", fadeOut = true },
    { id = "gender_select", kind = "fn", run = photo, saveKey = "gender" },
    { id = "ask_player_name", kind = "say", textKey = "_OakText6", pic = "player" },
    { id = "name_player", kind = "fn", run = NewGame.namePlayer, saveKey = "name" },
    { id = "legend", kind = "say", textKey = "_OakText7", pic = "player", reveal = "rotate" },
    { id = "shrink", kind = "shrink", textKey = "_OakText7" },
  }
  -- SetInitialOptions, before everything.
  if playStyle then table.insert(steps, 1, { id = "play_style", kind = "fn", run = playStyle }) end
  return steps
end

-- NamePlayer: the naming screen straight away; an empty name keeps the
-- default InitName laid down for the photo.
function NewGame.namePlayer(speech, done)
  local game = speech.game
  local save = game and game.save
  if not (game and game.stack and save) then return done() end
  local Screens = require("src.ui.Screens")
  local data = game.data or {}
  local gender = NewGame.gender(save)
  speech.busy = true
  -- The icon and its colours by the player: ui/Naming.lua.
  Screens.push(game, "Gen2NamingScreen", {
    type = "player",
    gender = gender,
    menuGfx = data.gen2MenuGfx,
    onDone = function(name)
      game.stack:pop()
      speech.busy = false
      if name and #name > 0 then save.player.name = name end
      if not (save.player.name and #save.player.name > 0) then
        save.player.name = NewGame.DEFAULT_NAMES[gender]
      end
      speech:recordAnswer({ saveKey = "name" }, 1, save.player.name, save.player.name)
      done()
    end,
  })
end

-- The players on the map: each on their own sheets, whatever the state (the
-- engine's table is Crystal's two players', with a SPRITE_SURF Polished does
-- not have), and in their own colour (engine/overworld/player_object.asm).
function NewGame.applySprites(FieldMoves, World)
  local stateSprite = Patch.original(FieldMoves, "stateSprite")
  Patch.wrap(FieldMoves, "stateSprite", function(state, gender, ...)
    local sheet = Players.sprite(gender, state)
    if sheet then return sheet end
    if state == "surf_pika" then return stateSprite(state, gender, ...) end
    return Players.sprite(gender, "normal")
  end)
  local objects = {}
  for _, key in ipairs(Players.ORDER) do objects[key] = { palette = Players.row(key).palette } end
  local playerObjectDef = Patch.original(World, "playerObjectDef")
  Patch.wrap(World, "playerObjectDef", function(self, ...)
    local key = self.playerGender and self:playerGender()
    if objects[key] and self.isCrystal and self:isCrystal() then return objects[key] end
    return playerObjectDef(self, ...)
  end)
end

function NewGame.apply(mod, cache, Log)
  local game = mod.game
  if not game then return false end
  local romText = cache:data("rom_text") or {}
  local Strings = require("src.core.Strings")
  local OakSpeech = require("src.ui.gen2.OakSpeech")
  local Palettes = require("src.world.gen2.Palettes")
  local FieldMoves = require("src.world.gen2.FieldMoves")
  local PhotoMenu = require(HERE .. "ui.PhotoMenu")
  local Assets = require("src.render.Assets")

  -- The main menu: Polished's rows (engine/menus/main_menu.asm).
  mod.hooks:wrap("ui.title_menu.items", function(nextFn, g, items)
    items = nextFn(g, items) or items
    for _, item in ipairs(items) do
      local label = NewGame.MENU_LABELS[item.value]
      if label then item.label = Strings(label) end
    end
    return items
  end, HookOrder.of("ui.title_menu.items", "NewGame"))

  local data = NewGame.speechData(cache, romText)
  game.oakSpeechData = data

  -- The player's pic follows the photo.
  local playerPicNow = Patch.original(OakSpeech, "playerPicNow")
  Patch.wrap(OakSpeech, "playerPicNow", function(self, ...)
    if not self.cartPolished then return playerPicNow(self, ...) end
    local gender = NewGame.gender(self.game and self.game.save)
    self.cartPlayerPics = self.cartPlayerPics or {}
    local image = self.cartPlayerPics[gender]
    if image == nil then
      local ok, img = pcall(Assets.image, data.playerPics[gender])
      image = ok and img or false
      self.cartPlayerPics[gender] = image
    end
    if not image then return playerPicNow(self, ...) end
    return image, Palettes.trainerColors(self.palettes, NewGame.PIC_CLASS[gender]) or self.playerColors
  end)
  -- Elm's and Glaceon's colours: PROF_ELM's row and the mon's own.
  local new = Patch.original(OakSpeech, "new")
  Patch.wrap(OakSpeech, "new", function(g, opts, ...)
    local self = new(g, opts, ...)
    if opts and opts.data == data then
      self.cartPolished = true
      self.oakColors = Palettes.trainerColors(self.palettes, "PROF_ELM") or self.oakColors
    end
    return self
  end)

  -- The stage under the pic (docs/dev/last-screens-plan.md, decision
  -- 5), in place of InitIntroGradient's three rows: drawn first, so the
  -- pic stands on it; a beat with no pic shows the field alone.
  local drawPic = Patch.original(OakSpeech, "drawPic")
  Patch.wrap(OakSpeech, "drawPic", function(self, ...)
    if self.cartPolished then pcall(NewGame.drawStage, self) end
    return drawPic(self, ...)
  end)
  -- Elm's name on the speech box's tab (decision 6): every line the speech
  -- itself says is his.
  local SpeakerTab = require(HERE .. "ui.SpeakerTab")
  local sayText = Patch.original(OakSpeech, "sayText")
  Patch.wrap(OakSpeech, "sayText", function(self, ...)
    if self.cartPolished then SpeakerTab.armed = NewGame.SPEAKER end
    return sayText(self, ...)
  end)

  -- The beats.
  local function photo(speech, done) PhotoMenu.run(speech, data, NewGame, done) end
  mod.hooks:wrap("intro.oak_speech.build", function(nextFn, steps, speech)
    steps = nextFn(steps, speech) or steps
    if not (speech and speech.cartPolished) then return steps end
    -- Glaceon in its own colours (PrepMonFrontpic with DVs zeroed): the
    -- engine drops a true-colour pic's palette, and Polished's pics are
    -- shades.
    local pokemon = speech.game and speech.game.data and speech.game.data.pokemon
    local def = pokemon and pokemon[NewGame.DEMO_SPECIES]
    local glaceon = def and def.spriteFront and {
      type = "image", path = def.spriteFront,
      colors = Palettes.monColors(speech.palettes, NewGame.DEMO_SPECIES)
        or NewGame.monColors((cache:data("pokemon") or {})[NewGame.DEMO_SPECIES]),
    } or nil
    return NewGame.steps(photo, glaceon, NewGame.playStyle)
  end, HookOrder.of("intro.oak_speech.build", "NewGame"))

  NewGame.applySprites(FieldMoves, require("src.world.gen2.World"))

  -- The player's back pic (battles, the Hall of Fame) by photo: Polished's
  -- ChrisBackpic and the others' (GetTrainerBackpic), through the
  -- public player.sprite hook; the catching lesson's Dude keeps his.
  local backs = {}
  for gender, name in pairs(Players.map("file")) do
    backs[gender] = (cache.root or "") .. ASSETS .. "gfx/player/" .. name .. "_back.png"
  end
  mod.hooks:wrap("player.sprite", function(nextFn, path, ctx)
    path = nextFn(path, ctx)
    if ctx and ctx.side == "back" and not ctx.demo and not ctx.oakDemo then
      return backs[NewGame.gender(game.save)] or path
    end
    return path
  end, HookOrder.of("player.sprite", "NewGame"))
  -- PAL_BATTLE_OB_PLAYER: the player's own row (ChrisPalette is CAL's, and so
  -- on: Players.lua's classes); the engine asks for
  -- Crystal's PLAYER or FALKNER row.
  local okB, BattleState = Patch.require("src.ui.gen2.BattleState")
  if okB and type(BattleState) == "table" and BattleState.cachedTrainerColors then
    local cachedTrainerColors = Patch.original(BattleState, "cachedTrainerColors")
    Patch.wrap(BattleState, "cachedTrainerColors", function(self, row, ...)
      if row == nil or row == "PLAYER" or row == "FALKNER" then
        local mine = cachedTrainerColors(self, NewGame.PIC_CLASS[NewGame.gender(self.save or game.save)], ...)
        if mine then return mine end
      end
      return cachedTrainerColors(self, row, ...)
    end)
  end
  -- The Hall of Fame's player panel: the player's own front pic.
  local okH, HallOfFame = Patch.require("src.ui.gen2.HallOfFame")
  if okH and type(HallOfFame) == "table" and HallOfFame.new then
    local newHof = Patch.original(HallOfFame, "new")
    Patch.wrap(HallOfFame, "new", function(g, opts, ...)
      local self = newHof(g, opts, ...)
      local class = NewGame.PIC_CLASS[NewGame.gender(self.save)]
      self.trainerPicPath = (cache.root or "") .. ASSETS .. "battle/trainers/" .. class:lower() .. ".png"
      return self
    end)
  end

  if Log then Log.say("new game: Polished's main menu rows, Elm's speech, the four photos") end
  return true
end

-- The stage behind the speech's pics: a tinted field over the screen down
-- to the text box, a white spotlight and a shadow under the pic's feet (the
-- pic's 7x7 box at (6, 4) ends at y 88).  One tint for the whole speech.
NewGame.SPEAKER = "Elm"
NewGame.STAGE_TINT = { 96, 160, 216 }
NewGame.STAGE_BOTTOM = 96
function NewGame.stageList()
  local MomentView = require(HERE .. "ui.MomentView")
  local c, bottom = NewGame.STAGE_TINT, NewGame.STAGE_BOTTOM
  return {
    { rect = MomentView.tint(c, 5), x = 0, y = 0, w = 160, h = bottom },
    -- Pure white: the pics' paper is white, so the box they fill vanishes
    -- into the spotlight.
    { call = "ellipse", colour = { 255, 255, 255 }, x = 30, y = 4, w = 100, h = bottom + 4,
      clip = { 0, 0, 160, bottom } },
    { call = "ellipse", colour = MomentView.tint(c, 2), x = 46, y = 85, w = 68, h = 10 },
  }
end

function NewGame.drawStage()
  require(HERE .. "ui.MomentView").draw(NewGame.stageList())
  love.graphics.setColor(1, 1, 1, 1)
end

return NewGame
