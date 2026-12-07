-- TEXT SPEED's fourth value, INSTANT (docs/dev/text-box-plan.md, PR 3).
--
-- The engine's row cycles FAST, MID and SLOW (1, 3 and 5 frames a letter).
-- INSTANT, listed first, puts each page up whole: the dialogue box types
-- with its own `noLetterDelay` (the Hall of Fame's), and the boxes that type
-- through src/ui/gen2/Typer.lua (the battle's messages, the marts, the
-- Day-Care, the start menu's and other menus' lines) get a delay of 0.  A
-- page still waits for A.
local Patch = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")

local TextSpeed = {}

TextSpeed.INSTANT = "INSTANT"
TextSpeed.LABEL = "Instant"
TextSpeed.state = { game = nil }

function TextSpeed.isInstant(options)
  return type(options) == "table" and options.textSpeed == TextSpeed.INSTANT
end

-- The engine's row with INSTANT first; the rest as they were.
function TextSpeed.row(row)
  if type(row.values) ~= "table" then return row end
  for _, v in ipairs(row.values) do
    if v == TextSpeed.INSTANT then return row end
  end
  local values = { TextSpeed.INSTANT }
  for _, v in ipairs(row.values) do values[#values + 1] = v end
  row.values = values
  if type(row.display) == "table" then row.display[TextSpeed.INSTANT] = TextSpeed.LABEL end
  return row
end

local function options()
  local game = TextSpeed.state.game
  return game and (game.options or (game.save and game.save.options)) or nil
end

function TextSpeed.patch(TextBox, Typer)
  local new = Patch.original(TextBox, "new")
  Patch.wrap(TextBox, "new", function(...)
    local box = new(...)
    if type(box) == "table" and TextSpeed.isInstant(options()) then box.noLetterDelay = true end
    return box
  end)
  local delay = Patch.original(Typer, "delay")
  Patch.wrap(Typer, "delay", function(self, ...)
    if TextSpeed.isInstant(options()) and not self.speed then return 0 end
    return delay(self, ...)
  end)
end

function TextSpeed.apply(mod, Log)
  TextSpeed.state.game = mod.game
  mod.events:on("game.ready", function() TextSpeed.state.game = mod.game end)
  TextSpeed.patch(require("src.render.TextBox"), require("src.ui.gen2.Typer"))
  mod.hooks:wrap("ui.options.rows", function(nextFn, game, rows)
    rows = nextFn(game, rows) or rows
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
      if type(row) == "table" and row.key == "textSpeed" then TextSpeed.row(row) end
    end
    return rows
  end, HookOrder.of("ui.options.rows", "TextSpeed"))
  if Log then Log.say("text speed: INSTANT first on TEXT SPEED") end
end

return TextSpeed
