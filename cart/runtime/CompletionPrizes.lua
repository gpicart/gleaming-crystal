-- COMPLETION's prizes (docs/dev/phase29-plan.md,
-- docs/dev/category-prizes-plan.md).
--
-- Not Polished's: the cart's.  Two kinds, each once in a save:
--
-- The categories.  Each of COMPLETION's eight rows (Completion.rows) pays
-- its own prizes as it fills, themed to the row.  The long rows (Pokedex,
-- Trainers, Items, Decor) pay at 25, 50, 75 and 100%; the short ones
-- (Badges, Records, Facility, Story) at 50 and 100%.  Prof. Elm phones and
-- the prize arrives with the call: the cart's own special call (CALL_ID,
-- Elm's contact, the cart's script), queued on a map load when a prize is
-- owed and the engine's one slot is empty, so a ROM call or one of
-- Announce.lua's is never replaced.  One call hands over everything owed.
-- Talked to in his lab with category prizes owed, he hands them over there
-- too (and the call, if queued, is taken off the slot).
--
-- The total.  At 100% of the page's total, 50 BP, a Gold Bottle Cap and a
-- ★ on the trainer card's first page, from Elm in his lab after his own
-- lines.  The 25, 50 and 75% prizes of the total (phase 29) are gone: the
-- categories pay for that progress now.  A save that took them keeps them;
-- one that had not does not get them.
--
-- The Gold Bottle Caps a save earned before the Gold Bottle Cap existed
-- (GoldCap.owed) are handed over in the lab too, with a line of their own,
-- before any prize.
--
-- The denominators change with EXTRAS (Completion.rows); the prizes are the
-- same, as are the marks.  A row with nothing to count (all = 0) pays
-- nothing.  Nothing given here is a row of COMPLETION.  The AGENDA's week
-- part says "Elm: a prize" while one waits.  An old save is owed every
-- category mark it already passed, paid in the first call.
--
-- save.gleamingPrizes = { [100] = true, rows = { dex = { [25] = true },
--   ... } }: the prizes given (the total's 25/50/75 keys stay on old saves:
--   GoldCap.earned reads 75).
--
-- Mechanisms: a wrap of World.interactBody for Elm's object in ELMS_LAB
-- (his ROM script scall'd, then the cart's op), a row in the engine's
-- Phone.SPECIAL_CALLS and a script in data.gen2Scripts (as Announce.lua),
-- `map.entered`, the bag, the star on the trainer card's licence
-- (ui/TrainerCardScreen.lua).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.CompletionPrizes"):gsub("CompletionPrizes$", "")

local Prizes = {}

Prizes.KEY = "gleamingPrizes"
Prizes.OP = "cart_completion_prize"
Prizes.SCRIPT = "cart:elmPrize"
Prizes.MAP = "ELMS_LAB"
Prizes.SPRITE = "SPRITE_ELM"
-- The total's prize: only 100% since the category prizes.
Prizes.MARKS = { 100 }
Prizes.LIST = {
  [100] = { bp = 50, star = true, items = { { "GOLD_BOTTLE_CAP", 1 } } },
}

