-- /cine debug profileparts (Dev/ProfilePartsTest.lua) on the stand-in, Classic Era
-- (the old window's only client now), with pretend time: step 1 up to your click on Reload UI (the
-- stand-in can't reload: the reloads' states are Tools/offline/modules.lua's
-- on / off / back runs), its verdicts as the code has it, the box the Load
-- boxes' own, its place where the game puts it; then stopped, and your
-- profile and Load boxes put back.
--   python -I Tools/offline/run.py Tools/offline/profileparts.lua
-- Exit 1 on any problem.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

-- (WoW Forever and retail: the new welcome window since 2026-12-08, no shelf or
-- profile cards: welcomeforever.lua. Classic Era keeps the old one: the
-- Forever stand-in on game 11507.)
for _, client in ipairs({ "era" }) do
	print("== " .. client)
	local ns, wow = dofile("Tools/offline/load.lua")(client == "era" and "forever" or client, "CinematicDev.toc",
		function()
			-- (A fresh install with Load Quality of Life ticked: a new install starts
			-- without it since 2026-12-09, Modules.lua's OFF_FOR_NEW, as check.lua.
			-- Its wheels and Keyboard Map are parts the profiles switch.)
			rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
			if client == "era" then rawset(_G, "GetBuildInfo", function() return "1.15.7", "0", "", 11507 end) end
		end)
	-- (What a profile switch reads that the stand-in hasn't: Edit Mode's
	-- layouts, the chat bubbles, a frame's layer.)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	wow.Methods.SetFrameStrata = function(self, strata) rawset(self, "_strata", strata) end
	wow.Methods.GetFrameStrata = function(self) return rawget(self, "_strata") or "MEDIUM" end
	wow.Methods.Click = function(self, button)
		local fn = self:GetScript("OnClick")
		if fn then fn(self, button or "LeftButton") end
	end
	local now = 100
	local timers = {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do due[i].fn() end
		end
	end
	Screenshot = function() end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	-- The game's popups, as far as the test reads them: shown by name, with text.
	local popups = {}
	StaticPopup_Show = function(which, text)
		local f = CreateFrame("Frame", "StaticPopupStandIn" .. which, UIParent)
		f.which = which
		local info = StaticPopupDialogs[which]
		local fs = f:CreateFontString()
		fs:SetText(text)
		f.text = fs
		-- (The game's first box's spot; the stand-in keeps no points.)
		rawset(f, "GetPoint", function() return "TOP", UIParent, "TOP", 0, -135 end)
		rawset(f, "_strata", "DIALOG")
		f:Show()
		if info and info.OnShow then info.OnShow(f) end
		popups[which] = f
		return f
	end
	StaticPopup_Hide = function(which)
		local f = popups[which]
		if f then
			popups[which] = nil
			local info = StaticPopupDialogs[which]
			if info and info.OnHide then info.OnHide(f) end
			f:Hide()
		end
	end
	StaticPopup_FindVisible = function(which) return popups[which] end

	ns.db.profileChosen = true
	local startProfile = ns.ActiveProfile()
	ns.HandleSlash("debug profileparts")
	Advance(5)
	local log = CinematicDB.profilePartsTestLog
	Check("waits for your click on Reload UI", Has(log, "asked: Click Reload UI in the game's box") ~= nil)
	Check("the rest saved for after the reload", CinematicDB.profilePartsTestResume
		and CinematicDB.profilePartsTestResume.steps == "3 4", CinematicDB.profilePartsTestResume
		and CinematicDB.profilePartsTestResume.steps)
	for _, line in ipairs(log or {}) do
		-- (Edges: the stand-in's frames have no size.)
		if line:find("verdict FAIL") and not line:find("not on the welcome window", 1, true)
			and not line:find("moved under the box", 1, true)
			and not line:find("the words inside the box", 1, true) then
			Check("verdict", false, line)
		end
	end
	Check("both wanted out", Has(log, "PASS pick: Auto%-Hide UI: visions left out") and Has(log, "PASS pick: Auto%-Hide UI: cameras left out"))
	Check("the Load boxes' box, its words", Has(log, "PASS pick: Auto%-Hide UI: says") ~= nil, Has(log, ": says"))
	Check("at the game's spot", Has(log, "PASS pick: Auto%-Hide UI: at the game's spot") ~= nil)
	-- (One short line, the parts by name: the user, 2026-11-22.)
	local words = ns.MODULE_KEYS.atmosphere and "Visions, Cameras, Style, Atmosphere" or "Visions, Cameras, Style"
	-- (Quality of Life too where it's loaded to start with: one client has it
	-- left out already.)
	Check("the words: one list", not ns.MODULE_KEYS.style
		or Has(log, 'why="Reload now to unload ' .. words .. '"') ~= nil
		or Has(log, 'why="Reload now to unload ' .. words .. ', Quality of Life"') ~= nil,
		Has(log, 'fields Auto%-Hide UI box'))
	-- (The box itself: one plain sentence, the user 2026-12-08.)
	Check("the box: the plain sentence",
		Has(log, 'text="Cinematic needs a reload for some changes to take effect."') ~= nil,
		Has(log, 'fields Auto%-Hide UI box'))
	Check("only one box up", popups.CINEMATIC_LOAD_PARTS ~= nil and popups.CINEMATIC_PROFILE_PARTS == nil)
	ns.HandleSlash("debug profileparts") -- (typed again: stopped, put back)
	Check("stopped", Has(CinematicDB.profilePartsTestLog, "STOPPED: ") ~= nil)
	Check("profile put back", ns.ActiveProfile() == startProfile, ns.ActiveProfile())
	Check("Load boxes put back", ns.ModuleWanted("visions") and ns.ModuleWanted("cameras")
		and CinematicDB.moduleDefaults == nil)
	Check("no box left up", next(popups) == nil)
	CinematicDB.profilePartsTestResume = nil

	-- Visions left out at the start (run 2 in game): step 1 ticks both and
	-- shows the box saying load it, then waits on your click; the rest after.
	local realLoaded = ns.ModuleLoaded
	ns.ModuleLoaded = function(part) if part == "visions" then return false end return realLoaded(part) end
	ns.HandleSlash("debug profileparts")
	Advance(5)
	log = CinematicDB.profilePartsTestLog
	Check("left out at the start: says so", Has(log, "left out at the start: visions") ~= nil)
	Check("left out at the start: the box says load Visions", Has(log, "PASS ready: Loading them: says Reload now to load  %+ Visions") ~= nil,
		Has(log, ": says"))
	Check("left out at the start: waits on Reload UI, then every step", Has(log, "asked: Click Reload UI") ~= nil
		and CinematicDB.profilePartsTestResume and CinematicDB.profilePartsTestResume.steps == "2 3 4",
		CinematicDB.profilePartsTestResume and CinematicDB.profilePartsTestResume.steps)
	ns.HandleSlash("debug profileparts")
	ns.ModuleLoaded = realLoaded
	CinematicDB.profilePartsTestResume = nil
	-- No box up (nothing changed): no wait, a FAIL, on to the end.
	local realAsk = ns.AskModulesReload
	ns.AskModulesReload = function() end
	ns.ModuleLoaded = function(part) if part == "visions" then return false end return realLoaded(part) end
	ns.HandleSlash("debug profileparts 1")
	Advance(5)
	log = CinematicDB.profilePartsTestLog
	Check("no box: no wait on Reload UI", Has(log, "asked: Click Reload UI") == nil and Has(log, "FAIL ready: no Reload box up") ~= nil
		and Has(log, "DONE: ") ~= nil, Has(log, "DONE: "))
	ns.ModuleLoaded, ns.AskModulesReload = realLoaded, realAsk
	for _, part in ipairs({ "visions", "cameras" }) do ns.SetModuleWanted(part, true) end

	-- The welcome window stays put under the game's boxes (Welcome.lua): one
	-- layer under theirs (DIALOG), so a box draws over it, and nothing moves it.
	ns.ShowWelcome()
	local w = rawget(_G, "CinematicWelcome")
	Check("welcome window one layer under the game's boxes", w:GetFrameStrata() == "HIGH", w:GetFrameStrata())
	Check("nothing moves it under a box", rawget(w, "KeepUnderBoxes") == nil)
	w:Hide()

	-- Step 5 alone: Auto-Hide UI and Blank Slate turn every wheel and the
	-- Keyboard Map off, Balanced too (Quality of life off in every profile
	-- since 400907d7); nothing to click, done, put back.
	CinematicDB.profilePartsTestResume = nil
	-- (The Keyboard Map built: no keys bound, no stances.)
	GetNumShapeshiftForms = function() return 0 end
	GetBindingAction = function() return "" end
	GetBindingKey = function() return nil end
	-- (The wheels' "cineoff", kept: the stand-in's attributes read nil.)
	wow.Methods.SetAttribute = function(self, key, value)
		local attrs = rawget(self, "_attrs") or {}
		rawset(self, "_attrs", attrs)
		attrs[key] = value
	end
	wow.Methods.GetAttribute = function(self, key)
		local attrs = rawget(self, "_attrs")
		return attrs and attrs[key]
	end
	local before = ns.ActiveProfile()
	ns.HandleSlash("debug profileparts 5")
	Advance(10)
	log = CinematicDB.profilePartsTestLog
	for _, line in ipairs(log or {}) do
		if line:find("verdict FAIL") then Check("step 5 verdict", false, line) end
	end
	for _, what in ipairs({ "Auto%-Hide UI: all 8 off", "Blank Slate: all 8 off", "Balanced: all 8 off",
		"Auto%-Hide UI: Your wheels link reads off", "Blank Slate: Keyboard Map link reads off",
		"Auto%-Hide UI: the open Keyboard Map closed", "Blank Slate: the Keyboard Map won't open" }) do
		Check("step 5: " .. what:gsub("%%", ""), Has(log, "PASS offswitches: " .. what) ~= nil)
	end
	Check("step 5: done, nothing to click", Has(log, "DONE: ") ~= nil and Has(log, "asked: ") == nil, Has(log, "DONE: "))
	Check("step 5: profile put back", ns.ActiveProfile() == before, ns.ActiveProfile())
	Check("step 5: no box left up", next(popups) == nil)
end
print(fails == 0 and "profileparts: all ok" or ("profileparts: " .. fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
