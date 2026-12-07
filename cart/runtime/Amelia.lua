-- Amelia and Super Fly (docs/dev/super-fly-plan.md, PR 2).
--
-- Not Polished's: the cart's.  The girl who gave HM02 Fly in Red and Blue
-- is back in her Route 16 house (ROUTE_16_FUCHSIA_SPEECH_HOUSE, behind
-- the Cut tree), where Polished's Lady still wonders where she went.
-- Talking to her starts a battle that can be lost (BATTLETYPE_CANLOSE, as
-- Silver's in Cherrygrove: no white-out, the party healed after it either
-- way); a loss is tried again by talking to her again.  A win teaches
-- Super Fly: `save.gleamingSuperFly`, which ui/Pokegear.lua reads for START
-- on the Fly screen.  Her line after, and the Lady's new one.
--
-- She is a class of her own past the Orange leaders and the Battle Brains
-- ($F0), with the Cooltrainer's AI, items, DVs, EVs, money, picture and
-- palette and `boss = true`, so LEVEL SCALING, DIFFICULTY, RETRY BOSSES and
-- the boss items read her as any boss.  She stands with EXTRAS Off too,
-- as the cart's people met by walking up to them; Lyra's call about her
-- (Announce.lua, `superfly`) follows EXTRAS.
--
-- Mechanisms: the class into the cache's trainer table before
-- Trainers.apply (as Rivals.prepare), her object and the Lady's script key
-- in the routed map, scripts and lines in the routed tables, the scene
-- through ScriptLink's own op (`cart_amelia`).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Amelia"):gsub("Amelia$", "")

local Amelia = {}

Amelia.KEY = "gleamingSuperFly"
Amelia.LOST = "gleamingAmeliaLost"
Amelia.MAP = "ROUTE_16_FUCHSIA_SPEECH_HOUSE"
Amelia.X, Amelia.Y, Amelia.FACING = 6, 3, "down"
Amelia.SPRITE = "SPRITE_ACE_TRAINER_F"
Amelia.LADY_SPRITE = "SPRITE_LADY"
Amelia.CLASS, Amelia.INDEX = "AMELIA", 0xF0
-- The class whose AI, items, DVs, EVs, money, picture and palette she takes.
Amelia.BASE = "COOLTRAINERF"
Amelia.NAME = "Amelia"
Amelia.OP = "cart_amelia"
Amelia.PREFIX = "cart:amelia:"
Amelia.TAG = "amelia"
-- Polished's VAR_BATTLETYPE and BATTLETYPE_CANLOSE (Cherrygrove's loadvar).
Amelia.VAR_BATTLETYPE, Amelia.BATTLETYPE_CANLOSE = 3, 1
Amelia.HEAL_PARTY = 20 -- specialOrder: HealParty
Amelia.MAX_LINE = 18

-- Six flyers at Kanto's leaders' levels, Pidgeot the ace (a nod to Red and
-- Blue).  Moves are Polished's level-up sets (none named).
Amelia.PARTY = {
  { species = "NOCTOWL", level = 57, item = "SITRUS_BERRY" },
  { species = "DODRIO", level = 58, item = "FOCUS_SASH" },
  { species = "SKARMORY", level = 58, item = "ROCKY_HELMET" },
  { species = "TOGEKISS", level = 59, item = "LEFTOVERS" },
  { species = "CHARIZARD", level = 60, item = "CHARCOAL" },
  { species = "PIDGEOT", level = 62, item = "SHARP_BEAK" },
}

-- 18 glyphs a line: \n the second line, \v a scroll, \f a new box.
Amelia.LINES = {
  first = "Three years ago, I\ngave a trainer\vHM02 FLY in this\vvery house.\f" ..
    "Since then, my\nbirds and I have\vflown over every\vsea.\f" ..
    "Johto, Kanto, even\nthe Orange\vIslands!\f" ..
    "Your Pokémon look\nlike they want to\vfly too.\f" ..
    "Show me how strong\ntheir wings are!",
  again = "Back for more wind\nunder your wings?\vLet's go!",
  win = "What wings!\nYou're ready.",
  loss = "Your wings need\nmore wind!",
  taught = "Your Pokémon can\nnow cross the sea\vbetween regions.\f" ..
    "On the FLY map,\npress START to\vchange region.\f" ..
    "I call it\nSUPER FLY!",
  after = "Fly far,\nfly free!",
  lady = "She came back!\fShe says she flew\nover every sea.",
}

function Amelia.key(what) return Amelia.PREFIX .. what end

function Amelia.romText(line) return line .. "{DONE}" end

function Amelia.has(save) return type(save) == "table" and save[Amelia.KEY] == true end

-- ------------------------------------------------------------ the class

-- Into the cache's trainer table, before Trainers.apply reads it.
-- Returns whether she went in.
function Amelia.prepare(trainers)
  if type(trainers) ~= "table" or type(trainers.classes) ~= "table" then return false end
  local base = trainers.classes[Amelia.BASE] or {}
  local party = {}
  for i, row in ipairs(Amelia.PARTY) do
    party[i] = { species = row.species, level = row.level, item = row.item, formId = 0, moves = {} }
  end
  trainers.classes[Amelia.CLASS] = {
    id = Amelia.CLASS, index = Amelia.INDEX, name = base.name or "Cooltrainer",
    ai = base.ai, attributes = base.attributes, itemSwitch = base.itemSwitch,
    dvs = base.dvs, evs = base.evs, baseMoney = base.baseMoney, gender = base.gender or "FEMALE",
    items = base.items, pic = base.pic, battleTheme = base.battleTheme, encounterMusic = base.encounterMusic,
    boss = true, cartAmelia = true,
    trainers = { { id = Amelia.CLASS .. "_1", index = 1, name = Amelia.NAME, party = party } },
  }
  trainers.palettes = trainers.palettes or {}
  trainers.palettes[Amelia.CLASS] = trainers.palettes[Amelia.BASE]
  return true
