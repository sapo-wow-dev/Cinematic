-- /cine debug checkupfixes (Dev/CheckupFixesTest.lua) and its four smoke
-- checks for /cine prerelease, on the stand-in with pretend time, before they
-- go in game (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/checkupfixeskit.lua [forever|retail] [old] < /dev/null
-- The run must reach DONE with no FAIL and leave every setting, profile and
-- the character's as it was: also stopped halfway in each step, cut off in
-- each step by a "/reload" (the undo put back at the next login), and with an
-- error thrown in the middle.
-- old: run from a tree with the code before the fixes (git archive) and the
-- test's files copied over it: every fix must FAIL its step and its smoke
-- check, nothing may hang, and everything must still come back.
-- KIT_LOG=1 prints the test's whole log.
-- CINE_SAVED=<a CinematicDev.lua>: with those saved settings, not a fresh install.
-- luacheck: push ignore 111 112 113 121 122 143 212 431
local F = dofile("Tools/style-lab/frames.lua")
local client = arg and arg[1] or "forever"
local old = arg and arg[2] == "old"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function All(log, pattern)
	local out = {}
	for _, line in ipairs(log or {}) do if line:find(pattern, 1, true) then out[#out + 1] = line end end
	return out
end

local saved = os.getenv("CINE_SAVED")
local now, timers = 100, {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.SetUISize(2133, 1200)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	w.Methods.Click = function(self)
		local click = self:GetScript("OnClick")
		if click then click(self, "LeftButton") end
	end
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + (delay or 0), fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local ticker = {}
		function ticker:Cancel() self.off = true end
		function ticker:IsCancelled() return self.off == true end
		local function Tick()
			if ticker.off then return end
			fn(ticker)
			C_Timer.After(every, Tick)
		end
		C_Timer.After(every, Tick)
		return ticker
	end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	if saved then dofile(saved) end
end)
C_EditMode = C_EditMode or {}
-- (Set either way: the stand-in game's own stub gives a table for activeLayout, the game a number.)
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
Screenshot = function() end
-- (The game's settings: the kit's two for its shots, as run 1 in game had them.)
local game = { screenshotFormat = "jpeg", screenshotQuality = "3" }
local getCVar, setCVar = C_CVar.GetCVar, C_CVar.SetCVar
C_CVar.GetCVar = function(name) return game[name] or getCVar(name) end
C_CVar.SetCVar = function(name, value, ...)
	if game[name] then game[name] = tostring(value) return true end
	return setCVar(name, value, ...)
end
GetCVar, SetCVar = C_CVar.GetCVar, C_CVar.SetCVar
C_Console = C_Console or {}
C_Console.GetAllCommands = function()
	local list = {}
	for name in pairs(game) do list[#list + 1] = { command = name, commandType = Enum.ConsoleCommandType and Enum.ConsoleCommandType.Cvar or 0 } end
	return list
end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
ns.PlayCardCueSound = function() end
local errors = {}
-- (The frames' own pass needs real frames: a Player frame whose level goes to
-- its Always tick, as the addon answers it, over 0.5 s.)
local player = { name = "PlayerFrame", alpha = 1, frame = CreateFrame("Frame", nil, UIParent) }
local function PlayerFades()
	local there
	for _, entry in ipairs(ns.managed) do there = there or entry == player end
	if not there then table.insert(ns.managed, player) end
	local want = ns.IsCineShowOn("player") and 1 or 0
	player.alpha = math.max(math.min(want, player.alpha + 0.1), player.alpha - 0.1)
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do
			local ok, err = pcall(timer.fn)
			if not ok then errors[#errors + 1] = tostring(err) end
		end
		PlayerFades()
		local line = ns.SleepBagState and ns.SleepBagState().frame
		local update = line and line:IsShown() and line:GetScript("OnUpdate")
		if update then update(line, 0.05) end
	end
end
-- (No settings window here: an opened page's canvas and all over it shown.)
ns.noRealLayout = true
local open = ns.OpenOptions
ns.OpenOptions = function(page, ...)
	open(page, ...)
	ns.MakeLazyPages("offline", { { canvas = ns.PageCanvas(page) } })
	local frame = ns.PageCanvas(page) and ns.PageCanvas(page).content
	while frame do
		frame:Show()
		frame = frame:GetParent()
	end
end
if not saved then
	ns.SetProfile("Cinema")
	ns.NewProfile("Yours")
	ns.db.cineShow.player = true
end
Advance(5)
-- (A login gone through already: its once-only marks made, as in any settings in use.)
ns.TestKit.ResetLogin()
wow.Fire("PLAYER_ENTERING_WORLD", false, true)
Advance(5)
ns.SaveProfile()

local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end
-- What differs between two copies, by path; logs, the test's own and what's
-- noted as you play left out.
local function Diff(a, b, path, out)
	for k, v in pairs(a) do
		local at = path .. tostring(k)
		if type(v) == "table" and type(b[k]) == "table" then Diff(v, b[k], at .. ".", out)
		elseif v ~= b[k] then out[#out + 1] = at end
	end
	for k in pairs(b) do if a[k] == nil then out[#out + 1] = path .. tostring(k) .. " (new)" end end
	return out
end
local OWN = { ["log"] = true, cvarTraceDone = true, testQueueDone = true, savedCVars = true, cvarsBefore = true, cvarsOurs = true, cvarsOursChars = true }
local function Settings()
	local out = {}
	for k, v in pairs(CinematicDB) do
		if not OWN[k] and not tostring(k):find("^checkupFixesTest")
			and not tostring(k):find("^kitShot") and not tostring(k):find("Log$") and not tostring(k):find("Trace$") then out[k] = Copy(v) end
	end
	out["(char)"] = Copy(ns.chardb)
	if out["(char)"] then out["(char)"].cardSeen = nil end -- (the zone's card, at the "login")
	return out
end
-- (The favorites list is made empty by its first read, by itself: read first, as Dev/CheckupFixesTest.lua's snapshot does.)
if ns.Favorites then ns.Favorites() end
local before = Settings()
local function AsBefore(what)
	local diff = Diff(before, Settings(), "", {})
	Check(what .. ": the game's screenshot settings as before", game.screenshotFormat == "jpeg" and game.screenshotQuality == "3",
		game.screenshotFormat .. " " .. game.screenshotQuality)
	Check(what .. ": every setting, profile and the character's as before", #diff == 0,
		#diff > 0 and (#diff .. ": " .. table.concat(diff, ", ", 1, math.min(#diff, 12))) or nil)
end
local follow, layouts = ns.FollowKey, ns.SwitchProfileLayout
local function Log() return CinematicDB.checkupFixesTestLog end

-- The whole run.
ns.TestKitRun("checkupfixes full")
Advance(180)
local log = Log()
if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("   | " .. line) end end
local done = All(log, "DONE: ")[1]
Check("it finished", done ~= nil and not ns.TestKit.Running(), done or (log and log[#log]))
local STEPS = { "follow", "reset", "kept", "bag" }
if old then
	for _, step in ipairs(STEPS) do
		local failed = All(log, "verdict FAIL " .. step)
		if step == "bag" and client == "retail" then Check("bag: skipped on retail", #All(log, "verdict SKIP bag") == 1)
		else Check("the old code FAILs " .. step, #failed > 0, failed[1]) end
	end
	for _, lost in ipairs({ "your own trigger: [^;\n]+ lost", "a copy of a row: [^;\n]+ lost", "Threat percent's rule stayed" }) do
		Check("the old code: " .. lost, table.concat(log or {}, "\n"):find(lost) ~= nil)
	end
else
	local failed = All(log, "verdict FAIL")
	Check("no FAIL", #failed == 0, failed[1])
	Check("nothing skipped but the bag on retail", #All(log, "verdict SKIP") == (client == "retail" and 1 or 0),
		table.concat(All(log, "verdict SKIP"), "; "))
	Check("the Player frame's level: shown ticked, faded unticked, six choices", #All(log, " ticked: the Player frame as before it followed: 1.00 (1.00)") == 4
		and #All(log, " unticked: the Player frame as before it followed: 0.00 (0.00)") == 4) -- (three each, and the verdicts line)
	for _, step in ipairs(STEPS) do
		if not (step == "bag" and client == "retail") then
			Check(step .. " passes", #All(log, "verdict PASS " .. step) > 0, #All(log, "verdict PASS " .. step) .. " verdicts")
		end
	end
end
-- (Errors of the stand-in's own gaps, in other files' timers, aren't the test's.)
local ours
for _, err in ipairs(errors) do if err:find("CheckupFixes", 1, true) then ours = err end end
Check("no Lua error of the test's", #All(log, "Lua error") == 0 and not ours, All(log, "Lua error")[1] or ours)
Check("the undo is gone", CinematicDB.checkupFixesTestUndo == nil)
Check("the addon's own functions are back", ns.FollowKey == follow and ns.SwitchProfileLayout == layouts)
AsBefore("after the run")

-- Cut short in every step: stopped, an error, a /reload. How far in: just
-- after the step's line, and 2.2 s on.
local function Until(key)
	for _ = 1, 2400 do
		Advance(0.05)
		for _, line in ipairs(Log() or {}) do
			if line:find(" step %d+ " .. key .. ":") then return true end
		end
	end
end
for _, step in ipairs({ "follow", "reset", "kept", "bag", "back" }) do
	for _, how in ipairs({ "stopped", "error", "reload" }) do
		local label = how .. " in " .. step
		errors = {}
		ns.TestKitRun("checkupfixes full")
		if not Until(step) then
			Check(label .. ": the step came", false)
		else
			Advance(step == "back" and 0.5 or 1.2)
			if how == "stopped" then
				if ns.TestKit.Running() then ns.TestKitRun("checkupfixes full") end
			elseif how == "error" then
				local run = ns.TestKit.Running()
				if run then run.Sleep = function() error("offline: on purpose") end end
				Advance(30)
			else
				-- (The /reload: the run and its timers gone with no put back, the live
				-- profile saved as at any logout; then the next login.)
				local run = ns.TestKit.Running()
				if run then run.stopped = true end
				timers = {}
				ns.FollowKey, ns.SwitchProfileLayout = follow, layouts
				ns.SaveProfile()
				ns.TestKit.ResetLogin()
				wow.Fire("PLAYER_ENTERING_WORLD", false, true)
			end
			Advance(6)
			Check(label .. ": the undo is gone, the guard down", CinematicDB.checkupFixesTestUndo == nil
				and ns.FollowKey == follow and ns.SwitchProfileLayout == layouts)
			AsBefore(label)
		end
	end
end

-- The smoke checks: each alone, synchronous, everything back.
local smokes = 0
for _, smoke in ipairs(ns.PrereleaseSmoke or {}) do
	if smoke.name:find("stands in for it ends", 1, true) or smoke.name:find("triggers and copies kept", 1, true)
		or smoke.name:find("its switches turned off", 1, true) or smoke.name:find("Sleeping bag's Reset all", 1, true) then
	smokes = smokes + 1
	local status, detail = smoke.fn()
	local want = old and "fail" or "pass"
	if client == "retail" and smoke.name:find("Sleeping bag") then want = "skip" end
	Check(("smoke \"%s\": %s"):format(smoke.name, want), status == want, tostring(status) .. ": " .. tostring(detail))
	Advance(1)
	Check("  ...the guard down", ns.FollowKey == follow and ns.SwitchProfileLayout == layouts)
	AsBefore("  ...smoke")
	end
end
Check("four smoke checks", smokes == 4, smokes)
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
