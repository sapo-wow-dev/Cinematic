-- /cine debug friendplates: friendly players' plates since CineMode stopped
-- forcing them all on (6930a24, 2026-11-17: the setting
-- nameplateShowFriendlyPlayers held only where a row wants it, or your target
-- is a friendly player). In a busy city, CineMode on.
--
-- A kit test (Dev/TestKit.lua), each step waiting for what it asks of you:
--   1 cinemode       CineMode on (a button turns it on)
--   2 no target      clear your target; hands off, the camera turns fast:
--                    the setting off, no friendly player plates, no game
--                    names over heads (their name setting held off)
--   3 friend target  target a friendly PLAYER; hands off, the camera turns
--                    fast: the setting on, their plate up with its name
--                    showing, and what turning costs meanwhile
--   4 cleared        clear your target: the setting lets go, plates go
--   5 group          only while you're in a group: each member near you
--                    has a plate, its name showing (skipped solo)
-- Each check a PASS or FAIL with what it read; the timed steps log frames,
-- ms a frame, fps, Cinematic's ms, plates up and added a second, and a
-- screenshot each (look for names over heads that shouldn't be there).
-- Into CinematicDB.friendPlatesLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local FAST = 2 -- of the camera's yaw speed (PlateCostTest.lua's FAST)
local TURN_SECONDS = 12
local SETTLE = 2 -- seconds for the plate setting to follow a target change
-- (The game's setting for friendly players' names over their heads.)
local FRIEND_NAME_CVAR = "UnitNameFriendlyPlayerName"

local run -- { r, turning }: while the test runs

local function Say(text)
	if run and run.r then run.r:Log(text) end
end
local function Check(what, ok, detail)
	if run and run.r then run.r:Verdict(ok, ("%s: %s"):format(what, tostring(detail))) end
end

local function Turn(on)
	if on and not run.turning then
		run.turning = true
		CinematicDB.friendPlatesTurning = true
		pcall(MoveViewLeftStart, FAST)
	elseif not on and run.turning then
		run.turning = false
		CinematicDB.friendPlatesTurning = nil
		pcall(MoveViewLeftStop)
	end
end

-- (Cut short by a /reload: the turning stops.)
local restorer = CreateFrame("Frame")
restorer:RegisterEvent("PLAYER_ENTERING_WORLD")
restorer:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	if CinematicDB and CinematicDB.friendPlatesTurning then
		pcall(MoveViewLeftStop)
		CinematicDB.friendPlatesTurning = nil
	end
end)

local function Plates()
	return C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
end
local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end
local function Ask(fn, ...)
	local ok, value = pcall(fn, ...)
	return ok and Plain(value) or nil
end
local function UnitOf(plate)
	return plate and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
end
local function FriendlyPlayer(unit)
	return unit and Ask(UnitIsPlayer, unit) and Ask(UnitIsFriend, "player", unit)
		and not Ask(UnitIsUnit, unit, "player") and true or false
end
local function TargetIsFriendlyPlayer()
	return Ask(UnitExists, "target") and FriendlyPlayer("target") or false
end
-- Friendly players' plates up now: all of them, and those not your target's.
local function FriendPlateCount()
	local all, others = 0, 0
	for _, plate in ipairs(Plates()) do
		local unit = UnitOf(plate)
		if FriendlyPlayer(unit) then
			all = all + 1
			if not Ask(UnitIsUnit, unit, "target") then others = others + 1 end
		end
	end
	return all, others
end
local function SetHeld()
	local set = ns.plates and ns.plates.FRIEND_PLAYER_CVARS
	return set and set.active or false
end
-- (A CVar set by its label: the Names sets, ns.cvarSets.)
local function SetByLabel(label)
	for _, set in ipairs(ns.cvarSets or {}) do
		if set.label == label then return set end
	end
end
local function SettingLine()
	local names = SetByLabel("Names: Friends")
	return ("nameplateShowFriendlyPlayers %s (held on by CineMode %s, yours %s), %s %s (Names: Friends held off %s)"):format(
		tostring(GetCVar("nameplateShowFriendlyPlayers")), tostring(SetHeld()),
		tostring(ns.db.savedCVars and ns.db.savedCVars.nameplateShowFriendlyPlayers), FRIEND_NAME_CVAR,
		tostring(GetCVar(FRIEND_NAME_CVAR)), tostring(names and names.active or false))
