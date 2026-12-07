-- The house's Day Care (docs/dev/phase29-plan.md).
--
-- Not Polished's: gpicart's idea (2026-11-11, "an expansion of the house that
-- is a day care"), a second Day Care apart from Route 34's ("another day
-- care of its own").  Bought from the estate agent (HouseServices'
-- DAY CARE, three badges, ¥7,500), it is:
--
--   * two places and an egg of its own, kept in save.gleamingHouseDayCare
--     with the shape of the engine's save.dayCare.  What is left at home is
--     taken back at home; Route 34's pair is untouched.  A player with both
--     has four Pokemon growing and two pairs breeding;
--   * the engine's own Day Care (src/core/gen2/Breeding.lua and its screen
--     ui/gen2/DayCareMenu.lua), not a copy: they are handed a stand-in save
--     whose `dayCare` is the house's table and whose every other field reads
--     and writes the real save (the party, the money, the player).  Nothing
--     is ever swapped in the real save, so a save written at any moment
--     holds each table under its own key;
--   * the steps: the cart's wrap of Breeding.step gives the house's pair the
--     engine's growth and egg roll right after Route 34's, on the same step
--     (none on a step that hatches an egg, as the engine's own), whatever
--     EXTRAS says;
--   * a person in the house's second basement (CART_HOUSE_B2F, down the
--     stairs the upgrade opens in the first basement's north-east corner;
--     gpicart 2026-11-18: "make it another basement"; until then she stood in
--     the lot east of the house): with an egg waiting she offers it (the
--     engine's "outside" talk); else she greets (HDC.TEXT.hello), asks which
--     of the two places, and
--     that place's own talk follows (leave, take back, the compatibility
--     line);
--   * the two left there stand on that floor, below her, with their icons;
--     talked to, their cry and "staying at the Day Care";
--   * the AGENDA: "Home: <name> +n" per Pokemon and "Home: an Egg!".
--
-- Fees, the levels gained, the odds and everything about the egg are the
-- ROM's (DayCare.lua's hooks answer for both pairs alike).
--
-- Mechanisms: DailyObjects (the person, the two), one-command scripts, the
-- engine's Gen2DayCareMenu pushed with the stand-in save, a wrap of
-- Breeding.step.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseDayCare"):gsub("HouseDayCare$", "")

local HDC = {}

HDC.KEY = "gleamingHouseDayCare"
HDC.UPGRADE = "daycare"
HDC.OP = "cart_house_daycare"
HDC.SCRIPT = "cart:housedaycare"
HDC.TAG = "housedaycare"
-- On CART_HOUSE_B2F (House.DAYCARE): her cell, then the two places'.
-- Row 1 stays free from the stairs (0, 0) across.
HDC.CELL = { 4, 2 }
HDC.MON_CELLS = { { 2, 4 }, { 6, 4 } }
HDC.MON_SCRIPT = "cart:housedaycare:mon"
-- How far each of the two walks from its place (gpicart 2026-12-03: they
-- move about the basement), as the lot's and the pen's do.
HDC.WANDER = { 1, 1 }
HDC.SPRITE = "SPRITE_GRANNY"
HDC.SIDES = { "man", "lady" }

HDC.TEXT = {
  -- Before the places, a Day-Care greeting in the ROM's own voice (gpicart
  -- 2026-11-25: not straight to "Which place?").
  hello = "Hello, dear! I run\nthe Day-Care here\vin your house.\fI can raise two\nPokémon for you\vwhile you're away.",
  which = "Which place?",
  -- In place of the ROM's "I'm the DAY-CARE MAN/LADY" intros (she just
  -- said who she is, and the man's place had her calling herself a man).
  intro = "Shall I raise a\nPokémon for you,\vdear?",
  empty = "EMPTY",
  cancel = "CANCEL",
  bye = "Come again!",
  agendaMon = "%s +%d",
  agendaEgg = "An Egg!",
  staying = "%s is\nstaying at the\vDay Care.",
}

