-- Visuals' and Audio's one-page pages (UI/CardKit.lua, Atmosphere/VisualsPages.lua), in the Menu Lab's window: every
-- line's control changes a saved setting and shows it, the lines that come and go with another do, and with the page
-- off nothing changes. Then each page's own: the letterbox's bars dragged and its switch, the weather's picture
-- turned by what's touched, Graphics Boost back to the game's own, Audio's cameras the same ticks as Scenes'.
--   python -I Tools/offline/many.py --clients effectpages
-- arg 2: cost (ms and garbage of a setting changed, a page laid out again).
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what = arg and arg[1] or "forever", arg and arg[2] or "use"
local out = "Tools/style-lab/out/effectpages-" .. client .. "-" .. what .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more and " (" .. tostring(more) .. ")" or "")) end
end
local PAGES = { "Letterbox", "Weather", "Screen Effects", "Graphics+", "Audio" }
local function Ser(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, words = {}, {}
	for key in pairs(v) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do words[#words + 1] = tostring(key) .. "=" .. Ser(v[key]) end
	return "{" .. table.concat(words, ",") .. "}"
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, kit = ns.GetDB(), ns.lowHealthKit
	local warned = #wow.warnings
	local SKIP = { log = true, sectionsOpen = true, weatherPreviewKind = true }
	local function Snap()
		local made = {}
		for key, value in pairs(db) do if not SKIP[key] then made[key] = type(value) == "table" and Ser(value) or value end end
		return made
	end
	local function Changed(was)
		local now, words = Snap(), {}
		for key, value in pairs(now) do if was[key] ~= value then words[#words + 1] = key end end
		for key in pairs(was) do if now[key] == nil then words[#words + 1] = key end end
		return words
	end
	-- (The game tells a slider's script when its value is set; the lab's slider doesn't.)
	local function Slide(s, value)
		s:SetValue(value)
		s:GetScript("OnValueChanged")(s, value)
	end
	-- (Its plain settings put back after each try.)
	local function PutBack(was)
		for key, value in pairs(db) do if type(value) ~= "table" and was[key] == nil and not SKIP[key] then db[key] = nil end end
		for key, value in pairs(was) do if type(db[key]) ~= "table" then db[key] = value end end
	end
	local function Try(P, name, fn, shows)
		local was = Snap()
		tried = tried + 1
		local ok, err = pcall(fn)
		if not ok then Check(false, name, err)
		else
			Check(#Changed(was) > 0, name .. ": changes nothing")
			if shows then shows() end
			-- (The page off: the same click changes nothing.)
			PutBack(was)
			kit.Refresh()
		end
		PutBack(was)
		P.Layout()
		kit.Refresh()
	end
	local function UseList(P, page, list, under)
		for _, row in ipairs(list.lines) do
			local name = page .. " > " .. under .. (row.label or "Show in")
			if row:IsShown() then
				if row.switch then
					local was = row.switch.On()
					Try(P, name .. " switch", function() row.switch:Click() end, function()
						Check(row.switch.On() == not was, name .. ": its switch shows it")
						-- (Weather's last effect off closes its weather: nothing of it is drawn then.)
						local open = not list.owner or list.owner.list.open == list.owner
						if row.slider and open then Check(row.slider:IsShown() == row.switch.On(), name .. ": its slider only while on") end
					end)
				end
				local on = Snap()
				if row.switch and not row.switch.On() then row.switch:Click() end
				if row.slider then
					local s = row.slider
					local lo, hi = s:GetMinMaxValues()
					for _, value in ipairs({ lo, hi }) do
						if s:GetValue() ~= value then
							Try(P, name .. " = " .. value, function() Slide(s, value) end, function()
								kit.Refresh()
								Check(math.abs(s:GetValue() - value) < 0.001, name .. ": its slider stays at " .. value, s:GetValue())
								Check((s.title:GetText() or "") ~= "", name .. ": says its value")
							end)
						end
					end
				end
				if row.picks then
					local now
					for _, b in ipairs(row.picks.buttons) do
						Try(P, name .. " = " .. tostring(b.value), function()
							-- (From another pick, so the one there now is tried too.)
							for _, other in ipairs(row.picks.buttons) do if other ~= b then other:Click() break end end
							now = Snap()
							b:Click()
							Check(#Changed(now) > 0, name .. ": from another to " .. tostring(b.value))
							-- (White on gray since 3ead0848, 2026-12-26; was gold. The others' words gray, so one alone reads picked.)
							local lit = 0
							for _, other in ipairs(row.picks.buttons) do
								local r, g, blue = other.words:GetTextColor()
								if r == 1 and g == 1 and blue == 1 then lit = lit + 1 end
							end
							local r, g, blue = b.words:GetTextColor()
							Check(r == 1 and g == 1 and blue == 1 and lit == 1, name .. ": shown picked, it alone", lit)
							db.effectpagesTried = true -- (the one it had: no change by itself)
						end)
						db.effectpagesTried = nil
					end
				end
				if row.sub then
					P.Open(row, true)
					Flush(SettingsPanel, 0.05)
					Check(row.sub.host:IsShown(), name .. ": opens")
					UseList(P, page, row.sub, under .. row.label .. " > ")
					P.Open(row, false)
				end
				PutBack(on)
				P.Layout()
				kit.Refresh()
			end
		end
	end
	-- Every color button: its picker's color saved and drawn.
	local function UseColors(P, page)
		local open = kit.OpenColorPicker
		for key, control in pairs(P.controls) do
			if control.color then
				Try(P, page .. " > " .. key, function()
					kit.OpenColorPicker = function(_, _, _, set) set(0.11, 0.22, 0.33) end
					control:Click()
					kit.OpenColorPicker = open
				end, function()
					Check(db[key] == 0.11, page .. " > " .. key .. ": the color picked is saved", db[key])
					local r = control.color:GetVertexColor()
					Check(math.abs((r or 0) - 0.11) < 0.001, page .. " > " .. key .. ": and drawn", r)
				end)
			end
		end
		kit.OpenColorPicker = open
	end
	local function OffDoesNothing(P, page)
		local key = page == "Graphics+" and "graphicsPlus" or page == "Audio" and "musicInCinematic"
			or page == "Screen Effects" and "screenEffectsPage" or page:lower() .. "Page"
		db[key] = false
		kit.Refresh()
		local function Walk(list)
			for _, row in ipairs(list.lines) do
				if row.switch then
					local was = Snap()
					row.switch:Click()
					Check(#Changed(was) == 0, page .. " off > " .. (row.label or "") .. ": its switch does nothing", table.concat(Changed(was), " "))
				end
				if row.sub then Walk(row.sub) end
			end
		end
		for _, card in ipairs(P.cards) do Walk(card) end
		db[key] = true
		kit.Refresh()
	end
	local function Open(page)
		ns.OpenOptions(page)
		Flush(SettingsPanel, 0.6)
		return ns.cardPages and ns.cardPages[page]
	end
	db.visualEffects, db.letterboxPage, db.letterbox, db.weatherPage, db.screenEffectsPage = true, true, true, true, true
	db.graphicsPlus, db.musicInCinematic, db.cameraModes = true, true, true

	-- /cine debug visualspages itself, in pretend time: it runs to its end, nothing fails, nothing of yours is left changed.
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
		ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
		InCombatLockdown = function() return false end
		local cine = false
		ns.IsCineModeOn = function() return cine end
		Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
		ns.lastCinematic = false
		local cvars, GetReal = {}, GetCVar
		GetCVar = function(name) return cvars[name] or GetReal(name) end
		SetCVar = function(name, value) cvars[name] = tostring(value) return true end
		if not ns.letterbox then ns.CreateLetterbox() end
		-- (A slider's SetValue tells its handler when the value changes, as the game's does; the lab's own doesn't.)
		for _, page in ipairs({ "Letterbox", "Weather", "Screen Effects", "Graphics+", "Audio" }) do
			local function Walk(list)
				for _, row in ipairs(list.lines) do
					local s = row.slider
					if s then
						local Set = s.SetValue
						s.SetValue = function(self, value)
							local was = self:GetValue()
							Set(self, value)
							if self:GetValue() ~= was then self:GetScript("OnValueChanged")(self, self:GetValue()) end
						end
					end
					if row.sub then Walk(row.sub) end
				end
			end
			for _, card in ipairs(Open(page).cards) do Walk(card) end
		end
		ns.HandleSlash("debug visualspages")
		local log, done
		for _ = 1, 12000 do
			now = now + 0.05
			for i = #timers, 1, -1 do
				local t = timers[i]
				if t.off then table.remove(timers, i)
				elseif t.at <= now then
					if t.every then t.at = now + t.every else table.remove(timers, i) end
					t.fn(t)
				end
			end
			-- (A playing picture's frame, as the game runs it.)
			for _, page in pairs(ns.cardPages or {}) do
				local picture = page.pictureFrame
				if picture and picture.Playing() then
					for _, child in ipairs({ picture:GetChildren() }) do
						local run = child:GetScript("OnUpdate")
						if run then run(child, 0.05) end
					end
				end
			end
			-- (The letterbox ticked as Core.lua's loop does.)
			local rows = cine and db.letterboxPage and db.letterbox and db.letterboxAlways
			ns.UpdateLetterbox(ns.LetterboxExtra(rows, false, cine), 0.05)
			log = CinematicDB.visualsPagesTestLog
			local last = log and log[#log]
			for i = #(log or {}), math.max(1, #(log or {}) - 6), -1 do if log[i]:find("DONE: ", 1, true) then done = log[i] end end
			if done then break end
		end
		for _, text in ipairs(log or {}) do if text:find("verdict FAIL") or text:find("verdict SKIP") then print("  " .. text:sub(1, 400)) end end
		Check(done and done:find(" 0 fail", 1, true), "/cine debug visualspages: DONE, 0 fail", done or (log and log[#log]))
		local left = Changed(before)
		local words = {}
		for _, key in ipairs(left) do
			if key:find("^letterbox") or key:find("^weather") or key:find("^graphicsPlus") or key:find("^music") then words[#words + 1] = key end
		end
		Check(#words == 0, "your settings are back after it", table.concat(words, " "))
		print(done)
		return
	end

	if what == "cost" then
		for _, page in ipairs(PAGES) do
			local P = Open(page)
			local N = 200
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for _ = 1, N do P.Layout() end
			local ms = (os.clock() - at) * 1000 / N
			local each = (collectgarbage("count") - kb) / N
			collectgarbage("restart")
			print(("%-16s laid out again: %.3f ms, %.2f KB"):format(page, ms, each))
			Check(ms < 3, page .. ": laid out again in under 3 ms", ms)
		end
		return
	end

	for _, page in ipairs(PAGES) do
		local P = Open(page)
		Check(P ~= nil, page .. ": its page is made")
		if P then
			P.moreOpen = true
			P.Layout()
			for _, card in ipairs(P.cards) do UseList(P, page, card, card.more and "More > " or "") end
			UseColors(P, page)
			OffDoesNothing(P, page)
			P.moreOpen = false
			P.Layout()
		end
	end

	-- Letterbox: a film's shape has no height of its own; the bars dragged; its switch brings bars, wherever they were off.
	local P = Open("Letterbox")
	local function Row(label)
		for _, card in ipairs(P.cards) do for _, row in ipairs(card.lines) do if row.label == ns.L[label] then return row end end end
	end
	db.letterboxSizeBy, db.letterboxLinked, db.letterboxSize = "aspect", true, 0.05
	P.Layout()
	Check(not Row("Height"):IsShown(), "Letterbox: a film's shape: no Height")
	db.letterboxSizeBy = "height"
	P.Layout()
	Check(Row("Height"):IsShown(), "Letterbox: your own: Height")
	P.DragBar("bottom", 0.12)
	Check(db.letterboxSize == 0.12 and db.letterboxSizeBottom == 0.12, "Letterbox: linked, the bottom dragged moves both")
	db.letterboxLinked = false
	P.DragBar("bottom", 0.2)
	Check(db.letterboxSize == 0.12 and db.letterboxSizeBottom == 0.2, "Letterbox: apart, the bottom's own")
	P.DragBar("top", 0.04)
	Check(db.letterboxSize == 0.04 and db.letterboxSizeBottom == 0.2, "Letterbox: apart, the top's own")
	db.letterboxPage, db.letterbox, db.letterboxAlways, db.letterboxKeyAlone = false, false, false, true
	db.quietShow, db.frameRules = db.quietShow or {}, db.frameRules or {}
	ns.FlipSettingKey("letterboxPage")
	Check(db.letterboxPage and db.letterbox and ns.RowOnAnywhere("effect:letterbox", db.letterboxAlways),
		"Letterbox: turned on, its bars show somewhere", ("%s %s"):format(tostring(db.letterboxPage), tostring(db.letterbox)))

	-- Weather: a row per weather. On, it opens, its demo plays and its main effects are on; its last one off, so is it.
	P = Open("Weather")
	do
		local was, picture = Snap(), P.pictureFrame
		local function Reset()
			for _, parts in pairs(ns.WEATHER_PARTS) do
				db[parts.on] = false
				for id, part in pairs(parts) do if id ~= "on" then db[part.switch], db[part.strength] = false, 0 end end
			end
			P.cards[1].open = nil
			P.Layout()
		end
		Reset()
		Check(#P.cards[1].lines == 3, "Weather: three rows", #P.cards[1].lines)
		local realTime, now, places = GetTime, 1000, {}
		_G.GetTime = function() return now end
		local function Shown()
			local count = 0
			for _, region in ipairs({ picture.fx:GetRegions() }) do
				if region:IsShown() then count = count + 1 end
			end
			return count
		end
		local MAIN = { Rain = "Color, Rain on the lens +1", Snow = "Color, Frost", Sandstorm = "Color" }
		for i, name in ipairs({ "Rain", "Snow", "Sandstorm" }) do
			local row, parts = P.cards[1].lines[i], ns.WEATHER_PARTS[name]
			picture.Stop()
			Check((row.value:GetText() or "") == "" and not row.chev:IsShown(), "Weather: " .. name .. " off: its name and its switch")
			row.switch:Click()
			Check(P.Sky() == name and picture.Playing() and P.cards[1].open == row and db[parts.on],
				"Weather: " .. name .. " on: open, and its demo plays", P.Sky())
			Check(ns.WeatherPart(name, "color") == 0.5 and ns.WeatherPart(name, "density") == 0 and ns.WeatherPart(name, "view") == 0,
				"Weather: " .. name .. " on: its color at 50%, heavier and shorter view off")
			now = now + 3
			local played = 0
			for _, child in ipairs({ picture:GetChildren() }) do
				local run = child:GetScript("OnUpdate")
				if run then run(child, 0.02) played = Shown() end
			end
			picture.Stop()
			local file = tostring(picture.scene:GetTexture())
			Check(not places[file], "Weather: " .. name .. ": a place of its own", file)
			places[file] = true
			Check(Shown() > 20 and played >= Shown(), "Weather: " .. name .. ": the weather itself shows, played and still", played .. " " .. Shown())
			P.Open(row, false)
			Check(row.value:GetText() == MAIN[name], "Weather: " .. name .. " closed says what's on", row.value:GetText())
			P.Open(row, true)
			Check(picture.Playing(), "Weather: " .. name .. " opened: its demo plays")
			local slider = P.controls[parts.color.strength]
			Slide(slider, 80)
			Check(not picture.Playing() and ns.WeatherPart(name, "color") == 0.8, "Weather: a strength moved stops the demo, so yours shows")
			for id, part in pairs(parts) do
				if id ~= "on" and P.controls[part.switch] and P.controls[part.switch].On() then P.controls[part.switch]:Click() end
			end
			Check(not db[parts.on] and P.cards[1].open == nil, "Weather: " .. name .. "'s last effect off: it's off, and closed")
			row.switch:Click()
			Check(ns.WeatherPart(name, "color") == 0.8, "Weather: " .. name .. " on again: your strength", ns.WeatherPart(name, "color"))
			row.switch:Click()
			Check(not db[parts.on] and db[parts.color.switch], "Weather: " .. name .. " off keeps its effects for later")
		end
		_G.GetTime = realTime
		-- Custom Show in: only for a player with one of their own; off, the weather's own again; on, theirs back.
		local custom
		for _, row in ipairs(P.moreCard.lines) do if row.label == ns.L["Custom Show in"] then custom = row end end
		P.moreOpen = true
		P.Layout()
		Check(#P.moreCard.lines == 3 and not custom:IsShown(), "Weather: no Custom Show in with none", #P.moreCard.lines)
		db.frostAlways = true
		P.Layout()
		Check(custom:IsShown() and custom.switch.On(), "Weather: a year-round frost is told")
		custom.switch:Click()
		Check(db.frostAlways == false and custom:IsShown() and not custom.switch.On(), "Weather: Custom Show in off: frost in snow")
		custom.switch:Click()
		Check(db.frostAlways == true and custom.switch.On(), "Weather: ...on again: yours is back")
		-- Fade in moved: the old fades end.
		db.weatherOldFades = true
		Slide(P.controls.weatherBlendTime, 12)
		Check(db.weatherOldFades == false and db.weatherBlendTime == 12, "Weather: Fade in moved: every effect goes by it")
		P.moreOpen = false
		PutBack(was)
		P.Layout()
	end

	-- Graphics Boost: moved, counted and marked; the x puts the game's own back.
	P = Open("Graphics+")
	local group = P.cards[1].lines[1]
	P.Open(group, true)
	local line = group.sub.lines[1]
	local lo, hi = line.slider:GetMinMaxValues()
	Slide(line.slider, line.slider:GetValue() == hi and lo or hi)
	Check(line.button:IsShown() and (group.value:GetText() or ""):find("1") ~= nil, "Graphics Boost: moved: an x, 1 changed", group.value:GetText())
	line.button:Click()
	Check(not line.button:IsShown() and group.value:GetText() == "", "Graphics Boost: the x: the game's own again", group.value:GetText())
	Check(db[line.slider.settingKey] == nil, "Graphics Boost: nothing of ours left", db[line.slider.settingKey])

	-- ...the HDR brightness modes, which the game says as "true" and "false" (run q60c3's log, 2026-12-25): with Peak on
	-- by the game, turning HDR on writes nothing for it; with neither, Peak goes on, or the picture turns dark.
	local hdr
	for _, card in ipairs(P.cards) do
		for _, each in ipairs(card.lines) do
			for _, row in ipairs(each.sub and each.sub.lines or {}) do
				if row.switch and row.switch.settingKey == "graphicsPlusHDR" then hdr = row.switch end
			end
		end
	end
	local Own = ns.GraphicsPlusOwn
	for word, written in pairs({ ["true"] = false, ["false"] = true }) do
		ns.GraphicsPlusOwn = function(setting)
			if setting.cvar == "useHDRPeakBrightness" or setting.cvar == "useHDRBrightness" then return word end
			return Own(setting)
		end
		for _, key in ipairs({ "HDR", "HDRPeakMode", "HDRPaperMode" }) do
			db["graphicsPlus" .. key], db["graphicsPlus" .. key .. "On"] = nil, nil
		end
		hdr:Click()
		Check(hdr.On() and (db.graphicsPlusHDRPeakMode == 1) == written, "Graphics Boost: HDR on, the game's Peak " .. word ..
			(written and ": Peak goes on" or ": left alone"), db.graphicsPlusHDRPeakMode)
	end
	ns.GraphicsPlusOwn = Own
	for _, key in ipairs({ "HDR", "HDRPeakMode", "HDRPaperMode" }) do
		db["graphicsPlus" .. key], db["graphicsPlus" .. key .. "On"] = nil, nil
	end

	-- Audio: Starts with is Scenes' Music ticks.
	P = Open("Audio")
	local S = P.StartsWith
	Check(S ~= nil, "Audio: its cameras are listed")
	if S then
		local before = #S.List()
		local id
		for _, each in ipairs(ns.CameraRowOrder()) do
			local trigger = ns.CameraRowTrigger(each)
			if trigger and trigger.music and not ns.CameraRowValue(each, "music") then id = each break end
		end
		if id then
			S.Pick(id, true)
			Check(ns.CameraRowValue(id, "music") and #S.List() == before + 1, "Audio: a camera added is ticked on Scenes")
			S.Pick(id, false)
		end
		if S.List()[1] then
			id = S.List()[1]
			ns.SetCameraRowValue(id, "music", false)
			Check(#S.List() == before - 1, "Audio: one unticked on Scenes is gone here")
			ns.SetCameraRowValue(id, "music", true)
		end
		Check(#S.List() == before, "Audio: as it was after")
	end
	for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=audio")
os.remove(out)
print(fails == 0 and ("PASS effectpages: %d uses"):format(tried) or ("FAIL effectpages: %d of %d uses"):format(fails, tried))
if fails > 0 then os.exit(1) end
