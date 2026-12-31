-- Use a lure when needed: which click puts one on (Camera/Camera.lua's lure table; fix card
-- Tools/audits/2026-12-31-fishing-lure-reads.md; B350, B351):
--   python -I Tools/offline/run.py Tools/offline/fishluresmatrix.lua forever < /dev/null
-- A fish got away here at your skill, two kinds of lure in the bags. pole: what's on it at the
-- clicks (a permanent enchant, another lure). tries: two lure clicks came before, each looked at
-- by a click later: nothing (too high: no cast), begun (its cast began, then it ran out or you
-- walked off), on (on the pole at the look, gone since). Each cell: what the third click does.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local clock = Kit.Clock(1000)
local pole = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	clock.Install()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	local No = function() return false end
	InCombatLockdown, UnitExists, IsMouseButtonDown, UnitCastingInfo = No, No, No, No
	UnitChannelInfo = function() return nil end
	GetProfessions = function() return nil, nil, nil, 4 end
	GetProfessionInfo = function() return "Fishing", 1, 115, 150, 0, 0, 356, 0 end
	GetGameTime = function() return 12, 0 end
	GetRealZoneText = function() return "Elwynn" end
	GetSubZoneText = function() return "Pond" end
	ERR_FISH_ESCAPED = "Your fish got away!"
	C_Item = C_Item or {}
	C_Item.GetItemCount = function(id) return (id == 6532 or id == 6529) and 3 or 0 end
	C_Item.GetWeaponEnchantInfo = function() return pole end
end)
local db = ns.db
db.enabled, db.handleFishing, db.fishRightClickCast, db.fishLure = true, true, true, true
if not CinematicFishingCastButton then wow.Fire("PLAYER_LOGIN") end
local button, attributes = CinematicFishingCastButton, {}
button.SetAttribute = function(_, name, value) attributes[name] = value end
button.GetAttribute = function(_, name) return attributes[name] end
-- (Its own memory of what failed lasts till a /reload: emptied for each cell.)
local lure = assert(Kit.Upvalue(button:GetScript("PreClick"), "lure"), "matrix: the lure table not found")
local function Click()
	clock.Advance(20)
	button:GetScript("PreClick")(button)
	return attributes.type == "item" and attributes.item or attributes.type
end
wow.Fire("UI_ERROR_MESSAGE", 1, ERR_FISH_ESCAPED)
local function Lure() return { hasEnchant = true, enchantType = 2, timeLeft = 5000 } end
local POLE = { bare = {}, line = { { hasEnchant = true, enchantType = 1 } }, lure = { Lure() },
	both = { { hasEnchant = true, enchantType = 1 }, Lure() } }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "fish-lures",
	fixed = { client = client },
	dims = { { "pole", { "bare", "line", "lure", "both" } }, { "tries", { "none", "nothing", "begun", "on" } } },
	cell = function(c)
		lure.fails, lure.tried, lure.began, pole = {}, nil, nil, {}
		if c.tries ~= "none" then
			for _ = 1, 2 do
				pole = POLE[c.pole == "line" and "line" or "bare"]
				Click()
				if c.tries == "begun" then wow.Fire("UNIT_SPELLCAST_START", "player", "x", 8087) end
				if c.tries == "on" then pole = { Lure() } Click() end
			end
		end
		pole = POLE[c.pole]
		return Click()
	end,
	pins = {
		{ "", "item:6532" },
		{ "tries=nothing", "item:6529" }, -- (twice nothing: the next kind)
		{ "pole=lure", "spell" }, { "pole=both", "spell" },
	},
})
