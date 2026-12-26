-- /cine debug targetstays: your target with Nameplates > Target > Nameplates on
-- Always, beside EllesmereUI's nameplates and unit frames (B170). Two players
-- say the target still hides, in and out of fights. The plate over its head and
-- the target frame go by two rows (YourTarget, and the HUD's target), so both
-- are watched at once, over 10 s, with the second player's settings:
--   1 calm     an enemy targeted, out of a fight: the plate stays with its row
--              on Always; the target frame hides with nothing ticked on its row,
--              and stays once Always is ticked there
--   2 control  the plate's row off: the same plate hides (or "stays" above
--              proved nothing), and on again: it's back
--   3 fight    Always ticked on both rows before the fight: both stay through it
--              (ticked in a fight, a HUD row counts from its end: Frames.lua, GetCombatShownFrames)
-- Into CinematicDB.targetStaysTestLog. Dev copy only.
local _, ns = ...

local LISTS = { "cineShow", "combatShow", "targetShow", "enemyShow", "friendlyShow", "bgShow", "worldShow",
	"cityShow", "groupShow", "instanceShow" }
-- Your target's ticks, all on in the player's log.
local PLATE_TICKS = { "plateAlwaysYourTarget", "plateCinematicYourTarget", "plateCombatYourTarget",
	"plateCombatPvPYourTarget", "plateGroupYourTarget", "plateInBGsYourTarget", "plateInCitiesYourTarget",
	"plateInInstancesYourTarget", "plateInPvPYourTarget", "plateTargetEnemyYourTarget", "plateTargetFriendlyYourTarget" }
local SETTINGS = { "frameRules", "mouseover", "handleFrames", "handlePlates", "followEnemyPlates", "followFriendlyPlates",
	"followFriendlyNPCs", "stayInCombat", "handlePlateStyle", "plateMarks", "ufStyle", "ufOwn_TARGET", "calmTime",
	"nameAlwaysYourTarget" }
