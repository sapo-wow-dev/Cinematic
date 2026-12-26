-- /cine debug stylepage: Style, one page (Style/StylePage.lua, since 2026-12-26; Tools/style-one-page-plan.md). Nothing to
-- do: it opens the page as you would, presses its own controls, puts yours back and says DONE. Steps:
--   open     the Overview's Style line pressed: the first view, no scroll bar, every sample inside the stage, its name and
--            choice under it, whole and clear of each other and of the sample; then More: every row whole, all of it inside
--            the window; the list a choice opens; "..." with the search and Unload Style, neither on the line; shots of each
--   themes   three themes pressed on the strip: picked, the parts on it follow, Undo goes back; one only pointed at
--            changes no setting; what a hover and a pick cost; a shot of each
--   choices  every row's every choice pressed: lit as saved; My own then a theme: left alone; Theme and My own again: yours
--            back; Off stays off; all of it undone
--   shapes   More's fonts, bars and shapes: Outline changed shows its own word; a border of your own, its size and color picked;
--            Undo puts it all back; shots
--   links    each row's name opens its page; Your themes, Interface Recolor, Overrides and All Visions with the way back
--   off      Interface's switch off on More: its rows grey, Names and the Visions not, a switch on the first view; pressed: on
-- Offline twin: Tools/offline/stylepage.lua. Ledger: Tools/tests/style-one-page.md.
-- Into CinematicDB.stylePageTest. Dev copy only.
local _, ns = ...

local GONE = "(none)" -- (a setting you had none of)
local function Snap()
	local made = {}
	for key, value in pairs(ns.GetDB()) do
		local kind = type(value)
		if (kind == "string" or kind == "number" or kind == "boolean") and ns.KnownProfileSetting(key, value) then made[key] = value end
	end
	return made
