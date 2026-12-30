-- Interface > Nameplates & Names: one list of people, a Nameplate answer and a Name only answer for each (2026-12-26,
-- Tools/show-one-page-plan.md; the look since 2026-12-27: Tools/plates-names-clearer-mock.src.html). The settings are the two old pages' own
-- (plate<column><kind>, name<column><key>, their rules), read and written by UI/ShowRow.lua; the lines by UI/ShowKit.lua.
-- What the game's own options hold back is asked of ns.follow (Plates/FollowGame.lua), never worked out here.
-- Cost: nothing outside the open page. Opened: a line and two buttons for each of up to 21 people; what an answer opens is
-- made at its first opening. A click or a changed game option: each line read again (~40 short reads), the picture's 3
-- people. The picture has a 3D model a person, 3 as a rule (an animal beside them once a line asks for it), only on screen.
local _, ns = ...
local L, S, Kit = ns.L, ns.ShowRow, ns.ShowPageKit
if not (Kit and ns.ShowPicture) then return end

local W = ns.CARD_WIDTH - 8
local PLATE_X, NAME_X = math.floor(W * 0.405), math.floor(W * 0.705)
local CELL_W = NAME_X - PLATE_X - 6
local LINE_H, HEAD_H = 30, 28
local TAB = "tabOn:Nameplates:"
local GOLD, SAID, NEVER, OFF = { 1, 0.82, 0 }, { 0.84, 0.84, 0.85 }, { 0.52, 0.52, 0.55 }, { 1, 0.42, 0.35 }
local MOOT = 0.42 -- (how much of a cell shows that changes nothing now)
local SIDES = { "plates", "names" }
local function DB() return ns.GetDB() end

