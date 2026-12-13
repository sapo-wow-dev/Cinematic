-- The swing timers' width in the Cinematic layout (Profiles/Layouts.lua's untouched rows; the audit kit's matrix,
-- fix card Tools/audits/2026-12-13-layout-swing-width.md):
--   python -I Tools/offline/run.py Tools/offline/layoutswingmatrix.lua < /dev/null
-- The layout it's made on (the game's Modern or Classic; yours with the timers untouched, the main hand's 100 wide,
-- the main hand's moved, the main hand's made taller, none in it, as one saved before the game had them) x how:
-- made new, a login with ours already there (the timers as wide as the game's, or a 2.1.55 copy, which places them),
-- and Regenerate on each. Each cell: main hand, off hand, ranged: "stack" (the game's place) or "placed", and the width
-- saved (0 the narrowest, 213 wide; 213 the game's, 426 wide), and whether ours is still known without its mark.
-- luacheck: push ignore 111 112 113 121 122 212
local Matrix = dofile("Tools/offline/matrix.lua")
local OLD, NEW = "Retail Inspired", "Cinematic"
local function Deep(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = Deep(x) end return o end
local function Timer(index)
	return { system = 29, systemIndex = index, isInDefaultPosition = true, anchorInfo = { point = "BOTTOM", relativeTo = "UIParent",
		relativePoint = "BOTTOM", offsetX = 0, offsetY = 475 - 25 * index },
		settings = { { setting = 0, value = 5 }, { setting = 3, value = 213 }, { setting = 4, value = 15 } } }
end
local modern = { layoutName = "Modern", systems = {} }
for system = 0, 40 do
	if system ~= 29 then
		modern.systems[#modern.systems + 1] = { system = system, isInDefaultPosition = true, settings = {}, anchorInfo = {} }
	end
	for index = 1, system == 29 and 3 or 13 do
		modern.systems[#modern.systems + 1] = system == 29 and Timer(index) or { system = system, systemIndex = index,
			isInDefaultPosition = true, settings = {}, anchorInfo = {} }
	end
end
local function Classic() local classic = Deep(modern) classic.layoutName = "Classic" return classic end
local function Find(layout, index)
	for at, s in ipairs(layout.systems) do if s.system == 29 and s.systemIndex == index then return s, at end end
end
local function Width(s, value)
	for _, setting in ipairs(s.settings) do
		if setting.setting == 3 then
			if value then setting.value = value end
			return setting.value
		end
	end
end
local BASES = {
	modern = 1, classic = 2,
	yours = function() end,
	["yours-100"] = function(l) Width(Find(l, 1), 100) end,
	["yours-moved"] = function(l) local s = Find(l, 1) s.isInDefaultPosition, s.anchorInfo.offsetX = false, 300 end,
	["yours-taller"] = function(l) Find(l, 1).settings[3].value = 30 end,
	["yours-none"] = function(l) for i = 1, 3 do table.remove(l.systems, (select(2, Find(l, i)))) end end,
}
local edit
local function Login(db, char)
	local timers = {}
	local ns, wow = dofile("Tools/offline/load.lua")("forever", nil, function()
		CinematicDB, CinematicCharDB = db, char or {}
		Enum.EditModeSystem = { UnitFrame = 3, CastBar = 1, PersonalResourceDisplay = 30 }
		Enum.EditModeUnitFrameSystemIndices = { Player = 1, Target = 2, Party = 4, Raid = 5 }
		Enum.EditModeLayoutType = { Account = 1 }
		Enum.EditModeUnitFrameSetting = { UseRaidStylePartyFrames = 4 }
		C_EditMode = {
			GetLayouts = function() return Deep(edit) end,
			SaveLayouts = function(info) edit = Deep(info) end,
			SetActiveLayout = function(i) edit.activeLayout = i end,
		}
		EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function() return { Deep(modern), Classic() } end }
		Constants.EditModeConsts = { EditModeMaxLayoutsPerType = 5 }
		GetActionBarToggles = function() return false, false, false, false end
		SetActionBarToggles = function() end
		C_Timer.After = function(s, fn) if s == 1 then timers[#timers + 1] = fn end end
	end)
	ns.db.profileChosen, ns.db.offUntilPicked = true, nil
	wow.Fire("PLAYER_ENTERING_WORLD", true, false)
	for _ = 1, 2 do
		local now = timers
		timers = {}
		for _, fn in ipairs(now) do pcall(fn) end
	end
	return ns
end
local function Ours() for at, l in ipairs(edit.layouts) do if l.layoutName == NEW then return l, at end end end
local function Say(layout)
	local out = {}
	for i = 1, 3 do
		local s = Find(layout, i)
		out[i] = s and ("%s %s"):format(s.isInDefaultPosition and "stack" or "placed", tostring(Width(s))) or "none"
	end
	return table.concat(out, ", ")
end
Matrix.Run({
	name = "layout-swing",
	dims = { { "base", { "modern", "classic", "yours", "yours-100", "yours-moved", "yours-taller", "yours-none" } },
		{ "how", { "new", "login", "login-old", "again", "again-old" } } },
	cell = function(c)
		local base, layouts, on = BASES[c.base], {}
		if type(base) == "number" then
			on = base
		else
			local mine = Deep(modern)
			mine.layoutName, mine.layoutType = "Mine", 1
			base(mine)
			layouts[1], on = mine, 3
		end
		edit = { activeLayout = on, layouts = layouts }
		local was = Deep(layouts[1])
		local ns = Login({ profileChosen = true, editModeLayout = OLD })
		local made = Ours()
		if c.how ~= "new" then
			-- (Ours from before: the timers the game's width, or 2.1.55's, placed and narrow.)
			for i = 1, 3 do
				local s = Find(made, i)
				if not s then s = Timer(i) made.systems[#made.systems + 1] = s end
				if c.how:find("old") then
					s.isInDefaultPosition, s.anchorInfo = false, { point = "BOTTOM", relativeTo = "MultiBarBottomLeft", relativePoint = "TOP",
						offsetX = 141, offsetY = 40 * i }
					Width(s, 0)
				else
					Width(s, 213)
				end
			end
			ns = Login(ns.db, ns.chardb)
			if c.how:find("again") then ns.RegenerateLayout(OLD) end
		end
		local ours, at = Ours()
		local text = Say(ours)
		for i = 1, 3 do -- (nothing else of a timer's)
			local s = Find(ours, i)
			if s and (s.settings[1].value ~= 5 or s.settings[3].value ~= (i == 1 and c.base == "yours-taller" and 30 or 15)) then
				text = text .. ", OTHER SETTINGS CHANGED"
			end
		end
		if was and Say(was) ~= Say(edit.layouts[1]) then text = text .. ", YOUR OWN LAYOUT CHANGED" end
		ns.db.cinematicLayoutV1 = nil
		return text .. (ns.LayoutKey(ours) == OLD and ", known" or ", NOT KNOWN") .. (edit.activeLayout == at + 2 and ", on" or ", NOT ON")
	end,
	pins = {
		{ "", "stack 0, stack 0, stack 0, known, on" },
		{ "base=yours-100", "stack 100, stack 0, stack 0, known, on" },
		{ "base=yours-moved", "placed 213, stack 0, stack 0, known, on" },
		{ "how=login", "stack 213, stack 213, stack 213, known, on" },
		{ "base=yours-moved how=login", "placed 213, stack 213, stack 213, known, on" },
		{ "how=login-old", "placed 0, placed 0, placed 0, known, on" },
	},
})
-- luacheck: pop
