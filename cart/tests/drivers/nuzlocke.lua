-- Phase 19, PR 5: the Nuzlocke (scene 7 of docs/dev/phase19-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/nuzlocke.lua
--
-- 1. NUZLOCKE is a play style row (NEW GAME) and not a GLEAMING page row.
-- 2. Route 29: the first wild Pokemon counts; a ball at the second is
--    refused and kept.  Route 30: a Pokemon of a line already caught is a
--    dupe (its ball refused), the next one counts and is caught, and the
--    naming screen opens with no question.  A gift: the naming screen with
--    no question.
-- 3. A fainted party Pokemon is gone after the battle ("X is gone…") and in
--    the memorial.  A loss with a Pokemon in the boxes: the party released,
--    the boxed one comes.  A loss with none: the run ends, the party is
--    kept, the row reads Off.
--
-- Stand-ins, all logged: the row turned On (the play style screen is the
-- newgame driver's), the party, the boxes, the Pokedex's caught marks, the
-- wild battles started by the world (deterministic species), the gift run
-- as one script row.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "nuzlocke")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local function mv(id, pp) return { id = id, pp = pp or 30, maxPp = pp or 30 } end

return function(game)
  L.open("nuzlocke")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Options = runtimeModule("runtime.Options")
  local N = runtimeModule("runtime.Nuzlocke")
  L.check(Options and N, "the cart's Options and Nuzlocke are loaded")

  -- 1. The rows.
  local function has(rows, key)
    for _, row in ipairs(rows) do if row.key == key then return true end end
    return false
  end
  L.check(has(Options.rowsFor("start"), "nuzlocke"), "NUZLOCKE on the play style screen")
  L.check(not has(Options.rowsFor("page"), "nuzlocke"), "and not on the GLEAMING page")
  L.check(Options.get(save, "nuzlocke") == false, "Off by default")
  Options.set(save, "nuzlocke", true)
  save.gleamingNuzlocke = nil
  L.say("stand-in: NUZLOCKE turned On on the save")

  local function lead(species, level)
    local m = Mon.new(data, species, level)
    m.moves = { mv("SURF", 15), mv("TACKLE", 35) }
    m.item = nil
    return m
  end
  local strong = lead("FERALIGATR", 60)
  save.party = { strong }
  local inv = save.inventory
  save.inventory.POKE_BALL = 10
  save.inventory.MASTER_BALL = 5

  -- A wild battle: `ball` thrown once (its message kept), else won; or lost
  -- (`lose`: the lead at 1 HP each turn, the foe hits hard).
  local naming, asked = 0, false
  local function battle(species, level, opts)
    opts = opts or {}
    local wild = Mon.new(data, species, level, { wild = true })
    wild.moves = opts.lose and { mv("HYPER_BEAM", 5) } or { mv("SPLASH", 40) }
    wild.item = nil
    L.check(game.world:startBattle({ wild = wild }), "a wild %s (%s)", species, opts.label or "")
    local screen
    L.waitFor("the battle", function()
      local top = game.stack:top()
      if top and top.battle then screen = top return true end
    end, 600)
    local out = { verdict = screen.cartNuzlocke, lines = {} }
    local emit = screen.battle.emit
    screen.battle.emit = function(self, e, ...)
      if type(e) == "table" and e.kind == "message" and type(e.text) == "string" then out.lines[#out.lines + 1] = e.text end
      return emit(self, e, ...)
    end
    local thrown = false
    for _ = 1, 6000 do
      local top = game.stack:top()
      if top ~= screen then
        if top and top.onDone and tostring(top.screenId or ""):find("Nam") then
          naming = naming + 1
          top.onDone("NUZ")
        elseif top == nil or not screen.game then
          break
        else
          L.U.tap(game, "a")
        end
      elseif screen.phase == "menu" then
        if opts.ball and not thrown then
          thrown = true
          local before = inv[opts.ball] or 0
          screen:useItem(opts.ball)
          out.refusal = screen.message
          out.ballKept = (inv[opts.ball] or 0) == before
          L.U.wait(4)
        else
          if opts.lose then save.party[1].hp = 1 else screen.battle.enemy.hp = 1 end
          L.U.tap(game, "a"); L.U.wait(4)
          if screen.phase == "moves" then screen.moveIndex = opts.lose and 2 or 1 L.U.tap(game, "a") end
        end
      elseif screen.phase == "ask-nickname" then
        asked = true
        L.U.tap(game, "b")
      elseif screen.phase == "learn" or screen.phase == "ask-forget" or screen.phase == "choose-forget" then
        L.U.tap(game, "b")
      else
        L.U.tap(game, "a")
      end
      L.U.wait(2)
      if game.stack:top() == nil and screen.phase == "done" then break end
    end
    L.check(game.stack:top() ~= screen, "the battle ended (%s)", opts.label or species)
    P.settle(game)
    L.U.wait(30)
    out.text = table.concat(out.lines, " / ")
    return out
  end

  local function uncatch(...)
    for _, s in ipairs({ ... }) do save.pokedex.caught[s] = nil end
  end

  -- 2. Route 29.
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  P.settle(game)
  uncatch("SENTRET", "FURRET", "PIDGEY", "PIDGEOTTO", "PIDGEOT", "CATERPIE", "METAPOD", "BUTTERFREE")
  save.pokedex.caught.RATTATA = true
  L.say("stand-in: Sentret, Pidgey and Caterpie lines not caught; a Rattata caught")
  local b = battle("SENTRET", 3, { label = "the first on Route 29" })
  L.check(b.verdict == "counts", "the first counts (%s)", tostring(b.verdict))
  b = battle("PIDGEY", 3, { ball = "POKE_BALL", label = "the second on Route 29" })
  L.say("refused: %s", tostring(b.refusal))
  L.check(b.verdict == "taken", "the second: the map's is taken (%s)", tostring(b.verdict))
  L.check(tostring(b.refusal):find("Sentret", 1, true) or tostring(b.refusal):find("SENTRET", 1, true),
    "the refusal names the first (%s)", tostring(b.refusal))
  L.check(b.ballKept, "the ball is kept")

  game.world:warpToMapId("ROUTE_30", 7, 30, "down")
  P.settle(game)
  b = battle("RATTATA", 4, { ball = "POKE_BALL", label = "a dupe on Route 30" })
  L.check(b.verdict == "dupe" and b.ballKept, "Route 30: a Rattata is a dupe, its ball refused (%s)", tostring(b.refusal))
  local partyBefore = #save.party
  b = battle("CATERPIE", 4, { ball = "MASTER_BALL", label = "the next on Route 30" })
  L.check(b.verdict == "counts", "the next one counts (%s)", tostring(b.verdict))
  L.check(#save.party == partyBefore + 1, "Caterpie caught")
  local caught = save.party[#save.party]
  L.check(caught and caught.nickname == "NUZ" and naming == 1 and not asked,
    "the naming screen opened with no question (%s)", tostring(caught and caught.nickname))
  L.check(N.record(save).maps.ROUTE_30.caught, "Route 30's encounter caught")
  P.shot(game, "caught")

  -- A gift.
  local gift
  for _, rows in pairs(data.gen2Scripts) do
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
      if type(row) == "table" and row.op == "givepoke" and row.trainer == 0 then gift = row break end
    end
    if gift then break end
  end
  L.check(gift ~= nil, "a givepoke row in the scripts")
  local n0 = #save.party
  game.world.vm:start({ gift, { op = "end" } })
  for _ = 1, 600 do
    local top = game.stack:top()
    if top and top.onDone and tostring(top.screenId or ""):find("Nam") then
      naming = naming + 1
      top.onDone("GIFT")
    elseif game.world.choicebox then
      asked = true
      L.U.tap(game, "b")
    elseif not game.world:busy() and #save.party > n0 then
      break
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  P.settle(game)
  L.check(#save.party == n0 + 1 and save.party[#save.party].nickname == "GIFT" and not asked,
    "a gift: named with no question (%s)", tostring(save.party[#save.party] and save.party[#save.party].nickname))

  -- 3. Fainted is gone.
  local victim = lead("TOTODILE", 10)
  victim.nickname = "FALLEN"
  victim.hp = 0
  save.party = { strong, victim }
  L.say("stand-in: a fainted Totodile FALLEN in the party")
  local m = P.mark()
  battle("HOOTHOOT", 4, { label = "a battle with one fainted" })
  for _ = 1, 120 do
    P.settle(game)
    if #N.state.pending == 0 and not N.state.showing then break end
    L.U.wait(4)
  end
  local said = P.joined(P.since(m))
  L.check(#save.party == 1, "FALLEN released (%d in the party)", #save.party)
  L.check(said:find("FALLEN is gone", 1, true), "the line names it (%s)", said:sub(1, 120))
  local fallen = N.record(save).fallen
  L.check(#fallen == 1 and fallen[1].name == "FALLEN" and fallen[1].species == "TOTODILE", "in the memorial")

  -- A loss with a reserve in the boxes.
  local weak = lead("SENTRET", 2)
  save.party = { weak }
  save.boxes = { { lead("PIDGEY", 5) } }
  L.say("stand-in: a lone Sentret, a Pidgey in box 1")
  m = P.mark()
  battle("TYRANITAR", 60, { lose = true, label = "a loss with a reserve" })
  for _ = 1, 200 do
    P.settle(game)
    if #N.state.pending == 0 and not N.state.showing then break end
    L.U.wait(4)
  end
  said = P.joined(P.since(m))
  L.check(#save.party == 1 and save.party[1].species == "PIDGEY", "the Pidgey came from the box (%s)",
    save.party[1] and save.party[1].species or "none")
  L.check(Options.get(save, "nuzlocke") == true, "the run goes on")

  -- A loss with none.
  save.party = { weak }
  weak.hp = weak.maxHp
  save.boxes = {}
  L.say("stand-in: a lone Sentret, the boxes empty")
  m = P.mark()
  battle("TYRANITAR", 60, { lose = true, label = "a loss with no reserve" })
  for _ = 1, 200 do
    P.settle(game)
    if #N.state.pending == 0 and not N.state.showing then break end
    L.U.wait(4)
  end
  said = P.joined(P.since(m))
  L.say("after: %s", said:sub(1, 200))
  L.check(said:find("has ended", 1, true), "Your Nuzlocke run has ended")
  L.check(Options.get(save, "nuzlocke") == false, "the row reads Off")
  L.check(#save.party == 1, "the party kept")
  L.check(N.record(save).ended ~= nil, "the run's end recorded")

  L.pass("the Nuzlocke: the first encounter, dupes, nicknames, releases, the run's end")
end
