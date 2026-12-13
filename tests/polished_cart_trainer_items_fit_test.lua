-- Every trainer's items fit its Pokemon (AI and difficulty plan, PR 4).
--
-- With POKEPORT_POLISHED_CACHE pointing at a cache, every trainer of the
-- game is built on DIFFICULTY Hard at 8 and at 16 badges through the
-- challenge step (Challenge.trainerParty: the sets, the items, the bosses'
-- tables) and then the bag pass (TrainerBag.apply), as a battle does; the
-- cart's own rivals (Cap, Laser) and the Orange Islands' gyms are read as
-- written.  It fails on any misfit Items.fits names: a Choice item or an
-- Assault Vest with a status move, Muscle Band or Wise Glasses without two
-- attacks of their side, an Eviolite on a species that no longer evolves,
-- a luck item (Focus Band, BrightPowder, King's Rock) or a Quick Claw past
-- two badges handed out by the cart; and an Oran Berry at level 30 or more
-- after the bag pass.  Polished's own rows keep their items (only the
-- structural misfits count for them: Choice, Assault Vest, Eviolite).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Items = require("cart.runtime.battle.challenge.Items")
local Challenge = require("cart.runtime.battle.challenge.Challenge")
local TrainerBag = require("cart.runtime.battle.TrainerBag")
local Scaling = require("cart.runtime.battle.Scaling")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if not cacheDir then
  print("  (no POKEPORT_POLISHED_CACHE: the trainers not walked)")
  print("polished_cart_trainer_items_fit_test: 0/0")
  os.exit(0)
end

local function load(name)
  return dofile(cacheDir .. "/data/generated/" .. name .. ".lua")
end
local pokemon, moves, trainers, chart = load("pokemon"), load("moves"), load("trainers"), load("type_chart")
-- The moves the cart adds (Draco Meteor, Liquidation...) are moves of the
-- game: cart/main.lua puts them in the cache's table before a battle.
require("cart.runtime.NewMoves").extend(moves)
local data = { pokemon = pokemon, moves = moves, type_chart = chart }
local function moveDef(id) return moves[id] end

