-- The story's people on the text box's name tab (docs/dev/text-box-plan.md,
-- "Story speakers"): the table of Polished's texts (cart/runtime/ui/
-- SpeakerNames.lua), the cart's own lines (Cap and Laser, the house's
-- visitors, the Orange leaders, the leaders' rematches), the VM's showText
-- arming the tab, and SpeakerTab.as for a line with no key.  With
-- POKEPORT_POLISHED_CACHE set, tools/speaker_table.lua runs again and must
-- give the committed table.  The real run is cart/tests/drivers/speakers.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local SpeakerTab = require("cart.runtime.ui.SpeakerTab")
local SpeakerNames = require("cart.runtime.ui.SpeakerNames")
local SmallFont = require("cart.runtime.ui.SmallFont")
local Table = require("tools.speaker_table")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then
    passed = passed + 1
  else
    print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
  end
end

-- ------------------------------------------------------------ the table

local count, wide = 0, {}
for key, name in pairs(SpeakerNames) do
  count = count + 1
  if not key:find("^%x%x:%x%x%x%x$") then wide[#wide + 1] = "key " .. key end
  local shown = name:gsub("{RIVAL}", "RRRRRRR")
  if SmallFont.width(shown) > SpeakerTab.MAX_WIDTH then wide[#wide + 1] = name end
end
eq(count > 200, true, "more than 200 story texts (" .. count .. ")")
eq(#wide, 0, "every key a ROM address, every name fits the tab (" .. table.concat(wide, ", ") .. ")")

-- The labels tools/speaker_table.lua leaves beside the keys.
local labels, byLabel = {}, {}
for line in io.lines("cart/runtime/ui/SpeakerNames.lua") do
  local key, label = line:match('^  %["(%S+)"%] = .-,  %-%- (%S+)$')
  if key then labels[key], byLabel[label] = label, SpeakerNames[key] end
end
local labelled = 0
for _ in pairs(labels) do labelled = labelled + 1 end
eq(labelled, count, "every text carries its label")
eq(byLabel["ElmCheckGotEggAgain#1"], "Elm", "Elm: let your Pokemon battle it (a text with no label of its own)")
eq(byLabel.CherrygroveRivalText_Seen, "???", "the rival before he has a name")
eq(byLabel.BurnedTowerRival_BeforeText, "{RIVAL}", "the rival at the Burned Tower")
eq(byLabel.RocketBaseExecutiveFHoldItText, "Ariana", "the Rocket base: Ariana, not Petrel")
eq(byLabel.ElmAfterTheftText2, nil, "the narration: the player hands the Egg")
eq(#Table.stale(labels), 0, "every exception of the tool is a text of this version")
local anyKey, anyName = next(SpeakerNames)
eq(SpeakerTab.byKey[anyKey], anyName, "the tab reads the table")

eq(Table.narration("{PLAYER} handed\nthe Egg."), true, "narration: the player")
eq(Table.narration("{STRBUF} looks\ncontent."), true, "narration: a Pokemon")
eq(Table.narration("“…Ahem, we are\nTeam Rocket!"), true, "a broadcast")
eq(Table.narration("???: Myuu!"), true, "a speaker of its own")
eq(Table.narration("{PLAYER}! Hi!"), false, "the player called by name")
eq(Table.narration("Hello there."), false, "a line")

-- ------------------------------------------------------------ the walk

local maps = {
  TOWN = {
    objects = {
      { index = 1, sprite = "SPRITE_LYRA", scriptKey = "talk" },
      { index = 2, sprite = "SPRITE_OFFICER", scriptKey = "cop" },
    },
    coordEvents = { { scriptKey = "scene" } },
  },
}
local scripts = {
  talk = { { op = "faceplayer" }, { op = "writetext", text = "a" }, { op = "scall", script = "more" } },
  more = { { op = "writetext", text = "b" }, { op = "winlosstext", text = "c" } },
  cop = { { op = "writetext", text = "d" } },
  scene = {
    { op = "writetext", text = "e" },
    { op = "applymovement", object = 1 }, { op = "writetext", text = "f" },
    { op = "applymovement", object = 2 }, { op = "writetext", text = "g" },
    { op = "applymovement", object = 0 }, { op = "writetext", text = "h" },
  },
}
local text = { a = "Hi!", b = "Bye!", c = "I lost!", d = "Halt!", e = "…", f = "Wait!",
  g = "Thief!", h = "Stop!" }
local rows = Table.rows(maps, scripts, text)
local got = {}
for _, r in ipairs(rows) do got[r[1]] = r[2] end
eq(got.a, "Lyra", "talking to Lyra: her line")
eq(got.b, "Lyra", "through a call")
eq(got.c, nil, "the battle's line")
eq(got.d, nil, "an officer is nobody")
eq(got.e, nil, "a scene: nobody has moved")
eq(got.f, "Lyra", "a scene: Lyra moved")
eq(got.g, nil, "a scene: the officer moved")
eq(got.h, nil, "the player moving changes nothing")

-- ------------------------------------------------------------ arming

SpeakerTab.register("cart:test:1", "Cap")
eq(SpeakerTab.byKey["cart:test:1"], "Cap", "a cart line registered")
SpeakerTab.register("cart:test:2", nil)
eq(SpeakerTab.byKey["cart:test:2"], nil, "no name, no row")

local seen
local function show(t) seen = SpeakerTab.armed; return t .. "!" end
SpeakerTab.armed = nil
eq(SpeakerTab.as("Laser", show, "x"), "x!", "as: the function's result")
eq(seen, "Laser", "as: armed while it runs")
eq(SpeakerTab.armed, nil, "as: disarmed after")
SpeakerTab.armed = "Youngster Joey"
SpeakerTab.as("Laser", show, "x")
eq(seen, "Youngster Joey", "as: an armed trainer wins")
SpeakerTab.armed = nil
SpeakerTab.as(nil, show, "x")
eq(seen, nil, "as: no name, no tab")

-- The VM's showText, on a stand-in VM.
local Vm = { showText = function(self, key) self.seenArmed = SpeakerTab.armed; return key end }
SpeakerTab.patchVm(Vm)
local vm = setmetatable({}, { __index = Vm })
SpeakerTab.armed = nil
vm:showText("cart:test:1")
eq(vm.seenArmed, "Cap", "showText arms the text's speaker")
eq(SpeakerTab.armed, nil, "and disarms after")
vm:showText("no:such:key")
eq(vm.seenArmed, nil, "an unknown text: no tab")
SpeakerTab.armed = "Leader Falkner"
vm:showText("cart:test:1")
eq(vm.seenArmed, "Leader Falkner", "something armed already wins")
SpeakerTab.armed = nil

-- ------------------------------------------------------------ the cart's own

local Rivals = require("cart.runtime.Rivals")
eq(Rivals.speaker("cap"), "Cap", "Cap")
eq(Rivals.speaker("laser:first"), "Laser", "Laser at the summit")
eq(Rivals.speaker("nobody"), nil, "no rival")
local Rematches = require("cart.runtime.LeaderRematches")
eq(Rematches.speaker("FALKNER"), "Falkner", "a leader's name")
eq(Rematches.speaker("LT_SURGE"), "Surge", "Surge, as Polished writes him")
local Visitors = require("cart.runtime.HouseVisitors")
for _, p in ipairs(Visitors.PEOPLE) do
  eq(type(p.tab), "string", p.key .. " has a tab")
end

-- ------------------------------------------------------------ the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/maps.lua")
if f then
  f:close()
  local gen = root .. "/data/generated/"
  local rebuilt = Table.rows(dofile(gen .. "maps.lua"), dofile(gen .. "scripts.lua"),
    dofile(gen .. "text.lua"), labels)
  local same, n = true, 0
  for _, r in ipairs(rebuilt) do
    n = n + 1
    if SpeakerNames[r[1]] ~= r[2] then same = false; print("differs: " .. r[1]) end
  end
  eq(same and n == count, true, "tools/speaker_table.lua gives the committed table")
  local texts = dofile(gen .. "text.lua")
  local prefixed = 0
  for key in pairs(SpeakerNames) do
    local _, names = SpeakerTab.parse(texts[key])
    if names[1] then prefixed = prefixed + 1 end
  end
  eq(prefixed, 0, "no row for a text that names its speaker")
else
  print("no POKEPORT_POLISHED_CACHE: the table not rebuilt")
end

print(("polished_cart_speakers_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
