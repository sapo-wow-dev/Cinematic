-- The test queue (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/testqueue.lua < /dev/null
-- Dev/TestQueue.lua on the stand-in game (Forever, then retail) with pretend
-- time, running /cine debug kitcheck as the queued test: the offer after a
-- login, Run all runs each in turn with a result line and its own log copy,
-- a name that isn't a kit test is passed over, Stop queue leaves the rest for
-- later, a test's Reload button carries the queue over the reload, a /reload
-- of your own cuts it off and offers the rest, read entries are tidied, and
-- /cine debug testqueue clear. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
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

local function RunClient(client)
	print("== " .. client)
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		issecretvalue = function() return false end
	end)
	local now = 100
	local timers, tickers = {}, {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			-- (Other code's login timers fail on the stand-in: only ours count.)
			for i = #due, 1, -1 do
				local ok, err = xpcall(due[i].fn, debug.traceback)
				if not ok and tostring(err):find("Dev/Test") then Check("no error in the kit or queue", false, err) end
			end
			for _, t in ipairs(tickers) do
				if not t.cancelled and t.next <= now then
					t.next = now + t.every
					t.fn(t)
				end
			end
		end
	end
	UnitPower = function() return 500 end
	UnitLevel = function() return 60 end
	Screenshot = function() end
	local cine = false
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	local box, boxes = "", {}
	ns.PadTestBox = function(text, sub)
		box = tostring(text) .. " | " .. tostring(sub)
		boxes[#boxes + 1] = box
	end
	ns.PadTestBoxHide = function() end
	local M = wow.Methods
	M.SetAttribute = function(self, k, v) self._attr = self._attr or {} self._attr[k] = v end
	M.GetAttribute = function(self, k) return self._attr and self._attr[k] end
	local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
	local Q, Kit = ns.TestQueue, ns.TestKit
	Check("runner loaded", Q ~= nil and Kit.onFinish ~= nil)
	if not Q then return end
	-- (kitcheck's popupbox step, a1fd487: the real box under a real Reload
	-- popup, which the stand-in box here doesn't draw. Skipped offline.)
	for _, s in ipairs(Kit.Has("kitcheck").steps) do
		if s.key == "popupbox" then s.run = function(r) r:Skip("in game only: the real box under a real popup") end end
	end
	for key in pairs(CinematicDB) do if tostring(key):find("^testQueue") then CinematicDB[key] = nil end end
	local function Login(isLogin, isReload)
		for i = #timers, 1, -1 do timers[i] = nil end -- (other code's login timers: the stand-in can't run them)
		Kit.ResetLogin()
		Q.ResetLogin()
		wow.Fire("PLAYER_ENTERING_WORLD", isLogin, isReload)
	end
	local function Result(id) return Has(CinematicDB.testQueueLog, "id=" .. id .. " test=%S+ session=.- result=") end

	-- The offer at login, Run all: each in turn.
	ns.TestQueueList = {
		{ id = "qa", test = "kitcheck", args = "", session = "Session one" },
		{ id = "qb", test = "nosuchtest", args = "", session = "Session two" },
		{ id = "qc", test = "kitcheck", args = "1 2", session = "Session two", note = "two steps" },
	}
	-- (What the tests ask: as testqueue.py's scan writes it.)
	-- (atmosphere: a quiet kit test with no gamepad gate, the Hands off
	-- check's sample; cardevents was, till its gamepad = false, 2026-12-01,
	-- made it "Gamepad UI off": Needs you.)
	ns.TestQueueCatalog = { kitcheck = { asks = 0, reloads = 0 }, atmosphere = { asks = 0, reloads = 0 },
		cdmgrid = { asks = 2, reloads = 0, first = "Right-click one of your tracked buffs off" } }
	Login(true, false)
	Advance(6)
	local rows = Q.rows
	local function Txt(fs) return fs and fs:GetText() end
	Check("picker opened after the login", Q.IsOpen() and Q.buttons["Run checked"] ~= nil)
	Check("first row: the queued section", (Txt(rows[1].header) or ""):find("^QUEUED FOR .-  %(3%)$") ~= nil, Txt(rows[1].header))
	-- (Whose on the title line, 2026-12-03: at the end of line 2 a long YOU
	-- ask cut it off, "i have no idea which one is yours".)
	-- A queued row: Session, Do and Be, each its own line (the user,
	-- 2026-12-06: "better list ... session, what i need to do, where i need
	-- to be"; on one line "be:" was cut off), the row as tall as its lines.
	local function Lines(row)
		local out = {}
		for n, line in ipairs(row.lines) do out[n] = line:IsShown() and Txt(line) or nil end
		return out
	end
	local rowA = Lines(rows[2])
	Check("queued row: the title alone, then Session, Do, Be lines",
		Txt(rows[2].title) == "Test kit check" and #rowA == 3
			and rowA[1]:find("Session:|r |cffd8d8d8Session one|r", 1, true) ~= nil
			and rowA[2]:find("Do: nothing, hands off", 1, true) ~= nil and rowA[2]:find("(12 steps)", 1, true) ~= nil
			and rowA[3]:find("Be: anywhere", 1, true) ~= nil
			and Txt(rows[2].pill.text) == "Hands off" and rows[2].h == 40 + 2 * 16,
		tostring(Txt(rows[2].title)) .. " | " .. table.concat(rowA, " | ") .. " | h=" .. tostring(rows[2].h))
	local rowC = Lines(rows[4])
	Check("steps read as words, the note on the Session line", Txt(rows[4].title) == "Test kit check (steps 1, 2)"
		and (rowC[1] or ""):find("Session two", 1, true) ~= nil and (rowC[1] or ""):find("two steps", 1, true) ~= nil,
		tostring(Txt(rows[4].title)) .. " | " .. tostring(rowC[1]))
	-- (Rows stack by height: the next row starts where this one ends.)
	Check("rows stack by height", rows[1].y == 0 and rows[2].y == 40 and rows[3].y == rows[2].y + rows[2].h,
		tostring(rows[1].y) .. " " .. tostring(rows[2].y) .. " " .. tostring(rows[3].y))
	-- Where: the entry's needs, its zone (gold) with "not here now" when you aren't.
	local whereEntry = { id = "qw", test = "kitcheck", args = "", session = "S", needs = "in a city", zone = "Nowhere Land" }
	local wl = Q.RowLines({ kind = "test", name = "kitcheck", entry = whereEntry })
	Check("Be line: the zone, the needs, not here now", (wl[3] or ""):find("NOWHERE LAND", 1, true) ~= nil
		and wl[3]:find("in a city", 1, true) ~= nil and wl[3]:find("(not here now)", 1, true) ~= nil, wl[3])
	-- Another client's row: Be says which client.
	local el = Q.RowLines({ kind = "elsewhere", name = "kitcheck", entry = { id = "qr", test = "kitcheck", session = "S", client = "retail" } })
	Check("other client's row: Be names the client", (el[3] or ""):find("on retail", 1, true) ~= nil, el[3])
	Check("a name that isn't a kit test: Unknown", Txt(rows[3].pill.text) == "Unknown", Txt(rows[3].pill.text))
	Check("then every other kit test", (Txt(rows[5].header) or ""):find("ALL OTHER KIT TESTS", 1, true) ~= nil, Txt(rows[5].header))
	local function Count()
		local n = 0
		for _, item in ipairs(Q.model.items) do
			if item.kind ~= "header" and Q.model.checked[item.entry and item.entry.id or ("t:" .. item.name)] then n = n + 1 end
		end
		return n
	end
	Check("the queued ones checked", Count() == 3 and Txt(Q.buttons["Run checked"]) == "Run checked (3)", Txt(Q.buttons["Run checked"]))
	local needsRow
	for _, item in ipairs(Q.model.items) do if item.name == "cdmgrid" then needsRow = item end end
	Check("a test that asks: Needs you, with its words", needsRow and Q.Needs("cdmgrid") == "you"
		and select(2, Q.Needs("cdmgrid")):find('asks: "Right-click one of your tracked buffs off" +1 more', 1, true) ~= nil,
		select(2, Q.Needs("cdmgrid")))
	-- What you DO, first and bright (the user, 2026-12-03: the Tab-target ask
	-- was grey, last and cut off: "i had no idea that i needed to do that").
	Check("the act: the first ask, whole, \"Your turn:\" dropped, more counted",
		select(3, Q.Needs("cdmgrid")) == "Right-click one of your tracked buffs off (+1 more)", select(3, Q.Needs("cdmgrid")))
	local realGrid = ns.TestQueueCatalog.cdmgrid
	ns.TestQueueCatalog.cdmgrid = { asks = 1, reloads = 0, first = "Your turn: Tab-target a few mobs for 15 s." }
	Check("the act: \"Your turn:\" dropped", select(3, Q.Needs("cdmgrid")) == "Tab-target a few mobs for 15 s.",
		select(3, Q.Needs("cdmgrid")))
	-- (No "play.; then": the end stop dropped before the next act, 2026-12-06.)
	ns.TestQueueCatalog.cdmgrid = { asks = 1, reloads = 9, first = "Left out: 8 seconds of play." }
	Check("the act: no stop before \"; then\"",
		select(3, Q.Needs("cdmgrid")) == "Left out: 8 seconds of play; then click Reload 9 times", select(3, Q.Needs("cdmgrid")))
	ns.TestQueueCatalog.cdmgrid = realGrid
	local gridRow
	for _, row in ipairs(rows) do if row.item and row.item.name == "cdmgrid" then gridRow = row end end
	if not gridRow then
		-- (Not on the first page: scrolled to it.)
		for i, item in ipairs(Q.model.items) do if item.name == "cdmgrid" then Q.model.offset = i - 1 end end
		Q.Refresh()
		for _, row in ipairs(rows) do if row.item and row.item.name == "cdmgrid" then gridRow = row end end
	end
	Check("the row: Do: and the act lead its lines, Be under, the orange edge shown",
		gridRow and (Txt(gridRow.lines[1]) or ""):find("^|cffff9a2eDo: Right%-click one of your tracked buffs off") ~= nil
			and (Txt(gridRow.lines[2]) or ""):find("Be", 1, true) ~= nil
			and gridRow.mark:IsShown(), gridRow and Txt(gridRow.lines[1]))
	Q.model.offset = 0
	Q.Refresh()
	Check("a Hands off row: no orange edge", Txt(rows[2].pill.text) == "Hands off" and not rows[2].mark:IsShown(),
		Txt(rows[2].pill.text))
	-- The gamepad gate counts only while the UI is the other way (2026-12-03:
	-- "Gamepad UI off" made three hands-off perf runs Needs you, the UI off).
	local oldInput, pad = _G.InputUtil, false
	_G.InputUtil = { IsGamepadUIEnabled = function() return pad end }
	-- (kitcheck borrowed as a gated test: a new Define would sit in the list after.)
	local kc = Kit.Has("kitcheck")
	kc.gamepad = false
	Check("gamepad: off already, wanted off: hands off", Q.Needs("kitcheck") == "off", select(2, Q.Needs("kitcheck")))
	pad = true
	local padKind, padWords, padAct = Q.Needs("kitcheck")
	Check("gamepad: on, wanted off: Needs you, the act says turn it off",
		padKind == "you" and padAct == "Turn off the gamepad UI" and padWords:find("Turn off the gamepad UI", 1, true) ~= nil,
		tostring(padKind) .. " | " .. tostring(padWords) .. " | " .. tostring(padAct))
	kc.gamepad = nil
	_G.InputUtil = oldInput
	-- Per step (2026-11-25): only the steps a run takes count. kitcheck's step 4
	-- asks here (a pretend catalog); a run of steps 1 2 is hands off.
	local realCat = ns.TestQueueCatalog.kitcheck
	local steps = {}
	for i, step in ipairs(Kit.Has("kitcheck").steps) do
		steps[i] = { key = step.key, asks = i == 4 and 1 or 0, reloads = 0, first = i == 4 and "Click Yes" or "" }
	end
	ns.TestQueueCatalog.kitcheck = { asks = 1, reloads = 0, first = "Click Yes", setup = { asks = 0, reloads = 0, first = "" },
		steps = steps }
	local kindAll, wordsAll = Q.Needs("kitcheck", { args = "" })
	Check("per step: a full run with the asking step is Needs you, step named",
		kindAll == "you" and wordsAll:find('asks: "Click Yes" (step 4)', 1, true) ~= nil, wordsAll)
	Check("per step: steps 1 2 only are hands off", Q.Needs("kitcheck", { args = "1 2" }) == "off")
	steps[5].key = "unknownkey"
	Check("per step: a step the scan didn't see counts the whole test", Q.Needs("kitcheck", { args = "1 2" }) == "off"
		and Q.Needs("kitcheck", { args = "5" }) == "you")
	ns.TestQueueCatalog.kitcheck = realCat
	-- (The run's order, 2026-11-25: hands off, needs you, own Reload, leaves parts out; queued order inside each.)
	local realCards = ns.TestQueueCatalog.cardevents
	ns.TestQueueCatalog.cardevents = { asks = 0, reloads = 1 }
	local ordered = Q.Order({ { id = "o1", test = "gating" }, { id = "o2", test = "cardevents" },
		{ id = "o3", test = "cdmgrid" }, { id = "o4", test = "kitcheck", args = "" }, { id = "o5", test = "nosuchtest" },
		{ id = "o6", test = "kitcheck", args = "1 2" } })
	local got = {}
	for i, entry in ipairs(ordered) do got[i] = entry.id end
	Check("run order: quick first, Reload ones next, parts left out last",
		table.concat(got, " ") == "o4 o5 o6 o3 o2 o1", table.concat(got, " "))
	ns.TestQueueCatalog.cardevents = realCards
	Click(Q.buttons["None"])
	Check("None: nothing checked", Count() == 0 and Txt(Q.buttons["Run checked"]) == "Run checked")
	Click(Q.buttons["Needs me"])
	local wrong
	for _, item in ipairs(Q.model.items) do
		if item.kind ~= "header" then
			local isYou = Q.Needs(item.name, item.entry) == "you"
			local on = Q.model.checked[item.entry and item.entry.id or ("t:" .. item.name)] == true
			if isYou ~= on then wrong = wrong or item.name end
		end
	end
	Check("Needs me: just the ones that ask or need a place (a test's needs =)", Q.model.checked["t:cdmgrid"] == true
		and Q.model.checked["t:cdmround"] == true and wrong == nil, wrong)
	Click(Q.buttons["Hands off"])
	Check("Hands off: the quiet ones, queued and not", Q.model.checked.qa and Q.model.checked.qc and Q.model.checked["t:atmosphere"]
		and not Q.model.checked["t:cdmgrid"] and not Q.model.checked.qb, Count())
	Click(Q.buttons["Queued"])
	Check("Queued: the three again", Count() == 3 and Q.model.checked.qb == true)
	Q.panelWheel(-1)
	Check("the wheel scrolls a row", rows[1].item and rows[1].item.entry and rows[1].item.entry.id == "qa")
	rows[1].Toggle()
	Check("a row click unchecks it", not Q.model.checked.qa)
	rows[1].Toggle()
	-- (Errors after a test's DONE, 2026-11-25: one comes after qa's and after
	-- qc's; each goes into that test's own copied log, qa's when qc starts.)
	local errEntry = { kind = "blocked", message = "CinematicDev: UNKNOWN()", count = 1, source = "CinematicDev",
		stack = "      [CinematicDev/Frames.lua]:4936: in function <CinematicDev/Frames.lua:4928>" }
	ns.DevErrorEntries = function() return { errEntry } end
	local realFinish, finished = Kit.onFinish, 0
	Kit.onFinish = function(r, ...)
		realFinish(r, ...)
		finished = finished + 1
		errEntry.count = errEntry.count + finished -- (qa: +1, qc: +2)
	end
	-- (The red error window held through the queue, 2026-11-25: it covered shots.)
	local hides, releases, heldBetween = 0, 0, nil
	ns.DevErrorWindowHide = function() hides = hides + 1 end
	ns.DevErrorWindowRelease = function() releases = releases + 1 end
	local finishForHold = Kit.onFinish
	Kit.onFinish = function(r, ...)
		finishForHold(r, ...)
		if heldBetween == nil then heldBetween = ns.DevErrorWindowHeld() and Kit.Running() == nil end
	end
	Click(Q.buttons["Run checked"])
	Check("Run checked closes the picker", not Q.IsOpen())
	-- (The session said as "Session:", in its color, on its own line above the
	-- test: in brackets it read as part of the test's title. The user, 2026-12-02.)
	local HEAD1 = "Queue 1/3 - qa - Session: |cff7fd4ffSession one|r\n"
	Check("first test's box: the session on its own labeled line, then the test", box:find(HEAD1 .. "Test kit check", 1, true) ~= nil, box)
	Check("no session in brackets any more", box:find("(Session one)", 1, true) == nil, box)
	Advance(4)
	Check("the test's own box says where the queue is", box:find(HEAD1 .. "Test kit check, step", 1, true) ~= nil, box)
	Check("the box opens with HANDS OFF on a step the test does", box:find("^|cff7ab8ffHANDS OFF|r") ~= nil, box)
	Check("the panel is up: the queue, HANDS OFF, the test running",
		Q.tracker and Q.tracker:IsShown() and Q.trackerChip == "HANDS OFF", tostring(Q.trackerChip))
	Check("first test running", Kit.Running() and Kit.Running().def.name == "kitcheck")
	local run = Kit.Running()
	Check("the test's row has Stop queue", run and run.buttons and run.buttons["Stop queue"] ~= nil)
	Check("error window held while a test runs, hidden at its start", ns.DevErrorWindowHeld() and hides >= 1, hides)
	Advance(120)
	Check("error window held between tests too", heldBetween == true, tostring(heldBetween))
	Check("error window released once, at the queue's end", releases == 1 and not ns.DevErrorWindowHeld(), releases)
	ns.DevErrorWindowHide, ns.DevErrorWindowRelease = nil, nil
	local qa, qb, qc = Result("qa"), Result("qb"), Result("qc")
	Check("qa DONE with its counts", qa and qa:find("result=DONE pass=%d+ fail=%d+ skip=%d+") ~= nil, qa)
	Check("qb not a kit test, passed over", qb and qb:find("result=NOT-A-KIT-TEST", 1, true) ~= nil, qb)
	Check("qc DONE, its own steps", qc and qc:find("result=DONE", 1, true) ~= nil
		and Has(CinematicDB.testQueue_qcLog, ", 2 of 12 step") ~= nil, qc)
	local reloadMid, between
	for i, text in ipairs(boxes) do
		if text:find("check log", 1, true) or (text:find("reload", 1, true) and i < #boxes) then reloadMid = reloadMid or text end
		if text:find("Queue 1/3 %- qa %- Session: |cff7fd4ffSession one|r\nTest kit check done: %d+ pass") and text:find("Next: nosuchtest, from Session two", 1, true) then between = text end
	end
	Check("no box says /reload or check log before the end", reloadMid == nil, reloadMid)
	Check("between tests: the result and what's next", between ~= nil, between)
	Check("an unknown test isn't called needs you", between and between:find("(not known if it needs you)", 1, true) ~= nil, between)
	Check("the last box is the queue's end", box:find("^Test queue done") ~= nil, box)
	-- The panel's summary: each test's state, the unknown one passed over.
	Q.UpdateTracker()
	local st = Q.lastState
	Check("summary: qa and qc PASSED, qb SKIPPED, chip DONE",
		st and st.results.qa.status == "pass" and st.results.qc.status == "pass" and st.results.qb.status == "skipped"
		and Q.trackerChip == "DONE", tostring(Q.trackerChip))
	local statuses = {}
	for _, row in ipairs(Q.tracker.rows) do if row:IsShown() then statuses[#statuses + 1] = row.status:GetText() end end
	Check("summary rows: PASSED, SKIPPED, PASSED", table.concat(statuses, ",") == "PASSED,SKIPPED,PASSED",
		table.concat(statuses, ","))
	local qcLines = 0
	for _, line in ipairs(CinematicDB.testQueueLog) do if line:find("id=qc test=%S+ session=") then qcLines = qcLines + 1 end end
	Check("qc (ends inside its start) has one result line, not a DID-NOT-START too", qcLines == 1, qcLines)
	if qcLines ~= 1 then for _, l in ipairs(CinematicDB.testQueueLog) do print("   " .. l) end end
	Check("qa's log kept apart (qc ran the same test after)", Has(CinematicDB.testQueue_qaLog, "DONE: ") ~= nil
		and Has(CinematicDB.testQueue_qaLog, ", 2 of 12 step") == nil)
	Kit.onFinish = realFinish
	Check("errors after qa's DONE: in qa's copy, at qc's start",
		Has(CinematicDB.testQueue_qaLog, "errors after the test %(DONE to the next test's start%): 1 kind") ~= nil
		and Has(CinematicDB.testQueue_qaLog, "after the test: blocked x1: .* | at Frames.lua:4936") ~= nil,
		Has(CinematicDB.testQueue_qaLog, "errors after the test"))
	Check("qc's copy doesn't take qa's", Has(CinematicDB.testQueue_qcLog, "after the test: blocked x1") == nil)
	Kit.FlushAfterErrors("/reload")
	Check("errors after the last test: in its copy at the reload",
		Has(CinematicDB.testQueue_qcLog, "after the test: blocked x2: .* | at Frames.lua:4936") ~= nil,
		Has(CinematicDB.testQueue_qcLog, "errors after the test"))
	ns.DevErrorEntries = nil
	Check("session names quoted on the line", qa and qa:find('session="Session one"', 1, true) ~= nil, qa)
	Check("queue done box, Reload offered", box:find("Test queue done: 3 of 3 run", 1, true) ~= nil
		and Q.buttons and Q.buttons.Reload ~= nil, box)
	Check("Reload is the secure /reload", Q.buttons.Reload and Q.buttons.Reload:GetAttribute("macrotext") == "/reload")
	Check("nothing left, no run state", #Q.Pending() == 0 and CinematicDB.testQueueRun == nil and Kit.queueStop == nil)
	Login(false, true)
	Advance(6)
	Check("not offered again after the reload", not Q.IsOpen())

	-- Stop queue: this one STOPPED, the rest left for later.
	ns.TestQueueList = { { id = "qd", test = "kitcheck", args = "", session = "S" }, { id = "qe", test = "kitcheck", args = "", session = "S" } }
	Q.Start()
	Advance(4)
	run = Kit.Running()
	Click(run.buttons["Stop queue"])
	Check("Stop queue: qd STOPPED", (Result("qd") or ""):find("result=STOPPED", 1, true) ~= nil, Result("qd"))
	Check("Stop queue: qe left", #Q.Pending() == 1 and Q.Pending()[1].id == "qe" and Result("qe") == nil)
	Check("Stop queue: box says so", box:find("Test queue stopped: 1 of 2 run", 1, true) ~= nil, box)
	Advance(40)
	Check("nothing starts after the stop", Kit.Running() == nil and Result("qe") == nil)

	-- Unqueue (the user, 2026-12-16: "there is no way to unqueue a test"): a row's x
	-- takes one waiting test off the queue, Clear waiting the rest; each gets the
	-- result line CANCELLED, never runs, and the end counts only what could run.
	ns.TestQueueList = { { id = "ux1", test = "kitcheck", args = "", session = "S" },
		{ id = "ux2", test = "kitcheck", args = "", session = "S" },
		{ id = "ux3", test = "kitcheck", args = "", session = "S" },
		{ id = "ux4", test = "kitcheck", args = "", session = "S" } }
	Q.Start()
	Advance(4)
	run = Kit.Running()
	Q.UpdateTracker()
	local xRow
	for _, row in ipairs(Q.tracker.rows) do if row.id == "ux2" then xRow = row end end
	local runRow
	for _, row in ipairs(Q.tracker.rows) do if row.id == "ux1" then runRow = row end end
	Check("unqueue: a waiting row has its x, the running one hasn't", xRow and xRow.x:IsShown() and runRow and not runRow.x:IsShown())
	Check("unqueue: Clear waiting is up", Q.tracker.clear:IsShown())
	Click(xRow.x)
	Check("unqueue: ux2 CANCELLED, not run", (Result("ux2") or ""):find("result=CANCELLED", 1, true) ~= nil, Result("ux2"))
	Check("unqueue: the one running isn't touched, ux3 still waits", Kit.Running() == run and Result("ux1") == nil and Result("ux3") == nil)
	Check("unqueue: the one going can't be taken off", Q.Unqueue("ux1") == false)
	Click(Q.tracker.clear)
	Check("Clear waiting: ux3 and ux4 CANCELLED", (Result("ux3") or ""):find("result=CANCELLED", 1, true) ~= nil
		and (Result("ux4") or ""):find("result=CANCELLED", 1, true) ~= nil, tostring(Result("ux3")) .. " | " .. tostring(Result("ux4")))
	Advance(120)
	Check("unqueue: ux1 DONE, the queue ends counting only it", (Result("ux1") or ""):find("result=DONE", 1, true) ~= nil
		and box:find("Test queue done: 1 of 1 run", 1, true) ~= nil, box .. " | " .. tostring(Has(CinematicDB.testQueue_ux1Log, "FAIL")))
	Check("unqueue: nothing left to offer", #Q.Pending() == 0)
	Kit.HideButtons()
	Q.HideTracker()
	CinematicDB.testQueueRun = nil

	-- Stop and drop rest: this one STOPPED, the rest CANCELLED (Stop queue keeps them).
	ns.TestQueueList = { { id = "ud1", test = "kitcheck", args = "", session = "S" }, { id = "ud2", test = "kitcheck", args = "", session = "S" } }
	Q.Start()
	Advance(4)
	run = Kit.Running()
	Check("the test's row has Stop and drop rest", run and run.buttons and run.buttons["Stop and drop rest"] ~= nil)
	Click(run.buttons["Stop and drop rest"])
	Check("Stop and drop rest: ud1 STOPPED, ud2 CANCELLED, nothing left", (Result("ud1") or ""):find("result=STOPPED", 1, true) ~= nil
		and (Result("ud2") or ""):find("result=CANCELLED", 1, true) ~= nil and #Q.Pending() == 0,
		tostring(Result("ud1")) .. " | " .. tostring(Result("ud2")))
	Advance(40)
	Check("nothing starts after it", Kit.Running() == nil)
	Kit.HideButtons()
	Q.HideTracker()

	-- The picker's Drop checked: the checked queued tests off the queue for good.
	ns.TestQueueList = { { id = "pk1", test = "kitcheck", args = "", session = "S" }, { id = "pk2", test = "kitcheck", args = "", session = "S" } }
	Q.Open()
	Check("picker: a Drop checked button", Q.buttons and Q.buttons["Drop checked"] ~= nil)
	Click(Q.buttons["Drop checked"])
	Check("Drop checked: both CANCELLED, none left, the picker shows none queued", (Result("pk1") or ""):find("result=CANCELLED", 1, true) ~= nil
		and (Result("pk2") or ""):find("result=CANCELLED", 1, true) ~= nil and #Q.Pending() == 0)
	Q.Close()

	-- Requeue: stopped with no result, the next runs, then it runs again at the end.
	ns.TestQueueList = { { id = "rq1", test = "kitcheck", args = "", session = "S" }, { id = "rq2", test = "kitcheck", args = "1", session = "S" } }
	Q.Start()
	Advance(4)
	run = Kit.Running()
	Check("the test's row has Requeue", run and run.buttons and run.buttons.Requeue ~= nil)
	Click(run.buttons.Requeue)
	Check("Requeue: no result line, not done", Result("rq1") == nil and not CinematicDB.testQueueDone.rq1, Result("rq1"))
	Check("Requeue: box says so and what's next", box:find("requeued: it starts over from its first step", 1, true) ~= nil
		and box:find("At the end of the queue. Next: Test kit check (step 1)", 1, true) ~= nil, box)
	Check("Requeue: counted in tests, not runs", box:find("Queue 1/2 - rq1 - ", 1, true) ~= nil, box)
	Check("Requeue: its log says the run doesn't count", Has(CinematicDB[run.def.key .. "Log"], "REQUEUED by you") ~= nil)
	Advance(200)
	local orderN, orderR
	for i, line in ipairs(CinematicDB.testQueueLog) do
		if line:find("id=rq2 test=%S+ session=") then orderN = i end
		if line:find("id=rq1 test=%S+ session=") then orderR = i end
	end
	Check("Requeue: the next ran, then it again", orderN and orderR and orderN < orderR
		and (Result("rq1") or ""):find("result=DONE", 1, true) ~= nil, Result("rq1"))
	Check("Requeue: end counts each test once", box:find("Test queue done: 2 of 2 run", 1, true) ~= nil, box)
	Check("Requeue: nothing left", #Q.Pending() == 0 and CinematicDB.testQueueRun == nil and Kit.queueRequeue == nil)

	-- Requeue on the queue's last test, part way in (the user, 2026-12-02: simhere
	-- 5/5 at step 2/2, "it stops and will show up again next reload"): it starts
	-- again now, from its first step, the whole test as queued.
	-- (Its session a full sidebar title, the longest the app gives: the box said
	-- a made-up "rest-loops" and cut names at 34, the user, 2026-12-03: "the
	-- session names dont match to what the test shows".)
	local LONG = "Put Cinematic's polling loops to sleep at rest, then fights"
	ns.TestQueueList = { { id = "rq3", test = "kitcheck", args = "", session = LONG } }
	Q.Start()
	Advance(4)
	run = Kit.Running()
	while run and (run.stepNumber or 0) < 2 do Advance(0.5) end
	Check("Requeue last: requeued part way in", run and (run.stepNumber or 0) >= 2, run and run.stepNumber)
	Click(run.buttons.Requeue)
	Check("Requeue last: the box says the whole test starts over", box:find("starts over from its first step (all", 1, true)
		~= nil and box:find("Starting it over in a moment", 1, true) ~= nil, box)
	Advance(7) -- (the requeue box's 3 s, then the start box's 3 s)
	local again = Kit.Running()
	Check("Requeue last: still one test, its second try (not \"Queue 2/2\")", box:find("Queue 1/1, try 2 - rq3 - Session: ", 1, true) ~= nil, box)
	Check("a full sidebar title shown whole, not cut", box:find("Session: |cff7fd4ff" .. LONG .. "|r", 1, true) ~= nil, box)
	Check("Requeue last: it starts again now, not at the next reload", again ~= nil and again ~= run
		and again.def.name == "kitcheck", box)
	Check("Requeue last: the whole test, from its first step", again and again.steps and again.steps[1]
		and again.steps[1].number == 1 and #again.steps == #run.steps, again and again.steps and #again.steps)
	Advance(200)
	Check("Requeue last: then it ends with a result", (Result("rq3") or ""):find("result=DONE", 1, true) ~= nil, Result("rq3"))
	Check("Requeue last: nothing left", #Q.Pending() == 0 and CinematicDB.testQueueRun == nil, box)

	-- Later (the user, 2026-12-03: "stop the test on the current character but
	-- keep it in the queue for another"): no result, not done, the queue ends,
	-- and the next login (another character) offers it again.
	ns.TestQueueList = { { id = "lt1", test = "kitcheck", args = "", session = "S" }, { id = "lt2", test = "kitcheck", args = "1", session = "S" } }
	Q.Start()
	Advance(4)
	run = Kit.Running()
	Check("the test's row has Later", run and run.buttons and run.buttons.Later ~= nil)
	Click(run.buttons.Later)
	Check("Later: no result line, not done", Result("lt1") == nil and not CinematicDB.testQueueDone.lt1, Result("lt1"))
	Check("Later: its log says the run doesn't count", Has(CinematicDB[run.def.key .. "Log"], "KEPT FOR LATER by you") ~= nil)
	Check("Later: the queue ends, the box says it's kept", box:find("Test queue stopped: 0 of 2 run", 1, true) ~= nil
		and box:find("Test kit check is kept in the queue: log in on the right character", 1, true) ~= nil, box)
	Advance(40)
	Check("Later: nothing starts after it", Kit.Running() == nil and Result("lt1") == nil and Result("lt2") == nil)
	Check("Later: both still queued, no run state", #Q.Pending() == 2 and Q.Pending()[1].id == "lt1"
		and CinematicDB.testQueueRun == nil and Kit.queueLater == nil)
	Login(true, false) -- (a logout, then another character)
	Advance(6)
	Check("Later: offered again at the next login", Q.IsOpen() and #Q.Pending() == 2
		and not Has(CinematicDB.testQueueLog, "id=lt1 test=%S+ session=.- result=CUT"))
	Q.Close()
	ns.TestQueueList = {}

	-- A test's Reload button: the queue goes on after the reload.
	local function Labels(buttons)
		local list = {}
		for label in pairs(buttons or {}) do list[#list + 1] = label end
		table.sort(list)
		return list
	end
	ns.TestQueueList = { { id = "qe", test = "kitcheck", args = "", session = "S" }, { id = "qf", test = "kitcheck", args = "1", session = "S" } }
	Q.Start()
	Advance(4)
	run = Kit.Running()
	run:SaveResume()
	run.stopped = true -- (the reload)
	Login(false, true)
	-- (A box asking you, drawn after the kit's pickup and before the queue
	-- hooks in (its Q.Login, 5 s after the login): drawn again with Later,
	-- Requeue and Stop queue then. qa913, the user 2026-12-06: "no later button".)
	-- (A real reload starts the queue's file afresh: no hooks till Q.Login.)
	Kit.queueLater, Kit.queueRequeue, Kit.queueStop = nil, nil, nil
	Advance(3)
	local pickedUp = Kit.Running()
	local hookedEarly = Kit.queueLater ~= nil
	if pickedUp then
		pickedUp.waiting = pickedUp.waiting or {}
		pickedUp:Prompt("asks you", nil, nil, { "Yes" })
	end
	local before = pickedUp and pickedUp.buttons and pickedUp.buttons.Later ~= nil
	Advance(3)
	Check("picked up after the test's Reload", Has(CinematicDB.testQueueLog, "picked up after the reload: id=qe") ~= nil
		and Kit.Running() ~= nil)
	Check("after the pickup: the box asking you gets Later and Requeue", pickedUp and pickedUp.buttons
		and pickedUp.buttons.Later ~= nil and pickedUp.buttons.Requeue ~= nil,
		("run %s, hooked before %s, Later before %s, now: %s"):format(tostring(pickedUp ~= nil), tostring(hookedEarly),
		tostring(before), table.concat(Labels(pickedUp and pickedUp.buttons), ", ")))
	if pickedUp then pickedUp.waiting = nil end
	Advance(120)
	Check("qe DONE after the reload", (Result("qe") or ""):find("result=DONE", 1, true) ~= nil, Result("qe"))
	Check("then qf ran too", (Result("qf") or ""):find("result=DONE", 1, true) ~= nil, Result("qf"))

	-- A part left out by an earlier test (Gating: out for one reload, ticked
	-- back on), wanted but not loaded: the queue's Reload before the next
	-- test, which runs after it (2026-11-25 run qa412 skipped: "Style isn't
	-- loaded"). Still not loaded after that reload: it starts anyway, no loop.
	local realLoaded, out = ns.ModuleLoaded, {}
	ns.ModuleLoaded = function(name) if out[name] then return false end return realLoaded(name) end
	Check("every part loaded on the stand-in", #Q.PartsToLoad() == 0, table.concat(Q.PartsToLoad(), ", "))
	ns.TestQueueList = { { id = "qp1", test = "kitcheck", args = "1", session = "S" },
		{ id = "qp2", test = "kitcheck", args = "1", session = "S" }, { id = "qp3", test = "kitcheck", args = "1", session = "S" } }
	Q.Start()
	Advance(4)
	out.style = true -- (the test leaves Style out and ticks it back on)
	Advance(60)
	Check("parts out: qp1 DONE", (Result("qp1") or ""):find("result=DONE", 1, true) ~= nil, Result("qp1"))
	Check("parts out: Reload first, qp2 not started", box:find("Click Reload first: Style,", 1, true) ~= nil
		and Q.buttons and Q.buttons.Reload ~= nil and Q.buttons.Reload:GetAttribute("macrotext") == "/reload"
		and Kit.Running() == nil and not Has(CinematicDB.testQueueLog, "start id=qp2"), box)
	Check("parts out: the reason in the queue log", Has(CinematicDB.testQueueLog, "reload first for id=qp2: style wanted but not loaded") ~= nil)
	Advance(30)
	Check("parts out: it waits for the Reload", not Has(CinematicDB.testQueueLog, "start id=qp2") and CinematicDB.testQueueRun ~= nil)
	out.style = nil -- (the reload: loaded again)
	Login(false, true)
	Advance(9) -- (the queue looks at 5 s, starts 3 s after)
	Check("after the queue's Reload: goes on with qp2", Has(CinematicDB.testQueueLog, "after the queue's reload for id=qp2: every part loaded") ~= nil
		and Has(CinematicDB.testQueueLog, "start id=qp2") ~= nil and not (Result("qp2") or ""):find("CUT%-OFF"), Result("qp2"))
	out.cameras = true
	Advance(60)
	Check("after the queue's Reload: qp2 DONE", (Result("qp2") or ""):find("result=DONE", 1, true) ~= nil, Result("qp2"))
	Check("Cameras out: Reload first for qp3", box:find("Click Reload first: Cameras,", 1, true) ~= nil
		and not Has(CinematicDB.testQueueLog, "start id=qp3"), box)
	Login(false, true) -- (reloaded, Cameras still out)
	Advance(9)
	Check("still out after the Reload: qp3 starts anyway, no second Reload",
		Has(CinematicDB.testQueueLog, "still not loaded after the reload for id=qp3: cameras") ~= nil
		and Has(CinematicDB.testQueueLog, "start id=qp3") ~= nil)
	Advance(60)
	Check("qp3 DONE, the queue done", (Result("qp3") or ""):find("result=DONE", 1, true) ~= nil
		and box:find("^Test queue done: 3 of 3 run") ~= nil, box)
	ns.ModuleLoaded = realLoaded

	-- The last test ends within 3 s of its Reload (resumed at 2 s, the queue
	-- looks at 5 s): the queue still wraps up (2026-11-25: stuck on "That was
	-- the last one. Wrapping up..." after Gating audit fixes).
	ns.TestQueueList = { { id = "qr", test = "kitcheck", args = "", session = "S" } }
	local closedBefore = Kit.windowsClosed or 0
	Q.Start()
	Advance(4)
	run = Kit.Running()
	-- (Windows closed as a test starts and ends; Reload's "keep windows open"
	-- keeps nothing while a test or the queue goes. The user, 2026-11-25.)
	Check("windows closed as the test starts", (Kit.windowsClosed or 0) == closedBefore + 1, Kit.windowsClosed)
	local realReloadUI = ReloadUI
	ReloadUI = function() end
	local realSetting = ns.Setting
	ns.Setting = function(key) if key == "reloadKeepWindows" then return true end return realSetting(key) end
	ns.db.reloadState = { at = 1 }
	ns.Reload()
	Check("a reload mid-test keeps no windows to reopen", ns.TestKitHoldsWindows() and ns.db.reloadState == nil)
	run:SaveResume()
	run.stopped = true -- (the reload)
	Login(false, true)
	Advance(2.5)
	local resumed = Kit.Running()
	if resumed then Kit.Finish(resumed, true) end
	Check("quick end after the Reload: the last one's box", resumed ~= nil and box:find("That was the last one", 1, true) ~= nil, box)
	Advance(10)
	Check("quick end after the Reload: the queue still wraps up", box:find("^Test queue done: 1 of 1 run") ~= nil
		and CinematicDB.testQueueRun == nil and (Result("qr") or ""):find("result=DONE", 1, true) ~= nil, box)
	Check("quick end after the Reload: not called cut off", Has(CinematicDB.testQueueLog, "already moved on: 1/1") ~= nil
		and not (Result("qr") or ""):find("CUT%-OFF"), Result("qr"))
	Check("windows closed as the resumed test starts and ends", (Kit.windowsClosed or 0) == closedBefore + 3, Kit.windowsClosed)
	ns.Reload()
	Check("after the queue, a reload keeps open windows again", not ns.TestKitHoldsWindows()
		and type(ns.db.reloadState) == "table", tostring(ns.db.reloadState))
	ns.db.reloadState, ns.Setting, ReloadUI = nil, realSetting, realReloadUI

	-- A /reload of your own mid-test: cut off, the rest offered.
	ns.TestQueueList = { { id = "qg", test = "kitcheck", args = "", session = "S" }, { id = "qh", test = "kitcheck", args = "", session = "S" } }
	Q.Start()
	Advance(4)
	Kit.Running().stopped = true
	Login(false, true)
	Advance(6)
	Check("qg CUT-OFF", (Result("qg") or ""):find("result=CUT-OFF", 1, true) ~= nil, Result("qg"))
	Check("the rest offered again", Q.IsOpen() and Q.model.items[2].entry and Q.model.items[2].entry.id == "qh"
		and CinematicDB.testQueueRun == nil)
	Q.Close()

	-- Tidy: entries the sessions took off lose their copies; clear.
	Check("tidied: qa's copy gone (off the list)", CinematicDB.testQueue_qaLog == nil and not (CinematicDB.testQueueDone or {}).qa)
	Check("kept: qg's copy-free done mark", (CinematicDB.testQueueDone or {}).qg == true)
	ns.HandleSlash("debug testqueue clear")
	Check("clear: nothing waiting", #Q.Pending() == 0 and (Result("qh") or ""):find("CLEARED", 1, true) ~= nil)

	-- The last step's own Reload (your addons back after a solo): the run
	-- ended, DONE with its tallies, not CUT-OFF (three TRP3 runs, 2026-12-10).
	ns.TestQueueList = { { id = "qx", test = "kitcheck", args = "", session = "S" } }
	Q.Start()
	Advance(4)
	local last = Kit.Running()
	if last then
		last.index = #last.steps -- (on its last step: none left after the Reload)
		last:SaveResume()
		last.stopped = true
	end
	Login(false, true)
	Advance(6)
	Check("last step's Reload: DONE, not CUT-OFF", (Result("qx") or ""):find("result=DONE pass=%d+ fail=%d+ skip=%d+ %(ended at its last step's Reload%)") ~= nil,
		Result("qx"))
	Check("last step's Reload: the kit's note cleared", CinematicDB.testKitEndedAtReload == nil)
	Q.Close()
	ns.HandleSlash("debug testqueue clear")
	-- An older test (no end signal): the strip's Done copies its log, goes on.
	Kit.extraOld[1] = { cmd = "fakeold", file = "FakeOld.lua", log = "fakeOldLog" }
	local oldRuns = 0
	Q.RunOld = function(test)
		oldRuns = oldRuns + 1
		CinematicDB.fakeOldLog = { "start " .. test, "PASS one", "FAIL two", "verdicts: PASS FAIL" }
	end
	ns.TestQueueList = { { id = "qo", test = "fakeold", args = "", session = "Old one" }, { id = "qk", test = "kitcheck", args = "1", session = "S", needs = "Anywhere" } }
	Q.Start() -- (qk's needs: both Needs you, so the queued order stays, Q.Order)
	Check("older test: told on the box first", box:find("Queue 1/2 - qo - Session: |cff7fd4ffOld one|r\nfakeold (older test)", 1, true) ~= nil
		and box:find("click Done when its box says it's finished", 1, true) ~= nil, box)
	Advance(4)
	Check("older test: its command run, the strip up", oldRuns == 1 and Q.strip ~= nil
		and (Txt(Q.strip.text) or ""):find("When its box says it's finished, click Done", 1, true) ~= nil, Q.strip and Txt(Q.strip.text))
	Advance(30)
	Check("older test: the queue waits for Done", Result("qo") == nil and Kit.Running() == nil or (Kit.Running() and Kit.Running().stopped))
	Click(Q.strip.done)
	local qo = Result("qo")
	Check("Done: RAN with its PASS / FAIL lines counted", qo and qo:find("result=RAN pass=1 fail=1", 1, true) ~= nil, qo)
	Check("Done: its log copied apart", CinematicDB.testQueue_qoLog and CinematicDB.testQueue_qoLog[2] == "PASS one")	Advance(40)
	Check("then the next (a kit test) ran", (Result("qk") or ""):find("result=DONE", 1, true) ~= nil, Result("qk"))
	-- Stop queue mid older test; a reload mid older test.
	ns.TestQueueList = { { id = "qs", test = "fakeold", args = "", session = "Old one" }, { id = "qt", test = "fakeold", args = "", session = "Old two" } }
	Q.Start()
	Advance(4)
	Login(false, true)
	Advance(6)
	Check("reload mid older test: it goes on, the strip back", Has(CinematicDB.testQueueLog, "older test still going: id=qs") ~= nil
		and Result("qs") == nil)
	Click(Q.strip.stop)
	Check("Stop queue mid older test: STOPPED, may still be going", (Result("qs") or ""):find("result=STOPPED", 1, true) ~= nil
		and (Result("qs") or ""):find("type its command again", 1, true) ~= nil, Result("qs"))
	Check("Stop queue: the other left", #Q.Pending() == 1 and Q.Pending()[1].id == "qt")
	ns.TestQueueList = {}
	-- The picker lists the older ones last, as Older test.
	Q.Open()
	local oldRow
	-- (The stand-in older test: every real one is on the kit since 2026-11-29.)
	for _, item in ipairs(Q.model.items) do if item.name == "fakeold" then oldRow = item end end
	Check("picker: older tests listed (fakeold)", oldRow ~= nil and Q.Needs("fakeold") == "older")
	Click(Q.buttons["Needs me"])
	Check("Needs me doesn't check the older ones", not Q.model.checked["t:fakeold"])
	Q.Close()
	Kit.extraOld[1] = nil

	-- Per client: each client runs its own share, lists the rest as waiting.
	local here = Q.client
	local there = here == "retail" and "forever" or "retail"
	ns.TestQueueList = {
		{ id = "cm", test = "kitcheck", args = "1", session = "Mine", client = here },
		{ id = "cb", test = "kitcheck", args = "1", session = "Both", client = "both" },
		{ id = "cx", test = "kitcheck", args = "1", session = "Theirs", client = there },
	}
	local ids = {}
	for _, entry in ipairs(Q.Pending()) do ids[#ids + 1] = entry.id end
	Check("this client runs its own and both, not the other's", table.concat(ids, ",") == "cm,cb", table.concat(ids, ","))
	Check("the other's listed as elsewhere", #Q.Elsewhere() == 1 and Q.Elsewhere()[1].id == "cx")
	Q.Open()
	local awayHeader, awayRow
	for i, item in ipairs(Q.model.items) do
		if item.kind == "header" and item.text:find("WAITING FOR", 1, true) then awayHeader = item.text end
		if item.kind == "elsewhere" then awayRow = i end
	end
	Check("picker: a WAITING FOR section with it", awayHeader and awayHeader:find((there == "retail" and "RETAIL" or "WOW FOREVER"), 1, true)
		and awayRow ~= nil, awayHeader)
	Click(Q.buttons["Queued"])
	Check("the other client's can't be checked", not Q.model.checked.cx and Q.model.checked.cm and Q.model.checked.cb)
	Click(Q.buttons["Run checked"])
	Advance(40)
	local line = Result("cb")
	Check("result lines say the client", line and line:find("client=" .. here .. " id=cb", 1, true) ~= nil, line)
	Check("the other client's never ran here", Result("cx") == nil)
	ns.TestQueueList = {}

	-- In a fight: the next test waits for it to end; Start anyway skips the wait.
	local fight = true
	local lockdown, combat = InCombatLockdown, UnitAffectingCombat
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	ns.TestQueueList = { { id = "fa", test = "kitcheck", args = "1", session = "Fighter" }, { id = "fb", test = "kitcheck", args = "1", session = "Fighter" } }
	Q.Start()
	Check("in a fight: the box says it waits", box:find("Waiting for your fight to end", 1, true) ~= nil
		and box:find("Queue 1/2 - fa - Session: |cff7fd4ffFighter|r", 1, true) ~= nil, box)
	Advance(20)
	Check("in a fight: nothing starts", Result("fa") == nil and Has(CinematicDB.testQueueLog, "start id=fa") == nil)
	fight = false
	wow.Fire("PLAYER_REGEN_ENABLED")
	Advance(4)
	Check("the fight over: it starts", Has(CinematicDB.testQueueLog, "fight over, starting: id=fa") ~= nil
		and Has(CinematicDB.testQueueLog, "start id=fa") ~= nil)
	fight = true
	Advance(10)
	Check("next one, in a fight again: waits", Result("fa") ~= nil and box:find("Waiting for your fight to end", 1, true) ~= nil
		and box:find("Queue 2/2 - fb - ", 1, true) ~= nil, box)
	Click(Q.buttons["Start anyway"])
	Advance(10)
	Check("Start anyway: it starts in the fight", Has(CinematicDB.testQueueLog, "started anyway in the fight: id=fb") ~= nil
		and Result("fb") ~= nil, Result("fb"))
	Advance(5)
	Check("ended in a fight: no Reload yet, the box says it comes", Q.buttons and Q.buttons.Reload == nil
		and Q.buttons.Close ~= nil and (Q.endSub or ""):find("comes when your fight is over", 1, true) ~= nil, Q.endSub)
	fight = false
	wow.Fire("PLAYER_REGEN_ENABLED")
	Check("the fight over: Reload there", Q.buttons and Q.buttons.Reload ~= nil
		and not (Q.endSub or ""):find("fight", 1, true), Q.endSub)
	InCombatLockdown, UnitAffectingCombat = lockdown, combat
	ns.TestQueueList = {}

	-- Report issue: on a kit test's row, with its step and what it asked; on an older test's strip.
	ns.TestQueueList = { { id = "qr", test = "kitcheck", args = "", session = "Reporter" } }
	Q.Start()
	Advance(4)
	run = Kit.Running()
	Check("the test's row has Report issue", run and run.buttons and run.buttons["Report issue"] ~= nil)
	Click(run.buttons["Report issue"])
	local rbox = Q.reportBox
	Check("report box: the test and its step", rbox and (Txt(rbox.what) or ""):find("Test kit check|r, step %d+/12")
		and (Txt(rbox.what) or ""):find("Queued by Reporter", 1, true) ~= nil, rbox and Txt(rbox.what))
	-- A long "It asked" wraps to many lines: the typing box moves down under it and the box grows.
	local realHeight = rbox.what.GetStringHeight
	local realSetHeight, grown = rbox.SetHeight, nil
	rbox.what.GetStringHeight = function() return 90 end
	rbox.SetHeight = function(self, h) grown = h; return realSetHeight(self, h) end
	Q.OpenReport({ run = run })
	Check("report box: long text grows the box to fit it", (grown or 0) >= 44 + 90 + 10 + 86 + 20 + 54, grown)
	rbox.what.GetStringHeight, rbox.SetHeight = realHeight, realSetHeight
	rbox.input:SetText("mousing over,\n\"nothing\" happens  ")
	local stepBefore = run.stepNumber
	Click(rbox.buttons["Send and skip step"])
	local issue = Has(CinematicDB.testQueueLog, "issue client=")
	Check("queue log: the issue with id, test, step and message", issue
		and issue:find(('issue client=%s id=qr test=kitcheck step=%s/12:'):format(Q.client, tostring(stepBefore)), 1, true)
		and issue:find('msg="mousing over, \\"nothing\\" happens"', 1, true) ~= nil, issue)
	Check("the test's own log: an ISSUE line", Has(CinematicDB.kitCheckTestLog, "ISSUE reported by you at step") ~= nil)
	Check("Send and skip step: the step skipped", Has(CinematicDB.kitCheckTestLog, "SKIP .-: skipped by you") ~= nil)
	Advance(60)
	Check("the run went on to its result", (Result("qr") or ""):find("result=DONE", 1, true) ~= nil, Result("qr"))
	Check("its copied log keeps the ISSUE line", Has(CinematicDB.testQueue_qrLog, "ISSUE reported by you") ~= nil)
	Kit.extraOld[1] = { cmd = "fakeold", file = "FakeOld.lua", log = "fakeOldLog" }
	ns.TestQueueList = { { id = "qq", test = "fakeold", args = "", session = "Old reporter" } }
	Q.Start()
	Advance(4)
	Click(Q.strip.report)
	Check("older test: the report box says so, no skip", (Txt(Q.reportBox.what) or ""):find("an older test", 1, true) ~= nil)
	Q.reportBox.input:SetText("the box never said finished")
	Click(Q.reportBox.buttons["Send, keep going"])
	Check("older test: issue logged with step=older", Has(CinematicDB.testQueueLog, "issue client=%S+ id=qq test=fakeold step=older") ~= nil)
	Click(Q.strip.done)
	Advance(5) -- (the queue's end after the last one)
	Kit.extraOld[1] = nil
	ns.TestQueueList = {}

	ns.HandleSlash("debug testqueue")
	Check("/cine debug testqueue with none queued: the picker, every test", Q.IsOpen()
		and (Q.model.items[2].text or ""):find("Nothing queued", 1, true) ~= nil)
	Click(Q.buttons["None"])
	Q.model.checked["t:kitcheck"] = true
	Click(Q.buttons["Run checked"])
	Advance(60)
	local picked = Has(CinematicDB.testQueueLog, 'session="You %(picked in game%)" result=DONE')
	Check("a test picked in game, not queued, runs and is recorded", picked ~= nil, picked)
	Check("its stand-in entry dropped after", (function() Login(false, true) Advance(6) return CinematicDB.testQueueExtra == nil end)())

	-- Reset Settings / Reset Everything (the user, 2026-11-23: a test already
	-- run came back after a reset): the dev copy keeps the queue's done marks,
	-- results and logs, and the test isn't offered again.
	for _, settingsOnly in ipairs({ true, false }) do
		local what = settingsOnly and "Reset Settings" or "Reset Everything"
		local id = settingsOnly and "rs1" or "rs2"
		ns.TestQueueList = { { id = id, test = "kitcheck", args = "1", session = "Reset" } }
		Q.Start()
		Advance(40)
		Check(what .. ": " .. id .. " ran first", (Result(id) or ""):find("result=DONE", 1, true) ~= nil, Result(id))
		local reload, reloaded, layouts = ns.Reload, false, ns.ResetLayouts
		ns.Reload = function() reloaded = true end
		-- (Edit Mode's layouts: the stand-in has none to put back, not this check.)
		ns.ResetLayouts = function() return true end
		local ok, err = pcall(ns.ResetAddon, settingsOnly)
		ns.Reload, ns.ResetLayouts = reload, layouts
		Check(what .. ": ran", ok and reloaded, err)
		ns.db = CinematicDB or {} -- (the reload's new db)
		CinematicDB = ns.db
		ns.db.log = ns.db.log or {} -- (as the reload's load makes it)
		Check(what .. ": done mark kept", (CinematicDB.testQueueDone or {})[id] == true)
		Check(what .. ": result line and log kept", Result(id) ~= nil and type(CinematicDB["testQueue_" .. id .. "Log"]) == "table")
		Login(false, true)
		Advance(6)
		Check(what .. ": not offered again", not Q.IsOpen() and #Q.Pending() == 0)
		Q.Close()
	end

	-- Run as one (the user, 2026-11-25: "so many reloads to turn addons on,
	-- turn them off"): every queued addon kit test is one run, one baseline
	-- for all, last in the queue, its put-back Reload the queue's own.
	local kitDef = Kit.Has("addonkit")
	Check("addon kit: merges and goes last", kitDef and kitDef.mergeArgs and kitDef.lastInQueue)
	local order = Q.Order({ { id = "a1", test = "addonkit", args = "Foo" }, { id = "g1", test = "gating" },
		{ id = "k1", test = "kitcheck", args = "" } })
	Check("addon kit after even Gating", order[1].id == "k1" and order[2].id == "g1" and order[3].id == "a1")
	local list, merged = Q.Merge({ { id = "k1", test = "kitcheck", args = "" },
		{ id = "a1", test = "addonkit", args = "Foo", session = "One" },
		{ id = "a2", test = "addonkit", args = "Bar foo", session = "Two" },
		{ id = "a3", test = "addonkit", args = "2", session = "Three" },
		{ id = "a4", test = "addonkit", args = "Baz", session = "One" } })
	local runIds = {}
	for i, entry in ipairs(list) do runIds[i] = entry.id end
	Check("merge: one run for the addon kit's entries, a steps one alone", table.concat(runIds, " ") == "k1 a1 a3",
		table.concat(runIds, " "))
	Check("merge: words joined once each, sessions named once", merged.a1 and merged.a1.args == "Foo Bar Baz"
		and table.concat(merged.a1.also, " ") == "a2 a4" and merged.a1.sessions == "One + Two" and merged.a3 == nil,
		merged.a1 and (merged.a1.args .. " | " .. merged.a1.sessions))
	local _, every = Q.Merge({ { id = "a1", test = "addonkit", args = "Foo" }, { id = "a2", test = "addonkit", args = "" } })
	Check("merge: an entry with no words means every addon", every.a1 and every.a1.args == "")

	local seenArgs, folded = {}, nil
	Kit.Define({ name = "mergecheck", key = "mergeCheckTest", title = "Merge check", mergeArgs = true, lastInQueue = true,
		steps = { { key = "one", title = "its words", run = function(r)
			seenArgs[#seenArgs + 1] = r.arg or ""
			folded = Q.FoldReload("get your addons back")
		end } } })
	ns.TestQueueList = { { id = "m1", test = "mergecheck", args = "Foo", session = "One" },
		{ id = "m2", test = "mergecheck", args = "Bar", session = "Two" },
		{ id = "m3", test = "kitcheck", args = "1", session = "Three" } }
	Q.Start()
	Advance(60)
	Check("run as one: started once with both words", #seenArgs == 1 and seenArgs[1]:find("Foo Bar", 1, true) ~= nil,
		table.concat(seenArgs, " / "))
	Check("run as one: kitcheck ran first", (Result("m3") or ""):find("result=DONE", 1, true) ~= nil
		and Has(CinematicDB.testQueueLog, "start id=m3") ~= nil and Has(CinematicDB.testQueueLog, "start id=m1") ~= nil)
	Check("run as one: each entry its result line", (Result("m1") or ""):find("result=DONE", 1, true) ~= nil
		and (Result("m2") or ""):find("result=DONE .-%(run as one with id=m1%) log=testQueue_m2Log$") ~= nil, Result("m2"))
	Check("run as one: each entry its log copy", type(CinematicDB.testQueue_m2Log) == "table" and #CinematicDB.testQueue_m2Log > 0)
	Check("run as one: nothing left queued", #Q.Pending() == 0, #Q.Pending())
	Check("last in queue: its Reload is the queue's", folded == true
		and (box or ""):find("Reload to save the results for the sessions and get your addons back.", 1, true) ~= nil, box)
	-- (Not last: the test keeps its own Reload.)
	ns.TestQueueList = { { id = "m4", test = "mergecheck", args = "", session = "One" } }
	CinematicDB.testQueueRun = { ids = { "m4", "m5" }, index = 1, current = "m4", results = {} }
	Check("not last in queue: no fold", Q.FoldReload("x") == false)
	CinematicDB.testQueueRun = nil
	-- (A step's key, as the queue keeps it since 2026-12-03: a steps entry, alone like a number.)
	local byKey, keyMerged = Q.Merge({ { id = "s1", test = "mergecheck", args = "Foo" },
		{ id = "s2", test = "mergecheck", args = "one" }, { id = "s3", test = "mergecheck", args = "Bar" } })
	local keyIds = {}
	for i, entry in ipairs(byKey) do keyIds[i] = entry.id end
	Check("merge: an entry naming a step's key runs alone", table.concat(keyIds, " ") == "s1 s2"
		and keyMerged.s1 and keyMerged.s1.args == "Foo Bar" and keyMerged.s2 == nil, table.concat(keyIds, " "))
	ns.TestQueueList = {}

	-- A place (zone, class: testqueue.py --zone --class): in the title, and a
	-- Run all runs only the ones for where you are, naming the rest (the user,
	-- 2026-12-02: "it should be in the title").
	GetRealZoneText = function() return "Stormwind City" end
	GetZoneText = function() return "Stormwind City" end
	UnitClass = function() return "Mage", "MAGE" end
	local storm = { id = "pz1", test = "kitcheck", args = "1", session = "S", zone = "Stormwind City", class = "MAGE" }
	local wet = { id = "pz2", test = "kitcheck", args = "1", session = "S", zone = "Wetlands", class = "DRUID" }
	local druidHere = { id = "pz3", test = "kitcheck", args = "1", session = "S", zone = "Stormwind City", class = "DRUID" }
	local place, atPlace = Q.Place(storm)
	Check("place: the zone in capitals, the class", place == "STORMWIND CITY, mage" and atPlace == true, place)
	Check("place: not here in another zone", select(2, Q.Place(wet)) == false)
	Check("place: not here on another class", select(2, Q.Place(druidHere)) == false)
	Check("place: none set, anywhere", Q.Place({ test = "kitcheck" }) == nil and select(2, Q.Place({ test = "kitcheck" })))
	-- A test's own character check (def.character, the user 2026-12-05:
	-- minimaptarget needs a character with gathering tracking): held while it
	-- says no, its words first in the title; an erroring check holds it too.
	local checkDef = ns.TestKit.Has("kitcheck")
	local charYes = false
	checkDef.character = function() return charYes, "a character with Find Herbs" end
	local charPlace, charHere = Q.Place({ test = "kitcheck" })
	Check("character: held, its words", charPlace == "a character with Find Herbs" and charHere == false, charPlace)
	local withZone = { test = "kitcheck", zone = "Stormwind City" }
	Check("character: before the zone", Q.Place(withZone) == "a character with Find Herbs, STORMWIND CITY"
		and select(2, Q.Place(withZone)) == false, Q.Place(withZone))
	charYes = true
	Check("character: ok, runs anywhere", Q.Place({ test = "kitcheck" }) == nil and select(2, Q.Place({ test = "kitcheck" })))
	checkDef.character = function() error("boom") end
	Check("character: an error holds it", select(2, Q.Place({ test = "kitcheck" })) == false)
	checkDef.character = nil
	ns.TestQueueList = { wet, storm, druidHere }
	Q.Start()
	local placeIds = CinematicDB.testQueueRun and CinematicDB.testQueueRun.ids or {}
	Check("Run all: only the test for where you are", #placeIds == 1 and placeIds[1] == "pz1", table.concat(placeIds, ","))
	Check("Run all: the rest named", (Q.awayWords or ""):find("2 wait for: WETLANDS, druid; STORMWIND CITY, druid", 1, true)
		~= nil, Q.awayWords)
	Advance(20)
	CinematicDB.testQueueRun = nil
	CinematicDB.testQueueDone = {}
	ns.TestQueueList = { wet }
	local printed
	local print0 = ns.Print
	ns.Print = function(text) printed = text end
	Q.Start()
	ns.Print = print0
	Check("nothing here: nothing runs, and it says where", CinematicDB.testQueueRun == nil
		and (printed or ""):find("1 waits for: WETLANDS, druid", 1, true) ~= nil, printed)
	Q.awayWords = nil

	-- Finished on another account (testqueue.py's ns.TestQueueDone, the user,
	-- 2026-12-25: an alt account was offered the main one's finished tests).
	local other = client == "retail" and "forever" or "retail"
	CinematicDB.testQueueDone = { own = true }
	ns.TestQueueList = {
		{ id = "own", test = "kitcheck", args = "1", session = "S" },
		{ id = "alt", test = "kitcheck", args = "1", session = "S", client = "both" },
		{ id = "left", test = "kitcheck", args = "1", session = "S", client = "both" },
		{ id = "far", test = "kitcheck", args = "1", session = "S", client = other },
		{ id = "farleft", test = "kitcheck", args = "1", session = "S", client = other },
	}
	local function Ids(list)
		local out = {}
		for n, entry in ipairs(list) do out[n] = entry.id end
		return table.concat(out, " ")
	end
	ns.TestQueueDone = nil
	Check("accounts: no shared marks, only this account's own", Ids(Q.Pending()) == "alt left"
		and Ids(Q.Elsewhere()) == "far farleft", Ids(Q.Pending()) .. " / " .. Ids(Q.Elsewhere()))
	ns.TestQueueDone = { [client] = { alt = true }, [other] = { left = true, far = true } }
	Check("accounts: another account's finished test skipped, the other client's marks don't count here",
		Ids(Q.Pending()) == "left", Ids(Q.Pending()))
	Check("accounts: the other client's finished test isn't listed as waiting", Ids(Q.Elsewhere()) == "farleft",
		Ids(Q.Elsewhere()))
	Check("accounts: this account's own marks untouched", CinematicDB.testQueueDone.alt == nil)
	ns.TestQueueDone, ns.TestQueueList, CinematicDB.testQueueDone = nil, {}, {}
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "testqueue: all pass" or ("testqueue: " .. fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
