-- luacheck: ignore 111 112 113 121 122 143
-- Edit Mode for the offline checks (minimappage.lua, stylewalk.lua), the little the Minimap page uses of it: one preset and one layout of the player's, the minimap's settings in each
-- as the game stores them (Size in steps of 10 from 50), taken when a layout's put on. fake.fight, fake.open: in the way.
local fake = { active = 2, saves = 0 }
local function Layout(name)
	return { layoutName = name, layoutType = 1, systems = { { system = 2, settings = { { setting = 0, value = 0 }, { setting = 1, value = 0 }, { setting = 2, value = 5 } } } } }
end
local function Copy(t)
	if type(t) ~= "table" then return t end
	local made = {}
	for k, v in pairs(t) do made[k] = Copy(v) end
	return made
end
local function FakeEditMode()
	Enum.EditModeMinimapSetting = { HeaderUnderneath = 0, RotateMinimap = 1, Size = 2, IconScale = 3 }
	Enum.EditModeSystem = setmetatable({ Minimap = 2 }, getmetatable(Enum.EditModeSystem))
	fake.preset, fake.layouts = Layout("Modern"), { Layout("Mine") }
	fake.on = Copy(fake.layouts[1])
	_G.C_EditMode = {
		GetLayouts = function() return { activeLayout = fake.active, layouts = Copy(fake.layouts) } end,
		SaveLayouts = function(info) fake.layouts, fake.saves = Copy(info.layouts), fake.saves + 1 end,
		SetActiveLayout = function(index)
			fake.active = index
			if not fake.deaf then fake.on = Copy(index == 1 and fake.preset or fake.layouts[index - 1]) end
		end,
	}
	_G.EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function() return { Copy(fake.preset) } end }
	_G.EditModeManagerFrame = CreateFrame("Frame", "EditModeManagerFrame", UIParent)
	_G.EditModeManagerFrame:Hide()
	_G.MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
	function _G.MinimapCluster:GetSettingValue(setting)
		if not self then return nil end
		for _, each in ipairs(fake.on.systems[1].settings) do
			if each.setting == setting then return setting == 2 and each.value * 10 + 50 or each.value end
		end
	end
end
local function FakeSet(size, under)
	fake.active, fake.layouts = 2, { Layout("Mine") }
	fake.layouts[1].systems[1].settings[3].value = ((size or 1) * 100 - 50) / 10
	fake.layouts[1].systems[1].settings[1].value = under and 1 or 0
	fake.on = Copy(fake.layouts[1])
end
return { fake = fake, Layout = Layout, Copy = Copy, Install = FakeEditMode, Set = FakeSet }
