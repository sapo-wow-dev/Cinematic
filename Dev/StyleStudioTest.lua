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
		{ key = "editors", title = "the editor on Range Hint", handsOff = true,
			proven = "stylestudio run qefd7 (2026-11-30): Layout and Range Hint editors shown, parts picked",
			run = function(r)
			local Studio = ns.Studio
			for _, each in ipairs({ { "Range Hint Style", "range" } }) do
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
		},
	})
end
