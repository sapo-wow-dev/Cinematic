-- Your house trips and the hearthstone toys counted as a Hearthstone, every
-- state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-29-house-trip-spell.md):
--   python -I Tools/offline/run.py Tools/offline/housetripmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/housetripmatrix.lua --base <ref>
-- house-trip: a house trip asked for (C_Housing.TeleportHome) or not; the
-- cast that starts next is the trip's spell, or another (a mount: the game
-- refused the trip); it starts within the 1.5 s after the ask or after it;
-- a loading screen just after the cast, much later, or none. Each cell: what
-- that cast counts as, and what a later cast of the same spell counts as
-- with no trip asked for.
-- The rule (release review 2026-11-29): a cast just after a house trip is
-- asked for counts as a Hearthstone; its spell counts from then on only when
-- it took you away (a loading screen just after it), so a mount cast after a
-- refused trip isn't a Hearthstone for the rest of the session.
-- hearth-item-load: a toy item the game loads (its spell known) or can't
-- (GET_ITEM_INFO_RECEIVED says it failed). Each cell: how often the game is
-- asked to load it after that event, and whether its spell counts.

local client = arg and arg[1] or "forever"
local now = 100
local itemSpell, requests = {}, 0
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	C_Housing = { TeleportHome = function() end, VisitHouse = function() end }
	-- (The stand-in's hooks do nothing: C_Housing's run here, the rest as before.)
	local Hook = hooksecurefunc
	hooksecurefunc = function(a, b, c)
		if a == C_Housing and type(b) == "string" and type(c) == "function" then
			local fn = a[b]
			a[b] = function(...) local out = { fn(...) } c(...) return unpack(out) end
			return
		end
		return Hook(a, b, c)
	end
	C_Item = C_Item or {}
	C_Item.GetItemSpell = function(itemID)
		local spell = itemSpell[itemID]
		if spell then return "Toy", spell end
	end
	C_Item.RequestLoadItemDataByID = function() requests = requests + 1 end
	-- (Names: only Hearthstone and the mage teleport read as such.)
	C_Spell = C_Spell or {}
	C_Spell.GetSpellName = function(id)
		if id == 8690 then return "Hearthstone" elseif id == 3561 then return "Teleport: Stormwind" end
		return "Spell " .. tostring(id)
	end
	-- luacheck: pop
end)
local HOUSE_SPELL, MOUNT_SPELL = 1263273, 458
-- (One item per cell: a spell learned in one cell stays learned.)
local TOYS = { loads = { ns.HEARTH_ITEMS[1], 99001 }, fails = { ns.HEARTH_ITEMS[2], 99002 } }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "house-trip",
	fixed = { client = client },
	dims = {
		{ "trip", { "asked", "none" } },
		{ "cast", { "house", "other" } },
		{ "start", { "within", "after" } },
		{ "loading", { "soon", "late", "none" } },
	},
	cell = function(c)
		now = now + 1000
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", 6948) -- (a cast before: nothing left from the cell before)
		wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 6948)
		if c.trip == "asked" then C_Housing.TeleportHome() end
		now = now + (c.start == "within" and 0.5 or 5)
		local spell = (c.cast == "house" and HOUSE_SPELL or MOUNT_SPELL) + math.floor(now) -- (a spell of its own per cell)
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", spell)
		local first = ns.DepartEventOf(spell) or "none"
		now = now + 10
		wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", spell)
		if c.loading ~= "none" then
			now = now + (c.loading == "soon" and 1 or 60)
			wow.Fire("LOADING_SCREEN_ENABLED")
			wow.Fire("PLAYER_LEAVING_WORLD")
		end
		-- (Later: the same spell again, no trip asked for.)
		now = now + 300
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", 6948)
		wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 6948)
		now = now + 5
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", spell)
		local later = ns.DepartEventOf(spell) or "none"
		wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", spell)
		return ("first=%s later=%s"):format(first, later)
	end,
	pins = {
		-- (No trip asked for, or the cast came too late: nothing.)
		{ "", "first=none later=none" },
		-- (Just after the ask: a Hearthstone, whatever the spell.)
		{ "trip=asked start=within", "first=Hearth later=none" },
		-- (It took you away: that spell counts from then on.)
		{ "trip=asked start=within loading=soon", "first=Hearth later=Hearth" },
	},
})

Matrix.Run({
	name = "hearth-item-load",
	fixed = { client = client },
	dims = {
		{ "item", { "loads", "fails" } },
	},
	cell = function(c)
		local item, spell = TOYS[c.item][1], TOYS[c.item][2]
		-- (Login: not loaded yet, asked for.)
		wow.Fire("PLAYER_LOGIN")
		if c.item == "loads" then itemSpell[item] = spell end
		requests = 0
		wow.Fire("GET_ITEM_INFO_RECEIVED", item, c.item == "loads")
		local asked = requests
		-- (A cast starts: the ones still missing are looked up again then.)
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", 6948)
		wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 6948)
		return ("asked=%d spell=%s"):format(asked, tostring(ns.DepartEventOf(spell) or "none"))
	end,
	pins = {
		{ "item=loads", "asked=0 spell=Hearth" },
		{ "item=fails", "asked=0 spell=none" },
	},
})
