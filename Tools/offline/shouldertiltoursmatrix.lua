-- Vertical offset's tilt through a Shoulder Cam pause, every state (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-shoulder-tilt-our-camera.md):
--   python -I Tools/offline/run.py Tools/offline/shouldertiltoursmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/shouldertiltoursmatrix.lua --base <ref>
-- The pause's reason (PauseReason: a flight path, you dead, casting a mount,
-- a Show in pause, an event's camera, a playing camera, none), the camera
-- playing (ns.activeCam) and the event's camera (ns.ActiveEvent). Each cell:
-- what ApplyShoulderCam asks (paused and drive.tilt.OurCamera(paused)): "cut"
-- = the tilt off at once (one of Cinematic's cameras paused it), "eases" =
-- out with the offset, "none" = not paused.
-- The rule (the user, 2026-12-10, "Flight eases, death cuts"): a camera of
-- ours that's playing cuts it; a flight path always eases (839a635d's subject:
-- "a flight path ... still ease it out"), even with our flight camera on it;
-- you dead with our death camera playing (ns.activeCam "death", the reason
-- "dead") cuts, as the other cameras.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local OurCamera = ns.ShoulderTilt.OurCamera
local ActiveEvent = ns.ActiveEvent

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "shoulder-tilt-ours",
	fixed = { client = client },
	dims = {
		{ "reason", { "flight", "dead", "mounting", "showin", "cozy", "quest", "none" } },
		{ "playing", { "none", "flight", "death", "quest", "idle", "cozy" } },
		{ "event", { "none", "flight", "cozy" } },
	},
	cell = function(c)
		local reason = c.reason == "showin" and "show in" or c.reason ~= "none" and c.reason or nil
		ns.activeCam = c.playing ~= "none" and c.playing or nil
		local camera = c.event ~= "none" and c.event or nil
		ns.ActiveEvent = function() if camera then return "Event", camera end end
		local ok, ours = pcall(function() return reason and OurCamera(reason) end)
		ns.activeCam, ns.ActiveEvent = nil, ActiveEvent
		if not ok then return "error: " .. tostring(ours) end
		return not reason and "none" or ours and "cut" or "eases"
	end,
	pins = {
		-- (Not one of ours playing it: eases out with the offset.)
		{ "", "eases" },
		{ "reason=none", "none" },
		-- (Our camera playing, or the event's, by the name the pause gave.)
		{ "reason=quest playing=quest", "cut" },
		{ "reason=cozy playing=cozy", "cut" },
		{ "reason=cozy event=cozy", "cut" },
		-- (Our death camera: the pause says "dead", the camera "death".)
		{ "reason=dead playing=death", "cut" },
		-- (A flight path eases, our flight camera on it or not: the pins above
		-- give it "eases" already; nothing names reason=flight as cut.)
	},
})
