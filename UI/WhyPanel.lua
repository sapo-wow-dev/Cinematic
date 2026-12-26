-- Why is it showing? Every row of frames Cinematic fades in one list, each
-- saying in a line whether it's showing and why, by section as the HUD page
-- has them. At its top, whether CineMode is on (and when it isn't, what's
-- keeping it off) and what you're doing right now. A row opens to all its
-- reasons, a button to its settings and one that points it out on the
-- screen, and to its parts, each a row of its own under it: a unit frame's
-- (portrait, name, bars...: the HUD page's part rows, ns.UnitPartsWhy), the
-- raid and party frames' and the minimap's (rows of their own, listed under
-- their frame here). The search box and the filters find parts too. Pick a
-- frame on screen starts Inspect (Why.lua); Copy report gives the whole list
-- as text to send us.
-- The same list twice, each a view of its own (its search, filter and open
-- row): the Why window (/cine why), to keep up while you play, and the Help
-- hub's Why Is It Showing? page. The reasons are Inspect's (ns.why.Explain);
-- a view is filled twice a second while it's up, and nothing runs while it's
-- out of sight.

local _, ns = ...
local CreateFrame = ns.TimedFile("UI/WhyPanel.lua")
local L = ns.L
local why = ns.why

local GREEN, GREY, RED = "|cff8fe39a", "|cff9d9585", "|cffff4040"
local WIDTH, HEIGHT = 480, 650 -- (the window)
local TOGGLE_WIDTH = 140 -- (the big CineMode button in the top box)
local SCROLL_ROOM = 18 -- (the list's scroll bar, right of its rows)
local ROW_HEIGHT, HEADER_HEIGHT = 38, 24
local HINT_HEIGHT = 14 -- (one line: the rest is in its tooltip)
local BACK_HEIGHT = 13 -- (a hidden row's "Comes back" line, over a row's own height)
local PINK = "|cfff2a3a3"
local STATUS_COLOR = {
	shown = { 0.56, 0.89, 0.60 }, partly = { 1, 0.82, 0 }, game = { 1, 0.82, 0 }, hidden = { 0.95, 0.64, 0.64 },
	idle = { 0.5, 0.5, 0.5 }, unknown = { 0.5, 0.5, 0.5 },
	-- (The other tabs': on now, ready for its moment, held back, off.)
	on = { 0.56, 0.89, 0.60 }, ready = { 0.61, 0.78, 0.94 }, held = { 0.94, 0.69, 0.38 }, off = { 0.95, 0.64, 0.64 },
}
local STATUS_WORD = { on = "ON NOW", ready = "READY", held = "HELD", off = "OFF" }
-- The HUD page's sections, in its order, then the rest.
local SECTIONS = {
	{ "units", "Unit frames" }, { "prd", "Personal Resource Display" }, { "bars", "Action bars" },
	{ "combat", "Timers" }, { "cdm", "Cooldown Manager" }, { "swingtimer", "Swing timer" }, { "rangehint", "Range hint" },
	{ "interface", "Info and menus" }, { "minimap", "Minimap" }, { "party", "Party frames (not raid-style)" },
	{ "raid", "Raid frames" }, { "rsparty", "Party frames (raid-style)" }, { "gamepad", "Gamepad" },
	{ "overhead", "Nameplates and chat bubbles" },
	{ "addons", "Other addons' frames" }, { "other", "Everything else" },
}
local SECTION_ORDER, SECTION_LABEL = {}, {}
for i, section in ipairs(SECTIONS) do
	SECTION_ORDER[section[1]], SECTION_LABEL[section[1]] = i, section[2]
end
-- (Addons: the rows of other addons' frames, whatever they're doing, and
-- those another addon fights over or had a change refused on: ns.ChangeMarks.)
-- (Problems: a row another addon fights over or had a change refused on; its chip
-- is there only while there's one: ns.ChangeMarks.)
local FILTERS = { { "all", "All" }, { "shown", "Showing" }, { "hidden", "Hidden" }, { "addons", "Addons" },
	{ "problems", "Problems" } }
-- The tabs: Interface (the frames, as above), each feature's that tells the
-- window about itself (ns.WhyProvider: Cameras, Cards...), and Recent last.
-- Each has its own filters, always four.
local PROVIDER_FILTERS = { { "all", "All" }, { "on", "On now" }, { "ready", "Ready" }, { "off", "Off or held" } }
local RECENT_FILTERS = { { "all", "All" }, { "card", "Cards" }, { "camera", "Cameras" }, { "missed", "Skipped or held" },
	{ "fight", "Frame fights" } }
local providers = {} -- { id, label, hint, fn }, in the order they came
-- A tab of its own: fn() gives its sections, in order, each { label, rows },
-- a row { key, title, status ("on", "ready", "held", "off" or "idle"), label
-- (its status in words, if not the status's own), reasons ({ state ("on",
-- "block" or "off"), text, page, setting }), settingsPage, right (a few
-- words at its right), parts (rows under it while it's open) }. hint: the
-- line under the list while it's up. into: "interface" puts its sections at
-- the end of the Interface tab instead of a tab of its own.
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
local INDENT = 18 -- (a part's row, under its frame's)
-- The HUD rows that are unit frames, whose parts open under them there.
local UNIT_FRAME = { player = "PlayerFrame", petframe = "PetFrame", target = "TargetFrame", tot = "TargetFrameToT",
	focus = "FocusFrame", focustot = "FocusFrameToT" }
-- The rows that are parts of another row's frames, listed under it: by section, and the minimap's.
local PART_PARENT = { raid = "raidplayers", party = "party", rsparty = "rspartyplayers" }

local window, flash
local windowView -- (the window's list, for ns.WhyWindowTab)
local showed -- (the row Show it just ticked: { key, undo }, for its Undo)
local Fill -- (below)

-- The page's switch, on everywhere to start with. Off: the page, the window
-- and Inspect are put away, and nothing of theirs runs.
ns.DEFAULTS.whyPage = true
ns.DEFAULTS.whySorted = false -- (the Sort by status button)
local function PageOn()
	return not (ns.db and ns.db.whyPage == false)
end
ns.WhyPageOn = PageOn
local function SayOff()
	ns.Print(L["Why Is It Showing? is off. Turn it on in the settings, under Help > Why Is It Showing?"])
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
			rowPlace[item.key] = { section = SECTION_ORDER[item.page] and item.page or nil, at = i, parent = parent }
		end
	end
	local place = rowPlace[key]
	local section = place and place.section
	if not section then
		section = type(key) == "string" and (key:find("^addon:") or key:find("^extra:")) and "addons" or "other"
	end
	return section, place and place.at or 1000, place and place.parent or nil
end

local function StatusText(status, label)
	if label or STATUS_WORD[status] then
		local color = STATUS_COLOR[status] or STATUS_COLOR.unknown
		return ("|cff%02x%02x%02x%s|r"):format(color[1] * 255, color[2] * 255, color[3] * 255,
			tostring(label or L[STATUS_WORD[status]]):upper())
	end
	if status == "idle" then return GREY .. L["NOT ON SCREEN"] .. "|r" end
	if status == "unknown" or status == nil then return GREY .. L["CAN'T TELL"] .. "|r" end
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

-- A hidden row's "Comes back: ..." line: the columns that would show it (each
-- reason's `when`, the grid's own column name), up to three; else nil.
local function BackText(reasons)
	local list
	for _, reason in ipairs(reasons) do
		if reason.state == "off" and reason.when then
			list = list or {}
			if #list < 3 then list[#list + 1] = reason.when end
		end
	end
	return list and table.concat(list, ", ") or nil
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
		settingsPage = page, rowId = rowId, back = status == "hidden" and BackText(reasons) or nil }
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
-- Whether the rows just listed were found by an alias, not by their name: the
-- line under the list says so. (Set by Matches, reset by Gather.)
local aliasMatched = false
-- Whether a row is in the list as filtered and searched (a part: by its own
-- name; a frame's row too by what players call it).
local function Matches(item, words, filter)
	if not PassesFilter(item, filter) then return false end
	if words == "" or item.title:lower():find(words, 1, true) ~= nil
		or (not item.parent and item.sectionLabel:lower():find(words, 1, true) ~= nil) then
		return true
	end
	local aliases = not item.parent and ALIASES[item.key]
	if aliases and aliases:find(words, 1, true) then
		aliasMatched = true
		return true
	end
	return false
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

local function InterfaceTops()
	local order, first = why.RowEntries()
	why.LookAtRows(order, first)
	local marks = ns.ChangeMarks and ns.ChangeMarks()
	local byKey, tops = {}, {}
	local raidLabel = RaidSectionLabel(first)
	for _, key in ipairs(order) do
		local info = first[key]
		local ok, title, status, reasons = pcall(why.Explain, info.entry)
		if ok then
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
				table.insert(reasons, 1, { state = "on",
					text = cause or L["Cinematic isn't hiding it: the game has nothing to show there right now"] })
				table.insert(reasons, 2, { state = "on", text = cause
					and L["Cinematic isn't hiding it: the game has nothing to show there right now"]
					or L["For example: no target, no group, or it's switched off in the game's own options or by another addon"] })
			end
			local section, at, parent = RowPlace(key)
			byKey[key] = { key = key, rowId = "row:" .. tostring(key), entry = info.entry, title = tostring(title), status = status, kind = Kind(status),
				reasons = reasons, main = MainReason(reasons), section = section, sectionLabel = section == "raid" and raidLabel or L[SECTION_LABEL[section]],
				at = at, parentKey = parent, addons = marks and marks[key],
				back = status == "hidden" and BackText(reasons) or nil }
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
		local ok, parts = pcall(ns.UnitPartsWhy or tostring, name)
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
			local okPlates, plates = pcall(ns.PlateItemsWhy or tostring)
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

-- The Sort button's order: on or showing first, then ready, held, off or
-- hidden, then not on screen; each kept in the order it had.
local STATUS_RANK = { on = 1, shown = 1, partly = 1, game = 1, ready = 2, held = 3, off = 4, hidden = 4, idle = 5 }
local function ByStatus(items)
	for i, item in ipairs(items) do item.sortAt = i end
	table.sort(items, function(a, b)
		local ra, rb = STATUS_RANK[a.status] or 6, STATUS_RANK[b.status] or 6
		if ra ~= rb then return ra < rb end
		return a.sortAt < b.sortAt
	end)
end
-- tops sorted so within each section (a run of the same section), and every
-- row's parts.
local function SortTops(tops)
	local out, run = {}, {}
	local function Flush()
		if #run > 0 and not run[1].keepOrder then ByStatus(run) end
		for _, item in ipairs(run) do
			if item.parts then ByStatus(item.parts) end
			out[#out + 1] = item
		end
		run = {}
	end
	for _, item in ipairs(tops) do
		if run[1] and run[1].section ~= item.section then Flush() end
		run[#run + 1] = item
	end
	Flush()
	return out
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
			-- (keepOrder: a section read in order, Right now's Camera now over
			-- its timer: left as it is by the Sort button.)
			item.keepOrder = section.keepOrder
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
	-- (The Sort button: by status within each section; not Recent's, newest first.)
	if view.sorted and tab ~= "recent" then tops = SortTops(tops) end
	local found = {}
	aliasMatched = false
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

-- The heading over a row's reasons: those doing it now, then those that would.
local function HeadingText(status, kind)
	if STATUS_WORD[status] then
		if kind == "off" then return L["ALSO"] end
		return (status == "on" and L["ON BECAUSE"]) or (status == "ready" and L["READY"])
			or (status == "held" and L["HOLDING IT BACK"]) or L["KEEPING IT OFF"]
	end
	if kind == "off" then
		return status == "hidden" and L["ANY OF THESE WOULD SHOW IT"] or L["NOT SHOWING IT NOW"]
	end
	return (status == "hidden" and L["KEEPING IT HIDDEN"]) or (status == "idle" and L["RIGHT NOW"])
		or L["SHOWN BECAUSE"]
end

-- Points a row's frame out on the screen for a few seconds: a gold box
-- where it is (or where it would be, faded out).
local function PointOut(item)
	if not flash then flash = why.MakeBox() end
	if not why.PlaceOver(flash, item.entry) then
		ns.Print(L["%s isn't on the screen right now, so there's nothing to point at."]:format(item.title))
		return
	end
	flash.label:SetText(("%s  %s"):format(item.title, StatusText(item.status)))
	flash.endsAt = GetTime() + 4
	ns.SetOnUpdate(flash, function(self)
		local left = self.endsAt - GetTime()
		if left <= 0 then
			self:Hide()
			ns.SetOnUpdate(self, nil)
		else
			-- (Blinking, so it's found at a glance.)
			self:SetAlpha(0.55 + 0.45 * math.abs(math.sin(left * 4)))
		end
	end)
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
	ns.ShowReportText(L["Why is it showing? report"], L["Press Ctrl+C to copy this, then paste it to us on Discord or in a bug report. It lists every " ..
		"tab and row, whether each is showing or on and why, and what happened lately."],
		table.concat(out, "\n"))
end

-- Copy report: short, for a bug report: the likely cause, the rows with a
-- problem, the row open and those the search found, what happened lately and
-- the addons loaded. A Full report button in its window gives every row.
local REPORT_MOMENTS = 8
local REPORT_ROWS = 6
local function CopyReport(view)
	view = view or windowView
	local out = {}
	ReportHeader(out)
	out[#out + 1] = ""
	out[#out + 1] = "LIKELY CAUSE"
	out[#out + 1] = "  " .. (view and view.verdictLine or "?")
	local ok, found, counts = pcall(Gather, { tab = "interface", filter = "all", search = "" }, true)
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
	out[#out + 1] = "(Every row: Why window > Copy report > Full report)"
	ns.ShowReportText(L["Why is it showing? report"], L["Press Ctrl+C to copy this, then paste it to us on Discord or in a bug report. " ..
		"It's short on purpose: what looks wrong, the rows you had open or searched, and what happened lately. Full report lists every row."],
		table.concat(out, "\n"), { L["Full report"], FullReport })
end
ns.WhyCompactReport = CopyReport -- (the offline checks)
ns.WhyFullReport = FullReport

-- A settings link: its page opened at the setting behind it (setting: its
-- id, ns.OpenSettingByKey), glowing; else, on the row's own page (Game
-- Frames, HUD...), at its row there by its name; else the page alone.
-- (By name only there: another page can have a label like the row's, the
-- Health & Resources page's "Player frame" heading.)
local function OpenAtRow(view, page, setting)
	local item = view.detail.item
	local ownPage = item and (item.settingsPage or why.FramePage(item.key))
	local title = item and not item.wholePage and page == ownPage and item.title
	if ns.OpenOptionsAt and (setting or type(title) == "string") then
		ns.OpenOptionsAt(page, title or nil, setting)
	else
		ns.OpenOptions(page)
	end
end

-- A row's reasons, under it while it's open: one frame, moved to the open row.
local function DetailLine(view, index)
	local detail = view.detail
	local line = detail.lines[index]
	if line then return line end
	line = CreateFrame("Button", nil, detail)
	line.icon = line:CreateTexture(nil, "ARTWORK")
	line.icon:SetSize(14, 14)
	line.icon:SetPoint("TOPLEFT", 0, -1)
	line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	line.text:SetPoint("TOPLEFT", line.icon, "TOPRIGHT", 6, 0)
	line.text:SetJustifyH("LEFT")
	line.where = line:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	line.where:SetPoint("TOPLEFT", line.text, "BOTTOMLEFT", 0, -2)
	line.where:SetJustifyH("LEFT")
	local glow = line:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 0.82, 0, 0.08)
	line:SetScript("OnClick", function(self)
		if self.page then OpenAtRow(view, self.page, self.setting) end
	end)
	detail.lines[index] = line
	return line
end

local function DetailHeading(view, index)
	local detail = view.detail
	local heading = detail.headings[index]
	if not heading then
		heading = detail:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		heading:SetJustifyH("LEFT")
		detail.headings[index] = heading
	end
	return heading
end

-- Fills it for a row; gives its height.
local function FillDetail(view, item)
	local detail = view.detail
	detail.item = item
	local width = view.listWidth - 14 - (item.parent and INDENT or 0)
	local y, lines, headings, lastKind = 2, 0, 0, nil
	for _, reason in ipairs(item.reasons) do
		local kind = reason.state == "off" and "off" or "now"
		if kind ~= lastKind then
			headings = headings + 1
			local heading = DetailHeading(view, headings)
			heading:ClearAllPoints()
			heading:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -(y + 4))
			heading:SetText(HeadingText(item.status, kind))
			heading:Show()
			y = y + 4 + heading:GetStringHeight() + 4
			lastKind = kind
		end
		lines = lines + 1
		local line = DetailLine(view, lines)
		local off = reason.state == "off"
		line.icon:SetTexture(why.ICON[reason.state])
		line.icon:SetDesaturated(off)
		line.text:SetText(reason.text)
		line.text:SetTextColor(off and 0.62 or 1, off and 0.58 or 1, off and 0.52 or 1)
		line.page, line.setting = reason.page, reason.setting
		line.where:SetText(reason.page and L["Settings: %s"]:format(why.Where(reason.page)) or "")
		line.text:SetWidth(width - 32)
		line.where:SetWidth(width - 32)
		local height = line.text:GetStringHeight() + (reason.page and line.where:GetStringHeight() + 2 or 0) + 2
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -y)
		line:SetSize(width - 10, height)
		line:Show()
		y = y + height + 5
	end
	for i = lines + 1, #detail.lines do detail.lines[i]:Hide() end
	for i = headings + 1, #detail.headings do detail.headings[i]:Hide() end
	-- Show it: for a hidden top row Always can be ticked on; after the click, Done and Undo.
	local done = showed and showed.key == item.key
	local canShow = not done and item.status == "hidden" and item.entry ~= nil and not item.parent
		and ns.CanShowRowAlways and ns.CanShowRowAlways(item.key)
	detail.showText:SetShown(done or canShow)
	detail.showIt:SetShown(canShow)
	detail.undoIt:SetShown(done and true or false)
	if done or canShow then
		detail.showText:SetWidth(width - 10)
		detail.showText:ClearAllPoints()
		detail.showText:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -(y + 6))
		detail.showText:SetText(done and L["Done: Always is ticked on %s's row. Undo puts it back."]:format(item.title)
			or L["Show it ticks Always on %s's row, so it shows all through CineMode. Nothing else changes, and you can undo it."]:format(item.title))
		y = y + 6 + detail.showText:GetStringHeight() + 4
		local button = done and detail.undoIt or detail.showIt
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -y)
		y = y + 22 + 2
	end
	detail.open:ClearAllPoints()
	detail.open:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -(y + 4))
	-- (A frame's or its part's own row; else the page of what's doing it now, else the item's own. What
	-- else has a hand in a frame is linked from its own line.)
	detail.open.page = not item.rowId and item.main and item.main.page or item.settingsPage or why.FramePage(item.key)
	detail.open.setting = item.rowId or item.main and item.main.page == detail.open.page and item.main.setting or nil
	detail:SetWidth(width)
	y = y + 4 + 22 + 10
	detail:SetHeight(y)
	return y
end

local function MakeDetail(view)
	local detail = CreateFrame("Frame", nil, view.list)
	view.detail = detail
	detail.lines, detail.headings = {}, {}
	-- Show it (a hidden row whose Always can be ticked from here: ns.CanShowRowAlways):
	-- says what it changes before the click, and Undo after it.
	detail.showText = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	detail.showText:SetJustifyH("LEFT")
	detail.showText:SetTextColor(0.91, 0.88, 0.8)
	detail.showIt = ns.PanelButton(detail)
	detail.showIt:SetSize(112, 22)
	detail.showIt:SetText(L["Show it"])
	detail.showIt:SetScript("OnClick", function()
		local item = detail.item
		if not item then return end
		local undo = ns.ShowRowAlways(item.key)
		showed = undo and { key = item.key, undo = undo } or nil
		Fill(view)
	end)
	detail.undoIt = ns.PanelButton(detail)
	detail.undoIt:SetSize(112, 22)
	detail.undoIt:SetText(L["Undo"])
	detail.undoIt:SetScript("OnClick", function()
		if showed then ns.UndoShowRowAlways(showed.undo) end
		showed = nil
		Fill(view)
	end)
	detail.open = ns.PanelButton(detail)
	detail.open:SetSize(112, 22)
	detail.open:SetText(L["Open settings"])
	detail.open:SetScript("OnClick", function(self)
		if self.page then OpenAtRow(view, self.page, self.setting) end
	end)
	detail.point = ns.PanelButton(detail)
	detail.point:SetSize(144, 22)
	detail.point:SetText(L["Show me where it is"])
	detail.point:SetPoint("LEFT", detail.open, "RIGHT", 8, 0)
	detail.point:SetScript("OnClick", function()
		if detail.item then PointOut(detail.item) end
	end)
	-- The log of what changes it and whose code did (UI/WhyChanges.lua): beside
	-- the window, so the page's opens the window first.
	detail.changes = ns.PanelButton(detail)
	detail.changes:SetSize(114, 22)
	detail.changes:SetText(L["Who changes it"])
	detail.changes:SetPoint("LEFT", detail.point, "RIGHT", 8, 0)
	detail.changes:SetScript("OnClick", function()
		local item = detail.item
		if not (item and item.entry) then return end
		if view ~= windowView then
			if view.away then view.away() end
			ns.WhyWindowTab("interface", item.key, nil, item.parent and item.parent.key)
		end
		ns.ShowChanges(item, true)
	end)
end

local function Row(view, index)
	local list = view.list
	local row = list.rows[index]
	if row then return row end
	row = CreateFrame("Button", nil, list)
	row:SetHeight(ROW_HEIGHT)
	local glow = row:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 0.82, 0, 0.08)
	-- (Its status as a stripe down its left edge, to read the list at a glance.)
	row.stripe = row:CreateTexture(nil, "ARTWORK")
	row.stripe:SetPoint("TOPLEFT", 0, -3)
	row.stripe:SetSize(3, ROW_HEIGHT - 6)
	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.name:SetPoint("TOPLEFT", 12, -4)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.status = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	row.status:SetPoint("TOPRIGHT", -6, -6)
	row.status:SetJustifyH("RIGHT")
	row.reason = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.reason:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
	row.reason:SetJustifyH("LEFT")
	row.reason:SetWordWrap(false)
	row.reason:SetTextColor(0.78, 0.76, 0.7)
	-- (A hidden row: what brings it back, a line of its own under the reason.)
	row.back = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	row.back:SetPoint("TOPLEFT", row.reason, "BOTTOMLEFT", 0, -2)
	row.back:SetJustifyH("LEFT")
	row.back:SetWordWrap(false)
	row.back:SetTextColor(0.56, 0.89, 0.60)
	-- (A frame with parts: how many, listed under it while it's open.)
	row.parts = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.parts:SetPoint("BOTTOMRIGHT", -6, 7)
	row.parts:SetJustifyH("RIGHT")
	row:SetScript("OnClick", function(self)
		if view.openKey ~= self.key then
			view.openKey, view.openParent = self.key, self.parentKey
		else
			-- (A part closed: back to its frame, its parts still listed.)
			view.openKey, view.openParent = self.parentKey, nil
		end
		Fill(view)
		-- (In the window, the row just opened has its log beside it.)
		local item = view == windowView and view.openKey == self.key and view.detail.item
		if item and item.key == self.key then ns.ShowChanges(item) end
	end)
	list.rows[index] = row
	return row
end

local function Header(view, index)
	local list = view.list
	local header = list.headers[index]
	if header then return header end
	header = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	header:SetJustifyH("LEFT")
	header:SetTextColor(0.62, 0.58, 0.52)
	header.line = list:CreateTexture(nil, "ARTWORK")
	header.line:SetColorTexture(1, 1, 1, 0.12)
	header.line:SetHeight(1)
	header.line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, -3)
	list.headers[index] = header
	return header
end

-- A tab: its name, a gold line under it and a faint lit back while it's the one open.
local function MakeTab(view, index)
	local tab = CreateFrame("Button", nil, view.host)
	tab:SetHeight(26)
	tab.back = tab:CreateTexture(nil, "BACKGROUND")
	tab.back:SetAllPoints()
	tab.back:SetColorTexture(1, 0.82, 0, 0.07)
	local glow = tab:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.05)
	tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	tab.text:SetPoint("CENTER", 0, 1)
	tab.line = tab:CreateTexture(nil, "OVERLAY")
	tab.line:SetPoint("BOTTOMLEFT", 6, 0)
	tab.line:SetPoint("BOTTOMRIGHT", -6, 0)
	tab.line:SetHeight(2)
	tab.line:SetColorTexture(1, 0.82, 0, 0.95)
	tab:SetScript("OnClick", function(self)
		if view.tab ~= self.id then
			view.tab, view.filter, view.openKey, view.openParent = self.id, "all", nil, nil
			view.scroll:SetVerticalScroll(0)
		end
		Fill(view)
	end)
	view.tabs[index] = tab
	return tab
end

-- A filter: a small pill, its count after its name.
local function MakeChip(view, index)
	local chip = CreateFrame("Button", nil, view.host)
	chip:SetHeight(20)
	chip.back = chip:CreateTexture(nil, "BACKGROUND")
	chip.back:SetAllPoints()
	-- (A gold line along its bottom while it's picked.)
	chip.edge = chip:CreateTexture(nil, "BORDER")
	chip.edge:SetPoint("BOTTOMLEFT")
	chip.edge:SetPoint("BOTTOMRIGHT")
	chip.edge:SetHeight(1)
	local glow = chip:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.06)
	chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	chip.text:SetPoint("CENTER", 0, 0)
	chip:SetScript("OnClick", function(self)
		view.filter = self.key
		Fill(view)
	end)
	view.filters[index] = chip
	return chip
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

-- The top: the likely cause, in one place. CineMode off (red, and what's
-- keeping it off); else a fight over a frame (pink, and a button to it on
-- Recent); else, when CineMode is hiding rows, that nothing is broken (green);
-- else the plain "CineMode is ON". Once a Fill (twice a second, while up): a
-- few string formats, no table.
local function FillBanner(view)
	local banner = view.banner
	local hidden = view.hiddenCount or 0
	local title, text
	local action = false
	banner.kicker:SetText(L["LIKELY CAUSE"])
	if ns.lastCinematic then
		local fight = LatestFight()
		-- (No cards with Visions left out, Modules.lua.)
		local about = ns.ModuleLoaded("visions") and L["Cinematic is hiding parts of your interface and running its cameras and cards. " ..
			"Each row says what it's doing right now, and why."] or L["Cinematic is hiding parts of your interface and running its cameras. " ..
			"Each row says what it's doing right now, and why."]
		if fight then
			banner.stripe:SetColorTexture(0.95, 0.64, 0.64)
			banner.back:SetColorTexture(0.95, 0.4, 0.4, 0.1)
			-- (A refused call is no fight: said as it is.)
			title = PINK .. (fight.outcome == L["Refused"] and L["A call on %s was refused"] or L["A fight over %s"])
				:format(fight.title) .. "|r"
			text = ("%s (%s)"):format(fight.text or "", Ago(fight.at))
			banner.page = fight.page or "CineMode"
			action = true
		elseif hidden > 0 then
			banner.stripe:SetColorTexture(0.56, 0.89, 0.60)
			banner.back:SetColorTexture(1, 1, 1, 0.05)
			title = GREEN .. L["Nothing is broken."] .. "|r " .. (hidden == 1 and L["CineMode hides 1 part on purpose."]
				or L["CineMode hides %d parts on purpose."]:format(hidden))
			text = L["Find the part you miss below, or use Pick a frame on screen."]
			banner.page = "CineMode"
		else
			banner.stripe:SetColorTexture(0.56, 0.89, 0.60)
			banner.back:SetColorTexture(1, 1, 1, 0.05)
			title = L["CineMode is %s"]:format(GREEN .. L["ON"] .. "|r")
			text = about
			banner.page = "CineMode"
		end
	else
		local reason, page = ns.CineOffReason()
		-- (Off: red, so it can't be missed.)
		banner.stripe:SetColorTexture(1, 0.25, 0.25)
		banner.back:SetColorTexture(1, 0.15, 0.15, 0.18)
		title = L["CineMode is %s"]:format(RED .. L["OFF"] .. "|r")
		text = L["So Cinematic isn't hiding anything right now."] .. " " .. reason
		banner.page = page
	end
	banner.title:SetText(title)
	banner.text:SetText(text)
	view.verdictLine = Bare(title) .. " " .. Bare(text) -- (the short report's)
	banner.now:SetText(L["Right now you are: %s"]:format(NowWords()))
	banner.toggle:SetText(ns.IsCineModeOn() and L["Turn CineMode Off"] or L["Turn CineMode On"])
	-- (The button to the fight under the CineMode one; alone, that one is centered.)
	banner.action:SetShown(action)
	banner.toggle:ClearAllPoints()
	if action then
		banner.toggle:SetPoint("TOPRIGHT", banner, "TOPRIGHT", -10, -10)
	else
		banner.toggle:SetPoint("RIGHT", banner, "RIGHT", -10, 0)
	end
	local room = action and 34 + 6 + 24 + 20 or 34 + 20
	banner:SetHeight(math.max(room, 8 + banner.kicker:GetStringHeight() + 2 + banner.title:GetStringHeight() + 4
		+ banner.text:GetStringHeight() + 6 + banner.now:GetStringHeight() + 10))
end

function Fill(view)
	if not (view and PageOn() and ns.Flag(view.host:IsVisible())) then return end
	local list, detail, width = view.list, view.detail, view.listWidth
	-- (The top, FillBanner, is filled below, once the rows are counted.)

	-- The tabs, and this tab's filters and line under the list.
	-- (Each as wide as its text and some room, the room left shared out, so a
	-- long word (Atmosphere, in German...) doesn't run into the next.)
	local tabs = Tabs()
	local TAB_PAD = 16
	local textWidths, total = {}, 0
	for i, tab in ipairs(tabs) do
		local button = view.tabs[i] or MakeTab(view, i)
		button.text:SetText(L[tab.label])
		textWidths[i] = math.ceil(button.text:GetStringWidth() or 0) + TAB_PAD
		total = total + textWidths[i]
	end
	local extra = (view.width - total) / #tabs
	local tabInfo
	local x = 0
	for i, tab in ipairs(tabs) do
		local button = view.tabs[i]
		local tabWidth = math.max(1, textWidths[i] + extra)
		button.id = tab.id
		button:ClearAllPoints()
		button:SetPoint("BOTTOMLEFT", view.tabsAnchor, "BOTTOMLEFT", x, 0)
		button:SetWidth(tabWidth)
		x = x + tabWidth
		local chosen = tab.id == view.tab
		if chosen then tabInfo = tab end
		button.line:SetShown(chosen)
		button.back:SetShown(chosen)
		if chosen then button.text:SetTextColor(1, 0.82, 0) else button.text:SetTextColor(0.72, 0.69, 0.63) end
		button:Show()
	end
	for i = #tabs + 1, #view.tabs do view.tabs[i]:Hide() end
	if not tabInfo then
		view.tab, tabInfo = "interface", tabs[1]
	end
	local filterList = (view.tab == "interface" and FILTERS) or (view.tab == "recent" and RECENT_FILTERS) or PROVIDER_FILTERS
	view.hintLong = (view.tab == "interface" and view.hintText) or (view.tab == "recent" and L["Cards shown or " ..
		"skipped, and the cameras starting and stopping, each with why. The newest first; click one for its settings."])
		or L[tabInfo.hint or ""]
	view.hint:SetText((view.tab == "interface" and L["Click a row for its reasons and settings. Not listed? Pick it on screen."])
		or (view.tab == "recent" and L["Newest first. Click one for why and its settings."])
		or L["Click a row for its reasons and settings."])

	-- (The Sort button: gold while on; gone on Recent.)
	local sort = view.sort
	view.sorted = ns.db.whySorted and true or false -- (both views go by it)
	sort:SetShown(view.tab ~= "recent")
	if view.sorted then
		sort.back:SetColorTexture(1, 0.82, 0, 0.16)
		sort.text:SetTextColor(1, 0.82, 0)
		sort.edge:SetColorTexture(1, 0.82, 0, 0.7)
	else
		sort.back:SetColorTexture(1, 1, 1, 0.05)
		sort.text:SetTextColor(0.85, 0.82, 0.76)
		sort.edge:SetColorTexture(1, 1, 1, 0)
	end

	local found, counts = Gather(view)
	if view.tab == "interface" then view.hiddenCount = counts.hidden end
	FillBanner(view)
	-- (Problems: only while a row has one, or while it's the filter picked.)
	local showProblems = view.tab == "interface" and ((counts.problems or 0) > 0 or view.filter == "problems")
	for i, chip in ipairs(view.filters) do
		local info = filterList[i]
		if info and (info[1] ~= "problems" or showProblems) then
			chip.key, chip.label = info[1], info[2]
			local chosen = chip.key == view.filter
			local count = counts[chip.key] or 0
			chip.text:SetText(("%s  |cff%s%d|r"):format(L[chip.label], chosen and "e8c860" or "8a8378", count))
			-- (Five chips with the Problems one: less room round each word, so they end before Sort,
			-- which they overlapped by 9 units at 1613 (q2594).)
			chip:SetWidth(chip.text:GetStringWidth() + (view.tab == "interface" and showProblems and 12 or 22))
			if chosen then
				chip.back:SetColorTexture(1, 0.82, 0, 0.16)
				chip.text:SetTextColor(1, 0.82, 0)
				chip.edge:SetColorTexture(1, 0.82, 0, 0.7)
			else
				chip.back:SetColorTexture(1, 1, 1, 0.05)
				chip.text:SetTextColor(0.85, 0.82, 0.76)
				chip.edge:SetColorTexture(1, 1, 1, 0)
			end
			chip:Show()
		else
			chip:Hide()
		end
	end
	-- (With a fifth chip the Sort button is short, so they fit side by side.)
	sort.text:SetText(showProblems and L["Sort"] or L["Sort by status"])
	sort:SetWidth(sort.text:GetStringWidth() + 22)
	-- (Found by what players call it, not by its name: said under the list.)
	if view.tab == "interface" and view.search ~= "" and aliasMatched then
		view.hint:SetText(L["Found by name, or by what players call it."])
	end

	local y, rows, headers, section, opened = 0, 0, 0, nil, false
	-- The Calm Timer, while it runs: a bar of the time left, over the first section.
	local calmBar = view.calmBar
	local calmLeft = view.tab == "interface" and ns.CalmLeft() or nil
	calmBar:SetShown(calmLeft ~= nil)
	if calmLeft then
		calmBar:ClearAllPoints()
		calmBar:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -6)
		y = y + 6 + calmBar:GetHeight() + 2
	end
	for _, item in ipairs(found) do
		if item.section ~= section then
			section = item.section
			headers = headers + 1
			local header = Header(view, headers)
			header:ClearAllPoints()
			header:SetPoint("TOPLEFT", list, "TOPLEFT", 2, -(y + 8))
			header:SetText(item.sectionLabel:upper())
			header:Show()
			header.line:SetWidth(width)
			header.line:Show()
			y = y + HEADER_HEIGHT
		end
		rows = rows + 1
		local row = Row(view, rows)
		local indent = item.parent and INDENT or 0
		local count = item.parts and #item.parts or 0
		row.key, row.parentKey = item.key, item.parent and item.parent.key or nil
		local color = STATUS_COLOR[item.status] or STATUS_COLOR.unknown
		row:SetWidth(width)
		-- (A hidden row says what brings it back: one more line.)
		local height = item.back and ROW_HEIGHT + BACK_HEIGHT or ROW_HEIGHT
		row:SetHeight(height)
		row.stripe:SetHeight(height - 6)
		row.stripe:SetColorTexture(color[1], color[2], color[3])
		row.stripe:SetPoint("TOPLEFT", indent, -3)
		row.name:SetPoint("TOPLEFT", 12 + indent, -4)
		row.name:SetWidth(width - 12 - 120 - indent)
		row.name:SetText(item.title)
		if item.parent then row.name:SetTextColor(0.9, 0.86, 0.74) else row.name:SetTextColor(1, 0.82, 0) end
		row.status:SetText(StatusText(item.status, item.label))
		local right = (count > 0 and (item.partsLabel or L["%d parts"]):format(count)) or item.right or ""
		local room = right ~= "" and 76 or 0
		-- (Other addons fighting over it, or with a change of it refused.)
		if item.addons then
			right = ("|cfff2a3a3%s|r%s"):format(item.addons == 1 and L["1 addon"] or L["%d addons"]:format(item.addons),
				right ~= "" and "  " .. right or "")
			room = room + 64
		end
		row.reason:SetWidth(width - 12 - 8 - indent - room)
		row.reason:SetText(item.main and item.main.text or "")
		row.back:SetWidth(width - 12 - 8 - indent)
		row.back:SetText(item.back and L["Comes back: %s"]:format(item.back) or "")
		row.parts:SetText(right)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
		row:Show()
		y = y + height
		if item.key == view.openKey then
			opened = true
			view.openedAt = y - height
			local height = FillDetail(view, item)
			detail:ClearAllPoints()
			detail:SetPoint("TOPLEFT", list, "TOPLEFT", 14 + indent, -y)
			detail.point:SetShown(item.entry ~= nil)
			detail.changes:SetShown(item.entry ~= nil)
			detail:Show()
			y = y + height
		end
	end
	for i = rows + 1, #list.rows do list.rows[i]:Hide() end
	for i = headers + 1, #list.headers do
		list.headers[i]:Hide()
		list.headers[i].line:Hide()
	end
	if not opened then detail:Hide() end
	view.empty:SetShown(rows == 0)
	if rows == 0 then
		view.empty:SetText((view.tab == "recent" and counts.all == 0 and L["Nothing yet. Cards and camera changes " ..
			"are listed here as they happen, from when you logged in or reloaded."])
			or (view.tab ~= "interface" and counts.all == 0 and L["Nothing here right now."])
			or (counts.all == 0 and L["Cinematic isn't fading any frames right now: its frame pages " ..
			"are off, or it has only just started. Give it a moment."])
			or (view.search ~= "" and L["Nothing here is called \"%s\". Some things aren't in this list: use Pick a frame on screen " ..
				"and point at it, and it says what it is."]:format(view.search))
			or (view.filter == "addons" and L["No other addon's frames are being faded. Cinematic fades the addons it " ..
				"knows and the frames you add on Addons > Find frames. For any other frame, use Pick a frame on screen."])
			or L["Nothing in this list right now."])
	end
	-- (Addons: only those Cinematic fades have a row.)
	local note = view.note
	local noted = view.tab == "interface" and view.filter == "addons" and rows > 0
	note:SetShown(noted)
	if noted then
		note:ClearAllPoints()
		note:SetPoint("TOPLEFT", list, "TOPLEFT", 2, -(y + 12))
		y = y + 12 + note:GetStringHeight()
	end
	list:SetHeight(math.max(1, y + 8))
end

-- The list and all around it, filling host (the window's inside, under its
-- title; or the page's, under its intro). onPick: hides what's in the way
-- before Inspect starts; extra: a button of the view's own, after Copy report
-- ({ text, width, onClick }).
local function MakeView(host, onPick, extra)
	local view = { host = host, tab = "interface", tabs = {}, filter = "all", search = "", width = 1, listWidth = 1 }

	-- CineMode on or off, why, and what you're doing: click it for the setting.
	local banner = CreateFrame("Button", nil, host)
	banner:SetPoint("TOPLEFT")
	banner:SetPoint("TOPRIGHT")
	banner:SetHeight(70)
	banner.back = banner:CreateTexture(nil, "BACKGROUND")
	banner.back:SetAllPoints()
	banner.back:SetColorTexture(1, 1, 1, 0.05)
	local glow = banner:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 0.82, 0, 0.06)
	banner.stripe = banner:CreateTexture(nil, "ARTWORK")
	banner.stripe:SetPoint("TOPLEFT")
	banner.stripe:SetPoint("BOTTOMLEFT")
	banner.stripe:SetWidth(3)
	banner.kicker = banner:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	banner.kicker:SetPoint("TOPLEFT", 12, -8)
	banner.title = banner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	banner.title:SetPoint("TOPLEFT", banner.kicker, "BOTTOMLEFT", 0, -2)
	banner.title:SetJustifyH("LEFT")
	-- (The text leaves room on the right for the CineMode button: sized by Resize.)
	banner.text = banner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	banner.text:SetPoint("TOPLEFT", banner.title, "BOTTOMLEFT", 0, -4)
	banner.text:SetJustifyH("LEFT")
	banner.now = banner:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	banner.now:SetPoint("TOPLEFT", banner.text, "BOTTOMLEFT", 0, -6)
	banner.now:SetJustifyH("LEFT")
	banner:SetScript("OnClick", function(self) ns.OpenOptions(self.page) end)
	-- A big button that turns CineMode on or off (the Toggle CineMode key).
	local toggle = ns.PanelButton(banner)
	toggle:SetSize(TOGGLE_WIDTH, 34)
	toggle:SetPoint("RIGHT", banner, "RIGHT", -10, 0)
	toggle:SetScript("OnClick", function()
		Cinematic_ToggleCineMode()
		Fill(view)
	end)
	banner.toggle = toggle
	-- A fight over a frame as the likely cause: this one goes to its line on Recent.
	local action = ns.PanelButton(banner)
	action:SetSize(TOGGLE_WIDTH, 24)
	action:SetPoint("TOP", toggle, "BOTTOM", 0, -6)
	action:SetText(L["See the fight"])
	action:SetScript("OnClick", function()
		view.tab, view.filter, view.openKey, view.openParent = "recent", "fight", nil, nil
		view.scroll:SetVerticalScroll(0)
		Fill(view)
	end)
	action:Hide()
	banner.action = action
	view.banner = banner

	-- Find a row by name, and the filters with their counts.
	local okBox, box = pcall(CreateFrame, "EditBox", nil, host, "SearchBoxTemplate")
	if not okBox then box = CreateFrame("EditBox", nil, host, "InputBoxTemplate") end
	-- (Across the top of the list, the filters under it.)
	-- (The tabs first, across the whole width, a thin line under them: their
	-- buttons made and placed by Fill. The search and the filters are the open tab's.)
	local tabsAnchor = CreateFrame("Frame", nil, host)
	tabsAnchor:SetPoint("TOPLEFT", banner, "BOTTOMLEFT", 0, -8)
	tabsAnchor:SetPoint("RIGHT", host, "RIGHT")
	tabsAnchor:SetHeight(26)
	local tabsLine = tabsAnchor:CreateTexture(nil, "ARTWORK")
	tabsLine:SetPoint("BOTTOMLEFT")
	tabsLine:SetPoint("BOTTOMRIGHT")
	tabsLine:SetHeight(1)
	tabsLine:SetColorTexture(1, 1, 1, 0.14)
	view.tabsAnchor = tabsAnchor
	view.box = box
	box:SetHeight(20)
	box:SetAutoFocus(false)
	box:SetPoint("TOPLEFT", tabsAnchor, "BOTTOMLEFT", 6, -10)
	box:SetPoint("RIGHT", host, "RIGHT", 0, 0)
	box:HookScript("OnTextChanged", function(self)
		local text = self:GetText()
		view.search = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
		Fill(view)
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	box.searchSkip = true
	-- (The filters under the search, left to right, each as wide as its words.)
	view.filters = {}
	for i, info in ipairs(FILTERS) do
		local chip = MakeChip(view, i)
		chip.key, chip.label = info[1], info[2]
		if i == 1 then
			chip:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -8)
		else
			chip:SetPoint("LEFT", view.filters[i - 1], "RIGHT", 6, 0)
		end
	end
	-- Sort, at the row's right end: on, gold, lists each section's rows by
	-- status (on or showing first, then ready, then off). Kept for next time
	-- (db.whySorted). Not on Recent, which is newest first.
	local sort = CreateFrame("Button", nil, host)
	sort:SetHeight(20)
	sort:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -8)
	sort.back = sort:CreateTexture(nil, "BACKGROUND")
	sort.back:SetAllPoints()
	sort.edge = sort:CreateTexture(nil, "BORDER")
	sort.edge:SetPoint("BOTTOMLEFT")
	sort.edge:SetPoint("BOTTOMRIGHT")
	sort.edge:SetHeight(1)
	local sortGlow = sort:CreateTexture(nil, "HIGHLIGHT")
	sortGlow:SetAllPoints()
	sortGlow:SetColorTexture(1, 1, 1, 0.06)
	sort.text = sort:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	sort.text:SetPoint("CENTER")
	sort.text:SetText(L["Sort by status"])
	sort:SetWidth(sort.text:GetStringWidth() + 22)
	sort:SetScript("OnClick", function()
		if ns.db then ns.db.whySorted = not ns.db.whySorted end
		Fill(view)
	end)
	sort:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Sort by status"], 1, 0.82, 0)
		GameTooltip:AddLine(L["On first, then ready, then off. Click again for the usual order."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	sort:SetScript("OnLeave", GameTooltip_Hide)
	view.sort = sort

	-- At the bottom: Inspect, the report, and how to read the list.
	local pick = ns.PanelButton(host)
	pick:SetSize(180, 24)
	pick:SetText(L["Pick a frame on screen"])
	pick:SetPoint("BOTTOMLEFT")
	pick:SetScript("OnClick", function()
		onPick()
		if not ns.whyPicking then ns.ToggleInspect() end
	end)
	local report = ns.PanelButton(host)
	report:SetSize(120, 24)
	report:SetText(L["Copy report"])
	report:SetPoint("LEFT", pick, "RIGHT", 8, 0)
	report:SetScript("OnClick", function() CopyReport(view) end)
	if extra then
		local button = ns.PanelButton(host)
		button:SetSize(extra[2], 24)
		button:SetText(extra[1])
		button:SetPoint("LEFT", report, "RIGHT", 8, 0)
		button:SetScript("OnClick", extra[3])
	end
	-- How to read the list: one short line, the rest in its tooltip (the open tab's).
	local hintArea = CreateFrame("Frame", nil, host)
	hintArea:SetPoint("BOTTOMLEFT", pick, "TOPLEFT", 0, 6)
	hintArea:SetPoint("RIGHT", host, "RIGHT")
	hintArea:SetHeight(HINT_HEIGHT)
	hintArea:EnableMouse(true)
	local hint = hintArea:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetAllPoints()
	hint:SetJustifyH("LEFT")
	hint:SetWordWrap(false)
	hintArea:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["How to read it"], 1, 0.82, 0)
		GameTooltip:AddLine(view.hintLong or "", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	hintArea:SetScript("OnLeave", GameTooltip_Hide)
	view.hint = hint
	view.hintText = L["Click a row for all its reasons and its settings. It keeps itself up to date: start a fight " ..
		"or target something and watch it change. A frame with parts lists them under it. Not in the list? Pick it on screen."]
	view.hintLong = view.hintText
	hint:SetText(L["Click a row for its reasons and settings. Not listed? Pick it on screen."])

	local scroll = CreateFrame("ScrollFrame", nil, host, "UIPanelScrollFrameTemplate")
	if ns.SkinScroll then ns.SkinScroll(scroll) end
	scroll:SetPoint("TOPLEFT", view.filters[1], "BOTTOMLEFT", 0, -8)
	scroll:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -SCROLL_ROOM, 24 + 8 + HINT_HEIGHT + 8) -- (over the hint and buttons)
	view.scroll = scroll
	local list = CreateFrame("Frame", nil, scroll)
	list:SetSize(1, 1)
	list.rows, list.headers = {}, {}
	scroll:SetScrollChild(list)
	view.list = list
	view.empty = host:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	view.empty:SetPoint("TOPLEFT", scroll, "TOPLEFT", 4, -16)
	view.empty:SetPoint("RIGHT", scroll, "RIGHT", -4, 0)
	view.empty:SetJustifyH("LEFT")
	view.note = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	view.note:SetJustifyH("LEFT")
	view.note:SetText(L["Only frames Cinematic fades are listed: the addons it knows, and the frames you add on Addons " ..
		"> Frames. For any other addon's frame, use Pick a frame on screen."])
	MakeDetail(view)

	-- The Calm Timer bar (placed by Fill, at the list's top while it runs):
	-- its time left, draining every frame; click it for its setting.
	local calmBar = CreateFrame("Button", nil, list)
	-- (Small: one line of words over a thin line draining, so it doesn't
	-- outshout the rows.)
	calmBar:SetHeight(20)
	calmBar.back = calmBar:CreateTexture(nil, "BACKGROUND")
	calmBar.back:SetAllPoints()
	calmBar.back:SetColorTexture(1, 1, 1, 0.03)
	local calmGlow = calmBar:CreateTexture(nil, "HIGHLIGHT")
	calmGlow:SetAllPoints()
	calmGlow:SetColorTexture(1, 0.82, 0, 0.08)
	calmBar.label = calmBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	calmBar.label:SetPoint("TOPLEFT", 10, -3)
	calmBar.label:SetText(L["Calm Timer"])
	calmBar.left = calmBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	calmBar.left:SetPoint("TOPRIGHT", -8, -3)
	calmBar.left:SetJustifyH("RIGHT")
	calmBar.track = calmBar:CreateTexture(nil, "ARTWORK")
	calmBar.track:SetPoint("BOTTOMLEFT", 10, 2)
	calmBar.track:SetHeight(2)
	calmBar.track:SetColorTexture(1, 1, 1, 0.08)
	calmBar.fill = calmBar:CreateTexture(nil, "OVERLAY")
	calmBar.fill:SetPoint("LEFT", calmBar.track, "LEFT")
	calmBar.fill:SetHeight(2)
	calmBar.fill:SetColorTexture(1, 0.82, 0, 0.55)
	calmBar:SetScript("OnClick", function()
		if not (ns.OpenSettingByKey and ns.OpenSettingByKey("calmTime")) then ns.OpenOptions("CineMode") end
	end)
	calmBar:Hide()
	view.calmBar = calmBar
	local function DrawCalm()
		local left, total = ns.CalmLeft()
		if not left then return end
		local full = ns.CalmFullLeft and ns.CalmFullLeft()
		if full and full < left then
			calmBar.left:SetText(L["%.0f sec (health and power full: ends in %.0f)"]:format(left, full))
		else
			calmBar.left:SetText(L["%.0f sec left"]:format(left))
		end
		local track = view.listWidth - 18
		local fill = track * (total > 0 and math.min(1, left / total) or 0)
		calmBar.fill:SetWidth(math.max(0.01, fill))
		calmBar.fill:SetShown(fill > 0.5)
	end

	-- Its widths, as wide as host is (the page's grows with the settings window).
	local function Resize()
		local width = host:GetWidth()
		if not width or width <= 1 then return end
		view.width, view.listWidth = width, width - SCROLL_ROOM
		local textWidth = width - 24 - TOGGLE_WIDTH - 10
		banner.title:SetWidth(textWidth)
		banner.text:SetWidth(textWidth)
		banner.now:SetWidth(textWidth)
		list:SetWidth(view.listWidth)
		view.note:SetWidth(view.listWidth - 8)
		calmBar:SetWidth(view.listWidth)
		calmBar.track:SetWidth(view.listWidth - 18)
	end
	host:HookScript("OnSizeChanged", function()
		Resize()
		Fill(view)
	end)

	local elapsedSince = 0
	ns.SetOnUpdate(host, function(_, elapsed)
		if not PageOn() then return end -- (the page off, under its off card)
		if ns.Flag(calmBar:IsShown()) then DrawCalm() end
		elapsedSince = elapsedSince + elapsed
		if elapsedSince > 0.5 then
			elapsedSince = 0
			Fill(view)
		end
	end)
	host:HookScript("OnShow", function()
		-- (Filled at once, and again as soon as UpdateFrames has noted the rows.)
		elapsedSince = 0.3
		Resize()
		Fill(view)
	end)
	host:HookScript("OnHide", function()
		if flash then flash:Hide() end
		-- (The other view, still open, looks at them again on its next fill.)
		why.LookAway()
	end)
	Resize()
	return view
end

local function MakeWindow()
	window = CreateFrame("Frame", "CinematicWhyWindow", UIParent, BackdropTemplateMixin and "BackdropTemplate")
	window:SetSize(WIDTH, HEIGHT)
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:EnableMouse(true)
	-- (Dragged by any empty part of it, out of the way of what you're looking at.)
	window:SetMovable(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		ns.DockChanges()
	end)
	if window.SetBackdrop then
		window:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
	end
	if ns.SkinWindow then ns.SkinWindow(window) end
	tinsert(UISpecialFrames, "CinematicWhyWindow") -- Escape closes it

	-- (The header as the Conflicts window's: "Cinematic" in gold, the title white under it.)
	local F = ns.FlatStyle
	local title, close
	if F then
		local brand = F.Text(window, "GameFontNormalHuge", "Cinematic", F.GOLD)
		brand:SetPoint("TOPLEFT", 16, -14)
		local font, size, flags = brand:GetFont()
		if font and size then brand:SetFont(font, math.floor(size * 1.4 + 0.5), flags) end
		title = F.Text(window, "GameFontNormalHuge", L["Why Is It Showing/Hiding?"], F.WHITE)
		title:SetPoint("TOPLEFT", brand, "BOTTOMLEFT", 0, -4)
		close = F.Button(window, "x", nil, function() window:Hide() end)
		close.text:SetFontObject("GameFontHighlightLarge")
		close:SetSize(28, 28)
		close:SetPoint("TOPRIGHT", -6, -6)
	else
		title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		title:SetPoint("TOPLEFT", 16, -14)
		title:SetText(L["Why Is It Showing/Hiding?"])
		close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
		if ns.SkinClose then ns.SkinClose(close) end
		close:SetPoint("TOPRIGHT", -2, -2)
	end
	-- (The log panel stays up where it was with the window shut, docked again with it.)
	window:SetScript("OnHide", function()
		window:StopMovingOrSizing()
		ns.DockChanges()
	end)
	window:HookScript("OnShow", function() ns.DockChanges() end)

	local host = CreateFrame("Frame", nil, window)
	host:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
	host:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -16, 14)
	windowView = MakeView(host, function()
		window:Hide()
		ns.whyBackToWindow = true -- (stopped by hand, it comes back here: Why.lua)
	end, { L["Log"], 100, function() ns.ShowChanges(nil, true, true) end })
end

-- For the dev copy's test run (WhyTest.lua): the window up at a tab (and a
-- row open), and a tab's rows as Copy report has them.
function ns.WhyWindowTab(tab, openKey, filter, openParent)
	ns.ShowWhyWindow()
	if not windowView then return end
	windowView.tab, windowView.filter, windowView.openKey, windowView.openParent = tab, filter or "all", openKey, openParent
	windowView.openedAt = nil
	Fill(windowView)
	-- (Opened at a row: the list scrolled to it, or it was open out of sight.)
	local scroll = windowView.scroll
	if openKey and windowView.openedAt then
		if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
		local most = math.max(0, (windowView.list:GetHeight() or 0) - (scroll:GetHeight() or 0))
		scroll:SetVerticalScroll(math.min(windowView.openedAt, most))
	end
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
-- The window's top line as it reads now (its likely cause), for the offline checks.
function ns.WhyVerdict()
	return windowView and windowView.verdictLine
end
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
	if ns.whyPicking then ns.ToggleInspect() end
	why.LookAway()
end

-- The Help hub's "Why Is It Showing?" page: the window's list, as wide as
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
	local title = kit.Label(content, "GameFontNormalLarge", L["Why Is It Showing?"])
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, L["Every frame Cinematic fades, its cameras and its cards, and why each is doing what it is right now. " ..
		"Recent lists what came and went."])
	local switch = kit.PageSwitch(content, "whyPage", L["Enable Page"],
		L["Turns this page, the /cine why window and Pick a frame on or off."], intro, SwitchedOff)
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
	local view = MakeView(host, function()
		AwayWithSettings()
		ns.whyBackToWindow = nil -- (stopped by hand: nothing to come back to)
	end, { L["Open as a window"], 150, function()
		AwayWithSettings()
		ns.ShowWhyWindow()
	end })
	view.away = AwayWithSettings
	-- (Made as the page first shows: the list's OnShow (filled at once) run as
	-- if shown after, its hook being set only now. Hidden, it runs as it shows.)
	host:Hide()
	host:Show()
	end
	ns.LazyPageBody(canvas, "Why showing", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Why showing", L["Why Is It Showing?"])
end
