-- "Lv" in the lines the text boxes print.
--
-- Polished's dialogue writes a level with its <LV> glyph ($d6), for example
-- the badge lines "Pokémon up to <LV>30 will obey you".  In Polished's font
-- sheet that glyph is the bold ":L" the battle HUD uses, which reads as a
-- stray colon in a sentence.  GleamingUI spells a level "Lv" everywhere else
-- (the battle cards, the party, the summary), so the text boxes do too.
--
-- The swap sits on TextBox.substitute: every dialogue box, the battle's
-- messages and the end-of-battle lines go through it, and the battle HUD
-- (ui/Hud.lua), which keeps the glyph on purpose, does not.
local Patch = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Patch")

local LevelText = {}

LevelText.GLYPH = "<LV>"
LevelText.WORD = "Lv"

-- The line with each <LV> spelled out.  Anything but a string passes through.
function LevelText.spell(text)
  if type(text) ~= "string" or not text:find(LevelText.GLYPH, 1, true) then return text end
  return (text:gsub("<LV>", LevelText.WORD))
end

function LevelText.patch(TextBox)
  local substitute = Patch.original(TextBox, "substitute")
  Patch.wrap(TextBox, "substitute", function(game, text, ...)
    return LevelText.spell(substitute(game, LevelText.spell(text), ...))
  end)
end

function LevelText.apply(_mod, Log)
  LevelText.patch(require("src.render.TextBox"))
  if Log then Log.say("level text: <LV> reads Lv in the text boxes") end
end

return LevelText
