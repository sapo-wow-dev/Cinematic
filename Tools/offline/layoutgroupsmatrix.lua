-- The hover groups with a layout picked in Edit Mode (Layouts.lua HoverGroupsWithLayout): off ours, Retail group
-- as picked goes back to Classic group; back on ours, only what we changed comes back.
--   python -I Tools/offline/run.py Tools/offline/layoutgroupsmatrix.lua < /dev/null
-- Start: the profile on ours with Retail group (the welcome switch's), with groups of your own, with Always show,
-- on ours with Classic group, or never on ours (your own layout, Retail group picked). Then a layout of yours or
-- a preset picked in Edit Mode, your groups touched there or not, then ours picked again. Each cell: the groups
-- after leaving, after returning, and the mark left.
-- luacheck: push ignore 111 112 113 121 122 212
local Matrix = dofile("Tools/offline/matrix.lua")
local function Deep(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = Deep(x) end return o end
local edit
local function Load(db)
	local manager
	local ns = dofile("Tools/offline/load.lua")("forever", nil, function()
		CinematicDB, CinematicCharDB = db, {}
		Enum.EditModeLayoutType = { Account = 1 }
		C_EditMode = {
			GetLayouts = function() return Deep(edit) end,
			SaveLayouts = function(info) edit = Deep(info) end,
			SetActiveLayout = function(i) edit.activeLayout = i end,
		}
		EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function()
			return { { layoutName = "Modern", systems = {} }, { layoutName = "Classic", systems = {} } }
		end }
		manager = CreateFrame("Frame")
		EditModeManagerFrame = manager
		GetActionBarToggles = function() return true, true, false, false end
		SetActionBarToggles = function() end
	end)
	ns.db.profileChosen, ns.db.offUntilPicked = true, nil
	return ns, manager
end

local function Groups(ns)
	if ns.SlotPartMatches("bars", "always") then return "always" end
	if ns.SlotPartMatches("bars", "split") then return "retail" end
	if ns.SlotPartMatches("bars", "grouped") then return "classic" end
	return "yours"
end

local function Pick(manager, index)
	edit.activeLayout = index
	manager:GetScript("OnHide")(manager) -- (Edit Mode closed: the stand-in's Hide runs no script)
end

Matrix.Run({
	name = "layout-groups",
	dims = { { "start", { "retail", "yours", "always", "classic", "never" } }, { "to", { "custom", "preset" } },
		{ "away", { "kept", "edited" } } },
	cell = function(c)
		-- (1, 2: the presets; 3: ours; 4: yours)
		edit = { activeLayout = c.start == "never" and 4 or 3, layouts = {
			{ layoutName = "Cinematic", layoutType = 1, systems = {} }, { layoutName = "Mine", layoutType = 1, systems = {} } } }
		local ns, manager = Load({ profileChosen = true, cinematicLayoutV1 = true,
			editModeLayout = c.start ~= "never" and "Retail Inspired" or "" })
		if c.start == "always" then ns.ApplyPart("bars", "always")
		elseif c.start ~= "classic" then ns.ApplyPart("bars", "split") end
		if c.start == "yours" then
			local groups = ns.CopyHoverGroups()
			groups[1].members = { "mainbar" }
			ns.db.hoverGroups = groups
		end
		Pick(manager, c.to == "custom" and 4 or 1)
		local left = Groups(ns)
		if c.away == "edited" then
			local groups = ns.CopyHoverGroups()
			groups[1].members = { "mainbar" }
			ns.db.hoverGroups = groups
		end
		Pick(manager, 3)
		return ("left %s, back %s, mark %s"):format(left, Groups(ns), ns.db.layoutGroupsBack and "kept" or "none")
	end,
	pins = {
		{ "start=retail away=kept", "left classic, back retail, mark none" },
		{ "start=retail away=edited", "left classic, back yours, mark none" },
		{ "start=yours", "left yours, back yours, mark none" },
		{ "start=always away=kept", "left always, back always, mark none" },
		{ "start=always away=edited", "left always, back yours, mark none" },
		{ "start=classic away=kept", "left classic, back classic, mark none" },
		{ "start=classic away=edited", "left classic, back yours, mark none" },
		{ "start=never away=kept", "left retail, back retail, mark none" },
		{ "start=never away=edited", "left retail, back yours, mark none" },
	},
})
-- luacheck: pop
