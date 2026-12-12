-- The camera scripts' turn speed setting kept in the game's range (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-30-script-speed-range.md):
--   python -I Tools/offline/run.py Tools/offline/scriptspeedmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/scriptspeedmatrix.lua forever --base <ref>
-- The AFK camera script played 45 seconds (its turn, then its drift or pause),
-- its Drift on or off, its turn speed slow or fast, the drift slow or fast.
-- Each cell: "in range" when every cameraYawMoveSpeed written is within the
-- game's 0.1-360, else "out" with the highest. The rule: never outside it (the
-- game refuses it: "Value out of range (0.100000 - 360.000000)", 116 times in
-- 2 minutes of the AFK camera, the simprobe run 2026-11-30: its turn handed
-- over to the slow drift sent up to 1024).
local client = arg and arg[1] or "forever"
local cvars = {}
local writes, made = {}, {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name] end
	SetCVar = function(name, value)
		cvars[name] = tostring(value)
		writes[#writes + 1] = { name, tonumber(value) }
	end
	GetCameraZoom = function() return 10 end
	UnitAffectingCombat = function() return false end
	IsIndoors = function() return false end
	-- (No mouse on the camera: the loader's stub answers "stub", which counts as
	-- held since 2026-12-07, so the script stopped before its turn.)
	IsMouselooking = function() return false end
	IsMouseButtonDown = function() return false end
	for _, way in ipairs({ "Left", "Right", "Up", "Down", "In", "Out" }) do
		_G["MoveView" .. way .. "Start"] = function() end
		_G["MoveView" .. way .. "Stop"] = function() end
	end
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
local watcher = ns.cameraScriptWatcher or FrameAt("Camera/CameraScripts.lua", "^local watcher = CreateFrame")
local db = ns.db
local now = 100
GetTime = function() return now end -- luacheck: ignore 121
db.enabled, db.outsideCineCameras = true, true
ns.ClaimCamera = function() return true end -- (no one else's camera offline: ours may move it)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "script-speed-range",
	fixed = { client = client },
	dims = {
		{ "drift", { "on", "off" } },
		{ "turn", { "slow", "fast" } },       -- (idleOrbitSpeed 6, the default, or 30 degrees a second)
		{ "driftSpeed", { "slow", "fast" } }, -- (idleOrbitDriftSpeed 1, the default, or 4)
	},
	cell = function(c)
		if ns.IsSuspended() then ns.Resume() end
		ns.StopCameraScript()
		-- (Your speeds; a cell before's held ones stay noted as yours: its
		-- release waits on a C_Timer, which never fires offline.)
		cvars.cameraYawMoveSpeed, cvars.cameraPitchMoveSpeed, cvars.cameraZoomSpeed = "173.39", "90", "20"
		db.idleOrbitDrift = c.drift == "on"
		db.idleOrbitSpeed = c.turn == "slow" and 6 or 30
		db.idleOrbitDriftSpeed = c.driftSpeed == "slow" and 1 or 4
		now = now + 60
		for i = #writes, 1, -1 do writes[i] = nil end
		if ns.PlayCameraScript(ns.CameraScriptToPlay("afk")) ~= true then return "didn't play" end
		ns.SyncFeatureLoops()
		for _ = 1, 20 * 45 do
			now = now + 0.05
			local update = watcher._scripts and watcher._scripts.OnUpdate
			if update then pcall(update, watcher, 0.05) end
		end
		ns.StopCameraScript()
		local most, sent = nil, 0
		for _, w in ipairs(writes) do
			if w[1] == "cameraYawMoveSpeed" and w[2] then
				sent = sent + 1
				if w[2] > 360 or w[2] < 0.1 then most = math.max(most or 0, w[2]) end
			end
		end
		if sent == 0 then return "no turn" end
		return most and ("out (%.0f)"):format(most) or "in range"
	end,
	pins = {
		{ "", "in range" },
	},
})
