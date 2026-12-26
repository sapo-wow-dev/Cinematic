-- A settings page whose build stops partway, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-lazy-page-fail.md):
--   python -I Tools/offline/run.py Tools/offline/lazypagefailmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/lazypagefailmatrix.lua --base <ref>
-- 2026-11-29, a GamepadXIV player: the game stopped the HUD and Nameplates
-- builds with "script ran too long" (the settings open, gamepad UI on). The
-- page was marked made before its build ran, so it stayed half made: its icons
-- ran ns.PickFramesIcon with panel nil (Options.lua:9401 then), PickPlatesIcon
-- called a local never set. (The gamepad UI's slowdown itself: lazyPages.OffNav,
-- 69e122db. This is the safety net for any page the game stops.)
-- Dimensions: the page (Action Bars, Nameplates: lines, UI/ShowKit.lua; Smart's
-- grid), how it's made (opened: at once, from its
-- OnShow; ahead: a few ms a frame, then opened), whether the build is stopped
-- partway (ns.PageBuildStep, at the start of each widget maker, raising on its
-- Nth call in the build), and whether another page (Tint: its
-- build sets an ns function) is made
-- while this build is open (inside it when opened; between its frames when
-- made ahead: a page opened while one is made ahead).
-- Each cell (a fresh load each: a page is made once a session), what the
-- player gets:
--   open:  opening the page: ok, or the error it throws, or "loop" (its OnShow
--          run again and again)
--   picks: its icons / tabs picked: ok or the error
--   note:  the line on the page that says to /reload: yes or no
--   calls: the ns functions the build set: "set" (made in full), "back" (all as
--          before the build: stopped partway and put back) or "half" (some set:
--          half made)
--   other: the other page's own ns functions after it all: kept or undone ("-": none made)
-- The rule: a build stopped partway leaves nothing half made (calls back, a
-- /reload note, no errors), and never undoes another page's.

local client = arg and arg[1] or "forever"
local Matrix = dofile("Tools/offline/matrix.lua")

local function Short(err)
	return (tostring(err):gsub("^.-([%w_]+%.lua:%d+:)", "%1"):sub(1, 70))
end