-- The people: key, name, its Nameplate row, its Name row, the line it belongs under.
local function People()
	local function Group(key, label, plateTab, nameTab, list) return { key = key, label = label, plateTab = TAB .. plateTab, nameTab = TAB .. nameTab, list = list } end
	local friendly = {
		{ "group", L["Group members"], "GroupMembers", "GroupMembers" },
		{ "gminions", L["Minions"], "GroupMinions", "GroupMinions", "group" },
		{ "friends", L["Friendly players"], "Friends", "Friends" },
		{ "fighting", L["While fighting"], "FriendsFighting", "FriendsFighting", "friends" },
		{ "fminions", L["Minions"], "FriendlyMinions", "FriendlyMinions", "friends" },
	}
	if ns.RECENT_ALLIES_ON then friendly[#friendly + 1] = { "allies", L["Recent allies"], "RecentAllies", "RecentAllies" } end
	if ns.TRP3_NAMES_ON then friendly[#friendly + 1] = { "trp", L["TRP3 players"], "TRP3Players", "TRP3Players" } end
	friendly[#friendly + 1] = { "pet", L["Your pet"], "MyPet", nil }
	friendly[#friendly + 1] = { "self", L["My name"], nil, "Self" }
	return {
		Group("", nil, "Target", "NamesTarget", { { "target", L["Target"], "YourTarget", "YourTarget" },
			{ "mouse", L["Mouseover"], "YourMouseover", "YourMouseover" } }),
		Group("Enemy", L["Enemy"], "Enemy", "Names", {
			{ "near", L["Nearby enemies"], "NearbyEnemies", nil },
			{ "enemies", L["Enemy players"], "Enemies", "Enemies" },
			{ "eminions", L["Minions"], "EnemyMinions", "EnemyMinions", "enemies" },
			{ "hostile", L["Hostile NPCs"], "EnemyNPCs", "HostileNPCs" },
			{ "minor", L["Minor"], "EnemyMinor", nil, "hostile" },
			{ "neutral", L["Neutral NPCs"], "NeutralNPCs", "NeutralNPCs" },
			{ "nminor", L["Minor"], "NeutralMinor", nil, "neutral" },
			{ "critters", L["Critters and pets"], nil, "Critters" } }),
		Group("Friendly", L["Friendly"], "Friendly", "NamesPlayers", friendly),
		Group("NPCs", L["Friendly NPCs"], "FriendlyNPCs", "NamesService", {
			{ "npcs", L["Friendly NPCs"], "FriendlyNPCs", "FriendlyNPCs" },
			{ "service", L["Service NPCs"], "ServiceNPCs", "ServiceNPCs" } }),
	}
end
-- What a folded section calls each: who shows, not when (that's on the lines inside).
local SHORT = { near = L["Nearby"], enemies = L["Players"], eminions = L["Minions"], hostile = L["Hostile"], minor = L["Minor"],
	neutral = L["Neutral"], nminor = L["Minor"], critters = L["Critters"], group = L["Group"], gminions = L["Minions"], friends = L["Players"],
	fminions = L["Minions"], allies = L["Allies"], trp = L["TRP3 players"], pet = L["Your pet"], self = L["You"], npcs = L["NPCs"],
	service = L["Service"], fighting = L["While fighting"] }
ns.OnLanguage(function() for id, words in pairs(SHORT) do SHORT[id] = L[words] end end)
-- (Off in the game's options, said on its own line only: most people don't care, the user, 2026-12-27.)
local QUIET = { critters = true }
-- In dungeons and raids a friendly kind's plates are all on or all off: the setting each goes by.
local INSIDE = { Friends = "Friends", GroupMembers = "Friends", RecentAllies = "Friends", TRP3Players = "Friends",
	FriendsFighting = "Friends",
	FriendlyMinions = "FriendlyMinions", GroupMinions = "FriendlyMinions", MyPet = "FriendlyMinions",
	FriendlyNPCs = "FriendlyNPCs", ServiceNPCs = "FriendlyNPCs" }
local GROUPED = { GroupMembers = true, GroupMinions = true }
local OWN = {}
for _, kind in ipairs(ns.PLATE_OWN_PART_KINDS) do OWN[kind] = true end
-- Whose parts a person's plate has.
local PARTS_OF = { target = "EnemyNPCs", mouse = "EnemyNPCs", near = "EnemyNPCs", pet = "FriendlyMinions", group = "Friends",
	gminions = "FriendlyMinions", allies = "Friends", trp = "Friends", fighting = "Friends", service = "FriendlyNPCs" }

local function InsideValue(kind)
	if S.Held(TAB .. "Instances") then return "hide" end
	return DB()["plateInstance" .. kind] or "hide"
end

-- A row of the Nameplates grid (kind: "Enemies", "PartHealth", "PartFriendsHealth"...) or of the Names one, as UI/ShowRow.lua
-- reads it. fold: the old tab's switch, with no control any more.
local function Ticks(prefix, world, key, grouped, inside)
	return { combat = prefix .. "Combat" .. key, pvpfight = prefix .. "CombatPvP" .. key, enemy = prefix .. "TargetEnemy" .. key,
		friendly = prefix .. "TargetFriendly" .. key, world = prefix .. world .. key, city = prefix .. "InCities" .. key,
		flagged = prefix .. "InPvP" .. key, bg = prefix .. "InBGs" .. key, group = not grouped and prefix .. "Group" .. key or nil,
		instance = not inside and prefix .. "InInstances" .. key or nil }
end
local function Row(ruleKey, label, ticks, always, more)
	local row = { key = ruleKey, label = label, ticks = ticks, alone = true, setting = always,
		always = { get = function() return DB()[always] and true or false end, set = function(value) DB()[always] = value and true or false end },
		combat = { "combat", "pvpfight", "enemy", "friendly" }, places = {} }
	for _, word in ipairs({ "world", "city", "flagged", "bg", "group", "instance" }) do
		if ticks[word] then row.places[#row.places + 1] = word end
	end
	for name, value in pairs(more or {}) do row[name] = value end
	return row
end
local function PlateRow(kind, label, more)
	local row = Row("plate:" .. kind, label, Ticks("plate", "Cinematic", kind, GROUPED[kind], INSIDE[kind] or more and more.locked),
		"plateAlways" .. kind, more)
	if not kind:find("^Part") then
		row.heldOff = function() return ns.follow.RowOff("plate", kind) end
		if INSIDE[kind] then
			row.inside = function(facts)
				local value = InsideValue(INSIDE[kind])
				return value == "show" or value == "target" and facts.friendly or false
			end
		end
	end
	row.apply = row.apply or function()
		if S.Read(row) ~= "never" then ns.EnablePlateRow(kind) end
		ns.WarnPlatesInCombat()
	end
	return row
end
local function NameRow(key, label, group, more)
	local row = Row(ns.NameRuleKey(key), label, Ticks("name", "Keep", key), "nameAlways" .. key, more)
	row.heldOff = function() return ns.follow.RowOff("name", key) end
	local after = row.apply
	row.apply = function()
		ns.SyncNameRow(group)
		ns.WarnPlatesInCombat()
		if after then after() end
	end
	return row
end

-- The parts of a plate: { key, name, tip }. (Retail's plates have no level.)
local function PartList()
	local list = {
		{ "Health", L["Health bar"], L[" The health bar."] },
		{ "Name", L["Name"], L[" The name on the plate (the Names grid below is for names without a plate)."] },
		{ "CastBar", L["Cast bar"], L[" The cast bar."] }, { "Buffs", L["Buffs"], L[" The buffs shown on the plate."] },
		{ "Debuffs", L["Debuffs"], L[" The debuffs (and crowd control) shown on the plate."] },
		{ "RaidMarker", L["Raid marker"], L[" The raid target marker (skull, star...)."] },
		{ "Classification", L["Elite/rare icon"], L[" The elite, rare or boss icon."] },
		{ "Level", L["Level"], L[" The level."] },
		{ "Threat", L["Threat glow"], L[" The glow when a mob is targeting you or about to."] },
		{ "Highlight", L["Target highlight"], L[" The border around your target's or mouseover's plate."] },
		{ "Widgets", L["Quest/widget icons"], L[" Quest objective icons and other widgets over the plate."] },
	}
	if ns.isRetail then table.remove(list, 8) end
	for _, part in ipairs(list) do part[3] = part[3]:match("^%s*(.*)$") end
	return list
end
-- The game's own options, by column and group: { label, its settings (the first this client has), under = the one it's under }.
local GAME = {
	plates = {
		Enemy = { box = "followEnemyPlates", { L["Enemy nameplates"], { "nameplateShowEnemies" } },
			{ L["Minions"], { "nameplateShowEnemyMinions" }, under = 1 }, { L["Minor"], { "nameplateShowEnemyMinus" }, under = 1 } },
		Friendly = { box = "followFriendlyPlates", { L["Friendly players"], { "nameplateShowFriendlyPlayers", "nameplateShowFriends" } },
			{ L["Minions"], { "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyMinions" }, under = 1 } },
		NPCs = { box = "followFriendlyNPCs", { L["Friendly NPCs"], { "nameplateShowFriendlyNPCs" } } },
	},
	names = {
		Enemy = { box = "followEnemyNames", { L["Enemy players"], { "UnitNameEnemyPlayerName" } },
			{ L["Minions"], { "UnitNameEnemyMinionName" }, under = 1 }, { L["Critters and pets"], { "UnitNameNonCombatCreatureName" } },
			{ L["NPC names"], npc = "enemy" } },
		Friendly = { box = "followFriendlyNames", { L["Friendly players"], { "UnitNameFriendlyPlayerName" } },
			{ L["Minions"], { "UnitNameFriendlyMinionName" }, under = 1 }, { L["My name"], { "UnitNameOwn" } } },
		NPCs = { box = "followFriendlyNPCNames", { L["NPC names"], npc = "friendly" } },
	},
}
ns.OnLanguage(function()
	for _, side in pairs(GAME) do
		for _, group in pairs(side) do
			for _, each in ipairs(group) do each[1] = L[each[1]] end
		end
	end
end)
-- Which of them a line needs, by its place in its group's list.
local NEEDS = {
	plates = { enemies = { 1 }, eminions = { 1, 2 }, near = { 1 }, hostile = { 1 }, minor = { 1, 3 }, neutral = { 1 }, nminor = { 1, 3 },
		friends = { 1 }, group = { 1 }, allies = { 1 }, trp = { 1 }, fighting = { 1 }, pet = { 1, 2 }, fminions = { 1, 2 }, gminions = { 1, 2 },
		npcs = { 1 }, service = { 1 } },
	names = { enemies = { 1 }, eminions = { 2 }, critters = { 3 }, hostile = { 4 }, neutral = { 4 }, friends = { 1 }, group = { 1 },
		allies = { 1 }, trp = { 1 }, fighting = { 1 }, fminions = { 2 }, gminions = { 2 }, self = { 3 }, npcs = { 1 }, service = { 1 } },
}
local NPC_CHOICES = { { "NPC_NAMES_DROPDOWN_TRACKED", "Quest NPCs" }, { "NPC_NAMES_DROPDOWN_HOSTILE", "Hostile and Quest NPCs" },
	{ "NPC_NAMES_DROPDOWN_INTERACTIVE", "Hostile, Quest, and Interactive NPCs" }, { "NPC_NAMES_DROPDOWN_ALL", "All NPCs" },
	{ "NPC_NAMES_DROPDOWN_NONE", "None" } }
local function NPCWords(choice)
	local words = NPC_CHOICES[choice or 0]
	return words and (_G[words[1]] or words[2]) or L["Custom"]
end
local function GameOn(item)
	if item.npc then return select(2, ns.follow.NPCChoice(item.npc == "enemy")) == "on" end
	return ns.follow.IsOn(ns.follow.FirstHave(item[2]))
end
local function GameHas(item) return item.npc ~= nil or ns.follow.FirstHave(item[2]) ~= nil end
-- What the game has off that a column's lines go by here (nil: they don't go by it).
local function GameOff(side, group)
	local list = GAME[side][group]
	if DB()[list.box] ~= true then return nil end
	local off = {}
	for _, item in ipairs(list) do
		if GameHas(item) and not GameOn(item) and not (item.under and not GameOn(list[item.under])) then off[#off + 1] = item end
	end
	return off
end
local function FightNote()
	ns.Print(L["the game won't change nameplate and name settings in a fight: try again once it's over"])
end
local function AskGame(cvar, label, want)
	ns.AskGameSetting((want and L["This turns the game's %s on, in the game's own options, for all your characters. You can change it back here or there."]
		or L["This turns the game's %s off, in the game's own options, for all your characters. You can change it back here or there."])
		:format(label), function() if not ns.follow.SetGame(cvar, want) then FightNote() end end)
end
local function AskNPC(choice)
	ns.AskGameSetting(L["This changes the game's NPC Names to %s, in the game's own options, for all your characters. You can change it back here or there."]
		:format(NPCWords(choice)), function() if not ns.follow.SetNPCNames(choice) then FightNote() end end)
end

-- Pieces ----------------------------------------------------------------------------------------------
-- A menu at a button. list: { value, text } or { title = text } each.
local function OpenMenu(button, list, now, pick)
	ns.ContextMenu(button, function(_, root)
		for _, each in ipairs(list) do
			if each.title then
				ns.MenuTitle(root, each.title)
			elseif now then
				root:CreateRadio(each[2], function() return now() == each[1] end, function() pick(each[1]) end)
			else
				root:CreateButton(each[2], function() pick(each[1]) end)
			end
		end
	end)
end
-- Words with a small arrow that open one. how: { list = fn, get, set, says = fn, key, label, tip }.
local function MenuButton(P, parent, how)
	local button = CreateFrame("Button", nil, parent)
	button:SetHeight(22)
	button:SetFrameLevel(parent:GetFrameLevel() + 3)
	button.words = P.Text(button, "GameFontHighlightSmall", "", "RIGHT", -16)
	local arrow = button:CreateTexture(nil, "ARTWORK")
	arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	arrow:SetRotation(-math.pi / 2)
	arrow:SetSize(11, 11)
	arrow:SetPoint("RIGHT", 0, 0)
	local over = button:CreateTexture(nil, "HIGHLIGHT")
	over:SetPoint("TOPLEFT", -4, 0)
	over:SetPoint("BOTTOMRIGHT", 3, 0)
	over:SetColorTexture(1, 1, 1, 0.06)
	button:SetScript("OnClick", function(self)
		OpenMenu(self, how.list(), how.get, function(value)
			how.set(value)
			P.Touched()
			P.kit.Refresh()
		end)
	end)
	function button:Refresh()
		self.words:SetWidth(0)
		self.words:SetText(how.says())
		P.Fit(self.words, 62) -- (a long language's "Any": the heading beside it keeps its room)
		self:SetWidth(math.min(math.ceil(self.words:GetStringWidth()), 62) + 18)
	end
	if how.key then
		button.settingKey, button.searchLabel, button.searchTip = how.key, how.label, how.tip
		P.controls[how.key] = button
		P.kit.RecordKey(P.content, how.key)
	end
	if how.tip then P.kit.Tooltip(button, how.tip) end
	return button
end
local function Yards(yards)
	if yards == 0 then return L["Any"] end
	return yards == 5 and L["Melee"] or L["%d yd"]:format(yards)
end
-- The game's own options in their gold frame. only: a function giving which of the list, nil: all, with Respect over them.
local function GameBox(P, parent, side, group, only)
	local list = GAME[side][group]
	local box = CreateFrame("Frame", nil, parent)
	box:SetWidth(W - 28)
	ns.CardBox(box, { 0.1, 0.086, 0.03 }, { 0.42, 0.35, 0.12, 1 }, 8)
	local lines = {}
	local function Line(label, inset, how, wanted)
		local line = CreateFrame("Frame", nil, box)
		line:SetSize(W - 28, HEAD_H)
		line.label, line.list = label, parent.list or P.cards[1]
		line.edges = { top = line, bottom = line, left = line, right = line }
		line.text = P.Text(line, "GameFontHighlight", label, "LEFT", 14 + inset)
		line.text.searchSkip = true
		line.wanted = wanted
		if how.menu then
			line.menu = MenuButton(P, line, how.menu)
			line.menu:SetPoint("RIGHT", -14, 0)
			line.menu.searchSkip = true
		else
			line.switch = P.Switch(line, how)
			line.switch:ClearAllPoints()
			line.switch:SetPoint("RIGHT", -14, 0)
			if not how.key then line.switch.noSettingId, line.switch.searchSkip = true, true end
		end
		lines[#lines + 1] = line
		return line
	end
	local function Respected() return DB()[list.box] == true end
	local kept = {}
	if not only then
		Line(L["Respect Blizzard setting"], 0, { key = list.box, get = Respected, set = function(value) ns.follow.SetBox(list.box, value) end,
			tip = side == "plates" and L["Nameplates you have off in the game's options don't show. The rows below decide when the others do."]
				or L["Names you have off in the game's options don't show. The rows below decide when the others do."] })
	end
	for i, item in ipairs(list) do
		local function Wanted()
			if not GameHas(item) then return false end
			if only then return only(i) and not GameOn(item) end
			return Respected() and not (item.under and not GameOn(list[item.under]))
		end
		local inset = only and 0 or item.under and 32 or 16
		if item.npc then
			Line(item[1], inset, { menu = { tip = L["Your own setting, as in the game's options window."],
				list = function()
					local out = {}
					for choice in ipairs(NPC_CHOICES) do out[choice] = { choice, NPCWords(choice) } end
					return out
				end,
				get = function() return (ns.follow.NPCChoice(item.npc == "enemy")) end, set = AskNPC,
				says = function() return NPCWords((ns.follow.NPCChoice(item.npc == "enemy"))) end } }, Wanted)
		else
			local line = Line(item[1], inset, { get = function() return GameOn(item) end, tip = L["Your own setting, as in the game's options window."],
				set = function(want) AskGame(ns.follow.FirstHave(item[2]), item[1], want) end }, Wanted)
			kept[#kept + 1] = { spec = { label = item[1] }, check = line.switch, cvar = ns.follow.FirstHave(item[2]) }
		end
	end
	if side == "plates" and not only then
		local line = Line(L["Always show nameplates"], 0, { get = function() return ns.follow.IsOn(ns.follow.ALWAYS) end,
			tip = L["Your own setting, as in the game's options window."],
			set = function(want) AskGame(ns.follow.ALWAYS, L["Always show nameplates"], want) end }, Respected)
		kept[#kept + 1] = { spec = { label = L["Always show nameplates"], always = true }, check = line.switch, cvar = ns.follow.ALWAYS }
	end
	-- (The tests' handle on them: Tools/offline/gamesettingask.lua.)
	if not only then
		ns.follow.edits = ns.follow.edits or {}
		ns.follow.edits[list.box] = kept
	end
	function box.Fit()
		local y = 4
		for _, line in ipairs(lines) do
			local shown = not line.wanted or line.wanted()
			line:SetShown(shown)
			if shown then
				line:ClearAllPoints()
				line:SetPoint("TOPLEFT", 0, -y)
				y = y + HEAD_H
				if line.switch then line.switch:Refresh() else line.menu:Refresh() end
			end
		end
		box:SetHeight(y + 4)
		return y + 4
	end
	box.lines = lines
	return box
end

-- An answer in its cell: what doesn't fit is a count ("In PvP combat +3"), the whole of it on hover. (Only as it changes.)
local function SayIn(cell, words)
	if cell.full == words then return end
	cell.full = words
	local text, room, more = cell.words, CELL_W - 14, 0
	text:SetText(words)
	local kept = words
	while (text:GetUnboundedStringWidth() or 0) > room do
		local less = kept:match("^(.+)" .. S.DOT) -- (all but the last)
		if not less then break end
		kept, more = less, more + 1
		text:SetText(kept .. " +" .. more)
	end
	cell.short = more > 0
end

-- Set to show, and the game's own options hold it off. (Set to Never: nothing to say.)
local function Stuck(row) return row.heldOff ~= nil and row.heldOff() and S.Read(row) ~= "never" or false end

-- The page's own state ------------------------------------------------------------------------------------
local function ColumnOn(side)
	if side == "plates" then return DB().handlePlates ~= false end
	return DB().handleNames ~= false
end
local function HeldBack() return DB().handlePlates == false and DB().namesAlone == false end
local function Dead(side) return not ColumnOn(side) or side == "names" and HeldBack() end

local function Build(P, page)
	local kit, groups = P.kit, page.groups
	local folds, sides, headings, persons = {}, {}, {}, {}
	page.persons = persons
	P.gameOpen = nil -- (the one game box open, under + More: "plates|Enemy")
	for _, group in ipairs(groups) do folds[group.key] = { id = "Nameplates/list/" .. group.key, open = false } end
	-- (One section open at a time. Saved open from before, more than one: the first.)
	local function Unfolded(group)
		if group.key == "" then return true end
		for _, each in ipairs(groups) do
			if each.key ~= "" and kit.SectionState.Restore(folds[each.key]) then return each == group end
		end
		return false
	end
	local function Fold(group, open)
		for _, each in ipairs(groups) do
			local fold, want = folds[each.key], open and each == group or false
			if each.key ~= "" and (kit.SectionState.Restore(fold) and true or false) ~= want then kit.SectionState.Save(fold, want) end
		end
	end
	local function OpenGame(id)
		P.gameOpen = P.gameOpen ~= id and id or nil
		if P.gameOpen then P.moreOpen = true end
		for _, card in ipairs(P.cards) do card.open = nil end
		P.Layout()
		kit.Refresh()
	end

	P.OpenGame, P.Fold = OpenGame, Fold
	function P.Unfold() for _, fold in pairs(folds) do fold.restored = nil end end -- (sections saved open elsewhere: the lab's)

	-- Over the list, while true: why nothing shows, and what fixes it.
	local warn = P.Card({ bare = true, when = function()
		return DB().handleNames ~= false and HeldBack() or DB().handlePlates ~= false and GetCVar(ns.follow.ALWAYS) == "0"
	end })
	local note = CreateFrame("Frame", nil, warn.host)
	note:SetSize(W, 34)
	note.label, note.edges = "", { top = note, bottom = note, left = note, right = note }
	note.text = P.Text(note, "GameFontHighlightSmall", "", "LEFT", 14)
	note.text:SetTextColor(1, 0.55, 0.3)
	note.text:SetWidth(W - 170)
	note.text:SetJustifyH("LEFT")
	note.text:SetWordWrap(true)
	note.text.searchSkip = true
	note.show = ns.PanelButton(note)
	note.show:SetText(L["Show names"])
	note.show:SetSize(math.max(110, note.show:GetTextWidth() + 24), 22)
	note.show:SetPoint("RIGHT", -14, 0)
	kit.Tooltip(note.show, L["Shows names in CineMode with Nameplates off too, except in dungeons and raids."])
	note.show:SetScript("OnClick", function()
		DB().namesAlone = true
		ns.BumpSettings()
		P.Touched()
		kit.Refresh()
	end)
	warn:Part(note)
	note.switch = P.Switch(note, { get = function() return ns.follow.IsOn(ns.follow.ALWAYS) end, label = L["Always show nameplates"],
		set = function(want) AskGame(ns.follow.ALWAYS, L["Always show nameplates"], want) end })
	note.switch:SetPoint("RIGHT", -14, 0)
	note.switch.noSettingId, note.switch.searchSkip = true, true
	note.fit = function()
		local names = DB().handleNames ~= false and HeldBack()
		note.text:SetText(names and L["Names don't show while Nameplates is off."]
			or L["Blizzard's Always Show Nameplates is off, so nameplates only show in combat."])
		note.show:SetShown(names)
		note.switch:SetShown(not names)
		return math.max(34, math.ceil(note.text:GetStringHeight()) + 12)
	end
	ns.namesHeldNote = { button = note.show, IsShown = function() return note:IsVisible() and note.show:IsShown() end } -- (Tools/offline/namesaloneswitch.lua)

	local card = P.Card()
	-- The columns' names and their switches.
	local head = CreateFrame("Frame", nil, card.host)
	head:SetSize(W, 34)
	head.label = ""
	head.edges = { top = head, bottom = head, left = head, right = head }
	card:Part(head)
	for _, side in ipairs(SIDES) do
		local x, plates = side == "plates" and PLATE_X or NAME_X, side == "plates"
		local words = P.Text(head, "GameFontNormal", plates and L["Nameplate"] or L["Name only"], "LEFT", x + 8)
		words.searchSkip = true
		P.Fit(words, CELL_W - 58)
		local key = plates and "handlePlates" or "handleNames"
		local switch = P.Switch(head, { key = key, label = plates and L["Nameplates"] or L["Names"],
			tip = plates and L["Lets CineMode fade nameplates as this page says."] or L["Lets CineMode hide names over heads as this page says."],
			set = function(value)
				DB()[key] = value
				if plates then
					if value and ns.EnsurePlateRows then ns.EnsurePlateRows() end
					ns.WarnPlatesInCombat()
				elseif value then
					DB().namesAlone = true -- (turned on by you: names with nameplates off too, Migrations.lua's ns.NamesAloneKeep)
				end
				P.gameOpen = nil
			end })
		switch:ClearAllPoints()
		switch:SetPoint("LEFT", x + CELL_W - 44, 0)
		sides[side] = switch
	end
	head.fit = function() for _, side in ipairs(SIDES) do sides[side]:Refresh() end return 34 end

	-- One answer in the list: a click opens it under the line.
	local function Cell(line, side, row, label)
		local cell = CreateFrame("Button", nil, line)
		cell:SetSize(CELL_W, 24)
		cell:SetPoint("LEFT", side == "plates" and PLATE_X or NAME_X, 0)
		cell:SetFrameLevel(line:GetFrameLevel() + 2)
		cell.lit = CreateFrame("Frame", nil, cell)
		cell.lit:SetAllPoints()
		cell.lit:SetFrameLevel(line:GetFrameLevel() + 1)
		ns.CardBox(cell.lit, { 0.29, 0.24, 0.07 }, { 0, 0, 0, 0 }, 7)
		cell.lit:Hide()
		local over = cell:CreateTexture(nil, "HIGHLIGHT")
		over:SetPoint("TOPLEFT", 2, -1)
		over:SetPoint("BOTTOMRIGHT", -2, 1)
		over:SetColorTexture(1, 1, 1, 0.06)
		cell.words = P.Text(cell, "GameFontHighlightSmall", "", "LEFT", 8)
		cell.words:SetWidth(CELL_W - 14)
		cell.words:SetJustifyH("LEFT")
		cell.words.searchSkip = true
		cell.row, cell.side = row, side
		cell.RowId = function() return row.key end
		cell.searchLabel, cell.searchTip = label .. ": " .. (side == "plates" and L["Nameplate"] or L["Name only"]), row.tip
		cell.searchEdges = { top = line, bottom = line, left = cell, right = cell }
		cell.searchAlways = true
		cell:SetScript("OnClick", function() P.OpenSide(line, side) end)
		cell:SetScript("OnEnter", function(self)
			local cut = self.short or self.words:IsTruncated()
			if not cut and not self.moot then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(label, 1, 1, 1)
			if cut then GameTooltip:AddLine(self.full, nil, nil, nil, true) end
			if self.moot then GameTooltip:AddLine(L["Its nameplate already has the name in it."], nil, nil, nil, true) end
			GameTooltip:Show()
		end)
		cell:SetScript("OnLeave", GameTooltip_Hide)
		P.controls["row:" .. row.key] = cell
		return cell
	end
	-- A person: the name, the two answers, what each opens. rows: { plates = row, names = row }.
	local function Person(group, id, label, rows, kin, when)
		local line = card:Line(label, { opens = true, when = when or function() return Unfolded(group) end })
		line:SetHeight(LINE_H)
		line.person, line.rows, line.group, line.cells = id, rows, group, {}
		line.chev:SetAlpha(0)
		line.over:SetAlpha(0)
		line.opened:SetAlpha(0)
		line.text:ClearAllPoints()
		local inset = kin and 48 or group.key ~= "" and 30 or 14
		line.text:SetPoint("LEFT", inset, 0)
		P.Fit(line.text, PLATE_X - 6 - inset)
		line.text.searchSkip = true
		line.side = rows.plates and "plates" or "names"
		line:SetScript("OnClick", function() P.OpenSide(line, line.side) end)
		P.lineOf[id] = line
		persons[#persons + 1] = line
		for _, side in ipairs(SIDES) do
			local row = rows[side]
			if row then
				row.page = page
				P.rowOf[row.key] = row
				S.Known(row)
				S.GateRow(row)
				P.RecordRow(row)
				P.RecordFields(row.fields)
				P.lineOf[row.key] = line
				line.cells[side] = Cell(line, side, row, label)
				local part = P.OpenPart(line, P.RowBody(line, row))
				part.when = function() return line.side == side end
				part.searchAlways = true
				part.openSection = function() P.OpenSide(line, side, true) end
			end
		end
		line.sub.host.openSection = nil
		-- (Found, /cine find row:plate:Friends: its section unfolded, as a click on the heading does. The page opened with
		-- the section folded and the glow on a hidden line, every line's, 2026-12-27.)
		line.openWhenHidden = true
		line.openSection = function()
			if Unfolded(group) then return end
			Fold(group, true)
			if card.open and card.open.group.key ~= "" and card.open.group ~= group then card.open = nil end
			P.Layout()
			kit.Refresh()
		end
		return line
	end
	function P.OpenSide(line, side, stay)
		local open = card.open ~= line or line.side ~= side
		if not open and stay then return end
		if open and line.group.key ~= "" then Fold(line.group, true) end
		line.side, line.row = side, line.rows[side]
		P.gameOpen = nil
		if open and line.person == "target" and page.NeedTarget then page.NeedTarget() end
		P.Open(line, open)
		if open then P.RevealLine(line) end
	end

	-- (What a column goes by in a section, as a button that opens its game box: under + More.)
	local function GameButton(parent, side, group)
		local id = side .. "|" .. group
		local button = CreateFrame("Button", nil, parent)
		button:SetSize(CELL_W, 23)
		button:SetFrameLevel(parent:GetFrameLevel() + 2)
		ns.CardBox(button, { 0.1, 0.086, 0.03 }, { 0.42, 0.35, 0.12, 1 }, 7)
		button.words = P.Text(button, "GameFontHighlightSmall", "", "LEFT", 8)
		button.words:SetWidth(CELL_W - 26)
		button.words:SetJustifyH("LEFT")
		button.chev = P.Text(button, "GameFontNormalSmall", ">", "RIGHT", -8)
		button.searchSkip = true
		button:SetScript("OnClick", function() OpenGame(id) end)
		kit.Tooltip(button, side == "plates" and L["Nameplates you have off in the game's options don't show. The rows below decide when the others do."]
			or L["Names you have off in the game's options don't show. The rows below decide when the others do."])
		function button.Paint()
			local off = GameOff(side, group)
			local words
			if not off then
				words = "|cff8d8d92" .. L["Not respected"] .. "|r"
			elseif #off > 0 then
				local gone, npc = {}, nil
				for _, item in ipairs(off) do
					if item.npc and (ns.follow.NPCChoice(item.npc == "enemy")) ~= 5 then npc = item else gone[#gone + 1] = item[1] end
				end
				words = #gone > 0 and ("|cffff6040%s:|r %s"):format(L["Off in game"], table.concat(gone, ", "))
					or ("%s: |cffffd100%s|r"):format(L["NPC names"], NPCWords((ns.follow.NPCChoice(npc.npc == "enemy"))))
			elseif side == "plates" and not ns.follow.IsOn(ns.follow.ALWAYS) then
				words = "|cffffd100" .. L["On, in fights only"] .. "|r"
			else
				words = "|cff40e040" .. L["On"] .. "|r"
			end
			button.words:SetText(words)
			button.chev:SetText(P.gameOpen == id and "v" or ">")
			button:SetAlpha(Dead(side) and 0.4 or 1)
		end
		return button, id
	end
	-- (A line with the two of them, and the box of the open one under it.)
	local function GameLine(list, group)
		local line = CreateFrame("Frame", nil, list.host)
		line:SetSize(W, HEAD_H)
		list:Part(line)
		line.buttons, line.boxes = {}, {}
		for _, side in ipairs(SIDES) do
			local button, id = GameButton(line, side, group)
			button:SetPoint("TOPLEFT", side == "plates" and PLATE_X or NAME_X, -3)
			line.buttons[side] = button
			line.boxes[side] = { id = id, side = side }
		end
		-- (Found by a search or /cine find, its box is opened.)
		function line.FitGame(height)
			for _, side in ipairs(SIDES) do
				line.buttons[side].Paint()
				local each = line.boxes[side]
				if P.gameOpen == each.id and not each.box then
					each.box = GameBox(P, line, side, group)
					each.box:SetPoint("TOPLEFT", 14, -HEAD_H - 4)
				end
				if each.box then
					each.box:SetShown(P.gameOpen == each.id)
					if P.gameOpen == each.id then height = height + each.box.Fit() + 10 end
				end
			end
			return height
		end
		return line
	end
	-- A section's heading: a click folds it. Folded, who shows, in a word or two; one you set to show that the game's own
	-- options hold off instead of that, in red: never both at once (the user, 2026-12-27). Back: the words, their color, and
	-- shorter ones for when those don't fit.
	local function Sum(side, group)
		local on, all, count, held = {}, true, 0, {}
		for _, each in ipairs(group.people) do
			local row = each.rows[side]
			if row then
				local kind = S.Read(row)
				if kind == "never" then
					-- (The nearby line has no say at any distance.)
					if each.key ~= "near" or (DB().plateNearYards or 0) ~= 0 then all = false end
				elseif row.heldOff() then
					all = false
					if not QUIET[each.key] then held[#held + 1] = each.key end
				else
					on[each.key], count = true, count + 1
				end
			end
		end
		if #held > 0 then
			if count == 0 then return L["Off in game"], OFF end
			return #held == 1 and L["%s: off in game"]:format(P.lineOf[held[1]].label) or L["%d off in game"]:format(#held), OFF, L["Off in game"]
		end
		if count == 0 then return L["Never"], NEVER end
		if all then return L["All"], SAID end
		local out, said = {}, {}
		for _, each in ipairs(group.people) do
			-- (Minions, Minor: unsaid with the kind they're under. Nearby at any distance: every hostile one.)
			if on[each.key] and not (each.kin and on[each.kin]) then
				local words = each.key == "near" and (DB().plateNearYards or 0) == 0 and SHORT.hostile or SHORT[each.key]
				if not said[words] then
					said[words] = true
					-- (English: "Group, allies". Other languages keep their own capitals.)
					if #out > 0 and L["Group"] == "Group" then words = words:gsub("^%u%l", string.lower) end
					out[#out + 1] = words
				end
			end
		end
		return #out > 2 and L["Mixed"] or table.concat(out, ", "), SAID, #out == 2 and L["Mixed"] or nil
	end
	page.Sum = Sum
	local function Heading(group)
		local line = CreateFrame("Button", nil, card.host)
		line:SetSize(W, LINE_H)
		card:Part(line)
		line.label = group.label
		line.edges = { top = line, bottom = line, left = line, right = line }
		line.hair = P.Hair(line, 10)
		line.chev = P.Text(line, "GameFontNormalSmall", ">", "LEFT", 14)
		line.words = P.Text(line, "GameFontNormal", group.label, "LEFT", 30)
		P.Fit(line.words, PLATE_X - 36)
		line.words:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) -- (gold in smaller letters too)
		local over = line:CreateTexture(nil, "HIGHLIGHT")
		over:SetAllPoints()
		over:SetColorTexture(1, 1, 1, 0.04)
		line.said = {}
		for _, side in ipairs(SIDES) do
			local said = P.Text(line, "GameFontHighlightSmall", "", "LEFT", (side == "plates" and PLATE_X or NAME_X) + 8)
			said:SetWidth(CELL_W - 14)
			said:SetJustifyH("LEFT")
			line.said[side] = said
		end
		line:SetScript("OnClick", function()
			local open = not Unfolded(group)
			Fold(group, open)
			if card.open and card.open.group.key ~= "" then card.open = nil end
			P.Layout()
			kit.Refresh()
		end)
		line.searchSkip, line.group = true, group
		line.fit = function()
			line.chev:SetText(Unfolded(group) and "v" or ">")
			return LINE_H
		end
		line.paint = function()
			local open = Unfolded(group)
			for _, side in ipairs(SIDES) do
				local said = line.said[side]
				said:SetShown(not open)
				if not open then
					local words, c, short = Sum(side, group)
					said:SetText(words)
					if short and said:GetUnboundedStringWidth() > CELL_W - 14 then said:SetText(short) end
					said:SetTextColor(c[1], c[2], c[3])
					said:SetAlpha(Dead(side) and MOOT or 1)
				end
			end
		end
		headings[#headings + 1] = line
	end
	page.headings = headings

	-- The list.
	local all = page.allNames
	local function AllAlways() return S.Read(all) == "always" end
	local top = Person(groups[1], "all", L["All names"], { names = all }, nil, function() return not AllAlways() end)
	-- Your target, the one you have now, without its nameplate by one of the game's own options though the line is set to
	-- show it: the option's name, in red under the line (B227, 2026-12-27: a green Always and no reason said).
	local blocked, blockedName
	local function LookAtTarget()
		local was = blocked
		blocked, blockedName = nil, nil
		local line = P.lineOf.target
		if line and not Dead("plates") and S.Read(line.rows.plates) ~= "never" then
			-- (true: Always show nameplates off has its own line at the top.)
			blocked, blockedName = ns.follow.TargetOption(true)
		end
		return blocked ~= was
	end
	function page.TargetBlocked() return blocked, blockedName end
	local function TargetReason()
		local why = CreateFrame("Frame", nil, card.host)
		card:Part(why)
		why.words = P.Text(why, "GameFontHighlightSmall", "", "LEFT", PLATE_X + 8)
		why.words:SetTextColor(OFF[1], OFF[2], OFF[3])
		why.words:SetJustifyH("LEFT")
		why.words:SetWidth(W - PLATE_X - 22)
		why.words:SetWordWrap(true)
		why.words.searchSkip = true
		why.when = function()
			LookAtTarget()
			return blocked ~= nil
		end
		why.fit = function()
			why.words:SetText(ns.follow.OptionName(blocked))
			return math.ceil(why.words:GetStringHeight()) + 10
		end
		page.targetReason = why
		-- (A new target while the page is up: laid out again only when the answer changed.)
		local eyes = CreateFrame("Frame", nil, P.content)
		eyes:SetScript("OnShow", function(self) self:RegisterEvent("PLAYER_TARGET_CHANGED") end)
		eyes:SetScript("OnHide", function(self) self:UnregisterEvent("PLAYER_TARGET_CHANGED") end)
		eyes:SetScript("OnEvent", function() if LookAtTarget() then P.Layout() end end)
		if eyes:IsVisible() then eyes:RegisterEvent("PLAYER_TARGET_CHANGED") end
	end
	for _, group in ipairs(groups) do
		if group.label then Heading(group) end
		for _, each in ipairs(group.people) do
			-- (Nearby enemies: with a distance set. At Any only while it's set to show, open, or asked for by a search.)
			local when = each.key == "near" and function()
				return Unfolded(group) and ((DB().plateNearYards or 0) ~= 0 or page.nearAsked or card.open == P.lineOf.near
					or S.Read(each.rows.plates) ~= "never")
			end or nil
			local line = Person(group, each.key, each.label, each.rows, each.kin, when)
			if when then
				local open = line.openSection
				line.openSection = function()
					page.nearAsked = true
					if Unfolded(group) then P.Layout() end
					open()
				end
			end
			if each.key == "target" then TargetReason() end
		end
	end

	-- What the plates have on them.
	local second = P.Card({ gap = 10 })
	for _, event in ipairs(page.brings) do P.EventLine(second, event) end
	-- How near someone must be: each kind's own, then as far as the game draws nameplates at all.
	local render = page.render
	local far = {}
	-- (Whose lines go by each: with none of them ever showing, its distance does nothing, and is dimmed.)
	local GOES_BY = { Enemy = { "near" }, Friendly = { "friends", "fighting", "fminions", "allies", "trp" }, NPCs = { "npcs", "service" } }
	local function Moves(group)
		-- (At Any the two kinds hold what the nearby line gets back with a distance.)
		if group == "Enemy" and not Dead("plates") and (DB().plateNearYards or 0) == 0 and ns.NearbyInKinds(DB()) then return true end
		for _, id in ipairs(GOES_BY[group]) do
			local line = P.lineOf[id]
			for side, row in pairs(line and line.rows or {}) do
				if not Dead(side) and S.Read(row) ~= "never" then return true end
			end
		end
		return false
	end
	for _, group in ipairs(groups) do
		local key = ({ Enemy = "plateNearYards", Friendly = "plateWithinFriendly", NPCs = "plateWithinNPCs" })[group.key]
		if key then
			far[#far + 1] = { key = key, group = group.key, label = group.label, enemy = group.key == "Enemy" or nil, tip = group.key == "Enemy" and L["How near an enemy must be."]
				or L["Farther ones fade out in CineMode. Your target, pet and group keep to their own rows."] }
			kit.RecordKey(P.content, key)
		end
	end
	do
		local line = second:Line(L["Distance"], { opens = true, dot = true, wide = true, value = function()
			local out = {}
			for _, how in ipairs(far) do
				local yards = DB()[how.key] or 0
				if yards ~= 0 then out[#out + 1] = how.label .. " " .. Yards(yards) end
			end
			return #out > 0 and table.concat(out, S.DOT) or L["Any"]
		end })
		line.dot:Hide()
		P.OpenPart(line, function(body)
			for _, how in ipairs(far) do
				local key, items = how.key, {}
				for _, yards in ipairs(ns.YARD_STEPS) do
					if how.enemy or yards <= ns.FRIEND_YARDS_MAX then items[#items + 1] = yards end
				end
				items[#items + 1] = 0
				for i, yards in ipairs(items) do
					items[i] = { text = Yards(yards), on = function() return (DB()[key] or 0) == yards end, click = function()
						local was = DB()[key] or 0
						DB()[key] = yards
						if not how.enemy then
							ns.PlateWithin.Changed()
						elseif (was == 0) ~= (yards == 0) then
							-- (Who shows stays: from Any the two kinds' Always becomes the nearby line's, and at Any theirs again.)
							local move = yards == 0 and ns.NearbyIntoKinds or ns.KindsIntoNearby
							move(DB())
							ns.BumpSettings()
							P.Layout()
						end
						if page.StandAt then page.StandAt(yards, how.group) end
					end }
				end
				local spot = body:Chips(how.label, items, { tip = how.tip })
				spot.settingKey, spot.searchLabel, spot.searchTip = key, L["Distance"] .. ": " .. how.label, how.tip
				P.controls[key] = spot
				body.parts[#body.parts].refresh = function() spot:SetAlpha(Moves(how.group) and 1 or 0.45) end
			end
			for _, each in ipairs(render) do
				local cvar = each[1]
				body:Slide(L["Nameplate range"] .. ": " .. each[2], { min = ns.PlateWithin.RENDER_MIN, max = ns.PlateWithin.RENDER_MAX, step = ns.PlateWithin.RENDER_STEP,
					fmt = L["%d yd"], tip = L["How far away nameplates show, in yards."] .. " "
						.. L["This is the game's own setting, for this character. Reset page puts yours back."],
					label = L["Nameplate range"] .. ": " .. each[2],
					get = function() return ns.PlateWithin.Reach(cvar) or ns.PlateWithin.RENDER_MIN end,
					set = function(value)
						if InCombatLockdown() then return FightNote() end
						ns.PlateWithin.SetRender(cvar, value)
					end })
				local finder = body.parts[#body.parts].frame
				finder.slider.settingKey = cvar
				P.controls[cvar] = finder.slider
			end
		end)
		P.lineOf.render = line
	end

	-- + More.
	local more = P.More()
	local under = P.RowLine(more, all)
	under.when = AllAlways
	P.lineOf[all.key], P.lineOf["more:" .. all.key] = top, under
	all.moved = function() -- (Always or not decides where its line is: the open one goes along)
		local always = AllAlways()
		if card.open == top and always then card.open, more.open, P.moreOpen = nil, under, true
		elseif more.open == under and not always then more.open, card.open, top.side, top.row = nil, top, "names", all end
	end
	for _, row in ipairs(page.more) do P.RowLine(more, row) end
	if GetCVar("nameplateShowOffscreen") ~= nil then
		local choices = { { "auto", L["Auto"] }, { "always", L["Always"] }, { "never", L["Never"] } }
		local line = more:Line(L["Allow offscreen nameplates in CineMode"], { dot = true, button = function(row)
			local pick = MenuButton(P, row, { key = "plateOffscreen", label = L["Allow offscreen nameplates in CineMode"],
				tip = L["Keeps plates for people behind you, so Heal Vision and Emote Vision see them too."],
				list = function() return choices end, get = function() return DB().plateOffscreen end,
				set = function(value) DB().plateOffscreen = value end,
				says = function()
					for _, each in ipairs(choices) do if each[1] == DB().plateOffscreen then return each[2] end end
					return choices[1][2]
				end })
			pick:SetPoint("RIGHT", -14, 0)
			pick.Wanted = function() pick:Refresh() return true end
			return pick
		end })
		line.dot:Hide()
	end
	if GetCVar("UnitNameFriendlyPlayerName") ~= nil then
		-- (Which of the game's own names over heads stay in CineMode: a switch a kind, in the game's words and order. Off
		-- is the setting on: ns.HEAD_NAME_HIDES, Effects.lua.)
		local ALL40 = L["Off: in CineMode, only those with a nameplate have a name. The game only gives out about 40 nameplates at once."]
		local kinds = {
			{ "hideHeadNamesNPCs", L["NPC names"] },
			{ "hidePlayerHeadNames", L["Friendly players"] },
			{ "hideHeadNamesFriendlyMinions", L["Minions"], under = L["Friendly players"] },
			{ "hideHeadNamesEnemies", L["Enemy players"], tip = L["Enemy players who aren't flagged for PvP never have a nameplate."] },
			{ "hideHeadNamesEnemyMinions", L["Minions"], under = L["Enemy players"] },
		}
		local title = L["Blizzard's names in CineMode"]
		local line = more:Line(title, { opens = true, dot = true, value = function()
			local hidden = 0
			for _, kind in ipairs(kinds) do if DB()[kind[1]] == true then hidden = hidden + 1 end end
			return hidden == 0 and L["On"] or hidden == #kinds and L["Off"] or L["Mixed"]
		end })
		line.dot:Hide()
		for _, kind in ipairs(kinds) do
			local key = kind[1]
			local each = line.sub:Line(kind[2], { inner = kind.under ~= nil, switch = { key = key,
				label = title .. ": " .. (kind.under and kind.under .. ", " or "") .. kind[2],
				tip = kind.tip and ALL40 .. " " .. kind.tip or ALL40,
				get = function() return DB()[key] ~= true end, set = function(on) DB()[key] = not on end } })
			each.switch:ClearAllPoints()
			each.switch:SetPoint("RIGHT", -14, 0)
		end
	end
	-- (The game's own, all of them: a gold frame.)
	local game = P.Card({ bare = true, gap = 10, when = function() return P.moreOpen and true or false end })
	ns.CardBox(game.frame, { 0.1, 0.086, 0.03 }, { 0.42, 0.35, 0.12, 1 }, 10)
	local gameHead = CreateFrame("Frame", nil, game.host)
	gameHead:SetSize(W, 30)
	game:Part(gameHead)
	P.Text(gameHead, "GameFontNormal", L["Your game options"], "LEFT", 14).searchSkip = true
	P.Text(gameHead, "GameFontNormal", L["Nameplate"], "LEFT", PLATE_X + 8).searchSkip = true
	P.Text(gameHead, "GameFontNormal", L["Name only"], "LEFT", NAME_X + 8).searchSkip = true
	for _, group in ipairs(groups) do
		if group.label then
			local line = GameLine(game, group.key)
			P.Fit(P.Text(line, "GameFontHighlight", group.label, "TOPLEFT", 14), PLATE_X - 24)
			local text = select(-1, line:GetRegions())
			text:ClearAllPoints()
			text:SetPoint("LEFT", line, "TOPLEFT", 14, -HEAD_H / 2)
			text.searchSkip = true
			line.fit = function(self) return self.FitGame(HEAD_H) end
			-- (The Respect boxes' ids: found here, their box opened.)
			for _, side in ipairs(SIDES) do
				local key = GAME[side][group.key].box
				kit.RecordKey(P.content, key)
				local spot = CreateFrame("Frame", nil, line)
				spot:SetSize(1, 1)
				spot:SetPoint("TOPLEFT", line.buttons[side])
				spot.settingKey, spot.searchLabel = key, L["Respect Blizzard setting"]
				spot.searchTip = group.label .. ": " .. (side == "plates" and L["Nameplate"] or L["Name only"])
				local button = line.buttons[side]
				spot.searchEdges = { top = button, bottom = button, left = button, right = button }
				spot.openSection = function()
					P.moreOpen = true
					P.gameOpen = side .. "|" .. group.key
					P.Layout()
				end
				spot.openWhenHidden, spot.searchAlways = true, true
				P.controls[key] = P.controls[key] or spot
			end
		end
	end
	if GetCVar("nameplateShowOffscreen") ~= nil then
		local label = L["Show offscreen nameplates"]
		local line = game:Line(label, { switch = { get = function() return ns.follow.IsOn("nameplateShowOffscreen") end, label = label,
			tip = L["Your own setting, as in the game's options window."],
			set = function(want) AskGame("nameplateShowOffscreen", label, want) end } })
		line.text:ClearAllPoints()
		line.text:SetPoint("LEFT", 14, 0)
		line.switch:SetPoint("RIGHT", -14, 0)
		line.switch.noSettingId = true
		ns.follow.offscreenBox = line.switch
		ns.follow.edits = ns.follow.edits or {}
		ns.follow.edits.plateOffscreen = { { spec = { label = label }, check = line.switch, cvar = "nameplateShowOffscreen" } }
	end

	-- A line's answers, as they are now.
	function page.paint()
		for _, line in ipairs(persons) do
			if line:IsShown() then
				if line.person == "near" then
					local words = page.LabelOf("near")
					if line.text:GetText() ~= words then line.text:SetText(words) end
				end
				local plate = line.rows.plates
				-- (A nameplate that's always up has the name in it: the name alone changes nothing.)
				local stopped = line.person == "target" and blocked ~= nil
				local moot = plate and ColumnOn("plates") and S.Read(plate) == "always" and not plate.heldOff() and not stopped or false
				for side, cell in pairs(line.cells) do
					local words, kind = S.Says(cell.row)
					local off = Stuck(cell.row)
					if stopped and side == "plates" then
						off, words = true, blockedName and L["Name only"] or L["Off in game"]
					elseif off then
						words = L["Off in game"]
					end
					SayIn(cell, words)
					local open = card.open == line and line.side == side
					cell.lit:SetShown(open)
					local c = off and OFF or open and GOLD or kind == "never" and NEVER or SAID
					cell.words:SetTextColor(c[1], c[2], c[3])
					cell.moot = side == "names" and moot and not off and not Dead(side)
					cell:SetAlpha(Dead(side) and 0.4 or cell.moot and not open and MOOT or 1)
				end
			end
		end
		for _, line in ipairs(headings) do line.paint() end
	end
	-- (An id: a person's from the picture, or a row's.)
	function P.OpenLine(id)
		local line = P.lineOf[id]
		if id == all.key and AllAlways() then line = under end
		if not line then return end
		if not line.person then
			if line.list == more then P.moreOpen = true end
			P.Open(line, line.list.open ~= line)
			if line.list.open == line then P.RevealLine(line) end
			return
		end
		local side = id:find("^plate:") and "plates" or id:find("^name:") and "names" or nil
		if not side then
			side = line.rows.plates and page.SideUp(line, "plates") and "plates" or line.rows.names and page.SideUp(line, "names") and "names"
				or card.open == line and line.side or line.rows.plates and "plates" or "names"
		end
		P.OpenSide(line, side)
	end
	ns.follow.page = P.content -- (what's said of the game's options, again as they change)
end

-- The table -------------------------------------------------------------------------------------------------
ns.ShowPageTables["Nameplates"] = function()
	local page = { rows = {}, more = {}, groups = {}, anyFrame = true, brings = {}, render = {}, oneButton = true }
	local groupOf = {} -- (a names row's key -> its line in ns.NAME_GROUPS)
	for _, group in ipairs(ns.NAME_GROUPS) do
		for _, key in ipairs(group.keys) do groupOf[key] = group end
	end
	page.allNames = NameRow("AllNames", L["All names"], { key = "AllNames", cvars = {}, plateOnly = true, keys = { "AllNames" } },
		{ apply = function() if page.allNames.moved then page.allNames.moved() end end, tip = L[" Every other names row shows only where this one does."]:match("^%s*(.*)$") })

	-- The parts: the Parts line's rows, and each kind's own.
	local parts, partRows, ownKinds, P = PartList(), {}, {}, nil
	local chips, partTab = {}, TAB .. "Parts"
	for _, part in ipairs(parts) do
		partRows[part[1]] = PlateRow("Part" .. part[1], part[2], { tip = part[3] })
		chips[#chips + 1] = { text = part[2], tip = part[3], name = L["Parts"] .. ": " .. part[2], own = partRows[part[1]], part = part[1] }
	end
	page.parts = chips
	local function Count(list)
		local on = 0
		for _, item in ipairs(list) do if S.Read(item.own) ~= "never" then on = on + 1 end end
		return on == #list and L["All"] or ("%d / %d"):format(on, #list)
	end
	-- (What a kind without its own goes by: the Parts line's answer, in its words.)
	local function SharedParts() return S.Held(partTab) and L["Off"] or Count(chips) end
	local function OwnParts(kind, label, tab)
		local items, own = {}, "plateOwnParts" .. kind
		for _, part in ipairs(parts) do
			items[#items + 1] = { text = part[2], tip = part[3], name = label .. ": " .. part[2], part = part[1], likeRow = partRows[part[1]],
				own = PlateRow("Part" .. kind .. part[1], part[2], { locked = INSIDE[kind] ~= nil }) }
		end
		return { kind = "chips", label = L["Parts"], items = items, keep = true, records = { own }, need = function() return not S.Held(tab) end,
			-- (Custom: the ones picked before, else what the Parts line has now.)
			like = { shared = SharedParts, key = own, tip = L["Gives these nameplates their own parts instead of the ones under Parts."],
				get = function() return not DB()[own] end,
				set = function(same)
					if same == not DB()[own] then return end
					DB()[own] = not same
					if not same then ns.CopyDefaultPlateParts(kind) end
				end } }
	end
	-- (again: the same setting in a second line, without its key, so a search and /cine find go to the first.)
	local function Inside(kind, target, again)
		local key, id = "plateInstance" .. kind, "inside:" .. kind
		S.Gate(TAB .. "Instances", id, function() DB()[key] = "hide" end)
		local choices = { { "hide", L["Hidden"] }, { "show", L["Shown"] } }
		if target then choices[3] = { "target", L["With a friendly target"] } end
		return { kind = "picks", key = not again and key or nil, label = L["Dungeons & raids"], choices = choices, keep = true,
			tip = L["In dungeons and raids, each kind of friendly nameplate is either all on or all off."],
			get = function() return InsideValue(kind) end,
			set = function(value)
				S.Need(TAB .. "Instances", id)
				DB()[key] = value
				if value ~= "hide" then ns.EnablePlateRow(kind) end
				ns.WarnPlatesInCombat()
			end }
	end
	-- Service NPCs' kinds of title. prefix: whose, "plateService" or "nameService".
	function page.Quests()
		return ns.QuestGiversPossible and ns.QuestGiversPossible() or ns.QuestieMinimapPossible and ns.QuestieMinimapPossible() or false
	end
	local function Kinds(prefix)
		local questie = ns.QuestieMinimapPossible and ns.QuestieMinimapPossible()
		local quests = page.Quests()
		local function Changed()
			if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
			if ns.RefreshAllPlates then ns.RefreshAllPlates() end
		end
		local list = {}
		for _, kind in ipairs(ns.SERVICE_KINDS) do
			if kind.key ~= "Quest" or quests then
				local tip = kind.key == "Other" and L["Any other title, lore titles too (<Ranger-General of Silvermoon>)."]
					or kind.key == "Quest" and L["NPCs with a quest for you to pick up or hand in."]
					or L["NPCs whose title has one of these words in it: %s."]:format(((kind.words .. (kind.moreWords and "," .. kind.moreWords or "")):gsub(",", ", ")))
				list[#list + 1] = { prefix .. kind.key, kind.label, tip }
				if kind.key == "Trainer" then
					list[#list + 1] = { prefix .. "ClassOnly", L["Your class only"], L["Leaves out other classes' trainers."],
						need = function() return DB()[prefix .. "Trainer"] end }
				end
			end
		end
		if questie then
			list[#list + 1] = { prefix .. "Questie", L["Use Questie DB"], L["Uses Questie's quest marks to find quest givers instead of the game's quest cursor."],
				dim = function() return not ns.QuestieLoaded() and L["Needs Questie: it isn't loaded."] or nil end }
		end
		local items = Kit.Flags(list, { apply = Changed })
		-- (A kind clicked stands in the picture.)
		for _, item in ipairs(items) do
			local kind, put = item.key:sub(#prefix + 1), item.click
			for _, each in ipairs(ns.SERVICE_KINDS) do
				if each.key == kind and kind ~= "Other" then
					item.click = function(on)
						if page.Stand then page.Stand("NPCs", "service:" .. kind) end
						put(on)
					end
				end
			end
		end
		return { kind = "chips", label = L["Kinds"], tip = L["Which kinds of title show. Tick the ones you want."], items = items }
	end
	local NAME_MORE = {
		service = function()
			return { { kind = "picks", key = "nameServiceShow", label = L["Show"], choices = { { "name", L["Names and titles"] }, { "title", L["Titles only"] } },
				tip = L["Show a service NPC's name with its title, or just its title."], set = function(value)
					DB().nameServiceShow = value
					DB().nameServiceShowKept = "none" -- (picked by hand: a name theme won't put it back, NameThemes.lua)
					if ns.RefreshAllPlates then ns.RefreshAllPlates() end
				end }, Kinds("nameService"),
				Kit.Slider("nameServiceFarDim", L["Far, behind walls"], 0, 100, 5, Kit.Zero(L["Hidden"], Kit.Percent),
					{ tip = L["Past 28 yards, how much of a title still shows when the game thinks it's behind a wall. 0 hides it."] }) }
		end,
		trp = function()
			local function Changed()
				if ns.TRP3LineTicksChanged then ns.TRP3LineTicksChanged() end
				if ns.RefreshAllPlates then ns.RefreshAllPlates() end
			end
			return { { kind = "chips", label = L["TRP3 lines"], items = Kit.Flags({
				{ "nameTRP3FullTitle", L["Full title"], L["Under a roleplayer's name, the Full title from their Total RP 3 profile, in the color set in its nameplate settings."] },
				{ "nameTRP3Guild", L["Guild"], L["Under a roleplayer's name, their guild from their Total RP 3 profile, else the game's, in the color set in its nameplate settings."] },
			}, { apply = Changed }) } }
		end,
	}
	-- The game's option that holds a line off, in the line while it does.
	local function Holding(side, group, id, row)
		local needs = NEEDS[side][id]
		if not needs then return nil end
		return { kind = "custom", label = L["Your game options"], keep = true, need = function() return Stuck(row) end,
			make = function(_, line, owner)
				line.list = line.list or owner.cards[1]
				local box = GameBox(owner, line, side, group, function(i)
					for _, each in ipairs(needs) do if each == i then return true end end
					return false
				end)
				box:SetWidth(ns.ShowFields.INNER - ns.ShowFields.CTRL_X - 14)
				for _, each in ipairs(box.lines) do each:SetWidth(box:GetWidth()) end
				box:SetPoint("TOPLEFT", ns.ShowFields.CTRL_X, -4)
				return function() return box.Fit() + 8 end
			end }
	end

	for _, group in ipairs(People()) do
		local out = { key = group.key, label = group.label, people = {} }
		for _, each in ipairs(group.list) do
			local id, label, kind, name, kin = each[1], each[2], each[3], each[4], each[5]
			local whole = label
			if kin then
				for _, other in ipairs(group.list) do if other[1] == kin then whole = other[2] .. ": " .. label end end
			end
			local rows = {}
			if kind and ns.HasPlateSettings(kind) then
				local fields = {}
				if id == "friends" or id == "fminions" or id == "npcs" then fields[1] = Inside(kind, id ~= "fminions") end
				-- (Your group's go by Friendly players' there: said here too, or Always looks broken in a dungeon, B241.)
				if id == "group" then fields[1] = Inside("Friends", true, true) end
				if id == "service" then fields[1] = Kinds("plateService") end
				if OWN[kind] then
					fields[#fields + 1] = OwnParts(kind, whole, group.plateTab)
					ownKinds[#ownKinds + 1] = { kind = kind, label = whole, id = id, group = group.label }
				end
				local row = PlateRow(kind, whole, { showLabel = L["Nameplate"], fold = group.plateTab, fields = fields })
				fields[#fields + 1] = Holding("plates", group.key, id, row)
				rows.plates = row
			end
			if name and groupOf[name] and ns.HasNameSettings(groupOf[name]) then
				local fields = NAME_MORE[id] and NAME_MORE[id]() or {}
				local row = NameRow(name, whole, groupOf[name], { showLabel = L["Name only"], fold = group.nameTab, fields = fields, under = page.allNames })
				fields[#fields + 1] = Holding("names", group.key, id, row)
				rows.names = row
			end
			if rows.plates or rows.names then
				out.people[#out.people + 1] = { key = id, label = label, rows = rows, kin = kin }
				if rows.plates then page.rows[#page.rows + 1] = rows.plates end
				if rows.names then page.rows[#page.rows + 1] = rows.names end
			end
		end
		page.groups[#page.groups + 1] = out
	end
	if groupOf.Guild and ns.HasNameSettings(groupOf.Guild) then
		page.guild = NameRow("Guild", L["Guild names"], groupOf.Guild, { fold = TAB .. "NamesExtras", under = page.allNames,
			tip = L[" Players' guild names, shown under their names."]:match("^%s*(.*)$") })
		page.more[1] = page.guild
	end
	page.marker = PlateRow("PartMarker", L["Raid marker"], { fold = TAB .. "NamesExtras",
		tip = L[" Keeps raid markers over their units in CineMode as their nameplates fade."]:match("^%s*(.*)$") })
	page.more[#page.more + 1] = page.marker

	-- Parts, Icons.
	page.brings[1] = { id = "plateparts", label = L["Parts"], flag = partTab, quiet = true, settingId = partTab, says = function() return Count(chips) end,
		fields = { { kind = "chips", label = L["Show"], items = chips },
			{ kind = "pills", label = L["Custom"], tip = L["Gives these nameplates their own parts instead of the ones under Parts."], items = function()
				local out, rest = {}, {}
				for _, each in ipairs(ownKinds) do
					if DB()["plateOwnParts" .. each.kind] then
						out[#out + 1] = { text = each.label .. "  >", on = function() return true end, click = function() page.P.OpenLine("plate:" .. each.kind) end }
					else
						if not rest[each.group] then rest[each.group] = true rest[#rest + 1] = { title = each.group } end
						rest[#rest + 1] = { each.kind, each.label }
					end
				end
				if #rest > 0 then
					out[#out + 1] = { text = "+ " .. L["Add"], tip = L["Gives these nameplates their own parts instead of the ones under Parts."], click = function(_, chip)
						OpenMenu(chip, rest, nil, function(kind)
							DB()["plateOwnParts" .. kind] = true
							ns.CopyDefaultPlateParts(kind)
							page.P.OpenLine("plate:" .. kind)
						end)
					end }
				end
				return out
			end } } }
	local icons = { id = "plateicons", label = L["Icons"], switch = "handlePlateIcons", quiet = true, settingId = "handlePlateIcons", shows = {}, stash = {},
		tip = L["Class and role icons beside players' health bars on their nameplates."], apply = ns.RefreshPlateIcons }
	local iconRows, iconItems = {}, {}
	for _, each in ipairs({
		{ "ClassFriendly", L["Friendly class"], L["A class icon beside friendly players' health bars."] },
		{ "ClassEnemy", L["Enemy class"], L["A class icon beside enemy players' health bars."] },
		{ "RoleTank", L["Tanks"], L["A role icon beside your group's tanks' health bars."] },
		{ "RoleHealer", L["Healers"], L["A role icon beside your group's healers' health bars."] },
		{ "RoleDamager", L["Damage"], L["A role icon beside your group's damage dealers' health bars."] } }) do
		local setting = "plateIconAlways" .. each[1]
		local row = { key = "plateicon:" .. each[1], label = each[2], alone = true, anyFight = true, setting = setting, apply = ns.RefreshPlateIcons,
			always = { get = function() return DB()[setting] end, set = function(value) DB()[setting] = value end } }
		iconRows[row.key] = row
		icons.shows[#icons.shows + 1] = row.key
		icons.stash[#icons.stash + 1] = setting
		for _, path in ipairs(S.Paths(row)) do icons.stash[#icons.stash + 1] = path end
		iconItems[#iconItems + 1] = { text = each[2], tip = each[3], name = L["Icons"] .. ": " .. each[2], own = row, part = each[1] }
	end
	icons.reads = function(key) return S.Read(iconRows[key]) ~= "never" end
	icons.writes = function(key, value) if value then S.SetAlways(iconRows[key]) else S.Off(iconRows[key]) end end
	icons.says = function() return Count(iconItems) end
	local iconChips = { kind = "chips", label = L["Show"], items = iconItems, held = function() return S.Held("handlePlateIcons") end,
		before = function(item)
			if not S.Held("handlePlateIcons") then return false end
			S.SetEventShows(icons, item.own.key, true)
			return true
		end }
	icons.fields = { iconChips, Kit.Slider("plateIconSize", L["Size"], 50, 200, 5, Kit.Percent, { scale = 100, tip = L["How big the class and role icons are."],
		changed = function() if ns.RefreshPlateIcons then ns.RefreshPlateIcons() end end }) }
	page.brings[2] = icons
	page.icons = iconRows
	page.partRows = partRows
	for _, each in ipairs({ { ns.PlateWithin.RENDER.NPCs, L["NPCs"] }, { ns.PlateWithin.RENDER.Players, L["Players"] } }) do
		if GetCVar(each[1]) ~= nil then page.render[#page.render + 1] = each end
	end

	-- What a line is called: the nearby enemies' by their distance. (At Any their line is there only while it still says
	-- something the two kinds' can't: ns.NearbyIntoKinds.)
	function page.LabelOf(id)
		if id ~= "near" then return page.P.lineOf[id].label end
		local yards = DB().plateNearYards or 0
		return yards == 0 and L["Enemies, any distance"] or L["Enemies within %d yd"]:format(yards)
	end
	-- What shows over a person in the picture's moment.
	function page.SideUp(line, side)
		local row = line.rows[side]
		if not row or not ColumnOn(side) or side == "names" and HeldBack() then return false end
		local facts = page.P.facts
		if S.Up(row, facts) then
			-- (Always show nameplates off in the game's options: none out of fights. Friendly ones in there go by their own pick.)
			return not (side == "plates" and not (facts.instance and row.inside)
				and ns.follow.HoldsPlate(row.key:sub(7), facts.combat or false))
		end
		-- (In dungeons and raids your group's row keeps the game's friendly names up.)
		if side == "names" and page.P.facts.instance and (line.person == "friends" or line.person == "fminions") then
			local group = page.P.rowOf[line.person == "friends" and "name:GroupMembers" or "name:GroupMinions"]
			return group ~= nil and S.Up(group, page.P.facts)
		end
		return false
	end
	-- Whether a part shows on a kind's plate now.
	function page.PartUp(person, part)
		if S.Held(partTab) then return false end
		local line = page.P.lineOf[person]
		local kind = PARTS_OF[person] or line.rows.plates and line.rows.plates.key:sub(7)
		if DB()["plateOwnParts" .. tostring(kind)] then
			P = P or {}
			local key = kind .. part
			P[key] = P[key] or PlateRow("Part" .. key, "")
			return S.Up(P[key], page.P.facts)
		end
		return partRows[part] ~= nil and S.Up(partRows[part], page.P.facts)
	end
	page.folded = { [TAB .. "Instances"] = "friends", [TAB .. "Settings"] = "enemies" }
	page.build = function(kitPage)
		Build(kitPage, page)
		kitPage.kit.OnReset(kitPage.content, ns.PlateWithin.PutBackRender)
	end
	return page
end

-- The picture (2026-12-27, the user: three people, as full bodies): an enemy, a friend and an NPC, their nameplate or name
-- over them. Point at one, or click to target it. A line open: that kind stands in its section's place, its name beside it.
local RED, YELLOW, GREEN, BLUE = { 0.89, 0.23, 0.17 }, { 0.91, 0.81, 0.11 }, { 0.18, 0.66, 0.21 }, { 0.25, 0.44, 0.88 }
local PALE = { [RED] = { 1, 0.35, 0.29 }, [GREEN] = { 0.31, 0.84, 0.35 }, [BLUE] = { 0.56, 0.69, 1 } } -- (a name's own, with no bar)
-- high: how tall it stands; wide: its place on the ground; h: its frame's height, set: what it shows, as the game asks it.
-- w: its frame's width (130), mid: its middle over its feet (half of h). A body is sized by its frame's diagonal and cut at its
-- edges: the gnoll, 105 high at the size 130 x 86 gave and 117 as it stands up now and then, has a taller, narrower one
-- (measured in run qe3bf; SetCamDistanceScale(2) drew it 1.3 times as big, and off its ring).
-- (Measured in game, run q37bf, 2026-12-27: the people stand 0.98 of their frame's height, the animal 0.75 and 1.25 wide.)
local BODY = {
	foe = { high = 88, wide = 70, w = 77, h = 106, mid = 44, set = function(model) -- (a gnoll, as Quest Vision's and Controls' pictures)
		model:SetDisplayInfo(384)
		model:SetFacing(-0.35)
	end },
	friend = { high = 90, wide = 46, h = 91, set = function(model)
		model:SetCreature(ns.SHOW_FRIEND)
		model:SetFacing(0)
	end },
	npc = { high = 86, wide = 46, h = 87, set = function(model) -- (Innkeeper Allison, as Controls' picture)
		model:SetCreature(6740)
		model:SetFacing(0.35)
	end },
	-- (A Horde character's own two: a human or a dwarf there reads as an enemy, the user 2026-12-27.)
	-- (A tauren, 82 high and 65 wide in run q602f; as big as in 130 x 91 by the same diagonal, with room over and under. Not the
	-- troll of that run: her hair and feet were cut, and whole she reaches her nameplate, run q31e7.)
	hordeFriend = { high = 84, wide = 66, w = 120, h = 104, mid = 45.5, set = function(model)
		model:SetCreature(ns.SHOW_HORDE_FRIEND)
		model:SetFacing(0)
	end },
	hordeNpc = { high = 86, wide = 50, h = 87, set = function(model) -- (Innkeeper Gryshka of Orgrimmar)
		model:SetCreature(ns.SHOW_HORDE_HOST)
		model:SetFacing(0.35)
	end },
	animal = { high = 48, wide = 76, h = 60, set = function(model)
		model:SetCreature(ns.SHOW_ANIMAL)
		model:SetFacing(0.6)
	end },
	you = { high = 90, wide = 46, h = 91, set = function(model)
		model:SetUnit("player")
		model:SetFacing(0)
	end },
}
-- One of them on a frame, its feet floor over the bottom. model.Stand(size, rise): how big, and how much higher.
local function ShowBody(parent, how, floor)
	local model = CreateFrame("PlayerModel", nil, parent)
	function model.Stand(size, rise)
		model.size = size
		-- (Both ways: the game sizes a body by its frame's diagonal, so a lower one alone cuts its head off, run q596f.)
		model:SetSize((how.w or math.max(130, how.h)) * size, how.h * size)
		model:SetPoint("CENTER", parent, "BOTTOM", 0, floor + rise + (how.mid or how.h / 2) * size)
	end
	model.Stand(1, 0)
	ns.AskForModel(model, how.set)
	-- (A model lets go of what it shows as it hides: set again each time it's shown.)
	model:HookScript("OnShow", function(self) ns.AskForModel(self, how.set) end)
	return model
end
ns.ShowBody = ShowBody -- (Dev/ShowPagesTest.lua)
ns.SHOW_FRIEND, ns.SHOW_ANIMAL, ns.SHOW_BODIES = 376, 6368, BODY -- (a priestess and a cat; NPCs by number: Dev/PlatesPageTest.lua)
ns.SHOW_HORDE_FRIEND = 3032 -- (a tauren shaman)
ns.SHOW_FRIEND_NAME, ns.SHOW_HORDE_FRIEND_NAME = "Elwyna", "Takoda" -- (Combat Text's preview has them too)
-- (Whose place each takes. rival: an enemy player, the other side's friend.)
local HORDE, ALLIANCE = { friend = "hordeFriend", npc = "hordeNpc", rival = "friend" }, { rival = "hordeFriend" }
-- The NPCs, by ns.SERVICE_KINDS' keys (npcs: one with no service): number, name, title, how wide it stands. English, put in
-- your language as they're drawn; the Alliance's are Name Style's own samples (Plates/NameSample.lua). A trainer everyone
-- can use: a class's own is left out for the others.
local CAST = {
	Alliance = { npcs = { 1423, "Stormwind Guard" }, Vendor = { 3518, "Thomas Miller", "Baker" }, Repair = { 5509, "Kathrum Axehand", "Repair Vendor", 62 },
		Trainer = { 11867, "Woo Ping", "Weapon Master" }, Profession = { 1651, "Lee Brown", "Fisherman" }, Flight = { 352, "Dungar Longdrink", "Gryphon Master" },
		Bank = { 2455, "Olivia Burnside", "Banker" }, Stable = { 11069, "Jenova Stoneshield", "Stable Master" }, Quest = { 240, "Marshal Dughan" } },
	Horde = { npcs = { 3296, "Orgrimmar Grunt" }, Vendor = { 3368, "Borstan", "Meat Vendor", 70 }, Repair = { 3361, "Shoma", "Repair Vendor", 68 },
		Trainer = { 11868, "Sayoc", "Weapon Master", 70 }, Profession = { 3332, "Lumak", "Fishing Trainer", 70 }, Flight = { 3310, "Doras", "Wind Rider Master", 72 },
		Bank = { 3309, "Karus", "Banker", 70 }, Stable = { 9988, "Xon'cha", "Stable Master", 60 }, Quest = { 3143, "Gornek", nil, 70 } },
}
for _, side in pairs(CAST) do
	for _, who in pairs(side) do
		BODY["npc" .. who[1]] = { high = 86, wide = who[4] or 50, h = 87, set = function(model)
			model:SetCreature(who[1])
			model:SetFacing(0.35)
		end }
	end
end
ns.SHOW_CAST = CAST -- (the tests)
-- Words over a few lines, in a narrow place: one word too long for it ("Professions", more in other languages) breaks after
-- its hyphen, else all of them a little smaller. (Only as they or their room change.)
function ns.FitWords(text, words, room)
	if text.fitted == words and text.fitRoom == room then return end
	text.fitted, text.fitRoom = words, room
	local wide, longest, said = 0, "", {}
	local function Measure(piece)
		text:SetText(piece)
		return tonumber(text:GetUnboundedStringWidth()) or 0
	end
	local function Longest(piece)
		local across = Measure(piece)
		if across > wide then wide, longest = across, piece end
	end
	text:SetTextScale(1)
	for word in words:gmatch("[^ ]+") do -- (never %S: it can cut a Korean or Chinese letter in two)
		if word:find("-", 1, true) and Measure(word) > room then
			word = word:gsub("%-", "-\n")
			for piece in word:gmatch("[^\n]+") do Longest(piece) end
		else
			Longest(word)
		end
		said[#said + 1] = word
	end
	-- (Measured at each size: smaller letters aren't narrower by just as much, "Estalajadeiros" was cut, run qc7e5.)
	local step = 20
	while step > 13 and wide > room do
		step = step - 1
		text:SetTextScale(step / 20)
		wide = Measure(longest)
	end
	text:SetWidth(room)
	text:SetText(table.concat(said, " "))
end
local FRIEND, TAUREN = ns.SHOW_FRIEND_NAME, ns.SHOW_HORDE_FRIEND_NAME
local ANIMAL, GNOLL, HOST = L["Cat"], L["Gnoll Brute"], L["Innkeeper Allison"]
ns.OnLanguage(function() ANIMAL, GNOLL, HOST = L[ANIMAL], L[GNOLL], L[HOST] end)
-- person = { body, name = fn, color, the other kinds' lines that count for it as well }
local function Foe() return GNOLL end
local function Animal() return ANIMAL end
local function Friend() return ns.HordeHere() and TAUREN or FRIEND end
local function Rival() return ns.HordeHere() and FRIEND or TAUREN end
local function Host() return ns.HordeHere() and L[ns.SHOW_HORDE_HOST_NAME] or HOST end
local CROWD = {
	near = { "foe", Foe, RED, { "hostile" } }, enemies = { "rival", Rival, RED, { "near" } }, eminions = { "animal", Animal, RED, {} },
	hostile = { "foe", Foe, RED, { "near" } }, minor = { "animal", Animal, RED, {} }, neutral = { "foe", Foe, YELLOW, {} },
	nminor = { "animal", Animal, YELLOW, {} }, critters = { "animal", Animal, { 0.79, 0.79, 0.69 }, {} },
	group = { "friend", Friend, GREEN, { "friends" } }, gminions = { "animal", Animal, GREEN, { "fminions" } },
	friends = { "friend", Friend, BLUE, {} }, fminions = { "animal", Animal, BLUE, {} }, allies = { "friend", Friend, BLUE, { "friends" } },
	fighting = { "friend", Friend, BLUE, { "friends" } }, trp = { "friend", Friend, BLUE, { "friends" } }, pet = { "animal", Animal, GREEN, { "fminions" } },
	self = { "you", function() return UnitName("player") end, GREEN, {} },
	npcs = { "npc", Host, GREEN, {} }, service = { "npc", Host, GREEN, { "npcs" } },
}
-- A minor one's name goes by the kind it's under: it has no name line of its own (Effects.lua's KIND_NAME_GROUP).
local NAMED = { minor = "hostile", nminor = "neutral" }
-- Lines for particular units: they keep a nameplate up on your target too, whatever the Target line says (UnitRowAlpha).
local KEEPS = { near = true, group = true, gminions = true, fighting = true, allies = true, trp = true, pet = true, service = true }
-- What each is as your target, in the rules' words (ns.TargetNameRow: a minion is an NPC; not here: a hostile NPC).
local KIND = { enemies = "TargetEnemyPlayer", neutral = "TargetNeutralNPC", nminor = "TargetNeutralNPC", critters = "TargetNeutralNPC",
	group = "TargetFriendlyPlayer", friends = "TargetFriendlyPlayer", fighting = "TargetFriendlyPlayer", allies = "TargetFriendlyPlayer",
	trp = "TargetFriendlyPlayer", gminions = "TargetFriendlyNPC", fminions = "TargetFriendlyNPC", pet = "TargetFriendlyNPC", self = false,
	npcs = "TargetFriendlyNPC", service = "TargetFriendlyNPC" }
local PLACES = { { "Enemy", { "hostile", "near" } }, { "Friendly", { "friends" } }, { "NPCs", { "service", "npcs" } } }
local FLOOR = 16 -- (their feet, over the frame's bottom)
-- How far off they stand, a button of the picture's while Distance is open (2026-12-27, Tools/plates-names-clearer-mock.src.html):
-- the distances' own steps, Any first (0: nobody measured). [yards] = their size, how much higher their feet are.
local STAND = { [0] = { 1, 0 }, [5] = { 1, 0 }, [10] = { 0.9, 5 }, [15] = { 0.81, 10 }, [20] = { 0.73, 14 }, [30] = { 0.62, 20 }, [40] = { 0.53, 25 } }
-- Which kind's distance a line goes by. (Your target, group and pet keep to their own rows; Mouseover only adds.)
local BY = { near = "Enemy", friends = "Friends", fminions = "FriendlyMinions", allies = "Friends", trp = "Friends",
	fighting = "Friends", npcs = "FriendlyNPCs", service = "FriendlyNPCs" }
ns.ShowScenes = ns.ShowScenes or {}
ns.ShowScenes.Nameplates = function(stage, D)
	local P = stage.P
	local page, frames = P.page, {}
	page.faint = 0 -- (nothing over them: nothing, not a faint one)
	local stops, words = { 0 }, { Yards(0) }
	for i, yards in ipairs(ns.YARD_STEPS) do stops[i + 1], words[i + 1] = yards, Yards(yards) end
	local steps = { words = words, now = 1, Shown = function() return P.lineOf.render ~= nil and P.OpenNow() == P.lineOf.render end }
	page.steps = not page.demo and steps or nil
	-- Whether a line's people stand past its distance. (In dungeons and raids friendly ones are the game's.)
	local function Past(id)
		local by, at = BY[id], stops[steps.now]
		if not by or at == 0 or by ~= "Enemy" and P.facts.instance then return false end
		local yards = by == "Enemy" and (DB().plateNearYards or 0) or by ~= "Enemy" and ns.PlateWithin.Yards(by)
		return yards ~= 0 and at > yards
	end
	-- Who you had stand in each place: [its key] = a person, unflagged: an enemy player with no PvP flag, kind: which service
	-- NPC. The last thing you did: a line opened, or a pick in the list beside them (2026-12-27, Tools/names-preview-pick-mock.src.html).
	-- Never saved, and as at first once the page is left.
	local stands, last = { kind = "Inn" }, nil
	local function AtFirst()
		for _, place in ipairs(PLACES) do stands[place[1]] = nil end
		stands.unflagged, stands.kind = nil, "Inn"
	end
	-- Who stands in a section's place. (In a battleground or a dungeon a friend is one of your group.)
	local function WhoOf(place)
		local open = P.OpenNow()
		if open ~= last then
			last = open
			-- (Parts and Distance are about nameplates: the usual three, not a critter with none.)
			if open and (open == P.lineOf.render or open.event and open.event.id == "plateparts") then AtFirst() end
			if open and open.person and open.group then
				stands[open.group.key] = open.person
				if open.group.key == "Enemy" then stands.unflagged = nil end
			end
		end
		local who = stands[place[1]]
		-- (Nearby enemies: their line only, else the hostile NPC they are.)
		if who and P.lineOf[who] and (who ~= "near" or open and open.person == who) then return who end
		if place[1] == "Friendly" and P.facts.group and P.lineOf.group then return "group" end
		for _, id in ipairs(place[2]) do if P.lineOf[id] then return id end end
	end
	-- One of your group stands there, or a minion of one: you're in a group, for everyone in the picture. standGroup: the
	-- place didn't say it, so it goes with them (a new moment wipes both). Cost: a few table reads a person, on a repaint.
	local function TellGroup()
		local facts = P.facts
		if facts.standGroup then facts.group, facts.standGroup = nil, nil end
		local id = WhoOf(PLACES[2])
		if (id == "group" or id == "gminions") and not facts.group then facts.group, facts.standGroup = true, true end
	end
	-- Whose place your target is in. (The button's Friend targeted: the friend, or the NPC once clicked.)
	local function Target()
		if not P.facts.friendly then page.tgt = nil end
		return P.facts.enemy and "Enemy" or P.facts.friendly and (page.tgt or "Friendly") or nil
	end
	-- (Its kind, for the rows' rules. An enemy player with no PvP flag can't be attacked: a neutral player to the rules.)
	local function TellKind()
		local at, row = Target(), nil
		for _, place in ipairs(PLACES) do
			if place[1] == at then
				local id = WhoOf(place)
				row = KIND[id]
				if row == nil then row = "TargetEnemyNPC" end
				if id == "enemies" and stands.unflagged then row = "TargetNeutralPlayer" end
			end
		end
		ns.ShowTargetKind(P.facts, row)
	end
	-- Who the mouse is on: yours, or with the Mouseover line open someone who isn't your target.
	local function Pointed()
		for _, place in ipairs(PLACES) do if P.hot == place[1] then return P.hot end end
		local open = P.OpenNow()
		if open and open.person == "mouse" then return Target() == "Enemy" and "Friendly" or "Enemy" end
	end
	local function Up(id, side)
		local line = P.lineOf[id]
		-- (A service NPC's kind has a tick of its own for each; inside, friendly nameplates are all on or all off.)
		if id == "service" and not DB()[(side == "plates" and "plateService" or "nameService") .. stands.kind]
			and not (side == "plates" and P.facts.instance) then return false end
		return line ~= nil and page.SideUp(line, side)
	end
	-- (keeps: only the lines that keep one up on your target.)
	local function AnyUp(id, side, keeps)
		if side == "names" then id = NAMED[id] or id end
		if (not keeps or KEEPS[id]) and Up(id, side) and not Past(id) then return true end
		for _, also in ipairs(CROWD[id][4]) do
			if (not keeps or KEEPS[also]) and Up(also, side) and not Past(also) then return true end
		end
		return false
	end
	-- A person's kind, in the nameplate rows' words, for what the game's own options hold back.
	local function KindOf(id)
		local row = P.lineOf[id].rows.plates
		return PARTS_OF[id] or row and row.key:sub(7) or nil
	end
	-- What's over it: "plates", "names" or nil. Your target's nameplate goes by the Target line, and by the lines for
	-- particular units; Mouseover only adds, and a nameplate comes before the name (Effects.lua's PlateAlpha and
	-- PlateAlphasOnce, held together by Tools/offline/headstargetmatrix.lua). In dungeons and raids a friendly kind's go by
	-- their own pick there.
	local function Over(place)
		TellGroup()
		TellKind()
		local id = WhoOf(place)
		local at, over = Target() == place[1], Pointed() == place[1]
		-- (The game gives an enemy player with no PvP flag no nameplate: the game's own name, by their row, or nothing.)
		if id == "enemies" and stands.unflagged then return Up(id, "names") and "names" or nil, id end
		local kind, wanted = KindOf(id), at and Up("target", "plates")
		if P.lineOf[id].rows.plates then
			local up
			if P.facts.instance and place[1] ~= "Enemy" then
				up = Up(id, "plates")
			else
				-- (Its kind held back by the game's options: the Target line brings none, and its own lines decide.)
				up = over and Up("mouse", "plates") or wanted and not ns.follow.HoldsTarget(kind, P.facts.combat or false)
					or AnyUp(id, "plates", at and not wanted)
			end
			if up then return "plates", id end
		end
		if over and Up("mouse", "names") then return "names", id end
		local named = at and not (kind and ns.follow.TargetNameHeld(kind)) and Up("target", "names") or false
		-- (A rule on the Target line's name decides it alone. In dungeons and raids names are the game's own: any line adds.)
		if at and not P.facts.instance and KIND[id] ~= false and ns.RuleTest(P.lineOf.target.rows.names.key)
			and not ns.NameTabOff("YourTarget") then
			return named and "names" or nil, id
		end
		return (named or AnyUp(id, "names")) and "names" or nil, id
	end
	page.Over = function(key) for _, place in ipairs(PLACES) do if place[1] == key then return Over(place) end end end
	-- The list beside a person: { value, words }. A person's value is its line's id, "unflagged", or "service:" and its kind.
	-- (Forever only: whether retail gives a player with no PvP flag a nameplate isn't known.)
	local SKIP = { near = true, minor = true, nminor = true, service = true }
	local function Choices(key)
		local list = {}
		for _, group in ipairs(page.groups) do
			for _, who in ipairs(group.key == key and group.people or {}) do
				local under = who.key == "eminions" or who.key == "gminions" or who.key == "fminions" or who.key == "fighting"
				if not SKIP[who.key] and P.lineOf[who.key] then list[#list + 1] = { who.key, (under and "    " or "") .. P.lineOf[who.key].label } end
				if who.key == "enemies" and not ns.isRetail then list[#list + 1] = { "unflagged", "    " .. L["Not PvP flagged"] } end
			end
		end
		if key == "NPCs" then
			for _, kind in ipairs(ns.SERVICE_KINDS) do
				if kind.key ~= "Other" and (kind.key ~= "Quest" or page.Quests()) then list[#list + 1] = { "service:" .. kind.key, kind.label } end
			end
		end
		return list
	end
	local function Chosen(place)
		local id = WhoOf(place)
		return id == "service" and "service:" .. stands.kind or id == "enemies" and stands.unflagged and "unflagged" or id
	end
	-- (value nil: as at first.)
	function page.Stand(key, value)
		local kind = value and value:match("^service:(.+)")
		if kind then stands.kind = kind end
		stands[key] = kind and "service" or value == "unflagged" and "enemies" or value
		if key == "Enemy" then stands.unflagged = value == "unflagged" or nil end
		last = P.OpenNow() -- (a line open already: this came after it)
	end
	page.stands, page.Chosen = stands, function(key) for _, place in ipairs(PLACES) do if place[1] == key then return Chosen(place) end end end
	stage:HookScript("OnHide", function()
		AtFirst()
		page.nearAsked = nil
		last = nil
	end)
	-- An NPC's body, name and title: the one its kind has on your side.
	local function Cast(id)
		if id ~= "npcs" and (id ~= "service" or stands.kind == "Inn") then return nil end
		return CAST[ns.HordeHere() and "Horde" or "Alliance"][id == "npcs" and id or stands.kind]
	end
	-- (The nameplate's other parts: while you're setting them.)
	local function Setting()
		local open = P.OpenNow()
		return open and (open.event and open.event.id == "plateparts" or (P.pick or ""):find("^plate:Part") ~= nil) or false
	end

	for i, place in ipairs(PLACES) do
		local bits, figures, on = {}, {}, nil
		local f = stage:Frame(place[1], 54.5 + (i - 1) * 176, 0, 150, 143, function(art)
			on = CreateFrame("Frame", nil, art)
			on:SetSize(92, 11)
			bits.Threat = { D.Fill(on, -4, -4, 100, 19, 1, 0.23, 0.1, 0.55, "BACKGROUND", -2) }
			bits.edge = { D.Fill(on, -1.5, -1.5, 95, 14, 1, 1, 1, 1, "BACKGROUND", 0) }
			bits.Health = { D.Fill(on, -1, -1, 94, 13, 0, 0, 0, 1, "BACKGROUND", 1), D.Fill(on, 0, 0, 92, 11, 0.09, 0.09, 0.09, 1, "BACKGROUND", 2),
				D.Fill(on, 0, 0, 92, 11, 1, 1, 1, 1, "BORDER", 0), D.Fill(on, 0, 0, 92, 5, 1, 1, 1, 0.16, "BORDER", 1) }
			bits.Name = { D.Words(on, "", -29, -17, 12, 1, 1, 1, 150) }
			bits.Level = { D.Words(on, "12", 97, 0, 10, 1, 0.82, 0, 18, "LEFT") }
			bits.CastBar = { D.Fill(on, 0, 13, 92, 7, 0, 0, 0, 1, "BACKGROUND", 1), D.Fill(on, 1, 14, 50, 5, 1, 0.75, 0.13, 1, "BORDER", 0) }
			local buff, buffBack = D.Icon(on, 3, -16, -18, 13)
			local debuff, debuffBack = D.Icon(on, 5, 95, -18, 13)
			debuffBack:SetColorTexture(0.82, 0.13, 0.13, 1)
			bits.Buffs, bits.Debuffs = { buff, buffBack }, { debuff, debuffBack }
			bits.RaidMarker = { D.File(on, "TargetingFrame\\UI-RaidTargetingIcon_8", -34, -4, 16, 16, "OVERLAY", 1) }
			bits.Classification = { D.Atlas(on, "nameplates-icon-elite-gold", -18, -3, 17, 17, "OVERLAY", 1) }
			bits.Widgets = { D.Words(on, "!", 112, -5, 15, 1, 0.82, 0, 14) }
			bits.icon = { D.Tex(on, -20, -3, 17, 17, "OVERLAY", 1) }
			bits.alone = { D.Words(on, "", -29, -2, 12, 1, 1, 1, 150) }
			bits.small = { D.Words(on, "", -29, 11, 9.5, 0.56, 0.66, 1, 150) }
		end)
		local level = f:GetFrameLevel()
		f.art:SetFrameLevel(level + 3)
		on:SetFrameLevel(level + 4)
		local function Ground(file, layer, r, g, b, a)
			local tex = f:CreateTexture(nil, "BACKGROUND", nil, layer)
			tex:SetTexture(ns.TEXTURES .. file)
			tex:SetVertexColor(r, g, b, a)
			return tex
		end
		local shade, glow = Ground("SoftGlow", 1, 0, 0, 0, 0.75), Ground("SoftGlow", 2, 1, 0.82, 0, 0.3)
		local ring = Ground("QuestMedalRing", 3, 1, 0.9, 0.45, 1)
		local grounds = { shade, glow, ring }
		-- (Beside its body: who it is, a click for the others; gold while its line is open. The mouse, while its line is.)
		local words = CreateFrame("Frame", nil, f)
		words:SetAllPoints()
		words:SetFrameLevel(level + 5)
		local label = D.Words(words, "", 0, 0, 12, 1, 0.82, 0, 84, "LEFT")
		label:SetWordWrap(true)
		local pick
		if not page.demo then
			pick = CreateFrame("Button", nil, words)
			pick:SetFrameLevel(level + 6)
			pick:SetPoint("TOPLEFT", label, "TOPLEFT", -4, 4)
			pick.searchSkip = true
			local arrow = pick:CreateTexture(nil, "ARTWORK")
			arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
			arrow:SetRotation(-math.pi / 2)
			arrow:SetSize(11, 11)
			arrow:SetPoint("BOTTOMRIGHT", -2, 4)
			function pick.Look()
				local c = pick.lit and 0 or pick.over and 1 or 0.77
				if pick.lit then label:SetTextColor(1, 0.82, 0) else label:SetTextColor(c, c, c) end
			end
			pick:SetScript("OnEnter", function() pick.over = true pick.Look() end)
			pick:SetScript("OnLeave", function() pick.over = nil pick.Look() end)
			pick:SetScript("OnClick", function(self)
				if not P.On() then return end
				OpenMenu(self, Choices(place[1]), function() return Chosen(place) end, function(value)
					page.Stand(place[1], value)
					P.Paint()
				end)
			end)
		end
		local pointer = words:CreateTexture(nil, "OVERLAY")
		pointer:SetTexture("Interface\\CURSOR\\Point")
		pointer:SetSize(22, 22)
		pointer:SetPoint("TOPLEFT", 86, -76)
		-- (A model takes no parent's fade: the picture isn't faded here, both columns have a switch of their own.)
		local function Figure(name)
			name = (ns.HordeHere() and HORDE or ALLIANCE)[name] or name
			local how, model = BODY[name], figures[name]
			if not model then
				model = ShowBody(f, how, FLOOR)
				model:SetFrameLevel(level + 1)
				figures[name] = model
			end
			local size, rise = unpack(STAND[stops[steps.now]])
			if model.size ~= size then model.Stand(size, rise) end
			for key, each in pairs(figures) do each:SetShown(key == name) end
			return how, size, rise
		end
		f.figures, f.bits, f.label, f.ring, f.pointer, f.pick = figures, bits, label, ring, pointer, pick
		f.Paint = function(facts)
			local over, id = Over(place)
			local who, open, cast = CROWD[id], P.OpenNow(), Cast(id)
			local body, size, rise = Figure(cast and "npc" .. cast[1] or who[1])
			local wide = body.wide * size
			for _, tex in ipairs(grounds) do tex:SetPoint("CENTER", f, "BOTTOM", 0, FLOOR + 2 + rise) end
			local at, pointed = Target() == place[1], Pointed() == place[1]
			shade:SetSize(wide + 34, 22)
			ring:SetShown(at or pointed)
			ring:SetSize(wide + 16, 18)
			ring:SetDesaturated(not at)
			ring:SetAlpha(at and 1 or 0.45)
			glow:SetShown(at)
			glow:SetSize(wide + 30, 26)
			pointer:SetShown(pointed and P.hot ~= place[1])
			label:SetShown(pick ~= nil)
			if pick then
				local x, said = 80 + wide / 2, page.LabelOf(id)
				if id == "service" then
					for _, kind in ipairs(ns.SERVICE_KINDS) do if kind.key == stands.kind then said = kind.label end end
				elseif id == "enemies" and stands.unflagged then
					said = L["Not PvP flagged"]
				end
				-- (The last one's end short of the picture's edge, 611 wide, with room for its arrow.)
				local room = math.min(84, 611 - 20 - 54.5 - (i - 1) * 176 - x)
				ns.FitWords(label, said, room)
				label:ClearAllPoints()
				label:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 46)
				local across = label.GetWrappedWidth and tonumber(label:GetWrappedWidth()) or label:GetStringWidth()
				pick:SetSize(math.min(room, math.ceil(across)) + 20, (tonumber(label:GetStringHeight()) or 12) + 8)
				pick.lit = open ~= nil and open.person == id
				pick.Look()
			end
			-- (Nothing over it: what was there stays drawn, its art faded out by the picture.)
			if not over then return end
			local bar, all, color, name = over == "plates", Setting(), who[3], cast and L[cast[2]] or who[2]()
			if id == "enemies" and stands.unflagged then color = BLUE end -- (as the game writes it)
			for part, list in pairs(bits) do
				local shown = false
				if bar and (part == "Health" or part == "Name") then
					shown = page.PartUp(id, part)
				elseif bar and all and part ~= "edge" and part ~= "alone" and part ~= "small" and part ~= "icon" then
					shown = not (part == "Level" and ns.isRetail) and page.PartUp(id, part)
				elseif part == "edge" then
					shown = bar and at and page.PartUp(id, "Health") and page.PartUp(id, "Highlight")
				end
				list.shown = shown and true or false
				for n = 1, #list do list[n]:SetShown(list.shown) end
			end
			bits.Health[3]:SetWidth(at and 57 or 92)
			bits.Health[4]:SetWidth(at and 57 or 92)
			bits.Health[3]:SetColorTexture(color[1], color[2], color[3], 1)
			bits.Name[1]:SetText(name)
			-- (A service NPC's name, its title, or both, as you set them.)
			-- (One with no title, a quest giver: the name either way. A kind not ticked is an NPC as any other.)
			local title = id == "service" and DB()["nameService" .. stands.kind] and (not cast and "Innkeeper" or cast and cast[3]) or nil
			title = title and "<" .. L[title] .. ">"
			local titled = title and DB().nameServiceShow == "title"
			local alone, small = bits.alone[1], bits.small[1]
			local pale = PALE[color] or color
			alone:SetShown(not bar)
			alone:SetText(titled and title or name)
			alone:SetTextColor(pale[1], pale[2], pale[3])
			local under = not bar and (not titled and title
				or (id == "friends" or id == "group" or id == "fighting") and page.guild and S.Up(page.guild, facts) and "<Kirin Tor>"
				or id == "trp" and (DB().nameTRP3FullTitle and (ns.HordeHere() and "Elder of Mulgore" or "Lady of Darkshire") or DB().nameTRP3Guild and "<Night Watch>")) or nil
			small:SetShown(under and true or false)
			small:SetText(under or "")
			-- (Two lines: higher, the lower one clear of the head.)
			on:ClearAllPoints()
			on:SetPoint("BOTTOM", f, "BOTTOM", 0, body.high * size + 21 + rise + (under and 10 or 0))
			if not bar and at then
				for _, each in ipairs(bits.RaidMarker) do each:SetShown(open and open.row == page.marker and S.Up(page.marker, facts) or false) end
			end
			-- (A class or role icon beside the bar.)
			local icon, up = bits.icon[1], page.icons
			local role = id == "group" and S.Up(up["plateicon:RoleTank"], facts)
			local class = id == "enemies" and S.Up(up["plateicon:ClassEnemy"], facts)
				or (id == "friends" or id == "group" or id == "allies" or id == "trp" or id == "fighting") and S.Up(up["plateicon:ClassFriendly"], facts)
			local there = bar and not S.Held("handlePlateIcons") and (role or class) or false
			icon:SetShown(there)
			if there then
				local size = 17 * (tonumber(DB().plateIconSize) or 1)
				icon:SetSize(size, size)
				-- (The art plates use: PlateParts.lua, PlateIcons.lua's ROLE_COORDS.)
				if role then
					local c = ns.PLATE_ROLE_COORDS.RoleTank
					icon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
					icon:SetTexCoord(c[1] / 64, c[2] / 64, c[3] / 64, c[4] / 64)
				else
					local c = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[(id == "enemies") == ns.HordeHere() and "PRIEST" or "SHAMAN"] -- (the human's, the tauren's)
					icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
					if c then icon:SetTexCoord(unpack(c)) end
				end
			end
		end
		local function Hovered() if P.pic then P.pic.Paint() end end
		f:HookScript("OnEnter", Hovered)
		f:HookScript("OnLeave", Hovered)
		frames[place[1]] = f
	end
	page.crowd = frames
	function page.Up(key) return page.Over(key) ~= nil end
	function page.IsLit() return false end -- (its ring says it)

	-- A click targets them, and one beside them nobody: the picture's middle button, as if clicked there.
	local AT = { Enemy = 1, Friendly = 2, NPCs = 2 }
	local function Aim(key)
		local now = P.pic.now
		now[2] = AT[key] or 3
		P.SetMoment("mix")
		page.tgt = key == "NPCs" and key or nil
	end
	function page.click(key)
		Aim(key)
		P.Paint()
	end
	-- (A distance picked stands them there, the next step past it. Your target goes by its own row: nobody of that kind is it.)
	function page.StandAt(yards, key)
		for i, each in ipairs(stops) do if each == yards then steps.now = i end end
		if P.pic and Target() == key then Aim(nil) end
	end
	function page.NeedTarget() if P.pic and not Target() then Aim("Enemy") end end
	if not page.demo then
		local ground = CreateFrame("Button", nil, stage)
		ground:SetAllPoints()
		ground:SetFrameLevel(stage:GetFrameLevel())
		ground:SetScript("OnClick", function() page.click(nil) end)
		ground.searchSkip = true
	end
end
