-- /cine debug npcnames: one run on guards' names flashing up as you turn
-- (2026-11-18, Stormwind: a Stormwind City Patroller's name up one moment,
-- gone the next; no title, so the Service NPCs row shouldn't keep it). In a
-- city among guards, CineMode on (the test turns it on), no target.
--
-- A kit test (Dev/TestKit.lua). Steps:
--   1 ready       8 s to stand close to NPCs whose names show, then hands off
--   2 still       hands off, the camera doesn't move: the baseline
--   3 turn left   hands off, the camera turns left by itself
--   4 turn right  the same, turning right
--   5 fast left   turning left, fast
--   6 fast right  turning right, fast
--   7 play        hands on: play among NPCs and mobs, fight one (stray names, below)
--   8 pool        stand close to an NPC whose name shows, then hands off: the camera
--                 turns away, CineMode off, turns back; old plate removal, then the fix
-- Every frame, each NPC plate (not players): whether its name shows, as
-- Effects works it out (/cine debug names' line: its alphas) and as drawn
-- (the plate's and our name text's alpha). Each time a name with no Service
-- NPCs match comes up (a flash), the log gets the unit, how long the plate
-- had been up, soft target / mouseover / target, the full reason line, and
-- how long it stayed; the game's UnitName* settings at the start and each
-- time one changes; a screenshot every 3 sec while turning. Two verdicts per
-- step: flashes (PASS with none, else FAIL with the units and reasons) and
-- drops (below; no name drawn the whole step: a SKIP). A fight: the step
-- SKIPs. CineMode as it was at the end. Into CinematicDB.npcNamesLog. Dev
-- copy only (CinematicDev.toc).
-- Also the other way round (2026-11-18, vendors' names at a camp gone for a
-- split second as you turn fast): a name that was drawn and isn't any more
-- while its plate stays (a DROP: logged with what's drawn, the reason line,
-- asleep / waiting to wake, Service NPCs match, how many frames it lasted),
-- a plate that comes and takes frames to draw its name (LATE: the same), and
-- each drawn name's plate going and coming back (its unit out of view and
-- back: how long it was gone). One-frame drops may be this sampler running
-- before Cinematic draws that frame: the frame count says.
-- Step 7, play (2026-11-30, Discord: a copy of a unit's own name, or another
-- unit's, in its name-only color UNDER an enemy plate's bar; the user saw
-- one on a Greater Tarantula): hands on, 90 s of playing as usual among
-- friendly NPCs and hostile mobs, one of them fought. Every frame, on every
-- plate (players too), anything of ours drawn on its name (our text, its swap
-- copy, its health fill) while the plate isn't showing its name alone is a
-- STRAY: logged with the plate's state (ns.PlateNameOurs) and its trail, the
-- last things its name went through (PlateParts' and PlateSleep's
-- ns.plateNameTrail: shares, applies and why one was skipped, our text shown
-- or hidden, plate added or removed, sleeping, waking, words redrawn). The
-- step ends 5 s after the first stray. Strays are checked in every step.
local _, ns = ...

local SETUP, STEP, SHOT_EVERY = 8, 12, 3 -- seconds
local PLAY, TRAIL = 90, 30 -- seconds of the play step; entries kept per plate's trail
local FAST = 2 -- of the camera's yaw speed (as FriendPlatesTest's)
local NAME_CVARS = { "UnitNameNPC", "UnitNameFriendlySpecialNPCName", "UnitNameInteractiveNPC",
	"UnitNameNonCombatCreatureName", "UnitNameHostleNPC", "UnitNameForceHideMinus", "nameplateShowFriendlyNPCs",
	"nameplateShowAll", "nameplateShowOnlyNames", "SoftTargetInteract", "SoftTargetFriend" }
