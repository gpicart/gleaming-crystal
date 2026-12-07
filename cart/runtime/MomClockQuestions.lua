-- Mom's weekday and Daylight Saving Time questions, taken out
-- (docs/dev/game-clock-plan.md, PR 2, decision 6).
--
-- The game keeps its own clock (GameClock.lua): a new game starts on a
-- Monday and the clock never follows the PC's, so there is no weekday to
-- set and no daylight saving to adjust.  Mom's Pokegear event
-- (PLAYERS_HOUSE_1F) keeps everything else: her lines, the Pokegear, the
-- flags, her number, the scene, and the Running Shoes question.
--
-- In Polished's script the questions are one stretch: `special
-- SetDayOfWeek`, then the DST question with its two specials and their
-- loops, ending in an `sjumpfwd` to the Running Shoes part.  The stretch
-- from the special to that jump goes, so the jump follows the Pokegear's
-- lines directly; the two blocks the loops jumped to stay in the table,
-- unreached.  Two lines lose their clock sentence:
--   "…a good trainer.  Oh, the day of the week isn't set.  You mustn't
--    forget that!"                         -> "…a good trainer."
--   "Come home to adjust your clock for Daylight Saving Time.  By the way,
--    do you know how to use your new Running Shoes?"
--                                          -> "By the way, do you know…"
--
-- Found by the special and the words, not by address.  Running it twice
-- changes nothing.
local MomClockQuestions = {}

MomClockQuestions.SPECIALS = { SetDayOfWeek = true, Special_SetDayOfWeek = true }
MomClockQuestions.WEEKDAY = "Oh,%sthe%sday%sof%sthe%sweek"
MomClockQuestions.SHOES = "By%sthe%sway,"
MomClockQuestions.DST = "Daylight%sSaving%sTime"

local function isSetDay(row)
  return type(row) == "table" and row.op == "special" and MomClockQuestions.SPECIALS[tostring(row.special)] == true
end

-- `text` without the sentence starting at `pattern` and everything after
-- it, its terminator ("{DONE}") kept; nil when the pattern is not there.
function MomClockQuestions.cutFrom(text, pattern)
  if type(text) ~= "string" then return nil end
  local at = text:find(pattern)
  if not at then return nil end
  local done = text:match("({DONE})%s*$") or ""
  local head = text:sub(1, at - 1):gsub("%s+$", "")
  return head .. done
end

-- `text` from the sentence starting at `pattern`; nil when not there.
function MomClockQuestions.keepFrom(text, pattern)
  if type(text) ~= "string" then return nil end
  local at = text:find(pattern)
  if not at or at == 1 then return nil end
  return text:sub(at)
end

-- `scripts`: the cache's scripts (key -> rows); `texts`: its text table.
-- Returns the rows taken out and the lines changed.
function MomClockQuestions.apply(scripts, texts)
  local rows, lines = 0, 0
  if type(scripts) ~= "table" then return rows, lines end
  for _, list in pairs(scripts) do
    if type(list) == "table" then
      local at
      for i, row in ipairs(list) do
        if isSetDay(row) then at = i break end
      end
      local jump
      for i = (at or #list) + 1, #list do
        if tostring(list[i].op):find("^sjump") then jump = i break end
      end
      if at and jump then
        local before = list[at - 1]
        if before and before.op == "promptbutton" and list[at - 2] and list[at - 2].op == "writetext" then
          local key = list[at - 2].text
          local cut = type(texts) == "table" and MomClockQuestions.cutFrom(texts[key], MomClockQuestions.WEEKDAY)
          if cut then texts[key] = cut lines = lines + 1 end
        end
        for _ = at, jump - 1 do table.remove(list, at) end
        rows = rows + (jump - at)
      end
    end
  end
  for key, text in pairs(type(texts) == "table" and texts or {}) do
    if type(text) == "string" and text:find(MomClockQuestions.DST) then
      local kept = MomClockQuestions.keepFrom(text, MomClockQuestions.SHOES)
      if kept then texts[key] = kept lines = lines + 1 end
    end
  end
  return rows, lines
end

return MomClockQuestions
