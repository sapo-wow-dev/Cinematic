-- Range Vision's first icon under you as you log in, beside the others (B331: on a row kept from before v2.1.81 it lay on the next
-- icon, till something moved it; rangerowspotmatrix.lua missed it, its cells share one login). The game loaded again for each cell:
--   python -I Tools/offline/run.py Tools/offline/rangefirstspotmatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
local IDS = { 116, 133, 2136 }
Matrix.Run({
	name = "range-first-spot", fixed = { client = client },
	dims = { { "icons", { "2", "3" } }, { "row", { "new", "kept" } }, { "enter", { "fade", "rise" } } },
	cell = function(c)
		local env = dofile("Tools/offline/rangevisionenv.lua")
		local ns, wow, Run, db = env.ns, env.wow, env.Run, env.ns.db
		env.EventMode()
		ns.IsCineModeOn = function() return false end
		db.handleRangeHint = true
		local frame, mark, spot = env.RH.frame, env.RH.mark, ns.RangeHintSpotFrame
		-- (Where the files' load hung the first icon: before this could listen.)
		local points = rawget(mark, "_points")
		local at = { [mark] = { on = points[#points]:find(">parent") and frame or spot or frame, x = 0 } }
		local plain = wow.Methods.SetPoint
		wow.Methods.SetPoint = function(self, point, on, to, x, y, ...)
			if type(on) == "table" then at[self] = { on = on, x = x or 0 } end
			return plain(self, point, on, to, x, y, ...)
		end
		local function Across(region)
			local x = 0
			while region ~= frame do
				local p = at[region]
				if not p then break end
				x, region = x + p.x, p.on
			end
			return x
		end
		env.Only()
		db.rangeHintEnter = c.enter
		for i = 1, tonumber(c.icons) do
			local slot = ns.RANGE_SLOTS_OF.You[i]
			if i > 1 then db["rangeCopy" .. slot] = true end
			db["rangeLook" .. slot], db["rangePlaceWhen" .. slot], db["rangePlaceSpell" .. slot .. "MAGE"] = "spell", "out", IDS[i]
		end
		if c.row == "kept" then ns.RangeRowKeepForImport(db) end -- (the update's own step)
		ns.RangeHintRefresh()
		ns.RangeLooksRefresh()
		for _, id in ipairs(IDS) do env.Answer(id, false) end
		env.Target(true)
		Run(2)
		local first, box = Across(mark), ns.rangeMarkBoxes.You
		local out, last = "", first
		for i = 2, tonumber(c.icons) do
			local x = Across(box.icons[i])
			out = out .. (" %g"):format(x - last)
			last = x
		end
		wow.Methods.SetPoint = plain
		return "apart" .. out
	end,
	expect = function(c) return "apart" .. (" 37"):rep(tonumber(c.icons) - 1) end,
})
