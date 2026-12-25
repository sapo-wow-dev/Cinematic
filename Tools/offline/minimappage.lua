-- Interface > Minimap > Style's one page (Style/MinimapPage.lua), in the Menu Lab's window: every view opens clean and
-- fits; every control changes a saved setting and Undo puts all of it back; its gold dots; the stage's parts; page off.
--   python -I Tools/offline/many.py --all "minimappage forever views" "minimappage forever use" "minimappage retail use" ...
-- arg 2: views (arg 3: a language: long, deDE...), use, cost, kit (the in-game test itself, in pretend time), or
-- shot:<view>[:square][:<theme>] to leave it open for a picture.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, lang = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3]
local shot = what:find("^shot:") ~= nil
local out = "Tools/style-lab/out/minimappage-" .. client .. "-" .. what:gsub("%W", "-") .. (lang or "") .. ".json"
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
	local P = ns.minimapPage
	if not P then return Check(false, "the page is there") end
	local real = P.Draw
	if shot then return end
	local warned = #wow.warnings
	MinimapCluster = MinimapCluster or {}
	if client == "forever" then MinimapCluster.DielFrame = MinimapCluster.DielFrame or CreateFrame("Frame") end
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
	local retail = client == "retail"
	ns.OpenOptions(P.PAGE)
	Flush(SettingsPanel, 0.6)
	Check(P.under and P.under:IsVisible(), "the page opens")
	-- Every state its rows depend on: the shape, a theme, the border, the zone bar.
	local states = {}
	for _, theme in ipairs({ "game", "codex", "void" }) do
		for _, square in ipairs(retail and { false } or { false, true }) do
			for _, extra in ipairs({ {}, { mmHideZoneBar = true }, { mmHeaderInside = true }, { mmSquareBorderSize = 0 }, { mmBorderColor = "gold" },
				{ mmButtons = false }, { mmScale = 2 }, { mmScale = 0.5 } }) do
				states[#states + 1] = { theme = theme, square = square, extra = extra }
			end
		end
	end
	local KEYS = { "mmScale", "mmSquare", "mmSquareBorderSize", "mmBorderColor", "mmHeaderInside", "mmHideZoom", "mmHideZoneBar", "mmHideDial",
		"mmShade", "mmButtons", "mmZoneBar" }
	local was, theme0 = {}, db.styleTheme
	for _, key in ipairs(KEYS) do was[key] = db[key] end
	local function State(state)
		for _, key in ipairs(KEYS) do db[key] = ns.DEFAULTS[key] end
		db.styleTheme = state.theme
		db.mmSquare = state.square
		for key, value in pairs(state.extra) do db[key] = value end
		if ns.BumpSettings then ns.BumpSettings() end
		ns.RefreshMinimapStyle()
		P.Go("home")
		local words = Ser(state.extra)
		return state.theme .. (state.square and " square " or " round ") .. words
	end
	local function Rows() return P.pages[P.view].box.rows end
	local function Views()
		local list = { "home", "zone", "buttons" }
		if db.mmSquare then list[4] = "border" end
		return list
	end
	if what == "views" then
		for _, state in ipairs(states) do
			local at = State(state)
			local before = Snap()
			for _, view in ipairs(Views()) do
				P.Go(view)
				Flush(SettingsPanel, 0.05)
				local name = at .. " " .. view
				local page = P.pages[view]
				Check(P.view == view and page and page:IsShown(), name .. " opens", P.view)
				Check(page.box:GetBottom() >= P.canvas.scroll:GetBottom(), name .. " fits without scrolling")
				Check((P.canvas.scroll:GetVerticalScrollRange() or 0) < 1, name .. ": no scroll bar")
				-- (The game counts every descendant's box in the scroll's length, cut off or not.)
				local floor = P.root:GetBottom() * P.root:GetEffectiveScale()
				local function Lowest(frame)
					for _, each in ipairs({ frame:GetChildren() }) do
						if each:IsShown() then
							local low = each:GetBottom()
							Check(not low or low * each:GetEffectiveScale() >= floor - 0.5, name .. ": nothing under the page's bottom", low)
							Lowest(each)
						end
					end
				end
				Lowest(P.root)
				Check(P.sample.dial:GetFrameLevel() < P.sample.themed:GetFrameLevel() or not P.sample.themed:IsShown(), name .. ": the dial under the zone bar")
				local n = 0
				for _, frame in ipairs(Rows()) do
					if frame:IsShown() then
						n = n + 1
						local right = frame.row.t == "nav" and frame:GetRight() - 30 - 60 or frame.control:GetLeft()
						local words = frame.name:GetStringWidth()
						if lang == "long" and frame.name:GetWidth() > 0 then words = math.min(words, frame.name:GetWidth()) end
						local room = right - frame.name:GetLeft() - words
						Check(room >= 4, name .. " > " .. frame.row.l .. ": its name and control apart", ("%.0f"):format(room))
						if frame.row.t == "nav" and frame.row.sum then Check((frame.row.sum() or "") ~= "", name .. " > " .. frame.row.l .. ": says what it is") end
					end
				end
				Check(n >= ((view == "zone" or view == "border") and 1 or 2), name .. ": its rows", n)
				-- (What's drawn, against the settings.)
				local s, S = db.mmScale, P.sample
				Check(math.abs(S.map:GetScale() - s) < 0.001, name .. ": the map's size")
				Check(S.edges:IsShown() == (state.square and db.mmSquareBorderSize > 0), name .. ": the border")
				local hidden, themed = db.mmHideZoneBar, state.theme ~= "game"
				Check(S.bar:IsShown() == (not hidden and not themed) and S.themed:IsShown() == (themed and not hidden) and S.zone:IsShown() == not hidden,
					name .. ": the zone bar")
				if view == "home" then
					-- (All of it inside the stage.)
					local k = P.stage:GetEffectiveScale()
					for _, part in ipairs({ S.map, S.row.calendar, S.row.tracking }) do
						local l, b, w, h = part:GetRect()
						local e = part:GetEffectiveScale() / k
						Check(b * e >= P.stage:GetBottom() - 0.5 and (b + h) * e <= P.stage:GetTop() + 0.5 and l * e >= P.stage:GetLeft() and (l + w) * e <= P.stage:GetRight(),
							name .. ": inside the stage", ("%.0f %.0f"):format(b * e - P.stage:GetBottom(), P.stage:GetTop() - (b + h) * e))
					end
				end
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
			for _, view in ipairs(Views()) do
				P.Go(view)
				for _, frame in ipairs(Rows()) do
					local row, control = frame.row, frame.control
					local name = at .. " " .. view .. " > " .. row.l
					local function After(n)
						if not frame:IsShown() then return end
						Check(row.keys ~= nil or frame.own:IsShown() == not ns.RowKit.Same(db[row.k], ns.DEFAULTS[row.k]), n .. ": its gold dot")
						if frame.own:IsShown() then
							frame.own:Click()
							Check(not frame.own:IsVisible(), n .. ": the dot clicked, the default again")
							ns.Studio.Undo()
							P.Draw()
						end
					end
					if frame:IsShown() then
						if row.t == "sw" then
							Try(name, function() control:Click() end, After)
						elseif row.t == "seg" then
							for _, b in ipairs(control.buttons) do
								if b:IsShown() and not b.on then Try(name .. " = " .. tostring(b.value), function() b:Click() end, function(n) Check(b.on, n .. ": picked") After(n) end) end
							end
						elseif row.t == "col" then
							local picked = 0
							for _, b in ipairs(control.dots) do picked = picked + (b.on and 1 or 0) end
							Check(picked == 1, name .. ": one color picked", picked)
							for _, b in ipairs(control.dots) do
								if not b.on then Try(name .. " = " .. tostring(b.value), function() b:Click() end, function(n) Check(b.on, n .. ": picked") After(n) end) end
							end
						elseif row.t == "slide" then
							Try(name, function()
								local s = control.slider
								local lo, hi = s:GetMinMaxValues()
								s:SetValue(lo + (hi - lo) * (math.abs(s:GetValue() - (lo + hi) * 0.5) < 0.1 and 0.75 or 0.5))
								s:GetScript("OnMouseUp")(s, "LeftButton")
							end, After)
						elseif row.to then
							frame:Click()
							Check(P.view == row.to, name .. " opens", P.view)
							P.Back()
							Check(P.view == "home", name .. ": Back")
						end
					end
				end
			end
		end
		-- The picture's parts.
		State({ theme = "game", square = not retail, extra = {} })
		for _, each in ipairs({ { "zone", "zone" }, { "tracking", "buttons" }, { "calendar", "buttons" }, { "count", "buttons" }, { "addon", "buttons" }, { "border1", "border" }, { "dial", "buttons" } }) do
			local spot = P.sample.spots[each[1]]
			if spot:IsShown() then
				P.Go("home")
				spot:Click()
				Check(P.view == each[2], each[1] .. " clicked opens " .. each[2], P.view)
			else
				Check(retail and (each[1] == "border1" or each[1] == "dial"), each[1] .. " is there to click")
			end
		end
		P.stage:Click()
		Check(P.view == "home", "the picture clicked: back", P.view)
		if not retail then
			P.Go("border")
			db.mmSquare = false
			P.Draw()
			Check(P.view == "home", "round while Border's open: the first page", P.view)
		end
		-- The page off: grey, and says so; the game's look drawn, and nothing to click on the picture.
		State({ theme = "codex", square = false, extra = { mmHideZoneBar = true, mmScale = 1.5 } })
		db.minimapStyle = false
		P.Draw()
		Check(P.shield:IsShown() and P.note:IsShown() and P.sample.zone:IsShown() and P.sample.map:GetScale() == 1 and not P.sample.spots.zone:IsShown(), "the page off: the game's look")
		db.minimapStyle = true
		P.Draw()
		Check(not P.shield:IsShown() and not P.note:IsShown() and not P.sample.zone:IsShown(), "the page on again")
	elseif what == "cost" then
		State({ theme = "codex", square = not retail, extra = {} })
		local function Cost(name, times, fn)
			fn(1)
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for i = 1, times do fn(i) end
			print(("COST %s: %.2f ms, %.1f KB"):format(name, (os.clock() - at) * 1000 / times, (collectgarbage("count") - kb) / times))
			collectgarbage("restart")
		end
		Cost("the picture drawn", 50, function() P.DrawStage() end)
		Cost("the first page drawn", 50, function() P.Go("home") end)
		Cost("a part pointed at", 50, function(i) P.Point(i % 2 == 0 and "zone" or "buttons") end)
		Cost("one setting changed", 50, function(i) P.Write("test", { { "mmSquareBorderSize", 1 + i % 5 } }) end)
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
		-- (No real minimap here: one as big, as square and with as much zone bar as the settings say.)
		Minimap = CreateFrame("Frame", "Minimap", UIParent)
		Minimap.GetWidth, Minimap.GetEffectiveScale = function() return 198 end, function() return db.mmScale end
		GetMinimapShape = function() return db.mmSquare and "SQUARE" or "ROUND" end
		MinimapCompassTexture = CreateFrame("Frame"):CreateTexture()
		MinimapCompassTexture.GetAlpha = function() return db.mmSquare and 0 or 1 end
		MinimapCluster.ZoneTextButton = CreateFrame("Button", nil, UIParent)
		if retail then
			MinimapCluster.ZoneTextButton.BorderTop = CreateFrame("Frame", nil, MinimapCluster.ZoneTextButton)
			MinimapCluster.ZoneTextButton.BorderTop:SetAllPoints()
			MinimapCluster.ZoneTextButton.StateTexture = false
		else
			MinimapCluster.ZoneTextButton.StateTexture = MinimapCluster.ZoneTextButton:CreateTexture()
		end
		ns.HandleSlash("debug minimapstylepage")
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
			log = CinematicDB.minimapStylePageTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
		end
		for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 230)) end
		Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do
			if not line:find("^minimapStylePageTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end
		end
		Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
	end
	for key, value in pairs(was) do db[key] = value end
	db.styleTheme = theme0
	for i = warned + 1, #wow.warnings do Check(false, "warning", wow.warnings[i]) end
	print(("%s minimappage %s %s%s: %d checked, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, lang and " " .. lang or "", tried, fails))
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
			local P = ns.minimapPage
			local go = P.Go
			function P.Go()
				local db = ns.GetDB()
				db.minimapStyle, db.styleGeneral = true, true
				db.mmSquare = what:find(":square") ~= nil
				db.mmHeaderInside = what:find(":inside") ~= nil
				db.styleTheme = what:match(":theme=(%w+)") or "game"
				if ns.BumpSettings then ns.BumpSettings() end
				if client == "forever" then MinimapCluster = MinimapCluster or {} MinimapCluster.DielFrame = MinimapCluster.DielFrame or {} end
				return go(what:match("^shot:(%w+)"))
			end
			return unpack(all)
		end
	end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=minimap style,on=styleGeneral,on=minimapStyle" .. (lang and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
