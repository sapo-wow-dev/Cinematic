-- The game's soft target settings, wanted by two at once: the Shoulder Cam's turn to your target (it raises them for
-- its glide back) and Mouse Look's aim help (Clicks on Gamepad). The audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-27-soft-target-two-holds.md:
--   python -I Tools/offline/run.py Tools/offline/softholdmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/softholdmatrix.lua forever --base <ref>
-- Which takes hold first, which lets go first, how the last one goes (let go, or a logout), a fight as the first lets
-- go, and what yours are. Each cell: SoftTargetEnemy / Arc / Range at the end. The rule: always yours.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local cvars, fight, enemy, looking = {}, false, false, false
local ENEMY, ARC, RANGE = "SoftTargetEnemy", "SoftTargetEnemyArc", "SoftTargetEnemyRange"
local now = 1000
-- (Every OnUpdate the two files run, stepped together: the Shoulder Cam's driver is made as it loads.)
local running, named, timers = {}, {}, {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(_, ns)
	GetTime = function() return now end
	C_Timer.NewTicker = function(every, fn)
		if not debug.getinfo(fn, "S").source:find("Camera[/\\]") then return { Cancel = function() end } end
		local t = { every = every, at = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		timers[#timers + 1] = t
		return t
	end
	ns = ns or _G.softholdNs
	setmetatable(ns, { __newindex = function(t, k, v)
		if k == "Profiled" then
			rawset(t, k, function(name, fn, ...)
				local wrapped = v(name, fn, ...)
				named[wrapped] = name
				return wrapped
			end)
		elseif k == "SetOnUpdate" then
			rawset(t, k, function(frame, fn, ...)
				local from = fn and debug.getinfo(fn, "S").source or ""
				if fn == nil then
					running[frame] = nil
				elseif (named[fn] or ""):find("^Shoulder Cam") or from:find("MouseLook", 1, true) then
					running[frame] = fn
				end
				return v(frame, fn, ...)
			end)
		else
			rawset(t, k, v)
		end
	end })
	local Get = GetCVar
	GetCVar = function(name) return cvars[name] or Get(name) end
	SetCVar = function(name, value)
		assert(not (fight and name:find("^SoftTarget")), "a soft target setting written in a fight")
		cvars[name] = tostring(value)
	end
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	InCombatLockdown = function() return fight end
	IsMouselooking = function() return looking end
	MouselookStart = function() looking = true end
	MouselookStop = function() looking = false end
	SetMouselookOverrideBinding = function() end
	IsMouseButtonDown = function() return false end
	StaticPopup_IsAnyDialogShown = function() return false end
	SpellIsTargeting = function() return false end
	GetCursorInfo = function() return nil end
	IsAnyBagOpen = function() return false end
	GetUIPanel = function() return nil end
	UnitOnTaxi = function() return false end
	Menu = { GetManager = function() return { IsAnyMenuOpen = function() return false end } end }
	DropDownList1 = { IsShown = function() return false end }
end)
ns.Print = function() end
ns.IsChatActive = function() return false end
ns.GamepadUIOn = function() return false end
local Exists, Attack, Dead = UnitExists, UnitCanAttack, UnitIsDeadOrGhost
UnitExists = function(unit) if unit == "target" then return enemy end return Exists(unit) end
UnitCanAttack = function(a, b) if b == "target" then return enemy end return Attack(a, b) end
UnitIsDeadOrGhost = function(unit) if unit == "target" then return false end return Dead(unit) end
local db = ns.db
db.profileChosen, db.offUntilPicked, db.cameraModes, db.shoulderCam, db.shoulderCamNoticed = true, nil, true, true, true
ns.lastCinematic = true
db[ns.MOUSE_LOOK_TAB_KEY], db[ns.TURNING_TAB_KEY], db.outsideCineCameras = true, true, true
ns.RowOnNow = function() return true end
db.mouseLookClicks, db.mouseLookAim = "pad", true
db.shoulderCamTargetTurn, db.shoulderCamTargetTurnAlways, db.shoulderCamSoftGlide = true, true, true
local function Run(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.05
		local due = {}
		for _, t in ipairs(timers) do
			if not t.cancelled and now >= t.at then
				t.at = now + t.every
				t:fn()
			end
		end
		for frame, fn in pairs(running) do if frame:IsShown() then due[#due + 1] = { frame, fn } end end
		for _, d in ipairs(due) do d[2](d[1], 0.05) end
	end
end
local function Target(on)
	enemy = on
	wow.Fire("PLAYER_TARGET_CHANGED")
	Run(3) -- (the turn's way in, or all the way back)
end
local function Look(on)
	ns.MouseLookSet(on, true)
	Run(0.3)
end
local function Set(what, on) if what == "target" then Target(on) else Look(on) end end
local OWN = { usual = { "1", "1", "20" }, narrow = { "0", "0", "20" }, wide = { "1", "2", "45" }, on = { "3", "2", "45" } }
ns.ApplyShoulderCam()

dofile("Tools/offline/matrix.lua").Run({
	name = "soft-target-holds",
	fixed = { client = client },
	dims = {
		{ "first", { "target", "look" } },
		{ "letgo", { "target", "look" } },
		{ "last", { "off", "logout" } },
		{ "fight", { "no", "yes" } },
		{ "own", { "usual", "narrow", "wide", "on" } },
	},
	cell = function(c)
		local own = OWN[c.own]
		fight = false
		Look(false)
		Target(false)
		cvars[ENEMY], cvars[ARC], cvars[RANGE] = own[1], own[2], own[3]
		db.shoulderCamYours, db.savedCVars[ENEMY], db.savedCVars[ARC], db.savedCVars[RANGE] = {}, nil, nil, nil
		local second = c.first == "target" and "look" or "target"
		Set(c.first, true)
		local one = cvars[ENEMY]
		Set(second, true)
		if one ~= "3" or cvars[ENEMY] ~= "3" then return ("not held: %s, %s"):format(one, cvars[ENEMY]) end
		fight = c.fight == "yes"
		if fight then wow.Fire("PLAYER_REGEN_DISABLED") end
		Set(c.letgo, false)
		if fight then
			fight = false
			wow.Fire("PLAYER_REGEN_ENABLED")
			Run(1)
		end
		if c.last == "off" then
			Set(c.letgo == "target" and "look" or "target", false)
		else
			wow.Fire("PLAYER_LOGOUT")
		end
		return ("%s/%s/%s"):format(cvars[ENEMY], cvars[ARC], cvars[RANGE])
	end,
	pins = {
		{ "own=usual", "1/1/20" }, { "own=narrow", "0/0/20" }, { "own=wide", "1/2/45" }, { "own=on", "3/2/45" },
	},
})
-- luacheck: pop
