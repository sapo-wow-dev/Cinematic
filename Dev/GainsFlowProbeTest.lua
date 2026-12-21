-- /cine debug gainsflow: a recorder for planning the Gains card's batching.
-- It listens while you play (mine a vein dry, craft a few, fight and loot,
-- take mail, sell) and logs what the game sends and when: casts, loot windows
-- and the node or corpse they came from, your loot, money and skill lines, bag
-- changes, combat, mail and vendor windows. Nothing is changed; Done ends it.

local _, ns = ...

local MAX = 900 -- lines kept

local function Plain(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "SECRET" end
	return value
end
local function Text(value)
	return (tostring(Plain(value)):gsub("|", "||"))
end
-- "Creature-0-...-2589-..." -> "Creature 2589 ...1A2B" (which thing, not which server).
local function Source(guid)
	local plain = Plain(guid)
	if type(plain) ~= "string" or plain == "SECRET" or plain == "nil" then return tostring(plain) end
	local kind, id = plain:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
	return (kind or plain:match("^%a+") or "?") .. " " .. (id or "") .. " .." .. plain:sub(-4)
end

local function Bags()
	local counts = {}
	local C = C_Container
	if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return counts end
	for bag = 0, 5 do
		for slot = 1, C.GetContainerNumSlots(bag) or 0 do
			local info = C.GetContainerItemInfo(bag, slot)
			local id = info and info.itemID
			if id and not (issecretvalue and issecretvalue(id)) then
				counts[id] = (counts[id] or 0) + (info.stackCount or 1)
			end
		end
	end
	return counts
end

local EVENTS = { "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "CHAT_MSG_SKILL",
	"CHAT_MSG_COMBAT_FACTION_CHANGE", "PLAYER_MONEY", "PLAYER_XP_UPDATE", "BAG_UPDATE_DELAYED",
	"UPDATE_TRADESKILL_CAST_STOPPED", "TRADE_SKILL_ITEM_CRAFTED_RESULT", "PLAYER_REGEN_DISABLED",
	"PLAYER_REGEN_ENABLED", "MAIL_SHOW", "MAIL_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "QUEST_TURNED_IN",
	"PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING" }
local CASTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED",
	"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }

local function Record(add)
	local bags, money = Bags(), GetMoney and GetMoney()
	local watch = CreateFrame("Frame")
	for _, event in ipairs(EVENTS) do pcall(watch.RegisterEvent, watch, event) end
	for _, event in ipairs(CASTS) do pcall(watch.RegisterUnitEvent, watch, event, "player") end
	watch:SetScript("OnEvent", function(_, event, a, b, c)
		if event:find("^UNIT_SPELLCAST") then
			local name = "SECRET"
			if Plain(c) ~= "SECRET" then
				name = c and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(c)
			end
			local trade = _G.C_TradeSkillUI
			local more = trade and trade.GetRemainingRecasts and trade.GetRemainingRecasts()
			add(("%s %s %s recasts left %s"):format(event, Text(c), Text(name), Text(more)))
		elseif event == "CHAT_MSG_LOOT" or event == "CHAT_MSG_SKILL" or event == "CHAT_MSG_COMBAT_FACTION_CHANGE" then
			-- (Only your own lines: others' carry their names.)
			local gain = ns.Gains and ns.Gains.Read(event, a)
			if Plain(a) == "SECRET" then
				add(event .. " SECRET")
			elseif gain then
				add(("%s %s %s x%s"):format(event, gain.kind, Text(gain.name), Text(gain.amount)))
			else
				add(event .. " (not one of yours, or not read)")
			end
		elseif event == "CHAT_MSG_MONEY" then
			add(event .. " " .. (Plain(a) == "SECRET" and "SECRET" or "read"))
		elseif event == "PLAYER_MONEY" then
			local now = GetMoney and GetMoney()
			if now and money then add(("%s %+d copper"):format(event, now - money)) end
			money = now
		elseif event == "BAG_UPDATE_DELAYED" then
			local now, changes = Bags(), {}
			for id, count in pairs(now) do
				local d = count - (bags[id] or 0)
				if d ~= 0 then changes[#changes + 1] = ("%d %+d"):format(id, d) end
			end
			for id, count in pairs(bags) do
				if not now[id] then changes[#changes + 1] = ("%d %+d"):format(id, -count) end
			end
			bags = now
			add(event .. " " .. (#changes > 0 and table.concat(changes, ", ") or "no count changed"))
		elseif event == "LOOT_OPENED" then
			add(("%s auto %s, from item %s"):format(event, Text(a), Text(b)))
			for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
				local ok, guid, amount = false, nil, nil
				if GetLootSourceInfo then ok, guid, amount = pcall(GetLootSourceInfo, slot) end
				add(("  slot %d: from %s x%s, %s"):format(slot, ok and Source(guid) or "?", Text(amount),
					Text(GetLootSlotLink and GetLootSlotLink(slot))))
			end
		elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
			add(("%s %s -> %s"):format(event, Source(a), Source(b)))
		elseif event == "TRADE_SKILL_ITEM_CRAFTED_RESULT" then
			local data = type(a) == "table" and a or {}
			add(("%s item %s x%s"):format(event, Text(data.itemID), Text(data.quantity)))
		else
			add(("%s %s"):format(event, a ~= nil and Text(a) or ""))
		end
	end)
	return watch
end

ns.TestKit.Define({
	name = "gainsflow", key = "gainsFlowTest", title = "Gains flow recorder",
	about = "records what the game sends while you mine, craft, fight and take mail",
	needs = "do some of: mine a vein dry, craft 3 or more at once, kill and loot 2 mobs, take an item from mail",
	gamepad = false,
	steps = {
		{ key = "record", title = "record while you play", run = function(r)
			local start, count, seen = GetTime(), 0, {}
			local watch = Record(function(line)
				local event = line:match("^[%u_]+")
				if event then seen[event] = (seen[event] or 0) + 1 end
				count = count + 1
				if count <= MAX then r:Log(("%7.2f %s"):format(GetTime() - start, line)) end
			end)
			r:WaitFor("Play as usual: gather, craft a few, fight, open mail (what you can). Then Done.",
				{ handsOff = false, buttons = { "Done" } })
			watch:UnregisterAllEvents()
			r:Fields("seen", {
				lines = function() return count end,
				loot = function() return seen.LOOT_OPENED or 0 end,
				casts = function() return seen.UNIT_SPELLCAST_SUCCEEDED or 0 end,
				crafted = function() return seen.TRADE_SKILL_ITEM_CRAFTED_RESULT or 0 end,
				fights = function() return seen.PLAYER_REGEN_DISABLED or 0 end,
				mail = function() return seen.MAIL_SHOW or 0 end,
			})
			r:Verdict(count > 0, "recorded " .. count .. " lines")
		end },
	},
})
