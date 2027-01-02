-- Out of fights, health, power and cooldown events ask a small look before the frames' pass (ns.CalmLook, Core.lua's
-- framesPass.EventLook; fix card Tools/audits/2026-12-29-fewer-frames-passes.md):
--   python -I Tools/offline/run.py Tools/offline/calmlookmatrix.lua [forever|retail] < /dev/null
-- Each cell twice, with ns.perfOld.calmLook (a pass at once for each) and without, on the real update tick, 30 frames
-- a second: every frame's target after each frame for 6 s, compared.
-- calm-look: what: what moves as its event comes ("nothing": the event alone). phase: at rest, in the Calm Timer, or
--   the Calm Timer ending 0.1 s after. how: the event alone, with others in the same tick, with a hard wake before it
--   in the same tick (your frame's row turned on), there and back in two ticks, or while another frame fades.
--   Answers: "same", with the passes the look saved said apart (not in the cell).
-- "never" / "hides" after the client: broken on purpose (the look always says nothing; its event hides a harder one of
-- the same tick). Each must FAIL. (End times the look asks for and loses are asked again by the pass at the end before.)
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client, broken = arg and arg[1] or "forever", arg and arg[2]
local now, secrets = 100, false
local fighting, hasTarget, petUp = false, false, true
local health, power, petHealth = 1, 1, 1
local SECRET = setmetatable({}, { __add = error, __sub = error, __lt = error, __le = error, __div = error, __mul = error })
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fighting end
	UnitAffectingCombat = function() return fighting end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitExists = function(unit) return unit == "player" or unit == "pet" and petUp or unit == "target" and hasTarget end
	UnitCanAttack = function(_, unit) return unit == "target" end
	UnitIsPlayer = function() return false end
	issecretvalue = function(v) return v == SECRET end
	UnitHealth = function(unit) return secrets and SECRET or (unit == "pet" and petHealth or health) * 100 end
	UnitHealthMax = function() return 100 end
	UnitPower = function() return secrets and SECRET or power * 100 end
	UnitPowerMax = function() return 100 end
	UnitPowerType = function() return 0, "MANA" end
	UnitHealthPercent, UnitPowerPercent = nil, nil
	IsModifierKeyDown = function() return false end
	IsSwimming = function() return false end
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
ns.IsGamePadOn = function() return false end
ns.HostileCastLeft = function() return nil end
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES or {}) do db[key] = true end
db.cooldownWhileRecharging, db.cooldownAfterCombat = true, false
db.personalResources = true
db.calmTime = 3
local function Keep(key, v) db[key] = v end
ns.SetKeepUp(Keep, "prHealthPlayer", 1, 1, 0.6)  -- (in a fight, after it, at rest)
ns.SetKeepUp(Keep, "prPowerPlayer", 0, 0.99, 0.5)
ns.SetKeepUp(Keep, "prPetHealth", 0, 0.99, 0.99)
db.cineShow = db.cineShow or {}
db.cineShow.player = false
ns.BumpSettings()
if db.fadeInTime then db.fadeInTime, db.fadeOutTime = 0.3, 0.3 end

local ticker
for _, frame in ipairs(wow.frames) do
	if frame._events and frame._events.PLAYER_STARTED_MOVING and frame._events.PLAYER_LEVEL_UP
		and frame._events.NAME_PLATE_UNIT_ADDED then
		ticker = frame
	end
end
if not ticker._scripts.OnUpdate then wow.Fire("PLAYER_ENTERING_WORLD", true, false) end
local Tick = ticker._scripts.OnUpdate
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
local bar, you, pet = Entry("CalmLookBar", "bars"), Entry("PlayerFrame", "player"), Entry("PetFrame", "units")
local viewer = Entry("EssentialCooldownViewer", "cooldowns")
local swipeEnd = 0
local swipe = CreateFrame("Frame")
swipe.GetObjectType = function() return "Cooldown" end
swipe.GetCooldownTimes = function() return (swipeEnd - 20) * 1000, 20000 end
swipe:Show()
viewer.frame.GetChildren = function() return swipe end
local kept
ns.KEEP_UP.CalmLookBar = function() return kept end
ns.BuildManagedList = function() end
ns.BuildManagedListStep = function() return true end
wipe(ns.managed)
-- No frames: every frame page off, none ever managed, so ns.managedVersion was never set (B355: an error at each look,
-- CineMode stopped). Asked before the frames below, and twice: the list made, then kept.
local noFrames = { unset = ns.managedVersion == nil, ok = true }
if ns.CalmLook then
	for _ = 1, 2 do
		local ok, err = pcall(ns.CalmLook)
		if not ok then noFrames.ok, noFrames.err = false, err end
	end
end
for i, entry in ipairs({ bar, you, pet, viewer }) do ns.managed[i] = entry end
ns.managedVersion = (ns.managedVersion or 0) + 1

local passes, looks = 0, 0
local update, look = ns.UpdateFrames, ns.CalmLook
ns.UpdateFrames = function(...) passes = passes + 1 return update(...) end
if look then
	ns.CalmLook = function(...)
		looks = looks + 1
		local why = look(...)
		return broken ~= "never" and why
	end
