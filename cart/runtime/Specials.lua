-- Polished's `special`s that the engine's table (Specials.ALL) does not have.
--
-- The VM runs `special n` by name: `n` is Polished's SpecialsPointers index,
-- the cache's specialOrder names it (DataRouting.specialNames already drops
-- the `Special_` prefix), and Vm.SPECIALS[name] runs.  A name the engine lacks
-- is a silent no-op, so a script that reads wScriptVar after it reads a stale
-- value, and one that changed the song waits for a restore that never comes
-- (Falkner's Dark Cave scene: `special SaveMusic`, the trainer battle song,
-- `special RestoreMusic`).
--
-- Mechanism: ScriptLink answers the `special` row on the `script.command`
-- hook when its name is in Specials.HANDLERS, and passes every other one to
-- the engine.  No patch.  Specials.LATER lists the stretch's specials that
-- are still no-ops on purpose, with the PR or phase that brings them; the
-- unit test (tests/polished_cart_specials_test.lua) fails on a special of
-- the stretch that is in neither table nor the engine's.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local RUNTIME = ((...) or "cart.runtime.Specials"):match("^(.-)Specials$") or "cart.runtime."
local Specials = {}

-- What the handlers read besides the VM (filled by Specials.apply).
Specials.state = { lastResult = nil }

local function engine(name)
  return function(vm)
    local fn = require("src.script.gen2.Vm").SPECIALS[name]
    if fn then fn(vm) end
  end
end

local function answer(vm, value) vm.scriptVar = (value or 0) % 256 end

