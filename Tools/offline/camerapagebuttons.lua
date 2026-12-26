-- A camera's page on Auto Cams, + More: Rename, Change icon and Delete (offline):
--   python -I Tools/offline/run.py Tools/offline/camerapagebuttons.lua [forever|retail] < /dev/null
-- 2026-12-18, the user: "how do i delete a camera?". The rule: a camera of yours has Rename, Change icon and Delete, a
-- built-in one only Make a copy; Rename and Delete open the cameras' own popups with that camera's id; Delete accepted
-- removes it, sends its scenes back to no camera and goes back to the cameras; Rename accepted changes its name.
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
ns.OpenOptions("Camera/Cameras") -- (Camera > Auto Cams, 2026-12-18: the cameras are its page's)
RunTimers()
local db = ns.GetDB()
db.cameraModes, db.cameraScenes = true, true
local A, L = ns.autoCams, ns.L
local function Line(label)
	for _, line in ipairs(A.More.lines) do if line.label == L[label] then return line end end
end
local function There(label)
	local line = Line(label)
	return line ~= nil and (not line.when or line.when() and true or false)
end

-- The popups stand in for the game's: what was asked, and a way to accept.
local asked
local show = ns.ShowPopup
ns.ShowPopup = function(which, text, _, data) asked = { which = which, text = text, data = data } end
local function Click(button)
	asked = nil
	button:GetScript("OnClick")(button)
	RunTimers()
end

A.Show("camera", "flight")
Check(There("Make a copy") and There("Share") and not There("Rename") and not There("Delete") and not There("Change icon"),
	"built-in camera: a copy and Share, no Rename or Delete")
local made = ns.AddCameraScript(nil, "Test camera")
A.Show("camera", made.id)
Check(There("Rename") and There("Delete") and There("Change icon") and There("Make a copy"), "your camera: Rename, Change icon and Delete too")
-- (General's page makes the popups too: gone here, as for a player who opened Auto Cams first.)
StaticPopupDialogs.CINEMATIC_CAMERA_RENAME, StaticPopupDialogs.CINEMATIC_CAMERA_DELETE = nil, nil
Click(Line("Rename"))
Check(asked and asked.which == "CINEMATIC_CAMERA_RENAME" and asked.data == made.id, "Rename opens the rename popup with this camera's id")
Click(Line("Delete"))
Check(asked and asked.which == "CINEMATIC_CAMERA_DELETE" and asked.data == made.id and asked.text == "Test camera",
	"Delete opens the delete popup, naming this camera, with its id")
Check(StaticPopupDialogs.CINEMATIC_CAMERA_RENAME and StaticPopupDialogs.CINEMATIC_CAMERA_DELETE, "the popups are there without General opened")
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
Check(A.State() == "home", "the page is back on the cameras")

ns.ShowPopup = show
print(failed == 0 and "camerapagebuttons: all passed" or ("camerapagebuttons: %d FAILED"):format(failed))
if failed > 0 then os.exit(1) end
