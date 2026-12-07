-- The encounter counter per species.
--
-- Not Polished's.  `save.gleamingMet[species]` counts the wild battles
-- against each species: the grass and the water, the rods, Headbutt and
-- Rock Smash, the DexNav's calls, the statics, the Safari Zone and the Bug-
-- Catching Contest.  Trainer battles, link battles and Lyra's catching
-- lesson never count.  A save from before this version starts with an
-- empty table.  The Pokedex's evolution page (ui/DexEvolution.lua) and the
-- DexNav's rows (ui/DexNavMenu.lua) show it.
--
-- The engine emits `battle.started` twice for one battle on Gen 2 (the
-- battle core, src/battle/gen2/Battle.lua, and the screen,
-- src/ui/gen2/BattleState.lua).  Only the screen's is counted: it is the
-- one that knows a tutorial (`tutorial`, Lyra's lesson), as Nuzlocke.lua
-- reads it; the core battle object keys a weak set so a battle is counted
-- once even if the screen were to emit again.
--
-- Mechanism: the `battle.started` event.
local MetCounter = {}

MetCounter.KEY = "gleamingMet"
MetCounter.MAX = 99999

function MetCounter.get(save, species)
  local t = save and save[MetCounter.KEY]
  return (t and species and tonumber(t[species])) or 0
end

function MetCounter.add(save, species)
  if not (save and species) then return 0 end
  local t = save[MetCounter.KEY]
  if type(t) ~= "table" then
    t = {}
    save[MetCounter.KEY] = t
  end
  t[species] = math.min(MetCounter.MAX, (tonumber(t[species]) or 0) + 1)
  return t[species]
end

-- The battle core of a `battle.started` payload (the screen carries it as
-- `.battle`), and whether the battle is one the counter takes.
function MetCounter.coreOf(payload)
  local b = payload and payload.battle
  if type(b) ~= "table" then return nil end
  if type(b.battle) == "table" then return b.battle, b end
  return b, nil
end

function MetCounter.counts(payload)
  if not payload or payload.kind ~= "wild" or not payload.species then return false end
  local core, screen = MetCounter.coreOf(payload)
  if not (core and screen) then return false end
  if (screen and (screen.tutorial or screen.link)) or core.tutorial or core.link then return false end
  return true
end

MetCounter.state = { seen = setmetatable({}, { __mode = "k" }) }

-- One `battle.started`: counts the species once a battle.  Returns the new
-- count, or nil.
function MetCounter.onStarted(save, payload)
  if not MetCounter.counts(payload) then return nil end
  local core = MetCounter.coreOf(payload)
  local seen = MetCounter.state.seen
  if seen[core] then return nil end
  seen[core] = true
  return MetCounter.add(save, payload.species)
end

function MetCounter.apply(mod, Log)
  mod.events:on("battle.started", function(p)
    local game = mod.game
    MetCounter.onStarted(game and game.save, p)
  end)
  if Log then Log.say("met counter: every wild battle counted by species (save.%s)", MetCounter.KEY) end
end

return MetCounter
