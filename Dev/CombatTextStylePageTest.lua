-- /cine debug combattextstylepage: Interface > Combat Text's two one-page tabs (Style/CombatTextMenu.lua,
-- Style/SelfTextMenu.lua) in the game. Offline (Tools/offline/combattextpage.lua) every control changes a setting and
-- Undo puts it back; here what only the game shows: real letters, the models, the numbers over real plates' copies.
--   1 views      every view of both opened: fits, names and controls apart (PASS/FAIL), shots of the main ones
--   2 stage      the fight: numbers on the stage in ours, their look, the game's with the page off (PASS/FAIL), shots
--   3 models     your figure and the mob's loaded (PASS/FAIL); other mobs side by side, one shot, to pick from
--   4 pointed    a choice pointed at shows on the stage and saves nothing; a number clicked opens its text (PASS/FAIL)
--   5 you        Text on You: each quick look, each place, crits staying (PASS/FAIL, a shot each); Play on screen
--   6 controls   one control of each kind used on every view, then Undone (PASS/FAIL)
--   8 card       no tabs: Text on You's box under Combat Text's, there and back, both switches each way, the skull (PASS/FAIL, shots)
--   7 cost       ms each view's draw, one setting's change and a frame of each stage take
-- Hands off all along. Your settings are kept first and put back at the end. Into CinematicDB.combatTextStylePageTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local GONE = "<nil>"

local function Ours(key)
	return type(key) == "string" and (key:find("^ct_") or key:find("^combatText") or key:find("^selfText") or key:find("^tabOn:Combat Text Style")
		or key == "hideWorldText" or key == "styleGeneral") and not (key:find("Test") or key:find("V%d+$") or key:find("Seen"))
end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local made = {}
	for key, each in pairs(value) do made[key] = Copy(each) end
	return made
end
local function Snap()
	local made = {}
	for key, value in pairs(ns.db) do if Ours(key) then made[key] = Copy(value) end end
	return made
end
local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in pairs(a) do if not Same(value, b[key]) then return false end end
	for key in pairs(b) do if a[key] == nil then return false end end
	return true
