-- /cine debug lazypagefail: a settings page whose build the game stops partway
-- is put back, not left half made (ledger Tools/tests/lazy-page-fail.md, fix
-- card Tools/audits/2026-12-11-lazy-page-fail.md, offline
-- Tools/offline/lazypagefailmatrix.lua). Hands off.
-- The stop is a raise from ns.PageBuildStep (at the start of each widget
-- maker) on its 30th call in that page's build, as offline; the report of it
-- is counted here, not logged as an error. Two pages not made yet: one made at
-- once with the settings open and the gamepad UI on (the player's case,
-- 2026-11-29), one made ahead (a few ms a frame), each then shown. Both stay
-- unusable till the /reload at the end (the queue's Reload button).
local _, ns = ...
if not ns.TestKit then return end

-- (Pages with icons or tabs that read their body's locals, the ones the fix guards.)
local PREFER = { "HUD", "Nameplates", "Nameplate Style", "Advanced Frames", "Style Themes", "Style General",
	"Addon Links", "Scenes" }

local function Waiting(name)
	for _, entry in ipairs(ns.lazySettingsPages or {}) do
		if entry.name == name and not entry.made then return entry end
	end
end
local function Functions()
	local copy = {}
	for k, v in pairs(ns) do
		if type(v) == "function" then copy[k] = v end
	end
	return copy
end
local function Changed(before)
	local keys = {}
	for k, v in pairs(ns) do
		if type(v) == "function" and before[k] ~= v then keys[#keys + 1] = k end
	end
	for k in pairs(before) do
		if ns[k] == nil then keys[#keys + 1] = k end
	end
	table.sort(keys)
	return keys
end

local picked = {}
-- The stop and the report count, around one page's build.
local function Armed(entry, ahead)
	local realStep, realReport = ns.PageBuildStep, ns.ReportError
	local state = { calls = 0, reports = 0, inTarget = not ahead }
	ns.PageBuildStep = function(...)
		local job = entry.job
		if state.inTarget or (ahead and job and coroutine.running() == job.co) then
			state.calls = state.calls + 1
			if state.calls == 30 then error("script ran too long (lazypagefail test stand-in)") end
		end
		return realStep(...)
	end
	ns.ReportError = function(err, ...)
		if tostring(err):find("lazypagefail test stand-in", 1, true) then
			state.reports = state.reports + 1
			return
		end
		return realReport(err, ...)
	end
	function state.Disarm()
		ns.PageBuildStep, ns.ReportError = realStep, realReport
	end
	return state
end

-- What the player gets once it's stopped: calls back, note, icons quiet; then the page shown.
local function Judge(r, entry, state, before, label)
	r:Verdict(state.calls >= 30, ("%s: its build stopped partway (%d steps)"):format(label, state.calls))
	r:Verdict(state.reports == 1, ("%s: the stop reported once (%d)"):format(label, state.reports))
	r:Verdict(entry.failed == true, label .. ": marked as stopped")
	local changed = Changed(before)
	r:Verdict(#changed == 0, ("%s: every ns function it set is back as before%s"):format(label,
		#changed > 0 and (" (still changed: " .. table.concat(changed, ", ", 1, math.min(6, #changed)) .. ")") or ""))
	local again = entry.Make("lazypagefail test, asked again")
	r:Verdict(again == false, label .. ": asked again, it says it isn't usable (not made again)")
	local note = entry.canvas.buildFailedNote
	r:Fields(label .. " note", {
		shown = function() return note and note:IsShown() end,
		text = function() return note and note:GetText() end,
	})
	r:Verdict(note and note:IsShown() and true or false, label .. ": the /reload note is on the page")
	local errs = {}
	for i, tab in ipairs(entry.canvas.hubTabs or {}) do
		if tab.onSelect then
			local ok, err = pcall(tab.onSelect)
			if not ok then errs[#errs + 1] = ("%d %s: %s"):format(i, tostring(tab.name), tostring(err)) end
		end
	end
	if entry.name == "HUD" and ns.OpenFramesSection then
		local ok, err = pcall(ns.OpenFramesSection, "target")
		if not ok then errs[#errs + 1] = "OpenFramesSection: " .. tostring(err) end
	end
	r:Verdict(#errs == 0, ("%s: its icons and tabs picked: no error%s"):format(label,
		#errs > 0 and (" (" .. table.concat(errs, "; ") .. ")") or ""))
end
-- Shown in the settings: the note where the player reads it, opened by name.
-- Only with the gamepad UI off (lazypagenote): with it on, Forever puts the old
-- page back, the window open or shut first (rule forever.gamepad.opentocategory-
-- bounces-back; q199a and qd02d 2026-12-11: both pages never shown).
local OPEN_AS = { HUD = "Standard Frames" }
local function Shown(r, name)
	local entry
	for _, each in ipairs(ns.lazySettingsPages or {}) do
		if each.name == name then entry = each end
	end
	if not (entry and entry.failed) then r:Skip(tostring(name) .. ": not stopped in this run") return end
	ns.TestKit.CloseSettings()
	r:Sleep(1)
	-- (The HUD page's lazy name isn't its page name: RegisterSubpage's "Standard Frames".)
	ns.OpenOptions(OPEN_AS[name] or name)
	-- (Shown at first and then put back, or never: which one, if it fails again.)
	r:Sleep(0.1)
	r:Log(("%s: visible 0.1 s after the open: %s"):format(name, tostring(entry.canvas:IsVisible())))
	local waited = 0
	while not entry.canvas:IsVisible() and waited < 5 do
		r:Sleep(0.5)
		waited = waited + 0.5
	end
	r:Log(("%s: visible after %.1f s: %s; settings open: %s"):format(name, waited,
		tostring(entry.canvas:IsVisible()), tostring(_G.SettingsPanel and _G.SettingsPanel:IsShown())))
	r:Verdict(entry.canvas:IsVisible() and true or false, name .. ": the page opens by name, settings closed first")
	local note = entry.canvas.buildFailedNote
	if note and entry.canvas:IsVisible() then
		r:Verdict(note:IsVisible() and true or false, name .. ": the note shows on the open page")
		local hits = r:Overlaps(note, entry.canvas)
		r:Verdict(#hits == 0, ("%s: the note covers nothing on the page%s"):format(name,
			#hits > 0 and (" (" .. table.concat(hits, "; ") .. ")") or ""))
	end
	r:Shot(name .. ": the page put back, the /reload note on it", { behind = _G.SettingsPanel })
end

ns.TestKit.Define({
	name = "lazypagefail",
	key = "lazyPageFailTest",
	title = "Settings page stopped partway",
	about = "a settings page whose build stops partway is put back: its calls as before, a /reload note, no errors"
		.. " from its icons. Hands off; the two pages it stops stay unusable till the /reload at the end",
	gamepad = true,
	files = { "Options.lua", "UI/FrameLinks.lua", "Style/GeneralStyle.lua" },
	context = function()
		local waiting = {}
		for _, name in ipairs(PREFER) do
			if Waiting(name) then waiting[#waiting + 1] = name end
		end
		return "pages not made yet (of the guarded ones): " .. (#waiting > 0 and table.concat(waiting, ", ") or "none")
	end,
	steps = {
		{ key = "pick", title = "two pages not made yet (hands off)",
			proven = "lazypagefail runs 1-2 (q199a, qd02d): HUD, Nameplates picked", run = function(r)
			picked = {}
			for _, name in ipairs(PREFER) do
				if Waiting(name) then picked[#picked + 1] = name end
				if #picked == 2 then break end
			end
			r:Log("picked: " .. (#picked > 0 and table.concat(picked, ", ") or "none"))
			r:Verdict(#picked == 2, "two guarded pages still waiting to be made (a /reload makes them wait again)")
		end },
		{ key = "opened", title = "made at once, settings open, stopped partway (hands off)", seconds = 15,
			proven = "lazypagefail runs 1-2 (q199a, qd02d): HUD put back, 0 errors", run = function(r)
			local entry = picked[1] and Waiting(picked[1])
			if not entry then r:Skip("no page picked in step pick") return end
			if InCombatLockdown() then r:Skip("in a fight: the settings can't open") return end
			if not (_G.SettingsPanel and _G.SettingsPanel:IsShown()) then ns.OpenOptions("Profiles") end
			r:Sleep(1)
			local nav = rawget(_G, "SmartNavigation")
			local panels = type(nav) == "table" and rawget(nav, "activePanels")
			r:Log(("settings open: %s, gamepad navigation panels active: %d"):format(
				tostring(_G.SettingsPanel and _G.SettingsPanel:IsShown()), type(panels) == "table" and #panels or 0))
			local before = Functions()
			local state = Armed(entry, false)
			local ok, made = pcall(entry.Make, "lazypagefail test, made at once")
			state.Disarm()
			r:Verdict(ok, "Make itself threw nothing" .. (ok and "" or (": " .. tostring(made))))
			r:Verdict(made == false, ("Make says the page isn't usable (%s)"):format(tostring(made)))
			Judge(r, entry, state, before, picked[1])
		end },
		{ key = "ahead", title = "made ahead, stopped partway (hands off)", seconds = 30,
			proven = "lazypagefail runs 1-2 (q199a, qd02d): Nameplates put back, 0 errors", run = function(r)
			local entry = picked[2] and Waiting(picked[2])
			if not entry then r:Skip("no second page picked in step pick") return end
			ns.TestKit.CloseSettings()
			r:Sleep(1)
			local before = Functions()
			local state = Armed(entry, true)
			entry.Make("lazypagefail test, ahead", true)
			local job = entry.job
			if not job then
				state.Disarm()
				r:Fail("made ahead: no job started")
				return
			end
			r:WaitFor("Making " .. picked[2] .. " a few ms a frame", { handsOff = true,
				check = function() return coroutine.status(job.co) == "dead" end })
			state.Disarm()
			r:Log(("made ahead over %d frames, %d ms of work"):format(job.steps or 0, job.work or 0))
			Judge(r, entry, state, before, picked[2])
		end },
		{ key = "cost", title = "what a build's snapshot costs (hands off)",
			proven = "lazypagefail run 1 (q199a): 0.72 ms a build, 3,980 ns keys", run = function(r)
			-- (The same work as lazyPages.Snapshot's: ns copied into a kept table,
			-- then that table checked against ns. Twenty times, the mean.)
			local keys, n = {}, 0
			for _ in pairs(ns) do n = n + 1 end
			local started = debugprofilestop()
			for _ = 1, 20 do
				for k, v in pairs(ns) do keys[k] = v end
				for k in pairs(keys) do
					if ns[k] == nil then keys[k] = nil end
				end
			end
			local ms = (debugprofilestop() - started) / 20
			r:Log(("snapshot: %d ns keys, %.2f ms a build (two walks)"):format(n, ms))
			r:Verdict(ms < 16, ("a build's snapshot takes under a frame (%.2f ms)"):format(ms))
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
	},
})

-- The /reload note on the page, as the player sees it (Q2): the gamepad UI off,
-- where a page opens by name (see Shown). Two pages stopped at once again (the
-- stop itself proven by lazypagefail, gamepad UI on), then each opened.
ns.TestKit.Define({
	name = "lazypagenote",
	key = "lazyPageNoteTest",
	title = "Settings page stopped partway: its note",
	about = "two settings pages stopped partway, each opened: the /reload note on it, covering nothing."
		.. " Hands off; the pages stay unusable till the /reload at the end",
	gamepad = false,
	files = { "Options.lua" },
	steps = {
		{ key = "stop", title = "two pages stopped partway (hands off)",
			proven = "lazypagenote run 1 (q575b): HUD, Nameplates stopped", run = function(r)
			picked = {}
			for _, name in ipairs(PREFER) do
				local entry = Waiting(name)
				if entry and #picked < 2 then
					local state = Armed(entry, false)
					local ok, made = pcall(entry.Make, "lazypagenote test")
					state.Disarm()
					r:Verdict(ok and made == false and entry.failed == true,
						("%s: stopped partway and put back (%s, %d steps)"):format(name, tostring(made), state.calls))
					picked[#picked + 1] = name
				end
			end
			r:Verdict(#picked == 2, "two guarded pages stopped (a /reload makes them wait again)")
		end },
		{ key = "shown", title = "each stopped page opened, its /reload note on it (hands off)", seconds = 30,
			proven = "lazypagenote run 1 (q575b): note mid-page, covers nothing, shots",
			run = function(r)
			if InCombatLockdown() then r:Skip("in a fight: the settings can't open") return end
			for _, name in ipairs(picked) do Shown(r, name) end
			ns.TestKit.CloseSettings()
		end },
	},
})