end
local STEP = 1 / 30
local errors, log = {}, nil
local function Step1()
	if broken == "hides" and ns.framesLook then ns.framesWake = nil end
	now = now + STEP
	local ok, err = pcall(Tick, ticker, STEP)
	if not ok then errors[#errors + 1] = tostring(err) end
	if log then
		local state = ""
		for _, entry in ipairs(ns.managed) do state = state .. " " .. tostring(entry.dirtyTarget) end
		log[#log + 1] = state
	end
end
local function Run(seconds) for _ = 1, math.floor(seconds / STEP + 0.5) do Step1() end end
local WHAT = {
	{ "nothing", "UNIT_POWER_UPDATE", function() end },
	{ "health", "UNIT_HEALTH", function(on) health = on and 0.4 or 1 end },
	{ "healthabit", "UNIT_HEALTH", function(on) health = on and 0.9 or 1 end }, -- (kept up in the Calm Timer alone)
	{ "power", "UNIT_POWER_UPDATE", function(on) power = on and 0.3 or 1 end },
	{ "powerabit", "UNIT_POWER_UPDATE", function(on) power = on and 0.8 or 1 end },
	{ "pet", "UNIT_HEALTH", function(on) petHealth = on and 0.4 or 1 end, "pet" },
	{ "cooldown", "SPELL_UPDATE_COOLDOWN", function(on) swipeEnd = on and now + 2 or 0 end }, -- (ends 2 s on)
	{ "secret", "UNIT_HEALTH", function(on) secrets = on end }, -- (up for 3 s after a change: the end times)
	{ "keepup", "SPELL_UPDATE_COOLDOWN", function(on) kept = on and "kept" or nil end },
}
local names = {}
for i, each in ipairs(WHAT) do names[i] = each[1] WHAT[each[1]] = each end
ns.fadeDemo = true -- (frames as in CineMode)
ns.lastCinematic = true
Run(8)
local saved, oldPasses = 0, 0
local function Play(c, old)
	ns.perfOld = old and { calmLook = true } or nil
	db.cineShow.player = false
	ns.ForgetCombatShown()
	fighting, hasTarget, secrets, kept, swipeEnd = false, false, false, nil, 0
	health, power, petHealth = 1, 1, 1
	log = nil
	-- (The one before let go: its health heard, a loss's Calm Timer over.)
	ns.lastCinematic = true
	wow.Fire("UNIT_HEALTH", "player")
	wow.Fire("UNIT_HEALTH", "pet")
	wow.Fire("UNIT_POWER_UPDATE", "player", "MANA")
	Run(5)
	local what = WHAT[c.what]
	if c.phase ~= "rest" then
		fighting = true
		wow.Fire("PLAYER_REGEN_DISABLED")
		Run(1)
		fighting = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		Run(c.phase == "ending" and 2.9 or 1.2)
	else
		Run(4)
	end
	-- (Such events under way, as while you recover: the first after a lull has the pass itself.)
	ns.lastCinematic = true
	wow.Fire("UNIT_POWER_UPDATE", "player", "MANA")
	Step1() Step1() Step1()
	ns.framesWake = "test"
	Step1() Step1() Step1()
	if c.how == "fading" then bar.alpha = 0.5 ns.framesWake = "test" Step1() Step1() end
	log = {}
	local from = passes
	-- (lastCinematic: the frames fade for ns.fadeDemo here, and the events ask whether CineMode is on.)
	local function Fire() ns.lastCinematic = true wow.Fire(what[2], what[4] or "player", "MANA") end
	what[3](true)
	ns.lastCinematic = true
	if c.how == "hard" then
		db.cineShow.player = true
		ns.ForgetCombatShown()
		ns.framesWake = "test"
	elseif c.how == "several" then
		wow.Fire("SPELL_UPDATE_COOLDOWN")
		wow.Fire("UNIT_POWER_UPDATE", "player", "MANA")
	end
	Fire()
	Step1() Step1()
	if c.how == "back" then what[3](false) Fire() end
	-- (Six seconds, an event with nothing in it every half.)
	for _ = 1, 12 do
		Run(0.5)
		ns.lastCinematic = true
		wow.Fire("UNIT_POWER_UPDATE", "player", "MANA")
	end
	local took = log
	log = nil
	return took, passes - from
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "calm-look",
	fixed = { client = client },
	dims = { { "what", names }, { "phase", { "rest", "calm", "ending" } },
		{ "how", { "alone", "several", "hard", "back", "fading" } } },
	cell = function(c)
		local old, oldRan = Play(c, true)
		local new, newRan = Play(c, false)
		ns.perfOld = nil
		oldPasses, saved = oldPasses + oldRan, saved + oldRan - newRan
		local first, count = nil, 0
		for i = 1, #old do
			-- (One frame late or early at most: what times out, counted from a pass a frame apart.)
			if old[i] ~= new[i] and old[i] ~= new[i + 1] and old[i] ~= new[i - 1] then
				first, count = first or i, count + 1
			end
		end
		return first and ("differs %d frames from %d:%s /%s"):format(count, first, old[first], tostring(new[first])) or "same"
	end,
	pins = { { "", "same" } },
})
local function Check(ok, text) print((ok and "PASS " or "FAIL ") .. text) end
if look then Check(saved > 0, ("passes in all the cells: %d before, %d saved, %d looks"):format(oldPasses, saved, looks)) end
Check(noFrames.unset, "no frames: ns.managedVersion not set yet, as with every frame page off")
Check(noFrames.ok, "no frames: the look runs without an error: " .. tostring(noFrames.err))
Check(#errors == 0, "no Lua error on the way: " .. tostring(errors[1]))
-- luacheck: pop
