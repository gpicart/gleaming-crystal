-- The route leaders wait to be spoken to (playtest, 2026-12-31).
--
-- Some of Polished's routes have a leader: a trainer who battles, for a
-- held item, once everyone else there has been beaten.  All of them are
-- plain people (OBJECTTYPE_SCRIPT) but the first, Route 31's Finch.  He is
-- also a `trainer 0, 0` (class 0, a "talking trainer"): he spots the
-- player, plays an encounter tune and walks up, only to say that he will
-- not battle yet.  Speaking to him first does the same, even with everyone
-- beaten: his challenge has to wait for a second talk.
--
-- The cart makes him a plain person too: no sight, and his own script when
-- he is spoken to.  That script already says the same line while somebody
-- is left to beat, so nothing he says is lost.  His struct's flag
-- (EVENT_INTRODUCED_ROUTE_LEADERS) gates nothing else in Polished.
--
-- He is found by what he is, not by name: a class-0 trainer whose own
-- script starts a battle.  The other talking trainers never battle
-- (Olivine Gym's two are OlivineGymTrainers', Rocky Beach's tells of the
-- Pikablu) and keep their scene.
local RouteLeaders = {}

local function fights(script)
  for _, row in ipairs(script or {}) do
    if row.op == "startbattle" then return true end
  end
  return false
end

function RouteLeaders.isLeader(obj, scripts)
  local t = obj.trainer
  return type(t) == "table" and tonumber(t.class) == 0
    and t.scriptKey ~= nil and fights(scripts[t.scriptKey])
end

local function makePlain(obj)
  obj.scriptKey = obj.trainer.scriptKey
  obj.type, obj.typeId, obj.sight = "OBJECTTYPE_SCRIPT", 0, 0
  obj.trainer = nil
end

-- `maps` and `scripts` are the routed tables, after Trainers.normalize (the
-- struct carries scriptKey).  Returns how many leaders were changed.
function RouteLeaders.install(maps, scripts)
  local n = 0
  for _, def in pairs(maps or {}) do
    for _, obj in ipairs(type(def) == "table" and def.objects or {}) do
      if RouteLeaders.isLeader(obj, scripts or {}) then
        makePlain(obj)
        n = n + 1
      end
    end
  end
  return n
end

function RouteLeaders.apply(mod, Log)
  local d = mod.game and mod.game.data
  local n = d and RouteLeaders.install(d.gen2Maps, d.gen2Scripts) or 0
  if Log then Log.say("route leaders: %d no longer spots the player", n) end
  return n
end

return RouteLeaders
