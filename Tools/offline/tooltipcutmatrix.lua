-- The lines the Tooltips page takes out, by tooltip and part (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-04-tooltip-cut-garbage.md):
--   python -I Tools/offline/run.py Tools/offline/tooltipcutmatrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tooltipcutmatrix.lua forever --base <ref>
-- Each tooltip shape (below) with every part shown, then each part taken out
-- alone (its First column unticked). Each cell: the line numbers cut ("-":
-- none). The garbage fix changed none of them.
-- Its setup (a WoW Forever load with a tooltip's lines, units, a quest log of
-- 25 quests, a new table for each entry as the game's, and tooltip shapes from
-- the world) is Tools/offline/tooltipcutgarbage.lua's too: with
-- TOOLTIP_CUT_SETUP set, this file returns it and runs nothing. (Kept in this
-- file: Tools/audit.py copies only the test itself to the old code's side.)
-- Only what the old code has too: ns.TooltipLinesToCut, saved settings.

-- luacheck: push ignore 111 112 113 121 122 212
local function Setup(client)
	local units = {}
	local ns, wow = dofile("Tools/offline/load.lua")(client or "forever", nil, function()
		LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Warrior", DRUID = "Druid", WARLOCK = "Warlock" }
		LOCALIZED_CLASS_NAMES_FEMALE = { WARRIOR = "Warrior", DRUID = "Druid", WARLOCK = "Warlock" }
		FACTION_ALLIANCE, FACTION_HORDE, PVP = "Alliance", "Horde", "PvP"
		GREEN_FONT_COLOR = { r = 0.1, g = 1, b = 0.1 }
		ITEM_READABLE = "<Right Click to Read>"
		UnitFactionGroup = function() return "Alliance", "Alliance" end
	end)
	UnitIsPlayer = function(unit) return units[unit] and units[unit].player or false end
	UnitGUID = function(unit)
		local u = units[unit]
		return u and (u.guid or (u.player and "Player-1-" or "Creature-0-") .. unit)
	end
	UnitCanAttack = function(_, unit) return units[unit] and units[unit].enemy or false end
	UnitCreatureType = function(unit) return units[unit] and units[unit].kind end
	UnitClass = function(unit) return units[unit] and units[unit].class end
	GetGuildInfo = function(unit) return units[unit] and units[unit].guild end
	-- (Set outright: the mock answers "stub" for any field it doesn't know.)
	rawset(Enum, "TooltipDataType", { Item = 0, Spell = 1, Unit = 2 })
	rawset(Enum, "TooltipDataLineType", { QuestObjective = 8, QuestTitle = 17, QuestPlayer = 18, UnitThreat = 7 })
	local LT = Enum.TooltipDataLineType
	C_Reputation = C_Reputation or {}
	C_Reputation.GetFactionDataByID = function(id)
		return ({ [72] = { name = "Stormwind" }, [21] = { name = "Booty Bay" } })[id]
	end
	units.mob = { enemy = true, kind = "Humanoid" }
	units.ally = { player = true, class = "Druid", guild = "Knights" }
	units.horde = { player = true, enemy = true, class = "Warrior" }
	units.party1 = { player = true, class = "Warlock", guild = "Requiem" }
	units.npc = { kind = "Humanoid" }

	-- The quest log: 5 headers and 25 quests.
	local titles = {}
	for i = 1, 25 do titles[i] = "Quest number " .. i end
	rawset(C_QuestLog, "GetNumQuestLogEntries", function() return #titles + 5 end)
	rawset(C_QuestLog, "GetInfo", function(i)
		return { title = i <= 5 and ("Header " .. i) or titles[i - 5], questLogIndex = i, questID = 1000 + i,
			campaignID = 0, level = 10, difficultyLevel = 10, suggestedGroup = 0, frequency = 0, isHeader = i <= 5,
			useMinimapHeader = false, sortAsGroup = false, isCollapsed = false, startEvent = false, isTask = false,
			isBounty = false, isStory = false, isScaling = false, isOnMap = true, hasLocalPOI = false,
			isHidden = false, isAutoComplete = false, overridesSortOrder = false, readyForTranslation = true }
	end)
	-- (The same log by quest ID, as the game: nil on a header. Checks.lua's
	-- ns.LogQuestTitle reads it so, /perf 2026-12-05.)
	rawset(C_QuestLog, "GetQuestIDForLogIndex", function(i)
		if i <= 5 or i > #titles + 5 then return nil end
		return 1000 + i
	end)
	rawset(C_QuestLog, "GetTitleForQuestID", function(id)
		local i = id - 1000
		return i > 5 and titles[i - 5] or nil
	end)

	local MAX = 8
	local lines, rights = {}, {}
	for i = 1, MAX do
		lines[i] = UIParent:CreateFontString("GameTooltipTextLeft" .. i)
		_G["GameTooltipTextLeft" .. i] = lines[i]
		rights[i] = UIParent:CreateFontString("GameTooltipTextRight" .. i)
		_G["GameTooltipTextRight" .. i] = rights[i]
		-- (The mock's text color is always white: kept here, for the hint's green.)
		for _, fs in ipairs({ lines[i], rights[i] }) do
			local color = { 1, 1, 1 }
			fs.SetTextColor = function(_, r, g, b) color[1], color[2], color[3] = r, g, b end
			fs.GetTextColor = function() return color[1], color[2], color[3], 1 end
		end
	end
	local T = { ns = ns, wow = wow, titles = titles, units = units, dataAsks = 0 }
	local tooltip = CreateFrame("GameTooltip", "CineTestTooltip", UIParent)
	T.tooltip = tooltip
	local shown
	tooltip.GetTooltipData = function()
		T.dataAsks = T.dataAsks + 1
		local data = { type = shown.object == "item" and Enum.TooltipDataType.Item or Enum.TooltipDataType.Unit,
			lines = {} }
		for i, text in ipairs(shown.texts) do
			data.lines[i] = { leftText = text, type = shown.typed and shown.typed[i] or 0,
				leftColor = { r = 1, g = 1, b = 1 } }
		end
		return data
	end

	function T.Fill(shape)
		shown = shape
		for i = 1, MAX do
			local text = shape.texts[i]
			lines[i]:SetText(text ~= "" and text or nil)
			lines[i]:SetTextColor(1, 1, 1)
			if text == nil or shape.hidden == i then lines[i]:Hide() else lines[i]:Show() end
			rights[i]:SetText(nil)
			rights[i]:Hide()
		end
		if shape.green then lines[shape.green]:SetTextColor(0.1, 1, 0.1) end
		return #shape.texts
	end
	-- The lines cut ("3,4"; "" for none).
	function T.CutOf(shape)
		local count = T.Fill(shape)
		local cut = ns.TooltipLinesToCut(tooltip, count, shape.unit, shape.object)
		local out = {}
		for i = 2, count do
			if cut[i] then out[#out + 1] = i end
		end
		return table.concat(out, ",")
	end

	T.SHAPES = {
		{ id = "mobquest", name = "mob on a quest", unit = "mob", texts = { "Defias Bandit", "Level 12 Humanoid",
			"Quest number 9", " - Red Bandana: 3/10", "Stormwind" }, typed = { [3] = LT.QuestTitle,
			[4] = LT.QuestObjective } },
		{ id = "guildplayer", name = "player in a guild", unit = "ally", texts = { "Guinevere", "<Knights>",
			"Level 60 Night Elf Druid", "Alliance", "PvP" } },
		{ id = "hordeplayer", name = "other faction's player", unit = "horde", texts = { "Grommash",
			"Level 60 Orc Warrior", "Horde", "PvP" } },
		{ id = "partyshort", name = "party member's short tooltip", unit = "party1", texts = { "Sniper Lock",
			"Requiem", "Warlock", "Hillsbrad Foothills" } },
		{ id = "npctitle", name = "NPC's title", unit = "npc", texts = { "Ranger Bob", "Ranger-General of Silvermoon",
			"Level 30", "Booty Bay" } },
		{ id = "threat", name = "threat and corpse", unit = "mob", texts = { "Gnoll", "Level 10", "100% Threat",
			"Corpse" }, typed = { [3] = LT.UnitThreat } },
		{ id = "questie", name = "Questie's title", unit = "mob", texts = { "Murloc", "Level 5",
			"[5] Quest number 12 (1234)", " - Fins: 1/5" } },
		{ id = "typedquest", name = "quest not in the log (typed)", unit = "mob", texts = { "Kobold",
			"Unlogged Quest", " - Candles: 0/8", "Level 6" }, typed = { [2] = LT.QuestTitle,
			[3] = LT.QuestObjective } },
		{ id = "blanks", name = "blank lines at the bottom", unit = "mob", texts = { "Bob", "Level 5", "", "" } },
		{ id = "hiddenline", name = "a hidden emptied line", unit = "mob", texts = { "Bob", "Level 5", "",
			"Quest number 3" }, hidden = 3 },
		{ id = "itemhint", name = "item's hint", object = "item", texts = { "Old Letter", "<Right Click to Read>",
			"Sell Price" }, green = 2 },
		{ id = "worldquest", name = "world object's quest", object = true, texts = { "Rune", "Quest number 9",
			" - Rune: 0/1" } },
		{ id = "nounit", name = "no unit", texts = { "Something", "Level 9", "Booty Bay", "PvP" } },
	}
	T.BY_ID = {}
	for _, shape in ipairs(T.SHAPES) do T.BY_ID[shape.id] = shape end

	local db = ns.db
	db.enabled, db.handleTooltips, db.tooltipFullAfter = true, true, 2
	local master = ns.PageSwitchOf("handleTooltips")
	while master do
		db[master] = true
		master = ns.PageSwitchOf(master)
	end
	function T.AllShown()
		for _, part in ipairs(ns.TOOLTIP_PARTS) do
			db["tooltipShow" .. part .. "First"] = true
		end
	end
	return T
end
-- luacheck: pop
if TOOLTIP_CUT_SETUP then return Setup end -- luacheck: ignore 113

local T = Setup("forever")
local db = T.ns.db

local shapes, parts = {}, { "none" }
for _, shape in ipairs(T.SHAPES) do shapes[#shapes + 1] = shape.id end
for _, part in ipairs(T.ns.TOOLTIP_PARTS) do parts[#parts + 1] = part end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tooltip-cut",
	fixed = { client = "forever" },
	dims = {
		{ "shape", shapes },
		{ "out", parts },
	},
	cell = function(c)
		T.AllShown()
		if c.out ~= "none" then
			db["tooltipShow" .. c.out .. "First"] = false
		end
		local cut = T.CutOf(T.BY_ID[c.shape])
		return cut == "" and "-" or cut
	end,
	pins = {
		{ "", "-" },
		{ "shape=mobquest out=LevelEnemy", "2" },
		{ "shape=mobquest out=Quest", "3,4" },
		{ "shape=mobquest out=Rep", "5" },
		{ "shape=guildplayer out=Guild", "2" },
		{ "shape=guildplayer out=LevelPlayer", "3" }, -- (a friendly player's level: LevelPlayer's, not Level's)
		{ "shape=guildplayer out=Level", "-" }, -- (Level is friendly NPCs')
		{ "shape=npctitle out=Level", "3" }, -- (a friendly NPC's level: Level's)
		{ "shape=npctitle out=LevelPlayer", "-" },
		{ "shape=guildplayer out=Faction", "4,5" },
		{ "shape=hordeplayer out=LevelEnemy", "2" },
		{ "shape=hordeplayer out=FactionEnemy", "3,4" },
		{ "shape=partyshort out=Guild", "2" },
		{ "shape=partyshort out=Spec", "3" },
		{ "shape=partyshort out=Location", "4" },
		{ "shape=npctitle out=Guild", "2" },
		{ "shape=npctitle out=Level", "3" },
		{ "shape=npctitle out=Rep", "4" },
		{ "shape=threat out=LevelEnemy", "2" },
		{ "shape=threat out=Threat", "3" },
		{ "shape=threat out=Corpse", "4" },
		{ "shape=questie out=LevelEnemy", "2" },
		{ "shape=questie out=Quest", "3,4" },
		{ "shape=typedquest out=Quest", "2,3" },
		{ "shape=typedquest out=LevelEnemy", "4" },
		{ "shape=blanks out=LevelEnemy", "2,3,4" },
		{ "shape=hiddenline", "3" },
		{ "shape=hiddenline out=LevelEnemy", "2,3" },
		{ "shape=hiddenline out=Quest", "3,4" },
		{ "shape=itemhint out=Hint", "2" },
		{ "shape=worldquest out=ObjQuest", "2,3" },
		{ "shape=nounit out=Level", "2" },
		{ "shape=nounit out=Rep", "3" },
		{ "shape=nounit out=Faction", "4" },
	},
})
