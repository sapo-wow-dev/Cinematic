-- The Party & Raid page (UI/ShowPagesMore.lua, UI/GroupFrames.lua) on the real settings
-- page: who the closed Party frames line names as drawing your party (ns.PartyStandIn; a
-- player's HealKit, 2026-12-20: with raid-style party frames on, the row HealKit
-- follows read "Not in use"), and which rows it sets, the raid's or its own.
--   python -I Tools/offline/run.py Tools/offline/partytagmatrix.lua forever < /dev/null
-- Each cell: "<who or which style> | <rows>".

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
for _, entry in ipairs(ns.lazySettingsPages) do if entry.name == "HUD:party" then entry.Make("partytag") end end
local P = ns.showPages["HUD:party"]
P.MakeAll()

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
		P.Layout()
		local party, raidStyle = P.lineOf.party.row, P.lineOf.rspartyplayers.row
		assert(party.when() ~= raidStyle.when(), "one Party frames line at a time")
		local row = party.when() and party or raidStyle
		return tostring(row.lead()) .. " | " .. row.key .. (row.heldBy and row.heldBy() and ", the raid's" or "")
	end,
	pins = {
		{ "standIn=none raidStyle=off", "Classic | party" },
		{ "standIn=none raidStyle=on", "Raid style | rspartyplayers, the raid's" },
		{ "standIn=HealKit-off raidStyle=off", "Classic | party" },
		{ "standIn=HealKit-off raidStyle=on", "Raid style | rspartyplayers, the raid's" },
		{ "standIn=HealKit raidStyle=off", "HealKit frames | party" },
		{ "standIn=HealKit raidStyle=on", "HealKit frames | party" },
		{ "standIn=HealKit+game raidStyle=off", "HealKit frames | party" },
		{ "standIn=HealKit+game raidStyle=on", "HealKit frames | party" },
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
	-- (The line's Style says so at the click: no warning first.)
	assert(Group.CantSet() == case[3], case[1] .. " known before asking: " .. tostring(Group.CantSet()))
	local asked, ask = 0, ns.AskGameSetting
	ns.AskGameSetting = function() asked = asked + 1 end
	local pick
	for _, field in ipairs(P.lineOf.party.row.fields) do if field.kind == "picks" and field.choices[2][1] == "raid" then pick = field end end
	local other = pick.get() == "raid" and "classic" or "raid"
	pick.set(other)
	assert(asked == 0, case[1] .. ": the picker asked first")
	state = { active = 2, shown = false, combat = false, pad = false }
	assert(Group.CantSet() == nil, "nothing in the way: " .. tostring(Group.CantSet()))
	pick.set(other)
	assert(asked == 1, "with nothing in the way, the picker asks")
	ns.AskGameSetting = ask
end
print("game raid-style setting: ok")
