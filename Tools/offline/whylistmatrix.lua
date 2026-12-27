-- What /cine why answers for every row, in every state (Tools/why-one-page-plan.md): each row's status, its reasons with their
-- links, and the lines the full report has for it, made before the window was redrawn as one list and compared after:
--   python -I Tools/offline/run.py Tools/offline/whylistmatrix.lua forever|retail < /dev/null
-- Cells only (no pins): python -I Tools/audit.py compares two versions; a change of the window's look may change none.
local client = arg and arg[1] or "forever"
local Matrix = dofile("Tools/offline/matrix.lua")
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
local state = "city"
local fighting = false
InCombatLockdown = function() return fighting end
GetTime = function() return 1000 end
-- luacheck: pop
local db = ns.db
db.handleFrames, db.handleAddonFrames = true, true
ns.EditModeActive = function() return false end
ns.HasTarget = function() return state == "target" or state == "fight" end
ns.IsEnemyUnit = function() return true end
ns.GetPlaceType = function() return state == "city" and "city" or "world" end

-- A stand-in frame for each row, its ticks a mix that differs from row to row.
local entries = {}
for i, item in ipairs(ns.COMBAT_SHOW) do
	local frame = CreateFrame("Frame", nil, UIParent)
	frame.SetAlpha, frame.GetAlpha = function() end, function() return 1 end
	local entry = { frame = frame, name = item.frames and item.frames[1] or "WhyList_" .. item.key,
		group = item.groups and item.groups[1] or item.key }
	entries[#entries + 1] = entry
	table.insert(ns.managed, entry)
	for n, list in ipairs({ "combatShow", "enemyShow", "friendlyShow", "cityShow", "worldShow", "groupShow" }) do
		if type(db[list]) == "table" then db[list][item.key] = (i + n) % 3 == 0 end
	end
end

local TABS = { "interface", "cameras", "cards", "visions", "atmosphere", "addons" }
local made
local function Gathered()
	fighting = state == "fight"
	ns.lastCinematic = state ~= "off"
	for i, entry in ipairs(entries) do
		ns.WhyNote(entry, i % 2, ns.why.RowKey(entry), state ~= "off", {}, {}, nil, i % 2 == 1, nil, nil, nil, false, nil, false, nil, {},
			nil, nil, nil, {}, nil, {})
	end
	local out = {}
	for _, tab in ipairs(TABS) do
		local rows = {}
		for _, item in ipairs((ns.WhyGather(tab))) do
			local reasons = {}
			for _, r in ipairs(item.reasons) do
				reasons[#reasons + 1] = ("%s:%s{%s@%s}"):format(r.state, r.text, tostring(r.page), tostring(r.setting))
			end
			local key = (item.key:gsub("%s", "_"))
			rows[#rows + 1] = key
			rows[key] = "[" .. tostring(item.status) .. "] " .. table.concat(reasons, " ; ")
		end
		out[tab] = rows
	end
	fighting = false
	return out
end
local cells = 0
for _, each in ipairs({ "city", "target", "fight", "off" }) do
	state = each
	local all = Gathered()
	for _, tab in ipairs(TABS) do
		made = all[tab]
		local list = {}
		for i = 1, #made do list[i] = made[i] end
		table.sort(list)
		if #list > 0 then
			Matrix.Run({ name = "whylist-" .. tab, fixed = { client = client, state = each }, dims = { { "row", list } },
				cell = function(c) return made[c.row] end })
			cells = cells + #list
		end
	end
end
-- (No pins, so nothing to fail but a row that couldn't be made: the release checks look for this end.)
if cells == 0 then print("FAIL no row made a cell") os.exit(1) end
print(cells .. " cells made, all passed")
