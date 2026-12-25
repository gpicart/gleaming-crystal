-- The AGENDA's Week page (docs/dev/pokegear-agenda-plan.md, "The
-- week"): what the game fixes to a weekday, read from Polished 3.3.0's
-- scripts at the v3.3.0 tag, each behind its own "can the player use it"
-- check so the page spoils nothing not found yet.
--
--   AgendaWeek.day(weekday, ctx)  that weekday's lines, { icon, title,
--                                 place, period, map, note }, in the
--                                 table's order (`note` stands for the
--                                 place and the period: the Dojo's names)
--   AgendaWeek.dots(ctx)          how many lines each weekday has
--
-- Weekdays are the engine's: 0 Sunday to 6 Saturday.  `ctx` answers the
-- checks: event(id) (AgendaWeek.EVENTS), key(item) (a key item
-- held), visited(map), hof (the Hall of Fame entered), cupOpen,
-- contacts = { { name, map, place, weekday, period } } (the numbers in the
-- book with a day of their own, PhoneBook's ENGINE_<WHO>_<DAY>_<PERIOD>
-- flags), dojo(weekday) -> { names } and place(map) -> a landmark's name.
--
-- The days of every entry with a `map` are checked against that map's
-- scripts by tests/polished_cart_agenda_test.lua (with a Polished cache):
-- the weekdays the script's readvar VAR_WEEKDAY branches send one way must
-- be the entry's, so the table cannot drift from the game.
--
-- Pure Lua.
local AgendaWeek = {}

