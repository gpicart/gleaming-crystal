-- The debug menu, PR 2: the party (docs/dev/debug-menu-plan.md, decision
-- 6; cart/debug/PartyEdit.lua), in the running game.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debugparty.lua
--
-- 1. Every species and form of the menu's list builds at levels 1, 50 and
--    100 with legal stats (each between 1 and 999, the HP the max), and a
--    species change keeps the level, the DVs and the nature.
-- 2. Through the menu: Debug > Party (shot: debugparty-party) > the
--    Totodile (shot: debugparty-mon): the level to 52 on the number page
--    (shot: debugparty-level), the species to Feraligatr (shot:
--    debugparty-species), a move from its pool (shots: debugparty-moves,
--    debugparty-movepool), the nature (shot: debugparty-nature), the ability (shot: debugparty-ability), the held item
--    (shot: debugparty-item), shiny, all DVs 15, the DVs' page (shot:
--    debugparty-dvs).  Each edit is checked on the mon; the stats follow.
-- 3. A move removed: the ones under it move up, no hole.
-- 4. Add a Pokemon: the party has two; the Pokedex counts it caught.
-- 5. The summary opens from the mon's page (shot: debugparty-summary).
-- 6. Copy Whitney's team: the party equals the team the game builds for
--    that battle now (species, level, moves, item, nature, ability, EVs),
--    healed and the player's (shot: debugparty-whitney).
--
-- Stand-ins, all logged: the start on Route 29 with a Totodile.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function debugModule(game, name)
  return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".debug." .. name)
end

local function top(game) return game.stack:top() end
local function isList(screen) return type(screen) == "table" and screen.screenId == "GleamingDebugList" end

