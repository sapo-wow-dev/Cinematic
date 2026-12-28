-- Runs the addon's own preview code on real layout (frames.lua), once per
-- style theme, and writes what each frame drew as JSON, for build.py. From the
-- repo root:
--
--   python -I Tools/offline/run.py Tools/style-lab/dump.lua <client> <out.json> [parts]
--
-- Nothing here draws a frame by hand: a change to a preview or a theme shows
-- at the next build.

local F = dofile("Tools/style-lab/frames.lua")
local client, outPath, mode, only = ...
client, outPath = client or "retail", outPath or "Tools/style-lab/out/dump.json"

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	-- (Quality of Life is left out on a new install: loaded here, for the Keyboard Map.)
	rawset(_G, "CinematicDB", { loadQoL = true })
	-- (Where the housing art Hearthside is drawn with sits in the game's sheets: Style/ThemeGameArt.lua. Read by
	-- build.py from the art export; without one that art is left out of the page.)
	local HOUSING = {
		["housing-wood-frame"] = { "HousingWoodFrame2x", 1024, 1024, 2, 898, 2, 642 },
		["housing-simple-wood-frame"] = { "HousingSimpleWoodFrame", 256, 256, 1, 129, 1, 129, 1 },
		["housing-woodsign"] = { "HousingUIWoodSign2x", 512, 64, 1, 373, 1, 57 },
		["house-upgrade-radial-windowframe"] = { "HouseUpgradePanel2x", 2048, 2048, 1, 513, 853, 1169 },
		["housing-dashboard-fillbar-icon-frame"] = { "HousingDashboardInitiativesPanel2x", 2048, 1024, 139, 239, 891, 991 },
		["house-chest-nav-bg_primary"] = { "HouseChestContainer2x", 1024, 2048, 1, 157, 131, 1427 },
	}
	local plain = _G.C_Texture.GetAtlasInfo
	_G.C_Texture.GetAtlasInfo = function(name)
		local at = HOUSING[name]
		if not at then return plain(name) end
		return { file = "Interface\\Housing\\" .. at[1], width = (at[5] - at[4]) / (at[8] or 2), height = (at[7] - at[6]) / (at[8] or 2),
			leftTexCoord = at[4] / at[2], rightTexCoord = at[5] / at[2], topTexCoord = at[6] / at[3], bottomTexCoord = at[7] / at[3] }
	end
	-- (build.py --game-parts: frames made from a game template get its real
	-- parts, read from the game's code export: Tools/offline/templateparts.lua.)
	if mode == "parts" then
		local count, why = dofile("Tools/offline/templateparts.lua").Use(client)
		print(count and ("game template parts: %d templates"):format(count) or ("game template parts: none, " .. why))
	end
	local M = w.Methods
	-- (A scroll frame's child sits at its top left, as wide as it.)
	M.SetScrollChild = function(self, child)
		child:ClearAllPoints()
		child:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
		self._scrollChild = child
	end
	-- (The sample names the previews ask the game for. A stub here would loop
	-- for ever in a card's letter by letter text.)
	-- (No font families here: text keeps the plain font it's given.)
	rawset(_G, "CreateFontFamily", false)
	_G.GetBindingKey = function() return nil end
	-- (Lists of spells on a page, shown by name.)
	_G.C_Spell = _G.C_Spell or {}
	_G.C_Spell.GetSpellInfo = function() return { name = "Spell", iconID = 134400 } end
	_G.GetTime = function() return F.now or 0 end
	_G.ChatTypeInfo = { SAY = { r = 1, g = 1, b = 1 }, YELL = { r = 1, g = 0.25, b = 0.25 } }
	_G.GetRealZoneText = function() return "Darkshore" end
	_G.GetZoneText = _G.GetRealZoneText
	_G.GetSubZoneText = function() return "Auberdine" end
	_G.GetMinimapZoneText = _G.GetSubZoneText
	-- (The game's quest window isn't here: the dialogue preview uses its own page.)
	for _, name in ipairs({ "QuestFrameRewardPanel", "QuestFrameProgressPanel", "QuestFrameDetailPanel",
		"QuestFrameGreetingPanel" }) do
		rawset(_G, name, false)
	end
end)

-- JSON (numbers to two places: the page draws at pixels).
local function Json(value, out)
	local kind = type(value)
	if kind == "nil" then
		out[#out + 1] = "null"
	elseif kind == "boolean" then
		out[#out + 1] = tostring(value)
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then value = 0 end
		out[#out + 1] = ("%.3f"):format(value):gsub("0+$", ""):gsub("%.$", "")
	elseif kind == "string" then
		out[#out + 1] = '"' .. value:gsub('[%z\1-\31\127"\\]', function(c) -- (not %c: json.lua)
			local named = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r" }
			return named[c] or ("\\u%04x"):format(c:byte())
		end) .. '"'
	elseif kind == "table" then
		if value[1] ~= nil or next(value) == nil then
			out[#out + 1] = "["
			for i, each in ipairs(value) do
				if i > 1 then out[#out + 1] = "," end
				Json(each, out)
			end
			out[#out + 1] = "]"
		else
			out[#out + 1] = "{"
			local first = true
			for k, each in pairs(value) do
				if type(k) == "string" and type(each) ~= "function" and not (type(each) == "table" and rawget(each, "_kind")) then
					if not first then out[#out + 1] = "," end
					first = false
					Json(k, out)
					out[#out + 1] = ":"
					Json(each, out)
				end
			end
			out[#out + 1] = "}"
		end
	else
		out[#out + 1] = "null"
	end
end

-- The frames: a preview's maker on the addon's namespace, drawn at 480 wide,
-- as the Style pages show them.
local FRAMES = {
	{ id = "unit", name = "Unit frames", group = "HUD", page = "Interface > Unit Frames > Style", make = "MakeUnitStylePreview" },
	{ id = "raid", name = "Raid frames", group = "HUD", page = "Interface > Raid Frames > Style", make = "MakeRaidStylePreview" },
	{ id = "prd", name = "Personal resource display", group = "HUD", page = "Interface > Personal Resources > Style",
		make = "MakePersonalPreview" },
	{ id = "action", name = "Action bars", group = "HUD", page = "Interface > Action Bars > Style", make = "MakeActionBarPreview",
		content = true },
	{ id = "tooltip", name = "Tooltips", group = "HUD", page = "Interface > Mouseover > Style", make = "MakeTooltipPreview" },
	{ id = "plate", name = "Nameplate and cast bar", group = "Nameplates", page = "Interface > Nameplates > Style > Default, Cast Bars",
		make = "MakeGeneralPlatePreview", settle = 1.4 },
	{ id = "talk", name = "Quest dialogue", group = "Visions", page = "Visions > Quest Vision > Style > Dialogue",
		make = "MakeQuestTalkPreview" },
	{ id = "item", name = "Quest item button", group = "Visions", page = "Visions > Quest Vision > Style > Quest Item Button",
		make = "MakeQuestItemPreview" },
	{ id = "roll", name = "Roll window", group = "Visions", page = "Visions > Roll Vision > Style", make = "MakeRollPreview" },
	{ id = "card", name = "Zone card", group = "Visions", page = "Card Vision", make = "MakeCardPreview", width = 960, height = 540, crop = { 0, 340, 520, 170 },
		settle = 1.6 },
	-- The CQL rule editor (UI/RuleEditor.lua, 2026-11-25): one window, each state set by `before`.
	{ id = "cql-list", name = "Rule editor: the list", group = "Rules", page = "any Show in row's pen", make = "LabRuleEditor",
		before = function() ns.LabRuleEditorState("minimap", "cam_flight or cam_idle") end },
	{ id = "cql-long", name = "Rule editor: a long rule", group = "Rules", page = "any Show in row's pen", make = "LabRuleEditor",
		before = function() ns.LabRuleEditorState("minimap", "combat and (enemy or boss) and not mounted and not city and (hoverelite or hoverrare or targetquest)", "place") end },
	{ id = "cql-units", name = "Rule editor: Units", group = "Rules", page = "any Show in row's pen", make = "LabRuleEditor",
		before = function() ns.LabRuleEditorState("minimap", "nocombat and not hostile and (rain or night)", "units", "target") end },
	{ id = "cql-place", name = "Rule editor: Place", group = "Rules", page = "any Show in row's pen", make = "LabRuleEditor",
		before = function() ns.LabRuleEditorState("minimap", "world and zone:1429", "place") end },
	{ id = "cql-find", name = "Rule editor: Find a word", group = "Rules", page = "any Show in row's pen", make = "LabRuleEditor",
		before = function() ns.LabRuleEditorState("minimap", "rain or elite28", nil, nil, nil, "elite") end },
	{ id = "cql-suggest", name = "Rule editor: suggestions", group = "Rules", page = "any Show in row's pen",
		make = "LabRuleEditor", before = function() ns.LabRuleEditorState("minimap", "nocombat and ta", "you", nil, true) end },
	{ id = "cql-error", name = "Rule editor: an unfinished rule", group = "Rules", page = "any Show in row's pen",
		make = "LabRuleEditor", before = function() ns.LabRuleEditorState("minimap", "combat and (rain or", "world") end },
	-- The Backups window (Profiles/Backups.lua, 2026-12-27), the states of Tools/backups-window-mock.src.html.
	{ id = "backups-one", name = "Backups: one profile", group = "Backups", page = "Settings > Profile > Backups", make = "LabBackups",
		before = function() ns.LabBackupsState("one") end },
	{ id = "backups-few", name = "Backups: a few profiles", group = "Backups", page = "Settings > Profile > Backups", make = "LabBackups",
		before = function() ns.LabBackupsState("few") end },
	{ id = "backups-more", name = "Backups: + More", group = "Backups", page = "Settings > Profile > Backups", make = "LabBackups",
		before = function() ns.LabBackupsState("one", true) end },
	{ id = "backups-none", name = "Backups: none yet", group = "Backups", page = "Settings > Profile > Backups", make = "LabBackups",
		before = function() ns.LabBackupsState("none") end },
	{ id = "backups-themes", name = "Backups: your themes", group = "Backups", page = "Style > Themes > Backups", make = "LabBackups",
		before = function() ns.LabBackupsState("themes") end },
	{ id = "backups-many", name = "Backups: more than fits", group = "Backups", page = "Settings > Profile > Backups", make = "LabBackups",
		before = function() ns.LabBackupsState("many", true) end },
	-- The Keyboard Map (QoL/KeyboardMap.lua, 2026-12-28), keys bound as on the user's own.
	{ id = "keys-map", name = "Keyboard Map", group = "Keyboard Map", page = "Settings > Quality of Life", make = "LabKeys",
		before = function() ns.LabKeysState({}) end },
	{ id = "keys-shift", name = "Keyboard Map: Shift kept down", group = "Keyboard Map", page = "Settings > Quality of Life", make = "LabKeys",
		before = function() ns.LabKeysState({}, "SHIFT") end },
	{ id = "keys-search", name = "Keyboard Map: searching", group = "Keyboard Map", page = "Settings > Quality of Life", make = "LabKeys",
		before = function() ns.LabKeysState({}, nil, "map") end },
	{ id = "keys-all", name = "Keyboard Map: ISO, every key", group = "Keyboard Map", page = "Settings > Quality of Life", make = "LabKeys",
		before = function() ns.LabKeysState({ kbLayout = "de", kbExtended = true, kbNumpad = true }) end },
	{ id = "keys-round", name = "Keyboard Map: round keys", group = "Keyboard Map", page = "Settings > Quality of Life", make = "LabKeys",
		before = function() ns.LabKeysState({ kbRound = true }) end },
	{ id = "keys-colors", name = "Keyboard Map: colors picked", group = "Keyboard Map", page = "Settings > Quality of Life", make = "LabKeys",
		before = function() ns.LabKeysState({ kbColorAction = "as-blue", kbColorCommand = "green", kbColorUnbound = "violet" }) end },
	{ id = "keys-small", name = "Keyboard Map: as small as it goes", group = "Keyboard Map", page = "Settings > Quality of Life", make = "LabKeys",
		before = function() ns.LabKeysState({ kbWidth = 420, kbHeight = 220, kbMouse = false }, "SHIFT") end },
	-- Inspect's card (UI/Why.lua, 2026-12-27), the states of Tools/inspect-card-mock.src.html.
	{ id = "inspect-always", name = "Inspect: always on", group = "Inspect", page = "/cine why pick", make = "LabInspect",
		before = function() ns.LabInspectState("always") end },
	{ id = "inspect-waiting", name = "Inspect: hidden, ticks waiting", group = "Inspect", page = "/cine why pick", make = "LabInspect",
		before = function() ns.LabInspectState("waiting") end },
	{ id = "inspect-switch", name = "Inspect: a row, with Always show", group = "Inspect", page = "/cine why pick", make = "LabInspect",
		before = function() ns.LabInspectState("switch") end },
	{ id = "inspect-long", name = "Inspect: long reasons", group = "Inspect", page = "/cine why pick", make = "LabInspect",
		before = function() ns.LabInspectState("long") end },
	{ id = "inspect-addon", name = "Inspect: another addon's frame", group = "Inspect", page = "/cine why pick", make = "LabInspect",
		before = function() ns.LabInspectState("addon") end },
	{ id = "inspect-menu", name = "Inspect: its ... list", group = "Inspect", page = "/cine why pick", make = "LabInspect",
		before = function() ns.LabInspectState("menu") end },
}
-- (The Keyboard Map's lab states: the real map over stand-in bindings, in the settings given.)
local KEYS_LAB = { kbLayout = "us", kbExtended = false, kbNumpad = false, kbMouse = true, kbRound = false, kbWidth = false, kbHeight = false,
	kbColorAction = "blue", kbColorCommand = "teal", kbColorEmpty = "gold", kbColorUnbound = "dark" }
local KEYS_BOUND = { ESCAPE = "TOGGLEGAMEMENU", F1 = "TOGGLEAUTORUN", F3 = "TOGGLEPINGLISTENER", F5 = "TARGETPARTYMEMBER4", F10 = "CINEMATIC_TOGGLE",
	F11 = "CINEMATIC_HIDECURSOR", F12 = "TOGGLEBACKPACK", ["9"] = "INTERACTTARGET", TAB = "TARGETNEARESTENEMY", U = "TOGGLECHARACTER2",
	P = "TARGETSELF", S = "STRAFELEFT", D = "STRAFERIGHT", H = "TOGGLECHARACTER4", J = "TOGGLEGUILDTAB", K = "TOGGLEPROFESSIONBOOK",
	L = "TOGGLECHARACTER0", ENTER = "OPENCHAT", B = "OPENALLBAGS", N = "TOGGLETALENTS", M = "TOGGLEWORLDMAP", ["/"] = "OPENCHATSLASH",
	SPACE = "JUMP", MOUSEWHEELUP = "CAMERAZOOMIN", MOUSEWHEELDOWN = "CAMERAZOOMOUT", BUTTON5 = "MOVEFORWARD", BUTTON4 = "MOVEBACKWARD",
	["SHIFT-M"] = "TOGGLEBATTLEFIELDMINIMAP", ["SHIFT-SPACE"] = "SPELL Travel Form", ["SHIFT-F5"] = "TARGETPET", ["CTRL-TAB"] = "TARGETPREVIOUSENEMY",
	["CTRL-F4"] = "TOGGLEUI", ["ALT-F1"] = "TOGGLEFPS", ["SHIFT-1"] = "SPELL Moonfire", ["SHIFT-E"] = "SPELL Roots" }
for i, key in ipairs({ "1", "2", "3", "4", "Q", "W", "E", "R", "T", "Z", "X", "C", "V" }) do
	KEYS_BOUND[key] = "SPELL Lab " .. i
	if i % 2 == 0 then KEYS_BOUND["ALT-" .. key] = "SPELL Lab alt " .. i end
end
for i, key in ipairs({ "A", "F", "G" }) do KEYS_BOUND[key] = "SHAPESHIFTBUTTON" .. (i + 6) end -- (an empty slot)
-- (Whether a key's name is cut off, as the game says it: more than two lines, or a word wider than its key.)
local function KeyNameCut(self)
	local text, room = self:GetText() or "", self:GetWidth()
	local lines, cut = 0, false
	for part in (text .. "\n"):gmatch("(.-)\n") do
		local line = nil
		for word in part:gmatch("%S+") do
			local longer = line and line .. " " .. word or word
			self:SetText(longer)
			if line and self:GetStringWidth() > room then
				lines, longer = lines + 1, word
				self:SetText(word)
			end
			if self:GetStringWidth() > room then cut = true end
			line = longer
		end
		lines = lines + 1
	end
	self:SetText(text)
	return cut or lines > 2
end
ns.LabKeys = function()
	if not ns.KeyboardMapShown() then ns.LabKeysState({}) end
	local map = _G.CinematicKeyboardMap
	map.Refresh = map.Refresh or function() end
	return map
end
function ns.LabKeysState(set, held, find)
	local was = { GetBindingAction, C_Spell and C_Spell.GetSpellTexture, GetShapeshiftFormInfo, GetNumShapeshiftForms, IsShiftKeyDown }
	_G.GetBindingAction = function(combo) return KEYS_BOUND[combo] or "" end
	rawset(C_Spell, "GetSpellTexture", function(name) return "Interface\\Icons\\" .. name end)
	_G.GetShapeshiftFormInfo, _G.GetNumShapeshiftForms = function() end, function() return 0 end
	_G.IsShiftKeyDown = function() return held == "SHIFT" end
	_G.IsControlKeyDown = function() return false end
	_G.IsAltKeyDown = _G.IsControlKeyDown
	_G.GetNumBindings, _G.GetBindingText = function() return 0 end, function(key) return key end
	ns.db.keyboardMap = true
	for key, value in pairs(KEYS_LAB) do ns.db[key] = value end
	for key, value in pairs(set) do ns.db[key] = value end
	ns.KeyboardMapClose()
	local M = wow.Methods
	local cut, focus = rawget(M, "IsTruncated"), rawget(M, "HasFocus")
	M.IsTruncated, M.HasFocus = KeyNameCut, function() return false end
	ns.KeyboardMapSearch(find or "")
	local map = _G.CinematicKeyboardMap
	map.search:GetScript("OnTextChanged")(map.search)
	map:ClearAllPoints()
	map:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	ns.KeyboardMapChanged()
	map:GetScript("OnUpdate")(map, 0.1)
	M.IsTruncated, M.HasFocus = cut, focus
	_G.GetBindingAction, _G.GetShapeshiftFormInfo, _G.GetNumShapeshiftForms, _G.IsShiftKeyDown = was[1], was[3], was[4], was[5]
	rawset(C_Spell, "GetSpellTexture", was[2])
end
-- (Inspect's lab states: the real card, given an answer of each kind.)
local inspectCard
ns.LabInspect = function()
	if not inspectCard then ns.LabInspectState("always") end
	inspectCard.Refresh = inspectCard.Refresh or function() end
	return inspectCard
end
function ns.LabInspectState(state)
	local function Tick(word, at, on) return { state = on and "on" or "off", text = word .. " is ticked", word = word, at = at, page = "HUD:units" } end
	local entry = { unit = true, title = "Countdown", status = "shown", reasons = { Tick("Always", 0, true) } }
	if state == "waiting" or state == "menu" then
		entry.title, entry.status = "Action bar 1", "hidden"
		entry.reasons = { Tick("In combat", 1), Tick("Enemy targeted", 2), Tick("Mouse over it", 9) }
	elseif state == "long" then
		entry.title, entry.status = "Party frames", "game"
		entry.reasons = { { state = "on", page = "Heal Vision",
			text = "Heal Vision shows it while they're hurt, hides it at full health (the game won't say their health now)" }, Tick("In combat", 1),
			{ state = "block", text = "A profile preview shows just its own frames" } }
	elseif state == "addon" then
		entry = { frame = CreateFrame("Frame"), name = "LootHelperFrame", unmanaged = "LootHelper" }
	elseif state == "switch" then
		entry = { frame = CreateFrame("Frame"), name = "PlayerFrame", group = "player" }
		ns.lastCinematic, ns.EditModeActive = true, function() return false end
		for _, grid in ipairs({ "cineShow", "friendlyShow" }) do ns.db[grid].player = false end
		ns.db.combatShow.player, ns.db.enemyShow.player = true, true
		ns.WhyNote(entry, 0, "player", true, {}, {}, nil, nil, nil, nil, nil, false, nil, false, nil, {}, nil, nil, nil, {}, nil, {})
	end
	inspectCard = ns.WhyCardForTest(entry)
	inspectCard.menu:SetShown(state == "menu")
end
-- (The Backups window's lab states: the real window over made-up backups.)
ns.LabBackups = function()
	ns.ShowBackups()
	local window = _G.CinematicBackupsWindow
	window.Refresh = window.Refresh or function() end
	return window
end
function ns.LabBackupsState(state, more)
	local names = state == "none" and {} or state == "one" and { "My setup" } or { "Healer", "My setup", "Raid night" }
	local function Copies(n, step)
		local list = {}
		for i = 1, n do
			list[i] = { time = time() - (i - 1) * step - 60, version = "2.1.40", why = i == 2 and "save" or "daily", settings = { a = i } }
		end
		return list
	end
	ns.db.profileBackups, ns.db.deletedProfiles = {}, nil
	for i, name in ipairs(names) do ns.db.profileBackups[name] = Copies(state == "one" and 1 or state == "many" and 20 or 2 + i, 70000) end
	if state == "few" then ns.db.deletedProfiles = { { name = "Old one", time = time() - 5 * 86400, backups = Copies(1, 1) } } end
	ns.ProfileNames = function() return names end
	ns.ActiveProfile = function() return "My setup" end
	ns.StyleThemeBackups = function()
		return { { key = "my:1", name = "Ember", backups = Copies(2, 200000) }, { key = "my:2", name = "Frost", backups = Copies(1, 1) } }, {}
	end
	if state == "themes" then ns.ShowStyleThemeBackups("my:1") else ns.ShowBackups() end
	local window = _G.CinematicBackupsWindow
	if more then window.more:GetScript("OnClick")(window.more) end
end
-- (The rule editor's lab states: the real editor opened on a stand-in row, the facts pretend.)
ns.LabRuleEditor = function()
	ns.RuleFactsFor = function()
		return { nocombat = true, world = true, rain = true, day = true, npc = true, friendly = true, target = true,
			outdoors = true, pet = true, warlock = true, moving = true, near = true, near28 = true }
	end
	ns.OpenRuleEditor({ key = "minimap", label = "Minimap", Text = function() return "" end, Close = function() end })
	local editor = _G.CinematicRuleEditor
	editor.Refresh = editor.Refresh or function() end
	return editor
end
function ns.LabRuleEditorState(key, rule, cat, unit, typing, find)
	if not _G.CinematicRuleEditor then ns.LabRuleEditor() end
	ns.db.ruleEditorUnit = unit or "target"
	ns.OpenRuleEditor({ key = key, label = key == "minimap" and "Minimap" or key, grid = { combat = true, nocombat = true },
		Text = function() return rule end, Close = function() end })
	local editor = _G.CinematicRuleEditor
	editor.ShowCategory(cat, unit)
	editor.SetTyping(typing)
	-- (The stand-in's boxes don't run OnTextChanged for a SetText, nor keep a cursor.)
	editor.SetFind(find or "")
	editor.find:GetScript("OnTextChanged")(editor.find, true)
	if typing then
		editor.box.GetCursorPosition = function(self) return #self:GetText() end
		editor.box:GetScript("OnTextChanged")(editor.box, true)
	end
end
-- Whole settings pages, drawn as the menu draws them.
local PAGES = {
	{ id = "page-cinemode", name = "CineMode page", group = "Menu", page = "CineMode", pageName = "CineMode" },
	{ id = "page-general", name = "Style: General page", group = "Menu", page = "Style > General", pageName = "Style General" },
	{ id = "page-themes", name = "Style: Themes tab", group = "Menu", page = "Style > Themes", pageName = "Style Themes" },
	{ id = "page-overrides", name = "Style: Overrides tab", group = "Menu", page = "Style > General > Overrides", pageName = "Style Overrides" },
	{ id = "page-tooltip", name = "Interface: Tooltips page", group = "Menu", page = "Interface > Mouseover > Style", pageName = "Tooltip Style" },
	{ id = "page-unit", name = "Interface: Unit Frames page", group = "Menu", page = "Interface > Unit Frames > Style", pageName = "Unit Style" },
	{ id = "page-raid", name = "Interface: Raid Frames page", group = "Menu", page = "Interface > Raid Frames > Style", pageName = "Raid Style" },
	{ id = "page-prd", name = "Interface: Personal Resources page", group = "Menu", page = "Interface > Personal Resources > Style", pageName = "Personal Style" },
	{ id = "page-action", name = "Interface: Action Bars page", group = "Menu", page = "Interface > Action Bars > Style", pageName = "Action Style" },
	{ id = "page-cdm", name = "Interface: Cooldown Manager page", group = "Menu", page = "Interface > Cooldown Manager > Style", pageName = "Cooldown Manager Style" },
	{ id = "page-combattext", name = "Interface: Combat Text page", group = "Menu", page = "Interface > Combat > Combat Text", pageName = "Combat Text Style" },
	{ id = "page-cast", name = "Style: Cast Bars page", group = "Menu", page = "Interface > Nameplates > Style > Cast Bars", pageName = "Cast Bar Style" },
	{ id = "page-names", name = "Style: Name Style page", group = "Menu", page = "Interface > Nameplate Names > Style", pageName = "Name Style" },
	{ id = "page-plates", name = "Style: Nameplate Style page", group = "Menu", page = "Interface > Nameplates > Style > Default", pageName = "Nameplate Style" },
	{ id = "page-damage", name = "Damage Vision page", group = "Menu", page = "Visions > Damage Vision", pageName = "Damage Vision" },
}
-- Look panels, open: the page they're on, and words in the panel's title.
local LOOKS = {
	{ id = "look-plate", name = "Nameplate Style: a row's Look panel", group = "Menu",
		page = "Interface > Nameplates > Style > Default > Look", pageName = "Nameplate Style", look = " - " },
}

local holders = {}
local function Holder(info)
	local holder = holders[info.id]
	if holder then return holder end
	local make = ns[info.make]
	if not make then return nil end
	local ok, made
	if info.content then
		ok, made = pcall(make, UIParent)
	else
		ok, made = pcall(make, UIParent, info.width or 480, info.height)
	end
	if not ok then
		wow.Warn(info.id .. ": " .. tostring(made))
		return nil
	end
	made:ClearAllPoints()
	made:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	holders[info.id] = made
	return made
end

-- OnUpdates under frame run for seconds (a card plays in).
local function Settle(frame, seconds)
	local step = 0.1
	local function Tick(each)
		local fn = each._scripts and each._scripts.OnUpdate
		if fn then pcall(fn, each, step) end
		for _, child in ipairs(each._children or {}) do
			if child._scripts then Tick(child) end
		end
	end
	for _ = 1, math.floor(seconds / step) do
		F.now = (F.now or 0) + step
		Tick(frame)
	end
end

local function Shot(info)
	local holder = Holder(info)
	if not holder then return nil end
	-- (A state set before the shot: frames shown in several states, the rule editor's.)
	if info.before then
		local okBefore, errBefore = pcall(info.before)
		if not okBefore then wow.Warn(info.id .. " before: " .. tostring(errBefore)) end
	end
	local ok, err = pcall(holder.Refresh, holder)
	if not ok then wow.Warn(info.id .. " refresh: " .. tostring(err)) end
	if info.settle then Settle(holder, info.settle) end
	local items, w, h = F.Dump(holder)
	return { w = w, h = h, items = items, crop = info.crop }
end

local function PageCanvas(name)
	for _, frame in ipairs(wow.frames) do
		if rawget(frame, "pageName") == name then return frame end
	end
end

local function PageShot(info)
	local canvas = PageCanvas(info.pageName)
	if not canvas then
		wow.Warn("no page " .. info.pageName)
		return nil
	end
	canvas:SetParent(UIParent)
	canvas:ClearAllPoints()
	canvas:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	canvas:SetSize(660, 1500)
	if canvas.content then canvas.content:SetWidth(640) end
	-- (Shown, as the game would: everything under it hears OnShow.)
	local function Shown(frame)
		local fn = frame._scripts and frame._scripts.OnShow
		if fn and frame:IsVisible() then pcall(fn, frame) end
		-- (The page's own refresh, control by control.)
		local refresh = rawget(frame, "Refresh")
		if type(refresh) == "function" and frame:IsVisible() then pcall(refresh, frame) end
		for _, child in ipairs(frame._children or {}) do
			if child._scripts then Shown(child) end
		end
	end
	canvas:Show()
	Shown(canvas)
	if ns.lowHealthKit and ns.lowHealthKit.Refresh then pcall(ns.lowHealthKit.Refresh) end
	if ns.ApplyMenuSkin then ns.ApplyMenuSkin(true) end
	local items, w, h = F.Dump(canvas)
	return { w = w, h = h, items = items }
end

-- A Look panel, open (StylePages.lua's rows.Look): the first made whose
-- title has info.look in it, its page opened first so its rows are made.
local function LookShot(info)
	local page = PageCanvas(info.pageName)
	if page and not rawget(page, "cineLabShown") then
		page.cineLabShown = true
		PageShot({ pageName = info.pageName })
	end
	-- (Settings it's shown with: info.set, put on the saved settings, and
	-- put back once it's drawn. Before the panel's made.)
	local kept = {}
	for key, value in pairs(info.set or {}) do
		kept[key] = { ns.db[key] }
		ns.db[key] = value
	end
	-- (A panel made on a click: its row's button clicked once, the newest
	-- panel of that title taken.)
	local function Descendants(frame, fn)
		fn(frame)
		for _, child in ipairs(frame._children or {}) do Descendants(child, fn) end
	end
	if info.click and page and not rawget(page, "cineLabClicked" .. info.click) then
		page["cineLabClicked" .. info.click] = true
		local button
		Descendants(page, function(f)
			if not button and rawget(f, "searchLabel") == info.click and f._scripts and f._scripts.OnClick then button = f end
		end)
		if button then pcall(button._scripts.OnClick, button, "LeftButton") end
	end
	local found
	local list = ns.LOOK_PANELS or {}
	for i = info.click and #list or 1, info.click and 1 or #list, info.click and -1 or 1 do
		local each = list[i]
		if not found and tostring(each.title):find(info.look, 1, true) then found = each.pop end
	end
	-- (Its tab, by name.)
	if found and info.tab then
		Descendants(found, function(f)
			if rawget(f, "name") == info.tab and f._scripts and f._scripts.OnClick then pcall(f._scripts.OnClick, f) end
		end)
	end
	if not found then
		wow.Warn("no Look panel " .. info.look)
		return nil
	end
	found:SetParent(UIParent)
	found:ClearAllPoints()
	found:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	found:Show()
	local function Shown(frame)
		local fn = frame._scripts and frame._scripts.OnShow
		if fn and frame:IsVisible() then pcall(fn, frame) end
		local refresh = rawget(frame, "Refresh")
		if type(refresh) == "function" and frame:IsVisible() then pcall(refresh, frame) end
		for _, child in ipairs(frame._children or {}) do
			if child._scripts then Shown(child) end
		end
	end
	Shown(found)
	if ns.lowHealthKit and ns.lowHealthKit.Refresh then pcall(ns.lowHealthKit.Refresh) end
	local items, w, h = F.Dump(found)
	found:Hide()
	for key, old in pairs(kept) do ns.db[key] = old[1] end
	return { w = w, h = h, items = items }
end

local function ThemeList()
	if ns.StyleThemeList then return ns.StyleThemeList() end
	return { { key = "game", name = "The game's" } }
end

local result = { frames = {}, themes = {}, shots = {} }
for _, info in ipairs(FRAMES) do
	result.frames[#result.frames + 1] = { id = info.id, name = info.name, group = info.group, page = info.page }
end
for _, info in ipairs(PAGES) do
	result.frames[#result.frames + 1] = { id = info.id, name = info.name, group = info.group, page = info.page }
end
for _, info in ipairs(LOOKS) do
	result.frames[#result.frames + 1] = { id = info.id, name = info.name, group = info.group, page = info.page }
end
_G.CinematicDB = _G.CinematicDB or {}
_G.CinematicDB.menuSkin = "HD"
-- (--only=hearth,rune: those themes alone, a few seconds instead of a minute.)
local function Wanted(key) return not only or ("," .. only .. ","):find("," .. key .. ",", 1, true) ~= nil end
local themes = {}
for _, theme in ipairs(ThemeList()) do if Wanted(theme.key) then themes[#themes + 1] = theme end end
for _, theme in ipairs(themes) do
	if ns.ApplyStyleTheme then ns.ApplyStyleTheme(theme.key) end
	-- (Each frame's Style page on: off, as a new player has some, its look is the game's, which isn't drawn here.)
	-- (And the feature each look needs: Core.lua's LOOK_FEATURE.)
	for switch, features in pairs(ns.LOOK_FEATURE or {}) do
		if type(ns.db[switch]) == "boolean" and switch:find("Style$") and switch ~= "handlePlateStyle" and switch ~= "plateNameStyle" then
			ns.db[switch] = true
			for _, feature in ipairs(type(features) == "table" and features or { features }) do ns.db[feature] = true end
		end
	end
	ns.db.cards = true -- (Card Vision on: off, its look reads as its defaults)
	result.themes[#result.themes + 1] = { key = theme.key, name = theme.name, tip = theme.tip, swatch = theme.swatch }
	local shots = {}
	for _, info in ipairs(FRAMES) do shots[info.id] = Shot(info) end
	for _, info in ipairs(PAGES) do shots[info.id] = PageShot(info) end
	for _, info in ipairs(LOOKS) do shots[info.id] = LookShot(info) end
	result.shots[theme.key] = shots
end
result.warnings = wow.warnings

local out = {}
Json(result, out)
local file = assert(io.open(outPath, "w"))
file:write(table.concat(out))
file:close()
print(("%d themes, %d frames, %d warnings"):format(#result.themes, #result.frames, #wow.warnings))
for i = 1, math.min(#wow.warnings, 20) do print(wow.warnings[i]) end
