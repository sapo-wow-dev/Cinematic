-- A row set to follow another comes up with it for the mouse and events too
-- (a player's report, 2026-12-20: Action bar 6 following Action bar 2 came up
-- only under the mouse itself), as the button says: "show whenever another
-- row of its table does". The audit kit's matrix (Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/followhovermatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/followhovermatrix.lua forever --base <ref>
-- Action bar 2 (MultiBarBottomLeft, the Action bars group), Action bar 6 and 7
-- (MultiBar5 and 6, the Action bars 6-8 group, here without each other), the
-- default groups' shape. Each cell: which bars are up in CineMode, out of a
-- fight, once the fades are done. follow: nothing; 6 follows 2; 7 follows 6
-- follows 2; 2 follows 6 (one way only). up: the mouse on bar 2, on bar 6,
-- away; an event of the Action bars group's (no mouse: a minimap reveal
-- stands for any of them); dead with the Death Cam keeping that group.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now, cx, focus = 100, 900, nil
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	GetCursorPosition = function() return cx, 100 end
	IsMouselooking = function() return false end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return { focus or WorldFrame } end
	GetMouseFocus = function() return focus or WorldFrame end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
local db = ns.db
db.handleFrames, db.mouseover, db.mouseoverHold = true, true, 0
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end

-- (Three bars side by side, their rows never up on their own.)
local BARS = { { "2", "MultiBarBottomLeft", "bottomleft", 50 }, { "6", "MultiBar5", "bar6", 300 },
	{ "7", "MultiBar6", "bar7", 550 } }
local entries = {}
wipe(ns.managed)
for i, bar in ipairs(BARS) do
	-- (Frames of the test's own: the stand-in's bars all compare equal, and
	-- the mouse on one counted as on all three.)
	local frame = CreateFrame("Frame", nil, UIParent)
	local left = bar[4]
	local function Over() return cx >= left and cx <= left + 200 end
	frame.IsVisible = function() return true end
	frame.IsShown = frame.IsVisible
	frame.GetRect = function() return left, 50, 200, 100 end
	frame.GetLeft, frame.GetBottom = function() return left end, function() return 50 end
	frame.GetRight, frame.GetTop = function() return left + 200 end, function() return 150 end
	frame.GetEffectiveScale = function() return 1 end
	frame.IsMouseOver = Over
	entries[i] = { frame = frame, name = bar[2], group = "bars", alpha = 1 }
	ns.managed[i] = entries[i]
	db.cineShow[bar[3]], db.combatShow[bar[3]] = false, false
end
ns.managedVersion = (ns.managedVersion or 0) + 1
-- (Every list unticked, and Action bar 1's row too: it has the whole "bars"
-- fade group. Nor kept up by anything of the stand-in's own.)
for _, list in ipairs({ "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
	"bgShow", "worldShow", "cityShow", "groupShow", "instanceShow" }) do
	for _, key in ipairs({ "mainbar", "bottomleft", "bar6", "bar7" }) do
		db[list] = db[list] or {}
		db[list][key] = false
	end
end
for _, bar in ipairs(BARS) do ns.KEEP_UP[bar[2]] = nil end

db.hoverGroups = {
	{ preset = "bars", name = "Action bars", members = { "mainbar", "bottomleft" }, triggers = {} },
	{ preset = "bars68", name = "Action bars 6-8", members = { "bar6" }, triggers = {} },
}

local FOLLOWS = {
	none = {},
	["6>2"] = { bar6 = "bottomleft" },
	["7>6>2"] = { bar7 = "bar6", bar6 = "bottomleft" },
	["2>6"] = { bottomleft = "bar6" },
}
local AT = { bar2 = { 150, 1 }, bar6 = { 400, 2 }, away = { 900 }, event = { 900 }, death = { 900 } }
-- (The stand-in's spellbook reads as open: shut, it keeps every bar up.)
ns.SpellbookOpen = function() return false end
db.handleMinimap = true
ns.IsMinimapRevealHere = function() return true end
local revealed = false
ns.IsMinimapRevealed = function() return revealed end
local realDeath = ns.DeathCinematicWanted

local function Pass()
	for _ = 1, 30 do
		now = now + 0.2
		ns.UpdateFrames(true, 0.2)
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "follow-hover",
	fixed = { client = client },
	dims = {
		{ "follow", { "none", "6>2", "7>6>2", "2>6" } },
		{ "up", { "bar2", "bar6", "away", "event", "death" } },
	},
	cell = function(c)
		ns.DeathCinematicWanted, revealed = realDeath, false
		db.hoverGroups[1].triggers = {}
		db.deathKeepGroups, db.rowFollow = nil, {}
		cx, focus, now = 900, nil, now + 300
		Pass()
		db.rowFollow = {}
		for row, leader in pairs(FOLLOWS[c.follow]) do db.rowFollow[row] = leader end
		if ns.BumpSettings then ns.BumpSettings() end
		local at = AT[c.up]
		cx, focus = at[1], at[2] and entries[at[2]].frame or nil
		if c.up == "event" then
			db.hoverGroups[1].triggers = { tracking = true }
			revealed = true
		elseif c.up == "death" then
			ns.DeathCinematicWanted = function() return true end
			db.deathKeepGroups = { [ns.HoverGroupId(db.hoverGroups[1])] = true }
		end
		Pass()
		local up = {}
		for i, bar in ipairs(BARS) do
			if (entries[i].alpha or 1) > 0.5 then up[#up + 1] = bar[1] end
		end
		return "up:" .. table.concat(up, ",")
	end,
	pins = {
		{ "up=bar2", "up:2" },
		{ "up=bar6", "up:6" },
		{ "up=away", "up:" },
		{ "up=event", "up:2" },
		{ "up=death", "up:2" },
		-- (Following: with its leader, however that one came up.)
		{ "follow=6>2 up=bar2", "up:2,6" },
		{ "follow=6>2 up=event", "up:2,6" },
		{ "follow=6>2 up=death", "up:2,6" },
		{ "follow=7>6>2 up=bar2", "up:2,6,7" },
		{ "follow=7>6>2 up=bar6", "up:6,7" },
		{ "follow=7>6>2 up=event", "up:2,6,7" },
		{ "follow=7>6>2 up=death", "up:2,6,7" },
		-- (One way: the leader doesn't come up for its follower.)
		{ "follow=2>6 up=bar6", "up:2,6" },
	},
})
-- luacheck: pop
