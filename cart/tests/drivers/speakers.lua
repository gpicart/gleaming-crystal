-- The story's people on the text box's name tab (docs/dev/text-box-plan.md,
-- "Story speakers"; cart/runtime/ui/SpeakerTab.lua, ui/SpeakerNames.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/speakers.lua
--
-- 1. Downstairs on a new game: Mom's lines (Polished's texts, no "Mom: "
--    in them) wear "Mom"; the narration does not.
-- 2. Lyra's house: talking to her Dad, his line wears "Lyra's Dad".
-- 3. Ecruteak's west gate: Cap and Laser's scene, each line with its own
--    speaker's name.
-- 4. The rival's tab is the name the player gave him.
--
-- Stand-ins, all logged: the warps, a lent party, Morty's
-- flag and the extra rivals on for part 3, the rival's name.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "speakers")
local TextBox = require("src.render.TextBox")

local function loaded(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

-- The pages read since mark `m`, with their tabs; logged.
local function read(m, label)
  local pages, who = P.since(m), P.speakersSince(m)
  local out = {}
  for i, page in ipairs(pages) do
    out[i] = { text = page, who = who[i] }
    L.say("%s %d [%s]: %s", label, i, tostring(who[i] or "-"), (page:gsub("[\n\f\v]", " / "):sub(1, 60)))
  end
  return out
end

local function find(list, needle)
  for _, p in ipairs(list) do
    if p.text:find(needle, 1, true) then return p end
  end
end

local function npcBySprite(world, sprite)
  for _, npc in ipairs(world.npcs or {}) do
    if not npc.hidden and npc.def and npc.def.sprite == sprite then return npc end
  end
end

return function(game)
  L.open("speakers")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local SpeakerTab = loaded("ui.SpeakerTab", "byKey")
  L.check(SpeakerTab ~= nil, "the cart's SpeakerTab is loaded")
  local n = 0
  for _ in pairs(SpeakerTab.byKey) do n = n + 1 end
  L.check(n > 240, "%d texts have a speaker (the ROM's and the cart's)", n)

  -- 1. Mom.
  L.say("on %s", tostring(game.world.map.id))
  local m = P.mark()
  P.goTo(game, "PLAYERS_HOUSE_1F")
  -- Mom's coord events are on (10,4), (11,4), (9,1) and (9,2).
  P.walkTo(game, 11, 4)
  P.settle(game)
  local said = read(m, "Mom")
  local awake = find(said, "awake")
  L.check(awake ~= nil, "Mom's first line was read")
  L.check(awake and awake.who == "Mom", "Mom's line wears %s", tostring(awake and awake.who))
  local narration = 0
  for _, p in ipairs(said) do
    if p.text:find("^{PLAYER} ") or p.text:find("received", 1, true) then
      narration = narration + 1
      L.check(not p.who, "the narration has no tab (%s)", tostring(p.who))
    end
  end
  L.say("narration pages: %d", narration)

  -- 2. Lyra's Dad: an object whose sprite is a story character.
  L.start(game, "speakers", { party = 1, level = 30, settle = W.settle })
  game.world:warpToMapId("LYRAS_HOUSE_1F", 3, 5, "up"); P.settle(game)
  L.say("stand-in: the warp into Lyra's house")
  local dad = npcBySprite(game.world, "SPRITE_DAD")
  L.check(dad ~= nil, "Lyra's Dad is at home")
  if dad then
    m = P.mark()
    P.talkAt(game, dad.cellX, dad.cellY, "Lyra's Dad")
    said = read(m, "Lyra's Dad")
    L.check(#said > 0 and said[1].who == "Lyra's Dad", "his line wears %s", tostring(said[1] and said[1].who))
  end

  -- 3. Cap and Laser.
  local Rivals = loaded("runtime.Rivals", "sceneByKey")
  local Options = loaded("runtime.Options", "extrasOn")
  L.check(Rivals and Options, "the cart's Rivals and Options are loaded")
  local save = game.save
  local scene = Rivals.sceneByKey("ecruteak")
  Rivals.state.off = false
  save.gleamingRivals = save.gleamingRivals or {}
  save.gleamingRivals.scenes = nil
  game.world.events:set(743, true)
  game.world.events:set(745, false)
  Options.set(save, "extras", true)
  L.say("stand-in: Morty's flag (743) set, Chuck's clear, the extra rivals on")
  game.world:warpToMapId("ECRUTEAK_POKECENTER_1F", 5, 6, "up"); P.settle(game)
  game.world:warpToMapId("ROUTE_38_ECRUTEAK_GATE", 9, 4, "left"); P.settle(game)
  m = P.mark()
  P.walkTo(game, 8, 4)
  P.through(game, "the Ecruteak scene")
  P.settle(game)
  said = read(m, "the scene")
  local lines = Rivals.sceneLines(scene)
  local matched = 0
  for i, line in ipairs(lines) do
    local first = line[2]:match("^[^\n\f\v]+")
    local p = find(said, first)
    local want = line[1] == "cap" and "Cap" or "Laser"
    if p then
      matched = matched + 1
      L.check(p.who == want, "line %d (%s) wears %s", i, first, tostring(p.who))
    end
  end
  L.check(matched == #lines, "every line of the scene read (%d of %d)", matched, #lines)

  -- 4. The rival's name.
  local kept = save.player.rival
  save.player.rival = "GARNET"
  L.say("stand-in: the rival named %s", save.player.rival)
  SpeakerTab.armed = "{RIVAL}"
  local box = TextBox.new(game, "…What are you\nstaring at?", function() end)
  L.check(box.cartSpeaker == "GARNET", "the rival's tab is %s", tostring(box.cartSpeaker))
  save.player.rival = kept

  L.pass("the story's people on the name tab: Mom, Lyra's Dad, Cap and Laser, the rival")
end
