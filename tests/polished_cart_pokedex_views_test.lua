-- The Pokedex's Area frame, search page and Unown Dex, redrawn
-- (docs/dev/pokedex-restyle-plan.md, PR 3): pokedex/AreaView.lua,
-- pokedex/SearchView.lua, ListView.unown, and the views ui/Pokedex.lua
-- builds for them.  Without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local AreaView = require("cart.runtime.ui.pokedex.AreaView")
local SearchView = require("cart.runtime.ui.pokedex.SearchView")
local ListView = require("cart.runtime.ui.pokedex.ListView")
local Pokedex = require("cart.runtime.ui.Pokedex")
local SmallFont = require("cart.runtime.ui.SmallFont")

local passed, total = 0, 0
local function check(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  check(a == b, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end
local function find(list, pred)
  local out = {}
  for _, d in ipairs(list) do if pred(d) then out[#out + 1] = d end end
  return out
end
local function small(list, text)
  return find(list, function(d) return d.small == text end)[1]
end

local function testArea()
  local view = { page = "area", number = 163, mini = "m.png", miniColors = {}, typeName = "Night", showA = true,
    showSel = true }
  local list = AreaView.list(view)
  check(find(list, function(d) return d.tile == "D_AREA" and d.open end)[1] ~= nil, "the bar, Area open")
  local pill = small(list, "Night")
  check(pill and pill.y > AreaView.FOOT_Y, "the list's pill in the footer")
  check(small(list, "A Next list") ~= nil, "A when the region has another list")
  local sel = small(list, "SEL Region")
  eq(sel and sel.x + SmallFont.width("SEL Region"), 156, "SEL Region right-aligned")
  check(small(list, "Area Unknown") == nil, "no label with nests")
  list = AreaView.list({ page = "area", number = 160, unknown = true, showSel = false })
  check(small(list, "Area Unknown") ~= nil, "Area Unknown over the map")
  check(small(list, "SEL Region") == nil and small(list, "A Next list") == nil, "no keys with nothing to show")
  list = AreaView.list({ page = "area", number = 1, typeName = "Surfing", showA = false })
  check(small(list, "Surfing") and small(list, "A Next list") == nil, "no A with one list")
end

local function testSearch()
  eq(SearchView.frame(nil), 0, "the Slowpoke stands")
  eq(SearchView.frame(3), 1, "three VBlanks a frame")
  eq(SearchView.frame(15), 0, "five frames, then again")
  local colours = { GRASS = { 120, 200, 80 } }
  local view = { cursor = 1, values = {
    { kind = "text", text = "Number" }, { kind = "type", key = "GRASS", text = "Grass" }, { kind = "any" },
    { kind = "text", text = "Monster" }, { kind = "any" }, { kind = "color", text = "Green", ink = { 1, 2, 3 } },
    { kind = "shape", path = "s.png", ink = { 1, 2, 3 } },
  } }
  local list = SearchView.list(view, colours)
  check(small(list, "Search") ~= nil, "the bar's pill")
  for _, label in ipairs(SearchView.LABELS.rows) do check(small(list, label) ~= nil, "the row " .. label) end
  check(find(list, function(d) return d.rect == colours.GRASS end)[1] ~= nil, "a type as its pill")
  eq(#find(list, function(d) return d.small == "Any" end), 2, "Any for the empty fields")
  check(find(list, function(d) return d.rect and d.rect[1] == 1 and d.w == 5 end)[1] ~= nil, "the colour's swatch")
  local shape = find(list, function(d) return d.call == "shape" end)[1]
  check(shape and shape.x == SearchView.VALUE_RIGHT - 16, "the shape at the right")
  local arrows = find(list, function(d) return d.glyph == SearchView.ARROW_L or d.glyph == SearchView.ARROW_R end)
  check(#arrows == 2 and arrows[1].y == SearchView.rowY(1) + 4, "the arrows on the picked row")
  check(small(list, "SEL Clear") ~= nil and small(list, "No results") == nil, "SEL Clear in the foot")
  eq(find(list, function(d) return d.call == "slowpoke" end)[1].frame, 0, "the Slowpoke")
  view.cursor, view.none, view.tick = 7, true, 4
  list = SearchView.list(view, colours)
  check(small(list, "No results") and small(list, "SEL Clear") == nil, "No results after an empty search")
  check(find(list, function(d) return d.rect == SearchView.COLOURS.picked and d.y == SearchView.BUTTON.y + 1 end)[1],
    "the button picked")
  eq(find(list, function(d) return d.call == "slowpoke" end)[1].frame, 1, "the Slowpoke reads")
  eq(#find(list, function(d) return d.glyph == SearchView.ARROW_L end), 0, "no arrows on the button")
end

local function testUnown()
  eq(ListView.unownGlyph(1), 0, "A is the font's first")
  eq(ListView.unownGlyph(27), 31, "! is the font's last")
  eq(ListView.unownGlyph(28), 30, "? before it")
  eq(ListView.unownLetter(28), "?", "form 28 is ?")
  local x, y = ListView.unownCell(28)
  check(x + ListView.UNOWN_W <= ListView.CARD_X and y + ListView.UNOWN_H <= ListView.H, "the grid fits")
  local list = ListView.unown({ caught = { [1] = true, [2] = true }, form = 2, word = "BEAR", charm = true,
    pic = { colors = {} } })
  check(small(list, "Unown") ~= nil and small(list, "2/28") ~= nil, "the bar's pill and count")
  eq(#find(list, function(d) return d.call == "unown" end), 2, "two letters caught")
  eq(#find(list, function(d) return d.rect == ListView.COLOURS.dot end), 26, "dots for the rest")
  local pic = find(list, function(d) return d.call == "pic" end)[1]
  check(pic and pic.species == "UNOWN" and pic.form == 2, "the letter's picture")
  check(small(list, "B") and small(list, "Bear"), "the letter and its word")
  check(small(list, "SEL Shiny") ~= nil, "SEL Shiny with the Charm")
  local bx = ListView.unownCell(2)
  check(find(list, function(d) return d.rect == ListView.COLOURS.outline and d.x == bx end)[1], "the cursor on B")
  list = ListView.unown({ caught = {}, form = 3 })
  check(find(list, function(d) return d.call == "question" end)[1] and small(list, "?????"),
    "C not caught: the question mark")
  check(small(list, "0/28") and small(list, "SEL Shiny") == nil, "none caught, no Charm")
end

local function testViews()
  local ctx = Pokedex.index({
    constants = { speciesOrder = { "UNOWN" }, types = { GRASS = 11 }, eggGroupOrder = { "U", "EGG_PLANT" },
      bodyColorOrder = { "BODY_COLOR_GREEN" }, shapeOrder = { "SHAPE_HEAD" } },
    dex = { newOrder = { "UNOWN" }, entries = {} },
    pokemon = { UNOWN = { name = "Unown", types = { "PSYCHIC" } } },
    ui = { strings = { types = { GRASS = "Grass" }, eggGroups = { EGG_PLANT = "Grass" },
      bodyColors = { BODY_COLOR_GREEN = "Green" }, unownWords = { "ANGER" } },
      pals = { bodyColors = { BODY_COLOR_GREEN = { 0, 200, 0 } } } },
  })
  local v = Pokedex.searchView(ctx, { searchFields = { 1, 12, 0, 1, 0, 1, 1 }, searchCursor = 2 })
  eq(v.values[1].text, "A to Z", "the order")
  check(v.values[2].kind == "type" and v.values[2].text == "Grass", "a type")
  eq(v.values[3].kind, "any", "an empty field")
  eq(v.values[4].text, "Grass", "an egg group")
  check(v.values[6].kind == "color" and v.values[6].ink[2] == 200, "the colour and its ink")
  check(v.values[7].path:match("head%.png$") and v.values[7].ink[2] == 200, "the shape in the colour's ink")
  local u = Pokedex.unownView(ctx, { unownCursor = 0, status = function(_, f) return f == 1 and "caught" end })
  check(u.caught[1] and not u.caught[2] and u.word == "ANGER" and u.form == 1, "the Unown view")
end

testArea()
testSearch()
testUnown()
testViews()

print(("%d/%d checks passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
