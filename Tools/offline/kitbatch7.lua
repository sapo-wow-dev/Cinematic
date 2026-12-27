-- Kit batch 7 (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/kitbatch7.lua [forever|retail] < /dev/null
-- The older tests rewritten onto the test kit (Dev/TestKit.lua): rulewords,
-- whysecret, whytest, favlines, mappin, followtest, npctitle, reloadpaths,
-- officon, pagestate, aggro, xprelog, portal. Each is a kit test, its old
-- start function is gone; on the stand-in, with pretend timers, each starts
-- with no Lua error (typed again: stopped), and the ones that can finish
-- here do: portal's reel, aggro clear, pagestate with a preview up,
-- reloadpaths' last step, whytest's Recent step, xprelog at the top level.
-- (Driven through ns.TestKitRun, as Slash.lua's debug fallback does: until
-- Slash.lua's old branches for these go, /cine debug <cmd> reaches them
-- first; said as a NOTE, not a FAIL.) PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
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

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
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
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
InCombatLockdown = function() return false end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
Screenshot = function() end
-- (Edit Mode as a stand-in: no layouts to read.)
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {} } end
ns.ActiveLayoutName = function() return "Mine" end

local TESTS = {
	{ cmd = "rulewords", key = "ruleWords", old = "RuleWordsTest" },
	{ cmd = "whysecret", key = "whySecretTest", old = "WhySecretTest" },
	{ cmd = "whytest", key = "whytestTest", old = "WhyTest" },
	{ cmd = "favlines", key = "favLinesTest", old = "FavLinesTest" },
	{ cmd = "mappin", key = "mapPin", old = "MapPinTest" },
	{ cmd = "followtest", key = "followTest", old = "FollowHudTest" },
	{ cmd = "npctitle", key = "npcTitle", old = "NpcTitleTest" },
	{ cmd = "reloadpaths", key = "reloadPaths", old = "ReloadPathsTest" },
	{ cmd = "officon", key = "offIcon", old = "OffscreenIconTest" },
	{ cmd = "pagestate", key = "pageState", old = "PageStateDebug" },
	{ cmd = "aggrotest", key = "aggroTest", old = "AggroTest" },
	{ cmd = "xprelog", key = "xpRelogTest", old = "XpRelogTest" },
	{ cmd = "portal", key = "portalTest", old = "ScoutPortal" },
}

local function Log(key) return CinematicDB[key .. "Log"] or {} end
local function Run(text) return ns.TestKitRun(text) end
local function Running() return ns.TestKit.Running() and not ns.TestKit.Running().stopped end
local function Ended(key)
	return Has(Log(key), "DONE: ") or Has(Log(key), "STOPPED: ")
end
local function NoLuaError(key)
	return Has(Log(key), "Lua error") == nil, Has(Log(key), "Lua error")
end

