-- The texts that read two string buffers (cart/runtime/TextBuffers.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local TextBuffers = dofile("cart/runtime/TextBuffers.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local B3, B4 = TextBuffers.ADDRESS[0], TextBuffers.ADDRESS[1]
eq(B3, 0xd09f, "STRING_BUFFER_3 is wStringBuffer3")
eq(TextBuffers.bufferOf({ op = "getitemname", buffer = 1, args = { 51, 1 } }), 1, "the row's buffer field")
eq(TextBuffers.bufferOf({ op = "getnum", args = { 0 } }), 0, "else the last operand")
local body = "{PLAYER}, the No.{STRBUF}\nfinisher, wins\011{STRBUF}!{DONE}"
eq(TextBuffers.fill(body, { B3, B4 }, { [B3] = "1", [B4] = "Sun Stone" }, "Sun Stone"),
  "{PLAYER}, the No.1\nfinisher, wins\011Sun Stone!{DONE}", "each buffer in its place")
eq(TextBuffers.fill(body, { B3, B4 }, { [B4] = "Sun Stone" }, "x"),
  "{PLAYER}, the No.x\nfinisher, wins\011Sun Stone!{DONE}", "an unwritten buffer keeps the engine's value")
eq(TextBuffers.fill("{STRBUF} 100%", { B3 }, { [B3] = "50%" }, nil), "50% 100%", "a % in a value stays")

print(("polished cart text buffers: %d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
