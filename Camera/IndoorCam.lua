-- Cinematic: the Indoors camera (Auto Cams' Indoors row; off to start with). Going indoors, a building or a cave, it
-- zooms in to indoorCamDistance if you're further out; going back out, it zooms back to the distance you had. The
-- user, 2026-12-28: "zooms in when you are indoors. back out when you are outdoors".
--
-- It isn't a scene that runs and ends (CameraScripts.lua), as you walk all through it: it changes the distance the
-- others call yours. So one of ours playing as you cross a doorway isn't cut off: what it goes back to is changed
-- (Rebase), and this zooms once the view's free.
--
-- Its rules:
--   - Where (its row's places, rule, Calm Timer, CineMode) decides whether it starts. Once in, it stays in until
--     you're out: a fight or CineMode ending inside doesn't swing the zoom about.
--   - You scroll (or take a saved view) meanwhile: the distance is yours. It lets go, and doesn't zoom back out.
--   - Never on a flight path: the game calls you indoors around some of them.
--   - GetCameraZoom never shows a wall's pull-in (rule: the "walls" run), so a tight room doesn't confuse it.
--
-- Cost: off, nothing (its loops are off). On, five looks a second on a game timer: IsIndoors (0.004 ms) and a few
-- table reads, no garbage. A frame's work only while it zooms: one GetCameraZoom and at most one zoom ask.
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Camera/IndoorCam.lua")
ns.DEFAULTS.indoorCamDistance = 4 -- yards it zooms in to (if you're further out)
ns.DEFAULTS.indoorCamWait = 0.5   -- seconds indoors (or out) before it moves: a doorway brushed past doesn't count
ns.DEFAULTS.indoorCamTime = 2     -- seconds the zoom takes, each way
ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
if not ns.RegisterCamera or not _G.IsIndoors then return end

local WHO, KEY = "indoor", "Indoors"
local LOOK = 0.2        -- seconds between looks
local CLOSE = 0.3       -- yards: near enough to count as there
local LOGIN_WAIT = 2.5  -- seconds after a loading screen before it looks (the scenes' own put-back goes at 1.5)
local GIVE_UP = 1.5     -- seconds past its time a zoom may still be landing

-- home: your distance outdoors, while it has you zoomed in (nil: it hasn't). target: the distance it zoomed in to.
-- since: when it took over or last moved (a zoom of yours after it is yours). goal: a zoom still to do. inside: as
-- settled; seen, seenAt: the last look's answer and when it changed. let: you took the zoom, till you go out.
local me = { inside = false, seenAt = -math.huge, since = -math.huge, holdTill = 0, let = false }
local glide = { on = false }
local look, move = CreateFrame("Frame"), CreateFrame("Frame")

local function Zoom() return GetCameraZoom and GetCameraZoom() or nil end
local function SwitchedOn()
	return ns.db ~= nil and ns.db.enabled and ns.Setting("cameraScenes") ~= false and ns.TriggerAnyRow(KEY) or false
end
-- Whether it may start here and now.
local function MayStart()
	return ns.TriggerSetting(KEY, "camera") == "indoor" and not ns.SceneHeldToCine(KEY)
end
-- You picked a distance since `t`: a scroll, or a saved view.
local function YoursSince(t)
	return ns.PlayerZoomedSince(t) or (ns.lastPlayerViewAt or -math.huge) > t
end

-- Your distance as the camera playing now has it (what it goes back to), else the camera's.
local function YourZoom()
	return ns.CameraScriptHome() or ns.QuestCamHeldHome() or ns.ChatCamHome and ns.ChatCamHome() or ns.PlayerZoom()
end
-- ...and that changed for whichever of them has one.
local function Rebase(to)
	ns.CameraScriptHome(to, tonumber(ns.db.indoorCamTime) or 2)
	ns.QuestCamHeldHome(to)
	if ns.ChatCamHome then ns.ChatCamHome(to) end
	ns.IdleZoomHome(to)
	if ns.db.takeoffZoom then ns.db.takeoffZoom = to end
end

-- The zoom: a path eased over its time, each frame's part asked in whole fiftieths of a yard (ns.ZoomAsk; rule
-- forever.camera.zoom-ask-fiftieths). aim is where the asks so far have it heading, so a slow zoom speed setting is
-- never asked twice for the same yards; once the camera's been still a moment, it's where the camera is.
local function StopGlide() glide.on = false end
local function StartGlide(goal)
	glide.on, glide.t, glide.from, glide.to = true, 0, Zoom(), goal
	glide.secs = math.max(0.3, tonumber(ns.db.indoorCamTime) or 2)
	glide.aim, glide.last, glide.still = glide.from, glide.from, 0
	ns.Log("zoom", ("indoors camera: %.1f -> %.1f yards"):format(glide.from, goal))
	ns.WakeFeatureLoop(move)
end
local function StepGlide(_, elapsed)
	if not glide.on then return end
	if ns.IsSuspended() or YoursSince(me.since) then return StopGlide() end
	elapsed = math.min(elapsed, 0.1)
	local zoom = Zoom()
	glide.still = math.abs(zoom - glide.last) < 0.002 and glide.still + elapsed or 0
	glide.last = zoom
	if glide.still > 0.15 then glide.aim = zoom end
	glide.t = glide.t + elapsed
	local share = math.min(1, glide.t / glide.secs)
	local want = glide.from + (glide.to - glide.from) * (0.5 - 0.5 * math.cos(math.pi * share))
	local out = glide.to > glide.from
	local ahead, left = want - glide.aim, math.abs(glide.to - glide.aim)
	if ahead ~= 0 and (ahead > 0) == out then
		local ask = ns.ZoomAsk(math.abs(ahead), left)
		if ask > 0 then
			if ns.CameraCall(WHO, out and "CameraZoomOut" or "CameraZoomIn", ask) then
				glide.aim = glide.aim + (out and ask or -ask)
			else
				-- (Another camera took the view, or the zoom guard holds ours: the look picks it up again.)
				me.goal = glide.to
				return StopGlide()
			end
		end
	end
	if share >= 1 and (math.abs(glide.to - zoom) < 0.1 or glide.t > glide.secs + GIVE_UP) then StopGlide() end
end

-- Let go where the camera is: nothing of ours left to do.
local function LetGo()
	me.home, me.target, me.goal = nil, nil, nil
	StopGlide()
end
local function GoTo(goal)
	Rebase(goal)
	me.goal, me.since = goal, GetTime()
	StopGlide()
end
local function Target() return math.max(1, tonumber(ns.db.indoorCamDistance) or 4) end
-- Another of ours has the view: a script playing, a quest giver's talk, a conversation, or a zoom back out of theirs
-- held till you walk off (it goes to the distance changed for it above).
local function OthersBusy()
	return ns.PlayingCameraScript() ~= nil or ns.QuestCamActive() or ns.QuestCamZoomingBack()
		or ns.CameraHolder(WHO, true) ~= nil
end

local function Look()
	if ns.IsSuspended() or not ns.db then return LetGo() end
	local now = GetTime()
	if now < me.holdTill or not Zoom() then return end
	local on = SwitchedOn()
	local seen = on and not ns.OnTaxi() and ns.Flag(IsIndoors()) and true or false
	if seen ~= me.seen then me.seen, me.seenAt = seen, now end
	-- (Switched off, or on a flight: out at once.)
	if seen ~= me.inside and (now - me.seenAt >= (tonumber(ns.db.indoorCamWait) or 0) or not on) then
		me.inside, me.let = seen, false
	end
	if (me.home or me.goal) and YoursSince(me.since) then
		ns.Log("zoom", "indoors camera: you zoomed, so it stays where you put it")
		me.let = me.inside
		LetGo()
	end
	-- (After a loading screen: where you are now may be a place it's off in, from a cave into a dungeon say.)
	local moved = me.moved
	me.moved = nil
	if me.home and (not me.inside or moved and not MayStart()) then
		local home = me.home
		me.home, me.target = nil, nil
		GoTo(home)
	elseif me.home and me.target ~= Target() then
		me.target = Target() -- (its slider moved while you're inside)
		GoTo(math.min(me.target, me.home))
	elseif me.inside and not me.home and not me.let and not YoursSince(now - ns.PLAYER_ZOOM_WAIT) and MayStart() then
		-- (Still on its way back out from the last room: that's where you were headed.)
		local home = me.goal or glide.on and glide.to or YourZoom()
		if home and home > Target() + CLOSE then
			me.home, me.target = home, Target()
			GoTo(me.target)
		end
	end
	if me.goal and not glide.on then
		if math.abs(Zoom() - me.goal) < CLOSE then
			me.goal = nil
		elseif not OthersBusy() then
			local goal = me.goal
			me.goal = nil
			StartGlide(goal)
		end
	end
end

ns.zoomWhileSteering[WHO] = true -- (you walk through most doors steering with the mouse; your own zooming still stops it)
ns.RegisterCamera(WHO, function() return glide.on end, function(what)
	if what == "zoom" or what == "SetView" or what == "ResetView" then StopGlide() end
end)
ns.FeatureLoop(look, Look, function() return me.home ~= nil or me.goal ~= nil or SwitchedOn() end, LOOK)
ns.FeatureLoop(move, StepGlide, function() return glide.on end)
ns.OnSafetyStop(LetGo)

-- Logged out (or /reload) indoors: the distance to go back to is kept for this character, for when you're next out.
local function Me()
	local guid = UnitGUID("player")
	if issecretvalue and issecretvalue(guid) then return nil end
	return type(guid) == "string" and guid or nil
end
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGOUT" then
		-- (inside: zoomed in, or on its way; else cut off on its way back out.)
		local to = me.home or me.goal or glide.on and glide.to or nil
		if ns.db then
			ns.db.indoorZoomBack = to and { to = to, inside = me.home ~= nil, at = Zoom(), who = Me() } or nil
		end
		return
	end
	me.holdTill, me.moved = GetTime() + LOGIN_WAIT, true
	local back = ns.db and ns.db.indoorZoomBack
	if not back then return end
	ns.db.indoorZoomBack = nil
	C_Timer.After(LOGIN_WAIT, function()
		if not (back.who and back.who == Me() and SwitchedOn()) or me.home or ns.Setting("loginZoom") then return end
		if type(back.to) ~= "number" or type(back.at) ~= "number" or not Zoom() then return end
		-- (A scene playing at the time went back to the distance indoors already: CameraScripts.lua's own put-back.)
		if math.abs(Zoom() - back.at) > 1.5 and math.abs(Zoom() - Target()) > 1.5 then return end
		me.since = GetTime()
		if back.inside then
			-- (Taken as still inside; the next looks say if not, and zoom back out.)
			me.home, me.target, me.inside, me.goal = back.to, Target(), true, math.min(Target(), back.to)
		else
			me.goal = back.to
		end
		ns.WakeFeatureLoop(look)
	end)
end)

-- What it does as a script, for its picture on Auto Cams and its eye (played by hand there; nothing starts it).
function ns.IndoorCamScript()
	local db = ns.db or ns.GetDB()
	local secs = math.max(0.5, tonumber(db.indoorCamTime) or 2)
	local script = ns.CleanCameraScript({ name = ns.CAMERA_NAMES.indoor, steps = {
		{ k = "zoom", to = tonumber(db.indoorCamDistance) or 4, secs = secs }, { k = "wait", secs = 3 } },
		ending = { { k = "putback", secs = secs, zoom = "yes" } } }, WHO)
	script.builtin = true
	return script
end
-- Where a zoom of ours is going, or waiting to go (nil: none): the distance another camera starting now takes as yours
-- (CameraScripts.lua's TakeStart, ns.PlayerZoom), not the one it's passing through.
function ns.IndoorCamHeading()
	return me.goal or glide.on and glide.to or nil
end
-- Whether it has you zoomed in now.
function ns.IndoorCamIn() return me.home ~= nil end
-- (For the checks and the test.)
function ns.IndoorCamState() return me, glide end
end) -- (ns.Module "cameras")
