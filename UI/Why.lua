-- Inspect (/cine why pick, or the Why window's button, WhyPanel.lua): point at any frame
-- Cinematic fades, even one faded out, or at a unit (its nameplate, name or body), and click it to see why it's showing
-- or hidden right now, and which settings say so. UpdateFrames notes what
-- decided the frame being looked at (ns.WhyNote); the Standard Frames row's
-- columns behind it are worked out here again, as GetCombatShownFrames has them.

local ADDON_NAME, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("UI/Why.lua")
local L = ns.L

local NONE = {}
local GREEN, GREY, GOLD = "|cff8fe39a", "|cff9d9585", "|cffffd100"

local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local function Fighting()
	return InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
end

-- What UpdateFrames worked out on its last tick for the frames being looked
-- at (ns.whyLook: the one picked and the one under the cursor), by entry.
local notes = setmetatable({}, { __mode = "k" })
-- (Seconds: a note this old still explains the frame; one this old asks the
-- frames pass for a new one, Explain.)
local NOTE_FRESH, NOTE_REFRESH = 1, 0.5
function ns.WhyNote(entry, target, row, cinematic, hovered, triggered, tracking, listShown, fightingShown,
		chatShowing, typingShown, deathFade, deathKept, immersive, follows, events, keepIndoors,
		questTimerUp, petUnhappyUp, hoverGroups, groupOn, combatShown)
	local note = notes[entry]
	if not note then
		note = { triggers = {} }
		notes[entry] = note
	end
	note.at, note.target, note.row, note.cinematic = GetTime(), target, row, cinematic
	note.hovered, note.triggered, note.tracking = hovered[row], triggered[row], tracking
	note.listShown, note.fightingShown, note.chatShowing, note.typingShown = listShown, fightingShown,
		chatShowing, typingShown
	note.deathFade, note.deathKept, note.immersive = deathFade, deathKept, immersive
	note.keepIndoors, note.questTimerUp, note.petUnhappyUp = keepIndoors, questTimerUp, petUnhappyUp
	note.follows = follows
	-- (Every event's state this tick, and the Advanced pages' extras: Frames.lua's ns.whyTick.)
	note.events = note.events or {}
	for _, trigger in ipairs(ns.HOVER_TRIGGERS) do note.events[trigger.key] = events[trigger.key] and true or false end
	note.tick, note.groupOn = ns.whyTick or NONE, groupOn
	note.followsUp = follows and (hovered[follows] or triggered[follows]
		or (combatShown and combatShown["group:" .. follows])) or false
	-- (The Mouseover groups' events that brought it up: group, trigger key.)
	local triggers = wipe(note.triggers)
	if triggered[row] then
		for _, group in ipairs(hoverGroups) do
			if groupOn[group] and group.triggers then
				local member = false
				for _, key in ipairs(group.members or NONE) do
					if key == row then member = true break end
				end
				for key, on in pairs(member and group.triggers or NONE) do
					if on and events[key] then
						triggers[#triggers + 1] = { group = group, key = key }
					end
				end
			end
		end
	end
end

-- The Standard Frames (or Advanced Frames) row a frame goes with, and its key.
-- (The raid-style party frames with "Same as raid frames" unticked: their own
-- rows (rspGroup), as Frames.lua's ownPartyRows decides for them, not the raid
-- frames'. Before 2026-12-11 the list and its reasons were the raid frames' rows'.)
-- (The XP and rep bars are on two rows each: the Gamepad page's in gamepad mode, Menus & Info's out of it, as
-- Frames.lua's GetCombatShownFrames picks them. Retail has no Gamepad page. B204.)
local function RowCounts(item)
	if not (item.notGamepad or item.gamepadOnly) then return true end
	local pad = not ns.isRetail and ns.IsGamePadOn()
	return not (pad and item.notGamepad) and not (item.gamepadOnly and not pad)
end
local function RowItem(entry)
	for _, item in ipairs(ns.COMBAT_SHOW) do
		for _, name in ipairs(item.frames or NONE) do
			if name == entry.name and RowCounts(item) then return item end
		end
	end
	local own = entry.rspGroup and ns.db.raidStylePartySame == false and entry.rspGroup or entry.group
	for _, item in ipairs(ns.COMBAT_SHOW) do
		for _, group in ipairs(item.groups or NONE) do
			if group == own then return item end
		end
	end
end

local function RowLabel(key)
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key == key then return item.label end
	end
	if key == "questtimer" then return L["Quest timer"] end -- (no settings row, so no name of its own)
	return (type(key) == "string" and key:match("^extra:(.+)")) or key
end

-- The settings page each row's line is on, by its section (item.page, Frames.lua's ROW_SECTIONS). A new
-- section needs its page here: Tools/offline/whylinks.lua fails without. (Every row said "Standard Frames"
-- till 2026-12-26, a page with no rows on it since they moved to their own: a player's report, B203.)
local SECTION_PAGE = { units = "HUD:units", playercast = "HUD:units", highlight = "HUD:units", prd = "HUD:prd",
	party = "HUD:party", rsparty = "HUD:party", raid = "HUD:party", bars = "HUD:bars", chat = "HUD:chat",
	minimap = "HUD:minimap", quests = "HUD:quests", buffs = "HUD:buffs", combat = "HUD:combat",
	cdm = "Cooldown Manager", swingtimer = "HUD:swingtimer", interface = "HUD:interface", gamepad = "Gamepad" }
local rowPage -- [row key] = its page, made at the first ask
local function FramePage(key)
	if type(key) ~= "string" then return "Standard Frames" end
	if key:find("^page:") then return key:sub(6) end
	if key:find("^tooltip:") then return "Tooltips" end
	if key:find("^extra:") or key:find("^addon:") then return "Advanced Frames" end
	if not rowPage then
		rowPage = {}
		for _, item in ipairs(ns.COMBAT_SHOW) do rowPage[item.key] = SECTION_PAGE[item.page or false] end
	end
	return rowPage[key] or "Standard Frames"
end

-- A page as a player finds it: "Interface > Unit Frames" (one moved into another: that one). Kept per page.
local whereKept = {}
local function Where(page)
	local kept = whereKept[page]
	if kept then return kept end
	local now = ns.ShowPageOfOld and ns.ShowPageOfOld(page) or ns.MOVED_PAGES and ns.MOVED_PAGES[page] or page
	local band = ns.BAND_SWITCH and ns.BAND_SWITCH[now] -- (Auto Cams: a page named by its band, "Camera/Cameras")
	local crumbs = {}
	for _, crumb in ipairs(ns.PagePath and ns.PagePath(now).crumbs or NONE) do
		if not crumb:find("^HUD:") then crumbs[#crumbs + 1] = crumb end -- (a group's id, no page: "HUD:cdm")
	end
	local where = band and L[band.hub] .. " > " .. L[band.label]
		or #crumbs > 0 and table.concat(crumbs, " > ") or ns.PageLabel(now)
	whereKept[page] = where
	return where
end

local function TriggerLabel(key)
	for _, trigger in ipairs(ns.HOVER_TRIGGERS) do
		if trigger.key == key then return trigger.label end
	end
	return key
end

-- A rule with each situation word green (true now) or grey (false).
local function ColorRule(text, facts)
	-- (| starts the game's text codes: doubled, it shows as itself.)
	text = text:gsub("|", "||")
	local out, i = {}, 1
	while true do
		local s, e, word = text:find("([%w_]+)", i)
		if not s then break end
		-- (A word's brackets go with it, so "secs" in them is never taken for one.)
		local hold = text:match("^%b[]", e + 1) or ""
		local field = ns.RULE_WORDS[word:lower()]
		out[#out + 1] = text:sub(i, s - 1)
		if field then
			local value = facts[field]
			-- (word[secs:n]: green once it has held that long.)
			local secs = tonumber(hold:match("%d*%.?%d+"))
			if secs then value = value and facts[("%s[secs:%g]"):format(field, secs)] end
			out[#out + 1] = (value and GREEN or GREY) .. word .. hold .. "|r"
		else
			out[#out + 1] = word .. hold
		end
		i = e + 1 + #hold
	end
	out[#out + 1] = text:sub(i)
	return table.concat(out)
end

-- (setting: the id of the setting behind it, for its link: ns.OpenSettingByKey.)
-- word: what shows it, in the Interface pages' own few words ("In combat"), whether it's
-- doing it now or not (the Why window's list, UI/WhyList.lua); at: its place among them.
local function Add(out, state, text, page, setting, word, at)
	out[#out + 1] = { state = state, text = text, page = page, setting = setting, word = word, at = at }
end
local PLACE_WORD = { worldShow = "world", cityShow = "city", instanceShow = "instance", bgShow = "bg", groupShow = "group" }
local PLACE_AT = { worldShow = 4, cityShow = 5, instanceShow = 6, bgShow = 7, groupShow = 8 }
local function Word(name) return ns.ShowRow.WORD_NAMES[name] end

-- What the Tracking event is now (Mouseover groups): which tracking under
-- Keep open, or what a Reveal box found on the minimap (Minimap page).
local function MinimapTrackingWhy(out)
	local now = GetTime()
	local gathering, creatures = false, false
	if ns.IsKeepingMinimapForTracking then gathering, creatures = ns.IsKeepingMinimapForTracking(now) end
	if gathering and not ns.IsTrackingOffHere() then
		Add(out, "on", L["Keep open: herb, mineral or treasure tracking is on"], "Minimap", "minimapKeepOre")
	end
	if creatures then
		Add(out, "on", L["Keep open: creature or fish tracking is on"], "Minimap", "minimapKeepOre")
	end
	local revealed, names, held, kind = false, nil, false, nil
	if ns.MinimapRevealWhy then revealed, names, held, kind = ns.MinimapRevealWhy(now) end
	if revealed then
		-- (Said by what found it: a quest giver near you isn't on the minimap.)
		if names and kind == "giver" then
			Add(out, "on", L["Quest givers nearby: %s, close to you, has a quest for you"]:format(names),
				"Minimap", "minimapQuestGivers")
		elseif names and kind == "questie" then
			Add(out, "on", L["Use Questie DB: Questie shows a quest near you (%s)"]:format(names),
				"Minimap", "minimapQuestie")
		elseif names and kind == "quest" then
			Add(out, "on", L["Quest areas or turn-ins: %s is on the minimap"]:format(names),
				"Minimap", "minimapRevealAreas")
		else
			Add(out, "on", names and L["Reveal: the minimap shows %s"]:format(names)
				or L["Reveal: something you ticked is on the minimap"], "Minimap")
		end
		if held then
			Add(out, "on", L["It was up as this fight started, so it stays up through it"], "Minimap")
		end
	end
end

-- The Advanced pages' events (ns.HOVER_TRIGGERS): which page has each one's rules.
local TRIGGER_PAGE = { chat = "Chat", whisper = "Chat", typing = "Chat", aura = "Buffs/debuffs", ping = "Minimap",
	tracking = "Minimap", quest = "Quest tracker", gamepad = "Gamepad", roster = "Group Reveal",
	cooldown = "Cooldown Manager" }
-- (Each event's own setting, for its link; the cooldowns' by bar, below.)
local TRIGGER_SETTING = { chat = "chatPeek", whisper = "chatUntilWhisperRead", typing = "chatShowWhileTyping",
	aura = "buffPeek", ping = "minimapRevealOnPing", tracking = "minimapKeepOre", quest = "questRevealOnAccept",
	roster = "groupRevealYouJoin", cooldown = "cooldownWhileRecharging" }
local TRIGGER_SWITCH = { chat = "handleChat", whisper = "handleChat", typing = "handleChat", aura = "handleBuffs",
	ping = "handleMinimap", tracking = "minimapKeepOpen", quest = "handleQuests", gamepad = "handleGamepad",
	roster = "handleGroupReveal", cooldown = "handleCooldowns" }
-- Whether that switch keeps the event away. (Group changes: its own switch only, as
-- Frames.lua's GroupSizeNow asks it: with the Party and Raid pages off a Hover Group with
-- the event still comes up, and this said the page was off. Checkup 2026-12-13.)
local function TriggerSwitchOff(key, switch)
	if key == "roster" then return ns.db[switch] == false end
	return not ns.PageOn(switch)
end
local function TriggerSetting(key, row, n)
	local switch = TRIGGER_SWITCH[key]
	if switch and TriggerSwitchOff(key, switch) then return switch end
	if key == "aura" and n.tick and n.tick.buffEndingUp and not n.tick.buffPeekUp then return "buffEnding" end
	if key == "aura" and not ns.db.buffPeek then return "debuffPeek" end
	if key == "cooldown" and ns.COOLDOWN_MEMBER_BAR and ns.COOLDOWN_MEMBER_BAR[row] == "utility" then
		return "cooldownUtilityWhileRecharging"
	end
	if (key == "ping" or key == "tracking") and n.tick and n.tick.revealOff then return "row:" .. ns.MINIMAP_REVEAL_ROW end
	return TRIGGER_SETTING[key]
end

-- What an event going on now is, in words.
local function TriggerNow(key, n)
	if key == "aura" then
		return n.tick.buffPeekUp and L["You just gained or refreshed a buff"]
			or n.tick.buffEndingUp and (n.tick.buffRunningOut and L["One of your buffs is running out"] or L["A buff you asked for is missing"])
			or L["You just gained or refreshed a debuff"]
	end
	-- (Tracking or a Reveal box: only the one that's true now, not both.)
	if key == "tracking" and ns.IsKeepingMinimapForTracking then
		local gathering, creatures = ns.IsKeepingMinimapForTracking(GetTime())
		local tracking = creatures or gathering and not ns.IsTrackingOffHere()
		if tracking then return L["The minimap is up for tracking (Keep open)"] end
		-- (What it found, by name: "something" left the player guessing at the
		-- gold arrow on the rim, 2026-12-05.)
		local names = ns.MinimapRevealWhy and select(2, ns.MinimapRevealWhy(GetTime()))
		return names and L["The minimap is up: %s is on it"]:format(names)
			or L["The minimap is up: something a Reveal box looks for is near you"]
	end
	return L[({ chat = "A chat message is peeking", whisper = "A whisper is waiting to be read",
		typing = "You're typing in chat", ping = "Someone pinged the minimap",
		tracking = "The minimap is up for tracking, or a Reveal found something",
		quest = "You just accepted a quest or moved one on", gamepad = "You pressed a gamepad button",
		roster = "Someone just joined or left your group", cooldown = "A cooldown is recharging" })[key] or key]
end
-- (For /cine debug questarea and Tools/offline/questareasupertrack.lua: the
-- line as the Why page shows it.)
function ns.WhyTriggerNowForTest(key) return TriggerNow(key, { tick = {} }) end

-- When an event would happen, by its page's settings, and what's keeping it
-- from happening now (its page off, a flight, a setting unticked...).
local function TriggerWaits(key, n, row)
	local db, tick = ns.db, n.tick
	local switch = TRIGGER_SWITCH[key]
	if switch and TriggerSwitchOff(key, switch) then
		return L["%s: the %s page is off"]:format(TriggerLabel(key), ns.PageLabel(TRIGGER_PAGE[key]))
	end
	if key == "chat" then
		return L["Shows when a chat message peeks"]
	elseif key == "whisper" then
		return db.chatUntilWhisperRead and L["Shows while a whisper is unread"]
			or L["Unread whispers: Keep chat up until whispers are read is off"]
	elseif key == "typing" then
		return L["Shows while you type in chat"]
	elseif key == "aura" then
		if not (db.buffPeek or db.debuffPeek) then
			return L["New buffs or debuffs: both of the page's peeks are off"]
		end
		local text = (db.buffPeek and db.debuffPeek and L["Shows for a moment when you gain or refresh a buff or debuff"])
			or (db.buffPeek and L["Shows for a moment when you gain or refresh a buff"])
			or L["Shows for a moment when you gain or refresh a debuff"]
		local only = {}
		if db.buffPeek and db.buffPeekAfterCombat then only[#only + 1] = L["buffs only just after a fight"] end
		if db.debuffPeek and db.debuffPeekAfterCombat then only[#only + 1] = L["debuffs only just after a fight"] end
		if ns.Flag(ns.OnTaxi()) then only[#only + 1] = L["not on flights, and you're on one"] end
		if #only > 0 then text = text .. " (" .. table.concat(only, "; ") .. ")" end
		return text
	elseif key == "ping" or key == "tracking" then
		if tick.revealOff then
			return L["%s: not here, by Works in (Minimap page)"]:format(TriggerLabel(key))
		end
		if key == "ping" then return L["Shows when someone in your group pings the minimap"] end
		return tick.trackingPaused and L["Tracking doesn't count here (Except in), but a Reveal still does"]
			or L["Shows while the minimap is up for herb, mineral or creature tracking, or a Reveal finds something"]
	elseif key == "quest" then
		if not (db.questRevealOnAccept or db.questRevealOnProgress or db.questRevealOnScenario) then
			return L["Quest progress: none of the page's Reveal settings is ticked"]
		end
		return L["Shows for a while when you accept a quest or move one on"]
	elseif key == "gamepad" then
		return L["Shows when you press a gamepad button"]
	elseif key == "roster" then
		if not (db.groupRevealYouStart or db.groupRevealYouJoin or db.groupRevealJoins or db.groupRevealLeaves) then
			return L["Group joins or leaves: nothing is ticked under the page's Reveal for"]
		end
		return L["Shows when someone joins or leaves your group"]
	elseif key == "cooldown" then
		local bar = ns.COOLDOWN_MEMBER_BAR and ns.COOLDOWN_MEMBER_BAR[row]
		local essential = db.cooldownWhileRecharging and (bar == nil or bar == "essential")
		local utility = db.cooldownUtilityWhileRecharging and (bar == nil or bar == "utility")
		if not (essential or utility) then
			return L["Cooldowns: stay up while a cooldown is recharging is off for this bar"]
		end
		local afterOnly = (not essential or db.cooldownAfterCombat) and (not utility or db.cooldownUtilityAfterCombat)
		if afterOnly and not tick.calm and not tick.fighting then
			return L["Shows while a cooldown recharges, but only just after a fight (Only after combat)"]
		end
		return L["Shows while a cooldown recharges"]
	end
	return TriggerLabel(key)
end

-- Whether an event can bring this row up at all (as Frames.lua's events loop has it).
local function TriggerFits(key, row)
	if key == "aura" and row == "buffcollapse" then return false end
	if (key == "tracking" or key == "ping") and ns.MinimapRevealHides and ns.MinimapRevealHides(row) then
		return false
	end
	if key == "gamepad" and not (ns.IsGamePadOn and ns.IsGamePadOn()) then return false end
	return true
end

-- Each event a Hover group with this row ticks: "on" the ones bringing it
-- up now, "off" the others, with what they wait for.
local function EventLines(row, n, out, which)
	if not (row and ns.GetHoverGroups) then return end
	local events, tick = n.events or NONE, n.tick or NONE
	local seen = {}
	for _, group in ipairs(ns.GetHoverGroups()) do
		local member = false
		for _, key in ipairs(not group.off and group.triggers and group.members or NONE) do
			if key == row then member = true break end
		end
		for _, trigger in ipairs(member and ns.HOVER_TRIGGERS or NONE) do
			local key = trigger.key
			if group.triggers[key] and TriggerFits(key, row) then
				-- (Idle: its Show in row says not here now.)
				local idle = n.groupOn ~= nil and n.groupOn[group] == false
				local bar = key == "cooldown" and ns.COOLDOWN_MEMBER_BAR and ns.COOLDOWN_MEMBER_BAR[row]
				local active = not idle and events[key] and (not bar or (tick.cooldownBarUp or NONE)[bar])
				local name = group.name or "?"
				-- (Chat's own, said already: Explain's typing and peeking lines.)
				local said = (key == "chat" or key == "whisper" or key == "typing") and (n.chatShowing or n.typingShown)
				if which == "on" and active and not said then
					Add(out, "on", L["%s (Hover group \"%s\")"]:format(TriggerNow(key, n), name), TRIGGER_PAGE[key],
						TriggerSetting(key, row, n))
					-- (What the minimap found, by name: the end of a line has room for no more.)
					local names = key == "tracking" and ns.MinimapRevealWhy and select(2, ns.MinimapRevealWhy(GetTime()))
					out[#out].short = names and L["%s nearby"]:format(names) or TriggerLabel(key)
				elseif which == "off" and not active and not seen[key] then
					seen[key] = true
					local text = idle and L["Hover group \"%s\" isn't working here (its Show in row)"]:format(name)
						.. ": " .. TriggerLabel(key)
						or L["%s (Hover group \"%s\")"]:format(TriggerWaits(key, n, row), name)
					Add(out, "off", text, idle and "Mouseover groups" or TRIGGER_PAGE[key],
						not idle and TriggerSetting(key, row, n) or nil)
				end
			end
		end
	end
end

-- The Advanced pages' settings that aren't events, doing something now:
-- which buffs a peek shows, Show just that quest.
local function AdvancedNow(entry, n, out)
	local db, tick = ns.db, n.tick or NONE
	local name, row = entry.name, n.row
	local auraOnly = tick.auraOnly and tick.auraOnly[row]
	if name == "BuffFrame" or name == "TemporaryEnchantFrame" then
		if tick.debuffsOnly and auraOnly and not n.hovered then
			Add(out, "block", L["A debuff peek brings up only your debuffs, not your buffs"], "Buffs/debuffs", "debuffPeek")
		elseif db.buffPeekOnlyNew and tick.buffPeekUp and auraOnly and not n.hovered and not n.fightingShown then
			Add(out, "on", L["Just the new one: only the buff you gained shows, the others stay faded"], "Buffs/debuffs",
				"buffPeekOnlyNew")
		end
	elseif name == "DebuffFrame" and tick.buffsOnly and auraOnly and not n.hovered then
		Add(out, "block", L["A buff peek brings up only your buffs, not your debuffs"], "Buffs/debuffs", "buffPeek")
	end
	if name == "ObjectiveTrackerFrame" and db.questRevealOnlyThat and (n.events or NONE).quest and not n.hovered
		and not n.fightingShown then
		Add(out, "on", L["Just that quest: only the quest that moved on shows, the rest stay faded"],
			"Quest tracker", "questRevealOnlyThat")
	end
	if name == "CinematicPersonalMana" and ns.PersonalManaRecent then
		local recent, seconds = ns.PersonalManaRecent()
		if seconds > 0 and not recent then
			Add(out, "block", L["Only after you use mana: it fades %d seconds after you last spent mana"]:format(seconds),
				"Personal Resources", "prdManaRecent")
		end
	end
	if entry.group == "minimap" and tick.revealOff and not n.hovered then
		Add(out, "block", L["Works in (Minimap page) leaves it down here: no reveal or ping brings it up"],
			"Minimap", "row:" .. ns.MINIMAP_REVEAL_ROW)
	end
end

-- The Advanced pages' keep-it-up settings that are ticked but not doing it now.
local function AdvancedWaiting(entry, n, out)
	local db, tick = ns.db, n.tick or NONE
	local group = entry.group
	if group == "minimap" and ns.PageOn("minimapKeepOpen") and not ns.AlwaysTickOn("minimap") then
		if db.minimapIndoors and not (IsIndoors and ns.Flag(IsIndoors())) then
			Add(out, "off", L["Keep open: indoors (you're outdoors)"], "Minimap", "minimapIndoors")
		end
		if db.minimapKeepQuest and not ns.HasTrackedQuest() then
			Add(out, "off", L["Keep open: tracking a quest (none tracked)"], "Minimap", "minimapKeepQuest")
		end
		if db.minimapKeepPrey and ns.isRetail and not ns.IsHuntingPrey(GetTime()) then
			Add(out, "off", L["Keep open: hunting your prey (you aren't)"], "Minimap", "minimapKeepPrey")
		end
	end
	if ns.PageOn("handleQuests") then
		if db.questTimerShow and not (tick.questTimerUp or tick.trackerTimerUp)
			and (group == "questtimer" or (group == "quests" and entry.frame == _G.ObjectiveTrackerFrame and ns.isRetail)) then
			Add(out, "off", L["Shows while a quest timer is running"], "Quest tracker", "questTimerShow")
		end
	end
	if entry.name == "PetFrame" and ns.Setting("petUnhappyShow") and not n.petUnhappyUp then
		Add(out, "off", L["Shows when your pet isn't happy"], "Hunter", "petUnhappyShow")
	end
end

-- A row's columns: on (doing it now), off (ticked, would show it elsewhere
-- or later) and block (keeping it hidden).
-- (always, anyFight, page: for a row that isn't a frame's, as ns.RowOnNow
-- takes them: a unit frame's part, whose Always is its own setting and whose
-- In combat counts in any fight, on the unit frame parts' rows.)
local ColumnsOf -- (below: the lines; Columns tags them with the row's id)
local function Columns(key, out, always, anyFight, page)
	local first = #out + 1
	ColumnsOf(key, out, always, anyFight, page)
	-- (Each line's link: its Show in row, by id, unless it names a setting of its own.)
	for i = first, #out do
		if not out[i].setting and type(key) == "string" then out[i].setting = "row:" .. key end
	end
end
function ColumnsOf(key, out, always, anyFight, page)
	page = page or FramePage(key)
	-- (The Calm Timer after a fight counts as the fight still.)
	local calm = ns.InCalm()
	local fighting = Fighting() or calm
	local facts = ns.RuleFacts(fighting)
	local text = ns.db.frameRules and ns.db.frameRules[key]
	if ns.SpellbookRowUp and ns.SpellbookRowUp(key, fighting) then
		Add(out, "on", L["The spellbook or macros window is open (Show while the spellbook is open)"], page)
	end
	if ns.RuleTest(key) then
		local on = ns.RuleShows(key, facts)
		Add(out, on and "on" or "block", L["Rule: %s (the rule decides, not the ticks)"]:format(ColorRule(text, facts)), page)
		return
	end
	local stays = anyFight or ns.StaysInCombat()
	local found = false
	if always == nil then always = ns.IsCineShowOn(key) end
	if always then
		Add(out, "on", L["Always is ticked"], page, nil, L["Always"], 0)
		found = true
	end
	local place = ns.GetPlaceType()
	local here = (place == "pvp" and "bgShow") or ((place == "dungeon" or place == "raid") and "instanceShow")
		or (place == "city" and "cityShow") or "worldShow"
	local grouped = ns.InGroup()
	for _, column in ipairs(ns.PLACE_SHOW) do
		if ns.IsPlaceShowOn(column.list, key) then
			local now = column.list == here or (column.list == "groupShow" and grouped)
			Add(out, now and "on" or "off", (now and L["%s is ticked, and you're there"]
				or L["%s is ticked (not where you are now)"]):format(column.label), page, nil,
				Word(PLACE_WORD[column.list]) or column.label, PLACE_AT[column.list] or 8)
			found = true
		end
	end
	local hasTarget = ns.HasTarget()
	local enemy = hasTarget and ns.IsEnemyUnit("target") and not ns.Flag(UnitIsDeadOrGhost("target"))
	if ns.IsCombatShowOn(key) then
		local now = fighting and stays
		Add(out, now and "on" or "off", (now and calm and L["In combat is ticked, and the Calm Timer after the fight is running"])
			or (now and L["In combat is ticked, and you're fighting"])
			or (fighting and L["In combat is ticked, but CineMode doesn't stay on in fights"])
			or L["In combat is ticked: it shows when a fight starts, until the Calm Timer after it runs out"], page, nil,
			Word("combat"), 1)
		found = true
	end
	if ns.IsEnemyShowOn(key) then
		local now = not fighting and enemy
		Add(out, now and "on" or "off", now and L["Tar enemy is ticked, and you target an enemy"]
			or L["Tar enemy is ticked: it shows when you target an enemy"], page, nil, Word("enemy"), 2)
		found = true
	end
	if ns.IsFriendlyShowOn(key) then
		local now = not fighting and hasTarget and not enemy
		Add(out, now and "on" or "off", now and L["Tar friendly is ticked, and you target a friend"]
			or L["Tar friendly is ticked: it shows when you target a friend"], page, nil, Word("friendly"), 3)
		found = true
	end
	if fighting and not calm and ns.FightHold(key) and not always then
		Add(out, "block", L["Held back at the fight's start while you're at rest (Wait at pull)"],
			"Personal Resources", "fightWaitPull")
	end
	if not found then
		Add(out, "off", L["Nothing is ticked on its row: tick Always to keep it up"], page)
	end
end

-- The last tooltip (Effects.lua notes each decision in ns.lastTooltipWhy):
-- a hidden tooltip can't be pointed at, so Inspect's bar has a button for it.
local TOOLTIP_KEY = "tooltip:All"
local tooltipStandIn = { tooltip = true, name = "GameTooltip" }
local KIND_LABEL = { tipquest = "Quest objective", tipgather = "Gatherable", tipenemy = "Enemy",
	tipfriendly = "Friendly", tipother = "Anything else" }

local function ExplainTooltip()
	local out, last = {}, ns.lastTooltipWhy
	local title = L["Tooltip"]
	if not last then
		Add(out, "off", L["No tooltip yet this session: point at something, then look again"], "Tooltips")
		return title, "unknown", out, TOOLTIP_KEY
	end
	if type(last.name) == "string" and not (issecretvalue and issecretvalue(last.name)) then
		title = L["Tooltip: %s"]:format(last.name)
	end
	local status = last.hide and "hidden" or "shown"
	if not last.handled then
		Add(out, "on", L["The Tooltips page is off, so Cinematic leaves tooltips alone"], "Tooltips")
	elseif not last.cinematic then
		Add(out, "on", L["CineMode was off, so tooltips show as usual"], "CineMode")
	elseif last.why == "listed" then
		Add(out, "block", L["On the Filtered tooltips list: never shown in CineMode"], "Tooltips")
	elseif last.why == "until still" then
		Add(out, "block", L["Hide until the mouse is still: the mouse hadn't been still long enough"], "Tooltips")
	else
		local kinds = {}
		for word in pairs(last.kinds or NONE) do kinds[#kinds + 1] = L[KIND_LABEL[word] or word] end
		table.sort(kinds)
		local kindText = table.concat(kinds, ", ")
		if kindText == "" then
			-- (Not looked at by kind: a minimap blip's tooltip always shows.)
			Add(out, "on", L["A minimap blip's tooltip, which always shows"], "Tooltips")
		else
			Add(out, last.hide and "block" or "on", (last.hide and L["The Tooltips row was off then for: %s"]
				or L["The Tooltips row was on then for: %s"]):format(kindText), "Tooltips")
		end
		local text = ns.db.frameRules and ns.db.frameRules[TOOLTIP_KEY]
		if ns.RuleTest(TOOLTIP_KEY) then
			-- (Read now, with that tooltip's kinds: the rest may have changed since.)
			ns.tooltipKinds = last.kinds
			local facts = ns.RuleFactsNow()
			ns.tooltipKinds = nil
			Add(out, "off", L["Its rule, as things are now: %s"]:format(ColorRule(text, facts)), "Tooltips")
		elseif ns.db.tooltipAlways then
			Add(out, "off", L["Always is ticked on the Tooltips row"], "Tooltips")
		end
	end
	return title, status, out, TOOLTIP_KEY
end

-- Cinematic's own frames (the quest talk bubble, speech from behind you,
-- Chat Cam's subtitles...): their code shows them, not UpdateFrames, so each
-- tells Inspect what it is with ns.WhyRegister(frame, title, page, reasons).
-- reasons: the lines for the card (shown: why it's up), each a string.
local own = setmetatable({}, { __mode = "k" })
function ns.WhyRegister(frame, title, page, reasons)
	if frame then
		own[frame] = { frame = frame, own = true, name = title, page = page, reasons = reasons }
	end
end

-- Its size, when it's on screen under the cursor (a frame or a text).
local function OwnArea(frame)
	if not (ns.Flag(frame:IsVisible()) and ns.Flag(frame:IsMouseOver())) then return end
	local parent = frame:GetParent()
	local alpha = frame.GetEffectiveAlpha and frame:GetEffectiveAlpha()
		or frame:GetAlpha() * (parent and parent:GetEffectiveAlpha() or 1)
	local width, height = frame:GetSize()
	if Plain(alpha) and alpha > 0.05 and Plain(width) and Plain(height) and width * height > 0
		and width * height < UIParent:GetWidth() * UIParent:GetHeight() / 2 then
		return width * height
	end
end

-- Ours made in files loaded before this one, or kept in a field of a frame:
-- found by name when Inspect looks (path: a global, then fields), with the
-- card's title, page and reasons (looked up then, for the language).
local NAMED = {
	{ { "CinematicLetterbox", "top" }, "Letterbox", "Letterbox",
		"The letterbox: black bars at the top and bottom of the screen while CineMode is on" },
	{ { "CinematicLetterbox", "bottom" }, "Letterbox", "Letterbox",
		"The letterbox: black bars at the top and bottom of the screen while CineMode is on" },
	{ { "CinematicMinimapButton" }, "Minimap button", "Cinematic",
		"Cinematic's minimap button: click it for its menu. Show minimap button turns it off" },
	{ { "CinematicSitButton" }, "Campfire fire button", "Emote Vision",
		"The campfire card's fire button: you're pointing at a campfire and standing still. Click it to sit down" },
	{ { "CinematicQuestItemButton" }, "Quest item button", "Quest Vision",
		"The quest item button: the item your nearest tracked quest gives you to use" },
}
for _, part in ipairs({ "text", "sub", "meta", "icon" }) do
	NAMED[#NAMED + 1] = { { "CinematicCard", "cue", part }, "Card", "Card Vision",
		"A card from the Card Vision page, as one of its events happens: a fight, a boss, a zone, your death..." }
end
local function RegisterNamed()
	for _, named in ipairs(NAMED) do
		local object = _G[named[1][1]]
		for i = 2, #named[1] do
			object = type(object) == "table" and object[named[1][i]] or nil
		end
		if type(object) == "table" and object.IsMouseOver and not own[object] then
			ns.WhyRegister(object, L[named[2]], named[3], { L[named[4]] })
		end
	end
end

-- The smallest of them under the cursor and on screen, or nil.
local function OwnFrameUnderCursor()
	RegisterNamed()
	local best, bestArea
	for frame, info in pairs(own) do
		local ok, area = pcall(OwnArea, frame)
		if ok and area and (not bestArea or area < bestArea) then
			best, bestArea = info, area
		end
	end
	return best
end

-- The unit under the cursor (its nameplate, its name or its body), as an entry. Nothing on a nameplate
-- can be measured (rule all.plate.position-unreadable), so the game's own mouseover unit says which it is:
-- Inspect's layer lets the mouse's motion through where no frame is under it. The plate and its unit are
-- kept, for the card once the mouse has left; with no plate, what was true as you pointed at it.
local lastUnit -- the one pointed at last
local function UnitUnderCursor()
	if not (ns.PlateUnitWhy and ns.Flag(UnitExists("mouseover"))) then return end
	local plate
	if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
		local ok, found = pcall(C_NamePlate.GetNamePlateForUnit, "mouseover")
		plate = ok and found or nil
	end
	local token = plate and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)) or nil
	local guid = UnitGUID("mouseover")
	if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then guid = nil end
	local entry = lastUnit
	local same = entry and not entry.gone and entry.plate == plate and entry.token == token and entry.guid == guid
		and (plate or guid)
	if not same then
		entry = { unit = true, plate = plate, token = token, guid = guid }
		if not plate then entry.title, entry.status, entry.reasons = ns.PlateUnitWhy("mouseover") end
		lastUnit = entry
	end
	return entry
end

local function ExplainUnit(entry)
	if entry.plate and not entry.gone then
		entry.title, entry.status, entry.reasons = ns.PlateUnitWhy(entry.token, entry.plate)
	end
	return entry.title or "?", entry.status or "unknown", entry.reasons or NONE, "page:Nameplates"
end

local function ExplainOwn(entry)
	local out = {}
	-- (reasons: a list, or a function giving one, called with the frame.)
	local reasons = entry.reasons
	if type(reasons) == "function" then reasons = reasons(entry.frame) end
	for _, text in ipairs(reasons or NONE) do
		Add(out, "on", text, entry.page)
	end
	return entry.name, "shown", out, "page:" .. entry.page
end

-- Heal Vision fading a party or raid member's frame, or a part of it (the
-- target outline too), on top of CineMode (Visions/HealVisionFrames.lua's
-- ns.HealVisionWhy): its line, and the status as it really is (a player,
-- 2026-12-11: Inspect said nothing of it on a member it had hidden). The
-- status only ever goes down from CineMode's: Heal Vision fades, never shows.
-- (Each line a literal L[...] for Tools/translations.py, looked up as it's
-- said (the language is picked after this file loads). Faded or not by the
-- opacity it gives, not the rule: a slider at 100% fades nothing; release
-- audit, 2026-12-11.)
local function HealVisionWhy(entry, out, status)
	if not ns.HealVisionWhy then return status end
	local rule, alpha, held = ns.HealVisionWhy(entry.frame)
	if not rule then return status end
	local page = "Heal Vision"
	if held then
		Add(out, "off", L["Heal Vision leaves it to CineMode while CineMode fades it"], page)
		return status
	end
	local faded = alpha ~= nil and alpha < 1
	local state = faded and "block" or "on"
	if rule == "target" then
		Add(out, "on", L["Heal Vision shows it: it's your target"], page)
	elseif rule == "you" then
		Add(out, "on", L["Heal Vision shows it: it's you"], page)
	elseif rule == "shown" then
		Add(out, "on", L["Heal Vision keeps it up: a tank"], page)
	elseif rule == "all" then
		Add(out, "on", L["Heal Vision shows everyone while the mouse is on the group's frames"], page)
	elseif rule == "offline" then
		Add(out, state, faded and L["Heal Vision fades it: they're offline (Offline opacity)"]
			or L["Heal Vision leaves it up: they're offline (Offline opacity at 100%)"], page)
	elseif rule == "dead" then
		Add(out, state, faded and L["Heal Vision fades it: they're dead (Dead opacity)"]
			or L["Heal Vision leaves it up: they're dead (Dead opacity at 100%)"], page)
	elseif rule == "far" then
		Add(out, state, faded and L["Heal Vision fades it: they're far away (Far away opacity)"]
			or L["Heal Vision leaves it up: they're far away (Far away opacity at 100%)"], page)
	elseif alpha == nil then
		-- luacheck: push ignore 631
		Add(out, "on", L["Heal Vision shows it while they're hurt, hides it at full health (the game won't say their health now)"], page)
		-- luacheck: pop
	elseif alpha >= 1 then
		Add(out, "on", L["Heal Vision shows it: they're hurt"], page)
	else
		Add(out, "block", L["Heal Vision hides it: they're at full health"], page)
	end
	if alpha == nil then
		if rule == "health" and status == "shown" then return "game" end
	elseif alpha <= 0 then
		return "hidden"
	elseif alpha < 1 and status == "shown" then
		return "partly"
	end
	return status
end

-- Title, status ("shown", "hidden", "partly", "game" (its opacity set by the
-- game's health or power curve, unreadable), "unmanaged" or "unknown"),
-- what decides it.
local Explain
-- (Tests: Inspect's card for an entry, as it would read now. Dev/HealAurasTest.lua.)
function ns.WhyExplainForTest(entry) return Explain(entry) end
function Explain(entry)
	if entry.tooltip then
		return ExplainTooltip()
	elseif entry.own then
		return ExplainOwn(entry)
	elseif entry.unit then
		return ExplainUnit(entry)
	end
	-- (Another addon's frame Cinematic doesn't fade: see AddonFrameUnderCursor.)
	if entry.unmanaged then
		local out, name = {}, entry.name
		-- (Another addon's own version of a Cinematic feature: its Addon Conflicts pick.)
		local conflict = ns.ConflictOfFrame and ns.ConflictOfFrame(entry.frame)
		if conflict then
			local pick, picked = ns.ConflictPick(conflict)
			Add(out, pick == "ours" and "block" or "on", L["%s's own %s: Addon Conflicts has %s%s"]:format(
				conflict.addon, L[conflict.label], ns.ConflictPickLabel(pick), picked and "" or L[" (not picked yet)"]),
				"Addon Conflicts")
			if pick == "theirs" then
				Add(out, "off", L["Cinematic's version stands aside while it's on. Pick Ours to play Cinematic's instead"],
					"Addon Conflicts")
			end
		end
		if ns.db.ignoredFrames[name] then
			Add(out, "on", L["You set it to always show (Custom frames, Addons > More > All frames)"], "Advanced Frames")
		else
			Add(out, "on", L["%s isn't a supported addon, so Cinematic leaves its frames as they are"]
				:format(entry.unmanaged), "Advanced Frames")
			Add(out, "off", L["/cine add %s fades it in CineMode, or add it on Addons > Find frames"]:format(name),
				"Advanced Frames")
		end
		return name, "unmanaged", out, "extra:" .. name
	end
	local item = RowItem(entry)
	local key = item and item.key or (ns.HoverRowFor and ns.HoverRowFor(entry)) or entry.group
	local title = item and item.label or RowLabel(key) or entry.name or "?"
	local out = {}
	local n = notes[entry]
	local age = n and GetTime() - n.at
	-- (At rest the frames pass runs only when something changes, 5 s apart at
	-- most (Core.lua's framesPass.SAFE): a note half a second old asks for a
	-- pass at once, so the one read next is fresh. Only while a row or frame
	-- is being explained: ~2 passes a second while the Why window is open.)
	if not age or age >= NOTE_REFRESH then
		ns.framesWake = ns.framesWake or "why look"
		if ns.WakeTick then ns.WakeTick("why look") end
	end
	n = age and age < NOTE_FRESH and n
	-- (The game's own personal resource display switched off: Cinematic
	-- leaves its bars out till it's back, Frames.lua.)
	local tick = ns.whyTick
	-- (Another addon's bars on those rows still fade then: ns.PersonalAddonBar.)
	if not n and tick and tick.displayOff and (entry.group == "prd" or entry.group == "prdpower"
		or entry.group == "prdmana") and not (ns.PersonalAddonBar and ns.PersonalAddonBar(entry.name)) then
		Add(out, "on", L["The game's Personal Resource Display is switched off in its options, so Cinematic " ..
			"leaves these bars as the game has them"], "Personal Resources")
		return title, "unknown", out, key
	end
	if not n then
		-- (The frames resting, no row able to fade one (Core.lua's framesRest):
		-- no pass to note it. Else the pass asked above is a tick away.)
		if ns.framesRested then
			Add(out, "off", L["Cinematic isn't fading frames right now (it's off or paused)"], "CineMode")
		else
			Add(out, "off", L["Checking..."], "CineMode")
		end
		-- (Heal Vision fades without CineMode: said here too.)
		return title, HealVisionWhy(entry, out, "unknown"), out, key
	end
	local status = n.target >= 1 and "shown" or n.target > 0 and "partly" or "hidden"
	-- (Faded out by us, but under a Show below share the game won't say: the
	-- game's curve sets its opacity, which addons can't read (Frames.lua's
	-- manaSecret): up as far as that says, from none at a full share to all of
	-- it, so "set by the game", not HIDDEN (a player's report 2026-11-19, the
	-- player frame up while Inspect said HIDDEN) or partly (none at full).
	local secret = status == "hidden" and n.cinematic and entry.manaSecret
	if secret then status = "game" end
	-- (Shown or hidden by its row's key, in CineMode or out: Frames.lua's ns.FrameForced.)
	local forced = ns.FrameForced and ns.FrameForced(entry)
	local forcedBy = forced and ns.FrameForcedBy and ns.FrameForcedBy(entry)
	if forced and forcedBy then
		Add(out, forced == "hide" and "block" or "on", (forced == "hide"
			and L["Hidden by the key group %s (Keybinds page): press its key again to bring it back"]
			or L["Shown by the key group %s (Keybinds page): press its key again to hide it"]):format(forcedBy),
			"Keybinds")
	elseif forced == "hide" then
		Add(out, "block", L["Hidden by its key (Keybinds page): press the key again to bring it back"],
			"Keybinds")
	elseif forced == "show" then
		Add(out, "on", L["Shown by its key (Keybinds page): press the key again to hide it"], "Keybinds")
	end
	if not n.cinematic then
		if forced then return title, status, out, key end
		Add(out, "on", L["CineMode is off, so nothing fades"], "CineMode")
		-- (Why it's off, in a player's words: Core.lua.)
		if not ns.lastCinematic and ns.CineOffReason then
			local text, page = ns.CineOffReason()
			Add(out, "on", text, page)
		end
		status = HealVisionWhy(entry, out, status)
		return title, status, out, key
	end
	-- What's keeping it hidden, over anything else.
	if ns.EditModeActive and ns.EditModeActive() then
		Add(out, "on", L["Edit Mode is open: every frame is shown so you can place it"])
	elseif ns.layoutFadeUntil then
		Add(out, "block", L["Fading out for a layout change"])
	elseif ns.previewRows then
		Add(out, ns.previewRows[n.row] and "on" or "block", L["A profile preview shows just its own frames"])
	elseif ns.fadeDemo then
		Add(out, "block", L["The welcome window's Fading UI demo is playing"])
	end
	if n.immersive and not n.typingShown then
		Add(out, "block", L["Chat Cam's Ultra immersive hides the whole UI in a conversation"], "Cameras")
	end
	if n.deathFade and not n.deathKept and not n.hovered then
		Add(out, "block", L["The death camera fades everything while you're dead"])
	elseif n.deathFade and n.deathKept then
		Add(out, "on", L["Its group is kept up through the death camera"])
	end
	if n.follows and not n.followsUp then
		Add(out, "block", L["It goes with the %s row, which is hidden"]:format(RowLabel(n.follows)), FramePage(n.follows), "row:" .. n.follows)
		out[#out].short = L["Goes with %s"]:format(RowLabel(n.follows))
	end
	if entry.group == "swing" and ns.IsSwingBarUnused and ns.IsSwingBarUnused(entry.name) then
		Add(out, "block", L["This swing bar isn't in use"], "Swing timer")
		out[#out].short = L["Not in use"]
	end
	-- What's bringing it up.
	if secret then
		local share = math.floor((secret.share or 0) * 100 + 0.5)
		if secret.health and share >= 100 then -- (Not full's curve, just short of full)
			Add(out, "on", L["The game sets its opacity by your health (up while it isn't full): addons can't " ..
				"read your health right now"], "Personal Resources")
			out[#out].short = L["Health not full"]
		else
			Add(out, "on", (secret.health and L["The game sets its opacity by your health (up under %d%%): " ..
				"addons can't read your health right now"] or L["The game sets its opacity by your power (up " ..
				"under %d%%): addons can't read your power right now"]):format(share), "Personal Resources")
			out[#out].short = (secret.health and L["Health under %d%%"] or L["Power under %d%%"]):format(share)
		end
	end
	if n.hovered then
		Add(out, "on", L["The mouse is on it, or on a frame in its Hover group"], "Mouseover groups")
		out[#out].short = L["Mouse over it"]
	end
	if n.typingShown then
		Add(out, "on", L["You're typing in chat"], "Chat")
	elseif n.chatShowing then
		Add(out, "on", L["A chat message is peeking"], "Chat")
	end
	if n.tracking then
		local before = #out
		if entry.group == "minimap" then
			-- (Only while the row has no rule, as Frames.lua reads it: ns.AlwaysTickOn.)
			if ns.AlwaysTickOn("minimap") then
				Add(out, "on", L["Keep open: always"], "Minimap", "alwaysShowMinimap")
			end
			if n.keepIndoors then
				if ns.db.minimapIndoors and IsIndoors and ns.Flag(IsIndoors()) then
					Add(out, "on", L["Keep open: indoors, and you're inside"], "Minimap", "minimapIndoors")
				end
				-- (As Frames.lua works it out: the quest one only a while after progress.)
				local questFor = ns.db.minimapKeepQuestFor or 0
				if ns.db.minimapKeepQuest and ns.HasTrackedQuest()
					and (questFor <= 0 or GetTime() - (ns.questActivityAt or 0) < questFor * 60) then
					Add(out, "on", questFor > 0 and L["Keep open: a tracked quest, for a while after progress on it"]
						or L["Keep open: a tracked quest"], "Minimap", "minimapKeepQuest")
				end
				if ns.db.minimapKeepPrey and ns.IsHuntingPrey(GetTime()) then
					Add(out, "on", L["Keep open: hunting your prey"], "Minimap", "minimapKeepPrey")
				end
				local onTaxi = ns.Flag(ns.OnTaxi()) -- (zones you picked: never on flight paths, Frames.lua)
				if not onTaxi and ns.IsMinimapKeptInZone() then
					Add(out, "on", L["Keep open: in this zone"], "Minimap")
				end
			end
		elseif entry.group == "waypoint" and ns.AlwaysTickOn("waypoint") then
			Add(out, "on", L["Always show the waypoint is on"], nil, "alwaysShowWaypoint")
		elseif entry.group == "questtimer" and n.questTimerUp then
			Add(out, "on", L["A quest timer is running"], "Quest tracker", "questTimerShow")
		elseif entry.name == "PetFrame" and n.petUnhappyUp then
			Add(out, "on", L["Your pet is unhappy"], "Hunter", "petUnhappyShow")
		end
		-- (Another addon's own state: Frames.lua's ns.KEEP_UP.)
		local keep = entry.name and ns.KEEP_UP[entry.name]
		if keep then
			local why, page, key = keep()
			if why then Add(out, "on", why, page, key) end
		end
		if n.tick.trackerTimerUp and entry.group == "quests" and entry.frame == _G.ObjectiveTrackerFrame then
			Add(out, "on", L["A timer in the objective tracker is running (Show timers in the objective tracker)"], "Quest tracker",
				"questTimerShow")
		end
		if n.tick.flashTestUp and ns.COOLDOWN_BAR_GROUPS and ns.COOLDOWN_BAR_GROUPS[entry.name] then
			Add(out, "on", L["The Cooldown Manager page's Flash Test is playing"], "Cooldown Manager")
		end
		-- (The Advanced pages' events, by the Hover groups that tick them.)
		EventLines(n.row, n, out, "on")
		for _, trigger in ipairs(n.triggers) do
			if trigger.key == "tracking" then
				MinimapTrackingWhy(out)
				break
			end
		end
		if #out == before then
			Add(out, "on", L["Kept up by a setting Inspect can't name yet"])
		end
	end
	-- (Health & Resources page: your frames kept up after a fight or on
	-- low mana; what it has ticked that isn't keeping them up now, below.)
	local yours = {}
	local setting = ns.PORTRAIT_FRAMES and ns.PORTRAIT_FRAMES[entry.name]
	if (setting or ns.PET_FRAMES and ns.PET_FRAMES[entry.name]) and ns.YourFrameWhy then
		ns.YourFrameWhy(setting, entry, n.tick.portraitAllowed, n.tick.fighting, function(state, text, settingKey)
			yours[#yours + 1] = { state = state, text = text, page = "Personal Resources", setting = settingKey }
		end)
	end
	for _, reason in ipairs(yours) do
		if reason.state ~= "off" then out[#out + 1] = reason end
	end
	if n.fightingShown and not n.listShown and #yours == 0 then
		Add(out, "on", L["Your frame stays up while you recover"], "Personal Resources")
	end
	AdvancedNow(entry, n, out)
	if status == "partly" and not secret and not n.listShown and not n.tracking and not n.hovered then
		Add(out, "on", L["Vitals Vision shows it as far as your health says"], "Vitals Vision")
	end
	-- The row's columns: the ones doing it now, then the ones that would.
	local columns = {}
	Columns(key, columns)
	for _, reason in ipairs(columns) do
		if reason.state ~= "off" then out[#out + 1] = reason end
	end
	if status == "hidden" and ns.db.mouseover then
		Add(out, "off", L["Put the mouse on it"], "Mouseover groups", nil, L["Mouse over it"], 9)
	end
	for _, reason in ipairs(columns) do
		if reason.state == "off" then out[#out + 1] = reason end
	end
	-- (The Advanced pages' events and settings that would bring it up, and why they aren't now.)
	EventLines(n.row, n, out, "off")
	for _, reason in ipairs(yours) do
		if reason.state == "off" then out[#out + 1] = reason end
	end
	AdvancedWaiting(entry, n, out)
	status = HealVisionWhy(entry, out, status)
	-- Hidden with nothing above doing it: CineMode itself is, as nothing ticked applies.
	if status == "hidden" then
		local doing = false
		for _, reason in ipairs(out) do
			if reason.state ~= "off" then doing = true break end
		end
		if not doing then
			table.insert(out, 1, { state = "block", page = FramePage(key), setting = "row:" .. tostring(key), plain = true,
				text = L["CineMode hides it: nothing ticked on its row applies right now"] })
		end
	end
	-- Its parts that ignore its opacity (another addon detached them, FlareUI's
	-- gryphons say): faded with it by FadeDetached.lua, or still drawn.
	local caught = ns.DetachedFor and ns.DetachedFor(entry.frame) or {}
	if #caught > 0 then
		local names, whos, drawn, seenWho = {}, {}, {}, {}
		for _, part in ipairs(caught) do
			names[#names + 1] = part.name
			if part.drawn then drawn[#drawn + 1] = part.name end
			local who = part.by or L["the game or an addon"]
			if not seenWho[who] then seenWho[who] = true whos[#whos + 1] = who end
		end
		if #drawn > 0 then
			Add(out, "block", L["Still drawn while it's hidden: %s ignores its opacity (set by %s)"]:format(
				table.concat(drawn, ", "), table.concat(whos, ", ")), FramePage(key))
		else
			Add(out, "on", L["Faded with it: %s ignores its opacity (set by %s)"]:format(
				table.concat(names, ", "), table.concat(whos, ", ")), FramePage(key))
		end
	end
	return title, status, out, key
end

-- Inspect mode: a see-through layer over the screen that takes the clicks,
-- a gold box on the frame under the cursor, and the card for the one picked.
local overlay, box, card
local picked
-- (Looked up each time: the language is picked after this file loads.)
local function StatusText(status)
	return status == "shown" and GREEN .. L["SHOWING"] .. "|r" or status == "hidden" and "|cfff2a3a3" .. L["HIDDEN"] .. "|r"
		or status == "partly" and GOLD .. L["PARTLY SHOWN"] .. "|r"
		or status == "game" and GOLD .. L["SET BY THE GAME"] .. "|r"
		or status == "unmanaged" and GREY .. L["NOT FADED"] .. "|r" or GREY .. "?|r"
end

-- Where an entry is on the screen, in screen pixels (left, bottom, width,
-- height), or nil. Faded ones too: a shrunk or parked one by its spot.
local function EntryRect(entry)
	if entry.unit then -- (where the cursor was: its plate can't be measured)
		if entry.x then return entry.x - 14, entry.y - 14, 28, 28 end
		return
	end
	if entry.shrunk or entry.parkedFullSize then
		local rect, scale = entry.savedRect, entry.savedEffectiveScale or 1
		if rect and Plain(rect[1]) then
			return rect[1] * scale, rect[2] * scale, rect[3] * scale, rect[4] * scale
		end
		return
	end
	-- (These two rows' frames are stand-ins with no size: their bars' place.)
	if entry.name == "CinematicPersonalPower" then return select(2, ns.PersonalPowerPlace()) end
	local frame = entry.name == "CinematicPersonalMana" and ns.PersonalManaBar and ns.PersonalManaBar() or entry.frame
	if not frame or not ns.Reachable(frame) or not ns.Flag(frame:IsVisible()) then
		return
	end
	local left, bottom, width, height = frame:GetRect()
	local scale = frame:GetEffectiveScale()
	if Plain(left) and Plain(bottom) and Plain(width) and Plain(height) and Plain(scale) then
		return left * scale, bottom * scale, width * scale, height * scale
	end
end

-- The smallest frame under the cursor: the most particular one. None over half the screen, as for the other
-- two kinds: the game's Countdown (TimerTracker) covers all of it, empty, and took every unit's place.
local function EntryUnderCursor()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	local most = UIParent:GetWidth() * UIParent:GetHeight() * scale * scale / 2
	local best, bestArea
	for _, entry in ipairs(ns.managed or NONE) do
		local ok, left, bottom, width, height = pcall(EntryRect, entry)
		if ok and left and width * height > 4 and width * height <= most and x >= left and x <= left + width and y >= bottom
			and y <= bottom + height and (not bestArea or width * height < bestArea) then
			best, bestArea = entry, width * height
		end
	end
	return best
end

-- Another addon's named frame under the cursor that Cinematic doesn't fade
-- (the smallest: a top-level one, or one just inside a big holder), as a
-- stand-in entry kept per frame, or nil. Not the game's, not this addon's.
local standIns = setmetatable({}, { __mode = "k" })
local function AddonFrameUnderCursor()
	local managed = {}
	for _, entry in ipairs(ns.managed or NONE) do managed[entry.frame] = true end
	local uiScale = UIParent:GetEffectiveScale()
	local screen = UIParent:GetWidth() * UIParent:GetHeight()
	local best, bestArea, bestSource
	local function Consider(frame, depth)
		if not ns.Reachable(frame) or managed[frame] or not ns.Flag(frame:IsVisible())
			or not ns.Flag(frame:IsMouseOver()) then
			return
		end
		local width, height = frame:GetSize()
		local scale = frame:GetEffectiveScale() / uiScale
		if not (Plain(width) and Plain(height) and Plain(scale)) then return end
		local area = width * height * scale * scale
		local name = frame:GetName()
		-- (A holder as big as half the screen, or unnamed: what's just inside it.)
		if not name or area > screen / 2 then
			if depth == 0 then
				for _, child in ipairs({ frame:GetChildren() }) do Consider(child, 1) end
			end
			return
		end
		local alpha = frame:GetEffectiveAlpha()
		if area <= 0 or not Plain(alpha) or alpha < 0.05 or (bestArea and area >= bestArea) then return end
		local ok, secure, source = pcall(issecurevariable, name)
		if ok and not secure and source ~= ADDON_NAME then
			best, bestArea, bestSource = frame, area, source
		end
	end
	for _, frame in ipairs({ UIParent:GetChildren() }) do Consider(frame, 0) end
	if not best then return end
	local standIn = standIns[best]
	if not standIn then
		standIn = { frame = best, name = best:GetName() }
		standIns[best] = standIn
	end
	standIn.unmanaged = type(bestSource) == "string" and bestSource or L["An addon"]
	return standIn
end

local MakeBox -- (below)
local function HideBox(frame)
	frame:Hide()
	if frame.overPlate then frame.overPlate:Hide() end
end
-- Gives the box it showed, or false. (Over a nameplate: a box of its own, anchored to the plate. A frame
-- anchored there can't be measured any more, so the other stays free of it.)
local function PlaceOver(frame, entry)
	if entry.gone then
		HideBox(frame)
		return false
	end
	if entry.unit and entry.plate and not entry.gone then
		frame:Hide()
		local over = frame.overPlate
		if not over then
			over = MakeBox()
			frame.overPlate = over
			if frame.noLabel then over.back:Hide() end
		end
		if over.plate ~= entry.plate then
			over:ClearAllPoints()
			over:SetAllPoints(entry.plate)
			over.plate = entry.plate
		end
		over:Show()
		return over
	end
	if frame.overPlate then frame.overPlate:Hide() end
	local ok, left, bottom, width, height = pcall(EntryRect, entry)
	if not (ok and left) then
		frame:Hide()
		return false
	end
	local scale = UIParent:GetEffectiveScale()
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left / scale, bottom / scale)
	frame:SetSize(math.max(1, width / scale), math.max(1, height / scale))
	frame:Show()
	return frame
end

local function Edge(frame, r, g, b, a)
	local texture = frame:CreateTexture(nil, "OVERLAY")
	texture:SetColorTexture(r, g, b, a)
	return texture
end

function MakeBox()
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:SetFrameLevel(50)
	local fill = frame:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	fill:SetColorTexture(1, 0.82, 0, 0.12)
	local top, bottom, left, right = Edge(frame, 1, 0.82, 0, 0.9), Edge(frame, 1, 0.82, 0, 0.9),
		Edge(frame, 1, 0.82, 0, 0.9), Edge(frame, 1, 0.82, 0, 0.9)
	top:SetPoint("TOPLEFT") top:SetPoint("TOPRIGHT") top:SetHeight(2)
	bottom:SetPoint("BOTTOMLEFT") bottom:SetPoint("BOTTOMRIGHT") bottom:SetHeight(2)
	left:SetPoint("TOPLEFT") left:SetPoint("BOTTOMLEFT") left:SetWidth(2)
	right:SetPoint("TOPRIGHT") right:SetPoint("BOTTOMRIGHT") right:SetWidth(2)
	local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 4)
	local back = frame:CreateTexture(nil, "BORDER")
	back:SetColorTexture(0, 0, 0, 0.7)
	back:SetPoint("TOPLEFT", label, -4, 3)
	back:SetPoint("BOTTOMRIGHT", label, 4, -3)
	frame.label, frame.back = label, back
	return frame
end

local CARD_INNER, LEAD_TALL = 320, 44 -- (a main reason taller than that, about two lines, says its short form)
local CARD_REST = 2 -- (other reasons that aren't a word: more of them wait behind "N more", as in the Why window)
local CARD_GRAY = { 0.565, 0.565, 0.585 }
local DOT_UP, DOT_STOP, DOT_DOWN = { 0.21, 0.82, 0.3 }, { 1, 0.42, 0.35 }, { 0.33, 0.33, 0.36 }
local DOT_PART = { 1, 0.82, 0 }
local STATE_DOT = { shown = DOT_UP, partly = DOT_PART, game = DOT_PART, unmanaged = DOT_PART }
local Stop, Refresh -- (below)

-- (setting: the id of what the line is about, its row or a setting: its page opened there, glowing. In a
-- fight, or with none found, the page alone: ns.OpenOptionsAt.)
local function OpenPage(page, setting)
	Stop()
	if setting and ns.OpenOptionsAt then ns.OpenOptionsAt(page, nil, setting) else ns.OpenOptions(page) end
end

-- Stopped by hand (right-click, Escape, the card's close button): back to the
-- Why window, when Inspect was started from it (WhyPanel.lua).
local function StopByHand()
	local back = ns.whyBackToWindow
	Stop()
	if back and ns.ShowWhyWindow then ns.ShowWhyWindow() end
end

local function ReasonLine(index)
	local line = card.lines[index]
	if line then return line end
	local D, lead = ns.whyDraw, index == 1
	line = CreateFrame("Button", nil, lead and card or card.box)
	line.text = D.Text(line, lead and "GameFontHighlightLarge" or "GameFontHighlight")
	line.text:SetWordWrap(true)
	if lead then
		line.text:SetPoint("TOPLEFT")
		line.text:SetWidth(CARD_INNER)
	else
		line.dot = D.Dot(line, 7)
		line.dot:SetPoint("LEFT", line, "TOPLEFT", 11, -14)
		line.text:SetPoint("TOPLEFT", 28, -7)
		line.text:SetWidth(CARD_INNER - 40)
	end
	-- (Kept lit while the mouse is on it: the card fills itself again four times a second.)
	function line.Paint()
		if line.over and (line.page or line.more) then
			line.text:SetTextColor(1, 0.82, 0)
		elseif line.state == "off" then
			line.text:SetTextColor(CARD_GRAY[1], CARD_GRAY[2], CARD_GRAY[3])
		else
			line.text:SetTextColor(1, 1, 1)
		end
	end
	line:SetScript("OnEnter", function(self) self.over = true self.Paint() end)
	line:SetScript("OnLeave", function(self) self.over = nil self.Paint() end)
	line:SetScript("OnClick", function(self)
		if self.more then
			card.allOf = picked
			Refresh()
		elseif self.page then
			OpenPage(self.page, self.setting)
		end
	end)
	card.lines[index] = line
	return line
end

local function StateWord(status)
	return status == "shown" and L["Showing"] or status == "hidden" and L["Hidden"] or status == "partly" and L["Partly shown"]
		or status == "game" and L["Set by the game"] or status == "unmanaged" and L["Not faded"] or L["Unknown"]
end

local function PrintCard()
	if not picked then return end
	local title, status, reasons = Explain(picked)
	ns.Print(("%s: %s"):format(title, StatusText(status)))
	for _, reason in ipairs(reasons) do
		local mark = reason.state == "on" and GREEN .. "+" or reason.state == "block" and "|cfff2a3a3x" or GREY .. "-"
		print(("  %s|r %s"):format(mark, reason.text))
	end
end

local function MakeCard()
	-- (The Why window's look and pieces, UI/WhyList.lua: mock Tools/inspect-card-mock.src.html, 2026-12-27.)
	local D, C = ns.whyDraw, ns.CardColors()
	card = D.Shell("CinematicInspectCard", "", CARD_INNER + 32, 100, StopByHand)
	card:SetFrameStrata("TOOLTIP")
	card:SetClampedToScreen(true)
	card.title:SetPoint("TOPRIGHT", -76, -17)
	card.row = D.Text(card, "GameFontHighlightSmall")
	card.row:SetPoint("TOPLEFT", 16, -42)
	card.row:SetWidth(CARD_INNER)
	card.row:SetTextColor(CARD_GRAY[1], CARD_GRAY[2], CARD_GRAY[3])
	card.dot = D.Dot(card, 8)
	card.status = D.Text(card, "GameFontHighlightSmall")
	card.status:SetPoint("LEFT", card.dot, "RIGHT", 7, 0)
	card.status:SetTextColor(C.SOFT[1], C.SOFT[2], C.SOFT[3])
	card.lines = {}
	card.box = CreateFrame("Frame", nil, card)
	card.box:SetWidth(CARD_INNER)
	ns.CardBox(card.box, C.RAISED, C.EDGE, 10)
	card.rule = D.Hair(card.box)
	card.always = D.Text(card.box, "GameFontHighlight")
	card.always:SetText(L["Always show"])
	card.switch = D.Switch(card.box, function()
		if card.alwaysKey then ns.WhySetAlways(card.alwaysKey) end
		Refresh()
	end)
	card.open = D.Link(card, "", function() OpenPage(card.page, card.setting) end)

	-- "...": a small list of the card's own. (The game's menus come up under the card.)
	card.menu = CreateFrame("Frame", nil, card)
	card.menu:SetFrameLevel(card:GetFrameLevel() + 30)
	card.menu:EnableMouse(true)
	ns.CardBox(card.menu, { 0.05, 0.05, 0.06, 0.98 }, { 0.34, 0.34, 0.36 }, 8)
	card.menu:Hide()
	local wide = 0
	local function Choice(words, click)
		local choice = CreateFrame("Button", nil, card.menu)
		choice.text = D.Text(choice, "GameFontHighlight")
		choice.text:SetPoint("LEFT", 12, 0)
		choice.text:SetText(words)
		wide = math.max(wide, choice.text:GetStringWidth() + 24)
		D.Flat(choice, 1, 1, 1, 0.08, "HIGHLIGHT")
		choice:SetHeight(26)
		choice:SetPoint("LEFT", 1, 0)
		choice:SetPoint("RIGHT", -1, 0)
		choice:SetScript("OnClick", function()
			card.menu:Hide()
			click()
		end)
		return choice
	end
	card.print = Choice(L["Print to chat"], PrintCard)
	card.print:SetPoint("TOP", 0, -4)
	-- (Its log beside the Why window, at its row there: UI/WhyChanges.lua.)
	card.changes = Choice(L["Log"], function()
		local entry = picked
		Stop()
		if entry and ns.WhyChangesFor then ns.WhyChangesFor(entry) end
	end)
	card.changes:SetPoint("TOP", 0, -30)
	card.menu:SetWidth(math.max(120, wide))
	card.dots = CreateFrame("Button", nil, card)
	card.dots:SetSize(28, 28)
	card.dots:SetPoint("RIGHT", card.close, "LEFT", -2, 0)
	card.dots.text = D.Text(card.dots, "GameFontHighlightLarge", "CENTER")
	card.dots.text:SetPoint("CENTER", 0, 4)
	card.dots.text:SetText("...")
	card.dots.text:SetTextColor(C.SOFT[1], C.SOFT[2], C.SOFT[3])
	card.dots:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
	card.dots:SetScript("OnLeave", function(self) self.text:SetTextColor(C.SOFT[1], C.SOFT[2], C.SOFT[3]) end)
	card.dots:SetScript("OnClick", function() card.menu:SetShown(not card.menu:IsShown()) end)
	card.menu:SetPoint("TOPRIGHT", card.dots, "BOTTOMRIGHT", 0, -2)
	card:SetScript("OnMouseDown", function(self) self.menu:Hide() end)
	card.elapsed = 0
	ns.SetOnUpdate(card, function(self, elapsed)
		self.elapsed = self.elapsed + elapsed
		if self.elapsed > 0.25 then
			self.elapsed = 0
			Refresh()
		end
	end)
end

-- Fills the card from what's true now (four times a second while it's up).
function Refresh()
	if not (card and picked) then return end
	local title, status, reasons, key = Explain(picked)
	card.title:SetText(title)
	card.status:SetText(StateWord(status))
	local tint = STATE_DOT[status] or DOT_DOWN
	card.dot:SetVertexColor(tint[1], tint[2], tint[3])
	local last = ns.lastTooltipWhy
	if picked.tooltip then
		card.row:SetText(last and L["The last tooltip, %d sec ago"]:format(GetTime() - last.at) or "")
	elseif picked.unmanaged then
		card.row:SetText(L["Made by %s"]:format(picked.unmanaged))
	elseif picked.own then
		card.row:SetText(L["Cinematic's own, %s page"]:format(Where(picked.page)))
	elseif picked.unit then
		card.row:SetText(picked.gone and L["Gone from the screen: this is how it was"] or L["Its nameplate and name"])
	else
		card.row:SetText("") -- (its page is the link's)
	end
	card.page = FramePage(key)
	-- (A frame's own row; another page's frame (a card, a tooltip) or an unsupported addon's has none.)
	card.setting = not (picked.tooltip or picked.unmanaged or picked.own or picked.unit) and "row:" .. tostring(key) or nil
	local ownRow = not (picked.tooltip or picked.unmanaged or picked.own) and picked.frame ~= nil
	card.changes:SetShown(ownRow)
	card.menu:SetHeight(ownRow and 60 or 34)

	-- The main reason big: what keeps it hidden, else what shows it. Hidden with only what would show it: those.
	local D = ns.whyDraw
	local main, rest = D.Ordered({ reasons = reasons })
	local want = status == "hidden" and "block" or status == "shown" and "on" or nil
	local lead
	local short = #main > 0 and #rest > CARD_REST and card.allOf ~= picked
	for i, reason in ipairs(main) do
		if reason.state ~= "off" and (not want or reason.state == want) then
			lead = table.remove(main, i)
			break
		end
	end
	if not lead and status == "hidden" and #main + #rest > 0 then
		lead = { state = "on", text = L["Until one of these"] }
	elseif not lead and status ~= "shown" then
		lead = table.remove(rest, 1)
	end
	local y = (card.row:GetText() or "") ~= "" and 64 or 48 -- (nil when empty, in the game)
	card.dot:SetPoint("TOPLEFT", 17, -(y + 5))
	y = y + 18
	local first = ReasonLine(1)
	first:SetShown(lead ~= nil)
	if lead then
		first.page, first.setting, first.state = lead.page, lead.setting, "on"
		-- (Its own word as its row has it, "In combat"; Always says that it's ticked.)
		first.text:SetText(lead.word and lead.at ~= 0 and lead.word or lead.text)
		if lead.short and first.text:GetStringHeight() > LEAD_TALL then first.text:SetText(lead.short) end
		first.Paint()
		local tall = math.ceil(first.text:GetStringHeight()) + 4
		first:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -y)
		first:SetSize(CARD_INNER, tall)
		y = y + tall
	end

	-- The rest in one box, and its Always show.
	local index, inside = 1, 3
	local function Line(state, text, page, setting, more)
		index = index + 1
		local line = ReasonLine(index)
		line.state, line.page, line.setting, line.more = state, page, setting, more
		line.text:SetText(text)
		line.Paint()
		local dot = state == "on" and DOT_UP or state == "block" and DOT_STOP or DOT_DOWN
		line.dot:SetVertexColor(dot[1], dot[2], dot[3])
		local tall = math.max(28, math.ceil(line.text:GetStringHeight()) + 13)
		line:SetPoint("TOPLEFT", card.box, "TOPLEFT", 1, -inside)
		line:SetSize(CARD_INNER - 2, tall)
		line:Show()
		inside = inside + tall
	end
	for _, reason in ipairs(main) do Line(reason.state, reason.word or reason.text, reason.page, reason.setting) end
	if short then
		Line("off", L["%d more"]:format(#rest), nil, nil, true)
	else
		for _, reason in ipairs(rest) do Line("off", reason.text, reason.page, reason.setting) end
	end
	for i = index + 1, #card.lines do card.lines[i]:Hide() end
	local can, on = false, false
	if ownRow and type(key) == "string" then can, on = ns.WhyAlways(picked, key) end
	card.alwaysKey = can and key or nil
	card.always:SetShown(can)
	card.switch:SetShown(can)
	card.rule:SetShown(can and index > 1)
	if can then
		card.rule:SetPoint("TOPLEFT", 1, -inside)
		card.always:SetPoint("TOPLEFT", 12, -(inside + 10))
		card.switch:SetPoint("TOPRIGHT", -12, -(inside + 9))
		ns.PaintSwitchLook(card.switch, on)
		inside = inside + 33
	end
	local boxed = index > 1 or can
	card.box:SetShown(boxed)
	if boxed then
		card.box:SetPoint("TOPLEFT", 16, -(y + 8))
		card.box:SetHeight(inside + 3)
		y = y + 8 + inside + 3
	end
	D.SetLink(card.open, L["Settings: %s"]:format(Where(card.page)), CARD_INNER)
	card.open:SetPoint("TOPLEFT", 16, -(y + 8))
	card:SetHeight(y + 8 + 20 + 12)
end

local function PlaceCard()
	local ok, left, bottom, width, height = false, nil, nil, nil, nil
	if picked.frame or picked.unit then ok, left, bottom, width, height = pcall(EntryRect, picked) end
	local scale = UIParent:GetEffectiveScale()
	card:ClearAllPoints()
	if not (ok and left) then
		card:SetPoint("CENTER")
		return
	end
	local midX, midY = (left + width / 2) / scale, (bottom + height / 2) / scale
	-- (A nameplate can't be measured: clear of one, wherever on it the click was. One was about an eighth of the
	-- screen wide, game run q41bf 2026-12-27, the card over half of it.)
	if picked.unit and picked.plate then
		local reach = UIParent:GetWidth() * scale * 0.13
		left, width = left - reach, width + reach * 2
	end
	-- (Beside it, on the side with more room.)
	if midX > UIParent:GetWidth() / 2 then
		card:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", left / scale - 16, midY + card:GetHeight() / 2)
	else
		card:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (left + width) / scale + 16, midY + card:GetHeight() / 2)
	end -- (By its top: a line more or less doesn't move the others from under the mouse.)
end

local function Pick(entry)
	picked = entry
	ns.whyLook[entry] = true
	if not card then MakeCard() end
	if not box.picked then
		box.picked = MakeBox()
		box.picked.back:Hide()
		box.picked.noLabel = true
	end
	if entry.tooltip then HideBox(box.picked) else PlaceOver(box.picked, entry) end
	card.elapsed = 1 -- (filled on its next frame, once UpdateFrames has noted it)
	card.allOf = nil
	card.menu:Hide()
	Refresh()
	PlaceCard()
	card:Show()
end

local function MakeOverlay()
	overlay = CreateFrame("Frame", "CinematicInspect", UIParent)
	overlay:SetAllPoints(UIParent)
	overlay:SetFrameStrata("FULLSCREEN_DIALOG")
	overlay:EnableMouse(true)
	tinsert(UISpecialFrames, "CinematicInspect") -- Escape stops it
	local bar = overlay:CreateTexture(nil, "BACKGROUND")
	bar:SetColorTexture(0, 0, 0, 0.75)
	local text = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("TOP", 0, -24)
	text:SetText(L["Inspect: click any frame, nameplate or unit to see why it's showing or hidden. Right-click or Escape to stop."])
	-- (A hidden tooltip can't be pointed at: the last one's card.)
	local tip = CreateFrame("Button", nil, overlay, "UIPanelButtonTemplate")
	tip:SetSize(110, 22)
	tip:SetText(L["Last tooltip"])
	tip:SetPoint("LEFT", text, "RIGHT", 12, 0)
	tip:SetScript("OnClick", function() Pick(tooltipStandIn) end)
	if ns.SkinButton then ns.SkinButton(tip) end
	bar:SetPoint("TOPLEFT", text, -12, 8)
	bar:SetPoint("BOTTOMRIGHT", tip, 12, -8)
	box = MakeBox()
	box.elapsed = 0
	ns.SetOnUpdate(overlay, function(_, elapsed)
		box.elapsed = box.elapsed + elapsed
		if box.elapsed < 0.05 then return end
		box.elapsed = 0
		-- (Ours first: they sit over the faded frames under them.)
		local ok, entry = pcall(OwnFrameUnderCursor)
		entry = ok and entry or EntryUnderCursor()
		if not entry then
			local found
			ok, found = pcall(AddonFrameUnderCursor)
			entry = ok and found or nil
		end
		-- (No frame here: the mouse's motion goes through to the world, so the game says which unit is under
		-- it. Its clicks stay Inspect's. Changed only when it differs: over a frame, nothing under it wakes.)
		local through = entry == nil and overlay.SetMouseMotionEnabled ~= nil
		if through ~= overlay.through then
			overlay.through = through
			if overlay.SetMouseMotionEnabled then overlay:SetMouseMotionEnabled(not through) end
		end
		if through then
			ok, entry = pcall(UnitUnderCursor)
			entry = ok and entry or nil
			if entry and entry ~= picked then entry.x, entry.y = GetCursorPosition() end
		end
		box.entry = entry
		-- (Looked at for its label too.)
		local look = wipe(ns.whyLook)
		if picked then look[picked] = true end
		if entry then look[entry] = true end
		local over = entry and entry ~= picked and PlaceOver(box, entry)
		if over then
			local title, status = Explain(entry)
			over.label:SetText(("%s  %s"):format(title, StatusText(status)))
		else
			HideBox(box)
		end
		if picked and box.picked and (picked.frame or picked.unit) then PlaceOver(box.picked, picked) end
	end)
	overlay:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then
			StopByHand()
		elseif box.entry then
			Pick(box.entry)
		end
	end)
	-- (A nameplate taken away, its frame soon another unit's: the card keeps what it said last.)
	overlay:SetScript("OnEvent", function(_, _, token)
		if issecretvalue and issecretvalue(token) then return end
		if picked and picked.unit and picked.token == token then picked.gone = true end
		if lastUnit and lastUnit.token == token then lastUnit.gone = true end
	end)
	overlay:SetScript("OnHide", StopByHand) -- (Escape; Stop's own hide finds it stopped already)
end

function Stop()
	if not ns.whyPicking then return end
	ns.whyPicking, ns.whyLook, picked, ns.whyBackToWindow = nil, nil, nil, nil
	lastUnit = nil
	if overlay then
		overlay:UnregisterEvent("NAME_PLATE_UNIT_REMOVED")
		overlay:Hide()
	end
	if box then
		HideBox(box)
		if box.picked then HideBox(box.picked) end
	end
	if card then card:Hide() end
end

-- /cine debug why: what Inspect finds under the cursor, and why not.
-- Inspect's reasons for one faded frame, printed to chat (for debug reports).
-- (UpdateFrames notes only the frames in ns.whyLook: watch it a moment first.)
-- Inspect's reasons for one faded frame, half a second on, to fn(ok, status,
-- reasons) (ok false: status is the error). For the debug recorders' logs.
function ns.WhyLater(entry, fn)
	local look = ns.whyLook
	local added = not look
	if added then
		look = {}
		ns.whyLook = look
	end
	local had = look[entry]
	look[entry] = true
	C_Timer.After(0.5, function()
		local ok, _, status, out = pcall(Explain, entry)
		if not had and ns.whyLook == look then look[entry] = nil end
		if added and ns.whyLook == look and not ns.whyPicking then ns.whyLook = nil end
		fn(ok, status, out or NONE)
	end)
end

function ns.PrintWhyLater(entry, indent)
	indent = indent or ""
	ns.WhyLater(entry, function(ok, status, out)
		if not ok then
			ns.Print(indent .. "why: error " .. tostring(status))
			return
		end
		ns.Print(indent .. "why: " .. tostring(status))
		for _, reason in ipairs(out or NONE) do
			ns.Print(("%s  [%s] %s%s"):format(indent, reason.state, reason.text,
				reason.page and (" (" .. reason.page .. ")") or ""))
		end
		if #(out or NONE) == 0 then ns.Print(indent .. "  no reasons found") end
	end)
end

function ns.DebugInspect()
	local x, y = GetCursorPosition()
	local focus = ns.MouseFocus()
	ns.Print(("inspect %s, cursor %.0f,%.0f, mouse on %s, CineMode %s, %d managed"):format(
		ns.whyPicking and "on" or "off", x, y, tostring(ns.FrameName(focus)),
		tostring(ns.lastCinematic), #(ns.managed or NONE)))
	local found = 0
	for _, entry in ipairs(ns.managed or NONE) do
		local ok, left, bottom, width, height = pcall(EntryRect, entry)
		local over = ok and left and x >= left and x <= left + width and y >= bottom and y <= bottom + height
		if over or entry.group == "chat" then
			found = found + 1
			local frame = entry.frame
			print(("  %s %s [%s]: %s, alpha %.2f%s%s"):format(over and "UNDER" or "-", tostring(entry.name),
				tostring(entry.group), ok and left and ("%.0f,%.0f %.0fx%.0f"):format(left, bottom, width, height)
					or ("no rect" .. (ok and "" or " (error)")),
				tonumber(entry.alpha) or -1, entry.shrunk and " shrunk" or "",
				frame and frame.IsVisible and not ns.Flag(frame:IsVisible()) and " not visible" or ""))
		end
	end
	if found == 0 then print("  no managed frame under the cursor") end
	-- (Anything on screen under the cursor, named or not, a level or two in.)
	local seenAny = 0
	local function Look(frame, depth, parentName)
		if seenAny >= 12 or not ns.Reachable(frame) then return end
		if not (ns.Flag(frame:IsVisible()) and ns.Flag(frame:IsMouseOver())) then return end
		local name = frame:GetName()
		local alpha = frame:GetEffectiveAlpha()
		local width, height = frame:GetSize()
		local shown = Plain(alpha) and alpha > 0.05
		if shown and depth > 0 and Plain(width) and Plain(height) and width * height
			< UIParent:GetWidth() * UIParent:GetHeight() / 2 then
			seenAny = seenAny + 1
			print(("  visible: %s, %.0fx%.0f, alpha %.2f, %s"):format(name or ("unnamed in " .. parentName),
				width, height, alpha, frame:GetFrameStrata()))
		end
		if depth < 2 then
			for _, child in ipairs({ frame:GetChildren() }) do
				Look(child, depth + 1, name or parentName)
			end
		end
	end
	for _, top in ipairs({ UIParent, WorldFrame }) do
		pcall(Look, top, 0, top:GetName())
	end
	if seenAny == 0 then print("  visible: nothing under the cursor") end
	local okOwn, mine = pcall(OwnFrameUnderCursor)
	print(("  Cinematic's own frame: %s (%d known)"):format(okOwn and mine and mine.name or (okOwn and "none" or "error"),
		(function() local n = 0 for _ in pairs(own) do n = n + 1 end return n end)()))
	local under = EntryUnderCursor()
	local ok, other = pcall(AddonFrameUnderCursor)
	print(("  picks: %s; addon frame: %s"):format(under and tostring(under.name or under.group) or "none",
		ok and other and other.name .. " (" .. other.unmanaged .. ")" or (ok and "none" or "error " .. tostring(other))))
	local okUnit, unit = pcall(UnitUnderCursor)
	print(("  unit: %s"):format(okUnit and unit and ("%s, plate %s"):format(tostring((Explain(unit))), tostring(unit.token or "none"))
		or (okUnit and "none" or "error " .. tostring(unit))))
	local last = ns.lastTooltipWhy
	if last then
		print(("  last tooltip %s: hide %s (%s), %.0f sec ago, page on %s, CineMode %s"):format(tostring(last.name),
			tostring(last.hide), tostring(last.why), GetTime() - last.at, tostring(last.handled), tostring(last.cinematic)))
	end
end

function ns.ToggleInspect()
	if ns.whyPicking then
		Stop()
		return
	end
	if not overlay then MakeOverlay() end
	ns.whyPicking, ns.whyLook = true, {}
	overlay:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
	overlay:Show()
end
-- (For the dev copy's test run (WhyTest.lua): the card up on a frame, as a click on it does.)
function ns.WhyCardForTest(entry)
	if not ns.whyPicking then ns.ToggleInspect() end
	Pick(entry)
	return card
end

-- One entry for each row of frames, for the lists of them all (the Why window
-- and the Why Is It Hidden? page, WhyPanel.lua): the first that's on screen, else the first.
local function RowKey(entry)
	local item = RowItem(entry)
	return item and item.key or (ns.HoverRowFor and ns.HoverRowFor(entry)) or entry.group
end
local function RowEntries()
	local order, first = {}, {}
	for _, entry in ipairs(ns.managed or NONE) do
		local key = RowKey(entry)
		local ok, left = pcall(EntryRect, entry)
		local onScreen = ok and left ~= nil
		-- (Drawn where the game won't say, as in fights on WoW Forever.)
		if not onScreen and entry.name == "CinematicPersonalPower" then onScreen = ns.PersonalPowerPlace() end
		if key and (not first[key] or (not first[key].onScreen and onScreen)) then
			if not first[key] then order[#order + 1] = key end
			first[key] = { entry = entry, onScreen = onScreen }
		end
	end
	return order, first
end

-- UpdateFrames notes those rows' frames while a list is open (one table for
-- both lists), unless Inspect is looking at its own.
local rowLook = {}
local function LookAtRows(order, first)
	if ns.whyPicking then return end
	wipe(rowLook)
	for _, key in ipairs(order) do rowLook[first[key].entry] = true end
	ns.whyLook = rowLook
end
local function LookAway()
	if not ns.whyPicking and ns.whyLook == rowLook then ns.whyLook = nil end
end

-- For WhyPanel.lua, the Why window and page.
ns.why = {
	Explain = Explain, RowEntries = RowEntries, LookAtRows = LookAtRows, LookAway = LookAway,
	RowItem = RowItem, RowKey = RowKey, FramePage = FramePage, Where = Where, EntryRect = EntryRect, StatusText = StatusText,
	Picked = function() return picked, card, box, overlay end, -- (tests: Dev/WhyTest.lua)
	MakeBox = MakeBox, PlaceOver = PlaceOver, Columns = Columns,
	NOTE_FRESH = NOTE_FRESH, NOTE_REFRESH = NOTE_REFRESH,
}
