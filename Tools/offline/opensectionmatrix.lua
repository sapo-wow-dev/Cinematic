-- An Interface page of several sections with one of them off: its first answer clicked turns the section on, and its other
-- frames keep showing as they did (S.OpenSection puts them on Always), the ones under More too. The audit kit's matrix,
-- 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/opensectionmatrix.lua [forever|retail] < /dev/null
-- Each cell, a section of a page: how many of its other frames don't show always after ("all always"), or "no lines".
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() InCombatLockdown = function() return false end end)
local S, db = ns.ShowRow, ns.db
ns.MakeLazyPages("opensectionmatrix")
local names, byName = {}, {}
for name, P in pairs(ns.showPages) do
	local page = P.page
	if page and page.sections and #page.sections > 1 and page.all then
		for _, section in ipairs(page.sections) do
			local id = (name .. "/" .. section):gsub("[%s=]", "_")
			names[#names + 1], byName[id] = id, { page = page, section = section }
		end
	end
end
table.sort(names)
local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end
local start = Copy(db)
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "open-section-" .. client,
	fixed = { client = client },
	dims = { { "section", names }, { "off", { "yes", "no" } } },
	cell = function(c)
		for k, v in pairs(start) do db[k] = Copy(v) end
		local at = byName[c.section]
		for _, key in ipairs(at.page.sections) do db[key] = true end
		db[at.section] = c.off ~= "yes"
		ns.BumpSettings()
		local mine = {}
		for _, row in ipairs(at.page.all) do if row.section == at.section then mine[#mine + 1] = row end end
		if #mine < 2 then return "no lines" end
		local before = {}
		for i, row in ipairs(mine) do before[i] = S.Read(row) end
		S.OpenSection(mine[1])
		ns.BumpSettings()
		local moved = {}
		for i, row in ipairs(mine) do if i > 1 and S.Read(row) ~= before[i] then moved[#moved + 1] = row.key end end
		return (db[at.section] and "on" or "off") .. (#moved == 0 and ", the rest as they were" or ", changed: " .. table.concat(moved, "+"))
	end,
	expect = function(c)
		local at, n = byName[c.section], 0
		for _, row in ipairs(at.page.all) do if row.section == at.section then n = n + 1 end end
		return n < 2 and "no lines" or "on, the rest as they were"
	end,
})
