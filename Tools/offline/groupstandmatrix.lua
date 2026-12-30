-- Nameplates & Names' picture with one of your group in it (fix card Tools/audits/2026-12-30-preview-group-member.md):
--   python -I Tools/offline/many.py "groupstandmatrix forever" "groupstandmatrix retail"
-- Who has a group member beside them is in a group: Grouped, and a rule with group, hold for everyone in the picture while
-- one (or a minion of one) stands there, and no longer once someone else does. Read as a player gets there: the person is
-- picked in the list beside them, the picture painted. Each cell: what's over the friend, or over the hostile NPC.
-- luacheck: ignore 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function() end)
local db, S = ns.db, ns.ShowRow
for _, key in ipairs({ "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs", "followEnemyNames", "followFriendlyNames",
	"followFriendlyNPCNames" }) do db[key] = false end
db.handlePlates, db.handleNames = true, true
-- (Your own nameplate and name options, all on in the game.)
local Own = ns.follow.Own
ns.follow.Own = function(cvar)
	if cvar:find("^nameplateShow") and cvar ~= ns.follow.NAME_ONLY or cvar:find("^UnitName") then return "1" end
	return Own(cvar)
end
ns.follow.Changed()
ns.follow.Look()
ns.BumpSettings()
for _, each in ipairs(ns.lazySettingsPages) do if each.name == "Nameplates" then each.Make("groupstand") end end
local P = ns.showPages.Nameplates
local page = P.page
local PLACE = { world = 1, dungeon = 2, bg = 3 }
local OURS = { group = true, gminions = true }

dofile("Tools/offline/matrix.lua").Run({
	name = "group-stand",
	fixed = { client = client },
	dims = {
		{ "stands", { "friends", "group", "gminions", "fminions" } },
		{ "before", { "none", "group" } }, -- (who stood there before)
		{ "over", { "friend", "enemy" } },
		{ "side", { "plates", "names" } },
		{ "row", { "never", "always", "grouped", "rule", "rulenot" } }, -- (the only line set to show: theirs)
		{ "place", { "world", "dungeon", "bg" } },
	},
	cell = function(c)
		db.frameRules = {}
		for _, line in ipairs(page.persons) do
			-- (All names stays on: every name goes by it too.)
			if line.person ~= "all" then for _, row in pairs(line.rows or {}) do S.SetNever(row) end end
		end
		local row = P.lineOf[c.over == "enemy" and "hostile" or c.stands].rows[c.side]
		if c.row == "always" then S.SetAlways(row)
		elseif c.row == "grouped" then
			if not row.ticks.group then return "no such tick" end
			db[row.ticks.group] = true
		elseif c.row == "rule" then db.frameRules[row.key] = "group"
		elseif c.row == "rulenot" then db.frameRules[row.key] = "not group" end
		ns.BumpSettings()
		local now = P.pic.now
		now[1], now[2], now[3] = 2, 3, PLACE[c.place]
		page.Stand("Friendly", nil)
		P.SetMoment("mix")
		P.Paint()
		if c.before == "group" then
			page.Stand("Friendly", "group")
			P.Paint()
		end
		page.Stand("Friendly", c.stands)
		P.Paint()
		return page.Over(c.over == "enemy" and "Enemy" or "Friendly") or "nothing"
	end,
	expect = function(c)
		if c.row == "grouped" and c.side == "plates" and c.over == "friend" and OURS[c.stands] then return "no such tick" end
		-- (In dungeons a friendly nameplate goes by its own pick there: hidden, as at the start.)
		if c.place == "dungeon" and c.side == "plates" and c.over == "friend" then return "nothing" end
		local grouped = c.place ~= "world" or OURS[c.stands] or false
		local up = c.row == "always" or (c.row == "grouped" or c.row == "rule") and grouped or c.row == "rulenot" and not grouped
		return up and c.side or "nothing"
	end,
})
