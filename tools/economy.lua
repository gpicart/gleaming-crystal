-- The cart's economy, written down (phase 29, PR 6; docs/dev/phase29-plan.md).
--
--   lua tools/economy.lua            the tables, in Markdown
--   lua tools/economy.lua --check    exits 1 if a module lacks a constant
--
-- Every source and sink of money and BP the cart adds or changes: what,
-- when in the story it opens, how much, how often.  The numbers come from
-- the modules' own constants, so the table cannot drift from the code.
-- What the tool cannot read (Polished's facilities, the BP marts' lists,
-- a trainer's prize money) is written by hand and marked "ROM".
--
-- Then the BP a day and a week for a player who does every capped thing,
-- at three points of the game, against what there is to buy.  The
-- facilities (Tower, Factory, Hall, Arcade) are uncapped: a run is counted
-- apart, never in the day's total.
local Economy = {}

package.path = "./?.lua;./?/init.lua;" .. package.path

local function mod(name) return require("cart.runtime." .. name) end

-- ------------------------------------------------------------ the rows

-- { what, opens, amount (number or text), cadence, from = "cart" | "ROM" }
function Economy.bpSources()
  local Missions, Wanderer, Visitors = mod("Missions"), mod("Wanderer"), mod("HouseVisitors")
  local Heist, Challenger, Cup = mod("Heist"), mod("Challenger"), mod("Cup")
  local Finale, Prizes = mod("RivalsFinale"), mod("CompletionPrizes")
  local rows = {
    { key = "missions", what = "Daily missions", opens = "start", per = "day",
      amount = Missions.COUNT * Missions.BP, note = ("%d missions x %d BP, plus an item each"):format(Missions.COUNT, Missions.BP) },
    { key = "wanderer", what = "Wandering trainer", opens = "2 badges", per = "day",
      amount = Wanderer.BP, note = ("from badge %d; won or lost, once"):format(Wanderer.FROM_BADGES) },
    { key = "heist", what = "Rocket heist (executive)", opens = "Radio Tower", per = "3 days",
      amount = Heist.BP, note = "one place every three days" },
    { key = "visitors", what = "House visitor's battle", opens = "house + a rival's last battle", per = "day",
      amount = Visitors.BP, share = 0.75 * 4 / 6, note = "one day in four nobody; 4 of the 6 visitors fight" },
    { key = "cup", what = "Weekly cup", opens = "Hall of Fame", per = "week",
      amount = Cup.BP_CUP, note = ("%d BP a fight, %d for the cup, and a %s"):format(Cup.BP_FIGHT, Cup.BP_CUP, Cup.PRIZE) },
    { key = "challenger", what = "Champion's challenger", opens = "Red", per = "day",
      amount = Challenger.BP, note = ("%d BP, +1 per %d defenses, up to %d"):format(Challenger.BP, Challenger.BP_EVERY, Challenger.BP_MAX) },
    { key = "finale", what = "Cap and Laser's summit", opens = "Red + both last battles", per = "week",
      amount = Finale.BP_WEEK, note = ("%d the first time"):format(Finale.BP_FIRST) },
  }
  local once = 0
  for _, mark in ipairs(Prizes.MARKS) do once = once + (Prizes.LIST[mark].bp or 0) end
  local rowsBP = 0
  for _, key in ipairs(Prizes.ROW_ORDER) do
    for _, mark in ipairs(Prizes.rowMarks(key)) do rowsBP = rowsBP + (Prizes.ROWS[key][mark].bp or 0) end
  end
  rows[#rows + 1] = { key = "prizes", what = "COMPLETION's prizes (Elm)", opens = "each row's 25-100%, the total's 100%",
    per = "once", amount = once + rowsBP,
    note = ("%d BP the total's 100%%, %d BP the rows (Decor, Facility, Pokedex), plus items"):format(once, rowsBP) }
  rows[#rows + 1] = { key = "tower", what = "Battle Tower / Factory run", opens = "Olivine", per = "run", amount = 20,
    from = "ROM", note = "7 fights, 1-5 BP each from streak 0, up to 8 a fight; uncapped" }
  rows[#rows + 1] = { key = "hall", what = "Battle Hall / Arcade run", opens = "Kanto annex", per = "run", amount = "1-8",
    from = "ROM", note = "per fight by rank or streak; uncapped" }
  return rows
end

function Economy.bpSinks()
  return {
    { what = "BP marts (Polished's six lists)", amount = "16-64", from = "ROM",
      note = "held items, Rare Candy 16, Ability Cap 32, PP Max 64; Choice items 48" },
  }
end

function Economy.moneySinks()
  local House, Services, Tutor = mod("House"), mod("HouseServices"), mod("EggTutor")
  local People, Market = mod("GoldenrodPeople"), mod("UndergroundMarket")
  local rows = { { what = "The house", amount = House.PRICE, per = "once", opens = "Cherrygrove" } }
  local upgrades = 0
  for _, key in ipairs(Services.ORDER) do
    local u = Services.UPGRADES[key]
    upgrades = upgrades + u.price
    rows[#rows + 1] = { what = "Upgrade: " .. u.label, amount = u.price, per = "once",
      opens = (u.red and "Red") or (u.hof and "Hall of Fame") or (u.badges .. " badges") }
  end
  for _, tier in ipairs(Services.TM_TIERS or {}) do
    rows[#rows + 1] = { what = ("TM counter, power <= %s"):format(tier.upTo == math.huge and "any" or tier.upTo),
      amount = tier.price, per = "a TM", opens = tier.badges .. " badges" }
  end
  rows[#rows + 1] = { what = "Egg move tutor", amount = Tutor.PRICE, per = "a move", opens = "Route 34" }
  rows[#rows + 1] = { what = "Goldenrod tea / effort edit", amount = People.TEA_PRICE, per = "each", opens = "Goldenrod" }
  for _, row in ipairs(Market.POOL) do
    if row[2] then rows[#rows + 1] = { what = "Underground market: " .. row[1], amount = row[2], per = "each", opens = "Radio Tower" } end
  end
  rows[#rows + 1] = { what = "Day Care fees (both Day Cares)", amount = "100 + 100/level", per = "each", from = "ROM", opens = "Route 34 / house" }
  return rows, upgrades + House.PRICE
end

function Economy.moneySources()
  return {
    { what = "Trainers, leaders' daily rematches, wanderer, visitors, heist executive", amount = "class money",
      from = "ROM", note = "the class's base pay x the last Pokemon's level; the cart only adds fights" },
    { what = "Missions' Nugget, lot finds, heist prizes (sold)", amount = "items", from = "ROM", note = "shop's half price" },
  }
end

-- The story's trainer money, from the cache when POKEPORT_POLISHED_CACHE
-- is set: every trainer beaten once, the engine's Prize.reward (the
-- class's base x the last Pokemon's level), summed by that level, a proxy
-- for how far into the story.  nil without a cache.
Economy.BANDS = { 20, 30, 50, 100 }
function Economy.trainerMoney(cache)
  cache = cache or os.getenv("POKEPORT_POLISHED_CACHE")
  if not cache then return nil end
  local ok, t = pcall(dofile, cache .. "/data/generated/trainers.lua")
  if not ok or type(t) ~= "table" or type(t.classes) ~= "table" then return nil end
  local sums = {}
  for i = 1, #Economy.BANDS do sums[i] = 0 end
  for _, c in pairs(t.classes) do
    for _, tr in ipairs(c.trainers or {}) do
      local party = tr.party or {}
      local level = party[#party] and party[#party].level or 0
      if level <= 100 then
        for i, top in ipairs(Economy.BANDS) do
          if level <= top then sums[i] = sums[i] + (c.baseMoney or 0) * level end
        end
      end
    end
  end
  return sums
end

-- ------------------------------------------------------------ the sums

-- The day's BP at a point: `open` = { key = true } of the capped sources
-- open there.  A week is 7 days plus the weekly ones.
function Economy.perDay(rows, open)
  local day, week = 0, 0
  for _, r in ipairs(rows) do
    if open[r.key] and type(r.amount) == "number" then
      local v = r.amount * (r.share or 1)
      if r.per == "day" then day = day + v
      elseif r.per == "3 days" then day = day + v / 3
      elseif r.per == "week" then week = week + v end
    end
  end
  return day, day * 7 + week
end

Economy.POINTS = {
  { name = "Four badges", open = { missions = true, wanderer = true } },
  { name = "Hall of Fame", open = { missions = true, wanderer = true, heist = true, visitors = true, cup = true } },
  { name = "After Red", open = { missions = true, wanderer = true, heist = true, visitors = true, cup = true,
    challenger = true, finale = true } },
}

-- ------------------------------------------------------------ the print

local function money(n) return type(n) == "number" and ("%d"):format(n) or tostring(n) end

-- Phase 30: what a row costs with CASUAL on (Options.price: half, rounded
-- down to 100; the house is given).  The ROM's rows are not touched.
function Economy.casual(r)
  if r.from == "ROM" or type(r.amount) ~= "number" then return r.amount end
  if r.what == "The house" then return 0 end
  local Options = mod("Options")
  local save = {}
  Options.set(save, "casual", true)
  return Options.price(save, r.amount)
end

function Economy.markdown()
  local out = {}
  local function p(s) out[#out + 1] = s or "" end
  local bp = Economy.bpSources()
  p("### BP sources") p()
  p("| Source | Opens | BP | How often | From | Note |") p("|---|---|---|---|---|---|")
  for _, r in ipairs(bp) do
    p(("| %s | %s | %s | %s | %s | %s |"):format(r.what, r.opens, money(r.amount), r.per, r.from or "cart", r.note or ""))
  end
  p() p("### BP sinks") p()
  p("| Sink | BP | From | Note |") p("|---|---|---|---|")
  for _, r in ipairs(Economy.bpSinks()) do p(("| %s | %s | %s | %s |"):format(r.what, r.amount, r.from, r.note)) end
  local sinks, house = Economy.moneySinks()
  p() p("### Money sinks (¥)") p()
  p("| Sink | Opens | ¥ | CASUAL ¥ | Per | From |") p("|---|---|---|---|---|---|")
  local casualAll = 0
  for _, r in ipairs(sinks) do
    local c = Economy.casual(r)
    if r.what == "The house" or r.what:find("^Upgrade: ") then casualAll = casualAll + c end
    p(("| %s | %s | %s | %s | %s | %s |"):format(r.what, r.opens, money(r.amount), money(c), r.per, r.from or "cart"))
  end
  p() p(("The house with every upgrade: ¥%d (with CASUAL ¥%d, the trainer given with the house)."):format(house,
    casualAll - Economy.casual({ what = "Upgrade", amount = mod("HouseServices").UPGRADES.trainer.price })))
  p() p("With CASUAL every trainer pays double (Options.payFactor, before the Amulet Coin's own doubling); BP is not touched.")
  p() p("### Money sources") p()
  p("| Source | ¥ | From | Note |") p("|---|---|---|---|")
  for _, r in ipairs(Economy.moneySources()) do p(("| %s | %s | %s | %s |"):format(r.what, r.amount, r.from, r.note)) end
  local bands = Economy.trainerMoney()
  if bands then
    p() p("Every trainer beaten once (the cache's trainers, the engine's reward):") p()
    p("| Last Pokemon's level up to | ¥ in all |") p("|---|---|")
    for i, top in ipairs(Economy.BANDS) do p(("| %d | %d |"):format(top, bands[i])) end
  end
  p() p("### Capped BP a day and a week (facilities apart)") p()
  p("| Point | BP a day | BP a week |") p("|---|---|---|")
  for _, point in ipairs(Economy.POINTS) do
    local d, w = Economy.perDay(bp, point.open)
    p(("| %s | %.1f | %.0f |"):format(point.name, d, w))
  end
  return table.concat(out, "\n")
end

if arg and arg[0] and arg[0]:find("economy%.lua$") then
  if arg and arg[1] == "--check" then
    local ok = pcall(function() Economy.bpSources() Economy.moneySinks() end)
    os.exit(ok and 0 or 1)
  end
  print(Economy.markdown())
end

return Economy
