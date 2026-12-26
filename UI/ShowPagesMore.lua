-- The larger Interface pages' tables: Party & Raid, Gamepad Frames, Chat, Minimap, Objective Tracker (UI/ShowPages.lua has
-- the rest, and what they're made of).
-- Cost: as there. Chat's channels: the joined ones asked for as its Channels line is laid out, open only.
local _, ns = ...
local L, S = ns.L, ns.ShowRow
local Make, Kit = ns.ShowPageTables, ns.ShowPageKit
if not Make then return end

local function DB() return ns.GetDB() end

-- A frame's parts that are rows of their own, a chip each: { key, ... }. with: they follow that frame by themselves.
-- all: every key it may have: those not here now are the page's too (Reset page, the profiles).
local function PartChips(name, keys, strip, with, all)
	local items, records = {}, {}
	for _, key in ipairs(all or {}) do
		records[#records + 1] = "cineShow|" .. key
		records[#records + 1] = "frameRules|" .. key
		for _, list in ipairs(S.LISTS) do records[#records + 1] = list[1] .. "|" .. key end
	end
	for _, key in ipairs(keys) do
		local own = Kit.Row(key, with and { with = with } or { alone = true })
		if own then
			items[#items + 1] = { text = own.label, tip = own.tip, name = name .. ": " .. own.label, own = own, part = key:gsub(strip, "") }
		end
	end
	return { kind = "chips", label = L["Parts"], items = items, records = records }
end
-- A row's own answer as paths (what an event's switch keeps for later). always: its Always tick's.
local function RowPaths(key, always)
	local paths = { "frameRules|" .. key, always }
	for _, list in ipairs(S.LISTS) do paths[#paths + 1] = list[1] .. "|" .. key end
	return paths
end

-- Party & Raid ------------------------------------------------------------------------------------------
-- The party's own rows from the raid's, the first time it's set apart (its own from before stay).
local function CopyRaidRows()
	local db = DB()
	for _, key in pairs(ns.RAID_STYLE_PARTY) do
		if db.cineShow[key] ~= nil then return end
		for _, list in ipairs(S.LISTS) do if db[list[1]][key] ~= nil then return end end
	end
	for raidKey, key in pairs(ns.RAID_STYLE_PARTY) do S.CopyRow({ key = raidKey }, { key = key }) end
end
-- The game's own setting, asked first. said(words): why it didn't take it.
local function SetStyle(want, said, done)
	local Group = ns.GroupFrames
	local cant = Group.CantSet()
	if cant then return said(Group.WhyNot(cant)) end
	said(nil)
	ns.AskGameSetting(want
		and L["This turns the game's Use Raid-Style Party Frames on, in the game's own Edit Mode, for the layout you are using. You can change it back here or in Edit Mode."]
		or L["This turns the game's Use Raid-Style Party Frames off, in the game's own Edit Mode, for the layout you are using. You can change it back here or in Edit Mode."],
		function()
			local ok, why = Group.SetRaidStyle(want)
			if not ok then said(Group.WhyNot(why)) end
			-- (Edit Mode puts a layout on a moment later. Still not so then: it has it saved, and takes it at the next reload.)
			C_Timer.After(1.5, function()
				if ok and Group.RaidStyleNow() ~= want then ns.ReloadOrAsk(L["Edit Mode has it saved. It shows after a reload."]) end
				done()
			end)
		end)
end
Make["HUD:party"] = function()
	local Group = ns.GroupFrames
	local why, page
	local function Raidy() return Group.PartyPage() == "rsparty" end
	local function Drawer() return Group.Drawer("party") end
	local function Style()
		local addon = Drawer()
		if addon then return L["%s frames"]:format(addon) end
		if not Group.HasRaidStyle() then return nil end
		return Group.RaidStyleNow() and L["Raid style"] or L["Classic"]
	end
	-- (Both lines are Party frames, one there at a time: the other one opened once the game has changed.)
	local function Again()
		local P = page and page.P
		if not P then return end
		local line, now = P.OpenNow(), Raidy() and "rspartyplayers" or "party"
		if line and line.row and line.row.lead and line.row.key ~= now then P.Open(P.lineOf[now], true) end
		P.Layout()
		P.kit.Refresh()
	end
	local function Said(words)
		why = words
		if words then ns.Print(words) end
		Again()
	end
	local function StyleFields()
		return { kind = "picks", label = L["Style"], first = true, need = function() return not Drawer() and Group.HasRaidStyle() end,
				tip = L["The game's own setting for how your party is drawn. Changing it asks first."],
				choices = { { "classic", L["Classic"] }, { "raid", L["Raid style"] } },
				get = function() return Group.RaidStyleNow() and "raid" or "classic" end,
				set = function(value) if (value == "raid") ~= Group.RaidStyleNow() then SetStyle(value == "raid", Said, Again) end end },
			{ kind = "say", label = L["Style"], first = true, need = function() return Drawer() ~= nil end, text = Style },
			{ kind = "say", label = "", first = true, need = function() return why ~= nil end, text = function() return why end }
	end
	local function Heal()
		return { kind = "link", keep = true, text = L["Heal Vision also sets these frames' opacity"], tip = L["Opens Heal Vision."],
			need = function() return ns.HealVisionFramesOn and ns.HealVisionFramesOn() or false end,
			click = function() ns.OpenOptions("Heal Vision") end }
	end
	local RAID = { "raidnames", "raidroles", "raidbuffs", "raiddebuffs", "raidtarget", "raidthreat", "raidready", "raidtitles" }
	local PARTY = { "rspartynames", "rspartyroles", "rspartybuffs", "rspartydebuffs", "rspartythreat", "rspartytitles" }
	local style, by, said = StyleFields()
	local style2, by2, said2 = StyleFields()
	local party = Kit.Row("party", { lead = Style, when = function() return not Raidy() end,
		fields = { style, by, said, PartChips(L["Party frames"], { "partyroles", "partynames", "partystatus" }, "^party"), Heal() } })
	local raidStyle = Kit.Row("rspartyplayers", { label = L["Party frames"], lead = Style, when = Raidy,
		heldBy = function() return Group.Shared() and "raidplayers" or nil end,
		fields = { style2, by2, said2,
			{ kind = "picks", label = L["Settings"], first = true, key = "raidStylePartySame",
				tip = L["Shared: your party follows the raid's rows. Separate: your party has rows of its own."],
				choices = { { "shared", L["Shared"] }, { "separate", L["Separate"] } },
				get = function() return Group.Shared() and "shared" or "separate" end,
				set = function(value)
					if value == "separate" then CopyRaidRows() end
					DB().raidStylePartySame = value == "shared"
					if ns.BumpSettings then ns.BumpSettings() end
				end },
			PartChips(L["Party frames"], PARTY, "^rsparty"), Heal() } })
	local event = { id = "groupchange", switch = "handleGroupReveal", settingId = "handleGroupReveal", label = L["Group changes"],
		tip = L["A change in your group briefly shows the party and raid frames."],
		of = { "party", "rspartyplayers", "rspartypets", "raidplayers", "raidpets" },
		shows = { "groupRevealYouStart", "groupRevealYouJoin", "groupRevealJoins", "groupRevealLeaves" } }
	local function Unused()
		return not ns.HoverEventUsed("roster") and L["These do nothing now: no Hover Group in use has \"Group joins or leaves\"."] or nil
	end
	local list = { { "groupRevealYouStart", L["You start a group"], L["Starting a group, as your invite is accepted, shows the party and raid frames."] },
		{ "groupRevealYouJoin", L["You join a group"], L["Joining someone's group, or a dungeon you queued for, shows the party and raid frames."] },
		{ "groupRevealJoins", L["Someone joins"], L["Someone joining your group shows the party and raid frames."] },
		{ "groupRevealLeaves", L["Someone leaves"], L["Someone leaving your group shows the party and raid frames."] } }
	for _, each in ipairs(list) do each.dim = Unused end
	event.fields = { { kind = "chips", label = L["Show"], items = Kit.Flags(list, { event = event }) },
		Kit.Slider("groupRevealTime", L["For"], 0, 60, 1, Kit.Zero(L["Default"], Kit.Seconds),
			{ tip = L["How long a change in your group keeps the party and raid frames up."] }) }
	event.says = Kit.EventSays(event, "groupRevealTime")
	page = {
		group = true,
		rows = Kit.List(party, raidStyle,
			Kit.Row("rspartypets", { label = L["Party pets"], when = function() return Raidy() and not Group.Shared() end,
				fields = { PartChips(L["Party pets"], { "rspartypetnames" }, "^rsparty") } }),
			Kit.Row("raidplayers", { fields = { PartChips(L["Raid frames"], RAID, "^raid"), Heal() } }),
			Kit.Row("raidpets", { fields = { PartChips(L["Pets"], { "raidpetnames" }, "^raid") } }),
			Kit.Row("raidmanager")),
		events = { event }, folded = { handleGroupReveal = "groupchange" },
	}
	return page
end

-- Gamepad Frames ------------------------------------------------------------------------------------------
Make["Gamepad"] = function()
	local FRAMES, PRESS = "tabOn:Gamepad/tab:1", { "handleGamepad", "tabOn:Gamepad/tab:2" }
	local function Row(key) return Kit.Row(key, { section = FRAMES }) end
	local items = {}
	for _, button in ipairs(ns.GAMEPAD_BUTTONS) do
		local key = button.key
		items[#items + 1] = { text = function() return ns.PadButtonText and ns.PadButtonText(key) or button.label end, tip = button.label,
			on = function() return ns.IsPadButtonOn(key) end,
			click = function(on)
				DB().gamepadPressButtons[key] = on
				if ns.BumpSettings then ns.BumpSettings() end
			end }
	end
	local records = {}
	for _, button in ipairs(ns.GAMEPAD_BUTTONS) do records[#records + 1] = "gamepadPressButtons|" .. button.key end
	local hold, kept = Kit.OffAtZero("gamepadPressHold", 3)
	local press = { id = "press", switch = PRESS, flag = "gamepadPressReveal", settingId = "gamepadPressReveal", label = L["Button presses"],
		tip = L["Pressing a gamepad button brings the action bars up."], of = { "gamepadbars" },
		says = function()
			local n = 0
			for _, button in ipairs(ns.GAMEPAD_BUTTONS) do if ns.IsPadButtonOn(button.key) then n = n + 1 end end
			local time = tonumber(DB().gamepadPressHold) or 0
			return (n == #ns.GAMEPAD_BUTTONS and L["All"] or ("%d / %d"):format(n, #ns.GAMEPAD_BUTTONS))
				.. (time > 0 and S.DOT .. Kit.Tenths(time) or "")
		end,
		fields = { { kind = "chips", found = "gamepadPressButtons", label = L["Show"], items = items, records = records },
			Kit.Slider("gamepadPressHold", L["For"], 0, 10, 0.5, Kit.Zero(L["Off"], Kit.Tenths), { off = hold, records = kept,
				tip = L["How long the action bars stay after your last button press."] }),
			Kit.Slider("gamepadBarsFadeIn", L["Fade in time"], 0, 3, 0.1, L["%.1f sec"], { tip = L["How long the gamepad action bars take to fade in."] }),
			Kit.Slider("gamepadBarsFadeOut", L["Fade out time"], 0, 3, 0.1, L["%.1f sec"],
				{ tip = L["How long the gamepad action bars take to fade out."] }) } }
	local prompt = Kit.Under("showInteractPrompt", { "handleGamepad", FRAMES })
	return {
		rows = Kit.List(Row("gamepadbars"), Row("gamepadlegend"), Row("grouptargeting"), Row("gamepadreticle"), Row("gamepadxp"), Row("gamepadrep")),
		events = { press }, folded = { [PRESS[2]] = "press", [FRAMES] = "gamepadbars" },
		extra = function(P, card)
			card:Line(L["Show the interact prompt (X)"], { switch = { key = "showInteractPrompt", get = prompt.get, set = prompt.set,
				tip = L["Keeps the gamepad's interact prompt up in CineMode as nameplates fade."] } })
			if not (ns.PadLayoutChoices and C_EditMode and C_EditMode.GetLayouts) then return end
			local function Layouts()
				local list = { { value = ns.PAD_LAYOUT_GAME, text = L["The game's Gamepad layout"],
						tip = L["Blizzard's layout made for the gamepad's action bars."] },
					{ value = "", text = L["Don't switch"], tip = L["The layout you're on stays (your Cinematic layout, say)."] } }
				local own = ns.PadLayoutChoices()
				if #own > 0 then list[#list + 1] = { title = L["Your layouts"] } end
				for _, name in ipairs(own) do list[#list + 1] = { value = name, text = name } end
				return list
			end
			local line = card:Line(L["Edit Mode layout"])
			local pick = P.kit.Dropdown(P.content, "padEditModeLayout", Layouts, 230, function()
				if ns.ApplyProfileLayout and ns.GamepadUIOn() then ns.ApplyProfileLayout() end
			end)
			if pick then
				pick:SetParent(line)
				pick:ClearAllPoints()
				pick:SetPoint("RIGHT", line, "RIGHT", -12, 0)
				pick:SetFrameLevel(line:GetFrameLevel() + 2)
				pick.searchLabel, pick.settingKey, pick.searchSkip = L["Edit Mode layout"], "padEditModeLayout", nil
				P.kit.Tooltip(pick, L["The Edit Mode layout used while the gamepad UI is on. Your profile's layout comes back "
					.. "when you go back to mouse and keyboard."])
				ns.padLayoutDropdown = pick -- (Dev/WelcomePadTest.lua)
			end
		end,
	}
end

-- Chat --------------------------------------------------------------------------------------------------------
-- An event whose kinds each have a When of their own. rows(): { [i] = { row, text, tip, always = its Always tick's path } },
-- asked again as the line is laid out (channels come and go).
local function MessageEvent(id, label, tip, tab, rows)
	local event = { id = id, label = label, tip = tip, switch = { "handleChat", tab }, of = { "chat" }, shows = {}, stash = {} }
	local byKey, chips, items = {}, {}, {}
	local function Items()
		for i = #items, 1, -1 do items[i] = nil end
		for i = #event.shows, 1, -1 do event.shows[i] = nil end
		for i = #event.stash, 1, -1 do event.stash[i] = nil end
		for _, each in ipairs(rows()) do
			local key = each.row.key
			byKey[key] = each.row
			chips[key] = chips[key] or { text = each.text, tip = each.tip, name = label .. ": " .. each.text, own = each.row }
			items[#items + 1] = chips[key]
			event.shows[#event.shows + 1] = key
			for _, path in ipairs(RowPaths(key, each.always)) do event.stash[#event.stash + 1] = path end
			if event.page and event.page.P and not each.known then event.page.P.RecordRow(each.row) end
			each.known = true
		end
		return items
	end
	event.Items = Items
	event.reads = function(key) return S.Read(byKey[key]) ~= "never" end
	event.writes = function(key, on) if on then S.SetAlways(byKey[key]) else S.SetNever(byKey[key]) end end
	event.fields = { { kind = "chips", label = L["Show"], items = Items, held = function() return S.Held(event.switch) end,
		before = function(item)
			if not S.Held(event.switch) then return false end
			S.SetEventShows(event, item.own.key, true)
			return true
		end } }
	local Says = Kit.EventSays(event)
	event.says = function()
		Items()
		return Says()
	end
	Items()
	return event
end
Make["HUD:chat"] = function()
	local TALK, OTHER = "tabOn:Chat/page:2", { "handleChat", "tabOn:Chat/page:5" }
	local function Types(section)
		local rows = {}
		for _, kind in ipairs(ns.CHAT_PEEK_TYPES) do
			if (kind.section == "game") == section then
				local key = kind.key
				rows[#rows + 1] = { text = kind.label, tip = kind.tip, always = "chatPeekTypes|" .. key,
					row = { key = "chat:" .. key, label = kind.label, alone = true, always = { get = function() return ns.IsPeekTypeAlways(key) end,
						set = function(on) DB().chatPeekTypes[key] = on end } } }
			end
		end
		return function() return rows end
	end
	local joined = {}
	local function Channels()
		local rows = {}
		for _, name in ipairs(ns.GetJoinedChannels()) do
			joined[name] = joined[name] or { text = name, always = "chatPeekChannelList|" .. name,
				row = { key = ns.ChannelRowKey(name), label = name, alone = true, always = { get = function() return ns.IsChannelPeekOn(name) end,
					set = function(on) DB().chatPeekChannelList[name] = on end } } }
			rows[#rows + 1] = joined[name]
		end
		return rows
	end
	local said = MessageEvent("chatsaid", L["Conversation"],
		L["Which people's messages show chat, and where: says, whispers, party, guild..."], TALK, Types(false))
	local game = MessageEvent("chatgame", L["Game messages"], L["Which of the game's messages show chat, and where."], "tabOn:Chat/page:3", Types(true))
	local channels = MessageEvent("chatchannels", L["Channels"], L["Which channels you've joined show chat, and where."], "tabOn:Chat/page:4", Channels)
	channels.when = function() return #ns.GetJoinedChannels() > 0 end
	local typing = { key = "chat:typing", label = L["Typing"], alone = true, always = { get = function() return DB().chatShowWhileTyping end,
		set = function(on) DB().chatShowWhileTyping = on end } }
	local TYPING = { "handleChat", TALK }
	local also = { { id = "chatUntilWhisperRead", switch = "handleChat", paths = { "chatUntilWhisperRead" },
			says = function() return DB().chatUntilWhisperRead and L["Unread whispers"] or nil end,
			off = function() DB().chatUntilWhisperRead = false end },
		{ id = "typing", switch = TYPING, paths = { "chatShowWhileTyping" }, off = function() S.SetNever(typing) end,
			says = function() return S.Read(typing) ~= "never" and L["Typing"] or nil end } }
	local alsoChips = { kind = "chips", label = L["Also"], whenOnly = true, held = function() return S.Held(TYPING) end,
		before = function()
			if not S.Held(TYPING) then return false end
			S.Need(TYPING, "typing")
			S.SetAlways(typing)
			return true
		end,
		items = { Kit.Flags({ { "chatUntilWhisperRead", L["Unread whispers"], L["Keeps chat up until you click the tab with a new whisper."] } },
			{ switch = "handleChat" })[1],
			{ text = L["Typing"], name = L["Typing"], own = typing,
				tip = L["Pressing Enter brings up the chat window where ticked, and just the input box elsewhere."] } } }
	-- (Another addon's chat (DaylightUI...): the window's what comes up whatever the switch says, UI/Chat.lua, so no switch.)
	local function Window() return not DB().chatPeekLinesOnly or not ns.ChatIsDefault() end
	local lines = Kit.Switch("chatPeekLinesOnly", L["Show just those messages"],
		L["Shows just the new messages, without the chat window around them."])
	lines.need = ns.ChatIsDefault
	local peek = { id = "chatpeek", switch = "handleChat", flag = "chatPeek", settingId = "chatPeek", label = L["A message shows"], of = { "chat" },
		tip = L["A new message briefly shows the chat window while the UI is faded."], fields = {
			lines,
			{ kind = "chips", label = L["With"], need = Window, items = Kit.Flags({
				{ "chatPeekBackground", L["Background"], L["Shows the chat window's background with a new message."] },
				{ "chatPeekTabs", L["Tabs"], L["The chat window's tabs (General, Combat Log...) come up with a new message."] },
				{ "chatPeekButtons", L["Buttons"], L["Shows the buttons beside the chat window with a new message."] } }) },
			Kit.Slider("chatPeekTime", L["For"], 0, 60, 1, Kit.Zero(L["Default"], Kit.Seconds),
				{ tip = L["How long chat stays up after a message or after you finish typing."] }) } }
	peek.says = Kit.EventSays(peek, "chatPeekTime")
	local hint, notice = Kit.Under("chatHideTabHint", "handleChat"), Kit.Under("updateNotice", OTHER)
	return {
		rows = Kit.List(Kit.Row("chat", { also = also, fields = { alsoChips,
			PartChips(L["Chat window"], { "chatbackground", "chattabs", "chatmenu", "chatchannels", "chatquickjoin", "chatfriends", "chatdeafen",
				"chatmute", "chattts" }, "^$", "chat") } })),
		events = { said, game, channels, peek },
		extra = Kit.Extra({ { "chatHideOwn", L["Hide your messages"], L["Your own messages don't bring up chat."] },
			{ "chatOwnNoBubble", L["Except lines with no bubble"], L["Your messages without a chat bubble, like whispers, still bring up chat."],
				when = function() return DB().chatHideOwn end },
			{ "chatHideTabHint", L["Hide the tabs' right-click hint"], L["Hides the right-click hint when you hover a chat tab."],
				get = hint.get, set = hint.set },
			{ "updateNotice", L["Get notified of updates"], L["Tells you in chat when Cinematic has updated."], get = notice.get, set = notice.set } }),
		folded = { handleChat = "chatpeek", [TALK] = "chatsaid", ["tabOn:Chat/page:3"] = "chatgame", ["tabOn:Chat/page:4"] = "chatchannels" },
	}
end

-- Minimap -------------------------------------------------------------------------------------------------------
local PARTS = { "minimapzone", "minimapheader", "minimaptracking", "minimapcalendar", "minimapclock", "minimapdial", "minimapaddons",
	"minimapcompartment", "minimapcoords", "minimapmail" }
local TRACK_NAMES = { Ore = L["Ore"], Herbs = L["Herbs"], Treasure = L["Treasure"], Humanoids = L["Humanoids"], Fish = L["Fish"],
	Beasts = L["Beasts"], Demons = L["Demons"], Undead = L["Undead"], Dragonkin = L["Dragonkin"], Elementals = L["Elementals"],
	Giants = L["Giants"], Hidden = L["Hidden"] }
ns.OnLanguage(function() for key, name in pairs(TRACK_NAMES) do TRACK_NAMES[key] = L[name] end end)
-- The parts that come up with the map when it's revealed: { [part] = true } (the picture asks too).
function Kit.RevealParts()
	local on = {}
	for _, key in ipairs(PARTS) do on[key] = Kit.InText("minimapRevealParts", key) end
	return on
end
-- The header's parts this client has.
local function PartsHere()
	local has, here = {}, {}
	for _, entry in ipairs(ns.managed or {}) do if entry.group then has[entry.group] = true end end
	for _, key in ipairs(PARTS) do if has[key] and Kit.Item(key) then here[#here + 1] = key end end
	return here
end
local function Zones()
	local list = {}
	for id in (DB().minimapKeepZones or ""):gmatch("%d+") do list[#list + 1] = tonumber(id) end
	return list
end
local function ZoneName(id)
	local ok, info = pcall(C_Map.GetMapInfo, id)
	return ok and type(info) == "table" and type(info.name) == "string" and info.name or ("(%d)"):format(id)
end
local KEEP = { "handleMinimap", "minimapKeepOpen" }
local function KeepFields()
	local also, chips = Kit.Also(Kit.List({ "minimapIndoors", L["Indoors"], L["Keeps the minimap up indoors during CineMode."] },
		{ "minimapKeepQuest", L["Tracking a quest"], L["Keeps the minimap up while you track a quest."] },
		ns.HasPreyHunts() and { "minimapKeepPrey", L["Hunting your prey"], L["Keeps the minimap up while you hunt your prey."] } or nil), KEEP)
	-- In these zones, and Tracking: on while anything's picked; off keeps what was, to come back.
	local ZONES, tracks = { "minimapKeepZones" }, {}
	for _, kind in ipairs(ns.TRACKING_KINDS) do tracks[#tracks + 1] = kind.key end
	local function AddZone()
		local here = ns.CurrentZoneMap()
		if not here then return end
		local list = Zones()
		for _, id in ipairs(list) do if id == here then return end end
		list[#list + 1] = here
		DB().minimapKeepZones = table.concat(list, ", ")
	end
	local function InZones() return not S.Held(KEEP) and #Zones() > 0 end
	local function Tracking()
		if S.Held(KEEP) then return false end
		for _, key in ipairs(tracks) do if DB()[key] then return true end end
		return false
	end
	local function ZonesOff()
		if #Zones() > 0 then S.Stash("also:zones", ZONES) end
		DB().minimapKeepZones = ""
	end
	local function TracksOff()
		if Tracking() then S.Stash("also:tracking", tracks) end
		for _, key in ipairs(tracks) do DB()[key] = false end
	end
	also[#also + 1] = { id = "zones", switch = KEEP, paths = ZONES, off = ZonesOff, says = function() return #Zones() > 0 and L["In these zones"] or nil end }
	also[#also + 1] = { id = "tracking", switch = KEEP, paths = tracks, off = TracksOff,
		says = function() return Tracking() and L["Tracking"] or nil end }
	local list = chips.items
	list[#list + 1] = { text = L["In these zones"], tip = L["Keeps the minimap up in the zones listed here."], on = InZones, click = function(on)
		if not on then return ZonesOff() end
		S.Need(KEEP, "zones")
		if #Zones() == 0 and not (S.Unstash("also:zones", ZONES) and #Zones() > 0) then AddZone() end
	end }
	list[#list + 1] = { text = L["Tracking"], tip = L["Keeps the minimap up while the ticked tracking is on."], on = Tracking, click = function(on)
		if not on then return TracksOff() end
		S.Need(KEEP, "tracking")
		if not Tracking() then S.Unstash("also:tracking", tracks) end
		if not Tracking() then for _, key in ipairs(tracks) do DB()[key] = true end end
	end }
	chips.records = { "rowWas|also:zones", "rowWas|also:tracking" }
	local kinds = {}
	for _, kind in ipairs(ns.TRACKING_KINDS) do kinds[#kinds + 1] = { kind.key, TRACK_NAMES[kind.kind] or kind.kind } end
	local after, kept = Kit.OffAtZero("minimapKeepQuestFor", 1)
	return also, chips, Kit.Slider("minimapKeepQuestFor", L["Only after progress"], 0, 10, 1, Kit.Zero(L["Off"], Kit.Minutes),
		{ whenOnly = true, need = Kit.Get("minimapKeepQuest", KEEP), off = after, records = kept,
			tip = L["How long the minimap stays up after quest progress. Set to Off to keep it up."] }),
	{ kind = "list", key = "minimapKeepZones", label = L["In these zones"], whenOnly = true, need = InZones, tip = L["Keeps the minimap up in the zones listed here."],
		items = function()
			local zones = {}
			for i, id in ipairs(Zones()) do
				zones[i] = { text = ZoneName(id), remove = function()
					local left = Zones()
					table.remove(left, i)
					DB().minimapKeepZones = table.concat(left, ", ")
				end }
			end
			return zones
		end, add = AddZone, addText = function()
			local here = ns.CurrentZoneMap()
			return here and L["Add %s"]:format(ZoneName(here)) or L["Add this zone"]
		end },
	{ kind = "chips", label = L["Tracking"], whenOnly = true, need = Tracking, items = Kit.Flags(kinds) },
	{ kind = "works", whenOnly = true, need = Tracking, name = L["Tracking"],
		row = { key = ns.MINIMAP_TRACKING_ROW, label = L["Tracking"], alone = true, tip = L["Where gathering tracking keeps the minimap up."] } }
end

-- What brings the hidden map up. byCursor: this client finds dots by the pointer (Nearby Dots, an event of its own).
local function RevealEvent(byCursor, questsOnly)
	local sweep = ns.CanSweepMinimap()
	local list = Kit.List({ "minimapRevealOnPing", L["Pings"], L["Shows the minimap when someone pings it."] },
		sweep and { "minimapRevealNodes", L["Nearby ore, herbs and treasure"], L["Shows the minimap while a vein, herb or chest is on it."] },
		(sweep or questsOnly) and { "minimapRevealTurnIns", L["Quest turn-ins"], L["Shows the minimap while the spot to hand in a finished quest is on it."] },
		(sweep or questsOnly) and { "minimapRevealAreas", L["Quest areas"], L["Shows the minimap while one of your quest areas is on it."] },
		sweep and { "minimapRevealIcons", L["Other icons"], L["Shows the minimap while another named icon is on it."] },
		(sweep or byCursor) and { "minimapRevealMapPin", L["Map pin"], L["Shows the minimap while your map pin is on it."] },
		ns.QuestGiversPossible and ns.QuestGiversPossible()
			and { "minimapQuestGivers", L["Quest givers nearby"], L["Shows the minimap while a quest giver is near you."] },
		ns.QuestieMinimapPossible and ns.QuestieMinimapPossible() and { "minimapQuestie", L["Use Questie DB"],
			L["Shows the minimap while one of Questie's quest icons is on it."],
			dim = function() return not ns.QuestieLoaded() and L["Needs Questie: it isn't loaded."] or nil end })
	local event = { id = "reveal", switch = "handleMinimap", label = L["Reveal"], tip = L["What brings the hidden minimap up for a while."],
		of = { "minimap" }, shows = {}, settingId = "handleMinimap" }
	for i, each in ipairs(list) do event.shows[i] = each[1] end
	event.says = Kit.EventSays(event)
	local with = {}
	for _, key in ipairs(PartsHere()) do
		with[#with + 1] = { text = Kit.Item(key).label, on = function() return Kit.InText("minimapRevealParts", key) end,
			click = function(on) Kit.SetInText("minimapRevealParts", PARTS, key, on) end }
	end
	local function Nodes() return DB().minimapRevealNodes end
	local ICONS = { "ore", "herb" }
	local function Icon(key, text)
		return { text = text, tip = L["Shows the herb or ore icon on the ticked kinds of nodes."], on = function() return Kit.InText("minimapNodeIcons", key) end,
			click = function(on) Kit.SetInText("minimapNodeIcons", ICONS, key, on) end }
	end
	event.fields = Kit.List({ kind = "chips", label = L["Show"], items = Kit.Flags(list, { event = event }) },
		(sweep or byCursor) and ns.SPFLoaded and ns.SPFLoaded() and Kit.Switch("minimapRevealMapPinSkipSPF", L["Not for Shortest Path"],
			L["Shortest Path Forever's journey pin doesn't show the minimap."], { need = function() return DB().minimapRevealMapPin end }) or nil,
		sweep and { kind = "menu", key = "minimapNodeMark", label = L["Mark where it is"], need = Nodes,
			tip = L["How a found vein, herb or chest is marked on the minimap."], choices = { { value = "mark", text = L["Our mark (no sound)"] },
				{ value = "ping", text = L["Ping"] }, { value = "off", text = L["Off"] } } } or nil,
		sweep and { kind = "chips", label = L["Node icons"], need = Nodes, records = { "minimapNodeIcons" },
			items = { Icon("ore", L["Ore"]), Icon("herb", L["Herbs"]) } } or nil,
		{ kind = "chips", found = "minimapRevealParts", label = L["With"], items = with, records = { "minimapRevealParts" },
			tip = L["Which parts come up with the minimap when it's revealed."] })
	event.works = { key = ns.MINIMAP_REVEAL_ROW, label = L["Works in"], alone = true }
	return event
end

-- The gathering dots' names: a list each of those that don't show their name, and that don't bring the map up.
local KINDS = { { "ore", L["Ore"] }, { "herb", L["Herbs"] }, { "treasure", L["Treasure"] } }
local KIND_NAMES, FROM = { ore = L["Ore"], herb = L["Herbs"], treasure = L["Treasure"] },
	{ builtin = L["Built in"], added = L["Added"], learned = L["Learned"] }
ns.OnLanguage(function()
	for _, kind in ipairs(KINDS) do kind[2] = L[kind[2]] end
	for _, names in ipairs({ KIND_NAMES, FROM }) do
		for key, name in pairs(names) do names[key] = L[name] end
	end
end)
local function NameSet(key)
	local set = {}
	for name in (DB()[key] or ""):gmatch("[^,]+") do
		name = name:match("^%s*(.-)%s*$")
		if name ~= "" then set[name] = true end
	end
	return set
end
local function SaveNames(key, set)
	local list = {}
	for name in pairs(set) do list[#list + 1] = name end
	table.sort(list)
	DB()[key] = table.concat(list, ",")
	if ns.BumpSettings then ns.BumpSettings() end
end
local function DotNames() return ns.DotNamesAll and ns.DotNamesAll() or {} end
-- A kind of dot brings the map up while any of its names does.
local function KindUp(kind)
	local off = NameSet("minimapDotRevealOff")
	for _, entry in ipairs(DotNames()) do if entry.kind == kind and not off[entry.name] then return true end end
	return false
end
local function SetKindUp(kind, on)
	local off = NameSet("minimapDotRevealOff")
	for _, entry in ipairs(DotNames()) do if entry.kind == kind then off[entry.name] = not on or nil end end
	SaveNames("minimapDotRevealOff", off)
end
local function DotNamesList(_, line, P)
	local shown, addKind, rows = "all", "ore", {}
	local INNER = ns.ShowFields.INNER
	local head = {}
	for i, each in ipairs({ { "all", L["All kinds"] }, KINDS[1], KINDS[2], KINDS[3] }) do
		local chip = CreateFrame("Button", nil, line)
		chip.words = P.Text(chip, "GameFontHighlightSmall", each[2], "CENTER")
		chip:SetSize(math.ceil(chip.words:GetStringWidth()) + 20, 23)
		chip:SetPoint("TOPLEFT", i == 1 and 28 or 0, i == 1 and -5 or 0)
		if i > 1 then
			chip:ClearAllPoints()
			chip:SetPoint("LEFT", head[i - 1], "RIGHT", 6, 0)
		end
		chip.kind, chip.searchSkip = each[1], true
		chip:SetScript("OnClick", function()
			shown = each[1]
			P.Layout()
		end)
		ns.SoftChipHover(chip)
		head[i] = chip
	end
	local count = P.Text(line, "GameFontDisableSmall", "", "TOPRIGHT", -14)
	count:SetPoint("TOPRIGHT", -14, -11)
	local TICKS = { { "nameIt", "minimapDotNameOff", L["Name it"], L["Shows this name beside the minimap."], -150 },
		{ "reveal", "minimapDotRevealOff", L["Reveal"], L["This node brings the minimap up."], -84 } }
	for _, tick in ipairs(TICKS) do
		local text = P.Text(line, "GameFontDisableSmall", tick[3], "TOPRIGHT", tick[5])
		text:SetPoint("TOPRIGHT", tick[5], -34)
	end
	local function Row(i)
		if rows[i] then return rows[i] end
		local row = CreateFrame("Frame", nil, line)
		row:SetSize(INNER, 24)
		row:SetFrameLevel(line:GetFrameLevel() + 1)
		row.searchSkip = true
		row.name = P.Text(row, "GameFontHighlightSmall", "", "LEFT", 28)
		row.from = P.Text(row, "GameFontDisableSmall", "", "LEFT", 250)
		for _, tick in ipairs(TICKS) do
			local sw = CreateFrame("Button", nil, row)
			ns.MakeSwitchLook(sw, 36, 18)
			sw:SetPoint("RIGHT", tick[5] + 2, 0)
			sw.noSettingId = true
			P.kit.Tooltip(sw, tick[4])
			sw:SetScript("OnClick", function()
				local set = NameSet(tick[2])
				set[row.entry.name] = not set[row.entry.name] or nil
				SaveNames(tick[2], set)
				P.Touched()
			end)
			row[tick[1]] = sw
		end
		row.x = CreateFrame("Button", nil, row)
		row.x:SetSize(24, 20)
		row.x:SetPoint("RIGHT", -14, 0)
		row.x.words = P.Text(row.x, "GameFontNormalSmall", "x", "CENTER")
		P.kit.Tooltip(row.x, L["Remove"])
		row.x:SetScript("OnClick", function()
			local db, entry, kept = DB(), row.entry, {}
			local key = entry.from == "added" and "minimapDotAdded" or "minimapDotLearned"
			for part in (db[key] or ""):gmatch("[^;]+") do
				local kind, name = part:match("^(%a+)~([^~]+)")
				if not (kind == entry.kind and name == entry.name) then kept[#kept + 1] = part end
			end
			db[key] = table.concat(kept, ";")
			P.Touched()
		end)
		rows[i] = row
		return row
	end
	local foot = CreateFrame("Frame", nil, line)
	foot:SetSize(INNER, 32)
	foot:SetFrameLevel(line:GetFrameLevel() + 1)
	local box = Kit.Box(P, foot, 200, L["Add a name"])
	box:SetPoint("LEFT", 28, 0)
	box.noSettingId, box.settingKey, box.searchLabel = true, "minimapDotAdded", L["Add a name"]
	local kindButton, add = ns.PanelButton(foot), ns.PanelButton(foot)
	kindButton:SetSize(90, 24)
	kindButton:SetPoint("LEFT", box, "RIGHT", 8, 0)
	kindButton:SetText(KIND_NAMES[addKind])
	kindButton:SetScript("OnClick", function()
		addKind = addKind == "ore" and "herb" or addKind == "herb" and "treasure" or "ore"
		kindButton:SetText(KIND_NAMES[addKind])
	end)
	add:SetSize(70, 24)
	add:SetPoint("LEFT", kindButton, "RIGHT", 8, 0)
	add:SetText(L["Add"])
	local function Add()
		local name = box:GetText():gsub("[~;,]", ""):match("^%s*(.-)%s*$")
		box:SetText("")
		box:ClearFocus()
		if name == "" then return end
		for _, entry in ipairs(DotNames()) do if entry.kind == addKind and entry.name:lower() == name:lower() then return end end
		local db, entry = DB(), addKind .. "~" .. name
		db.minimapDotAdded = (db.minimapDotAdded or "") ~= "" and db.minimapDotAdded .. ";" .. entry or entry
		P.Touched()
	end
	add:SetScript("OnClick", Add)
	box:SetScript("OnEnterPressed", Add)
	for _, each in ipairs({ box, add }) do P.kit.Tooltip(each, L["Type a node's name as the game shows it, then pick its kind."]) end
	P.kit.Tooltip(kindButton, L["Click to pick ore, herb or treasure."])
	return function()
		local all = DotNames()
		table.sort(all, function(a, b)
			if a.kind ~= b.kind then return a.kind < b.kind end
			return a.name < b.name
		end)
		-- (Same width, same kind: shown as either in game. Learned ones keep their own measured width.)
		local widths, same, n = {}, 0, 0
		for _, entry in ipairs(all) do
			local w = entry.from == "learned" and entry.width or (ns.DotNameSize and ns.DotNameSize(entry.name))
			entry.w = w and entry.kind .. ("%.0f"):format(w * 2)
			if entry.w then widths[entry.w] = (widths[entry.w] or 0) + 1 end
		end
		local nameOff, upOff, y = NameSet("minimapDotNameOff"), NameSet("minimapDotRevealOff"), 50
		for _, entry in ipairs(all) do
			if shown == "all" or entry.kind == shown then
				n = n + 1
				local row, twin = Row(n), entry.w and widths[entry.w] > 1
				if twin then same = same + 1 end
				row.entry = entry
				row.name:SetText(twin and entry.name .. " |cffffd100!|r" or entry.name)
				row.from:SetText(KIND_NAMES[entry.kind] .. S.DOT .. (FROM[entry.from] or entry.from))
				ns.PaintSwitchLook(row.nameIt, not nameOff[entry.name])
				ns.PaintSwitchLook(row.reveal, not upOff[entry.name])
				row.x:SetShown(entry.from ~= "builtin")
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", 0, -y)
				row:Show()
				y = y + 24
			end
		end
		for i = n + 1, #rows do rows[i]:Hide() end
		count:SetText(L["%d names, %d of them too alike to tell apart"]:format(n, same))
		for _, chip in ipairs(head) do
			ns.PaintSoftChip(chip, chip.kind == shown, 11)
		end
		foot:ClearAllPoints()
		foot:SetPoint("TOPLEFT", 0, -y)
		return y + 36
	end
end
local function DotsEvent()
	local open = false
	local event = { id = "dots", switch = "handleMinimap", flag = "minimapNodesByCursor", settingId = "minimapNodesByCursor", of = { "minimap" },
		label = L["Nearby Dots"], tip = L["Shows the minimap while a gathering dot is near you."] .. " "
			.. L["A workaround: it scans the hidden minimap for dots and their names by briefly moving it under your mouse."] }
	local function Names() return DB().minimapDotNames end
	local show, ping = {}, {}
	for _, kind in ipairs(KINDS) do
		show[#show + 1] = { text = kind[2], need = Names, on = function() return KindUp(kind[1]) end, click = function(on) SetKindUp(kind[1], on) end }
	end
	show[#show + 1] = { key = "minimapDotUnknown", text = L["Dots it can't name"], tip = L["What a dot does when no name you know fits it."], need = Names,
		on = function() return DB().minimapDotUnknown ~= "skip" end, click = function(on) DB().minimapDotUnknown = on and "reveal" or "skip" end }
	for _, kind in ipairs(ns.DOT_PING_KINDS) do
		ping[#ping + 1] = { text = KIND_NAMES[kind] or L["Dots it can't name"], tip = kind == "unknown" and L["A dot it can't tell the kind of."] or nil,
			on = function() return Kit.InText("minimapDotPing", kind) end, click = function(on) Kit.SetInText("minimapDotPing", ns.DOT_PING_KINDS, kind, on) end }
	end
	event.fields = Kit.List(
		{ kind = "chips", label = L["Show"], items = show, need = Names, records = { "minimapDotRevealOff", "minimapDotNameOff", "minimapDotAdded", "minimapDotLearned" } },
		Kit.Switch("minimapDotNames", L["Show ore and herb names by the minimap"], L["Shows which ore or herb the dot is, beside the minimap."]),
		Kit.Switch("minimapDotGatherOnly", L["Only nodes you can gather"], L["A node your skill can't gather doesn't bring the minimap up."], { need = Names }),
		{ kind = "chips", label = L["Ping the dot it finds"], items = ping, records = { "minimapDotPing" },
			tip = L["Pings the minimap where a dot shows up; your group sees it."] .. " " .. L["Only while the minimap is faded."] },
		Kit.Switch("minimapDotSwitch", L["Switch Find Herbs and Find Minerals"], L["Turns on the other one each time you've moved 15 yards."]),
		-- (Dev copy only, the user 2026-12-21: scans the minimap under the faded one. Off again at every login.)
		ns.MinimapCopyDots and { kind = "switch", label = "|cffff2020(DEV)|r Try the copy scan", get = function() return ns.MinimapCopyIsScanning() end,
			set = function(on) ns.MinimapCopyDots(on) end } or nil,
		{ kind = "link", text = L["Dot names"], tip = L["The ore, herb and treasure names it knows, and what each one does."], need = Names,
			click = function()
				open = not open
				event.page.P.Layout()
			end },
		{ kind = "custom", need = function() return Names() and open end, make = DotNamesList })
	event.works = { key = ns.MINIMAP_DOTS_ROW, label = L["Works in"], alone = true }
	return event
end
Make["HUD:minimap"] = function(kit)
	local questsOnly = not ns.CanSweepMinimap() and ns.CanRevealQuestsOnly()
	local byCursor = questsOnly and ns.CanCursorSweepMinimap and ns.CanCursorSweepMinimap() or false
	local also, chips, after, zones, tracks, works = KeepFields()
	return {
		rows = Kit.List(Kit.Row("minimap", { also = also, fields = { chips, after, zones, tracks, works,
				PartChips(L["Minimap"], PartsHere(), "^$", "minimap", PARTS) } }),
			Kit.Row("belowminimap"), Kit.Row("waypoint", { settingId = "alwaysShowWaypoint" })),
		events = Kit.List(RevealEvent(byCursor, questsOnly), byCursor and DotsEvent() or nil),
		game = ns.isForever and ns.QuestPOIs and function(_, card)
			local frame = ns.QuestPOIFrame(card.host, 400)
			if frame then card:Part(Kit.Framed(kit, card, frame)) end
		end or nil,
		folded = { minimapKeepOpen = "minimap" },
	}
end

-- Objective Tracker ---------------------------------------------------------------------------------------------
Make["HUD:quests"] = function()
	local SW = "handleQuests"
	local timers = ns.isRetail and L["Show timers in the objective tracker while one is running"] or L["Quest timer"]
	local also, chips = Kit.Also({ { "questTimerShow", timers, ns.isRetail and L["Keeps the objective tracker's timers up while one is running."]
		or L["Keeps the quest timer up while a timed quest counts down."] } }, SW)
	also[1].says = function() return DB().questTimerShow and L["Quest timer"] or nil end
	local scenario = C_ScenarioInfo and C_ScenarioInfo.GetScenarioStepInfo
	local list = Kit.List({ "questRevealOnAccept", L["New quest"], L["Accepting a quest shows the objective tracker."] },
		{ "questRevealOnProgress", L["Quest progress"], L["Quest progress shows the objective tracker."] },
		scenario
			and { "questRevealOnScenario", L["Scenario progress"], L["Scenario progress shows the objective tracker."] } or nil)
	local update = { id = "questupdate", switch = SW, settingId = SW, label = L["Quest updates"], of = { "quests" }, shows = {},
		tip = L["What brings the hidden objective tracker up for a while."] }
	local calm = {}
	for i, each in ipairs(list) do
		update.shows[i] = each[1]
		calm[i] = { ({ questRevealOnAccept = "questAcceptCalm", questRevealOnProgress = "questProgressCalm", questRevealOnScenario = "questScenarioCalm" })[each[1]],
			each[2], L["Keeps the objective tracker up for the Calm Timer instead."], need = function() return DB()[each[1]] end }
	end
	update.fields = { { kind = "chips", label = L["Show"], items = Kit.Flags(list, { event = update }) },
		Kit.Slider("questRevealTime", L["For"], 0, 60, 1, Kit.Zero(L["Default"], Kit.Seconds),
			{ tip = L["How long a quest update keeps the objective tracker up."] }),
		{ kind = "chips", label = L["For the Calm Timer"], items = Kit.Flags(calm) },
		Kit.Switch("questRevealOnlyThat", L["Just that quest"], L["Shows just the quest that changed, not the whole tracker."]),
		Kit.Switch("questRevealCollapse", L["Close the gaps"], L["Moves that quest to the top of the tracker."],
			{ need = function() return DB().questRevealOnlyThat end }) }
	update.says = Kit.EventSays(update, "questRevealTime")
	-- (The tracker's extras: switches, no moment of theirs in the picture.)
	local function Changed() if ns.QuestSearchRefresh then ns.QuestSearchRefresh() end end
	local function Extra(key, label, tip, fields)
		for _, field in ipairs(fields) do field.set = Kit.Put(field.key, nil, nil, Changed) end
		return { id = key, flag = key, switch = SW, settingId = key, label = label, tip = tip, quiet = true, apply = Changed, fields = fields, of = {} }
	end
	local log = ns.OptionAvailable({ frames = { "QuestScrollFrame" } })
	return {
		rows = Kit.List(Kit.Row("quests", { also = also, fields = { chips } })),
		events = Kit.List(update,
			log and Extra("questSearchBox", L["Search box in objective tracker"],
				L["A magnifier on the tracker's header opens a box that lists just the matching quests."], {
				Kit.Switch("questSearchAll", L["Include untracked quests"], L["Searches also list quests you aren't tracking."]),
				Kit.Switch("questSearchKeepOpen", L["Keep open while filtered"], L["The tracker stays up while the search has text."]),
				Kit.Switch("questSearch", L["Follow the quest log search"],
					L["Typing in the Quest Log's search box lists just the matching quests in the tracker."]) }) or nil,
			log and Extra("questOthers", L["Other quests in objective tracker"], L["A section at the bottom lists the quests you aren't tracking."], {
				Kit.Switch("questOthersCollapsed", L["Start collapsed"], L["The section shows only its header until you click it."]) }) or nil),
		folded = { handleQuests = "questupdate" },
	}
end
