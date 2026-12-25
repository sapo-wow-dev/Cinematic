-- /cine debug cooldownpage: Interface > Cooldown Manager, the one page (Style/CooldownPage.lua) in the game.
-- Offline (Tools/offline/cooldownpage.lua) every control of a stand-in's bars changes a setting and Undo puts it back;
-- here what only the game shows: real letters, your own bars and their art, the game's window, its cost.
--   1 views      every view: fits, names and controls apart (PASS/FAIL), shots
--   2 match      the drawn bars against your real ones: which icons, their pictures (PASS/FAIL)
--   3 controls   every control used, then Undone (PASS/FAIL)
--   4 live       Icons Round, a spell's When it shows: the real ones follow; Undo, back (PASS/FAIL)
--   5 names      the old tabs' names and each bar's Show in row open where they are now (PASS/FAIL)
--   6 opencdm    Open CDM: the game's window beside ours, and away again (PASS/FAIL), shot
--   7 cost       ms each view's draw, a tick and one change take
--   8 allbars    the first view's Show in: every bar by one change and one rule, one with its own left alone; Undo (PASS/FAIL), shots
-- Hands off all along. Your settings are kept first and put back at the end. Into CinematicDB.cooldownPageTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local TABLES = { "cooldownReadyOnly", "cooldownReadyEarly", "cooldownEarlyOn", "cooldownRechargeOnly", "cooldownNeedsPower",
	"cooldownReadyAnyTime", "cooldownGroupDefaults", "cooldownProcOnly", "cooldownMissingOnly", "cooldownAlwaysShow", "cooldownNeverShow",
	"cooldownBuffMode", "cooldownBuffGroups", "cooldownFlashReady", "cooldownPlaceGroups", "cooldownSpellCells", "cooldownBuffCells",
	"cooldownGroupCells", "cooldownRowSettings", "cineShow", "calmShow", "quietShow", "camShow", "rowFollow", "frameRules", "rowHiddenAlpha" }
local KEYS = { "handleFrames", "showInCooldowns", "handleCooldowns", "styleGeneral", "cdmStyle", "cooldownSmartDefaults", "cooldownKeybinds",
	"cooldownFollowNumbers", "cooldownShowNumbers", "cooldownSpellNotBuff", "cooldownWhileRecharging", "cooldownAfterCombat",
	"cooldownUtilityWhileRecharging", "cooldownUtilityAfterCombat", "cooldownStacks", "cooldownGroupNextId" }
