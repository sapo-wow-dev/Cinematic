-- /cine debug strangerlevel: what the game tells an addon as a player near
-- you, not in your group, levels up (planning an Emote Vision card for it,
-- Tools/tests/stranger-level.md). Steps:
--   1 recorder  the recorder on pretend players: an event, a level gone up
--               with no event, one gained out of sight, your group left out
--               (PASS/FAIL, nothing to do)
--   2 watch     friendly players' nameplates on, then every UNIT_LEVEL and
--               every level read 5 times a second, till a stranger levels up
--               in sight: your 2nd account's character, not in your group
--   3 page      the card itself (Emote Vision, "Someone nearby levels up"): its
--               row and its own page on screen, shots (PASS/FAIL, nothing to do)
--   4 card      CineMode on, nameplates left to the card: a stranger levels up
--               and it shows, with their name and new level (PASS/FAIL, a shot)
-- Settings and plate settings are put back. Into
-- CinematicDB.strangerLevelTestLog, players as the end of their GUID.
local _, ns = ...
local Steps = ns.TestSteps

local AFTER = 3 -- seconds kept after a level up (a late event, the other signs)
local GAP = 1 -- seconds unseen before a level counts as gained out of sight
local UNITS = { "target", "mouseover", "focus" }
for i = 1, 40 do UNITS[#UNITS + 1] = "nameplate" .. i end

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end
local function Tail(guid) return "..." .. guid:sub(-6) end

-- The game's answer for a unit: a player's GUID, their level, in your group.
-- (By GUID: UnitIsPlayer can say false for players on Forever.)
local function Read(unit)
	local guid = UnitGUID(unit)
	if Secret(guid) then return nil, nil, nil, true end
	if type(guid) ~= "string" or not guid:find("^Player%-") or guid == UnitGUID("player") then return nil end
	local level = UnitLevel(unit)
	if Secret(level) then return guid, nil, nil, true end
	return guid, level, ns.Flag(UnitInParty(unit)) or ns.Flag(UnitInRaid(unit)) or false
end

-- Who's been seen at which level, and each level up: by the event, by a look.
local function Recorder(read, say)
	local rec = { seen = {}, ups = {}, events = 0, strangers = 0, group = 0, secret = 0 }
	-- One gone up, once for the event and the look that both see it.
	local function Up(now, who, guid, level, how)
		local up = { guid = guid, from = who.level, to = level, at = now, how = how, gap = now - who.at > GAP, tokens = {} }
		who.level, who.up = level, up
		rec.ups[#rec.ups + 1] = up
		say(("UP %s: %d -> %d, seen first by %s%s"):format(Tail(guid), up.from, level, how,
			up.gap and (", unseen for %.1f s before (gained out of sight)"):format(now - who.at) or ""))
		return up
	end
	function rec.Look(now, unit)
		local guid, level, group, secret = read(unit)
		if secret then rec.secret = rec.secret + 1 end
		if not guid or group or type(level) ~= "number" or level <= 0 then return end
		local who = rec.seen[guid]
		if not who then
			rec.strangers = rec.strangers + 1
			rec.seen[guid] = { level = level, at = now }
			return
		end
		if level > who.level then
			local up = Up(now, who, guid, level, "a look")
			-- (An event that came just before the level itself read new.)
			if who.eventAt and now - who.eventAt <= AFTER then
				up.eventAt, up.tokens, up.early = who.eventAt, who.tokens, true
			end
		end
		who.at = now
	end
	function rec.Event(now, unit)
		rec.events = rec.events + 1
		if Secret(unit) then
			rec.secret = rec.secret + 1
			return say("UNIT_LEVEL with a SECRET unit")
		end
		local guid, level, group, secret = read(unit)
		if secret then rec.secret = rec.secret + 1 end
		if group then rec.group = rec.group + 1 end
		local who = guid and rec.seen[guid]
		say(("UNIT_LEVEL %s: %s, level now %s, known %s%s%s"):format(tostring(unit), guid and Tail(guid) or "no other player",
			secret and "SECRET" or tostring(level), who and tostring(who.level) or "-", group and ", your group" or "",
			unit ~= "target" and ns.Flag(UnitIsUnit(unit, "target")) and ", also your target" or ""))
		if not guid or group or not who or type(level) ~= "number" then return end
		if level > who.level then Up(now, who, guid, level, "UNIT_LEVEL") end
		local up = who.up
		if up and now - up.at <= AFTER then
			up.eventAt = up.eventAt or now
			up.tokens[#up.tokens + 1] = unit
		else
			who.eventAt, who.tokens = now, { unit }
		end
		who.at = now
	end
	-- The first gained in sight, once AFTER seconds have passed.
	function rec.Done(now)
		for _, up in ipairs(rec.ups) do
			if not up.gap and now - up.at >= AFTER then return up end
		end
	end
	return rec
end

ns.TestKit.Define({
	name = "strangerlevel",
	key = "strangerLevelTest",
	title = "A stranger levels up",
	about = "what the game says as a player near you, not in your group, levels up",
	needs = "Your 2nd account's character beside you, about to reach level 2, same faction, NOT in your group",
	files = { "Visions/EmoteVision.lua" },
	gamepad = false,
	settings = { "visionsAll", "emoteVision", "emoteVisionNearLevel", "emoteVisionStill", "frameRules" },
	cvars = { "nameplateShowFriendlyPlayers" },
	steps = {
		{ key = "recorder", title = "the recorder on pretend players",
			proven = "qdd62: 7 of 7", run = function(r)
			local world, lines = {}, 0
			local rec = Recorder(function(unit)
				local who = world[unit]
				if who then return who[1], who[2], who[3] or false end
			end, function() lines = lines + 1 end)
			local function LookAll(now) for unit in pairs(world) do rec.Look(now, unit) end end
			world = { nameplate1 = { "Player-1-AAAAAA", 1 }, nameplate2 = { "Player-1-BBBBBB", 1 },
				nameplate3 = { "Player-1-CCCCCC", 1 }, nameplate4 = { "Player-1-DDDDDD", 1, true },
				nameplate5 = { "Player-1-EEEEEE", 1 } }
			LookAll(0)
			r:Verdict(#rec.ups == 0 and rec.strangers == 4, "first sight of a level is no level up, your group left out")
			world.nameplate1[2] = 2
			rec.Event(0.1, "nameplate1")
			world.nameplate2[2] = 2
			rec.Event(0.1, "nameplate5") -- (its level not in yet)
			world.nameplate4[2] = 2
			rec.Event(0.1, "nameplate4")
			local away = world.nameplate3
			world.nameplate3 = nil
			LookAll(0.2)
			world.nameplate5[2] = 2
			LookAll(0.4)
			away[2] = 2
			world.nameplate3 = away
			LookAll(5)
			local by = {}
			for _, up in ipairs(rec.ups) do by[up.guid:sub(-1)] = up end
			r:Verdict(#rec.ups == 4, "four level ups, each once: " .. #rec.ups)
			r:Verdict(by.A and by.A.how == "UNIT_LEVEL" and by.A.tokens[1] == "nameplate1", "the event's is the event's")
			r:Verdict(by.B and by.B.how == "a look" and not by.B.eventAt, "one with no event says so")
			r:Verdict(by.E and by.E.early and by.E.eventAt == 0.1, "an event before the level reads new is kept with it")
			r:Verdict(by.C and by.C.gap and not by.D, "out of sight is marked, your group's isn't there")
			r:Verdict(not rec.Done(2) and rec.Done(5) ~= nil and not rec.Done(5).gap, "done 3 s after one in sight")
		end },
		{ key = "watch", title = "a real stranger levels up",
			proven = "qdd62: UNIT_LEVEL came on nameplate1, 1 -> 2", run = function(r)
			if not Steps.Need(r, "outOfFight", { ask = "Leave the fight first" }) then return r:Skip("in a fight") end
			r:PlateSetup("crowd")
			local began = GetTime()
			local function Now() return GetTime() - began end
			local rec = Recorder(Read, function(line) r:Log(("%.2f %s"):format(Now(), line)) end)
			-- What else the game sends about them around it (the last 400, printed for the one who leveled).
			local signs, at = {}, 0
			local watch = CreateFrame("Frame")
			for _, event in ipairs({ "UNIT_LEVEL", "UNIT_MAXHEALTH", "UNIT_HEALTH", "UNIT_AURA", "UNIT_FLAGS",
				"UNIT_SPELLCAST_SUCCEEDED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
				local ok, err = pcall(watch.RegisterEvent, watch, event)
				if not ok then r:Log("can't listen to " .. event .. ": " .. tostring(err)) end
			end
			watch:SetScript("OnEvent", function(_, event, unit, _, spell)
				if event == "UNIT_LEVEL" then rec.Event(Now(), unit) end
				if Secret(unit) or type(unit) ~= "string" then return end
				local guid = Read(unit)
				if not guid then return end
				if event == "NAME_PLATE_UNIT_ADDED" then rec.Look(Now(), unit) end
				at = at % 400 + 1
				signs[at] = { at = Now(), guid = guid, text = event .. " " .. unit
					.. (event == "UNIT_SPELLCAST_SUCCEEDED" and (" spell " .. (Secret(spell) and "SECRET" or tostring(spell))) or "") }
			end)
			-- Who's in sight, for the box: the lowest level, by name.
			local function InSight()
				local count, low, name = 0, nil, nil
				for _, unit in ipairs(UNITS) do
					rec.Look(Now(), unit)
					local guid, level, group = Read(unit)
					if guid and not group and unit:find("^nameplate") and type(level) == "number" and level > 0 then
						count = count + 1
						if not low or level < low then
							local first = UnitName(unit)
							low, name = level, not Secret(first) and first or "?"
						end
					end
				end
				return count, low, name
			end
			local said, logged = 0, 0
			local _, answer = r:WaitFor("Level up your 2nd account's character beside you. Not grouped, and don't target them.", {
				buttons = { "Can't do it" },
				check = function()
					local count, low, name = InSight()
					local now = Now()
					if now - said >= 1 then
						said = now
						r:Sub(count == 0 and "No other player's nameplate in sight yet: bring them closer. No time limit."
							or ("%d in sight; lowest: %s, level %d. No time limit."):format(count, tostring(name), low))
					end
					if now - logged >= 15 then
						logged = now
						r:Log(("%.0f in sight %d, lowest level %s; strangers seen %d; UNIT_LEVEL %d"):format(now, count,
							tostring(low), rec.strangers, rec.events))
					end
					return rec.Done(now)
				end })
			watch:UnregisterAllEvents()
			r:Log(("seen: %d strangers, %d level ups, UNIT_LEVEL %d (your group's %d), secret reads %d"):format(rec.strangers,
				#rec.ups, rec.events, rec.group, rec.secret))
			local up = rec.Done(Now())
			if not up then
				r:PlateSetupEnd()
				return r:Skip(answer == "Can't do it" and "you couldn't" or "no level up in sight")
			end
			for i = 1, #signs do
				local sign = signs[(at + i - 1) % #signs + 1] -- (oldest first)
				if sign.guid == up.guid and sign.at >= up.at - 2 then
					r:Log(("  %+.2f %s"):format(sign.at - up.at, sign.text))
				end
			end
			-- What the card would need, read now.
			for _, unit in ipairs(UNITS) do
				if Read(unit) == up.guid then
					r:Fields(unit .. " for the card", { visible = function() return UnitIsVisible(unit) end,
						class = function() return (select(2, UnitClass(unit))) end,
						named = function() local name = UnitName(unit) return Secret(name) and "SECRET" or type(name) end })
				end
			end
			r:Log(up.eventAt and ("ANSWER Q1: YES, UNIT_LEVEL came for them (%s), %.2f s from the level reading new%s"):format(
				table.concat(up.tokens, ", "), up.eventAt - up.at, up.early and ", before it" or "")
				or "ANSWER Q1: NO, their level went up with no UNIT_LEVEL: the card needs a slow look")
			r:Verdict(up.to > up.from, ("a stranger's level up seen in sight: %d -> %d"):format(up.from, up.to))
			r:PlateSetupEnd()
		end },
		{ key = "page", title = "its row and its page",
			proven = "q4890, both shots looked at", run = function(r)
			r:Verdict(ns.DEFAULTS.emoteVisionNearLevel == false, "off by default")
			r:Set("visionsAll", true)
			r:Set("emoteVision", true)
			r:Set("emoteVisionNearLevel", true)
			r:Verdict(ns.OpenSettingByKey("emoteVisionNearLevel") and true or false, "/cine find finds it")
			r:Sleep(1)
			local P = ns.cardPages and ns.cardPages["Emote Vision"]
			if not P then return r:Fail("no Emote Vision page") end
			r:Verdict(ns.Flag(P.pictureFrame:IsVisible()), "the page is up")
			r:Shot("Emote Vision, its row under Meeting people", { behind = SettingsPanel })
			P.Go("moment", "NearLevel")
			r:Sleep(1)
			r:Shot("the card's own page", { behind = SettingsPanel })
			P.Go("home")
			ns.TestKit.CloseSettings()
		end },
		{ key = "card", title = "the card for a real stranger",
			proven = "q4890: a stranger reached level 5, the card had their name", run = function(r)
			if not Steps.Need(r, "outOfFight", { ask = "Leave the fight first" }) then return r:Skip("in a fight") end
			if ns.GetPlaceType() == "city" then return r:Skip("in a city: the card isn't shown there") end
			r:Set("visionsAll", true)
			r:Set("emoteVision", true)
			r:Set("emoteVisionStill", false)
			-- (Its places as it starts, and no rule over them all.)
			local rules = {}
			for key, rule in pairs(type(ns.db.frameRules) == "table" and ns.db.frameRules or {}) do rules[key] = rule end
			rules["emote:NearLevel"], rules[ns.EMOTE_MASTER_KEY] = nil, ""
			r:Set("frameRules", rules)
			r:Set("emoteVisionNearLevel", true)
			if not Steps.Cine(r, true) then return end
			r:Verdict(ns.EmoteWantsPlates(), "the card asks for friendly players' nameplates")
			r:Verdict(r:WaitStable(function() return GetCVar("nameplateShowFriendlyPlayers") == "1" end, 0.5, 6), "CineMode turned them on")
			local levels, last, leveled = {}, nil, nil -- (each stranger's level by GUID, this test's own look)
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("UNIT_LEVEL")
			watch:SetScript("OnEvent", function(_, _, unit)
				if Secret(unit) or type(unit) ~= "string" or not unit:find("^nameplate") then return end
				local guid, level, group = Read(unit)
				if guid and not group and levels[guid] and type(level) == "number" and level > levels[guid] then
					local first = UnitName(unit)
					leveled = { name = not Secret(first) and first or "?", level = level, at = GetTime() }
				end
			end)
			local said = 0
			local function Card()
				local card = ns.EmoteVisionCard()
				local line = card and card:IsShown() and card.line:GetText()
				if leveled and type(line) == "string" and not Secret(line) and line:find(tostring(leveled.level), 1, true) then return card end
			end
			local _, answer = r:WaitFor("Level up your 2nd account's character beside you once more. Not grouped.", {
				buttons = { "Can't do it" },
				check = function()
					local count, low, name = 0, nil, nil
					for i = 1, 40 do
						local guid, level, group = Read("nameplate" .. i)
						if guid and not group and type(level) == "number" and level > 0 then
							count = count + 1
							if not leveled then levels[guid] = level end
							if not low or level < low then
								local first = UnitName("nameplate" .. i)
								low, name = level, not Secret(first) and first or "?"
							end
						end
					end
					if GetTime() - said >= 1 then
						said = GetTime()
						last = count == 0 and "No other player's nameplate in sight yet." or ("%d in sight; lowest: %s, level %d."):format(count,
							tostring(name), low)
						r:Sub(last .. " No time limit.")
					end
					return leveled and (Card() or GetTime() - leveled.at > 8) and true
				end })
			watch:UnregisterAllEvents()
			if not leveled then return r:Skip(answer == "Can't do it" and "you couldn't" or "no level up in sight") end
			local card = Card()
			r:Verdict(card ~= nil, ("the card came within 8 s of level %d (waiting: %s)"):format(leveled.level,
				tostring(ns.EmoteVisionWhy({ kind = "NearLevel" }) or "nothing")))
			if card then
				local name = card.name:GetText()
				r:Verdict(type(name) == "string" and not Secret(name) and name:find(leveled.name, 1, true) ~= nil, "it has their name")
				r:Shot("the card, their name and new level", { behind = card })
			end
			Steps.Cine(r, false)
		end },
	},
})
