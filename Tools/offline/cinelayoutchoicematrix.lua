-- The welcome window's Cinematic layout frames on the Profiles tab's
-- Customize (Profiles/ProfileChoices.lua: cinelayout and cinelayoutprd,
-- hidden choices; ns.SlotChoices), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-09-cinelayout-customize.md):
--   python -I Tools/offline/run.py Tools/offline/cinelayoutchoicematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cinelayoutchoicematrix.lua forever --base <ref>
-- UI Auto Fade's frames as each choice writes them (the layout's two, Cinema's
-- Almost always, Between fights). Each cell: which of the layout's two the
-- card lists ("none": it reads Custom with either on).
-- The rule (the checkup 2026-12-09, as the Shoulder Cam profile's own,
-- showWhenOn): a hidden choice is listed while your settings have it, so the
-- card names it; never offered otherwise.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "cinelayout-choice",
	fixed = { client = client },
	dims = { { "frames", { "cinelayout", "cinelayoutprd", "pure", "standard" } } },
	cell = function(c)
		ns.ApplyPart("frames", c.frames)
		if not ns.SlotPartMatches("frames", c.frames) then return "not written: " .. c.frames end
		local listed = {}
		for _, choice in ipairs(ns.SlotChoices("frames") or {}) do
			if choice.part == "cinelayout" or choice.part == "cinelayoutprd" then listed[#listed + 1] = choice.part end
		end
		return #listed > 0 and table.concat(listed, ",") or "none"
	end,
	pins = {
		{ "frames=cinelayout", "cinelayout" },
		{ "frames=cinelayoutprd", "cinelayoutprd" },
		{ "frames=pure", "none" },
		{ "frames=standard", "none" },
	},
})
-- luacheck: pop
