-- Phase 32, PR 8: the long run's option profiles (tools/longrun.sh
-- --profile NAME, DRIVER_PROFILE=NAME).
--
-- A profile is a set of options put on the new game before Elm's lab
-- (`newGame`, called by starter.lua), and a list of rules that must be seen
-- at least once over the profile's segments (`need`).  Each rule is seen by
-- a watch on the cart's own module (`watch`, installed when a driver opens):
-- it prints one "profile-seen: RULE (what)" line the first time in each
-- segment, and tools/longrun.sh checks the lines at the end.
--
--   nuzlocke    NUZLOCKE on: a fainted Pokemon released (Nuzlocke.release),
--               a wild encounter given no catch (a second on a route or a
--               dupe: Nuzlocke.firstEncounter's verdict).  A lost battle
--               that ends the run (the drivers lose on purpose) is logged
--               and the run turned back on, as a stand-in.
--   randomizer  RANDOMIZER Wild on a fixed seed: a wild Pokemon that the
--               seed's map put in place of another.  Its "profile-wild:"
--               lines are the species met, for two runs to compare.
--   hard        DIFFICULTY Hard and LEVEL CAP on: a trainer's party
--               toughened (Scaling.toughen with a share), a party Pokemon
--               held at the cap at a segment's end and none past it.
--   casual      CASUAL on: a battle's pay doubled (Casual.awardOpts).
--   anystarter  STARTER Any on Bulbasaur: the starter in the party.
return function(L)
  local Pr = {}
  Pr.name = os.getenv("DRIVER_PROFILE")
  if not Pr.name or Pr.name == "" then return nil end

  Pr.PROFILES = {
    nuzlocke = { options = { nuzlocke = true }, need = { "nuzlocke-fainted", "nuzlocke-refused" } },
    randomizer = { options = { randomizer = "wild" }, seed = 4242, need = { "randomizer-wild" } },
    hard = { options = { difficulty = "hard", levelCap = true }, need = { "hard-trainers", "hard-cap" } },
    casual = { options = { casual = true }, need = { "casual-pay" } },
    anystarter = { options = { starter = "any" }, species = "BULBASAUR", need = { "anystarter" } },
  }
  Pr.spec = Pr.PROFILES[Pr.name]
  if not Pr.spec then error("DRIVER_PROFILE is one of nuzlocke, randomizer, hard, casual, anystarter, not " .. Pr.name) end

  local function module(suffix)
    for key, value in pairs(package.loaded) do
      if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" then return value end
    end
  end

  -- Once a segment (each driver is a process of its own).
  local seen = rawget(_G, "PROFILE_SEEN") or {}
  rawset(_G, "PROFILE_SEEN", seen)
  function Pr.seen(rule, what)
    if seen[rule] then return end
    seen[rule] = true
    L.say("profile-seen: %s (%s)", rule, tostring(what or ""))
  end

  -- The options on the new game, before the lab (starter.lua).
  function Pr.newGame(game)
    local save = game.save
    local Options = module("runtime.Options")
    for key, value in pairs(Pr.spec.options) do Options.set(save, key, value) end
    local Randomizer = module("runtime.Randomizer")
    if Pr.spec.seed and Randomizer then Randomizer.setSeed(save, Pr.spec.seed) end
    if Pr.spec.species then
      local Starter = module("runtime.Starter")
      save[Starter.KEY] = Pr.spec.species
      rawset(_G, "ANYSTARTER_SPECIES", Pr.spec.species)
      rawset(_G, "ANYSTARTER_RIVAL", Starter.rival(game.data.pokemon, Pr.spec.species))
    end
    if Randomizer and Randomizer.refresh then Randomizer.refresh(game) end
    local keys = {}
    for key, value in pairs(Pr.spec.options) do keys[#keys + 1] = key .. "=" .. tostring(value) end
    table.sort(keys)
    L.say("profile %s: %s%s%s", Pr.name, table.concat(keys, " "),
      Pr.spec.seed and (" seed=" .. Pr.spec.seed) or "", Pr.spec.species and (" starter=" .. Pr.spec.species) or "")
  end

  -- The watches on the cart's modules (once a process).
  function Pr.watch(game)
    if rawget(_G, "PROFILE_WATCHING") then return end
    rawset(_G, "PROFILE_WATCHING", true)
    local Nuzlocke = module("runtime.Nuzlocke")
    if Nuzlocke then
      local release, first, after = Nuzlocke.release, Nuzlocke.firstEncounter, Nuzlocke.afterBattle
      -- Called at every battle's end: seen only when someone was released.
      Nuzlocke.release = function(save, name, when, ...)
        local fallen = release(save, name, when, ...)
        for _, f in ipairs(type(fallen) == "table" and fallen or {}) do
          Pr.seen("nuzlocke-fainted", ("%s L%s"):format(tostring(f.species), tostring(f.level)))
        end
        return fallen
      end
      -- A lost battle with no one left ends the run and turns the option off.
      -- The drivers lose on purpose (Polished's whiteout in violet.lua), so
      -- the profile turns it back on, as a logged stand-in, to keep the
      -- rules in force for the rest of the run.
      Nuzlocke.afterBattle = function(save, result, ctx, ...)
        local lines = after(save, result, ctx, ...)
        local r = Nuzlocke.record(save)
        if r.ended then
          Pr.seen("nuzlocke-ended", "a lost battle ended the run")
          r.ended = nil
          local Options = Nuzlocke.state and Nuzlocke.state.options or module("runtime.Options")
          Options.set(save, "nuzlocke", true)
          L.say("stand-in: the Nuzlocke run turned back on after a lost battle")
        end
        return lines
      end
      -- A wild encounter the rules give no catch (a second on a route, a
      -- dupe): the ball would be refused.
      Nuzlocke.firstEncounter = function(save, mapKey, species, ...)
        local verdict = first(save, mapKey, species, ...)
        if not Nuzlocke.mayCatch(verdict) then
          Pr.seen("nuzlocke-refused", ("%s on %s: %s"):format(tostring(species), tostring(mapKey), tostring(verdict)))
        end
        return verdict
      end
    end
    local Scaling = module("runtime.battle.Scaling")
    if Scaling and Scaling.toughen then
      local toughen = Scaling.toughen
      Scaling.toughen = function(evs, dvs, share, ...)
        if (tonumber(share) or 0) > 0 then Pr.seen("hard-trainers", "share " .. tostring(share)) end
        return toughen(evs, dvs, share, ...)
      end
    end
    local Casual = module("runtime.Casual")
    if Casual and Casual.awardOpts then
      local award = Casual.awardOpts
      Casual.awardOpts = function(save, opts, ...)
        local out = award(save, opts, ...)
        if type(opts) == "table" and type(out) == "table" and (out.baseMoney or 0) > (opts.baseMoney or 0) then
          Pr.seen("casual-pay", ("%s to %s"):format(opts.baseMoney, out.baseMoney))
        end
        return out
      end
    end
    -- The wild battles: the species, and under the randomizer whether the
    -- seed's map put it in place of another.
    local World = require("src.world.gen2.World")
    local play = World.playBattleMusic
    World.playBattleMusic = function(self, opts, ...)
      local wild = opts and opts.wild and opts.wild.species
      if wild then
        L.say("profile-wild: %s on %s", tostring(wild), tostring(self.map and self.map.id))
        local Randomizer = module("runtime.Randomizer")
        local map = Randomizer and Randomizer.forSave(self.save or game.save, game.data.pokemon)
        if map then
          for from, to in pairs(map) do
            if to == wild and from ~= wild then Pr.seen("randomizer-wild", ("%s for %s"):format(wild, from)) break end
          end
        end
      end
      return play(self, opts, ...)
    end
  end

  -- A segment's end: the starter (ANY STARTER), read off the party.
  function Pr.atEnd(game)
    -- LEVEL CAP: a party Pokemon held at the cap, none past it.
    if Pr.spec.options.levelCap then
      local LevelCap = module("runtime.LevelCap")
      local cap = LevelCap and LevelCap.forSave(game.save)
      for _, mon in ipairs(game.save.party or {}) do
        if cap and (mon.level or 1) > cap then
          L.say("profile-broken: %s at L%d, past the cap L%d", tostring(mon.species), mon.level, cap)
        elseif cap and mon.level == cap then
          Pr.seen("hard-cap", ("%s held at L%d"):format(tostring(mon.species), cap))
        end
      end
    end
    if not Pr.spec.species then return end
    -- The species and what it evolves into (an assist's levels evolve it).
    local line, queue = {}, { Pr.spec.species }
    while #queue > 0 do
      local id = table.remove(queue, 1)
      if not line[id] then
        line[id] = true
        local def = game.data.pokemon[id]
        for _, e in ipairs(type(def) == "table" and def.evolutions or {}) do
          if type(e) == "table" and type(e.into) == "string" then queue[#queue + 1] = e.into end
        end
      end
    end
    for _, mon in ipairs(game.save.party or {}) do
      if line[mon.species] then Pr.seen("anystarter", mon.species) end
    end
  end

  return Pr
end
