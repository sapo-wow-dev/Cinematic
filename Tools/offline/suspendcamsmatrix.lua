-- Camera scripts and Shoulder Cam while Cinematic is stopped for the session
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-30-suspend-cameras.md):
--   python -I Tools/offline/run.py Tools/offline/suspendcamsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/suspendcamsmatrix.lua forever --base <ref>
-- ns.Suspend (a safety stop, /cine panic, a dev test pausing it) says it put
-- your camera and settings back. A camera script (played, or started by its
-- trigger: both go through the same start) or Shoulder Cam, on before the stop
-- or started after it, with Cinematic running, stopped, or stopped and resumed.
-- Each cell: "on" (a script playing; Shoulder Cam holding your camera settings
-- with its loop running) or "off" (none playing; your settings back, no loop).
-- The rule: stopped, nothing of theirs drives the camera; /cine resume brings
-- Shoulder Cam back (a script comes back when its trigger starts it again).
-- (2026-11-30, the simprobe run: the AFK camera started 5 minutes after a
-- stop, and Shoulder Cam kept writing its offset.)
local client = arg and arg[1] or "forever"
local made = {}
local cvars = { cameraDistanceMaxZoomFactor = "1.9", CameraKeepCharacterCentered = "1",
	CameraReduceUnexpectedMovement = "1", test_cameraOverShoulder = "0" }
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name] end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetCameraZoom = function() return 10 end
	UnitAffectingCombat = function() return false end
	IsIndoors = function() return false end
	-- (Edit Mode closed, as in the game: the stand-in's stub answered "open",
	-- and the Shoulder Cam's frames part, the driver's since 1928aa6b, holds
	-- the loop while Edit Mode is open.)
	EditModeManagerFrame = setmetatable({ IsEditModeActive = function() return false end },
		{ __index = function() return function() end end })
	-- luacheck: pop
	local create = CreateFrame
	CreateFrame = function(...) -- luacheck: ignore 121
		local frame = create(...)
		local info = debug.getinfo(2, "Sl")
		if info then made[#made + 1] = { frame = frame, at = tostring(info.source):gsub("\\", "/") .. ":" .. info.currentline } end
		return frame
	end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local function FrameAt(file, pattern)
	local n = 0
	for line in io.lines(file) do
		n = n + 1
		if line:find(pattern) then
			for _, each in ipairs(made) do
				if each.at:find(file .. ":" .. n, 1, true) then return each.frame end
			end
		end
	end
	error("matrix: no frame made at " .. file .. " " .. pattern)
end
local poller = FrameAt("Camera/ShoulderCam.lua", "^local poller = CreateFrame")
local db = ns.db
local now = 100
GetTime = function() return now end -- luacheck: ignore 121
db.enabled = true
-- (Cameras outside CineMode on: offline CineMode's never on, and Shoulder Cam
-- is a camera switch the master tick holds back.)
db.outsideCineCameras, db.cameraModes = true, true
ns.suspendQuiet = true -- (no chat line, no dev error window: a test pausing it)

local function Script()
	local zoom = ns.NewCameraScriptStep("zoom")
	zoom.to, zoom.secs = 20, 20
	return { id = "suspendTest", name = "Suspend test", steps = { zoom }, ending = {}, rules = {} }
end
local function TurnOn(part)
	if part == "script" then
		ns.PlayCameraScript(Script())
	else
		db.shoulderCam, db.shoulderCamNoticed, db.shoulderCamAlways = true, true, true
		ns.ApplyShoulderCam()
	end
end
local function Outcome(part)
	if part == "script" then return ns.PlayingCameraScript() and "on" or "off" end
	-- (A second of the driver's frames first: since 1928aa6b the poller is the
	-- one driver, its Frames follow you part too, and that part lets go of the
	-- loop only from a frame of its own, once its frames are home.)
	for _ = 1, 30 do
		local step = poller:IsShown() and poller:GetScript("OnUpdate")
		if not step then break end
		now = now + 1 / 30
		pcall(step, poller, 1 / 30)
	end
	local held = cvars.CameraKeepCharacterCentered == "0"
	-- (Resting on its timer counts as on: its frame hidden, asleep, since 6668a330.)
	local loop = poller:IsShown() or (ns.ShoulderDriveState and ns.ShoulderDriveState().asleep) or false
	if held and loop then return "on" end
	if not held and not loop then return "off" end
	return ("held=%s loop=%s"):format(tostring(held), tostring(loop))
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "suspend-cameras",
	fixed = { client = client },
	dims = {
		{ "part", { "script", "shoulder" } },
		{ "state", { "running", "stopped", "resumed" } },
		{ "started", { "before", "after" } }, -- (turned on before the stop, or after it)
	},
	cell = function(c)
		if ns.IsSuspended() then ns.Resume() end
		ns.StopCameraScript()
		db.shoulderCam = false
		ns.ApplyShoulderCam()
		now = now + 5
		if c.started == "before" then TurnOn(c.part) end
		if c.state ~= "running" then ns.Suspend("suspendcamsmatrix") end
		if c.started == "after" then TurnOn(c.part) end
		-- (A while later: Shoulder Cam's pause checks come round again.)
		now = now + 1
		if c.part == "shoulder" then ns.ApplyShoulderCam() end
		if c.state == "resumed" then ns.Resume() end
		local out = Outcome(c.part)
		if ns.IsSuspended() then ns.Resume() end
		ns.StopCameraScript()
		db.shoulderCam = false
		ns.ApplyShoulderCam()
		return out
	end,
	pins = {
		{ "", "on" },
		-- (Stopped: nothing of theirs drives the camera.)
		{ "state=stopped", "off" },
		-- (A script played by hand and cut off by the stop, or refused while
		-- stopped, isn't played again by /cine resume: one a trigger starts
		-- comes back as its trigger does.)
		{ "part=script state=resumed", "off" },
	},
})
