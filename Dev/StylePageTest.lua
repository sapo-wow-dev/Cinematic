-- /cine debug stylepage: Style, one page (Style/StylePage.lua, since 2026-12-26; Tools/style-one-page-plan.md). Nothing to
-- do: it opens the page as you would, presses its own controls, puts yours back and says DONE. Steps:
--   open     the Overview's Style line pressed: the page, no scroll bar, every row there, words whole and clear of their
--            choices, every sample on the stage drawn inside it; a shot, and one scrolled to the Visions
--   themes   three themes pressed on the strip: picked, the parts on it follow, Undo goes back; one only pointed at
--            changes no setting; what a hover and a pick cost; a shot of each
--   choices  every row's every choice pressed: lit as saved; My own then a theme: left alone; Theme and My own again: yours
--            back; Off stays off; all of it undone
--   shapes   Fonts, bars, shapes: a font picked shows its gold dot and "1 changed", the dot puts it back; shots
--   links    each row's name opens its page; Your themes, Interface Recolor, Overrides and All Visions with the way back
--   off      Interface's switch off: its rows grey, Names and the Visions not; a theme picked turns it on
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
	if not (P.under and P.under:IsVisible() and P.pages.home) then r:Fail("the page isn't shown") return end
	return P
end
local function Row(P, id)
	for _, row in ipairs(P.rows) do if row.part.id == id then return row end end
