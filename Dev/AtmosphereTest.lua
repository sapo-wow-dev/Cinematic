-- /cine debug atmosphere: the Atmosphere hub's previews and Weather pages
-- (2026-11-23, "is it even on? it didn't seem to change when i adjust the
-- slider"). A test kit test (Dev/TestKit.lua), nothing to do: CineMode off
-- (the kit's), each page open, each preview started as its slider or button
-- does, and what was drawn read back (Tint.lua's ns.tintDrawn). Steps:
--   1 page        Screen Effects: its picture, eye and sliders shown, whole,
--                 nothing over them, none left on General (its card there)
--     pageswitch  its Enable Page: off, no vignette, glow or haze wanted in CineMode; its card's dot
--   2 weatherpage Weather: its picture, eye, color and shorter view sliders
--   3 stylepage   Weather by its old Style page's name, Color open: the colors, the picture tinted
--   4 vignette    5% then 50%: drawn at the eased darkness, out of CineMode;
--                 gone again once the preview ends
--   5 weather     rain, snow, sandstorm at Strength Off (50%): each its colour
--   6 inn         the glow as if in an inn, the Tint page switched off
--   7 viewdist    Reduce view distance at 50%: horizonStart pulled in, then back
--   8 haze        the camera haze at 100%: strong enough to see, its frame up
--   9 colors      your rain color and blend time; page off: the built-in ones
--  10 buttons     Screen Effects' picture: its eye clicked plays it, again stops it
--  11 live        your vignette as you set it, no preview, out of CineMode then in it:
--                 wanted, drawn, its frame and pieces; a preview in CineMode too
--  12 innslider   Glow, in CineMode, its row on Always: the slider at 10% then 40% draws that glow;
--                 Always off, its rule (in an inn): none out of an inn
--  13 hazeslider  Haze, the same: 30% then 80% draws that haze; Always off, its rule (camera): none
--  14 worldwords  the rules' new words (rain, snow, sandstorm, storm, weather, dawn, day, dusk, night,
--                 underwater, fast) against the game's own answers; the editor's World line shown
--  15 weatherfx   the Weather page's frost, rain on the lens, lightning and heavier weather:
--                 textures found, rows and sliders shown, each drawn at its slider's strength
--                 in CineMode with its row on, the game's weatherDensity held and put back
--  16 tintlift    the tint at its full strength out of an inn; with the Glow's row on, 40% of it
--  18 holidaypage the Tint page's Zones tab: Holiday moods shown, nothing over it, its line
--                 right with it off, on, and the page off (Atmosphere/Holidays.lua)
--  19 holidaytoday on: the calendar opened, what it says today against our own read of
--                 the day's events (Call to Arms skipped, the Faire a title only)
--  20 holidaytint Winter Veil (forced): in a capital city the zone part leans to it and the
--                 tint drawn moves; anywhere else both stay (where you are),
--                 in CineMode; the title under the zone's name names it; back after
--  21 tintcards   the Tint pages' rounded cards (2026-12-18, commit e8e6cb5a), Time of day and Zones in the
--                 real window: texts shown whole (Swamp and jungle not cut), the phase cards and mood chips
--                 apart and inside the page, the Place and Look here pickers and the sliders there,
--                 nothing over them; a phase picked (its editor shown, the hint gone), a mood clicked and
--                 put back; a shot of each page (every shot to be opened)
-- Into CinematicDB.atmosphereTestLog. Dev copy only.
local _, ns = ...

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.02 end

local function Drawn() return ns.tintDrawn or {} end

-- Waits (up to seconds) for test() to come true; true if it did.
local function Until(r, seconds, test)
	local left = seconds
	while left > 0 do
		if test() then return true end
		r:Sleep(0.2)
		left = left - 0.2
	end
	return test() and true or false
end

-- A row's rule set for the test (your own kept, put back at the end by the
-- def's putBack, or at the next login after a /reload mid-run).
local function SetRule(r, row, rule)
	ns.db.frameRules = ns.db.frameRules or {}
	r:Keep("rule:" .. row, ns.db.frameRules[row])
	ns.db.frameRules[row] = rule
	r:Log(("  rule %s = %q"):format(row, tostring(rule)))
end

-- CineMode on for a step (the kit keeps it off: left alone meanwhile), and back off.
local function CineOn(r)
	r.def.cineMode = true
	if not (ns.IsCineModeOn and ns.IsCineModeOn()) and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	Until(r, 6, function() return ns.lastCinematic end)
	r:Sleep(1)
end
local function CineOff(r)
	if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r.def.cineMode = nil
end

-- A page of ours made and its parts (UI/CardKit.lua's P: controls by setting, its picture).
local function Cards(page)
	if ns.MakeLazyPages then ns.MakeLazyPages("atmosphere test", { { canvas = ns.SettingsPageCanvas(page) } }) end
	local P = ns.cardPages and ns.cardPages[page]
	if P then P.Layout() end -- (the settings just set: a slider shows while its effect is on)
	return P
end

-- A page opened (its id) and what's on it, each { name, frame }: shown, its label whole, nothing over it.
local function Page(r, page, label, wanted)
	local ok, err = pcall(ns.OpenOptions, page)
	r:Sleep(1)
	r:Verdict(ok, label .. " opened" .. (ok and "" or (": " .. tostring(err))))
	local panel = _G.SettingsPanel or UIParent
	local shown, clear, cut = 0, 0, 0
	for _, want in ipairs(wanted) do
		local name, control = want[1], want[2]
		if control and control:IsVisible() then
			shown = shown + 1
			local text = control.GetFontString and control:GetFontString()
			if text and not ns.noRealLayout and text:IsTruncated() == true then -- (offline: no real text to judge)
				cut = cut + 1
				r:Log(("%s's label is cut short: %q"):format(name, tostring(control:GetText())))
			end
			local hits = r:Overlaps(control, panel)
			if #hits == 0 then clear = clear + 1
			else r:Log(("%s covers: %s"):format(name, table.concat(hits, ", "))) end
		else
			r:Log(name .. ": not shown")
		end
	end
	r:Verdict(shown == #wanted and clear == shown and cut == 0,
		("%s: %d of %d controls shown, %d with nothing over them, %d label(s) cut short"):format(
		label, shown, #wanted, clear, cut))
	r:Shot(label, { behind = panel })
end

-- The first shown frame under root that test() picks (a settings page's own
-- tab, a check by its label).
local function FindUnder(root, test, depth)
	if not root or (depth or 0) > 12 then return end
	for _, child in ipairs({ root:GetChildren() }) do
		if child:IsVisible() and test(child) then return child end
		local found = FindUnder(child, test, (depth or 0) + 1)
		if found then return found end
	end
end

-- Scrolls a page so control shows (its scroll frame's, if it has one).
local function ScrollTo(control)
	local scroll = control:GetParent()
	while scroll and scroll.GetObjectType and scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
	if not (scroll and scroll.SetVerticalScroll and control:GetTop() and scroll:GetTop()) then return end
	local want = scroll:GetVerticalScroll() + (scroll:GetTop() - control:GetTop()) - 60
	scroll:SetVerticalScroll(math.max(0, math.min(want, scroll:GetVerticalScrollRange() or want)))
end

-- Every shown text under root with words in it (the zone card's too).
-- Shown, as a plain yes (a secret answer, or an error: no). q75d9: a frame's
-- IsVisible came back secret.
local function ShownPlain(object)
	local ok, shown = pcall(object.IsVisible, object)
	if not ok or (issecretvalue and issecretvalue(shown)) then return false end
	return shown and true or false
end

local function TextsWith(root, words, out, depth)
	out = out or {}
	if (depth or 0) > 10 then return out end
	for _, region in ipairs({ root:GetRegions() }) do
		local text = region.GetText and ShownPlain(region) and region:GetText()
		if issecretvalue and issecretvalue(text) then text = nil end
		if type(text) == "string" and text:find(words, 1, true) then out[#out + 1] = text end
	end
	for _, child in ipairs({ root:GetChildren() }) do
		-- (Not into a forbidden frame, a nameplate's: its IsVisible errors from
		-- addon code, q2b4d.)
		if not (child.IsForbidden and child:IsForbidden()) and ShownPlain(child) then
			TextsWith(child, words, out, (depth or 0) + 1)
		end
	end
	return out
end


-- The first shown text region under root that says exactly this (partial: has it in it, plain).
local function RegionWith(root, text, partial, depth)
	if (depth or 0) > 12 then return end
	for _, region in ipairs({ root:GetRegions() }) do
		if region.GetText and ShownPlain(region) then
			local got = region:GetText()
			if not (issecretvalue and issecretvalue(got)) and type(got) == "string"
				and (got == text or (partial and got:find(text, 1, true))) then return region end
		end
	end
	for _, child in ipairs({ root:GetChildren() }) do
		if not (child.IsForbidden and child:IsForbidden()) and ShownPlain(child) then
			local found = RegionWith(child, text, partial, (depth or 0) + 1)
			if found then return found end
		end
	end
end

-- Frames of a list that overlap another by more than 1 pixel, or sit outside the page (rects read
-- with Steps.Num: a secret one is skipped, never an error).
local function CrowdLine(frames, page)
	local N = ns.TestSteps and ns.TestSteps.Num or function(v) return type(v) == "number" and v or nil end
	local bad = {}
	local pl, pr = N(page:GetLeft()), N(page:GetRight())
	for i, a in ipairs(frames) do
		local al, ar, at, ab = N(a:GetLeft()), N(a:GetRight()), N(a:GetTop()), N(a:GetBottom())
		if al and ar and pl and pr and (al < pl - 1 or ar > pr + 1) then bad[#bad + 1] = ("%d outside the page"):format(i) end
		for j = i + 1, #frames do
			local b = frames[j]
			local bl, br, bt, bb = N(b:GetLeft()), N(b:GetRight()), N(b:GetTop()), N(b:GetBottom())
			if al and bl and ar and br and at and bt and ab and bb
				and math.min(ar, br) - math.max(al, bl) > 1 and math.min(at, bt) - math.max(ab, bb) > 1 then
				bad[#bad + 1] = ("%d x %d"):format(i, j)
			end
		end
	end
	return bad
end

-- Today's holiday by our own read of the calendar (the step's answer to
-- check Holidays.lua's against): the first with a tint, else a title.
local function TodaysHoliday(r)
	local now = C_DateAndTime.GetCurrentCalendarTime()
	local m = C_Calendar.GetMonthInfo(0)
	local offset = (now.year - m.year) * 12 + (now.month - m.month)
	local function At(t) return ((t.year * 13 + t.month) * 32 + t.monthDay) * 1440 + t.hour * 60 + t.minute end
	local nowAt = At(now)
	local tinted, titled
	for i = 1, C_Calendar.GetNumDayEvents(offset, now.monthDay) or 0 do
		local e = C_Calendar.GetDayEvent(offset, now.monthDay, i)
		if e and e.calendarType == "HOLIDAY" then
			local entry = ns.HOLIDAYS and ns.HOLIDAYS[e.eventID]
			local on = At(e.startTime) <= nowAt and nowAt < At(e.endTime)
			r:Log(("  today: id=%s %s, on now %s, ours %s"):format(tostring(e.eventID), tostring(e.title), tostring(on),
				entry == nil and "unknown" or entry == false and "skipped" or entry.tint and "tint" or "title"))
			if on and entry then
				if entry.tint then tinted = tinted or e.title else titled = titled or e.title end
			end
		end
	end
	return tinted or titled
end

ns.TestKit.Define({
	name = "atmosphere",
	key = "atmosphereTest",
	title = "Atmosphere previews test",
	about = "Atmosphere pages: each slider's and button's preview drawn out of CineMode, nothing to do",
	gamepad = false, -- (settings pages: drawn and clicked with the mouse)
	settings = { "holidayMoods", "tintStyle", "tintPreset", "timeOfDayMessage", "visualEffects", "screenEffectsPage", "vignetteAlways", "vignette", "vignetteStrength", "innGlow",
		"innGlowAmount", "tintPage", "depthOfField", "dofScale", "styleGeneral", "weatherStyle",
		"weatherRainR", "weatherRainG", "weatherRainB", "weatherBlendTime", "innAlways", "hazeAlways", "weatherPage",
		"frostAlways", "rainlensAlways", "densityAlways", "weatherFrost", "weatherRainLens", "weatherLightning",
		"weatherRainOn", "weatherSnowOn", "weatherSandstormOn", "weatherRainTint", "weatherRainTintStrength", "weatherRainView",
		"weatherRainViewStrength", "weatherRainHeavier", "weatherRainHeavierLevel", "weatherFrostFlat", "weatherRainLensFlat",
		"weatherFrostStrength", "weatherRainLensStrength", "weatherLightningStrength",
		"tintPreviewHour", "zoneTints", "timePhaseStrength" },
	cvars = { "horizonStart", "farclip", "weatherDensity" },
	-- (The rows' rules SetRule changed: yours back. "<nil>": the kit's mark for none.)
	putBack = function(extra)
		local n = 0
		for key, rule in pairs(extra) do
			local row = type(key) == "string" and key:match("^rule:(.+)$")
			if row then
				ns.db.frameRules = ns.db.frameRules or {}
				ns.db.frameRules[row] = rule ~= "<nil>" and rule or nil
				n = n + 1
			end
		end
		if ns.RefreshTint then ns.RefreshTint() end
		return n .. " row rule(s) put back"
	end,
	context = function()
		local w = ns.GetWeatherDebug and ns.GetWeatherDebug() or {}
		return ("atmosphere loaded %s, weather here %s (%s), indoors %s, place %s"):format(
			tostring(ns.ModuleLoaded and ns.ModuleLoaded("atmosphere")), tostring(w.kindName or w.kind),
			tostring(w.intensity), tostring(w.indoors), tostring(ns.GetPlaceType and ns.GetPlaceType()))
	end,
	steps = {
		{ key = "page", title = "Screen Effects page opened", seconds = 3, run = function(r)
			if not (ns.PreviewEffect and ns.OpenOptions) then
				return r:Fail("no previews: Atmosphere isn't loaded")
			end
			r:Set("visualEffects", true)
			r:Set("vignette", true)
			r:Set("innGlow", true)
			r:Set("depthOfField", true)
			-- (The weather's row and sliders moved to the Weather icon: none here.
			-- The vignette's, glow's and haze's to the Screen Effects icon,
			-- 2026-12-06, the user: at General's bottom "looks odd". Its
			-- controls are made on first open: made now, to list them.)
			local canvases = ns.settingsCanvases or {}
			if ns.MakeLazyPages then
				ns.MakeLazyPages("atmosphere test", { { canvas = canvases["Screen Effects"] }, { canvas = canvases.Effects } })
			end
			-- (Its slider shows while its effect is on: UI/CardKit.lua.)
			r:Set("vignetteStrength", 0.5)
			r:Set("innGlowAmount", 0.02)
			r:Set("dofScale", 0.5)
			local P = Cards("Screen Effects")
			if not P then return r:Fail("no Screen Effects page") end
			local sliders = ns.effectSliders or {}
			Page(r, "Screen Effects", "Screen Effects page", { { "picture", P.pictureFrame }, { "its eye", P.pictureFrame.eye },
				{ "vignette slider", sliders.vignette }, { "glow slider", sliders.inn }, { "haze slider", sliders.haze } })
			-- (Each on the new page's canvas, none on General's.)
			local function On(frame, canvas)
				while frame do
					if frame == canvas then return true end
					frame = frame:GetParent()
				end
				return false
			end
			local mine, onGeneral = 0, 0
			for _, slider in pairs(sliders) do
				if On(slider, canvases["Screen Effects"]) then mine = mine + 1 end
				if On(slider, canvases.Effects) then onGeneral = onGeneral + 1 end
			end
			r:Verdict(mine == 3 and onGeneral == 0, ("Screen Effects holds %d of 3 sliders, %d left on General"):format(mine, onGeneral))
			-- (General: its cards, a Screen Effects card among them.)
			Page(r, "Effects", "Atmosphere General page", {})
			local cards = ns.hubCardsMade and ns.hubCardsMade.Atmosphere
			local card
			for _, each in ipairs(cards and cards.cards or {}) do
				if each.entry and each.entry.open == "Screen Effects" then card = each end
			end
			r:Verdict(card ~= nil and card:IsVisible(), "General's cards: a Screen Effects card shown " ..
				tostring(card ~= nil and card:IsVisible()))
		end },
		-- (Its Enable Page, 2026-12-06, the user: its card had no on/off dot as
		-- the other pages'. In CineMode, the three rows on Always: wanted with
		-- the page on, none with it off; its card's dot follows.)
		{ key = "pageswitch", title = "Screen Effects' Enable Page, in CineMode", seconds = 10, run = function(r)
			r:Set("visualEffects", true)
			for _, effect in ipairs({ "vignette", "inn", "haze" }) do
				SetRule(r, "effect:" .. effect, "")
				r:Set(effect .. "Always", true)
			end
			r:Set("vignette", true)
			r:Set("innGlow", true)
			r:Set("depthOfField", true)
			local function Card()
				for _, page in ipairs(ns.HubCardPages("Atmosphere") or {}) do
					if page.name == "Screen Effects" then return page end
				end
			end
			local function All(want)
				local w = ns.effectWanted or {}
				return w.vignette == want and w.inn == want and w.haze == want
			end
			local function Wanted()
				local w = ns.effectWanted or {}
				return ("vignette %s, glow %s, haze %s"):format(tostring(w.vignette), tostring(w.inn), tostring(w.haze))
			end
			CineOn(r)
			r:Set("screenEffectsPage", true)
			r:Verdict(Until(r, 3, function() return All(true) end), "page on: all three wanted: " .. Wanted())
			local card = Card()
			r:Verdict(card and card.hasSwitch and card.on, ("its card: a switch %s, on %s"):format(
				tostring(card and card.hasSwitch), tostring(card and card.on)))
			r:Set("screenEffectsPage", false)
			if ns.RefreshTint then ns.RefreshTint() end
			r:Verdict(Until(r, 3, function() return All(false) end), "page off: none wanted: " .. Wanted())
			card = Card()
			r:Verdict(card and card.hasSwitch and not card.on, ("its card: on %s (off wanted)"):format(
				tostring(card and card.on)))
			-- (As a player gets there: from the page, then General, whose showing
			-- paints the dots. Run qe953 opened General while it was already up,
			-- no OnShow: its shot kept the green dot while the verdict read off.)
			ns.OpenOptions("Screen Effects")
			r:Sleep(0.3)
			ns.OpenOptions("Effects")
			r:Sleep(0.5)
			-- (The dot as drawn, not the page's state: the texture it shows.)
			local holder = ns.hubCardsMade and ns.hubCardsMade.Atmosphere
			local dot = holder and holder.dots and holder.dots["Screen Effects"]
			local shown = dot and dot:GetTexture()
			-- (The off dot as GetTexture gives it back: a file id on some clients, not the path.)
			local probe = UIParent:CreateTexture()
			probe:SetTexture(ns.HUB_DOTS and ns.HUB_DOTS[false])
			local off = probe:GetTexture()
			probe:Hide()
			-- (A compact row's pill: off when its painted state is false.)
			local drawnOff = dot and (dot.painted == false or (shown ~= nil and shown == off))
			r:Verdict(dot ~= nil and dot:IsVisible() and drawnOff,
				("its card's dot drawn off: %s (off is %s)"):format(tostring(shown), tostring(off)))
			r:Shot("General, Screen Effects off", { behind = _G.SettingsPanel or UIParent })
			r:Set("screenEffectsPage", true)
			CineOff(r)
		end },
		{ key = "weatherpage", title = "Weather page opened", seconds = 3, run = function(r)
			-- (Its controls are made on first open, Options.lua's lazyPages: made now, to list them.)
			r:Set("weatherPage", true)
			r:Set("weatherRainOn", true)
			r:Set("weatherRainTint", true)
			r:Set("weatherRainTintStrength", 0.5)
			r:Set("weatherRainView", true)
			r:Set("weatherRainViewStrength", 0.5)
			local P = Cards("Weather")
			if not P then return r:Fail("no Weather page") end
			P.Open(P.weatherRows.Rain, true)
			local wanted = { { "picture", P.pictureFrame }, { "its eye", P.pictureFrame.eye },
				{ "color slider", P.controls.weatherRainTintStrength } }
			if C_Weather and C_Weather.GetCurrentWeather and GetCVar("horizonStart") ~= nil then
				wanted[#wanted + 1] = { "shorter view slider", P.controls.weatherRainViewStrength }
			end
			Page(r, "Weather", "Weather page", wanted)
		end },
		-- (The Weather Style page's look, on Weather's own since 2026-12-26; its old name opens it.)
		{ key = "stylepage", title = "Weather's picture and colors, by the old Weather Style page's name", seconds = 4, run = function(r)
			r:Set("weatherPage", true)
			r:Set("weatherRainOn", true)
			r:Set("weatherRainTint", true)
			r:Set("weatherRainTintStrength", 0.5)
			local P = Cards("Weather")
			if not P then return r:Fail("no Weather page") end
			-- (More with every line closed: with Rain open too, Fade in was past the window's edge, qfd23.)
			P.Open(P.weatherRows.Rain, false)
			P.moreOpen = true
			P.Layout()
			Page(r, "Weather Style", "Weather page, More open", { { "fade in", P.controls.weatherBlendTime } })
			P.moreOpen = false
			P.Open(P.weatherRows.Rain, true)
			P.Layout()
			Page(r, "Weather Style", "Weather page, Rain open", { { "rain color", P.controls.weatherRainR } })
			P.pictureFrame.Stop()
			local red, _, blue = P.pictureFrame.scene:GetVertexColor()
			r:Verdict(ns.noRealLayout or (red and (red < 0.99 or blue < 0.99)),
				("the picture is tinted for %s: %s, %s"):format(tostring(P.Sky()), tostring(red), tostring(blue)))
			P.Open(P.weatherRows.Rain, false)
			P.moreOpen = false
			P.Layout()
		end },
		{ key = "vignette", title = "vignette preview, out of CineMode", seconds = 10, run = function(r)
			r:Verdict(not (ns.IsCineModeOn and ns.IsCineModeOn()), "CineMode off")
			for _, strength in ipairs({ 0.05, 0.5 }) do
				r:Set("vignetteStrength", strength)
				ns.RefreshTint()
				ns.PreviewEffect("vignette")
				local want = ns.VignetteAlpha(strength)
				local seen = Until(r, 2, function() return Near(Drawn().vignette, want) end)
				r:Verdict(seen and _G.CinematicTint and _G.CinematicTint:IsShown(), ("%d%%: drawn %s, wanted %.2f"):format(
					strength * 100, tostring(Drawn().vignette), want))
				r:Shot(("vignette %d%%"):format(strength * 100))
			end
			local gone = Until(r, ns.EFFECT_PREVIEW_SECONDS + (ns.FadeOutTime() or 1) + 3,
				function() return (Drawn().vignette or 0) == 0 end)
			r:Verdict(gone, "gone again after the preview (out of CineMode): " .. tostring(Drawn().vignette))
		end },
		{ key = "weather", title = "weather previews", seconds = 12, run = function(r)
			for _, each in ipairs(ns.PreviewWeatherTypes()) do
				local kind, label, color = each[1], each[2], each[3]
				ns.PreviewEffect("weather", 4, kind)
				local want = { 1 - (1 - color[1]) * 0.5, 1 - (1 - color[2]) * 0.5, 1 - (1 - color[3]) * 0.5 }
				local seen = Until(r, 2, function()
					local d = Drawn()
					return Near(d.wr, want[1]) and Near(d.wg, want[2]) and Near(d.wb, want[3])
				end)
				local d = Drawn()
				r:Verdict(seen, ("%s: drawn %s %s %s, wanted %.2f %.2f %.2f"):format(label, tostring(d.wr), tostring(d.wg),
					tostring(d.wb), want[1], want[2], want[3]))
				r:Shot("weather " .. label)
			end
			ns.StopEffectPreview()
		end },
		{ key = "inn", title = "inn glow preview, Tint page off", seconds = 6, run = function(r)
			r:Set("innGlowAmount", 0.1)
			for _, key in ipairs({ "tintPage", "tintStyle", "tintColorOn" }) do r:Set(key, false) end -- (the whole tint)
			ns.RefreshTint()
			ns.PreviewEffect("inn", 4)
			local seen = Until(r, 2, function() return Near(Drawn().glow, 0.1) end)
			r:Verdict(seen, ("glow drawn %s, wanted 0.10 (the tint's own level %s)"):format(tostring(Drawn().glow),
				tostring(Drawn().level)))
			r:Shot("inn glow")
			ns.StopEffectPreview()
		end },
		{ key = "viewdist", title = "view distance preview", seconds = 8, run = function(r)
			if not ns.PreviewRainView or GetCVar("horizonStart") == nil then
				return r:Skip("no view distance setting on this client")
			end
			r:Set("weatherRainOn", true)
			r:Set("weatherRainView", true)
			r:Set("weatherRainViewStrength", 0.5)
			local before = tonumber(GetCVar("horizonStart"))
			ns.PreviewRainView(3)
			local during = tonumber(GetCVar("horizonStart"))
			r:Verdict(before and during and (during < before or before <= 400),
				("horizonStart %s before, %s previewing"):format(tostring(before), tostring(during)))
			local back = Until(r, 6, function() return tonumber(GetCVar("horizonStart")) == before end)
			r:Verdict(back, "back to " .. tostring(before) .. ": " .. tostring(GetCVar("horizonStart")))
		end },
		{ key = "haze", title = "haze preview: one strength, a pale mist you can see", seconds = 5, run = function(r)
			-- (One Haze strength, 0-100% in 1% steps, 0 to start with, since
			-- 2026-11-23: "haze seems to be doing nothing", "increments of 1%",
			-- "default should be 0". And a pale mist, not mid-grey: the screen's
			-- edge measured brighter with it than without.)
			r:Verdict(ns.DEFAULTS.dofScale == 0, "Haze strength 0 to start with: " .. tostring(ns.DEFAULTS.dofScale))
			ns.OpenOptions("Screen Effects")
			r:Sleep(0.3)
			local slider = ns.effectSliders and ns.effectSliders.haze
			local step = slider and slider.GetValueStep and slider:GetValueStep()
			r:Verdict(ns.noRealLayout or step == 1, "Haze strength moves in 1% steps: " .. tostring(step))
			-- (Its file found: a path naming "Cinematic" found nothing in the dev
			-- copy's CinematicDev folder, and the haze drew nothing at any strength
			-- while its alpha read right, 2026-11-23.)
			r:Verdict(ns.noRealLayout or ns.focusTextureLoaded == true,
				"the haze's texture loaded: " .. tostring(ns.focusTextureLoaded))
			local function Edge()
				local frame = _G.CinematicFocus
				return frame and frame:IsShown() and ns.FocusAlphaNow() or 0
			end
			-- (Stopped, not ns.FocusDemo(): with none showing that starts a 30
			-- second one, the haze left up after this step, run 3.)
			ns.FocusDemoStop()
			r:Sleep(1)
			r:Verdict(not ns.FocusDemoRunning(), "no haze demo running after a stop")
			r:Shot("no haze")
			r:Set("dofScale", 0.6)
			ns.FocusPreview(0.6)
			r:Sleep(0.4)
			-- (Offline its loop doesn't tick: only the preview's start judged there.)
			r:Verdict(ns.FocusDemoRunning() and (ns.noRealLayout or Near(Edge(), 0.6)),
				("previewing 60%%: haze drawn %.3f"):format(Edge()))
			r:Shot("haze 60%")
			ns.FocusDemoStop()
			r:Verdict(not ns.FocusDemoRunning(), "stopped: no haze demo left running")
		end },
		{ key = "colors", title = "Weather Style colors and blend time", seconds = 4, run = function(r)
			r:Set("visualEffects", true)
			r:Set("weatherStyle", true)
			r:Set("weatherRainOn", true)
			r:Set("weatherRainTint", true)
			r:Set("weatherRainTintStrength", 1)
			r:Set("weatherRainR", 0.3)
			r:Set("weatherRainG", 0.5)
			r:Set("weatherRainB", 1)
			r:Set("weatherBlendTime", 2)
			ns.PreviewEffect("weather", 3, ns.WeatherTypeOf("Rain"))
			local seen = Until(r, 2, function() local d = Drawn() return Near(d.wr, 0.3) and Near(d.wg, 0.5) end)
			r:Verdict(seen, ("your rain color drawn: %s %s %s, wanted 0.30 0.50 1.00"):format(tostring(Drawn().wr),
				tostring(Drawn().wg), tostring(Drawn().wb)))
			r:Verdict(ns.WeatherBlendTime() == 2, "blend time yours: " .. tostring(ns.WeatherBlendTime()))
			r:Set("weatherStyle", false)
			ns.RefreshTint()
			local builtIn = Until(r, 2, function() return Near(Drawn().wr, 0.62) end)
			r:Verdict(builtIn and ns.WeatherBlendTime() == 8, ("page off: the built-in rain %s, blend %s"):format(
				tostring(Drawn().wr), tostring(ns.WeatherBlendTime())))
			r:Set("weatherStyle", true) -- (left off, the steps after faded over 8 seconds whatever was set, qfd23)
			ns.StopEffectPreview()
		end },
		-- (The Preview buttons went 2026-12-26: the picture's eye plays it there, a dragged slider over the world.)
		{ key = "buttons", title = "the picture's eye plays and stops", seconds = 5, run = function(r)
			r:Set("screenEffectsPage", true)
			local P = Cards("Screen Effects")
			if not P then return r:Fail("no Screen Effects page") end
			ns.OpenOptions("Screen Effects")
			r:Sleep(0.5)
			local picture = P.pictureFrame
			if not picture.eye then return r:Fail("no eye on the picture") end
			local function Click() picture.eye:GetScript("OnClick")(picture.eye, "LeftButton") end
			Click()
			r:Sleep(0.4)
			r:Verdict(picture.Playing(), "the eye clicked: the picture plays")
			Click()
			r:Sleep(0.4)
			r:Verdict(not picture.Playing(), "again: it stopped")
		end },
		-- (The user, 2026-11-23: "i have it on always. yet its not showing",
		-- at 90% in CineMode, nothing at the corners; out of CineMode the
		-- preview's screenshots were dark at the edges. Your own settings, no
		-- preview, out of CineMode and then in it, everything between the
		-- setting and the screen read back each time.)
		{ key = "live", title = "your vignette as set, out of CineMode then in it", seconds = 16, run = function(r)
			ns.StopEffectPreview()
			local db = ns.db
			local function Probe(label)
				local frame = _G.CinematicTint
				local wanted = ns.effectWanted and ns.effectWanted.vignette
				local drawn = Drawn().vignette
				r:Log(("%s: CineMode %s (lastCinematic %s), wanted %s, row now %s, drawn %s (wanted %.2f)"):format(label,
					tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ns.lastCinematic), tostring(wanted),
					tostring(ns.RowOnNow and ns.RowOnNow("effect:vignette", db.vignetteAlways, true)), tostring(drawn),
					ns.VignetteAlpha(db.vignetteStrength)))
				r:Log(("%s: frame shown %s, visible %s, alpha %s, effective %s, strata %s level %s, parent %s, scale %s, "
					.. "size %.0fx%.0f"):format(label, tostring(frame and frame:IsShown()), tostring(frame and frame:IsVisible()),
					tostring(frame and frame:GetAlpha()), tostring(frame and frame:GetEffectiveAlpha()),
					tostring(frame and frame:GetFrameStrata()), tostring(frame and frame:GetFrameLevel()),
					tostring(frame and frame:GetParent() and (frame:GetParent():GetName() or "unnamed")),
					tostring(frame and frame:GetEffectiveScale()), frame and frame:GetWidth() or 0, frame and frame:GetHeight() or 0))
				local pieces = {}
				-- (Every region of the tint frame shown with some alpha: the game gives
				-- a texture's file as a number, so it can't be told by name.)
				for _, region in ipairs(frame and { frame:GetRegions() } or {}) do
					-- ("x and f()" keeps f's first value only: the alpha is its fourth.)
					local a = 0
					if region.GetVertexColor then a = select(4, region:GetVertexColor()) or 0 end
					if region:IsShown() and a > 0 then
						pieces[#pieces + 1] = ("%.0fx%.0f a%.2f vis %s alpha %s"):format(region:GetWidth() or 0,
							region:GetHeight() or 0, a or 0, tostring(region:IsVisible()), tostring(region:GetAlpha()))
					end
				end
				r:Log(("%s: pieces shown with alpha %d: %s"):format(label, #pieces, table.concat(pieces, "; ")))
				local bars = _G.CinematicLetterbox
				r:Log(("%s: letterbox shown %s, strata %s level %s, parent %s"):format(label, tostring(bars and bars:IsShown()),
					tostring(bars and bars:GetFrameStrata()), tostring(bars and bars:GetFrameLevel()),
					tostring(bars and bars:GetParent() and (bars:GetParent():GetName() or "unnamed"))))
				return wanted, drawn, frame and frame:IsVisible(), #pieces
			end
			r:Log(("off once for everyone (vignetteOffV1): %s"):format(tostring(db.vignetteOffV1)))
			r:Log(("settings: visualEffects %s, vignette %s, vignetteAlways %s, vignetteStrength %s, outsideCineVignette %s"):format(
				tostring(db.visualEffects), tostring(db.vignette), tostring(db.vignetteAlways), tostring(db.vignetteStrength),
				tostring(db.outsideCineVignette)))
			local should = db.visualEffects and db.vignette and (db.vignetteStrength or 0) > 0
			local want = ns.VignetteAlpha(db.vignetteStrength)
			r:Sleep(3)
			local wanted, drawn, visible, pieces = Probe("out of CineMode")
			if db.outsideCineVignette then
				r:Verdict(should and (wanted and Near(drawn, want) and visible and pieces >= 8) or (not should and (drawn or 0) == 0),
					("out of CineMode: wanted %s, drawn %s, visible %s, %d pieces"):format(tostring(wanted), tostring(drawn),
					tostring(visible), pieces))
			end
			r:Shot("your vignette, out of CineMode")
			-- In CineMode (the kit keeps it off: left alone for this step).
			r.def.cineMode = true
			if not (ns.IsCineModeOn and ns.IsCineModeOn()) and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
			Until(r, 6, function() return ns.lastCinematic end)
			r:Sleep(3)
			wanted, drawn, visible, pieces = Probe("in CineMode")
			r:Verdict(should and (wanted and Near(drawn, want) and visible and pieces >= 8) or (not should and (drawn or 0) == 0),
				("in CineMode: wanted %s, drawn %s, visible %s, %d pieces"):format(tostring(wanted), tostring(drawn),
				tostring(visible), pieces))
			r:Shot("your vignette, in CineMode")
			ns.PreviewEffect("vignette", 3)
			r:Sleep(0.5)
			Probe("in CineMode, previewing")
			r:Shot("vignette preview, in CineMode")
			ns.StopEffectPreview()
			if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
			r.def.cineMode = nil
		end },
		-- (The user, 2026-11-23: "the inn glow and camera haze effects also need
		-- to be tested to make sure the slider works", and each got a Show in
		-- row. Then (the user: "just call it glow and make the default show in
		-- only in Inns, same thing with camera haze") Glow and Haze, their rows
		-- starting from rules: in an inn, the camera modes. In CineMode, no
		-- preview, nothing faked: the row's Always on, each slider moved as a
		-- drag moves it, drawn where you stand; Always off, the row's own rule:
		-- gone, out of an inn and a camera mode.)
		{ key = "innslider", title = "Glow slider and row, in CineMode", seconds = 20, run = function(r)
			r:Set("visualEffects", true)
			r:Set("innGlow", true)
			local rule = ns.db.frameRules and ns.db.frameRules["effect:inn"]
			r:Log(("Glow's rule: %q (to start with %q); here: %s, indoors %s"):format(tostring(rule),
				tostring(ns.RULE_DEFAULTS["effect:inn"]), tostring(ns.GetPlaceType()), tostring(IsIndoors())))
			-- (A rule decides over the row's ticks: cleared, as a player would, for
			-- Always to show it everywhere; put back after, putBack below.)
			SetRule(r, "effect:inn", "")
			r:Set("innAlways", true)
			CineOn(r)
			ns.OpenOptions("Screen Effects")
			r:Sleep(0.5)
			local slider = ns.effectSliders and ns.effectSliders.inn
			if not slider then return r:Fail("no Glow slider") end
			for _, value in ipairs({ 10, 40 }) do
				slider:SetValue(value) -- (as a drag: its preview starts, then ends here)
				ns.StopEffectPreview()
				local seen = Until(r, 6, function() return Near(Drawn().glow, value / 100) end)
				r:Verdict(seen, ("Always, slider at %d%%: glow drawn %s, wanted %.2f (row wanted %s)"):format(value,
					tostring(Drawn().glow), value / 100, tostring(ns.effectWanted and ns.effectWanted.inn)))
				r:Shot(("glow %d%%"):format(value))
			end
			r:Set("innAlways", false)
			SetRule(r, "effect:inn", ns.RULE_DEFAULTS["effect:inn"])
			ns.RefreshTint()
			local inInn = ns.GetPlaceType() == "inn" and IsIndoors()
			local gone = Until(r, 6, function() return (Drawn().glow or 0) == 0 end)
			r:Verdict(inInn or (gone and ns.effectWanted.inn == false),
				("Always off, its rule out of an inn: glow drawn %s, row wanted %s%s"):format(tostring(Drawn().glow),
				tostring(ns.effectWanted.inn), inInn and " (you're in an inn: not judged)" or ""))
			CineOff(r)
		end },
		{ key = "hazeslider", title = "Haze slider and row, in CineMode", seconds = 20, run = function(r)
			r:Set("visualEffects", true)
			r:Set("depthOfField", true)
			r:Log(("Haze's rule: %q (to start with %q); camera mode now %s"):format(
				tostring(ns.db.frameRules and ns.db.frameRules["effect:haze"]), tostring(ns.RULE_DEFAULTS["effect:haze"]),
				tostring(ns.CameraMode())))
			SetRule(r, "effect:haze", "")
			r:Set("hazeAlways", true)
			CineOn(r)
			ns.OpenOptions("Screen Effects")
			r:Sleep(0.5)
			local slider = ns.effectSliders and ns.effectSliders.haze
			if not slider then return r:Fail("no Haze slider") end
			for _, value in ipairs({ 30, 80 }) do
				slider:SetValue(value) -- (as a drag: its 3 second preview, then the row's own)
				local want = value / 100 -- (one strength everywhere since 2026-11-23)
				r:Sleep(3.5)
				local seen = Until(r, 4, function() return Near(ns.FocusAlphaNow(), want) end)
				r:Verdict(seen and not ns.FocusDemoRunning(), ("Always, slider at %d%%: haze drawn %.3f, wanted %.3f (camera mode %s, row wanted %s)"):format(
					value, ns.FocusAlphaNow(), want, tostring(ns.CameraMode()), tostring(ns.effectWanted and ns.effectWanted.haze)))
				r:Shot(("haze %d%%"):format(value))
			end
			r:Set("hazeAlways", false)
			SetRule(r, "effect:haze", ns.RULE_DEFAULTS["effect:haze"])
			local gone = Until(r, 4, function() return ns.FocusAlphaNow() == 0 end)
			r:Verdict(gone and ns.effectWanted.haze == false, ("Always off, its rule out of a camera mode: haze drawn %.3f, row wanted %s"):format(
				ns.FocusAlphaNow(), tostring(ns.effectWanted.haze)))
			CineOff(r)
		end },
		-- (The rules' world words, 2026-11-23: each as the rules read it now
		-- against the game's own answers, nothing to do; then the rule editor
		-- opened on the Haze row (its rule kept: Close saves nothing here), the
		-- World and Travel lines' buttons there, inside it, none on another.)
		{ key = "worldwords", title = "world words: weather, time, under water, fast", seconds = 5, run = function(r)
			local f = ns.RuleFactsAll(false) -- (every word, a rule naming it or not)
			local raw = C_Weather and C_Weather.GetCurrentWeather and C_Weather.GetCurrentWeather()
			local hour, minute = ns.TintParts.GetClockTime()
			local speed = ns.PlayerSpeedNow()
			r:Log(("game: weather type %s, intensity %s, indoors %s, submerged %s, speed %.1f, clock %s:%02d (%s)"):format(
				tostring(raw and raw.type), tostring(raw and raw.intensity), tostring(IsIndoors()), tostring(IsSubmerged()),
				speed, tostring(hour), tonumber(minute) or 0, tostring(ns.db.tintClock or "game")))
			local words = {}
			for _, word in ipairs({ "rain", "snow", "sandstorm", "storm", "weather", "dawn", "day", "dusk", "night",
				"underwater", "fast" }) do
				words[#words + 1] = word .. "=" .. tostring(f[word])
			end
			r:Log("words: " .. table.concat(words, " "))
			local kind, intensity = ns.WeatherNow()
			local time = ns.TimeOfDayWord()
			local ok = f.rain == (kind == "rain") and f.snow == (kind == "snow") and f.sandstorm == (kind == "sandstorm")
				and f.weather == (kind ~= nil) and f.storm == (kind == "rain" and intensity >= 0.6)
				and f[time] == true and f.underwater == (IsSubmerged() and true or false)
				and f.fast == (not f.taxi and speed >= 12)
			local times = (f.dawn and 1 or 0) + (f.day and 1 or 0) + (f.dusk and 1 or 0) + (f.night and 1 or 0)
			r:Verdict(ok and times == 1, ("the words match the game's answers (weather %s, time %s)"):format(
				tostring(kind), tostring(time)))
			-- (storm = heavy rain only, 2026-11-24: a player's light-looking snow
			-- read 0.995 and brought Lightning's thunder. The game's weather
			-- stood in for each reading, put back right after.)
			if not r:Proven("storm heavy rain only: queue qe5fd 2026-11-24, snow 0.995 false, rain 0.9 true") then
			local realWeather = ns.WeatherNow
			local stormFor = {}
			for _, case in ipairs({ { "snow", 0.995 }, { "rain", 0.9 }, { "rain", 0.3 } }) do
				ns.WeatherNow = function() return case[1], case[2] end
				r:Sleep(0.6) -- (the facts are held up to 0.5 s, FACTS_SLOW_HOLD)
				local okFacts, facts = pcall(ns.RuleFactsAll, false)
				stormFor[#stormFor + 1] = okFacts and facts and facts.storm
			end
			ns.WeatherNow = realWeather
			r:Verdict(stormFor[1] == false and stormFor[2] == true and stormFor[3] == false,
				("storm: snow 0.995 %s, rain 0.9 %s, rain 0.3 %s (want false, true, false)"):format(
				tostring(stormFor[1]), tostring(stormFor[2]), tostring(stormFor[3])))
			end
			-- The editor: opened on the Haze row with a stand-in that saves nothing.
			ns.OpenOptions("Screen Effects")
			r:Sleep(0.5)
			local rule = ns.db.frameRules and ns.db.frameRules["effect:haze"] or ""
			-- (A stand-in row: what the editor asks of one, each doing nothing.
			-- Without SetText, typing focus calling it raised an error, run 1.)
			ns.OpenRuleEditor({ key = "effect:haze", label = ns.L["Haze"], Text = function() return rule end,
				SetText = function() end, ResetToGrid = function() end, Close = function() end })
			r:Sleep(0.6)
			local editor = _G.CinematicRuleEditor
			if not editor or not editor:IsShown() then return r:Fail("the rule editor didn't open") end
			local lines = {}
			for _, group in ipairs(ns.RulePieces()) do
				if group[1] == ns.L["World"] or group[1] == ns.L["Travel"] then
					for _, piece in ipairs(group[3]) do
						lines[#lines + 1] = piece[1]
					end
				end
			end
			-- (The editor shows one category's words at a time since 0fac41f,
			-- 2026-11-25: each category shown in turn, as a click would, and its
			-- World and Travel buttons judged while they're on screen.)
			-- (Its word buttons: editor.wordButtons, each its word at b.it.entry.w,
			-- as Dev/MouseWordsTest.lua reads them.)
			local wanted = {}
			for _, word in ipairs(lines) do wanted[word] = true end
			local found, cut, covered = {}, 0, 0
			local function Walk()
				for _, b in pairs(editor.wordButtons or {}) do
					local word = b.it and b.it.entry and b.it.entry.w
					if word and wanted[word] and not found[word] and b:IsVisible() then
						found[word] = b
						if b.text and not ns.noRealLayout and b.text:IsTruncated() == true then cut = cut + 1 end
						local hits = r:Overlaps(b, editor)
						if #hits > 0 then
							covered = covered + 1
							r:Log(word .. " covers: " .. table.concat(hits, ", "))
						end
					end
				end
			end
			for _, cat in ipairs(ns.RuleCatalog()) do
				if not cat.units and editor.ShowCategory then
					editor.ShowCategory(cat.key)
					Walk()
				end
			end
			local missing = {}
			for _, word in ipairs(lines) do
				if not found[word] then missing[#missing + 1] = word end
			end
			r:Verdict(#missing == 0 and cut == 0 and covered == 0,
				("editor's World and Travel lines: %d of %d buttons, %d cut short, %d with something over them%s"):format(
				#lines - #missing, #lines, cut, covered, #missing > 0 and (" (missing " .. table.concat(missing, ", ") .. ")") or ""))
			local storm = found.storm
			local stormText = storm and (storm.text and storm.text:GetText() or storm.GetText and storm:GetText())
			r:Verdict(tostring(stormText or ""):find(ns.L["Storm (heavy rain)"], 1, true) ~= nil,
				"the World line's storm button reads " .. ns.L["Storm (heavy rain)"])
			r:Shot("rule editor: World line", { behind = editor })
			editor:Hide()
		end },
		-- (The Weather page's screen effects, 2026-11-23, WeatherFX.lua: their
		-- textures found, the page's new rows and sliders shown whole; then in
		-- CineMode each row's rule cleared and Always on, as a player would to
		-- have it now, its slider moved as a drag does: frost and rain drawn at
		-- that strength, lightning flashing (with thunder, if one is known),
		-- the game's weatherDensity held at its level, and put back after.)
		{ key = "weatherfx", title = "Weather page: frost, rain on the lens, lightning, heavier weather", seconds = 30,
			run = function(r)
			-- (First: none of it on screen with every strength 0, as after a
			-- /reload or a reset: textures left shown as made covered the screen,
			-- the user 2026-11-23, Reset Settings didn't clear them.)
			local on = {}
			for name, tex in pairs(ns.weatherFxTextures or {}) do
				if tex:IsShown() and (tex:GetAlpha() or 0) > 0 then on[#on + 1] = name end
			end
			local db0 = ns.db
			local zero = (db0.weatherFrostStrength or 0) == 0 and (db0.weatherRainLensStrength or 0) == 0
				and (db0.weatherLightningStrength or 0) == 0
			if zero then
				r:Verdict(#on == 0, ("strengths 0: nothing of it on screen (%s)"):format(#on == 0 and "none" or table.concat(on, ", ")))
				r:Shot("no weather effects")
			else
				r:Log(("strengths set (yours): on screen %s"):format(#on == 0 and "none" or table.concat(on, ", ")))
			end
			local loaded = ns.weatherFxLoaded or {}
			r:Verdict(ns.noRealLayout or (loaded.frost == true and loaded.drops == true and loaded.streaks == true),
				("textures found: frost %s, drops %s, trails %s"):format(tostring(loaded.frost), tostring(loaded.drops),
				tostring(loaded.streaks)))
			r:Set("visualEffects", true)
			r:Set("weatherPage", true)
			-- (Each slider shows while its weather's open and its effect is on.)
			for fx, keys in pairs(ns.WEATHER_FX_KEYS) do
				r:Set(keys.on, true)
				r:Set(keys.switch, true)
				r:Set(keys.strength, fx == "density" and 2 or 0.4)
			end
			local P = Cards("Weather")
			if not P then return r:Fail("no Weather page") end
			for name, effects in pairs({ Rain = { "rainlens", "lightning", "density" }, Snow = { "frost" } }) do
				P.Open(P.weatherRows[name], true)
				local wanted = {}
				for _, fx in ipairs(effects) do wanted[#wanted + 1] = { fx .. " slider", P.controls[ns.WEATHER_FX_KEYS[fx].strength] } end
				Page(r, "Weather", "Weather page, " .. name .. " open", wanted)
			end
			P.pictureFrame.Stop()
			for _, keys in pairs(ns.WEATHER_FX_KEYS) do r:Set(keys.strength, 0) end
			-- In CineMode, with the weather made up (ns.WeatherNow): each in its own weather, as set in the heaviest, half
			-- of it in one half as heavy, gone in clear skies.
			r:Set("weatherStyle", true)
			r:Set("weatherBlendTime", 1)
			r:Set("weatherOldFades", false)
			r:Verdict(ns.WeatherBlendTime() == 1, "Fade in is the 1 second set: " .. tostring(ns.WeatherBlendTime()))
			CineOn(r)
			local drawn = ns.weatherFxDrawn or {}
			local realNow, sky = ns.WeatherNow, {}
			ns.WeatherNow = function() return sky[1], sky[2] end
			for _, fx in ipairs({ { "frost", "snow", 0.6 }, { "rainlens", "rain", 0.5 } }) do
				local keys = ns.WEATHER_FX_KEYS[fx[1]]
				r:Set(keys.flat, false)
				r:Set(fx[1] .. "Always", false)
				SetRule(r, "effect:" .. fx[1], ns.RULE_DEFAULTS["effect:" .. fx[1]])
				local slider = P.controls[keys.strength]
				-- (As a drag: its 3 second preview first.)
				slider:SetValue(10)
				slider:SetValue(fx[3] * 100)
				local function Value() return fx[1] == "frost" and drawn.frost or drawn.streaks / 0.45 end
				for _, case in ipairs({ { fx[2], 1, fx[3] }, { fx[2], 0.5, fx[3] / 2 }, { nil, nil, 0 } }) do
					sky[1], sky[2] = case[1], case[2]
					r:Sleep(4.5)
					r:Verdict(Near(Value(), case[3]), ("%s at %d%%, %s %s: drawn %.2f, wanted %.2f (row wanted %s)"):format(fx[1],
						fx[3] * 100, tostring(case[1] or "clear"), tostring(case[2] or ""), Value() or -1, case[3],
						tostring(ns.effectWanted and ns.effectWanted[fx[1]])))
					if case[2] == 1 then r:Shot(fx[1] .. " " .. fx[3] * 100 .. "%") end
				end
				r:Set(keys.strength, 0)
			end
			-- Lightning: its preview flashes every few seconds.
			r:Set("weatherLightningStrength", 0.8)
			local before = ns.lightningFlashes or 0
			ns.WeatherFxPreview("lightning", 6)
			local brightest = 0
			for _ = 1, 30 do
				r:Sleep(0.2)
				brightest = math.max(brightest, drawn.flash or 0)
			end
			local thunder = ns.thunderPlayed
			r:Verdict((ns.lightningFlashes or 0) - before >= 2 and brightest > 0.3,
				("lightning: %d flashes in 6 seconds, brightest %.2f; thunder %s"):format((ns.lightningFlashes or 0) - before,
				brightest, thunder and ("file " .. tostring(thunder.file) .. ", played " .. tostring(thunder.willPlay)) or "none known"))
			r:Set("weatherLightningStrength", 0)
			-- Heavier weather: the game's density held at its level, put back after.
			local own = GetCVar("weatherDensity")
			sky[1], sky[2] = "rain", 1
			r:Set("weatherRainHeavierLevel", own == "1" and 3 or 1)
			r:Sleep(2.5)
			local held = GetCVar("weatherDensity")
			r:Set("weatherRainHeavierLevel", 0)
			r:Sleep(2.5)
			ns.WeatherNow = realNow
			local back = GetCVar("weatherDensity")
			r:Verdict(held == tostring(own == "1" and 3 or 1) and back == own,
				("heavier weather: yours %s, held %s, back to %s"):format(tostring(own), tostring(held), tostring(back)))
			CineOff(r)
		end },
		-- (The tint at its full strength out of an inn: it lifted by the Glow's
		-- switch alone, every tint at 40% everywhere, ba78ba3 till fixed, the
		-- user 2026-11-23: "this zone looked a lot darker". In CineMode where
		-- you stand: its strength with the Glow's row as it starts, then the
		-- row on (its rule cleared, Always), as in an inn: 40% of it.)
		{ key = "tintlift", title = "the tint at full strength out of an inn", seconds = 14, run = function(r)
			r:Set("visualEffects", true)
			r:Set("tintPage", true)
			r:Set("innGlow", true)
			CineOn(r)
			r:Sleep(4)
			local inInn = ns.GetPlaceType() == "inn" and IsIndoors()
			local before = ns.tintDrawn and ns.tintDrawn.strength or 0
			r:Log(("here: %s, indoors %s; Glow's row wanted %s; tint %s, strength %.3f"):format(tostring(ns.GetPlaceType()),
				tostring(IsIndoors()), tostring(ns.effectWanted and ns.effectWanted.inn),
				tostring(ns.tintDrawn and ns.tintDrawn.preset), before))
			r:Shot("tint, Glow's row as it starts")
			SetRule(r, "effect:inn", "")
			r:Set("innAlways", true)
			ns.RefreshTint()
			r:Sleep(4)
			local lifted = ns.tintDrawn and ns.tintDrawn.strength or 0
			r:Shot("tint, Glow's row on (as in an inn)")
			r:Verdict(inInn or (before > 0.05 and Near(lifted, before * 0.4)),
				("out of an inn the tint at %.3f; with the Glow's row on %.3f (wanted %.3f)%s"):format(before, lifted,
				before * 0.4, inInn and " (you're in an inn: not judged)" or ""))
			r:Set("innAlways", false)
			SetRule(r, "effect:inn", ns.RULE_DEFAULTS["effect:inn"])
			ns.RefreshTint()
			CineOff(r)
		end },
		-- (Holiday moods, 2026-12-10: the switch on the Tint page's Zones tab.
		-- The Menu Lab doesn't click the page's own tabs: drawn here.)
		{ key = "holidaypage", title = "Holiday moods on the Tint page's Zones tab", run = function(r)
			r:Set("styleGeneral", true)
			r:Set("tintStyle", true)
			r:Set("holidayMoods", false)
			local panel = _G.SettingsPanel or UIParent
			-- (Closed however the step ends: left open, it sat over step 20's
			-- tint shots, q2b4d.)
			local function Close()
				if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
			end
			-- (The Zones tab is a page of its own since 2026-12-18 ("Tint Zones"):
			-- opened again until its page shows, q2b4d's first open landed on
			-- Cinematic's main page.)
			local ok, err
			local canvas = ns.settingsCanvases and ns.settingsCanvases["Tint Zones"]
			for try = 1, 3 do
				ok, err = pcall(ns.OpenOptions, "Tint Zones")
				Until(r, 3, function() return canvas ~= nil and canvas:IsVisible() end)
				r:Log(("open %d: ok %s, the Zones page %s"):format(try, tostring(ok), tostring(canvas ~= nil and canvas:IsVisible())))
				if canvas and canvas:IsVisible() then break end
			end
			r:Verdict(ok, "the Tint Zones page opened" .. (ok and "" or (": " .. tostring(err))))
			r:Verdict(canvas ~= nil and canvas:IsVisible(), "its page shown")
			if not (canvas and canvas:IsVisible()) then r:Shot("the page shown instead", { behind = panel }) Close() return end
			r:Sleep(0.5)
			local check = FindUnder(panel, function(f) return f.searchLabel == "Holiday moods" end)
			r:Verdict(check ~= nil, "Holiday moods shown on the Zones tab")
			if not check then Close() return end
			local line
			for _, region in ipairs({ check:GetParent():GetRegions() }) do
				if region.GetText and type(region:GetText()) == "string"
					and (region:GetText():find("^On now") or region:GetText() == "Off." or region:GetText():find("^No holiday")) then
					line = region
				end
			end
			ScrollTo(check)
			r:Sleep(0.3)
			local hits = r:Overlaps(check, panel)
			r:Verdict(#hits == 0, "nothing over it" .. (#hits > 0 and (": " .. table.concat(hits, ", ")) or ""))
			r:Verdict(line and line:GetText() == "Off." and not check:GetChecked(), "off: unticked, its line says Off. ("
				.. tostring(line and line:GetText()) .. ")")
			r:Shot("Zones tab, Holiday moods off", { behind = panel })
			check:Click()
			-- (Its line once the calendar's answer comes: "On now: <today's>",
			-- or none today. It said "No holiday today." with the Faire on, q47ac.)
			local today = TodaysHoliday(r)
			local wantLine = today and ("On now: " .. today) or "No holiday today."
			Until(r, 5, function() return line and line:GetText() == wantLine end)
			-- (How the calendar's data came: Holidays.lua's "calendar:" lines.)
			local log = ns.db and ns.db.log or {}
			for i = math.max(1, #log - 40), #log do
				if type(log[i]) == "string" and log[i]:find("holiday: calendar:", 1, true) then r:Log("  " .. log[i]) end
			end
			local text = line and line:GetText() or ""
			r:Verdict(ns.db.holidayMoods == true and check:GetChecked() and text == wantLine,
				("on: ticked, the setting on, its line %q (wanted %q)"):format(text, wantLine))
			r:Shot("Zones tab, Holiday moods on", { behind = panel })
			r:Set("tintStyle", false)
			ns.RefreshTint()
			if ns.lowHealthKit and ns.lowHealthKit.Refresh then pcall(ns.lowHealthKit.Refresh) end -- (the page drawn again)
			r:Sleep(0.5)
			r:Shot("Zones tab, the Tint page off", { behind = panel })
			r:Log(("page off: its section's alpha %.2f"):format(check:GetParent():GetAlpha()))
			r:Set("tintStyle", true)
			Close()
		end },
		{ key = "holidaytoday", title = "today's holiday from the calendar", run = function(r)
			r:Set("styleGeneral", true)
			r:Set("tintStyle", true)
			r:Set("holidayMoods", true)
			ns.HolidayForce(nil)
			ns.RefreshHolidays()
			local ours
			Until(r, 5, function()
				ours = TodaysHoliday(r)
				return ours == nil or ns.HolidayNow() ~= nil
			end)
			ours = TodaysHoliday(r)
			local name, tint, mix, id = ns.HolidayNow()
			r:Log(("Holidays.lua: %s (id %s), tint %s, mix %s"):format(tostring(name), tostring(id),
				tint and ("%.2f %.2f %.2f"):format(tint[1], tint[2], tint[3]) or "none", tostring(mix)))
			r:Verdict(name == ours, ("today's holiday %s, our own read %s"):format(tostring(name), tostring(ours)))
		end },
		{ key = "holidaytint", title = "Winter Veil (forced): the tint and the title", seconds = 30, run = function(r)
			r:Set("styleGeneral", true)
			r:Set("tintStyle", true)
			r:Set("tintPage", true)
			r:Set("visualEffects", true)
			r:Set("holidayMoods", true)
			r:Set("tintPreset", "zonetime")
			r:Set("timeOfDayMessage", true)
			CineOn(r)
			r:Sleep(3)
			local zoneBefore = { unpack(ns.TintZoneTarget()) }
			local d = Drawn()
			local before = { d.r or 0, d.g or 0, d.b or 0 }
			r:Log(("before: zone part %.3f %.3f %.3f, drawn %.3f %.3f %.3f (%s)"):format(zoneBefore[1], zoneBefore[2],
				zoneBefore[3], before[1], before[2], before[3], tostring(d.preset)))
			r:Shot("tint before Winter Veil")
			ns.HolidayForce(141, "Feast of Winter Veil")
			-- (Capital cities only, 2026-12-10: in one the zone part leans to it and
			-- the tint drawn moves; anywhere else both stay. Run where you are: the
			-- other side is Tools/offline/holidaymoods.lua's.)
			local city = ns.IsInCity()
			r:Log(("where: %s, a capital city %s"):format(tostring(GetRealZoneText()), tostring(city)))
			local entry = ns.HOLIDAYS[141]
			local want = {}
			for i = 1, 3 do
				want[i] = city and zoneBefore[i] + (entry.tint[i] - zoneBefore[i]) * entry.mix or zoneBefore[i]
			end
			local zone = ns.TintZoneTarget()
			r:Verdict(Near(zone[1], want[1]) and Near(zone[2], want[2]) and Near(zone[3], want[3]),
				("the zone part %s: %.3f %.3f %.3f (wanted %.3f %.3f %.3f)"):format(
				city and "leans to Winter Veil in the city" or "keeps its own color out of a city", zone[1], zone[2],
				zone[3], want[1], want[2], want[3]))
			-- (The zone's fade: out, a gap, in. zoneFadeTime 3 s each way. Out of a
			-- city: watched as long, and it must not move.)
			local function Moved()
				local now = Drawn()
				return now.r and (math.abs(now.r - before[1]) > 0.005 or math.abs(now.g - before[2]) > 0.005
					or math.abs(now.b - before[3]) > 0.005)
			end
			local moved
			if city then
				moved = Until(r, 15, function() return Moved() and ns.tintPace and not ns.tintPace.fading end)
			else
				moved = Until(r, 10, Moved)
			end
			r:Sleep(2)
			d = Drawn()
			r:Verdict(city and moved or (not city and not moved and not Moved()),
				("the tint drawn %s: %.3f %.3f %.3f to %.3f %.3f %.3f"):format(city and "moved" or "stayed",
				before[1], before[2], before[3], d.r or 0, d.g or 0, d.b or 0))
			r:Shot("tint with Winter Veil")
			if ns.RecapDemo then pcall(ns.RecapDemo) end
			r:Sleep(1.5)
			-- (Under the game's zone name, or on Story Vision's zone card: the
			-- time of day goes there with it on, as in q47ac.)
			local login = ns.LoginTimeTitle and ns.LoginTimeTitle()
			r:Log(("zone card's time line: %s; the card on %s"):format(tostring(login),
				tostring(ns.ZoneCardTime ~= nil and ns.Setting and ns.Setting("storyZoneCard"))))
			local found = TextsWith(UIParent, "Feast of Winter Veil")
			r:Log("shown with Winter Veil: " .. (#found > 0 and table.concat(found, " | ") or "none"))
			r:Verdict(type(login) == "string" and login:find("^Feast of Winter Veil · ") ~= nil and #found > 0,
				("the title %s, shown %d time(s)"):format(tostring(login), #found))
			r:Shot("the title with the zone's name")
			ns.HolidayForce(nil)
			r:Sleep(1)
			r:Verdict(ns.HolidayNow() == TodaysHoliday(r), "back to the calendar's: " .. tostring(ns.HolidayNow()))
			CineOff(r)
		end },
		-- (The Tint pages' rounded cards, 2026-12-18, commit e8e6cb5a: drawn only in the game, the
		-- Menu Lab has no dropdowns or slider tracks. Time of day and Zones, each in the real window.)
		{ key = "tintcards", title = "the Tint pages' rounded cards: Time of day and Zones", seconds = 40, run = function(r)
			r:Set("styleGeneral", true)
			r:Set("tintStyle", true)
			r:Set("tintPage", true) -- (the switches are the parts of the look, 2026-12-18: both on for the recipe)
			r:Set("tintColorOn", false)
			r:Set("tintPreset", "zonetime") -- (the recipe's two pills and its result)
			r:Set("tintPreviewHour", -1)
			r:Set("timePhaseStrength", {}) -- (every phase at its default: 50%)
			local zones = {}
			for k, v in pairs(ns.db.zoneTints or {}) do zones[k] = v end
			r:Set("zoneTints", zones) -- (the mood click below: your own back at the end)
			local panel = _G.SettingsPanel or UIParent
			local function Close()
				if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
			end
			local function Open(page)
				local canvas = ns.settingsCanvases and ns.settingsCanvases[page]
				for try = 1, 3 do
					local ok = pcall(ns.OpenOptions, page)
					Until(r, 3, function() return canvas ~= nil and canvas:IsVisible() end)
					r:Log(("open %s %d: ok %s, shown %s"):format(page, try, tostring(ok), tostring(canvas ~= nil and canvas:IsVisible())))
					if canvas and canvas:IsVisible() then break end
				end
				r:Sleep(1)
				r:Verdict(canvas ~= nil and canvas:IsVisible(), page .. " shown")
				if canvas and canvas:IsVisible() then return canvas end
			end
			local function Words(canvas, list)
				for _, text in ipairs(list) do
					local region = RegionWith(canvas, text, true)
					local cut = region and not ns.noRealLayout and region:IsTruncated() == true
					r:Verdict(region ~= nil and not cut, ("%q %s"):format(text, region == nil and "NOT shown"
						or cut and "CUT SHORT" or "shown whole"))
				end
			end
			-- (The stand-in has no real layout and clicks no scripts: its answers are logged, the game's are verdicts.)
			local function Real(ok, text)
				if ns.noRealLayout then r:Log("  (stand-in) " .. text .. ": " .. tostring(ok)) else r:Verdict(ok, text) end
			end
			-- A control and what it covers on the page.
			local function Clear(name, control)
				if not control then Real(false, name .. ": not found") return end
				ScrollTo(control)
				r:Sleep(0.3)
				local hits = r:Overlaps(control, panel)
				r:Verdict(#hits == 0, name .. ": nothing over it" .. (#hits > 0 and (": " .. table.concat(hits, ", ")) or ""))
			end
			local function HasText(f, pattern)
				for _, region in ipairs({ f:GetRegions() }) do
					local t = region.GetText and region:GetText()
					if type(t) == "string" and not (issecretvalue and issecretvalue(t)) and t:find(pattern) then return true end
				end
			end

			-- (A page's More line, closed: its button, "+ More". Clicked: the folded settings show.)
			local function OpenMore(canvas)
				local more = FindUnder(canvas, function(f)
					return f.words and f.words.GetText and f.words:GetText() == "+ More" and f.Click ~= nil
				end)
				if more then
					if ns.noRealLayout and more.GetScript and more:GetScript("OnClick") then
						more:GetScript("OnClick")(more) -- (the stand-in clicks no scripts)
					else
						more:Click()
					end
					r:Sleep(0.5)
				end
				Real(more ~= nil, "the page's More line is there")
			end

			-- Time of day (page "Tint" since 2026-12-18, with the tint's Show in row)
			local day = Open("Tint")
			if ns.lowHealthKit and ns.lowHealthKit.Refresh then pcall(ns.lowHealthKit.Refresh) end -- (the page drawn with the settings above)
			if day then
				Words(day, { "Time of day", "Zone mood", "what you see", "Night", "Dawn", "Day", "Golden hour", "Dusk",
					"Game time", "My clock" })
				-- The gap under the preview card (q8d6c: an empty line kept 50 pixels there): the recipe's last
				-- text to the next card's first.
				local N = ns.TestSteps and ns.TestSteps.Num or function(v) return type(v) == "number" and v or nil end
				local seen, nextCard = RegionWith(day, "what you see", true), RegionWith(day, "Click the bar to preview any hour.", true)
				local gap = seen and nextCard and N(seen:GetBottom()) and N(nextCard:GetTop()) and (N(seen:GetBottom()) - N(nextCard:GetTop()))
				r:Log("gap from the recipe to the Time of day card: " .. tostring(gap))
				Real(gap ~= nil and gap > 0 and gap < 80, "no empty strip under the preview card (under 80, was about 105): " .. tostring(gap))
				local cards = {}
				for _, name in ipairs({ "Night", "Dawn", "Day", "Golden hour", "Dusk" }) do
					-- (The phase cards: Buttons with their phase's name and hour, Style/TintStyle.lua.)
					local card = FindUnder(day, function(f) return f.name == name and f.hour ~= nil and f.Click ~= nil end)
					if card then cards[#cards + 1] = card end
				end
				r:Verdict(#cards == 5, #cards .. " phase cards found")
				local crowd = ns.noRealLayout and {} or CrowdLine(cards, day) -- (the stand-in has no layout)
				r:Verdict(#crowd == 0 and #cards == 5, "phase cards apart, inside the page" .. (#crowd > 0 and (": " .. table.concat(crowd, ", ")) or ""))
				-- Every phase's default reads 50% (2026-12-18); 100% is double it.
				for _, card in ipairs(cards) do
					local text = card.sub and card.sub.GetText and card.sub:GetText() or ""
					Real(tostring(text):find("^50%%") ~= nil, card.name .. " card reads 50% by default: " .. tostring(text))
				end
				ns.SetTimePhaseShown("Night", 1)
				local night = ns.GetTimePhases()[1]
				r:Verdict(night.name == "Night" and math.abs(night.shown - 1) < 0.001 and math.abs(night.strength - 0.8) < 0.001,
					("Night at 100%% shown: stored %.2f, shown %.2f"):format(night.strength, night.shown))
				ns.SetTimePhaseShown("Night", 0.5)
				r:Verdict(ns.db.timePhaseStrength.Night == nil, "Night back at 50%: nothing of its own kept")
				local slider = FindUnder(day, function(f) return HasText(f, "^Strength") end)
				Real(slider ~= nil, "the Strength slider is there")
				r:Shot("Time of day, no phase picked", { behind = panel })
				-- A phase picked: its editor shown, the hint gone; again: back.
				local dayCard = cards[3]
				if dayCard then
					dayCard:Click()
					r:Sleep(0.6)
					local reset = FindUnder(day, function(f) return f.GetText and f:GetText() == ns.L["Reset"] end)
					Real(reset ~= nil, "Day picked: the phase editor's Reset shown: " .. tostring(reset ~= nil))
					Real((ns.db.tintPreviewHour or -1) >= 0, "the picked phase previews its hour: " .. tostring(ns.db.tintPreviewHour))
					Clear("Reset", reset)
					r:Shot("Time of day, Day picked", { behind = panel })
					dayCard:Click()
					r:Sleep(0.4)
					Real((ns.db.tintPreviewHour or -1) < 0 and not RegionWith(day, "Click a phase above to change its color and strength."),
						"again: back to the real time, the phase editor folded")
				end
				Clear("Strength", slider)
				-- More opened: its sliders there, nothing over them.
				OpenMore(day)
				for _, name in ipairs({ "^Never darker than", "^Drift amount", "^Dim the world map" }) do
					local control = FindUnder(day, function(f) return HasText(f, name) end)
					Real(control ~= nil, name:sub(2) .. " is there under More")
					Clear(name:sub(2), control)
				end
				r:Shot("Time of day, More open", { behind = panel })
			end

			-- Zones
			local zonesPage = Open("Tint Zones")
			if zonesPage then
				local zone = GetRealZoneText() or ""
				if ns.lowHealthKit and ns.lowHealthKit.Refresh then ns.lowHealthKit.Refresh() end -- (the row names are set by a refresh)
				r:Sleep(0.3)
				Words(zonesPage, { "Built-in mood", "Zone", "Place" })
					-- (The mood tiles are a drawer under the Mood pill, shut until it is clicked, 2026-12-18.)
					local moodPill = FindUnder(zonesPage, function(f) return f.isMoodPill end)
					r:Verdict(moodPill ~= nil, "the Mood pill is there")
					if moodPill then moodPill:GetScript("OnClick")(moodPill) end -- (the stand-in clicks no scripts)
					r:Sleep(0.3)
					Words(zonesPage, { "Snow", "Swamp and jungle", "Deep twilight", "Void",
					"Built-in mood", "No tint here", "Any color..." })
				if moodPill then moodPill:GetScript("OnClick")(moodPill) end -- (shut again)
					r:Sleep(0.3)
					OpenMore(zonesPage) -- (Look here, the borders and Holidays are under More)
				Words(zonesPage, { "Look here", "At zone borders" })
				-- (The chips are in the Mood drawer, found only while it is open; shut again after the click below.)
				if moodPill then moodPill:GetScript("OnClick")(moodPill) end
				r:Sleep(0.3)
				local chips = {}
				for _, mood in ipairs(ns.GetZoneMoods()) do
					local chip = FindUnder(zonesPage, function(f) return f.key == mood.key and f.Ring ~= nil and f.Click ~= nil end)
					if chip then chips[#chips + 1] = chip end
				end
				r:Verdict(#chips == #ns.GetZoneMoods(), ("%d of %d mood chips found"):format(#chips, #ns.GetZoneMoods()))
				local crowd = ns.noRealLayout and {} or CrowdLine(chips, zonesPage)
				r:Verdict(#crowd == 0, "mood chips apart, inside the page" .. (#crowd > 0 and (": " .. table.concat(crowd, ", ")) or ""))
				-- (The Place picker is a pill with a drawer since a9e996bb, no longer a menu button.)
				local picker = FindUnder(zonesPage, function(f) return f.isPlacePill end)
				r:Verdict(picker ~= nil, "the Place picker is there")
				Clear("the Place picker", picker)
				local lookLabel = RegionWith(zonesPage, "Look here")
				local look = lookLabel and FindUnder(lookLabel:GetParent(), function(f) return f.SetupMenu ~= nil end)
				r:Verdict(look ~= nil, "the Look here picker is there")
				Clear("the Look here picker", look)
				local strength = FindUnder(zonesPage, function(f) return HasText(f, "^Strength here") end)
				Real(strength ~= nil, "the Strength here slider is there")
				Clear("the Strength here slider", strength)
				ScrollTo(chips[1] or zonesPage)
				r:Shot("Zones, the place and the moods", { behind = panel })
				-- A mood clicked: this place's mood is it, then the built-in one back.
				local snow = chips[1]
				local builtIn = FindUnder(zonesPage, function(f) return f.GetText and f:GetText() == ns.L["Built-in mood"] end)
				if snow and builtIn and zone ~= "" then
					snow:Click()
					r:Sleep(0.5)
					Real((ns.db.zoneTints or {})[zone] == ns.GetZoneMoods()[1].key,
						("Snow clicked: %s's mood is %s"):format(zone, tostring((ns.db.zoneTints or {})[zone])))
					r:Shot("Zones, Snow picked (its chip lit)", { behind = panel })
					builtIn:Click()
					r:Sleep(0.5)
					Real((ns.db.zoneTints or {})[zone] == nil, "Built-in mood: the place's own mood is gone again")
				else
					r:Verdict(false, ("Snow chip %s, Built-in mood %s, zone %q"):format(tostring(snow ~= nil), tostring(builtIn ~= nil), zone))
				end
				if moodPill then moodPill:GetScript("OnClick")(moodPill) end -- (shut again)
				r:Sleep(0.3)
				local holidays = FindUnder(zonesPage, function(f) return f.searchLabel == "Holiday moods" end)
				r:Verdict(holidays ~= nil, "the Holidays card's check is there")
				if holidays then ScrollTo(holidays) end
				r:Sleep(0.4)
				r:Shot("Zones, Holidays and Places you've changed", { behind = panel })
			end
			Close()
		end },
	},
})
