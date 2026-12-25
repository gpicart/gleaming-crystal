-- Polished's string buffers, for the texts that read two.
--
-- The engine's VM has one {STRBUF}: every `get*name`, `getnum` and
-- `getstring` writes it, and a text puts it in place of each `text_ram`.
-- A text that reads two buffers then prints the last one twice: the
-- contest's "<PLAYER>, the No.<3> finisher, wins <4>!" became "the
-- No.ITEM0 finisher, wins ITEM0" (wStringBuffer3, the place; 4, the
-- prize), and so do 18 other texts the scripts reach (the gym statues'
-- city and leader, the phone calls' mon and route, among them).
--
-- The extractor keeps, for each such text, the RAM address of each
-- `text_ram` in order (text_buffers.lua).  The cart keeps what the script
-- wrote into STRING_BUFFER_3, 4 and 5 since the script started (the
-- command's last operand names the buffer), and puts each in its place.  A
-- buffer the script did not write here, or wStringBuffer1 and 2 (written by
-- engine code), keep the engine's one value, as before.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local Addresses = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Addresses")
local TextBuffers = {}

-- STRING_BUFFER_3, 4 and 5 (constants/script_constants.asm) by their
-- addresses.
local RAM = Addresses.ram
TextBuffers.ADDRESS = { [0] = RAM.wStringBuffer3, [1] = RAM.wStringBuffer4, [2] = RAM.wStringBuffer5 }
-- The commands that write a buffer; the last operand is the buffer.
TextBuffers.WRITERS = {
  getnum = true, getcoins = true, getmoney = true, getmonname = true, getitemname = true,
  getcurlandmarkname = true, getlandmarkname = true, gettrainername = true, gettrainerclassname = true,
  getstring = true, gettmhmname = true,
}

-- The buffer a command row writes, or nil.
function TextBuffers.bufferOf(cmd)
  if not cmd then return nil end
  if cmd.buffer ~= nil then return cmd.buffer end
  local args = cmd.args
  return args and args[#args] or nil
end

-- `body` with its {STRBUF}s replaced in order: `addresses` is the text's
-- list, `written` the values by address, `fallback` the engine's buffer.
function TextBuffers.fill(body, addresses, written, fallback)
  local i = 0
  return (body:gsub("{STRBUF}", function()
    i = i + 1
    local value = addresses[i] and written[addresses[i]]
    if value == nil then value = fallback end
    if value == nil then return "{STRBUF}" end
    return tostring(value)
  end))
end

-- Per VM: address -> value, what the script wrote since it started.
local written = setmetatable({}, { __mode = "k" })

-- A special that writes a buffer of its own (wStringBuffer3, the Hidden
-- Power guru's mon) puts it here.
function TextBuffers.put(vm, address, value)
  if not vm then return end
  written[vm] = written[vm] or {}
  written[vm][address] = value
end

function TextBuffers.apply(mod, cache, Log)
  local ok, map = pcall(cache.data, cache, "text_buffers")
  if not (ok and type(map) == "table") then return false end
  local Vm = require("src.script.gen2.Vm")
  local start = Patch.original(Vm, "start")
  Patch.wrap(Vm, "start", function(self, ...)
    written[self] = {}
    return start(self, ...)
  end)
  local showText = Patch.original(Vm, "showText")
  Patch.wrap(Vm, "showText", function(self, textKey, flows, ...)
    local addresses = textKey and map[textKey]
    local mine = written[self]
    local body = textKey and self.text and self.text[textKey]
    if type(addresses) == "table" and mine and type(body) == "string" and next(mine) ~= nil then
      local filled = TextBuffers.fill(body, addresses, mine, self.stringBuffer)
      self.text[textKey] = filled
      local results = { pcall(showText, self, textKey, flows, ...) }
      self.text[textKey] = body
      if not results[1] then error(results[2], 0) end
      return unpack(results, 2)
    end
    return showText(self, textKey, flows, ...)
  end)
  mod.hooks:wrap("script.command", function(nextFn, ctx, op, args, cmd)
    local result = nextFn(ctx, op, args, cmd)
    local vm = ctx and ctx.vm
    if vm and TextBuffers.WRITERS[op] then
      local address = TextBuffers.ADDRESS[TextBuffers.bufferOf(cmd)]
      if address then
        written[vm] = written[vm] or {}
        written[vm][address] = vm.stringBuffer
      end
    end
    return result
  end, HookOrder.of("script.command", "TextBuffers"))
  local n = 0
  for k in pairs(map) do if k ~= "generation" and k ~= "engine" then n = n + 1 end end
  if Log then Log.say("string buffers: %d texts read two", n) end
  return true
end

return TextBuffers
