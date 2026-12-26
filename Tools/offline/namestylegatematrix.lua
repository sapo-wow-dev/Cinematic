-- Name Style's gate (the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-06-name-style-own-feature.md):
--   python -I Tools/offline/run.py Tools/offline/namestylegatematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/namestylegatematrix.lua forever --base <ref>
-- Name Style (plateNameStyle) by every switch the code could read: Enable
-- Style on or off, the Style part loaded or left out (Load Style), Name
-- Style's own switch on, off or never set, the Names icon's switch
-- (handleNames) on or off. CineMode on, every plate on. Each cell: whether our
-- own text is drawn on a friendly name-only plate (Plates/PlateParts.lua's
-- ApplyPlate, ns.PlateNameOurs), whether the game's class-color CVar for
-- friendly players' names is held (All names in Class colors: HoldClassNames)
-- and whether the game's plates are held one size (Effects.lua's FarWanted,
-- Forever).
-- The rule (2026-12-10, the user: "names should be in style", a full revert
-- of 2026-12-06's own feature; fix card
-- Tools/audits/2026-12-10-name-style-back-in-style.md): Name Style is a Style
-- page: only with Enable Style on and Style loaded, and the Names switch on
-- too (kept from 12-06). Unset reads as its default, on.

local client = arg and arg[1] or "forever"
local cvars = { nameplateMinScale = "0.8", nameplateMaxScale = "1", nameplateMaxScaleDistance = "10",
	nameplateMinScaleDistance = "10", nameplateUseClassColorForFriendlyPlayerUnitNames = "0" }

local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_CVar = {
		SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) end end,
		GetCVar = function(name) return cvars[name] end,
		GetCVarDefault = function() return "10" end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
	InCombatLockdown = function() return false end
	IsInInstance = function() return false, "none" end
	C_Timer.NewTicker = function() return { Cancel = function() end } end
	-- luacheck: pop
end

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
local far = ns.plates.FAR_NAME_CVARS
ns.PlateSuffix = function() return "World" end
db.farNamesLeftoversV2 = true -- (the leftovers cleanup aside: its own matrix)
ns.Reachable = function() return true end
ns.namesTestNoSight = true -- (names show at once: no sight wait)
ns.GameOwnsObjectPlate = function() return false end -- (a unit's plate, not an object's)
local classSet
for _, set in ipairs(ns.cvarSets) do
	if set.label == "Class color names" then classSet = set end
end

-- Plates by unit token, as the game gives them (as platepool.lua's).
local byUnit = {}
-- luacheck: push ignore 111 112 113 121 122
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlateForUnit = function(unit) return byUnit[unit] end
C_NamePlate.GetNamePlates = function()
	local list = {}
	for _, plate in pairs(byUnit) do list[#list + 1] = plate end
	return list
end
UnitName = function(unit) return "Unit " .. tostring(unit) end
-- luacheck: pop
local n = 0
local function NamedPlate()
	n = n + 1
	local unit = "nameplate" .. n
	local frame = wow.CreateFrame("Button")
	frame.name = frame:CreateFontString()
	frame.name:SetText("game name")
	local plate = { GetAlpha = function() return 1 end, IsVisible = function() return true end,
		IsShown = function() return true end, IsForbidden = function() return false end, _children = {}, _regions = {} }
	plate.UnitFrame, plate.namePlateUnitToken, frame.unit = frame, unit, unit
	frame:SetParent(plate)
	byUnit[unit] = plate
	wow.Fire("NAME_PLATE_UNIT_ADDED", unit)
	ns.SetPlateBody(plate, 0, 1, nil, nil, 0) -- (its name alone)
	return plate, unit
end
local function Gone(plate, unit)
	wow.Fire("NAME_PLATE_UNIT_REMOVED", unit)
	byUnit[unit] = nil
	plate.UnitFrame, plate.namePlateUnitToken = nil, nil
end
local COLOUR, FRIENDS = ns.NameLookKey("all", "Colour"), ns.NameLookKey("all", "Friends")

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "name-style-gate-retail" or "name-style-gate",
	fixed = { client = client },
	dims = {
		{ "styleGeneral", { "on", "off" } },
		{ "module", { "loaded", "out" } },
		{ "nameStyle", { "on", "off", "unset" } },
		{ "names", { "on", "off" } },
	},
	cell = function(c)
		for _, set in ipairs(ns.cvarSets) do
			if set.active then ns.ApplyCVarSet(set, false) end
		end
		db.savedCVars = {}
		cvars.nameplateMinScale, cvars.nameplateMaxScale = "0.8", "1"
		cvars.nameplateUseClassColorForFriendlyPlayerUnitNames = "0"
		db.handlePlates = true
		db.styleGeneral = c.styleGeneral == "on"
		ns.LEFT_OUT_SWITCHES.styleGeneral = c.module == "out" or nil
		if c.nameStyle == "unset" then db.plateNameStyle = nil else db.plateNameStyle = c.nameStyle == "on" end
		db.handleNames = c.names == "on"
		db[COLOUR], db[FRIENDS] = true, "class"
		if ns.NameRowsChanged then ns.NameRowsChanged() end
		local out
		local ok, err = pcall(function()
			local plate, unit = NamedPlate()
			local ours = ns.PlateNameOurs(plate)
			local text = ours and "ours" or "game" -- (nil: nothing of ours drawn)
			Gone(plate, unit)
			wow.Fire("PLAYER_REGEN_ENABLED") -- (HoldClassNames)
			local class = classSet and classSet.active and "held" or "no"
			ns.plates.settled, ns.plates.quiet, ns.plates.rollOnly = nil, nil, nil
			ns.UpdatePlates(true, 0)
			out = ("text=%s class=%s far=%s"):format(text, class, far.active and "held" or "no")
		end)
		ns.LEFT_OUT_SWITCHES.styleGeneral = nil
		db.styleGeneral, db.plateNameStyle, db.handleNames = true, true, true
		db[COLOUR], db[FRIENDS] = nil, nil
		if not ok then return "error: " .. tostring(err) end
		return out
	end,
	-- (Enable Style on or off since 2026-12-25, OK'd by the user: Tools/audits/2026-12-25-style-only-the-games-frames.md.)
	pins = client == "retail" and {
		{ "", "text=game class=no far=no" },
		{ "module=loaded nameStyle=on names=on", "text=ours class=held far=no" },
		{ "module=loaded nameStyle=unset names=on", "text=ours class=held far=no" },
	} or {
		{ "", "text=game class=no far=no" },
		{ "module=loaded nameStyle=on names=on", "text=ours class=held far=held" },
		{ "module=loaded nameStyle=unset names=on", "text=ours class=held far=held" },
	},
})
