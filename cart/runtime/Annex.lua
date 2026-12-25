-- Trial Isle's annex: a second building on the island that
-- holds the Battle Hall and the Battle Arcade.  Not in Polished Crystal
-- 3.2.3: docs/dev/phase17-plan.md, criterion 1.
--
-- * Three new maps, made as Rogue makes Trial Isle's (a routed def copied
--   from a template, `source = "cart:<template>"`):
--     CART_TRIAL_ISLE_ANNEX  Battle Tower 1F's blocks: the Hall's desk and
--                            the Arcade's (where the Tower's clerks stand),
--                            the records sign on the centre desk, the nurse
--     CART_HALL_ROOM         Battle Tower Battle Room's: the Hall's battles
--     CART_ARCADE_ROOM       the same: the Arcade's
--   The three take Trial Isle's variant of the tower's tileset
--   (Rogue.VARIANT), whose elevator and stair quarters are walls.
-- * On the island, Indigo Plateau's building and its path pasted a second
--   time in the southern half, its door into the annex.
-- * With EXTRAS off the door is a wall: on entering the island its two door
--   blocks are swapped for the front's windows (World:changeBlock, the edit
--   `changeblock` makes, undone by the next load) and its two cells answer
--   wall for that load.
--
-- The Hall's and the Arcade's challenges are PR 2's and PR 4's; until then
-- their desks say "not yet".
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Annex"):match("^(.-)[^%.]+$")

local Rogue = require(ROOT .. "Rogue")
local L = require(ROOT .. "annex.Lines")
local Hall = require(ROOT .. "annex.Hall")
local Brains = require(ROOT .. "annex.Brains")
local Arcade = require(ROOT .. "annex.Arcade")
local RomLines = require(ROOT .. "RomLines")

local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local Annex = {}
Annex.L = L
Annex.Hall = Hall
-- The Battle Tower 1F's lines both games reuse.
Annex.ROM = RomLines.table({
  waiting = PLACE["BattleTower1FContinueChallenge.ResumeChallenge#1"],
  void = PLACE["BattleTower1FContinueChallenge.LeftWithoutSaving2#1"],
  congrats = PLACE["BattleTower1FContinueChallenge.WonChallenge2#1"],
  serveAgain = PLACE["Script_CommitBattleTowerResult.WeHopeToServeYouAgain#1"],
  choose = PLACE["BattleTower1FReceptionistScript.Challenge#1"],
  willSave = PLACE["BattleTower1FReceptionistScript.Challenge#2"],
  thisWay = PLACE["Script_ReturnToBattleTowerChallenge#1"],
  saveEnd = PLACE["Script_BattleRoomLoop.DontBattleNextOpponent#1"],
}, {})
Annex.OP = "cart_annex"
Annex.PREFIX = "cart:annex:"
Annex.state = {}

Annex.LOBBY = "CART_TRIAL_ISLE_ANNEX"
Annex.HALL_ROOM, Annex.ARCADE_ROOM = "CART_HALL_ROOM", "CART_ARCADE_ROOM"

-- The island's second building: Indigo Plateau's (blocks 3-8 of rows 0-2)
-- at blocks 14-19 of rows 9-11, and its path (blocks 4-7 of row 3) on row
-- 12.  Its door is cells 33-34 of row 23, the island's warps 3 and 4.
Annex.PASTES = {
  { from = "INDIGO_PLATEAU", x = 3, y = 0, w = 6, h = 3, toX = 14, toY = 9 },
  { from = "INDIGO_PLATEAU", x = 4, y = 3, w = 4, h = 1, toX = 15, toY = 12 },
}
Annex.DOOR = { { 33, 23 }, { 34, 23 } }
-- The door's two blocks (x, y, the door block) and the plain front wall
-- that stands in for each with EXTRAS off.
Annex.SHUT = { { 16, 11, 0x52, 0x68 }, { 17, 11, 0x53, 0x69 } }

Annex.MAPS = {
  { id = Annex.LOBBY, template = "BATTLE_TOWER_1F", group = 9, number = 43,
    keepWarps = 2, exits = { 3, 4 } },
  -- The rooms run on entry and are left by script; their carpet leads to
  -- the lobby only if a script ever left the player there.
  { id = Annex.HALL_ROOM, template = "BATTLE_TOWER_BATTLE_ROOM", group = 9, number = 44 },
  { id = Annex.ARCADE_ROOM, template = "BATTLE_TOWER_BATTLE_ROOM", group = 9, number = 45 },
}

-- Where people stand and the player lands.
Annex.AT = {
  hallDesk = { 14, 8, "down" }, arcadeDesk = { 18, 8, "down" }, nurse = { 6, 8, "down" },
  records = { 9, 7 }, isleSign = { 35, 25 },
  lobbyLanding = { 10, 14 }, roomLanding = { 4, 6 }, opponent = { 4, 2, "down" },
  hallFront = { 14, 10 }, arcadeFront = { 18, 10 },
}
-- The rooms' opponents, hidden by their flags until a battle shows them.
Annex.FIRST_EVENT = 4110
Annex.OPPONENT = 1
Annex.NURSE_SPRITE, Annex.DESK_SPRITE = "SPRITE_NURSE", "SPRITE_RECEPTIONIST"

local function deepcopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = deepcopy(x) end
  return out
end

function Annex.key(what) return Annex.PREFIX .. what end

function Annex.isInside(mapId)
  return mapId == Annex.LOBBY or mapId == Annex.HALL_ROOM or mapId == Annex.ARCADE_ROOM
