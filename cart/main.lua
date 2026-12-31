-- Polished Crystal as a gen1recomp cart (docs/dev/phase2-plan.md).
--
-- This file only plugs the runtime modules in, in order.  Each module says
-- which engine mechanism it uses (registry, hook, patch or copy), and every
-- patch or copy is listed in docs/dev/cart-seams.md (by function in
-- docs/dev/seams-index.md).
--
-- After the cache is ready, the wiring is a table of rows in load order,
-- each with a name and a function: the
-- rows share the locals declared above them and run one after the other.
-- A row that fails stops the load with its name and the number of engine
-- patches already made (Patch.registry), instead of a bare error from
-- somewhere inside.
return function(mod)
  local clock = rawget(_G, "love") and love.timer and love.timer.getTime or os.clock
  local bootStarted = clock()
  local runtime = mod.path:gsub("[/\\]", ".") .. ".runtime."
  -- The drivers' runs (tools/cart_run.sh sets DRIVER_SEED): the RNG is
  -- pinned from here, before the boot rolls a new game's trainer ID, so
  -- that two runs of the same tree print the same transcript
  -- (tools/transcript_diff.sh).
  -- A player's run seeds math.random here, once (the audit's M1): LOVE
  -- seeds only love.math, and the cart's bare math.random calls (the Lucky
  -- Number, the weather, Inver's party) gave the same rolls on every boot.
  local driverSeed = tonumber(os.getenv("DRIVER_SEED") or "")
  if driverSeed and rawget(_G, "love") and love.math then
    love.math.setRandomSeed(driverSeed)
    math.randomseed(driverSeed)
  elseif rawget(_G, "love") and love.math then
    math.randomseed(love.math.random(1, 2147483646))
  else
    math.randomseed(os.time())
  end
  local Log = require(runtime .. "Log")
  -- The engine the cart was written for (EngineCheck.lua): another one
  -- stops the load here, before anything is patched.
  do
    local EngineCheck = require(runtime .. "EngineCheck")
    local why = EngineCheck.run(EngineCheck.engine(), os.getenv("GLEAMING_ANY_ENGINE") == "1")
    if why then Log.say("engine: %s", why) end
  end
  local Cache = require(runtime .. "Cache")
  local Import = require(runtime .. "Import")
  local Convert = require(runtime .. "Convert")
  local DataRouting = require(runtime .. "DataRouting")
  local Species = require(runtime .. "Species")
  local MapPalettes = require(runtime .. "MapPalettes")
  local Boot = require(runtime .. "Boot")
  local Decorations = require(runtime .. "Decorations")
  local Objects = require(runtime .. "Objects")
  local ScriptLink = require(runtime .. "ScriptLink")
  local InitialEvents = require(runtime .. "InitialEvents")
  local Audio = require(runtime .. "Audio")
  local Encounters = require(runtime .. "Encounters")
  local MoveSplit = require(runtime .. "MoveSplit")
  local Items = require(runtime .. "Items")
  local Trainers = require(runtime .. "Trainers")
  local Identity = require(runtime .. "battle.Identity")
  local Rules = require(runtime .. "battle.Rules")
  local Moves = require(runtime .. "battle.Moves")
  local Abilities = require(runtime .. "battle.Abilities")
  local Abilities2 = require(runtime .. "battle.Abilities2")
  local FieldAbilities = require(runtime .. "battle.FieldAbilities")
  local HeldItems = require(runtime .. "battle.HeldItems")
  local HeldItems2 = require(runtime .. "battle.HeldItems2")
  local Berries = require(runtime .. "battle.Berries")
  local BattleTexts = require(runtime .. "BattleTexts")
  local Hud = require(runtime .. "ui.Hud")
  local Summary = require(runtime .. "ui.Summary")
  local CaughtData = require(runtime .. "CaughtData")
  local Party = require(runtime .. "ui.Party")
  local ItemUse = require(runtime .. "ItemUse")
  local Fishing = require(runtime .. "Fishing")
  local Evolutions = require(runtime .. "Evolutions")
  local Specials = require(runtime .. "Specials")
  local CatchLesson = require(runtime .. "CatchLesson")
  local Whiteout = require(runtime .. "battle.Whiteout")
  local DoubleFaint = require(runtime .. "battle.DoubleFaint")

  Log.say("boot: modules loaded in %.2f s", clock() - bootStarted)
  local cache = Cache.new(mod)
  -- A cache that cannot be made stops the load with a sentence the
  -- launcher shows (the audit's M6), instead of a mod that loads and does
  -- nothing.
  local ok, fresh = Import.ensure(mod, cache)
  if not ok then
    Log.say("the cache is not ready; Polished stays off")
    error("Gleaming Crystal: " .. tostring(fresh or "the ROM cache could not be made."), 0)
  end
  local cacheTime = clock() - bootStarted
  local okC, whyC = Convert.ensure(mod, cache, fresh)
  if not okC then
    Log.say("the conversion failed; Polished stays off")
    error("Gleaming Crystal could not convert " .. tostring(whyC or "the ROM's data") .. ".", 0)
  end
  Log.say("cache ready: %s", cache.root)
  if fresh then
    local okR, removed = pcall(cache.removeOlder, cache)
    if okR and removed > 0 then Log.say("removed %d caches of older formats", removed) end
  end

  -- The locals the rows share, declared here and set by the rows in order.
  local NewGame, Options, OrangeGyms, Rivals, World, applied, audioStarted, bytes
  local decoRows, decoWhy, heard, link, lists, place, placed, split
  local why, wild
  local rows = {}
  local function row(name, apply) rows[#rows + 1] = { name = name, apply = apply } end

  -- The moves the cart adds (NewMoves.lua), into the cache's moves table
  -- before anything reads it.
  row("NewMoves.apply", function()
    require(runtime .. "NewMoves").apply(cache, Log)
  end)
  -- Polished's data where the engine reads it.
  row("DataRouting.apply", function()
    DataRouting.apply(mod, cache)
  end)
  -- Phantom Force's charge line (NewMoves.lua), once the ROM's lines are in.
  row("NewMoves.patch", function()
    require(runtime .. "NewMoves").patch(mod, Log)
  end)
  -- The Route 38 aide's Soothe Bell, in place of the Linking Cord.
  row("OaksAides.apply", function()
    local data = mod.game and mod.game.data
    local rowsChanged, lines = require(runtime .. "OaksAides").apply(
      data and data.gen2Scripts, data and data.gen2Text, cache:data("items"))
    Log.say("oak's aides: %d gift rows and %d lines changed", rowsChanged, lines)
  end)
  -- Gifts taken out (GBC Sounds, for now).
  row("RemovedGifts.apply", function()
    local data = mod.game and mod.game.data
    local gifts, lines = require(runtime .. "RemovedGifts").apply(
      data and data.gen2Scripts, data and data.gen2Text, cache:data("items"))
    Log.say("removed gifts: %d gifts and %d lines", gifts, lines)
  end)
  -- Mom's weekday and DST questions out (the game keeps its own clock).
  row("MomClockQuestions.apply", function()
    local data = mod.game and mod.game.data
    local rows2, lines = require(runtime .. "MomClockQuestions").apply(
      data and data.gen2Scripts, data and data.gen2Text)
    Log.say("mom's clock questions: %d rows and %d lines taken out", rows2, lines)
  end)
  -- Polished's wording for the Crystal labels the engine
  -- prints that Polished names differently, and the code strings.
  row("RomTextFixes.apply", function()
    require(runtime .. "RomTextFixes").apply(mod, cache, Log)
  end)
  -- Playtest (2026-11-16): Polished's moves without a Crystal animation
  -- borrow the closest one (battle/MoveAnims.lua).
  row("MoveAnims.apply", function()
    local MoveAnims = require(runtime .. "battle.MoveAnims")
    local function fill()
      local data = mod.game and mod.game.data
      if not (data and data.gen2BattleAnims) or data.gen2BattleAnims.cartMoveAnims then return end
      local added, missing = MoveAnims.apply(data.gen2BattleAnims)
      data.gen2BattleAnims.cartMoveAnims = true
      Log.say("move anims: %d of Polished's moves borrow a Crystal animation%s", added,
        #missing > 0 and (" (missing: " .. table.concat(missing, ", ") .. ")") or "")
    end
    fill()
    mod.events:on("game.ready", fill)
  end)
  -- The animation commands, and the loop count fix that holds for
  -- Crystal's animations too (battle/anims/Commands.lua), with or without
  -- Polished's animations in the cache.
  row("AnimCommands.install", function()
    require(runtime .. "battle.anims.Commands").install(require("src.battle.gen2.AnimRunner"),
      require(runtime .. "Patch"))
  end)
  -- Sprites in Game Boy priority (the lower OAM index in front) for every
  -- battle animation (battle/anims/Play.lua).
  row("AnimPriority.apply", function()
    require(runtime .. "battle.anims.Play").applyPriority(require(runtime .. "Patch"))
  end)
  -- Polished's own move animations, for the moves switched on and ready
  -- (battle/anims/Play.lua; docs/dev/polished-anims-plan.md).
  row("PolishedAnims.apply", function()
    local okD, anims = pcall(cache.data, cache, "polished_battle_anims")
    if not okD then
      Log.say("polished anims: none in the cache (%s)", tostring(anims))
      return
    end
    local okA, audio = pcall(cache.data, cache, "audio")
    local okU, summaryUi = pcall(cache.data, cache, "summary_ui")
    local playing, fallback = require(runtime .. "battle.anims.Play").apply({
      data = DataRouting.rebase(anims, cache.root),
      sfxOrder = okA and audio and audio.sfxOrder or nil,
      root = cache.root,
      itemColors = okU and summaryUi and summaryUi.itemColors or nil,
      Patch = require(runtime .. "Patch"),
      Log = Log,
    })
    Log.say("polished anims: %d moves play Polished's animation, %d keep their fallback",
      playing, fallback)
  end)
  -- Playtest (2026-11-16): actors the ROM hides off the Game Boy's screen.
  row("WideScenes.apply", function()
    local data = mod.game and mod.game.data
    local done, missed = require(runtime .. "WideScenes").apply(data and data.gen2Maps, data and data.gen2Scripts)
    if #missed > 0 then
      Log.say("wide scenes: %d fixed, left as the ROM has them: %s", done, table.concat(missed, ", "))
    end
  end)
  -- The ROM's lines for the scenes the cart scripts.
  row("RomLines.bind", function()
    do
      local okT, romText = pcall(cache.data, cache, "rom_text")
      local data = mod.game and mod.game.data
      require(runtime .. "RomLines").bind(okT and romText or nil, data and data.gen2Text)
    end
  end)
  -- Polished's items first, so its evolution items are there
  -- for the species.
  row("Items.apply", function()
    Items.apply(mod, cache, Log)
  end)
  -- Polished's items used from the bag, and its fishing.
  row("ItemUse.apply", function()
    ItemUse.apply(mod, cache, Items, Log, Identity)
  end)
  row("Fishing.apply", function()
    Fishing.apply(mod, cache, Log)
  end)
  -- Polished's move effects, before the moves that use them.
  row("Moves.register", function()
    Moves.register(mod, Log)
  end)
  -- The records a move an ability blocks or checks
  -- runs as.
  row("Abilities.register", function()
    Abilities.register(mod, Log)
  end)
  row("Abilities2.register", function()
    Abilities2.register(mod, Log)
  end)
  -- Polished's evolution methods, before the species that
  -- use them.
  row("Evolutions.register", function()
    Evolutions.register(mod, Items, Log)
  end)
  row("Species.apply", function()
    Species.apply(mod, cache)
  end)
  row("Evolutions.apply", function()
    Evolutions.apply(mod, cache, Items, ItemUse, Log)
  end)
  -- Polished's trainer classes, once its species and moves
  -- are in.
  -- gpicart's extra rivals' classes, into the cache's trainer
  -- table before the registry, the AI and the dressing read it.
  row("Rivals", function()
    Rivals = require(runtime .. "Rivals")
    Log.say("rivals: %d extra classes", Rivals.prepare(cache:data("trainers")))
  end)
  row("OrangeGyms", function()
    OrangeGyms = require(runtime .. "OrangeGyms")
    Log.say("orange gyms: %d leader classes", OrangeGyms.prepare(cache:data("trainers")))
  end)
  -- Amelia, Route 16's flyer (docs/dev/super-fly-plan.md): her class.
  row("Amelia.prepare", function()
    Log.say("amelia: class %s", tostring(require(runtime .. "Amelia").prepare(cache:data("trainers"))))
  end)
  -- Team Rocket's teams, rewritten (docs/dev/rocket-teams-plan.md).
  row("RocketTeams.prepare", function()
    Log.say("rocket teams: %d rows", require(runtime .. "RocketTeams").prepare(cache:data("trainers")))
  end)
  -- Olivine Gym's two trainers battle: their parties.
  -- Koga's Forretress and Lance's Hyper Beams (every DIFFICULTY).
  row("BossEdits.prepare", function()
    Log.say("boss edits: %d", require(runtime .. "battle.BossEdits").prepare(cache:data("trainers")))
  end)
  row("OlivineGymTrainers.prepare", function()
    Log.say("olivine gym: %d parties", require(runtime .. "OlivineGymTrainers").prepare(cache:data("trainers")))
  end)
  -- The annex's Frontier Brains' classes.
  row("annex.Brains.prepare", function()
    Log.say("annex brains: %d classes", require(runtime .. "annex.Brains").prepare(cache:data("trainers")))
  end)
  row("Trainers.apply", function()
    Trainers.apply(mod, cache, Items, Log)
  end)
  -- The options (save.gleamingOptions), which the stat
  -- formula, the shiny roll and the experience read.
  row("Options", function()
    Options = require(runtime .. "Options")
  end)
  -- EXTRAS Off plays the ROM's Rocket rows (RocketTeams.lua).
  row("RocketTeams.install", function()
    require(runtime .. "RocketTeams").install(mod, Options, Items, Log)
  end)
  -- The shops of DIFFICULTY Hard (a tail on the money marts).
  row("battle.challenge.Marts.apply", function()
    require(runtime .. "battle.challenge.Marts").apply(Items, Options, cache:data("marts"), Log)
  end)
  row("Options.apply", function()
    Options.apply(mod, Log)
    require(runtime .. "battle.Stats").settings = function()
      return { natures = Options.current("natures"), evs = Options.current("evs"),
        perfectStats = Options.current("perfectStats") }
    end
    Identity.state.options = Options
  end)
  -- Polished's stats, natures, EVs and personality.
  row("Identity.apply", function()
    Identity.apply(mod, cache, Species, Log)
  end)
  -- DIFFICULTY, LEVEL SCALING, WILD SCALING, SCALE FROM.
  row("battle.Scaling", function()
    do
      local Scaling = require(runtime .. "battle.Scaling")
      local Forms = require(runtime .. "Forms")
      local Mon = require("src.battle.gen2.Mon")
      Scaling.apply(mod, Options, Log)
      -- EFFECTIVENESS, the chevrons on the FIGHT list.
      require(runtime .. "battle.Chevrons").apply(Options, Log)
      local Challenge = require(runtime .. "battle.challenge.Challenge")
      Identity.state.afterDress = function(entry, party, game)
        local data = game and game.data
        local save = game and game.save
        if not (data and save) then return end
        local player = save.player
        local badges = 0
        for _, set in ipairs({ player and player.badges, player and player.kantoBadges }) do
          for _, has in pairs(set or {}) do if has then badges = badges + 1 end end
        end
        local function rebuild(mon, species, level, keepMoves)
          local def = data.pokemon[species]
          if not def then return end
          if species ~= mon.species then
            local form = Forms.of(mon)
            if form and not Forms.record(species, form) then Forms.set(mon, nil) end
            mon.species, mon.name, mon.types = species, def.name or species, def.types
            -- A kept form's own types (an Alolan Meowth's Persian is Dark).
            local kept = Forms.of(mon)
            local formDef = kept and Forms.def(data, species, kept)
            if formDef and formDef.types then mon.types = formDef.types end
            mon.gender = Mon.gender(def, mon.dvs, { species = species, level = level })
          end
          mon.level = level
          mon.experience = Mon.experienceForLevel(Mon.growthFor(data, def.growthRate), level)
          -- The form's own level moves when it has them.
          local kept = Forms.of(mon)
          local learnset = (kept and Forms.def(data, species, kept)) or def
          if not keepMoves or mon.cartRandomized then mon.moves = Mon.movesAtLevel(learnset, level, data.moves) end
        end
        local function restat(mon)
          mon.hp = nil
          Identity.restat(mon, data)
        end
        -- RANDOMIZER All maps the species first (the level
        -- and item kept, the new species' moves), then the rest as usual.
        local Randomizer = require(runtime .. "Randomizer")
        if Randomizer.trainerParty(entry, party, {
          map = Randomizer.trainerMap(game),
          rebuild = function(mon, species, level) rebuild(mon, species, level, false) end,
        }) > 0 then
          for _, mon in ipairs(party) do if mon.cartRandomized then restat(mon) end end
        end
        local scalingSettings = Scaling.settings(save)
        Scaling.trainerParty(entry, party, {
          settings = scalingSettings, save = save, badges = badges, pokemon = data.pokemon,
          rebuild = rebuild,
          restat = restat,
          -- 2026-11-15: the new moves of a scaled row with its own moves; on
          -- Hard and Ultra phase 18's picker chooses them.
          moveDef = function(id) return data.moves and data.moves[id] end,
          makeMove = function(id)
            local m = data.moves and data.moves[id]
            return { id = id, pp = m and m.pp or 0, maxPp = m and m.pp or 0 }
          end,
          pickMoves = Challenge.hard(scalingSettings.difficulty) and function(species, level)
            return require(runtime .. "battle.challenge.Sets").moves(species, level, badges, data)
          end or nil,
        })
        -- DIFFICULTY Hard and Ultra's teams (the items).
        local johto = 0
        for _, has in pairs(player and player.badges or {}) do if has then johto = johto + 1 end end
        local settings = Scaling.settings(save)
        -- A third Pokemon for a third of the short teams.
        local companyEnv
        if Challenge.hard(settings.difficulty) then
          local cacheTables = Challenge.cacheTables or {}
          Challenge.cacheTables = cacheTables
          if not cacheTables.loaded then
            cacheTables.loaded = true
            local okE, enc = pcall(cache.data, cache, "encounters")
            local okP, pk = pcall(cache.data, cache, "pokemon")
            cacheTables.encounters = okE and type(enc) == "table" and enc or {}
            cacheTables.pokemon = okP and type(pk) == "table" and (pk.pokemon or pk) or {}
          end
          local map = Randomizer.trainerMap(game)
          companyEnv = {
            difficulty = settings.difficulty, pokemon = cacheTables.pokemon, encounters = cacheTables.encounters,
            mapId = game.world and game.world.map and game.world.map.id,
            pool = function() return require(runtime .. "Wanderer").pool(
              require(runtime .. "DailyObjects").hofEntered(save)) end,
            -- A Rocket's third Pokemon: the heist's Rocket pool.
            rocketPool = function() return require(runtime .. "Heist").pool(
              require(runtime .. "DailyObjects").hofEntered(save)) end,
            randomize = map and function(species) return Randomizer.mapped(map, species) end or nil,
            newMon = function(species, level)
              if not data.pokemon[species] then return nil end
              return Mon.new(data, species, level, {})
            end,
          }
        end
        Challenge.trainerParty(entry, party, {
          company = companyEnv,
          settings = settings, badges = badges, johtoBadges = johto, data = data, itemId = Items.engineId,
          -- A leader's added Pokemon at a scaled level evolves as the
          -- scaled rows do (the catch-up rule, the trainer's fixed targets).
          evolve = function(species, level, form)
            return Scaling.evolve(data.pokemon, species, level, level,
              { trainer = true, seed = Scaling.trainerSeed(entry), form = form })
          end,
          restat = function(mon)
            mon.hp = nil
            Identity.restat(mon, data)
          end,
          -- A boss team of ours (BossSets.lua): a row's species, its
          -- ability by name, its form.
          rebuild = function(mon, species, level) rebuild(mon, species, level, true) end,
          abilitiesOf = function(mon) return Identity.abilitiesOf(mon) end,
          setForm = function(mon, form)
            Forms.set(mon, form)
            local formDef = Forms.def(data, mon.species, form)
            if formDef and formDef.types then mon.types = formDef.types end
          end,
          -- A leader's added Pokemon, built as the engine
          -- builds any (Mon.new), with the ace's DVs and the boss's share.
          newMon = function(species, level, ace)
            if not data.pokemon[species] then return nil end
            local mon = Mon.new(data, species, level, {})
            if ace and type(ace.dvs) == "table" then
              mon.dvs = {}
              for k, v in pairs(ace.dvs) do mon.dvs[k] = v end
            end
            local share = Scaling.difficultyShare(settings.difficulty, badges)
            if share > 0 and mon.statExp and mon.dvs then Scaling.toughen(mon.statExp, mon.dvs, share) end
            restat(mon)
            return mon
          end,
        })
      end
    end
  end)
  -- A trainer's potions, Oran Berries and Eviolites follow the team's level.
  row("battle.TrainerBag", function()
    require(runtime .. "battle.TrainerBag").install(mod, Log, Options)
  end)
  -- Some trainers' shiny Pokemon, on the dressed and grown team
  -- (docs/dev/trainer-shinies-plan.md).
  row("battle.Shinies", function()
    require(runtime .. "battle.Shinies").install(mod, require(runtime .. "HookOrder"), Log)
  end)
  -- The rivals' Pokemon's nicknames, on the same team
  -- (docs/dev/rival-nicknames-plan.md).
  row("battle.Nicknames", function()
    require(runtime .. "battle.Nicknames").install(mod, require(runtime .. "HookOrder"), Log)
  end)
  -- Polished's forms on the mons (the red Gyarados, the
  -- regional forms of the wild tables, the grottoes' and trainers' forms),
  -- before anything else wraps Mon.new or the battle's colours; and
  -- Polished's battle types on the engine's numbers.
  row("Forms.apply", function()
    require(runtime .. "Forms").apply(mod, cache, Species, Log)
  end)
  -- MOVESETS GLEAMING: which learnset the species and forms carry, synced
  -- on load and when the option changes (EarlyMoves.lua); the line's rows
  -- for the player's Pokemon (InheritedMoves.lua).
  row("EarlyMoves.apply", function()
    require(runtime .. "EarlyMoves").apply(mod, cache, Options, require(runtime .. "Forms"), Log)
  end)
  -- Who learns what by TM, tutor and egg (Teachables.lua), synced the
  -- same way.
  row("Teachables.apply", function()
    require(runtime .. "Teachables").apply(mod, Options, Log)
  end)
  -- A form with lists of its own is taught from them (the bag's TMs, the
  -- world's tutors).
  row("Teachables.patch", function()
    require(runtime .. "Teachables").patch(require(runtime .. "Patch"), require("src.ui.gen2.PackMenu"),
      require("src.ui.gen2.MoveTutor"), require(runtime .. "Forms"))
  end)
  row("InheritedMoves.apply", function()
    require(runtime .. "InheritedMoves").apply(cache, Log)
  end)
  row("BattleTypes.apply", function()
    require(runtime .. "BattleTypes").apply(mod, cache, Log)
  end)
  -- Polished's Day Care eggs, on the engine's Day Care.
  row("DayCare.apply", function()
    require(runtime .. "DayCare").apply(mod, cache, Log)
  end)
  -- Polished's wild Pokemon and its physical/special split.
  row("Encounters.apply", function()
    wild = Encounters.apply(mod, cache)
    Log.say("encounters: %d maps, %d slots (%d relative to the badges, %d of species the engine lacks dropped)",
      wild.maps, wild.slots, wild.relative, wild.dropped)
  end)
  row("MoveSplit.apply", function()
    split = MoveSplit.apply(mod, cache)
    Log.say("battle.damage: %d moves with Polished's own category", split.moves)
  end)
  -- Polished's damage, criticals, accuracy and statuses.
  row("Rules.apply", function()
    Rules.apply(mod, cache, Log)
  end)
  -- Polished's whiteout, and no badge boosts.
  row("Whiteout.apply", function()
    Whiteout.apply(mod, cache, Log)
  end)
  -- No forced "Which PKMN?" list over a won battle.
  row("DoubleFaint.apply", function()
    DoubleFaint.apply(Log)
  end)
  -- Priorities, Protect, weather, hazards and the effects
  -- that act after the hit.
  row("Moves.apply", function()
    Moves.apply(mod, cache, Log)
  end)
  -- The abilities in battle, around the moves.
  row("Abilities.apply", function()
    Abilities.apply(mod, cache, Log)
  end)
  row("Abilities2.apply", function()
    Abilities2.apply(mod, cache, Log)
  end)
  -- The held items, around the moves and abilities (6a: the
  -- passive ones and the locks; 6b: the ones that react; 6c: the berries).
  row("HeldItems.apply", function()
    HeldItems.apply(mod, cache, Log)
  end)
  row("HeldItems2.apply", function()
    HeldItems2.apply(mod, cache, Log)
  end)
  row("Berries.apply", function()
    Berries.apply(mod, cache, Log)
  end)
  -- Encore's and Disable's length, around every wrap of the move.
  row("battle.MoveLocks.apply", function()
    require(runtime .. "battle.MoveLocks").apply(Log)
  end)
  -- Polished's capture, every ball.
  row("battle.Balls.apply", function()
    require(runtime .. "battle.Balls").apply(mod, cache, Log)
  end)
  -- SELECT on the battle menu uses the last item again
  -- (before Rogue.lua's pack gate, which wraps over it).
  row("battle.QuickItem.apply", function()
    require(runtime .. "battle.QuickItem").apply(Log, mod)
  end)
  -- START on the battle menu: abilities, stat changes, effects and turns
  -- (over SELECT's wrap, so an open panel takes its key too).
  row("battle.InfoPanel.apply", function()
    require(runtime .. "battle.InfoPanel").apply(Log)
  end)
  -- PIC LOOP: the classic front pics animate for the whole battle.
  row("battle.PicLoop.apply", function()
    require(runtime .. "battle.PicLoop").apply(Options, Log)
  end)
  -- Polished's after-battle berry/Pokerus rolls, no Goldenrod gate.
  row("battle.AfterBattleGate.apply", function()
    require(runtime .. "battle.AfterBattleGate").apply(Log)
  end)
  row("EngineFlagAliases.apply", function()
    require(runtime .. "EngineFlagAliases").apply(Log)
  end)
  -- Polished's trainer AI (its layers, switches and items).
  row("battle.Ai.apply", function()
    require(runtime .. "battle.Ai").apply(mod, cache, Log)
  end)
  -- DIFFICULTY Hard and Ultra's sharper AI, on its seam.
  row("battle.AiSharp.apply", function()
    require(runtime .. "battle.AiSharp").apply(mod, require(runtime .. "battle.Ai"), Options, Log)
  end)
  -- Toxic, Poison and Leech Seed scored by the damage race (every
  -- DIFFICULTY), with the follow-up on Hard and Ultra.
  row("battle.AiResidual.apply", function()
    require(runtime .. "battle.AiResidual").apply(mod, require(runtime .. "battle.Ai"), Log)
  end)
  -- Explosion, Destiny Bond and the like only when cornered, and a
  -- boosted Pokemon stays in (every DIFFICULTY).
  row("battle.AiSacrifice.apply", function()
    require(runtime .. "battle.AiSacrifice").apply(mod, require(runtime .. "battle.Ai"), Log)
  end)
  -- A knock-out before a potion or a switch, potions only in danger, and
  -- Normal's moves at a quarter HP (every DIFFICULTY).
  row("battle.AiFinishFirst.apply", function()
    require(runtime .. "battle.AiFinishFirst").apply(mod, require(runtime .. "battle.Ai"), Log)
  end)
  -- Hard and Ultra: status and stat moves scored with a reason.
  row("battle.AiValue.apply", function()
    require(runtime .. "battle.AiValue").apply(mod, require(runtime .. "battle.Ai"), Log)
  end)
  -- A sleep clause, and a status move that keeps failing put down (every
  -- DIFFICULTY).
  row("battle.AiClause.apply", function()
    require(runtime .. "battle.AiClause").apply(mod, require(runtime .. "battle.Ai"), Log)
  end)
  -- The alpha and the static legendaries with an AI.
  row("battle.WildAi.apply", function()
    require(runtime .. "battle.WildAi").apply(mod, require(runtime .. "battle.Ai"), Options, Log)
  end)
  -- Polished's battle texts, from the ROM's own lines.
  row("BattleTexts.apply", function()
    BattleTexts.apply(mod, cache, Log)
  end)
  -- Polished's battle HUD and move info box.
  row("Hud.apply", function()
    Hud.apply(mod, cache, Log)
    -- The stat tags (drawn by the HUD), FIGHT's and the bag's
    -- cursors with memory, the Pokedex's level-up moves page.
    Hud.StatTags.state.options = Options
  end)
  -- "%" in the text boxes, from Polished's font sheet.
  row("TextGlyphs.apply", function()
    require(runtime .. "TextGlyphs").apply(mod, cache, Log)
  end)
  row("ui.Cursors.apply", function()
    require(runtime .. "ui.Cursors").apply(mod, Options, Log)
  end)
  -- The data of the Pokedex's Evolution page (the evolution line) and
  -- the encounter counter it and the DexNav show.
  row("ui.DexEvolution.apply", function()
    require(runtime .. "ui.DexEvolution").apply(cache, Log)
  end)
  row("MetCounter.apply", function()
    require(runtime .. "MetCounter").apply(mod, Log)
  end)
  -- Polished's summary screen.
  row("Summary.apply", function()
    Summary.apply(mod, cache, Log)
  end)
  -- Polished's own Pokedex (docs/dev/pokedex-plan.md).
  row("ui.Pokedex.apply", function()
    local Pokedex = require(runtime .. "ui.Pokedex")
    Pokedex.cache = cache -- for its driver
    Pokedex.apply(mod, cache, Log)
  end)
  -- Polished's party menu.
  row("Party.apply", function()
    Party.apply(mod, cache, Log)
  end)
  -- Every box as a card (FRAME "Gleaming"), the blue arrow.
  row("ui.BoxCard.apply", function()
    require(runtime .. "ui.BoxCard").apply(mod, Log)
  end)
  -- The speaker's name on a tab over the text box, the yes/no highlight.
  row("ui.SpeakerTab.apply", function()
    require(runtime .. "ui.SpeakerTab").apply(mod, Log)
  end)
  -- TEXT SPEED's INSTANT.
  row("TextSpeed.apply", function()
    require(runtime .. "TextSpeed").apply(mod, Log)
  end)
  -- A level reads "Lv" in the text boxes, not Polished's ":L" glyph.
  row("LevelText.apply", function()
    require(runtime .. "LevelText").apply(mod, Log)
  end)
  -- The item's icon in the text box, and the colours varied
  -- by the DVs.
  row("ui.ItemIcon.apply", function()
    require(runtime .. "ui.ItemIcon").apply(mod, cache, Log)
  end)
  -- Polished's pack art (the pocket strip, the bags by
  -- gender, the item icon).
  row("ui.Pack.apply", function()
    require(runtime .. "ui.Pack").apply(mod, cache, Log)
  end)
  -- Polished's mart screens (the Bag box, the item's icon,
  -- the left column).
  row("ui.Mart.apply", function()
    require(runtime .. "ui.Mart").apply(mod, cache, Log)
  end)
  -- The service screens (docs/dev/services-plan.md): the elevator
  -- and the Bank of Mom.
  row("ui.ElevatorView.apply", function()
    require(runtime .. "ui.ElevatorView").apply(require(runtime .. "Patch"), Log)
  end)
  row("ui.BankView.apply", function()
    require(runtime .. "ui.BankView").apply(require(runtime .. "Patch"), Log, mod, cache)
  end)
  -- The contest's comparison, the decorations, the Day-Care's card.
  row("ui.ContestView.apply", function()
    require(runtime .. "ui.ContestView").apply(require(runtime .. "Patch"), Log, mod, cache)
  end)
  row("ui.DecorView.apply", function()
    require(runtime .. "ui.DecorView").apply(require(runtime .. "Patch"), Log)
  end)
  row("ui.DayCareCard.apply", function()
    require(runtime .. "ui.DayCareCard").apply(require(runtime .. "Patch"), Log, mod, cache)
  end)
  -- The item PC's Withdraw and Toss (docs/dev/last-screens-plan.md).
  row("ui.PcItemsView.apply", function()
    require(runtime .. "ui.PcItemsView").apply(require(runtime .. "Patch"), Log)
  end)
  -- The mail: the letter and the mailbox.
  row("ui.MailView.apply", function()
    require(runtime .. "ui.MailView").apply(require(runtime .. "Patch"), Log, mod, cache)
  end)
  row("TmPocket.apply", function()
    require(runtime .. "TmPocket").apply(mod, cache, Log)
  end)
  row("MenuStrings.apply", function()
    require(runtime .. "MenuStrings").apply(mod, Log)
  end)
  row("PlayerSheets.apply", function()
    require(runtime .. "PlayerSheets").apply(mod, cache, Log)
  end)
  row("FieldMoveRules.apply", function()
    require(runtime .. "FieldMoveRules").apply(mod, cache, Log)
  end)
  -- Cut's split tree (callasm CutDownTree).
  row("CutTreeAnim.apply", function()
    require(runtime .. "CutTreeAnim").apply(Log)
  end)
  -- Polished's copied tiles (water, flowers, whirlpools...) in the 2D map.
  row("TileAnimLayers.apply", function()
    require(runtime .. "compat.TileAnimLayers").apply()
  end)
  -- Block 0 drawn as itself: Kanto's sea, Johto's trees.
  row("BlockZero.apply", function()
    require(runtime .. "BlockZero").apply(require("src.world.gen2.BorderFill"), require("src.world.gen2.World"))
  end)
  -- RELEARN, the Move Maniac's reminder, HM moves
  -- forgettable.
  row("ui.RelearnList.apply", function()
    require(runtime .. "ui.RelearnList").apply(mod, cache, Log)
  end)
  row("Relearn.apply", function()
    require(runtime .. "Relearn").apply(mod, Specials, Log)
  end)
  -- Mr. Efficient's EV editor.
  row("ui.EVEditor.apply", function()
    require(runtime .. "ui.EVEditor").apply(mod, cache, Log)
  end)
  -- The pokepic window in the mon's colours, and the field
  -- moves' pokepic.
  row("ui.Pokepic.apply", function()
    require(runtime .. "ui.Pokepic").apply(mod, Log)
  end)
  row("RadioTexts.apply", function()
    require(runtime .. "RadioTexts").apply(mod, cache, Log)
  end)
  row("MonIconObjects.apply", function()
    require(runtime .. "MonIconObjects").apply(mod, Log, cache)
  end)
  -- Shamouti's Alolan Exeggutor, a tile taller with its crown.
  row("AlolanExeggutor.apply", function()
    require(runtime .. "AlolanExeggutor").apply(mod, Log, cache)
  end)
  -- The Type Chart's screen.
  row("ui.TypeChart.apply", function()
    require(runtime .. "ui.TypeChart").apply(mod, cache, Log)
  end)
  -- The Wing Case and the wings from the Headbutt trees.
  row("WingCase.apply", function()
    require(runtime .. "WingCase").apply(mod, cache, Log)
  end)
  -- Polished's Pokegear and its Fly screen.
  row("ui.Pokegear.apply", function()
    require(runtime .. "ui.Pokegear").apply(mod, cache, Log)
  end)
  -- The cart's two stations on the radio's dial.
  row("radio.Stations.apply", function()
    require(runtime .. "radio.Stations").apply(mod, Log, require(runtime .. "ui.Pokegear").state)
  end)
  -- The news station (after the playlists: its wraps sit
  -- outside theirs).
  row("radio.News.apply", function()
    require(runtime .. "radio.News").apply(mod, Log, require(runtime .. "ui.Pokegear").state)
  end)
  -- The map card's completion marks.
  row("MapMarks.apply", function()
    require(runtime .. "MapMarks").apply(cache, require(runtime .. "ui.Pokegear").state, Log)
  end)
  -- The AGENDA card's sources (the Dojo's callback, the
  -- sprites' names, the rematch flags); the card itself is ui/Pokegear.lua's.
  row("ui.Agenda.apply", function()
    require(runtime .. "ui.Agenda").apply(mod, cache, Log)
  end)
  row("ui.VaryColors.apply", function()
    require(runtime .. "ui.VaryColors").apply(mod, cache, Log)
  end)
  -- A Polished animation's tint of a battler's pic (battle/anims/Play.lua):
  -- after VaryColors and Forms, so the tint is the colour drawn.
  row("PolishedAnims.tint", function()
    require(runtime .. "battle.anims.Play").applyTint(require(runtime .. "Patch"))
  end)
  -- The hidden grottoes, and the map signs by Polished's rules.
  row("Grottoes.apply", function()
    require(runtime .. "Grottoes").apply(mod, cache, Log)
  end)
  -- Polished's variable sprites (Copycat, Fuchsia's gym).
  row("VariableSprites.apply", function()
    require(runtime .. "VariableSprites").apply(Log)
  end)
  -- Psychic Inver's party and the inverse battle.
  row("Inver.apply", function()
    require(runtime .. "Inver").apply(mod, cache, Log)
  end)
  -- Prof. Oak's rating and the Trainer House.
  row("OakRating.apply", function()
    require(runtime .. "OakRating").apply(mod, cache, Log)
  end)
  row("TrainerHouseB1F.apply", function()
    require(runtime .. "TrainerHouseB1F").apply(mod, Log)
  end)
  row("Collision.apply", function()
    require(runtime .. "Collision").apply(Log)
  end)
  row("SpinTiles.apply", function()
    require(runtime .. "SpinTiles").apply(Log)
  end)
  row("SideStairs.apply", function()
    require(runtime .. "SideStairs").apply(Log)
  end)
  row("CarpetCoords.apply", function()
    require(runtime .. "CarpetCoords").apply(Log)
  end)
  row("MapSign.apply", function()
    require(runtime .. "MapSign").apply(Log)
  end)
  -- Gleaming Crystal's act in the credits roll.
  row("Credits.apply", function()
    require(runtime .. "Credits").apply(Log)
  end)
  -- and the phone's non-trainer callers by Polished's names.
  row("PhoneNames.apply", function()
    require(runtime .. "PhoneNames").apply(Log, mod)
  end)
  -- and the random calls at half the ROM's wait.
  row("PhoneCalls.apply", function()
    require(runtime .. "PhoneCalls").apply(Log)
  end)
  row("ui.MapSignBanner.apply", function()
    require(runtime .. "ui.MapSignBanner").apply(mod, cache, Log)
    -- The song banner and the sign's second line, on the sign.
    if require(runtime .. "ui.SongBanner").apply(mod, Log) then
      require(runtime .. "radio.Stations").onSong = function(_, title)
        require(runtime .. "ui.SongBanner").song(title)
      end
    end
  end)
  -- Polished's Bug-Catching Contest, and the texts that
  -- read two string buffers.
  row("BugContest.apply", function()
    require(runtime .. "BugContest").apply(mod, cache, Log)
  end)
  row("TextBuffers.apply", function()
    require(runtime .. "TextBuffers").apply(mod, cache, Log)
  end)
  -- Wonder Trade, from Teala in the same PokeCom Center.
  row("WonderTrade.apply", function()
    require(runtime .. "WonderTrade").apply(mod, cache, Log)
  end)
  -- Polished's in-game trades (Hari and Jeeves among them).
  row("NpcTrades.apply", function()
    require(runtime .. "NpcTrades").apply(mod, cache, Log)
  end)
  -- Polished's happiness (the table, the tiers, the extras,
  -- evolution at 160 and Return).
  row("Happiness.install", function()
    require(runtime .. "Happiness").install(Log)
  end)
  -- and the bag's Squirtbottle on Route 36's weird tree.
  row("Squirtbottle.apply", function()
    require(runtime .. "Squirtbottle").apply(Log)
  end)
  -- Polished's dual map connections: the map edges that touch two maps.
  row("DualConnections.apply", function()
    require(runtime .. "DualConnections").apply(Log)
  end)
  -- and the people Polished writes into both maps at a seam: the
  -- neighbour's copy is not drawn over the live one.
  row("SeamTwins.apply", function()
    require(runtime .. "SeamTwins").apply(Log)
  end)
  -- Polished's caught data, which the summary's orange page prints.
  row("CaughtData.apply", function()
    CaughtData.apply(mod, {
      period = function()
        local world = mod.game and mod.game.world
        return MapPalettes.clockDaytime(world and world.hour and world:hour() or nil)
      end,
      landmarks = function()
        local game = mod.game
        return game and ((game.data and game.data.gen2Landmarks) or (game.world and game.world.landmarks))
      end,
    }, Log)
  end)
  -- The abilities out of battle.
  row("FieldAbilities.apply", function()
    FieldAbilities.apply(mod, cache, Log)
  end)
  -- Polished's colours and clock, and the short boot.
  row("MapPalettes.apply", function()
    applied, why = MapPalettes.apply(mod, cache:data("palettes"))
    if not applied then Log.say("palettes not applied: %s", tostring(why)) end
  end)
  -- The overcast maps (their blocks, colours, battle rain
  -- and overworld rain).
  row("Overcast.apply", function()
    require(runtime .. "Overcast").apply(mod, cache, Log)
  end)
  -- The game's own clock (save.gameClock): the hour, the weekday and the
  -- day, 72 real minutes a day, not the PC's.
  row("GameClock.apply", function()
    require(runtime .. "GameClock").apply(mod, Log)
  end)
  -- The slow change of colours in the last half hour before a period.
  row("Dusk.install", function()
    require(runtime .. "Dusk").install()
    Log.say("dusk: the map's colours move to the next period's over the last %d game minutes",
      require(runtime .. "Dusk").WINDOW)
  end)
  row("Boot.apply", function()
    Boot.apply(mod, cache, DataRouting.rebase)
  end)
  row("NewGame", function()
    NewGame = require(runtime .. "NewGame")
  end)
  row("NewGame.apply", function()
    NewGame.apply(mod, cache, Log)
  end)
  -- The clock and Mom's weekday as one card (last-screens-plan.md).
  row("ui.ClockCard.apply", function()
    require(runtime .. "ui.ClockCard").apply(require(runtime .. "Patch"), Log)
  end)
  -- Polished's play style screen before Elm's speech, and
  -- Polished's experience.
  row("ui.PlayStyle", function()
    do
      local PlayStyle = require(runtime .. "ui.PlayStyle")
      local ctx = PlayStyle.context(cache, Options)
      NewGame.playStyle = function(speech, done) return PlayStyle.run(speech, ctx, done) end
      require(runtime .. "battle.Experience").apply(mod, cache, Options, Log)
    end
  end)
  -- The level-up stats box: "+N", then the stats (PrintStatDifferences).
  row("battle.LevelStats.apply", function()
    require(runtime .. "battle.LevelStats").apply(Log)
  end)
  -- Polished's naming screen (player, rival, nicknames, boxes).
  row("ui.Naming.apply", function()
    require(runtime .. "ui.Naming").apply(mod, cache, Log)
  end)
  -- The bedroom's decorations with Polished's blocks.
  -- The whole table, the menus, Mom's lists and the
  -- bedroom's flags.
  row("Decorations.apply", function()
    decoRows, decoWhy = Decorations.apply(mod, cache, Log)
    if decoRows < 0 then Log.say("decorations: not applied (%s)", tostring(decoWhy)) end
  end)
  -- People on Polished's clock, Polished's script commands, and the
  -- initial events under Polished's flag.
  row("World", function()
    World = require("src.world.gen2.World")
  end)
  row("Objects.patchClock", function()
    Objects.patchClock(World, MapPalettes.clockDaytime)
  end)
  row("Objects.patchUnderfoot", function()
    Objects.patchUnderfoot(require("src.world.gen2.World"))
  end)
  row("Objects.patchMicrophone", function()
    Objects.patchMicrophone(require("src.world.gen2.Npc"))
  end)
  row("FruitTrees.patch", function()
    require(runtime .. "FruitTrees").patch(World)
  end)
  row("FacingCells.patch", function()
    local FacingCells = require(runtime .. "FacingCells")
    FacingCells.patch(World)
    FacingCells.patchCovers(require("src.world.gen2.Npc"))
  end)
  row("PaletteSwaps.patchWorld", function()
    require(runtime .. "PaletteSwaps").patchWorld(World)
  end)
  row("MapPalettes.patchCopies", function()
    MapPalettes.patchCopies(World)
  end)
  row("BgPriority.apply", function()
    require(runtime .. "BgPriority").apply()
  end)
  row("InitialEvents.patch", function()
    InitialEvents.patch(World)
  end)
  -- Polished's own songs, sound effects and cries, translated
  -- (Audio.lua).
  row("audioStarted", function()
    audioStarted = love.timer.getTime()
  end)
  row("Audio.apply", function()
    heard = Audio.apply(mod, cache)
    Log.say("audio: %d songs in %.3f s (%d replace Crystal's, %d new, %d failed, %d of Crystal's removed); "
      .. "maps: %d with a song, %d silent, %d alternate, %d Crystal entries removed",
      heard.songs, love.timer.getTime() - audioStarted, heard.replaced, heard.added, #heard.failed,
      #heard.crystalSongsRemoved, heard.mapsWithSong, heard.mapsSilent,
      heard.mapsAlternate, heard.crystalMapSongsRemoved)
    Log.say("audio: %d sound effects (%d new, %d of Crystal's removed, %d failed); "
      .. "%d cries (%d of Crystal's removed, %d silent, %d headers failed)",
      heard.sfx, heard.sfxAdded, heard.sfxRemoved, #heard.sfxFailed, heard.cries, heard.criesRemoved,
      #heard.criesSilent, #heard.criesFailed)
    for _, name in ipairs(heard.failed) do
      Log.say("audio: %s does not translate, it stays silent: %s", name, heard.failures[name])
    end
    for _, name in ipairs(heard.sfxFailed) do
      Log.say("audio: %s does not translate, it stays silent: %s", name, heard.effectFailures[name])
    end
    for _, name in ipairs(heard.criesFailed) do
      Log.say("audio: %s does not translate, it stays silent: %s", name, heard.cryFailures[name])
    end
  end)
  -- The item balls and hidden items, with the engine's item indices,
  -- once the registries are written into game.data (new items have no index
  -- before), and before anything on a map can be picked up.
  row("placed", function()
    placed = false
  end)
  row("place", function()
    place = function()
      if placed then return end
      placed = true
      local data = mod.game.data
      local counts = Items.placeOnMaps(data.gen2Maps, Items.indexOf(data), Items.state.numbering,
        Items.machineName(data))
      Log.say("items on maps: %d balls, %d hidden items (%d not in the engine)", counts.balls, counts.hidden,
        counts.missing)
    end
    mod.events:on("game.ready", place)
    mod.events:on("map.entered", place)
  end)
  row("ScriptLink.apply", function()
    link, lists, bytes = ScriptLink.apply(mod, cache, MapPalettes.clockDaytime, Log, Items)
  end)
  row("HalfSteps.apply", function()
    require(runtime .. "HalfSteps").apply()
  end)
  row("ItemUse.link", function()
    ItemUse.link(link, mod)
  end)
  -- Goldenrod's new people (the mint tea, the stone clerk,
  -- Mr. Hyper's brother, Mr. Efficient).
  row("GoldenrodPeople.apply", function()
    require(runtime .. "GoldenrodPeople").apply(mod, link, Log)
  end)
  -- The new TMs' places in the world: balls, gifts, the fangs at
  -- Goldenrod 5F (TmPlaces.lua).
  row("TmPlaces.apply", function()
    require(runtime .. "TmPlaces").apply(mod, link, Log)
  end)
  -- The tables where the Judge Machine stood, and the people at them.
  row("PokecomTables.apply", function()
    require(runtime .. "PokecomTables").apply(mod, Log)
  end)
  -- The Centers' second floor (the Cable Club) closed: its stairs and warps.
  row("NoCableClub.apply", function()
    require(runtime .. "NoCableClub").apply(mod, Log)
  end)
  -- The Gold Bottle Cap's rule, Mr. Hyper's scripts, old saves.
  row("GoldCap.apply", function()
    require(runtime .. "GoldCap").apply(mod, link, Log)
  end)
  -- The move tutors and the Move Maniac teach without a leaf.
  row("FreeTutors.apply", function()
    require(runtime .. "FreeTutors").apply(mod, link, Log)
  end)
  -- The cart's hints in Polished's NPC lines (Route 48's nurse and the
  -- surfing Pikachu).
  row("NpcHints.apply", function()
    require(runtime .. "NpcHints").apply(mod, Log)
  end)
  -- Yellow at the foot of Walker's stairs in the Yellow Forest, not past
  -- the falls (YellowSpot.lua).
  row("YellowSpot.apply", function()
    require(runtime .. "YellowSpot").apply(mod, link, Log)
  end)
  -- The people Polished left on ObjectEvent: Noisy Forest's Pikablu boy
  -- waits hidden until the Pikablu is found, the Battle Tower's picnicker
  -- talks, and no one prints "Object event" (ObjectEventLines.lua).
  row("ObjectEventLines.apply", function()
    require(runtime .. "ObjectEventLines").apply(mod, link, Log)
  end)
  -- Yellow's first Dojo rematch any day, then Polished's Friday afternoons
  -- (YellowDojo.lua).
  row("YellowDojo.apply", function()
    require(runtime .. "YellowDojo").apply(mod, link, Log)
  end)
  -- The Tree Mallet: Headbutt trees without the move, from the Ilex Forest
  -- tutor (after ui.Pokepic, whose runHeadbutt it wraps).
  row("TreeMallet.apply", function()
    require(runtime .. "TreeMallet").apply(mod, link, Log)
  end)
  -- Another Repel when one wears off (the kind last used, else the weakest
  -- one in the bag).
  row("RepelAgain.apply", function()
    require(runtime .. "RepelAgain").apply(mod, Log)
  end)
  -- The information unlocks: the seven gifts in their givers' scripts and
  -- the grant for a save already past them.
  row("InfoUnlocks.apply", function()
    require(runtime .. "InfoUnlocks").apply(mod, link, Log)
  end)
  -- CASUAL's prices and pay.
  row("Casual.apply", function()
    require(runtime .. "Casual").apply(mod, Log)
  end)
  -- gpicart's extra rivals on their maps (Cap).
  row("Rivals.apply", function()
    Rivals.apply(mod, link, Log)
  end)
  row("OrangeGyms.apply", function()
    OrangeGyms.apply(mod, link, Log, {
      sfxOrder = (cache:data("audio") or {}).sfxOrder,
      machines = (cache:data("items") or {}).machines,
    })
  end)
  -- The Orange Islands' guardians, treasures and Melody's song.
  row("OrangeTreasures.apply", function()
    require(runtime .. "OrangeTreasures").apply(mod, link, Log, OrangeGyms)
  end)
  -- Amelia in her Route 16 house, and Super Fly.
  row("Amelia.apply", function()
    require(runtime .. "Amelia").apply(mod, link, Log)
  end)
  -- Olivine Gym's two trainers battle: their structs and lines.
  row("OlivineGymTrainers.apply", function()
    require(runtime .. "OlivineGymTrainers").apply(mod, Log)
  end)
  -- Route 31's Finch no longer spots the player: spoken to, he battles.
  row("RouteLeaders.apply", function()
    require(runtime .. "RouteLeaders").apply(mod, Log)
  end)
  -- The sixteen leaders' gym rematches after Red, and the
  -- Day-Care couple's daughter (the egg-move tutor).
  row("LeaderRematches.apply", function()
    require(runtime .. "LeaderRematches").apply(mod, link, Log)
  end)
  -- REMATCH: a beaten map trainer asks to battle again.
  row("TrainerRematch.apply", function()
    require(runtime .. "TrainerRematch").apply(mod, link, Log)
  end)
  row("EggTutor.apply", function()
    require(runtime .. "EggTutor").apply(mod, link, Log)
  end)
  -- The five new move tutors (tutor sprite plan, PR 3).
  row("NewTutors.apply", function()
    require(runtime .. "NewTutors").apply(mod, link, Log)
  end)
  -- QUICK HEAL (the nurse's std script) and sorting a pocket.
  row("QuickHeal.apply", function()
    require(runtime .. "QuickHeal").apply(mod, link, Options, Log)
  end)
  -- The daily missions, their boards and rewards.
  row("Missions.apply", function()
    require(runtime .. "Missions").apply(mod, link, Log, cache)
  end)
  -- The Underground market, the daily Mystery Gift in the
  -- player's PC, and the bed.
  row("UndergroundMarket.apply", function()
    require(runtime .. "UndergroundMarket").apply(mod, link, Log)
  end)
  row("MysteryGift.apply", function()
    require(runtime .. "MysteryGift").apply(mod, Log)
  end)
  row("Bed.apply", function()
    require(runtime .. "Bed").apply(mod, link, Log)
  end)
  -- The house in Cherrygrove, its room and the agent.
  row("House.apply", function()
    require(runtime .. "House").apply(mod, link, Log, cache)
  end)
  -- The house's services in the basement.
  row("HouseServices.apply", function()
    require(runtime .. "HouseServices").apply(mod, link, Log, cache:data("marts"))
  end)
  -- The house's visitors.
  row("HouseVisitors.apply", function()
    require(runtime .. "HouseVisitors").apply(mod, link, Log)
  end)
  -- Lyra's calls for the cart's systems.
  row("Announce.apply", function()
    require(runtime .. "Announce").apply(mod, link, Log)
  end)
  -- Cap and Laser's finale (the summit, the invitation).
  row("RivalsFinale.apply", function()
    require(runtime .. "RivalsFinale").apply(mod, link, Log)
  end)
  -- Cap's and Laser's numbers in the Pokégear's phone.
  row("RivalPhone.apply", function()
    require(runtime .. "RivalPhone").apply(mod, link, Log, { sfxOrder = (cache:data("audio") or {}).sfxOrder })
  end)
  -- The estate agent's number and calls about the house's upgrades.
  row("HouseAgentPhone.apply", function()
    require(runtime .. "HouseAgentPhone").apply(mod, link, Log, { sfxOrder = (cache:data("audio") or {}).sfxOrder })
  end)
  -- Lyra's, Cap's and Laser's tips on the phone.
  row("Tips.apply", function()
    require(runtime .. "Tips").apply(mod, link, Log)
  end)
  -- The garden in front of the house.
  row("Garden.apply", function()
    require(runtime .. "Garden").apply(mod, link, Log)
  end)
  -- The boxed Pokemon on the house's lot.
  row("HouseLot.apply", function()
    require(runtime .. "HouseLot").apply(mod, link, Log)
  end)
  -- The house's own Day Care (a person in the lot).
  row("HouseDayCare.apply", function()
    require(runtime .. "HouseDayCare").apply(mod, link, Log)
  end)
  -- The basements' decorations.
  row("HouseBasementDecor.apply", function()
    require(runtime .. "HouseBasementDecor").apply(mod, link, Log)
  end)
  -- The estate agent's reception desk in Goldenrod's Dept. Store.
  row("HouseAgentDesk.apply", function()
    require(runtime .. "HouseAgentDesk").apply(mod, link, Log)
  end)
  -- The house advisor behind the desk, beside the agent.
  row("HouseAdvisor.apply", function()
    require(runtime .. "HouseAdvisor").apply(mod, link, Log)
  end)
  -- The practice dummy in the basement.
  row("HouseDummy.apply", function()
    require(runtime .. "HouseDummy").apply(mod, link, Log, Identity, cache)
  end)
  -- The honey tree in the yard's garden pen.
  row("HoneyTree.apply", function()
    require(runtime .. "HoneyTree").apply(mod, link, Log)
  end)
  -- The GUIDE, a row on the player's PC.
  row("Guide.apply", function()
    require(runtime .. "Guide").apply(mod, Log, cache)
  end)
  -- Celebi's descent at the Ilex Forest shrine.
  row("Celebi.apply", function()
    require(runtime .. "Celebi").apply(mod, cache, Log)
  end)
  -- Kurt gives the GS Ball and the spiky-eared Pichu after the Elite Four
  -- (KurtGsBall.lua); the Wonder Trade has no fixed trade.
  row("KurtGsBall.apply", function()
    require(runtime .. "KurtGsBall").apply(mod, link, Log)
  end)
  -- The Elite Four opens the Unown door too: the Ruins of Alph's chamber
  -- and the Embedded Tower (UnownDoor.lua); the Unown still open it.
  row("UnownDoor.apply", function()
    require(runtime .. "UnownDoor").apply(mod, Log)
  end)
  row("ui.PackSort.apply", function()
    require(runtime .. "ui.PackSort").apply(mod, Log)
  end)
  -- The TM Radar's missing list (docs/dev/tm-finder-plan.md, PR 2).
  row("TmRadar.apply", function()
    require(runtime .. "TmRadar").apply(mod, Log)
  end)
  -- CATCH RATE in the Balls pocket.
  row("ui.CatchRate.apply", function()
    require(runtime .. "ui.CatchRate").apply(mod, cache, Log)
  end)
  -- The DexNav (START, its screen, the call), and Polished's
  -- evening grass and surf levels on the wild rolls.
  -- START as a phone (docs/dev/phone-menu-plan.md).
  row("ui.PhoneMenu.apply", function()
    require(runtime .. "ui.PhoneMenu").apply(mod, Log)
  end)
  row("ui.DexNavMenu.apply", function()
    require(runtime .. "ui.DexNavMenu").apply(mod, cache, Log)
  end)
  row("DexNav.apply", function()
    require(runtime .. "DexNav").apply(mod, Log)
  end)
  -- The DexNav chain (the count, the bonuses on the wild
  -- mon Identity builds).
  row("DexNavChain.apply", function()
    require(runtime .. "DexNavChain").apply(mod, Identity, Log)
  end)
  row("WildRolls.apply", function()
    require(runtime .. "WildRolls").apply(mod, Log)
  end)
  -- Polished's storage system (20 boxes, Bill's PC's box).
  row("Storage.apply", function()
    require(runtime .. "Storage").apply(mod, Log)
  end)
  row("ui.BillsPC.apply", function()
    require(runtime .. "ui.BillsPC").apply(mod, cache, Log)
  end)
  -- The Day-Cares and the boxes: leave a boxed Pokemon, take one back into a box.
  row("DayCareBox.apply", function()
    require(runtime .. "DayCareBox").apply(Log)
  end)
  -- The specials the engine's table lacks, and Lyra's
  -- catching lesson.
  row("Specials.apply", function()
    Specials.apply(mod, cache)
  end)
  -- Polished's roaming beasts and the legendary checks.
  row("Beasts.apply", function()
    require(runtime .. "Beasts").apply(mod, cache, Specials, Log)
  end)
  -- Polished's Magikarp lengths (the guru, the sign, the
  -- wild check).
  row("Magikarp.apply", function()
    require(runtime .. "Magikarp").apply(mod, cache, Log)
  end)
  -- The Radio Tower's daily Lucky Number.
  row("LuckyNumber.apply", function()
    require(runtime .. "LuckyNumber").apply(mod, cache, Log)
  end)
  -- The Candy Jar, its Exp. Candies and the candy shop.
  row("CandyJar.apply", function()
    require(runtime .. "CandyJar").apply(mod, cache, Log)
  end)
  row("CatchLesson.apply", function()
    CatchLesson.apply(mod, cache, Items, Log)
  end)
  -- Polished's three regions (the battle songs, the bike's,
  -- the Centers' floors) and the Orange Islands' specials.
  row("Region.apply", function()
    require(runtime .. "Region").apply(mod, cache, MapPalettes, Log)
  end)
  row("Islands.apply", function()
    require(runtime .. "Islands").apply(mod, cache, Specials, Log)
  end)
  -- Polished's daily reset, Leaf's credits.
  row("Daily.apply", function()
    require(runtime .. "Daily").apply(mod, cache, Log)
  end)
  row("LeafCredits.apply", function()
    require(runtime .. "LeafCredits").apply(Log)
  end)
  -- The Battle Point marts and the challenge's state.
  row("BPMart.apply", function()
    require(runtime .. "BPMart").apply(mod, cache, Items, Log)
  end)
  row("BlueCardMart.apply", function()
    require(runtime .. "BlueCardMart").apply(cache, Items, Log)
  end)
  row("BattleTower.apply", function()
    require(runtime .. "BattleTower").apply(mod, Specials, Log, cache)
  end)
  row("TowerChallenge.apply", function()
    require(runtime .. "TowerChallenge").apply(mod, cache, Specials, Items, Log)
  end)
  -- Trial Isle (the sailors, the four maps, the run).
  row("Rogue.apply", function()
    require(runtime .. "Rogue").apply(mod, link, cache, Items, Log)
  end)
  -- Trial Isle's annex (the Battle Hall and the Battle
  -- Arcade's building).
  row("Annex.apply", function()
    require(runtime .. "Annex").apply(mod, link, Log, Specials)
  end)
  -- The Battle Hall's type list.
  row("ui.HallTypes.apply", function()
    require(runtime .. "ui.HallTypes").apply(mod, cache, Log)
  end)
  -- Special_CableCar's ride.
  row("ui.CableCarScene.apply", function()
    require(runtime .. "ui.CableCarScene").apply(mod, cache, Log)
  end)
  -- The Battle Arcade's roulette.
  row("ui.ArcadeBoard.apply", function()
    require(runtime .. "ui.ArcadeBoard").apply(mod, cache, Log)
  end)
  -- The autosave (apart from the save) and the boss retry,
  -- on snapshots of the settled overworld; the retry wraps Whiteout's loss.
  row("Snapshot.apply", function()
    require(runtime .. "Snapshot").apply(mod, Log)
  end)
  -- The cart's saves stamped; another game's save told, not converted.
  row("SaveGuard.apply", function()
    require(runtime .. "SaveGuard").apply(mod, require(runtime .. "Snapshot"), Log)
  end)
  -- Playtest (2026-11-16): the current map's people keep their cells in the save.
  row("ObjectCells.apply", function()
    require(runtime .. "ObjectCells").apply(require("src.core.Game2"), Log)
  end)
  row("Autosave.apply", function()
    require(runtime .. "Autosave").apply(mod, Options, Log)
  end)
  -- The moment screens (docs/dev/moment-screens-plan.md): saving and
  -- the main menu, with the autosave's question on Continue's one press.
  row("ui.SaveView.apply", function()
    require(runtime .. "ui.SaveView").apply(mod, cache, Log)
  end)
  row("ui.EvolutionView.apply", function()
    require(runtime .. "ui.EvolutionView").apply(mod, cache, Log)
  end)
  row("ui.HatchView.apply", function()
    require(runtime .. "ui.HatchView").apply(mod, cache, Log)
  end)
  row("ui.HallView.apply", function()
    require(runtime .. "ui.HallView").apply(mod, cache, Log)
  end)
  row("ui.TradeView.apply", function()
    require(runtime .. "ui.TradeView").apply(mod, cache, Log)
  end)
  -- A 1.0 save brought over from the main menu (docs/dev/old-saves-plan.md).
  row("OldSaves.apply", function()
    require(runtime .. "OldSaves").apply(mod, Log)
  end)
  row("ui.TitleView.apply", function()
    require(runtime .. "ui.TitleView").apply(mod, cache, Log, {
      Autosave = require(runtime .. "Autosave"), Ask = require(runtime .. "ui.Ask"),
      SaveGuard = require(runtime .. "SaveGuard"), OldSaves = require(runtime .. "OldSaves"),
      OldSavesView = require(runtime .. "ui.OldSavesView"),
    })
  end)
  row("Retry.apply", function()
    require(runtime .. "Retry").apply(mod, Options, require(runtime .. "battle.Scaling"), Log, Identity)
  end)
  -- The Nuzlocke (a start row).
  row("Nuzlocke.apply", function()
    require(runtime .. "Nuzlocke").apply(mod, Options, Log)
  end)
  -- The randomizer (start rows RANDOMIZER and SEED).
  row("Randomizer.apply", function()
    require(runtime .. "Randomizer").apply(mod, Options, cache, Log)
  end)
  -- The maps the player has entered (save.gleamingVisited).
  row("Visited.apply", function()
    require(runtime .. "Visited").apply(mod, Log)
  end)
  -- The daily outbreaks (after the randomizer: its slots
  -- are collected first, and the outbreak's species is mapped like them).
  row("Outbreaks.apply", function()
    require(runtime .. "Outbreaks").apply(mod, cache, Log)
  end)
  -- The daily weather (on the outbreaks' routes; wraps
  -- Overcast's index and its battle weather, and adds the sign's line).
  row("DailyWeather.apply", function()
    require(runtime .. "DailyWeather").apply(mod, Log)
  end)
  -- The daily alpha and the wandering trainer (after the
  -- outbreaks, whose route pools the alpha reads, and the DexNav chain,
  -- whose wild-mon seams it wraps).
  row("Alpha.apply", function()
    require(runtime .. "Alpha").apply(mod, cache, link, Identity, Log)
  end)
  -- The garden pen's wild visitors (garden-pen-plan.md): after the DexNav
  -- chain, which sets Identity.state.wildBonus rather than wrapping it.
  row("GardenPen.apply", function()
    require(runtime .. "GardenPen").apply(mod, link, Log, cache, Identity)
  end)
  -- Polished's unique wild moves (after Forms, whose Mon.new wrap sets the
  -- form a row can name): Yellow Forest's flying and surfing Pikachu.
  row("UniqueWildMoves.apply", function()
    require(runtime .. "UniqueWildMoves").apply(mod, Log)
  end)
  -- Pikachu learns Surf or Fly from the HMs and takes that form (after
  -- Party and Relearn, whose functions it wraps).
  row("PikachuForms.apply", function()
    require(runtime .. "PikachuForms").apply(mod, Log)
  end)
  -- Red's, Yellow's and Spark's Pikachu: each trainer's gift in their
  -- script (docs/dev/trainer-pikachu-plan.md).
  row("TrainerPikachu.apply", function()
    require(runtime .. "TrainerPikachu").apply(mod, link, Log)
  end)
  row("Wanderer.apply", function()
    require(runtime .. "Wanderer").apply(mod, cache, link, Log)
  end)
  -- The Game Corners' prize counters on the shop's cards
  -- (docs/dev/prize-corner-plan.md).
  row("PrizeCorner.apply", function()
    require(runtime .. "PrizeCorner").apply(mod, link, cache, Log)
  end)
  -- The Rocket heist, every three days.
  row("Heist.apply", function()
    require(runtime .. "Heist").apply(mod, cache, link, Log)
  end)
  -- Mt. Silver's summit: the cave's music stops in Red's room.
  row("SummitQuiet.apply", function()
    require(runtime .. "SummitQuiet").apply(Log)
  end)
  -- The Champion's challenger at the Indigo Plateau.
  row("Challenger.apply", function()
    require(runtime .. "Challenger").apply(mod, link, Log)
  end)
  -- The challenges (start rows CHALLENGE and TYPE; after
  -- the Nuzlocke, whose rows Hardcore sets, and its useItem wrap).
  row("challenge.Runs.apply", function()
    require(runtime .. "challenge.Runs").apply(mod, Options, cache, Log)
  end)
  -- The weekly cup at the Plateau (after Runs, whose
  -- Inver.always it wraps).
  row("Cup.apply", function()
    require(runtime .. "Cup").apply(mod, link, Log)
  end)
  -- The achievements, the counters, Completion and its prizes, and the
  -- trainer card that shows them.
  row("Records", function()
    do
      local Records = require(runtime .. "Records")
      Records.apply(mod, Options, Log)
      -- The counters the Stats card shows.
      require(runtime .. "Counters").apply(mod, Log)
      -- COMPLETION's prizes, from Prof. Elm.
      require(runtime .. "CompletionPrizes").apply(mod, link, Log)
      -- The counters' achievements, paid on the spot.
      require(runtime .. "Achievements").apply(mod, link, Log)
      -- The trainer card: the licence and its three cards
      -- (docs/dev/trainer-card-plan.md).
      require(runtime .. "ui.TrainerCardScreen").apply(mod, cache, Log, {
        Records = Records, Counters = require(runtime .. "Counters"),
        Completion = require(runtime .. "Completion"), CompletionPrizes = require(runtime .. "CompletionPrizes"),
        Achievements = require(runtime .. "Achievements"), Options = Options, OrangeGyms = OrangeGyms,
        Randomizer = require(runtime .. "Randomizer"),
      })
    end
  end)
  -- The level cap (the experience pass, the candies).
  row("LevelCap", function()
    do
      local LevelCap = require(runtime .. "LevelCap")
      LevelCap.apply(mod, Options, Log)
      require(runtime .. "battle.Experience").levelCap = LevelCap.forSave
    end
    Log.say("script link on; %d movement lists translated (%d steps)", lists, bytes)
  end)
  -- When Gmarc's Gen 2 Voxel Mod is on (it loads first,
  -- manifest.json optional_dependencies), the tileset records take ids of
  -- the cart's own.  Last, so the variants built above (Trial Isle's) are
  -- named too.  Without the mod: one log line, nothing else.
  -- The maps the cart made from a template play its song (Audio.lua).
  row("Audio.cartMapSongs", function()
    local data = mod.game and mod.game.data
    Audio.log = Log.say
    local given = Audio.cartMapSongs(data and data.gen2Maps, data and data.audio, mod.content and mod.content.map_songs)
    Log.say("audio: %d of the cart's maps play their template's song", #given)
  end)
  row("compat.Voxel.apply", function()
    require(runtime .. "compat.Voxel").apply(mod, Log)
  end)
  -- With Papermon's Battle Scenes on, its 3D battles show the cart's HUD
  -- and Polished's own Pokemon (docs/dev/papermon.md).
  row("compat.Papermon.apply", function()
    require(runtime .. "compat.Papermon").apply(mod, Options, cache, Log)
  end)
  -- With Papermon's map in 3D on, it knows Polished's maps too.
  row("compat.PapermonMaps.apply", function()
    require(runtime .. "compat.PapermonMaps").apply(mod, Log)
  end)
  -- The debug menu (docs/dev/debug-menu.md): only a dev build
  -- (cart/build.sh --dev) has the debug/ folder.  The release has none, and
  -- this row finds nothing to load and does nothing.  The one place the
  -- cart names it (tests/polished_cart_debugmenu_test.lua).
  row("debug", function()
    local name = mod.path:gsub("[/\\]", ".") .. ".debug.Debug"
    local okD, Debug = pcall(require, name)
    if okD and type(Debug) == "table" then
      Debug.apply(mod, { Log = Log })
    elseif not tostring(Debug):find(name .. "' not found", 1, true) then
      error(Debug, 0)
    end
  end)
  -- When Gmarc's Gen 2 Voxel Mod is on (it loads first,
  -- manifest.json optional_dependencies), the tileset records take ids of
  -- the cart's own.  Last, so the variants built above (Trial Isle's) are
  -- named too.  Without the mod: one log line, nothing else.

  -- The rows, in order.  A failure names the row; the engine's loader then
  -- marks the cart failed and shows the message.  (This file runs in the
  -- mod sandbox, without `debug`: Patch lends its traceback.)
  local Patch = require(runtime .. "Patch")
  local rowsStarted = clock()
  local times = {}
  for i, r in ipairs(rows) do
    local rowStarted = clock()
    local okRow, err = xpcall(r.apply, Patch.traceback)
    times[#times + 1] = { name = r.name, s = clock() - rowStarted }
    if not okRow then
      local made = #Patch.registry
      local undone = Patch.rollback()
      error(("the cart stopped loading at row %d (%s): %s [%d engine patches made, %d undone]")
        :format(i, r.name, tostring(err), made, undone), 0)
    end
  end
  -- Boot timing (playtest 2026-11-24: "why does it take so long to open?").
  table.sort(times, function(a, b) return a.s > b.s end)
  local slowest = {}
  for i = 1, math.min(8, #times) do
    slowest[i] = ("%s %.2f"):format(times[i].name, times[i].s)
  end
  Log.say("boot: cart load %.2f s (cache %.2f s, %d rows %.2f s); slowest: %s",
    clock() - bootStarted, cacheTime, #times, clock() - rowsStarted, table.concat(slowest, ", "))
end
