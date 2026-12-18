-- A camera's switch (Camera > General) off, then on, with a change of profile
-- between: just the scenes that were on come back, each profile's own. The
-- audit kit's matrix:
--   python -I Tools/offline/run.py Tools/offline/groupkeptmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/groupkeptmatrix.lua forever --base <ref>
-- Found by the checkup of 2026-12-12: what a switch turned off was kept once
-- for all profiles (db.groupKept), the scenes' ticks per profile.
-- hand: one of its scenes off by hand before, or none. between: what happens
-- between off and on: nothing; another profile and back; the same with the
-- camera flipped off and on there; flipped only off there. Then on again:
-- "as before", "all on" or the number on.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
end)
RunTimers()
if ns.MakeLazyPages then ns.MakeLazyPages("groupkept matrix") end
RunTimers()
ns.OpenOptions("Camera/Cameras") -- (Camera > Auto Cams, 2026-12-18: the cameras are its page's)
RunTimers()
ns.SwitchProfileLayout = function() end -- (Edit Mode layouts: no part of this, the stand-in has no screen size)
local db = ns.GetDB()
db.profileChosen = true
local canvas = ns.settingsCanvases["Camera/Cameras"]
local HOME = ns.ActiveProfile()
ns.NewProfile("Kept A")
RunTimers()
ns.NewProfile("Kept B")
RunTimers()

local function Rows(camera)
	local list = {}
	for _, row in ipairs(ns.CameraRowOrder()) do
		if tostring(ns.CameraRowValue(row, "camera")) == camera then list[#list + 1] = row end
	end
	return list
end
local CAMERA
for _, camera in ipairs({ "cozy", "vista", "afk", "chat", "quest", "tele" }) do
	if not CAMERA and #Rows(camera) > 1 then CAMERA = camera end
end
assert(CAMERA, "no camera several scenes play")
local function Flip()
	db.cameraModes, db.cameraScenes = true, true
	canvas.PickCameraTab(1)
	canvas.cameraGrid.Refresh()
	for _, tile in ipairs(canvas.cameraTiles) do
		if tile:IsShown() and tile.script and tile.script.id == CAMERA then
			tile.switch:GetScript("OnClick")(tile.switch, "LeftButton")
			RunTimers()
			return
		end
	end
	error("no tile for " .. CAMERA)
end
local function Go(name)
	ns.SetProfile(name)
	RunTimers()
	assert(ns.ActiveProfile() == name, "not on " .. name)
end
local function SetAll(hand)
	for i, row in ipairs(Rows(CAMERA)) do
		ns.EditScene(row, function() ns.SetCameraRowOn(row, not (hand and i == 1)) end)
	end
	db.groupKept = {}
end
local function Said()
	local said = {}
	for _, row in ipairs(Rows(CAMERA)) do said[#said + 1] = ns.CameraRowOn(row) and "1" or "0" end
	return table.concat(said)
end

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "group-kept",
	fixed = { client = client },
	dims = { { "hand", { "none", "one" } }, { "between", { "nothing", "profile", "flipped", "offThere" } } },
	cell = function(c)
		Go("Kept B")
		SetAll(false)
		Go("Kept A")
		SetAll(c.hand == "one")
		local before = Said()
		Flip()
		if Said():find("1", 1, true) then return "never went off" end
		if c.between ~= "nothing" then
			Go("Kept B")
			if c.between ~= "profile" then Flip() end
			if c.between == "flipped" then Flip() end
			if c.between == "flipped" and Said():find("0", 1, true) then return "there: not all back" end
			Go("Kept A")
		end
		Flip()
		local after = Said()
		return after == before and "as before" or not after:find("0", 1, true) and "all on" or after
	end,
	pins = { { "", "as before" } },
})
Go(HOME)
if (cells.fails or 0) > 0 then os.exit(1) end
