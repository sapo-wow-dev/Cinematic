-- The frames pass in a settled fight (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-28-fight-frames-pass.md):
--   python -I Tools/offline/run.py Tools/offline/fightpassmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/fightpassmatrix.lua forever --base <ref>
-- The whole pass ran twice a second there by its timer; now a small look does,
-- and the pass comes when that finds something, or every 5 s. The real update
-- tick on pretend time, 30 frames a second, in a fight.
-- fight-pass, each cell: something no event brings the pass for changes; does
--   it show within 0.6 s ("in time", the old timer's half second and a tick),
--   or later. shows: the whole pass that takes it in, or a faded frame back
--   at 0. change: see CHANGE below. after: 0.05 or 0.4 s past the last pass.
--   seen: straight, or with another whole pass between (an event's) that saw
--   it changed, and then it goes back (the look must compare with what that
--   pass drew, not with its own last look).
-- fight-swing: a swing bar shown only while in use, up and gone in time.
-- Then, not cells: the whole passes in 12 s with nothing changing, now, with
-- ns.perfOld.fightWatch, with a swing bar, with your frame on the secret
-- curve, and with a frame that keeps the old timer (and hardly a look then).
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now = 100
local swimming, targetDead, hasTarget, enemy, gamepad = false, false, true, true, false
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return true end
	UnitAffectingCombat = function() return true end
	UnitIsDeadOrGhost = function(unit) return unit == "target" and targetDead or false end
	UnitExists = function(unit) return unit == "player" or unit == "target" and hasTarget end
	UnitCanAttack = function(_, unit) return unit == "target" and enemy end
	UnitIsPlayer = function() return false end
	IsModifierKeyDown = function() return false end
	IsSwimming = function() return swimming end
	IsIndoors = function() return false end
	IsFalling = function() return false end
	GetUnitSpeed = function() return 0, 7, 7, 4.7 end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
ns.IsChatActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.CursorPosition = function() return 100, 100 end
ns.AnyUnitPartHidden = function() return false end
ns.EditModeActive = function() return false end
ns.OnTaxi = function() return false end
ns.IsGamePadOn = function() return gamepad end
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES or {}) do db[key] = true end
db.cooldownWhileRecharging, db.swingSmartShow = true, true
db.cineShow = db.cineShow or {}
db.cineShow.raidplayers = false -- (kept up in groups to start with)
db.cineShow.player = false -- (up in fights to start with: hidden, the keep-ups below bring it up)
for _, list in ipairs({ "combatShow", "groupShow", "worldShow", "instanceShow", "cityShow" }) do
	db[list] = db[list] or {}
	db[list].raidplayers, db[list].player = false, false
end

-- The keep-ups' answers, as the cells set them.
local kept, fadeTo, secret, holds, stopwatch = {}, {}, {}, {}, nil
ns.KeepYourFrameUp = function(_, entry) return kept[entry.name] or false end
ns.KeepUpFadeLevel = function(_, entry) return fadeTo[entry.name] end
ns.ThresholdSecret = function(_, entry) return secret[entry.name] end
ns.FightHold = function(row) return holds[row] or false end
ns.KEEP_UP.FightPassKept = function() return stopwatch end
local swipeEnd = 0

local ticker
for _, frame in ipairs(wow.frames) do
	if frame._events and frame._events.PLAYER_STARTED_MOVING and frame._events.PLAYER_LEVEL_UP
		and frame._events.NAME_PLATE_UNIT_ADDED then
		ticker = frame
	end
end
if not ticker._scripts.OnUpdate then wow.Fire("PLAYER_ENTERING_WORLD", true, false) end
local Tick = ticker._scripts.OnUpdate

-- Its frames: a row's, one of a party's loose ones, your frame and your
-- pet's, one with a keep-up of its own, a cooldown bar with one icon.
local function Entry(name, group)
	local frame = CreateFrame("Frame", name, UIParent)
	local alpha = 1
	frame.IsVisible = function() return true end
	frame.IsMouseOver = function() return false end
	frame.GetRect = function() return 50, 50, 10, 10 end
	frame.SetAlpha = function(_, a) alpha = a end
	frame.GetAlpha = function() return alpha end
	frame:Show()
	return { frame = frame, name = name, group = group, alpha = 1, baseAlpha = 1 }
end
local bar, loose = Entry("FightPassBar", "bars"), Entry("FightPassRaid", "raidplayers")
local you, pet = Entry("PlayerFrame", "units"), Entry("PetFrame", "units")
local own, swing = Entry("FightPassKept", "bars"), Entry("SwingTimerMainHandFrame", "swing")
local viewer = Entry("EssentialCooldownViewer", "cooldowns")
local swipe = CreateFrame("Frame")
swipe.GetObjectType = function() return "Cooldown" end
swipe.GetCooldownTimes = function() return (swipeEnd - 20) * 1000, 20000 end
swipe:Show()
viewer.frame.GetChildren = function() return swipe end
-- (Its bar: runs while you swing, then stays where it was.)
local swinging, swingValue, curves = false, 0, 0
swing.frame.IsObjectType = function(_, kind) return kind == "StatusBar" end
swing.frame.GetValue = function()
	if swinging then swingValue = now end
	return swingValue
end
local entries = { bar, loose, you, pet, own, viewer }
ns.BuildManagedList = function() end
ns.BuildManagedListStep = function() return true end
wipe(ns.managed)
for i, entry in ipairs(entries) do ns.managed[i] = entry end
ns.managedVersion = (ns.managedVersion or 0) + 1

local passes = 0
local update = ns.UpdateFrames
ns.UpdateFrames = function(...)
	passes = passes + 1
	return update(...)
end
local STEP = 1 / 30
local errors = {}
local function Step1()
	now = now + STEP
	local ok, err = pcall(Tick, ticker, STEP)
	if not ok then errors[#errors + 1] = tostring(err) end
end
local function Run(seconds) for _ = 1, math.floor(seconds / STEP + 0.5) do Step1() end end
-- (Up to just after a whole pass, none by an event under way.)
local function Sync()
	local n = passes
	for _ = 1, 30 * 7 do
		Step1()
		if passes > n then return true end
	end
	return false
end
local function Reset()
	swimming, targetDead, hasTarget, enemy, gamepad = false, false, true, true, false
	wipe(kept) wipe(fadeTo) wipe(secret) wipe(holds)
	stopwatch, swipeEnd = nil, 0
	ns.playerMoving = false
end
-- One frame's change, there and back (on: true or false).
local CHANGE = {
	{ "keptup", function(on) kept.PlayerFrame = on or nil end },          -- your health or power past its share
	{ "petkept", function(on) kept.PetFrame = on or nil end },            -- your pet's
	{ "fadeto", function(on) fadeTo.PlayerFrame = on and 0.4 or nil end }, -- Fade to
	{ "secret", function(on) secret.PlayerFrame = on and { health = true, share = 0.5 } or nil end },        -- a share the game won't say
	{ "pull", function(on) holds.prd = on or nil end },                   -- Wait at pull
	{ "keepup", function(on) stopwatch = on and "kept" or nil end },      -- ns.KEEP_UP
	{ "cooldown", function(on) swipeEnd = on and now + 15 or 0 end },     -- Stay up while recharging
	{ "targetdead", function(on) targetDead = on end },
	{ "targetfriend", function(on) enemy = not on end },
	{ "gamepad", function(on) gamepad = on end },
	{ "word", function(on) swimming = on ns.playerMoving = true end },    -- a rule word (swimming)
	{ "bags", function() wow.Fire("BAG_UPDATE_DELAYED") end },
	{ "quests", function() wow.Fire("QUEST_LOG_UPDATE") end },
	{ "maxhealth", function() wow.Fire("UNIT_MAXHEALTH", "player") end },
	{ "newframe", function() ns.managedVersion = ns.managedVersion + 1 end }, -- (the scan found an addon's frame, or let one go: B297)
}
local names = {}
for i, each in ipairs(CHANGE) do names[i] = each[1] CHANGE[each[1]] = each[2] end
ns.CompileRule("swimming")
ns.fadeDemo = true -- (frames as in CineMode)
Run(8)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "fight-pass",
	fixed = { client = client },
	dims = { { "change", names }, { "after", { "soon", "late" } }, { "seen", { "straight", "between" } } },
	cell = function(c)
		Reset()
		ns.framesWake = "test"
		Run(4)
		Sync()
		Run(c.after == "soon" and 0.05 or 0.4)
		if c.seen == "between" then
			CHANGE[c.change](true)
			Run(0.3) -- (past the cooldowns' answer kept 0.25 s: the pass sees it changed)
			ns.framesWake = "an event"
			Step1() Step1() Step1()
			CHANGE[c.change](false)
		else
			CHANGE[c.change](true)
		end
		local from, at = passes, now
		while passes == from and now - at < 7 do Step1() end
		return now - at <= 0.6 and "in time" or "late"
	end,
	pins = { { "", "in time" } },
})

-- A faded frame the game sets back up, no event: at 0 again.
Matrix.Run({
	name = "fight-putback",
	fixed = { client = client },
	dims = { { "frame", { "bar", "loose" } }, { "before", { "first", "again" } }, { "after", { "soon", "late" } } },
	cell = function(c)
		Reset()
		ns.framesWake = "test"
		Run(4)
		local entry = c.frame == "bar" and bar or loose
		wipe(ns.framesResetWatch)
		if c.before == "again" then entry.frame.SetAlpha(nil, 1) Run(1) end
		local down = entry.frame.GetAlpha()
		Sync()
		Run(c.after == "soon" and 0.05 or 0.4)
		entry.frame.SetAlpha(nil, 1)
		local at = now
		while entry.frame.GetAlpha() > 0.01 and now - at < 7 do Step1() end
		return (down < 0.01 and "down, " or "never down, ") .. (now - at <= 0.6 and "in time" or "late")
	end,
	pins = { { "", "down, in time" } },
})

-- Your power bar under a hidden row, set back up by the game with no event (B298).
do
	local display, power, level = CreateFrame("Frame"), CreateFrame("Frame"), 1
	power.GetParent = function() return display end
	power.SetAlpha = function(_, a) level = a end
	power.GetAlpha = function() return level end
	display.PowerBar = power
	local was = rawget(_G, "PersonalResourceDisplayFrame")
	rawset(_G, "PersonalResourceDisplayFrame", display)
	local row = Entry("CinematicPersonalPowerTest", "prdpower")
	db.prdOn = true
	for _, list in ipairs({ "cineShow", "combatShow", "groupShow", "worldShow", "instanceShow", "cityShow" }) do
		db[list].prdpower = false
	end
	ns.managed[#ns.managed + 1] = row
	ns.managedVersion = ns.managedVersion + 1
	Matrix.Run({
		name = "fight-powerbar",
		fixed = { client = client },
		dims = { { "after", { "soon", "late" } } },
		cell = function(c)
			Reset()
			ns.framesWake = "test"
			Run(4)
			local down = level
			Sync()
			Run(c.after == "soon" and 0.05 or 0.4)
			level = 1
			local at = now
			while level > 0.01 and now - at < 7 do Step1() end
			return (down < 0.01 and "down, " or "never down, ") .. (now - at <= 0.6 and "in time" or "late")
		end,
		pins = { { "", "down, in time" } },
	})
	ns.managed[#ns.managed] = nil
	ns.managedVersion = ns.managedVersion + 1
	rawset(_G, "PersonalResourceDisplayFrame", was)
end

-- A swing bar shown only while in use: how soon after your first swing it is
-- up, and how long after the last it is gone (swingHideAfter, 5 s), with
-- nothing else changing or an event's pass every 0.7 s.
ns.managed[#ns.managed + 1] = swing
ns.managedVersion = ns.managedVersion + 1
Matrix.Run({
	name = "fight-swing",
	fixed = { client = client },
	dims = { { "passes", { "timer", "events" } }, { "does", { "starts", "stops" } }, { "after", { "soon", "late" } } },
	cell = function(c)
		Reset()
		swinging = false
		local function Go(seconds, done)
			local at, event = now, now
			while now - at < seconds do
				if c.passes == "events" and now - event >= 0.7 then
					event = now
					ns.framesWake = "an event"
				end
				Step1()
				if done and done() then return now - at end
			end
			return nil
		end
		Go(9)
		local down = swing.alpha == 0
		if c.does == "stops" then
			swinging = true
			Go(4)
			down = swing.alpha == 1
		end
		Sync()
		Go(c.after == "soon" and 0.05 or 0.4)
		swinging = c.does == "starts"
		local took = Go(9, function() return (swing.dirtyTarget or 1) == (swinging and 1 or 0) end)
		swinging = false
		if not down then return "not set up" end
		if not took then return "never" end
		if c.does == "starts" then return took <= 1.7 and "up in time" or "up late" end
		return took < 4 and "gone early" or took <= 5.7 and "gone in time" or "gone late"
	end,
	pins = { { "does=starts", "up in time" }, { "does=stops", "gone in time" } },
})
ns.managed[#ns.managed] = nil
ns.managedVersion = ns.managedVersion + 1

local function Check(ok, text) print((ok and "PASS " or "FAIL ") .. text) end
local function Count()
	Reset()
	ns.framesWake = "test"
	Run(4)
	Sync()
	local from = passes
	Run(12)
	return passes - from
end
if ns.FRAMES_SOFT_WAKE and ns.framesFightShort ~= nil then
	local n = Count()
	Check(n <= 3, ("12 s of a settled fight, nothing changing: %d whole passes"):format(n))
	ns.perfOld = { fightWatch = true }
	n = Count()
	Check(n >= 20, ("...with ns.perfOld.fightWatch: %d, as before"):format(n))
	ns.perfOld = nil
	ns.managed[#ns.managed + 1] = swing
	ns.managedVersion = ns.managedVersion + 1
	n = Count()
	Check(n <= 4, ("...with a swing bar shown only in use: %d"):format(n))
	swinging = true
	n = Count()
	Check(n <= 5, ("...with it running all along: %d"):format(n))
	swinging = false
	ns.managed[#ns.managed] = nil
	ns.managedVersion = ns.managedVersion + 1
	n = Count()
	Check(n <= 3, ("...without it again: %d"):format(n))
	-- (Whole passes while a frame still fades, a raid's worth of tiles: no look on top of each, B296.)
	do
		local tiles, before = {}, #ns.managed
		for i = 1, 40 do
			tiles[i] = Entry("FightPassTile" .. i, "raidplayers")
			ns.managed[#ns.managed + 1] = tiles[i]
		end
		ns.managedVersion = ns.managedVersion + 1
		Reset()
		ns.framesWake = "test"
		Run(4)
		local looks, watch = 0, ns.FramesWatch
		ns.FramesWatch = function(...) looks = looks + 1 return watch(...) end
		local from, clock = passes, os.clock()
		for _ = 1, 100 do
			for i = 1, 40 do tiles[i].alpha = 1 end
			ns.framesSettled, ns.framesFadeOnly = false, false
			ns.framesWake = "test"
			Step1()
		end
		clock = os.clock() - clock
		local ran = passes - from
		print(("NOTE a raid's 40 tiles fading: %d whole passes, %d looks, %.2f ms a pass"):format(ran, looks, clock * 1000 / math.max(ran, 1)))
		Check(ran >= 40 and looks <= 3, ("...while a raid's tiles fade: %d looks in %d whole passes"):format(looks, ran))
		ns.FramesWatch = watch
		for i = #ns.managed, before + 1, -1 do ns.managed[i] = nil end
		ns.managedVersion = ns.managedVersion + 1
		Run(4)
	end
	-- (Your frame hidden on the game's secret curve: drawn as often as the passes did.)
	local draw, looks, watch, reset = ns.DrawSecretCurve, 0, ns.FramesWatch, Reset
	ns.DrawSecretCurve = function() curves = curves + 1 end
	ns.FramesWatch = function(...) looks = looks + 1 return watch(...) end
	Reset = function() reset() secret.PlayerFrame = { health = true, share = 0.5 } end
	n = Count()
	curves = 0
	Run(12)
	Check(n <= 3 and curves >= 20, ("...your frame on the secret curve: %d passes, drawn %d times in 12 s"):format(n, curves))
	-- (One that needs the pass itself: the old timer, and hardly a look on top.)
	local late = pet
	Reset = function() reset() late.standInSecret = true end
	Reset()
	local passUpdate = ns.UpdateFrames
	ns.UpdateFrames = function(...)
		local a = passUpdate(...)
		late.standInSecret = true
		return a
	end
	n = Count()
	looks = 0
	Run(12)
	Check(n >= 20 and looks <= 4, ("...a frame that needs the pass: %d passes, %d looks in 12 s"):format(n, looks))
	ns.UpdateFrames, Reset, ns.DrawSecretCurve, ns.FramesWatch = passUpdate, reset, draw, watch
	late.standInSecret = nil
end
local caught = ""
for _, line in ipairs(CinematicDB and CinematicDB.log or {}) do
	if type(line) == "string" and line:find("ERROR", 1, true) then caught = line:sub(1, 200) break end
end
Check(#errors == 0 and caught == "", "no Lua error on the way" .. (caught ~= "" and ": " .. caught or ""))
for i = 1, math.min(3, #errors) do print("NOTE tick error: " .. errors[i]:sub(1, 200)) end
-- luacheck: pop
