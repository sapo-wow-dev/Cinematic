-- The settings pages' Undo (UI/Undo.lua, the arrow by the dots), offline in the Menu Lab's window.
--   python -I Tools/offline/many.py "undo forever rules" "undo forever walk 1/4" ... "undo retail walk 1/4" ... "undo forever cost"
-- rules: the arrow, one drag one step, pages apart, Redo, Reset page, a typed value, a color, keys, a game setting, a
--        profile switch, the settings closed.
-- walk n/m: every page, its controls clicked one by one: an edit has the arrow, Undo puts every setting back, Redo
--        makes it again; opening a page is no edit. Prints what was saved that Undo leaves alone, to look over.
-- cost: ms and garbage of the copy, a compare, an undo.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, part = arg and arg[1] or "forever", arg and arg[2] or "rules", arg and arg[3] or "1/1"
local Kit = dofile("Tools/offline/checkkit.lua")
local out = "Tools/style-lab/out/undo-" .. client .. "-" .. what .. part:gsub("%W", "-") .. ".json"
local MOST = 45 -- (clicks a page)

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, each in pairs(value) do copy[key] = Copy(each) end
	return copy
end
local function Equal(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, each in pairs(a) do if not Equal(each, b[key]) then return false end end
	for key in pairs(b) do if a[key] == nil then return false end end
	return true
end

-- (A profile of your own, at the defaults: a fresh install has every page off till one's picked.)
_G.MENU_DUMP_DB = { loadQoL = true, resetKept = true, profile = "Live", liveProfile = "Live", profileChosen = true, profiles = { Live = {} } }
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, focus, held = ns.GetDB(), nil, false
	local cleared = 0 -- (another profile's settings loaded, the Cinematic layout switched: nothing to undo, meant)
	local clear = ns.ClearEdits
	ns.ClearEdits = function() cleared = cleared + 1 clear() end
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return held end
	GetCurrentKeyBoardFocus = function() return nil end
	ColorPickerFrame = nil
	C_ClassColor = { GetClassColor = function() return { r = 0, g = 0.44, b = 0.87 } end }
	ns.SwitchProfileLayout = function() end -- (the stand-in has no Edit Mode)
	ns.MouseFocus = function() return focus end
	local function Settle() Flush(SettingsPanel, 0.05) end
	local function Snap()
		local made = {}
		for key, value in pairs(db) do
			if key ~= "log" and key ~= "profiler" and type(key) == "string" then made[key] = Copy(value) end
		end
		return made
	end
	-- The settings that differ, and what else does.
	local function Diff(a, b)
		local settings, rest = {}, {}
		local function Add(key) local to = ns.IsUndoSetting(key) and settings or rest to[#to + 1] = key end
		for key, value in pairs(a) do if not Equal(value, b[key]) then Add(key) end end
		for key, value in pairs(b) do
			-- (A default filled in as a page is first made is no edit.)
			if a[key] == nil and value ~= ns.DEFAULTS[key] then Add(key) end
		end
		table.sort(settings)
		return settings, rest
	end
	-- A press as the game sends it: down, the control's own, up.
	local function Press(frame, fn)
		focus, held = frame, true
		wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
		local ok, err = pcall(fn)
		held = false
		wow.Fire("GLOBAL_MOUSE_UP", "LeftButton")
		focus = nil
		Settle()
		return ok, err
	end
	local function Open(key)
		ns.OpenOptions(key)
		Settle()
		Settle()
	end
	-- The game's menus: what one offers, for a pick from it.
	local offered
	local function Root()
		local root = {}
		local function Entry(_, text, a, b)
			local entry = Root()
			offered[#offered + 1] = { text = text, on = b and a or nil, pick = b or a }
			return entry
		end
		root.CreateButton = function(_, text, fn, data) offered[#offered + 1] = { text = text, pick = fn, data = data } return Root() end
		root.CreateRadio = function(_, text, on, fn, data) offered[#offered + 1] = { text = text, on = on, pick = fn, data = data } return Root() end
		root.CreateCheckbox = root.CreateRadio
		return setmetatable(root, { __index = function() return function() return Root() end end })
	end
	ns.ContextMenu = function(owner, fn) offered = {} fn(owner, Root()) return offered end
	local lister
	if ns.Studio and ns.Studio.C then
		local open = ns.Studio.C.OpenList
		ns.Studio.C.OpenList = function(anchor, options, current, pick, ...)
			lister = { options = options, current = current, pick = pick }
			return open(anchor, options, current, pick, ...)
		end
	end
	-- One not picked yet, of the menu or the pages' own list, if a click opened one.
	local function PickOne()
		local list = offered
		offered = nil
		for _, item in ipairs(list or {}) do
			local on = item.on and item.on(item.data)
			if item.pick and not on then
				Press(UIParent, function() item.pick(item.data) end)
				return
			end
		end
		-- (The pages' own list: its options, the one picked, what a pick does.)
		local C = ns.Studio and ns.Studio.C
		if C and lister and C.ListShown() then
			for _, option in ipairs(lister.options) do
				local value = option.value ~= nil and option.value or option[1]
				if value ~= nil and value ~= lister.current then
					local pick = lister.pick
					Press(UIParent, function() C.CloseList() pick(value) end)
					return
				end
			end
		end
	end
	local function Arrow() local bar = ns.UndoBarShown() return bar and bar.undo end

	if what == "cost" then
		Open("Nameplates")
		local function Time(name, times, fn)
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for _ = 1, times do fn() end
			print(("COST %s: %.2f ms, %.1f KB each"):format(name, (os.clock() - at) * 1000 / times, (collectgarbage("count") - kb) / times))
			collectgarbage("restart")
		end
		Time("the copy as the settings open", 20, function() ns.WatchEdits(false) ns.WatchEdits(true) Flush(nil, 0) end)
		Time("a frame's flush alone", 20, function() Flush(nil, 0) end)
		Time("a click that changes nothing", 50, function() ns.LookForEdits() Flush(nil, 0) end)
		Time("a click that changes one", 50, function() db.shoulderCam = not db.shoulderCam ns.LookForEdits() Flush(nil, 0) end)
		Time("an undo of it", 10, function() ns.UndoHere() Flush(nil, 0) end)
		return Kit.Check("timed", true)
	end

	if what == "walk" then
		local n, m = part:match("(%d+)/(%d+)")
		local pages, clicks, edits, nameless, odd = ns.SettingsPages(), 0, 0, 0, {}
		ns.ShowPopup = function() end
		for index, page in ipairs(pages) do
			if index % tonumber(m) == tonumber(n) % tonumber(m) then
				local key = page.key or "Cinematic"
				local count = #ns.edits.hist
				local ok, err = pcall(Open, page.key)
				if not ok then Kit.Check(key .. " opens", false, err) end
				-- (The dev copy's Module Editor loads whole profiles.)
				local clicked, edited = 0, 0
				if ok and key ~= "Module Editor" and page.canvas and page.canvas:IsVisible() then
					local made, keys = ns.edits.hist[#ns.edits.hist], {}
					if #ns.edits.hist > count then
						for _, change in ipairs(made.more or {}) do
							keys[#keys + 1] = ("%s.%s: %s > %s"):format(change.key, tostring(change.sub), tostring(change.before), tostring(change.after))
						end
						for _, change in ipairs(made.changes) do keys[#keys + 1] = tostring(change.key) end
					end
					Kit.Check(key .. ": opening it is no edit", #ns.edits.hist == count, table.concat(keys, " "))
					Kit.Check(key .. ": it has the arrow's place", Arrow() ~= nil)
					local on = ns.EditsPage()
					local list, plain = {}, {} -- (what says it's a setting first; the rest as far as MOST goes)
					local function Walk(frame) -- (own: every control of the page, not one setting's)
						if not frame:IsShown() then return end
						local kind = frame:GetObjectType()
						if frame.sweepPick or kind == "Slider" or ((kind == "Button" or kind == "CheckButton") and frame:GetScript("OnClick")) then
							local to = (frame.sweepPick or kind ~= "Button" or frame.settingKey or ns.EditNameOf(frame)) and list or plain
							to[#to + 1] = frame
						end
						for _, child in ipairs({ frame:GetChildren() }) do Walk(child) end
					end
					Walk(page.canvas.content)
					-- (A page that's off, its controls grey: turned on.)
					local function Grey()
						list, plain = {}, {}
						Walk(page.canvas.content)
						local grey = 0
						for _, frame in ipairs(list) do if frame.IsEnabled and not frame:IsEnabled() then grey = grey + 1 end end
						for _, frame in ipairs(plain) do if frame.IsEnabled and not frame:IsEnabled() then grey = grey + 1 end end
						return grey
					end
					local function Flip()
						pcall(ns.FlipPageSwitch, on)
						Settle()
						ns.ClearEdits()
						Settle()
						return Grey()
					end
					local off = Grey()
					if key == "Range Vision" or key == "Interface Recolor" then Flip() -- (off, with no grey to tell by)
					elseif off > 0 and Flip() >= off then Flip() end -- (no fewer grey: it was on)
					local seen = {}
					for _, frame in ipairs(list) do seen[frame] = true end
					for i = 1, math.min(#plain, math.max(12, MOST - #list)) do list[#list + 1] = plain[i] end
					local step = math.max(1, #list / MOST)
					local bad = 0
					local queue = {}
					for at = 1, #list, step do queue[#queue + 1] = list[math.floor(at)] end
					local at = 0
					while at < #queue and clicked < MOST do
						at = at + 1
						local frame = queue[at]
						if ns.EditsPage() ~= on or not page.canvas:IsVisible() then Open(page.key) end
						if ns.EditsPage() == on and frame:IsVisible() and bad < 4 then
							local before, had, wiped = Snap(), #ns.edits.hist, cleared
							clicks, clicked = clicks + 1, clicked + 1
							Press(frame, function()
								if frame.sweepPick then
									local choices = frame.sweepChoices
									if type(choices) == "function" then choices = choices() end
									for _, choice in ipairs(choices or {}) do
										if choice.value ~= nil and choice.value ~= frame.sweepGet() then return frame.sweepPick(choice.value) end
									end
								elseif frame:GetObjectType() == "Slider" then
									local low, high = frame:GetMinMaxValues()
									local now = frame:GetValue()
									for _, part_ in ipairs({ 0.3, 0.5, 0.8 }) do
										local to = low + (high - low) * part_
										if to ~= now then frame:SetValue(to) end
									end
								else
									frame:Click("LeftButton")
								end
							end)
							PickOne()
							local after = Snap()
							local changed, rest = Diff(before, after)
							-- (What the click opened: a row's settings, a tab: walked next.)
							if #changed == 0 and ns.EditsPage() == on then
								list, plain = {}, {}
								Walk(page.canvas.content)
								for _, each in ipairs(list) do
									if not seen[each] then
										seen[each] = true
										table.insert(queue, at + 1, each)
									end
								end
							end
							for _, each in ipairs(rest) do odd[each] = (odd[each] or 0) + 1 end
							if #changed > 0 then
								edits, edited = edits + 1, edited + 1
								local label = ns.EditNameOf(frame)
								local name = ("%s > %s (%s)"):format(key, label or "no name", table.concat(changed, " "):sub(1, 80))
								local words = ns.CanUndoEdit(on)
								if words == "" then
									nameless = nameless + 1
									local text = frame.GetText and frame:GetText()
									print(("NONAME %s: %s %s %s"):format(key, frame:GetObjectType(), tostring(text), table.concat(changed, " "):sub(1, 90)))
								end
								local function Bad(why, keys)
									bad = bad + 1
									Kit.Check(name .. ": " .. why, false, keys and table.concat(keys, " "):sub(1, 200))
								end
								print(("EDIT %s: \"%s\" %s"):format(key, tostring(words), table.concat(changed, " "):sub(1, 60)))
								local moved = ns.EditsPage() ~= on -- (it opened another page, made just now)
								if not words then if not moved and cleared == wiped then Bad("no Undo") end
								elseif #ns.edits.hist ~= had + 1 then Bad(("%d steps, not one"):format(#ns.edits.hist - had)) end
								if words then
									if ns.EditsPage() ~= on then Open(page.key) end
									ns.UndoHere()
									Settle()
									local left = Diff(before, Snap())
									if #left > 0 then Bad("Undo leaves", left) end
									ns.UndoHere(true)
									Settle()
									left = Diff(after, Snap())
									if #left > 0 then Bad("Redo misses", left) end
									ns.UndoHere()
									Settle()
								end
								for _, each in ipairs((Diff(before, Snap()))) do db[each] = Copy(before[each]) end
								ns.ClearEdits()
								Settle()
							end
						end
					end
					print(("PAGE %s: %d controls, %d clicked, %d edits"):format(key, #list, clicked, edited))
				end
			end
		end
		local words = {}
		for key, count in pairs(odd) do words[#words + 1] = key .. " x" .. count end
		table.sort(words)
		print("NOT UNDONE (not settings): " .. table.concat(words, ", "))
		return Kit.Check(("%d clicks, %d edits undone and redone, %d with no name"):format(clicks, edits, nameless), edits > 0)
	end

	-- The rules.
	do -- (A slider's step has the name its line shows, not search's.)
		Open("Letterbox")
		local slider = Kit.FindSetting(ns.UndoBarShown().parent, "letterboxSize")
		Kit.Is("Letterbox's Height calls itself Height", slider and ns.EditNameOf(slider), "Height")
	end
	do -- (Graphics+: its values have no default.)
		local key = ns.GRAPHICS_PLUS[1].key
		Open("Graphics+")
		Press(nil, function() db[key] = 20 end)
		Kit.Check("a Graphics+ value: the arrow", Arrow() and Arrow():IsShown())
		ns.UndoHere()
		Settle()
		Kit.Is("undone: its value is gone again", db[key], nil)
		ns.ClearEdits()
		Settle()
	end
	local function Edit(key, value) Press(nil, function() db[key] = value end) end
	Open("Nameplates")
	local first = ns.EditsPage()
	Kit.Check("no edit yet: no arrow", Arrow() and not Arrow():IsShown())
	local bar = ns.UndoBarShown()
	local was = db.plateNameSize
	Edit("shoulderCam", not db.shoulderCam)
	Kit.Check("an edit: the arrow", Arrow():IsShown())
	Kit.Click(Arrow())
	Settle()
	Kit.Check("undone: no arrow", not Arrow():IsShown())
	local function Item(text)
		for _, item in ipairs(bar.MenuItems()) do if type(item[1]) == "string" and item[1]:find(text, 1, true) == 1 then return item end end
	end
	Kit.Check("Redo in the dots' menu", Item("Redo") ~= nil)
	Item("Redo")[2]()
	Settle()
	Kit.Check("redone: the arrow, no Redo", Arrow():IsShown() and Item("Redo") == nil)
	ns.UndoHere()
	Settle()
	Edit("letterbox", not db.letterbox)
	Kit.Check("a new edit: no Redo", Item("Redo") == nil)
	ns.ClearEdits()
	Settle()

	-- One drag.
	local before = Snap()
	focus, held = bar.more, true
	wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	for i = 1, 5 do
		db.shoulderCamHeight = i / 10
		ns.LookForEdits()
		Settle()
	end
	held = false
	Kit.Is("held: no step yet", #ns.edits.hist, 0)
	wow.Fire("GLOBAL_MOUSE_UP", "LeftButton")
	focus = nil
	Settle()
	Kit.Is("a drag is one step", #ns.edits.hist, 1)
	ns.UndoHere()
	Settle()
	Kit.Is("a drag undone", #Diff(before, Snap()), 0)

	-- Pages apart; one list's rows apart.
	db.frameRules = db.frameRules or {}
	db.frameRules.undoA, db.frameRules.undoB = "a", "b"
	ns.ClearEdits()
	Settle()
	Press(nil, function() db.frameRules.undoA = "a2" end)
	Open("Chat Style")
	local second = ns.EditsPage()
	Kit.Check("another page: its own arrow", second ~= first and not Arrow():IsShown(), tostring(second))
	Press(nil, function() db.frameRules.undoB = "b2" end)
	Open("Nameplates")
	Kit.Check("the first page's edit still there", Arrow():IsShown())
	ns.UndoHere()
	Settle()
	Kit.Is("its row back", db.frameRules.undoA, "a")
	Kit.Is("the other page's row kept", db.frameRules.undoB, "b2")
	-- The same setting since edited on another page: that one stands.
	ns.ClearEdits()
	Settle()
	local cam = db.shoulderCam
	Edit("shoulderCam", not cam)
	Open("Chat Style")
	Edit("shoulderCam", cam)
	Open("Nameplates")
	ns.UndoHere()
	Settle()
	Kit.Is("a newer edit elsewhere stands", db.shoulderCam, cam)
	db.frameRules.undoA, db.frameRules.undoB = nil, nil
	ns.ClearEdits()
	Settle()

	-- Reset page.
	Open("Chat Style")
	local content = ns.UndoBarShown().opts.content()
	local names = db.chatLookNames
	db.chatLookNames = "undotest"
	ns.ClearEdits()
	Settle()
	before = Snap()
	Press(nil, function() StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, content) end)
	Kit.Is("Reset page is one step", #ns.edits.hist, 1)
	Kit.Is("named", ns.CanUndoEdit(second), "Reset page")
	ns.UndoHere()
	Settle()
	Kit.Is("Reset page undone", table.concat(Diff(before, Snap()), " "), "")
	db.chatLookNames = names
	ns.ClearEdits()
	Settle()

	-- A color: one step, as the picking ends.
	local picking, after, again = true, C_Timer.After, nil
	C_Timer.After = function(delay, fn) if delay == 0.3 then again = fn else after(delay, fn) end end -- (the lab drops one that waits)
	ns.ColorPalette.IsOpen = function() return picking end
	Edit("letterbox", not db.letterbox)
	Kit.Is("while a color's picked: no step", #ns.edits.hist, 0)
	picking = false
	if again then again() end
	Settle()
	Kit.Is("picked: one step", #ns.edits.hist, 1)
	ns.UndoHere()
	Settle()

	-- Keys.
	local keys = { A = "ONE", B = "TWO" }
	GetBindingKey = function(action)
		local list = {}
		for key, each in pairs(keys) do if each == action then list[#list + 1] = key end end
		table.sort(list)
		return unpack(list)
	end
	SetBinding = function(key, action) keys[key] = action end
	SaveBindings, GetCurrentBindingSet = function() end, function() return 1 end
	ns.ClearEdits()
	ns.BindingEdit("Pin", { "ONE", "TWO" }, function() keys.B = "ONE" end)
	Settle()
	ns.UndoHere()
	Kit.Check("a key undone, the one it took it from too", keys.A == "ONE" and keys.B == "TWO")
	ns.UndoHere(true)
	Kit.Check("and redone", keys.A == "ONE" and keys.B == "ONE")
	InCombatLockdown = function() return true end
	ns.UndoHere()
	Kit.Check("in a fight it stays to undo later", keys.B == "ONE" and ns.CanUndoEdit(second) == "Pin")
	InCombatLockdown = function() return false end

	-- Other settings loaded, and the settings closed.
	ns.SettingsChanged()
	Kit.Is("other settings loaded: nothing to undo", ns.CanUndoEdit(), nil)
	Settle()
	Edit("letterbox", not db.letterbox)
	SettingsPanel:Hide()
	Settle()
	Kit.Check("closed: no copy, nothing heard", not ns.EditsWatched())
	SettingsPanel:Show()
	Open("Chat Style")
	Kit.Check("open again: the edit still there", Arrow():IsShown())
	ns.UndoHere()
	Kit.Is("no errors", #wow.warnings, 0)
	for i = 1, math.min(5, #wow.warnings) do print(wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=nothing at all,on=handlePlates,on=handleNames")
Kit.Done()
