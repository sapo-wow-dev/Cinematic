-- The click areas of FlareUI's data bar as a fight starts and ends (the audit kit's matrix,
-- Tools/offline/matrix.lua; Support/FlareUI.lua's ReadyBarClicks, B308):
--   python -I Tools/offline/run.py Tools/offline/flarebarclicksmatrix.lua < /dev/null
-- FlareUI's secure buttons over the bar's cells are up in a fight as its own Show says: over a bar
-- CineMode keeps hidden they took clicks, unseen. Our code turns their clicks off just before the lock.
-- Dimensions: CineMode, whether it stays on in fights, the row's In combat tick, the row's own key,
-- whether the lock beat the event. The real ns.RowOnNow and ns.FrameForced answer, from saved settings.
-- Each cell: clicks in the fight, then after it; "err" if a button was touched under the lock.
local Matrix = dofile("Tools/offline/matrix.lua")
local locked, fighting = false, false
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	rawset(_G, "FlareUI", {})
end)
wow.Fire("ADDON_LOADED", "FlareUI")
rawset(_G, "InCombatLockdown", function() return locked end)
rawset(_G, "UnitAffectingCombat", function() return fighting end)
local cine = true
ns.IsCineModeOn = function() return cine end

local buttons = {}
for i = 1, 3 do
	buttons[i] = { clicks = true }
	buttons[i].SetMouseClickEnabled = function(self, on)
		if locked then error("ADDON_ACTION_BLOCKED") end
		self.clicks = on and true or false
	end
	rawset(_G, "FlareUIDataBarClick" .. i, buttons[i])
end
rawset(_G, "FlareUIDataBarClick4", false) -- (the stand-in answers every name)
local bar = CreateFrame("Frame", "FlareUI_DataBar", UIParent)
rawset(_G, "FlareUI_DataBar", bar)
local ROW = "addon:flareDataBar"
local entry = { frame = bar, name = "FlareUI_DataBar", group = ROW }

local function Clicks()
	local on = 0
	for _, button in ipairs(buttons) do if button.clicks then on = on + 1 end end
	return on == 3 and "on" or on == 0 and "off" or "mixed"
end
local function Fire(event)
	local before = #wow.warnings
	local ok = pcall(wow.Fire, event)
	return ok and #wow.warnings == before
end

Matrix.Run({
	name = "flarebarclicks",
	dims = {
		{ "ours", { "yes", "no" } },
		{ "cine", { "on", "off" } },
		{ "stays", { "yes", "no" } },
		{ "combat", { "no", "yes" } },
		{ "key", { "none", "hide", "show" } },
		{ "floor", { "no", "yes" } },
		{ "lock", { "after", "already" } },
	},
	cell = function(c)
		locked, fighting = false, false
		ns.managed = c.ours == "yes" and { entry } or {}
		cine = c.cine == "on"
		ns.db.stayInCombat = c.stays == "yes"
		ns.db.combatShow[ROW] = c.combat == "yes"
		ns.db.cineShow[ROW] = false
		ns.db.frameForce[ROW] = c.key ~= "none" and c.key or nil
		ns.RefreshFrameForce()
		entry.hiddenFloor = c.floor == "yes" and 0.3 or nil
		for _, button in ipairs(buttons) do button.clicks = true end
		fighting, locked = true, c.lock == "already"
		local ok = Fire("PLAYER_REGEN_DISABLED")
		locked = true
		local during = Clicks()
		fighting, locked = false, false
		ok = Fire("PLAYER_REGEN_ENABLED") and ok
		return ("fight %s, after %s%s"):format(during, Clicks(), ok and "" or " err")
	end,
	-- Off only for a bar of ours that stays hidden all fight, and always back after.
	expect = function(c)
		local up = c.ours == "no" or c.key == "show"
			or (c.key == "none" and (c.cine == "off" or c.stays == "no" or c.combat == "yes" or c.floor == "yes"))
		return ("fight %s, after on"):format((up or c.lock == "already") and "on" or "off")
	end,
})
