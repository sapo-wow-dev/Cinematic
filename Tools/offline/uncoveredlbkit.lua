-- /cine debug uncoveredcheck lbprompt (Dev/UncoveredTest.lua) run whole on the
-- stand-in, Forever, through the kit with pretend time and Cinematic's real tick:
--   python -I Tools/offline/run.py Tools/offline/uncoveredlbkit.lua [bg|solo|stuck] < /dev/null
-- In a party with raid-style frames and the gamepad UI on, the game shows the LB
-- prompt under the party box (RaidTargetDPAD.lua, UpdateVisibility): with the
-- Players row hidden (its In a group tick, on to start with, too) it must read effective alpha 0, faded by its row, and not
-- be listed; with Players on Always it's back up. Every verdict PASSes. solo: the
-- step SKIPs. bg: a battleground raid, Players' Battlegrounds tick on to start with: the same. stuck: a game where the prompt keeps its alpha (as if nothing
-- faded it): the Players hidden verdict FAILs. The settings are put back after.
-- luacheck: push ignore 111 112 113 121 122 142 143 212 431
local mode = arg and arg[1] or "good"
local T = { now = 1000, timers = {} }
local party, legend
local GAME = { UIParent = true, CompactPartyFrame = true, CompactRaidFrameContainer = true, RaidTargetingFreeSelection = true }
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
	GetTime = function() return T.now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	UnitOnTaxi = function() return false end
	UnitExists = function() return false end
	IsModifierKeyDown = function() return false end
	IsFalling = function() return false end
	IsMouselooking = function() return false end
	IsMouseButtonDown = function() return false end
	GetBindingKey = function() return nil end
	MouseIsOver = function() return false end
	C_AddOns.GetNumAddOns = function() return 0 end
	GetNumAddOns = C_AddOns.GetNumAddOns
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
	IsInGroup = function() return mode ~= "solo" end
	IsInRaid = function() return mode == "bg" end
	IsInInstance = function() if mode == "bg" then return true, "pvp" end return false, "none" end
	GetNumGroupMembers = function() return mode ~= "solo" and 2 or 0 end
	GetMouseFoci = function() return {} end
	GetCursorPosition = function() return 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	EditModeManagerFrame = { UseRaidStylePartyFrames = function() return true end }
	InputUtil = { IsGamepadUIEnabled = function() return true end }
	-- The game's raid-style party box and the LB prompt it hangs on it, no name.
	-- (In a raid the game hangs it on the raid frames' box instead: RaidTargetDPAD.lua.)
	party = CreateFrame("Frame", mode == "bg" and "CompactRaidFrameContainer" or "CompactPartyFrame", UIParent)
	party:SetSize(100, 200)
	party:SetPoint("LEFT")
	legend = CreateFrame("Frame", nil, party)
	legend:SetSize(80, 20)
	legend:SetPoint("TOP", party, "BOTTOM")
	local holder = CreateFrame("Frame", "RaidTargetingFreeSelection", UIParent)
	holder.raidTargetingFooter = { inputLegend = legend }
	-- (Its art is in a child, as the game's promptContainerFrame.)
	legend.promptContainerFrame = CreateFrame("Frame", nil, legend)
end)
local M = wow.Methods
function M:SetIgnoreParentAlpha(on) self._ignore = on and true or false end
function M:IsIgnoringParentAlpha() return self._ignore or false end
function M:GetParentKey() return nil end
function M:IsMouseOver() return false end
function M:GetRect() return 10, 20, 100, 30 end
function M:SetAtlas(atlas) self._atlas = atlas end
function M:GetAtlas() return self._atlas end
function M:SetFrameStrata(strata) self._strata = strata end
function M:GetFrameStrata() return self._strata or "MEDIUM" end
function M:SetAlpha(alpha) self._alpha = alpha end
function M:GetAlpha() return self._alpha or 1 end
function M:GetEffectiveAlpha()
	local alpha, step = 1, self
	while step do
		alpha = alpha * (step._alpha or 1)
		if step._ignore then break end
		step = step:GetParent()
	end
	return alpha
end
issecurevariable = function(a, b)
	if b ~= nil or GAME[a] then return true end
	return false, "SomeAddon"
end
UIPanelWindows, UISpecialFrames = {}, {}
legend.promptContainerFrame:CreateTexture():SetAtlas("gamepad-legend-slot")
if mode == "stuck" then
	-- (A game whose prompt ignores what's set on it.)
	legend.SetAlpha = function() end
end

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
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom, Minimap.SetZoom = function() return 0 end, function() end
Minimap.GetZoomLevels = function() return 3 end
ns.IsGamePadOn = function() return true end
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.cineShow = db.cineShow or {}
db.cineShow.raidplayers = true -- (the player's own: put back after)
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
if ns.HealVisionHere then ns.HealVisionHere = function() return false end end
ns.BumpSettings()
ns.BuildManagedList()

-- The real tick, CineMode as the toggle has it: its own upvalue ShouldBeCinematic.
local done = {}
local function SetCine(fn, depth)
	if done[fn] or depth > 6 then return false end
	done[fn] = true
	local found = false
	for i = 1, 80 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		if n == "ShouldBeCinematic" then
			debug.setupvalue(fn, i, function() return cine end)
			found = true
		elseif type(v) == "function" then
			found = SetCine(v, depth + 1) or found
		end
	end
	return found
end
if not ticker:GetScript("OnUpdate") then idleTick.Resume("look") end
assert(SetCine(ticker:GetScript("OnUpdate"), 0), "ShouldBeCinematic not found in the tick")
local firstNew
local function Frame(dt)
	T.now = T.now + dt
	if not ticker:GetScript("OnUpdate") then idleTick.Resume("look") end
	local fn = ticker:GetScript("OnUpdate")
	if fn then
		local ok, err = pcall(fn, ticker, dt)
		if not ok then error(err) end
	end
	-- (And frames made once the step started: the finder's slice driver.)
	for i = firstNew or math.huge, #wow.frames do
		local frame = wow.frames[i]
		local each = frame._scripts and frame._scripts.OnUpdate
		if each then each(frame, dt) end
	end
end
Screenshot = function() end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
CinematicDB.uncoveredTestLog = nil
firstNew = #wow.frames + 1
ns.HandleSlash("debug uncoveredcheck lbprompt")
for _ = 1, 3000 do
	Frame(0.05)
	local due = {}
	for i = #T.timers, 1, -1 do
		if T.timers[i].at <= T.now then due[#due + 1] = table.remove(T.timers, i) end
	end
	table.sort(due, function(a, b) return a.at < b.at end)
	for _, timer in ipairs(due) do pcall(timer.fn) end
end
local log = CinematicDB.uncoveredTestLog or {}
local pass, fail, skip = 0, 0, 0
for _, line in ipairs(log) do
	if line:find("verdict PASS", 1, true) then pass = pass + 1 end
	if line:find("verdict FAIL", 1, true) then fail = fail + 1 end
	if line:find("verdict SKIP", 1, true) then skip = skip + 1 end
	print("   | " .. line)
end
local back = db.cineShow.raidplayers == true and db.cineShow.grouptargeting == nil
	and (db.groupShow == nil or db.groupShow.raidplayers == nil) and (db.bgShow == nil or db.bgShow.raidplayers == nil)
	and (db.instanceShow == nil or db.instanceShow.raidplayers == nil)
local want = ({ good = { 5, 0, 0 }, bg = { 5, 0, 0 }, solo = { 0, 0, 1 }, stuck = { 4, 1, 0 } })[mode]
local ok = pass == want[1] and fail == want[2] and skip == want[3] and back
print(("%s (%s): %d pass, %d fail, %d skip (want %d/%d/%d), the settings back: %s"):format(ok and "ALL PASS" or "FAIL",
	mode, pass, fail, skip, want[1], want[2], want[3], tostring(back)))
if not ok then os.exit(1) end
-- luacheck: pop
