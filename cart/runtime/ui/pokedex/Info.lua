-- The Pokedex entry's model, as engine/pokedex/pokedex.asm has it
-- (docs/dev/pokedex-plan.md, PR 2): Pokedex_ChangeForm,
-- Pokedex_CheckForOtherForms and the entry of a species' form.  The page
-- itself is drawn by EntryView.lua (docs/dev/pokedex-restyle-plan.md,
-- PR 2).  Plain Lua, tested without LOVE.
local Info = {}

-- CosmeticSpeciesAndFormTable's species (data/pokemon/variant_forms.asm):
-- their forms count as caught when the species is (Pokedex_ChangeForm).
Info.COSMETIC = { UNOWN = true, ARBOK = true, PIKACHU = true, PICHU = true, MAGIKARP = true }

-- Pokedex_CheckForOtherForms with "check seen": the form START goes to.
-- `forms` is the species' other forms in table order, `status(form)` nil,
-- "seen" or "caught".  Returns nil when there is nowhere to go.
function Info.nextForm(forms, status, current)
  local base = current == nil or current == 1
  local found = base
  local first
  for _, form in ipairs(forms or {}) do
    if form == current then
      found = true
    elseif status(form) then
      if found then return form end
      if not first then first = form end
    end
  end
  if not first and base then return nil end
  if status(1) then return 1 end
  return first
end

-- Whether START has somewhere to go (wPokedex_OtherForm, the indicator).
function Info.hasOtherForms(forms, status, current)
  return Info.nextForm(forms, status, current) ~= nil
end

-- The entry of a species' form: its own when the dex has one, else the
-- species'.
function Info.entry(dex, species, formName)
  local forms = dex and dex.forms and dex.forms[species]
  return (formName and forms and forms[formName]) or (dex and dex.entries and dex.entries[species]) or nil
end

return Info
