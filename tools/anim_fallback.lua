-- Which of Polished's move animations (and its `ANIM_*` ones) the game
-- plays from Polished's data, and why each other one stays on its fallback (Crystal's script or the
-- alias of battle/MoveAnims.lua).  Polished's anims plan, decision 3.
--
--   POLISHED_ROM=path/to/polishedcrystal-3.3.0.gbc \
--   LUA_PATH="./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;;" \
--   luajit tools/anim_fallback.lua [OUT.md]
--
-- It reads the dataset from the ROM the way the import does and asks
-- cart/runtime/battle/anims/Play.lua the same question the game asks at
-- load.  The output names moves only, so it carries no ROM data.
love = love or require("tests.love_stub")

local Json = require("src.link.Json")
local Extractor = require("src.polished.Extractor")
local AnimRunner = require("src.battle.gen2.AnimRunner")
local Commands = require("cart.runtime.battle.anims.Commands")
local Play = require("cart.runtime.battle.anims.Play")

local outPath = arg[1]

local function readAll(path, mode)
  local f = assert(io.open(path, mode or "r"))
  local s = f:read("*a")
  f:close()
  return s
end

local manifest = Json.decode(readAll("tools/rom_manifest_polishedcrystal_3_3_0.json"))
local romPath = assert(os.getenv("POLISHED_ROM"), "POLISHED_ROM is not set")
local writer = { lua = function() end, png = function() end, bin = function() end }
local extractor = Extractor.new(readAll(romPath, "rb"), manifest, nil, manifest.romSha1, writer)
local data = extractor:extractPolishedBattleAnims()

Commands.install(AnimRunner)
local playing, fallback = Play.choose(data)
local idsPlaying, idsFallback = Play.chooseIds(data)

local lines = {}
local function say(fmt, ...) lines[#lines + 1] = fmt:format(...) end
say("# Polished's move animations: what plays")
say("")
say("Played from Polished's data: %d moves. On the fallback: %d.", #playing, #fallback)
say("")
say("## Played from Polished's data")
say("")
say("%s", table.concat(playing, ", "))
say("")
say("## On the fallback")
say("")
for _, row in ipairs(fallback) do say("- %s: %s", row.move, row.why) end
say("")
say("## The animations that are not moves (`ANIM_*`)")
say("")
say("Played from Polished's data: %d. On the fallback: %d.", #idsPlaying, #idsFallback)
say("")
say("%s", table.concat(idsPlaying, ", "))
say("")
for _, row in ipairs(idsFallback) do say("- %s: %s", row.move, row.why) end

local text = table.concat(lines, "\n") .. "\n"
if outPath then
  local f = assert(io.open(outPath, "w"))
  f:write(text)
  f:close()
  print(("%d played, %d on the fallback; written to %s"):format(#playing, #fallback, outPath))
else
  io.write(text)
end
