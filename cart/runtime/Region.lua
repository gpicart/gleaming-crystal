-- Polished's three regions: RegionCheck (home/map.asm)
-- and what reads it on the overworld.
--
-- RegionCheck compares the map's landmark with KANTO_LANDMARK (Pallet
-- Town) and SHAMOUTI_LANDMARK (Shamouti Island): Johto below the first,
-- Kanto up to the second, the Orange Islands from it on.  Polished has no
-- exception for the Victory Road or the S.S. Aqua (Crystal's has both),
-- and its landmark numbers are not Crystal's, so the engine's own answers
-- (World:region, BattleMusic.isKanto) do not hold for the cart.  What reads
-- it here:
--
--   * PlayBattleMusic (engine/battle/start_battle.asm): the trainers'
--     songs by class (BattleMusic_Trainers), the legendaries'
--     (BattleMusic_Legendaries), the Battle Tower's, the gym leaders', and
--     the regional rows by day and night (BattleMusic_RegionalTrainers,
--     BattleMusic_RegionalWilds; data/battle/music.asm).
--   * .get_bike_music (home/audio.asm): MUSIC_BICYCLE_RB in Kanto,
--     MUSIC_BICYCLE_RSE in the Orange Islands, MUSIC_BICYCLE in Johto.
--   * GetPlayerStateMusic (home/audio.asm): MUSIC_SURF_KANTO (Red/Blue's)
--     in Kanto, MUSIC_SURF_HOENN (Ruby/Sapphire's) in the Orange Islands,
--     MUSIC_SURF in Johto.
--   * PokeCenterSpecialCase (engine/tilesets/tileset_palettes.asm): the
--     Pokemon Center's floor is the palette's own orange in the Orange
--     Islands, PAL_BG_WATER's blue in Kanto, PAL_BG_BROWN on Snowtop
--     Mountain and PAL_BG_RED in the rest of Johto, copied over PAL_BG_ROOF.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
-- The package prefix of the cart's own modules (Rivals.battleSong).
local ROOT = (MODULE or "cart.runtime.Region"):gsub("Region$", "")
local Region = {}

Region.OPTIONS = (... or "cart.runtime.Region"):gsub("Region$", "Options")

-- Landmark indices, from the cache's landmarkOrder (Region.init).
Region.KANTO = 44
Region.ORANGE = 0x82
Region.SNOWTOP = nil

function Region.init(landmarkOrder)
  for i, name in ipairs(landmarkOrder or {}) do
    if name == "PALLET_TOWN" then Region.KANTO = i - 1 end
    if name == "SHAMOUTI_ISLAND" then Region.ORANGE = i - 1 end
    if name == "SNOWTOP_MOUNTAIN" then Region.SNOWTOP = i - 1 end
  end
  Region.order = landmarkOrder
end

-- RegionCheck on a landmark (its index, or its name).
function Region.of(landmark)
  local index = landmark
  if type(landmark) == "string" then
    index = nil
    for i, name in ipairs(Region.order or {}) do
      if name == landmark then index = i - 1 break end
    end
  end
  index = tonumber(index) or 0
  if index >= Region.ORANGE then return "orange" end
  if index >= Region.KANTO then return "kanto" end
  return "johto"
end

-- data/battle/music.asm, BattleMusic_Trainers.
Region.TRAINER_SONGS = {
  WILL = "Music_EliteFourBattleSM", KOGA = "Music_EliteFourBattleSM",
  BRUNO = "Music_EliteFourBattleSM", KAREN = "Music_EliteFourBattleSM",
  CHAMPION = "Music_ChampionBattle", RED = "Music_WCSBattleBW", LEAF = "Music_ChampionBattleB2W2",
  RIVAL0 = "Music_RivalBattle", RIVAL1 = "Music_RivalBattle", RIVAL2 = "Music_RivalBattle",
  LYRA1 = "Music_RivalBattleXY", LYRA2 = "Music_WallyBattleORAS",
  GRUNTM = "Music_RocketBattle", GRUNTF = "Music_RocketBattle", ROCKET_SCIENTIST = "Music_RocketBattle",
  PROTON = "Music_RocketBattle", PETREL = "Music_RocketBattle", ARCHER = "Music_RocketBattle",
  ARIANA = "Music_RocketBattle", GIOVANNI = "Music_RocketBattle",
  TOWERTYCOON = "Music_FrontierBrainBattleRSE", FACTORYHEAD = "Music_FrontierBrainBattleRSE",
  JESSIE_JAMES = "Music_RocketBattle",
  LORELEI = "Music_KantoGymBattle", AGATHA = "Music_KantoGymBattle",
  STEVEN = "Music_ChampionBattleRSE", CYNTHIA = "Music_ChampionBattleDPPt",
  CHERYL = "Music_TrainerBattleDPPt", RILEY = "Music_TrainerBattleDPPt", BUCK = "Music_TrainerBattleDPPt",
  MARLEY = "Music_TrainerBattleDPPt", MIRA = "Music_TrainerBattleDPPt", ANABEL = "Music_TrainerBattleDPPt",
  DARACH = "Music_FrontierBrainBattleRSE", CAITLIN = "Music_EliteFourBattleBW",
  CANDELA = "Music_GymLeaderBattleGo", BLANCHE = "Music_GymLeaderBattleGo", SPARK_T = "Music_GymLeaderBattleGo",
  FLANNERY = "Music_GymLeaderBattleRSE", MAYLENE = "Music_GymLeaderBattleDPPt",
  MARLON = "Music_GymLeaderBattleBW", VALERIE = "Music_GymLeaderBattleXY",
  KUKUI = "Music_TrainerBattleSM", PIERS = "Music_GymLeaderBattleSwSh", KATY = "Music_GymLeaderBattleSwSh",
  WALKER = "Music_JohtoGymBattle", LAWRENCE = "Music_ZinniaBattleORAS",
}

-- BattleMusic_Legendaries (both forms of the birds play the same song).
Region.LEGENDARY_SONGS = {
  ARTICUNO = "Music_KantoLegendBattleXY", ZAPDOS = "Music_KantoLegendBattleXY",
  MOLTRES = "Music_KantoLegendBattleXY", MEWTWO = "Music_MewtwoBattleStadium",
  MEW = "Music_KantoLegendBattleXY", RAIKOU = "Music_SuicuneBattle", ENTEI = "Music_SuicuneBattle",
  SUICUNE = "Music_SuicuneBattle", HO_OH = "Music_HoOhBattleHGSS", LUGIA = "Music_LugiaBattleHGSS",
  CELEBI = "Music_SuicuneBattle",
}

-- IsKantoGymLeader and IsJohtoGymLeader (engine/battle/core.asm,
-- data/trainers/leaders.asm), for the classes the table above lacks.
Region.KANTO_LEADERS = {
  BROCK = true, MISTY = true, LT_SURGE = true, ERIKA = true, JANINE = true,
  SABRINA = true, BLAINE = true, BLUE = true,
}
Region.JOHTO_LEADERS = {
  FALKNER = true, BUGSY = true, WHITNEY = true, MORTY = true, CHUCK = true,
  JASMINE = true, PRYCE = true, CLAIR = true,
}

Region.REGIONAL = {
  trainer = { johto = "Music_JohtoTrainerBattle", kanto = "Music_KantoTrainerBattle", orange = "Music_TrainerBattleSM" },
  trainerNite = { johto = "Music_JohtoTrainerBattle", kanto = "Music_KantoTrainerBattle", orange = "Music_TrainerBattleSM" },
  wild = { johto = "Music_JohtoWildBattle", kanto = "Music_KantoWildBattle", orange = "Music_WildBattleSM" },
  wildNite = { johto = "Music_JohtoWildBattleNight", kanto = "Music_KantoWildBattleNight", orange = "Music_WildBattleSM" },
}

-- The trainer's number in its class: "RIVAL24" is RIVAL2's fourth.
function Region.memberNumber(classId, memberId)
  if type(memberId) == "number" then return memberId end
  if type(memberId) ~= "string" or type(classId) ~= "string" then return nil end
  if memberId:sub(1, #classId) ~= classId then return nil end
  return tonumber(memberId:sub(#classId + 1))
end

-- PlayBattleMusic.  `ctx`: class and member (the trainer's constants),
-- species (the wild mon's), region, nite (wTimeOfDay is NITE), tower
-- (wInBattleTowerBattle).
function Region.battleSong(ctx)
  local class = ctx.class
  if not class then
    local legendary = ctx.species and Region.LEGENDARY_SONGS[ctx.species]
    if legendary then return legendary end
    if ctx.safari then return "Music_WildBattleGo" end
    return Region.REGIONAL[ctx.nite and "wildNite" or "wild"][ctx.region or "johto"]
  end
  local number = Region.memberNumber(class, ctx.member)
  if class == "RIVAL2" and number and number >= 4 then return "Music_ChampionBattle" end
  if class == "GIOVANNI" and number == 1 then return "Music_MotherBeastBattleSM" end
  if Region.TRAINER_SONGS[class] then return Region.TRAINER_SONGS[class] end
  if ctx.tower then return "Music_TrainerBattleBW" end
  if Region.KANTO_LEADERS[class] then return "Music_KantoGymBattle" end
  if Region.JOHTO_LEADERS[class] then return "Music_JohtoGymBattle" end
  return Region.REGIONAL[ctx.nite and "trainerNite" or "trainer"][ctx.region or "johto"]
end

-- .get_bike_music.
function Region.bikeSong(region)
  if region == "kanto" then return "Music_BicycleRB" end
  if region == "orange" then return "Music_BicycleRSE" end
  return "Music_Bicycle"
end

-- GetPlayerStateMusic: the surf song by region.
function Region.surfSong(region)
  if region == "kanto" then return "Music_SurfingRBY" end
  if region == "orange" then return "Music_SurfRSE" end
  return "Music_Surf"
end

-- PokeCenterSpecialCase on the seven BG palettes (1-based slots: PAL_BG_RED
-- is 2, PAL_BG_WATER 4, PAL_BG_BROWN 6, PAL_BG_ROOF 7).  A new table; the
-- palettes themselves are shared.
function Region.pokeCenterSeven(seven, region, snowtop)
  if region == "orange" or type(seven) ~= "table" then return seven end
  local from = region == "kanto" and 4 or (snowtop and 6 or 2)
  local out = {}
  for i = 1, 7 do out[i] = seven[i] end
  out[7] = seven[from]
  return out
end

-- The Pokecom Center counts as a Pokemon Center for the spawn point.
function Region.whiteoutSpawn(orig, world, def, mapId, ...)
  if type(def) == "table" and def.tileset == "TILESET_POKECOM_CENTER" then
    local copy = setmetatable({ tileset = "TILESET_POKECENTER" }, { __index = def })
    return orig(world, copy, mapId, ...)
  end
  return orig(world, def, mapId, ...)
end

function Region.apply(_mod, cache, MapPalettes, Log)
  local constants = cache:data("constants") or {}
  Region.init(constants.landmarkOrder)

  -- The Pokemon Center's floor.
  if MapPalettes and MapPalettes.specialRule then
    local bgSet = Patch.original(MapPalettes, "bgSet")
    Patch.wrap(MapPalettes, "bgSet", function(pal, mapDef, daytime, ...)
      local rule = MapPalettes.specialRule(pal, mapDef or {}, daytime)
      if rule and rule.routine == "PokeCenterSpecialCase" and pal.pokeCenter then
        local landmark = mapDef and mapDef.landmark
        local seven = pal.pokeCenter
        pal.pokeCenter = Region.pokeCenterSeven(seven, Region.of(landmark),
          Region.SNOWTOP ~= nil and tonumber(landmark) == Region.SNOWTOP)
        local ok, set = pcall(bgSet, pal, mapDef, daytime, ...)
        pal.pokeCenter = seven
        if not ok then error(set, 0) end
        return set
      end
      return bgSet(pal, mapDef, daytime, ...)
    end)
  end

  local World = require("src.world.gen2.World")
  local Music = require("src.core.Music")
  local function regionOf(world)
    return Region.of(world and world.map and world.map.def and world.map.def.landmark)
  end

  -- PlayBattleMusic.
  Patch.replace(World, "playBattleMusic", function(self, opts)
    local data = self.game and self.game.data
    local audio = data and data.audio
    if not (audio and audio.songs) then return nil end
    local trainer = opts and opts.trainer
    local wild = opts and opts.wild
    local song = Region.battleSong({
      class = trainer and trainer.classId,
      member = trainer and trainer.memberId,
      species = wild and wild.species,
      region = regionOf(self),
      nite = self.tod == "NITE",
      tower = opts and opts.battleTower and true or false,
      safari = opts and opts.safari and true or false,
    })
    if World.modBattleTheme(self, opts) then song = World.modBattleTheme(self, opts) end
    -- Cap's and Laser's champion songs from their last battle before the
    -- League on (Rivals.battleSong).
    local rivalSong = trainer and require(ROOT .. "Rivals").battleSong(trainer.classId, trainer.memberId)
    if rivalSong then song = rivalSong end
    -- A cart fight's own song for this one battle (RivalsFinale's summit);
    -- used once, so a fight cut short cannot leave it for the next.
    if Region.nextBattleSong and trainer then
      song = Region.nextBattleSong
      Region.nextBattleSong = nil
    end
    if not (song and audio.songs[song]) then return nil end
    Music.play(data, song, true, { reason = "battle" })
    self.cartBattleSong = song
    return song
  end)

  -- RIDE MUSIC: Off answers "no bike song", so the
  -- world keeps (or plays) the map's own; the Cycling Road's theme is its
  -- map song, so it stays.
  local function rideMusicOn()
    local Options = package.loaded[Region.OPTIONS]
    if not (Options and Options.current) then return true end
    return Options.current("rideMusic") ~= false
  end
  Region.rideMusicOn = rideMusicOn

  -- .get_bike_music.
  local Bike = require("src.world.gen2.Bike")
  local playBikeMusic = Patch.original(World, "playBikeMusic")
  Patch.wrap(World, "playBikeMusic", function(self, ...)
    if not rideMusicOn() then return false end
    local saved = Bike.MUSIC_BICYCLE
    Bike.MUSIC_BICYCLE = Region.bikeSong(regionOf(self))
    local ok, a = pcall(playBikeMusic, self, ...)
    Bike.MUSIC_BICYCLE = saved
    if not ok then error(a, 0) end
    return a
  end)

  -- GetPlayerStateMusic: the map songs the world picks while surfing ask
  -- Music.special for "surf"; the answer is the region of the map the world
  -- last set up.
  local special = Patch.original(Music, "special")
  Patch.wrap(Music, "special", function(data, key, ...)
    if key == "surf" and not rideMusicOn() then return nil end
    if key == "surf" and Region.world then
      local song = Region.surfSong(regionOf(Region.world))
      if data and data.audio and data.audio.songs and data.audio.songs[song] then return song end
    end
    return special(data, key, ...)
  end)
  local setMap = Patch.original(World, "setMap")
  Patch.wrap(World, "setMap", function(self, ...)
    Region.world = self
    return setMap(self, ...)
  end)

  -- EnterMapWarp's .SetSpawn: Polished takes TILESET_POKECOM_CENTER as a
  -- Pokemon Center too (engine/overworld/warp_connection.asm), so healing
  -- in Goldenrod's Pokecom Center makes it Teleport's and a whiteout's
  -- target; the engine checks TILESET_POKECENTER only (playtest,
  -- 2026-11-16: Teleport went back to Azalea).
  local updateWhiteoutSpawn = Patch.original(World, "updateWhiteoutSpawn")
  Patch.wrap(World, "updateWhiteoutSpawn", function(self, def, mapId, ...)
    return Region.whiteoutSpawn(updateWhiteoutSpawn, self, def, mapId, ...)
  end)

  if Log then Log.say("regions: Johto, Kanto (from %d) and the Orange Islands (from %d): the battle songs, the bike's and the surf's, the Centers' floors", Region.KANTO, Region.ORANGE) end
  return true
end

return Region
