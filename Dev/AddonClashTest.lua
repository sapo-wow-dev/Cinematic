-- /cine debug addonclash: an addon Cinematic has no row for, setting a faded
-- frame's alpha back against CineMode's fade (the two fight, it flashes), is
-- found and named by itself (Conflicts.lua's clash finder), a Frames row on
-- Addons > Conflicts picked Theirs with one chat line, and Ours fades it
-- again without a flash. The "other addon" is a stand-in: a function made
-- under a made-up addon's file path (CinematicStandInAddon), setting the
-- frame to full alpha ten times a second. Hands off, no action of yours.
-- Steps:
--   1 found  CineMode on, a frame it fades fully picked; the stand-in fights
--            it: flips counted till found (the "before"), then named, the
--            row, its pick, the chat line, let go, no flips on Theirs
--   2 ours   the row to Ours: faded again, following their alpha, no flips
--   3 clean  the stand-in stops, the clash forgotten: CineMode fades it again
--   4 cost   90 s of your usual play with CineMode on (one action: play):
--            put-backs counted per s and by frame, the counting's us each,
--            frames flagged and hooked, the stacks' ms, idle hook calls, any
--            real clash found (left as found: it's yours)
--   5 costfight  the same over one short fight (your pull to 5 s after it
--            ends, 60 s at most): the cast bars fading each frame
--   6 partycf    who sets the party frames' alpha in one short fight, with
--            ControllerForever loaded: each SetAlpha on CineMode's "party"
--            entries by its caller (the first addon folder in its stack:
--            Cinematic's, the game's Blizzard_ ones, another addon's, or
--            none = no Lua), with a sample stack each; our put-backs too
--            (q7d46: 28 in 8 s, solo, with ControllerForever's 15 loaded)
--   7 alone      Cinematic alone (solo none; refused if another test's solo
--            is on): your Reload
--   8 partyalone the same fight probe, Cinematic alone
--   9 back       your addon list back at the queue's Reload
-- Into CinematicDB.addonClashTestLog (the kit's). Dev copy only (CinematicDev.toc).
local _, ns = ...

local STANDIN = "CinematicStandInAddon"
local FIGHT_EVERY = 0.1
local FIND_WITHIN = 12
local WATCH = 3
local COST_FOR = 90
local FIGHT_MAX, AFTER_FIGHT = 60, 5
-- Frames tried first: up in most setups, faded by CineMode out of a fight.
local PREFERRED = { "MinimapCluster", "MainActionBar", "MainMenuBar", "ObjectiveTrackerFrame",
	"BuffFrame", "ChatFrame1" }

local theirs = loadstring([[
	local frame = ...
	frame:SetAlpha(1)
]], "@Interface\\AddOns\\CinematicStandInAddon\\Fader.lua")

local function Entry(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame and not entry.removed then return entry end
	end
	return nil
end
-- A frame CineMode has fully faded and puts back by itself (not one that
-- sets its own alpha, nor one another addon has already).
local function Fit(entry)
	-- (Not one the game's health curve draws, nor whose alpha reads secret: the finder
	-- counts put-backs by reading it, so on PlayerFrame it can't, q0df4 2026-12-16.)
	if entry and entry.frame and not entry.curveDrawn then
		local alpha = entry.frame:GetAlpha()
		if issecretvalue and issecretvalue(alpha) then return false end
	end
	return entry and not entry.removed and entry.name and not entry.ownAlpha and not entry.curveDrawn
		and entry.alpha == 0 and entry.applied == 0 and not (entry.hiddenFloor and entry.hiddenFloor > 0)
		and not ns.FrameYieldedTo(entry.frame) and not (ns.db.clashesFound or {})[entry.name]
end
local function Pick()
	for _, name in ipairs(PREFERRED) do
		local frame = _G[name]
		local entry = type(frame) == "table" and Entry(frame)
		if Fit(entry) then return entry end
	end
	for _, entry in ipairs(ns.managed or {}) do
		if Fit(entry) then return entry end
	end
	return nil
end

-- A hands-off wait that gives up after its seconds (the kit's WaitFor waits
-- as long as it takes).
local function Within(seconds, check)
	local ends = GetTime() + seconds
	return function() return check() or GetTime() > ends end
end

local function CineOn(r)
	if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		r:Log("CineMode turned ON by the test")
	end
end
local function CineOff()
	if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
end

-- The stand-in's fight, and a watch of the frame's alpha each drawn frame:
-- flips (up past 0.5 and down again) and the highest seen.
local fighter, watcher, printWas
local function Fight(frame)
	if fighter then fighter:Cancel() end
	fighter = C_Timer.NewTicker(FIGHT_EVERY, function() theirs(frame) end)
end
local function StopFight()
	if fighter then fighter:Cancel() end
	fighter = nil
end
local function Watch(frame)
	local w = { flips = 0, frames = 0, top = 0 }
	watcher = watcher or CreateFrame("Frame")
	local up
	watcher:SetScript("OnUpdate", function()
		local alpha = frame:GetAlpha()
		if issecretvalue and issecretvalue(alpha) then return end
		w.frames = w.frames + 1
		if alpha > w.top then w.top = alpha end
		local now = alpha > 0.5
		if up ~= nil and now ~= up then w.flips = w.flips + 1 end
		up = now
	end)
	return w
end
local function StopWatch()
	if watcher then watcher:SetScript("OnUpdate", nil) end
end

local function RowOf(name)
	for _, row in ipairs(ns.CONFLICTS or {}) do
		if row.id == STANDIN .. ":clash:" .. name then return row end
	end
	return nil
end

-- What the run changed, put back: the stand-in stopped, the clash forgotten,
-- the player's own saved values for that frame back.
local function Clean(extra)
	StopFight()
	StopWatch()
	if printWas then ns.Print, printWas = printWas, nil end
	ns.clashStats = nil
	local name = extra.clashName
	if not name then return "nothing" end
	if ns.ForgetClash then ns.ForgetClash(name) end
	local db = ns.db
	db.clashesFound[name] = extra.clashSaved ~= "none" and extra.clashSaved or nil
	return name .. " forgotten"
end

-- Who sets the party frames' alpha (steps 6 and 8): a dev-only hook on each
-- "party" entry's SetAlpha (kept till a reload: hooks can't come off),
-- counting only while a probe runs. The caller: the first AddOns folder in
-- the stack below this file's own lines.
local partyProbe -- { calls = {who -> n}, sample = {who -> stack}, frames = n } while a probe runs
local partyHooked = setmetatable({}, { __mode = "k" })
local function Caller(stack)
	for line in stack:gmatch("[^\n]+") do
		if not line:find("AddonClashTest.lua", 1, true) and not line:find("Checks.lua", 1, true) then
			local folder = line:match("AddOns[\\/]([^\\/]+)[\\/]")
			if folder then
				if folder:find("^Blizzard_") then return "the game (" .. folder .. ")" end
				if folder == "Cinematic" or folder == "CinematicDev" then return "Cinematic" end
				return folder
			end
		end
	end
	return "no Lua caller"
end
local function OnPartyAlpha(frame)
	local probe = partyProbe
	if not probe then return end
	local who = Caller(ns.Stack and ns.Stack(1, 30, 0) or "")
	probe.calls[who] = (probe.calls[who] or 0) + 1
	if not probe.sample[who] then probe.sample[who] = (ns.Stack and ns.Stack(1, 12, 0) or ""):gsub("\n", " | ") end
	probe.byFrame[frame] = true
end
local function PartyWho(r, label)
	CineOn(r)
	r:Sleep(1)
	local hooked = 0
	for _, entry in ipairs(ns.managed or {}) do
		if entry.group == "party" and entry.frame and not entry.removed then
			hooked = hooked + 1
			if not partyHooked[entry.frame] then
				partyHooked[entry.frame] = true
				hooksecurefunc(entry.frame, "SetAlpha", OnPartyAlpha)
			end
		end
	end
	r:Log(("%s: %d party entries CineMode manages, hooked"):format(label, hooked))
	if hooked == 0 then return r:Skip(label .. ": CineMode manages no party frames here") end
	local stats = { counted = 0, idle = 0, listened = 0, listenMs = 0, flagged = {}, byFrame = {} }
	ns.clashStats = stats
	r:WaitFor("Pull one mob and fight it. Counting starts at the pull.",
		{ check = function() return UnitAffectingCombat("player") end })
	partyProbe = { calls = {}, sample = {}, byFrame = {} }
	local started, ended = GetTime(), nil
	r:Prompt("Fighting: counted till " .. AFTER_FIGHT .. " s after the fight ends", nil, nil, nil, true)
	while GetTime() - started < FIGHT_MAX do
		if UnitAffectingCombat("player") then
			ended = nil
		else
			ended = ended or GetTime()
			if GetTime() - ended >= AFTER_FIGHT then break end
		end
		r:Sleep(0.5)
	end
	local probe = partyProbe
	partyProbe, ns.clashStats = nil, nil
	local secs = GetTime() - started
	local frames = 0
	for _ in pairs(probe.byFrame) do frames = frames + 1 end
	r:Log(("%s: fight %.0f s, counted %.0f s; our put-backs on party %d; SetAlpha on %d party frame(s)"):format(
		label, (ended or GetTime()) - started, secs, stats.byFrame.party or 0, frames))
	local whos = {}
	for who, n in pairs(probe.calls) do whos[#whos + 1] = { who = who, n = n } end
	table.sort(whos, function(a, b) return a.n > b.n end)
	for _, item in ipairs(whos) do
		r:Log(("%s: SetAlpha by %s: %d (%.1f/s); stack: %s"):format(label, item.who, item.n, item.n / secs,
			tostring(probe.sample[item.who])))
	end
	if #whos == 0 then r:Log(label .. ": no SetAlpha on the party frames") end
	r:Pass(("%s: callers counted (%d kinds)"):format(label, #whos))
	CineOff()
end

-- The finder's cost in play (steps 4 and 5), with ns.clashStats on: 90 s of
-- your usual play, or one short fight.
local function Cost(r, fight)
	local before = {}
	for name, folder in pairs(ns.db.clashesFound or {}) do before[name] = folder end
	CineOn(r)
	local stats = { counted = 0, idle = 0, listened = 0, listenMs = 0, flagged = {}, byFrame = {} }
	ns.clashStats = stats
	local started = GetTime()
	if fight then
		-- (One short fight: counted from its pull to a few s after it ends,
		-- FIGHT_MAX at most. Fight runs short, the user's rule.)
		r:WaitFor("Pull one mob and fight it, casting spells with a cast time. Counting starts at the pull.",
			{ check = function() return UnitAffectingCombat("player") end })
		started = GetTime()
		r:Prompt("Fighting: counted till " .. AFTER_FIGHT .. " s after the fight ends", nil, nil, nil, true)
		local ended
		while GetTime() - started < FIGHT_MAX do
			if UnitAffectingCombat("player") then
				ended = nil
			else
				ended = ended or GetTime()
				if GetTime() - ended >= AFTER_FIGHT then break end
			end
			r:Sleep(0.5)
		end
		r:Log(("cost: the fight %.0f s"):format((ended or GetTime()) - started))
	else
		r:Prompt("Play as you usually do for " .. COST_FOR .. " s with CineMode on: walk, cast, fight a mob " ..
			"if one's near.", nil, COST_FOR)
		r:Sleep(COST_FOR)
	end
	ns.clashStats = nil
	local secs = GetTime() - started
	-- (The counting's own cost: the same work on a stand-in entry, timed
	-- over many runs, as one run is below the clock's step.)
	local e, window, n = {}, ns.CLASH_WINDOW, 100000
	local t0 = debugprofilestop()
	for _ = 1, n do
		local now = GetTime()
		if now - (e.clashSince or -99) > window then e.clashSince, e.clashN = now, 0 end
		e.clashN = e.clashN + 1
	end
	local perCall = (debugprofilestop() - t0) * 1000 / n
	local top = {}
	for key, count in pairs(stats.byFrame) do top[#top + 1] = { key = key, n = count } end
	table.sort(top, function(a, b) return a.n > b.n end)
	local list = {}
	for i = 1, math.min(8, #top) do list[i] = ("%s %d"):format(tostring(top[i].key), top[i].n) end
	r:Log(("cost: %.0f s, put-backs counted %d (%.2f/s), counting %.3f us each = %.4f ms/s"):format(secs,
		stats.counted, stats.counted / secs, perCall, stats.counted / secs * perCall / 1000))
	r:Log("cost: put-backs by frame: " .. (#list > 0 and table.concat(list, ", ") or "none"))
	r:Log(("cost: frames flagged and hooked %d: %s"):format(#stats.flagged,
		#stats.flagged > 0 and table.concat(stats.flagged, ", ") or "none"))
	r:Log(("cost: listened calls %d, their stacks %.2f ms in all (%.3f ms each); idle hook calls %d " ..
		"(%.1f/s)"):format(stats.listened, stats.listenMs, stats.listened > 0 and stats.listenMs / stats.listened
		or 0, stats.idle, stats.idle / secs))
	local found = {}
	for name, folder in pairs(ns.db.clashesFound or {}) do
		if before[name] ~= folder then found[#found + 1] = name .. " by " .. tostring(folder) end
	end
	r:Log("cost: clashes found in play: " .. (#found > 0 and table.concat(found, ", ") or "none"))
	r:Verdict(stats.listenMs < 5 and stats.counted / secs * perCall < 50,
		("cost: stacks %.2f ms in all, counting %.4f ms/s"):format(stats.listenMs,
		stats.counted / secs * perCall / 1000))
	CineOff()
end

ns.TestKit.Define({
	name = "addonclash",
	key = "addonClashTest",
	title = "Addon clash finder",
	about = "an addon fighting CineMode's fade is named, a Conflicts row on Theirs with a chat line; Ours fades it with no flash",
	needs = "out of a fight",
	gamepad = false,
	cineMode = true, -- (the test turns CineMode on itself, and off at the end)
	settings = { "handleFrames" },
	files = { "Conflicts.lua", "Frames.lua" },
	putBack = Clean,
	context = function()
		local found = {}
		for name, folder in pairs(ns.db.clashesFound or {}) do found[#found + 1] = name .. "=" .. tostring(folder) end
		return ("CineMode %s, clashes saved before: %s"):format(tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
			#found > 0 and table.concat(found, ", ") or "none")
	end,
	steps = {
		{ key = "found", title = "the stand-in fights a faded frame: found, Theirs", handsOff = true, run = function(r)
			if UnitAffectingCombat("player") then
				r:WaitFor("Leave the fight", { check = function() return not UnitAffectingCombat("player") end })
			end
			r:Set("handleFrames", true)
			CineOn(r)
			local entry
			r:WaitFor("CineMode fading your frames", { handsOff = true, seconds = 8, check = Within(8, function()
				entry = Pick()
				return entry ~= nil
			end) })
			if not entry then return r:Fail("no frame fully faded by CineMode to fight over (none fit)") end
			local frame, name = entry.frame, entry.name
			r:Keep("clashName", name)
			r:Keep("clashSaved", ns.db.clashesFound[name] or "none")
			r.clashFrame, r.clashName, r.clashSaved = frame, name, ns.db.clashesFound[name] or "none"
			r:Log(("fighting over %s (alpha %s, applied %s, group %s)"):format(name, tostring(entry.alpha),
				tostring(entry.applied), tostring(entry.group)))
			local lines = {}
			printWas = printWas or ns.Print
			local print0 = printWas
			ns.Print = function(msg)
				lines[#lines + 1] = msg
				return print0(msg)
			end
			local w = Watch(frame)
			local started = GetTime()
			Fight(frame)
			r:WaitFor("The stand-in addon fighting " .. name, { handsOff = true, seconds = FIND_WITHIN,
				check = Within(FIND_WITHIN, function() return ns.db.clashesFound[name] ~= nil end) })
			ns.Print, printWas = print0, nil
			local took = GetTime() - started
			local before = w.flips
			r:Verdict(before >= 2, ("before: the fight flashed it, %d flips in %.1f s (%d drawn frames)"):format(before,
				took, w.frames))
			r:Verdict(ns.db.clashesFound[name] == STANDIN, ("found and named in %.1f s: %s"):format(took,
				tostring(ns.db.clashesFound[name])))
			local row = RowOf(name)
			r:Verdict(row and row.group == "frames", "a Frames row on Addons > Conflicts")
			r:Verdict(row and ns.ConflictPick(row) == "theirs" and not ns.ConflictUndecided(row),
				"picked Theirs, not asked at login")
			local said = lines[1] and lines[1]:find(name, 1, true) and lines[1]:find(STANDIN, 1, true)
			r:Verdict(#lines == 1 and said, ("one chat line: %s"):format(tostring(lines[1])))
			r:Verdict(ns.FrameYieldedTo(frame) == STANDIN, "Theirs: the frame yielded to the stand-in")
			r:Sleep(1)
			r:Verdict(not ns.IsFaded(frame), "Theirs: CineMode let it go")
			w = Watch(frame)
			r:Sleep(WATCH)
			r:Verdict(w.flips == 0, ("Theirs: no flips in %d s (%d drawn frames, top alpha %.2f)"):format(WATCH,
				w.frames, w.top))
			r:Shot("Theirs: " .. name .. " left to the stand-in")
		end },
		{ key = "ours", title = "the row to Ours: faded again with no flash", handsOff = true, run = function(r)
			local frame, name = r.clashFrame, r.clashName
			local row = name and RowOf(name)
			if not row then return r:Skip("step 1 found no clash") end
			ns.SetConflictPick(row, "ours")
			r:WaitFor("CineMode taking it back", { handsOff = true, seconds = 5, check = Within(5, function()
				local entry = Entry(frame)
				return entry and entry.ownAlpha and entry.alpha == 0
			end) })
			local entry = Entry(frame)
			r:Verdict(entry and entry.ownAlpha, "Ours: faded again, following their alpha")
			r:Verdict(ns.FrameYieldedTo(frame) == nil, "Ours: not yielded")
			local w = Watch(frame)
			r:Sleep(WATCH)
			r:Verdict(w.flips == 0 and w.top <= 0.05, ("Ours: no flash in %d s with the stand-in still at it (%d " ..
				"drawn frames, %d flips, top alpha %.2f)"):format(WATCH, w.frames, w.flips, w.top))
			r:Shot("Ours: " .. name .. " faded, the stand-in still setting it")
		end },
		{ key = "clean", title = "the stand-in stops, the clash forgotten: faded as before", handsOff = true, run = function(r)
			local frame = r.clashFrame
			if not frame then return r:Skip("step 1 found no clash") end
			r:Log("put back: " .. Clean({ clashName = r.clashName, clashSaved = r.clashSaved }))
			r:WaitFor("CineMode fading it again", { handsOff = true, seconds = 5, check = Within(5, function()
				local entry = Entry(frame)
				return entry and not entry.ownAlpha and entry.alpha == 0
			end) })
			local entry = Entry(frame)
			r:Verdict(entry and not entry.ownAlpha and not ns.FrameYieldedTo(frame),
				"forgotten: CineMode fades it as before")
			CineOff()
		end },
		{ key = "cost", title = "what the finder costs in play: 90 s of yours, counted",
			run = function(r) Cost(r, false) end },
		{ key = "costfight", title = "what the finder costs in one short fight, counted",
			run = function(r) Cost(r, true) end },
		{ key = "partycf", title = "who sets the party frames' alpha in a fight, ControllerForever loaded", run = function(r)
			if not ns.AddOnLoaded("ControllerForever") then return r:Skip("ControllerForever isn't loaded") end
			PartyWho(r, "with ControllerForever")
		end },
		{ key = "alone", title = "Cinematic alone", run = function(r)
			if not ns.SoloAddons then return r:Skip("no solo here") end
			local other = CinematicDB.soloAddons
			if type(other) == "table" then
				if CinematicDB.addonClashSolo then return r:Log("already alone with Cinematic") end
				-- (Another test's solo: never ours to take over or turn off.)
				return r:Fail("another solo is on (" .. table.concat(other.keep or {}, ", ") ..
					"): finish that test, or /cine debug solo off, then run this again")
			end
			ns.SoloAddons("none", true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Fail("solo didn't take: nothing switched") end
			CinematicDB.addonClashSolo = true
			r:WaitFor("Reload, for Cinematic alone", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "partyalone", title = "who sets the party frames' alpha in a fight, Cinematic alone", run = function(r)
			local solo = CinematicDB.soloAddons
			if not (CinematicDB.addonClashSolo and type(solo) == "table") then
				return r:Skip("not alone with Cinematic (step 7 didn't run)")
			end
			if ns.AddOnLoaded("ControllerForever") then return r:Fail("ControllerForever is still loaded") end
			PartyWho(r, "Cinematic alone")
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.addonClashSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.addonClashSolo = nil
			ns.SoloAddons("off", true)
			-- (No reload of its own: the queue's Reload at the end saves the
			-- result and loads your list, as cfflicker's back.)
			r:Log("addon list put back: your addons load at the next reload (the queue's Reload)")
		end },
	},
})
