-- Opacity while hidden (CineMode tab: db.hiddenAlpha; a row's own in its
-- Rule editor: db.rowHiddenAlpha), the frames pass run for a few seconds
-- in CineMode with nothing keeping the bars up:
--   python -I Tools/offline/run.py Tools/offline/hiddenalpha.lua [forever|retail] < /dev/null
-- What the screen gets (the frame's alpha) for: 0% (hidden, as before),
-- the CineMode tab's 30%, a row's own 0% under it, a row's own 30% with the
-- tab at 0, a row following one with its own, Immersive and CineMode off.
-- And what the rest goes by stays "hidden": entry.alpha 0 under a floor.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local immersive = false
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	-- (Action bars 1 and 2: their alpha kept as set.)
	for _, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft" }) do
		local frame = CreateFrame("Frame", name, UIParent)
		frame.SetAlpha = function(self, alpha) self.testAlpha = alpha end
		frame.GetAlpha = function(self) return self.testAlpha or 1 end
		frame.CinematicDrift = false -- (a real bar has none; the stand-in's would answer a stub)
	end
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return immersive end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end

local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
-- (Neither bar kept up in CineMode: their Always off.)
db.cineShow = db.cineShow or {}
db.cineShow.mainbar, db.cineShow.bottomleft = false, false
ns.BumpSettings()
ns.BuildManagedList()
local main, left = _G.MainMenuBar, _G.MultiBarBottomLeft
local function EntryOf(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return entry end
	end
end
Check(EntryOf(main) and EntryOf(left), "both bars are managed")

local function Passes(cine, seconds)
	for _ = 1, math.floor(seconds / 0.25) do
		now = now + 0.25
		if not ns.FramesPassWanted or ns.FramesPassWanted(immersive) ~= false then ns.UpdateFrames(cine, 0.25) end
	end
end
local function Set(master, own, follow)
	db.hiddenAlpha = master
	db.rowHiddenAlpha = own or {}
	db.rowFollow = follow or {}
	ns.BumpSettings()
end

-- 1: as before (0%): hidden.
Set(0)
Passes(true, 6)
Check(Near(main:GetAlpha(), 0) and Near(left:GetAlpha(), 0), "0%: both bars hidden", main:GetAlpha())

-- 2: the CineMode tab's 30%: both faint, entry.alpha still 0 (hidden to the rest).
Set(0.3)
Passes(true, 1)
Check(Near(main:GetAlpha(), 0.3) and Near(left:GetAlpha(), 0.3), "30%: both bars at 30%",
	("%s %s"):format(tostring(main:GetAlpha()), tostring(left:GetAlpha())))
Check(EntryOf(main).alpha == 0, "30%: the bar's fade still says hidden (entry.alpha 0)", EntryOf(main).alpha)

-- 3: 30% everywhere, action bar 2's own 0%: dim everything but one.
Set(0.3, { bottomleft = 0 })
Passes(true, 1)
Check(Near(main:GetAlpha(), 0.3) and Near(left:GetAlpha(), 0), "30% but bar 2's own 0%: bar 1 faint, bar 2 hidden",
	("%s %s"):format(tostring(main:GetAlpha()), tostring(left:GetAlpha())))

-- 4: the tab at 0, action bar 1's own 30%: dim one.
Set(0, { mainbar = 0.3 })
Passes(true, 1)
Check(Near(main:GetAlpha(), 0.3) and Near(left:GetAlpha(), 0), "0% but bar 1's own 30%: only bar 1 faint",
	("%s %s"):format(tostring(main:GetAlpha()), tostring(left:GetAlpha())))

-- 5: bar 2 following bar 1, no value of its own: bar 1's.
Set(0, { mainbar = 0.3 }, { bottomleft = "mainbar" })
Passes(true, 1)
Check(Near(left:GetAlpha(), 0.3), "bar 2 following bar 1: bar 1's 30%", left:GetAlpha())
Check(Near(ns.RowHiddenAlpha("bottomleft"), 0.3) and Near(ns.RowHiddenAlpha("right1"), 0),
	"ns.RowHiddenAlpha: the leader's, else the tab's")

-- 6: Immersive: gone, whatever is set.
Set(0.3)
immersive = true
Passes(true, 1)
Check(Near(main:GetAlpha(), 0), "Immersive: hidden at 30%", main:GetAlpha())
immersive = false

-- 7: back to 30%, then out of CineMode: up at full, and a fade-in from the floor.
Set(0.3)
Passes(true, 1)
now = now + 0.25
ns.UpdateFrames(false, 0.25)
local mid = main:GetAlpha()
Check(type(mid) == "number" and mid >= 0.3 - 0.01, "fading in: never below its floor", mid)
Passes(false, 4)
Check(Near(main:GetAlpha(), 1), "out of CineMode: up at full", main:GetAlpha())

-- 8: the floor's math, and none once the setting is back to 0.
Check(Near(ns.DrawnAlpha({ hiddenFloor = 0.3, alpha = 0.5 }), 0.65) and Near(ns.DrawnAlpha({ alpha = 0.5 }), 0.5),
	"ns.DrawnAlpha: floor + (1 - floor) * alpha")
Set(0)
Passes(true, 6)
Check(EntryOf(main).hiddenFloor == nil and Near(main:GetAlpha(), 0), "back to 0%: no floor, hidden")

-- 9: the rule editor offers it for rows with frames only.
Check(ns.RowFadesFrames("mainbar") == true and ns.RowFadesFrames("no such row") == false,
	"ns.RowFadesFrames: a bar's row yes, an unknown key no")

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop
