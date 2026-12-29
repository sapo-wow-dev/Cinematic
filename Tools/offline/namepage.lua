-- Names > Style's one page (Plates/NamePage.lua), in the Menu Lab's window: every view opens clean and fits, every
-- control changes a saved setting, shows it, and Undo puts all of it back; a kind's gold dots; the old tabs' switches.
--   python -I Tools/offline/many.py --all "namepage forever views" "namepage forever use" "namepage retail views" ...
-- arg 2: views (arg 3: a language: long, deDE...), use, or a view to leave open for a picture ("name:Friends").
-- arg 2 too: kit (/cine debug namestylepage itself, in pretend time: its verdicts, nothing left changed), cost (ms and
-- garbage: a view drawn again, one setting changed).
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, lang = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3]
local shot = what:find(":") ~= nil
local out = "Tools/style-lab/out/namepage-" .. client .. "-" .. what:gsub("%W", "-") .. (lang or "") .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more and " (" .. more .. ")" or "")) end
end
local function Ser(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, words = {}, {}
	for key in pairs(v) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do
		local each = Ser(v[key])
		if each ~= "{}" then words[#words + 1] = tostring(key) .. "=" .. each end
	end
	return "{" .. table.concat(words, ",") .. "}"
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, P = ns.GetDB(), ns.namePage
	local warned = #wow.warnings
	if not P then return Check(false, "the page is there") end
	ns.OpenOptions("Name Style")
	Flush(SettingsPanel, 0.6)
	Check(P.under and P.under:IsVisible(), "the page opens")
	local function Page()
		for _, page in pairs(P.pages) do if page:IsShown() then return page end end
	end
	local function Open(t, r) P.Go({ t = t, r = r or "all" }) Flush(SettingsPanel, 0.1) return Page() end
	if shot then return end
	-- (Settings: "inherit" is nothing saved for All names', as nil is.)
	local function Snap()
		local made = {}
		for key, value in pairs(db) do
			local words = key ~= "log" and key ~= "farNamesLeftoversV2" and Ser(value) or "{}"
			if words ~= "{}" then made[key] = words end
		end
		return made
	end
	local function Diff(a, b)
		local words = {}
		for key, value in pairs(a) do if b[key] ~= value then words[#words + 1] = key .. ": " .. value .. " > " .. tostring(b[key]) end end
		for key, value in pairs(b) do if a[key] == nil then words[#words + 1] = key .. ": nil > " .. value end end
		return words
	end
	local function Try(name, fn, after)
		local before = Snap()
		tried = tried + 1
		local ok, err = pcall(fn)
		if not ok then return Check(false, name, tostring(err)) end
		if #Diff(before, Snap()) == 0 then return Check(false, name .. ": changes nothing") end
		if after then after(name) end
		Check(ns.CanUndoEdit(ns.EditsPage()), name .. ": Undo is there")
		ns.UndoHere()
		local left = Diff(before, Snap())
		Check(#left == 0, name .. ": Undo puts it back", table.concat(left, " | "):sub(1, 300))
	end
	local function UseRows(where)
		for _, frame in ipairs(Page().box and Page().box.rows or {}) do
			local row, control = frame.row, frame.control
			local name = where .. " > " .. (row.label or row.l)
			if frame:IsShown() and not (frame.shield and frame.shield:IsShown()) and not row.pick then
				-- (A kind's own setting: a gold dot, and a click on it puts the usual back.)
				local function Dot(at)
					if row.key or row.r == "all" then return Check(not frame.own:IsShown(), at .. ": no gold dot for all names'") end
					-- (What it would be anyway, picked: handed on, no dot.)
					if row.s and not row.kind and (db[ns.NameLookKey(row.r, row.s)] == nil) then return end
					Check(frame.own:IsShown(), at .. ": a gold dot")
					frame.own:Click()
					Check(not frame.own:IsVisible(), at .. ": the dot clicked, the usual again")
					ns.Studio.Undo()
				end
				if row.t == "sw" then
					Try(name, function() control:Click() end, function() Check(control.value ~= nil, name .. ": shows it") end)
				elseif row.t == "seg" then
					local any = false
					for _, b in ipairs(control.buttons) do any = any or b:IsShown() and b.on end
					Check(any, name .. ": what it is now is picked")
					for _, b in ipairs(control.buttons) do
						if b:IsShown() and not b.on then
							Try(name .. " = " .. tostring(b.value), function() b:Click() end, function(at) Check(b.on, at .. ": picked") Dot(at) end)
						end
					end
				elseif row.t == "col" then
					for i, b in ipairs(control.dots) do
						if (i <= 3 or i == 8) and not b.on and not b.more then
							Try(name .. " dot " .. i, function() b:Click() end, function(at)
								Check(b.on, at .. ": picked")
								if type(b.value) == "table" and row.kind then
									local r, g, b1 = ns.NameColorNow(row.r)
									Check(math.abs(r - b.value[1]) + math.abs(g - b.value[2]) + math.abs(b1 - b.value[3]) < 0.02, at .. ": the name's drawn in it")
								end
								Dot(at)
							end)
						end
					end
				elseif row.t == "slide" then
					Try(name, function()
						local s = control.slider
						local lo, hi = s:GetMinMaxValues()
						s:SetValue(lo + (hi - lo) * 0.75)
						s:GetScript("OnMouseUp")(s, "LeftButton")
					end, Dot)
				elseif row.t == "sel" then
					local words = control.words:GetText() or ""
					Check(words ~= "" and not words:find("^%l"), name .. ": its value has a name", words)
					Try(name, function()
						local open, pick = ns.Studio.C.OpenList, nil
						ns.Studio.C.OpenList = function(_, list, now, onPick) pick = { list, now, onPick } end
						control:Click()
						ns.Studio.C.OpenList = open
						for _, option in ipairs(pick[1]) do
							if option.value ~= pick[2] and option.value ~= nil then return pick[3](option.value) end
						end
					end, Dot)
				end
			end
		end
	end
	local views = { { "home" }, { "theme" }, { "colors" }, { "titles" }, { "size" }, { "sizeMore" }, { "kinds", "ServiceNPCs" } }
	for _, r in ipairs({ "all", "ServiceInn", "EnemyMinions", unpack(P.MAIN) }) do
		for _, t in ipairs({ "name", "nameMore", "line2", "line2More", "effects", "shadow", "glow", "band" }) do views[#views + 1] = { t, r } end
		if ns.nameFields and (r == "Friends" or r == "GroupMembers" or r == "RecentAllies" or r == "Enemies") then views[#views + 1] = { "icons", r } end
	end
	if what == "kit" then
		local before = Snap()
		local now, timers = 1000, {}
		GetTime = function() return now end
		IsShiftKeyDown = function() return false end
		debugprofilestop = function() return os.clock() * 1000 end
		C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
			timers[#timers + 1] = t
			return t
		end
		Screenshot = function() end
		-- (The warning popup: up till answered, as the game's; nobody accepts it here.)
		local popup
		ns.AskGameSetting = function() popup = "CINEMATIC_GAME_SETTING" end -- (the lab's own says yes at once)
		StaticPopup_Visible = function(which) if popup == which then return which end end
		StaticPopup_Hide = function() popup = nil end
		local cvars = { nameplateUseClassColorForFriendlyPlayerUnitNames = "0" }
		local GetReal = GetCVar
		GetCVar = function(name) return cvars[name] or GetReal(name) end
		local SetReal = SetCVar
		SetCVar = function(name, value) if cvars[name] then cvars[name] = tostring(value) else return SetReal(name, value) end end
		ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
		local cine = false
		ns.IsCineModeOn = function() return cine end
		Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
		ns.lastCinematic = false
		-- (No nameplate here: the live step left out, as its button would. namesize too: its steps on the page, from
		-- namejump.lua 2026-12-25, whose stand-in has no window to draw the page in.)
		for _, each in ipairs(client == "forever" and { { "namestylepage", "nameStylePageTestLog" }, { "namesize page off picks", "nameSizeTestLog" } }
			or { { "namestylepage", "nameStylePageTestLog" } }) do
		ns.HandleSlash("debug " .. each[1])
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
			log = CinematicDB[each[2]]
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
			local run = ns.TestKit.Running and ns.TestKit.Running()
			if run and run.waiting and run.step and (run.step.key == "live" or run.step.key == "icons" or run.step.key == "sizes" or run.step.key == "heads" or run.step.key == "far" or run.step.key == "reach" or run.step.key:find("^reset") or run.step.key == "reloaded") then run:SkipStep() end
		end
		for _, line in ipairs(log or {}) do
			if line:find("verdict", 1, true) or line:find("DONE", 1, true) or line:find("rror", 1, true) or line:find("put back", 1, true) then print("  | " .. line:sub(1, 260)) end
		end
		Check(done and done:find(" 0 fail", 1, true), each[1] .. " finishes, nothing failed", tostring(done))
		if each[1]:find("namesize") then
			local all = table.concat(log or {}, "\n")
			for _, word in ipairs({ "PASS page: seven choices made (7)", "Far names 0.9: saved 0.9, our step 0.9",
				"Far names 0.8: saved 0.8, our step 0.8", "Far names 0.65: saved 0.65, our step 0.65", "Far names 0.5: saved 0.5, our step 0.5",
				"Size by one saved", "Size by far saved", "Size by zoom saved" }) do
				Check(all:find(word, 1, true), "namesize: " .. word)
			end
		end
		end
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do if not line:find("^nameStylePageTest") and not line:find("^nameSizeTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end end
		Check(#left == 0, "the in-game test leaves your settings as they were", table.concat(left, " | "):sub(1, 400))
	elseif what == "cost" then
		debugprofilestop = function() return os.clock() * 1000 end
		local function Cost(name, times, fn)
			fn(1)
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for i = 1, times do fn(i) end
			local ms = (os.clock() - at) * 1000 / times
			print(("COST %s: %.2f ms, %.1f KB"):format(name, ms, (collectgarbage("count") - kb) / times))
			collectgarbage("restart")
		end
		Cost("home drawn again", 50, function() P.Home() end)
		Cost("a name's view drawn again", 50, function() P.Go({ t = "name", r = "all" }) end)
		Cost("a kind's view drawn again", 50, function() P.Go({ t = "name", r = "Friends" }) end)
		Cost("one setting changed", 50, function(i) P.Write("test", { { "plateNameSizePx", 14 + i % 20 } }) end)
		Cost("the search's places", 5, function() ns.BuildSearchIndex() end)
	elseif what == "use" then
		for _, theme in ipairs({ "game", "cinematic" }) do
			db.nameTheme = theme
			for _, view in ipairs(views) do
				local t, r = view[1], view[2] or "all"
				local few = r ~= "all" and r ~= "Friends" and r ~= "HostileNPCs" and r ~= "Target" and r ~= "RecentAllies" and t ~= "name" and t ~= "icons"
				if not few and (theme == "game" or r ~= "all" or t == "titles") then
					local page = Open(t, r)
					local where = theme .. " " .. t .. ":" .. r
					-- (Its own part switched on first, its rows in reach; the second line's own letters.)
					if page.head and page.head.switch:IsShown() then
						Try(where .. " switch", function() page.head.switch:Click() end)
						if not page.head.switch.value then page.head.switch:Click() end
					end
					if t == "effects" then for part, line in pairs(page.lines) do Try(where .. " " .. part, function() line.switch:Click() end) end end
					UseRows(where)
					if t == "line2More" or t == "band" or t == "titles" or t == "icons" then
						local frame = page.box.rows[t == "band" and 4 or t == "icons" and 1 or 2]
						-- (Show as: the other one, Text's rows and Icon's.)
						if t == "titles" then frame.control.buttons[ns.NameServiceIcons() and 1 or 2]:Click() else frame.control:Click() end
						UseRows(where .. ", turned")
					end
					for key in pairs(db) do if type(key) == "string" and (key:find("^nameLook") or key:find("^plateName%u") and ns.DEFAULTS[key] == "inherit") then db[key] = nil end end
				end
			end
		end
		-- NPC titles: the preview shows what Name, Show as and Brackets say; the kind's own look page the name still.
		db.nameServiceBrackets, db.nameServiceBracketsWithName = false, true
		for _, theme in ipairs({ "game", "cinematic" }) do
			for _, show in ipairs({ "name", "title" }) do
				for _, icon in ipairs({ true, false }) do
					db.nameTheme, db.nameServiceShow, db.nameServiceIcons, db.nameServiceTextOwn = theme, show, icon, not icon
					local where = ("titles, %s, %s, %s"):format(theme, show, icon and "icon" or "text")
					local page = Open("titles")
					P.who = "ServiceNPCs"
					P.Draw()
					local function Drawn(unit)
						local text, line = unit.sample.text:GetText() or "", unit.sample.line:GetText() or ""
						return (text:find("|[AT]") and "icon" or text) .. "/" .. (line:find("|[AT]") and "icon" or line)
					end
					local want = show == "name" and "Innkeeper Allison/" .. (icon and "icon" or "<Innkeeper>") or (icon and "icon/" or "Innkeeper/")
					Check(Drawn(P.stage.units[1]) == want, where .. ": the preview", Drawn(P.stage.units[1]) .. ", wanted " .. want)
					local shown = {}
					for _, frame in ipairs(page.box.rows) do if frame:IsShown() then shown[#shown + 1] = frame.row.l end end
					Check(table.concat(shown, ",") == "Name,Show as," .. (icon and "Icon size" or "Brackets"), where .. ": its rows", table.concat(shown, ","))
					Open("name", "ServiceNPCs")
					Check((P.stage.units[1].sample.text:GetText() or "") == "Innkeeper Allison", where .. ": its own look still drawn on the name")
					Open("home")
					for _, unit in ipairs(P.stage.units) do
						if unit:IsShown() and unit.row == "ServiceNPCs" then Check(Drawn(unit) == want, where .. ": the first page", Drawn(unit)) end
					end
				end
			end
		end
		-- (The Name row: the same setting as Show, one Undo, and no old "put back" left.)
		db.nameServiceShow, db.nameServiceShowKept = "name", "title"
		local rows = Open("titles").box.rows
		Try("Name > Hide", function() rows[1].control.buttons[2]:Click() end, function()
			Check(db.nameServiceShow == "title" and db.nameServiceShowKept == "none", "Name > Hide: Titles only")
		end)
		db.nameServiceShowKept = "none"
		-- Themes: a card picked, names left as they are, one Undo; Yours.
		db.nameTheme, db.nameServiceShow, db.nameServiceIcons, db.nameServiceTextOwn = "game", "title", false, false
		local page = Open("theme")
		Check(#page.cards == 2 or not page.cards[3]:IsShown(), "two cards")
		Check(page.cards[1].on and not page.cards[2].on, "Game picked")
		Try("Cinematic's card", function() page.cards[2]:Click() end, function() Check(page.cards[2].on and db.nameServiceShow == "title", "Cinematic picked, names left hidden") end)
		-- (Text picked on Cinematic: its card, clicked again, brings the icons back.)
		db.nameTheme, db.nameServiceTextOwn = "cinematic", true
		P.Draw()
		Try("Cinematic's card over Text", function() page.cards[2]:Click() end, function() Check(db.nameServiceTextOwn == false and ns.NameServiceIcons(), "Cinematic clicked: icons back") end)
		db.nameTheme, db.nameServiceTextOwn = "lantern", false
		P.Draw()
		Check(page.cards[3] and page.cards[3]:IsShown() and page.cards[3].on, "Yours: a third card, picked")
		page.cards[1]:Click()
		Check(page.cards[3]:IsShown() and page.cards[1].on, "Yours stays after Game")
		page.cards[3]:Click()
		Check(db.nameTheme == "lantern", "back to Yours", db.nameTheme)
		-- A kind's dot at home clears it and its minions'.
		db.nameTheme = "game"
		db.nameLookEnemiesSizePx, db.nameLookEnemyMinionsFont = 30, "game"
		page = Open("home")
		Check(page.kinds.Enemies.own:IsShown() and not page.kinds.Friends.own:IsShown(), "a gold dot on the changed kind alone")
		Try("home's gold dot", function() page.kinds.Enemies.own:Click() end, function() Check(not page.kinds.Enemies.own:IsShown(), "home's gold dot: gone") end)
		db.nameLookEnemiesSizePx, db.nameLookEnemyMinionsFont = nil, nil
		-- The old tabs' switches: off, Size and distance is grey with a switch that brings it back.
		if client == "forever" then
			db["tabOn:Name Style/page:2"] = false
			page = Open("size")
			Check(page.head.switch:IsShown() and page.box.rows[1].shield:IsShown(), "the old Size tab off: grey, with its switch")
			page.head.switch:Click()
			Check(db["tabOn:Name Style/page:2"] == true and not page.head.switch:IsShown(), "its switch turns it on, and goes")
		end
		-- Clicks on the stage; Back.
		Open("home")
		P.stage.units[1]:Click()
		Check(P.view.t == "name" and P.view.r == "GroupMembers", "a name clicked opens its kind", tostring(P.view.r))
		P.stage.units[1].under:Click()
		Check(P.view.t == "line2" and P.view.r == "GroupMembers", "its line clicked opens the second line", P.view.t)
		P.Back()
		Check(P.view.t == "name", "Back: its kind again", P.view.t)
		P.Back()
		Check(P.view.t == "home", "Back: the first page", P.view.t)
		-- The page off: grey, its note up.
		db.plateNameStyle = false
		ns.NameStyleOffNote()
		Check(P.shield:IsShown() and ns.nameStyleOffText:IsShown(), "the page off: grey, with its note")
		db.plateNameStyle = true
		ns.NameStyleOffNote()
		Check(not P.shield:IsShown() and not ns.nameStyleOffText:IsShown(), "the page on again")
	else
		local before = Snap()
		for _, view in ipairs(views) do
			local name = view[1] .. (view[2] and ":" .. view[2] or "")
			local ok, page = pcall(Open, view[1], view[2])
			Check(ok, name .. " opens", tostring(page))
			if ok then
				local low
				for _, box in ipairs({ page:GetChildren() }) do
					if box:IsShown() and box:GetBottom() then low = math.min(low or 9e9, box:GetBottom()) end
				end
				local floor = P.canvas.scroll:GetBottom()
				Check(low and low >= floor, name .. " fits without scrolling", ("%.0f past"):format(floor - (low or 0)))
				Check((P.canvas.scroll:GetVerticalScrollRange() or 0) < 1, name .. ": no scroll bar")
				if view[1] == "home" then print(("home: %.0f px to spare"):format(low - floor)) end
				for _, frame in ipairs(page.box and page.box.rows or {}) do
					if frame:IsShown() and frame.control.GetLeft and frame.row.t ~= "nav" then
						local room = frame.control:GetLeft() - (frame.name:GetLeft() + frame.name:GetStringWidth())
						Check(room >= 4, name .. " > " .. (frame.row.label or frame.row.l) .. ": its name and control apart", ("%.0f"):format(room))
					end
				end
				for _, line in pairs(page.kinds or page.lines or {}) do
					-- (Smaller letters first, RowKit.lua's Fit; cut with "..." only in the made-up long language.)
					local wide = line.name:GetStringWidth()
					if lang == "long" and line.name:GetWidth() > 0 then wide = math.min(wide, line.name:GetWidth()) end
					Check(wide + 14 <= line:GetWidth() - 44, name .. " > " .. line.name:GetText() .. ": its name fits")
				end
				for _, line in pairs(page.looks or {}) do
					local wide = line.sum:GetStringWidth()
					if line.sum:GetWidth() > 0 then wide = math.min(wide, line.sum:GetWidth()) end
					Check(line.name:GetStringWidth() + 18 + wide + 30 <= line:GetWidth(), name .. " > " .. line.name:GetText() .. ": name and value apart")
				end
				-- (The names: inside the stage, none over another.)
				local boxes = {}
				for _, unit in ipairs(P.stage.units) do
					if unit:IsShown() then
						local l, b, w, h = unit:GetRect()
						Check(l and l >= P.stage:GetLeft() and l + w <= P.stage:GetRight() + 0.5 and b >= P.stage:GetBottom() and b + h <= P.stage:GetTop() + 0.5,
							name .. ": " .. unit.row .. "'s name inside the stage")
						for _, o in ipairs(boxes) do
							Check(l >= o[1] + o[3] or o[1] >= l + w or b >= o[2] + o[4] or o[2] >= b + h, name .. ": " .. unit.row .. "'s name clear of the others")
						end
						boxes[#boxes + 1] = { l, b, w, h }
					end
				end
			end
		end
		local left = Diff(before, Snap())
		Check(#left == 0, "opening every view changes nothing", table.concat(left, " | "):sub(1, 300))
		tried = #views
	end
	for i = warned + 1, #wow.warnings do Check(false, "no warnings", tostring(wow.warnings[i])) end
	print(("%s namepage %s %s: %d %s, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, tried, what == "use" and "controls" or "views", fails))
end
-- (A picture: the page's first view swapped for the one asked for, "size:cine", "name:Friends:yours".)
if shot then
	local real, view = dofile, nil
	local t, r, theme = what:match("^(%w+):(%w*):?(%w*)")
	if r == "cine" or r == "yours" then r, theme = "", r end
	dofile = function(path, ...)
		local made = real(path, ...)
		if not path:find("offline/load.lua", 1, true) then return made end
		return function(...)
			local all = { made(...) }
			local P, db = all[1].namePage, all[1].db
			local go = P.Go
			function P.Go(v)
				db = all[1].GetDB()
				if theme == "yours" then db.nameTheme = "lantern" elseif theme == "cine" then db.nameTheme, db.nameServiceShow = "cinematic", "name" end
				if not view then view = { t = t, r = r ~= "" and r or "all" } v = t ~= "home" and view or v end
				if theme:find("^street") or theme == "line" then all[1].namePage.street, db.hidePlayerHeadNames, r = theme ~= "line", theme == "streethide", "" end
				if r ~= "" then db["nameLook" .. r .. "SizePx"] = 26 end
				if t == "icons" or theme == "icons" then
					db.nameLookFriendsClassIcon, db.nameLookEnemiesClassIcon, db.nameLookGroupMembersRoleIcon = true, true, "all"
				end
				return go(v)
			end
			return unpack(all)
		end
	end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=name style,on=handlePlates,on=handleNames" .. (lang and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
