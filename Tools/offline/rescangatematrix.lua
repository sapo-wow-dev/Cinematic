-- The stepped rescan's walks (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-23-rescan-gate.md):
--   python -I Tools/offline/run.py Tools/offline/rescangatematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rescangatematrix.lua --base <ref>
-- Every few seconds the scan (ns.BuildManagedListStep) looked over every child of UIParent
-- twice, and the minimap's children, for frames made after login (ownsync run qe33b,
-- 2026-12-23: 58% of the scan's time). Now a walk is made only when what it reads moved:
-- the count of children, the frames we hold, the rows that decide what it adds; and every
-- twelfth round (a minute) whatever.
-- Each cell: a frame of a kind (a named addon frame, an unnamed one an addon's match picks,
-- the damage meter by name, an addon's button on the minimap), what happened to it since the
-- last rounds (nothing: found long ago; made after them; made while its row was off, the row
-- switched on after; an unnamed frame that only later became what the match picks) and how many
-- rounds ran after (1, or 12 for the minute's full look). The outcome: whether we hold the
-- frame, and whether a round walked the children at all (the first round after the change).
local client = arg and arg[1] or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	hooksecurefunc = function() end
end)
-- luacheck: pop
ns.db.handleFrames = true
ns.db.handleAddonFrames = true
ns.MarkChatHolders = function() end

local Matrix = dofile("Tools/offline/matrix.lua")
local count = 0

-- (An addon with a name pattern and a match: the rows its walk serves.)
table.insert(ns.ADDON_FRAMES, {
	key = "rescanmatrix", loaded = true, names = {}, patterns = { "^RescanPat" },
	match = function(frame) return rawget(frame, "_rescanMatch") == true end,
})
ns.addonRowNames = nil

-- (The minimap and its cluster, each a frame the walks can ask the children of.)
local mapFrame = rawget(_G, "Minimap")
if type(mapFrame) ~= "table" or not mapFrame.GetNumChildren then
	mapFrame = CreateFrame("Frame", "Minimap", UIParent)
	rawset(_G, "Minimap", mapFrame)
end
local walks = 0
for _, host in ipairs({ UIParent, mapFrame }) do
	local original = host.GetChildren
	host.GetChildren = function(self, ...)
		walks = walks + 1
		return original(self, ...)
	end
end

local function Round()
	local guard = 0
	repeat
		guard = guard + 1
	until ns.BuildManagedListStep() or guard > 200
end

local function Held(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return true end
	end
	return false
end

Matrix.Run({
	name = "rescan-gate",
	fixed = { client = client },
	dims = {
		{ "kind", { "pattern", "match", "auto", "mapbtn" } },
		{ "change", { "none", "created", "rowon", "filled" } },
		{ "rounds", { "1", "12" } },
	},
	cell = function(c)
		count = count + 1
		if (c.change == "rowon" and (c.kind == "auto" or c.kind == "mapbtn"))
			or (c.change == "filled" and c.kind ~= "match") then
			return "n/a"
		end
		ns.scanGate = { top = {}, addon = {}, minimap = {} }
		ns.db.addonFrames = ns.db.addonFrames or {}
		ns.db.addonFrames.rescanmatrix = c.change ~= "rowon"
		local parent = c.kind == "mapbtn" and mapFrame or UIParent
		local function Make()
			local names = {
				pattern = "RescanPat" .. count, match = nil, auto = "DamageMeterRescan" .. count,
				mapbtn = "LibDBIcon10_Rescan" .. count,
			}
			local frame = CreateFrame(c.kind == "mapbtn" and "Button" or "Frame", names[c.kind], parent)
			if c.kind == "match" then rawset(frame, "_rescanMatch", c.change ~= "filled") end
			return frame
		end
		local frame
		if c.change == "none" or c.change == "rowon" or c.change == "filled" then frame = Make() end
		-- (The baseline: the rounds before the change; the first adds what it finds, the next two settle.)
		for _ = 1, 3 do Round() end
		if c.change == "created" then frame = Make() end
		if c.change == "rowon" then ns.db.addonFrames.rescanmatrix = true end
		if c.change == "filled" then rawset(frame, "_rescanMatch", true) end
		walks = 0
		Round()
		local walked = walks > 0
		for _ = 2, tonumber(c.rounds) do Round() end
		return ("found=%s walked=%s"):format(Held(frame) and "yes" or "no", walked and "yes" or "no")
	end,
	pins = {
		-- (Every frame is held once its rounds have run; the old way walked every round.)
		{ "", "found=yes walked=yes" },
		{ "change=rowon", "found=yes walked=yes" },
		{ "change=filled rounds=1", "found=yes walked=yes" },
		{ "kind=pattern change=filled", "n/a" },
		{ "kind=auto change=filled", "n/a" },
		{ "kind=mapbtn change=filled", "n/a" },
		{ "kind=auto change=rowon", "n/a" },
		{ "kind=mapbtn change=rowon", "n/a" },
		-- (Nothing moved since the rounds before: nothing to find, so no walk.)
		{ "change=none", "found=yes walked=no" },
		-- (An unnamed frame that only later became what an addon's match picks, its children the
		-- same in number: found by the minute's full look, not by the next round.)
		{ "kind=match change=filled rounds=1", "found=no walked=no" },
		{ "kind=match change=filled rounds=12", "found=yes walked=no" },
	},
})
