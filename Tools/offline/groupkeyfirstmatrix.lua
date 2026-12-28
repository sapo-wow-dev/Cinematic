-- A Hover Group's Hide/show key, its first press (fix card
-- Tools/audits/2026-12-28-group-key-first-press.md; the audit kit's matrix):
--   python -I Tools/offline/run.py Tools/offline/groupkeyfirstmatrix.lua [forever|retail] < /dev/null
-- "Any of its rows up now, they all hide; all hidden, they all show." A row
-- with nothing of it here (an addon that isn't on, no raid) isn't up. Each
-- cell: what the first press does. group: the default one. frames: those there
-- all faded, one up, or let go (nothing managed). page: the rows' section on,
-- or off (the game has them, up). rest: the frames pass resting (all up).
-- there: the group's frames drawn by the game, or none of them there.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return 100 end
	InCombatLockdown = function() return false end
	GetBindingKey = function() end
end)
local db = ns.db
db.enabled, db.handleFrames, db.handleAddonFrames = true, true, true
db.keyGroups = {}
ns.AddonUp = function() return false end
local SECTION = { chat = "showInChat", party = "showInParty", bars = "showInBars" }
-- (Its frames that are there: name, fade group, own row in the raid-style ones.)
local HERE = {
	chat = { { "ChatFrame1", "chat" } },
	party = { { "GKRaid1", "raidplayers", "rspartyplayers" }, { "GKRaid2", "raidnames", "rspartynames" } },
	bars = { { "MainActionBar", "bars" }, { "MultiBarBottomLeft", "bars" } },
}
-- (Every name a row lists: a frame of the test's own, drawn or not.)
local drawn = false
for _, list in ipairs({ ns.COMBAT_SHOW, ns.HOVER_ROWS }) do
	for _, item in ipairs(list) do
		for _, name in ipairs(item.frames or {}) do
			rawset(_G, name, { IsVisible = function() return drawn end, IsForbidden = function() return false end,
				IsShown = function() return drawn end })
		end
	end
end
ns.Reachable = function() return true end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "groupkey-first",
	fixed = { client = client },
	dims = {
		{ "group", { "chat", "party", "bars" } },
		{ "frames", { "faded", "oneup", "letgo" } },
		{ "page", { "on", "off" } },
		{ "rest", { "no", "yes" } },
		{ "there", { "drawn", "none" } },
	},
	cell = function(c)
		drawn = c.there == "drawn"
		for _, key in pairs(SECTION) do db[key] = true end
		db[SECTION[c.group]] = c.page == "on"
		ns.framesResting = c.rest == "yes"
		db.frameForce, db.frameForceAt = {}, {}
		ns.RefreshFrameForce()
		wipe(ns.managed)
		if c.frames ~= "letgo" then
			for i, each in ipairs(HERE[c.group]) do
				ns.managed[i] = { frame = {}, name = each[1], group = each[2], rspGroup = each[3],
					alpha = c.frames == "oneup" and i == 1 and 1 or 0 }
			end
		end
		local members
		for _, group in ipairs(ns.HOVER_GROUPS_DEFAULT) do
			if group.preset == c.group then members = group.members end
		end
		db.hoverGroups = { { name = "Mine", members = members, triggers = {}, keyId = 1 } }
		if ns.ForgetHoverGroups then ns.ForgetHoverGroups() end
		ns.ToggleFrameKey("h1")
		return tostring(db.frameForce.h1)
	end,
	expect = function(c)
		if c.frames == "oneup" or c.rest == "yes" then return "hide" end
		-- (Raid-style party frames have no names to ask by: with their section on,
		-- one there would be managed; with it off, up as the game has them.)
		if c.group == "party" then return c.page == "off" and "hide" or "show" end
		-- (Drawn by the game and not ours, as the group's other rows here: up.)
		if c.there == "drawn" then return "hide" end
		-- (The chat windows go by their fade group: section off, as the game has them.)
		if c.group == "chat" and c.frames == "letgo" and c.page == "off" then return "hide" end
		return "show"
	end,
})
-- luacheck: pop
