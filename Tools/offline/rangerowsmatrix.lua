-- Range Vision rows (the user, 2026-12-18; Tools/range-rows-plan.md): the verdict a row gets
-- ("runs", or why it would not: none, same, once) for every row type and slot, with what
-- the row above it holds. What is right, not what the code does:
--   - a row on None, or a sound row with no sound, would do nothing;
--   - a row whose look an earlier row of its type holds would do nothing ("same");
--   - a second Self highlight never runs ("once");
--   - the first row of a type, or a row on a look no earlier row holds, runs.
--   python -I Tools/offline/run.py Tools/offline/rangerowsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rangerowsmatrix.lua forever --base <ref>
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns = env.ns
env.EventMode()
local db = ns.db
for _, choice in ipairs(ns.RANGE_LOOK_CHOICES) do db[choice.key] = "none" end
db.rangeLookSelfHighlight = false

-- The slots with a look of their own, and two looks each (a, b).
local LOOK = {
	You = { "trail:dots", "reticle" }, Plate = { "brackets", "arrows" }, Frame = { "fade", "portraitring" },
	Edge = { "vignette", "letterbox" }, Camera = { "breathe", "lean" }, Click = { "ring", "tracer" },
}
local SLOTS = { "You", "You2", "Plate", "Plate2", "Plate3", "Frame", "Frame2", "Edge", "Edge2", "Camera", "Camera2", "Click", "Click2", "Self", "Self2", "Sound", "Sound2" }
local function Reset()
	db.rangeLookClickRing = true -- (its Ring on, as it starts: a line counts as the ring too)
	for _, slot in ipairs(SLOTS) do
		if ns.RANGE_BASE_OF_SLOT[slot] then ns.RangeResetSlot(slot) end
		ns.RangeRowRemove(slot)
		ns.RangeRowPin(slot, nil)
	end
end
-- What the row above it (its type's first row) is: "none", the same look, or another one.
local ABOVE = { "none", "same", "other" }
local OWN = { "none", "a" }
local function Outcome(slot, above, own)
	Reset()
	local type = ns.RANGE_BASE_OF_SLOT[slot] or slot
	local first = ns.RANGE_SLOTS_OF[type][1]
	if type == "Self" or type == "Sound" then
		if slot == first then
			if own == "a" then
				if type == "Self" then db.rangeLookSelfHighlight = true else db.rangeSoundIn = 206593 end
			end
			return ns.RangeRowStatus(slot) or "runs"
		end
		return ns.RangeRowStatus(slot) or "runs"
	end
	local looks = LOOK[type]
	local keyFirst, keySlot = "rangeLook" .. type, "rangeLook" .. slot
	if slot ~= first then db["rangeCopy" .. slot] = true end
	if above == "same" then db[keyFirst] = looks[1] elseif above == "other" then db[keyFirst] = looks[2] end
	db[keySlot] = own == "a" and looks[1] or db[keySlot]
	if slot == first then
		db[keyFirst] = own == "a" and looks[1] or "none"
	end
	return ns.RangeRowStatus(slot) or "runs"
end

local Matrix = dofile("Tools/offline/matrix.lua")
local pins = {
	{ "", "runs" },
	{ "own=none", "none" },
	{ "slot=Self2", "once" },
	{ "slot=Sound", "none" }, { "slot=Sound2", "none" }, { "slot=Self", "none" },
	{ "slot=Self own=a", "runs" },
	{ "slot=Sound own=a", "runs" },
}
-- A later row of a type on the look its type's first row holds: not running.
for _, slot in ipairs(SLOTS) do
	local type = ns.RANGE_BASE_OF_SLOT[slot] or slot
	if slot ~= ns.RANGE_SLOTS_OF[type][1] and LOOK[type] then
		pins[#pins + 1] = { "slot=" .. slot .. " above=same own=a", "same" }
	end
end
-- (Click: a line draws the ring too while Click's Show ring is on, its default: a ring row under a
-- line row is the second one on the ring.)
pins[#pins + 1] = { "slot=Click2 above=other own=a", "same" }
Matrix.Run({
	name = "range-rows-" .. client,
	fixed = { client = client },
	dims = { { "slot", SLOTS }, { "above", ABOVE }, { "own", OWN } },
	cell = function(c) return Outcome(c.slot, c.above, c.own) end,
	pins = pins,
})