-- The categories: the rows in the page's order, their marks, their prizes.
Prizes.CALL_ID = 201
Prizes.CALL_NAME = "SPECIALCALL_GLEAMING_PRIZE"
Prizes.CALL_SCRIPT = "cart:elmPrizeCall"
Prizes.CALL_OP = "cart_completion_call"
-- Prof. Elm's contact (Polished's PHONE_ELM), in the phone from the start.
Prizes.ELM = 4
Prizes.ROW_ORDER = { "dex", "badges", "trainers", "items", "decor", "records", "facility", "story" }
Prizes.LONG = { 25, 50, 75, 100 }
Prizes.SHORT = { 50, 100 }
Prizes.SHORT_ROWS = { badges = true, records = true, facility = true, story = true }
Prizes.ROWS = {
  dex = {
    [25] = { items = { { "FIRE_STONE", 1 }, { "WATER_STONE", 1 }, { "THUNDERSTONE", 1 }, { "LEAF_STONE", 1 } } },
    [50] = { items = { { "SUN_STONE", 1 }, { "MOON_STONE", 1 }, { "DUSK_STONE", 1 }, { "LUCKY_EGG", 1 } } },
    [75] = { items = { { "MASTER_BALL", 1 } } },
    -- 100%: nothing is left to catch, so no Master Balls; the post-game
    -- team and facilities instead (gpicart, 2026-11-18).
    [100] = { bp = 100, items = { { "GOLD_BOTTLE_CAP", 3 }, { "ABILITYPATCH", 3 } } },
  },
  trainers = {
    [25] = { items = { { "PP_UP", 3 } } },
    [50] = { items = { { "PP_UP", 5 } } },
    [75] = { items = { { "PP_MAX", 1 }, { "PP_UP", 3 } } },
    [100] = { items = { { "PP_MAX", 3 } } },
  },
  items = {
    [25] = { items = { { "NUGGET", 2 } } },
    [50] = { items = { { "BIG_NUGGET", 1 } } },
    [75] = { items = { { "BIG_NUGGET", 2 } } },
    [100] = { items = { { "BIG_NUGGET", 5 } } },
  },
  decor = { [25] = { bp = 10 }, [50] = { bp = 20 }, [75] = { bp = 30 }, [100] = { bp = 50 } },
  -- The badges: no vitamins, which the marts and the Underground sell long
  -- before; at 100% (the Orange four too with EXTRAS) a Master Ball
  -- (gpicart, 2026-12-03).
  badges = {
    [50] = { items = { { "ABILITY_CAP", 1 }, { "EXP_CANDY_L", 3 } } },
    [100] = { items = { { "MASTER_BALL", 1 }, { "ABILITYPATCH", 1 }, { "GOLD_BOTTLE_CAP", 1 } } },
  },
  records = {
    [50] = { items = { { "BOTTLE_CAP", 3 } } },
    [100] = { items = { { "GOLD_BOTTLE_CAP", 1 }, { "BOTTLE_CAP", 3 } } },
  },
  facility = { [50] = { bp = 20 }, [100] = { bp = 50, items = { { "GOLD_BOTTLE_CAP", 1 } } } },
  -- 100%: after Red (and the finale), Rare Candies have nothing left to
  -- level; Gold Bottle Caps instead (gpicart, 2026-12-03).
  story = { [50] = { items = { { "RARE_CANDY", 5 } } }, [100] = { items = { { "GOLD_BOTTLE_CAP", 2 } } } },
}

-- One line per row and mark ("%d" is the mark), in Elm's voice.
Prizes.ROW_TEXT = {
  dex = "Your Pokédex is\n%d%% complete!",
  badges = "You have %d%% of\nthe badges!",
  trainers = "You beat %d%% of\nthe trainers!",
  items = "You found %d%% of\nthe items!",
  decor = "You own %d%% of\nthe decorations!",
  records = "You hold %d%% of\nthe records!",
  facility = "You beat %d%% of\nthe facilities!",
  story = "You've seen %d%%\nof the story!",
}

Prizes.TEXT = {
  ask = "Oh, {PLAYER}!\nMay I see your\vtrainer card?",
  mark = "Your card says %d\npercent! Superb!\fThis is for all\nyour hard work.",
  star = "Everything done!\fI've put a star\non your card. You\vearned it!",
  item = "{PLAYER} received\n%s!",
  items = "{PLAYER} received\n%d %s!",
  bp = "{PLAYER} got\n%d BP!",
  full = "Your bag is full.\nI sent it to your\vPC.",
  agenda = "A prize waits",
  -- The category prizes: Elm's call, and in person in his lab.
  call = "{PLAYER}? It's\nProf.Elm!\fI've been looking\nat your trainer\vcard's COMPLETION.",
  lab = "Oh, {PLAYER}!\nMay I see your\vtrainer card's\vCOMPLETION?",
  rowGift = "This is for all\nthat hard work!",
  callEnd = "Keep it up,\n{PLAYER}!",
  callNone = "Oh, never mind.\nTalk to you soon!",
  -- The gold caps owed to a save from before the Gold Bottle Cap existed.
  owed = "Oh, {PLAYER}!\fThe cup and my\nprizes give GOLD\vCAPS now. These\nare for what you\vwon before!",
}

