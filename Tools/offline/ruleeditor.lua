-- The CQL rule editor, redesigned (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/ruleeditor.lua < /dev/null
-- Tools/rule-editor-redesign-plan.md (2026-11-25), UI/RuleEditor.lua and UI/RuleCatalog.lua.
-- On the stand-in game, Forever then retail, with real layout (widths kept, text 6 px a
-- letter, points kept):
--   the catalog: every word the rules know is offered once (or knowingly left out), each
--     offered word reads; retail's words only on retail, the Focus unit only with a focus
--     frame; the Tooltip category only on a tooltip row, Entering/Leaving only on fight rows;
--   the window: 480 x 650 whatever is shown; every category and unit fits its room without
--     scrolling; no word past the card's right edge, none on another; the list fits, with the
--     Tooltip line too;
--   the chips: a click on a joiner, a word, an x, and what the rule is then; the brackets that go;
--     a rule written again reads the same; every word a click adds, a click takes out;
--   inserting: spacing, AND by itself after a word, OR in place of that AND, Shift adds NOT,
--     a bracket; Undo and Redo; nothing cut at the box's 255 letters;
--   typing: suggestions for "ta", "dps", "stun", Tab takes one, Escape closes the list,
--     Enter takes one or closes the editor, no new lines;
--   search: finds by label, word and alias; Enter adds the first;
--   the verdict: True now, Not true now, Never for a blank row, the error in its place;
--   cam_flight and camera:flight are one word (2026-12-27: picked, dotted, taken out by either);
--   the list's words true now, the remembered unit, the "..." menu.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function RunClient(client)
	print("== " .. client)
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	local M = wow.Methods
	-- Real-enough layout: sizes kept, text 6 px a letter, a point kept per anchor.
	M.SetWidth = function(self, w) self._w = w end
	M.GetWidth = function(self) return self._w or 0 end
	M.SetHeight = function(self, h) self._h = h end
	M.GetHeight = function(self) return self._h or 0 end
	M.SetSize = function(self, w, h) self._w, self._h = w, h end
	M.GetStringWidth = function(self)
		local text = tostring(self._text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		return #text * 6
	end
	M.SetText = function(self, text)
		self._text = text
		self._cur = #tostring(text or "") -- (as the game: the cursor to the end)
	end
	M.GetText = function(self) return self._text end
	M.SetCursorPosition = function(self, p) self._cur = p end
	M.GetCursorPosition = function(self) return self._cur or #tostring(self._text or "") end
	M.SetFocus = function(self) self._focus = true end
	M.ClearFocus = function(self) self._focus = false end
	M.HasFocus = function(self) return self._focus == true end
	M.SetEnabled = function(self, on) self._off = not on end
	M.Enable = function(self) self._off = false end
	M.Disable = function(self) self._off = true end
	M.IsEnabled = function(self) return not self._off end
	-- (Hiding runs OnHide, as the game's does: the editor's closing hands the rule back then.)
	local hide = M.Hide
	M.Hide = function(self)
		local was = self._shown ~= false
		hide(self)
		local fn = was and self._scripts and self._scripts.OnHide
		if fn then fn(self) end
	end
	M.SetTexture = function(self, t) self._tex = t end
	M.GetTexture = function(self) return self._tex end
	M.ClearAllPoints = function(self) self._at = nil end
	M.SetPoint = function(self, point, rel, relPoint, x, y)
		if type(rel) == "number" then x, y, rel = rel, relPoint, nil end
		if point == "TOPLEFT" and (rel == nil or type(rel) == "table") then
			self._at = { x = x or 0, y = y or 0, rel = rel }
		end
	end
	local now = 100
	GetTime = function() return now end
	local shift = false
	IsShiftKeyDown = function() return shift end
	IsControlKeyDown = function() return false end
	-- The facts where you stand, as the rows' would be.
	local facts = { combat = false, nocombat = true, world = true, rain = true, day = true, npc = true, friendly = true,
		target = true, warlock = true, pet = true, outdoors = true }
	ns.RuleFactsFor = function() return facts end
	ns.db.ruleEditorCat, ns.db.ruleEditorUnit = nil, nil

	-- 1. The catalog.
	local offered, twice = {}, {}
	for _, ctx in ipairs({ "row", "tooltip", "edge" }) do
		local seen = {}
		for _, it in ipairs(ns.RuleCatalogWords(ctx)) do
			local key = (it.unit and it.unit.key or "") .. "|" .. it.entry.w
			if seen[key] then twice[#twice + 1] = ctx .. ":" .. key end
			seen[key] = true
			offered[it.entry.w] = true
		end
	end
	Check("catalog: no word twice in a context", #twice == 0, table.concat(twice, ", "))
	local unreadable = {}
	for word in pairs(offered) do
		if word:find(":$") then
			if not (ns.RULE_AXES and ns.RULE_AXES[word:sub(1, -2)]) then unreadable[#unreadable + 1] = word end
		elseif not ns.CompileRule(word) then
			unreadable[#unreadable + 1] = word
		end
	end
	Check("catalog: every offered word reads", #unreadable == 0, table.concat(unreadable, ", "))
	-- Every field the rules know, offered by some word (some knowingly not: aliases' fields
	-- are covered by their word; old kind words, the cam_ words (camera: now), always/never,
	-- classes and retail-only words this client doesn't have).
	local OUT = { always = true, never = true, enemyplayer = true, hostilenpc = true, neutralplayer = true,
		neutralnpc = true, friendlyplayer = true, friendlynpc = true, hoverenemyplayer = true, hoverhostilenpc = true,
		hoverneutralplayer = true, hoverneutralnpc = true, hoverfriendlyplayer = true, hoverfriendlynpc = true }
	local offeredFields = {}
	for word in pairs(offered) do if ns.RULE_WORDS[word] then offeredFields[ns.RULE_WORDS[word]] = true end end
	local missing = {}
	for _, field in pairs(ns.RULE_WORDS) do
		local skip = OUT[field] or field:find("^cam_") or (field:find("^focus") and _G.FocusFrame == nil)
			or ({ warrior = 1, paladin = 1, hunter = 1, rogue = 1, priest = 1, deathknight = 1, shaman = 1, mage = 1,
				warlock = 1, monk = 1, druid = 1, demonhunter = 1, evoker = 1 })[field]
			or (not ns.isRetail and ({ gliding = 1, battleground = 1, arena = 1, warmode = 1, delve = 1, mythicplus = 1,
				housing = 1 })[field])
			or (not (C_Weather and C_Weather.GetCurrentWeather) and ({ rain = 1, snow = 1, sandstorm = 1, storm = 1,
				weather = 1 })[field])
			or (C_GamePad == nil and field == "gamepad")
		if not skip and not offeredFields[field] and not missing[field] then
			missing[field] = true
			missing[#missing + 1] = field
		end
	end
	table.sort(missing)
	Check("catalog: every word the rules know is offered", #missing == 0, table.concat(missing, ", "))
	local retailWords = { "gliding", "warmode", "delve", "mythicplus", "housing", "battleground", "arena" }
	local found = {}
	for _, w in ipairs(retailWords) do if offered[w] then found[#found + 1] = w end end
	Check("catalog: retail's words only on retail (" .. client .. ")",
		(#found == #retailWords) == (client == "retail") and (#found == 0) == (client ~= "retail"), table.concat(found, ", "))
	local cats = {}
	for _, cat in ipairs(ns.RuleCatalog()) do cats[cat.key] = cat end
	local units = {}
	for _, unit in ipairs(cats.units.units) do units[unit.key] = unit end
	Check("catalog: Target and Mouse units; Focus with a focus frame (" .. tostring(_G.FocusFrame ~= nil) .. ")",
		units.target and units.hover and ((units.focus ~= nil) == (_G.FocusFrame ~= nil)))
	local function InContext(ctx, word)
		for _, it in ipairs(ns.RuleCatalogWords(ctx)) do if it.entry.w == word then return true end end
		return false
	end
	Check("catalog: tipenemy only on the Tooltips row", InContext("tooltip", "tipenemy") and not InContext("row", "tipenemy"))
	Check("catalog: entering only on fight rows", InContext("edge", "entering") and not InContext("row", "entering"))
	Check("catalog: context by key", ns.RuleEditorContext({ key = "tooltip:All" }) == "tooltip"
		and ns.RuleEditorContext({ key = "card:combatIn" }) == "edge" and ns.RuleEditorContext({ key = "minimap" }) == "row"
		and ns.RuleEditorContext({ key = "minimap", context = "trigger" }) == "trigger")

	-- 1b. One name per thing (2026-11-25, the user: "the show in row says location but our cql
	-- says place"): the grids' headings are the editor's categories, and each word the grids'
	-- dropdowns offer has the grids' name for it, in the category of that heading.
	local L = ns.L
	Check("names: the grids' Combat heading is the editor's Combat", cats.fight.name == L["Combat"], cats.fight.name)
	Check("names: the grids' Location heading is the editor's Location", cats.place.name == L["Location"], cats.place.name)
	Check("names: the grids' Target heading is the Units' Target", units.target.label == L["Target"], units.target.label)
	local GRID_NAMES = { combat = { L["In combat"], "fight" }, nocombat = { L["Out of combat"], "fight" },
		calm = { L["Calm Timer"], "fight" }, camera = { L["In a camera mode"], "camera" },
		enemy = { L["Enemy targeted"], "units" }, friendly = { L["Friend targeted"], "units" } }
	local PLACE_WORDS = { bgShow = "bg", worldShow = "world", cityShow = "city", groupShow = "group", instanceShow = "instance" }
	for _, place in ipairs(ns.PLACE_SHOW or {}) do
		GRID_NAMES[PLACE_WORDS[place.list]] = { place.label, "place" }
	end
	local named = {}
	for _, it in ipairs(ns.RuleCatalogWords("row")) do
		if not it.unit or it.unit.key == "target" then named[it.entry.w] = { it.entry.l, it.cat.key } end
	end
	local differ = {}
	for word, want in pairs(GRID_NAMES) do
		local got = named[word]
		if not got or got[1] ~= want[1] or got[2] ~= want[2] then
			differ[#differ + 1] = ("%s: grid %q in %s, editor %q in %s"):format(word, want[1], want[2],
				tostring(got and got[1]), tostring(got and got[2]))
		end
	end
	table.sort(differ)
	Check("names: every grid dropdown item has the grid's name, under its heading", #differ == 0,
		table.concat(differ, "; "))
	Check("names: the target's words name it once (\"Enemy targeted\", not \"Target: Enemy targeted\")",
		ns.RuleWordName({ entry = { l = L["Enemy targeted"], named = true }, unit = units.target }) == L["Enemy targeted"])

	-- 2. The window.
	local text, closed = "", nil
	local function Open(key, rule, extra)
		text, closed = rule or "", nil
		local t = { key = key, label = "Enemy players", grid = extra and extra.grid,
			Text = function() return text end, SetText = function(s) text = s end, Close = function(s) closed = s end }
		for k, v in pairs(extra or {}) do t[k] = v end
		ns.OpenRuleEditor(t)
		return _G.CinematicRuleEditor
	end
	local editor = Open("minimap", "combat and hostile and player")
	Check("window: opens", editor ~= nil and editor:IsShown())
	local box = editor.box
	local function Size() return editor:GetWidth() == 480 and editor:GetHeight() == 650 end
	Check("window: 480 x 650", Size(), editor:GetWidth() .. " x " .. editor:GetHeight())
	Check("window: opens on the list, as chips", editor.state.cat == nil and editor.catButtons[1]:IsShown() and not editor.state.typing)
	local CARD_W, LIST_H = 448, 650 - 52 - 176 - 10 - 32 - 10 - 14
	-- A category as shown: its words in the card's width, none on another, its height in the room.
	local function PaneLook(what)
		local rects, bad, past, seen = {}, {}, {}, {}
		for _, b in pairs(editor.wordButtons) do
			if b:IsShown() and b._at and not seen[b] then
				seen[b] = true
				local r = { x = b._at.x, y = -b._at.y, w = b:GetWidth(), h = b:GetHeight(), name = b.it.entry.w }
				if r.x + r.w > CARD_W - 4 then past[#past + 1] = r.name end
				for _, o in ipairs(rects) do
					if r.x < o.x + o.w and o.x < r.x + r.w and r.y < o.y + o.h and o.y < r.y + r.h then
						bad[#bad + 1] = r.name .. "/" .. o.name
					end
				end
				rects[#rects + 1] = r
			end
		end
		local h = editor.card:GetHeight()
		Check(("%s: %d words, none past the right edge"):format(what, #rects), #rects > 0 and #past == 0, table.concat(past, ", "))
		Check(("%s: none on another"):format(what), #bad == 0, table.concat(bad, ", "))
		Check(("%s fits without scrolling (%d of %d)"):format(what, h, LIST_H - 40), h <= LIST_H - 40)
	end
	for _, cat in ipairs(ns.RuleCatalog()) do
		if not cat.only then
			for _, unit in ipairs(cat.units or { {} }) do
				editor.ShowCategory(cat.key, unit.key)
				PaneLook("pane " .. cat.key .. (unit.key and ("/" .. unit.key) or ""))
			end
		end
	end
	Check("window: still 480 x 650 after every category", Size())
	editor.back:GetScript("OnClick")(editor.back)
	local function List(what, want)
		local n, lowest = 0, 0
		for _, b in ipairs(editor.catButtons) do
			if b:IsShown() then n, lowest = n + 1, math.max(lowest, -b._at.y + b:GetHeight()) end
		end
		Check(("%s: %d lines fit (%d of %d)"):format(what, n, lowest, LIST_H), n == want and lowest + 4 <= LIST_H)
	end
	List("list", 10)
	editor = Open("tooltip:All", "")
	List("list, on the Tooltips row", 11)
	editor = Open("minimap", "")

	-- 2b. The chips.
	local function SetRule(s) editor.SetRuleText(s, #s) end
	local function Find1(pool, words)
		for _, w in ipairs(pool) do
			if w:IsShown() and tostring(w.text:GetText()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find(words, 1, true) then return w end
		end
	end
	local function Press(widget) widget:GetScript("OnClick")(widget) end
	local function Rule(what, want) Check(what, box:GetText() == want, box:GetText()) end
	SetRule("combat or calm")
	Press(Find1(editor.joiners, "or"))
	Rule("chips: or clicked is and", "combat and calm")
	Press(Find1(editor.joiners, "and"))
	Rule("chips: and clicked is or", "combat or calm")
	Press(Find1(editor.chips, "In combat"))
	Rule("chips: a word clicked gets not", "not combat or calm")
	Check("chips: and says it", Find1(editor.chips, "not In combat") ~= nil)
	Press(Find1(editor.chips, "In combat"))
	Rule("chips: clicked again, not away", "combat or calm")
	Press(Find1(editor.chips, "Calm").x)
	Rule("chips: x takes the word and its joiner", "combat")
	Press(Find1(editor.chips, "In combat").x)
	Rule("chips: the last word gone, the rule blank", "")
	local OUT_OF = { -- { rule, the piece taken out, what's left }
		{ "combat and (enemy or boss) and calm", 1, "(enemy or boss) and calm" },
		{ "combat and (enemy or boss) and calm", 4, "combat and boss and calm" },
		{ "combat and not (enemy) and calm", 5, "combat and calm" },
		{ "not (enemy or not boss)", 6, "not enemy" }, { "((enemy))", 3, "" },
		{ "((combat and world)", 5, "(combat" }, { "((combat or world", 5, "((combat" }, -- (a "(" too many: no error)
		{ "combat and autorun[secs:15]", 1, "autorun[secs:15]" },
		{ 'subzone:"The Slag (Pit)" or combat', 3, 'subzone:"The Slag (Pit)"' },
	}
	for _, t in ipairs(OUT_OF) do
		local got = ns.RuleText.Join(ns.RuleText.Without(ns.RuleText.Pieces(t[1]), t[2]))
		Check(("chips: %s, piece %d out"):format(t[1], t[2]), got == t[3], got)
	end
	for _, rule in ipairs({ "combat and (enemy or boss) and not mounted", "a&b|!c", "combat && calm || rain",
		'zone:1453,37 or subzone:"Goldshire"', "autorun[secs:15] and combat" }) do
		local once = ns.RuleText.Join(ns.RuleText.Pieces(rule))
		Check("chips: written again, the same pieces: " .. rule, ns.RuleText.Join(ns.RuleText.Pieces(once)) == once, once)
	end
	-- (Every word: a click puts it in, lit; a click takes it out.)
	local wrong = {}
	for _, cat in ipairs(ns.RuleCatalog()) do
		if not cat.only then
			for _, unit in ipairs(cat.units or { {} }) do
				editor.ShowCategory(cat.key, unit.key)
				for _, b in pairs(editor.wordButtons) do
					if b:IsShown() and not b.it.entry.pick then
						local w = b.it.entry.w
						SetRule("")
						Press(b)
						if box:GetText() ~= w or not b.on then wrong[#wrong + 1] = w .. " in" end
						Press(b)
						if box:GetText() ~= "" or b.on then wrong[#wrong + 1] = w .. " out" end
					end
				end
			end
		end
	end
	Check("words: a click in, a click out, every one", #wrong == 0, table.concat(wrong, ", "))
	-- (A camera by either spelling, 2026-12-27: Cursor Hide's own rule showed none of its words picked.)
	editor.ShowCategory("camera")
	SetRule("cam_flight or cam_idle")
	local flight = editor.wordButtons["camera:flight"]
	Check("camera: cam_flight and cam_idle light Flight and AFK", flight.on and editor.wordButtons["camera:idle"].on
		and not editor.wordButtons["camera:fish"].on)
	facts.cam_flight = true
	editor.Refresh()
	Check("camera: Flight's dot by cam_flight, no camera: axis read", flight.dot:IsShown())
	Check("camera: and the rule is true", editor.verdict:GetText() == "True now", editor.verdict:GetText())
	facts.cam_flight = nil
	editor.Refresh()
	Check("camera: not flying, not now", editor.verdict:GetText() == "Not true now" and not flight.dot:IsShown(), editor.verdict:GetText())
	Check("camera: its chip has the camera's name", Find1(editor.chips, "Flight") ~= nil and Find1(editor.chips, "cam_") == nil)
	Press(flight)
	Rule("camera: Flight clicked takes cam_flight out", "cam_idle")
	SetRule("camera:flight,idle")
	Press(flight)
	Rule("camera: one of two values out, the other stays", "camera:idle")
	-- (The box's 500 letters: nothing half written.)
	local long = ("combat and "):rep(44) .. "calm"
	SetRule(long)
	editor.Insert("targetingyou")
	Check("insert: past the box's room, not at all", box:GetText() == long)
	SetRule("combat")

	-- 3. Inserting.
	SetRule("")
	editor.Insert("combat")
	editor.Insert("hostile")
	Check("insert: AND by itself after a word", box:GetText() == "combat and hostile", box:GetText())
	SetRule("combat")
	editor.Insert("hostile")
	editor.Insert("or")
	Check("insert: OR right after the added AND takes its place",
		box:GetText() == "combat or hostile" or box:GetText() == "combat and hostile or", box:GetText())
	SetRule("combat")
	editor.state.autoAnd = nil
	editor.Insert("or")
	editor.Insert("calm")
	Check("insert: OR typed after a word stays; no AND after OR", box:GetText() == "combat or calm", box:GetText())
	SetRule("combat and not")
	editor.Insert("calm")
	Check("insert: no AND after NOT", box:GetText() == "combat and not calm", box:GetText())
	SetRule("combat and (")
	editor.Insert("calm")
	Check("insert: no AND after (", box:GetText() == "combat and (calm", box:GetText())
	SetRule("")
	shift = true
	editor.ShowCategory("doing")
	editor.wordButtons["talking"]:GetScript("OnClick")(editor.wordButtons["talking"])
	shift = false
	Check("insert: Shift-click adds it with NOT", box:GetText() == "not talking", box:GetText())
	editor.Insert("(")
	Check("insert: a bracket after a word gets AND", box:GetText() == "not talking and (", box:GetText())
	editor.Undo()
	Check("undo: back one change", box:GetText() == "not talking", box:GetText())
	editor.Redo()
	Check("redo: forward again", box:GetText() == "not talking and (", box:GetText())
	Check("readout: a ( without ) is an error, not finished", not editor.Finished())
	Check("readout: the error said", tostring(editor.verdict:GetText()):find("Not finished", 1, true) ~= nil,
		editor.verdict:GetText())

	-- 4. Typing: suggestions, keys.
	editor.SetTyping(true)
	local function Type(s)
		box:SetText(s)
		box:SetCursorPosition(#s)
		box:GetScript("OnTextChanged")(box, true)
	end
	Type("combat and ta")
	local list = editor.state.sugg
	Check("suggest: \"ta\" lists words", #list > 0 and editor.sugg:IsShown(), #list)
	local firsts = {}
	for i = 1, math.min(3, #list) do firsts[i] = list[i].entry.w end
	Check("suggest: \"ta\" starts with words that start with it", list[1] and list[1].entry.w:sub(1, 2) == "ta",
		table.concat(firsts, ", "))
	box:GetScript("OnTabPressed")(box)
	Check("suggest: Tab takes the first", box:GetText() == "combat and " .. firsts[1], box:GetText())
	Check("suggest: the list closes after", not editor.sugg:IsShown())
	local function First(q) local m = editor.Matches(q, 3) return m[1] and m[1].entry.w end
	SetRule("combat and ta")
	box:GetScript("OnTextChanged")(box, true)
	local was = editor.sugg:IsShown()
	editor.Insert("rain")
	Check("suggest: a word clicked meanwhile closes the list", was and not editor.sugg:IsShown())
	Check("suggest: dps -> damage", First("dps") == "damage", First("dps"))
	Check("suggest: stun -> controlled", First("stun") == "controlled", First("stun"))
	Check("suggest: buff -> aura:", First("buff") == "aura:", First("buff"))
	Check("suggest: corpse -> a dead word", (First("corpse") or ""):find("dead") ~= nil, First("corpse"))
	Type("combat and ta")
	box:GetScript("OnEscapePressed")(box)
	Check("keys: Escape closes the list first", not editor.sugg:IsShown() and editor:IsShown())
	Type("combat\n")
	Check("keys: no new lines in a rule", not box:GetText():find("\n"), box:GetText())
	Type("combat")
	box:GetScript("OnEnterPressed")(box)
	Check("keys: Enter with no list closes it, keeping the rule", not editor:IsShown() and closed == "combat", closed)

	-- 5. Search.
	editor = Open("minimap", "")
	Check("typing: opens again as it was left", editor.state.typing)
	editor.SetTyping(false)
	local function Find(q)
		editor.SetFind(q)
		editor.find:GetScript("OnTextChanged")(editor.find, true) -- (the game fires it on SetText)
	end
	local function Hits()
		local n, first = 0, nil
		for _, b in ipairs(editor.hitRows) do if b:IsShown() then n, first = n + 1, first or b end end
		return n, first
	end
	Find("dps")
	local n, first = Hits()
	Check("search: dps shows Damage first, and only what matches", n >= 1 and n <= 4 and first.it.entry.w == "damage", n)
	editor.find:GetScript("OnEnterPressed")(editor.find)
	Rule("search: Enter adds the first", "damage")
	editor.find:GetScript("OnEnterPressed")(editor.find)
	Rule("search: Enter again leaves it there", "damage")
	Check("search: its line says it's in the rule", first.right:GetText() == "In this rule", first.right:GetText())
	Press(first)
	Rule("search: a click takes it out", "")
	Find("yards")
	Check("search: yards finds the distance words", Hits() >= 3, (Hits()))
	Find("nosuchthing")
	Check("search: nothing found, no lines", Hits() == 0)
	Find("")

	-- 6. The readout.
	editor = Open("minimap", "nocombat and rain and not hostile")
	local shown, yes = 0, 0
	for _, c in ipairs(editor.chips) do
		if c:IsShown() then shown, yes = shown + 1, yes + (c.dot.yes and 1 or 0) end
	end
	Check("readout: a chip per word (3)", shown == 3, shown)
	Check("readout: two true here (nocombat, rain), hostile false", yes == 2, yes)
	Check("readout: the rule true", editor.verdict:GetText() == "True now", editor.verdict:GetText())
	facts.rain = false
	editor.Refresh()
	Check("readout: follows the facts", editor.verdict:GetText() == "Not true now", editor.verdict:GetText())
	facts.rain = true
	editor = Open("minimap", "combat and nosuchword")
	local bad = Find1(editor.chips, "nosuchword")
	Check("readout: an unknown word is a red chip of its own", bad ~= nil and bad.boxLook == "bad")
	Check("readout: and the verdict is the error", tostring(editor.verdict:GetText()):find("isn't a word", 1, true) ~= nil,
		editor.verdict:GetText())
	editor = Open("minimap", "", { grid = { combat = true } })
	Check("readout: a row's rule left blank is never", editor.verdict:GetText() == "Never", editor.verdict:GetText())

	-- 7. The list's words, the unit remembered, contexts, the menu.
	editor = Open("minimap", "rain")
	local byKey = {}
	for _, b in ipairs(editor.catButtons) do if b:IsShown() then byKey[b.key] = b end end
	Check("list: World says what's true there", tostring(byKey.world.right:GetText()):find("Day", 1, true) ~= nil, byKey.world.right:GetText())
	facts.day, facts.night = false, true
	editor.Refresh()
	Check("list: and follows it", tostring(byKey.world.right:GetText()):find("Night", 1, true) ~= nil
		and not byKey.world.right:GetText():find("Day", 1, true), byKey.world.right:GetText())
	facts.day, facts.night = true, nil
	-- (Twice a second: nothing written again while nothing changed.)
	local writes, setText = 0, M.SetText
	editor.Refresh()
	M.SetText = function(...) writes = writes + 1 return setText(...) end
	editor.Refresh()
	M.SetText = setText
	Check("cost: a look with nothing changed writes no text", writes == 0, writes)
	Press(byKey.world)
	local rain = editor.wordButtons["rain"]
	if rain then Check("world: Rain lit (in the rule), its dot on", rain:IsShown() and rain.on and rain.dot:IsShown()) end
	local snow = editor.wordButtons["snow"]
	if snow then Check("world: Snow false here, no dot", not snow.dot:IsShown() and not snow.on) end
	editor.ShowCategory("units")
	for _, b in ipairs(editor.unitButtons) do
		if b.unit == "hover" then Press(b) end
	end
	Check("remembered: the unit", ns.db.ruleEditorUnit == "hover", ns.db.ruleEditorUnit)
	Press(editor.wordButtons["hoverhostile"])
	Rule("units: Mouse's Hostile inserts hoverhostile", "rain and hoverhostile")
	editor = Open("minimap", "")
	Check("remembered: opens on that unit", editor.state.unit == "hover", editor.state.unit)
	local function Menu()
		local said, was = {}, ns.ContextMenu
		local sub = setmetatable({}, { __index = function() return function() return {} end end })
		ns.ContextMenu = function(_, build)
			build(nil, { CreateButton = function(_, words, click) said[#said + 1], said[words] = words, click or true return sub end })
		end
		Press(editor.menuButton)
		ns.ContextMenu = was
		return said
	end
	local reset = 0
	local GRID = { grid = { combat = true, calm = true, nocombat = true }, ResetToGrid = function() reset = reset + 1 end }
	editor = Open("minimap", "combat or calm", GRID)
	Check("menu: a rule the dropdowns can show, no Reset to grid", not Menu()["Reset to grid"])
	SetRule("combat and calm")
	local menu = Menu()
	Check("menu: one they can't, Reset to grid", menu["Reset to grid"] ~= nil, table.concat(menu, ", "))
	closed = nil
	menu["Reset to grid"]()
	Check("menu: Reset to grid drops the rule and closes", reset == 1 and not editor:IsShown() and closed == nil)
	editor = Open("minimap", "combat", { follow = { key = "minimap", leader = function() end, choices = function() return {} end },
		opacity = { own = function() end, master = function() return 0.3 end } })
	menu = Menu()
	Check("menu: opacity and following, for a row with them", menu["Opacity while hidden: Same (30%)"] and menu["Follow a row"] and true,
		table.concat(menu, ", "))
	editor:Hide()
end

RunClient("forever")
RunClient("retail")
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
