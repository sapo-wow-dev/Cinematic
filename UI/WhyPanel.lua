-- Why Is It Hidden? (/cine why, and the Help hub's page): the rows behind it. Every frame Cinematic fades, its cameras,
-- cards and other features, each with whether it's up and why; what came and went lately; the reports to send us; and the
-- window and the page themselves. What's drawn in them is UI/WhyList.lua's, the reasons Inspect's (ns.why.Explain).
-- Cost: gathered twice a second while the list is up, and nothing runs while it's out of sight.

local _, ns = ...
local CreateFrame = ns.TimedFile("UI/WhyPanel.lua")
local L = ns.L
local why = ns.why

local WIDTH, HEIGHT = 480, 650 -- (the window)
local PINK = "|cfff2a3a3"
local STATUS_WORD = { on = "ON NOW", ready = "READY", held = "HELD", off = "OFF" }
-- The HUD page's sections, in its order, then the rest.
local SECTIONS = {
	{ "units", "Unit frames" }, { "prd", "Personal Resource Display" }, { "bars", "Action bars" },
	{ "combat", "Timers" }, { "cdm", "Cooldown Manager" }, { "swingtimer", "Swing timer" }, { "rangehint", "Range hint" },
	{ "buffs", "Buffs and debuffs" }, { "chat", "Chat window" }, { "quests", "Objective tracker" },
	{ "interface", "Info and menus" }, { "minimap", "Minimap" }, { "party", "Party frames (not raid-style)" },
	{ "raid", "Raid frames" }, { "rsparty", "Party frames (raid-style)" }, { "gamepad", "Gamepad" },
	{ "overhead", "Nameplates and chat bubbles" },
	{ "addons", "Other addons' frames" }, { "other", "Everything else" },
}
local SECTION_ORDER, SECTION_LABEL = {}, {}
local SECTION_OF = { playercast = "units", highlight = "units" } -- (pages with a section of another's)
for i, section in ipairs(SECTIONS) do
	SECTION_ORDER[section[1]], SECTION_LABEL[section[1]] = i, section[2]
end
local providers = {} -- { id, label, hint, fn }, in the order they came
-- A tab of its own: fn() gives its sections, in order, each { label, rows },
-- a row { key, title, status ("on", "ready", "held", "off" or "idle"), label
-- (its status in words, if not the status's own), reasons ({ state ("on",
-- "block" or "off"), text, page, setting }), settingsPage, right (a few
-- words at its right), parts (rows under it while it's open) }. hint: the
-- line under the list while it's up. into: "interface" puts its sections at
-- the end of the Interface rows instead of rows of its own.
function ns.WhyProvider(id, label, hint, fn, into)
	for i = #providers, 1, -1 do
		if providers[i].id == id then table.remove(providers, i) end
	end
	providers[#providers + 1] = { id = id, label = label, hint = hint, fn = fn, into = into }
end
-- Every tab's provider, for the offline checks (ns.WhyCoverage). (Don't change it.)
function ns.WhyProviders()
	return providers
end
local function Tabs()
	local list = { { id = "interface", label = "Interface" } }
	for _, provider in ipairs(providers) do
		if not provider.into then list[#list + 1] = provider end
	end
	list[#list + 1] = { id = "recent", label = "Recent" }
	return list
end

-- Recent: what came and went (a card shown or skipped, a camera starting),
-- each with why, the newest first when listed. kind: "card" or "camera"; key:
-- what it's about ("card:zone"); title, outcome ("shown", "skipped"...),
-- status (as a row's), text (why), page (its settings).
local MOMENTS_MAX = 80
local moments = {}
local MOMENT_MERGE = 30 -- (seconds the newest line takes a repeat of itself)
function ns.WhyMoment(kind, key, title, outcome, status, text, page)
	-- (The same again as the newest line, soon after (a trigger's cooldown
	-- text changes each second): that line gets its text and time, so the
	-- list isn't filled by one thing.)
	local last, now = moments[#moments], GetTime()
	outcome = tostring(outcome or "")
	if last and last.key == key and last.outcome == outcome and now - last.at < MOMENT_MERGE then
		last.text, last.status, last.at = text and tostring(text) or nil, status or "idle", now
		last.clock = date and date("%H:%M:%S") or ""
		return
	end
	moments[#moments + 1] = { kind = kind, key = key, title = tostring(title or "?"), outcome = tostring(outcome or ""),
		status = status or "idle", text = text and tostring(text) or nil, page = page, at = GetTime(),
		clock = date and date("%H:%M:%S") or "" }
	if #moments > MOMENTS_MAX then table.remove(moments, 1) end
end
-- The newest about key, or nil (a Cards row's "Last: ...").
function ns.WhyLastMoment(key)
	for i = #moments, 1, -1 do
		if moments[i].key == key then return moments[i] end
	end
end
-- "12 sec ago", "3 min ago".
local function Ago(at)
	local seconds = math.max(0, GetTime() - at)
	if seconds < 60 then return L["%d sec ago"]:format(seconds) end
	if seconds < 3600 then return L["%d min ago"]:format(seconds / 60) end
	return L["%d hr ago"]:format(seconds / 3600)
end
ns.WhyAgo = Ago
-- The HUD rows that are unit frames, whose parts open under them there.
local UNIT_FRAME = { player = "PlayerFrame", petframe = "PetFrame", target = "TargetFrame", tot = "TargetFrameToT",
	focus = "FocusFrame", focustot = "FocusFrameToT" }
-- The rows that are parts of another row's frames, listed under it: by section, and the minimap's.
local PART_PARENT = { chat = "chat", raid = "raidplayers", party = "party", rsparty = "rspartyplayers" }

local window
local windowView -- (the window's list, for ns.WhyWindowTab)

-- The page's switch, on everywhere to start with. Off: the page, the window
-- and Inspect are put away, and nothing of theirs runs.
ns.DEFAULTS.whyPage = true
local function PageOn()
	return not (ns.db and ns.db.whyPage == false)
end
ns.WhyPageOn = PageOn
local function SayOff()
	ns.Print(L["Why Is It Hidden? is off. Turn it on in the settings, under Help > Why Is It Hidden?"])
end

-- A row's place in the list: its section, and where it comes on the Game
-- Frames page; then the row it's a part of, if it's one.
local rowPlace
local function RowPlace(key)
	if not rowPlace then
		rowPlace = {}
		for i, item in ipairs(ns.COMBAT_SHOW) do
			local parent = (item.part and PART_PARENT[item.page])
				or (type(item.key) == "string" and item.key:find("^minimap.") and "minimap") or nil
			local page = SECTION_OF[item.page] or item.page
			rowPlace[item.key] = { section = SECTION_ORDER[page] and page or nil, at = i, parent = parent }
		end
	end
	local place = rowPlace[key]
	local section = place and place.section
	if not section then
		section = type(key) == "string" and (key:find("^addon:") or key:find("^extra:")) and "addons" or "other"
	end
	return section, place and place.at or 1000, place and place.parent or nil
end
ns.WhyRowParent = function(key) return (select(3, RowPlace(key))) end -- (Inspect's card: UI/Why.lua)

local function StatusText(status, label)
	if label or STATUS_WORD[status] then
		return tostring(label or L[STATUS_WORD[status]]):upper()
	end
	if status == "idle" then return L["NOT ON SCREEN"] end
	if status == "unknown" or status == nil then return L["CAN'T TELL"] end
	return why.StatusText(status)
end

-- Text as it reads, without the game's color codes (for the report and the search).
local function Bare(text)
	return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("||", "|"))
end

-- What you're doing right now, in words: what the ticks and rules go by.
local function NowWords()
	local words = {}
	local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	words[#words + 1] = fighting and L["in combat"] or (ns.InCalm() and L["just out of combat (Calm Timer)"])
		or L["out of combat"]
	if ns.HasTarget() then
		local enemy = ns.IsEnemyUnit("target") and not ns.Flag(UnitIsDeadOrGhost("target"))
		words[#words + 1] = enemy and L["targeting an enemy"] or L["targeting a friend"]
	else
		words[#words + 1] = L["no target"]
	end
	local place = ns.GetPlaceType()
	words[#words + 1] = (place == "city" and L["in a city"]) or (place == "dungeon" and L["in a dungeon"])
		or (place == "raid" and L["in a raid"]) or (place == "pvp" and L["in a battleground or arena"])
		or (place == "inn" and L["at an inn"]) or L["in the open world"]
	if ns.InGroup() then
		words[#words + 1] = ns.InRaid() and L["in a raid group"] or L["in a party"]
	end
	if IsMounted and ns.Flag(IsMounted()) then words[#words + 1] = L["mounted"] end
	return table.concat(words, ", ")
end
ns.WhyNowWords = NowWords -- (the settings landing page's CineMode banner too)

-- The line under a row's name: the first reason doing it now, else the first.
local function MainReason(reasons)
	for _, reason in ipairs(reasons) do
		if reason.state ~= "off" then return reason end
	end
	return reasons[1]
end

local function Kind(status)
	return ((status == "shown" or status == "partly" or status == "game") and "shown")
		or (status == "hidden" and "hidden") or nil
end

-- A unit frame's part as a row under its frame's: what the HUD
-- page's row for it says now (info: one of ns.UnitPartsWhy's).
local partLabels
local function UnitPartItem(parent, info, at)
	if not partLabels then
		partLabels = {}
		for _, each in ipairs(ns.UnitPartLabels and ns.UnitPartLabels() or {}) do partLabels[each[1]] = each[2] end
	end
	local page, rowId = why.FramePage(parent.key), "row:" .. tostring(info.key)
	local reasons, status = {}, "shown"
	local function Add(state, text, where, setting)
		reasons[#reasons + 1] = { state = state, text = text, page = where,
			setting = setting or where == page and rowId or nil }
	end
	if info.over == "hide" then
		status = "hidden"
		Add("block", L["The Style hub's Overrides tab hides it, whatever its row says"], "Style Overrides")
	elseif info.over then
		Add("on", L["The Style hub's Overrides tab keeps it shown, whatever its row says"], "Style Overrides")
	elseif info.pageOff then
		Add("on", L["The Unit Frames page is off, so every part shows as the game has it"], page, "showInUnits")
	else
		status = (info.hidden or info.held) and "hidden" or "shown"
		if info.held then
			Add("block", L["Its frame is up only for the mouse or a Hover group, and this part is left out of that"],
				"Mouseover groups")
		end
		-- (Its row's ticks or rule: Always is the part's own setting, and In combat counts in any fight.)
		local columns = {}
		why.Columns(info.key, columns, ns.db[info.key] ~= false, true, page)
		for _, reason in ipairs(columns) do
			if reason.state ~= "off" then reasons[#reasons + 1] = reason end
		end
		if status == "hidden" and #reasons == 0 then
			Add("block", L["Always is unticked on its row, and nothing else ticked there applies right now"], page)
		end
		for _, reason in ipairs(columns) do
			if reason.state == "off" then reasons[#reasons + 1] = reason end
		end
		if info.same then
			Add("off", L["It goes by the Target's rows (Same as target is ticked)"], page)
		end
	end
	-- (With its frame hidden or away, so is it, whatever its own row says.)
	if parent.status == "hidden" then
		status = "hidden"
		table.insert(reasons, 1, { state = "block", text = L["Its frame is hidden, so all of it is"] })
	elseif parent.status == "idle" then
		status = "idle"
		table.insert(reasons, 1, { state = "on", text = L["Its frame isn't on screen right now"] })
	end
	return { key = "part:" .. tostring(parent.key) .. ":" .. info.part, parent = parent, entry = parent.entry,
		title = partLabels[info.part] or info.part, status = status, kind = Kind(status), reasons = reasons,
		main = MainReason(reasons), section = parent.section, sectionLabel = parent.sectionLabel, at = at,
		settingsPage = page, rowId = rowId }
end

-- Whether a row passes the filter chip (All, Showing, Hidden...).
local function PassesFilter(item, filter)
	if item.filters then return filter == "all" or item.filters[filter] and true or false end
	return filter == "all" or (filter == "addons" and (item.section == "addons" or item.addons ~= nil))
		or (filter == "problems" and item.addons ~= nil) or filter == item.kind
end
-- What players call a row, by its key: the search finds it by these as well as
-- by its name. English only (a word in your own language finds the row by its
-- name). Lowercase; one string per row, so a search is one plain find.
local ALIASES = {
	player = "health bar|health|hp|my frame|portrait|unit frame|mana",
	petframe = "pet|pet health|hunter pet|warlock pet",
	totemtimers = "totems|shaman",
	prd = "personal resource|resource bar|health bar|hp",
	prdpower = "personal resource|resource bar|energy|rage|mana|combo points",
	prdmana = "mana",
	target = "enemy health|enemy frame|target health|boss health|health bar|unit frame",
	tot = "target's target|target target",
	focus = "focus target|focus frame",
	focustot = "focus's target",
	targetcircle = "selection circle|ring under target",
	selfhighlight = "circle under me|outline|my outline",
	party = "group|party members|teammates",
	raidplayers = "raid frames|group frames|party frames|healer frames",
	raidmanager = "raid frames|raid manager",
	minimap = "map|radar|mini map|coordinates|zone text",
	minimapcoords = "coordinates|coords|map position",
	minimapclock = "time|clock",
	minimapmail = "mail|mailbox|new mail",
	minimapzone = "zone name|location",
	minimaptracking = "tracking|find herbs|find minerals",
	minimapcalendar = "calendar|events",
	quests = "quest|quests|objectives|quest log|tracker|quest tracker|objective tracker",
	waypoint = "waypoint|quest arrow|arrow",
	buffs = "auras|debuffs|status effects|buff bar|debuff bar",
	swing = "auto attack|melee timer|swing",
	castbar = "casting bar|spell cast|cast",
	meters = "damage meter|dps|damage|healing meter",
	cooldowns = "cooldown manager|cdm|abilities|spell cooldowns",
	cooldownsutility = "cooldown manager|cdm|utility",
	cooldownsbuffs = "cooldown manager|cdm|tracked buffs|procs",
	cooldownsbars = "cooldown manager|cdm|tracked bars",
	mirror = "breath|underwater|breath bar|fatigue",
	encounter = "boss bar|encounter|boss power",
	mainbar = "action bar|hotbar|abilities|spell bar|skills|bar 1|main bar",
	art = "action bar|hotbar|bar art|gryphons|end caps",
	bar6 = "action bar|hotbar|bar 6",
	bar7 = "action bar|hotbar|bar 7",
	bar8 = "action bar|hotbar|bar 8",
	pet = "pet bar|pet abilities",
	stance = "stance bar|forms|stances|shapeshift",
	totems = "totem bar",
	bags = "inventory|backpack|bag bar|bag",
	chat = "messages|text|whisper|say|general chat|chat box",
	chattabs = "chat tabs|channels",
	voice = "voice chat|voice|speakers",
	xp = "exp|level|experience|xp|leveling",
	rep = "reputation|faction|rep bar",
	durability = "armor|gear|broken gear|repair",
	errors = "error messages|red text|can't do that|out of range",
	raidwarning = "raid warning|boss warning|warning text",
	extra = "extra button|zone ability|extra action",
	flags = "flag|flag carrier|battleground flag",
}
ns.WhyAliasKeys = ALIASES -- (the offline checks)
-- Whether a row is in the list as filtered and searched (a part: by its own
-- name; a frame's row too by what players call it).
local function Matches(item, words, filter)
	if not PassesFilter(item, filter) then return false end
	if words == "" or item.title:lower():find(words, 1, true) ~= nil
		or (not item.parent and item.sectionLabel:lower():find(words, 1, true) ~= nil) then
		return true
	end
	local aliases = not item.parent and ALIASES[item.key]
	return aliases and aliases:find(words, 1, true) ~= nil or false
end

-- A view's rows, each with its status and reasons, in the list's order, a
-- frame's parts after it (those to list: all of them while it's open, else
-- the ones the filter or the search asks for); and how many rows, parts too,
-- are showing, hidden, addons' and in all (before the filter and the search).
-- revealAll: every row and every part, whatever the view's filter (Copy report's).
-- Why the game isn't drawing a row's frame, in a few words, where it's plain
-- (no target, no pet, no group...); else nil.
local function Exists(unit)
	return ns.Flag(UnitExists(unit)) and true or false
end
local function IdleCause(key)
	if key == "target" then return not Exists("target") and L["No target"] or nil end
	if key == "tot" then
		return (not Exists("target") and L["No target"]) or (not Exists("targettarget") and L["Your target has no target"])
			or nil
	end
	if key == "focus" then return not Exists("focus") and L["No focus"] or nil end
	if key == "focustot" then
		return (not Exists("focus") and L["No focus"]) or (not Exists("focustarget") and L["Your focus has no target"])
			or nil
	end
	if key == "petframe" or key == "pet" then return not Exists("pet") and L["No pet out"] or nil end
	if type(key) == "string" then
		if key:find("^party") then return not ns.InGroup() and L["You're not in a group"] or nil end
		if key:find("^raid") then return not ns.InGroup() and L["You're not in a group"] or nil end
	end
end

-- The Raid frames section's name: while the raid-style party frames are the
-- ones on screen under its rows ("Same as raid frames" ticked: their members
-- go by the raid frames' rows), it says they're your party frames, so a search
-- for "party" finds them. (A player on 2026-12-11 searched "party", found only
-- the other party frames' row saying "not on screen", while theirs showed.)
-- first: why.RowEntries()'s. Once a list, a few table reads.
local function RaidSectionLabel(first)
	local info = first and first.raidplayers
	if info and info.onScreen and info.entry.rspGroup then
		return L["Party frames (raid-style, set by the Raid frames rows)"]
	end
	return L[SECTION_LABEL.raid]
end
ns.WhyRaidSectionLabel = RaidSectionLabel -- (for the offline checks)

-- (partsOf(key): whether that frame's parts are wanted, nil: every frame's.)
local function InterfaceTops(partsOf)
	local order, first = why.RowEntries()
	why.LookAtRows(order, first)
	local marks = ns.ChangeMarks and ns.ChangeMarks()
	local byKey, tops = {}, {}
	local raidLabel = RaidSectionLabel(first)
	for _, key in ipairs(order) do
		local info = first[key]
		local ok, title, status, reasons = pcall(why.Explain, info.entry)
		if ok then
			local idle
			-- (Not hidden by Cinematic, and not drawn by the game either: no
			-- target, no group, a bar switched off.)
			-- (Can't tell, and the game isn't drawing it: not on screen, its own
			-- reasons saying why, rather than a "?".)
			if (status == "unknown" or status == nil) and not info.onScreen then
				status = "idle"
			elseif (status == "shown" or status == "partly" or status == "game") and not info.onScreen then
				status = "idle"
				-- (What the game's missing, where it's known: the line under the row.)
				local okIdle, cause = pcall(IdleCause, key)
				cause = okIdle and cause or nil
				idle = cause
				table.insert(reasons, 1, { state = "on",
					text = cause or L["Cinematic isn't hiding it: the game has nothing to show there right now"] })
				table.insert(reasons, 2, { state = "on", text = cause
					and L["Cinematic isn't hiding it: the game has nothing to show there right now"]
					or L["For example: no target, no group, or it's switched off in the game's own options or by another addon"], aside = true })
			end
			local section, at, parent = RowPlace(key)
			byKey[key] = { key = key, rowId = "row:" .. tostring(key), entry = info.entry, title = tostring(title), status = status, kind = Kind(status),
				reasons = reasons, main = MainReason(reasons), section = section, sectionLabel = section == "raid" and raidLabel or L[SECTION_LABEL[section]],
				at = at, parentKey = parent, addons = marks and marks[key],
				idle = idle }
		end
	end
	-- The rows that are parts go under their frame's row, when it's listed.
	for _, key in ipairs(order) do
		local item = byKey[key]
		local parent = item and item.parentKey and item.parentKey ~= key and byKey[item.parentKey]
		if parent then
			item.parent = parent
			parent.parts = parent.parts or {}
			parent.parts[#parent.parts + 1] = item
		elseif item then
			tops[#tops + 1] = item
		end
	end
	for _, item in ipairs(tops) do
		local name = UNIT_FRAME[item.key]
		local ok, parts
		if name and (not partsOf or partsOf(item.key)) then ok, parts = pcall(ns.UnitPartsWhy or tostring, name) end
		if name and ok and type(parts) == "table" then
			item.parts = item.parts or {}
			for i, info in ipairs(parts) do
				local okPart, part = pcall(UnitPartItem, item, info, i)
				if okPart then item.parts[#item.parts + 1] = part end
			end
		end
		if item.parts then
			table.sort(item.parts, function(a, b) return a.at < b.at end)
		end
	end
	-- Nameplates: a row for its whole page (one per unit
	-- would be a row for everyone nearby), with no frame to point at.
	for i, overhead in ipairs({ { "overhead:plates", "Nameplates", ns.PlatesWhy } }) do
		local ok, status, reasons = pcall(overhead[3] or error)
		if ok and type(reasons) == "table" then
			local item = { key = overhead[1], title = L[overhead[2]], status = status, kind = Kind(status),
				reasons = reasons, main = MainReason(reasons), section = "overhead",
				sectionLabel = L[SECTION_LABEL.overhead], at = i, wholePage = true, settingsPage = overhead[2] }
			tops[#tops + 1] = item
			-- The nameplates showing now, each a row under it with what holds
			-- it up (ns.PlateItemsWhy, Effects): listed while it's open.
			local okPlates, plates
			if not partsOf or partsOf(item.key) then okPlates, plates = pcall(ns.PlateItemsWhy or tostring) end
			if okPlates and type(plates) == "table" and #plates > 0 then
				item.parts, item.partsLabel = {}, L["%d plates"]
				for at, plate in ipairs(plates) do
					item.parts[at] = { key = "plate:" .. plate.key, parent = item, title = plate.title, status = plate.status,
						kind = Kind(plate.status), reasons = plate.reasons, main = MainReason(plate.reasons),
						section = item.section, sectionLabel = item.sectionLabel, at = at, wholePage = true,
						settingsPage = "Nameplates" }
				end
			end
		end
	end
	table.sort(tops, function(a, b)
		if a.section ~= b.section then return SECTION_ORDER[a.section] < SECTION_ORDER[b.section] end
		if a.at ~= b.at then return a.at < b.at end
		if a.title ~= b.title then return a.title < b.title end
		return tostring(a.key) < tostring(b.key)
	end)
	return tops
end

-- An item for the list from a provider's row (or a part of one: parent).
-- (On the Interface tab, its filters' words: on is showing, off is hidden.)
local INTERFACE_FILTER = { on = "shown", ready = "shown", held = "hidden", off = "hidden" }
local function ProviderItem(row, section, sectionLabel, at, parent, filterMap)
	local status = row.status or "idle"
	local reasons = type(row.reasons) == "table" and row.reasons or {}
	local filter = (status == "held" or status == "off") and "off" or status
	if filterMap then filter = filterMap[status] or "none" end
	local item = { key = tostring(row.key or row.title), title = tostring(row.title or "?"), status = status,
		label = row.label, reasons = reasons, main = row.main or MainReason(reasons), section = section,
		sectionLabel = sectionLabel, at = at, wholePage = true, settingsPage = row.settingsPage, right = row.right,
		parent = parent, filters = { [filter] = true } }
	if type(row.parts) == "table" and #row.parts > 0 then
		item.parts, item.partsLabel = {}, row.partsLabel
		for i, part in ipairs(row.parts) do
			item.parts[i] = ProviderItem(part, section, sectionLabel, i, item, filterMap)
		end
	end
	return item
end

local function ProviderTops(provider, tops, filterMap)
	tops = tops or {}
	local ok, sections = pcall(provider.fn)
	if not (ok and type(sections) == "table") then
		if not ok then ns.Log("why", "tab " .. provider.id .. ": " .. tostring(sections)) end
		return tops
	end
	for s, section in ipairs(sections) do
		local label = L[section.label or provider.label]
		for i, row in ipairs(section.rows or {}) do
			local item = ProviderItem(row, provider.id .. ":" .. s, label, i, nil, filterMap)
			tops[#tops + 1] = item
		end
	end
	return tops
end

-- Recent's moments as rows, the newest first, each under a heading for its kind.
local function RecentTops()
	local tops = {}
	for i = #moments, 1, -1 do
		local moment = moments[i]
		local reasons = {}
		if moment.text then reasons[1] = { state = moment.status == "on" and "on" or "block", text = moment.text } end
		reasons[#reasons + 1] = { state = "off", text = L["At %s (%s)"]:format(moment.clock, Ago(moment.at)),
			page = moment.page }
		local missed = (moment.status == "held" or moment.status == "off") and moment.kind ~= "fight"
		tops[#tops + 1] = { key = "moment:" .. i .. ":" .. tostring(moment.at), title = moment.title,
			status = moment.status, label = moment.outcome, reasons = reasons, main = reasons[1],
			section = "recent", sectionLabel = L["Last few minutes"], at = #tops + 1, wholePage = true,
			settingsPage = moment.page, right = Ago(moment.at),
			filters = { [moment.kind] = true, missed = missed or nil } }
	end
	return tops
end

-- A view's rows, as its tab has them (its filter and search too), and the counts.
local function Gather(view, revealAll)
	local tab = view.tab or "interface"
	local tops, counts
	if tab == "interface" then
		tops, counts = InterfaceTops(), { all = 0, shown = 0, hidden = 0, addons = 0, problems = 0 }
		for _, provider in ipairs(providers) do
			if provider.into == "interface" then ProviderTops(provider, tops, INTERFACE_FILTER) end
		end
	elseif tab == "recent" then
		tops, counts = RecentTops(), { all = 0, card = 0, camera = 0, missed = 0, fight = 0 }
	else
		tops, counts = {}, { all = 0, on = 0, ready = 0, off = 0 }
		for _, provider in ipairs(providers) do
			if provider.id == tab then tops = ProviderTops(provider) end
		end
	end
	local found = {}
	local filter = revealAll and "all" or view.filter
	local words = revealAll and "" or view.search:lower()
	local searched = words ~= ""
	local function Count(item)
		counts.all = counts.all + 1
		if item.filters then
			for key in pairs(item.filters) do counts[key] = (counts[key] or 0) + 1 end
			return
		end
		if item.kind then counts[item.kind] = counts[item.kind] + 1 end
		if item.section == "addons" or item.addons then counts.addons = counts.addons + 1 end
		if item.addons then counts.problems = counts.problems + 1 end
	end
	for _, item in ipairs(tops) do
		Count(item)
		local open = revealAll or view.openKey == item.key or view.openParent == item.key
		local own = Matches(item, words, filter)
		local listed, any = {}, false
		for _, part in ipairs(item.parts or {}) do
			Count(part)
			local match = Matches(part, words, filter)
			any = any or match
			-- (Listed while its frame is open: those the filter passes, all of
			-- them if the frame's own name was searched. Search words find parts
			-- with the frame shut too; a filter chip alone doesn't open frames,
			-- so a frame with parts can still be closed on Showing or Hidden.)
			if revealAll or (searched and match)
				or (open and PassesFilter(part, filter) and (own or match)) then
				listed[#listed + 1] = part
			end
		end
		if own or any or revealAll then
			found[#found + 1] = item
			for _, part in ipairs(listed) do found[#found + 1] = part end
		end
	end
	return found, counts
end

-- The report's first lines: version, client, CineMode, what you're doing, the Calm Timer.
local function ReportHeader(out)
	out[#out + 1] = ("Cinematic %s, %s"):format(ns.Version and ns.Version() or "?",
		ns.isRetail and "retail" or ("game " .. tostring(select(4, GetBuildInfo()))))
	if ns.lastCinematic then
		out[#out + 1] = "CineMode: ON"
	else
		out[#out + 1] = "CineMode: OFF - " .. Bare(ns.CineOffReason())
	end
	out[#out + 1] = "Right now: " .. NowWords()
	local calmLeft, calmTotal = ns.CalmLeft()
	if calmLeft then
		local full = ns.CalmFullLeft and ns.CalmFullLeft()
		out[#out + 1] = ("Calm Timer: %.0f of %.0f sec left%s"):format(calmLeft, calmTotal,
			full and (", health and power full: ends in %.0f"):format(full) or "")
	end
end

-- A row as the reports have it: its status and name, then each reason.
local function ReportItem(out, item)
	local pad = item.parent and "    " or ""
	out[#out + 1] = ("%s[%s] %s%s"):format(pad, Bare(StatusText(item.status, item.label)), item.title,
		item.right and ("  (" .. Bare(item.right) .. ")") or "")
	for _, reason in ipairs(item.reasons) do
		out[#out + 1] = ("%s    %s %s%s"):format(pad, reason.state == "on" and "+" or (reason.state == "block" and "x") or "-",
			Bare(reason.text), reason.page and (" (" .. why.Where(reason.page) .. ")") or "")
	end
end

-- The addons loaded, by name (not Cinematic's own, nor the game's): who else is in the room.
local function AddonsOn()
	local names = {}
	local GetNum = C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns
	local GetInfo = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
	local Loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	if not (GetNum and GetInfo and Loaded) then return names end
	local count = GetNum()
	if type(count) ~= "number" then return names end
	for i = 1, count do
		local name = GetInfo(i)
		if type(name) == "table" then name = name.name end
		if type(name) == "string" and not name:find("^Blizzard_") and not name:find("^Cinematic") and Loaded(i) then
			names[#names + 1] = name
		end
	end
	return names
end

-- Every tab and every row, whatever the list is showing: the Full report.
local function FullReport()
	local out = {}
	ReportHeader(out)
	-- (Every tab and every row, whatever the list is showing.)
	for _, tab in ipairs(Tabs()) do
		local ok, found = pcall(Gather, { tab = tab.id, filter = "all", search = "" }, true)
		if ok then
			out[#out + 1] = ""
			out[#out + 1] = "#### " .. tab.label:upper() .. " ####"
			local section
			for _, item in ipairs(found) do
				if item.section ~= section then
					section = item.section
					out[#out + 1] = ""
					out[#out + 1] = "== " .. item.sectionLabel .. " =="
				end
				ReportItem(out, item)
			end
		end
	end
	return table.concat(out, "\n")
end

-- The newest fight over a frame (Recent's "fight" lines: a fade put back, a
-- call refused) from the last few minutes, else nil.
local FIGHT_RECENT = 600
local function LatestFight()
	for i = #moments, 1, -1 do
		local moment = moments[i]
		if moment.kind == "fight" then
			return GetTime() - moment.at < FIGHT_RECENT and moment or nil
		end
	end
end

-- The report's likely cause, in one line: CineMode off, and what's keeping it off; else a fight over a frame; else, when
-- CineMode is hiding rows, that nothing is broken.
local function Verdict(hidden)
	local title, text
	if ns.lastCinematic then
		local fight = LatestFight()
		if fight then
			-- (A refused call is no fight: said as it is.)
			title = PINK .. (fight.outcome == L["Refused"] and L["A call on %s was refused"] or L["A fight over %s"])
				:format(fight.title) .. "|r"
			text = ("%s (%s)"):format(fight.text or "", Ago(fight.at))
		elseif hidden > 0 then
			title = L["Nothing is broken."]
			text = hidden == 1 and L["CineMode hides 1 part on purpose."] or L["CineMode hides %d parts on purpose."]:format(hidden)
		else
			title, text = L["CineMode is %s"]:format(L["ON"]), ""
		end
	else
		title = L["CineMode is %s"]:format(L["OFF"])
		text = L["So Cinematic isn't hiding anything right now."] .. " " .. ns.CineOffReason()
	end
	title = Bare(title)
	return title .. (title:find("%.$") and " " or ". ") .. Bare(text)
end

-- Copy report: short, for a bug report: the likely cause, the rows with a
-- problem, the row open and those the search found, what happened lately and
-- the addons loaded. Full, beside it, gives every row.
local REPORT_MOMENTS = 8
local REPORT_ROWS = 6
local function ShortReport(view)
	view = view or windowView
	local out = {}
	ReportHeader(out)
	out[#out + 1] = ""
	local ok, found, counts = pcall(Gather, { tab = "interface", filter = "all", search = "" }, true)
	out[#out + 1] = "LIKELY CAUSE"
	out[#out + 1] = "  " .. Verdict(ok and counts.hidden or 0)
	if ok then
		out[#out + 1] = ""
		out[#out + 1] = ("ROWS: %d, showing %d, hidden %d, other addons' %d, with a problem %d"):format(counts.all, counts.shown,
			counts.hidden, counts.addons, counts.problems)
		local problems, looked = {}, {}
		local words = view and view.search:lower() or ""
		for _, item in ipairs(found) do
			if item.addons and not item.parent then problems[#problems + 1] = item end
			if view and not item.parent and #looked < REPORT_ROWS and (item.key == view.openKey
				or (words ~= "" and Matches(item, words, "all"))) then
				looked[#looked + 1] = item
			end
		end
		if #problems > 0 then
			out[#out + 1] = ""
			out[#out + 1] = "ROWS WITH A PROBLEM"
			for _, item in ipairs(problems) do ReportItem(out, item) end
		end
		if #looked > 0 then
			out[#out + 1] = ""
			out[#out + 1] = words ~= "" and ("ROWS FOUND BY SEARCHING \"" .. words .. "\"") or "THE ROW OPEN"
			for _, item in ipairs(looked) do ReportItem(out, item) end
		end
	end
	if #moments > 0 then
		out[#out + 1] = ""
		out[#out + 1] = "RECENT"
		for i = #moments, math.max(1, #moments - REPORT_MOMENTS + 1), -1 do
			local moment = moments[i]
			out[#out + 1] = ("  %s  %s  %s  %s%s"):format(moment.clock, moment.kind, moment.title, moment.outcome,
				moment.text and (": " .. Bare(moment.text)) or "")
		end
	end
	local addons = AddonsOn()
	out[#out + 1] = ""
	out[#out + 1] = ("OTHER ADDONS LOADED (%d): %s"):format(#addons, table.concat(addons, ", "))
	out[#out + 1] = "(Every row: Why window > Copy report > Full)"
	return table.concat(out, "\n")
end
ns.WhyReportText = { Short = ShortReport, Full = FullReport } -- (the offline checks and the dev tests)

-- The report: any text of ours to copy, selected, beside the Why window where the log goes. An addon can't put text on
-- the clipboard (the game keeps that for itself), so it's Ctrl+C, and the words on top say when it was pressed.
-- Cost: made the first time; no timer of its own while it's up. The full text is gathered when asked for.
local report
local function MakeReport()
	local D, C = ns.whyDraw, ns.CardColors()
	report = ns.MakeWhySide("CinematicWhyReport", L["Report"])
	report.top = D.Top(report, report:GetWidth() - 32)

	local well = CreateFrame("Frame", nil, report)
	well:SetPoint("BOTTOMRIGHT", -16, 16)
	ns.CardBox(well, { 0.045, 0.045, 0.05 }, C.EDGE)
	local scroll = D.Scroll(well)
	scroll:SetPoint("TOPLEFT", 11, -10)
	scroll:SetPoint("BOTTOMRIGHT", -11, 10)
	local box = CreateFrame("EditBox", nil, scroll)
	box:SetMultiLine(true)
	box:SetMaxLetters(0)
	box:SetAutoFocus(false)
	box:SetFontObject(ChatFontNormal)
	box:SetWidth(report:GetWidth() - 54)
	box.searchSkip = true
	scroll:SetScrollChild(box)
	report.well, report.scroll, report.box = well, scroll, box

	local function Say(copied)
		report.copied = copied
		report.top.Say(false, copied and L["Copied"] or L["Press Ctrl+C"],
			copied and L["Paste it on Discord or in a bug report"] or L["Then paste it on Discord or in a bug report"])
	end
	local function Select()
		Say(false)
		box:SetFocus()
		box:HighlightText()
	end
	box:SetScript("OnEscapePressed", function() report:Hide() end)
	box:SetScript("OnTextChanged", function(self, user)
		if not user then return end
		-- (Read-only: any typing puts the text back.)
		self:SetText(report.text)
		Select()
	end)
	-- (A click anywhere in it selects the lot again, so Ctrl+C never copies part of it.)
	box:SetScript("OnMouseUp", Select)
	well:EnableMouse(true)
	well:SetScript("OnMouseDown", Select)
	box:SetScript("OnKeyDown", function(_, key)
		if key ~= "C" or not (IsControlKeyDown() or _G.IsMetaKeyDown and _G.IsMetaKeyDown()) then return end
		Say(true)
		-- (The game copies with this same key press: the text let go a moment after, the keys the game's again.)
		C_Timer.After(0.2, function()
			if not (report.copied and report:IsShown()) then return end
			box:HighlightText(0, 0)
			box:ClearFocus()
		end)
	end)

	local function Fill(full)
		if full and not report.full then report.full = report.gather() end
		local text = full and report.full or report.short
		report.text = text
		ns.PaintSoftChip(report.showShort, not full)
		ns.PaintSoftChip(report.showFull, full)
		box:SetText(text)
		scroll:SetVerticalScroll(0)
		Select()
	end
	report.showShort = D.Chip(report, L["Short"], function() Fill(false) end)
	report.showShort:SetPoint("TOPLEFT", report.top, "BOTTOMLEFT", 0, 0)
	report.showFull = D.Chip(report, L["Full"], function() Fill(true) end)
	report.showFull:SetPoint("LEFT", report.showShort, "RIGHT", 6, 0)
	report.Fill = Fill
	report:HookScript("OnHide", function()
		if _G.CinematicWhyChanges then _G.CinematicWhyChanges:SetAlpha(1) end
	end)
end
-- gather: gives the longer text, for Short and Full to pick from; nil: only this one.
function ns.ShowWhyReport(text, gather)
	if not report then MakeReport() end
	report.short, report.full, report.gather = text, nil, gather
	report.showShort:SetShown(gather ~= nil)
	report.showFull:SetShown(gather ~= nil)
	report.well:SetPoint("TOPLEFT", gather and report.showShort or report.top, "BOTTOMLEFT", 0, gather and -10 or 0)
	report:Show()
	ns.DockChanges()
	report:Raise()
	-- (Right over the log, and that not drawn meanwhile: its words came through, and its buttons, on the same
	-- levels, could take a click: qad31. It goes on recording.)
	local log = _G.CinematicWhyChanges
	if log then
		report:SetFrameLevel(math.max(report:GetFrameLevel(), log:GetFrameLevel() + 40))
		log:SetAlpha(0)
	end
	report.Fill(false)
end
function ns.HideWhyReport()
	if report then report:Hide() end
end
local function CopyReport(view) ns.ShowWhyReport(ShortReport(view), FullReport) end

-- A settings link: its page opened at the setting behind it (setting: its
-- id, ns.OpenSettingByKey), glowing; else, on the row's own page (Game
-- Frames, HUD...), at its row there by its name; else the page alone.
-- (By name only there: another page can have a label like the row's, the
-- Health & Resources page's "Player frame" heading.)
local function OpenAtRow(item, page, setting)
	local ownPage = item and (item.settingsPage or why.FramePage(item.key))
	local title = item and not item.wholePage and page == ownPage and item.title
	if ns.OpenOptionsAt and (setting or type(title) == "string") then
		ns.OpenOptionsAt(page, title or nil, setting)
	else
		ns.OpenOptions(page)
	end
end

-- What UI/WhyList.lua draws from.
ns.whyRows = { InterfaceTops = InterfaceTops, ProviderTops = ProviderTops, RecentTops = RecentTops, Matches = Matches,
	providers = providers, CopyReport = CopyReport, OpenAtRow = OpenAtRow }

local function MakeWindow()
	window = ns.whyDraw.Shell("CinematicWhyWindow", L["Why Is It Hidden?"], WIDTH, HEIGHT)
	window:SetClampedToScreen(true)
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		ns.DockChanges()
	end)
	-- (The CineMode switch is beside its title.)
	window.title:SetPoint("TOPRIGHT", -170, -17)
	-- (The log panel stays up where it was with the window shut, docked again with it.)
	window:SetScript("OnHide", function()
		window:StopMovingOrSizing()
		ns.DockChanges()
	end)
	window:HookScript("OnShow", function() ns.DockChanges() end)

	local host = CreateFrame("Frame", nil, window)
	host:SetPoint("TOPLEFT", 16, -52)
	host:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -16, 10)
	windowView = ns.WhyMakeView(host, { cineAt = window,
		pick = function()
			window:Hide()
			ns.whyBackToWindow = true -- (stopped by hand, it comes back here: Why.lua)
		end,
		changes = function(item) ns.ShowChanges(item, true) end,
		log = function() ns.ShowChanges(nil, true, true) end })
end

-- The window up at a row: tab "interface" (the frames), a provider's id or "recent"; openParent: the frame it's a part of.
function ns.WhyWindowTab(tab, openKey, _, openParent)
	ns.ShowWhyWindow()
	if not windowView then return end
	windowView.Show(openKey, openParent, tab ~= "interface" and tab or nil)
end
-- Inspect's "Who changes it" (Why.lua): the window at the picked frame's row,
-- the log beside it.
function ns.WhyChangesFor(entry)
	local key = why.RowKey(entry)
	local _, _, parent = RowPlace(key)
	ns.WhyWindowTab("interface", key, nil, parent ~= key and parent or nil)
	if not windowView then return end
	local item = windowView.detail:IsShown() and windowView.detail.item
	if not (item and item.key == key) then
		local ok, title = pcall(why.Explain, entry)
		item = { key = key, title = ok and tostring(title) or tostring(key), entry = entry }
	end
	ns.ShowChanges(item, true)
end
-- The report's likely cause as it reads now, and the window's list, for the offline checks and the dev tests.
function ns.WhyVerdict()
	local _, counts = Gather({ tab = "interface", filter = "all", search = "" }, true)
	return Verdict(counts.hidden)
end
function ns.WhyWindowView() return windowView end
function ns.WhyGather(tab)
	return Gather({ tab = tab, filter = "all", search = "" }, true)
end
-- (And as the window lists them for a filter, search and open row.)
function ns.WhyGatherView(tab, filter, search, openKey)
	return Gather({ tab = tab, filter = filter or "all", search = search or "", openKey = openKey })
end

function ns.ShowWhyWindow()
	if not PageOn() then return SayOff() end
	if not window then
		MakeWindow()
		window:Hide()
	end
	window:Show()
end

-- /cine why: the window, or away with it (and with Inspect, started from it).
function ns.ToggleWhyWindow()
	if ns.whyPicking then
		ns.ToggleInspect()
	elseif window and ns.Flag(window:IsShown()) then
		window:Hide()
	else
		ns.ShowWhyWindow()
	end
end

-- /cine why pick: pointing at a frame on screen, or away with it.
function ns.WhyPick()
	if not (PageOn() or ns.whyPicking) then return SayOff() end
	ns.ToggleInspect()
end

-- The page turned off: the window and Inspect put away with it.
local function SwitchedOff()
	if PageOn() then return end
	if window then window:Hide() end
	ns.HideChanges()
	ns.HideWhyReport()
	if ns.whyPicking then ns.ToggleInspect() end
	why.LookAway()
end

-- The Help hub's "Why Is It Hidden?" page: the window's list, as wide as
-- the settings window, under a line on what it is.
function ns.CreateWhyPanel(kit)
	local canvas = kit.CreateScrollPage(true)
	-- (The list scrolls in its own box: the page's own scroll put away, and a
	-- frame that doesn't scroll in its place, for the title, its "?" and the
	-- page's switch: the hub's icon dot, off card and header switch.)
	canvas.scroll:Hide()
	local content = CreateFrame("Frame", nil, canvas)
	content:SetAllPoints()
	canvas.content = content
	local title = kit.Label(content, "GameFontNormalLarge", L["Why Is It Hidden?"])
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, L["Why is it showing, or why is it hidden: every frame Cinematic fades, its cameras, its cards and the rest, " ..
		"and why each is doing what it is right now. Recent lists what came and went."])
	local switch = kit.PageSwitch(content, "whyPage", L["Enable Page"],
		L["Turns this page, the /cine why window and Pick on screen on or off."], intro, SwitchedOff)
	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. The /cine why
	-- window has its own list. Not indented a step more, to keep the change small.)
	local function MakeBody()
	local host = CreateFrame("Frame", nil, content)
	host:SetPoint("TOPLEFT", switch, "BOTTOMLEFT", 2, -12)
	host:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -16, 12)
	-- (The settings window would be in the way of the game.)
	local function AwayWithSettings()
		local panel = _G.SettingsPanel or _G.InterfaceOptionsFrame
		if panel and not InCombatLockdown() then pcall(HideUIPanel, panel) end
	end
	ns.WhyMakeView(host, {
		pick = function()
			AwayWithSettings()
			ns.whyBackToWindow = nil -- (stopped by hand: nothing to come back to)
		end,
		-- (The log is beside the window, so the page's opens that first.)
		changes = function(item)
			AwayWithSettings()
			ns.WhyWindowTab("interface", item.key, nil, item.parent and item.parent.key)
			ns.ShowChanges(item, true)
		end,
		log = function()
			AwayWithSettings()
			ns.ShowWhyWindow()
			ns.ShowChanges(nil, true, true)
		end,
		extra = { L["Open as a window"], function()
			AwayWithSettings()
			ns.ShowWhyWindow()
		end } })
	-- (Made as the page first shows: the list's OnShow (filled at once) run as
	-- if shown after, its hook being set only now. Hidden, it runs as it shows.)
	host:Hide()
	host:Show()
	end
	ns.LazyPageBody(canvas, "Why showing", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Why showing", L["Why Is It Hidden?"])
end
