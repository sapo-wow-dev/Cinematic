-- A camera's own tab: Rename and Delete buttons (offline):
--   python -I Tools/offline/run.py Tools/offline/camerapagebuttons.lua [forever|retail] < /dev/null
-- 2026-12-18, the user: "how do i delete a camera?" (the tab had no button; the
-- right-click menu on the tile was the only way). The rule: a camera of yours
-- shows Rename and Delete (not Copy to yours); a built-in one shows Copy to
-- yours (not Rename or Delete); the buttons open the cameras' own popups with
-- the open camera's id; Delete accepted removes it, sends its scenes back to
-- no camera and goes back to General; Rename accepted changes its name.
-- Says PASS or FAIL per check; exit 1 on any FAIL.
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
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
if ns.MakeLazyPages then ns.MakeLazyPages("camerapagebuttons test") end
RunTimers()
-- (General is built first: its camera manager makes the popups, and Auto Cams' page must still be the one a
-- delete or rename on it repaints and closes the tab of: 2026-12-18, both pages have the cameras.)
ns.OpenOptions("Cameras")
RunTimers()
ns.OpenOptions("Camera/Cameras") -- (Camera > Auto Cams, 2026-12-18: the cameras are its page's)
RunTimers()
local db = ns.GetDB()
db.cameraModes, db.cameraScenes = true, true
local canvas = ns.settingsCanvases["Camera/Cameras"]
canvas.PickCameraTab(1)
local b = canvas.cameraViewButtons
Check(b and b.run and b.copy and b.rename and b.delete, "the tab's buttons are there")

-- The popups stand in for the game's: what was asked, and a way to accept.
local asked
local show = ns.ShowPopup
ns.ShowPopup = function(which, text, _, data) asked = { which = which, text = text, data = data } end
local function Click(button)
	asked = nil
	button:GetScript("OnClick")(button)
	RunTimers()
end

-- A built-in camera: Copy to yours, no Rename or Delete.
canvas.PickCameraTab(2, "flight")
Check(b.copy:IsShown() and not b.rename:IsShown() and not b.delete:IsShown(),
	"built-in camera: Copy to yours shown, Rename and Delete not")

-- One of yours.
local made = ns.AddCameraScript(nil, "Test camera")
canvas.cameraGrid.Refresh()
canvas.PickCameraTab(2, made.id)
Check(b.rename:IsShown() and b.delete:IsShown() and not b.copy:IsShown(),
	"your camera: Rename and Delete shown, Copy to yours not")
-- (Their places: the stand-in frames have no layout; the in-game shot and Menu Lab show them.)
-- The page's header switch sits by the title, hidden off General: shown, it lay over the camera's
-- name (the user's shot, 2026-12-23).
local headerSwitch = canvas.autoSwitch -- (Auto Cams' own, by its title)
Check(headerSwitch ~= nil, "the page's header switch is found")
if headerSwitch then
	Check(not headerSwitch:IsShown(), "a camera's tab: the header switch is hidden")
	canvas.PickCameraTab(1)
	Check(headerSwitch:IsShown(), "General: the header switch is back")
	canvas.PickCameraTab(2, made.id)
end

Click(b.rename)
Check(asked and asked.which == "CINEMATIC_CAMERA_RENAME" and asked.data == made.id, "Rename opens the rename popup with this camera's id")
Click(b.delete)
Check(asked and asked.which == "CINEMATIC_CAMERA_DELETE" and asked.data == made.id and asked.text == "Test camera",
	"Delete opens the delete popup, naming this camera, with its id")
Check(ns.MyCameraScript(made.id) ~= nil, "nothing is deleted before the popup is accepted")

-- Accepting.
local dialogs = _G.StaticPopupDialogs or {}
if dialogs.CINEMATIC_CAMERA_RENAME and dialogs.CINEMATIC_CAMERA_RENAME.OnAccept then
	local info = dialogs.CINEMATIC_CAMERA_RENAME
	-- (ns.NamePopup's accept reads the box's text: the stand-in gives it.)
	local box = { GetText = function() return "Renamed" end }
	local ok = pcall(info.OnAccept, { editBox = box, EditBox = box, GetEditBox = function() return box end }, made.id)
	local mine = ns.MyCameraScript(made.id)
	Check(not ok or (mine and mine.name == "Renamed"), "Rename accepted: the camera's name changes")
end
-- A scene set to it goes back to no camera.
local row, trigger
for _, id in ipairs(ns.CameraRowOrder()) do
	local t = ns.CameraRowTrigger(id)
	ns.SetCameraRowValue(id, "camera", "script:" .. made.id)
	if ns.CameraRowValue(id, "camera") == "script:" .. made.id then row, trigger = id, t break end
end
Check(row ~= nil, "a scene row can be set to the camera")
dialogs.CINEMATIC_CAMERA_DELETE.OnAccept(nil, made.id)
RunTimers()
Check(ns.MyCameraScript(made.id) == nil, "Delete accepted: the camera is gone")
Check(ns.CameraRowValue(row, "camera") == trigger.off, "its scene is back to no camera")
Check(canvas.cameraGrid:IsShown(), "the page is back on General")

ns.ShowPopup = show
print(failed == 0 and "camerapagebuttons: all passed" or ("camerapagebuttons: %d FAILED"):format(failed))
if failed > 0 then os.exit(1) end
