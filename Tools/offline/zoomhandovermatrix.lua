-- Our cameras' steered zooms when the smooth zoom (Vertical offset's tilt
-- on: ns.SmoothZoomOn) flips mid-zoom, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-shoulder-zoom-handover.md):
--   python -I Tools/offline/run.py Tools/offline/zoomhandovermatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/zoomhandovermatrix.lua --base <ref>
-- On the camera sim's stand-in (Tools/camera-sim/world.lua): a camera
-- script's zoom step (CameraScripts.lua) or the quest cam's zoom
-- (QuestCam.lua, ns.QuestCamZoomTo), out or in, with the smooth zoom on the
-- whole way, off the whole way, turned on 40% in (the old path asked 0.25 s
-- ahead of the path: what it asked can be past where the path is then) or
-- turned off 40% in. Each cell: whether any zoom asked while the path runs
-- went against the zoom's way ("reverse": a dip back the player sees) or
-- not ("one-way"), and whether the camera ends at the goal ("lands") or not.
-- The rule: a zoom never asks the other way while its path runs; it lands.
-- luacheck: ignore 111 112 113 121 122

local client = arg and arg[1] or "forever"
local Matrix = dofile("Tools/offline/matrix.lua")

local FROM, SECS, FLIP = 10, 2, 0.4

local function Cell(c)
	local W = dofile("Tools/camera-sim/world.lua")(client)
	local ns, cam = W.ns, W.cam
	ns.db.cameraModes = true
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	cam.zoom, cam.goal = FROM, FROM
	local goal = c.dir == "out" and FROM + 8 or FROM - 6
	local smooth = c.smooth == "on" or c.smooth == "flipback"
	ns.SmoothZoomOn = function() return smooth end
	local asks = {}
	local call = ns.CameraCall
	ns.CameraCall = function(who, name, amount, ...)
		if name == "CameraZoomIn" or name == "CameraZoomOut" then
			asks[#asks + 1] = { at = W.now, sign = name == "CameraZoomOut" and 1 or -1 }
		end
		return call(who, name, amount, ...)
	end
	if c.cam == "script" then
		local ok, why = ns.PlayCameraScript({ name = "matrix", steps = { { k = "zoom", to = goal, secs = SECS } } })
		if not ok then return "error: not played (" .. tostring(why) .. ")" end
	else
		ns.QuestCamZoomTo(goal, SECS, "matrix")
		-- (Its ZoomTo wakes the loop before the zoom's set: still idle then.
		-- In game the Chat Cam's own state wakes it; here, by hand.)
		ns.QuestCamWake()
	end
	-- (The path starts with its first ask: the script's watcher may take a frame.)
	for _ = 1, 50 do
		if #asks > 0 then break end
		W.Tick()
	end
	if #asks == 0 then return "no zoom" end
	local startAt = asks[1].at
	W.Run(SECS * FLIP)
	if c.smooth == "flip" then smooth = true elseif c.smooth == "flipback" then smooth = false end
	W.Run(SECS * (1 - FLIP) + 6)
	ns.CameraCall = call
	local way = c.dir == "out" and 1 or -1
	local reverse = false
	for _, a in ipairs(asks) do
		if a.at < startAt + SECS - 0.05 and a.sign ~= way then reverse = true end
	end
	return (reverse and "reverse" or "one-way") .. " " .. (math.abs(cam.zoom - goal) < 0.25 and "lands" or
		("short %.2f"):format(cam.zoom - goal))
end

Matrix.Run({
	name = "zoom-handover",
	fixed = { client = client },
	dims = {
		{ "cam", { "script", "quest" } },
		{ "dir", { "out", "in" } },
		{ "smooth", { "on", "off", "flip", "flipback" } },
	},
	cell = Cell,
	pins = {
		-- (Never the other way while the path runs, whatever the smooth zoom did; it lands.)
		{ "", "one-way lands" },
	},
})
