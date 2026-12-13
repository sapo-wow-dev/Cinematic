-- Whose a layout named Cinematic is at login, the settings' mark gone (a reinstall, a second PC), and a layout
-- list not read yet (the audit kit's matrix, fix card Tools/audits/2026-12-13-layout-known-as-ours.md):
--   python -I Tools/offline/run.py Tools/offline/layoutownedmatrix.lua < /dev/null
-- Whose: ours with so many of its 18 places moved by the player (0, 3, 4, 9, 12), or theirs (frames placed their
-- own way, with none or 3 of ours). x the mark x the list empty for the first second or not. Each cell: the
-- layouts after the login, the profile on ours, and whether ours is on.
-- luacheck: push ignore 111 112 113 121 122 212
local Matrix = dofile("Tools/offline/matrix.lua")
local OLD, NEW = "Retail Inspired", "Cinematic"
local function Deep(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = Deep(x) end return o end
local modern = { layoutName = "Modern", systems = {} }
for system = 0, 40 do
	modern.systems[#modern.systems + 1] = { system = system, isInDefaultPosition = true, settings = {}, anchorInfo = {} }
	for index = 1, 13 do
		modern.systems[#modern.systems + 1] = { system = system, systemIndex = index, isInDefaultPosition = true,
			settings = {}, anchorInfo = {} }
	end
end
local edit, empty
local function Login(db)
	local timers = {}
	local ns, wow = dofile("Tools/offline/load.lua")("forever", nil, function()
		CinematicDB, CinematicCharDB = db, {}
		Enum.EditModeSystem = { UnitFrame = 3, CastBar = 1, PersonalResourceDisplay = 30 }
		Enum.EditModeUnitFrameSystemIndices = { Player = 1, Target = 2, Party = 4, Raid = 5 }
		Enum.EditModeLayoutType = { Account = 1 }
		Enum.EditModeUnitFrameSetting = { UseRaidStylePartyFrames = 4 }
		C_EditMode = {
			GetLayouts = function() return empty and { activeLayout = edit.activeLayout, layouts = {} } or Deep(edit) end,
			SaveLayouts = function(info) edit = Deep(info) end,
			SetActiveLayout = function(i) edit.activeLayout = i end,
		}
		EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function()
			return { Deep(modern), { layoutName = "Classic", systems = {} } }
		end }
		Constants.EditModeConsts = { EditModeMaxLayoutsPerType = 5 }
		GetActionBarToggles = function() return false, false, false, false end
		SetActionBarToggles = function() end
		C_Timer.After = function(s, fn) if s == 1 then timers[#timers + 1] = fn end end
	end)
	ns.db.profileChosen, ns.db.offUntilPicked = true, nil
	wow.Fire("PLAYER_ENTERING_WORLD", true, false)
	for _ = 1, 5 do -- (five seconds, the list there from the second on)
		local now = timers
		timers = {}
		for _, fn in ipairs(now) do pcall(fn) end
		empty = false
	end
	return ns
end
edit = { activeLayout = 1, layouts = {} }
Login({ profileChosen = true, editModeLayout = OLD })
local made = Deep(edit.layouts[1])
local function Move(layout, keep) -- all of ours but so many moved
	local n = 0
	for i, s in ipairs(layout.systems) do
		if s.isInDefaultPosition == false then
			n = n + 1
			if n > keep then s.anchorInfo = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", offsetX = i, offsetY = i } end
		end
	end
	return n
end
local KEEP = { ["ours-0"] = 18, ["ours-3"] = 15, ["ours-4"] = 14, ["ours-9"] = 9, ["ours-12"] = 6, ["theirs"] = 0, ["theirs-3"] = 3 }
Matrix.Run({
	name = "layout-owned",
	dims = { { "whose", { "ours-0", "ours-3", "ours-4", "ours-9", "ours-12", "theirs", "theirs-3" } }, { "mark", { "kept", "gone" } },
		{ "list", { "there", "late" } } },
	cell = function(c)
		local layout = Deep(made)
		assert(Move(layout, KEEP[c.whose]) == 18, "18 places")
		edit, empty = { activeLayout = 3, layouts = { layout } }, c.list == "late"
		local was = Deep(layout.systems)
		Login({ profileChosen = true, editModeLayout = OLD, cinematicLayoutV1 = c.mark == "kept" or nil })
		local names = {}
		for _, l in ipairs(edit.layouts) do names[#names + 1] = l.layoutName end
		local same = edit.layouts[1] and edit.layouts[1].layoutName == NEW
		for i, s in ipairs(was) do
			local now = same and edit.layouts[1].systems[i]
			if not now or now.anchorInfo.point ~= s.anchorInfo.point or now.anchorInfo.offsetX ~= s.anchorInfo.offsetX then same = false break end
		end
		return (same and "theirs as it was" or "THEIR LAYOUT LOST") .. ", " .. #names .. " in all, on number " .. (edit.activeLayout - 2)
	end,
	-- (The mark kept: it's ours whatever's in it.)
	pins = { { "", "theirs as it was, 1 in all, on number 1" },
		{ "whose=theirs mark=gone", "theirs as it was, 2 in all, on number 2" },
		{ "whose=theirs-3 mark=gone", "theirs as it was, 2 in all, on number 2" } },
})
-- luacheck: pop