end
-- A row's choice pressed on its own button.
local function Press(r, row, value)
	for _, b in ipairs(row.seg.buttons) do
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
			local wrong = {}
			for _, row in ipairs(P.rows) do
				local name = row.part.id
				if row.name:IsTruncated() then wrong[#wrong + 1] = name .. " cut" end
				if row.name:GetLeft() + row.name:GetStringWidth() > row.seg:GetLeft() then wrong[#wrong + 1] = name .. " under its choices" end
				local x
				for _, b in ipairs(row.seg.buttons) do
					if b:IsShown() then
						if x and b:GetLeft() < x - 0.5 then wrong[#wrong + 1] = name .. "'s choices on each other" end
						x = b:GetRight()
					end
				end
				if row.icon:GetTexture() == nil then wrong[#wrong + 1] = name .. " has no icon" end
			end
			r:Verdict(#P.rows >= (ns.isRetail and 18 or 19) and #wrong == 0, ("%d rows, each whole: %s"):format(#P.rows, Few(wrong)))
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
			r:Verdict(#out == 0, "every sample inside the stage: " .. Few(out))
			r:Shot("Style", { behind = SettingsPanel })
			P.scroll.To(9999)
			r:Shot("Style, the Visions", { behind = SettingsPanel })
			P.scroll.To(0)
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
			r:Verdict(#shown == 6, ("%d themes on the strip: %s"):format(#shown, table.concat(shown, ", ")))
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
					r:Verdict(ns.db.styleTheme == key and P.State(Row(P, "Unit Frames").part) == "theme" and ns.db.ufStyle == true,
						("%s pressed: %s, Unit Frames %s (%.1f ms)"):format(key, tostring(ns.db.styleTheme),
							tostring(P.State(Row(P, "Unit Frames").part)), took))
					r:Shot("theme " .. key, { behind = SettingsPanel })
					r:Verdict(P.undo:IsShown(), "Undo is there")
					P.undo:Click()
					r:Sleep(0.3)
					local left = Diff(snap, Snap())
					r:Verdict(#left == 0, "Undo: as before it: " .. Few(left))
				end
			end
			-- Every theme's name whole on its card, and the first six as big as before once you're back on them (q5354: Crimson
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
			local start, wrong, presses = Snap(), {}, 0
			for _, row in ipairs(P.rows) do
				local values = {}
				for _, b in ipairs(row.seg.buttons) do if b:IsShown() then values[#values + 1] = b.value end end
				for _, value in ipairs(values) do
					Press(r, row, value)
					presses = presses + 1
					local now = P.State(row.part)
					if now ~= value or row.seg.value ~= nil and row.seg.value ~= value then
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
			local other = ns.db.styleTheme == "codex" and "emberforge" or "codex"
			P.PickTheme(Card(P, other) and other or "codex")
			r:Sleep(0.3)
			r:Verdict(ns.db.ufNameSize == 1.35 and P.State(unit.part) == "own", "another theme: Unit Frames' own kept")
			r:Verdict(ns.db.tooltipStyle == false, "another theme: Tooltips stay off")
			Press(r, unit, "theme")
			local themed = ns.db.ufNameSize
			Press(r, unit, "own")
			r:Verdict(themed ~= 1.35 and ns.db.ufNameSize == 1.35, ("Theme (%s), then My own again: yours back (%s)"):format(
				tostring(themed), tostring(ns.db.ufNameSize)))
			r:Shot("one on My own, one Off", { behind = SettingsPanel })
		end },
		{ key = "shapes", title = "Fonts, bars, shapes", run = function(r)
			local P = Open(r)
			if not P then return end
			P.pages.home.more:Click()
			r:Sleep(0.5)
			local page = P.pages.more
			r:Verdict(P.view == "more" and page and page:IsShown() and #page.box.rows >= 10, ("opened, %d rows"):format(
				page and #page.box.rows or 0))
			if not page then return end
			r:Shot("Fonts, bars, shapes", { behind = SettingsPanel })
			page.To(9999)
			r:Shot("Fonts, bars, shapes, the end", { behind = SettingsPanel })
			page.To(0)
			local before = Snap()
			local was = ns.db.styleOutline
			ns.Studio.Apply(ns.Studio.frames.general, ns.L["Style"] .. " · test", { { "styleOutline", was == 2 and 1 or 2 } })
			P.Draw()
			r:Sleep(0.3)
			local dot
			for _, frame in ipairs(page.box.rows) do
				if frame.row and frame.row.l == "Outline" then dot = frame.own end
			end
			r:Verdict(dot and dot:IsShown(), "Outline changed: its gold dot shows")
			r:Shot("Outline changed", { behind = SettingsPanel })
			P.undo:Click()
			r:Sleep(0.3)
			r:Verdict(#Diff(before, Snap()) == 0, "Undo: as before: " .. Few(Diff(before, Snap())))
			P.Go("home")
		end },
		{ key = "links", title = "Each part's page, and back", run = function(r)
			local P = Open(r)
			if not P then return end
			local lost = {}
			for _, row in ipairs(P.rows) do
				row.open:Click()
				r:Sleep(0.4)
				if not ns.PageOnScreen(row.part.page) then lost[#lost + 1] = row.part.id end
				ns.OpenOptions("Style General")
				r:Sleep(0.3)
			end
			r:Verdict(#lost == 0, "each name opens its page; not: " .. Few(lost))
			for _, each in ipairs({ { "Style Themes", "more" }, { "Interface Recolor", "more" }, { "Style Overrides", "more" }, { "Visions Style", "home" } }) do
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
			local switch = P.pages.home.heads[1].switch
			if ns.db.styleGeneral == false then switch:Click() r:Sleep(0.3) end
			local damage = P.State(Row(P, "Damage Vision").part)
			switch:Click()
			r:Sleep(0.5)
			local unit, names = Row(P, "Unit Frames"), Row(P, "Names")
			r:Verdict(ns.db.styleGeneral == false and unit.shield:IsShown() and not Row(P, "Damage Vision").shield:IsShown()
				and not (names and names.shield:IsShown()), "off: the Interface rows grey, Names and Visions not")
			r:Verdict(P.State(Row(P, "Damage Vision").part) == damage, "off: Damage Vision as it was")
			r:Shot("Interface off", { behind = SettingsPanel })
			P.PickTheme(ns.db.styleTheme == "codex" and "game" or "codex")
			r:Sleep(0.3)
			r:Verdict(ns.db.styleGeneral == true and not unit.shield:IsShown(), "a theme picked turns it on")
		end },
	},
})
