-- Range Vision's icons and looks under you, for a player whose row was kept where it was (rangeHintNudge, B313; card
-- Tools/audits/2026-12-29-range-row-spot.md; the audit kit's matrix):
--   python -I Tools/offline/run.py Tools/offline/rangerowspotmatrix.lua [forever|retail] < /dev/null
-- row: when the two icons show, or the second taken off since. nudge: kept (two icons from before v2.1.81), or none. range: far, or
-- come in. Each cell, in pixels right of the saved spot: the looks' middle (halo, reticle...), each icon that's up.
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, wow, Run, db = env.ns, env.wow, env.Run, env.ns.db
env.EventMode()
ns.IsCineModeOn = function() return false end
db.handleRangeHint = true
C_Spell.GetSpellTexture = function(id) return "tex" .. id end
local at, plain = {}, wow.Methods.SetPoint
wow.Methods.SetPoint = function(self, point, on, to, x, y, ...)
	if type(on) == "table" then at[self] = { on = on, x = x or 0 } end
	return plain(self, point, on, to, x, y, ...)
end
local frame = env.RH.frame
local function Across(region) -- (from the frame's middle)
	local x = 0
	while region ~= frame do
		local p = at[region]
		if not p then return x end
		x, region = x + p.x, p.on
	end
	return x
end
local you = env.RL.frames.you
local ROWS = { both = { "always", "always" }, ["first out"] = { "out", "always" }, ["second out"] = { "always", "out" }, single = { "always" } }
Matrix.Run({
	name = "range-row-spot", fixed = { client = client },
	dims = { { "row", { "both", "first out", "second out", "single" } }, { "nudge", { "none", "kept" } }, { "range", { "far", "in" } } },
	cell = function(c)
		env.Target(false)
		Run(2)
		env.Only()
		db.rangeCopyYou2, db.rangeLookYou2, db.rangePlaceWhenYou2 = nil, nil, nil
		for _, key in pairs(ns.RANGE_KEEP_KEY) do db[key] = 0 end
		db.rangeHintX, db.rangeHintY, db.rangeHintNudge = 0.5, 0.3, c.nudge == "kept" and 20 or 0
		local list = ROWS[c.row]
		db.rangeLookYou, db.rangePlaceWhenYou, db.rangePlaceSpellYouMAGE = "spell", list[1], 116
		if list[2] then
			db.rangeCopyYou2, db.rangeLookYou2, db.rangePlaceWhenYou2, db.rangePlaceSpellYou2MAGE = true, "spell", list[2], 133
		end
		ns.rangeMarkBoxes.You = nil
		ns.RangeHintRefresh()
		ns.RangeLooksRefresh()
		env.Answer(116, false)
		env.Answer(133, false)
		env.Target(true)
		Run(1.5)
		if c.range == "in" then
			env.Answer(116, true)
			env.Answer(133, true)
			Run(0.5)
			-- (The stand-in's animations never end: an icon's fade ended here, as the game ends it.)
			for _, icon in pairs(ns.rangeMarkBoxes.You and ns.rangeMarkBoxes.You.icons or {}) do
				if not icon.on and icon:IsShown() then
					local fn = icon.down:GetScript("OnFinished")
					if fn then fn(icon.down) end
				end
			end
			Run(2)
		end
		local kept = c.nudge == "kept" and 20 or 0
		local out = { ("looks %g"):format(kept + Across(you)) }
		if (rawget(env.RH.mark, "_a") or 0) > 0.05 then out[#out + 1] = ("first %g"):format(kept + Across(env.RH.mark)) end
		local icon = ns.rangeMarkBoxes.You and ns.rangeMarkBoxes.You.icons[2]
		if icon and icon.on then out[#out + 1] = ("second %g"):format(kept + Across(icon)) end
		return table.concat(out, ", ")
	end,
	-- (Kept: the first icon up on the spot, the rest to its right, as before v2.1.81. None: the row's middle on it.)
	expect = function(c)
		local first = not (c.row == "first out" and c.range == "in")
		local second = c.row ~= "single" and not (c.row == "second out" and c.range == "in")
		local from = first and second and c.nudge == "none" and -19 or 0
		return "looks 0" .. (first and ", first " .. from or "") .. (second and ", second " .. (first and from + 37 or 0) or "")
	end,
})
