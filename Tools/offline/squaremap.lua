-- Square minimap check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/squaremap.lua < /dev/null
-- The Style hub's Minimap page (Style/MinimapStyle.lua): Square minimap on
-- and off, its border, standing aside for another addon's square minimap
-- (before and after ours), the page and Enable Style switches putting the
-- round map back, a faded minimap's blank mask coming back square
-- (UI/NodeSweep.lua), and the update moving Interface Recolor's off switch
-- to the new page (Migrations.lua). Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)
-- (The stand-in's hooksecurefunc does nothing: one that hooks, as the game's,
-- for the held-part checks. In place before any file takes it.)
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	_G.hooksecurefunc = function(object, name, fn)
		if type(object) ~= "table" then return end -- (a global's: not needed here)
		local was = object[name]
		if type(was) ~= "function" then return end
		rawset(object, name, function(...)
			was(...)
			fn(...)
		end)
	end
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local SQUARE = "Interface\\ChatFrame\\ChatFrameBackground"
local map = _G.Minimap
local masks = {}
map.SetMaskTexture = function(_, path) masks[#masks + 1] = path end
local function LastMask() return masks[#masks] end
-- (The game's ring: its alpha kept, as the game's texture would.)
local ring = { alpha = 1 }
function ring.SetAlpha(self, a) self.alpha = a end
function ring.GetAlpha(self) return self.alpha end
_G.MinimapCompassTexture = ring
_G.GetMinimapShape = nil

local db = ns.db
db.styleGeneral, db.minimapStyle, db.mmSquare = true, true, false
local function Refresh() ns.RefreshMinimapStyle() end
local function Shape() return type(_G.GetMinimapShape) == "function" and _G.GetMinimapShape() or "none" end

Refresh()
Check("page on to start", ns.StyleOn("minimapStyle") == true, tostring(ns.StyleOn("minimapStyle")))
Check("square off by default: no mask set, round", #masks == 0 and Shape() == "none", #masks .. " " .. Shape())

db.mmSquare = true
Refresh()
local on, maskOk, edges = ns.MinimapSquareState()
Check("square on: square mask", LastMask() == SQUARE, tostring(LastMask()))
Check("...shape SQUARE", Shape() == "SQUARE", Shape())
Check("...the round ring hidden", ring.alpha == 0, ring.alpha)
Check("...border shown", on and maskOk and edges, tostring(on) .. " " .. tostring(maskOk) .. " " .. tostring(edges))
local count = #masks
Refresh()
Check("...a second refresh sets nothing again", #masks == count, #masks - count)

db.mmSquareBorderSize = 0
Refresh()
Check("border off: hidden", select(3, ns.MinimapSquareState()) == false)
db.mmSquareBorderSize = 2

-- (A faded minimap's blank mask, then back: square again.)
if ns.SetMinimapBlobsHidden then
	ns.SetMinimapBlobsHidden(true)
	ns.SetMinimapBlobsHidden(false)
	Check("faded and back: square mask again", LastMask() == SQUARE, tostring(LastMask()))
end

db.mmSquare = false
Refresh()

-- (Retail's zone bar: its button's BorderTop, on a theme hidden and ours in its place, hung on the button so it fades
-- with it; the game's look, the page off or its own switch: the game's again.)
do
	local clusterWas, themeWas = _G.MinimapCluster, db.styleTheme
	local cluster = CreateFrame("Frame", nil, UIParent)
	local button = CreateFrame("Button", nil, cluster)
	local top = CreateFrame("Frame", nil, button)
	local alpha = 1
	top.SetAlpha, top.GetAlpha = function(_, a) alpha = a end, function() return alpha end
	cluster.ZoneTextButton, button.BorderTop, button.StateTexture = button, top, false
	_G.MinimapCluster = cluster
	local function Theme(key)
		db.styleTheme = key
		if ns.BumpSettings then ns.BumpSettings() end
		Refresh()
	end
	Theme("game")
	Check("retail's zone bar, no theme: left alone", alpha == 1 and not ns.MinimapPartsState().bar, alpha)
	Theme("codex")
	local bar = ns.MinimapPartsState().bar
	Check("...a theme: the game's bar hidden, ours shown", alpha == 0 and bar and bar:IsShown(), alpha)
	Check("...ours hangs on the zone's button", bar and bar:GetParent() == button)
	db.mmZoneBar = false
	Refresh()
	Check("...Look the game's: its own again", alpha == 1 and not bar:IsShown(), alpha)
	db.mmZoneBar, db.mmHideZoneBar = true, true
	Refresh()
	Check("...Hidden: neither", alpha == 0 and not bar:IsShown(), alpha)
	db.mmHideZoneBar = false
	Theme("game")
	Check("...no theme again: the game's", alpha == 1 and not bar:IsShown(), alpha)
	Theme(themeWas)
	_G.MinimapCluster = clusterWas
end

-- (On a theme, Square clicked: the ring's color goes back in the same refresh, and a texture's color sets its
-- alpha as the game's does. The round ring stayed over the square map, seen in game 2026-12-25.)
do
	local themeWas = db.styleTheme
	ring.SetDesaturated = function() end
	ring.SetVertexColor = function(self, _, _, _, a) self.alpha = a or 1 end
	db.styleTheme = "codex"
	if ns.BumpSettings then ns.BumpSettings() end
	Refresh()
	Check("a theme, round: the ring drawn", ring.alpha == 1, ring.alpha)
	db.mmSquare = true
	Refresh()
	Check("...made square: the round ring hidden", ring.alpha == 0, ring.alpha)
	db.mmSquare = false
	Refresh()
	Check("...round again: the ring back", ring.alpha == 1, ring.alpha)
	db.styleTheme = themeWas
	if ns.BumpSettings then ns.BumpSettings() end
	Refresh()
	ring.SetDesaturated, ring.SetVertexColor = nil, nil
end
Check("square off: round mask back", LastMask() ~= SQUARE and LastMask() ~= nil, tostring(LastMask()))
Check("...shape back to none", Shape() == "none", Shape())
Check("...the ring back", ring.alpha == 1, ring.alpha)
Check("...border hidden", select(3, ns.MinimapSquareState()) == false)

-- The page off, then Enable Style off, with square on: round.
db.mmSquare = true
Refresh()
db.minimapStyle = false
Refresh()
Check("page off: round", Shape() == "none" and LastMask() ~= SQUARE and ring.alpha == 1, Shape() .. " " .. tostring(LastMask()))
db.minimapStyle = true
Refresh()
db.styleGeneral = false
Refresh()
Check("Enable Style off: round", Shape() == "none" and LastMask() ~= SQUARE, Shape() .. " " .. tostring(LastMask()))
db.styleGeneral = true

-- Another addon's square minimap first: left be.
db.mmSquare = false
Refresh()
local function Theirs() return "SQUARE" end
_G.GetMinimapShape = Theirs
count = #masks
db.mmSquare = true
Refresh()
Check("another addon's square map: ours stands aside", ns.MinimapSquareState() == false and #masks == count
	and _G.GetMinimapShape == Theirs, tostring(ns.MinimapSquareState()) .. " " .. (#masks - count))

-- Ours first, then another addon's: turning ours off leaves theirs be.
_G.GetMinimapShape = nil
Refresh()
Check("ours on again once theirs is gone", ns.MinimapSquareState() == true and Shape() == "SQUARE")
_G.GetMinimapShape = Theirs
count = #masks
Refresh()
Check("theirs after ours: their shape and mask left be", _G.GetMinimapShape == Theirs and #masks == count
	and ns.MinimapSquareState() == false, #masks - count)
_G.GetMinimapShape = nil

-- The rows added the same day: size, border color, parts hidden for good.
local function Part()
	local part = { alpha = 1, mouse = true }
	function part.SetAlpha(self, a) self.alpha = a end
	function part.GetAlpha(self) return self.alpha end
	function part.EnableMouse(self, m) self.mouse = m end
	function part.IsMouseEnabled(self) return self.mouse end
	return part
end
local zoomIn, zoomOut, dial = Part(), Part(), Part()
map.ZoomIn, map.ZoomOut = zoomIn, zoomOut
_G.MinimapCluster = { DielFrame = dial }
local scale = 1
map.SetScale = function(_, value) scale = value end
map.GetScale = function() return scale end
db.mmScale = 1.5
Refresh()
Check("size 150%", scale == 1.5, scale)
db.mmScale = 1
Refresh()
Check("size back to 100%", scale == 1, scale)
-- Our size over the game's: from the corner by the row, so it grows away from it; then where the game had it.
do
	local box = { GetWidth = function() return 215 end, GetHeight = function() return 226 end }
	_G.MinimapCluster.MinimapContainer = box
	local points, was = { { "CENTER", box, "CENTER", 0, 0 } }, {}
	local fakes = { GetParent = function() return box end, GetNumPoints = function() return #points end,
		GetPoint = function(_, i) return unpack(points[i or 1]) end, ClearAllPoints = function() points = {} end,
		SetPoint = function(_, ...) points[#points + 1] = { ... } end, GetWidth = function() return 198 end, GetHeight = function() return 198 end }
	local dialAt = { "CENTER", box, "CENTER", 55, 86 }
	dial.GetPoint, dial.ClearAllPoints, dial.SetPoint = function() return unpack(dialAt) end, function() end, function(_, ...) dialAt = { ... } end
	for name, fn in pairs(fakes) do was[name] = rawget(map, name) or false rawset(map, name, fn) end
	db.mmScale = 1.5
	Refresh()
	local at = points[1]
	Check("bigger: grows down and left from its corner", #points == 1 and at[1] == "TOPRIGHT" and at[4] == -8.5 and at[5] == -14, tostring(at[1]) .. " " .. tostring(at[4]) .. " " .. tostring(at[5]))
	Refresh()
	Check("...the dial on its ring", dialAt[2] == map and dialAt[4] == 82.5 and dialAt[5] == 129, tostring(dialAt[4]) .. " " .. tostring(dialAt[5]))
	db.mmScale = 1
	Refresh()
	Check("...100% again: the dial where the game had it", dialAt[2] == box and dialAt[4] == 55 and dialAt[5] == 86)
	Check("...100% again: where the game had it", #points == 1 and points[1][1] == "CENTER" and points[1][5] == 0, tostring(points[1][1]))
	for name, fn in pairs(was) do rawset(map, name, fn or nil) end
	_G.MinimapCluster.MinimapContainer = nil
end
-- Hidden: the whole row, only when it says so (mmHideRow; not for a Hidden from before), and all of it back.
do
	local cluster, row = _G.MinimapCluster, { zone = Part(), tracking = Part(), button = Part(), clock = Part(), calendar = Part(), count = Part() }
	local kept = { _G.TimeManagerClockButton, _G.GameTimeFrame, _G.AddonCompartmentFrame }
	cluster.ZoneTextButton, cluster.Tracking = row.zone, row.tracking
	row.tracking.Button = row.button
	_G.TimeManagerClockButton, _G.GameTimeFrame, _G.AddonCompartmentFrame = row.clock, row.calendar, row.count
	local function Gone()
		local n = 0
		for _, part in pairs(row) do if part.alpha == 0 and part.mouse == false then n = n + 1 end end
		return n
	end
	db.mmHideZoneBar = true
	Refresh()
	Check("Hidden from before: the name's bar only", Gone() == 1 and row.zone.alpha == 0, Gone())
	db.mmHideRow = true
	Refresh()
	Check("Hidden: all six parts of the row, no mouse", Gone() == 6, Gone())
	db.mmHideZoneBar = false
	Refresh()
	Check("...not hidden: all back", Gone() == 0 and row.clock.alpha == 1 and row.clock.mouse == true, Gone())
	db.mmHideRow = false
	Refresh()
	cluster.ZoneTextButton, cluster.Tracking = nil, nil
	_G.TimeManagerClockButton, _G.GameTimeFrame, _G.AddonCompartmentFrame = kept[1], kept[2], kept[3]
end
db.mmHideZoom, db.mmHideDial = true, true
Refresh()
Check("zoom buttons hidden, no mouse", zoomIn.alpha == 0 and zoomOut.alpha == 0 and zoomIn.mouse == false)
Check("dial hidden", dial.alpha == 0)
db.minimapStyle = false
Refresh()
Check("page off: zoom buttons and dial back", zoomIn.alpha == 1 and dial.alpha == 1 and zoomIn.mouse == true)
db.minimapStyle = true
db.mmHideZoom, db.mmHideDial = false, false
Refresh()
Check("rows off: still back", zoomIn.alpha == 1 and dial.alpha == 1)
-- A held part against CineMode's fade (ns.SetFrameAlpha): our hook gives the
-- frame a SetAlpha of its own, which must not read as a swapped no-op and be
-- written round (a player's ticked dial came back most days, run q875b).
local methods = {}
function methods.SetAlpha(self, a) self.alpha = a end
function methods.GetAlpha(self) return self.alpha end
local held = setmetatable({ alpha = 1 }, { __index = methods })
_G.MinimapCluster = { DielFrame = held }
db.mmHideDial = true
Refresh()
Check("a metatable dial: hidden, with a SetAlpha of its own", held.alpha == 0 and rawget(held, "SetAlpha") ~= nil)
ns.SetFrameAlpha(held, 1)
Check("...the fade's full alpha leaves it hidden", held.alpha == 0, held.alpha)
ns.SetFrameAlpha(held, 0.5)
Check("...and its next write too", held.alpha == 0, held.alpha)
db.mmHideDial = false
Refresh()
ns.SetFrameAlpha(held, 0.5)
Check("unticked: the fade sets it again", held.alpha == 0.5, held.alpha)
-- (A SetAlpha swapped for nothing, as Kaliel's Tracker's: still written round.)
local swapped = setmetatable({ alpha = 1 }, { __index = methods })
swapped.SetAlpha = function() end
ns.SetFrameAlpha(swapped, 0.25)
Check("a swapped no-op SetAlpha is still written round", swapped.alpha == 0.25, swapped.alpha)

for _, case in ipairs({ { "gold", 0.93 }, { "black", 0 }, { "white", 1 } }) do
	db.mmBorderColor = case[1]
	Refresh()
	local edge = ns.MinimapPartsState().edge
	Check("border color " .. case[1], math.abs(edge[1] - case[2]) < 0.01, edge[1])
end
db.mmBorderColor = "theme"

-- The update: Interface Recolor off means the new page off.
local saved = { irStyle = false, profiles = { A = { irStyle = false }, B = { irStyle = true }, C = {} },
	profileResetPoints = { R = { irStyle = false, minimapStyle = true } } }
ns.MinimapPageFromRecolor(saved)
Check("update: Recolor off, page off", saved.minimapStyle == false, tostring(saved.minimapStyle))
Check("...in a profile copy", saved.profiles.A.minimapStyle == false, tostring(saved.profiles.A.minimapStyle))
Check("...Recolor on: page left at its default", saved.profiles.B.minimapStyle == nil and saved.profiles.C.minimapStyle == nil)
Check("...a page switch already saved kept", saved.profileResetPoints.R.minimapStyle == true)
Check("the update marked done", db.minimapPageV1 == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
