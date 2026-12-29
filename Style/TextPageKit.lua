-- Cinematic: what Combat Text and its Text on You page share (Style/CombatTextMenu.lua, Style/SelfTextMenu.lua): the
-- stage that plays, the lines and rows under it, going round with Back, Undo. The mock the user OK'd 2026-12-25:
-- Tools/combat-text-one-page-mock.src.html. The pieces: Style/RowKit.lua.
-- Cost: frames made the first time a view is opened, kept; the stage's own clock runs only while the page is up.
local _, ns = ...
ns.Module("style", function()
local K = ns.RowKit
if not K then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK, Same = ns.LOOK_C, K.Same
local WIDTH, HEAD, PART_H, TITLE_H = K.WIDTH, K.HEAD, K.PART_H, K.TITLE_H
local STAGE = 180 -- (taller than the other pages' 140: the room its two tabs had, the user 2026-12-28)
local CLEAR = { 0, 0, 0, 0 }
local T = { STAGE = STAGE }
ns.TextPageKit = T

local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
T.DB = DB
-- A saved key as it is (nil too), so Undo puts back exactly what was there.
local raws = {}
function T.Raw(key)
	local field = raws[key]
	if not field then
		field = { saved = key, noHover = true, get = function() return DB()[key] end, set = function(value) DB()[key] = value end }
		raws[key] = field
	end
	return field
end
local Raw = T.Raw
function T.Value(key)
	local value = DB()[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
function T.NameIn(list, value)
	for _, option in ipairs(list) do
		local each = option.value
		if each == nil then each = option[1] end
		if Same(each, value) then return option.text or option[2] end
	end
	return tostring(value)
end
function T.Words(options)
	local list = {}
	for i, option in ipairs(options) do list[i] = { option[1], L[option[2]] } end
	return list
end
-- The fonts, the game's first; first: a word before them ("Default").
function T.Fonts(first)
	local list = { { value = "game", text = L["The game's"] } }
	if first then table.insert(list, 1, { value = first, text = L["Default"] }) end
	for _, each in ipairs(ns.StyleFontChoices()) do if each.value ~= "game" then list[#list + 1] = each end end
	return list
end
-- A row on a plain setting of the page's own.
function T.Plain(key, row)
	row.key = key
	row.get = function() return T.Value(key) end
	row.write = function(value) return { { Raw(key), value } } end
	row.def = function() return Studio.ProfileDefault(key) end
	return row
end

-- The page. spec: page, title, intro, tip (Experimental's), key (its switch), frame (its Studio frame);
-- back: the page over it, its first view under "< Name"; card(P, root): a box of its own under the first view's, working
-- with the page off too (nil: none here);
-- stage(P, stage) makes P.Restart(), P.Advance(dt), P.Under() -> a place to open; views[t](P, page, view): a page's
-- parts; Title(view), Hot(id): a line pointed at; reset(); stands(P, Stand).
function T.New(spec)
	local P = { PAGE = spec.page, stack = { { t = "home" } }, pages = {}, spec = spec, playing = true, find = "" }
	local function Title() return L[spec.title] end
	function P.View() return P.stack[#P.stack] end
	function P.On() return ns.StyleOn(spec.key, DB()) end
	local function Frame() return Studio.frames[spec.frame] end

	-- What's only pointed at or dragged: written just while the stage draws, then put back.
	function P.With(fn, ...)
		local peek = P.peek
		if not peek then return fn(...) end
		local was = {}
		for i = 1, #peek do
			was[i] = peek[i][1].get()
			peek[i][1].set(peek[i][2])
		end
		local ok, err = pcall(fn, ...)
		for i = #peek, 1, -1 do peek[i][1].set(was[i]) end
		if not ok then error(err, 0) end
	end
	function P.Peek(list)
		if not list and not P.peek then return end
		P.peek = list
		P.Restart()
	end
	-- One change: one Undo step, the real text and the page drawn again (the Studio frame's refresh).
	function P.Write(words, list)
		P.peek = nil
		if list and #list > 0 then Studio.Apply(Frame(), Title() .. ns.DOT .. words, list) end
		P.Draw()
	end

	-- Rows: each reads and writes for itself (get, write, def, own, clear).
	local api = { ownTip = L["Only this one's. Click for the usual."], controls = {} }
	function api.Now(row) return row.get and row.get() end
	function api.Default(row) return row.def and row.def() end
	function api.Pick(row, value, words)
		if row.ask and row.ask(value) then return P.Draw() end
		if not words then
			if type(value) == "number" then
				words = ("%g"):format(math.floor(value * (row.scale or 1) * 10 + 0.5) / 10) .. (row.unit and " " .. row.unit or "")
			elseif type(value) == "boolean" then
				words = value and L["On"] or L["Off"]
			else
				words = type(value) == "string" and row.options and T.NameIn(row.options(), value) or ""
			end
		end
		P.Write(L[row.l] .. " > " .. words, row.write(value))
	end
	function api.Slid(row, value) P.Peek(value ~= nil and row.write(value) or nil) end
	function api.Has(row) return not row.has or row.has() end
	function api.Off() return false end
	function api.Own(row) return row.own and row.own() end
	function api.Follow(row) P.Write(L[row.l] .. " > " .. L["Default"], row.clear()) end
	-- (A word typed: Enter or clicking away keeps it, Esc doesn't.)
	function api.controls.word(frame, row)
		local e = T.EditBox(frame, 190, row.hint())
		e:SetMaxLetters(24)
		local function Keep()
			local words = e:GetText():match("^%s*(.-)%s*$")
			if words ~= (row.get() or "") then api.Pick(row, words, words) end
		end
		e:SetScript("OnEnterPressed", e.ClearFocus)
		e:SetScript("OnEscapePressed", function(self) self:SetText(row.get() or "") self:ClearFocus() end)
		e:HookScript("OnEditFocusLost", Keep)
		return e, function(value) if not e:HasFocus() then e:SetText(value or "") end end
	end
	local MakeRows = K.Rows(api)

	-- (A choice pointed at shows on the stage. row.dead(value): one that can't be picked now; row.tips[value].)
	local function Buttons(box)
		for _, frame in ipairs(box.rows) do
			local row = frame.row
			for _, button in ipairs(frame.control.buttons or frame.control.dots or {}) do
				if not button.peeks then
					button.peeks = true
					button:HookScript("OnEnter", function(self)
						if self.value ~= nil and not row.ask and not self.more then api.Slid(row, self.value) end
					end)
					button:HookScript("OnLeave", function() P.Peek(nil) end)
					if row.tips then C.Tip(button, function(self) return row.tips[self.value] end) end
				end
				if row.dead then
					local dead = row.dead(button.value) and true or false
					button:EnableMouse(not dead)
					button:SetAlpha(dead and 0.35 or 1)
				end
			end
		end
	end
	-- The rows in a page's box (parent), y down it. Gives a function: drawn again, how high it is now.
	function P.Rows(parent, y, rows)
		local box = MakeRows(parent, y, rows, function(row) P.Open(row.to, P.View().r) end)
		ns.RoundBox(box, CLEAR, CLEAR, 8) -- (the page's one box is round them)
		return function()
			local n = box:Refresh()
			Buttons(box)
			for _, frame in ipairs(box.rows) do
				frame.settingKey = frame.row.key
			end
			return n * K.ROW_H
		end, box
	end

	-- Lines that open something: list() gives each { name, to = view, r = whose, click, sum, dots, on = its switch, set(on),
	-- own, clear(), icon, color, dead, hot = what the stage plays while it's pointed at, tail }.
	function P.Lines(column, list, most)
		local made = {}
		-- (Two makes at a place: with a switch and without, a summary's room is its line's own.)
		local function Get(i, switched)
			local key = (switched and "s" or "n") .. i
			if made[key] then return made[key] end
			local line
			line = K.Line(column, i, PART_H, "", function()
				local item = line.item
				if item.click then item.click() else P.Open(item.to, item.r) end
			end, switched and function(on) line.item.set(on) end or nil)
			line.own = K.Own(line, L["Only this one's. Click for the usual."], function()
				P.Write(line.item.name .. " > " .. L["Default"], line.item.clear())
			end)
			line.icon = line:CreateTexture(nil, "ARTWORK")
			line.icon:SetSize(20, 20)
			line.icon:SetPoint("LEFT", 14, 0)
			line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			line.onHover = function(on)
				local item = line.item
				if not item then return end
				if not on and item.color then line.name:SetTextColor(item.color[1], item.color[2], item.color[3]) end
				if item.hot then P.Point(on and item.hot or nil) end
			end
			made[key] = line
			return line
		end
		local out = { made = made }
		function out.Refresh()
			local items = list()
			for _, line in pairs(made) do line:Hide() end
			out.now = {}
			for i = 1, math.min(#items, most or #items) do
				local item = items[i]
				local line = Get(i, item.set ~= nil)
				line.item = item
				line.settingKey = item.key
				line.icon:SetShown(item.icon ~= nil)
				if item.icon then line.icon:SetTexture(item.icon) end
				line.inset, line.sumRoom = item.icon and 40 or nil, item.sumRoom
				line.name:ClearAllPoints()
				line.name:SetPoint("LEFT", line.inset or 14, 0)
				line.name:SetText(item.name)
				local color = item.color or { 1, 1, 1 }
				line.name:SetTextColor(color[1], color[2], color[3])
				line.arrow:SetText(item.tail or ">")
				if item.set then line.switch:SetValue(item.on) end
				line:SetSummary(item.sum, item.dots)
				-- (Some languages' words too long for the line: the short ones.)
				if item.short and (line.sum:GetWidth() + 0.5 < (line.sum.GetUnboundedStringWidth or line.sum.GetStringWidth)(line.sum)) then
					line:SetSummary(item.short, item.dots)
				end
				line.own:SetShown(item.own and true or false)
				line:SetAlpha(item.dead and 0.4 or 1)
				line:EnableMouse(not item.dead)
				line.own:EnableMouse(not item.dead)
				if item.set then line.switch:EnableMouse(not item.dead) end
				line:Show()
				out.now[i] = line
			end
			return math.min(#items, most or #items) * PART_H
		end
		return out
	end

	-- Two columns of lines from one list, the first half left.
	function P.Pair(box, y, list, most)
		local cols, half = {}, nil
		local items = {}
		for side = 1, 2 do
			cols[side] = P.Lines(K.Column(box, y, 10, side == 1 and 0 or K.COL_X, K.COL_W), function()
				local out = {}
				for i = side == 1 and 1 or half + 1, side == 1 and half or #items do out[#out + 1] = items[i] end
				return out
			end)
		end
		return function()
			items = list()
			for i = #items, (most or #items) + 1, -1 do items[i] = nil end
			half = math.ceil(#items / 2)
			local h = cols[1].Refresh()
			cols[2].Refresh()
			return h
		end
	end

	-- Going round -------------------------------------------------------------------------------------------
	local KeysOn, KeysOff = function() end, function() end
	local function Went()
		C.CloseList()
		P.hot, P.peek, P.page = nil, nil, 1
		if #P.stack > 1 then KeysOn() else KeysOff() end
		P.Draw()
	end
	function P.Open(t, r)
		if t ~= "home" then
			P.stack[#P.stack + 1] = { t = t, r = r }
			if t == "add" then P.find = "" end
		end
		Went()
	end
	function P.Back()
		if #P.stack > 1 then P.stack[#P.stack] = nil end
		Went()
	end
	function P.Home()
		P.stack = { { t = "home" } }
		Went()
	end
	-- A line pointed at: the stage plays it alone. (On the stage: its line under it lit.)
	function P.Point(id)
		if P.hot == id then return end
		P.hot = id
		P.Restart()
	end
	function P.Light(id)
		if P.lit == id then return end
		P.lit = id
		local home = P.pages["home|"]
		for _, line in ipairs(home and home.parts and home.parts.now or {}) do
			local on = id and line.item.holds and line.item.holds(id)
			line.name:SetTextColor(1, on and 0.82 or 1, on and 0 or 1)
		end
	end
	function P.NewPage(view)
		local page = CreateFrame("Frame", nil, P.under)
		page:SetAllPoints()
		page.view = view
		page.searchSkip = view.t ~= "home" -- (the stands say them)
		if view.t ~= "home" then page.head = K.Head(page, P.Back)
		elseif spec.back then
			-- (On the page's frame, over the shield: the way back works, and looks it, while the page is off.)
			local over = CreateFrame("Frame", nil, P.root)
			over:SetAllPoints(P.under)
			over:SetFrameLevel(P.shield:GetFrameLevel() + 5)
			page.head = K.Head(over, function() ns.ShowHubPage(spec.back) end)
			page:SetScript("OnShow", function() over:Show() end)
			page:SetScript("OnHide", function() over:Hide() end)
		end
		return page
	end
	function P.Draw()
		if not (P.under and P.under:IsVisible()) then return end
		local view = P.View()
		if spec.gone and spec.gone(view) then return P.Back() end
		local key = view.t .. "|" .. (view.r or "")
		local page = P.pages[key]
		if not page then
			page = P.NewPage(view)
			spec.views[view.t](P, page, view)
			P.pages[key] = page
		end
		for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
		page:Show()
		page:Refresh()
		local on = P.On()
		P.under:SetAlpha(on and 1 or 0.4)
		P.shield:SetShown(not on)
		P.note:SetShown(not on)
		if P.card then
			P.card:SetShown(view.t == "home")
			if view.t == "home" then P.card.Refresh() end
		end
		local last = Studio.CanUndo()
		P.undo:SetShown(on and last ~= nil and last:find(Title() .. ns.DOT, 1, true) == 1)
		P.play:SetShown(on)
		P.play:Say(P.playing and L["Stop"] or L["Play"])
		P.Restart()
	end

	-- The page itself -----------------------------------------------------------------------------------------
	function P.Create(kit)
		local canvas, content = kit.CreateScrollPage()
		canvas:Hide()
		P.canvas, P.content = canvas, content
		content.fitTail = 0
		content.showsOff = true -- (off: itself, paler, not the "is off" card, which would cover Text on You's box)
		local title = kit.Label(content, "GameFontNormalLarge", Title())
		-- (No tab over it: the top line names it and has its On/Off, as on every frame's one look.)
		local top = ns.PageTabs(content, { { L[spec.name], spec.page, L[spec.intro] } }, 1)
		title:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 8, -14)
		content.titleInside = true -- (its hidden title stays in the page: ns.DropPageHeader)
		local intro = kit.PageIntro(content, title, L[spec.intro])
		local function Changed()
			local f = Frame()
			if f and f.refresh then f.refresh() end
			P.Draw()
		end
		local switch = kit.PageSwitch(content, spec.key, L["Enable Page"], L[spec.switchTip], intro, Changed)
		ns.MockPageHeader(content, spec.page, title, intro, switch)
		-- (Everything below is made the first time the page is needed: Options.lua's lazyPages.)
		local function MakeBody()
			local root = CreateFrame("Frame", nil, content)
			root:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -15)
			root:SetSize(WIDTH, STAGE + K.GAP + 343) -- (the tallest view's 342: no scroll bar)
			P.root = root
			local stage = CreateFrame("Button", nil, root)
			stage:SetPoint("TOPLEFT")
			stage:SetSize(WIDTH, STAGE)
			stage.zoomSkip = true
			if stage.SetClipsChildren then stage:SetClipsChildren(true) end
			ns.LookDStage(stage)
			P.stage = stage
			local over = CreateFrame("Frame", nil, stage)
			over:SetAllPoints()
			over:SetFrameLevel(stage:GetFrameLevel() + 60)
			P.over = over
			spec.stage(P, stage)
			-- (What's quiet in its corners.)
			function P.Corner(words, point, x, onClick)
				local b = CreateFrame("Button", nil, over)
				b.words = K.Text(b, "GameFontHighlightSmall", "", "LEFT", 4, LOOK.SOFT)
				function b:Say(text)
					self.words:SetText(text)
					self:SetSize(self.words:GetStringWidth() + 8, 22)
				end
				b:Say(words)
				b:SetPoint(point, x, point:find("TOP") and -4 or 4)
				b:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
				b:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
				b:SetScript("OnClick", onClick)
				return b
			end
			P.undo = P.Corner(L["Undo"], "TOPLEFT", 10, function()
				Studio.Undo()
				P.Draw()
			end)
			P.play = P.Corner(L["Stop"], "TOPRIGHT", -10, function()
				P.playing = not P.playing
				P.Draw()
			end)
			if spec.corners then spec.corners(P) end
			-- (While the page is off, by its switch or one over it: how the game's own looks, one moment of it.)
			P.note = K.Text(over, "GameFontHighlightSmall", L["Off"] .. ": " .. L["The game's"]:lower(), "TOPLEFT", 14, { 1, 0.55, 0.3 })
			P.note:ClearAllPoints()
			P.note:SetPoint("TOPLEFT", 14, -9)
			P.note.searchSkip = true
			stage:SetScript("OnClick", function()
				if not P.On() then return end
				local t, r = P.Under()
				if t and P.View().t == "home" then P.Open(t, r) elseif P.View().t ~= "home" then P.Home() end
			end)
			local under = CreateFrame("Frame", nil, root)
			under:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -K.GAP)
			under:SetPoint("BOTTOMRIGHT")
			P.under = under
			P.shield = CreateFrame("Button", nil, root)
			P.shield:SetAllPoints(under)
			P.shield:SetFrameLevel(under:GetFrameLevel() + 60)
			P.shield:Hide()
			-- (On the page's frame, not under the shield: it works while the page is off.)
			P.card = spec.card and spec.card(P, root) or nil
			if P.card then P.card:SetFrameLevel(P.shield:GetFrameLevel() + 5) end
			-- The stage's own clock: held while it's pointed at, so a text can be read and clicked. Per frame while the
			-- page is up, no garbage of its own.
			ns.SetOnUpdate(stage, function(_, elapsed)
				if P.halt then return end
				local at = P.View().t == "home" and stage:IsMouseOver()
				if at then
					local _, r = P.Under()
					P.Light(r)
				else
					P.Light(nil)
					P.With(P.Advance, math.min(0.05, elapsed or 0))
				end
			end)
			-- Experimental: a skull by the page's switch, its why in its tip. (The user's ask, 2026-11-20; the word itself in
			-- the tip since 2026-12-28.) Placed with that switch: Options.lua's MakePageBar.
			local mark = CreateFrame("Frame", nil, content)
			mark:SetSize(18, 18)
			mark:Hide()
			mark.skull = mark:CreateTexture(nil, "ARTWORK")
			mark.skull:SetSize(15, 15)
			mark.skull:SetPoint("CENTER")
			mark.skull:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
			mark:EnableMouse(true)
			mark:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
				GameTooltip:SetText(L["Experimental"], 1, 0.4, 0.33)
				GameTooltip:AddLine(L[spec.tip], 1, 1, 1, true)
				GameTooltip:Show()
			end)
			mark:SetScript("OnLeave", function() GameTooltip:Hide() end)
			content.switchMark = mark
			P.mark = mark
			-- Esc, heard only while a page is open under the stage, never in a fight.
			local keys = CreateFrame("Frame", nil, root)
			KeysOn, KeysOff = K.Keys(keys, function(key)
				if key ~= "ESCAPE" or #P.stack < 2 or C.ListShown() then return false end
				P.Back()
				return true
			end)
			keys:SetScript("OnEvent", function(_, event)
				if event == "PLAYER_REGEN_DISABLED" then KeysOff() elseif #P.stack > 1 then KeysOn() end
			end)
			root:SetScript("OnShow", function()
				keys:RegisterEvent("PLAYER_REGEN_DISABLED")
				keys:RegisterEvent("PLAYER_REGEN_ENABLED")
			end)
			root:SetScript("OnHide", function()
				keys:UnregisterAllEvents()
				KeysOff()
				P.peek, P.hot = nil, nil
				P.Clear()
			end)
			if root:IsVisible() then root:GetScript("OnShow")(root) end
			spec.record(function(key) kit.RecordKey(content, key) end)
			kit.OnReset(content, function()
				if spec.reset then spec.reset() end
				Changed()
			end)
			-- For the search: a small frame per setting, opening its page.
			P.stands = CreateFrame("Frame", nil, root)
			P.stands:SetAllPoints(stage)
			P.stands:EnableMouse(false)
			local function Stand(words, key, t, r)
				local f = CreateFrame("Frame", nil, P.stands)
				f:SetAllPoints(stage)
				f.searchAlways, f.searchLabel, f.settingKey = true, words, key
				function f.openSection()
					P.stack = { { t = "home" }, { t = t, r = r } }
					if P.under:IsVisible() then Went() else P.next = P.stack end
				end
			end
			spec.stands(Stand)
			-- (With the page's controls too: a profile switched while it's open. A plain table: Refresh only.)
			kit.AddControl({ owner = stage, debugName = spec.page .. " page", Refresh = function()
				if stage:IsVisible() then P.Draw() end
			end })
			canvas:SetScript("OnShow", kit.PageShown(function()
				P.stack, P.next = P.next or { { t = "home" } }, nil
				kit.Refresh()
				C_Timer.After(0, Went)
				ns.PaintPageSwitches() -- (the skull by it)
			end, content))
		end
		ns.LazyPageBody(canvas, spec.page, MakeBody)
		kit.RegisterSubpage(canvas, spec.page, Title())
	end

	-- A figure on the stage: a model, gone while anything over it is faded (a model draws on through that).
	local figures = {}
	function P.Figure(w, h, set)
		local model = CreateFrame("PlayerModel", nil, P.stage)
		model:SetSize(w, h)
		model.zoomSkip = true
		model.set = set
		model.ok = pcall(set, model)
		figures[#figures + 1] = model
		return model
	end
	function P.Figures(show)
		local frame, faded = P.stage, false
		while frame and not faded do
			local alpha = frame:GetAlpha()
			faded = type(alpha) == "number" and alpha <= 0.01
			frame = frame:GetParent()
		end
		for _, model in ipairs(figures) do
			local on = not faded and model.ok and show[model] and true or false
			if model:IsShown() ~= on then model:SetShown(on) end
		end
	end
	P.HEAD, P.PART_H, P.TITLE_H = HEAD, PART_H, TITLE_H
	return P
end

-- A box to type in: rounded, quiet, its hint while empty.
function T.EditBox(parent, w, hint)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w, 26)
	e:SetAutoFocus(false)
	e:SetFontObject(K.WORD_FONT)
	e:SetTextInsets(10, 10, 0, 0)
	ns.RoundBox(e, { 0.06, 0.06, 0.07 }, { 0.3, 0.3, 0.32 }, 7)
	e.hint = K.Text(e, K.WORD_FONT, hint, "LEFT", 10, { 0.5, 0.5, 0.52 })
	local function Hint() e.hint:SetShown(e:GetText() == "" and not e:HasFocus()) end
	e:SetScript("OnTextChanged", Hint)
	e:SetScript("OnEditFocusGained", Hint)
	e:SetScript("OnEditFocusLost", Hint)
	return e
end
end) -- (ns.Module "style")
