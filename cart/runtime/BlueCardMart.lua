-- Buena's prize counter: MARTTYPE_BLUECARD, BlueCardMart in
-- engine/items/mart.asm.
--
-- RADIO_TOWER_2F's receptionist (RadioTowerBuenaPrizeReceptionist) opens
-- `pokemart MARTTYPE_BLUECARD, 0` for a player holding the Blue Card.  The
-- cart had no dialog for it, so the `pokemart` did nothing and she could
-- not be talked to.  Polished's flow:
--
--   BlueCardMartData            data/items/buena_prizes.asm: nine prizes,
--                               `db item, points`
--   BlueCardBuyMenuLoop         the points in the top-right box, the list,
--                               ONE of the prize (no quantity), "...? Is
--                               that right?", the points compared, the bag
--   wBlueCardBalance            the engine's buenaPassword.balance (the
--                               Blue Card's own balance, VAR_BLUECARDBALANCE)
--
-- The lines are Polished's _Buena*Text (data/text/common_3.asm), read by
-- label when the text has them; Polished's own wording otherwise.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local BlueCardMart = {}

BlueCardMart.TYPE = "BLUECARD"
BlueCardMart.DIALOG = 12
BlueCardMart.MAX = 255

-- data/items/buena_prizes.asm
BlueCardMart.PRIZES = {
  { item = "ULTRA_BALL", points = 2 },
  { item = "FULL_RESTORE", points = 2 },
  { item = "ELIXIR", points = 2 },
  { item = "MAX_ELIXIR", points = 3 },
  { item = "NUGGET", points = 3 },
  { item = "RARE_CANDY", points = 4 },
  { item = "EVIOLITE", points = 5 },
  { item = "PP_UP", points = 6 },
  { item = "ABILITY_CAP", points = 7 },
}

BlueCardMart.LINES = {
  intro = { "_BuenaAskWhichPrizeText",
    "You can cash in\nyour saved points\ffor a lovely prize\nof your choice!\fWhich prize would\nyou like?" },
  finalPrice = { "_BuenaIsThatRightText", "{STRBUF}?\nIs that right?" },
  thanks = { "_BuenaHereYouGoText", "Here you go!" },
  noMoney = { "_BuenaNotEnoughPointsText", "You don't have\nenough points." },
  packFull = { "_BuenaNoRoomText", "You have no room\nfor it." },
  comeAgain = { "_BuenaComeAgainText", "Oh. Please come\nback again!" },
}

-- The engine ids of the prizes and their points by id.
function BlueCardMart.list(engineId)
  local ids, points = {}, {}
  for _, row in ipairs(BlueCardMart.PRIZES) do
    local id = engineId(row.item)
    if id then
      ids[#ids + 1] = id
      points[id] = row.points
    end
  end
  return ids, points
end

local function buena(save)
  if type(save) ~= "table" then return nil end
  local ok, Save = pcall(require, "src.core.gen2.Save")
  if not (ok and Save and Save.crystalState) then return nil end
  return Save.crystalState(save).buenaPassword
end

function BlueCardMart.points(save)
  local b = buena(save)
  return (b and b.balance) or 0
end

function BlueCardMart.setPoints(save, amount)
  local b = buena(save)
  if b then b.balance = math.max(0, math.min(math.floor(amount or 0), BlueCardMart.MAX)) end
end

-- "{n} Pts", right-aligned in `width` digits.
function BlueCardMart.text(amount, width)
  return ("%" .. width .. "d Pts"):format(math.max(0, math.floor(amount or 0)))
end

-- The mart's lines as MartMenu wants them: pages, finalPrice a function.
function BlueCardMart.lines(romText, CommonText)
  local out = {}
  for key, row in pairs(BlueCardMart.LINES) do
    local pages = CommonText.pages((romText and romText[row[1]]) or row[2])
    if key == "finalPrice" then
      out[key] = function(_qty, name) return CommonText.fill(pages, { name }) end
    else
      out[key] = pages
    end
  end
  return out
end

function BlueCardMart.apply(cache, Items, Log)
  local okMenu, MartMenu = Patch.require("src.ui.gen2.MartMenu")
  if not (okMenu and type(MartMenu) == "table") then return false end
  local CommonText = require("src.core.gen2.CommonText")
  local romText = cache and cache:data("rom_text") or {}
  local ids, points = BlueCardMart.list(Items.engineId)
  Items.MART_DIALOG.MARTTYPE_BLUECARD = BlueCardMart.DIALOG
  -- The lines registered are the BP clerk's (they are in every text table);
  -- MartMenu.new's wrap below puts Buena's over them.
  Items.CLERK_MARTS[BlueCardMart.DIALOG] = { name = BlueCardMart.TYPE, labels = Items.CLERK_MARTS[11].labels }
  Items.registerClerkMarts(MartMenu)
  if Items.state and Items.state.special then Items.state.special.MARTTYPE_BLUECARD = ids end
  local lines = BlueCardMart.lines(romText, CommonText)
  local function isBlue(self) return self.martType == BlueCardMart.TYPE end

  local new = Patch.original(MartMenu, "new")
  Patch.wrap(MartMenu, "new", function(game, opts, ...)
    local blue = opts and (opts.martType == BlueCardMart.DIALOG or opts.martType == BlueCardMart.TYPE)
    local self
    if blue then
      -- The intro is said in new(): the text has to be Buena's before it.
      local say = MartMenu.say
      MartMenu.say = function(menu, _, onDone) return say(menu, lines.intro, onDone) end
      local ok, made = pcall(new, game, opts, ...)
      MartMenu.say = say
      if not ok then error(made, 0) end
      self = made
    else
      self = new(game, opts, ...)
    end
    if not isBlue(self) then return self end
    for key, value in pairs(lines) do self.text[key] = value end
    self.cartMoneyText = function(n) return BlueCardMart.text(n, 3) end
    self.cartPriceText = function(n) return " " .. BlueCardMart.text(n, 2) end
    self.cartMoneyX = 11
    for _, entry in ipairs(self.entries or {}) do entry.price = points[entry.id] or 0 end
    return self
  end)
  local money = Patch.original(MartMenu, "money")
  Patch.wrap(MartMenu, "money", function(self, ...)
    if isBlue(self) then return BlueCardMart.points(self.save) end
    return money(self, ...)
  end)
  local setMoney = Patch.original(MartMenu, "setMoney")
  Patch.wrap(MartMenu, "setMoney", function(self, amount, ...)
    if isBlue(self) then return BlueCardMart.setPoints(self.save, amount) end
    return setMoney(self, amount, ...)
  end)
  -- One of the prize, no quantity (BlueCardMartComparePoints sets 1).
  local offer = Patch.original(MartMenu, "offerToBuy")
  Patch.wrap(MartMenu, "offerToBuy", function(self, ...)
    if not isBlue(self) then return offer(self, ...) end
    local entry = self:selected()
    if not entry then return end
    self.qtyItem, self.qty, self.qtyMax = entry, 1, 1
    self:confirmPurchase()
  end)
  if Log then Log.say("blue card mart: Buena's prizes, %d of them, paid in Blue Card points", #ids) end
  return true
end

return BlueCardMart
