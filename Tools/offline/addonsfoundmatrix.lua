-- "3 found" on a row of the Addons page after a scan, and the page it opens (fix card
-- Tools/audits/2026-12-26-addons-found-count.md): the count shows only where the addon's page lists them.
--   python -I Tools/offline/run.py Tools/offline/addonsfoundmatrix.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local names = { "Solo", "Unread", "Sue", "SueA", "SueB", "Big", "BigA", "BigB" } -- (Big: a suite we have no support for)
local stage = dofile("Tools/offline/addonspagestage.lua")(client, names, { SueA = "Sue", SueB = "Sue", BigA = "Big", BigB = "Big" })
local AP, db = stage.AP, stage.db
stage.Open()
local Matrix = dofile("Tools/offline/matrix.lua")
local WHO = { supported = "Solo", unread = "Unread", added = "Unread", suite = "Sue", unreadsuite = "Big" }
Matrix.Run({
	name = "addons-found",
	fixed = { client = client },
	dims = {
		{ "who", { "supported", "unread", "added", "suite", "unreadsuite" } }, -- (added: with a frame the player added)
		{ "state", { "loaded", "ondemand", "off" } },
		{ "found", { "none", "three", "byname" } },
		{ "scanned", { "yes", "no" } },
	},
	cell = function(c)
		local name = WHO[c.who]
		stage.info = { [name] = { loaded = c.state == "loaded",
			reason = c.state == "ondemand" and "DEMAND_LOADED" or c.state == "off" and "DISABLED" or nil } }
		db.foundFrames, db.extraFrames, db.frameMaps = {}, {}, {}
		if c.found ~= "none" then
			-- (each has its frame: one without isn't listed, addonsmart.lua)
			for i = 1, 3 do
				rawset(_G, name .. "Found" .. i, {})
				db.foundFrames[name .. "Found" .. i] = { addon = name, byName = c.found == "byname" or nil }
			end
		end
		if c.who == "added" then db.foundFrames.UnreadMine, db.extraFrames.UnreadMine = { addon = name }, true end
		AP.state.homeScanned = c.scanned == "yes"
		AP.SetFilter("all", "all", "")
		AP.Home()
		local row = stage.Row(name)
		local count = row and row.sub:GetText():match("(%d+) found") or "no"
		AP.Open(name)
		return ("%s count, %d on its page"):format(count, stage.FoundOnPage())
	end,
	expect = function(c)
		local lists = c.state == "loaded" and c.found == "three" and c.who ~= "supported" and c.who ~= "suite"
		return ("%s count, %d on its page"):format(lists and c.scanned == "yes" and "3" or "no", lists and 3 or 0)
	end,
})
