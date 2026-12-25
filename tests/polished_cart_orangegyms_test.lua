-- gpicart's Orange Island gyms (cart/runtime/OrangeGyms.lua, phase 15, PR 3):
-- the badges and Cissy's gate, the classes and parties, the new maps and
-- doors, the people and signs, the lines, the leader's scene.  With
-- POKEPORT_POLISHED_CACHE set, also against Polished's maps, collision,
-- learnsets (forms included), items and TMs.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local OrangeGyms = require("cart.runtime.OrangeGyms")
local D = OrangeGyms.data()

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the data

eq(#D.gyms, 4, "four gyms")
local order = {}
for _, g in ipairs(D.gyms) do order[#order + 1] = g.leader.name end
eq(table.concat(order, ","), "Rudy,Luana,Danny,Cissy", "in the map's order")
local levels = { { 52, 54, 54, 57 }, { 56, 58, 58, 60 }, { 60, 62, 63, 65 }, { 64, 66, 66, 69 } }
local tms = { "THUNDER_WAVE", "TOXIC", "VOLT_SWITCH", "EARTHQUAKE" }
for i, g in ipairs(D.gyms) do
  eq(#g.trainers, 3, g.key .. ": three trainers")
  eq(g.leader.tm, tms[i], g.key .. ": the TM")
  local lo, hi = levels[i][1], levels[i][2]
  for t, tr in ipairs(g.trainers) do
    for _, m in ipairs(tr.party) do
      ok(m.level >= lo and m.level <= hi, ("%s t%d: %s at %d in %d-%d"):format(g.key, t, m.species, m.level, lo, hi))
    end
    ok(tr.name and tr.sight and tr.sight > 0, g.key .. " t" .. t .. ": a name and a sight")
    for _, what in ipairs({ "seen", "win", "after" }) do
      local errs = OrangeGyms.lineErrors(g.trainerLines[t][what])
      eq(#errs, 0, ("%s t%d %s: 18 glyphs (%s)"):format(g.key, t, what, errs[1] or ""))
    end
  end
  local party = g.leader.party
  for _, m in ipairs(party) do
    ok(m.level >= levels[i][3] and m.level <= levels[i][4], ("%s: %s at %d"):format(g.key, m.species, m.level))
    ok(m.level <= party[#party].level, g.key .. ": the ace is the highest")
  end
  for what, line in pairs(g.lines) do
    local errs = OrangeGyms.lineErrors(line)
    eq(#errs, 0, ("%s %s: 18 glyphs (%s)"):format(g.key, what, errs[1] or ""))
  end
  if g.guide then eq(#OrangeGyms.lineErrors(g.guide), 0, g.key .. ": the guide's line") end
end
eq(D.gyms[1].leader.party[5].form, "ALOLAN_FORM", "Rudy's ace is the Alolan Exeggutor")
eq(D.gyms[1].leader.party[4].form, "GALARIAN_FORM", "and his Slowking the Galarian")
eq(D.gyms[3].leader.party[5].form, "HISUIAN_FORM", "Danny's Typhlosion the Hisuian")
for _, line in pairs(D.signs) do eq(#OrangeGyms.lineErrors(line), 0, "a sign's lines") end

-- Drake (docs/dev/orange-treasures-plan.md, PR 2): six at 70-73, the ace
-- last, two Ice trainers at 64-66, every line in 18 glyphs.
local C = D.champion
eq(#C.leader.party, 6, "Drake's six")
for _, m in ipairs(C.leader.party) do
  ok(m.level >= 70 and m.level <= 73 and m.level <= C.leader.party[6].level, "Drake: " .. m.species .. " at " .. m.level)
end
eq(#C.trainers, 2, "a Skier and a Boarder")
for t, tr in ipairs(C.trainers) do
  for _, m in ipairs(tr.party) do ok(m.level >= 64 and m.level <= 66, C.key .. " t" .. t .. ": " .. m.species) end
  for what, line in pairs(C.trainerLines[t]) do
    eq(#OrangeGyms.lineErrors(line), 0, ("drake t%d %s: 18 glyphs"):format(t, what))
  end
end
for what, line in pairs(C.lines) do
  local errs = OrangeGyms.lineErrors(line:gsub("{N}", "4"))
  eq(#errs, 0, ("drake %s: 18 glyphs (%s)"):format(what, errs[1] or ""))
end
eq(#OrangeGyms.lineErrors(C.received:gsub("{PLAYER}", "AAAAAAA")), 0, "the trophy's line with a long name")

-- ------------------------------------------------------------ the badges

local save = {}
eq(OrangeGyms.badgeCount(save), 0, "no badge on a new save")
local cissy = OrangeGyms.gym("cissy")
local okGate, others = OrangeGyms.admits(cissy, save)
ok(not okGate and others == 0, "Cissy refuses with none")
OrangeGyms.badges(save).rudy, save.gleamingOrangeBadges.luana = true, true
okGate, others = OrangeGyms.admits(cissy, save)
ok(not okGate and others == 2, "and with two")
save.gleamingOrangeBadges.danny = true
ok(OrangeGyms.admits(cissy, save), "and fights with the other three")
-- The other three take any order (gpicart, 2026-12-03): no badge asked.
for _, key in ipairs({ "rudy", "luana", "danny" }) do
  ok(OrangeGyms.admits(OrangeGyms.gym(key), {}), key .. " fights anyone")
  ok(not OrangeGyms.gym(key).needs, key .. " asks for no badge")
end
eq(OrangeGyms.badgeCount(save), 3, "three badges counted")

-- ------------------------------------------------------------ the classes

local trainers = { classes = {
  BROCK = { ai = { "AI_BASIC" }, dvs = { atk = 15 }, evs = 100, baseMoney = 99, items = { "FULL_HEAL" } },
  KUKUI = { pic = "kukui.png" }, VALERIE = { pic = "valerie.png" }, MARLON = { pic = "marlon.png" },
  CANDELA = { pic = "candela.png" }, PI = { pic = "pi.png" },
}, palettes = { KUKUI = { { 1, 2, 3 }, { 4, 5, 6 } } } }
for _, g in ipairs(OrangeGyms.all()) do
  for _, tr in ipairs(g.trainers) do
    trainers.classes[tr.class] = trainers.classes[tr.class] or { index = 50 + #g.trainers, trainers = { {}, {} } }
  end
end
eq(OrangeGyms.prepare(trainers), 5, "four leader classes and the champion's")
local rudy = trainers.classes.ORANGE_RUDY
ok(rudy and rudy.index == 0xEA and rudy.boss == true, "Rudy at $EA, a boss")
eq(rudy.pic, "kukui.png", "with Kukui's picture")
eq(rudy.evs, 100, "Brock's EVs")
eq(rudy.battleTheme, "Music_EliteFourBattleSM", "the islands' Sun and Moon song, the Elite Four's")
eq(trainers.palettes.ORANGE_RUDY, trainers.palettes.KUKUI, "and Kukui's palette")
eq(trainers.classes.ORANGE_CISSY.index, 0xED, "Cissy at $ED")
eq(rudy.trainers[1].party[5].formId, 2, "the form goes with the row")
local juggler = trainers.classes.JUGGLER
eq(#juggler.trainers, 3, "the Juggler's party after the class's own")
eq(juggler.trainers[3].name, "Fritz", "with his name")
eq(OrangeGyms.state.members.rudy[1].member, 3, "and its member number")
local drakeClass = trainers.classes.ORANGE_DRAKE
ok(drakeClass and drakeClass.index == 0xF1 and drakeClass.boss == true, "Drake at $F1, past Amelia's, a boss")
eq(drakeClass.name, "Champion", "the Champion's class name")
eq(drakeClass.pic, "pi.png", "with Pi's picture")
eq(drakeClass.trainers[1].party[1].species, "DITTO", "Ditto leads")
eq(drakeClass.trainers[1].party[6].species, "DRAGONITE", "Dragonite last")
local rl = {}
for _, m in ipairs(drakeClass.trainers[2].party) do rl[#rl + 1] = m.level end
eq(table.concat(rl, ","), "78,78,79,79,80,80", "the rematch at 78 to 80")
ok(OrangeGyms.state.members.drake[1] and OrangeGyms.state.members.drake[2], "the Skier's and the Boarder's parties")
OrangeGyms.prepare(trainers)
eq(#juggler.trainers, 3, "a second prepare adds nothing")

-- ------------------------------------------------------------ the maps

local function gymTemplate(id)
  return { id = id, group = 8, map = 5, width = 5, height = 8, blocks = {}, tileset = "TILESET_GYM",
    warps = { { x = 4, y = 15, destMap = "AZALEA_TOWN", destWarp = 5 }, { x = 5, y = 15, destMap = "AZALEA_TOWN", destWarp = 5 } },
    objects = { { index = 1 } }, bgEvents = { { x = 3, y = 13 } }, scripts = { "x" }, callbacks = { "y" } }
end
local maps = {
  AZALEA_GYM = gymTemplate("AZALEA_GYM"), VIOLET_GYM = gymTemplate("VIOLET_GYM"),
  SHAMOUTI_ISLAND = { id = "SHAMOUTI_ISLAND", group = 31, map = 1, landmark = 130, objects = {}, bgEvents = {},
    warps = { {}, {}, {}, {}, {}, { x = 9, y = 13, destMap = "SHAMOUTI_MERCHANT", destWarp = 1 } } },
  VALENCIA_ISLAND = { id = "VALENCIA_ISLAND", group = 33, map = 1, landmark = 142, objects = {}, tileset = "T",
    width = 14, blocks = {}, bgEvents = { { x = 13, y = 5 }, { x = 11, y = 5 } }, warps = { {}, {}, {} } },
  FIRE_ISLAND_ROOF = { objects = {} }, LIGHTNING_ISLAND_ROOF = { objects = {} }, ICE_ISLAND_ROOF = { objects = {} },
}
for i = 1, 14 * 12 do maps.VALENCIA_ISLAND.blocks[i] = 0 end
maps.VALENCIA_ISLAND.blocks[2 * 14 + 6 + 1] = 27
local tilesets = { T = { collision = {} } }
for i = 1, 40 do tilesets.T.collision[i] = { 7, 7, 7, 7 } end
local scripts, text = {}, {}
local added = OrangeGyms.install(maps, scripts, text, { SPRITE_KUKUI = { index = 69 } }, tilesets)
eq(added, 4 * 4 + 2 + 3, "four leaders, twelve trainers, two guides, Drake and his two")
local sg = maps.SHAMOUTI_GYM
ok(sg and sg.group == 31 and sg.map == 40 and sg.landmark == 130, "Shamouti's gym: a new map on the island's landmark")
eq(sg.source, "cart:AZALEA_GYM", "on Azalea Gym's tileset")
ok(sg.width == 7 and sg.height == 10 and #sg.blocks == 70, "but blocks of its own, 7 by 10")
ok(sg.warps[1].destMap == "SHAMOUTI_ISLAND" and sg.warps[1].destWarp == 6, "its doors lead back out")
ok(#sg.warps == 2 and sg.warps[1].x == 6 and sg.warps[2].x == 7 and sg.warps[2].y == 19
  and sg.warps[2].destMap == "SHAMOUTI_ISLAND", "from the door's two cells")
local function cell(def, x, y) return def.blocks[math.floor(y / 2) * def.width + math.floor(x / 2) + 1] end
eq(cell(sg, 6, 19), 0x6f, "the door's block under the warps")
local rudyGuide
for _, o in ipairs(sg.objects) do if o.cartOrange == "rudy:guide" then rudyGuide = o end end
ok(rudyGuide and rudyGuide.x == 9 and rudyGuide.y == 18, "the guide by the door")
-- Every trainer and Rudy stand on the walkway ($4e) or his platform ($40,
-- $41), and every cell a trainer sees is walkway too.
local function onWalk(x, y) local b = cell(sg, x, y); return b == 0x4e or b == 0x40 or b == 0x41 end
for _, o in ipairs(sg.objects) do
  ok(onWalk(o.x, o.y), ("%s stands on the walkway (%d,%d)"):format(tostring(o.cartOrange), o.x, o.y))
end
for _, t in ipairs(OrangeGyms.gym("rudy").trainers) do
  local d = ({ right = { 1, 0 }, left = { -1, 0 }, up = { 0, -1 }, down = { 0, 1 } })[t.facing]
  for k = 1, t.sight do
    ok(onWalk(t.at[1] + d[1] * k, t.at[2] + d[2] * k), t.name .. " sees along the walkway")
  end
end
ok(#sg.callbacks == 0 and #sg.scripts == 0, "none of Azalea's scripts")
eq(maps.SHAMOUTI_ISLAND.warps[6].destMap, "SHAMOUTI_GYM", "the Merchant's door leads in")
eq(maps.AZALEA_GYM.objects[1].index, 1, "Azalea Gym itself untouched")
local vg = maps.VALENCIA_GYM
eq(#maps.VALENCIA_ISLAND.warps, 4, "Valencia gets a door")
ok(maps.VALENCIA_ISLAND.warps[4].x == 13 and maps.VALENCIA_ISLAND.warps[4].destMap == "VALENCIA_GYM", "at (13,5)")
eq(vg.warps[1].destWarp, 4, "and the gym leads back to it")
eq(tilesets.T.collision[28][4], OrangeGyms.COLL_DOOR, "the door's block walks in")
local locked = false
for _, b in ipairs(maps.VALENCIA_ISLAND.bgEvents) do if b.x == 13 and b.y == 5 then locked = true end end
ok(not locked, "the locked sign is gone")
local leader = sg.objects[1]
ok(leader.x == 6 and leader.y == 3 and leader.spriteId == 69, "Rudy on his platform, Kukui's sprite")
local t1 = sg.objects[2]
ok(t1.type == "OBJECTTYPE_GENERICTRAINER" and t1.trainer.event == D.FIRST_EVENT, "a map trainer with the cart's event")
eq(t1.trainer.seenText, "cart:orange:rudy:t1:seen", "and his lines")
ok(t1.trainer.member ~= nil and t1.trainer.class ~= nil, "the struct in the engine's shape (class, member)")
ok(text["cart:orange:rudy:t1:seen"] and text["cart:orange:rudy:received"]:find("Spike Shell", 1, true),
  "the lines in the text table")
ok(text["cart:orange:rudy:statue:won"]:find("SHAMOUTI GYM", 1, true), "the statue names the gym")
ok(scripts["cart:orange:rudy:leader"][1].op == OrangeGyms.OP, "Rudy's scene")
ok(scripts["cart:orange:rudy:t1:afterscript"][1].text == "cart:orange:rudy:t1:after",
  "a trainer's line after the battle")
eq(#maps.FIRE_ISLAND_ROOF.objects, 4, "Danny and three trainers on the roof")
local ice = maps.ICE_ISLAND_ROOF.objects
ok(#ice == 3 and ice[1].x == 6 and ice[1].y == 1 and ice[1].sprite == "SPRITE_PI", "Drake at (6,1) in Pi's sprite")
ok(ice[2].trainer.event == D.FIRST_EVENT + 12 and ice[3].trainer.event == D.FIRST_EVENT + 13,
  "his trainers' events after the gyms' (4012, 4013)")
ok(ice[2].x == 7 and ice[2].y == 6 and ice[3].x == 8 and ice[3].y == 8, "the Skier at (7,6), the Boarder at (8,8)")
ok(text["cart:orange:drake:received"]:find("trophy", 1, true), "the trophy's line")
ok(text["cart:orange:drake:statue:won"] == nil, "no statue for Drake")
eq(OrangeGyms.install(maps, scripts, text, {}, tilesets), 0, "installed once")

-- ------------------------------------------------------------ the scene

local function scene(gym, save2)
  local ops = {}
  local env = { save = save2, text = {}, aborted = function() return false end, setEvent = function(n) ops[#ops + 1] = "event" .. n end,
    classIndex = function() return 0xEA end, machine = function() return 72 end, badgeSfx = 9 }
  local result = OrangeGyms.leaderScene(gym, function(op, row) ops[#ops + 1] = op; if op == "verbosegivetmhm" then ops[#ops + 1] = "tm" .. row.args[1] end end, env)
  return result, table.concat(ops, ","), env
end
local r, ops, env = scene(cissy, {})
eq(r, "refused", "Cissy refuses a new save")
ok(env.text["cart:orange:cissy:refuse:0"]:find("Only 0 Orange", 1, true), "Only 0 Orange Badges?")
local s2 = {}
r, ops = scene(OrangeGyms.gym("rudy"), s2)
eq(r, "won", "Rudy beaten")
ok(OrangeGyms.hasBadge(s2, "rudy"), "the badge on the save")
ok(ops:find("startbattle", 1, true) and ops:find("event4000", 1, true) and ops:find("tm72", 1, true)
  and ops:find("playsound", 1, true), "battle, trainers beaten, badge SFX and the TM (" .. ops .. ")")
r = scene(OrangeGyms.gym("rudy"), s2)
eq(r, "after", "a second talk is his line after")

-- Drake: the four badges, then the trophy and the prize.
local drake = OrangeGyms.gym("drake")
ok(drake and drake.champion, "Drake is found by his key")
eq(OrangeGyms.badgeCount({ gleamingOrangeChampion = true }), 0, "the champion is no badge")
local s3 = { gleamingOrangeBadges = { rudy = true, luana = true, danny = true } }
r, ops, env = scene(drake, s3)
eq(r, "refused", "Drake refuses three badges")
ok(env.text["cart:orange:drake:refuse:3"]:find("You have 3", 1, true), "naming how many")
s3.gleamingOrangeBadges.cissy = true
local gave = {}
r, ops = (function()
  local list = {}
  local e = { save = s3, text = {}, aborted = function() return false end,
    setEvent = function(n) list[#list + 1] = "event" .. n end, classIndex = function() return 0xF1 end,
    machine = function() return 72 end, badgeSfx = 9,
    giveItem = function(id, q) gave[#gave + 1] = id .. "x" .. q end }
  local res = OrangeGyms.leaderScene(drake, function(op) list[#list + 1] = op end, e)
  return res, table.concat(list, ",")
end)()
eq(r, "champion", "Drake beaten")
ok(OrangeGyms.isChampion(s3), "the champion's mark on the save")
eq(OrangeGyms.badgeCount(s3), 4, "still four badges")
ok(ops:find("event4012", 1, true) and ops:find("event4013", 1, true), "his two trainers beaten (" .. ops .. ")")
ok(not ops:find("verbosegivetmhm", 1, true), "no TM")
eq(gave[1], "MAX_REVIVEx3", "three Max Revives")
eq(require("cart.runtime.Records").compute2(s3).drake, true, "RECORDS 2's Drake")
r = scene(drake, s3)
eq(r, "after", "then his line after, before Red")
s3.gleamingRedBeaten = true
r, ops = scene(drake, s3)
eq(r, "rematch", "after Red, the daily rematch")
ok(ops:find("loadtrainer", 1, true), "his second team")
eq(scene(drake, s3), "tomorrow", "once a day")

-- ------------------------------------------------------------ the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua")
if f then
  f:close()
  local P = dofile(root .. "/data/generated/pokemon.lua")
  local I = dofile(root .. "/data/generated/items.lua")
  local M = dofile(root .. "/data/generated/maps.lua")
  local T = dofile(root .. "/data/generated/tilesets.lua")
  local TR = dofile(root .. "/data/generated/trainers.lua")
  local Map = require("src.world.gen2.Map")
  local function pre(sp)
    for k, d in pairs(P) do
      if type(d) == "table" and d.evolutions then
        for _, e in ipairs(d.evolutions) do if e.into == sp then return k end end
      end
    end
  end
  -- Legal under Polished's lists (MOVESETS POLISHED) ...
  local function romLegal(sp, form, move, level)
    local rec = form and P[sp].forms and P[sp].forms[form] or P[sp]
    local function inRec(d)
      for _, m in ipairs(d.levelMoves or {}) do if m.move == move and m.level <= level then return true end end
      for _, m in ipairs(d.eggMoves or {}) do if m == move then return true end end
      for _, m in ipairs(d.tmhm or {}) do if m == move then return true end end
      for _, m in ipairs(d.tutorMoves or {}) do if m == move then return true end end
      return d.evolutionMove == move
    end
    if inRec(rec) then return true end
    local s = pre(sp)
    while s do
      local d = form and P[s].forms and P[s].forms[form] or P[s]
      if inRec(d) or inRec(P[s]) then return true end
      s = pre(s)
    end
    return false
  end
  -- ... or under the cart's (MOVESETS GLEAMING, the default: its level-up
  -- lists and its TM, tutor and egg lists, a regional form its own), as the
  -- bosses' sets are checked (tools/boss_legal.lua).  Drake's Weavile has
  -- Low Kick from the cart's egg list.
  local MV = dofile(root .. "/data/generated/moves.lua")
  require("cart.runtime.NewMoves").extend(MV)
  local Legal = require("tools.boss_legal").new(P, MV)
  local function legal(sp, form, move, level)
    return romLegal(sp, form, move, level) or Legal.how(sp, move, level, form) ~= nil
  end
  for _, g in ipairs(OrangeGyms.all()) do
    local all = { g.leader }
    for _, tr in ipairs(g.trainers) do all[#all + 1] = tr end
    for _, who in ipairs(all) do
      for _, m in ipairs(who.party) do
        ok(P[m.species] ~= nil, "a species of the ROM: " .. m.species)
        if m.form then ok(P[m.species].forms and P[m.species].forms[m.form], m.species .. ": the form " .. m.form) end
        for _, move in ipairs(m.moves) do
          -- Smeargle gets every move through Sketch.
          ok(m.species == "SMEARGLE" or legal(m.species, m.form, move, m.level),
            ("%s: %s %d learns %s"):format(g.key, m.species, m.level, move))
        end
        if m.item then ok(I[m.item] ~= nil, "an item of the ROM: " .. m.item) end
      end
      if who.class then ok(TR.classes[who.class] or who.class:find("^ORANGE_"), "a class of the ROM: " .. who.class) end
    end
    if g.leader.tm then ok(OrangeGyms.machineFor(I.machines, g.leader.tm) ~= nil, g.key .. ": the TM " .. g.leader.tm) end
    if g.prize then ok(I[g.prize.item] ~= nil, g.key .. ": the prize " .. g.prize.item) end
    ok(TR.classes[g.leader.pic] and TR.classes[g.leader.pic].pic, g.key .. ": the picture of " .. g.leader.pic)
  end
  -- The people on floor cells of the real maps, none on a warp, the doors.
  local maps2 = {}
  for k, v in pairs(M) do maps2[k] = v end
  local tilesets2 = {}
  for k, v in pairs(T) do tilesets2[k] = OrangeGyms.deepcopy(v) end
  -- The cart's own blocks (Shamouti Gym's walkway and statues) go in as
  -- Convert puts them in.
  require("cart.runtime.Tilesets").addBlocks(tilesets2)
  OrangeGyms.state.objects = nil
  maps2.VALENCIA_ISLAND = OrangeGyms.deepcopy(M.VALENCIA_ISLAND)
  maps2.SHAMOUTI_ISLAND = OrangeGyms.deepcopy(M.SHAMOUTI_ISLAND)
  maps2.FIRE_ISLAND_ROOF = OrangeGyms.deepcopy(M.FIRE_ISLAND_ROOF)
  maps2.LIGHTNING_ISLAND_ROOF = OrangeGyms.deepcopy(M.LIGHTNING_ISLAND_ROOF)
  maps2.ICE_ISLAND_ROOF = OrangeGyms.deepcopy(M.ICE_ISLAND_ROOF)
  OrangeGyms.install(maps2, {}, {}, {}, tilesets2)
  -- The shrines' guardians too: they stand on the leaders' roofs.
  require("cart.runtime.OrangeTreasures").install(maps2, {}, {}, {}, OrangeGyms.object)
  for _, id in ipairs({ "SHAMOUTI_GYM", "VALENCIA_GYM", "FIRE_ISLAND_ROOF", "LIGHTNING_ISLAND_ROOF", "ICE_ISLAND_ROOF" }) do
    local def = maps2[id]
    local ts = tilesets2[def.tileset]
    local warps = {}
    for _, w in ipairs(def.warps or {}) do warps[w.x .. "," .. w.y] = true end
    local cells = {}
    for _, o in ipairs(def.objects) do
      if o.cartOrange then
        ok(Map.defIsWalkableCell(def, ts, o.x, o.y), ("%s: %s on a floor cell (%d,%d)"):format(id, o.cartOrange, o.x, o.y))
        ok(not warps[o.x .. "," .. o.y], id .. ": " .. o.cartOrange .. " off the warps")
        ok(not cells[o.x .. "," .. o.y], id .. ": one person a cell")
        cells[o.x .. "," .. o.y] = true
      end
    end
  end
  -- No trainer walks into a spot that shuts the way: wherever on his sight
  -- line the player is seen, with him then next to the player for good, the
  -- player still reaches the leader and a way out.
  local DIR = { down = { 0, 1 }, up = { 0, -1 }, left = { -1, 0 }, right = { 1, 0 } }
  for _, g in ipairs(OrangeGyms.all()) do
    local id = g.map and g.map.id or g.island
    local def = maps2[id]
    local ts = tilesets2[def.tileset]
    local function floor(x, y)
      return x >= 0 and y >= 0 and x < def.width * 2 and y < def.height * 2 and Map.defIsWalkableCell(def, ts, x, y)
    end
    local warpAt = {}
    for _, w in ipairs(def.warps) do warpAt[w.x .. "," .. w.y] = true end
    -- A warp cell is a way out, not a way through: stepping on it leaves.
    local function reach(from, blocked)
      local seen, queue, head = { [from[1] .. "," .. from[2]] = true }, { from }, 1
      while queue[head] do
        local c = queue[head]; head = head + 1
        for _, d in pairs(DIR) do
          local nx, ny = c[1] + d[1], c[2] + d[2]
          local k = nx .. "," .. ny
          if not seen[k] and not blocked[k] and floor(nx, ny) then
            seen[k] = true
            if not warpAt[k] then queue[#queue + 1] = { nx, ny } end
          end
        end
      end
      return seen
    end
    local function people(moved, to)
      local blocked = {}
      for _, o in ipairs(def.objects) do
        if o ~= moved then blocked[o.x .. "," .. o.y] = true end
      end
      if to then blocked[to[1] .. "," .. to[2]] = true end
      return blocked
    end
    local lx, ly = g.leader.at[1], g.leader.at[2]
    local function atLeader(seen)
      for _, d in pairs(DIR) do if seen[(lx + d[1]) .. "," .. (ly + d[2])] then return true end end
      return false
    end
    local function atExit(seen)
      for k in pairs(warpAt) do if seen[k] then return true end end
      return false
    end
    local entry = def.warps[1]
    local open = reach({ entry.x, entry.y }, people())
    ok(atLeader(open), g.key .. ": the leader reached from the way in")
    for _, o in ipairs(def.objects) do
      if o.trainer and o.cartOrange then
        local face = tostring(o.polishedMovement):match("STANDING_(%u+)$") or "DOWN"
        local d = DIR[face:lower()]
        for n = 1, o.sight or 0 do
          local px, py = o.x + d[1] * n, o.y + d[2] * n
          if not floor(px, py) or people(o)[px .. "," .. py] then break end
          if open[px .. "," .. py] then
            local seen = reach({ px, py }, people(o, { px - d[1], py - d[2] }))
            ok(atLeader(seen) and atExit(seen), ("%s: %s seeing the player at (%d,%d) shuts no way"):format(
              g.key, o.cartOrange, px, py))
          end
        end
      end
    end
  end
  local v = maps2.VALENCIA_ISLAND
  ok(Map.defIsWalkableCell(v, tilesets2[v.tileset], 13, 5), "Valencia's door walks in on the real collision")
  ok(Map.defIsWalkableCell(maps2.SHAMOUTI_ISLAND, tilesets2.TILESET_SHAMOUTI_ISLAND, 9, 13), "Shamouti's door too")
else
  print("(no POKEPORT_POLISHED_CACHE: the ROM's data is not checked)")
end


-- ------------------------------------------------------------ Fire Island's shortcut
do
  local function cave()
    local warps = {}
    for i = 1, 14 do warps[i] = { x = 0, y = i, destMap = "FIRE_ISLAND", destWarp = i } end
    warps[9] = { x = 9, y = 19, destMap = "FIRE_ISLAND", destWarp = 10 }
    warps[12] = { x = 17, y = 23, destMap = "FIRE_ISLAND", destWarp = 11 }
    return { FIRE_ISLAND = { warps = warps } }
  end
  local maps3 = cave()
  ok(OrangeGyms.shortenFireCave(maps3), "Fire Island's cave shortened")
  eq(maps3.FIRE_ISLAND.warps[9].destWarp, 12, "(9,19) leads to (17,23), beside the roof's way out")
  eq(maps3.FIRE_ISLAND.warps[12].destWarp, 11, "(17,23) still leads back into the maze")
  local other = cave()
  other.FIRE_ISLAND.warps[9].x = 8
  ok(not OrangeGyms.shortenFireCave(other), "a cave of other cells is left alone")
  eq(other.FIRE_ISLAND.warps[9].destWarp, 10, "untouched")
  ok(not OrangeGyms.shortenFireCave({}), "no cave, no change")
end

print(("polished_cart_orangegyms_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end

