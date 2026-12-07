-- Polished's new game: the main menu's rows, Elm's speech,
-- the three photos, the default names and the third player.
--
-- NewGame (engine/menus/intro_menu.asm) is SetInitialOptions, then
-- ProfElmSpeech: InitClock, Elm (PROF_ELM's pic) with ElmText1, Glaceon with
-- ElmText2 (its cry) and ElmText4, Elm again with ElmText5, InitGender ("Which
-- photo is on your Trainer Card?": Chris, Kris or Crys, then "So this is
-- you?", No asks again), ElmText6, NamePlayer (the naming screen, no preset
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
-- The players: wPlayerGender is PLAYER_MALE, PLAYER_FEMALE or PLAYER_ENBY.
-- The save's player.gender is "male", "female" or "enby" (the cart's Pack and
-- Pokegear already read "enby"); the engine knows two, so the third player's
-- sprites (Crys on foot, on the Bicycle) and pics are given here.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local HERE = (... or ""):match("^(.-)[^%.]+$") or ""
local NewGame = {}

-- data/default_player_names.asm.
NewGame.DEFAULT_NAMES = { male = "Chris", female = "Kris", enby = "Crys" }
-- DrawIntroPlayerPic: CAL, CARRIE, JACKY.
NewGame.PIC_CLASS = { male = "CAL", female = "CARRIE", enby = "JACKY" }
NewGame.CARD = { male = "chris_card", female = "kris_card", enby = "crys_card" }
NewGame.GENDERS = { "male", "female", "enby" }
-- The speech's texts under the keys Oak's steps read.
NewGame.TEXTS = {
  _OakText1 = "_ElmText1", _OakText2 = "_ElmText2", _OakText4 = "_ElmText4",
  _OakText5 = "_ElmText5", _OakText6 = "_ElmText6", _OakText7 = "_ElmText7",
}
NewGame.DEMO_SPECIES = "GLACEON"
-- The world's player object for Crys: the palette after Kris's (9).
NewGame.ENBY_OBJECT = { palette = 10 }
-- PLAYER_SURF's sheet by player (data/sprites/player_sprites.asm): Polished
-- has no SPRITE_SURF, the player rides the mon on a sheet of their own.
-- The engine's ChrisStateSprites names SPRITE_SURF, which the cache does not
-- carry, so applyPlayerState found nothing and left the walking sheet on.
NewGame.SURF_SPRITE = { male = "SPRITE_CHRIS_SURF", female = "SPRITE_KRIS_SURF", enby = "SPRITE_CRYS_SURF" }

-- The surf row of UpdatePlayerSprite for a save's gender, nil for any other
-- state (the engine's table answers those).
function NewGame.surfSprite(state, gender)
  if state ~= "surf" then return nil end
  return NewGame.SURF_SPRITE[gender] or NewGame.SURF_SPRITE.male
end
NewGame.MENU_LABELS = { continue = "Continue", new = "New Game", option = "Options", exit = "Exit Game" }

local ASSETS = "assets/generated/"

function NewGame.gender(save)
  local g = save and save.player and save.player.gender
  if g == "female" or g == "enby" then return g end
  return "male"
end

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
  local demo = cache and cache.data and (cache:data("pokemon") or {})[NewGame.DEMO_SPECIES]
  local demoPic = demo and demo.spriteFront and cache.assetPath and cache:assetPath(demo.spriteFront) or nil
  return {
    marillPic = demoPic,
    generation = 2,
    source = "cart: Polished's ProfElmSpeech (_ElmText1-7, PROF_ELM, GLACEON, CAL, CARRIE, JACKY)",
    music = "Music_Route30",
    demoSpecies = NewGame.DEMO_SPECIES,
    oakPic = asset("battle/trainers/prof_elm.png"),
    playerPic = asset("battle/trainers/cal.png"),
    playerPicFemale = asset("battle/trainers/carrie.png"),
    playerPicEnby = asset("battle/trainers/jacky.png"),
    shrink1 = asset("gfx/new_game/shrink1.png"),
    shrink2 = asset("gfx/new_game/shrink2.png"),
    gradient = asset("gfx/new_game/intro_gradient.png"),
    cards = {
      male = asset("gfx/trainer_card/chris_card.png"),
      female = asset("gfx/trainer_card/kris_card.png"),
      enby = asset("gfx/trainer_card/crys_card.png"),
    },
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

function NewGame.apply(mod, cache, Log)
  local game = mod.game
  if not game then return false end
  local romText = cache:data("rom_text") or {}
  local Strings = require("src.core.Strings")
  local Runtime = require("src.mods.Runtime")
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
    local image = self.playerPic
    if gender == "female" then image = self.playerPicFemale
    elseif gender == "enby" then
      if self.cartEnbyPic == nil then
        local ok, img = pcall(Assets.image, data.playerPicEnby)
        self.cartEnbyPic = ok and img or false
      end
      image = self.cartEnbyPic or nil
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

  -- The third player on the map: Crys on foot and on the Bicycle.  Surfing,
  -- every player rides their own sheet (NewGame.SURF_SPRITE).
  FieldMoves.STATE_SPRITE_ENBY = FieldMoves.STATE_SPRITE_ENBY or {
    normal = "SPRITE_CRYS", bike = "SPRITE_CRYS_BIKE",
    surf = NewGame.SURF_SPRITE.enby, surf_pika = FieldMoves.STATE_SPRITE.surf_pika,
  }
  local stateSprite = Patch.original(FieldMoves, "stateSprite")
  Patch.wrap(FieldMoves, "stateSprite", function(state, gender, ...)
    local surf = NewGame.surfSprite(state, gender)
    if surf then return surf end
    if gender == "enby" then
      local t = FieldMoves.STATE_SPRITE_ENBY
      return t[state] or t[FieldMoves.PLAYER_NORMAL]
    end
    return stateSprite(state, gender, ...)
  end)

  -- Crys wears PAL_NPC_GREEN, after Chris's red and Kris's blue
  -- (engine/overworld/player_object.asm).
  local World = require("src.world.gen2.World")
  local playerObjectDef = Patch.original(World, "playerObjectDef")
  Patch.wrap(World, "playerObjectDef", function(self, ...)
    if self.playerGender and self:playerGender() == "enby" and self.isCrystal and self:isCrystal() then
      return NewGame.ENBY_OBJECT
    end
    return playerObjectDef(self, ...)
  end)

  -- The player's back pic (battles, the Hall of Fame) by photo: Polished's
  -- ChrisBackpic, KrisBackpic, CrysBackpic (GetTrainerBackpic), through the
  -- public player.sprite hook; the catching lesson's Dude keeps his.
  local backs = {}
  for gender, name in pairs({ male = "chris", female = "kris", enby = "crys" }) do
    backs[gender] = (cache.root or "") .. ASSETS .. "gfx/player/" .. name .. "_back.png"
  end
  mod.hooks:wrap("player.sprite", function(nextFn, path, ctx)
    path = nextFn(path, ctx)
    if ctx and ctx.side == "back" and not ctx.demo and not ctx.oakDemo then
      return backs[NewGame.gender(game.save)] or path
    end
    return path
  end, HookOrder.of("player.sprite", "NewGame"))
  -- PAL_BATTLE_OB_PLAYER: the player's own row (ChrisPalette, KrisPalette,
  -- CrysPalette are CAL's, CARRIE's and JACKY's); the engine asks for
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

  if Log then Log.say("new game: Polished's main menu rows, Elm's speech, the three photos") end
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
