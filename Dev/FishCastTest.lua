-- /cine debug fishcast: Fishing's Quick recast and Use a lure when needed
-- (Camera/Camera.lua; ledger Tools/tests/fishing-recast-lures.md), with your
-- own right-clicks on the addon's real button. Run 1 (qf868) was the probe:
-- a click with the bobber out casts again, 17 of 17. Steps:
--   1 facts   hands off: Fishing skill and its bonus, the pole's enchant, lures
--   2 recast  right-click twice fast: the second casts again. Then a third
--             click, once the second's time is over: it reels in, and that
--             early reel starts no missed-cast pause
--   3 lure    as if a fish got away here: right-click puts a lure on, the next
--             one casts. (Your own kept skills are put back after.)
-- Into CinematicDB.fishCastTestLog. Dev copy only.
local _, ns = ...

local LURES = { 6529, 6530, 6811, 6532, 6533, 7307 } -- Shiny Bauble, Nightcrawlers, Lens, Bright Baubles, Attractor, Worm
local POLE_SLOT = 16
local clicks, seen, hooked, kept = {}, {}, false, nil

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end

local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function(_, event, a, b, c)
	local what = event == "UI_ERROR_MESSAGE" and (Plain(a) .. " " .. Plain(b)) or Plain(c)
	seen[#seen + 1] = { at = GetTime(), event = event, what = what }
end)
local function Watch(on)
	watcher:UnregisterAllEvents()
	if not on then return end
	wipe(seen)
	wipe(clicks)
	watcher:RegisterEvent("UI_ERROR_MESSAGE")
	for _, event in ipairs({ "START", "SUCCEEDED", "FAILED", "INTERRUPTED", "CHANNEL_START", "CHANNEL_STOP" }) do
		watcher:RegisterUnitEvent("UNIT_SPELLCAST_" .. event, "player")
	end
end

