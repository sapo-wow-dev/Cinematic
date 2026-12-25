-- Personal Resources > Style, one page (Style/PersonalPage.lua), in the Menu Lab's window: every view opens clean and
-- fits; every control changes a saved setting and Undo puts all of it back; a choice pointed at saves nothing; the gold
-- dots; the stage's bars open their pages; the page off; a druid's second mana bar joins with the first change.
--   python -I Tools/offline/many.py --all "personalpage forever views DRUID" "personalpage forever use DRUID" "personalpage retail use SHAMAN" ...
-- arg 2: views (arg 4: a language: long, deDE...), use, cost, kit (the in-game test itself, in pretend time; arg 4 "covered": must fail), or
-- "at:<view>" to leave open for a picture. arg 3: the class.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, class, lang = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3] or "ROGUE", arg and arg[4]
local shot = what:match("^at:(%w+)$")
local out = "Tools/style-lab/out/personalpage-" .. client .. "-" .. what:gsub("%W", "-") .. class .. (lang or "") .. ".json"
local TOKEN = { MAGE = { 0, "MANA" }, PALADIN = { 0, "MANA" }, ROGUE = { 3, "ENERGY" }, DRUID = { 3, "ENERGY" }, WARRIOR = { 1, "RAGE" },
	SHAMAN = { 11, "MAELSTROM" }, PRIEST = { 13, "INSANITY" } }
