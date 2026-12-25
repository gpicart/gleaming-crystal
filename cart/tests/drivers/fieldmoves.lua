-- Phase 8, PR 2: Polished's field moves (docs/dev/phase8-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/fieldmoves.lua
--
-- 1. The party menu: a mon's field rows are the moves it knows, in its
--    slots' order; a mon that could learn an HM in the bag gets no row.
-- 2. Surf from the shore (Cherrygrove's sea, from (7,13)) by a Feraligatr that does not
--    know Surf, with HM Surf in the bag and the Fog Badge; none without
--    the HM.  Surfing steps 8 frames a tile; the second Surf on the map
--    asks nothing.
-- 3. The steps on land: walking 16 frames a tile, running with B 8, the
--    Bicycle 4.
-- 4. Flash in Dark Cave: the cave is dark (IN_DARKNESS); A at anything asks
--    (TryFlashOW), with TM Flash in the bag and an Ampharos that can learn it.
-- 5. Rock Smash on a Route 40 rock with TM Rock Smash in the bag; Strength
--    on a Cianwood Gym boulder with HM Strength in the bag and the Plain
--    Badge.
--
-- 6. FREE HMS (off by default): off, a lone Magikarp uses nothing; on, it
--    surfs, cuts, pushes a boulder, lights Dark Cave and flies from the
--    Pokegear, and the lines name it.
--
-- 7. The Tree Mallet (docs/dev/tree-mallet-plan.md): the Ilex Forest
--    Headbutt tutor gives it once; a lone Magikarp shakes a tree with the
--    mallet's question and line, the tree's battle comes, and the next tree
--    on the map skips the question.
--
-- Stand-ins, all logged: the party, the badges, the bag, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "fieldmoves")
local Mon = require("src.battle.gen2.Mon")
local FieldMoves = require("src.world.gen2.FieldMoves")

local function mv(id) return { id = id, pp = 10, maxPp = 10 } end

