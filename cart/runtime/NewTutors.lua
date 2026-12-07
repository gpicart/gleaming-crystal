-- The five new move tutors (docs/dev/tutor-sprite-and-places-plan.md,
-- decision 6 and PR 3).
--
-- The cart's five tutor moves (teachables/New.lua TUTORS) were taught only
-- by the house's Tutor Master, by badge.  Each now also has a person in the
-- town of the leader whose badge opens it there, who teaches it for free,
-- like every tutor of the regions (FreeTutors.lua):
--
--   Signal Beam    Azalea Town (Bugsy)
--   Vacuum Wave    Cianwood City (Chuck)
--   Dual Chop      Blackthorn City (Clair)
--   Draco Meteor   Blackthorn City (Clair)
--   Lava Plume     Cinnabar Island (Blaine)
--
-- No badge is asked: reaching the town is the gate, as for the ROM's
-- tutors.  The Tutor Master keeps teaching the five by badge.
--
-- Each is an object added to its map when the data is routed, with a
-- one-command script (as GoldenrodPeople.lua and EggTutor.lua add theirs),
-- on the tutors' own sprite in purple (TutorSprite.lua).  The command asks
-- the yes/no and opens the engine's tutor screen (the party with Able /
-- Not able, then the learning), the same screen Special_MoveTutor opens
-- for a ROM tutor (Specials.HANDLERS.MoveTutor).  That special takes a
-- Polished move number (`setval`), which the cart's new moves do not have,
-- so the command names the move itself.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.NewTutors"):gsub("NewTutors$", "")

local NewTutors = {}

NewTutors.OP = "cart_new_tutor"
NewTutors.SCRIPT_PREFIX = "cart:people:newTutor:"

-- The cells: floor, off the paths and the doors, read from the maps'
-- collision and seen in the driver's shots.  The player talks from the
-- cell below (each faces down).
NewTutors.NPCS = {
  signalBeam = { map = "AZALEA_TOWN", x = 18, y = 16, move = "SIGNAL_BEAM", movement = "STANDING_DOWN" },
  vacuumWave = { map = "CIANWOOD_CITY", x = 13, y = 43, move = "VACUUM_WAVE", movement = "STANDING_DOWN" },
  dracoMeteor = { map = "BLACKTHORN_CITY", x = 24, y = 12, move = "DRACO_METEOR", movement = "STANDING_DOWN" },
  dualChop = { map = "BLACKTHORN_CITY", x = 25, y = 12, move = "DUAL_CHOP", movement = "STANDING_DOWN" },
  lavaPlume = { map = "CINNABAR_ISLAND", x = 14, y = 16, move = "LAVA_PLUME", movement = "STANDING_DOWN" },
}
NewTutors.ORDER = { "signalBeam", "vacuumWave", "dracoMeteor", "dualChop", "lavaPlume" }

-- The lines, the cart's own: \n the second line, \v a scroll, \f a new
-- box.  `hello` is each tutor's own; the rest are shared.
NewTutors.TEXT = {
  signalBeam = "Bug Pokémon glow\nin the dark, you\vknow.\fI can teach a\nPokémon to fire\vthat light as a\vSignal Beam.",
  vacuumWave = "Chuck's students\npunch so fast the\vair itself hits!\fI can teach a\nPokémon that\vVacuum Wave.",
  dracoMeteor = "In Blackthorn we\ncall down meteors\vwith dragon power!\fI can teach a\nDragon Pokémon\vDraco Meteor.",
  dualChop = "Two quick chops\nbeat one big one,\vI always say.\fI can teach a\nPokémon Dual Chop.",
  lavaPlume = "The volcano took\nthe old Gym, but\vits fire is still\vhere!\fI can teach a\nPokémon Lava\vPlume.",
  ask = "It's free. Shall\nI teach it?",
  done = "There! Use it\nwell!",
  bye = "Come back any\ntime!",
}

-- ------------------------------------------------------------ the talk

local function S() return require("src.script.gen2.Specials").shared end

local function yesNo(vm, text)
  S().showRawHeld(vm, text)
  return coroutine.yield({ kind = "yesorno" }) and true or false
end

-- `env.teach(move, done)`: the tutor screen for `move`; done(true) once a
-- Pokémon learned it.  Answers what happened: "no", "taught", "declined".
function NewTutors.talk(vm, env, who)
  local T = NewTutors.TEXT
  local npc = NewTutors.NPCS[who]
  if not npc then return "none" end
  vm:showRaw(T[who])
  if not yesNo(vm, T.ask) then
    vm:showRaw(T.bye)
    return "no"
  end
  local learned = S().block(vm, function(done) env.teach(npc.move, done) end)
  if not learned then
    vm:showRaw(T.bye)
    return "declined"
  end
  vm:showRaw(T.done)
  return "taught"
end

-- ------------------------------------------------------------ the wiring

function NewTutors.script(who)
  return {
    { op = "faceplayer" },
    { op = "opentext" },
    { op = NewTutors.OP, who = who },
    { op = "closetext" },
    { op = "end" },
  }
end

-- The five on their maps once, in the tutors' sprite, and their scripts.
-- Answers how many were added.
function NewTutors.install(maps, scripts, sprites)
  local People = require(ROOT .. "GoldenrodPeople")
  local TutorSprite = require(ROOT .. "TutorSprite")
  local added = 0
  for _, who in ipairs(NewTutors.ORDER) do
    local npc = NewTutors.NPCS[who]
    local def = maps and maps[npc.map]
    if scripts then scripts[NewTutors.SCRIPT_PREFIX .. who] = NewTutors.script(who) end
    if type(def) == "table" then
      def.objects = def.objects or {}
      local present = false
      for _, obj in ipairs(def.objects) do
        if obj.cartPerson == "newTutor:" .. who then present = true end
      end
      if not present then
        local row = { x = npc.x, y = npc.y, sprite = TutorSprite.NAME, movement = npc.movement }
        local obj = People.object("newTutor:" .. who, row, #def.objects + 1, sprites)
        obj.scriptKey = NewTutors.SCRIPT_PREFIX .. who
        obj.cartNewTutor = who
        def.objects[#def.objects + 1] = TutorSprite.dress(obj)
        added = added + 1
      end
    end
  end
  return added
end

-- Whether a map object is one of the five.
function NewTutors.isTutor(obj)
  return type(obj) == "table" and NewTutors.NPCS[obj.cartNewTutor or ""] ~= nil
end

NewTutors.state = {}

function NewTutors.env(mod)
  return {
    -- The engine's tutor screen (Specials.HANDLERS.MoveTutor's).
    teach = function(move, done)
      local game = mod.game
      local data = game and game.data
      local def = data and data.moves and data.moves[move]
      local ok = game and pcall(require("src.ui.Screens").push, game, "Gen2MoveTutor", {
        move = move,
        moveName = (def and def.name) or move,
        onDone = function(taught) done(taught and true or false) end,
      })
      if not ok then done(false) end
    end,
  }
end

function NewTutors.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  local added = 0
  if data then
    added = NewTutors.install(data.gen2Maps, data.gen2Scripts, rawget(data, "gen2Sprites") or data.sprites)
  end
  local env = NewTutors.env(mod)
  NewTutors.state.env = env
  if link and link.OWN then
    link.OWN[NewTutors.OP] = function(_, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local who = cmd and cmd.who
      if vm and who then NewTutors.state.last = NewTutors.talk(vm, env, who) end
      return nil
    end
  end
  if Log then Log.say("new tutors: %d on the maps", added) end
  return added
end

return NewTutors
