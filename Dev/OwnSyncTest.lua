-- /cine debug ownsync: where the every-frame own-alpha sync earns its cost,
-- with EllesmereUI loaded (a player's profile, 2026-12-23: Cinematic at 4x
-- his other addons' CPU; ns.syncEveryFrame, Support/EllesmereUI.lua, runs
-- ns.SyncOwnAlphas each frame, and EllesmereUI calls it itself from its
-- visibility updater and edge callbacks). Plan: Tools/tests/ownsync.md.
-- It records the profiler (quiet, not deep) twice, CineMode on, and reads the
-- own-sync counts out of it (Frames.lua, ns.profiling only):
--   own sync runs (every-frame check | callback)
--   own sync found a change (every-frame check | callback): <frame>
-- A change found by the every-frame check is one no callback told us of:
-- those frames are the ones to hook directly. Steps:
--   1 setup   EllesmereUI up, the sync every frame, how many frames on its list
--   2 idle    60 s, hands off: standing still
--   3 active  60 s, you change target and walk about (out of a fight)
--   4 deep    60 s deep: the 25 biggest functions (what the rest of the tick is)
--   5 events  deep windows: CineMode off and on by itself, then you pull one mob
-- Reads the counts only (the ms are in /cine profiler's own recording).
-- Into CinematicDB.ownSyncTestLog. Dev copy only.
local _, ns = ...

local Steps = ns.TestSteps
local SECONDS = 60

-- The own-sync counts of the recording that just ended: totals by name.
local function OwnSyncCounts()
	local summary = ns.lastProfile
	local found = {}
	if not summary then return found, 0 end
	local frames = summary.fps * summary.seconds
	for name, perFrame in pairs(summary.counts or {}) do
		if name:find("^own sync") or name:find("^scan ") then found[name] = math.floor(perFrame * frames + 0.5) end
	end
	return found, frames
end

local Report
local report = {} -- (what the last Report found: scanMs)

local function Record(r, label, deep)
	if ns.IsProfiling() then
		return r:Fail("a recording is already running: stop it (Profiler page) and run this again")
	end
	local ok = ns.StartProfile(SECONDS, true, deep and true or false)
	if not ok then return r:Fail("the profiler would not start") end
	local function Done() return not ns.IsProfiling() and "done" end
	if label ~= "active" then
		r:WaitFor(nil, { handsOff = true, check = Done })
	else
		r:WaitFor(nil, { check = Done })
	end
	Report(r, label, deep)
end

-- What the recording that just ended holds: the biggest sections, the own-sync
-- counts, and (deep) the own-sync functions by name plus the 25 biggest of
-- every ns function, so "what is the rest of the Update tick" has an answer.
function Report(r, label, deep)
	local counts, frames = OwnSyncCounts()
	local summary = ns.lastProfile
	r:Log(("%s: %.0f frames in %.1f s (%.1f fps), Cinematic measured %.3f ms a frame"):format(label, frames,
		summary and summary.seconds or 0, summary and summary.fps or 0, summary and summary.total or 0))
	-- (The biggest sections, to see where the sync sits among them.)
	local rows = {}
	for _, row in ipairs(summary and summary.sections or {}) do rows[#rows + 1] = row end
	table.sort(rows, function(a, b) return a.ms > b.ms end)
	for i = 1, math.min(8, #rows) do
		r:Log(("%s: section %s %.4f ms a frame, %.2f calls a frame"):format(label, rows[i].name, rows[i].ms, rows[i].calls))
	end
	local names = {}
	for name in pairs(counts) do names[#names + 1] = name end
	table.sort(names, function(a, b) return counts[a] > counts[b] end)
	for _, name in ipairs(names) do
		r:Log(("%s: %s = %d"):format(label, name, counts[name]))
	end
	-- (Run 8: the rescan's parts, in the game. Each part's time in ms over the window, a run's
	-- ms, and its share, biggest first.)
	local parts, partTotal = {}, 0
	for name, us in pairs(counts) do
		local part = name:match("^scan part us: (.+)$")
		if part then
			parts[#parts + 1] = { name = part, ms = us / 1000, runs = counts["scan part runs: " .. part] or 0 }
			partTotal = partTotal + us / 1000
		end
	end
	table.sort(parts, function(a, b) return a.ms > b.ms end)
	for _, p in ipairs(parts) do
		r:Log(("%s: scan part %s: %.1f ms in all, %d runs, %.2f ms a run, %.0f%% of the scan"):format(label, p.name, p.ms, p.runs,
			p.ms / math.max(p.runs, 1), 100 * p.ms / math.max(partTotal, 0.001)))
	end
	if #parts > 0 then r:Log(("%s: the scan took %.1f ms in all over %.1f s"):format(label, partTotal, summary and summary.seconds or 0)) end
	report.scanMs = partTotal
	local every = counts["own sync runs (every-frame check)"] or 0
	local called = counts["own sync runs (callback)"] or 0
	local foundEvery, foundCalled = 0, 0
	for name, n in pairs(counts) do
		if name:find("^own sync found a change %(every%-frame check%)") then foundEvery = foundEvery + n end
		if name:find("^own sync found a change %(callback%)") then foundCalled = foundCalled + n end
	end
	r:Log(("%s: every-frame check ran %d times and found %d changes; EllesmereUI's callbacks ran %d times and found %d"):format(
		label, every, foundEvery, called, foundCalled))
	r:Verdict(every > 0, label .. ": the every-frame check was counted (" .. every .. " runs)")
	if every > 0 then
		-- (Changes found a run, over the frames on the list: 1.0 = one frame changed every run.)
		r:Log(("%s: %.2f changed frames a run found by the every-frame check, %.1f frames on its list a run"):format(
			label, foundEvery / every, (counts["own sync: frames on its list, per run"] or 0) / math.max(every + called, 1)))
	end
	-- (Deep: every ns function timed, so the sync's own ms shows by name.)
	if deep then
		local flat = {}
		for _, row in ipairs(rows) do
			flat[#flat + 1] = row
			for _, child in ipairs(row.children or {}) do flat[#flat + 1] = child end
		end
		for _, row in ipairs(flat) do
			if row.name:find("Own") or row.name:find("SyncOwn") or row.name:find("ApplyAlpha") or row.name:find("TakeOwn") then
				r:Log(("%s: deep: %s %.4f ms a frame, %.2f calls a frame"):format(label, row.name, row.ms, row.calls))
			end
		end
		-- (Run 6, Q9: the rest of the tick. Biggest first; a child shows its parent.)
		local all = {}
		for _, row in ipairs(rows) do
			all[#all + 1] = { name = row.name, ms = row.ms, calls = row.calls }
			for _, child in ipairs(row.children or {}) do
				all[#all + 1] = { name = row.name .. " > " .. child.name, ms = child.ms, calls = child.calls }
			end
		end
		table.sort(all, function(a, b) return a.ms > b.ms end)
		for i = 1, math.min(25, #all) do
			r:Log(("%s: deep top %d: %s %.4f ms a frame, %.2f calls a frame, %.1f ms in all over %.1f s"):format(label, i, all[i].name,
				all[i].ms, all[i].calls, all[i].ms * frames, summary and summary.seconds or 0))
		end
	end
end

ns.TestKit.Define({
	name = "ownsync",
	key = "ownSyncTest",
	title = "Own-alpha sync, who finds changes",
	about = "EllesmereUI loaded: the every-frame own-alpha check against its callbacks, two 60 s recordings",
	needs = "WoW Forever, EllesmereUI on, in your group, out of a fight to start (the active step: change target and walk about; the events step: a mob to pull)",
	addons = { "EllesmereUI" },
	cineMode = true,
	files = { "Frames.lua", "Core.lua", "Support/EllesmereUI.lua" },
	steps = {
		{ key = "setup", title = "EllesmereUI up, the sync every frame", run = function(r)
			Steps.Cine(r, true)
			r:Verdict(ns.syncEveryFrame == true, "ns.syncEveryFrame is on (EllesmereUI's setup ran)")
			local own = 0
			for _, entry in ipairs(ns.managed or {}) do
				if entry.ownAlpha then own = own + 1 end
			end
			r:Log(("managed %d frames, %d of them set their own alpha"):format(#ns.managed, own))
			local eui = rawget(_G, "EllesmereUI")
			r:Log(("EllesmereUI: RegisterVisibilityUpdater %s, RegisterVisEdge %s"):format(
				tostring(type(eui) == "table" and type(eui.RegisterVisibilityUpdater) or "no table"),
				tostring(type(eui) == "table" and type(eui.RegisterVisEdge) or "no table")))
			-- (Q5: the frames the first run found changed every single frame: their alpha as the
			-- game gives it, secret or a number, and what we hold for them.)
			for _, entry in ipairs(ns.managed or {}) do
				if entry.ownAlpha and entry.name and entry.name:find("^CompactParty") then
					local alpha = entry.frame:GetAlpha()
					r:Log(("%s: group %s, alpha %s (secret %s), applied %s, base %s, secretOwn %s, hooked %s"):format(
						entry.name, tostring(entry.group), Steps.Show(alpha),
						tostring(issecretvalue ~= nil and issecretvalue(alpha) or false),
						Steps.Show(entry.applied), Steps.Show(entry.baseAlpha), tostring(entry.secretOwn),
						tostring(ns.EntryHooked(entry))))
				end
			end
			-- (Q7: how many of them are hooked, so the sync's backstop could be slowed for those too:
			-- by group, and the ones that are not, by name.)
			local hooked, byGroup, loose = 0, {}, {}
			for _, entry in ipairs(ns.managed or {}) do
				if entry.ownAlpha then
					local isHooked = ns.EntryHooked(entry)
					if isHooked then hooked = hooked + 1 end
					local g = byGroup[entry.group or "?"] or { hooked = 0, loose = 0 }
					byGroup[entry.group or "?"] = g
					if isHooked then g.hooked = g.hooked + 1 else g.loose = g.loose + 1 end
					if not isHooked then loose[#loose + 1] = tostring(entry.name or entry.group) .. " (" .. tostring(entry.group) .. ")" end
				end
			end
			r:Log(("own-alpha frames: %d hooked, %d not hooked (the sync is their only follower)"):format(hooked, own - hooked))
			local groups = {}
			for g in pairs(byGroup) do groups[#groups + 1] = g end
			table.sort(groups)
			for _, g in ipairs(groups) do
				r:Log(("  group %s: %d hooked, %d not"):format(g, byGroup[g].hooked, byGroup[g].loose))
			end
			table.sort(loose)
			for i = 1, math.min(#loose, 60) do r:Log("  not hooked: " .. loose[i]) end
			r:Verdict(own > 0, "frames set their own alpha: " .. own)
			r:Verdict(ns.profiling ~= nil, "the profiler is there")
		end },
		{ key = "idle", title = "60 s standing still", run = function(r)
			Steps.Cine(r, true)
			r:Prompt("Hands off.", "Recording 60 s: standing still.", nil, nil, true)
			Record(r, "idle")
		end },
		{ key = "deep", title = "60 s standing still, every function timed", run = function(r)
			Steps.Cine(r, true)
			r:Prompt("Hands off.", "Recording 60 s deep: standing still.", nil, nil, true)
			Record(r, "deep", true)
		end },
		{ key = "active", title = "60 s changing target and walking", run = function(r)
			Steps.Cine(r, true)
			r:Prompt("Change target between a few mobs or players, and walk about, for 60 s.",
				"Out of a fight is fine; a fight is better if you have one.", nil, nil, false)
			Record(r, "active")
		end },
		-- Run 11 (Q12 again, controlled): runs 9 and 10 had only EllesmereUI loaded, run 8 had 14
		-- addons, so the gate's saving can't be read across them. Here the SAME state, one after
		-- the other: the old way (ns.perfOld.scanGate) then the gate, 60 s deep each.
		{ key = "gate", title = "A/B: the rescan gate off, then on, 60 s deep each", run = function(r)
			Steps.Cine(r, true)
			local loaded = {}
			for i = 1, (C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0) do
				if C_AddOns.IsAddOnLoaded(i) then loaded[#loaded + 1] = (C_AddOns.GetAddOnInfo(i)) end
			end
			r:Log(("gate: %d addons loaded for both halves: %s"):format(#loaded, table.concat(loaded, ", ")))
			local hadTable, hadValue = ns.perfOld, ns.perfOld and ns.perfOld.scanGate
			ns.perfOld = ns.perfOld or {}
			ns.perfOld.scanGate = true
			r:Prompt("Hands off.", "Recording 60 s deep: the old rescan (the gate off).", nil, nil, true)
			Record(r, "gate off", true)
			local offMs = report.scanMs
			ns.perfOld.scanGate = hadValue
			if not hadTable and next(ns.perfOld) == nil then ns.perfOld = nil end
			r:Prompt("Hands off.", "Recording 60 s deep: the gated rescan.", nil, nil, true)
			Record(r, "gate on", true)
			local onMs = report.scanMs
			r:Log(("gate: the scan took %.1f ms a minute with the gate off, %.1f with it on"):format(offMs or 0, onMs or 0))
			r:Verdict(offMs and onMs and offMs > 0 and onMs < offMs, "the gate takes the scan's time down in the same state")
			if offMs and onMs and offMs > 0 then
				r:Log(("gate: %.0f%% less"):format(100 * (1 - onMs / offMs)))
			end
		end },
		-- Run 6 (Q10): the per-event costs Dylan's diff pointed at, each in a deep
		-- window of its own so its ms stands out: a CineMode switch (the test does it),
		-- then a pull (you pull one mob and finish it; the window opens when it asks, so
		-- the start of the fight is in it). The report gives each window's TOTAL ms
		-- by function (ms a frame times the frames) against its length.
		{ key = "events", title = "Deep: a CineMode switch, then one pull", run = function(r)
			Steps.Cine(r, true)
			if not Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true }) then
				return r:Skip("in a fight, can't start")
			end
			if ns.IsProfiling() then
				return r:Fail("a recording is already running: stop it (Profiler page) and run this again")
			end
			r:Prompt("Hands off for a moment.", "Switching CineMode off and on, recorded.", nil, nil, true)
			if not ns.StartProfile(60, true, true) then return r:Fail("the profiler would not start") end
			r:Sleep(3)
			Steps.Cine(r, false)
			Steps.Cine(r, true)
			r:Sleep(3)
			ns.StopProfile()
			Report(r, "switch", true)
			-- (The pull: the window opens with the ask and closes 3 s after the fight.)
			if not ns.StartProfile(600, true, true) then return r:Fail("the profiler would not start (pull)") end
			local pulled = Steps.Need(r, "fight", { ask = "Pull one mob and kill it. That is all." })
			if pulled then Steps.Need(r, "outOfFight", { ask = "Finish the fight" }) end
			r:Sleep(3)
			ns.StopProfile()
			r:Verdict(pulled, "a fight happened inside the pull window")
			Report(r, "pull", true)
		end },
	},
})
