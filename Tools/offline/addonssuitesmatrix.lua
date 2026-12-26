-- Which folders the Addons page puts under one suite (AP.FindSuites; fix card
-- Tools/audits/2026-12-26-addons-nested-suites.md):
--   python -I Tools/offline/run.py Tools/offline/addonssuitesmatrix.lua [forever|retail] < /dev/null
-- Pol, its plain modules (PolX...), and Pol_Mid, a module with modules of its own (Polestar_Nav's shape).
-- Known: a name in AP.SUITES (ElvUI_Forever beside ElvUI: a product of its own, never a module).
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local AP = ns.AddonsPage
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "addons-suites",
	fixed = { client = client },
	dims = {
		{ "root", { "plain", "known" } },
		{ "mid", { "plain", "known" } },
		{ "others", { 0, 1, 2 } }, -- (Pol's modules beside Mid)
		{ "leaves", { 0, 1, 2 } }, -- (Mid's modules)
		{ "needs", { "mid", "both" } }, -- (what a leaf's TOC names: Mid, or Pol and Mid)
	},
	cell = function(c)
		AP.SUITES.Pol, AP.SUITES.Pol_Mid = c.root == "known" or nil, c.mid == "known" or nil
		local names, deps = { "Pol", "Pol_Mid" }, { Pol_Mid = { "Pol" } }
		for i = 1, c.others do names[#names + 1] = "PolX" .. i deps["PolX" .. i] = { "Pol" } end
		for i = 1, c.leaves do
			names[#names + 1] = "Pol_Mid_" .. i
			deps["Pol_Mid_" .. i] = c.needs == "both" and { "Pol", "Pol_Mid" } or { "Pol_Mid" }
		end
		local up = AP.FindSuites(names, function(n) return deps[n] or {} end)
		AP.SUITES.Pol, AP.SUITES.Pol_Mid = nil, nil
		return ("mid in %s, leaf in %s, other in %s"):format(up.Pol_Mid or "none", up.Pol_Mid_1 or "none", up.PolX1 or "none")
	end,
	expect = function(c)
		local rootSuite = c.others + 1 >= (c.root == "known" and 1 or 2)
		local midSuite = c.leaves >= (c.mid == "known" and 1 or 2)
		local own = c.mid == "known" and midSuite -- (its own product)
		local mid = rootSuite and not own and "Pol" or "none"
		local leaf = c.leaves == 0 and "none" or own and "Pol_Mid" or rootSuite and "Pol" or midSuite and "Pol_Mid" or "none"
		return ("mid in %s, leaf in %s, other in %s"):format(mid, leaf, rootSuite and c.others > 0 and "Pol" or "none")
	end,
})
