-- The Orange badges' art.  Not in Polished Crystal 3.2.3: gpicart's design
-- (his earlier port's Orange Islands plan; docs/dev/phase15-plan.md,
-- point 5).  The trainer card's Badges card (ui/TrainerCardScreen.lua,
-- docs/dev/trainer-card-plan.md) draws them on Orange's row; until that
-- plan they were a page of their own on the engine's card.
local OrangeCard = {}

-- Each badge: 16 rows of 16, "." clear, then the colour index (1 light,
-- 2 mid, 3 dark) into the badge's three colours.
OrangeCard.ART = {
  rudy = { -- the Spike Shell: a cone shell, spikes on its whorls
    ".......3........",
    "......323.......",
    ".....32123......",
    "....3211123.....",
    "...3.32123.3....",
    "....3211123.....",
    "..3.3211123.3...",
    "...321111123....",
    "..3.32111123.3..",
    "...32111111123..",
    "..3211111111123.",
    "..3221111111223.",
    "...322222222233.",
    "....3332223333..",
    "......33333.....",
    "................",
  },
  luana = { -- the Jade Star
    ".......3........",
    "......323.......",
    "......323.......",
    "......323.......",
    ".....31223......",
    ".3333312233333..",
    "311111122222223.",
    ".3111112222223..",
    "..31111222223...",
    "...311122223....",
    "...311122223....",
    "...311122223....",
    "...311333223....",
    "..3133...3323...",
    "...3.......3....",
    "................",
  },
  danny = { -- the Sea Ruby: a cut gem
    "................",
    "....3333333.....",
    "...312111223....",
    "..31121112223...",
    ".3111211122223..",
    "3333333333333333",
    "3111111111122223",
    ".31111111122223.",
    "..311111122223..",
    "...3111112223...",
    "....31111223....",
    ".....311223.....",
    "......3123......",
    ".......33.......",
    "................",
    "................",
  },
  cissy = { -- the Coral-Eye: a coral ring around an eye
    ".....33233......",
    "....3222223.....",
    "...322222223....",
    "..32233333223...",
    ".3223333333223..",
    "322331111133223.",
    "322111333111223.",
    "2221113331112223",
    "322111333111223.",
    "322331111133223.",
    ".3223333333223..",
    "..32233333223...",
    "...322222223....",
    "....3222223.....",
    ".....33233......",
    ".......3........",
  },
}

-- Light, mid, dark, as RGB 0-255.
OrangeCard.COLORS = {
  rudy = { { 248, 216, 168 }, { 232, 128, 64 }, { 96, 40, 16 } },
  luana = { { 176, 240, 176 }, { 48, 168, 96 }, { 16, 64, 32 } },
  danny = { { 255, 168, 176 }, { 216, 32, 56 }, { 88, 0, 16 } },
  cissy = { { 255, 200, 184 }, { 240, 104, 96 }, { 40, 40, 96 } },
}

-- Where each leader's face is in his 56x56 picture (32x24 from there).
OrangeCard.FACE_W, OrangeCard.FACE_H = 32, 24

-- Checks the art: 16 rows of 16, only known glyphs.  Returns the errors.
function OrangeCard.artErrors(art)
  local errors = {}
  if #art ~= 16 then errors[#errors + 1] = ("%d rows"):format(#art) end
  for i, row in ipairs(art) do
    if #row ~= 16 then errors[#errors + 1] = ("row %d: %d wide"):format(i, #row) end
    if row:find("[^%.123]") then errors[#errors + 1] = ("row %d: a stray glyph"):format(i) end
  end
  return errors
end

local function drawArt(G, art, colors, px, py)
  for y, row in ipairs(art) do
    for x = 1, #row do
      local c = tonumber(row:sub(x, x))
      if c then
        local rgb = colors[c]
        G.setColor(rgb[1] / 255, rgb[2] / 255, rgb[3] / 255, 1)
        G.rectangle("fill", px + x - 1, py + y - 1, 1, 1)
      end
    end
  end
  G.setColor(1, 1, 1, 1)
end
OrangeCard.drawArt = drawArt

return OrangeCard