Specials.HANDLERS = {
  -- engine/pokemon/search.asm: wBattleResult's caught bit as TRUE/FALSE.
  CheckBattleCaughtResult = function(vm)
    answer(vm, Specials.state.lastResult == "caught" and 1 or 0)
  end,
  -- engine/tilesets/timeofday_pals.asm: the fades, as the engine's own.
  -- FadeOutPalettes is FadeToWhite, FadeInPalettes(_EnableDynNoApply) comes
  -- back from white; the "Quickly" pair goes through black.
  FadeOutPalettes = engine("FadeOutToWhite"),
  FadeInPalettes = engine("FadeInFromWhite"),
  FadeInPalettes_EnableDynNoApply = engine("FadeInFromWhite"),
  FadeBlackQuickly = engine("FadeOutToBlack"),
  FadeInQuickly = engine("FadeInFromBlack"),
  -- home/restore_music.asm: SaveMusic backs up the song and its position,
  -- RestoreMusic plays it again (the map's song when nothing was saved),
  -- DeleteSavedMusic drops the backup.  The engine keeps no song position, so
  -- the restore restarts the map's song: the same song, from its start.
  SaveMusic = function() end,
  DeleteSavedMusic = function() end,
  RestoreMusic = engine("RestartMapMusic"),
  -- engine/events/prof_oaks_pc.asm: TRUE when the Pokedex's caught count is
  -- at least the 16-bit number `setval16` left (the Ilex gate's aide asks
  -- for 15 before the Exp. Share).
  CountCaught = function(vm)
    local world = vm.specials and vm.specials.world
    local save = world and world.game and world.game.save
    local caught = Specials.countCaught(save)
    answer(vm, caught >= Specials.wanted(vm) and 1 or 0)
    -- ProfOaksAide1UhOhText prints wTempDexOwn (text_decimal): {NUM}.
    vm.cartNum = caught
  end,
}

-- engine/events/kurt.asm: the Apricorn Box's menu, then how many
-- (ApricornBox.lua).  Replaces the engine's, which picks one Apricorn from
-- the bag (Specials.OVERRIDES).  Each step first prints Kurt's question and
-- leaves the box up under the menu (Kurt_PrintTextWhichApricorn,
-- Kurt_PrintTextHowMany); the list is ui/ApricornMenu.lua, Polished's
-- four-row scrolling menu.
Specials.KURT_TEXT = {
  which = { "_WhichApricornText", "Which Apricorn\nshould I use?" },
  howMany = { "_HowManyShouldIMakeText", "How many should I\nmake?" },
}

function Specials.kurtText(data, which)
  local row = Specials.KURT_TEXT[which]
  local body = data and data.text and data.text[row[1]]
  if type(body) ~= "string" or body == "" then body = row[2] end
  -- The question stays up under the menu: no prompt arrow, no wait.
  return (body:gsub("{PROMPT}", ""):gsub("{DONE}", ""))
end

-- Apricorn n's icon at pixel (x, y), drawn as the bag draws an item's
-- (ui/Pack.lua iconLabel): summary_ui's apricornIcon in apricornColors[n].
-- Nothing on a cache without them.
function Specials.apricornIcon(n, x, y)
  local ui = Specials.state.apricornUi
  local pair = ui and ui.apricornColors and ui.apricornColors[n]
  if not (pair and ui.apricornIcon) then return end
  local Pack = require(RUNTIME .. "ui.Pack")
  local ItemIcon = require(RUNTIME .. "ui.ItemIcon")
  if Pack.iconLabel then Pack.iconLabel(ui.apricornIcon, pair, x, y, ItemIcon.WHITE) end
end

Specials.HANDLERS.SelectApricornForKurt = function(vm)
  local EngineSpecials = require("src.script.gen2.Specials")
  local h = vm.specials or {}
  local world = h.world
  local game = world and world.game
  local Box = Specials.state.apricornBox
  if not (Box and game and game.stack) then return answer(vm, 0) end
  local function ask(which)
    if vm.showRaw then vm:showRaw(Specials.kurtText(game.data, which), true) end
  end
  local function pick(rows, cursor)
    ask("which")
    local choice = tonumber(EngineSpecials.block(vm, function(done)
      local ApricornMenu = require(RUNTIME .. "ui.ApricornMenu")
      game.stack:push(ApricornMenu.new(game, { rows = rows, cursor = cursor, icon = Specials.apricornIcon,
        onDone = done }))
    end))
    if not choice or choice < 1 or choice > #rows then return nil end
    return choice
  end
  local function howMany(max)
    ask("howMany")
    return EngineSpecials.block(vm, function(done)
      local QuantityBox = require("src.ui.QuantityBox")
      game.stack:push(QuantityBox.new(game, { max = max, onDone = done }))
    end)
  end
  local n, quantity = Box.selectForKurt(game.save, Specials.state.apricornNames or {}, pick, howMany)
  -- Lyra's Apricorn tip is found (Tips.lua).
  if (tonumber(n) or 0) > 0 then pcall(function() require(RUNTIME .. "Tips").use(game.save, "apricorn") end) end
  if h.setKurtApricornQuantity then h.setKurtApricornQuantity(quantity) end
  answer(vm, n)
end

-- engine/events/shiny_ditto.asm SpecialGiveShinyDitto (Mr. Pokemon's house,
-- for the Red Scale): a level 5 Ditto named Masuda, OT "Mr.Pokémon", with an
-- Everstone and Transform only, 15 in every DV, shiny with its hidden
-- ability, a Quirky nature, male, in a Premier Ball.  Into the party (1),
-- else the current box (2), else 0.  A silent no-op before
-- (tools/coverage.lua's first report): the Red Scale was taken for nothing.
Specials.SHINY_DITTO = { species = "DITTO", level = 5, item = "EVERSTONE", move = "TRANSFORM",
  nickname = "Masuda", ot = "Mr.Pokémon", ball = "PREMIER_BALL", happiness = 70 }

-- The Ditto's ID: wPlayerID's high byte + %01100101, then its low byte +
-- %10100110 with that carry (the routine's own order).
function Specials.shinyDittoOtId(playerId)
  local id = math.floor(tonumber(playerId) or 0) % 65536
  local high = math.floor(id / 256) + 0x65
  local low = (id % 256 + 0xa6 + (high >= 256 and 1 or 0)) % 256
  return (high % 256) * 256 + low
end

function Specials.giveShinyDitto(data, Mon, save, Boxes)
  if not (data and save) then return 0 end
  local D = Specials.SHINY_DITTO
  local def = data.moves and data.moves[D.move]
  local pp = (def and def.pp) or 10
  local dvs = { hp = 15, attack = 15, defense = 15, speed = 15, specialAttack = 15, specialDefense = 15,
    special = 15, nature = "QUIRKY", abilitySlot = 3, shiny = true, female = false }
  local mon = Mon.new(data, D.species, D.level,
    { dvs = dvs, moves = { { id = D.move, pp = pp, maxPp = pp } }, nickname = D.nickname })
  if not mon then return 0 end
  mon.item, mon.ot, mon.otName = D.item, D.ot, D.ot
  mon.otId = Specials.shinyDittoOtId(save.player and save.player.id)
  mon.happiness = D.happiness
  mon.caught = { time = 0, level = D.level, location = 0, ball = D.ball }
  save.party = save.party or {}
  local where = 0
  if #save.party < (Mon.PARTY_SIZE or 6) then
    save.party[#save.party + 1] = mon
    where = 1
  elseif Boxes and not Boxes.isFull(save, save.currentBox) then
    local box = Boxes.box(save, save.currentBox)
    box[#box + 1] = mon
    where = 2
  end
  if where > 0 then
    save.pokedex = save.pokedex or { seen = {}, caught = {} }
    save.pokedex.seen[mon.species] = true
    save.pokedex.caught[mon.species] = true
  end
  return where
end

Specials.HANDLERS.SpecialGiveShinyDitto = function(vm)
  local world = vm.specials and vm.specials.world
  local game = world and world.game
  answer(vm, Specials.giveShinyDitto(game and game.data, require("src.battle.gen2.Mon"), game and game.save,
    require("src.core.gen2.Boxes")))
end

-- engine/events/specials.asm BillBoxSwitchCheck, from Bill's "your box is
-- full" call: 0 when every box is full (NewStorageBoxPointer finds no room),
-- 1 otherwise.  A silent no-op before (tools/coverage.lua): wScriptVar kept
-- whatever an earlier command left.
function Specials.allBoxesFull(save, Boxes)
  if not (save and Boxes) then return false end
  for index = 1, Boxes.NUM_BOXES or 0 do
    if not Boxes.isFull(save, index) then return false end
  end
  return true
end

Specials.HANDLERS.BillBoxSwitchCheck = function(vm)
  local world = vm.specials and vm.specials.world
  local save = world and world.game and world.game.save
  answer(vm, Specials.allBoxesFull(save, require("src.core.gen2.Boxes")) and 0 or 1)
end

-- engine/overworld/wildmons.asm RandomPhoneRareWildMon (Crystal's
-- RandomUnseenWildMon, renamed): one of the three rarest grass slots (5, 6, 7)
-- on the CALLER's map at this time of day (evening reads the day list 60% of
-- the time, else the night's).  A species that is also one of the four
-- commonest is not rare (the form does not matter: only the extspecies bit is
-- compared).  An unseen one is told about (_JustSawSomeRareMonText, the
-- species then the caller's landmark) and wScriptVar is 0; anything else is 1
-- and the caller goes on with the generic chat.
function Specials.rareWildMon(grass, mapId, tod, random)
  local entry = grass and mapId and grass[mapId]
  local slots = entry and entry.slots
  if not slots then return nil end
  random = random or Specials.random
  if tod == "DARK" then tod = "NITE" end
  if tod == "EVE" then tod = random(100) <= 60 and "DAY" or "NITE" end
  local list = slots[tod or "DAY"] or slots.DAY
  local rare = list and list[4 + random(3)]
  if not (rare and rare.species) then return nil end
  for i = 1, 4 do
    if list[i] and list[i].species == rare.species then return nil end
  end
  return rare.species
end

Specials.HANDLERS.RandomPhoneRareWildMon = function(vm)
  answer(vm, 1)
  local world = vm.specials and vm.specials.world
  local game = world and world.game
  local data, save = game and game.data, game and game.save
  local contact = require("src.core.gen2.Phone").CONTACTS[vm.curPhoneCaller or -1]
  local mapId = contact and contact.map
  local species = Specials.rareWildMon(world and world.encounters and world.encounters.grass, mapId,
    world and (world.tod or world.daytime))
  local seen = save and save.pokedex and save.pokedex.seen
  if not species or not seen or seen[species] then return end
  local def = data and data.pokemon and data.pokemon[species]
  local map = data and data.maps and data.maps[mapId]
  local place = map and world.landmarkName and world:landmarkName(map.landmark) or ""
  local RomText = require("src.core.RomText")
  vm:showRaw(RomText(data, "_JustSawSomeRareMonText", "I just saw some\nrare {STRBUF} in\011{STRBUF}.{PROMPT}",
    (def and def.name) or species, place))
  answer(vm, 0)
end

-- Engine specials the cart replaces on purpose, and why.
Specials.OVERRIDES = {
  SelectApricornForKurt = "Polished's Apricorns are in the Apricorn Box, not the bag, and Kurt takes several",
  MoveTutor = "Polished's script names the move (setval MOVE); Crystal's names one of its three tutor moves",
  PlayCurMonCry = "the mon a cart special picked (Rei's blessing), as wCurPartySpecies",
  CheckMagikarpLength = "Polished's length (its DVs, its compare, millimetres) and the measure line (Magikarp.lua)",
  MagikarpHouseSign = "the record in millimetres, and the line with its holder (Magikarp.lua)",
  SnorlaxAwake = "Polished checks the music only; Crystal's also wants five cells beside its own Snorlax",
}

-- engine/events/haircut_etc.asm, MassageOrHaircut: Rei's blessing
-- (Data_ReiBlessing) and the Cianwood photograph (Data_CianwoodPhotograph)
-- both answer 2 on either row, with HAPPINESS_BLESSING and
-- HAPPINESS_PHOTOGRAPH.  No mon picked is 0; an egg is 1 (Polished's .egg;
-- Crystal's answers 0).  The mon is the current one after it: PlayCurMonCry,
-- and a `pokepic 0` or `cry 0` (ScriptLink), read it.
function Specials.massage(vm, kind)
  local S = require("src.script.gen2.Specials").shared
  local _, mon = S.selectMon(vm, "choose")
  if not mon then return answer(vm, 0) end
  if require("src.core.gen2.Breeding").isEgg(mon) then return answer(vm, 1) end
  S.nameMon(vm, mon.nickname or mon.species)
  local h = S.hooks(vm)
  vm.cartCurSpecies = h.monIndex and h.monIndex(mon.species) or nil
  answer(vm, 2)
  require("src.core.gen2.Happiness").change(mon, kind)
end
Specials.HANDLERS.ReiBlessing = function(vm) Specials.massage(vm, "BLESSING") end
-- Daisy's massage in Blue's house (Data_DaisyMassage: HAPPINESS_GROOMING).
Specials.HANDLERS.DaisyMassage = function(vm) Specials.massage(vm, "GROOMING") end
Specials.HANDLERS.CianwoodPhotograph = function(vm) Specials.massage(vm, "PHOTOGRAPH") end

-- PlayCurMonCry: wCurPartySpecies, the mon the special before it picked.
Specials.HANDLERS.PlayCurMonCry = function(vm)
  if vm.cartCurSpecies and vm.cryFn then return vm.cryFn(vm.cartCurSpecies) end
  local fn = require("src.script.gen2.Vm").SPECIALS.PlayCurMonCry
  if fn then fn(vm) end
end

-- engine/events/move_tutor.asm, Special_MoveTutor: hScriptVar is the move
-- (Polished's number, `setval CHARM`), or 0 for the move reminder.  The
-- party list and the learning are the engine's tutor screen, which reads
-- each species' TM/HM and tutor lists (Polished's, from the cache).  TRUE
-- (0) when a move was learned, -1 otherwise.
Specials.HANDLERS.MoveTutor = function(vm)
  local S = require("src.script.gen2.Specials").shared
  local h = S.hooks(vm)
  local index = vm.scriptVar or 0
  -- 0: the move reminder (Relearn.lua sets Specials.relearner).
  if index == 0 and Specials.relearner then return answer(vm, Specials.relearner(vm)) end
  local moveId = index ~= 0 and Specials.state.moveOrder and Specials.state.moveOrder[index] or nil
  if not (moveId and h.pushScreen) then return answer(vm, 255) end
  local d = S.data(vm)
  local def = d and d.moves and d.moves[moveId]
  local learned = S.block(vm, function(done)
    local ok = h.pushScreen("Gen2MoveTutor", {
      move = moveId,
      moveName = (def and def.name) or moveId,
      onDone = function(taught) done(taught and true or false) end,
    })
    if not ok then done(false) end
  end)
  answer(vm, learned and 0 or 255)
end

-- engine/events/prof_oaks_pc.asm, CountSeen: TRUE when the Pokedex has
-- seen at least the 16-bit hScriptVar (`setval16 NUM_POKEMON` for Oak's
-- Oval Charm).
Specials.HANDLERS.CountSeen = function(vm)
  local world = vm.specials and vm.specials.world
  local save = world and world.game and world.game.save
  answer(vm, Specials.countSeen(save) >= Specials.wanted(vm) and 1 or 0)
end

-- The Pokedex's seen count.
function Specials.countSeen(save)
  local n = 0
  for _, seen in pairs(save and save.pokedex and save.pokedex.seen or {}) do
    if seen then n = n + 1 end
  end
  return n
end

-- The Pokedex's caught count.
function Specials.countCaught(save)
  local n = 0
  for _, caught in pairs(save and save.pokedex and save.pokedex.caught or {}) do
    if caught then n = n + 1 end
  end
  return n
end

-- hScriptVar as the 16-bit number setval16 wrote (ScriptLink keeps the high
-- byte on the VM).
function Specials.wanted(vm)
  return (vm.cartScriptVarHigh or 0) * 256 + (vm.scriptVar or 0)
end

-- The specials another module answers (it sets Specials.HANDLERS[name] in
-- its apply), and which.
Specials.ELSEWHERE = {
  SpecialBeastsCheck = "Beasts.lua",
  SpecialBirdsCheck = "Beasts.lua",
  SpecialDuoCheck = "Beasts.lua",
  RespawnOneOffs = "Beasts.lua (the one-offs and the beasts)",
  WonderTrade = "WonderTrade.lua",
  CheckMagikarpLength = "Magikarp.lua",
  MagikarpHouseSign = "Magikarp.lua",
  PickPsychicInverParty = "Inver.lua",
  CelebiShrineEvent = "Celebi.lua",
}

-- The specials no script of the cart runs any more, and why.
Specials.GONE = {
  JudgeMachine = "the Judge Machine was taken out; PokecomTables.lua drops its bg events",
}

-- The stretch's specials (and the std scripts') left as no-ops, and why.
Specials.LATER = {
  ShowItemIcon = "the item's icon beside the text box: phase 7, with the overworld's visual leftovers",
  ShowKeyItemIcon = "the same, for a key item",
  TownMap = "the std script's Town Map: phase 7 (the engine's OverworldTownMap is Crystal's screen)",
}

-- engine/pc/bills_pc.asm: a gift mon (the Odd Egg, Mr. Pokemon's egg) that
-- did not fit in the party went to a box.  Polished moves on to the next box
-- when the current one is full and says so; the engine's givepoke only ever
-- uses the current box, so the box is always the current one (FALSE), and
-- its name is Polished's default, "Box 1".
Specials.HANDLERS.CurBoxFullCheck = function(vm) answer(vm, 0) end
Specials.HANDLERS.GetCurBoxName = function(vm)
  local world = vm.specials and vm.specials.world
  local save = world and world.game and world.game.save
  vm:setStringBuffer(Specials.boxName(save))
end

-- The current box's name: the player's, or Polished's "Box N".
function Specials.boxName(save, index)
  index = math.floor(tonumber(index or (save and save.currentBox)) or 1)
  local given = save and save.boxNames and save.boxNames[index]
  if type(given) == "string" and given ~= "" and given ~= ("BOX" .. index) then return given end
  return "Box " .. index
end

-- engine/events/overcast.asm (Overcast.lua): the rainy maps' callbacks
-- read it to pick their blocks.
Specials.HANDLERS.GetOvercastIndex = function(vm)
  local world = vm.specials and vm.specials.world
  answer(vm, Specials.state.overcast and Specials.state.overcast.forWorld(world) or 0)
end

-- SpecialSnorlaxAwake (engine/events/specials.asm): TRUE while the map's
-- music is the Poke Flute channel, nothing else.  The engine's SnorlaxAwake
-- is Crystal's, which also wants the player on one of five cells beside
-- Crystal's Snorlax (34,8 in Vermilion): Polished's two Snorlax stand
-- elsewhere (Vermilion's at 35,18, Route 7's at 1,0) and never woke.
Specials.POKE_FLUTE_SONG = "Music_PokeFluteChannel"
Specials.HANDLERS.SnorlaxAwake = function(vm)
  local h = (vm and vm.specials) or {}
  local song = h.currentMusic and h.currentMusic()
  answer(vm, song == Specials.POKE_FLUTE_SONG and 1 or 0)
end

-- Celadon (Celadon.lua): Mr. Hyper, the mint tea, Eusine.
local function celadon() return Specials.state.celadon or require("cart.runtime.Celadon") end

Specials.HANDLERS.HyperTrain = function(vm)
  local S = require("src.script.gen2.Specials").shared
  local C = celadon()
  local _, mon = S.selectMon(vm, "choose")
  if not mon then return answer(vm, 0) end
  if C.isEgg(mon) then
    vm:showRaw(C.TEXT.hyperEgg)
    return answer(vm, 0)
  end
  S.nameMon(vm, mon.nickname or mon.species)
  local env = Specials.state.people and Specials.state.people.state.env
  local mode = ((Specials.state.stats and Specials.state.stats.settings()) or {}).evs or "modern"
  -- Phase 30 (GoldCap.lua): a cap that trains six first asks ALL.  The
  -- script's takeitem is the cart's (cart_hyper_take) and takes what
  -- vm.cartHyperSpend names.
  vm.cartHyperSpend = "BOTTLE_CAP"
  local GoldCap = Specials.state.goldCap or require("cart.runtime.GoldCap")
  local gold = env and env.count and GoldCap.spendFor(env.save and env.save() or nil, env.count)
  if gold then
    S.showRawHeld(vm, gold == GoldCap.ID and C.TEXT.hyperAll or C.TEXT.hyperAllCasual)
    if coroutine.yield({ kind = "yesorno" }) then
      local keys, why = C.hyperTrainAll(mon, mode, S.data(vm))
      if not keys then
        vm:showRaw(C.TEXT[({ level = "hyperLevel", effort = "hyperEffort", already = "hyperAlready" })[why]])
        return answer(vm, 0)
      end
      vm.cartHyperSpend = gold
      return answer(vm, 1)
    end
  end
  -- One stat: an ordinary cap if there is one, else the gold one.
  if gold and env.count("BOTTLE_CAP") < 1 then vm.cartHyperSpend = gold end
  local choice
  if env and env.menu then
    local text = C.TEXT.hyperWhich:gsub("{STRBUF}", function() return vm.stringBuffer or "" end)
    choice = S.block(vm, function(done) env.menu(text, C.hyperMenu(), done, "2d") end)
  else
    S.showRawHeld(vm, C.TEXT.hyperWhich)
    choice = coroutine.yield({ kind = "menu", style = "2d", header = C.hyperMenu() })
  end
  local key = C.HYPER_STATS[tonumber(choice) or 0]
  if not key then return answer(vm, 0) end
  local why = C.hyperRefusal(mon, key, mode)
  if why then
    vm:showRaw(C.TEXT[({ level = "hyperLevel", effort = "hyperEffort", already = "hyperAlready" })[why]])
    return answer(vm, 0)
  end
  C.hyperTrain(mon, key, S.data(vm))
  answer(vm, 1)
end

Specials.HANDLERS.MintTeaPickMon = function(vm)
  local S = require("src.script.gen2.Specials").shared
  local _, mon = S.selectMon(vm, "choose")
  vm.cartMintTeaMon = nil
  if not mon then return answer(vm, 0) end
  if celadon().isEgg(mon) then return answer(vm, 1) end
  S.nameMon(vm, mon.nickname or mon.species)
  local h = S.hooks(vm)
  vm.cartCurSpecies = h.monIndex and h.monIndex(mon.species) or nil
  vm.cartMintTeaMon = mon
  answer(vm, 2)
end

Specials.HANDLERS.MintTeaChangeNature = function(vm)
  local S = require("src.script.gen2.Specials").shared
  local C = celadon()
  local mem = vm.mem or {}
  local liked, disliked = mem[C.MINT_TEA_LIKED] or 0, mem[C.MINT_TEA_DISLIKED] or 0
  local mon = vm.cartMintTeaMon
  if mon then C.brew(mon, C.mintNature(liked, disliked), S.data(vm)) end
  answer(vm, disliked - liked)
end

Specials.HANDLERS.SpecialSeenMon = function(vm)
  local save = (vm.specials and vm.specials.world and vm.specials.world.game or {}).save
  local high = vm.cartScriptVarHigh or 0
  local index = (vm.scriptVar or 0) % 256 + (math.floor(high / 32) % 2) * 256
  local species = Specials.state.speciesByIndex and Specials.state.speciesByIndex[index]
  if save and species then
    save.pokedex = save.pokedex or {}
    save.pokedex.seen = save.pokedex.seen or {}
    save.pokedex.seen[species] = true
  end
end

-- The south of Kanto.

-- CheckForSurfingPikachu: the mon CheckPartyMove finds for Surf (the
-- engine's World:partyMoveUser with the cart's HM-in-the-bag rule,
-- FieldMoveRules.lua) is a Pikachu (its species byte; the ext bit only rules out the species 256
-- above it).  Victor in Route 19's beach house asks it.
Specials.HANDLERS.CheckForSurfingPikachu = function(vm)
  local world = vm.specials and vm.specials.world
  local mon = world and world.partyMoveUser and world:partyMoveUser("SURF")
  answer(vm, mon and mon.species == "PIKACHU" and 1 or 0)
end

-- CheckIfTrendyPhraseIsLucky: TRUE when the trendy phrase reads "Lucky".
-- The phrase is "Nothing" from the new game until Shamouti's hotel
-- (SpecialTrendyPhrase) names it; the cart keeps it in
-- save.trendyPhrase.  Lucky Island and Route 13's old man ask it.
Specials.DEFAULT_TRENDY_PHRASE = "Nothing"
Specials.HANDLERS.CheckIfTrendyPhraseIsLucky = function(vm)
  local world = vm.specials and vm.specials.world
  local save = world and world.game and world.game.save
  local phrase = save and save.trendyPhrase or Specials.DEFAULT_TRENDY_PHRASE
  answer(vm, phrase == "Lucky" and 1 or 0)
end

-- The handler for a special's name, or nil for the engine's.
function Specials.handler(name)
  return name and Specials.HANDLERS[name] or nil
end

-- The text's {NUM} (a `text_decimal`, which the engine's extractor keeps
-- as a marker with no address) is the number the last special that counts
-- left on the VM (vm.cartNum).  A patch of Vm.showText and Vm.showRaw.
-- A text whose numbers no special leaves (a sign's `text_decimal`s of WRAM)
-- has a function in Specials.TEXT_NUMBERS, by text key: its array fills the
-- {NUM}s in order.
Specials.TEXT_NUMBERS = {}

-- A {PLURAL} after the number (the contest's "You still
-- have 5 minutes left.") pluralizes the word before it by that number:
-- `setquantity` wrote it, and TextCommand_PLURAL reads the same quantity.
local function fillNumbers(body, nums)
  if type(body) ~= "string" or nums == nil or not body:find("{NUM}", 1, true) then return body end
  local count
  if type(nums) == "table" then
    local i = 0
    count = tonumber(nums[1])
    body = body:gsub("{NUM}", function() i = i + 1 return tostring(nums[i] or 0) end)
  else
    count = tonumber(nums)
    body = body:gsub("{NUM}", tostring(nums))
  end
  if count and body:find("{PLURAL}", 1, true) then
    body = require(RUNTIME .. "RomTextFixes").resolvePlural(body, count)
  end
  return body
end
Specials.fillNumbers = fillNumbers

function Specials.patchNumbers(Vm)
  local function fill(vm, body, nums) return fillNumbers(body, nums or vm.cartNum) end
  local showRaw = Patch.original(Vm, "showRaw")
  local showText = Patch.original(Vm, "showText")
  Patch.wrap(Vm, "showRaw", function(self, body, ...) return showRaw(self, fill(self, body), ...) end)
  Patch.wrap(Vm, "showText", function(self, key, ...)
    local body = key and self.text and self.text[key]
    local numbers = key and Specials.TEXT_NUMBERS[key]
    local nums = numbers and numbers(self) or self.cartNum
    if type(body) == "string" and nums ~= nil and body:find("{NUM}", 1, true) then
      local text = self.text
      local filled = fill(self, body, nums)
      local saved = text[key]
      text[key] = filled
      local ok, a, b = pcall(showText, self, key, ...)
      text[key] = saved
      if not ok then error(a, 0) end
      return a, b
    end
    return showText(self, key, ...)
  end)
end

-- engine/events/shuckle.asm, ReturnShuckie: the engine's routine, with
-- Polished's OT (SpecialShuckleOTAndExtra, "Kirk") and ID (KIRK_SHUCKIE_ID,
-- constants/misc_constants.asm); Crystal's are "MANIA" and the same 518.
-- The gift itself is a `givepoke` with that OT and ID (ScriptLink).
Specials.SHUCKIE_OT, Specials.SHUCKIE_ID = "Kirk", 518

-- engine/events/specials.asm, Special_FindThatSpecies: TRUE
-- when the party holds the species `setmonval` left (hScriptVar, its form
-- byte in hScriptVar+1).  FindThatSpecies compares the form only when the
-- byte names one, and does not skip eggs.  The Lake's Magikarp guru asks it.
Specials.HANDLERS.FindThatSpecies = function(vm)
  local world = vm.specials and vm.specials.world
  local save = world and world.game and world.game.save
  local high = vm.cartScriptVarHigh or 0
  local index = (vm.scriptVar or 0) % 256 + (math.floor(high / 32) % 2) * 256
  local species = Specials.state.speciesByIndex and Specials.state.speciesByIndex[index]
  local form = high % 32
  for _, mon in ipairs(save and save.party or {}) do
    if species and mon.species == species then
      local Forms = Specials.state.forms
      if form == 0 or not Forms or Forms.numberOf(mon.species, Forms.of(mon)) == form then
        return answer(vm, 1)
      end
    end
  end
  answer(vm, 0)
end

-- engine/events/specials.asm, Special_FindThatSpeciesYourTrainerID (phase
-- 13, PR 2): FindThatSpecies, and the mon's OT ID the player's
-- (_FindThatSpeciesYourTrainerID).  Elm asks it for the Togepi line once
-- the egg has hatched; a mon with no OT ID recorded counts as the player's,
-- as in the engine's own FindPartyMonThatSpeciesYourTrainerID.
Specials.HANDLERS.FindThatSpeciesYourTrainerID = function(vm)
  local world = vm.specials and vm.specials.world
  local save = world and world.game and world.game.save
  local myId = save and save.player and save.player.id
  local high = vm.cartScriptVarHigh or 0
  local index = (vm.scriptVar or 0) % 256 + (math.floor(high / 32) % 2) * 256
  local species = Specials.state.speciesByIndex and Specials.state.speciesByIndex[index]
  local form = high % 32
  for _, mon in ipairs(save and save.party or {}) do
    if species and mon.species == species and (myId == nil or mon.otId == nil or mon.otId == myId) then
      local Forms = Specials.state.forms
      if form == 0 or not Forms or Forms.numberOf(mon.species, Forms.of(mon)) == form then
        return answer(vm, 1)
      end
    end
  end
  answer(vm, 0)
end

-- The item maniacs (ItemManiacs.lua).  Special_ChooseItem
-- opens the pack as a chooser (`give`: no field effect runs) and leaves the
-- item in wCurItem, where the script's `readmem` reads it for `takeitem
-- ITEM_FROM_MEM`; a TM or a key item gets "That item can't be selected."
-- and the pack again.  The price specials answer TRUE with the price as
-- the {NUM} of the next text (hMoneyTemp), Give_hMoneyTemp pays it.
Specials.state.chosenItem = nil
Specials.state.moneyTemp = 0

local function maniacs()
  return Specials.state.itemManiacs or require("cart.runtime.ItemManiacs")
end

-- The item a pick left, as the engine's record ({ id, index, pocket }).
function Specials.chooseItemWith(vm, pick)
  local M = maniacs()
  Specials.state.chosenItem = nil
  while true do
    local item = pick()
    if not item then return answer(vm, 0) end
    if M.selectable(item.pocket) then
      Specials.state.chosenItem = item
      vm.curItem = item.index
      vm.mem = vm.mem or {}
      vm.mem[M.CUR_ITEM_ADDRESS] = (item.index or 0) % 256
      return answer(vm, 1)
    end
    vm:showRaw(M.CANT_SELECT)
  end
end

Specials.HANDLERS.ChooseItem = function(vm)
  local EngineSpecials = require("src.script.gen2.Specials")
  local h = vm.specials or {}
  local world = h.world
  local game = world and world.game
  if not (game and game.stack) then return answer(vm, 0) end
  local items = game.data and game.data.items or {}
  Specials.chooseItemWith(vm, function()
    return EngineSpecials.block(vm, function(done)
      require("src.ui.Screens").push(game, "Gen2PackMenu", {
        save = game.save, give = true,
        onChoose = function(itemId)
          game.stack:pop()
          local def = items[itemId]
          done({ id = itemId, index = def and def.index, pocket = def and def.pocket or "ITEM" })
        end,
        onClose = function()
          game.stack:pop()
          done(nil)
        end,
      })
    end)
  end)
end

local function maniacPrice(kind)
  return function(vm)
    local item = Specials.state.chosenItem
    local price = item and maniacs().price(kind, item.id)
    if not price then return answer(vm, 0) end
    Specials.state.moneyTemp = price
    vm.cartNum = price
    answer(vm, 1)
  end
end
Specials.HANDLERS.GetGourmetManiacPrice = maniacPrice("gourmet")
Specials.HANDLERS.GetOreManiacPrice = maniacPrice("ore")
Specials.HANDLERS.GetFossilManiacPrice = maniacPrice("fossil")

-- GiveMoney caps wMoney at MAX_MONEY (999999).
Specials.MAX_MONEY = 999999
Specials.HANDLERS.Give_hMoneyTemp = function(vm)
  local world = vm.specials and vm.specials.world
  if world and world.money and world.setMoney then
    world:setMoney(0, math.min(Specials.MAX_MONEY, world:money(0) + (Specials.state.moneyTemp or 0)))
  end
end

-- engine/events/hidden_power_guru.asm, Special_HiddenPowerGuru (phase 9,
-- PR 2): 0 for no mon, 1 for an egg, 2 with the mon's name in
-- wStringBuffer3 and its Hidden Power's type name in wStringBuffer1.
Specials.HANDLERS.HiddenPowerGuru = function(vm)
  local S = require("src.script.gen2.Specials").shared
  local _, mon = S.selectMon(vm, "choose")
  if not mon then return answer(vm, 0) end
  if require("src.core.gen2.Breeding").isEgg(mon) then return answer(vm, 1) end
  local Stats = Specials.state.stats
  local typeId = Stats and Stats.hiddenPowerType(mon.dvs) or "NORMAL"
  local names = Specials.state.typeNames or {}
  local monName = mon.nickname or mon.name
  if not monName then
    S.nameMon(vm, mon.species)
    monName = vm.stringBuffer
  end
  local TextBuffers = Specials.state.textBuffers
  if TextBuffers then TextBuffers.put(vm, TextBuffers.ADDRESS[0], monName) end
  vm:setStringBuffer(names[typeId] or typeId)
  answer(vm, 2)
end

-- The Move Deleter's lines (engine/events/move_deleter.asm)
-- were Crystal's literals the cart overrode through `strings`; gen1recomp
-- v0.4.7 prints them from the ROM's text by label (MoveDeletion.*), which
-- RomTextFixes.lua points at Polished's (_Deleter*).  Phase 35, PR 3.

function Specials.apply(mod, cache)
  Specials.patchNumbers(require("src.script.gen2.Vm"))
  local engine2 = require("src.script.gen2.Specials")
  engine2.MANIA_OT, engine2.MANIA_OT_ID = Specials.SHUCKIE_OT, Specials.SHUCKIE_ID
  Specials.state.apricornBox = require(mod.path:gsub("[/\\]", ".") .. ".runtime.ApricornBox")
  Specials.state.overcast = require(mod.path:gsub("[/\\]", ".") .. ".runtime.Overcast")
  Specials.state.apricornNames = cache and (cache:data("names") or {}).apricorns or nil
  local okUi, summaryUi = pcall(function() return cache and cache:data("summary_ui") end)
  Specials.state.apricornUi = okUi and summaryUi or nil
  Specials.state.moveOrder = cache and (cache:data("constants") or {}).moveOrder or nil
  local runtime = mod.path:gsub("[/\\]", ".") .. ".runtime."
  Specials.state.forms = require(runtime .. "Forms")
  Specials.state.stats = require(runtime .. "battle.Stats")
  Specials.state.textBuffers = require(runtime .. "TextBuffers")
  Specials.state.itemManiacs = require(runtime .. "ItemManiacs")
  Specials.state.celadon = require(runtime .. "Celadon")
  Specials.state.people = require(runtime .. "GoldenrodPeople")
  Specials.state.goldCap = require(runtime .. "GoldCap")
  local byIndex = {}
  for id, mon in pairs(cache and cache:data("pokemon") or {}) do
    if type(mon) == "table" and mon.index then byIndex[mon.index] = id end
  end
  Specials.state.speciesByIndex = byIndex
  local okC, chart = pcall(cache.data, cache, "type_chart")
  Specials.state.typeNames = okC and type(chart) == "table" and chart.names or nil
  mod.events:on("battle.ended", function(ev)
    Specials.state.lastResult = ev and ev.result
  end)
  Specials.patchNickname(require("src.script.gen2.Specials"))
end

-- The engine's GiveANickname_YesNo (Specials.askNickname, after `givepoke`
-- and the contest) names the mon with the `monName` hook, which takes a
-- species INDEX, but passes the species id: the hook found nothing and the
-- line read "the TYROGUE you received?".  For the length of the call the
-- hook also answers an id with the species' name.
function Specials.patchNickname(EngineSpecials)
  local ask = EngineSpecials.askNickname
  if not ask or EngineSpecials.cartNicknamePatched then return end
  EngineSpecials.cartNicknamePatched = true
  EngineSpecials.askNickname = function(vm, mon, ...)
    local h = vm and vm.specials
    local monName = h and h.monName
    if not monName then return ask(vm, mon, ...) end
    h.monName = function(x)
      if type(x) == "string" then
        local world = h.world
        local pokemon = world and world.game and world.game.data and world.game.data.pokemon
        local def = pokemon and pokemon[x]
        if def and def.name then return def.name end
      end
      return monName(x)
    end
    -- No pcall: the call yields (the yes/no, the naming screen).
    local results = { ask(vm, mon, ...) }
    h.monName = monName
    return unpack(results)
  end
end

return Specials