end

local function paste(def, src, p)
  for y = 0, p.h - 1 do
    for x = 0, p.w - 1 do
      def.blocks[(p.toY + y) * def.width + (p.toX + x) + 1] = src.blocks[(p.y + y) * src.width + (p.x + x) + 1]
    end
  end
end

-- The island's second building, its door, and the three maps, once.
-- Returns how many maps were made.
function Annex.makeMaps(maps, tilesets)
  if type(maps) ~= "table" then return 0 end
  Rogue.makeMaps(maps, tilesets)
  local isle = maps[Rogue.ISLE]
  if not isle then return 0 end
  local OrangeGyms = require(ROOT .. "OrangeGyms")
  local made = 0
  local landmark = isle.landmark
  for _, spec in ipairs(Annex.MAPS) do
    if not maps[spec.id] and maps[spec.template] then
      local exitMap = spec.id == Annex.LOBBY and Rogue.ISLE or Annex.LOBBY
      local exitWarp = spec.id == Annex.LOBBY and 3 or 1
      local def = OrangeGyms.newMap(maps, { id = spec.id, template = spec.template, group = spec.group,
        map = spec.number, landmark = landmark, exit = { map = exitMap, warp = exitWarp } })
      def.signName = Rogue.NAME
      def.blocks = deepcopy(def.blocks)
      if spec.keepWarps then
        for i = #def.warps, spec.keepWarps + 1, -1 do table.remove(def.warps, i) end
      end
      for i, n in ipairs(spec.exits or {}) do
        if def.warps[i] then def.warps[i].destWarp = n end
      end
      maps[spec.id] = def
      made = made + 1
    end
  end
  if made > 0 then
    isle.blocks = deepcopy(isle.blocks)
    for _, p in ipairs(Annex.PASTES) do paste(isle, maps[p.from], p) end
    isle.warps = isle.warps or {}
    for i, d in ipairs(Annex.DOOR) do
      local w = { x = d[1], y = d[2], destMap = Annex.LOBBY, destWarp = i }
      local found = false
      for _, old in ipairs(isle.warps) do
        if old.x == w.x and old.y == w.y then found = true end
      end
      if not found then isle.warps[#isle.warps + 1] = w end
    end
    -- The warps' numbers, now that every map exists.
    for _, id in ipairs({ Rogue.ISLE, Annex.LOBBY, Annex.HALL_ROOM, Annex.ARCADE_ROOM }) do
      for _, w in ipairs(maps[id] and maps[id].warps or {}) do
        local dest = maps[w.destMap]
        w.destGroup, w.destMapNum = dest and dest.group, dest and dest.map
      end
    end
    if tilesets and Rogue.variant(tilesets, maps) then
      for _, spec in ipairs(Annex.MAPS) do
        local def = maps[spec.id]
        def.baseTileset = def.baseTileset or def.tileset
        def.tileset = Rogue.VARIANT
      end
    end
  end
  return made
end

local function sign(def, x, y, scriptKey, tag)
  def.bgEvents = def.bgEvents or {}
  for i = #def.bgEvents, 1, -1 do
    local b = def.bgEvents[i]
    if b.x == x and b.y == y then table.remove(def.bgEvents, i) end
  end
  def.bgEvents[#def.bgEvents + 1] = { x = x, y = y, event = "BGEVENT_READ", kind = 0,
    scriptKey = scriptKey, cartAnnex = tag }
end

local function talk(what)
  return { { op = "faceplayer" }, { op = "opentext" }, { op = Annex.OP, what = what },
    { op = "closetext" }, { op = "end" } }
end

local function read(what)
  return { { op = "opentext" }, { op = Annex.OP, what = what }, { op = "closetext" }, { op = "end" } }
end

-- Everything, once: the maps, the people, the signs, their scripts.
-- Returns how many objects went in.
function Annex.install(maps, scripts, text, sprites, tilesets)
  if type(maps) ~= "table" then return 0 end
  Annex.makeMaps(maps, tilesets)
  local object = require(ROOT .. "OrangeGyms").object
  local added = 0
  local function person(mapId, at, sprite, what, extra)
    local def = maps[mapId]
    if not def then return nil end
    def.objects = def.objects or {}
    for i, o in ipairs(def.objects) do if o.cartAnnex == what then return i end end
    local index = #def.objects + 1
    local fields = { scriptKey = Annex.key(what), cartAnnex = what }
    for k, v in pairs(extra or {}) do fields[k] = v end
    def.objects[index] = object(index, at[1], at[2], sprite, at[3] or "down", sprites, fields)
    added = added + 1
    return index
  end
  local A = Annex.AT
  person(Annex.LOBBY, A.hallDesk, Annex.DESK_SPRITE, "hallDesk")
  person(Annex.LOBBY, A.arcadeDesk, Annex.DESK_SPRITE, "arcadeDesk")
  person(Annex.LOBBY, A.nurse, Annex.NURSE_SPRITE, "nurse")
  for i, id in ipairs({ Annex.HALL_ROOM, Annex.ARCADE_ROOM }) do
    person(id, A.opponent, Annex.NURSE_SPRITE, "opponent",
      { eventFlag = Annex.FIRST_EVENT + i - 1, scriptKey = nil })
  end
  if maps[Annex.LOBBY] then sign(maps[Annex.LOBBY], A.records[1], A.records[2], Annex.key("records"), "records") end
  if maps[Rogue.ISLE] then sign(maps[Rogue.ISLE], A.isleSign[1], A.isleSign[2], Annex.key("sign"), "sign") end
  if scripts then
    scripts[Annex.key("hallDesk")] = talk("hallDesk")
    scripts[Annex.key("arcadeDesk")] = talk("arcadeDesk")
    scripts[Annex.key("nurse")] = talk("nurse")
    scripts[Annex.key("records")] = read("records")
    scripts[Annex.key("sign")] = { { op = "jumptext", text = Annex.key("sign") } }
    scripts[Annex.key("shut")] = { { op = "jumptext", text = Annex.key("shut") } }
  end
  if text then
    text[Annex.key("sign")] = L.sign .. "{DONE}"
    text[Annex.key("shut")] = L.shut .. "{DONE}"
  end
  return added
end

-- ------------------------------------------------------------ the scenes

local function S() return require("src.script.gen2.Specials").shared end

local function show(vm, text, values)
  vm:showRaw(Rogue.fill(text, values))
end

local function yesNo(vm, text, values)
  S().showRawHeld(vm, Rogue.fill(text, values))
  return coroutine.yield({ kind = "yesorno" }) and true or false
end

function Annex.nurseScene(vm, _run, env)
  if not yesNo(vm, L.nurse) then return show(vm, L.nurseNo) end
  env.heal()
  show(vm, L.nurseDone)
end

-- The records: each game's streak and record (0 until PR 4 for the
-- Arcade).
function Annex.recordsValues(save, speciesName)
  local h = save and save.gleamingHall or {}
  local a = save and save.gleamingArcade or {}
  local owner = h.owner and h.owner.species
  local mon = owner and (speciesName and speciesName(owner) or owner) or "no one yet"
  local function marks(key)
    return (Brains.beaten(save, key, "gold") and L.brainGold)
      or (Brains.beaten(save, key, "silver") and L.brainSilver) or L.brainNone
  end
  return { HCUR = h.streak or 0, HTOP = h.record or 0, HMON = mon, HBRAIN = marks(Hall.BRAIN),
    ACUR = a.streak or 0, ATOP = a.record or 0, ABRAIN = marks(Arcade.BRAIN) }
