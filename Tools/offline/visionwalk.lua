-- Every control of the Visions pages, found by going round the page as a player does (stylewalk.lua's idea; those pages
-- are built from Style/RowKit.lua, these from UI/CardKit.lua and Options.lua's own controls). In the Menu Lab's window.
--   python -I Tools/offline/many.py "visionwalk forever duel" "visionwalk retail duel"
--   python -I Tools/offline/many.py --all "visionwalk forever range 1/3"       (--all: the leads and the counts too)
-- arg 2: the page (PAGES below). arg 3: a part of its views, "1/3" (nothing: all). arg 4: only views with these words.
-- FAIL, each choice of each control:
--   error              it errors
--   changes nothing    no saved setting changes, though it isn't the choice already picked
--   no Undo            the page's Undo doesn't know of it
--   Undo leaves        settings Undo didn't put back
--   not the page's     it writes a setting the page doesn't call its own (ns.PageSettings): Reset page leaves it
--   Reset leaves       changed, then Reset page: not as before
-- LEAD (no fail, read the code): "still", the page's picture didn't change with any choice of that control.
-- keys never changed are listed at a whole walk's end (LEAD too: some rows need a click this can't make).
-- What's meant is in KNOWN, each with its why.
-- arg 5 "plant": faults put in on purpose (Duel Vision's: Undo forgets a key, a control that writes nothing, one that
-- writes another page's setting, one that errors): must FAIL with all four kinds.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, which, part, only = arg and arg[1] or "forever", arg and arg[2] or "duel", arg and arg[3] or "1/1", arg and arg[4]
local PAGES = { heal = "Heal Vision", damage = "Damage Vision", vitals = "Vitals Vision", range = "Range Vision",
	quest = "Quest Vision", roll = "Roll Vision", duel = "Duel Vision", death = "Death Vision", teleport = "Teleport Vision",
	emote = "Emote Vision", card = "Card Vision", craft = "Craft Vision" }
local SWITCHES = { "visionsAll", "handleHealVision", "damageVision", "lowHealth", "questVision", "rollWindow", "duelPlates",
	"deathScreen", "teleportVision", "emoteVision", "cards", "craftVision", "handleRangeHint" }
local KNOWN = { -- { pattern, page =, client =, why = }
	{ "^error .* = clicked", page = "emote", text = "bottomTexCoord", why = "the lab's art has no sizes in its file (offhandplaces.lua says so): game run" },
}
local PAGE = assert(PAGES[which], "no such page: " .. tostring(which))
local nth, of = part:match("^(%d+)/(%d+)$")
nth, of = tonumber(nth) or 1, tonumber(of) or 1
local MOST, MAX_VIEWS = 6, 60
local VIEWED = { card = true, emote = true, range = true } -- (one line drawn again for each of their items)
local out = ("Tools/style-lab/out/visionwalk-%s-%s-%d.json"):format(client, which, nth)
local fails, tried, seenViews, F = 0, 0, 0, nil
local told = {}
local function Fail(kind, where, more)
	local line = kind .. " | " .. where
	for _, each in ipairs(KNOWN) do
		if (not each.page or each.page == which) and (not each.client or each.client == client) and line:find(each[1])
			and (not each.text or tostring(more):find(each.text, 1, true)) then return end
	end
	if told[line] then return end
	told[line] = true
	fails = fails + 1
	print("FAIL " .. line .. (more and more ~= "" and " (" .. tostring(more):sub(1, 500) .. ")" or ""))
end
local function Ser(v)
	if type(v) == "number" then return ("%.3f"):format(v) end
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
local function Copy(v)
	if type(v) ~= "table" then return v end
	local made = {}
	for key, each in pairs(v) do made[key] = Copy(each) end
	return made
end
local realDofile = dofile
dofile = function(path, ...)
	local made = realDofile(path, ...)
	if path:find("style%-lab/frames.lua") then F = made end
	return made
end

_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
	local db = ns.GetDB()
	-- (The lab's stand-ins say yes to both, and an edit then waits for ever: undo.lua's too.)
	rawset(_G, "IsMouseButtonDown", function() return false end)
	rawset(_G, "ColorPickerFrame", nil)
	local QUIET = { log = true, hubLastTab = true, hubLastLook = true, hubKept = true, groupKept = true, sectionsOpen = true,
		savedCVars = true, savedCVarBits = true }
	local function Snap()
		local made = {}
		for key, value in pairs(db) do
			if type(key) == "string" and not QUIET[key] then made[key] = type(value) == "table" and Ser(value) or value end
		end
		return made
	end
	-- (None saved and its default saved are the same setting.)
	local function Read(snap, key)
		local value = snap[key]
		if value == nil then
			value = ns.DEFAULTS[key]
			if type(value) == "table" then value = Ser(value) end
		end
		if value == "{}" then value = nil end
		return value
	end
	local function Changed(a, b)
		local list, had = {}, {}
		local function One(key)
			if had[key] then return end
			had[key] = true
			local x, y = Read(a, key), Read(b, key)
			if x ~= y and not (type(x) == "number" and type(y) == "number" and math.abs(x - y) < 1e-6) then list[#list + 1] = key end
		end
		for key in pairs(a) do One(key) end
		for key in pairs(b) do One(key) end
		table.sort(list)
		return list
	end
	local function Whole()
		local made = {}
		for key, value in pairs(db) do if not QUIET[key] then made[key] = Copy(value) end end
		return made
	end
	local function Settle() Flush(SettingsPanel, 0.05) end
	local function PutBack(whole)
		for key in pairs(db) do if not QUIET[key] and whole[key] == nil then db[key] = nil end end
		for key, value in pairs(whole) do db[key] = Copy(value) end
		ns.ClearEdits()
		if ns.BumpSettings then ns.BumpSettings() end
		if ns.RefreshOptions then ns.RefreshOptions() end
		Settle()
	end
	local errors = {}
	local report = ns.ReportError
	ns.ReportError = function(message, ...) errors[#errors + 1] = tostring(message):match("^[^\n]*") return report(message, ...) end

	for _, key in ipairs(SWITCHES) do db[key] = true end
	ns.OpenOptions(PAGE)
	Flush(SettingsPanel, 0.6)
	local canvas = ns.SettingsPageCanvas(PAGE)
	if not (canvas and canvas:IsVisible()) then return Fail("the page doesn't open", which) end
	local content = canvas.content
	local P = ns.cardPages and ns.cardPages[PAGE]
	if arg and arg[5] == "plant" then
		local c = P.controls
		local picks, hide = c.duelInstants.buttons, c.duelHideOthers:GetScript("OnClick")
		picks[1]:SetScript("OnClick", function() end)
		picks[#picks]:SetScript("OnClick", function() error("planted") end)
		c.duelHideOthers:SetScript("OnClick", function(...) hide(...) db.minimapDotUnknown = "skip" end)
		local undo = ns.UndoHere
		ns.UndoHere = function(...) local cc = db.duelCC undo(...) db.duelCC = cc end
	end
	local start = Whole()

	-- Names -------------------------------------------------------------------------------------------------------
	local function TextOf(o)
		local t = o and type(o) == "table" and o.GetText and o:GetText()
		return type(t) == "string" and t ~= "" and (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "*")) or nil
	end
	local function Name(f)
		local label = rawget(f, "searchLabel") or rawget(f, "label")
		if type(label) ~= "string" then label = nil end
		label = label or TextOf(rawget(f, "words")) or TextOf(rawget(f, "text")) or TextOf(f)
		if not label then for _, r in ipairs({ f:GetRegions() }) do label = label or TextOf(r) end end
		local key = rawget(f, "settingKey")
		return (label or f:GetObjectType()) .. (type(key) == "string" and " <" .. key .. ">" or "")
	end

	-- What's on the page now ----------------------------------------------------------------------------------------
	local function KindOf(f)
		local what = f:GetObjectType()
		if rawget(f, "sweepPick") then return "list" end
		if what == "Slider" then return (rawget(f, "title") or rawget(f, "settingKey")) and "slider" or "skip" end
		if what == "EditBox" then return f:GetScript("OnEnterPressed") and "box" or "skip" end
		if type(rawget(f, "buttons")) == "table" and type(rawget(f, "Refresh")) == "function" and what ~= "Button" then return "picks" end
		if what == "CheckButton" then return f:GetScript("OnClick") and "check" or nil end
		if what ~= "Button" then return nil end
		if rawget(f, "Rule") or rawget(f, "sweepTicks") then return "skip" end -- (a rule's box, a grid's ticks: their own checks)
		if not f:GetScript("OnClick") then return nil end
		if rawget(f, "chev") then return "door" end
		if rawget(f, "eye") and rawget(f, "demo") then return "skip" end -- (a demo's eye: it plays, it sets nothing)
		if type(rawget(f, "On")) == "function" then return "switch" end
		if rawget(f, "color") and rawget(f, "settingKey") then return "color" end
		return "loose"
	end
	local tabs = {} -- (picks that choose what's looked at, not a setting: each with its first pick)
	local function Here() -- (own: every control on the page, not one by its key)
		local list = {}
		local function Walk(f, depth) -- (own: every control on the page, not one by its key)
			if depth > 30 or rawget(f, "_shown") == false then return end
			local kind = KindOf(f)
			if f == content.pageSwitch or kind == "skip" then return end
			if kind == "picks" and not rawget(f, "settingKey") then
				-- (Picks with no setting: tabs or a setting of several keys. Each button by itself.)
				if tabs[f] == nil then tabs[f] = rawget(f, "picked") end
				for _, button in ipairs(f.buttons) do
					if button:IsVisible() and rawget(button, "value") ~= rawget(f, "picked") then
						list[#list + 1] = { f = button, kind = "loose", name = Name(button) }
					end
				end
				return
			end
			if kind then list[#list + 1] = { f = f, kind = kind, name = Name(f) } end
			-- (A line's own controls are its children: gone into.)
			if kind == "picks" or kind == "list" then return end
			for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth + 1) end
		end
		Walk(canvas, 0)
		return list
	end
	-- (A view: what's there to click. The same lines on another item's page say another item's name or value.)
	local function Signature()
		local words = {}
		for _, each in ipairs(Here()) do words[#words + 1] = each.kind .. ":" .. each.name end
		return table.concat(words, "\n")
	end
	local function Picture()
		local frame = P and P.pictureFrame
		frame = frame and type(frame) == "table" and frame.GetObjectType and (rawget(frame, "fx") or frame) or nil
		if not (frame and F and frame:IsVisible()) then return nil end
		local words = {}
		for _, item in ipairs((F.Dump(frame))) do
			item.id, item.z, item.clip = nil, nil, nil
			words[#words + 1] = Ser(item)
		end
		table.sort(words)
		return table.concat(words, "\n")
	end

	-- What a click may open is kept shut: other pages, popups, the rule editor. A color is picked at once.
	local function Guarded(fn, ...)
		local held = { ns.OpenOptions, ns.OpenOptionsAt, ns.ShowPopup, rawget(_G, "StaticPopup_Show"), ns.OpenRuleEditor }
		local palette = ns.ColorPalette
		local pop = palette and palette.Pop
		local function None() end
		ns.OpenOptions, ns.OpenOptionsAt, ns.ShowPopup, ns.OpenRuleEditor = None, None, None, None
		rawset(_G, "StaticPopup_Show", None)
		if palette then palette.Pop = function(_, _, _, done) done(0.13, 0.57, 0.91) end end
		local ok, err = pcall(fn, ...)
		ns.OpenOptions, ns.OpenOptionsAt, ns.ShowPopup, ns.OpenRuleEditor = held[1], held[2], held[3], held[5]
		rawset(_G, "StaticPopup_Show", held[4])
		if palette then palette.Pop = pop end
		return ok, err
	end
	local function Click(f) -- (own: any handler, its errors kept)
		-- (Pointed at first, as it is when it's clicked: a row's eye, its bar's glow.)
		local enter = f:GetScript("OnEnter")
		if enter then pcall(enter, f) end
		f:GetScript("OnClick")(f, "LeftButton")
	end

	-- What a control offers: { name, pick } ----------------------------------------------------------------------------
	local function Spread(list)
		if #list <= MOST then return list end
		local picked = {}
		for i = 1, MOST do picked[i] = list[1 + math.floor((i - 1) * (#list - 1) / (MOST - 1) + 0.5)] end
		return picked
	end
	local function Choices(each)
		local f, kind, list = each.f, each.kind, {}
		if f.IsEnabled and f:IsEnabled() == false then return list end -- (greyed: no click reaches it)
		if kind == "slider" then
			local lo, hi = f:GetMinMaxValues()
			local now = f:GetValue()
			for _, to in ipairs({ { "low", lo }, { "high", hi } }) do
				if type(to[2]) == "number" and math.abs(to[2] - (now or 0)) > 1e-6 then
					list[#list + 1] = { to[1], function()
						f:SetValue(to[2])
						local moved = f:GetScript("OnValueChanged")
						if moved then moved(f, to[2]) end
						local up = f:GetScript("OnMouseUp")
						if up then up(f, "LeftButton") end
					end }
				end
			end
		elseif kind == "list" then
			local all, now = f.sweepChoices, f.sweepGet()
			if type(all) == "function" then all = all() end
			for _, choice in ipairs(all or {}) do
				if not choice.title and choice.value ~= nil and choice.value ~= now and not tostring(choice.value):find("^lsm:")
					and not (choice.enabled and not choice.enabled(db)) then
					list[#list + 1] = { tostring(choice.value), function() f.sweepPick(choice.value) end }
				end
			end
		elseif kind == "picks" then
			for _, button in ipairs(f.buttons) do
				local value = rawget(button, "value")
				if button:IsShown() and button:GetScript("OnClick") and (value == nil or value ~= rawget(f, "picked")) then
					list[#list + 1] = { TextOf(rawget(button, "words")) or tostring(value), function() Click(button) end }
				end
			end
		elseif kind == "box" then
			list[1] = { "typed", function()
				f:SetText(f:GetText() == "12" and "13" or "12")
				local enter, lost = f:GetScript("OnEnterPressed"), f:GetScript("OnEditFocusLost")
				if enter then enter(f) end
				if lost then lost(f) end
			end }
		elseif kind ~= "door" then
			list[1] = { "clicked", function() Click(f) end }
		end
		return Spread(list)
	end

	-- Going round ----------------------------------------------------------------------------------------------------
	-- (Each page's way back to its first view: the handles the Menu Lab uses.)
	local HOME = {
		range = function() local R = ns.rangePage if R.Go then R.Go("home") elseif R.Show then R.Show("home") end end,
		card = function() P.Go("home") end, emote = function() P.Go("home") P.Finish() end,
		heal = function() ns.healVisionPage.Show("home") ns.healVisionPage.OpenMore(true) end,
		vitals = function() ns.VitalsVisionPageTest.OpenMore(true) ns.VitalsVisionPageTest.Open(nil) end,
		death = function() ns.DeathVisionPageTest.OpenMore(true) ns.DeathVisionPageTest.Open(nil) end,
	}
	local function Fresh()
		if not canvas:IsVisible() then ns.OpenOptions(PAGE) Flush(SettingsPanel, 0.3) end
		if HOME[which] then pcall(HOME[which]) end
		for f, value in pairs(tabs) do
			if f:IsVisible() and rawget(f, "picked") ~= value then
				for _, button in ipairs(f.buttons) do if button.value == value then Guarded(Click, button) end end
			end
		end
		if P and P.cards then
			for _, card in ipairs(P.cards) do
				local function Shut(list)
					list.open = nil
					for _, row in ipairs(list.lines) do if type(row) == "table" and rawget(row, "sub") then Shut(row.sub) end end
				end
				Shut(card)
			end
			if P.moreCard then P.moreOpen = true end
			P.Layout()
		end
		Settle()
	end
	local function Follow(path)
		Fresh()
		for _, f in ipairs(path) do
			if type(f) == "function" then
				if not pcall(f) then return false end
			else
				if not f:IsVisible() then return false end
				Guarded(Click, f)
			end
			Settle()
		end
		return canvas:IsVisible()
	end
	local views, met = { { path = {}, name = "home" } }, {}
	Fresh()
	met[Signature()] = true
	-- (Views opened by a page's own rows, by the handles the Menu Lab opens them with.)
	local function Seed(name, open) views[#views + 1] = { path = { open }, name = name } end
	if which == "vitals" or which == "death" then
		local T = which == "vitals" and ns.VitalsVisionPageTest or ns.DeathVisionPageTest
		for _, id in ipairs(which == "vitals" and { "theme", "health", "mana", "breath" } or { "dark", "camera", "banner", "where" }) do
			Seed("Row " .. id, function() T.OpenMore(false) T.Open(id) end)
		end
		for _, id in ipairs(which == "vitals" and { "show", "calm", "speed", "hits", "manaEdges", "breathEdges" } or {}) do
			Seed("More " .. id, function() T.OpenMore(true, id) T.Open(nil) end)
		end
	elseif which == "heal" then
		for _, id in ipairs({ "hidden", "frames", "plates", "platehidden" }) do Seed(id, function() ns.healVisionPage.Show(id) end) end
	elseif which == "card" then
		for _, id in ipairs({ "zone", "combatIn", "boss", "login", "duel", "departure", "questProgress", "sleepBag", "revived", "cleared", "death" }) do
			if ns.CARD_BY_ID[id] then Seed("Card " .. id, function() P.Go("card", id) end) end
		end
	elseif which == "emote" then
		for _, id in ipairs({ "Res", "Emote" }) do Seed("Moment " .. id, function() P.Go("moment", id) P.Finish() end) end
	end
	local i = 1
	while views[i] and #views < MAX_VIEWS do
		local view = views[i]
		i = i + 1
		if #view.path < 4 and Follow(view.path) then
			local before = {}
			for _, each in ipairs(Here()) do
				-- (The lit one of a row of tabs, + More: they'd shut what's open.)
				if (each.kind == "door" or each.kind == "loose") and not (P and each.f == P.moreButton) then before[#before + 1] = each end
			end
			for _, each in ipairs(before) do
				if #views >= MAX_VIEWS then break end
				if each.f:IsVisible() then
					local snap, whole = Snap(), Whole()
					Guarded(Click, each.f)
					Settle()
					local moved = #Changed(snap, Snap()) > 0
					local now = canvas:IsVisible() and Signature()
					if moved then PutBack(whole) end
					if now and not moved and not met[now] then
						met[now] = true
						local path = {}
						for n, f in ipairs(view.path) do path[n] = f end
						path[#path + 1] = each.f
						views[#views + 1] = { path = path, name = (view.name == "home" and "" or view.name .. " > ") .. each.name }
					end
					if not Follow(view.path) then break end
				end
			end
		end
	end
	if #views >= MAX_VIEWS then print("LEAD views cut at " .. MAX_VIEWS) end
	PutBack(start)

	-- The page's own settings: what Reset page puts back.
	local own
	for name, page in pairs(ns.PageSettings({ { canvas = canvas } })) do
		if name == PAGE or name == canvas.pageName or name == (content and content.pageName) then own = page end
	end
	local function IsOwn(key)
		return own and (own.keys[key] ~= nil or own.rows[key] ~= nil) or false
	end
	local reached, still, moves = {}, {}, {}
	local done = {}
	local function One(view, each)
		local where = view.name .. " > " .. each.name
		-- (One line drawn again for each item, a moment's or a card's: three of them.)
		local most = rawget(each.f, "settingKey") and 1 or 3
		if VIEWED[which] then most = 3 end
		if (done[each.f] or 0) >= most then return end
		done[each.f] = (done[each.f] or 0) + 1
		local ok, list = pcall(Choices, each)
		if not ok then return Fail("error", where, list) end
		local shows, changes = 0, 0
		for _, choice in ipairs(list) do
			local before, whole, picture = Snap(), Whole(), Picture()
			local n = #errors
			tried = tried + 1
			local at = where .. " = " .. choice[1]
			local fine, err = Guarded(choice[2])
			ns.LookForEdits(true) -- (the mouse let go, as the game says it: UI/Undo.lua looks then)
			Settle()
			for e = n + 1, #errors do Fail("error", at, errors[e]) end
			if not fine then Fail("error", at, err) end
			local changed = Changed(before, Snap())
			if #changed == 0 then
				if fine and each.kind ~= "loose" and each.kind ~= "box" then Fail("changes nothing", at) end
			else
				changes = changes + 1
				for _, key in ipairs(changed) do
					reached[key] = true
					if own and not IsOwn(key) then Fail("not the page's", where, key) end
				end
				if picture ~= Picture() then shows = shows + 1 end
				moves[#moves + 1] = { path = view.path, pick = choice[2], f = each.f, at = at, kind = each.kind }
				if not canvas:IsVisible() then
					Fail("leaves the page", at, table.concat(changed, " "))
				elseif not ns.CanUndoEdit(ns.EditsPage()) then
					Fail("no Undo", at, table.concat(changed, " "))
				else
					local undone, undoErr = pcall(ns.UndoHere)
					Settle()
					if not undone then Fail("error", at .. " > Undo", undoErr) end
					local left = Changed(before, Snap())
					if #left > 0 then Fail("Undo leaves", at, table.concat(left, " ")) end
				end
			end
			if #Changed(before, Snap()) > 0 then PutBack(whole) end
			if not each.f:IsVisible() and not Follow(view.path) then return end
		end
		if changes > 0 and shows == 0 and picture ~= false then still[#still + 1] = where end
	end
	for n, view in ipairs(views) do
		if (only and view.name:find(only, 1, true) or not only and (n - 1) % of == nth - 1) and Follow(view.path) then
			seenViews = seenViews + 1
			for _, each in ipairs(Here()) do if each.f:IsVisible() then One(view, each) end end
			PutBack(start)
		end
	end

	-- Reset page, with one change of every control made: all of it as a new page's.
	if of == 1 and not only and own then
		PutBack(start)
		local RESET = StaticPopupDialogs.CINEMATIC_RESET_PAGE
		local ok, err = pcall(RESET.OnAccept, nil, content)
		if not ok then Fail("error", "Reset page", err) end
		Settle()
		local clean = Snap()
		local last
		for _, move in ipairs(moves) do
			if move.f ~= last and move.kind ~= "loose" and Follow(move.path) and move.f:IsVisible() then
				last = move.f
				Guarded(move.pick)
			end
		end
		Settle()
		ok, err = pcall(RESET.OnAccept, nil, content)
		if not ok then Fail("error", "Reset page, all changed", err) end
		Settle()
		for _, key in ipairs(Changed(clean, Snap())) do
			Fail("Reset leaves", key, Ser(Read(clean, key)):sub(1, 120) .. " -> " .. Ser(db[key]):sub(1, 120))
		end
		PutBack(start)
		local never, count = {}, 0
		for key in pairs(own.keys) do
			count = count + 1
			local stem = key:match("^(.-)[RGB]$")
			local mate = stem and (reached[stem .. "R"] or reached[stem .. "G"] or reached[stem .. "B"])
			if not reached[key] and not mate then never[#never + 1] = key end
		end
		table.sort(never)
		print(("LEAD %d of its %d settings never changed: %s"):format(#never, count, table.concat(never, " ")))
	end
	if P and P.pictureFrame then for _, where in ipairs(still) do print("LEAD still | " .. where) end end
	if not own then print("LEAD no list of its settings found") end
	ns.ReportError = report
	print(("%s visionwalk %s %s %s: %d of %d views, %d choices, %d failed"):format(fails == 0 and tried > 0 and "PASS" or "FAIL",
		client, which, part, seenViews, #views, tried, fails))
	if tried == 0 then fails = fails + 1 end
end
local on = ""
for _, key in ipairs(SWITCHES) do on = on .. ",on=" .. key end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "list,only=" .. PAGE:lower() .. on)
os.remove(out)
os.exit(fails == 0 and 0 or 1)
