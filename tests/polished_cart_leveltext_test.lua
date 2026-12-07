-- "Lv" in the text boxes (cart/runtime/LevelText.lua) without the ROM: the
-- swap itself, the four badge lines Polished writes with <LV>, and the
-- patch on the engine's own TextBox.substitute.  With
-- POKEPORT_POLISHED_CACHE set, every text of the cache is swept: none keeps
-- the glyph, and no line grows past the box.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local LevelText = require("cart.runtime.LevelText")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then
    passed = passed + 1
  else
    print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
  end
end

eq(LevelText.spell("Pokémon up to <LV>30"), "Pokémon up to Lv30", "a level")
eq(LevelText.spell("<LV>5 and <LV>100"), "Lv5 and Lv100", "every <LV> in the line")
eq(LevelText.spell("No level here.{DONE}"), "No level here.{DONE}", "a line without it")
eq(LevelText.spell(nil), nil, "nil passes")
eq(LevelText.spell(7), 7, "a number passes")

-- Four stand-ins shaped as the badge lines are (a level at a line's end,
-- or mid-line), the way the box will print them: no line wider than the
-- box's 18 columns.  The real lines are checked below, with a cache.
local BADGES = {
  ["1d:75d9"] = "A stand-in badge\nline: traded\fones obey you\vup to <LV>20.{DONE}",
  ["1c:6279"] = "Another stand-in.\fWith it,\nPokémon up to <LV>30\fobey you.{DONE}",
  ["0b:6a8b"] = "A third one: up\fto <LV>50 they\nobey.{DONE}",
  ["27:6323"] = "The last: up to\f<LV>70, all of\nthem obey.{DONE}",
}
local function widest(text)
  local w = 0
  for line in (text:gsub("{%u+}", "") .. "\n"):gmatch("([^\n\f\v]*)[\n\f\v]") do
    local _, n = line:gsub("[^\128-\191]", "")
    if n > w then w = n end
  end
  return w
end
for key, text in pairs(BADGES) do
  local out = LevelText.spell(text)
  eq(out:find("<LV>", 1, true), nil, key .. ": no <LV> left")
  eq(out:find("Lv%d") ~= nil, true, key .. ": Lv and the digits")
  eq(widest(out) <= 18, true, key .. ": every line fits the box")
end
eq(LevelText.spell(BADGES["1c:6279"]):match("[^\n\f]*Lv30"), "Pokémon up to Lv30", "Bugsy's line")

-- On the engine's TextBox: the swap runs on the text and on what the
-- tokens expand to (a {STRBUF} holding a level).
local TextBox = require("src.render.TextBox")
LevelText.patch(TextBox)
local game = { data = { tokens = { STRBUF = function() return "<LV>12" end } } }
eq(TextBox.substitute(game, "up to <LV>20."), "up to Lv20.", "the engine's substitute")
eq(TextBox.substitute(game, "It's {STRBUF}!"), "It's Lv12!", "a token that expands to <LV>")

-- The whole cache, when it is there.
local cache = os.getenv("POKEPORT_POLISHED_CACHE")
if cache and cache ~= "" then
  local ok, texts = pcall(dofile, cache .. "/data/generated/text.lua")
  if ok and type(texts) == "table" then
    local found, wide = 0, {}
    for key, text in pairs(texts) do
      if type(text) == "string" and text:find("<LV>", 1, true) then
        found = found + 1
        if widest(LevelText.spell(text)) > 18 then wide[#wide + 1] = key end
      end
    end
    eq(found >= 4, true, "the cache's lines with <LV> (" .. found .. ")")
    eq(table.concat(wide, " "), "", "no swapped line is wider than the box")
  end
end

print(("polished_cart_leveltext_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
