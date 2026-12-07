-- The Orange Islands' specials.
--
-- The islands' maps run from Polished's scripts in the engine's VM; the
-- Seagallop's crossings, the menus, the fades and the cosmetic specials
-- (PlaceMoneyTopRight, ReloadSpritesNoPalettes, PlaySlowCry,
-- HealMachineAnim, FadeOutMusic) are the engine's own.  What the cart adds:
--
--   * SpecialTrendyPhrase (engine/events/specials.asm), Shamouti Hotel's
--     artist: the naming screen for the trendy phrase ("What's trendy?",
--     NAME_LENGTH - 1 characters), then InitName's default "Nothing" for
--     an empty entry.  The phrase is kept in save.trendyPhrase, which
--     CheckIfTrendyPhraseIsLucky (Specials.lua) already reads.
--   * <TRENDY> in a text ({TRENDY} in the cache) is wTrendyPhrase: a token
--     in the engine's `tokens` registry.
--   * A map trainer of class 0 (`generictrainer 0, 0`, Rocky Beach's boy
--     who tells of the lost Pikablu) only talks: Polished's
--     StartBattleWithMapTrainerScript asks CheckTrainerClass and skips the
--     battle, then sets the trainer's flag all the same.  The engine's own
--     trainer script would start a battle with no party, refuse it and never
--     set the flag; the cart runs it without the battle for such a trainer.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Islands = {}

Islands.DEFAULT_PHRASE = "Nothing"
Islands.PHRASE_LENGTH = 10 -- NAME_LENGTH - 1
Islands.PROMPT = "What's trendy?"

-- InitName: an entry of nothing but spaces is the default.
function Islands.phrase(entry)
  if type(entry) == "string" and entry:gsub(" ", "") ~= "" then return entry end
  return Islands.DEFAULT_PHRASE
end

function Islands.current(save)
  return save and save.trendyPhrase or Islands.DEFAULT_PHRASE
end

-- The naming screen for the phrase; `done(name)` once it closes.
function Islands.nameTrendyPhrase(game, done)
  local Screens = require("src.ui.Screens")
  if not (game and game.stack) then return done(nil) end
  local data = game.data or {}
  local sprites = data.gen2Sprites
  local artist = sprites and (sprites.SPRITE_ARTIST or sprites.SPRITE_POKEFAN_M)
  Screens.push(game, "Gen2NamingScreen", {
    type = "trendy",
    prompt = Islands.PROMPT,
    maxLength = Islands.PHRASE_LENGTH,
    menuGfx = data.gen2MenuGfx,
    iconPath = artist and artist.image or nil,
    onDone = function(name)
      game.stack:pop()
      done(name)
    end,
    onCancel = function()
      game.stack:pop()
      done(nil)
    end,
  })
end

-- The trainer script without its battle (CheckTrainerClass false).
function Islands.withoutBattle(script)
  local out = {}
  for _, cmd in ipairs(script or {}) do
    if cmd.op == "iftrue" and cmd.script then
      local copy = {}
      for k, v in pairs(cmd) do copy[k] = v end
      copy.script = Islands.withoutBattle(cmd.script)
      out[#out + 1] = copy
    elseif cmd.op ~= "startbattle" and cmd.op ~= "reloadmapafterbattle" then
      out[#out + 1] = cmd
    end
  end
  return out
end

function Islands.apply(mod, _cache, Specials, Log)
  local EngineSpecials = require("src.script.gen2.Specials")
  Specials.HANDLERS.SpecialTrendyPhrase = function(vm)
    local world = vm.specials and vm.specials.world
    local game = world and world.game
    local name = EngineSpecials.block(vm, function(done)
      if Islands.namer then return Islands.namer(game, done) end
      Islands.nameTrendyPhrase(game, done)
    end)
    if game and game.save then game.save.trendyPhrase = Islands.phrase(name) end
  end

  local tokens = mod.content and mod.content.tokens
  if tokens then
    pcall(tokens.register, tokens, "TRENDY", function(game)
      return Islands.current(game and game.save)
    end)
  end
  local World = require("src.world.gen2.World")
  local startTrainerScript = Patch.original(World, "startTrainerScript")
  Patch.wrap(World, "startTrainerScript", function(self, npc, script, ...)
    local record = npc and npc.def and npc.def.trainer
    if record and tonumber(record.class) == 0 and type(script) == "table" then
      script = Islands.withoutBattle(script)
    end
    return startTrainerScript(self, npc, script, ...)
  end)
  if Log then Log.say("islands: the trendy phrase (its naming screen and <TRENDY>), class 0's talking trainer") end
  return true
end

return Islands