-- The open list's row whose label is `label` (or starts with it).
local function rowAt(list, label)
  for i, row in ipairs(list.rows or {}) do
    if row.label == label then return i end
  end
  for i, row in ipairs(list.rows or {}) do
    if tostring(row.label):sub(1, #label) == label then return i end
  end
  return nil
end

-- The cursor to the row (walking a long way is the page jump's job: the
-- driver puts the index there), then A.
local function pick(game, label, quick)
  local list = top(game)
  if not isList(list) then return false end
  local at = rowAt(list, label)
  if not at then return false end
  if quick then
    list.index = at
    list:refresh()
  else
    for _ = 1, 60 do
      if list.index == at then break end
      L.U.tap(game, list.index < at and "down" or "up"); L.U.wait(2)
    end
  end
  L.U.tap(game, "a"); L.U.wait(10)
  return true
end

local function legal(mon)
  if not (mon and mon.stats) then return false, "no stats" end
  for _, key in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
    local v = mon.stats[key]
    if type(v) ~= "number" or v < 1 or v > 999 then return false, key .. "=" .. tostring(v) end
  end
  if mon.hp ~= mon.maxHp then return false, "hp " .. tostring(mon.hp) .. "/" .. tostring(mon.maxHp) end
  return true
end

local function moveIds(mon)
  local t = {}
  for _, m in ipairs(mon.moves or {}) do t[#t + 1] = m.id end
  return table.concat(t, ",")
end

return function(game)
  L.open("debugparty")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Debug = debugModule(game, "Debug")
  local PartyEdit = debugModule(game, "PartyEdit")
  L.check(PartyEdit.Debug == Debug, "the party module is loaded and registered")
  local Forms = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.Forms")

  -- 1. Every species and form, three levels.
  local rows = PartyEdit.speciesRows(data.pokemon, Forms.state.records)
  local bad, forms = {}, 0
  for _, r in ipairs(rows) do
    if r.form then forms = forms + 1 end
    for _, level in ipairs({ 1, 50, 100 }) do
      local mon = PartyEdit.newMon(data, save, r.species, r.form, level)
      local ok, why = legal(mon)
      if ok and mon.level ~= level then ok, why = false, "level " .. tostring(mon.level) end
      if ok and r.form and mon.form ~= r.form then ok, why = false, "form " .. tostring(mon.form) end
      if ok and #(mon.moves or {}) == 0 then ok, why = false, "no moves" end
      if not ok then bad[#bad + 1] = r.name .. " Lv" .. level .. " (" .. tostring(why) .. ")" end
    end
  end
  L.check(#bad == 0, "every species and form builds at 1, 50, 100: %d rows (%d forms)%s", #rows, forms,
    #bad > 0 and (": " .. table.concat(bad, "; ", 1, math.min(#bad, 12))) or "")
  do
    local mon = PartyEdit.newMon(data, save, "PIKACHU", nil, 40)
    mon.dvs.nature, mon.dvs.attack = "ADAMANT", 13
    PartyEdit.setSpecies(mon, data, "RAICHU", "ALOLAN_FORM")
    local ok, why = legal(mon)
    L.check(ok and mon.level == 40 and mon.dvs.nature == "ADAMANT" and mon.dvs.attack == 13
      and mon.form == "ALOLAN_FORM",
      "a species change keeps level, nature, DVs; takes the form (%s, %s, %s)", tostring(why), tostring(mon.form),
      table.concat(mon.types or {}, "/"))
  end

  -- The stand-in: Route 29, a Totodile.
  save.party = { Mon.stampOT(save, Mon.new(data, "TOTODILE", 12, {})) }
  save.gleamingDebug = nil
  world:warpToMapId("ROUTE_29", 50, 8, "down")
  L.U.wait(90)
  L.say("stand-in: Route 29, a Totodile Lv 12")
  local mon = save.party[1]

  -- 2. Through the menu.
  L.startPick(game, "Debug", 16)
  L.check(isList(top(game)), "the debug menu opens")
  L.check(pick(game, "Party"), "the root has Party")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-party")
  L.check(pick(game, "1 Totodile"), "the party's page lists the Totodile")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-mon")
  local monPage = top(game)

  -- Level 12 -> 52: right x4 on the number page.
  local hp0 = mon.maxHp
  L.check(pick(game, "Level"), "Level")
  for _ = 1, 4 do L.U.tap(game, "right"); L.U.wait(3) end
  L.U.wait(4)
  L.U.shot(game, L.out .. "/debugparty-level")
  L.U.tap(game, "a"); L.U.wait(8)
  L.check(top(game) == monPage, "the number page closes on A")
  L.check(mon.level == 52 and mon.maxHp > hp0 and legal(mon), "level 52, the stats follow (HP %d -> %d)",
    hp0, mon.maxHp)
  L.check(mon.experience == Mon.experienceForLevel(Mon.growthFor(data, data.pokemon.TOTODILE.growthRate), 52),
    "the experience is level 52's")

  -- Species: Feraligatr.
  local dvs0 = mon.dvs.attack
  L.check(pick(game, "Species"), "Species")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-species")
  L.check(pick(game, "Feraligatr", true), "Feraligatr in the list")
  L.check(top(game) == monPage, "the species list closes on A")
  L.check(mon.species == "FERALIGATR" and mon.level == 52 and mon.dvs.attack == dvs0 and legal(mon),
    "now a Feraligatr, level and DVs kept (%s)", mon.species)
  L.check(save.pokedex.caught.FERALIGATR == true, "the Pokedex counts it caught")
  L.U.wait(4)

  -- Moves: slot 1 from the pool.
  L.check(pick(game, "Moves"), "Moves")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-moves")
  L.check(pick(game, "1 "), "slot 1")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-movepool")
  local picker = top(game)
  local pool = PartyEdit.movePool(PartyEdit.defOf(data, "FERALIGATR"), data.moves)
  local want
  for _, id in ipairs(pool) do
    local known = false
    for _, m in ipairs(mon.moves) do if m.id == id then known = true end end
    if not known then want = id break end
  end
  L.check(want and pick(game, data.moves[want].name, true), "a move of its pool: %s", tostring(want))
  L.check(mon.moves[1].id == want and mon.moves[1].pp == data.moves[want].pp, "slot 1 is %s at full PP", tostring(want))
  L.check(top(game) ~= picker and isList(top(game)), "back on the moves' page")
  -- 3. A move removed, no hole.
  local before = #mon.moves
  local second = mon.moves[3] and mon.moves[3].id
  L.check(pick(game, "2 "), "slot 2")
  L.check(pick(game, "Remove"), "Remove")
  L.check(#mon.moves == before - 1 and (not second or mon.moves[2].id == second),
    "the moves under it moved up (%s)", moveIds(mon))
  local hole = false
  for i = 1, #mon.moves do if not mon.moves[i] then hole = true end end
  L.check(not hole, "no hole in the moves")
  L.U.tap(game, "b"); L.U.wait(8)
  L.check(top(game) == monPage, "back on the mon's page")

  -- Nature, ability, item, shiny, DVs.
  local atk0 = mon.stats.attack
  L.check(pick(game, "Nature"), "Nature")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-nature")
  L.check(pick(game, "Adamant", true), "Adamant")
  L.check(mon.dvs.nature == "ADAMANT" and mon.stats.attack >= atk0, "Adamant: Attack %d -> %d", atk0, mon.stats.attack)
  L.check(pick(game, "Ability"), "Ability")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-ability")
  local abilityList = top(game)
  L.check(#abilityList.rows >= 2, "the ability's rows (%d)", #abilityList.rows)
  local last = abilityList.rows[#abilityList.rows]
  L.check(pick(game, last.label, true), "the last ability: %s", tostring(last.label))
  L.check(mon.dvs.abilitySlot == 3, "the hidden slot (%s)", tostring(mon.dvs.abilitySlot))
  L.check(pick(game, "Held item"), "Held item")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-item")
  L.check(pick(game, "Leftovers", true), "Leftovers")
  L.check(mon.item == "LEFTOVERS", "holds Leftovers (%s)", tostring(mon.item))
  L.check(pick(game, "Shiny"), "Shiny")
  L.check(mon.shiny == true and mon.dvs.shiny == true, "shiny")
  L.check(pick(game, "DVs"), "DVs")
  L.check(pick(game, "All 15"), "All 15")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-dvs")
  local all = true
  for _, k in ipairs(PartyEdit.DV_ORDER) do if mon.dvs[k] ~= 15 then all = false end end
  L.check(all and mon.dvs.special == 15 and legal(mon), "all six DVs 15")
  L.U.tap(game, "b"); L.U.wait(8)
  L.U.wait(4)
  L.U.shot(game, L.out .. "/debugparty-mon-edited")
  L.check(save.gleamingDebug == true, "the edits marked the save DEBUG")

  -- 5. The summary.
  L.check(pick(game, "Summary"), "Summary")
  L.U.wait(40)
  L.check(not isList(top(game)), "the summary is on top")
  L.U.shot(game, L.out .. "/debugparty-summary")
  for _ = 1, 3 do
    if isList(top(game)) then break end
    L.U.tap(game, "b"); L.U.wait(20)
  end
  L.check(top(game) == monPage, "B goes back to the mon's page")

  -- 4. Add a Pokemon.
  L.U.tap(game, "b"); L.U.wait(8)
  L.check(pick(game, "Add a Pok\xc3\xa9mon"), "Add a Pokemon")
  L.check(pick(game, "Miltank", true), "Miltank")
  L.check(#save.party == 2 and save.party[2].species == "MILTANK" and save.party[2].level == 52,
    "the party has two, the Miltank at the party's top level (%s)", tostring(save.party[2] and save.party[2].level))
  L.check(save.party[2].ot == save.player.name, "the new one is the player's")

  -- 6. Whitney's team.
  L.check(pick(game, "Copy a trainer's team"), "Copy a trainer's team")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-trainers")
  L.check(pick(game, "Leader Whitney", true), "Leader Whitney")
  L.check(pick(game, "Whitney 1", true), "Whitney's first battle")
  local whitney = data.trainers.classes.WHITNEY
  local team = PartyEdit.battleTeam(game, whitney, 1)
  local same, why = team and #team == #save.party, nil
  for i, m in ipairs(team or {}) do
    local p = save.party[i]
    local a = { m.species, m.level, moveIds(m), tostring(m.item), m.dvs.nature, m.dvs.abilitySlot,
      m.statExp.attack }
    local b = p and { p.species, p.level, moveIds(p), tostring(p.item), p.dvs.nature, p.dvs.abilitySlot,
      p.statExp.attack }
    for k = 1, #a do
      if not b or a[k] ~= b[k] then same, why = false, string.format("slot %d field %d: %s vs %s", i, k,
        tostring(a[k]), tostring(b and b[k])) break end
    end
  end
  L.check(same, "the party is Whitney's team as built for the battle (%d)%s", #save.party, why and (": " .. why) or "")
  local healed, mine, what = true, true, ""
  for _, p in ipairs(save.party) do
    if p.hp ~= p.maxHp or p.volatile or p.cartRow then
      healed = false
      what = string.format(" (%s: %s/%s %s %s)", p.species, tostring(p.hp), tostring(p.maxHp), tostring(p.volatile),
        tostring(p.cartRow))
    end
    if p.ot ~= save.player.name then mine = false end
  end
  L.check(healed, "healed, nothing of the battle left on them%s", what)
  L.check(mine, "the player's")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debugparty-whitney")
  for _ = 1, 4 do if top(game) then L.U.tap(game, "b"); L.U.wait(8) end end
  return L.pass("the debug menu's party: every species, the edits, the copy")
end
