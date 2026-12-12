-- Range Vision's page saying why a look can't show, and its key (audit
-- 2026-12-12), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/rangenotes.lua [forever|retail]
-- Camera leans with Shoulder Cam's own turn on, the target frame replaced by
-- another addon: a line under the rows and the row's tip; neither otherwise.
-- The key turns Range Vision on and off, and has a row on Keybinds.
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, Check = env.ns, env.Check
ns.MakeLazyPages("rangenotes", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
local rows, note = ns.rangePlaceRows, ns.rangePlaceNote
local parent = UIParent
TargetFrame = CreateFrame("Frame", "TargetFrame", UIParent) -- luacheck: ignore 111 112
TargetFrame.GetParent = function() return parent end -- luacheck: ignore 112 113
local shoulder = false
ns.ShoulderTurnsToTarget = function() return shoulder end

local function Says(camera, frame, turning, replaced, left)
	ns.db.rangeLookCamera, ns.db.rangeLookFrame, shoulder = camera, frame, turning
	parent = UIParent
	if replaced then
		parent = CreateFrame("Frame")
		parent:Hide()
	end
	ns.IsLeftAlone = function(name) return left == name end
	for _, part in ipairs({ rows.Camera.look, rows.Frame.look, note }) do part:Refresh() end
	local words = note.words:GetText() or ""
	local said = (words:find("Camera leans", 1, true) and "camera " or "") .. (words:find("Target frame", 1, true) and "frame" or "")
	local tips = ((rows.Camera.look.liveTip or ""):find("Shoulder Cam", 1, true) and "camera " or "")
		.. ((rows.Frame.look.liveTip or ""):find("another addon", 1, true) and "frame" or "")
	return said, tips
end
for _, case in ipairs({
	{ "leans, Shoulder Cam not turning", "lean", "none", false, false, nil, "" },
	{ "leans, Shoulder Cam turning", "lean", "none", true, false, nil, "camera " },
	{ "breathes, Shoulder Cam turning", "breathe", "none", true, false, nil, "" },
	{ "a portrait look, the game's frame there", "none", "fade", false, false, nil, "" },
	{ "a portrait look, the frame put away", "none", "fade", false, true, nil, "frame" },
	{ "a portrait look, the frame another addon's", "none", "fade", false, false, "TargetFrame", "frame" },
	{ "no portrait look, the frame put away", "none", "none", false, true, nil, "" },
	{ "both", "lean", "fade", true, true, nil, "camera frame" },
}) do
	local said, tips = Says(case[2], case[3], case[4], case[5], case[6])
	Check(said == case[7] and tips == case[7], ("%s: says '%s', its tip '%s'"):format(case[1], said, tips))
end

local function Seen(file, words)
	local f = assert(io.open(file, "rb"))
	local text = f:read("*a")
	f:close()
	return text:find(words, 1, true)
end
ns.db.handleRangeHint = true
Cinematic_ToggleVision("range")
Check(ns.db.handleRangeHint == false, "its key: off")
Cinematic_ToggleVision("range")
Check(ns.db.handleRangeHint == true, "and on again")
Check(rawget(_G, "BINDING_NAME_CINEMATIC_VISION_RANGE") == "Toggle Range Vision", "its name in the game's Key Bindings")
local from, key, to = Seen("Bindings.xml", "<!--@do-not-package@-->"), Seen("Bindings.xml", '"CINEMATIC_VISION_RANGE" category'),
	Seen("Bindings.xml", "<!--@end-do-not-package@-->")
Check(from and key and to and from < key and key < to, "Bindings.xml: its key left out of the package while it's the dev copy's")
env.Done("rangenotes")
