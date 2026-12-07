-- Olivine Gym's two trainers battle (playtest, 2026-11-23).
--
-- In Polished they only talk: Gentleman Preston and Lass Connie, beaten
-- before in the Lighthouse, wait in Jasmine's gym as `trainer 0, 0` (class
-- 0, a "talking trainer").  They spot the player, play an encounter tune,
-- walk up, cheer them on and step aside.  gpicart wanted a fight there, and
-- the tune with no battle after it sounded like a battle that never came.
--
-- The cart gives each a party of their own in their class (GENTLEMAN, LASS:
-- a new member, so the Lighthouse's battles are unchanged) and rewrites
-- their two structs in OLIVINE_GYM: the class and member, a seen line that
-- leads into a battle, a line when beaten, and a line when talked to again
-- (Polished's own after-Jasmine line once she is beaten).  Their flags stay
-- Polished's (EVENT_SPOKE_TO_*), so a trainer already spoken to in a save
-- stays beaten.  With a real class, Islands.lua's class-0 path no longer
-- applies to them, and the encounter tune is their class's own, the same
-- as any trainer who spots the player.
local OlivineGymTrainers = {}

OlivineGymTrainers.MAP = "OLIVINE_GYM"
OlivineGymTrainers.BEAT_JASMINE = 744 -- EVENT_BEAT_JASMINE, counted from 0
OlivineGymTrainers.PREFIX = "cart:olivinegym:"

-- Steel types, a step below Jasmine's team (Skarmory, Magneton, Forretress,
-- Scizor, Steelix at 33 to 37).  No moves: the level-up moves, as most of
-- Polished's gym trainers.
OlivineGymTrainers.TRAINERS = {
  {
    key = "preston", class = "GENTLEMAN", sprite = "SPRITE_GENTLEMAN", name = "PRESTON",
    party = { { level = 30, species = "MAGNEMITE" }, { level = 31, species = "SKARMORY" } },
    seen = "We meet again!\fThank you for\nhelping Jasmine,\vbut battle is a\vseparate matter."
      .. "\fShow me how much\nyou've grown!",
    win = "Splendid! You're\nready for her.",
    after = "Jasmine's mons\nare hard as\vsteel. Fire and\vGround hit hard.",
  },
  {
    key = "connie", class = "LASS", sprite = "SPRITE_LASS", name = "CONNIE",
    party = { { level = 30, species = "PINECO" }, { level = 31, species = "MAGNEMITE" },
      { level = 32, species = "FORRETRESS" } },
    seen = "Giggle… I know\nhow capable you\vare from the\vLighthouse.\fBut can you get\npast me?",
    win = "You really are\nsomething!",
    after = "Now show that to\nJasmine! Good\vluck!",
  },
}

local function key(t, what) return OlivineGymTrainers.PREFIX .. t.key .. ":" .. what end
OlivineGymTrainers.key = key

-- The parties into the cache's trainer table, before Trainers.apply reads
-- it: one new member per class, found again on a second call.  Returns how
-- many went in; the members are kept in OlivineGymTrainers.state.members.
OlivineGymTrainers.state = {}
function OlivineGymTrainers.prepare(trainers)
  local members = {}
  OlivineGymTrainers.state.members = members
  if type(trainers) ~= "table" or type(trainers.classes) ~= "table" then return 0 end
  local n = 0
  for _, t in ipairs(OlivineGymTrainers.TRAINERS) do
    local class = trainers.classes[t.class]
    if type(class) == "table" and class.index then
      class.trainers = class.trainers or {}
      local tag = "olivinegym:" .. t.key
      local member
      for m, existing in pairs(class.trainers) do
        if type(existing) == "table" and existing.cartOlivine == tag then member = m end
      end
      if not member then
        member = 0
        for m in pairs(class.trainers) do if type(m) == "number" and m > member then member = m end end
        member = member + 1
        local party = {}
        for j, row in ipairs(t.party) do party[j] = { level = row.level, species = row.species } end
        class.trainers[member] = { id = t.class .. "_" .. member, index = member, name = t.name,
          party = party, cartOlivine = tag }
      end
      members[t.key] = { class = class.index, member = member }
      n = n + 1
    end
  end
  return n
end

-- The gym's two class-0 structs, rewritten.  `maps`, `scripts` and `text`
-- are the routed tables (Trainers.normalize has run: the struct carries
-- member, event and scriptKey).  Returns how many were rewritten.
function OlivineGymTrainers.install(maps, scripts, text)
  local def = maps and maps[OlivineGymTrainers.MAP]
  local members = OlivineGymTrainers.state.members or {}
  if type(def) ~= "table" then return 0 end
  local n = 0
  for _, t in ipairs(OlivineGymTrainers.TRAINERS) do
    local m = members[t.key]
    for _, obj in ipairs(def.objects or {}) do
      local tr = obj.trainer
      if m and tr and obj.sprite == t.sprite and tonumber(tr.class) == 0 then
        local original = tr.scriptKey
        tr.class, tr.member, tr.id = m.class, m.member, m.member
        tr.seenText, tr.winText, tr.lossText = key(t, "seen"), key(t, "win"), nil
        -- Talked to again: nothing straight after the battle; Polished's
        -- own script (its after-Jasmine line) once she is beaten; else the
        -- cart's line.
        local after = key(t, "afterscript")
        local body = { { op = "endifjustbattled" },
          { op = "checkevent", event = OlivineGymTrainers.BEAT_JASMINE } }
        if original and scripts and scripts[original] then
          body[#body + 1] = { op = "iftrue", script = original }
        end
        body[#body + 1] = { op = "jumptextfaceplayer", text = key(t, "after") }
        if scripts then scripts[after] = body end
        tr.scriptKey = after
        if text then
          for _, what in ipairs({ "seen", "win", "after" }) do text[key(t, what)] = t[what] .. "{DONE}" end
        end
        n = n + 1
      end
    end
  end
  return n
end

function OlivineGymTrainers.apply(mod, Log)
  local game = mod.game
  local d = game and game.data
  local n = 0
  if d then n = OlivineGymTrainers.install(d.gen2Maps, d.gen2Scripts, d.gen2Text) end
  if Log then Log.say("olivine gym: %d trainers battle", n) end
  return n
end

return OlivineGymTrainers