-- FREE HMS (docs/dev/free-hms-plan.md): off, a Magikarp gets no
-- field move; on, it uses Surf, Cut, Strength, Flash and Fly, and the line
-- names it.
local function freeHms(game, save, data, objectWith)
  local Options
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("runtime%.Options$") and type(mod) == "table" and mod.ROWS then Options = mod end
  end
  L.check(Options ~= nil, "the cart's options are loaded")
  local karp = Mon.new(data, "MAGIKARP", 30)
  karp.moves = { mv("SPLASH"), mv("TACKLE") }
  local egg = Mon.new(data, "TOGEPI", 5)
  egg.egg = true
  save.party = { egg, karp }
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "GLACIER", "RISING" }) do save.player.badges[b] = true end
  for _, item in ipairs({ "HM_CUT", "HM_FLY", "HM_SURF", "HM_STRENGTH", "HM_WHIRLPOOL", "HM_WATERFALL", "TM_FLASH", "TM_ROCK_SMASH" }) do
    save.inventory[item] = 1
  end
  save.inventory.TM_HEADBUTT = nil
  local name = karp.nickname or karp.name or karp.species
  L.say("stand-in: an egg and a Magikarp (Splash, Tackle) at L30, seven badges, every HM, TM Flash and TM Rock Smash")
  local function user(move)
    return FieldMoves.partyMoveUser(save.party, move, { save = save, data = data })
  end

  -- Off (the default).
  L.check(Options.get(save, "freeHms") == false, "FREE HMS is off by default")
  for _, move in ipairs({ "CUT", "FLY", "SURF", "STRENGTH", "WHIRLPOOL", "WATERFALL", "FLASH", "ROCK_SMASH" }) do
    L.check(user(move) == nil, "off: nobody for %s", move)
  end
  game.world:warpToMapId("CHERRYGROVE_CITY", 7, 13, "right"); P.settle(game)
  L.U.wait(10)
  L.U.tap(game, "a"); L.U.wait(30)
  L.check(not W.waiting(game.world) and game.world.playerState ~= "surf",
    "off: A at the water does nothing")

  -- On.
  Options.set(save, "freeHms", true)
  L.say("FREE HMS on")
  for _, move in ipairs({ "CUT", "FLY", "SURF", "STRENGTH", "WHIRLPOOL", "WATERFALL", "FLASH", "ROCK_SMASH" }) do
    L.check(user(move) == karp, "on: the Magikarp for %s (the egg is skipped)", move)
  end
  L.check(user("HEADBUTT") == nil and user("DIG") == nil, "on: Headbutt and Dig still need a mon that knows them")
  save.inventory.HM_SURF = nil
  L.check(user("SURF") == nil, "on: no HM Surf in the bag, nobody")
  save.inventory.HM_SURF = 1
  save.player.badges.FOG = nil
  L.U.tap(game, "a"); L.U.wait(4)
  local noBadge = P.through(game, "the shore without the Fog Badge")
  P.settle(game)
  L.check(game.world.playerState ~= "surf", "on: no Fog Badge, no Surf (%s)",
    P.joined(noBadge):gsub("\n", " "):sub(1, 80))
  save.player.badges.FOG = true

  -- Surf.
  local usedLine
  P.input = function()
    local w = game.world
    if not usedLine and w.textbox and (w.lastText or ""):find("used", 1, true) then
      usedLine = game.stringBuffer
      L.U.wait(60)
      P.shot(game, "free-surf-used")
    end
  end
  L.U.tap(game, "a"); L.U.wait(4)
  P.through(game, "the shore, FREE HMS")
  P.settle(game)
  P.input = nil
  L.say("surf line's {STRBUF}: %s", tostring(usedLine))
  L.check(game.world.playerState == "surf", "on: the Magikarp surfs (%s)", tostring(game.world.playerState))
  L.check(usedLine == name, "the line names the Magikarp (%s)", tostring(name))
  game.world.playerState = "normal"

  -- Cut: Ilex Forest's tree.
  L.say("stand-in: warped into Ilex Forest")
  game.world:warpToMapId("ILEX_FOREST", 10, 29, "up"); P.settle(game)
  local tree = objectWith("SPRITEMOVEDATA_CUTTABLE_TREE")
  L.check(tree ~= nil, "Ilex Forest has a cut tree (%s,%s)", tostring(tree and tree.x), tostring(tree and tree.y))
  -- Polished's split tree (CutTreeAnim.lua): played, with shots of it.
  local Split
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.CutTreeAnim") == "runtime.CutTreeAnim" and type(value) == "table" then
      Split = value
    end
  end
  local played = Split and Split.state.played or 0
  local step = Split and Split.step
  if Split then
    Split.step = function(world)
      local anim = world.cartCutTree
      if anim and (anim.frame == 1 or anim.frame == 10 or anim.frame == 24) then
        -- The next rendered frame's capture (L.U.shot would wait inside the step).
        game.capturePath = string.format("%s/fieldmoves-cut-tree-%02d.png", L.out, anim.frame)
      end
      return step(world)
    end
  end
  local cut = P.talkAt(game, tree.x, tree.y, "the cut tree")
  if Split then Split.step = step end
  L.check(Split and Split.state.played == played + 1, "the tree split in half (%s)",
    tostring(Split and Split.state.played))
  L.say("the tree: %s", P.joined(cut):gsub("\n", " "):sub(1, 200))
  L.check(P.npcAt(game.world, tree.x, tree.y) == nil, "on: the Magikarp cuts the tree")
  L.check(P.joined(cut):find("used", 1, true) and game.stringBuffer == name, "the Cut line names it (%s)",
    tostring(game.stringBuffer))
  -- Out and back in: the next Cut asks and says its line again
  -- (ResetOWMapState clears ENGINE_AUTOCUT_ACTIVE; gpicart's playtest: after
  -- the first Cut of the game, no Cut showed its line or its pokepic).
  -- Polished's cut trees stay cut (cuttree_event's EVENT_ILEX_FOREST_CUT_TREE):
  -- the flag cleared is the stand-in for another tree.
  game.world:warpToMapId("ROUTE_34", 13, 36, "up"); P.settle(game)
  if tree.eventFlag then game.world.events:set(tree.eventFlag, false) end
  L.say("stand-in: the tree's flag cleared, as another tree")
  game.world:warpToMapId("ILEX_FOREST", 10, 29, "up"); P.settle(game)
  L.check(P.npcAt(game.world, tree.x, tree.y) ~= nil, "back in Ilex Forest: the tree stands again")
  local again = P.talkAt(game, tree.x, tree.y, "the cut tree again")
  L.say("the tree again: %s", P.joined(again):gsub("\n", " "):sub(1, 200))
  L.check(P.npcAt(game.world, tree.x, tree.y) == nil, "cut again")
  L.check(P.joined(again):find("used", 1, true), "with the question and the Cut line again")

  -- Strength: Cianwood Gym's boulder.
  L.say("stand-in: warped into Cianwood's Gym")
  game.world:warpToMapId("CIANWOOD_GYM", 12, 16, "up"); P.settle(game)
  game.world.strengthActive = false
  local boulder
  for _, obj in ipairs(game.world.map.def.objects or {}) do
    if obj.polishedMovement == "SPRITEMOVEDATA_STRENGTH_BOULDER" and (not boulder or obj.y > boulder.y) then boulder = obj end
  end
  local push = P.talkAt(game, boulder.x, boulder.y, "the boulder")
  L.say("the boulder: %s", P.joined(push):gsub("\n", " "):sub(1, 200))
  L.check(game.world.strengthActive, "on: Strength is on")
  L.check(P.joined(push):find("used\nStrength!", 1, true) and game.stringBuffer == name,
    "the Strength line names it (%s)", tostring(game.stringBuffer))

  -- Flash: Dark Cave.
  L.say("stand-in: warped into Dark Cave (3,14)")
  game.world:warpToMapId("DARK_CAVE_VIOLET_ENTRANCE", 3, 14, "up"); P.settle(game)
  game.world.flashUsed = false
  L.check(game.world:fieldContext().dark, "Dark Cave is dark")
  local flashAsk
  P.input = function()
    if game.world.choicebox and not flashAsk then flashAsk = game.world.lastText end
  end
  L.U.tap(game, "a"); L.U.wait(4)
  P.through(game, "the dark, FREE HMS")
  P.settle(game)
  P.input = nil
  L.check(flashAsk and flashAsk:find("pitch black", 1, true), "on: it asks to use Flash")
  L.check(game.world.flashUsed, "on: the Magikarp lights the cave")
  P.shot(game, "free-flash-lit")

  -- Fly: the Pokegear's map card, from Route 29 to Cherrygrove.
  local Screens = require("src.ui.Screens")
  game.world:warpToMapId("ROUTE_29", 50, 8, "down"); P.settle(game)
  L.U.wait(30)
  save.pokegearFlags = save.pokegearFlags or {}
  save.pokegearFlags.map = true
  save.engineFlags = save.engineFlags or {}
  for _, row in ipairs(FieldMoves.FLYPOINTS) do
    if row.spawn == "SPAWN_NEW_BARK" or row.spawn == "SPAWN_CHERRYGROVE" then save.engineFlags[row.flag] = true end
  end
  L.say("stand-in: warped to Route 29, New Bark and Cherrygrove visited")
  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    currentLandmark = game.world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.gearOpen(game, gear, "map")
  L.cursorTo(gear, "CHERRYGROVE_CITY"); L.U.wait(10)
  L.check(gear:mapLandmark().id == "CHERRYGROVE_CITY", "the map card on Cherrygrove")
  L.check(gear.polishedView and gear.polishedView.flySign == true, "on: the Fly sign over Cherrygrove")
  P.shot(game, "free-fly-sign")
  L.U.tap(game, "a")
  L.waitFor("the flight lands in Cherrygrove", function()
    return game.world and game.world.map and game.world.map.id == "CHERRYGROVE_CITY" and not game.world.mapSetup
  end, 900)
  L.U.wait(30)
  Options.set(save, "freeHms", false)
