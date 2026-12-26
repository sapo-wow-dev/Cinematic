-- /cine debug tintswitches: the Tint pages' three switches (Zones, Time of day, Color tint) in the real game
-- (2026-12-18: the user's Zones page said only "Time of day"; the audit's two fixes, cards
-- Tools/audits/2026-12-18-tint-time-switch-master.md and -tint-zones-off-time-settings.md). Self-running,
-- CineMode on (the state players use), the player's own settings put back. Steps:
--   1 setup    CineMode on, the tint wanted (its Show in row Always), every look set, the pages opened once
--   2 eight    all 8 switch states, each reached by CLICKING the real switch (no refresh by the test); per
--              state: the tint effect wanted (Core's own gate), the level and look drawn, the Color tint drawn,
--              and the Time of day page's "Right now" line and its Zone mood / Color tint pills
--              (each its own part alone since 2026-12-26)
--   3 zones    the Zones page itself: its "Right now" line with every switch on (the user's screenshot state:
--              must read "Zone + time of day") and with Time of day off (Zone), a shot of each
--   4 night    Zones off keeps the Time of day page's own Night color: red on, red off
--   5 rows     Atmosphere's page: Time of day, Zones and Color tint on one level, each row's menu clicked through
--              Always, Off, CineMode: its own two settings and no other; a shot
--   6 cinemode the Color tint on Always, the other two on CineMode: CineMode off leaves it alone, on brings all; then
--              Zones alone on Always. What the game draws, read back
--   7 colorpage the Color tint page: its Show in pill opens the row; a shot
--   8 length   the page off, refreshed and on again: as long as it was, nothing to scroll; a shot
-- Into CinematicDB.tintSwitchesTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local PAGES = { zones = "Tint Zones", time = "Tint", color = "Tint Style" }
local KEYS = { zones = "tintStyle", time = "tintPage", color = "tintColorOn" }
local LABELS = { zonetime = "Zone + time of day", timeofday = "Time of day", zone = "Zone", none = "None" }

local function ShownPlain(object)
	local ok, shown = pcall(object.IsVisible, object)
	if not ok or (issecretvalue and issecretvalue(shown)) then return false end
	return shown and true or false
end
-- Every shown text under root that has words in it.
local function TextsWith(root, words, out, depth)
	out = out or {}
	if (depth or 0) > 12 then return out end
	for _, region in ipairs({ root:GetRegions() }) do
		local text = region.GetText and ShownPlain(region) and region:GetText()
		if issecretvalue and issecretvalue(text) then text = nil end
		if type(text) == "string" and text:find(words, 1, true) then out[#out + 1] = text end
	end
	for _, child in ipairs({ root:GetChildren() }) do
		if not (child.IsForbidden and child:IsForbidden()) and ShownPlain(child) then
			TextsWith(child, words, out, (depth or 0) + 1)
		end
	end
	return out
end
local function RightNow(canvas)
	local found = TextsWith(canvas, "Right now: ")
	local text = found[1]
	return text and (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^Right now: (.*)$")) or "(none shown)"
end
-- Every frame under root whose key is the setting (what it is, whether it clicks), for the log when none clicks.
local function KeyedFrames(root, key, out, depth)
	out = out or {}
	if (depth or 0) > 16 or #out >= 6 then return out end
	if root.key == key then
		out[#out + 1] = ("%s shown=%s onclick=%s"):format(tostring(root.GetObjectType and root:GetObjectType()),
			tostring(ShownPlain(root)), tostring(root.GetScript and root:GetScript("OnClick") ~= nil))
	end
	for _, kid in ipairs({ root:GetChildren() }) do
		if not (kid.IsForbidden and kid:IsForbidden()) then KeyedFrames(kid, key, out, (depth or 0) + 1) end
	end
	return out
end
-- The switch frame of a page: the one whose key is the setting and that has a click script.
local function FindSwitch(canvas, key, depth)
	if (depth or 0) > 16 then return end
	if canvas.key == key and canvas.GetScript and canvas:GetScript("OnClick") then return canvas end
	for _, kid in ipairs({ canvas:GetChildren() }) do
		if not (kid.IsForbidden and kid:IsForbidden()) then
			local found = FindSwitch(kid, key, (depth or 0) + 1)
			if found then return found end
		end
	end
end
local function Drawn() return ns.tintDrawn or {} end
local function Until(r, seconds, test)
	local left = seconds
	while left > 0 do
		if test() then return true end
		r:Sleep(0.2)
		left = left - 0.2
	end
	return test() and true or false
end

-- Opens a settings page and returns its canvas (shown).
local function Open(r, page)
	local canvas = ns.settingsCanvases and ns.settingsCanvases[page]
	for try = 1, 3 do
		local ok = pcall(ns.OpenOptions, page)
		Until(r, 3, function() return canvas ~= nil and canvas:IsVisible() end)
		r:Log(("open %s %d: ok %s, shown %s"):format(page, try, tostring(ok), tostring(canvas ~= nil and canvas:IsVisible())))
		if canvas and canvas:IsVisible() then break end
	end
	r:Sleep(1)
	r:Verdict(canvas ~= nil and canvas:IsVisible(), page .. " shown")
	if canvas and canvas:IsVisible() then
		if ns.lowHealthKit and ns.lowHealthKit.Refresh then pcall(ns.lowHealthKit.Refresh) end
		return canvas
	end
end
-- A switch put to want by a real click on it (the page may be hidden: its frame is made).
local function Flip(r, which, want)
	local canvas = ns.settingsCanvases[PAGES[which]]
	local key = KEYS[which]
	-- (The page's own header switch: under the canvas, else anywhere in the settings window: the first run, qefde, found
	-- none under the canvas in the game.)
	local sw = canvas and FindSwitch(canvas, key) or (_G.SettingsPanel and FindSwitch(_G.SettingsPanel, key))
		or FindSwitch(UIParent, key)
	if not sw then
		r:Fail(("no %s switch (%s) found on %s (canvas children %s, its pageSwitch %s; frames with that key: %s)"):format(which,
			key, PAGES[which], tostring(canvas and canvas:GetNumChildren()), tostring(canvas and canvas.pageSwitch),
			table.concat(canvas and KeyedFrames(canvas, key) or {}, " | ")))
		return false
	end
	if (ns.db[key] ~= false and ns.db[key] ~= nil) ~= want then sw:Click() end
	return (ns.db[key] ~= false and ns.db[key] ~= nil) == want
end

ns.TestKit.Define({
	name = "tintswitches",
	key = "tintSwitchesTest",
	title = "Tint switches",
	about = "the Tint pages' Zones, Time of day and Color tint switches, clicked: what the pages say and what the game draws",
	cineMode = true,
	gamepad = false, -- (settings pages: drawn and clicked with the mouse)
	files = { "Atmosphere/Tint.lua", "Style/TintStyle.lua", "Core.lua" },
	settings = { "styleGeneral", "visualEffects", "tintStyle", "tintPage", "tintColorOn", "tintPreset", "tintColor",
		"outsideCineTint", "outsideCineZones", "outsideCineTintColor", "tintColorStrength", "tintStrength", "tintAlways", "tintPreviewHour", "timePhaseColors", "timePhaseStrength",
		"tintDrift", "tintFloor" },
	context = function()
		return ("tintPreset %s, tintStyle %s, tintPage %s, tintColorOn %s, tintAlways %s, zone %s"):format(
			tostring(ns.db.tintPreset), tostring(ns.db.tintStyle), tostring(ns.db.tintPage), tostring(ns.db.tintColorOn),
			tostring(ns.db.tintAlways), tostring(GetRealZoneText and GetRealZoneText()))
	end,
	steps = {
		{ key = "setup", title = "CineMode on, the tint wanted, the pages opened", run = function(r)
			if not Steps.Cine(r, true, { keep = "cineWas" }) then return end
			r:Log(("your settings before: tintStyle %s, tintPage %s, tintColorOn %s, tintPreset %s"):format(
				tostring(ns.db.tintStyle), tostring(ns.db.tintPage), tostring(ns.db.tintColorOn), tostring(ns.db.tintPreset)))
			r:Set("styleGeneral", true)
			r:Set("visualEffects", true)
			r:Set("tintAlways", true) -- (the tint's Show in row: everywhere, so Core's gate asks only the switches)
			r:Set("tintPreset", "zonetime")
			r:Set("tintColor", "warm")
			r:Set("tintColorStrength", 1)
			r:Set("tintStrength", 1)
			r:Set("tintDrift", false)
			r:Set("tintFloor", 0)
			r:Set("tintPreviewHour", -1)
			r:Set("timePhaseColors", {})
			r:Set("timePhaseStrength", {})
			r:Set("tintStyle", true)
			r:Set("tintPage", true)
			r:Set("tintColorOn", false)
			ns.RefreshTint()
			-- (Every page made once: the click below finds each switch.)
			for _, page in pairs(PAGES) do Open(r, page) end
			Open(r, PAGES.time)
			r:Sleep(2)
			r:Verdict(ns.effectWanted and ns.effectWanted.tint == true,
				"the tint effect is wanted with every switch on, CineMode on, Show in Always: " .. tostring(ns.effectWanted and ns.effectWanted.tint))
		end },
		{ key = "eight", proven = "tintswitches run qf8e4 (2026-12-26): 77 PASS, Forever", title = "all 8 switch states, clicked", run = function(r)
			local time = Open(r, PAGES.time)
			if not time then return end
			local panel = _G.SettingsPanel or UIParent
			for bits = 0, 7 do
				local zones, timeOn, color = bits % 2 == 1, math.floor(bits / 2) % 2 == 1, bits >= 4
				local state = ("zones %s, time %s, color %s"):format(zones and "on" or "off", timeOn and "on" or "off", color and "on" or "off")
				local clicked = Flip(r, "zones", zones) and Flip(r, "time", timeOn) and Flip(r, "color", color)
				r:Verdict(clicked, state .. ": the three clicks took")
				if not clicked then return end -- (nothing below means anything without the clicks)
				r:Sleep(3.5) -- (the tint's fade, its tick, the page's repaint)
				local look = (zones and timeOn and "zonetime") or (timeOn and "timeofday") or (zones and "zone") or "none"
				local any = look ~= "none" or color
				local says = look == "none" and color and ns.L["Color tint"] or LABELS[look]
				local d = Drawn()
				local got = RightNow(time)
				local texts = TextsWith(time, "")
				local function Pill(word)
					for _, t in ipairs(texts) do if t:find(word, 1, true) then return true end end
					return false
				end
				r:Log(("%s: wanted %s, drawn level %s look %s none %s, color drawn %s, strip says %q, zone pill %s, color pill %s"):format(
					state, tostring(ns.effectWanted.tint), tostring(d.level), tostring(d.preset), tostring(d.none),
					tostring(ns.tintColor and ns.tintColor.drawn), got, tostring(Pill("Zone mood")), tostring(Pill("Color tint"))))
				-- What the game does: the look the parts name; none on, no tint at all (Core's gate).
				r:Verdict(ns.effectWanted.tint == any, state .. ": the tint effect wanted while a part is on")
				if any then
					r:Verdict(type(d.level) == "number" and d.level > 0.02 and d.preset == look,
						("%s: drawn look %s at level %s, wanted %s"):format(state, tostring(d.preset), tostring(d.level), look))
				else
					r:Verdict(type(d.level) ~= "number" or d.level < 0.02,
						("%s: nothing drawn, level %s"):format(state, tostring(d.level)))
				end
				r:Verdict((ns.tintColor and ns.tintColor.drawn or false) == color,
					state .. ": the Color tint drawn while it is on")
				-- What the page says: the same.
				r:Verdict(got == says, ("%s: the strip says %q, wanted %q"):format(state, got, says))
				r:Verdict(Pill("Zone mood") == zones, state .. ": the Zone mood pill " .. tostring(Pill("Zone mood")))
				r:Verdict(Pill("Color tint") == color, state .. ": the Color tint pill " .. tostring(Pill("Color tint")))
				if bits == 3 or bits == 6 or bits == 1 then r:Shot("Time of day page, " .. state, { behind = panel }) end
			end
			-- (All back on, for the next steps.)
			Flip(r, "zones", true) Flip(r, "time", true) Flip(r, "color", false)
		end },
		{ key = "zones", title = "the Zones page's own line", run = function(r)
			if not (Flip(r, "zones", true) and Flip(r, "time", true) and Flip(r, "color", false)) then return end
			ns.db.tintPreset = "zonetime"
			ns.RefreshTint()
			r:Sleep(1)
			local zones = Open(r, PAGES.zones)
			if not zones then return end
			r:Sleep(1)
			local panel = _G.SettingsPanel or UIParent
			local got = RightNow(zones)
			r:Log(("Zones page, every switch on: %q (tintPreset %s, tintStyle %s, tintPage %s)"):format(got,
				tostring(ns.db.tintPreset), tostring(ns.db.tintStyle), tostring(ns.db.tintPage)))
			r:Verdict(got == LABELS.zonetime, ("every switch on: the Zones page says %q, wanted %q"):format(got, LABELS.zonetime))
			r:Shot("Zones page, every switch on", { behind = panel })
			Flip(r, "time", false)
			r:Sleep(1.5)
			got = RightNow(zones)
			local want = LABELS.zone
			r:Verdict(got == want, ("Time of day off: the Zones page says %q, wanted %q"):format(got, want))
			r:Shot("Zones page, Time of day off", { behind = panel })
			Flip(r, "time", true)
			Flip(r, "zones", false)
			r:Sleep(1.5)
			got = RightNow(zones)
			r:Verdict(got == LABELS.timeofday, ("Zones off: the Zones page says %q, wanted %q"):format(got, LABELS.timeofday))
			Flip(r, "zones", true)
		end },
		{ key = "night", proven = "tintswitches run qdb55 (2026-12-18): 70 PASS, Forever", title = "Zones off keeps the Time of day page's Night color", run = function(r)
			-- (The look "Time of day" alone, so the zone's own color is not in it; 02:00 is Night; your page's red.)
			r:Set("tintPreset", "timeofday")
			r:Set("timePhaseColors", { Night = { 1, 0, 0 } })
			r:Set("tintPreviewHour", 2)
			if not (Flip(r, "time", true) and Flip(r, "color", false)) then return end
			Open(r, PAGES.time) -- (the page open previews the hour)
			local function Night(zones)
				Flip(r, "zones", zones)
				ns.RefreshTint()
				r:Sleep(3.5)
				local d = Drawn()
				return d.r, d.g, d.b
			end
			local ron, gon, bon = Night(true)
			local roff, goff, boff = Night(false)
			r:Log(("Night drawn with your red Night: Zones on %s %s %s, Zones off %s %s %s"):format(
				tostring(ron), tostring(gon), tostring(bon), tostring(roff), tostring(goff), tostring(boff)))
			local function Red(rr, gg, bb) return type(rr) == "number" and type(gg) == "number" and rr > gg + 0.1 and rr > bb + 0.1 end
			r:Verdict(Red(ron, gon, bon), "Zones on: Night draws red")
			r:Verdict(Red(roff, goff, boff), "Zones off: Night still draws red (your page's color)")
			r:Verdict(type(ron) == "number" and type(roff) == "number" and math.abs(ron - roff) < 0.02
				and math.abs(gon - goff) < 0.02 and math.abs(bon - boff) < 0.02, "Zones on and off draw the same Night")
			Flip(r, "zones", true)
		end },
		{ key = "rows", proven = "tintswitches run qf8e4 (2026-12-26): 77 PASS, Forever", title = "Atmosphere's rows: the three on one level, each its own choice", seconds = 10, run = function(r)
			ns.OpenOptions("Effects")
			local list
			Until(r, 4, function()
				list = ns.hubCardsMade and ns.hubCardsMade.Atmosphere
				return list and list:IsVisible()
			end)
			if not (list and list:IsVisible()) then return r:Fail("Atmosphere's list never showed") end
			local rows = {}
			for _, card in ipairs(list.cards) do rows[card.entry.open] = card end
			local time, zones, color, bars = rows.Tint, rows["Tint Zones"], rows["Tint Style"], rows.Letterbox
			if not (time and zones and color and bars) then return r:Fail("a row is missing") end
			r:Verdict(time.name:GetText() == ns.L["Time of day"] and zones.name:GetText() == ns.L["Zones"]
				and color.name:GetText() == ns.L["Color tint"], "read Time of day, Zones, Color tint")
			local x = bars.picture:GetLeft()
			r:Verdict(math.abs(time.picture:GetLeft() - x) < 0.5 and math.abs(zones.picture:GetLeft() - x) < 0.5
				and math.abs(color.picture:GetLeft() - x) < 0.5, "on one level with the Letterbox")
			local OWN = { Tint = { "tintPage", "outsideCineTint" }, ["Tint Zones"] = { "tintStyle", "outsideCineZones" },
				["Tint Style"] = { "tintColorOn", "outsideCineTintColor" } }
			for _, page in ipairs({ "Tint", "Tint Zones", "Tint Style" }) do
				local own, before, other = OWN[page], {}, {}
				for _, keys in pairs(OWN) do for _, key in ipairs(keys) do before[key] = ns.db[key] end end
				local drop, reads = rows[page].control, {}
				for _, i in ipairs({ 3, 1, 2 }) do
					drop:Click()
					r:Sleep(0.1)
					ns.choiceMenu.items[i]:Click()
					r:Sleep(0.2)
					reads[#reads + 1] = drop.label:GetText()
					for key, was in pairs(before) do
						if key ~= own[1] and key ~= own[2] and ns.db[key] ~= was then other[#other + 1] = key end
					end
				end
				r:Verdict(table.concat(reads, ", ") == table.concat({ ns.L["Always"], ns.L["Off"], ns.L["CineMode"] }, ", ") and #other == 0,
					("%s: clicked through %s; other settings moved: %s"):format(page, table.concat(reads, ", "),
						#other == 0 and "none" or table.concat(other, ", ")))
			end
			r:Shot("Atmosphere's page", { behind = _G.SettingsPanel })
		end },
		{ key = "cinemode", proven = "tintswitches run qf8e4 (2026-12-26): 77 PASS, Forever", title = "each part's own CineMode or Always, drawn", seconds = 40, run = function(r)
			r:Set("tintPreset", "zonetime")
			for _, key in ipairs({ "tintPage", "tintStyle", "tintColorOn", "outsideCineTintColor" }) do r:Set(key, true) end
			r:Set("outsideCineTint", false)
			r:Set("outsideCineZones", false)
			ns.TestKit.CloseSettings()
			ns.RefreshTint()
			local function Look(label, want, color)
				Until(r, 6, function()
					return (Drawn().none and "none" or Drawn().preset) == want and (ns.tintColor.drawn or false) == color
				end)
				local d = Drawn()
				local got = d.none and "none" or tostring(d.preset)
				r:Verdict(got == want and (ns.tintColor.drawn or false) == color,
					("%s: look %s, Color tint %s (wanted %s, %s); level %s"):format(label, got, tostring(ns.tintColor.drawn), want,
						tostring(color), tostring(d.level)))
			end
			if not Steps.Cine(r, true) then return end
			Look("CineMode on", "zonetime", true)
			if not Steps.Cine(r, false) then return end
			Look("CineMode off, Color tint on Always", "none", true)
			r:Set("outsideCineTintColor", false)
			r:Set("outsideCineZones", true)
			ns.RefreshTint()
			Look("CineMode off, Zones on Always", "zone", false)
			if not Steps.Cine(r, true) then return end
			Look("CineMode on again", "zonetime", true)
		end },
		{ key = "colorpage", proven = "tintswitches run qf8e4 (2026-12-26): 77 PASS, Forever", title = "the Color tint page's Show in", seconds = 5, run = function(r)
			r:Set("tintAlways", false)
			local color = Open(r, PAGES.color)
			if not color then return end
			local pill
			local function Walk(frame, depth)
				if pill or depth > 16 then return end
				local text = frame.GetFontString and frame:GetFontString()
				if text and text:GetText() == ns.L["Set below"] and frame:IsVisible() then pill = frame return end
				for _, kid in ipairs({ frame:GetChildren() }) do Walk(kid, depth + 1) end
			end
			Walk(color, 0)
			if not pill then return r:Fail("no Show in pill on the Color tint page") end
			pill:Click()
			r:Sleep(0.5)
			r:Verdict(#TextsWith(color, ns.L["Combat"]) > 0, "the pill opens the Show in row")
			r:Shot("Color tint page, Show in open", { behind = _G.SettingsPanel })
			pill:Click()
		end },
		{ key = "length", proven = "tintswitches run q75a6 (2026-12-26): 3 PASS, Forever", title = "the page off and on again keeps its length: no scrollbar with nothing to scroll", seconds = 6, run = function(r)
			r:Set("tintAlways", true)
			r:Set("tintPage", true)
			local time = Open(r, PAGES.time)
			if not time then return end
			local scroll, content = time.scroll, time.content
			local function Range() return math.floor((scroll:GetVerticalScrollRange() or 0) + 0.5) end
			local before, was = content:GetHeight(), Range()
			if not Flip(r, "time", false) then return end
			for _ = 1, 6 do ns.lowHealthKit.Refresh() end
			r:Sleep(0.5)
			if not Flip(r, "time", true) then return end
			r:Sleep(1)
			local after, now = content:GetHeight(), Range()
			r:Verdict(math.abs(after - before) < 1 and now == was, ("%.0f long, range %d; off, refreshed 6 times and on: %.0f, %d"):format(
				before, was, after, now))
			r:Verdict(now == 0, "nothing to scroll: range " .. now)
			r:Shot("Time of day page, off and on again", { behind = _G.SettingsPanel })
		end },
	},
})
