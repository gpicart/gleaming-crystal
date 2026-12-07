-- The forms the Pokedex has seen and caught (docs/dev/pokedex-plan.md,
-- PR 1, decision 2).
--
-- Polished keeps a seen and a caught flag for every form, cosmetic ones
-- included (wPokedexSeen and wPokedexCaught are indexed by the extended
-- species: species, then CosmeticSpeciesAndFormTable's rows), and its list
-- shows the form it has.  The engine keeps them by species only
-- (save.pokedex.seen, .caught), and the cart kept the variant forms caught
-- (save.gleamingDexForms, DexNav.lua).  This record keeps every form:
--
--   save.gleamingDexFormsSeen[species][form number as a string] = "seen" |
--   "caught"     ("1" is the plain form, Unown's A)
--
-- What writes it:
--   * a mon met in battle (BattleState.markSeen, LoadEnemyMon's "saw this
--     mon"): its form, seen;
--   * a catch (`pokemon.caught`): its form, caught;
--   * every mon in the party and the boxes, caught, each time the Pokedex
--     opens (gifts, eggs and trades reach the dex without a battle).
--
-- An older save is filled once, the first time the record is read: every
-- species the engine has seen gets its plain form seen (caught when the
-- engine has it caught and no variant of it is recorded caught), every
-- variant in save.gleamingDexForms is caught, and the party and the boxes
-- are added.  A variant only seen in an older save reads unseen until it is
-- met again (decision 2).
local DexForms = {}

DexForms.KEY = "gleamingDexFormsSeen"
DexForms.FILLED = "gleamingDexFormsFilled"
DexForms.PLAIN = 1

local ROOT = ((...) or "cart.runtime.DexForms"):gsub("DexForms$", "")
local function Forms() return require(ROOT .. "Forms") end

local function key(form) return tostring(form or DexForms.PLAIN) end

-- The form number of a mon: Forms' name turned back into its number, or
-- Unown's letter (the engine's own, 1 = A).
function DexForms.formOf(mon)
  if type(mon) ~= "table" or not mon.species then return DexForms.PLAIN end
  if mon.species == "UNOWN" then
    local ok, Unown = pcall(require, "src.core.gen2.Unown")
    local letter = ok and Unown.monLetter(mon) or nil
    if type(letter) == "number" and letter >= 1 then return letter end
    return DexForms.PLAIN
  end
  local name = Forms().of(mon)
  if not name then return DexForms.PLAIN end
  return Forms().numberOf(mon.species, name) or DexForms.PLAIN
end

function DexForms.record(save)
  if type(save) ~= "table" then return {} end
  local rec = save[DexForms.KEY]
  if type(rec) ~= "table" then
    rec = {}
    save[DexForms.KEY] = rec
  end
  return rec
end

-- Marks a form; "caught" wins over "seen" and is never taken back.
function DexForms.mark(save, species, form, status)
  if type(save) ~= "table" or not species then return end
  local rec = DexForms.record(save)
  local forms = rec[species]
  if type(forms) ~= "table" then
    forms = {}
    rec[species] = forms
  end
  local k = key(form)
  if forms[k] == "caught" then return end
  forms[k] = status
end

function DexForms.markMon(save, mon, status)
  if type(mon) ~= "table" or not mon.species or mon.isEgg then return end
  DexForms.mark(save, mon.species, DexForms.formOf(mon), status)
end

-- Every mon the player has, caught.
function DexForms.syncOwned(save)
  if type(save) ~= "table" then return end
  for _, mon in pairs(save.party or {}) do DexForms.markMon(save, mon, "caught") end
  for _, box in pairs(save.boxes or {}) do
    if type(box) == "table" then
      for _, mon in pairs(box.mons or box) do DexForms.markMon(save, mon, "caught") end
    end
  end
end

-- The once-only fill for a save older than the record.
function DexForms.fill(save)
  if type(save) ~= "table" or save[DexForms.FILLED] then return false end
  save[DexForms.FILLED] = true
  local dex = type(save.pokedex) == "table" and save.pokedex or {}
  local seen, caught = dex.seen or {}, dex.caught or {}
  local variants = type(save.gleamingDexForms) == "table" and save.gleamingDexForms or {}
  for species, name in pairs(variants) do
    if type(name) == "table" then
      for form in pairs(name) do
        local n = Forms().numberOf(species, form)
        if n then DexForms.mark(save, species, n, "caught") end
      end
    end
  end
  for species, on in pairs(seen) do
    if on then
      local rec = DexForms.record(save)[species]
      local variantCaught = false
      for k, v in pairs(rec or {}) do
        if k ~= key(DexForms.PLAIN) and v == "caught" then variantCaught = true end
      end
      DexForms.mark(save, species, DexForms.PLAIN, (caught[species] and not variantCaught) and "caught" or "seen")
    end
  end
  DexForms.syncOwned(save)
  return true
end

-- nil, "seen" or "caught" for a species' form.  The engine's flags are the
-- floor: a species the engine has not seen is unseen in every form.
function DexForms.status(save, species, form)
  local dex = type(save) == "table" and type(save.pokedex) == "table" and save.pokedex or {}
  if not (dex.seen and dex.seen[species]) and not (dex.caught and dex.caught[species]) then return nil end
  local rec = DexForms.record(save)[species]
  if rec == nil or next(rec) == nil then
    -- Seen by a road the record does not watch (a script's setseen, a
    -- trade): the plain form, as the engine has it.
    if key(form) ~= key(DexForms.PLAIN) then return nil end
    return (dex.caught and dex.caught[species]) and "caught" or "seen"
  end
  return rec[key(form)]
end

-- The species whose forms are only cosmetic: Polished's
-- CosmeticSpeciesAndFormTable (data/pokemon/variant_forms.asm).  Any of their
-- forms caught counts the others caught (CheckCosmeticCaughtMon).
DexForms.COSMETIC = { UNOWN = true, ARBOK = true, PIKACHU = true, PICHU = true, MAGIKARP = true }

-- Whether catching `mon` registers a new dex entry the engine would miss:
-- Polished keeps a caught flag per form (item_effects.asm's
-- CheckCosmeticCaughtMon before SetSeenAndCaughtMon), so the first Alolan
-- Vulpix is new data though a plain Vulpix was caught before; the engine
-- asks the species only.  Cosmetic forms never are.
function DexForms.newForm(save, mon)
  if type(save) ~= "table" or type(mon) ~= "table" or not mon.species then return false end
  if DexForms.COSMETIC[mon.species] then return false end
  local dex = type(save.pokedex) == "table" and save.pokedex or nil
  if not (dex and dex.caught and dex.caught[mon.species]) then return false end
  DexForms.fill(save)
  return DexForms.status(save, mon.species, DexForms.formOf(mon)) ~= "caught"
end

-- pushCaught asks `save.pokedex.caught[species]` before it stamps it; a new
-- form hides the flag for that question, so NewDexDataText and the entry
-- (opened on the caught form, ui/Pokedex.lua's caughtForm) run as Polished's.
function DexForms.patchCatch(BattleState)
  local Patch = require(ROOT .. "Patch")
  local pushCaught = Patch.original(BattleState, "pushCaught")
  Patch.wrap(BattleState, "pushCaught", function(self, enemy, itemId, ...)
    local save = self and self.save
    if not (self and not self.tutorial and DexForms.newForm(save, enemy)) then
      return pushCaught(self, enemy, itemId, ...)
    end
    save.pokedex.caught[enemy.species] = nil
    local results = { pcall(pushCaught, self, enemy, itemId, ...) }
    save.pokedex.caught[enemy.species] = true
    if not results[1] then error(results[2], 0) end
    return unpack(results, 2, table.maxn(results))
  end)
end

-- Whether the player has caught `mon`'s own form: the battle HUD's caught
-- ball.  Polished's DrawEnemyHUD asks CheckCosmeticCaughtMon, which reads the
-- caught flag of the extended species (the form), so a plain Moltres shows
-- no ball to a player who only caught a Galarian one.  Cosmetic forms share
-- one flag.  The engine asks the species only (BattleState.dexCaught).
function DexForms.caughtForm(save, mon)
  if type(save) ~= "table" or type(mon) ~= "table" or not mon.species then return false end
  local dex = type(save.pokedex) == "table" and save.pokedex or nil
  if not (dex and dex.caught and dex.caught[mon.species]) then return false end
  if DexForms.COSMETIC[mon.species] then return true end
  DexForms.fill(save)
  local form = DexForms.formOf(mon)
  if DexForms.status(save, mon.species, form) == "caught" then return true end
  -- A mon that reached the party or the boxes by a road the record does not
  -- watch (a gift, a trade) counts, as it does when the Pokedex opens.
  DexForms.syncOwned(save)
  return DexForms.status(save, mon.species, form) == "caught"
end

function DexForms.patchMarker(BattleState)
  local Patch = require(ROOT .. "Patch")
  local dexCaught = Patch.original(BattleState, "dexCaught")
  Patch.wrap(BattleState, "dexCaught", function(self, mon, ...)
    if not dexCaught(self, mon, ...) then return false end
    return DexForms.caughtForm(self and self.save, mon)
  end)
end

function DexForms.apply(mod, Log)
  mod.events:on("pokemon.caught", function(event)
    local game = (event and event.game) or mod.game
    DexForms.markMon(game and game.save, event and event.mon, "caught")
  end)
  local ok, BattleState = pcall(require, "src.ui.gen2.BattleState")
  if ok and BattleState and not BattleState.gleamingDexFormsWrapped then
    BattleState.gleamingDexFormsWrapped = true
    local markSeen = BattleState.markSeen
    function BattleState:markSeen(mon)
      markSeen(self, mon)
      DexForms.markMon(self.save, mon, "seen")
    end
  end
  if ok and BattleState and BattleState.pushCaught then DexForms.patchCatch(BattleState) end
  if ok and BattleState and BattleState.dexCaught then DexForms.patchMarker(BattleState) end
  if Log then Log.say("pokedex: the forms seen and caught are recorded") end
end

return DexForms
