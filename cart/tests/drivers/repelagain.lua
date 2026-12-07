-- Another Repel when one wears off (cart/runtime/RepelAgain.lua), in the
-- running game.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/repelagain.lua
--
-- 1. A Super Repel used from the bag's seam (World:useRepel) is remembered;
--    with one step left the next step wears it off: the ROM's line, then
--    "Use another Super Repel?" with YES/NO.  YES: a Super Repel's steps and
--    one fewer in the bag.
-- 2. No Super Repel left, Repels in the bag: the question names a Repel.
--    NO: nothing used.
-- 3. No repel of any kind: the line alone, no question.
--
-- Stand-ins: the player is put on Route 29 with World:warpToMapId, the bag
-- and the step counter are written.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

return function(game)
  L.open("repelagain")
  L.U.wait(5)
  local world = game.world
  L.check(world, "a world is up")
  world.clockHour = 12
  local save = game.save

  world:warpToMapId("ROUTE_29", 50, 8, "left")
  L.U.wait(30)

  -- One step with the counter at 1; answers the question with `answer`
  -- and returns the texts seen and whether YES/NO came up.
  local function wearOff(name, answer)
    save.repelSteps = 1
    local texts, asked = {}, false
    local dir = "left"
    if not W.step(game, dir, true) then dir = "right"; W.step(game, dir, true) end
    for _ = 1, 600 do
      local w = game.world
      local t = w.lastText
      if t and texts[#texts] ~= t then texts[#texts + 1] = t end
      if w.choicebox and not asked then
        asked = true
        L.U.wait(20)
        L.U.shot(game, L.out .. "/repelagain-" .. name .. "-ask.png")
        if not answer then L.U.tap(game, "down"); L.U.wait(6) end
        L.U.tap(game, "a")
      elseif not w.choicebox and w.textbox then
        L.U.wait(20)
        if asked and answer and not texts.usedShot and (w.lastText or ""):find("used", 1, true) then
          texts.usedShot = true
          L.U.shot(game, L.out .. "/repelagain-" .. name .. "-used.png")
        end
        L.U.tap(game, "a")
      elseif not w.textbox and not w.choicebox and #texts > 0 then
        L.U.wait(10)
        if not (w.textbox or w.choicebox) then break end
      end
      L.U.wait(2)
    end
    for i, t in ipairs(texts) do L.say("%s: text %d: %s", name, i, (tostring(t):gsub("\n", " / "))) end
    return texts, asked
  end

  -- 1. The kind last used, YES.
  save.inventory.SUPER_REPEL, save.inventory.REPEL, save.inventory.MAX_REPEL = 3, 5, nil
  save.repelSteps = 0
  L.check(world:useRepel("SUPER_REPEL") == "repel_used", "a Super Repel used from the bag's seam")
  L.check(save.cartLastRepel == "SUPER_REPEL", "the kind is remembered")
  local texts, asked = wearOff("yes", true)
  L.check(asked, "YES/NO came up")
  local q = table.concat(texts, " | ")
  L.check(q:find("wore off", 1, true) ~= nil, "the ROM's wore-off line")
  L.check(q:find("Use another", 1, true) and q:find("Super Repel", 1, true), "the question names the Super Repel")
  L.check(save.repelSteps == 200, "a Super Repel's steps after YES (%s)", tostring(save.repelSteps))
  L.check(save.inventory.SUPER_REPEL == 1, "one fewer in the bag (%s)", tostring(save.inventory.SUPER_REPEL))

  -- 2. None of that kind: a Repel offered, NO.
  save.inventory.SUPER_REPEL = nil
  texts, asked = wearOff("fallback-no", false)
  q = table.concat(texts, " | ")
  L.check(asked and q:find("another / Repel?", 1, true) ~= nil or (q:find("Repel?", 1, true) ~= nil),
    "the question names a Repel")
  L.check(save.repelSteps == 0, "NO: no steps (%s)", tostring(save.repelSteps))
  L.check(save.inventory.REPEL == 5, "NO: the bag kept (%s)", tostring(save.inventory.REPEL))

  -- 3. No repel at all.
  save.inventory.REPEL = nil
  texts, asked = wearOff("none", true)
  L.check(not asked, "no repel in the bag: no question")
  L.check(#texts >= 1, "the wore-off line alone")

  L.pass("another Repel when one wears off")
end
