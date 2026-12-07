-- The Pokegear's clock card as the gear's home (cart/runtime/ui/GearHome.lua,
-- docs/dev/pokegear-clock-plan.md) without the ROM: the periods'
-- edges, the countdowns, the body in the sky, the 12 and 24-hour texts,
-- the dock (pokegear-app-plan.md).  The real run is cart/tests/drivers/pokegear.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local GearHome = require("cart.runtime.ui.GearHome")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then
    passed = passed + 1
  else
    print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
  end
end

-- The periods at every edge, and the hour the next starts.
local edges = {
  { 4, "NITE", 5 }, { 5, "MORN", 9 }, { 8, "MORN", 9 }, { 9, "DAY", 17 }, { 16, "DAY", 17 },
  { 17, "EVE", 21 }, { 20, "EVE", 21 }, { 21, "NITE", 5 }, { 23, "NITE", 5 }, { 0, "NITE", 5 },
}
for _, e in ipairs(edges) do
  local p, nxt = GearHome.period(e[1])
  eq(p .. " " .. nxt, e[2] .. " " .. e[3], ("the period at %d"):format(e[1]))
end

local function view(h, m, counts)
  return GearHome.view({ hour = h, minute = m, weekdayName = "Tuesday" }, counts)
end

-- The countdowns.
eq(view(10, 0).next.text, "Evening in 7h 00m", "10:00: evening in 7h")
eq(view(10, 0).newDay, "14h 00m", "and the new day in 14h")
eq(view(4, 59).next.text, "Morning in 0h 01m", "4:59: morning in a minute")
eq(view(8, 59).next.text, "Day in 0h 01m", "8:59: day in a minute")
eq(view(16, 59).next.text, "Evening in 0h 01m", "16:59")
eq(view(20, 59).next.text, "Night in 0h 01m", "20:59")
eq(view(22, 30).next.text, "Morning in 6h 30m", "a night before midnight counts to 5:00")
eq(view(1, 15).next.text, "Morning in 3h 45m", "and after it too")
eq(view(22, 30).newDay, "1h 30m", "22:30: a new day in 1h 30m")
eq(view(0, 0).newDay, "24h 00m", "0:00: the new day is 24h away")
eq(view(23, 59).newDay, "0h 01m", "23:59: a minute")
eq(view(5, 0).next.text, "Day in 4h 00m", "5:00 is morning: the day in 4h")

-- The body and its x on the bar (6 px an hour from x 8).
local function body(h, m)
  local v = view(h, m)
  return v.body .. " " .. v.x
end
eq(body(0, 0), "moon 8", "midnight: the moon at the bar's start")
eq(body(4, 59), "moon 38", "4:59: still the moon")
eq(body(5, 0), "sun 38", "5:00: the sun rises")
eq(body(10, 0), "sun 68", "10:00")
eq(body(13, 0), "sun 86", "13:00: the sun at its top")
eq(body(20, 59), "sun 134", "20:59: the sun's last minute")
eq(body(21, 0), "moon 134", "21:00: the moon")
eq(body(23, 59), "moon 152", "23:59: at the bar's end")
for h = 0, 23 do
  local v = view(h, 0)
  local ok = v.y >= GearHome.SKY_TOP + 5 and v.y <= GearHome.SKY_BOTTOM - 7
  eq(ok, true, ("the body inside the sky at %d:00 (y %d)"):format(h, v.y))
end
eq(view(13, 0).y < view(6, 0).y, true, "the sun is higher at noon than at dawn")
eq(view(1, 0).y < view(22, 0).y, true, "the moon higher at 1:00 than at 22:00")

