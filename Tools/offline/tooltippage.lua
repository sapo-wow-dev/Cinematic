-- Mouseover > Tooltip Style, one page (Style/TooltipPage.lua), in the Menu Lab's window: every view opens clean and
-- fits; every control changes a saved setting and Undo puts all of it back; a choice pointed at saves nothing; the gold
-- dots; the stage's parts open their pages; the page off; the back and the border meet, with none past the other.
--   python -I Tools/offline/many.py --all "tooltippage forever views" "tooltippage forever use" "tooltippage retail use" ...
-- arg 2: views (arg 3: a language: long, deDE...), use, cost, kit (the in-game test itself, in pretend time), or
-- "at:<view>" to leave open for a picture (arg 4: settings, key=value;key=value).
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, lang, set = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3], arg and arg[4]
if lang == "" or lang == "-" then lang = nil end
local shot = what:match("^at:(%w+)$")
local out = "Tools/style-lab/out/tooltippage-" .. client .. "-" .. what:gsub("%W", "-") .. (lang or "") .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more and " (" .. tostring(more) .. ")" or "")) end
end
local function Ser(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, words = {}, {}
	for key in pairs(v) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do words[#words + 1] = tostring(key) .. "=" .. Ser(v[key]) end
	return "{" .. table.concat(words, ",") .. "}"
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, P = ns.GetDB(), ns.tooltipPage
	local warned = #wow.warnings
	if not P then return print("FAIL no page") end
	if shot then return end
	local function Snap()
		local made = {}
		for key, value in pairs(db) do if key ~= "log" and key ~= "hubLastTab" and key ~= "hubLastLook" and type(key) == "string" then made[key] = Ser(value) end end
		return made
	end
	local function Diff(a, b)
		local words = {}
		for key, value in pairs(a) do if b[key] ~= value then words[#words + 1] = key .. ": " .. value .. " > " .. tostring(b[key]) end end
		for key, value in pairs(b) do if a[key] == nil then words[#words + 1] = key .. ": nil > " .. value end end
		return words
	end
	local VIEWS = { "home", unpack(P.VIEWS) }
	local function Page() for _, page in pairs(P.pages) do if page:IsShown() then return page end end end
	local function Open(view) P.Open(view) Flush(SettingsPanel, 0.1) return Page() end
	local function Start()
		ns.OpenOptions(P.PAGE)
		Flush(SettingsPanel, 0.6)
		Check(P.under and P.under:IsVisible(), "opens")
		Check(not P.note:IsShown(), "is on")
	end
	local FULL = { { "tooltipBack", "custom" }, { "tooltipAlpha", 0.6 }, { "tooltipEdge", "custom" }, { "tooltipEdgeSize", 4 },
		{ "tooltipTextSize", 1.4 }, { "tooltipOutline", 2 }, { "tooltipBar", "top" }, { "tooltipBarHeight", 12 }, { "tooltipBarColor", "custom" },
		{ "tooltipGradient", "on" }, { "tooltipBarGround", 1 } }

	if what == "views" then
		local before = Snap()
		Start()
		for turn = 1, 2 do
			if turn == 2 then
				for _, each in ipairs(FULL) do db[each[1]] = each[2] end
				before = Snap()
			end
			for _, view in ipairs(VIEWS) do
				local name = view .. (turn == 2 and ", full" or "")
				local ok, page = pcall(Open, view)
				Check(ok and page ~= nil, name .. " opens", page)
				if ok and page then
					Check(P.view == view, name .. ": it's the one asked", P.view)
					local box = page.box or page.panel
					local floor = P.canvas.scroll:GetBottom()
					Check(box:GetBottom() >= floor, name .. " fits without scrolling", ("%.0f past"):format(floor - box:GetBottom()))
					Check((P.canvas.scroll:GetVerticalScrollRange() or 0) < 1, name .. ": no scroll bar")
					for _, frame in ipairs(page.box and page.box.rows or {}) do
						if frame:IsShown() then
							local wide = frame.name:GetStringWidth()
							if lang == "long" and frame.name:GetWidth() > 0 then wide = math.min(wide, frame.name:GetWidth()) end
							local room = frame.control:GetLeft() - (frame.name:GetLeft() + wide)
							Check(room >= 4, name .. " > " .. frame.row.l .. ": its name and control apart", ("%.0f"):format(room))
						end
					end
					for _, list in ipairs({ page.parts or {}, { page.theme } }) do
						for _, line in pairs(list) do
							local sum = line.sum:GetStringWidth()
							if line.sum:GetWidth() > 0 then sum = math.min(sum, line.sum:GetWidth()) end
							Check(line.name:GetStringWidth() + 18 + sum + 30 <= line:GetWidth(), name .. " > " .. line.name:GetText() .. ": name and value apart")
						end
					end
					-- (The tooltips with their bars: inside the stage, apart, their words inside them.)
					local scale, last = P.sample:GetEffectiveScale() / P.stage:GetEffectiveScale(), nil
					local function Rect(frame) local l, b, w, h = frame:GetRect() return l * scale, b * scale, w * scale, h * scale end
					for i, tip in ipairs(P.sample.tips) do
						for part, frame in pairs({ tip = tip, bar = tip.bar and tip.bar:IsShown() and tip.bar or nil }) do
							local l, b, w, h = Rect(frame)
							Check(l >= P.stage:GetLeft() and l + w <= P.stage:GetRight() and b >= P.stage:GetBottom() and b + h <= P.stage:GetTop(),
								name .. ": tooltip " .. i .. "'s " .. part .. " inside the stage", ("%.0f %.0f %.0f %.0f"):format(l, b, w, h))
						end
						local l, b, w = Rect(tip)
						Check(not last or l >= last + 4, name .. ": tooltip " .. i .. " apart from the one before")
						last = l + w
						for n, text in ipairs(tip.lines) do
							local tl, tb, tw = Rect(text)
							Check(tl + tw <= l + w and tb >= b, name .. ": tooltip " .. i .. "'s line " .. n .. " inside it")
						end
					end
				end
			end
			Check(#Diff(before, Snap()) == 0, "opening views changes nothing", table.concat(Diff(before, Snap()), " | "):sub(1, 300))
		end
	elseif what == "use" then
		Start()
		local function Try(name, fn, after)
			local before = Snap()
			tried = tried + 1
			local ok, err = pcall(fn)
			if not ok then return Check(false, name, err) end
			if #Diff(before, Snap()) == 0 then return Check(false, name .. ": changes nothing") end
			if after then after(name) end
			Check(P.undo:IsShown(), name .. ": Undo is there")
			P.undo:Click()
			local left = Diff(before, Snap())
			Check(#left == 0, name .. ": Undo puts it back", table.concat(left, " | "):sub(1, 300))
		end
		local function Rows(where)
			for _, frame in ipairs(Page().box.rows) do
				local row, control = frame.row, frame.control
				local name = where .. " > " .. row.l
				local function After(at)
					if ns.RowKit.Same(P.Value(row.k), P.Usual(row.k)) and row.t ~= "col" then
						return Check(not frame.own:IsShown(), at .. ": the usual, no dot")
					end
					if row.t == "col" and row.now() == "game" then return Check(not frame.own:IsShown(), at .. ": the usual color, no dot") end
					Check(frame.own:IsShown(), at .. ": its gold dot there")
					frame.own:Click()
					Check(not frame.own:IsShown(), at .. ": the dot clicked, the usual again")
					ns.Studio.Undo()
					P.Draw()
				end
				local function Peek(b)
					if b.value == nil then return end
					local before = Snap()
					b:GetScript("OnEnter")(b)
					Check(P.peek ~= nil and #Diff(before, Snap()) == 0, name .. ": pointed at, shown and nothing saved")
					b:GetScript("OnLeave")(b)
					Check(P.peek == nil and #Diff(before, Snap()) == 0, name .. ": left, as it was")
				end
				if frame:IsShown() then
					if row.t == "seg" then
						for _, b in ipairs(control.buttons) do
							if b:IsShown() and not b.on then
								Peek(b)
								Try(name .. " = " .. tostring(b.value), function() b:Click() end, function(at)
									Check(P.Value(row.k) == b.value, at .. ": picked")
									if frame:IsShown() then After(at) end
								end)
							end
						end
					elseif row.t == "col" then
						for i, b in ipairs(control.dots) do
							if (i <= 3 or i == 8) and not b.on and not b.more then
								Peek(b)
								Try(name .. " dot " .. i, function() b:Click() end, function(at) Check(b.on, at .. ": picked") After(at) end)
							end
						end
					elseif row.t == "slide" then
						Try(name, function()
							local s = control.slider
							local lo, hi = s:GetMinMaxValues()
							s:SetValue(lo + (hi - lo) * (math.abs(s:GetValue() - lo) < (hi - lo) * 0.5 and 0.75 or 0.25))
							s:GetScript("OnMouseUp")(s, "LeftButton")
						end, After)
					elseif row.t == "sel" then
						local n = 0
						for index = 1, 8 do
							local list
							local open = ns.Studio.C.OpenList
							ns.Studio.C.OpenList = function(_, options, now, onPick) list = { options, now, onPick } end
							control:Click()
							ns.Studio.C.OpenList = open
							local option = list[1][index]
							if option and option.value ~= list[2] and option.value ~= nil then
								n = n + 1
								Try(name .. " = " .. tostring(option.value), function() list[3](option.value) end, After)
							end
						end
						Check(n > 0, name .. ": something else to pick")
					end
				end
			end
		end
		local TURNED = { border = { { "tooltipEdge", "custom" } }, back = { { "tooltipBack", "custom" } }, barMore = { { "tooltipGradient", "on" } } }
		for _, view in ipairs(P.VIEWS) do
			Open(view)
			Rows(view)
			if TURNED[view] then
				P.Write("test", TURNED[view])
				Rows(view .. ", turned")
				ns.Studio.Undo()
				P.Draw()
			end
		end
		-- Hidden: only Position is left, and More goes back to the bar's page.
		P.Write("test", { { "tooltipBar", "none" } })
		Open("bar")
		local up = 0
		for _, frame in ipairs(Page().box.rows) do if frame:IsShown() then up = up + 1 end end
		Check(up == 1, "Health bar hidden: Position alone", up)
		Open("barMore")
		Check(P.view == "bar", "...and no More", P.view)
		ns.Studio.Undo()
		-- Home: a dot on the changed ones alone, that clears them.
		P.Write("test", { { "tooltipAlpha", 0.5 }, { "tooltipOutline", 1 } })
		local page = Open("home")
		Check(page.parts.back.own:IsShown() and page.parts.text.own:IsShown() and not page.parts.border.own:IsShown() and not page.parts.bar.own:IsShown(),
			"home: gold dots on the changed ones alone")
		Try("home's gold dot", function() page.parts.back.own:Click() end, function()
			Check(P.Value("tooltipAlpha") == 1 and db.tooltipOutline == 1, "home's gold dot: only its own went")
		end)
		page = Open("text")
		for _, frame in ipairs(page.box.rows) do
			if frame.row.t == "nav" then Check(frame.own:IsShown(), "Text: More's dot, for its Outline") end
		end
		ns.Studio.Undo()
		-- A part clicked opens its page; the same again stays; Back and the empty stage go up.
		for _, tip in ipairs(P.spots) do
			for _, spot in ipairs(tip) do
				Open("home")
				spot:GetScript("OnEnter")(spot)
				local r, g, b = Page().parts[spot.part].name:GetTextColor()
				Check(b < 0.1, spot.part .. " pointed at: its line is gold", b)
				spot:GetScript("OnLeave")(spot)
				spot:Click()
				Check(P.view == spot.part, spot.part .. " clicked opens it", P.view)
			end
		end
		Open("textMore")
		P.spots[1][3]:Click()
		Check(P.view == "textMore", "Text's More: its words clicked stay there", P.view)
		P.Back()
		Check(P.view == "text", "More's Back: Text", P.view)
		P.stage:Click()
		Check(P.view == "home", "the empty stage: back", P.view)
		-- The back and the border meet: ours inside the game's round edge, the game's out to a line of ours.
		local tip = P.sample.tips[3]
		local function Look(back, edge)
			db.tooltipBack, db.tooltipEdge = back, edge
			P.Draw()
			Flush(SettingsPanel, 0.05)
			local skin
			for _, child in ipairs({ tip.NineSlice:GetChildren() }) do if child.back then skin = child end end
			local fill = back == "game" and tip.NineSlice.Center or skin.back
			return fill:GetLeft() - tip:GetLeft(), skin
		end
		if tip.NineSlice and tip.NineSlice.Center and tip.NineSlice.Center:GetLeft() then
			local usual = Look("game", "game")
			local ours = Look("dark", "game")
			Check(math.abs(ours - usual) < 0.1, "Dark in the game's edge: as far in as the game's back", ("%.1f, %.1f"):format(ours, usual))
			for _, edge in ipairs({ "thin", "thick", "colored", "custom" }) do
				Check(math.abs(Look("game", edge) - 1) < 0.1, "the game's back out to the line: " .. edge, Look("game", edge))
				Check(math.abs(Look("dark", edge) - 1) < 0.1, "Dark out to the line: " .. edge)
			end
			Check(math.abs(Look("game", "game") - usual) < 0.1, "the game's edge again: its back where it was")
			Check(math.abs(Look("dark", "none") - 1) < 0.1, "Dark, no border: as before")
		else
			print("  (no nine-slice in this stand-in: back and border not measured)")
			Check(false, "the nine-slice")
		end
		-- The stage shrunk: a border's lines are whole pixels, every size at every text size (qb000: 2 px came out 2 and 1).
		GetPhysicalScreenSize = function() return 1920, 1200 end
		local shrunk, wrong = 0, 0
		for _, edge in ipairs({ "thin", "thick", "colored", "custom" }) do
			for size = 1, 4 do
				for text = 100, 140, 5 do
					db.tooltipEdgeSize, db.tooltipTextSize = size, text / 100
					local _, skin = Look("dark", edge)
					local px, own = ns.UnitsToPixels(skin.border, skin.border.lines[1]:GetHeight()), skin.border.lines[1]:GetHeight()
					if P.sample:GetScale() < 1 then
						shrunk = shrunk + 1
						local first = P.sample:GetScale()
						P.Draw()
						if px < 0.99 or math.abs(px - math.floor(px + 0.5)) > 0.01 or edge == "custom" and math.abs(px - size * 1200 / 768 * skin:GetEffectiveScale() / first) > 0.51
							or math.abs(P.sample:GetScale() - first) > 0.0001 then wrong = wrong + 1 end
					elseif math.abs(own - math.floor(own + 0.5)) > 0.001 then
						wrong = wrong + 1
					end
				end
			end
		end
		Check(shrunk > 20 and wrong == 0, "a shrunk stage's border lines are whole pixels", ("%d shrunk, %d wrong"):format(shrunk, wrong))
		db.tooltipEdgeSize, db.tooltipTextSize = nil, nil
		db.tooltipBack, db.tooltipEdge = nil, nil
		-- The page off: grey, and says so.
		db.tooltipStyle = false
		P.Draw()
		Check(P.shield:IsShown() and P.note:IsShown() and not P.undo:IsShown(), "the page off: grey, with its note")
		db.tooltipStyle = true
		P.Draw()
		Check(not P.shield:IsShown() and not P.note:IsShown(), "the page on again")
	elseif what == "cost" then
		Start()
		local function Cost(name, times, fn)
			fn(1)
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for i = 1, times do fn(i) end
			print(("COST %s: %.2f ms, %.1f KB"):format(name, (os.clock() - at) * 1000 / times, (collectgarbage("count") - kb) / times))
			collectgarbage("restart")
		end
		Cost("home drawn again", 50, function() P.Home() end)
		Cost("one setting changed", 50, function(i) P.Write("test", { { "tooltipAlpha", 0.2 + i % 7 / 10 } }) end)
	elseif what == "kit" then
		local before = Snap()
		local now, timers = 1000, {}
		GetTime = function() return now end
		debugprofilestop = function() return os.clock() * 1000 end
		C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
			timers[#timers + 1] = t
			return t
		end
		Screenshot = function() end
		StaticPopup_Visible, StaticPopup_Hide = function() end, function() end
		ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
		local cine = false
		ns.IsCineModeOn = function() return cine end
		Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
		ns.lastCinematic = false
		ns.HandleSlash("debug tooltipstylepage")
		local log, done
		for _ = 1, 20000 do
			now = now + 0.05
			for i = #timers, 1, -1 do
				local t = timers[i]
				if t.off then table.remove(timers, i)
				elseif t.at <= now then
					if t.every then t.at = now + t.every else table.remove(timers, i) end
					t.fn(t)
				end
			end
			Flush(SettingsPanel, 0.05)
			log = CinematicDB.tooltipStylePageTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
		end
		for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 230)) end
		Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do
			if not line:find("^tooltipStylePageTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end
		end
		Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
	end
	for i = warned + 1, #wow.warnings do Check(false, "warning", wow.warnings[i]) end
	print(("%s tooltippage %s %s%s: %d tried, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, lang and " " .. lang or "", tried, fails))
end
-- (The game's tooltip edge as NineSliceLayouts.lua's TooltipDefaultLayout has it: corners 9 x 9, the back 4 into them.)
local function GameSlice()
	_G.NineSliceUtil = { ApplyLayoutByName = function(slice)
		local function Piece(name, atlas, layer)
			local t = rawget(slice, name) or slice:CreateTexture(nil, layer or "BORDER")
			rawset(slice, name, t)
			t:SetAtlas(atlas)
			t:ClearAllPoints()
			return t
		end
		for _, at in ipairs({ "TopLeft", "TopRight", "BottomLeft", "BottomRight" }) do
			local t = Piece(at .. "Corner", "Tooltip-NineSlice-Corner" .. at)
			t:SetSize(9, 9)
			t:SetPoint(at:upper(), slice, at:upper())
		end
		for name, side in pairs({ TopEdge = { "_Tooltip-NineSlice-EdgeTop", "TopLeftCorner", "TOPRIGHT", "TopRightCorner", "BOTTOMLEFT" },
			BottomEdge = { "_Tooltip-NineSlice-EdgeBottom", "BottomLeftCorner", "TOPRIGHT", "BottomRightCorner", "BOTTOMLEFT" },
			LeftEdge = { "!Tooltip-NineSlice-EdgeLeft", "TopLeftCorner", "BOTTOMLEFT", "BottomLeftCorner", "TOPRIGHT" },
			RightEdge = { "!Tooltip-NineSlice-EdgeRight", "TopRightCorner", "BOTTOMLEFT", "BottomRightCorner", "TOPRIGHT" } }) do
			local t = Piece(name, side[1])
			t:SetPoint("TOPLEFT", slice[side[2]], side[3])
			t:SetPoint("BOTTOMRIGHT", slice[side[4]], side[5])
		end
		local center = Piece("Center", "Tooltip-NineSlice-Center", "BACKGROUND")
		center:SetPoint("TOPLEFT", slice.TopLeftCorner, "BOTTOMRIGHT", -4, 4)
		center:SetPoint("BOTTOMRIGHT", slice.BottomRightCorner, "TOPLEFT", 4, -4)
		-- (Its color as it comes out in the game: the picture's own, near black, and see-through.)
		center:SetColorTexture(0.05, 0.05, 0.106, 0.765)
	end }
end
-- (kit: your own tooltip as a frame with a place, its back and its bar: GameTooltip.xml's, the bar 8 high below it.)
local function GameTip()
	local tip = CreateFrame("Frame", "GameTooltip", UIParent)
	tip:SetSize(180, 60)
	tip.NineSlice = CreateFrame("Frame", nil, tip)
	tip.NineSlice:SetAllPoints()
	NineSliceUtil.ApplyLayoutByName(tip.NineSlice)
	local bar = CreateFrame("StatusBar", "GameTooltipStatusBar", tip)
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-TargetingFrame-BarFill")
	bar:SetHeight(8)
	bar:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 2, -1)
	bar:SetPoint("TOPRIGHT", tip, "BOTTOMRIGHT", -2, -1)
	local none = function() end
	for _, name in ipairs({ "SetOwner", "SetUnit", "AddLine", "AddDoubleLine", "SetText", "ClearLines", "GetItem", "GetUnit", "GetOwner", "SetMinimumWidth", "FadeOut" }) do
		tip[name] = none
	end
	tip.GetOwner = function() return UIParent end
	tip.NumLines = function() return 3 end
	tip:Hide()
	_G.GameTooltip, _G.GameTooltipStatusBar = tip, bar
end
local real = dofile
dofile = function(path, ...)
	local made = real(path, ...)
	if not path:find("offline/load.lua", 1, true) then return made end
	return function(c, toc, install, ...)
		local all = { made(c, toc, function(...)
			if install then install(...) end
			GameSlice()
			if what == "kit" then GameTip() end
		end, ...) }
		local P = all[1].tooltipPage
		if shot and P then
			local go = P.Go
			function P.Go()
				local db = all[1].GetDB()
				for key, value in (set or ""):gmatch("(%w+)=([^;]+)") do db[key] = tonumber(value) or value end
				return go(shot)
			end
		end
		return unpack(all)
	end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=tooltip style,on=styleGeneral,on=mouseover,on=tooltipStyle" .. (lang and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
