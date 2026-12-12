-- Every page's Reset page against the lists all pages share (the Show in
-- columns: combatShow, targetShow...), the audit kit's matrix:
--   python -I Tools/offline/run.py Tools/offline/showlistresetmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/showlistresetmatrix.lua forever --base <ref>
-- A page resets its own rows of them only. Found 2026-12-12 on Range Vision:
-- its Show in table sits in a folder tab, whose rows were kept under the tab,
-- not the page, so Reset page put the whole list back, every page's ticks.
-- Each cell: a page, and whose row: "own" (its first; "no-rows": it shows
-- none) or "other" (a row no page has). The row ticked, then unticked, Reset page each time:
-- "reset" (a list of any column put back), "kept".

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
if ns.MakeLazyPages then ns.MakeLazyPages("show list reset matrix") end
local LISTS = {}
for list in pairs(ns.LIST_DEFAULTS) do
	if type(db[list]) == "table" then LISTS[#LISTS + 1] = list end
end
table.sort(LISTS)
local settings = ns.PageSettings()
local pages, contentOf = {}, {}
for name, canvas in pairs(ns.settingsCanvases) do
	if canvas.content and settings[name] then
		pages[#pages + 1] = name
		contentOf[name] = canvas.content
	end
end
table.sort(pages)
local OTHER = "offline:another page's row"

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "show-list-reset-" .. client,
	fixed = { client = client },
	dims = { { "page", pages }, { "row", { "own", "other" } } },
	cell = function(c)
		local said, met = {}, false
		for _, list in ipairs(LISTS) do
			local row = OTHER
			if c.row == "own" then
				row = nil
				for each in pairs(settings[c.page].rows[list] or {}) do
					if type(each) == "string" and (not row or each < row) then row = each end
				end
			end
			if row then
				met = true
				-- (Both ways: a row's default may be ticked. Kept: as it was set each time.)
				local was = db[list][row]
				db[list][row] = true
				StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, contentOf[c.page])
				local afterOn = db[list][row]
				db[list][row] = false
				StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, contentOf[c.page])
				local kept = afterOn == true and db[list][row] == false
				if kept ~= (c.row == "other") then said[#said + 1] = list end
				db[list][row] = was
			end
		end
		if not met then return "no-rows" end
		local right, wrong = c.row == "own" and "reset" or "kept", c.row == "own" and "kept" or "reset"
		return #said == 0 and right or wrong .. ":" .. table.concat(said, "+")
	end,
	expect = function(c)
		if c.row == "other" then return "kept" end
		for _, list in ipairs(LISTS) do
			if next(settings[c.page].rows[list] or {}) then return "reset" end
		end
		return "no-rows"
	end,
})
