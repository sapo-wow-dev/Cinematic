-- What's new in what a nameplate gets, since the one-page Nameplate Style (2026-12-24):
--   python -I Tools/offline/run.py Tools/offline/platetypes.lua [forever|retail] < /dev/null
-- a kind of plate's own values (Plates/PlateTypes.lua: size, look, name color and opacity, cast bar,
-- a part hidden or shown on that kind alone), crowd control hidden apart from Debuffs, overlapping rules
-- combined, a kind's own layout following All plates', and the update keeping First one wins.
-- The stand-in plates are plateonepagematrix.lua's. (That nothing else changed: that matrix, old against new.)
-- luacheck: push ignore 111 112 113 121 122
arg = { arg and arg[1] or "forever" }
local forever = arg[1] ~= "retail"
PLATE_KIT = {}
dofile("Tools/offline/plateonepagematrix.lua")
local kit = PLATE_KIT
-- luacheck: pop
local failed = false
local function Check(what, got, want)
	local ok = got == want
	failed = failed or not ok
	print((ok and "PASS " or "FAIL ") .. what .. (ok and "" or (": %s, not %s"):format(tostring(got), tostring(want))))
end
-- One field of a plate's answer ("size=1.20x1.00").
local function Get(save, plate, field)
	local cell = " " .. kit.Cell({ save = save, fight = "yes", plate = plate }, true)
	return cell:match(" " .. field .. "=(%S+)")
end

-- 1. A kind's own values: on that kind's plates, no other's.
kit.SAVES.typed = kit.With(kit.With(kit.SMART_NEW, kit.ON), { plateStyleHeight = 1.5, plateCastHeight = 1.7,
	othersMarkLookTextSize = 0.8, plateTypes = {
		neutral = { plateStyleHeight = 2, LookTextSize = 1.3, plateCastHeight = 0.6, plateNameColor = "custom",
			plateNameColorR = 0.25, styleOver_platePartBuffs = "hide", styleOver_platePartCrowd = "hide" },
		player = { plateStyleHeight = 1, LookTextSize = 1 },
	} })
Check("height: All plates'", Get("typed", "hostile", "size"), "1.00x1.50")
Check("height: a kind's own", Get("typed", "neutral", "size"), "1.00x2.00")
Check("height: a kind back at the game's over All plates'", Get("typed", "player", "size"), "own")
Check("name size: All plates'", Get("typed", "hostile", "look"), "{size:0.80}")
Check("name size: a kind's own", Get("typed", "neutral", "look"), "{size:1.30}")
Check("name size: a kind back at the game's", Get("typed", "player", "look"), "nil")
Check("cast bar height: All plates'", Get("typed", "hostile", "cast"):match("^[^,]+,([^,]+)"), "1.70")
Check("cast bar height: a kind's own", Get("typed", "neutral", "cast"):match("^[^,]+,([^,]+)"), "0.60")
Check("name color: a kind's own", Get("typed", "neutral", "name"), "@name")
Check("name color: not another's", Get("typed", "hostile", "name"), "nil")
Check("hidden: on that kind", Get("typed", "neutral", "hidden"), "BuffListFrame+CrowdControlListFrame")
Check("hidden: not on another", Get("typed", "hostile", "hidden"), "none")
Check("hidden: a plate that was hidden on, now another kind's", Get("typed", "friendly", "hidden"), "none")
do
	local ns = kit.Load("typed")
	ns.PlateTypeSet("neutral", "plateStyleHeight", nil)
	Check("a value taken off: All plates' again", Get("typed", "neutral", "size"), "1.00x1.50")
	for _, kind in ipairs(ns.PLATE_TYPES) do
		for key in pairs(kit.With(ns.db.plateTypes and ns.db.plateTypes[kind])) do ns.PlateTypeSet(kind, key, nil) end
	end
	Check("the last one off: no empty table left", ns.db.plateTypes, nil)
	Check("and nothing asked", ns.PlateTypesOn(), false)
end

