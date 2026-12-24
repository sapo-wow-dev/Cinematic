-- /cine debug namepulse: why a fighting mob's name (and the ring under it) pulses red / orange
-- (the user's video 2026-12-23 07-51-58: a Timber Wolf, yellow before the fight, then red <-> orange about
-- once a second while auto-attacking; name and ring in step). Sampled 4x a second for 12 s on the target:
-- the game's own reads (UnitSelectionColor and Type plain and extended, UnitReaction, UnitThreatSituation,
-- who it targets) next to the colors on screen (our name text, the game's plate name, the plate's bar), and
-- every write to those two texts' colors with its caller (hooked on this plate's texts, inert after).
-- Steps: 1 setup, 2 CineMode on (attack off then on), 3 CineMode off (the same).
-- Into CinematicDB.nameColorPulseTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local EVERY = 0.25
local UnitSelectionType = _G.UnitSelectionType -- (not in luacheck's list of the game's calls)

local function Rgb(r, g, b)
	if issecretvalue and (issecretvalue(r) or issecretvalue(g) or issecretvalue(b)) then return "secret" end
	if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return Steps.Show(r) end
	return ("%.2f,%.2f,%.2f"):format(r, g, b)
end

-- Several values of one call, each shown on its own (a secret as "secret", an error as "err").
local function Say(fn, ...)
	local out = { pcall(fn, ...) }
	if not out[1] then return "err" end
	if #out == 1 then return "nil" end
	local parts = {}
	for i = 2, #out do parts[#parts + 1] = Steps.Show(out[i]) end
	return table.concat(parts, "/")
end

local function RgbOf(fn, ...)
	local ok, r, g, b = pcall(fn, ...)
	if not ok then return "err" end
	return Rgb(r, g, b)
end

-- Auto-attack on, from the game's own events (Frames.lua:16800 reads it the same way); IsCurrentSpell(6603)
-- errored on the first run, so it is only logged next to it.
local swinging = false
do
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("PLAYER_ENTER_COMBAT")
	watcher:RegisterEvent("PLAYER_LEAVE_COMBAT")
	watcher:SetScript("OnEvent", function(_, event) swinging = event == "PLAYER_ENTER_COMBAT" end)
end

local hooked = setmetatable({}, { __mode = "k" }) -- [texture] = true: hooked once
local changes, active, t0 = {}, false, 0
local last = {}

local function Hook(texture, method, label)
	if not texture or hooked[texture] or not texture[method] then return end
	hooked[texture] = true
	hooksecurefunc(texture, method, function(_, r, g, b)
		if not active then return end
		local now = Rgb(r, g, b)
		if last[label] == now then return end -- (the same color written again: not a change)
		last[label] = now
		local ok, where = pcall(debugstack, 2, 3, 0)
		changes[#changes + 1] = ("t=%.2f %s <- %s  from %s"):format(GetTime() - t0, label, now,
			ok and tostring(where):gsub("%s*\n%s*", " | "):sub(1, 220) or "?")
	end)
end