-- Polished's names for the engine's (Items.RENAMES' inverse, the held ones).
local CART = { BERRY = "ORAN_BERRY", GOLD_BERRY = "SITRUS_BERRY", MIRACLEBERRY = "LUM_BERRY",
  MINT_BERRY = "CHESTO_BERRY", BLACKBELT_I = "BLACK_BELT", STICK = "LEEK" }
local ENGINE = {}
for engine, cart in pairs(CART) do ENGINE[cart] = engine end
local function itemId(id) return ENGINE[id] or id end

local function evolves(species)
  local def = pokemon[species]
  return def and type(def.evolutions) == "table" and #def.evolutions > 0 or false
end

local STRUCTURAL = { ["needs four attacks"] = true, ["does not evolve"] = true }
local misfits, examples = {}, {}
local function judge(label, mon, badges, cartItem)
  if not mon.item or mon.isEgg then return end
  local def = pokemon[mon.species]
  local _, facts = Items.role(mon, def, moveDef)
  local id = CART[mon.item] or mon.item
  local ok, why = Items.fits(id, facts, evolves(mon.species), badges)
  if not ok and (cartItem or STRUCTURAL[why]) then
    misfits[why] = (misfits[why] or 0) + 1
    if #examples < 12 then
      local ids = {}
      for _, m in ipairs(mon.moves or {}) do ids[#ids + 1] = type(m) == "table" and m.id or m end
      examples[#examples + 1] = ("%s %s %s@%s (%s): %s"):format(label, mon.species, mon.level or "?", id,
        table.concat(ids, ","), why)
    end
  end
  if mon.item == "BERRY" and (mon.level or 0) >= TrainerBag.SITRUS_LEVEL then
    misfits["Oran Berry at 30+"] = (misfits["Oran Berry at 30+"] or 0) + 1
  end
end

-- The party as the chain step sees it (tools/sets_report.lua's).
local function partyOf(tr, member)
  local party = {}
  for j, row in ipairs(tr.party) do
    local def = pokemon[row.species]
    local slot = (row.personality and row.personality.abilitySlot) or (((def and def.index or 0) + j + member) % 2 + 1)
    local mon = { species = row.species, level = row.level or 50, moves = {}, item = row.item and itemId(row.item),
      dvs = { abilitySlot = slot, nature = "HARDY" },
      statExp = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 } }
    for _, id in ipairs(row.moves or {}) do mon.moves[#mon.moves + 1] = { id = id } end
    if #mon.moves == 0 and def then
      -- The last four level moves, as Polished's rows without moves.
      local learned = {}
      for _, e in ipairs(def.levelMoves or {}) do
        if (e.level or 0) <= mon.level then learned[#learned + 1] = e.move end
      end
      for k = math.max(1, #learned - 3), #learned do mon.moves[#mon.moves + 1] = { id = learned[k] } end
    end
    party[#party + 1] = mon
  end
  return party
end

local teams = 0
local classIds = {}
for id in pairs(trainers.classes) do classIds[#classIds + 1] = id end
table.sort(classIds)
for _, badges in ipairs({ 8, 16 }) do
  for _, cid in ipairs(classIds) do
    local class = trainers.classes[cid]
    for member, tr in pairs(class.trainers or {}) do
      local prebuilt = false
      for _, row in ipairs(tr.party or {}) do if row.stats then prebuilt = true end end
      if not prebuilt and #(tr.party or {}) > 0 then
        local party = partyOf(tr, type(member) == "number" and member or 1)
        local before = {}
        for i, mon in ipairs(party) do before[i] = mon.item end
        local entry = { class = class, member = member, trainer = tr }
        local ok, err = pcall(Challenge.trainerParty, entry, party, { settings = { difficulty = "hard" },
          badges = badges, johtoBadges = math.min(badges, 8), data = data, itemId = itemId })
        check(ok, ("%s %s builds (%s)"):format(cid, tostring(member), tostring(err)))
        local core = { enemyParty = party, data = data, trainer = { classId = cid, items = {} } }
        TrainerBag.apply(core, { hard = true, boss = Scaling.isBoss(class), badges = badges })
        for i, mon in ipairs(party) do
          judge(("%s %s b%d"):format(cid, tostring(member), badges), mon, badges, mon.cartChallengeItem
            or mon.item ~= before[i])
        end
        teams = teams + 1
      end
    end
  end
end
check(teams > 1500, ("every trainer built twice (%d teams)"):format(teams))

-- The cart's own rivals and the Orange Islands, as written.
local function walkRows(label, rows, badges)
  for _, row in ipairs(rows or {}) do
    local mon = { species = row.species, level = row.level, item = row.item, moves = {} }
    for _, id in ipairs(row.moves or {}) do mon.moves[#mon.moves + 1] = { id = id } end
    if #mon.moves > 0 then judge(label, mon, badges, true) end
  end
end
for _, name in ipairs({ "Cap", "Laser" }) do
  local R = require("cart.runtime.rivals." .. name)
  for i, battle in ipairs(R.battles or {}) do walkRows(name .. " " .. i, battle.party, 16) end
end
local Gyms = require("cart.runtime.orange.Gyms")
for _, gym in ipairs(Gyms.gyms) do
  walkRows(gym.key .. " leader", gym.leader and gym.leader.party, 16)
  for j, tr in ipairs(gym.trainers or {}) do walkRows(gym.key .. " " .. j, tr.party, 16) end
end

for _, line in ipairs(examples) do print("  misfit: " .. line) end
local total = 0
for _, n in pairs(misfits) do total = total + n end
eq(total, 0, "no item misfits")

print(("polished_cart_trainer_items_fit_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
