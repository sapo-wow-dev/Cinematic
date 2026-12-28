-- Range Vision's icons after the first go with their target and their row (Visions/RangeMarks.lua's DrawFamily, B284; card
-- Tools/audits/2026-12-28-range-left-icons.md), offline:
--   python -I Tools/offline/run.py Tools/offline/rangelefticonsmatrix.lua [forever|retail]
-- The first row's icon never made (Under you's never is; the others' not yet due) or made; then the target dropped and
-- another enemy taken, in range or out, or the row removed.
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, Run, db = env.ns, env.Run, env.ns.db
env.EventMode()
ns.IsCineModeOn = function() return false end
db.handleRangeHint = true
C_Spell.GetSpellTexture = function(id) return "tex" .. id end
ns.RangeYards.Bracket = function() return 35, 40, true end
-- (The target frame's portrait, for its box.)
TargetFrame = CreateFrame("Frame")
TargetFrame.TargetFrameContainer = CreateFrame("Frame", nil, TargetFrame)
TargetFrame.TargetFrameContainer.Portrait = TargetFrame.TargetFrameContainer:CreateTexture()
local function Refresh() ns.RangeHintRefresh() ns.RangeLooksRefresh() end
local function Clean()
	env.Target(false)
	Run(2)
	env.Only()
	for key in pairs(db) do
		if type(key) == "string" and (key:find("^rangeCopy") or key:find("^rangeLook%a+%d$") or key:find("^rangePlaceWhen")
			or key:find("^rangePlaceSpell") or key == "rangeSpotPlate") then db[key] = nil end
	end
	for _, key in pairs(ns.RANGE_KEEP_KEY) do db[key] = 0 end
	Refresh()
	-- (Fresh boxes: nothing left over from the cell before.)
	ns.rangeMarkBoxes.You, ns.rangeMarkBoxes.Plate = nil, nil
end
local function Rows(family, list)
	for i, each in ipairs(list) do
		local slot = i == 1 and family or family .. i
		if i > 1 then db["rangeCopy" .. slot] = true end
		db["rangeLook" .. slot], db["rangePlaceWhen" .. slot] = each[1] == "yards" and "yards" or "spell", each[2]
		db["rangePlaceSpell" .. slot .. "MAGE"] = each[1] == "yards" and 116 or each[1]
	end
	Refresh()
end
local function All(value) for _, id in ipairs({ 116, 133, 2136 }) do env.Answer(id, value) end end
Matrix.Run({
	name = "range-left-icons", fixed = { client = client },
	dims = { { "place", { "You", "Plate", "Frame" } }, { "first", { "never-up", "up" } }, { "then", { "next-in", "next-out", "row-removed" } } },
	cell = function(c)
		Clean()
		ns.rangeMarkBoxes.Frame = nil
		Rows(c.place, { { 116, c.first == "up" and "always" or "in" }, { 133, "out" } })
		All(false)
		env.Target(true)
		Run(1)
		local box = ns.rangeMarkBoxes[c.place]
		local icon = box and box.icons[2]
		if not (icon and icon.on) then return "never came up" end
		if c["then"] == "row-removed" then
			db["rangeCopy" .. c.place .. "2"] = nil
			Refresh()
			Run(0.5)
		else
			env.Target(false)
			Run(1)
			All(c["then"] == "next-in")
			env.Target(true)
			Run(0.1)
		end
		return icon:IsShown() and box:IsShown() and (icon.on and "up" or "fading on it") or "gone"
	end,
	pins = { { "", "gone" }, { "then=next-out", "up" } },
})
