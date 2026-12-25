-- Cinematic: your Hearthstone and teleport casts, noted for the tele camera (Camera.lua) and Teleport Vision
-- (TeleportVision.lua): ns.departCast = { kind = "Hearth" or "Teleport", startAt, endsAt, done = "gone" or
-- "cancelled", doneAt }. Of its own since 2026-12-25 (B162): it was the cameras' code, and with Cameras left out
-- (Camera > General) no cast was ever noted, so Teleport Vision never showed.
-- Hearthstone itself and Astral Recall by ID, the hearthstone toys by their
-- items (HEARTH_ITEMS), your house trips (retail), and any spell whose name
-- holds "Hearthstone" in your game language (Dalaran, Garrison). Teleports:
-- the mage city ones by ID, and any spell named like "Teleport: Stormwind" in
-- your game language (the part up to the colon), Moonglade and newer cities too.
-- Cost: a few compares at each of your own casts' start and end; nothing between them.

local _, ns = ...
local CreateFrame, hooksecurefunc = ns.TimedFile("Atmosphere/DepartCast.lua")
ns.Module({ "cameras", "visions" }, function() -- (the rest of this file: with either of them loaded, Modules.lua)

local HEARTH_IDS = { [8690] = true, [556] = true }
local TELEPORT_IDS = { [3561] = true, [3562] = true, [3563] = true, [3565] = true, [3566] = true, [3567] = true }
-- The toys (and a few items) that take you to your Hearthstone's inn: many
-- of their spells aren't named "Hearthstone" (Venthyr Sinstone, Path of the
-- Naaru, Broker Translocation Matrix...), so each one's spell is asked from
-- the game by its item and counts as a Hearthstone (a player 2026-11-28:
-- no Teleport Vision with a hearthstone toy). An item the game hasn't
-- loaded yet is asked for and added when it comes in.
local HEARTH_ITEMS = {
	28585, 54452, 64488, 93672, 142542, 162973, 163045, 165669, 165670, 165802, 166746, 166747,
	168907, 172179, 180290, 182773, 183716, 184353, 188952, 190196, 190237, 193588, 200630,
	206195, 208704, 209035, 210455, 212337, 228940, 235016, 236687, 245970, 246565,
}
ns.HEARTH_ITEMS = HEARTH_ITEMS -- (for /cine debug hearthtoys)
local hearthItemSpell = {} -- item ID -> its spell ID, once the game has said
local pendingItems = {}
local GetItemSpell = C_Item and C_Item.GetItemSpell or _G.GetItemSpell
-- (ask: whether to ask the game to load it. Never from its own
-- GET_ITEM_INFO_RECEIVED: an item it can't load answers again each time,
-- a loop; release review 2026-11-29.)
local function LearnHearthItem(itemID, ask)
	local ok, _, spellID = pcall(GetItemSpell or error, itemID)
	if ok and type(spellID) == "number" then
		hearthItemSpell[itemID], pendingItems[itemID] = spellID, nil
		HEARTH_IDS[spellID] = true
		return true
	end
	pendingItems[itemID] = true
	if ask and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
