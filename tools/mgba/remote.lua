-- mGBA remote control over TCP (127.0.0.1), in lockstep: the game only
-- advances when the client asks it to.  One command per line, one reply per
-- line.  Load it from mGBA's Tools > Scripting window (start_mgba.ps1 does that
-- for you on Windows).
--
--   F n          run n frames, then reply "done <frame>"
--   K mask n     hold the keys (bits A B Select Start > < ^ v) for n frames
--   RW off n     read n bytes of raw WRAM (hex)
--   WW off hex   write raw WRAM
--   RH off n     read HRAM ($FF80 = 0); WH off hex writes it
--   RB addr n    read from the bus (what the CPU sees right now)
--   WB addr hex  write to the bus
--   RV off n     read VRAM
--   REG r v      set a CPU register; REGR r reads it
--   SHOT path    screenshot; SAVE path / LOAD path a savestate
--   RESET; FRAME; DOMS (memory domains); QUIT
--
-- MGBA_REMOTE_PORT picks the port (7790 by default).  Writing the program
-- counter by hand does not work in mGBA (it runs garbage): enter the game's
-- code through a script instead (see rom.py, run_script and callasm).
local PORT = tonumber(os.getenv("MGBA_REMOTE_PORT") or "7790")
local server, client
local remaining = 0
local inbuf = ""
local sep = package.config:sub(1, 1)
local tmp = os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"
local log = io.open(tmp .. sep .. "mgba_remote" .. PORT .. ".log", "w")
local function L(s) if log then log:write(s, "\n"); log:flush() end console:log(s) end

local function hexOf(dom, off, n)
	local t = {}
	for i = 0, n - 1 do t[#t + 1] = string.format("%02x", dom:read8(off + i)) end
	return table.concat(t)
end

local function writeHex(dom, off, hex)
	for i = 1, #hex, 2 do dom:write8(off + (i - 1) // 2, tonumber(hex:sub(i, i + 1), 16)) end
end

local function reply(s) client:send(s .. "\n") end

-- true when the command lets frames run (the reply comes when they are done)
local function handle(line)
	local a, b, c = line:match("^(%S+)%s*(%S*)%s*(.*)$")
	local m = emu.memory
	if a == "F" then
		remaining = tonumber(b); return true
	elseif a == "K" then
		emu:setKeys(tonumber(b)); remaining = tonumber(c); return true
	elseif a == "RW" then reply(hexOf(m.wram, tonumber(b), tonumber(c)))
	elseif a == "WW" then writeHex(m.wram, tonumber(b), c); reply("ok")
	elseif a == "RH" then reply(hexOf(m.hram, tonumber(b), tonumber(c)))
	elseif a == "WH" then writeHex(m.hram, tonumber(b), c); reply("ok")
	elseif a == "RV" then reply(hexOf(m.vram, tonumber(b), tonumber(c)))
	elseif a == "RB" then
		local t = {}
		for i = 0, tonumber(c) - 1 do t[#t + 1] = string.format("%02x", emu:read8(tonumber(b) + i)) end
		reply(table.concat(t))
	elseif a == "WB" then
		for i = 1, #c, 2 do emu:write8(tonumber(b) + (i - 1) // 2, tonumber(c:sub(i, i + 1), 16)) end
		reply("ok")
	elseif a == "REG" then
		emu:writeRegister(b, tonumber(c)); reply("ok")
	elseif a == "REGR" then
		reply(tostring(emu:readRegister(b)))
	elseif a == "SHOT" then emu:screenshot(b); reply("ok")
	elseif a == "SAVE" then reply(tostring(emu:saveStateFile(b)))
	elseif a == "LOAD" then reply(tostring(emu:loadStateFile(b)))
	elseif a == "RESET" then emu:reset(); reply("ok")
	elseif a == "FRAME" then reply(tostring(emu:currentFrame()))
	elseif a == "DOMS" then
		local t = {}
		for k, _ in pairs(m) do t[#t + 1] = k end
		reply(table.concat(t, ","))
	elseif a == "QUIT" then reply("bye"); client:close(); client = nil; return true
	else reply("? " .. line) end
	return false
end

local function serve()
	-- take commands until one lets frames run
	local idle = os.clock()
	while client do
		if server:hasdata() then
			local s2 = server:accept()
			if s2 then client:close(); client = s2; inbuf = ""; idle = os.clock(); L("new client") end
		end
		if client:hasdata() then
			local p, err = client:receive(4096)
			if p then
				inbuf = inbuf .. p
				idle = os.clock()
			elseif err ~= socket.ERRORS.AGAIN then
				L("recv error " .. tostring(err)); client = nil; return
			end
			while true do
				local line, rest = inbuf:match("^([^\n]*)\n(.*)$")
				if not line then break end
				inbuf = rest
				local go = handle((line:gsub("\r", "")))
				if go then return end
			end
		end
		if os.clock() - idle > 120 then
			L("client silent: letting the game run"); client:close(); client = nil; return
		end
	end
end

local function accept()
	local s, err = server:accept()
	if not s then L("accept " .. tostring(err)); return end
	client = s
	inbuf = ""
	L("client connected")
end

callbacks:add("frame", function()
	if not client then return end
	if remaining > 0 then
		remaining = remaining - 1
		if remaining > 0 then return end
		reply("done " .. emu:currentFrame())
	end
	serve()
end)

server = socket.bind("127.0.0.1", PORT)
server:listen()
server:add("received", function() if not client then accept() end end)
L("remote listening on " .. PORT)