-- Each one: a kit test, the old start function gone; started, no Lua error
-- in its first steps, typed again: stopped.
for _, t in ipairs(TESTS) do
	local def = ns.TestKit.Has(t.cmd)
	Check(t.cmd .. ": a kit test, key " .. t.key, def ~= nil and def.key == t.key, def and def.key)
	Check(t.cmd .. ": old ns." .. t.old .. " gone", ns[t.old] == nil)
	Run(t.cmd)
	Advance(6)
	if Running() then Run(t.cmd) end -- (typed again: stops)
	Advance(1)
	Check(t.cmd .. ": ran and ended", Ended(t.key) ~= nil, Log(t.key)[#Log(t.key)])
	local clean, line = NoLuaError(t.key)
	Check(t.cmd .. ": no Lua error", clean, line)
	Check(t.cmd .. ": nothing left running", not Running())
end

-- The ones that can finish on the stand-in.
Run("portal 1 s1")
Advance(40)
local done = Has(Log("portalTest"), "DONE: ")
Check("portal reel: DONE with its PASS", done and done:find("1 pass, 0 fail", 1, true) ~= nil, done)
Check("portal reel: each model said", Has(Log("portalTest"), "portal 22 of 22") ~= nil)

ns.db.aggroSamples = { { mob = 10, me = 10, yards = 12 } }
Run("aggrotest clear")
Advance(3)
done = Has(Log("aggroTest"), "DONE: ")
Check("aggro clear: pulls forgotten, DONE", done and done:find("1 pass, 0 fail, 1 skip", 1, true) ~= nil
	and ns.db.aggroSamples == nil, done)

-- (No page's preview is made at login: a page that still has one, made as opening it would, as pagestate.lua
-- does, 2026-12-26.)
for _, entry in ipairs(ns.lazySettingsPages or {}) do
	if entry.name == "Vitals Style" and not entry.made then pcall(entry.Make, "kitbatch7") end
end
local preview = (ns.STYLE_PREVIEWS or {})[1]
if preview then
	preview:Show()
	Run("pagestate")
	Advance(10)
	done = Has(Log("pageState"), "DONE: ")
	Check("pagestate: a preview up, snapshot DONE", done and done:find("1 pass, 0 fail", 1, true) ~= nil, done)
	Check("pagestate: preview logged", Has(Log("pageState"), "preview %[preview%]") ~= nil)
	preview:Hide()
else
	Check("pagestate: a Style preview on the stand-in", false)
end

-- followtest started in a fight (run q1ffb quit at once): it waits, then goes on by
-- itself; the tab ticked as a click ticks it (the stand-in's Click did nothing), the
-- game's display off and on as the game says so. (slide needs the game's camera.)
do
	local inFight, lockdown = true, InCombatLockdown
	InCombatLockdown = function() return inFight end
	local wasClick = wow.Methods.Click
	wow.Methods.Click = function(self, button)
		if self.settingKey then self:SetChecked(not self:GetChecked()) end
		local fn = self:GetScript("OnClick")
		if fn then fn(self, button or "LeftButton") end
	end
	local layouts = C_EditMode.GetLayouts
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	ns.noRealLayout = true
	local self, getCVar, setCVar = "1", GetCVar, SetCVar
	GetCVar = function(name) if name == "nameplateShowSelf" then return self end return getCVar(name) end
	SetCVar = function(name, value)
		if name ~= "nameplateShowSelf" then return setCVar(name, value) end
		self = tostring(value)
		wow.Fire("CVAR_UPDATE", name, self)
	end
	-- (Camera Modes off, as in the stand-in, a click on the greyed tab goes to its switch instead: 56fa8936)
	local modesWas = ns.db.cameraModes
	ns.db.cameraModes = true
	Run("followtest page off")
	Advance(5)
	Check("followtest in a fight: waits, nothing judged", Running() and Has(Log("followTest"), "verdict") == nil,
		Has(Log("followTest"), "verdict"))
	inFight = false
	Advance(40)
	done = Has(Log("followTest"), "DONE: ")
	Check("followtest page, off: DONE, all PASS", done and done:find(" 0 fail, 0 skip", 1, true) ~= nil
		and Has(Log("followTest"), "verdict PASS off: on, then off: every setting as it was") ~= nil
		and self == "1",
		Has(Log("followTest"), "verdict FAIL") or Has(Log("followTest"), "SKIP") or done)
	if Running() then Run("followtest") Advance(1) end
	ns.db.cameraModes = modesWas
	-- followtest's tab step: Follow HUD switched on and off; good, or the
	-- frames left where they were after either (both must fail).
	do
		local row, debugNow, camerasWas = ns.controlsPage.turnRow, ns.ShoulderFollowDebug, ns.db.cameraModes
		ns.db.cameraModes = true
		local usable = true -- (the stand-in always says enabled)
		rawset(row.check, "SetEnabled", function(_, on) usable = on and true or false end)
		rawset(row.check, "IsEnabled", function(self) self:Refresh() return usable end) -- (no page in sight to refresh it)
		rawset(row.why, "IsVisible", function(self) self:Refresh() return self:IsShown() end)
		for case, says in pairs({ good = false, ["never slides"] = "the frames slid over", ["never goes back"] = "the frames back" }) do
			local slid = 0
			ns.ShoulderFollowDebug = function()
				if ns.db.shoulderCamFrames then slid = case == "never slides" and 0 or -100
				elseif case ~= "never goes back" then slid = 0 end
				return {}, slid, 1, slid
			end
			Run("followtest tab")
			Advance(40)
			local log = Log("followTest")
			done = Has(log, "DONE: ")
			Check("followtest tab, " .. case .. (case == "good" and ": no fail" or ": it says so"), done ~= nil
				and Has(log, "Lua error") == nil and (not says and Has(log, "verdict FAIL") == nil
				or says and (Has(log, "verdict FAIL") or ""):find(says, 1, true) ~= nil),
				Has(log, "Lua error") or Has(log, "verdict FAIL") or done or log[#log])
			if Running() then Run("followtest") Advance(1) end
		end
		ns.ShoulderFollowDebug = debugNow
		rawset(row.check, "SetEnabled", nil)
		rawset(row.check, "IsEnabled", nil)
		rawset(row.why, "IsVisible", nil)
		ns.db.cameraModes = camerasWas
	end
	-- followtest's cast step, on the Modern stack's own numbers: the swing timer stopped at
	-- -100, the cast bar gone on to -200 (good), or held with it, or gliding there (both bad).
	local debugWas, slideWas, onUpdate = ns.ShoulderFollowDebug, ns.ShoulderFollowSlide, ns.SetOnUpdate
	local bar = CreateFrame("Frame")
	local barWas = rawget(_G, "PlayerCastingBarFrame")
	rawset(_G, "PlayerCastingBarFrame", bar)
	for _, case in ipairs({ { "good", -200, 0, true }, { "held with the swing timer", -100, 0, false }, { "gliding", -200, 6, false } }) do
		local up, middle, watch = false, 1433.5 + case[2], nil
		bar.IsVisible = function() return up end
		bar.GetRect = function() return middle - 104, 255, 208, 11 end
		ns.ShoulderFollowDebug = function() return {}, -100, 1, -200 end
		ns.ShoulderFollowSlide = function(name)
			if name == "PlayerCastingBarFrame" then return case[2], -200, name end
			return -100, -100, name
		end
		ns.SetOnUpdate = function(frame, fn) watch = fn return onUpdate(frame, fn) end
		Run("followtest cast")
		Advance(12)
		up = true
		for i = 1, 30 do
			middle = 1433.5 + case[2] + math.max(0, case[3] - i) * 10
			if watch then watch() end
		end
		wow.Fire("UNIT_SPELLCAST_START", "player")
		Advance(20)
		local log = Log("followTest")
		done = Has(log, "DONE: ")
		Check("followtest cast, " .. case[1] .. (case[4] and ": no fail" or ": it says so"), done ~= nil
			and Has(log, "Lua error") == nil and (Has(log, "verdict FAIL") == nil) == case[4],
			Has(log, "Lua error") or Has(log, "verdict FAIL") or done or log[#log])
		if Running() then Run("followtest") Advance(1) end
	end
	ns.ShoulderFollowDebug, ns.ShoulderFollowSlide, ns.SetOnUpdate = debugWas, slideWas, onUpdate
	rawset(_G, "PlayerCastingBarFrame", barWas)
	GetCVar, SetCVar = getCVar, setCVar
	InCombatLockdown, wow.Methods.Click, C_EditMode.GetLayouts = lockdown, wasClick, layouts
end

Run("reloadpaths 9")
Advance(4)
done = Has(Log("reloadPaths"), "DONE: ")
Check("reloadpaths 9: the last step, nothing to judge, DONE", done ~= nil and Has(Log("reloadPaths"),
	"no reload left to judge") ~= nil, done)

-- A pending reload from a step before, seen after a "login" (a new load).
CinematicDB.reloadPathsTest = { pending = { pos = 3, id = "button", load = "another load", clicked = true } }
Run("reloadpaths 9")
Advance(4)
done = Has(Log("reloadPaths"), "DONE: ")
Check("reloadpaths: a reload after the click judged PASS", done and done:find("1 pass, 0 fail", 1, true) ~= nil, done)

Run("whytest recent")
Advance(40)
done = Has(Log("whytestTest"), "DONE: ")
-- (Since 0ee14192 the kit picks a step by its key: "recent" runs that one
-- step alone ("1 of 8 step(s)"), where each other step used to start and log
-- "left out: not named".)
Check("whytest recent: the other steps left out, DONE", done ~= nil and Has(Log("whytestTest"),
	"1 of %d+ step%(s%)") ~= nil and Has(Log("whytestTest"), "^%S+ step 7 recent:") ~= nil
	and Has(Log("whytestTest"), "^%S+ step %d+ tabs:") == nil, done)
Check("whytest recent: its verdict", Has(Log("whytestTest"), "verdict %u+ recent:") ~= nil,
	Has(Log("whytestTest"), "verdict"))

-- (The Why window upgrades' step, 2026-12-16: it runs through on the stand-in and
-- logs every part it tries, however little of it the stand-in can draw.)
Run("whytest upgrades")
Advance(60)
done = Has(Log("whytestTest"), "DONE: ")
Check("whytest upgrades: ran to its DONE", done ~= nil, done)
Check("whytest upgrades: its top line and lists logged", Has(Log("whytestTest"), "top line: ") ~= nil
	and Has(Log("whytestTest"), " lists: ") ~= nil, Has(Log("whytestTest"), "top line"))
Check("whytest upgrades: no tick error", Has(Log("whytestTest"), "tick error") == nil, Has(Log("whytestTest"), "tick error"))
Check("whytest upgrades: its verdict", Has(Log("whytestTest"), "verdict %u+ upgrades:") ~= nil,
	Has(Log("whytestTest"), "verdict"))

local maxLevel, level = GetMaxPlayerLevel, UnitLevel
GetMaxPlayerLevel = function() return 60 end
UnitLevel = function() return 60 end
Run("xprelog")
Advance(5)
done = Has(Log("xpRelogTest"), "DONE: ")
Check("xprelog at the top level: every step skips, DONE", done and done:find("0 pass, 0 fail, 3 skip", 1, true) ~= nil,
	done)
GetMaxPlayerLevel, UnitLevel = maxLevel, level

-- npctitle's one plate step (2026-12-14): a titled NPC's plate on the stand-in; the
-- game leaves it hidden, or shows it again by itself (then a hidden frame is tried).
-- Either way it ends given back: shown, on the parent it had.
do
	local plates, describe, create, unitWas = C_NamePlate, ns.DescribePlateTitle, CreateFrame, {}
	for _, fn in ipairs({ "UnitGUID", "UnitPlayerControlled", "UnitReaction", "UnitName", "UnitIsUnit" }) do unitWas[fn] = _G[fn] end
	UnitGUID = function() return "Creature-0-1" end
	UnitPlayerControlled = function() return false end
	UnitReaction = function() return 5 end
	UnitName = function() return "Trainer Tom" end
	UnitIsUnit = function() return false end
	ns.DescribePlateTitle = function() return "title=<Trainer>" end
	for _, case in ipairs({ "held", "shown again" }) do
		local world = create("Frame")
		local plate = create("Frame", nil, world)
		plate.UnitFrame = create("Frame", nil, plate)
		plate.namePlateUnitToken = "nameplate1"
		local watchers = {}
		CreateFrame = function(...)
			local frame = create(...)
			watchers[#watchers + 1] = frame
			return frame
		end
		if case == "shown again" then rawset(plate, "Hide", function() end) end
		C_NamePlate = setmetatable({ GetNamePlates = function() return { plate } end,
			GetNamePlateForUnit = function() return plate end }, { __index = plates })
		local tick = { every = 0.1, next = now, fn = function()
			for _, frame in ipairs(watchers) do
				local fn = frame:GetScript("OnUpdate")
				if fn then fn(frame, 0.1) end
			end
		end }
		tickers[#tickers + 1] = tick
		if case == "shown again" then -- (the step's own frames are made once: the first case's)
			watchers = ns.onePlateTestWatchers
		else
			ns.onePlateTestWatchers = watchers
		end
		-- (From the place step: you're there from the start, so it must not ask and wait, q2ea4.)
		Run("npctitle place 12") -- (12: "one plate", after "mine" and "auctioneer" came in at 10 and 11)
		Advance(60)
		tick.cancelled = true
		local log = Log("npcTitle")
		done = Has(log, "DONE: ")
		Check("npctitle one plate, " .. case .. ": DONE, no fail, no skip", done and done:find(" 0 fail, 0 skip", 1, true) ~= nil,
			Has(log, "Lua error") or Has(log, "verdict FAIL") or Has(log, "SKIP") or done or log[#log])
		Check("npctitle one plate, " .. case .. ": already by a vendor, so not asked", Has(log, "already there: not asked") ~= nil
			and Has(log, "already true as it asked") == nil, Has(log, "already"))
		Check("npctitle one plate, " .. case .. ": the unit frame seen hidden", Has(log, "2 unit frame hidden: drawn in 0 of [1-9]") ~= nil,
			Has(log, "2 unit frame hidden: drawn"))
		Check("npctitle one plate, " .. case .. ": a hidden frame tried only when needed",
			(Has(log, "4 on a hidden frame: SetParent") ~= nil) == (case == "shown again"), Has(log, "3 held") or Has(log, "4 on a"))
		Check("npctitle one plate, " .. case .. ": given back, shown on its own parent", plate:IsShown() and plate.UnitFrame:IsShown()
			and plate:GetParent() == world)
		if Running() then Run("npctitle") Advance(1) end
		CreateFrame = create
	end
	ns.onePlateTestWatchers = nil
	C_NamePlate, ns.DescribePlateTitle = plates, describe
	for fn, was in pairs(unitWas) do _G[fn] = was end
end

-- Slash.lua: its old branches still in front of the kit? (A NOTE till they go.)
local intercepted = {}
for _, t in ipairs(TESTS) do
	local before = #Log(t.key)
	ns.HandleSlash("debug " .. t.cmd)
	Advance(1)
	if Running() then
		Run(t.cmd)
		Advance(1)
	elseif #Log(t.key) == before then
		intercepted[#intercepted + 1] = t.cmd
	end
end
if #intercepted > 0 then
	print("NOTE Slash.lua's old branches still catch: " .. table.concat(intercepted, ", "))
end

print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
