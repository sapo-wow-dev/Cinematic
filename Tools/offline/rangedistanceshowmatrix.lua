-- Range Vision's Distance with the rows a player from before its group can have (one, or two or three in the one text, alike or
-- each with its own When): what its Show does to each (Visions/RangeDistance.lua's SetWhen, RangePage.lua's DistanceRows; card
-- Tools/audits/2027-01-02-range-distance-show.md):
--   python -I Tools/offline/run.py Tools/offline/rangedistanceshowmatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/rangedistanceshowmatrix-" .. client .. ".json"
local Matrix = dofile("Tools/offline/matrix.lua")
_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
	local db = ns.GetDB()
	db.handleRangeHint = true
	ns.OpenOptions("Range Vision")
	Flush(SettingsPanel, 0.6)
	local R = ns.rangePage
	local G = R.distance
	local function When(slot) local v = db["rangePlaceWhen" .. slot] if v == nil then v = ns.DEFAULTS["rangePlaceWhen" .. slot] end return v end
	Matrix.Run({
		name = "range-distance-show", fixed = { client = client },
		dims = { { "place", { "You", "Plate", "Frame" } }, { "rows", { "1", "2", "3" } }, { "before", { "alike", "differ" } }, { "icon", { "none", "beside" } },
			{ "pick", { "nothing", "always", "out", "in", "off" } }, { "page", { "on", "off" } } },
		cell = function(c)
			for key in pairs(db) do if type(key) == "string" and key:find("^range") then db[key] = nil end end
			db.handleRangeHint, db["rangeOff" .. c.place] = true, false
			db[ns.RANGE_ROW_CHOICE[c.place]], db["rangePlaceWhen" .. c.place] = "yards", "arrive"
			local slots = { c.place }
			for i = 2, tonumber(c.rows) do
				local slot = ns.RangeRowAdd(c.place)
				db[ns.RANGE_ROW_CHOICE[slot]], db["rangePlaceWhen" .. slot] = "yards", c.before == "alike" and "arrive" or "leave"
				slots[i] = slot
			end
			local icon
			if c.icon == "beside" then
				icon = ns.RangeRowAdd(c.place)
				db[ns.RANGE_ROW_CHOICE[icon]], db["rangePlaceWhen" .. icon] = "spell", "leave"
			end
			R.Go(c.place, nil, nil, "Distance")
			db.handleRangeHint = c.page == "on"
			if c.pick ~= "nothing" then G.SetWhen(c.pick) end
			local said = {}
			for i, slot in ipairs(slots) do said[i] = When(slot) end
			return table.concat(said, " ") .. (db["rangeYards" .. c.place .. "Off"] and ", off" or "")
				.. (icon and When(icon) ~= "leave" and ", THE ICON TOO" or "")
		end,
		-- (The one Show is for the one text: every row of it, whatever each had. Nothing picked, Off, the page off: kept.)
		expect = function(c)
			local said = {}
			local given = c.page == "on" and c.pick ~= "nothing" and c.pick ~= "off"
			for i = 1, tonumber(c.rows) do said[i] = given and c.pick or (i == 1 or c.before == "alike") and "arrive" or "leave" end
			return table.concat(said, " ") .. (c.page == "on" and c.pick == "off" and ", off" or "")
		end,
	})
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "list,only=range vision")
os.remove(out)
