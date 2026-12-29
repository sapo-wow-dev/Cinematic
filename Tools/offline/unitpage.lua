-- Unit Frames > Style's two one-page tabs (Style/UnitPage.lua: Unit Frames, Cast Bars), in the Menu Lab's window: every
-- view opens clean and fits; every control changes a saved setting, is what's drawn, and Undo puts all of it back; a
-- frame's or bar's own gold dots; your cast bar's old tab and switch.
--   python -I Tools/offline/many.py --all "unitpage forever views" "unitpage forever use" "unitpage retail use" ...
-- arg 2: views (arg 3: a language: long, deDE...), use, cost, kit (the in-game test itself, in pretend time), or a view to leave open for a picture ("unit:bars:TARGET").
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, lang = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3]
local shot = what:find(":") ~= nil
local out = "Tools/style-lab/out/unitpage-" .. client .. "-" .. what:gsub("%W", "-") .. (lang or "") .. ".json"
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
	local db = ns.GetDB()
	local warned = #wow.warnings
	if not (ns.unitPage and ns.castPage) then return Check(false, "the pages are there") end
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
	local VIEWS = {}
	for _, P in ipairs({ ns.unitPage, ns.castPage }) do
		local spec, list = P.spec, { { "home" } }
		for _, id in ipairs({ "all", "" }) do
			for _, each in ipairs(id == "all" and { { "all" } } or spec.ids) do
				if each[1] ~= "all" then list[#list + 1] = { "one", each[1] } end
				for _, t in ipairs(spec.views) do
					if each[1] == "all" or not (spec.lacks and spec.lacks(each[1], t)) then list[#list + 1] = { t, each[1] } end
				end
			end
		end
		VIEWS[P] = list
	end
	local function Page(P) for _, page in pairs(P.pages) do if page:IsShown() then return page end end end
	local function Open(P, t, r) P.Go({ t = t, r = r or "all" }) Flush(SettingsPanel, 0.1) return Page(P) end
	-- What's drawn: a frame's or a bar's look as the game gets it.
	local function Drawn(P, id, key)
		if P == ns.unitPage then return ns.UnitStyleView(id)[key] end
		return ns.CastLookForTest and ns.CastLookForTest(id)[key]
	end
	local function Each(P)
		ns.OpenOptions(P.PAGE)
		Flush(SettingsPanel, 0.6)
		Check(P.under and P.under:IsVisible(), P.PAGE .. " opens")
		Check(not P.note:IsShown(), P.PAGE .. " is on")
		for _, view in ipairs(VIEWS[P]) do
			local name = P.PAGE .. " " .. view[1] .. (view[2] and ":" .. view[2] or "")
			local ok, page = pcall(Open, P, view[1], view[2])
			Check(ok, name .. " opens", page)
			if ok and page then
				local low
				for _, box in ipairs({ page:GetChildren() }) do
					if box:IsShown() and box:GetBottom() then low = math.min(low or 9e9, box:GetBottom()) end
				end
				local floor = P.canvas.scroll:GetBottom()
				Check(low and low >= floor, name .. " fits without scrolling", ("%.0f past"):format(floor - (low or 0)))
				Check((P.canvas.scroll:GetVerticalScrollRange() or 0) < 1, name .. ": no scroll bar")
				for _, frame in ipairs(page.box and page.box.rows or {}) do
					if frame:IsShown() then
						local right = frame.row.t == "nav" and frame:GetRight() - 30 - 60 or frame.control:GetLeft()
						local wide = frame.name:GetStringWidth()
						if lang == "long" and frame.name:GetWidth() > 0 then wide = math.min(wide, frame.name:GetWidth()) end
						local room = right - (frame.name:GetLeft() + wide)
						Check(room >= 4, name .. " > " .. frame.row.l .. ": its name and control apart", ("%.0f"):format(room))
					end
				end
				for _, list in ipairs({ page.kinds or {}, page.looks or {} }) do
					for _, line in pairs(list) do
						local wide, sum = line.name:GetStringWidth(), line.sum:GetStringWidth()
						if lang == "long" and line.name:GetWidth() > 0 then wide = math.min(wide, line.name:GetWidth()) end
						if line.sum:GetWidth() > 0 then sum = math.min(sum, line.sum:GetWidth()) end
						Check(wide + 18 + sum + 30 <= line:GetWidth(), name .. " > " .. line.name:GetText() .. ": name and value apart")
					end
				end
				for shape, tile in pairs(page.tiles or {}) do
					local wide = tile.words:GetStringWidth()
					if tile.words:GetWidth() > 0 then wide = math.min(wide, tile.words:GetWidth()) end
					Check(wide <= tile:GetWidth(), name .. " > " .. shape .. ": its word in its tile", wide)
				end
				-- (The frames or bars: inside the stage, none over another.)
				local boxes, n = {}, 0
				for key, unit in pairs(P.units) do
					if unit:IsShown() then
						n = n + 1
						local l, b, w, h = unit:GetRect()
						local k = unit:GetEffectiveScale() / P.stage:GetEffectiveScale()
						l, b, w, h = l * k, b * k, w * k, h * k
						Check(l >= P.stage:GetLeft() - 0.5 and l + w <= P.stage:GetRight() + 0.5 and b >= P.stage:GetBottom() - 0.5 and b + h <= P.stage:GetTop() + 0.5,
							name .. ": " .. key .. " inside the stage", ("%.0f %.0f %.0f %.0f"):format(l, b, w, h))
						for _, o in ipairs(boxes) do
							Check(l >= o[1] + o[3] or o[1] >= l + w or b >= o[2] + o[4] or o[2] >= b + h, name .. ": " .. key .. " clear of the others")
						end
						boxes[#boxes + 1] = { l, b, w, h }
					end
				end
				for key, unit in pairs(P.units) do
					for part, spot in pairs(unit:IsShown() and unit.spots or {}) do
						local l, b, w, h = spot:GetRect()
						Check(l and l == l and b == b and w == w and h == h and w > 1 and h > 1, name .. ": " .. key .. "'s " .. part .. " is on the stage", tostring(b) .. " " .. tostring(h))
					end
				end
				Check(view[1] == "home" and n == #P.spec.ids or n == 1, name .. ": what's on the stage", n)
			end
		end
	end
	local function Use(P)
		ns.OpenOptions(P.PAGE)
		Flush(SettingsPanel, 0.6)
		local cast = P == ns.castPage
		local function Try(name, fn, after)
			local before = Snap()
			tried = tried + 1
			local ok, err = pcall(fn)
			if not ok then return Check(false, name, err) end
			if #Diff(before, Snap()) == 0 then return Check(false, name .. ": changes nothing") end
			if after then after(name) end
			Check(ns.CanUndoEdit(ns.EditsPage()), name .. ": Undo is there")
			ns.UndoHere()
			local left = Diff(before, Snap())
			Check(#left == 0, name .. ": Undo puts it back", table.concat(left, " | "):sub(1, 300))
		end
		local function Rows(where, id)
			for _, frame in ipairs(Page(P).box and Page(P).box.rows or {}) do
				local row, control = frame.row, frame.control
				local name = where .. " > " .. row.l
				if frame:IsShown() and not (frame.shield and frame.shield:IsShown()) and row.t ~= "nav" then
					-- What was picked is what's drawn; one's own has a gold dot, that clears it; All's has none.
					local function After(at)
						if row.k and not row.key then
							local want = P.Value(id, row.k)
							if row.k:find("[RGB]$") == nil and not ns.IsGeneralStyle(want) then
								for _, each in ipairs(id == "all" and P.spec.ids or { { id } }) do
									if not (cast and not ns.CastLookForTest) then
										local got = Drawn(P, each[1], row.k)
										Check(ns.RowKit.Same(got, want), at .. ": drawn on " .. each[1], tostring(got) .. " not " .. tostring(want))
									end
								end
							end
						end
						if id == "all" then return Check(not frame.own:IsShown(), at .. ": no gold dot for all") end
						if not row.key and not P.HasOwn(id, row.keys or { row.k }) then return end -- (the same as All's: none of its own)
						if row.l == "Theme" or row.key == "plateCastPlayerWidthPx" then return end
						if not frame.own:IsShown() then return Check(row.key and row:own() == false, at .. ": a gold dot") end
						frame.own:Click()
						Check(not frame.own:IsVisible(), at .. ": the dot clicked, the usual again")
						ns.Studio.Undo()
						P.Draw()
					end
					if row.t == "sw" then
						Try(name, function() control:Click() end, After)
					elseif row.t == "seg" then
						for _, b in ipairs(control.buttons) do
							if b:IsShown() and not b.on then
								Try(name .. " = " .. tostring(b.value), function() b:Click() end, function(at) Check(b.on, at .. ": picked") After(at) end)
							end
						end
					elseif row.t == "col" then
						for i, b in ipairs(control.dots) do
							if (i <= 3 or i == 8) and not b.on and not b.more then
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
						local words = control.words:GetText() or ""
						Check(words ~= "" and not words:find("^%l"), name .. ": its value has a name", words)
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
		for _, view in ipairs(VIEWS[P]) do
			local t, id = view[1], view[2] or "all"
			if t ~= "home" and (id == "all" or id == "PLAYER" or id == "TARGET" or t == "one" or t == "border") then
				local page = Open(P, t, id)
				local where = t .. ":" .. id
				Rows(where, id)
				-- (Rows only there once another says so: that first, then the lot again.)
				local turn = { bars = { "ufHealthColor", "health" }, strip = { "ufNameBack", "custom" }, border =
					{ cast and "plateCastBorder" or "ufBorder", "custom" }, bar = { "plateCastFill", "flat" } }
				if turn[t] and not (t == "bars" and not ns.CanColorByHealth) then
					P.Write("test", P.Changes(id, { turn[t] }))
					if t == "bars" then P.Write("test", P.Changes(id, { { "ufGradient", "on" }, { "ufPowerGradient", "on" } })) end
					Rows(where .. ", turned", id)
					P.Write("test", P.Changes(id, { { turn[t][1], ns.DEFAULTS[turn[t][1]] } }))
					if t == "bars" then P.Write("test", P.Changes(id, { { "ufGradient", "off" }, { "ufPowerGradient", "off" } })) end
					if id ~= "all" then Check(not P.HasOwn(id) and not db[P.spec.gate .. id], where .. ": as All's again, nothing its own, its gate off") end
				end
				-- (A gradient picked, turned and taken off again by its dots: nothing its own is left behind.)
				if t == "bars" and id ~= "all" then
					local function RowAt(k) for _, frame in ipairs(page.box.rows) do if frame.row.k == k then return frame end end end
					local function Pick(k, n)
						local control = RowAt(k).control
						local list = control.dots or control.buttons
						list[n]:Click()
					end
					Check(not RowAt("ufGradDir"):IsShown(), where .. ": no Direction without a gradient")
					Pick("ufGradient", 5)
					Pick("ufPowerGradient", 2)
					Pick("ufGradDir", 3)
					Check(P.Value(id, "ufGradient") == "on" and P.Value(id, "ufPowerGradient") == "shade" and P.Value(id, "ufGradDir") == "down", where .. ": both fade, downward")
					Pick("ufGradient", 1)
					Check(P.Value(id, "ufGradDir") == "down" and RowAt("ufGradDir"):IsShown(), where .. ": the power bar's still goes that way")
					Pick("ufPowerGradient", 1)
					Check(not P.HasOwn(id) and not db[P.spec.gate .. id], where .. ": none again, nothing its own")
				end
				for shape, tile in pairs(page.tiles or {}) do
					if not tile.on then
						Try(where .. " shape " .. shape, function() tile:Click() end, function(at)
							Check(tile.on, at .. ": picked")
							Check(ns.UnitStyleView(id == "all" and "PET" or id).ufShape == shape, at .. ": drawn")
							Check(page.shapeOwn:IsShown() == (id ~= "all"), at .. ": its gold dot")
						end)
					end
				end
			end
		end
		-- One's own stays while All's changes; the rest of it follows.
		local size, font = cast and "plateCastTextSize" or "ufNameSize", cast and "plateCastFont" or "ufFont"
		P.Write("test", P.Changes("TARGET", { { size, 1.2 } }))
		P.Write("test", P.Changes("all", { { size, 1.4 }, { font, "game" } }))
		Check(P.Value("TARGET", size) == 1.2 and P.Value("PLAYER", size) == 1.4 and P.Value("TARGET", font) == "game", "its own size stays, its font follows All's")
		local page = Open(P, "home")
		Check(page.kinds.TARGET.own:IsShown() and not page.kinds.PLAYER.own:IsShown(), "home: a gold dot on the changed one alone")
		Try("home's gold dot", function() page.kinds.TARGET.own:Click() end, function() Check(not page.kinds.TARGET.own:IsShown(), "home's gold dot: gone") end)
		-- What was parked under a look turned off by a theme doesn't come back with the first change.
		db[P.spec.gate .. "TARGET"] = false
		P.Write("test", P.Changes("TARGET", { { font, "general" } }))
		Check(db[P.spec.gate .. "TARGET"] == true and db[ns.OwnLookKey(size, "TARGET")] == nil, "a first change: only that is its own")
		-- Clicks on the stage; Back.
		Open(P, "home")
		P.units.TARGET:Click()
		Check(P.view.t == "one" and P.view.r == "TARGET", "one clicked opens it", P.view.t)
		P.units[cast and "TARGET" or "TARGET"].spots[cast and "text" or "name"]:Click()
		Check(P.view.t == (cast and "text" or "name") and P.view.r == "TARGET", "its name clicked opens its name", P.view.t)
		P.Back()
		Check(P.view.t == "one", "Back: it again", P.view.t)
		P.Back()
		Check(P.view.t == "home", "Back: the first page", P.view.t)
		-- The page off: grey, and says so.
		db[P.spec.switch] = false
		P.Draw()
		Check(P.shield:IsShown() and P.note:IsShown(), "the page off: grey, with its note")
		if P.unused then Check(not P.unused:IsShown(), "off: no second note") end
		db[P.spec.switch] = true
		P.Draw()
		Check(not P.shield:IsShown() and not P.note:IsShown(), "the page on again")
		-- (Cast Bars: said while all three go by the game's look, on the first page and the shared ones alone.)
		if P.unused then
			local was = {}
			for _, id in ipairs({ "PLAYER", "TARGET", "BOSS" }) do
				was[id] = db["plateCastOn_" .. id]
				db["plateCastOn_" .. id] = false
			end
			ns.BumpSettings()
			Open(P, "home")
			Check(P.unused:IsShown(), "all three the game's: the first page says so")
			-- (Clear of the bars and of the pick at the top right, its words half as long again too.)
			local function Clear(where)
				local note = P.unused
				local wide, low, high = note:GetStringWidth() * 1.5, note:GetBottom(), note:GetTop()
				local left = note:GetLeft()
				for id, unit in pairs(P.units) do
					if unit:IsVisible() then
						local k = unit:GetEffectiveScale() / note:GetEffectiveScale()
						local l, r, b, top = unit:GetLeft() * k, unit:GetRight() * k, unit:GetBottom() * k, unit:GetTop() * k
						Check(l >= left + wide or r <= left or b >= high or top <= low, where .. ": the note clear of " .. id,
							("note %.0f-%.0f, %.0f-%.0f; bar %.0f-%.0f, %.0f-%.0f"):format(left, left + wide, low, high, l, r, b, top))
					end
				end
				if P.pick:IsVisible() then Check(P.pick:GetLeft() >= left + wide, where .. ": the note clear of the pick") end
			end
			Clear("first page")
			for _, view in ipairs({ "bar", "text", "icon", "border" }) do
				Open(P, view)
				Check(P.unused:IsShown(), "...and the shared page " .. view)
				Clear(view)
			end
			Open(P, "bar", "TARGET")
			Check(not P.unused:IsShown(), "...not one bar's own page")
			db.plateCastOn_BOSS = true
			ns.BumpSettings()
			Open(P, "home")
			Check(not P.unused:IsShown(), "one of them by the shared look: no note")
			for id, value in pairs(was) do db["plateCastOn_" .. id] = value end
			ns.BumpSettings()
		end
		if cast then
			-- Going by another look: only what counts over it can be changed.
			page = Open(P, "one", "TARGET")
			P.Write("test", { { "plateCastOn_TARGET", false } })
			page = Open(P, "one", "TARGET")
			Check(page.box.rows[2].shield:IsShown() and not (page.box.rows[1].shield and page.box.rows[1].shield:IsShown()), "the game's look: its parts grey, Look not")
			db.plateCastOn_TARGET = true
			db.playerCastStyle = false
			page = Open(P, "one", "PLAYER")
			Check(page.head.switch:IsShown() and page.box.rows[1].shield:IsShown(), "your bar's old tab off: grey, with its switch")
			page.head.switch:Click()
			Check(db.playerCastStyle == true and not page.head.switch:IsShown(), "its switch turns it on, and goes")
			ns.OpenOptions("Unit Style")
			Flush(SettingsPanel, 0.3)
			ns.OpenOptions("Player Cast Style")
			Flush(SettingsPanel, 0.6)
			Check(P.under:IsVisible() and P.view.t == "one" and P.view.r == "PLAYER", "your cast bar's old page: Cast Bars, at your bar", P.view.t)
		end
	end
	-- (/cine debug unitstylepage itself, in pretend time: its verdicts, nothing left changed.)
	if what == "kit" then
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
		-- (No real player frame here: its name as big as the look says.)
		PlayerName = { GetFont = function() return "f", 10 * ns.UnitStyleView("PLAYER").ufNameSize, "" end }
		ns.HandleSlash("debug unitstylepage")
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
			log = CinematicDB.unitStylePageTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
		end
		for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 230)) end
		Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do
			if not line:find("^unitStylePageTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end
		end
		Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
	end
	if what == "kit" then
		print(("%s unitpage %s kit: %d failed"):format(fails == 0 and "PASS" or "FAIL", client, fails))
		return
	end
	for _, P in ipairs({ ns.unitPage, ns.castPage }) do
		if what == "use" then
			Use(P)
		elseif what == "cost" then
			ns.OpenOptions(P.PAGE)
			Flush(SettingsPanel, 0.6)
			local function Cost(name, times, fn)
				fn(1)
				collectgarbage() collectgarbage("stop")
				local kb, at = collectgarbage("count"), os.clock()
				for i = 1, times do fn(i) end
				print(("COST %s, %s: %.2f ms, %.1f KB"):format(P.PAGE, name, (os.clock() - at) * 1000 / times, (collectgarbage("count") - kb) / times))
				collectgarbage("restart")
			end
			Cost("home drawn again", 50, function() P.Home() end)
			Cost("a part's view drawn again", 50, function() P.Go({ t = P.spec.views[1], r = "TARGET" }) end)
			P.Home()
			Cost("a frame or bar pointed at", 50, function(i) P.Point(i % 2 == 0 and "PLAYER" or "TARGET") end)
			P.Point(nil)
			Cost("one setting changed", 50, function(i) P.Write("test", P.Changes("all", { { P == ns.castPage and "plateCastTextSize" or "ufNameSize", 1 + i % 7 / 10 } })) end)
		else
			local before = Snap()
			Each(P)
			Check(#Diff(before, Snap()) == 0, P.PAGE .. ": opening views changes nothing", table.concat(Diff(before, Snap()), " | "):sub(1, 300))
		end
	end
	for i = warned + 1, #wow.warnings do Check(false, "warning", wow.warnings[i]) end
	print(("%s unitpage %s %s%s: %d tried, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, lang and " " .. lang or "", tried, fails))
end
if shot then
	-- (A view for a picture: the page opens on it.)
	local which, t, r = what:match("^(%w+):(%w+):?(%w*)$")
	local real = dofile
	dofile = function(path, ...)
		local made = real(path, ...)
		if not path:find("offline/load.lua", 1, true) then return made end
		return function(...)
			local all = { made(...) }
			local P = all[1][which .. "Page"]
			local go, done = P.Go, nil
			function P.Go(v)
				if not done then done = { t = t, r = r ~= "" and r or "all" } v = t ~= "home" and done or v elseif t ~= "home" then v = done end
				return go(v)
			end
			return unpack(all)
		end
	end
end
local only = what:find("^cast:") and "cast style" or what:find("^unit:") and "unit style" or "unit style"
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=" .. only .. ",on=styleGeneral,on=unitCastStyle,on=ufStyle" .. (lang and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
