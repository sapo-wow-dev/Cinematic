-- The player frame's Keep up share with secret health (WoW Forever): faded
-- over the fade times, not snapped (UI/PersonalResources.lua's
-- ns.BeginSecretEase, a player's report 2026-12-13):
--   python -I Tools/offline/run.py Tools/offline/secretease.lua < /dev/null
-- The real frames pass in CineMode, 60 frames a second, health a strict
-- stand-in secret: any math, compare or text made of one errors, as the
-- game's. Status bars keep their value between min and max, as the game's
-- do (in game: /cine debug secretease step 1).
-- What the screen gets, per case: how long it took, the biggest jump in one
-- frame, and that nothing runs once it's done. "old": the same with the ease
-- off (ns.secretEaseOff), which must still show the snap, so the test can.
-- "own" after the file: the frame as EllesmereUI's and FlareUI's player
-- frames are, its SetAlpha hooked and its alpha put back every frame
-- (ns.syncEveryFrame); a secret alpha left out of that flickers (2026-11-16).
-- "steps" (or "ownsteps"): the passes in between as the tick runs them, ns.UpdateFadingFrames, while it says the
-- fades can go on alone and no event came (2026-12-29: a fade out under secret health too, ns.perfOld.secretFade
-- the old way). Every check the same, and at the end that such steps ran. "broken": those steps leave the game's
-- curve out as they end, which must fail.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local MODE = (...) or (arg and arg[1]) or ""
local OWN = MODE:find("^own") ~= nil
local STEPS, BROKEN = MODE:find("steps") ~= nil or MODE == "broken", MODE == "broken"
local now, health, fighting = 100, 1, false
local samples = 0
-- (Your power: rage, at rest, until the mana case.)
local mana, powerType = 1, 1
local function Refuse() error("a secret was used", 2) end
local SECRET = { __add = Refuse, __sub = Refuse, __mul = Refuse, __div = Refuse, __unm = Refuse, __lt = Refuse,
	__le = Refuse, __concat = Refuse, __tostring = Refuse, __len = Refuse }
local function Secret(value) return setmetatable({ value = value }, SECRET) end
local function IsSecret(value) return type(value) == "table" and getmetatable(value) == SECRET end
local function Open(value) if IsSecret(value) then return rawget(value, "value") end return value end

local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fighting end
	UnitAffectingCombat = function() return fighting end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	issecretvalue = IsSecret
	UnitHealth = function() return Secret(health * 1000) end
	UnitHealthMax = function() return 1000 end
	UnitPower = function() return powerType == 0 and Secret(mana * 100) or 0 end
	UnitPowerMax = function() return 100 end
	UnitPowerType = function() return powerType, powerType == 0 and "MANA" or "RAGE" end
	Enum.LuaCurveType = { Linear = 0 }
	C_CurveUtil = { CreateCurve = function()
		local points = {}
		return { points = points, SetType = function() end,
			AddPoint = function(_, x, y) points[#points + 1] = { x, y } end }
	end }
	local function Along(value, curve)
		samples = samples + 1
		local p = curve.points
		for i = 2, #p do
			if value <= p[i][1] then
				local a, b = p[i - 1], p[i]
				local t = b[1] > a[1] and (value - a[1]) / (b[1] - a[1]) or 1
				return Secret(a[2] + (b[2] - a[2]) * t)
			end
		end
		return Secret(p[#p][2])
	end
	UnitHealthPercent = function(_, _, curve) return Along(health, curve) end
	UnitPowerPercent = function(_, _, _, curve) return Along(mana, curve) end
	local frame = CreateFrame("Frame", "PlayerFrame", UIParent)
	frame.SetAlpha = function(self, alpha) self.testAlpha = alpha end
	frame.GetAlpha = function(self) return self.testAlpha or 1 end
	frame.GetEffectiveAlpha = frame.GetAlpha
	-- (Hooks that run, as the game's: the addon setting its own alpha is heard.)
	hooksecurefunc = function(target, method, fn)
		if type(target) ~= "table" or target ~= frame then return end
		local before = target[method]
		target[method] = function(...)
			if before then before(...) end
			fn(...)
		end
	end
	frame.CinematicDrift = false
end)
local Create = CreateFrame
CreateFrame = function(kind, ...)
	local frame = Create(kind, ...)
	if kind == "StatusBar" then
		local low, high, value, secret = 0, 1, 0, false
		local function Keep() value = math.max(low, math.min(high, value)) end
		frame.SetMinMaxValues = function(_, a, b)
			secret = secret or IsSecret(a) or IsSecret(b)
			low, high = Open(a), Open(b)
			Keep()
		end
		frame.SetValue = function(_, v) secret = secret or IsSecret(v); value = Open(v); Keep() end
		frame.GetValue = function() return secret and Secret(value) or value end
	end
	return frame
end
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
-- (Parked at every fade on Forever now (B75): ParkFullSize reads its scale.)
Minimap.GetEffectiveScale = function() return 1 end
Minimap.GetRect = function() return 1000, 600, 140, 140 end
-- (The mouse far from everything: the parked map's spot box is asked for it.)
ns.CursorPosition = function() return 900, 50 end
-- luacheck: pop

local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end

for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.personalResources = true
db.cineShow = db.cineShow or {}
db.cineShow.player = false
db.fadeOutTime, db.fadeInTime, db.combatFadeInTime = 1.5, 0.5, 0.2
db.calmTime = 1 -- (the Calm Timer is still the fight: the frame's up for it)
ns.SetKeepUp(function(k, v) db[k] = v end, "prPowerPlayer", 0, 0, 0)
local function Share(combat, rest, fade)
	ns.SetKeepUp(function(k, v) db[k] = v end, "prHealthPlayer", combat, rest, rest)
	db.prHealthPlayerFade = fade or 0
	ns.BumpSettings()
end
Share(1, 0.95)
if OWN then
	ns.FollowOwnAlpha({ "PlayerFrame" }, true)
	ns.syncEveryFrame = true
end
ns.BuildManagedList()
local frame = _G.PlayerFrame
local entry
for _, each in ipairs(ns.managed) do if each.frame == frame then entry = each end end
Check(entry ~= nil, "the player frame is managed")
if not entry then os.exit(1) end
Check((entry.ownAlpha or false) == OWN, OWN and "followed every frame, as EllesmereUI's" or "the game's own frame")

-- The ease's own driver: the frame whose OnUpdate comes and goes with it.
local function Drivers()
	for _, each in ipairs(wow.frames) do
		local fn = each._scripts and each._scripts.OnUpdate
		if fn and each.easeDriver == nil then
			each.easeDriver = false
			local seen = {}
			local function Has(f, depth)
				if type(f) ~= "function" or seen[f] or depth > 5 then return false end
				seen[f] = true
				for i = 1, 40 do
					local name, value = debug.getupvalue(f, i)
					if not name then return false end
					if name == "eased" or Has(value, depth + 1) then return true end
				end
			end
			if Has(fn, 0) then each.easeDriver = true end
		end
		if each.easeDriver then return each, fn end
	end
end
local driver
local secretSteps, lastCine = 0, false
local function Frame(cine, pass)
	now = now + 1 / 60
	if ns.syncEveryFrame then ns.SyncOwnAlphas() end
	if pass then
		if STEPS and cine ~= false and ns.framesFadeOnly and not ns.framesSettled and not ns.framesWake and lastCine then
			if entry and entry.manaSecret then secretSteps = secretSteps + 1 end
			local draw = ns.DrawSecretCurve
			if BROKEN then ns.DrawSecretCurve = function() end end
			ns.UpdateFadingFrames(1 / 15)
			ns.DrawSecretCurve = draw
		else
			ns.framesWake = nil
			ns.UpdateFrames(cine ~= false, 1 / 15)
		end
		lastCine = cine ~= false
	end
	if not driver then driver = Drivers() end
	if driver and driver:IsShown() then driver._scripts.OnUpdate(driver, 1 / 60) end
	return Open(frame:GetAlpha())
end
-- seconds of frames (a pass every 4th); what the screen got: the biggest
-- jump, the lowest, the highest, the last, and when it was first within 1% of it.
local function Run(seconds, each)
	local was, jump, low, high, settled = Open(frame:GetAlpha()), 0, 1, 0, 0
	local start, list = now, {}
	for i = 1, math.floor(seconds * 60 + 0.5) do
		if each then each(i) end
		local alpha = Frame(true, i % 4 == 1)
		jump, low, high = math.max(jump, math.abs(alpha - was)), math.min(low, alpha), math.max(high, alpha)
		was = alpha
		list[i] = alpha
	end
	for i = #list, 1, -1 do
		if math.abs(list[i] - was) > 0.01 then settled = i / 60 break end
	end
	return { jump = jump, low = low, high = high, last = was, took = settled, start = start, list = list }
end
local function Health(value)
	health = value
	wow.Fire("UNIT_HEALTH", "player")
end
local function Say(run)
	return ("took %.2f s, biggest jump %.3f, from %.2f to %.2f, ends %.2f"):format(run.took, run.jump, run.low, run.high,
		run.last)
end
local function Near(a, b, by) return math.abs(a - b) <= (by or 0.02) end

-- Hidden at full health, and nothing running.
Run(4)
Check(Near(Open(frame:GetAlpha()), 0), "full health: hidden", Open(frame:GetAlpha()))
Check(driver and not driver:IsShown(), "at rest the ease doesn't run")
local before = samples
Run(6)
Check(samples == before, "at rest health isn't asked for", samples - before)

-- Hurt, then full again: in over Fade in time, out over Fade out time.
Health(0.5)
local run = Run(3)
Check(Near(run.last, 1) and run.jump < 0.08 and Near(run.took, 0.5, 0.1), "hurt: fades in over 0.5 s", Say(run))
Health(1)
run = Run(3)
Check(Near(run.last, 0) and run.jump < 0.04 and Near(run.took, 1.5, 0.1), "full: fades out over 1.5 s", Say(run))
Check(not driver:IsShown(), "done: the ease stops")

-- Regen ticks every 0.4 s through the fade: they don't hold it up.
Health(0.9)
Run(3)
health = 0.96
run = Run(4, function(i) if i % 24 == 1 and i < 200 then Health(math.min(1, health + 0.005)) end end)
Check(Near(run.last, 0) and run.jump < 0.04 and Near(run.took, 1.5, 0.15), "ticks while it fades out: still 1.5 s", Say(run))
-- Hit again halfway out: back up, no jump.
Health(0.9)
Run(3)
Health(1)
Run(0.75)
Health(0.6)
run = Run(3)
Check(Near(run.last, 1) and run.jump < 0.08, "hurt halfway out: back up with no jump", Say(run))
-- Health every frame (the cap on fades at once).
run = Run(3, function(i) Health(i % 2 == 0 and 0.7 or 0.71) end)
Check(Near(run.low, 1) and #entry.ease.at <= 9, "a change every frame: stays up, a few kept", #entry.ease.at)
Health(1)
run = Run(3)
Check(Near(run.last, 0) and run.jump < 0.04, "...then out", Say(run))

-- < 100%, the Calm Timer column's: the same.
Share(1, 0.99)
Health(0.97)
Run(3)
run = Run(0.5)
Check(Near(run.low, 1), "< 100%: up at 97%", Say(run))
Health(1)
run = Run(3)
Check(Near(run.last, 0) and run.jump < 0.04 and Near(run.took, 1.5, 0.1), "< 100%: fades out at full", Say(run))

-- A fight (Always), then out of it: hurt it stays up (it faded out, then
-- jumped back), full it fades out.
for _, case in ipairs({ { 0.5, "hurt" }, { 1, "full" } }) do
	health = 1
	wow.Fire("UNIT_HEALTH", "player")
	Run(3)
	fighting = true
	wow.Fire("PLAYER_REGEN_DISABLED")
	run = Run(2)
	Check(Near(run.last, 1) and run.jump < 0.4, "a fight: up (" .. case[2] .. ")", Say(run))
	Health(case[1])
	Run(1)
	fighting = false
	wow.Fire("PLAYER_REGEN_ENABLED")
	run = Run(6)
	if case[2] == "hurt" then
		Check(Near(run.low, 1), "the fight over, hurt: stays up", Say(run))
		-- ...and a fight starting while it's up by your health: no dip.
		fighting = true
		wow.Fire("PLAYER_REGEN_DISABLED")
		run = Run(2)
		Check(Near(run.low, 1), "a fight starts while it's up: no dip", Say(run))
		fighting = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		Run(6)
	else
		Check(Near(run.last, 0) and run.jump < 0.1, "the fight over, full: fades out", Say(run))
	end
end

-- CineMode off while up by health, and on again: no dip.
Health(0.5)
Run(3)
local low = 1
for i = 1, 60 do low = math.min(low, Frame(false, i % 4 == 1)) end
Check(Near(low, 1) and not ns.SecretEased(entry), "CineMode off while up: no dip, the ease let go", low)
run = Run(3)
Check(Near(run.low, 1), "CineMode on again, hurt: stays up", Say(run))

-- Fade to 70% under 95%: partway at 82.5%, and a big heal eases there.
Share(1, 0.95, 70)
db.prHealthPlayerFade = 0.7
ns.BumpSettings()
Health(0.5)
Run(3)
Health(0.825)
run = Run(3)
Check(Near(run.last, 0.5) and run.jump < 0.04, "Fade to 70%: half up at 82.5%, eased there", Say(run))

-- Fade times at 0: at once, no error.
Share(1, 0.95)
db.fadeOutTime, db.fadeInTime = 0, 0
ns.BumpSettings()
Health(0.5)
run = Run(1)
Check(Near(run.last, 1), "fade times at 0: up at once", Say(run))
Health(1)
run = Run(1)
Check(Near(run.last, 0) and run.took < 0.1, "fade times at 0: gone at once", Say(run))
db.fadeOutTime, db.fadeInTime = 1.5, 0.5

-- The mouse on it (your report in run q3697: "mouseover isn't working"): up
-- over the Fade in time and down again, the same with the ease and without,
-- eased by your health or at rest.
local realHovered, realFocus, realCursor = ns.IsEntryHovered, ns.MouseFocus, ns.CursorPosition
local over = false
ns.IsEntryHovered = function(each) return each == entry and over end
ns.MouseFocus = function() return over and frame or nil end
ns.CursorPosition = function() return over and 50 or 900, 50 end
db.mouseover = true
db.hoverGroups = { { name = "test", members = { ns.HoverRowFor(entry) }, stay = 0 } }
frame.IsMouseOver = function() return over end
local function Hover(seconds)
	over = true
	local up = Run(seconds)
	over = false
	return up, Run(6)
end
for _, case in ipairs({ { 0.95, 1, "share on, full" }, { 0.95, 0.5, "share on, hurt" }, { 0, 1, "share off" } }) do
	Share(case[1], case[1])
	Health(case[2])
	Run(5)
	local hurt = case[2] < 1
	local took = {}
	for _, off in ipairs({ false, "test" }) do
		ns.secretEaseOff = off or nil
		Run(3)
		local up, down = Hover(3)
		-- (The fade itself: the pass asks where the mouse is only now and then.)
		local steps = 0
		for _, alpha in ipairs(up.list) do if alpha > 0.01 and alpha < 0.99 then steps = steps + 1 end end
		took[#took + 1] = steps / 60
		Check(Near(up.last, 1) and Near(down.last, hurt and 1 or 0),
			("mouseover, %s, ease %s: up, then %s"):format(case[3], off and "off" or "on", hurt and "still up" or "down"),
			Say(up) .. " / " .. Say(down))
	end
	ns.secretEaseOff = nil
	if hurt then
		Run(3)
		local up, down = Hover(3)
		Check(Near(up.low, 1) and Near(down.low, 1), "...and hurt, no dip as the mouse comes and goes", Say(up) .. " / " .. Say(down))
	end
	if not hurt then Check(Near(took[1], took[2], 0.1) and took[1] > 0.3, "...as fast with the ease as without", took[1] .. " " .. took[2]) end
end
-- (The Fade in time the game test left at 6 s: the mouse waits 6 s too.)
Share(0, 0)
Health(1)
db.fadeInTime = 6
Run(6)
local slow = Hover(8)
Check(slow.took > 5, "Fade in time at 6 s: a mouseover takes 6 s", Say(slow))
db.fadeInTime = 0.5
ns.IsEntryHovered, ns.MouseFocus, ns.CursorPosition = realHovered, realFocus, realCursor
db.hoverGroups = {}
Share(1, 0.95)
Run(6)

-- The addon hides its own frame (alpha 0: its mouseover or visibility
-- setting): it stays hidden while you're hurt and as your health moves.
if OWN then
	Health(0.5)
	Run(3)
	frame:SetAlpha(0)
	run = Run(3, function(i) if i % 20 == 1 then Health(0.5 + i / 1000) end end)
	Check(Near(math.max(unpack(run.list)), 0), "the addon hid its frame: it stays hidden", Say(run))
	frame:SetAlpha(1)
	run = Run(3)
	Check(Near(run.last, 1), "...and shows it again: up", Say(run))
	Health(1)
	Run(3)
end

-- Health and mana both secret (a player's report 2026-12-19: the frame went
-- at full health, then came back for low mana): either one under its share
-- keeps it up, at every frame.
powerType = 0
ns.SetKeepUp(function(k, v) db[k] = v end, "prPowerPlayer", 1, 0.9, 0.9)
Share(1, 0.99)
local function Mana(value)
	mana = value
	wow.Fire("UNIT_POWER_UPDATE", "player", "MANA")
end
Health(0.6)
Mana(0.2)
Run(5)
-- Eating and drinking: a tick of each every 2 s, health full first.
run = Run(12, function(i)
	if i % 120 == 1 then
		Health(math.min(1, health + 0.1))
		Mana(math.min(0.8, mana + 0.05))
	end
end)
Check(health == 1 and Near(run.low, 1), "health full, mana under its share: stays up", Say(run))
run = Run(5)
Check(Near(run.low, 1), "...and with both at rest", Say(run))
Mana(1)
run = Run(3)
Check(Near(run.last, 0) and run.jump < 0.04 and Near(run.took, 1.5, 0.15), "mana back too: fades out over 1.5 s", Say(run))
Health(0.5)
run = Run(3)
Check(Near(run.last, 1) and run.jump < 0.08, "hurt with full mana: up", Say(run))
Health(1)
Mana(0.5)
run = Run(3)
Check(Near(run.low, 1), "health full as mana drops: no dip", Say(run))
ns.secretEaseOff = "test"
run = Run(3)
Check(Near(run.low, 1), "with the ease off: the higher of the two as well", Say(run))
ns.secretEaseOff = nil
Mana(1)
Run(3)
powerType = 1
ns.SetKeepUp(function(k, v) db[k] = v end, "prPowerPlayer", 0, 0, 0)
Share(1, 0.95)
Run(6)

if STEPS and not BROKEN then Check(secretSteps > 50, "fades under secret health went on in the steps", secretSteps) end
-- Its garbage while it fades (real numbers stand for secrets: the stand-in
-- secret is a table, the game's isn't).
Check(ns.secretEaseOff == nil, "never refused", ns.secretEaseOff)

-- The old way (refused by the game, too): the snap, so this test can see one.
ns.secretEaseOff = "test"
Health(0.5)
Run(3)
Health(1)
run = Run(3)
Check(run.jump > 0.9 and Near(run.last, 0), "with the ease off: the old snap, no error", Say(run))

-- The game test's steps (/cine debug hrtest 5 6) run to DONE here too.
ns.secretEaseOff = nil
-- luacheck: push ignore 111 112 113 121 122
local timers = {}
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, at = now + every, fn = fn }
	t.Cancel = function() t.cancelled = true end
	timers[#timers + 1] = t
	return t
end
Screenshot = function() end
debugprofilestop = function() return 0 end
-- luacheck: pop
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.lastCinematic = true
ns.noRealLayout = true
frame.IsVisible = function() return true end
health = 1
db.prHealthPlayer, db.prHealthPlayerCalm, db.prHealthPlayerAlways = 0, 0, 0
ns.HandleSlash("debug hrtest 5 6")
local function Done()
	local log = CinematicDB.hrtestTestLog
	for i = #(log or {}), 1, -1 do if log[i]:find("DONE", 1, true) then return log[i] end end
end
for i = 1, 60 * 200 do
	Frame(true, i % 4 == 1)
	ns.lastCinematic = true
	for k = #timers, 1, -1 do
		local t = timers[k]
		if t.cancelled then table.remove(timers, k)
		elseif t.at <= now then
			if t.every then t.at = now + t.every else table.remove(timers, k) end
			t.fn(t)
		end
	end
	if Done() then break end
end
local fails = 0
for _, line in ipairs(CinematicDB.hrtestTestLog or {}) do
	if line:find("FAIL ", 1, true) or line:find("SKIP ", 1, true) then fails = fails + 1 print("  " .. line) end
end
Check(Done() ~= nil and fails == 0, "the game test's steps 5 and 6 run clean here", Done())

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
