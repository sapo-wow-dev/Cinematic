-- How long a raid-style party or raid tile CineMode hides shows after the
-- game sets its alpha back up (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/raidtileputback.lua [forever|retail] < /dev/null
-- A player's report (2026-12-12, v2.1.55): a group member's frame shows for
-- about 0.3 s while you're out of a fight, mostly when they're in one. The
-- game's CompactUnitFrame_UpdateCenterStatusIcon ends with
-- frame:SetAlpha(1, or 0.5 out of range), and UNIT_FLAGS calls it: a member
-- starting or ending a fight. Core.lua's real tick runs at 0.05 s a frame;
-- the game writes the alpha at one moment, then the time till it's 0 again.
-- alpha: read back plain, or secret (forever.frame.getalpha-raid-secret).
-- timer: the frames pass's timer now (framesPass.SAFE, 5 s) or the old one.
-- wake: nothing of yours happens after, or your own power ticks 0.3 s later.
local client = arg and arg[1] or "forever"
local T = { now = 1000 }
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local SECRET = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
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
	IsInGroup = function() return false end
	IsInRaid = function() return false end
	GetMouseFoci = function() return {} end
	GetCursorPosition = function() return 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	local was = issecretvalue
	issecretvalue = function(v) return v == SECRET or (was and was(v)) or false end
	-- (Real method hooks on the tiles: the stand-in's does nothing.)
	local plainHook = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		local name = type(target) == "table" and target.GetName and target:GetName()
		if type(name) == "string" and name:find("^CompactPartyFrameMember") then
			local old = target[method]
			rawset(target, method, function(...)
				old(...)
				fn(...)
			end)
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
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.cineShow = db.cineShow or {}
db.cineShow.raidplayers = false
ns.IsCineModeOn = function() return true end
if ns.HealVisionHere then ns.HealVisionHere = function() return false end end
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
local function GameWrites()
	tile:SetAlpha(1)
end

for _ = 1, 100 do Frame(0.05) end
print("client " .. client .. ", CineMode seen by the tick: " .. tostring(ns.lastCinematic))
for _, secret in ipairs({ false, true }) do
	for _, timer in ipairs({ "now", "old" }) do
		for _, wake in ipairs({ "nothing", "yourpower" }) do
			tile._secret = secret
			ns.perfOld = timer == "old" and { passTimer = true } or nil
			local worst, best = 0, 99
			for try = 1, 12 do
				for _ = 1, 140 + try * 7 do Frame(0.05) end
				local atRest = tile._alpha
				assert(atRest == 0, "not hidden at rest: " .. tostring(atRest))
				GameWrites()
				local at, shown = T.now, nil
				for i = 1, 200 do
					if tile._alpha == 0 then shown = T.now - at break end
					if wake == "yourpower" and i == 6 then ns.framesWake = "UNIT_POWER_UPDATE" end
					Frame(0.05)
				end
				shown = shown or 10
				worst, best = math.max(worst, shown), math.min(best, shown)
			end
			print(("alpha %s, timer %s, after it %s: shown %.2f to %.2f s"):format(secret and "secret" or "plain",
				timer, wake, best, worst))
		end
	end
end
-- luacheck: pop
