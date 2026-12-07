-- Phase 32, PR 4: saves written by earlier versions of the cart, played.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/oldsaves.lua
--
-- Three of tests/fixtures/old_saves/ (the oldest, one from the middle and
-- the newest late save) and phase 32's deepest (phase 33), each read the way the game reads a save file
-- (decode, migrate, normalize, validate: nothing may be quarantined) and
-- continued; then a few steps, and START's Pokémon, Bag and the cart's own
-- rows opened and closed.  The unit test (tests/polished_old_saves_test.lua)
-- checks every fixture without LOVE; this one checks that the game runs on
-- them.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local DIR = os.getenv("POLISHED_CART_DIR") .. "/../tests/fixtures/old_saves"

local function fixtures()
  local out = {}
  local p = io.popen('ls "' .. DIR .. '"/*.save 2>/dev/null')
  if p then
    for line in p:lines() do out[#out + 1] = line end
    p:close()
  end
  table.sort(out)
  return out
end

-- The oldest, the middle one and the newest of the late saves (or of all),
-- and phase 32's deepest save (phase 33, PR 3: the extras' last, with
-- sixteen badges, the house, the cup and the facilities).
local DEEP = "phase32-extras"
local function pick(all)
  local late, deep = {}, nil
  for _, f in ipairs(all) do
    if f:find("late") then late[#late + 1] = f end
    if f:find(DEEP, 1, true) then deep = f end
  end
  if #late < 3 then late = all end
  local out = late
  if #late > 3 then out = { late[1], late[math.floor((#late + 1) / 2)], late[#late] } end
  if deep then out[#out + 1] = deep end
  return out
end

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value, key end
  end
end

-- What only a deep save fills: COMPLETION's rows (the Hall of Fame, Red,
-- the badges) and the weekly cup's record (RESULTS reads it).
local function deepChecks(game, name)
  local Completion, key = runtimeModule("runtime.Completion")
  local Cup = runtimeModule("runtime.Cup")
  L.check(Completion and Cup, "%s: the cart's COMPLETION and cup modules", name)
  if not (Completion and Cup) then return end
  local root = key:sub(1, -#"Completion" - 1)
  local rows = Completion.rows(Completion.env(game, root))
  local byKey = {}
  for _, row in ipairs(rows) do byKey[row.key] = row; L.say("%s: COMPLETION %s", name, Completion.line(row)) end
  L.check(byKey.badges and byKey.badges.done >= 16, "%s: COMPLETION counts the sixteen badges (%s)", name,
    tostring(byKey.badges and byKey.badges.done))
  L.check(Completion.total(rows) > 0, "%s: COMPLETION's total (%d%%)", name, Completion.total(rows))
  local record = Cup.record(game.save)
  L.check((record.wins or 0) > 0, "%s: the cup's RESULTS has wins (%s)", name, tostring(record.wins))
end

return function(game)
  L.open("oldsaves")
  L.U.wait(30)
  local SaveSerializer = require("src.core.SaveSerializer")
  local Save = require("src.core.gen2.Save")
  local function top() return game.stack:top() end
  local all = fixtures()
  L.check(#all >= 6, "six or more old saves (%d)", #all)
  local played = {}
  for _, path in ipairs(pick(all)) do
    local name = path:match("([^/]+)%.save$")
    local f = io.open(path, "r")
    local raw = f and f:read("*a")
    if f then f:close() end
    local data = raw and SaveSerializer.decode(raw)
    L.check(type(data) == "table", "%s decodes", name)
    Save.migrate(data); Save.normalize(data)
    local report = Save.validate(data)
    L.check(Save.emptyReport(report), "%s: nothing quarantined on load", name)
    game:continueGame(data)
    L.U.wait(60)
    W.settle(game.world)
    local map, x, y = W.where(game.world)
    L.say("%s: on %s (%d,%d), party %d", name, tostring(map), x or -1, y or -1, #(game.save.party or {}))
    L.check(game.world and game.world.map and game.world.map.id == (data.position or {}).map,
      "%s: continued on its map (%s)", name, tostring(map))
    -- A few steps where the floor lets them.
    for _, dir in ipairs({ "down", "up", "left", "right" }) do W.step(game, dir, true) end
    W.settle(game.world)
    -- START, each row the save offers that opens a screen of its own:
    -- the party, the bag and the cart's DexNav.
    local menu = L.startMenu(game)
    L.check(menu, "%s: START opens", name)
    local opened = {}
    if menu then
      local labels = {}
      for i, item in ipairs(menu.items or {}) do labels[i] = tostring(item.label or item.id) end
      L.say("%s: START rows %s", name, table.concat(labels, ", "))
      for i, label in ipairs(labels) do
        local l = label:lower()
        if l == "pokémon" or l == "bag" or l == "pack" or l == "dexnav" then
          L.startMoveTo(game, menu, i)
          L.U.tap(game, "a"); L.U.wait(40)
          local screen = top()
          L.check(screen ~= menu, "%s: %s opens", name, label)
          L.U.shot(game, L.out .. "/oldsaves-" .. name .. "-" .. l:gsub("[^%w]", "") .. ".png")
          for _ = 1, 12 do
            if top() == menu then break end
            L.U.tap(game, "b"); L.U.wait(12)
          end
          L.check(top() == menu, "%s: %s closes back to START", name, label)
          opened[#opened + 1] = label
        end
      end
      for _ = 1, 4 do
        if not L.isStartMenu(top()) then break end
        L.U.tap(game, "b"); L.U.wait(10)
      end
    end
    if name == DEEP then deepChecks(game, name) end
    played[#played + 1] = name .. " (" .. table.concat(opened, ", ") .. ")"
  end
  L.pass("old saves continued: %s", table.concat(played, "; "))
end