local NO_MANA = { ROGUE = true, WARRIOR = true }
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
	local db, P = ns.GetDB(), ns.personalPage
	local warned = #wow.warnings
	if not P then return Check(false, "the page is there") end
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
	local VIEWS = { "home", "bars", "border" }
	for _, part in ipairs(P.PARTS) do VIEWS[#VIEWS + 1] = part end
	local function Page() for _, page in pairs(P.pages) do if page:IsShown() then return page end end end
	local function Open(view) P.Open(view) Flush(SettingsPanel, 0.1) return Page() end
	local function Start()
		ns.OpenOptions(P.PAGE)
		Flush(SettingsPanel, 0.6)
		Check(P.under and P.under:IsVisible(), "opens")
		Check(not P.note:IsShown(), "is on")
	end
	if ns.PERSONAL_MANA then db.prdMana = true end
	local druid = client == "forever" and class == "DRUID"
	local has = {}
	for _, part in ipairs(P.PARTS) do has[part] = true end
	Check((has.form or false) == druid, "Mana bar: a druid's on WoW Forever alone")
	Check((has.mana or false) == (ns.PERSONAL_MANA or false), "Cine Mana Bar: retail's alone")

	if what == "views" then
		local before = Snap()
		Start()
		-- (Each view plain, then with every row there: gradients, a border of yours, pixels.)
		for turn = 1, 2 do
			if turn == 2 then
				db.prdGradient, db.prdPowerGradient, db.prdManaGradient, db.prdBorder = "on", "on", "on", "custom"
				for _, stem in ipairs({ "prdHealth", "prdPower", "prdMana", "prdForm" }) do db[stem .. "WidthUnit"], db[stem .. "WidthPx"] = "px", 240 end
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
					for _, list in ipairs({ page.parts or {}, page.looks or {}, { page.theme } }) do
						for _, line in pairs(list) do
							local wide, sum = line.name:GetStringWidth(), line.sum:GetStringWidth()
							if lang == "long" and line.name:GetWidth() > 0 then wide = math.min(wide, line.name:GetWidth()) end
							if line.sum:GetWidth() > 0 then sum = math.min(sum, line.sum:GetWidth()) end
							Check(wide + 18 + sum + 30 <= line:GetWidth(), name .. " > " .. line.name:GetText() .. ": name and value apart")
						end
					end
					-- (The bars: inside the stage, in the order the game has them, none over another.)
					local scale, last = P.sample:GetEffectiveScale() / P.stage:GetEffectiveScale(), nil
					for _, part in ipairs({ "health", "power", "form", "pieces", "mana" }) do
						local bar = P.sample[part]
						if bar:IsShown() then
							local l, b, w, h = bar:GetRect()
							l, b, w, h = l * scale, b * scale, w * scale, h * scale
							Check(l >= P.stage:GetLeft() and l + w <= P.stage:GetRight() and b >= P.stage:GetBottom() and b + h <= P.stage:GetTop(),
								name .. ": " .. part .. " inside the stage", ("%.0f %.0f %.0f %.0f"):format(l, b, w, h))
							Check(not last or b + h <= last + 0.5, name .. ": " .. part .. " under the one above it", ("%.1f over %.1f"):format(b + h, last or 0))
							Check(w > 5 and h > 2, name .. ": " .. part .. " has a size")
							last = b
						end
					end
					Check(P.sample.health:IsShown() and P.sample.power:IsShown(), name .. ": health and power are up")
					if view ~= "home" and P.sample[view] then Check(P.sample[view]:IsShown(), name .. ": its bar is on the stage") end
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
		local function Rows(view, where)
			for _, frame in ipairs(Page().box.rows) do
				local row, control = frame.row, frame.control
				local name = where .. " > " .. row.l
				local function After(at)
					local dot = P.KEYS[view] ~= nil
					-- (Percent again after Pixels: the usual, so no dot.)
					if row.still and P.Value(row.k) == "pct" then return Check(not frame.own:IsShown(), at .. ": the usual, no dot") end
					if row.t == "col" and row.now() == "off" then return Check(not frame.own:IsShown(), at .. ": no gradient, the usual, no dot") end
					Check(frame.own:IsShown() == dot, at .. ": its gold dot " .. (dot and "there" or "not there"))
					if not dot then return end
					frame.own:Click()
					Check(not frame.own:IsShown(), at .. ": the dot clicked, the usual again")
					ns.Studio.Undo()
					P.Draw()
				end
				local function Peek(b)
					if row.still or b.value == nil then return end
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
								Try(name .. " = " .. tostring(b.value), function() b:Click() end, function(at) Check(b.on, at .. ": picked") After(at) end)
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
							s:SetValue(lo + (hi - lo) * 0.75)
							s:GetScript("OnMouseUp")(s, "LeftButton")
						end, After)
					elseif row.t == "sel" then
						local n = 0
						for index = 1, 6 do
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
		for _, view in ipairs(VIEWS) do
			if view ~= "home" then
				Open(view)
				Rows(view, view)
				local GRAD = { health = "prd", power = "prdPower", mana = "prdMana", form = "prdMana" }
				local turn = GRAD[view] and { { GRAD[view] .. "Gradient", "on" } } or view == "border" and { { "prdBorder", "custom" } }
				if turn then
					P.Write("test", turn)
					Rows(view, view .. ", turned")
					ns.Studio.Undo()
					P.Draw()
				end
				for _, frame in ipairs(Page().box.rows) do
					if frame.row.l == "Width in" then
						local stem = frame.row.k:gsub("WidthUnit$", "")
						frame.control.buttons[2]:Click()
						Check((db[stem .. "WidthPx"] or 0) >= 10, view .. ": Pixels starts from a width", db[stem .. "WidthPx"])
						Rows(view, view .. ", in pixels")
						ns.Studio.Undo()
						P.Draw()
					end
				end
			end
		end
		-- Fades to: each bar its own; a direction only with one; none picked leaves nothing marked as changed.
		local function RowOf(k) for _, frame in ipairs(Page().box.rows) do if frame.row.k == k then return frame end end end
		local function Pick(k, value)
			for _, b in ipairs(RowOf(k).control.dots or RowOf(k).control.buttons) do if b.value == value then b:Click() return end end
			Check(false, k .. ": no dot for " .. tostring(value))
		end
		local STEM = { health = "prd", power = "prdPower", mana = "prdMana", form = "prdMana" }
		for _, view in ipairs(P.PARTS) do
			local stem = STEM[view]
			if stem then
				Open(view)
				local word, way = stem .. "Gradient", stem .. "GradDir"
				Check(RowOf(word):IsShown() and not RowOf(way):IsShown(), view .. ": Fades to there, no Direction without one")
				Pick(word, "shade")
				Check(db[word] == "shade" and RowOf(way):IsShown(), view .. ": Darker, and its Direction")
				Pick(way, "down")
				for _, other in ipairs({ "prd", "prdPower", "prdMana" }) do
					if other ~= stem then
						Check(P.Value(other .. "Gradient") == "off" and P.Value(other .. "GradDir") == "right", view .. ": " .. other .. "'s left alone")
					end
				end
				-- (What each bar on the stage is drawn with.)
				local real, drawn = ns.UnitStyleSetFade, {}
				ns.UnitStyleSetFade = function(fill, r, g, b, fade) drawn[#drawn + 1] = fade or false return real(fill, r, g, b, fade) end
				P.DrawStage()
				ns.UnitStyleSetFade = real
				local count = 0
				for _, fade in ipairs(drawn) do if fade then count = count + 1 Check(fade.shade and fade.dir == "down", view .. ": drawn darker, downward") end end
				Check(count == 1 or view == "mana" and count == 0 and not P.sample.mana:IsShown(), view .. ": one bar on the stage fades", count)
				local home = Open("home")
				local dot = home.parts[view].dots[1]
				Check(dot and dot:IsShown() and home.parts[view].own:IsShown(), view .. ": home shows it")
				Open(view)
				Pick(word, "off")
				Check(not RowOf(way):IsShown() and not RowOf(word).own:IsShown(), view .. ": none, no Direction")
				home = Open("home")
				Check(not home.parts[view].own:IsShown(), view .. ": none, nothing marked as changed")
				for _ = 1, 3 do ns.Studio.Undo() end
				P.Draw()
				Check(P.Value(word) == "off" and P.Value(way) == "right", view .. ": undone")
			end
		end
		-- Home: a dot on the changed ones alone, that clears them.
		P.Write("test", { { "prdHealthHeight", 1.5 }, { "prdPiecesScale", 1.4 } })
		local page = Open("home")
		Check(page.parts.health.own:IsShown() and page.parts.pieces.own:IsShown() and not page.parts.power.own:IsShown(), "home: gold dots on the changed ones alone")
		Try("home's gold dot", function() page.parts.health.own:Click() end, function()
			Check(ns.personalPage.Value("prdHealthHeight") == 1 and db.prdPiecesScale == 1.4, "home's gold dot: only its own went")
		end)
		ns.Studio.Undo()
		-- A bar clicked opens it, the empty stage goes back.
		P.Draw()
		for _, part in ipairs(P.PARTS) do
			Open("home")
			if P.sample[part]:IsShown() then
				P.spots[part]:Click()
				Check(P.view == part, part .. " clicked opens it", P.view)
			end
		end
		P.stage:Click()
		Check(P.view == "home", "the empty stage: back", P.view)
		-- Pointed at: the others dim; one not there comes up.
		page = Page()
		page.parts.health:GetScript("OnEnter")(page.parts.health)
		Check(P.sample.power:GetAlpha() < 0.5 and P.sample.health:GetAlpha() == 1, "Health bar pointed at: the others dim")
		page.parts.health:GetScript("OnLeave")(page.parts.health)
		Check(P.sample.power:GetAlpha() == 1, "...and come back")
		local pieces = P.sample.pieces:IsShown()
		page.parts.pieces:GetScript("OnEnter")(page.parts.pieces)
		Check(P.sample.pieces:IsShown(), "Class resource pointed at: it's there")
		page.parts.pieces:GetScript("OnLeave")(page.parts.pieces)
		Check(P.sample.pieces:IsShown() == pieces, "...and goes again without one")
		-- (White in the retail shots with a texture picked, run qed54: the real bar is blue then.)
		if ns.PERSONAL_MANA then
			P.Write("test", { { "prdTexture", "smooth" } })
			local red, _, blue = P.sample.mana:GetStatusBarColor()
			Check(red and red < 0.5 and blue > 0.5, "Cine Mana Bar with a texture picked: blue, as the real one", tostring(red) .. " " .. tostring(blue))
			ns.Studio.Undo()
		end
		-- The power picker: there when your power isn't mana.
		Open("power")
		Check(P.pick:IsShown() == (TOKEN[class][2] ~= "MANA"), "Power bar: its picker")
		page = Page()
		page.box.rows[1].control.dots[4]:Click()
		Check(P.shown.token == "MANA", "a mana color picked: mana on the stage", P.shown.token)
		ns.Studio.Undo()
		-- A druid whose second mana bar is still the game's: the first change brings it in, Undo takes both back.
		db.prdFormMana = false
		Open("home")
		P.Write("test", { { "prdHealthHeight", 1.3 } })
		Check(db.prdFormMana == druid, "the first change: a druid's second mana bar joins, nobody else's setting moves", tostring(db.prdFormMana))
		ns.Studio.Undo()
		Check(db.prdFormMana == false, "Undo: the game's again")
		db.prdFormMana = nil
		-- The Cine Mana Bar off: its line says so and leads to its own page.
		if ns.PERSONAL_MANA then
			db.prdMana = false
			page = Open("home")
			Check(page.parts.mana.sum:GetText() == ns.L["Off"], "Cine Mana Bar off: says Off", page.parts.mana.sum:GetText())
			local went
			local open = ns.OpenOptions
			ns.OpenOptions = function(where) went = where end
			page.parts.mana:Click()
			ns.OpenOptions = open
			Check(went == "PRD Keep Up" and P.view == "home", "...and opens Show Advanced", went)
			db.prdMana = true
		end
		-- The page off: grey, and says so.
		db.prdStyle = false
		P.Draw()
		Check(P.shield:IsShown() and P.note:IsShown() and not P.undo:IsShown(), "the page off: grey, with its note")
		db.prdStyle = true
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
		Cost("a bar pointed at", 50, function(i) P.Point(i % 2 == 0 and "health" or "power") end)
		P.Point(nil)
		Cost("one setting changed", 50, function(i) P.Write("test", { { "prdHealthHeight", 1 + i % 7 / 10 } }) end)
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
		-- (The game's display off at the start, as on the user's shaman, run qbbaf; arg 4 "covered": it can't be turned on.)
		SetCVar("nameplateShowSelf", "0")
		ns.PaintPageSwitches()
		local realSet, covered = SetCVar, lang == "covered"
		SetCVar = function(name, value)
			if covered and name == "nameplateShowSelf" then return end
			realSet(name, value)
			if name == "nameplateShowSelf" then ns.PaintPageSwitches() end
		end
		ns.HandleSlash("debug personalstylepage")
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
			log = CinematicDB.personalStylePageTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
		end
		for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 230)) end
		if covered then
			Check(done and not done:find(" 0 fail", 1, true), "an off card over the page fails the test", tostring(done))
		else
			Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
		end
		Check(GetCVar("nameplateShowSelf") == "0", "the game's display is off again")
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do
			-- (unitFrameHangs: where the game's unit frames hang, noted as their page opens; no setting.)
			if not line:find("^unitFrameHangs") and not line:find("^personalStylePageTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end
		end
		Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
	end
	for i = warned + 1, #wow.warnings do Check(false, "warning", wow.warnings[i]) end
	print(("%s personalpage %s %s %s%s: %d tried, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, class, lang and " " .. lang or "", tried, fails))
end
-- (Your class and power, before the addon loads: which lines the page has goes by them.)
local real = dofile
dofile = function(path, ...)
	local made = real(path, ...)
	if not path:find("offline/load.lua", 1, true) then return made end
	return function(c, toc, install, ...)
		local all = { made(c, toc, function(...)
			if install then install(...) end
			-- (The in-game test's rehearsal: real bars to dress, keeping what they're given.)
			if what == "kit" then
				local function Bar(parent)
					local bar = CreateFrame("StatusBar", nil, parent)
					local art, w, h, points, color = "UI-HUD-CoolDownManager-Bar", 200, 15, {}, { 0, 0, 1 }
					local fill = bar:CreateTexture()
					for name, fn in pairs({ GetTexture = function() return art end, GetAtlas = function() return art end }) do rawset(fill, name, fn) end
					for name, fn in pairs({ GetStatusBarTexture = function() return fill end, SetStatusBarTexture = function(_, v) art = v end,
						GetWidth = function() return w end, SetWidth = function(_, v) w = v end, GetHeight = function() return h end, SetHeight = function(_, v) h = v end,
						GetStatusBarColor = function() return color[1], color[2], color[3] end, SetStatusBarColor = function(_, r, g, b) color = { r, g, b } end,
						ClearAllPoints = function() points = {} end, SetPoint = function(_, ...) points[#points + 1] = { ... } end, IsShown = function() return true end,
						GetNumPoints = function() return #points end, GetPoint = function(_, i) return unpack(points[i or 1] or {}, 1, 5) end,
						IsProtected = function() return false end }) do rawset(bar, name, fn) end
					return bar
				end
				local root = CreateFrame("Frame", "PersonalResourceDisplayFrame", UIParent)
				_G.PersonalResourceDisplayFrame = root
				root.HealthBarsContainer = Bar(root)
				root.HealthBarsContainer.healthBar, root.PowerBar, root.AlternatePowerBar = Bar(root), Bar(root), Bar(root)
				rawset(root, "GetBarPadding", function() return 4 end)
				rawset(root, "UpdateAdditionalBarAnchors", function()
					root.AlternatePowerBar:ClearAllPoints()
					root.AlternatePowerBar:SetPoint("TOP", root.PowerBar, "BOTTOM", 0, -4)
				end)
				_G.issecretvalue = function() return false end
			end
			_G.UnitClass = function() return class:sub(1, 1) .. class:sub(2):lower(), class, 1 end
			_G.UnitPowerType = function() return TOKEN[class][1], TOKEN[class][2] end
			_G.UnitPowerMax = function(_, kind) return kind == 0 and NO_MANA[class] and 0 or 100 end
		end, ...) }
		local P = all[1].personalPage
		if shot and P then
			local go = P.Open
			function P.Open() return go(shot) end
		end
		return unpack(all)
	end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=personal style,on=styleGeneral,on=prdStyle" .. (lang and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
