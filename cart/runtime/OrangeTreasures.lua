-- The Orange Islands' three treasures and Melody's song
-- (docs/dev/orange-treasures-plan.md, PR 1).  Not in Polished Crystal
-- 3.2.3: gpicart's addition, after the second film.  The data is in
-- orange/Treasures.lua.
--
-- * A guardian (a sage) beside each roof's shrine.  Until the island's bird
--   has been caught or defeated (its object flag, or its caught flag), he
--   says where it is; after, he gives the island's treasure, a key item, and
--   then sends the player to Melody.  The treasure in the bag is the mark,
--   not an event, so it is never given twice.
-- * The shrine reads as a sign on its two front cells: shut, or open once
--   its treasure is in the bag.
-- * Melody in the Shamouti Shrine Ruins: the legend and the count until the
--   three are in the bag; then the song.  With Lugia not caught it comes
--   down to the ruins, a wild battle at level 75, and the song is spent for
--   the day whatever the outcome (`save.gleamingDaily`, cleared by the daily
--   reset).  Caught here, the Whirl Islands' Lugia is gone too.  With Lugia
--   caught she gives her Shell Bell and a Master Ball, once
--   (`save.gleamingMelodyGift`).
local MODULE = ...
local ROOT = (MODULE or ""):gsub("OrangeTreasures$", "")

local OrangeTreasures = {}

OrangeTreasures.OP = "cart_orange_treasure"
OrangeTreasures.PREFIX = "cart:orangetreasure:"
OrangeTreasures.DAILY = "orange:melody"

local function data()
  return require(ROOT .. "orange.Treasures")
end
OrangeTreasures.data = data

function OrangeTreasures.key(what)
  return OrangeTreasures.PREFIX .. what
end

function OrangeTreasures.roof(key)
  for _, r in ipairs(data().roofs) do if r.key == key then return r end end
end

-- ------------------------------------------------------------ the state

function OrangeTreasures.has(save, item)
  local inv = type(save) == "table" and save.inventory
  return type(inv) == "table" and (tonumber(inv[item]) or 0) > 0
end

-- How many of the three treasures the bag holds.
function OrangeTreasures.count(save)
  local n = 0
  for _, r in ipairs(data().roofs) do if OrangeTreasures.has(save, r.item) then n = n + 1 end end
  return n
end

-- The bird met: its object flag (set when its battle ends) or its caught
-- flag.  `env.event(n)` and `env.caught(species)` answer them.
function OrangeTreasures.birdMet(roof, env)
  return (env.event and env.event(roof.fought)) or (env.caught and env.caught(roof.bird)) or false
end

function OrangeTreasures.playedToday(save)
  local d = save and save.gleamingDaily
  return d and d[OrangeTreasures.DAILY] and true or false
end

-- What the guardian does for this save: "given" (the treasure is in the
-- bag), "give" (the bird is met) or "where".
function OrangeTreasures.guardianState(roof, env)
  if OrangeTreasures.has(env.save, roof.item) then return "given" end
  if OrangeTreasures.birdMet(roof, env) then return "give" end
  return "where"
end

-- What Melody does: "legend" (not all three), "gift" (Lugia caught, gift
-- not taken), "after" (gift taken), "spent" (played today), "play".
function OrangeTreasures.melodyState(env)
  local save = env.save
  if OrangeTreasures.count(save) < #data().roofs then return "legend" end
  if env.caught and env.caught(data().melody.lugia.species) then
    return save and save.gleamingMelodyGift and "after" or "gift"
  end
  if OrangeTreasures.playedToday(save) then return "spent" end
  return "play"
end

-- ------------------------------------------------------------ the maps

local function romText(line)
  return line .. "{DONE}"
end
OrangeTreasures.romText = romText

local function tagged(def, tag)
  for _, o in ipairs(def.objects or {}) do if o.cartOrangeTreasure == tag then return true end end
end

local function sign(def, x, y, scriptKey, tag)
  def.bgEvents = def.bgEvents or {}
  for i = #def.bgEvents, 1, -1 do
    local b = def.bgEvents[i]
    if b.x == x and b.y == y then table.remove(def.bgEvents, i) end
  end
  def.bgEvents[#def.bgEvents + 1] = { x = x, y = y, event = "BGEVENT_READ", kind = 0,
    scriptKey = scriptKey, cartOrangeTreasure = tag }
end