-- Our clicks and the game's events in one timeline, seconds from the first.
local function LogTimeline(r)
	local all = {}
	for _, click in ipairs(clicks) do all[#all + 1] = click end
	for _, one in ipairs(seen) do all[#all + 1] = one end
	table.sort(all, function(x, y) return x.at < y.at end)
	for _, one in ipairs(all) do
		r:Log(("  +%.3f %s %s"):format(one.at - all[1].at, one.event, one.what))
	end
end

local function Channeling()
	return ns.Flag(UnitChannelInfo("player"))
end

-- The addon's own button, its clicks noted (after its PreClick has decided).
local function HookButton()
	local button = _G.CinematicFishingCastButton
	if hooked or not button then return button end
	hooked = true
	button:HookScript("PreClick", function(self)
		clicks[#clicks + 1] = { at = GetTime(), event = "CLICK", out = Channeling(), kind = self:GetAttribute("type"),
			what = ("bobber out: %s, does: %s %s"):format(tostring(Channeling()), tostring(self:GetAttribute("type")),
				tostring(self:GetAttribute("item"))) }
	end)
	return button
end
local function Count(event)
	local n, last = 0, nil
	for _, one in ipairs(seen) do
		if one.event == event then n, last = n + 1, one.at end
	end
	return n, last
end
local function Ready(r)
	r:Set("handleFishing", true)
	r:Set("fishRightClickCast", true)
	r:Set("fishRightClickReel", true)
	-- (Run 2 waited 47 sec with right-clicks that didn't cast, the reason not in the log: now said every 5 sec.)
	local saidAt = GetTime()
	return r:WaitFor("Waiting until right-click casts", { handsOff = true, check = function()
		if GetTime() - saidAt > 5 then
			saidAt = GetTime()
			ns.FishingReelDebug()
		end
		return not Channeling() and (GetBindingAction("BUTTON2", true) or ""):find("CinematicFishingCastButton", 1, true) ~= nil
	end })
end

local function Skill()
	local _, _, _, fishing = GetProfessions()
	if not fishing then return nil end
	local _, _, rank, most, _, _, line, bonus = GetProfessionInfo(fishing)
	return rank, most, bonus, line
end
local function LogPole(r, label)
	r:Probe(label .. " skill (rank, max, bonus, line)", Skill)
	local ok, enchants = pcall(C_Item.GetWeaponEnchantInfo, 0) -- (Enum.WeaponSlot.MainHand)
	if not ok or type(enchants) ~= "table" then
		r:Log(label .. " pole enchant: unreadable " .. Plain(enchants))
		return nil
	end
	local on
	for i, enchant in ipairs(enchants) do
		local parts = {}
		for key, value in pairs(enchant) do parts[#parts + 1] = key .. "=" .. Plain(value) end
		table.sort(parts)
		r:Log(("%s pole enchant %d: %s"):format(label, i, table.concat(parts, " ")))
		if ns.Flag(enchant.hasEnchant) then on = true end
	end
	return on
end
local function LureOn()
	for _, enchant in ipairs(C_Item.GetWeaponEnchantInfo(0) or {}) do
		if ns.Flag(enchant.hasEnchant) then return true end
	end
	return false
end
local function LureInBags()
	for _, id in ipairs(LURES) do
		if (C_Item.GetItemCount(id) or 0) > 0 then return id end
	end
	return nil
end

ns.TestKit.Define({
	name = "fishcast",
	key = "fishCastTest",
	title = "Fishing: quick recast and lures",
	about = "right-click casts again just after a cast, reels in later, and puts a lure on where a fish got away",
	needs = "A fishing pole on, standing at water, any lure in your bags",
	gamepad = false,
	settings = { "handleFishing", "fishRightClickCast", "fishRightClickReel", "fishMissPause", "fishRecastDelay",
		"fishQuickRecast", "fishLure" },
	files = { "Camera/Camera.lua" },
	putBack = function()
		Watch(false)
		if kept then
			CinematicDB.fishGotAway = kept.was
			kept = nil
		end
		return "your kept fishing skills back"
	end,
	steps = {
		{ key = "facts", title = "skill, pole and lures", gameOnly = "the character's own skill, pole and bags", run = function(r)
			LogPole(r, "start")
			r:Probe("zone", GetZoneText)
			r:Probe("subzone", GetSubZoneText)
			r:Probe("pole", GetInventoryItemID, "player", POLE_SLOT)
			for _, id in ipairs(LURES) do r:Probe("lure " .. id .. " in bags", C_Item.GetItemCount, id) end
			for _, name in ipairs({ "ERR_FISH_ESCAPED", "ERR_FISH_NOT_HOOKED", "SPELL_FAILED_FISHING_TOO_LOW",
				"SPELL_FAILED_NOT_FISHABLE" }) do
				r:Probe(name, rawget, _G, name)
			end
			local rank = Skill()
			r:Verdict(type(rank) == "number" and not (issecretvalue and issecretvalue(rank)), "the Fishing skill reads as a plain number")
		end },
		{ key = "recast", title = "right-click twice, then a third time", gameOnly = "real casts", run = function(r)
			if not HookButton() then return r:Fail("no cast button") end
			r:Set("fishQuickRecast", 1)
			if not Ready(r) then return r:Fail("right-click never came to cast: see /cine debug fishing's lines") end
			Watch(true)
			r:WaitFor("RIGHT-CLICK the water twice, half a second apart.", {
				check = function() return Count("UNIT_SPELLCAST_CHANNEL_START") >= 2 end })
			local starts, at = Count("UNIT_SPELLCAST_CHANNEL_START")
			r:Verdict(starts >= 2 and clicks[2] ~= nil and clicks[2].out == true, "the second click, bobber out, cast again")
			r:WaitFor("Wait", { handsOff = true, check = function() return GetTime() - at > 1.1 end })
			local action = GetBindingAction("BUTTON2", true)
			r:Verdict(action == "INTERACTTARGET", "after 1 sec right-click reels in", tostring(action))
			local before = #clicks
			r:WaitFor("RIGHT-CLICK the water once more: it reels in.", {
				check = function() return not Channeling() end })
			r:WaitFor("Wait", { handsOff = true, check = function()
				local _, stopped = Count("UNIT_SPELLCAST_CHANNEL_STOP")
				return stopped and GetTime() - stopped > 1
			end })
			LogTimeline(r)
			Watch(false)
			r:Verdict(#clicks == before, "the third click reeled in, no new cast")
			local e = ns.fishErrorDebug or {}
			r:Log(("last red error: %s [%s] taken for: %s"):format(tostring(e.message), tostring(e.type), tostring(e.taken)))
			r:Verdict(not (e.at and e.at >= at and e.taken == "miss"), "reeling in early starts no missed-cast pause")
			ns.FishingReelDebug()
		end },
		{ key = "lure", title = "a lure where a fish got away", gameOnly = "a real lure and pole", run = function(r)
			if not ns.canFishLure then return r:Skip("no lures on this client") end
			if not LureInBags() then return r:Skip("no lure in your bags") end
			if LogPole(r, "before") then return r:Skip("the pole already has something on") end
			if not HookButton() then return r:Fail("no cast button") end
			local rank, _, bonus = Skill()
			kept = { was = CinematicDB.fishGotAway }
			CinematicDB.fishGotAway = { [(GetRealZoneText() or "") .. "/" .. (GetSubZoneText() or "")] = rank + (bonus or 0) }
			r:Set("fishLure", true)
			if not Ready(r) then return r:Fail("right-click never came to cast") end
			Watch(true)
			r:WaitFor("RIGHT-CLICK the water once: a lure goes on. Stand still till it's on.", {
				check = function() return clicks[1] ~= nil and (LureOn() or GetTime() - clicks[1].at > 8) end })
			r:Verdict(clicks[1] ~= nil and clicks[1].kind == "item", "the click was a lure's")
			r:Verdict(LogPole(r, "after") == true, "one click put the lure on the pole")
			-- (A click that cast already counts: run 3 asked for one that had come, and hung.)
			local function CastAfter()
				local n, at = Count("UNIT_SPELLCAST_CHANNEL_START")
				local last = clicks[#clicks]
				return n > 0 and #clicks > 1 and last.kind == "spell" and at >= last.at
			end
			if not CastAfter() then r:WaitFor("RIGHT-CLICK the water once more: it casts.", { check = CastAfter }) end
			LogTimeline(r)
			Watch(false)
			r:Verdict(CastAfter(), "with the lure on, the next click cast Fishing")
		end },
	},
})
