-- Track Quest POIs, which WoW Forever's tracking menu leaves out: what you have after logging
-- in, and what the Minimap page's Your game options box shows and writes (fix card
-- Tools/audits/2026-12-21-quest-pois-option.md):
--   python -I Tools/offline/run.py Tools/offline/questpoismatrix.lua < /dev/null
-- before: the setting at your first login. showall: the game set to list every tracking option.
-- then: nothing; you unticked it elsewhere and logged in again; the same after Reset Settings;
-- the box's tick clicked and accepted.
-- luacheck: ignore 111 112 113 121 122 212
local load = dofile("Tools/offline/load.lua")

local on, listReady, showAll = true, true, false

local function Login(saved)
	local timers = {}
	CinematicCharDB = saved
	local ns, wow = load("forever", "CinematicDev.toc", function()
		CinematicCharDB = saved
		Minimap.SetIconScale = Minimap.SetIconScale or function() end
		C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
		Enum.MinimapTrackingFilter = Enum.MinimapTrackingFilter or {}
		Enum.MinimapTrackingFilter.QuestPOIs = 65536
		C_Minimap.GetNumTrackingTypes = function() return listReady and 1 or 0 end
		C_Minimap.GetTrackingFilter = function() return { filterID = 65536 } end
		C_Minimap.GetTrackingInfo = function() return { name = "Track Quest POIs", active = on } end
		C_Minimap.SetTracking = function(_, value) on = value end
		local cvar = GetCVar
		GetCVar = function(name)
			if name == "minimapTrackingShowAll" then return showAll and "1" or "0" end
			return cvar(name)
		end
	end)
	local function Run()
		for _ = 1, 5 do
			local due = timers
			timers = {}
			for _, fn in ipairs(due) do pcall(fn) end
		end
	end
	wow.Fire("PLAYER_ENTERING_WORLD")
	Run()
	return ns
end

local function Word(value) return value and "on" or "off" end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-pois",
	dims = {
		{ "before", { "on", "off" } },
		{ "showall", { "no", "yes" } },
		{ "list", { "ready", "late" } },
		{ "then", { "nothing", "unticked", "reset-unticked", "box" } },
	},
	cell = function(c)
		on, listReady, showAll = c.before == "on", c.list == "ready", c.showall == "yes"
		local ns = Login(nil)
		if not listReady then
			listReady = true
			ns = Login(CinematicCharDB)
		end
		local after = Word(on)
		if c["then"] == "unticked" or c["then"] == "reset-unticked" then
			on = false
			if c["then"] == "reset-unticked" then
				ns.Reload = function() end
				if ns.ResetAddon then ns.ResetAddon(true) end
			end
			Login(CinematicCharDB)
			return "login " .. after .. ", later " .. Word(on)
		end
		if c["then"] == "box" then
			if not ns.QuestPOIFrame then return "login " .. after .. ", no box" end
			local asked
			ns.AskGameSetting = function(_, apply) asked = true apply() end
			local box = ns.QuestPOIFrame(UIParent, 360)
			local shown = box.check:GetChecked() and true or false
			box.check:SetChecked(not shown) -- (what the click does before its script)
			box.check:GetScript("OnClick")(box.check)
			return ("login %s, box %s, asked %s, click %s, box %s"):format(after, Word(shown), tostring(asked),
				Word(on), Word(box.check:GetChecked()))
		end
		return "login " .. after
	end,
	pins = {
		{ "before=on then=nothing", "login on" },
		{ "before=off then=nothing", "login on" },
		{ "before=off showall=yes then=nothing", "login off" },
		{ "before=on then=unticked", "login on, later off" },
		{ "before=off then=unticked", "login on, later off" },
		{ "before=off showall=yes then=unticked", "login off, later off" },
		{ "before=on then=reset-unticked", "login on, later off" },
		{ "before=off then=reset-unticked", "login on, later off" },
		{ "before=off showall=yes then=reset-unticked", "login off, later off" },
		{ "before=on then=box", "login on, box on, asked true, click off, box off" },
		{ "before=off then=box", "login on, box on, asked true, click off, box off" },
		{ "before=off showall=yes then=box", "login off, box off, asked true, click on, box on" },
	},
})
