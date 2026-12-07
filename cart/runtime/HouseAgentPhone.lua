-- The estate agent's number and calls (docs/dev/house-advisor-plan.md,
-- PR 2; gpicart 2026-12-07: "when you buy the house she gives you her
-- number, and calls when there are new upgrades, naming them briefly; for
-- more, go and see her").
--
-- Not Polished's: the cart's.
--
--   * the number: on buying the house (or getting it with CASUAL) the agent
--     gives hers, with the register jingle, as Cap and Laser do.  A save
--     that already owns the house gets it on its next load, without the box;
--   * the row: a contact past Polished's and the rivals' (62), "Nora" over
--     "Estate Agent", the agent's map sprite in her purple.  It cannot be
--     deleted (as Mom's and Elm's);
--   * she calls when an upgrade's milestone is reached after the number is
--     in the book and the upgrade can be bought then: five badges (GARDEN,
--     GARDENER), six (CATALOGUE), seven (CANDY, with the catalogue owned),
--     the Hall of Fame (TRAINER, not with CASUAL's free trainer).  One call
--     names all that opened together.  An upgrade whose milestone is
--     reached while it cannot be bought (BOUTIQUE and CANDY before the
--     catalogue, the pen's levels) is told silently: a purchase that opens
--     it gets the agent's own line at the desk (HouseServices.confirm).
--     When the number is registered, every upgrade already qualified for
--     counts as told.  A call whose upgrades were all bought before it rings
--     is dropped;
--   * calling her: she names what is open to buy, or says nothing is new;
--   * as Lyra's and the rivals' calls: a row of the cart's in the engine's
--     special calls (204), a queue of the cart's, rung on a map load outside
--     with the slot empty;
--   * all of it follows EXTRAS: with EXTRAS Off nothing is registered or
--     queued (milestones reached then are told once EXTRAS is on again).
--
-- save.gleamingAgentPhone = { registered = true, told = { key = true },
--   waiting = { { keys = { key... } }... } }.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseAgentPhone"):gsub("HouseAgentPhone$", "")

local AgentPhone = {}

AgentPhone.KEY = "gleamingAgentPhone"
AgentPhone.CONTACT = 62
AgentPhone.CALL_ID = 204
AgentPhone.OP = "cart_agentphone"
AgentPhone.SCRIPT_OUT = "cart:agentphone:out"
AgentPhone.SCRIPT_IN = "cart:agentphone:in"
AgentPhone.NAME = "Nora"
AgentPhone.TITLE = "Estate Agent"
-- The engine's ANYTIME (MORN | DAY | NITE).
AgentPhone.ANYTIME = 7
-- Her map sprite in the phone: the agent's (House.AGENT), PAL_OW_PURPLE.
AgentPhone.SPRITE = { name = "SPRITE_LADY", palette = 4 }

AgentPhone.state = {}

local function Services() return require(ROOT .. "HouseServices") end
local function House() return require(ROOT .. "House") end
local function lines(text) return require(ROOT .. "HouseAdvisor").lines(text) end

-- Her words (the plan's, 18 glyphs a line).
AgentPhone.SOURCE = {
  number = "Take my number / too! I'll call / when there's / something new for / your house.",
  registered = "{PLAYER} got / Nora's number!",
  opens = "That opens up / something new. / Ask me again!",
  callHello = "Hello, {PLAYER}! / Nora here, your / estate agent. // New for your / house:",
  callBye = "My colleague at / the desk can tell / you all about it. / See you soon!",
  outHello = "Nora speaking! // Ready for your / house:",
  outBye = "Come by the / DEPT.STORE!",
  outNothing = "Nora speaking! / Nothing new for / your house yet. / I'll call you!",
}
AgentPhone.TEXT = {}
for k, v in pairs(AgentPhone.SOURCE) do AgentPhone.TEXT[k] = lines(v) end

-- The upgrades' names, one a line, "and" before the last: a text box's.
function AgentPhone.names(keys)
  local S = Services()
  local out = {}
  for i, key in ipairs(keys) do
    local label = S.UPGRADES[key] and S.UPGRADES[key].label or key
    if i == #keys and i > 1 then label = "and " .. label end
    out[#out + 1] = label
  end
  return lines(table.concat(out, " / "))
end

-- The call she makes about `keys`, and the one the player makes with
-- `open` (the upgrades open to buy now).
function AgentPhone.callText(keys)
  local T = AgentPhone.TEXT
  return T.callHello .. "\f" .. AgentPhone.names(keys) .. "\f" .. T.callBye
end
function AgentPhone.answerText(open)
  local T = AgentPhone.TEXT
  if #open == 0 then return T.outNothing end
  return T.outHello .. "\f" .. AgentPhone.names(open) .. "\f" .. T.outBye
end

-- ------------------------------------------------------------ the record

function AgentPhone.record(save)
  if type(save) ~= "table" then return { told = {}, waiting = {} } end
  local rec = save[AgentPhone.KEY]
  if type(rec) ~= "table" then
    rec = {}
    save[AgentPhone.KEY] = rec
  end
  if type(rec.told) ~= "table" then rec.told = {} end
  if type(rec.waiting) ~= "table" then rec.waiting = {} end
  return rec
end

-- Whether `key` can be bought by `save` now (milestone aside).
local function open(save, key)
  local S = Services()
  local u = S.UPGRADES[key]
  if not u or S.has(save, key) then return false end
  if u.needs and not S.has(save, u.needs) then return false end
  return true
end
AgentPhone.open = open

-- The number into the book: every upgrade already qualified for counts as
-- told.  Answers true when it was not there before.  `phone`: the engine's
-- Phone.
function AgentPhone.register(save, progress, phone)
  local rec = AgentPhone.record(save)
  local S = Services()
  for _, key in ipairs(S.ORDER) do
    if S.qualifies(key, progress) then rec.told[key] = true end
  end
  rec.registered = true
  if phone.hasContact(save, AgentPhone.CONTACT) then return false end
  local ok = phone.addContact(save, AgentPhone.CONTACT)
  return ok and true or false
end

-- The queue brought up to date: the upgrades whose milestone is newly
-- reached are told, and those open to buy make one call; a waiting call
-- loses what was bought since, and goes when nothing is left.  Answers
-- the queue.
function AgentPhone.update(save, progress)
  local rec = AgentPhone.record(save)
  local kept = {}
  for _, call in ipairs(rec.waiting) do
    local keys = {}
    for _, key in ipairs(type(call) == "table" and call.keys or {}) do
      if open(save, key) then keys[#keys + 1] = key end
    end
    if #keys > 0 then kept[#kept + 1] = { keys = keys } end
  end
  rec.waiting = kept
  if not rec.registered then return rec.waiting end
  local S = Services()
  local new = {}
  for _, key in ipairs(S.ORDER) do
    if not rec.told[key] and S.qualifies(key, progress) then
      rec.told[key] = true
      if open(save, key) then new[#new + 1] = key end
    end
  end
  if #new > 0 then rec.waiting[#rec.waiting + 1] = { keys = new } end
  return rec.waiting
end

-- Into the engine's slot when it is empty: answers the call queued or nil.
-- A call of hers still in the slot with nothing waiting is taken out.
function AgentPhone.ring(save, phone)
  local rec = AgentPhone.record(save)
  local queued = phone.specialCallVar and phone.specialCallVar(save) or 0
  if queued == AgentPhone.CALL_ID then
    if rec.waiting[1] then return nil end
    phone.clearSpecialCall(save)
  end
  local head = rec.waiting[1]
  if not head or phone.hasSpecialCall(save) then return nil end
  phone.queueSpecialCall(save, AgentPhone.CALL_ID)
  return head
end

-- The call itself: the first waiting, taken.  Answers its keys or nil.
function AgentPhone.take(save)
  local rec = AgentPhone.record(save)
  local call = table.remove(rec.waiting, 1)
  return call and call.keys or nil
end

-- What a purchase of `key` opens (HouseServices.confirm's line): the
-- upgrades that need it, qualified for at `progress` and not bought.
function AgentPhone.opensMore(save, key, progress)
  local S = Services()
  for _, other in ipairs(S.ORDER) do
    local u = S.UPGRADES[other]
    if u.needs == key and S.qualifies(other, progress) and not S.has(save, other) then return true end
  end
  return false
end

-- ------------------------------------------------------------ the wiring

-- The row, in Phone.CONTACTS' shape: a non-trainer contact with its own
-- name (Phone.contactName reads `name`, and the title by `number`).
function AgentPhone.row()
  return {
    index = AgentPhone.CONTACT, number = AgentPhone.CONTACT, name = AgentPhone.NAME,
    calleeTime = AgentPhone.ANYTIME, callerTime = 0,
    calleeKey = AgentPhone.SCRIPT_OUT, cartAgent = true,
  }
end

function AgentPhone.addRow(Phone)
  if type(Phone.CONTACTS) ~= "table" then return false end
  local old = Phone.CONTACTS[AgentPhone.CONTACT]
  local row = AgentPhone.row()
  if type(old) == "table" and old.cartAgent then row.map = old.map end
  Phone.CONTACTS[AgentPhone.CONTACT] = row
  if type(Phone.NON_TRAINER_TITLES) == "table" then Phone.NON_TRAINER_TITLES[AgentPhone.CONTACT] = AgentPhone.TITLE end
  return true
end

-- The row's facts for the list and the SELECT page (ui/Pokegear.lua).
function AgentPhone.info(_game, _contact, base)
  base = base or {}
  base.name, base.className = AgentPhone.NAME, AgentPhone.TITLE
  base.sprite = AgentPhone.SPRITE
  base.marks = {}
  return base
end

function AgentPhone.install(Phone)
  Phone.SPECIAL_CALLS[AgentPhone.CALL_ID] = { name = "SPECIALCALL_GLEAMING_AGENT", condition = "outside",
    contact = AgentPhone.CONTACT, scriptKey = AgentPhone.SCRIPT_IN }
  Phone.SPECIALCALL = Phone.SPECIALCALL or {}
  Phone.SPECIALCALL.SPECIALCALL_GLEAMING_AGENT = AgentPhone.CALL_ID
end

local function extrasOn(save) return require(ROOT .. "Options").extrasOn(save) end

-- On a map load: the number of a save that owns the house, the queue,
-- the ring.  Answers the call queued, or nil.
function AgentPhone.check(game, Phone)
  local save = game and game.save
  if type(save) ~= "table" then return nil end
  AgentPhone.install(Phone)
  if not extrasOn(save) then return nil end
  local progress = Services().progress(save)
  local rec = AgentPhone.record(save)
  if House().owned(save) and not rec.registered then AgentPhone.register(save, progress, Phone) end
  AgentPhone.update(save, progress)
  return AgentPhone.ring(save, Phone)
end

-- The number given at the desk (House.scene, after the sale): her line,
-- the jingle, the "got" line.  `env`: save, show(text), jingle(),
-- playerName().  Answers true when it was new.
function AgentPhone.give(env)
  local Phone = AgentPhone.state.phone
  local save = env.save
  if not (Phone and save and extrasOn(save)) then return false end
  if not AgentPhone.register(save, Services().progress(save), Phone) then return false end
  env.show(AgentPhone.TEXT.number)
  if env.jingle then env.jingle() end
  local name = env.playerName and env.playerName() or ""
  env.show((AgentPhone.TEXT.registered:gsub("{PLAYER}", function() return name end)))
  return true
end

function AgentPhone.apply(mod, link, Log, opts)
  local ok, Phone = Patch.require("src.core.gen2.Phone")
  if not ok then return false end
  AgentPhone.state.phone = Phone
  for i, name in ipairs((opts and opts.sfxOrder) or {}) do
    if name == "Sfx_RegisterPhoneNumber" then AgentPhone.state.sfx = i - 1 end
  end
  local PhoneNames = require(ROOT .. "PhoneNames")
  if not AgentPhone.state.reslotWrapped then
    AgentPhone.state.reslotWrapped = true
    local reslot = PhoneNames.reslot
    PhoneNames.reslot = function(P, data)
      AgentPhone.addRow(P)
      local n = reslot(P, data)
      AgentPhone.addRow(P)
      PhoneNames.unlimit(P)
      return n
    end
  end
  AgentPhone.addRow(Phone)
  PhoneNames.unlimit(Phone)
  local canDelete = Patch.original(Phone, "canDelete")
  Patch.wrap(Phone, "canDelete", function(id, ...)
    if tonumber(id) == AgentPhone.CONTACT then return false end
    return canDelete(id, ...)
  end)
  local game = mod.game
  local data = game and game.data
  if data and data.gen2Scripts then
    data.gen2Scripts[AgentPhone.SCRIPT_OUT] = { { op = AgentPhone.OP }, { op = "end" } }
    data.gen2Scripts[AgentPhone.SCRIPT_IN] = { { op = AgentPhone.OP, incoming = true }, { op = "end" } }
  end
  AgentPhone.install(Phone)
  mod.events:on("map.entered", function()
    local done, queued = pcall(AgentPhone.check, mod.game, Phone)
    if done and queued then AgentPhone.state.queued = queued end
  end)
  if link and link.OWN then
    link.OWN[AgentPhone.OP] = function(_, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save and cmd) then return nil end
      local text
      if cmd.incoming then
        local keys = AgentPhone.take(g.save)
        Phone.clearSpecialCall(g.save)
        if keys then
          AgentPhone.state.last = { kind = "call", keys = keys }
          text = AgentPhone.callText(keys)
        end
      end
      if not text then
        local openNow = Services().offers(g.save, Services().progress(g.save))
        AgentPhone.state.last = { kind = "answer", keys = openNow }
        text = AgentPhone.answerText(openNow)
      end
      local name = require(ROOT .. "HouseVisitors").playerName(g.save)
      vm:showRaw((text:gsub("{PLAYER}", function() return name end)))
      return nil
    end
  end
  if Log then
    Log.say("agent phone: Nora on contact %d, special call %d", AgentPhone.CONTACT, AgentPhone.CALL_ID)
  end
  return true
end

return AgentPhone