end
-- Whether a unit's plate shows its name: the plate's alphas (Effects'
-- PlateAlphas, through /cine debug names' description: alpha/body/name/...).
local function NameShowing(unit, plate)
	if not (plate and ns.DescribePlateNameKept) then return false, "no plate" end
	local ok, text = pcall(ns.DescribePlateNameKept, unit, plate)
	if not ok or type(text) ~= "string" then return false, "unreadable: " .. tostring(text) end
	local alpha, _, name = text:match("alphas=([%d%.%-]+)/([%d%.%-]+)/([%d%.%-]+)")
	alpha, name = tonumber(alpha), tonumber(name)
	local asleep = ns.PlateAsleep and ns.PlateAsleep(plate) or false
	local shown = alpha and name and alpha > 0 and name > 0 and plate:IsShown() and not asleep or false
	return shown, ("plate alpha %s, name share %s, frame shown %s, asleep %s; %s"):format(tostring(alpha),
		tostring(name), tostring(plate:IsShown()), tostring(asleep), text)
end

-- Per frame while a step turns.
local meter = CreateFrame("Frame")
meter:Hide()
local m
ns.SetOnUpdate(meter, function(_, elapsed)
	if not m then return end
	local ms = elapsed * 1000
	m.frames, m.ms = m.frames + 1, m.ms + ms
	if ms > m.worst then m.worst = ms end
	if ms > 50 then m.over50 = m.over50 + 1 end
	local ours = ns.ProfileGameMetric and ns.ProfileGameMetric("addon", "LastTime")
	if ours then m.ourFrames, m.ours = m.ourFrames + 1, m.ours + ours end
	m.platesSum = m.platesSum + #Plates()
	local _, others = FriendPlateCount()
	m.friendSum = m.friendSum + others
end)
local plateEvents = CreateFrame("Frame")
plateEvents:RegisterEvent("NAME_PLATE_UNIT_ADDED")
plateEvents:SetScript("OnEvent", function() if m then m.added = m.added + 1 end end)
local function Measure()
	m = { at = GetTime(), frames = 0, ms = 0, worst = 0, over50 = 0, ourFrames = 0, ours = 0, platesSum = 0,
		friendSum = 0, added = 0 }
	meter:Show()
end
local function Result()
	meter:Hide()
	if not m or m.frames == 0 then
		m = nil
		return "nothing measured"
	end
	local seconds = math.max(0.1, GetTime() - m.at)
	local figures = { frame = m.ms / m.frames, fps = m.frames / seconds, plates = m.platesSum / m.frames,
		friends = m.friendSum / m.frames }
	local line = ("%d frames in %.1f s (%.0f fps): frame %.1f ms average, worst %.0f, over 50 ms %d; Cinematic %s ms a "
		.. "frame; %.1f plates up on average, %.1f of them friendly players not your target; plates added %.1f a second")
		:format(m.frames, seconds, figures.fps, figures.frame, m.worst, m.over50,
		m.ourFrames > 0 and ("%.2f"):format(m.ours / m.ourFrames) or "n/a", figures.plates, figures.friends,
		m.added / seconds)
	m = nil
	return line, figures
end

-- The group's units near enough for a plate.
local function GroupUnits()
	local units = {}
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
	elseif IsInGroup() then
		for i = 1, GetNumGroupMembers() - 1 do units[#units + 1] = "party" .. i end
	end
	return units
end

-- (Queue run q4f92, 2026-11-29: 10 PASS, Stormwind, Forever.)
local PROVEN = "friendplates q4f92 2026-11-29"
-- The game's plate stacking: a flag per kind (Enum.NamePlateStackType).
local STACK_CVAR = "nameplateStackingTypes"
local STACK_FRIENDLY = Enum and Enum.NamePlateStackType and Enum.NamePlateStackType.Friendly or 2
local STACK_OTHERS = { "nameplateOverlapV", "nameplateOverlapH", "nameplateMotionSpeed", "nameplateOtherTopInset",
	"nameplateLargeTopInset", "nameplateTargetRadialPosition", "nameplateMaxDistance" }
local function StackLine()
	local parts = { ("%s=%q enemy %s friendly %s"):format(STACK_CVAR, tostring(GetCVar(STACK_CVAR)),
		tostring(Ask(GetCVarBitfield, STACK_CVAR, Enum and Enum.NamePlateStackType and Enum.NamePlateStackType.Enemy or 1)),
		tostring(Ask(GetCVarBitfield, STACK_CVAR, STACK_FRIENDLY))) }
	for _, cvar in ipairs(STACK_OTHERS) do parts[#parts + 1] = cvar .. "=" .. tostring(GetCVar(cvar)) end
	return table.concat(parts, " ")
end

-- Each step: what the box asks (and when it's done), whether the camera
-- turns, and its checks once ready (settled) and after turning, or its
-- probe (shots and settings of its own) in place of turning.
local STEPS = {
	{ key = "no-target", proven = PROVEN, ask ="CLEAR your target (Escape). Then HANDS OFF: the camera turns by itself.",
		ready = function() return not Ask(UnitExists, "target") end, turn = true,
		checks = function()
			Say("  " .. SettingLine())
			Check("setting off with no target", not SetHeld() and GetCVar("nameplateShowFriendlyPlayers") ~= "1",
				SettingLine())
			local all = FriendPlateCount()
			Check("no friendly player plates", all == 0, ("%d up of %d plates"):format(all, #Plates()))
			local names = SetByLabel("Names: Friends")
			Check("no game names over friendly players' heads", GetCVar(FRIEND_NAME_CVAR) ~= "1",
				("%s %s, Names: Friends held off %s (see the screenshot)"):format(FRIEND_NAME_CVAR,
				tostring(GetCVar(FRIEND_NAME_CVAR)), tostring(names and names.active or false)))
		end,
		after = function(figures)
			if figures then
				Check("no friendly player plates while turning", figures.friends < 0.5,
					("%.1f on average"):format(figures.friends))
			end
		end },
	{ key = "friend-target", ask = "TARGET a friendly PLAYER (click one, not an NPC). Then HANDS OFF: the camera turns.",
		ready = TargetIsFriendlyPlayer, turn = true, proven = PROVEN,
		checks = function()
			Say("  " .. SettingLine())
			Say(("  target: %s"):format(tostring(Ask(UnitName, "target"))))
			Check("setting on for a friendly player target", SetHeld() and GetCVar("nameplateShowFriendlyPlayers") == "1",
				SettingLine())
			local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
			Check("your target has a plate", plate ~= nil, plate and "yes" or "none (too far?)")
			if plate then
				local shown, detail = NameShowing("target", plate)
				Check("your target's name shows on its plate", shown, detail)
			end
		end,
		after = function()
			local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
			if TargetIsFriendlyPlayer() and plate then
				local shown, detail = NameShowing("target", plate)
				Check("your target's name still shows after turning", shown, detail)
			else
				Say("  (target gone or out of view after turning: not checked again)")
			end
		end },
	-- (2026-11-29: Target names on Always, yet a friendly player target's name
	-- sat over someone else in a crowd, or nowhere: the game's plate stacking
	-- pushing it, every friendly player's plate up (invisible) while you target
	-- one? Plate places can't be read, so the shots say: stacking as it is,
	-- then its Friendly flag flipped, then put back.)
	{ key = "stacking", ask = "TARGET a friendly PLAYER standing in a crowd of players. Then HANDS OFF.",
		ready = TargetIsFriendlyPlayer,
		checks = function()
			Say(("  target: %s; %s"):format(tostring(Ask(UnitName, "target")), StackLine()))
			local all, others = FriendPlateCount()
			Say(("  friendly player plates up %d (%d not your target) of %d plates"):format(all, others, #Plates()))
			local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
			local shown, detail = NameShowing("target", plate)
			Say(("  target name: shown %s; %s"):format(tostring(shown), detail))
			-- (/cine why's Nameplates list names the plate cap for a target with none.)
			if not plate and ns.PlateItemsWhy then
				local ok, items = pcall(ns.PlateItemsWhy)
				local first = ok and type(items) == "table" and items[1]
				Check("/cine why says your target got no plate", first and first.key == "target-no-plate" or false,
					first and (tostring(first.title) .. ": " .. tostring(first.reasons[1] and first.reasons[1].text))
					or tostring(items))
			end
		end,
		-- (Run q8130: the stacking flag couldn't be flipped (value "A"), and the
		-- name sat at the screen's left edge, away from everyone. Now: the
		-- whole plate shown for a shot, so its bar says where the game put the
		-- plate: name on the bar = the game's placing; bar over the player,
		-- name elsewhere = ours.)
		probe = function(r)
			local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
			local frame = plate and plate.UnitFrame
			local icon = frame and frame.behindCameraIcon
			Say(("  offscreen: behind-camera icon %s, nameplateShowOffscreen %s, target visible %s, in view range %s"):format(
				icon and tostring(Ask(icon.IsShown, icon)) or "none", tostring(GetCVar("nameplateShowOffscreen")),
				tostring(Ask(UnitIsVisible, "target")), tostring(Ask(CheckInteractDistance, "target", 4))))
			-- (Run q0122: 40 plates up, the game's cap, 25 of them friendly
			-- players, none your target's: no plate, no name. Can switching
			-- friendly player plates off and on again win your target one? Up to
			-- 3 tries, each waiting 3 s for its plate.)
			Say(("  our text: %s"):format(ns.DescribePlateNameText and ns.DescribePlateNameText(plate) or "no describer"))
			r:Shot("before: is the name over your target?")
			-- (Run qc302: switching friendly player plates off and on 3 times
			-- never won it one: rule forever.plate.cap-skips-target. Now the
			-- limit itself: every plate setting the game has, its help line,
			-- and whether a shorter range for players' plates (fewer of the
			-- crowd) lets your target's in.)
			local found = 0
			local okAll, all = pcall(C_Console and C_Console.GetAllCommands or error)
			for _, info in ipairs(okAll and type(all) == "table" and all or {}) do
				local cmd = type(info) == "table" and info.command
				if type(cmd) == "string" and cmd:lower():find("plate") then
					found = found + 1
					Say(("  cvar %s = %s (default %s): %s"):format(cmd, tostring(GetCVar(cmd)),
						tostring(Ask(GetCVarDefault, cmd)), tostring(info.help)))
				end
			end
			Say(("  %d plate settings found (C_Console.GetAllCommands %s)"):format(found, okAll and "read" or tostring(all)))
			-- (The user, 2026-11-30: "in CineMode off I will only see 40 plates?"
			-- CineMode off, friendly player plates on as a player would tick
			-- them: the count, and whether your target gets one.)
			if ns.lastCinematic and Cinematic_ToggleCineMode then
				local friendsWas = GetCVar("nameplateShowFriendlyPlayers")
				r:Prompt("Hands off: CineMode off, the game's friendly player plates on.", nil, 4, nil, true)
				Cinematic_ToggleCineMode()
				r:Sleep(1)
				pcall(SetCVar, "nameplateShowFriendlyPlayers", "1")
				r:Sleep(3)
				local offPlate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
				local friends = FriendPlateCount()
				Say(("  CineMode off (%s), nameplateShowFriendlyPlayers %s: %d plates up, %d friendly players; target plate %s")
					:format(tostring(ns.lastCinematic), tostring(GetCVar("nameplateShowFriendlyPlayers")), #Plates(), friends,
					offPlate and "YES" or "no"))
				r:Shot("CineMode off, friendly plates on: how many plates, and your target's?")
				pcall(SetCVar, "nameplateShowFriendlyPlayers", friendsWas)
				Cinematic_ToggleCineMode()
				r:Sleep(2)
				plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
				Say(("  CineMode back %s, nameplateShowFriendlyPlayers %s"):format(tostring(ns.lastCinematic),
					tostring(GetCVar("nameplateShowFriendlyPlayers"))))
			end
			if plate then
				Say("  your target has a plate: the range isn't tried (target one with none, in a bigger crowd)")
				return
			end
			local RANGE = "nameplatePlayerMaxDistance"
			local was = GetCVar(RANGE)
			if was == nil then
				Say("  no " .. RANGE .. " on this client: range not tried")
				return
			end
			CinematicDB.friendPlatesRange = was -- (put back by putBack after a /reload mid-way)
			for _, yards in ipairs({ 25, 15 }) do
				r:Prompt(("Hands off: players' plate range %d yards."):format(yards), nil, 3.5, nil, true)
				pcall(SetCVar, RANGE, tostring(yards))
				local began = GetTime()
				repeat
					r:Sleep(0.25)
					plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
				until plate or GetTime() - began > 3
				local friends, others = FriendPlateCount()
				Say(("  %s %d (was %s): target plate %s after %.2f s; friendly player plates %d (%d not your target) of %d")
					:format(RANGE, yards, tostring(was), plate and "YES" or "no", GetTime() - began, friends, others, #Plates()))
				if plate then
					r:Sleep(0.5) -- (our name's fade in)
					local shown, detail = NameShowing("target", plate)
					Say(("  name shown %s; %s"):format(tostring(shown), detail))
					r:Shot(("players' plate range %d: is the name over your target now?"):format(yards))
					break
				end
			end
			pcall(SetCVar, RANGE, was)
			CinematicDB.friendPlatesRange = nil
			Say(("  put back: %s %s"):format(RANGE, tostring(GetCVar(RANGE))))
			if not plate then r:Shot("shorter range: still no name?") end
		end },
	{ key = "cleared", ask = "CLEAR your target (Escape). Stay still.", proven = PROVEN,
		ready = function() return not Ask(UnitExists, "target") end,
		checks = function()
			Say("  " .. SettingLine())
			Check("setting lets go once the target's cleared", not SetHeld()
				and GetCVar("nameplateShowFriendlyPlayers") ~= "1", SettingLine())
			local all = FriendPlateCount()
			Check("friendly player plates gone", all == 0, ("%d up of %d plates"):format(all, #Plates()))
		end },
	{ key = "group", ask = "Stand near your group members (in view). Stay still.",
		skip = function()
			return not IsInGroup() and "not in a group: join one and run again to check group names" or nil
		end,
		ready = function() return true end,
		checks = function()
			Say("  " .. SettingLine())
			local wants = ns.plates and ns.plates.friendWants
			Say(("  group rows wanted %s"):format(tostring(wants and wants.groupRows)))
			Check("setting on in a group (Group members rows)", not (wants and wants.groupRows) or SetHeld(),
				SettingLine())
			local seen = 0
			for _, unit in ipairs(GroupUnits()) do
				if Ask(UnitExists, unit) and not Ask(UnitIsUnit, unit, "player") then
					local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, unit)
					local name = tostring(Ask(UnitName, unit))
					if plate then
						seen = seen + 1
						local shown, detail = NameShowing(unit, plate)
						Check(("%s's name shows on their plate"):format(name), shown, detail)
					else
						Say(("  %s: no plate (out of range or view: %s)"):format(name,
							Ask(UnitIsVisible, unit) and "visible" or "not visible"))
					end
				end
			end
			if seen == 0 then Say("  no group member near enough for a plate: stand closer and run again") end
		end },
}

-- One step: waits for what it asks, lets the setting settle, checks, then
-- turns the camera (or a shot for a still one).
local function Phase(step, number)
	return function(r)
		run = run or {}
		run.r = r
		if InCombatLockdown() then return r:Skip("in a fight: the plates test is for out of one") end
		local skipped = step.skip and step.skip()
		if skipped then return r:Skip(skipped) end
		Say(("CineMode %s, plates up %d"):format(tostring(ns.lastCinematic), #Plates()))
		if not ns.lastCinematic then Say("note: CineMode is off; the checks expect it on") end
		-- (Done, then still done once it settled: undone, it waits again.)
		repeat
			if not step.ready() then r:WaitFor(step.ask, { check = step.ready }) end
			r:Prompt("Hands off: checking.", nil, SETTLE, nil, true)
			r:Sleep(SETTLE)
			local held = step.ready()
			if not held then Say("undone before it settled: waiting again") end
		until held
		local ok, err = pcall(step.checks)
		if not ok then r:Fail("error in checks: " .. tostring(err)) end
		if step.probe then
			step.probe(r) -- (not in a pcall: it waits, a yield the pcall would refuse)
			return
		end
		if not step.turn then
			r:Shot(("step %d %s"):format(number, step.key))
			return
		end
		r:Prompt("Hands off: turning the camera.", nil, TURN_SECONDS, nil, true)
		local began = GetTime()
		Turn(true)
		Measure()
		r:Sleep(TURN_SECONDS / 2 - 1.5) -- (the shot's own wait before it: at half way)
		r:Shot(("step %d %s"):format(number, step.key))
		local left = began + TURN_SECONDS - GetTime()
		if left > 0 then r:Sleep(left) end
		Turn(false)
		local line, figures = Result()
		Say(line)
		if step.after then
			local okAfter, errAfter = pcall(step.after, figures)
			if not okAfter then r:Fail("error in after-checks: " .. tostring(errAfter)) end
		end
	end
end

local steps = {
	{ key = "cinemode", title = "CineMode on", run = function(r)
		run = run or {}
		run.r = r
		Say(("in group %s, plates up %d; %s"):format(tostring(IsInGroup()), #Plates(), SettingLine()))
		local wants = ns.plates and ns.plates.friendWants
		if wants then
			Say(("rows: Friends rows %s, Group members rows %s, Your target names %s, Your target plates %s"):format(
				tostring(wants.players), tostring(wants.groupRows), tostring(wants.targetNames), tostring(wants.target)))
		end
		if ns.lastCinematic then return end
		r:WaitFor("Turn CineMode ON (the plates checked are CineMode's).", { check = function() return ns.lastCinematic end,
			buttons = { { label = "Turn CineMode on", fn = function() if Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end end } } })
	end },
}
for i, step in ipairs(STEPS) do
	steps[#steps + 1] = { key = step.key, title = step.ask:match("^[^.]+"), run = Phase(step, i + 1) }
end

-- classcolor (2026-12-15): the probe for a Color by choice "The game's" (names
-- by class when the game's Use Class Color for Names is on). Two open
-- questions, both asked in this one step:
--   1 With Color by on "The plate's" (false), does a friendly player's name
--     take its class color when the game's setting is off? Read ours and the
--     game's name color beside the class color, the setting 1 then 0.
--   2 Is there an enemy players' setting for names? The game's source says the
--     friendly one is a names-only setting and the two other class color
--     settings are bar settings; the same read on an enemy player's plate with
--     nameplateShowClassColor 1 then 0 (skipped, said so, with no enemy player
--     plate up). Every CVar with ClassColor in its name is listed too.
-- Nothing is asked of you but a friendly player as your target; the kit puts
-- the settings back.
local CLASS_CVAR_FRIEND = "nameplateUseClassColorForFriendlyPlayerUnitNames"
local CLASS_CVARS = { CLASS_CVAR_FRIEND, "nameplateShowClassColor", "nameplateShowFriendlyClassColor" }
local function Rgb(region, getter)
	if not (region and region[getter]) then return nil end
	local ok, cr, cg, cb = pcall(region[getter], region)
	if not ok or type(cr) ~= "number" or type(cg) ~= "number" or type(cb) ~= "number" then return nil end
	if issecretvalue and (issecretvalue(cr) or issecretvalue(cg) or issecretvalue(cb)) then return "secret" end
	return { cr, cg, cb }
end
local function Fmt(c)
	if c == "secret" then return "secret" end
	return c and ("%.2f %.2f %.2f"):format(c[1], c[2], c[3]) or "unread"
end
local function SameColor(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return "?" end
	return (math.abs(a[1] - b[1]) < 0.03 and math.abs(a[2] - b[2]) < 0.03 and math.abs(a[3] - b[3]) < 0.03) and "yes" or "no"
end
-- One plate's name colors: ours, the game's text and vertex, and the unit's class color.
local function ReadNameColors(unit, plate, label)
	local frame = plate and plate.UnitFrame
	local ours = ns.PlateNameText and ns.PlateNameText(plate)
	local okClass, _, class = pcall(UnitClass, unit)
	if not okClass or (issecretvalue and issecretvalue(class)) then class = nil end
	local classColor = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	local want = classColor and { classColor.r, classColor.g, classColor.b }
	local oursColor, gameText, gameVertex = Rgb(ours, "GetTextColor"), Rgb(frame and frame.name, "GetTextColor"),
		Rgb(frame and frame.name, "GetVertexColor")
	Say(("  %s: %s (%s), %s; ours %s [class color %s], game text %s [class %s], game vertex %s [class %s]"):format(
		label, tostring(Ask(UnitName, unit)), tostring(class), ours and "our text up" or "no text of ours", Fmt(oursColor),
		SameColor(oursColor, want), Fmt(gameText), SameColor(gameText, want), Fmt(gameVertex), SameColor(gameVertex, want)))
end
local function FirstEnemyPlayerPlate()
	for _, plate in ipairs(Plates()) do
		local unit = UnitOf(plate)
		if unit and Ask(UnitIsPlayer, unit) and Ask(UnitCanAttack, "player", unit) then return unit, plate end
	end
end
local function CvarNow()
	local parts = {}
	for _, cvar in ipairs(CLASS_CVARS) do parts[#parts + 1] = cvar .. "=" .. tostring(GetCVar(cvar)) end
	return table.concat(parts, " ")
end
steps[#steps + 1] = { key = "classcolor", title = "does the plate's own name color follow the game's class color setting", run = function(r)
	run = run or {}
	run.r = r
	if InCombatLockdown() then return r:Skip("in a fight: the game's plate settings can't change") end
	Say(("CineMode %s; %s"):format(tostring(ns.lastCinematic), CvarNow()))
	local found = 0
	local okAll, all = pcall(C_Console and C_Console.GetAllCommands or error)
	for _, info in ipairs(okAll and type(all) == "table" and all or {}) do
		local cmd = type(info) == "table" and info.command
		if type(cmd) == "string" and cmd:lower():find("classcolor") then
			found = found + 1
			Say(("  cvar %s = %s (default %s): %s"):format(cmd, tostring(GetCVar(cmd)), tostring(Ask(GetCVarDefault, cmd)),
				tostring(info.help)))
		end
	end
	Say(("  %d ClassColor settings listed (C_Console.GetAllCommands %s)"):format(found, okAll and "read" or tostring(all)))
	if not TargetIsFriendlyPlayer() then
		r:WaitFor("TARGET a friendly PLAYER (click one, not an NPC). Then HANDS OFF.", { check = TargetIsFriendlyPlayer })
	end
	r:Prompt("Hands off: checking.", nil, SETTLE, nil, true)
	r:Sleep(SETTLE)
	-- "The plate's" on every row a player's name can take it from (the keys put back after).
	r:Set("plateNameColour", false)
	r:Set(ns.NameLookKey("Friends", "Colour"), false)
	r:Set(ns.NameLookKey("Enemies", "Colour"), false)
	if ns.RefreshPlateNameStyle then pcall(ns.RefreshPlateNameStyle) end
	local rows = {}
	for _, row in ipairs({ "all", "Friends", "Enemies" }) do
		local value, from = ns.NameLookValue(row, "Colour")
		rows[#rows + 1] = ("%s=%s (from %s)"):format(row, tostring(value), tostring(from))
	end
	Say("  Color by now: " .. table.concat(rows, ", ") .. "; Friends " .. tostring((ns.NameLookValue("Friends", "Friends"))))
	-- 1: a friendly player, the game's Use Class Color for Names 1 then 0.
	local plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target")
	if not plate then
		Say("  no plate on your target: the friendly half isn't read (target one nearer, in view)")
	else
		for _, value in ipairs({ "1", "0" }) do
			pcall(SetCVar, CLASS_CVAR_FRIEND, value)
			r:Sleep(1.5)
			Say(("  friendly: %s set to %s, reads %s"):format(CLASS_CVAR_FRIEND, value, tostring(GetCVar(CLASS_CVAR_FRIEND))))
			plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target") or plate
			ReadNameColors("target", plate, "friendly player, Color by The plate's, setting " .. value)
			r:Shot("friendly player, The plate's, game setting " .. value, { behind = ns.PlateNameText and ns.PlateNameText(plate) })
		end
	end
	-- 3: Color by "The game's" (built 2026-12-15): the same player follows the
	-- setting, and flipping it with the plate up redraws the name at once.
	if plate then
		r:Set("plateNameColour", "game")
		r:Set(ns.NameLookKey("Friends", "Colour"), "game")
		if ns.RefreshPlateNameStyle then pcall(ns.RefreshPlateNameStyle) end
		for _, value in ipairs({ "1", "0", "1" }) do
			pcall(SetCVar, CLASS_CVAR_FRIEND, value)
			r:Sleep(1.5)
			plate = C_NamePlate.GetNamePlateForUnit and Ask(C_NamePlate.GetNamePlateForUnit, "target") or plate
			local ours = Rgb(ns.PlateNameText and ns.PlateNameText(plate), "GetTextColor")
			local okClass, _, class = pcall(UnitClass, "target")
			local cc = okClass and class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
			local want = value == "1" and cc and { cc.r, cc.g, cc.b } or { 1, 1, 1 }
			r:Verdict(SameColor(ours, want) == "yes", ("The game's, setting %s: ours %s, wanted %s (%s)"):format(value,
				Fmt(ours), Fmt(want), value == "1" and "class color" or "the game's own name color"))
			r:Shot("friendly player, The game's, game setting " .. value, { behind = ns.PlateNameText and ns.PlateNameText(plate) })
		end
	end
	-- 2: an enemy player (any plate up), nameplateShowClassColor 1 then 0.
	if not FirstEnemyPlayerPlate() then
		Say("  no enemy player plate up: the enemy half isn't read (fine; the game's source has no names-only enemy setting)")
	else
		for _, value in ipairs({ "1", "0" }) do
			pcall(SetCVar, "nameplateShowClassColor", value)
			r:Sleep(1.5)
			Say(("  enemy: nameplateShowClassColor set to %s, reads %s"):format(value, tostring(GetCVar("nameplateShowClassColor"))))
			local nowUnit, nowPlate = FirstEnemyPlayerPlate()
			if nowUnit then ReadNameColors(nowUnit, nowPlate,"enemy player, Color by The plate's, nameplateShowClassColor " .. value) end
		end
	end
	Say("  put back by the kit: " .. CvarNow())
end }

-- self (2026-12-27, a player: the Target row on Always for both, their target
-- shows a name and no nameplate; the target may be their own character): with
-- friendly player nameplates on, does the game give YOU one while you're your
-- own target, and what shows then? CineMode on, then off. The control: other
-- friendly players' plates up are counted, so "none" can't be the setting.
steps[#steps + 1] = { key = "self", title = "a nameplate for yourself, as your own target",
	proven = "friendplates q9a10 2026-12-27: none, CineMode on and off", run = function(r)
	run = run or {}
	run.r = r
	local Steps = ns.TestSteps
	if InCombatLockdown() then return r:Skip("in a fight: the game's plate settings can't change") end
	r:Set("handlePlates", true)
	r:Set("handleNames", true)
	r:Set("plateAlwaysYourTarget", true)
	r:Set("nameAlwaysYourTarget", true)
	local function OnYourself() return Ask(UnitExists, "target") and Ask(UnitIsUnit, "target", "player") or false end
	if not OnYourself() then
		r:WaitFor("Target yourself", { check = OnYourself, buttons = { { kind = "targetself" } } })
	end
	for _, cine in ipairs({ true, false }) do
		if not Steps.Cine(r, cine) then return end
		pcall(SetCVar, "nameplateShowFriendlyPlayers", "1")
		pcall(SetCVar, "nameplateShowAll", "1")
		r:Prompt("Hands off: checking.", nil, 3, nil, true)
		r:Sleep(3)
		local where = cine and "CineMode on" or "CineMode off"
		if not OnYourself() then return r:Fail(where .. ": you're not your own target any more") end
		local byTarget = Ask(C_NamePlate.GetNamePlateForUnit, "target")
		local byPlayer = Ask(C_NamePlate.GetNamePlateForUnit, "player")
		local others = FriendPlateCount()
		Say(("  %s: nameplateShowFriendlyPlayers %s, nameplateShowAll %s, UnitNameOwn %s; plates up %d, %d other friendly players'"):format(
			where, tostring(GetCVar("nameplateShowFriendlyPlayers")), tostring(GetCVar("nameplateShowAll")),
			tostring(GetCVar("UnitNameOwn")), #Plates(), others))
		Say(("  %s: your plate by target %s, by player %s; selection color %s; PvP %s"):format(where,
			byTarget and "YES" or "none", byPlayer and "YES" or "none",
			Fmt((function()
				local ok, cr, cg, cb = pcall(UnitSelectionColor, "target")
				return ok and type(cr) == "number" and { cr, cg, cb } or nil
			end)()), tostring(Ask(UnitIsPVP, "player"))))
		if GetCVar("nameplateShowFriendlyPlayers") ~= "1" then
			r:Fail(where .. ": friendly player nameplates aren't on, so this can't answer")
		else
			r:Verdict(not byTarget and not byPlayer, where .. ": the game gives you no nameplate as your own target")
		end
		r:Shot(where .. ", you're your target: a name over you, a nameplate, the ring's color?")
	end
end }

-- option (B227, 2026-12-27): your target without its nameplate by one of the game's own options: the Target line and
-- /cine why name it, live, the player's own values back after. Every mix offline: Tools/offline/targetoption.lua.
local OPTION_CVARS = { "nameplateShowFriendlyPlayers", "nameplateShowOnlyNameForFriendlyPlayerUnits", "nameplateShowAll" }
local function OptionsBack(own)
	for _, cvar in ipairs(OPTION_CVARS) do if own[cvar] ~= nil then ns.follow.SetGame(cvar, own[cvar] == "1") end end
end
steps[#steps + 1] = { key = "option", title = "the game's option that keeps your target's nameplate off, by name",
	proven = "friendplates q917a 2026-12-27: named on the page and in /cine why, 20 of 20", run = function(r)
	run = run or {}
	run.r = r
	local Steps, follow = ns.TestSteps, ns.follow
	Steps.Need(r, "outOfFight", { ask = "Leave the fight first" })
	for _, key in ipairs({ "handlePlates", "handleNames", "plateAlwaysYourTarget", "nameAlwaysYourTarget", "followFriendlyPlates",
		"followFriendlyNames" }) do r:Set(key, true) end
	local own = {}
	for _, cvar in ipairs(OPTION_CVARS) do own[cvar] = follow.Own(cvar) end
	r:Keep("optionOwn", own)
	if not TargetIsFriendlyPlayer() then
		r:WaitFor("TARGET a friendly PLAYER near you (click one, not an NPC). Then HANDS OFF.", { check = TargetIsFriendlyPlayer })
	end
	if not Steps.Cine(r, true) then return end
	local PLAYERS, ONLY, ALWAYS = OPTION_CVARS[1], OPTION_CVARS[2], OPTION_CVARS[3]
	for _, each in ipairs({
		{ "friendly player nameplates off", false, false, PLAYERS, "Off in game" },
		{ "only names on", true, true, ONLY, "Name only" },
		{ "neither in the way", true, false, nil, "Always" },
	}) do
		local label, players, only, want, cellWant = unpack(each, 1, 5)
		follow.SetGame(ALWAYS, true)
		follow.SetGame(PLAYERS, players)
		follow.SetGame(ONLY, only)
		r:Prompt("Hands off: " .. label .. ".", nil, 3, nil, true)
		r:Sleep(3)
		if not TargetIsFriendlyPlayer() then return r:Fail(label .. ": your target is gone") end
		local name = want and follow.OptionName(want)
		Say(("  %s: the game now %s %s, %s %s; plate %s; the option's name %s"):format(label, PLAYERS, tostring(GetCVar(PLAYERS)), ONLY,
			tostring(GetCVar(ONLY)), Ask(C_NamePlate.GetNamePlateForUnit, "target") and "YES" or "none", tostring(name)))
		local function Named(reasons)
			for _, reason in ipairs(reasons or {}) do if reason.text:find("so your target", 1, true) then return reason.text end end return nil
		end
		local _, all = ns.PlatesWhy()
		local mine
		for _, item in ipairs(ns.PlateItemsWhy()) do mine = mine or Named(item.reasons) end
		r:Verdict(name and Named(all) ~= nil and Named(all):find(name, 1, true) ~= nil or not name and Named(all) == nil,
			label .. ": /cine why's Nameplates row says " .. tostring(Named(all)))
		r:Verdict(name and mine ~= nil and mine:find(name, 1, true) ~= nil or not name and mine == nil,
			label .. ": /cine why's own line for them says " .. tostring(mine))
		r:Shot(label .. ": what shows over your target")
		ns.OpenOptions("Nameplates")
		r:Sleep(1.2)
		local P = ns.showPages.Nameplates
		local reason, cell = P.page.targetReason, P.lineOf.target.cells.plates
		r:Verdict(ns.PageOnScreen("Nameplates"), label .. ": the page is on screen")
		local said = reason:IsVisible() and reason.words:GetText() or nil
		r:Verdict(said == name, label .. ": the line under Target says " .. tostring(said))
		r:Verdict(cell.full == ns.L[cellWant], label .. ": the Target cell says " .. tostring(cell.full))
		if said then r:Verdict(reason.words:IsTruncated() ~= true, label .. ": the option's name isn't cut") end
		r:Shot(label .. ": the Target line", { behind = SettingsPanel })
		ns.TestKit.CloseSettings()
		r:Sleep(0.5)
	end
	OptionsBack(own)
	r:Sleep(1)
	for _, cvar in ipairs(OPTION_CVARS) do
		r:Verdict(tostring(follow.Own(cvar)) == tostring(own[cvar]), cvar .. ": yours back, " .. tostring(own[cvar]))
	end
end }

ns.TestKit.Define({
	name = "friendplates",
	key = "friendPlates",
	title = "Friend plates test",
	about = "friendly players' plates held only where rows want them (or your target is one), CineMode on",
	needs = "A busy city spot with lots of players, out of a fight",
	cineMode = true, -- (the plates checked are CineMode's: step 1 asks for it on)
	cvars = { "nameplateShowFriendlyPlayers", FRIEND_NAME_CVAR, STACK_CVAR, "nameplatePlayerMaxDistance",
		"nameplateUseClassColorForFriendlyPlayerUnitNames", "nameplateShowClassColor", "nameplateShowFriendlyClassColor",
		"nameplateShowAll" },
	files = { "UI/ShowHeads.lua", "Plates/FollowGame.lua", "Effects.lua", "Plates/PlateSleep.lua", "Core.lua" },
	finish = function()
		meter:Hide()
		m = nil
		if run then Turn(false) end
		run = nil
	end,
	putBack = function(extra)
		if type(extra) == "table" and type(extra.optionOwn) == "table" then OptionsBack(extra.optionOwn) end
		if CinematicDB.friendPlatesRange then
			pcall(SetCVar, "nameplatePlayerMaxDistance", CinematicDB.friendPlatesRange)
			CinematicDB.friendPlatesRange = nil
			return "players' plate range put back"
		end
		if CinematicDB.friendPlatesTurning then
			pcall(MoveViewLeftStop)
			CinematicDB.friendPlatesTurning = nil
			return "the camera's turning stopped"
		end
		return "nothing of its own"
	end,
	steps = steps,
})