end
function ns.HearthItemSpell(itemID) return hearthItemSpell[itemID] end
-- (Retail 12.1.5: at login the game knows the toys' names but not yet their
-- spells, and no event says when it does; the toy you use has it by its
-- cast's start, so the ones still missing are asked again then.)
local function LearnPendingItems()
	if next(pendingItems) then
		for id in pairs(pendingItems) do LearnHearthItem(id, true) end
	end
end
ns.LearnHearthItems = LearnPendingItems
function ns.IsHearthToySpell(spellID)
	for _, id in pairs(hearthItemSpell) do if id == spellID then return true end end
	return false
end
local itemWatcher = CreateFrame("Frame")
itemWatcher:RegisterEvent("PLAYER_LOGIN")
itemWatcher:RegisterEvent("GET_ITEM_INFO_RECEIVED")
itemWatcher:SetScript("OnEvent", function(_, event, itemID, success)
	if event == "PLAYER_LOGIN" then
		for _, id in ipairs(HEARTH_ITEMS) do LearnHearthItem(id, true) end
	elseif pendingItems[itemID] then
		-- (One the game says doesn't exist here: not asked about again.)
		if success == false then pendingItems[itemID] = nil else LearnHearthItem(itemID) end
	end
end)
-- Your house (Housing Dashboard's Teleport Home, or a friend's house from
-- your friends list): its cast has no name to go by, so a cast starting
-- just after one of the game's house trips is asked for counts as a
-- Hearthstone. That spell counts from then on only once it took you away
-- (a loading screen just after it): a trip the game refused, and a mount
-- cast right after, made the mount a Hearthstone for the session
-- (release review 2026-11-29).
local houseAskedAt -- GetTime() when a house trip was asked for
local HOUSE_WINDOW = 1.5 -- seconds after it for its cast to start
local HOUSE_LOADING = 3 -- seconds after its cast's end for the loading screen
local houseSpells = {} -- spells that took you away after a house trip was asked for
local houseCast, houseCastEnd -- this trip's cast: its spell, and when it ended
itemWatcher:RegisterEvent("LOADING_SCREEN_ENABLED")
itemWatcher:RegisterEvent("PLAYER_LEAVING_WORLD")
itemWatcher:HookScript("OnEvent", function(_, event)
	if (event == "LOADING_SCREEN_ENABLED" or event == "PLAYER_LEAVING_WORLD") and houseCast
		and (not houseCastEnd or GetTime() - houseCastEnd <= HOUSE_LOADING) then
		houseSpells[houseCast] = true
	end
end)
ns.houseCalls = {} -- (the C_Housing calls watched: for /cine debug hearthtoys)
if C_Housing then
	for name, fn in pairs(C_Housing) do
		-- (Not the Get... ones: the game's own windows ask GetVisitCooldownInfo
		-- all the time, and a toy cast just after it counted as a house trip.)
		if type(fn) == "function" and not name:find("^Get")
			and (name:find("Teleport", 1, true) or name:find("Visit", 1, true)) then
			ns.houseCalls[#ns.houseCalls + 1] = name
			pcall(hooksecurefunc, C_Housing, name, function() houseAskedAt = GetTime() end)
		end
	end
	table.sort(ns.houseCalls)
end
-- (The learned ones and this trip's cast: /cine debug hearthtoys waits on it mid-cast.)
function ns.HouseSpells()
	local out = {}
	for id in pairs(houseSpells) do out[id] = true end
	if houseCast then out[houseCast] = true end
	return out
end
local castEndsAt -- when the cast ends (GetTime), while casting one
-- "Hearth", "Teleport" or nil for a spell.
local function DepartEvent(spellID, castEvent)
	if castEvent == "UNIT_SPELLCAST_START" then LearnPendingItems() end
	local secret = issecretvalue and issecretvalue(spellID)
	if castEvent == "UNIT_SPELLCAST_START" then
		houseCast, houseCastEnd = nil, nil
		if houseAskedAt and GetTime() - houseAskedAt <= HOUSE_WINDOW and type(spellID) == "number" and not secret then
			houseCast = spellID
		end
		houseAskedAt = nil
	elseif not secret and houseCast and spellID == houseCast then
		houseCastEnd = GetTime()
	end
	local ok, event = pcall(function()
		if HEARTH_IDS[spellID] or houseSpells[spellID] or (houseCast and spellID == houseCast) then
			return "Hearth"
		elseif TELEPORT_IDS[spellID] then
			return "Teleport"
		end
		local GetName = (C_Spell and C_Spell.GetSpellName) or function(id) return (GetSpellInfo(id)) end
		local name = spellID and GetName(spellID)
		if not name then
			return nil
		end
		local hearthName = GetName(8690)
		if hearthName and name:find(hearthName, 1, true) then
			return "Hearth"
		end
		-- "Teleport: Stormwind" -> "Teleport:" (a full-width colon in some languages)
		local example = GetName(3561)
		local colon = example and (example:find(":", 1, true) or example:find(string.char(239, 188, 154), 1, true))
		if colon then
			local prefix = example:sub(1, colon)
			if name:sub(1, #prefix) == prefix then
				return "Teleport"
			end
		end
	end)
	return ok and event or nil
end
function ns.DepartEventOf(spellID) return DepartEvent(spellID) end -- (for /cine debug hearthtoys)
local departWatcher = CreateFrame("Frame")
departWatcher:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
departWatcher:RegisterUnitEvent("UNIT_SPELLCAST_STOP", "player")
departWatcher:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
departWatcher:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
departWatcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
local function End(how)
	local cast = ns.departCast
	if cast and not cast.done then cast.done, cast.doneAt = how, GetTime() end
end
departWatcher:SetScript("OnEvent", function(_, event, _, _, spellID)
	local depart = DepartEvent(spellID, event)
	if not depart then
		return
	elseif event ~= "UNIT_SPELLCAST_START" and event ~= "UNIT_SPELLCAST_SUCCEEDED"
		and ns.Flag(UnitCastingInfo("player")) then
		return -- still casting (pressing it again fails, but the cast goes on)
	end
	if event == "UNIT_SPELLCAST_START" then
		local ok, endMS = pcall(function() return select(5, UnitCastingInfo("player")) end)
		if ok and type(endMS) == "number" and not (issecretvalue and issecretvalue(endMS)) then
			castEndsAt = endMS / 1000
		else
			castEndsAt = GetTime() + 10 -- (the usual cast)
		end
		ns.departCast = { kind = depart, startAt = GetTime(), endsAt = castEndsAt }
	else
		End(event == "UNIT_SPELLCAST_SUCCEEDED" and castEndsAt and "gone" or "cancelled")
		castEndsAt = nil
	end
	if ns.DepartCamera then ns.DepartCamera(event, depart, spellID, ns.departCast and ns.departCast.endsAt) end
end)
-- (A loading screen: you're gone, whether or not the cast's end came in.
-- Lost across the load, Teleport Vision stayed at full for good, and your
-- tooltips and cast bar faded out with it. Audit 2026-11-25.)
ns.OnLoadingScreen(function() End("gone") end)
end) -- (ns.Module "cameras", "visions")
