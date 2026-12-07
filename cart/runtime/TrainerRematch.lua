-- REMATCH (docs/dev/rematch-plan.md): talking to a trainer already beaten
-- offers to battle them again.
--
-- An option, off by default (Options' `rematch` row).  With it on, a map
-- trainer whose struct's event is set says their usual line (their own
-- after-battle script, run as a call), then asks "Battle again?".  YES
-- fights the same roster again (the struct's own class and member,
-- `loadtemptrainer`), raised to the party by LEVEL SCALING's rules
-- whatever that row says (TrainerRematch.active, read by Scaling's
-- settings): an ordinary trainer to the reference - 5, never down.  The
-- money and the experience are those of any trainer battle, every time:
-- no limit and nothing stored.  NO ends the talk: the line is already said.
-- A script of their own that fights (a phone rematch) or ends the talk in a
-- whiteout is not followed by the question.
--
-- The trainer's struct keeps its place; its after-battle script gets one
-- command of the cart's in front (ScriptLink's OWN table), under a key of
-- the cart's ("cart:rematch:<map>:<n>"), as LeaderRematches does for the
-- leaders.  The engine runs that script in two cases (World's
-- TALK_TO_TRAINER_SCRIPT, `scripttalkafter`): right after the first battle,
-- with the VM's `justBattled` set, and on every later talk.  The command
-- hands the script on in the first case and with the option off.
--
-- Not offered: boss classes (Scaling.isBoss: leaders, Lyra, Silver, the
-- cart's rivals), Team Rocket's executives and a struct with no class the
-- roster knows (the command hands their script on); the facilities' maps
-- (TrainerRematch.SKIP_MAPS) are not wrapped at all.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.TrainerRematch"):gsub("TrainerRematch$", "")

local TrainerRematch = {}

TrainerRematch.OP = "cart_trainer_rematch"
TrainerRematch.SCRIPT_PREFIX = "cart:rematch:"
TrainerRematch.TEXT_ASK = "cart:rematch:ask"
TrainerRematch.ASK = "Battle again?"

-- Story battles that stand on a map as trainer objects.
TrainerRematch.SKIP_CLASSES = { ARCHER = true, ARIANA = true, PROTON = true, PETREL = true, GIOVANNI = true }

-- The facilities: their battles are their own (decision 6).
TrainerRematch.SKIP_MAPS = {
  BATTLE_TOWER_1F = true, BATTLE_TOWER_2F = true, BATTLE_TOWER_BATTLE_ROOM = true, BATTLE_TOWER_HALLWAY = true,
  BATTLE_TOWER_ELEVATOR = true, BATTLE_TOWER_OUTSIDE = true,
  BATTLE_FACTORY_1F = true, BATTLE_FACTORY_BATTLE_ROOM = true, BATTLE_FACTORY_HALLWAY = true,
  TRAINER_HOUSE_1F = true, TRAINER_HOUSE_B1F = true,
  FIGHTING_DOJO = true,
  NATIONAL_PARK_BUG_CONTEST = true, ROUTE_35_NATIONAL_PARK_GATE = true,
  ROUTE_36_NATIONAL_PARK_GATE = true,
  WILLS_ROOM = true, KOGAS_ROOM = true, BRUNOS_ROOM = true, KARENS_ROOM = true, LANCES_ROOM = true,
}
-- The cart's own facility maps (Trial Isle and its annex) are skipped by
-- the prefix of their ids.
TrainerRematch.SKIP_PREFIXES = { "CART_TRIAL", "TRIAL_ISLE", "CART_ANNEX", "BATTLE_ANNEX" }

-- Set around a rematch's battle: Scaling's settings read LEVEL SCALING as
-- All while it is.
TrainerRematch.active = false

function TrainerRematch.enabled(save)
  return require(ROOT .. "Options").get(save, "rematch") == true
end

function TrainerRematch.skipMap(mapId)
  local id = tostring(mapId)
  if TrainerRematch.SKIP_MAPS[id] then return true end
  for _, prefix in ipairs(TrainerRematch.SKIP_PREFIXES) do
    if id:sub(1, #prefix) == prefix then return true end
  end
  return false
end

-- ------------------------------------------------------------ the install

-- Every trainer struct on `maps` off the facilities' maps gets the cart's
-- command in front of its after-battle script, under a key of the cart's.
-- Which trainers fight is decided when talked to (TrainerRematch.fighter):
-- the classes are Polished's only once the game is up.  Returns how many
-- were wired and how many maps' structs were left alone.
function TrainerRematch.install(maps, scripts, text)
  local wired, skipped = 0, 0
  if type(maps) ~= "table" or type(scripts) ~= "table" then return 0, 0 end
  for mapId, def in pairs(maps) do
    local objects = type(def) == "table" and def.objects or {}
    local skip = TrainerRematch.skipMap(mapId)
    for i, obj in ipairs(objects) do
      local t = type(obj) == "table" and type(obj.trainer) == "table" and obj.trainer
      if t and t.cartRematchScript ~= nil then
        wired = wired + 1
      elseif t and skip then
        skipped = skipped + 1
      elseif t then
        local key = TrainerRematch.SCRIPT_PREFIX .. tostring(mapId) .. ":" .. tostring(obj.index or i)
        local rows = { { op = TrainerRematch.OP } }
        for _, r in ipairs(t.scriptKey and scripts[t.scriptKey] or {}) do rows[#rows + 1] = r end
        if #rows == 1 then rows[2] = { op = "end" } end
        scripts[key] = rows
        t.cartRematchScript = t.scriptKey or false
        t.scriptKey = key
        wired = wired + 1
      end
    end
  end
  if text then text[TrainerRematch.TEXT_ASK] = TrainerRematch.ASK .. "{DONE}" end
  return wired, skipped
end

-- Whether a struct's trainer is one REMATCH covers: a class the roster
-- knows, not a boss, not a Rocket executive.  `classes` the trainers'
-- classes by id.  Second value: why not.
function TrainerRematch.fighter(classes)
  local Scaling = require(ROOT .. "battle.Scaling")
  local byIndex = {}
  for id, c in pairs(type(classes) == "table" and classes or {}) do
    if type(c) == "table" and c.index then byIndex[c.index] = { id = id, record = c } end
  end
  return function(t)
    local entry = type(t) == "table" and byIndex[t.class]
    if not entry then return false, "unknown class " .. tostring(type(t) == "table" and t.class) end
    if TrainerRematch.SKIP_CLASSES[entry.id] then return false, "story " .. entry.id end
    if Scaling.isBoss(entry.record) then return false, "boss " .. entry.id end
    return true
  end
end

-- ------------------------------------------------------------ the scene

-- `run(op, row)` runs one script row; `env`: save, justBattled(),
-- fights() (the talked-to trainer is one REMATCH covers), beaten(),
-- answer() (the yes/no just asked), aborted(), script (the trainer's own
-- after-battle script, said first through `scall`; nil: none).  Returns
-- what happened; only "pass" hands the script on.
function TrainerRematch.scene(run, env)
  TrainerRematch.active = false
  if not TrainerRematch.enabled(env.save) then return "pass" end
  if env.justBattled() then return "pass" end
  if env.fights and not env.fights() then return "pass" end
  if env.beaten and not env.beaten() then return "pass" end
  -- Their line first (playtest, 2026-11-25), then the question.
  if env.script then
    run("scall", { script = env.script })
    if env.aborted() then return "aborted" end
    if env.justBattled() then return "theirs" end
  end
  run("opentext", {})
  run("writetext", { text = TrainerRematch.TEXT_ASK })
  run("yesorno", {})
  local yes = env.answer()
  run("closetext", {})
  if not yes then return "no" end
  run("loadtemptrainer", {})
  TrainerRematch.active = true
  run("startbattle", {})
  TrainerRematch.active = false
  if env.aborted() then return "aborted" end
  run("reloadmapafterbattle", {})
  if env.aborted() then return "lost" end
  return "rematch"
end

-- ------------------------------------------------------------ the wiring

TrainerRematch.state = {}

function TrainerRematch.apply(mod, link, Log)
  local game = mod.game
  local d = game and game.data
  local wired, skipped = 0, 0
  if d then wired, skipped = TrainerRematch.install(d.gen2Maps, d.gen2Scripts, d.gen2Text) end
  TrainerRematch.state.wired, TrainerRematch.state.skipped = wired, skipped
  -- Built on the first talk, when the classes are Polished's.
  local fighter
  function TrainerRematch.state.fights(t)
    if not fighter then
      local tr = game and game.data and (rawget(game.data, "gen2Trainers") or game.data.trainers)
      fighter = TrainerRematch.fighter(tr and tr.classes)
    end
    return fighter(t)
  end
  if link and link.OWN then
    link.OWN[TrainerRematch.OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local world = game and game.world
      local save = world and world.game and world.game.save
      if not (vm and world and save) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local result = TrainerRematch.scene(run, {
        save = save,
        justBattled = function() return vm.justBattled and true or false end,
        fights = function() return TrainerRematch.state.fights(vm.trainerObject) end,
        beaten = function()
          local flag = vm.trainerObject and vm.trainerObject.event
          if flag == nil then return true end
          return vm.events and vm.events:get(flag) and true or false
        end,
        answer = function() return (vm.scriptVar or 0) ~= 0 end,
        aborted = function() return vm.aborted and true or false end,
        script = vm.trainerObject and vm.trainerObject.cartRematchScript or nil,
      })
      TrainerRematch.active = false
      TrainerRematch.state.last = result
      if result == "pass" then return nil end
      return "end"
    end
  end
  if Log then
    Log.say("trainer rematches: %d trainer structs wired, %d on the facilities' maps (REMATCH, off by default)",
      wired, skipped)
  end
  return wired
end

return TrainerRematch
