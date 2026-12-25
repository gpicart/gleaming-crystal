-- Yellow on the way to Walker (gpicart 2026-12-03).
--
-- Polished puts Yellow in the Yellow Forest's north-east glade, whose only
-- shore is the river above the falls: HM Waterfall's, so the player who
-- comes for Fly (Walker, four badges) cannot reach her, and her levels
-- (LEVEL_FROM_BADGES) and the cart's set (BossSets' specials_a, four
-- badges) are a Fly-time fight.  Beating her opens her Fighting Dojo
-- rematch and Ivy's starter, so missing her costs both.
--
-- The cart stands her at the foot of the stairs up to Walker (7,28), the
-- one cell-wide way to him (cart/tests/drivers/yellowspot.lua measures it),
-- facing down.  Once beaten she steps aside, off the stairs (down when the
-- player talked to her from the right, right when from below), and every
-- later load puts her at (8,28), beside the stairs.  Her scripts and lines
-- are Polished's.
--
-- Mechanisms: her object in data.gen2Maps written once (tagged), a
-- MAPCALLBACK_OBJECTS row and its script in data.gen2Scripts, a row after
-- her battle's `setevent EVENT_BEAT_YELLOW`, and one script op of the
-- cart's (ScriptLink's OWN table).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.YellowSpot"):gsub("YellowSpot$", "")

local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local YellowSpot = {}

YellowSpot.MAP = "YELLOW_FOREST"
YellowSpot.SPRITE = "SPRITE_YELLOW"
YellowSpot.FROM = { x = 47, y = 6 }
YellowSpot.AT = { x = 7, y = 28 }
YellowSpot.BESIDE = { x = 8, y = 28 }
-- constants/event_flags.asm.
YellowSpot.EVENT_BEAT_YELLOW = 1488
-- Her battle (YellowForestYellowScript's battle arm) and the cart's keys.
YellowSpot.BATTLE = PLACE["YellowForestYellowBattleScript"]
YellowSpot.CALLBACK = "cart:yellowspot:objects"
YellowSpot.CALLBACK_END = "cart:yellowspot:end"
YellowSpot.OP = "cart_yellow_aside"
-- The callback's move beside the stairs.  World:moveObject reads the
-- object by its place in the live def's list, which the cart's other
-- modules may have changed, so the op finds her there.
YellowSpot.PLACE_OP = "cart_yellow_beside"
-- Polished's movement bytes: step_down, step_right, step_end.
YellowSpot.STEP_DOWN, YellowSpot.STEP_RIGHT, YellowSpot.STEP_END = 0x0c, 0x0f, 0x47

local function yellowObject(def)
  for _, o in ipairs(def.objects or {}) do
    if o.sprite == YellowSpot.SPRITE then return o end
  end
end

-- Her object to the stairs, the callback and the step aside.  Answers true
-- when the map changed (false: already done, or the ROM's map moved her).
function YellowSpot.install(maps, scripts)
  local def = maps and maps[YellowSpot.MAP]
  if type(def) ~= "table" then return false end
  local o = yellowObject(def)
  if not o or o.cartYellowSpot then return false end
  if o.x ~= YellowSpot.FROM.x or o.y ~= YellowSpot.FROM.y then return false end
  local Objects = require(ROOT .. "Objects")
  o.x, o.y = YellowSpot.AT.x, YellowSpot.AT.y
  o.movement = Objects.CRYSTAL_MOVEMENT.STANDING_DOWN
  o.movementId = o.movement
  o.polishedMovement = "SPRITEMOVEDATA_STANDING_DOWN"
  o.radius = { x = 0, y = 0 }
  o.cartYellowSpot = true
  -- The script's object id for applymovement: object_const_def starts at
  -- 2 (World:objectEntity matches the extracted index plus one).
  local index = o.index + 1
  def.callbacks = def.callbacks or {}
  def.callbacks[#def.callbacks + 1] = {
    callback = "MAPCALLBACK_OBJECTS", scriptKey = YellowSpot.CALLBACK,
  }
  if scripts then
    scripts[YellowSpot.CALLBACK] = {
      { op = "checkevent", event = YellowSpot.EVENT_BEAT_YELLOW, args = { 0, 0 } },
      { op = "iffalse", script = YellowSpot.CALLBACK_END, args = { 0, 0 } },
      { op = YellowSpot.PLACE_OP },
      { op = "endcallback" },
    }
    scripts[YellowSpot.CALLBACK_END] = { { op = "endcallback" } }
    local battle = scripts[YellowSpot.BATTLE]
    if type(battle) == "table" then
      for i, row in ipairs(battle) do
        if row.op == "setevent" and row.event == YellowSpot.EVENT_BEAT_YELLOW then
          table.insert(battle, i + 1, { op = YellowSpot.OP, object = index })
          break
        end
      end
    end
  end
  return true
end

-- Which way she steps once beaten: right when the player stands below her,
-- down otherwise (the player came along row 28 from the right).
function YellowSpot.asideStep(px, py)
  if px == YellowSpot.AT.x and py == YellowSpot.AT.y + 1 then return YellowSpot.STEP_RIGHT end
  return YellowSpot.STEP_DOWN
end

-- Her object beside the stairs in the live map (World:moveObject takes
-- her place in def.objects plus one).  Answers true when moved.
function YellowSpot.placeBeside(world)
  local def = world and world.map and world.map.def
  if not (def and world.moveObject) then return false end
  for i, o in pairs(def.objects or {}) do
    if type(o) == "table" and o.cartYellowSpot then
      world:moveObject(i + 1, YellowSpot.BESIDE.x, YellowSpot.BESIDE.y)
      return true
    end
  end
  return false
end

function YellowSpot.apply(mod, link, Log)
  local data = mod and mod.game and mod.game.data
  local done = data and YellowSpot.install(data.gen2Maps, data.gen2Scripts)
  if link and link.OWN then
    link.OWN[YellowSpot.OP] = function(next, ctx, _, _, cmd)
      local world = mod.game and mod.game.world
      local p = world and world.player
      if not (p and ctx and ctx.vm and ctx.vm.movements) then return nil end
      local bytes = { YellowSpot.asideStep(p.cellX, p.cellY), YellowSpot.STEP_END }
      require(ROOT .. "ScriptLink").translateSteps(bytes)
      local key = "cart:yellowspot:" .. table.concat(bytes, ",")
      ctx.vm.movements[key] = bytes
      local row = { op = "applymovement", object = cmd.object, movement = key, args = { cmd.object } }
      return next(ctx, "applymovement", row.args, row)
    end
  end
  if link and link.OWN then
    link.OWN[YellowSpot.PLACE_OP] = function()
      local world = mod.game and mod.game.world
      YellowSpot.placeBeside(world)
      return nil
    end
  end
  if Log then Log.say("yellow spot: %s", done and "at the foot of Walker's stairs" or "left as it is") end
  return done
end

return YellowSpot
