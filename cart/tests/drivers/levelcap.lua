-- Phase 19, PR 3: the level cap in the running game (scene 6 of
-- docs/dev/phase19-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/levelcap.lua
--
-- With LEVEL CAP on and no badge, a Pokemon at Falkner's ace gains no
-- experience from a wild battle (the battle says so), a Rare Candy is
-- refused; with the Zephyr Badge the cap moves to Bugsy's and it gains
-- again.  With the option off nothing changes.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function shot(game, label) L.U.still(game, L.out .. "/levelcap-" .. label .. ".png") end

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

-- A wild battle won with the lead; the battle's lines.
local function win(game, label)
  local wild = Mon.new(game.data, "PIDGEY", 10, { wild = true })
  wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  wild.item = nil
  L.check(game.world:startBattle({ wild = wild }), "a wild battle starts (%s)", label)
  local screen
  L.waitFor("the battle", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  local lines = {}
  local emit = screen.battle.emit
  screen.battle.emit = function(self, e, ...)
    if type(e) == "table" and e.kind == "message" and type(e.text) == "string" then lines[#lines + 1] = e.text end
    return emit(self, e, ...)
  end
  local shotTaken = false
  for _ = 1, 4000 do
    if game.stack:top() ~= screen then break end
    if screen.phase == "menu" then
      screen.battle.enemy.hp = 1
      L.U.tap(game, "a"); L.U.wait(4)
      if screen.phase == "moves" then screen.moveIndex = 1 L.U.tap(game, "a") end
    elseif screen.phase == "learn" or screen.phase == "ask-forget" or screen.phase == "choose-forget" then
      L.U.tap(game, "b")
    else
      local msg = tostring(screen.message or "")
      if not shotTaken and msg:find("level cap", 1, true) then
        L.U.wait(60)
        shot(game, "line")
        shotTaken = true
      end
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  L.check(game.stack:top() ~= screen, "the battle ended (%s)", label)
  L.U.wait(30)
  return table.concat(lines, " / ")
end

return function(game)
  L.open("levelcap")
  L.game = game
  L.U.wait(30)
  local Options = runtimeModule("runtime.Options")
  local LevelCap = runtimeModule("runtime.LevelCap")
  L.check(Options and LevelCap, "the cart's modules are loaded")
  local data, save = game.data, game.save
  L.check(Options.get(save, "levelCap") == false, "LEVEL CAP off by default")
  game.world:warpToMapId("ROUTE_31", 20, 10, "down")
  L.U.wait(120)
  save.player.badges = {}
  save.player.kantoBadges = {}
  local cap = LevelCap.cap(save, data.trainers.classes, false)
  L.say("Falkner's ace: %s", tostring(cap))
  L.check(cap == LevelCap.ace(data.trainers.classes, "FALKNER") and cap ~= nil, "no badge: the cap is Falkner's ace")

  local lead = Mon.new(data, "TOTODILE", cap)
  lead.moves = { { id = "WATER_GUN", pp = 25, maxPp = 25 } }
  lead.item = nil
  lead.hp = lead.maxHp
  save.party = { lead }

  -- Off: the experience comes.
  local exp0 = lead.experience
  win(game, "off")
  L.check(lead.experience > exp0, "off: experience gained (%d -> %d)", exp0, lead.experience)

  -- On: at the cap, none, and the line.
  Options.set(save, "levelCap", true)
  lead.level = cap
  lead.experience = Mon.experienceForLevel(Mon.growthFor(data, data.pokemon.TOTODILE.growthRate), cap)
  local exp1 = lead.experience
  local lines = win(game, "on, at the cap")
  L.say("lines: %s", lines)
  L.check(lead.experience == exp1 and lead.level == cap, "on: no experience at the cap (%d)", lead.experience)
  L.check(lines:find("level cap", 1, true) ~= nil, "the battle says it is at the level cap")

  -- A Rare Candy is refused.
  local ItemEffects = require("src.core.gen2.ItemEffects")
  local r = ItemEffects.useOnMon("RARE_CANDY", lead, data, { game = game })
  L.check(r and r.used == false and tostring(r.text):find("level cap", 1, true),
    "a Rare Candy is refused at the cap (%s)", tostring(r and r.text))

  -- The Zephyr Badge: the cap moves to Bugsy's ace and the experience comes.
  save.player.badges.ZEPHYR = true
  local next = LevelCap.forSave(save)
  L.check(next and next > cap, "with the Zephyr Badge the cap is Bugsy's (%s)", tostring(next))
  win(game, "on, Zephyr")
  L.check(lead.experience > exp1, "with the badge, experience again (%d -> %d)", exp1, lead.experience)
  Options.set(save, "levelCap", false)

  L.pass("the level cap: Falkner's ace, the line, the Rare Candy, the next badge")
end