end

function Annex.recordsScene(vm, _run, env)
  show(vm, L.records, Annex.recordsValues(env.save(), env.speciesName))
end

-- ------------------------------------------------------------ the Hall

-- As Rogue's: nothing is said until the map is on screen
-- (docs/dev/trial-isle-entrance-plan.md, decision 1).
local function warp(run, env, mapId, at, facing)
  local def = env.maps()[mapId]
  run("closetext", {})
  run("warpfacing", { facing = facing or Rogue.DOWN, group = def.group, map = def.map, x = at[1], y = at[2] })
  if env.arrive then env.arrive(Annex.state.vm) end
end
Annex.warp = warp

-- Into the room, unless the player already stands in it (between two
-- battles the room stays as it is); then the beat of the room empty.
local function intoRoom(vm, run, env, mapId)
  if not (env.onMap and env.onMap(mapId)) then
    warp(run, env, mapId, Annex.AT.roomLanding, Rogue.UP)
    if env.wait then env.wait(vm, Rogue.BEAT) end
  end
end
Annex.intoRoom = intoRoom

-- The Hall's desk: a pending prize, a challenge voided or resumed, or a new
-- one (the Pokemon chosen, the game saved, the room).
function Annex.hallDeskScene(vm, run, env)
  local save = env.save()
  local s = Hall.state(save)
  local R = Annex.ROM
  if s.prize then
    show(vm, L.prizeWait)
    if not Annex.givePrize(vm, env, s) then return end
  end
  local a = s.active
  if a and a.where == "room" then
    -- Left the room without saving (a reset): the challenge is lost.
    show(vm, R.void)
    Hall.finish(save, "void")
    env.writeHall(save)
    return "void"
  end
  if a and a.where == "saved" then
    show(vm, R.waiting)
    local slot = Hall.ownerSlot(s, save.party)
    if not slot then
      show(vm, L.hallGone)
      Hall.finish(save, "void")
      env.writeHall(save)
      return "void"
    end
    a.slot, a.where = slot, "room"
    env.writeHall(save)
    show(vm, R.thisWay)
    return Annex.hallRoom(vm, run, env)
  end
  show(vm, L.hallHello)
  show(vm, L.hallRules)
  if not yesNo(vm, L.hallAsk) then return show(vm, R.serveAgain) end
  show(vm, R.choose)
  local slot = env.selectOne(vm, L.hallChoose)
  local mon = slot and save.party[slot]
  if not mon then return show(vm, R.serveAgain) end
  if s.owner and not Hall.isOwner(s, mon) and Hall.hasRanks(s) then
    if not yesNo(vm, L.hallReset, { MON = env.monName(mon) }) then return show(vm, R.serveAgain) end
  end
  show(vm, R.willSave)
  if not env.quickSave(vm) then return show(vm, R.serveAgain) end
  Hall.enter(save, mon)
  Hall.start(save, slot)
  env.writeHall(save)
  show(vm, R.thisWay)
  return Annex.hallRoom(vm, run, env)
end

-- The room's opponent dressed in `sprite` (nil: as he is), always hidden:
-- he walks in by the door when his battle comes (Rogue.personIn).
function Annex.dressRoom(env, mapId, sprite)
  local def = env.maps()[mapId]
  local opp = def and def.objects and def.objects[Annex.OPPONENT]
  local flag = Annex.FIRST_EVENT + (mapId == Annex.ARCADE_ROOM and 1 or 0)
  env.setEvent(flag, true)
  if opp then opp.x, opp.y = Annex.AT.opponent[1], Annex.AT.opponent[2] end
  if opp and sprite then
    local sp = env.sprites()[sprite]
    opp.sprite = sprite
    opp.spriteId = sp and sp.index or opp.spriteId
    opp.palette = sp and sp.palette or opp.palette
    opp.paletteId = sp and sp.paletteId or opp.paletteId
  end
end

function Annex.typeName(env, typeId)
  return env.typeName and env.typeName(typeId) or typeId
end

-- Argenta as the Hall's opponent for `medal`: the trainer (her lines,
-- "again" when the medal's flag is set) and her team, or nil when a member
-- is not in the pool (a random set then, as the Tower's brains fall back).
function Annex.hallBrain(env, medal)
  return Annex.brainTrainer(env, Hall.BRAIN, medal)
end

-- A brain as an opponent: the trainer (her lines for the medal) and her
-- team's picks, or nil when a member is not in the pool.
function Annex.brainTrainer(env, key, medal)
  local brain = Brains.byKey(key)
  local picks = Brains.team(env.tower().tiers, brain, medal)
  if not picks then return nil end
  local lines = L[brain.key][medal]
  local again = Brains.beaten(env.save(), brain.key, medal)
  return {
    name = brain.name, class = brain.class, sprite = brain.sprite, brain = brain.key, medal = medal,
    greeting = again and lines.again or lines.greeting, winText = lines.won, lossText = lines.lost,
  }, picks
end

-- One battle of the Hall on `typeId`: the trainer (Argenta at the 50th and
-- the 170th win), the set, the room, the battle.  "win", "lose" or
-- "aborted", and the brain's medal when she was the opponent.
function Annex.hallBattle(vm, run, env, typeId)
  local save = env.save()
  local s = Hall.state(save)
  local a = s.active
  local tower = env.tower()
  local rank = Hall.rank(s, typeId)
  local level = Hall.level(rank)
  local medal = Hall.brainFor(s.streak)
  local trainer, picks = nil, nil
  if medal then trainer, picks = Annex.hallBrain(env, medal) end
  local ev = Hall.evs(rank, a.battle)
  local sprite
  if trainer then
    ev = Hall.MAX_EV
    sprite = trainer.sprite
  else
    medal = nil
    local index = Hall.pickTrainer(a, env.numTrainers(), env.random)
    a.trainers[#a.trainers + 1] = index
    trainer = tower.trainers[index + 1] or { name = "?", class = "TOWERTYCOON" }
    local pick = Hall.pickSet(env.hallSets(), typeId, rank, a.last, env.random)
    if pick then Hall.remember(a, pick) end
    picks = { pick }
    sprite = (tower.classSprites or {})[trainer.class]
  end
  env.writeHall(save)
  Annex.dressRoom(env, Annex.HALL_ROOM, sprite)
  intoRoom(vm, run, env, Annex.HALL_ROOM)
  if medal then
    show(vm, L.hallBrain, { N = a.battle + 1 })
  else
    show(vm, L.hallNext, { N = a.battle + 1, TYPE = Annex.typeName(env, typeId), LV = level })
  end
  Rogue.personIn(vm, run, env, Annex.OPPONENT, medal and Rogue.BOSS_BEAT or 0)
  local mine = env.entrants({ save.party[a.slot] }, Hall.PLAYER_LEVEL)
  local foes = env.buildSets(picks, env.foeLevel and env.foeLevel(level) or level, ev)
  local outcome = env.facilityBattle(vm, trainer, mine, foes)
  if outcome == "win" then Rogue.personOut(vm, run, env, Annex.OPPONENT) end
  Annex.dressRoom(env, Annex.HALL_ROOM, nil)
  if outcome == "win" and medal then
    Brains.setBeaten(save, Hall.BRAIN, medal)
    show(vm, L.brainBeat)
  end
  return outcome, medal
end

-- The Hall's points paid, the prize, back to the lobby.
function Annex.givePrize(vm, env, s, item)
  item = item or Hall.PRIZE
  local ok = env.giveItem(item)
  if not ok then
    s.prize = true
    show(vm, L.full)
    return false
  end
  s.prize = nil
  show(vm, L.got, { ITEM = env.itemName(item) or item })
  return true
end

function Annex.hallOver(vm, run, env, how)
  local save = env.save()
  local s = Hall.state(save)
  local points = Hall.finish(save, how)
  env.giveBP(points)
  env.writeHall(save)
  env.heal()
  warp(run, env, Annex.LOBBY, Annex.AT.hallFront, Rogue.UP)
  if how == "won" then
    show(vm, L.hallWon)
    show(vm, Annex.ROM.congrats)
    Annex.givePrize(vm, env, s)
  else
    show(vm, L.hallLost)
  end
  show(vm, L.hallBp, { BP = points })
  return how
end

-- The room: a type, a battle, until ten wins, a loss, or the session saved
-- and ended (B on the type list).
function Annex.hallRoom(vm, run, env)
  local save = env.save()
  local s = Hall.state(save)
  local a = s.active
  Annex.dressRoom(env, Annex.HALL_ROOM, nil)
  warp(run, env, Annex.HALL_ROOM, Annex.AT.roomLanding, Rogue.UP)
  if env.wait then env.wait(vm, Rogue.BEAT) end
  while a and a.battle < Hall.BATTLES do
    local typeId = env.pickType(vm, s.ranks, a.lastType)
    if not typeId then
      if yesNo(vm, Annex.ROM.saveEnd) then
        a.where = "saved"
        env.writeHall(save)
        env.heal()
        warp(run, env, Annex.LOBBY, Annex.AT.hallFront, Rogue.UP)
        show(vm, L.hallSaved)
        return "saved"
      end
    else
      a.lastType = typeId
      local outcome = Annex.hallBattle(vm, run, env, typeId)
      if outcome == "aborted" then return "aborted" end
      if outcome ~= "win" then return Annex.hallOver(vm, run, env, "lost") end
      local rank, points, done = Hall.win(save, typeId)
      env.writeHall(save)
      show(vm, L.hallRankUp, { TYPE = Annex.typeName(env, typeId), N = rank, BP = points })
      if done then return Annex.hallOver(vm, run, env, "won") end
    end
  end
  return nil
end

-- ------------------------------------------------------------ the Arcade

-- The entered mons found again in the party by identity, each in a slot of
-- its own; nil when one is gone.
function Annex.arcadeSlots(party, owners)
  local used, slots = {}, {}
  for i, owner in ipairs(owners or {}) do
    local found
    for j, mon in ipairs(party or {}) do
      if not used[j] and not (type(mon) == "table" and mon.isEgg) and Hall.isOwner({ owner = owner }, mon) then
        found = j
        break
      end
    end
    if not found then return nil end
    used[found], slots[i] = true, found
  end
  return slots
end

-- The Arcade's desk: a pending prize, a challenge voided or resumed, or a
-- new one: three entered (the Tower's party menu and clauses), the save,
-- the room.
function Annex.arcadeDeskScene(vm, run, env)
  local save = env.save()
  local s = Arcade.state(save)
  local R = Annex.ROM
  if s.prize then
    show(vm, L.prizeWait)
    if not Annex.givePrize(vm, env, s, Arcade.PRIZE) then return end
  end
  local a = s.active
  if a and a.where == "room" then
    show(vm, R.void)
    Arcade.finish(save, "void")
    env.writeArcade(save)
    return "void"
  end
  if a and a.where == "saved" then
    show(vm, R.waiting)
    local slots = Annex.arcadeSlots(save.party, a.owners)
    if not slots then
      show(vm, L.arcadeGone)
      Arcade.finish(save, "void")
      env.writeArcade(save)
      return "void"
    end
    a.slots, a.where = slots, "room"
    env.writeArcade(save)
    show(vm, R.thisWay)
    return Annex.arcadeRoom(vm, run, env)
  end
  show(vm, L.arcadeHello)
  show(vm, L.arcadeRules)
  if not yesNo(vm, L.arcadeAsk) then return show(vm, R.serveAgain) end
  show(vm, R.choose)
  local slots = env.select(vm, Arcade.PARTY)
  if not slots then return show(vm, R.serveAgain) end
  show(vm, R.willSave)
  if not env.quickSave(vm) then return show(vm, R.serveAgain) end
  local owners = {}
  for i, slot in ipairs(slots) do owners[i] = Hall.ownerOf(save.party[slot]) end
  Arcade.start(save, slots, owners)
  env.writeArcade(save)
  show(vm, R.thisWay)
  return Annex.arcadeRoom(vm, run, env)
end

-- The landed panel's lines: the stop, then what it does.
function Annex.panelLines(panel)
  local e = L.effect[panel.effect] or ""
  local def = panel.def
  if def.mons or def.level then return (L.who[panel.who] or "") .. "\n" .. e end
  if def.stage then return (L.lead[panel.who] or "") .. "\n" .. e end
  return e
end

-- The roulette (PR 5 draws the board): the panel, shown.
function Annex.arcadeRoll(vm, env, a)
  local board = Arcade.board(a.streak or 0)
  local id = env.roll and env.roll(vm, board, a) or Arcade.roll(board, env.random)
  local panel = Arcade.panel(id) or Arcade.panel("NOTHING")
  show(vm, L.arcadeStop, { LABEL = panel.def.label })
  show(vm, Annex.panelLines(panel))
  return panel
end

-- One battle of the Arcade: the trainer (Dahlia as the seventh of the
-- challenge begun on 14, 35, 56...), the foe's three of the Tower's tiers by
-- the battle's points, the roulette, the effect, the battle.
-- "win", "lose" or "aborted".
function Annex.arcadeBattle(vm, run, env)
  local save = env.save()
  local s = Arcade.state(save)
  local a = s.active
  local tower = env.tower()
  local medal = Arcade.brainFor(a.streak, a.battle)
  local trainer, picks
  if medal then trainer, picks = Annex.brainTrainer(env, Arcade.BRAIN, medal) end
  local sprite, ev
  if trainer then
    sprite, ev = trainer.sprite, Hall.MAX_EV
  else
    medal = nil
    local index = Hall.pickTrainer(a, env.numTrainers(), env.random)
    a.trainers[#a.trainers + 1] = index
    trainer = tower.trainers[index + 1] or { name = "?", class = "TOWERTYCOON" }
    local seen = {}
    for _, party in ipairs(a.otParties or {}) do
      for _, p in ipairs(party) do seen[#seen + 1] = p end
    end
    picks = env.drawTeam(Arcade.points(a.streak, a.battle), seen)
    sprite, ev = (tower.classSprites or {})[trainer.class], env.arcadeEvs(a)
  end
  Arcade.remember(a, picks)
  env.writeArcade(save)
  Annex.dressRoom(env, Annex.ARCADE_ROOM, sprite)
  intoRoom(vm, run, env, Annex.ARCADE_ROOM)
  if medal then
    show(vm, L.arcadeBrain)
  else
    show(vm, L.arcadeNext, { N = a.battle + 1 })
  end
  Rogue.personIn(vm, run, env, Annex.OPPONENT, medal and Rogue.BOSS_BEAT or 0)
  local panel = Annex.arcadeRoll(vm, env, a)
  Arcade.applyPoints(panel, a)
  env.writeArcade(save)
  local levels = Arcade.levels(panel)
  local list = {}
  for i, slot in ipairs(a.slots or {}) do list[i] = save.party[slot] end
  local mine = env.entrants(list, levels.player)
  local foeLevel = env.foeLevel and env.foeLevel(levels.foe, panel) or levels.foe
  local foes = env.buildSets(picks, foeLevel, ev)
  mine, foes = Arcade.swap(panel, mine, foes)
  Arcade.applyMons(panel, { player = mine, foe = foes }, env.monCtx())
  Annex.state.field = Arcade.field(panel)
  local outcome = env.facilityBattle(vm, trainer, mine, foes)
  Annex.state.field = nil
  if outcome == "win" then Rogue.personOut(vm, run, env, Annex.OPPONENT) end
  Annex.dressRoom(env, Annex.ARCADE_ROOM, nil)
  if outcome == "win" and medal then
    Brains.setBeaten(save, Arcade.BRAIN, medal)
    show(vm, L.arcadeBeat)
  end
  return outcome, medal
end

function Annex.arcadeOver(vm, run, env, how)
  local save = env.save()
  local s = Arcade.state(save)
  local points = Arcade.finish(save, how)
  env.giveBP(points)
  env.writeArcade(save)
  env.heal()
  warp(run, env, Annex.LOBBY, Annex.AT.arcadeFront, Rogue.UP)
  if how == "won" then
    show(vm, L.arcadeWon)
    show(vm, Annex.ROM.congrats)
    Annex.givePrize(vm, env, s, Arcade.PRIZE)
  else
    show(vm, L.arcadeLost)
  end
  show(vm, L.arcadeBp, { BP = points })
  return how
end

-- The room: seven battles; between two, the Tower's "Save and end the
-- session?" (yes: saved, back to the lobby).
function Annex.arcadeRoom(vm, run, env)
  local save = env.save()
  local s = Arcade.state(save)
  local a = s.active
  Annex.dressRoom(env, Annex.ARCADE_ROOM, nil)
  warp(run, env, Annex.ARCADE_ROOM, Annex.AT.roomLanding, Rogue.UP)
  if env.wait then env.wait(vm, Rogue.BEAT) end
  local first = true
  while a and a.battle < Arcade.BATTLES do
    if not first and yesNo(vm, Annex.ROM.saveEnd) then
      a.where = "saved"
      env.writeArcade(save)
      env.heal()
      warp(run, env, Annex.LOBBY, Annex.AT.arcadeFront, Rogue.UP)
      show(vm, L.arcadeSaved)
      return "saved"
    end
    first = false
    local outcome = Annex.arcadeBattle(vm, run, env)
    if outcome == "aborted" then return "aborted" end
    if outcome ~= "win" then return Annex.arcadeOver(vm, run, env, "lost") end
    local points, done = Arcade.win(save)
    env.writeArcade(save)
    show(vm, L.arcadeWin, { BP = points })
    if done then return Annex.arcadeOver(vm, run, env, "won") end
  end
  return nil
end

Annex.SCENES = {
  nurse = Annex.nurseScene, records = Annex.recordsScene,
  hallDesk = Annex.hallDeskScene, arcadeDesk = Annex.arcadeDeskScene,
}

-- The weather or the stat stage of an Arcade panel on the engine's battle:
-- five turns of weather as a weather move starts them, +1 on a side's lead.
Annex.STAT_NAMES = { attack = "Attack", defense = "Defense", speed = "Speed" }
function Annex.applyField(b, field)
  local Strings = require("src.core.Strings")
  local Effects = require("src.battle.gen2.Effects")
  if field.weather then
    b.weather = field.weather
    b.weatherTurns = Effects.WEATHER_TURNS or 5
    local label = (Effects.WEATHER_START_TEXT or {})[field.weather]
    b:emit({ kind = "weather", weather = field.weather, text = label and b:romText(label) or nil })
  end
  for side, stats in pairs(field.stages or {}) do
    local mon = side == "enemy" and b.enemy or b.player
    for stat, n in pairs(stats) do
      b.stages[side][stat] = math.min(6, (b.stages[side][stat] or 0) + n)
      local name = mon and b.battlerName and b:battlerName(mon) or "?"
      b:emit({ kind = "message", text = Strings("%s's " .. (Annex.STAT_NAMES[stat] or stat) .. "\nrose!", name) })
    end
  end
end

-- ------------------------------------------------------------ the gate

-- With EXTRAS off, the island's annex door is the front's plain wall: the
-- two blocks drawn as the front's windows, and the two door cells walls
-- for this load of the map (the loaded map's own collision answer; the
-- blocks swap gives the windows' floor quarter there otherwise).
Annex.COLL_WALL = 0x07
function Annex.shutDoor(world)
  local n = 0
  for _, s in ipairs(Annex.SHUT) do
    if world:changeBlock(s[1], s[2], s[4]) then n = n + 1 end
  end
  local map = world.map
  if map and not map.cartAnnexShut then
    local cellCollision = Patch.original(map, "cellCollision")
    Patch.wrap(map, "cellCollision", function(self, cx, cy)
      for _, d in ipairs(Annex.DOOR) do
        if cx == d[1] and cy == d[2] then return Annex.COLL_WALL end
      end
      return cellCollision(self, cx, cy)
    end)
    map.cartAnnexShut = true
  end
  return n
end

-- ------------------------------------------------------------ the game

-- The game's side of the scenes: Trial Isle's (Rogue.env) and the Tower's
-- engine (TowerChallenge) for the battles.
function Annex.env(mod, base)
  local T = require(ROOT .. "TowerChallenge")
  local BattleTower = require(ROOT .. "BattleTower")
  local EngineSpecials = require("src.script.gen2.Specials")
  local function game() return mod.game end
  local function data() return game() and game().data or {} end
  local env = setmetatable({}, { __index = base })
  local byType
  function env.tower() return T.data or {} end
  -- The player stands on map `id` now.
  function env.onMap(id)
    local world = game() and game().world
    return world and world.map and world.map.id == id or false
  end
  function env.numTrainers() return BattleTower.NUM_TRAINERS end
  function env.random(n) return T.random(n) end
  -- The pool's sets by their species' types (both), once.
  function env.hallSets()
    if not byType then
      local pokemon = data().pokemon or {}
      byType = Hall.setsByType(env.tower().tiers, function(species)
        local def = pokemon[species]
        return def and def.types
      end)
    end
    return byType
  end
  function env.typeName(typeId)
    local Specials = Annex.state.Specials
    local names = Specials and Specials.state and Specials.state.typeNames or {}
    return names[typeId] or typeId
  end
  function env.entrants(list, level)
    local out = {}
    for _, mon in ipairs(list) do
      if type(mon) == "table" then out[#out + 1] = T.entrant(data(), mon, level, T.env) end
    end
    return out
  end
  function env.buildSets(picks, level, ev)
    return T.buildSets(data(), picks, level, ev)
  end
  -- The opponent's greeting, then the battle as the Tower's: copies of the
  -- party, no white-out, the opponent's won and lost lines.
  function env.facilityBattle(vm, trainer, mine, foes)
    if #mine == 0 or #foes == 0 then return "win" end
    local tower = env.tower()
    local romText = Rogue.state.romText or {}
    local _, count = T.lineLabel(tower, trainer.class, 1, 0)
    local line = (trainer.class == "TOWERTYCOON" or trainer.class == "FACTORYHEAD") and 0
      or T.random(math.max(1, count or 1))
    -- The ROM's lines end in their terminator, which a raw text box shows.
    local function clean(text)
      if type(text) ~= "string" then return text end
      return (text:gsub("{DONE}", ""):gsub("{PROMPT}", ""))
    end
    local greeting = clean(trainer.greeting or romText[T.lineLabel(tower, trainer.class, 1, line) or ""])
    if greeting then vm:showRaw(greeting) end
    local classes = data().trainers and data().trainers.classes or {}
    local class = classes[trainer.class] or {}
    local className = class.name or trainer.class
    local world = game().world
    local outcome = EngineSpecials.block(vm, function(done)
      world:startBattle({
        battleTower = true,
        party = mine,
        trainer = {
          class = class.index, classId = trainer.class, memberId = "BATTLE_ANNEX",
          name = className .. " " .. trainer.name, trainerName = trainer.name, className = className,
          party = foes, baseMoney = 0, attributes = class.attributes, items = {},
          winText = clean(trainer.winText or romText[T.lineLabel(tower, trainer.class, 3, line) or ""]),
          lossText = clean(trainer.lossText or romText[T.lineLabel(tower, trainer.class, 2, line) or ""]),
        },
      }, function(result) done(result or "lose") end)
    end)
    T.heal(env.save().party)
    if Annex.state.vm and Annex.state.vm.aborted then return "aborted" end
    return outcome
  end
  -- The Tower's party menu for `length` (one in the Hall); the slots or nil.
  function env.select(vm, length, prompt)
    local g = game()
    local picked = EngineSpecials.block(vm, function(done) T.selectParticipants(g, done, nil, length, prompt) end)
    if type(picked) == "table" and #picked == length then return picked end
    return nil
  end
  function env.selectOne(vm, prompt)
    local picked = env.select(vm, 1, prompt)
    return picked and picked[1]
  end
  -- TryQuickSave: the game saved (after the overwrite question).
  function env.quickSave(vm)
    local H = EngineSpecials.HANDLERS or {}
    if not H.TryQuickSave then return true end
    H.TryQuickSave(vm)
    return (vm.scriptVar or 0) ~= 0
  end
  -- The Hall's type list; the type, or nil on B.
  function env.pickType(vm, ranks, last)
    local g = game()
    local Screens = require("src.ui.Screens")
    local index = 1
    for i, id in ipairs(Hall.TYPES) do if id == last then index = i end end
    local picked = EngineSpecials.block(vm, function(done)
      local stack = g.stack
      local ok = pcall(Screens.push, g, "GleamingHallTypes", {
        ranks = ranks, index = index,
        onChoose = function(id) if stack then stack:pop() end done(id) end,
        onCancel = function() if stack then stack:pop() end done(false) end,
      })
      if not ok then done(Hall.TYPES[index]) end
    end)
    return picked or nil
  end
  function env.giveBP(points)
    if (points or 0) <= 0 then return end
    local give = BattleTower.env.giveBP
    if give then return give(points) end
    local save = env.save()
    save.cartBattlePoints = math.min(Hall.MAX_BP, (save.cartBattlePoints or 0) + points)
  end
  -- The Hall's state written into the save file on disk at once, as the
  -- Tower's SRAM block is: a reset in the room finds the challenge on the
  -- next CONTINUE.
  function env.writeHall(save)
    local Save = require("src.core.gen2.Save")
    if not (save and Save.exists(save.version)) then return end
    local disk = Save.load(save.version)
    if not disk then return end
    disk.gleamingHall = BattleTower.copy(save.gleamingHall)
    Save.save(disk)
  end
  function env.writeArcade(save)
    local Save = require("src.core.gen2.Save")
    if not (save and Save.exists(save.version)) then return end
    local disk = Save.load(save.version)
    if not disk then return end
    disk.gleamingArcade = BattleTower.copy(save.gleamingArcade)
    Save.save(disk)
  end
  -- The Arcade's foes: the Tower's tiers for the battle's points, a legal
  -- team repeating none of the last three.
  function env.drawTeam(bp, seen)
    local d = env.tower()
    return T.drawTeam(d, T.tierPicksFor(d, bp, T.random), T.random, seen)
  end
  -- The Tower's EVs by streak (T.evs): the challenge's start plus the
  -- battle, x16, 252 from 16 up.
  function env.arcadeEvs(a)
    local n = (a.streak or 0) + (a.battle or 0)
    if n >= 16 then return T.MAX_EV end
    return n * 16
  end
  -- What the panels need of the game: a mon's types, an item's engine id.
  function env.monCtx()
    local pokemon = data().pokemon or {}
    return {
      typesOf = function(mon) local def = pokemon[mon.species] return def and def.types end,
      itemId = function(id) return T.env and T.env.itemId and T.env.itemId(id) or id end,
      random = T.random,
    }
  end
  -- The roulette: the board's sixteen panels in a shuffled order on the
  -- board screen, the cursor at a random one, its speed by the challenge;
  -- the panel it stops on.  A driver's stand-in (logged there) lists the
  -- panels to land on instead, the last one repeated.
  function env.roll(vm, board, a)
    local forced = Annex.state.panels
    if type(forced) == "table" and #forced > 0 then
      return #forced > 1 and table.remove(forced, 1) or forced[1]
    end
    local shown = {}
    for i, id in ipairs(board) do shown[i] = id end
    T.shuffle(shown, T.random)
    local g = game()
    local Screens = require("src.ui.Screens")
    local picked = EngineSpecials.block(vm, function(done)
      local stack = g and g.stack
      local ok = g and pcall(Screens.push, g, "GleamingArcadeBoard", {
        board = shown, speed = Arcade.speed(Arcade.challengeOf(a and a.streak)),
        battle = a and (a.battle + 1) or 1, start = T.random(#shown) + 1,
        onStop = function(id) if stack then stack:pop() end done(id) end,
      })
      if not ok then done(Arcade.roll(shown, env.random)) end
    end)
    return picked
  end
  -- A driver's stand-in only (logged there): the foe's level.
  if Annex.state.foeLevel then env.foeLevel = Annex.state.foeLevel end
  return env
end

function Annex.apply(mod, link, Log, Specials)
  local game = mod.game
  local d = game and game.data
  local added = 0
  if d then
    added = Annex.install(d.gen2Maps, d.gen2Scripts, d.gen2Text, rawget(d, "gen2Sprites") or d.sprites,
      rawget(d, "gen2Tilesets") or d.tilesets)
    Rogue.dress(d, Annex.PASTES[1])
  end
  Annex.state.Specials = Specials
  local Options = require(ROOT .. "Options")
  local cached
  local function env()
    local base = Rogue.state.env
    if not base then return nil end
    if not cached or cached.base ~= base then
      cached = { base = base, env = Annex.env(mod, base) }
    end
    local e = cached.env
    e.foeLevel = Annex.state.foeLevel
    return e
  end
  Annex.state.envFn = env
  if link and link.OWN then
    link.OWN[Annex.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      if not (vm and cmd and mod.game and mod.game.world and env()) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      Annex.state.vm = vm
      local scene = Annex.SCENES[cmd.what]
      if scene then scene(vm, run, env(), cmd) end
      return nil
    end
  end
  if mod.events and mod.events.on then
    -- The Arcade's field panels, on the engine's battle as it opens (its
    -- lines queued behind the send-outs, as the entry abilities' are).
    mod.events:on("battle.started", function(p)
      local b = p and p.battle
      if Annex.state.field and type(b) == "table" and b.stages and b.takeEvents then
        Annex.applyField(b, Annex.state.field)
        Annex.state.field = nil
      end
    end)
    mod.events:on("map.entered", function()
      local world = mod.game and mod.game.world
      local save = mod.game and mod.game.save
      if world and world.map and world.map.id == Rogue.ISLE and not Options.extrasOn(save) then
        Annex.shutDoor(world)
      end
    end)
  end
  if Log then Log.say("trial isle annex: %d objects, %d maps", added, #Annex.MAPS) end
  return added
end

return Annex