for key, value in pairs(ns.DEFAULTS) do
	if type(key) == "string" and type(value) ~= "table" and (key:find("^cdm") and key ~= "cdmStyle" or key:find("^cooldownFlash")) then KEYS[#KEYS + 1] = key end
end
for _, tab in ipairs({ "essential", "utility", "buffs", "bars" }) do KEYS[#KEYS + 1] = ns.CDM_TABS and ns.CDM_TABS[tab] end
for i = 1, 3 do KEYS[#KEYS + 1] = ("tabOn:%s:%d"):format(ns.CDM_STYLE_TABS or "", i) end

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, each in pairs(value) do copy[key] = Copy(each) end
	return copy
end
local function Words(value)
	if type(value) ~= "table" then return tostring(value) end
	local keys, words = {}, {}
	for key in pairs(value) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do words[#words + 1] = tostring(key) .. "=" .. Words(value[key]) end
	return "{" .. table.concat(words, ",") .. "}"
end
local function Snap()
	local made = {}
	for _, list in ipairs({ TABLES, KEYS }) do for _, key in ipairs(list) do if key ~= "cooldownGroupNextId" then made[key] = Words(ns.db[key]) end end end
	return made
end
local function Diff(a, b)
	local words = {}
	for key in pairs(a) do if a[key] ~= b[key] then words[#words + 1] = (key .. ": " .. a[key] .. " > " .. b[key]):sub(1, 160) end end
	return words
end
-- The page up on your own settings, a scene added when you have none (each table a copy: the undo keeps yours).
local function Open(r)
	local P = ns.cooldownPage
	if not P then r:Skip("no page: Style left out") return nil end
	if InCombatLockdown() then r:Skip("in a fight: the settings stay shut") return nil end
	if not TABLES.all then
		TABLES.all = true
		local has = {}
		for _, key in ipairs(TABLES) do has[key] = true end
		for _, key in ipairs(P.showLists) do if not has[key] then has[key] = true TABLES[#TABLES + 1] = key end end
	end
	for _, key in ipairs(TABLES) do r:Set(key, Copy(ns.db[key])) end
	for _, key in ipairs({ "handleFrames", "showInCooldowns", "handleCooldowns", "styleGeneral", ns.CDM_TABS.essential, ns.CDM_TABS.utility,
		ns.CDM_TABS.buffs, ns.CDM_TABS.bars }) do r:Set(key, true) end
	-- (q1702, 2026-12-25: off on Forever, its off card over the page: every check passed, no shot showed it.)
	if GetCVar("cooldownViewerEnabled") == "0" then
		r:Keep("viewer", "0")
		SetCVar("cooldownViewerEnabled", "1")
		r:Log("the game's Cooldown Manager was off: on for the run")
		r:Sleep(1)
	end
	if ns.BumpSettings then ns.BumpSettings() end
	ns.OpenOptions(P.PAGE)
	-- (Seen, not only shown: an off card fades the page under it.)
	local up = r:WaitStable(function() return P.under and P.under:IsVisible() and (Steps.Num(P.under:GetEffectiveAlpha()) or 0) > 0.9 end, 0.3, 6, 0.1)
	if not r:Verdict(up, ("the page is up (alpha %s, the game's Cooldown Manager %s)"):format(
		P.under and Steps.Show(P.under:GetEffectiveAlpha()) or "none", tostring(GetCVar("cooldownViewerEnabled")))) then return nil end
	if #ns.CooldownPlaceGroups() == 0 then
		local group = ns.AddCooldownGroup()
		group.name, group.places = "Test: dungeons", { dungeon = true }
	end
	P.List()
	P.Home()
	return P
end
local function Views(P)
	local list = { { "home" }, { "icons" }, { "drain" }, { "gradient" }, { "amount" }, { "both" }, { "flash" },
		{ "scene", ns.CooldownPlaceGroups()[1].id } }
	if #P.bars.other > 0 then list[#list + 1] = { "other" } end
	for _, tab in ipairs({ "essential", "utility", "buffs", "bars" }) do
		list[#list + 1] = { "sel", tab }
		local first = P.bars[tab][1]
		if first then list[#list + 1] = { "sel", first.uid } end
	end
	list[#list + 1] = { "showin", "essential" }
	list[#list + 1] = { "showin", "all" }
	return list
end
local function Show(P, view)
	P.Home()
	if view[2] == "all" then P.pages.home.showin:Click()
	elseif view[1] == "sel" or view[1] == "showin" then
		P.Pick(view[2])
		if view[1] == "showin" then P.Go("showin", view[2]) end
	elseif view[1] ~= "home" then P.Go(view[1], view[2]) end
	return P.pages[view[1]]
end
local function NameOf(view) return view[1] .. (view[2] and " " .. tostring(view[2]) or "") end
local function Rows(frame, list)
	list = list or {}
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsShown() then
			if type(child.name) == "table" and child.name.GetStringWidth and (Steps.Num(child:GetWidth()) or 0) > 100 then list[#list + 1] = child end
			Rows(child, list)
		end
	end
	return list
end
-- What there is to press on a view now: { name, press } each (a pick already made left out).
local function Controls(P, view)
	local found, page = {}, P.pages[view[1]]
	local function Add(name, button) if button and button:IsShown() then found[#found + 1] = { name, function() button:Click() end } end end
	if view[1] == "scene" then
		Add("later", #ns.CooldownPlaceGroups() > 1 and page.order.later)
		if page.place:IsShown() then Add("place", page.place.chips[1]) end
		return found
	end
	for _, b in ipairs(view[1] == "sel" and page.when.choices or {}) do if not b.mine:IsShown() then Add("mode " .. tostring(b.mode), b) end end
	if page.head and page.head.switch then Add("its switch", page.head.switch) end
	for _, row in ipairs(page.box and page.box.rows or Rows(page)) do
		local name, control = tostring(row.name:GetText()), row.control or row.switch
		-- (Not a line to another view, nor a dropdown: those change nothing by a click.)
		if row:IsShown() and not (row.row and row.row.t == "nav") and not (control and rawget(control, "SetWords")) then
			if row.own then Add(name .. " dot", row.own) end
			for _, b in ipairs(control and (control.buttons or control.dots) or {}) do if not b.on and b.value ~= nil then Add(name .. " = " .. tostring(b.value), b) end end
			for _, chip in ipairs(row.chips or {}) do Add(name .. " " .. tostring(chip.words:GetText()), chip) end
			if control and control.slider then
				found[#found + 1] = { name, function()
					local s = control.slider
					local low, high = s:GetMinMaxValues()
					s:SetValue(low + (high - low) * (math.abs(s:GetValue() - (low + high) / 2) < 0.1 and 0.75 or 0.5))
					s:GetScript("OnMouseUp")(s, "LeftButton")
				end }
			elseif control and control.SetValue and not (control.buttons or control.dots) then
				Add(name, control)
			end
		end
	end
	return found
end

ns.TestKit.Define({
	name = "cooldownpage",
	key = "cooldownPageTest",
	title = "Cooldown Manager: the new page",
	about = "every view and control of the page, the drawn bars against your real ones, its cost",
	needs = "Out of a fight",
	gamepad = false,
	settings = (function()
		local all = {}
		for _, list in ipairs({ TABLES, KEYS }) do for _, key in ipairs(list) do all[#all + 1] = key end end
		return all
	end)(),
	files = { "Style/CooldownPage.lua", "UI/CooldownGrid.lua", "Style/RowKit.lua", "UI/GridRows.lua" },
	putBack = function(extra)
		if extra and extra.viewer then SetCVar("cooldownViewerEnabled", extra.viewer) end
		if ns.readyPace then ns.readyPace.due = true end
		for _, name in ipairs({ "BumpSettings", "CooldownRuleFactsStale", "ApplyCooldownNumbers", "ApplyCooldownKeybinds", "ApplyCooldownRing",
			"ApplyCooldownBoth", "ApplyCooldownTicks", "ApplyCooldownStacks", "RefreshActionBarStyle" }) do
			if ns[name] then pcall(ns[name]) end
		end
		return "your Cooldown Manager settings back" .. (extra and extra.viewer and ", the game's Cooldown Manager off again" or "")
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local views, bad = Views(P), 0
			local function Bad(words) bad = bad + 1 r:Fail(words) end
			for _, view in ipairs(views) do
				local page = Show(P, view)
				r:Sleep(0.1)
				local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
				if view[1] ~= "other" and (not range or range >= 1) then Bad(("%s: scrolls by %s"):format(NameOf(view), tostring(range))) end
				for _, row in ipairs(Rows(page)) do
					local at = row.control or row.switch or row.box or row.chips and row.chips[1]
					if at and at.IsShown and at:IsShown() and row.name:IsShown() then
						local left, from = Steps.Num(at:GetLeft()), Steps.Num(row.name:GetLeft())
						local gap = left and from and left - from - math.min(row.name:GetStringWidth(), Steps.Num(row.name:GetWidth()) or 1e9)
						if not gap or gap < 2 then Bad(("%s > %s: name and control %s apart"):format(NameOf(view), tostring(row.name:GetText()), tostring(gap))) end
					end
				end
				r:Shot(NameOf(view), { behind = _G.SettingsPanel })
			end
			local id = ns.CooldownPlaceGroups()[1].id
			P.Home()
			P.PickScene(id)
			r:Shot("home, a scene picked", { behind = _G.SettingsPanel })
			P.PickScene(0)
			r:Verdict(bad == 0, ("%d views, %d wrong"):format(#views, bad))
		end },
		{ key = "match", title = "the drawn bars against your real ones", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local spells, counts, drawn, blank = ns.CooldownManagerSpells(), {}, 0, 0
			for _, spell in ipairs(spells) do counts[spell.group] = (counts[spell.group] or 0) + 1 end
			for _, tab in ipairs({ "essential", "utility", "buffs", "bars" }) do
				r:Verdict(#P.bars[tab] == (counts[tab] or 0), ("%s: %d drawn, %d in your Cooldown Manager"):format(tab, #P.bars[tab], counts[tab] or 0))
			end
			for _, frame in ipairs({ P.stage:GetChildren() }) do
				for _, b in ipairs(type(frame.icons) == "table" and frame.icons or {}) do
					if b:IsShown() then
						drawn = drawn + 1
						if not b.face.Icon:GetTexture() then blank = blank + 1 r:Fail("no picture: " .. tostring(b.item.uid)) end
						local right, edge = Steps.Num(b:GetRight()), Steps.Num(P.stage:GetRight())
						if not (right and edge and right < edge) then r:Fail("past the stage's edge: " .. b.item.uid) end
					end
				end
			end
			r:Verdict(blank == 0, ("%d icons and bars drawn, %d without a picture"):format(drawn, blank))
			if drawn == 0 then r:Verdict(P.none:IsShown(), "no bars: it says so") end
		end },
		{ key = "controls", title = "every control used, then Undo", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local used, bad = 0, 0
			for _, view in ipairs(Views(P)) do
				Show(P, view)
				local count = #Controls(P, view)
				for i = 1, count do
					Show(P, view)
					local each = Controls(P, view)[i]
					if each then
						used = used + 1
						local before = Snap()
						local ok, err = pcall(each[2])
						local words = not ok and tostring(err) or #Diff(before, Snap()) == 0 and "changes nothing" or nil
						if not words then
							P.undo:Click()
							local left = Diff(before, Snap())
							words = #left > 0 and "Undo leaves " .. table.concat(left, " | ") or nil
						end
						if words then bad = bad + 1 r:Fail(NameOf(view) .. " > " .. each[1] .. ": " .. words) end
						r:Sleep(0.02)
					end
				end
			end
			r:Verdict(used > 20 and bad == 0, ("%d controls used, %d wrong"):format(used, bad))
		end },
		{ key = "live", title = "your real icons follow", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local function Round() return ns.CooldownRoundArt() ~= nil end
			P.Write("test", { { "cdmIconShape", "square" } })
			r:Sleep(0.3)
			local square = Round()
			P.Write("test", { { "cdmIconShape", "round" } })
			r:Sleep(0.6)
			local icon
			if ns.EachCooldownIcon then ns.EachCooldownIcon(function(each) if not icon and each.Icon then icon = each end end, true) end
			local left = icon and type(icon.Icon) == "table" and icon.Icon.GetTexCoord and Steps.Num((icon.Icon:GetTexCoord()))
			r:Verdict(not square and Round(), "Icons Square, then Round: the shape in use follows")
			if left then r:Verdict(left > 0.05, ("a real icon is cut round (its crop starts at %.2f)"):format(left)) else r:Log("no real icon up to read") end
			P.undo:Click()
			P.undo:Click()
			r:Sleep(0.3)
			local item = P.bars.essential[1] or P.bars.utility[1]
			if not item then return r:Skip("no spell in your Essentials or Utility") end
			local was = ns.CooldownOtherwise("spell", item.id, item.tab)
			P.Pick(item.uid)
			for _, b in ipairs(P.pages.sel.when.choices) do if b:IsShown() and b.mode == (was == "never" and "always" or "never") then b:Click() break end end
			local now = ns.CooldownSpellMode(item.id, item.tab, false)
			r:Verdict(now ~= was, ("%s: %s, then %s"):format(tostring(C_Spell.GetSpellName(item.id)), tostring(was), tostring(now)))
			P.undo:Click()
			r:Verdict(ns.CooldownOtherwise("spell", item.id, item.tab) == was, "Undo: as it was")
		end },
		{ key = "names", title = "the old tabs' names lead here", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			for _, each in ipairs({ { "Cooldown Manager Style", "icons" }, { "Cooldown Settings", "home" }, { "HUD:cdm", "home" } }) do
				ns.OpenOptions("Vitals Vision")
				r:Sleep(0.4)
				local away = not P.under:IsVisible()
				ns.OpenOptions(each[1])
				r:Sleep(0.5)
				r:Verdict(away and P.under:IsVisible() and P.View().t == each[2], ("%s: this page, at %s"):format(each[1], P.View().t))
			end
			for _, each in ipairs({ { "row:cooldownsbuffs", "showin" }, { "cooldownFlashTime", "flash" }, { "cdmRingScale", "drain" } }) do
				ns.OpenOptions("Vitals Vision")
				r:Sleep(0.4)
				local found = ns.OpenSettingByKey(each[1])
				r:Sleep(0.9)
				r:Verdict(found and P.under:IsVisible() and P.View().t == each[2], ("/cine find %s: at %s"):format(each[1], P.View().t))
				if each[2] == "showin" then r:Shot("/cine find row:cooldownsbuffs", { behind = _G.SettingsPanel }) end
			end
		end },
		{ key = "opencdm", title = "Open CDM", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			r:Sleep(0.2)
			if not P.opener:IsShown() then return r:Fail("Open CDM isn't up") end
			local over = r:Overlaps(P.opener, _G.SettingsPanel)
			r:Verdict(#over == 0, "Open CDM: nothing over it" .. (#over > 0 and ": " .. table.concat(over, ", ") or ""))
			P.opener:Click()
			r:Sleep(0.6)
			local frame, window = _G.CooldownViewerSettings, ns.OptionsWindowOf(P.canvas)
			local gap = frame and frame:IsShown() and window and Steps.Gap(frame:GetLeft() * frame:GetEffectiveScale(), window:GetRight() * window:GetEffectiveScale())
			r:Verdict(gap and math.abs(gap) < 20, ("the game's window beside ours: %s px off"):format(Steps.Show(gap)))
			r:Shot("Open CDM", { behind = { _G.SettingsPanel, frame } })
			P.opener:Click()
			r:Sleep(0.3)
			r:Verdict(frame and not frame:IsShown(), "clicked again: closed")
		end },
		{ key = "cost", title = "what the page costs", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local function Time(fn)
				local at = debugprofilestop()
				fn()
				return debugprofilestop() - at
			end
			for _, view in ipairs(Views(P)) do
				Show(P, view)
				r:Sleep(0.05)
				local ms = Time(P.Draw)
				r:Verdict(ms < 25, ("%s drawn again: %.2f ms"):format(NameOf(view), ms))
			end
			P.Home()
			local tick = P.stage:GetScript("OnUpdate")
			local ms = Time(function() for _ = 1, 50 do tick(P.stage, 0.11) end end) / 50
			r:Verdict(ms < 1.5, ("a tick, ten a second: %.3f ms"):format(ms))
			ms = Time(function() P.Write("test", { { "cooldownFlashTime", 4.5 } }) end)
			P.undo:Click()
			r:Verdict(ms < 60, ("one setting changed: %.1f ms"):format(ms))
		end },
		{ key = "allbars", title = "Show in, for all the bars at once", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local KEYS4 = { "cooldowns", "cooldownsutility", "cooldownsbuffs", "cooldownsbars" }
			-- (From nothing of their own, then the buffs with a rule of theirs.)
			for _, name in ipairs(P.showLists) do for _, key in ipairs(KEYS4) do if type(ns.db[name]) == "table" then ns.db[name][key] = nil end end end
			ns.BumpSettings()
			P.Home()
			local line = P.pages.home.showin
			r:Verdict(line:IsVisible(), "Show in is on the first view")
			r:Shot("first view", { behind = _G.SettingsPanel })
			line:Click()
			local page = P.pages.showin
			r:Verdict(P.View().t == "showin" and P.View().id == "all" and not page.owns:IsShown(), "it opens for all the bars, none with its own")
			local was = Snap()
			local place = page.place.chips[2]
			local words, on = place.words:GetText(), ns.IsCineShowOn("cooldowns")
			if on then page.always.switch:Click() was = Snap() end
			place:Click()
			local with, own = P.Together()
			r:Verdict(#with == 4 and #own == 0, ("%s clicked: %d of 4 bars go along"):format(tostring(words), #with))
			r:Shot("all bars, a place picked", { behind = _G.SettingsPanel })
			P.undo:Click()
			local left = Diff(was, Snap())
			r:Verdict(#left == 0, "Undo: as it was" .. (left[1] and ": " .. left[1] or ""))
			ns.db.frameRules.cooldownsbuffs = "mounted"
			P.Draw()
			r:Verdict(page.owns:IsShown() and page.owns.chips[1]:IsVisible(), "the buffs with a rule of their own: named under Own")
			r:Shot("all bars, the buffs with their own", { behind = _G.SettingsPanel })
			-- The rule, by the real editor.
			page.rule:Click()
			r:Sleep(0.3)
			local editor = _G.CinematicRuleEditor
			r:Verdict(editor and editor:IsVisible(), "Rule opens the editor")
			if editor and editor:IsVisible() then
				r:Verdict(not editor.followButton:IsShown(), "the editor offers no row to follow")
				editor.SetRuleText("combat and raid")
				r:Sleep(0.3)
				r:Shot("the rule for all bars", { behind = { _G.SettingsPanel, editor } })
				editor.done:Click()
				r:Sleep(0.3)
			end
			local rules = ns.db.frameRules
			r:Verdict(rules.cooldowns == "combat and raid" and rules.cooldownsutility == rules.cooldowns and rules.cooldownsbars == rules.cooldowns
				and rules.cooldownsbuffs == "mounted", ("one rule: %s / %s / %s, the buffs keep %s"):format(tostring(rules.cooldowns),
				tostring(rules.cooldownsutility), tostring(rules.cooldownsbars), tostring(rules.cooldownsbuffs)))
			if page.owns:IsShown() then page.owns.chips[1]:Click() end
			r:Verdict(ns.db.frameRules.cooldownsbuffs == "combat and raid", "Own > Buffs clicked: the same rule")
			P.Home()
			r:Shot("first view, a rule for all", { behind = _G.SettingsPanel })
			for i = 1, 3 do
				local at = debugprofilestop()
				P.Draw()
				local ms = debugprofilestop() - at
				if i == 3 then r:Verdict(ms < 25, ("the first view drawn again: %.2f ms"):format(ms)) end
			end
		end },
	},
})
