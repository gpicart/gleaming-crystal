-- Kurt gives the GS Ball and the spiky-eared Pichu after the Elite Four
-- (docs/dev/hidden-events-hints-plan.md, decision 1).
--
-- Polished hands the GS Ball out through a Wonder Trade in Goldenrod's
-- PokeCom Center: the first trade after the Elite Four (EVENT_BEAT_ELITE_FOUR)
-- answers a spiky-eared Pichu and the ball (EVENT_GOT_GS_BALL_FROM_POKECOM_
-- CENTER and EVENT_CAN_GIVE_GS_BALL_TO_KURT), Kurt keeps it a day
-- (EVENT_GAVE_GS_BALL_TO_KURT, ENGINE_KURT_MAKING_BALLS), and the next talk
-- starts the scene where the ball shakes (`.NotMakingBalls` in
-- KurtsHouse.asm).  Nothing in the game points at the trade.
--
-- Here Kurt has the ball himself.  On every arrival in his house with the
-- Elite Four beaten, the ball not yet shown (727) and no Apricorn order in
-- his hands (ENGINE_KURT_MAKING_BALLS), the cart sets the three events the
-- trade and the hand-over would have set (727, 289, 290), so Kurt's talk
-- goes straight to the shaking ball: his own Apricorn balls first, as the
-- ROM's script orders them, then the scene.  From there Polished's script
-- runs as it is: Kurt runs out, and Azalea's scene gives the ball and says
-- the forest is restless.  The cart changes two of its lines and gives the
-- Pichu right after the ball, the same one the trade gave (level 30, the
-- player's own, perfect DVs, QUIRKY, its hidden ability, in a Poke Ball):
-- into the party, or a box when the party is full (GiftBox.lua).
-- WonderTrade.lua no longer has a fixed trade.
--
-- Mechanisms: a wrap of World:setMap (the events, before the map's
-- callbacks), rows in data.gen2Text and data.gen2Scripts (Azalea's scene
-- gains one op of the cart's), and that op through ScriptLink.OWN.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.KurtGsBall"):gsub("KurtGsBall$", "")

local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local Kurt = {}

-- Polished's flags (constants/event_flags.asm, counted from 0).
Kurt.EVENT_BEAT_ELITE_FOUR = 73
Kurt.EVENT_GOT_GS_BALL = 727 -- EVENT_GOT_GS_BALL_FROM_POKECOM_CENTER
Kurt.EVENT_CAN_GIVE_GS_BALL = 289
Kurt.EVENT_GAVE_GS_BALL = 290
Kurt.MAKING_BALLS = "ENGINE_KURT_MAKING_BALLS"
Kurt.MAP = "KURTS_HOUSE"

Kurt.OP = "cart_kurt_pichu"
-- Azalea's scene (AzaleaTown_CelebiTrigger) and its two lines.
Kurt.SCENE = PLACE["AzaleaTown_CelebiTrigger"]
Kurt.GS_BALL_ITEM = 26 -- verbosegivekeyitem GS_BALL's operand
Kurt.TEXTS = {
  -- KurtsHouseKurtThisBallStartedToShakeText.
  {
    key = PLACE["KurtsHouseKurtThisBallStartedToShakeText"],
    was = "{PLAYER}!\012This Ball started",
    text = "{PLAYER}! Good\ntiming!"
      .. "\012A Pichu with odd\nears turned up at\011my door with this\011old Ball."
      .. "\012Gold and silver.\nI've never seen\011one like it."
      .. "\012…Huh? It started\nto shake!{DONE}",
  },
  -- Outside: the ball handed over.
  {
    key = PLACE["AzaleaTown_CelebiTrigger#2"],
    was = "{PLAYER}, here's",
    text = "{PLAYER}, take\nthis GS Ball!{DONE}",
  },
}
Kurt.PICHU_LINE = "And take the Pichu\nalong. It won't\vleave that Ball\valone!"
Kurt.RECEIVED = "{PLAYER} received\nPICHU!"

-- The Pichu (WonderTrade's GetGSBallPichu, as the trade made it).
Kurt.PICHU = {
  species = "PICHU", form = "PICHU_SPIKY_EARED_FORM", level = 30, nature = "QUIRKY", abilitySlot = 3,
}

-- Whether the ball is Kurt's to show now.  `events` is the VM's table;
-- `makingBalls` the daily flag of an Apricorn order.
function Kurt.due(events, makingBalls)
  if not events then return false end
  return events:get(Kurt.EVENT_BEAT_ELITE_FOUR) and not events:get(Kurt.EVENT_GOT_GS_BALL)
    and not makingBalls and true or false
end

-- On arrival in Kurt's house: the three events.  Answers true when set.
function Kurt.arrive(world, mapId)
  if mapId ~= Kurt.MAP or not (world and world.events) then return false end
  local making = false
  if world.engineFlag and world.engineFlagId then
    local ok, on = pcall(function() return world:engineFlag(world:engineFlagId(Kurt.MAKING_BALLS)) end)
    making = ok and on and true or false
  end
  if not Kurt.due(world.events, making) then return false end
  world.events:set(Kurt.EVENT_GOT_GS_BALL, true)
  world.events:set(Kurt.EVENT_CAN_GIVE_GS_BALL, true)
  world.events:set(Kurt.EVENT_GAVE_GS_BALL, true)
  Kurt.state.arrived = (Kurt.state.arrived or 0) + 1
  return true
end

-- Kurt's two lines, while the ROM's still open the same way.  Answers how
-- many changed.
function Kurt.patchTexts(text)
  local n = 0
  if type(text) ~= "table" then return 0 end
  for _, row in ipairs(Kurt.TEXTS) do
    local line = text[row.key]
    if type(line) == "string" and line:sub(1, #row.was) == row.was then
      text[row.key] = row.text
      n = n + 1
    end
  end
  return n
end

-- The Pichu's op right after `verbosegivekeyitem GS_BALL` in Azalea's
-- scene.  Answers true when placed (false on a second call).
function Kurt.patchScene(scripts)
  local list = type(scripts) == "table" and scripts[Kurt.SCENE]
  if type(list) ~= "table" then return false end
  for _, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == Kurt.OP then return false end
  end
  for i, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == "verbosegivekeyitem"
        and type(cmd.args) == "table" and cmd.args[1] == Kurt.GS_BALL_ITEM then
      table.insert(list, i + 1, { op = Kurt.OP })
      return true
    end
  end
  return false
end

-- The Pichu as the trade made it, on a mon the engine built: the form,
-- perfect DVs, QUIRKY, its hidden ability, not shiny, the player's own, a
-- Poke Ball, no item.  `restat` builds its stats again.
function Kurt.dress(mon, player, restat)
  if type(mon) ~= "table" then return mon end
  local P = Kurt.PICHU
  mon.dvs = type(mon.dvs) == "table" and mon.dvs or {}
  for _, k in ipairs({ "hp", "attack", "defense", "speed", "special", "specialAttack", "specialDefense" }) do
    mon.dvs[k] = 15
  end
  mon.form, mon.dvs.form = P.form, P.form
  mon.dvs.nature, mon.dvs.abilitySlot, mon.dvs.shiny = P.nature, P.abilitySlot, false
  player = player or {}
  if player.name then mon.ot, mon.otName = player.name, player.name end
  if player.id then mon.otId = player.id end
  if type(mon.caught) ~= "table" then mon.caught = { time = 0, level = 0, location = 0 } end
  mon.caught.ball = "POKE_BALL"
  mon.caughtBall = nil
  mon.item = nil
  if restat then restat(mon) end
  mon.hp = mon.maxHp or mon.hp
  return mon
end

Kurt.state = {}

-- "received" and the jingle, waited on.
local function received(vm, world, save)
  local name = save.player and save.player.name or ""
  vm:showRaw((Kurt.RECEIVED:gsub("{PLAYER}", function() return name end)),
    vm.canHoldStayed and vm:canHoldStayed() or nil)
  if world.playSfxNamed then
    require("src.core.Sound").waitSfxDone()
    world:playSfxNamed("Sfx_CaughtMon", 2)
  end
  if vm.holdStayed and vm:holdStayed("sfx") then vm:holdStayed("button") end
end

-- The engine's givepoke with the form named ahead: the mon it built, in the
-- party or not (a full party keeps it out).
local function build(give, save, index)
  local P = Kurt.PICHU
  local Forms = require(ROOT .. "Forms")
  Forms.pend(P.species, P.form)
  local before = #(save.party or {})
  local mon = give(index, P.level, 0)
  Forms.take(P.species)
  if type(mon) ~= "table" and #(save.party or {}) > before then mon = save.party[#save.party] end
  return type(mon) == "table" and mon or nil
end

-- The Pokedex marks for the Pichu.
local function mark(save, mon)
  local okD, DexForms = pcall(require, ROOT .. "DexForms")
  if okD then pcall(DexForms.markMon, save, mon, "caught") end
  save.pokedex = save.pokedex or {}
  save.pokedex.seen = save.pokedex.seen or {}
  save.pokedex.caught = save.pokedex.caught or {}
  save.pokedex.seen[Kurt.PICHU.species], save.pokedex.caught[Kurt.PICHU.species] = true, true
end

-- The op: the line, "received", the jingle, the Pichu into the party (the
-- nickname question) or a box (its line).  `env`: save, data, world, vm.
-- Answers "party", "box", "no room" or nil.
function Kurt.give(env)
  local vm, save, data, world = env.vm, env.save, env.data, env.world
  local def = data and data.pokemon and data.pokemon[Kurt.PICHU.species]
  local give = vm and (vm.givePokeFn or (world and world.scriptHooks and world.scriptHooks.givePoke))
  if not (def and def.index and give and save) then return nil end
  local GiftBox = require(ROOT .. "GiftBox")
  local box = GiftBox.room(save)
  vm:showRaw(Kurt.PICHU_LINE)
  if box == false then return "no room" end
  received(vm, world, save)
  local mon = build(give, save, def.index)
  if not mon then return nil end
  local Identity = require(ROOT .. "battle.Identity")
  Kurt.dress(mon, save.player, function(m) Identity.restat(m, data) end)
  mark(save, mon)
  Kurt.state.given = mon
  if box then
    GiftBox.store(save, data, mon, box)
    vm:showRaw(GiftBox.line(data, save, mon, box))
    return "box"
  end
  require("src.script.gen2.Specials").askNickname(vm, mon)
  return "party"
end

Kurt.hooked = false
function Kurt.hook()
  if Kurt.hooked then return end
  Kurt.hooked = true
  local World = require("src.world.gen2.World")
  local setMap = Patch.original(World, "setMap")
  Patch.wrap(World, "setMap", function(self, mapId, ...)
    pcall(Kurt.arrive, self, mapId)
    return setMap(self, mapId, ...)
  end)
end

function Kurt.apply(mod, link, Log)
  local data = mod and mod.game and mod.game.data
  local texts = Kurt.patchTexts(data and data.gen2Text)
  local placed = Kurt.patchScene(data and data.gen2Scripts)
  Kurt.hook()
  if link and link.OWN then
    link.OWN[Kurt.OP] = function(_, ctx)
      local g = mod.game
      local vm = ctx and ctx.vm
      if not (vm and g and g.save and g.world) then return nil end
      local result = Kurt.give({ vm = vm, save = g.save, data = g.data, world = g.world })
      Kurt.state.result = result
      if Log then Log.say("kurt: the spiky-eared Pichu (%s)", tostring(result)) end
      return nil
    end
  end
  if Log then
    Log.say("kurt: the GS Ball after the Elite Four (%d of %d lines, Pichu %s)", texts, #Kurt.TEXTS,
      placed and "placed" or "not placed")
  end
  return true
end

return Kurt
