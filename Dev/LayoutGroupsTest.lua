-- /cine debug layoutgroups: the hover groups with a layout picked in Edit Mode (Profiles/Layouts.lua
-- HoverGroupsWithLayout). Nothing for you to do: it puts the profile on the Cinematic layout with Retail group,
-- switches Edit Mode to Modern and runs what closing Edit Mode runs (ns.AdoptLayout), then back, then again with
-- the groups changed. Your settings and layout are put back. WoW Forever. Offline twin:
-- Tools/offline/layoutgroupsmatrix.lua. Into CinematicDB.layoutGroupsTestLog. Dev copy only.
local _, ns = ...

local function Deep(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = Deep(x) end
	return o
end

-- A layout's SetActiveLayout number: a preset's by number, ours found by the code's name.
local function Presets()
	return _G.EditModePresetLayoutManager:GetCopyOfPresetLayouts()
end
local function IndexOf(name)
	local presets = Presets()
	for i, preset in ipairs(presets) do
		if preset.layoutName == name then return i end
	end
	for i, layout in ipairs(C_EditMode.GetLayouts().layouts) do
		if ns.LayoutKey(layout) == name then return #presets + i end
	end
end

-- As a player picking it in Edit Mode and closing Edit Mode.
local function Pick(r, name)
	local index = IndexOf(name)
	if not index then r:Fail("no layout " .. name) return false end
	if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
	C_EditMode.SetActiveLayout(index)
	r:Sleep(1)
	ns.AdoptLayout()
	r:Sleep(1)
	return true
end

local function Groups()
	if ns.SlotPartMatches("bars", "always") then return "Always show" end
	if ns.SlotPartMatches("bars", "split") then return "Retail group" end
	if ns.SlotPartMatches("bars", "grouped") then return "Classic group" end
	return "your own"
end

local function State(r, label)
	r:Log(("%s: Edit Mode on %s, profile's %s, hover groups %s (%d), mark %s, micro in fights %s"):format(label,
		tostring(ns.ActiveLayoutName()), tostring(ns.db.editModeLayout), Groups(), #ns.GetHoverGroups(),
		tostring(ns.db.layoutGroupsBack and ns.db.layoutGroupsBack[ns.ActiveProfile()]),
		tostring(ns.db.combatShow and ns.db.combatShow.micro)))
end

local MODERN

ns.TestKit.Define({
	name = "layoutgroups",
	key = "layoutGroupsTest",
	title = "Hover groups with an Edit Mode layout",
	about = "leaving the Cinematic layout takes Retail group off, coming back puts it on; nothing to do",
	gamepad = false,
	files = { "Profiles/Layouts.lua" },
	settings = { "editModeLayout" },
	context = function()
		return ("on %s, profile %s, its layout %s, hover groups %s"):format(tostring(ns.ActiveLayoutName()),
			tostring(ns.ActiveProfile()), tostring(ns.db.editModeLayout), Groups())
	end,
	putBack = function(extra)
		-- (The settings are back by now. The layout and its bars after them, then the profile saved again:
		-- the test's choices saved it.)
		local index = extra.layout and IndexOf(extra.layout)
		if index then C_EditMode.SetActiveLayout(index) end
		ns.chardb.layoutOwn = extra.own or nil
		ns.chardb.layoutBarsOn = extra.barsOn or nil
		if extra.toggles and SetActionBarToggles then SetActionBarToggles(unpack(extra.toggles, 1, extra.toggles.n)) end
		ns.SaveProfile()
		ns.SettingsChanged()
		return "layout back on " .. tostring(extra.layout) .. ", profile saved"
	end,
	steps = {
		{ key = "setup", title = "on the Cinematic layout with Retail group", run = function(r)
			if ns.CLIENT ~= "forever" or not IndexOf(ns.LAYOUT_NAME) then
				r:Fail("setup not met: no Cinematic layout in Edit Mode on this character")
				return
			end
			if ns.BarAddonRuns and ns.BarAddonRuns() then r:Fail("setup not met: a bar addon runs") return end
			local toggles = { n = 0 }
			if GetActionBarToggles then
				local got = { GetActionBarToggles() }
				for i = 1, 7 do toggles[i] = got[i] end
				toggles.n = 7
			end
			r:Keep("layout", ns.ActiveLayoutName())
			r:Keep("own", ns.chardb.layoutOwn or false)
			r:Keep("barsOn", Deep(ns.chardb.layoutBarsOn) or false)
			r:Keep("toggles", toggles)
			-- (Copies set first: a choice writes rows into the live tables.)
			for _, key in ipairs(ns.PROFILE_TABLES) do r:Set(key, Deep(ns.db[key])) end
			for key in pairs(ns.DEFAULTS) do
				if ns.SettingSlot(key) == "bars" then r:Set(key, Deep(ns.db[key])) end
			end
			r:Set("layoutGroupsBack", nil)
			MODERN = Presets()[1].layoutName
			r:Set("editModeLayout", ns.LAYOUT_NAME)
			C_EditMode.SetActiveLayout(IndexOf(ns.LAYOUT_NAME))
			ns.ApplyPart("bars", "split")
			r:Sleep(2)
			State(r, "start")
			r:Verdict(Groups() == "Retail group" and ns.ActiveLayoutName() == ns.LAYOUT_NAME, "on ours with Retail group")
		end },
		{ key = "leave", title = "Modern picked in Edit Mode", run = function(r)
			if not Pick(r, MODERN or Presets()[1].layoutName) then return end
			State(r, "left")
			r:Verdict(ns.db.editModeLayout == ns.ActiveLayoutName() and ns.db.editModeLayout ~= ns.LAYOUT_NAME,
				"the profile took Modern")
			r:Verdict(Groups() == "Classic group" and #ns.GetHoverGroups() == #ns.HOVER_GROUPS_DEFAULT,
				"hover groups back to Classic group: " .. Groups())
			r:Verdict(ns.db.combatShow.micro ~= false and ns.db.combatShow.xp ~= false, "menus and XP bar up in fights again")
		end },
		{ key = "back", title = "the Cinematic layout picked again", run = function(r)
			if not Pick(r, ns.LAYOUT_NAME) then return end
			State(r, "back")
			r:Verdict(Groups() == "Retail group" and ns.db.layoutGroupsBack == nil, "Retail group again: " .. Groups())
		end },
		{ key = "yours", title = "groups you changed are left alone", run = function(r)
			local groups = ns.CopyHoverGroups()
			groups[1].members = { "mainbar" }
			r:Set("hoverGroups", groups)
			ns.SettingsChanged()
			if not Pick(r, MODERN or Presets()[1].layoutName) then return end
			State(r, "left with your own")
			r:Verdict(Groups() == "your own" and #ns.db.hoverGroups[1].members == 1 and ns.db.layoutGroupsBack == nil,
				"your groups stay: " .. Groups())
		end },
	},
})
