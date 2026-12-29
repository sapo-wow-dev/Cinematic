-- Cinematic > Settings, one page (the mock Tools/settings-one-page-mock.src.html): CineMode's few settings, then Profile
-- and Keybinds, each a view of its own with "< Settings" over it, the parts left out, and + More. The rows are
-- UI/CardKit.lua's. (One page since 2026-12-26; six inner tabs in Options.lua before.)
-- Made with the Cinematic page's body (ns.MakeSettingsTab, Options.lua); Profile and Keybinds the first time each shows.
-- Cost: nothing outside the open page, no loop at all. One event: UPDATE_BINDINGS, once Keybinds is made.
local _, ns = ...
local CreateFrame = ns.TimedFile("UI/SettingsPage.lua")
if not ns.CardPage then return end
local L = ns.L
local WIDTH, ROW_H = ns.CARD_WIDTH, 36
local AT = 224 -- (where a line's control starts: past the kit's 200 for "Opacity while hidden" in Russian)
local INNER = WIDTH - 8 -- (a line's width inside its card)
local MENUS = MenuUtil and MenuUtil.CreateContextMenu and true or false -- (not on Classic Era)
local GOLD, SOFT, GRAY = { 1, 0.82, 0 }, { 0.9, 0.9, 0.9 }, { 0.565, 0.565, 0.585 }

local function DB() return ns.GetDB() end
local function Sec(value) return L["%d sec"]:format(value) end
local function Color(text, c) text:SetTextColor(c[1], c[2], c[3]) end

-- Words to click, with no box round them.
local function Link(kit, parent, words, tip, onClick, font)
	local link = CreateFrame("Button", nil, parent)
	link.words = link:CreateFontString(nil, "OVERLAY", font or "GameFontNormalSmall")
	link.words:SetPoint("LEFT")
	link.words:SetWordWrap(false)
	function link:SetWords(text)
		self.words:SetText(text)
		self:SetSize(math.ceil(self.words:GetStringWidth()) + 4, 22)
	end
	link:SetWords(words)
	link:SetScript("OnClick", onClick)
	if tip then kit.Tooltip(link, tip) end
	link:HookScript("OnEnter", function(self) self.words:SetTextColor(1, 1, 1) end)
	link:HookScript("OnLeave", function(self) Color(self.words, GOLD) end)
	return link
end
-- A part of a card that draws its own row, a hair line over it.
local function Row(P, list, height)
	local row = CreateFrame("Frame", nil, list.host)
	row.hair = P.Hair(row, list.under and 28 or 10)
	function row.fit() return height or ROW_H end
	return list:Part(row)
end

-- CineMode's settings, then the rest ------------------------------------------------------------
local SPEEDS = { quick = { 0.5, 0.5, 0.1 }, normal = { 1.5, 1.5, 0.2 }, slow = { 3, 3, 0.5 } }
local TIMES = { "fadeInTime", "fadeOutTime", "combatFadeInTime" }
local function Speed()
	for name, times in pairs(SPEEDS) do
		local same = true
		for i, key in ipairs(TIMES) do
			if math.abs((tonumber(DB()[key]) or 0) - times[i]) > 0.05 then same = false end
		end
		if same then return name end
	end
	return nil
end
-- Two of them are kept the other way round: on means CineMode stays.
local FLIPPED = { stayInCombat = true, stayWithWindows = true }
local function ExitOn(key)
	local value = DB()[key] and true or false
	return value ~= (FLIPPED[key] or false)
end
local function ExitTip(key)
	return ({ stayInCombat = L["Being in combat brings the UI back."],
		offInParty = L["A party, but not a raid group."],
		offInWorld = L["Anywhere outside cities, dungeons and raids."],
		offInRaidGroup = L["A raid group, wherever you are."],
		offInCities = L["Capital cities, including Dalaran."],
		offInPvP = L["While you're flagged for PvP out in the world."],
		offInDungeons = L["Dungeons and scenarios."],
		stayWithWindows = L["While a game window, like your bags or the map, is open."],
		revealAtNPCs = L["While an NPC window, like a quest giver or vendor, is open."],
		offInBGs = L["Battlegrounds and arenas."],
		offWhileMoving = L["Walking or riding around brings the UI back."],
		revealOnCast = L["Includes mounting and hearthstone casts."],
		revealOnDrag = L["Picking up an item or spell brings the UI back until you put it down."] })[key]
end

-- Your own rule: the Show in row cine:exit (Core.lua's ns.ExitRowOn), which counts while exitByRow is on. The row itself
-- is never shown: the rule editor's way in and out of its ticks is a row's own (Style/CooldownPage.lua's ShowRow).
local ownRow
local function OwnRow()
	if ownRow then return ownRow end
	local key = ns.EXIT_ROW
	local function Key() return key end
	local function SetAlways(value) DB().cineExitAlways = value end
	local parts = ns.ListRowParts(Key, ns.FRAME_COLUMNS, nil, SetAlways, { quiet = true, anyFight = true })
	ownRow = { parts = parts }
	function ownRow.Target()
		if not ownRow.row then
			local hold = CreateFrame("Frame")
			hold:Hide()
			local kit = setmetatable({ controls = {}, Refresh = function() end }, { __index = ns.GRID_KIT })
			ownRow.row = ns.GridRow(kit, hold, 0, { edit = true }, {
				always = { isOn = function() return DB().cineExitAlways end, set = SetAlways }, menus = parts.menus,
				rule = { key = Key, label = function() return L["Turns off in"] end, grid = parts.grid, words = parts.words,
					apply = parts.apply } })
		end
		return ownRow.row.RuleTarget()
	end
	return ownRow
end
local function RuleWords()
	local rules = DB().frameRules
	local text = rules and rules[ns.EXIT_ROW]
	if type(text) == "string" and text:find("%S") then return text end
	local words = OwnRow().parts.words()
	if DB().cineExitAlways or #words > 0 then return ns.GridRule(DB().cineExitAlways and true or false, words, ns.RuleFightAlone(ns.EXIT_ROW)) end
	return nil
end
local function OwnRule() return DB().exitByRow and RuleWords() or nil end
local function OpenOwnRule(done)
	local target, new = OwnRow().Target(), not OwnRule()
	local rules = DB().frameRules
	local kept, close = rules and rules[ns.EXIT_ROW], target.Close
	-- (A new one starts blank, whatever an unused row still has ticked; closed blank, that stays as it was.)
	if new then target.Text = function() return "" end end
	function target.Close(typed)
		if new and not (typed:find("%S") and ns.CompileRule(typed)) then
			DB().frameRules = DB().frameRules or {}
			DB().frameRules[ns.EXIT_ROW] = kept
		else
			close(typed)
			DB().exitByRow = RuleWords() ~= nil
		end
		done()
	end
	ns.OpenRuleEditor(target)
end
local function ClearOwnRule()
	DB().cineExitAlways = false
	OwnRow().Target().Close("")
	DB().exitByRow = false
end

local function OffWords()
	local on = {}
	for _, exit in ipairs(ns.CINE_EXITS) do
		if ExitOn(exit[1]) then on[#on + 1] = L[exit[2]] end
	end
	if OwnRule() then on[#on + 1] = L["your rule"] end
	if #on == 0 then return L["Nothing"], false end
	if #on < 4 then return table.concat(on, ", "), true end
	return on[1] .. ", " .. on[2] .. " + " .. (#on - 2), true
end

-- The switches, two in a row.
local function ExitGrid(P, list)
	local grid = CreateFrame("Frame", nil, list.host)
	local cells, seen, left = {}, {}, 28
	local wide = math.floor((INNER - left - 14) / 2)
	for i, exit in ipairs(ns.CINE_EXITS) do
		local key = exit[1]
		local cell = CreateFrame("Frame", nil, grid)
		cell:SetSize(wide, ROW_H)
		cell.list, cell.label, cell.key = list, L[exit[2]], key
		cell.edges = { top = cell, bottom = cell, left = cell, right = cell }
		cell.hair = P.Hair(cell, 0)
		cell.text = P.Text(cell, "GameFontHighlight", cell.label, "LEFT", 0)
		P.Fit(cell.text, wide - 62)
		cell.searchAlways = true
		cell.switch = P.Switch(cell, { key = key, tip = ExitTip(key),
			get = function() return ExitOn(key) end,
			set = function(on)
				if FLIPPED[key] then DB()[key] = not on else DB()[key] = on end
			end })
		cell.switch:ClearAllPoints()
		cell.switch:SetPoint("RIGHT", cell, "RIGHT", -14, 0)
		cells[i] = cell
	end
	function grid.fit()
		local n = 0
		for _, cell in ipairs(cells) do
			-- (Casting and Dragging something: only for who has them on, from before 2026.)
			local rare = cell.key == "revealOnCast" or cell.key == "revealOnDrag"
			if rare and ExitOn(cell.key) then seen[cell.key] = true end
			local here = not rare or seen[cell.key] or false
			cell:SetShown(here)
			if here then
				cell:ClearAllPoints()
				cell:SetPoint("TOPLEFT", grid, "TOPLEFT", left + (n % 2) * wide, -math.floor(n / 2) * ROW_H)
				n = n + 1
			end
		end
		return math.ceil(n / 2) * ROW_H
	end
	list:Part(grid)
end

local LANGUAGES = { { value = "enUS", text = "English" }, { value = "deDE", text = "Deutsch" }, { value = "esES", text = "Español" },
	{ value = "frFR", text = "Français" }, { value = "itIT", text = "Italiano" }, { value = "koKR", text = "한국어" },
	{ value = "ptBR", text = "Português (Brasil)" }, { value = "ruRU", text = "Русский" }, { value = "zhCN", text = "简体中文" },
	{ value = "zhTW", text = "繁體中文" } }
-- The language Cinematic's text is in: the account's, set as the addon loads (Locales.lua), so a change asks to reload.
local function LanguageButton(P, kit)
	local list = { { value = "auto", text = L["Game language"] } }
	for _, each in ipairs(LANGUAGES) do list[#list + 1] = each end
	local function Now() return CinematicDB and CinematicDB.language or "auto" end
	local function Choose(value)
		if not CinematicDB or value == Now() then return end
		CinematicDB.language = value ~= "auto" and value or nil
		ns.ShowPopup("CINEMATIC_LANGUAGE_RELOAD")
	end
	return function(row)
		local drop = P.Drop({ get = Now, set = Choose }, function() return list end, L["Needs a reload."])(row)
		if drop.Wanted() then return drop end
		-- (No dropdowns on this client: a button that steps through them.)
		local step = ns.PanelButton(row)
		step:SetSize(180, 22)
		step:SetPoint("LEFT", row, "LEFT", AT, 0)
		step.searchSkip = true
		function step:Refresh()
			for _, each in ipairs(list) do if each.value == Now() then self:SetText(each.text) end end
		end
		step:SetScript("OnClick", function(self)
			for i, each in ipairs(list) do
				if each.value == Now() then
					Choose(list[i % #list + 1].value)
					break
				end
			end
			self:Refresh()
		end)
		kit.Tooltip(step, L["Needs a reload."])
		step.Wanted = function() return true end
		kit.AddControl(step)
		return step
	end
end

local function KeysSet(more)
	local n = 0
	for _, bind in ipairs(ns.KEYBIND_ROWS) do
		if (not more or not bind.common) and (not bind.show or bind.show())
			and (GetBindingKey(bind.action) or bind.action == "CINEMATIC_PINFRAME" and DB().pinClick) then n = n + 1 end
	end
	if not more then
		for _, group in ipairs(ns.KeyGroups()) do
			if GetBindingKey("CLICK " .. ns.FRAME_KEY_BUTTON .. ":g" .. tostring(group.id)) then n = n + 1 end
		end
	end
	return n
end

local function MakeHome(view, page, kit, Go)
	local body = view.body
	local P = ns.CardPage(kit, view.canvas, body, { tab = page, at = AT, on = function() return true end, paint = function() view.Paint() end })
	local healthy, layout
	local loads = {}
	function view.Paint()
		-- (In the gamepad UI, whose layout is on there.)
		if layout then
			local pad = ns.CineLayoutSwitch.PadLine()
			layout.switch.liveTip = pad and layout.tip .. "\n\n" .. pad or nil
		end
		healthy.switch.liveTip = not DB().calmEndsAtFullPet and L["Once your health and power are full."] or nil
		for _, button in ipairs(loads) do ns.PaintLoadButton(button) end
	end
	local card = P.Card()
	kit.SetSection(page, L["Fading"])
	card:Line(L["Start in CineMode"], { switch = { key = "fadeUI", tip = L["CineMode turns on by itself when you log in."] } })
	-- The welcome window's Cinematic layout switch, its own code (Profiles/Welcome.lua ns.CineLayoutSwitch). No key:
	-- it's more than one setting, so Reset page leaves it alone.
	local cine = ns.CineLayoutSwitch
	if cine and cine.Has() then
		local tip = L["Bars centered, menus in a corner, and no buffs or minimap in fights."]
		-- (Regenerate beside it while it's on: our Edit Mode layout made again from the code. In the "..." menu till
		-- 2026-12-29.)
		layout = card:Line(L["Cinematic layout"], { switch = { get = cine.On, set = cine.Set, tip = tip }, button = function(row)
			local button = ns.PanelButton(row)
			button:SetText(L["Regenerate"])
			button:SetSize(math.max(96, math.ceil(button:GetFontString():GetStringWidth()) + 24), 22)
			button:SetPoint("RIGHT", row, "RIGHT", -82, 0)
			button:SetScript("OnClick", function()
				-- (On with the older Shoulder Cam layout too: Edit Mode then back on that one.)
				if not ns.RegenerateLayout(ns.LAYOUT_NAME) or ns.db.editModeLayout == ns.LAYOUT_NAME then return end
				ns.chardb.layoutPending = nil
				ns.ApplyProfileLayout()
			end)
			kit.Tooltip(button, L["Rebuilds this layout, undoing your Edit Mode changes to it."])
			button.Wanted = cine.On
			return button
		end })
		layout.tip = tip
	end
	local fading = card:Line(L["Fading"], { opens = true, picks = { get = Speed,
		set = function(name)
			for i, key in ipairs(TIMES) do DB()[key] = SPEEDS[name][i] end
		end,
		choices = { { "quick", L["Quick"] }, { "normal", L["Normal"] }, { "slow", L["Slow"] } } },
		value = function() return Speed() and "" or L["Custom"], true end })
	fading.sub:Line(L["Fade in"], { slider = { key = "fadeInTime", min = 0, max = 10, step = 0.1, fmt = L["%.1f sec"] } })
	fading.sub:Line(L["Fade out"], { slider = { key = "fadeOutTime", min = 0, max = 10, step = 0.1, fmt = L["%.1f sec"] } })
	fading.sub:Line(L["In a fight"], { slider = { key = "combatFadeInTime", min = 0, max = 10, step = 0.1, fmt = L["%.1f sec"],
		tip = L["How long things take to come up in a fight."] } })
	fading.sub:Line(L["Opacity while hidden"], { slider = { key = "hiddenAlpha", min = 0, max = 100, step = 5, scale = 100,
		tip = L["How much of what CineMode hides still shows."] .. " " .. L["A row's Rule editor can set its own."],
		changed = function() ns.BumpSettings() end } })
	fading.sub:Line(L["Start with your cast"], { when = function() return ns.StaysInCombat(DB()) end,
		switch = { key = "fadeInOnHostileCast", tip = L["Casting at an enemy brings your combat frames up before the fight starts."] } })
	local after = card:Line(L["After a fight"], { opens = true, opensWhen = function() return (tonumber(DB().calmTime) or 0) > 0 end,
		slider = { key = "calmTime", min = 0, max = 120, step = 5, tip = L["The Calm Timer: how long after a fight before CineMode comes back."],
			fmt = function(value) return value == 0 and L["Right away"] or Sec(value) end } })
	healthy = after.sub:Line(L["End early when healthy"], { switch = { key = "calmEndsAtFull",
		tip = L["Once your health and power, and your pet's, are full."] } })
	-- (Kept for who set them, with no control since 2026-12-26: Reset page and the profiles still have them.)
	for _, key in ipairs({ "calmFullAfter", "calmEndsAtFullPet", "returnDelay" }) do kit.RecordKey(page, key) end

	kit.SetSection(page, L["Exit CineMode"]) -- (the profile parts look them up by it: ProfileModules.lua)
	local off = card:Line(L["Turns off in"], { opens = true, value = OffWords })
	ExitGrid(P, off.sub)
	local function Moving() return DB().offWhileMoving end
	off.sub:Line(L["Back after stopping"], { when = Moving, slider = { key = "movingStillAfter", min = 1, max = 60, step = 1, fmt = Sec,
		tip = L["CineMode comes back once you've stood still this long."] } })
	off.sub:Line(L["Back after moving"], { when = Moving, slider = { key = "movingBackAfter", min = 1, max = 60, step = 1, fmt = Sec,
		tip = L["CineMode comes back once you've kept moving this long."] } })
	do
		local row = Row(P, off.sub)
		row.when = function() return ns.GRID_MENUS or OwnRule() ~= nil end
		row.RowId = function() return ns.EXIT_ROW end -- (/cine find row:cine:exit)
		local function Done()
			P.Touched()
			kit.Refresh()
		end
		local function Open() OpenOwnRule(Done) end
		row.add = Link(kit, row, "+ " .. L["Your own rule"], L["Turns CineMode off by a rule you write."], Open)
		row.add:SetPoint("LEFT", 28, 0)
		row.text = P.Text(row, "GameFontHighlight", L["Your rule"], "LEFT", 28)
		row.rule = Link(kit, row, "", L["Click to open the editor."], Open)
		row.rule:SetPoint("LEFT", AT, 0)
		row.rule.searchSkip = true
		row.clear = ns.SkinClose(CreateFrame("Button", nil, row, "UIPanelCloseButton"))
		row.clear:SetSize(20, 20)
		row.clear:SetPoint("RIGHT", -10, 0)
		row.clear:SetScript("OnClick", function()
			ClearOwnRule()
			Done()
		end)
		kit.Tooltip(row.clear, L["Removes your rule."])
		function row.fit()
			local rule = OwnRule()
			row.add:SetShown(rule == nil)
			row.text:SetShown(rule ~= nil)
			row.rule:SetShown(rule ~= nil)
			row.clear:SetShown(rule ~= nil)
			if rule then
				row.rule:SetWords(rule)
				local room = INNER - AT - 40
				row.rule.words:SetWidth(row.rule:GetWidth() > room and room or 0)
				if row.rule:GetWidth() > room then row.rule:SetWidth(room) end
			end
			return ROW_H
		end
		P.ownRule = row
		for _, key in ipairs({ "exitByRow", "cineExitAlways" }) do kit.RecordKey(page, key) end
		local lists = { "calmShow", "quietShow", "rowFollow", "frameRules" }
		for c = 2, #ns.FRAME_COLUMNS do lists[#lists + 1] = ns.FRAME_COLUMNS[c][3] end
		for _, list in ipairs(lists) do
			kit.RecordKey(page, list)
			kit.RecordRow(page, list, ns.EXIT_ROW)
		end
	end
	-- (Set from each page's row on the Overview, recorded here as this page's still.)
	kit.SetSection(page, L["Allow outside CineMode"])
	for _, tick in pairs(ns.OUTSIDE_EFFECT or {}) do kit.RecordKey(page, tick) end
	for _, tick in pairs(ns.OUTSIDE_CINE or {}) do kit.RecordKey(page, tick) end
	kit.RecordKey(page, "outsideCinePlates")
	kit.RecordKey(page, "outsideCineCameras")

	card = P.Card({ gap = 12 })
	local profile = card:Line(L["Profile"], { go = function() Go("profile") end,
		value = function() return ns.ProfileChosen() and ns.ProfileLabel(ns.ActiveProfile()) or "", true end })
	profile.text.searchLabel, profile.searchFormerPage = L["Profiles"], true -- (found over the Profiler: UI/Find.lua's Score)
	local keys = card:Line(L["Keybinds"], { go = function() Go("keys") end, value = function()
		local n = KeysSet()
		return n > 0 and L["%d set"]:format(n) or L["None set"], true
	end })
	keys.searchFormerPage = true
	local function HelpersIn() return ns.ModuleWanted("qol") end
	local parts = ns.UnloadedParts()
	ns.unloadedButtons = {}
	if #parts > 0 then
		local names, widest = {}, 0
		for i, each in ipairs(parts) do names[i] = L[each.hub] end
		local left = card:Line(L["Left out"], { opens = true, value = function() return table.concat(names, ", "), true end })
		for i, each in ipairs(parts) do
			local line = left.sub:Line(names[i], { button = function(row)
				local button = ns.MakeLoadButton(row, each.part)
				button.short = true
				button:SetPoint("RIGHT", row, "RIGHT", -14, 0)
				button.Wanted = function() return true end
				ns.unloadedButtons[each.part] = button
				loads[#loads + 1] = button
				widest = math.max(widest, button:GetWidth() or 0)
				return button
			end })
			line.button.what = line.text -- (its name: /cine debug loadparts)
			line:EnableMouse(true)
			kit.Tooltip(line, each.what)
		end
		for _, button in ipairs(loads) do button.minWidth = widest end
		function view.ShowLeftOut() P.Open(left, true) end
	end
	-- Quality of Life: a part of its own (Modules.lua), in or out at once (in a fight, on for the first time as it ends).
	-- (Here since 2026-12-28; a hub in the left list before.)
	local helpers = card:Line(L["Quality of Life"], { go = function() Go("qol") end,
		goWhen = function() return HelpersIn() and ns.ModuleLoaded("qol") end,
		switch = { label = L["Quality of Life"], get = HelpersIn, set = function() ns.FlipLoadPart("qol") end,
			tip = L["Helpers for windows, gear, chat, fishing and your class, and the wheels."] } })
	helpers.switch.noSettingId = true -- (the account's, not a profile setting)
	P.helpers = helpers

	local more = P.More()
	local mini = more:Line(L["Minimap button"], { opens = true, switch = { key = "minimapButton",
		tip = L["Click it for quick options and a link to these settings, drag to move it."],
		set = function(on)
			DB().minimapButton = on
			if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
		end } })
	mini.sub:Line(L["Glow while a Vision works"], { switch = { key = "minimapHelper",
		tip = L["The minimap button glows while a vision is doing something."] } })
	if AddonCompartmentFrame then
		more:Line(L["In the game's addon list"], { switch = { key = "addonCompartment",
			tip = L["Lists Cinematic in the game's addon list by the minimap."],
			set = function(on)
				DB().addonCompartment = on
				if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
			end } })
	end
	more:Line(L["Language"], { at = true, button = LanguageButton(P, kit) })
	-- (Only in English, so its words aren't looked up: the other languages have their own word for distances.
	-- The account's, as the language is; nil is yards. ns.distanceUnit is the one in use: Locales.lua.)
	if ns.distanceUnit then
		more:Line("Distance unit", { picks = { tip = L["Needs a reload."],
			get = function() return CinematicDB and CinematicDB.distanceUnit or "yards" end,
			set = function(value)
				if not CinematicDB then return end
				CinematicDB.distanceUnit = value ~= "yards" and value or nil
				if value ~= ns.distanceUnit then ns.ShowPopup("CINEMATIC_DISTANCE_RELOAD") end
			end,
			choices = { { "yards", "Yards" }, { "meters", "Meters" } } } })
	end
	more:Line(L["Menu look"], { picks = {
		tip = L["The look of Cinematic's settings windows: HD is flat and dark, and SD looks like the game's own."],
		get = function() return CinematicDB and CinematicDB.menuSkin or "auto" end,
		set = function(value)
			if CinematicDB then CinematicDB.menuSkin = value ~= "auto" and value or nil end
			ns.ApplyMenuSkin()
		end,
		choices = { { "auto", L["Auto"] }, { "HD", "HD" }, { "SD", "SD" } } } })
	ns.menuBackingCheck = more:Line(L["Solid background"], { switch = { key = "menuBacking",
		tip = L["The world doesn't show through this window."],
		set = function(on)
			DB().menuBacking = on
			if ns.ApplyMenuBacking then ns.ApplyMenuBacking() end
		end } }).switch -- (for the checks)
	more:Line(L["Suggest /cine commands"], { switch = { key = "slashComplete", tip = L["While you type /cine in chat."] } })
	if ns.isForever then -- (only the boat cards send anything, and they're Forever's: BoatRide.lua)
		more:Line(L["Share boat times"], { switch = { key = "shareData",
			tip = L["Sends your guild and party the time a boat or zeppelin you watched left, and takes theirs, for " ..
				"the dock countdown. Nothing else is sent."],
			set = function(on)
				DB().shareData = on
				if ns.BoatWake then ns.BoatWake() end
			end } })
	end
	P.Done("Settings")
	return P
end

-- Profile --------------------------------------------------------------------------------------
local PROFILE_H = 42
local function MakeProfiles(view, page, kit)
	local body = view.body
	kit.SetSection(body, L["Profiles"])
	local P = ns.CardPage(kit, view.canvas, body, { tab = page, on = function() return true end })
	local levels = {} -- (a built-in's welcome level: its line, and what flashes as it's picked)
	for _, level in ipairs(ns.WELCOME_LEVELS) do levels[level.profile] = level end
	local picker = ns.IconBrowser(view.canvas, function(name, file)
		ns.SetProfileIcon(name, file)
		P.Layout()
	end)
	local active -- (none till a new player picks one: Cinematic does nothing till then)

	local function Switch(name, again)
		picker:Hide()
		-- (The first pick asks about game settings first; Continue comes back here.)
		if not ns.GameSettingsAgreed(again) then return end
		if not ns.SetProfile(name) then return end -- (in a fight: it said so)
		ns.ProfilePartsPicked(name) -- (Auto-Hide UI, Blank Slate: no Visions; asks to reload)
		ns.PreviewProfile(name)
		-- (Cinema: Vitals Vision's screen edges for a moment. Another profile ends that look at once.)
		if ns.StopVitalsFlash then ns.StopVitalsFlash() end
		if levels[name] and levels[name].flash == "vitals" and ns.FlashVitals then ns.FlashVitals(2) end
	end
	-- (Named after the one it starts from, no asking: My Cinema, or a copy of yours with a number.)
	local function NewFromActive()
		local from = ns.ActiveProfile()
		local base = ns.IsBuiltinProfile(from) and L["My %s"]:format(ns.ProfileLabel(from)) or from
		local name, n = base, 1
		while ns.ProfileExists(name) do
			n = n + 1
			name = base .. " " .. n
		end
		ns.NewProfile(name)
		kit.Refresh()
	end
	local function Tip(name)
		for _, profile in ipairs(ns.BUILTIN_PROFILES) do
			if profile.name == name then return profile.tip end
		end
		return ns.ProfileNote(name) or L["Your own profile."]
	end
	local function Menu(row)
		if not MENUS then return end
		local name = row.name
		local own = not ns.IsBuiltinProfile(name)
		ns.ContextMenu(row, function(_, root)
			ns.MenuTitle(root, ns.ProfileLabel(name))
			-- (A copy of that one: switched to first, as New profile copies the active one.)
			root:CreateButton(L["Copy profile"], function()
				picker:Hide()
				local function Copy()
					if name ~= ns.ActiveProfile() and not ns.SetProfile(name) then return end
					NewFromActive()
				end
				if ns.GameSettingsAgreed(Copy) then Copy() end
			end)
			if own then
				root:CreateButton(L["Rename"], function() ns.ShowPopup("CINEMATIC_PROFILE_RENAME", nil, nil, name) end)
				root:CreateButton(L["Description"], function() ns.ShowPopup("CINEMATIC_PROFILE_NOTE", nil, nil, name) end)
				root:CreateButton(L["Change icon"], function() picker:Open(row, name, ns.ProfileIcon(name)) end)
			end
			root:CreateButton(L["Export"], function() ns.ShowExport(name) end)
			if name == active and (not own or ns.HasResetPoint(name)) then
				root:CreateButton(L["Reset"], ns.AskResetProfile)
			end
			root:CreateButton(L["Save"], function() ns.SaveProfilePoint(name) end) -- (what Reset goes back to)
			root:CreateButton(L["Backups"], function() ns.ShowBackups(name) end)
			if own then
				ns.MenuDivider(root)
				root:CreateButton("|cffff4040" .. L["Delete"] .. "|r", function()
					ns.ShowPopup("CINEMATIC_PROFILE_DELETE", name, nil, name)
				end)
			end
		end)
	end

	local card = P.Card()
	local list = CreateFrame("Frame", nil, card.host)
	local rows = {}
	local function MakeRow(i)
		local row = CreateFrame("Button", nil, list)
		row:SetSize(INNER, PROFILE_H)
		row:SetPoint("TOPLEFT", 0, -(i - 1) * PROFILE_H)
		row.hair = P.Hair(row, 10)
		row.hair:SetShown(i > 1)
		row.over = row:CreateTexture(nil, "BACKGROUND")
		row.over:SetAllPoints()
		row.over:SetColorTexture(1, 1, 1, 0.04)
		row.over:Hide()
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(28, 28)
		row.icon:SetPoint("LEFT", 12, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		ns.FlatStyle.Rounded(row, row.icon)
		row.label = P.Text(row, "GameFontHighlight", "", "LEFT", 52)
		row.label.searchSkip = nil
		row.changed = P.Text(row, "GameFontHighlightSmall", L["(changed)"], "LEFT")
		row.changed:ClearAllPoints()
		row.changed:SetPoint("LEFT", row.label, "RIGHT", 8, 0)
		Color(row.changed, GRAY)
		row.check = row:CreateTexture(nil, "ARTWORK")
		row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		row.check:SetSize(22, 22)
		row.check:SetPoint("RIGHT", MENUS and -50 or -14, 0)
		if MENUS then
			row.dots = Link(kit, row, "...", L["Copy, rename, export and more."], function() Menu(row) end, "GameFontNormal")
			row.dots.words.searchLabel = L["Export"] -- (what's looked for that only its menu has)
			row.dots:SetSize(28, 26)
			row.dots.words:ClearAllPoints()
			row.dots.words:SetPoint("CENTER", 0, 3)
			row.dots:SetPoint("RIGHT", -10, 0)
		end
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", function(self, mouse)
			if mouse == "RightButton" then return Menu(self) end
			if self.name ~= active then return Switch(self.name, function() self:Click("LeftButton") end) end
			-- (No menus on this client: the active one's icon.)
			if not MENUS and not ns.IsBuiltinProfile(self.name) then picker:Open(self, self.name, ns.ProfileIcon(self.name)) end
		end)
		row:SetScript("OnEnter", function(self)
			self.over:Show()
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(ns.ProfileLabel(self.name), 1, 0.82, 0)
			GameTooltip:AddLine(Tip(self.name), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function(self)
			self.over:Hide()
			GameTooltip:Hide()
		end)
		rows[i] = row
		return row
	end
	function list.fit()
		active = ns.ProfileChosen() and ns.ActiveProfile() or nil
		local names = ns.ProfileNames()
		for i, name in ipairs(names) do
			local row = rows[i] or MakeRow(i)
			row.name = name
			row.icon:SetTexture(ns.ProfileIcon(name))
			row.label:SetText(ns.ProfileLabel(name))
			row.label:SetWidth(0)
			if row.label:GetStringWidth() > 330 then row.label:SetWidth(330) end
			Color(row.label, name == active and GOLD or SOFT)
			row.check:SetShown(name == active)
			-- (Only a built-in's: one of yours saves as you go, so there's nothing to go back to.)
			row.changed:SetShown(name == active and ns.IsBuiltinProfile(name) and ns.ProfileChanged())
			row:Show()
		end
		for i = #names + 1, #rows do rows[i]:Hide() end
		return #names * PROFILE_H
	end
	card:Part(list)
	local foot = Row(P, card, PROFILE_H)
	foot.new = Link(kit, foot, "+ " .. L["New profile"], L["Makes a copy of the active profile as your own."], NewFromActive)
	foot.new:SetPoint("LEFT", 12, 0)
	foot.backups = Link(kit, foot, L["Backups"], L["Brings back an older copy of a profile."], function() ns.ShowBackups() end)
	foot.backups:SetPoint("RIGHT", -14, 0)
	foot.import = Link(kit, foot, L["Import"], L["Adds a profile someone shared with you."], function() ns.ShowImport() end)
	foot.import:SetPoint("RIGHT", foot.backups, "LEFT", -16, 0)
	if not MENUS then -- (the menu's, for the active one)
		local own = Row(P, card)
		local function Popup(which, arg) return function() ns.ShowPopup(which, arg and ns.ActiveProfile() or nil, nil, ns.ActiveProfile()) end end
		local at = 12
		for _, each in ipairs({
			{ L["Rename"], L["Rename the active profile (your own ones only)."], Popup("CINEMATIC_PROFILE_RENAME"), true },
			{ L["Description"], L["Write what the active profile is for."], Popup("CINEMATIC_PROFILE_NOTE"), true },
			{ L["Export"], L["Gives you the active profile as text to share."], function() ns.ShowExport() end },
			{ L["Save"], L["Saves the active profile as the point Reset goes back to."], function() ns.SaveProfilePoint(ns.ActiveProfile()) end },
			{ L["Reset"], L["Puts the active profile back to how you last saved it."], ns.AskResetProfile },
			{ L["Delete"], L["Delete the active profile (your own ones only), switching to %s."]:format(ns.ProfileLabel(ns.DEFAULT_PROFILE)),
				Popup("CINEMATIC_PROFILE_DELETE", true), true } }) do
			local link = Link(kit, own, each[1], each[2], each[3])
			link:SetPoint("LEFT", at, 0)
			at = at + link:GetWidth() + 14
			link.ownOnly = each[4]
			own[#own + 1] = link
		end
		function own.fit()
			local mine = active ~= nil and not ns.IsBuiltinProfile(active)
			for _, link in ipairs(own) do
				local on = active ~= nil and (mine or not link.ownOnly)
				link:SetEnabled(on)
				link:SetAlpha(on and 1 or 0.4)
			end
			return ROW_H
		end
	end
	card = P.Card({ gap = 12 })
	local mine = card:Line(L["Only for this character"], { switch = { label = L["Only for this character"],
		tip = L["This character keeps its own profile."],
		get = function() return ns.IsCharacterProfile() end, set = function(on) ns.SetCharacterProfile(on) end } })
	mine.switch.noSettingId = true -- (the character's, not a profile setting: no id for /cine find)
	ns.profileParts = { rows = rows, foot = foot, character = mine.switch, Menu = Menu, NewFromActive = NewFromActive } -- (the tests')
	P.Done("Profile")
	return P
end

-- Keybinds -------------------------------------------------------------------------------------
local KEY_W = 120
-- An action's two slots at a row's right: its key, a "+" for a second till that's set.
local function KeySlots(kit, row, action)
	local first, second = kit.CreateKeybindButton(row, action, 1), kit.CreateKeybindButton(row, action, 2)
	row.first, row.second = first, second
	local none = "|cff808080" .. L["Not set"] .. "|r"
	function first.Words(key)
		row.has = key ~= nil
		return key or none
	end
	function second.Words(key) return key or "+" end
	local function Place()
		local plus = second:GetText() == "+"
		second:SetShown(not plus or row.has or false)
		first:ClearAllPoints()
		second:ClearAllPoints()
		first:SetWidth(KEY_W)
		second:SetWidth(plus and 24 or KEY_W)
		if plus then
			first:SetPoint("RIGHT", row, "RIGHT", -10, 0)
			second:SetPoint("RIGHT", first, "LEFT", -6, 0)
		else
			second:SetPoint("RIGHT", row, "RIGHT", -10, 0)
			first:SetPoint("RIGHT", second, "LEFT", -6, 0)
		end
	end
	hooksecurefunc(second, "SetText", Place) -- (after the first's, each time the keys are read)
	Place()
end
ns.SettingsKit = { Link = Link, Row = Row, KEY_W = KEY_W } -- (UI/QolPage.lua's, and its two views')

local function MemberNames(group)
	local names = {}
	for _, picks in ipairs(ns.FRAME_KEY_ROWS or {}) do
		for _, item in ipairs(picks) do
			for _, member in ipairs(group.members or {}) do
				if member == item.key then names[#names + 1] = item.hoverLabel or item.label break end
			end
		end
	end
	return names
end
local function MemberAt(group, key)
	for i, member in ipairs(group.members or {}) do
		if member == key then return i end
	end
end
-- The frames a key group's key hides, in a menu of ticks by heading: made as it opens.
local function PickFrames(owner, group, changed)
	if not (MENUS and group) then return end
	ns.ContextMenu(owner, function(_, root)
		for _, picks in ipairs(ns.FRAME_KEY_ROWS or {}) do
			local sub
			for _, item in ipairs(picks) do
				if ns.OptionAvailable(item) then
					sub = sub or root:CreateButton(picks.heading)
					sub:CreateCheckbox(item.hoverLabel or item.label,
						function() return MemberAt(group, item.key) ~= nil end,
						function()
							group.members = group.members or {}
							local at = MemberAt(group, item.key)
							if at then table.remove(group.members, at) else group.members[#group.members + 1] = item.key end
							ns.KeyGroupsChanged()
							changed()
							return MenuResponse and MenuResponse.Refresh
						end)
				end
			end
		end
	end)
end

local function MakeKeybinds(view, page, kit)
	local body = view.body
	local P = ns.CardPage(kit, view.canvas, body, { tab = page, on = function() return true end })
	local moreKeys = false
	local card = P.Card()
	-- Keys an old tab's switch left off (ns.KeybindsOff, before 2026-12-25): there only while some are.
	do
		local off = Row(P, card)
		local turnOn = ns.PanelButton(off)
		turnOn:SetText(L["Turn keys back on"])
		turnOn:SetSize(math.max(180, turnOn:GetFontString():GetStringWidth() + 24), 22)
		turnOn:SetPoint("LEFT", 10, 0)
		kit.Tooltip(turnOn, L["Some of your Cinematic keys are switched off. Click to turn them all on."])
		function off.when()
			local some = ns.KeybindsOff()
			turnOn:SetShown(some)
			return some
		end
		turnOn:SetScript("OnClick", function()
			ns.TurnKeybindsOn()
			P.Layout()
		end)
		ns.keybindsOffButton = turnOn -- (the tests')
	end
	ns.keybindRows = {} -- (the rows' actions, in order: the tests')
	local rows = {}
	for _, bind in ipairs(ns.KEYBIND_ROWS) do
		-- (A key for something this client doesn't have, or in a part left out: no row.)
		-- (live: a part switched with no reload: its row made, there only while it's on.)
		local here = not bind.show or bind.show()
		if here or bind.live then
			if here then ns.keybindRows[#ns.keybindRows + 1] = bind.action end
			local row = Row(P, card)
			row.text = P.Text(row, "GameFontHighlight", bind.label, "LEFT", 12)
			row.text.searchSkip, row.text.searchLabel = nil, bind.find
			P.Fit(row.text, INNER - 12 - KEY_W * 2 - 26)
			row:EnableMouse(true)
			kit.Tooltip(row, bind.tip)
			KeySlots(kit, row, bind.action)
			if bind.action == "CINEMATIC_PINFRAME" then row.first.pinClickSlot, row.second.pinClickSlot = true, true end
			if not bind.common then
				row.when = function() return moreKeys and (not bind.live or bind.show()) end
				row.searchAlways = here
				row.openSection = function()
					moreKeys = true
					P.Layout()
				end
			end
			rows[bind.action] = row
		end
	end
	do
		local row = Row(P, card)
		row.more = Link(kit, row, "", nil, function()
			moreKeys = not moreKeys
			kit.StopListening()
			P.Layout()
		end, "GameFontNormal")
		row.more:SetPoint("LEFT", 12, 0)
		row.count = P.Text(row, "GameFontHighlightSmall", "", "RIGHT", -14)
		Color(row.count, GRAY)
		function row.fit()
			row.more:SetWords((moreKeys and "- " or "+ ") .. L["More"])
			local n = moreKeys and 0 or KeysSet(true)
			row.count:SetText(n > 0 and L["%d set"]:format(n) or "")
			return ROW_H
		end
		P.moreKeys = row
	end

	-- Key groups (Frames.lua's db.keyGroups): a key for the frames you pick, hiding or showing just those.
	kit.SetSection(body, L["Key groups"])
	card = P.Card({ gap = 12 })
	local list = CreateFrame("Frame", nil, card.host)
	local groups = {}
	local function MakeGroup(i)
		local row = CreateFrame("Frame", nil, list)
		row:SetSize(INNER, ROW_H)
		row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
		row.hair = P.Hair(row, 10)
		row.hair:SetShown(i > 1)
		row.edit = ns.SkinEditBox(CreateFrame("EditBox", nil, row, "InputBoxTemplate"))
		row.edit:SetSize(118, 20)
		row.edit:SetPoint("LEFT", 16, 0)
		row.edit:SetAutoFocus(false)
		row.edit:SetMaxLetters(40)
		row.edit:SetFontObject("GameFontHighlight")
		row.edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		row.edit:SetScript("OnEscapePressed", function(self)
			self:SetText(row.group and row.group.name or "")
			self:ClearFocus()
		end)
		row.edit:SetScript("OnEditFocusLost", function(self)
			local text, group = (self:GetText() or ""):match("^%s*(.-)%s*$"), row.group
			if group and text ~= "" and text ~= group.name then
				group.name = text
				ns.NameKeyGroupBinding(group)
			end
			self:SetText(group and group.name or "")
		end)
		kit.Tooltip(row.edit, L["The group's name: click to change it."])
		row.frames = Link(kit, row, "", nil, function(self) PickFrames(self, row.group, P.Layout) end)
		row.frames:SetPoint("LEFT", row.edit, "RIGHT", 10, 0)
		row.frames.searchSkip = true
		row.frames:HookScript("OnEnter", function(self)
			local names = row.group and MemberNames(row.group) or {}
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(L["Pick the frames this group's key shows and hides."], 1, 1, 1, 1, true)
			if #names > 0 then GameTooltip:AddLine(table.concat(names, ", "), 1, 0.82, 0, true) end
			GameTooltip:Show()
		end)
		row.frames:HookScript("OnLeave", function() GameTooltip:Hide() end)
		row.delete = ns.SkinClose(CreateFrame("Button", nil, row, "UIPanelCloseButton"))
		row.delete:SetSize(20, 20)
		row.delete:SetPoint("LEFT", row.frames, "RIGHT", 2, 0)
		kit.Tooltip(row.delete, L["Deletes this group and its keys."])
		row.delete:SetScript("OnClick", function()
			kit.StopListening()
			ns.DeleteKeyGroup(i)
			P.Layout()
		end)
		-- ("hidden" or "shown" while its key has them: Options.lua's RefreshKeybinds.)
		row.state = P.Text(row, "GameFontHighlightSmall", "", "LEFT")
		row.state:ClearAllPoints()
		row.state:SetPoint("LEFT", row.delete, "RIGHT", 2, 0)
		row.stateEntry = { label = row.state, text = "" }
		ns.frameKeyLabels[#ns.frameKeyLabels + 1] = row.stateEntry
		KeySlots(kit, row, "")
		groups[i] = row
		return row
	end
	function list.fit()
		local all, moved = ns.KeyGroups(), false
		for i, group in ipairs(all) do
			local row = groups[i] or MakeGroup(i)
			local action = "CLICK " .. ns.FRAME_KEY_BUTTON .. ":g" .. tostring(group.id)
			if row.first.action ~= action or row.group ~= group then moved = true end
			row.group = group
			row.first.action, row.second.action = action, action
			row.stateEntry.key = "g" .. tostring(group.id)
			if not row.edit:HasFocus() then
				row.edit:SetText(group.name or "")
				row.edit:SetCursorPosition(0)
			end
			local n = #MemberNames(group)
			row.frames:SetWords(n > 0 and L["%d frames"]:format(n) or L["Pick frames"])
			row:Show()
		end
		for i = #all + 1, #groups do
			local row = groups[i]
			row:Hide()
			row.group, row.stateEntry.key = nil, nil
			row.first.action, row.second.action = "", ""
		end
		if moved then kit.RefreshKeybinds() end
		return math.max(1, #all * ROW_H)
	end
	card:Part(list)
	local foot = Row(P, card)
	foot.line, foot.hair = foot.hair, nil -- (its own to show: the kit counts the empty list of groups as a line above)
	foot.add = Link(kit, foot, "+ " .. L["Key for frames you pick"], L["One key that hides and shows the frames you pick."], function()
		kit.StopListening()
		-- (Named Key group 1, 2...: the lowest number no group's name has.)
		local taken, number = {}, 1
		for _, group in ipairs(ns.KeyGroups()) do taken[group.name or ""] = true end
		while taken[L["Key group %d"]:format(number)] do number = number + 1 end
		ns.AddKeyGroup(L["Key group %d"]:format(number))
		P.Layout()
		local row = groups[#ns.KeyGroups()]
		if row then
			row.edit:SetFocus()
			row.edit:HighlightText()
		end
	end)
	foot.add:SetPoint("LEFT", 12, 0)
	foot.back = Link(kit, foot, L["Back to their Show in rows"],
		L["Frames you've shown or hidden with their keys below go back to what their Show in row says."], function()
			ns.ShowAllFrameKeys()
			P.Layout()
		end)
	foot.back:SetPoint("RIGHT", -14, 0)
	function foot.fit()
		foot.back:SetShown(next(DB().frameForce or {}) ~= nil)
		foot.line:SetShown(#ns.KeyGroups() > 0)
		return ROW_H
	end

	local function Read()
		kit.RefreshKeybinds()
		if ns.Flag(body:IsVisible()) then P.Layout() end
	end
	ns.RefreshKeybindsPage = Read -- (a frame's key pressed: its "hidden", Frames.lua)
	local events = CreateFrame("Frame", nil, view)
	events:RegisterEvent("UPDATE_BINDINGS")
	events:SetScript("OnEvent", Read)
	view:HookScript("OnShow", Read)
	view:HookScript("OnHide", kit.StopListening)
	P.keyRows, P.keyGroups, P.keyFoot = rows, groups, foot
	P.Done("Keybinds")
	kit.RefreshKeybinds()
	return P
end

-- The tab: its three views, one at a time --------------------------------------------------------
-- host: the tab's frame, the card's width; page: the Cinematic page's content; canvas: its scroll page; open(): the
-- Settings tab picked; general: the frame the General settings are recorded on (the profile parts' Cinematic/General).
local GENERAL = { minimapButton = true, minimapHelper = true, addonCompartment = true, slashComplete = true, shareData = true,
	menuBacking = true }
function ns.MakeSettingsTab(host, page, canvas, open, general)
	local base = ns.lowHealthKit
	local tab = { views = {} }
	local shown
	local function Fit()
		if shown then host:SetHeight(shown:GetHeight()) end
		base.FitContentHeight(page)
	end
	local function Show(name)
		shown = tab.views[name]
		for _, view in pairs(tab.views) do view:SetShown(view == shown) end
		if canvas.PlaceBack then canvas.PlaceBack() end -- (the window shut, a view fires no OnShow to it: Options.lua)
		Fit()
		if ns.NotePage then ns.NotePage() end -- (UI/PageBack.lua)
	end
	tab.Show = Show
	local function Go(name)
		Show(name)
		if canvas.scroll then canvas.scroll:SetVerticalScroll(0) end
		if ns.PadRescan then ns.PadRescan() end -- (the gamepad cursor's list: another view's buttons, Skin.lua)
	end
	-- (over: the view its "<" goes back to, { name, title }: Settings itself with none.)
	local function View(name, title, over)
		local view = CreateFrame("Frame", nil, host)
		view:SetPoint("TOPLEFT")
		view:SetSize(WIDTH, 1)
		view:Hide()
		view.canvas, view.searchAlways = canvas, true
		view.P, view.ShowLeftOut = false, false -- (its page, once made; the parts left out's line, with some)
		view.openSection = function() Show(name) end
		local top = 0
		if title then
			top = 32
			local back = Link(base, view, "< " .. (over and over[2] or L["Settings"]), nil,
				function() Go(over and over[1] or "home") end, "GameFontNormal")
			back:SetPoint("TOPLEFT", 2, 0)
			back.searchSkip = true
			local head = view:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
			head:SetPoint("LEFT", back, "RIGHT", 14, 0)
			head:SetText(title)
			head.searchSkip = true
			view.back, view.head = back, head
		end
		local body = CreateFrame("Frame", nil, view)
		body:SetPoint("TOPLEFT", 0, -top)
		body:SetSize(WIDTH, 1)
		body.recordAs = page
		view.body = body
		-- (The view as tall as down to its last card, then the page.)
		view.kit = setmetatable({
			FitContentHeight = function()
				if not view.P then return end -- (being made: Made calls it at the end)
				local deep = 1
				for _, card in ipairs(view.P.cards) do
					if card.frame:IsShown() then
						local _, _, _, _, y = card.frame:GetPoint(1)
						deep = math.max(deep, card.frame:GetHeight() - (y or 0))
					elseif card.more and card.more:IsShown() then
						local _, _, _, _, y = card.more:GetPoint(1)
						deep = math.max(deep, card.more:GetHeight() - (y or 0))
					end
				end
				body:SetHeight(deep)
				view:SetHeight(top + deep)
				if view == shown then Fit() end
			end,
			-- (The General settings under the page they were on: the profile parts, Reset page.)
			RecordKey = function(parent, key)
				if GENERAL[key] then return base.RecordKey(general, key) end
				return base.RecordKey(parent, key)
			end }, { __index = base })
		-- What's made next counts as the settings of a page of this name (Quality of Life's, from when each was a page:
		-- the profile parts look them up by it), not Settings'. "..." > Reset page on this view resets just those.
		local recs = {}
		function view.Rec(page_, section)
			local rec = recs[page_]
			if not rec then
				rec = CreateFrame("Frame")
				rec:Hide()
				rec.pageName = page_
				if view.lastRec then view.lastRec.alsoResets = rec else view.rec = rec end
				view.lastRec, recs[page_] = rec, rec
			end
			body.recordAs = rec
			if section then base.SetSection(rec, section) end
			return rec
		end
		tab.views[name] = view
		return view
	end
	local function Made(view, P)
		view.P = P
		view.kit.FitContentHeight()
		-- (Made by a click, long after the page's own OnShow refreshed it: its switches stayed plain white, 2026-12-28.
		-- Made ahead, out of sight: refreshed as it shows.)
		if view ~= tab.views.home then base.Refresh() end
	end
	page.alsoResets = general -- (Reset page covers them too)
	local home = View("home")
	Made(home, MakeHome(home, page, home.kit, Go))
	local profile, keys = View("profile", L["Profile"]), View("keys", L["Keybinds"])
	-- (Made as each first shows, or ahead at a quiet moment, as the pages are.)
	ns.MakeProfilesBody = ns.LazyPageBody(profile, "Profiles", function() Made(profile, MakeProfiles(profile, page, profile.kit)) end)
	ns.MakeKeybindsBody = ns.LazyPageBody(keys, "Keybinds", function() Made(keys, MakeKeybinds(keys, page, keys.kit)) end)
	-- Quality of Life (UI/QolPage.lua), and the Keyboard Map and the wheels, each a view under it.
	local make = {}
	local function MakeQol()
		if make.qol or not ns.MakeQolView then return end
		local under = { "qol", L["Quality of Life"] }
		local function Lazy(name, title, over, Build)
			local view = View(name, title, over)
			make[name] = ns.LazyPageBody(view, title, function() Made(view, Build(view, page, view.kit, Go)) end)
		end
		Lazy("qol", L["Quality of Life"], nil, ns.MakeQolView)
		if ns.MakeKeyboardMapView then Lazy("map", L["Keyboard Map"], under, ns.MakeKeyboardMapView) end
		if ns.MakeWheelsView then Lazy("wheels", L["Wheels"], under, ns.MakeWheelsView) end
	end
	if ns.ModuleLoaded("qol") then MakeQol() end
	-- Quality of Life switched, no reload (ns.PartSwitched, UI/QolPage.lua): its views made the first time it's on; off,
	-- none shown, nor found by a search.
	function tab.QolSwitched(on)
		if on then MakeQol() end
		for name in pairs(make) do tab.views[name].searchAlways = on end
		if not on and make.qol and (shown == tab.views.qol or shown == tab.views.map or shown == tab.views.wheels) then Show("home") end
		local keyRow = keys.P and keys.P.keyRows.CINEMATIC_KEYMAP
		if keyRow then keyRow.searchAlways = on end
	end
	-- (One of its old pages asked for, ns.OpenOptions: its view, its row open. Left out: Settings, where its switch is.)
	function canvas.showQol(name)
		open()
		local place = ns.QOL_PAGES[name]
		local view = place and tab.views[place.view]
		if not (view and ns.ModuleLoaded("qol") and make[place.view]("a link")) then return Go("home") end
		Go(place.view)
		if view.OpenRow then view.OpenRow(place.row) end
	end
	-- (What "..." > Reset page resets here: a view's own settings, else the page's.)
	function tab.Resets()
		return shown and shown.rec and ns.Flag(host:IsVisible()) and shown.rec or nil
	end
	Show("home")
	function canvas.showProfiles()
		open()
		Go("profile")
	end
	function canvas.showKeybinds()
		open()
		Go("keys")
	end
	if home.ShowLeftOut then
		function canvas.showUnloaded()
			open()
			Go("home")
			home.ShowLeftOut()
		end
	end
	ns.settingsTab = tab -- (the tests')
	return tab
end
