-- Phase 9, PR 3: the Rocket Hideout and Pryce, without the ROM.  Polished's
-- GiveBadgeScript (cart/runtime/ScriptLink.lua's `givebadge`): the badge's
-- number, its line, the jingle's id; and ShowBadgeIcon's icon in the text
-- box (cart/runtime/ui/ItemIcon.lua).  The real run is
-- cart/tests/drivers/hideout.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local ScriptLink = dofile("cart/runtime/ScriptLink.lua")
local ItemIcon = dofile("cart/runtime/ui/ItemIcon.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- `givebadge` carries the region in the high nybble: Johto $00-$07, Kanto
-- $10-$17; wCurBadge counts Kanto's from 8, and the engine flag from $21.
eq(ScriptLink.badgeIndex(0x06), 6, "the Glacier Badge is Johto's 6")
eq(ScriptLink.badgeIndex(0x10), 8, "the Boulder Badge is 8")
eq(ScriptLink.badgeIndex(0x17), 15, "Kanto's last is 15")
eq(ScriptLink.badgeFlag(0x06), 0x27, "ENGINE_GLACIERBADGE")
eq(ScriptLink.badgeFlag(0x10), 0x29, "ENGINE_BOULDERBADGE")

-- _ReceivedTheBadgeText with GetBadgeName's name in wStringBuffer4.
local romText = { _ReceivedTheBadgeText = "{PLAYER} received\nthe {STRBUF} Badge.{DONE}" }
local names = { "Zephyr", "Hive", "Plain", "Fog", "Mineral", "Storm", "Glacier", "Rising",
  "Boulder", "Cascade", "Thunder", "Rainbow", "Marsh", "Soul", "Volcano", "Earth" }
eq(ScriptLink.badgeLine(romText, names, 0x06), "{PLAYER} received\nthe Glacier Badge.", "Pryce's badge line")
eq(ScriptLink.badgeLine(romText, names, 0x11), "{PLAYER} received\nthe Cascade Badge.", "a Kanto badge's line")
eq(ScriptLink.badgeLine(romText, nil, 0x06), nil, "no names: no line")
eq(ScriptLink.badgeLine({}, names, 0x06), nil, "no text: no line")
eq(ScriptLink.badgeLine({ _ReceivedTheBadgeText = "the {STRBUF}%1" }, { "A%1" }, 0), "the A%1%1",
  "a name is put in as it is")

-- SFX_GET_BADGE by its label in audio.sfxOrder.
eq(ScriptLink.sfxIndex({ "Sfx_DexFanfare5079", "Sfx_Item", "Sfx_GetBadge" }, "Sfx_GetBadge"), 2, "the jingle's id")
eq(ScriptLink.sfxIndex({ "Sfx_Item" }, "Sfx_GetBadge"), nil, "no such effect")

-- ShowBadgeIcon: the badge's 16x16 square, at hlcoord 17,13, in its palette.
local W, B = { 255, 255, 255 }, { 0, 0, 0 }
local ui = { badgeColors = {} }
for i = 1, 16 do ui.badgeColors[i] = { W, { i, 0, 0 }, { 0, i, 0 }, B } end
local icon = ItemIcon.badge(ui, 0x06)
eq(icon.label, "BadgeGFX", "a Johto badge comes off BadgeGFX")
eq(icon.quad[2], 96, "the Glacier Badge is the seventh square")
eq(icon.quad[3] .. "x" .. icon.quad[4], "16x16", "two tiles by two")
eq(icon.tileX, 17, "at hlcoord 17")
eq(icon.colors[2][1], 7, "in the badge's own palette")
eq(icon.plain, true, "with its corners kept")
icon = ItemIcon.badge(ui, 0x12)
eq(icon.label, "BadgeGFX2", "a Kanto badge comes off BadgeGFX2")
eq(icon.quad[2], 32, "the Thunder Badge is Kanto's third square")
eq(icon.colors[2][1], 11, "in Kanto's palette")
eq(ItemIcon.badge({}, 0x06), nil, "no palettes: no icon")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
