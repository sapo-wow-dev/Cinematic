-- Cinematic: the Tooltips page's parts grid (with the page switched on, in
-- and out of CineMode). Each part shows on first hover or not
-- (tooltipShow<part>First), and once the tooltip's been up tooltipFullAfter
-- seconds or not (...Later): the background and border, the health bar
-- under unit tooltips, and lines of unit tooltips (players, NPCs and mobs):
-- guild and titles, level, spec and class, creature type, corpse, faction and PvP,
-- reputation faction, threat, quest lines; the quest lines of objects
-- in the world; and items' green click hints ("<Right Click to Read>").
-- A line is taken out by moving the lines under it up one (text and colour,
-- both sides) and clearing the last, then letting the tooltip size itself
-- again. Unreadable (secret) lines are kept, and a tooltip whose lines can't
-- all be read is left as it is.
local _, ns = ...
local _, hooksecurefunc, C_Timer = ns.TimedFile("UI/TooltipParts.lua")

-- Hovered long enough (tooltipFullAfter): the After column's parts, until
-- the tooltip hides or moves on to another unit.
local revealed = false
-- Whether this tooltip's lines were cut (to fill in again for the After column).
local linesCut = false
-- Whether that cut was a unit's lines (not an object's or item's): the
-- Show hook cuts again with no readable unit then (see HookTooltipParts).
local unitLinesCut = false
-- How many lines the unit's own fill gave (the game's data, before a unit
-- frame adds its blank line and "<Right click for Frame Settings>" under
-- it): nil until a unit fill. Lines past it are the frame's.
local unitFillCount

-- Whether a part (ns.TOOLTIP_PARTS) is taken out now: unticked in the
-- column for now (On first hover, or After once revealed). With
-- tooltipFullAfter off, none is.
-- (Whether the Tooltips page is on, with the Mouseover Show it's under. Audit 2026-11-25:
-- the fading, the countdown and No wait read the page's switch alone.)
local function PageOn(db)
	return db and db.enabled and db.handleTooltips and not ns.MasterOff("handleTooltips", db) and true or false
end
local function Cut(part)
	local db = ns.db
	if not PageOn(db) or (db.tooltipFullAfter or 0) <= 0 then
		return false
	end
	return not db["tooltipShow" .. part .. (revealed and "Later" or "First")]
end

-- Fade in/out's seconds (tooltipFadeTime; nil: no fading, as with the
-- Tooltips page switched off: then tooltips are left as the game has them).
local function FadeTime()
	local db = ns.db
	local time = PageOn(db) and db.tooltipFadeTime -- (Audit 2026-11-25)
	return time and time > 0 and time or nil
end

local function Left(i)
	return _G["GameTooltipTextLeft" .. i]
end
local function Right(i)
	return _G["GameTooltipTextRight" .. i]
end

-- Whether a and b are the same string (secret: no).
local function Equal(a, b) return a ~= nil and a == b end
local function Same(a, b)
	local ok, same = pcall(Equal, a, b)
	return ok and same
end

-- The titles of the quests in your log: kept till the log changes
-- (QUEST_LOG_UPDATE). Read again on every cut before, a table from the game
-- for each log entry: a mob's tooltip the game refills (TOOLTIP_DATA_UPDATE,
-- several a second in a fight) made ~20-45 KB of garbage each time (/perf
-- 2026-12-04, 31 KB a second). ns.perfOld.tooltipCut: read each time, as before.
local keptTitles
local keptParts -- (LinesToCut's memory, below: forgotten with the titles)
local titlesWatch = CreateFrame("Frame")
titlesWatch:RegisterEvent("QUEST_LOG_UPDATE")
titlesWatch:SetScript("OnEvent", function()
	keptTitles = nil
	if keptParts then keptParts.guid = nil end
end)
local ReadQuestTitles
local function QuestTitles()
	if ns.perfOld and ns.perfOld.tooltipCut then
		return (ReadQuestTitles())
	end
	if not keptTitles then
		local titles, ok = ReadQuestTitles()
		keptTitles = ok and titles or nil -- (a read that failed: tried again next time)
		return titles
	end
	return keptTitles
end
function ReadQuestTitles()
	local titles = {}
	local ok = pcall(function()
		if C_QuestLog and C_QuestLog.GetInfo then
			for i = 1, C_QuestLog.GetNumQuestLogEntries() do
				local title = ns.LogQuestTitle(i) -- (no table an entry: Checks.lua)
				if title then
					titles[title] = true
				end
			end
		elseif GetQuestLogTitle then
			for i = 1, GetNumQuestLogEntries() do
				local title, _, _, isHeader = GetQuestLogTitle(i)
				if title and not isHeader then
					titles[title] = true
				end
			end
		end
	end)
	return titles, ok
end

-- A quest title as Questie writes it, down to the bare title: colour codes
-- and icons off, then its "[15] " level in front and " (123)" ID or "(Complete)" behind.
-- (Its lines aren't the game's quest lines, so the client gives no kind.)
local function BareTitle(text)
	local bare = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("|T.-|t", "")
	bare = bare:gsub("^%s*%[[^%]]*%]%s*", ""):gsub("%s*%(%d+%)%s*$", ""):gsub("%s*%([^%(%)]*%)%s*$", "")
	return bare
end

-- The texts of the tooltip's lines whose kind the client gives, -> part:
-- quest lines (titles, objectives, party members on the quest) and threat.
-- (The kinds' table made once and the texts' table used again: read only by
-- LinesToCut, within the cut. ns.perfOld.tooltipCut: both new each time.)
local typedKeys, typedTexts, NO_LINES = nil, {}, {}
local function ReadTyped(tooltip, texts, keys)
	local data = tooltip:GetTooltipData()
	for _, line in ipairs(data and data.lines or NO_LINES) do
		if line.leftText and keys[line.type] then
			texts[line.leftText] = keys[line.type]
		end
	end
end
local function TypedTexts(tooltip)
	local old = ns.perfOld and ns.perfOld.tooltipCut
	local texts = old and {} or typedTexts
	if not old then wipe(texts) end
	local kinds = Enum and Enum.TooltipDataLineType
	if not (kinds and tooltip.GetTooltipData) then
		return texts
	end
	local keys = not old and typedKeys
	if not keys then
		keys = {
			[kinds.QuestObjective or false] = "Quest", [kinds.QuestTitle or false] = "Quest",
			[kinds.QuestPlayer or false] = "Quest", [kinds.UnitThreat or false] = "Threat",
		}
		keys[false] = nil
		if not old then typedKeys = keys end
	end
	pcall(ReadTyped, tooltip, texts, keys)
	return texts
end

-- The threat line ("100% Threat"), from the game's own wording.
-- Reputation factions' names (an NPC's "Hara'ti" line), every one the game
-- knows, read once: by ID, so ones under collapsed headers count too.
local MAX_FACTION_ID = 5000
local repFactions
local function RepFactions()
	if not repFactions then
		repFactions = {}
		pcall(function()
			for id = 1, MAX_FACTION_ID do
				local name
				if C_Reputation and C_Reputation.GetFactionDataByID then
					local data = C_Reputation.GetFactionDataByID(id)
					name = data and data.name
				elseif GetFactionInfoByID then
					name = GetFactionInfoByID(id)
				end
				if type(name) == "string" and name ~= "" then
					repFactions[name] = true
				end
			end
		end)
	end
	return repFactions
end

local threatPattern
local function ThreatPattern()
	if not threatPattern then
		local format = type(THREAT_TOOLTIP) == "string" and THREAT_TOOLTIP or "%d%% Threat"
		-- (Magic characters escaped bar %, so %% stays a literal %; %d is any number.)
		local pattern = format:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%d", "%%d+")
		threatPattern = "^" .. pattern .. "$"
	end
	return threatPattern
end

