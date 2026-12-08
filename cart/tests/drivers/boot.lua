-- The cart boots: gen1recomp, unmodified, starts Crystal with the Polished
-- cart installed; the cart imports the ROM into its cache (or finds it
-- there) and loads without errors.
--
--   POLISHED_ROM=<polishedcrystal-3.2.3.gbc> tools/cart_run.sh cart/tests/drivers/boot.lua
--
-- docs/dev/phase2-plan.md, PR 1.  It checks the loader's state and the
-- cache marker; the cache's content is checked by tests/polished_import_test.lua
-- pointed at the same directory (the run prints the command).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local GameVersion = require("src.core.GameVersion")

return function(game)
  L.open("boot")
  L.U.wait(2)
  L.check(GameVersion.get() == "crystal", "the base game is %s", tostring(GameVersion.get()))

  local cart = L.cart(game)
  L.check(cart ~= nil, "the loader found the cart")
  L.check(cart.state == "loaded", "the cart's state is %s%s", tostring(cart.state),
    cart.error and (" (" .. tostring(cart.error) .. ")") or "")

  local package = cart.path:gsub("[/\\]", ".") .. ".polished."
  local CacheFormat = require(package .. "CacheFormat")
  local manifest = assert(love.filesystem.load(cart.path .. "/polished/manifest.lua"))()
  local dir = ("mod_cache/gleaming_crystal/polished-v%d/"):format(CacheFormat.VERSION)
  local marker = love.filesystem.read(dir .. "rom-cache.complete")
  L.check(marker == CacheFormat.MARKER_FORMAT .. manifest.romSha1,
    "the cache marker is %s", tostring(marker))

  local missing = {}
  for _, path in ipairs(CacheFormat.REQUIRED_FILES) do
    if not love.filesystem.getInfo(dir .. path) then missing[#missing + 1] = path end
  end
  L.check(#missing == 0, "every required cache file is there (%d missing%s)", #missing,
    #missing > 0 and (": " .. table.concat(missing, ", ")) or "")

  L.say("cache: %s/%s", tostring(os.getenv("POLISHED_CART_SAVE_DIR")), dir)
  L.say("check it with: POKEPORT_POLISHED_CACHE=%s/%s luajit tests/polished_import_test.lua",
    tostring(os.getenv("POLISHED_CART_SAVE_DIR")), dir:sub(1, -2))
  -- A patch whose engine symbol is missing stops with a sentence that names
  -- it and the engine's version (cart/runtime/Patch.lua).
  local Patch = require(cart.path:gsub("[/\\]", ".") .. ".runtime.Patch")
  local Battle = require("src.battle.gen2.Battle")
  local okP, err = pcall(Patch.wrap, Battle, "noSuchEngineFunction", function() end)
  err = tostring(err)
  L.check(not okP and err:find("src.battle.gen2.Battle.noSuchEngineFunction", 1, true) ~= nil
    and err:find("gen1recomp ", 1, true) ~= nil, "a missing engine symbol is named: %s", err)
  L.check(Battle.noSuchEngineFunction == nil, "and nothing was put there")
  L.check(#Patch.registry > 200, "the registry has the cart's patches (%d)", #Patch.registry)
  -- The engine check passes on the pinned engine, and refuses another one
  -- with a sentence that names both (cart/runtime/EngineCheck.lua).
  local runtime = cart.path:gsub("[/\\]", ".") .. ".runtime."
  local EngineCheck = require(runtime .. "EngineCheck")
  local engine = EngineCheck.engine()
  local verdict = EngineCheck.verdict(engine)
  L.check(verdict == "ok", "the engine (%s) is the pin: %s", tostring(engine), tostring(verdict))
  local okE, errE = pcall(EngineCheck.run, "0.4.6")
  L.check(not okE and tostring(errE):find("v0.4.6", 1, true) ~= nil, "an older engine is refused: %s",
    tostring(errE))
  local okN, whyN = pcall(EngineCheck.run, "0.0.0-dev+0123456789ab")
  L.check(okN and tostring(whyN):find("0123456789ab", 1, true) ~= nil, "another commit loads untested: %s",
    tostring(whyN))
  -- A failed load undoes its patches: the rollback is there for main.lua's
  -- row loop (it is not run here, the cart is loaded).
  L.check(type(Patch.rollback) == "function", "Patch.rollback is there")
  -- The new game's save is the cart's (cart/runtime/SaveGuard.lua).
  L.check(type(game.save) == "table" and type(game.save.gleamingCart) == "table",
    "the save is stamped the cart's")
  L.pass("the cart boots on upstream")
end
