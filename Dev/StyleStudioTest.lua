-- /cine debug stylestudio: the Style pages in game, hands off. Since 2026-11-25 every Style
-- page is its old page again but the Nameplates ones (Nameplate Style, Layout, Names) and
-- Range Hint's, which keep the editor (Style/Studio/*). Steps:
--   1 sticky    each Style hub group one run of icons; every page's preview held at the top
--               as it scrolls
--   2 pages     every Style page opened, one shot each
--   castpreview Unit Frames > Cast Bars' preview in the game's look and a theme's: the
--               target's alone, every part inside, its bar off its buffs; a shot each
--   3 editors   Nameplates, Layout, Names, Range Hint: the editor shows, a part picks, no
--               Copy look / Paste / Hold to compare
--   4 model     a setting set through the editor, Undo, Redo, Reset (frame) and its count
--   5 looks     a look (Tooltips' Clean) applied as one step and undone as one
--   6 buttons   every editor button clicked, and what it does
-- Every setting it touches is put back at the end. Into CinematicDB.styleStudioTestLog.
local _, ns = ...
local L = ns.L

-- The buttons shown in a Look panel, by their words: { [text] = button }.
local function PanelButtons(frame, out, depth)
	out, depth = out or {}, depth or 0
	if depth > 12 then return out end
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsVisible() and child.GetText and child:IsObjectType("Button") then
			local ok, text = pcall(child.GetText, child)
			if ok and type(text) == "string" and text ~= "" then out[text] = child end
		end
		PanelButtons(child, out, depth + 1)
	end
	return out
end
local function SortedKeys(t)
	local list = {}
	for k in pairs(t) do list[#list + 1] = tostring(k) end
	table.sort(list)
	return list
end

local TOUCHED = { "styleGeneral", "tooltipStyle", "tooltipTextSize", "tooltipEdge", "tooltipBack", "tooltipAlpha",
	"tooltipOutline", "tooltipShadow", "tooltipBar", "tooltipNames", "tooltipBarHeight", "tooltipFont",
	"tooltipBarTexture", "tooltipBarColor", "tooltipGradient", "tooltipGradDir", "tooltipBarGround",
	"unitCastStyle", "ufStyle", "ufShape", "plateNameStyle", "stylePreviewOut", "rfStyle" }

-- Every button clicked as you would (:Click()), and what it should do checked: the user,
-- 2026-11-25: "you also need to test buttons ... clicking [Looks] again doesnt close it,
-- going to a new tab still shows it". Gives { { ok, text } }. Run by the in-game step
-- "buttons" and offline (Tools/offline/stylestudio.lua). real: a real client (mouse checks).
function ns.StyleStudioButtonChecks(real)
	local out = {}
	local function Check(ok, text) out[#out + 1] = { ok and true or false, text } end
	-- (A click: the game's own :Click() in game; offline the button's OnClick, as the
	-- stand-in's Click runs no script.)
	local function Press(b)
		if not b then return end
		if real then b:Click() return end
		local fn = b.GetScript and b:GetScript("OnClick")
		if fn then fn(b, "LeftButton", false) end
	end
	local Studio = ns.Studio
	local list = function() return _G.CinematicStudioList end
	-- (A frame's tick: the game runs the menu's own check each frame; offline, one run here.)
	local function Tick()
		local l = list()
		local fn = l and l:IsShown() and l:GetScript("OnUpdate")
		if fn then fn(l, 0.02) end
	end
	local function ListShown() Tick() local l = list() return l and l:IsShown() and true or false end
	local function Row(i) local l = list() return l and l.rows and l.rows[i] end
	local db = ns.GetDB()
	-- The window, on Tooltips (it has looks of its own).
	ns.OpenStyleStudio("tooltips")
	local win = ns.StyleStudioWindow()
	local B = win.buttons
	Check(B.looks:IsShown(), "Tooltips: Looks shown (it has looks)")
	-- Looks: opens, the same button closes it, a click elsewhere closes it.
	Press(B.looks)
	Check(ListShown(), "Looks: a click opens its menu")
	Press(B.looks)
	Check(not ListShown(), "Looks: a second click closes it")
	Press(B.looks)
	if real then
		local l = list()
		local onEvent = l and l:GetScript("OnEvent")
		-- (A click elsewhere: the game's GLOBAL_MOUSE_DOWN with the mouse off the list and its button.)
		if onEvent and not l:IsMouseOver() and not B.looks:IsMouseOver() then
			onEvent(l, "GLOBAL_MOUSE_DOWN", "LeftButton")
			Check(not ListShown(), "Looks: a click elsewhere closes it")
		end
	end
	if not ListShown() then Press(B.looks) end
	-- A look picked: one step, Undo puts it back.
	local steps = #Studio.hist
	local before = db.tooltipEdge
	local row = Row(2) -- (1: Theme's; 2: the first of Tooltips' own)
	if row then Press(row) end
	Check(not ListShown() and #Studio.hist == steps + 1, "Looks: picking one closes the menu and makes one step")
	Press(B.undo)
	Check(db.tooltipEdge == before, "Undo: puts the look back (" .. tostring(db.tooltipEdge) .. ")")
	Press(B.redo)
	Press(B.undo)
	-- The menu goes with its button: another frame (no looks: Looks hidden) closes it.
	Press(B.looks)
	ns.OpenStyleStudio("action")
	Check(not B.looks:IsShown(), "Action bars: no looks of its own, no Looks button")
	Check(not ListShown(), "Looks: its menu closed as its button went")
	ns.OpenStyleStudio("tooltips")
	-- Reset: the scopes, then the confirm, then reset; Undo back.
	local f = Studio.frames.tooltips
	local prop, part
	for _, each in ipairs(Studio.Props(f)) do if each.prop.key == "tooltipBarHeight" then prop, part = each.prop, each.part end end
	Studio.Set(f, prop, nil, 11, part)
	Press(B.reset)
	Check(ListShown(), "Reset: a click opens the scopes")
	Press(B.reset)
	Check(not ListShown(), "Reset: a second click closes them")
	Press(B.reset)
	local frameRow
	local l = list()
	for _, r in ipairs(l and l.rows or {}) do if r:IsShown() and r.value == "frame" then frameRow = r end end
	if frameRow then Press(frameRow) end
	Check(ListShown(), "Reset: a scope asks to confirm")
	local yes = Row(1)
	if yes and yes.value == "yes" then Press(yes) end
	Check(db.tooltipBarHeight ~= 11, "Reset: confirmed, the frame's settings back (bar height " .. tostring(db.tooltipBarHeight) .. ")")
	Press(B.undo)
	Check(db.tooltipBarHeight == 11, "Undo: the reset undone")
	-- The row's own x.
	ns.OpenStyleStudio("tooltips", nil, part.id)
	local prow = win.body.rows[prop]
	if prow and prow.reset:IsShown() then Press(prow.reset) end
	Check(db.tooltipBarHeight ~= 11 and Studio.SourceOf(f, prop, nil) ~= "yours", "Row x: that setting back")
	-- The Part dropdown: each part picked from its list (the user 2026-11-25: dropdowns,
	-- not rows of pills). Its list opened, then each row pressed.
	local function PickEach(drop, read, what)
		local picked, total = 0, 0
		for i = 1, #(drop.options or {}) do
			Press(drop)
			local r = Row(i)
			if r then
				total = total + 1
				local want = r.value
				Press(r)
				if read() == want then picked = picked + 1 else Check(false, what .. " " .. tostring(want)) end
			end
		end
		return picked, total
	end
	local pickRow = win.body.pickRow
	Check(pickRow and pickRow.partDrop:IsShown(), "Part dropdown shown")
	local picked = pickRow and PickEach(pickRow.partDrop, function() return win.body.part and win.body.part.id end, "Part") or 0
	Check(picked >= 3, picked .. " parts each picked from the Part dropdown")
	-- The variants dropdown (Raid frames).
	ns.OpenStyleStudio("raid")
	pickRow = win.body.pickRow
	Check(pickRow and pickRow.variantDrop:IsShown(), "Applies to dropdown shown")
	local vpicked = pickRow and PickEach(pickRow.variantDrop, function() return win.host.variant end, "Variant") or 0
	Check(vpicked >= 3, vpicked .. " variants each picked from the Applies to dropdown")
	-- Copy look, then Paste where it fits.
	Press(B.copy)
	Check(Studio.lookClip ~= nil, "Copy look: copied (" .. tostring(Studio.lookClip and Studio.lookClip.from) .. ")")
	-- Pop out / Dock: its words follow.
	local was = B.pop.text:GetText()
	Press(B.pop)
	local now = B.pop.text:GetText()
	Press(B.pop)
	Check(was ~= now and B.pop.text:GetText() == was, ("Pop out: %s -> %s -> %s"):format(tostring(was), tostring(now), tostring(B.pop.text:GetText())))
	-- 2x: twice the size, then back.
	ns.OpenStyleStudio("plates")
	local slot = win.slots.plates
	local s0 = slot and slot.preview and slot.preview:GetScale()
	Press(B.zoom)
	local s1 = slot and slot.preview and slot.preview:GetScale()
	Press(B.zoom)
	if real then
		Check(s0 and s1 and math.abs(s1 - 2 * s0) < 0.01 and math.abs(slot.preview:GetScale() - s0) < 0.01,
			("2x: %s -> %s -> back"):format(tostring(s0), tostring(s1)))
	else -- (the stand-in keeps no scale: the toggle itself)
		Press(B.zoom)
		local on = win.zoomed
		Press(B.zoom)
		Check(on == true and not win.zoomed, "2x: on, then off")
	end
	-- Rail: a frame's line opens it.
	local opened
	for _, b in ipairs(win.railItems) do
		if b:IsShown() and b.frameId == "tooltips" then Press(b) opened = win.host.f and win.host.f.id end
	end
	Check(opened == "tooltips", "Rail: Tooltips' line opens it (" .. tostring(opened) .. ")")
	-- Find: typing lists, Enter on a hit opens it; the list goes.
	win.find:SetText("outline")
	-- (Typing, as a player's keys do: OnTextChanged with userInput. SetText alone didn't
	-- list in game, run q3c49 (the stand-in fires nothing at all).)
	local typed = win.find:GetScript("OnTextChanged")
	if typed and not ListShown() then typed(win.find, true) end
	Check(ListShown(), "Find: typing lists the settings")
	local hit = Row(1)
	if hit then Press(hit) end
	Check(not ListShown() and win.host.f ~= nil, "Find: a hit opens its frame (" .. tostring(win.host.f and win.host.f.id) .. ")")
	-- The page column: its Looks closes as its page hides (a tab changed).
	local box = CreateFrame("Frame", nil, UIParent)
	box:SetSize(500, 400)
	box:SetPoint("CENTER")
	local content = CreateFrame("Frame", nil, box)
	content:SetAllPoints()
	local anchor = CreateFrame("Frame", nil, content)
	anchor:SetSize(1, 1)
	anchor:SetPoint("TOPLEFT")
	local kit = ns.lowHealthKit
	-- (A test page of its own: the Tooltips frame's page is the old page, no editor, and
	-- stays so once this is done: its pageCanvas put back.)
	local tipFrame = Studio.frames.tooltips
	local hadCanvas = tipFrame and tipFrame.pageCanvas
	local ok, host = pcall(ns.StyleEditorPage, kit, content, kit.Stack(anchor, "label"), "tooltips",
		{ preview = ns.MakeTooltipPreview(content, 480), canvas = content, ownReset = true })
	if tipFrame then tipFrame.pageCanvas = hadCanvas end
	Check(ok and host, "Page column: built (" .. tostring(ok and "ok" or host) .. ")")
	if ok and host then
		host:Redraw()
		Check(host.looksB:IsShown(), "Page: Looks shown")
		Press(host.looksB)
		Check(ListShown(), "Page: Looks opens")
		Press(host.looksB)
		Check(not ListShown(), "Page: a second click closes it")
		Press(host.looksB)
		content:Hide() -- (as the page's tab is changed)
		-- (In game only: the stand-in's IsVisible doesn't look at a frame's parents.)
		if real then
			Check(not ListShown(), "Page: its menu closed as the tab changed")
		elseif list() then
			list():Hide()
		end
		content:Show()
		Press(host.resetB)
		Check(ListShown(), "Page: Reset opens")
		Press(host.resetB)
		Check(not ListShown(), "Page: Reset closes on a second click")
		Press(host.undoB)
		Press(host.redoB)
		Check(true, "Page: Undo and Redo clicked without an error")
	end
	box:Hide()
	-- The rail and the settings column: more than fits shows its signs, and the last line
	-- comes fully into view at the bottom (the user, 2026-11-25: "Combat" cut in half).
	if real then
		ns.OpenStyleStudio("names")
		for _, each in ipairs({ { win.rail, "rail" }, { win.insp, "settings column" } }) do
			local scroll, name = each[1], each[2]
			if scroll and scroll.UpdateSigns then
				scroll.UpdateSigns()
				local child = scroll:GetScrollChild()
				local full, view = tonumber(child and child:GetHeight()) or 0, tonumber(scroll:GetHeight()) or 0
				local more = full > view + 2
				Check(not more or scroll.hasMore, name .. ": more than fits, and its scroll bar shows")
				if more then
					scroll:SetVerticalScroll(math.max(0, full - view))
					scroll.UpdateSigns()
					local lowest
					for _, kid in ipairs({ child:GetChildren() }) do
						if kid:IsShown() and kid:GetBottom() and (not lowest or kid:GetBottom() < lowest:GetBottom()) then lowest = kid end
					end
					Check(lowest and lowest:GetBottom() >= scroll:GetBottom() - 0.5,
						name .. ": scrolled down, its last line is whole in view")
					scroll:SetVerticalScroll(0)
				end
			end
		end
	end
	-- Done closes the window.
	Press(B.done)
	Check(not win:IsShown(), "Done: closes the Studio")
	return out
end

-- Look D on one Nameplate section (2026-12-11, the plan the user OK'd): the section bar (one rounded
-- ground, its tabs inside it in a row, an icon each, the picked one lit, each dot as its section's changes
-- say), the stage (rounded, no square line, Guides at its bottom right and off to start), the quick chips
-- (inside the stage's bottom band, over nothing; one clicked flips its switch and back), the part tabs
-- joined to the settings card (the picked one reaching into it with its gold line, the rest ending on
-- its top edge), the hover on a tab lighting its part on the stage, and no heading named as its tab.
-- box(o): its screen box; n(v): rounded.
local function LookD(r, name, frameId, host, page, preview, holder, box, n)
	-- The section bar.
	local looks = page and page.lookTabs
	local bar = looks and looks.segBar
	if r:Verdict(bar ~= nil and bar:IsVisible(), name .. ": the sections as one bar (look D)") then
		local gl, gb, gr, gt = box(bar)
		local widths, outside, iconless, picked = {}, {}, {}, nil
		for i, tab in ipairs(looks) do
			if tab:IsVisible() then
				local l, b, rr, t = box(tab)
				if not (l and l >= gl - 1 and rr <= gr + 1 and b >= gb - 1 and t <= gt + 1) then
					outside[#outside + 1] = tostring(tab:GetText())
				end
				widths[#widths + 1] = n(rr - l)
				if not (tab.icon and tab.icon:IsVisible()) then iconless[#iconless + 1] = tostring(tab:GetText()) end
				if looks.picked == i then picked = tab end
			end
		end
		r:Verdict(#outside == 0, ("%s: every section inside the bar (%s)"):format(name, #outside > 0 and table.concat(outside, ", ") or "all"))
		-- (In the plan's order: run q38f0 had Smart before Cast Bars.)
		local order, want = {}, {}
		for _, tab in ipairs(looks) do if tab:IsVisible() then order[#order + 1] = tostring(tab:GetText()) end end
		for _, each in ipairs({ "Quick", "Default", "Layout", "Auras", "Cast Bars", "Smart" }) do
			for _, got in ipairs(order) do if got == ns.L[each] then want[#want + 1] = got end end
		end
		r:Verdict(table.concat(order, ",") == table.concat(want, ","), ("%s: sections in order (%s)"):format(name, table.concat(order, ", ")))
		local same = true
		for _, w in ipairs(widths) do same = same and math.abs(w - widths[1]) <= 1 end
		r:Verdict(same and #widths >= 4, ("%s: %d sections, one width each (%s)"):format(name, #widths, table.concat(widths, " ")))
		r:Verdict(#iconless == 0, ("%s: each section its icon (%s)"):format(name, #iconless > 0 and table.concat(iconless, ", ") or "all"))
		if picked then
			local cr, cg, cb = picked.label:GetTextColor()
			r:Verdict(picked.label:GetText() == name or picked.label:GetText() == ns.L[name],
				("%s: its own section picked (%s)"):format(name, tostring(picked.label:GetText())))
			r:Verdict(cr > 0.9 and cg > 0.7 and cb < 0.2 and picked.label:GetAlpha() > 0.5 or picked.label:GetAlpha() == 0,
				("%s: the picked section's name gold (%.2f %.2f %.2f)"):format(name, cr, cg, cb))
		end
		-- (Each dot as its section's settings of yours say: the same answer worked out here.)
		local wrong = {}
		for _, tab in ipairs(looks) do
			if tab.dot and tab.Changed then
				local ok, mine = pcall(tab.Changed)
				if (ok and mine and true or false) ~= tab.dot:IsShown() then wrong[#wrong + 1] = tostring(tab:GetText()) end
			end
		end
		r:Verdict(#wrong == 0, ("%s: each section's dot as its changes say (%s)"):format(name, #wrong > 0 and ("wrong: " .. table.concat(wrong, ", ")) or "all right"))
	end
	-- The stage.
	r:Verdict(preview.lookDStage and preview.themeSliceCorner == 14, ("%s: the stage rounded (corner %s)"):format(name, tostring(preview.themeSliceCorner)))
	r:Verdict(not (preview.softEdgeFrame and preview.softEdgeFrame:IsVisible()), name .. ": no square line round the stage")
	local pl, pb, pr = box(preview)
	-- (Any Guides button on the stage, the shared one or Layout's own: run q38f0's Layout shot had its
	-- own alone over the Preview list at the left, and this check read only the shared one.)
	local guidesButton
	local function Find(f, depth)
		if guidesButton or depth > 6 then return end
		for _, kid in ipairs({ f:GetChildren() }) do
			if kid:IsVisible() and kid.GetText and kid:GetText() == ns.L["Guides"] then guidesButton = kid return end
			for _, region in ipairs({ kid:GetRegions() }) do
				if not guidesButton and region:IsVisible() and region.GetText and region:GetText() == ns.L["Guides"] then guidesButton = kid end
			end
			Find(kid, depth + 1)
		end
	end
	-- (The stage itself where a tab sets no lookPreview (Quick, Auras, Layout): run q9153 found none there.)
	Find(holder or preview, 0)
	r:Verdict(guidesButton ~= nil, ("%s: a Guides button on the stage"):format(name))
	if guidesButton then
		local bl, bb, br = box(guidesButton)
		r:Verdict(br <= pr - 2 and br >= pr - 20 and bb >= pb and bb <= pb + 14,
			("%s: Guides at the stage's bottom right (%d..%d, stage %d..%d, bottom %d of %d)"):format(name, n(bl), n(br), n(pl), n(pr), n(bb), n(pb)))
	end
	r:Log(("%s: guides %s"):format(name, ns.plateGuidesOn and "on" or "off"))
	-- (Guides a chip as the switches beside it, on their line: a square button by round ones, the user's
	-- shot 2026-12-11.)
	if guidesButton then
		local _, gb, _, gt = box(guidesButton)
		local chip1 = preview.lookDChips and preview.lookDChips[1]
		local cb, ct
		if chip1 and chip1:IsVisible() then
			local _, b1, _, t1 = box(chip1) -- (not "x and box()": an and keeps only its first value)
			cb, ct = b1, t1
		end
		r:Verdict(guidesButton.isChip and (not cb or (math.abs(gb - cb) <= 1 and math.abs(gt - ct) <= 1)),
			("%s: Guides a chip on the switches' line (chip %s, %d..%d, switches %s..%s)"):format(name, tostring(guidesButton.isChip),
				n(gb), n(gt), tostring(cb and n(cb)), tostring(ct and n(ct))))
	end
	-- The quick chips.
	local ids = ns.LOOK_D_CHIPS and ns.LOOK_D_CHIPS[frameId]
	local chips = preview.lookDChips
	if ids then
		local shown, wanted = {}, 0
		for _, id in ipairs(ids) do if not ns.PlateQuickShown or ns.PlateQuickShown(id) then wanted = wanted + 1 end end
		for _, chip in ipairs(chips or {}) do
			if chip:IsVisible() then
				shown[#shown + 1] = chip
				local cl, cb, cr, ct = box(chip)
				r:Verdict(cl >= pl and cr <= pr and cb >= pb and ct <= pb + 36,
					("%s: chip %s in the stage's bottom band"):format(name, chip.id))
				local drop = holder and holder.unitDropdown
				local hits = r:Overlaps(chip, preview, { chip.text })
				r:Verdict(#hits == 0, ("%s: chip %s over nothing (%s)"):format(name, chip.id, table.concat(hits, ", ")))
				if drop and drop:IsVisible() then
					local _, _, dr = box(drop)
					r:Verdict(cl >= dr, ("%s: chip %s right of the Preview list"):format(name, chip.id))
				end
				r:Verdict(not chip.text:IsTruncated(), ("%s: chip %s's name whole"):format(name, chip.id))
			end
		end
		r:Log(("%s: %d of %d chips this client shows fit the band"):format(name, #shown, wanted))
		r:Verdict(#shown >= 1 or wanted == 0, ("%s: its quick switches on the stage (%d)"):format(name, #shown))
		-- (One clicked: its switch flips as the Quick tab's would, the chip with it; clicked again: back.)
		local chip = shown[#shown]
		if chip then
			local before = ns.PlateQuickState(chip.id)
			chip:Click()
			r:Sleep(0.3)
			local after = ns.PlateQuickState(chip.id)
			r:Verdict(after ~= before and chip.on == (after == "on"),
				("%s: chip %s clicked: %s -> %s, lit %s"):format(name, chip.id, tostring(before), tostring(after), tostring(chip.on)))
			r:Shot(name .. " chip " .. chip.id .. " flipped", { behind = SettingsPanel })
			chip:Click()
			r:Sleep(0.3)
			r:Verdict(ns.PlateQuickState(chip.id) == before, ("%s: chip %s clicked again: back to %s (%s)"):format(name, chip.id,
				tostring(before), tostring(ns.PlateQuickState(chip.id))))
		end
	else
		r:Verdict(not (chips and #chips > 0), ("%s: no quick chips (none of its own)"):format(name))
	end
	-- The part tabs joined to the settings card.
	local card = host.box
	local _, _, _, xt = box(card)
	local pickedCard
	for _, each in ipairs(host.body.cards or {}) do
		if each:IsVisible() then
			local _, kb = box(each)
			if each.picked then
				pickedCard = each
				r:Verdict(kb < xt - 4 and each.top:IsVisible() and each.patch:IsVisible(),
					("%s: tab %s picked, reaching into the card (bottom %d, card top %d), its gold line on"):format(name, tostring(each.partId), n(kb), n(xt)))
			else
				r:Verdict(math.abs(kb - xt) <= 2 and not each.top:IsVisible(),
					("%s: tab %s ending on the card's top edge (bottom %d, card top %d)"):format(name, tostring(each.partId), n(kb), n(xt)))
			end
		end
	end
	-- (Square bottoms on the tabs behind, the card's corners squared under the first and last: the user's crops
	-- 2026-12-11, dark notches on the line and a gap in the card's side under the picked first tab.)
	do
		local shownTabs, bad = {}, {}
		for _, each in ipairs(host.body.cards or {}) do if each:IsVisible() then shownTabs[#shownTabs + 1] = each end end
		for k, each in ipairs(shownTabs) do
			-- (2026-12-16: a tab behind clipped, its box run past its bottom and cut off by the row's clip; the
			-- picked one out of it, its box as tall as it is.)
			local clip = host.body.cardClip
			local sb, cb = each.shape and each.shape:GetBottom(), each:GetBottom()
			if not (clip and each:GetParent() == clip and each.shape and sb and cb and sb < cb - 10
					and (each.picked or each.gapCover:IsVisible())) then
				bad[#bad + 1] = tostring(each.partId) .. " round"
			end
			-- (The picked one's fill patch 1 in from each side, so its side lines run down to the card's line;
			-- the user's crop 2026-12-16, its edge ended ~2 px above it. The legs on the edge, not 1 in: a
			-- line 2 thick beside the tab's own side.)
			if each.picked then
				local pl, pr, el, er = each.patch:GetLeft(), each.patch:GetRight(), each:GetLeft(), each:GetRight()
				if not (pl and el and pl > el + 0.2 and pr < er - 0.2) then bad[#bad + 1] = tostring(each.partId) .. " patch over sides" end
			end
			if each.leg and each.leg:IsVisible() then
				-- (on the settings card's own side column, as anchored to it)
				local e = k == 1 and card:GetLeft() or card:GetRight()
				local got = k == 1 and each.leg:GetLeft() or each.leg:GetRight()
				if not (got and e and math.abs(got - e) <= 0.3) then bad[#bad + 1] = tostring(each.partId) .. " leg off the edge" end
			end
			local edgeTab = k == 1 or k == #shownTabs
			if edgeTab ~= (each.leg and each.leg:IsVisible() or false) then bad[#bad + 1] = tostring(each.partId) .. " corner" end
			-- (behind, on the card's side: the card's top line carried to its corner; run qdbd2's enlarged shot)
			if edgeTab and not each.picked and not (each.legLine and each.legLine:IsVisible()) then
				bad[#bad + 1] = tostring(each.partId) .. " top line"
			end
		end
		r:Verdict(#bad == 0, ("%s: tabs square at the card (%s)"):format(name, #bad > 0 and table.concat(bad, ", ") or "all"))
		-- (The junction in screen pixels, so a 1 px step between a tab's side and the card's is a number, not a
		-- crop read by eye: left/right of the settings card, each tab and the first/last leg, and the
		-- difference to the card's edge. Post-mortem 2026-12-16, seven runs on 1-3 px.)
		do
			local physH = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize())
			local ui = UIParent
			local perEff = physH and ui and (physH / (ui:GetHeight() * ui:GetEffectiveScale())) or nil
			local function px(frame, v) return v and perEff and (v * frame:GetEffectiveScale() * perEff) or nil end
			local function f(v) return v and ("%.1f"):format(v) or "?" end
			local bl, br = px(card, card:GetLeft()), px(card, card:GetRight())
			local parts = { ("card %s..%s"):format(f(bl), f(br)) }
			for _, each in ipairs(host.body.cards or {}) do
				if each:IsVisible() then
					local tl, tr = px(each, each:GetLeft()), px(each, each:GetRight())
					local s = ("%s %s..%s"):format(tostring(each.partId), f(tl), f(tr))
					if each.leg and each.leg:IsVisible() then
						local ll, lr = px(each.leg, each.leg:GetLeft()), px(each.leg, each.leg:GetRight())
						s = s .. (" leg %s..%s"):format(f(ll), f(lr))
						local edge = each == host.body.cards[1] and tl and bl and (tl - bl) or (tr and br and (tr - br))
						s = s .. (" tab-card %s"):format(f(edge))
					end
					parts[#parts + 1] = s
				end
			end
			r:Log(("%s: junction px (card, tabs, legs): %s"):format(name, table.concat(parts, " | ")))
			-- (The art's edge band, in screen pixels: the Round art's line lies from texel 1.5 to 6 of the 32 a corner
			-- covers, so its columns are the frame's side + 1.5t .. 6t, t = corner / 32 units. The first and last
			-- tab's shape against the box's, on their outer side: one column, any UI scale; 2026-12-16.)
			local function band(frame, corner, left)
				local t = corner / 32
				local edge = px(frame, left and frame:GetLeft() or frame:GetRight())
				local u = px(frame, 1)
				if not (edge and u) then return nil end
				if left then return edge + 1.5 * t * u, edge + 6 * t * u end
				return edge - 6 * t * u, edge - 1.5 * t * u
			end
			local steps, cols, shown = {}, {}, {}
			for _, each in ipairs(host.body.cards or {}) do if each:IsVisible() then shown[#shown + 1] = each end end
			for k, each in ipairs(shown) do
				if (k == 1 or k == #shown) and each.shape then
					local left = k == 1
					local t0, t1 = band(each.shape, 10, left)
					local b0, b1 = band(card, 10, left)
					steps[#steps + 1] = ("%s %s tab %s..%s box %s..%s"):format(tostring(each.partId), left and "L" or "R", f(t0), f(t1), f(b0), f(b1))
					if not (t0 and b0 and math.abs(t0 - b0) < 0.05 and math.abs(t1 - b1) < 0.05) then cols[#cols + 1] = tostring(each.partId) .. " " .. (left and "L" or "R") end
				end
			end
			r:Log(("%s: edge band px: %s"):format(name, table.concat(steps, " | ")))
			r:Verdict(#cols == 0, ("%s: tab edge and card edge in the same pixel columns (%s)"):format(name, #cols > 0 and table.concat(cols, ", ") or "first and last"))
		end
	end
	-- (A heading named as the picked tab: gone.)
	if pickedCard then
		local twice = false
		for _, head in pairs(host.body.heads or {}) do
			if head:IsVisible() and head.text and head.text:GetText() == pickedCard.name:GetText() then twice = true end
		end
		r:Verdict(not twice, ("%s: no heading named %s under its tab"):format(name, tostring(pickedCard.name:GetText())))
	end
	-- (Hovering a tab whose part has a spot on the stage lights it there, its name over it; leaving, not.)
	local lit
	for _, each in ipairs(host.body.cards or {}) do
		local spot = each:IsVisible() and host.spots and each.part and host.spots[each.part]
		if spot and spot:IsShown() and not lit then
			lit = each
			each:GetScript("OnEnter")(each)
			local on = spot.name:GetText()
			r:Shot(name .. " hovering tab " .. tostring(each.partId), { behind = SettingsPanel })
			each:GetScript("OnLeave")(each)
			local off = spot.name:GetText()
			r:Verdict(on == each.part.label and (off == nil or off == ""),
				("%s: hovering tab %s lights its part on the stage (%q, then %q)"):format(name, tostring(each.partId), tostring(on), tostring(off)))
		end
	end
	if not lit then r:Log(name .. ": no tab with a spot on the stage to hover") end
	-- (The Layout tab's click layer on every Nameplate tab's stage, the user 2026-12-16: a box over each
	-- part that's up, none over one that isn't, a click opening that part's tab; Layout's own are the same
	-- layer (PlateStagePicker.lua). Counted and clicked once per tab.)
	local stageBoxes, clicked = 0, nil
	for part, spot in pairs(host.spots or {}) do
		if spot:IsShown() then
			stageBoxes = stageBoxes + 1
			clicked = clicked or { part = part, spot = spot }
		end
	end
	r:Log(("%s: %d click boxes on the stage"):format(name, stageBoxes))
	-- (One plate size on every Nameplate tab, Layout's, the user 2026-12-16: "i thought i said i wanted the layout
	-- previewer to be the standard". Each tab's plate scale against Layout's, drawn the same way.)
	local stage = host.preview and (host.preview.lookPreview or host.preview.plateStage)
	local lay = ns.plateLayoutPage and ns.plateLayoutPage.holder
	if stage and stage.gameScale and lay and lay.gameScale and stage ~= lay then
		r:Verdict(math.abs(stage.gameScale - lay.gameScale) <= 0.05,
			("%s: its plate the size of Layout's (scale %.2f, Layout's %.2f)"):format(name, stage.gameScale, lay.gameScale))
	end
	if clicked and host.preview and (host.preview.lookPreview or host.preview.plateStage) then
		local was = host.partId
		clicked.spot:GetScript("OnClick")(clicked.spot)
		r:Verdict(host.partId == clicked.part.id, ("%s: a click on the stage's %s box opens its tab (%s)"):format(name,
			tostring(clicked.part.id), tostring(host.partId)))
		if was and was ~= host.partId then host:Pick(was) end -- (put back: the checks after read the tab picked)
	end
	-- (The user's shot 2026-12-11: the tabs, the settings card and the stage each started and ended at their
	-- own x. The card's sides the stage's; the first tab's left the card's, the last's right.)
	local kl, _, kr = box(card)
	local first, last
	for _, each in ipairs(host.body.cards or {}) do
		if each:IsVisible() then first = first or each last = each end
	end
	if first and kl and pl then
		local fl = box(first)
		local _, _, lr = box(last)
		r:Verdict(math.abs(kl - pl) <= 2 and math.abs(kr - pr) <= 2 and math.abs(fl - kl) <= 1 and math.abs(lr - kr) <= 1,
			("%s: tabs, card and stage on one pair of edges (stage %d..%d, card %d..%d, tabs %d..%d)"):format(name,
				n(pl), n(pr), n(kl), n(kr), n(fl), n(lr)))
	end
	-- (The rows inside the card's margin: Layout's "Layout for" sat on its left edge once the card took the
	-- stage's, run q2abf's shot.)
	if kl then
		-- (In the card's own units: box() is left * the frame's effective scale, screen units; 14 read 9 (run
		-- qdcc0), and over UIParent's scale still 9 (run qdbd2): its own effective scale undoes it.)
		local s = card:GetEffectiveScale()
		local tight = {}
		for _, row in ipairs(host.body.shownRows or {}) do
			if row:IsVisible() then
				local rl = box(row)
				if rl and (rl - kl) / s < 10 then tight[#tight + 1] = ("%s %d"):format(tostring(row.prop and row.prop.label), n((rl - kl) / s)) end
			end
		end
		local top = host.body.pickRow
		if top and top:IsVisible() then
			local tl, _, _, tt = box(top)
			if tl and (tl - kl) / s < 10 then tight[#tight + 1] = ("pickers %d"):format(n((tl - kl) / s)) end
			-- (and under the card's top edge, Layout's (no tabs): its list ran along it)
			local _, _, _, kt = box(card)
			r:Verdict(not tt or (kt - tt) / s >= 6, ("%s: the pickers under the card's top edge (%d)"):format(name, n(tt and (kt - tt) / s)))
		end
		r:Verdict(#tight == 0, ("%s: every row 10+ inside the card's left edge, in its units (%s)"):format(name,
			#tight > 0 and table.concat(tight, ", ") or "all"))
		-- (The "why it isn't showing" line inside the card's right edge: made at the full width, the body
		-- moved in by Inset left it running past the card on Layout, release audit v2.1.52.)
		local st = host.body.status
		if st and st:IsVisible() then
			local _, _, sr = box(st)
			r:Verdict(sr and kr and sr <= kr + 1, ("%s: the status line inside the card's right edge (%d, card %d)"):format(name,
				n(sr), n(kr)))
		else
			r:Log(name .. ": no status line shown")
		end
	end
	-- (The picked part's box unlit while nothing points at it: on the cast bar it read as its frame.)
	-- (A spot or its tab under the real mouse is lit by design (pointing lights it): left out and logged. Run
	-- q3f34's Default had the Name tab in its hover look, the test hovering only Bar.)
	local litBox = {}
	local tabOf = {}
	for _, each in ipairs(host.body.cards or {}) do if each.part then tabOf[each.part] = each end end
	for part, spot in pairs(host.spots or {}) do
		if spot:IsShown() and spot.edge and select(4, spot.edge[1]:GetVertexColor()) > 0.05 then
			local tab = tabOf[part]
			if spot:IsMouseOver() or (tab and tab:IsVisible() and tab:IsMouseOver()) then
				r:Log(("%s: part %s lit, the mouse on it or its tab (left out)"):format(name, tostring(part.id)))
			else
				litBox[#litBox + 1] = tostring(part.id)
			end
		end
	end
	r:Verdict(#litBox == 0, ("%s: no part box lit on the stage while nothing's pointed at (%s)"):format(name,
		#litBox > 0 and table.concat(litBox, ", ") or "none"))
	-- (A part of colors alone: its colors as squares, the Colors card's empty line.)
	for _, each in ipairs(host.body.cards or {}) do
		if each:IsVisible() and each.partId == "colors" then
			local squares = 0
			for _, sq in ipairs(each.squares or {}) do if sq:IsVisible() then squares = squares + 1 end end
			-- (Squares only where there are no words: Default's Colors says "The game's · None", run qdf5b.)
			local words = each.sum:GetText()
			local wordless = words == nil or words == ""
			r:Verdict(wordless == (squares >= 1), ("%s: the Colors card shows its words or its colors (%d squares, line %q)"):format(name,
				squares, tostring(words)))
		end
	end
	-- (Probes, the cast bar's: what draws gold round the spell's icon, and the bar's light grey ground with
	-- the game's fill. Not known from the code; logged for the fix.)
	if frameId == "cast" then
		local copy = holder and holder.gamePlate and holder.gamePlate.gameCopy
		local bar = copy and copy.CastBarsContainer and copy.CastBarsContainer.castBar
		local icon = bar and bar.Icon
		if icon and icon:IsVisible() then
			local il, ib, ir, it = box(icon)
			r:Log(("%s: probe icon %d..%d x %d..%d"):format(name, n(il), n(ir), n(ib), n(it)))
			local function Near(f, depth)
				if depth > 3 then return end
				for _, region in ipairs({ f:GetRegions() }) do
					if region ~= icon and region:IsVisible() and region.GetTexture then
						local l, b, rr, t = box(region)
						if l and l <= il + 3 and rr >= ir - 3 and b <= ib + 3 and t >= it - 3 and rr - l <= (ir - il) + 16 then
							local cr, cg, cb, ca = region:GetVertexColor()
							r:Log(("%s: probe round the icon: %s %s atlas %s tex %s color %.2f %.2f %.2f %.2f, %d..%d x %d..%d"):format(name,
								tostring(region:GetDebugName()), region:GetDrawLayer(), tostring(region.GetAtlas and region:GetAtlas()),
								tostring(region:GetTexture()), cr, cg, cb, ca, n(l), n(rr), n(b), n(t)))
						end
					end
				end
				for _, kid in ipairs({ f:GetChildren() }) do if kid:IsVisible() then Near(kid, depth + 1) end end
			end
			Near(bar, 0)
			if preview:GetParent() then Near(holder, 2) end
		end
		local ground = bar and bar.Background
		if ground then
			local cr, cg, cb, ca = ground:GetVertexColor()
			r:Log(("%s: probe cast ground shown %s atlas %s tex %s color %.2f %.2f %.2f %.2f"):format(name, tostring(ground:IsVisible()),
				tostring(ground.GetAtlas and ground:GetAtlas()), tostring(ground:GetTexture()), cr, cg, cb, ca))
		end
		r:Shot(name .. " cast bar, nothing pointed at", { behind = SettingsPanel })
	end
end

-- A preview still while nothing changes (the user 2026-11-25: "the preview shakes"): its height,
-- its top and its plate's place sampled 15 times a tenth of a second apart. (lookc's; mockplates
-- keeps its own copy.)
local function Steady(r, label, frame, plateOf)
	if not frame then return end
	local seen = { h = {}, t = {}, px = {}, py = {} }
	for _ = 1, 15 do
		local okH, h = pcall(frame.GetHeight, frame)
		local okT, t = pcall(frame.GetTop, frame)
		if okH and h then seen.h[#seen.h + 1] = h end
		if okT and t then seen.t[#seen.t + 1] = t end
		local plate = plateOf and plateOf()
		if plate then
			local okP, l, b = pcall(function() return plate:GetLeft(), plate:GetBottom() end)
			if okP and l then seen.px[#seen.px + 1] = l * plate:GetEffectiveScale() end
			if okP and b then seen.py[#seen.py + 1] = b * plate:GetEffectiveScale() end
		end
		r:Sleep(0.1)
	end
	local words, still = {}, true
	for _, k in ipairs({ "h", "t", "px", "py" }) do
		local lo, hi = math.huge, -math.huge
		for _, v in ipairs(seen[k]) do lo, hi = math.min(lo, v), math.max(hi, v) end
		if #seen[k] > 0 then
			words[#words + 1] = ("%s %.1f-%.1f"):format(k, lo, hi)
			if hi - lo > 0.5 then still = false end
		end
	end
	r:Verdict(still, label .. ": the preview holds still (" .. table.concat(words, ", ") .. ")")
end

-- A sticky preview held as you scroll (StylePages.lua's PinSpot, 2026-12-11:
-- since the path bar, 2026-12-05, no Style page held at all, 44 px over the
-- page): held, at a size you can see (0.3 or more), its card right under the
-- hub's top line inside the page's view, the preview inside its card, no
-- page frame drawn over the card, and the page's room left at the card's
-- height (the rows under it start at its bottom edge). Shared with Heal
-- Vision's hvpreview scroll step (Dev/HealAurasTest.lua).
function ns.DevPinHeld(r, preview, label)
	local pin = preview and preview.pin
	if not pin then return r:Fail(label .. ": no sticky pin on its preview") end
	r:Verdict(pin.target == true and pin.on == true and pin.t == 1, ("%s: held (target %s, on %s, t %s)"):format(label,
		tostring(pin.target), tostring(pin.on), tostring(pin.t)))
	if not pin.on then return end
	local scale, _, _, over, lift = ns.StylePinSpot(preview)
	r:Verdict(scale and scale >= 0.3 and math.abs(preview:GetScale() - scale) < 0.01,
		("%s: at %.2f (0.3 or more), its scale %.2f, %s"):format(label, scale or -1, preview:GetScale(),
		over and (("over the page's view, lifted %.0f over the path line"):format(lift or 0)) or "in the hub's corner"))
	local function Box(f)
		local s, l, b, w, h = f:GetEffectiveScale(), f:GetRect()
		if not (l and w) then return end
		return l * s, (l + w) * s, b * s, (b + h) * s
	end
	local bl, br, bb, bt = Box(pin.band)
	local vl, vr, vb, vt = Box(pin.scroll)
	local pl, pr, pb, pt = Box(preview)
	if not (bl and vl and pl) then return r:Fail(label .. ": no rect for the card, view or preview") end
	r:Verdict(pin.band:IsVisible() and pin.band:GetAlpha() > 0.99, label .. ": its card shown")
	if over then
		-- (Lifted: its top over the path line, by the lift the spot says, 2026-12-23; else at the view's top.)
		local _, _, _, ht = Box(pin.hub)
		local want = vt + (lift or 0) * pin.band:GetEffectiveScale()
		r:Verdict(math.abs(bt - want) <= 1 and bl >= vl - 1 and br <= vr + 1 and bb >= vb
				and (not (lift and lift > 0) or (ht and bt <= ht + 1)),
			("%s: its card %s, inside the view's sides (card %d-%d x %d-%d, view %d-%d x %d-%d, hub top %s)"):format(label,
			(lift or 0) > 0 and "over the path line" or "at the view's top", bl, br, bb, bt, vl, vr, vb, vt, tostring(ht)))
		-- (Not over the path line's switch, search or menu buttons.)
		local bar = pin.hub.pageBar
		if bar and (lift or 0) > 0 then
			local hit = {}
			for name, each in pairs({ switch = bar.switch, load = bar.load, find = bar.find, more = bar.more }) do
				local l2, r2, b2, t2 = Box(each)
				if l2 and each:IsShown() and math.min(r2, br) - math.max(l2, bl) > 1 and math.min(t2, bt) - math.max(b2, bb) > 1 then
					hit[#hit + 1] = name
				end
			end
			r:Verdict(#hit == 0, ("%s: no path line control under its card (%s)"):format(label,
				#hit > 0 and table.concat(hit, ", ") or "none"))
		end
	end
	r:Verdict(pl >= bl - 1 and pr <= br + 1 and pb >= bb - 1 and pt <= bt + 1,
		("%s: the preview inside its card (%d-%d x %d-%d in %d-%d x %d-%d)"):format(label, pl, pr, pb, pt, bl, br, bb, bt))
	-- (Nothing on the page drawn over the card: every shown frame crossing it
	-- lower, or in a lower strata.)
	local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6,
		FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
	local bandStrata, bandLevel = STRATA[pin.band:GetFrameStrata()] or 3, pin.band:GetFrameLevel()
	local above, checked = {}, 0
	local function Walk(f, depth)
		if depth > 30 or not f:IsVisible() then return end
		local l, rr, b, t = Box(f)
		if l and math.min(rr, br) - math.max(l, bl) > 2 and math.min(t, bt) - math.max(b, bb) > 2 then
			checked = checked + 1
			local st = STRATA[f:GetFrameStrata()] or 3
			if st > bandStrata or (st == bandStrata and f:GetFrameLevel() >= bandLevel) then
				if #above < 5 then
					above[#above + 1] = ("%s %s level %d"):format(f:GetObjectType(), tostring(f:GetName()), f:GetFrameLevel())
				end
			end
		end
		for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth + 1) end
	end
	local child = pin.scroll:GetScrollChild()
	if child then pcall(Walk, child, 0) end
	r:Verdict(#above == 0, ("%s: no page frame over its card (%d crossing it, card level %d): %s"):format(label,
		checked, bandLevel, #above > 0 and table.concat(above, "; ") or "none"))
	local spot = preview.stackSpot
	if over and spot and not spot.keepRoom then
		local card = pin.band:GetHeight() - (lift or 0)
		r:Verdict(math.abs(spot:GetHeight() - card) <= 1,
			("%s: its room on the page the card's height under the view's top (%.0f, card %.0f, lifted %.0f): the rows start at its bottom"):format(label,
			spot:GetHeight(), card, lift or 0))
	end
end

-- Waits (up to 3 s) till no sticky preview is still on its way (StylePages.lua's
-- ns.StickyPreviewMoving), then a frame more. Run qa33f: Personal Style's
-- was at t 0.51 after a fixed 0.4 s wait (a heavy page, slow frames), a
-- FAIL; it was back a moment later.
function ns.DevPinSettled(r)
	r:Sleep(0.1)
	for _ = 1, 30 do
		if not (ns.StickyPreviewMoving and ns.StickyPreviewMoving()) then break end
		r:Sleep(0.1)
	end
	r:Sleep(0.05)
end

-- Back on its page once scrolled to the top again: not held, full size, in its
-- spot, and the page as long as before (range: its scroll range before it was
-- held). Run q7773 (2026-12-11): Unit Style's 149 came back 2090, the room
-- closed twice over (the preview's OnSizeChanged and Place disagreeing).
function ns.DevPinBack(r, preview, label, range)
	local pin, spot = preview.pin, preview.stackSpot
	if range and pin then
		local now = pin.scroll:GetVerticalScrollRange() or 0
		-- (1 px at most: run q7102 lost 1-3 px a hold on most pages, a drift, fixed
		-- in StylePages.lua's SetRoom; shown to two decimals so a part-pixel shows.)
		r:Verdict(math.abs(now - range) <= 1, ("%s: the page as long as before (scroll range %.2f, %.2f before)"):format(
			label, now, range))
	end
	-- (Its home, or the tab frame it was adopted onto (pin.back, StylePages.lua's Lift): Name Style's
	-- Look tab, run q4b75 2026-12-22: top 0.0 off its spot, its parent not the page.)
	r:Verdict(pin and not pin.on and preview:GetScale() == 1 and spot
		and (preview:GetParent() == pin.home or preview:GetParent() == pin.back)
		and math.abs((preview:GetTop() or 0) - (spot:GetTop() or 0)) <= 1,
		("%s: back on its page (on %s, scale %.2f, on its home %s, top %s off its spot's)"):format(label, tostring(pin and pin.on),
		preview:GetScale(), tostring(pin and preview:GetParent() == pin.home),
		(preview:GetTop() and spot and spot:GetTop()) and ("%.1f"):format(preview:GetTop() - spot:GetTop()) or "?"))
end

ns.TestKit.Define({
	name = "stylestudio",
	key = "styleStudioTest",
	title = "Style Studio",
	about = "the Style Studio window on every frame: parts, Undo, Reset, a look, Find; hands off",
	settings = TOUCHED,
	gamepad = false,
	context = function()
		local n = ns.Studio and #ns.Studio.Ordered() or 0
		return ("style studio: %d frames, Enable Style %s"):format(n, tostring(ns.db and ns.db.styleGeneral))
	end,
	steps = {
		-- (The look review after the revert to the old look, the user 2026-11-25: every Style
		-- page as a player opens it, one shot each. The Studio window has no links now.)
		-- (Every page's preview held at its top as you scroll: ns.StylePopout was dropped
		-- from 15 pages with the editor and put back, the user 2026-11-25, "the preivewer
		-- doesnt minimize when scrolling".)
		{ key = "sticky", title = "every page's preview held at the top as you scroll", handsOff = true,
			run = function(r)
			local Studio = ns.Studio
			-- (Each Style hub group one unbroken run of icons: Range Hint Style's Info icon
			-- among Combat's split Combat in two bands drawn over each other, 2026-11-25.)
			local done, last = {}, nil
			for _, icon in ipairs(ns.HubIcons and ns.HubIcons("Style") or {}) do
				local group = icon.band .. "/" .. tostring(icon.sub)
				if group ~= last then
					r:Verdict(not done[group], ("hub group %s in one run (%s)"):format(group, icon.name))
					done[group], last = true, group
				end
			end
			r:Set("styleGeneral", true)
			r:Set("stylePreviewOut", nil)
			r:Set("stylePreviewFolded", nil)
			local seen, shot = {}, false
			for _, f in ipairs(Studio.Ordered()) do
				local page = f.page
				if not page and f.pages then for id in pairs(f.pages) do page = page or id end end
				if page and not seen[page] then
					seen[page] = true
					r:Probe("open " .. page, ns.OpenOptions, page)
					r:Sleep(0.3)
					-- (A shown preview with no pin is a FAIL, not "none showing": run
					-- q7377 passed while Nameplate Quick/Auras/Layout/Cast Bar showed
					-- previews with no pin, the "Nameplates style redesign" session's
					-- qe06e, 2026-12-11. Popped out: none expected.)
					local preview, unpinned
					for _, each in ipairs(ns.STYLE_PREVIEWS or {}) do
						if each:IsVisible() then
							if each.pin then preview = each else unpinned = each end
						end
					end
					if unpinned and not preview and ns.StylePreviewDebug() ~= unpinned then
						r:Fail(("%s: a preview shows but has no sticky pin (stackSpot %s, in a scroll view %s)"):format(page,
							tostring(unpinned.stackSpot ~= nil), tostring(unpinned.stackSpot and unpinned.stackSpot:GetParent()
							and unpinned.stackSpot:GetParent():GetObjectType())))
					elseif not preview then
						r:Log(page .. ": no preview showing (its page off, or none)")
					else
						local scroll = preview.pin.scroll
						local range = scroll:GetVerticalScrollRange() or 0
						scroll:SetVerticalScroll(math.min(range, 400))
						ns.DevPinSettled(r)
						-- (Held where it fits, 2026-12-11: under the hub's top line, over
						-- the page's view; ns.DevPinHeld checks where and how big. Held
						-- exactly when its spot's gone past the view's top: run qa33f,
						-- Nameplate Auras scrolled 61, its spot still in view, read as a
						-- FAIL by the old "scrolls 60 or more" guess.)
						local spotTop, viewTop = preview.stackSpot:GetTop(), scroll:GetTop()
						local past = spotTop and viewTop and spotTop > viewTop + 1
						if not past then
							r:Verdict(not preview.pin.on, ("%s: scrolls %d, its spot still in view (%s over its top): not held (on %s)")
								:format(page, range, spotTop and viewTop and ("%.0f"):format(spotTop - viewTop) or "?",
								tostring(preview.pin.on)))
						else
							ns.DevPinHeld(r, preview, ("%s (scrolled %d of %d)"):format(page, math.min(range, 400), range))
							if not shot then r:Shot(page .. " scrolled", { behind = SettingsPanel }) shot = true end
						end
						scroll:SetVerticalScroll(0)
						ns.DevPinSettled(r)
						if past then ns.DevPinBack(r, preview, page, range) end
					end
				end
			end
		end },
		-- (Papyrus 2026-12-19: Range Look Style with another look picked hides its
		-- preview but not its spot; scrolled, an empty dark card and a "Preview"
		-- bar were held. Nothing may be held for a preview that isn't shown.)
		{ key = "stickyhidden", title = "no card held for a preview its page hides (Range Look Style, another look)",
			handsOff = true, run = function(r)
			r:Set("styleGeneral", true)
			r:Set("stylePreviewOut", nil)
			-- (The page's body is made as it first opens (lazy pages): open it before asking for its picker.)
			r:Probe("open Range Hint Style", ns.OpenOptions, "Range Hint Style")
			-- (Waited for, up to 3 s: run q05e3 found it nil 0.5 s after the open, run qfd4a had it.)
			for _ = 1, 30 do
				if ns.rangeLookPick and ns.rangeHintStylePreview then break end
				r:Sleep(0.1)
			end
			r:Sleep(0.3)
			local look = ns.RANGE_LOOK_FRAMES and next(ns.RANGE_LOOK_FRAMES)
			if not (look and ns.rangeLookPick) then
				return r:Fail(("Range Look Style's look picker isn't built after opening it (look %s, picker %s)")
					:format(tostring(look), tostring(ns.rangeLookPick)))
			end
			for _, folded in ipairs({ false, true }) do
				r:Set("stylePreviewFolded", folded or nil)
				r:Probe("open Range Hint Style", ns.OpenOptions, "Range Hint Style")
				r:Sleep(0.3)
				local preview = ns.rangeHintStylePreview
				local pin = preview and preview.pin
				if not pin then return r:Fail("Range Look Style's preview has no sticky pin") end
				ns.rangeLookPick(look)
				r:Sleep(0.2)
				pin.scroll:SetVerticalScroll(math.min(pin.scroll:GetVerticalScrollRange() or 0, 400))
				ns.DevPinSettled(r)
				-- (The precondition: the page scrolled past the hidden preview's spot, where the old
				-- code held the card. Else a pass proves nothing.)
				local spotTop, viewTop = preview.stackSpot:GetTop(), pin.scroll:GetTop()
				local over = spotTop and viewTop and spotTop - viewTop or -1
				r:Verdict(over > 0, ("%s (%s): scrolled %.0f of %.0f, the hidden preview's spot %.0f above the view's top")
					:format(look, folded and "folded" or "unfolded", pin.scroll:GetVerticalScroll(),
					pin.scroll:GetVerticalScrollRange() or 0, over))
				r:Verdict(not preview:IsShown() and not pin.on and not pin.target and not pin.band:IsShown(),
					("%s (%s): nothing held for the hidden preview (on %s, target %s, card shown %s)"):format(look,
					folded and "folded" or "unfolded", tostring(pin.on), tostring(pin.target), tostring(pin.band:IsShown())))
				pin.scroll:SetVerticalScroll(0)
				ns.rangeLookPick("spell")
			end
			r:Set("stylePreviewFolded", nil)
		end },
		{ key = "pages", title = "every Style page opens, one shot each", handsOff = true, run = function(r)
			local Studio = ns.Studio
			r:Set("styleGeneral", true)
			local seen = {}
			for _, f in ipairs(Studio.Ordered()) do
				local page = f.page
				if not page and f.pages then for id in pairs(f.pages) do page = page or id end end
				if page and not seen[page] then
					seen[page] = true
					local ok, err = r:Probe("open " .. page, ns.OpenOptions, page)
					r:Verdict(ok, ("%s: page opened%s"):format(page, ok and "" or (" - " .. tostring(err))))
					r:Sleep(0.3)
					r:Shot(page)
				end
			end
		end },
		-- (Unit Frames > Cast Bars' preview, the user 2026-11-25: the target's frame ran into
		-- the boss's, then bars sat on auras; now the target's alone, its bar where the game
		-- hangs it. Each look: every drawn part inside, the bar clear of its buffs.)
		{ key = "castpreview", title = "Cast Bars' preview: the target's alone, nothing on anything",
			handsOff = true, run = function(r)
			r:Set("styleGeneral", true)
			r:Set("unitCastStyle", true)
			local ok, err = r:Probe("open Unit Cast Style", ns.OpenOptions, "Unit Cast Style")
			r:Verdict(ok, "Cast Bars page opened" .. (ok and "" or (" - " .. tostring(err))))
			r:Sleep(0.5)
			local preview = ns.castPreviews and ns.castPreviews["Unit Cast Style"]
			r:Verdict(preview and preview:IsVisible(), "its preview on screen")
			if not (preview and preview:IsVisible()) then return end
			local function Box(f)
				local k = f:GetEffectiveScale()
				local left, right, top, bottom = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
				if not (left and right and top and bottom) then return nil end
				return left * k, right * k, top * k, bottom * k
			end
			local function Inside(a, b)
				local al, ar, at, ab = Box(a)
				local bl, br, bt, bb = Box(b)
				if not (al and bl) then return true end
				return al >= bl - 2 and ar <= br + 2 and at <= bt + 2 and ab >= bb - 2
			end
			local function Apart(a, b)
				local al, ar, at, ab = Box(a)
				local bl, br, bt, bb = Box(b)
				if not (al and bl) then return true end
				return ar <= bl + 1 or br <= al + 1 or ab >= bt - 1 or bb >= at - 1
			end
			local function Drawn(plate, bar)
				local unit = plate.unitFrame.unit
				local list = { bar, plate.unitFrame.tot, unit, unit.dragon }
				for _, aura in ipairs(unit.auras or {}) do list[#list + 1] = aura end
				local shown = {}
				for _, part in pairs(list) do
					if part and part:IsShown() and part:GetLeft() then shown[#shown + 1] = part end
				end
				return shown
			end
			for _, look in ipairs({ "game", "theme" }) do
				r:Set("ufStyle", look == "theme")
				r:Set("ufShape", look == "theme" and "circle" or "game")
				ns.RefreshUnitStyle()
				preview:Refresh()
				r:Sleep(0.6)
				local plates, samples = preview.plates, preview.samples
				local outside, over = {}, 0
				for i, plate in ipairs(plates) do
					for j, part in ipairs(Drawn(plate, samples[i])) do
						if not (Inside(part, plate) and Inside(part, preview)) then
							outside[#outside + 1] = ("sample %d part %d"):format(i, j)
						end
					end
				end
				if #plates == 2 then
					for _, a in ipairs(Drawn(plates[1], samples[1])) do
						for _, b in ipairs(Drawn(plates[2], samples[2])) do
							if not Apart(a, b) then over = over + 1 end
						end
					end
				end
				r:Verdict(#outside == 0, ("%s look: every drawn part inside its sample and the preview%s"):format(look,
					#outside == 0 and "" or (" - out: " .. table.concat(outside, ", "))))
				-- (The target's alone for now, user 2026-11-25.)
				r:Verdict(#plates == 1 and over == 0, ("%s look: the target's sample alone (%d)"):format(look, #plates))
				for i, plate in ipairs(plates) do
					local l, rr, t, b = Box(plate)
					if l then r:Log(("%s look: sample %d at %d..%d x %d..%d, scale %.2f"):format(look, i, l, rr, b, t,
						plate:GetScale())) end
				end
				-- (Inside each sample too: the target's cast bar off its buffs, the boss's
				-- off nothing but its own frame. Theme look 2026-11-25: Drain Life on Thrall.)
				local target = plates[1] and plates[1].unitFrame
				local onBuffs = 0
				for _, aura in ipairs(target and target.unit.auras or {}) do
					if aura:IsShown() and not Apart(aura, samples[1]) then onBuffs = onBuffs + 1 end
				end
				r:Verdict(onBuffs == 0, ("%s look: the target's cast bar clear of its buffs (%d on it)"):format(look, onBuffs))
				r:Verdict(not (target and target.tot and target.tot:IsShown()), look .. " look: the target with no target of target")
				local point, relative, relativePoint, x, y = samples[1]:GetPoint(1)
				r:Log(("%s look: target bar %s>%s %.1f,%.1f on %s"):format(look, tostring(point), tostring(relativePoint),
					x or 0, y or 0, relative == (target and target.unit) and "its frame" or "an aura or its bars"))
				r:Shot("Cast Bars preview, " .. look .. " look", { behind = preview })
			end
		end },
		-- (The editor's pages since the old pages came back, the user 2026-11-25: "i want the
		-- old pages back except for nameplates". Each opens with its editor, a part picked.
		-- Name Style left it 2026-11-30: its rows grid is back, the user's word.)
		-- (Name Style's rows grid back, the user 2026-11-30: "yes, bring back the old Names grid".
		-- The page with no editor, a row button for every NAME_ROWS row, each clear of the
		-- page's other controls, kinds with nothing of their own grey (they go by the row
		-- above), and both All names' and a kind's Look panel opening with their rows.)
		{ key = "names", title = "Name Style: the rows grid, each row's Look panel", handsOff = true,
			run = function(r)
			r:Set("styleGeneral", true)
			r:Set("plateNameStyle", true)
			r:Set("stylePreviewOut", nil)
			local open = ns.LookPanelOpen and ns.LookPanelOpen()
			if open then open:Hide() end
			r:Probe("open Name Style", ns.OpenOptions, "Name Style")
			r:Sleep(0.6)
			-- (The rows are on the Look tab (Forever): the page opens on the tab last used,
			-- Size after namesize (run qefd7 found no rows, its shot on Size).)
			if ns.nameStylePickTab then
				ns.nameStylePickTab(1)
				r:Sleep(0.4)
			end
			local canvas = ns.settingsCanvases and ns.settingsCanvases["Name Style"]
			if not canvas then return r:Fail("Name Style: no page made") end
			local editorUp = false
			for h in pairs(ns.StylePageHosts and ns.StylePageHosts() or {}) do
				if h:IsVisible() then editorUp = true end
			end
			r:Verdict(not editorUp, "Name Style: no Style editor on the page (the old rows grid)")
			local buttons = {}
			local function Walk(frame, depth)
				if depth > 25 then return end
				for _, child in ipairs({ frame:GetChildren() }) do
					if child.opensLook and child:IsVisible() then buttons[child.searchLabel or "?"] = child end
					Walk(child, depth + 1)
				end
			end
			Walk(canvas, 0)
			local count, missing = 0, {}
			for _, info in ipairs(ns.NAME_ROWS) do
				if buttons[info.label] then count = count + 1 else missing[#missing + 1] = info.label end
			end
			r:Verdict(#missing == 0, ("Name Style: a row button for each of the %d rows (%d; missing: %s)"):format(
				#ns.NAME_ROWS, count, #missing == 0 and "none" or table.concat(missing, ", ")))
			-- (Each row: words on its button, clear of everything else on the page; a kind
			-- with nothing of its own grey, naming the row it goes by.)
			local db = ns.GetDB()
			-- (Each row scrolled into view first, low in the window under the preview held
			-- at the top: run qc686 checked them unscrolled, all past the window's bottom.)
			local scroll = buttons[ns.NAME_ROWS[1].label]
			while scroll and not scroll.GetVerticalScrollRange do scroll = scroll:GetParent() end
			local function InView(button)
				if not (scroll and button:GetTop() and scroll:GetScrollChild()) then return end
				local below = scroll:GetScrollChild():GetTop() - button:GetTop()
				local at = below - (scroll:GetHeight() - 70)
				scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange() or 0, at)))
			end
			-- (The scroll length grew 700 -> 1186 as the rows were scrolled to, and the view
			-- jumped back 218 -> 50, run qdca6. A sweep top to bottom and back: each spot's
			-- range, the scroll child's height, the last row's bottom in it, the held preview,
			-- on this page and on Cast Bar Style (an old page with a held preview), to see
			-- what grows and whether the old pages do it too.)
			local function Sweep(page, sc)
				if not (sc and sc.GetVerticalScrollRange and sc:GetScrollChild()) then
					return r:Log(page .. ": no scroll frame found")
				end
				local child = sc:GetScrollChild()
				local last = page == "Name Style" and buttons[ns.NAME_ROWS[#ns.NAME_ROWS].label]
				local held
				for _, each in ipairs(ns.STYLE_PREVIEWS or {}) do if each:IsVisible() and each.pin then held = each end end
				local low, high = math.huge, 0
				local function Spot(y)
					sc:SetVerticalScroll(math.min(y, sc:GetVerticalScrollRange() or 0))
					r:Sleep(0.2)
					local range = sc:GetVerticalScrollRange() or 0
					low, high = math.min(low, range), math.max(high, range)
					local lastAt = last and last:GetBottom() and child:GetTop() - last:GetBottom()
					r:Log(("%s sweep: asked %d, at %.0f, range %.0f, view %.0f, child %.0f tall, last row ends %s, preview held %s"):format(
						page, y, sc:GetVerticalScroll(), range, sc:GetHeight(), child:GetHeight(),
						lastAt and ("%.0f"):format(lastAt) or "-", tostring(held and held.pin.target)))
				end
				for y = 0, 1400, 100 do Spot(y) end
				for y = 1400, 0, -200 do Spot(y) end
				r:Verdict(high - low <= 20, ("%s: scroll length stays put while scrolling (%.0f to %.0f)"):format(page, low, high))
				sc:SetVerticalScroll(0)
				r:Sleep(0.3)
			end
			if not r:Proven("stylestudio run qb028 (2026-11-30): Name Style's length steady at 700, Cast Bar Style's at 31") then
				Sweep("Name Style", scroll)
				r:Probe("open Cast Bar Style", ns.OpenOptions, "Cast Bar Style")
				r:Sleep(0.6)
				local otherScroll
				local function FindScroll(frame, depth)
					if otherScroll or not frame or depth > 6 then return end
					if frame.GetVerticalScrollRange and frame:GetScrollChild() then otherScroll = frame return end
					for _, kid in ipairs({ frame:GetChildren() }) do FindScroll(kid, depth + 1) end
				end
				FindScroll(ns.settingsCanvases and ns.settingsCanvases["Cast Bar Style"], 0)
				Sweep("Cast Bar Style", otherScroll)
			end
			r:Probe("open Name Style again", ns.OpenOptions, "Name Style")
			r:Sleep(0.6)
			if ns.nameStylePickTab then
				ns.nameStylePickTab(1)
				r:Sleep(0.4)
			end
			for _, info in ipairs(ns.NAME_ROWS) do
				local button = buttons[info.label]
				if button then
					-- (Twice: the scroll length changes as the held preview lifts, so one
					-- scroll can land short; run q8f85: 2 rows 20-26 px past the bottom.)
					-- (Until it's in the window: the page is 190 shorter once the preview is
					-- held at the top, run qb028's sweep (its length steady at 700), so a
					-- scroll worked out before the hold lands short.)
					for _ = 1, 4 do
						InView(button)
						r:Sleep(0.25)
						if not (scroll and button:GetBottom()) or button:GetBottom() >= scroll:GetBottom() + 4 then break end
					end
					r:Log(("row %s: scrolled %.0f of %.0f"):format(info.label, scroll and scroll:GetVerticalScroll() or -1,
						scroll and scroll:GetVerticalScrollRange() or -1))
					local text = button:GetText() or ""
					local hits = r:Overlaps(button, canvas)
					r:Verdict(text ~= "" and #hits == 0, ("row %s: button %q, covers %s"):format(info.label, text,
						#hits == 0 and "nothing" or table.concat(hits, ", ")))
					local own = false
					for _, key in ipairs(ns.NameRowKeys(info.key)) do
						local v = db[key]
						if v ~= nil and v ~= "inherit" then own = true end
					end
					if info.key ~= "all" and not own then
						local red = button:GetFontString():GetTextColor()
						r:Verdict(red < 0.7, ("row %s: nothing of its own, shown grey (%q)"):format(info.label, text))
					end
				end
			end
			local eighth = buttons[ns.NAME_ROWS[8] and ns.NAME_ROWS[8].label or ""]
			if eighth then
				InView(eighth)
				r:Sleep(0.25)
				InView(eighth)
			end
			r:Shot("Name Style rows grid", { behind = SettingsPanel })
			-- (All names' Look panel, then a kind's: each opens, shows its rows, closes.)
			local kind
			for _, info in ipairs(ns.NAME_ROWS) do
				if not kind and info.key ~= "all" and (info.depth or 0) >= 1 and buttons[info.label] then kind = info end
			end
			for _, info in ipairs({ ns.NAME_ROWS[1], kind }) do
				local button = buttons[info.label]
				if button then
					open = ns.LookPanelOpen and ns.LookPanelOpen()
					if open then open:Hide() end
					r:Sleep(0.2)
					r:Probe("click " .. info.label, button:GetScript("OnClick"), button)
					r:Sleep(0.8)
					local pop = ns.LookPanelOpen and ns.LookPanelOpen()
					local words = 0
					local function Words(frame, depth)
						if depth > 12 or not frame:IsVisible() then return end
						for _, region in ipairs({ frame:GetRegions() }) do
							if region.GetText and region:IsVisible() and (region:GetText() or "") ~= "" then words = words + 1 end
						end
						for _, child in ipairs({ frame:GetChildren() }) do Words(child, depth + 1) end
					end
					if pop then Words(pop, 0) end
					r:Verdict(pop ~= nil and words >= 6, ("%s: its Look panel opens (%d words shown)"):format(info.label, words))
					-- (No Hold to compare, Copy look or Paste on Names' panels, the user
					-- 2026-11-30: "Remove them"; Reset first on the tools line, clear.)
					if pop then
						local shown = PanelButtons(pop)
						local gone = not (shown[L["Hold to compare"]] or shown[L["Copy look"]] or shown[L["Paste"]])
						r:Verdict(gone, ("%s: no Hold to compare, Copy look or Paste (shown: %s)"):format(info.label,
							table.concat(SortedKeys(shown), ", ")))
						local reset = shown[L["Reset"]]
						if reset then
							local hits = r:Overlaps(reset, pop)
							r:Verdict(#hits == 0, ("%s: Reset covers %s"):format(info.label,
								#hits == 0 and "nothing" or table.concat(hits, ", ")))
						else
							r:Fail(info.label .. ": no Reset on the tools line")
						end
					end
					if pop then
						r:Shot(info.label .. "'s Look panel", { behind = { SettingsPanel, pop } })
						pop:Hide()
						r:Sleep(0.3)
					end
				end
			end
			-- (Other pages' Look panels keep them: Raid Frame Style's first row's. Cast Bar
			-- Style's row buttons open a menu, not the panel: run q5aac found none to click.)
			r:Set("rfStyle", true)
			r:Probe("open Raid Style", ns.OpenOptions, "Raid Style")
			r:Sleep(0.6)
			local castCanvas = ns.settingsCanvases and ns.settingsCanvases["Raid Style"]
			local castButton
			local function FindLook(frame, depth)
				if castButton or not frame or depth > 25 then return end
				for _, child in ipairs({ frame:GetChildren() }) do
					if child.opensLook and child:GetScript("OnClick") then castButton = child return end
					FindLook(child, depth + 1)
				end
			end
			FindLook(castCanvas, 0)
			if not castButton then
				r:Fail("Raid Style: no Look panel button found")
			else
				open = ns.LookPanelOpen and ns.LookPanelOpen()
				if open then open:Hide() end
				r:Probe("click Raid Style's " .. tostring(castButton.searchLabel), castButton:GetScript("OnClick"), castButton)
				r:Sleep(0.8)
				local pop = ns.LookPanelOpen and ns.LookPanelOpen()
				local shown = pop and PanelButtons(pop) or {}
				r:Verdict(shown[L["Copy look"]] ~= nil and shown[L["Paste"]] ~= nil,
					("Raid Style's Look panel keeps Copy look and Paste (shown: %s)"):format(table.concat(SortedKeys(shown), ", ")))
				if pop then r:Shot("Raid Style's Look panel", { behind = { SettingsPanel, pop } }) end
				if pop then pop:Hide() end
			end
		end },
		{ key = "editors", title = "the editor on Nameplates, Layout and Range Hint", handsOff = true,
			proven = "stylestudio run qefd7 (2026-11-30): Layout and Range Hint editors shown, parts picked",
			run = function(r)
			local Studio = ns.Studio
			for _, each in ipairs({ { "Nameplate Style", "plates" }, { "Nameplate Layout", "platelayout" },
				{ "Range Hint Style", "range" } }) do
				local page, id = each[1], each[2]
				local f = Studio.frames[id]
				if not (f and f.pageCanvas) then
					r:Log(page .. ": no page on this client")
				else
					r:Probe("open " .. page, ns.OpenOptions, page)
					r:Sleep(0.3)
					local host
					for h in pairs(ns.StylePageHosts and ns.StylePageHosts() or {}) do
						if h.f == f and h:IsVisible() then host = h end
					end
					r:Verdict(host ~= nil, page .. ": its editor shows")
					if host then
						local parts = f.parts or {}
						local last = parts[#parts]
						if last then
							local ok = pcall(host.Pick, host, last.id)
							r:Verdict(ok and host.partId == last.id, ("%s: part %s picked"):format(page, last.id))
						end
						r:Verdict(not (host.copyB or host.pasteB or host.compareB),
							page .. ": no Copy look, Paste or Hold to compare")
						r:Shot(page .. " editor")
						if parts[1] then pcall(host.Pick, host, parts[1].id) end
					end
				end
			end
		end },
		-- (The mock built, 2026-11-25 (Tools/style-studio/page-mock.html): Nameplate Style's
		-- preview beside the settings, parts as tabs (Bar, Colors, Name), pickers, no Looks or
		-- Reset; Default's colors per kind of unit reach the preview; a Smart row's Colors;
		-- Layout's parts with Shown; the Show in row on the Nameplates page's Style tab.)
		-- (Look C, 2026-12-11, the user: "queue a test of the nameplate style tabs". Every tab with an
		-- editor: the stage across the page at one height, the plate inside it, the part cards and
		-- the settings card under it, over nothing and inside the page, still while nothing changes,
		-- held at the top as you scroll; Default popped out; Colors lines moving the stage to their
		-- kind; Smart's rows as cards and an opened row's drawer.)
		{ key = "lookc", title = "Nameplate Style's tabs in look C: stage, cards, settings, Smart's drawer", handsOff = true,
			run = function(r)
			if not ns.LOOK_C then return r:Skip("look C isn't in this copy (ns.LOOK_C nil)") end
			local Studio = ns.Studio
			for _, key in ipairs({ "styleGeneral", "handlePlateStyle", "plateAuras", "plateCastStyle", "plateLayout", "plateMarks" }) do
				r:Set(key, true)
			end
			r:Set("stylePreviewOut", nil)
			r:Set("stylePreviewFolded", nil)
			local function Host(frameId)
				local f = Studio.frames[frameId]
				for h in pairs(ns.StylePageHosts and ns.StylePageHosts() or {}) do
					if h.f == f and h:IsVisible() then return h end
				end
			end
			-- (In screen units: the plate is scaled up, its own units aren't the page's.)
			local function Box(o)
				local ok, l, b, w, h = pcall(function() return o:GetLeft(), o:GetBottom(), o:GetWidth(), o:GetHeight() end)
				local s = o.GetEffectiveScale and o:GetEffectiveScale()
				if not (ok and l and b and w and h and s) then return nil end
				return l * s, b * s, (l + w) * s, (b + h) * s
			end
			local function N(v) return v and math.floor(v + 0.5) or -1 end
			local heights = {}
			local gapRef -- (the first tab's room under the tabs' line)
			local TABS = {
				{ "Nameplate Style", "plates", "Default" },
				{ "Nameplate Quick", "platequick", "Quick" },
				{ "Nameplate Auras", "plateauras", "Auras" },
				{ "Nameplate Layout", "platelayout", "Layout" },
				{ "Cast Bar Style", "cast", "Cast Bars" },
			}
			for _, tab in ipairs(TABS) do
				local page, frameId, name = tab[1], tab[2], tab[3]
				-- (The window's state before the open: run q6d7b's Default, the first opened, had its
				-- page canvas hidden; offline the same calls show it.)
				local panelBefore = SettingsPanel and SettingsPanel:IsShown()
				r:Probe("open " .. page, ns.OpenOptions, page)
				local host
				-- (Up to 6 s, the wait logged: run q4133's Default, the first tab opened, had no
				-- editor after 3 s; the other four tabs had theirs.)
				local waited = 0
				for _ = 1, 20 do
					r:Sleep(0.3)
					waited = waited + 0.3
					host = Host(frameId)
					if host then break end
				end
				r:Log(("%s: editor %s after %.1f s"):format(name, host and "showing" or "NOT showing", waited))
				if not host then
					-- (What was there instead: every Style editor host, its frame, shown/visible, look C,
					-- and the page made at all. One line each, only on a miss.)
					r:Log(("%s: page made %s, Studio frame %s, LOOK_C %s"):format(name,
						tostring(ns.PageMade and ns.PageMade(page)), tostring(Studio.frames[frameId] ~= nil), tostring(ns.LOOK_C ~= nil)))
					-- (A host is a table, not a frame (Style/Studio/Studio.lua): its frame is h.holder;
					-- h:IsShown crashed run q082c. For one not visible: its first hidden parent, up
					-- the chain, with what it is, so the hiding frame is named.)
					for h in pairs(ns.StylePageHosts and ns.StylePageHosts() or {}) do
						local id
						for k, f in pairs(Studio.frames) do if f == h.f then id = k end end
						local holder = h.holder
						local hidden = "-"
						if holder and not holder:IsVisible() then
							local at, depth = holder, 0
							while at and at:IsShown() and depth < 20 do
								at, depth = at:GetParent(), depth + 1
							end
							if at then
								local tags = {}
								for _, k in ipairs({ "lookTabs", "pageTabs", "tabbedPage", "mockHead", "plateEditor", "canvas", "content" }) do
									if at[k] ~= nil then tags[#tags + 1] = k end
								end
								hidden = ("%d up: %s %s %dx%d [%s]"):format(depth, at:GetObjectType(), tostring(at:GetName()),
									math.floor(at:GetWidth() or 0), math.floor(at:GetHeight() or 0), table.concat(tags, ","))
							end
						end
						r:Log(("  host %s: holder shown %s, visible %s, lookC %s, first hidden parent %s"):format(tostring(id),
							tostring(holder and holder:IsShown()), tostring(holder and holder:IsVisible()), tostring(h.lookC), hidden))
						-- (This page's own: its canvas (4 up, the hub's tile canvas: ns.HubTileShowing
						-- answers for it), what the hub holds as current there, and each visible frame
						-- beside it under the same parent, by the tile the hub says shows on it.)
						if id == frameId and holder then
							local canvas = holder
							for _ = 1, 4 do canvas = canvas and canvas:GetParent() end
							r:Log(("  %s: window open before %s, now %s; its canvas visible %s, hub's tile on it %s"):format(name,
								tostring(panelBefore), tostring(SettingsPanel and SettingsPanel:IsShown()),
								tostring(canvas and canvas:IsVisible()), tostring((canvas and ns.HubTileShowing and ns.HubTileShowing(canvas)))))
							local parent = canvas and canvas:GetParent()
							for _, kid in ipairs(parent and { parent:GetChildren() } or {}) do
								if kid ~= canvas and kid:IsVisible() then
									r:Log(("    beside it, visible: %s %dx%d, hub's tile %s%s"):format(kid:GetObjectType(),
										math.floor(kid:GetWidth() or 0), math.floor(kid:GetHeight() or 0),
										tostring((ns.HubTileShowing and ns.HubTileShowing(kid))), kid.content and " [content]" or ""))
								end
							end
							r:Shot(name .. " missing: what shows instead") -- (no behind=: its own dark box would hide it)
						end
					end
				end
				if r:Verdict(host ~= nil and host.lookC == true, name .. ": its editor shows, in look C") then
					local preview, canvas = host.preview, host.f.pageCanvas
					local holder = preview and preview.lookPreview
					r:Sleep(0.6) -- (the stage fitted a frame after it shows)
					local pl, pb, pr, pt = Box(preview)
					local cl, _, cr = Box(canvas)
					heights[#heights + 1] = ("%s %d"):format(name, N(pt and pt - pb))
					-- (The tabs over it as pills (ns.RoundBox: themeSliceCorner), the row of looks under
					-- Interface > Nameplates > Style too: square there in run qd1fb's shot.)
					local page = host.holder
					for _ = 1, 12 do
						if not page or page.lookTabs or page.pageTabs then break end
						page = page:GetParent()
					end
					local rows = page and (page.lookTabs or page.pageTabs and page.pageTabs.frames)
					if rows then
						local square = {}
						for _, each in ipairs(rows) do
							if each:IsVisible() and not each.themeSliceCorner then
								square[#square + 1] = tostring(each.GetText and each:GetText() or "?")
							end
						end
						r:Verdict(#square == 0, ("%s: its tabs as pills%s (%s)"):format(name, page.lookTabs and ", under Nameplates > Style" or "",
							#square > 0 and ("square: " .. table.concat(square, ", ")) or "all rounded"))
					else
						r:Log(name .. ": its tab row not found from the editor")
					end
					-- (The first row (Show, Icons, Style) folder tabs as on every other page, only the row
					-- of looks pills; and no solid ground of its own under the page: the user 2026-12-11
					-- "i dont like that the tab on this page is different", "why does this page have a
					-- background?" ... "remove both". A folder tab has its top line (tab.top).)
					if page and page.lookTabs and page.pageTabs then
						local inLooks, notFolder, firstRow = {}, {}, 0
						for _, each in ipairs(page.lookTabs) do inLooks[each] = true end
						for _, each in ipairs(page.pageTabs.frames or {}) do
							if not inLooks[each] and each:IsVisible() then
								firstRow = firstRow + 1
								if not each.top or each.themeSliceCorner then
									notFolder[#notFolder + 1] = tostring(each.GetText and each:GetText() or "?")
								end
							end
						end
						r:Verdict(firstRow > 0 and #notFolder == 0, ("%s: Show, Icons and Style as folder tabs (%d shown%s)")
							:format(name, firstRow, #notFolder > 0 and (", pills: " .. table.concat(notFolder, ", ")) or ""))
						local pageCanvas = page:GetParent() and page:GetParent():GetParent()
						r:Verdict(not (pageCanvas and pageCanvas.mockSolid) and not (page.pageTabs.panel and page.pageTabs.panel.mockSolid),
							name .. ": no solid ground of its own under the page (the game's window shows)")
						-- (Shot with no backing (no behind=: that draws a dark box of its own), the one
						-- the user looks at for the background, once: Layout's, their screenshot's tab.)
						if frameId == "platelayout" then r:Shot("Nameplates > Style > Layout, no backing") end
					end
					r:Verdict(pl and cl and (pr - pl) >= (cr - cl) - 60, ("%s: the stage across the page (%d of %d wide)")
						:format(name, N(pr and pr - pl), N(cr and cr - cl)))
					r:Verdict(pt and math.abs((pt - pb) / preview:GetEffectiveScale() - ns.LOOK_C_STAGE_H) <= 2,
						("%s: the stage %d tall (every tab's %d)"):format(name, N(pt and (pt - pb) / preview:GetEffectiveScale()), ns.LOOK_C_STAGE_H))
					-- (The room between the tabs' line and the stage: one gap on every tab, 2026-12-16. Run q841f's
					-- shots: Cast Bars' ~14 px lower than Quick's, Auras' and Layout's, Default's ~6.)
					do
						local content = host.holder
						for _ = 1, 12 do
							if not content or content.pageTabs then break end
							content = content:GetParent()
						end
						-- (The pills' bottom: pageTabs.panel is the whole page's frame, run q1558's -260 to -461.)
						local _, lineB = Box(content and content.lookTabs and content.lookTabs[1])
						local gap = lineB and pt and lineB - pt
						if gap then
							gapRef = gapRef or gap
							r:Verdict(math.abs(gap - gapRef) <= 4, ("%s: %d from the tabs' line down to the stage (the first tab's %d)")
								:format(name, N(gap), N(gapRef)))
						else
							r:Log(name .. ": the gap under the tabs' line not measured")
						end
					end
					-- (the plate inside its stage: its health bar, the game's copy's or the drawn one's)
					local copy = holder and holder.gamePlate and holder.gamePlate.gameCopy
					local bar = copy and copy.HealthBarsContainer and copy.HealthBarsContainer.healthBar
					if frameId == "cast" then bar = copy and copy.CastBarsContainer and copy.CastBarsContainer.castBar end
					if bar and bar:IsVisible() then
						local bl, bb, br, bt = Box(bar)
						r:Verdict(bl >= pl + 2 and br <= pr - 2 and bb >= pb + 2 and bt <= pt - 2,
							("%s: the plate's bar inside the stage (%d..%d x %d..%d in %d..%d x %d..%d)"):format(name,
								N(bl), N(br), N(bb), N(bt), N(pl), N(pr), N(pb), N(pt)))
					else
						r:Log(name .. ": no game plate copy on the stage (drawn plates)")
					end
					-- (the part cards under the stage, each over nothing and inside the page)
					local cards = 0
					for _, card in ipairs(host.body.cards or {}) do
						if card:IsVisible() then
							cards = cards + 1
							local hits = r:Overlaps(card, canvas, { card.name, card.sum })
							r:Verdict(#hits == 0, ("%s: card %s over nothing (%s)"):format(name, tostring(card.partId), table.concat(hits, ", ")))
							local _, _, kr, kt = Box(card)
							r:Verdict(kt <= pb + 1 and kr <= cr + 1, ("%s: card %s under the stage, inside the page"):format(name, tostring(card.partId)))
							r:Verdict(not card.name:IsTruncated(), ("%s: card %s's name whole (%s)"):format(name, tostring(card.partId),
								tostring(card.name:GetText())))
						end
					end
					-- (Layout: its parts a Part list, by design (Layout for + Part pick what it edits); run qb86d
					-- failed it for no cards.)
					if frameId == "platelayout" then
						r:Verdict(cards == 0, ("%s: its parts as its Part list, no cards (%d)"):format(name, cards))
					else
						r:Verdict(cards >= 2, ("%s: %d part cards"):format(name, cards))
					end
					-- (the settings card: rounded, under the cards, inside the page)
					local box = host.box
					local _, _, xr, xt = Box(box)
					r:Verdict(box and box:IsVisible() and box.themeSliceCorner and xt and xt <= pb and xr <= cr + 1,
						("%s: the settings on a rounded card under the stage (top %d, stage bottom %d, right %d, page %d)")
							:format(name, N(xt), N(pb), N(xr), N(cr)))
					for _, row in ipairs(host.body.shownRows or {}) do
						if row:IsVisible() then
							local _, _, rr = Box(row)
							if rr and xr and rr > xr + 1 then r:Fail(("%s: row %s past its card (%d > %d)"):format(name,
								tostring(row.prop and row.prop.label), N(rr), N(xr))) end
						end
					end
					LookD(r, name, frameId, host, page, preview, holder, Box, N) -- (look D, 2026-12-11: the plan the user OK'd)
						Steady(r, name, preview, holder and function()
						return copy and copy.HealthBarsContainer
					end)
					r:Shot(name .. " tab", { behind = SettingsPanel })
					-- (held at the top as you scroll down. Its pin is made a frame after the preview shows
					-- (StylePages' OnShow hook, C_Timer.After(0)): waited for, up to a second.)
					for _ = 1, 10 do
						if preview.pin then break end
						r:Sleep(0.1)
					end
					-- (No pin after a second (run qe06e: Quick, Auras, Layout, Cast Bars): what PinParts
					-- needs, read here, then the preview shown again to see if its OnShow makes one.)
					if not preview.pin then
						local scroll, hub, each = nil, nil, preview:GetParent()
						while each and each ~= UIParent do
							if not scroll and each.GetObjectType and each:GetObjectType() == "ScrollFrame" then scroll = each end
							if scroll and not hub and each.hubSearch then hub = each end
							each = each:GetParent()
						end
						local listed = false
						for _, p in ipairs(ns.STYLE_PREVIEWS or {}) do listed = listed or p == preview end
						r:Log(("%s pin parts: stackSpot %s, scroll %s, hub %s, visible %s, shown %s, noPin %s, in STYLE_PREVIEWS %s")
							:format(name, tostring(preview.stackSpot ~= nil), tostring(scroll ~= nil), tostring(hub ~= nil),
							tostring(preview:IsVisible()), tostring(preview:IsShown()), tostring(preview.noPin),
							tostring(listed)))
						preview:Hide()
						preview:Show()
						for _ = 1, 10 do
							if preview.pin then break end
							r:Sleep(0.1)
						end
						r:Log(("%s pin after the preview shown again: %s"):format(name, tostring(preview.pin ~= nil)))
					end
					local pin = preview.pin
					if pin and pin.scroll then
						local range = pin.scroll:GetVerticalScrollRange() or 0
						pin.scroll:SetVerticalScroll(math.min(range, 400))
						r:Sleep(0.8)
						-- (Where it's held, as StylePages' PinSpot says: the hub's corner, or under the path line
						-- over the page's view since 2026-12-11. Run qb86d: never held, the corner 6 px tall.)
						local scale, under
						if ns.StylePinSpot then scale, _, _, under = ns.StylePinSpot(preview) end -- (not "a and f()": one value)
						r:Log(("%s sticky: scale %s, %s; target %s, on %s"):format(name, tostring(scale and math.floor(scale * 100) / 100),
							under and "over the page's view" or "in the hub's corner", tostring(pin.target), tostring(pin.on)))
						if pin.on then
							local _, _, _, ht = Box(preview)
							local _, _, _, vt = Box(pin.scroll)
							-- (At the view's top or over it, on the path line: the card's top is not below the view's, 2026-12-23.)
							r:Verdict(ht and vt and ht >= vt - 2, ("%s: held at the view's top or over the path line (top %d, view top %d)"):format(name, N(ht), N(vt)))
						end
						-- (Held once its spot has gone past the view's top: run q073c's Auras scrolled 61 with its
						-- stage still wholly in view, failed by the old "range under 60" rule.)
						local spotNow = preview.stackSpot and preview.stackSpot:GetTop()
						local past = spotNow and pin.scroll:GetTop() and spotNow > pin.scroll:GetTop() + 1
						r:Verdict(not past or pin.target == true, ("%s: the stage held once past the top (scrolled %d of %d, past %s, held %s)")
							:format(name, math.min(range, 400), N(range), tostring(past), tostring(pin.target)))
						if range >= 60 then r:Shot(name .. " scrolled, stage held", { behind = SettingsPanel }) end
						-- (Scrolled to the end, the settings' card ends at the view's bottom: no empty run past it,
						-- 2026-12-23, "scroll takes you to just where the settings container ends".)
						do
							local now = pin.scroll:GetVerticalScrollRange() or 0
							pin.scroll:SetVerticalScroll(now)
							r:Sleep(0.4)
							local _, xb = Box(host.box)
							local _, vb = Box(pin.scroll)
							local gap = (xb and vb) and xb - vb or nil
							-- (Up to 50: a page that doesn't hold ends 33 over it, run qe41c; a held short page's floor adds 8 and a little.)
							r:Verdict(gap ~= nil and gap >= -2 and gap <= 50,
								("%s: scrolled to the end, the settings' card ends %s px over the view's bottom (held %s, range %s, keepRoom %s, floor %s; %s)")
									:format(name, N(gap), tostring(pin.on), N(now), tostring(preview.stackSpot and preview.stackSpot.keepRoom),
									tostring(pin.floor and pin.floor:IsShown()), tostring(pin.shortWhy)))
						end
						pin.scroll:SetVerticalScroll(0)
						r:Sleep(0.8)
					else
						-- (No pin = it never holds: a FAIL, not a note. Run qd1fb passed four tabs on this line.)
						r:Fail(name .. ": no sticky pin on its stage (it can't be held as you scroll)")
					end
					if frameId == "plates" then
						-- (Colors: a line pointed at moves the stage to its kind; Not your kill has none.)
						host:Pick("colors")
						r:Sleep(0.4)
						local moved, rows = {}, 0
						for _, row in ipairs(host.body.shownRows or {}) do
							local kind = row.prop and row.prop.previewKind
							if row:IsVisible() and kind and row.followPreview then
								rows = rows + 1
								local was = holder and holder.sample
								row.followPreview()
								r:Sleep(0.3)
								local now = holder and holder.sample
								moved[#moved + 1] = ("%s %s->%s"):format(kind, tostring(was), tostring(now))
							end
						end
						-- (tapped: Not your kill has no sample yet, its stage stays put: known, 2026-12-11)
						r:Log("Colors lines pointed at (kind was->now): " .. table.concat(moved, ", "))
						r:Verdict(rows >= 5, ("Default: %d Colors lines move the stage"):format(rows))
						r:Shot("Default, Colors", { behind = SettingsPanel })
						-- (popped out: the plate inside the window)
						if preview.popButton then
							preview.popButton:Click()
							r:Sleep(0.8)
							local wl, wb, wr, wt = Box(preview)
							local bl, bb, br, bt = Box(copy and copy.HealthBarsContainer or preview)
							r:Verdict(ns.StylePreviewIsPopped(preview) and bl >= wl and br <= wr and bb >= wb and bt <= wt,
								("Default popped out: the plate inside the window (%d..%d x %d..%d in %d..%d x %d..%d)"):format(
									N(bl), N(br), N(bb), N(bt), N(wl), N(wr), N(wb), N(wt)))
							r:Shot("Default popped out")
							if ns.StylePreviewIsPopped(preview) then preview.popButton:Click() end
							r:Sleep(0.6)
						end
					end
				end
			end
			r:Log("stage heights: " .. table.concat(heights, ", "))
			-- Smart: each row a rounded card; one opened, its drawer a card with its own stage and editor.
			r:Probe("open Nameplate Marks", ns.OpenOptions, "Nameplate Marks")
			-- (Its page's content keeps it as markGrid: found under the Settings window, up to 3 s.)
			local grid
			local function Find(frame, depth)
				if depth > 14 or grid then return end
				if frame.markGrid and frame.markGrid:IsVisible() then grid = frame.markGrid return end
				for _, kid in ipairs({ frame:GetChildren() }) do Find(kid, depth + 1) end
			end
			for _ = 1, 10 do
				r:Sleep(0.3)
				if SettingsPanel then Find(SettingsPanel, 0) end
				if grid then break end
			end
			if r:Verdict(grid ~= nil, "Smart: its rows grid shows") then
				local rows, picked = {}, 0
				for _, kid in ipairs({ grid:GetChildren() }) do
					if kid:IsVisible() and kid.PaintCard then
						rows[#rows + 1] = kid
						if kid.isPicked then picked = picked + 1 end
					end
				end
				r:Verdict(#rows >= 1 and rows[1].themeSliceCorner ~= nil, ("Smart: %d rows as rounded cards"):format(#rows))
				r:Verdict(picked == 1, ("Smart: %d row gold (the one on the preview)"):format(picked))
				local row = rows[1]
				if row then
					local before = {}
					for _, kid in ipairs({ grid:GetChildren() }) do before[kid] = kid:IsVisible() end
					row:Click("RightButton") -- (opens its drawer, the preview left on its pick)
					r:Sleep(1.2)
					local drawer
					for _, kid in ipairs({ grid:GetChildren() }) do
						if kid:IsVisible() and not before[kid] then drawer = kid end
					end
					if r:Verdict(drawer ~= nil, "Smart: a row's drawer opened") then
						local editor = drawer.rowEditor
						r:Verdict(drawer.themeSliceCorner ~= nil, "Smart: the drawer a rounded card")
						r:Verdict(editor and editor.holder:IsVisible() and editor.lookC == true, "Smart: the drawer's editor, in look C")
						local _, _, dr = Box(drawer)
						local er
						if editor then _, _, er = Box(editor.holder) end -- (not "editor and Box()": that keeps one value)
						r:Verdict(er and dr and er <= dr + 1, ("Smart: the drawer's editor inside it (%d, %d)"):format(N(er), N(dr)))
						-- (its settings card inside it too: 7 px past its right edge in run qb86d's shot)
						if editor and editor.box then
							local _, _, br = Box(editor.box)
							r:Verdict(br and dr and br <= dr + 1, ("Smart: the drawer's settings card inside it (%d, %d)"):format(N(br), N(dr)))
						end
						for _, card in ipairs(editor and editor.body.cards or {}) do
							if card:IsVisible() then
								r:Verdict(not card.name:IsTruncated(), ("Smart drawer: card %s's name whole (%s)"):format(
									tostring(card.partId), tostring(card.name:GetText())))
							end
						end
						if editor then
							local hits = r:Overlaps(editor.holder, drawer)
							r:Log("Smart drawer's editor overlaps: " .. table.concat(hits, ", "))
						end
						r:Shot("Smart, a row's drawer open", { behind = SettingsPanel })
						row:Click("RightButton")
						r:Sleep(0.5)
					end
				end
			end
			ns.TestKit.CloseSettings()
		end },
		-- (2026-12-17, the user: the picked tab's gold border goes all the way round. The first and the last tab
		-- each picked, a zoomable shot of each, and the pieces that draw the gold read: the old straight top bar
		-- hidden, the inner side's gold stub shown, the outer side's none (the card's own leg is there).)
		{ key = "goldtabs", title = "Nameplate Style: the picked tab's gold border, first and last tab", handsOff = true,
			run = function(r)
			if not ns.LOOK_C then return r:Skip("look C isn't in this copy (ns.LOOK_C nil)") end
			r:Set("stylePreviewOut", nil)
			r:Probe("open Nameplate Style", ns.OpenOptions, "Nameplate Style")
			local f = ns.Studio.frames.plates
			local host
			for _ = 1, 20 do
				r:Sleep(0.3)
				for h in pairs(ns.StylePageHosts and ns.StylePageHosts() or {}) do
					if h.f == f and h:IsVisible() then host = h end
				end
				if host then break end
			end
			if not r:Verdict(host ~= nil and host.body and host.body.cards ~= nil, "Nameplate Style: its editor and tabs show") then return end
			local shown = {}
			for _, card in ipairs(host.body.cards) do
				if card:IsVisible() then shown[#shown + 1] = card end
			end
			table.sort(shown, function(a, b) return (a:GetLeft() or 0) < (b:GetLeft() or 0) end)
			if not r:Verdict(#shown >= 2, ("Nameplate Style: %d tabs shown"):format(#shown)) then return end
			local was = host.partId
			for k, card in ipairs({ shown[1], shown[#shown] }) do
				local which = k == 1 and "first" or "last"
				host:Pick(card.partId, ns.Studio.FirstVariant(f))
				r:Sleep(0.5)
				r:Verdict(card.picked == true, ("%s tab (%s) is the picked one"):format(which, tostring(card.partId)))
				r:Verdict(not card.top:IsShown(), ("%s tab: the straight gold bar is off (the box edge is the gold)"):format(which))
				-- (Both gold stubs on the picked tab, the outer one the taller (10, over the leg's grey top), none on the others.)
				local other = 0
				for _, each in ipairs(shown) do
					if each ~= card and (each.stubL:IsShown() or each.stubR:IsShown()) then other = other + 1 end
				end
				r:Verdict(card.stubL:IsShown() and card.stubR:IsShown() and other == 0,
					("%s tab: gold stubs on both its sides, %d on the other tabs (leg %s)"):format(which, other, tostring(card.leg:IsShown())))
				-- (2026-12-18, the user's crop: the gold side 2 px thick above, 1 px below; run qa538 still so on the right
				-- with a flat stub. The stubs are the art's own side strip, the corner wide, on the tab's side itself: the same
				-- filtered pixels as the side above them. The shot's crop shows it; here, the strips' place.)
				if not ns.noRealLayout then
					local lipL = (card.stubL:GetLeft() or 0) - (card:GetLeft() or 0)
					local lipR = (card:GetRight() or 0) - (card.stubR:GetRight() or 0)
					r:Verdict(math.abs(lipL) < 0.01 and math.abs(lipR) < 0.01 and math.abs(card.stubL:GetWidth() - 10) < 0.01,
						("%s tab: its gold strips on the tab's own sides (%.3f left, %.3f right in, %.3f wide)"):format(
							which, lipL, lipR, card.stubL:GetWidth()))
				end
				r:Shot(("Nameplate Style, the %s tab picked (%s)"):format(which, tostring(card.partId)), { behind = SettingsPanel })
			end
			if was then host:Pick(was) end
			ns.TestKit.CloseSettings()
		end },
		-- (2026-12-17: Default's Colors as one table, in look C; a small step of its own, as mockplates skips in
		-- look C. The game's Nameplate Class Color ticks ask first; the setting is put back.)
		{ key = "colorstable", title = "Default's Colors: one table, the game's class-color ticks and their confirm", handsOff = true,
			run = function(r)
			if not ns.LOOK_C then return r:Skip("look C isn't in this copy (ns.LOOK_C nil)") end
			local Studio = ns.Studio
			for _, key in ipairs({ "styleGeneral", "handlePlateStyle" }) do r:Set(key, true) end
			r:Set("stylePreviewOut", nil)
			r:Set("stylePreviewFolded", nil)
			local f = Studio.frames.plates
			local host
			r:Probe("open Nameplate Style", ns.OpenOptions, "Nameplate Style")
			for _ = 1, 20 do
				r:Sleep(0.3)
				for h in pairs(ns.StylePageHosts and ns.StylePageHosts() or {}) do
					if h.f == f and h:IsVisible() then host = h end
				end
				if host then break end
			end
			if not host then return r:Fail("Nameplate Style's editor isn't showing") end
			host:Pick("colors", Studio.FirstVariant(f))
			r:Sleep(0.4)
			local rows = 0
			for _, row in ipairs(host.body.shownRows or {}) do if row:IsShown() then rows = rows + 1 end end
			-- (2026-12-17, one table: a line per kind with its Fade on the same line, and the game's two
			-- Nameplate Class Color ticks above, where the client has the settings.)
			local gameTicks = 0
			for _, side in ipairs({ "friendlyPlayers", "enemyPlayers" }) do
				if ns.PlateGameClassNow and ns.PlateGameClassNow(side) ~= nil then gameTicks = gameTicks + 1 end
			end
			r:Verdict(rows == 12 + gameTicks, ("Default's Colors: a line and a Fade per kind, and %d game ticks (%d rows)"):format(gameTicks, rows))
			local sameLine, pairs2 = 0, 0
			local tickRow
			for _, row in ipairs(host.body.shownRows or {}) do
				if row.prop.onSet and not tickRow then tickRow = row end
				if row.prop.alongside then
					pairs2 = pairs2 + 1
					local mate
					for _, other in ipairs(host.body.shownRows) do
						if other.prop.share == row.prop.alongside and other ~= row and math.abs((other:GetTop() or 0) - (row:GetTop() or 99)) < 1 then mate = other end
					end
					if mate then sameLine = sameLine + 1 end
				end
			end
			r:Verdict(pairs2 > 0 and sameLine == pairs2, ("every Fade (and the second game tick) on the same line as its Color (%d of %d)"):format(sameLine, pairs2))
			r:Shot("Nameplate Style, Colors: the table")
			-- (A tick asks first: a popup, the setting unchanged; accepted, it is written; put back after.)
			if tickRow then
				local cvar = "nameplateShowFriendlyClassColor"
				local before = GetCVar(cvar)
				local flipped = before == "1" and "0" or "1"
				tickRow.prop.onSet(flipped == "1", f, Studio.FirstVariant(f))
				r:Sleep(0.3)
				local which = StaticPopup_Visible and StaticPopup_Visible("CINEMATIC_GAME_CLASS_COLOR")
				local popup = which and _G[which]
				r:Verdict(popup and GetCVar(cvar) == before, "a game tick asks first: the popup is up and the game's setting hasn't changed yet")
				r:Shot("Nameplate Style, Colors: the confirm popup")
				local info = StaticPopupDialogs.CINEMATIC_GAME_CLASS_COLOR
				if popup and info and info.OnAccept then
					pcall(info.OnAccept, popup, popup.data)
					popup:Hide()
					r:Sleep(0.3)
					r:Verdict(GetCVar(cvar) == flipped or InCombatLockdown(), ("accepted: %s is %s (was %s)"):format(cvar, tostring(GetCVar(cvar)), tostring(before)))
					if ns.SetYourCVar then ns.SetYourCVar(cvar, before) end
					r:Sleep(0.2)
					r:Verdict(GetCVar(cvar) == before, "put back to what it was")
				elseif popup then
					popup:Hide()
				end
			end
			end },
		{ key = "mockplates", title = "Nameplate Style as the mock: side preview, tabs, colors per kind", handsOff = true,
			run = function(r)
			-- (The side preview and folder tabs this checks are gone in look C: lookc checks that page.)
			if ns.LOOK_C then return r:Skip("look C: the lookc step checks this page now") end
			local Studio = ns.Studio
			local f = Studio.frames.plates
			-- (Still while nothing changes, the user 2026-11-25: "the preview shakes". Its height,
			-- its top and its plate's place sampled 15 times a tenth of a second apart.)
			local function Steady(label, frame, plateOf)
				if not frame then return end
				local seen = { h = {}, t = {}, px = {}, py = {} }
				for _ = 1, 15 do
					local okH, h = pcall(frame.GetHeight, frame)
					local okT, t = pcall(frame.GetTop, frame)
					if okH and h then seen.h[#seen.h + 1] = h end
					if okT and t then seen.t[#seen.t + 1] = t end
					local plate = plateOf and plateOf()
					if plate then
						local okP, l, b = pcall(function() return plate:GetLeft(), plate:GetBottom() end)
						if okP and l then seen.px[#seen.px + 1] = l * plate:GetEffectiveScale() end
						if okP and b then seen.py[#seen.py + 1] = b * plate:GetEffectiveScale() end
					end
					r:Sleep(0.1)
				end
				local words, still = {}, true
				for _, k in ipairs({ "h", "t", "px", "py" }) do
					local lo, hi = math.huge, -math.huge
					for _, v in ipairs(seen[k]) do lo, hi = math.min(lo, v), math.max(hi, v) end
					if #seen[k] > 0 then
						words[#words + 1] = ("%s %.1f-%.1f"):format(k, lo, hi)
						if hi - lo > 0.5 then still = false end
					end
				end
				r:Verdict(still, label .. ": the preview holds still (" .. table.concat(words, ", ") .. ")")
			end
			local function GamePlateOf(holder)
				return function()
					local game = holder and holder.gamePlate
					return game and game.gameCopy and game.gameCopy.HealthBarsContainer
				end
			end
			r:Set("styleGeneral", true)
			r:Set("handlePlateStyle", true)
			r:Set("plateKindColor_hostileNpcs", "game")
			r:Probe("open Nameplate Style", ns.OpenOptions, "Nameplate Style")
			r:Sleep(0.5)
			local host
			for h in pairs(ns.StylePageHosts and ns.StylePageHosts() or {}) do
				if h.f == f and h:IsVisible() then host = h end
			end
			r:Verdict(host ~= nil, "its editor shows")
			if not host then return end
			local preview = host.preview
			-- (Docked to start: popping out is kept account-wide, and a window left out from play put
			-- every place check off, run q4a79. Put back as it was at the end.)
			local wasOut = ns.StylePreviewIsPopped and ns.StylePreviewIsPopped(preview)
			if wasOut and preview.popButton then
				preview.popButton:Click()
				r:Sleep(0.6)
			end
			local pl, hl = preview and preview:GetRight(), host.holder:GetLeft()
			r:Verdict(pl and hl and hl >= pl - 1, ("the settings right of the preview (preview right %s, settings left %s)"):format(
				tostring(pl and math.floor(pl)), tostring(hl and math.floor(hl))))
			-- (Nothing past the page's right edge: 452 wide ran under it, dropdown arrows and swatches
			-- cut, run q496d's shot.)
			local hr, pr = host.holder:GetRight(), host.holder:GetParent() and host.holder:GetParent():GetRight()
			local canvas = f.pageCanvas
			local cr = canvas and canvas.GetRight and canvas:GetRight()
			local edge = cr or pr
			r:Verdict(hr and edge and hr <= edge + 1, ("the settings inside the page (right %s, page right %s)"):format(
				tostring(hr and math.floor(hr)), tostring(edge and math.floor(edge))))
			local ids = {}
			for _, p in ipairs(f.parts) do ids[#ids + 1] = p.id end
			-- (Mark: a Smart row's only, hidden on Default.)
			r:Verdict(table.concat(ids, ",") == "mark,bar,colors,name", "parts: " .. table.concat(ids, ","))
			local tabs = 0
			for _, t in ipairs(host.body.tabs or {}) do if t:IsShown() then tabs = tabs + 1 end end
			r:Verdict(tabs == 3, ("the parts as %d tabs"):format(tabs))
			r:Verdict(not host.looksB:IsShown() and not host.resetB:IsShown(), "no Looks or Reset")
			-- (The parts as folder tabs: the user 2026-11-25 "more of a folder tab style".)
			local pickedTab
			for _, t in ipairs(host.body.tabs or {}) do if t:IsShown() and t.partId == host.partId then pickedTab = t end end
			r:Verdict(pickedTab and pickedTab.bg and pickedTab.edges and host.body.tabBase and host.body.tabBase:IsShown(),
				"the parts as folder tabs over a line")
			-- (no box behind the tabs: the settings' box starts at their line, the user 2026-11-25)
			local bt, lt = host.box and host.box:GetTop(), host.body.tabBase and host.body.tabBase:GetTop()
			r:Verdict(bt and lt and math.abs(bt - lt) < 1.5, ("the settings' box starts at the tabs' line (%s, %s)"):format(
				tostring(bt and math.floor(bt)), tostring(lt and math.floor(lt))))
			-- (The mock's chrome: the title and its On switch over the page, no Reset page.)
			-- (The page's content: the holder sits in one of its part hosts, run qb407.)
			local function PageOf(frame, field)
				for _ = 1, 8 do
					if not frame then return nil end
					if frame[field] then return frame end
					frame = frame:GetParent()
				end
			end
			local content = PageOf(host.holder, "mockHead")
			local head = content and content.mockHead
			-- (No title row or On switch since 2026-12-16: a thin spacer; the pills carry the switches.)
			r:Verdict(head and head:IsVisible() and head:GetHeight() < 20 and not head.title and not head.switch,
				"the mock has no title row or switch, a spacer " .. tostring(head and head:GetHeight()) .. " tall")
			-- (Folder tabs over a framed panel round the whole page, as the Nameplates page's
			-- sections, the user 2026-11-25: "like the screenshot".)
			local tabPanel = content and content.pageTabs and content.pageTabs.panel
			local ph = tabPanel and tabPanel:GetHeight() or 0
			r:Verdict(ph > 300 and head and head:GetTop() and tabPanel:GetTop() and head:GetTop() <= tabPanel:GetTop(),
				("the page in the tabs' framed panel (%d tall), the title inside it"):format(math.floor(ph)))
			local pr2 = tabPanel and tabPanel:GetRight()
			local hr2 = host.holder:GetRight()
			r:Verdict(pr2 and hr2 and hr2 <= pr2 - 6, ("the settings clear of the panel's right edge (%s, %s)"):format(
				tostring(hr2 and math.floor(hr2)), tostring(pr2 and math.floor(pr2))))
			-- (Nothing showing behind the tabs, the user 2026-11-25: "tabs ... look broken" (bits of
			-- hidden text and a box outline peeked out round them). Every shown frame and region of
			-- the page in the tab row's strip, not the tabs themselves, is named.)
			local tabFrames = content and content.pageTabs and content.pageTabs.frames or {}
			local isTab = {}
			for _, t in ipairs(tabFrames) do
				isTab[t] = true
				for _, kid in ipairs({ t:GetChildren() }) do isTab[kid] = true end
				for _, reg in ipairs({ t:GetRegions() }) do isTab[reg] = true end
			end
			local t1 = tabFrames[1]
			-- (In screen units: frames scaled differently (the preview's plate) compared as drawn.)
			local function Box(o)
				local okB, l, b, w, h = pcall(function() return o:GetLeft(), o:GetBottom(), o:GetWidth(), o:GetHeight() end)
				local okS, sc = pcall(o.GetEffectiveScale, o)
				if not (okB and l and b and w and h and okS and sc) then return nil end
				return l * sc, b * sc, (l + w) * sc, (b + h) * sc
			end
			local tl, tb, tt, tr
			if t1 then tl, tb, _, tt = Box(t1) end -- (not "t1 and Box(t1)": that keeps one value)
			if tabFrames[#tabFrames] then _, _, tr = Box(tabFrames[#tabFrames]) end
			local under = {}
			local seen = {}
			local function Walk(frame, depth)
				if depth > 9 or seen[frame] or isTab[frame] or frame == tabPanel then return end
				seen[frame] = true
				local objs = { frame }
				for _, reg in ipairs({ frame:GetRegions() }) do objs[#objs + 1] = reg end
				for _, o in ipairs(objs) do
					local okV, vis = pcall(o.IsVisible, o)
					local okA, alpha = pcall(o.GetEffectiveAlpha, o)
					if not isTab[o] and okV and vis and (not okA or alpha > 0.05) then
						local l, b, rr, t = Box(o)
						-- (its middle in the tab row's strip, left of the tabs' end; not a page-sized frame)
						if l and tl and tr and (t - b) < 60 and (rr - l) < 400 and (b + t) / 2 > tb and (b + t) / 2 < tt + 4
							and l < tr + 60 and rr > tl then
							local words = o.GetText and o:GetText()
							under[#under + 1] = ("%s %s %q at %d-%d x %d-%d (parent %s)"):format(o:GetObjectType(),
								tostring(o:GetName()), tostring(words), math.floor(l), math.floor(rr), math.floor(b), math.floor(t),
								tostring(o.GetParent and o:GetParent() and o:GetParent():GetObjectType()))
						end
					end
				end
				for _, kid in ipairs({ frame:GetChildren() }) do Walk(kid, depth + 1) end
			end
			local root = canvas
			for _ = 1, 3 do if root and root:GetParent() then root = root:GetParent() end end
			if root then Walk(root, 0) end
			-- (No solid under the tabs or the panel: the page on the game's own window, as every
			-- other page. Was a check FOR the solids; the user 2026-12-11 "remove both".)
			r:Verdict(not (canvas and canvas.mockSolid) and not (tabPanel and tabPanel.mockSolid),
				"no solid backing under the tabs or the panel (the game's window shows, as on every page)")
			r:Verdict(#under == 0, "nothing behind the tabs: " .. (#under > 0 and table.concat(under, "; ") or "none"))
			-- (The settings on a box of their own, a shade off the panel: the user 2026-11-25.)
			r:Verdict(host.box and host.box:IsVisible() and host.box:GetRight() <= (tabPanel and tabPanel:GetRight() or 0) - 1,
				"the settings on a box of their own, inside the panel")
			-- (Reset page there, as every page's: the user 2026-11-25 "RESET PAGE MISSING".)
			local hubReset
			for _, f2 in ipairs({ canvas and canvas:GetParent() or false }) do
				for _ = 1, 4 do
					if not f2 then break end
					for _, kid in ipairs({ f2:GetChildren() }) do
						if kid.GetText and kid:GetText() == ns.L["Reset page"] and kid:IsVisible() then hubReset = kid end
					end
					f2 = f2:GetParent()
				end
			end
			r:Verdict(hubReset ~= nil, "Reset page shown")
			local lp = preview and preview.lookPreview
			r:Verdict(not (lp and lp.sceneButton and lp.sceneButton:IsShown()), "no Scene button on the stage")
			-- (Not black: every preview's backdrop, the user 2026-11-25 "black background....")
			r:Verdict(lp and lp.styleScene and lp.styleScene:IsShown(), "the stage on every preview's backdrop, not black")
			Steady("Default", preview, GamePlateOf(preview and preview.lookPreview))
			-- (Aggro ticked: what shows, by your threat setting's bits, the user 2026-11-25 "aggro not
			-- doing anything".)
			local lpv = preview and preview.lookPreview
			local gcopy = lpv and lpv.gamePlate and lpv.gamePlate.gameCopy
			if gcopy and ns.TogglePlatePreviewState then
				local hb = gcopy.HealthBarsContainer.healthBar
				local r0, g0, b0 = hb:GetStatusBarColor()
				if not ns.PlatePreviewStates(lpv).aggro then ns.TogglePlatePreviewState("aggro", lpv) end
				preview:Refresh()
				r:Sleep(0.6)
				local r1, g1, b1 = hb:GetStatusBarColor()
				local registry, constants = _G.CVarCallbackRegistry, _G.NamePlateConstants
				local td = Enum and Enum.NamePlateThreatDisplay
				local function Bit(w)
					local ok, on = pcall(function() return registry:GetCVarBitfieldIndex(constants.THREAT_DISPLAY_CVAR, td[w]) end)
					return ok and tostring(on) or "?"
				end
				local glow = gcopy.aggroHighlight and gcopy.aggroHighlight:IsVisible()
				local flash = gcopy.aggroFlash and gcopy.aggroFlash:IsVisible()
				r:Log(("aggro: threat bits flash %s progressive %s bar %s; glow %s flash %s; bar %.2f,%.2f,%.2f -> %.2f,%.2f,%.2f")
					:format(Bit("Flash"), Bit("Progressive"), Bit("HealthBarColor"), tostring(glow), tostring(flash),
					r0, g0, b0, r1, g1, b1))
				local changed = glow or flash or math.abs(r1 - r0) + math.abs(g1 - g0) + math.abs(b1 - b0) > 0.05
				-- (Your threat display all off: the game shows nothing for aggro, nor does the preview,
				-- run q4a79.)
				if Bit("Flash") == "false" and Bit("Progressive") == "false" and Bit("HealthBarColor") == "false" then
					r:Skip("your threat display is off: the game shows nothing for aggro (nothing changed: " .. tostring(not changed) .. ")")
				else
					r:Verdict(changed, "Default: Aggro ticked shows on the preview's plate (see the aggro line)")
				end
				r:Shot("Nameplate Style, Aggro ticked")
				ns.TogglePlatePreviewState("aggro", lpv)
				preview:Refresh()
				r:Sleep(0.3)
			end
			-- (Popped out: the plate fits the window, nothing off its top, the user 2026-11-25.)
			if preview and preview.popButton then
				if not ns.StylePreviewIsPopped(preview) then preview.popButton:Click() end
				r:Sleep(0.8)
				r:Verdict(ns.StylePreviewIsPopped(preview), "Default: the preview popped out for the check")
				local copy2 = lpv and lpv.gamePlate and lpv.gamePlate.gameCopy
				-- (its highest part: the name, or its debuffs over it when they show)
				local nameTop
				for _, part in ipairs({ copy2 and copy2.name or false, copy2 and copy2.AurasFrame and copy2.AurasFrame.DebuffListFrame or false }) do
					if part and part:IsVisible() and part:GetTop() then
						local t = part:GetTop() * part:GetEffectiveScale()
						nameTop = nameTop and math.max(nameTop, t) or t
					end
				end
				local pTop = preview:GetTop() and preview:GetTop() * preview:GetEffectiveScale()
				r:Verdict(nameTop and pTop and nameTop <= pTop - 2, ("Default popped out: the plate inside the window (name top %s, window top %s)")
					:format(tostring(nameTop and math.floor(nameTop)), tostring(pTop and math.floor(pTop))))
				r:Shot("Nameplate Style, popped out")
				if ns.StylePreviewIsPopped(preview) then preview.popButton:Click() end
				r:Sleep(0.6)
			end
			-- (The Theme list opened: each option's picture drawn without an error, the user's log
			-- 2026-11-26 "SetAtlas(): Usage" from its Fill.)
			for _, row in ipairs(host.body.shownRows or {}) do
				if row:IsShown() and row.prop.label == ns.L["Theme"] and row.control and row.control.Click then
					row.control:Click()
					r:Sleep(0.4)
					r:Shot("Nameplate Style, the Theme list open")
					row.control:Click()
					r:Sleep(0.2)
					break
				end
			end
			r:Shot("Nameplate Style, Bar")
			host:Pick("colors", Studio.FirstVariant(f))
			r:Sleep(0.3)
			local rows = 0
			for _, row in ipairs(host.body.shownRows or {}) do if row:IsShown() then rows = rows + 1 end end
			r:Verdict(rows == 12, ("Default's Colors: a line and a Fade per kind (%d rows)"):format(rows))
			-- (A kind's color reaches the preview: Hostile NPCs in pure blue, the preview's first sample.)
			local prop
			for _, each in ipairs(Studio.Props(f, "colors")) do
				if each.prop.key == "plateKindColor_hostileNpcs" then prop = each.prop end
			end
			if prop then
				r:Set("plateKindColor_hostileNpcsR", 0) r:Set("plateKindColor_hostileNpcsG", 0) r:Set("plateKindColor_hostileNpcsB", 1)
				Studio.Set(f, prop, Studio.FirstVariant(f), "custom")
				r:Sleep(0.4)
				local inner = preview and preview.lookPreview
				-- (The previewer's game plate: its UnitFrame on the plate itself, or on its copy.)
				local plate = inner and inner.gamePlate
				local uf = plate and (plate.UnitFrame or (plate.gameCopy and plate.gameCopy.UnitFrame))
				local bar = uf and uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar
				local cr, cg, cb
				if bar then cr, cg, cb = bar:GetStatusBarColor() end
				r:Verdict(cb and cb > 0.8 and cr < 0.2, ("Hostile NPCs blue on the preview's plate (%s, %s, %s)"):format(
					tostring(cr), tostring(cg), tostring(cb)))
				r:Shot("Nameplate Style, Colors: Hostile NPCs blue")
				-- (Another player to preview the player colors on: Enemy player, a Warrior, Class showing
				-- the Warrior's color, the user 2026-11-26 "theres no class option to preview those colors".)
				if inner and inner.PickSample then
					r:Set("plateKindColor_enemyPlayers", "class")
					inner.PickSample(4)
					preview:Refresh()
					r:Sleep(0.4)
					local er, eg, eb
					if bar then er, eg, eb = bar:GetStatusBarColor() end -- (not "bar and ...": one value)
					local w = RAID_CLASS_COLORS and RAID_CLASS_COLORS.WARRIOR
					r:Verdict(w and er and math.abs(er - w.r) < 0.05 and math.abs(eg - w.g) < 0.05 and math.abs(eb - w.b) < 0.05,
						("Enemy player, Class: the Warrior's color on the preview (%s, %s, %s)"):format(tostring(er), tostring(eg), tostring(eb)))
					r:Shot("Nameplate Style, Enemy player in Class")
					inner.PickSample(1)
					preview:Refresh()
					r:Sleep(0.2)
				end
				Studio.Undo()
				r:Verdict(ns.db.plateKindColor_hostileNpcs ~= "custom", "one Undo: back to the game's")
			else
				r:Verdict(false, "no Hostile NPCs color line")
			end
			-- (A Smart row: its Plate color and Fade, every setting Default's till set.)
			local variants = ns.PlateStudioVariants and ns.PlateStudioVariants() or {}
			if variants[2] then
				host:Pick("colors", variants[2].id)
				r:Sleep(0.3)
				local labels = {}
				for _, row in ipairs(host.body.shownRows or {}) do
					if row:IsShown() then labels[#labels + 1] = row.prop.label or "?" end
				end
				r:Verdict(labels[1] == ns.L["Plate color"], "a row's Colors: " .. table.concat(labels, ", "))
				r:Shot("Nameplate Style, a Smart row's Colors")
				host:Pick("bar", Studio.FirstVariant(f))
				-- (Back on the short Bar part after the tall Colors: the panel hugs it again, no
				-- empty space under it, the user 2026-11-25 "lot of empty space".)
				r:Sleep(0.4)
				local dPanel = content and content.pageTabs and content.pageTabs.panel
				local dBox = host.box or host.holder
				local gap = dPanel and dBox:GetBottom() and dPanel:GetBottom() and (dBox:GetBottom() - dPanel:GetBottom())
				r:Verdict(gap and gap >= 4 and gap <= 40, ("Default: the panel hugs the settings after a tall part (%s under the box)"):format(
					tostring(gap and math.floor(gap))))
			end
			-- (Layout: each part's Shown.)
			local lf = Studio.frames.platelayout
			if lf and lf.pageCanvas then
				r:Probe("open Nameplate Layout", ns.OpenOptions, "Nameplate Layout")
				r:Sleep(0.4)
				local shown
				for _, each in ipairs(Studio.Props(lf, "level")) do if each.prop.label == ns.L["Shown"] then shown = true end end
				r:Verdict(shown, "Layout: the level box's Shown is here")
				-- (Smart's marks' two raises: Layout's Smart marks part, the user 2026-11-25.)
				local raises = {}
				for _, each in ipairs(Studio.Props(lf, "smartMarks")) do
					if type(each.prop.key) == "string" then raises[#raises + 1] = each.prop.key end
				end
				r:Verdict(table.concat(raises, ",") == "targetArrowY,targetArrowBareY",
					"Layout: a Smart marks part with the two raises: " .. table.concat(raises, ","))
				-- (At your profile's values, as Reset page leaves them: not marked edited, the user
				-- 2026-11-26 "after a reset smart marks looks like its been edited".)
				local base = ns.ProfileBase and ns.ProfileBase() or ns.DEFAULTS
				r:Set("targetArrowY", base.targetArrowY)
				r:Set("targetArrowBareY", base.targetArrowBareY)
				local edited = #Studio.Changed(lf, "all", "smartMarks")
				r:Verdict(edited == 0, ("Layout: Smart marks at your profile's values isn't marked edited (%d, raise %s)")
					:format(edited, tostring(base.targetArrowY)))
				local page = ns.plateLayoutPage
				local lprev, led = page and page.preview, page and page.editor
				local lr, ll = lprev and lprev:GetRight(), led and led.holder:GetLeft()
				r:Verdict(lr and ll and ll >= lr - 1, ("Layout: the settings right of the stage (%s, %s)"):format(
					tostring(lr and math.floor(lr)), tostring(ll and math.floor(ll))))
				local lcanvas = page and page.canvas
				local lhr, lcr = led and led.holder:GetRight(), lcanvas and lcanvas:GetRight()
				r:Verdict(lhr and lcr and lhr <= lcr + 1, ("Layout: the settings inside the page (%s, %s)"):format(
					tostring(lhr and math.floor(lhr)), tostring(lcr and math.floor(lcr))))
				-- (No choices stacked down the page: one line each, a picker where they don't fit, the
				-- user 2026-11-25 on Balance; Mirror a plain button.)
				local tall = {}
				for _, row in ipairs(led and led.body.shownRows or {}) do
					if row:IsShown() and row.control and row.control:GetHeight() > 24 then tall[#tall + 1] = row.prop.label or "?" end
				end
				r:Verdict(#tall == 0, "Layout: every setting on one line" .. (#tall > 0 and (": " .. table.concat(tall, ", ")) or ""))
				local lhead = led and PageOf(led.holder, "mockHead") and PageOf(led.holder, "mockHead").mockHead
				local ltabs = 0
				for _, t in ipairs(led and led.body.tabs or {}) do if t:IsShown() then ltabs = ltabs + 1 end end
				r:Verdict(ltabs == 0 and led.body.pickRow and led.body.pickRow.partDrop:IsShown(),
					("Layout: ten parts in a Part picker, no tabs past the edge (%d tabs)"):format(ltabs))
				r:Verdict(lhead and lhead:IsVisible() and not lhead.title and not lhead.switch,
					"Layout: no title row or switch over the previewer")
				local readout = page and page.readout
				r:Verdict(not (readout and readout.IsTruncated and readout:IsTruncated()),
					"Layout: the stage's line whole, not cut: " .. tostring(readout and readout:GetText()))
				-- (Guides clear of the pop-out button at the stage's top right, the user 2026-11-25.)
				local gb = page and page.controls and page.controls[2] and page.controls[2][1]
				local pop = lprev and lprev.popButton
				local gr, pl2 = gb and gb:GetRight(), pop and pop:GetLeft()
				r:Verdict(gr and pl2 and gr <= pl2 - 2, ("Layout: Guides clear of the pop-out button (%s, %s)"):format(
					tostring(gr and math.floor(gr)), tostring(pl2 and math.floor(pl2))))
				-- (Default's and Layout's previews alike: one height, one Preview list, the plate the
				-- same size, the user 2026-11-25 "why arent they the same size and why dont they use
				-- the 1 dropdown?")
				local dh, lh = preview and preview:GetHeight(), lprev and lprev:GetHeight()
				-- (with the same parts up on both: more parts up on Layout's fit a smaller plate, run q7c9a)
				local dpv, lpv2 = preview and preview.lookPreview, page and page.holder
				if dpv and lpv2 and ns.PlatePreviewStates and ns.TogglePlatePreviewState then
					local want, have = ns.PlatePreviewStates(dpv), ns.PlatePreviewStates(lpv2)
					for _, key in ipairs({ "casting", "marker", "debuffs", "buffs", "crowd", "quest", "elite", "target" }) do
						if (want[key] or false) ~= (have[key] or false) then ns.TogglePlatePreviewState(key, lpv2) end
					end
					if page.Redraw then page.Redraw() end
					r:Sleep(0.3)
				end
				local ds = preview and preview.lookPreview and preview.lookPreview.gameScale
				local ls = page and page.holder and page.holder.gameScale
				r:Log("  Default's plate: " .. tostring(dpv and dpv.fitWhy) .. "; Layout's: " .. tostring(lpv2 and lpv2.fitWhy))
				-- (a pixel of rounding allowed, run qbed7: 230 / 229)
				r:Verdict(dh and lh and math.abs(dh - lh) <= 1.5 and lh >= 220, ("Default and Layout: one stage height (%s, %s)"):format(
					tostring(dh and math.floor(dh)), tostring(lh and math.floor(lh))))
				r:Verdict(page and page.holder and page.holder.oneList and not page.holder.stateDropdown,
					"Layout: the one Preview list, as Default's")
				r:Verdict(ds and ls and math.abs(ds - ls) < 0.02, ("Default and Layout: the plate the same size (%s, %s)"):format(
					tostring(ds), tostring(ls)))
				-- (A part set Hidden goes from the preview too, and comes back: the user 2026-11-25, "i set
				-- level box to hidden and its still there?")
				local lcopy = page and page.holder and page.holder.gamePlate and page.holder.gamePlate.gameCopy
				local lbox = lcopy and lcopy.PlayerLevelDiffFrame
				if lbox then
					r:Set("styleOver_platePartLevel", "hide")
					if page.Redraw then page.Redraw() end
					r:Sleep(0.3)
					local gone = lbox:GetEffectiveAlpha() < 0.05
					r:Shot("Nameplate Layout, level box Hidden")
					r:Set("styleOver_platePartLevel", "row")
					if page.Redraw then page.Redraw() end
					r:Sleep(0.3)
					local back = lbox:GetEffectiveAlpha() > 0.9
					r:Verdict(gone and back, ("Layout: the level box Hidden leaves the preview, and comes back (%s, %s)")
						:format(tostring(gone), tostring(back)))
				end
				-- (Mirror: a switch that shows it, and twice is back exactly, the user 2026-11-26.)
				if ns.PlateLayoutMirror and page and page.holder and page.holder.gamePlate then
					r:Set("plateLayoutData", { all = { parts = { level = { x = 3 } } } })
					ns.PlateLayoutChanged()
					if page.Redraw then page.Redraw() end
					r:Sleep(0.3)
					local lay = ns.PlateLayoutEditing("all", true)
					ns.PlateLayoutMirror(lay, "level", page.holder.gamePlate)
					local mid = ns.PlateLayoutPart(lay, "level")
					local midX, midOn = mid and mid.x, mid and mid.mirrored
					ns.PlateLayoutChanged()
					if page.Redraw then page.Redraw() end
					r:Sleep(0.3)
					ns.PlateLayoutMirror(lay, "level", page.holder.gamePlate)
					local back = ns.PlateLayoutPart(lay, "level")
					-- (pointing at Mirrored changes nothing: no hover preview on it, the user 2026-11-26)
					local mprop
					for _, each in ipairs(Studio.Props(lf, "level")) do if each.prop.label == ns.L["Mirror"] then mprop = each.prop end end
					local mkey = mprop and Studio.KeyOf(mprop, "all")
					if mkey and Studio.ShowFor then
						Studio.ShowFor(lprev, mkey, "on")
						local still = ns.PlateLayoutPart(lay, "level")
						r:Verdict(still and still.x == 3 and not still.mirrored, ("Layout: pointing at Mirrored leaves it (x %s, mirrored %s)")
							:format(tostring(still and still.x), tostring(still and still.mirrored)))
					end
					r:Verdict(midOn and midX ~= 3 and back and back.x == 3 and not back.mirrored,
						("Layout: Mirror moves it (3 -> %s, mirrored %s) and back exactly (%s)"):format(tostring(midX),
						tostring(midOn), tostring(back and back.x)))
					ns.PlateLayoutChanged()
					if page.Redraw then page.Redraw() end
				end
				-- (Guides just over the Preview list, at its left, the user 2026-11-25.)
				local ud = page and page.holder and page.holder.unitDropdown
				local gl2, gb2, ul, ut = gb and gb:GetLeft(), gb and gb:GetBottom(), ud and ud:GetLeft(), ud and ud:GetTop()
				r:Verdict(gl2 and ul and math.abs(gl2 - ul) <= 2 and gb2 and ut and gb2 >= ut and gb2 - ut <= 6,
					("Layout: Guides over the Preview list, at its left (left %s / %s, bottom %s over %s)"):format(
					tostring(gl2 and math.floor(gl2)), tostring(ul and math.floor(ul)), tostring(gb2 and math.floor(gb2)), tostring(ut and math.floor(ut))))
				Steady("Layout", lprev, GamePlateOf(page and page.holder))
				-- (Layout off: its card inside the tabs' framed panel, clear of its edges, the user
				-- 2026-11-25 "no fit".)
				r:Set("plateLayout", false)
				if ns.PaintPageSwitches then ns.PaintPageSwitches() end
				r:Sleep(0.3)
				local box = ns.offCardBox
				local card = box and box:GetParent()
				local lpanel = led and led.holder:GetParent().pageTabs and led.holder:GetParent().pageTabs.panel
				local cl, pl = card and card:IsVisible() and box:GetLeft(), lpanel and lpanel:GetLeft()
				local ct, pt = box and box:GetTop(), lpanel and lpanel:GetTop()
				r:Verdict(cl and pl and cl >= pl + 5 and ct and pt and ct <= pt - 5,
					("Layout off: its card inside the panel (left %s in %s, top %s under %s)"):format(tostring(cl and math.floor(cl)),
					tostring(pl and math.floor(pl)), tostring(ct and math.floor(ct)), tostring(pt and math.floor(pt))))
				r:Shot("Nameplate Layout, off")
				r:Set("plateLayout", true)
				if ns.PaintPageSwitches then ns.PaintPageSwitches() end
				r:Sleep(0.2)
				r:Shot("Nameplate Layout")
			end
			-- (Smart: the page's one stage over the rows, as Default's, the user 2026-12-16 "we had it before where
			-- the previewer would start with our default row. then as you clicked it would adapt"; a row's drawer
			-- holds its settings only.)
			r:Probe("open Smart", ns.OpenOptions, "Nameplate Marks")
			r:Sleep(0.4)
			local grid = content and PageOf(content, "markGrid") and PageOf(content, "markGrid").markGrid
			r:Verdict(preview and preview:IsVisible(), "Smart: the stage is up over the rows")
			local stageLook = preview and preview.lookPreview
			r:Verdict(stageLook and stageLook.kind == "others", ("Smart: the stage starts on the Default row (%s)"):format(
				tostring(stageLook and stageLook.kind)))
			r:Shot("Smart, the stage on the Default row")
			local first = ns.TargetMarkOrder and ns.TargetMarkOrder()[1]
			if grid and grid.Open and first then
				grid.Open(first)
				preview:Pick(first) -- (what a click on the row does: PlateRowLook's Toggle)
				r:Sleep(0.6)
				r:Verdict(stageLook and stageLook.kind == first, ("Smart: a row picked, the stage shows it (%s, wanted %s)"):format(
					tostring(stageLook and stageLook.kind), tostring(first)))
				-- (Nothing cut off, the user 2026-11-25: the row's plate inside its stage, level box too.)
				local dr
				for _, child in ipairs({ grid:GetChildren() }) do
					if child:IsShown() and child.rowEditor then dr = child end
				end
				r:Verdict(dr ~= nil and dr.rowPreview == nil, "Smart row: its drawer has no previewer of its own")
				local copy = stageLook and stageLook.gamePlate and stageLook.gamePlate.gameCopy
				local lvl = copy and copy.PlayerLevelDiffFrame
				local lr, sr = lvl and lvl:IsVisible() and lvl:GetRight(), stageLook and stageLook:GetRight()
				r:Verdict(stageLook ~= nil and (not lr or (sr and lr * lvl:GetEffectiveScale() <= sr * stageLook:GetEffectiveScale() + 1)),
					("Smart: the row's plate inside the stage (level box right %s, stage right %s)"):format(
					tostring(lr and math.floor(lr * lvl:GetEffectiveScale())), tostring(sr and math.floor(sr * stageLook:GetEffectiveScale()))))
				-- (The click boxes on the stage's parts: each opens that row's look; the drawer's editor draws none.)
				local boxes = 0
				for _, spot in pairs(content.plateEditor and content.plateEditor.spots or {}) do
					if spot:IsShown() then boxes = boxes + 1 end
				end
				r:Verdict(boxes >= 2, ("Smart: the stage's parts have click boxes (%d)"):format(boxes))
				r:Verdict(dr and dr.rowEditor and dr.rowEditor.noSpots == true, "Smart row: its editor draws no boxes of its own")
				-- (Each row's grip to drag it, level with its tick box; no arrows.)
				local level, gripped = true, 0
				for _, grip in ipairs(grid.grips or {}) do
					if grip:IsVisible() then
						gripped = gripped + 1
						local _, gy = grip:GetCenter()
						local _, ry = grip:GetParent():GetCenter()
						if gy and ry and math.abs(gy - ry) > 1 then level = false end
					end
				end
				r:Verdict(gripped >= 2 and level, ("Smart: %d rows with a grip, each level with its row"):format(gripped))
				-- (Its settings boxed all round, the user 2026-11-26 "finish this rectangle".)
				local rowEd = dr and dr.rowEditor
				r:Verdict(rowEd and rowEd.box and rowEd.box:IsVisible(), "Smart row: its settings in a box of their own")
				Steady("Smart row", stageLook, GamePlateOf(stageLook))
				r:Shot("Smart Style, a row open")
			else
				r:Verdict(false, "Smart: no row to open")
			end
			-- (Cast Bars: the cast editor beside one plate casting, Bar · Colors · Spell name · Icon.)
			r:Probe("open Cast Bars", ns.OpenOptions, "Cast Bar Style")
			r:Sleep(0.5)
			local castHost
			for h in pairs(ns.StylePageHosts and ns.StylePageHosts() or {}) do
				if h.f == Studio.frames.cast and h:IsVisible() then castHost = h end
			end
			r:Verdict(castHost ~= nil, "Cast Bars: its editor shows")
			if castHost then
				local cp = castHost.preview
				-- (The preview's spot in the page: the preview itself pins to the top as the page scrolls.)
				local cspot = cp and (cp.stackSpot or cp)
				local cpr, chl = cspot and cspot:GetRight(), castHost.holder:GetLeft()
				r:Verdict(cpr and chl and chl >= cpr - 1, ("Cast Bars: the settings right of the stage (%s, %s)"):format(
					tostring(cpr and math.floor(cpr)), tostring(chl and math.floor(chl))))
				local ctabs = {}
				for _, t in ipairs(castHost.body.tabs or {}) do if t:IsShown() then ctabs[#ctabs + 1] = t.text and t.text:GetText() or "?" end end
				r:Verdict(#ctabs == 4, "Cast Bars: the parts as tabs: " .. table.concat(ctabs, ", "))
				-- (The game's own plate on its stage, casting, its health and cast bars even: the user
				-- 2026-11-25, "not even bars" on the drawn one.)
				local clp = cp and cp.lookPreview
				local ccopy = clp and clp.gamePlate and clp.gamePlate.gameCopy
				local hb = ccopy and ccopy.HealthBarsContainer and ccopy.HealthBarsContainer.healthBar
				local cb = ccopy and ccopy.CastBarsContainer and ccopy.CastBarsContainer.castBar
				r:Verdict(cb ~= nil and cb:IsVisible() and cp.samples and cp.samples[1] == cb,
					"Cast Bars: the game's plate on the stage, casting, the editor on its cast bar")
				local hl, hr = hb and hb:GetLeft(), hb and hb:GetRight()
				local bl, br = cb and cb:GetLeft(), cb and cb:GetRight()
				r:Verdict(hl and bl and math.abs(hl - bl) < 2 and math.abs(hr - br) < 2,
					("Cast Bars: health and cast bars even (%s-%s, %s-%s)"):format(tostring(hl and math.floor(hl)),
					tostring(hr and math.floor(hr)), tostring(bl and math.floor(bl)), tostring(br and math.floor(br))))
				-- (No Look from: every setting open, each its own or Default's, the user 2026-11-26 "it
				-- locks everything".)
				castHost:Pick("bar", "PLATE")
				r:Sleep(0.2)
				local lookFrom, greyed = false, 0
				for _, row in ipairs(castHost.body.shownRows or {}) do
					if row:IsShown() and row.prop.label == ns.L["Look from"] then lookFrom = true end
					if row:IsShown() and row.control and row.control.IsEnabled and not row.control:IsEnabled() then greyed = greyed + 1 end
				end
				r:Verdict(not lookFrom and greyed == 0, ("Cast Bars: no Look from, nothing greyed (%d greyed)"):format(greyed))
				-- (Its settings inside the tabs' framed panel, to their last row: they ran past its
				-- bottom, the user 2026-11-25.)
				local cpanel = castHost.holder:GetParent().pageTabs and castHost.holder:GetParent().pageTabs.panel
				-- (its box, 8 under the column, and a margin under that)
				local box2 = castHost.box or castHost.holder
				local hb2, pb2 = box2:GetBottom(), cpanel and cpanel:GetBottom()
				r:Verdict(hb2 and pb2 and hb2 >= pb2 + 4, ("Cast Bars: the settings end inside the panel (%s over %s)"):format(
					tostring(hb2 and math.floor(hb2)), tostring(pb2 and math.floor(pb2))))
				-- (Again after a part picked and back, as a player does: the Bar part the tallest.)
				castHost:Pick("colors", "PLATE")
				r:Sleep(0.3)
				castHost:Pick("bar", "PLATE")
				r:Sleep(0.3)
				local hb3, pb3 = box2:GetBottom(), cpanel and cpanel:GetBottom()
				r:Verdict(hb3 and pb3 and hb3 >= pb3 + 4, ("Cast Bars: still inside the panel after Colors and back (%s over %s)"):format(
					tostring(hb3 and math.floor(hb3)), tostring(pb3 and math.floor(pb3))))
				r:Verdict(cp and cp.backButton == nil and preview and preview.backButton == nil,
					"no scene button on the Default or Cast Bars stage (the user 2026-11-25)")
				-- (Scrolled to the bottom, the preview pinned at the top: the panel still past the
				-- settings' last row; the pin shortened the page, the user 2026-11-25 "why no fix?")
				local cscroll = cp and cp.pin and cp.pin.scroll
				local canvasC = castHost.holder:GetParent():GetParent()
				cscroll = cscroll or (canvasC and canvasC.GetVerticalScrollRange and canvasC)
				if cscroll and cscroll.GetVerticalScrollRange then
					cscroll:SetVerticalScroll(cscroll:GetVerticalScrollRange())
					r:Sleep(0.6)
					local hb4, pb4 = box2:GetBottom(), cpanel and cpanel:GetBottom()
					r:Verdict(hb4 and pb4 and hb4 >= pb4 + 4, ("Cast Bars: scrolled down, still inside the panel (%s over %s)"):format(
						tostring(hb4 and math.floor(hb4)), tostring(pb4 and math.floor(pb4))))
					r:Shot("Cast Bars, scrolled down")
					cscroll:SetVerticalScroll(0)
					r:Sleep(0.4)
				else
					r:Verdict(false, "Cast Bars: no scroll frame to scroll")
				end
				-- (Turned off, then back on from outside the title's switch: the switch says On again,
				-- the user 2026-11-25 "turning a tab back on doesnt show it on".)
				local chead = PageOf(castHost.holder, "mockHead") and PageOf(castHost.holder, "mockHead").mockHead
				if chead and ns.FlipPageSwitch then
					ns.FlipPageSwitch("Cast Bar Style")
					r:Sleep(0.3)
					ns.FlipPageSwitch("Cast Bar Style")
					if ns.PaintPageSwitches then ns.PaintPageSwitches() end
					r:Sleep(0.3)
					local on = not ns.PageSwitchOff("Cast Bar Style")
					r:Verdict(on, ("Cast Bars: off and back on, the page on again (page %s)"):format(on and "on" or "off"))
				end
				Steady("Cast Bars", cp, GamePlateOf(clp))
				r:Shot("Cast Bars")
			end
			-- (The Show in row: the Nameplates page's Style tab.)
			r:Probe("open Nameplates", ns.OpenOptions, "Nameplates")
			r:Sleep(0.4)
			r:Shot("Nameplates page (Show): its tabs")
		end },
		{ key = "model", title = "set, Undo, Redo, Reset", handsOff = true,
			proven = "stylestudio runs q66f9, q3c49 (2026-11-25)", run = function(r)
			local Studio = ns.Studio
			local f = Studio.frames.tooltips
			r:Set("tooltipStyle", true)
			local prop, part
			for _, each in ipairs(Studio.Props(f)) do
				if each.prop.key == "tooltipTextSize" then prop, part = each.prop, each.part end
			end
			local before = ns.db.tooltipTextSize
			Studio.Set(f, prop, nil, 1.3, part)
			r:Verdict(ns.db.tooltipTextSize == 1.3 and Studio.SourceOf(f, prop, nil) == "yours", "set 130%: yours")
			Studio.Undo()
			r:Verdict(ns.db.tooltipTextSize == before, "undo: back to " .. tostring(before))
			Studio.Redo()
			r:Verdict(ns.db.tooltipTextSize == 1.3, "redo: 130% again")
			local n = #Studio.ResetWrites("frame", f)
			local done = Studio.Reset("frame", f)
			r:Verdict(n >= 1 and done == n and #Studio.ResetWrites("frame", f) == 0, ("reset frame: %d counted, %d reset"):format(n, done))
		end },
		{ key = "looks", title = "a look as one step", handsOff = true,
			proven = "stylestudio runs q66f9, q3c49 (2026-11-25)", run = function(r)
			local Studio = ns.Studio
			local f = Studio.frames.tooltips
			local look
			for _, each in ipairs(f.looks or {}) do if each.id == "clean" then look = each end end
			if not look then r:Skip("no Clean look") return end
			local was = {}
			for key in pairs(look.values) do was[key] = ns.db[key] end
			local steps = #Studio.hist
			Studio.ApplyLook(f, look, nil)
			local all = true
			for key, value in pairs(look.values) do if ns.db[key] ~= value then all = false end end
			r:Verdict(all and #Studio.hist == steps + 1, "Clean applied in one step")
			Studio.Undo()
			local back = true
			for key, value in pairs(was) do if ns.db[key] ~= value then back = false end end
			r:Verdict(back, "one Undo puts every one back")
		end },
		{ key = "buttons", title = "every button clicked, and what it does", handsOff = true, run = function(r)
			r:Set("tooltipStyle", true)
			local ok, checks = pcall(ns.StyleStudioButtonChecks, true)
			r:Verdict(ok, "the clicks ran: " .. (ok and "yes" or tostring(checks)))
			for _, c in ipairs(ok and checks or {}) do r:Verdict(c[1], c[2]) end
			ns.OpenStyleStudio("tooltips")
			r:Shot("after the clicks", { behind = ns.StyleStudioWindow() })
			ns.StyleStudioWindow():Hide()
		end },
	},
})

-- /cine debug plategameholds (here, not a file of its own: a new file in CinematicDev.toc may need a game
-- restart, not known; this one loads already): the game's own nameplate settings picked on Nameplate Style's tabs
-- (Style/PlateHealthStyle.lua's ns.GAME_PLATE_SETTINGS, the plan 2026-12-10: "respect" versions).
-- Ledger: Tools/tests/plate-game-holds.md. Hands off but one Reload click.
--   1 probe: the game's row names, its style menu (NameplatesOverrides), our list from it, each
--     setting's flags and value.
--   2 hold: a tick and Plate size held; whether our tick write fires CVAR_UPDATE (and with what
--     name); a tick changed outside us (as the game's Options would) turns ours to The game's.
--   3 reload: held over a /reload.
--   4 after: what the game loaded (= what the logout saved: yours?), ours still picked (the game
--     didn't rewrite them at login), held again.
--   5 rows: each tab's new rows drawn, inside the page, over nothing; a shot each.
do

	local KEYS = {
		"styleGeneral", "handlePlateStyle", "plateAuras", "plateLayout", "plateMarks", "plateCastStyle", "stylePlate",
	}
	for _, entry in ipairs(ns.GAME_PLATE_SETTINGS or {}) do
		if entry.ticks then
			for _, tick in ipairs(entry.ticks) do KEYS[#KEYS + 1] = tick[2] end
		else
			KEYS[#KEYS + 1] = entry.key
		end
	end
	local GLOBALS = {
		"UNIT_NAMEPLATES_INFO_DISPLAY_CURRENT_HEALTH_PERCENT", "UNIT_NAMEPLATES_INFO_DISPLAY_CURRENT_HEALTH_VALUE",
		"UNIT_NAMEPLATES_INFO_DISPLAY_RARITY_ICON", "UNIT_NAMEPLATES_CAST_BAR_DISPLAY_HIGHLIGHT_IMPORTANT_CASTS",
		"UNIT_NAMEPLATES_CAST_BAR_DISPLAY_HIGHLIGHT_WHEN_CAST_TARGET", "UNIT_NAMEPLATES_THREAT_DISPLAY",
		"UNIT_NAMEPLATES_THREAT_DISPLAY_PROGRESSIVE", "UNIT_NAMEPLATES_THREAT_DISPLAY_FLASH",
		"UNIT_NAMEPLATES_THREAT_DISPLAY_HEALTHBAR_COLOR", "UNIT_NAMEPLATES_ENEMY_NPC_AURA_DISPLAY_BUFFS",
		"UNIT_NAMEPLATES_ENEMY_PLAYER_AURA_DISPLAY_BIG_DEBUFF", "UNIT_NAMEPLATES_DEBUFF_SCALE", "UNIT_NAMEPLATES_DEBUFF_PADDING",
		"UNIT_NAMEPLATES_STACK_ENEMY_UNITS", "UNIT_NAMEPLATES_SIMPLIFIED_MINUS_MOBS",
	}

	local function Bit(cvar, index)
		local ok, on = pcall(C_CVar.GetCVarBitfield, cvar, index)
		return ok and on
	end
	local function Host(frameId)
		local f = ns.Studio and ns.Studio.frames[frameId]
		for h in pairs(ns.StylePageHosts and ns.StylePageHosts() or {}) do
			if h.f == f and h:IsVisible() then return h end
		end
	end
	-- A page's new rows: opened, its part picked, each row there, shown, inside the page, over nothing.
	local function Rows(r, page, frameId, partId, keys, variant)
		r:Probe("open " .. page, ns.OpenOptions, page)
		local host
		for _ = 1, 10 do -- (a page made the first time it's needed: up to 3 s)
			r:Sleep(0.3)
			host = Host(frameId)
			if host then break end
		end
		if not r:Verdict(host ~= nil, page .. ": its editor shows") then return end
		host:Pick(partId, variant)
		r:Sleep(0.4)
		local canvas = host.f.pageCanvas
		for _, key in ipairs(keys) do
			local row
			for prop, each in pairs(host.body.rows or {}) do
				if prop.key == key then row = each end
			end
			if r:Verdict(row ~= nil and row:IsVisible(), ("%s: %s row drawn"):format(page, key)) then
				local text = row.label and row.label.GetText and row.label:GetText()
				r:Log(("%s: %s reads %q"):format(page, key, tostring(text)))
				local hits = r:Overlaps(row, canvas, row.label and { row.label } or nil)
				r:Verdict(#hits == 0, ("%s: %s over nothing (%s)"):format(page, key, table.concat(hits, ", ")))
				local right, edge = row:GetRight(), canvas and canvas:GetRight()
				r:Verdict(right and edge and right <= edge + 1, ("%s: %s inside the page (%s, %s)"):format(page, key,
					tostring(right and math.floor(right)), tostring(edge and math.floor(edge))))
			end
		end
		r:Shot(page .. " " .. partId, { behind = SettingsPanel })
	end

	ns.TestKit.Define({
		name = "plategameholds",
		key = "plateGameHoldsTest",
		title = "Game nameplate settings held",
		about = "the game's own nameplate settings picked on Nameplate Style's tabs: held, given back, rows; one Reload click",
		settings = KEYS,
		gamepad = false,
		files = { "Style/PlateHealthStyle.lua", "Style/Studio/Recipes.lua", "Plates/PlateQuickPage.lua" },
		context = function()
			local parts = {}
			for _, entry in ipairs(ns.GAME_PLATE_SETTINGS or {}) do
				parts[#parts + 1] = ("%s=%s"):format(entry.cvar, tostring(GetCVar(entry.cvar)))
			end
			return table.concat(parts, " ")
		end,
		steps = {
			{ key = "probe", proven = "plategameholds run q43fd: the game's names read, Forever's menu read, our list its 4", title = "the game's names, its style menu, each setting's flags", handsOff = true, run = function(r)
				for _, name in ipairs(GLOBALS) do r:Probe(name, function() return _G[name] end) end
				r:Probe("NameplatesOverrides", function() return type(_G.NameplatesOverrides) end)
				r:Probe("its style menu", function()
					local data = _G.NameplatesOverrides.GetNameplateStyleOptions()
					local out = {}
					for _, each in ipairs(data) do out[#out + 1] = tostring(each.value) .. ":" .. tostring(each.label or each.text) end
					return table.concat(out, ", ")
				end)
				local list = ns.GamePlateStyleChoices and ns.GamePlateStyleChoices(ns.db.stylePlate) or {}
				local values = {}
				for _, choice in ipairs(list) do values[#values + 1] = choice.value .. ":" .. choice.text end
				r:Log("our Nameplate style list: " .. table.concat(values, ", "))
				if not ns.isRetail then
					r:Verdict(#list == 4, ("our list is Forever's menu, 4 styles (%d)"):format(#list))
				end
				for _, entry in ipairs(ns.GAME_PLATE_SETTINGS) do
					r:Fields(entry.cvar, {
						value = function() return GetCVar(entry.cvar) end,
						default = function() return GetCVarDefault(entry.cvar) end,
						secure = function() return select(5, C_CVar.GetCVarInfo(entry.cvar)) end,
					})
				end
			end },
			{ key = "hold", proven = "plategameholds run q43fd: tick and size held, CVAR_UPDATE heard, outside change turned ours to The game's", title = "a tick and Plate size held; a tick changed outside Cinematic", handsOff = true, run = function(r)
				r:Set("styleGeneral", true)
				r:Set("handlePlateStyle", true)
				r:Set("plateAuras", true)
				local NPC = "nameplateEnemyNpcAuraDisplay"
				local buffs, debuffs = Bit(NPC, 1), Bit(NPC, 2)
				r:Log(("yours: creatures' buffs %s debuffs %s, size %s"):format(tostring(buffs), tostring(debuffs),
					tostring(GetCVar("nameplateSize"))))
				-- (Each picked the other way round from yours, so a write happens.)
				local updates = {}
				local watch = CreateFrame("Frame")
				watch:RegisterEvent("CVAR_UPDATE")
				watch:SetScript("OnEvent", function(_, _, name, value) updates[#updates + 1] = tostring(name) .. "=" .. tostring(value) end)
				local size = tonumber(GetCVar("nameplateSize")) == 5 and 4 or 5
				r:Set("plateGameNpcBuffs", buffs and "off" or "on")
				r:Set("plateGameSize", size)
				ns.ApplyStyleHolds()
				r:Sleep(0.5)
				r:Verdict(Bit(NPC, 1) == not buffs, "creatures' buffs as picked: " .. tostring(Bit(NPC, 1)))
				r:Verdict(Bit(NPC, 2) == debuffs, "your debuffs tick left alone: " .. tostring(Bit(NPC, 2)))
				r:Verdict(tonumber(GetCVar("nameplateSize")) == size, "size held: " .. tostring(GetCVar("nameplateSize")))
				r:Log("CVAR_UPDATE after our writes: " .. (#updates > 0 and table.concat(updates, "; ") or "none"))
				r:Probe("CVAR_UPDATE from our tick write", function()
					for _, each in ipairs(updates) do if each:lower():find(NPC:lower(), 1, true) then return each end end
					return "none"
				end)
				-- A tick changed outside Cinematic (as the game's Options do: the same call).
				r:Set("plateGameNpcDebuffs", debuffs and "off" or "on")
				ns.ApplyStyleHolds()
				r:Sleep(0.3)
				wipe(updates)
				C_CVar.SetCVarBitfield(NPC, 2, debuffs and true or false)
				r:Sleep(0.6)
				r:Log("CVAR_UPDATE after the outside write: " .. (#updates > 0 and table.concat(updates, "; ") or "none"))
				r:Verdict(ns.db.plateGameNpcDebuffs == "game", "the outside change turned ours to The game's: "
					.. tostring(ns.db.plateGameNpcDebuffs))
				r:Verdict(Bit(NPC, 2) == debuffs, "the outside change stands: " .. tostring(Bit(NPC, 2)))
				r:Verdict(Bit(NPC, 1) == not buffs, "the other held tick still held: " .. tostring(Bit(NPC, 1)))
				watch:UnregisterAllEvents()
				CinematicDB.plateGameHoldsYours = { buffs = buffs, size = GetCVar("nameplateSize") ~= nil
					and ns.db.savedCVars and ns.db.savedCVars.nameplateSize or nil, heldSize = size }
				r:Log(("kept for after the reload: yours buffs %s size %s, held size %s"):format(tostring(buffs),
					tostring(CinematicDB.plateGameHoldsYours.size), tostring(size)))
			end },
			{ key = "reload", proven = "plategameholds run q43fd: reload picked up", title = "held over a /reload", run = function(r)
				r:WaitFor("Reload: Cinematic gives yours back at logout and takes its picks again at login",
					{ check = function() return false end, buttons = { { kind = "reload" } } })
			end },
			{ key = "after", proven = "plategameholds run q43fd: logout saved yours (size 3), ours still picked, held again", title = "what the logout saved; ours still picked and held again", handsOff = true, run = function(r)
				local kept = CinematicDB.plateGameHoldsYours
				if not kept then return r:Skip("step 2 didn't run before the reload") end
				local NPC = "nameplateEnemyNpcAuraDisplay"
				local at = ns.gamePlateAtLoad or {}
				r:Log(("as the game loaded them: size %s, %s %s"):format(tostring(at.nameplateSize), NPC, tostring(at[NPC])))
				if kept.size ~= nil then
					r:Verdict(tostring(at.nameplateSize) == tostring(kept.size), ("the logout saved your size (%s, yours %s)"):format(
						tostring(at.nameplateSize), tostring(kept.size)))
				end
				r:Verdict(ns.db.plateGameSize ~= "game" and ns.db.plateGameNpcBuffs ~= "game",
					("ours still picked after login (size %s, buffs %s)"):format(tostring(ns.db.plateGameSize),
						tostring(ns.db.plateGameNpcBuffs)))
				r:Sleep(1)
				r:Verdict(tonumber(GetCVar("nameplateSize")) == kept.heldSize, "size held again: " .. tostring(GetCVar("nameplateSize")))
				r:Verdict(Bit(NPC, 1) == not kept.buffs, "creatures' buffs held again: " .. tostring(Bit(NPC, 1)))
				CinematicDB.plateGameHoldsYours = nil
			end },
			{ key = "rows", proven = "plategameholds run qa68c: every tab's rows drawn, inside, over nothing; shots reviewed", title = "each tab's new rows: drawn, inside, over nothing", handsOff = true, run = function(r)
				r:Set("styleGeneral", true)
				r:Set("handlePlateStyle", true)
				r:Set("plateAuras", true)
				r:Set("plateCastStyle", true)
				r:Set("plateLayout", true)
				r:Set("plateMarks", true)
				Rows(r, "Nameplate Style", "plates", "bar", { "plateGameSize" })
				Rows(r, "Nameplate Quick", "platequick", "parts",
					{ "plateGameInfoPercent", "plateGameInfoValue", "plateGameInfoRarity" })
				Rows(r, "Nameplate Auras", "plateauras", "creatures", { "plateGameNpcBuffs", "plateGameNpcDebuffs", "plateGameNpcCrowd" })
				Rows(r, "Nameplate Auras", "plateauras", "size", { "plateGameAuraScale", "plateGameDebuffPadding" })
				Rows(r, "Cast Bar Style", "cast", "icon", { "plateGameCastImportant", "plateGameCastAtYou" }, "PLATE")
				if not ns.isRetail then
					Rows(r, "Nameplate Layout", "platelayout", "gameStacking", { "plateGameStackEnemy", "plateGameSimpleMinor" }, "all")
				end
				r:Probe("open Nameplate Marks", ns.OpenOptions, "Nameplate Marks")
				r:Sleep(0.8)
				local drops = ns.plateThreatDrops or {}
				-- (In view first: below the rows grid, out of run q43fd's shot. Checked against the page's
				-- scroll area: their parent is Smart's 1x1 holder, whose edge run q43fd measured.)
				local first = drops.plateGameThreatProgressive
				local scroll = first and first:GetParent()
				while scroll and not scroll.SetVerticalScroll do scroll = scroll:GetParent() end
				if first and scroll then
					local content = scroll.GetScrollChild and scroll:GetScrollChild()
					local top, frameTop = content and content:GetTop(), first:GetTop()
					if top and frameTop then
						scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange() or 0, top - frameTop - 120)))
					end
					r:Sleep(0.3)
				end
				for _, key in ipairs({ "plateGameThreatProgressive", "plateGameThreatFlash", "plateGameThreatBar" }) do
					local drop = drops[key]
					if r:Verdict(drop and drop:IsVisible(), "Smart: " .. key .. " drawn") then
						local hits = r:Overlaps(drop, scroll or drop:GetParent())
						r:Verdict(#hits == 0, ("Smart: %s over nothing (%s)"):format(key, table.concat(hits, ", ")))
					end
				end
				r:Shot("Nameplate Marks aggro rows", { behind = SettingsPanel })
				r:Probe("open Style Themes", ns.OpenOptions, "Style Themes")
				r:Sleep(0.6)
				r:Shot("Style Themes", { behind = SettingsPanel })
				ns.TestKit.CloseSettings()
			end },
			{ key = "preview", proven = "plategameholds run q94c4: all 11 settings shown and given back; padding as the gap; shots reviewed", title = "the preview follows each game setting, picked and let go", handsOff = true, run = function(r)
				if ns.isRetail then return r:Skip("retail draws its own preview plate, not the game's copy") end
				for _, key in ipairs({ "styleGeneral", "handlePlateStyle", "plateAuras", "plateCastStyle", "plateMarks" }) do
					r:Set(key, true)
				end
				r:Set("plateLayout", false) -- (yours could move the debuff row: Padding read where the game puts it)
				r:Probe("open Nameplate Style", ns.OpenOptions, "Nameplate Style")
				local holder
				for _ = 1, 10 do
					r:Sleep(0.3)
					for _, each in ipairs(ns.PlateGuideHolders and ns.PlateGuideHolders() or {}) do
						if each:IsVisible() and each.gamePlate and each.gamePlate.gameCopy then holder = each end
					end
					if holder then break end
				end
				if not r:Verdict(holder ~= nil, "the Default tab's preview, the game's plate copy") then return end
				local plate = holder.gamePlate
				local copy = plate.gameCopy
				local bar, castBar, auras = copy.HealthBarsContainer.healthBar, copy.CastBarsContainer.castBar, copy.AurasFrame
				local function Number(v) return v and math.floor(v * 100 + 0.5) / 100 end
				local function Refit()
					if holder.fitW then ns.PlatePreviewFit(holder, holder.fitW, holder.fitH, holder.fitLift) else holder:Refresh() end
				end
				local function Texts()
					local out = {}
					for _, text in ipairs({ bar.Text, bar.LeftText, bar.RightText }) do
						if text and text:IsVisible() and (text:GetText() or "") ~= "" then out[#out + 1] = text:GetText() end
					end
					return #out > 0 and table.concat(out, "|") or "none"
				end
				-- { key, its states, what's read, a value other than now's (numbers; ticks turn the other way) }
				local CASES = {
					{ "plateGameSize", {}, function() return ("%s x %s"):format(Number(plate:GetWidth()), Number(plate:GetHeight())) end,
						function() return tonumber(GetCVar("nameplateSize")) == 5 and 2 or 5 end },
					{ "plateGameAuraScale", { debuffs = true }, function() return tostring(Number(auras.auraItemScale)) end,
						function() return (tonumber(GetCVar("nameplateAuraScale")) or 1) >= 1.25 and 0.8 or 1.4 end },
					-- (The gap you see, the debuff row's bottom over the name's top in the plate's own units, and every
					-- anchor the row has: run q2a48 read only its first point's offset, 1 -> 0 for a pick of 30, which
					-- the preview's own lift (PlatePreviewFit's debuffLift) may have set, so it proved nothing.)
					{ "plateGameDebuffPadding", { debuffs = true }, function()
						local row = auras.DebuffListFrame
						local points = {}
						for i = 1, row:GetNumPoints() do
							local point, rel, relPoint, x, y = row:GetPoint(i)
							points[#points + 1] = ("%s>%s.%s %s,%s"):format(tostring(point), rel == copy.name and "name"
								or rel == bar and "bar" or tostring(rel and rel.GetName and rel:GetName() or rel), tostring(relPoint),
								tostring(Number(x)), tostring(Number(y)))
						end
						r:Log("debuff row anchors: " .. table.concat(points, "; ") .. " lift " .. tostring(holder.debuffLift))
						local bottom, top, scale = row:GetBottom(), copy.name:GetTop(), row:GetEffectiveScale() / copy.name:GetEffectiveScale()
						return tostring(bottom and top and Number(bottom * scale - top) or "unread")
					end, function() return (tonumber(GetCVar("nameplateDebuffPadding")) or 0) >= 20 and 0 or 30 end },
					{ "plateGameCastImportant", { casting = true, important = true }, function() return tostring(castBar.highlightImportantCasts) end },
					{ "plateGameCastAtYou", { casting = true, atyou = true }, function() return tostring(castBar.highlightWhenCastTarget) end },
					{ "plateGameThreatBar", { aggro = true }, function() return tostring(copy.displayThreatHealthBarColor) end },
					{ "plateGameThreatFlash", { aggro = true }, function() return tostring(copy.displayAggroFlash) end },
					{ "plateGameInfoPercent", {}, Texts },
					{ "plateGameInfoRarity", { elite = true }, function() return tostring(copy.ClassificationFrame:IsShown()) end },
					{ "plateGameNpcDebuffs", { debuffs = true }, function() return tostring(auras.DebuffListFrame:IsShown()) end },
					{ "plateGameNpcBuffs", { buffs = true }, function() return tostring(auras.BuffListFrame:IsShown()) end },
				}
				local entryOf = {}
				for _, entry in ipairs(ns.GAME_PLATE_SETTINGS or {}) do
					for _, tick in ipairs(entry.ticks or {}) do entryOf[tick[2]] = { entry.cvar, tick[1] } end
				end
				local keptStates, keptSample = holder.states, holder.sample
				for _, case in ipairs(CASES) do
					local key, states, Read, Other = case[1], case[2], case[3], case[4]
					holder.states, holder.sample = {}, 1 -- (the hostile creature)
					for state, on in pairs(states) do holder.states[state] = on end
					Refit()
					r:Sleep(0.4)
					local before = Read()
					local want
					if Other then
						want = Other()
					else
						local tick = entryOf[key]
						want = tick and ns.GamePlateTick(tick[1], tick[2]) and "off" or "on"
					end
					-- (Picked as its row does: our setting, then the holds; the preview isn't told: the
					-- copy's watch hears the game's setting change and draws it again the next frame.)
					r:Set(key, want)
					ns.ApplyStyleHolds()
					r:Sleep(0.5)
					local picked = Read()
					r:Verdict(picked ~= before, ("%s picked %s: the preview shows it (%s -> %s)"):format(key, tostring(want),
						tostring(before), tostring(picked)))
					r:Shot("preview " .. key, { behind = holder })
					r:Set(key, "game")
					ns.ApplyStyleHolds()
					r:Sleep(0.5)
					local back = Read()
					r:Verdict(back == before, ("%s let go: the preview back to yours (%s)"):format(key, tostring(back)))
				end
				holder.states, holder.sample = keptStates, keptSample
				Refit()
				ns.TestKit.CloseSettings()
			end },
			{ key = "hugefit", title = "the preview at Huge: the plate inside its stage, the height label clear of the bar", handsOff = true, run = function(r)
				if ns.isRetail then return r:Skip("retail draws its own preview plate, not the game's copy") end
				r:Set("styleGeneral", true)
				r:Set("handlePlateStyle", true)
				r:Probe("open Nameplate Style", ns.OpenOptions, "Nameplate Style")
				local holder
				for _ = 1, 10 do
					r:Sleep(0.3)
					for _, each in ipairs(ns.PlateGuideHolders and ns.PlateGuideHolders() or {}) do
						if each:IsVisible() and each.gamePlate and each.gamePlate.gameCopy then holder = each end
					end
					if holder then break end
				end
				if not r:Verdict(holder ~= nil, "the Default tab's preview, the game's plate copy") then return end
				local copy = holder.gamePlate.gameCopy
				local bar = copy.HealthBarsContainer.healthBar
				local guidesWere = ns.plateGuidesOn
				ns.PlateGuidesSet(true) -- (the label checked even if you keep the guides off; yours back below)
				local function Edge(frame, side)
					local v = side == "left" and frame:GetLeft() or frame:GetRight()
					return v and v * frame:GetEffectiveScale()
				end
				-- (Yours, then Huge (run q94c4's shot: the "21 px" words on the bar's end), then Small.)
				for _, size in ipairs({ "game", 5, 1 }) do
					r:Set("plateGameSize", size)
					ns.ApplyStyleHolds()
					r:Sleep(0.6)
					local label = holder.guides and holder.guides.tallText
					local stageL, stageR = Edge(holder, "left"), Edge(holder, "right")
					local barL, barR = Edge(bar, "left"), Edge(bar, "right")
					r:Log(("size %s: plate %.1f wide, bar %.0f..%.0f, stage %.0f..%.0f, fit %s"):format(tostring(size),
						holder.gamePlate:GetWidth(), barL or -1, barR or -1, stageL or -1, stageR or -1, tostring(holder.fitWhy)))
					r:Verdict(barL and stageL and barL >= stageL + 4 and barR <= stageR - 4,
						("size %s: the bar inside the stage (%.0f..%.0f in %.0f..%.0f)"):format(tostring(size), barL or -1, barR or -1,
							stageL or -1, stageR or -1))
					if label and label:IsVisible() then
						-- (Clear = left of the bar, or above or below it: with no room to its left the guides put the
						-- words over the line's top (PlaceGuides), beside the bar's corner, not on it. Run qf90d checked
						-- left-right only and failed two shots that show the label clear.)
						local e, be = label:GetEffectiveScale(), bar:GetEffectiveScale()
						local labelR, labelB, labelT = Edge(label, "right"), label:GetBottom() * e, label:GetTop() * e
						local barB, barT = bar:GetBottom() * be, bar:GetTop() * be
						local clear = labelR <= barL or labelB >= barT or labelT <= barB
						r:Verdict(clear, ("size %s: the height label (%s) clear of the bar (label right %.0f, %.0f..%.0f high; bar left %.0f, %.0f..%.0f high)"):format(
							tostring(size), tostring(label:GetText()), labelR, labelB, labelT, barL or -1, barB, barT))
					else
						r:Log(("size %s: the height label not shown (guides off?)"):format(tostring(size)))
					end
					r:Shot("preview at size " .. tostring(size), { behind = holder })
				end
				ns.PlateGuidesSet(guidesWere)
				ns.TestKit.CloseSettings()
			end },
		},
	})
end
