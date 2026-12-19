-- The dot sweep by the states it reads (B96; fix card Tools/audits/2026-12-19-dot-sweep-parked.md):
--   python -I Tools/offline/run.py Tools/offline/sweepparkmatrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/sweepparkmatrix.lua forever --base <ref>
-- map: the faded minimap parked off the screen (WoW Forever), in place, or shrunk; mouse: over the spot
-- it has (or had) or away; quest: Track Quest POIs on or off; fight: in one (In combat ticked) or not.
-- A cell: whether it sweeps, the tracking while it has the map and after, where the map is after, and
-- whether the quest areas' look is asked while it has the map and after.
-- luacheck: ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	Minimap.AdjustPointsOffset = Minimap.AdjustPointsOffset or function() end
	Minimap.SetIconScale = Minimap.SetIconScale or function() end
	GetMouseFoci = function() return { WorldFrame } end
	GetMouseFocus = function() return WorldFrame end
end)

local points = { { "TOPRIGHT", UIParent, "TOPRIGHT", -10, -12 } }
rawset(Minimap, "ClearAllPoints", function() points = {} end)
rawset(Minimap, "SetPoint", function(_, point, relativeTo, relativePoint, x, y)
	points[#points + 1] = { point, relativeTo, relativePoint, x, y }
end)
rawset(Minimap, "GetPoint", function(_, i)
	local p = points[i or 1]
	if p then return p[1], p[2], p[3], p[4], p[5] end
end)
rawset(Minimap, "GetNumPoints", function() return #points end)
rawset(Minimap, "AdjustPointsOffset", function(_, x, y)
	for _, p in ipairs(points) do p[4], p[5] = p[4] + x, p[5] + y end
end)
local onSpot = false
rawset(Minimap, "GetLeft", function() return 1500 end)
rawset(Minimap, "GetBottom", function() return 700 end)
rawset(Minimap, "GetWidth", function() return 198 end)
rawset(Minimap, "GetRect", function() return 1500, 700, 198, 198 end)
rawset(Minimap, "GetEffectiveScale", function() return 1 end)
rawset(Minimap, "GetEffectiveAlpha", function() return 0 end)
rawset(Minimap, "IsVisible", function() return true end)
rawset(Minimap, "IsMouseOver", function() return onSpot and points[1][4] == -10 end)

local fighting, later = false, 1000
IsMouselooking = function() return false end
IsMouseButtonDown = function() return false end
GetCursorPosition = function()
	if onSpot then return 1550, 750 end
	return 500, 400
end
InCombatLockdown = function() return fighting end
UnitAffectingCombat = function() return fighting end
local realTime = GetTime
GetTime = function() return realTime() + later end
ns.IsGatheringTrackingOn = function() return true end
ns.RowOnNow = function() return true end

local questOn = true
Enum.MinimapTrackingFilter = Enum.MinimapTrackingFilter or {}
Enum.MinimapTrackingFilter.QuestPOIs = 65536
C_Minimap.GetNumTrackingTypes = function() return 1 end
C_Minimap.GetTrackingFilter = function() return { filterID = 65536 } end
C_Minimap.GetTrackingInfo = function() return { name = "Track Quest POIs", active = questOn } end
C_Minimap.SetTracking = function(_, on) questOn = on end

local entry = { frame = Minimap, name = "Minimap", baseAlpha = 1, group = "minimap" }
for i = #ns.managed, 1, -1 do
	if ns.managed[i].frame == Minimap then table.remove(ns.managed, i) end
end
table.insert(ns.managed, entry)
ns.managedVersion = (ns.managedVersion or 0) + 1

local driver = ns.cursorSweepDriver
local step = driver and driver:GetScript("OnUpdate")
local function Frames(n)
	for _ = 1, n do
		if step and driver:IsShown() then step(driver, 0.016) end
	end
end
local function Asked()
	return ns.questLook.Due(GetTime() + 100) and "asked" or "waits"
end
local function Refusal()
	local why = ns.MinimapSweepState():match("waits: (.-)%), reveal") or "?"
	if why == "nothing" then return nil end
	if why:find("mouse") then return "the mouse" end
	if why:find("shrunk") then return "the map moved or shrunk" end
	return why
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "dotsweep-parked",
	dims = {
		{ "map", { "parked", "inplace", "shrunk" } },
		{ "mouse", { "away", "onspot" } },
		{ "quest", { "on", "off" } },
		{ "fight", { "no", "yes" } },
	},
	cell = function(c)
		ns.EndCursorSweep("next cell")
		Frames(30)
		later = later + 100
		entry.alpha, entry.shrunk = 0, false
		ns.UnparkFullSize(entry)
		onSpot, fighting, questOn = c.mouse == "onspot", c.fight == "yes", c.quest == "on"
		if c.map == "parked" then ns.ParkFullSize(entry) end
		entry.shrunk = c.map == "shrunk"
		local refused = Refusal()
		if refused then return "no sweep: " .. refused end
		local parkedX = points[1][4]
		ns.StartCursorSweepForTest(false)
		Frames(3)
		if not ns.MinimapSweepBusy() then return "no sweep: it stopped" end
		local during, look = questOn and "on" or "off", Asked()
		ns.EndCursorSweep("the test's end")
		Frames(30)
		later = later + 100
		return ("sweeps; tracking during %s, after %s; map %s; area look during %s, after %s"):format(during,
			questOn and "on" or "off", points[1][4] == parkedX and "back where it was" or "left elsewhere", look, Asked())
	end,
	pins = {
		{ "", "?" },
		{ "quest=on fight=no", "sweeps; tracking during off, after on; map back where it was; area look during waits, after asked" },
		{ "quest=off fight=no", "sweeps; tracking during off, after off; map back where it was; area look during asked, after asked" },
		{ "quest=on fight=yes", "sweeps; tracking during off, after on; map back where it was; area look during waits, after asked" },
		{ "quest=off fight=yes", "sweeps; tracking during off, after off; map back where it was; area look during asked, after asked" },
		{ "mouse=onspot", "no sweep: the mouse" },
		{ "map=shrunk", "no sweep: the map moved or shrunk" },
	},
})