-- Everything on the maps, once: the guardians, the shrines' signs, Melody,
-- the scripts and the lines.  `object` is OrangeGyms.object.  Returns how
-- many objects went in.
function OrangeTreasures.install(maps, scripts, text, sprites, object)
  if type(maps) ~= "table" then return 0 end
  local D = data()
  local added = 0
  for _, r in ipairs(D.roofs) do
    local def = maps[r.map]
    if def then
      def.objects = def.objects or {}
      if not tagged(def, r.key .. ":guardian") then
        local index = #def.objects + 1
        def.objects[index] = object(index, r.guardian[1], r.guardian[2], D.guardianSprite, "left", sprites,
          { scriptKey = OrangeTreasures.key(r.key .. ":guardian"), cartOrangeTreasure = r.key .. ":guardian" })
        added = added + 1
      end
      for _, c in ipairs(r.shrine) do
        sign(def, c[1], c[2], OrangeTreasures.key(r.key .. ":shrine"), r.key .. ":shrine")
      end
    end
    if scripts then
      scripts[OrangeTreasures.key(r.key .. ":guardian")] = { { op = OrangeTreasures.OP, roof = r.key, what = "guardian" } }
      scripts[OrangeTreasures.key(r.key .. ":shrine")] = { { op = OrangeTreasures.OP, roof = r.key, what = "shrine" } }
    end
    if text then
      for what, line in pairs(r.lines) do text[OrangeTreasures.key(r.key .. ":" .. what)] = romText(line) end
    end
  end
  local M = D.melody
  local def = maps[M.map]
  if def then
    def.objects = def.objects or {}
    if not tagged(def, "melody") then
      local index = #def.objects + 1
      def.objects[index] = object(index, M.at[1], M.at[2], M.sprite, M.facing, sprites,
        { scriptKey = OrangeTreasures.key("melody"), cartOrangeTreasure = "melody" })
      added = added + 1
    end
  end
  if scripts then
    scripts[OrangeTreasures.key("melody")] = { { op = OrangeTreasures.OP, what = "melody" } }
  end
  if text then
    text[OrangeTreasures.key("hint")] = romText(D.melodyHint)
    text[OrangeTreasures.key("open")] = romText(D.shrineOpen)
    for what, line in pairs(M.lines) do text[OrangeTreasures.key("melody:" .. what)] = romText(line) end
    local tab = require(ROOT .. "ui.SpeakerTab")
    for what in pairs(M.lines) do tab.register(OrangeTreasures.key("melody:" .. what), M.name) end
  end
  return added
end

-- ------------------------------------------------------------ the scenes

-- The guardian: `run(op, row)` runs one script row; `env` answers the
-- save, the flags and gives the key item.
function OrangeTreasures.guardianScene(roof, run, env)
  run("faceplayer", {})
  local state = OrangeTreasures.guardianState(roof, env)
  if state == "where" then
    run("showtext", { text = OrangeTreasures.key(roof.key .. ":where") })
    return "where"
  end
  if state == "give" then
    run("showtext", { text = OrangeTreasures.key(roof.key .. ":open") })
    if not (env.giveKeyItem and env.giveKeyItem(roof.item)) then return "failed" end
  end
  run("showtext", { text = OrangeTreasures.key("hint") })
  return state
end

function OrangeTreasures.shrineScene(roof, run, env)
  local open = OrangeTreasures.has(env.save, roof.item)
  run("showtext", { text = open and OrangeTreasures.key("open") or OrangeTreasures.key(roof.key .. ":shut") })
  return open and "open" or "shut"
end

-- Melody.  `env.battle(species, level)` runs the wild battle and answers
-- its outcome ("caught", "win", "lose", "run", ... or "aborted").
function OrangeTreasures.melodyScene(run, env)
  local M = data().melody
  local save = env.save
  local function say(what) run("showtext", { text = OrangeTreasures.key("melody:" .. what) }) end
  run("faceplayer", {})
  local state = OrangeTreasures.melodyState(env)
  if state == "legend" then
    say("legend")
    local key = OrangeTreasures.key("melody:count:" .. OrangeTreasures.count(save))
    env.text[key] = romText((M.lines.count:gsub("{N}", tostring(OrangeTreasures.count(save)))))
    run("showtext", { text = key })
    return "legend"
  end
  if state == "after" or state == "spent" then
    say(state)
    return state
  end
  if state == "gift" then
    say("gift")
    for _, g in ipairs(M.gifts) do
      if env.giveItem then env.giveItem(g.item, g.quantity) end
    end
    save.gleamingMelodyGift = true
    say("after")
    return "gift"
  end
  -- The song.
  say("play")
  if env.song then env.song() end
  say("rises")
  save.gleamingDaily = save.gleamingDaily or {}
  save.gleamingDaily[OrangeTreasures.DAILY] = true
  local outcome = env.battle and env.battle(M.lugia.species, M.lugia.level) or "aborted"
  if outcome == "caught" then
    if env.setCaught then env.setCaught(M.lugia.species) end
    for _, n in ipairs(M.lugia.events) do if env.setEvent then env.setEvent(n) end end
  end
  return outcome
