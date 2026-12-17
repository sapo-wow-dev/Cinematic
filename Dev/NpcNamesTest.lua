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
--   9 targetplayer   target an enemy player: their plate as it changes
--   namestyleout     Style left out (Load Style off, no Reload): our names drawn,
--                    not white, title lines, Forever plates held; the page there
--   namestyleload    Style loaded (one Reload if it's left out)
--   namestyle        names on name-only plates with Name Style on, then off; then
--                    target an NPC (the one action) and read its plate off and on
--   markers          near a unit with a raid mark, CineMode on: still, turning
--                    left, right; a mark fading on a plate that stays (below)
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
		hover = Ask(UnitIsUnit, unit, "mouseover") and true or false,
		-- (How much of the name is seen: the video's dim is a name that stays drawn at a fraction of its alpha.)
		nameAlpha = math.max((textShown and Alpha(text) or 0), (line2Shown and Alpha(line2) or 0)),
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
		-- (2026-12-17, q18da / qb42e: a unit under the mouse shows its name by design and drops it when the mouse
		-- leaves: counted apart as "mouseover", never as a flash, drop or late. Within 2 s of the mouse on it.)
		if look and look.hover then run.hoverAt[plate] = now end
		local hovered = look and run.hoverAt[plate] and now - run.hoverAt[plate] < 2
		if look then
			npcs = npcs + 1
			if look.drawn then drawnNow = drawnNow + 1 end
		end
		local bad = look and not look.match and (look.worked or look.drawn)
		local open = run.open[plate]
		if bad and not open then
			if hovered then
				step.hoverFlashes = step.hoverFlashes + 1
			else
				step.flashes = step.flashes + 1
				step.who[look.who] = (step.who[look.who] or 0) + 1
			end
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
		-- (A DIP, 2026-12-17: the video's names dim for an instant and come back, a dip the drawn flag (alpha above
		-- 0.05) never sees. A drawn name that was at 0.9 or more within the last second and is below 0.7 now, until
		-- it is back at 0.9. The plate's own alpha and the reason line are logged with it.)
		if look then
			local seen, dip = look.nameAlpha or 0, run.dip[plate]
			if not look.drawn then
				run.full[plate], run.dip[plate] = nil, nil
			elseif seen >= 0.9 then
				if dip then
					Say(("  dip over: %s, %.3f s, %d frames, lowest %.2f"):format(dip.who, now - dip.at, dip.frames, dip.min))
					run.dip[plate] = nil
				end
				run.full[plate] = now
			elseif dip then
				dip.frames, dip.min = dip.frames + 1, math.min(dip.min, seen)
			elseif seen < 0.7 and run.full[plate] and now - run.full[plate] < 1 then
				step.dips = step.dips + 1
				step.dipWho[look.who] = (step.dipWho[look.who] or 0) + 1
				run.dip[plate] = { who = look.who, at = now, frames = 1, min = seen }
				Say(("  DIP %s: name drawn but at %.2f, was %.2f s ago at 0.9 or more; %s"):format(look.who, seen,
					now - run.full[plate], look.tags))
				Say("    " .. look.drawnLine)
				Say("    " .. look.line)
			end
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
						if hovered then
							step.hoverLate = step.hoverLate + 1
						else
							step.late = step.late + 1
							step.lateWho[look.who] = (step.lateWho[look.who] or 0) + 1
						end
						Say(("  LATE%s %s: plate came, name blank %.3f s, %d frames; first blank frame:"):format(
							hovered and " (mouseover, by design)" or "", look.who, now - late.at, late.frames))
						Say("    " .. late.drawnLine)
						Say("    " .. late.line)
					end
					run.late[plate] = nil
				end
				run.shown[plate] = true
			elseif drop then
				drop.frames = drop.frames + 1
			elseif run.shown[plate] then
				if hovered then
					step.hoverDrops = step.hoverDrops + 1
				else
					step.drops = step.drops + 1
					step.dropWho[look.who] = (step.dropWho[look.who] or 0) + 1
				end
				run.drop[plate] = { who = look.who, at = now, frames = 1 }
				Say(("  DROP%s %s: name was drawn, now not; worked out %s, plate up %s s; %s"):format(
					hovered and " (mouseover, by design)" or "", look.who,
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
		r:Pass(("%s flashes: no NPC name without a Service NPCs match came up (%d more under the mouse, by design)")
			:format(step.key, step.hoverFlashes))
	else
		r:Fail(("%s flashes: %d: %s (%d more under the mouse, by design)"):format(step.key, step.flashes,
			List(step.who), step.hoverFlashes))
	end
	if step.drawnMax > 0 then
		if step.dips == 0 then
			r:Pass(("%s dips: no drawn name fell below 0.7 of its alpha after being at 0.9 or more"):format(step.key))
		else
			r:Fail(("%s dips: %d (%s)"):format(step.key, step.dips, List(step.dipWho)))
		end
	end
	if step.drawnMax == 0 then
		r:Skip(("NO DATA %s drops: no NPC name was drawn the whole step (as the recorder reads it), so none could"
			.. " drop; compare the screenshots"):format(step.key))
	elseif step.drops + step.late == 0 then
		r:Pass(("%s drops: no drawn name went blank, no plate came blank (%d drawn plates went and came; under the "
			.. "mouse, by design: %d drops, %d late)"):format(step.key, step.gone, step.hoverDrops, step.hoverLate))
	else
		r:Fail(("%s drops: %d drops (%s), %d late (%s); %d drawn plates went and came; under the mouse, by design: "
			.. "%d drops, %d late"):format(step.key, step.drops, List(step.dropWho), step.late, List(step.lateWho),
			step.gone, step.hoverDrops, step.hoverLate))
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
	ns.plateTargetNameOld = nil -- (step 9's)
	wipe(trails)
end

local function CineOn(on)
	if (ns.lastCinematic and true or false) ~= on and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
end

-- The run's state, made at the first step that runs (step numbers: any).
local function Ensure(r)
	if not run then
		run = { open = {}, hoverAt = {}, full = {}, dip = {}, cvars = CVarLine(), drop = {}, late = {}, shown = {}, goneAt = {}, stray = {} }
		ns.plateNameTrail = Trail -- (every plate's name's trail: see Trail)
		r:Log(("CineMode %s, plates up %d, Service NPCs show %s"):format(tostring(ns.lastCinematic),
			#(C_NamePlate.GetNamePlates() or {}), tostring(ns.db.nameServiceShow)))
		r:Log("name settings: " .. run.cvars)
		-- (qbef9, 2026-12-17: run on a level 6 mage, 0 plates up, nameplateShowFriendlyNPCs 0 on that character: every
		-- step read NO DATA. The profile is logged, and the ready step fails when no NPC plate is up.)
		r:Log(("profile %s, class %s, level %s"):format(tostring(ns.ActiveProfile and ns.ActiveProfile()),
			tostring(select(2, UnitClass("player"))), tostring(UnitLevel("player"))))
		r:Log(("return fix loaded: %s"):format(tostring(ns.plateSightNear and ns.plateSightNear.back ~= nil or false)))
	end
	run.kit = r
	return run
end

-- (The plate marks Balanced has off and Cinema / Shoulder Cam on: the marksoff step's keys, read by Ready too.)
local MARKS = { "aggroMarkShow", "aggrootherMarkShow", "allIn11MarkShow", "allPast28MarkShow", "allPast40MarkShow",
	"focusMarkShow", "mouseoverMarkShow", "npcMarkShow", "tappedMarkShow", "targetArrowShow", "targetArrowAlways",
	"targetOutOfRangeMarkShow" }

local function Ready(r)
	if InCombatLockdown() then
		r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
	end
	r:Keep("cine", ns.lastCinematic and true or false)
	CineOn(true)
	Ensure(r)
	r:Prompt("Stand CLOSE to NPCs whose names show (vendors, names up now), out of a fight, NO target. "
		.. "Move the mouse cursor to a corner of the screen, off every NPC (q18da: a cursor resting on one made it "
		.. "show its name). Then let go of the mouse and keys: the camera turns by itself.", nil, SETUP)
	r:Sleep(SETUP)
	local npcs = 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit and not Ask(UnitIsPlayer, unit) then npcs = npcs + 1 end
	end
	-- (q18da, 2026-12-17: run on a level 6 mage with 11 of the 12 marks already off: marksoff changed one flag. The
	-- steps marksbase / marksoff / rowsbalanced now set their own values, so any character works; this is the log.)
	local on = {}
	for _, key in ipairs(MARKS) do if ns.db[key] then on[#on + 1] = key end end
	r:Log(("plate marks on at the start: %d of %d, profile %s (marksbase sets them itself)"):format(#on, #MARKS,
		tostring(ns.ActiveProfile and ns.ActiveProfile())))
	-- (q1805, 2026-12-17: asked for the video's camp, ran among other Dun Morogh NPCs and nothing said so. Where the
	-- player stands, and which of the video's camp NPCs have a plate: none up = not the camp.)
	local where = "position unreadable"
	local okPos, x, y = pcall(function()
		local map = C_Map.GetBestMapForUnit("player")
		local pos = map and C_Map.GetPlayerMapPosition(map, "player")
		if pos then return pos:GetXY() end
	end)
	if okPos and x and y then where = ("%.1f, %.1f"):format(x * 100, y * 100) end
	local CAMP = { ["Hegnar Rumbleshot"] = true, ["Angus"] = true, ["Fusilier Middlecamp"] = true,
		["Courtebottes"] = true, ["Fusilier Wheeler"] = true, ["Eclaireur Klemmy"] = true, ["Éclaireur Klemmy"] = true }
	local camp = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local name = unit and Ask(UnitName, unit)
		if name and CAMP[name] then camp[#camp + 1] = name end
	end
	r:Log(("standing at %s, %s / %s; the video's camp NPCs with a plate: %d%s"):format(where,
		tostring(GetZoneText()), tostring(GetSubZoneText()), #camp,
		#camp > 0 and (" (" .. table.concat(camp, ", ") .. ")") or " (NONE: this is not the camp of the video)"))
	r:Verdict(npcs > 0, ("NPC plates up when the steps start: %d (none: nothing below can be read; "
		.. "nameplateShowFriendlyNPCs %s, wrong character or place?)"):format(npcs, tostring(GetCVar("nameplateShowFriendlyNPCs"))))
end

local function NewStep(key)
	return { key = key, at = GetTime(), flashes = 0, who = {}, drops = 0, hoverFlashes = 0, hoverDrops = 0, hoverLate = 0, dips = 0, dipWho = {},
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

-- Step 9, targetplayer (2026-12-05, the user in CineMode with Your target's
-- Nameplates row off: "when targetting a player with a name you can see the
-- name and nameplate in the transition"; a shot of a red name under a bare
-- grey bar, Range Vision's brackets round it). Hands on: target a player,
-- then an NPC, then a player again. For WATCH s after each target change,
-- every frame: the target's plate as drawn (the plate, the game's unit frame,
-- its bar and its name: shown and effective alpha), how Effects works it out
-- (/cine debug names' line), Cinematic's kept alpha on the frame, asleep or
-- waiting to wake. A frame where the game's bar or name is drawn (alpha over
-- 0.05) while Effects works the plate out at 0 is a TARGET FLASH, logged with
-- its trail. Verdict per kind (player, NPC) so the two compare in one run.
local WATCH, TARGETS = 2, 600 -- seconds watched after a target change; seconds for the step
-- (As drawn: a font string or texture has no GetEffectiveAlpha, only its own
-- alpha (SimpleFrameAPIDocumentation: frames only), so its parent's
-- effective alpha times its own. q284b read the game's name at its own 1
-- under a unit frame at 0, a flash that wasn't drawn.)
local function Drawn(region)
	if not region then return false, nil end
	local shown = Ask(region.IsVisible, region) or false
	local alpha = Alpha(region)
	if alpha and not region.GetEffectiveAlpha then
		local parent = Ask(region.GetParent, region)
		alpha = alpha * (parent and Alpha(parent) or 1)
	end
	return shown and (alpha or 0) > 0.05, alpha, shown
end
local function TargetLook(plate, unit)
	local frame = plate.UnitFrame
	local okLine, line = pcall(ns.DescribePlateNameKept, unit, plate)
	line = okLine and type(line) == "string" and line or ("unreadable: " .. tostring(line))
	local worked, body = line:match("alphas=([%d%.%-]+)/([%d%.%-]+)")
	worked, body = tonumber(worked) or 0, tonumber(body) or 1
	local barDrawn, barAlpha, barShown = Drawn(frame and frame.healthBar)
	local nameDrawn, nameAlpha, nameShown = Drawn(frame and frame.name)
	local ours = ns.PlateNameText and ns.PlateNameText(plate)
	local oursDrawn, oursAlpha = Drawn(ours)
	return {
		worked = worked, body = body, bar = barDrawn, name = nameDrawn, ours = oursDrawn, line = line,
		drawnLine = ("plate visible %s alpha %s; unit frame shown %s alpha %s kept %s body %s; game bar shown %s alpha %s;"
			.. " game name shown %s alpha %s; our name %s alpha %s; asleep %s, waiting to wake %s"):format(
			tostring(Ask(plate.IsVisible, plate)), tostring(Alpha(plate)),
			tostring(frame and Ask(frame.IsShown, frame)), tostring(frame and Alpha(frame)),
			tostring(frame and frame.cinematicAlpha), tostring(frame and frame.cinematicBodyAlpha),
			tostring(barShown), tostring(barAlpha), tostring(nameShown), tostring(nameAlpha),
			ours and "there" or "none", tostring(oursAlpha),
			tostring(ns.PlateAsleep and ns.PlateAsleep(plate) or false),
			tostring(ns.plateSleep and ns.plateSleep.pending[plate] and true or false)),
	}
end
local watch -- { at, kind, who, frames, flashFrames, firstFlash, lastLine } after a target change
local watcher = CreateFrame("Frame")
watcher:Hide()
-- Out of a run too (the user, 2026-12-05: enemy players are "a hard test for
-- me to reproduce"): in CineMode, the 2 s after you target a player are
-- recorded the same way into a buffer, and only if a frame flashes is it put
-- in the saved log (category "plates", lines "target flash watch:"), so the
-- next enemy player met while playing is caught. Dev copy only. Cost: nothing
-- but the event until a player is targeted, then one reason line a frame
-- (strings) for 2 s.
local bg -- { lines } while a target is watched out of a run
local function Out(text)
	if run and run.targets then return Say(text) end
	-- (At most 80 lines a target: the saved log keeps a set number of lines.)
	if bg and #bg.lines < 80 then bg.lines[#bg.lines + 1] = text end
end
local function Flush(w)
	if not bg then return end
	if w and w.flashFrames > 0 and ns.Log then
		for _, line in ipairs(bg.lines) do ns.Log("plates", "target flash watch:" .. line) end
	elseif w and ns.Log then
		-- (One line a clean target, so a log with no flash still says what
		-- was watched: the first check log had nothing to tell it by.)
		ns.Log("plates", ("target flash watch: %s clean, %d frames, %d with no plate"):format(w.who, w.frames,
			w.noPlate))
	end
	bg = nil
end
local function WatchTarget()
	local inRun = run and run.targets
	if not inRun and not ns.lastCinematic then return end
	local now = GetTime()
	if watch then -- (the one before, cut short by this change)
		if inRun then run.targets[#run.targets + 1] = watch else Flush(watch) end
	end
	watch = nil
	if not Ask(UnitExists, "target") then return Out("  target cleared") end
	local guid = Ask(UnitGUID, "target")
	local isPlayer = type(guid) == "string" and guid:find("^Player%-") ~= nil
	if not inRun and not isPlayer then return end
	if not inRun then bg = { lines = {} } end
	local kind = isPlayer
		and (Ask(UnitCanAttack, "player", "target") and "enemy player" or "friendly player") or "NPC"
	watch = { at = now, kind = kind, frames = 0, flashFrames = 0, noPlate = 0,
		who = ("%s (%s, reaction %s, can attack %s)"):format(tostring(Ask(UnitName, "target")), kind,
			tostring(Ask(UnitReaction, "target", "player")), tostring(Ask(UnitCanAttack, "player", "target"))) }
	Out(("  TARGET %s: Range Vision foe %s (its answer may come a frame later)"):format(watch.who,
		tostring(ns.RangeTargetOK and ns.RangeTargetOK())))
	local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
	if plate then
		Out(("    plate up %s s before the change"):format(addedAt[plate] and ("%.2f"):format(now - addedAt[plate]) or "?"))
		if inRun then SayTrail(plate) end
	end
	watcher:Show()
end
ns.SetOnUpdate(watcher, function(self)
	local inRun = run and run.targets
	if not (watch and (inRun or bg)) then return self:Hide() end
	local now = GetTime()
	local w = watch
	local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
	w.frames = w.frames + 1
	if not plate then
		w.noPlate = w.noPlate + 1
	else
		local look = TargetLook(plate, "target")
		-- (Hidden, or up for its name alone: the game's bar and name both
		-- never drawn, a name-only plate shows our name. q284b: the game's
		-- name at full alpha for 2 frames on a name-only friendly player
		-- passed, as only a hidden plate counted then.)
		local flash = (look.bar or look.name) and (look.worked <= 0.05 or look.body <= 0.05)
		-- (Our name drawn while the target's Nameplates row shows its plate:
		-- the q2689 hand-off, ours shown at the click and gone 0.6 s later.)
		if look.ours and look.line:find("plateWins=true", 1, true) then
			w.oursFrames = (w.oursFrames or 0) + 1
		end
		if flash then
			w.flashFrames = w.flashFrames + 1
			if not w.firstFlash then
				w.firstFlash = now - w.at
				Out(("  TARGET FLASH %s at +%.3f s (frame %d): the game's bar %s, name %s drawn, worked out %.2f")
					:format(w.who, now - w.at, w.frames, tostring(look.bar), tostring(look.name), look.worked))
				Out("    " .. look.drawnLine)
				Out("    " .. look.line)
				if inRun then SayTrail(plate) end
				if inRun and not run.targetShot then
					run.targetShot = true
					ns.PadTestBoxHide()
					pcall(function() Screenshot() end)
					Say(("    screenshot (first target flash) at %s"):format(date("%m%d%y_%H%M%S")))
				end
			end
		end
		-- (Every frame's state while it changes, up to WATCH s: the transition.)
		local line = look.drawnLine .. " | " .. look.line
		if line ~= w.lastLine then
			w.lastLine = line
			Out(("    +%.3f f%d %s%s"):format(now - w.at, w.frames, flash and "FLASH " or "", look.drawnLine))
			Out("      " .. look.line)
		end
	end
	if now - w.at >= WATCH then
		Out(("  watched %s %.1f s: %d frames, %d with a flash, %d with no plate"):format(w.who, now - w.at, w.frames,
			w.flashFrames, w.noPlate))
		if inRun then run.targets[#run.targets + 1] = w else Flush(w) end
		watch = nil
		self:Hide()
	end
end)
local targetEvents = CreateFrame("Frame")
targetEvents:RegisterEvent("PLAYER_TARGET_CHANGED")
targetEvents:SetScript("OnEvent", WatchTarget)
local function Seen(kind)
	local n = 0
	for _, w in ipairs(run.targets) do if w.kind == kind and w.frames > 0 then n = n + 1 end end
	return n
end
local function TargetPlayer(r)
	if InCombatLockdown() then
		r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
	end
	r:Keep("cine", ns.lastCinematic and true or false)
	CineOn(true)
	Ensure(r)
	run.targets, run.targetShot, watch = {}, nil, nil
	r:Log(("CineMode %s; Your target's Names row level %s; Range Vision on %s, nameplate look %s")
		:format(tostring(ns.lastCinematic), tostring(ns.NameRowLevel and ns.NameRowLevel("YourTarget")),
			tostring(ns.RangeHintOn and ns.RangeHintOn()), tostring(ns.db.rangeLookPlate)))
	-- (Enemy players only for now, the user 2026-12-05: "make it test just
	-- enemy for now". Two targets: the old way (Effects' kind Names rows
	-- holding the name-only look on a target whose plate row wins), then fixed.)
	local halves = {}
	for half, old in ipairs({ true, false }) do
		ns.plateTargetNameOld = old or nil
		local from = #run.targets
		r:WaitFor(("%d/2 (%s): clear your target, then target an ENEMY PLAYER (one you can attack: the red name) "
			.. "whose name shows, and stay on them 2 s. It goes on by itself."):format(half,
			old and "old way" or "fixed"), { seconds = TARGETS, buttons = { "Done" }, check = function()
				return Seen("enemy player") > from and not watch
			end })
		if watch then run.targets[#run.targets + 1] = watch; watch = nil end
		watcher:Hide()
		local ours, n = 0, 0
		for i = from + 1, #run.targets do
			local w = run.targets[i]
			if w.kind == "enemy player" and w.frames > 0 then
				n = n + 1
				ours = ours + (w.oursFrames or 0)
			end
		end
		halves[half] = { n = n, ours = ours }
		r:Log(("%s: %d enemy player target(s), our name drawn in %d frames while the plate row won"):format(
			old and "old way" or "fixed", n, ours))
	end
	ns.plateTargetNameOld = nil
	local before, after = halves[1], halves[2]
	if before.n == 0 then
		r:Skip("NO DATA old way: no enemy player targeted, so the fix can't be compared")
	elseif before.ours > 0 then
		r:Pass(("old way: our name drawn %d frames after the click (the bug)"):format(before.ours))
	else
		r:Skip("NO DATA old way: our name never drawn after the click (no name shown before it, or no plate row)")
	end
	if after.n == 0 then
		r:Skip("NO DATA fixed: no enemy player targeted")
	elseif after.ours == 0 then
		r:Pass(("fixed: our name never drawn after the click while the plate row shows the plate (%d targets)")
			:format(after.n))
	else
		r:Fail(("fixed: our name still drawn %d frames after the click"):format(after.ours))
	end
	for _, kind in ipairs({ "enemy player" }) do
		local seen, flashed, list = 0, 0, {}
		for _, w in ipairs(run.targets) do
			if w.kind == kind and w.frames > 0 then
				seen = seen + 1
				if w.flashFrames > 0 then
					flashed = flashed + 1
					list[#list + 1] = ("%s: %d frames from +%.3f s"):format(w.who, w.flashFrames, w.firstFlash)
				end
			end
		end
		if seen == 0 then
			r:Skip(("NO DATA %s: no %s targeted"):format(kind, kind))
		elseif flashed == 0 then
			r:Pass(("%s targets: the game's bar and name never drawn while worked out hidden (%d targets)")
				:format(kind, seen))
		else
			r:Fail(("%s targets: %d of %d flashed the game's bar or name: %s"):format(kind, flashed, seen,
				table.concat(list, "; ")))
		end
	end
	run.targets = nil
end

-- Steps namestyleload + namestyle (2026-12-06, the user with Style left out:
-- "if i target an npc the name shows which was something i thought we
-- couldnt do before"; audit: does a profile need Name Style on by default?).
-- CineMode on, Style loaded (namestyleload: one Reload if it's left out, put
-- back as you had it at the end), Enable Style on. Every plate showing its
-- name alone is read with Name Style on, then off: whose name is drawn (ours
-- or the game's), its alpha, color and width, the title line, the plate's
-- scale; and the far names hold (Forever: FarWanted, nameplateMinScale). Then
-- ONE real action, Name Style off: target an NPC whose name shows; its plate
-- read off, then on again with the same target.
local NAMESTYLE_SETTLE = 1.5 -- seconds after a switch before reading
local function Alphas(plate, unit)
	local okLine, line = pcall(ns.DescribePlateNameKept, unit, plate)
	local a, body, name = (okLine and type(line) == "string" and line or ""):match(
		"alphas=([%d%.%-]+)/([%d%.%-]+)/([%d%.%-]+)")
	return tonumber(a) or 0, tonumber(body) or 1, tonumber(name) or 0
end
-- Plates showing their name alone now (Effects' alphas: up, body under half,
-- name kept) AND a name drawn on them, ours or the game's. (q9f35: 3 plates
-- worked out kept but faded by the sight check, nothing drawn, read as "name
-- shown by neither": the test's fault, 2 FAILs.)
local function NameOnlyPlates()
	local found = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit then
			local a, body, name = Alphas(plate, unit)
			if a > 0.05 and body < 0.5 and name > 0.05
				and (Drawn(plate.UnitFrame and plate.UnitFrame.name) or Drawn(ns.PlateNameText and ns.PlateNameText(plate))) then
				found[#found + 1] = plate
			end
		end
	end
	return found
end
local function Colour(region)
	if not region then return "-" end
	local ok, red, green, blue = pcall(region.GetTextColor, region)
	if not (ok and Plain(red) and Plain(green) and Plain(blue)) then return "?" end
	return ("%.2f/%.2f/%.2f"):format(red, green, blue)
end
-- One plate's name as drawn: { ours, game, line2 } drawn, and its line.
local function NameRead(plate, unit)
	local frame = plate.UnitFrame
	local ours = ns.PlateNameText and ns.PlateNameText(plate)
	local oursDrawn, oursAlpha = Drawn(ours)
	local gameDrawn, gameAlpha = Drawn(frame and frame.name)
	local line2 = ns.PlateLine2Text and ns.PlateLine2Text(plate)
	local lineDrawn, lineAlpha = Drawn(line2)
	local shown = oursDrawn and ours or (frame and frame.name)
	local _, body = Alphas(plate, unit)
	return {
		ours = oursDrawn, game = gameDrawn, line2 = lineDrawn,
		line = ("%s (reaction %s): ours %s a%s, game %s a%s color %s, width %s, line 2 %s a%s %q, plate scale %s, body %.2f")
			:format(tostring(Ask(UnitName, unit)), tostring(Ask(UnitReaction, unit, "player")),
			tostring(oursDrawn), tostring(oursAlpha), tostring(gameDrawn), tostring(gameAlpha),
			Colour(shown), tostring(shown and Ask(shown.GetStringWidth, shown)), tostring(lineDrawn),
			tostring(lineAlpha), tostring(line2 and Ask(line2.GetText, line2) or ""),
			tostring(Ask(plate.GetEffectiveScale, plate)), body),
	}
end
local function HoldLine()
	local set = ns.plates and ns.plates.FAR_NAME_CVARS
	-- (Core.lua's ns.NameStyleOn: Enable Style and Style loaded again since 2026-12-10.)
	return ("Name Style styled %s, Style loaded %s, far names wanted %s, held %s, nameplateMinScale %s"):format(
		tostring(ns.NameStyleOn and ns.NameStyleOn()), tostring(ns.ModuleLoaded("style")),
		tostring(ns.plates and ns.plates.FarWanted and ns.plates.FarWanted()),
		tostring(set and set.active), tostring(GetCVar("nameplateMinScale")))
end
local function NameStyleTo(r, on)
	r:Set("plateNameStyle", on)
	if ns.RefreshPlateNameStyle then ns.RefreshPlateNameStyle() end
	if ns.plates and ns.plates.FarStepChanged then ns.plates.FarStepChanged() end
	r:Sleep(NAMESTYLE_SETTLE)
end
-- Every name-only plate read in one state: counts and lines.
local function NamesNow(r, label)
	local sum = { plates = 0, ours = 0, game = 0, line2 = 0, held = ns.plates.FAR_NAME_CVARS.active and true or false,
		wanted = ns.plates.FarWanted() and true or false }
	r:Log(("%s: %s"):format(label, HoldLine()))
	for _, plate in ipairs(NameOnlyPlates()) do
		local unit = plate.namePlateUnitToken or plate.UnitFrame.unit
		local read = NameRead(plate, unit)
		sum.plates = sum.plates + 1
		if read.ours then sum.ours = sum.ours + 1 end
		if read.game then sum.game = sum.game + 1 end
		if read.line2 then sum.line2 = sum.line2 + 1 end
		r:Log(("  %s: %s"):format(label, read.line))
	end
	r:Log(("%s: %d name-only plates, ours drawn on %d, the game's on %d, title lines %d"):format(label, sum.plates,
		sum.ours, sum.game, sum.line2))
	r:Shot("names, " .. label)
	return sum
end
local function TargetNow(r, label)
	local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
	if not plate then
		r:Log(label .. ": your target has no plate")
		return nil
	end
	local look = TargetLook(plate, "target")
	local read = NameRead(plate, "target")
	r:Log(("%s: %s"):format(label, read.line))
	r:Log(("%s: %s"):format(label, look.drawnLine))
	r:Shot("target, " .. label)
	return look.name or look.ours or read.line2
end
-- Step namestyleout (2026-12-10, fix card Tools/audits/2026-12-10-name-style-back-in-style.md;
-- the opposite of 2026-12-06's): Name Style a Style page again, so with Style
-- LEFT OUT (Load Style off; no Reload) and Name Style on, the game's names
-- are drawn on name-only plates, none of ours; Forever's plates not held one
-- size; and no Name Style page (gone with Style), the Names icon's tabs
-- logged. Hands off once a name shows alone.
local function TitleOf(plate, unit)
	local ok, line = pcall(ns.DescribePlateTitle, plate, unit)
	local title = ok and type(line) == "string" and line:match("^title=(.-) kinds=") or nil
	return title
end
local function NameStyleOut(r)
	if ns.ModuleLoaded("style") then return r:Skip("Style is loaded: this step is for Load Style off") end
	if InCombatLockdown() then
		r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
	end
	r:Keep("cine", ns.lastCinematic and true or false)
	CineOn(true)
	Ensure(r)
	r:Set("handleNames", true)
	NameStyleTo(r, true)
	-- (The page: gone with Style left out, a Style page again.)
	if ns.MakeLazyPages then pcall(ns.MakeLazyPages, "npcnames namestyleout") end
	local tabs = {}
	for _, tab in ipairs(ns.ShowInTabs("names")) do tabs[#tabs + 1] = tab[2] .. "@" .. tostring(ns.PageHub(tab[2])) end
	r:Verdict(not ns.PageMade("Name Style"), ("no Name Style page with Style left out: made %s, hub %s; Names tabs: %s")
		:format(tostring(ns.PageMade("Name Style")), tostring(ns.PageHub("Name Style")), table.concat(tabs, ", ")))
	if #NameOnlyPlates() == 0 then
		r:WaitFor("Walk up to any friendly NPC (a vendor or guard in a town or camp) until you see just its NAME "
			.. "floating over it, no health bar. Out of a fight, nothing targeted. It goes on by itself once one shows.",
			{ check = function() return #NameOnlyPlates() > 0 end })
		r:Sleep(NAMESTYLE_SETTLE)
	end
	local sum = NamesNow(r, "Style left out, Name Style on")
	for _, plate in ipairs(NameOnlyPlates()) do
		local unit = plate.namePlateUnitToken or plate.UnitFrame.unit
		local title = TitleOf(plate, unit)
		if title and title ~= "nil" and title ~= "false" then
			r:Log(("  title: %s %q, line drawn %s"):format(tostring(Ask(UnitName, unit)), title,
				tostring(Drawn(ns.PlateLine2Text and ns.PlateLine2Text(plate)))))
		end
	end
	if sum.plates == 0 then return r:Skip("NO DATA: no name-only plate to read") end
	r:Verdict(sum.ours == 0 and sum.game == sum.plates, ("the game's names: ours on %d of %d name-only plates, "
		.. "the game's on %d"):format(sum.ours, sum.plates, sum.game))
	if not ns.isRetail then
		r:Verdict(not sum.held and not sum.wanted, ("Forever: plates not held one size: held %s (wanted %s), "
			.. "nameplateMinScale %s"):format(tostring(sum.held), tostring(sum.wanted), tostring(GetCVar("nameplateMinScale"))))
	end
end
-- Step namestylemenu (2026-12-10, fix card Tools/audits/2026-12-10-name-style-back-in-style.md):
-- with Style loaded, Name Style is a Style page again: in the Style hub, at
-- Interface > Nameplates (the Style > Interface dropdown's Names, the Style
-- overview's Names row), opened with its title shown and no off card; the
-- Names icon (Interface > Nameplates) opened too, its tabs logged. A shot of
-- each, the settings window in them. Hands off.
local function NameStyleMenu(r)
	if not ns.ModuleLoaded("style") then return r:Skip("Style left out: the namestyleload step's Reload didn't happen") end
	if InCombatLockdown() then
		r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
	end
	r:Set("styleGeneral", true)
	r:Set("plateNameStyle", true)
	if ns.MakeLazyPages then pcall(ns.MakeLazyPages, "npcnames namestylemenu") end
	-- (The Names icon's Style tab since 2026-12-11: in the Interface hub.)
	r:Verdict(ns.PageMade("Name Style") and ns.PageHub("Name Style") == "UI Manager",
		("Name Style made %s, hub %s"):format(tostring(ns.PageMade("Name Style")), tostring(ns.PageHub("Name Style"))))
	ns.OpenOptions("Name Style")
	r:Sleep(1)
	local canvas = ns.settingsCanvases and ns.settingsCanvases["Name Style"]
	local off = ns.PageOffCardWanted and ns.PageOffCardWanted("Name Style")
	r:Verdict(canvas and canvas:IsVisible() and not off, ("Name Style opened: shown %s, off card %s, on screen %s")
		:format(tostring(canvas and canvas:IsVisible()), tostring(off),
			tostring(ns.PageOnScreen and ns.PageOnScreen("Name Style"))))
	r:Shot("Style > Interface > Names", { behind = SettingsPanel })
	ns.OpenOptions("Nameplate Names")
	r:Sleep(1)
	local tabs = {}
	for _, tab in ipairs(ns.ShowInTabs("names")) do tabs[#tabs + 1] = tab[2] .. "@" .. tostring(ns.PageHub(tab[2])) end
	r:Log("Names icon's tabs: " .. table.concat(tabs, ", "))
	r:Verdict(ns.PageOnScreen and ns.PageOnScreen("Nameplate Names"), ("Interface > Nameplates > Names opened: %s")
		:format(tostring(ns.PageOnScreen and ns.PageOnScreen("Nameplate Names"))))
	r:Shot("Interface > Nameplates > Names", { behind = SettingsPanel })
	ns.TestKit.CloseSettings()
end
local function NameStyleLoad(r)
	if ns.ModuleLoaded("style") then return r:Pass("Style loaded already") end
	r:Keep("loadStyle", CinematicDB.loadStyle)
	CinematicDB.loadStyle = true
	return r:WaitFor("Click Reload: Style loaded for the next step, left out again at the end as you had it.",
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end
local function NameStyle(r)
	if not ns.ModuleLoaded("style") then return r:Skip("Style left out: the step before's Reload didn't happen") end
	if InCombatLockdown() then
		r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
	end
	r:Keep("cine", ns.lastCinematic and true or false)
	CineOn(true)
	Ensure(r)
	r:Set("styleGeneral", true)
	if #NameOnlyPlates() == 0 then
		-- (qc044: "name or nameplate?": the NAME alone, no health bar, is what
		-- it waits for; a town or camp has them. Any kind counts.)
		r:WaitFor("Walk up to any friendly NPC (a vendor or guard in a town or camp) until you see just its NAME "
			.. "floating over it, no health bar. Out of a fight, nothing targeted. It goes on by itself once one shows.",
			{ check = function() return #NameOnlyPlates() > 0 end })
	end
	NameStyleTo(r, true)
	local on = NamesNow(r, "Name Style on")
	NameStyleTo(r, false)
	local off = NamesNow(r, "Name Style off")
	if on.plates == 0 or off.plates == 0 then
		r:Skip(("NO DATA: name-only plates on %d, off %d"):format(on.plates, off.plates))
	else
		r:Verdict(on.ours > 0, ("on: ours drawn on %d of %d name-only plates"):format(on.ours, on.plates))
		r:Verdict(off.ours == 0 and off.game == off.plates, ("off: ours on %d, the game's name on %d of %d")
			:format(off.ours, off.game, off.plates))
		r:Verdict(off.line2 >= on.line2, ("off: title lines kept (%d on, %d off)"):format(on.line2, off.line2))
	end
	if not ns.isRetail then
		r:Verdict(on.held and not off.held, ("Forever: plates held one size on %s, off %s"):format(tostring(on.held),
			tostring(off.held)))
	end
	-- (The one real action: a target, with Name Style off as the user had it.)
	r:WaitFor("Click an NPC whose name shows to target it, and stay on it. It goes on by itself.", { check = function()
		local guid = Ask(UnitGUID, "target")
		return type(guid) == "string" and not guid:find("^Player%-")
	end })
	r:Sleep(NAMESTYLE_SETTLE)
	local targetOff = TargetNow(r, "target, Name Style off")
	NameStyleTo(r, true)
	local targetOn = TargetNow(r, "target, Name Style on")
	r:Verdict(targetOff == true, "target's name drawn with Name Style off: " .. tostring(targetOff))
	r:Log("target's name drawn with Name Style on: " .. tostring(targetOn))
end

-- Step markers (2026-12-09, the user: "units with marks sometimes have the
-- mark fade away intermittently", shots of a friendly player's and a
-- goblin's): CineMode on, near marked units; still, then turning left and
-- right. Every frame, each plate with a mark (the game's on it, or ours:
-- Effects' KeepRaidMarker): how much of a mark shows, the brighter of the
-- two as drawn. A DIP: it was at 0.9 or more and drops under it while the
-- plate keeps its unit (a mark gone off a plate that stays counts, at 0):
-- logged with the plate's alphas (the keeper's, the name-only body's), both
-- marks' shown and alpha, the Names grid's Raid marker row, and how long it
-- lasted. A marked plate going is logged too (then the game draws the mark).
-- Run qc838 (2026-12-09) caught it: the plate asleep (PlateSleep hides the
-- game's unit frame, ours on it), ours "shown" but not visible. The line
-- now says visible and asleep; the fix is ns.PlateMarkerKept (Effects).
local MARK_STILL, MARK_TURN, MARK_SHOTS = 15, 10, 3
local markRun -- { kit, seen = { [plate] = { id, who, level, dip } }, dips, dipWho, frames, shot }
local function Said(obj, method)
	if not obj then return "none" end
	local ok, value = pcall(obj[method], obj)
	if not ok then return "error" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
end
local function GameMark(frame)
	local game = frame.RaidTargetFrame
	if type(game) ~= "table" then return nil, nil end
	return game, game.RaidTargetIcon or game.icon or game.Icon
end
-- A region's alpha as drawn: a Texture has no GetEffectiveAlpha on Forever
-- (rule forever.texture.no-effective-alpha; run q3458 read "error" and
-- measured nothing), so its parent's times its own. nil: secret or unreadable.
local function DrawnAlpha(region)
	if not region then return nil end
	if region.GetEffectiveAlpha then return Alpha(region) end
	local own = Ask(region.GetAlpha, region)
	if own == nil then return nil end
	if Ask(region.IsIgnoringParentAlpha, region) then return own end
	local parent = Ask(region.GetParent, region)
	local above = parent and Alpha(parent)
	return above and above * own or nil
end
local function Num(value) return value and ("%.2f"):format(value) or "unreadable" end
local function Visible(region)
	local ok, value = pcall(region.IsVisible, region)
	return ok and Plain(value) or false
end
-- nil: no mark on the plate; else the game's shown, its alpha as drawn, ours
-- shown, its alpha as drawn (nil alpha: secret).
local function MarkLook(frame)
	local game, icon = GameMark(frame)
	local gameOn = icon and Visible(game) and Visible(icon) or false
	local ours = frame.cinematicMarker
	local oursOn = ours and Visible(ours) or false
	if not (gameOn or oursOn) then return nil end
	return gameOn, gameOn and DrawnAlpha(icon) or 0, oursOn, oursOn and DrawnAlpha(ours) or 0
end
local function MarkLine(plate)
	local frame = plate.UnitFrame
	local game, icon = GameMark(frame)
	local ours = frame.cinematicMarker
	local okRow, row = pcall(ns.PlateRowWanted, "PartMarker")
	return ("plate drawn %s (plate %s, unit frame %s, keeper holds %s for this plate %s, body %s); game mark shown %s/%s"
		.. " drawn %s; ours shown %s visible %s drawn %s (own %s); plate asleep %s; Raid marker row %s; CineMode %s"):format(
		Said(plate, "GetEffectiveAlpha"), Said(plate, "GetAlpha"), Said(frame, "GetAlpha"), tostring(frame.cinematicAlpha),
		tostring(frame.cinematicPlate == plate), tostring(frame.cinematicBodyAlpha), Said(game, "IsShown"),
		Said(icon, "IsShown"), Num(DrawnAlpha(icon)), Said(ours, "IsShown"), Said(ours, "IsVisible"),
		Num(DrawnAlpha(ours)), Said(ours, "GetAlpha"), tostring(ns.PlateAsleep and ns.PlateAsleep(plate)), okRow and tostring(row) or "error", tostring(ns.lastCinematic))
end
local function MarkWho(unit)
	return ("%s [%s, friend %s, player %s]"):format(tostring(Ask(UnitName, unit) or "secret"), tostring(unit),
		tostring(Ask(UnitIsFriend, "player", unit)), tostring(Ask(UnitIsPlayer, unit)))
end
-- (A mark that starts under 0.9 as its plate comes, a LATE one: a dip only
-- past MARK_LATE s; the first frame or two before KeepRaidMarker runs are
-- fine. Run q98c4 saw a just-marked plate at 0 and couldn't judge it.)
local MARK_LATE = 0.5
local function DipOver(m, rec, now, why)
	local dip, took = rec.dip, now - rec.dip.at
	rec.dip = nil
	if dip.late then
		if took < MARK_LATE then return end
		m.dips, m.dipWho[rec.who] = m.dips + 1, true
		m.kit:Log(("  LATE mark (%s): %s, under 0.9 for %.2f s from its plate's start, %d frames, lowest %.2f"):format(
			why, rec.who, took, dip.frames, dip.low))
		return
	end
	m.kit:Log(("  dip over (%s): %s, %.2f s, %d frames, lowest %.2f"):format(why, rec.who, took, dip.frames, dip.low))
end
local markSampler = CreateFrame("Frame")
markSampler:Hide()
markSampler:SetScript("OnUpdate", function()
	local m = markRun
	if not m then return end
	m.frames = m.frames + 1
	local now = GetTime()
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local frame = plate.UnitFrame
		local unit = frame and frame.unit
		local id = unit and (Ask(UnitGUID, unit) or unit)
		local rec = m.seen[plate]
		if rec and rec.id ~= id then
			if rec.dip then DipOver(m, rec, now, "plate given another unit") end
			m.seen[plate], rec = nil, nil
		end
		if id then
			local gameOn, gameA, _, oursA = MarkLook(frame)
			local level
			if gameOn == nil then level = 0 elseif gameA and oursA then level = math.max(gameA, oursA) end
			if gameOn ~= nil and not rec then
				rec = { id = id, who = MarkWho(unit), level = level }
				m.seen[plate] = rec
				m.marked = m.marked + 1
				if level and level < 0.9 then rec.dip = { at = now, frames = 1, low = level, late = true } end
				m.kit:Log(("  mark on a plate: %s; %s"):format(rec.who, MarkLine(plate)))
			elseif rec and not level then
				m.unread = m.unread + 1
			elseif rec and level then
				if rec.dip then
					rec.dip.frames = rec.dip.frames + 1
					if level < rec.dip.low then rec.dip.low = level end
					if level >= 0.9 then DipOver(m, rec, now, "back") end
				elseif level < 0.9 and (rec.level or 0) >= 0.9 then
					rec.dip = { at = now, frames = 1, low = level }
					m.dips, m.dipWho[rec.who] = m.dips + 1, true
					m.kit:Log(("  DIP to %.2f%s: %s; %s"):format(level,
						m.marksAt and now - m.marksAt < 1 and " (marks changed just now)" or "", rec.who, MarkLine(plate)))
					m.shot = m.shot or rec.who
				end
				rec.level = level
			end
		end
	end
end)
local markEvents = CreateFrame("Frame")
markEvents:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
markEvents:RegisterEvent("RAID_TARGET_UPDATE")
markEvents:SetScript("OnEvent", function(_, event, unit)
	local m = markRun
	if not m then return end
	if event == "RAID_TARGET_UPDATE" then
		m.marksAt = GetTime()
		return m.kit:Log("  marks changed (RAID_TARGET_UPDATE)")
	end
	local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, unit)
	local rec = plate and m.seen[plate]
	if not rec then return end
	if rec.dip then DipOver(m, rec, GetTime(), "plate removed") end
	m.kit:Log(("  marked plate gone (the game draws its mark now): %s"):format(rec.who))
	m.seen[plate] = nil
end)

local function AnyMarkedPlate()
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		if plate.UnitFrame and plate.UnitFrame.unit and MarkLook(plate.UnitFrame) ~= nil then return true end
	end
	return false
end

local function Markers(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("cine", ns.lastCinematic and true or false)
	CineOn(true)
	local okRow, row = pcall(ns.PlateRowWanted, "PartMarker")
	r:Log(("CineMode %s, in a group %s, plates up %d, Raid marker row %s, plates handled %s"):format(
		tostring(ns.lastCinematic), tostring(ns.InGroup and ns.InGroup()), #(C_NamePlate.GetNamePlates() or {}),
		okRow and tostring(row) or "error", tostring(ns.db.handlePlates)))
	r:WaitFor("Stand near a unit with a raid mark (put one on: addons can't), out of a fight, its name in view. "
		.. "Hands off once it's there: the test goes on by itself.", { check = AnyMarkedPlate })
	markRun = { kit = r, seen = {}, dips = 0, dipWho = {}, frames = 0, shots = 0, marked = 0, unread = 0 }
	markSampler:Show()
	for _, phase in ipairs({ { "still", nil, MARK_STILL }, { "turn left", "left", MARK_TURN },
		{ "turn right", "right", MARK_TURN } }) do
		r:Prompt(("Hands off: %s, watching the marks."):format(phase[1]), "Recording.", phase[3], nil, true)
		r:Log(("phase %s"):format(phase[1]))
		Turn(phase[2])
		local at = GetTime()
		while GetTime() - at < phase[3] do
			r:Sleep(0.25)
			-- (A shot at a dip, while the mark is still faded: MARK_SHOTS at most.)
			if markRun.shot and markRun.shots < MARK_SHOTS then
				markRun.shots = markRun.shots + 1
				local who = markRun.shot
				markRun.shot = nil
				r:Shot("dip: " .. who, { before = 0.05 })
			end
		end
		Turn(nil)
	end
	markSampler:Hide()
	local m = markRun
	markRun = nil
	local now = GetTime()
	for _, rec in pairs(m.seen) do if rec.dip then DipOver(m, rec, now, "still faded at the end") end end
	local seen, who = 0, {}
	for _ in pairs(m.seen) do seen = seen + 1 end
	for name in pairs(m.dipWho) do who[#who + 1] = name end
	-- (Run q3458 skipped with a marked plate watched 27 s: it counted the plates
	-- left at the end. Now every marked plate seen counts.)
	if m.marked == 0 then return r:Skip("no marked plate seen during the watch") end
	r:Log(("%d frames watched, %d marked plates seen, %d up at the end, %d plate reads with no alpha"):format(
		m.frames, m.marked, seen, m.unread))
	-- (Run q3458 read no mark's alpha and judged nothing: a fail now.)
	r:Verdict(m.unread == 0, ("every mark's alpha read: %d reads unreadable"):format(m.unread))
	r:Verdict(m.dips == 0, ("marks never faded on a plate that stayed: %d dips%s"):format(m.dips,
		#who > 0 and (" (" .. table.concat(who, "; ") .. ")") or ""))
end

-- Steps marksoff and rowsbalanced (2026-12-17, a player: Balanced makes names "behave normally", Shoulder Cam /
-- Cinema don't; their plate keys differ in two groups, Tools/offline/_scratch/profilediff2.lua): the left turn
-- again with the settings of Balanced's, kept for the run (r:Set puts yours back):
--   marksoff      the plate marks (Fade 40/28/11, Fade non elite, aggro, tapped, mouseover, focus, target arrow, out
--                 of range) as Balanced has them: off
--   rowsbalanced  those AND Balanced's plate rows (who has a plate, where and when)
-- Read against step marksbase of the same run (Shoulder Cam's marks and rows set the same way, whatever the
-- character's own): same units, drops and lates counted as there. turnleft is the character's own, for reference.
local ROWS = { "plateAlwaysGroupMembers", "plateAlwaysGroupMinions", "plateAlwaysYourTarget", "plateCinematicEnemies",
	"plateCombatEnemies", "plateCombatEnemyMinions", "plateCombatPvPEnemies", "plateCombatPvPEnemyMinions",
	"plateCombatPvPFriends", "plateInBGsEnemies", "plateInBGsFriends", "plateInCitiesEnemies", "plateInPvPEnemies" }
-- Step marksbase (the baseline of the three, 2026-12-17: any character, whatever its profile): Shoulder Cam's own
-- marks, rows and mark order set the same way, so marksoff and rowsbalanced have something to differ from.
local function ProfileSetStep(profile, keys, spec)
	return function(r)
		local base = ns.ProfileBase and ns.ProfileBase(profile)
		if not base then return r:Skip("no ns.ProfileBase: no " .. profile .. " to read") end
		local changed, same = {}, 0
		for _, key in ipairs(keys) do
			local want = base[key]
			if want ~= nil then
				if ns.db[key] ~= want then changed[#changed + 1] = ("%s %s>%s"):format(key, tostring(ns.db[key]), tostring(want)) end
				if ns.db[key] == want then same = same + 1 end
				r:Set(key, want)
			end
		end
		r:Log(("%s's values set for %d keys (%d already the same): %s"):format(profile, #keys, same,
			#changed > 0 and table.concat(changed, ", ") or "none changed"))
		-- (Frame and plates settle on the new rows before the recording starts.)
		r:Sleep(2)
		SpecStep(2, spec)(r)
	end
end
local MARKS_AND_ROWS = {}
for _, key in ipairs(MARKS) do MARKS_AND_ROWS[#MARKS_AND_ROWS + 1] = key end
for _, key in ipairs(ROWS) do MARKS_AND_ROWS[#MARKS_AND_ROWS + 1] = key end
local BASE_KEYS = {}
for _, key in ipairs(MARKS_AND_ROWS) do BASE_KEYS[#BASE_KEYS + 1] = key end
BASE_KEYS[#BASE_KEYS + 1] = "markOrder"
BASE_KEYS[#BASE_KEYS + 1] = "markNames"

local steps = { { key = "ready", title = "stand close to NPCs whose names show", seconds = SETUP, run = Ready } }
-- (Written out one by one, not in a loop: Tools/testqueue.py reads a loop as ONE step, so a run could not name
-- "turnleft" and its numbers were off by four, 2026-12-17. Keys are STEPS' keys without the space.)
steps[#steps + 1] = { key = "still", title = STEPS[1].say, seconds = STEP, handsOff = true, run = SpecStep(1, STEPS[1]) }
steps[#steps + 1] = { key = "turnleft", title = STEPS[2].say, seconds = STEP, handsOff = true, run = SpecStep(2, STEPS[2]) }
steps[#steps + 1] = { key = "turnright", title = STEPS[3].say, seconds = STEP, handsOff = true, run = SpecStep(3, STEPS[3]) }
steps[#steps + 1] = { key = "fastleft", title = STEPS[4].say, seconds = STEP, handsOff = true, run = SpecStep(4, STEPS[4]) }
steps[#steps + 1] = { key = "fastright", title = STEPS[5].say, seconds = STEP, handsOff = true, run = SpecStep(5, STEPS[5]) }
steps[#steps + 1] = { key = "marksbase", title = "the camera turns LEFT, plate marks and rows as in Shoulder Cam",
	seconds = STEP + 2, handsOff = true, run = ProfileSetStep("Shoulder Cam", BASE_KEYS, { key = "marksbase", turn = "left",
		say = "the camera turns LEFT, the plate marks and rows as Shoulder Cam has them (the baseline)" }) }
steps[#steps + 1] = { key = "marksoff", title = "the camera turns LEFT, plate marks off as in Balanced", seconds = STEP + 2,
	handsOff = true, run = ProfileSetStep("Balanced", MARKS, { key = "marksoff", turn = "left",
		say = "the camera turns LEFT, the plate marks off as Balanced has them" }) }
steps[#steps + 1] = { key = "rowsbalanced", title = "the camera turns LEFT, marks and plate rows as in Balanced",
	seconds = STEP + 2, handsOff = true, run = ProfileSetStep("Balanced", MARKS_AND_ROWS, { key = "rowsbalanced", turn = "left",
		say = "the camera turns LEFT, the plate marks and rows as Balanced has them" }) }
steps[#steps + 1] = { key = "play", title = "play among NPCs and mobs, fight one", seconds = PLAY, run = Play }
steps[#steps + 1] = { key = "pool", title = "stand close to an NPC whose name shows; old way, then fixed",
	seconds = 2 * (AWAY + 2 + BACK + 1), run = Pool }
steps[#steps + 1] = { key = "targetplayer", title = "target a player, an NPC, a player: their plates as they change",
	seconds = TARGETS, run = TargetPlayer }
steps[#steps + 1] = { key = "namestyleout", title = "Style left out: the game's names on name-only plates, Name Style on",
	run = NameStyleOut }
steps[#steps + 1] = { key = "namestyleload", title = "Style loaded (one Reload if it's left out)", run = NameStyleLoad }
steps[#steps + 1] = { key = "namestylemenu", title = "Name Style in Style > Interface > Nameplates, and the Names icon",
	handsOff = true, run = NameStyleMenu }
steps[#steps + 1] = { key = "namestyle", title = "names with Name Style on and off; then target an NPC",
	run = NameStyle }
steps[#steps + 1] = { key = "markers", title = "near a unit with a raid mark: does the mark fade while its plate stays?",
	seconds = MARK_STILL + 2 * MARK_TURN, run = Markers }

ns.TestKit.Define({
	name = "npcnames",
	key = "npcNames",
	title = "NPC names",
	about = "NPC names with no Service NPCs match flashing up, or drawn ones dropping, as the camera turns",
	needs = "A city among guards or a camp with vendors, out of a fight, no target",
	cineMode = true, -- (it turns CineMode on itself)
	gamepad = false, -- (targets are clicked with the mouse)
	cvars = NAME_CVARS,
	files = { "Effects.lua", "Plates/PlateParts.lua", "Plates/PlateSleep.lua", "Plates/PlateGuild.lua" },
	putBack = function(extra)
		Stop()
		markSampler:Hide() -- (the markers step's)
		markRun = nil
		pcall(MoveViewLeftStop)
		pcall(MoveViewRightStop)
		-- (Style left out again from your next reload, as namestyleload found it.)
		if extra.loadStyle ~= nil then
			if extra.loadStyle == "<nil>" then CinematicDB.loadStyle = nil else CinematicDB.loadStyle = extra.loadStyle end
		end
		-- (Names drawn again as the settings put back say.)
		if ns.RefreshPlateNameStyle then pcall(ns.RefreshPlateNameStyle) end
		if ns.plates and ns.plates.FarStepChanged then pcall(ns.plates.FarStepChanged) end
		local was = extra.cine
		if was ~= nil and was ~= "<nil>" and (ns.lastCinematic and true or false) ~= was then
			CineOn(was)
			return "the turning stopped, CineMode " .. (was and "on" or "off") .. " again"
		end
		return "the turning stopped"
	end,
	steps = steps,
})
