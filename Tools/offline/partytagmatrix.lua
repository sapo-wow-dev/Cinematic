-- The Party & Raid page's cards (UI/GroupFrames.lua) on the real settings
-- page: the addon the card names as drawing your party (ns.PartyStandIn; a
-- player's HealKit, 2026-12-20: with raid-style party frames on, the row HealKit
-- follows read "Not in use"), which rows it sets and whether that's the one
-- Party & Raid tab, and the line for the other kind of party frames.
--   python -I Tools/offline/run.py Tools/offline/partytagmatrix.lua forever < /dev/null
-- Each cell: "<addon line> | <rows> | <line for the other kind>".

local client = arg and arg[1] or "forever"
local W
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w) W = w.Methods end)

-- The other kind's line: the last text set that reads so.
local line = nil
do
	local set = W.SetText
	W.SetText = function(self, text)
		if type(text) == "string" then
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
		local shared = Group.Shared()
		local card = Group.cards[shared and "raid" or page]
		return (card.by:IsShown() and card.by:GetText() or "-") .. " | " .. page .. (shared and ", one tab" or "") .. " | "
			.. (line and line:IsShown() and (line:GetText():gsub("^[%+%-] ", "")) or "-")
	end,
	pins = {
		{ "standIn=none raidStyle=off", "- | party | -" },
		{ "standIn=none raidStyle=on", "- | rsparty, one tab | -" },
		{ "standIn=HealKit-off raidStyle=off", "- | party | -" },
		{ "standIn=HealKit-off raidStyle=on", "- | rsparty, one tab | -" },
		{ "standIn=HealKit raidStyle=off", "HealKit frames | party | -" },
		{ "standIn=HealKit raidStyle=on", "HealKit frames | party | -" },
		{ "standIn=HealKit+game raidStyle=off", "HealKit frames | party | Settings for raid-style party frames" },
		{ "standIn=HealKit+game raidStyle=on", "HealKit frames | party | Settings for raid-style party frames" },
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
	-- (The card's picker says so at the click: no warning first.)
	assert(Group.CantSet() == case[3], case[1] .. " known before asking: " .. tostring(Group.CantSet()))
	local asked, ask = 0, ns.AskGameSetting
	ns.AskGameSetting = function() asked = asked + 1 end
	local pick = Group.cards.party.stylePick
	local other = pick.buttons[pick.picked == 1 and 2 or 1]
	other:GetScript("OnClick")(other)
	assert(asked == 0, case[1] .. ": the picker asked first")
	state = { active = 2, shown = false, combat = false, pad = false }
	assert(Group.CantSet() == nil, "nothing in the way: " .. tostring(Group.CantSet()))
	other:GetScript("OnClick")(other)
	assert(asked == 1, "with nothing in the way, the picker asks")
	ns.AskGameSetting = ask
end
print("game raid-style setting: ok")