local function Load()
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	ns.ReportError = function() end -- (the stand-in's report of the stop: expected here)
	local clock = 0
	-- (Time moves 1 ms a call: a build made ahead stops at its budget and goes on next frame.)
	debugprofilestop = function() clock = clock + 1 return clock end -- luacheck: ignore 111 121 122
	return ns, wow
end
local function Waiting(ns, name)
	for _, entry in ipairs(ns.lazySettingsPages or {}) do
		if entry.name == name then return entry end
	end
end
local function Functions(ns)
	local copy = {}
	for k, v in pairs(ns) do
		if type(v) == "function" then copy[k] = v end
	end
	return copy
end
-- The keys whose function differs between two copies.
local function Diff(a, b)
	local keys = {}
	for k, v in pairs(b) do
		if a[k] ~= v then keys[#keys + 1] = k end
	end
	for k in pairs(a) do
		if b[k] == nil then keys[#keys + 1] = k end
	end
	return keys
end
-- The update loops started since before (the build's stepper), run once each.
local function Updates(wow)
	local before = {}
	for _, frame in ipairs(wow.frames) do
		local scripts = rawget(frame, "_scripts")
		before[frame] = scripts and scripts.OnUpdate or false
	end
	return function()
		for _, frame in ipairs(wow.frames) do
			local scripts = rawget(frame, "_scripts")
			local fn = scripts and scripts.OnUpdate
			if fn and before[frame] ~= fn then pcall(fn, frame, 0.016) end
		end
	end
end

Matrix.Run({
	name = "lazypage-fail",
	fixed = { client = client },
	dims = {
		{ "page", { "HUD:bars", "Nameplates", "Nameplate Marks" } },
		{ "made", { "opened", "ahead" } },
		{ "stop", { "none", "partway" } },
		{ "other", { "none", "during" } },
	},
	cell = function(c)
		local ns, wow = Load()
		local entry, other = Waiting(ns, c.page), Waiting(ns, "Tint")
		if not (entry and other) then return "no page" end
		if entry.made or other.made then return "made at login" end
		local canvas = entry.canvas
		-- (The OnShow, hooked as the game and the gamepad UI hook it: a loop shows as many runs.)
		local runs = 0
		local first = canvas:GetScript("OnShow")
		canvas:SetScript("OnShow", function(self, ...)
			runs = runs + 1
			if runs > 50 then error("C stack overflow (offline stand-in)") end
			return first(self, ...)
		end)
		local function Open()
			runs = 0
			canvas:Show()
			local ok, err = pcall(canvas:GetScript("OnShow"), canvas)
			if not ok then return "error " .. Short(err) end
			return runs > 1 and "loop" or "ok"
		end

		-- The stop, and the other page made while the build is open.
		local before = Functions(ns) -- (before the stand-in step below: it's put back at the end)
		local realStep = ns.PageBuildStep
		local calls, inTarget, otherMade = 0, false, nil
		local beforeOther, afterOther
		local function MakeOther()
			if c.other ~= "during" or otherMade then return end
			otherMade = true
			beforeOther = Functions(ns)
			local was = inTarget
			inTarget = false
			other.Make("lazypagefailmatrix")
			inTarget = was
			afterOther = Functions(ns)
		end
		ns.PageBuildStep = function(...)
			local mine = inTarget or (entry.job and coroutine.running() == entry.job.co)
			if mine then
				calls = calls + 1
				if c.made == "opened" and calls == 4 then MakeOther() end
				if c.stop == "partway" and calls == 12 then error("script ran too long (offline stand-in)") end
			end
			return realStep(...)
		end

		local open
		if c.made == "opened" then
			inTarget = true
			open = Open()
			inTarget = false
		else
			local Tick = Updates(wow)
			entry.Make("ahead (lazypagefailmatrix)", true)
			if not entry.job then return "no job" end
			for i = 1, 20000 do
				if coroutine.status(entry.job.co) == "dead" then break end
				Tick()
				if i == 1 then MakeOther() end
			end
			if coroutine.status(entry.job.co) ~= "dead" then return "never ended" end
			open = Open()
		end
		ns.PageBuildStep = realStep
		if c.stop == "partway" and calls < 12 then return "stop never reached (" .. calls .. " steps)" end
		if c.other == "during" and not otherMade then return "other never made" end

		-- Its icons / tabs.
		local picks = "ok"
		for _, tab in ipairs(canvas.hubTabs or {}) do
			if tab.onSelect then
				local ok, err = pcall(tab.onSelect)
				if not ok and picks == "ok" then picks = "error " .. Short(err) end
			end
		end
		local note = canvas.buildFailedNote and canvas.buildFailedNote:IsShown() and "yes" or "no"

		local now = Functions(ns)
		local otherKeys = {}
		if afterOther then
			for _, k in ipairs(Diff(beforeOther, afterOther)) do otherKeys[k] = true end
		end
		local mineSet = {}
		for _, k in ipairs(Diff(before, now)) do
			if not otherKeys[k] then mineSet[#mineSet + 1] = k end
		end
		table.sort(mineSet)
		local callsOut = #mineSet == 0 and "back" or (c.stop == "none" and "set"
			or ("half (" .. table.concat(mineSet, ",", 1, math.min(3, #mineSet)) .. ")"))
		local otherOut = "-"
		if afterOther then
			otherOut = "kept"
			for k in pairs(otherKeys) do
				if now[k] ~= afterOther[k] then otherOut = "undone" end
			end
			if not next(otherKeys) then otherOut = "sets none" end
		end
		return ("open=%s picks=%s note=%s calls=%s other=%s"):format(open, picks, note, callsOut, otherOut)
	end,
	pins = {
		-- (Made in full: as before, its calls set, no note.)
		{ "stop=none page=Nameplate Marks", "open=ok picks=ok note=no calls=set other=-" },
		{ "stop=none page=Nameplate Marks other=during", "open=ok picks=ok note=no calls=set other=kept" },
		-- (The pages of lines set no ns functions: nothing to put back.)
		{ "stop=none page=HUD:bars", "open=ok picks=ok note=no calls=back other=-" },
		{ "stop=none page=HUD:bars other=during", "open=ok picks=ok note=no calls=back other=kept" },
		{ "stop=none page=Nameplates", "open=ok picks=ok note=no calls=back other=-" },
		{ "stop=none page=Nameplates other=during", "open=ok picks=ok note=no calls=back other=kept" },
		-- (Stopped partway: put back, the /reload note, nothing throws; the other page kept.)
		{ "stop=partway", "open=ok picks=ok note=yes calls=back other=-" },
		{ "stop=partway other=during", "open=ok picks=ok note=yes calls=back other=kept" },
	},
})