end

-- ------------------------------------------------------------ the wiring

function OrangeTreasures.apply(mod, link, Log, OrangeGyms)
  local game = mod.game
  local d = game and game.data
  local added = 0
  if d then
    added = OrangeTreasures.install(d.gen2Maps, d.gen2Scripts, d.gen2Text,
      rawget(d, "gen2Sprites") or d.sprites, OrangeGyms.object)
  end
  if link and link.OWN then
    local ScriptLink = require(ROOT .. "ScriptLink")
    link.OWN[OrangeTreasures.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local world = game and game.world
      if not (vm and world and cmd) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local Beasts = require(ROOT .. "Beasts")
      local function flagOf(species) return Beasts.flagOf(Beasts.order, species) end
      local function itemDef(id)
        local items = game.data.items
        return items and items[id]
      end
      local env = {
        save = world.game and world.game.save,
        text = game.data.gen2Text,
        event = function(n) return world.events and world.events:get(n) and true or false end,
        setEvent = function(n) if world.events then world.events:set(n, true) end end,
        caught = function(species)
          local f = flagOf(species)
          return f ~= nil and world:engineFlag(f) and true or false
        end,
        setCaught = function(species)
          local f = flagOf(species)
          if f then world:setEngineFlag(f, true) end
        end,
        -- A key item with SFX_KEY_ITEM's jingle, as TreeMallet's gift.
        giveKeyItem = function(id)
          local def = itemDef(id)
          if not (def and def.index) then return false end
          if world.playSfxNamed then
            vm.specialSound = function()
              require("src.core.Sound").waitSfxDone()
              world:playSfxNamed("Sfx_KeyItem", ScriptLink.SFX_KEY_ITEM)
            end
          end
          link.call(next, ctx, "verbosegiveitem", { def.index, 1 },
            { op = "verbosegiveitem", item = def.index, quantity = 1 })
          vm.specialSound = nil
          return true
        end,
        giveItem = function(id, quantity)
          local def = itemDef(id)
          if not (def and def.index) then return false end
          link.call(next, ctx, "verbosegiveitem", { def.index, quantity },
            { op = "verbosegiveitem", item = def.index, quantity = quantity })
          return true
        end,
        song = function()
          local mon = game.data.pokemon and game.data.pokemon.LUGIA
          if mon and mon.index then run("cry", { id = mon.index, species = mon.index, args = { mon.index }, engineSpecies = true }) end
        end,
        battle = function(species, level)
          local mon = game.data.pokemon and game.data.pokemon[species]
          if not (mon and mon.index) then return "aborted" end
          run("loadwildmon", { species = mon.index, level = level, args = { mon.index, level }, engineSpecies = true })
          run("startbattle", {})
          if vm.aborted then return "aborted" end
          local outcome = vm.battleOutcome
          run("reloadmapafterbattle", {})
          return tostring(outcome or "lose")
        end,
      }
      local outcome
      if cmd.what == "melody" then
        outcome = OrangeTreasures.melodyScene(run, env)
      else
        local roof = OrangeTreasures.roof(cmd.roof)
        if not roof then return nil end
        if cmd.what == "guardian" then
          outcome = OrangeTreasures.guardianScene(roof, run, env)
        else
          outcome = OrangeTreasures.shrineScene(roof, run, env)
        end
      end
      if Log then Log.say("orange treasures: %s %s -> %s",
        tostring(cmd.what), tostring(cmd.roof or ""), tostring(outcome)) end
      return nil
    end
  end
  if Log then Log.say("orange treasures: %d objects (three guardians and Melody)", added) end
  return added
end

return OrangeTreasures
