-- The test queue (dev copy only): kit tests queued by several Claude sessions
-- at once, run one after another from one click, each session's results kept
-- apart for it to read.
--   * Sessions queue a test with Tools/testqueue.py add; it writes
--     Dev/TestQueueList.lua (git-ignored), read at /reload as ns.TestQueueList:
--     { id = "q1a2b", test = "<kit test name>", args = "", session = "...", note = "...", added = "..." }
--   * After a /reload with tests waiting, the picker opens: the queued tests,
--     then every other kit test, each with whose it is and what it needs from
--     you (Hands off, or what it asks / where to be: testqueue.py scans each
--     test's prompts into ns.TestQueueCatalog; a test's or entry's needs = "..."
--     says more). Check what to run (Hands off / Needs me / Queued / None pick
--     groups), Run checked. /cine debug testqueue opens it any time;
--     "testqueue clear" drops what's queued.
--   * Each runs as /cine debug <test> <args> would; the kit's Stop ends that
--     test and the queue goes on, Stop queue ends the rest too (they wait for
--     the next /reload). A Lua error in one test fails it; the queue goes on.
--     Requeue (you messed a test up) stops it with no result and runs it
--     again at the end of the queue. Later (wrong character or place) stops
--     it with no result and ends the queue; it's offered at the next login.
--   * Its result is a line in CinematicDB.testQueueLog
--     ("id=q1a2b test=... session=... result=DONE pass=3 fail=0 skip=1 ..."),
--     its log copied to CinematicDB.testQueue_<id>Log (read_log.py reads it),
--     its id kept in CinematicDB.testQueueDone so it isn't run again.
--     Finished on another account of this client counts too: testqueue.py
--     reads every account's marks into ns.TestQueueDone (client -> ids).
--   * A test's own Reload button: the run picks up after the reload, the
--     queue with it. A /reload of your own mid-test cuts the queue off; what's
--     left is offered again.
--   * Older tests (before the kit, Dev/TestKitWrap.lua) can be queued and
--     picked too. They never say when they're done: the queue starts the
--     command, and a strip at the top of the screen (its own spot: an older
--     test's box and buttons would cover ours) says Done when its box says
--     it's finished; Done copies its log apart and goes on.
--   * Per client (the user, 2026-11-23: "tracking for tests needing to be
--     ran on retail"): an entry's client = "forever" / "retail" / "both" /
--     "" (either). Each client runs only its own; the picker lists the rest
--     as waiting for the other client. Each client's saved file keeps its
--     own done marks, so "both" runs once on each. Result lines say client=.
--   * Report issue (on every kit test's row and the older-test strip; the
--     user, 2026-11-23: "if i have an issue with a test ... report the test
--     + step and allow me to send a message"): a box with the test and step,
--     a message, Send (keep going) or Send and skip step. It goes into the
--     test's log (ISSUE line) and the queue log ("issue client= id= test=
--     step= msg="), which testqueue.py wait prints with the result. The game
--     saves at a reload, so the session reads it after the queue's Reload.
--   * Parts left out (the Gating test leaves Visions, Cameras, Style and
--     Atmosphere out for one reload and ticks them back on; a part loads
--     only at a reload): before the next test, while one is wanted but not
--     loaded, the box asks for a Reload click, and the queue goes on with
--     that test after it (Q.PartsToLoad, Q.WaitReload, Q.Login).
--   * At the end: a Reload button, which saves the results for the sessions
--     (Tools/testqueue.py wait <id> sees them then).
--   * The redesign (the user, 2026-11-25: "clear indication if it needs me",
--     "what step opened the error", "basically a releasable feature"):
--     Needs you is per step, only the steps a run takes (Q.RunAsks, the
--     catalog from Tools/testscan.py); the panel at the right while it runs
--     (YOUR TURN / HANDS OFF, every test's state, errors with their step), the
--     summary at the end; out of every screenshot.
local _, ns = ...
local Kit = ns.TestKit
if not Kit then return end

local Q = {}
ns.TestQueue = Q
local LOG_CAP = 300
local tracker -- (the queue's panel while it runs, below)
local GAP = 3 -- (seconds between tests: the next one's name on the box)

local function Entries()
	return type(ns.TestQueueList) == "table" and ns.TestQueueList or {}
end

local CLIENT = ns.isRetail and "retail" or (ns.isClassicEra and "classic_era" or "forever")
Q.client = CLIENT
local CLIENT_NAME = { forever = "WoW Forever", retail = "retail", classic_era = "Classic Era", both = "both clients" }

-- Whether an entry runs on this client.
local function ForHere(entry)
	local want = entry.client or ""
	return want == "" or want == "both" or want == Q.client
end
Q.ForHere = ForHere

-- Where an entry must run (its zone and class, Tools/testqueue.py --zone and
-- --class; none: anywhere): the words for its title, and whether you're
-- there now. A Run all runs only the ones for where you are; the rest wait,
-- named. (The user, 2026-12-02: "im testing a lot and get confused where you
-- need me", "it should be in the title": the place was the small grey
-- second line, and one Run all held a Stormwind run and a Wetlands one.)
-- (And what the test's own character check (def.character: ok, words) says:
-- the user, 2026-12-05, minimaptarget "needs to make sure I have a character
-- with tracking". Its words lead the title while it says no.)
function Q.Place(entry)
	local zone, class = entry and entry.zone or "", entry and entry.class or ""
	local def = entry and Kit.Has and Kit.Has(entry.test)
	local charOk, charWords = true, nil
	if def and type(def.character) == "function" then
		local ok, yes, words = pcall(def.character)
		charOk = ok and yes == true
		if not charOk then charWords = ok and tostring(words or "another character") or "its character check failed" end
	end
	if zone == "" and class == "" then
		if charOk then return nil, true end
		return charWords, false
	end
	local words = { charWords }
	if zone ~= "" then words[#words + 1] = zone:upper() end
	if class ~= "" then words[#words + 1] = class:lower() end
	local here = true
	if zone ~= "" then
		local now = (GetRealZoneText and GetRealZoneText()) or ""
		local sub = (GetZoneText and GetZoneText()) or ""
		here = now:lower() == zone:lower() or sub:lower() == zone:lower()
	end
	if here and class ~= "" then
		local _, token = UnitClass("player")
		here = tostring(token or ""):upper() == class:upper()
	end
	return table.concat(words, ", "), here and charOk
end
function Q.HereFor(entry)
	local _, here = Q.Place(entry)
	return here
end

local function DoneIds()
	CinematicDB.testQueueDone = CinematicDB.testQueueDone or {}
	return CinematicDB.testQueueDone
end

-- (Tests picked in the panel that no session queued: kept here for the run,
-- a reload pickup too.)
local function Extra()
	CinematicDB.testQueueExtra = CinematicDB.testQueueExtra or {}
	return CinematicDB.testQueueExtra
end

local function ById(id)
	if not id then return nil end
	for _, entry in ipairs(Entries()) do
		if entry.id == id then return entry end
	end
	for _, entry in ipairs(CinematicDB.testQueueExtra or {}) do
		if entry.id == id then return entry end
	end
end

-- What a test needs from you: "off" (nothing), "you" or "unknown", and the
-- words: where to be first (the entry's or test's needs), then what it asks
-- (the first prompt, scanned by testqueue.py), then a Reload click.
function Q.Needs(name, entry)
	local def = Kit.Has(name)
	if not def and Kit.OldTest and Kit.OldTest(name) then
		local where = entry and (entry.needs or "") ~= "" and entry.needs
		return "older", (where and (where .. "; ") or "") .. "click Done when its box says it's finished"
	end
	if not def then return "unknown", "Not a kit test" end
	local cat = type(ns.TestQueueCatalog) == "table" and ns.TestQueueCatalog[name]
	local own = def.ownNeeds
	if own == nil then own = def.needs end
	local where = (entry and (entry.needs or "") ~= "" and entry.needs) or own or nil
	if where == "" then where = nil end
	-- What you'll DO, for the row's first words (the user, 2026-12-03: "needs
	-- to be way more obvious", the Tab-target ask was at the end of a grey
	-- line, cut off). The gamepad gate asks only while the UI is the other
	-- way: off already, "Gamepad UI off" flagged three hands-off runs.
	local acts = {}
	if def.gamepad ~= nil and Kit.GamepadUI and Kit.GamepadUI() ~= (def.gamepad and true or false) then
		acts[#acts + 1] = ("turn %s the gamepad UI"):format(def.gamepad and "on" or "off")
	end
	local parts = {}
	if where then parts[#parts + 1] = tostring(where) end
	if cat then
		local asks, reloads, first, which = Q.RunAsks(name, entry, cat)
		if asks > 0 then
			first = tostring(first or "")
			local said = first:gsub("^[Yy]our turn[%.:!]?%s*", "")
			acts[#acts + 1] = (said ~= "" and said or "the test asks you something")
				.. (asks > 1 and (" (+%d more)"):format(asks - 1) or "")
			if #first > 70 then first = first:sub(1, 68) .. "..." end
			parts[#parts + 1] = (first ~= "" and ("asks: \"%s\""):format(first) or "asks you something")
				.. (asks > 1 and (" +%d more"):format(asks - 1) or "")
				.. (which and (" (%s)"):format(which) or "")
		end
		if reloads > 0 then
			parts[#parts + 1] = reloads > 1 and ("%d Reload clicks"):format(reloads) or "a Reload click"
			acts[#acts + 1] = reloads > 1 and ("click Reload %d times"):format(reloads) or "click Reload"
		end
	end
	if #acts > 0 and acts[1] ~= "" then acts[1] = acts[1]:sub(1, 1):upper() .. acts[1]:sub(2) end
	-- (No "play.; then": an act's end stop dropped before the next one.)
	for i = 1, #acts - 1 do acts[i] = acts[i]:gsub("%.+$", "") end
	local act = #acts > 0 and table.concat(acts, "; then ") or nil
	if #parts > 0 or act then
		if act and acts[1]:find("^Turn %a+ the gamepad UI") then table.insert(parts, 1, acts[1]) end
		return "you", table.concat(parts, "; "), act, where
	end
	if not cat then return "unknown", "Not scanned yet (testqueue.py catalog)" end
	return "off", "Nothing to do"
end

-- What this run of a test asks of you: only the steps it takes (the user,
-- 2026-11-25: a step left out of the run "false flagging" it as Needs you).
-- The catalog's steps are matched to the test's by key ("solo" for a loop's
-- solo1, solo2...); a test the scan couldn't read step by step counts whole.
-- Returns asks, reloads, the first one's words, and which steps ask.
function Q.RunAsks(name, entry, cat)
	cat = cat or (type(ns.TestQueueCatalog) == "table" and ns.TestQueueCatalog[name])
	if not cat then return 0, 0, "", nil end
	local plan = Kit.StepPlan and Kit.StepPlan(name, entry and entry.args or "")
	if type(cat.steps) ~= "table" or not plan then
		return tonumber(cat.asks) or 0, tonumber(cat.reloads) or 0, cat.first, nil
	end
	local byKey = {}
	for _, s in ipairs(cat.steps) do if s.key then byKey[s.key] = byKey[s.key] or s end end
	local function Find(key)
		key = tostring(key or "")
		if byKey[key] then return byKey[key] end
		local best
		for k, s in pairs(byKey) do
			if k ~= "" and key:sub(1, #k) == k and key:sub(#k + 1):match("^%d*$") and (not best or #k > #best.key) then best = s end
		end
		return best
	end
	local setup = type(cat.setup) == "table" and cat.setup or {}
	local asks, reloads, first = tonumber(setup.asks) or 0, tonumber(setup.reloads) or 0, setup.first
	if first == "" then first = nil end
	local which = {}
	for _, picked in ipairs(plan) do
		local s = Find(picked.key)
		if not s then
			-- (A step the scan didn't see: the whole test counts, to be safe.)
			return tonumber(cat.asks) or 0, tonumber(cat.reloads) or 0, cat.first, nil
		end
		local n = (tonumber(s.asks) or 0) + (tonumber(s.reloads) or 0)
		asks, reloads = asks + (tonumber(s.asks) or 0), reloads + (tonumber(s.reloads) or 0)
		if (tonumber(s.asks) or 0) > 0 and not first and s.first ~= "" then first = s.first end
		if n > 0 then which[#which + 1] = tostring(picked.number) end
	end
	local said = #which > 0 and ((#which == 1 and "step " or "steps ") .. table.concat(which, ", ")) or nil
	return asks, reloads, first or "", said
end

-- What any account of a client has finished, as of the last /reload.
local NONE = {}
local function DoneOn(client)
	return type(ns.TestQueueDone) == "table" and ns.TestQueueDone[client] or NONE
end

-- The entries not run yet, in the order queued.
function Q.Pending()
	local done, shared, out = DoneIds(), DoneOn(Q.client), {}
	for _, entry in ipairs(Entries()) do
		if type(entry) == "table" and entry.id and entry.test and not done[entry.id] and not shared[entry.id]
			and ForHere(entry) then
			out[#out + 1] = entry
		end
	end
	return out
end

-- Queued for the other client only and not finished there: listed, not run here.
function Q.Elsewhere()
	local out = {}
	for _, entry in ipairs(Entries()) do
		if type(entry) == "table" and entry.id and entry.test and not ForHere(entry)
			and not DoneOn(entry.client)[entry.id] then
			out[#out + 1] = entry
		end
	end
	return out
end

local function Note(text)
	local log = CinematicDB.testQueueLog or {}
	CinematicDB.testQueueLog = log
	log[#log + 1] = date("%Y-%m-%d %H:%M:%S") .. " " .. text
	while #log > LOG_CAP do table.remove(log, 1) end
end

local began -- (GetTime when Run all was clicked: the box's clock)
local function Box(text, sub, r, g, b)
	ns.debugNoCopyWindow = true
	if ns.PadTestBox then ns.PadTestBox(text, sub, r or 1, g or 0.82, b or 0) end
	ns.padTestRun = nil -- (the last test's timed hide leaves this box alone)
	Note("box: " .. tostring(text) .. " | " .. tostring(sub) .. (Kit.boxPrefix and (" [kit boxes: " .. tostring(Kit.boxPrefix()) .. "]") or ""))
	-- (Not the last test's "took 0:00": the queue's own time.)
	if ns.PadTestBoxClock and ns.PadTestTime then
		local from = began
		ns.PadTestBoxClock(function() return from and ("queue " .. ns.PadTestTime(GetTime() - from)) or "" end)
	end
end

-- An entry run as one with others (Q.Merge): the run's words and whose.
local function MergedOf(entry)
	local state = CinematicDB and CinematicDB.testQueueRun
	return entry and state and state.merged and state.merged[entry.id]
end
local function ArgsOf(entry)
	local m = MergedOf(entry)
	return m and m.args or entry.args or ""
end
local function SessionOf(entry)
	local m = MergedOf(entry)
	return m and m.sessions or entry.session or "?"
end

local function Title(entry, noPlace)
	local def = entry and Kit.Has(entry.test)
	if not entry then return "?" end
	local args, extra = ArgsOf(entry), ""
	if args:find("full") then extra = " (every step)"
	elseif args:find("%d") then
		local steps = (args:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", ", "))
		extra = (" (step%s %s)"):format(steps:find(",") and "s" or "", steps)
	elseif args ~= "" then extra = " (" .. args .. ")" end
	local old = not def and Kit.OldTest and Kit.OldTest(entry.test)
	local place = not noPlace and Q.Place(entry)
	return (def and def.title or entry.test) .. extra .. (old and " (older test)" or "")
		.. (place and (" · |cffffd040" .. place .. "|r") or "")
end

-- (A session's sidebar title, up to the app's 60; a row too narrow for it is
-- cut by its own width. Was 34, 2026-12-03: see Where.)
local function Short(name)
	name = tostring(name or "?")
	return #name > 64 and (name:sub(1, 62) .. "...") or name
end

local function Sessions(list)
	local seen, names = {}, {}
	for _, entry in ipairs(list) do
		local name = entry.session or "?"
		if not seen[name] then seen[name] = true; names[#names + 1] = name end
	end
	return names
end

-- One result: the line, the id kept as done, the log copied under its id.
local function Record(entry, result, run, oldKey)
	DoneIds()[entry.id] = true
	local logKey = run and (run.def.key .. "Log") or oldKey
	if logKey and type(CinematicDB[logKey]) == "table" then
		local copy = {}
		for i, line in ipairs(CinematicDB[logKey]) do copy[i] = line end
		CinematicDB["testQueue_" .. entry.id .. "Log"] = copy
		-- (The kit's errors after this test, written later, go here too.)
		if run then run.copyKey = "testQueue_" .. entry.id .. "Log" end
	end
	Note(("client=%s id=%s test=%s session=%q result=%s log=testQueue_%sLog"):format(Q.client, entry.id, entry.test,
		tostring(entry.session or "?"), result, entry.id))
	-- (The entries run as one with it: the same result and log, each its own line.)
	local m = MergedOf(entry)
	for _, id in ipairs(m and m.also or {}) do
		local other = ById(id)
		if other and not DoneIds()[id] then
			Record(other, ("%s (run as one with id=%s)"):format(result, entry.id), run, oldKey)
		end
	end
end

-- Old copies: dropped once their entry is out of the list (the session read it).
local function Tidy()
	local keep = {}
	for _, entry in ipairs(Entries()) do if entry.id then keep[entry.id] = true end end
	for key in pairs(CinematicDB) do
		local id = type(key) == "string" and key:match("^testQueue_(.+)Log$")
		if id and not keep[id] then CinematicDB[key] = nil end
	end
	local done = CinematicDB.testQueueDone
	if done then for id in pairs(done) do if not keep[id] then done[id] = nil end end end
	if not CinematicDB.testQueueRun then CinematicDB.testQueueExtra = nil end
end

local function State() return CinematicDB.testQueueRun end

-- The row between tests (the next one's name on the box): the two ways out.
function Q.StopButtons()
	return {
		{ label = "Stop queue", fn = function() Q.Stop() end },
		{ label = "Stop and drop rest", fn = function() Q.StopDrop() end },
	}
end

-- The next test that will run: one taken off the queue by you is passed over.
local function NextEntry(state)
	for i = (state.index or 0) + 1, #state.ids do
		local id = state.ids[i]
		if not (state.cancelled and state.cancelled[id]) then return ById(id) end
	end
end

-- The queue moved on since this login (a test resumed by its Reload button
-- ended, the next one started): it's going, not cut off. (The kit resumes a
-- test 2 s after the reload, Q.Login looks at 5 s: a test whose last steps
-- took under 3 s had ended by then, and Login wiped the queue under its own
-- "Wrapping up...", which then never wrapped up. The user, 2026-11-25.)
local live

-- "Queue 2/3 - Session: Name scaling calibration": where the queue is and
-- whose test it is (the user, 2026-11-23: "see also the session name ... so i
-- can tell what we are testing"). Said as "Session:", in its own color, on its
-- own line above the test (the user, 2026-12-02: "(Replay bench coverage
-- gaps)" in brackets read as part of the test's title; "make it more
-- obvious"). The name is the session's sidebar title, shown whole (the box
-- wraps): cut at 34, "Put Cinematic's polling loops to sleep at rest" lost
-- the words that told it from "Finish the standing-still loops" (the user,
-- 2026-12-03). Only a runaway name is cut.
local SESSION_COLOR = "|cff7fd4ff"
-- (Counted in tests, not runs: a requeued test is in ids twice. Five Requeues
-- of simhere read "Queue 5/5" as five tests, the user, 2026-12-02; now it's
-- "Queue 1/1, try 5".)
function Q.Position(state)
	local seen, at, total, tries = {}, 0, 0, 0
	local id = state.ids[state.index or 0]
	for i, each in ipairs(state.ids) do
		if not seen[each] and not (state.cancelled and state.cancelled[each]) then
			seen[each] = true
			total = total + 1
			if i <= (state.index or 0) then at = at + 1 end
		end
		if each == id and i <= (state.index or 0) then tries = tries + 1 end
	end
	return at, total, tries
end

-- The entry's queue id said too, "Queue 1/1, try 2 - q705f - Session: ..."
-- (the user, 2026-12-03: a session said "run q705f" and the box never named it).
local function Where(state, entry)
	local name = tostring(entry and SessionOf(entry) or "?")
	if #name > 80 then name = name:sub(1, 78) .. "..." end
	local at, total, tries = Q.Position(state)
	return ("Queue %d/%d%s - %s - Session: %s%s|r"):format(at, total, tries > 1 and (", try " .. tries) or "",
		tostring(entry and entry.id or "?"), SESSION_COLOR, name)
end

-- While a queue runs: the kit's Stop queue button, and every kit box starts
-- with where the queue is (the user, 2026-11-23: "always shows what test it
-- is on"; a test's own DONE box read as the end of the queue).
local function Hook(on)
	Kit.queueStop = on and function(run) Q.Stop(run) end or nil
	Kit.queueDrop = on and function(run) Q.StopDrop(run) end or nil
	Kit.queueRequeue = on and function(run) Q.Requeue(run) end or nil
	Kit.queueLater = on and function(run) Q.Later(run) end or nil
	Kit.boxPrefix = on and function()
		local state = State()
		if state and state.index and state.index > 0 then return Where(state, ById(state.ids[state.index])) .. "\n" end
	end or nil
end

-- The kit's run going now (one cut off by a /reload is still "current" there
-- until the next starts: not going).
local function Going()
	local run = Kit.Running()
	if run and not run.stopped then return run end
end

-- The end's buttons: Reload is a secure button (Forever blocks an addon's
-- ReloadUI), and the game neither makes nor shows one in a fight. Ended in a
-- fight (the user, 2026-11-23: "no reload button?", wolves on them), the box
-- says so and the button comes once the fight is over.
local endWatch = CreateFrame("Frame")
local function EndButtons(sub)
	endWatch:UnregisterAllEvents()
	local function Close()
		endWatch:UnregisterAllEvents()
		Kit.HideButtons()
		Q.HideTracker()
		if ns.PadTestBoxHide then ns.PadTestBoxHide() end
	end
	if Q.InFight() then
		Q.buttons = Kit.ShowButtons({ { label = "Close", fn = Close } })
		Q.endSub = sub .. " The Reload button comes when your fight is over."
		if ns.padTestBox and ns.padTestBox.sub then ns.padTestBox.sub:SetText(Q.endSub) if ns.padTestBox.Fit then ns.padTestBox:Fit() end end
		endWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
		endWatch:SetScript("OnEvent", function() EndButtons(sub) end)
		return
	end
	Q.endSub = sub
	if ns.padTestBox and ns.padTestBox.sub then ns.padTestBox.sub:SetText(sub) if ns.padTestBox.Fit then ns.padTestBox:Fit() end end
	-- (A test turned the gamepad UI on and it is still on: the button to turn it off.)
	local entries = { { kind = "reload" }, { label = "Close", fn = Close } }
	if Kit.PadLeftOn and Kit.PadLeftOn() then table.insert(entries, 2, { kind = "padoff" }) end
	Q.buttons = Kit.ShowButtons(entries)
end

function Q.Finish(how)
	local state = State()
	CinematicDB.testQueueRun = nil
	Hook(false)
	-- (The error window, held through the queue: open if errors came.)
	if ns.DevErrorWindowRelease then ns.DevErrorWindowRelease() end
	if not state then return end
	-- (Each test once: a requeued one is in ids twice.)
	local fails, ran, total, done, seen = 0, 0, 0, DoneIds(), {}
	for _, id in ipairs(state.ids) do
		if not seen[id] and not (state.cancelled and state.cancelled[id]) then
			seen[id] = true
			total = total + 1
			if state.failed and state.failed[id] then fails = fails + 1 end
			if done[id] then ran = ran + 1 end
		end
	end
	Note(("queue %s: %d of %d run, %d with a FAIL"):format(how, ran, total, fails))
	-- (The panel turns into the summary: every test's result and every error.)
	local errs = 0
	for _, r in pairs(state.results or {}) do errs = errs + #(r.errors or {}) + (r.extra or 0) end
	state.ended = how == "stopped" and "stopped" or (fails > 0 or errs > 0) and "failed" or "done"
	state.endWords = ("%d of %d run: %d passed, %d with a FAIL, %d error%s."):format(ran, total, ran - fails, fails, errs,
		errs == 1 and "" or "s")
	Q.lastState = state
	if tracker and tracker:IsShown() then Q.UpdateTracker() end
	local left = #Q.Pending()
	local sub = (state.kept and ("%s is kept in the queue: log in on the right character and it's offered there. ")
			:format(state.kept) or "")
		.. "Reload to save the results for the sessions" .. (state.endReload and (" and " .. state.endReload) or "")
		.. "." .. (Q.awayWords and (" " .. Q.awayWords .. ".")
			or left > 0 and (" %d left for later."):format(left) or "")
	Box(("Test queue %s: %d of %d run, %d with a FAIL."):format(how, ran, total, fails), sub,
		fails > 0 and 1 or 0.3, fails > 0 and 0.4 or 1, 0.3)
	EndButtons(sub)
	ns.Print(("test queue %s; reload to save the results."):format(how))
end

-- Not in a fight: each test starts out of one (the user, 2026-11-23: a test
-- that needs no fight, started while you're still in the last one's, fails
-- on what the game blocks in fights). A test that needs a fight asks for
-- one after it starts. Start anyway on the box skips the wait.
local fightWatch = CreateFrame("Frame")
function Q.InFight()
	local ok, lock = pcall(InCombatLockdown)
	local ok2, combat = pcall(UnitAffectingCombat, "player")
	return (ok and lock == true) or (ok2 and combat == true)
end

local function FightOver(force)
	fightWatch:UnregisterAllEvents()
	local state = State()
	if not state or state.stopped or not state.waitingFight then return end
	Note(("%s: id=%s"):format(force and "started anyway in the fight" or "fight over, starting", state.waitingFight))
	state.waitingFight = nil
	state.fightOk = force or nil
	Kit.HideButtons()
	state.index = state.index - 1 -- (Next takes the same one again)
	Q.Next()
end

function Q.WaitFight(state, entry)
	state.waitingFight = entry.id
	Note(("waiting for the fight to end before id=%s (%d/%d)"):format(entry.id, state.index, #state.ids))
	Box(("%s\n%s"):format(Where(state, entry), Title(entry)),
		"Waiting for your fight to end: it starts as soon as you're out of combat.", 1, 0.6, 0.3)
	Q.buttons = Kit.ShowButtons({ { label = "Start anyway", big = true, fn = function() FightOver(true) end },
		{ label = "Stop queue", fn = function() Q.Stop() end } })
	fightWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
	fightWatch:SetScript("OnEvent", function() FightOver(false) end)
end

-- The parts wanted but not running: left out by an earlier test (Gating
-- leaves Visions, Cameras, Style and Atmosphere out for one reload, then
-- ticks them back on), so every test after it skipped what needs them (the
-- 2026-11-25 run qa412: "Style isn't loaded"). Sorted, by name.
function Q.PartsToLoad()
	local out = {}
	if not (type(ns.MODULE_KEYS) == "table" and ns.ModuleWanted and ns.ModuleLoaded) then return out end
	for name in pairs(ns.MODULE_KEYS) do
		if ns.ModuleWanted(name) and not ns.ModuleLoaded(name) then out[#out + 1] = name end
	end
	table.sort(out)
	return out
end

local function PartNames(parts)
	local names = {}
	for i, name in ipairs(parts) do names[i] = name:sub(1, 1):upper() .. name:sub(2) end
	return table.concat(names, ", ")
end

-- The Reload before the next test: the same one again after it (Q.Login).
function Q.WaitReload(state, entry, parts)
	local where = Where(state, entry)
	state.index = state.index - 1 -- (Next takes the same one again)
	state.reloadFor, state.reloadedFor = entry.id, entry.id
	Note(("reload first for id=%s: %s wanted but not loaded"):format(entry.id, table.concat(parts, ", ")))
	Box(("%s\n%s"):format(where, Title(entry)),
		("Click Reload first: %s, left out by an earlier test, load again at the reload. The queue goes on after it.")
			:format(PartNames(parts)), 1, 0.82, 0)
	Q.buttons = Kit.ShowButtons({ { kind = "reload" }, { label = "Stop queue", fn = function() Q.Stop() end } })
end

function Q.Next()
	local state = State()
	if not state or state.stopped then return end
	if Going() then return end -- (one at a time)
	live = true
	state.index = (state.index or 0) + 1
	local id = state.ids[state.index]
	if not id then return Q.Finish("done") end
	local entry = ById(id)
	if not entry or (state.cancelled and state.cancelled[id]) then return Q.Next() end
	if (Kit.Has(entry.test) or (Kit.OldTest and Kit.OldTest(entry.test))) and not state.fightOk and Q.InFight() then
		return Q.WaitFight(state, entry)
	end
	state.fightOk = nil
	-- (A part an earlier test left out and ticked back on loads only at a
	-- reload: the queue's Reload first, once per test.)
	local parts = Q.PartsToLoad()
	if #parts > 0 then
		if state.reloadedFor ~= id then return Q.WaitReload(state, entry, parts) end
		Note(("still not loaded after the reload for id=%s: %s; starting anyway"):format(id, table.concat(parts, ", ")))
	end
	if not Kit.Has(entry.test) and Kit.OldTest and Kit.OldTest(entry.test) then
		return Q.StartOld(state, entry)
	end
	if not Kit.Has(entry.test) then
		Q.KeepResult(entry, "skipped", nil, "not a kit test: passed over")
		Record(entry, "NOT-A-KIT-TEST")
		state.failed = state.failed or {}
		state.failed[id] = true
		return Q.Next()
	end
	state.current = id
	local kind, words, act, where = Q.Needs(entry.test, entry)
	Box(("%s\n%s"):format(Where(state, entry), Title(entry)),
		-- (Unknown said as unknown, not "Needs you": the 10:31 run, no catalog.)
		-- (Needs you: what you'll do first, 2026-12-03.)
		("%s. From %s%s. Starting..."):format(kind == "off" and "Hands off: nothing to do"
			or kind == "you" and ("YOU'LL NEED TO: " .. (act or ("be " .. tostring(where or words)))
				.. (act and where and ("; be: " .. where) or ""))
			or ("Not known if it needs you (" .. words .. ")"),
			SessionOf(entry), entry.note and entry.note ~= "" and (" (" .. entry.note .. ")") or ""),
		kind == "off" and 0.4 or 1, kind == "off" and 1 or 0.82, kind == "off" and 0.55 or 0)
	Kit.ShowButtons(Q.StopButtons())
	C_Timer.After(GAP, function()
		local now = State()
		if now ~= state or state.stopped or state.current ~= id or Going() then return end
		Kit.HideButtons()
		Note(("start id=%s test=%s args=%q (%d/%d)"):format(id, entry.test, ArgsOf(entry), state.index, #state.ids))
		Kit.Start(entry.test, ArgsOf(entry))
		-- (A test with nothing to wait for ends inside Kit.Start: onFinish
		-- recorded it and cleared current, the next is on its way. kitcheck
		-- 1 2 got a second, DID-NOT-START line, 2026-11-23.)
		if state.current == id and not Going() then
			Q.KeepResult(entry, "skipped", nil, "didn't start")
			Record(entry, "DID-NOT-START")
			state.current = nil
			Q.Next()
		end
	end)
end

-- An older test going: the strip at the top --------------------------------------
local strip
local function Strip()
	if strip then return strip end
	strip = CreateFrame("Frame")
	strip:SetFrameStrata("FULLSCREEN_DIALOG")
	strip:SetSize(940, 40)
	strip:SetPoint("TOP", UIParent, "TOP", 0, -14)
	local edge = strip:CreateTexture(nil, "BACKGROUND", nil, -8)
	edge:SetPoint("TOPLEFT", -2, 2)
	edge:SetPoint("BOTTOMRIGHT", 2, -2)
	edge:SetColorTexture(0.55, 0.7, 1, 1)
	local fill = strip:CreateTexture(nil, "BACKGROUND", nil, -7)
	fill:SetAllPoints()
	fill:SetColorTexture(0.035, 0.035, 0.045, 1)
	strip.text = strip:CreateFontString(nil, "OVERLAY")
	local ok, font = pcall(function() return (_G.GameFontNormal:GetFont()) end)
	strip.text:SetFont(ok and font or "Fonts\\FRIZQT__.TTF", 13, "")
	strip.text:SetJustifyH("LEFT")
	strip.text:SetPoint("LEFT", 14, 0)
	strip.text:SetWidth(560)
	strip.done = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
	strip.done:SetSize(110, 26)
	strip.done:SetText("Done")
	strip.done:SetScript("OnClick", function() Q.OldDone() end)
	strip.stop = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
	strip.stop:SetSize(104, 26)
	strip.stop:SetText("Stop queue")
	strip.stop:SetPoint("RIGHT", strip, "RIGHT", -8, 0)
	strip.stop:SetScript("OnClick", function() Q.Stop() end)
	strip.done:SetPoint("RIGHT", strip.stop, "LEFT", -6, 0)
	strip.report = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
	strip.report:SetSize(110, 26)
	strip.report:SetText("Report issue")
	strip.report:SetPoint("RIGHT", strip.done, "LEFT", -6, 0)
	strip.report:SetScript("OnClick", function()
		local state = State()
		local entry = state and state.old and ById(state.current)
		if entry then Q.OpenReport({ entry = entry }) end
	end)
	return strip
end
local function ShowStrip(state, entry)
	local bar = Strip()
	bar:SetScale(UIParent:GetEffectiveScale())
	bar.text:SetText(("%s - |cffffffff%s|r\n|cff9fb8ffWhen its box says it's finished, click Done.|r"):format(
		Where(state, entry), Title(entry)))
	bar:Show()
	Q.strip = bar
end
local function HideStrip() if strip then strip:Hide() end end
Q.HideStrip = HideStrip

-- Report an issue -----------------------------------------------------------------
local report
local function ReportBox()
	if report then return report end
	report = CreateFrame("Frame")
	report:SetFrameStrata("FULLSCREEN_DIALOG")
	report:SetFrameLevel(200)
	report:SetSize(580, 250)
	report:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	report:EnableMouse(true)
	local edge = report:CreateTexture(nil, "BACKGROUND", nil, -8)
	edge:SetPoint("TOPLEFT", -2, 2)
	edge:SetPoint("BOTTOMRIGHT", 2, -2)
	edge:SetColorTexture(1, 0.45, 0.35, 1)
	local fill = report:CreateTexture(nil, "BACKGROUND", nil, -7)
	fill:SetAllPoints()
	fill:SetColorTexture(0.035, 0.035, 0.045, 1)
	local ok, font = pcall(function() return (_G.GameFontNormal:GetFont()) end)
	font = ok and font or "Fonts\\FRIZQT__.TTF"
	report.title = report:CreateFontString(nil, "OVERLAY")
	report.title:SetFont(font, 18, "")
	report.title:SetPoint("TOPLEFT", 20, -16)
	report.title:SetText("Report an issue with this test")
	report.what = report:CreateFontString(nil, "OVERLAY")
	report.what:SetFont(font, 13, "")
	report.what:SetTextColor(0.75, 0.75, 0.75)
	report.what:SetJustifyH("LEFT")
	report.what:SetWidth(540)
	report.what:SetPoint("TOPLEFT", 20, -44)
	-- (The typing box sits under the "what" text, however many lines it wraps to;
	-- Q.OpenReport grows the box to fit.)
	local back = report:CreateTexture(nil, "BORDER")
	back:SetColorTexture(1, 1, 1, 0.07)
	back:SetPoint("TOPLEFT", report.what, "BOTTOMLEFT", 0, -10)
	back:SetSize(540, 86)
	report.back = back
	report.input = CreateFrame("EditBox", nil, report)
	report.input:SetMultiLine(true)
	report.input:SetFont(font, 14, "")
	report.input:SetTextColor(1, 1, 1)
	report.input:SetAutoFocus(false)
	report.input:SetMaxLetters(400)
	report.input:SetSize(528, 80)
	report.input:SetPoint("TOPLEFT", back, "TOPLEFT", 6, -4)
	report.input:SetScript("OnEscapePressed", function() Q.CloseReport() end)
	report.hint = report:CreateFontString(nil, "OVERLAY")
	report.hint:SetFont(font, 12, "")
	report.hint:SetTextColor(0.5, 0.5, 0.5)
	report.hint:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 0, -6)
	report.hint:SetText("What's wrong? The session that made the test reads it after your next reload.")
	report.buttons = {}
	local function Button(label, width, fn)
		local button = CreateFrame("Button", nil, report, "UIPanelButtonTemplate")
		button:SetSize(width, 28)
		button:SetText(label)
		button:SetScript("OnClick", fn)
		report.buttons[label] = button
		return button
	end
	local cancel = Button("Cancel", 90, function() Q.CloseReport() end)
	cancel:SetPoint("BOTTOMRIGHT", report, "BOTTOMRIGHT", -16, 14)
	local skip = Button("Send and skip step", 160, function() Q.SendReport(true) end)
	skip:SetPoint("RIGHT", cancel, "LEFT", -8, 0)
	local send = Button("Send, keep going", 150, function() Q.SendReport(false) end)
	send:SetPoint("RIGHT", skip, "LEFT", -8, 0)
	return report
end

-- ctx: { run = a kit run } or { entry = an older test's queue entry }.
function Q.OpenReport(ctx)
	local box = ReportBox()
	box.ctx = ctx
	local what
	local run = ctx.run
	if run then
		what = ("|cffffffff%s|r, step %s/%d%s"):format(run.def.title or run.def.name, tostring(run.stepNumber or "-"),
			#run.def.steps, run.step and (" (" .. tostring(run.step.key) .. ")") or "")
		if run.asked then what = what .. "\n|cff9a9a9aIt asked: " .. run.asked .. "|r" end
	else
		what = ("|cffffffff%s|r, an older test (no steps the queue can see)"):format(Title(ctx.entry))
	end
	local state = State()
	local entry = ctx.entry or (state and state.current and ById(state.current))
	if entry then what = what .. ("\n|cff9a9a9aQueued by %s|r"):format(tostring(entry.session or "?")) end
	box.entry = entry
	box.what:SetText(what)
	-- 44 above the text, 10 gap, 86 typing box, ~20 hint, ~54 buttons and margin.
	box:SetHeight(math.max(250, 44 + (box.what:GetStringHeight() or 0) + 10 + 86 + 20 + 54))
	box.input:SetText("")
	box.buttons["Send and skip step"]:SetShown(run ~= nil and run.step ~= nil)
	box:SetScale(UIParent:GetEffectiveScale())
	box:Show()
	box.input:SetFocus()
	Q.reportBox = box
	return box
end

function Q.CloseReport()
	if report then
		report.input:ClearFocus()
		report:Hide()
	end
end

function Q.SendReport(skip)
	local box = report
	if not (box and box.ctx) then return end
	local msg = (box.input:GetText() or ""):gsub("[\r\n]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "" then msg = "(no message)" end
	local run, entry = box.ctx.run, box.entry
	local test = run and run.def.name or (entry and entry.test) or "?"
	local step = run and (("%s/%d:%s"):format(tostring(run.stepNumber or "-"), #run.def.steps,
		tostring(run.step and run.step.key or "-"))) or "older"
	if run and Kit.Running() == run then
		run:Log(("ISSUE reported by you at step %s: %s%s"):format(step, msg,
			run.asked and (" (it asked: " .. run.asked .. ")") or ""))
	end
	Note(("issue client=%s id=%s test=%s step=%s msg=%q"):format(Q.client, entry and entry.id or "-", test, step, msg))
	Q.CloseReport()
	ns.Print("issue noted for " .. test .. (entry and (", " .. tostring(entry.session or "")) or "")
		.. ": the session reads it after your next reload.")
	if skip and run and Kit.Running() == run and not run.stopped then run:SkipStep() end
end

Kit.reportIssue = function(run) Q.OpenReport({ run = run }) end

-- (Its run, through Slash.lua like a typed command. Offline checks swap it.)
Q.RunOld = function(test, args)
	if ns.HandleSlash then ns.HandleSlash("debug " .. test .. (args ~= "" and (" " .. args) or "")) end
end

function Q.StartOld(state, entry)
	state.current, state.old = entry.id, true
	local _, words = Q.Needs(entry.test, entry)
	Box(("%s\n%s"):format(Where(state, entry), Title(entry)),
		("Older test: %s. From %s%s. Starting..."):format(words, entry.session or "?",
			entry.note and entry.note ~= "" and (" (" .. entry.note .. ")") or ""), 0.55, 0.7, 1)
	Kit.ShowButtons(Q.StopButtons())
	C_Timer.After(GAP, function()
		local now = State()
		if now ~= state or state.stopped or state.current ~= entry.id then return end
		Kit.HideButtons()
		Note(("start id=%s test=%s args=%q (%d/%d, older test)"):format(entry.id, entry.test, entry.args or "",
			state.index, #state.ids))
		ShowStrip(state, entry)
		local ok, err = pcall(Q.RunOld, entry.test, entry.args or "")
		if not ok then Note("  its command failed: " .. tostring(err)) end
	end)
end

-- Done on the strip: its log copied apart (PASS / FAIL counted), on to the next.
local function OldResult(entry, how)
	local old = Kit.OldTest(entry.test) or {}
	local pass, fail = 0, 0
	for _, line in ipairs(old.logKey and CinematicDB[old.logKey] or {}) do
		if type(line) == "string" and not line:find("verdicts:", 1, true) then
			if line:find("%f[%w]PASS%f[%W]") then pass = pass + 1 end
			if line:find("%f[%w]FAIL%f[%W]") then fail = fail + 1 end
		end
	end
	Q.KeepResult(entry, how ~= "done" and "stopped" or fail > 0 and "fail" or "pass", { pass = pass, fail = fail, skip = 0 })
	Record(entry, ("%s pass=%d fail=%d (older test, %s)"):format(how == "done" and "RAN" or "STOPPED", pass, fail,
		how == "done" and "Done clicked" or "the queue stopped; it may still be going: type its command again to stop it"),
		nil, old.logKey)
	return pass, fail
end

function Q.OldDone()
	local state = State()
	if not (state and state.old and state.current) then HideStrip() return end
	local entry = ById(state.current)
	state.current, state.old = nil, nil
	HideStrip()
	if not entry then return Q.Next() end
	local pass, fail = OldResult(entry, "done")
	if fail > 0 then state.failed = state.failed or {}; state.failed[entry.id] = true end
	local nextEntry = NextEntry(state)
	Box(("%s\n%s done: %d PASS, %d FAIL lines."):format(Where(state, entry), Title(entry), pass, fail),
		nextEntry and ("Next: %s, from %s. Starting in a moment..."):format(Title(nextEntry), tostring(nextEntry.session or "?"))
			or "That was the last one. Wrapping up...",
		fail > 0 and 1 or 0.3, fail > 0 and 0.4 or 1, 0.3)
	C_Timer.After(GAP, Q.Next)
end

function Q.Stop(run)
	local state = State()
	if not state then return end
	state.stopped = true
	fightWatch:UnregisterAllEvents()
	state.waitingFight = nil
	if state.old and state.current then
		local entry = ById(state.current)
		state.current, state.old = nil, nil
		HideStrip()
		if entry then OldResult(entry, "stopped") end
	end
	if run and Going() == run then
		Kit.Finish(run, false) -- (onFinish records it, then sees stopped)
	end
	Q.Finish("stopped")
end

-- Requeue (the user, 2026-11-23: "in case i mess up a test"): the test going
-- is stopped with no result line and no done mark, and put back at the end of
-- this queue; the next one starts. Stop queue before it comes round leaves it
-- waiting for the next /reload, like any test not run.
function Q.Requeue(run)
	local state = State()
	if not (state and state.current and not state.stopped) then return end
	local entry = ById(state.current)
	if not entry or (run and entry.test ~= run.def.name) then return end
	state.current = nil -- (onFinish passes it by: nothing recorded)
	state.ids[#state.ids + 1] = entry.id
	state.requeued = state.requeued or {}
	state.requeued[entry.id] = true
	Note(("requeued by you: id=%s test=%s at step %s (%d/%d), runs again at the end"):format(entry.id, entry.test,
		tostring(run and run.stepNumber or "-"), state.index or 0, #state.ids))
	if run and Going() == run then
		run:Log("REQUEUED by you at step " .. tostring(run.stepNumber or "-") .. ": this run doesn't count")
		Kit.Finish(run, false)
	end
	local nextEntry = NextEntry(state)
	-- (The whole test again, as queued: its settings put back by the stop, then
	-- every step from the first. A quick hands-off first step lands you on the
	-- same YOUR TURN step at once, which read as "just that one step".)
	local steps = run and run.steps and #run.steps
	local again = ("it starts over from its first step%s, your settings as before it"):format(
		steps and steps > 1 and (" (all %d)"):format(steps) or "")
	Box(("%s\n%s requeued: %s."):format(Where(state, entry), Title(entry), again),
		nextEntry and nextEntry ~= entry and ("At the end of the queue. Next: %s, from %s. Starting in a moment...")
			:format(Title(nextEntry), tostring(nextEntry.session or "?")) or "Starting it over in a moment...", 1, 0.82, 0)
	Kit.ShowButtons(Q.StopButtons())
	C_Timer.After(GAP, Q.Next)
end

-- Later (the user, 2026-12-03: "stop the test on the current character but
-- keep it in the queue for another"; Requeue only ran it again here, and Stop
-- queue or a logout marks it done): the test going is stopped with no result
-- line and no done mark, the queue ends, and every test not run (this one
-- with them) waits for the next login or /reload, on whichever character.
function Q.Later(run)
	local state = State()
	if not (state and state.current and not state.stopped) then return end
	local entry = ById(state.current)
	if not entry or (run and entry.test ~= run.def.name) then return end
	state.current = nil -- (onFinish passes it by: nothing recorded)
	state.kept = Title(entry)
	if state.requeued then state.requeued[entry.id] = nil end
	Note(("kept for later by you: id=%s test=%s at step %s (%d/%d), still queued"):format(entry.id, entry.test,
		tostring(run and run.stepNumber or "-"), state.index or 0, #state.ids))
	if run and Going() == run then
		run:Log("KEPT FOR LATER by you at step " .. tostring(run.stepNumber or "-") .. ": this run doesn't count, the test stays queued")
		Kit.Finish(run, false)
	end
	Q.Stop()
end

-- Taking tests off the queue (the user, 2026-12-16: "there is no way to
-- unqueue a test"). A test not run yet is marked done with the result line
-- CANCELLED by you, so the session waiting on it sees it ended (testqueue.py
-- wait prints it) and it's never offered again. Mid-run, it stays in the
-- run's list (the panel shows it SKIPPED) and Q.Next passes it by.
local CANCELLED = "CANCELLED by you (taken off the queue before it ran)"
function Q.Cancel(entry)
	if not (entry and entry.id) then return end
	Record(entry, CANCELLED)
end

-- One waiting test of the run going. False when it can't be: it is the one
-- going, it has a result, or no run.
function Q.Unqueue(id)
	local state = State()
	if not (state and id and not state.stopped and not state.ended) then return false end
	if state.current == id or (state.results and state.results[id]) then return false end
	local waiting = false
	for i = (state.index or 0) + 1, #state.ids do
		if state.ids[i] == id then waiting = true break end
	end
	local entry = ById(id)
	if not (waiting and entry) then return false end
	state.cancelled = state.cancelled or {}
	state.cancelled[id] = true
	if state.requeued then state.requeued[id] = nil end
	Q.KeepResult(entry, "skipped", nil, "cancelled by you")
	Q.Cancel(entry)
	Note(("cancelled by you: id=%s test=%s, taken off the queue"):format(id, entry.test))
	if tracker and tracker:IsShown() then Q.UpdateTracker() end
	return true
end

-- Every waiting test of the run going: how many.
function Q.DropRest()
	local state = State()
	if not state then return 0 end
	local ids, n = {}, 0
	for i = (state.index or 0) + 1, #state.ids do ids[#ids + 1] = state.ids[i] end
	for _, id in ipairs(ids) do if Q.Unqueue(id) then n = n + 1 end end
	return n
end

-- Stop queue, and the rest off the queue too (Stop queue alone leaves them
-- for the next /reload).
function Q.StopDrop(run)
	Q.DropRest()
	Q.Stop(run)
end

-- The kit's end of a run: this queue's, if it's the one going.
Kit.onFinish = function(run, done, summary)
	local state = State()
	if not (state and state.current) then return end
	local entry = ById(state.current)
	if not entry or entry.test ~= run.def.name then return end
	state.current = nil
	live = true
	if run.fail > 0 then state.failed = state.failed or {}; state.failed[entry.id] = true end
	Q.KeepResult(entry, run.fail > 0 and "fail" or done and "pass" or "stopped", run)
	if state.requeued then state.requeued[entry.id] = nil end
	Record(entry, ("%s pass=%d fail=%d skip=%d (%s)"):format(done and "DONE" or "STOPPED", run.pass, run.fail, run.skip,
		tostring(summary or "")), run)
	if state.stopped then return end
	-- (Between tests: this one's result and what comes next, never "/reload".)
	local nextEntry = NextEntry(state)
	Box(("%s\n%s %s: %d pass, %d fail, %d skip."):format(Where(state, entry), Title(entry),
		done and "done" or "stopped", run.pass, run.fail, run.skip),
		nextEntry and ("Next: %s, from %s (%s). Starting in a moment..."):format(Title(nextEntry), tostring(nextEntry.session or "?"),
			({ off = "hands off", you = "needs you" })[Q.Needs(nextEntry.test, nextEntry)] or "not known if it needs you")
			or "That was the last one. Wrapping up...",
		run.fail > 0 and 1 or 0.3, run.fail > 0 and 0.4 or 1, 0.3)
	Kit.ShowButtons(nextEntry and Q.StopButtons() or {})
	C_Timer.After(GAP, Q.Next)
end

-- Which group a test runs in (the user, 2026-11-25: "stuff that is quick and
-- doesnt require a reload could go first"): 1 hands off (and names passed
-- over), 2 needs you, 3 has a Reload click of its own, 4 leaves parts out
-- (the test's leavesPartsOut, Gating's: every test after it waits on the
-- queue's Reload, so it goes last), 5 last of all (lastInQueue, the addon
-- kit: its last Reload, your addons back, is the queue's own at the end).
function Q.Group(entry)
	local def = Kit.Has(entry.test)
	if def and def.lastInQueue then return 5 end
	if def and def.leavesPartsOut then return 4 end
	local cat = type(ns.TestQueueCatalog) == "table" and ns.TestQueueCatalog[entry.test]
	local reloads = Q.RunAsks and select(2, Q.RunAsks(entry.test, entry)) or (cat and tonumber(cat.reloads) or 0)
	if reloads > 0 then return 3 end
	local kind = Q.Needs(entry.test, entry)
	if kind == "you" or kind == "older" then return 2 end
	return 1
end

-- The entries by group, the queued order kept inside each.
function Q.Order(list)
	local keyed = {}
	for i, entry in ipairs(list) do keyed[i] = { entry = entry, group = Q.Group(entry), at = i } end
	table.sort(keyed, function(a, b)
		if a.group ~= b.group then return a.group < b.group end
		return a.at < b.at
	end)
	local out = {}
	for i, k in ipairs(keyed) do out[i] = k.entry end
	return out
end

-- One run for a test that takes every entry's words at once (mergeArgs: the
-- addon kit; the user, 2026-11-25: "so many reloads to turn addons on, turn
-- them off"): its entries become the first one's run, their words joined
-- (one with none: every addon), so one baseline and one put-back for all.
-- An entry for steps (a number or a step's key in its words: the queue keeps
-- keys since 2026-12-03) runs on its own.
-- Returns the list and { [first id] = { args, also = { ids }, sessions } }.
local function NamesStep(def, args)
	if args:find("%d") then return true end
	for word in args:gmatch("%S+") do
		for _, step in ipairs(def.steps or {}) do
			if step.key == word then return true end
		end
	end
	return false
end
function Q.Merge(list)
	local out, groups, first = {}, {}, {}
	for _, entry in ipairs(list) do
		local def = Kit.Has(entry.test)
		local args = entry.args or ""
		if def and def.mergeArgs and not NamesStep(def, args) then
			local lead = first[entry.test]
			if not lead then
				lead = entry
				first[entry.test] = entry
				groups[entry.id] = { words = {}, seen = {}, also = {}, sessions = {}, named = {} }
				out[#out + 1] = entry
			else
				local g = groups[lead.id]
				g.also[#g.also + 1] = entry.id
			end
			local g = groups[lead.id]
			local session = entry.session or "?"
			if not g.named[session] then g.named[session] = true; g.sessions[#g.sessions + 1] = session end
			if not args:find("%S") then g.all = true end
			for word in args:gmatch("%S+") do
				if not g.seen[word:lower()] then g.seen[word:lower()] = true; g.words[#g.words + 1] = word end
			end
		else
			out[#out + 1] = entry
		end
	end
	local merged = {}
	for id, g in pairs(groups) do
		if #g.also > 0 then
			merged[id] = { args = g.all and "" or table.concat(g.words, " "), also = g.also,
				sessions = table.concat(g.sessions, " + ") }
		end
	end
	return out, merged
end

-- A test's last Reload left for the queue's own at the end (lastInQueue: the
-- addon kit's "your addons back"), only when nothing runs after it. True when
-- the queue takes it; the words go on the end box.
function Q.FoldReload(words)
	local state = State()
	if not (state and state.current and not state.stopped) then return false end
	if state.ids[(state.index or 0) + 1] then return false end
	state.endReload = words
	Note(("id=%s: its last Reload is the queue's at the end (%s)"):format(state.current, tostring(words)))
	return true
end

-- Runs the given entries (default: every queued one): quick ones first (Q.Order).
function Q.Start(list)
	if Going() or State() then
		ns.Print("test queue: a test is running; stop it first.")
		return
	end
	local merged
	-- (Only the ones for where you are: the rest wait for their place, named.)
	local here, away = {}, {}
	for _, entry in ipairs(list or Q.Pending()) do
		if Q.HereFor(entry) then here[#here + 1] = entry else away[#away + 1] = entry end
	end
	Q.awayWords = nil
	if #away > 0 then
		local places, seen = {}, {}
		for _, entry in ipairs(away) do
			local place = Q.Place(entry)
			if place and not seen[place] then seen[place] = true places[#places + 1] = place end
		end
		Q.awayWords = ("%d wait%s for: %s"):format(#away, #away == 1 and "s" or "", table.concat(places, "; "))
		Note("not here: " .. Q.awayWords)
	end
	list, merged = Q.Merge(Q.Order(here))
	if #list == 0 then
		ns.Print("test queue: nothing to run here." .. (Q.awayWords and (" " .. Q.awayWords) or ""))
		return
	end
	local ids = {}
	for i, entry in ipairs(list) do ids[i] = entry.id end
	CinematicDB.testQueueRun = { ids = ids, index = 0, results = {}, merged = merged }
	for id, m in pairs(merged) do
		Note(("run as one: id=%s with %s, args=%q"):format(id, table.concat(m.also, ", "), m.args))
	end
	began = GetTime()
	Hook(true)
	Q.ShowTracker()
	Note(("queue start: %d test(s) from %s"):format(#ids, table.concat(Sessions(list), ", ")))
	Q.Next()
end

-- The picker -------------------------------------------------------------------
-- (The user, 2026-11-23: "let justified", "say if i need any input or need to
-- be in a place", "show all possible test", "run groups of tests ... ones that
-- dont require any input or ... one that does", "really make it look nice".)
-- A panel of its own: the queued tests first, then every other kit test, one
-- row each: a check box, the test, whose it is, a Hands off / Needs you pill,
-- and under it what it needs (where to be, what it asks). Check groups with
-- the buttons at the bottom, Run checked.
-- (Rows are as tall as their lines: a queued one says Session, Do and Be, each
-- on its own line, the user 2026-12-06: "better list ... session, what i need
-- to do, where i need to be"; on one line the "be:" was cut off. AREA: the
-- list's height; VISIBLE: rows made, enough for AREA of one-line rows.)
local W, ROW_H, LINE, AREA, TOP, BOTTOM = 800, 40, 16, 440, 76, 60
local MIN_W, MIN_AREA = 780, 120
local VISIBLE = 24 -- (rows made: enough for the tallest the window can be, of one-line rows)
local MAX_AREA = VISIBLE * ROW_H
local PILL = {
	off = { "Hands off", 0.35, 0.85, 0.45 },
	you = { "Needs you", 1, 0.72, 0.2 },
	unknown = { "Unknown", 0.6, 0.6, 0.6 },
	older = { "Older test", 0.55, 0.7, 1 },
	elsewhere = { "Other client", 0.75, 0.55, 1 },
	away = { "Go there first", 1, 0.82, 0.25 }, -- (its zone or class isn't yours now: Q.Place)
}
local panel, open
local model = { items = {}, checked = {}, offset = 0 }

local function FontPath()
	local ok, path = pcall(function() return (_G.GameFontNormal:GetFont()) end)
	return ok and path or "Fonts\\FRIZQT__.TTF"
end

local function Text(parent, size, r, g, b, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFont(FontPath(), size, "")
	fs:SetTextColor(r, g, b)
	fs:SetJustifyH("LEFT")
	if fs.SetWordWrap then fs:SetWordWrap(false) end
	return fs
end

-- (sub: the draw order inside a layer. The gold edge and the dark fill both
-- sat on BACKGROUND 0 and the edge drew on top: a yellow panel, 2026-11-23.)
local function Fill(parent, layer, r, g, b, a, sub)
	local tex = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
	tex:SetColorTexture(r, g, b, a or 1)
	return tex
end

local function Key(item) return item.entry and item.entry.id or ("t:" .. item.name) end

local function CheckedCount()
	local n = 0
	for _, item in ipairs(model.items) do
		if item.kind == "test" and model.checked[Key(item)] then n = n + 1 end
	end
	return n
end

local Refresh -- (below)

local function MakeRow(i)
	local row = CreateFrame("Button", nil, panel)
	row:SetSize(W - 24, ROW_H)
	row:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -(TOP + (i - 1) * ROW_H))
	row.hl = Fill(row, "HIGHLIGHT", 1, 1, 1, 0.05)
	row.hl:SetAllPoints()
	row.line = Fill(row, "BORDER", 1, 1, 1, 0.06)
	row.line:SetPoint("BOTTOMLEFT", 10, 0)
	row.line:SetPoint("BOTTOMRIGHT", -4, 0)
	row.line:SetHeight(1)
	-- (A Needs you row's orange edge: seen without reading.)
	row.mark = Fill(row, "BORDER", 1, 0.6, 0.18, 1)
	row.mark:SetPoint("TOPLEFT", 2, -3)
	row.mark:SetPoint("BOTTOMLEFT", 2, 3)
	row.mark:SetWidth(3)
	row.mark:Hide()
	row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.check:SetSize(24, 24)
	row.check:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -8)
	row.title = Text(row, 15, 1, 1, 1)
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 42, -5)
	row.title:SetPoint("TOPRIGHT", row, "TOPRIGHT", -100, -5)
	-- (lines[1] is row.detail: the one line a hands-off kit row has.)
	row.lines = {}
	for n = 1, 3 do
		local line = Text(row, 12, 0.55, 0.55, 0.55)
		line:SetPoint("TOPLEFT", row, "TOPLEFT", 42, -23 - (n - 1) * LINE)
		line:SetPoint("TOPRIGHT", row, "TOPRIGHT", -38, -23 - (n - 1) * LINE)
		row.lines[n] = line
	end
	row.detail = row.lines[1]
	row.pill = CreateFrame("Frame", nil, row)
	row.pill:SetSize(84, 20)
	row.pill:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -4)
	row.pill.back = Fill(row.pill, "BACKGROUND", 1, 1, 1, 0.15)
	row.pill.back:SetAllPoints()
	row.pill.text = Text(row.pill, 12, 1, 1, 1)
	row.pill.text:SetPoint("CENTER")
	if row.pill.text.SetJustifyH then row.pill.text:SetJustifyH("CENTER") end
	row.header = Text(row, 13, 1, 0.82, 0)
	row.header:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 12, 7)
	local function Toggle()
		local item = row.item
		if not item or item.kind == "header" then return end
		local key = Key(item)
		model.checked[key] = not model.checked[key] or nil
		Refresh()
	end
	row.Toggle = Toggle
	row:SetScript("OnClick", Toggle)
	row.check:SetScript("OnClick", Toggle)
	row:SetScript("OnEnter", function(self)
		local item = self.item
		if not item or item.kind == "header" or not GameTooltip then return end
		local def = Kit.Has(item.name)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(Title(item.entry or { test = item.name }), 1, 1, 1)
		if def and def.about then GameTooltip:AddLine(def.about, 0.8, 0.8, 0.8, true) end
		for _, line in ipairs(Q.RowLines(item)) do GameTooltip:AddLine(line, 1, 1, 1, true) end
		local _, words = Q.Needs(item.name, item.entry)
		GameTooltip:AddLine(words, 0.6, 0.6, 0.6, true)
		GameTooltip:AddLine("/cine debug " .. item.name .. (item.entry and (item.entry.args or "") ~= "" and (" " .. item.entry.args) or ""),
			0.5, 0.5, 0.5)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	return row
end

-- A row's lines under its title: Session (queued ones), Do, Be, each its own
-- line in its own color, the label first (the user, 2026-12-06: "better list
-- ... session, what i need to do, where i need to be"). A hands-off kit row
-- that nobody queued keeps one line, its Do.
local GREY, DIM = "|cff8c8c8c", "|cff6e6e6e"
function Q.RowLines(item)
	local entry = item.entry
	local kind, words, act, where = Q.Needs(item.name, entry)
	local def = Kit.Has(item.name)
	local lines = {}
	if entry then
		lines[#lines + 1] = SESSION_COLOR .. "Session:|r |cffd8d8d8" .. Short(SessionOf(entry)) .. "|r"
			.. ((entry.note or "") ~= "" and ("  |cff4a4a4a-|r  " .. DIM .. entry.note .. "|r") or "")
	end
	local doLine
	if kind == "you" then
		doLine = act and ("|cffff9a2eDo: " .. act .. "|r") or (GREY .. "Do: nothing once you're there|r")
	elseif kind == "off" then
		doLine = "|cff5fbf6eDo: nothing, hands off|r"
			.. (def and (" " .. DIM .. ("(%d step%s)|r"):format(#def.steps, #def.steps == 1 and "" or "s")) or "")
	elseif kind == "older" then
		local old = Kit.OldTest(item.name)
		where = entry and (entry.needs or "") ~= "" and entry.needs or nil
		doLine = "|cffff9a2eDo: click Done when its box says it's finished|r"
			.. (old and old.file and ("  |cff5a5a5a" .. old.file .. "|r") or "")
	else
		doLine = GREY .. "Do: ? " .. tostring(words) .. "|r"
	end
	lines[#lines + 1] = doLine
	if entry or kind == "you" or kind == "older" then
		local bits = {}
		if item.kind == "elsewhere" then
			bits[#bits + 1] = "|cffb48cffon " .. (CLIENT_NAME[entry.client] or tostring(entry.client)) .. "|r"
		end
		local place, here = Q.Place(entry or { test = item.name })
		if place then bits[#bits + 1] = "|cffffd040" .. place .. "|r" end
		if where then bits[#bits + 1] = "|cffe6c890" .. tostring(where) .. "|r" end
		lines[#lines + 1] = #bits == 0 and (GREY .. "Be: anywhere|r")
			or ("|cffe6b85aBe:|r " .. table.concat(bits, "  |cff4a4a4a-|r  ")
				.. ((place and not here) and "  |cffff6060(not here now)|r" or ""))
	end
	return lines, kind
end

-- A row's height: its title and its lines (Q.Open keeps it on the item).
local function Height(item)
	if item.kind == "header" then return ROW_H end
	return ROW_H + (#Q.RowLines(item) - 1) * LINE
end

local function ShowRow(row, item)
	row.item = item
	if not item then row:Hide() return end
	row:Show()
	row.mark:Hide()
	local header = item.kind == "header"
	local away = item.kind == "elsewhere"
	row.header:SetShown(header)
	row.check:SetShown(not header and not away)
	row.title:SetShown(not header)
	row.pill:SetShown(not header)
	row.line:SetShown(not header)
	if header then
		for _, line in ipairs(row.lines) do line:Hide() end
		row.header:SetText(item.text)
		row:EnableMouse(false)
		return
	end
	local lines, kind = Q.RowLines(item)
	for n, line in ipairs(row.lines) do
		line:SetShown(lines[n] ~= nil)
		line:SetText(lines[n] or "")
	end
	if away then
		-- (Queued for the other client: shown, not checkable here.)
		row:EnableMouse(false)
		row.title:SetText("|cff9a9a9a" .. Title(item.entry, true) .. "|r")
		local name = item.entry.client == "retail" and "Retail" or item.entry.client == "forever" and "Forever"
			or tostring(item.entry.client)
		row.pill.text:SetText(name)
		row.pill.text:SetTextColor(0.75, 0.55, 1)
		row.pill.back:SetColorTexture(0.75, 0.55, 1, 0.16)
		return
	end
	row:EnableMouse(true)
	row.check:SetChecked(model.checked[Key(item)] and true or false)
	-- (The place is on the Be line now, not the title.)
	row.title:SetText(Title(item.entry or { test = item.name }, true))
	row.mark:SetShown(kind == "you")
	local pill = PILL[kind]
	if item.entry and not Q.HereFor(item.entry) then pill = PILL.away end
	row.pill.text:SetText(pill[1])
	row.pill.text:SetTextColor(pill[2], pill[3], pill[4])
	row.pill.back:SetColorTexture(pill[2], pill[3], pill[4], 0.16)
end

Refresh = function()
	if not (panel and panel.track) then return end
	local items = model.items
	-- (The last offset: the most items from the end that fit in AREA.)
	local fill, last = 0, #items
	while last >= 1 and fill + (items[last].h or ROW_H) <= AREA do
		fill = fill + (items[last].h or ROW_H)
		last = last - 1
	end
	local maxOffset = math.max(0, last)
	model.offset = math.max(0, math.min(model.offset, maxOffset))
	-- (Stacked by height: a row that wouldn't fit, and every one after, hidden.)
	local y, shown = 0, 0
	for _, row in ipairs(panel.rows) do
		local item = items[model.offset + shown + 1]
		local h = item and (item.h or ROW_H)
		if item and y + h <= AREA then
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -(TOP + y))
			row:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -18, -(TOP + y))
			row:SetHeight(h)
			row.y, row.h = y, h -- (kept: the offline check reads the stack)
			ShowRow(row, item)
			y, shown = y + h, shown + 1
		else
			ShowRow(row, nil)
		end
	end
	-- (The scroll bar: only when there's more than fits.)
	local track = panel.track
	if maxOffset > 0 then
		local height = AREA
		track:SetHeight(AREA)
		local thumb = math.max(24, height * shown / #items)
		panel.thumb:SetHeight(thumb)
		panel.thumb:ClearAllPoints()
		panel.thumb:SetPoint("TOP", track, "TOP", 0, -(height - thumb) * model.offset / maxOffset)
		track:Show()
		panel.thumb:Show()
	else
		track:Hide()
		panel.thumb:Hide()
	end
	local n = CheckedCount()
	panel.run:SetText(n > 0 and ("Run checked (%d)"):format(n) or "Run checked")
	if panel.run.SetEnabled then panel.run:SetEnabled(n > 0) end
	local queued, offs = 0, 0
	local olds = 0
	for _, item in ipairs(items) do if item.kind == "test" and not Kit.Has(item.name) and Kit.OldTest(item.name) then olds = olds + 1 end end
	for _, item in ipairs(items) do
		if item.kind == "test" then
			if item.entry then queued = queued + 1 end
			if Q.Needs(item.name, item.entry) == "off" then offs = offs + 1 end
		end
	end
	local away = #Q.Elsewhere()
	panel.sub:SetText(("|cffffffff%s|r  |cff4a4a4a|||r  %d queued here%s  |cff4a4a4a|||r  %d kit tests, %d older  |cff4a4a4a|||r  %d hands off  |cff4a4a4a|||r  |cffffd100%d checked|r")
		:format(CLIENT_NAME[Q.client] or Q.client, queued, away > 0 and (", |cffb48cff%d for the other client|r"):format(away) or "",
			#Kit.Names(), olds, offs, n))
end

local function Build()
	panel = CreateFrame("Frame")
	panel:SetFrameStrata("FULLSCREEN_DIALOG")
	panel:SetSize(W, TOP + AREA + BOTTOM)
	panel:SetPoint("TOP", UIParent, "TOP", 0, -100)
	panel:EnableMouse(true)
	panel:SetMovable(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", panel.StartMoving)
	panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
	-- Resizable: the corner grip (the chat frames' own) drags the size; the
	-- list shows as many rows as the new height holds, and the size is kept.
	if panel.SetResizable then
		panel:SetResizable(true)
		local maxW = math.max(MIN_W, UIParent:GetWidth() * 0.95)
		local maxH = math.min(TOP + MAX_AREA + BOTTOM, math.max(TOP + MIN_AREA + BOTTOM, UIParent:GetHeight() * 0.95))
		if panel.SetResizeBounds then
			panel:SetResizeBounds(MIN_W, TOP + MIN_AREA + BOTTOM, maxW, maxH)
		elseif panel.SetMinResize then
			panel:SetMinResize(MIN_W, TOP + MIN_AREA + BOTTOM)
			if panel.SetMaxResize then panel:SetMaxResize(maxW, maxH) end
		end
		local grip = CreateFrame("Button", nil, panel)
		grip:SetSize(16, 16)
		grip:SetPoint("BOTTOMRIGHT", -3, 3)
		grip:SetFrameLevel(panel:GetFrameLevel() + 20)
		grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
		grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
		grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
		grip:SetScript("OnMouseDown", function() panel:StartSizing("BOTTOMRIGHT") end)
		grip:SetScript("OnMouseUp", function()
			panel:StopMovingOrSizing()
			CinematicDB.testQueueSize = { w = math.floor(panel:GetWidth() + 0.5), h = math.floor(panel:GetHeight() + 0.5) }
		end)
		panel:SetScript("OnSizeChanged", function(_, w, h)
			W = math.max(MIN_W, w)
			AREA = math.max(MIN_AREA, math.min(MAX_AREA, h - TOP - BOTTOM))
			Refresh()
		end)
		local size = CinematicDB and CinematicDB.testQueueSize
		if type(size) == "table" and tonumber(size.w) and tonumber(size.h) then
			panel:SetSize(math.max(MIN_W, math.min(maxW, size.w)), math.max(TOP + MIN_AREA + BOTTOM, math.min(maxH, size.h)))
		end
	end
	local edge = Fill(panel, "BACKGROUND", 1, 0.82, 0, 1, -8)
	edge:SetPoint("TOPLEFT", -2, 2)
	edge:SetPoint("BOTTOMRIGHT", 2, -2)
	local fill = Fill(panel, "BACKGROUND", 0.035, 0.035, 0.045, 1, -7)
	fill:SetAllPoints()
	local band = Fill(panel, "BORDER", 1, 1, 1, 0.04)
	band:SetPoint("TOPLEFT")
	band:SetPoint("TOPRIGHT")
	band:SetHeight(TOP - 8)
	local foot = Fill(panel, "BORDER", 1, 1, 1, 0.04)
	foot:SetPoint("BOTTOMLEFT")
	foot:SetPoint("BOTTOMRIGHT")
	foot:SetHeight(BOTTOM - 6)
	panel.title = Text(panel, 22, 1, 1, 1)
	panel.title:SetPoint("TOPLEFT", 20, -14)
	panel.title:SetText("Test queue")
	panel.sub = Text(panel, 13, 0.62, 0.62, 0.62)
	panel.sub:SetPoint("TOPLEFT", 20, -44)
	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() Q.Close() end)
	panel.rows = {}
	for i = 1, VISIBLE do panel.rows[i] = MakeRow(i) end
	panel.track = Fill(panel, "ARTWORK", 1, 1, 1, 0.06)
	panel.track:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -8, -TOP)
	panel.track:SetSize(4, AREA)
	panel.thumb = Fill(panel, "OVERLAY", 1, 0.82, 0, 0.7)
	panel.thumb:SetWidth(4)
	panel:EnableMouseWheel(true)
	Q.panelWheel = function(delta)
		model.offset = model.offset - delta
		Refresh()
	end
	panel:SetScript("OnMouseWheel", function(_, delta) Q.panelWheel(delta) end)
	-- The groups: each checks just those.
	local label = Text(panel, 13, 0.62, 0.62, 0.62)
	label:SetPoint("BOTTOMLEFT", 20, 22)
	label:SetText("Check:")
	panel.buttons = {}
	local function Pick(fn)
		for _, item in ipairs(model.items) do
			if item.kind == "test" then model.checked[Key(item)] = fn(item) or nil end
		end
		Refresh()
	end
	local groups = {
		{ "Hands off", function(item) return Q.Needs(item.name, item.entry) == "off" end },
		{ "Needs me", function(item) return Q.Needs(item.name, item.entry) == "you" end },
		{ "Queued", function(item) return item.entry ~= nil end },
		{ "None", function() return false end },
	}
	local x = 70
	for _, group in ipairs(groups) do
		local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		button:SetSize(96, 24)
		button:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", x, 17)
		button:SetText(group[1])
		local fn = group[2]
		button:SetScript("OnClick", function() Pick(fn) end)
		panel.buttons[group[1]] = button
		x = x + 102
	end
	panel.run = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	panel.run:SetSize(170, 30)
	panel.run:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -18, 14)
	panel.run:SetScript("OnClick", function() Q.RunChecked() end)
	panel.buttons["Run checked"] = panel.run
	local later = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	later:SetSize(96, 30)
	later:SetPoint("RIGHT", panel.run, "LEFT", -8, 0)
	later:SetText("Not now")
	later:SetScript("OnClick", function() Q.Close() end)
	panel.buttons["Not now"] = later
	-- Off the queue for good: the checked ones a session queued (not "Not now",
	-- which keeps them for the next login).
	local drop = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	drop:SetSize(150, 24)
	drop:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -40, -12)
	drop:SetText("Drop checked")
	drop:SetScript("OnClick", function() Q.DropChecked() end)
	panel.buttons["Drop checked"] = drop
end

function Q.Close()
	open = false
	if panel then panel:Hide() end
end
function Q.IsOpen() return open and true or false end

-- The checked ones, in the panel's order, then run.
function Q.RunChecked()
	local list = {}
	for _, item in ipairs(model.items) do
		if item.kind == "test" and model.checked[Key(item)] then
			if item.entry then
				list[#list + 1] = item.entry
			else
				local entry = { id = ("u%04x"):format(math.random(0, 0xffff)), test = item.name, args = "",
					session = "You (picked in game)" }
				local extra = Extra()
				extra[#extra + 1] = entry
				list[#list + 1] = entry
			end
		end
	end
	if #list == 0 then return end
	Q.Close()
	Q.Start(list)
end

-- The picker: the checked tests a session queued, off the queue for good
-- (each gets the result line CANCELLED by you). Returns how many.
function Q.DropChecked()
	if State() then return 0 end
	local n = 0
	for _, item in ipairs(model.items or {}) do
		if item.kind == "test" and item.entry and model.checked[Key(item)] then
			Q.Cancel(item.entry)
			n = n + 1
		end
	end
	if n > 0 then Q.Open() end
	return n
end

-- Opens the picker (not while a run goes). Returns its buttons by label.
function Q.Open(sound)
	if Going() or State() then return nil end
	if not panel then Build() end
	Kit.HideButtons()
	Q.HideTracker() -- (the last run's summary)
	if ns.PadTestBoxHide then ns.PadTestBoxHide() end
	local items, queuedNames = {}, {}
	local pending = Q.Pending()
	items[#items + 1] = { kind = "header", text = ("QUEUED FOR %s  (%d)"):format((CLIENT_NAME[Q.client] or Q.client):upper(), #pending) }
	model.checked = {}
	for _, entry in ipairs(pending) do
		items[#items + 1] = { kind = "test", name = entry.test, entry = entry }
		model.checked[entry.id] = true
		queuedNames[entry.test] = true
	end
	if #pending == 0 then items[#items + 1] = { kind = "header", text = "|cff7a7a7aNothing queued here: pick any test below.|r" } end
	local away = Q.Elsewhere()
	if #away > 0 then
		local clients = {}
		for _, entry in ipairs(away) do clients[CLIENT_NAME[entry.client] or entry.client] = true end
		local names = {}
		for name in pairs(clients) do names[#names + 1] = name end
		table.sort(names)
		items[#items + 1] = { kind = "header", text = ("WAITING FOR %s  (%d)"):format(table.concat(names, ", "):upper(), #away) }
		for _, entry in ipairs(away) do
			items[#items + 1] = { kind = "elsewhere", name = entry.test, entry = entry }
			queuedNames[entry.test] = true
		end
	end
	local others = {}
	for _, name in ipairs(Kit.Names()) do
		if not queuedNames[name] then others[#others + 1] = name end
	end
	table.sort(others, function(a, b) return tostring(Kit.Has(a).title):lower() < tostring(Kit.Has(b).title):lower() end)
	items[#items + 1] = { kind = "header", text = ("ALL OTHER KIT TESTS  (%d)"):format(#others) }
	for _, name in ipairs(others) do items[#items + 1] = { kind = "test", name = name } end
	-- (The older tests last: each needs a Done click, so no group checks them.)
	local olds = {}
	for _, old in ipairs(Kit.OldTests and Kit.OldTests() or {}) do
		if not queuedNames[old.cmd] and not Kit.Has(old.cmd) then olds[#olds + 1] = old.cmd end
	end
	table.sort(olds)
	if #olds > 0 then
		items[#items + 1] = { kind = "header", text = ("OLDER TESTS  (%d)  |cff7a7a7aclick Done on each when its box says it's finished|r"):format(#olds) }
		for _, name in ipairs(olds) do items[#items + 1] = { kind = "test", name = name } end
	end
	for _, item in ipairs(items) do item.h = Height(item) end
	model.items, model.offset = items, 0
	panel:SetScale(UIParent:GetEffectiveScale())
	Refresh()
	panel:Show()
	open = true
	if sound and PlaySound then pcall(PlaySound, type(SOUNDKIT) == "table" and SOUNDKIT.READY_CHECK or 8960) end
	Q.buttons, Q.rows, Q.model = panel.buttons, panel.rows, model
	Q.Refresh = Refresh -- (the offline check scrolls to a row)
	return panel.buttons
end
Q.Offer = Q.Open

-- The queue's panel while it runs ------------------------------------------------
-- (The user, 2026-11-25: "full redesign ... clear indication if it needs me
-- ... know what step opened the error ... basically a releasable feature".)
-- At the right of the screen, the whole queue at a glance: what's going now
-- with YOUR TURN or HANDS OFF in big letters, every test's state (waiting,
-- running at step n/m, passed, failed, stopped), its counts and errors, and
-- each error with the test and step it came in. At the end it's the summary.
-- Faded out for every screenshot (Kit.onShot), out of the shot like the red
-- error window.
local TW, TROWS, TROW_H = 380, 10, 34
local STATUS = { -- (word, r, g, b)
	waiting = { "WAITING", 0.55, 0.55, 0.55 }, running = { "RUNNING", 0.48, 0.72, 1 },
	pass = { "PASSED", 0.35, 0.85, 0.45 }, fail = { "FAILED", 1, 0.38, 0.32 },
	stopped = { "STOPPED", 1, 0.6, 0.3 }, skipped = { "SKIPPED", 0.6, 0.6, 0.6 },
	again = { "AGAIN", 1, 0.82, 0 },
}
local NOW = { -- the big chip: (word, r, g, b)
	you = { "YOUR TURN", 1, 0.6, 0.15 }, off = { "HANDS OFF", 0.42, 0.66, 1 },
	starting = { "NEXT UP", 0.75, 0.75, 0.75 }, fight = { "FIGHT FIRST", 1, 0.6, 0.3 },
	older = { "YOUR TURN", 1, 0.6, 0.15 },
	done = { "DONE", 0.35, 0.85, 0.45 }, failed = { "DONE", 1, 0.38, 0.32 }, stopped = { "STOPPED", 1, 0.6, 0.3 },
}

-- A test's result kept on the run's state for the panel: its status, counts
-- and errors (each with the step it first came in; a few at most).
function Q.KeepResult(entry, status, run, why)
	local state = State()
	if not (state and entry) then return end
	state.results = state.results or {}
	local errors = {}
	for i, e in ipairs(run and run.errorList or {}) do
		if i > 6 then break end
		errors[i] = { kind = e.kind, count = e.count, where = e.where, mine = e.mine or nil,
			message = e.message and tostring(e.message):sub(1, 90), first = e.first }
	end
	state.results[entry.id] = { status = status, why = why, pass = run and run.pass, fail = run and run.fail,
		skip = run and run.skip, errors = errors, extra = run and run.errorList and #run.errorList > 6 and (#run.errorList - 6) or nil }
end

local function Tracker()
	if tracker then return tracker end
	local f = CreateFrame("Frame")
	tracker = f
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetSize(TW, 200)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint(1)
		CinematicDB.testQueuePanelAt = { point = point, rel = rel, x = x, y = y }
	end)
	local edge = Fill(f, "BACKGROUND", 0.42, 0.66, 1, 1, -8)
	edge:SetPoint("TOPLEFT", -2, 2)
	edge:SetPoint("BOTTOMRIGHT", 2, -2)
	f.edge = edge
	local fill = Fill(f, "BACKGROUND", 0.035, 0.035, 0.045, 0.96, -7)
	fill:SetAllPoints()
	f.title = Text(f, 16, 1, 1, 1)
	f.title:SetPoint("TOPLEFT", 14, -12)
	f.title:SetText("Test queue")
	f.count = Text(f, 13, 0.62, 0.62, 0.62)
	f.count:SetPoint("TOPRIGHT", -14, -14)
	if f.count.SetJustifyH then f.count:SetJustifyH("RIGHT") end
	-- What's going now: the big chip and its words.
	-- Every waiting test off the queue at once.
	f.clear = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.clear:SetSize(120, 22)
	f.clear:SetPoint("TOPLEFT", 110, -9)
	f.clear:SetText("Clear waiting")
	f.clear:SetScript("OnClick", function() Q.DropRest() end)
	f.clear:Hide()
	f.chip = CreateFrame("Frame", nil, f)
	f.chip:SetSize(TW - 28, 30)
	f.chip:SetPoint("TOPLEFT", 14, -38)
	f.chip.back = Fill(f.chip, "BACKGROUND", 1, 1, 1, 0.15)
	f.chip.back:SetAllPoints()
	f.chip.word = Text(f.chip, 17, 1, 1, 1)
	f.chip.word:SetPoint("LEFT", 10, 0)
	f.now = Text(f, 13, 0.9, 0.9, 0.9)
	f.now:SetPoint("TOPLEFT", f.chip, "BOTTOMLEFT", 0, -6)
	f.now:SetWidth(TW - 28)
	if f.now.SetWordWrap then f.now:SetWordWrap(true) end
	f.rows = {}
	for i = 1, TROWS do
		local row = CreateFrame("Frame", nil, f)
		row:SetSize(TW - 28, TROW_H)
		row.status = Text(row, 11, 1, 1, 1)
		row.status:SetPoint("TOPLEFT", 0, -3)
		row.status:SetWidth(62)
		row.title = Text(row, 13, 1, 1, 1)
		row.title:SetPoint("TOPLEFT", 66, -2)
		row.title:SetWidth(TW - 28 - 66 - 24)
		row.detail = Text(row, 11, 0.6, 0.6, 0.6)
		row.detail:SetPoint("TOPLEFT", 66, -18)
		row.detail:SetWidth(TW - 28 - 66)
		-- A waiting test's x: takes it off the queue (Q.Unqueue).
		row.x = CreateFrame("Button", nil, row)
		row.x:SetSize(22, 22)
		row.x:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -1)
		row.x.back = Fill(row.x, "BACKGROUND", 1, 0.4, 0.35, 0.18)
		row.x.back:SetAllPoints()
		row.x.mark = Text(row.x, 14, 1, 0.5, 0.45)
		row.x.mark:SetPoint("CENTER", 0, 1)
		row.x.mark:SetText("x")
		row.x:SetScript("OnClick", function() if row.id then Q.Unqueue(row.id) end end)
		row.x:SetScript("OnEnter", function(self)
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetText("Take this test off the queue")
			GameTooltip:Show()
		end)
		row.x:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		row.x:Hide()
		row.line = Fill(row, "BORDER", 1, 1, 1, 0.06)
		row.line:SetPoint("BOTTOMLEFT")
		row.line:SetPoint("BOTTOMRIGHT")
		row.line:SetHeight(1)
		f.rows[i] = row
	end
	f.errHead = Text(f, 12, 1, 0.45, 0.4)
	f.errLines = {}
	for i = 1, 6 do
		local fs = Text(f, 11, 0.85, 0.85, 0.85)
		fs:SetWidth(TW - 28)
		f.errLines[i] = fs
	end
	f.foot = Text(f, 12, 0.62, 0.62, 0.62)
	f.foot:SetWidth(TW - 28)
	if f.foot.SetWordWrap then f.foot:SetWordWrap(true) end
	f.elapsed = 0
	f:SetScript("OnUpdate", function(self, dt)
		self.elapsed = self.elapsed + dt
		if self.elapsed < 0.5 then return end
		self.elapsed = 0
		Q.UpdateTracker()
	end)
	f:Hide()
	return f
end

-- The unique ids in the run's order (a requeued test is in it twice: its
-- last place counts, "AGAIN" until then).
local function TrackerIds(state)
	local last, out = {}, {}
	for i, id in ipairs(state.ids) do last[id] = i end
	for i, id in ipairs(state.ids) do if last[id] == i then out[#out + 1] = id end end
	return out
end

local function ErrorWord(e)
	return ("%s x%d%s"):format(tostring(e.kind), tonumber(e.count) or 1, e.where and (" at " .. tostring(e.where)) or "")
end

-- What's going now, for the chip: a mode and its words.
function Q.TrackerNow(state)
	if state.ended then return state.ended, state.endWords or "" end
	local run, entry = Going(), ById(state.current)
	if state.waitingFight then
		return "fight", ("%s starts when your fight is over."):format(Title(ById(state.waitingFight)))
	end
	if state.old and entry then return "older", ("%s: click Done on the strip when its box says it's finished."):format(Title(entry)) end
	if run and entry then
		local step = run.step and ("step %d/%d: %s"):format(run.stepNumber or 0, #run.def.steps,
			tostring(run.step.title or run.step.key)) or "getting ready"
		local mode = run.mode == "you" and "you" or "off"
		local asked = mode == "you" and run.asked and ("\n|cffffc070%s|r"):format(run.asked) or ""
		return mode, ("%s, %s%s"):format(Title(entry), step, asked)
	end
	local nextEntry = NextEntry(state)
	return "starting", nextEntry and ("%s, from %s"):format(Title(nextEntry), Short(nextEntry.session)) or "Wrapping up..."
end

function Q.UpdateTracker()
	local f = tracker
	local state = State() or Q.lastState
	if not (f and f:IsShown() and state) then return end
	local ids = TrackerIds(state)
	local results = state.results or {}
	local running = Going()
	-- Header: where the queue is, how long.
	local doneCount = 0
	for _, id in ipairs(ids) do if results[id] then doneCount = doneCount + 1 end end
	f.count:SetText(("%d of %d done%s"):format(doneCount, #ids,
		began and ns.PadTestTime and ("  |cff4a4a4a|||r  " .. ns.PadTestTime(GetTime() - began)) or ""))
	-- The chip.
	local mode, words = Q.TrackerNow(state)
	local chip = NOW[mode] or NOW.starting
	f.chip.word:SetText(chip[1])
	f.chip.word:SetTextColor(chip[2], chip[3], chip[4])
	f.chip.back:SetColorTexture(chip[2], chip[3], chip[4], 0.18)
	f.edge:SetColorTexture(chip[2], chip[3], chip[4], 1)
	f.now:SetText(words)
	local y = -38 - 30 - 6 - (f.now:GetStringHeight() or 14) - 12
	-- The rows: a window of TROWS around the one going.
	local at = 1
	for i, id in ipairs(ids) do if id == state.current or (not results[id] and at == 1) then at = i break end end
	local first = math.max(1, math.min(at - 2, #ids - TROWS + 1))
	local shown = 0
	for i = 1, TROWS do
		local row, id = f.rows[i], ids[first + i - 1]
		local entry = id and ById(id)
		if entry then
			shown = shown + 1
			row.id = id
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f, "TOPLEFT", 14, y)
			y = y - TROW_H
			local r = results[id]
			local key = r and r.status or (id == state.current and "running")
				or (state.requeued and state.requeued[id] and "again") or "waiting"
			local s = STATUS[key] or STATUS.waiting
			row.status:SetText(s[1])
			row.status:SetTextColor(s[2], s[3], s[4])
			row.title:SetText(Title(entry))
			row.title:SetTextColor(key == "waiting" and 0.75 or 1, key == "waiting" and 0.75 or 1, key == "waiting" and 0.75 or 1)
			local detail
			if r and r.pass then
				local errs = #(r.errors or {}) + (r.extra or 0)
				detail = ("%d pass, %d fail, %d skip%s"):format(r.pass, r.fail or 0, r.skip or 0,
					errs > 0 and ("  |cffff7060%d error%s|r"):format(errs, errs == 1 and "" or "s") or "")
			elseif r then
				detail = r.status == "skipped" and (r.why or "not run") or (r.why or "")
			elseif key == "running" and running and running.step then
				detail = ("step %d/%d %s"):format(running.stepNumber or 0, #running.def.steps, tostring(running.step.key))
					.. (running.mode == "you" and "  |cffffa733your turn|r" or "  |cff7ab8ffhands off|r")
			else
				local need, needWords, needAct = Q.Needs(entry.test, entry)
				detail = need == "off" and "|cff5fbf6ehands off|r" or need == "you" and (needAct and ("|cffff9a2eYOU: " .. needAct .. "|r")
					or ("|cffe6b85aneeds you:|r " .. needWords))
					or needWords
			end
			row.detail:SetText(("|cff9a9a9a%s|r  %s"):format(Short(entry.session), detail or ""))
			-- (The x only on a test that hasn't run, in a run that's still going.)
			row.x:SetShown(key == "waiting" and State() == state and not state.stopped and not state.ended)
			row:Show()
		else
			row.id = nil
			row.x:Hide()
			row:Hide()
		end
	end
	local waitingCount = 0
	for _, id in ipairs(ids) do
		if not results[id] and id ~= state.current then waitingCount = waitingCount + 1 end
	end
	f.clear:SetShown(waitingCount > 0 and State() == state and not state.stopped and not state.ended)
	if #ids > TROWS then
		f.rows[TROWS].detail:SetText(f.rows[TROWS].detail:GetText() .. ("  |cff6e6e6e(%d more)|r"):format(#ids - TROWS))
	end
	-- Every error, with its test and step.
	local lines = {}
	for _, id in ipairs(ids) do
		local r, entry = results[id], ById(id)
		for _, e in ipairs(r and r.errors or {}) do
			lines[#lines + 1] = ("|cffffffff%s|r %s: %s%s"):format(entry and entry.test or id,
				e.first or "after it", ErrorWord(e), e.mine and "  |cffff7060(this test's)|r" or "")
		end
	end
	y = y - 8
	f.errHead:ClearAllPoints()
	f.errHead:SetPoint("TOPLEFT", f, "TOPLEFT", 14, y)
	f.errHead:SetShown(#lines > 0)
	if #lines > 0 then
		f.errHead:SetText(("ERRORS  (%d)  |cff9a9a9aeach with the test and step it came in|r"):format(#lines))
		y = y - 18
	end
	for i, fs in ipairs(f.errLines) do
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", f, "TOPLEFT", 14, y)
		if lines[i] then
			fs:SetText(i == #f.errLines and #lines > i and ("... and %d more: in the log"):format(#lines - i + 1) or lines[i])
			fs:Show()
			y = y - 15
		else
			fs:Hide()
		end
	end
	f.foot:ClearAllPoints()
	f.foot:SetPoint("TOPLEFT", f, "TOPLEFT", 14, y - 8)
	f.foot:SetText(state.ended and ("Reload to save the results for the sessions%s (the button above your screen).")
		:format(state.endReload and (" and " .. state.endReload) or "")
		or "Your turn shows here and on the box, with a sound. Drag to move.")
	-- (The tests left for another place, named: Q.Start.)
	if Q.awayWords then
		f.foot:SetText(f.foot:GetText() .. "\n|cffffd040Not run here: " .. Q.awayWords .. "|r")
	end
	f:SetHeight(-y + 8 + (f.foot:GetStringHeight() or 14) + 14)
	Q.trackerLines, Q.trackerChip = lines, chip[1]
end

function Q.ShowTracker()
	local f = Tracker()
	f:SetScale(UIParent:GetEffectiveScale())
	f:ClearAllPoints()
	local at = CinematicDB.testQueuePanelAt
	if type(at) == "table" and at.point then
		f:SetPoint(at.point, UIParent, at.rel or at.point, tonumber(at.x) or 0, tonumber(at.y) or 0)
	else
		f:SetPoint("RIGHT", UIParent, "RIGHT", -24, 40)
	end
	f:SetAlpha(1)
	f:Show()
	Q.tracker = f
	Q.UpdateTracker()
end

function Q.HideTracker()
	if tracker then tracker:Hide() end
end

-- Out of every screenshot a test takes; back after.
-- (Hidden, not faded, since 2026-12-10: faded to 0 it was still in q8dad's
-- two shots.)
Kit.onShot = function(hide)
	if not tracker then return end
	if hide then
		tracker.outForShot = tracker:IsShown()
		if tracker.outForShot then tracker:Hide() end
	elseif tracker.outForShot then
		tracker.outForShot = nil
		tracker:Show()
	end
end
-- Your turn / hands off: the panel at once, not at its next tick.
Kit.onMode = function()
	if tracker and tracker:IsShown() then Q.UpdateTracker() end
end

-- After a /reload: a run picked up by its test's Reload button goes on; a
-- run cut off otherwise ends here and what's left is offered again.
function Q.Login()
	if not CinematicDB then return end
	Tidy()
	local state = State()
	if state then
		local running = Going()
		local entry = state.current and ById(state.current)
		if running and entry and running.def.name == entry.test then
			Hook(true)
			-- (Its box's buttons drawn again with the queue's: the kit picks the
			-- run up before this, so the step after a Reload button had no Later,
			-- Requeue or Stop queue (qa913, the user: "no later button").)
			if running.Buttons then pcall(running.Buttons, running, running.lastButtons) end
			Note(("picked up after the reload: id=%s (%d/%d)"):format(entry.id, state.index or 0, #state.ids))
			return
		end
		-- (The queue's own Reload, for parts left out by an earlier test.)
		if state.reloadFor and not running then
			local id = state.reloadFor
			state.reloadFor = nil
			Hook(true)
			began = GetTime()
			if Q.ShowTracker then Q.ShowTracker() end
			local left = Q.PartsToLoad()
			Note(("after the queue's reload for id=%s: %s"):format(id,
				#left == 0 and "every part loaded" or ("still not loaded: " .. table.concat(left, ", "))))
			return Q.Next()
		end
		if live then
			Hook(true)
			Note(("after the reload, the queue had already moved on: %d/%d"):format(state.index or 0, #state.ids))
			return
		end
		if entry and state.old then
			-- (An older test may reload on its own: it goes on, the strip back.)
			Hook(true)
			ShowStrip(state, entry)
			Note(("after a reload, older test still going: id=%s (%d/%d)"):format(entry.id, state.index or 0, #state.ids))
			return
		end
		-- (Its last step's own Reload, no steps left: the run ended, its
		-- tallies kept by the kit's SaveResume. Not CUT-OFF, 2026-12-10.)
		local ended = CinematicDB.testKitEndedAtReload
		CinematicDB.testKitEndedAtReload = nil
		if entry and type(ended) == "table" and ended.test == entry.test then
			Record(entry, ("DONE pass=%d fail=%d skip=%d (ended at its last step's Reload)"):format(tonumber(ended.pass) or 0,
				tonumber(ended.fail) or 0, tonumber(ended.skip) or 0))
			Note("the run ended at its last step's Reload")
		else
			if entry then Record(entry, "CUT-OFF (a /reload mid-test)") end
			Note("queue cut off by a /reload")
		end
		CinematicDB.testQueueRun = nil
		Hook(false)
	end
	if #Q.Pending() > 0 then Q.Open(true) end
end

do
	local login = CreateFrame("Frame")
	login:RegisterEvent("PLAYER_ENTERING_WORLD")
	Q.ResetLogin = function() live = nil login:RegisterEvent("PLAYER_ENTERING_WORLD") end
	login:SetScript("OnEvent", function(self, _, isLogin, isReload)
		if isLogin == false and isReload == false then return end -- (a zone change)
		self:UnregisterAllEvents()
		-- (After the kit's own pickup, 2 s: a test resumed by its Reload button.)
		C_Timer.After(5, Q.Login)
	end)
end

-- /cine debug testqueue [clear]: the offer again, or every waiting test dropped.
local KitRun = ns.TestKitRun
function ns.TestKitRun(arg)
	local name, rest = (arg or ""):match("^(%S+)%s*(.-)$")
	if name == "testqueue" then
		if rest == "clear" then
			for _, entry in ipairs(Q.Pending()) do Record(entry, "CLEARED") end
			ns.Print("test queue: cleared.")
		elseif not Q.Open() then
			ns.Print("test queue: a run is going.")
		end
		return true
	end
	return KitRun(arg)
end
