-- Lyra's, Cap's and Laser's tips (cart/runtime/Tips.lua,
-- docs/dev/rival-tips-plan.md, PR 1): the list, the order, found tips told
-- silently, the greetings in turn, the seeding, EXTRAS, the mark, the
-- lines' width.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Tips = require("cart.runtime.Tips")
local TipLines = require("cart.runtime.rivals.TipLines")
local Rivals = require("cart.runtime.Rivals")
local PhoneInfo = require("cart.runtime.ui.PhoneInfo")

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- An env from a table of facts: every fact a function, the missing ones no.
local function env(facts)
  facts = facts or {}
  local e = {}
  e.extras = function() return facts.extras ~= false end
  e.used = function(k) return (facts.used or {})[k] == true end
  e.badges = function() return facts.badges or 0 end
  e.badge = function(name) return (facts.badgeSet or {})[name] == true end
  e.visited = function(m) return (facts.visited or {})[m] == true end
  e.event = function(id) return (facts.events or {})[id] == true end
  e.upgrade = function(k) return (facts.upgrades or {})[k] == true end
  e.option = function(k) return (facts.options or {})[k] end
  e.card = function(id) return (facts.cards or {})[id] == true end
  e.chainBest = function() return facts.chainBest or 0 end
  e.orangeBadges = function() return facts.orangeBadges or 0 end
  for _, k in ipairs({ "gear", "pokedex", "gift", "mallet", "house", "boxed", "hof", "navBooster", "photo",
      "lastItem" }) do
    e[k] = function() return facts[k] == true end
  end
  return e
end

-- ------------------------------------------------------------ the list

