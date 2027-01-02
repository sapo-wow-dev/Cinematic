-- Every frame page switched off, so Cinematic holds no frames at all: no Lua error while you play (offline, stand-in game):
--   python -I Tools/offline/run.py Tools/offline/everythingoff.lua [forever|retail] < /dev/null
-- A player with all of them off had an error at every look of ns.CalmLook, and CineMode stopped a few seconds after
-- login (B355, v2.1.81 to v2.1.85): its checks all had frames to fade, and the settings sweep turns off one thing at a
-- time. Here the real update tick on pretend time, 30 frames a second, in CineMode: at rest, with a target, in a fight
-- and after it, walking, with the health, power, aura and cooldown events of play. Twice, the addon loaded fresh each
-- time: every frame page off and the rest as it comes, then that player's own settings (from their /cine log).
-- It counts only with no frame held and the looks run, so those are checked too.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local STEP = 1 / 30

-- (Their frame pages are off by the rule below; these are the others they changed.)
local THEIRS = {
	addonDefaultAlways = false, cardClearedBosses = false, cardQuestDoneCenter = true, damageVisionFrame = "none",
	damageVisionLadderMedals = false, damageVisionRunners = "pair", damageVisionStyle = "gap", duelPlates = false,
	emoteVision = true, emoteVisionNearLevel = false, letterboxKeyAlone = true, lowHealthBloodAlpha = 0.95,
	lowHealthBloodReach = 0.5, lowHealthBloodReachSides = 0.5, lowHealthGameAlpha = 0.3, lowHealthSwirlAlpha = 0.45,
	mouseover = false, nameAlwaysEnemies = false, nameTheme = "main", outsideCineMusic = true, plateAlwaysEnemies = false,
	plateAlwaysEnemyNPCs = false, plateAlwaysNearbyEnemies = true, plateAuras = false, plateNameStyle = false,
	plateNearYards = 30, plateSmartCombine = false, playerCastStyle = false, prPowerLines = false,
	shoulderCamTalkTurn = false, shoulderCamTargetTurn = false, styleClassOn = true, teleportVision = true,
	teleportVisionOldColors = true, tintColorOn = true, unitCastStyle = false, weatherPage = true,
	wheelZoomFar = 22, wheelZoomMedium = 12,
}

