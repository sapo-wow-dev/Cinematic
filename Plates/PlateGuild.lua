-- Cinematic: players' guilds and NPCs' titles under their names on plates
-- showing their name alone (CineMode, away from dungeons and raids). There
-- the name sits on the plate in place of the one over the unit's head, which
-- the game takes away with its second line: this puts that line back. A
-- guild as far as the Names grid's Guild names row keeps guilds up
-- (ns.plateGuildLevel, from Effects) and the name shows; an NPC's title
-- (<Innkeeper>) wherever its name shows, as over heads. Drawn like the name
-- above it: its font, colour, shadow and size.
local _, ns = ...
local CreateFrame = ns.TimedFile("Plates/PlateGuild.lua")
local L = ns.L

local lines = {} -- [plate] = guild text
local shares = {} -- [plate] = how far its name shows on a name-only plate (0 to 1)
local textShares = {} -- [plate] = how much of the name's own text shows (less for Titles only)
-- [plate] = its NPC's title, or false for none; nil not read yet (or the
-- game wouldn't say: read again in a while, or after the fight).
local titles = {}
local titleTried = {} -- [plate] = when its title was last asked for and not given
local titleUnit = {} -- [plate] = the GUID its title is for (a plate given a new unit reads it anew)
local serviceMatch = {} -- [plate] = whether its title fits a Service NPCs kind ticked; nil not worked out yet
-- [plate] = the same for the Nameplates page's Service NPCs row: the Kinds
-- ticks as saved, whether the Names tab they sit on is on or not (2026-12-11).
local servicePlate = {}
-- [plate] = whether its NPC, one with no title, is an auctioneer by its name;
-- nil not worked out yet (PlateAuctioneer).
local auctioneers = {}
local TITLE_RETRY = 2 -- seconds
local ServiceIcon -- (below: the Icons tick's icon for a title)
local titleIcons = {} -- [title] = its Icons tick's icon file, or false for none
local SERVICE_ICON_SIZE = 20 -- (its height on plates, before the name's scale)
-- (Times Service NPCs' Icons size slider, nameServiceIconScale.)
-- (A Name Style setting (the titles' Icons, Brackets, Icon size): its default
-- while Name Style or the Names icon is off (not Style's: 2026-12-06); page off =
-- every setting on it off. Audit 2026-11-25: read as saved.)
local function NameStyled(key)
	if ns.NameStyleOn() then return ns.db[key] end -- (Name Style's own switch since 2026-12-06: Core.lua)
	return ns.DEFAULTS[key]
end
-- (A Service NPCs kind's tick (nameService<kind>, Quest givers, Use Questie
-- DB): off while its tab on the Names grid, or a switch over it, is off.
-- Audit 2026-11-25: read as saved.)
local function KindOn(key)
	return not ns.MasterOff(key) and ns.db[key]
end
-- (Each plate's match and each title's icon kept are worked out again as that
-- tab goes off or on: they read its ticks. Audit 2026-11-25.)
local kindsTabOff
local function KindsFresh()
	local off = ns.MasterOff("nameServiceVendor")
	if off ~= kindsTabOff then
		kindsTabOff = off
		wipe(serviceMatch)
		wipe(titleIcons)
	end
end
-- Titles as icons: whether, in front of the name rather than under it, and the size the name theme gives
-- them (NameThemes.lua; nil with Style left out: words). Every reader here asks this.
local function Icons()
	if ns.NameServiceIcons then return ns.NameServiceIcons() end
end
local function IconSize()
	local scale = tonumber(NameStyled("nameServiceIconScale")) or 1
	local _, front, themePx = Icons()
	-- (In front of the name: as big as service NPCs' names are set, one size for all of them still.)
	if front and ns.NameLookValue then
		scale = scale * (tonumber((ns.NameLookValue("ServiceNPCs", "SizePx"))) or ns.NAME_PX_BASE) / ns.NAME_PX_BASE
	end
	return math.max(4, math.floor((themePx or SERVICE_ICON_SIZE) * scale + 0.5))
end

local function Known(value)
	return not (issecretvalue and issecretvalue(value))
end

local function Usable(frame)
	return type(frame) == "table" and frame.SetAlpha and ns.Reachable(frame)
end

-- The unit's guild as the game writes it under names, or nil.
local function GuildText(unit)
	local ok, guild = pcall(GetGuildInfo, unit)
	if not ok or type(guild) ~= "string" then
		return nil
	end
	if issecretvalue and issecretvalue(guild) then
		return nil
	end
	return guild ~= "" and ("<" .. guild .. ">") or nil
end

-- Whether a unit is a player (by its GUID: on WoW Forever UnitIsPlayer can
-- say no for players after a buff).
local function IsPlayer(unit)
	local ok, guid = pcall(UnitGUID, unit)
	if ok and Known(guid) and type(guid) == "string" then
		return guid:find("^Player%-") ~= nil
	end
	local okPlayer, player = pcall(UnitIsPlayer, unit)
	return okPlayer and Known(player) and player and true or false
end

-- Where the game has no tooltip data (Classic Era): a hidden tooltip of our
-- own, its second line read straight after.
local scanTip
local function ScanLine2(unit)
	if not scanTip then
		scanTip = CreateFrame("GameTooltip", "CinematicTitleScanTip", nil, "GameTooltipTemplate")
	end
	scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanTip:SetUnit(unit)
	local line = _G.CinematicTitleScanTipTextLeft2
	local text = scanTip:NumLines() >= 2 and line and line:GetText() or nil
	scanTip:Hide()
	return text
end

-- An NPC's title as the game writes it under its name (<Innkeeper>): the
-- second line of its tooltip, unless that's its level line ("Level 30
-- Humanoid": no title). false for none, nil when the game won't say (no
-- tooltip data, a secret line). Pets, totems and other units players control
-- have none (their second line is their owner's).
local function NPCTitle(unit)
	local tooltipData = C_TooltipInfo and C_TooltipInfo.GetUnit
	if not tooltipData and not (GameTooltip and GameTooltip.SetUnit) then
		return false
	end
	local okControlled, controlled = pcall(UnitPlayerControlled, unit)
	if okControlled and Known(controlled) and controlled then
		return false
	end
	-- (Its second value: true when read off a second line the game gave, so
	-- worth saving for its kind of NPC; a missing line could be the game not
	-- ready yet.)
	local ok, title, sure = pcall(function()
		local text
		if tooltipData then
			local data = C_TooltipInfo.GetUnit(unit)
			local line = data and type(data.lines) == "table" and data.lines[2]
			if not line then
				return false, false
			end
			text = line.leftText
		else
			text = ScanLine2(unit)
		end
		if not Known(text) then
			return nil, false
		end
		if type(text) ~= "string" or text == "" then
			return false, false
		end
		if LEVEL and text:find(LEVEL, 1, true) then
			return false, true
		end
		return "<" .. text .. ">", true
	end)
	if ok then
		return title, sure == true
	end
	return nil, false
end

-- Titles saved between sessions by NPC ID (every Stormwind City Guard shares
-- one; a GUID is one spawn's, new each respawn), false for none: an NPC's
-- title hardly ever changes. CinematicDB.npcTitles = { locale, build, count,
-- titles }, started afresh in another game language or game build (a patch
-- can rename titles), or past NPC_TITLES_KEPT. Not a setting: profiles
-- copy ns.DEFAULTS' keys only. (2026-11-18)
local NPC_TITLES_KEPT = 5000
local function SavedTitles()
	local db = ns.db
	if not db then return nil end
	local locale = GetLocale and GetLocale() or "?"
	local build = GetBuildInfo and select(2, GetBuildInfo()) or "?"
	local store = db.npcTitles
	if type(store) ~= "table" or store.locale ~= locale or store.build ~= build or type(store.titles) ~= "table"
		or (tonumber(store.count) or 0) >= NPC_TITLES_KEPT then
		store = { locale = locale, build = build, count = 0, titles = {} }
		db.npcTitles = store
	end
	return store
end

-- An NPC's kind (its NPC ID) from its GUID, or nil (players, pets, secret).
local function NpcID(guid)
	if type(guid) ~= "string" then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	return (kind == "Creature" or kind == "Vehicle") and tonumber(id) or nil
end

-- A plate's NPC's title (<Innkeeper>), read once per unit it's given (again
-- in a while if the game wouldn't say). nil for none, or not known yet.
-- (Each unit's title kept too, false for none: units coming back into view,
-- turning the camera fast in a crowd, had their tooltip read again each time,
-- about 9 KB of memory a read, 2026-11-15. By NPC ID, saved (SavedTitles);
-- else, or a title not sure enough to save, by GUID for this session, let go
-- past TITLES_KEPT.)
local titleByGuid, titleCount, TITLES_KEPT = {}, 0, 400
local function PlateTitle(plate, unit)
	-- (Asked before the plate's new-unit event reaches us: its last unit's forgotten here.)
	local ok, guid = pcall(UnitGUID, unit)
	guid = ok and Known(guid) and guid or nil
	local npc = NpcID(guid)
	if guid and titleUnit[plate] ~= guid then
		local saved = npc and SavedTitles()
		local title = saved and saved.titles[npc]
		if title == nil then title = titleByGuid[guid] end
		titles[plate], titleTried[plate], serviceMatch[plate], servicePlate[plate] = title, nil, nil, nil
		auctioneers[plate] = nil
		titleUnit[plate] = guid
	end
	if titles[plate] == nil and GetTime() - (titleTried[plate] or -TITLE_RETRY) >= TITLE_RETRY then
		local title, sure = NPCTitle(unit)
		titles[plate] = title
		titleTried[plate] = title == nil and GetTime() or nil
		local saved = sure and npc and title ~= nil and SavedTitles()
		if saved then
			if saved.titles[npc] == nil then saved.count = (tonumber(saved.count) or 0) + 1 end
			saved.titles[npc] = title
		elseif guid and title ~= nil then
			if titleCount >= TITLES_KEPT then
				wipe(titleByGuid)
				titleCount = 0
			end
			titleByGuid[guid], titleCount = title, titleCount + 1
		end
	end
	return titles[plate] or nil
end

-- Whether a plate's NPC is an auctioneer, by its name: they have no title, the
-- word's in the name ("Auctioneer Tolon", run qf223), so Bankers and
-- auctioneers missed them (a player, 2026-12-11). Asked after PlateTitle, and
-- only for an NPC known to have no title; kept till the plate's unit changes.
-- Not the Bank kind's other words: "bank" is in surnames too (Coldbank). The
-- English word counts in every language: the game left a few untranslated.
-- (Translators: the word as auctioneers' names have it, comma separated.)
local auctionWords
local function AuctioneerWord(lower)
	if not auctionWords then
		auctionWords = { "auctioneer" }
		for word in L["auctioneer"]:gmatch("[^,]+") do
			auctionWords[#auctionWords + 1] = word:lower()
		end
	end
	for _, word in ipairs(auctionWords) do
		if lower:find(word, 1, true) then return true end
	end
	return false
end
local function PlateAuctioneer(plate, unit)
	if titles[plate] ~= false then return false end
	local is = auctioneers[plate]
	if is == nil then
		local ok, name = pcall(UnitName, unit)
		if not ok or not Known(name) or type(name) ~= "string" or name == _G.UNKNOWNOBJECT then
			return false -- (not known yet: asked again)
		end
		is = AuctioneerWord(name:lower())
		auctioneers[plate] = is
	end
	return is
end

-- The line under a plate's name: its player's guild or its NPC's title, and
-- whether it's a guild (with the Guild names row, then).
local function LineText(plate, unit)
	if IsPlayer(unit) then
		-- (A roleplayer's Full title and guild line from Total RP 3, as the
		-- Names grid's two ticks ask, in its colors: not the Guild names
		-- row's line, so false. Support/TotalRP3.lua; nil with no ticks.)
		local own = ns.TRP3LineText and ns.TRP3LineText(unit)
		if own then return own, false end
		return GuildText(unit), true
	end
	local title = PlateTitle(plate, unit)
	-- (Service NPCs' Icons ticked: its kind's icon in its place; a title of
	-- no kind with one, none: just the name.)
	local icons, front = Icons() -- (Audit 2026-11-25)
	if title and icons then
		local icon = ServiceIcon(title)
		if not icon then
			return nil, false
		end
		-- (One size for all, IconSize: not by the name's font, which
		-- differs plate to plate, or can't be read and left the icon small.)
		return icon, false, true, front
	end
	-- (Service NPCs' Brackets unticked: Baker, not <Baker>. With its When the
	-- name shows too ticked, kept while the name's text is up over it.)
	local nameShown = (textShares[plate] or 1) >= 0.5
	if title and not NameStyled("nameServiceBrackets") and not (NameStyled("nameServiceBracketsWithName") and nameShown) then -- (Audit 2026-11-25)
		title = title:sub(2, -2)
	end
	return title, false
end

-- The Names grid's Service NPCs row's kinds (its Kinds menu, settings
-- nameService<key>), each with the words that mark it in a title: a comma
-- list, matched anywhere in the title, Latin letters in any case. Other: any
-- title none of the others' words are in.
-- (Translators: the words as the game's NPC titles have them in your
-- language, comma separated: "Repair Vendor", "Innkeeper"...)
ns.SERVICE_KINDS = {
	{ key = "Vendor", label = L["Vendors"], words = L["vendor,merchant,goods,supplies,supplier,provisions," ..
		"provisioner,quartermaster,reagents,trader,armorer,weaponsmith,bowyer,gunsmith,butcher,baker,food,drink,wine"],
		-- (And what a shop sells, with no vendor word: <Cloth & Leather Armor>,
		-- <Axes & Maces>. "weapons", not "weapon": Weapon Masters train.)
		moreWords = L["armor,weapons,shield,bows,guns,axes,maces,swords,daggers,blades,staves,clothier,fletcher," ..
		"tradesman,tradeswoman,bags,robes"] },
	{ key = "Repair", label = L["Repair"], words = L["repair"] },
	-- (Weapon Masters teach weapon skills but have no "trainer" in their title.)
	{ key = "Trainer", label = L["Trainers"], words = L["trainer,weapon master"] },
	-- (Word stems: Fisherman and Fishing, Enchanter and Enchanting...)
	{ key = "Profession", label = L["Professions"], words = L["fish,cook,first aid,alchem,herbal,mining,miner," ..
		"skinn,blacksmith,leatherwork,tailor,enchant,engineer,jewelcraft,inscription,scribe,archaeolog"] },
	{ key = "Flight", label = L["Flight masters"], words = L["flight,gryphon master,wind rider master," ..
		"hippogryph master,bat handler,dragonhawk master"] },
	{ key = "Inn", label = L["Innkeepers"], words = L["innkeeper"] },
	{ key = "Bank", label = L["Bankers and auctioneers"], words = L["banker,auctioneer,bank,auction"] },
	{ key = "Stable", label = L["Stable masters"], words = L["stable"] },
	{ key = "Other", label = L["Other titles"] },
	-- Not by title (most quest givers have none): an NPC with a quest for you
	-- to pick up or hand in, by the game's quest cursor over them (QuestGlow's
	-- ns.UnitQuestGiver), or by Questie's "!" and "?" with Use Questie DB
	-- ticked (nameServiceQuestie). See PlateQuestGiver.
	{ key = "Quest", label = L["Quest givers"], noTitle = true },
}
-- (The English words kept, before the language is set: the game leaves some titles in English, and the menu's
-- language can be another than the game's. Bug B248, 2026-12-27.)
for _, kind in ipairs(ns.SERVICE_KINDS) do
	kind.english = kind.words and (kind.words .. "," .. (kind.moreWords or ""))
end
local kindsOfTitle = {} -- [title] = the kinds it fits (ns.TitleKinds)
-- (For /cine debug names: a plate's title and the kinds it fits.)
function ns.DescribePlateTitle(plate, unit)
	if not plate or not unit then
		return "title=?"
	end
	local cursor = ns.UnitQuestGiver and ns.UnitQuestGiver(unit)
	local questie = ns.QuestieGiverNames and ns.QuestieGiverNames()
	local okName, name = pcall(UnitName, unit)
	local inQuestie = questie and okName and Known(name) and questie[name] == true
	-- (As they apply, their tab's switch too. Audit 2026-11-25.)
	local quest = ("quest=%s cursor=%s questie=%s"):format(KindOn("nameServiceQuest") and "+" or "-", tostring(cursor),
		questie and tostring(inQuestie) .. (KindOn("nameServiceQuestie") and "(used)" or "(not used)") or "n/a")
	local title = PlateTitle(plate, unit)
	if not title then
		return ("title=%s auctioneer=%s %s"):format(tostring(titles[plate]), tostring(PlateAuctioneer(plate, unit)), quest)
	end
	local kinds, fits = {}, ns.TitleKinds(title)
	for _, kind in ipairs(ns.SERVICE_KINDS) do
		if fits[kind.key] then
			kinds[#kinds + 1] = kind.key .. (KindOn("nameService" .. kind.key) and "+" or "-")
		end
	end
	return ("title=%s kinds=%s icon=%s %s"):format(title, table.concat(kinds, ","),
		tostring(Icons() and ServiceIcon(title) or "-"), quest)
end

-- From the Kinds menu (and a new language): every plate's match worked out again.
function ns.ServiceKindsChanged()
	wipe(serviceMatch)
	wipe(servicePlate)
	wipe(titleIcons)
	wipe(auctioneers)
end

ns.OnLanguage(function()
	ns.TranslateFields(ns.SERVICE_KINDS, "label", "words", "moreWords")
	for _, kind in ipairs(ns.SERVICE_KINDS) do
		kind.list = nil -- (read again in the new language)
	end
	wipe(kindsOfTitle)
	auctionWords = nil
	ns.ServiceKindsChanged()
end)

-- A comma list's words, trimmed, in small letters (before: put in front of each).
local function WordList(words, before)
	local list = {}
	for word in words:gmatch("[^,]+") do
		word = word:match("^%s*(.-)%s*$")
		if word ~= "" then
			list[#list + 1] = (before or "") .. word:lower()
		end
	end
	return list
end

-- The kinds a title fits, each one's key true (none: Other). Kept per title, the same table each time: read it,
-- never write in it. (A title none of your language's words are in: the English ones, each at a word's start
-- only, so German's <Schweinezüchter> has no "wine" in it.)
function ns.TitleKinds(title)
	local fits = kindsOfTitle[title]
	if fits then return fits end
	fits = {}
	local lower = title:lower()
	for _, kind in ipairs(ns.SERVICE_KINDS) do
		if kind.words and not kind.list then
			kind.list = WordList(kind.words .. "," .. (kind.moreWords or ""))
		end
		for _, word in ipairs(kind.list or {}) do
			if lower:find(word, 1, true) then
				fits[kind.key] = true
				break
			end
		end
	end
	if next(fits) == nil then
		for _, kind in ipairs(ns.SERVICE_KINDS) do
			if kind.english and not kind.englishList then
				kind.englishList = WordList(kind.english, "%f[%w]")
			end
			for _, word in ipairs(kind.englishList or {}) do
				if lower:find(word) then
					fits[kind.key] = true
					break
				end
			end
		end
	end
	if next(fits) == nil then
		fits.Other = true
	end
	kindsOfTitle[title] = fits
	return fits
end

-- Trainers' Your class only (nameServiceClassOnly): whether a title names a
-- class other than yours (<Hunter Trainer> for a druid), by the game's class
-- names, longest first and taken out as found ("Demon Hunter" isn't a
-- hunter's). Pet and demon trainers go with hunters and warlocks.
local classWords
local function OtherClassTitle(title)
	if not classWords then
		classWords = {}
		for _, names in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
			for class, name in pairs(names) do
				if type(name) == "string" and name ~= "" then
					classWords[#classWords + 1] = { word = name:lower(), class = class }
				end
				-- (And in English, for titles the game left so: as its key.)
				local english = class == "DEMONHUNTER" and "demon hunter" or class == "DEATHKNIGHT" and "death knight" or class:lower()
				classWords[#classWords + 1] = { word = english, class = class }
			end
		end
		classWords[#classWords + 1] = { word = "pet trainer", class = "HUNTER" }
		classWords[#classWords + 1] = { word = "demon trainer", class = "WARLOCK" }
		for _, word in ipairs(WordList(L["pet trainer"])) do classWords[#classWords + 1] = { word = word, class = "HUNTER" } end
		for _, word in ipairs(WordList(L["demon trainer"])) do classWords[#classWords + 1] = { word = word, class = "WARLOCK" } end
		table.sort(classWords, function(a, b) return #a.word > #b.word end)
	end
	local _, mine = UnitClass("player")
	local lower, other = title:lower(), false
	for _, entry in ipairs(classWords) do
		local from, to = lower:find(entry.word, 1, true)
		if from then
			if entry.class == mine then
				return false
			end
			other = true
			lower = lower:sub(1, from - 1) .. lower:sub(to + 1)
		end
	end
	return other
end
ns.OnLanguage(function() classWords = nil end)

-- Service NPCs' Icons tick (nameServiceIcons): each kind's icon, shown in
-- place of the title. Picked in this order where a title fits more than one
-- (<Repair Vendor>: Repair), among the kinds ticked; Other has none (just the
-- name shows). Each a list, the first this client has: the game's cut-out
-- art (no square behind it; the user, 2026-12-27), else the minimap tracking
-- menu's icons, else the game's cursors. (Atlases by name, never a place in
-- their sheet: that differs by client and screen.)
local TRACKING, CURSOR = "Interface\\Minimap\\Tracking\\", "Interface\\Cursor\\"
local function Cut(name) return { atlas = "Crosshair_" .. name .. "_128" } end
local function Cut2(name) return { atlas = "Cursor Crosshair_" .. name .. "_128" } end -- (some are named so)
local function Painted(name) return { atlas = "Mobile-" .. name } end
local SERVICE_ICONS = {
	-- (A hammer: the anvil is Blacksmithing's.)
	{ "Repair", { Cut("Repair"), Cut2("Repair"), TRACKING .. "Repair", CURSOR .. "Repair" } },
	-- (Before Trainers: <Blacksmithing Trainer> gets the anvil, not the book.)
	{ "Profession", { Cut("Trainer"), Cut2("Trainer"), TRACKING .. "Profession", CURSOR .. "Trainer" } },
	{ "Trainer", { TRACKING .. "Class", CURSOR .. "Trainer" } },
	{ "Flight", { Cut("Taxi"), Cut2("Taxi"), TRACKING .. "FlightMaster", CURSOR .. "Taxi" } },
	{ "Inn", { Cut("Innkeeper"), Cut2("Innkeeper"), TRACKING .. "Innkeeper", CURSOR .. "Innkeeper" } },
	-- (Auctioneers, titled so: their own coins.)
	{ "Auction", { TRACKING .. "Auctioneer" } },
	{ "Bank", { Cut("LootAll"), Cut2("LootAll"), TRACKING .. "Banker", TRACKING .. "Auctioneer", CURSOR .. "Buy" } },
	{ "Stable", { Cut("StableMaster"), Cut2("StableMaster"), TRACKING .. "StableMaster", CURSOR .. "Interact" } },
	{ "Vendor", { Cut("Buy"), Cut2("Buy"), CURSOR .. "Buy" } },
}
-- Professions: each its own icon (the game's spell icons, edges cropped), by
-- the words of its title (as the Professions kind's words; translators: as
-- your language's titles have them). One none fits: the kind's icon.
local ICONS = "Interface\\Icons\\"
local PROFESSION_ICONS = {
	{ L["alchem"], { Painted("Alchemy"), ICONS .. "Trade_Alchemy" } },
	{ L["blacksmith"], { Cut("RepairNPC"), Cut2("RepairNPC"), Painted("Blacksmithing"), ICONS .. "Trade_BlackSmithing" } },
	{ L["enchant"], { Cut("GearEnchant"), Cut("Enchant"), Cut2("Enchant"), ICONS .. "Trade_Engraving" } },
	{ L["engineer"], { Painted("Engineering"), Painted("Enginnering"), ICONS .. "Trade_Engineering" } },
	{ L["herbal"], { Cut("GatherHerbs"), Cut2("GatherHerbs"), Painted("Herbalism"), ICONS .. "Trade_Herbalism", ICONS .. "Spell_Nature_NatureTouchGrow" } },
	{ L["inscription,scribe"], { Cut("WorkOrders"), Cut2("WorkOrders"), ICONS .. "INV_Inscription_Tradeskill01", ICONS .. "INV_Feather_05" } },
	{ L["jewelcraft"], { Painted("Jewelcrafting"), ICONS .. "INV_Misc_Gem_01" } },
	{ L["leatherwork"], { Painted("Leatherworking"), ICONS .. "Trade_LeatherWorking", ICONS .. "INV_Misc_ArmorKit_17" } },
	{ L["mining,miner"], { Cut("Mine"), Cut2("Mine"), Painted("Mining"), ICONS .. "Trade_Mining" } },
	{ L["skinn"], { Cut("Skin"), Cut2("Skin"), ICONS .. "INV_Misc_Pelt_Wolf_01" } },
	{ L["tailor"], { Painted("Tailoring"), ICONS .. "Trade_Tailoring" } },
	{ L["fish"], { Cut("Fishing"), Cut2("Fishing"), Painted("Fishing"), ICONS .. "Trade_Fishing" } },
	{ L["cook"], { Painted("Cooking"), ICONS .. "INV_Misc_Food_15" } },
	{ L["first aid"], { Painted("FirstAid"), ICONS .. "Spell_Holy_SealOfSacrifice" } },
	{ L["archaeolog"], { Painted("Archaeology"), Painted("Archeology"), ICONS .. "Trade_Archaeology" } },
}
-- (Its words read in English as the file loads: kept for titles the game left so, and put in your language once
-- it's set. Never were till 2026-12-27: every profession had the kind's icon in other languages, bug B250.)
for _, entry in ipairs(PROFESSION_ICONS) do entry.english = WordList(entry[1], "%f[%w]") end
ns.OnLanguage(function()
	ns.TranslateFields(PROFESSION_ICONS, 1)
	for _, entry in ipairs(PROFESSION_ICONS) do entry.list = nil end
	wipe(titleIcons)
end)
local CROP = ":0:0:64:64:5:59:5:59" -- (a spell icon's border trimmed)

-- The first of a list this client has (a file, or a table with its atlas), or nil. Asked once a list.
local artFound = {} -- [list] = it, or false
local function FirstArt(list)
	if artFound[list] == nil then
		artFound[list] = false
		for _, art in ipairs(list) do
			local ok, has = true, true
			if type(art) == "table" then
				ok, has = pcall(C_Texture and C_Texture.GetAtlasInfo or function() end, art.atlas)
				has = ok and type(has) == "table" and has
				if has then
					-- (Its longer side as big as asked, never stretched.)
					local wide, high = tonumber(has.width) or 1, tonumber(has.height) or 1
					local long = math.max(wide, high, 1)
					art.wide, art.high = wide > 0 and wide / long or 1, high > 0 and high / long or 1
					-- (Its own 48 px drawing, for names: the sheets have no smaller copies in them, so 128 px drawn
					-- at 26 skips pixels, its edge a row of dots. Forever, run q4ae1.)
					local small, times = art.atlas:gsub("_128$", "_48")
					local okSmall, hasSmall = pcall(C_Texture.GetAtlasInfo, small)
					art.small = times > 0 and okSmall and type(hasSmall) == "table" and small or nil
				end
			elseif GetFileIDFromPath then
				ok, has = pcall(GetFileIDFromPath, art)
			end
			if ok and has then
				artFound[list] = art
				break
			end
		end
	end
	return artFound[list] or nil
end
-- It as text for a font string, size high (crop: a spell icon's file, its border trimmed).
local function ArtText(art, size, crop)
	if type(art) == "table" then
		return ("|A:%s:%d:%d|a"):format(size <= 48 and art.small or art.atlas, math.floor(size * art.high + 0.5), math.floor(size * art.wide + 0.5))
	end
	return ("|T%s:%d:%d%s|t"):format(art, size, size, crop or "")
end

local function ProfessionIcon(lower)
	-- (Your language's words, then the English ones. Once a title: ServiceIcon keeps it.)
	for pass = 1, 2 do
		for _, entry in ipairs(PROFESSION_ICONS) do
			entry.list = entry.list or WordList(entry[1])
			for _, word in ipairs(pass == 1 and entry.list or entry.english) do
				if lower:find(word, 1, pass == 1) then
					local art = FirstArt(entry[2])
					return art and ArtText(art, IconSize(), CROP)
				end
			end
		end
	end
end

-- The icon for a title, as text for a font string ("|A...|a" or "|T...|t"), or nil.
-- (In front of the name, the name theme's: every kind's, ticked or not, and another class's trainer's: it's
-- how that theme writes a title, not which NPCs the Show tab keeps.)
local titleIconsSize -- (the size titleIcons' text was made at: the Icon size slider moved, made again)
local titleIconsFront -- (and whether they were every kind's)
function ServiceIcon(title)
	KindsFresh() -- (Audit 2026-11-25)
	local size = IconSize()
	local _, front = Icons()
	front = front or false
	if titleIconsSize ~= size or titleIconsFront ~= front then
		wipe(titleIcons)
		titleIconsSize, titleIconsFront = size, front
	end
	local icon = titleIcons[title]
	if icon == nil then
		icon = false
		local fits = ns.TitleKinds(title)
		local otherClass = not front and ns.db.nameServiceClassOnly and OtherClassTitle(title)
		for _, entry in ipairs(SERVICE_ICONS) do
			local key = entry[1]
			if key == "Auction" and AuctioneerWord(title:lower()) then key = "Bank" end -- (that kind's tick)
			if fits[key] and (front or KindOn("nameService" .. key)) and not (key == "Trainer" and otherClass) then -- (Audit 2026-11-25)
				icon = key == "Profession" and ProfessionIcon(title:lower()) or false
				if not icon then
					local art = FirstArt(entry[2])
					icon = art and ArtText(art, IconSize()) or false
				end
				if icon then break end
			end
		end
		titleIcons[title] = icon
	end
	return icon or nil
end

-- A kind's icon as names have it now (Name Style's page: its samples), size units high: text, and whether it's
-- in front of the name. nil: none (Text picked, a kind with none, or unticked where only ticked ones have theirs).
-- (any: whatever's picked, for tests: whether the kind has one.)
function ns.ServiceKindIcon(kind, size, any)
	local on, front = Icons()
	if any then on, front = true, true end
	if not on or not (front or KindOn("nameService" .. kind)) then return nil end
	for _, entry in ipairs(SERVICE_ICONS) do
		local art = entry[1] == kind and FirstArt(entry[2])
		if art then return ArtText(art, size), front end
	end
end
ns.ServiceIconPx = IconSize
ns.ServiceTitleIcon = ServiceIcon -- (tests)

-- The Quest givers kind: whether a plate's NPC has a quest for you, to pick up
-- or hand in. Asked again every QUEST_EVERY seconds (taking or handing in a
-- quest changes it), or as the plate gets a new unit.
-- (forPlates: the Nameplates row's own Use Questie DB, plateServiceQuestie,
-- read as saved, and its own answers kept: the Names row's tick may differ.)
local QUEST_EVERY = 1
local questKept = { names = { at = {}, is = {}, unit = {} }, plates = { at = {}, is = {}, unit = {} } }
local function PlateQuestGiver(plate, unit, forPlates)
	local kept = forPlates and questKept.plates or questKept.names
	local questAt, questIs, questUnit = kept.at, kept.is, kept.unit
	local ok, guid = pcall(UnitGUID, unit)
	guid = ok and Known(guid) and guid or nil
	local now = GetTime()
	if questUnit[plate] == guid and now - (questAt[plate] or -QUEST_EVERY) < QUEST_EVERY then
		return questIs[plate]
	end
	questUnit[plate], questAt[plate] = guid, now
	local giver = false
	local useQuestie
	if forPlates then
		useQuestie = ns.db.plateServiceQuestie == true
	else
		useQuestie = KindOn("nameServiceQuestie") == true -- (Audit 2026-11-25)
	end
	local questie = useQuestie and ns.QuestieGiverNames -- and ns.AddonUp("Questie")
		and ns.QuestieGiverNames()
	if questie then
		-- (Questie's own settings decide: its level filter, for one.)
		local okName, name = pcall(UnitName, unit)
		giver = okName and Known(name) and type(name) == "string" and questie[name] == true or false
	elseif ns.UnitQuestGiver then
		giver = ns.UnitQuestGiver(unit) ~= nil
	end
	questIs[plate] = giver
	return giver
end

-- Whether a plate's NPC is of a kind the Service NPCs row keeps (for
-- Effects: friendly and neutral NPCs): a title of a ticked kind (known titles
-- only), or a quest for you with Quest givers ticked. Its second value: true
-- when only the quest counts, so its name shows rather than its title (most
-- quest givers have none).
function ns.PlateServiceMatch(plate, unit)
	if not plate or not unit then
		return false
	end
	KindsFresh() -- (Audit 2026-11-25)
	-- (Its title first: a plate given a new unit forgets its last one's match
	-- there. Read before it, a guard on a plate an innkeeper had was kept as
	-- the innkeeper, his name flashing up till the new-unit event, 2026-11-18.)
	local title = PlateTitle(plate, unit)
	local match = serviceMatch[plate]
	if match == nil then
		if title then
			match = false
			local otherClass = ns.db.nameServiceClassOnly and OtherClassTitle(title)
			for key in pairs(ns.TitleKinds(title)) do
				if KindOn("nameService" .. key) and not (key == "Trainer" and otherClass) then -- (Audit 2026-11-25)
					match = true
					break
				end
			end
			serviceMatch[plate] = match
		end
		-- (No title, or not known yet: asked again in a while.)
	end
	if match then
		-- (Icons ticked: a title without one, Other's, shows the name instead.)
		if Icons() then -- (Audit 2026-11-25)
			return true, not (title and ServiceIcon(title))
		end
		return true, false
	end
	-- (An auctioneer: no title to show, so its name.)
	if not title and PlateAuctioneer(plate, unit) and KindOn("nameServiceBank") then
		return true, true
	end
	if KindOn("nameServiceQuest") and PlateQuestGiver(plate, unit) then
		return true, true
	end
	return false
end

-- Whether a plate's NPC is one the Nameplates page's Service NPCs row keeps
-- up (Effects' InUnitRow, friendly and neutral NPCs): as PlateServiceMatch,
-- by the row's own Kinds ticks (plateService<kind>, Your class only, Use
-- Questie DB, under it on Nameplates > Friendly: the user chose own ticks,
-- 2026-12-11), read as saved. Kept per plate till its unit or the ticks
-- change: a few table reads a plate after the first.
function ns.PlateServiceUnit(plate, unit)
	if not (plate and unit and ns.db) then
		return false
	end
	local title = PlateTitle(plate, unit)
	local match = servicePlate[plate]
	if match == nil and title then
		match = false
		local otherClass = ns.db.plateServiceClassOnly and OtherClassTitle(title)
		for key in pairs(ns.TitleKinds(title)) do
			if ns.db["plateService" .. key] and not (key == "Trainer" and otherClass) then
				match = true
				break
			end
		end
		servicePlate[plate] = match
	end
	if match then
		return true
	end
	if not title and ns.db.plateServiceBank and PlateAuctioneer(plate, unit) then
		return true
	end
	return ns.db.plateServiceQuest and PlateQuestGiver(plate, unit, true) or false
end

-- Which kind of service NPC a plate's unit is, for its Name Style row
-- (2026-11-16): the first of SERVICE_KINDS its title fits and is ticked, or
-- Quest for a quest giver kept by that; nil if none.
function ns.PlateServiceKind(plate, unit)
	if not (plate and unit) then return nil end
	local title = PlateTitle(plate, unit)
	if title then
		local fits = ns.TitleKinds(title)
		local otherClass = ns.db.nameServiceClassOnly and OtherClassTitle(title)
		for _, kind in ipairs(ns.SERVICE_KINDS) do
			if fits[kind.key] and KindOn("nameService" .. kind.key) and not (kind.key == "Trainer" and otherClass) then -- (Audit 2026-11-25)
				return kind.key
			end
		end
	end
	if not title and PlateAuctioneer(plate, unit) and KindOn("nameServiceBank") then return "Bank" end
	if KindOn("nameServiceQuest") and PlateQuestGiver(plate, unit) then return "Quest" end
	return nil
end

-- (The name's glow and band drawn again once its line comes, goes or changes
-- size: round both lines, NameRowLook's GlowAround / BackAround.)
local function Redress(plate, line, key)
	if line.cineDressKey == key then return end
	line.cineDressKey = key
	if ns.RedressPlateName then ns.RedressPlateName(plate.UnitFrame) end
end

local function Hide(plate)
	local line = lines[plate]
	if line then
		-- (Parked, as our name's: shown at alpha 0, so its coming back is an alpha
		-- change with no first frame after a Show, drawn at the wrong scale.
		-- line.drawn is whether it shows. ns.plateNameParkOff: the old way.)
		line.drawn = false
		if ns.plateNameParkOff then line:Hide() else line:SetAlpha(ns.plateNameParkAlpha or 0) end
		if ns.LiftPlateName then ns.LiftPlateName(plate.UnitFrame, 0) end -- (the name on the plate's edge again)
		Redress(plate, line, nil)
	end
end

local FRONT_GAP = 5 -- (between a service NPC's icon and its name, the name theme's icons in front)
-- The second line under a plate's name while it shows, { width, height }
-- as drawn (scaled), for the name's glow and band (PlateParts' DressName);
-- nil while none. Its width where the game hides it (secret): 90.
function ns.PlateLine2Box(unitFrame)
	local plate = unitFrame and unitFrame.GetParent and unitFrame:GetParent()
	local line = plate and lines[plate]
	if not (line and line.drawn) then return nil end
	local ok, width = pcall(line.GetStringWidth, line)
	if not (ok and type(width) == "number" and Known(width) and width > 0) then width = 90 end
	local _, height = line:GetFont()
	height = tonumber(height) or 10
	local scale = ns.PlateTextScale(line)
	-- (An icon: as tall as it's drawn, not as its letters would be. side: in front of the name, FRONT_GAP from
	-- it, where the glow and band go round the two side by side.)
	if line.iconFront ~= nil then height = line.iconPx or height end
	-- (Its name hidden, a title shown alone: the glow and band round the line
	-- alone, What shows. As the line's own nameShown.)
	-- (inPlace: names on the plate's edge, an icon of the front kind alone, standing where its hidden name does.)
	return { side = line.iconFront and FRONT_GAP * scale or nil, inPlace = ns.PLATE_NAME_ON_EDGE and line.iconFront == false, width = width * scale, height = height * scale, nameHidden = (textShares[plate] or 1) < 0.5 }
end

-- The plate's second line (title or guild) while it shows, for the dev
-- copy's /cine debug npcnames (NpcNamesTest.lua).
function ns.PlateLine2Text(plate)
	local line = plate and lines[plate]
	return line and line.drawn and line or nil
end

-- (Refresh runs every frame of a plate's fade (PlateParts' ApplyPlate): none
-- of its pieces made anew each time. The row its S reads, its look table, and
-- its colors set by a function of the file's, not a closure per call. Audit
-- 2026-11-22.)
local guildLine = { look = {} }
function guildLine.S(setting)
	-- (Name Style off, Enable Style off or Style left out: the game's look,
	-- guildLine.styled set once per Refresh. Audit 2026-11-25: read as saved.)
	if not guildLine.styled then return ns.NAME_LOOK_GAME and ns.NAME_LOOK_GAME[setting] end
	return ns.NameLookValue and (ns.NameLookValue(guildLine.row, setting))
end
function guildLine.Dress(line, name, look, lineColor, row, isIcon)
	if look and look.own then
		if look.shadow then
			line:SetShadowOffset(1, -1)
			line:SetShadowColor(0, 0, 0, look.shadowAlpha)
		else
			line:SetShadowOffset(0, 0)
		end
	else
		line:SetShadowOffset(name:GetShadowOffset())
		line:SetShadowColor(name:GetShadowColor())
	end
	-- (With the name's health fill on, its own text is the grey part: the
	-- colored copy's color instead.)
	local source = ns.PlateNameLit and ns.PlateNameLit(name) or name
	local r, g, b = source:GetTextColor()
	-- (A color of the row's own: grey, gold or its own. An icon in its own colors.)
	if lineColor == "grey" then
		r, g, b = 0.72, 0.72, 0.72
	elseif lineColor == "gold" then
		r, g, b = 1, 0.82, 0
	elseif lineColor == "custom" then
		r, g, b = ns.NameLookColor(row, "Line2Color")
	end
	if isIcon then r, g, b = 1, 1, 1 end
	line:SetTextColor(r, g, b)
	if line.SetVertexColor then line:SetVertexColor(r, g, b) end
	-- (And whether it ignores its plate's scale, as our name does on a grown
	-- target plate: PlateParts' ns.plateNameCounter.)
	-- (Not set in a fight, as the name's isn't: the line keeps its scale till
	-- the two match again.)
	local matched = true
	if name.IsIgnoringParentScale and line.SetIgnoreParentScale then
		local okIgnore, ignore = pcall(name.IsIgnoringParentScale, name)
		if okIgnore and type(ignore) == "boolean" and line:IsIgnoringParentScale() ~= ignore then
			if InCombatLockdown() then matched = false else line:SetIgnoreParentScale(ignore) end
		end
	end
	if matched and name.GetScale then line:SetScale(name:GetScale()) end
	-- (And drawn at the same size on screen: the same scale and the same ignore
	-- still left a title 1.56x its name, Forever, 2026-12-16 q3ec9: name
	-- effective 0.64, title 1, on a plate drawn at 0.64 of the UI's. The name's
	-- own scale chain (PlateParts' ns.plateNameCounter) is what brings it to
	-- the UI's, and it doesn't run again for the title once the name is right.
	-- So the title's scale is made up to the name's effective one, read now.
	-- Per Refresh (a name sized or a plate laid out): two reads.)
	if matched and line.GetEffectiveScale and name.GetEffectiveScale then
		local okName, nameScale = pcall(name.GetEffectiveScale, name)
		local okLine, lineScale = pcall(line.GetEffectiveScale, line)
		if okName and okLine and Known(nameScale) and Known(lineScale) and nameScale > 0 and lineScale > 0
			and math.abs(lineScale / nameScale - 1) > 0.01 then
			line:SetScale(line:GetScale() * nameScale / lineScale)
		end
	end
end
ns.DressPlateLine = guildLine.Dress -- (a player's icons in front of the name: NameIcons.lua)
local function Refresh(plate)
	local share = shares[plate] or 0
	local unitFrame = plate.UnitFrame
	-- (Under our own text for the name where it's drawn: PlateParts.)
	local name = Usable(unitFrame) and (ns.PlateNameText and ns.PlateNameText(plate) or unitFrame.name)
	local unit = plate.namePlateUnitToken or (Usable(unitFrame) and unitFrame.unit)
	if share <= 0 or not unit or not Usable(name) or not name.GetFont then
		Hide(plate)
		return
	end
	-- (Made parked, shown at alpha 0, before it has anything to say: a title coming
	-- later is an alpha change, with no first frame after a Show.)
	local line = lines[plate]
	if not line then
		line = unitFrame:CreateFontString(nil, "OVERLAY")
		lines[plate] = line
		line.drawn = false
		if not ns.plateNameParkOff then
			line:SetAlpha(ns.plateNameParkAlpha or 0)
			line:Show()
		end
	end
	local text, guild, isIcon, front = LineText(plate, unit)
	if guild then
		share = share * (ns.plateGuildLevel or 0)
	end
	if not text or share <= 0 then
		Hide(plate)
		return
	end
	if line:GetParent() ~= unitFrame then
		-- (Moved onto the plate's unit frame of now. On WoW Forever the game
		-- hands a plate whichever unit frame its pool has, each time a unit
		-- comes: left on the one it was made on, the line showed and faded
		-- with that frame, under another plate or hidden in the pool, so the
		-- title or guild went missing. Tools/offline/platepool.lua.)
		line:SetParent(unitFrame)
	end
	-- (Its parent can change with the plate's unit frame: anchored anew each time.)
	-- Always under the name, even while the name's text is faded out (Titles
	-- only): it stays put as the name comes up (your target), rather than
	-- moving up into the name's place and back down a line.
	-- (stack: WoW Forever and retail, our own name. The line stands on the plate's
	-- bottom edge and the name on it, as the game's names do: placed below, once
	-- its size is known. PlateParts' ns.PlacePlateName.)
	local stack = ns.PLATE_NAME_ON_EDGE and name ~= unitFrame.name
	-- (An icon in front of the name hangs off the name's left, the name where it always is. Alone, its name
	-- faded out, it's where a title would be: as the name comes up it goes out there and comes in at the
	-- name's side, never sliding between. Held to the name's edge: its width is never asked.)
	line:ClearAllPoints()
	line.iconFront = nil
	if front then
		local nameShown = textShares[plate] or 1
		line.iconFront, line.iconPx = nameShown >= 0.5, IconSize()
		share = share * math.abs(nameShown * 2 - 1)
	end
	if line.iconFront then
		line:SetPoint("RIGHT", name, "LEFT", -FRONT_GAP, 0)
	elseif not stack then
		line:SetPoint("TOP", name, "BOTTOM", 0, -1)
	end
	-- (Its font object, not its file: a file has one alphabet, and a guild in
	-- another, Cyrillic say, would show as boxes. The name's is a family.)
	local object = name.GetFontObject and name:GetFontObject()
	-- (Its size next to the name's and its color: the name's Name Style row,
	-- Second line tab. NameRowLook.lua.)
	local row = ns.NameRowOf and ns.NameRowOf(unitFrame, unit)
	-- (Each value alone: NameLookValue's second, where it's from, would go into
	-- tonumber() as a number base.)
	guildLine.row = row
	guildLine.styled = ns.NameStyleOn() -- (Audit 2026-11-25; its own switch, not Style's, 2026-12-06)
	local S = guildLine.S
	local lineSize = tonumber(S("Line2Size")) or 1
	local lineColor = S("Line2Color") or "name"
	-- (Its letters: the name's while it matches the name, else its own font,
	-- outline and shadow. NameRowLook's NameLine2Look, 2026-11-17.)
	local look = ns.NameLine2Look and ns.NameLine2Look(S, guildLine.look)
	local file, size, flags = name:GetFont()
	if look and look.own and file and size and ns.SetPlateNameFont then
		local base = object or _G.SystemFont_NamePlate or _G.GameFontNormal
		local baseFile = base.GetFont and base:GetFont() or file
		local font = look.font
		if font == "usual" then
			baseFile = ns.NamesUsualFont() or baseFile -- (Enable Style off too; not Style left out)
		elseif font ~= "game" and ns.StyleFontFile then
			baseFile = ns.StyleFontFile(font) or baseFile
		end
		ns.SetPlateNameFont(line, base, baseFile, size, lineSize,
			ns.OutlinedFlags(flags, look.rim and 0 or look.outline))
	elseif lineSize ~= 1 and file and size and ns.SetPlateNameFont then
		ns.SetPlateNameFont(line, object or _G.SystemFont_NamePlate or _G.GameFontNormal, file, size, lineSize, flags)
	elseif object then
		line:SetFontObject(object)
	elseif file then
		pcall(line.SetFont, line, file, size, flags)
	end
	if ns.SetTextRim then
		if look and look.rim then
			ns.SetTextRim(line, look.outline, ns.NameLookColor(row, look.colorSetting))
		elseif line.cineRim then
			ns.SetTextRim(line, nil)
		end
	end
	pcall(guildLine.Dress, line, name, look, lineColor, row, isIcon)
	line:SetText(text)
	if stack then
		-- (Its height in the name's units: the two can be drawn at other scales, in a
		-- fight. An icon: as tall as it's drawn. A guild fading in lifts the name
		-- as it comes, not in one hop. An icon in front, or where the name would
		-- be, lifts nothing. Per Refresh: three reads, the name moved only on a change.)
		local ratio = 1
		if line.GetScale and name.GetScale then
			local lineScale, nameScale = line:GetScale(), name:GetScale()
			if Known(lineScale) and Known(nameScale) and lineScale > 0 and nameScale > 0 then ratio = lineScale / nameScale end
		end
		local _, high = line:GetFont()
		high = tonumber(high) or 10
		if isIcon then high = math.max(high, IconSize()) end
		local lift = front and 0 or (high * ratio + 1) * (guild and math.min(1, ns.plateGuildLevel or 0) or 1)
		ns.LiftPlateName(unitFrame, math.floor(lift * 10 + 0.5) / 10)
		if not line.iconFront then line:SetPoint("BOTTOM", unitFrame, "BOTTOM", 0, (name.y or 0) / ratio) end
	end
	-- (No hold: parked, drawn by an alpha change, q17cc; the holds were deleted 2026-12-16.)
	line:SetAlpha(share * (look and look.alpha or 1))
	line.drawn = true
	if not line:IsShown() then line:Show() end
	-- (Keyed by what changes its box: its words, size and row.)
	-- (And whether its name shows: your target's comes in over its title.)
	Redress(plate, line, tostring(row) .. "|" .. lineSize .. "|" .. (Known(text) and text or "?") .. "|"
		.. tostring((textShares[plate] or 1) < 0.5) .. (front and "|front" or ""))
end

-- From PlateParts, each time it lays out a plate: how far its name shows
-- while the plate shows its name alone (0: not name-only). (Its name's own
-- text faded for Service NPCs' Titles only is PlateParts' doing: the line
-- stays under it either way.)
function ns.SetPlateGuild(plate, share, text)
	shares[plate] = share > 0 and share or nil
	textShares[plate] = shares[plate] and text or nil
	if shares[plate] or lines[plate] then
		Refresh(plate)
	end
	ns.SetPlateNameIcons(plate, share)
end

-- From PlateParts, as a plate's name is sized again with no layout of its
-- plate (28 yards crossed, the zoom, its row changed): its line too.
function ns.RefreshPlateGuild(plate)
	if shares[plate] then Refresh(plate) end
	ns.RefreshPlateNameIcons(plate)
end

-- From Effects, as the Guild names row fades guilds up or down.
function ns.RefreshPlateGuilds()
	for plate in pairs(shares) do
		Refresh(plate)
	end
end

-- A plate let go of hides its line; a guild read late (or changed) shows.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("NAME_PLATE_UNIT_ADDED")
watcher:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
watcher:RegisterEvent("UNIT_NAME_UPDATE")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", function(_, event, unit)
	-- (After a fight: titles the game wouldn't give in it, asked for again.)
	if event == "PLAYER_REGEN_ENABLED" then
		wipe(titleTried)
		for plate in pairs(shares) do
			Refresh(plate)
		end
		return
	end
	if not (type(unit) == "string" and Known(unit) and unit:find("^nameplate") and C_NamePlate and C_NamePlate.GetNamePlateForUnit) then
		if not Known(unit) then ns.NoteSecretSkip("Plate guild events") end
		return
	end
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	if not plate then
		return
	end
	-- (A plate given a new unit, or let go of: its title read afresh.)
	if event ~= "UNIT_NAME_UPDATE" then
		titles[plate], titleTried[plate], serviceMatch[plate], titleUnit[plate] = nil, nil, nil, nil
		servicePlate[plate], auctioneers[plate] = nil, nil
		ns.ForgetNameIcons(plate, event == "NAME_PLATE_UNIT_REMOVED")
	end
	if event == "NAME_PLATE_UNIT_REMOVED" then
		shares[plate] = nil
		Hide(plate)
	elseif shares[plate] then
		Refresh(plate)
		ns.RefreshPlateNameIcons(plate)
	end
end)
