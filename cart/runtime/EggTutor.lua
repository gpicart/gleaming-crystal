-- The egg-move tutor: the Day-Care couple's daughter, in
-- their house on Route 34.
--
-- She teaches a party Pokemon one of its species' egg moves (the form's
-- record, else the species', else its base form's when those have none:
-- Breeding.baseForm, the species an egg of it hatches as), for ¥3,000 a
-- move.  The list is the move reminder's screen (ui/RelearnList.lua) and the
-- learning the engine's (Game2:learnMoveOn, which asks for a move to forget);
-- the money is taken only when a move is learned.  A Pokemon that already
-- knows every egg move, or whose species has none, is told so.  No option:
-- she is a person in a house.
--
-- The badges cap what an attack may hit for (Sets.powerCap, the rule of the
-- trainers' sets: 60 below five badges, 80 below eight, anything from
-- eight); a status move is always there.  The house's Tutor Master, who
-- shares this talk, goes by the same rule.
--
-- She is an object added to DAYCARE when the data is routed, with a
-- one-command script, as GoldenrodPeople.lua adds its four.
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local MODULE = ...
local ROOT = (MODULE or ""):gsub("EggTutor$", "")

local EggTutor = {}

EggTutor.PRICE = 3000
EggTutor.OP = "cart_egg_tutor"
EggTutor.SCRIPT = "cart:people:eggTutor"
-- A floor cell of the house, off the couple's and the doors' (seen in the
-- driver's shot).
EggTutor.NPC = { map = "DAYCARE", x = 7, y = 3, sprite = "SPRITE_LASS", movement = "STANDING_LEFT" }

EggTutor.TEXT = {
  hello = "Hi! I'm the Day-\nCare couple's\vdaughter.\fI can teach a\nPokémon a move it"
    .. "\vcould know from\van Egg.\fStronger moves\nneed more Badges.\fIt's ¥{PRICE} a\nmove. Want one?",
  noMoney = "Oh… You don't\nhave enough money.",
  which = "Which Pokémon?",
  egg = "An Egg can't\nlearn anything\vyet!",
  none = "{STRBUF} has no\nEgg moves I can\vteach, sorry.",
  knowsAll = "{STRBUF} already\nknows every Egg\vmove!",
  strong = "The Egg moves left\nfor {STRBUF}\vneed more Badges!",
  done = "There! {STRBUF}\nlearned it.",
  bye = "Come back any\ntime!",
}

local isEgg = Util.isEgg

-- The egg moves a species offers: the form's record, the species', the base
-- form's (the first of them that has any).
function EggTutor.eggMoves(data, mon)
  if type(mon) ~= "table" or isEgg(mon) then return {} end
  local defs = {}
  local okF, Forms = pcall(require, ROOT .. "Forms")
  if okF and Forms.defFor then defs[#defs + 1] = Forms.defFor(data, mon) end
  local pokemon = data and data.pokemon or {}
  defs[#defs + 1] = pokemon[mon.species]
  local okB, Breeding = pcall(require, "src.core.gen2.Breeding")
  if okB and Breeding.baseForm then
    local ok, base = pcall(Breeding.baseForm, data, mon.species)
    if ok and base then defs[#defs + 1] = pokemon[base] end
  end
  for _, def in ipairs(defs) do
    if type(def) == "table" and type(def.eggMoves) == "table" and #def.eggMoves > 0 then return def.eggMoves end
  end
  return {}
end

-- Moves whose listed power is not what they hit for.
EggTutor.POWER = { GYRO_BALL = 80, DUAL_CHOP = 80, TRIPLE_AXEL = 100 }

function EggTutor.power(data, move)
  if EggTutor.POWER[move] then return EggTutor.POWER[move] end
  local def = data and data.moves and data.moves[move]
  return def and tonumber(def.power) or 0
end

-- The most power she teaches with `save`'s badges.
function EggTutor.cap(save)
  local count = require(ROOT .. "battle.Whiteout").badgeCount(save)
  return require(ROOT .. "battle.challenge.Sets").powerCap(count)
end

-- The ones it does not know, in the table's order, none over `cap` (nil for
-- no cap).  Second value: whether the species has any at all; third: how
-- many the cap left out.
function EggTutor.offer(data, mon, cap)
  local all = EggTutor.eggMoves(data, mon)
  local known = {}
  for _, m in ipairs(type(mon) == "table" and mon.moves or {}) do
    local id = type(m) == "table" and m.id or m
    if id then known[id] = true end
  end
  local out, seen, strong = {}, {}, 0
  for _, move in ipairs(all) do
    if not known[move] and not seen[move] then
      seen[move] = true
      if cap and EggTutor.power(data, move) > cap then strong = strong + 1
      else out[#out + 1] = move end
    end
  end
  return out, #all > 0, strong
end

-- ------------------------------------------------------------ the talk

local function S() return require("src.script.gen2.Specials").shared end

local function yesNo(vm, text)
  S().showRawHeld(vm, text)
  return coroutine.yield({ kind = "yesorno" }) and true or false
end

-- What she says when she cannot help `mon`: the line's key and the answer.
local function refusal(any, strong)
  if not any then return "none", "none" end
  if strong > 0 then return "strong", "strong" end
  return "knowsAll", "all"
end

-- `env`: money(), pay(n), sfx(name), name(mon), data(), save(), teach(mon,
-- moves, done) (done(true) once a move is learned).  `lines` (the house's Tutor
-- Master) overrides some of EggTutor.TEXT.  `price`: the house's Tutor
-- Master teaches for 0; nil is EggTutor.PRICE (half with CASUAL).
function EggTutor.talk(vm, env, lines, price)
  local T = EggTutor.TEXT
  if lines then
    local merged = {}
    for k, v in pairs(EggTutor.TEXT) do merged[k] = v end
    for k, v in pairs(lines) do merged[k] = v end
    T = merged
  end
  -- Half with CASUAL; the greeting says the price.
  price = price or require(ROOT .. "Options").price(env.save and env.save() or nil, EggTutor.PRICE)
  local People = require(ROOT .. "GoldenrodPeople")
  local cap = env.save and EggTutor.cap(env.save()) or nil
  if not yesNo(vm, People.priced(T.hello, price)) then return vm:showRaw(T.bye), "no" end
  if env.money() < price then return vm:showRaw(T.noMoney), "money" end
  -- B on the move list, or a Pokemon she can't help, is back to the party
  -- (the Move Maniac's way); B on the party is goodbye.  The answer is the
  -- last thing that happened ("cancel" when nothing did).
  local last = "cancel"
  while true do
    vm:showRaw(T.which)
    local _, mon = S().selectMon(vm, "choose")
    if not mon then return vm:showRaw(T.bye), last end
    if isEgg(mon) then
      vm:showRaw(T.egg)
      last = "egg"
    else
      vm:setStringBuffer(env.name(mon))
      local moves, any, strong = EggTutor.offer(env.data(), mon, cap)
      if #moves == 0 then
        local line, answer = refusal(any, strong)
        vm:showRaw(T[line])
        last = answer
      elseif S().block(vm, function(done) env.teach(mon, moves, done) end) then
        break
      else
        last = "declined"
      end
    end
  end
  if price > 0 then env.pay(price) end
  if env.sfx then env.sfx("Sfx_Transaction") end
  vm:showRaw(T.done)
  return nil, "taught"
end

-- ------------------------------------------------------------ the wiring

EggTutor.state = {}

function EggTutor.install(maps, scripts, sprites)
  local People = require(ROOT .. "GoldenrodPeople")
  local def = maps and maps[EggTutor.NPC.map]
  if type(def) ~= "table" then return 0 end
  def.objects = def.objects or {}
  for _, obj in ipairs(def.objects) do
    if obj.cartPerson == "eggTutor" then return 0 end
  end
  def.objects[#def.objects + 1] = People.object("eggTutor", EggTutor.NPC, #def.objects + 1, sprites)
  if scripts then
    scripts[EggTutor.SCRIPT] = {
      { op = "faceplayer" }, { op = "opentext" }, { op = EggTutor.OP }, { op = "closetext" }, { op = "end" },
    }
  end
  return 1
end

function EggTutor.env(mod)
  local People = require(ROOT .. "GoldenrodPeople")
  local env = People.env(mod)
  -- done(true) once a move is learned, done(false) on B on the list; a
  -- learning declined (the forget screen's B) is back to the list.
  function env.teach(mon, moves, done)
    local game = mod.game
    local stack = game and game.stack
    local function open()
      local ok = game and pcall(require("src.ui.Screens").push, game, "GleamingRelearn", {
        mon = mon, moves = moves, tile = "M_TEACH",
        onCancel = function()
          if stack then stack:pop() end
          done(false)
        end,
        onChoose = function(moveId)
          if stack then stack:pop() end
          if not game.learnMoveOn then return done(false) end
          game:learnMoveOn(mon, moveId, function(learned)
            if learned then return done(true) end
            open()
          end)
        end,
      })
      if not ok then done(false) end
    end
    open()
  end
  return env
end

function EggTutor.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  local added = 0
  if data then
    added = EggTutor.install(data.gen2Maps, data.gen2Scripts, rawget(data, "gen2Sprites") or data.sprites)
  end
  local env = EggTutor.env(mod)
  EggTutor.state.env = env
  if link and link.OWN then
    link.OWN[EggTutor.OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      if vm then
        local _, result = EggTutor.talk(vm, env)
        EggTutor.state.last = result
        -- Lyra's egg-move tip is found (Tips.lua).
        if result == "taught" and env.save then
          pcall(function() require(ROOT .. "Tips").use(env.save(), "eggtutor") end)
        end
      end
      return nil
    end
  end
  if Log then Log.say("egg tutor: %d in the Day-Care (¥%d a move)", added, EggTutor.PRICE) end
  return added
end

return EggTutor