local function Play(title, settings)
	local clock = Kit.Clock()
	clock.keepErrors = true
	local fighting, hasTarget, moving = false, false, false
	local health, power = 1, 1
	local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
		clock.Install()
		InCombatLockdown = function() return fighting end
		UnitAffectingCombat = function() return fighting end
		UnitExists = function(unit) return unit == "player" or unit == "target" and hasTarget end
		UnitIsDeadOrGhost = function() return false end
		UnitIsDead = function() return false end
		UnitHealth = function() return health * 100 end
		UnitHealthMax = function() return 100 end
		UnitPower = function() return power * 100 end
		UnitPowerMax = function() return 100 end
		UnitPowerType = function() return 0, "MANA" end
		UnitHealthPercent, UnitPowerPercent = nil, nil
		IsModifierKeyDown = function() return false end
		IsSwimming = function() return false end
		IsIndoors = function() return false end
		IsFalling = function() return false end
		GetUnitSpeed = function() return moving and 7 or 0, 7, 7, 4.7 end
		GetMouseFoci = function() return {} end
		ChatEdit_GetActiveWindow = function() return nil end
		-- (What the login's timers ask that the stand-in only has a stub for: the hour, and no layout of your own.)
		GetGameTime = function() return 12, 0 end
		C_EditMode = setmetatable({ GetLayouts = function() return { layouts = {}, activeLayout = 1 } end },
			{ __index = function() return function() end end })
		C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
			{ __index = function() return function() end end })
	end)
	Minimap.GetZoom = function() return 0 end
	Minimap.SetZoom = function() end
	Minimap.GetZoomLevels = function() return 3 end
	ns.IsChatActive = function() return false end
	ns.CursorPosition = function() return 100, 100 end
	ns.EditModeActive = function() return false end
	ns.OnTaxi = function() return false end
	ns.IsSuspended = function() return false end -- (never stopped, so a later error shows too)

	local db = ns.db
	for key, value in pairs(settings) do db[key] = value end
	-- (Every page's switch by its name, so a new page is off here too.)
	local off = 0
	for key, value in pairs(ns.DEFAULTS) do
		if type(key) == "string" and key:find("^handle") and type(value) == "boolean" then
			db[key] = false
			off = off + 1
		end
	end
	db.personalResources = false
	ns.BumpSettings()

	-- The tick's steps catch their own errors (Core.lua's Step): heard here, each kind once.
	local errors, seen = {}, {}
	local function Note(where, err)
		local line = tostring(err):match("^[^\n]*")
		if not seen[line] then
			seen[line] = true
			errors[#errors + 1] = where .. ": " .. line
		end
	end
	local real = xpcall
	xpcall = function(fn, handler, ...)
		return real(fn, function(err)
			Note("a step of the tick", err)
			return handler(err)
		end, ...)
	end
	local function Fire(event, ...)
		local ok, err = pcall(wow.Fire, event, ...)
		if not ok then Note(event, err) end
	end
	local looks, look = 0, ns.CalmLook
	ns.CalmLook = function(...)
		looks = looks + 1
		return look(...)
	end

	local ticker
	for _, frame in ipairs(wow.frames) do
		local events = frame._events
		if events and events.PLAYER_STARTED_MOVING and events.PLAYER_LEVEL_UP and events.NAME_PLATE_UNIT_ADDED then
			ticker = frame
		end
	end
	Fire("PLAYER_ENTERING_WORLD", true, false)
	local Tick = ticker._scripts.OnUpdate
	ns.fadeDemo = true -- (frames as in CineMode)
	local frames = 0
	local function Each(elapsed)
		frames = frames + 1
		ns.lastCinematic = true
		if frames % 15 == 0 then
			health, power = health == 1 and 0.6 or 1, power == 1 and 0.5 or 1
			Fire("UNIT_HEALTH", "player")
			Fire("UNIT_POWER_UPDATE", "player", "MANA")
			Fire("UNIT_AURA", "player", {})
			Fire("SPELL_UPDATE_COOLDOWN")
		end
		local ok, err = pcall(Tick, ticker, elapsed)
		if not ok then Note("the tick", err) end
	end
	local function Run(seconds) clock.Advance(seconds, { step = STEP, each = Each }) end

	Run(8)
	hasTarget = true
	Fire("PLAYER_TARGET_CHANGED")
	Run(3)
	fighting = true
	Fire("PLAYER_REGEN_DISABLED")
	Run(8)
	fighting = false
	Fire("PLAYER_REGEN_ENABLED")
	Run(8)
	hasTarget = false
	Fire("PLAYER_TARGET_CHANGED")
	moving = true
	Fire("PLAYER_STARTED_MOVING")
	Run(4)
	moving = false
	Fire("PLAYER_STOPPED_MOVING")
	Run(6)
	xpcall = real

	for _, err in ipairs(clock.errors) do Note("a timer", err) end
	local at = client .. ", " .. title .. ": "
	Kit.Check(at .. "the frame pages' switches found and off", off >= 20, off)
	Kit.Is(at .. "no frame held", #ns.managed, 0)
	Kit.Is(at .. "none ever held (ns.managedVersion unset, as at a login like this)", ns.managedVersion, nil)
	Kit.Check(at .. "the look for health, power and cooldown events ran", looks > 0, looks)
	Kit.Is(at .. "no Lua error", table.concat(errors, " | "), "")
end

Play("every frame page off", {})
Play("the player's settings of B355", THEIRS)
Kit.Done()
-- luacheck: pop
