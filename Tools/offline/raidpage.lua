-- Party & Raid > Style's one page (Style/RaidPage.lua, on UnitPage.lua's MakePage), in the Menu Lab's window, as
-- unitpage.lua's: every view opens clean and fits; every control changes a saved setting, is what's drawn, and Undo puts
-- all of it back; a group's own gold dots; the party drawn as unit frames sends you to Unit Frames; one page off.
--   python -I Tools/offline/many.py --all "raidpage forever views" "raidpage retail views long" "raidpage forever use" "raidpage retail use" ...
-- arg 2: views (arg 3: a language: long, deDE...), use (every control; arg 3: only that group's, all, RAID...), go (clicks,
-- Back, a group's own beside All's, the page off, the party elsewhere), cost, kit (the in-game test itself, in pretend time), or a view to
-- leave open for a picture ("raid:bars:RAID").
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, lang = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3]
local shot = what:find(":") ~= nil
local out = "Tools/style-lab/out/raidpage-" .. client .. "-" .. what:gsub("%W", "-") .. (lang or "") .. ".json"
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
	local db, P = ns.GetDB(), ns.raidPage
	local warned = #wow.warnings
	if not P then return Check(false, "the page is there") end
	if shot then return end
	local spec = P.spec
	-- (No raid frames here: the party's drawn as raid frames unless a check says not.)
	local raidParty = true
	ns.RaidStyleParty = function() return raidParty end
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
	local VIEWS = { { "home" } }
	for _, t in ipairs(spec.views) do VIEWS[#VIEWS + 1] = { t, "all" } end
	for _, each in ipairs(spec.ids) do
		VIEWS[#VIEWS + 1] = { "one", each[1] }
		for _, t in ipairs(spec.views) do VIEWS[#VIEWS + 1] = { t, each[1] } end
	end
	local function Page() for _, page in pairs(P.pages) do if page:IsShown() then return page end end end
	local function Open(t, r) P.Go({ t = t, r = r or "all" }) Flush(SettingsPanel, 0.1) return Page() end
	local function Drawn(id, key) return ns.RaidStyleView(id)[(key:gsub("^rf", "uf"))] end
	local function Inside(name, key, frame, clear, boxes)
		local l, b, w, h = frame:GetRect()
		local k = frame:GetEffectiveScale() / P.stage:GetEffectiveScale()
		l, b, w, h = l * k, b * k, w * k, h * k
		Check(l >= P.stage:GetLeft() - 0.5 and l + w <= P.stage:GetRight() + 0.5 and b >= P.stage:GetBottom() - 0.5 and b + h <= P.stage:GetTop() + 0.5,
			name .. ": " .. key .. " inside the stage", ("%.0f %.0f %.0f %.0f"):format(l, b, w, h))
		for _, o in ipairs(clear and boxes or {}) do
			Check(l >= o[1] + o[3] or o[1] >= l + w or b >= o[2] + o[4] or o[2] >= b + h, name .. ": " .. key .. " clear of the others")
		end
		boxes[#boxes + 1] = { l, b, w, h }
	end
	local function Each()
		Check(P.under and P.under:IsVisible(), P.PAGE .. " opens")
		Check(not P.note:IsShown(), P.PAGE .. " is on")
		for _, view in ipairs(VIEWS) do
			local name = view[1] .. (view[2] and ":" .. view[2] or "")
			local ok, page = pcall(Open, view[1], view[2])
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
						Check(right - (frame.name:GetLeft() + wide) >= 4, name .. " > " .. frame.row.l .. ": its name and control apart")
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
				-- (The groups: inside the stage, none over another; every frame of theirs too, and its parts to click.)
				local boxes, n = {}, 0
				for key, unit in pairs(P.units) do
					if unit:IsShown() then
						n = n + 1
						Inside(name, key, unit, true, boxes)
						local tiles = {}
						for i, tile in ipairs(unit.holder.tiles) do Inside(name, key .. " frame " .. i, tile, true, tiles) end
						for part, spot in pairs(unit.spots) do
							local l, b, w, h = spot:GetRect()
							Check(l and l == l and b == b and w == w and h == h and w > 1 and h > 1, name .. ": " .. key .. "'s " .. part .. " is on the stage")
						end
					end
				end
				Check(view[1] == "home" and n == #spec.ids or n == 1, name .. ": what's on the stage", n)
			end
		end
	end
	local function Use()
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
		local function Rows(where, id)
			for _, frame in ipairs(Page().box and Page().box.rows or {}) do
				local row, control = frame.row, frame.control
				local name = where .. " > " .. row.l
				if frame:IsShown() and not (frame.shield and frame.shield:IsShown()) and row.t ~= "nav" then
					-- What was picked is what's drawn; one's own has a gold dot, that clears it; All's has none.
					local function After(at)
						if row.k and not row.key then
							local want = P.Value(id, row.k)
							if row.k:find("[RGB]$") == nil and not ns.IsGeneralStyle(want) then
								for _, each in ipairs(id == "all" and { { "all" }, unpack(spec.ids) } or { { id } }) do
									local got = Drawn(each[1], row.k)
									Check(ns.RowKit.Same(got, want), at .. ": drawn on " .. each[1], tostring(got) .. " not " .. tostring(want))
								end
							end
						end
						if id == "all" then return Check(not frame.own:IsShown(), at .. ": no gold dot for all") end
						if not row.key and not P.HasOwn(id, row.keys or { row.k }) then return end -- (the same as All's: none of its own)
						if row.l == "Theme" then return end
						if not frame.own:IsShown() then return Check(false, at .. ": a gold dot") end
						frame.own:Click()
						Check(not frame.own:IsVisible(), at .. ": the dot clicked, the usual again")
						ns.Studio.Undo()
						P.Draw()
					end
					if row.t == "seg" then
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
		for _, view in ipairs(what == "use" and VIEWS or {}) do
			local t, id = view[1], view[2] or "all"
			if t ~= "home" and (not lang or lang == id) then
				Open(t, id)
				local where = t .. ":" .. id
				Rows(where, id)
				-- (Rows only there once another says so: that first, then the lot again.)
				local turn = { bars = { { "rfHealthColor", "health" }, { "rfGradient", "on" } }, border = { { "rfBorder", "custom" } },
					background = { { "rfBorder", "thin" } } }
				if turn[t] then
					local before, start = Snap(), {}
					P.Write("test", P.Changes(id, turn[t]))
					Rows(where .. ", turned", id)
					for i, each in ipairs(turn[t]) do start[i] = { each[1], ns.DEFAULTS[each[1]] } end
					P.Write("test", P.Changes(id, start))
					if id ~= "all" then Check(not P.HasOwn(id) and not db[spec.gate .. id], where .. ": as All's again, nothing its own, its gate off") end
					local left = {}
					for _, line in ipairs(Diff(before, Snap())) do if not line:find("^studio") and not line:find("^rf.*nil > ") then left[#left + 1] = line end end
					Check(#left == 0, where .. ": the turn put back", table.concat(left, " | "):sub(1, 300))
				end
			end
		end
		if what == "use" then return end
		-- One's own stays while All's changes; the rest of it follows. The opacity isn't the background color's.
		P.Write("test", P.Changes("RAID", { { "rfNameSize", 1.2 } }))
		P.Write("test", P.Changes("all", { { "rfNameSize", 1.4 }, { "rfFont", "game" } }))
		Check(P.Value("RAID", "rfNameSize") == 1.2 and P.Value("PARTY", "rfNameSize") == 1.4 and P.Value("RAID", "rfFont") == "game", "its own size stays, its font follows All's")
		P.Write("test", P.Changes("PARTY", { { "rfGround", 0.4 } }))
		Check(db.rfGround_PARTY == 0.4 and db.rfGroundR_PARTY == nil and db.rfGroundColor_PARTY == nil, "an opacity of its own takes no color along")
		P.Write("test", P.Clear("PARTY"))
		local page = Open("home")
		Check(page.kinds.RAID.own:IsShown() and not page.kinds.PARTY.own:IsShown(), "home: a gold dot on the changed one alone")
		Try("home's gold dot", function() page.kinds.RAID.own:Click() end, function() Check(not page.kinds.RAID.own:IsShown(), "home's gold dot: gone") end)
		-- What was parked under a look turned off by a theme doesn't come back with the first change.
		db.rfOwn_RAID = false
		P.Write("test", P.Changes("RAID", { { "rfFont", "general" } }))
		Check(db.rfOwn_RAID == true and db.rfNameSize_RAID == nil, "a first change: only that is its own")
		-- Clicks on the stage; Back.
		Open("home")
		P.units["RAID+"]:Click()
		Check(P.view.t == "one" and P.view.r == "RAID", "a group clicked opens it", P.view.t)
		for _, part in ipairs({ "name", "bars", "background" }) do
			P.units.RAID.spots[part .. "2"]:Click()
			Check(P.view.t == part and P.view.r == "RAID", "its " .. part .. " clicked opens it", P.view.t)
		end
		P.Back()
		Check(P.view.t == "one", "Back: it again", P.view.t)
		P.Back()
		Check(P.view.t == "home", "Back: the first page", P.view.t)
		-- Its frames' parts over one another: the name over the bar over the background.
		local spots = P.units.RAID.spots
		Check(spots.name1:GetFrameLevel() > spots.bars1:GetFrameLevel() and spots.bars1:GetFrameLevel() > spots.background1:GetFrameLevel(), "the name's spot over the bar's over the background's")
		-- The page off: grey, says so, and nothing to undo on it.
		db.rfStyle = false
		ns.BumpSettings()
		P.Draw()
		Check(P.shield:IsShown() and P.note:IsShown() and not P.undo:IsShown(), "the page off: grey, with its note, no Undo under it")
		Check(ns.RaidStyleView("RAID").ufNameSize == 1, "the page off: the game's look")
		db.rfStyle = true
		ns.BumpSettings()
		P.Draw()
		Check(not P.shield:IsShown() and not P.note:IsShown(), "the page on again")
		-- The party drawn as unit frames: not on the stage, its line goes to Unit Frames, at Party.
		raidParty = false
		page = Open("home")
		Check(not P.units["PARTY+"]:IsShown() and P.units["RAID+"]:IsShown(), "the party as unit frames: not on this stage")
		Check((page.kinds.PARTY.sum:GetText() or ""):find(ns.L["Unit Frames"], 1, true), "its line says where it is", page.kinds.PARTY.sum:GetText())
		page.kinds.PARTY:Click()
		Flush(SettingsPanel, 0.6)
		Check(ns.unitPage.under:IsVisible() and ns.unitPage.view.t == "one" and ns.unitPage.view.r == "PARTY", "its line opens Unit Frames at Party", ns.unitPage.view.t)
		raidParty = true
		-- A second visit starts on the first page, not where the last link went.
		ns.OpenOptions("Raid Style")
		Flush(SettingsPanel, 0.6)
		ns.OpenOptions("Unit Style")
		Flush(SettingsPanel, 0.6)
		Check(ns.unitPage.view.t == "home", "Unit Frames opened again: its first page", ns.unitPage.view.t)
	end
	-- (/cine debug raidstylepage itself, in pretend time: its verdicts, nothing left changed.)
	local function Kit()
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
		local function Nothing() end
		StaticPopup_Visible, StaticPopup_Hide = Nothing, Nothing
		ns.PadTestBox, ns.PadTestBoxHide = Nothing, Nothing
		local cine = false
		ns.IsCineModeOn = function() return cine end
		Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
		ns.lastCinematic = false
		ns.HandleSlash("debug raidstylepage")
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
			log = CinematicDB.raidStylePageTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
		end
		for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 230)) end
		Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do
			if not line:find("^raidStylePageTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end
		end
		Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
	end
	ns.OpenOptions(P.PAGE)
	Flush(SettingsPanel, 0.6)
	if what == "kit" then
		Kit()
	elseif what == "use" or what == "go" then
		Use()
	elseif what == "cost" then
		local function Cost(name, times, fn)
			fn(1)
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for i = 1, times do fn(i) end
			print(("COST %s: %.2f ms, %.1f KB"):format(name, (os.clock() - at) * 1000 / times, (collectgarbage("count") - kb) / times))
			collectgarbage("restart")
		end
		Cost("home drawn again", 50, function() P.Home() end)
		Cost("a part's view drawn again", 50, function() P.Go({ t = "bars", r = "RAID" }) end)
		P.Home()
		Cost("a group pointed at", 50, function(i) P.Point(i % 2 == 0 and "PARTY" or "RAID") end)
		P.Point(nil)
		Cost("one setting changed", 50, function(i) P.Write("test", P.Changes("all", { { "rfNameSize", 1 + i % 7 / 10 } })) end)
		local view = ns.RaidStyleView("RAID")
		Cost("a raid frame's look read, ten settings", 5000, function()
			return { view.ufTexture, view.ufBorder, view.ufHealthColor, view.ufGradient, view.ufNameColor, view.ufFont, view.ufOutline, view.ufNameSize,
				view.ufShadow, view.ufGround }
		end)
	else
		local before = Snap()
		Each()
		Check(#Diff(before, Snap()) == 0, "opening views changes nothing", table.concat(Diff(before, Snap()), " | "):sub(1, 300))
	end
	for i = warned + 1, #wow.warnings do Check(false, "warning", wow.warnings[i]) end
	print(("%s raidpage %s %s%s: %d tried, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, lang and " " .. lang or "", tried, fails))
end
if shot then
	-- (A view for a picture: the page opens on it.)
	local t, r = what:match("^raid:(%w+):?(%w*)$")
	local real = dofile
	dofile = function(path, ...)
		local made = real(path, ...)
		if not path:find("offline/load.lua", 1, true) then return made end
		return function(...)
			local all = { made(...) }
			local ns = all[1]
			local P = ns.raidPage
			ns.RaidStyleParty = function() return true end
			local go, done = P.Go, nil
			function P.Go(v)
				if t ~= "home" then
					done = done or { t = t, r = r ~= "" and r or "all" }
					v = done
				end
				return go(v)
			end
			return unpack(all)
		end
	end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=raid style,on=styleGeneral,on=rfStyle"
	.. (lang and what ~= "use" and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
