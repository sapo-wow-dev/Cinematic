-- /cine debug plateclick: a nameplate you can't see takes no clicks
-- (Plates/PlateClicks.lua). No mouse: the mouseover finds a unit's body too,
-- and units move (runs qa8d7 to q6376). Each plate is asked instead: the game
-- answers GetHitTestPoints with an empty list for a cleared plate, and refuses
-- ("restricted regions") for one that has a hit area (run qbea9, which also
-- showed a cleared plate takes no mouse). Out of combat, plates in view, a
-- weak mob nearby.
--   1 fade   hands off: CineMode off, on (hidden plates have no hit area),
--            off again (all given back within 0.2 s), turned round half way
--   2 fight  attack a mob: every plate given back as the fight starts,
--            nothing blocked, hidden ones cleared again after
-- CineMode put back at the end. Dev copy only.
local _, ns = ...

-- Every plate but your own and the game's name-only ones (it clears those
-- itself), counted by how it looks and whether it has a hit area.
local function Count(r, label)
	local own = C_NamePlate.GetNamePlateForUnit("player")
	local c = { shown = 0, shownArea = 0, hidden = 0, hiddenArea = 0, fading = 0, fadingArea = 0 }
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local frame = plate.UnitFrame
		local okName, nameOnly = pcall(function() return frame:IsShowOnlyName() end)
		if plate ~= own and frame and not (okName and nameOnly) then
			local ok, points = pcall(plate.GetHitTestPoints, plate)
			local area = not ok or #points > 0
			local alpha = frame:GetEffectiveAlpha()
			local how = alpha >= 0.99 and "shown" or alpha <= 0.01 and "hidden" or "fading"
			c[how] = c[how] + 1
			if area then c[how .. "Area"] = c[how .. "Area"] + 1 end
		end
	end
	r:Log(("%s: shown %d (%d with a hit area), hidden %d (%d), fading %d (%d); in CineMode %s %s, bar %s"):format(label,
		c.shown, c.shownArea, c.hidden, c.hiddenArea, c.fading, c.fadingArea, tostring(ns.lastCinematic and true or false),
		ns.lastCinematic and "" or tostring(ns.cineOffCode),
		tostring(_G.ActionButton1 and _G.ActionButton1:IsMouseClickEnabled())))
	return c
end

local function CineMode(on)
	if (ns.IsCineModeOn() and true or false) ~= on then Cinematic_ToggleCineMode() end
end

local function AllHaveArea(c)
	return c.shownArea == c.shown and c.hiddenArea == c.hidden and c.fadingArea == c.fading
		and c.shown + c.hidden + c.fading > 0
end

ns.TestKit.Define({
	name = "plateclick",
	key = "plateClickTest",
	title = "Click-through nameplates",
	about = "a hidden plate has no hit area, through CineMode's fades and a fight",
	needs = "Out of combat, plates in view and a weak mob nearby",
	settings = { "handlePlates", "plateAlwaysYourMouseover", "nameAlwaysYourMouseover" },
	cvars = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowFriendlyNPCs" },
	cineMode = true,
	gamepad = false,
	context = function()
		return ("CineMode %s, Nameplates page %s, PlateClicks %s"):format(tostring(ns.IsCineModeOn()),
			tostring(ns.db.handlePlates), tostring(ns.PlateClicks ~= nil))
	end,
	putBack = function(extra)
		if extra.cine ~= nil then
			CineMode(extra.cine)
			return "CineMode " .. (extra.cine and "on" or "off") .. " as before"
		end
		return "nothing of its own"
	end,
	steps = {
		{ key = "fade", title = "hands off: every plate through CineMode's fades", run = function(r)
			r:Require(ns.PlateClicks, "PlateClicks loaded")
			r:Require(not InCombatLockdown(), "out of combat")
			r:Keep("cine", ns.IsCineModeOn() and true or false)
			r:Set("plateAlwaysYourMouseover", false)
			r:Set("nameAlwaysYourMouseover", false)
			CineMode(false)
			r:Sleep(3)
			local c = Count(r, "CineMode off")
			r:Verdict(AllHaveArea(c), "CineMode off: every plate has its hit area")
			CineMode(true)
			r:Sleep(4)
			c = Count(r, "CineMode on, settled")
			r:Verdict(c.hidden > 0, ("CineMode hides plates here (%d)"):format(c.hidden))
			r:Verdict(c.hiddenArea == 0, ("no hidden plate has a hit area (%d do)"):format(c.hiddenArea))
			r:Verdict(c.shownArea == c.shown, "every plate still shown has one")
			CineMode(false)
			r:Sleep(0.2)
			c = Count(r, "0.2 s into the fade in")
			r:Verdict(AllHaveArea(c), "all given back within 0.2 s of the fade in starting")
			r:Sleep(3)
			c = Count(r, "CineMode off again")
			r:Verdict(AllHaveArea(c), "and still there once shown")
			CineMode(true)
			r:Sleep(0.5)
			Count(r, "turning round, 0.5 s out")
			CineMode(false)
			r:Sleep(0.3)
			c = Count(r, "turned back, 0.3 s in")
			r:Verdict(AllHaveArea(c), "turned round half way: every plate has its hit area")
		end },
		{ key = "fight", title = "a fight: plates given back, cleared after", run = function(r)
			r:Require(ns.PlateClicks, "PlateClicks loaded")
			r:Keep("cine", ns.IsCineModeOn() and true or false)
			CineMode(true)
			-- (Run q36c9: the only plate there was one CineMode keeps up, so the
			-- fight started with nothing cleared and proved nothing.)
			r:WaitFor("Go where a nameplate is hidden, with a weak mob nearby. Don't attack yet", { check = function()
				return ns.PlateClicks.Count() > 0
			end })
			r:Sleep(1)
			local c = Count(r, "before the fight")
			r:Verdict(c.hidden > 0 and c.hiddenArea == 0, "hidden plates have no hit area before the fight")
			ns.TestSteps.Need(r, "fight")
			r:Sleep(0.5)
			c = Count(r, "in the fight")
			r:Verdict(AllHaveArea(c), ("in the fight: every plate has its hit area (%d on our list)"):format(
				ns.PlateClicks.Count()))
			ns.TestSteps.Need(r, "outOfFight")
			r:Sleep(8)
			c = Count(r, "8 s after the fight")
			r:Verdict(c.hiddenArea == 0, "hidden plates cleared again after")
		end },
	},
})
