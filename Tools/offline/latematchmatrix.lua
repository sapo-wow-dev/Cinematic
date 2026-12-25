-- DBM's timer bars found by the scan (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-24-dbm-bars-late.md):
--   python -I Tools/offline/run.py Tools/offline/latematchmatrix.lua [forever|retail] < /dev/null
-- B145: DBM's unnamed anchor is on UIParent from login and is known only by its first bar (DBT_Bar_1), made at the
-- first timer. The bar is the anchor's child, so UIParent's count doesn't move, and the scan's walk (skipped while
-- nothing moved, 2026-12-23-rescan-gate.md) could wait a minute.
-- Each cell: rounds after the first bar; the outcome is whether we hold the anchor, and whether the walks rest again
-- once it is found (or its row is off).
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	hooksecurefunc = function() end
end)
-- luacheck: pop
ns.db.handleFrames, ns.db.handleAddonFrames = true, true
ns.MarkChatHolders = function() end
local dbm
for _, known in ipairs(ns.ADDON_FRAMES) do
	known.loaded = known.key == "dbmBars"
	if known.loaded then dbm = known end
end
local walks, original = 0, UIParent.GetChildren
UIParent.GetChildren = function(self, ...) walks = walks + 1 return original(self, ...) end -- luacheck: ignore 122
local function Round()
	local guard = 0
	repeat guard = guard + 1 until ns.BuildManagedListStep() or guard > 200
end
local bars = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "late-match",
	fixed = { client = client },
	dims = { { "row", { "on", "off" } }, { "rounds", { "1", "12" } } },
	cell = function(c)
		if not dbm then return "no row" end
		dbm.found = nil
		ns.scanGate = { top = {}, addon = {}, minimap = {} }
		ns.db.addonFrames = ns.db.addonFrames or {}
		ns.db.addonFrames.dbmBars = c.row == "on"
		local anchor = CreateFrame("Frame", nil, UIParent)
		for _ = 1, 3 do Round() end
		bars = bars + 1
		CreateFrame("Frame", "DBT_Bar_" .. bars, anchor)
		for _ = 1, tonumber(c.rounds) do Round() end
		local held = false
		for _, entry in ipairs(ns.managed) do if entry.frame == anchor then held = true end end
		for _ = 1, 2 do Round() end
		walks = 0
		Round()
		return ("held=%s resting=%s"):format(held and "yes" or "no", walks == 0 and "yes" or "no")
	end,
	pins = {
		{ "row=on", "held=yes resting=yes" },
		{ "row=off", "held=no resting=yes" },
	},
})
