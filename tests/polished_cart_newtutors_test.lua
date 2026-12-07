-- The five new move tutors (docs/dev/tutor-sprite-and-places-plan.md,
-- PR 3; cart/runtime/NewTutors.lua): their rows, the objects they add, and
-- the talk with a fake VM.  ROM-free.
--   luajit tests/polished_cart_newtutors_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart new tutors")
local check, eq = S.check, S.eq

local N = require("cart.runtime.NewTutors")
local T = require("cart.runtime.TutorSprite")
local New = require("cart.runtime.teachables.New")

-- ---------------------------------------------------------------- the rows

local tutorMoves = {}
for _, row in ipairs(New.TUTORS) do tutorMoves[row.move] = true end
eq(#N.ORDER, 5, "five tutors")
local seen = {}
for _, who in ipairs(N.ORDER) do
  local n = N.NPCS[who]
  check(n and tutorMoves[n.move], who .. ": teaches one of the cart's tutor moves")
  check(not seen[n.move], who .. ": no move twice")
  seen[n.move] = true
  check(type(N.TEXT[who]) == "string" and N.TEXT[who]:find("\n", 1, true), who .. ": a line of its own")
end
for move in pairs(tutorMoves) do check(seen[move], move .. ": has a world tutor") end

-- ---------------------------------------------------------------- install

local maps = {
  AZALEA_TOWN = { objects = { { x = 1, y = 1 } } }, CIANWOOD_CITY = {}, BLACKTHORN_CITY = { objects = {} },
  CINNABAR_ISLAND = { objects = {} },
}
local sprites = { [T.NAME] = { index = 99, palette = T.PALETTE, paletteId = T.PALETTE_ID } }
local scripts = {}
eq(N.install(maps, scripts, sprites), 5, "five objects added")
eq(N.install(maps, scripts, sprites), 0, "and not twice")
eq(#maps.AZALEA_TOWN.objects, 2, "after the map's own")
eq(#maps.BLACKTHORN_CITY.objects, 2, "Blackthorn has two")
local az = maps.AZALEA_TOWN.objects[2]
eq(az.index, 2, "the object's index")
eq(az.sprite, T.NAME, "the tutors' sprite")
eq(az.palette, T.PALETTE, "in purple")
eq(az.cartNewTutor, "signalBeam", "marked as a new tutor")
check(N.isTutor(az) and not N.isTutor(maps.AZALEA_TOWN.objects[1]), "isTutor")
local list = scripts[az.scriptKey]
check(list and list[3].op == N.OP and list[3].who == "signalBeam", "the one-command script")
-- Ours are not found by the ROM tutors' search (no `setval`): TutorSprite
-- leaves them as they are.
eq(T.taughtMove(scripts, az.scriptKey), nil, "TutorSprite does not count it as a ROM tutor")

-- ---------------------------------------------------------------- the talk

package.loaded["src.script.gen2.Specials"] = { shared = {
  showRawHeld = function(vm, text) vm.said[#vm.said + 1] = text end,
  block = function(_, fn) local r fn(function(v) r = v end) return r end,
} }
local function run(who, answer, learns)
  local vm = { said = {} }
  function vm:showRaw(text) self.said[#self.said + 1] = text end
  local taught
  local env = { teach = function(move, done) taught = move done(learns) end }
  local co = coroutine.create(function() return N.talk(vm, env, who) end)
  local ok, req = coroutine.resume(co)
  assert(ok, req)
  eq(req and req.kind, "yesorno", who .. ": a yes/no")
  local _, result = coroutine.resume(co, answer)
  return result, vm.said, taught
end
local r, said, taught = run("signalBeam", false, true)
eq(r, "no", "NO")
eq(taught, nil, "NO: no screen")
eq(said[#said], N.TEXT.bye, "NO: goodbye")
r, said, taught = run("dracoMeteor", true, true)
eq(r, "taught", "YES and a mon learns it")
eq(taught, "DRACO_METEOR", "the screen for his move")
eq(said[#said], N.TEXT.done, "his line after")
r, said = run("lavaPlume", true, false)
eq(r, "declined", "YES, then nobody learns it")
eq(said[#said], N.TEXT.bye, "goodbye")

S.finish()
