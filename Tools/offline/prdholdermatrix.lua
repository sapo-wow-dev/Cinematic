-- Personal Resources' find holders (fix card Tools/audits/2026-12-10-checkup-guards.md):
-- /cine find on a Personal Resources row opens what holds it (its grid's
-- openSection: the hub page picked by ns.ShowHubPage). With ns.ShowHubPage
-- there it's called; missing, the holder does nothing, no error.
--   python -I Tools/offline/run.py Tools/offline/prdholdermatrix.lua forever < /dev/null
-- Each cell: "picked <page>", "nothing" or "error".

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
ns.MakeLazyPages("prdholder")

-- The holders over a row's control: the first findable PRD ids' (sorted).
local holders = {}
do
	local keyed, ids = ns.FindableIds(), {}
	for id, entry in pairs(keyed) do
		if id:find("^pr") and entry.edges and entry.edges.top then ids[#ids + 1] = id end
	end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local object = keyed[id].edges.top
		while object do
			if object.openSection and not holders[object] then
				holders[object] = true
				holders[#holders + 1] = object
			end
			object = object:GetParent()
		end
	end
end

local real = ns.ShowHubPage
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "prd-holder",
	fixed = { client = client },
	dims = {
		{ "showHubPage", { "there", "missing" } },
		{ "holder", { "unit-grid", "prd-grid" } },
	},
	cell = function(c)
		-- (The unit grid picks "Personal Resources", the PRD's grid "PRD Keep Up".)
		local want = c.holder == "unit-grid" and "Personal Resources" or "PRD Keep Up"
		local picked
		ns.ShowHubPage = c.showHubPage == "there" and function(page) picked = page end or nil
		local found, out = false, nil
		for _, holder in ipairs(holders) do
			ns.ShowHubPage = c.showHubPage == "there" and function(page) picked = page end or nil
			picked = nil
			local ok = pcall(holder.openSection)
			if c.showHubPage == "there" and picked == want then found, out = true, "picked " .. want break end
			if c.showHubPage == "missing" and holder.openWhenHidden then
				-- (Which grid: asked with the real one in, by the page it picks.)
				ns.ShowHubPage = function(page) picked = page end
				pcall(holder.openSection)
				if picked == want then
					found = true
					out = ok and "nothing" or "error"
					break
				end
			end
		end
		ns.ShowHubPage = real
		return found and out or "no holder"
	end,
	pins = {
		{ "showHubPage=there holder=unit-grid", "picked Personal Resources" },
		{ "showHubPage=there holder=prd-grid", "picked PRD Keep Up" },
		{ "showHubPage=missing", "nothing" },
	},
})
