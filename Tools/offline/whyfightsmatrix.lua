-- /cine why (UI/WhyList.lua, UI/WhyChanges.lua): who fights over which frames: the red box's lines, in their order,
-- and what each says (B219; the audit kit's matrix, fix card Tools/audits/2026-12-27-why-fights.md):
--   python -I Tools/offline/run.py Tools/offline/whyfightsmatrix.lua [forever|retail] < /dev/null
local K = dofile("Tools/offline/whyviewkit.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, client, view, byKey, Refill = K.ns, K.client, K.view, K.byKey, K.Refill
-- (part: the minimap's clock, listed under it. busy, five: more than the box has lines for.)
local FRAMES = { frame = { "player" }, part = { "minimapclock" }, both = { "minimapclock", "minimap" },
	busy = { "minimapclock", "player", "target", "minimap", "buffs" }, five = { "player", "target", "minimapclock", "buffs", "bags" } }
local BOX = { frame = "player=WHO", part = "minimap=WHO", both = "minimap=WHO", busy = "buffs=WHO, minimap=WHO, target=WHO, 1 more",
	five = "bags=WHO, buffs=WHO, minimap=WHO, 2 more" }
local SAYS = { finding = "Another addon keeps changing it", none = "Something keeps changing it",
	named = "SomeUI keeps changing it", again = "Something keeps changing it" }
local function Fights(keys, folder)
	for _, key in ipairs(keys) do
		K.now = K.now + 1
		ns.NoteFight(byKey[key].name, byKey[key], folder)
	end
end
-- who: finding: it's still being looked into; none: no addon was found; again: none now, one was named in a fight long over.
Matrix.Run({
	name = "why-fights",
	fixed = { client = client },
	dims = { { "who", { "finding", "none", "named", "again" } }, { "frames", { "frame", "part", "both", "busy", "five" } } },
	cell = function(c)
		view.openKey, view.openParent, view.parts, view.group, view.side = nil, nil, nil, nil, nil
		local keys = FRAMES[c.frames]
		if c.who == "again" then
			K.now = K.now + 5000
			Fights(keys, "SomeUI")
		end
		K.now = K.now + 5000 -- (the last fights are over)
		if c.who ~= "finding" then Fights(keys, nil) end
		if c.who == "named" then Fights(keys, "SomeUI") elseif c.who == "finding" then Fights(keys, nil) else Fights(keys, false) end
		Refill()
		local out = {}
		for _, line in ipairs(view.lines) do
			if not line:IsShown() or line.inSide or line.group and line.group ~= "recent" then break end
			out[#out + 1] = line.key and line.key .. "=" .. tostring(line.value:GetText()) or line.name:GetText()
		end
		return #out > 0 and table.concat(out, ", ") or "no red box"
	end,
	expect = function(c) return (BOX[c.frames]:gsub("WHO", SAYS[c.who])) end,
})
