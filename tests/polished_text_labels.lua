-- The cart's own battle lines (cart/runtime/battle/Moves.lua) are the
-- ROM's, by label (b:romText).  Without a cache, each of those labels the
-- engine's text fixture lacks is added as its name and its slots
-- ("[RecoilText] {USER} ..."), so a test can check which line was said
-- without carrying the ROM's wording.  Only these labels: other modules
-- fall back on their own when a label is missing, and the tests rely on
-- that.
local LABELS = {
  "AttackMissedText", "BattleText_UserAteItem", "BattleText_UserHurtBySpikes",
  "BattleText_UserWasReleasedFromStringBuffer1", "BattleText_UsersHurtByStringBuffer1",
  "BattleText_WentBackToPlayer", "BlewToxicSpikesText", "BracedItselfText",
  "BrokeLightScreenText", "BrokeReflectText", "ButItFailedText", "HPIsFullText",
  "HailHitsText", "HailStartedText", "BattleText_TheHailStopped",
  "KnockedOffItemText", "ProtectedItselfText", "RecoilText",
  "RegainedHealthText", "SandstormHitsText", "SpikesText", "SwappedItemsText",
  "ToxicSpikesText", "TrickRoomEndedText", "TrickRoomText",
}
return function(text)
  for _, label in ipairs(LABELS) do
    if text[label] == nil then
      text[label] = "[" .. label .. "] {USER} {TARGET} {STRBUF}{PROMPT}"
    end
  end
  return text
end
