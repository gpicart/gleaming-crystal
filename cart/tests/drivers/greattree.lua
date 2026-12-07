-- The Great Tree of Cherrygrove Bay (maps/CherrygroveBay.asm): the Harsh
-- Lure calls a Galarian Moltres, and the battle HUD's caught ball reads the
-- form, not the species (DrawEnemyHUD's CheckCosmeticCaughtMon).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/greattree.lua
--
--   1. A plain Moltres caught (the engine's species flag and the forms
--      record), the Harsh Lure in the bag; at the tree, yes, the lure.
--   2. The wild mon is MOLTRES in GALARIAN_FORM, and the HUD shows no
--      caught ball for it.
--
-- Stand-ins, all logged: the warp, the party, the dex and the lure.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "greattree")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("greattree")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Items = cartModule(game, "Items")
  local Forms = cartModule(game, "Forms")
  local DexForms = cartModule(game, "DexForms")

  local lead = Mon.new(data, "TYPHLOSION", 70, {})
  lead.moves = { { id = "FLAMETHROWER", pp = 15, maxPp = 15 } }
  save.party = { lead }
  save.pokedex = save.pokedex or {}
  save.pokedex.seen = save.pokedex.seen or {}
  save.pokedex.caught = save.pokedex.caught or {}
  save.pokedex.seen.MOLTRES, save.pokedex.caught.MOLTRES = true, true
  DexForms.fill(save)
  DexForms.mark(save, "MOLTRES", 1, "caught")
  save.inventory[Items.engineId("HARSH_LURE")] = 1
  L.say("stand-in: a Typhlosion at 70, a plain Moltres caught, the Harsh Lure in the bag")

  -- What the forms link hands the next Mon.new, for the log.
  local pend, take = Forms.pend, Forms.take
  Forms.pend = function(species, form)
    L.say("Forms.pend %s %s", tostring(species), tostring(form))
    return pend(species, form)
  end
  Forms.take = function(species)
    local named, form = take(species)
    if named then L.say("Forms.take %s -> %s", tostring(species), tostring(form)) end
    return named, form
  end

  game.world:warpToMapId("CHERRYGROVE_BAY", 11, 14, "up")
  L.U.wait(60)
  local battled = false
  P.input = function(top)
    if top and top.battle and not battled then
      battled = true
      local e = top.battle.enemy
      L.check(e and e.species == "MOLTRES", "a wild Moltres (%s)", tostring(e and e.species))
      L.check(e and Forms.of(e) == "GALARIAN_FORM", "in its Galarian form (%s, level %s)",
        tostring(e and Forms.of(e)), tostring(e and e.level))
      L.check(type(top.caughtMarkerVisible) == "function" and not top:caughtMarkerVisible(),
        "no caught ball: only the plain Moltres is caught")
      P.shot(game, "1-battle")
    end
    if game.world.choicebox then return "a" end
    return nil
  end
  P.talkFacing(game, 11, 12, "up", "the Great Tree")
  P.input = nil
  Forms.pend, Forms.take = pend, take
  L.check(battled, "the lure called a battle")
  L.pass("Great Tree: the Harsh Lure's Galarian Moltres, no caught ball for a plain one")
end