local function House() return require(ROOT .. "House") end
local function Services() return require(ROOT .. "HouseServices") end

-- ------------------------------------------------------------ the state

function HDC.bought(save)
  return Services().has(save, HDC.UPGRADE) and House().owned(save) and true or false
end

-- The house's table, the engine's shape (Breeding.dayCare fills it in).
function HDC.table(save)
  if type(save) ~= "table" then return nil end
  if type(save[HDC.KEY]) ~= "table" then save[HDC.KEY] = {} end
  return save[HDC.KEY]
end

-- A save for the engine's Day Care functions: `dayCare` is the house's
-- table; everything else is the real save's, read and written through.
function HDC.stand(save)
  local dc = HDC.table(save)
  if not dc then return nil end
  return setmetatable({ dayCare = dc, cartHouseDayCare = true }, {
    __index = save,
    __newindex = save,
  })
end

-- The ROM's Day-Care intros the engine's screen prints, swapped for hers.
HDC.INTRO_LABELS = { "_DayCareManIntroText", "_DayCareManIntroEggText",
  "_DayCareLadyIntroText", "_DayCareLadyIntroEggText" }
HDC.INTRO_KEY = "cart:housedaycare:intro"

-- text.lua for the engine's Day-Care screen: the world's, read through,
-- with the four intro labels pointing at HDC.TEXT.intro.  Nothing in the
-- world's table is changed, so Route 34's couple keep their own lines.
function HDC.text(base)
  if type(base) ~= "table" then return base end
  local labels = {}
  for _, label in ipairs(HDC.INTRO_LABELS) do labels[label] = HDC.INTRO_KEY end
  setmetatable(labels, { __index = base.labels })
  return setmetatable({ labels = labels, [HDC.INTRO_KEY] = HDC.TEXT.intro }, { __index = base })
end

