-- The Party & Raid page's two cards (UI/GroupFrames.lua) on the real settings
-- page: who the card says draws your party (ns.PartyStandIn; a player's
-- HealKit, 2026-12-20: with raid-style party frames on, the row HealKit follows
-- read "Not in use"), which rows it sets, the Show pick read from them and
-- written back, and the line for the other kind of party frames.
--   python -I Tools/offline/run.py Tools/offline/partytagmatrix.lua forever < /dev/null
-- Each cell: "<Drawn by> | <rows> | <line for the other kind>".

local client = arg and arg[1] or "forever"
local W
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w) W = w.Methods end)

-- Every text the page sets, latest first wins: the card's and the line's.
local drawn, line = nil, nil
do
	local set = W.SetText
	W.SetText = function(self, text)
		if type(text) == "string" then
			if text:find("^Drawn by") then drawn = self end
			if text:find("Settings for ", 1, true) then line = self end
		end
		return set(self, text)
	end
end
ns.MakeLazyPages("partytag")

local function Section(id)
	local object = ns.FindableIds()[id].edges.top
	while object do
		if object.openSection then return object end
		object = object:GetParent()
	end
	error("no section holds " .. id)
end
local party = Section("row:party")

local Group = ns.GroupFrames
local real = ns.RaidStyleParty
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "party-cards",
	fixed = { client = client },
	dims = {
		{ "standIn", { "none", "HealKit", "HealKit+game", "HealKit-off" } },
		{ "raidStyle", { "off", "on" } },
	},
	cell = function(c)
		ns.RaidStyleParty = function() return c.raidStyle == "on" end
		ns.partyStandIns = {}
		if c.standIn ~= "none" then
			ns.AddPartyStandIn("HealKit", function()
				if c.standIn == "HealKit-off" then return false end
				return true, c.standIn == "HealKit+game"
			end)
		end
		party.openSection()
		local page = Group.PartyPage()
		return tostring(drawn and drawn:GetText()) .. " | " .. page .. " | "
			.. (line and line:IsShown() and (line:GetText():gsub("^[%+%-] ", "")) or "-")
	end,
	pins = {
		{ "standIn=none raidStyle=off", "Drawn by the game's party frames | party | Settings for raid-style party frames" },
		{ "standIn=none raidStyle=on", "Drawn by the game's raid-style party frames | rsparty | Settings for the old-style party frames" },
		{ "standIn=HealKit-off raidStyle=off", "Drawn by the game's party frames | party | Settings for raid-style party frames" },
		{ "standIn=HealKit-off raidStyle=on", "Drawn by the game's raid-style party frames | rsparty | Settings for the old-style party frames" },
		{ "standIn=HealKit raidStyle=off", "Drawn by HealKit | party | -" },
		{ "standIn=HealKit raidStyle=on", "Drawn by HealKit | party | -" },
		{ "standIn=HealKit+game raidStyle=off", "Drawn by HealKit | party | Settings for raid-style party frames" },
		{ "standIn=HealKit+game raidStyle=on", "Drawn by HealKit | party | Settings for raid-style party frames" },
	},
})

-- The game's Use Raid-Style Party Frames (Group.SetRaidStyle): written into the
-- active layout's Party system, saved and put on again; a preset, a fight, Edit
-- Mode open and the gamepad interface answer without writing. A fake Edit Mode.
ns.RaidStyleParty, ns.partyStandIns = real, {}
local saved, activated
local layouts = { { systems = { { system = 3, systemIndex = 1, settings = { { setting = 4, value = 0 } } },
	{ system = 3, systemIndex = 2, settings = { { setting = 4, value = 0 }, { setting = 5, value = 0 } } } } } }
local state = { active = 2, shown = false, combat = false, pad = false }
_G.Enum = _G.Enum or {}
_G.Enum.EditModeSystem = { UnitFrame = 3 }
_G.Enum.EditModeUnitFrameSystemIndices = { Party = 2 }
_G.Enum.EditModeUnitFrameSetting = { UseRaidStylePartyFrames = 4 }
_G.EditModeManagerFrame = { UseRaidStylePartyFrames = function() return false end, IsShown = function() return state.shown end }
_G.EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function() return { {} } end }
_G.C_EditMode = {
	GetLayouts = function() return { activeLayout = state.active, layouts = layouts } end,
	SaveLayouts = function(info) saved = info.layouts[1].systems[2].settings[1].value end,
	SetActiveLayout = function(index) activated = index end,
}
_G.InCombatLockdown = function() return state.combat end
_G.InputUtil = { IsGamepadUIEnabled = function() return state.pad end }
assert(Group.HasRaidStyle(), "a client with Edit Mode's setting has it")
local ok, why = Group.SetRaidStyle(true)
assert(ok and saved == 1 and activated == 2, "written into the Party system and put on again: " .. tostring(why))
assert(layouts[1].systems[1].settings[1].value == 0, "the other system's setting stayed")
assert(layouts[1].systems[2].settings[2].value == 0, "the Party system's other setting stayed")
saved, activated = nil, nil
Group.SetRaidStyle(false)
assert(saved == 0 and activated == 2, "and back off")
for _, case in ipairs({ { "active", 1, "preset" }, { "shown", true, "open" }, { "combat", true, "fight" }, { "pad", true, "pad" } }) do
	saved, activated = nil, nil
	state[case[1]] = case[2]
	local done, word = Group.SetRaidStyle(true)
	assert(done == false and word == case[3] and saved == nil and activated == nil,
		case[1] .. " answers " .. tostring(word) .. " and writes nothing")
	assert(Group.WhyNot(word) ~= "", "its words")
	state = { active = 2, shown = false, combat = false, pad = false }
end
print("game raid-style setting: ok")
