-- /cine debug tintswitches (Dev/TintSwitchesTest.lua) itself, in pretend time in the Menu Lab's window: the tint pages
-- and Atmosphere's rows clicked, the tint drawn by Tint.lua as Core.lua asks for it, before the game sees it.
--   python -I Tools/offline/run.py Tools/offline/tintswitcheskit.lua [client] [language]
-- luacheck: ignore 111 112 113 121 122 211 212 431
local client = arg and arg[1] or ...
client = client and client ~= "" and client or "forever"
local lang = arg and arg[2]
local fails = 0
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local warned = #wow.warnings
	-- (A scroll moves what it holds, as in the game: the lab only notes it.)
	wow.Methods.SetVerticalScroll = function(self, value)
		self._scrollY = value
		local child = self:GetScrollChild()
		if child then child:SetPoint("TOPLEFT", self, "TOPLEFT", 0, value) end
	end
	local now, timers = 1000, {}
	GetTime = function() return now end
	debugprofilestop = function() return os.clock() * 1000 end
	GetCursorPosition = function() return 500, 500 end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
		timers[#timers + 1] = t
		return t
	end
	Screenshot = function() end
	StaticPopup_Visible, StaticPopup_Hide = function() end, function() end
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	local cine = true
	ns.IsCineModeOn = function() return cine end
	ns.lastCinematic = true
	rawset(_G, "Cinematic_ToggleCineMode", function() cine = not cine ns.lastCinematic = cine end)
	ns.RowOnNow = function() return true end
	local KEYS = { "tintPage", "tintStyle", "tintColorOn", "outsideCineTint", "outsideCineZones", "outsideCineTintColor", "tintPreset" }
	local was = {}
	for _, key in ipairs(KEYS) do was[key] = ns.db[key] end
	-- A page off and on again is as long as it was, however often it's refreshed while off (a scrollbar with nothing to
	-- scroll, qf8e4's shot 2026-12-26: the off page's cover hangs from the page's bottom and was counted in its length).
	for page, key in pairs({ Tint = "tintPage", ["Tint Zones"] = "tintStyle", ["Tint Style"] = "tintColorOn" }) do
		local canvas, kept = ns.settingsCanvases[page], ns.db[key]
		ns.OpenOptions(page)
		ns.db[key] = true
		for _ = 1, 3 do ns.lowHealthKit.Refresh() Flush(SettingsPanel, 0.05) end
		local before = canvas.content:GetHeight()
		ns.db[key] = false
		for _ = 1, 6 do ns.lowHealthKit.Refresh() Flush(SettingsPanel, 0.05) end
		ns.db[key] = true
		ns.lowHealthKit.Refresh()
		local after = canvas.content:GetHeight()
		print(("%s %s: %.0f long, off and on again %.0f"):format(before > 100 and math.abs(after - before) < 1 and "PASS" or "FAIL",
			page, before, after))
		if not (before > 100 and math.abs(after - before) < 1) then fails = fails + 1 end
		ns.db[key] = kept
		ns.lowHealthKit.Refresh()
	end
	ns.HandleSlash("debug tintswitches")
	local log, done
	for _ = 1, 8000 do
		now = now + 0.05
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.off then table.remove(timers, i)
			elseif t.at <= now then
				if t.every then t.at = now + t.every else table.remove(timers, i) end
				t.fn(t)
			end
		end
		ns.settingsStamp = (ns.settingsStamp or 0) + 1 -- (the kit and the clicks write settings: Core's bump is not run)
		ns.effectWanted.tint = ns.TintAsked(cine)
		ns.UpdateTint(ns.effectWanted.tint, 0.05, false, false)
		Flush(SettingsPanel, 0.05)
		log = CinematicDB.tintSwitchesTestLog
		for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
		if done then break end
	end
	for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 200)) end
	if not (done and done:find(" 0 fail", 1, true)) then fails = fails + 1 print("FAIL " .. tostring(done)) end
	for _, key in ipairs(KEYS) do
		if ns.db[key] ~= was[key] then fails = fails + 1 print("FAIL not put back: " .. key) end
	end
	for i = warned + 1, #wow.warnings do fails = fails + 1 print("FAIL warning: " .. wow.warnings[i]) end
	print((fails == 0 and "PASS" or "FAIL") .. " tintswitcheskit " .. client)
end
local out = "Tools/style-lab/out/tintswitcheskit-" .. client .. ".json"
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=tint,on=visualEffects,on=tintPage" .. (lang and ",lang=" .. lang or ""))
os.remove(out)
if fails > 0 then os.exit(1) end
