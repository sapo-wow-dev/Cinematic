-- The rows of Camera's page (the Special Cams' tiles before 2026-12-26), a click each button (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-camera-special-tile-right-click.md):
--   python -I Tools/offline/run.py Tools/offline/specialtileclickmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/specialtileclickmatrix.lua --base <ref>
-- Each cell: the page a click opens ("none"), or "no tile" (Skyriding Cam on
-- WoW Forever). The rule (audit 2026-12-10): a left click opens its page; a
-- right click opens nothing.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
-- (The buttons a frame takes, as the game: the left one unless it asks for more.)
local takes, RealCreate = {}, CreateFrame
CreateFrame = function(...) -- luacheck: ignore 121
	local frame = RealCreate(...)
	frame.RegisterForClicks = function(self, ...) takes[self] = table.concat({ ... }, " ") end
	return frame
end
if ns.MakeLazyPages then ns.MakeLazyPages("specialtileclick test") end
ns.OpenOptions("Cameras")
local list = ns.hubCardsMade.Camera

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "special-tile-click",
	fixed = { client = client },
	dims = {
		{ "tile", { "Shoulder Cam", "Skyriding Cam" } },
		{ "button", { "LeftButton", "RightButton" } },
	},
	cell = function(c)
		local tile
		for _, each in ipairs(list and list.cards or {}) do
			if each:IsShown() and each.entry.open == c.tile then tile = each end
		end
		if not tile then return "no tile" end
		if c.button ~= "LeftButton" and not (takes[tile] or ""):find(c.button, 1, true) then return "none" end
		local opened, was = "none", ns.OpenOptions
		ns.OpenOptions = function(page) opened = page end
		local ok, err = pcall(tile:GetScript("OnClick"), tile, c.button)
		ns.OpenOptions = was
		if not ok then return "error: " .. tostring(err) end
		return opened
	end,
	pins = {
		{ "", "none" },
		{ "tile=Shoulder Cam button=LeftButton", "Shoulder Cam" },
		{ "tile=Skyriding Cam button=LeftButton", client == "retail" and "Skyriding Cam" or "no tile" },
		{ "tile=Skyriding Cam button=RightButton", client == "retail" and "none" or "no tile" },
	},
})