end

-- ------------------------------------------------------------ the map

-- Her object and the Lady's line in the routed tables, once.  Returns her
-- object's number on the map (1-based), or nil.
Amelia.state = {}

function Amelia.install(maps, scripts, text, sprites)
  local def = type(maps) == "table" and maps[Amelia.MAP]
  if type(def) ~= "table" then return nil end
  def.objects = def.objects or {}
  local index
  for i, o in ipairs(def.objects) do if o.cartAmelia then index = i end end
  if not index then
    local Objects = require(ROOT .. "Objects")
    local s = sprites and sprites[Amelia.SPRITE]
    local movement = "STANDING_" .. Amelia.FACING:upper()
    index = #def.objects + 1
    def.objects[index] = {
      index = index, x = Amelia.X, y = Amelia.Y, sprite = Amelia.SPRITE, spriteId = s and s.index or nil,
      palette = s and s.palette or "PAL_OW_RED", paletteId = s and s.paletteId or 0,
      movement = Objects.CRYSTAL_MOVEMENT[movement], polishedMovement = "SPRITEMOVEDATA_" .. movement,
      hours = { -1, -1 }, timeOfDay = 255, polishedTimeOfDay = 255,
      radius = { x = 0, y = 0 }, sight = 0, type = "OBJECTTYPE_SCRIPT", typeId = 0,
      scriptKey = Amelia.key("talk"), cartAmelia = true,
    }
  end
  Amelia.state.object = index
  for _, o in ipairs(def.objects) do
    if o.sprite == Amelia.LADY_SPRITE and not o.cartAmelia then o.scriptKey = Amelia.key("lady") end
  end
  if type(scripts) == "table" then
    scripts[Amelia.key("talk")] = { { op = Amelia.OP } }
    scripts[Amelia.key("lady")] = { { op = "jumptextfaceplayer", text = Amelia.key("lady") } }
  end
  if type(text) == "table" then
    local tab = require(ROOT .. "ui.SpeakerTab")
    for what, line in pairs(Amelia.LINES) do
      text[Amelia.key(what)] = Amelia.romText(line)
      if what ~= "lady" and what ~= "win" and what ~= "loss" then tab.register(Amelia.key(what), Amelia.NAME) end
    end
  end
  return index
end

-- ------------------------------------------------------------ the scene

-- `run(op, row)` runs one script row through ScriptLink and the VM; `env`
-- gives the save, aborted(), lost() and her class index.  Answers what
-- happened: "after", "won", "lost" or "aborted".
function Amelia.scene(run, env)
  local save = env.save
  run("faceplayer", {})
  if Amelia.has(save) then
    run("showtext", { text = Amelia.key("after") })
    return "after"
  end
  run("showtext", { text = Amelia.key(save[Amelia.LOST] and "again" or "first") })
  run("winlosstext", { winText = Amelia.key("win"), lossText = Amelia.key("loss") })
  local obj = Amelia.state.object
  if obj then run("setlasttalked", { object = obj, args = { obj } }) end
  local index = env.classIndex or Amelia.INDEX
  run("loadtrainer", { class = index, member = 1, args = { index, 1 } })
  run("loadvar", { args = { Amelia.VAR_BATTLETYPE, Amelia.BATTLETYPE_CANLOSE } })
  run("startbattle", {})
  if env.aborted() then return "aborted" end
  run("reloadmap", {})
  if env.aborted() then return "aborted" end
  local lost = env.lost()
  run("special", { special = "HealParty", id = Amelia.HEAL_PARTY, args = { Amelia.HEAL_PARTY } })
  if lost then
    save[Amelia.LOST] = true
    return "lost"
  end
  save[Amelia.KEY] = true
  save[Amelia.LOST] = nil
  run("showtext", { text = Amelia.key("taught") })
  return "won"
end

-- ------------------------------------------------------------ the wiring

function Amelia.apply(mod, link, Log)
  local game = mod.game
  local d = game and game.data
  local obj
  if d then
    obj = Amelia.install(d.gen2Maps, d.gen2Scripts, d.gen2Text, rawget(d, "gen2Sprites") or d.sprites)
  end
  if link and link.OWN then
    link.OWN[Amelia.OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local world = game and game.world
      local save = world and world.game and world.game.save
      if not (vm and world and save) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local t = game.data.gen2Trainers or game.data.trainers
      local c = t and t.classes and t.classes[Amelia.CLASS]
      Amelia.state.last = Amelia.scene(run, {
        save = save,
        classIndex = c and c.index,
        aborted = function() return vm.aborted and true or false end,
        -- startbattle's result in wScriptVar: 1 is a loss (BATTLE_RESULTS).
        lost = function() return vm.scriptVar == 1 end,
      })
      return nil
    end
  end
  if Log then Log.say("amelia: Route 16's flyer (object %s), Super Fly", tostring(obj)) end
  return obj
end

return Amelia
