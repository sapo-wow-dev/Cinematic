-- /cine debug eighttypes (Dev/DamageTypesTest.lua) run through offline: every step to DONE, no fail, settings back.
-- (Its fight: a made-up one whose total errors when it's read, as the game's hidden ones do.)
--   python -I Tools/offline/run.py Tools/offline/damagetypeskit.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails, now = 0, 100
local function Check(ok, text)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { Cancel = function(self) self.cancelled = true end }
	local function Tick()
		if t.cancelled then return end
		fn(t)
		C_Timer.After(every, Tick)
	end
	C_Timer.After(every, Tick)
	return t
end
Screenshot = function() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
ns.PadTestBox, ns.PadTestBoxHide, ns.noRealLayout = function() end, function() end, true
local fighting = false
InCombatLockdown = function() return fighting end
UnitAffectingCombat = function() return fighting end
debugprofilestop = function() return os.clock() * 1000 end
local function No() error("a secret value was read", 2) end
local HIDDEN = setmetatable({}, { __add = No, __sub = No, __mul = No, __div = No, __lt = No, __le = No, __concat = No, __len = No })
local meterRows = { { name = "You", totalAmount = HIDDEN, classFilename = "MAGE", isLocalPlayer = true } }
-- A frame's update loop made in DamageVision.lua or DamagePage.lua.
local known = {}
local function Ours(f, depth, seen)
	if type(f) ~= "function" or depth > 6 or seen[f] then return false end
	if depth == 0 and known[f] ~= nil then return known[f] end
	seen[f] = true
	local found = debug.getinfo(f, "S").source:find("Visions[/\\]Damage") ~= nil
	for i = 1, 60 do
		if found then break end
		local name, value = debug.getupvalue(f, i)
		if not name then break end
		found = Ours(value, depth + 1, seen)
	end
	if depth == 0 then known[f] = found end
	return found
end
local function Step(seconds)
	local till = now + seconds
	while now < till do
		now = now + 0.1
		if ns.SyncFeatureLoops then ns.SyncFeatureLoops() end
		local due = timers
		timers = {}
		for _, t in ipairs(due) do
			if t.at <= now then
				local ok, err = pcall(t.fn)
				if not ok then print("timer: " .. tostring(err)) end
			else
				timers[#timers + 1] = t
			end
		end
		for _, frame in ipairs(wow.frames) do
			local update = frame._scripts and frame._scripts.OnUpdate
			if update and frame._shown ~= false and Ours(update, 0, {}) then pcall(update, frame, 0.1) end
		end
	end
end
if ns.MakeLazyPages then ns.MakeLazyPages("damagetypeskit") end
local function Session() return { combatSources = fighting and meterRows or {} } end
C_DamageMeter = { GetCombatSessionFromType = Session, GetCombatSessionFromID = Session, IsDamageMeterAvailable = function() return true end }
if rawget(Enum, "DamageMeterSessionType") == nil then
	local all = Enum
	Enum = setmetatable({ DamageMeterSessionType = { Overall = 0, Current = 1, Expired = 2 },
		DamageMeterType = { DamageDone = 0, Dps = 1, HealingDone = 2, Hps = 3 } }, { __index = function(_, key) return all[key] end })
end
-- (Nor does it name its frames for _G.)
for _, frame in ipairs(wow.frames) do
	if frame.GetName and frame:GetName() == "CinematicDamageVision" then rawset(_G, "CinematicDamageVision", frame) end
end
-- (The stand-in's buttons don't click.)
for _, tile in ipairs(ns.cardPages["Damage Vision"].tiles) do
	tile.Click = function(self) self:GetScript("OnClick")(self, "LeftButton") end
end
-- (The game hides the page's frames with its window; the stand-in's IsVisible is the frame's own.)
local close = ns.TestKit.CloseSettings
ns.TestKit.CloseSettings = function(...)
	ns.cardPages["Damage Vision"].Loop.IsVisible = function() return false end
	return close(...)
end
local before = {}
for _, key in ipairs({ "damageVision", "damageVisionStyle", "damageVisionFrame", "damageVisionAlways", "damageVisionSpot", "visionsAll" }) do before[key] = ns.db[key] end
ns.db.damageVisionStyle, ns.db.damageVisionFrame = "ladder", "steel"
before.damageVisionStyle, before.damageVisionFrame = "ladder", "steel"
ns.HandleSlash("debug eighttypes")
for _ = 1, 40 do
	Step(5)
	local log = CinematicDB.eightTypesTestLog or {}
	for _, line in ipairs(log) do
		if not fighting and line:find("need fight: not yet", 1, true) then
			fighting = true
			wow.Fire("PLAYER_REGEN_DISABLED")
		end
	end
end
local log, done = CinematicDB.eightTypesTestLog or {}, nil
for _, line in ipairs(log) do
	if line:find("DONE: ") then done = line end
	if line:find("verdict FAIL") or line:find("rror") then print(line) end
end
Check(done ~= nil, "the test runs to its end: " .. tostring(done or log[#log]))
Check(done and done:find(" 0 fail", 1, true) ~= nil, "no fail")
for key, value in pairs(before) do Check(ns.db[key] == value, "put back " .. key) end
if fails > 0 then os.exit(1) end
-- luacheck: pop
