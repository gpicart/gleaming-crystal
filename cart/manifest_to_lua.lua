-- Build step of cart/build.sh: the ROM manifest (JSON) as a Lua table, which
-- the cart loads with `load` instead of carrying a JSON reader.
--   luajit cart/manifest_to_lua.lua <manifest.json> <out.lua>   (from the repo root)
package.path = "./?.lua;" .. package.path
local Json = require("src.link.Json")
local LuaWriter = require("src.import.LuaWriter")
local input = assert(io.open(assert(arg[1], "manifest.json path"), "rb"))
local manifest = assert(Json.decode(input:read("*a")), "the manifest does not decode")
input:close()
local output = assert(io.open(assert(arg[2], "output path"), "wb"))
output:write(LuaWriter.encode(manifest))
output:close()