end
local function Diff(a, b)
	local list = {}
	for key, value in pairs(a) do if b[key] ~= value then list[#list + 1] = key end end
	for key in pairs(b) do if a[key] == nil then list[#list + 1] = key end end
	table.sort(list)
	return list
end
local function Few(list) return #list == 0 and "none" or table.concat(list, ", ", 1, math.min(#list, 8)) end
-- Yours kept, once a run, before the first press; each step starts from them.
local kept, mine
local function Redraw()
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.StyleTurnedOn then ns.StyleTurnedOn() end
	local f = ns.Studio and ns.Studio.frames and ns.Studio.frames.general
	if f and f.refresh then f.refresh() end
end
local function PutBack(was)
	local db = ns.GetDB()
	for _, key in ipairs(Diff(was, Snap())) do
		local value = was[key]
		if value == GONE then value = nil end
		db[key] = value
	end
	Redraw()
end
local function Open(r)
	local P = ns.stylePage
	if not (P and ns.OpenOptions) then r:Fail("the Style page isn't there (Style left out?)") return end
	if kept ~= r then
		kept, mine = r, Snap()
		r:Keep("was", mine)
	else
		PutBack(mine)
	end
	pcall(ns.OpenOptions, "Style General")
	r:Sleep(1)
	if P.view ~= "home" and P.Go then P.Go("home") end
	if not (P.under and P.under:IsVisible() and P.pages.home) then r:Fail("the page isn't shown") return end
	return P
end
local function Row(P, id)
	for _, row in ipairs(P.rows) do if row.part.id == id then return row end end
end
local function Part(P, id)
	for _, part in ipairs(P.PARTS) do if part.id == id then return part end end
end
-- More, opened as you would.
local function More(r, P)
	if P.view == "home" then P.pages.home.more:Click() else P.Go("more") end
	r:Sleep(0.3)
end
-- The view a row is on.
local function See(r, P, row)
	local view = row.middle and "home" or "more"
	if P.view ~= view then
		P.Go(view)
		r:Sleep(0.2)
	end
end
-- A row's choice picked in the list its word opens.
local function Press(r, row, value)
	See(r, ns.stylePage, row)
	row.pick:Click()
	for _, b in ipairs(ns.stylePage.menu.buttons) do
		if b:IsShown() and b.value == value then
			b:Click()
			r:Sleep(0.1)
			return true
		end
	end
end
local function Card(P, key)
	for _, card in ipairs(P.cards) do if card:IsShown() and card.theme.key == key then return card end end
end

ns.TestKit.Define({
	name = "stylepage",
	key = "stylePageTest",
	title = "Style, one page",
	about = "Opens the new Style page, presses its themes, choices and links, and puts yours back. Nothing to do",
	gamepad = false, -- (the mouse's settings window)
	files = { "Style/StylePage.lua", "Style/StyleThemes.lua", "Style/GeneralStyle.lua" },
	putBack = function(extra)
		if extra and extra.was then PutBack(extra.was) end
	end,
	steps = {
		{ key = "open", title = "Style opened from the Overview", run = function(r)
			local P = Open(r)
			if not P then return end
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
			local body, line = main and main.hubLists and main.hubLists[1], nil
			for _, row in ipairs(body and body.overviewRows or {}) do
				if row:IsVisible() and row.name:GetText() == ns.L["Style"] then line = row end
			end
			r:Verdict(line ~= nil, "the Overview has a Style line")
			r:Shot("the Overview", { behind = SettingsPanel })
			if line then
				local press = line:GetScript("OnClick") and line or line.open or line.button
				if press and press.Click then press:Click() end
				r:Sleep(1)
			end
			r:Verdict(ns.PageOnScreen("Style General"), "pressed: the Style page is on screen")
			if not P.under:IsVisible() then
				ns.OpenOptions("Style General")
				r:Sleep(1)
			end
			r:Verdict(P.root:GetEffectiveAlpha() > 0.9 * SettingsPanel:GetEffectiveAlpha(), "nothing over the page")
			local range = P.canvas.scroll and P.canvas.scroll:GetVerticalScrollRange() or 0
			r:Verdict(range < 1, ("no scroll bar on the page itself (%.0f)"):format(range))
			local function Pieces()
				local out, stage = {}, P.stage
				for _, piece in ipairs(P.pieces) do
					local s, k = piece.sample, piece.sample:GetEffectiveScale() / stage:GetEffectiveScale()
					local left, right, top, bottom = s:GetLeft(), s:GetRight(), s:GetTop(), s:GetBottom()
					if not (left and top) then
						out[#out + 1] = piece.id .. " has no place"
					else
						r:Log(("  %s: %.0f x %.0f at %.0f, %.0f"):format(piece.id, (right - left) * k, (top - bottom) * k,
							left * k - stage:GetLeft(), stage:GetTop() - top * k))
						if left * k < stage:GetLeft() - 1 or right * k > stage:GetRight() + 1 or top * k > stage:GetTop() + 1
							or bottom * k < stage:GetBottom() - 1 then out[#out + 1] = piece.id .. " past the stage" end
					end
				end
				r:Verdict(#out == 0, P.view .. ": every sample inside the stage: " .. Few(out))
			end
			Pieces()
			r:Shot("Style", { behind = SettingsPanel })
			local function Rows(want, what)
				local wrong, n = {}, 0
				for _, row in ipairs(P.rows) do
					if row:IsVisible() then
						local name = row.part.id
						n = n + 1
						if row.name:IsTruncated() then wrong[#wrong + 1] = name .. " cut" end
						local beside = row.name:GetLeft() + row.name:GetStringWidth() <= row.pick:GetLeft()
						local above = row.name:GetBottom() >= row.pick:GetTop() - 1 -- (P.stack: the choice under its name)
						if not (beside or above) then wrong[#wrong + 1] = name .. " under its choice" end
						if row.pick.words:IsTruncated() then wrong[#wrong + 1] = name .. "'s choice cut" end
						if row.name:GetLeft() < row:GetLeft() - 1 or row.pick:GetRight() > row:GetRight() + 1 then wrong[#wrong + 1] = name .. " past its place" end
						r:Log(("  %s: name at %.2f, %.0f + %.0f of %.0f"):format(name, row.name:GetTextScale(), row.name:GetStringWidth(), row.pick:GetWidth(), row:GetWidth()))
					end
				end
				r:Verdict(n >= want and #wrong == 0, ("%s: %d choices, each whole: %s"):format(what, n, Few(wrong)))
			end
			Rows(5, "first view")
			local under = {}
			for _, piece in ipairs(P.pieces) do
				if piece.row then
					local s = piece.sample
					local bottom = s:GetBottom() * s:GetEffectiveScale()
					if bottom < piece.row:GetTop() * piece.row:GetEffectiveScale() - 2 then under[#under + 1] = piece.id end
				end
			end
			r:Verdict(#under == 0, "every sample clear of its choice: " .. Few(under))
			for _, id in ipairs({ "Unit Frames", "Names" }) do
				local row = Row(P, id)
				if row then
					row.pick:Click()
					local m = P.menu
					r:Verdict(m:IsVisible() and m:GetBottom() >= P.root:GetBottom() - 1 and m:GetRight() <= P.root:GetRight() + 1,
						id .. "'s choice: its list, inside the page")
					r:Shot(id .. "'s choices", { behind = SettingsPanel })
					-- (A click of yours or a loading screen during the shot shuts it: q0d9c, retail.)
					if not m:IsShown() then
						r:Log("  shut already, by a click elsewhere: opened again")
						row.pick:Click()
					end
					row.pick:Click()
					r:Verdict(not m:IsShown(), id .. "'s again: shut")
				end
			end
			More(r, P)
			r:Verdict(P.view == "more" and not P.strip:IsShown() and not P.caps:IsShown(), "More pressed: its rows, no themes")
			Pieces()
			local floor = P.root:GetBottom()
			r:Verdict(P.pages.more.box:GetBottom() >= floor - 1 and floor > SettingsPanel:GetBottom(), ("all of it in the window (%.0f over its end)"):format(
				P.pages.more.box:GetBottom() - floor))
			Rows(5, "More")
			r:Shot("More", { behind = SettingsPanel })
			-- The top line: "..." has the search and Unload Style, on this page alone.
			local load = ns.ShownLoadButton("style")
			local bar = load and load.bar
			r:Verdict(bar and not load:IsVisible() and not bar.find:IsVisible(), "neither the search nor Unload Style on the line")
			if bar then
				local words = {}
				for _, item in ipairs(bar.MenuItems()) do words[#words + 1] = item[1] end
				r:Verdict(words[1] == ns.L["Search this page"] and words[2] == load:GetText(), "\"...\" has them: " .. table.concat(words, ", "))
				bar.more:Click()
				r:Shot("the ... menu", { behind = SettingsPanel })
				if bar.menu and bar.menu.Close then bar.menu:Close() end
				bar.OpenSearch()
				r:Sleep(0.3)
				r:Verdict(bar.box:IsVisible(), "Search this page opens the box")
				bar.ShutSearch()
				r:Verdict(not bar.box:IsShown() and not bar.find:IsShown(), "shut again: no icon left behind")
				ns.OpenOptions("Visions General")
				r:Sleep(0.6)
				local other = ns.ShownLoadButton("visions")
				r:Verdict(other and other:IsVisible() and other.bar.find:IsVisible(), "Visions keeps both on its line")
			end
		end },
		{ key = "themes", title = "Themes on the strip", run = function(r)
			local P = Open(r)
			if not P then return end
			P.AllToTheme("Interface")
			local before = Snap()
			local shown = {}
			for _, card in ipairs(P.cards) do
				if card:IsShown() then
					shown[#shown + 1] = card.theme.key
					local at = debugprofilestop()
					card:GetScript("OnEnter")(card)
					r:Log(("  pointed at %s: %.1f ms"):format(card.theme.key, debugprofilestop() - at))
					r:Sleep(0.1)
					card:GetScript("OnLeave")(card)
				end
			end
			r:Verdict(#shown == 5, ("%d themes on the strip: %s"):format(#shown, table.concat(shown, ", ")))
			local moved = Diff(before, Snap())
			r:Verdict(#moved == 0, "pointing at them changes nothing: " .. Few(moved))
			local picked = 0
			for _, key in ipairs(shown) do
				if picked < 3 and key ~= "game" and key ~= ns.db.styleTheme and Card(P, key) then
					picked = picked + 1
					local snap, at = Snap(), debugprofilestop()
					Card(P, key):Click()
					local took = debugprofilestop() - at
					r:Sleep(0.3)
					r:Verdict(ns.db.styleTheme == key and P.State(Part(P, "Unit Frames")) == "theme" and ns.db.ufStyle == true,
						("%s pressed: %s, Unit Frames %s (%.1f ms)"):format(key, tostring(ns.db.styleTheme),
							tostring(P.State(Part(P, "Unit Frames"))), took))
					r:Shot("theme " .. key, { behind = SettingsPanel })
					r:Verdict(P.undo:IsShown(), "Undo is there")
					P.undo:Click()
					r:Sleep(0.3)
					local left = Diff(snap, Snap())
					r:Verdict(#left == 0, "Undo: as before it: " .. Few(left))
				end
			end
			-- Every theme's name whole on its card, and the first ones as big as before once you're back on them (q5354: Crimson
			-- Vanguard cut, and The game's small after it).
			local function Names()
				local cut, sizes = {}, {}
				for _, card in ipairs(P.cards) do
					if card:IsShown() then
						local wide = card.name:GetUnboundedStringWidth()
						sizes[#sizes + 1] = ("%s %.2f"):format(card.theme.name, card.name:GetTextScale())
						if card.name:IsTruncated() or wide > card:GetWidth() then cut[#cut + 1] = card.theme.name end
					end
				end
				return cut, table.concat(sizes, ", ")
			end
			local cut, first = Names()
			r:Verdict(#cut == 0, "names whole on their cards: " .. Few(cut) .. " | " .. first)
			P.on:Click()
			r:Sleep(0.3)
			local cutOn, on = Names()
			r:Verdict(#cutOn == 0, "the next themes' names whole: " .. Few(cutOn) .. " | " .. on)
			r:Shot("the strip's next themes", { behind = SettingsPanel })
			P.back:Click()
			r:Sleep(0.3)
			local _, again = Names()
			r:Verdict(again == first, "back on the first themes: their names as big as before | " .. again)
			r:Shot("the strip, back on the first themes", { behind = SettingsPanel })
		end },
		{ key = "choices", title = "Every part's choices", run = function(r)
			local P = Open(r)
			if not P then return end
			More(r, P)
			local start, wrong, presses = Snap(), {}, 0
			for _, row in ipairs(P.rows) do
				local values = {}
				See(r, P, row)
				row.pick:Click()
				for _, b in ipairs(P.menu.buttons) do if b:IsShown() then values[#values + 1] = b.value end end
				row.pick:Click()
				for _, value in ipairs(values) do
					Press(r, row, value)
					presses = presses + 1
					local now = P.State(row.part)
					if now ~= value then
						wrong[#wrong + 1] = ("%s %s reads %s"):format(row.part.id, value, tostring(now))
					end
				end
			end
			r:Verdict(#wrong == 0, ("%d choices pressed, each lit as saved: %s"):format(presses, Few(wrong)))
			PutBack(start)
			P.AllToTheme("Interface")
			local unit, tips = Row(P, "Unit Frames"), Row(P, "Tooltips")
			Press(r, unit, "own")
			Press(r, tips, "off")
			ns.db.ufNameSize = 1.35
			Redraw()
			local other = ns.db.styleTheme == "codex" and "forge" or "codex"
			P.PickTheme(other)
			r:Sleep(0.3)
			r:Verdict(ns.db.ufNameSize == 1.35 and P.State(unit.part) == "own", "another theme: Unit Frames' own kept")
			r:Verdict(ns.db.tooltipStyle == false, "another theme: Tooltips stay off")
			Press(r, unit, "theme")
			local themed = ns.db.ufNameSize
			Press(r, unit, "own")
			r:Verdict(themed ~= 1.35 and ns.db.ufNameSize == 1.35, ("Theme (%s), then My own again: yours back (%s)"):format(
				tostring(themed), tostring(ns.db.ufNameSize)))
			P.Go("home")
			r:Shot("one on My own", { behind = SettingsPanel })
		end },
		{ key = "shapes", title = "More's fonts, bars, shapes", run = function(r)
			local P = Open(r)
			if not P then return end
			More(r, P)
			local page = P.pages.more
			r:Verdict(P.view == "more" and page and page:IsShown() and #page.rows >= 9, ("opened, %d rows"):format(
				page and #page.rows or 0))
			if not page then return end
			local function Line(name) for _, frame in ipairs(page.rows) do if frame.row.l == name then return frame end end end
			local before = Snap()
			local was = ns.db.styleOutline
			ns.Studio.Apply(ns.Studio.frames.general, ns.L["Style"] .. " · test", { { "styleOutline", was == 2 and 1 or 2 } })
			P.Draw()
			r:Sleep(0.3)
			local word
			for _, frame in ipairs(page.rows) do if frame.row.l == "Outline" then word = frame.pick end end
			r:Verdict(word and word.words:GetText() ~= ns.L["Theme"], "Outline changed: its own word: " .. tostring(word and word.words:GetText()))
			if word then word:Click() end
			r:Shot("Outline changed, its list", { behind = SettingsPanel })
			P.CloseMenu()
			page.rows[1].pick:Click()
			local fonts = _G.CinematicStudioList
			r:Verdict(fonts and fonts:IsVisible() and fonts:GetRight() <= P.root:GetRight() + 1, "Text font's list: inside the window")
			r:Shot("Text font's list", { behind = SettingsPanel })
			ns.Studio.C.CloseList()
			-- (Yours may be custom already: no change, no step of Undo to take back. q4866.)
			local bordered = ns.db.styleBorder ~= "custom"
			ns.Studio.Apply(ns.Studio.frames.general, ns.L["Style"] .. " · test", { { "styleBorder", "custom" } })
			P.Draw()
			r:Sleep(0.3)
			local size, color = Line("Size"), Line("Color")
			r:Verdict(size and size:IsVisible() and color:IsVisible() and page.box:GetBottom() >= P.root:GetBottom() - 1,
				("a border of your own: Size and Color with the rest, in the page (%.0f over its end)"):format(page.box:GetBottom() - P.root:GetBottom()))
			if not size then return end
			size.pick:Click()
			r:Verdict(P.menu:IsVisible() and P.menu:GetTop() <= P.root:GetTop() + 1 and P.menu:GetBottom() >= P.root:GetBottom() - 1, "Size's list: inside the page")
			r:Shot("a border of your own, its sizes", { behind = SettingsPanel })
			P.CloseMenu()
			color.pick:Click()
			r:Verdict(P.colors:IsVisible() and P.colors:GetLeft() >= P.root:GetLeft() - 1, "Color's dots: inside the page")
			r:Shot("a border of your own, its colors", { behind = SettingsPanel })
			P.CloseMenu()
			P.undo:Click()
			r:Sleep(0.2)
			if bordered then P.undo:Click() end
			r:Sleep(0.3)
			r:Verdict(#Diff(before, Snap()) == 0, "Undo: as before: " .. Few(Diff(before, Snap())))
			P.Go("home")
		end },
		{ key = "links", title = "Each part's page, and back", run = function(r)
			local P = Open(r)
			if not P then return end
			More(r, P)
			local lost = {}
			for _, row in ipairs(P.rows) do
				See(r, P, row)
				row.open:Click()
				r:Sleep(0.4)
				if not ns.PageOnScreen(row.part.page) then lost[#lost + 1] = row.part.id end
				ns.OpenOptions("Style General")
				r:Sleep(0.3)
			end
			r:Verdict(#lost == 0, "each name opens its page; not: " .. Few(lost))
			for _, each in ipairs({ { "Style Themes", "more" }, { "Interface Recolor", "more" }, { "Style Overrides", "more" }, { "Visions Style", "more" } }) do
				if ns.PageMade(each[1]) then
					ns.OpenOptions(each[1])
					r:Sleep(0.6)
					local canvas = ns.PageCanvas(each[1])
					local back = canvas and canvas.content and canvas.content.styleBack
					r:Verdict(back and back:IsVisible(), each[1] .. ": the way back shows")
					r:Shot(each[1], { behind = SettingsPanel })
					if back then
						local over = r:Overlaps(back, canvas.content, {})
						-- (All Visions: the roll card in its preview reaches past it, cut by its edge, and the kit counts it: judged by the shot.)
						if each[1] == "Visions Style" then
							r:Log("  All Visions, on its way back (cut off or not, see the shot): " .. Few(over))
						else
							r:Verdict(#over == 0, each[1] .. ": nothing on it: " .. Few(over))
						end
						back:Click()
						r:Sleep(0.5)
						r:Verdict(ns.PageOnScreen("Style General") and P.view == each[2], ("back on Style, %s"):format(tostring(P.view)))
					end
				end
			end
		end },
		{ key = "off", title = "Interface off and on", run = function(r)
			local P = Open(r)
			if not P then return end
			P.AllToTheme("Interface")
			More(r, P)
			local switch = P.pages.more.switch
			if ns.db.styleGeneral == false then switch:Click() r:Sleep(0.3) end
			local visions = P.State(Row(P, "Visions").part)
			switch:Click()
			r:Sleep(0.5)
			local unit, names = Row(P, "Unit Frames"), Row(P, "Names")
			r:Verdict(ns.db.styleGeneral == false and Row(P, "Minimap").shield:IsShown() and not Row(P, "Visions").shield:IsShown(),
				"off: the Interface rows grey, Visions not")
			r:Verdict(P.State(Row(P, "Visions").part) == visions, "off: the Visions as they were")
			r:Shot("Interface off, More", { behind = SettingsPanel })
			P.Go("home")
			r:Sleep(0.3)
			r:Verdict(unit.shield:IsShown() and not (names and names.shield:IsShown()) and P.turn.switch:IsVisible(),
				"off: the first view's grey but Names, and the switch there")
			r:Shot("Interface off", { behind = SettingsPanel })
			P.turn.switch:Click()
			r:Sleep(0.3)
			r:Verdict(ns.db.styleGeneral == true and not P.turn:IsShown() and not unit.shield:IsShown(), "pressed there: on, and gone")
			P.pages.more.switch:Click()
			r:Sleep(0.3)
			P.PickTheme(ns.db.styleTheme == "codex" and "game" or "codex")
			r:Sleep(0.3)
			r:Verdict(ns.db.styleGeneral == true and not unit.shield:IsShown(), "a theme picked turns it on")
		end },
	},
})
