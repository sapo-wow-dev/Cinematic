-- Interface > Nameplates & Names: one list of people, a Nameplate answer and a Name answer for each (2026-12-26,
-- Tools/show-one-page-plan.md; the look: Tools/show-one-page-mock.src.html#heads). The settings are the two old pages' own
-- (plate<column><kind>, name<column><key>, their rules), read and written by UI/ShowRow.lua; the lines by UI/ShowKit.lua.
-- What the game's own options hold back is asked of ns.follow (Plates/FollowGame.lua), never worked out here.
-- Cost: nothing outside the open page. Opened: a line and two buttons for each of up to 21 people; what an answer opens is
-- made at its first opening. A click or a changed game option: each line read again (~40 short reads), the picture's 7.
local _, ns = ...
local L, S, Kit = ns.L, ns.ShowRow, ns.ShowPageKit
if not (Kit and ns.ShowPicture) then return end

local W = ns.CARD_WIDTH - 8
local PLATE_X, NAME_X = math.floor(W * 0.405), math.floor(W * 0.705)
local CELL_W = NAME_X - PLATE_X - 6
local LINE_H, HEAD_H = 30, 28
local TAB = "tabOn:Nameplates:"
local GOLD, SOFT = { 1, 0.82, 0 }, { 0.66, 0.66, 0.68 }
local SIDES = { "plates", "names" }
local function DB() return ns.GetDB() end

-- The people: key, name, its Nameplate row, its Name row, the line it belongs under.
local function People()
	local function Group(key, label, plateTab, nameTab, list) return { key = key, label = label, plateTab = TAB .. plateTab, nameTab = TAB .. nameTab, list = list } end
	local friendly = {
		{ "group", L["Group members"], "GroupMembers", "GroupMembers" },
		{ "gminions", L["Minions"], "GroupMinions", "GroupMinions", "group" },
		{ "friends", L["Friendly players"], "Friends", "Friends" },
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
			{ "near", L["Enemies in"], "NearbyEnemies", nil },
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
-- In dungeons and raids a friendly kind's plates are all on or all off: the setting each goes by.
local INSIDE = { Friends = "Friends", GroupMembers = "Friends", RecentAllies = "Friends", TRP3Players = "Friends",
	FriendlyMinions = "FriendlyMinions", GroupMinions = "FriendlyMinions", MyPet = "FriendlyMinions",
	FriendlyNPCs = "FriendlyNPCs", ServiceNPCs = "FriendlyNPCs" }
local GROUPED = { GroupMembers = true, GroupMinions = true }
local OWN = {}
for _, kind in ipairs(ns.PLATE_OWN_PART_KINDS) do OWN[kind] = true end
-- Whose parts a person's plate has.
local PARTS_OF = { target = "EnemyNPCs", mouse = "EnemyNPCs", near = "EnemyNPCs", pet = "FriendlyMinions", group = "Friends",
	gminions = "FriendlyMinions", allies = "Friends", trp = "Friends", service = "FriendlyNPCs" }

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
-- A kind's own parts from the Parts line's, over what it had: what you see is what you go on changing.
local PREFIXES = { "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup", "plateTargetEnemy",
	"plateTargetFriendly", "plateInCities", "plateInPvP", "plateInBGs", "plateInInstances" }
local function TakeParts(kind)
	local db = DB()
	for _, part in ipairs(ns.PLATE_PARTS) do
		for _, prefix in ipairs(PREFIXES) do db[prefix .. "Part" .. kind .. part] = db[prefix .. "Part" .. part] and true or false end
		if type(db.frameRules) == "table" then db.frameRules["plate:Part" .. kind .. part] = db.frameRules["plate:Part" .. part] end
	end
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
		friends = { 1 }, group = { 1 }, allies = { 1 }, trp = { 1 }, pet = { 1, 2 }, fminions = { 1, 2 }, gminions = { 1, 2 },
		npcs = { 1 }, service = { 1 } },
	names = { enemies = { 1 }, eminions = { 2 }, critters = { 3 }, hostile = { 4 }, neutral = { 4 }, friends = { 1 }, group = { 1 },
		allies = { 1 }, trp = { 1 }, fminions = { 2 }, gminions = { 2 }, self = { 3 }, npcs = { 1 }, service = { 1 } },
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
local function Yards(yards, any)
	if yards == 0 and any then return L["Any"] end
	return yards == 5 and L["Melee"] or L["%d yd"]:format(yards)
end
local function YardList(most, any)
	local list = {}
	for _, yards in ipairs(ns.YARD_STEPS) do
		if yards <= most then list[#list + 1] = { yards, Yards(yards) } end
	end
	if any then list[#list + 1] = { 0, L["Any"] } end
	return list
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
	local text, room, more = cell.words, CELL_W - 27, 0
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
	P.gameOpen = nil -- (the one game box open: "plates|Enemy", with "more:" the one under + More)
	for _, group in ipairs(groups) do folds[group.key] = { id = "Nameplates/list/" .. group.key, open = false } end
	local function Unfolded(group) return group.key == "" or kit.SectionState.Restore(folds[group.key]) and true or false end
	local function OpenGame(id)
		P.gameOpen = P.gameOpen ~= id and id or nil
		for _, card in ipairs(P.cards) do card.open = nil end
		P.Layout()
		kit.Refresh()
	end

	P.OpenGame = OpenGame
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
	local range = P.Text(head, "GameFontNormalSmall", L["Range"], "RIGHT", PLATE_X - 14 - W)
	range:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	card:Part(head)
	for _, side in ipairs(SIDES) do
		local x, plates = side == "plates" and PLATE_X or NAME_X, side == "plates"
		local words = P.Text(head, "GameFontNormal", plates and L["Nameplate"] or L["Name"], "LEFT", x + 8)
		words.searchSkip = true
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
		over:SetPoint("TOPLEFT", 4, -1)
		over:SetPoint("BOTTOMRIGHT", -4, 1)
		over:SetColorTexture(1, 1, 1, 0.05)
		cell.dot = cell:CreateTexture(nil, "ARTWORK")
		cell.dot:SetTexture(ns.HELP_DISC)
		cell.dot:SetSize(7, 7)
		cell.dot:SetPoint("LEFT", 8, 0)
		cell.words = P.Text(cell, "GameFontHighlightSmall", "", "LEFT", 21)
		cell.words:SetWidth(CELL_W - 27)
		cell.words:SetJustifyH("LEFT")
		cell.words.searchSkip = true
		cell.row, cell.side = row, side
		cell.RowId = function() return row.key end
		cell.searchLabel, cell.searchTip = label .. ": " .. (side == "plates" and L["Nameplate"] or L["Name"]), row.tip
		cell.searchEdges = { top = line, bottom = line, left = cell, right = cell }
		cell.searchAlways = true
		cell:SetScript("OnClick", function() P.OpenSide(line, side) end)
		cell:SetScript("OnEnter", function(self)
			P.hot = line.person
			P.Lit()
			if not self.short and not self.words:IsTruncated() then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(label, 1, 1, 1)
			GameTooltip:AddLine(self.full, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		cell:SetScript("OnLeave", function()
			if P.hot == line.person then P.hot = nil end
			GameTooltip:Hide()
			P.Lit()
		end)
		P.controls["row:" .. row.key] = cell
		return cell
	end
	-- A person: the name, the two answers, what each opens. rows: { plates = row, names = row }.
	local function Person(group, id, label, rows, kin, when)
		local line = card:Line(label, { opens = true, when = function()
			if when then return when() end
			if not Unfolded(group) then return false end
			if not kin or card.open == P.lineOf[kin] or card.open and card.open.person == id then return true end
			-- (Minions, Minor: only while their kind's is open, or when an answer isn't the same.)
			for _, side in ipairs(SIDES) do
				local mine, theirs = rows[side], P.lineOf[kin].rows[side]
				if mine and theirs and (S.Says(mine)) ~= (S.Says(theirs)) then return true end
			end
			return false
		end })
		line:SetHeight(LINE_H)
		line.person, line.rows, line.group, line.cells = id, rows, group, {}
		line.chev:SetAlpha(0)
		line.over:SetAlpha(0)
		line.opened:SetAlpha(0)
		line.text:ClearAllPoints()
		line.text:SetPoint("LEFT", kin and 32 or 14, 0)
		P.Fit(line.text, (group.key ~= "" and rows.plates or not rows.names) and PLATE_X - 40 or PLATE_X - 20)
		line.text.searchSkip = true
		line.side = rows.plates and "plates" or "names"
		line:SetScript("OnClick", function() P.OpenSide(line, line.side) end)
		line:HookScript("OnEnter", function() P.hot = id P.Lit() end)
		line:HookScript("OnLeave", function() if P.hot == id then P.hot = nil P.Lit() end end)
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
		return line
	end
	function P.OpenSide(line, side, stay)
		local open = card.open ~= line or line.side ~= side
		if not open and stay then return end
		if open and line.group.key ~= "" and not Unfolded(line.group) then kit.SectionState.Save(folds[line.group.key], true) end
		line.side, line.row = side, line.rows[side]
		P.gameOpen = nil
		P.Open(line, open)
		if open then P.RevealLine(line) end
	end

	-- A section's heading: a click folds it; its distance; what the game holds back, only while it does.
	local RANGES = {
		Enemy = { key = "plateNearYards", label = L["Enemies in"], tip = L["How near an enemy must be."],
			list = function() return YardList(ns.YARD_STEPS[#ns.YARD_STEPS]) end,
			says = function() return Yards(DB().plateNearYards or ns.NEAR_YARDS) end },
		Friendly = { key = "plateWithinFriendly" }, NPCs = { key = "plateWithinNPCs" },
	}
	for _, how in pairs(RANGES) do
		local key = how.key
		how.get = function() return DB()[key] end
		if not how.list then
			how.label, how.tip = L["Show within (yd)"], L["Farther ones fade out in CineMode. Your target, pet and group keep to their own rows."]
			how.list = function() return YardList(ns.FRIEND_YARDS_MAX, true) end
			how.says = function() return Yards(DB()[key] or 0, true) end
			how.set = function(value)
				DB()[key] = value
				ns.PlateWithin.Changed()
			end
		else
			how.set = function(value) DB()[key] = value end
		end
	end
	-- (What a column goes by here, as a button that opens its game box.)
	local function GameButton(parent, side, group, more)
		local id = (more and "more:" or "") .. side .. "|" .. group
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
			local loud = not Dead(side) and off ~= nil and #off > 0
			local shown = more or loud or P.gameOpen == id
			button:SetShown(shown)
			if not shown then return end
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
			if not more and off and #off == 0 then words = L["Your game options"] .. ": " .. words end
			button.words:SetText(words)
			button.chev:SetText(P.gameOpen == id and "v" or ">")
			button:SetAlpha(Dead(side) and 0.4 or 1)
		end
		return button, id
	end
	-- (A line with the two of them, and the box of the open one under it.)
	local function GameLine(list, group, more)
		local line = CreateFrame("Frame", nil, list.host)
		line:SetSize(W, HEAD_H)
		list:Part(line)
		line.buttons, line.boxes = {}, {}
		for _, side in ipairs(SIDES) do
			local button, id = GameButton(line, side, group, more)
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
	local function Heading(group)
		local line = GameLine(card, group.key)
		line.hair = P.Hair(line, 10)
		local fold = CreateFrame("Button", nil, line)
		fold:SetPoint("TOPLEFT")
		fold:SetHeight(HEAD_H)
		fold.chev = P.Text(fold, "GameFontNormalSmall", ">", "LEFT", 14)
		fold.words = P.Text(fold, "GameFontNormal", group.label, "LEFT", 30)
		fold.words.searchSkip = true
		fold.dot = fold:CreateTexture(nil, "ARTWORK")
		fold.dot:SetTexture(ns.HELP_DISC)
		fold.dot:SetSize(7, 7)
		fold.dot:SetPoint("LEFT", fold.words, "RIGHT", 8, 0)
		fold.dot:SetVertexColor(0.21, 0.82, 0.3)
		local over = fold:CreateTexture(nil, "HIGHLIGHT")
		over:SetAllPoints()
		over:SetColorTexture(1, 1, 1, 0.04)
		fold:SetScript("OnClick", function()
			local open = not Unfolded(group)
			kit.SectionState.Save(folds[group.key], open)
			if not open and card.open and card.open.group == group then card.open = nil end
			P.Layout()
			kit.Refresh()
		end)
		fold.searchSkip = true
		line.fold = fold
		local how = RANGES[group.key]
		local pick = MenuButton(P, line, how)
		pick:SetPoint("RIGHT", line, "TOPLEFT", PLATE_X - 14, -HEAD_H / 2)
		pick.searchEdges = { top = line, bottom = line, left = line, right = line }
		line.pick = pick
		line.fit = function(self)
			local open = Unfolded(group)
			fold.chev:SetText(open and "v" or ">")
			pick:Refresh()
			local dead = Dead("plates")
			pick:SetEnabled(not dead)
			pick:SetAlpha((dead or group.key == "Enemy" and S.Read(P.rowOf["plate:NearbyEnemies"]) == "never") and 0.45 or 1)
			fold:SetWidth(PLATE_X - 14 - pick:GetWidth() - 2)
			P.Fit(fold.words, fold:GetWidth() - 45)
			fold.words:SetTextColor(1, 0.82, 0) -- (gold in smaller letters too)
			return self.FitGame(HEAD_H)
		end
		line.paint = function()
			local up = false
			if not Unfolded(group) then
				for _, person in ipairs(persons) do
					if person.group == group then
						for _, side in ipairs(SIDES) do up = up or person.rows[side] and page.SideUp(person, side) or false end
					end
				end
			end
			fold.dot:SetShown(up)
		end
		headings[#headings + 1] = line
	end

	-- The list.
	local all = page.allNames
	local function AllAlways() return S.Read(all) == "always" end
	local top = Person(groups[1], "all", L["All names"], { names = all }, nil, function() return not AllAlways() end)
	for _, group in ipairs(groups) do
		if group.label then Heading(group) end
		for _, each in ipairs(group.people) do Person(group, each.key, each.label, each.rows, each.kin) end
	end

	-- What the plates have on them.
	local second = P.Card({ gap = 10 })
	for _, event in ipairs(page.brings) do P.EventLine(second, event) end
	local render = page.render
	if #render > 0 then
		local line = second:Line(L["Render distance"], { opens = true, dot = true, wide = true, value = function()
			local out = {}
			for _, each in ipairs(render) do out[#out + 1] = each[2] .. " " .. L["%d yd"]:format(ns.PlateWithin.GetRender(each[1]) or 0) end
			return table.concat(out, S.DOT)
		end })
		line.dot:Hide()
		P.OpenPart(line, function(body)
			for _, each in ipairs(render) do
				local cvar = each[1]
				body:Slide(each[2], { min = ns.PlateWithin.RENDER_MIN, max = ns.PlateWithin.RENDER_MAX, step = ns.PlateWithin.RENDER_STEP,
					fmt = L["%d yd"], tip = L["How far away nameplates show, in yards."] .. " "
						.. L["This is the game's own setting, for this character. Reset page puts yours back."],
					label = L["Render distance"] .. ": " .. each[2],
					get = function() return ns.PlateWithin.GetRender(cvar) or ns.PlateWithin.RENDER_MIN end,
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
	-- (The game's own, all of them: a gold frame.)
	local game = P.Card({ bare = true, gap = 10, when = function() return P.moreOpen and true or false end })
	ns.CardBox(game.frame, { 0.1, 0.086, 0.03 }, { 0.42, 0.35, 0.12, 1 }, 10)
	local gameHead = CreateFrame("Frame", nil, game.host)
	gameHead:SetSize(W, 30)
	game:Part(gameHead)
	P.Text(gameHead, "GameFontNormal", L["Your game options"], "LEFT", 14).searchSkip = true
	P.Text(gameHead, "GameFontNormal", L["Nameplate"], "LEFT", PLATE_X + 8).searchSkip = true
	P.Text(gameHead, "GameFontNormal", L["Name"], "LEFT", NAME_X + 8).searchSkip = true
	for _, group in ipairs(groups) do
		if group.label then
			local line = GameLine(game, group.key, true)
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
				spot.searchTip = group.label .. ": " .. (side == "plates" and L["Nameplate"] or L["Name"])
				local button = line.buttons[side]
				spot.searchEdges = { top = button, bottom = button, left = button, right = button }
				spot.openSection = function()
					P.moreOpen = true
					P.gameOpen = "more:" .. side .. "|" .. group.key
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
					local words = ("%s %s"):format(L["Enemies in"], Yards(DB().plateNearYards or ns.NEAR_YARDS))
					if line.text:GetText() ~= words then line.text:SetText(words) end
				end
				for side, cell in pairs(line.cells) do
					local words = S.Says(cell.row)
					local off = cell.row.heldOff and cell.row.heldOff()
					if off then words = "|cffff5a4a" .. L["Off in game"] .. "|r" end
					SayIn(cell, words)
					local open = card.open == line and line.side == side
					cell.lit:SetShown(open)
					local c = open and GOLD or SOFT
					cell.words:SetTextColor(c[1], c[2], c[3])
					local up = page.SideUp(line, side)
					cell.dot:SetVertexColor(up and 0.21 or 0.29, up and 0.82 or 0.29, up and 0.3 or 0.31, 1)
					cell:SetAlpha(Dead(side) and 0.4 or 1)
				end
			end
		end
		for _, line in ipairs(headings) do line.paint() end
		if page.Arrange then page.Arrange() end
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
	local page = { rows = {}, more = {}, groups = {}, anyFrame = true, brings = {}, render = {} }
	local groupOf = {} -- (a names row's key -> its line in ns.NAME_GROUPS)
	for _, group in ipairs(ns.NAME_GROUPS) do
		for _, key in ipairs(group.keys) do groupOf[key] = group end
	end
	page.allNames = NameRow("AllNames", L["All names"], { key = "AllNames", cvars = {}, plateOnly = true, keys = { "AllNames" } },
		{ apply = function() if page.allNames.moved then page.allNames.moved() end end, tip = L[" Every other names row shows only where this one does."]:match("^%s*(.*)$") })

	-- The parts: the Parts line's rows, and each kind's own.
	local parts, partRows, ownKinds, P = PartList(), {}, {}, nil
	for _, part in ipairs(parts) do partRows[part[1]] = PlateRow("Part" .. part[1], part[2], { tip = part[3] }) end
	local function OwnParts(kind, label, tab)
		local items, own = {}, "plateOwnParts" .. kind
		for _, part in ipairs(parts) do
			items[#items + 1] = { text = part[2], tip = part[3], name = label .. ": " .. part[2], part = part[1], likeRow = partRows[part[1]],
				own = PlateRow("Part" .. kind .. part[1], part[2], { locked = INSIDE[kind] ~= nil }) }
		end
		return { kind = "chips", label = L["Parts"], items = items, keep = true, records = { own }, need = function() return not S.Held(tab) end,
			like = { text = L["Same as Parts"], key = own, tip = L["Gives these nameplates their own parts instead of the ones under Parts."],
				get = function() return not DB()[own] end,
				set = function(same, clicked)
					DB()[own] = not same
					if same then return end
					if clicked then TakeParts(kind) else ns.CopyDefaultPlateParts(kind) end
				end } }
	end
	local function Inside(kind, target)
		local key, id = "plateInstance" .. kind, "inside:" .. kind
		S.Gate(TAB .. "Instances", id, function() DB()[key] = "hide" end)
		local choices = { { "hide", L["Hidden"] }, { "show", L["Shown"] } }
		if target then choices[3] = { "target", L["With a friendly target"] } end
		return { kind = "picks", key = key, label = L["Dungeons & raids"], choices = choices, keep = true,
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
	local function Kinds(prefix)
		local questie = ns.QuestieMinimapPossible and ns.QuestieMinimapPossible()
		local quests = ns.QuestGiversPossible and ns.QuestGiversPossible() or questie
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
		return { kind = "chips", label = L["Kinds"], tip = L["Which kinds of title show. Tick the ones you want."], items = Kit.Flags(list, { apply = Changed }) }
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
		return { kind = "custom", label = L["Your game options"], keep = true, need = function() return row.heldOff() end,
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
				local row = NameRow(name, whole, groupOf[name], { showLabel = L["Name"], fold = group.nameTab, fields = fields, under = page.allNames })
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
	local chips, partTab = {}, TAB .. "Parts"
	for _, part in ipairs(parts) do
		chips[#chips + 1] = { text = part[2], tip = part[3], name = L["Parts"] .. ": " .. part[2], own = partRows[part[1]], part = part[1] }
	end
	page.parts = chips
	local function Count(list)
		local on = 0
		for _, item in ipairs(list) do if S.Read(item.own) ~= "never" then on = on + 1 end end
		return on == #list and L["All"] or ("%d / %d"):format(on, #list)
	end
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

	-- What shows over a person in the picture's moment.
	function page.SideUp(line, side)
		local row = line.rows[side]
		if not row or not ColumnOn(side) or side == "names" and HeldBack() then return false end
		if S.Up(row, page.P.facts) then return true end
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

-- The picture: people standing about, their nameplate or name over them; only that comes and goes.
local RED, YELLOW, GREEN, BLUE = { 0.88, 0.19, 0.12 }, { 0.94, 0.82, 0 }, { 0.13, 0.69, 0.17 }, { 0.43, 0.55, 1 }
local CROWD = { -- person = { face, name, color, what its plate has besides bar, name and level }
	target = { "TARGET", "Gnoll Brute", RED, { CastBar = true, Debuffs = true, Threat = true, Highlight = true, RaidMarker = true, Classification = true } },
	mouse = { "TARGET", "Gnoll Mystic", RED, { Buffs = true } }, near = { "FOE2", "Defias Thug", RED, { Threat = true } },
	enemies = { "FOE1", "Garrosh", RED, { Buffs = true } }, eminions = { "PET", "Wolf", RED, {} },
	hostile = { "FOE2", "Bandit", RED, { Widgets = true } }, minor = { "TARGET", "Whelp", RED, {} },
	neutral = { "NEUT", "Prospector", YELLOW, {} }, nminor = { "PET", "Young boar", YELLOW, {} }, critters = { "PET", "Rabbit", { 0.79, 0.79, 0.69 }, {} },
	pet = { "PET", "Misha", GREEN, {} }, self = { "PLAYER", "Thrall", BLUE, {} }, group = { "PLAYER", "Rexxar", GREEN, { Buffs = true } },
	gminions = { "PET", "Leokk", GREEN, {} }, friends = { "PARTY", "Varian", BLUE, {} }, fminions = { "PET", "Imp", BLUE, {} },
	allies = { "ELF", "Tyrande", BLUE, {} }, trp = { "FOCUS", "Lady Prestor", BLUE, {} }, npcs = { "PARTY", "Guard", GREEN, {} },
	service = { "DWARF", "Farley", GREEN, {} },
}
local SCENES = { { "target", "mouse", "near", "enemies", "group", "friends", "service" },
	{ "enemies", "eminions", "hostile", "minor", "neutral", "nminor", "critters" },
	{ "group", "gminions", "friends", "fminions", "allies", "trp" }, { "target", "group", "pet", "self", "npcs", "service" } }
ns.ShowScenes = ns.ShowScenes or {}
ns.ShowScenes.Nameplates = function(stage, D)
	local P = stage.P
	local page, frames = P.page, {}
	local function Make(id)
		local who = CROWD[id]
		local name, color = who[2], who[3]
		local bits = {}
		local f = stage:Frame(id, 0, 3, 90, 124, function(on)
			on:ClearAllPoints()
			on:SetSize(62, 50)
			on:SetPoint("TOP", 0, -6)
			bits.Threat = { D.Fill(on, -3, 17, 68, 15, 1, 0.23, 0.1, 0.55, "BACKGROUND", -2) }
			bits.Highlight = { D.Fill(on, -1, 19, 64, 11, 1, 1, 1, 1, "BACKGROUND", 0) }
			bits.Health = { D.Fill(on, 0, 20, 62, 9, 0, 0, 0, 1, "BACKGROUND", 1), D.Fill(on, 1, 21, 60 * (id == "target" and 0.62 or 1), 7, color[1], color[2], color[3], 1, "BORDER", 0),
				D.Fill(on, 1, 21, 60 * (id == "target" and 0.62 or 1), 3, 1, 1, 1, 0.18, "BORDER", 1) }
			bits.Name = { D.Words(on, name, -14, 8, 8.5, 1, 1, 1, 90) }
			bits.Level = { D.Words(on, "12", 44, 20, 7.5, 1, 0.82, 0, 16) }
			bits.CastBar = { D.Fill(on, 0, 30, 62, 6, 0, 0, 0, 1, "BACKGROUND", 1), D.Fill(on, 1, 31, 33, 4, 1, 0.75, 0.13, 1, "BORDER", 0) }
			local buff, buffBack = D.Icon(on, 3, -2, -2, 10)
			local debuff, debuffBack = D.Icon(on, 5, 53, -2, 10)
			debuffBack:SetColorTexture(0.82, 0.13, 0.13, 1)
			bits.Buffs, bits.Debuffs = { buff, buffBack }, { debuff, debuffBack }
			bits.RaidMarker = { D.File(on, "TargetingFrame\\UI-RaidTargetingIcon_8", 25, -4, 12, 12, "OVERLAY", 1) }
			bits.Classification = { D.Atlas(on, "nameplates-icon-elite-gold", -8, 17, 15, 15, "OVERLAY", 1) }
			bits.Widgets = { D.Words(on, "!", 40, -4, 12, 1, 0.82, 0, 12) }
			bits.icon = { D.Tex(on, -15, 18, 12, 12, "OVERLAY", 1) }
			bits.alone = { D.Words(on, name, -14, 20, 9, color[1], color[2], color[3], 90) }
			bits.title = { D.Words(on, "<Innkeeper>", -14, 20, 9, color[1], color[2], color[3], 90) }
			bits.small = { D.Words(on, "", -14, 30, 8, 0.56, 0.66, 1, 90) }
		end)
		D.Face(f, who[1], 25, 57, 40, "BACKGROUND", 0)
		f.who = D.Words(f, "", -4, 101, 9, 1, 1, 1, 98)
		f.Paint = function(facts)
			local line = P.lineOf[id]
			local plate, alone = line.rows.plates and page.SideUp(line, "plates"), false
			if not plate then alone = page.SideUp(line, "names") end
			-- (Neither: what it would have, faint.)
			local bar = plate or not alone and line.rows.plates ~= nil
			local pick = P.OpenNow() and P.pick or ""
			for part, list in pairs(bits) do
				local shown = false
				if CROWD[id][4][part] or part == "Health" or part == "Name" or part == "Level" then
					shown = bar and not (part == "Level" and ns.isRetail) and page.PartUp(id, part)
						and ((part ~= "Threat" and part ~= "CastBar") or facts.combat or pick:sub(-#part) == part) or false
				end
				bits[part].shown = shown
				for i = 1, #list do list[i]:SetShown(shown) end
			end
			local titled = id == "service" and DB().nameServiceShow == "title"
			for _, each in ipairs(bits.alone) do each:SetShown(not bar and not titled) end
			for _, each in ipairs(bits.title) do each:SetShown(not bar and titled) end
			local small = bits.small[1]
			local words = not bar and (id == "service" and not titled and "<Innkeeper>"
				or id == "friends" and page.guild and S.Up(page.guild, facts) and "<Kirin Tor>"
				or id == "trp" and (DB().nameTRP3FullTitle and "Lady of Darkshire" or DB().nameTRP3Guild and "<Night Watch>")) or nil
			small:SetShown(words ~= nil and words ~= false)
			small:SetText(words or "")
			if not bar and alone and id == "target" then
				for _, each in ipairs(bits.RaidMarker) do each:SetShown(S.Up(page.marker, facts)) end
			end
			-- (A class or role icon beside the bar.)
			local icon, up = bits.icon[1], page.icons
			local role = id == "group" and S.Up(up["plateicon:RoleTank"], facts)
			local class = id == "enemies" and S.Up(up["plateicon:ClassEnemy"], facts)
				or (id == "friends" or id == "group" or id == "allies" or id == "trp") and S.Up(up["plateicon:ClassFriendly"], facts)
			local there = bar and not S.Held("handlePlateIcons") and (role or class) or false
			icon:SetShown(there)
			if there then
				local size = 12 * (tonumber(DB().plateIconSize) or 1)
				icon:SetSize(size, size)
				-- (The art plates use: PlateParts.lua, PlateIcons.lua's ROLE_COORDS.)
				if role then
					local c = ns.PLATE_ROLE_COORDS.RoleTank
					icon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
					icon:SetTexCoord(c[1] / 64, c[2] / 64, c[3] / 64, c[4] / 64)
				else
					local c = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[id == "enemies" and "WARRIOR" or "PALADIN"]
					icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
					if c then icon:SetTexCoord(unpack(c)) end
				end
			end
		end
		frames[id] = f
	end
	-- Who stands there: the kinds you're setting.
	function page.Arrange()
		local open = P.OpenNow()
		local at, scene = open and open.person, SCENES[1]
		for _, each in ipairs(SCENES) do
			local found = false
			for _, id in ipairs(each) do if id == at then found = true end end
			if found then scene = each break end
		end
		local here = {}
		for _, id in ipairs(scene) do
			if P.lineOf[id] then
				if not frames[id] then Make(id) end
				here[#here + 1] = id
			end
		end
		local w = math.min(100, 600 / #here)
		local x = (611 - w * #here) / 2
		for _, f in pairs(frames) do f:Hide() end
		for i, id in ipairs(here) do
			local f = frames[id]
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", x + (i - 1) * w + (w - 90) / 2, -3)
			local label = P.lineOf[id].label
			if id == "near" then label = ("%s %s"):format(label, Yards(DB().plateNearYards or ns.NEAR_YARDS)) end
			f.who:SetText(label)
			f:Show()
		end
	end
	function page.Up(id)
		local line = P.lineOf[id]
		return page.SideUp(line, "plates") or page.SideUp(line, "names")
	end
	page.IsLit = function(f, hot) -- (or open)
		local open = P.OpenNow()
		local at = open and (open.person or open.row and (open.row == page.guild and "friends" or open.row == page.marker and "target"))
		return hot == f.id or at == f.id
	end
end
