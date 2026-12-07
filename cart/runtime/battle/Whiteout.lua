-- Polished's whiteout and its badges (docs/dev/phase6-plan.md, PR 3).
--
-- engine/events/whiteout.asm: a lost battle costs Polished's LoseMoney (Gen
-- VI's rule: a base payout by badge count times the party's highest level,
-- never more than the wallet), not Crystal's half of the money, and says so:
-- "paid ¥N to the winner" against a trainer, "panicked and dropped ¥N"
-- against a wild Pokemon, the plain line with an empty wallet.  Before that,
-- LostBattle (engine/battle/core.asm) prints the trainer's loss text when it
-- has one, for every trainer battle and not only the ones that can be lost.
--
-- Polished has no badge boosts: BadgeStatBoosts and DoBadgeTypeBoosts are
-- not in its battle engine.  The engine gives the player 1/8 more in four
-- stats and 1/8 more damage for each badge type; both are off here.
--
-- Mechanisms (docs/dev/cart-seams.md): patches of Battle.lostBattle,
-- Battle.battleBadgeBoosts and Battle.badgeTypeBoost
-- (src/battle/gen2/Battle.lua), and of CallAsm's HalveMoney (ALL and HANDLERS)
-- (src/script/gen2/CallAsm.lua), which the engine's whiteout runs.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Whiteout = {}

-- LoseMoney's .BasePayouts, by badges owned (Johto and Kanto, at most 8).
Whiteout.BASE_PAYOUTS = { 8, 16, 24, 36, 48, 64, 80, 100, 120 }

Whiteout.state = { pending = nil, romText = nil }

local function count(t)
  local n = 0
  for _, v in pairs(type(t) == "table" and t or {}) do if v then n = n + 1 end end
  return n
end

-- The badges LoseMoney counts (CountSetBits over wBadges, both regions).
function Whiteout.badgeCount(save)
  local player = save and save.player or {}
  return count(player.badges) + count(player.kantoBadges)
end

-- LoseMoney: the amount taken, 0 with an empty wallet.
function Whiteout.loss(money, badges, party)
  money = money or 0
  if money <= 0 then return 0 end
  local base = Whiteout.BASE_PAYOUTS[math.min(badges or 0, 8) + 1]
  local level = 0
  for _, mon in ipairs(party or {}) do
    if (mon.level or 0) > level then level = mon.level end
  end
  return math.min(money, base * level)
end

-- The whiteout's text label: WhiteoutText with nothing taken,
-- WhiteoutToTrainerText against a trainer, WhiteoutToWildText otherwise.
function Whiteout.label(amount, trainer)
  if (amount or 0) <= 0 then return "WhiteoutText" end
  return trainer and "WhiteoutToTrainerText" or "WhiteoutToWildText"
end

-- The line with the player's name and the amount in, its {DONE} dropped.
function Whiteout.text(romText, label, player, amount)
  local text = romText and romText[label]
  if type(text) ~= "string" then return nil end
  text = text:gsub("{DONE}", ""):gsub("{PROMPT}", "")
  text = text:gsub("{PLAYER}", function() return player or "" end)
  text = text:gsub("{NUM}", function() return tostring(amount or 0) end)
  return text
end

-- Battle:lostBattle's whiteout arm, as Polished's LostBattle and
-- Script_Whiteout's text.  The money is taken where the engine takes it
-- (HalveMoney, below), so a Bug Contest loss still costs nothing.
function Whiteout.patch(Battle, CallAsm)
  local lost = Patch.original(Battle, "lostBattle")
  Patch.wrap(Battle, "lostBattle", function(self, ...)
    local whiteout = not self.linkBattle and not self.inBattleTowerBattle
      and self.battleType ~= Battle.BATTLETYPE_CANLOSE
    if not whiteout then return lost(self, ...) end
    if self.trainer and type(self.trainer.lossText) == "string" and self.trainer.lossText ~= "" then
      self:printWinLossText("lose")
    end
    local save = self.save
    local player = save and save.player or {}
    local amount = Whiteout.loss(player.money, Whiteout.badgeCount(save), save and save.party)
    Whiteout.state.pending = amount
    local text = Whiteout.text(Whiteout.state.romText, Whiteout.label(amount, self.trainer ~= nil),
      player.name, amount)
    if text then self:emit({ kind = "message", text = text }) end
    self:endBattle("lose")
    return true
  end)
  Patch.replace(Battle, "battleBadgeBoosts", function() return {} end)
  Patch.replace(Battle, "badgeTypeBoost", function() return false end)
  local function loseMoney(ctx)
    local save = ctx and ctx.game and ctx.game.save
    local player = save and save.player
    if not player then return nil end
    local amount = Whiteout.state.pending
    if amount == nil then
      amount = Whiteout.loss(player.money, Whiteout.badgeCount(save), save.party)
    end
    Whiteout.state.pending = nil
    player.money = math.max(0, (player.money or 0) - amount)
    return nil
  end
  -- CallAsm.run reads CallAsm.ALL; HANDLERS is the table it was built from.
  Patch.replace(CallAsm.HANDLERS, "HalveMoney", loseMoney)
  if CallAsm.ALL then Patch.replace(CallAsm.ALL, "HalveMoney", loseMoney) end
end

function Whiteout.apply(_mod, cache, Log)
  Whiteout.state.romText = cache:data("rom_text")
  Whiteout.patch(require("src.battle.gen2.Battle"), require("src.script.gen2.CallAsm"))
  Log.say("whiteout: Polished's money loss and lines; the badge boosts off")
end

return Whiteout
