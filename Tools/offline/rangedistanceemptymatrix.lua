-- Range Vision's Distance, its More open or not, when the settings change under it (Reset page, Show Off, another profile, its row
-- gone): a card with Show is always there to go on from (Visions/RangePage.lua's DistanceDeep; card
-- Tools/audits/2027-01-02-range-distance-empty.md):
--   python -I Tools/offline/run.py Tools/offline/rangedistanceemptymatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/rangedistanceemptymatrix-" .. client .. ".json"
local Matrix = dofile("Tools/offline/matrix.lua")
_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
	local db = ns.GetDB()
	db.handleRangeHint = true
	ns.OpenOptions("Range Vision")
	Flush(SettingsPanel, 0.6)
	local R = ns.rangePage
	local G, P = R.distance, R.P
	local function Clear() for key in pairs(db) do if type(key) == "string" and key:find("^range") then db[key] = nil end end end
	local function Shown(row) return row:IsShown() and row.list.frame:IsShown() end
	Matrix.Run({
		name = "range-distance-empty", fixed = { client = client },
		dims = { { "place", { "You", "Plate", "Frame" } }, { "more", { "open", "closed" } }, { "icon", { "none", "beside" } },
			{ "change", { "nothing", "reset", "profile", "off", "another on" } }, { "after", { "nothing", "on again" } } },
		cell = function(c)
			Clear()
			db.handleRangeHint, db["rangeOff" .. c.place] = true, false
			if c.icon == "beside" then db[ns.RANGE_ROW_CHOICE[c.place]] = "spell" end
			R.Go(c.place, nil, nil, "Distance")
			G.SetWhen("always")
			P.Touched()
			if c.more == "open" then R.SetDeep(true) end
			-- (Reset: the page's own tidying runs. A profile, Undo: only the settings, and the page laid out again.)
			if c.change == "reset" or c.change == "profile" then
				Clear()
				db.handleRangeHint = true
			elseif c.change == "off" then db["rangeYards" .. c.place .. "Off"] = true
			elseif c.change == "another on" then db["rangePlaceWhen" .. c.place] = "out" end
			if c.change == "profile" then P.Layout() else P.Touched() end
			if c.after == "on again" then
				G.SetWhen("always")
				P.Touched()
			end
			local show, more = Shown(G.show) or Shown(G.showAll), Shown(G.text)
			return show and more and "both" or show and "Show" or more and "More" or "NOTHING"
		end,
		-- (More stays open only while its distance is on.)
		expect = function(c) return c.more == "open" and (c.change == "nothing" or c.change == "another on") and "More" or "Show" end,
	})
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "list,only=range vision")
os.remove(out)
