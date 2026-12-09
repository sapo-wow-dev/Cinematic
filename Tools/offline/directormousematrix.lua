-- The camera director's mouseover event (Camera/Director.lua: UPDATE_MOUSEOVER_UNIT
-- wakes it for the rule words of the mouse), every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-09-director-mouse-event.md):
--   python -I Tools/offline/run.py Tools/offline/directormousematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/directormousematrix.lua forever --base <ref>
-- A fresh load per cell, the director awake and resting (the Shoulder Cam
-- on), on a clock with real timers. A camera row's rule naming a mouse word
-- or not; a trigger held by its Only if naming one: never, held now, or held
-- and then let go (its episode over). Each cell: the event registered or not
-- once it has rested again.
-- The rule (the checkup 2026-12-09): registered while a row's rule or a held
-- trigger's Only if names a mouse word, and only then.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local FPS = 60
local DT = 1 / FPS

local function Cell(c)
	local clock = 1000
	local timers, seq = {}, 0
	local mouseOn = {} -- (frame -> registered)
	local function Install()
		GetTime = function() return clock end
		debugstack = function() return "" end
		local function Timer(delay, fn, every, times)
			seq = seq + 1
			local t = { at = clock + math.max(delay or 0, 0), fn = fn, every = every, times = times, seq = seq }
			function t.Cancel(self) self.cancelled = true end
			function t.IsCancelled(self) return self.cancelled == true end
			timers[#timers + 1] = t
			return t
		end
		C_Timer = {
			After = function(delay, fn) Timer(delay, fn) end,
			NewTimer = function(delay, fn) return Timer(delay, fn) end,
			NewTicker = function(every, fn, times) return Timer(every, fn, every, times) end,
		}
	end
	local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
	-- (The director's own: the call from Camera/Director.lua, through pcall or not.)
	local function Director()
		for level = 3, 6 do
			local info = debug.getinfo(level, "S")
			if info and tostring(info.source):gsub("\\", "/"):find("Camera/Director%.lua") then return true end
		end
		return false
	end
	local reg, unreg = wow.Methods.RegisterEvent, wow.Methods.UnregisterEvent
	wow.Methods.RegisterEvent = function(self, event, ...)
		if event == "UPDATE_MOUSEOVER_UNIT" and Director() then mouseOn[self] = true end
		if reg then return reg(self, event, ...) end
	end
	wow.Methods.UnregisterEvent = function(self, event, ...)
		if event == "UPDATE_MOUSEOVER_UNIT" and Director() then mouseOn[self] = nil end
		if unreg then return unreg(self, event, ...) end
	end
	local function Tick()
		clock = clock + DT
		local due = {}
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.cancelled then table.remove(timers, i)
			elseif t.at <= clock + 1e-9 then due[#due + 1] = t end
		end
		table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.seq < b.seq end)
		for _, t in ipairs(due) do
			if not t.cancelled then
				pcall(t.fn, t)
				if t.every and not t.cancelled then t.at = t.at + t.every else t.cancelled = true end
			end
		end
		for _, frame in ipairs({ ns.directorFrame, ns.orbitFrame }) do
			local run = frame and frame:IsShown() and frame:GetScript("OnUpdate")
			if run then run(frame, DT) end
		end
	end
	local function Run(seconds) for _ = 1, math.floor(seconds * FPS + 0.5) do Tick() end end

	local word = ns.hoverState and ns.hoverState.fields and ns.hoverState.fields[1]
	if not word then return "no mouse word" end
	local db = ns.db
	db.cameraModes, db.cameraScenes = true, true
	db.shoulderCamNoticed, db.shoulderCam, db.shoulderCamAlways = true, true, true
	ns.RowOnNow = function() return true end
	-- (The words: a camera row's rule, a held trigger's Only if.)
	local held = c.held == "now" or c.held == "released"
	ns.CameraRowWhenTexts = function(add) if c.row == "yes" then add(word) end end
	ns.TriggerGateWatch = function(_, rule)
		if held and rule then rule(word) end
		return nil
	end
	ns.framesSettled, ns.framesFadeOnly = true, nil
	wow.Fire("PLAYER_ENTERING_WORLD")
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.DirectorSettingsChanged then ns.DirectorSettingsChanged() end
	if ns.SetDirectorRunning then ns.SetDirectorRunning(true) end
	Run(4)
	-- (A second rest while held: the rows' words kept from the first by then.)
	ns.WakeDirector("test: a second rest")
	Run(4)
	if c.held == "released" then
		held = false
		ns.WakeDirector("test: the trigger let go")
		Run(4)
	end
	if not (ns.DirectorResting and ns.DirectorResting()) then return "not resting" end
	return next(mouseOn) and "registered" or "not registered"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "director-mouse-event",
	fixed = { client = client },
	dims = {
		{ "row", { "yes", "no" } },
		{ "held", { "never", "now", "released" } },
	},
	cell = Cell,
	pins = {
		{ "row=yes", "registered" },
		{ "row=no held=now", "registered" },
		{ "row=no held=never", "not registered" },
		{ "row=no held=released", "not registered" },
	},
})
-- luacheck: pop
