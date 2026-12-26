-- Head Sway's tab line and the Shoulder Cam's notice (Camera/ShoulderCam.lua's
-- ShowHeadSwayOwed, ns.ShoulderCamAgree; the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-11-head-sway-notice-line.md):
--   python -I Tools/offline/run.py Tools/offline/headswaynoticematrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/headswaynoticematrix.lua forever --base <ref>
-- Each cell: a load with the Shoulder Cam's notice accepted or not and the Head Sway
-- tab on or off; the page made; its picture's word read; then the notice accepted and it's
-- read again. The rule: with the notice not yet accepted nothing's written, so the
-- tab says it waits for the notice; accepted, a reload is owed (the tab on).

local ON = { cameraModes = true, shoulderCam = true, headSwayStrength = 3.5, headSwayMoving = 0.8,
	headSwayStanding = 0.3, headSwayRange = 25, headSwayDeadZone = 0.01, headSwayMovingDamp = 6,
	headSwayStandingDamp = 7, headSwayFirstDamp = 15 }
local TAB = "tabOn:Shoulder Cam/page:headsway"

local function Load(noticed, tab)
	local saved = {}
	for k, v in pairs(ON) do saved[k] = v end
	saved.shoulderCamNoticed, saved[TAB] = noticed or nil, tab
	_G.CinematicDB = saved
	return dofile("Tools/offline/load.lua")("forever", nil, function()
		_G.GameEvent = { UnregisterInternalEvent = function() end }
		-- luacheck: push ignore 111 112 113 121 122
		StaticPopup_Show = function() end
		StaticPopup_Hide = function() end
		StaticPopup_Visible = function() end
		C_EditMode = { GetLayouts = function() return { layouts = {}, activeLayout = 1 } end,
			SetActiveLayout = function() end }
		-- luacheck: pop
	end)
end
-- What the tab says: its picture's word, and whether a reload's owed (its button).
local function Line(ns)
	local tab = ns.headSwayTab
	if not tab then return "no tab" end
	rawset(tab.picture, "IsVisible", function() return true end)
	tab.picture.Paint()
	local said = tab.chip.said
	return (said == "Waits for the Shoulder Cam's notice" and "notice first" or said or "nothing")
		.. (tab.button:IsShown() and " + reload" or "")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "head-sway-notice",
	fixed = { client = "forever" },
	dims = { { "noticed", { "no", "yes" } }, { "tab", { "on", "off" } } },
	cell = function(c)
		local ns = Load(c.noticed == "yes", c.tab == "on")
		local canvas = ns.settingsCanvases and ns.settingsCanvases["Shoulder Cam"]
		if not canvas then return "no page" end
		ns.MakeLazyPages("test", { { canvas = canvas } })
		local before = Line(ns)
		ns.ShoulderCamAgree()
		return before .. "; accepted: " .. Line(ns)
	end,
	pins = {
		{ "noticed=no tab=on", "notice first; accepted: nothing + reload" },
		{ "noticed=no tab=off", "Off; accepted: Off" },
		{ "noticed=yes tab=on", "nothing; accepted: nothing" },
		{ "noticed=yes tab=off", "Off; accepted: Off" },
	},
})
