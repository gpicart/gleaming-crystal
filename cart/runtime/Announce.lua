-- Lyra's calls (docs/dev/phase30-plan.md).
--
-- Not Polished's: the cart's.  Six of the cart's systems start without a
-- word from anyone; Lyra calls the day each starts, once in a save:
--
--   gear      the Pokegear and a first Pokemon: the daily missions, the
--             alpha and the outbreak
--   wanderer  two badges: the wandering trainer
--   house     four badges: the house (House.lua: the agent in Goldenrod)
--   radio     the Radio Tower cleared: the heists, the Underground seller
--   hof       the Hall of Fame: Kanto's alphas, outbreaks and wanderer, the
--             weekly cup
--   red       Red beaten: the leaders' rematches, the Champion's challenger
--   superfly  Celadon visited while Super Fly is not learned: Amelia in
--             her Route 16 house, west of it
--             (docs/dev/super-fly-plan.md)
--   silver    the League won with the sixteen badges (the ROM's
--             EVENT_BEAT_ELITE_FOUR_AGAIN) while Mt. Silver is closed: Oak
--             waits in his lab (his battle opens it, EVENT_OPENED_MT_SILVER)
--   rainbow   Raikou, Entei and Suicune caught after the League
--             (EVENT_BEAT_ELITE_FOUR and the ROM's SpecialBeastsCheck, the
--             test TinTower1FNPCsCallback makes before the sages stand)
--             while the Rainbow Wing is not had (EVENT_GOT_RAINBOW_WING):
--             a Tin Tower sage has a message
--   gsball    the League won (EVENT_BEAT_ELITE_FOUR) while Kurt has not
--             shown the GS Ball (EVENT_GOT_GS_BALL_FROM_POKECOM_CENTER,
--             which KurtGsBall.lua sets in his house): Kurt found an odd
--             old Ball
--   doors     the League won (EVENT_BEAT_ELITE_FOUR), which opens the
--             Unown door (UnownDoor.lua), while the Unown Doll is not had
--             (EVENT_DECO_UNOWN_DOLL: the Unown opened it first): a quake
--             opened the Ruins of Alph's chamber and Route 47's door
--   shrine    Celebi caught (ENGINE_PLAYER_CAUGHT_CELEBI, the shrine's
--             script sets it) while the trip to the past is not made
--             (EVENT_TIME_TRAVEL_FINISHED): the shrine feels strange; look
--             again with Celebi in the party
--
-- None for Cap and Laser's summit: the two invite the player at the house.
--
-- The engine has one slot for a special call (Phone.SPECIAL_CALLS,
-- state.specialCall, the ROM's wSpecialPhoneCallID), which the ROM's own
-- calls use.  The cart adds its own row (Announce.ID, Lyra's contact, the
-- cart's script) and keeps its own queue.  The id is 200, not 9: Polished
-- added special calls after Crystal's eight, and Phone.useExtracted (run on
-- every World:load) overlays the cache's rows by id, so a ninth row would
-- take Polished's Yellow Forest call.  200 still fits the save's byte.  The queue: a milestone reached puts its call
-- in `waiting`; the first one goes into the slot only on a map load with
-- the slot empty, so a ROM call is never replaced or delayed and two of the
-- cart's never ring on the same map.  The script says the lines, marks the
-- call told and clears the slot, as every ROM caller script does.
--
-- Old saves: the first load with this phase marks every milestone already
-- passed as told, silently, but the house's when the house is not owned
-- (it carries an offer).  With EXTRAS Off nothing is queued; a milestone
-- passed then is called once EXTRAS is on again.
--
-- save.gleamingAnnounce = { seeded = true, told = { key = true },
--   waiting = { key, ... } }.
--
-- Mechanisms: a row added to the engine's Phone.SPECIAL_CALLS and a script
-- in data.gen2Scripts, queued through Phone.queueSpecialCall; `map.entered`.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Announce"):gsub("Announce$", "")

local Announce = {}

Announce.KEY = "gleamingAnnounce"
Announce.ID = 200
Announce.NAME = "SPECIALCALL_GLEAMING"
Announce.SCRIPT = "cart:announce"
Announce.OP = "cart_announce"
Announce.EVENT_CLEARED_RADIO_TOWER = 39
-- Polished's flags (constants/event_flags.asm, counted from 0).
Announce.EVENT_BEAT_ELITE_FOUR_AGAIN = 2180
Announce.EVENT_OPENED_MT_SILVER = 1832
Announce.EVENT_BEAT_ELITE_FOUR = 73
Announce.EVENT_GOT_RAINBOW_WING = 718
Announce.BEASTS = { "RAIKOU", "ENTEI", "SUICUNE" }
Announce.EVENT_GOT_GS_BALL = 727
Announce.EVENT_TIME_TRAVEL_FINISHED = 730
Announce.EVENT_UNOWN_DOLL = 590
Announce.CELEBI_FLAG = "ENGINE_PLAYER_CAUGHT_CELEBI"
-- The caller: Polished's contact 5 (PHONE_LYRA), the one its
-- own tip calls use (Yellow Forest, the first badge, her Egg); Phone.useExtracted
-- puts her on that id over Crystal's Jack.
Announce.CONTACT = 5
Announce.ORDER = {
  "gear", "wanderer", "house", "radio", "hof", "red", "superfly", "silver", "rainbow", "gsball", "doors",
  "shrine",
}
-- The `superfly` call rings once Celadon's flypoint is marked.
Announce.CELADON = "SPAWN_CELADON"

-- Two or three boxes each, Lyra's voice, 18 glyphs a line, in Polished's
-- case ("Pokémon Center", "Team Rocket"); AGENDA and GUIDE are the cart's
-- menu rows and keep theirs.
Announce.LINES = {
  gear = "Hi, {PLAYER}! It's\nLyra!\fEvery Pokémon\nCenter has a board\vwith daily\vmissions!\fWatch for alpha\nPokémon and mass\voutbreaks too. The\vAGENDA lists them!",
  wanderer = "{PLAYER}? Lyra\nhere!\fThere's a trainer\nwandering Johto,\vlooking for good\vbattles.\fA new place every\nday. Your AGENDA\vsays where!",
  house = "Hi, {PLAYER}! It's\nLyra.\fA friend of my\nmom's sells houses\vat Goldenrod's\vDept.Store.\fShe has one in\nCherrygrove. Go\vand see her!",
  radio = "{PLAYER}! You drove\nTeam Rocket out\vof Goldenrod!\fBut a few squads\nstill rob places.\vThe AGENDA says\vwhere they are.\fAnd there's a new\nseller down in the\vUnderground!",
  hof = "{PLAYER}! You're\nthe Champion now!\fKanto has alphas,\noutbreaks and a\vwandering trainer\vtoo.\fAnd there's a cup\nevery week at the\vIndigo Plateau.\vThe GUIDE has it!",
  red = "{PLAYER}, you beat\nRed? No way!\fThe Gym Leaders\nwant rematches\vnow, and someone\vwaits to challenge\vthe Champion.\fCheck your AGENDA!",
  superfly = "{PLAYER}? Lyra\nhere!\f" ..
    "People in Celadon\nsay the girl who\vgave away Fly\vyears ago is back!\f" ..
    "Her house is on\nRoute 16, west of\vCeladon. They say\vshe flies between\vregions!",
  silver = "{PLAYER}! You beat\nthe League again!\f" ..
    "With all sixteen\nbadges too. You're\vamazing!\f" ..
    "Prof.Oak rang our\nlab just now. He\vwants to see you\vin Pallet Town.\f" ..
    "It's about Mt.\nSilver. Go see\vhim!",
  rainbow = "{PLAYER}! It's\nLyra!\f" ..
    "You caught Raikou,\nEntei and Suicune?\vWow!\f" ..
    "The sages at the\nTin Tower heard\vabout it.\f" ..
    "One of them has a\nmessage for you.\vGo to Ecruteak!",
  gsball = "{PLAYER}! It's\nLyra!\f" ..
    "I ran into Kurt in\nAzalea Town.\f" ..
    "He found an odd\nold Ball at home\vand wants you to\vsee it.\f" ..
    "Go visit him when\nyou can!",
  doors = "{PLAYER}! It's\nLyra!\f" ..
    "Did you feel the\nquake? It shook\vthe Ruins of Alph!\f" ..
    "A hidden chamber\nopened there, and\va sealed door on\vRoute 47 too.\f" ..
    "Strong trainers\nmight be waiting.\vGo take a look!",
  shrine = "{PLAYER}! You\ncaught Celebi?!\f" ..
    "Kurt told me all\nabout it!\f" ..
    "He says the shrine\nin Ilex Forest has\vfelt strange ever\vsince.\f" ..
    "Take Celebi with\nyou and look at\vthe shrine again.\vBe careful!",
}

-- Playtest (2026-11-16): the caller.  Lyra gives her number at her
-- grandparents' (`addcellnum PHONE_LYRA`), well after the Pokegear, so the
-- first call rang from a number the player did not have.  Until her number
-- is in the phone, Prof. Elm calls instead (contact 4), in his own words.
Announce.ELM = 4
Announce.ELM_LINES = {
  gear = "{PLAYER}? It's\nPROF.ELM!\fOh, I forgot to\ntell you!\fEvery POKéMON\nCENTER has a board\vwith daily\vmissions!\fWatch for alpha\nPOKéMON and mass\voutbreaks too. The\vAGENDA lists them!",
  wanderer = "{PLAYER}? It's\nPROF.ELM.\fI heard a trainer\nis wandering\vJohto, looking for\vgood battles.\fA new place every\nday. Your AGENDA\vsays where!",
  house = "Hello, {PLAYER}!\nIt's PROF.ELM.\fA friend of mine\nsells houses at\vGOLDENROD's\vDEPT.STORE.\fShe has one in\nCHERRYGROVE. Go\vand see her!",
  radio = "{PLAYER}! It's\nPROF.ELM!\fYou drove TEAM\nROCKET out of\vGOLDENROD!\fBut a few squads\nstill rob places.\vThe AGENDA says\vwhere they are.\fAnd there's a new\nseller down in the\vUNDERGROUND!",
  hof = "{PLAYER}! It's\nPROF.ELM! You're\vthe CHAMPION now!\fKanto has alphas,\noutbreaks and a\vwandering trainer\vtoo.\fAnd there's a cup\nevery week at the\vINDIGO PLATEAU.\vThe GUIDE has it!",
  red = "{PLAYER}, you beat\nRED? Amazing!\fThe GYM LEADERS\nwant rematches\vnow, and someone\vwaits to challenge\vthe CHAMPION.\fCheck your AGENDA!",
  superfly = "{PLAYER}? It's\nPROF.ELM!\f" ..
    "People in CELADON\nsay the girl who\vgave away FLY\vyears ago is back!\f" ..
    "Her house is on\nROUTE 16, west of\vCELADON. They say\vshe flies between\vregions!",
  silver = "{PLAYER}! It's\nPROF.ELM! You beat\vthe LEAGUE again!\f" ..
    "With all sixteen\nBADGES too.\vAmazing!\f" ..
    "PROF.OAK rang my\nLAB just now. He\vwants to see you\vin PALLET TOWN.\f" ..
    "It's about\nMT.SILVER. Go see\vhim!",
  rainbow = "{PLAYER}! It's\nPROF.ELM!\f" ..
    "You caught RAIKOU,\nENTEI and SUICUNE?\vRemarkable!\f" ..
    "The sages at the\nTIN TOWER heard\vabout it.\f" ..
    "One of them has a\nmessage for you.\vGo to ECRUTEAK!",
  gsball = "{PLAYER}? It's\nPROF.ELM!\f" ..
    "KURT rang me from\nAZALEA TOWN.\f" ..
    "He found an odd\nold BALL at home\vand wants you to\vsee it.\f" ..
    "Go visit him when\nyou can!",
  doors = "{PLAYER}? It's\nPROF.ELM!\f" ..
    "Did you feel the\nquake? It shook\vthe RUINS OF ALPH!\f" ..
    "A hidden chamber\nopened there, and\va sealed door on\vROUTE 47 too.\f" ..
    "Strong trainers\nmight be waiting.\vGo take a look!",
  shrine = "{PLAYER}! It's\nPROF.ELM! You\vcaught CELEBI?!\f" ..
    "KURT told me all\nabout it!\f" ..
    "He says the shrine\nin ILEX FOREST has\vfelt strange ever\vsince.\f" ..
    "Take CELEBI with\nyou and look at\vthe shrine again.\vBe careful!",
}

-- Laser takes three of the six (docs/dev/rival-tips-plan.md, decision 3):
-- the wanderer, the heists and Red's, in his words, once his number is in
-- the phone (contact 61, RivalPhone.CONTACT.laser).  Without it Lyra (or
-- Elm) says them as before.
Announce.LASER = 61
Announce.CALLER = { wanderer = "laser", radio = "laser", red = "laser" }

-- His lines, written as the plan writes them (rivals/TipLines.lua's
-- LASER_CALLS), in the text engine's form.
function Announce.laserLine(key)
  local TipLines = require(ROOT .. "rivals.TipLines")
  local text = TipLines.LASER_CALLS[key]
  return text and TipLines.format(text) or nil
end

local function hasContact(save, phone, id)
  local ok, has = pcall(function() return phone and phone.hasContact and phone.hasContact(save, id) end)
  return ok and has and true or false
end

-- The contact who calls for `key`: Laser for his three once his number is
-- in the phone; else Lyra once hers is; else Elm.
function Announce.caller(save, phone, key)
  if key and Announce.CALLER[key] == "laser" and hasContact(save, phone, Announce.LASER) then
    return Announce.LASER
  end
  if hasContact(save, phone, Announce.CONTACT) then return Announce.CONTACT end
  return Announce.ELM
end

local function options() return require(ROOT .. "Options") end

local function badges(save)
  local ok, Whiteout = pcall(require, ROOT .. "battle.Whiteout")
  return ok and Whiteout.badgeCount and Whiteout.badgeCount(save) or 0
end

-- ------------------------------------------------------------ the record

function Announce.record(save)
  if type(save) ~= "table" then return { told = {}, waiting = {} } end
  local rec = save[Announce.KEY]
  if type(rec) ~= "table" then
    rec = {}
    save[Announce.KEY] = rec
  end
  if type(rec.told) ~= "table" then rec.told = {} end
  if type(rec.waiting) ~= "table" then rec.waiting = {} end
  return rec
end

-- Which milestones `p` has reached: p = { gear, badges, radio, hof, red,
-- celadon, superFly, leagueAgain, silverOpen, league, beasts, rainbowWing,
-- gsBallShown, unownDoll, celebi, timeTravel }.
function Announce.reached(key, p)
  p = p or {}
  if key == "gear" then return p.gear == true end
  if key == "wanderer" then return (p.badges or 0) >= 2 end
  if key == "house" then return (p.badges or 0) >= 4 end
  if key == "radio" then return p.radio == true end
  if key == "hof" then return p.hof == true end
  if key == "red" then return p.red == true end
  if key == "superfly" then
    return not p.superFly and p.celadon == true
  end
  if key == "silver" then
    return not p.silverOpen and p.leagueAgain == true
  end
  if key == "rainbow" then
    return not p.rainbowWing and p.league == true and p.beasts == true
  end
  if key == "gsball" then
    return not p.gsBallShown and p.league == true
  end
  if key == "doors" then
    return not p.unownDoll and p.league == true
  end
  if key == "shrine" then
    return not p.timeTravel and p.celebi == true
  end
  return false
end

local function isWaiting(rec, key)
  for _, k in ipairs(rec.waiting) do if k == key then return true end end
  return false
end

-- The first load with this phase: what is passed is told, silently, but the
-- house's while the house is not owned.  Once a save.
function Announce.seed(save, p, houseOwned)
  local rec = Announce.record(save)
  if rec.seeded then return rec end
  rec.seeded = true
  for _, key in ipairs(Announce.ORDER) do
    if Announce.reached(key, p) then
      if key == "house" and not houseOwned then
        if not isWaiting(rec, key) then rec.waiting[#rec.waiting + 1] = key end
      else
        rec.told[key] = true
      end
    end
  end
  return rec
end

-- The milestones reached and neither told nor waiting go into the queue,
-- in order (none with EXTRAS Off).  Answers the queue.
function Announce.update(save, p, extras)
  local rec = Announce.record(save)
  if extras == false then return rec.waiting end
  -- Amelia found, Oak beaten, the Wing taken, Kurt visited or the trip
  -- made before Lyra rang: nothing left to tell.
  local q = p or {}
  local moot = {
    superfly = q.superFly, silver = q.silverOpen, rainbow = q.rainbowWing,
    gsball = q.gsBallShown, doors = q.unownDoll, shrine = q.timeTravel,
  }
  for i = #rec.waiting, 1, -1 do
    if moot[rec.waiting[i]] then table.remove(rec.waiting, i) end
  end
  for _, key in ipairs(Announce.ORDER) do
    if Announce.reached(key, p) and not rec.told[key] and not isWaiting(rec, key) then
      rec.waiting[#rec.waiting + 1] = key
    end
  end
  return rec.waiting
end

-- Into the engine's slot when it is empty: answers the key queued, or nil.
-- `phone` is the engine's Phone.
function Announce.ring(save, phone, extras)
  local rec = Announce.record(save)
  if extras == false or #rec.waiting == 0 then return nil end
  if phone.hasSpecialCall(save) then return nil end
  rec.caller = Announce.caller(save, phone, rec.waiting[1])
  if phone.SPECIAL_CALLS and phone.SPECIAL_CALLS[Announce.ID] then
    phone.SPECIAL_CALLS[Announce.ID].contact = rec.caller
  end
  phone.queueSpecialCall(save, Announce.ID)
  return rec.waiting[1]
end

-- The call itself: the first waiting, told.  Answers the key and the lines.
function Announce.take(save)
  local rec = Announce.record(save)
  local key = table.remove(rec.waiting, 1)
  if not key then return nil end
  rec.told[key] = true
  local lines = Announce.LINES[key]
  if rec.caller == Announce.ELM then lines = Announce.ELM_LINES[key] end
  if rec.caller == Announce.LASER then lines = Announce.laserLine(key) or lines end
  return key, lines
end

-- ------------------------------------------------------------ the game

-- state.off: no call at all (tools/driver_seed.lua sets it for the drivers
-- written before the calls, as it does for the extra rivals).
Announce.state = {}

function Announce.progress(game)
  local save = game and game.save or {}
  local world = game and game.world
  local Missions = require(ROOT .. "Missions")
  local DailyObjects = require(ROOT .. "DailyObjects")
  local okG, gear = pcall(Missions.started, save)
  local FieldMoves = require("src.world.gen2.FieldMoves")
  local function visited(spawn)
    local ok, on = pcall(FieldMoves.hasVisitedSpawn, save, spawn)
    return ok and on == true
  end
  local function event(id)
    if not (world and world.events) then return false end
    local okE, on = pcall(function() return world.events:get(id) end)
    return okE and on and true or false
  end
  local radio = event(Announce.EVENT_CLEARED_RADIO_TOWER)
  local function engineFlag(name)
    if not (world and world.engineFlag and world.engineFlagId) then return false end
    local ok, on = pcall(function() return world:engineFlag(world:engineFlagId(name)) end)
    return ok and on and true or false
  end
  -- The three beasts caught: the ENGINE_PLAYER_CAUGHT_* flags that
  -- SpecialBeastsCheck reads (Beasts.lua sets them on a catch).
  local function beasts()
    if not (world and world.engineFlag and world.engineFlagId) then return false end
    for _, species in ipairs(Announce.BEASTS) do
      local ok, on = pcall(function()
        return world:engineFlag(world:engineFlagId("ENGINE_PLAYER_CAUGHT_" .. species))
      end)
      if not (ok and on) then return false end
    end
    return true
  end
  return {
    -- The Pokegear and a Pokemon: not on the first steps out of the house.
    gear = okG and gear and type(save.party) == "table" and save.party[1] ~= nil or false,
    badges = badges(save),
    radio = radio,
    hof = DailyObjects.hofEntered(save),
    red = save.gleamingRedBeaten and true or false,
    celadon = visited(Announce.CELADON),
    superFly = save.gleamingSuperFly == true,
    leagueAgain = event(Announce.EVENT_BEAT_ELITE_FOUR_AGAIN),
    silverOpen = event(Announce.EVENT_OPENED_MT_SILVER),
    league = event(Announce.EVENT_BEAT_ELITE_FOUR),
    beasts = beasts(),
    rainbowWing = event(Announce.EVENT_GOT_RAINBOW_WING),
    gsBallShown = event(Announce.EVENT_GOT_GS_BALL),
    unownDoll = event(Announce.EVENT_UNOWN_DOLL),
    celebi = engineFlag(Announce.CELEBI_FLAG),
    timeTravel = event(Announce.EVENT_TIME_TRAVEL_FINISHED),
  }
end

-- On a map load: seed once, queue what is new, ring if the slot is free.
function Announce.check(game)
  local save = game and game.save
  if type(save) ~= "table" or not game.world or Announce.state.off then return nil end
  local p = Announce.progress(game)
  Announce.seed(save, p, require(ROOT .. "House").owned(save))
  local extras = options().extrasOn(save)
  Announce.update(save, p, extras)
  Announce.install(require("src.core.gen2.Phone"), Announce.record(save).caller)
  return Announce.ring(save, require("src.core.gen2.Phone"), extras)
end

function Announce.install(Phone, contact)
  local old = Phone.SPECIAL_CALLS[Announce.ID]
  Phone.SPECIAL_CALLS[Announce.ID] = {
    name = Announce.NAME, condition = "outside",
    contact = contact or (old and old.contact) or Announce.CONTACT, scriptKey = Announce.SCRIPT,
  }
  Phone.SPECIALCALL[Announce.NAME] = Announce.ID
end

function Announce.apply(mod, link, Log)
  local Phone = require("src.core.gen2.Phone")
  Announce.install(Phone)
  local game = mod.game
  local data = game and game.data
  if data and data.gen2Scripts then
    data.gen2Scripts[Announce.SCRIPT] = { { op = Announce.OP }, { op = "end" } }
  end
  mod.events:on("map.entered", function()
    local ok, key = pcall(Announce.check, mod.game)
    if ok and key then Announce.state.queued = key end
  end)
  if link and link.OWN then
    link.OWN[Announce.OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save) then return nil end
      local key, lines = Announce.take(g.save)
      Phone.clearSpecialCall(g.save)
      Announce.state.last = key
      if lines then
        local name = require(ROOT .. "HouseVisitors").playerName(g.save)
        vm:showRaw((lines:gsub("{PLAYER}", function() return name end)))
      end
      return nil
    end
  end
  if Log then Log.say("announce: Lyra's calls (%d), special call %d", #Announce.ORDER, Announce.ID) end
  return true
end

return Announce
