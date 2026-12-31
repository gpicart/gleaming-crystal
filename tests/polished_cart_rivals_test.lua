-- gpicart's extra rivals (cart/runtime/Rivals.lua, phase 15): the active
-- battle rule, the walks, the lines, the class records and Cap's data.
-- With POKEPORT_POLISHED_CACHE set, the parties are also checked against
-- Polished's learnsets and items.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Rivals = require("cart.runtime.Rivals")
local Cap = require("cart.runtime.rivals.Cap")
local Laser = require("cart.runtime.rivals.Laser")

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the rule

local function envWith(events, won, badges)
  return {
    event = function(n) return events[n] and true or false end,
    badge = function(name) return badges and badges[name] and true or false end,
    won = function(r, n) return won[r.key .. n] and true or false end,
  }
end

local cap = Rivals.byKey("cap")
ok(cap == Cap, "Cap is the first rival")
local events, won = {}, {}
local env = envWith(events, won)
local function activeList()
  local out = {}
  for n = 1, #cap.battles do if Rivals.active(cap, n, env) then out[#out + 1] = n end end
  return table.concat(out, ",")
end
local function owed() return Rivals.owed(cap, env) end
eq(activeList(), "1", "a new game: the gate's battle only")
eq(owed(), nil, "and nothing owed")
events[740] = true
eq(activeList(), "", "Falkner beaten without meeting him: the gate's battle lapses")
eq(owed(), 1, "and is owed (rival-phone-plan.md: no battle skipped)")
events[742] = true
eq(activeList(), "", "Whitney beaten: nothing opens while the gate's battle is owed")
won.cap1 = true
eq(owed(), nil, "the gate's battle caught up: nothing owed")
eq(activeList(), "2", "Whitney beaten: Route 36 first, the Lighthouse waits for it")
won.cap3 = true
eq(activeList(), "", "the Lighthouse fought first (a save from before the order): Route 36 is gone")
eq(owed(), nil, "and not owed, a later battle being fought")
won.cap3 = nil
events[743] = true
eq(activeList(), "", "Morty beaten: Route 36 lapses, and the Lighthouse waits for it")
eq(owed(), 2, "Route 36 is owed")
won.cap2 = true
eq(activeList(), "3", "Route 36 caught up: the Lighthouse")
events[38] = true
eq(activeList(), "", "Jasmine back at her gym: the Lighthouse lapses")
eq(owed(), 3, "and is owed")
won.cap3 = true
events[746] = true
eq(activeList(), "4", "Pryce beaten: Mahogany")
events[747] = true
eq(activeList(), "", "Clair beaten with Mahogany not fought: Route 26 waits for it")
eq(owed(), 4, "Mahogany owed")
won.cap4 = true
eq(activeList(), "5", "Clair beaten: Route 26")
events[73] = true
eq(owed(), 5, "the Elite Four beaten with Route 26 not fought: owed")
eq(activeList(), "", "and Vermilion waits for it")
won.cap5 = true
eq(activeList(), "6", "the Elite Four beaten: Vermilion")
won.cap6 = true
eq(activeList(), "", "and none after the last")
eq(owed(), nil, "nothing owed: the last battle has no lapse")
-- The latest only: a save past several moments owes the last one missed.
local several = envWith({ [740] = true, [742] = true, [743] = true, [38] = true }, {})
eq(Rivals.owed(cap, several), 3, "several missed: the latest is owed")
ok(not Rivals.pending(cap, 1, envWith({ [740] = true }, { cap3 = true })),
  "a later battle fought: the gate's is not pending")
eq(Rivals.owed(cap, envWith({ [740] = true, [742] = true, [743] = true }, { cap2 = true })), nil,
  "a later battle fought: nothing earlier owed")

local story = { [740] = true, [742] = true, [743] = true, [38] = true, [746] = true, [747] = true, [73] = true }
local r, n = Rivals.triggerAt("VERMILION_CITY", 18, 26,
  envWith(story, { cap1 = true, cap2 = true, cap3 = true, cap4 = true, cap5 = true }))
ok(r == cap and n == 6, "Vermilion's dock cell triggers battle 6")
r = Rivals.triggerAt("VERMILION_CITY", 18, 26, envWith({}, {}))
eq(r, nil, "but not before the Elite Four")
r, n = Rivals.triggerAt("ROUTE_31_VIOLET_GATE", 4, 5, envWith({}, {}))
eq(n, 1, "the gate's corridor triggers battle 1")

local save = {}
ok(not Rivals.won(save, cap, 1), "a new save has no flag")
Rivals.setWon(save, cap, 1)
ok(Rivals.won(save, cap, 1) and save.gleamingRivals.cap[1] == true, "the flag goes in save.gleamingRivals")

-- ------------------------------------------------------------ the walks