local SUN, MON, TUE, WED, THU, FRI, SAT = 0, 1, 2, 3, 4, 5, 6
AgendaWeek.NAMES = { [0] = "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
AgendaWeek.SHORT = { [0] = "Su", "Mo", "Tu", "We", "Th", "Fr", "Sa" }
-- The strip's order: Monday first.
AgendaWeek.ORDER = { MON, TUE, WED, THU, FRI, SAT, SUN }
AgendaWeek.PERIOD = { morn = "morning", day = "day", nite = "night" }
-- A day shows at most this many dots on the strip.
AgendaWeek.MAX_DOTS = 4

-- The events the checks read, by their ids in Polished 3.3.0's
-- constants/event_flags.asm (the engine's Events take ids).
AgendaWeek.EVENTS = {
  EVENT_GOT_HM03_SURF = 18, EVENT_MET_FRIEDA_OF_FRIDAY = 101, EVENT_MET_TUSCANY_OF_TUESDAY = 103,
  EVENT_MET_ARTHUR_OF_THURSDAY = 105, EVENT_MET_SUNNY_OF_SUNDAY = 107, EVENT_MET_WESLEY_OF_WEDNESDAY = 109,
  EVENT_MET_SANTOS_OF_SATURDAY = 111, EVENT_MET_MONICA_OF_MONDAY = 113, EVENT_BEAT_RIVAL_IN_MT_MOON = 673,
  EVENT_GOT_RIVALS_EGG = 733, EVENT_BEAT_ELITE_FOUR_AGAIN = 2180,
}

local function event(name)
  local id = AgendaWeek.EVENTS[name]
  return function(ctx) return ctx.event and ctx.event(id) or false end
end
local function visited(map) return function(ctx) return ctx.visited and ctx.visited(map) or false end end
local function always() return true end

-- One entry a thing.  `days` the weekdays; `period` when only then; `map`
-- where (and what the scripts test checks); `where` a shorter place name
-- where the landmark's does not fit beside the title; `shown(ctx)`.
AgendaWeek.ENTRIES = {
  { id = "contest", icon = "contest", title = "Bug Contest", map = "NATIONAL_PARK", where = "Nat. Park", days = { TUE, THU, SAT },
    shown = always, test = "ROUTE_36_NATIONAL_PARK_GATE" },
  -- The seven siblings, each once met (their event).
  { id = "monica", icon = "sibling", title = "Monica", map = "ROUTE_40", days = { MON },
    shown = event("EVENT_MET_MONICA_OF_MONDAY") },
  { id = "tuscany", icon = "sibling", title = "Tuscany", map = "ROUTE_29", days = { TUE },
    shown = event("EVENT_MET_TUSCANY_OF_TUESDAY") },
  { id = "wesley", icon = "sibling", title = "Wesley", map = "LAKE_OF_RAGE", days = { WED },
    shown = event("EVENT_MET_WESLEY_OF_WEDNESDAY") },
  { id = "arthur", icon = "sibling", title = "Arthur", map = "ROUTE_36", days = { THU },
    shown = event("EVENT_MET_ARTHUR_OF_THURSDAY") },
  { id = "frieda", icon = "sibling", title = "Frieda", map = "ROUTE_32", days = { FRI },
    shown = event("EVENT_MET_FRIEDA_OF_FRIDAY") },
  { id = "santos", icon = "sibling", title = "Santos", map = "BLACKTHORN_CITY", days = { SAT },
    shown = event("EVENT_MET_SANTOS_OF_SATURDAY") },
  { id = "sunny", icon = "sibling", title = "Sunny", map = "ROUTE_37", days = { SUN },
    shown = event("EVENT_MET_SUNNY_OF_SUNDAY") },
  -- Lapras, once Surf is the player's.
  { id = "lapras", icon = "wave", title = "Lapras", map = "UNION_CAVE_B2F", days = { FRI },
    shown = event("EVENT_GOT_HM03_SURF") },
  -- The Clefairy's dance, once Kanto is open.
  { id = "clefairy", icon = "moon", title = "Clefairy", map = "MOUNT_MOON_SQUARE", days = { MON }, period = "nite",
    shown = function(ctx) return ctx.hof == true end },
  -- The Underground's sellers and barbers, once its warehouse door was seen.
  { id = "bargain", icon = "market", title = "Sale", map = "GOLDENROD_UNDERGROUND", where = "Underground",
    days = { MON }, period = "morn",
    shown = visited("GOLDENROD_UNDERGROUND") },
  { id = "herbs", icon = "market", title = "Herbs", map = "GOLDENROD_UNDERGROUND", where = "Underground",
    days = { SAT, SUN }, shown = visited("GOLDENROD_UNDERGROUND") },
  { id = "barber1", icon = "scissors", title = "Barber", map = "GOLDENROD_UNDERGROUND", where = "Underground",
    days = { TUE, THU, SAT }, shown = visited("GOLDENROD_UNDERGROUND") },
  { id = "barber2", icon = "scissors", title = "Barber", map = "GOLDENROD_UNDERGROUND", where = "Underground",
    days = { SUN, WED, FRI }, shown = visited("GOLDENROD_UNDERGROUND") },
  -- The Dept. Store's Sunday event (5F), once Goldenrod was entered.
  { id = "deptstore", icon = "present", title = "Dept. Store", map = "GOLDENROD_DEPT_STORE_5F", where = "Goldenrod",
    days = { SUN },
    shown = visited("GOLDENROD_CITY") },
  -- The rival and Lyra at the Indigo Plateau, after the scripts' own events.
  { id = "rivalPlateau", icon = "swords", title = "Rival", map = "INDIGO_PLATEAU_POKECENTER_1F",
    days = { MON, WED, FRI },
    shown = event("EVENT_BEAT_RIVAL_IN_MT_MOON") },
  { id = "lyraPlateau", icon = "swords", title = "Lyra", map = "INDIGO_PLATEAU_POKECENTER_1F", days = { TUE, THU, SAT },
    shown = event("EVENT_BEAT_ELITE_FOUR_AGAIN") },
  -- The rival in the Dragon's Den: every day until his egg is given, then
  -- on these three.
  { id = "rivalDen", icon = "swords", title = "Rival", map = "DRAGONS_DEN_B1F", days = { TUE, THU, SAT },
    shown = function(ctx) return event("EVENT_BEAT_RIVAL_IN_MT_MOON")(ctx) and event("EVENT_GOT_RIVALS_EGG")(ctx) end },
  -- The ships, with the S.S. Ticket.
  { id = "shipOlivine", icon = "ship", title = "Ship", map = "OLIVINE_PORT", days = { MON, FRI },
    shown = function(ctx) return ctx.key and ctx.key("S_S_TICKET") or false end },
  { id = "shipVermilion", icon = "ship", title = "Ship", map = "VERMILION_PORT", days = { WED, SUN },
    shown = function(ctx) return ctx.key and ctx.key("S_S_TICKET") or false end },
}

-- The weekly cup's last day (Cup.lua: its weeks are the day counter's
-- sevens, which end on the engine's weekday 6).
AgendaWeek.CUP_LAST_DAY = SAT
AgendaWeek.CUP_MAP = "INDIGO_PLATEAU_POKECENTER_1F"
AgendaWeek.DOJO_MAP = "FIGHTING_DOJO"

local function has(list, v)
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

local function place(ctx, map)
  local name = ctx.place and ctx.place(map)
  if name and name ~= map then return name end
  return nil
end

-- That weekday's lines.
function AgendaWeek.day(weekday, ctx)
  ctx = ctx or {}
  local out = {}
  local function add(icon, title, map, period, where, note)
    out[#out + 1] = { icon = icon, title = title, map = map, period = period, place = where or place(ctx, map),
      note = note }
  end
  for _, e in ipairs(AgendaWeek.ENTRIES) do
    if has(e.days, weekday) and e.shown(ctx) then add(e.icon, e.title, e.map, e.period, e.where) end
  end
  for _, c in ipairs(ctx.contacts or {}) do
    if c.weekday == weekday then add("phone", c.name, c.map, c.period, c.place) end
  end
  local dojo = ctx.dojo and ctx.dojo(weekday)
  if type(dojo) == "table" and #dojo > 0 then
    add("dojo", "Dojo", AgendaWeek.DOJO_MAP, nil, nil, table.concat(dojo, ", "))
  end
  if ctx.cupOpen and weekday == AgendaWeek.CUP_LAST_DAY then
    add("cup", "Weekly Cup", AgendaWeek.CUP_MAP, nil, nil, "Last day")
  end
  return out
end

-- The strip's dots: dots[weekday] = lines, capped at MAX_DOTS.
function AgendaWeek.dots(ctx)
  local out = {}
  for w = 0, 6 do out[w] = math.min(#AgendaWeek.day(w, ctx), AgendaWeek.MAX_DOTS) end
  return out
end

-- "today", "tomorrow", "in 3 days" from `today` to `weekday` (the week ahead).
function AgendaWeek.when(today, weekday)
  local n = (weekday - today) % 7
  if n == 0 then return "Today" end
  if n == 1 then return "Tomorrow" end
  return ("In %d days"):format(n)
end

-- A line's second half: "Route 40 - night", or its note.
function AgendaWeek.detail(line)
  if line.note then return line.note end
  local parts = {}
  if line.place then parts[#parts + 1] = line.place end
  if line.period then parts[#parts + 1] = AgendaWeek.PERIOD[line.period] or line.period end
  return table.concat(parts, " - ")
end

-- The position of `weekday` in the strip (1..7) and back.
function AgendaWeek.slot(weekday)
  for i, w in ipairs(AgendaWeek.ORDER) do if w == weekday then return i end end
  return 1
end

return AgendaWeek