-- The Pokemon left at home: { { side, mon } }, the man's place first.
function HDC.mons(save)
  local out = {}
  local dc = type(save) == "table" and save[HDC.KEY]
  if type(dc) ~= "table" then return out end
  for _, side in ipairs(HDC.SIDES) do
    local slot = type(dc[side]) == "table" and dc[side]
    if slot and type(slot.mon) == "table" and slot.mon.species then out[#out + 1] = { side = side, mon = slot.mon } end
  end
  return out
end

function HDC.hasEgg(save)
  local dc = type(save) == "table" and save[HDC.KEY]
  return type(dc) == "table" and dc.hasEgg == true or false
end

-- One step of the house's pair: the engine's DayCareStep on the stand-in.
function HDC.step(Breeding, data, save, rng)
  if not HDC.bought(save) then return false end
  return Breeding.dayCareStep(data, HDC.stand(save), rng)
end

-- The AGENDA's rows.
function HDC.agendaRows(save, data)
  if not HDC.bought(save) then return {} end
  local out = {}
  local Agenda = require(ROOT .. "ui.Agenda")
  for _, row in ipairs(Agenda.dayCare(data, save[HDC.KEY])) do
    out[#out + 1] = { icon = "house", title = "Home", detail = HDC.TEXT.agendaMon:format(row.name, row.grown or 0),
      map = House().TOWN }
  end
  if HDC.hasEgg(save) then
    out[#out + 1] = { icon = "egg", title = "Home", detail = HDC.TEXT.agendaEgg, map = House().TOWN }
  end
  return out
end

-- ------------------------------------------------------------ the person

function HDC.shown(save)
  return HDC.bought(save) and House().on(save) and true or false
end

function HDC.object(world, mapId)
  local game = world and world.game
  local save = game and game.save
  if mapId ~= House().DAYCARE or not HDC.shown(save) then return nil end
  local DailyObjects = require(ROOT .. "DailyObjects")
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local out = { DailyObjects.object({ x = HDC.CELL[1], y = HDC.CELL[2], sprite = HDC.SPRITE, movement = "STANDING_DOWN",
    scriptKey = HDC.SCRIPT, tag = HDC.TAG }, sprites) }
  local pokemon = data and data.pokemon or {}
  for i, side in ipairs(HDC.SIDES) do
    local dc = save[HDC.KEY]
    local slot = type(dc) == "table" and type(dc[side]) == "table" and dc[side]
    local mon = slot and type(slot.mon) == "table" and slot.mon
    local def = mon and mon.species and pokemon[mon.species]
    if def and def.index then
      local c = HDC.MON_CELLS[i]
      local o = DailyObjects.object({ x = c[1], y = c[2], sprite = "SPRITE_MON_ICON", movement = "POKEMON",
        scriptKey = HDC.MON_SCRIPT .. i, monIcon = { species = def.index, form = 0 }, tag = HDC.TAG })
      o.cartMon = { species = mon.species, form = mon.form, shiny = mon.shiny }
      o.cartWander = { HDC.WANDER[1], HDC.WANDER[2] }
      out[#out + 1] = o
    end
  end
  return out
end

-- The Pokemon in place `i` talked to: its cry, where it stays and, with
-- the other place taken, how the two get along (HDC.BOND).  `env`: save,
-- name(mon), cry(mon), bond(mon, other) -> the line or nil.  Answers
-- "staying" or "gone".
function HDC.monScene(vm, env, i)
  local side = HDC.SIDES[i]
  local dc = type(env.save) == "table" and env.save[HDC.KEY]
  local slot = side and type(dc) == "table" and type(dc[side]) == "table" and dc[side]
  local mon = slot and type(slot.mon) == "table" and slot.mon
  if not (mon and mon.species) then return "gone" end
  if env.cry then env.cry(mon) end
  vm:showRaw(HDC.TEXT.staying:format(env.name(mon)))
  local other = dc[HDC.SIDES[3 - i]]
  other = type(other) == "table" and type(other.mon) == "table" and other.mon.species and other.mon
  local line = other and env.bond and env.bond(mon, other)
  if line then vm:showRaw(line) end
  return "staying"
end

-- The menu's labels: each place's Pokemon or EMPTY, then CANCEL.
function HDC.labels(save, name)
  local dc = HDC.table(save) or {}
  local out = {}
  for _, side in ipairs(HDC.SIDES) do
    local slot = type(dc[side]) == "table" and dc[side]
    local mon = slot and slot.mon
    out[#out + 1] = (type(mon) == "table" and mon.species) and name(mon):upper() or HDC.TEXT.empty
  end
  out[#out + 1] = HDC.TEXT.cancel
  return out
end

-- The talk.  `env`: save, menu(text, labels) -> index, open(side) (the
-- engine's Day Care talk for that place, or "outside" for the egg), name(mon).
-- Answers "egg", "man", "lady" or "cancel".
function HDC.scene(vm, env)
  local save = env.save
  if HDC.hasEgg(save) then
    env.open("outside")
    return "egg"
  end
  vm:showRaw(HDC.TEXT.hello)
  local pick = env.menu(HDC.TEXT.which, HDC.labels(save, env.name)) or 0
  local side = HDC.SIDES[pick]
  if not side then
    vm:showRaw(HDC.TEXT.bye)
    return "cancel"
  end
  env.open(side)
  return side
end

-- How the two get along, in plain words (gpicart 2026-12-03: whether they
-- get along, so whether an egg can come), by Polished's four
-- answers (DayCare.lua: 0 no egg .. 3 the best odds), in place of the
-- ROM's yard lines ("It's friendly with <MON>." ...), which say it less
-- plainly.
HDC.BOND = {
  [0] = "The two ignore\neach other.\fThey won't have\nan Egg together.",
  [1] = "The two don't get\nalong very well.",
  [2] = "The two get along\nfine.",
  [3] = "The two get along\nvery well!",
}

-- The line for `mon` and `other`; nil when the answer is not one of the four.
function HDC.bondLine(data, mon, other)
  local ok, line = pcall(function()
    local Breeding = require("src.core.gen2.Breeding")
    local DayCare = require(ROOT .. "DayCare")
    local value = Breeding.compatibility(data, mon, other, { dayCare = true })
    local level = DayCare.fromEngine(value)
    return level and HDC.BOND[level]
  end)
  return ok and line or nil
end

HDC.state = {}

-- The wrap of Breeding.step: the house's pair right after Route 34's, on a
-- step that hatched nothing (the engine skips DayCareStep on a hatch).
function HDC.wrapStep(Breeding, Log)
  if Breeding.cartHouseDayCare then return end
  local step = Patch.original(Breeding, "step")
  Patch.wrap(Breeding, "step", function(d, save, rng)
    local r = step(d, save, rng)
    if r == nil and type(save) == "table" and not rawget(save, "cartHouseDayCare") then
      local ok, err = pcall(HDC.step, Breeding, d, save, rng)
      if not ok and Log then Log.say("house day care: step failed: %s", tostring(err)) end
    end
    return r
  end)
  Breeding.cartHouseDayCare = true
end

function HDC.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  HDC.wrapStep(require("src.core.gen2.Breeding"), Log)
  if data and data.gen2Scripts then
    data.gen2Scripts[HDC.SCRIPT] = { { op = "faceplayer" }, { op = "opentext" }, { op = HDC.OP },
      { op = "closetext" }, { op = "end" } }
    for i = 1, #HDC.SIDES do
      data.gen2Scripts[HDC.MON_SCRIPT .. i] = { { op = "faceplayer" }, { op = "opentext" }, { op = HDC.OP, mon = i },
        { op = "closetext" }, { op = "end" } }
    end
  end
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register(HDC.TAG, HDC.object)
  local People = require(ROOT .. "GoldenrodPeople")
  local penv = People.env(mod)
  if link and link.OWN then
    link.OWN[HDC.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      local world = g and g.world
      if not (vm and world and g.save) then return nil end
      local S = require("src.script.gen2.Specials")
      local function name(mon)
        local def = g.data.pokemon and g.data.pokemon[mon.species]
        return mon.nickname or (def and def.name) or tostring(mon.species)
      end
      if cmd and cmd.mon then
        HDC.state.last = HDC.monScene(vm, {
          save = g.save, name = name,
          bond = function(mon, other) return HDC.bondLine(g.data, mon, other) end,
          cry = function(mon)
            local def = g.data.pokemon and g.data.pokemon[mon.species]
            if def and def.index then
              link.call(next, ctx, "cry", { def.index }, { op = "cry", id = def.index, species = def.index, engineSpecies = true })
            end
          end,
        }, cmd.mon)
        return nil
      end
      HDC.state.last = HDC.scene(vm, {
        save = g.save, name = name,
        menu = function(text, labels)
          return S.block(vm, function(done) penv.menu(text, People.menuHeader(labels), done) end) or 0
        end,
        open = function(side)
          local stand = HDC.stand(g.save)
          S.block(vm, function(done)
            local finished = false
            local function finish(scriptVar)
              if finished then return end
              finished = true
              if g.stack then g.stack:pop() end
              done(scriptVar or 0)
            end
            local ok = world:pushScreen("Gen2DayCareMenu", {
              save = stand, side = side, text = HDC.text(world.text), onClose = finish,
            })
            if not ok then
              finished = true
              done(0)
            end
          end)
        end,
      })
      return nil
    end
  end
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function(save, d)
    return { you = HDC.agendaRows(save, d or (mod.game and mod.game.data)) }
  end
  if Log then Log.say("house day care: a second pair at home, %s", HDC.KEY) end
  return true
end

return HDC
