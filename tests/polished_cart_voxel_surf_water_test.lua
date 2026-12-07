-- Surf's water body in 3D (cart/runtime/compat/VoxelSurfWater.lua): when it
-- is on, where each column's water starts, the runs it is drawn in, and the
-- wraps with their fall back.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local W = dofile("cart/runtime/compat/VoxelSurfWater.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- active
local function runner(funcs)
  local structs = {}
  for i, f in ipairs(funcs) do structs[i] = { index = f and i or 0, func = f or 0 } end
  return { objects = { structs = structs } }
end
eq(W.active(runner({ "BATTLE_ANIM_FUNC_SURF" })), true, "a live Surf object turns the water on")
eq(W.active(runner({ "BATTLE_ANIM_FUNC_BUBBLE" })), false, "another object does not")
eq(W.active(runner({ false })), false, "a free struct does not")
eq(W.active({}), false, "a runner with no objects does not")
eq(W.active(nil), false, "no runner does not")

-- columns: tile 9 of Polished's bubble sheet (the crest's left end):
-- first drawn rows per column 2,1,1,0,0,0,0,1, last 4,4,3,3,2,2,2,3.
local crest = { { 2, 4 }, { 1, 4 }, { 1, 3 }, { 0, 3 }, { 0, 2 }, { 0, 2 }, { 0, 2 }, { 1, 3 } }
local profile = {}
for col = 0, 7 do profile[col] = crest[col + 1] end
local function profileOf(obj)
  if obj.skip then return nil end
  return profile
end

local tops = W.columns({ { x = 8 + 20, y = 16 + 50, attr = 0 } }, profileOf)
eq(tops[20], 52, "the water starts at the column's first drawn row")
eq(tops[23], 50, "every column its own")
eq(tops[19], nil, "nothing left of the sprite")
eq(tops[28], nil, "nothing right of it")

tops = W.columns({ { x = 8 + 20, y = 16 + 50, attr = 0x20 } }, profileOf)
eq(tops[27], 52, "an x-flipped sprite mirrors its columns")
tops = W.columns({ { x = 8 + 20, y = 16 + 50, attr = 0x40 } }, profileOf)
eq(tops[20], 53, "a y-flipped sprite starts at 7 minus the last row")

tops = W.columns({ { x = 8 + 20, y = 16 + 50, attr = 0 }, { x = 8 + 20, y = 16 + 40, attr = 0 } }, profileOf)
eq(tops[20], 42, "two sprites over a column: the higher one")
tops = W.columns({ { x = 8 + 20, y = 16 + 50, attr = 0, skip = true } }, profileOf)
eq(next(tops), nil, "a sprite with no profile adds nothing")
tops = W.columns({ { x = 4, y = 16 - 3, attr = 0 } }, profileOf)
eq(tops[0], 0, "off the top: from row 0")
eq(tops[-4], nil, "off the left edge: dropped")
tops = W.columns({ { x = 8 + 156, y = 16 + 10, attr = 0 } }, profileOf)
eq(tops[159], 10, "the last column is kept")
eq(tops[160], nil, "past the right edge: dropped")

-- runs
local runs = W.runs({ [0] = 5, [1] = 5, [2] = 6, [4] = 6 })
eq(#runs, 3, "runs split on a new row and on a gap")
eq(runs[1][1] .. "," .. runs[1][2] .. "," .. runs[1][3], "0,2,5", "first run")
eq(runs[2][1] .. "," .. runs[2][2] .. "," .. runs[2][3], "2,1,6", "second run")
eq(runs[3][1] .. "," .. runs[3][2] .. "," .. runs[3][3], "4,1,6", "third run, after the gap")

-- complete
local done = W.complete({ [3] = 40 }, false)
eq(done[3], 40, "a crest column keeps its row")
eq(done[0], 0, "a column the crest rose past is water from the top")
eq(next(W.complete({}, false)), nil, "no crest on screen and not at the top: nothing")
eq(W.complete({}, true)[159], 0, "no crest on screen while it rests at the top: all water")

-- atTop
local r2 = runner({ "BATTLE_ANIM_FUNC_SURF" })
r2.objects.structs[1].jt = 2
eq(W.atTop(r2), true, "the Surf object's third state rests at the top")
r2.objects.structs[1].jt = 1
eq(W.atTop(r2), false, "rising is not")

-- install: the mod's render is wrapped; drawObjects draws the water only
-- inside it and only with a Surf object alive; a broken draw still draws
-- the objects.
local calls = {}
local View = { drawObjects = function() calls[#calls + 1] = "objects" end }
local GoldBattle = {}
GoldBattle.render = function(s) View.drawObjects(View, s.anim, nil) return true end
local V = { require = function(name)
  if name == "GoldBattle" then return GoldBattle end
  error("no " .. name)
end }
local logged = {}
local Log = { say = function(fmt, ...) logged[#logged + 1] = fmt:format(...) end }
eq(W.install(V, Log, View, {}), true, "installs on the mod's GoldBattle")
eq(W.install(V, Log, View, {}), false, "not twice")
local draws = 0
local realDraw = W.draw
W.draw = function() draws = draws + 1 calls[#calls + 1] = "water" return true end
local surf = runner({ "BATTLE_ANIM_FUNC_SURF" })
GoldBattle.render({ anim = surf })
eq(table.concat(calls, " "), "water objects", "in 3D: the water, then the objects")
calls = {}
View.drawObjects(View, surf, nil)
eq(table.concat(calls, " "), "objects", "outside the mod's render (2D): no water")
calls = {}
GoldBattle.render({ anim = runner({ "BATTLE_ANIM_FUNC_BUBBLE" }) })
eq(table.concat(calls, " "), "objects", "another move: no water")
W.draw = function() error("boom") end
calls = {}
GoldBattle.render({ anim = surf })
eq(table.concat(calls, " "), "objects", "a failing water draw still draws the objects")
eq(#logged, 1, "and says so once")
GoldBattle.render({ anim = surf })
eq(#logged, 1, "only once")
eq(W.state.inRender, false, "the flag is down after the render")
W.draw = realDraw
eq(draws, 1, "one water draw")
eq(W.install({ require = function() error("gone") end }, Log, View, {}), false, "no GoldBattle: not installed")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
