-- /cine debug servicekinds (Dev/ServiceKindsTest.lua) on the stand-in with pretend
-- time, before it goes in game (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/servicekindskit.lua [forever|retail] < /dev/null
-- The run must reach DONE with no FAIL, find the dropdown on both pages, and leave
-- the kinds' settings as they were. KIT_LOG=1 prints the test's whole log.
-- luacheck: push ignore 111 112 113 121 122 143 212 431
local F = dofile("Tools/style-lab/frames.lua")
local client = arg and arg[1] or "forever"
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


local function Log() return CinematicDB.serviceKindsTestLog end
local before = {}
for _, key in ipairs({ "nameServiceVendor", "nameServiceTrainer", "nameServiceClassOnly", "plateServiceVendor", "plateServiceTrainer", "plateServiceClassOnly" }) do before[key] = ns.db[key] end
ns.TestKitRun("servicekinds full")
Advance(120)
local log = Log()
if os.getenv("KIT_LOG") then for _, line in ipairs(log or {}) do print("   | " .. line) end end
local done = All(log, "DONE: ")[1]
Check("it finished", done ~= nil and not ns.TestKit.Running(), done or (log and log[#log]))
local failed = All(log, "verdict FAIL")
Check("no FAIL", #failed == 0, failed[1])
Check("ticks logged for both copies", #All(log, "ticks: All / None") >= 2)
Check("Trainers ticked through the dropdown, both copies", #All(log, "ticking Trainers saves") >= 2)
for key, value in pairs(before) do
	Check("put back: " .. key, ns.db[key] == value, tostring(ns.db[key]))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
