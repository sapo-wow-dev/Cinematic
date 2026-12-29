-- What Support/ElvUI.lua costs (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/elvuicost.lua [forever|retail] < /dev/null
-- ElvUI's own fade code (Animation.lua, oUF_Fader.lua) is read from the installed copy and run on stand-in unit
-- frames for 60 s, solo, in a party of 5 and in a raid of 40, CineMode fading them and not: its fades started, the
-- alpha writes (its and ours), our hook's runs. Then one round of our scanner and the plates' alpha. Counts and Lua
-- steps are exact; the us are this PC's, on the stand-in (the game's side of a call isn't in them).
-- A bench with a few checks. No ElvUI installed: says so and ends (exit 0). Tools/tests/elvui-cost.md.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ADDONS = (os.getenv("CINE_ADDONS") or "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns") .. "/"
local ANIM, FADER = ADDONS .. "ElvUI/Game/Shared/General/Animation.lua",
	ADDONS .. "ElvUI_Libraries/Game/Shared/oUF_Plugins/oUF_Fader.lua"
for _, path in ipairs({ ANIM, FADER }) do
	local file = io.open(path)
	if not file then print("SKIP: no ElvUI here (" .. path .. ")") os.exit(0) end
	file:close()
end
local clock = rawget(_G, "CINE_CLOCK") or os.clock
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local E, managers, fader = {}, {}, nil
local n = { writes = 0, fades = 0, changes = 0 }
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	hooksecurefunc = function(target, method, fn)
		if type(target) ~= "table" or not rawget(target, "_elv") then return end
		local old = target[method]
		target[method] = function(...)
			old(...)
			fn(...)
		end
	end
	rawset(E, "_elv", true)
	ElvUI = { E, {}, {}, {}, {} }
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "ElvUI" end)
	local create = CreateFrame
	local function Managed(...) -- (its two loops' frames: no field reads as a stand-in's table)
		local frame = create(...)
		rawset(frame, "timer", 0)
		managers[#managers + 1] = frame
		return frame
	end
	CreateFrame = Managed
	assert(loadfile(ANIM))("ElvUI", {})
	local oUF = { isRetail = false, isClassic = false, IsSecretValue = function() return false end,
		NotSecretValue = function() return true end }
	function oUF:AddElement(_, _, enable) fader = enable end
	C_PlayerInfo = C_PlayerInfo or {}
	assert(loadfile(FADER))("ElvUI_Libraries", { oUF = oUF })
	CreateFrame = create
	E.Managed = Managed
	E.CancelTimer, E.ScheduleTimer = function() end, function() end
	local chat = {}
	E.GetModule = function(_, name) return name == "Chat" and chat or nil end
	for _, side in ipairs({ "Left", "Right" }) do
		local panel = create("Frame", side .. "ChatPanel", UIParent)
		panel.backdrop = create("Frame", nil, panel)
		chat[side .. "ChatWindow"] = create("Frame", "ElvTestWindow" .. side, panel)
		create("Frame", side .. "ChatTab", panel)
		create("Frame", side .. "ChatDataPanel", panel)
		create("Button", side .. "ChatToggleButton", UIParent)
	end
end)
ns.MarkChatHolders = function() end
for _, key in ipairs(ns.HANDLE_SWITCHES) do ns.db[key] = true end
ns.BumpSettings()