-- The 24-hour texts.
local v = view(10, 0)
eq(v.time, "10:00", "10:00")
eq(view(0, 5).time, "0:05", "midnight is 0")
v = view(22, 30)
eq(v.time, "22:30", "22:30, no AM or PM")
eq(v.half, nil, "no AM/PM label")
eq(v.periodName, "Night", "the period's name")
local ticks = {}
for _, t in ipairs(view(10, 0).ticks) do ticks[#ticks + 1] = t.text .. "@" .. t.x end
eq(table.concat(ticks, ","), "5@38,9@62,17@110,21@134", "the bar's hours, 24-hour")
local spans = {}
for _, s in ipairs(view(10, 0).bar) do spans[#spans + 1] = s.from .. "-" .. s.to .. s.period end
eq(table.concat(spans, ","), "0-5NITE,5-9MORN,9-17DAY,17-21EVE,21-24NITE", "the bar's spans")

-- The dock (docs/dev/pokegear-app-plan.md): four places, a hole for a
-- card not owned, bubbles on the phone and the AGENDA only.
local ALL = { clock = true, map = true, phone = true, radio = true, agenda = true }
local function dockOf(home)
  local out = {}
  for _, d in ipairs(home.dock) do
    out[#out + 1] = d.slot .. d.card .. (d.bubble and ("(" .. d.bubble .. ")") or "") .. (d.on and "*" or "")
  end
  return table.concat(out, " ")
end
v = GearHome.view({ hour = 10, minute = 0, weekdayName = "Tuesday" }, { calls = 3, todo = 6 },
  { owned = ALL, cursor = "phone" })
eq(dockOf(v), "1map 2phone(3)* 3radio 4agenda(6)", "every card: four buttons, two bubbles, the cursor")
eq(v.dock[1].x .. "," .. v.dock[1].y, "16,116", "the first button's place")
eq(v.dock[4].x + GearHome.DOCK_SIZE <= GearHome.X0 + GearHome.W, true, "the last button inside the box")
eq(v.counts.today, nil, "no today count")
v = GearHome.view({ hour = 10, minute = 0 }, { calls = 0, todo = 1 },
  { owned = { clock = true, map = true, radio = true, agenda = true }, cursor = "map" })
eq(dockOf(v), "1map* 3radio 4agenda(1)", "no phone: a hole in the second place")
v = GearHome.view({ hour = 10, minute = 0 }, { todo = 0 },
  { owned = { clock = true, agenda = true }, cursor = "agenda" })
eq(dockOf(v), "4agenda*", "only the AGENDA: one button, no bubble at 0")
eq(#view(10, 0).dock, 0, "no dock without the owned cards")

-- The bubbles.
eq(GearHome.bubbleText(0), nil, "0: no bubble")
eq(GearHome.bubbleText(nil), nil, "nil: no bubble")
eq(GearHome.bubbleText(1), "1", "1")
eq(GearHome.bubbleText(99), "99", "99")
eq(GearHome.bubbleText(100), "99", "100 says 99")

-- The cursor: no wrap, the hole skipped, the start.
local noPhone = { map = true, radio = true, agenda = true }
eq(GearHome.dockMove(ALL, "map", -1), "map", "left on the map stays")
eq(GearHome.dockMove(ALL, "agenda", 1), "agenda", "right on the AGENDA stays")
eq(GearHome.dockMove(ALL, "map", 1), "phone", "right from the map: the phone")
eq(GearHome.dockMove(noPhone, "map", 1), "radio", "no phone: right from the map skips the hole")
eq(GearHome.dockMove(noPhone, "radio", -1), "map", "and back")
eq(GearHome.dockMove(noPhone, "phone", 1), "map", "a cursor on a card not owned: the first owned")
eq(GearHome.dockStart(ALL), "map", "on the map")
eq(GearHome.dockStart(noPhone), "map", "the map without the phone")
eq(GearHome.dockStart({ radio = true, agenda = true }), "radio", "no map: the first owned")
eq(GearHome.dockStart({ agenda = true }), "agenda", "only the AGENDA")

-- The log line.
eq(GearHome.line(GearHome.view({ hour = 10, minute = 0, weekdayName = "Tuesday" }, { calls = 3, todo = 6 },
  { owned = ALL, cursor = "phone" })),
  "Tuesday 10:00 Day, Evening in 7h 00m, new day in 14h 00m, calls 3, to do 6, dock phone", "the line")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
