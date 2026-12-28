-- Interface > Chat > Style, one page (Style/ChatPage.lua), in the Menu Lab's window: both views open clean and fit;
-- every control changes a saved setting and Undo puts all of it back; a choice pointed at saves nothing; the gold dots;
-- the page off; Reset's list whole; the gold link on Interface > Chat.
--   python -I Tools/offline/many.py --all "chatstylepage forever views" "chatstylepage forever use" "chatstylepage retail use"
-- arg 2: views (arg 3: a language: long, deDE...), use, cost, kit (the in-game test itself, in pretend time), or
-- "at:<view>" to leave open for a picture (arg 4: settings, key=value;key=value).
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, lang, set = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3], arg and arg[4]
if lang == "" or lang == "-" then lang = nil end
local shot = what:match("^at:(%w+)$")
local out = "Tools/style-lab/out/chatstylepage-" .. client .. "-" .. what:gsub("%W", "-") .. (lang or "") .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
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
	local db, P = ns.GetDB(), ns.chatPage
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
	local function Rows(view)
		local list = {}
		for _, box in ipairs(P.pages[view].boxes) do for _, frame in ipairs(box.rows) do list[#list + 1] = frame end end
		return list
	end
	local function Open(view) P.Open(view) Flush(SettingsPanel, 0.1) return P.pages[view] end
	local function Start()
		ns.OpenOptions(P.PAGE)
		Flush(SettingsPanel, 0.6)
		Check(P.under and P.under:IsVisible(), "opens")
		Check(not P.note:IsShown(), "is on")
	end
	if what == "views" then
		local before = Snap()
		Start()
		for _, view in ipairs({ "home", "text" }) do
			local page = Open(view)
			Check(page and page:IsShown() and P.view == view, view .. " opens")
			local floor, last = P.canvas.scroll:GetBottom(), page.boxes[#page.boxes]
			Check(last:GetBottom() >= floor and (P.canvas.scroll:GetVerticalScrollRange() or 0) < 1, view .. " fits without scrolling", floor - last:GetBottom())
			for _, frame in ipairs(Rows(view)) do
				if frame:IsShown() then
					local wide = frame.name:GetStringWidth()
					if lang == "long" and frame.name:GetWidth() > 0 then wide = math.min(wide, frame.name:GetWidth()) end
					local room = frame.control:GetLeft() - (frame.name:GetLeft() + wide)
					Check(room >= 4, view .. " > " .. frame.row.l .. ": its name and control apart", ("%.0f"):format(room))
				end
			end
		end
		Open("home")
		Check(P.pages.home.boxes[1]:GetBottom() > P.pages.home.boxes[2]:GetTop(), "the two boxes apart")
		local S, stage = P.sample, P.stage
		Check(S.tabs[1]:GetLeft() >= stage:GetLeft() and S.back:GetBottom() >= stage:GetBottom() and S.tabs[1].words:GetTop() <= stage:GetTop(), "the chat window is inside the stage")
		Check(S.tabs[1]:GetRight() <= S.tabs[2]:GetLeft() + 1.5, "its tabs side by side")
		for i = 1, 5 do Check(type(S.lines[i]:GetText()) == "string" and S.lines[i]:GetText() ~= "", "line " .. i .. " has words") end
		Check(#Diff(before, Snap()) == 0, "looking changes nothing", table.concat(Diff(before, Snap()), " | "))
	elseif what == "use" then
		Start()
		local function Try(name, fn, check)
			local before = Snap()
			local ok, err = pcall(fn)
			Check(ok, name .. " runs", err)
			Check(#Diff(before, Snap()) > 0, name .. ": changes a setting")
			if check then check(name) end
			Check(P.undo:IsShown(), name .. ": Undo there")
			P.undo:Click()
			local left = Diff(before, Snap())
			Check(#left == 0, name .. ": Undo puts all of it back", table.concat(left, " | "))
		end
		local kinds = 0
		for _, view in ipairs({ "home", "text" }) do
			Open(view)
			for _, frame in ipairs(Rows(view)) do
				local row, control, name = frame.row, frame.control, view .. " > " .. frame.row.l
				local function After(at)
					Check(frame.own:IsShown(), at .. ": its gold dot there")
					frame.own:Click()
					Check(not frame.own:IsShown(), at .. ": the dot clicked, the usual again")
					ns.Studio.Undo()
					P.Draw()
				end
				if frame:IsShown() and row.t == "seg" then
					for _, b in ipairs(control.buttons) do
						if b:IsShown() and not b.on then
							kinds = kinds + 1
							local before, looks = Snap(), S
							b:GetScript("OnEnter")(b)
							Check(P.peek ~= nil and #Diff(before, Snap()) == 0, name .. ": pointed at, shown and nothing saved")
							b:GetScript("OnLeave")(b)
							Check(P.peek == nil and #Diff(before, Snap()) == 0, name .. ": left, as it was")
							Try(name .. " = " .. tostring(b.value), function() b:Click() end, function(at)
								Check(P.Value(row.k) == b.value, at .. ": picked")
								After(at)
							end)
						end
					end
				elseif frame:IsShown() and row.t == "sel" then
					local list
					local open = ns.Studio.C.OpenList
					ns.Studio.C.OpenList = function(_, options, now, onPick) list = { options, now, onPick } end
					control:Click()
					ns.Studio.C.OpenList = open
					local n = 0
					for _, option in ipairs(list[1]) do
						if option.value ~= list[2] and n < 4 then
							n = n + 1
							Try(name .. " = " .. tostring(option.value), function() list[3](option.value) end, After)
						end
					end
					Check(n > 0, name .. ": something else to pick")
				end
			end
		end
		Check(kinds == 11, "every other choice clicked", kinds)
		-- The stage says it: the names short, the art gone.
		Open("home")
		db.chatLookNames, db.chatLookTabs, db.chatLookBack = "letter", "plain", "none"
		P.Draw()
		Check(P.sample.lines[5]:GetText():find("[Gen]", 1, true) and P.sample.lines[2]:GetText():find("[G]", 1, true), "the stage: General is [Gen], Guild [G]", P.sample.lines[5]:GetText())
		Check(P.sample.tabs[1].line:IsShown() and not P.sample.tabs[2].line:IsShown() and not P.sample.tabs[1].art[1]:IsShown(), "the stage: plain tabs")
		Check(P.sample.back:GetAlpha() == 0, "the stage: no background")
		db.chatLookNames, db.chatLookTabs, db.chatLookBack = nil, nil, nil
		-- Text's own dot, and Back.
		db.chatLookOutline = 1
		P.Draw()
		local nav = P.pages.home.boxes[2].rows[3]
		Check(nav.own:IsShown(), "home: Text's dot for its Outline")
		nav:Click()
		Check(P.view == "text", "Text opens", P.view)
		P.stage:Click()
		Check(P.view == "home", "the stage: back", P.view)
		db.chatLookOutline = nil
		-- The page off: grey, and says so.
		db.chatStyle = false
		P.Draw()
		Check(P.shield:IsShown() and P.note:IsShown() and not P.undo:IsShown(), "the page off: grey, with its note")
		db.chatStyle = true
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
		ns.HandleSlash("debug chatstyle 1 2")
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
			log = CinematicDB.chatStyleTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
		end
		for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 230)) end
		Check(done and done:find(" 0 fail", 1, true), "the in-game test's page steps finish, nothing failed", tostring(done))
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do
			if not line:find("^chatStyleTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end
		end
		Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
	end
	for i = warned + 1, #wow.warnings do Check(false, "warning", wow.warnings[i]) end
	print(("%s chatstylepage %s %s%s: %d tried, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, lang and " " .. lang or "", tried, fails))
end
local real = dofile
dofile = function(path, ...)
	local made = real(path, ...)
	if not path:find("offline/load.lua", 1, true) or not shot then return made end
	return function(...)
		local all = { made(...) }
		local P = all[1].chatPage
		if P then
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
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=chat style,on=styleGeneral,on=showInChat,on=chatStyle" .. (lang and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
