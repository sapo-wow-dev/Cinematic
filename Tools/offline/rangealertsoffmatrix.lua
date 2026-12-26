-- What the update to one Range Vision page (Migrations.lua's ns.RangePageForImport) does with two things the old pages had:
-- its Alerts tab off (a switch the one page hasn't), and a further click row's own look while the Look page was off. The
-- audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/rangealertsoffmatrix.lua [forever|retail] < /dev/null
-- Each cell: "<runs or not> <the page's switch> <the second click row's look>".
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local ALERTS = "tabOn:" .. ns.RANGE_ALERTS_TABS .. ":1"
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "range-alerts-off-" .. client,
	fixed = { client = client },
	dims = { { "page", { "on", "off" } }, { "alerts", { "on", "off" } }, { "look", { "on", "off", "styleoff" } }, { "click2", { "yours", "none" } } },
	cell = function(c)
		local store = { handleRangeHint = c.page == "on", rangeCopyClick2 = true, rangeLookClick2 = c.click2 == "yours" and "ring" or nil }
		if c.alerts == "off" then store[ALERTS] = false end
		if c.look == "off" then store.rangeHintStyle = false elseif c.look == "styleoff" then store.styleGeneral = false end
		ns.RangePageForImport(store)
		local page, tab = store.handleRangeHint, store[ALERTS] ~= false
		local second = store.rangeLookClick2
		if second == nil then second = ns.DEFAULTS.rangeLookClick2 end
		return ("%s page=%s click2=%s"):format(page and tab and "runs" or "still", page and "on" or "off",
			second == ns.DEFAULTS.rangeLookClick2 and "start" or tostring(second))
	end,
	-- (Off stays off, now by the page's own switch; a row's look stays the one picked.)
	expect = function(c)
		local runs = c.page == "on" and c.alerts == "on"
		return ("%s page=%s click2=%s"):format(runs and "runs" or "still", runs and "on" or "off", c.click2 == "yours" and "ring" or "start")
	end,
})
