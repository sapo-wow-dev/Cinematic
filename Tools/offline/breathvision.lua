-- Vitals Vision's low breath (Atmosphere/BreathVision.lua; offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/breathvision.lua < /dev/null
-- On both clients' stand-ins, the game's breath timer fired as Forever's
-- probe saw it (queue q8597, 2026-12-11: START 60000/60000 at -1 diving,
-- START with what's left at 10 coming up, STOP):
--   * the switches: Breath tab on to start, under the page; Style's under it;
--   * the level: none above Starts, full at Full, eased between;
--   * shown only with the page and the Breath tab on, the timer running,
--     alive and its Show in row on; nothing on land;
--   * breath worked out from the event: falling while you dive, rising as
--     you come up (no pulse then), clamped at max; a timer read back after a
--     /reload under water; other timers (fatigue) left alone;
--   * the game's bar hidden while it runs (if ticked) and put back at the
--     stop, the page's switch off, death;
--   * creeping in: the edges' reach grows as breath drops; the urgent
--     stretch (under 20% left, draining): the edges surge on a beat and the
--     screen darkens, more toward the end; none coming up or with its tick off;
--   * the look: strength, out of combat, edges off, the water art (effect
--     234, drawn on Forever too) in the look's colour, off with its tick;
--   * the loop only while the timer runs (or a test);
--   * both pages build with their Breath tabs, and the test runs to the end.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.02 end

-- Whether Breath Vision's loop runs: a frame's update loop made in
-- BreathVision.lua that calls its Update.
local function LoopOn(wow)
	for _, frame in ipairs(wow.frames) do
		local update = frame._scripts and frame._scripts.OnUpdate
		local seen = {}
		local function Walk(f, depth)
			if depth > 8 or seen[f] or type(f) ~= "function" then return false end
			seen[f] = true
			local info = debug.getinfo(f, "S")
			if info.source:find("BreathVision.lua", 1, true) then
				for i = 1, 60 do
					local name = debug.getupvalue(f, i)
					if not name then break end
					if name == "Update" then return true end
				end
			end
			for i = 1, 60 do
				local name, value = debug.getupvalue(f, i)
				if not name then break end
				if Walk(value, depth + 1) then return true end
			end
			return false
		end
		if update and Walk(update, 0) then return true, frame, update end
	end
	return false
end

local function RunClient(client)
	print("== " .. client)
	CinematicDB = nil -- (a fresh install each client)
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	if not ns.RefreshBreathVision then
		Check("BreathVision loaded", false)
		return
	end
	local now = 100
	local timers, tickers = {}, {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	Screenshot = function() end
	ns.IsCineModeOn = function() return false end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	ns.noRealLayout = true
	wow.Methods.SetAlpha = function(self, alpha) self._alpha = alpha end
	wow.Methods.GetAlpha = function(self) return self._alpha or 1 end
	local dead, fighting = false, false
	_G.UnitIsDeadOrGhost = function() return dead end
	_G.UnitAffectingCombat = function() return fighting end
	_G.InCombatLockdown = function() return fighting end
	-- The game's bar: retail's container (Forever's too), its one frame.
	local bar = { _alpha = 1 }
	function bar:SetAlpha(a) self._alpha = a end
	function bar:GetAlpha() return self._alpha end
	local barUp = false
	_G.MirrorTimerContainer = { GetActiveTimer = function(_, name) return barUp and name == "BREATH" and bar or nil end }
	local function Start(value, scale)
		barUp = true
		wow.Fire("MIRROR_TIMER_START", "BREATH", value, 60000, scale, 0, "Breath")
	end
	local function Stop()
		wow.Fire("MIRROR_TIMER_STOP", "BREATH")
		barUp = false
	end
	-- (Its loop run as the game does, 0.1 s a frame, while it's on.)
	local function Step(seconds)
		local stop = now + seconds
		while now < stop - 1e-6 do
			now = now + 0.1
			ns.SyncFeatureLoops()
			local on, frame, update = LoopOn(wow)
			if on then update(frame, 0.1) else ns.RefreshBreathVision() end
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do pcall(due[i].fn) end
			for _, t in ipairs(tickers) do
				if not t.cancelled and t.next <= now then
					t.next = now + t.every
					pcall(t.fn, t)
				end
			end
		end
	end

	local db = ns.db
	local TAB = ns.VITALS_BREATH_TAB
	Check("Breath tab on to start", ns.DEFAULTS[TAB] == true and db[TAB] == true, tostring(db[TAB]))
	-- Setups from before keep it off (Migrations.lua's BreathOffForOld): unset
	-- goes off, in profiles and reset points too; a choice already made stays.
	Check("migration step ran", db.breathOffV1 == true, tostring(db.breathOffV1))
	local old = { profiles = { Mine = { settings = {} }, Set = { [TAB] = true } }, profileResetPoints = { { } } }
	ns.BreathOffForOld(old)
	Check("old setup: Breath off", old[TAB] == false and old.profiles.Mine.settings[TAB] == false
		and old.profileResetPoints[1][TAB] == false, tostring(old[TAB]))
	Check("old setup: a set choice kept", old.profiles.Set[TAB] == true, tostring(old.profiles.Set[TAB]))
	Check("Breath tab under the page", ns.PageSwitchOf(TAB) == "lowHealth", ns.PageSwitchOf(TAB))
	Check("Style's Breath tab under the Vision's", ns.PageSwitchOf(ns.VITALS_TABS.breath) == TAB,
		ns.PageSwitchOf(ns.VITALS_TABS.breath))

	local L = ns.BreathVisionLevelAt
	for _, case in ipairs({ { 1, 0 }, { 0.7, 0 }, { 0.1, 1 }, { 0, 1 }, { 0.4, 0.5 } }) do
		Check(("level at %d%% is %.2f"):format(case[1] * 100, case[2]), Near(L(case[1]), case[2]), L(case[1]))
	end

	local function State() return ns.BreathVisionState() end
	db.lowHealth = true
	ns.SyncFeatureLoops()
	Check("on land, tab off: no loop", not LoopOn(wow))
	db[TAB] = true
	db.lowBreathHideBar = true -- (off to start since 2896aabd: the checks below are of a player who ticked it)
	ns.RefreshBreathVision()
	ns.SyncFeatureLoops()
	Check("on land, tab on: no loop, hidden", not LoopOn(wow) and not State().shown)

	-- Diving.
	Start(60000, -1)
	Check("dive: the timer kept", State().timer and State().max == 60000)
	Check("dive: the loop on at once", LoopOn(wow))
	Check("dive, full breath: hidden (above Starts)", not State().shown, State().level)
	Check("dive: the game's bar hidden", bar._alpha == 0, bar._alpha)
	Step(25) -- (35 s left: 58%, the hint)
	local hint = State()
	Check("25 s under: shown, a hint (level low)", hint.shown and hint.level > 0 and hint.level < 0.3, hint.level)
	Step(15) -- (20 s left: a third)
	local s = State()
	Check("40 s under: 20 s left", Near(s.left / 1000, 20), s.left)
	Check("40 s under: shown, part way in", s.shown and s.level > 0.2 and s.level < 1, s.level)
	Check("creeping in: the edges reach further than at the hint", s.edgeReach > hint.edgeReach * 1.5,
		("%.3f vs %.3f"):format(s.edgeReach or -1, hint.edgeReach or -1))
	Check("40 s under: not urgent yet, no darkening", s.urgent == 0 and s.dark == 0, s.urgent)
	Check("the water art set (effect 234)", s.waterSet)
	Check("the water art drawn", s.water)
	Step(45) -- (past 0: drowning)
	s = State()
	Check("out of breath: left clamped at 0", s.left == 0, s.left)
	Check("out of breath: all the way in", Near(s.level, 1), s.level)
	Check("out of breath: fully urgent, the screen darkened", Near(s.urgent, 1) and s.dark > 0.3, s.dark)
	local lo, hi = math.huge, 0
	for _ = 1, 20 do
		Step(0.1)
		local r = State().edgeReach
		lo, hi = math.min(lo, r), math.max(hi, r)
	end
	Check("out of breath: the edges surge in on each beat", hi > lo * 1.15, ("%.3f to %.3f"):format(lo, hi))
	db.lowBreathPulse = false
	Step(0.5)
	s = State()
	Check("tick off: no beat, no darkening", s.urgent == 0 and s.dark == 0, s.dark)
	db.lowBreathPulse = true

	-- Coming up: refilling at 10x, no pulse, the bar still hidden.
	Start(2000, 10)
	Step(0.1)
	local rising = State().left
	Check("coming up: refilling", rising > 2000, rising)
	Check("coming up: not urgent, no darkening", State().urgent == 0 and State().dark == 0, State().dark)
	Step(10)
	Check("coming up: clamped at max", State().left == 60000, State().left)
	Check("refilled: hidden", not State().shown)
	Stop()
	Step(0.2)
	Check("stop: the bar put back", bar._alpha == 1, bar._alpha)
	Check("stop: no timer, hidden", not State().timer and not State().shown)
	Check("stop: the darkening hidden with it (qef97 read a dark of 0.31 on land)", State().dark == 0, State().dark)
	ns.SyncFeatureLoops()
	Check("stop: no loop", not LoopOn(wow))

	-- Other timers left alone.
	wow.Fire("MIRROR_TIMER_START", "EXHAUSTION", 60000, 60000, -1, 0, "Fatigue")
	Check("fatigue: not ours", not State().timer)

	-- Hide the bar off; the switch off mid-dive; death.
	db.lowBreathHideBar = false
	Start(10000, -1)
	Step(0.2)
	Check("hide bar off: the bar stays", bar._alpha == 1 and State().shown, bar._alpha)
	db.lowBreathHideBar = true
	Step(0.2)
	Check("hide bar on again: hidden", bar._alpha == 0)
	db[TAB] = false
	ns.RefreshBreathVision()
	Check("tab off mid-dive: hidden, the bar put back", not State().shown and bar._alpha == 1, bar._alpha)
	db[TAB] = true
	ns.RefreshBreathVision()
	db.lowHealth = false
	ns.RefreshBreathVision()
	Check("page off mid-dive: hidden, the bar put back", not State().shown and bar._alpha == 1)
	db.lowHealth = true
	ns.RefreshBreathVision()
	dead = true
	wow.Fire("PLAYER_DEAD")
	Check("dead: hidden, the bar put back", not State().shown and bar._alpha == 1 and not State().timer)
	dead = false

	-- Show in row.
	Start(10000, -1)
	db.lowBreathAlways = false
	local rowOn = false
	local realRow = ns.RowOnNow
	ns.RowOnNow = function(key) return key == "vision:lowBreath" and rowOn end
	now = now + 1
	ns.RefreshBreathVision()
	Check("Show in row off here: hidden", not State().shown)
	rowOn = true
	now = now + 1
	ns.RefreshBreathVision()
	Check("Show in row on here: shown", State().shown)
	ns.RowOnNow = realRow
	db.lowBreathAlways = true

	-- The look (the Style page's: on).
	db.styleGeneral, db.lowHealthStyle = true, true
	db.lowBreathStrength, db.lowBreathCalm = 1, 0.5
	fighting = true
	ns.RefreshBreathVision()
	Check("in a fight: full strength", Near(State().strength, 1), State().strength)
	fighting = false
	ns.RefreshBreathVision()
	Check("out of a fight: the calm share", Near(State().strength, 0.5), State().strength)
	db.lowBreathEdges = false
	ns.RefreshBreathVision()
	Check("edges off: none", State().edgeAlpha == 0, State().edgeAlpha)
	db.lowBreathEdges = true
	db.lowBreathWater = false
	ns.RefreshBreathVision()
	Check("water off: none", not State().waterSet and not State().water)
	db.lowBreathWater = true
	ns.RefreshBreathVision()
	Check("water on again: drawn", State().water)
	Stop()
	ns.RefreshBreathVision()

	-- A /reload under water: read back from the game.
	_G.GetMirrorTimerInfo = function(i)
		if i == 2 then return "BREATH", 0, 60000, -1, 0, "Breath" end
		return "UNKNOWN", 0, 0, 0, 0, ""
	end
	_G.GetMirrorTimerProgress = function() return 5000 end
	wow.Fire("PLAYER_ENTERING_WORLD")
	Check("reload under water: the timer read back", State().timer and Near(State().left / 1000, 5), State().left)
	_G.GetMirrorTimerInfo = function() return "UNKNOWN", 0, 0, 0, 0, "" end
	wow.Fire("PLAYER_ENTERING_WORLD")
	Check("reload on land: no timer", not State().timer)

	-- The pages, built as opening them in game does.
	Check("Vitals pages not made at login", ns.VitalsVisionPageTest == nil and ns.breathVisionPreview == nil)
	local vitalsPages = {}
	for _, name in ipairs({ "Vitals Vision", "Vitals Style" }) do
		vitalsPages[#vitalsPages + 1] = { canvas = ns.settingsCanvases and ns.settingsCanvases[name] }
	end
	ns.MakeLazyPages("breathvision test", vitalsPages)
	local okV, errV = pcall(ns.OpenOptions, "Vitals Vision")
	Check("Vitals Vision page builds", okV, errV)
	Check("its Breath row's switch made", ns.VitalsVisionPageTest and ns.VitalsVisionPageTest.Control(TAB) ~= nil)
	local okS, errS = pcall(ns.OpenOptions, "Vitals Style")
	Check("Vitals Style page builds", okS, errS)
	Check("its Breath tab's preview made", ns.breathVisionPreview ~= nil)
	local tabs = 0
	for _, each in ipairs(ns.tabContainers or {}) do
		if each.key == ns.VITALS_TABS.breath then tabs = tabs + 1 end
	end
	Check("Style's Breath is a tab container", tabs == 1, tabs)

	-- The page's test: shown with the tab off too, then gone.
	db[TAB] = false
	ns.TestBreathVision()
	ns.SyncFeatureLoops()
	Check("test: the loop runs with the tab off", LoopOn(wow))
	Step(5)
	local mid = State()
	Check("test: halfway, part way in", mid.shown and mid.mode == "test" and mid.level > 0.1, mid.level)
	Step(10)
	Check("test: done, hidden again", not State().shown and ns.BreathVisionTestLeft() == nil)
	ns.SyncFeatureLoops()
	Check("test done, tab off: no loop", not LoopOn(wow))

	-- The in-game test's hands-off Breath steps, through.
	local before = {}
	for _, key in ipairs({ TAB, "lowHealth", "lowBreathStart" }) do before[key] = db[key] end
	ns.HandleSlash("debug manavision breathpages breathtest")
	Step(60)
	local log = CinematicDB.manaVisionTestLog or {}
	local done
	for _, line in ipairs(log) do if line:find("DONE: ") then done = line end end
	Check("kit steps breathpages, breathtest: DONE", done ~= nil, done or log[#log])
	Check("kit steps: no fail", done and done:find(" 0 fail", 1, true) ~= nil, done)
	for key, value in pairs(before) do
		Check("put back " .. key, db[key] == value, tostring(db[key]) .. " vs " .. tostring(value))
	end
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
