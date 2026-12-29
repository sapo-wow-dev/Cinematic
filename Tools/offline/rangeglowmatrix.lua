-- Range Vision's spell icons: when the ready glow plays (Visions/RangeMarks.lua; card Tools/audits/2026-12-29-range-glow.md):
--   python -I Tools/offline/run.py Tools/offline/rangeglowmatrix.lua [forever|retail]
-- The user, 2026-12-29: "sometimes the icons glow when i walk out of range somtimes they dont". It plays as the same spell on the
-- same enemy goes from out of range to in, on an icon that shows in range by its When; never on one up only out of range.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, Run, db = env.ns, env.Run, env.ns.db
env.EventMode()
ns.IsCineModeOn = function() return false end
db.handleRangeHint = true
C_Spell.GetSpellTexture = function(id) return "tex" .. id end
local function Refresh() ns.RangeHintRefresh() ns.RangeLooksRefresh() end
local OTHER, SPELL, NEXT = 2136, 133, 116
local function Cell(c)
	env.Target(false)
	Run(2)
	env.Only()
	for key in pairs(db) do
		if type(key) == "string" and (key:find("^rangeCopy") or key:find("^rangeLookYou%d") or key:find("^rangeLookPlate%d")
			or key:find("^rangePlaceWhen") or key:find("^rangePlaceSpell")) then db[key] = nil end
	end
	for _, key in pairs(ns.RANGE_KEEP_KEY) do db[key] = 1.5 end
	db.rangeIconYouFlash, db.rangeIconPlateFlash = c.flash ~= "off", c.flash ~= "off"
	ns.rangeMarkBoxes.You, ns.rangeMarkBoxes.Plate = nil, nil
	local family = c.icon == "plate" and "Plate" or "You"
	local own = c.icon == "second" and "You2" or family
	-- (Another icon beside it, always up and out of range all along: it never glows.)
	for i, slot in ipairs({ family, family .. "2" }) do
		if i == 2 then db["rangeCopy" .. slot] = true end
		db["rangeLook" .. slot], db["rangePlaceWhen" .. slot] = "spell", slot == own and c.when or "always"
		db["rangePlaceSpell" .. slot .. "MAGE"] = slot == own and SPELL or OTHER
	end
	env.Answer(OTHER, false)
	Refresh()
	local lit, other = false, false
	local function Look(seconds)
		for _ = 1, math.floor(seconds / 0.05 + 0.5) do
			Run(0.05, 0.05)
			for _, slot in ipairs({ family, family .. "2" }) do
				local box = ns.rangeMarkBoxes[family]
				local icon = slot == "You" and ns.RangeMarkGlow() or slot ~= "You" and box and box.icons[slot == family and 1 or 2]
				if icon and icon.burst and icon.burst:IsShown() then
					if slot == own then lit = true else other = true end
				end
			end
		end
	end
	local function At(value) env.Answer(SPELL, value) end
	local w = c.walk
	if w == "in, long out" or w == "in, just out" then
		At(false) env.Target(true) Run(w == "in, long out" and 5 or 0.3) At(true) Look(0.6)
	elseif w == "in, empty answer" then
		At(false) env.Target(true) Run(5) At(nil) Run(0.5) At(true) Look(0.6)
	elseif w == "out" then
		At(true) env.Target(true) Run(5) At(false) Look(1)
	elseif w == "out, back over the edge" then
		At(true) env.Target(true) Run(5) At(false) Run(0.5) At(true) Look(0.6)
	elseif w == "a new enemy in range" then
		At(false) env.Target(true) Run(5) env.Target(false) At(true) env.Target(true) Look(0.6)
	else -- (another spell, nobody moved: the old one out of range, the new one in)
		At(false) env.Answer(NEXT, true) env.Target(true) Run(5)
		db["rangePlaceSpell" .. own .. "MAGE"] = NEXT
		Refresh() Look(0.6)
	end
	return (lit and "glow" or "none") .. (other and ", THE OTHER GLOWS" or "")
end
local ICONS, WHENS = { "first", "second", "plate" }, { "always", "in", "arrive", "out", "leave", "pressout", "pressin" }
local function Right(c)
	local shows = c.when == "always" or c.when == "in" or c.when == "arrive"
	local came = c.walk:find("^in") or c.walk == "out, back over the edge"
	return c.flash ~= "off" and shows and came and "glow" or "none"
end
Matrix.Run({ name = "range-glow", fixed = { client = client }, cell = Cell, expect = Right,
	dims = { { "icon", ICONS }, { "when", WHENS }, { "walk", { "in, long out", "in, just out", "in, empty answer", "out", "out, back over the edge",
		"a new enemy in range", "another spell" } } } })
Matrix.Run({ name = "range-glow-off", fixed = { client = client, flash = "off" }, cell = function(c) c.flash = "off" return Cell(c) end,
	expect = function(c) c.flash = "off" return Right(c) end,
	dims = { { "icon", ICONS }, { "when", { "always", "out" } }, { "walk", { "in, long out", "in, just out" } } } })
