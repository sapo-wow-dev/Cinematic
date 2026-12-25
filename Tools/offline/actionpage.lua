-- Interface > Action Bars > Style's one page (Style/ActionBarPage.lua), in the Menu Lab's window: every view opens clean
-- and fits; every control changes a saved setting and Undo puts all of it back; the bar's parts; page off, Masque.
--   python -I Tools/offline/many.py --all "actionpage forever views" "actionpage forever use" "actionpage retail use" ...
-- arg 2: views (arg 3: a language: long, deDE...), use, cost, kit (the in-game test itself, in pretend time), or
-- shot:<view>[:shape=hex][:edge=thin][:lang] to leave it open for a picture.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, lang = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3]
local shot = what:find("^shot:") ~= nil
local out = "Tools/style-lab/out/actionpage-" .. client .. "-" .. what:gsub("%W", "-") .. (lang or "") .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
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
	local db = ns.GetDB()
	local P = ns.actionPage
	if not P then return Check(false, "the page is there") end
	local real = P.Draw
	if shot then return end
	local warned = #wow.warnings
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
	ns.OpenOptions(P.PAGE)
	Flush(SettingsPanel, 0.6)
	Check(P.under and P.under:IsVisible(), "the page opens")
	local KEYS = { "abStyle", "styleGeneral", "abShape", "abEdge", "abEdgeSize", "abEdgeR", "abEdgeG", "abEdgeB", "abSlots", "abAlpha", "styleOver_barArt", "styleOver_barDividers",
		"styleOverrides", "tabOn:Style Overrides:1", "tabOn:Style Overrides:2", "tabOn:Style Overrides:3", "tabOn:Style Overrides:4", "tabOn:Style Overrides:5" }
	local was = {}
	for _, key in ipairs(KEYS) do was[key] = db[key] end
	local function State(set, view)
		for _, key in ipairs(KEYS) do db[key] = ns.DEFAULTS[key] end
		db.abStyle, db.styleGeneral = true, true
		for key, value in pairs(set) do db[key] = value end
		if ns.BumpSettings then ns.BumpSettings() end
		P.Go(view or "home")
		return Ser(set)
	end
	local states = {}
	for _, shape in ipairs(ns.ActionShapes()) do
		for _, edge in ipairs({ "game", "none", "colored", "custom" }) do states[#states + 1] = { abShape = shape[1], abEdge = edge } end
	end
	states[#states + 1] = { abSlots = false, abAlpha = 0.4, abEdge = "thick", styleOver_barArt = "hide", styleOver_barDividers = "show" }
	states[#states + 1] = { abShape = "game", styleOver_barDividers = "hide" }
	Check(#ns.ActionShapes() == 6, "six shapes to pick")
	local VIEWS = { "home", "border", "more" }
	local LOOSE = { round = true, hex = true }
	local function Rows() return P.pages[P.view].box.rows end
	if what == "views" then
		for _, state in ipairs(states) do
			local at = State(state)
			local before = Snap()
			for _, view in ipairs(VIEWS) do
				P.Go(view)
				Flush(SettingsPanel, 0.05)
				local name, page = at .. " " .. view, P.pages[view]
				Check(P.view == view and page and page:IsShown(), name .. " opens", P.view)
				Check(page.box:GetBottom() >= P.canvas.scroll:GetBottom(), name .. " fits without scrolling", page.box:GetBottom() - P.canvas.scroll:GetBottom())
				Check((P.canvas.scroll:GetVerticalScrollRange() or 0) < 1, name .. ": no scroll bar")
				local n = 0
				for _, frame in ipairs(Rows()) do
					if frame:IsShown() then
						n = n + 1
						if frame.row.t == "tiles" then
							local on = 0
							for _, tile in ipairs(frame.control.buttons) do
								on = on + (tile.on and 1 or 0)
								-- (Its longest word on a line, two lines at most.)
								local text, long, all = tile.words:GetText(), 0, tile.words:GetStringWidth()
								for word in text:gmatch("%S+") do
									tile.words:SetText(word)
									long = math.max(long, tile.words:GetStringWidth())
								end
								tile.words:SetText(text)
								-- (The lab counts a Cyrillic letter wide: 5% over is a fit in the game's own.)
								if lang ~= "long" then Check(long <= tile:GetWidth() * 1.05 and all <= 2 * tile:GetWidth(), name .. ": " .. text .. ": its words fit", long) end
								Check(tile.words:GetBottom() >= tile:GetBottom(), name .. ": " .. tile.words:GetText() .. " fits its tile",
									tile.words:GetBottom() - tile:GetBottom())
								Check(tile:GetBottom() >= frame:GetBottom(), name .. ": tiles in their row")
							end
							Check(on == 1, name .. ": one picture picked", on)
						else
							local right = frame.sum and frame.sum:GetLeft() or frame.control:GetLeft()
							local words = frame.name:GetStringWidth()
							if lang == "long" and frame.name:GetWidth() > 0 then words = math.min(words, frame.name:GetWidth()) end
							local room = right - frame.name:GetLeft() - words
							Check(room >= 4, name .. " > " .. frame.row.l .. ": its name and control apart", ("%.0f"):format(room))
						end
					end
				end
				Check(n == (view == "home" and 6 or view == "more" and 3 or state.abEdge == "custom" and 3 or 1), name .. ": its rows", n)
				-- (What's drawn, against the settings.)
				local S = P.sample
				local up, empty = 0, 0
				for _, b in ipairs(S.buttons) do if b:IsShown() then up = up + 1 if not b.filled then empty = empty + 1 end end end
				Check(up == (view == "border" and 5 or 12) and empty >= 1, name .. ": its buttons, an empty one with them", up .. " " .. empty)
				Check(math.abs(S.buttons[1]:GetAlpha() - (state.abAlpha or 1)) < 0.001, name .. ": the opacity")
				local up2 = 0
				for i, cut in ipairs(S.cuts) do
					if cut:IsShown() then up2 = up2 + 1 end
					if view == "more" and cut:IsShown() then
						local top, low = cut.TopEdge, cut.BottomEdge
						local _, topOn = top:GetPoint(1)
						local _, lowOn = low:GetPoint(1)
						Check(topOn == cut and lowOn == cut and top:GetTop() and math.abs(top:GetTop() - cut:GetTop()) < 0.5 and math.abs(top:GetLeft() - cut:GetLeft()) < 0.5
							and low:GetBottom() and math.abs(low:GetBottom() - cut:GetBottom()) < 0.5, name .. ": divider " .. i .. " is drawn between its buttons")
						Check(cut:GetFrameLevel() < S.buttons[i]:GetFrameLevel(), name .. ": divider " .. i .. " under the buttons, as the game's")
					end
				end
				local cutsOn = view ~= "border" and (state.styleOver_barDividers == "show" or state.styleOver_barDividers ~= "hide" and not LOOSE[state.abShape])
				Check(up2 == (cutsOn and 11 or 0), name .. ": its dividers", up2)
				Check(S.arrows:IsShown() == (view ~= "border" and not LOOSE[state.abShape]), name .. ": the page arrows")
			end
			Check(#Diff(before, Snap()) == 0, at .. ": opening views changes nothing", table.concat(Diff(before, Snap()), " | "):sub(1, 200))
		end
	elseif what == "use" then
		local function Try(name, fn, after)
			local before = Snap()
			local ok, err = pcall(fn)
			if not ok then return Check(false, name, err) end
			if #Diff(before, Snap()) == 0 then return Check(false, name .. ": changes nothing") end
			if after then after(name) end
			Check(P.undo:IsShown(), name .. ": Undo is there")
			P.undo:Click()
			local left = Diff(before, Snap())
			Check(#left == 0, name .. ": Undo puts it back", table.concat(left, " | "):sub(1, 300))
		end
		for _, state in ipairs(states) do
			local at = State(state)
			for _, view in ipairs(VIEWS) do
				P.Go(view)
				for _, frame in ipairs(Rows()) do
					local row, control = frame.row, frame.control
					local name = at .. " " .. view .. " > " .. row.l
					if frame:IsShown() then
						if row.t == "sw" then
							Try(name, function() control:Click() end)
						elseif row.t == "seg" or row.t == "tiles" then
							for _, b in ipairs(control.buttons) do
								if b:IsShown() then
									local before = Snap()
									b:GetScript("OnEnter")(b)
									Check(#Diff(before, Snap()) == 0 and P.peek, name .. " pointed at: shown, nothing saved")
									b:GetScript("OnLeave")(b)
									Check(not P.peek, name .. " left: as it was")
									if b.on then
										b:Click()
										Check(#Diff(before, Snap()) == 0, name .. ": what's picked, clicked: nothing")
									else
										Try(name .. " = " .. tostring(b.value), function() b:Click() end, function(n) Check(b.on, n .. ": picked") end)
									end
								end
							end
						elseif row.t == "col" then
							for _, b in ipairs(control.dots) do
								if not b.on and b.value then Try(name .. " dot", function() b:Click() end, function(n) Check(b.on, n .. ": picked") end) end
							end
						elseif row.t == "slide" then
							Try(name, function()
								local s = control.slider
								local lo, hi = s:GetMinMaxValues()
								s:SetValue(lo + (hi - lo) * (math.abs(s:GetValue() - (lo + hi) * 0.5) < 0.1 and 0.75 or 0.5))
								s:GetScript("OnMouseUp")(s, "LeftButton")
							end)
						elseif row.to then
							frame:Click()
							Check(P.view == row.to, name .. " opens", P.view)
							P.pages[P.view].head.back:Click()
							Check(P.view == "home", name .. ": Back")
						end
					end
				end
			end
		end
		-- Two changes, two Undos.
		State({})
		local before = Snap()
		P.pages.home.box.rows[2].control.buttons[6]:Click()
		P.pages.home.box.rows[4].control:Click()
		P.undo:Click() P.undo:Click()
		Check(#Diff(before, Snap()) == 0, "two changes, two Undos")
		-- The bar's parts.
		local S = P.sample
		for _, b in ipairs(S.buttons) do
			P.Go("home")
			b:Click()
			Check(P.view == (b.filled and "border" or "home"), "a button clicked", tostring(b.filled) .. " " .. P.view)
		end
		for _, cap in ipairs(S.caps) do
			P.Go("home")
			cap:Click()
			Check(P.view == "more", "a gryphon clicked opens More", P.view)
		end
		P.stage:Click()
		Check(P.view == "home", "the picture clicked: back", P.view)
		-- The Overrides tab off, or its Action bars part: a pick here turns on that part alone.
		local function On(key) return ns.StyleOverrideOn(key) and true or false end
		for _, gates in ipairs({ { styleOverrides = false }, { ["tabOn:Style Overrides:5"] = false } }) do
			gates.styleOver_barArt, gates.styleOver_barDividers = "hide", "hide"
			local at = State(gates, "more")
			local plates = On("platePartName")
			local art = Rows()[1]
			Check(art.control.buttons[1].on, at .. ": asleep, shown as Default")
			Try(at .. " > art shown", function() art.control.buttons[2]:Click() end, function(n)
				Check(ns.StyleOverride("barArt") == "show" and ns.StyleOverride("barDividers") == nil, n .. ": it counts, the dividers' old pick doesn't")
				Check(On("platePartName") == plates, n .. ": the nameplates' stay as they were")
			end)
		end
		-- The page off, then Masque on: grey, the game's look drawn, nothing to click on the bar.
		State({ abShape = "hex", abEdge = "custom", abAlpha = 0.5 })
		db.abStyle = false
		P.Draw()
		Check(P.shield:IsShown() and P.cover:IsShown() and P.note:IsShown() and not P.undo:IsShown() and S.buttons[1]:GetAlpha() == 1, "the page off: the game's look")
		db.abStyle = true
		local By = ns.ActionBarsSkinnedBy
		ns.ActionBarsSkinnedBy = function() return "Masque" end
		P.Draw()
		Check(P.shield:IsShown() and P.note:GetText():find("^Masque") and S.buttons[1]:GetAlpha() == 1, "Masque on: greyed, and named", P.note:GetText())
		ns.ActionBarsSkinnedBy = By
		P.Draw()
		Check(not P.shield:IsShown() and not P.cover:IsShown() and not P.note:IsShown(), "the page on again")
	elseif what == "cost" then
		State({ abShape = "hex", abEdge = "colored" })
		local function Cost(name, times, fn)
			fn(1)
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for i = 1, times do fn(i) end
			print(("COST %s: %.2f ms, %.1f KB"):format(name, (os.clock() - at) * 1000 / times, (collectgarbage("count") - kb) / times))
			collectgarbage("restart")
		end
		Cost("the bar drawn", 50, function() P.DrawStage() end)
		Cost("the first page drawn", 50, function() P.Go("home") end)
		Cost("a shape picked", 50, function(i) P.Write("test", { { "abShape", i % 2 == 0 and "hex" or "rounded" } }) end)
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
		-- (A real button of the bar's: its art's alpha and its masks counted.)
		local button = ns.ActionBarParts.MakeButton(UIParent, 45, "Interface\\Icons\\Spell_Fire_FlameBolt")
		_G.ActionButton1 = button
		local normal, alpha, masks = button:GetNormalTexture(), 1, {}
		if type(normal) ~= "table" or not normal.GetObjectType then normal = button:CreateTexture() end
		function button:GetNormalTexture() return normal end
		function normal:SetAlpha(a) alpha = a end
		function normal:GetAlpha() return alpha end
		function button.icon:AddMaskTexture(mask) masks[mask] = true end
		function button.icon:RemoveMaskTexture(mask) masks[mask] = nil end
		function button.icon:GetNumMaskTextures() local n = 0 for _ in pairs(masks) do n = n + 1 end return n end
		ns.HandleSlash("debug actionbarstylepage")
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
			log = CinematicDB.actionBarStylePageTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
		end
		for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 230)) end
		Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do
			if not line:find("^actionBarStylePageTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end
		end
		Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
	end
	for key, value in pairs(was) do db[key] = value end
	for i = warned + 1, #wow.warnings do Check(false, "warning", wow.warnings[i]) end
	print(("%s actionpage %s %s%s: %d checked, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, lang and " " .. lang or "", tried, fails))
end
local function GameSlice()
	-- (The game's NineSlice, as far as a divider goes: it asks the frame's own layoutType, not the layout it's given,
	-- whether an edge hangs on the frame or on corner pieces. Without one: corners with no place, so nothing drawn.)
	_G.NineSliceUtil = { ApplyLayoutByName = function(frame, layout)
		local own = rawget(frame, "layoutType") == layout
		for _, name in ipairs({ "TopEdge", "BottomEdge", "Center" }) do
			frame[name] = rawget(frame, name) or frame:CreateTexture()
			frame[name]:SetAtlas("ui-hud-actionbar-frame-divider-" .. name)
		end
		local corner = not own and frame:CreateTexture()
		for name, side in pairs({ TopEdge = "TOP", BottomEdge = "BOTTOM" }) do
			frame[name]:SetHeight(12)
			frame[name]:SetPoint(side .. "LEFT", own and frame or corner, side .. "LEFT", 0, 0)
			frame[name]:SetPoint(side .. "RIGHT", own and frame or corner, side .. "RIGHT", 0, 0)
		end
		frame.Center:SetPoint("TOPLEFT", frame.TopEdge, "BOTTOMLEFT", 0, 0)
		frame.Center:SetPoint("BOTTOMRIGHT", frame.BottomEdge, "TOPRIGHT", 0, 0)
	end }
end
do -- (in before the addon loads: the page is built at login)
	local real = dofile
	dofile = function(path, ...)
		local made = real(path, ...)
		if not path:find("offline/load.lua", 1, true) then return made end
		return function(...) GameSlice() return made(...) end
	end
end
if shot then
	-- (A view for a picture: the page opens on it, in its state.)
	local real = dofile
	dofile = function(path, ...)
		local made = real(path, ...)
		if not path:find("offline/load.lua", 1, true) then return made end
		return function(...)
			local all = { made(...) }
			local ns = all[1]
			local P = ns.actionPage
			local go = P.Go
			function P.Go()
				local db = ns.GetDB()
				db.abStyle, db.styleGeneral = true, true
				db.abShape = what:match(":shape=(%w+)") or "game"
				db.abEdge = what:match(":edge=(%w+)") or "game"
				if ns.BumpSettings then ns.BumpSettings() end
				return go(what:match("^shot:(%w+)"))
			end
			return unpack(all)
		end
	end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=action style,on=styleGeneral,on=abStyle" .. (lang and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
