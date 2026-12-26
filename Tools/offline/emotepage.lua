-- Emote Vision's page (Visions/EmotePage.lua, 2026-12-25) in the Menu Lab's window: home's groups and moments, a moment's
-- own view, its chips (search, kinds, six at most, order), the looks, every setting the old four tabs had still here,
-- their old names open it, nothing changes with it off, and nothing runs with it at rest or closed.
--   python -I Tools/offline/many.py --clients emotepage
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/emotepage-" .. client .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, kit = ns.GetDB(), ns.lowHealthKit
	local warned = #wow.warnings
	db.visionsAll, db.emoteVision, db.emoteStyle, db.styleGeneral = true, true, true, true
	local P
	for _, old in ipairs({ "Emote Vision Settings", "Emote Vision Nameplates", "Emote Vision Style" }) do
		ns.OpenOptions(old)
		Flush(SettingsPanel, 0.4)
		P = ns.cardPages and ns.cardPages["Emote Vision"]
		Check(P and P.pictureFrame:IsVisible(), old .. " opens the page")
		Check(ns.SettingsPageCanvas(old) == nil, old .. " is gone")
	end
	if not P then return end
	-- "kit": /cine debug emotepage itself, in pretend time: it runs to its end, nothing fails, your settings back.
	if arg and arg[2] == "kit" then
		local function Mine()
			local made = {}
			for key, value in pairs(db) do if type(value) ~= "table" and (key:find("^emote") or key:find("^campfire")) then made[key] = value end end
			return made
		end
		local before, now, timers = Mine(), 1000, {}
		ns.noRealLayout = true
		GetTime = function() return now end
		debugprofilestop = function() return os.clock() * 1000 end
		C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
			timers[#timers + 1] = t
			return t
		end
		Screenshot = function() end
		ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
		InCombatLockdown = function() return false end
		local cvars, GetReal = {}, GetCVar
		GetCVar = function(name) return cvars[name] or GetReal(name) end
		SetCVar = function(name, value) cvars[name] = tostring(value) return true end
		-- (What the game does by itself: a changed search told of, each shown frame's OnUpdate run.)
		local SetText = P.search.SetText
		P.search.SetText = function(self, text) SetText(self, text) self:GetScript("OnTextChanged")(self) end
		local loops = {}
		local function Walk(frame)
			if frame:GetScript("OnUpdate") then loops[#loops + 1] = frame end
			for _, child in ipairs({ frame:GetChildren() }) do Walk(child) end
		end
		Walk(ns.SettingsPageCanvas("Emote Vision"))
		ns.HandleSlash("debug emotepage")
		local log, done
		for _ = 1, 4000 do
			now = now + 0.05
			for i = #timers, 1, -1 do
				local t = timers[i]
				if t and t.off then table.remove(timers, i)
				elseif t and t.at <= now then
					if t.every then t.at = now + t.every else table.remove(timers, i) end
					t.fn(t)
				end
			end
			for _, frame in ipairs(loops) do if frame:IsVisible() then frame:GetScript("OnUpdate")(frame, 0.05) end end
			log = CinematicDB.emotePageTestLog
			for i = #(log or {}), math.max(1, #(log or {}) - 6), -1 do if log[i]:find("DONE: ", 1, true) then done = log[i] end end
			if done then break end
		end
		for _, text in ipairs(log or {}) do if text:find("verdict") or text:find("rror") then print("  " .. text:sub(1, 300)) end end
		Check(done and done:find(" 0 fail", 1, true), "/cine debug emotepage: DONE, 0 fail", done or (log and log[#log]))
		for key, value in pairs(Mine()) do Check(before[key] == value, "back after it: " .. key, value) end
		return
	end
	local E = ns.EmoteParts
	local function Rows(list, fn)
		for _, row in ipairs(list.lines) do
			fn(row)
			if row.sub then Rows(row.sub, fn) end
		end
	end

	-- Every setting the old tabs had, on it somewhere.
	for _, key in ipairs({ "emoteVisionHold", "emoteVisionRepeats", "emoteVisionStill", "emoteVisionGroupBuffs",
		"emoteVisionCampTimer", "emoteVisionCampfireButton", "campfireReach", "campfireReachGrow", "campfireNames", "emoteVisionScale",
		"emoteVisionPortrait", "emoteFont", "emoteTextSize", "emoteOutline", "emoteShadow", "emoteBorder", "emoteBorderSize" }) do
		Check(P.controls[key] ~= nil, "on the page: " .. key)
	end
	if not ns.isRetail then Check(P.controls.emoteVisionPadGrab ~= nil, "on the page: emoteVisionPadGrab") end
	for _, moment in ipairs(E.MOMENTS) do Check(P.controls[moment.on] ~= nil, "a switch for " .. moment.id) end

	-- Home: four groups, each opened shows its moments; the arrow opens a moment's view.
	Check(P.View() == "home", "it opens on home", (P.View()))
	Check(#P.groups == 4, "four groups", #P.groups)
	local own, laid = P.OwnCard()
	for _, line in ipairs(P.groups) do
		P.Open(line, true)
		Flush(SettingsPanel, 0.05)
		for _, row in ipairs(line.sub.lines) do
			local moment = E.MOMENT[row.momentId]
			if row:IsShown() then
				local was = db[moment.on]
				row.switch:Click()
				Check(db[moment.on] == not was, moment.id .. ": its switch")
				row.switch:Click()
				row:Click()
				Flush(SettingsPanel, 0.05)
				local view, at = P.View()
				Check(view == "moment" and at == moment.id, moment.id .. ": opens its view", view .. " " .. tostring(at))
				Check(laid.id == moment.id, moment.id .. ": on the picture", laid.id)
				local fits = own:GetWidth() * own:GetScale() <= 521 and own:GetHeight() * own:GetScale() <= 205
				Check(fits, moment.id .. ": fits the picture", ("%.0f x %.0f"):format(own:GetWidth() * own:GetScale(), own:GetHeight() * own:GetScale()))
				P.back:Click()
				Check(P.View() == "home", moment.id .. ": back")
			else
				Check(moment.camp and not ns.HasCampBenefits(), moment.id .. ": hidden only where the game hasn't it")
			end
		end
		P.Open(line, false)
	end

	-- Show in: the rule in words.
	db.emoteVisionAllAlways, db.frameRules = true, nil
	Check(P.controls.showIn.Rule() == "always", "Always: says only that", P.controls.showIn.Rule())
	db.frameRules = { ["emote:all"] = "not bg" }
	Check(P.controls.showIn.Rule() == "not bg", "a rule of yours: itself", P.controls.showIn.Rule())
	db.frameRules = nil

	-- A moment's chips.
	local moment = E.MOMENT.Res
	db[moment.on], db[moment.key] = true, "THANK,BOW"
	P.Go("moment", "Res")
	P.Finish()
	local chips = P.chips
	local function Chip(token)
		for i, item in ipairs(chips.items) do if item.token == token then return chips.pool[i], item end end
	end
	Check(#chips.items > 100, "all the game's emotes", #chips.items)
	Check(#chips.pool >= #chips.items, "a chip each", #chips.pool)
	local seen = {}
	for _, item in ipairs(chips.items) do
		Check(not seen[item.token], "once each: " .. item.token)
		seen[item.token] = true
	end
	Check(select(2, Chip("THANK")).on and select(2, Chip("BOW")).on and not select(2, Chip("WAVE")).on, "those on the card gold")
	Chip("WAVE"):Click()
	Check(db[moment.key] == "THANK,BOW,WAVE", "a click adds", db[moment.key])
	Chip("BOW"):Click()
	Check(db[moment.key] == "THANK,WAVE", "and takes off", db[moment.key])
	for _, token in ipairs({ "CHEER", "SALUTE", "HELLO", "BOW" }) do Chip(token):Click() end
	local full = db[moment.key]
	Check(#E.Parse(full) == E.MOST, "six on it", full)
	Chip("DANCE"):Click()
	Check(db[moment.key] == full, "a seventh: nothing", db[moment.key])
	Check(Chip("DANCE"):GetAlpha() < 0.5 and Chip("BOW"):GetAlpha() == 1, "full: the others dimmed")
	-- The order: the first button to the third's place, and back.
	P.MoveButton(1, 3)
	Check(db[moment.key] == "WAVE,CHEER,THANK,SALUTE,HELLO,BOW", "dragged: first to third", db[moment.key])
	P.MoveButton(3, 1)
	Check(db[moment.key] == full, "and back", db[moment.key])
	local shown = 0
	for _, hit in ipairs(P.hits) do if hit:IsShown() then shown = shown + 1 end end
	Check(shown == 6, "a place to drag each button", shown)
	-- An emote this game hasn't: no button, and it keeps its place in the list.
	db[moment.key] = "THANK,NOSUCHEMOTE,BOW,WAVE"
	P.Touched()
	P.MoveButton(1, 3)
	Check(db[moment.key] == "NOSUCHEMOTE,BOW,WAVE,THANK", "one the game lacks stays in the list", db[moment.key])
	-- Search and kinds.
	P.search:SetText("/wave")
	P.search:GetScript("OnTextChanged")(P.search)
	P.Finish()
	Check(#chips.items >= 1 and Chip("WAVE") ~= nil and #chips.items < 6, "search by command", #chips.items)
	P.search:SetText("qqqq")
	P.search:GetScript("OnTextChanged")(P.search)
	Check(#chips.items == 0 and chips.captions[1]:IsShown(), "no match says so")
	P.search:SetText("")
	P.search:GetScript("OnTextChanged")(P.search)
	local all, parts = #chips.items, {}
	for _, kind in ipairs({ "moves", "sound", "chat" }) do
		chips.kind = kind
		P.Layout()
		parts[kind] = #chips.items
		Check(parts[kind] > 0 and parts[kind] < all, "only " .. kind, parts[kind])
	end
	chips.kind = "all"
	-- Off: nothing on it clicks.
	db[moment.on] = false
	P.Touched()
	local before = db[moment.key]
	Check(P.cover:IsShown(), "the moment off: covered")
	Chip("DANCE"):Click()
	Check(db[moment.key] == before, "the moment off: a chip does nothing")
	P.headSwitch:Click()
	Check(db[moment.on] == true and not P.cover:IsShown(), "its switch, by its name")

	-- The looks.
	P.Go("look")
	P.Finish()
	local count = 0
	for _, key in ipairs(E.LOOKS) do
		local tile = P.tiles[key]
		if tile and tile:IsShown() then
			count = count + 1
			Check(tile.card ~= nil, key .. ": its card drawn")
			tile:Click()
			Check(db.emoteVisionLook == key, key .. ": picked", db.emoteVisionLook)
			Check(tile.picked, key .. ": lit")
		end
	end
	Check(count >= 6 and count <= #E.LOOKS, "the looks", count)
	Check(P.tiles.classic == nil or not P.tiles.classic:IsShown(), "Classic (old) only for who has it")
	db.emoteVisionLook = "classic"
	P.Go("look")
	Check(P.tiles.classic and P.tiles.classic:IsShown(), "who has it sees it")
	db.emoteVisionLook = "quest"
	-- Opened again: its cards one at a time, all there in the end, also left and come back to halfway.
	local function Cards()
		local up, all = 0, 0
		for _, tile in pairs(P.tiles) do
			if tile:IsShown() then
				all = all + 1
				if tile.card and tile.card:IsShown() then up = up + 1 end
			end
		end
		return up, all
	end
	P.Go("look")
	P.Finish()
	P.Go("home")
	P.Go("look")
	Check(Cards() == 0, "opened: no card in the first frame", (Cards()))
	P.Go("home")
	P.Go("look")
	P.Finish()
	local up, there = Cards()
	Check(up == there and there >= 6, "opened: every card in the end", up .. " of " .. there)
	-- A moment opened from home: the chips in sight at once, all of them in the end, also left and come back to halfway.
	local function Up()
		local n = 0
		for _, chip in ipairs(P.chips.pool) do if chip:IsShown() then n = n + 1 end end
		return n
	end
	P.Go("home")
	P.Go("moment", "Res")
	Check(Up() == 24, "a moment opened: only the first chips", Up())
	P.Go("home")
	P.Go("moment", "Res")
	P.Finish()
	Check(Up() == #P.chips.items and Up() > 100, "a moment opened: every chip in the end", Up() .. " of " .. #P.chips.items)
	P.Go("look")
	P.Finish()
	-- The edit boxes keep their own regions, and moving one is an error here (in game: a crash at the next /reload).
	for _, box in ipairs({ P.search, P.controls.campfireNames }) do
		local own = { box:GetRegions() }
		Check(#own > 0, "an edit box's regions still in it", #own)
		Check(own[1] and not pcall(own[1].SetParent, own[1], UIParent), "an edit box's region can't be moved out")
		for _, name in ipairs({ "Left", "Middle", "Right", "skinEdge", "skinWell" }) do
			-- (The template's own pieces are empty stand-ins offline: only ns.SkinEditBox's are real here.)
			if box[name] and rawget(box[name], "_parent") == box then Check(box[name]:GetAlpha() == 0, "the edit box's square art unseen: " .. name) end
		end
	end
	-- Pointed at: on the picture, the setting as it was.
	P.Point(nil, "ribbon")
	Check(laid.look == "ribbon" and db.emoteVisionLook == "quest", "pointed at: only on the picture", laid.look)
	P.Point(nil, nil)
	Check(laid.look == nil and ns.emoteTry == nil, "and back")
	-- Enable Style off: the look view still works (since 2026-12-25, OK'd by the user:
	-- Tools/audits/2026-12-25-style-only-the-games-frames.md).
	db.styleGeneral = false
	P.Layout()
	Check(not P.cover:IsShown(), "Enable Style off: the look view not held")
	db.styleGeneral = true
	P.Go("home")

	-- Every slider, switch and pick changes a setting; repeats' Off keeps its minutes.
	local function Snap()
		local made = {}
		for key, value in pairs(db) do if type(value) ~= "table" then made[key] = value end end
		return made
	end
	local function Changed(was)
		for key, value in pairs(Snap()) do if was[key] ~= value then return key end end
	end
	db.emoteBorder, db.emoteVisionLook = "custom", "classic"
	for _, card in ipairs(P.cards) do
		Rows(card, function(row)
			local was = Snap()
			if row.switch then
				row.switch:Click()
				Check(Changed(was) ~= nil, tostring(row.label) .. ": its switch changes a setting")
			end
			if row.slider then
				local lo, hi = row.slider:GetMinMaxValues()
				local to = row.slider:GetValue() == lo and hi or lo
				row.slider:SetValue(to)
				row.slider:GetScript("OnValueChanged")(row.slider, to)
				Check(Changed(was) ~= nil, tostring(row.label) .. ": its slider changes a setting")
			end
			for key, value in pairs(was) do db[key] = value end
			kit.Refresh()
		end)
	end
	db.emoteVisionRepeats, db.emoteVisionRepeatMins, db.emoteVisionLook, db.emoteBorder = true, 7, "quest", "thin"
	local repeats = P.controls.emoteVisionRepeats
	repeats:SetValue(0)
	repeats:GetScript("OnValueChanged")(repeats, 0)
	Check(db.emoteVisionRepeats == false and db.emoteVisionRepeatMins == 7, "repeats Off: the minutes kept", db.emoteVisionRepeatMins)
	db.emoteVisionRepeats = true

	-- The eye: each moment that's on, once, then still.
	local eye = P.pictureFrame.eye
	Check(eye ~= nil, "the picture has its eye")

	-- The page off: nothing changes. Studio's stage.
	db.emoteVision = false
	kit.Refresh()
	P.Layout()
	for _, line in ipairs(P.groups) do
		for _, row in ipairs(line.sub.lines) do
			local was = Snap()
			row.switch:Click()
			Check(Changed(was) == nil, "page off > " .. row.label .. ": does nothing", Changed(was))
		end
	end
	db.emoteVision = true
	kit.Refresh()
	local stage = ns.MakeEmoteVisionPreview(UIParent, 400)
	Check(stage ~= nil and pcall(stage.Refresh, stage), "Studio's stage")

	-- What opening costs: a moment's view and the looks (offline).
	local clock = os.clock()
	for _ = 1, 20 do P.Go("moment", "Res") end
	local moments = (os.clock() - clock) * 50
	clock = os.clock()
	for _ = 1, 20 do P.Layout() end
	print(("cost: a moment's view %.1f ms, a layout of it %.1f ms (offline)"):format(moments, (os.clock() - clock) * 50))
	for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=emote")
os.remove(out)
print(fails == 0 and ("PASS emotepage: %d checks"):format(tried) or ("FAIL emotepage: %d of %d"):format(fails, tried))
if fails > 0 then os.exit(1) end