-- Your faction ("Horde", "Alliance"), kept from the last time it could be
-- read: in a fight it may not be (untested), and an unreadable one would put
-- the other faction's lines on your own faction's row (hidden when the player
-- keeps only the enemies'). Read again whenever it can be, so a faction change
-- (a Pandaren picking one) carries over.
local myFaction
local function MyFaction()
	local ok, faction = pcall(UnitFactionGroup, "player")
	if ok and type(faction) == "string" and not (issecretvalue and issecretvalue(faction))
		and (faction == "Horde" or faction == "Alliance") then
		myFaction = faction
	end
	return myFaction
end
MyFaction() -- (at load too, should the first tooltip come in a fight)

-- The PvP line ("PvP", as the game words it; any case) and the faction lines.
-- (Each text's answer kept, as the game's words don't change: the trimmed,
-- lowered copy and a table were made for every line of every cut. Forgotten
-- past 200 texts. ns.perfOld.tooltipCut: worked out each time, as before.)
local factionLines, factionCount = {}, 0
local function ReadFactionLine(text)
	local plain = text:match("^%s*(.-)%s*$"):lower()
	for _, word in ipairs({ PVP or false, PVP_ENABLED or false, "PvP" }) do
		if type(word) == "string" and plain == word:lower() then
			return true
		end
	end
	return false
end
local function IsFactionLine(text)
	if text == FACTION_HORDE or text == FACTION_ALLIANCE then
		return true
	end
	if ns.perfOld and ns.perfOld.tooltipCut then
		return ReadFactionLine(text)
	end
	local known = factionLines[text]
	if known == nil then
		known = ReadFactionLine(text)
		if factionCount >= 200 then
			wipe(factionLines)
			factionCount = 0
		end
		factionLines[text], factionCount = known, factionCount + 1
	end
	return known
end

-- A class's name alone on a line ("Paladin"): the class line of a party
-- member's short tooltip, from the game's own class names.
local function InNames(names, text)
	if type(names) == "table" then
		for _, name in pairs(names) do
			if text == name then
				return true
			end
		end
	end
	return false
end
local function IsClassName(text)
	return InNames(LOCALIZED_CLASS_NAMES_MALE, text) or InNames(LOCALIZED_CLASS_NAMES_FEMALE, text)
end

-- A unit frame's own unit (party1, target...), while its tooltip is about a
-- unit or built by hand. A party member out of sight gets the game's short
-- tooltip (name, guild, class, zone, right-click hint), with no unit the
-- tooltip can give: without this, none of it was taken out (tested in videos,
-- WoW Forever 2026-11-09, in and out of fights).
-- (The owner's unit read first: the game's tooltip data, a new table, only
-- asked for once there's one. Every tooltip shown that wasn't a unit's (an
-- action button's, refilled 5 times a second while hovered) made one.
-- ns.perfOld.tooltipCut: the data first, as before.)
local function DataNotUnit(tooltip)
	if not tooltip.GetTooltipData then
		return false
	end
	local data = tooltip:GetTooltipData()
	local kinds = Enum and Enum.TooltipDataType
	-- (A secret kind, as an enemy's in a dungeon: taken as a unit's.
	-- Comparing it errored, so an enemy target's hint stayed.)
	local secret = issecretvalue and (issecretvalue(data) or (data and issecretvalue(data.type)))
	return not secret and data and data.type ~= nil and kinds and data.type ~= kinds.Unit or false
end
local function ReadFrameUnit(tooltip)
	local old = ns.perfOld and ns.perfOld.tooltipCut
	if old and DataNotUnit(tooltip) then
		return nil -- (an aura's or item's tooltip, owned by the frame)
	end
	local owner = tooltip:GetOwner()
	local unit = owner and owner.unit
	if type(unit) ~= "string" or (issecretvalue and issecretvalue(unit)) then
		return nil
	end
	if not old and DataNotUnit(tooltip) then
		return nil
	end
	return unit
end
local function FrameUnit(tooltip)
	local ok, unit = pcall(ReadFrameUnit, tooltip)
	return ok and unit or nil
end
ns.TooltipFrameUnit = FrameUnit -- (for the offline check, Tools/offline/tooltipcutgarbage.lua)

-- The "<Right click for Frame Settings>" line of a unit frame's tooltip.
local function IsHintLine(text)
	local hint = type(UNIT_POPUP_RIGHT_CLICK) == "string" and UNIT_POPUP_RIGHT_CLICK or nil
	return text == hint or text == "<Right click for Frame Settings>"
end

-- An item's green click hint ("<Right Click to Read>", "<Right Click to
-- Open>", "<Shift Right Click to Socket>"), from the game's own wording;
-- else an English "<...Click...>" (not "<Made by ...>", green too).
local ITEM_HINTS = { "ITEM_READABLE", "ITEM_OPENABLE", "ITEM_SOCKETABLE", "ITEM_AZERITE_EMPOWERED_VIEWABLE",
	"ITEM_AZERITE_ESSENCES_VIEWABLE", "ITEM_ARTIFACT_VIEWABLE" }
local function IsItemHint(text)
	for _, name in ipairs(ITEM_HINTS) do
		if text == _G[name] then
			return true
		end
	end
	return text:find("^<.*[Cc]lick.*>$") ~= nil
end

-- Whether a line is in the game's green for instruction lines (the hint's).
local function IsHintColor(fs)
	local ok, green = pcall(function()
		local r, g, b = fs:GetTextColor()
		if issecretvalue and (issecretvalue(r) or issecretvalue(g) or issecretvalue(b)) then
			return false
		end
		local c = _G.GREEN_FONT_COLOR
		local gr, gg, gb = c and c.r or 0.1, c and c.g or 1, c and c.b or 0.1
		return math.abs(r - gr) < 0.03 and math.abs(g - gg) < 0.03 and math.abs(b - gb) < 0.03
	end)
	return ok and green
end

-- Whether a line's colour can't be read (secret, as an enemy's lines in a
-- dungeon on WoW Forever).
local function ColorUnreadable(fs)
	local ok, secret = pcall(function()
		local r, g, b = fs:GetTextColor()
		return issecretvalue and (issecretvalue(r) or issecretvalue(g) or issecretvalue(b)) or false
	end)
	return not ok or secret
end

-- Whether the mouse is over a unit frame (one with a readable unit), for a
-- tooltip whose owner isn't that frame.
local function FocusUnitFrame()
	local ok, unit = pcall(function()
		local focus = ns.MouseFocus()
		local u = focus and focus.unit
		if type(u) ~= "string" or (issecretvalue and issecretvalue(u)) then
			return nil
		end
		return u
	end)
	return ok and unit or nil
end

-- Whether a line's text can't be read (secret).
local function Unreadable(fs)
	local ok, secret = pcall(function()
		local text = fs:GetText()
		return issecretvalue and issecretvalue(text) or false
	end)
	return not ok or secret
end

-- The lines taken out: line number -> true. An object in the world (object
-- "object") has just its quest lines taken out, by their own row (ObjQuest);
-- an item ("item") just its green click hints, by the Hint row.
local NO_QUESTIE_LINES = {} -- (Questie not in: no lines of its own. Read only.)

-- LinesToCut's reads, as functions of their own (a closure for each line of
-- each cut before; /perf 2026-12-04). facts: one cut's facts, the table used
-- again (filled at the cut's start, read only within it).
local facts = {}
local function IsPlayerUnit(unit)
	if ns.Flag(UnitIsPlayer(unit)) then return true end
	-- (A secret GUID: tostring of it is secret, so :find errors. False, as the error the caller's pcall
	-- swallowed gave; said once.)
	local guid = UnitGUID(unit)
	if issecretvalue and issecretvalue(guid) then
		ns.NoteSecretSkip("Tooltip player unit")
		return false
	end
	return tostring(guid):find("^Player%-") ~= nil
end
local function CanAttackUnit(unit)
	return ns.Flag(UnitCanAttack("player", unit))
end
local function OtherFactionShown(count)
	local mine = MyFaction()
	local other = mine == "Horde" and FACTION_ALLIANCE or mine == "Alliance" and FACTION_HORDE or nil
	if type(other) ~= "string" then return false end
	for i = 2, count do
		local text = Left(i) and Left(i):GetText()
		if type(text) == "string" and not (issecretvalue and issecretvalue(text)) and text == other then
			return true
		end
	end
	return false
end
local function LineHidden(i, text)
	return text == nil and not ns.Flag(Left(i):IsShown())
end
-- A line's part (nil: none). facts.inQuest carries from line to line.
local function LinePart(text, i)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return nil
	end
	local unit, typed, questTitles = facts.unit, facts.typed, facts.questTitles
	if typed[text] == "Threat" or text:find(ThreatPattern()) then
		facts.inQuest = false
		return "Threat"
	elseif typed[text] or facts.questie[text] or questTitles[text] or questTitles[BareTitle(text)]
		-- (A quest the mob starts or ends, not in your log: Questie
		-- puts one of its own icons in front of the title.)
		or text:lower():find("addons\\questie\\icons", 1, true) then
		facts.inQuest = true
		return "Quest"
	elseif facts.inQuest and text:find("^%s") then
		return "Quest" -- (an objective under its quest)
	end
	facts.inQuest = false
	if text == (CORPSE or "Corpse") then
		return "Corpse"
	elseif IsHintLine(text) then
		return "Hint" -- (before Guild: it's in <...> too)
	elseif text:find("^<.*>$") then
		return "Guild"
	elseif facts.guildName and text:find(facts.guildName, 1, true) then
		return "Guild" -- (a player's guild with no brackets, as on retail: "Top Opp")
	elseif text:find(facts.level, 1, true) then
		return facts.enemy and "LevelEnemy" or facts.isPlayer and "LevelPlayer" or "Level"
	elseif facts.className and facts.isPlayer and text:find(facts.className, 1, true) then
		return "Spec" -- (a player's "Fury Warrior")
	elseif unit and IsClassName(text) then
		return "Spec" -- (a party member's short tooltip: the class alone)
	elseif unit and IsClassName(Left(i - 1):GetText()) and not IsFactionLine(text) then
		return "Location" -- (and the zone under the class there: "Stormwind City";
		-- not a full tooltip's "Alliance" under its class line)
	elseif i == 2 and unit and Left(3) and IsClassName(Left(3):GetText()) then
		return "Guild" -- (the short tooltip's guild, over its class: "Requiem")
	elseif Same(text, facts.creatureType) then
		return "Type"
	elseif IsFactionLine(text) then
		return facts.otherFaction and "FactionEnemy" or "Faction"
	elseif RepFactions()[text] then
		return "Rep"
	elseif i == 2 and unit and not facts.isPlayer then
		return "Guild" -- (an NPC's title with no brackets: "Ranger-General of Silvermoon")
	end
end
local function ItemHintLine(text, i)
	return type(text) == "string" and not (issecretvalue and issecretvalue(text))
		and IsItemHint(text) and IsHintColor(Left(i))
end
local function Empty(fs)
	local t = fs and ns.Flag(fs:IsShown()) and fs:GetText()
	if issecretvalue and issecretvalue(t) then
		return false
	end
	return t == nil or t == false or (type(t) == "string" and not t:find("%S"))
end
local function BlankRow(i)
	return Empty(Left(i)) and Empty(Right(i))
end

-- The last unit's lines and each one's part, kept: a refill of the same
-- unit's tooltip with the same lines, word for word, takes the parts from here
-- instead of working each line out again (and asking the game for the unit's
-- type, class, guild and the tooltip's data, and Questie for its lines). The
-- game refills a hovered mob's tooltip several times a second in a fight.
-- Parts only, not cuts: the columns (Cut) are read each time. Forgotten when
-- the quest log changes (QUEST_LOG_UPDATE); a unit that turns hostile or
-- friendly is told by UnitCanAttack, read each time. Units only (not objects
-- or items), with a readable GUID and no secret line.
-- ns.perfOld.tooltipPartsKept: worked out every time, as before.
-- (hits, and misses by reason: counts only, for /cine debug tooltipcut kept;
-- textAt: the first line that differed.)
keptParts = { guid = nil, count = 0, enemy = false, questie = false, texts = {}, parts = {}, hits = 0,
	misses = {}, textAt = 0, cuts = 0 }
local function Missed(why)
	local m = keptParts.misses
	m[why] = (m[why] or 0) + 1
end
ns.TooltipKeptParts = keptParts -- (for the offline check and /cine debug tooltipcut)
local function QuestieOn(object)
	return not object and ns.QuestieTooltipLines and ns.AddonUp("Questie") and true or false
end
-- Whether the kept parts fit: true, or false and the unit's GUID (nil: not
-- one to keep).
local function KeptFits(unit, count)
	local guid = UnitGUID(unit)
	if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then
		Missed("no guid")
		return false, nil
	end
	local k = keptParts
	if guid ~= k.guid then
		Missed(k.guid and "another unit" or "none kept")
		return false, guid
	elseif count ~= k.count then
		Missed("line count")
		return false, guid
	elseif ns.Flag(UnitCanAttack("player", unit)) ~= k.enemy then
		Missed("enemy")
		return false, guid
	elseif QuestieOn() ~= k.questie then
		Missed("questie")
		return false, guid
	end
	local texts = k.texts
	for i = 1, count do
		local fs = Left(i)
		local text = fs and fs:GetText()
		if (issecretvalue and issecretvalue(text)) or text ~= texts[i] then
			Missed("a line's text")
			k.textAt = i
			return false, guid
		end
	end
	return true
end
-- What every cut ends with: a unit frame's unreadable hint, and blank rows
-- left at the bottom (see LinesToCutOld).
local function CutTail(tooltip, count, object, cut)
	local last = Left(count)
	if Cut("Hint") and not object and not cut[count] and last and Unreadable(last)
		and (FrameUnit(tooltip) or FocusUnitFrame()) then
		if IsHintColor(last) then
			cut[count] = true
		elseif ColorUnreadable(last) and unitFillCount and count > unitFillCount then
			cut[count] = true
			if count - unitFillCount == 2 then
				cut[count - 1] = true -- (the game's blank line above the hint)
			end
		end
	end
	if next(cut) then
		for i = count, 2, -1 do
			if not cut[i] then
				local okBlank, blank = pcall(BlankRow, i)
				if not (okBlank and blank) then
					break
				end
				cut[i] = true
			end
		end
	end
	return cut
end

local LinesToCutOld
local function LinesToCut(tooltip, count, unit, object)
	if ns.perfOld and ns.perfOld.tooltipCut then
		return LinesToCutOld(tooltip, count, unit, object)
	end
	local cut = {}
	keptParts.cuts = keptParts.cuts + 1
	-- (The parts kept from the last cut of this unit's same lines.)
	local keepGuid
	if unit and not object and not (ns.perfOld and ns.perfOld.tooltipPartsKept) then
		local okFit, fits, guid = pcall(KeptFits, unit, count)
		if okFit and fits then
			local parts = keptParts.parts
			keptParts.hits = keptParts.hits + 1
			for i = 2, count do
				local okShown, hidden = pcall(LineHidden, i, Left(i) and Left(i):GetText())
				if (okShown and hidden) or (parts[i] and Cut(parts[i])) then
					cut[i] = true
				end
			end
			return CutTail(tooltip, count, object, cut)
		end
		keepGuid = okFit and guid or nil
		if not okFit then Missed("error") end
	elseif not unit then
		Missed("no unit")
	end
	local keep = keepGuid and keptParts.parts
	facts.unit, facts.level, facts.inQuest = unit, LEVEL or "Level", false
	facts.creatureType, facts.className, facts.isPlayer, facts.guildName = nil, nil, nil, nil
	facts.enemy = false -- (one you can attack: its level is LevelEnemy's)
	if unit then
		local okPlayer, player = pcall(IsPlayerUnit, unit)
		facts.isPlayer = okPlayer and player
		local okEnemy, canAttack = pcall(CanAttackUnit, unit)
		facts.enemy = okEnemy and canAttack or false
		local ok, kind = pcall(UnitCreatureType, unit)
		facts.creatureType = ok and kind or nil
		local okClass, class = pcall(UnitClass, unit)
		facts.className = okClass and type(class) == "string" and class or nil
		local okGuild, guild = pcall(GetGuildInfo, unit)
		facts.guildName = okGuild and type(guild) == "string" and guild ~= ""
			and not (issecretvalue and issecretvalue(guild)) and guild or nil
	end
	-- The other faction's unit: its tooltip has the other faction's name on a
	-- line. Read from the text, not the unit (its faction may be unreadable
	-- in fights); its faction and PvP lines are then FactionEnemy's.
	local okOther, otherFaction = pcall(OtherFactionShown, count)
	facts.otherFaction = okOther and otherFaction or false
	facts.questTitles, facts.typed = QuestTitles(), TypedTexts(tooltip)
	-- (Questie's own lines, as it gives them: Support/Questie.lua. Only with
	-- it in, its support on.)
	local questieOn = QuestieOn(object)
	facts.questie = questieOn and ns.QuestieTooltipLines(unit) or NO_QUESTIE_LINES
	for i = 2, count do
		local text = Left(i) and Left(i):GetText()
		-- A line we emptied and hid on an earlier cut, still counted: lines
		-- added after it (Questie's quest lines) would sit under a blank gap.
		local okShown, hidden = pcall(LineHidden, i, text)
		if okShown and hidden then
			cut[i] = true
		end
		local ok, key = pcall(LinePart, text, i)
		if object == "item" then
			local okHint, hint = pcall(ItemHintLine, text, i)
			key = okHint and hint and "Hint" or nil
		elseif object then
			key = key == "Quest" and "ObjQuest" or nil
		end
		if keep then
			if ok then keep[i] = key or false else keep = nil end -- (a read that failed: not kept)
		end
		if ok and key and Cut(key) then
			cut[i] = true
		end
	end
	-- (Kept only with the quest titles read whole, and every line readable.)
	if keep and keptTitles then
		local texts = keptParts.texts
		for i = 1, count do
			local fs = Left(i)
			local text = fs and fs:GetText()
			if issecretvalue and issecretvalue(text) then
				keep = nil
				break
			end
			texts[i] = text
		end
	end
	if keep and keptTitles then
		keptParts.guid, keptParts.count, keptParts.enemy, keptParts.questie = keepGuid, count, facts.enemy, questieOn
	else
		if keepGuid then Missed(keptTitles and "not kept: a line" or "not kept: titles") end
		keptParts.guid = nil
	end
	facts.questie, facts.typed, facts.questTitles, facts.unit = nil, nil, nil, nil
	return CutTail(tooltip, count, object, cut)
end

-- (The cut as it was before /perf 2026-12-04, for ns.perfOld.tooltipCut.)
function LinesToCutOld(tooltip, count, unit, object)
	local cut = {}
	local level = LEVEL or "Level"
	local creatureType, className, isPlayer, guildName
	local enemy = false -- (one you can attack: its level is LevelEnemy's)
	if unit then
		local okPlayer, player = pcall(function()
			return ns.Flag(UnitIsPlayer(unit)) or tostring(UnitGUID(unit)):find("^Player%-") ~= nil
		end)
		isPlayer = okPlayer and player
		local okEnemy, canAttack = pcall(function() return ns.Flag(UnitCanAttack("player", unit)) end)
		enemy = okEnemy and canAttack or false
		local ok, kind = pcall(UnitCreatureType, unit)
		creatureType = ok and kind or nil
		local okClass, class = pcall(UnitClass, unit)
		className = okClass and type(class) == "string" and class or nil
		local okGuild, guild = pcall(GetGuildInfo, unit)
		guildName = okGuild and type(guild) == "string" and guild ~= ""
			and not (issecretvalue and issecretvalue(guild)) and guild or nil
	end
	-- The other faction's unit: its tooltip has the other faction's name on a
	-- line. Read from the text, not the unit (its faction may be unreadable
	-- in fights); its faction and PvP lines are then FactionEnemy's.
	local otherFaction = false
	pcall(function()
		local mine = MyFaction()
		local other = mine == "Horde" and FACTION_ALLIANCE or mine == "Alliance" and FACTION_HORDE or nil
		if type(other) ~= "string" then return end
		for i = 2, count do
			local text = Left(i) and Left(i):GetText()
			if type(text) == "string" and not (issecretvalue and issecretvalue(text)) and text == other then
				otherFaction = true
				return
			end
		end
	end)
	local questTitles, typed = QuestTitles(), TypedTexts(tooltip)
	-- (Questie's own lines, as it gives them: Support/Questie.lua. Only with
	-- it in, its support on: asked on every tooltip before, a table and a
	-- closure each time with no Questie. Audit 2026-11-22.)
	local questie = not object and ns.QuestieTooltipLines and ns.AddonUp("Questie") and ns.QuestieTooltipLines(unit)
		or NO_QUESTIE_LINES
	local inQuest = false
	for i = 2, count do
		local text = Left(i) and Left(i):GetText()
		-- A line we emptied and hid on an earlier cut, still counted: lines
		-- added after it (Questie's quest lines) would sit under a blank gap.
		local okShown, hidden = pcall(function()
			return text == nil and not ns.Flag(Left(i):IsShown())
		end)
		if okShown and hidden then
			cut[i] = true
		end
		local ok, key = pcall(function()
			if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
				return nil
			end
			if typed[text] == "Threat" or text:find(ThreatPattern()) then
				inQuest = false
				return "Threat"
			elseif typed[text] or questie[text] or questTitles[text] or questTitles[BareTitle(text)]
				-- (A quest the mob starts or ends, not in your log: Questie
				-- puts one of its own icons in front of the title.)
				or text:lower():find("addons\\questie\\icons", 1, true) then
				inQuest = true
				return "Quest"
			elseif inQuest and text:find("^%s") then
				return "Quest" -- (an objective under its quest)
			end
			inQuest = false
			if text == (CORPSE or "Corpse") then
				return "Corpse"
			elseif IsHintLine(text) then
				return "Hint" -- (before Guild: it's in <...> too)
			elseif text:find("^<.*>$") then
				return "Guild"
			elseif guildName and text:find(guildName, 1, true) then
				return "Guild" -- (a player's guild with no brackets, as on retail: "Top Opp")
			elseif text:find(level, 1, true) then
				return enemy and "LevelEnemy" or isPlayer and "LevelPlayer" or "Level"
			elseif className and isPlayer and text:find(className, 1, true) then
				return "Spec" -- (a player's "Fury Warrior")
			elseif unit and IsClassName(text) then
				return "Spec" -- (a party member's short tooltip: the class alone)
			elseif unit and IsClassName(Left(i - 1):GetText()) and not IsFactionLine(text) then
				return "Location" -- (and the zone under the class there: "Stormwind City";
				-- not a full tooltip's "Alliance" under its class line)
			elseif i == 2 and unit and Left(3) and IsClassName(Left(3):GetText()) then
				return "Guild" -- (the short tooltip's guild, over its class: "Requiem")
			elseif Same(text, creatureType) then
				return "Type"
			elseif IsFactionLine(text) then
				return otherFaction and "FactionEnemy" or "Faction"
			elseif RepFactions()[text] then
				return "Rep"
			elseif i == 2 and unit and not isPlayer then
				return "Guild" -- (an NPC's title with no brackets: "Ranger-General of Silvermoon")
			end
		end)
		if object == "item" then
			local okHint, hint = pcall(function()
				return type(text) == "string" and not (issecretvalue and issecretvalue(text))
					and IsItemHint(text) and IsHintColor(Left(i))
			end)
			key = okHint and hint and "Hint" or nil
		elseif object then
			key = key == "Quest" and "ObjQuest" or nil
		end
		if ok and key and Cut(key) then
			cut[i] = true
		end
	end
	-- A unit frame's hint whose text can't be read (an enemy target's or
	-- focus's tooltip in a dungeon): the last line, in the hint's green. Its
	-- colour is locked there too (read in game, WoW Forever 2026-11-18), so
	-- then it goes by place: the frame's own lines come after the unit's
	-- fill, the blank one and the hint, cut together. (Without that, the
	-- unit's last line, "Humanoid", was taken for the hint on the fill's own
	-- pass, and the blank line moved up into its row: an empty strip.) A
	-- world mouseover's tooltip has no hint: never cut, as the mouse is over
	-- no unit frame then.
	local last = Left(count)
	if Cut("Hint") and not object and not cut[count] and last and Unreadable(last)
		and (FrameUnit(tooltip) or FocusUnitFrame()) then
		if IsHintColor(last) then
			cut[count] = true
		elseif ColorUnreadable(last) and unitFillCount and count > unitFillCount then
			cut[count] = true
			if count - unitFillCount == 2 then
				cut[count - 1] = true -- (the game's blank line above the hint)
			end
		end
	end
	-- Blank lines left at the bottom once others are cut (the game's spacer
	-- above a unit frame's right-click hint): an empty strip under the last line.
	if next(cut) then
		for i = count, 2, -1 do
			if not cut[i] then
				local okBlank, blank = pcall(function()
					local function Empty(fs)
						local t = fs and ns.Flag(fs:IsShown()) and fs:GetText()
						if issecretvalue and issecretvalue(t) then
							return false
						end
						return t == nil or t == false or (type(t) == "string" and not t:find("%S"))
					end
					return Empty(Left(i)) and Empty(Right(i))
				end)
				if not (okBlank and blank) then
					break
				end
				cut[i] = true
			end
		end
	end
	return cut
end

-- One line's text and colour, both sides (nil: unreadable).
local function Snapshot(i)
	local ok, line = pcall(function()
		local left, right = Left(i), Right(i)
		local line = { left = left:GetText(), lr = { left:GetTextColor() } }
		if right and ns.Flag(right:IsShown()) then
			line.right, line.rr = right:GetText(), { right:GetTextColor() }
		end
		return line
	end)
	if ok and line then
		-- Its row's layout too (wrap, width, justify, indent): these stay with
		-- the row, not the text, so text moved into a row laid out for another
		-- line wrapped or sat indented (Questie's quest lines, several quests).
		-- (Each read on its own, so one refused read keeps the rest. A row is
		-- held by two points: under the row above, and LEFT of the tooltip by
		-- its indent, 10 or 28 for an objective: read in game, WoW Forever
		-- 2026-11-11. The tooltip's points carry the indent.)
		local left = Left(i)
		pcall(function() line.wrap = left:CanWordWrap() end)
		pcall(function() line.width = left:GetWidth() end)
		pcall(function() line.justify = left:GetJustifyH() end)
		pcall(function()
			local points = {}
			for p = 1, ns.NumPoints(left) do
				local point, relativeTo, relative, x, y = left:GetPoint(p)
				if relativeTo == GameTooltip then
					points[#points + 1] = { point, relative, x, y }
				end
			end
			line.points = points
		end)
		pcall(function() line.indent = left:GetLeft() - GameTooltip:GetLeft() end)
	end
	return ok and line or nil
end

-- Lays a row out as the moved line's own row was (Snapshot): each piece on
-- its own, so one refused call keeps the rest.
local function ApplyLayout(left, line)
	if line.wrap ~= nil then
		pcall(left.SetWordWrap, left, line.wrap)
	end
	if type(line.width) == "number" then
		pcall(left.SetWidth, left, line.width)
	end
	if line.justify then
		pcall(left.SetJustifyH, left, line.justify)
	end
	for _, p in ipairs(line.points or {}) do
		pcall(left.SetPoint, left, p[1], GameTooltip, p[2], p[3], p[4])
	end
end

-- Sizes a row to the text moved into it, as the game does for a line it
-- adds (a row's width and height read the same as its text's there: WoW
-- Forever, 2026-11-11). A row keeps the size of its last line otherwise: a
-- title moved into a two-line row left a blank gap under it, and the last
-- line spilled out of the tooltip.
-- The rows given a size of our own (row -> true), until the tooltip is cleared
-- or hides (FreeRows).
local fitted = {}
local function FitRow(left, line)
	fitted[left] = true
	if not line.wrap then
		pcall(function()
			local width = left.GetUnboundedStringWidth and left:GetUnboundedStringWidth() or left:GetStringWidth()
			if width > 0 then
				left:SetWidth(width)
			end
		end)
	end
	pcall(function()
		local height = left:GetStringHeight()
		if height > 0 then
			left:SetHeight(height)
		end
	end)
end

-- The rows we sized go back to sizing themselves, as the tooltip is cleared
-- or hides. The game never sets a row's height, so one of ours stayed on the
-- row for good: every later tooltip's wrapped line in that row (an item's
-- Use line, a buff's or talent's words) was held to one line and ended in
-- "..." (reported with screenshots, WoW Forever 2026-11-12).
local function FreeRows()
	for left in pairs(fitted) do
		pcall(left.SetHeight, left, 0)
		pcall(left.SetWidth, left, 0)
	end
	wipe(fitted)
end

-- A moved row that didn't land at its line's indent: noted in the log (a
-- few times a session), with how the row is held, to read back later.
local indentNotes = 0
local function CheckIndent(n, line)
	pcall(function()
		local left = Left(n)
		local indent = left:GetLeft() - GameTooltip:GetLeft()
		if not line.indent or math.abs(indent - line.indent) <= 1 or indentNotes >= 5 then
			return
		end
		indentNotes = indentNotes + 1
		local held = {}
		for p = 1, ns.NumPoints(left) do
			local point, relativeTo, relative, x, y = left:GetPoint(p)
			held[#held + 1] = ("%s of %s %s %.1f,%.1f"):format(point,
				relativeTo and relativeTo:GetDebugName() or "-", relative, x, y)
		end
		ns.Log("tooltip", ("row %d indent %.1f, wanted %.1f | %s"):format(n, indent, line.indent,
			table.concat(held, "; ")))
	end)
end

-- The icons beside lines (a quest objective's bullet, or its tick once done):
-- textures of their own, held to their line, so they move with it, or hide
-- with it taken out. One whose line can't be read (restricted) hides.
local function MoveIcons(cut, count, newIndex)
	for k = 1, 30 do
		local icon = _G["GameTooltipTexture" .. k]
		if not icon then
			break
		end
		if ns.Flag(icon:IsShown()) then
			local ok, point, line, relative, x, y = pcall(function()
				local point, relativeTo, relative, x, y = icon:GetPoint(1)
				for i = 2, count do
					if relativeTo == Left(i) then
						return point, i, relative, x, y
					end
				end
			end)
			local new = ok and line and not cut[line] and newIndex[line]
			if new then
				if new ~= line then
					icon:ClearAllPoints()
					icon:SetPoint(point, Left(new), relative, x, y)
				end
			else
				icon:Hide()
			end
		end
	end
end

-- /cine debug tooltipparts' second reading: no lines are moved meanwhile, so
-- the rows read as the game (and other addons) laid them out.
local leaveLines = false

-- (For the offline check, Tools/offline/tooltiplocation.lua.)
ns.TooltipLinesToCut = LinesToCut

local function CutLines(tooltip, object)
	local okCount, count = pcall(tooltip.NumLines, tooltip)
	if leaveLines or not okCount or type(count) ~= "number" or count < 2 then
		return
	end
	local unit
	pcall(function()
		local _, u = tooltip:GetUnit()
		unit = u
	end)
	-- (No unit, or a secret one, as in instances and fights: the frame's own.)
	local okPlain, plain = pcall(function()
		return not (issecretvalue and issecretvalue(unit)) and unit ~= nil
	end)
	if not (okPlain and plain) and not object then
		unit = FrameUnit(tooltip)
	end
	local cut = LinesToCut(tooltip, count, unit, object)
	if ns.tooltipWatchCuts then
		local list = {}
		for i = 1, count do
			if cut[i] then list[#list + 1] = i end
		end
		ns.Log("chat", ("Watch cut: %d lines, unit %s, cut [%s]"):format(count, tostring(unit),
			table.concat(list, " ")))
	end
	if not next(cut) then
		return
	end
	-- (Lines above the first cut stay as they are, untouched: an enemy's
	-- secret lines in a dungeon over its cut hint aren't set again.)
	local first = count
	for i in pairs(cut) do
		first = math.min(first, i)
	end
	local kept, newIndex = {}, {}
	for i = 2, count do
		if i < first then
			kept[#kept + 1] = false
			newIndex[i] = i
		elseif not cut[i] then
			local line = Snapshot(i)
			if not line then
				return -- (unreadable: leave the tooltip as it is)
			end
			kept[#kept + 1] = line
			newIndex[i] = #kept + 1
		end
	end
	pcall(function()
		for n = first, count do
			local line, left, right = kept[n - 1], Left(n), Right(n)
			if line then
				ApplyLayout(left, line)
				left:SetText(line.left)
				left:SetTextColor(line.lr[1], line.lr[2], line.lr[3])
				left:Show()
				FitRow(left, line)
				if right then
					if line.right then
						right:SetText(line.right)
						right:SetTextColor(line.rr[1], line.rr[2], line.rr[3])
						right:Show()
					else
						right:SetText(nil)
						right:Hide()
					end
				end
			else
				left:SetText(nil)
				left:Hide()
				if right then
					right:SetText(nil)
					right:Hide()
				end
			end
		end
	end)
	pcall(MoveIcons, cut, count, newIndex)
	linesCut = true
	unitLinesCut = not object
	if ns.Flag(tooltip:IsShown()) then
		pcall(tooltip.Show, tooltip) -- (sizes itself to the lines again)
		for n = first, count do
			if kept[n - 1] then
				CheckIndent(n, kept[n - 1])
			end
		end
	end
end

-- Where the client fills tooltips through its data (TooltipDataProcessor),
-- lines are taken out once the game has shown the tooltip, not as it's filled:
-- other addons' lines (Questie's) are all in by then and every row is laid
-- out. Taken out while filling, rows read as their last line left them
-- (titles indented or over a blank gap when switching between mobs: seen in
-- a video, WoW Forever 2026-11-11), and Questie, which counts the tooltip's
-- lines to tell whether its own are still there, counted ours gone and left
-- its lines out of later fills. pendingCut: the kind waiting for that show
-- ("unit", true for an object, "item"). cutting: our own Show, as CutLines
-- resizes the tooltip.
local deferCuts, pendingCut, cutting = false, nil, false
local function RunPendingCut(tooltip)
	local kind = pendingCut
	if not kind or cutting then
		return false
	end
	pendingCut = nil
	cutting = true
	pcall(CutLines, tooltip, kind ~= "unit" and kind or nil)
	cutting = false
	return true
end
local function CutWhenShown(tooltip, kind)
	if not deferCuts then
		CutLines(tooltip, kind ~= "unit" and kind or nil)
		return
	end
	pendingCut = kind
	-- (Should no show follow: on the next frame.)
	C_Timer.After(0, function() RunPendingCut(tooltip) end)
end

local LINE_PARTS = { "Guild", "Level", "LevelPlayer", "LevelEnemy", "Spec", "Location", "Type", "Corpse", "Faction", "FactionEnemy", "Rep",
	"Threat", "Quest", "Hint" }
local function AnyLineCut()
	for _, part in ipairs(LINE_PARTS) do
		if Cut(part) then
			return true
		end
	end
	return false
end

-- The background and border: see-through while taken out (put back once, after).
local borderHidden = false
local function UpdateBorder(tooltip)
	local slice = tooltip.NineSlice
	if not slice then
		return
	end
	if Cut("Border") then
		slice:SetAlpha(0)
		borderHidden = true
	elseif borderHidden then
		slice:SetAlpha(1)
		borderHidden = false
	end
end

-- The health bars (both names, where they're two bars), and the ones hidden: bar -> true.
local bars, hiddenBars = {}, {}

-- A bar hides as it shows, and as the tooltip moves on to another unit
-- (it stays shown then, so shows no more).
local function HideBar(bar)
	if Cut("Health") and ns.Flag(bar:IsShown()) then
		hiddenBars[bar] = true
		bar:Hide()
	end
end

-- Shown in full: the border and bars back, and the lines filled in again
-- (refilling: our own refill, not a new tooltip): the game fills the
-- tooltip again where it can, or else a unit's is set again.
local refilling = false
-- The tooltip's unit, if any (nil: none, or unreadable).
-- (Its reads as a function of their own: a closure on every tooltip shown before.)
local function ReadTooltipUnit(tooltip)
	local _, unit = tooltip:GetUnit()
	if issecretvalue and issecretvalue(unit) then
		return nil
	end
	return unit
end
local function TooltipUnit(tooltip)
	local ok, unit = pcall(ReadTooltipUnit, tooltip)
	return ok and unit or nil
end

-- Whether the tooltip's unit token is secret (retail instances, even out of
-- a fight): the game's refill of it then errors, blamed on us.
local function UnitSecret(tooltip)
	local ok, secret = pcall(function()
		local _, unit = tooltip:GetUnit()
		return issecretvalue and issecretvalue(unit) or false
	end)
	return not ok or secret
end

-- An object in the world (a quest's rune, chest or herb): no unit, and
-- owned by UIParent or the world. (A secret unit is one: a dungeon mob
-- passed for an object, and faded out and in again for nothing with the
-- objects' Quest row set. 2026-12-12)
local function ReadWorldObject(tooltip)
	local owner = tooltip:GetOwner()
	return TooltipUnit(tooltip) == nil and (owner == nil or owner == UIParent or owner == WorldFrame)
		and not UnitSecret(tooltip)
end
local function IsWorldObject(tooltip)
	local ok, isObject = pcall(ReadWorldObject, tooltip)
	return ok and isObject
end

-- Whether the tooltip shows an item (in your bags, on a bar, a link).
local function ReadItemTooltip(tooltip)
	local _, link = tooltip:GetItem()
	return link ~= nil and not (issecretvalue and issecretvalue(link))
end
local function IsItemTooltip(tooltip)
	local ok, item = pcall(ReadItemTooltip, tooltip)
	return ok and item
end

-- Fade in/out (tooltipFadeTime seconds, Tooltips page, with its switch
-- on): tooltips fade in as they show, cross-fade into the After column's
-- look, and fade out before Effects.lua hides one for the mouse being still
-- too long. The game hides others at once (or fades a world one out
-- itself), so those can't. A fade stops once something else takes the
-- tooltip's alpha the other way (the game's own fade out of a world
-- tooltip, as one fades in).
local fader = CreateFrame("Frame")
fader:Hide()
local fade -- { from, to, start, length, set (the alpha last set), done, kind ("in", "reveal", "out") }

local function Alpha(tooltip)
	local ok, alpha = pcall(tooltip.GetAlpha, tooltip)
	return ok and type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) and alpha or nil
end

local function StopFade(restore)
	if fade and restore then
		GameTooltip:SetAlpha(1)
	end
	fade = nil
	fader:Hide()
end

ns.SetOnUpdate(fader, function()
	local alpha = Alpha(GameTooltip)
	local against = alpha and fade and (fade.to > fade.from and alpha < fade.set - 0.02
		or fade.to < fade.from and alpha > fade.set + 0.02)
	if not fade or not ns.Flag(GameTooltip:IsShown()) or against then
		StopFade()
		return
	end
	local t = fade.length > 0 and math.min(1, (GetTime() - fade.start) / fade.length) or 1
	fade.set = fade.from + (fade.to - fade.from) * t
	GameTooltip:SetAlpha(fade.set)
	if t >= 1 then
		local done = fade.done
		StopFade()
		if done then done() end
	end
end)

-- The fade in is the tooltip coming up at all, not each new thing in it: the
-- game hides and shows it again for every new thing hovered, so a show within
-- KEEP_UP seconds of a hide carries on from the alpha it had then (sweeping
-- the mouse across buttons doesn't flicker it).
local KEEP_UP = 0.3
local hiddenAt, hiddenAlpha = 0, 0

local function StartFade(kind, from, to, length, done)
	fade = { kind = kind, from = from, to = to, start = GetTime(), length = length, set = from, done = done }
	GameTooltip:SetAlpha(from)
	fader:Show()
end

-- Hovered long enough: the After column's parts. Lines taken out on first
-- hover are filled in again (the game fills the tooltip again where it
-- can, or else a unit's is set again; refilling: our own refill, not a new
-- tooltip), and its fill takes out the After column's; with none taken out
-- yet, they're taken out from what's there.
local function ShowLater(tooltip)
	revealed = true
	UpdateBorder(tooltip)
	if not Cut("Health") then
		for bar in pairs(hiddenBars) do
			bar:Show()
		end
		wipe(hiddenBars) -- (emptied, not a new table each time. 2026-12-03)
	end
	for _, bar in ipairs(bars) do
		HideBar(bar)
	end
	local unit = TooltipUnit(tooltip)
	-- (Not in a fight, nor for a secret unit: the game's refill then reads
	-- secret line colors or unit and errors, blamed on us; securecallfunction
	-- reports it past our pcall. The lines stay as they are.)
	if linesCut and (InCombatLockdown() or UnitSecret(tooltip)) then
		return
	end
	if linesCut then
		linesCut = false
		refilling = true
		if tooltip.RefreshData then
			pcall(tooltip.RefreshData, tooltip)
		elseif unit then
			pcall(tooltip.SetUnit, tooltip, unit)
		end
		refilling = false
		RunPendingCut(tooltip)
	elseif unit or FrameUnit(tooltip) then
		CutLines(tooltip)
	elseif IsWorldObject(tooltip) then
		CutLines(tooltip, true)
	elseif IsItemTooltip(tooltip) then
		CutLines(tooltip, "item")
	end
end

-- Whether showing in full changes anything on this tooltip: lines filled in
-- or taken out, the border or a health bar. A tooltip it leaves as it is
-- (a settings button's tip) isn't faded out and in again for nothing: that
-- looked like the tooltip blinking a few seconds into hovering.
local function RevealChanges(tooltip)
	if linesCut then
		return true
	end
	revealed = true -- (Cut reads the After column)
	local border, health = Cut("Border"), Cut("Health")
	local lines = ((TooltipUnit(tooltip) or FrameUnit(tooltip)) and AnyLineCut())
		or (IsWorldObject(tooltip) and Cut("ObjQuest"))
		or (IsItemTooltip(tooltip) and Cut("Hint"))
	revealed = false
	if lines or (tooltip.NineSlice and border ~= borderHidden) or (not health and next(hiddenBars)) then
		return true
	end
	if health then
		for _, bar in ipairs(bars) do
			if ns.Flag(bar:IsShown()) then
				return true
			end
		end
	end
	return false
end

-- With Fade in/out, the whole tooltip fades out, takes on the After look
-- while it can't be seen (the lines move and the box resizes then), and
-- fades back in: half the fade time each way.
local function Reveal(tooltip)
	if revealed or not ns.Flag(tooltip:IsShown()) or (fade and (fade.kind == "reveal" or fade.kind == "out")) then
		return -- (already on its way, or fading out to hide)
	end
	local time = FadeTime()
	if not time or not RevealChanges(tooltip) then
		ShowLater(tooltip)
		return
	end
	StartFade("reveal", Alpha(tooltip) or 1, 0, time / 2, function()
		if ns.Flag(tooltip:IsShown()) then
			ShowLater(tooltip)
			StartFade("in", 0, 1, time / 2)
		end
	end)
end

-- Whether any part's After column differs from its On first hover one: with
-- none, showing in full changes nothing, so no countdown (a game timer for
-- each new tooltip). Read once per settings change (ns.SettingsGate).
-- 2026-12-03, Tools/inert-plan.md.
local FIRST_KEY, LATER_KEY = {}, {}
for i, part in ipairs(ns.TOOLTIP_PARTS) do
	FIRST_KEY[i], LATER_KEY[i] = "tooltipShow" .. part .. "First", "tooltipShow" .. part .. "Later"
end
local ColumnsDiffer = ns.SettingsGate(function()
	local db = ns.db
	for i = 1, #FIRST_KEY do
		if (not db[FIRST_KEY[i]]) ~= (not db[LATER_KEY[i]]) then return true end
	end
	return false
end)

-- The countdown to showing in full, from each new tooltip or unit.
local fullTimer, countdownTip
-- (One function, not a closure made for each tooltip.)
local function CountdownDone()
	fullTimer = nil
	Reveal(countdownTip)
end
local function StartCountdown(tooltip)
	if fullTimer then
		fullTimer:Cancel()
		fullTimer = nil
	end
	-- (Page switched off: the After column changes nothing, so no countdown.)
	local db = ns.db
	local after = PageOn(db) and db.tooltipFullAfter or 0 -- (Audit 2026-11-25)
	if after > 0 and ColumnsDiffer() then
		countdownTip = tooltip
		fullTimer = C_Timer.NewTimer(after, CountdownDone)
	end
end

-- The slider's No wait for list (Tooltips page): whether this unit's tooltip
-- skips the wait and takes the After column's look as it appears. Quest
-- objective mobs (tooltipNoWaitQuest): a unit you still need for a quest.
local function QuestUnit(unit)
	-- (Questie's too: it knows the mobs that drop a quest's items.)
	-- (Read afresh: asked once per new unit, and a kept no can be stale. 2026-12-03)
	return (ns.IsQuestMob ~= nil and ns.IsQuestMob(unit, true))
		or (ns.QuestieObjectiveMob ~= nil and ns.AddonUp("Questie") and ns.QuestieObjectiveMob(unit))
		or (ns.OneMoreQuestObjectiveMob ~= nil and ns.AddonUp("OneMoreQuest") and ns.OneMoreQuestObjectiveMob(unit))
		or false
end
-- With Visions left out, ns.IsQuestMob is the parts' stand-in, always no
-- (Modules.lua: Quest Vision's plates ask it): every quest mob waited. Root
-- of the user's report 2026-12-09 (q7595: loadVisions false, IsQuestMob no,
-- the tooltip's own line "0/2 Large River Crocolisk Skin" type 8 not
-- completed). Then the tooltip's own lines say: an objective line not done.
-- Asked only when No wait is (a new unit, or its lines changed while waiting).
local function ReadOwnQuestLines(tooltip)
	local data = tooltip.GetTooltipData and tooltip:GetTooltipData()
	local lines = data and not (issecretvalue and issecretvalue(data)) and data.lines
	local kind = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective
	if type(lines) == "table" and kind then
		for _, line in ipairs(lines) do
			local done = line.completed
			if line.type == kind and not (issecretvalue and (issecretvalue(line.type) or issecretvalue(done))) then
				if done == false then return true end
				local text = line.leftText
				if done == nil and type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
					local have, need = text:match("(%d+)%s*/%s*(%d+)")
					if have and tonumber(have) < tonumber(need) then return true end
				end
			end
		end
		return false
	end
	-- (No line kinds: the rows, " - 3/7 Thistle Boar slain" not done.)
	for i = 2, 30 do
		local fs = Left(i)
		if not fs then break end
		local text = fs:GetText()
		if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
			local have, need = text:match("^%s*%-%s*(%d+)%s*/%s*(%d+)")
			if have and tonumber(have) < tonumber(need) then return true end
		end
	end
	return false
end
local NO_UNITS = {} -- (read only: none to ask)
local function OwnQuestLines(tooltip)
	local ok, yes = pcall(ReadOwnQuestLines, tooltip)
	return ok and yes == true
end
-- Whether two unit tokens are the same unit: false when it can't be read.
local function IsUnit(a, b)
	local ok, same = pcall(UnitIsUnit, a, b)
	return ok and not (issecretvalue and issecretvalue(same)) and same == true
end
-- The tokens that may be this tooltip's unit, most sure first. In a fight on
-- WoW Forever the tooltip's own unit reads secret (a mob you hit showed the
-- wait, 2026-11-23): then the unit frame's, else, for a mob in the world, the
-- mouseover token and the target or nameplate that is the same unit (their
-- answers read before the fight are kept by token).
local function CandidateUnits(tooltip)
	local list = {}
	local unit = TooltipUnit(tooltip)
	if unit then
		list[1] = { unit, "tooltip" }
		return list
	end
	unit = FrameUnit(tooltip)
	if unit then
		list[1] = { unit, "frame" }
		return list
	end
	local okExists, exists = pcall(UnitExists, "mouseover")
	if not (okExists and not (issecretvalue and issecretvalue(exists)) and exists) then
		return list
	end
	list[1] = { "mouseover", "mouseover" }
	if IsUnit("mouseover", "target") then
		list[#list + 1] = { "target", "target" }
	end
	local okPlates, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(okPlates and type(plates) == "table" and plates or {}) do
		local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if type(token) == "string" and IsUnit("mouseover", token) then
			list[#list + 1] = { token, "plate" }
			break
		end
	end
	return list
end
-- The last answer, for /cine debug tooltipnowait: { yes, route, tried, at, fight, calls }.
ns.tooltipNoWaitLast = nil
local function SkipsWait(tooltip)
	local db = ns.db
	if not (PageOn(db) and db.tooltipNoWaitQuest) or (db.tooltipFullAfter or 0) <= 0 then -- (Audit 2026-11-25)
		return false
	end
	local tried, yes, route = {}, false, nil
	if ns.ModuleLoaded and not ns.ModuleLoaded("visions") then
		yes = OwnQuestLines(tooltip)
		route = yes and "own lines" or nil
		tried[1] = "own lines (Visions left out)=" .. tostring(yes)
	end
	for _, each in ipairs(yes and NO_UNITS or CandidateUnits(tooltip)) do
		local answer = QuestUnit(each[1])
		tried[#tried + 1] = each[2] .. ":" .. each[1] .. "=" .. tostring(answer)
		if answer then
			yes, route = true, each[2]
			break
		end
	end
	-- (Dev copy: a no for a unit whose tooltip lines say quest mob, or no unit
	-- to ask at all, goes in the log with why: a player saw a quest mob wait
	-- in a fight on WoW Forever, 2026-11-23, and staged runs never did.)
	if not yes and ns.isDev and ns.DescribeQuestMob then
		local units = CandidateUnits(tooltip)
		local said = {}
		for _, each in ipairs(units) do
			local ok, text = pcall(ns.DescribeQuestMob, each[1])
			if ok and type(text) == "string" and text:find("tooltip=true", 1, true) then
				said[#said + 1] = each[1] .. ": " .. text
			end
		end
		if #said > 0 or #units == 0 then
			local okName, name = pcall(function() return Left(1):GetText() end)
			ns.Log("tooltip", ("No wait said no: %s | tried %s | %s | in fight %s"):format(
				okName and not (issecretvalue and issecretvalue(name)) and tostring(name) or "?",
				#tried > 0 and table.concat(tried, " ") or "no unit to ask",
				#said > 0 and table.concat(said, "; ") or "-", tostring(InCombatLockdown())))
		end
	end
	local last = ns.tooltipNoWaitLast
	ns.tooltipNoWaitLast = { yes = yes, route = route, tried = table.concat(tried, " "), at = GetTime(),
		fight = InCombatLockdown(), calls = (last and GetTime() - last.at < 1 and last.calls or 0) + 1 }
	return yes
end
ns.TooltipSkipsWait = SkipsWait -- (/cine debug tooltipnowait asks it too)
-- This tooltip's unit skips the wait (set as the unit is, before the tooltip
-- shows: the show that follows then leaves its After look and starts no countdown).
local noWait = false
-- The line count of the fill No wait was last asked at (OnUnitTooltip).
local askedCount
-- (For /cine debug tooltipnowait: the After look showing, no wait, countdown running.)
function ns.TooltipWaitState()
	return revealed, noWait, fullTimer ~= nil
end

-- A hide followed at once by a show from the same owner is the game setting
-- the tooltip again, not a new one: a unit frame does it every moment while
-- hovered (SetOwner hides it, SetUnit fills it again). That keeps its look
-- (shown in full stays in full, the countdown runs on) instead of starting
-- again, taken out. pendingHide: hidden, not yet known which.
local shownName
local pendingHide, hiddenOwner = false, nil
-- The last hide was the game setting it again (for the show that follows).
local carriedOn = false
local function Owner(tooltip)
	local ok, owner = pcall(tooltip.GetOwner, tooltip)
	return ok and owner or nil
end
local function StartsAgain(tooltip)
	if not pendingHide then
		return false
	end
	pendingHide = false
	local owner = Owner(tooltip)
	carriedOn = owner ~= nil and owner == hiddenOwner and GetTime() - hiddenAt <= KEEP_UP
	if carriedOn then
		return false
	end
	if fullTimer then
		fullTimer:Cancel()
		fullTimer = nil
	end
	revealed, linesCut, shownName, noWait = false, false, nil, false
	-- (Emptied, not a new table for each new tooltip: it made one with the
	-- page off too. 2026-12-03, Tools/inert-plan.md.)
	if next(hiddenBars) ~= nil then wipe(hiddenBars) end
	return true
end

-- The page off with nothing of ours left on the tooltip: every hook returns
-- on its first line (the page's switch read: 3 lookups with it off, the
-- default). It cost a table and a dozen game reads for each tooltip shown.
-- Turned off with something of ours still on it, the hooks carry on as
-- before till it hides, and that's put back then (Rest).
-- 2026-12-03, Tools/inert-plan.md.
local resting = true
local function Idle()
	if PageOn(ns.db) then
		resting = false
		return false
	end
	return resting
end
local function Rest(tooltip)
	if fullTimer then
		fullTimer:Cancel()
		fullTimer = nil
	end
	pendingCut = nil
	revealed, linesCut, unitLinesCut, shownName, noWait = false, false, false, nil, false
	UpdateBorder(tooltip) -- (the border back, as the next show did)
	if next(hiddenBars) ~= nil then wipe(hiddenBars) end
	resting = true
end

-- A new unit in the tooltip (its name changed) starts again, taken out.
local function OnUnitTooltip(tooltip)
	if tooltip ~= GameTooltip or Idle() then
		return
	end
	StartsAgain(tooltip)
	local name = Left(1) and Left(1):GetText()
	local okCount, count = pcall(tooltip.NumLines, tooltip)
	count = okCount and type(count) == "number" and count or nil
	local newUnit = not refilling and not Same(name, shownName)
	-- (Same name, still waiting, and its lines changed: asked again. The name
	-- stood for the unit, so a no from its first fill held the whole wait: a
	-- quest mob hovered right after a corpse or another mob of its name, or
	-- filled before its quest lines came. User 2026-12-09, "Lashtail Raptor".)
	local askAgain = not newUnit and not refilling and not revealed and not noWait
		and fullTimer ~= nil and count ~= askedCount
	if newUnit or askAgain then
		askedCount = count
		local skip = SkipsWait(tooltip)
		if newUnit then
			shownName = name
			if fade and fade.kind == "reveal" then
				StopFade(true) -- (a new unit: its own first look)
			end
		elseif skip and ns.isDev then
			ns.Log("tooltip", ("No wait yes on a later fill: %s | %s lines | tried %s"):format(
				tostring(name), tostring(count), tostring(ns.tooltipNoWaitLast and ns.tooltipNoWaitLast.tried)))
		end
		-- (One on the No wait for list: the After look from the start, no countdown.)
		if skip and not newUnit then
			-- (A later fill saying yes: the After look as the countdown's end
			-- gives it, faded with Fade in/out on. Set at once, it snapped in
			-- unfaded: the checkup 2026-12-09.)
			noWait = true
			if fullTimer then
				fullTimer:Cancel()
				fullTimer = nil
			end
			-- (Faded only: with Fade in/out off, Reveal shows it in full now,
			-- refilling a tooltip cut before (linesCut) inside the game's own
			-- fill, every addon's post-call run again. The game just filled
			-- it: the After column's cut below is all it needs. Audit 2026-12-09.)
			if FadeTime() then
				Reveal(tooltip)
			end
			-- (Not on its way (hidden for the moment, the game setting it
			-- again, or Fade in/out off): the After look now; the countdown's gone.)
			if not revealed and not (fade and fade.kind == "reveal") then
				revealed = true
				UpdateBorder(tooltip)
			end
		elseif newUnit or skip then
			noWait = skip
			if revealed ~= skip then
				revealed = skip
				UpdateBorder(tooltip)
			end
			if skip then
				if fullTimer then
					fullTimer:Cancel()
					fullTimer = nil
				end
			else
				StartCountdown(tooltip)
			end
		end
	end
	for _, bar in ipairs(bars) do
		HideBar(bar)
	end
	unitFillCount = count
	if AnyLineCut() then
		CutWhenShown(tooltip, "unit")
	end
end

-- An object in the world (a quest's rune, chest or herb): its quest lines.
-- World tooltips have no unit and are owned by UIParent or the world.
local function OnObjectTooltip(tooltip)
	if tooltip == GameTooltip and Cut("ObjQuest") and IsWorldObject(tooltip) then
		CutWhenShown(tooltip, true)
	end
end

-- An item: its green click hints ("<Right Click to Read>"), by the Hint row.
local function OnItemTooltip(tooltip)
	if tooltip == GameTooltip and Cut("Hint") and IsItemTooltip(tooltip) then
		CutWhenShown(tooltip, "item")
	end
end

-- Fades the tooltip out and then runs done (Effects.lua's hide). False with
-- fading off: the caller hides it now.
function ns.TooltipFadeOut(done)
	local time = FadeTime()
	if not time then
		return false
	end
	if not (fade and fade.kind == "out") then
		StartFade("out", Alpha(GameTooltip) or 1, 0, time, done)
	end
	return true
end

-- A fade out that's no longer wanted (the mouse moved): the tooltip back.
function ns.TooltipFadeCancel()
	if fade and fade.kind == "out" then
		StopFade(true)
	end
end

-- /cine debug tooltipparts: the next tooltip's shown parts (name, kind,
-- size, where) and its lines' text, printed a moment after it shows.
-- (Armed a moment after the command, so the tooltip already under the mouse,
-- a mob's in the world, isn't the one read: there's time to move onto the
-- frame wanted. A player's reading caught the wrong one, WoW Forever 2026-11-16.)
local listParts = false

-- A test step's prompt in big letters mid-screen as well as in chat, for
-- when chat is hidden (a profile that fades it): on WorldFrame, so a
-- hidden UI doesn't take it too. Gone after a few seconds.
local promptFrame
-- Where the words sit: 20% down, but below any of the game's popups that are
-- up (not over its buttons: a test asking to click one hid it, the user,
-- 2026-11-23) and below the test kit's box and the big buttons under it (the
-- SOLO banner covered Reload, the user, 2026-12-16). Points are set only when
-- the spot changed.
function ns.TestPromptPlace()
	local frame = promptFrame
	if not (frame and frame.text) then return end
	local y = -frame:GetHeight() * 0.2
	local scale, top = frame:GetEffectiveScale(), frame:GetTop()
	for i = 1, (_G.STATICPOPUP_NUMDIALOGS or 4) do
		local popup = _G["StaticPopup" .. i]
		local bottom = popup and popup:IsShown() and popup:GetBottom()
		if bottom and top and scale > 0 then
			y = math.min(y, bottom * popup:GetEffectiveScale() / scale - top - 40)
		end
	end
	local kitBottom = ns.TestStackBottom and ns.TestStackBottom()
	if kitBottom and top and scale > 0 then
		y = math.min(y, kitBottom / scale - top - 24)
	end
	y = math.floor(y + 0.5)
	if frame.placedY == y then return end
	frame.placedY = y
	frame.text:ClearAllPoints()
	frame.text:SetPoint("TOP", frame, "TOP", 0, y)
end
-- onClick (optional): the banner is a button; a click runs it and hides the
-- banner (the SOLO notice: click to bring the other addons back).
function ns.TestPrompt(msg, seconds, onClick)
	-- (A test with on-screen steps never gets the Ctrl+C copy window over the
	-- game: its lines are in chat and the log. The user's rule, 2026-11-19.)
	ns.debugNoCopyWindow = true
	ns.Print(msg)
	pcall(function()
		if not promptFrame then
			promptFrame = CreateFrame("Frame", nil, WorldFrame)
			promptFrame:SetFrameStrata("TOOLTIP")
			promptFrame:SetAllPoints(WorldFrame)
			promptFrame.text = promptFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
			promptFrame.text:SetPoint("TOP", promptFrame, "TOP", 0, -WorldFrame:GetHeight() * 0.2)
			promptFrame.text:SetWidth(WorldFrame:GetWidth() * 0.6)
			-- (On a dark panel with a gold edge, as the test kit's box: bare, it
			-- couldn't be read over rough ground, the user, 2026-11-21.)
			local edge = promptFrame:CreateTexture(nil, "BACKGROUND", nil, -1)
			edge:SetPoint("TOPLEFT", promptFrame.text, "TOPLEFT", -19, 15)
			edge:SetPoint("BOTTOMRIGHT", promptFrame.text, "BOTTOMRIGHT", 19, -15)
			edge:SetColorTexture(1, 0.82, 0, 1)
			local fill = promptFrame:CreateTexture(nil, "BACKGROUND", nil, 0)
			fill:SetPoint("TOPLEFT", promptFrame.text, "TOPLEFT", -16, 12)
			fill:SetPoint("BOTTOMRIGHT", promptFrame.text, "BOTTOMRIGHT", 16, -12)
			fill:SetColorTexture(0, 0, 0, 0.92)
			promptFrame.panel = fill
			ns.testPromptFrame = promptFrame -- (the test kit's shots keep it out)
		end
		-- (Over windows too: WorldFrame's children draw under the whole UI, so
		-- the settings window hid a step's words, 2026-11-22. On UIParent while
		-- it's shown, WorldFrame only while the UI is hidden; same size on both.)
		local parent = (UIParent and UIParent:IsShown()) and UIParent or WorldFrame
		if promptFrame:GetParent() ~= parent then
			promptFrame:SetParent(parent)
			if promptFrame.SetIgnoreParentScale then promptFrame:SetIgnoreParentScale(true) end
			promptFrame:SetFrameStrata("TOOLTIP")
		end
		promptFrame.text:SetText(msg)
		-- (One click-catcher over the panel, made on first use; shown only while
		-- a click was asked for, so a plain banner never blocks the game.)
		if onClick and not promptFrame.click then
			local click = CreateFrame("Button", nil, promptFrame)
			click:SetPoint("TOPLEFT", promptFrame.text, "TOPLEFT", -19, 15)
			click:SetPoint("BOTTOMRIGHT", promptFrame.text, "BOTTOMRIGHT", 19, -15)
			click:SetFrameLevel(promptFrame:GetFrameLevel() + 5)
			local glow = click:CreateTexture(nil, "HIGHLIGHT")
			glow:SetAllPoints()
			glow:SetColorTexture(1, 0.82, 0, 0.18)
			click:SetScript("OnClick", function(self)
				local fn = self.fn
				self.fn = nil
				self:Hide()
				promptFrame:Hide()
				if fn then fn() end
			end)
			promptFrame.click = click
		end
		if promptFrame.click then
			promptFrame.click.fn = onClick
			promptFrame.click:SetShown(onClick ~= nil)
		end
		ns.TestPromptPlace()
		promptFrame:Show()
		if not promptFrame.placeTick then
			-- (Re-placed 4 a second while it's up: the test's box and Reload can come
			-- after it, and it must stay under them. Nothing runs while it's hidden.)
			promptFrame.placeTick = 0
			promptFrame:SetScript("OnUpdate", function(self, dt)
				self.placeTick = self.placeTick + dt
				if self.placeTick < 0.25 then return end
				self.placeTick = 0
				ns.TestPromptPlace()
			end)
		end
		local shown = msg
		C_Timer.After(seconds or 4, function()
			if promptFrame.text:GetText() == shown then
				promptFrame:Hide()
			end
		end)
	end)
end

function ns.TooltipPartsDebug()
	listParts = false
	ns.TestPrompt("Tooltip test: in 2 seconds, mouse over the thing to check", 2)
	C_Timer.After(2, function()
		listParts = true
		ns.tooltipWatchCuts = true
		ns.TestPrompt("Mouse over it now, and keep still till this says done", 30)
	end)
end

-- A value as text for the log: a secret one as "secret". (One secret piece
-- made the whole printed line secret, and the log keeps only "secret" for
-- it: a player's reading had none of its lines, WoW Forever 2026-11-16.)
local function Shown(value)
	if issecretvalue and issecretvalue(value) then
		return "secret"
	end
	return tostring(value)
end

-- Each piece read on its own, so one restricted call doesn't lose the rest.
local function Try(f)
	local ok, value = pcall(f)
	return ok and Shown(value) or "?"
end

-- A whole number read on its own (a secret one: "secret").
local function Num0(f)
	return Try(function()
		local value = f()
		if issecretvalue and issecretvalue(value) then
			return value
		end
		return ("%.0f"):format(value)
	end)
end

-- The frame under the mouse.
local MouseFocus = ns.MouseFocus

local function Describe(part)
	return ("%s (%s) %s at %s, %s"):format(
		Try(function() return part:GetDebugName() end),
		Try(function() return part:GetObjectType() end),
		Try(function() return ("%.0fx%.0f"):format(part:GetSize()) end),
		Try(function()
			local point, relativeTo, _, x, y = part:GetPoint(1)
			return ("%s of %s %.0f,%.0f"):format(point, relativeTo and relativeTo:GetDebugName() or "-", x, y)
		end),
		Try(function() return part.GetAtlas and part:GetAtlas() or part.GetTexture and part:GetTexture() end))
end

-- Each line's text and where its row sits (secret: "?"): its anchor, indent
-- and wrap stay with the row, not the text, when CutLines moves texts up.
local function ListLines(tooltip, title)
	ns.Print(title)
	pcall(function()
		for i = 1, tooltip:NumLines() do
			local fs = Left(i)
			local text = fs and fs:GetText()
			local plain = type(text) == "string" and not (issecretvalue and issecretvalue(text))
			local okColor, color = pcall(function()
				local r, g, b = fs:GetTextColor()
				local parts = {}
				for _, c in ipairs({ r, g, b }) do
					parts[#parts + 1] = (issecretvalue and issecretvalue(c)) and "secret" or ("%.2f"):format(c)
				end
				return table.concat(parts, " ")
			end)
			-- (A number read and formatted at once: a secret one stays "secret".)
			local function Num(f)
				return Try(function()
					local value = f()
					if issecretvalue and issecretvalue(value) then
						return value
					end
					return ("%.1f"):format(value)
				end)
			end
			local right = Right(i)
			local place = ("%s of %s x %s y %s (%s points) | left %s | shown %s wrap %s justify %s | w %s text w %s"
				.. " h %s text h %s rows %s | right shown %s"):format(
				Try(function() return (fs:GetPoint(1)) end),
				Try(function() return select(2, fs:GetPoint(1)):GetDebugName() end),
				Num(function() return (select(4, fs:GetPoint(1))) end),
				Num(function() return (select(5, fs:GetPoint(1))) end),
				Try(function() return fs:GetNumPoints() end), -- dont-ok: points-count-secret (debug readout: Try shows a secret as "secret")
				Num(function() return fs:GetLeft() - tooltip:GetLeft() end),
				Try(function() return ns.Flag(fs:IsShown()) end), Try(function() return fs:CanWordWrap() end),
				Try(function() return fs:GetJustifyH() end),
				Num(function() return fs:GetWidth() end),
				Num(function() return fs:GetStringWidth() end),
				Num(function() return fs:GetHeight() end),
				Num(function() return fs:GetStringHeight() end),
				Try(function() return fs:GetNumLines() end),
				Try(function() return right and ns.Flag(right:IsShown()) end))
			ns.Print(("Line %d: %s (color %s%s) %s"):format(i,
				plain and ("%q"):format(text) or (Unreadable(fs) and "secret" or "?"),
				okColor and color or "?", IsHintColor(fs) and ", hint green" or "", place))
		end
		ns.Print(("Lines cut %s (a unit's %s) | tooltip w %s h %s"):format(tostring(linesCut),
			tostring(unitLinesCut), Num0(function() return tooltip:GetWidth() end),
			Num0(function() return tooltip:GetHeight() end)))
		-- Who the tooltip belongs to: a unit frame (TargetFrame, unit target)
		-- or something else (another addon moving tooltips may own it instead).
		ns.Print(("Owner %s (its unit %s) | under the mouse %s (its unit %s)"):format(
			Try(function() return tooltip:GetOwner():GetDebugName() end),
			Try(function() return tooltip:GetOwner().unit end),
			Try(function() return MouseFocus():GetDebugName() end),
			Try(function() return MouseFocus().unit end)))
	end)
end

local function ListParts(tooltip)
	local function Walk(frame, depth)
		for _, region in ipairs({ frame:GetRegions() }) do
			if ns.Flag(region:IsShown()) and region:GetObjectType() ~= "FontString" then
				ns.Print(("%s%s"):format(("  "):rep(depth), Describe(region)))
			end
		end
		for _, child in ipairs({ frame:GetChildren() }) do
			if ns.Flag(child:IsShown()) then
				ns.Print(("%s%s"):format(("  "):rep(depth), Describe(child)))
				if depth < 2 then
					Walk(child, depth + 1)
				end
			end
		end
	end
	pcall(Walk, tooltip, 0)
	-- Then each line's text, for a line the parts grid misses.
	ListLines(tooltip, "Lines as shown:")
	-- And once more with the tooltip filled again and nothing moved: the rows
	-- as the game and other addons (Questie) lay them out, to compare. (Not in
	-- a fight, nor for a secret unit: the game's refill errors then.)
	if tooltip.RefreshData and not InCombatLockdown() and not UnitSecret(tooltip) then
		leaveLines, refilling = true, true
		pcall(tooltip.RefreshData, tooltip)
		refilling = false
		C_Timer.After(0.2, function()
			ListLines(tooltip, "Lines filled again, nothing moved:")
			leaveLines = false
			ns.Print("Done.")
		end)
	else
		ns.Print("Done (no second reading: in a fight, or the tooltip can't be filled again).")
	end
	-- And what the hint's taking out goes by: the unit, the frame's, the data kind.
	pcall(function()
		local okData, kind = pcall(function()
			local data = tooltip.GetTooltipData and tooltip:GetTooltipData()
			if issecretvalue and (issecretvalue(data) or (data and issecretvalue(data.type))) then
				return "secret"
			end
			return data and tostring(data.type) or "none"
		end)
		ns.Print(("Unit %s | frame's unit %s | data kind %s | secret unit %s | hint cut %s"):format(
			tostring(TooltipUnit(tooltip)), tostring(FrameUnit(tooltip)), okData and kind or "error",
			tostring(UnitSecret(tooltip)), tostring(Cut("Hint"))))
	end)
	-- And the No wait for list: its setting, what it goes by, and where the wait stands.
	pcall(function()
		local db = ns.db or {}
		local unit = TooltipUnit(tooltip)
		ns.Print(("No wait: quest mobs ticked %s | page on %s | after %s sec | quest mob %s (mouseover %s) | skips %s"
			.. " | showing After look %s | countdown running %s | in fight %s"):format(
			tostring(db.tooltipNoWaitQuest), tostring(db.enabled and db.handleTooltips), tostring(db.tooltipFullAfter),
			tostring(unit and ns.IsQuestMob and ns.IsQuestMob(unit)),
			tostring(ns.IsQuestMob and ns.IsQuestMob("mouseover")), tostring(SkipsWait(tooltip)),
			tostring(revealed) .. " (no wait " .. tostring(noWait) .. ")", tostring(fullTimer ~= nil),
			tostring(InCombatLockdown())))
		if unit and ns.DescribeQuestMob then
			ns.Print(("  %s | Questie objective mob=%s"):format(ns.DescribeQuestMob(unit),
				tostring(ns.QuestieObjectiveMob and ns.QuestieObjectiveMob(unit))))
		end
	end)
	-- And how it changes over the next 4 seconds (the game's refills, the
	-- After reveal): its height and which rows show, with two screenshots.
	-- (A gap at the bottom of an enemy target's tooltip in a dungeon came
	-- after the first reading, which was the right size: WoW Forever 2026-11-18.)
	local start = GetTime()
	for step = 1, 16 do
		C_Timer.After(step * 0.25, function()
			pcall(function()
				local rows = {}
				for i = 1, tooltip:NumLines() do
					rows[#rows + 1] = Try(function() return ns.Flag(Left(i):IsShown()) and "y" or "n" end)
				end
				ns.Print(("Watch +%.2fs: shown %s | owner %s | h %s w %s | lines %s [%s] | cut %s (a unit's %s)"
					.. " | After look %s | countdown %s"):format(GetTime() - start,
					Try(function() return ns.Flag(tooltip:IsShown()) end),
					Try(function() return tooltip:GetOwner():GetDebugName() end),
					Num0(function() return tooltip:GetHeight() end), Num0(function() return tooltip:GetWidth() end),
					Try(function() return tooltip:NumLines() end), table.concat(rows, " "),
					tostring(linesCut), tostring(unitLinesCut), tostring(revealed), tostring(fullTimer ~= nil)))
			end)
			if step == 2 or step == 12 then
				pcall(Screenshot)
				ns.Print(("Watch: screenshot at +%.2fs"):format(GetTime() - start))
			end
			if step == 16 then
				ns.tooltipWatchCuts = nil
				ns.TestPrompt("Tooltip test done: /reload and say check log", 6)
			end
		end)
	end
end

function ns.HookTooltipParts()
	-- Unit lines (and objects'): after every fill (refreshes too) where the
	-- client says so, else as the tooltip's set or shows.
	local processor = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum
		and Enum.TooltipDataType
	if processor then
		deferCuts = true
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnUnitTooltip)
		TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes or "ALL", function(tooltip, data)
			if Idle() then return end
			if not (data and data.type == Enum.TooltipDataType.Unit) then
				if tooltip == GameTooltip then
					pendingCut = nil -- (filled with something else since)
				end
				OnObjectTooltip(tooltip)
				OnItemTooltip(tooltip)
			end
		end)
	elseif GameTooltip:HasScript("OnTooltipSetUnit") then
		-- (Classic: the game fills a mouseover unit's tooltip itself, past the
		-- Lua SetUnit, so only this script hears it.)
		ns.TimedHookScript("UI/TooltipParts.lua", GameTooltip, "OnTooltipSetUnit", OnUnitTooltip)
	else
		hooksecurefunc(GameTooltip, "SetUnit", OnUnitTooltip)
	end
	-- Lines the game adds after a unit's tooltip is filled (a unit frame's
	-- right-click hint, a PvP line): taken out as it shows the tooltip again
	-- to fit them. A tooltip
	-- already cut counts too, with no readable unit (a mob in a fight on
	-- Forever): lines added under our emptied last line (Questie's quest
	-- lines) sat under a blank gap until this pass took it out.
	hooksecurefunc(GameTooltip, "Show", function(tooltip)
		if Idle() or cutting or RunPendingCut(tooltip) or refilling or not AnyLineCut()
			or not ((linesCut and unitLinesCut) or TooltipUnit(tooltip) or FrameUnit(tooltip)) then
			return
		end
		cutting = true
		pcall(CutLines, tooltip)
		cutting = false
	end)
	ns.TimedHookScript("UI/TooltipParts.lua", GameTooltip, "OnShow", function(tooltip)
		if refilling or (Idle() and not listParts) then
			return
		end
		-- (A unit's lines are cut before it shows: linesCut stays as it is.
		-- The game setting it again keeps its look and countdown.)
		StartsAgain(tooltip)
		local again = not carriedOn
		carriedOn = false
		if again and not noWait then
			revealed = false
			StartCountdown(tooltip)
		end
		UpdateBorder(tooltip)
		if FadeTime() and tooltip == GameTooltip then
			local from = GetTime() - hiddenAt <= KEEP_UP and hiddenAlpha or 0
			StartFade("in", from, 1, FadeTime() * (1 - from))
		elseif fade then
			StopFade(true)
		end
		if not processor then
			OnObjectTooltip(tooltip)
			OnItemTooltip(tooltip)
		end
		if listParts then
			listParts = false
			C_Timer.After(0.3, function() ListParts(tooltip) end)
		end
	end)
	ns.TimedHookScript("UI/TooltipParts.lua", GameTooltip, "OnHide", function(tooltip)
		-- (Cleared on the next show, unless that's the game setting it again.
		-- A countdown that ends while it's hidden reveals nothing.)
		if Idle() then return end
		pendingHide, hiddenOwner = true, Owner(tooltip)
		pendingCut = nil
		hiddenAt, hiddenAlpha = GetTime(), Alpha(GameTooltip) or (fade and fade.set) or 1
		StopFade(true)
		FreeRows()
		unitFillCount = nil
		-- (The page off since it showed: what's ours put back, then at rest.)
		if not PageOn(ns.db) then Rest(tooltip) end
	end)
	-- (And as it's emptied for its next lines, without hiding in between.)
	if GameTooltip:HasScript("OnTooltipCleared") then
		ns.TimedHookScript("UI/TooltipParts.lua", GameTooltip, "OnTooltipCleared", function()
			if Idle() then return end
			FreeRows()
			unitFillCount = nil -- (the next unit fill sets it)
		end)
	end
	-- The health bar hides each time it shows.
	for _, bar in ipairs({ GameTooltipStatusBar or false, GameTooltip.StatusBar or false }) do
		if bar and bar ~= bars[1] then
			bars[#bars + 1] = bar
			ns.TimedHookScript("UI/TooltipParts.lua", bar, "OnShow", HideBar)
		end
	end
end
