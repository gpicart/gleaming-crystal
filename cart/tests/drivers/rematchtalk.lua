-- REMATCH, PR 1 (docs/dev/rematch-plan.md): talking to a beaten map trainer
-- offers to battle again.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/rematchtalk.lua
--
-- Route 30's Joey (YOUNGSTER 1, his struct's event 763), beaten, with a
-- level 40 party:
-- 1. REMATCH Off: no question, Polished's own after-battle script.
-- 2. REMATCH On: his own line first, then "Battle again?" (playtest,
--    2026-11-25), YES: a battle with his roster raised to
--    the reference - 5 (LEVEL SCALING left Off), the money paid.
-- 3. The next talk: the question again and a second battle, paid again.
-- 4. NO: his own script, the question, nothing more (no battle).
-- 5. (PR 2) Falkner in Violet Gym before Red, his badge on the save: the
--    question, YES, his first roster raised to the reference + 2, the
--    money, no second badge; again the same day; Red not beaten.
--
-- Stand-ins, all logged: the party, Joey beaten, the warp, the options.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "rematchtalk")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local THREE = {
  { "TYPHLOSION", { "FLAMETHROWER", "EARTHQUAKE", "CRUNCH", "THUNDERPUNCH" } },
  { "FERALIGATR", { "SURF", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
  { "MEGANIUM", { "ENERGY_BALL", "EARTHQUAKE", "BODY_SLAM", "SWORDS_DANCE" } },
}
-- Against Falkner's birds at the reference + 2.
local SIX = {
  { "JOLTEON", { "THUNDERBOLT", "SHADOW_BALL", "PIN_MISSILE", "DOUBLE_KICK" } },
  { "STARMIE", { "THUNDERBOLT", "ICE_BEAM", "SURF", "PSYCHIC_M" } },
  { "TYRANITAR", { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "FIRE_PUNCH" } },
  { "TYPHLOSION", { "FLAMETHROWER", "EARTHQUAKE", "CRUNCH", "THUNDERPUNCH" } },
  { "FERALIGATR", { "SURF", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
  { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" } },
}

local function team(data, level, rows)
  local party = {}
  for i, t in ipairs(rows or THREE) do
    local m = Mon.new(data, t[1], level)
    m.moves = {}
    for j, id in ipairs(t[2]) do m.moves[j] = mv(id) end
    party[i] = m
  end
  return party
end

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("rematchtalk")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local T = module("runtime.TrainerRematch", "scene")
  L.check(T, "the cart's TrainerRematch is loaded")
  L.say("spike: %d trainer structs wired, %d left alone", T.state.wired or -1, T.state.skipped or -1)
  L.check((T.state.wired or 0) > 600, "the map trainers wired (%d)", T.state.wired or 0)
  -- Who fights, now that the classes are Polished's.
  local n, why = 0, {}
  for _, def in pairs(data.gen2Maps) do
    for _, obj in ipairs(type(def) == "table" and def.objects or {}) do
      if obj.trainer and obj.trainer.cartRematchScript ~= nil then
        local ok, reason = T.state.fights(obj.trainer)
        if ok then n = n + 1 else why[reason] = (why[reason] or 0) + 1 end
      end
    end
  end
  local reasons = {}
  for k, c in pairs(why) do reasons[#reasons + 1] = k .. "=" .. c end
  table.sort(reasons)
  L.say("spike: %d of them offer a rematch; not: %s", n, table.concat(reasons, ", "))

  -- Joey's struct on Route 30.
  local joey
  for _, obj in ipairs(data.gen2Maps.ROUTE_30.objects or {}) do
    local t = obj.trainer
    if t and t.event == 763 then joey = obj end
  end
  L.check(joey and joey.trainer.cartRematchScript ~= nil, "Joey's struct wired (%s)",
    joey and tostring(joey.trainer.scriptKey) or "none")
  -- Polished's struct coordinates; on the map the object stands there (no
  -- movement for a trainer with sight).
  local jx, jy = joey.x, joey.y

  save.party = team(data, 40)
  save.player.badges = save.player.badges or {}
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG" }) do save.player.badges[b] = true end
  game.world.events:set(763, true)
  -- His object's own flag hides him until the Route 30 scene with Mikey.
  if joey.eventFlag then
    game.world.events:set(joey.eventFlag, false)
    L.say("stand-in: Joey's object shown (event %d cleared)", joey.eventFlag)
  end
  save.gleamingOptions = save.gleamingOptions or {}
  save.gleamingOptions.levelScaling = "off"
  save.gleamingOptions.rematch = false
  L.say("stand-in: a level 40 party of three, four badges, Joey beaten (event 763), LEVEL SCALING Off, REMATCH Off")

  local seen
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      local lv = {}
      for _, m in ipairs(b.enemyParty or b.enemies or {}) do lv[#lv + 1] = m.level end
      seen = { levels = lv }
    end
    return b
  end

  local answer = "a"
  local shotAsk = false
  P.input = function()
    if game.world.choicebox then
      if not shotAsk and tostring(game.world.lastText):find("Battle again", 1, true) then
        shotAsk = true
        P.shot(game, "joey-question")
      end
      return answer
    end
  end
  local function talk(label)
    game.world:warpToMapId("ROUTE_30", jx, jy + 2, "up")
    P.settle(game)
    for _, npc in ipairs(game.world.npcs or {}) do
      local t = npc.def and npc.def.trainer
      if t and t.event == 763 then jx, jy = npc.cellX, npc.cellY end
    end
    K.heal(game)
    L.check(game.world:npcAt(jx, jy) ~= nil, "%s: Joey on Route 30 at (%d,%d)", label, jx, jy)
    seen = nil
    local m = P.mark()
    local before = save.player.money or 0
    game.world.lastText = nil
    P.talkAt(game, jx, jy, label)
    P.settle(game)
    return P.joined(P.since(m)), (save.player.money or 0) - before
  end

  -- 1. Off.
  local text = talk("REMATCH Off")
  L.say("Off: %s", text:sub(1, 200))
  L.check(not text:find("Battle again", 1, true) and seen == nil, "Off: no question, no battle")
  L.check(text:find("phone number", 1, true), "Off: his own script (the phone number)")

  -- 2. On, YES.
  save.gleamingOptions.rematch = true
  L.say("stand-in: REMATCH On")
  local gained
  text, gained = talk("REMATCH YES")
  L.say("YES: %s", text:sub(1, 300))
  L.check(text:find("Battle again", 1, true), "On: the question")
  -- His number is registered in step 1, so his line is the one after it.
  L.check((text:find("Battle again", 1, true) or 0) > 3 and text:find("ring you", 1, true)
    and text:find("ring you", 1, true) < text:find("Battle again", 1, true),
    "On: his own line before the question")
  L.check(seen ~= nil, "YES: a battle")
  local top = seen and math.max(unpack(seen.levels)) or 0
  L.check(top == 35, "his team raised to the reference - 5 (levels %s)",
    seen and table.concat(seen.levels, ",") or "none")
  L.check(gained > 0, "the prize money (%d)", gained)
  L.check(T.active == false, "the forced scaling is off after the battle")
  P.shot(game, "joey-after")

  -- 3. Again: no limit.
  text, gained = talk("REMATCH again")
  L.check(text:find("Battle again", 1, true) and seen ~= nil and gained > 0,
    "a second rematch, paid again (%d)", gained)

  -- 4. NO.
  answer = "b"
  text = talk("REMATCH NO")
  L.say("NO: %s", text:sub(1, 300))
  L.check(text:find("Battle again", 1, true) and seen == nil, "NO: the question, no battle")
  L.check((text:find("Battle again", 1, true) or 0) > 3, "NO: his own lines first")
  local q = text:find("Battle again?", 1, true)
  L.check(q and not text:sub(q):find(" / ", 1, true), "NO: nothing after the question")

  -- 5. Falkner before Red.
  answer = "a"
  save.gleamingRedBeaten = nil
  game.world.events:set(761, false)
  game.world.events:set(1683, true)
  game.world.events:set(1688, false)
  game.world.mapScenes.VIOLET_GYM = 1
  game.world.events:set(740, true)
  L.say("stand-in: Falkner beaten (event 740, the Zephyr Badge), the Dark Cave scene done, Red not beaten")
  save.party = team(data, 40, SIX)
  L.say("stand-in: a level 40 party of six for Falkner")
  local badges = 0
  for _, has in pairs(save.player.badges) do if has then badges = badges + 1 end end
  for round = 1, 2 do
    game.world:warpToMapId("VIOLET_GYM", 5, 4, "up")
    P.settle(game)
    K.heal(game)
    seen = nil
    local m = P.mark()
    local before = save.player.money or 0
    game.world.lastText = nil
    P.talkAt(game, 5, 1, "Falkner " .. round)
    P.settle(game)
    text = P.joined(P.since(m))
    gained = (save.player.money or 0) - before
    L.say("Falkner %d: %s", round, text:sub(1, 300))
    L.check(text:find("Battle again", 1, true) and seen ~= nil, "Falkner %d: the question and a battle", round)
    L.check((text:find("Battle again", 1, true) or 0) > 3, "Falkner %d: his own line before the question", round)
    top = seen and math.max(unpack(seen.levels)) or 0
    L.check(top == 42, "his first roster raised to the reference + 2 (%s)",
      seen and table.concat(seen.levels, ",") or "none")
    L.check(gained > 0, "the prize money (%d)", gained)
  end
  local after = 0
  for _, has in pairs(save.player.badges) do if has then after = after + 1 end end
  L.check(after == badges, "no second badge")
  L.check(not save.gleamingRedBeaten, "Red still not beaten")
  P.shot(game, "falkner-after")
  Battle.new = newBattle
  L.pass("REMATCH: Joey says his line then asks, battles again raised and paid, as often as asked; "
    .. "NO ends after his line, Off keeps his script; "
    .. "Falkner before Red with his first roster raised")
end
