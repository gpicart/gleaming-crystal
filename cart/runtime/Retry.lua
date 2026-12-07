-- Retry a lost boss battle.
--
-- Not Polished's.  With RETRY BOSSES on (off by default), losing to a boss
-- (Scaling.isBoss: the sixteen leaders, the Elite Four, Lance, Red, Leaf,
-- Blue, Lyra, the rival, Team Rocket's executives and Giovanni, Polished's
-- named characters such as Prof. Elm, and the cart's rivals and leaders
-- that say so)
-- asks "Try again?" once the battle has faded out, on a card of its own
-- (ui/RetryCard.lua, docs/dev/last-screens-plan.md): the boss, what
-- they had left, and "Try again" / "Give up" (B answers nothing).  YES puts the game back
-- as it was right before the boss's scene started: the player on the same
-- tile, the party's HP and PP, the bag and the money as they were, the
-- trainer still unbeaten; no money is lost and nothing is healed.  NO is
-- Polished's whiteout as always.
--
-- The point to go back to is the last moment the world was idle before the
-- scene (Snapshot.busy turning true with the player on a tile, or a map
-- change settling), snapshotted only while the option is on.  Facilities,
-- Trial Isle and the Bug-Catching Contest never retry (their own rules
-- decide a loss).  A boss battle the story lets the player lose (Elm's,
-- Cap's and Laser's first ones, the house visits) asks too: "Give up" is
-- the loss as Polished plays it, no whiteout.
--
-- The money line: when a retry is on offer, the loss's "paid ¥N" line is
-- not printed in battle (nothing has been paid yet); on NO the money is
-- taken by the whiteout as before.
--
-- Mechanisms: the per-step listener of Snapshot.lua; Battle.lostBattle
-- wrapped (over Whiteout.lua's) and BattleState.completeBattle wrapped
-- (patches, docs/dev/cart-seams.md).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local PREFIX = (...):match("^(.-)[^%.]+$")
local Snapshot = require(PREFIX .. "Snapshot")
local RetryCard = require(PREFIX .. "ui.RetryCard")

local Retry = {}

Retry.QUESTION = "Try again?"

Retry.state = { options = nil, point = nil, pointMap = nil, wasIdle = false, pending = nil, log = nil,
  isBoss = nil, cacheClass = nil, recheck = nil }

function Retry.enabled(save)
  local Options = Retry.state.options
  if not Options then return false end
  return Options.get(save, "retryBosses") == true
end

-- Whether the trainer of a battle is a boss.  `classes` is
-- game.data.trainers.classes (by name), for a class given by name.  The
-- engine's class records (Trainers.record) do not carry the cart's
-- `boss = true` (Cap, Laser, the Orange leaders), so a class that is not a
-- boss there is asked again as the cache has it (Retry.state.cacheClass,
-- Identity's index of the cache's classes; gpicart's playtest, 2026-11-18:
-- the loss to Laser on Route 38 offered no retry).
function Retry.bossTrainer(trainer, classes)
  if type(trainer) ~= "table" then return false end
  local isBoss = Retry.state.isBoss
  if not isBoss then return false end
  local class = trainer.classId or trainer.class
  local id = type(class) == "string" and class or nil
  if id and classes then class = classes[id] or class end
  if isBoss(class) then return true end
  local cacheClass = id and Retry.state.cacheClass and Retry.state.cacheClass(id)
  return cacheClass ~= nil and isBoss(cacheClass) and true or false
end

-- Whether a lost battle offers the retry.
function Retry.eligible(battle, save, mapId, classes)
  if type(battle) ~= "table" or not Retry.enabled(save) then return false end
  if battle.linkBattle or battle.inBattleTowerBattle or battle.wild or not battle.trainer then return false end
  if Snapshot.excludedMap(mapId) then return false end
  local okC, BugContest = pcall(require, "src.core.gen2.BugContest")
  if okC and BugContest.isActive and BugContest.isActive(save) then return false end
  return Retry.bossTrainer(battle.trainer, classes)
end

-- After a Try again, the step the player was standing on is asked again.
-- A scene started by a step (a coord event: Silver in the Goldenrod
-- Underground, the rivals' trigger cells) only fires when a step lands
-- (World:tryCoordScript after Player:update), and the point was taken with
-- the player already on that cell; restored there, the next step leaves
-- it and the battle was walked past (gpicart's playtest, 2026-11-25).  So
-- the first idle frame back on the same map and cell runs
-- World:tryCoordScript once, as the step that landed there did.  Returns
-- whether it started a script.
function Retry.recheck(game)
  local want = Retry.state.recheck
  if not want then return false end
  local world = game and game.world
  local player = world and world.player
  if Snapshot.busy(game) or not player or player.moving then return false end
  Retry.state.recheck = nil
  if world.map.id ~= want.map or player.cellX ~= want.x or player.cellY ~= want.y then return false end
  if not world.tryCoordScript then return false end
  local started = world:tryCoordScript() and true or false
  if started and Retry.state.log then Retry.state.log.say("retry: the step's scene starts again") end
  return started
end

-- The step listener: keeps the retry point.  A point is taken on the
-- frame something starts holding the world (Snapshot.busy turning true:
-- a script, a text box, a screen, a battle) with the player standing on a
-- tile, which is the state right before whatever started.
function Retry.step(game)
  if not Retry.enabled(game and game.save) then
    Retry.state.point, Retry.state.wasIdle = nil, false
    return
  end
  if Retry.state.recheck and Retry.recheck(game) then
    Retry.state.wasIdle = false
    return
  end
  local world = game.world
  local mapId = world and world.map and world.map.id
  local busy = Snapshot.busy(game)
  if Retry.state.wasIdle and busy and not Snapshot.excludedMap(mapId) then
    local player = world and world.player
    if player and not player.moving then
      local text = Snapshot.encode(game)
      if text then Retry.state.point, Retry.state.pointMap = text, mapId end
    end
  end
  Retry.state.wasIdle = not busy
end

-- The place the battle was fought: the world's landmark name.
local function placeName(game)
  local world = game and game.world
  local id = world and world.currentLandmarkId and world:currentLandmarkId()
  local entry = id and world.landmarks and world.landmarks.landmarks and world.landmarks.landmarks[id]
  local name = entry and (entry.plate or entry.name) or ""
  return (tostring(name):gsub("\n", " "))
end

-- What the retry card shows, read off the battle screen while the battle
-- is still alive (`state` the BattleState): { name, class, place, left,
-- active }, and a function drawing the boss's picture at (x, y), or nil.
function Retry.card(state, game)
  local battle = state and state.battle or {}
  local trainer = battle.trainer or {}
  local left = 0
  for _, mon in ipairs(battle.enemyParty or {}) do
    if (mon.hp or 0) > 0 then left = left + 1 end
  end
  local enemy = battle.enemy
  local active
  if enemy then
    local okName, name = pcall(state.name, state, enemy)
    active = { name = okName and name or tostring(enemy.species or ""), hp = enemy.hp or 0, max = enemy.maxHp or 0 }
  end
  local Battle = package.loaded["src.battle.gen2.Battle"]
  local canLose = Battle ~= nil and battle.battleType ~= nil and battle.battleType == Battle.BATTLETYPE_CANLOSE
  local card = { name = trainer.name or "", class = trainer.className or "", place = placeName(game),
    left = left, active = active, canLose = canLose }
  local image = state and state.enemyTrainerImage
  local pic
  if image then
    local colours
    if state.cachedTrainerColors and state.enemyTrainerClass then
      local ok, c = pcall(state.cachedTrainerColors, state, state.enemyTrainerClass)
      colours = ok and c or nil
    end
    local trueColor = state.enemyTrainerTrueColor
    pic = function(x, y)
      require(PREFIX .. "ui.MomentView").drawPic(image, nil, nil, colours, trueColor, x, y)
    end
  end
  return card, pic
end

-- Battle:lostBattle over Whiteout.lua's: with a retry on offer, the trainer's
-- loss line and the end, and the retry marked.
function Retry.patch(Battle, BattleState, getGame)
  if Battle.cartRetryPatched then return end
  Battle.cartRetryPatched = true
  local lost = Patch.original(Battle, "lostBattle")
  Patch.wrap(Battle, "lostBattle", function(self, ...)
    local game = getGame()
    local save = self.save or (game and game.save)
    local world = game and game.world
    local mapId = Retry.state.pointMap
    -- A can-lose battle offers it too (gpicart, 2026-11-27: Elm's one
    -- battle, lost, was gone for good); "Give up" goes on as the story
    -- always did.
    local offer = not self.linkBattle and not self.inBattleTowerBattle
    local classes = game and game.data and game.data.trainers and game.data.trainers.classes
    if offer and Retry.state.point and world and world.map and mapId == world.map.id
        and Retry.eligible(self, save, mapId, classes) then
      Retry.state.pending = { point = Retry.state.point }
      -- A can-lose loss pays nothing and whites nothing out: the chain's
      -- own end, with the card after it.
      if self.battleType == Battle.BATTLETYPE_CANLOSE then return lost(self, ...) end
      if self.trainer and type(self.trainer.lossText) == "string" and self.trainer.lossText ~= "" then
        self:printWinLossText("lose")
      end
      self:endBattle("lose")
      return true
    end
    Retry.state.pending = nil
    return lost(self, ...)
  end)

  local complete = Patch.original(BattleState, "completeBattle")
  Patch.wrap(BattleState, "completeBattle", function(self, ...)
    local pending = Retry.state.pending
    if not (pending and self.battle and self.battle.outcome == "lose") then
      return complete(self, ...)
    end
    Retry.state.pending = nil
    local game = self.game
    local args = { ... }
    self.phase = "retry"
    local card, pic = Retry.card(self, game)
    RetryCard.push(game, { card = card, pic = pic, onAnswer = function(yes)
      if yes then
        local save = Snapshot.decode(pending.point)
        if save then
          if game.world then game.world.battleActive = nil end
          game.stack:clear()
          local at = save.position
          Snapshot.load(game, save)
          Retry.state.recheck = type(at) == "table" and at.map and { map = at.map, x = at.x, y = at.y } or nil
          if Retry.state.log then Retry.state.log.say("retry: back before the boss") end
          return
        end
      end
      complete(self, unpack(args))
    end })
  end)
end

function Retry.apply(mod, Options, Scaling, Log, Identity)
  Retry.state.options = Options
  Retry.state.cacheClass = function(id)
    local byClass = Identity and Identity.state.trainers and Identity.state.trainers[id]
    local _, entry = next(byClass or {})
    return entry and entry.class
  end
  Retry.state.log = Log
  Retry.state.isBoss = Scaling.isBoss
  Snapshot.onStep(Retry.step)
  mod.events:on("save.loaded", function() Retry.state.wasIdle, Retry.state.pending = false, nil end)
  mod.events:on("map.entered", function() Retry.state.wasIdle = false end)
  Retry.patch(require("src.battle.gen2.Battle"), require("src.ui.gen2.BattleState"),
    function() return mod.game end)
  Log.say("retry: a lost boss battle can be fought again (RETRY BOSSES)")
end

return Retry