end
local function Diff(a, b)
	local words = {}
	for key, value in pairs(a) do if not Same(value, b[key]) then words[#words + 1] = key .. ": " .. tostring(value) .. " > " .. tostring(b[key]) end end
	for key, value in pairs(b) do if a[key] == nil then words[#words + 1] = key .. ": nil > " .. tostring(value) end end
	return words
end
local function Redraw()
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshCombatTextStyle then ns.RefreshCombatTextStyle() end
	if ns.RefreshSelfTextStyle then ns.RefreshSelfTextStyle() end
end
-- Yours kept, once a run, before the first change; both pages on, from their defaults, four spells on the list.
local SPELLS = { ["Shadow Bolt"] = { school = 32, kind = "damage" }, ["Fireball"] = { school = 4, kind = "damage" },
	["Flash Heal"] = { school = 2, kind = "heal" }, ["Arcane Missiles"] = { school = 64, kind = "damage", ticks = true } }
local kept
local function KeepYours(r)
	if kept ~= r then
		kept = r
		local was = Snap()
		for _, key in ipairs({ "combatTextStyle", "selfTextStyle", "styleGeneral" }) do if was[key] == nil then was[key] = GONE end end
		r:Keep("was", was)
	end
	for key in pairs(Snap()) do ns.db[key] = Copy(ns.DEFAULTS[key]) end
	ns.db.combatTextStyle, ns.db.selfTextStyle, ns.db.styleGeneral = true, true, true
	ns.db.combatTextSpells = Copy(SPELLS)
	Redraw()
end
local function Pages()
	local list = { ns.combatTextPage }
	if ns.selfTextMenu then list[2] = ns.selfTextMenu end
	return list
end
local function Open(r, P)
	if not P then r:Skip("no page: Style left out") return nil end
	ns.OpenOptions(P.PAGE)
	local up = r:WaitStable(function() return P.under and P.under:IsVisible() and (Steps.Num(P.under:GetEffectiveAlpha()) or 0) > 0.9 end, 0.3, 6, 0.1)
	if not r:Verdict(up, P.PAGE .. " is up") then return nil end
	return P
end
local function Shown(P)
	for _, page in pairs(P.pages) do if page:IsShown() then return page end end
end
local function Go(P, view)
	P.stack = { { t = "home" } }
	if view[1] == "home" then P.Home() else P.Open(view[1], view[2]) end
	return Shown(P)
end
local function Views(P)
	local CT = ns.CombatTexts
	if P == ns.selfTextMenu then
		local list = { { "home" }, { "shown" }, { "text" }, { "place" }, { "motion" }, { "kinds" } }
		for _, group in ipairs(ns.SELF_TEXT_GROUPS) do list[#list + 1] = { "kind", group.id } end
		return list
	end
	local list = { { "home" }, { "shown" }, { "text", "all" }, { "place", "all" }, { "motion", "all" },
		{ "schools" }, { "spells" }, { "add" }, { "kids", "spellMiss" }, { "kids", "spellCrit" }, { "text", "swing" }, { "motion", "spell" },
		{ "node", CT.SpellId("Shadow Bolt") }, { "node", CT.SpellId("Arcane Missiles") } }
	for _, node in ipairs(CT.NODES) do if node.id ~= "all" and node.id ~= "damage" then list[#list + 1] = { "node", node.id } end end
	return list
end
local function Each(frame, want, into)
	into = into or {}
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsShown() then
			if want(child) then into[#into + 1] = child end
			Each(child, want, into)
		end
	end
	return into
end
local function RowsOf(page) return Each(page, function(f) return f.row and f.control and f.name end) end
local function LinesOf(page) return Each(page, function(f) return f.item and f.arrow and f.sum end) end
-- How many of our numbers are on the Combat Text stage, and how many are inside it.
local function Numbers(P)
	local all, inside = 0, 0
	for _, number in ipairs({ P.layer:GetChildren() }) do
		if number:IsShown() and number.text then
			all = all + 1
			local _, y = number.text:GetCenter()
			local scale = number.text:GetEffectiveScale() / P.stage:GetEffectiveScale()
			if y and y * scale < P.stage:GetTop() and y * scale > P.stage:GetBottom() then inside = inside + 1 end
		end
	end
	return all, inside
end
-- How far a number you can still read is past the stage's top, in the stage's pixels.
local function Over(P)
	local worst, which = 0, nil
	for _, number in ipairs({ P.layer:GetChildren() }) do
		if number:IsShown() and number.text and number:GetAlpha() > 0.6 then
			local _, y = number.text:GetCenter()
			local scale = number.text:GetEffectiveScale() / P.stage:GetEffectiveScale()
			-- (A letter's top: about a third of its size over its middle.)
			local past = Steps.Num(y) and y * scale + (Steps.Num(number.size) or 36) * 0.35 * scale - P.stage:GetTop()
			if past and past > worst then worst, which = past, number.id end
		end
	end
	return worst, which
end

ns.TestKit.Define({
	name = "combattextstylepage",
	key = "combatTextStylePageTest",
	title = "Combat Text and Text on You: the new pages",
	about = "every view of both, the fight on the stage, its figures, pointing and clicking, Undo, the pages' cost",
	needs = "Out of a fight",
	gamepad = false,
	files = { "Style/TextPageKit.lua", "Style/CombatTextMenu.lua", "Style/SelfTextMenu.lua", "Style/CombatTextStyle.lua",
		"Style/CombatTextTexts.lua", "Style/SelfTextStyle.lua", "Style/RowKit.lua" },
	putBack = function(extra)
		if not (extra and extra.was) then return "nothing changed" end
		for key in pairs(Snap()) do if extra.was[key] == nil then ns.db[key] = nil end end
		for key, value in pairs(extra.was) do
			if value == GONE then ns.db[key] = nil else ns.db[key] = value end
		end
		Redraw()
		return "your combat text settings back"
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			KeepYours(r)
			r:Verdict(ns.db.combatTextPagesV1 == true, "the update of the old tabs ran")
			r:Verdict(ns.db.combatTextDamageV1 == true and ns.db.ct_damage_Size == nil, "Your damage's own look went to Swings and Spells")
			local SHOT = { home = true, shown = true, place = true, schools = true, spells = true, add = true, kinds = true, kids = true }
			for _, P in ipairs(Pages()) do
				if not Open(r, P) then return end
				local count, bad, shots = 0, 0, {}
				local function Bad(words) bad = bad + 1 r:Fail(words) end
				for _, view in ipairs(Views(P)) do
					local name = view[1] .. (view[2] and " " .. view[2] or "")
					local ok, page = pcall(Go, P, view)
					r:Sleep(0.05)
					count = count + 1
					if not ok or not page or P.View().t ~= view[1] then
						Bad(P.PAGE .. " " .. name .. ": " .. tostring(page))
					else
						local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
						if not range or range >= 1 then Bad(("%s: scrolls by %s"):format(name, tostring(range))) end
						for _, frame in ipairs(RowsOf(page)) do
							local at, from = Steps.Num(frame.control:GetLeft()), Steps.Num(frame.name:GetLeft())
							local gap = at and from and at - from - frame.name:GetStringWidth()
							if not gap or gap < 4 then Bad(("%s > %s: name and control %s apart"):format(name, frame.row.l, tostring(gap))) end
						end
						for _, line in ipairs(LinesOf(page)) do
							local from, stop = Steps.Num(line.name:GetLeft()), Steps.Num(line.arrow:GetLeft())
							if (line.sum:GetText() or "") ~= "" then stop = Steps.Num(line.sum:GetLeft()) end
							local gap = from and stop and stop - from - line.name:GetStringWidth()
							if not gap or gap < 4 then Bad(("%s > %s: name and value %s apart"):format(name, line.item.name, tostring(gap))) end
							if line.sum:IsTruncated() then Bad(("%s > %s: \"%s\" is cut"):format(name, line.item.name, line.sum:GetText())) end
						end
						if not shots[view[1]] and (SHOT[view[1]] or view[1] == "text" or view[1] == "node" or view[1] == "kind" or view[1] == "motion") then
							shots[view[1]] = true
							r:Sleep(0.6)
							r:Shot(P.PAGE .. " " .. name, { behind = _G.SettingsPanel })
						end
					end
				end
				P.Home()
				local hits = P.mark and P.mark:IsVisible() and r:Overlaps(P.mark, _G.SettingsPanel) or { "no mark" }
				if #hits > 0 then Bad("Experimental covers " .. table.concat(hits, ", ")) end
				r:Verdict(bad == 0, ("%s: %d views, %d wrong"):format(P.PAGE, count, bad))
			end
		end },
		{ key = "stage", title = "the fight on the stage", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r, ns.combatTextPage)
			if not P then return end
			P.Home()
			local most, inside, over, which = 0, 0, 0, nil
			for _ = 1, 28 do
				r:Sleep(0.2)
				local all, within = Numbers(P)
				if all > most then most = all end
				if within > inside then inside = within end
				local past, id = Over(P)
				if past > over then over, which = past, id end
			end
			r:Verdict(most >= 3 and inside >= 3, ("numbers on the stage: %d at most, %d inside it"):format(most, inside))
			r:Verdict(over < 1, ("a number to read is never cut at the top: %.1f px past it (%s)"):format(over, tostring(which)))
			P.Write("test", { { "ct_all_Size", 1.4 }, { "ct_spellFire_R", 1 }, { "ct_spellFire_G", 0.4 }, { "ct_spellFire_B", 0.1 } })
			r:Sleep(0.5)
			r:Shot("the fight at 140%, Fire orange", { behind = _G.SettingsPanel })
			ns.Studio.Undo()
			ns.db.combatTextStyle = false
			Redraw()
			P.Draw()
			r:Sleep(0.3)
			local still = Numbers(P)
			r:Verdict(still > 0 and P.note:IsShown() and P.halt, ("the page off: one moment of the game's, %d numbers"):format(still))
			r:Sleep(0.5)
			r:Verdict(Numbers(P) == still, "...and it stays")
			r:Shot("the page off", { behind = _G.SettingsPanel })
			ns.db.combatTextStyle = true
			Redraw()
			P.Home()
		end },
		{ key = "models", title = "the figures", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r, ns.combatTextPage)
			if not P then return end
			P.Home()
			local function File(model) local ok, id = pcall(model.GetModelFileID, model) return ok and Steps.Num(id) or nil end
			r:WaitStable(function() return File(P.foe.figure) and File(P.friend.figure) end, 0.3, 5, 0.1)
			r:Verdict(File(P.friend.figure) ~= nil, "you, for a friend: model " .. tostring(File(P.friend.figure)))
			r:Verdict(File(P.foe.figure) ~= nil, "the mob: model " .. tostring(File(P.foe.figure)))
			r:Shot("the figures", { behind = _G.SettingsPanel })
			Go(P, { "text", "all" })
			r:Sleep(1.2)
			r:Shot("one view's hits, spaced out", { behind = _G.SettingsPanel })
		end },
		{ key = "pointed", title = "pointing and clicking", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r, ns.combatTextPage)
			if not P then return end
			Go(P, { "motion", "all" })
			local before = Snap()
			for _, frame in ipairs(RowsOf(Shown(P))) do
				if frame.row.t == "slide" then
					frame.control.slider:GetScript("OnValueChanged")(frame.control.slider, 2, true)
				end
			end
			r:Sleep(0.5)
			P.Peek(nil)
			r:Verdict(#Diff(before, Snap()) == 0, "pointed at and dragged: nothing saved " .. table.concat(Diff(before, Snap()), " | "):sub(1, 200))
			P.Home()
			P.Point("heal")
			r:Sleep(0.4)
			local heals = Numbers(P)
			r:Verdict(heals > 0, "Heals pointed at: it plays (" .. heals .. ")")
			r:Shot("Heals pointed at", { behind = _G.SettingsPanel })
			P.Point(nil)
			-- (A number under the mouse, and a click: its text.)
			local Under = ns.CombatTextUnder
			ns.CombatTextUnder = function() return { id = "swingCrit" } end
			P.stage:Click()
			ns.CombatTextUnder = Under
			r:Verdict(P.View().t == "node" and P.View().r == "swingCrit", "a number clicked: its text's page")
			P.stage:Click()
			r:Verdict(P.View().t == "home", "the stage clicked: back home")
		end },
		{ key = "you", title = "Text on You's stage", handsOff = true, run = function(r)
			local P = ns.selfTextMenu
			if not P then return r:Skip("WoW Forever alone has it") end
			KeepYours(r)
			if not Open(r, P) then return end
			P.Home()
			r:WaitStable(function() return pcall(P.you.GetModelFileID, P.you) and Steps.Num(P.you:GetModelFileID()) end, 0.3, 5, 0.1)
			r:Verdict(Steps.Num(P.you:GetModelFileID()) ~= nil, "you're on the stage")
			for _, look in ipairs(ns.SELF_TEXT_LOOKS) do
				Go(P, { "text" })
				for i, card in ipairs(Shown(P).cards) do if ns.SELF_TEXT_LOOKS[i] == look then card:Click() end end
				r:Sleep(1.6)
				r:Verdict(#P.board.live > 0, look.label .. ": texts on the stage")
				r:Shot("quick look " .. look.label, { behind = _G.SettingsPanel })
			end
			-- The first page: the kinds your game makes, no more.
			P.Home()
			local wrong = {}
			for _, line in ipairs(LinesOf(Shown(P))) do
				if line.item.to == "kind" and ns.SelfTextGameTick(line.item.r) == "off" then wrong[#wrong + 1] = line.item.name end
			end
			r:Verdict(#wrong == 0, "nothing off in the game on the first page " .. table.concat(wrong, ", "))
			-- The game's motion: no text on another, in real letters.
			P.Write("test", { { "selfTextMotion", "game" } })
			local worst, which = 0, "none"
			for _ = 1, 90 do
				r:Sleep(0.1)
				local live = P.board.live
				for i, a in ipairs(live) do
					for j = i + 1, #live do
						local b = live[j]
						if a:GetAlpha() > 0.5 and b:GetAlpha() > 0.5 then
							local ax, ay, bx, by = a.atX, a.atY, b.atX, b.atY
							local _, ha = a:GetFont()
							local _, hb = b:GetFont()
							local wide = (a:GetStringWidth() + b:GetStringWidth()) / 2 - math.abs((ax or 0) - (bx or 0))
							local over = (ha * (a.atScale or 1) + hb * (b.atScale or 1)) * 0.35 - math.abs((ay or 0) - (by or 0))
							if ax and bx and wide > 2 and over > worst then worst, which = over, a:GetText() .. " on " .. b:GetText() end
						end
					end
				end
			end
			r:Verdict(worst <= 3, ("the game's motion: each text can be read, %.1f px over at most (%s)"):format(worst, which))
			r:Shot("the game's motion", { behind = _G.SettingsPanel })
			for i, spot in ipairs(ns.SELF_TEXT_POSITIONS) do
				Go(P, { "place" })
				Shown(P).cards[i]:Click()
				r:Sleep(1.6)
				local x, y = P.mark1:GetCenter()
				r:Verdict(x and x > P.stage:GetLeft() and x < P.stage:GetRight() and y > P.stage:GetBottom() and y < P.stage:GetTop(), spot.label .. ": its mark on the stage")
				r:Shot("place " .. spot.label, { behind = _G.SettingsPanel })
			end
			P.real:Click()
			r:Sleep(1.2)
			r:Verdict((Steps.Num(_G.SettingsPanel:GetAlpha()) or 1) < 0.5, "Play on screen: the window fades")
			r:Shot("Play on screen", {})
			r:Sleep(3.4)
			r:Verdict((Steps.Num(_G.SettingsPanel:GetAlpha()) or 0) > 0.9, "...and is back")
			P.Home()
		end },
		{ key = "controls", title = "every control used, then Undo", handsOff = true, run = function(r)
			KeepYours(r)
			for _, P in ipairs(Pages()) do
				if not Open(r, P) then return end
				local used, bad = 0, 0
				local function Try(name, fn)
					used = used + 1
					local before = Snap()
					local ok, err = pcall(fn)
					if not ok then bad = bad + 1 return r:Fail(name .. ": " .. tostring(err)) end
					if #Diff(before, Snap()) == 0 then
						bad = bad + 1
						r:Fail(name .. ": changes nothing")
					else
						ns.Studio.Undo()
						local left = Diff(before, Snap())
						if #left > 0 then bad = bad + 1 r:Fail(name .. ": Undo leaves " .. table.concat(left, " | "):sub(1, 200)) end
					end
					P.Draw()
					r:Sleep(0.02) -- (a frame between: hands off, no long freeze)
				end
				for _, view in ipairs(Views(P)) do
					for _, frame in ipairs(RowsOf(Go(P, view))) do
						local row, control = frame.row, frame.control
						local name = view[1] .. " " .. (view[2] or "") .. " > " .. row.l
						if row.ask then -- (XP: the game's own restart question, offline)
						elseif row.t == "seg" then
							for _, b in ipairs(control.buttons) do
								if b:IsShown() and not b.on then Try(name .. " = " .. tostring(b.value), function() b:Click() end) break end
							end
						elseif row.t == "sw" then
							Try(name, function() control:Click() end)
						elseif row.t == "col" then
							Try(name, function() control.dots[control.dots[6].on and 7 or 6]:Click() end)
						elseif row.t == "slide" then
							Try(name, function()
								local slider = control.slider
								local low, high = slider:GetMinMaxValues()
								slider:SetValue(low + (high - low) * (math.abs(slider:GetValue() - low) < (high - low) * 0.5 and 0.75 or 0.25))
								slider:GetScript("OnMouseUp")(slider, "LeftButton")
							end)
						elseif row.t == "word" then
							Try(name, function() control:SetText("Oops") control:GetScript("OnEditFocusLost")(control) end)
						end
					end
				end
				P.Home()
				r:Verdict(used > 20 and bad == 0, ("%s: %d controls used, %d wrong"):format(P.PAGE, used, bad))
			end
		end },
		{ key = "card", title = "no tabs: Text on You's box, there and back", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r, ns.combatTextPage)
			if not P then return end
			P.Home()
			r:Sleep(0.3)
			local function Tabs(page)
				local n = 0
				for _, tab in ipairs(page.content.pageTabs and page.content.pageTabs.frames or {}) do if tab:IsShown() then n = n + 1 end end
				return n
			end
			r:Verdict(Tabs(P) == 0, "no tab over Combat Text")
			local mark = P.mark
			local over = mark:IsVisible() and r:Overlaps(mark, _G.SettingsPanel) or { "not shown" }
			r:Verdict(#over == 0, "the skull by the switch, on nothing: " .. table.concat(over, ", "))
			local you = ns.selfTextMenu
			if not you then
				r:Verdict(P.card == nil, "retail: no Text on You box")
				return r:Shot("Combat Text, no tabs", { behind = _G.SettingsPanel })
			end
			local function Line() return P.card.lines.now[1] end
			-- The window's bottom: all of the box is in it.
			local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
			r:Verdict(P.card:IsVisible() and range and range < 1, "its box is there, nothing to scroll (" .. tostring(range) .. ")")
			r:Shot("Combat Text, Text on You's box", { behind = _G.SettingsPanel })
			-- Combat Text off by the top line's switch: the box as before, and working.
			ns.FlipPageSwitch(P.PAGE)
			ns.PaintPageSwitches()
			r:Sleep(0.4)
			r:Verdict(not P.On() and P.under:IsVisible() and P.shield:IsShown(), "Combat Text off: the page paler, no card over it")
			r:Verdict((Steps.Num(P.card:GetEffectiveAlpha()) or 0) > 0.9 and P.card:GetFrameLevel() > P.shield:GetFrameLevel(), "...Text on You's box not")
			r:Shot("Combat Text off", { behind = _G.SettingsPanel })
			Line().switch:Click()
			r:Verdict(ns.db.selfTextStyle == false and ns.db.combatTextStyle == false, "its switch: Text on You off, Combat Text left alone")
			Line().switch:Click()
			r:Verdict(ns.db.selfTextStyle == true and ns.db.combatTextStyle == false, "...and on again")
			Line():Click()
			r:WaitStable(function() return you.under and you.under:IsVisible() end, 0.3, 4, 0.1)
			r:Verdict(ns.ShownOptionsPage() == you.PAGE and you.On(), "its box clicked: Text on You, on")
			r:Verdict(Tabs(you) == 0, "no tab over it either")
			over = you.mark:IsVisible() and r:Overlaps(you.mark, _G.SettingsPanel) or { "not shown" }
			r:Verdict(#over == 0 and not mark:IsVisible(), "its own skull alone, on nothing: " .. table.concat(over, ", "))
			local rest, first = false, false
			for _, line in ipairs(LinesOf(Shown(you))) do if line.item.r == "alert" then first = true end end
			for _, line in ipairs(LinesOf(Go(you, { "kinds" }))) do if line.item.r == "alert" then rest = true end end
			r:Verdict(first ~= rest, "Spell alerts: under More, or on the page while the game makes few kinds (" .. (first and "page" or "More") .. ")")
			you.Home()
			r:Sleep(0.8)
			r:Shot("Text on You, from its box", { behind = _G.SettingsPanel })
			ns.db.selfTextStyle = false
			ns.PaintPageSwitches()
			you.Draw()
			r:Sleep(0.3)
			local head = Shown(you).head
			r:Verdict(you.shield:IsShown() and head.back:GetFrameLevel() > you.shield:GetFrameLevel() and (Steps.Num(head:GetEffectiveAlpha()) or 0) > 0.9,
				"Text on You off: its way back still works")
			r:Shot("Text on You off", { behind = _G.SettingsPanel })
			ns.db.selfTextStyle = true
			you.Draw()
			head.back:Click()
			r:WaitStable(function() return P.under:IsVisible() end, 0.3, 4, 0.1)
			r:Verdict(ns.ShownOptionsPage() == P.PAGE, "< Text on You: back on Combat Text")
			ns.FlipPageSwitch(P.PAGE)
			ns.PaintPageSwitches()
			r:Verdict(P.On() and you.On(), "both on again")
		end },
		{ key = "cost", title = "what the pages cost", handsOff = true, run = function(r)
			KeepYours(r)
			for _, P in ipairs(Pages()) do
				if not Open(r, P) then return end
				local slow, total, views, which = 0, 0, 0, ""
				for _, view in ipairs(Views(P)) do
					Go(P, view)
					r:Sleep(0.02)
					local at = debugprofilestop()
					P.Draw()
					local ms = debugprofilestop() - at
					views, total = views + 1, total + ms
					if ms > slow then slow, which = ms, view[1] .. " " .. (view[2] or "") end
				end
				r:Verdict(slow < 25, ("%s, a view drawn again: %.2f ms on average, %.2f at most (%s), %d views"):format(P.PAGE, total / views, slow, which, views))
				local at = debugprofilestop()
				P.Write("test", { { P == ns.selfTextMenu and "selfTextSize" or "ct_all_Size", 1.3 } })
				local ms = debugprofilestop() - at
				ns.Studio.Undo()
				r:Verdict(ms < 60, ("%s, one setting changed: %.1f ms"):format(P.PAGE, ms))
				P.Home()
				at = debugprofilestop()
				for _ = 1, 100 do P.With(P.Advance, 0.016) end
				r:Verdict(debugprofilestop() - at < 30, ("%s, a frame of its stage: %.3f ms"):format(P.PAGE, (debugprofilestop() - at) / 100))
			end
		end },
	},
})
