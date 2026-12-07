-- The speaker's name tab (cart/runtime/ui/SpeakerTab.lua,
-- docs/dev/text-box-plan.md, PR 2) without the ROM: the prefix parser,
-- the paragraphs, the trainers' names, the tab's and the highlight's
-- rectangles.  With POKEPORT_POLISHED_CACHE set, the parser sweeps every
-- text of the cache: the names it finds, none wider than the tab holds, and
-- none of the deny list.  The real run is cart/tests/drivers/textbox.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local SpeakerTab = require("cart.runtime.ui.SpeakerTab")
local SmallFont = require("cart.runtime.ui.SmallFont")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then
    passed = passed + 1
  else
    print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
  end
end

local function name(text) return (SpeakerTab.split(text)) end
eq(name("Lyra: Wow, you're\ngetting good!"), "Lyra", "a name")
eq(select(2, SpeakerTab.split("Lyra: Wow, you're\ngetting good!")), "Wow, you're\ngetting good!", "the text without it")
eq(name("Prof.Oak: Hello!"), "Prof.Oak", "Prof.Oak")
eq(name("Amy & Mimi: Hi!"), "Amy & Mimi", "two names")
eq(name("Farfetch'd: Kwaa!"), "Farfetch'd", "an apostrophe")
eq(name("{PLAYER}: Hi! Do"), "{PLAYER}", "the player's token")
eq(name("{RIVAL}: …"), "{RIVAL}", "the rival's token")
eq(name("Director: {PLAYER},\nthank you!"), "Director", "a token after the colon")
eq(name("Monday: Falkner,\nJanine, ???"), nil, "a weekday is not a person")
eq(name("Question 6:\nThink wisely!"), nil, "no space after the colon, and a digit")
eq(name("1F: Service"), nil, "a floor")
eq(name("Streak: {NUM} wins"), nil, "a record")
eq(name("Wins: 2"), nil, "a number after the colon")
eq(name("Best floor: 10"), nil, "a lowercase word")
eq(name("onica: Glad to"), nil, "no capital")
eq(name("???: Myuu!"), nil, "no letters")
eq(name("It's 10:30 now."), nil, "a colon inside the line")
eq(name("Hey!\nLyra: no"), nil, "a name on the second line")
eq(name("A very long name indeed: x"), nil, "longer than 16")

local text, names = SpeakerTab.parse("{PLAYER}: Hi! Do\nyou like it?\f{PLAYER}: Uh, no.\fYou're strange!{DONE}")
eq(text, "Hi! Do\nyou like it?\fUh, no.\fYou're strange!{DONE}", "every paragraph's name taken off")
eq(#names, 3, "three paragraphs")
eq(names[1] == "{PLAYER}" and names[2] == "{PLAYER}" and names[3] == false, true, "the third has no name")
text, names = SpeakerTab.parse("Hello there.")
eq(text, "Hello there.", "no name: the text as is")
eq(names[1], false, "no name")

eq(SpeakerTab.trainerName("Youngster", "Joey"), "Youngster Joey", "class and name")
eq(SpeakerTab.trainerName("<PK><MN> Trainer", "Red"), "PKMN Trainer Red", "the class's text codes")
eq(SpeakerTab.trainerName("Rival", "?"), "Rival", "no name")
eq(SpeakerTab.trainerName(nil, nil), nil, "nothing")

local x, y, w, h = SpeakerTab.rect(0, 12, SmallFont.width("Lyra"))
local right = 7 + SmallFont.width("Lyra") + 9
eq(("%d,%d,%d,%d"):format(x, y, x + w - 1, y + h - 1), ("7,91,%d,102"):format(right), "the tab of the mock-up")
x, y, w, h = SpeakerTab.highlightRect(14, 7, 6, 1)
eq(("%d,%d,%d,%d"):format(x, y, x + w - 1, y + h - 1), "117,62,152,73", "the YES row's highlight")

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/text.lua")
if f then
  f:close()
  local texts = dofile(root .. "/data/generated/text.lua")
  local found, count, wide, changes = {}, 0, {}, 0
  local function walk(v)
    if type(v) == "string" then
      local _, list = SpeakerTab.parse(v)
      local first
      for i, n in ipairs(list) do
        if n then
          count = count + 1
          found[n] = (found[n] or 0) + 1
          if SmallFont.width(n) > SpeakerTab.MAX_WIDTH then wide[#wide + 1] = n end
          if i > 1 and n ~= first then changes = changes + 1 end
        end
        if i == 1 then first = n end
      end
    elseif type(v) == "table" then
      for _, x2 in pairs(v) do walk(x2) end
    end
  end
  walk(texts)
  local list = {}
  for n in pairs(found) do list[#list + 1] = n end
  table.sort(list)
  print(("%d names in %d paragraphs, %d speaker changes: %s"):format(#list, count, changes, table.concat(list, ", ")))
  eq(#wide, 0, "no name wider than the tab (" .. table.concat(wide, ", ") .. ")")
  eq(found.Lyra ~= nil and found.Elm ~= nil and found["Prof.Oak"] ~= nil, true, "Lyra, Elm and Prof.Oak found")
  for denied in pairs(SpeakerTab.DENY) do eq(found[denied], nil, denied .. " is not taken for a person") end
  eq(#list > 150, true, "more than 150 names")
else
  print("no POKEPORT_POLISHED_CACHE: the sweep over the ROM's texts skipped")
end

print(("polished_cart_speakertab_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