local units = {}
local function Unit(name, parent, ranged)
	local frame = CreateFrame("Button", name, parent or UIParent)
	rawset(frame, "_elv", true)
	frame._alpha = 1
	frame.SetAlpha = function(self, alpha) n.writes = n.writes + 1 self._alpha = alpha end
	frame.GetAlpha = function(self) return self._alpha end
	frame.IsVisible, frame.IsForbidden = function() return true end, function() return false end
	if ranged then
		frame.Fader, frame.inRange = { UpdateRange = function(self)
			self.Fader.RangeAlpha = self.inRange and self.Fader.MaxAlpha or self.Fader.MinAlpha
		end }, true
		rawset(frame, "FadeObject", false)
		local create = CreateFrame
		CreateFrame = E.Managed -- (the range fader's own frame is made with the first unit frame)
		fader(frame)
		frame.Fader:SetOption("MinAlpha", 0.35)
		frame.Fader:SetOption("Smooth", 0.33)
		frame.Fader:SetOption("Range", true)
		CreateFrame = create
		units[#units + 1] = frame
	end
	return frame
end
Unit("ElvUF_Player")
Unit("ElvUF_Player_PowerBar", ElvUF_Player)
for _, name in ipairs({ "ElvUF_Target", "ElvUF_TargetTarget", "ElvUF_Pet" }) do Unit(name, nil, true) end
local function Members(header, count)
	for _ = 1, count do Unit(nil, header, true) end
end

local realFade = E.UIFrameFade
E.UIFrameFade = function(...) n.fades = n.fades + 1 return realFade(...) end
-- (What our own part writes: the writes made inside our hooks, by a count around ns.SetFrameAlpha.)
local ours, setOurs = 0, ns.SetFrameAlpha
ns.SetFrameAlpha = function(...) ours = ours + 1 return setOurs(...) end

local FPS, SECONDS = 60, 60
local function Run()
	n.writes, n.fades, ours = 0, 0, 0
	collectgarbage() collectgarbage("stop")
	local kb, at = collectgarbage("count"), clock()
	for f = 1, FPS * SECONDS do
		if f % (FPS * 5) == 0 then -- (every 5 s one unit in ten walks out of range or back)
			for i = 1, #units, 10 do units[i].inRange = not units[i].inRange end
		end
		for _, frame in ipairs(managers) do
			local tick = frame:GetScript("OnUpdate")
			if tick and frame._shown ~= false then tick(frame, 1 / FPS) end
		end
	end
	local ms = (clock() - at) * 1000
	kb = collectgarbage("count") - kb
	collectgarbage("restart")
	return { fades = n.fades / SECONDS, writes = n.writes / SECONDS, ours = ours / SECONDS, us = ms * 1000 / SECONDS,
		bytes = kb * 1024 / SECONDS }
end
local function Show(label, r)
	print(("%-34s %6.1f fades, %7.1f alpha writes (%6.1f ours), %7.0f us, %5.0f bytes, a second"):format(label, r.fades, r.writes,
		r.ours, r.us, r.bytes))
end
local function Fade(alpha)
	for _, entry in ipairs(ns.managed) do
		if entry.frame._elv then ns.SetEntryAlpha(entry, alpha) end
	end
end
local results = {}
for _, group in ipairs({ { "solo", 0 }, { "party of 5", 5 }, { "raid of 40", 35 } }) do
	if group[2] == 5 then Members(Unit("ElvUF_Party"), 5) end
	if group[2] == 35 then Members(Unit("ElvUF_Raid1"), 35) end
	ns.BuildManagedList()
	local held = 0
	for _, entry in ipairs(ns.managed) do if entry.frame._elv then held = held + 1 end end
	for _, state in ipairs({ { "shown", 1 }, { "faded", 0 } }) do
		Fade(state[2])
		local r = Run()
		Show(group[1] .. ", " .. state[1] .. " (" .. held .. " ours)", r)
		results[group[1] .. " " .. state[1]] = r
	end
end

-- (What makes the raid cheap: its members fade with the frame that holds them, so ElvUI reads its own alpha there.)
Check("a hidden raid starts hardly more fades than you alone",
	results["raid of 40 faded"].fades < results["solo faded"].fades * 1.5, results["raid of 40 faded"].fades)
Check("nothing faded: no fades started for nothing", results["solo shown"].fades < 1.5, results["solo shown"].fades)

-- One scan round's part.
local list
for i = 1, 10 do
	local name, value = debug.getupvalue(ns.AddScanner, i)
	if name == "scanners" then list = value end
end
local mine = {}
for _, fn in ipairs(list) do
	if debug.getinfo(fn, "S").source:find("Support/ElvUI.lua", 1, true) then mine[#mine + 1] = fn end
end
Check("our scanner found", #mine == 1, #mine)
local function Bench(label, fn, rounds)
	for _ = 1, 100 do fn() end
	local steps = 0
	debug.sethook(function() steps = steps + 1 end, "", 1)
	fn()
	debug.sethook()
	collectgarbage() collectgarbage("stop")
	local kb, at = collectgarbage("count"), clock()
	for _ = 1, rounds do fn() end
	local us, bytes = (clock() - at) * 1e6 / rounds, (collectgarbage("count") - kb) * 1024 / rounds
	collectgarbage("restart")
	print(("%-34s %7.2f us, %5.0f bytes, %5d Lua steps, a call"):format(label, us, bytes, steps))
	return bytes, steps
end
Bench("scanner, all claimed", mine[1], 2000)

-- The plates: an ElvUI plate's alpha set as a pass does, the same again and another each time.
local plate = { unitFrame = Unit("ElvNP_Test") }
plate.unitFrame.isNameplate = true
Bench("a plate's alpha, unchanged", function() ns.addonPlateAlpha(plate, 0.4) end, 20000)
local at = 0
Bench("a plate's alpha, another", function() at = at % 9 + 1 ns.addonPlateAlpha(plate, at / 10) end, 20000)
print(fails == 0 and "OK" or ("FAILED " .. fails))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
