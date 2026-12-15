-- /cine debug hearthtoys: the hearthstone toys and your house trips count as
-- a Hearthstone for the tele camera and Teleport Vision (a player
-- 2026-11-28: no portal with a hearthstone toy, nor going to a friend's
-- house). Steps:
--   1 toys    hands off: every toy in Camera.lua's HEARTH_ITEMS: its name,
--             its spell (asked from the game by item), owned or not, and
--             whether it counts now and whether it did by name alone before
--   2 toy     YOUR TURN: use one of your hearthstone toys and let it take you
--             (or Skip step): the cast counted as a Hearthstone, the portal
--             shown if its scene played
--   3 house   YOUR TURN, retail: Teleport Home from the Housing Dashboard, or
--             visit a friend's house (or Skip step / "No cast bar"): which
--             C_Housing calls are watched, every cast that starts, and
--             whether it counted
-- Into CinematicDB.hearthToysTestLog. Dev copy only.
local _, ns = ...

local function SpellName(id)
	local ok, name = pcall(function()
		return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or (GetSpellInfo(id))
	end)
	return ok and name or nil
end
local function ItemName(id)
	local ok, name = pcall(function() return C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
		or (GetItemInfo(id)) end)
	return ok and name or nil
end
local function Owned(id)
	local ok, has = pcall(_G.PlayerHasToy or error, id)
	if ok and has then return true end
	local okCount, count = pcall(C_Item and C_Item.GetItemCount or _G.GetItemCount or error, id)
	return okCount and type(count) == "number" and count > 0
end
-- Counted by name alone, as before the toy list: "Hearthstone" in it, or "Teleport:" first.
local function ByNameAlone(name)
	if not name then return false end
	local hearth, example = SpellName(8690), SpellName(3561)
	if hearth and name:find(hearth, 1, true) then return true end
	local colon = example and example:find(":", 1, true)
	return colon ~= nil and name:sub(1, colon) == example:sub(1, colon)
end