end

-- The Tree Mallet: the tutor, two trees and the DexNav's question.
local function treeMallet(game, save, data)
  local World = require("src.world.gen2.World")
  local karp = Mon.new(data, "MAGIKARP", 30)
  karp.moves = { mv("SPLASH"), mv("TACKLE") }
  save.party = { karp }
  save.inventory.TREE_MALLET = nil
  L.say("stand-in: a Magikarp (Splash, Tackle) at L30, no Tree Mallet; warped into Ilex Forest")
  game.world:warpToMapId("ILEX_FOREST", 10, 29, "up"); P.settle(game)
  L.check(game.world:partyMoveUser("HEADBUTT") == nil, "no mallet: nobody headbutts")

  -- The tutor (IlexForestHeadbuttGuyScript): NO to his move.
  local tutor
  for _, obj in ipairs(game.world.map.def.objects or {}) do
    if obj.scriptKey == L.PLACE.IlexForestHeadbuttGuyScript then tutor = obj end
  end
  L.check(tutor ~= nil, "the Headbutt tutor is in Ilex Forest (%s,%s)",
    tostring(tutor and tutor.x), tostring(tutor and tutor.y))
  local shotGiven
  P.input = function()
    local w = game.world
    local text = w.lastText or ""
    if not shotGiven and w.textbox and text:find("Tree Mallet", 1, true) and text:find("received", 1, true) then
      shotGiven = true
      L.U.wait(40)
      P.shot(game, "mallet-received")
    end
    if w.choicebox and text:find("teach", 1, true) then return "b" end
  end
  local first = P.talkAt(game, tutor.x, tutor.y, "the Headbutt tutor")
  P.settle(game)
  L.check((save.inventory.TREE_MALLET or 0) == 1, "he gives one Tree Mallet (%s)", tostring(save.inventory.TREE_MALLET))
  L.check(P.joined(first):find("Tree Mallet", 1, true), "the received line names it")
  local second = P.talkAt(game, tutor.x, tutor.y, "the Headbutt tutor again")
  P.settle(game)
  P.input = nil
  L.check((save.inventory.TREE_MALLET or 0) == 1, "not a second one (%s)", tostring(save.inventory.TREE_MALLET))
  L.check(not P.joined(second):find("Tree Mallet", 1, true), "and no mallet line the second time")
  L.check(game.world:partyMoveUser("HEADBUTT") == karp, "the mallet: the Magikarp carries it (the DexNav's gate)")

  -- Two trees on the map.
  local map = game.world.map
  local trees = {}
  for y = 0, (map.height or 20) * 2 - 1 do
    for x = 0, (map.width or 30) * 2 - 1 do
      if #trees < 2 and World.isHeadbuttTree(game.world:cellCollisionAcross(map, x, y)) then
        for _, d in ipairs({ { 0, 1, "up" }, { 0, -1, "down" }, { -1, 0, "right" }, { 1, 0, "left" } }) do
          local sx, sy = x + d[1], y + d[2]
          if #trees < 2 and (#trees == 0 or trees[1][4] ~= x or trees[1][5] ~= y)
              and map:isWalkableCell(sx, sy) and not map:isWaterCell(sx, sy) and not game.world:npcAt(sx, sy) then
            trees[#trees + 1] = { sx, sy, d[3], x, y }
          end
        end
      end
    end
  end
  L.check(#trees == 2, "two Headbutt trees in Ilex Forest (%d)", #trees)
  local function shake(tree, rolls, label, walk)
    -- The second tree is walked to: a warp, even onto the same map, is a new
    -- map entry (ResetOWMapState) and would bring the question back.
    if walk then P.walkTo(game, tree[1], tree[2]) else
      game.world:warpToMapId("ILEX_FOREST", tree[1], tree[2], tree[3])
    end
    P.settle(game)
    L.U.wait(10)
    game.world.player.facing = tree[3]
    local _, px, py = W.where(game.world)
    L.say("%s: standing at (%s,%s) facing %s, the tree at (%d,%d), collision %s", label, tostring(px), tostring(py),
      tostring(game.world.player.facing), tree[4], tree[5],
      tostring(game.world:cellCollisionAcross(game.world.map, tree[4], tree[5])))
    local ctx = game.world:fieldContext()
    L.say("%s: the engine faces (%s,%s), collision %s", label, tostring(ctx.facingX), tostring(ctx.facingY),
      tostring(ctx.facingColl))
    -- TreeMonEncounter's two RandomRange rolls, pinned.
    local i = 0
    game.world.treemonRandom = function(n)
      i = i + 1
      if i >= #rolls then game.world.treemonRandom = nil end
      return math.max(0, math.min(rolls[i] or 0, n - 1))
    end
    local asked, used, battle
    P.input = function()
      local w = game.world
      local text = w.lastText or ""
      if w.choicebox and text:find("Swing the Tree", 1, true) then asked = asked or text end
      if w.textbox and text:find("swung the", 1, true) and not used then
        used = text
        L.U.wait(40)
        P.shot(game, "mallet-" .. label)
      end
      if P.inBattle(game) then battle = true end
    end
    -- TreeMonEncounter's answer, after the shake (World:updateHeadbutt).
    local w0 = game.world
    local tryHeadbutt, outcome = w0.tryHeadbutt, nil
    w0.tryHeadbutt = function(self, ...)
      outcome = tryHeadbutt(self, ...)
      if outcome == "battle" then battle = true end
      return outcome
    end
    local since = game.world.lastText or false
    L.U.tap(game, "a"); L.U.wait(10)
    local pages = P.through(game, label, since)
    P.settle(game)
    P.input = nil
    w0.tryHeadbutt = nil
    game.world.treemonRandom = nil
    L.say("%s: the tree answered %s", label, tostring(outcome))
    return pages, asked, used, battle
  end

  local pages, asked, used, battle = shake(trees[1], { 0, 0 }, "the first tree")
  L.say("the first tree: %s", P.joined(pages):gsub("\n", " "):sub(1, 200))
  L.check(asked ~= nil, "it asks to swing the Tree Mallet")
  L.check(used ~= nil and not used:find("MAGIKARP", 1, true), "the mallet's line, not the Magikarp's (%s)",
    tostring(used and used:gsub("\n", " ")))
  L.check(battle, "the tree's battle comes")
  L.check(game.world.cartAutoFieldMoves and game.world.cartAutoFieldMoves.headbutt,
    "the map remembers the first Headbutt")

  pages, asked, used = shake(trees[2], { 9, 9 }, "the second tree", true)
  L.say("the second tree: %s", P.joined(pages):gsub("\n", " "):sub(1, 200))
  L.check(asked == nil, "the second tree on the map skips the question")
  L.check(used ~= nil, "and still swings the mallet")
  save.inventory.TREE_MALLET = nil
end

return function(game)
  L.open("fieldmoves")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")

  local lead = Mon.new(data, "TYPHLOSION", 40)
  lead.moves = { mv("FLAMETHROWER") }
  local gator = Mon.new(data, "FERALIGATR", 40)
  gator.moves = { mv("CRUNCH") }
  save.party = { lead, gator }
  save.player.badges = save.player.badges or {}
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG" }) do save.player.badges[b] = true end
  save.inventory = save.inventory or {}
  L.say("stand-in: a Typhlosion (Flamethrower) and a Feraligatr (Crunch) at L40, four badges")

  -- 1. The party menu's rows.
  local PartyMenu = require("src.ui.gen2.PartyMenu")
  save.inventory.HM_STRENGTH = 1
  local menu = PartyMenu.new(game, {})
  local probe = Mon.new(data, "FERALIGATR", 40)
  probe.moves = { mv("HEADBUTT"), mv("CRUNCH"), mv("SURF"), mv("CUT") }
  local rows = {}
  for _, item in ipairs(menu:submenuItems(probe)) do rows[#rows + 1] = item.id end
  L.say("a Feraligatr with Headbutt, Crunch, Surf, Cut: %s", table.concat(rows, ", "))
  L.check(rows[1] == "HEADBUTT" and rows[2] == "SURF" and rows[3] == "CUT",
    "its field rows come in its slots' order")
  local leadRows = {}
  for _, item in ipairs(menu:submenuItems(lead)) do
    leadRows[#leadRows + 1] = item.id
    L.check(not item.fieldMove, "the Typhlosion gets no field row (%s)", item.id)
  end
  L.say("the Typhlosion's rows, HM Strength in the bag: %s", table.concat(leadRows, ", "))
  L.check(FieldMoves.BADGE.FLASH == nil, "Flash needs no badge")
  L.check(FieldMoves.BADGE.SURF == "FOG" and FieldMoves.BADGE.FLY == "STORM", "Surf's and Fly's badges")

  -- 2. Surf from the shore.
  local function faceWater()
    L.say("stand-in: warped to Cherrygrove's shore (7,13), facing the sea")
    game.world:warpToMapId("CHERRYGROVE_CITY", 7, 13, "right"); P.settle(game)
    L.U.wait(10)
    L.check(game.world.playerState ~= "surf", "on land (%s)", tostring(game.world.playerState))
  end
  faceWater()
  save.inventory.HM_SURF = nil
  local before = P.mark()
  L.U.tap(game, "a"); L.U.wait(30)
  L.check(not W.waiting(game.world) and game.world.playerState ~= "surf",
    "without HM Surf, A at the water does nothing")
  save.inventory.HM_SURF = 1
  L.say("stand-in: HM Surf in the bag")
  local asked, shotUsed
  P.input = function()
    local w = game.world
    if w.choicebox and not asked then
      asked = w.lastText
      local Strings = require("src.core.Strings")
      L.check(Strings("YES") == "Yes" and Strings("NO") == "No", "the box reads Yes and No")
      L.U.wait(20)
      P.shot(game, "surf-ask")
    end
    if not shotUsed and w.textbox and (w.lastText or ""):find("used", 1, true) then
      shotUsed = true
      L.U.wait(90)
      P.shot(game, "surf-used")
    end
  end
  L.U.tap(game, "a"); L.U.wait(4)
  local pages = P.through(game, "the shore")
  P.settle(game)
  L.check(asked ~= nil and asked:find("Want to Surf?", 1, true), "it asks to surf in Polished's words (%s)",
    tostring(asked and asked:gsub("\n", " ")))
  L.check(game.world.playerState == "surf", "and the Feraligatr surfs (%s)", tostring(game.world.playerState))
  P.shot(game, "surfing")

  local function framesPerTile(dir, b, tiles)
    local p = game.world.player
    local x0, y0 = p.cellX, p.cellY
    local marks, f = {}, 0
    game.input.state.b = b or false
    while #marks < (tiles or 4) and f < 400 do
      table.insert(game.input.pressQueue, dir)
      game.input.state[dir] = true
      coroutine.yield()
      f = f + 1
      if p.cellX ~= x0 or p.cellY ~= y0 then
        marks[#marks + 1] = f
        x0, y0 = p.cellX, p.cellY
      end
    end
    game.input.state[dir] = false
    game.input.state.b = false
    for i = #game.input.pressQueue, 1, -1 do game.input.pressQueue[i] = nil end
    P.settle(game)
    local d = {}
    for i = 2, #marks do d[#d + 1] = marks[i] - marks[i - 1] end
    return d
  end
  local surf = framesPerTile("right", false, 3)
  L.say("surfing: %s frames a tile", table.concat(surf, ", "))
  L.check(#surf >= 1 and surf[#surf] == 8, "surfing steps 8 frames a tile (the ROM: 8)")
  -- Back on land and in again, on the same map: no question.
  for _ = 1, 8 do
    if game.world.playerState ~= "surf" then break end
    framesPerTile("left", false, 1)
  end
  L.check(game.world.playerState ~= "surf", "back on land at (%d,%d)", game.world.player.cellX, game.world.player.cellY)
  for _ = 1, 4 do
    L.U.tap(game, "right"); L.U.wait(20); P.settle(game)
    if game.world.player.cellX >= 7 then break end
  end
  L.U.tap(game, "right"); L.U.wait(10); P.settle(game)
  L.say("at (%d,%d) facing the sea", game.world.player.cellX, game.world.player.cellY)
  asked = nil
  L.U.tap(game, "a"); L.U.wait(4)
  P.through(game, "the shore again")
  P.settle(game)
  L.check(asked == nil and game.world.playerState == "surf",
    "the second Surf on the map asks nothing (%s)", tostring(game.world.playerState))
  P.input = nil
  game.world.playerState = "normal"

  -- 3. The steps on land.
  L.say("stand-in: warped to Route 29's path (50,8)")
  game.world:warpToMapId("ROUTE_29", 50, 8, "left"); P.settle(game)
  local walk = framesPerTile("left", false, 3)
  local run = framesPerTile("right", true, 3)
  game.world.playerState = "bike"; save.onBike = true
  local bike = framesPerTile("left", false, 4)
  game.world.playerState = "normal"; save.onBike = false
  L.say("walking %s, running %s, the Bicycle %s", table.concat(walk, ","), table.concat(run, ","), table.concat(bike,
    ","))
  L.check(walk[#walk] == 16, "walking: 16 frames a tile")
  L.check(run[#run] == 8, "running with B: 8 frames a tile")
  L.check(bike[#bike] == 4, "the Bicycle: 4 frames a tile")

  -- 4. Flash on a dark map: A at anything asks.
  save.inventory.TM_FLASH = 1
  local amph = Mon.new(data, "AMPHAROS", 40)
  amph.moves = { mv("THUNDERBOLT") }
  save.party[#save.party + 1] = amph
  L.say("stand-in: TM Flash in the bag and an Ampharos (Thunderbolt) third; warped into Dark Cave (3,14)")
  game.world:warpToMapId("DARK_CAVE_VIOLET_ENTRANCE", 3, 14, "up"); P.settle(game)
  L.check(game.world:fieldContext().dark, "Dark Cave is dark")
  local flashAsk
  P.input = function()
    local w = game.world
    if w.choicebox and not flashAsk then
      flashAsk = w.lastText
      L.U.wait(20)
      P.shot(game, "flash-ask")
    end
  end
  L.U.tap(game, "a"); L.U.wait(4)
  P.through(game, "the dark")
  P.settle(game)
  P.input = nil
  L.check(flashAsk and flashAsk:find("pitch black", 1, true), "it asks to use Flash (%s)",
    tostring(flashAsk and flashAsk:gsub("\n", " ")))
  L.check(game.world.flashUsed, "and the cave is lit")
  P.shot(game, "flash-lit")

  -- 5. Rock Smash and Strength.
  local function objectWith(movement)
    for _, obj in ipairs(game.world.map.def.objects or {}) do
      if obj.polishedMovement == movement or obj.movement == movement then return obj end
    end
  end
  save.inventory.TM_ROCK_SMASH = 1
  L.say("stand-in: TM Rock Smash in the bag; warped to Route 40")
  game.world:warpToMapId("ROUTE_40", 14, 10, "down"); P.settle(game)
  local rock = objectWith("SPRITEMOVEDATA_SMASHABLE_ROCK")
  L.check(rock ~= nil, "Route 40 has a smashable rock (%s,%s)", tostring(rock and rock.x), tostring(rock and rock.y))
  local smash = P.talkAt(game, rock.x, rock.y, "the rock")
  L.say("the rock: %s", P.joined(smash):sub(1, 200))
  L.check(P.joined(smash):find("Brick", 1, true), "Polished's Rock Smash is Brick Break")
  L.check(P.npcAt(game.world, rock.x, rock.y) == nil, "the rock is smashed")

  L.say("stand-in: warped into Cianwood's Gym")
  game.world:warpToMapId("CIANWOOD_GYM", 12, 16, "up"); P.settle(game)
  -- The lowest of the gym's boulders, the one the entrance reaches.
  local boulder
  for _, obj in ipairs(game.world.map.def.objects or {}) do
    if obj.polishedMovement == "SPRITEMOVEDATA_STRENGTH_BOULDER" then
      L.say("  a boulder at (%s,%s)", tostring(obj.x), tostring(obj.y))
      if not boulder or obj.y > boulder.y then boulder = obj end
    end
  end
  L.check(boulder ~= nil, "the gym has a boulder (%s,%s)", tostring(boulder and boulder.x),
    tostring(boulder and boulder.y))
  local push = P.talkAt(game, boulder.x, boulder.y, "the boulder")
  L.say("the boulder: %s", P.joined(push):sub(1, 200))
  L.check(game.world.strengthActive, "Strength is on")
  L.check(P.joined(push):find("A Pokémon may be", 1, true) and P.joined(push):find("used\nStrength!", 1, true),
    "in Polished's words")

  -- 6. FREE HMS: a party of one Magikarp, the badges and the machines.
  freeHms(game, save, data, objectWith)
  -- 7. The Tree Mallet.
  treeMallet(game, save, data)
  L.pass("Polished's field moves: the menu's rows, Surf by an HM in the bag, the steps, Rock Smash, Strength, FREE HMS"
    .. " and the Tree Mallet")
end
