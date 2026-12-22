-- /cine debug platenums: do the seconds show on a debuff of yours on an enemy's
-- name plate, and what moves them? (Support case 2026-12-22: "is there a way to
-- turn on the number for a debuff I put on a target?"; the player's reply
-- first said the game's Show Numbers for Cooldowns (CVar countdownForCooldowns)
-- did it: the user saw the number with it at 0, so nothing is assumed.)
-- Ledger: Tools/tests/plate-debuff-numbers.md. Steps:
--   1 setup   client, Plates Style on or off, the setting involved
--   2 target  waits for your debuff on the target's plate (you put it on, any
--             debuff of a minute or less, then stand still)
--   3 asis    proven in run 1 (qd288), left out
--   4 matrix  countdownForCooldowns 0 vs 1 (Debuff numbers on): which icon
--             shows a number, compared icon by icon
--   5 back    Debuff numbers off, then on again: do the numbers come back by
--             themselves, and if not, after you refresh the debuff?
--   6 cine    CineMode on from numbers showing: still showing, and after a refresh
-- A step waits again if the debuff ran out. Your CVar and setting put back.
-- Into CinematicDB.plateNumsTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local CVAR = "countdownForCooldowns"
local CVARS = { "countdownForCooldowns", "nameplateEnemyNpcAuraDisplay", "nameplateEnemyPlayerAuraDisplay",
	"nameplateShowAllPersonalAuras", "nameplateShowDebuffsOnFriendly", "nameplateAuraScale" }

-- The plate of the target, or nil.
local function TargetPlate()
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return nil end
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	if not (ok and type(plates) == "table") then return nil end
	for _, plate in ipairs(plates) do
		local unit = Steps.UnitOf(plate)
		if unit and ns.Flag(UnitIsUnit(unit, "target")) then return plate, unit end
	end
end

