-- /cine debug tintswitches: the Tint pages' three switches (Zones, Time of day, Color tint) in the real game
-- (2026-12-18: the user's Zones page said only "Time of day"; the audit's two fixes, cards
-- Tools/audits/2026-12-18-tint-time-switch-master.md and -tint-zones-off-time-settings.md). Self-running,
-- CineMode on (the state players use), the player's own settings put back. Steps:
--   1 setup    CineMode on, the tint wanted (its Show in row Always), every look set, the pages opened once
--   2 eight    all 8 switch states, each reached by CLICKING the real switch (no refresh by the test); per
--              state: the tint effect wanted (Core's own gate), the level and look drawn, the Color tint drawn,
--              and the Time of day page's "Right now" line and its Zone mood / Color tint pills
--              (Time of day off = None, nothing drawn; Zones off = no zone moods; Color tint its own part)
--   3 zones    the Zones page itself: its "Right now" line with every switch on (the user's screenshot state:
--              must read "Zone + time of day") and with Time of day off (None), a shot of each
--   4 night    Zones off keeps the Time of day page's own Night color: red on, red off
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
		"tintColorStrength", "tintStrength", "tintAlways", "tintPreviewHour", "timePhaseColors", "timePhaseStrength",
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
		{ key = "eight", proven = "tintswitches run qdb55 (2026-12-18): 70 PASS, Forever", title = "all 8 switch states, clicked", run = function(r)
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
				local shownLook = timeOn and look or "none"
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
				-- What the game does: Time of day off = no tint at all (Core's gate); on, the look the parts name.
				r:Verdict(ns.effectWanted.tint == timeOn, state .. ": the tint effect wanted = Time of day on")
				if timeOn then
					r:Verdict(type(d.level) == "number" and d.level > 0.02 and d.preset == look,
						("%s: drawn look %s at level %s, wanted %s"):format(state, tostring(d.preset), tostring(d.level), look))
				else
					r:Verdict(type(d.level) ~= "number" or d.level < 0.02,
						("%s: nothing drawn, level %s"):format(state, tostring(d.level)))
				end
				r:Verdict((ns.tintColor and ns.tintColor.drawn or false) == (timeOn and color),
					state .. ": the Color tint drawn only with Time of day and Color tint on")
				-- What the page says: the same.
				r:Verdict(got == LABELS[shownLook], ("%s: the strip says %q, wanted %q"):format(state, got, LABELS[shownLook]))
				r:Verdict(Pill("Zone mood") == (zones and timeOn), state .. ": the Zone mood pill " .. tostring(Pill("Zone mood")))
				r:Verdict(Pill("Color tint") == (color and timeOn), state .. ": the Color tint pill " .. tostring(Pill("Color tint")))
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
			-- (The note says why nothing shows, 2026-12-18, the user: "add the note".)
			local want = LABELS.none .. " (Time of day is off: no tint shows)"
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
	},
})
