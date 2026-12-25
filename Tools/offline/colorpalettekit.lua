-- /cine debug gradtest palettepop palettepage (Dev/GradientTest.lua) itself, in pretend time in the Menu Lab's window:
-- both places the color palette opens, on the real pages, before the game sees it.
--   python -I Tools/offline/run.py Tools/offline/colorpalettekit.lua [client] [language]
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
	ns.IsCineModeOn = function() return false end
	local was = { ns.db.bubblesBack, ns.db.bubblesBackR, ns.db.colorRecent }
	ns.HandleSlash("debug gradtest palettepop palettepage")
	local log, done
	for _ = 1, 4000 do
		now = now + 0.05
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.off then table.remove(timers, i)
			elseif t.at <= now then
				if t.every then t.at = now + t.every else table.remove(timers, i) end
				t.fn(t)
			end
		end
		Flush(SettingsPanel, 0.05)
		log = CinematicDB.gradientTestLog
		for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
		if done then break end
	end
	for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 200)) end
	if not (done and done:find(" 0 fail", 1, true)) then fails = fails + 1 print("FAIL " .. tostring(done)) end
	if ns.db.bubblesBack ~= was[1] or ns.db.bubblesBackR ~= was[2] or ns.db.colorRecent ~= was[3] then
		fails = fails + 1
		print("FAIL your settings weren't put back")
	end
	for i = warned + 1, #wow.warnings do fails = fails + 1 print("FAIL warning: " .. wow.warnings[i]) end
	print((fails == 0 and "PASS" or "FAIL") .. " colorpalettekit " .. client)
end
local out = "Tools/style-lab/out/colorpalettekit-" .. client .. ".json"
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=bubble style,on=styleGeneral,on=bubblesStyle" .. (lang and ",lang=" .. lang or ""))
os.remove(out)
if fails > 0 then os.exit(1) end
