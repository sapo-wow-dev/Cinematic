-- /cine debug partyflicker 6 (hidden raid-style frames, a fight with your group)
-- run whole on the stand-in with pretend time, through the kit (offline, Lua
-- 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/partyhiddenkit.lua [forever|retail] [old] < /dev/null
-- The stand-in game sets party1's tile to 1 as its fight starts and ends. All
-- three checks PASS; with old (our hook, ns.HookGameTile, taken out) the two
-- on a hidden frame must FAIL: the step sees the bug when it's there.
local client = arg and arg[1] or "forever"
local T = { now = 1000, fight = false, timers = {} }
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local SECRET = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return T.now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function(unit) return unit == "party1" and T.fight end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	UnitOnTaxi = function() return false end
	UnitExists = function() return false end
	IsModifierKeyDown = function() return false end
	IsFalling = function() return false end
	C_Timer.After = function(delay, fn) T.timers[#T.timers + 1] = { at = T.now + (delay or 0), fn = fn } end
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
	IsInGroup = function() return false end
	IsInRaid = function() return false end
	debugstack = function() return "[C]: in function 'SetAlpha'\nBlizzard_UnitFrame/Shared/CompactUnitFrame.lua:1518" end
	GetNumGroupMembers = function() return 2 end
	GetMouseFoci = function() return {} end
	GetCursorPosition = function() return 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	local was = issecretvalue
	issecretvalue = function(v) return v == SECRET or (was and was(v)) or false end
	-- (Real method hooks on the tiles, from the load on: the stand-in's do nothing.)
	local plainHook = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		local name = type(target) == "table" and target.GetName and target:GetName()
		if type(name) == "string" and name:find("^CompactPartyFrameMember") and type(fn) == "function" then
			local old = target[method]
			rawset(target, method, function(...) old(...) fn(...) end)
			return
		end
		return plainHook(target, method, fn)
	end
end)
local function Up(fn, name)
	for i = 1, 80 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return end
		if n == name then return v end
	end
end
local idleTick = Up(ns.WakeTick, "idleTick")
local ticker = idleTick and Up(idleTick.Resume, "ticker")
assert(ticker, "Core's tick frame not found")
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
Minimap.GetZoom, Minimap.SetZoom = function() return 0 end, function() end
Minimap.GetZoomLevels = function() return 3 end
wow.Methods.SetAlpha = function(self, alpha) self._alpha = alpha end
wow.Methods.GetAlpha = function(self)
	if self._secret and (self._alpha or 1) ~= 0 then return SECRET end
	return self._alpha or 1
end

local holder = CreateFrame("Frame", "CompactPartyFrame", UIParent)
holder:Show()
local tile = CreateFrame("Button", "CompactPartyFrameMember2", holder)
tile.unit, tile.displayedUnit = "party1", "party1"
tile:Show()
local you = CreateFrame("Button", "CompactPartyFrameMember1", holder)
you.unit, you.displayedUnit = "player", "player"
you:Show()
for _, each in ipairs({ tile, you }) do
	rawset(each, "_secret", true)
	rawset(each, "IsVisible", function() return true end)
end
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.cineShow = db.cineShow or {}
db.cineShow.raidplayers = false
ns.IsCineModeOn = function() return true end
if ns.HealVisionHere then ns.HealVisionHere = function() return false end end
if arg and arg[2] == "old" then ns.HookGameTile = function() end end
ns.BumpSettings()
ns.BuildManagedList()
local entry
for _, each in ipairs(ns.managed) do if each.frame == tile then entry = each end end
assert(entry, "the tile isn't one of our faded frames")

-- The real tick, CineMode on (what decides it isn't asked here): its own
-- upvalue ShouldBeCinematic, found through its wrappers.
local done = {}
local function SetCine(fn, depth)
	if done[fn] or depth > 6 then return false end
	done[fn] = true
	local found = false
	for i = 1, 80 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		if n == "ShouldBeCinematic" then
			debug.setupvalue(fn, i, function() return true end)
			found = true
		elseif type(v) == "function" then
			found = SetCine(v, depth + 1) or found
		end
	end
	return found
end
if not ticker:GetScript("OnUpdate") then idleTick.Resume("look") end
assert(SetCine(ticker:GetScript("OnUpdate"), 0), "ShouldBeCinematic not found in the tick")
local function Frame(dt)
	T.now = T.now + dt
	if ns.plates and ns.plates.seen and ns.plates.seen.at == nil then ns.plates.seen.at = T.now end
	if not ticker:GetScript("OnUpdate") then idleTick.Resume("look") end
	local fn = ticker:GetScript("OnUpdate")
	if fn then
		local ok, err = pcall(fn, ticker, dt)
		if not ok then error(err) end
	end
end
local said = {}
Screenshot = function() end
ns.PadTestBoxHide = function() end
ns.PadTestBox = function(text)
	text = tostring(text)
	if said[text] then return end
	said[text] = true
	if text:find("Start a fight with your group", 1, true) then
		C_Timer.After(2, function() T.fight = true tile:SetAlpha(1) end)
	elseif text:find("Fight it to the end", 1, true) then
		C_Timer.After(2, function() T.fight = false tile:SetAlpha(1) end)
	end
end
Cinematic_ToggleCineMode = function() end
CinematicDB.partyFlickerTestLog = nil
ns.HandleSlash("debug partyflicker 6")
for _ = 1, 4000 do
	Frame(0.05)
	local due = {}
	for i = #T.timers, 1, -1 do
		if T.timers[i].at <= T.now then due[#due + 1] = table.remove(T.timers, i) end
	end
	table.sort(due, function(a, b) return a.at < b.at end)
	for _, timer in ipairs(due) do pcall(timer.fn) end
end
local log = CinematicDB.partyFlickerTestLog or {}
local pass, fail, skip = 0, 0, 0
for _, line in ipairs(log) do
	if line:find("verdict PASS", 1, true) then pass = pass + 1 end
	if line:find("verdict FAIL", 1, true) then fail = fail + 1 end
	if line:find("SKIP", 1, true) then skip = skip + 1 end
	print("   | " .. line)
end
local want = arg and arg[2] == "old" and { 1, 2 } or { 3, 0 }
local ok = pass == want[1] and fail == want[2] and skip == 0 and db.frameForce.raidplayers == nil
print(("%s: %d pass, %d fail, %d skip, the Players row back: %s"):format(ok and "ALL PASS" or "FAIL", pass, fail, skip,
	tostring(db.frameForce.raidplayers == nil)))
if not ok then os.exit(1) end
-- luacheck: pop
