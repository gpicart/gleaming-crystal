-- "Lv" in the text boxes (cart/runtime/LevelText.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/leveltext.lua
--
-- Bugsy's and Falkner's badge lines from the ROM's own text, which write the
-- level with Polished's <LV> glyph (a bold ":L" in the font): each box reads
-- "Lv" and the digits, on the line the ROM put them, with nothing wrapped.
-- Shots: leveltext-bugsy.png, leveltext-falkner.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local TextBox = require("src.render.TextBox")

local LINES = {
  { key = L.PLACE["AzaleaGymBugsyScript#1"], shot = "bugsy", want = "Pokémon up to Lv30" },
  { key = L.PLACE.FalknerZephyrBadgeText, shot = "falkner", want = "up to Lv20." },
}

return function(game)
  L.open("leveltext")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  -- The map scripts' text, keyed by address (World's gen2Text dataset).
  local texts = (game.world and game.world.text) or (game.data and game.data.gen2Text) or {}
  for _, line in ipairs(LINES) do
    local text = texts[line.key]
    L.check(type(text) == "string" and text:find("<LV>", 1, true) ~= nil,
      "%s: the ROM's line writes <LV> (%s)", line.key, tostring(text))
    local done = false
    local box = TextBox.new(game, text, function() done = true end)
    game.stack:push(box)
    local page, row
    for p, lines in ipairs(box.pages) do
      for r, l in ipairs(lines) do
        L.check(not tostring(l):find("<LV>", 1, true), "%s: no <LV> left (%s)", line.key, tostring(l))
        if l == line.want then page, row = p, r end
      end
    end
    L.check(page ~= nil, "%s: a line reads %q", line.key, line.want)
    for _ = 1, 200 do
      if box.pageIndex == page and (box.lineIndex or 0) >= row and box.waiting then break end
      if box.waiting then L.U.tap(game, "a") end
      L.U.wait(4)
    end
    L.U.wait(4)
    L.U.still(game, ("%s/leveltext-%s.png"):format(L.out, line.shot))
    L.say("%s: %q on page %d, line %d", line.key, line.want, page, row)
    for _ = 1, 40 do
      if done then break end
      L.U.tap(game, "a"); L.U.wait(4)
    end
    if game.stack:top() == box then game.stack:pop() end
    L.U.wait(5)
  end
  L.pass("the badge lines read Lv, not Polished's :L glyph")
end
