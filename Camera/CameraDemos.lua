-- The Camera list's demos that had none (its rows' eyes, UI/OverviewPage.lua; 2026-12-26): Skyriding Cam, Quick Cams and
-- Controls. What plays them and the card: UI/DemoEye.lua (ns.DemoAdd).
-- The first two are the real camera round your character, as a camera script (CameraScripts.lua) with your settings: the
-- moments of a flight that show from the ground (SkyrideCam.lua), and three quick cams (QuickCams.lua). Your own mouse or
-- scroll takes the camera and ends the demo; Stop sends it back to where it was. They play with their pages off too, and
-- change no setting.
-- Controls needs someone to talk to, an enemy, a turn key and the wheel: a card in the middle of the screen instead, the
-- pictures of its page's tabs (ControlsPage.lua) one after another.
--
-- Cost: nothing till an eye is clicked. The card is made at its first play and kept. While one plays: one update a frame, a
-- look at which step the script is on, or the picture's ~10 SetPoint calls; the script's own cost is any camera's.
local _, ns = ...

ns.Module("cameras", function() -- (only with Cameras loaded, Modules.lua)
if not (ns.ShowMeAdd and ns.DemoAdd) then return end
local L = ns.L

local function Stopped()
	if ns.IsSuspended() then return L["Cinematic is stopped for this session: /cine resume starts it again."] end
end
local function GoBack(script) -- (still ours: on to its way back)
	if script and ns.PlayingCameraScript() == script then ns.EndCameraScript() end
end

-- Skyriding Cam: a flight's moments, from the ground --------------------------------------------------------------------
if ns.SkyrideDemoMoments then
	-- (window: the Settings window is open, invisible, all the while.)
	local RULES = { camera = "stop", fight = "stop", walk = "ignore", zoom = "stop", ends = "stop", window = "ignore", closed = "ignore" }
	local GAP = 0.5 -- seconds between two moves, about
	local moments, landing
	local function Look() moments, landing = ns.SkyrideDemoMoments() end
	ns.DemoSteps.camSkyride = function()
		if not moments then Look() end
		local list = {}
		for i, moment in ipairs(moments) do list[i] = moment end
		list[#list + 1] = { name = L["Landing"] }
		return list
	end
	ns.DemoAdd("camSkyride", { profile = true,
		blocked = function()
			if ns.SkyridingNow and ns.SkyridingNow() then return L["You're skyriding now: land to see it."] end
			return Stopped()
		end,
		seconds = function()
			if not (ns.DemoPlaying() and ns.DemoPlaying().key == "camSkyride") then Look() end
			local sum = landing + 3 -- (its own end comes first)
			for _, moment in ipairs(moments) do sum = sum + moment.secs + GAP end
			return sum
		end,
		begin = function()
			local steps = {}
			for i, moment in ipairs(moments) do steps[i] = moment.step end
			local ok, why = ns.PlayCameraScript({ id = "demo_skyride", name = L["Skyriding Cam"], steps = steps,
				ending = { { k = "putback", secs = landing, zoom = "yes" } }, rules = RULES, quick = true }, true)
			if not ok then error(why, 0) end
			local script, at = ns.PlayingCameraScript(), 1
			return { draw = function()
				if ns.PlayingCameraScript() ~= script then return true end
				-- (The step under way: "2.1" is in the second moment, "e.1" the way back. Between two, none.)
				for path in pairs(ns.CameraScriptActivePaths()) do
					local index = path:find("^e") and #moments + 1 or tonumber(path:match("^%d+"))
					if index and index ~= at then
						at = index
						ns.DemoNoticeStep(at, "")
					end
				end
			end, stop = function() GoBack(script) end }
		end })
end

-- Quick Cams: three of them, as a key or the wheel plays them --------------------------------------------------------------
if ns.QuickCamDemo then
	local CAMS = { "back", "portrait", "out" }
	ns.DemoSteps.camQuick = function()
		local list = {}
		for i, id in ipairs(CAMS) do list[i] = { name = ns.QuickCamName(id) } end
		return list
	end
	local MOST = 60 -- seconds at the very most: it ends by itself, with its last cam
	ns.DemoAdd("camQuick", { profile = true,
		blocked = function()
			if ns.FlyByRunning() or ns.QuickCamPlaying() then return L["A quick cam is playing: wait till it's back."] end
			return Stopped()
		end,
		seconds = function() return MOST end,
		begin = function()
			local at, script, secs, startAt = 0, nil, nil, nil
			local function Next()
				at = at + 1
				if not CAMS[at] then return true end
				script, secs = ns.QuickCamDemo(CAMS[at])
				if not script then return true, secs end
				startAt = GetTime()
			end
			local over, why = Next()
			if over then error(why, 0) end
			return { draw = function()
				if ns.PlayingCameraScript() == script then return end
				-- (Over early, or your mouse on the camera: you have it now, no next one.)
				local input = ns.GetLastCameraInput and ns.GetLastCameraInput() or 0
				if input > startAt or GetTime() - startAt < secs * 0.7 or Next() then return true end
				ns.DemoNoticeStep(at, "")
			end, stop = function() GoBack(script) end }
		end })
end

-- Controls: its tabs' pictures as one short story -----------------------------------------------------------------------
if ns.ControlsScene and ns.PictureFrame then
	local card, view, pointer, foe, friend
	local REST, NEAR = 10, 4 / 14 -- yards the camera is at, and how near that has the place (view.Zoom's)
	local STAND = 128 -- (how tall you are there)
	local LOWER = 62 -- (Mouse Look: you stand lower, clear of the pointer)
	local function Ease(t, from, secs)
		local k = math.max(0, math.min(1, (t - from) / secs))
		return k * k * (3 - 2 * k)
	end
	local yards, said
	local STEPS = {
		-- To who you talk to, on to your enemy, and back.
		{ name = "Turning", sec = 5.2, at = function(t)
			local a, b = friend + 95, foe - 95
			view.Put(a * Ease(t, 0.3, 1.1) + (b - a) * Ease(t, 2.1, 1.3) - b * Ease(t, 4.1, 0.9), 0, NEAR)
			return t > 0.3 and t < 2.1 and L["Talking"] or t >= 2.1 and t < 4.1 and L["Targeted"] or ""
		end },
		-- You turn, the view holds, then comes round behind you: left, then right.
		{ name = "Follow Turns", sec = 5, at = function(t)
			local behind = Ease(t, 1.1, 1.2) - Ease(t, 3.5, 1.2)
			local turned = Ease(t, 0.3, 0.5) - Ease(t, 2.7, 0.5)
			view.you:SetFacing(math.pi + (turned - behind) * math.pi / 2)
			view.Put((friend + 95) * behind, 0, NEAR)
			return ""
		end },
		{ name = "Mouse Look", sec = 4.8, at = function(t)
			local pan = foe * Ease(t, 0.4, 0.9) + (friend - foe) * Ease(t, 2, 1.2) - friend * Ease(t, 4, 0.7)
			view.Put(pan, 0, NEAR)
			view.You(0, LOWER * (Ease(t, 0, 0.4) - Ease(t, 4.3, 0.4)), STAND)
			pointer.At(pan)
			return ""
		end },
		-- In close, far out, and back.
		{ name = "Wheel Zoom", sec = 5.2, at = function(t)
			local at = REST - 6 * Ease(t, 0.3, 1.2) + 18 * Ease(t, 2, 1.6) - 12 * Ease(t, 4.2, 0.9)
			view.Zoom(at)
			at = math.floor(at + 0.5)
			if at ~= yards then yards, said = at, L["%d yards"]:format(at) end
			return said
		end },
	}
	local TOTAL = 0
	for _, step in ipairs(STEPS) do TOTAL = TOTAL + step.sec end
	ns.DemoSteps.camControls = function()
		local list = {}
		for i, step in ipairs(STEPS) do list[i] = { name = L[step.name] } end
		return list, 90
	end
	ns.DemoAdd("camControls", { seconds = function() return TOTAL end,
		begin = function()
			card = card or ns.DemoCard({ height = ns.ControlsHeight, scene = "forest",
				made = function(picture) view, pointer, foe, friend = ns.ControlsScene(picture) end })
			ns.ShowDemoCard(card)
			local index, words
			local function Draw(t)
				local now, k = 1, t
				while STEPS[now] and k >= STEPS[now].sec do now, k = now + 1, k - STEPS[now].sec end
				if not STEPS[now] then return true end
				if now ~= index then -- (each starts, and ends, as you stand at rest)
					view.Alpha(1)
					view.You(0, 0, STAND)
					view.you:SetFacing(math.pi)
					pointer:SetShown(STEPS[now].name == "Mouse Look")
				end
				local says = STEPS[now].at(k)
				if now ~= index or says ~= words then
					index, words = now, says
					ns.DemoNoticeStep(index, words)
				end
			end
			Draw(0)
			return { card = card, view = view, draw = Draw }
		end })
end

end) -- (ns.Module "cameras")