local STEPS = {
	{ key = "still", say = "don't move: the camera stays still" },
	{ key = "turn left", turn = "left", say = "the camera turns LEFT by itself" },
	{ key = "turn right", turn = "right", say = "the camera turns RIGHT by itself" },
	{ key = "fast left", turn = "left", speed = FAST * 2, say = "the camera turns LEFT, FAST" },
	{ key = "fast right", turn = "right", speed = FAST * 2, say = "the camera turns RIGHT, FAST" },
}

local run -- { kit, step, cvars, open, drop, late, shown, goneAt } while a run goes

local function Say(text)
	if run and run.kit then run.kit:Log(text) end
end
local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end
local function Ask(fn, ...)
	local ok, value = pcall(fn, ...)
	return ok and Plain(value) or nil
end

-- Each plate's trail while a run goes: [plate] = { { at, what, times }, ... },
-- the newest last, a repeat counted on the one before it ([false]: plate
-- events with no plate found).
local trails = {}
local function Trail(plate, what)
	local key = plate or false
	local list = trails[key]
	if not list then
		list = {}
		trails[key] = list
	end
	local last = list[#list]
	if last and last.what == what then
		last.times, last.at = last.times + 1, GetTime()
		return
	end
	list[#list + 1] = { at = GetTime(), what = what, times = 1 }
	if #list > TRAIL then table.remove(list, 1) end
end
local function SayTrail(plate)
	local list = trails[plate or false]
	if not list then return Say("    trail: nothing recorded") end
	local now = GetTime()
	Say(("    trail, oldest first (%d):"):format(#list))
	for _, entry in ipairs(list) do
		Say(("      -%.2f s %s%s"):format(now - entry.at, entry.what, entry.times > 1 and (" x" .. entry.times) or ""))
	end
end

local turning
local function Turn(way, speed)
	if turning then
		pcall(turning == "left" and MoveViewLeftStop or MoveViewRightStop)
		turning = nil
	end
	if way then
		turning = way
		pcall(way == "left" and MoveViewLeftStart or MoveViewRightStart, speed or FAST)
	end
end

-- When each plate got its unit (its age at a flash).
local addedAt = {}
local events = CreateFrame("Frame")
events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
events:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
events:SetScript("OnEvent", function(_, event, unit)
	local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, unit)
	if plate then addedAt[plate] = event == "NAME_PLATE_UNIT_ADDED" and GetTime() or nil end
	-- (Step 8: whether the plate still had its unit frame as this ran; the
	-- game gives it back to its pool on removal, Blizzard_NamePlateBase.)
	if run and plate then
		local key = event == "NAME_PLATE_UNIT_REMOVED" and "removed" or "added"
		run[key] = (run[key] or 0) + 1
		if not plate.UnitFrame then run[key .. "NoFrame"] = (run[key .. "NoFrame"] or 0) + 1 end
	end
	if not (run and run.open and plate) then return end
	local now = GetTime()
	local guid = Ask(UnitGUID, unit)
	local who = ("%s [%s]"):format(tostring(Ask(UnitName, unit)), unit)
	if event == "NAME_PLATE_UNIT_REMOVED" then
		if run.open[plate] then
			local flash = run.open[plate]
			Say(("  flash over (plate removed): %s, up %.2f s"):format(flash.who, now - flash.at))
			run.open[plate] = nil
		end
		local drop = run.drop[plate]
		if drop then
			Say(("  drop over (plate removed): %s, blank %.3f s, %d frames"):format(drop.who, now - drop.at,
				drop.frames))
			run.drop[plate] = nil
		end
		if run.shown[plate] then
			if run.step then run.step.gone = run.step.gone + 1 end
			-- (Kept for its return by PlateParts? Its handler may run after this one.)
			local near = ns.plateSightNear
			local okSight, sightLine = pcall(ns.DescribePlateSight, plate)
			Say(("    as it went: kept for return %s; %s"):format(
				tostring(guid and near and near.left and near.left[guid] and true or false),
				okSight and tostring(sightLine) or "sight unreadable"))
			if guid then run.goneAt[guid] = now end
			Say(("  plate gone: %s (name was drawn), plate up %s s"):format(who,
				addedAt[plate] and ("%.2f"):format(now - addedAt[plate]) or "?"))
		end
		run.shown[plate], run.late[plate] = nil, nil
	else
		run.shown[plate], run.drop[plate] = nil, nil
		run.late[plate] = { who = who, at = now, frames = 0 }
		local goneAt = guid and run.goneAt[guid]
		if goneAt then
			run.goneAt[guid] = nil
			-- (Whether PlateParts skipped the sight wait for it: plateSightNear.back.)
			local near = ns.plateSightNear
			Say(("  plate back: %s after %.2f s gone; sight wait skipped %s"):format(who, now - goneAt,
				tostring(near and near.back and near.back[plate] or false)))
		end
	end
end)

local function CVarLine()
	local parts = {}
	for _, cvar in ipairs(NAME_CVARS) do parts[#parts + 1] = cvar .. "=" .. tostring(GetCVar(cvar)) end
	return table.concat(parts, " ")
end

local function Alpha(region)
	if not region then return nil end
	local ok, alpha = pcall(region.GetEffectiveAlpha or region.GetAlpha, region)
	return ok and Plain(alpha) or nil
end

-- One plate now: nil for players and plates without a unit; else whether
-- its name shows (worked out, drawn), whether Service NPCs matches it, its
-- reason line and what's drawn.
local function Look(plate)
	local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
	if not unit then return nil end
	local guid = Ask(UnitGUID, unit)
	if type(guid) == "string" and guid:find("^Player%-") then return nil end
	local okLine, line = pcall(ns.DescribePlateNameKept, unit, plate)
	line = okLine and type(line) == "string" and line or ("unreadable: " .. tostring(line))
	local alpha, _, name = line:match("alphas=([%d%.%-]+)/([%d%.%-]+)/([%d%.%-]+)")
	alpha, name = tonumber(alpha) or 0, tonumber(name) or 0
	local asleep = ns.PlateAsleep and ns.PlateAsleep(plate) or false
	local waking = ns.plateSleep and ns.plateSleep.pending[plate] and true or false
	local worked = alpha > 0.05 and name > 0.05 and not asleep
	-- (As drawn: our name text where we draw it, else the game's.)
	local ours = ns.PlateNameText and ns.PlateNameText(plate)
	local text = ours or (plate.UnitFrame and plate.UnitFrame.name)
	local textShown = text and Ask(text.IsVisible, text) or false
	-- (And the second line: a vendor's title shows there with its name faded,
	-- Service NPCs' Titles only. PlateGuild.lua.)
	local line2 = ns.PlateLine2Text and ns.PlateLine2Text(plate)
	local line2Shown = line2 and Ask(line2.IsVisible, line2) or false
	local plateShown = Ask(plate.IsVisible, plate)
	local drawn = plateShown and ((textShown and (Alpha(text) or 0) > 0.05)
		or (line2Shown and (Alpha(line2) or 0) > 0.05)) or false
	local okMatch, match = pcall(ns.PlateServiceMatch, plate, unit)
	local okSight, sightLine = pcall(ns.DescribePlateSight, plate)
	sightLine = okSight and tostring(sightLine) or "sight unreadable"
	return {
		unit = unit, worked = worked, drawn = drawn and true or false, match = okMatch and match and true or false,
		who = ("%s [%s]"):format(tostring(Ask(UnitName, unit)), unit), line = line,
		drawnLine = ("drawn: plate alpha %s visible %s, %s text visible %s alpha %s, line 2 %s alpha %s, asleep %s"
			.. ", waiting to wake %s, Service NPCs match %s"):format(
			tostring(Alpha(plate)), tostring(plateShown), ours and "our" or "game",
			tostring(textShown), tostring(Alpha(text)), line2 and ("visible " .. tostring(line2Shown)) or "none",
			tostring(line2 and Alpha(line2)), tostring(asleep), tostring(waking),
			tostring(okMatch and match and true or false)) .. "; " .. sightLine,
		tags = ("soft interact %s, soft friend %s, mouseover %s, target %s"):format(
			tostring(Ask(UnitIsUnit, unit, "softinteract")), tostring(Ask(UnitIsUnit, unit, "softfriend")),
			tostring(Ask(UnitIsUnit, unit, "mouseover")), tostring(Ask(UnitIsUnit, unit, "target"))),
	}
end

-- Per frame while a step runs.
local sampler = CreateFrame("Frame")
sampler:Hide()
ns.SetOnUpdate(sampler, function()
	if not (run and run.open) then return end
	local now = GetTime()
	local cvars = CVarLine()
	if cvars ~= run.cvars then
		Say("  name settings changed: " .. cvars)
		run.cvars = cvars
	end
	local step = run.step
	if not step then return end
	local drawnNow, npcs = 0, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		-- (A stray: ours drawn on a plate not showing its name alone.)
		local okOurs, ours = pcall(ns.PlateNameOurs, plate)
		if not okOurs then
			if not run.oursError then
				run.oursError = true
				Say("  stray check error: " .. tostring(ours))
			end
			ours = nil
		end
		local stray = ours and not ours.nameOnly
		local strayWas = run.stray[plate]
		if stray and not strayWas then
			step.strays = step.strays + 1
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			local who = ("%s [%s]"):format(tostring(unit and Ask(UnitName, unit)), tostring(unit))
			step.strayWho[who] = (step.strayWho[who] or 0) + 1
			run.stray[plate] = { who = who, at = now }
			run.caught = run.caught or now
			Say(("  STRAY %s: reaction %s, in a fight %s, plate up %s s; %s"):format(who,
				tostring(unit and Ask(UnitReaction, unit, "player")), tostring(InCombatLockdown()),
				addedAt[plate] and ("%.2f"):format(now - addedAt[plate]) or "?",
				unit and ("target %s, mouseover %s, soft enemy %s"):format(tostring(Ask(UnitIsUnit, unit, "target")),
					tostring(Ask(UnitIsUnit, unit, "mouseover")), tostring(Ask(UnitIsUnit, unit, "softenemy"))) or ""))
			Say("    " .. ours.line)
			local okText, textLine = pcall(ns.DescribePlateNameText, plate)
			Say("    " .. (okText and tostring(textLine) or "text unreadable"))
			SayTrail(plate)
			-- (Its screenshot: the step's own r:Shot, which puts the box back.)
		elseif strayWas and not stray then
			Say(("  stray over: %s, up %.2f s"):format(strayWas.who, now - strayWas.at))
			SayTrail(plate)
			run.stray[plate] = nil
		end
		-- (Playing: strays only, no flash or drop checks, whose own screenshots hide the box.)
		local look = not step.play and Look(plate) or nil
		if look then
			npcs = npcs + 1
			if look.drawn then drawnNow = drawnNow + 1 end
		end
		local bad = look and not look.match and (look.worked or look.drawn)
		local open = run.open[plate]
		if bad and not open then
			step.flashes = step.flashes + 1
			step.who[look.who] = (step.who[look.who] or 0) + 1
			run.open[plate] = { who = look.who, at = now }
			local age = addedAt[plate] and ("%.2f"):format(now - addedAt[plate]) or "?"
			Say(("  FLASH %s: worked out %s, drawn %s, plate up %s s; %s"):format(look.who, tostring(look.worked),
				tostring(look.drawn), age, look.tags))
			Say("    " .. look.drawnLine)
			Say("    " .. look.line)
			if not step.shot then
				step.shot = true
				ns.PadTestBoxHide()
				pcall(function() Screenshot() end)
				Say(("    screenshot (first flash) at %s"):format(date("%m%d%y_%H%M%S")))
			end
		elseif open and not bad then
			Say(("  flash over: %s, up %.2f s%s"):format(open.who, now - open.at,
				look and look.match and " (now matched Service NPCs)" or ""))
			run.open[plate] = nil
		end
		-- (The other way: a name drawn that goes, its plate staying.)
		if look then
			local drop, late = run.drop[plate], run.late[plate]
			if look.drawn then
				if drop then
					Say(("  drop over: %s, blank %.3f s, %d frames"):format(drop.who, now - drop.at, drop.frames))
					run.drop[plate] = nil
				end
				if late then
					if late.frames > 0 then
						step.late = step.late + 1
						step.lateWho[look.who] = (step.lateWho[look.who] or 0) + 1
						Say(("  LATE %s: plate came, name blank %.3f s, %d frames; first blank frame:"):format(
							look.who, now - late.at, late.frames))
						Say("    " .. late.drawnLine)
						Say("    " .. late.line)
					end
					run.late[plate] = nil
				end
				run.shown[plate] = true
			elseif drop then
				drop.frames = drop.frames + 1
			elseif run.shown[plate] then
				step.drops = step.drops + 1
				step.dropWho[look.who] = (step.dropWho[look.who] or 0) + 1
				run.drop[plate] = { who = look.who, at = now, frames = 1 }
				Say(("  DROP %s: name was drawn, now not; worked out %s, plate up %s s; %s"):format(look.who,
					tostring(look.worked), addedAt[plate] and ("%.2f"):format(now - addedAt[plate]) or "?", look.tags))
				Say("    " .. look.drawnLine)
				Say("    " .. look.line)
			elseif late and now - late.at > 1 then
				if look.match then
					-- (A Service NPCs name still not drawn a second after its plate came.)
					Say(("  NEVER DRAWN %s: matched Service NPCs, plate up 1 s, name blank"):format(look.who))
					Say("    " .. look.drawnLine)
					Say("    " .. look.line)
					step.late = step.late + 1
					step.lateWho[look.who] = (step.lateWho[look.who] or 0) + 1
				end
				run.late[plate] = nil -- (a name not meant to show: not late)
			elseif late then
				late.frames = late.frames + 1
				if late.frames == 1 then late.drawnLine, late.line = look.drawnLine, look.line end
			end
		end
	end
	step.frames = step.frames + 1
	step.drawnSum = step.drawnSum + drawnNow
	step.npcSum = step.npcSum + npcs
	step.drawnMax = math.max(step.drawnMax, drawnNow)
	step.drawnMin = math.min(step.drawnMin, drawnNow)
	if drawnNow == 0 and npcs > 0 then step.noneFrames = step.noneFrames + 1 end
end)

-- Every NPC plate as it is now, one line each (at each step's start and end).
local function Dump(label)
	local n = 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local look = Look(plate)
		if look then
			n = n + 1
			Say(("  %s %s: drawn %s, worked out %s; %s"):format(label, look.who, tostring(look.drawn),
				tostring(look.worked), look.drawnLine))
			Say("      " .. look.line)
		end
	end
	if n == 0 then Say(("  %s: no NPC plates up"):format(label)) end
end

local function EndStep()
	local step = run.step
	if not step then return end
	Turn(nil)
	Dump("at end")
	local frames = math.max(step.frames, 1)
	Say(("  names drawn per frame: avg %.1f of %.1f NPC plates, min %d, max %d; %d of %d frames with NPC plates up"
		.. " but no name drawn"):format(step.drawnSum / frames, step.npcSum / frames,
		step.frames > 0 and step.drawnMin or 0, step.drawnMax, step.noneFrames, step.frames))
	for plate, open in pairs(run.open) do
		Say(("  flash still up at the step's end: %s, %.2f s"):format(open.who, GetTime() - open.at))
		run.open[plate] = nil
	end
	for plate, drop in pairs(run.drop) do
		Say(("  drop still on at the step's end: %s, %.3f s, %d frames"):format(drop.who, GetTime() - drop.at,
			drop.frames))
		run.drop[plate] = nil
	end
	for plate, stray in pairs(run.stray) do
		Say(("  stray still up at the step's end: %s, %.2f s"):format(stray.who, GetTime() - stray.at))
		run.stray[plate] = nil
	end
	local function List(who)
		local list = {}
		for name, count in pairs(who) do list[#list + 1] = ("%s x%d"):format(name, count) end
		return table.concat(list, ", ")
	end
	local r = run.kit
	if step.noVerdict then
		-- (Step 8's halves: it gives its own verdicts.)
		run.step = nil
		return
	end
	if step.strays == 0 then
		r:Pass(("%s strays: nothing of ours drawn on a plate not showing its name alone"):format(step.key))
	else
		r:Fail(("%s strays: %d: %s"):format(step.key, step.strays, List(step.strayWho)))
	end
	if step.play then
		-- (Playing, fights and all: only strays count.)
		run.step = nil
		return
	end
	if step.flashes == 0 then
		r:Pass(("%s flashes: no NPC name without a Service NPCs match came up"):format(step.key))
	else
		r:Fail(("%s flashes: %d: %s"):format(step.key, step.flashes, List(step.who)))
	end
	if step.drawnMax == 0 then
		r:Skip(("NO DATA %s drops: no NPC name was drawn the whole step (as the recorder reads it), so none could"
			.. " drop; compare the screenshots"):format(step.key))
	elseif step.drops + step.late == 0 then
		r:Pass(("%s drops: no drawn name went blank, no plate came blank (%d drawn plates went and came)")
			:format(step.key, step.gone))
	else
		r:Fail(("%s drops: %d drops (%s), %d late (%s); %d drawn plates went and came"):format(step.key,
			step.drops, List(step.dropWho), step.late, List(step.lateWho), step.gone))
	end
	run.step = nil
end

local function Stop()
	if run and run.step then pcall(EndStep) end
	sampler:Hide()
	Turn(nil)
	run = nil
	ns.plateNameTrail = nil
	ns.plateGoneFrameOld = nil -- (step 8's old way, never left on)
	wipe(trails)
end

local function CineOn(on)
	if (ns.lastCinematic and true or false) ~= on and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
end

-- The run's state, made at the first step that runs (step numbers: any).
local function Ensure(r)
	if not run then
		run = { open = {}, cvars = CVarLine(), drop = {}, late = {}, shown = {}, goneAt = {}, stray = {} }
		ns.plateNameTrail = Trail -- (every plate's name's trail: see Trail)
		r:Log(("CineMode %s, plates up %d, Service NPCs show %s"):format(tostring(ns.lastCinematic),
			#(C_NamePlate.GetNamePlates() or {}), tostring(ns.db.nameServiceShow)))
		r:Log("name settings: " .. run.cvars)
		r:Log(("return fix loaded: %s"):format(tostring(ns.plateSightNear and ns.plateSightNear.back ~= nil or false)))
	end
	run.kit = r
	return run
end

local function Ready(r)
	if InCombatLockdown() then
		r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
	end
	r:Keep("cine", ns.lastCinematic and true or false)
	CineOn(true)
	Ensure(r)
	r:Prompt("Stand CLOSE to NPCs whose names show (vendors, names up now), out of a fight, NO target. "
		.. "Then let go of the mouse and keys: the camera turns by itself.", nil, SETUP)
	r:Sleep(SETUP)
end

local function NewStep(key)
	return { key = key, at = GetTime(), flashes = 0, who = {}, drops = 0,
		dropWho = {}, late = 0, lateWho = {}, gone = 0, frames = 0, drawnSum = 0, npcSum = 0, drawnMax = 0,
		drawnMin = math.huge, noneFrames = 0, strays = 0, strayWho = {} }
end

local function SpecStep(index, spec)
	return function(r)
		if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
		r:Keep("cine", ns.lastCinematic and true or false)
		CineOn(true)
		Ensure(r)
		run.step = NewStep(spec.key)
		r:Log(("CineMode %s, target %s, plates up %d"):format(tostring(ns.lastCinematic),
			tostring(Ask(UnitExists, "target") or false), #(C_NamePlate.GetNamePlates() or {})))
		Dump("at start")
		sampler:Show()
		Turn(spec.turn, spec.speed)
		r:Prompt(("%d/%d, hands off: %s"):format(index, #STEPS, spec.say), "Recording.", STEP, nil, true)
		-- (A screenshot every SHOT_EVERY s while it records.)
		local at = GetTime()
		while GetTime() - at < STEP - SHOT_EVERY do
			r:Sleep(math.max(0.1, SHOT_EVERY - 2.7))
			r:Shot(spec.key)
		end
		r:Sleep(math.max(0.1, STEP - (GetTime() - at)))
		local fight = InCombatLockdown()
		EndStep()
		sampler:Hide()
		if fight then r:Log("a fight started in this step: read its verdicts loosely") end
	end
end

-- Step 7: play as usual, fights and all; strays only (see the top).
local function Play(r)
	r:Keep("cine", ns.lastCinematic and true or false)
	CineOn(true)
	Ensure(r)
	run.caught = nil
	run.step = NewStep("play")
	run.step.play = true
	r:Log(("CineMode %s, in a fight %s, plates up %d, Nameplate Style names %s"):format(tostring(ns.lastCinematic),
		tostring(InCombatLockdown()), #(C_NamePlate.GetNamePlates() or {}),
		tostring(ns.Setting("plateNameStyle"))))
	sampler:Show()
	r:Prompt("Play as usual: walk among friendly NPCs (names showing) and hostile mobs, then target a hostile mob "
		.. "and fight it till it dies. A name under a plate's bar is what this looks for: it stops 5 s after one.",
		"Recording.", PLAY)
	local at = GetTime()
	local shot = false
	while GetTime() - at < PLAY and not (run.caught and GetTime() - run.caught >= 5) do
		r:Sleep(0.25)
		if run.caught and not shot then
			shot = true
			r:Shot("stray")
		end
	end
	r:Log(("ended after %.0f s, %s"):format(GetTime() - at, run.caught and "a stray caught" or "no stray caught"))
	EndStep()
	sampler:Hide()
end

-- Step 8: the fix for names left on a pooled unit frame (PlateParts'
-- removal), old way then new. What the bug needs (Tools/offline/platepool.lua):
-- our name text drawn on a plate showing its name alone (CineMode, close to
-- an NPC whose name shows), that plate going (the camera turns away: its unit
-- frame back to the game's pool, ours left on it the old way), then plates
-- coming with nothing faded (CineMode off: no plate laid out as it comes),
-- one of them given that frame (the camera turns back). Each half: the test
-- waits for a name of ours, then does the rest itself.
local AWAY, BACK = 6, 6 -- seconds turning away at most, and back
-- The plates with our name text drawn on them, showing their names alone (nil: none).
local function NamesDrawn()
	local found
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local okOurs, ours = pcall(ns.PlateNameOurs, plate)
		if okOurs and ours and ours.nameOnly then
			found = found or {}
			found[#found + 1] = plate
		end
	end
	return found
end
local function PoolHalf(r, old, label)
	ns.plateGoneFrameOld = old or nil
	CineOn(true)
	local drawn = NamesDrawn()
	if not drawn then
		drawn = r:WaitFor(("%s: stand CLOSE (a few steps) to a vendor or other NPC whose name shows over its head, "
			.. "out of a fight, no target. It goes on by itself once a name shows."):format(label),
			{ check = NamesDrawn })
	end
	r:Log(("%s: %d names of ours drawn on plates showing their name alone"):format(label, #drawn))
	run.removed, run.removedNoFrame, run.added, run.addedNoFrame = 0, 0, 0, 0
	run.step = NewStep(label)
	run.step.play, run.step.noVerdict = true, true
	sampler:Show()
	r:Prompt(("Hands off (%s): the camera turns away, CineMode goes off, the camera turns back."):format(label),
		"Recording.", AWAY + 2 + BACK + 1, nil, true)
	-- (Away till no name of ours shows on a plate that's up.)
	Turn("left", FAST * 2)
	local at = GetTime()
	while GetTime() - at < AWAY and NamesDrawn() do r:Sleep(0.1) end
	Turn(nil)
	local gone = not NamesDrawn()
	r:Log(("%s: turned away %.1f s, the named plates gone %s; plates removed %d (no unit frame left at the test's"
		.. " handler %d)"):format(label, GetTime() - at, tostring(gone), run.removed, run.removedNoFrame))
	-- (Nothing faded: CineMode off, its fades and the keeper's sweep done.)
	CineOn(false)
	r:Sleep(2)
	Turn("right", FAST * 2)
	r:Sleep(BACK / 2)
	r:Shot(label)
	r:Sleep(BACK / 2)
	Turn(nil)
	r:Sleep(1)
	CineOn(true)
	local strays, who = run.step.strays, run.step.strayWho
	local list = {}
	for name, count in pairs(who) do list[#list + 1] = ("%s x%d"):format(name, count) end
	r:Log(("%s: %d strays (%s); plates removed %d, with no unit frame left as the test saw it %d; added %d, no frame %d")
		:format(label, strays, table.concat(list, ", "), run.removed, run.removedNoFrame, run.added, run.addedNoFrame))
	EndStep()
	sampler:Hide()
	ns.plateGoneFrameOld = nil
	return strays, run.removed
end
local function Pool(r)
	if InCombatLockdown() then
		r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
	end
	r:Keep("cine", ns.lastCinematic and true or false)
	CineOn(true)
	Ensure(r)
	local oldStrays, oldRemoved = PoolHalf(r, true, "old way")
	local newStrays, newRemoved = PoolHalf(r, false, "fixed")
	if oldRemoved + newRemoved == 0 then
		return r:Skip("NO DATA: no plate came or went while turning; stand closer to NPCs and mobs")
	end
	if oldStrays > 0 then
		r:Pass(("before: the old way left %d names on plates not showing their name alone (the bug)"):format(oldStrays))
	else
		r:Skip(("NO DATA before: the old way left no stray this time (%d plates went), so the fix can't be compared")
			:format(oldRemoved))
	end
	if newStrays == 0 then
		r:Pass(("fixed: no name left on a plate not showing its name alone (%d plates went)"):format(newRemoved))
	else
		r:Fail(("fixed: still %d strays: see the STRAY lines and their trails"):format(newStrays))
	end
end

local steps = { { key = "ready", title = "stand close to NPCs whose names show", seconds = SETUP, run = Ready } }
for index, spec in ipairs(STEPS) do
	steps[#steps + 1] = { key = spec.key:gsub(" ", ""), title = spec.say, seconds = STEP, handsOff = true,
		run = SpecStep(index, spec) }
end
steps[#steps + 1] = { key = "play", title = "play among NPCs and mobs, fight one", seconds = PLAY, run = Play }
steps[#steps + 1] = { key = "pool", title = "stand close to an NPC whose name shows; old way, then fixed",
	seconds = 2 * (AWAY + 2 + BACK + 1), run = Pool }

ns.TestKit.Define({
	name = "npcnames",
	key = "npcNames",
	title = "NPC names",
	about = "NPC names with no Service NPCs match flashing up, or drawn ones dropping, as the camera turns",
	needs = "A city among guards or a camp with vendors, out of a fight, no target",
	cineMode = true, -- (it turns CineMode on itself)
	cvars = NAME_CVARS,
	files = { "Effects.lua", "Plates/PlateParts.lua", "Plates/PlateSleep.lua", "Plates/PlateGuild.lua" },
	putBack = function(extra)
		Stop()
		pcall(MoveViewLeftStop)
		pcall(MoveViewRightStop)
		local was = extra.cine
		if was ~= nil and was ~= "<nil>" and (ns.lastCinematic and true or false) ~= was then
			CineOn(was)
			return "the turning stopped, CineMode " .. (was and "on" or "off") .. " again"
		end
		return "the turning stopped"
	end,
	steps = steps,
})
