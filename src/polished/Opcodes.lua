-- Polished Crystal's script commands (docs/dev/phase1-plan.md, PR 4).
--
-- The table itself comes from the manifest (`scriptCommands`, generated from
-- macros/scripts/events.asm): opcode = row index, `size` = operand bytes, and
-- `sizes` for the commands whose width depends on an operand.  This module
-- adds what the generator cannot know from the macros alone: which commands
-- end a script, and how wide the variable ones are at a given address.
--
-- Neutral: the manifest and a byte reader in, nothing from the engine.

local Opcodes = {}

-- Commands after which the next byte is not reached from this one: plain
-- jumps, the "jump to a text and end" family, and commands whose handler
-- ends in ScriptJump or Script_end (engine/overworld/scripting.asm).
Opcodes.TERMINATORS = {
  sjump = true, farsjump = true, memjump = true, sjumpfwd = true,
  stopandsjump = true, jumpstd = true,
  ["end"] = true, endall = true, endcallback = true, reloadend = true,
  endtext = true, waitendtext = true,
  jumptext = true, farjumptext = true, jumptextfaceplayer = true,
  jumpopenedtext = true, jumpstashedtext = true,
  jumpthistext = true, jumpthistextfaceplayer = true, jumpthisopenedtext = true,
  fruittree = true, describedecoration = true, pokemart = true, trade = true,
  halloffame = true, credits = true,
}

-- Commands whose operand is the text that follows the opcode, inline.
-- writethistext prints it and carries on after it (Script_writethistext
-- moves the script position to where the text ended); the others end.
Opcodes.INLINE_TEXT = {
  writethistext = true, jumpthistext = true,
  jumpthistextfaceplayer = true, jumpthisopenedtext = true,
}

function Opcodes.key(bank, address)
  return ("%02x:%04x"):format(bank, address)
end

-- Opcode byte -> { name, size, sizes, code }.
function Opcodes.fromManifest(manifest)
  local out = {}
  for index, row in ipairs(manifest.scriptCommands or {}) do
    out[index - 1] = { name = row.name, size = row.size, sizes = row.sizes, code = index - 1 }
  end
  return out
end

-- The operand width of `info` at pc, where byte(offset) reads the operand
-- byte at pc + 1 + offset:
--   givepoke  7 bytes, or 13 when its trainer byte (the 7th) is set
--   pokepic, cry  `dp species, form`, or a single 0 for "the script var's"
function Opcodes.size(info, byte)
  if not info.sizes then return info.size end
  if info.name == "givepoke" then
    local trainer = byte(6)
    return (trainer and trainer ~= 0) and info.sizes[2] or info.sizes[1]
  end
  if info.name == "pokepic" or info.name == "cry" then
    return byte(0) == 0 and info.sizes[1] or info.sizes[2]
  end
  return info.size
end

return Opcodes
