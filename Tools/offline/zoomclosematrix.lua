-- A zoom in of ours that runs in past where it was headed (B249: a craft
-- ended inside the character), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-27-zoom-too-close.md):
--   python -I Tools/offline/run.py Tools/offline/zoomclosematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/zoomclosematrix.lua --base <ref>
-- On the camera sim's stand-in (Tools/camera-sim/world.lua). cam: a camera
-- script shaped as Craft Vision's, a quick one, the quest cam's zoom (the Chat
-- Cam borrows it). way: in to 4.2 yards, in to first person, out to 14.
-- what: nothing; the camera put 0.3 yards past the goal, or 3 (mid: with the
-- path running, end: as it settles, after: 0.8 s after it stopped, glide: as
-- it settles, gliding there at the speed set; twice: mid, then again 0.6 s on); you scrolling 2 yards in, mid
-- path, after, or as it settles (scrollpast); a saved view of yours, 2 yards out, after. Each cell: where the camera is 8 s on: "goal" (within 0.1),
-- "near" (within RAN_IN, 0.5), "past" the goal, "yours" (where your scroll
-- left it, within 0.6), or the distance.
-- luacheck: ignore 111 112 113 121 122

local client = arg and arg[1] or "forever"
local Matrix = dofile("Tools/offline/matrix.lua")

local SECS = 1.5
local AT = { mid = 0.9, small = 1.7, ["end"] = 1.7, glide = 1.7, twice = 0.9, after = 2.8, scrollmid = 0.9, scrollafter = 2.8, scrollpast = 1.7, viewafter = 2.8 }

local function Cell(c)
	local W = dofile("Tools/camera-sim/world.lua")(client)
	local ns, cam = W.ns, W.cam
	ns.db.cameraModes = true
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	local from = c.way == "out" and 8 or 15
	local goal = c.way == "out" and 14 or c.way == "first" and 0 or 4.2
	cam.zoom, cam.goal = from, from
	if c.cam == "quest" then
		ns.QuestCamZoomTo(goal, SECS, "matrix")
		ns.QuestCamWake()
	else
		local ok, why = ns.PlayCameraScript({ id = "closetest", name = "matrix", quick = c.cam == "quick" or nil,
			steps = { { k = "together", steps = { { k = "rotate", deg = 90, secs = 1.4, way = "left" }, { k = "zoom", to = goal, secs = SECS } } },
				{ k = "wait", what = "time", secs = 60 } }, rules = { zoom = "ignore" } }, c.cam == "quick" or nil)
		if not ok then return "error: not played (" .. tostring(why) .. ")" end
	end
	local past = c.way == "out" and 1 or -1
	local yours
	if AT[c.what] then
		W.Run(AT[c.what])
		if c.what:find("^scroll") then
			local before = cam.zoom
			if c.what == "scrollpast" then W.SNAP_ASK = 5 end -- (there in one frame, as in the game: runs qf433, qcb4b)
			W.Scroll(-2)
			yours = math.max(1, before - 2)
		elseif c.what == "viewafter" then
			SetView(2) -- (your key: the hook sees it; the stand-in's own does nothing)
			cam.zoom, cam.goal = 2, 2
			yours = 2
		elseif c.what == "glide" then
			cam.goal = goal + past * 3
		else
			cam.zoom = goal + past * (c.what == "small" and 0.3 or 3)
			cam.goal = cam.zoom
			if c.what == "twice" then
				W.Run(0.6)
				cam.zoom = goal + past * 3
				cam.goal = cam.zoom
			end
		end
	end
	W.Run(8)
	if yours then return math.abs(cam.zoom - yours) < 0.6 and "yours" or ("%.1f, yours %.1f"):format(cam.zoom, yours) end
	local off = (cam.zoom - goal) * past
	if c.way == "first" then return cam.zoom <= 1.01 and "all the way in" or ("%.1f"):format(cam.zoom) end
	return math.abs(off) < 0.1 and "goal" or math.abs(off) <= 0.5 and "near" or off > 0 and "past" or ("%.1f"):format(cam.zoom)
end

Matrix.Run({
	name = "zoom-too-close",
	fixed = { client = client },
	dims = {
		{ "cam", { "craft", "quick", "quest" } },
		{ "way", { "in", "first", "out" } },
		{ "what", { "none", "small", "mid", "end", "after", "glide", "twice", "scrollmid", "scrollafter", "scrollpast", "viewafter" } },
	},
	cell = Cell,
	pins = {
		-- (In: never left past where it was headed.)
		{ "", "goal" },
		-- (Out past where it was headed: as it always was, the card leaves it alone. A script asks up to a yard of a miss again.)
		{ "way=out what=after", "past" }, { "way=out what=glide", "past" },
		{ "cam=quest way=out what=mid", "past" }, { "cam=quest way=out what=end", "past" }, { "cam=quest way=out what=twice", "past" },
		{ "cam=quest what=small", "near" },
		{ "way=first", "all the way in" },
		{ "what=scrollmid", "yours" },
		{ "what=scrollafter", "yours" },
		{ "what=scrollpast", "yours" },
		{ "what=viewafter", "yours" },
	},
})
