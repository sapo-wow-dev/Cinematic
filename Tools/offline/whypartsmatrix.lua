-- /cine why (UI/WhyList.lua): a line with parts opened, its parts listed and put away: what's still open (B218;
-- the audit kit's matrix, fix card Tools/audits/2026-12-27-why-parts.md):
--   python -I Tools/offline/run.py Tools/offline/whypartsmatrix.lua [forever|retail] < /dev/null
local K = dofile("Tools/offline/whyviewkit.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, client, view, Refill, LineOf, Click = K.ns, K.client, K.view, K.Refill, K.LineOf, K.Click
-- A line of More with parts (as the Nameplates' and the cameras' have), whatever's on.
local realTops = ns.whyRows.ProviderTops
ns.whyRows.ProviderTops = function(provider, ...)
	local tops = realTops(provider, ...)
	if provider.id == "cameras" then
		local item = { key = "test:whole", title = "Whole", status = "on", reasons = {}, section = "cameras", sectionLabel = "Cameras", at = 99,
			parts = {} }
		for i = 1, 2 do
			item.parts[i] = { key = "test:part" .. i, title = "Part " .. i, status = "on", reasons = {}, section = "cameras",
				sectionLabel = "Cameras", at = i, parent = item, parentKey = item.key }
		end
		tops[#tops + 1] = item
	end
	return tops
end
Matrix.Run({
	name = "why-parts",
	fixed = { client = client },
	dims = { { "place", { "frames", "more" } }, { "part", { "shut", "open" } }, { "clicks", { "0", "1", "2" } } },
	cell = function(c)
		local key, part = "minimap", "minimapclock"
		if c.place == "more" then key, part = "test:whole", "test:part1" end
		ns.WhyWindowTab(c.place == "more" and "cameras" or "interface")
		view.openKey, view.openParent, view.parts = key, nil, true
		Refill()
		if c.part == "open" then Click(LineOf(part)) end
		for _ = 1, tonumber(c.clicks) do
			for _, detail in ipairs(view.details) do
				if detail:IsShown() and detail.item.key == key then Click(detail.partsLine) break end
			end
		end
		local open = {}
		for _, detail in ipairs(view.details) do if detail:IsShown() then open[#open + 1] = detail.item.key == key and "whole" or "part" end end
		return ("open: %s; parts %s"):format(#open > 0 and table.concat(open, "+") or "nothing", LineOf(part) and "listed" or "away")
	end,
	pins = { { "", "open: whole; parts listed" }, { "clicks=1", "open: whole; parts away" }, { "part=open clicks=0", "open: whole+part; parts listed" } },
})