for _, key in ipairs(LISTS) do SETTINGS[#SETTINGS + 1] = key end
for _, key in ipairs(PLATE_TICKS) do SETTINGS[#SETTINGS + 1] = key end
-- The game's two options the player has on: off, they hold the row back.
local CVARS = { "nameplateShowAll", "nameplateShowEnemies" }
local FRAME = "EllesmereUIUnitFrames_Target"
local WATCH = 10 -- (seconds watched)
local SETTLE = 3 -- (a fade in or out is over by then)

-- Your own value: the one saved to come back while CineMode holds it (as Dev/DungeonPlatesTest.lua).
local function Own(cvar)
	local saved = ns.db.savedCVars and ns.db.savedCVars[cvar]
	if saved ~= nil then return tostring(saved) end
	local ok, v = pcall(GetCVar, cvar)
	return ok and v ~= nil and tostring(v) or nil
end
local function SetOwn(cvar, value)
	if ns.db.savedCVars and ns.db.savedCVars[cvar] ~= nil then
		ns.db.savedCVars[cvar] = value
	else
		pcall(SetCVar, cvar, value)
	end
end
local function Wake()
	if ns.plates and ns.plates.seen then ns.plates.seen.at = nil end
	if ns.BumpSettings then ns.BumpSettings() end
end

-- A list with your target's row on or off, the other rows as they are.
local function TargetRow(r, always)
	for _, list in ipairs(LISTS) do
		local copy = {}
		for key, on in pairs(type(ns.db[list]) == "table" and ns.db[list] or {}) do copy[key] = on end
		copy.target = list == "cineShow" and always or false
		r:Set(list, copy)
	end
	Wake()
end
local function PlateRow(r, on)
	for _, key in ipairs(PLATE_TICKS) do r:Set(key, on) end
	Wake()
end

local function TargetPlate()
	local plate = C_NamePlate.GetNamePlateForUnit("target")
	return type(plate) == "table" and ns.Reachable(plate) and plate or nil
end

-- Now: the plate's own share by our fade (0 to 1; nil: no plate), the lowest
-- fade on EllesmereUI's frames on it, how many of those are up, and how strong
-- the strongest is on screen; then the target frame's alpha.
local function Look()
	local Num = ns.TestSteps.Num
	local plate, body, lowest, up, seen = TargetPlate(), nil, 1, 0, 0
	if plate then
		body = Num(ns.PlateBodyLevel("target", plate))
		for _, child in ipairs({ plate:GetChildren() }) do
			if child ~= plate.UnitFrame and not child:GetName() and ns.Reachable(child) and ns.Flag(child:IsVisible()) then
				up = up + 1
				lowest = math.min(lowest, Num(child.cinematicPlateAlpha) or 1)
				seen = math.max(seen, Num(child:GetEffectiveAlpha()) or 0)
			end
		end
	end
	local frame = _G[FRAME]
	local alpha = frame and ns.Flag(frame:IsVisible()) and Num(frame:GetEffectiveAlpha()) or nil
	return body, lowest, up, seen, alpha
end

-- Watches for WATCH seconds, a line in the log whenever something moves.
local function Watch(r, label)
	local sum = { looks = 0, noPlate = 0, noFrame = 0, cineOff = 0, bodyMin = 1, bodyMax = 0, lowMin = 1, seenMin = 1,
		seenMax = 0, upMin = 99, frameMin = 1, frameMax = 0 }
	local start, last = GetTime(), nil
	while GetTime() - start < WATCH do
		local body, lowest, up, seen, alpha = Look()
		sum.looks = sum.looks + 1
		if not ns.lastCinematic then sum.cineOff = sum.cineOff + 1 end
		if body then
			sum.bodyMin, sum.bodyMax = math.min(sum.bodyMin, body), math.max(sum.bodyMax, body)
			sum.lowMin, sum.upMin = math.min(sum.lowMin, lowest), math.min(sum.upMin, up)
			sum.seenMin, sum.seenMax = math.min(sum.seenMin, seen), math.max(sum.seenMax, seen)
		else
			sum.noPlate = sum.noPlate + 1
		end
		if alpha then
			sum.frameMin, sum.frameMax = math.min(sum.frameMin, alpha), math.max(sum.frameMax, alpha)
		else
			sum.noFrame = sum.noFrame + 1
		end
		local line = ("plate body %s, EllesmereUI's parts: %d up, our fade %.1f, on screen %.1f | target frame %s | CineMode %s, fight %s")
			:format(body and ("%.1f"):format(body) or "NO PLATE", up, lowest, seen, alpha and ("%.1f"):format(alpha) or "not up",
				tostring(ns.lastCinematic and true or false), tostring(InCombatLockdown() and true or false))
		if line ~= last then
			r:Log(("%s %.2f s: %s"):format(label, GetTime() - start, line))
			last = line
		end
		r:Sleep(0.1)
	end
	local plate = TargetPlate()
	if plate then r:Log(label .. " why: " .. tostring(ns.DescribePlateNameKept("target", plate))) end
	r:Log(("%s: %d looks, no plate %d, target frame not up or unreadable %d, CineMode off %d; plate body %.2f-%.2f, "
		.. "EllesmereUI parts' fade lowest %.2f, on screen %.2f-%.2f; target frame %.2f-%.2f"):format(label, sum.looks,
		sum.noPlate, sum.noFrame, sum.cineOff, sum.bodyMin, sum.bodyMax, sum.lowMin, sum.seenMin, sum.seenMax,
		sum.frameMin, sum.frameMax))
	return sum
end

local function PlateStayed(r, sum, label)
	if sum.noPlate == sum.looks then return r:Skip(label .. ": the target had no nameplate (too far away?)") end
	r:Verdict(sum.noPlate == 0 and sum.bodyMin > 0.95 and sum.lowMin > 0.95 and sum.upMin > 0 and sum.seenMin > 0.05,
		("%s: the target's nameplate stayed (our share %.2f, EllesmereUI's parts %.2f, on screen from %.2f)"):format(label,
			sum.bodyMin, sum.lowMin, sum.seenMin))
end

local function FrameWent(r, sum, label)
	if sum.noFrame == sum.looks then return r:Skip(label .. ": EllesmereUI's target frame was never readable") end
	r:Verdict(sum.frameMax < 0.05, ("%s: nothing ticked on the Target row, the target frame hides (%.2f at most)"):format(label,
		sum.frameMax))
end
local function FrameStayed(r, sum, label)
	r:Verdict(sum.noFrame == 0 and sum.frameMin > 0.95, ("%s: Always ticked on the Target row, the target frame stays (%.2f at least)")
		:format(label, sum.frameMin))
end

-- An enemy targeted with a plate up, so the numbers are about something.
local function Targeted(r)
	return ns.TestSteps.Need(r, "enemyTarget", { ask = "Target an enemy near you and keep it targeted." })
end

local function Setup(r)
	r:Set("handleFrames", true)
	r:Set("handlePlates", true)
	r:Set("followEnemyPlates", true)
	r:Set("followFriendlyPlates", true)
	r:Set("followFriendlyNPCs", true)
	r:Set("stayInCombat", true)
	r:Set("mouseover", false) -- (the mouse on the target frame would hold it up)
	r:Set("frameRules", {})
	-- (The player's own, from their log.)
	r:Set("handlePlateStyle", true)
	r:Set("plateMarks", false)
	r:Set("ufStyle", true)
	r:Set("ufOwn_TARGET", true)
	r:Set("calmTime", 60)
	-- (On, it keeps EllesmereUI's whole plate up with the plate's row off: run q1637.)
	r:Set("nameAlwaysYourTarget", false)
	PlateRow(r, true)
	TargetRow(r, false)
end

-- Both rows' story once: the frame's row empty, then on Always.
local function Both(r, when)
	TargetRow(r, false)
	r:Sleep(SETTLE)
	local first = Watch(r, when .. ", Target row empty")
	if first.cineOff > 0 then r:Fail(("%s: CineMode was off in %d of %d looks"):format(when, first.cineOff, first.looks)) end
	PlateStayed(r, first, when)
	FrameWent(r, first, when)
	r:Shot(when .. ": Target row empty (nameplate up, target frame gone)")
	TargetRow(r, true)
	r:Sleep(SETTLE)
	local second = Watch(r, when .. ", Target row on Always")
	PlateStayed(r, second, when .. " with the Target row on Always")
	FrameStayed(r, second, when)
	r:Shot(when .. ": Target row on Always (both up)")
end

ns.TestKit.Define({
	name = "targetstays",
	key = "targetStaysTest",
	title = "Your target stays up with EllesmereUI",
	about = "Target on Always beside EllesmereUI: its nameplate and its target frame, out of a fight and in one",
	settings = SETTINGS,
	cvars = CVARS,
	files = { "Effects.lua", "Frames.lua", "Plates/FollowGame.lua", "Support/EllesmereUI.lua" },
	cineMode = true,
	gamepad = false,
	addons = { "EllesmereUI", "EllesmereUINameplates", "EllesmereUIUnitFrames" },
	needs = "WoW Forever, open world, one enemy near you that survives about 15 s of fighting",
	context = function()
		return ("yours: nameplateShowAll %s, nameplateShowEnemies %s"):format(tostring(Own(CVARS[1])), tostring(Own(CVARS[2])))
	end,
	setup = function(r)
		for _, cvar in ipairs(CVARS) do
			local v = Own(cvar)
			if v then
				r:Keep("cvar_" .. cvar, v)
				if v ~= "1" then SetOwn(cvar, "1") end
			end
		end
	end,
	putBack = function(extra)
		local said = {}
		for _, cvar in ipairs(CVARS) do
			local v = extra["cvar_" .. cvar]
			if v ~= nil and Own(cvar) ~= v then
				SetOwn(cvar, v)
				said[#said + 1] = cvar .. " " .. tostring(Own(cvar))
			end
		end
		-- (CineMode as it was before the run.)
		if extra.cineWasOn ~= nil and ns.IsCineModeOn() ~= extra.cineWasOn then _G.Cinematic_ToggleCineMode() end
		return #said > 0 and ("put back: " .. table.concat(said, ", ")) or nil
	end,
	steps = {
		{ key = "calm", title = "an enemy targeted, out of a fight",
			proven = "q1637: the plate stayed, the target frame hid with its row empty and stayed on Always", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:AddonReady("EllesmereUI")
			r:Keep("cineWasOn", ns.IsCineModeOn() and true or false)
			Setup(r)
			if not ns.TestSteps.Cine(r, true) then return end
			if not Targeted(r) then return r:Skip("no enemy targeted") end
			Both(r, "calm")
		end },
		{ key = "control", title = "the plate's row off: the same plate hides, then it's back", run = function(r)
			Setup(r)
			if not ns.TestSteps.Cine(r, true) then return end
			if not Targeted(r) then return r:Skip("no enemy targeted") end
			PlateRow(r, false)
			r:Sleep(SETTLE)
			local off = Watch(r, "row off")
			if off.noPlate == off.looks then
				r:Skip("the target had no nameplate")
			else
				r:Verdict(off.bodyMax < 0.05 and off.lowMin < 0.05, ("the row off: the nameplate hides (our share %.2f at most)")
					:format(off.bodyMax))
			end
			PlateRow(r, true)
			r:Sleep(SETTLE)
			PlateStayed(r, Watch(r, "row on again"), "row on again")
		end },
		{ key = "fight", title = "Always on both rows, then a fight: both stay", run = function(r)
			Setup(r)
			if not ns.TestSteps.Cine(r, true) then return end
			if not Targeted(r) then return r:Skip("no enemy targeted") end
			TargetRow(r, true)
			if not ns.TestSteps.Need(r, "fight", { ask = "Hit your target once, then stay in the fight about 15 s." }) then
				return r:Skip("no fight")
			end
			local sum = Watch(r, "fight")
			if not InCombatLockdown() then return r:Skip("the fight ended before the last look: see the lines above for when") end
			PlateStayed(r, sum, "fight")
			FrameStayed(r, sum, "fight")
			r:Shot("fight: Always on both rows (both up)")
		end },
	},
})
