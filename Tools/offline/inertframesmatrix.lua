-- On but unchanged costs nothing, for the frames, the camera director and
-- their neighbors (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-inert-frames-camera.md; Tools/inert-plan.md):
--   python -I Tools/offline/run.py Tools/offline/inertframesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/inertframesmatrix.lua forever --base <ref>
-- Each matrix comes in two: what the player sees (must never change) and
-- what it costs (the pass run, a hook's work, an event kept, a loop on: the
-- only cells the fix changes).
--   frames-seen / frames-cost: the rows (a fading profile, or every row
--     Always with the Swing timer's fades off), CineMode on or off, Chat
--     Cam's Ultra immersive on or off. Seen: how many of the frames found at
--     the start are faded after 6 s of passes. Cost: the pass ran, the frames
--     held (managed), a wake event heard, the mouse's probe walked.
--   director: Enable Cameras on, on with nothing under it picked, on with
--     one trigger picked, or off. Seen: the camera now (ns.activeCam) after
--     a step. Cost: its frame's loop, its wake events, the death event kept.
--   director-hand: nothing picked, a camera started by hand, then over.
--   cooldown-numbers: the Cooldown Manager page on or off, the numbers
--     "untouched" or "game". Cost: the game's option read by a look.
--   seat-click / quest-click: Enable Cameras (and Quest talk) on or off, a
--     right-click: cost, the click noted.
--   notch-refit: a CVar written (the UI scale or a camera speed), a cover
--     shown or hidden. Cost: refits. Seen: a cover shown after is fitted.
--   detached-hook: the frames resting or not, a part detached. Cost: the
--     call stack read.
-- The rule (the user, 2026-12-03): on but unchanged costs what off costs.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local immersive = false
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end -- (no target: the Tar columns out of it)
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	-- (Frames with rows that fade with nothing keeping them up: the bars, the target.)
	-- (Their alpha kept as set: the stand-in's is always 1.)
	for _, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft", "TargetFrame" }) do
		local frame = CreateFrame("Frame", name, UIParent)
		frame.SetAlpha = function(self, alpha) self.testAlpha = alpha end
		frame.GetAlpha = function(self) return self.testAlpha or 1 end
	end
	-- (The frames the game shows only now and then, hidden as at a login: the
	-- possess bar, the queue eye, the damaged gear figure, Forever's quest
	-- timer. Shown or hidden, their scripts run, as the game runs them.)
	for _, name in ipairs({ "PossessActionBar", "QueueStatusButton", "DurabilityFrame",
		client == "forever" and "QuestTimerFrame" or nil }) do
		local frame = CreateFrame("Frame", name, UIParent)
		local up = false
		frame.IsShown = function() return up end
		frame.IsVisible = frame.IsShown
		local function Set(to, script)
			if up == to then return end
			up = to
			local fn = frame:GetScript(script)
			if fn then fn(frame) end
		end
		frame.Show = function() Set(true, "OnShow") end
		frame.Hide = function() Set(false, "OnHide") end
		frame.SetAlpha = function(self, alpha) self.testAlpha = alpha end
		frame.GetAlpha = function(self) return self.testAlpha or 1 end
	end
	-- (The Cooldown Manager's bars, one icon each: what ns.EachCooldownIcon walks.)
	for i, name in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
		"BuffBarCooldownViewer" }) do
		local bar = CreateFrame("Frame", name, UIParent)
		local icon = CreateFrame("Frame", nil, bar)
		icon.GetSpellID = function() return 1000 + i end
		bar.itemFramePool = { GetNextActive = function(_, part) if part == nil then return icon end end }
	end
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return immersive end
Minimap.GetZoom = function() return 0 end -- (a number: the stand-in's own is a stub)
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
local Matrix = dofile("Tools/offline/matrix.lua")
local function Bump() if ns.BumpSettings then ns.BumpSettings() end end

-- The frames found as at login, with the HUD's pages on (a fresh install's
-- HUD switch is off till a profile's picked).
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
Bump()
ns.BuildManagedList()
local found = { _G.MainMenuBar, _G.MultiBarBottomLeft, _G.TargetFrame }

-- Every row Always (no rule over any by default), the Swing timer's fades off.
local saved = { cineShow = {}, settings = {}, questTalk = db.questTalk, questVision = db.questVision }
for key, value in pairs(db.cineShow or {}) do saved.cineShow[key] = value end
for _, key in ipairs({ "swingSmartShow", "swingHideOffHand", "mouseover" }) do saved.settings[key] = db[key] end
for _, setting in pairs(ns.CINE_SHOW_SETTING) do saved.settings[setting] = db[setting] end
local function Rows(kind)
	db.cineShow = {}
	for key, value in pairs(saved.cineShow) do db.cineShow[key] = value end
	for key, value in pairs(saved.settings) do db[key] = value end
	if kind == "always" then
		for _, item in ipairs(ns.COMBAT_SHOW) do
			local setting = ns.CINE_SHOW_SETTING[ns.FollowKey(item.key)] or ns.CINE_SHOW_SETTING[item.key]
			if setting then db[setting] = true end
			db.cineShow[item.key] = true
			db.cineShow[ns.FollowKey(item.key)] = true
		end
		db.swingSmartShow, db.swingHideOffHand = false, false
	end
	Bump()
end

-- A tick's frames part, as Core.lua runs it: the pass, unless resting.
local ran
local function Passes(cine, seconds)
	for _ = 1, math.floor(seconds / 0.25) do
		now = now + 0.25
		ran = not ns.FramesPassWanted or ns.FramesPassWanted(immersive) ~= false
		if ran then ns.UpdateFrames(cine, 0.25) end
	end
end
local function Faded()
	local n = 0
	for _, frame in ipairs(found) do
		local alpha = frame:GetAlpha()
		if type(alpha) == "number" and alpha < 0.99 then n = n + 1 end
	end
	return n
end

local last = {}
local function FramesCell(c)
	immersive = c.immersive == "on"
	Rows(c.rows)
	ns.BuildManagedList()
	Passes(c.cine == "on", 6)
	last.faded = Faded()
	last.ran, last.held = ran, #ns.managed > 0
	ns.framesWake = nil
	wow.Fire("PLAYER_TARGET_CHANGED")
	last.woken = ns.framesWake ~= nil
	ns.framesWake = nil
	ns.framePassTimes = { probes = 0, why = {}, unsettled = {}, unsettledLast = {} }
	db.mouseover = true
	pcall(ns.HoverProbe)
	last.probed = ns.framePassTimes.probes > 0
	ns.framePassTimes = nil
	immersive = false
end

local seenCells = {}
Matrix.Run({
	name = "frames-seen",
	fixed = { client = client },
	dims = {
		{ "rows", { "fading", "always" } },
		{ "cine", { "on", "off" } },
		{ "immersive", { "off", "on" } },
	},
	cell = function(c)
		FramesCell(c)
		seenCells[("%s %s %s"):format(c.rows, c.cine, c.immersive)] = {
			ran = last.ran, held = last.held, woken = last.woken, probed = last.probed }
		return last.faded > 0 and "faded" or "all up"
	end,
	pins = {
		-- (CineMode with fading rows, or Ultra immersive: the UI goes.)
		{ "cine=on rows=fading", "faded" },
		{ "immersive=on", "faded" },
		-- (Out of CineMode, or every row Always: all up.)
		{ "cine=off immersive=off", "all up" },
		{ "rows=always immersive=off", "all up" },
	},
})

-- (The cost of the cells above, as they ran: each cell's flags.)
Matrix.Run({
	name = "frames-cost",
	fixed = { client = client },
	dims = {
		{ "rows", { "fading", "always" } },
		{ "cine", { "on", "off" } },
		{ "immersive", { "off", "on" } },
	},
	cell = function(c)
		local got = seenCells[("%s %s %s"):format(c.rows, c.cine, c.immersive)]
		if not got then return "not run" end
		return ("pass=%s held=%s woken=%s probe=%s"):format(got.ran and "yes" or "no", got.held and "yes" or "no",
			got.woken and "yes" or "no", got.probed and "walked" or "skipped")
	end,
	pins = {
		-- (Something fades: the pass, the frames, the wake events, as ever. The
		-- probe walks only with a frame faded.)
		{ "", "pass=yes held=yes woken=yes probe=walked" },
		{ "cine=off", "pass=yes held=yes woken=yes probe=skipped" },
		{ "rows=always", "pass=yes held=yes woken=yes probe=skipped" },
		-- (Nothing can fade: resting, let go, nothing heard, the probe idle.)
		{ "rows=always immersive=off", "pass=no held=no woken=no probe=skipped" },
		-- (Ultra immersive fades all: awake.)
		{ "immersive=on", "pass=yes held=yes woken=yes probe=walked" },
		{ "immersive=on cine=off", "pass=yes held=yes woken=yes probe=walked" },
	},
})
Rows("fading")
Passes(false, 2)

-- now-and-then-seen / now-and-then-cost (2026-12-12, card
-- Tools/audits/2026-12-12-frames-rest-now-and-then.md): a frame the game shows
-- only now and then (hidden 6 s, shown 6 s, hidden 6 s again), its section
-- handled or not, a camera playing or not. Seen: its alpha a tick after it
-- shows, and settled. Cost: the pass ran before, while it's up, and after.
-- now-and-then-section: the same with the frame's section switched off, for
-- the frames whose group a section holds (the possess bar's and the quest
-- timer's groups are shared: Tools/offline/sectiongatematrix.lua has those).
local SECTION = { PossessActionBar = "showInBars", QuestTimerFrame = "showInQuests",
	QueueStatusButton = client == "retail" and "showInBars" or "showInMinimap", DurabilityFrame = "showInInterface" }
local nowAndThen = client == "forever"
	and { "PossessActionBar", "QuestTimerFrame", "QueueStatusButton", "DurabilityFrame" }
	or { "PossessActionBar", "QueueStatusButton", "DurabilityFrame" }
local seenNow = {}
local function NowKey(c)
	return ("%s %s %s %s %s"):format(c.frame, c.rows, c.cine, c.camera, c.section or "on")
end
local NOW_DIMS = {
	{ "frame", nowAndThen },
	{ "rows", { "fading", "always" } },
	{ "cine", { "on", "off" } },
	{ "camera", { "none", "playing" } },
}
local function NowCell(c)
	local frame, cine = _G[c.frame], c.cine == "on"
	local cam = ns.activeCam
	db[SECTION[c.frame]] = c.section ~= "off"
	ns.activeCam = c.camera == "playing" and "afk" or nil
	ns.lastCinematic = cine
	Rows(c.rows)
	ns.BuildManagedList()
	Passes(cine, 6)
	local before = ran
	frame:Show()
	Passes(cine, 0.25)
	local first = frame:GetAlpha()
	Passes(cine, 6)
	local settled, up = frame:GetAlpha(), ran
	frame:Hide()
	Passes(cine, 6)
	seenNow[NowKey(c)] = ("before=%s up=%s after=%s"):format(before and "yes" or "no", up and "yes" or "no",
		ran and "yes" or "no")
	db[SECTION[c.frame]], ns.activeCam, ns.lastCinematic = true, cam, nil
	Bump()
	return ("first=%.2f settled=%.2f"):format(first, settled)
end
Matrix.Run({
	name = "now-and-then-seen",
	fixed = { client = client },
	dims = NOW_DIMS,
	cell = NowCell,
	pins = {
		-- (Out of CineMode all up. In it: the quest timer's kept up while one
		-- runs, the figure out of cameras, Forever's queue eye with the minimap.)
		{ "", "first=1.00 settled=1.00" },
		{ "cine=on frame=PossessActionBar", "first=0.00 settled=0.00" },
		{ "cine=on frame=QueueStatusButton rows=fading", "first=0.00 settled=0.00" },
		{ "client=retail cine=on frame=QueueStatusButton", "first=0.00 settled=0.00" },
		{ "cine=on camera=playing frame=DurabilityFrame", "first=0.00 settled=0.00" },
	},
})
Matrix.Run({
	name = "now-and-then-cost",
	fixed = { client = client },
	dims = NOW_DIMS,
	cell = function(c) return seenNow[NowKey(c)] or "not run" end,
	pins = {
		{ "", "before=yes up=yes after=yes" },
		-- (Every row Always: awake only while the frame's there.)
		{ "rows=always", "before=no up=yes after=no" },
		-- (Forever's queue eye has a row, the minimap's: Always, never awake for it.)
		{ "client=forever rows=always frame=QueueStatusButton", "before=no up=no after=no" },
	},
})
Matrix.Run({
	name = "now-and-then-section",
	fixed = { client = client },
	dims = {
		{ "frame", client == "forever" and { "DurabilityFrame", "QueueStatusButton" } or { "DurabilityFrame" } },
		{ "rows", { "fading", "always" } },
		{ "cine", { "on", "off" } },
		{ "camera", { "none", "playing" } },
		{ "section", { "off" } },
		{ "what", { "seen", "cost" } },
	},
	cell = function(c)
		local out = NowCell(c)
		return c.what == "seen" and out or seenNow[NowKey(c)]
	end,
	pins = {
		{ "what=seen", "first=1.00 settled=1.00" },
		{ "what=cost", "before=yes up=yes after=yes" },
		{ "what=cost rows=always", "before=no up=no after=no" },
	},
})
Rows("fading")
Passes(false, 2)

-- cooldown-walk (release review 2026-12-03, card
-- Tools/audits/2026-12-03-cooldown-walk-resting.md): the Cooldown Manager's
-- own looks (When ready, Flash, the ring, ticks, missing) walk its icons with
-- ns.EachCooldownIcon. The rows (fading / every row Always: the frames rest),
-- the HUD's Show in frames switch (handleFrames: the Cooldown Manager section
-- handled or not). Seen: the bars whose icons the walk visits.
Matrix.Run({
	name = "cooldown-walk",
	fixed = { client = client },
	dims = {
		{ "rows", { "fading", "always" } },
		{ "section", { "on", "off" } },
	},
	cell = function(c)
		db.handleFrames = c.section == "on"
		Rows(c.rows)
		ns.BuildManagedList()
		Passes(false, 2)
		local bars, seen = {}, {}
		ns.EachCooldownIcon(function(_, _, bar)
			if not seen[bar] then seen[bar] = true bars[#bars + 1] = bar:gsub("CooldownViewer", "") end
		end, true)
		db.handleFrames = true
		return #bars > 0 and table.concat(bars, ",") or "none"
	end,
	pins = {
		-- (Its section handled: every bar's icons, resting or not.)
		{ "section=on", "Essential,Utility,BuffIcon,BuffBar" },
		-- (Its section off: the frames let go, nothing of ours on them.)
		{ "section=off", "none" },
	},
})
Rows("fading")
Passes(false, 2)

-- Nothing picked under Enable Cameras: every trigger's rows ticked off (all
-- but keep's), the Shoulder Cam, login zoom and Skyriding Cam off. Gives
-- what puts it back.
local function PickOnly(keep)
	local undo = { settings = {} }
	for _, key in ipairs({ "shoulderCam", "loginZoom", "skyrideCam" }) do
		undo.settings[key] = db[key]
		db[key] = false
	end
	for _, trigger in ipairs(ns.CAMERA_TRIGGERS) do
		for _, id in ipairs(ns.TriggerRowIds(trigger.key)) do
			undo[#undo + 1] = { id, ns.CameraRowOn(id) }
		end
	end
	for _, each in ipairs(undo) do
		ns.SetCameraRowOn(each[1], ns.CameraRowTrigger(each[1]).key == keep)
	end
	Bump()
	return function()
		for _, each in ipairs(undo) do ns.SetCameraRowOn(each[1], each[2]) end
		for key, value in pairs(undo.settings) do db[key] = value end
		Bump()
	end
end
local function DirectorCost()
	local frame = ns.directorFrame
	return ("loop=%s events=%s dead=%s"):format(frame:GetScript("OnUpdate") and "on" or "off",
		frame._events.PLAYER_FLAGS_CHANGED and "on" or "off", frame._events.PLAYER_DEAD and "on" or "off")
end

-- The camera director: Enable Cameras on (as shipped), on with nothing
-- under it picked, on with one trigger (Flight) picked, or off.
Matrix.Run({
	name = "director",
	fixed = { client = client },
	dims = {
		{ "cameras", { "on", "none", "one", "off" } },
		{ "what", { "seen", "cost" } },
	},
	cell = function(c)
		if not ns.SetDirectorRunning then return "no director" end
		db.cameraModes = c.cameras ~= "off"
		local undo = (c.cameras == "none" or c.cameras == "one") and PickOnly(c.cameras == "one" and "Flight" or nil)
		Bump()
		ns.SetDirectorRunning(true)
		if ns.SyncDirector then ns.SyncDirector() end
		now = now + 1
		ns.DirectorStep()
		local out
		if c.what == "seen" then
			out = "camera=" .. tostring(ns.activeCam)
		else
			out = DirectorCost()
		end
		ns.SetDirectorRunning(false)
		if undo then undo() end
		db.cameraModes = true
		Bump()
		return out
	end,
	pins = {
		{ "what=seen", "camera=nil" },
		{ "what=cost", "loop=on events=on dead=on" },
		{ "cameras=none what=cost", "loop=off events=off dead=on" },
		{ "cameras=off what=cost", "loop=off events=off dead=on" },
	},
})

-- Nothing picked, a camera started by hand (its key: ns.manualCam), then
-- over: awake for it, asleep again after.
Matrix.Run({
	name = "director-hand",
	fixed = { client = client },
	dims = {
		{ "hand", { "none", "started", "ended" } },
	},
	cell = function(c)
		if not ns.SetDirectorRunning then return "no director" end
		local undo = PickOnly(nil)
		-- (Standing on the ground: the stand-in's taxi would end it at once.)
		local onTaxi, moving = ns.OnTaxi, ns.playerMoving
		ns.OnTaxi, ns.playerMoving = function() return false end, false
		ns.SetDirectorRunning(true)
		if c.hand ~= "none" then
			ns.manualCam = "afk"
			ns.WakeDirector("test")
			now = now + 1
			ns.DirectorStep()
		end
		if c.hand == "ended" then
			ns.manualCam = nil
			now = now + 1
			ns.DirectorStep()
		end
		local out = DirectorCost()
		ns.manualCam = nil
		ns.SetDirectorRunning(false)
		ns.OnTaxi, ns.playerMoving = onTaxi, moving
		undo()
		return out
	end,
	pins = {
		{ "", "loop=off events=off dead=on" },
		{ "hand=started", "loop=on events=on dead=on" },
	},
})

-- The Cooldown Manager's numbers: a look with the page on or off, the base row untouched or the game's.
local cvarReads = 0
local getCVarBool = GetCVarBool
GetCVarBool = function(name, ...)
	if name == "countdownForCooldowns" then cvarReads = cvarReads + 1 end
	return getCVarBool(name, ...)
end
Matrix.Run({
	name = "cooldown-numbers",
	fixed = { client = client },
	dims = {
		{ "page", { "on", "off" } },
		{ "numbers", { "untouched", "game" } },
	},
	cell = function(c)
		db.handleCooldowns = c.page == "on"
		db.cooldownFollowNumbers = c.numbers == "game"
		db.cooldownShowNumbers = true
		Bump()
		cvarReads = 0
		local ok, err = pcall(ns.ApplyCooldownNumbers)
		db.handleCooldowns = true
		Bump()
		if not ok then return "error: " .. tostring(err) end
		return cvarReads > 0 and "looked" or "idle"
	end,
	pins = {
		{ "", "idle" },
		{ "page=on numbers=game", "looked" },
	},
})
GetCVarBool = getCVarBool

-- A right-click on the world: the seat watch (Camera.lua) and the quest
-- camera's click (QuestCam.lua, ns.ClickedX) note it, or not.
Matrix.Run({
	name = "world-click",
	fixed = { client = client },
	dims = {
		{ "cameras", { "on", "off" } },
		{ "questTalk", { "on", "off" } },
	},
	cell = function(c)
		db.cameraModes = c.cameras == "on"
		db.questVision, db.questTalk = c.questTalk == "on", c.questTalk == "on" -- (Quest talk, its hub on too)
		Bump()
		ns.seatDebug = nil
		now = now + 100 -- (the last cell's click long gone)
		wow.Fire("GLOBAL_MOUSE_DOWN", "RightButton")
		wow.Fire("GLOBAL_MOUSE_UP", "RightButton")
		local out = ("seat=%s quest=%s"):format(ns.seatDebug and "noted" or "idle",
			ns.ClickedX and ns.ClickedX() ~= nil and "noted" or "idle")
		db.cameraModes, db.questVision, db.questTalk = true, saved.questVision, saved.questTalk
		Bump()
		return out
	end,
	pins = {
		{ "", "seat=noted quest=noted" },
		-- (A seat sits you down with the cameras off too: ns.IsSitting.)
		{ "cameras=off questTalk=off", "seat=noted quest=idle" },
	},
})

-- A CVar written: the world covers fitted again only for the UI's scale, and
-- only while one shows. (Every cover swapped for one of the test's own.)
local refits = 0
local refit = ns.RefitWorldCovers
ns.RefitWorldCovers = function(...)
	refits = refits + 1
	return refit(...)
end
local covers = ns.worldCovers
Matrix.Run({
	name = "notch-refit",
	fixed = { client = client },
	dims = {
		{ "cvar", { "uiScale", "cameraYawMoveSpeed" } },
		{ "cover", { "shown", "hidden" } },
		{ "what", { "seen", "cost" } },
	},
	cell = function(c)
		local cover = CreateFrame("Frame")
		ns.worldCovers = {}
		ns.CoverWorld(cover)
		cover:SetShown(c.cover == "shown")
		refits = 0
		wow.Fire("CVAR_UPDATE", c.cvar, "1")
		local out
		if c.what == "seen" then
			cover:Show()
			out = cover.notchGap ~= nil and "fitted" or "unfitted"
		else
			out = refits > 0 and "refit" or "idle"
		end
		ns.worldCovers = covers
		return out
	end,
	pins = {
		{ "what=seen", "fitted" },
		{ "what=cost", "idle" },
		{ "what=cost cvar=uiScale cover=shown", "refit" },
	},
})
ns.RefitWorldCovers = refit

-- A part detached by someone (SetIgnoreParentAlpha): who did it read from
-- the stack, unless the frames rest with nothing of ours faded.
local stacks = 0
local stack = ns.Stack
ns.Stack = function(...)
	stacks = stacks + 1
	return stack(...)
end
Matrix.Run({
	name = "detached-hook",
	fixed = { client = client },
	dims = {
		{ "frames", { "awake", "resting" } },
	},
	cell = function(c)
		local wasResting = ns.framesResting
		ns.framesResting = c.frames == "resting"
		stacks = 0
		local part = CreateFrame("Frame"):CreateTexture()
		ns.OnIgnoreParentAlpha(part, true)
		ns.framesResting = wasResting
		return stacks > 0 and "stack read" or "skipped"
	end,
	pins = {
		{ "", "stack read" },
		{ "frames=resting", "skipped" },
	},
})
ns.Stack = stack

-- (Every frame found at the start has a row: none would fade in CineMode
-- with every row Always. A frame with none would wake the pass for good.)
Rows("always")
ns.BuildManagedList()
if ns.AnyRowFadesAgain then ns.AnyRowFadesAgain() end
local covered = ns.AnyRowFades and ns.AnyRowFades() == false
print((covered or not ns.AnyRowFades) and "PASS every frame found has a row (rows Always: nothing fades)"
	or "FAIL a frame found with no row Always over it (ns.AnyRowFades true with every row Always)")
Rows("fading")
-- luacheck: pop
