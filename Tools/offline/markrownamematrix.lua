-- A Smart Style row's name as the grid's buttons make a row (Options.lua's
-- AddRow, RetypeRow, CopyRow, through ns.markRowActions, dev copy), every
-- state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-smart-row-names-blank.md):
--   python -I Tools/offline/run.py Tools/offline/markrownamematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/markrownamematrix.lua forever --base <ref>
-- action: add (the row taken off, then Add row), retype (Mouseover's row
-- given another kind), copy (a row's Copy). lands: on one of the rows Smart
-- starts with, with a default name (Core's SMART_ROW_NAMES), or on any other.
-- from: the row it comes from (add: the one taken off) unnamed, or named
-- "Mine". Each cell: the row made and the name it shows ("blank": its
-- kind's name).
-- The rule (the user 2026-12-09, "Start blank"): a row made new starts with
-- no name of its own, a default row's id or not; a name it carries (a
-- retype keeps the row's, a copy says "(copy)") stays.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"

local function Cell(c)
	CinematicDB = nil
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	pcall(ns.OpenOptions, "Nameplate Style")
	local act = ns.markRowActions
	if not act then return "no row actions" end
	local db = ns.db
	db.markNames = db.markNames or {}
	local own = c.from == "named" and "Mine" or nil
	local made
	if c.action == "add" then
		made = c.lands == "smart" and "allPast40" or "mouseover"
		db.markNames[made] = own
		act.Remove(made)
		act.Add(made, true)
	elseif c.action == "retype" then
		db.markNames.mouseover = own
		local pick
		if c.lands == "smart" then
			act.Remove("allPast40")
			db.markNames.allPast40 = nil
			pick = { kind = "units", type = "all", who = "Any", distance = "Past40" }
		else
			pick = { kind = "tapped", who = "Any", distance = "Any" }
		end
		act.Retype("mouseover", pick)
		made = c.lands == "smart" and "allPast40" or act.Free("tapped") and nil
		-- (The row in Mouseover's place.)
		for id in tostring(db.markOrder):gmatch("[^,]+") do
			if id ~= "tapped" and id:find("^tapped") then made = id end
			if c.lands == "smart" and id == "allPast40" then made = id end
		end
	else
		local from
		if c.lands == "smart" then
			-- (Fade non elite's row off, another of its kind on: its copy takes "npc".)
			act.Remove("npc")
			db.markNames.npc = nil
			from = "npc2"
			act.Add(from, true)
		else
			from = "target"
		end
		db.markNames[from] = own
		local before = {}
		for id in tostring(db.markOrder):gmatch("[^,]+") do before[id] = true end
		act.Copy(from)
		for id in tostring(db.markOrder):gmatch("[^,]+") do
			if not before[id] then made = id end
		end
	end
	if not made then return "no row made: " .. tostring(db.markOrder) end
	return made .. ": " .. (ns.MarkRowOwnName(db, made) or "blank")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "mark-row-name",
	fixed = { client = client },
	dims = {
		{ "action", { "add", "retype", "copy" } },
		{ "lands", { "smart", "other" } },
		{ "from", { "unnamed", "named" } },
	},
	cell = Cell,
	pins = {
		{ "action=add lands=smart", "allPast40: blank" },
		{ "action=add lands=other", "mouseover: blank" },
		{ "action=retype lands=smart from=unnamed", "allPast40: blank" },
		{ "action=retype lands=smart from=named", "allPast40: Mine" },
		{ "action=retype lands=other from=unnamed", "tapped2: blank" },
		{ "action=retype lands=other from=named", "tapped2: Mine" },
		{ "action=copy lands=smart from=unnamed", "npc: blank" },
		{ "action=copy lands=smart from=named", "npc: Mine (copy)" },
		{ "action=copy lands=other from=unnamed", "target2: blank" },
		{ "action=copy lands=other from=named", "target2: Mine (copy)" },
	},
})
-- luacheck: pop