local function goldCap() return require(ROOT .. "GoldCap") end

-- Something for Elm to hand over in his lab: the total's prize, gold caps
-- owed, or category prizes (`rows`, Completion.rows; optional).
function Prizes.pending(save, total, rows)
  return Prizes.waiting(save, total) ~= nil or goldCap().owed(save) > 0
    or (rows ~= nil and #Prizes.rowsOwed(save, rows) > 0)
end

-- ------------------------------------------------------------ categories

function Prizes.rowMarks(key)
  return Prizes.SHORT_ROWS[key] and Prizes.SHORT or Prizes.LONG
end

function Prizes.rowGiven(save, key, mark)
  local r = type(save) == "table" and save[Prizes.KEY]
  local rows = type(r) == "table" and r.rows
  local row = type(rows) == "table" and rows[key]
  return type(row) == "table" and row[mark] == true or false
end

local function markRow(save, key, mark)
  local r = Prizes.record(save)
  if type(r.rows) ~= "table" then r.rows = {} end
  if type(r.rows[key]) ~= "table" then r.rows[key] = {} end
  r.rows[key][mark] = true
end

-- The category prizes owed, given the page's rows: { { key, mark }... }
-- in the page's order, the lower marks first.  A row with nothing to
-- count pays nothing.  Prizes.state.rowsOff (the drivers written before the
-- categories, tools/driver_seed.lua) answers none.
function Prizes.rowsOwed(save, rows)
  local out = {}
  if Prizes.state.rowsOff or type(rows) ~= "table" then return out end
  for _, row in ipairs(rows) do
    if Prizes.ROWS[row.key] and (row.all or 0) > 0 then
      for _, mark in ipairs(Prizes.rowMarks(row.key)) do
        if (row.pct or 0) >= mark and not Prizes.rowGiven(save, row.key, mark) then
          out[#out + 1] = { key = row.key, mark = mark }
        end
      end
    end
  end
  return out
end

local function handOut(save, prize, env)
  local say = env.say
  local plural = env.plural or function(name) return name end
  for _, row in ipairs(prize.items or {}) do
    local name, inBag = env.giveItem(row[1], row[2])
    if row[2] > 1 then say(Prizes.TEXT.items:format(row[2], plural(name, row[2])))
    else say(Prizes.TEXT.item:format(name)) end
    if inBag == false then say(Prizes.TEXT.full) end
  end
  if prize.bp then
    save.cartBattlePoints = math.min(65535, (tonumber(save.cartBattlePoints) or 0) + prize.bp)
    say(Prizes.TEXT.bp:format(prize.bp))
  end
end

-- One category prize: marked given, its line, the items and BP.
function Prizes.giveRow(save, key, mark, env)
  local prize = Prizes.ROWS[key] and Prizes.ROWS[key][mark]
  if not prize or Prizes.rowGiven(save, key, mark) then return nil end
  markRow(save, key, mark)
  env.say(Prizes.ROW_TEXT[key]:format(mark))
  env.say(Prizes.TEXT.rowGift)
  handOut(save, prize, env)
  return mark
end

-- Everything owed, in one go.  Answers the list given.
function Prizes.giveRows(save, rows, env)
  local given = {}
  for _, o in ipairs(Prizes.rowsOwed(save, rows)) do
    if Prizes.giveRow(save, o.key, o.mark, env) then given[#given + 1] = o end
  end
  return given
end

-- Into the engine's slot when a category prize is owed and the slot is
-- empty.  Answers true when queued.
function Prizes.ring(save, phone, owed)
  if (owed or 0) <= 0 or phone.hasSpecialCall(save) then return false end
  phone.queueSpecialCall(save, Prizes.CALL_ID)
  return true
end

function Prizes.install(Phone)
  Phone.SPECIAL_CALLS[Prizes.CALL_ID] = {
    name = Prizes.CALL_NAME, condition = "outside", contact = Prizes.ELM, scriptKey = Prizes.CALL_SCRIPT,
  }
  Phone.SPECIALCALL[Prizes.CALL_NAME] = Prizes.CALL_ID
end

-- The gold caps owed (GoldCap.owed), with their line.  Answers how many.
function Prizes.giveOwed(save, env)
  local n = goldCap().owed(save)
  if n <= 0 then return 0 end
  goldCap().paid(save)
  env.say(Prizes.TEXT.owed)
  local name, inBag = env.giveItem(goldCap().ID, n)
  if n > 1 then env.say(Prizes.TEXT.items:format(n, name)) else env.say(Prizes.TEXT.item:format(name)) end
  if inBag == false then env.say(Prizes.TEXT.full) end
  return n
end

function Prizes.record(save)
  if type(save) ~= "table" then return {} end
  if type(save[Prizes.KEY]) ~= "table" then save[Prizes.KEY] = {} end
  return save[Prizes.KEY]
end

function Prizes.given(save, mark)
  local r = type(save) == "table" and save[Prizes.KEY]
  return type(r) == "table" and r[mark] == true or false
end

-- The lowest mark reached and not given yet, or nil.
function Prizes.waiting(save, total)
  for _, mark in ipairs(Prizes.MARKS) do
    if (total or 0) >= mark and not Prizes.given(save, mark) then return mark end
  end
  return nil
end

-- One prize: marks it given and hands it out.  `env`: say(text),
-- giveItem(id, count) -> name, sendItem(id, count) -> false when the bag
-- had no room (it went to the PC), sfx(name).  Answers the mark.
function Prizes.give(save, mark, env)
  local prize = Prizes.LIST[mark]
  if not prize or Prizes.given(save, mark) then return nil end
  Prizes.record(save)[mark] = true
  env.say(Prizes.TEXT.mark:format(mark))
  handOut(save, prize, env)
  if prize.star then env.say(Prizes.TEXT.star) end
  return mark
end

-- COMPLETION's rows of a running game (Completion.rows), or nil.
function Prizes.rows(game)
  local Completion = require(ROOT .. "Completion")
  local ok, env = pcall(Completion.env, game, ROOT)
  if not ok then return nil end
  local okR, rows = pcall(Completion.rows, env)
  return okR and rows or nil
end

-- The COMPLETION total of a running game.
function Prizes.total(game)
  local rows = Prizes.rows(game)
  return rows and require(ROOT .. "Completion").total(rows) or 0
end

function Prizes.agendaRows(game)
  local save = game and game.save
  if not save then return {} end
  return Prizes.pending(save, Prizes.total(game), Prizes.rows(game)) and { { icon = "prize", title = "Prof. Elm", detail = Prizes.TEXT.agenda, map = Prizes.MAP } }
    or {}
end

-- Is `npc` Prof. Elm in his lab?
function Prizes.isElm(world, npc)
  return world and world.map and world.map.id == Prizes.MAP and npc and npc.def
    and npc.def.sprite == Prizes.SPRITE and npc.def.scriptKey ~= nil or false
end

function Prizes.apply(mod, link, Log)
  local World = require("src.world.gen2.World")
  local Phone = require("src.core.gen2.Phone")
  local game = mod.game
  local d = game and game.data
  local Items = require(ROOT .. "Items")
  local Visitors = require(ROOT .. "HouseVisitors")
  local People = require(ROOT .. "GoldenrodPeople")
  local plural = require(ROOT .. "ApricornBox").plural
  local penv = People.env(mod)
  Prizes.install(Phone)
  if d and d.gen2Scripts then
    d.gen2Scripts[Prizes.CALL_SCRIPT] = { { op = Prizes.CALL_OP }, { op = "end" } }
  end

  -- Elm, with a prize waiting: his own script, then the prize.
  local interactBody = Patch.original(World, "interactBody")
  Patch.wrap(World, "interactBody", function(self, ...)
    if not self:busy() and self.player and not self.player.moving and self.vm and self.map
        and self.map.id == Prizes.MAP and d and d.gen2Scripts then
      local npc = self:npcAt(self:facingObjectCell())
      if Prizes.isElm(self, npc)
          and Prizes.pending(self.game and self.game.save, Prizes.total(self.game), Prizes.rows(self.game)) then
        d.gen2Scripts[Prizes.SCRIPT] = {
          { op = "scall", script = npc.def.scriptKey },
          { op = "opentext" }, { op = Prizes.OP }, { op = "closetext" }, { op = "end" },
        }
        self.talkNpc = npc
        self.vm.lastTalked = (npc.def.index or 0) + 1
        if self.freezeNpc then self:freezeNpc(npc) end
        return self.vm:start(Prizes.SCRIPT)
      end
    end
    return interactBody(self, ...)
  end)

  local function giveEnv(g, vm)
    return {
      say = function(text) vm:showRaw((text:gsub("{PLAYER}", Visitors.playerName(g.save)))) end,
      plural = plural,
      giveItem = function(item, count)
        local Bag = require("src.inventory.Bag")
        local id = Items.engineId(item)
        local def = g.data and g.data.items and g.data.items[id]
        local name = (def and def.name) or item
        local inBag = Bag.add(g.save, id, count, g.data) and true or false
        if not inBag then Bag.pcAdd(g.save, id, count, g.data) end
        if penv.sfx then penv.sfx("Sfx_Item") end
        return name, inBag
      end,
    }
  end

  if link and link.OWN then
    link.OWN[Prizes.OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save) then return nil end
      local rows = Prizes.rows(g)
      local mark = Prizes.waiting(g.save, Prizes.total(g))
      local owed = goldCap().owed(g.save)
      local owedRows = Prizes.rowsOwed(g.save, rows)
      if not mark and owed <= 0 and #owedRows == 0 then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      run("faceplayer", {})
      local env = giveEnv(g, vm)
      Prizes.state.owed = Prizes.giveOwed(g.save, env)
      Prizes.state.rowsGiven = nil
      if #owedRows > 0 then
        env.say(Prizes.TEXT.lab)
        Prizes.state.rowsGiven = Prizes.giveRows(g.save, rows, env)
        -- Given here: Elm's call, if queued, has nothing left to give.
        if Phone.specialCallVar(g.save) == Prizes.CALL_ID then Phone.clearSpecialCall(g.save) end
      end
      if not mark then
        Prizes.state.last = nil
        return nil
      end
      env.say(Prizes.TEXT.ask)
      Prizes.state.last = Prizes.give(g.save, mark, env)
      return nil
    end

    -- Elm's call: everything owed.
    link.OWN[Prizes.CALL_OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save) then return nil end
      Phone.clearSpecialCall(g.save)
      local env = giveEnv(g, vm)
      local rows = Prizes.rows(g)
      env.say(Prizes.TEXT.call)
      local given = Prizes.giveRows(g.save, rows, env)
      Prizes.state.called = given
      env.say(#given > 0 and Prizes.TEXT.callEnd or Prizes.TEXT.callNone)
      return nil
    end
  end

  -- On a map load: the row back in the engine's table (Phone.useExtracted
  -- clears it on every World:load), then the call if a prize is owed.
  mod.events:on("map.entered", function()
    pcall(function()
      Prizes.install(Phone)
      local g = mod.game
      if not (g and g.save and g.world) or Prizes.state.rowsOff then return end
      if Prizes.ring(g.save, Phone, #Prizes.rowsOwed(g.save, Prizes.rows(g))) then
        Prizes.state.queued = true
      end
    end)
  end)

  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function()
    return { you = Prizes.agendaRows(mod.game) }
  end
  if Log then
    Log.say("completion prizes: Elm's call (special call %d) for %d rows, the total at %s",
      Prizes.CALL_ID, #Prizes.ROW_ORDER, table.concat(Prizes.MARKS, "/"))
  end
  return true
end

Prizes.state = {}

return Prizes