-- One phase of samples on the target: the game's reads next to the colors drawn, and every write to them.
local function Sample(r, phase, seconds)
	local unit = "target"
	local plate = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
	local frame = plate and plate.UnitFrame
	local ours = plate and ns.PlateNameText and ns.PlateNameText(plate)
	r:Log(("%s: plate %s, our name text %s, the game's name %s, bar %s, combat %s, interact distance 3: %s"):format(
		phase, plate and "yes" or "NONE", ours and "drawn" or "none", frame and frame.name and "yes" or "no",
		frame and frame.healthBar and "yes" or "no", tostring(InCombatLockdown()), Say(CheckInteractDistance, unit, 3)))
	wipe(changes); wipe(last)
	t0, active = GetTime(), true
	Hook(ours, "SetTextColor", "ours.SetTextColor")
	Hook(frame and frame.name, "SetVertexColor", "game.name.SetVertexColor")
	Hook(frame and frame.name, "SetTextColor", "game.name.SetTextColor")
	Hook(frame and frame.healthBar, "SetStatusBarColor", "bar.SetStatusBarColor")
	local n, plain, selColors, seen = 0, 0, {}, {}
	while GetTime() - t0 < seconds do
		n = n + 1
		local sel = RgbOf(UnitSelectionColor, unit)
		local selExt = RgbOf(UnitSelectionColor, unit, true)
		if sel ~= "secret" and sel ~= "err" then plain = plain + 1 end
		if not seen[selExt] then seen[selExt] = true selColors[#selColors + 1] = selExt end
		local oursColor = ours and RgbOf(ours.GetTextColor, ours) or "no text"
		local gameName = frame and frame.name and RgbOf(frame.name.GetTextColor, frame.name) or "no name"
		local bar = frame and frame.healthBar and RgbOf(frame.healthBar.GetStatusBarColor, frame.healthBar) or "no bar"
		r:Log(("%s s%02d t=%.2f combat=%s swing=%s cur=%s sel=%s ext=%s type=%s/%s react=%s threat=%s tgtIsMe=%s | ours=%s gameName=%s bar=%s"):format(
			phase, n, GetTime() - t0, Say(UnitAffectingCombat, unit), tostring(swinging), Say(C_Spell.IsCurrentSpell, 6603), sel, selExt,
			Say(UnitSelectionType, unit), Say(UnitSelectionType, unit, true), Say(UnitReaction, unit, "player"),
			Say(UnitThreatSituation, "player", unit), Say(UnitIsUnit, unit .. "target", "player"),
			oursColor, gameName, bar))
		r:Sleep(EVERY)
	end
	active = false
	r:Log(("%s: writes to the colors: %d"):format(phase, #changes))
	for i = 1, math.min(#changes, 60) do r:Log("  " .. changes[i]) end
	r:Log(("%s: distinct extended selection colors seen: %d (%s)"):format(phase, #selColors, table.concat(selColors, " | ")))
	r:Verdict(plain >= n * 0.3, ("%s: %d samples, %d with a plain selection color"):format(phase, n, plain))
end

-- One CineMode state: auto-attack off 4 s, then on 8 s (the user turns it), samples and shots of both (the whole
-- screen, for the ring under the mob, and the name with a backing). The user, 2026-12-23: "do it in and out of CineMode".
local function Phase(r, cine)
	local tag = cine and "CINE ON" or "CINE OFF"
	if not Steps.Cine(r, cine) then return end
	if swinging then
		r:WaitFor(("%s: turn auto-attack OFF (press the attack key again), out of melee range. It goes on by itself."):format(tag),
			{ check = function() return not swinging end })
	else
		r:WaitFor(("%s: stand OUT of melee range (10 to 25 yards) of the target, out of combat, auto-attack OFF. Click Ready."):format(tag),
			{ buttons = { "Ready" } })
	end
	local function Shots(label)
		local plate = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
		local ours = plate and ns.PlateNameText and ns.PlateNameText(plate)
		r:Shot(("%s %s, whole screen"):format(tag, label))
		r:Shot(("%s %s, the name"):format(tag, label), ours and { behind = ours } or nil)
	end
	Shots("attack off")
	Sample(r, tag .. " off", 4)
	r:WaitFor(("%s: turn auto-attack ON (your attack key) and keep still. It goes on by itself."):format(tag),
		{ check = function() return swinging end })
	Sample(r, tag .. " on", 8)
	Shots("attack on")
end

ns.TestKit.Define({
	name = "namepulse",
	key = "nameColorPulseTest",
	title = "Name color pulse",
	about = "a targeted mob's name and ring pulse red / orange out of range with auto-attack on: color reads next to what's drawn",
	needs = "An enemy mob (a Timber Wolf, like the video) you can stand 10-25 yards from, out of combat; you turn auto-attack on yourself",
	cineMode = true, -- (the video was with CineMode on; the step turns it on and the run keeps it)
	files = { "Plates/PlateParts.lua" },
	cvars = { "nameplateShowEnemies", "nameplateThreatDisplay", "nameplateUseClassColorForFriendlyPlayerUnitNames" },
	context = function() return "name color pulse: sample the target while fighting" end,
	steps = {
		{ key = "setup", title = "CineMode on, an enemy targeted", run = function(r)
			if not Steps.Cine(r, true) then return end
			Steps.Need(r, "enemyTarget")
			local unit = "target"
			r:Log(("target: %s, reaction %s, selection type %s, color %s"):format(
				Say(UnitName, unit), Say(UnitReaction, unit, "player"), Say(UnitSelectionType, unit),
				RgbOf(UnitSelectionColor, unit)))
		end },
		-- (The user, 2026-12-23: it happens OUT of combat and OUT of melee range. The first run stood in
		-- melee range with auto-attack off: nothing flipped in 47 samples, sel stayed 1,0,0.)
		-- (Run 5: the video's mob was NEUTRAL, yellow at rest, then red <-> orange while fought. Runs 1-4 only
		-- sampled a static neutral boar and a hostile spider, never a neutral mob pulled and fought.)
		{ key = "neutral", title = "a neutral mob pulled and fought in melee", run = function(r)
			if not Steps.Cine(r, true) then return end
			r:WaitFor("Target a Timber Wolf (neutral, a yellow name, like the video). It goes on by itself.",
				{ check = function()
					local ok, reaction = pcall(UnitReaction, "target", "player")
					return ok and Steps.Num(reaction) == 4
				end })
			r:Log(("target: %s, reaction %s, selection type %s"):format(Say(UnitName, "target"),
				Say(UnitReaction, "target", "player"), Say(UnitSelectionType, "target")))
			Sample(r, "NEUTRAL rest", 3)
			-- (The user, 2026-12-23: it happens OUT of combat and OUT of melee range, with auto-attack on, on a
			-- Timber Wolf (Forever, not a quest mob). Before the pull, so nothing here is a fight.)
			r:WaitFor("Stay OUT of melee range (10 to 25 yards) of it, out of combat, and turn auto-attack ON. Click Ready.",
				{ buttons = { "Ready" } })
			r:Log(("auto-attack on (from the events): %s, combat %s, target %s"):format(tostring(swinging),
				tostring(InCombatLockdown()), Say(UnitName, "target")))
			do
				local plate = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
				local ours = plate and ns.PlateNameText and ns.PlateNameText(plate)
				r:Shot("NEUTRAL out of range, attack on, whole screen")
				r:Shot("NEUTRAL out of range, attack on, the name", ours and { behind = ours } or nil)
			end
			Sample(r, "NEUTRAL out of range attack", 10)
			r:WaitFor("Pull it and fight it in melee with auto-attack, and keep fighting about 20 s. It goes on by itself.",
				{ check = function() return InCombatLockdown() and swinging end })
			local function Shots(label)
				local plate = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
				local ours = plate and ns.PlateNameText and ns.PlateNameText(plate)
				r:Shot("NEUTRAL " .. label .. ", whole screen")
				r:Shot("NEUTRAL " .. label .. ", the name", ours and { behind = ours } or nil)
			end
			Sample(r, "NEUTRAL fight A", 8)
			Shots("fight A")
			Sample(r, "NEUTRAL fight B", 8)
			Shots("fight B")
		end },
		{ key = "cineon", proven = "namepulse run 4 (qc2db): nothing flips in any state, hostile spider", title = "CineMode ON: attack off, then attack on, with shots", run = function(r) Phase(r, true) end },
		{ key = "cineoff", proven = "namepulse run 4 (qc2db): nothing flips, a real fight included; no plates with CineMode off", title = "CineMode OFF: attack off, then attack on, with shots", run = function(r) Phase(r, false) end },
	},
})
