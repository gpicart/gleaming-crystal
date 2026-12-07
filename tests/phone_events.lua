-- The phone's tables as Crystal's events.lua carries them, for unit tests
-- that run the engine's Phone module without a dataset.  gen1recomp v0.4.7
-- fills Phone.CONTACTS and Phone.SPECIAL_CALLS only from events.lua
-- (Phone.useExtracted); v0.4.2 had them hand-ported.  Mom, the bike shop,
-- Bill and Elm by number, and the eight ROM special calls.
local function row(id, contact, number)
  return { id = id, contact = contact, trainerClass = 0, number = number,
    calleeTime = 0, callerTime = 0, callee = "callee" .. id, caller = "caller" .. id }
end
local events = {
  phone = {
    [0] = row(0, "PHONE_00", 0), row(1, "PHONE_MOM", 1), row(2, "PHONE_BIKESHOP", 2),
    row(3, "PHONE_BILL", 3), row(4, "PHONE_ELM", 4),
  },
  phoneNames = { [0] = "----------", "MOM:", "BIKE SHOP:", "BILL:", "PROF.ELM:" },
  phoneScripts = {},
  permanentNumbers = { 1, 4 },
  specialCalls = {},
}
for id = 1, 8 do
  events.specialCalls[id] = { id = id, call = "SPECIALCALL_" .. id, when = "outside",
    contact = 4, script = "special" .. id }
end
require("src.core.gen2.Phone").useExtracted(events)
return events