-- 2. A part hidden on all but one kind, and crowd control apart from Debuffs.
kit.SAVES.shown = kit.With(kit.SMART_NEW, { styleOver_platePartName = "hide", styleOver_platePartCrowd = "hide",
	plateTypes = { player = { styleOver_platePartName = "show" } } })
Check("crowd control hidden, debuffs shown", Get("shown", "hostile", "hidden"), "name+CrowdControlListFrame")
Check("shown on one kind", Get("shown", "player", "hidden"), "CrowdControlListFrame")
kit.SAVES.crowdkept = kit.With(kit.SMART_NEW, { styleOver_platePartDebuffs = "hide", styleOver_platePartCrowd = "show" })
Check("debuffs hidden, crowd control kept", Get("crowdkept", "hostile", "hidden"), "DebuffListFrame")

-- 3. Overlapping rules: combined, each thing from the first rule that sets it.
local FAR = kit.With(kit.With(kit.SMART_NEW, kit.ON), kit.With(kit.FADES, { tappedMarkShow = true }))
kit.SAVES.first, kit.SAVES.combine = FAR, FAR
do
	local ns = kit.Load("first")
	Check("an update keeps First one wins", ns.db.plateSmartCombine, false)
	Check("in a saved profile", ns.db.profiles.Mine.plateSmartCombine, false)
	Check("a new install's start: Combine", ns.DEFAULTS.plateSmartCombine, true)
	Check("the built-in Ultra module keeps its own", (function()
		for _, module in ipairs(ns.PROFILE_MODULES or {}) do
			if module.key == "ultra-plates" then
				local got
				module.apply(function(key, value) if key == "plateSmartCombine" then got = value end end)
				return got
			end
		end
	end)(), false)
end
Check("first one wins: a far target doesn't fade", Get("first", "targetfar", "opacity"), "nil/1.00")
kit.Load("combine").db.plateSmartCombine = true
Check("combined: a far target fades", Get("combine", "targetfar", "opacity"), "0.50/0.50")
Check("combined: and keeps its mark", Get("combine", "targetfar", "mark"), "target")
Check("combined: a near target doesn't fade", Get("combine", "target", "opacity"), "nil/1.00")
Check("combined: a tagged target is gray", (Get("combine", "targettagged", "bar") or ""):match("^%a+"), "tapped")
Check("combined: with its mark", Get("combine", "targettagged", "mark"), "target")
Check("combined: a plain plate has nothing", Get("combine", "hostile", "mark"), "nil")

-- 4. A kind's own layout: only what's its own, the rest after All plates' (Forever only).
if forever then
	kit.SAVES.layouts = kit.With(kit.SMART_NEW, { plateLayout = true, plateLayoutData = {
		all = { parts = { name = { x = 3 }, debuffs = { y = 7 } } },
		hostile = { own = true, parts = { name = { x = 3 }, level = { x = 12 } } } } })
	local ns = kit.Load("layouts")
	local data = ns.db.plateLayoutData
	Check("an old kind's own: what differs", (function()
		local ids = {}
		for id in pairs(ns.PlateLayoutMine(data.hostile)) do ids[#ids + 1] = id end
		table.sort(ids)
		return table.concat(ids, " ")
	end)(), "debuffs.y level.x")
	data.all.parts.name.x, data.all.parts.debuffs.y = 9, 8
	ns.PlateLayoutChanged()
	Check("All plates' changed: the kind follows", ns.PlateLayoutFor("hostile").parts.name.x, 9)
	Check("but not where it has its own", (ns.PlateLayoutFor("hostile").parts.debuffs or {}).y, nil)
	Check("its own kept", ns.PlateLayoutFor("hostile").parts.level.x, 12)
	ns.PlateLayoutSetOwn("neutral", "name.x", 20)
	Check("a kind's first own value: the rest All plates'", ns.PlateLayoutFor("neutral").parts.debuffs.y, 8)
	Check("and its own", ns.PlateLayoutFor("neutral").parts.name.x, 20)
	ns.PlateLayoutSetOwn("neutral", "name.x", 9)
	Check("back at All plates': no layout of its own", ns.db.plateLayoutData.neutral, nil)
end
print(failed and "FAIL plate types" or "PASS plate types")
