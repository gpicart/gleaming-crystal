-- The house advisor (docs/dev/house-advisor-plan.md, gpicart 2026-12-07:
-- "next to the one who sells the house's upgrades, another who tells you
-- what each upgrade does; the options depend on what you have unlocked").
--
-- Not Polished's: the cart's.  She stands behind the estate agent's desk in
-- Goldenrod's Dept. Store 1F (HouseAgentDesk.lua), at (15, 4), one cell
-- north of the agent, and is talked to across the bar from (13, 4).  A
-- Lady as the agent is, in teal (OBJ palette 7) where the agent wears
-- purple.  She is there whenever the agent is (House.agentHere: EXTRAS,
-- and four badges or the house owned).
--
-- Her menu lists every upgrade whose milestone is reached (badges, the
-- Hall of Fame), bought or not, in HouseServices.ORDER; the three garden
-- pen levels are one row, GARDEN PEN.  A row she explains says what the
-- upgrade does, then whether it is already bought, open to buy at the
-- agent's, or waiting on the catalogue (BOUTIQUE, CANDY).  She never says
-- a price: the agent does (HouseServices.price).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseAdvisor"):gsub("HouseAdvisor$", "")

local Advisor = {}

Advisor.OP = "cart_house_advisor"
Advisor.SCRIPT = "cart:house:advisor"
-- Behind the desk, above the agent (House.AGENT at (15, 5)).  `palette`:
-- an object_event's palette override, 8 + the OBJ palette (7, teal).
Advisor.PERSON = { map = "GOLDENROD_DEPT_STORE_1F", x = 15, y = 4, sprite = "SPRITE_LADY",
  palette = 15, movement = "STANDING_LEFT" }

-- The three pen levels' one row.
Advisor.PEN = "pen"
Advisor.PEN_LEVELS = { "pen1", "pen2", "pen3" }
Advisor.PEN_LABEL = "GARDEN PEN"

-- A text of the plan's shape into the text box's: " / " a new line in the
-- same box, " // " a new box.  Two lines show at once: the second line of
-- each pair ends with a scroll (\v), the first with a new line (\n).
function Advisor.lines(text)
  local boxes = {}
  for box in (text .. " // "):gmatch("(.-) // ") do
    local out = {}
    local n = 0
    for line in (box .. " / "):gmatch("(.-) / ") do
      n = n + 1
      if n > 1 then out[#out + 1] = (n % 2 == 0) and "\n" or "\v" end
      out[#out + 1] = line
    end
    boxes[#boxes + 1] = table.concat(out)
  end
  return table.concat(boxes, "\f")
end

-- Her words, as the plan has them (18 glyphs a line).
Advisor.SOURCE = {
  hello = "Hi! I'm the house / advisor. Ask me / about any upgrade!",
  noHouse = "Buy the house / first! Then I'll / tell you all about / its upgrades.",
  menu = "Which one shall I / explain?",
  more = "Anything else?",
  bye = "Enjoy your home!",
  bought = "You already have / this one!",
  open = "My colleague can / set it up today!",
  needsShop = "It needs the / CATALOGUE first.",
}
-- What each row's upgrade does.
Advisor.ABOUT_SOURCE = {
  record = "A record player / for your room. // Pick the music / that plays in / your house.",
  dummy = "A practice dummy / in the basement. // "
    .. "Pick any Pokémon / you've seen and / hit it. It shows / the damage, and / nothing is spent.",
  daycare = "Your own Day-Care / in a second / basement. // It takes Pokémon / from your party / or your PC boxes.",
  garden = "Four more berry / plots in your / garden.",
  shop = "A clerk in the / basement. // He sells what the / Poké Marts sell. / His stock grows / with your badges.",
  tms = "A TM counter in / the basement. // It sells every TM. / Stronger moves / come with more / badges.",
  trainer = "A trainer in the / basement. // "
    .. "He does Hyper / Training, sets / effort, renames / Pokémon and brews / MINT TEA to change / their nature.",
  tutor = "The TUTOR MASTER / in the basement. // "
    .. "He teaches tutor / moves and Egg / moves for free. / More moves come / with more badges.",
  gardener = "A gardener in / your yard. // He waters your / plots and picks / the ripe berries / for you.",
  boutique = "New shelves for / your clerk: / evolution stones / and held items.",
  candy = "New shelves for / your clerk: EXP. / CANDY, and three / RARE CANDY a day.",
  pen = "A finer pen for / the wild Pokémon / that visit your / garden. // "
    .. "Each level makes / rare and shiny / visitors likelier.",
}

Advisor.TEXT, Advisor.ABOUT = {}, {}
for k, v in pairs(Advisor.SOURCE) do Advisor.TEXT[k] = Advisor.lines(v) end
for k, v in pairs(Advisor.ABOUT_SOURCE) do Advisor.ABOUT[k] = Advisor.lines(v) end

local function Services() return require(ROOT .. "HouseServices") end
local function House() return require(ROOT .. "House") end

-- Her rows for `save` at `progress` ({ badges, hof }): { key, label,
-- state } in HouseServices.ORDER, `state` "bought", "open" or "needs"
-- (BOUTIQUE and CANDY before the catalogue).  The pen's three levels are
-- one row (key "pen"), bought once the third is.
function Advisor.rows(save, progress)
  local S = Services()
  local out = {}
  for _, key in ipairs(S.ORDER) do
    if key == Advisor.PEN_LEVELS[1] then
      local all = true
      for _, level in ipairs(Advisor.PEN_LEVELS) do
        if not S.has(save, level) then all = false end
      end
      if S.qualifies(key, progress) then
        out[#out + 1] = { key = Advisor.PEN, label = Advisor.PEN_LABEL, state = all and "bought" or "open" }
      end
    elseif not (key == Advisor.PEN_LEVELS[2] or key == Advisor.PEN_LEVELS[3]) and S.qualifies(key, progress) then
      local u = S.UPGRADES[key]
      local state = "open"
      if S.has(save, key) then state = "bought"
      elseif u.needs and not S.has(save, u.needs) then state = "needs" end
      out[#out + 1] = { key = key, label = u.label, state = state }
    end
  end
  return out
end

-- The line after a row's explanation.
function Advisor.stateLine(row)
  local T = Advisor.TEXT
  if row.state == "bought" then return T.bought end
  if row.state == "needs" then return T.needsShop end
  return T.open
end

-- The talk.  `env`: save, owned(), progress(), menu(text, labels) -> index
-- (0 on B).  Answers what happened: "nohouse", or "bye" with the rows
-- explained, in order, as a second answer.
function Advisor.talk(vm, env)
  local T = Advisor.TEXT
  vm:showRaw(T.hello)
  if not env.owned() then
    vm:showRaw(T.noHouse)
    return "nohouse", {}
  end
  local rows = Advisor.rows(env.save, env.progress())
  local labels = {}
  for i, row in ipairs(rows) do labels[i] = row.label end
  labels[#labels + 1] = "CANCEL"
  local seen = {}
  local prompt = T.menu
  while true do
    local row = rows[env.menu(prompt, labels) or 0]
    if not row then break end
    vm:showRaw(Advisor.ABOUT[row.key])
    vm:showRaw(Advisor.stateLine(row))
    seen[#seen + 1] = row.key
    prompt = T.more
  end
  vm:showRaw(T.bye)
  return "bye", seen
end

-- ------------------------------------------------------------ the person

function Advisor.provider(world, mapId)
  if mapId ~= Advisor.PERSON.map then return nil end
  local game = world and world.game
  local save = game and game.save
  if not House().agentHere(save) then return nil end
  local DailyObjects = require(ROOT .. "DailyObjects")
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local p = Advisor.PERSON
  return DailyObjects.object({ x = p.x, y = p.y, sprite = p.sprite, movement = p.movement,
    palette = p.palette, scriptKey = Advisor.SCRIPT, tag = "houseadvisor" }, sprites)
end

Advisor.state = {}

function Advisor.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  if data and data.gen2Scripts then
    data.gen2Scripts[Advisor.SCRIPT] = {
      { op = "faceplayer" }, { op = "opentext" },
      { op = Advisor.OP },
      { op = "closetext" }, { op = "end" },
    }
  end
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register("houseadvisor", Advisor.provider)
  local People = require(ROOT .. "GoldenrodPeople")
  local penv = People.env(mod)
  if link and link.OWN then
    link.OWN[Advisor.OP] = function(_next, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save) then return nil end
      local S = Services()
      local what, seen = Advisor.talk(vm, {
        save = g.save,
        owned = function() return House().owned(g.save) end,
        progress = function() return S.progress(g.save) end,
        menu = function(text, labels) return S.menu(vm, g, penv, text, labels) end,
      })
      Advisor.state.last, Advisor.state.seen = what, seen
      return nil
    end
  end
  if Log then Log.say("house advisor: beside the estate agent in Goldenrod's Dept. Store") end
  return true
end

return Advisor
