-- Head Sway's tab line and the Shoulder Cam's notice (Camera/ShoulderCam.lua's
-- ShowHeadSwayOwed, ns.ShoulderCamAgree; the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-11-head-sway-notice-line.md):
--   python -I Tools/offline/run.py Tools/offline/headswaynoticematrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/headswaynoticematrix.lua forever --base <ref>
-- Each cell: a load with the Shoulder Cam's notice accepted or not and the Head Sway
-- tab on or off; the page made; its line read; then the notice accepted and the line
-- read again. The rule: with the notice not yet accepted nothing's written, so the
-- tab says the notice comes first, not "changes apply after a reload"; accepted, the
-- tab says Head Sway turns on after a reload (the tab on).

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
local SHORT = {
	["Changes here apply after a reload or your next login."] = "changes apply after a reload",
	["Head Sway starts once you accept the Shoulder Cam's notice."] = "notice first",
	["Head Sway turns on after a reload or your next login."] = "turns on after a reload",
	["Head Sway turns off after a reload or your next login."] = "turns off after a reload",
}
local function Line(ns)
	local tab = ns.headSwayTab
	if not tab then return "no tab" end
	-- (Read as it stands: what the page and the notice's answer painted.)
	local text = tab.line:GetText()
	return SHORT[text] or tostring(text)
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
		{ "noticed=no tab=on", "notice first; accepted: turns on after a reload" },
		{ "noticed=no tab=off", "changes apply after a reload; accepted: changes apply after a reload" },
		{ "noticed=yes", "changes apply after a reload; accepted: changes apply after a reload" },
	},
})