-- The shown aura icons of a list frame (each has .Icon and .Cooldown).
local function Icons(list)
	local out = {}
	if not (list and list.GetChildren) then return out end
	for _, kid in ipairs({ list:GetChildren() }) do
		local ok, shown = pcall(kid.IsShown, kid)
		if ok and shown == true and kid.Icon and kid.Cooldown then out[#out + 1] = kid end
	end
	return out
end

-- Every icon on the target's plate: { kind = "debuff"|"crowd"|"buff", icon = frame }.
local function PlateIcons()
	local plate, unit = TargetPlate()
	local auras = plate and plate.UnitFrame and plate.UnitFrame.AurasFrame
	if not auras then return {}, plate, unit end
	local all = {}
	for _, pair in ipairs({ { "debuff", auras.DebuffListFrame }, { "crowd", auras.CrowdControlListFrame },
		{ "buff", auras.BuffListFrame } }) do
		for _, icon in ipairs(Icons(pair[2])) do all[#all + 1] = { kind = pair[1], icon = icon } end
	end
	return all, plate, unit, auras
end

local function Count(list, kind)
	local n = 0
	for _, entry in ipairs(list) do if entry.kind == kind then n = n + 1 end end
	return n
end

-- What one icon's game countdown looks like: the font string's shown state and text,
-- the cooldown's own hide flag, as strings.
local function Look(entry)
	local cd = entry.icon.Cooldown
	local fs
	if cd.GetCountdownFontString then
		local ok, got = pcall(cd.GetCountdownFontString, cd)
		fs = ok and got or nil
	end
	local function Read(obj, method)
		if not (obj and obj[method]) then return "n/a" end
		local ok, v = pcall(obj[method], obj)
		return ok and Steps.Show(v) or ("err " .. tostring(v))
	end
	local text = Read(fs, "GetText")
	local fsShown = Read(fs, "IsShown")
	local hideFlag = Read(cd, "GetHideCountdownNumbers")
	local visible = fsShown == "true" and text ~= "" and text ~= "nil" and text ~= "n/a" and text ~= nil
	return visible, ("%s: text=%s fsShown=%s fsAlpha=%s hideFlag=%s cooldownShown=%s"):format(
		entry.kind, text, fsShown, Read(fs, "GetEffectiveAlpha"), hideFlag, Read(cd, "IsShown")), text
end

-- Waits until the target's plate shows a debuff or crowd control icon.
local function NeedDebuff(r, why)
	local function Ready()
		local all = PlateIcons()
		return (Count(all, "debuff") + Count(all, "crowd")) > 0 and "found" or nil
	end
	if Ready() then return true end
	r:WaitFor((why or "Target an enemy and put a debuff of yours on it") ..
		" (one that lasts a minute or less, a damage-over-time or a root), then stand still.",
		{ check = Ready })
	return Ready() ~= nil
end

-- One reading: logs every icon; returns how many show a number, how many icons, and
-- which kinds show one ("debuff", "crowd"), so two readings are compared icon by icon,
-- never by a count (run qd288: the root ran out between two readings and the counts differed).
local function Reading(r, label)
	local all = PlateIcons()
	local shown, lines, kinds = 0, {}, {}
	for _, entry in ipairs(all) do
		local visible, line = Look(entry)
		if visible then shown = shown + 1 kinds[entry.kind] = true end
		lines[#lines + 1] = line
	end
	r:Log(("%s: %d icon(s) (debuff %d, crowd %d, buff %d), numbers showing on %d"):format(
		label, #all, Count(all, "debuff"), Count(all, "crowd"), Count(all, "buff"), shown))
	for _, line in ipairs(lines) do r:Log("    " .. line) end
	return shown, #all, kinds
end

-- The plate's aura frame, for a shot's background.
local function AurasOfTarget()
	local plate = TargetPlate()
	return plate and plate.UnitFrame and plate.UnitFrame.AurasFrame
end

local results = {}
local originalCvar -- (your CVar as the run found it)

ns.TestKit.Define({
	name = "platenums",
	key = "plateNumsTest",
	title = "Plate debuff numbers",
	about = "do the seconds show on a debuff of yours on an enemy plate, with the game's cooldown numbers 0 or 1 and Debuff numbers on or off",
	needs = "A target you can put a debuff on (a damage-over-time or a root, a minute or less), out of a fight is fine",
	cvars = CVARS,
	settings = { "plateAuraNumbers" },
	files = { "Plates/PlateLayout.lua", "Dev/PlateDebuffNumbersTest.lua" },
	putBack = function(extra)
		local was = type(extra) == "table" and extra.countdownCvar
		if was ~= nil and was ~= "<nil>" then pcall(SetCVar, CVAR, was) end
		results = {}
		return CVAR .. " back to " .. tostring(was)
	end,
	steps = {
		{ key = "setup", title = "client, Plates Style, the CVars", run = function(r)
			originalCvar = GetCVar(CVAR)
			r:Keep("countdownCvar", originalCvar)
			r:Log(("Plates Style on (handlePlateStyle): %s; plateAuraNumbers %s; RefreshPlateAuraLooks %s"):format(
				tostring(ns.StyleOn and ns.StyleOn("handlePlateStyle")), tostring(ns.db.plateAuraNumbers),
				tostring(ns.RefreshPlateAuraLooks ~= nil)))
			r:Verdict(ns.RefreshPlateAuraLooks ~= nil and C_NamePlate ~= nil, "the plate aura refresh and the plate API are there")
		end },
		{ key = "target", title = "your debuff on the target's plate", run = function(r)
			if not NeedDebuff(r) then r:Fail("no debuff on the target's plate") return end
			r:Sleep(1)
			local _, total = Reading(r, "found")
			r:Verdict(total > 0, "the target's plate shows aura icons")
		end },
		{ key = "asis", proven = "platenums run 1 (qd288): CVar 0, Debuff numbers on: numbers showing on the debuff and crowd icons",
			title = "your settings as they are", run = function(r)
			if not NeedDebuff(r, "The debuff ran out. Put it on again") then r:Skip("no debuff") return end
			results.asisKinds = select(3, Reading(r, ("as is (%s=%s, plateAuraNumbers=%s)"):format(CVAR, tostring(GetCVar(CVAR)),
				tostring(ns.db.plateAuraNumbers))))
		end },
		{ key = "matrix", proven = "platenums run 2 (qb72e): CVar 0 vs 1 the same on the crowd icon (run 1: the debuff icon)",
			title = "game cooldown numbers 1 vs 0, icon by icon", run = function(r)
			-- (Run qd288 had off too, both CVar values: 0 numbers. Proven: left out.)
			local was = results.asisKinds or {}
			for _, value in ipairs({ "0", "1" }) do
				if not NeedDebuff(r, "The debuff ran out. Put it on again") then r:Skip("no debuff") return end
				pcall(SetCVar, CVAR, value)
				r:Set("plateAuraNumbers", true)
				if ns.RefreshPlateAuraLooks then ns.RefreshPlateAuraLooks() end
				r:Sleep(1.5)
				local _, _, kinds = Reading(r, ("%s=%s, Debuff numbers on"):format(CVAR, value))
				results["kinds" .. value] = kinds
				r:Shot(("%s=%s"):format(CVAR, value), AurasOfTarget() and { behind = AurasOfTarget() } or nil)
			end
			local a, b = results.kinds0 or {}, results.kinds1 or {}
			local same = (a.debuff or false) == (b.debuff or false)
			r:Log("debuff icon shows a number with CVar 0: " .. tostring(a.debuff or false) .. ", with CVar 1: " ..
				tostring(b.debuff or false) .. " (as is " .. tostring(was.debuff or false) .. "); same: " .. tostring(same))
			pcall(SetCVar, CVAR, originalCvar)
		end },
		{ key = "back", title = "Debuff numbers off, then on again", run = function(r)
			-- (Run qd288: on again after off, the next reading showed no number at all. Does the game
			-- bring them back by itself, and when? PlateLayout.lua's AuraLook returns early when nothing
			-- of ours is wanted, so nothing re-runs the game's SetAura for an icon already hidden.)
			if not NeedDebuff(r, "The debuff ran out. Put it on again") then r:Skip("no debuff") return end
			r:Set("plateAuraNumbers", false)
			if ns.RefreshPlateAuraLooks then ns.RefreshPlateAuraLooks() end
			r:Sleep(1.5)
			local off = Reading(r, "Debuff numbers off")
			r:Set("plateAuraNumbers", true)
			if ns.RefreshPlateAuraLooks then ns.RefreshPlateAuraLooks() end
			r:Sleep(1.5)
			local on1 = Reading(r, "Debuff numbers on again, 1.5 s after")
			local came, waited = on1 > 0, 0
			while not came and waited < 20 do
				r:Sleep(1)
				waited = waited + 1
				local all = PlateIcons()
				for _, entry in ipairs(all) do if (Look(entry)) then came = true end end
			end
			r:Log(("numbers back by themselves: %s (after %s s)"):format(tostring(came), came and (on1 > 0 and "1.5" or tostring(waited + 1.5)) or ">21"))
			r:Verdict(off == 0, "off: no number shown")
			r:Verdict(on1 > 0, "on again: the numbers are back 1.5 s after, no waiting for the game (run qb72e: 6.5 s)")
			if not came then
				-- Refresh the debuff: the game's own SetAura runs again for it.
				r:WaitFor("Refresh the debuff (cast it on the target again)", { events = { "UNIT_AURA" },
					filter = function(_, unit) return unit == "target" end })
				r:Sleep(1)
				local after = Reading(r, "after the debuff was refreshed")
				r:Log("numbers back after a refresh of the debuff: " .. tostring(after > 0))
			end
			r:Shot("on again", AurasOfTarget() and { behind = AurasOfTarget() } or nil)
		end },
		{ key = "cine", proven = "platenums run 2 (qb72e): CineMode on, numbers still show",
			title = "CineMode on from numbers showing", run = function(r)
			r:Set("plateAuraNumbers", true)
			if ns.RefreshPlateAuraLooks then ns.RefreshPlateAuraLooks() end
			if not NeedDebuff(r, "The debuff ran out. Put it on again") then r:Skip("no debuff") return end
			r:Sleep(1)
			local before = Reading(r, "before CineMode (numbers showing needed)")
			if before == 0 then
				-- (not showing yet: refresh the debuff so the game's SetAura shows them: the start we need)
				r:WaitFor("Refresh the debuff (cast it on the target again)", { events = { "UNIT_AURA" },
					filter = function(_, unit) return unit == "target" end })
				r:Sleep(1)
				before = Reading(r, "before CineMode, after a refresh")
			end
			if before == 0 then r:Skip("numbers never showed before CineMode: nothing to compare") return end
			if not Steps.Cine(r, true) then return end
			r:Sleep(1.5)
			local on1 = Reading(r, "CineMode on, 1.5 s after")
			r:Verdict(on1 == before, "CineMode on: the numbers that showed still show")
			r:Shot("cinemode on", AurasOfTarget() and { behind = AurasOfTarget() } or nil)
			r:WaitFor("Refresh the debuff once more (cast it on the target again)", { events = { "UNIT_AURA" },
				filter = function(_, unit) return unit == "target" end })
			r:Sleep(1)
			local after = Reading(r, "CineMode on, after the debuff was refreshed")
			r:Log("numbers after a refresh with CineMode on: " .. tostring(after > 0))
		end },
	},
})