local walls = { ["2,1"] = true, ["2,2"] = true }
local function free(x, y) return x >= 0 and y >= 0 and x < 6 and y < 6 and not walls[x .. "," .. y] end
local dirs, stop = Rivals.path({ 0, 1 }, Rivals.neighbours({ 4, 1 }, { 0, 1 }), free)
ok(dirs ~= nil, "a walk round a wall")
eq(stop and (stop[1] .. "," .. stop[2]), "3,1", "it stops next to the player, on the side facing him")
eq(dirs and #dirs, 5, "by a shortest path")
dirs = Rivals.path({ 3, 1 }, Rivals.neighbours({ 4, 1 }, { 3, 1 }), free)
eq(dirs and #dirs, 0, "already next to the player: no steps")
eq(Rivals.path({ 0, 0 }, { { 5, 5 } }, function() return false end), nil, "walled in: no walk")
local b = Rivals.bytes({ "down", "left", "right", "up" })
eq(table.concat(b, ","), "12,14,15,13,71", "Crystal's step bytes and step_end")
eq(Rivals.facing({ 2, 2 }, { 2, 3 }), "down", "facing down")
eq(Rivals.facing({ 2, 2 }, { 1, 2 }), "left", "facing left")

-- ------------------------------------------------------------ the data

eq(Cap.index, Rivals.FIRST_INDEX, "Cap's class index is $E8")
eq(#Cap.battles, 6, "six battles")
eq(#Cap.lines, 6, "six sets of lines")
for i, bt in ipairs(Cap.battles) do
  local party = bt.party
  eq(party[#party].species:match("SQUIRTLE") or party[#party].species:match("WARTORTLE")
    or party[#party].species:match("BLASTOISE") and "ok", party[#party].species:match("SQUIRTLE")
    or party[#party].species:match("WARTORTLE") or party[#party].species:match("BLASTOISE") and "ok",
    "battle " .. i .. ": the starter line is last")
  ok(party[#party].level >= party[1].level, "battle " .. i .. ": the ace is the highest")
  if i >= 4 then
    for _, m in ipairs(party) do ok(m.item ~= nil, ("battle %d: %s holds an item"):format(i, m.species)) end
  end
  for _, which in ipairs({ "before", "win", "loss", "after", "afterLoss" }) do
    local errs = Rivals.lineErrors(Cap.lines[i][which] or "")
    eq(#errs, 0, ("battle %d %s: lines of 18 glyphs (%s)"):format(i, which, errs[1] or ""))
  end
  ok(#bt.triggers > 0 and bt.leave and bt.at, "battle " .. i .. ": cells")
  for _, cell in ipairs(bt.triggers) do
    ok(not (cell[1] == bt.at[1] and cell[2] == bt.at[2]), "battle " .. i .. ": no trigger under Cap")
  end
end
eq(Cap.battles[1].canLose, true, "the first battle can be lost")
eq(Cap.battles[2].canLose, nil, "the others cannot")
eq(Cap.battles[2].party[1].species, "KADABRA", "Route 36's Kadabra (gpicart, 07:07)")
eq(Cap.battles[4].party[1].species, "VAPOREON", "Vaporeon from battle 4 (gpicart, 2026-11-26: for Blissey)")
for i = 3, 6 do
  local v
  for _, m in ipairs(Cap.battles[i].party) do if m.species == "VAPOREON" then v = m end end
  v = v or {}
  ok(v.species == "VAPOREON" and v.abilitySlot == 2 and v.nature ~= nil,
    "Cap battle " .. i .. ": Vaporeon with Drizzle (slot 2, the nature carries it)")
end
local final = {}
for _, m in ipairs(Cap.battles[6].party) do final[#final + 1] = m.species end
eq(table.concat(final, ","), "VAPOREON,DRAGONITE,SCIZOR,ALAKAZAM,AMPHAROS,BLASTOISE", "gpicart's final team")
-- Six from Ecruteak on (gpicart, 2026-11-18): the Lighthouse, Mahogany and
-- after; Route 36 comes before Ecruteak.
eq(#Cap.battles[2].party, 3, "Route 36: three, before Ecruteak")
for i = 3, 6 do eq(#Cap.battles[i].party, 6, "Cap battle " .. i .. ": six") end
for i = 2, 5 do eq(#Laser.battles[i].party, 6, "Laser battle " .. i .. ": six") end
eq(#Rivals.lineErrors("123456789012345678\n1234567890123456789"), 1, "a 19-glyph line is caught")
eq(#Rivals.lineErrors("Pokémon é………"), 0, "a multibyte glyph counts once")

-- ------------------------------------------------------------ Laser

ok(Rivals.byKey("laser") == Laser, "Laser is the second rival")
eq(Laser.index, Rivals.FIRST_INDEX + 1, "Laser's class index is $E9")
eq(#Laser.battles, 5, "five battles")
eq(#Laser.lines, 5, "five sets of lines")
local lev, lwon, lbadges = {}, {}, {}
local lenv = envWith(lev, lwon, lbadges)
local function laserActive()
  local out = {}
  for n5 = 1, #Laser.battles do if Rivals.active(Laser, n5, lenv) then out[#out + 1] = n5 end end
  return table.concat(out, ",")
end
eq(laserActive(), "1", "a new game: Route 33's battle")
lev[740], lev[742] = true, true
eq(laserActive(), "1", "Route 33 stays open past Falkner and Whitney")
lev[743] = true
eq(laserActive(), "", "Morty beaten with Route 33 not fought: it is owed, the lighthouse waits")
eq(Rivals.owed(Laser, lenv), 1, "Route 33 owed")
lwon.laser1 = true
eq(laserActive(), "2", "Morty beaten: the lighthouse")
lwon.laser2 = true
lev[745] = true
eq(laserActive(), "3", "Chuck beaten: the Cliff Cave")
lev[747] = true
eq(laserActive(), "3", "Clair beaten but the badge not given yet: still the Cliff Cave")
lwon.laser3 = true
lbadges.RISING = true
eq(laserActive(), "4", "the Rising Badge: Blackthorn")
lwon.laser4 = true
lev[73] = true
eq(laserActive(), "5", "the Elite Four beaten: Lavender")
lwon.laser5 = true
eq(laserActive(), "", "and none after the last")
ok(Laser.walkUp == true, "he walks up from off screen")
eq(Laser.music.encounter, "Music_GleamingLaserEncounter", "his own encounter song")
eq(Laser.music.battle, "Music_GleamingLaserBattle", "and his own battle song")
eq(Laser.trainerName, "Laser", "his name, without the accent the font does not draw")
eq(Laser.palette[2][1] .. "," .. Laser.palette[2][2] .. "," .. Laser.palette[2][3], "132,49,181",
  "the jacket in purple (RGB555 16,6,22)")
local laserTeams = {
  "CHARMANDER,GASTLY",
  -- Six from Ecruteak on (gpicart, 2026-11-18).
  "UMBREON,DRATINI,LARVITAR,CROCONAW,CHARMELEON,HAUNTER",
  "UMBREON,CROCONAW,PUPITAR,DRAGONAIR,CHARMELEON,HAUNTER",
  "UMBREON,TYRANITAR,DRAGONITE,FERALIGATR,CHARIZARD,GENGAR",
  "UMBREON,FERALIGATR,TYRANITAR,DRAGONITE,CHARIZARD,GENGAR",
}
local laserItems = {
  [4] = "LEFTOVERS,HARD_STONE,DRAGON_FANG,MYSTIC_WATER,CHARCOAL,SPELL_TAG",
  [5] = "LEFTOVERS,MYSTIC_WATER,HARD_STONE,SITRUS_BERRY,CHARCOAL,LIFE_ORB",
}
for i, bt in ipairs(Laser.battles) do
  local names, items = {}, {}
  for _, m in ipairs(bt.party) do names[#names + 1] = m.species; items[#items + 1] = m.item or "-" end
  eq(table.concat(names, ","), laserTeams[i], "Laser battle " .. i .. ": gpicart's team")
  if laserItems[i] then eq(table.concat(items, ","), laserItems[i], "Laser battle " .. i .. ": the items") end
  local ace = bt.party[#bt.party]
  ok(ace.species:match("GASTLY") or ace.species:match("HAUNTER") or ace.species:match("GENGAR"),
    "Laser battle " .. i .. ": the Gastly line is last")
  for _, m in ipairs(bt.party) do
    ok(m.level <= ace.level, ("Laser battle %d: %s not above the ace"):format(i, m.species))
  end
  for _, which in ipairs({ "before", "win", "loss", "after", "afterLoss" }) do
    local errs = Rivals.lineErrors(Laser.lines[i][which] or "")
    eq(#errs, 0, ("Laser battle %d %s: lines of 18 glyphs (%s)"):format(i, which, errs[1] or ""))
  end
end
eq(#Rivals.lineErrors(Laser.lines[1].loss), 0, "Laser's loss line")
for i, set in ipairs(Laser.lines) do
  for which, line in pairs(set) do
    ok(not line:find("\195\161", 1, true), ("Laser battle %d %s: no á, the font draws it blank"):format(i, which))
  end
end
eq(Laser.battles[1].canLose, true, "Laser's first battle can be lost")
ok(Laser.battles[4].when.badge == "RISING", "Blackthorn waits for the badge, not Clair's flag")

local RivalSongs = require("cart.runtime.audio.RivalSongs")
-- Every rival who walks up waits three or more steps from his triggers.
for _, rival in ipairs(Rivals.list()) do
  ok(rival.walkUp == true, rival.key .. " walks up")
  local own = RivalSongs[rival.class]
  eq(rival.music.encounter, own.encounter, rival.key .. ": his own encounter song as he comes")
  eq(rival.music.departure, own.encounter, rival.key .. ": and as he leaves")
  eq(rival.music.battle, own.battle, rival.key .. ": his own battle song")
  eq(rival.music.summit, own.champion, rival.key .. ": and his full team's")
  for i in ipairs(rival.battles) do
    for _, p in ipairs(Rivals.places(rival, i)) do
      local bt = p[1]
      for _, cell in ipairs(bt.triggers) do
        local d = math.abs(cell[1] - bt.at[1]) + math.abs(cell[2] - bt.at[2])
        ok(d >= 3, ("%s battle %d: he waits 3 or more steps from (%d,%d)"):format(rival.key, i, cell[1], cell[2]))
      end
    end
  end
end

-- No map holds two places of one rival; two rivals on one map (Route 26:
-- Cap's last battle before the League and Laser's Blackthorn one) stand
-- and trigger on cells of their own, ten or more steps apart.
local placesOn = {}
for _, rival in ipairs(Rivals.list()) do
  local mine = {}
  for n4 in ipairs(rival.battles) do
    for _, p in ipairs(Rivals.places(rival, n4)) do
      local bt = p[1]
      ok(not mine[bt.map], ("%s %d: %s holds one place of his"):format(rival.key, n4, bt.map))
      mine[bt.map] = true
      for _, other in ipairs(placesOn[bt.map] or {}) do
        for _, a in ipairs(bt.triggers) do
          for _, b2 in ipairs(other.triggers) do
            ok(math.abs(a[1] - b2[1]) + math.abs(a[2] - b2[2]) >= 10,
              ("%s %d on %s: his trigger (%d,%d) is apart from the other rival's"):format(rival.key, n4, bt.map, a[1], a[2]))
          end
        end
      end
      placesOn[bt.map] = placesOn[bt.map] or {}
      table.insert(placesOn[bt.map], bt)
    end
  end
end

-- Laser's Blackthorn battle waits on Route 26 too (gpicart, 2026-11-30):
-- the same battle, its trigger there, gone once fought.
do
  local laser = Rivals.byKey("laser")
  local env4 = envWith({ [746] = true, [747] = true }, { laser1 = true, laser2 = true, laser3 = true },
    { RISING = true })
  local r4, n4 = Rivals.triggerAt("ROUTE_26", 9, 51, env4)
  ok(r4 == laser and n4 == 4, "Route 26's narrow path triggers Laser's battle 4")
  ok(Rivals.triggerAt("BLACKTHORN_CITY", 13, 14, env4) == laser, "and Blackthorn's shore still does")
  local place, id = Rivals.placeOn(laser, 4, "ROUTE_26")
  ok(place == Laser.battles[4].also and id == "laser:4:also", "the second place and its object id")
  eq(select(2, Rivals.placeOn(laser, 4, "BLACKTHORN_CITY")), "laser:4", "the first place's id")
  local won4 = envWith({ [746] = true, [747] = true }, { laser1 = true, laser2 = true, laser3 = true, laser4 = true },
    { RISING = true })
  eq(Rivals.triggerAt("ROUTE_26", 9, 51, won4), nil, "fought in Blackthorn: not on Route 26")
  local lapsed = envWith({ [746] = true, [747] = true, [73] = true }, { laser1 = true, laser2 = true, laser3 = true },
    { RISING = true })
  eq(Rivals.triggerAt("ROUTE_26", 9, 51, lapsed), nil, "past the League: owed, not on Route 26")
  eq(Rivals.owed(laser, lapsed), 4, "and owed as before")
end

-- ------------------------------------------------------------ the class

local base = { ai = { "AI_BASIC" }, attributes = { 1, 2 }, dvs = { atk = 15 }, evs = 144, baseMoney = 20,
  items = { "SUPER_POTION" }, gender = "MALE" }
local trainers = { classes = { RIVAL1 = base, TOWERTYCOON = { pic = "assets/towertycoon.png" },
  WALKER = { pic = "assets/walker.png" } }, palettes = {} }
eq(Rivals.prepare(trainers), 2, "two classes go in")
local rec = trainers.classes.CAP
ok(rec and rec.index == 0xE8 and rec.boss == true, "the record: index and boss")
eq(rec.pic, "assets/towertycoon.png", "Palmer's picture")
eq(rec.evs, 144, "RIVAL1's EVs")
eq(rec.ai, base.ai, "RIVAL1's AI layers")
eq(rec.battleTheme, "Music_GleamingCapBattle", "his own battle theme")
eq(trainers.palettes.CAP[2][3], 231, "the coat in blue")
eq(#rec.trainers, 6, "one member per battle")
eq(rec.trainers[6].party[6].personality.nature, "MODEST", "the final Blastoise's nature")
eq(rec.trainers[6].party[2].evs.atk, 252, "and the final team's EVs")
eq(rec.trainers[1].name, "Cap", "his name")
local lrec = trainers.classes.LASER
ok(lrec and lrec.index == 0xE9 and lrec.boss == true, "Laser's record: index and boss")
eq(lrec.pic, "assets/walker.png", "the Walker's picture")
eq(lrec.battleTheme, "Music_GleamingLaserBattle", "his own battle theme")
eq(lrec.trainers[1].name, "Laser", "Laser's name")
eq(#lrec.trainers, 5, "five members")
eq(trainers.palettes.LASER[2][3], 181, "the jacket in purple")
local Scaling = require("cart.runtime.battle.Scaling")
ok(Scaling.isBoss(rec), "a boss for DIFFICULTY and the scaling")
ok(not Scaling.isBoss({ index = 0xE8 }), "by the field, not the index")

-- ------------------------------------------------------------ the maps

local maps = {
  ROUTE_31_VIOLET_GATE = { objects = { {}, {} } }, ROUTE_36 = { objects = {} },
  OLIVINE_LIGHTHOUSE_6F = { objects = {} }, MAHOGANY_TOWN = { objects = {} },
  ROUTE_26 = { objects = {} }, VERMILION_CITY = { objects = {} },
  ROUTE_33 = { objects = {} }, OLIVINE_LIGHTHOUSE_1F = { objects = {} }, CLIFF_CAVE = { objects = {} },
  BLACKTHORN_CITY = { objects = {} }, LAVENDER_TOWN = { objects = {} },
}
local scripts, text = {}, {}
package.loaded["cart.runtime.Objects"] = package.loaded["cart.runtime.Objects"] or require("cart.runtime.Objects")
Rivals.state.objects = nil
eq(Rivals.install(maps, scripts, text, { SPRITE_PALMER = { index = 77 }, SPRITE_WALKER = { index = 78 } }), 14,
  "eleven battles' objects, Laser's on Route 26 too, and Lavender's scene's two")
local r26 = maps.ROUTE_26.objects
ok(#r26 == 2 and r26[1].x == 9 and r26[1].y == 7 and r26[2].x == 9 and r26[2].y == 46,
  "Route 26: Cap by the gate, Laser up the path past the heal house")
ok(r26[2].cartRival.key == "laser" and r26[2].cartRival.n == 4 and r26[2].spriteId == 78, "Laser's, battle 4")
eq(r26[2].polishedMovement, "SPRITEMOVEDATA_STANDING_DOWN", "facing down the path")
eq(Rivals.state.objects["laser:4:also"], 2, "its object id")
local obj = maps.ROUTE_31_VIOLET_GATE.objects[3]
ok(obj and obj.index == 3 and obj.x == 1 and obj.y == 3, "the gate's object after the map's two")
eq(obj.palette, "PAL_OW_BLUE", "in blue")
eq(obj.spriteId, 77, "Palmer's sprite")
local lobj = maps.ROUTE_33.objects[1]
ok(lobj and lobj.x == 13 and lobj.y == 15, "Laser on Route 33, off the cave's screen")
eq(lobj.palette, "PAL_OW_PURPLE", "in purple")
eq(lobj.spriteId, 78, "the Walker's sprite")
eq(obj.scriptKey, "cart:rival:cap:1:talk", "his talk script")
ok(scripts["cart:rival:cap:1"] and scripts["cart:rival:cap:1"][1].seen, "the trigger's script shows the !")
ok(text["cart:rival:cap:1:loss"] and text["cart:rival:cap:1:before"]:sub(-6) == "{DONE}", "the lines in the text table")
Rivals.state.objects = nil
eq(Rivals.install(maps, scripts, text, {}), 0, "installed once")

-- ------------------------------------------------------------ the cache

-- The off-side attacks Cap and Laser keep (docs/dev/physical-special-plan.md,
-- PR 1), each with its reason; the cache section below checks that no
-- other is carried.  Keys: rival key and battle, species, move.
local OFF_SIDE_ALLOWED = {
  ["cap1 MAREEP TACKLE"] = "its only attack at 7 (ThunderShock comes at 8)",
  ["cap2 FLAAFFY SPARK"] = "more damage than ThunderShock, its only special Electric attack at 21",
  ["cap3 AMPHAROS THUNDERPUNCH"] = "more damage than ThunderShock; Thunderbolt is a Game Corner prize",
  ["laser1 GASTLY LICK"] = "its only attack at 13",
  ["laser2 CROCONAW WATER_PULSE"] = "its only Water attack: Waterfall is in the Ice Path, Aqua Tail at 57",
  ["laser2 HAUNTER SUCKER_PUNCH"] = "priority",
  ["laser3 CROCONAW WATER_PULSE"] = "its only Water attack: Waterfall is in the Ice Path, Aqua Tail at 57",
  ["laser3 HAUNTER SUCKER_PUNCH"] = "priority",
}
for key in pairs(OFF_SIDE_ALLOWED) do
  local who, num, species, move = key:match("^(%a+)(%d) (%S+) (%S+)$")
  local found = false
  for _, m in ipairs(Rivals.byKey(who).battles[tonumber(num)].party) do
    if m.species == species then
      for _, mv in ipairs(m.moves) do if mv == move then found = true end end
    end
  end
  ok(found, "an allow-list entry still in the party: " .. key)
end

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua")
if f then
  f:close()
  local P = dofile(root .. "/data/generated/pokemon.lua")
  local I = dofile(root .. "/data/generated/items.lua")
  -- Cap's Vaporeon brings the rain: its second ability (abilitySlot 2).
  eq(((P.VAPOREON or {}).abilities or {})[2], "DRIZZLE", "Vaporeon's second ability is Drizzle")
  local function pre(sp)
    for k, d in pairs(P) do
      if type(d) == "table" and d.evolutions then
        for _, e in ipairs(d.evolutions) do if e.into == sp then return k end end
      end
    end
  end
  local function legal(sp, move, level)
    local s = sp
    while s do
      local d = P[s]
      for _, m in ipairs(d.levelMoves or {}) do if m.move == move and m.level <= level then return true end end
      for _, m in ipairs(d.eggMoves or {}) do if m == move then return true end end
      s = pre(s)
    end
    for _, m in ipairs(P[sp].tmhm or {}) do if m == move then return true end end
    for _, m in ipairs(P[sp].tutorMoves or {}) do if m == move then return true end end
    return false
  end
  for _, rival in ipairs(Rivals.list()) do
    for i, bt in ipairs(rival.battles) do
      for _, m in ipairs(bt.party) do
        ok(P[m.species] ~= nil, "a species of the ROM: " .. m.species)
        for _, move in ipairs(m.moves) do
          ok(legal(m.species, move, m.level), ("%s %d: %s %d learns %s"):format(rival.key, i, m.species, m.level, move))
        end
        if m.item then ok(I[m.item] ~= nil, "an item of the ROM: " .. m.item) end
      end
      for _, item in ipairs(bt.items or {}) do ok(I[item] ~= nil, "a class item of the ROM: " .. item) end
    end
  end

  -- Physical or special (docs/dev/physical-special-plan.md, PR 1): a
  -- judged Pokemon (base Attack and Sp. Atk 20 or more apart, no Huge
  -- Power or Pure Power) carries no attack on its weaker side outside
  -- OFF_SIDE_ALLOWED.  Moves whose damage does not come from the user's
  -- attacking stat are on neither side.
  local Mv = dofile(root .. "/data/generated/moves.lua")
  local NO_SIDE = {
    EFFECT_LEVEL_DAMAGE = true, EFFECT_SUPER_FANG = true, EFFECT_STATIC_DAMAGE = true,
    EFFECT_COUNTER = true, EFFECT_MIRROR_COAT = true, EFFECT_FOUL_PLAY = true, EFFECT_BODY_PRESS = true,
  }
  local function judgedSide(sp)
    local d = P[sp]
    local stats = d.baseStats or {}
    for _, a in ipairs(d.abilities or {}) do
      if a == "HUGE_POWER" or a == "PURE_POWER" then return nil end
    end
    local atk, sat = stats.attack or 0, stats.specialAttack or 0
    if math.abs(atk - sat) < 20 then return nil end
    return atk > sat and "PHYSICAL" or "SPECIAL"
  end
  local judged, offSide = 0, 0
  for _, rival in ipairs(Rivals.list()) do
    for i, bt in ipairs(rival.battles) do
      for _, m in ipairs(bt.party) do
        local better = judgedSide(m.species)
        if better then judged = judged + 1 end
        for _, move in ipairs(m.moves) do
          local d = Mv[move] or {}
          local cat = tostring(d.category or ""):upper()
          if better and (d.power or 0) > 1 and (cat == "PHYSICAL" or cat == "SPECIAL")
            and not NO_SIDE[d.effect or ""] and cat ~= better then
            offSide = offSide + 1
            local key = ("%s%d %s %s"):format(rival.key, i, m.species, move)
            ok(OFF_SIDE_ALLOWED[key] ~= nil, "an off-side attack outside the allow-list: " .. key)
          end
        end
      end
    end
  end
  ok(judged > 30, "the rivals' judged Pokemon are counted (" .. judged .. ")")
  local allowed = 0
  for _ in pairs(OFF_SIDE_ALLOWED) do allowed = allowed + 1 end
  eq(offSide, allowed, "every allow-list entry is an off-side attack still carried")

  -- The cells on Polished's collision: where he stands, the trigger cells,
  -- a walk from his cell to a cell next to each trigger (round the map's
  -- people), and a walk from there to where he leaves.
  local M = dofile(root .. "/data/generated/maps.lua")
  local T = dofile(root .. "/data/generated/tilesets.lua")
  local Map = require("src.world.gen2.Map")
  for _, rival in ipairs(Rivals.list()) do
    for i in ipairs(rival.battles) do
     for _, place in ipairs(Rivals.places(rival, i)) do
      local bt = place[1]
      local def = M[bt.map]
      local ts = def and T[def.tileset]
      local people = {}
      for _, o in ipairs(def and def.objects or {}) do people[o.x .. "," .. o.y] = true end
      local function walk(x, y)
        local okW, w = pcall(Map.defIsWalkableCell, def, ts, x, y)
        local okS, water = pcall(Map.defIsWaterCell, def, ts, x, y)
        return okW and w and not (okS and water)
      end
      local label = ("%s %d on %s"):format(rival.key, i, bt.map)
      ok(def and walk(bt.at[1], bt.at[2]) and not people[bt.at[1] .. "," .. bt.at[2]], label .. ": he stands on a floor cell")
      ok(walk(bt.leave[1], bt.leave[2]), label .. ": he leaves to a floor cell")
      for _, cell in ipairs(bt.triggers) do
        ok(walk(cell[1], cell[2]), ("%s: trigger (%d,%d) is floor"):format(label, cell[1], cell[2]))
        local function free3(x, y)
          return walk(x, y) and not people[x .. "," .. y] and not (x == cell[1] and y == cell[2])
        end
        local dirs3, stop2 = Rivals.path(bt.at, Rivals.neighbours(cell, bt.at), free3, 4000)
        local leave = bt.leave
        if not dirs3 then
          -- A cell he cannot walk to from his own: he comes in from a drop
          -- cell near the player (Blackthorn's way out of the Den).
          local drop = Rivals.dropCell(cell, free3)
          ok(drop ~= nil, ("%s: a cell to come in from near (%d,%d)"):format(label, cell[1], cell[2]))
          if drop then dirs3, stop2 = Rivals.path(drop, Rivals.neighbours(cell, drop), free3, 4000) end
          leave = drop or leave
        end
        ok(dirs3 ~= nil, ("%s: a walk to the player on (%d,%d)"):format(label, cell[1], cell[2]))
        if dirs3 and rival.walkUp then
          ok(#dirs3 >= 2, ("%s: he walks up to (%d,%d) (%d steps)"):format(label, cell[1], cell[2], #dirs3))
        end
        if stop2 then
          ok(Rivals.path(stop2, { leave }, free3, 4000) ~= nil,
            ("%s: and away from (%d,%d)"):format(label, cell[1], cell[2]))
        end
      end
     end
    end
  end
else
  print("(no POKEPORT_POLISHED_CACHE: the learnsets are not checked)")
end

-- ------------------------------------------------------------ phase 28

-- Lifelong rivals (gpicart, 2026-11-11) and their rewritten voices
-- (docs/dev/rival-dialogue-plan.md, 2026-11-18): each names the other from
-- his first battle; no score and no "Smell ya" anywhere; Laser's first
-- battle seeds the battle they never finished; "Don't fall behind" closes
-- each of his battles; no single word turns into a refrain.
local Scenes = require("cart.runtime.rivals.Scenes")
local Calls = require("cart.runtime.rivals.Calls")
local function joined(set)
  local out = {}
  for _, which in ipairs({ "before", "win", "loss", "after", "afterLoss" }) do out[#out + 1] = set[which] or "" end
  return (table.concat(out, " "):gsub("[\n\f\v]", " "))
end
local function flat(text3) return (text3:gsub("[\n\f\v]", " ")) end
ok(joined(Cap.lines[1]):find("Laser", 1, true), "Cap names Laser in his first battle")
ok(joined(Laser.lines[1]):find("Cap", 1, true), "Laser names Cap in his first battle")
ok(joined(Cap.lines[1]):find("Lavender", 1, true), "Cap is from Lavender")
ok(joined(Cap.lines[6]):find("back in", 1, true), "Cap's Vermilion line is about coming back")
ok(joined(Laser.lines[1]):find("never ended", 1, true), "Laser's first battle seeds the unfinished battle")
for i, set in ipairs(Laser.lines) do
  ok(flat(set.after):find("Don't fall behind%.$"), "Laser " .. i .. ": \"Don't fall behind\" closes it")
end
-- Every text of the two: the battles, the late lines, the scenes, the
-- phone, the finale's visit lines and the house goodbye.
local texts = { cap = {}, laser = {} }
for _, rival in ipairs({ Cap, Laser }) do
  for _, set in ipairs(rival.lines) do texts[rival.key][#texts[rival.key] + 1] = joined(set) end
  texts[rival.key][#texts[rival.key] + 1] = flat(rival.late)
end
for _, key in ipairs({ "azalea", "ecruteak", "saffron", "invitation", "summit", "lavender" }) do
  for _, row in ipairs(Scenes[key]) do
    local who = row[1]:match("^(%a+)")
    texts[who][#texts[who] + 1] = flat(row[2])
  end
end
for _, who in ipairs({ "cap", "laser" }) do
  for _, line in pairs(Calls[who]) do texts[who][#texts[who] + 1] = flat(line) end
end
for who, list in pairs(texts) do
  local all = table.concat(list, " "):lower()
  ok(not all:find("%d+ to%s*%d+"), who .. ": no score")
  ok(not all:find("smell ya", 1, true), who .. ": no \"Smell ya\"")
  local function count(word)
    local n3 = 0
    for _ in all:gmatch(word) do n3 = n3 + 1 end
    return n3
  end
  ok(count("%f[%a]plan%f[%A]") <= 2, who .. ": \"plan\" twice at most")
  ok(count("three turns") <= 2, who .. ": \"three turns\" twice at most")
end
for i, set in ipairs(Cap.lines) do
  ok(not joined(set):find("Some kid, Laser", 1, true), "Cap " .. i .. ": no stranger Laser")
end
-- Every scene keeps the line count and speaker order it had before the
-- rewrite (the speaker name tabs and each actor's exit rely on them).
local ORDER = {
  azalea = "cap laser cap laser cap laser cap",
  ecruteak = "cap laser cap laser cap laser cap",
  saffron = "laser cap laser cap cap laser cap",
  invitation = "cap laser cap laser cap laser cap laser laser cap laser cap laser",
  summit = "cap:first laser:first cap:win laser:win cap:second cap:yes cap:no laser:second laser:yes laser:no"
    .. " cap laser cap laser cap laser cap laser",
  lavender = "laser cap laser cap laser cap laser cap laser laser cap laser",
}
for key, want in pairs(ORDER) do
  local got = {}
  for _, row in ipairs(Scenes[key]) do got[#got + 1] = row[1] end
  eq(table.concat(got, " "), want, "scene " .. key .. ": line count and speaker order")
end

-- The scenes' lines: width, glyphs, speakers.
local SPEAKERS = { cap = true, laser = true }
local MOMENTS = { first = true, win = true, second = true, yes = true, no = true }
for _, key in ipairs({ "azalea", "ecruteak", "saffron", "invitation", "summit", "lavender" }) do
  local scene = Scenes[key]
  ok(type(scene) == "table" and #scene > 0, "scene " .. key)
  for i, row in ipairs(scene or {}) do
    local who, moment = row[1]:match("^(%a+):?(%a*)$")
    ok(SPEAKERS[who] and (moment == "" or MOMENTS[moment]), ("%s %d: speaker %s"):format(key, i, row[1]))
    local errs = Rivals.lineErrors(row[2])
    eq(#errs, 0, ("%s %d: lines of 18 glyphs (%s)"):format(key, i, errs[1] or ""))
    ok(not row[2]:find("\195\161", 1, true), ("%s %d: no á"):format(key, i))
  end
end
for _, who in ipairs({ "cap", "laser" }) do
  for _, moment in ipairs({ "first", "win", "second", "yes", "no" }) do
    local found = false
    for _, row in ipairs(Scenes.summit) do if row[1] == who .. ":" .. moment then found = true end end
    ok(found, ("summit: %s's %s line"):format(who, moment))
  end
end
for _, key in ipairs({ "cap", "laser" }) do
  local found = false
  for _, row in ipairs(Scenes.summit) do
    if row[1] == key .. ":second" then found = row[2]:find("heal", 1, true) ~= nil end
  end
  ok(found, key .. " asks about healing when he is second (gpicart's question)")
end

-- ------------------------------------------------------------ phase 28, PR 2: the scenes

local ecr = Rivals.sceneByKey("ecruteak")
ok(ecr ~= nil and ecr.map == "ROUTE_38_ECRUTEAK_GATE", "Ecruteak's scene is a record, in the west gate")
do
  local sev, sseen = {}, {}
  local senv = envWith(sev, {}, {})
  senv.seen = function(sc) return sseen[sc.key] end
  ok(not Rivals.sceneActive(ecr, senv), "a new game: no scene")
  sev[743] = true
  ok(Rivals.sceneActive(ecr, senv), "Morty beaten: the scene waits in the gate")
  ok(Rivals.sceneTriggerAt("ROUTE_38_ECRUTEAK_GATE", 8, 4, senv) == ecr, "the way in from Ecruteak starts it")
  ok(Rivals.sceneTriggerAt("ROUTE_38_ECRUTEAK_GATE", 1, 5, senv) == ecr, "and the way in from Route 38")
  ok(Rivals.sceneTriggerAt("ECRUTEAK_CITY", 2, 25, senv) == nil, "the town square no longer does")
  ok(Rivals.sceneTriggerAt("ROUTE_38_ECRUTEAK_GATE", 4, 4, senv) == nil, "a cell off the triggers does not")
  sseen.ecruteak = true
  ok(not Rivals.sceneActive(ecr, senv), "seen once")
  sseen.ecruteak = nil
  sev[745] = true
  ok(not Rivals.sceneActive(ecr, senv), "gone once Chuck is beaten")
end
-- ------------------------------------------------------------ phase 29: two more scenes

do
  local aza, saf = Rivals.sceneByKey("azalea"), Rivals.sceneByKey("saffron")
  ok(aza and aza.map == "AZALEA_TOWN", "Azalea's scene is a record")
  ok(saf and saf.map == "SAFFRON_CITY", "Saffron's scene is a record")
  local sev, won2, cart = {}, {}, {}
  local senv = envWith(sev, won2, {})
  senv.seen = function() return false end
  senv.cart = function(name) return cart[name] end
  ok(not Rivals.sceneActive(aza, senv), "Azalea: not before Falkner")
  sev[740] = true
  ok(Rivals.sceneActive(aza, senv), "Azalea: after Falkner")
  ok(Rivals.sceneTriggerAt("AZALEA_TOWN", 31, 11, senv) == aza, "Azalea: the way in from Route 33 starts it")
  sev[742] = true
  ok(not Rivals.sceneActive(aza, senv), "Azalea: gone once Whitney is beaten")
  sev[73] = true
  ok(not Rivals.sceneActive(saf, senv), "Saffron: not at the Hall of Fame alone")
  won2["cap" .. #Cap.battles] = true
  ok(not Rivals.sceneActive(saf, senv), "Saffron: not with Cap's last battle only")
  won2["laser" .. #Laser.battles] = true
  ok(Rivals.sceneActive(saf, senv), "Saffron: both last battles won")
  ok(Rivals.sceneTriggerAt("SAFFRON_CITY", 38, 18, senv) == saf, "Saffron: Route 8's gate starts it")
  ok(Rivals.sceneAnywhere("SAFFRON_CITY", senv) == saf, "Saffron: a step anywhere in the city starts it (Fly too)")
  ok(Rivals.sceneAnywhere("AZALEA_TOWN", senv) == nil, "Azalea's keeps its trigger cell only")
  cart.redClimbed = true
  ok(not Rivals.sceneActive(saf, senv), "Saffron: gone once one of them has beaten Red")
  ok(Rivals.holds({ won = "cap", n = 1 }, envWith({}, { cap1 = true }, {})), "{ won = key, n = i }")
  ok(not Rivals.holds({ won = "nobody" }, senv), "{ won } of no rival")

  ok(aza.music and saf.music and Rivals.sceneByKey("ecruteak").music, "their song in Azalea, Ecruteak and Saffron")
  ok(not Rivals.sceneByKey("lavender").music, "Lavender's quiet scene keeps the town's")
end

for _, scene in ipairs(Rivals.scenes()) do
  local label = "scene " .. scene.key
  local lines = Rivals.sceneLines(scene)
  ok(#lines > 0, label .. ": its lines")
  local actors, cells = {}, {}
  for _, a in ipairs(scene.actors) do
    ok(Rivals.byKey(a.who) ~= nil, label .. ": " .. a.who .. " is a rival")
    actors[a.who] = a
    ok(not cells[a.at[1] .. "," .. a.at[2]], label .. ": one actor a cell")
    cells[a.at[1] .. "," .. a.at[2]] = true
    ok(a.leave and #a.leave > 0, label .. ": " .. a.who .. " has somewhere to go")
  end
  local said = {}
  for i, row in ipairs(lines) do
    ok(actors[row[1]] ~= nil, ("%s %d: said by one of its actors (%s)"):format(label, i, row[1]))
    said[row[1]] = true
  end
  for who in pairs(actors) do ok(said[who], label .. ": " .. who .. " says something") end
  ok(scene.notice and lines[scene.notice] ~= nil, label .. ": they notice the player on one of its lines")
  for _, t in ipairs(scene.triggers) do
    ok(not cells[t[1] .. "," .. t[2]], ("%s: no trigger under an actor (%d,%d)"):format(label, t[1], t[2]))
    for _, a in ipairs(scene.actors) do
      ok(math.abs(t[1] - a.at[1]) + math.abs(t[2] - a.at[2]) >= 3,
        ("%s: %s 3 or more steps from (%d,%d)"):format(label, a.who, t[1], t[2]))
    end
  end
end

-- The install: an object per actor, its scripts and its lines.
do
  Rivals.state.objects = nil
  local maps2 = { ROUTE_38_ECRUTEAK_GATE = { objects = { { x = 5, y = 2 } } }, SAFFRON_CITY = { objects = {} } }
  for _, rival in ipairs(Rivals.list()) do
    for _, bt in ipairs(rival.battles) do maps2[bt.map] = maps2[bt.map] or { objects = {} } end
  end
  local scripts2, text2 = {}, {}
  Rivals.install(maps2, scripts2, text2, {})
  local tags = {}
  for _, obj2 in ipairs(maps2.ROUTE_38_ECRUTEAK_GATE.objects) do
    if obj2.cartRivalScene then tags[#tags + 1] = obj2.cartRivalScene.who .. "@" .. obj2.x .. "," .. obj2.y end
    ok(obj2.cartRival == nil or obj2.cartRivalScene == nil, "an object is a battle's or a scene's")
  end
  eq(table.concat(tags, " "), "cap@4,5 laser@5,5", "the west gate: Cap and Laser stand there")
  ok(scripts2[Rivals.sceneScriptKey(ecr)] and scripts2[Rivals.sceneScriptKey(ecr)][1].scene == "ecruteak",
    "the trigger's script")
  ok(scripts2[Rivals.sceneScriptKey(ecr, "talk")] ~= nil, "the talk script")
  ok(text2[Rivals.sceneTextKey(ecr, 1)] ~= nil and text2[Rivals.sceneTextKey(ecr, 7)] ~= nil, "the lines")
  local before = #maps2.ROUTE_38_ECRUTEAK_GATE.objects
  Rivals.install(maps2, scripts2, text2, {})
  eq(#maps2.ROUTE_38_ECRUTEAK_GATE.objects, before, "installed once")

  -- The play: the lines in order, the "!" at the notice, each leaving
  -- after his own last line, the flag.
  local npcs = {}
  for _, a in ipairs(ecr.actors) do
    npcs[Rivals.state.objects[Rivals.sceneObjectId(ecr, a.who)] + 1] = { cellX = a.at[1], cellY = a.at[2] }
  end
  local world = { player = { cellX = 1, cellY = 4 }, objectEntity = function(_, i) return npcs[i] end }
  local log, seen = {}, false
  local capObj = Rivals.state.objects[Rivals.sceneObjectId(ecr, "cap")]
  local laserObj = Rivals.state.objects[Rivals.sceneObjectId(ecr, "laser")]
  local names = { [capObj] = "cap", [laserObj] = "laser", [0] = "player" }
  local function run(op, row)
    if op == "showtext" then log[#log + 1] = "t" .. row.text:match("(%d+)$")
    elseif op == "showemote" then log[#log + 1] = "!" .. names[row.object]
    elseif op == "disappear" then log[#log + 1] = "x" .. names[row.object]
    elseif op == "applymovement" then log[#log + 1] = "w" .. names[row.object]
    elseif op == "turnobject" then
      local dirs2 = { [0] = "d", "u", "l", "r" }
      log[#log + 1] = names[row.object] .. ">" .. dirs2[row.facing]
    end
  end
  Rivals.playScene(ecr, run, world, {
    freeFor = function() return function(x, y) return x >= 0 and y >= 0 and x < 40 and y < 36 end end,
    movements = {}, aborted = function() return false end,
    setSeen = function() seen = true end,
    music = function(label) log[#log + 1] = "m:" .. label end,
    mapMusic = function() log[#log + 1] = "m:map" end,
  })
  -- The speaker shown by the turns: he faces the other, who looks down;
  -- from the notice he faces the player and the other faces him.
  eq(table.concat(log, " "),
    "m:Music_GleamingCapEncounter laser>d t1 laser>l cap>d t2 cap>r laser>d t3 laser>l cap>d t4 "
    .. "!cap player>r cap>l t5 cap>r t6 wlaser xlaser cap>l t7 wcap xcap m:map", "the west gate plays in order")
  ok(seen, "and is seen")
  local f2 = Rivals.flags({}).scenes
  ok(f2 == nil, "a new save has no scene flags")
  local save2 = {}
  Rivals.setSceneSeen(save2, ecr)
  ok(Rivals.sceneSeen(save2, ecr) and save2.gleamingRivals.scenes.ecruteak == true, "the flag in the save")

  -- Saffron: the triggers are the city's ways in, far from the square
  -- (gpicart's playtest, 2026-12-02: the lines with nobody on screen).
  -- They are moved off screen near the player and walk up: the first
  -- speaker (Laser) to two cells from him, Cap beside Laser; each leaves
  -- back the way he came.
  local saf = Rivals.sceneByKey("saffron")
  local sobj = {}
  npcs = {}
  for _, a in ipairs(saf.actors) do
    sobj[a.who] = Rivals.state.objects[Rivals.sceneObjectId(saf, a.who)]
    npcs[sobj[a.who] + 1] = { cellX = a.at[1], cellY = a.at[2] }
  end
  local byNum = {}
  for dir, num in pairs(Rivals.DIRS) do byNum[Rivals.STEP + num] = dir end
  local movements, moved, walked = {}, {}, {}
  local me = { 38, 18 }
  local world3 = { player = { cellX = me[1], cellY = me[2] }, objectEntity = function(_, i) return npcs[i] end }
  local function free3(self)
    return function(x, y)
      if x < 0 or y < 0 or x > 38 or y > 35 then return false end
      if x == me[1] and y == me[2] then return false end
      for _, n6 in pairs(npcs) do if n6 ~= self and n6.cellX == x and n6.cellY == y then return false end end
      return true
    end
  end
  local names3 = { [sobj.cap] = "cap", [sobj.laser] = "laser", [0] = "player" }
  local order3 = {}
  local function run3(op, row)
    if op == "applymovement" then
      local npc = npcs[row.object + 1]
      local cells = { { npc.cellX, npc.cellY } }
      for _, b3 in ipairs(movements[row.movement]) do
        local dir = byNum[b3]
        if dir then
          npc.cellX, npc.cellY = npc.cellX + Rivals.DELTA[dir][1], npc.cellY + Rivals.DELTA[dir][2]
          cells[#cells + 1] = { npc.cellX, npc.cellY }
        end
      end
      walked[#walked + 1] = { who = names3[row.object], cells = cells }
    elseif op == "showtext" then order3[#order3 + 1] = "t" .. row.text:match("(%d+)$")
    elseif op == "disappear" then order3[#order3 + 1] = "x" .. names3[row.object] end
  end
  local seen3 = false
  Rivals.playScene(saf, run3, world3, {
    freeFor = free3, movements = movements, aborted = function() return false end,
    setSeen = function() seen3 = true end,
    moveTo = function(o, cell)
      moved[#moved + 1] = names3[o]
      npcs[o + 1].cellX, npcs[o + 1].cellY = cell[1], cell[2]
    end,
  })
  eq(table.concat(moved, " "), "laser cap", "Saffron from Route 8's gate: Laser, then Cap, moved near the player")
  local inLaser, inCap = walked[1], walked[2]
  ok(inLaser and inLaser.who == "laser" and inCap and inCap.who == "cap", "Laser walks in first, then Cap")
  if inLaser and inCap then
    local from = inLaser.cells[1]
    ok(not Rivals.onScreen(from, me), ("they come from off screen (%d,%d)"):format(from[1], from[2]))
    local l, c = inLaser.cells[#inLaser.cells], inCap.cells[#inCap.cells]
    eq(math.abs(l[1] - me[1]) + math.abs(l[2] - me[2]), 2, "Laser stops two cells from the player")
    eq(math.abs(l[1] - c[1]) + math.abs(l[2] - c[2]), 1, "Cap stops beside Laser")
    ok(math.abs(c[1] - me[1]) + math.abs(c[2] - me[2]) >= 2, "and not between Laser and the player")
    -- The leaves: each walks back off screen.
    local outL, outC = walked[3], walked[4]
    ok(outL and outL.who == "laser"
      and math.abs(outL.cells[#outL.cells][1] - from[1]) + math.abs(outL.cells[#outL.cells][2] - from[2]) <= 1,
      "Laser leaves back the way he came")
    ok(outC and outC.who == "cap"
      and math.abs(outC.cells[#outC.cells][1] - from[1]) + math.abs(outC.cells[#outC.cells][2] - from[2]) <= 1,
      "and Cap too")
  end
  eq(table.concat(order3, " "), "t1 t2 t3 t4 t5 t6 xlaser t7 xcap", "Saffron's lines in order, each leaving")
  ok(seen3, "Saffron is seen")
  -- On screen (talking to them in the square): no walk in.
  for _, a in ipairs(saf.actors) do npcs[sobj[a.who] + 1] = { cellX = a.at[1], cellY = a.at[2] } end
  me = { 27, 24 }
  world3.player = { cellX = me[1], cellY = me[2] }
  moved = {}
  ok(not Rivals.sceneWalkIn({ { who = "cap", obj = sobj.cap }, { who = "laser", obj = sobj.laser } },
    Rivals.sceneLines(saf), run3, world3, { freeFor = free3, movements = movements,
      moveTo = function(o) moved[#moved + 1] = o end }, "k") and #moved == 0,
    "with them on screen they stay where they are")
  Rivals.state.objects = nil
end

-- On Polished's collision: the actors on floor, the triggers on floor,
-- each actor's way off, and nobody walls the player in.
if root and io.open(root .. "/data/generated/maps.lua") then
  local M = dofile(root .. "/data/generated/maps.lua")
  local T = dofile(root .. "/data/generated/tilesets.lua")
  local Map = require("src.world.gen2.Map")
  for _, scene in ipairs(Rivals.scenes()) do
    local def = M[scene.map]
    local ts = def and T[def.tileset]
    local label = "scene " .. scene.key
    local people = {}
    for _, o in ipairs(def and def.objects or {}) do people[o.x .. "," .. o.y] = true end
    local function walk(x, y)
      if x < 0 or y < 0 or x >= def.width * 2 or y >= def.height * 2 then return false end
      local okW, w = pcall(Map.defIsWalkableCell, def, ts, x, y)
      local okS, water = pcall(Map.defIsWaterCell, def, ts, x, y)
      return okW and w and not (okS and water) and not people[x .. "," .. y]
    end
    local standing = {}
    for _, a in ipairs(scene.actors) do
      ok(walk(a.at[1], a.at[2]), ("%s: %s stands on floor"):format(label, a.who))
      standing[a.at[1] .. "," .. a.at[2]] = a.who
    end
    local function reach(from, blocked)
      local seenC, queue, n2 = { [from[1] .. "," .. from[2]] = true }, { from }, 0
      while #queue > 0 do
        local c = table.remove(queue)
        n2 = n2 + 1
        for _, d in pairs(Rivals.DELTA) do
          local x, y = c[1] + d[1], c[2] + d[2]
          local k = x .. "," .. y
          if not seenC[k] and walk(x, y) and not blocked[k] then seenC[k] = true; queue[#queue + 1] = { x, y } end
        end
      end
      return n2
    end
    for _, t in ipairs(scene.triggers) do
      ok(walk(t[1], t[2]), ("%s: trigger (%d,%d) is floor"):format(label, t[1], t[2]))
      eq(reach(t, standing), reach(t, {}) - #scene.actors,
        ("%s: from (%d,%d) only their own cells are out of reach"):format(label, t[1], t[2]))
      -- Each one off in turn, the other still there while the first goes.
      local left = {}
      for k, v in pairs(standing) do left[k] = v end
      for _, a in ipairs(scene.actors) do
        left[a.at[1] .. "," .. a.at[2]] = nil
        local function free2(x, y)
          return walk(x, y) and not left[x .. "," .. y] and not (x == t[1] and y == t[2])
        end
        ok(Rivals.path(a.at, a.leave, free2, 4000) ~= nil,
          ("%s: %s walks off with the player on (%d,%d)"):format(label, a.who, t[1], t[2]))
      end
    end
  end
end

-- The goodbye after the can-lose battle: `after` when the player won,
-- `afterLoss` when Cap did (gpicart's playtest, 2026-11-16).
do
  for _, rival in ipairs({ Cap, Laser }) do
    ok(rival.battles[1].canLose and rival.lines[1].afterLoss ~= nil, rival.key .. ": battle 1 has a goodbye for a loss")
  end
  local saved = Rivals.state.objects
  Rivals.state.objects = { ["cap:1"] = 3 }
  local world = {
    player = { cellX = 4, cellY = 4 },
    objectEntity = function() return { cellX = 4, cellY = 3 } end,
  }
  local function goodbye(lostIt)
    local shown = {}
    local run = function(op, row) if op == "showtext" then shown[#shown + 1] = row.text end end
    Rivals.scene(Cap, 1, false, run, world, {
      free = function() return true end, movements = {}, aborted = function() return false end,
      setWon = function() end, music = function() end, mapMusic = function() end,
      classItems = function() end, lost = function() return lostIt end,
    })
    return shown[#shown]
  end
  eq(goodbye(false), Rivals.textKey(Cap, 1, "after"), "a win: his usual goodbye")
  eq(goodbye(true), Rivals.textKey(Cap, 1, "afterLoss"), "a loss: the gloating one")
  Rivals.state.objects = saved
end

-- Mahogany: Cap waits hidden at the road's east edge and shows up there
-- when the scene starts (gpicart, 2026-11-26: on (19, 10), the rock's rim,
-- he stood on the mountain in 3D).
do
  local b4 = Cap.battles[4]
  eq(b4.map, "MAHOGANY_TOWN", "Cap 4 is Mahogany's")
  ok(b4.hidden == true, "Cap 4 waits out of sight")
  eq(b4.at[1] .. "," .. b4.at[2], "19,9", "Cap 4 comes in at the road's east edge")
  local saved = Rivals.state.objects
  Rivals.state.objects = { ["cap:4"] = 5 }
  local appeared, enteringAtAppear, songs = nil, nil, {}
  -- A hidden object has no entity until it appears.
  local world = {
    player = { cellX = 16, cellY = 9 },
    objectEntity = function() return appeared and { cellX = 19, cellY = 9 } or nil end,
  }
  local run = function() end
  Rivals.scene(Cap, 4, true, run, world, {
    free = function() return true end, movements = {}, aborted = function() return false end,
    setWon = function() end, music = function(l) songs[#songs + 1] = l end, mapMusic = function() end,
    classItems = function() end, lost = function() return false end,
    appear = function(o) appeared = o; enteringAtAppear = Rivals.state.entering end,
  })
  eq(appeared, 5, "the scene brings his hidden object in")
  eq(songs[1], Cap.music.encounter, "and plays on with his song")
  eq(enteringAtAppear, "cap:4", "he is shown while the scene runs")
  Rivals.state.entering = nil
  appeared = nil
  Rivals.state.objects = { ["cap:1"] = 3 }
  Rivals.scene(Cap, 1, false, function() end, { player = world.player,
    objectEntity = function() return { cellX = 16, cellY = 8 } end }, {
    free = function() return true end, movements = {}, aborted = function() return false end,
    setWon = function() end, music = function() end, mapMusic = function() end,
    classItems = function() end, lost = function() return false end,
    appear = function(o) appeared = o end,
  })
  eq(appeared, nil, "a battle he waits at in sight brings nothing in")
  Rivals.state.objects = saved
end

-- The first battle's EVs: about what a player has by then (gpicart, 2026-11-16).
do
  local function total2(e) local t = 0 for _, v in pairs(e or {}) do t = t + v end return t end
  eq(total2(Rivals.evenEVs(40)), 40, "evenEVs keeps the total")
  eq(Rivals.evenEVs(40).hp, 7, "HP takes the remainder first")
  for _, rival in ipairs({ Cap, Laser }) do
    local rec2 = Rivals.classRecord(rival, { evs = 144 })
    for _, row in ipairs(rec2.trainers[1].party) do
      eq(total2(row.evs), 40, rival.key .. " 1: " .. row.species .. " has 40 EVs")
    end
    ok(rec2.trainers[2].party[1].evs == nil or total2(rec2.trainers[2].party[1].evs) ~= 40,
      rival.key .. " 2 keeps the class's or its own EVs")
  end
end

-- ------------------------------------------------------------ no skipping (rival-phone-plan.md, PR 1)

-- The catch-up line: his own, within the box.
for _, rival in ipairs(Rivals.list()) do
  ok(type(rival.late) == "string" and rival.late ~= "", rival.key .. " has a catch-up line")
  local errs = Rivals.lineErrors(rival.late or "")
  eq(#errs, 0, ("%s late: lines of 18 glyphs (%s)"):format(rival.key, errs[1] or ""))
end
do
  local txt = {}
  Rivals.state.objects = nil
  Rivals.install({ ROUTE_33 = { objects = {} } }, {}, txt, {})
  ok(txt[Rivals.textKey(Laser, 1, "late")] ~= nil, "the late line goes in the text table")
  Rivals.state.objects = nil
end

-- The drop cell: 5 to 8 steps' walk from the player, off screen first.
do
  local function open(x, y) return x >= 0 and y >= 0 and x < 30 and y < 30 end
  local c = Rivals.dropCell({ 15, 15 }, open)
  ok(c ~= nil, "an open field has a drop cell")
  local d = c and math.abs(c[1] - 15) + math.abs(c[2] - 15)
  ok(d and d >= Rivals.LATE_MIN and d <= Rivals.LATE_MAX, ("within 5 to 8 steps (%s)"):format(tostring(d)))
  ok(c and (math.abs(c[1] - 15) > Rivals.SCREEN[1] or math.abs(c[2] - 15) > Rivals.SCREEN[2]), "and off screen")
  local function box(x, y) return x >= 0 and y >= 0 and x < 3 and y < 3 end
  eq(Rivals.dropCell({ 1, 1 }, box), nil, "a closed room has none")
  local function corridor(x, y) return y == 0 and x >= 0 and x < 7 end
  local k = Rivals.dropCell({ 0, 0 }, corridor)
  ok(k and k[1] == 6, "on screen when nothing is off it (" .. tostring(k and k[1]) .. ")")
end

-- The map rule: towns and routes, none with a battle or scene of theirs.
do
  local e = envWith({}, {})
  ok(Rivals.lateMap({ environment = "TOWN" }, "CHERRYGROVE_CITY", e), "a town takes a catch-up")
  ok(Rivals.lateMap({ environment = "ROUTE" }, "ROUTE_30", e), "a route takes a catch-up")
  ok(not Rivals.lateMap({ environment = "CAVE" }, "UNION_CAVE_1F", e), "a cave does not")
  ok(not Rivals.lateMap({ environment = "INDOOR" }, "PLAYERS_HOUSE_1F", e), "a building does not")
  ok(not Rivals.lateMap({ environment = "ROUTE" }, "ROUTE_33", e), "a map where his battle stands does not")
end

-- The chokepoints: on each map with a window, the trigger cells part the
-- way the player goes in that window from every other way in or out.
-- `guard`: the ways out the window is about (or the way in it opens at);
-- "at:x,y" names one warp cell (a map of several rooms, as the Cliff
-- Cave, where the same destination is in more than one room).
-- The flood steps as the player does: the side walls (a cave room's
-- edge over the dark around it) refuse a step (Permissions.stepPermitted).
-- `also`: ways out on the guarded side that only lead back (a house).
-- `talk`: the people the window ends at; every cell next to them a trigger.
local CHOKE = {
  cap = {
    [1] = { guard = { "warp:VIOLET_CITY" } },
    [2] = { guard = { "edge:N" } },
    [3] = { talk = { { 8, 8 }, { 9, 8 } } },
    [4] = { guard = { "edge:E8-17" }, also = { "warp:MAHOGANY_RED_GYARADOS_SPEECH_HOUSE" } },
    [5] = { guard = { "warp:POKEMON_LEAGUE_GATE" } },
  },
  laser = {
    [1] = { guard = { "edge:W14-15" } },
    [2] = { guard = { "warp:OLIVINE_CITY" } },
    [3] = { guard = { "at:3,3" } },
    [4] = { guard = { "warp:DRAGONS_DEN_1F" } },
  },
}
-- The same for a battle's second place (`also`), by rival and battle.
local CHOKE_ALSO = {
  laser = { [4] = { guard = { "warp:POKEMON_LEAGUE_GATE" } } },
}
if root and io.open(root .. "/data/generated/maps.lua") then
  local M = dofile(root .. "/data/generated/maps.lua")
  local T = dofile(root .. "/data/generated/tilesets.lua")
  local Map = require("src.world.gen2.Map")
  local Permissions = require("src.world.gen2.Permissions")
  for _, rival in ipairs(Rivals.list()) do
    for bn, battle in ipairs(rival.battles) do
     for pi, place in ipairs(Rivals.places(rival, bn)) do
      local bt = place[1]
      local spec = pi == 1 and CHOKE[rival.key][bn] or (CHOKE_ALSO[rival.key] or {})[bn]
      ok((spec ~= nil) == (battle.lapse ~= nil),
        ("%s %d: a chokepoint rule exactly when it has a window (%s)"):format(rival.key, bn, bt.map))
      local def = spec and M[bt.map]
      if def then
        local ts = T[def.tileset]
        local W, H = def.width * 2, def.height * 2
        local label = ("%s %d on %s"):format(rival.key, bn, bt.map)
        local trig, warpAt = {}, {}
        for _, c in ipairs(bt.triggers) do trig[c[1] .. "," .. c[2]] = true end
        for _, w in ipairs(def.warps or {}) do warpAt[w.x .. "," .. w.y] = w.destMap or w.map end
        -- Walking, and Surf (a player who has it crosses water).
        local function pass(x, y)
          if x < 0 or y < 0 or x >= W or y >= H then return false end
          local okW, w = pcall(Map.defIsWalkableCell, def, ts, x, y)
          local okS, water = pcall(Map.defIsWaterCell, def, ts, x, y)
          return (okW and w) or (okS and water) or false
        end
        local function collOf(x, y)
          local okC, coll = pcall(Map.defCellTile, def, ts, x, y)
          return okC and coll or nil
        end
        local function stepOk(x, y, dir)
          local okP, allowed = pcall(Permissions.stepPermitted, collOf, x, y, dir)
          return not okP or allowed
        end
        if spec.talk then
          for _, p in ipairs(spec.talk) do
            for _, d in pairs(Rivals.DELTA) do
              local x, y = p[1] + d[1], p[2] + d[2]
              local person = false
              for _, q in ipairs(spec.talk) do if q[1] == x and q[2] == y then person = true end end
              if pass(x, y) and not person then
                ok(trig[x .. "," .. y], ("%s: (%d,%d), next to (%d,%d), is a trigger"):format(label, x, y, p[1], p[2]))
              end
            end
          end
        else
          -- The ways out: warps, and the edge cells whose step lands on a
          -- floor cell of the connected map.
          local exits = {}
          for _, w in ipairs(def.warps or {}) do
            exits[#exits + 1] = { x = w.x, y = w.y, kind = "warp:" .. tostring(w.destMap or w.map) }
          end
          local DIR = { north = { "up", "N" }, south = { "down", "S" },
            west = { "left", "W" }, east = { "right", "E" } }
          for side, c in pairs(def.connections or {}) do
            local dest = M[c.mapId or c.map]
            local dts = dest and T[dest.tileset]
            local function lands(dir, x, y)
              if not dest then return false end
              local dx, dy = Map.connectionLanding(dest, c, dir, x, y)
              local off = (c.offset or 0) * 2
              if dir == "up" or dir == "down" then
                if x - off ~= dx then return false end
              elseif y - off ~= dy then return false end
              local okW, w = pcall(Map.defIsWalkableCell, dest, dts, dx, dy)
              return okW and w
            end
            local dir, letter = DIR[side][1], DIR[side][2]
            local cells = {}
            if side == "north" then for x = 0, W - 1 do cells[#cells + 1] = { x, 0, x } end end
            if side == "south" then for x = 0, W - 1 do cells[#cells + 1] = { x, H - 1, x } end end
            if side == "west" then for y = 0, H - 1 do cells[#cells + 1] = { 0, y, y } end end
            if side == "east" then for y = 0, H - 1 do cells[#cells + 1] = { W - 1, y, y } end end
            for _, cl in ipairs(cells) do
              if pass(cl[1], cl[2]) and lands(dir, cl[1], cl[2]) then
                exits[#exits + 1] = { x = cl[1], y = cl[2], kind = "edge:" .. letter, at = cl[3] }
              end
            end
          end
          local function guarded(e)
            for _, g in ipairs(spec.guard) do
              local kind, lo, hi = g:match("^(edge:%a)(%d+)%-(%d+)$")
              if kind then
                if e.kind == kind and e.at >= tonumber(lo) and e.at <= tonumber(hi) then return true end
              elseif g == ("at:%d,%d"):format(e.x, e.y) then
                return true
              elseif e.kind == g then
                return true
              end
            end
            return false
          end
          local function allowed(e)
            if guarded(e) then return true end
            for _, a in ipairs(spec.also or {}) do if e.kind == a then return true end end
            return false
          end
          -- From each guarded way, flood with the triggers as walls (a
          -- warp cell is a way out, not a way through).
          local found = 0
          for _, e in ipairs(exits) do
            if guarded(e) then
              found = found + 1
              local seenC = { [e.x .. "," .. e.y] = true }
              local queue, head = { { e.x, e.y } }, 1
              while queue[head] do
                local c = queue[head]
                head = head + 1
                if head == 2 or not warpAt[c[1] .. "," .. c[2]] then
                  for dir, d in pairs(Rivals.DELTA) do
                    local x, y = c[1] + d[1], c[2] + d[2]
                    local k = x .. "," .. y
                    if not seenC[k] and not trig[k] and pass(x, y) and stepOk(c[1], c[2], dir) then
                      seenC[k] = true
                      queue[#queue + 1] = { x, y }
                    end
                  end
                end
              end
              local leaks = {}
              for _, o in ipairs(exits) do
                if seenC[o.x .. "," .. o.y] and not allowed(o) then
                  leaks[#leaks + 1] = ("%s (%d,%d)"):format(o.kind, o.x, o.y)
                end
              end
              ok(#leaks == 0, ("%s: from %s (%d,%d) nothing gets round the triggers (%s)"):format(
                label, e.kind, e.x, e.y, table.concat(leaks, ", ")))
            end
          end
          ok(found > 0, label .. ": the guarded way is on the map")
        end
      end
     end
    end
  end
end

-- ------------------------------------------------------------ the songs

-- Their champion songs from the last story battle before the League on
-- (gpicart, 2026-11-30): Cap's Route 26 (5), Laser's Blackthorn (4).
eq(Cap.battles[Cap.music.summitFrom].map, "ROUTE_26", "Cap's champion song starts at Route 26")
eq(Cap.battles[Cap.music.summitFrom].lapse.event, 73, "Route 26 is before the League")
eq(Laser.battles[Laser.music.summitFrom].map, "BLACKTHORN_CITY", "Laser's champion song starts at Blackthorn")
eq(Laser.battles[Laser.music.summitFrom].lapse.event, 73, "Blackthorn is before the League")
for _, r2 in ipairs({ Cap, Laser }) do
  for n7 = 1, #r2.battles do
    local want = n7 >= r2.music.summitFrom and r2.music.summit or nil
    eq(Rivals.battleSong(r2.class, r2.class .. "_" .. n7), want, ("%s battle %d's song"):format(r2.key, n7))
  end
end
eq(Rivals.battleSong("CAP", "GLEAMING_CUP"), nil, "the Cup keeps the class's song")
eq(Rivals.battleSong("RIVAL2", "RIVAL2_5"), nil, "Polished's classes are not touched")
eq(Rivals.battleSong("CAP", "CAPX_9"), nil, "another class's id is not his")

print(("polished_cart_rivals_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
