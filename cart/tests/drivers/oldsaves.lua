-- Phase 32, PR 4: saves written by earlier versions of the cart, played.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/oldsaves.lua
--
-- Three of tests/fixtures/old_saves/ (the oldest, one from the middle and
-- the newest late save) and phase 32's deepest (phase 33), each read the way
-- the game reads a save file (decode, migrate, normalize, validate: nothing
-- may be quarantined), brought to 1.2 as the main menu brings one
-- (SaveUpgrade.lua) and continued; then a few steps, and START's Pokémon,
-- Bag and the cart's own rows opened and closed.  The unit test
-- (tests/polished_old_saves_test.lua) checks every fixture without LOVE;
-- this one checks that the game runs on them.
--
-- With OLD_SAVES_CHAIN=1 it brings the six of CHAIN instead, reads what the
-- game says on their first steps (the achievements a save already earned)
-- and leaves each as `<segment>-start.save` in CHECKPOINT_DIR, for the story
-- drivers to play on from (docs/dev/old-saves-plan.md, "Playing on"):
--
--   OLD_SAVES_CHAIN=1 DRIVER_EXTRAS=on DRIVER_ANNOUNCE=on CHECKPOINT_DIR=<dir> \
--     tools/cart_run.sh cart/tests/drivers/oldsaves.lua
--   DRIVER_CHAIN=1 CHAIN_RESUME=1 CHAIN_NEXT=<next> DRIVER_EXTRAS=on \
--     DRIVER_ANNOUNCE=on CHECKPOINT_DIR=<dir> \
--     tools/cart_run.sh cart/tests/drivers/<segment>.lua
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
-- { fixture, the story segment (tools/longrun.sh) that goes on from it }.
local CHAIN = {
  { "phase11-early", "azalea" }, { "phase30-late", "ecruteak" }, { "phase32-house", "mahogany" },
  { "phase32-league", "league" }, { "phase32-red", "silver" }, { "phase32-extras", "heist" },
}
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
    if type(key) == "string" and type(value) == "table" and key:sub(-#name - 1) == "." .. name then
      return value, key
    end
  end
end

-- The fixture as the main menu would bring it.
local function bring(name)
  local f = assert(io.open(DIR .. "/" .. name .. ".save", "r"))
  local raw = f:read("*a")
  f:close()
  local Save = require("src.core.gen2.Save")
  local data = require("src.core.SaveSerializer").decode(raw)
  L.check(type(data) == "table", "%s decodes", name)
  Save.migrate(data)
  Save.normalize(data)
  L.check(Save.emptyReport(Save.validate(data)), "%s: nothing quarantined on load", name)
  local new, why = runtimeModule("runtime.SaveUpgrade").whole(data)
  L.check(new, "%s comes into 1.2 (%s)", name, tostring(why))
  return new
end

-- A on every text until the world has been quiet for two seconds.
local function readOn(game)
  local quiet = 0
  for _ = 1, 4000 do
    if game.stack:top() or game.world:busy() then
      L.U.tap(game, "a")
      quiet = 0
    else
      quiet = quiet + 1
    end
    if quiet > 120 then return true end
    L.U.wait(1)
  end
  return false
end

local function chain(game)
  for _, row in ipairs(CHAIN) do
    local name, segment = row[1], row[2]
    game:continueGame(bring(name))
    L.U.wait(60)
    L.check(readOn(game), "%s: on %s, quiet", name, tostring((W.where(game.world))))
    L.saveCheckpoint(game, segment .. "-start")
  end
  L.pass("%d old saves ready to play on, in %s", #CHAIN, L.checkpoints)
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
  if os.getenv("OLD_SAVES_CHAIN") == "1" then return chain(game) end
  local function top() return game.stack:top() end
  local all = fixtures()
  L.check(#all >= 6, "six or more old saves (%d)", #all)
  local played = {}
  for _, path in ipairs(pick(all)) do
    local name = path:match("([^/]+)%.save$")
    local data = bring(name)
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
