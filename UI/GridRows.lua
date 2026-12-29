-- The frames tables' rows as dropdowns (Options.lua's ShowTable: Standard
-- Frames, Gamepad, Chat): an Always box, a dropdown of the fights and one
-- of the places (each ticked item shows the row: all joined by OR, as the
-- columns were) and an Edit button. The ticks are the lists the
-- columns always were (combatShow, worldShow...), so saved settings and
-- profiles are as they were. Edit shows the row as a rule (db.frameRules,
-- ns.CompileRule) in the rule editor here: one still just the dropdowns'
-- words joined by OR goes back into them as it closes; one with more (AND,
-- NOT, other words) is the row's rule, shown in its place, its words in
-- their groups' colours.

local ADDON_NAME, ns = ...
local L = ns.L

local function Colored(color, text)
	return ("|cff%02x%02x%02x%s|r"):format(color[1] * 255, color[2] * 255, color[3] * 255, text)
end

-- Each camera a rule can name (Frames.lua's ns.RULE_CAMERAS), by its name:
-- { word, name }.
function ns.RuleCameraList()
	local names = { chatcam = L["Chat Cam"] }
	for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do names[cam[1]] = cam[2] end
	local list = {}
	for _, cam in ipairs(ns.RULE_CAMERAS) do
		list[#list + 1] = { cam[1], cam[2] and names[cam[2]] or cam[3] and L[cam[3]] or L["A camera script"] }
	end
	return list
end
-- The rule's words as groups, flat: { name, colour, { { word, label, pick? }... }, colorOnly? }
-- per category of UI/RuleCatalog.lua (the Units category as one group per unit, named
-- Target, Mouse over and Focus as the editor's old lines were), every context's words.
-- For the words' colors (FieldColor, ns.ColoredRule) and the tests; the rule editor
-- (UI/RuleEditor.lua) draws from the catalog itself. 2026-11-25.
local UNIT_GROUP_NAMES = { target = "Target", hover = "Mouse over", focus = "Focus" }
function ns.RulePieces()
	local groups = { { L["Logic"], { 1, 1, 1 }, { { "and", "AND" }, { "or", "OR" }, { "not", "NOT" }, { "(", "(" },
		{ ")", ")" } } } }
	for _, cat in ipairs(ns.RuleCatalog()) do
		if cat.units then
			for i, unit in ipairs(cat.units) do
				local pieces = {}
				for _, sec in ipairs(unit.sections) do
					for _, e in ipairs(sec.words) do pieces[#pieces + 1] = { e.w, e.l, pick = e.pick and true or nil } end
				end
				groups[#groups + 1] = { L[UNIT_GROUP_NAMES[unit.key]], cat.color, pieces,
					colorOnly = i == 1 and cat.colorOnly or nil }
			end
		else
			local pieces = {}
			for _, sec in ipairs(cat.sections) do
				for _, e in ipairs(sec.words) do pieces[#pieces + 1] = { e.w, e.l, pick = e.pick and true or nil } end
			end
			local colorOnly = cat.colorOnly
			if cat.key == "camera" then -- (the cam_ words: Which camera... inserts camera:<key> now)
				colorOnly = {}
				for _, cam in ipairs(ns.RULE_CAMERAS or {}) do colorOnly[#colorOnly + 1] = cam[1] end
			end
			groups[#groups + 1] = { cat.name, cat.color, pieces, colorOnly = colorOnly,
				tooltipOnly = cat.only and cat.only.tooltip and true or nil }
		end
	end
	return groups
end
-- Each situation's colour (a field of the rules' facts: aliases share it).
local fieldColor
local function FieldColor(field)
	if not fieldColor then
		fieldColor = { always = { 1, 0.82, 0 }, never = { 1, 0.82, 0 } }
		for _, group in ipairs(ns.RulePieces()) do
			for _, piece in ipairs(group[3]) do
				local field = ns.RULE_WORDS[piece[1]]
				if field then fieldColor[field] = group[2] end
				local pick = type(piece.pick) == "table" and piece.pick or {} -- (a function: made when clicked)
				for _, picked in ipairs(pick) do -- (a menu's words: its line's colour too)
					fieldColor[ns.RULE_WORDS[picked[1]] or picked[1]] = group[2]
				end
			end
			for _, word in ipairs(group.colorOnly or {}) do -- (old words, out of the editor: its line's colour)
				fieldColor[ns.RULE_WORDS[word] or word] = group[2]
			end
		end
	end
	return fieldColor[field]
end
local LOGIC_COLOR, UNKNOWN_COLOR = { 0.7, 0.7, 0.7 }, { 1, 0.38, 0.38 }

-- A rule's text with each word in its group's colour (one the rules don't
-- know red), the logic grey, for showing.
local VALUE_COLOR, NAME_COLOR = { 0.95, 0.8, 0.55 }, { 0.6, 0.6, 0.6 }
local function ColoredWords(text)
	-- (A word, then what's up to the next: spaces, brackets and signs, a | doubled to show as one.)
	return (text:gsub("([%w_]*)([^%w_]*)", function(word, between)
		local lower = word:lower()
		local color = (lower == "and" or lower == "or" or lower == "not") and LOGIC_COLOR
			or FieldColor(ns.RULE_WORDS[lower]) or UNKNOWN_COLOR
		word = word ~= "" and Colored(color, word) or ""
		between = between:find("%S") and Colored(LOGIC_COLOR, (between:gsub("|", "||"))) or between
		return word .. between
	end))
end
-- A value word (axis:value, RuleAxes.lua): its color, with each value's
-- name after it in grey where one is known ("zone:1453 (Stormwind City)").
local function ColoredValueWord(axis, value)
	local known = ns.RULE_AXES and ns.RULE_AXES[axis:lower()]
	local shown = Colored(known and VALUE_COLOR or UNKNOWN_COLOR, (axis .. ":" .. value):gsub("|", "||"))
	if not known then return shown end
	-- (A quoted value is one; else commas list several.)
	local values = {}
	local quoted = value:match('^"(.*)"$')
	if quoted then
		values[1] = quoted
	else
		for one in value:gmatch("[^,]+") do values[#values + 1] = one end
	end
	local names = {}
	for _, one in ipairs(values) do
		local name = ns.AxisValueName and ns.AxisValueName(axis:lower(), one:lower())
		if name then names[#names + 1] = name end
	end
	return #names > 0 and (shown .. " " .. Colored(NAME_COLOR, "(" .. table.concat(names, ", ") .. ")")) or shown
end
local function ColoredValues(text)
	local out, i = {}, 1
	while i <= #text do
		local s1, e1, a1, v1 = text:find('([%w_]+):("[^"]*")', i)
		local s2, e2, a2, v2 = text:find("([%w_]+):([%w_,%.%-']*)", i)
		local s, e, axis, value = s1, e1, a1, v1
		if s2 and (not s1 or s2 < s1) then s, e, axis, value = s2, e2, a2, v2 end
		if not s then break end
		out[#out + 1] = ColoredWords(text:sub(i, s - 1))
		out[#out + 1] = ColoredValueWord(axis, value)
		i = e + 1
	end
	out[#out + 1] = ColoredWords(text:sub(i))
	return table.concat(out)
end
function ns.ColoredRule(text)
	local out, i = {}, 1
	while i <= #text do
		-- (A word's [secs:n]: grey as the logic, never read as an axis:value.)
		local s, e = text:find("%b[]", i)
		if not s then break end
		out[#out + 1] = ColoredValues(text:sub(i, s - 1))
		out[#out + 1] = Colored(LOGIC_COLOR, (text:sub(s, e):gsub("|", "||")))
		i = e + 1
	end
	out[#out + 1] = ColoredValues(text:sub(i))
	return table.concat(out)
end

-- A row's ticks as a rule: the ticked words joined by OR, always first
-- with Always on (the rest kept, for when it's off again); never with none.
-- (alone: the row's fight is the fight alone, ns.RuleFightAlone; else In combat has the Calm Timer in it.)
function ns.GridRule(always, words, alone)
	local text = ns.TicksText(words, alone)
	if always then return text ~= "" and "always or " .. text or "always" end
	return text ~= "" and text or "never"
end

-- A rule read back into a row: words joined by OR, each one of the grid's
-- (grid: field -> true; target is enemy and friendly both), brackets
-- allowed. Gives always, and the fields ticked (field -> true); or nil and why not.
-- (Some ticks say more than their word, and read back only as ns.TicksText writes them. The target ticks count out of
-- fights only: "(enemy and nocombat)", "(enemy and not combat)" where the fight is the fight alone (alone:
-- ns.RuleFightAlone). In combat has the Calm Timer in it but there: "combat or calm". Cities isn't on a flight path:
-- "(city and not taxi)", or that alone with no brackets, as Migrations.lua leaves it. A bare one is a tick only beside a tick
-- that covers the rest; so is a target one from before 2026-12-29, "(enemy and (calm or not combat))": it counts in the Calm
-- Timer.)
local TARGET_WORDS = { enemy = true, friendly = true, target = true }
local PLACE_WORDS = { city = true, inn = true }
local QUIET_ALONE = "%(%s*(%a+)%s+[Aa][Nn][Dd]%s+[Nn][Oo][Tt]%s+[Cc][Oo][Mm][Bb][Aa][Tt]%s*%)"
local QUIET = "%(%s*(%a+)%s+[Aa][Nn][Dd]%s+[Nn][Oo][Cc][Oo][Mm][Bb][Aa][Tt]%s*%)"
local GROUND = "%(%s*(%a+)%s+[Aa][Nn][Dd]%s+[Nn][Oo][Tt]%s+[Tt][Aa][Xx][Ii]%s*%)"
local MOVED = "%(%s*(%a+)%s+and%s+%(calm or not combat%)%s*%)"
function ns.ReadGridRule(whole, grid, alone)
	local always, ticked, n = false, {}, 0
	local bare, barePlace, fight, calm, moved
	local text = whole:match("^%s*%a+%s+[Aa][Nn][Dd]%s+[Nn][Oo][Tt]%s+[Tt][Aa][Xx][Ii]%s*$") and "(" .. whole .. ")" or whole
	text = text:gsub(alone and QUIET_ALONE or QUIET, function(word)
		return TARGET_WORDS[word:lower()] and " " .. word .. "_quiet " or nil
	end)
	text = text:gsub(MOVED, function(word)
		if not TARGET_WORDS[word:lower()] then return nil end
		moved = true
		return " " .. word .. "_quiet "
	end)
	text = text:gsub(GROUND, function(word)
		return PLACE_WORDS[word:lower()] and " " .. word .. "_quiet " or nil
	end)
	local i = 1
	while i <= #text do
		local c = text:sub(i, i)
		if c:find("[%s()]") then
			i = i + 1
		elseif c == "[" then
			return nil, L["the dropdowns have no [secs:n]"]
		else
			local token = text:match("^[%w_]+", i) or text:match("^[&|!]+", i)
			if not token then return nil, (L["can't read \"%s\""]):format(c) end
			i = i + #token
			local lower = token:lower()
			if lower == "and" or lower == "not" or token:find("^[&!]") then
				return nil, L["the dropdowns only join with OR"]
			end
			-- (Words and ORs take turns, a word first and last.)
			n = n + 1
			local isOr = lower == "or" or lower:find("^|+$") ~= nil
			if (n % 2 == 1) == isOr then return nil, L["it isn't finished"] end
			if not isOr then
				local quiet = lower:match("^(%a+)_quiet$")
				local field = ns.RULE_WORDS[quiet or lower]
				if TARGET_WORDS[field] and not quiet then bare = token end
				if PLACE_WORDS[field] and not quiet then barePlace = token end
				if field == "combat" then fight = token end
				if not field then
					return nil, (L["\"%s\" isn't a word it knows"]):format(token)
				elseif field == "always" then
					always = true
				elseif field == "target" and grid.enemy and grid.friendly then
					ticked.enemy, ticked.friendly = true, true
				elseif field == "calm" and not alone and not grid.calm then
					calm = token -- (In combat's, below)
				elseif field ~= "never" then
					if not grid[field] then return nil, (L["\"%s\" isn't in the dropdowns"]):format(quiet or token) end
					ticked[field] = true
				end
			end
		end
	end
	if n == 0 then return false, ticked end -- (blank: nothing ticked, so never)
	if n % 2 == 0 then return nil, L["it isn't finished"] end
	-- (Brackets matched, or the rules can't read it either.)
	local _, err = ns.CompileRule(whole)
	if err then return nil, err end
	if calm and not fight then return nil, (L["\"%s\" isn't in the dropdowns"]):format(calm) end
	if fight and not (alone or calm or ticked.calm or always) then
		return nil, (L["\"%s\" is the fight alone, the dropdowns' has the Calm Timer too"]):format(fight)
	end
	if moved and not (always or ticked.combat or ticked.calm) then return nil, L["the dropdowns only join with OR"] end
	if bare and not (always or ticked.combat) then
		return nil, (L["\"%s\" counts in fights too, the dropdowns' doesn't"]):format(bare)
	end
	if barePlace and not (always or ticked.world) then
		return nil, (L["\"%s\" counts on flight paths too, the dropdowns' doesn't"]):format(barePlace)
	end
	return always, ticked
end

-- A button with a down arrow at its right (in both menu looks), small text
-- at the left: what a dropdown has ticked. The arrow greys while disabled.
function ns.GridMenuButton(parent, width)
	local button = ns.PanelButton(parent)
	-- (Its column's width, its words cut to it: a panel button grows to its
	-- words (Skin.lua's FitWords), and German's "Außerhalb des Kampfes" ran
	-- the Letterbox Combat cell 32 px wide, off its heading and over the
	-- Target cell, the Menu Lab 2026-12-06.)
	button.keepWidth = true
	button:SetSize(width, 20)
	local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetWordWrap(false)
	button:SetFontString(text)
	button:SetNormalFontObject("GameFontHighlightSmall")
	button:SetDisabledFontObject("GameFontDisableSmall")
	text:ClearAllPoints()
	text:SetPoint("LEFT", 6, 0)
	text:SetPoint("RIGHT", -16, 0)
	text:SetJustifyH("LEFT")
	local arrow = button:CreateTexture(nil, "OVERLAY")
	arrow:SetSize(14, 14)
	arrow:SetPoint("RIGHT", -2, -2)
	arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	button:HookScript("OnDisable", function() arrow:SetDesaturated(true) arrow:SetAlpha(0.4) end)
	button:HookScript("OnEnable", function() arrow:SetDesaturated(false) arrow:SetAlpha(1) end)
	return button
end

-- A menu of entries ({ text, isOn(), toggle(), enabled() or nil, tip or nil })
-- under owner, with All (or Clear, once all are ticked) at the top, unless
-- plain; kept open for ticking more. changed(): after any tick. Nil where
-- the client has no menus (MenuUtil): ns.GRID_MENUS says so.
ns.GRID_MENUS = MenuUtil and MenuUtil.CreateContextMenu and true or false
function ns.TickMenu(owner, entries, changed, plain)
	if not ns.GRID_MENUS then return end
	local keep = MenuResponse and MenuResponse.Refresh
	local function Usable(entry) return not entry[4] or entry[4]() end
	local function AllOn()
		for _, entry in ipairs(entries) do
			if Usable(entry) and not entry[2]() then return false end
		end
		return true
	end
	ns.ContextMenu(owner, function(_, root)
		if not plain then
			local top = root:CreateButton(AllOn() and L["Clear"] or L["All"], function()
				local on = not AllOn()
				for _, entry in ipairs(entries) do
					if Usable(entry) and entry[2]() ~= on then entry[3]() end
				end
				changed()
				return keep
			end)
			-- (Its text again each time the menu refreshes, as ticks change it.)
			if top and top.AddInitializer then
				top:AddInitializer(function(button)
					local text = button.fontString or (button.GetFontString and button:GetFontString())
					if text then text:SetText(AllOn() and L["Clear"] or L["All"]) end
				end)
			end
			ns.MenuDivider(root)
		end
		for _, entry in ipairs(entries) do
			local box = root:CreateCheckbox(entry[1], entry[2], function()
				entry[3]()
				changed()
				return keep
			end)
			if box and entry[4] and box.SetEnabled then box:SetEnabled(entry[4]()) end
			if box and entry[5] and box.SetTooltip then
				box:SetTooltip(function(tooltip) tooltip:AddLine(entry[5], 1, 1, 1, true) end)
			end
		end
	end)
end

-- The rule editor itself (ns.OpenRuleEditor): UI/RuleEditor.lua since 2026-11-25.
-- target: { label, the row's name; Text(), its rule now (the ticks' while it has none);
-- SetText(text), as it's typed; Close(text), as it closes (back into the dropdowns if it
-- reads, else kept as the row's rule); ResetToGrid(), drop the rule for the ticks it had;
-- grid, the words its dropdowns hold: nil for a row without; follow (nil: none): { key;
-- choices(); leader(); set(key) }; context (nil: worked out from key, RuleCatalog.lua) }.
-- Only label, Text and Close are needed (known error rule-editor-optional-callback).

-- Whether key's a raid-style party frames' row, which follows the raid
-- frames' on purpose. (Frames.lua loads after this: looked up when asked.)
local function RaidStyleFollower(key)
	for _, partyKey in pairs(ns.RAID_STYLE_PARTY or {}) do
		if partyKey == key then return true end
	end
	return false
end

-- The rule word for each column's list (FRAME_COLUMNS' third field).
local LIST_WORD = { combatShow = "combat", enemyShow = "enemy", friendlyShow = "friendly", bgShow = "bg",
	worldShow = "world", cityShow = "city", groupShow = "group", instanceShow = "instance" }
-- The words a list row's dropdowns hold, for ns.ReadGridRule.
-- (No calm: the Calm Timer is the fight still, In combat's, since 2026-11-10.)
local GRID = {}
for _, word in pairs(LIST_WORD) do GRID[word] = true end

-- The dropdowns, by number (a grid has some of them: ns.GRID_COMBAT...),
-- each in its colour (as the editor has them), and what its tip says.
local MENU_GROUPS = {
	{ heading = "Combat", color = { 1, 0.45, 0.4 }, help = "Shown while you're in a fight." },
	{ heading = "Target", color = { 1, 0.65, 0.25 }, help = "Shown while you have one of these targeted." },
	{ heading = "Location", color = { 0.45, 0.75, 1 },
		help = "Shown the whole time while you're in any of these (Grouped means in a party or raid)." },
}
ns.GRID_COMBAT, ns.GRID_TARGET, ns.GRID_LOCATION = 1, 2, 3
local MENU_COLS = { "combat", "target", "location" } -- (the layout check's column names)
-- Which dropdown each list's in (the rest: Location).
local LIST_GROUP = { combatShow = 1, enemyShow = 2, friendlyShow = 2 }
local FOLLOW_COLOR = { 0.79, 0.73, 1 }
-- The targets' names in a menu (the rest are their columns').
local MENU_NAMES = { combatShow = "In combat", enemyShow = "Enemy targeted", friendlyShow = "Friend targeted" }

-- Across a row, from the label's end: Always, the dropdowns, Edit. (Its
-- icons: Media/make_quill.py, Media/make_grid_icon.py.)
local ALWAYS_W, MENU_W, RULE_W, GAP = 40, 96, 22, 2
-- (For rows lined up with the Always column without a grid of their own:
-- the Addons page's supported addons' switches.)
ns.GRID_ALWAYS_W, ns.GRID_GAP = ALWAYS_W, GAP
local EDIT_ICON = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\Quill"
local GRID_ICON = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\GridIcon"
-- The dot at the end of a row's name (room kept for it in the label).
ns.GRID_DOT_ROOM = 18

-- What a dropdown says: -, the one ticked, All or how many.
-- (allText: a list's own word for all ticked, the CDM scene's "Any time".)
local function Summary(names, total, color, allText)
	if #names == 0 then return "|cff808080-|r" end
	if #names == 1 then return Colored(color, names[1]) end
	if #names == total then return Colored(color, allText or L["All"]) end
	return Colored(color, (L["%d of %d"]):format(#names, total))
end

-- Where a grid's columns go across a row, labelWidth in. layout: { groups,
-- the dropdowns it has ({ 1, 2, 3 } when nil); always = false: no Always
-- column; edit: that column; menuW: the dropdowns' width (nil: MENU_W) }.
local function Columns(layout)
	local menuW = layout.menuW or MENU_W
	local x, cols = 0, { menus = {}, menuW = menuW }
	if layout.always ~= false then
		cols.always = x
		x = x + ALWAYS_W + GAP
	end
	for _, g in ipairs(layout.groups or { 1, 2, 3 }) do
		cols.menus[g] = x
		x = x + menuW + GAP
	end
	cols.menusEnd = x
	if layout.edit then
		cols.edit = x
		x = x + RULE_W
	end
	cols.width = x
	return cols
end
-- How wide a grid's columns are (the label's not counted).
function ns.GridWidth(layout) return Columns(layout).width end
-- The Show in tables (ns.GridTable): their columns, and what's taken off the
-- names, so they still fit beside the scrollbar. (The CineMode column is gone,
-- 2026-11-15: its 46 shared out to the dropdowns, 15 each.)
local TABLE_LAYOUT, TABLE_LABEL_TRIM = { edit = true, menuW = MENU_W + 15 }, 12
-- (For rows laid out under a table's, lined up with its columns: the Game
-- Frames page's unit frame parts.)
ns.GRID_TABLE_LAYOUT, ns.GRID_TABLE_LABEL_TRIM = TABLE_LAYOUT, TABLE_LABEL_TRIM
-- Combat and Location columns only, and the Edit button (no Always or
-- Target): a row that says where and whether in fights, the Minimap page's
-- Nearby Dots and Tracking. (No Edit till 2026-11-29: every other Show in
-- row has one, the user asked where it was. RowOnNow reads its rule.)
ns.GRID_PLACE_COMBAT_LAYOUT = { always = false, groups = { 1, 3 }, edit = true }
-- (The same with Always first and the Edit button for a rule: the Shoulder
-- Cam's Turn to your target, whose rule may want words the dropdowns lack,
-- e.g. targetdead.)
ns.GRID_PLACE_COMBAT_EDIT_LAYOUT = { groups = { 1, 3 }, edit = true }
-- How wide one is, whole, for names labelWidth wide.
function ns.GridTableWidth(labelWidth)
	return labelWidth - TABLE_LABEL_TRIM + ns.GridWidth(TABLE_LAYOUT)
end

-- The headings over a grid's columns: at top's top left, labelWidth in
-- (kit.FrameHeading's height, kit.headingHeight). Gives them, to show and hide.
function ns.GridHeadings(kit, parent, top, labelWidth, layout)
	local cols, made = Columns(layout), {}
	local function Heading(text, x, width, color, col)
		local heading = kit.FrameHeading(parent, text)
		heading.layoutHead = col -- (its column, for the layout check: Style/PageShots.lua)
		-- (A word wider than its column (Italian "Sempre" in Always' 40) reaches
		-- up to 8 past each side, centered, where the next column's menus
		-- leave a margin, not cut to "Semp...". Measured once, as it's made.)
		local over = math.min(16, math.max(0, math.ceil(tonumber(heading:GetUnboundedStringWidth()) or 0) + 2 - width))
		heading:SetWidth(width + over)
		heading:SetPoint("TOPLEFT", top, "TOPLEFT", labelWidth + x - over / 2, 0)
		if color then heading:SetTextColor(color[1], color[2], color[3]) end
		made[#made + 1] = heading
	end
	if cols.always then Heading(layout.alwaysHeading or L["Always"], cols.always, ALWAYS_W, nil, "always") end
	for g, group in ipairs(MENU_GROUPS) do
		if cols.menus[g] then Heading(L[group.heading], cols.menus[g], cols.menuW, group.color, MENU_COLS[g]) end
	end
	return made
end

-- A text button the width of the dropdowns, for the row's rule in their place.
local function RuleButton(row, width)
	local button = ns.PanelButton(row)
	-- (Its width, its words cut to it: a panel button grows to its words
	-- (Skin.lua's FitWords), and a long rule ran it over the Edit button and
	-- 6 px past the Nameplates Target tab's box, /cine debug sweep boxes
	-- 2026-12-06.)
	button.keepWidth = true
	button:SetSize(width, 20)
	local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetWordWrap(false)
	button:SetFontString(text)
	text:ClearAllPoints()
	text:SetPoint("LEFT", 6, 0)
	text:SetPoint("RIGHT", -6, 0)
	text:SetJustifyH("LEFT")
	return button
end

-- One row of a grid, in a frame the caller places with its label (drawn by
-- the caller, labelWidth wide, to the row's left). kit: the page helpers
-- (Options.lua's Tooltip, Refresh, controls, RecordKey...). spec:
--   always = { isOn(), set(value), tip } (nil: an empty cell);
--   cine = { isOn(), set(value), tip }: the CineMode column's (nil: an empty cell);
--   menus = { [dropdown] = { { name, isOn(), toggle(), usable() or nil, tip }... } };
--   follow = { key(), choices() giving { { key, label }... }: the rows it
--     may follow, picked in the rule editor } (nil: none): following one, it
--     shows "Follows <row>" where its rule would be, and shows as that row does;
--   rule = { key(), label(), grid (the dropdowns' words, for ns.ReadGridRule;
--     nil: a rule just stays), words(), apply(always, ticked), changed(key) } (nil: no Edit);
--   enabled() (nil: usable): whether its client has it and the like;
--   cells() (nil: "full"): "full", "always" (just Always) or "none" (a row reused);
--   changed(): after any change; band: its number (every other one lighter,
--     the band across the label too);
--   dot = true: a dot at the label's end, green while it'd show now (from its
--     rule, else liveRule(): its ticks as a rule, for a row whose ticks aren't
--     the rules' words, else its rule.grid words).
-- The row's Refresh and SetEnabled are the page's (it goes in kit.controls).
function ns.GridRow(kit, parent, labelWidth, layout, spec)
	if ns.PageBuildStep then ns.PageBuildStep() end -- (a settings page made ahead: may stop here till the next frame)
	local cols = Columns(layout)
	local Tooltip, Refresh = kit.Tooltip, kit.Refresh
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(cols.width, 24)
	local function Changed()
		if spec.changed then spec.changed() end
		Refresh()
	end
	local rule = spec.rule
	local function RuleKey() return rule and rule.key() end
	local function RuleOf(key)
		local rules = key and ns.GetDB().frameRules
		local text = rules and rules[key]
		return type(text) == "string" and text:find("%S") and text or nil
	end
	local function Rule() return RuleOf(RuleKey()) end
	-- (Its id, its rule's key: /cine find row:<key> and the Why window's links
	-- find the row by it, Options.lua's search index; its tooltips show it.)
	row.RowId = RuleKey
	local function SetRule(text)
		local db = ns.GetDB()
		db.frameRules = db.frameRules or {}
		-- (A row with a default rule: cleared is "", else the default comes
		-- back as the settings are next set up: Core's EnsureTables.)
		if text == nil and ns.RULE_DEFAULTS[RuleKey()] then text = "" end
		db.frameRules[RuleKey()] = text
		if rule.changed then rule.changed(RuleKey()) end
	end
	local function AlwaysOn() return spec.always and spec.always.isOn() and true or false end

	-- (row:SetBand(n): its number again, for a row laid out afresh.)
	if spec.band then
		local band = row:CreateTexture(nil, "BACKGROUND", nil, -8)
		band:SetPoint("TOPLEFT", row, "TOPLEFT", -labelWidth, 1)
		band:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, -1)
		function row:SetBand(n)
			self.bandAlpha = n % 2 == 1 and 0.05 or 0.02 -- (the Addons page's test reads it)
			band:SetColorTexture(1, 1, 1, self.bandAlpha)
		end
		row:SetBand(spec.band)
	end
	local live
	if spec.dot then
		live = row:CreateTexture(nil, "OVERLAY")
		live:SetSize(10, 10)
		live:SetPoint("RIGHT", row, "LEFT", -6, 0)
		local hover = CreateFrame("Frame", nil, row)
		hover:SetSize(16, 16)
		hover:SetPoint("CENTER", live, "CENTER")
		hover:EnableMouse(true)
		Tooltip(hover, L["Green means it would show in CineMode now, gray means hidden, and no dot means the rule isn't finished."])
		-- (spec.dotInfo(): more lines under it, from the row's frames, only when
		-- hovered: the addon rows' fight counts, ns.AddonFightLines.)
		if spec.dotInfo then
			hover:HookScript("OnEnter", function()
				local lines = spec.dotInfo()
				if not lines then return end
				for _, line in ipairs(lines) do GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true) end
				GameTooltip:Show()
			end)
		end
	end

	local always
	if spec.always and cols.always then
		always = ns.SkinCheck(CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate"))
		always:SetSize(26, 26)
		always:SetPoint("LEFT", cols.always + (ALWAYS_W - 26) / 2, 0)
		always.layoutCell = "always" -- (under its heading: the layout check, Style/PageShots.lua)
		always:SetScript("OnClick", function(self)
			spec.always.set(self:GetChecked() and true or false)
			Changed()
		end)
		always.Refresh = function(self) self:SetChecked(AlwaysOn()) end -- (/cine debug sweep, Dev/Sweep.lua)
		Tooltip(always, spec.always.tip)
	end

	-- The dropdowns, each its items' ticks.
	local menus = {}
	for g, group in ipairs(MENU_GROUPS) do
		local entries = spec.menus and spec.menus[g]
		if cols.menus[g] and entries and #entries > 0 then
			local color, heading, help = group.color, L[group.heading], spec.help and spec.help[g] or L[group.help]
			local button = ns.GridMenuButton(row, cols.menuW)
			button:SetPoint("LEFT", cols.menus[g], 0)
			button.layoutCell = MENU_COLS[g]
			button:SetSkinEdge(color[1], color[2], color[3], 0.45)
			button:SetScript("OnClick", function(self) ns.TickMenu(self, entries, Changed) end)
			button.sweepTicks, button.sweepChanged = entries, Changed -- (/cine debug sweep: its ticks, Dev/Sweep.lua)
			button.Refresh = function(self)
				local on = {}
				for _, entry in ipairs(entries) do
					if entry[2]() then on[#on + 1] = entry[1] end
				end
				self:SetText(Summary(on, #entries, color, entries.allText))
				self.tip = #on > 0 and table.concat(on, ", ") or L["Nothing ticked"]
			end
			button:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(heading, 1, 1, 1)
				GameTooltip:AddLine(self.tip, color[1], color[2], color[3], true)
				GameTooltip:AddLine(help, 0.8, 0.8, 0.8, true)
				GameTooltip:Show()
			end)
			button:SetScript("OnLeave", GameTooltip_Hide)
			menus[#menus + 1] = button
		end
	end

	-- The row it follows (db.rowFollow), picked in the rule editor: all of
	-- that row's settings, none of its own (kept for when it stops).
	local function Leader() return spec.follow and ns.RowLeader(spec.follow.key()) end
	local function LeaderLabel(key)
		for _, choice in ipairs(spec.follow.choices()) do
			if choice[1] == key then return choice[2] end
		end
		return key
	end
	local function SetLeader(key)
		ns.SetRowLeader(spec.follow.key(), key)
		Changed()
	end

	-- Its own Opacity while hidden (db.rowHiddenAlpha, 0-1; nil: the CineMode
	-- tab's, or the row it follows's), picked in the rule editor.
	local function OwnOpacity()
		local own = spec.hiddenAlpha and ns.GetDB().rowHiddenAlpha
		return own and own[spec.hiddenAlpha.key()]
	end
	local function SetOwnOpacity(value)
		ns.GetDB().rowHiddenAlpha[spec.hiddenAlpha.key()] = value
		ns.BumpSettings()
		Changed()
	end
	-- (What it gets with no value of its own, the editor's "Same": the row it
	-- follows's own, else the CineMode tab's, as Frames.lua ns.RowHiddenAlpha
	-- draws it. Never its own. Offline hiddenalphaeditormatrix.lua.)
	local function SameOpacity()
		local key = spec.hiddenAlpha and spec.hiddenAlpha.key()
		local leader = key and ns.FollowKey and ns.FollowKey(key)
		if leader and leader ~= key and ns.RowHiddenAlpha then return ns.RowHiddenAlpha(leader) end
		return ns.TabHiddenAlpha and ns.TabHiddenAlpha() or ns.GetDB().hiddenAlpha or 0
	end
	-- (Its rule's tooltip: the line for an opacity of its own, or the row
	-- it follows's when that isn't the CineMode tab's.)
	local function AddOpacityLine()
		local value = OwnOpacity()
		if value == nil and spec.hiddenAlpha and Leader() then
			value = SameOpacity()
			if value == (ns.TabHiddenAlpha and ns.TabHiddenAlpha() or ns.GetDB().hiddenAlpha or 0) then value = nil end
		end
		if value then
			GameTooltip:AddLine((L["Opacity while hidden: %d%%"]):format(math.floor(value * 100 + 0.5)), 1, 0.82, 0, true)
		end
	end

	-- The rule: in text mode, shown where Always and the dropdowns were (a
	-- click opens the editor), its edge red while it doesn't read (the
	-- ticks decide then); Edit opens the editor, Grid puts it back.
	local ruleText, edit
	-- (Its dropdowns' ticks as a rule, and a rule read back into them: ns.TicksText's, by how the row reads a fight.)
	local function GridText() return ns.GridRule(AlwaysOn(), rule.words(), ns.RuleFightAlone(RuleKey())) end
	local function ReadGrid(text) return ns.ReadGridRule(text, rule.grid, ns.RuleFightAlone(RuleKey())) end
	if rule and cols.edit then
		ruleText = RuleButton(row, cols.menusEnd - GAP)
		ruleText:SetPoint("LEFT", 0, 0)
		local function Target()
			ns.CloseRuleEditor()
			local before = Rule()
			-- (No rule yet: its dropdowns' or ticks' words to start from; none ticked, blank.)
			local ticksRule = not rule.grid and spec.liveRule and spec.liveRule()
			local start = before or (rule.grid and (AlwaysOn() or #rule.words() > 0)
				and GridText()) or (rule.grid and "")
				or (ticksRule ~= "never" and ticksRule) or ""
			return { label = rule.label(), grid = rule.grid, key = RuleKey(),
				Text = function() return start end,
				SetText = function(typed) SetRule(typed) Refresh() end,
				Close = function(typed)
					-- (A rule that doesn't read never stays: back to the one it had, or its grid.)
					if typed:find("%S") and not ns.CompileRule(typed) then
						SetRule(before and ns.CompileRule(before) and before or nil)
						Changed()
						return
					end
					local isAlways, ticked
					if rule.grid then isAlways, ticked = ReadGrid(typed) end
					if isAlways ~= nil then
						-- (Unchanged and never a rule: nothing to write.)
						if before or typed ~= start then rule.apply(isAlways, ticked) end
						SetRule(nil)
					elseif not before and typed == start then
						SetRule(nil) -- (its ticks' words, untouched: the ticks keep deciding)
					else
						SetRule(typed:find("%S") and typed or nil)
					end
					Changed()
				end,
				ResetToGrid = function() SetRule(nil) Changed() end,
				follow = spec.follow and ns.GRID_MENUS and { key = spec.follow.key(), choices = spec.follow.choices,
					leader = Leader, set = SetLeader } or nil,
				-- (Opacity while hidden: its own, or "Same": the row it follows's,
				-- else the CineMode tab's. Rows with frames CineMode fades only,
				-- Frames.lua ns.RowFadesFrames.)
				opacity = spec.hiddenAlpha and ns.RowFadesFrames and ns.RowFadesFrames(spec.hiddenAlpha.key())
					and { own = OwnOpacity, set = SetOwnOpacity, master = SameOpacity }
					or nil,
			}
		end
		row.RuleTarget = Target -- (Style/CooldownPage.lua opens it from a line of its own)
		ruleText:SetScript("OnClick", function() ns.OpenRuleEditor(Target()) end)
		ruleText:SetScript("OnEnter", function(self)
			if Leader() then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(L["Follow"], FOLLOW_COLOR[1], FOLLOW_COLOR[2], FOLLOW_COLOR[3])
				GameTooltip:AddLine((L["Follows %s and shows when it does."])
					:format(LeaderLabel(Leader())), 1, 1, 1, true)
				AddOpacityLine()
				GameTooltip:AddLine(L["Click to open the editor."], 0.8, 0.8, 0.8, true)
				GameTooltip:Show()
				return
			end
			local text = Rule() or ""
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(L["Rule"], 1, 1, 1)
			GameTooltip:AddLine(ns.ColoredRule(text), 1, 1, 1, true)
			local _, err = ns.CompileRule(text)
			if err then
				GameTooltip:AddLine((rule.grid and L["Not finished: %s. The dropdowns decide until it is."]
					or L["Not finished: %s. Its ticks decide until it is."]):format(err), 1, 0.38, 0.38, true)
			end
			AddOpacityLine()
			GameTooltip:AddLine(L["Click to open the editor."], 0.8, 0.8, 0.8, true)
			GameTooltip:Show()
		end)
		ruleText:SetScript("OnLeave", GameTooltip_Hide)

		edit = ns.PanelButton(row)
		edit:SetSize(RULE_W, 20)
		edit:SetPoint("LEFT", cols.edit, 0)
		edit.icon = edit:CreateTexture(nil, "OVERLAY")
		edit.icon:SetSize(14, 14)
		edit.icon:SetPoint("CENTER")
		if edit.SetMotionScriptsWhileDisabled then edit:SetMotionScriptsWhileDisabled(true) end -- (its tip says why)
		edit:SetScript("OnClick", function()
			ns.CloseRuleEditor()
			local text = Rule()
			if Leader() then
				SetLeader(nil) -- (its own settings again)
			elseif not text then
				ns.OpenRuleEditor(Target())
			elseif rule.grid then
				Target().Close(text) -- (back into the dropdowns, as the editor would)
			else
				SetRule(nil) -- (its ticks again)
				Changed()
			end
		end)
		edit:SetScript("OnEnter", function(self)
			local text = Rule()
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if Leader() then
				GameTooltip:SetText(L["Back to its own settings"], 1, 1, 1)
				GameTooltip:AddLine(L["Stops following, so its own ticks or rule decide again, as they were."],
					0.8, 0.8, 0.8, true)
			elseif not text then
				GameTooltip:SetText(L["Edit as a rule"], 1, 1, 1)
				if rule.grid then
					GameTooltip:AddLine(ns.ColoredRule(GridText()), 1, 1, 1, true)
				elseif spec.liveRule then
					GameTooltip:AddLine(ns.ColoredRule(spec.liveRule()), 1, 1, 1, true)
				end
				GameTooltip:AddLine(L["Opens the rule editor for more options than the dropdowns have."], 0.8, 0.8, 0.8, true)
				AddOpacityLine()
			elseif rule.grid then
				-- (Its second answer is the ticks when it reads, why not only when it doesn't.)
				local isAlways, why = ReadGrid(text)
				if isAlways ~= nil then why = nil end
				GameTooltip:SetText(L["Back to the dropdowns"], 1, 1, 1)
				GameTooltip:AddLine(why and (L["Can't: %s. Open the rule to change it."])
					:format(why) or L["Puts the rule's words back in the dropdowns."], 0.8, 0.8, 0.8, true)
			else
				GameTooltip:SetText(L["Back to the ticks"], 1, 1, 1)
				GameTooltip:AddLine(L["Drops the rule, so its ticks decide again, as they were."], 0.8, 0.8, 0.8, true)
			end
			GameTooltip:Show()
		end)
		edit:SetScript("OnLeave", GameTooltip_Hide)
	end

	-- The dot: what its rule (or its ticks, as one) gives where you are now.
	local function Live()
		if not live then return end
		if row.held then live:Hide() return end -- (held back: it shows nowhere now)
		local key = RuleKey()
		local facts = ns.db and ns.RuleFactsFor and ns.RuleFactsFor(key)
		local text = RuleOf(key and ns.FollowKey(key)) or (spec.liveRule and spec.liveRule())
			or (rule and rule.grid and GridText())
		local test = facts and text and ns.CompileRule(text)
		if not test then
			live:Hide()
			return
		end
		local shows = test(facts)
		live:SetTexture(shows and "Interface\\COMMON\\Indicator-Green" or "Interface\\COMMON\\Indicator-Gray")
		live:Show()
	end
	row.Live = Live

	-- Shows the row as its settings are. (Refresh and SetEnabled both call
	-- this, never each other: a section's wrapper of Refresh may end in
	-- SetEnabled(false), so that would loop.)
	local function Paint()
		if not ns.GetDB() then return end
		local cells = spec.cells and spec.cells() or "full"
		local full = cells == "full"
		local enabled = row.enabled ~= false and (not spec.enabled or spec.enabled())
		local text = full and Rule()
		-- (Following a row: "Follows <row>" in the rule's place.)
		local leader = full and Leader()
		local on = AlwaysOn()
		if always then
			always:SetShown(cells ~= "none" and not text and not leader)
			always:SetChecked(on)
			always:SetEnabled(enabled)
		end
		for _, menu in ipairs(menus) do
			menu:SetShown(full and not text and not leader)
			menu:Refresh()
			menu:SetEnabled(enabled and not on)
			-- (Greyed, faded whole, edge and all: plainly out of play while Always is ticked.)
			menu:SetAlpha((enabled and not on) and 1 or 0.35)
		end
		if ruleText then
			ruleText:SetShown((text or leader) and true or false)
			ruleText:SetEnabled(enabled)
			if leader then
				ruleText:SetText(Colored(FOLLOW_COLOR, (L["Follows %s"]):format(LeaderLabel(leader))))
				ruleText:SetSkinTint(nil)
			elseif text then
				ruleText:SetText(ns.ColoredRule(text))
				ruleText:SetSkinTint(not ns.CompileRule(text) and 1 or nil, 0.45, 0.45)
			end
			edit:SetShown(full)
			edit.icon:SetTexture((text or leader) and GRID_ICON or EDIT_ICON)
			local usable = enabled and (leader or not text or not rule.grid or ReadGrid(text) ~= nil)
				and true or false
			edit:SetEnabled(usable)
			edit.icon:SetDesaturated(not usable)
			edit.icon:SetAlpha(usable and 1 or 0.4)
		end
		if live then
			if full then Live() else live:Hide() end
		end
	end
	-- (spec.override: words for a row something else decides, the Style hub's
	-- Overrides tab: they stand in for its ticks, a click away from the tab.)
	-- (spec.held: your own game settings have this row's units off, its page
	-- respecting them: dimmed, its ticks still there to read and change.)
	-- (row.heldLabel: its name, beside it, dimmed with it.)
	local HELD_ALPHA = 0.55
	local note
	local function PaintRow()
		local text = spec.override and spec.override()
		if spec.held then
			row.held = not text and spec.held() or nil
			local alpha = row.held and HELD_ALPHA or 1
			row:SetAlpha(alpha)
			if row.heldLabel then row.heldLabel:SetAlpha(alpha) end
		end
		Paint()
		if not (text or note) then return end
		if not note then
			note = CreateFrame("Button", nil, row)
			note:SetPoint("TOPLEFT")
			note:SetPoint("BOTTOMRIGHT")
			note.label = note:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			note.label:SetPoint("LEFT", 6, 0)
			note:SetScript("OnClick", function() ns.OpenOptions("Style Overrides") end)
			Tooltip(note, L["Set on the Style Overrides tab; click to open it."])
		end
		for _, child in ipairs({ row:GetChildren() }) do
			if child ~= note then child:SetShown(not text) end
		end
		note:SetShown(text and true or false)
		note.label:SetText(text or "")
	end
	function row:Refresh() PaintRow() end
	function row:SetEnabled(enabled)
		self.enabled = enabled and true or false
		PaintRow()
	end
	kit.controls[#kit.controls + 1] = row
	return row
end

-- The rows' dots kept up while parent shows (every half second).
function ns.GridDots(parent, rows)
	local ticker = CreateFrame("Frame", nil, parent)
	local since = 0
	ns.SetOnUpdate(ticker, function(_, elapsed)
		since = since + elapsed
		if since < 0.5 then return end
		since = 0
		for _, row in ipairs(rows) do
			if row:IsVisible() then row.Live() end
		end
	end)
end

-- The spec parts for a row kept in the shared lists (the Standard Frames
-- page's columns: the frames tables', the supported addons', custom
-- frames', and the Show in rows that were Turn off in grids): Key() its key
-- (a function, for rows reused), columns (from the second: FRAME_COLUMNS),
-- columnTips (nil: the columns' own), setAlways. Gives menus, words, apply
-- for ns.GridRow. A tick here gives the rows that follow this one
-- (ns.ROW_FALLBACK: the pet frame the player frame's) its old tick of their
-- own first, so only this row changes. Combat holds two times, each a
-- tick of its own: In combat (the fight, and the Calm Timer after it) and Out
-- of combat (quietShow: the rest). opts (nil: none):
--   quiet, cam: Out of combat (quietShow) and In a camera mode (camShow) in Combat too;
--   anyFight: its In combat in any fight (not greyed while CineMode doesn't stay on in them);
--   omit: lists left out (list -> true: In combat, the targets, a place);
--   calmItem: in place of the Calm Timer, a menu entry of its own (cameras' wait).
function ns.ListRowParts(Key, columns, columnTips, setAlways, opts)
	opts = opts or {}
	local omit = opts.omit or {}
	local function KeepFollowers(list, isOn)
		local db, key = ns.GetDB(), Key()
		for follower, leader in pairs(ns.ROW_FALLBACK or {}) do
			-- (Nor one following this row to start with, the totem timers: it goes on doing so.)
			if leader == key and db[list][follower] == nil and not RaidStyleFollower(follower)
				and not (ns.FOLLOW_DEFAULTS[follower] == key and ns.RowLeader(follower) == key) then
				db[list][follower] = isOn(follower) and true or false
			end
		end
	end
	local function Ticked(c) return columns[c][2](Key()) and true or false end
	local function SetTick(c, value)
		KeepFollowers(columns[c][3], columns[c][2])
		ns.GetDB()[columns[c][3]][Key()] = value
	end
	-- (The lists that aren't columns: Out of combat, In a camera mode.)
	local EXTRA_ON = { quietShow = ns.IsQuietShowOn, camShow = ns.IsCamShowOn }
	local function ExtraOn(list) return EXTRA_ON[list](Key()) and true or false end
	local function SetExtra(list, value)
		KeepFollowers(list, EXTRA_ON[list])
		ns.GetDB()[list][Key()] = value
	end
	local combatColumn
	for c = 2, #columns do
		if columns[c][3] == "combatShow" and not omit.combatShow then combatColumn = c end
	end
	local stays = function() return ns.StaysInCombat(ns.GetDB()) end

	local menus = { {}, {}, {} }
	for c = 2, #columns do
		local column = columns[c]
		local list = column[3]
		if not omit[list] then
			local name = MENU_NAMES[list] and L[MENU_NAMES[list]] or column[1]
			local tip = columnTips and columnTips[c] or column[5]
			-- (In combat only counts while CineMode stays on in fights, for the UI's rows.)
			local needsStay = column[4] and not opts.anyFight
			if needsStay then
				tip = tip
			end
			local group = menus[LIST_GROUP[list] or 3]
			group[#group + 1] = { name, function() return Ticked(c) end, function() SetTick(c, not Ticked(c)) end,
				needsStay and stays or nil, tip }
			-- (Combat's other items: a camera's wait, Out of combat, In a camera mode.)
			if c == combatColumn then
				if opts.calmItem then
					group[#group + 1] = opts.calmItem
				end
				if opts.quiet then
					group[#group + 1] = { L["Out of combat"], function() return ExtraOn("quietShow") end,
						function() SetExtra("quietShow", not ExtraOn("quietShow")) end, nil,
						L["On out of combat, once the Calm Timer after a fight has run out."] }
				end
				if opts.cam then
					group[#group + 1] = { L["In a camera mode"], function() return ExtraOn("camShow") end,
						function() SetExtra("camShow", not ExtraOn("camShow")) end, nil,
						L["On while a camera mode runs (flights, AFK, cozy and the rest)."] }
				end
			end
		end
	end
	-- (A Combat dropdown with no In combat: Calm Timer's item, and the others.)
	if not combatColumn then
		local group = menus[1]
		if opts.calmItem then group[#group + 1] = opts.calmItem end
		if opts.quiet then
			group[#group + 1] = { L["Out of combat"], function() return ExtraOn("quietShow") end,
				function() SetExtra("quietShow", not ExtraOn("quietShow")) end, nil,
				L["On out of combat, once the Calm Timer after a fight has run out."] }
		end
		if opts.cam then
			group[#group + 1] = { L["In a camera mode"], function() return ExtraOn("camShow") end,
				function() SetExtra("camShow", not ExtraOn("camShow")) end, nil,
				L["On while a camera mode runs (flights, AFK, cozy and the rest)."] }
		end
	end
	-- (A row's own items at the Combat dropdown's end: opts.combatItems, each
	-- { name, isOn(), toggle(), usable() or nil, tip }. Not words of the
	-- row's rule: the row reads them itself.)
	for _, item in ipairs(opts.combatItems or {}) do
		menus[1][#menus[1] + 1] = item
	end
	local function Words()
		local words = {}
		for c = 2, #columns do
			if not omit[columns[c][3]] and Ticked(c) then words[#words + 1] = LIST_WORD[columns[c][3]] end
		end
		if opts.quiet and ExtraOn("quietShow") then words[#words + 1] = "nocombat" end
		if opts.cam and ExtraOn("camShow") then words[#words + 1] = "camera" end
		return words
	end
	local function Apply(isAlways, ticked)
		if setAlways then setAlways(isAlways) end
		for c = 2, #columns do
			if not omit[columns[c][3]] then SetTick(c, ticked[LIST_WORD[columns[c][3]]] and true or false) end
		end
		if opts.quiet then SetExtra("quietShow", ticked.nocombat and true or false) end
		if opts.cam then SetExtra("camShow", ticked.camera and true or false) end
	end
	-- (The words this row's dropdowns hold, for reading a rule back into them.)
	local grid = {}
	for word in pairs(GRID) do grid[word] = true end
	for list in pairs(omit) do
		if LIST_WORD[list] then grid[LIST_WORD[list]] = nil end
	end
	grid.nocombat = opts.quiet or nil
	grid.camera = opts.cam or nil
	return { menus = menus, words = Words, apply = Apply, grid = grid, keepFollowers = KeepFollowers }
end

-- The Why window's Show it: ticks a hidden row's Always, as its box on the
-- Standard Frames page does (the rows that follow it keep their old tick first,
-- ListRowParts' KeepFollowers), and keeps what it changed so Undo puts it back.
-- Only the plain rows: not one whose Always is a setting of its own, one with a
-- rule (a rule replaces the ticks), one a game setting turns off, or one already ticked.
local function AlwaysRow(key)
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key == key then return item end
	end
end
function ns.CanShowRowAlways(key)
	local item = type(key) == "string" and AlwaysRow(key)
	if not item or item.setAlways or item.alwaysOn or item.showKey or item.usable then return false end
	if ns.CINE_SHOW_SETTING[key] or (ns.RuleTest and ns.RuleTest(key)) then return false end
	-- (Same as another row: that one's ticks are read, its own would change nothing.)
	if ns.FollowKey(key) ~= key then return false end
	return not ns.IsCineShowOn(key)
end
-- turnedOn: { [key] = undo } of the rows it turned on and not off again yet (the Why window's), so each goes back
-- as it was in whatever order: one that follows another has its own old tick kept with the other's.
function ns.ShowRowAlways(key, turnedOn)
	if not ns.CanShowRowAlways(key) then return nil end
	local db, item = ns.GetDB(), AlwaysRow(key)
	local undo = { key = key, had = db.cineShow[key], followers = {} }
	for follower, leader in pairs(ns.ROW_FALLBACK or {}) do
		local lit = turnedOn and turnedOn[follower]
		if leader == key and (db.cineShow[follower] == nil or lit and lit.had == nil) and not RaidStyleFollower(follower)
			and not (ns.FOLLOW_DEFAULTS[follower] == key and ns.RowLeader(follower) == key) then
			undo.followers[#undo.followers + 1] = follower
			if lit then
				lit.had = false -- (this row's own answer till now, as it wasn't on)
			else
				db.cineShow[follower] = ns.IsCineShowOn(follower) and true or false
			end
		end
	end
	db.cineShow[key] = true
	if item.apply then item.apply() end
	-- (The frames' pass at once, as any row change: else the frame fades at its safety timer, up to
	-- 5 s later, and the Why window reads its old note meanwhile: HIDDEN under "Always is ticked", q-dadd.)
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshOptions then ns.RefreshOptions() end
	return undo
end
function ns.UndoShowRowAlways(undo, turnedOn)
	if type(undo) ~= "table" then return end
	local db, item = ns.GetDB(), AlwaysRow(undo.key)
	db.cineShow[undo.key] = undo.had
	for _, follower in ipairs(undo.followers) do
		local lit = turnedOn and turnedOn[follower]
		if lit then lit.had = nil else db.cineShow[follower] = nil end
	end
	if item and item.apply then item.apply() end
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshOptions then ns.RefreshOptions() end
end

-- The Standard Frames table, a row per item, as dropdowns (ShowTable does
-- the rest: its kit is the page helpers it shares). Returns the last row's
-- label, to place what comes below.
function ns.GridTable(content, columnTop, rows, kit)
	if ns.PageBuildStep then ns.PageBuildStep() end -- (a settings page made ahead: may stop here till the next frame)
	local LABEL_WIDTH, ROW_HEIGHT, COLUMNS = kit.labelWidth - TABLE_LABEL_TRIM, kit.rowHeight, kit.columns
	-- (rows.layout: a table of its own columns, ns.GRID_PLACE_COMBAT_LAYOUT's
	-- Combat and Location only, for the Minimap page's rows, 2026-11-13.)
	local LAYOUT = rows.layout or TABLE_LAYOUT
	-- (The rows a row may follow: the table's others, or rows.followRows: a
	-- table of one row in a list of them, the Unit frames tab's.)
	local choices = {}
	for _, item in ipairs(rows.followRows or rows) do
		if not item.alwaysOnly then choices[#choices + 1] = { item.key, item.label } end
	end
	-- (And the row one of these follows to start with, if it's on another page:
	-- the totem timers' Totem bar, with DaylightUI.)
	for _, item in ipairs(rows) do
		local start, has = ns.FOLLOW_DEFAULTS[item.key], false
		for _, choice in ipairs(start and choices or {}) do
			if choice[1] == start then has = true end
		end
		for _, other in ipairs(start and not has and ns.COMBAT_SHOW or {}) do
			if other.key == start then choices[#choices + 1] = { start, other.label } end
		end
	end
	local function Choices() return choices end
	if not rows.noHeadings then
		ns.GridHeadings(kit, content, columnTop, LABEL_WIDTH, LAYOUT)
	end

	local made = {}
	local lastLabel = columnTop
	-- (rows.kindHeadings: { frames, parts }, a heading over each kind's rows,
	-- the frames' beside the column headings, the parts' a row's height down.)
	local gap, lastKind = 0, nil
	for r, item in ipairs(rows) do
		local kind = item.part and 2 or 1
		if rows.kindHeadings and kind ~= lastKind then
			local head = kit.Label(content, "GameFontNormalSmall", rows.kindHeadings[kind])
			head:SetPoint("TOPLEFT", columnTop, "TOPLEFT", 0,
				lastKind and -kit.headingHeight - 4 - (r - 1) * ROW_HEIGHT - gap - 6 or -2)
			head.searchSkip = true
			if lastKind then gap = gap + ROW_HEIGHT end
			lastKind = kind
		end
		local y = -kit.headingHeight - 4 - (r - 1) * ROW_HEIGHT - gap
		-- (item.shownAs: what the page says in place of its name, "Show in" under its own effect's line; the search
		-- and its popups still have the name.)
		local rowLabel = kit.Label(content, "GameFontHighlight", item.shownAs or item.label)
		if item.shownAs then rowLabel.searchLabel = item.label end
		-- (rows.labelInset: the names that far into the rows' band, the
		-- Minimap page's Reveal table, the user 2026-12-01: "needs some padding".)
		local inset = rows.labelInset or 0
		rowLabel:SetPoint("TOPLEFT", columnTop, "TOPLEFT", inset, y - 5)
		rowLabel:SetWidth(LABEL_WIDTH - 4 - ns.GRID_DOT_ROOM - inset)
		rowLabel:SetJustifyH("LEFT")
		rowLabel:SetWordWrap(false)
		kit.ShowBox(content, item, rowLabel) -- (its frame on at all: item.showKey)
		-- (No » to a row's own page, 2026-11-16: its frame's pages are tabs of one icon.)
		ns.LabelHover(content, rowLabel, item.tip)
		if ns.CINE_SHOW_SETTING[item.key] then
			kit.RecordKey(content, ns.CINE_SHOW_SETTING[item.key]) -- (for the page's Reset)
		end
		for c, column in ipairs(item.alwaysOnly and { COLUMNS[1] } or COLUMNS) do
			if c > 1 or not item.setAlways then
				kit.RecordKey(content, column[3])
				kit.RecordRow(content, column[3], item.key)
			end
		end
		if item.alwaysKey then kit.RecordKey(content, item.alwaysKey) end
		for _, key in ipairs(item.recordKeys or {}) do kit.RecordKey(content, key) end
		local opts = {}
		for k, v in pairs(rows.opts or {}) do opts[k] = v end
		for k, v in pairs(item.opts or {}) do opts[k] = v end
		if not item.alwaysOnly then
			-- (frameRules too: its rule. Left out, Reset page kept a row's rule.)
			for _, list in ipairs({ "calmShow", "quietShow", "camShow", "rowFollow", "frameRules", "rowHiddenAlpha" }) do
				kit.RecordKey(content, list)
				kit.RecordRow(content, list, item.key)
			end
		end

		local function Key() return item.key end
		local alwaysOn = item.alwaysOn or ns.IsCineShowOn
		local parts
		local function SetAlways(value)
			local setting = ns.CINE_SHOW_SETTING[item.key]
			if item.setAlways then
				item.setAlways(value)
			elseif setting then
				ns.GetDB()[setting] = value
			else
				parts.keepFollowers("cineShow", ns.IsCineShowOn)
				ns.GetDB().cineShow[item.key] = value
			end
		end
		parts = ns.ListRowParts(Key, COLUMNS, rows.columnTips, SetAlways, opts)
		local spec = {
			band = r + (rows.bandFrom or 0), dot = not item.alwaysOnly,
			always = { isOn = function() return alwaysOn(item.key) end, set = SetAlways,
				tip = item.alwaysTip or item.part
				and L["Shows it whenever its frame shows, even in CineMode."]
				or L["Shows it all through CineMode instead of hiding it."] },
			changed = item.apply,
			enabled = (item.showKey or item.usable) and function() return kit.RowShown(item) end or nil,
		}
		if not item.alwaysOnly then
			spec.menus = parts.menus
			spec.follow = { key = Key, choices = Choices }
			spec.hiddenAlpha = { key = Key }
			spec.rule = { key = Key, label = function() return item.label end, grid = parts.grid,
				words = parts.words, apply = parts.apply }
		end
		local row = ns.GridRow(kit, content, LABEL_WIDTH, LAYOUT, spec)
		row.debugName = item.label -- (for the dev copy's page timing)
		-- (The mouse on the row brings its frames up with an outline, RowPeek.lua.)
		if ns.PeekRegister then ns.PeekRegister(row, item, LABEL_WIDTH) end
		-- (item.value(): a game setting the row goes with, after its name, kept
		-- up with the dot: "Self highlight: Off" in red. Its tip says what it is.)
		if item.value then
			local Live = row.Live
			row.Live = function()
				Live()
				local value, off = item.value()
				rowLabel:SetText(value and ("%s: |cff%s%s|r"):format(item.label, off and "ff6060" or "aaaaaa", value)
					or item.label)
			end
			row.Live()
			local hover = ns.LabelHover(content, rowLabel)
			hover:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(rowLabel:GetText() or "", 1, 1, 1)
				if item.tip then GameTooltip:AddLine(item.tip, 0.8, 0.8, 0.8, true) end
				GameTooltip:AddLine(L["Uses your choice in the game's options. If that's Off, nothing shows here."], 0.8, 0.8, 0.8, true)
				GameTooltip:Show()
			end)
		end
		row:SetPoint("TOPLEFT", columnTop, "TOPLEFT", LABEL_WIDTH, y)
		made[#made + 1] = row
		lastLabel = rowLabel
	end
	ns.GridDots(content, made)
	return lastLabel
end

-- A list of rows that open into drawers, as the Scenes page's: each row its
-- tick, its name and chips (what's set apart from the usual, as many as fit;
-- the row's tooltip lists them all), and a + to open its drawer under it, a
-- line each (its name at the left, its controls after, At places them). kit:
-- the page's (ns.lowHealthKit), parent: its content. items, in order: { id,
-- label, tip, on = the tick's setting, onTip, chips = function() giving
-- { { text, color }... }, dim = function() true: the row greyed (its name and
-- chips), lines = { { name, build = function(drawer, At) } ... } }; At(control,
-- x, dy) puts control on that line, x past the line's name (LABEL_W in).
-- Gives the list, as tall as its rows and open drawers (anchor what's below to
-- its bottom), and list:Open(id).
-- opts (all optional): sections = function() giving { { key, title, ids } ... }
-- in order, read at each layout: the rows go under the section their id is in
-- (a row moves as its section changes), each with its title, and under it
-- header(key, frame), built once for each key on a frame headerH tall, and
-- empty's words for a section with no rows. item.menu = function(button): a
-- small arrow on the row, left of the +, that opens it. list:Flash(id) scrolls
-- to that row and flashes it. collapsible = true: each section's title a bar
-- that folds it (header, rows) open or shut, all shut to start (page search
-- and Flash open one), count(n) giving the words after its title, onOpen(key)
-- called as a click opens one. highlight(id): true lights that row gold
-- (Card Vision's picked card type, 2026-11-23). reveal(): shows what holds the
-- list (its folder tab) before a row is opened, found or flashed. fitTo: the
-- page's content, when parent is a tab's frame on it (its height fitted, and
-- Flash's scroll read off it). item.tip may be a function giving the tip.
-- shown(id): false leaves that row out of the list (Card Vision's one list
-- of the picked type's or spot's cards, 2026-12-11; read at each layout);
-- reveal is then given the row's id, to bring it in before it's opened,
-- found or flashed. item.suffix: small grey words after its name (its
-- situation there).
ns.ROW_CHIP = {
	plain = { 0.18, 0.18, 0.18, 0.8, 0.8, 0.8 },     -- (back r, g, b, then text r, g, b)
	when = { 0.08, 0.2, 0.35, 0.55, 0.8, 1 },
	never = { 0.35, 0.25, 0.05, 1, 0.8, 0.35 },
	gold = { 0.29, 0.24, 0.03, 1, 0.88, 0.4 },
	mine = { 0.18, 0.29, 0.11, 0.73, 0.89, 0.54 },
}
local LIST_ROW_W, LIST_ROW_H, LIST_ON_X, LIST_NAME_X, LIST_NAME_W, LIST_CHIPS_X, LIST_CHIPS_W =
	590, 28, 16, 46, 206, 256, 300
local LIST_DRAWER_X, LIST_LINE_H, LIST_LABEL_W = 20, 34, 62
ns.ROW_LIST_LABEL_W = LIST_LABEL_W
function ns.RowList(kit, parent, items, opts)
	opts = opts or {}
	local list = CreateFrame("Frame", nil, parent)
	list:SetSize(LIST_ROW_W, LIST_ROW_H)
	local rows, drawers, opened, titles, headers, empties = {}, {}, {}, {}, {}, {}
	local indexOf = {}
	for i, item in ipairs(items) do indexOf[item.id] = i end
	-- The rows in order, each with the title to put over it when it starts a
	-- group (and that group's key, for its header); with sections, an empty
	-- section as a false row.
	local function Order()
		local order = {}
		if not opts.sections then
			local lastGroup
			for i, item in ipairs(items) do
				if not opts.shown or opts.shown(item.id) then
					local starts = item.group and item.group ~= lastGroup
					lastGroup = item.group or lastGroup
					order[#order + 1] = { i = i, title = starts and item.group or nil }
				end
			end
			return order
		end
		local placed = {}
		for _, section in ipairs(opts.sections()) do
			local first, count = true, 0
			for _, id in ipairs(section.ids) do
				if indexOf[id] then count = count + 1 end
			end
			for _, id in ipairs(section.ids) do
				local i = indexOf[id]
				if i and not placed[i] then
					placed[i] = true
					order[#order + 1] = { i = i, title = first and section.title or nil, key = first and section.key or nil,
						section = section.key, count = count }
					first = false
				end
			end
			if first then
				order[#order + 1] = { i = false, title = section.title, key = section.key, section = section.key, count = 0 }
			end
		end
		for i in ipairs(items) do
			if not placed[i] then order[#order + 1] = { i = i } end
		end
		return order
	end
	local function Header(key)
		local header = headers[key]
		if not header then
			header = CreateFrame("Frame", nil, list)
			header:SetSize(LIST_ROW_W, opts.headerH or 1)
			opts.header(key, header)
			-- (Folded away, its settings still count for page search, which opens it.)
			header.searchAlways = true
			header.openSection = function() list:OpenSection(key) end
			headers[key] = header
		end
		return header
	end
	-- (opts.collapsible: each section's title a row of its own, a click
	-- folding it open or shut; every one shut to start. sectionOf: each row's
	-- section, as last laid out, for Flash and search to open it.)
	local folded, sectionOf = {}, {}
	local Layout
	local function Folded(key)
		if not (opts.collapsible and key) then return false end
		if folded[key] == nil then return true end
		return folded[key]
	end
	local function Title(g)
		local title = titles[g]
		if title then return title end
		if not opts.collapsible then
			title = kit.Label(list, "GameFontNormal", "")
			title.searchSkip = true
			titles[g] = title
			return title
		end
		title = CreateFrame("Button", nil, list)
		title:SetSize(LIST_ROW_W, 24)
		local back = title:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 0.35)
		local hover = title:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.06)
		title.mark = title:CreateTexture(nil, "ARTWORK")
		title.mark:SetSize(14, 14)
		title.mark:SetPoint("LEFT", 6, 0)
		title.label = kit.Label(title, "GameFontNormal", "")
		title.label:SetPoint("LEFT", 26, 0)
		title.label.searchSkip = true
		title.count = kit.Label(title, "GameFontDisableSmall", "")
		title.count:SetPoint("LEFT", title.label, "RIGHT", 8, 0)
		title.count.searchSkip = true
		title.searchSkip = true
		title:SetScript("OnClick", function(self)
			folded[self.key] = not Folded(self.key)
			Layout()
			if not folded[self.key] and opts.onOpen then opts.onOpen(self.key) end
		end)
		kit.Tooltip(title, ns.L["Click to show or hide this section."])
		titles[g] = title
		return title
	end
	function Layout()
		local y, g, band, e = 0, 0, 0, 0
		local usedHeaders, placedRows = {}, {}
		for _, spot in ipairs(Order()) do
			local i = spot.i
			if i then placedRows[i] = true end
			local item, row, drawer = i and items[i], i and rows[i], i and drawers[i]
			local shut = Folded(spot.section)
			if item then sectionOf[item.id] = spot.section end
			-- (A title over each group's rows, as the emote page's moments: item.group.)
			if spot.title then
				g, band = g + 1, 0
				if g > 1 then y = y + (opts.collapsible and 4 or 10) end
				local title = Title(g)
				if opts.collapsible then
					title.key = spot.key
					title.label:SetText(spot.title)
					title.count:SetText(opts.count and opts.count(spot.count or 0) or "")
					title.mark:SetTexture(shut and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
				else
					title:SetText(spot.title)
				end
				title:ClearAllPoints()
				title:SetPoint("TOPLEFT", list, "TOPLEFT", opts.collapsible and 0 or 2, -y)
				title:Show()
				y = y + (opts.collapsible and 28 or 20)
				if spot.key and opts.header and not shut then
					local header = Header(spot.key)
					usedHeaders[header] = true
					header:ClearAllPoints()
					header:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
					header:Show()
					y = y + header:GetHeight() + 4
				end
			end
			if not i and not shut then
				e = e + 1
				local note = empties[e] or kit.Label(list, "GameFontDisableSmall", "")
				empties[e] = note
				note:SetText(opts.empty or "")
				note:ClearAllPoints()
				note:SetPoint("TOPLEFT", list, "TOPLEFT", LIST_NAME_X, -y - 4)
				note.searchSkip = true
				note:Show()
				y = y + 20
			end
			-- (A closed drawer's settings still count for page search, which opens
			-- it; a row folded away too.)
			if i then
				drawer.searchAlways = true
				row.searchAlways = true
			end
			if i and shut then
				row:Hide()
				drawer:Hide()
			elseif i then
				band = band + 1
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
				row:Show()
				if opts.highlight and opts.highlight(item.id) then
					row.band:SetColorTexture(1, 0.82, 0, 0.12)
				else
					row.band:SetColorTexture(1, 1, 1, band % 2 == 1 and 0.04 or 0)
				end
				y = y + LIST_ROW_H
				row.toggle:SetNormalTexture(opened[item.id] and "Interface\\Buttons\\UI-MinusButton-Up"
					or "Interface\\Buttons\\UI-PlusButton-Up")
				if opened[item.id] then
					drawer:ClearAllPoints()
					drawer:SetPoint("TOPLEFT", list, "TOPLEFT", LIST_DRAWER_X, -y)
					drawer:Show()
					y = y + drawer:GetHeight() + 4
				else
					drawer:Hide()
				end
			end
		end
		for t = g + 1, #titles do titles[t]:Hide() end
		for n = e + 1, #empties do empties[n]:Hide() end
		-- (Rows opts.shown leaves out: hidden, their drawers too.)
		if opts.shown then
			for i, row in ipairs(rows) do
				if not placedRows[i] then
					row:Hide()
					drawers[i]:Hide()
				end
			end
		end
		for _, header in pairs(headers) do
			if not usedHeaders[header] then header:Hide() end
		end
		list:SetHeight(math.max(y, 1))
		-- (The page's scroll length fitted to it again: a section or drawer
		-- shut left empty room at the page's bottom, 2026-11-18.)
		local fit = ns.GRID_KIT and ns.GRID_KIT.FitContentHeight
		if fit and list:IsVisible() then fit(opts.fitTo or parent) end
	end
	local function Reveal(id)
		if opts.reveal then opts.reveal(id) end
	end
	-- A section folded open (by its key; nothing without opts.collapsible).
	function list:OpenSection(key)
		if not (opts.collapsible and key) then return end
		folded[key] = false
		Layout()
	end
	local function Toggle(id)
		opened[id] = not opened[id]
		Layout()
	end
	for i, item in ipairs(items) do
		local row = CreateFrame("Button", nil, list)
		row:SetSize(LIST_ROW_W, LIST_ROW_H)
		rows[i] = row
		row.band = row:CreateTexture(nil, "BACKGROUND", nil, -8)
		row.band:SetAllPoints()
		local hover = row:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.05)
		local edge = row:CreateTexture(nil, "BACKGROUND")
		edge:SetPoint("BOTTOMLEFT")
		edge:SetPoint("BOTTOMRIGHT")
		edge:SetHeight(1)
		edge:SetColorTexture(1, 1, 1, 0.08)
		row:SetScript("OnClick", function() Toggle(item.id) end)
		local function Place(control, x)
			control:SetPoint("LEFT", row, "LEFT", x, 0)
			return control
		end

		-- Its tick.
		local on = Place(kit.Check(row, item.on, "", item.onTip, function(value)
			ns.GetDB()[item.on] = value
			kit.Refresh()
		end), LIST_ON_X)
		on.searchLabel = item.label
		kit.RecordKey(parent, item.on)

		-- Its name, and its chips (dimmed while it's greyed).
		local name = Place(kit.Label(row, "GameFontHighlight", item.label), LIST_NAME_X)
		name:SetWidth(LIST_NAME_W)
		name:SetJustifyH("LEFT")
		name:SetWordWrap(false)
		name.searchSkip = true
		if item.suffix then
			-- (Its name as wide as its words, the suffix after it in what's left.)
			local nameW = math.min(LIST_NAME_W, math.ceil(name:GetStringWidth()) + 2)
			name:SetWidth(nameW)
			local suffix = kit.Label(row, "GameFontDisableSmall", ns.DOT:sub(2) .. item.suffix)
			suffix:SetPoint("LEFT", name, "RIGHT", 4, 0)
			suffix:SetWidth(math.max(1, LIST_CHIPS_X - LIST_NAME_X - nameW - 10))
			suffix:SetJustifyH("LEFT")
			suffix:SetWordWrap(false)
			suffix.searchSkip = true
			row.suffix = suffix
		end
		local chips = Place(CreateFrame("Frame", nil, row), LIST_CHIPS_X)
		local chipsW = item.menu and LIST_CHIPS_W - 24 or LIST_CHIPS_W
		chips:SetSize(chipsW, 16)
		chips.searchSkip = true
		chips.pageSwitch = false
		chips.pool = {}
		chips.Refresh = function()
			local made = item.chips and item.chips() or {}
			row.chipList = made
			local x, shown = 0, 0
			for c, each in ipairs(made) do
				local chip = chips.pool[c]
				if not chip then
					chip = CreateFrame("Frame", nil, chips)
					chip:SetHeight(16)
					chip.back = chip:CreateTexture(nil, "BACKGROUND")
					chip.back:SetAllPoints()
					chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
					chip.text:SetPoint("CENTER")
					chips.pool[c] = chip
				end
				chip.text:SetText(each[1])
				local width = math.ceil(chip.text:GetStringWidth()) + 10
				if x + width > chipsW then break end
				local color = each[2] or ns.ROW_CHIP.plain
				chip.back:SetColorTexture(color[1], color[2], color[3], 0.9)
				chip.text:SetTextColor(color[4], color[5], color[6])
				chip:SetWidth(width)
				chip:ClearAllPoints()
				chip:SetPoint("LEFT", chips, "LEFT", x, 0)
				chip:Show()
				x, shown = x + width + 4, c
			end
			for c = shown + 1, #chips.pool do chips.pool[c]:Hide() end
			local dim = item.dim and item.dim() and 0.5 or 1
			name:SetAlpha(dim)
			chips:SetAlpha(dim)
			if row.suffix then row.suffix:SetAlpha(dim) end -- (its situation words dimmed with its name)
		end
		kit.AddControl(chips)
		row:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(item.label, 1, 1, 1)
			local tip = item.tip
			if type(tip) == "function" then tip = tip() end
			if tip then GameTooltip:AddLine(tip, 0.8, 0.8, 0.8, true) end
			for _, chip in ipairs(self.chipList or {}) do
				GameTooltip:AddLine("- " .. chip[1], 1, 0.82, 0)
			end
			GameTooltip:AddLine(ns.L["Click to show or hide its settings."], 0.6, 0.6, 0.6)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		row.toggle = Place(CreateFrame("Button", nil, row), LIST_ROW_W - 22)
		row.toggle:SetSize(14, 14)
		row.toggle:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		row.toggle:SetScript("OnClick", function() Toggle(item.id) end)
		kit.Tooltip(row.toggle, ns.L["Show or hide this row's settings."])
		if item.menu then
			local arrow = Place(CreateFrame("Button", nil, row), LIST_ROW_W - 46)
			arrow:SetSize(18, 18)
			arrow:SetNormalTexture("Interface\\Buttons\\Arrow-Down-Up")
			arrow:SetPushedTexture("Interface\\Buttons\\Arrow-Down-Down")
			-- (Hovered: the arrow itself brightened. The game's round glow sat as
			-- a blue box under it, the arrow filling only its top: the user,
			-- 2026-12-11.)
			arrow:SetHighlightTexture("Interface\\Buttons\\Arrow-Down-Up", "ADD")
			local glow = arrow:GetHighlightTexture()
			if glow then glow:SetAlpha(0.5) end
			arrow:SetScript("OnClick", function(self) item.menu(self) end)
			kit.Tooltip(arrow, item.menuTip)
			row.menuArrow = arrow
		end

		-- Its drawer: a line each, its name at the left.
		local lines = item.lines or {}
		local drawer = CreateFrame("Frame", nil, list)
		drawer:SetSize(LIST_ROW_W - LIST_DRAWER_X, #lines * LIST_LINE_H + 8)
		drawer:Hide()
		drawer.openSection = function()
			Reveal(item.id)
			opened[item.id] = true
			if sectionOf[item.id] then folded[sectionOf[item.id]] = false end
			Layout()
		end
		drawers[i] = drawer
		-- (Its tick found by page search: its section folded open first.)
		rows[i].openSection = function()
			Reveal(item.id)
			if sectionOf[item.id] then folded[sectionOf[item.id]] = false end
			Layout()
		end
		local back = drawer:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 0.3)
		for l, line in ipairs(lines) do
			local middle = -4 - (l - 0.5) * LIST_LINE_H
			local label = kit.Label(drawer, "GameFontNormalSmall", line.name)
			label:SetPoint("LEFT", drawer, "TOPLEFT", 6, middle)
			label.searchSkip = true
			line.build(drawer, function(control, x, dy)
				control:SetPoint("LEFT", drawer, "TOPLEFT", x or LIST_LABEL_W, middle + (dy or 0))
				return control
			end)
		end
	end
	list.pageSwitch = false
	list.rows = rows -- (in items' order: page tests read them)
	list.Refresh = function() Layout() end
	kit.AddControl(list)
	function list:Open(id)
		Reveal(id)
		opened[id] = true
		if sectionOf[id] then folded[sectionOf[id]] = false end
		Layout()
	end
	-- (As the Scenes page's ns.ShowSceneRow: scrolled to, then a gold flash
	-- fading; its new section folded open.)
	function list:Flash(id)
		local row = rows[indexOf[id] or 0]
		if not row then return end
		Reveal(id)
		Layout()
		if sectionOf[id] and Folded(sectionOf[id]) then
			folded[sectionOf[id]] = false
			Layout()
		end
		if not row.flash then
			row.flash = row:CreateTexture(nil, "BACKGROUND", nil, -7)
			row.flash:SetAllPoints()
			row.flash:SetColorTexture(1, 0.82, 0, 0.3)
			local fade = row.flash:CreateAnimationGroup()
			local alpha = fade:CreateAnimation("Alpha")
			alpha:SetFromAlpha(1)
			alpha:SetToAlpha(0)
			alpha:SetStartDelay(0.4)
			alpha:SetDuration(1.4)
			fade:SetScript("OnFinished", function() row.flash:Hide() end)
			row.flash.fade = fade
		end
		C_Timer.After(0.05, function() -- (once the page has fit its height)
			local content = opts.fitTo or list:GetParent()
			local scroll = content and content:GetParent()
			local top, rowTop = content and content:GetTop(), row:GetTop()
			if scroll and scroll.SetVerticalScroll and top and rowTop then
				local range = ns.ScrollRange(scroll) or 0
				scroll:SetVerticalScroll(math.max(0, math.min(range, top - rowTop - 120)))
			end
			row.flash:Show()
			row.flash.fade:Stop()
			row.flash.fade:Play()
		end)
	end
	Layout()
	return list
end