-- A new cast of a toy or house trip, waited for; logs every cast start meanwhile.
local function WaitForCast(r, text, buttons, wanted)
	local starts = {}
	local watcher = CreateFrame("Frame")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	watcher:SetScript("OnEvent", function(_, event, _, _, spellID)
		starts[#starts + 1] = ("%s at %.2f %s %s -> %s"):format(event:gsub("UNIT_SPELLCAST_", ""), GetTime(), tostring(spellID),
			tostring(SpellName(spellID)), tostring(ns.DepartEventOf(spellID)))
	end)
	local before, shownDuring = ns.departCast, false
	local woke, label = r:WaitFor(text, { buttons = buttons, check = function()
		local cast = ns.departCast
		if cast and cast ~= before and wanted and not wanted(cast) then before = cast return false end
		if cast and cast ~= before and not cast.done and ns.TeleportVisionShown() then shownDuring = true end
		return cast and cast ~= before and (cast.done or GetTime() > cast.endsAt + 3) and true
	end })
	r:Sleep(2)
	watcher:UnregisterAllEvents()
	r:Log("casts seen: " .. (#starts > 0 and table.concat(starts, " / ") or "none"))
	local cast = ns.departCast
	if woke == "button" then return nil, label end
	r:Log(("the cast: %s, scene %s, done %s, portal shown during %s"):format(cast and cast.kind or "none",
		tostring(cast and cast.scene), tostring(cast and cast.done), tostring(shownDuring)))
	return cast ~= before and cast or nil, nil, shownDuring
end

ns.TestKit.Define({
	name = "hearthtoys",
	key = "hearthToysTest",
	title = "Hearthstone toys and house trips",
	about = "every hearthstone toy and your house trip count as a Hearthstone (tele camera, Teleport Vision)",
	needs = "a hearthstone toy off cooldown; on retail a house (yours or a friend's)",
	settings = { "teleportVision", "eventHearthCamera" },
	context = function()
		return ("%d toys listed, house calls watched: %s"):format(#ns.HEARTH_ITEMS,
			#ns.houseCalls > 0 and table.concat(ns.houseCalls, ", ") or "none (no C_Housing)")
	end,
	steps = {
		{ key = "toys", title = "every toy's spell", handsOff = true, run = function(r)
			-- (Items the game hadn't loaded come in a moment later.)
			local giveUpAt = GetTime() + 5
			r:WaitFor(nil, { check = function()
				if GetTime() > giveUpAt then return "gave up after 5 s" end
				for _, id in ipairs(ns.HEARTH_ITEMS) do if not ns.HearthItemSpell(id) then return false end end
				return "all in"
			end })
			ns.LearnHearthItems() -- (asked again, as a cast's start does)
			r:Sleep(0.5)
			local GetSpell = C_Item and C_Item.GetItemSpell or _G.GetItemSpell
			r:Probe("GetItemSpell(64488) raw", GetSpell or error, 64488)
			r:Probe("GetItemSpell(172179) raw", GetSpell or error, 172179)
			local missing, notCounted, newOnes, owned = {}, {}, {}, {}
			for _, id in ipairs(ns.HEARTH_ITEMS) do
				local spell = ns.HearthItemSpell(id)
				local name = spell and SpellName(spell)
				local counts = spell and ns.DepartEventOf(spell)
				local before = ByNameAlone(name)
				local has = Owned(id)
				r:Log(("%d %s: spell %s %s, owned %s, counts %s, by name alone %s"):format(id, tostring(ItemName(id)),
					tostring(spell), tostring(name), tostring(has), tostring(counts), tostring(before)))
				if not spell and has then missing[#missing + 1] = id end
				if spell and counts ~= "Hearth" then notCounted[#notCounted + 1] = id end
				if spell and not before then newOnes[#newOnes + 1] = tostring(ItemName(id) or id) end
				if has then owned[#owned + 1] = tostring(ItemName(id) or id) end
			end
			r:Log("missed before (now counted): " .. table.concat(newOnes, ", "))
			r:Log("yours: " .. (#owned > 0 and table.concat(owned, ", ") or "none"))
			-- (Toys you don't have may not give theirs till the game loads them:
			-- logged above. Yours must.)
			r:Verdict(#missing == 0, "every toy of yours gave its spell, missing: " .. table.concat(missing, ", "))
			r:Verdict(#notCounted == 0, "every toy's spell counts as a Hearthstone, not: " .. table.concat(notCounted, ", "))
		end },
		{ key = "toy", title = "a real hearthstone toy", run = function(r)
			r:Set("teleportVision", true)
			local cast, label, shown = WaitForCast(r, "Use one of your hearthstone toys and let it take you",
				{ "Went, nothing counted" })
			if label then r:Log("you said: " .. label) end
			r:Verdict(cast ~= nil and cast.kind == "Hearth", "the toy's cast counted as a Hearthstone: "
				.. tostring(cast and cast.kind))
			if cast and cast.scene then
				r:Verdict(shown, "the portal showed during the cast")
			else
				r:Log("the tele camera's scene didn't play for it (its trigger off?): no portal expected")
			end
		end },
		-- A player 2026-12-15: Teleport Vision never plays on a real Hearthstone cast, but
		-- its page's Test does. A real cast needs the Hearth row's camera (Camera.lua
		-- IsDepartEvent); this casts one with that row on none: scene false, no portal.
		{ key = "norow", title = "Hearth row on none: no portal", run = function(r)
			r:Set("teleportVision", true)
			r:Set("eventHearthCamera", "none")
			local db = ns.GetDB()
			r:Log(("loadCameras %s, eventHearthCamera %s, TriggerSetting(Hearth, camera) %s, TeleportVision on %s"):format(
				tostring(db and db.loadCameras), tostring(db and db.eventHearthCamera),
				tostring(ns.TriggerSetting and ns.TriggerSetting("Hearth", "camera")), tostring(ns.Setting("teleportVision"))))
			local cast, label, shown = WaitForCast(r,
				"Cast your plain Hearthstone, then move to cancel it (or let it take you)", { "Can't cast it" })
			if label then return r:Skip("you said: " .. label) end
			r:Verdict(cast ~= nil and cast.kind == "Hearth", "the cast counted as a Hearthstone: " .. tostring(cast and cast.kind))
			r:Verdict(cast ~= nil and not cast.scene, "no scene with the Hearth row on none: " .. tostring(cast and cast.scene))
			r:Verdict(not shown, "no portal during the cast with the row on none")
		end },
		{ key = "house", title = "a real house trip", run = function(r)
			if #ns.houseCalls == 0 then return r:Skip("no C_Housing on this client") end
			r:Set("teleportVision", true)
			-- (Each watched call logged with its time, to set the window by: once per session.)
			if not ns.hearthToysHooked then
				ns.hearthToysHooked = true
				for _, name in ipairs(ns.houseCalls) do
					hooksecurefunc(C_Housing, name, function()
						if ns.hearthToysCallLog then ns.hearthToysCallLog(("%s called at %.2f"):format(name, GetTime())) end
					end)
				end
			end
			ns.hearthToysCallLog = function(text) r:Log(text) end
			-- (Wakes on a house trip's cast only, not a toy's: run 1 woke on the toy.)
			local cast, label, shown = WaitForCast(r,
				"Teleport Home from the Housing Dashboard (or visit a friend's house from your friends list). Not a toy.",
				{ "No cast bar", "Went, nothing counted" }, function(c)
					for id in pairs(ns.HouseSpells()) do
						if not ns.IsHearthToySpell(id) and c.kind == "Hearth" then return true end
					end
				end)
			ns.hearthToysCallLog = nil
			if label == "No cast bar" then
				return r:Skip("no cast bar for a house trip: nothing for the portal to follow")
			elseif label then
				r:Log("you said: " .. label)
			end
			r:Verdict(cast ~= nil and cast.kind == "Hearth", "the house trip's cast counted as a Hearthstone: "
				.. tostring(cast and cast.kind))
			local spells = {}
			for id in pairs(ns.HouseSpells()) do spells[#spells + 1] = id .. " " .. tostring(SpellName(id)) end
			r:Log("house spells learned: " .. (#spells > 0 and table.concat(spells, ", ") or "none"))
			if cast and cast.scene then r:Verdict(shown, "the portal showed during the cast") end
		end },
	},
})
