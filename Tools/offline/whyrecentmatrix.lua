-- /cine why (UI/WhyList.lua): a Recent line opened: whether it has a Settings link, and to where (the audit kit's
-- matrix, fix card Tools/audits/2026-12-27-why-recent-link.md):
--   python -I Tools/offline/run.py Tools/offline/whyrecentmatrix.lua [forever|retail] < /dev/null
local K = dofile("Tools/offline/whyviewkit.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, client, view, Refill = K.ns, K.client, K.view, K.Refill
local moment = { yes = "Card Vision" }
Matrix.Run({
	name = "why-recent",
	fixed = { client = client },
	dims = { { "page", { "yes", "no" } } },
	cell = function(c)
		ns.WhyMoment("card", "test:" .. c.page, "A moment " .. c.page, "Held", "held", "Why.", moment[c.page])
		ns.WhyWindowTab("recent")
		Refill()
		for _, item in ipairs(view.others[#view.others].items) do
			if item.title == "A moment " .. c.page then view.openKey, view.openParent = item.key, nil end
		end
		Refill()
		if not view.detail:IsShown() then return "not open" end
		return view.detail.open:IsShown() and "Settings > " .. tostring(view.detail.open.page) or "no link"
	end,
	pins = { { "page=yes", "Settings > Card Vision" }, { "page=no", "no link" } },
})
