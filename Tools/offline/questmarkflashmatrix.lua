-- How much of its plate a quest mark takes up (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-26-quest-mark-flash.md):
--   python -I Tools/offline/run.py Tools/offline/questmarkflashmatrix.lua [forever|retail] < /dev/null
-- The game keeps plates apart by what is on them, see-through or not, and a
-- texture never given a size is drawn at its file's: 512 across for the flash.
--   look: the four drawn ones; icon: what to do on it; state: new (just
--     made), more (an objective went up: it flashes), after (the flash over),
--     gray (one there's nothing to do with).
-- Outcome: every part showing, by size: "sized", or the ones with no size; and whether the flash shows.
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client)
wow.Methods.SetSize = function(self, wide) rawset(self, "_wide", wide) end
local holder = wow.CreateFrame("Frame")

local function Unsized(frame, found)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsShown() and not rawget(region, "_wide") then found[#found + 1] = "a part" end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsShown() and child:GetObjectType() == "Frame" then Unsized(child, found) end
	end
	return found
end

dofile("Tools/offline/matrix.lua").Run({
	name = "quest-mark-flash",
	fixed = { client = client },
	dims = { { "look", { "medal", "bang", "beacon", "icon" } }, { "icon", { "kill", "loot", "talk" } },
		{ "state", { "new", "more", "after", "gray" } } },
	cell = function(c)
		local texture = holder:CreateTexture(nil, "OVERLAY")
		ns.DrawQuestMark(texture, c.look, 28, c.icon, 0.2, c.state == "gray")
		local art = ns.QuestMarkArt(texture)
		if c.state == "more" or c.state == "after" then ns.DrawQuestMark(texture, c.look, 28, c.icon, 0.4, false) end
		if c.state == "after" then
			local over = (rawget(art.lit, "_scripts") or {}).OnFinished
			if over then over(art.lit) end
		end
		local none = Unsized(art, {})
		return (#none == 0 and "sized" or #none .. " at its file's size") .. (art.flash:IsShown() and ", flash up" or "")
	end,
	pins = {
		{ "", "sized" },
		{ "look=medal state=more", "sized, flash up" }, -- (only the medal fills, so only it flashes)
	},
})