do
  local who = { lyra = 0, cap = 0, laser = 0 }
  for _, t in ipairs(Tips.LIST) do
    ok(who[t.who] ~= nil, t.key .. ": a teller")
    who[t.who] = (who[t.who] or 0) + 1
    ok(type(t.opens) == "function" and type(t.found) == "function", t.key .. ": opens and found")
    ok(type(TipLines.TIPS[t.key]) == "string", t.key .. ": a line")
    -- Every fact a tip reads is in the env (no error on an empty one).
    ok(pcall(t.opens, env()) and pcall(t.found, env()), t.key .. ": reads the env's facts only")
  end
  eq(who.lyra, 15, "Lyra has 15 tips")
  eq(who.cap, 10, "Cap has 10")
  eq(who.laser, 5, "Laser has 5")
  local n = 0
  for k in pairs(TipLines.TIPS) do
    n = n + 1
    ok(Tips.BY_KEY[k] ~= nil, k .. ": a line with a tip")
  end
  eq(n, #Tips.LIST, "a line per tip")
end

-- ------------------------------------------------------------ the lines

do
  for _, row in ipairs(TipLines.all()) do
    local text = TipLines.format(row[2])
    local errs = Rivals.lineErrors(text)
    eq(#errs, 0, row[1] .. ": every line within 18 glyphs" .. (errs[1] and (" [" .. errs[1] .. "]") or ""))
    ok(not text:find("/", 1, true), row[1] .. ": no box mark left")
  end
  eq(TipLines.format("Messy bag? Press START in it. / Sort by name or quantity, or see it as a grid!"),
    "Messy bag? Press\nSTART in it.\fSort by name or\nquantity, or see\vit as a grid!", "the boxes and the lines")
  eq(TipLines.width("{PLAYER}!"), 8, "{PLAYER} counts seven")
  eq(TipLines.width("Pokémon"), 7, "é is one glyph")
end

-- ------------------------------------------------------------ pending

do
  local save = {}
  local facts = { badges = 0 }
  eq(Tips.pending(save, "cap", env(facts)), nil, "nothing open: nothing pending")
  -- Goldenrod first, then the first badge: Cap's tips in the order they open.
  facts.visited = { GOLDENROD_CITY = true }
  eq(Tips.pending(save, "cap", env(facts)).key, "tea", "Goldenrod opens the tea")
  facts.badges = 1
  eq(Tips.pending(save, "cap", env(facts)).key, "tea", "the badge's tips come after (decision 6)")
  local rec = Tips.record(save)
  ok(rec.opened.tea < rec.opened.stones and rec.opened.stones < rec.opened.effect, "opened in order")
  ok(rec.opened.effect < rec.opened.sort, "two at once: the table's order")
  -- Found before it is told: told then, silently.
  facts.used = { tea = true }
  eq(Tips.pending(save, "cap", env(facts)).key, "stones", "the tea used: next tip")
  ok(rec.told.tea, "a found tip is marked told")
  facts.used.tea = nil
  eq(Tips.pending(save, "cap", env(facts)).key, "stones", "and never comes back")
  -- EXTRAS Off: nothing; a tip opened then waits.
  facts.extras = false
  facts.badges = 2
  eq(Tips.pending(save, "laser", env(facts)), nil, "EXTRAS Off: nothing pending")
  facts.extras = true
  eq(Tips.pending(save, "laser", env(facts)).key, "rematch", "on again: Laser's waits")
end

-- ------------------------------------------------------------ tell

do
  local save = {}
  local e = env({ badges = 1 })
  local text, key = Tips.tell(save, "cap", "out", e)
  eq(key, "effect", "Cap tells his first tip")
  ok(text and text:find("^Cap here! Perfect\ntiming%.\f"), "the greeting's box first")
  ok(text and text:find("EFFECTIVENESS", 1, true), "then the tip")
  ok(Tips.record(save).told.effect, "told")
  local text2, key2 = Tips.tell(save, "cap", "out", e)
  eq(key2, "sort", "the next call: the next tip")
  ok(text2 and text2:find("^Oh, it's you!"), "the next greeting (decision 7)")
  eq(Tips.tell(save, "cap", "out", e), nil, "nothing left: nil")
  eq(Tips.greeting(save, "cap", "out"), "Cap! Listen, this one's good.", "the third greeting")
  eq(Tips.greeting(save, "cap", "out"), "Cap here! Perfect timing.", "then round again")
  eq(Tips.greeting(save, "cap", "in"), "Cap here! Got a minute, {PLAYER}?", "each way its own turn")
end

-- ------------------------------------------------------------ seeding

do
  local save = {}
  local facts = { badges = 2, options = { rematch = true, effectiveness = true }, used = { sort = true } }
  Tips.update(save, env(facts))
  local rec = Tips.record(save)
  ok(rec.seeded, "seeded once")
  ok(rec.told.rematch and rec.told.effect and rec.told.sort, "a save past them: told silently")
  ok(not rec.told.hard, "the rest wait")
  eq(Tips.pending(save, "laser", env(facts)).key, "hard", "Laser's next: DIFFICULTY")
end

-- ------------------------------------------------------------ first use

do
  local save = {}
  ok(Tips.use(save, "dexnav"), "a first use is marked")
  ok(not Tips.use(save, "dexnav"), "once")
  ok(Tips.used(save, "dexnav"), "and read back")
  ok(not Tips.used({}, "dexnav"), "a fresh save has none")
  ok(not Tips.use(nil, "dexnav"), "no save: nothing")
end

-- ------------------------------------------------------------ the mark

do
  local save = {}
  local e = env({ badges = 1 })
  local marks = Tips.addMark({ { kind = "rematch" } }, save, "laser", e)
  eq(#marks, 2, "a tip adds the mark after the swords")
  eq(marks[2].kind, "news", "the news mark")
  ok(marks[2].tip, "marked as a tip (not counted by the dock, decision 9)")
  local rows = PhoneInfo.markLines(marks)
  eq(rows[2].text, "Has a tip for you!", "the SELECT page's line")
  eq(PhoneInfo.markLines({ { kind = "news", text = "Swarm" } })[1].text, "Swarm now!", "Polished's news as before")
  eq(#Tips.addMark({}, save, "lyra", e), 0, "Lyra with nothing open: no mark")
end

-- ------------------------------------------------------------ Lyra's row

do
  local contacts = { [5] = { index = 5, calleeKey = "62:53a9" } }
  ok(Tips.lyraRow(contacts), "Lyra's row found")
  eq(contacts[5].calleeKey, Tips.LYRA_SCRIPT, "her callee is the cart's")
  eq(Tips.state.lyraCallee, "62:53a9", "Polished's is kept")
  Tips.lyraRow(contacts)
  eq(Tips.state.lyraCallee, "62:53a9", "twice: Polished's still kept")
  ok(not Tips.lyraRow({}), "no row: nothing")
end

-- ------------------------------------------------------------ the draw (PR 2)

do
  local book = { [5] = true, [60] = true }
  local P = { CONTACTS = { [5] = { index = 5 }, [60] = { index = 60, map = "ROUTE_29" }, [61] = { index = 61 } } }
  function P.hasContact(_, id) return book[id] == true end
  function P.onSameMap(contact, ctx) return contact.map ~= nil and contact.map == ctx.map end
  local save = {}
  local e = env({ badges = 1, gear = true })
  local out = Tips.addCallers({ 12 }, save, { map = "ROUTE_30" }, P, e)
  eq(table.concat(out, ","), "12,5,60", "Lyra and Cap join the draw with a tip; Laser not in the book")
  out = Tips.addCallers({ 12 }, save, { map = "ROUTE_29" }, P, e)
  eq(table.concat(out, ","), "12,5", "not from this very map")
  book[61] = true
  eq(table.concat(Tips.addCallers({}, save, {}, P, e), ","), "5,60,61", "Laser too once in the book")
  eq(#Tips.addCallers({}, save, {}, P, env({ badges = 1, gear = true, extras = false })), 0, "EXTRAS Off: none")
  for _, t in ipairs(Tips.LIST) do if t.who == "cap" then Tips.record(save).told[t.key] = true end end
  eq(table.concat(Tips.addCallers({}, save, {}, P, e), ","), "5,61", "Cap with nothing left: out of the draw")
  eq(table.concat(Tips.addCallers({ 5 }, save, {}, P, e), ","), "5,61", "never listed twice")
  local contacts = { [5] = { index = 5, calleeKey = "a", callerKey = "b" } }
  Tips.lyraRow(contacts)
  eq(contacts[5].callerKey, Tips.callerScript("lyra"), "Lyra's random call is the cart's script")
  eq(Tips.state.lyraCaller, "b", "Polished's caller kept")
end

-- ------------------------------------------------------------ Laser's calls (PR 2)

do
  local Announce = require("cart.runtime.Announce")
  local book = {}
  local P = { hasContact = function(_, id) return book[id] == true end }
  eq(Announce.caller({}, P, "wanderer"), Announce.ELM, "no numbers: Elm")
  book[5] = true
  eq(Announce.caller({}, P, "wanderer"), 5, "Lyra's number: Lyra")
  book[61] = true
  eq(Announce.caller({}, P, "wanderer"), 61, "Laser's number: the wanderer is his")
  eq(Announce.caller({}, P, "radio"), 61, "the heists his")
  eq(Announce.caller({}, P, "red"), 61, "Red's his")
  eq(Announce.caller({}, P, "house"), 5, "the house stays Lyra's")
  eq(Announce.caller({}, P, "gear"), 5, "the Pokegear's stays Lyra's")
  local save = { [Announce.KEY] = { told = {}, waiting = { "wanderer" }, caller = 61 } }
  local key, text = Announce.take(save)
  eq(key, "wanderer", "Laser's call taken")
  ok(text and text:find("^Laser%. There's a\ntrainer"), "in his words")
  eq(#Rivals.lineErrors(text), 0, "within the box")
end

print(("polished_cart_tips_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
