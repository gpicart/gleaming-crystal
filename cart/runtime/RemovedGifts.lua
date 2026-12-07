-- Gifts the cart takes out of Polished's scripts.
--
-- GBC Sounds (the Radio Tower 3F woman's thanks once Team Rocket is gone):
-- Polished's music player is a full screen of its own (audio/
-- music_player.asm) the cart does not have, so the key item did nothing
-- from the bag (tools/coverage.lua).  gpicart chose to drop it for now
-- (2026-11-18).  Her script keeps its event, so she says "You were simply
-- marvelous!" afterwards as before; the give, its `iffalse_endtext` and the
-- line explaining the item go, the thanks no longer promise a token, and its
-- `promptbutton` becomes a `waitbutton` so the box closes on a press.
--
-- Found by the row that gives the item, not by address.  Running it twice
-- changes nothing.
local RemovedGifts = {}

RemovedGifts.GIFTS = {
  {
    item = "GBC_SOUNDS", key = true,
    -- RadioTower3FCooltrainerFYoureMyHeroText; changed only while it still
    -- promises the gift.
    names = "token", line = "Thank you!\nYou're my hero!{DONE}",
  },
}

-- A key item and a pocket item can share a number, so each kind has its own ops.
local GIVES = {
  [true] = { verbosegivekeyitem = true, givekeyitem = true },
  [false] = { verbosegiveitem = true, giveitem = true },
}

local function indexOf(items, gift)
  local pool = gift.key and type(items.keyItems) == "table" and items.keyItems or items
  local row = pool[gift.item]
  return type(row) == "table" and row.index or nil
end

local function arg1(row)
  if type(row.args) == "table" and row.args[1] ~= nil then return row.args[1] end
  return row.item
end

-- `scripts`: the cache's scripts (key -> rows); `texts`: its text table;
-- `items`: Polished's items (key items under `keyItems`).  Returns how many
-- gifts and lines it took out.
function RemovedGifts.apply(scripts, texts, items)
  local gifts, lines = 0, 0
  if type(scripts) ~= "table" or type(items) ~= "table" then return gifts, lines end
  for _, gift in ipairs(RemovedGifts.GIFTS) do
    local index = indexOf(items, gift)
    for _, list in pairs(index and scripts or {}) do
      local at
      for i, row in ipairs(type(list) == "table" and list or {}) do
        if type(row) == "table" and GIVES[gift.key == true][row.op] and arg1(row) == index then at = i end
      end
      if at then
        local before = list[at - 1]
        local thanks = before and before.op == "promptbutton" and list[at - 2]
        if before and before.op == "promptbutton" then before.op = "waitbutton" end
        local drop = 1
        if list[at + 1] and tostring(list[at + 1].op):find("^iffalse") then drop = drop + 1 end
        if list[at + drop] and list[at + drop].op == "writetext" then drop = drop + 1 end
        if list[at + drop] and list[at + drop].op == "waitbutton" then drop = drop + 1 end
        for _ = 1, drop do table.remove(list, at) end
        gifts = gifts + 1
        local key = thanks and thanks.op == "writetext" and thanks.text
        local old = key and type(texts) == "table" and texts[key]
        if type(old) == "string" and old:find(gift.names, 1, true) then
          texts[key] = gift.line
          lines = lines + 1
        end
      end
    end
  end
  return gifts, lines
end

return RemovedGifts
