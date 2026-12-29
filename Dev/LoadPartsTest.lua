-- /cine debug loadparts: the parts that can be left out (Modules.lua) in
-- game, all at once: Visions General's Load Visions, Camera > General's
-- Load Cameras, Style > General's Load Style and Atmosphere > General's Load
-- Atmosphere (2026-11-22). It clicks the boxes itself; you click Reload in the game's
-- box twice (off, then on again; once more first if one starts left out).
-- (Was /cine debug loadvisions, Visions only, 3 runs to 2026-11-21.) Steps:
--   1 ready    one left out at the start: its box ticked, a reload first
--   2 on       both loaded: their code ran first at ADDON_LOADED (before
--              ns.db and the language), their secure buttons made, their pages
--              and wheels there; memory and frames counted; a setting of each
--              changed (Sleeping bag card, RP walk's CineMode), put back at the end
--   3 off      both boxes unticked: saved as off, the defaults copied, the
--              Reload boxes (shot); you click Reload
--   4 left out after the reload: neither's code ran (their frames, pages,
--              wheels, Why rows), their switches read off, the settings kept
--              (and in the profile), their commands and keys say so, 8 s of
--              play with no errors; memory and frames against step 2; then both
--              ticked again, the Reload box
--   5 back     after the reload: both loaded again, the copy gone, the
--              settings as changed, pages and frames back
-- Into CinematicDB.loadPartsTestLog; its numbers between the reloads in
-- CinematicDB.loadPartsTestData. Dev copy only.
local ADDON_NAME, ns = ...

-- Each part: its General page and box, a setting of its, pages, frames made
-- as its code runs, its Why tab's left-out row. proven: what proved it; a
-- run leaves out only the parts not proven yet (a new one: just it, one
-- reload), /cine debug loadparts full every part (the final test).
local PARTS = {
	{ part = "visions", label = "Visions", general = "Visions General",
		popup = "CINEMATIC_LOAD_PARTS", setting = "cardSleepBagOn", why = "visions", row = "visions:loaded",
		pages = { "Heal Vision", "Damage Vision", "Quest Vision", "Roll Vision", "Duel Vision", "Emote Vision",
			"Card Vision", "Visions Style", "Vitals Vision", "Death Vision", "Teleport Vision", "Vitals Style",
			"Range Vision" }, -- (its looks on its own page since 2026-12-25)
		-- (Not CinematicRangeEdge: Range Vision's looks' frames are made the first
		-- time a look is on, Visions/RangeLooks.lua's Rig, not at ADDON_LOADED.)
		frames = { "CinematicQuestItemButton", "CinematicQuestTalkClearTarget", "CinematicRangeHint" },
		switch = "visionsAll",
		proven = "loadparts runs 1-5, 2026-11-21/22; Range Vision qf6e7 2026-12-02 (29/29)" },
	{ part = "cameras", label = "Cameras", general = "Cameras",
		popup = "CINEMATIC_LOAD_PARTS", setting = "walkCine", why = "cameras", row = "cameras:loaded",
		pages = { "Scenes", "Triggers", "Camera Scripts", "My Shots", "Shoulder Cam", "Camera Settings" },
		frames = { "CinematicCameraWheel", "CinematicShoulderEscapeButton" }, switch = "cameraModes", proven = "loadparts runs 1-5, 2026-11-21/22: left out and back, menu, leaks" },
	{ part = "style", label = "Style", general = "Style General",
		popup = "CINEMATIC_LOAD_PARTS", setting = "abSlots",
		-- (No Style General left out since 2026-12-06: no Style line, its box on
		-- Settings > Unloaded; the user, "style should not show in the left nav".)
		generalGone = true,
		-- (No switch on the page: 2026-12-26.)
		generalNoSwitch = true,
		-- (Nor the Visions' looks: kept with Style left out, each opened from its
		-- Vision's palette, 2026-12-06. Fix card Tools/audits/2026-12-06-vision-looks-without-style.md.)
		-- (Name Style among them again since 2026-12-10, a Style page: Tools/audits/2026-12-10-name-style-back-in-style.md.)
		pages = { "Style Themes", "Unit Style", "Action Style", "Nameplate Style", "Name Style", "Tooltip Style" },
		-- (Card Styles went into Card Vision's one screen, 2026-12-21: not a page of its own to keep.)
		stays = { "Visions Style", "Vitals Style" }, -- (the dialogue's and the item button's: on Quest Vision's page)
		-- (Nor the Atmosphere effects' looks: kept with Atmosphere loaded, each a
		-- tab on its effect's page, 2026-12-06. Fix card
		-- Tools/audits/2026-12-06-atmosphere-looks-without-style.md.)
		staysWithAtmosphere = { "Letterbox", "Weather" }, -- (their looks on their own pages since 2026-12-26)
		frames = { "CinematicSelfText" }, switch = "styleGeneral", proven = "loadparts runs 1-5, 2026-11-21/22: left out and back, menu, leaks",
		recheck = "no Style line with Style left out, the Visions' looks in the Visions hub, the Atmosphere effects' looks in the Atmosphere hub, 2026-12-06" },
	{ part = "atmosphere", label = "Atmosphere", general = "Effects",
		popup = "CINEMATIC_LOAD_PARTS", setting = "letterboxOnDiscover", why = "atmosphere", row = "atmosphere:loaded",
		pages = { "Tint", "Letterbox", "Weather", "Screen Effects", "Graphics+", "Audio", "Tint Style" },
		frames = { "CinematicTint", "CinematicLetterbox", "CinematicFocus" }, switch = "visualEffects", proven = "loadparts runs 1-5, 2026-11-21/22: left out and back, menu, leaks" },
	-- (Quality of Life, 2026-12-05: its helpers, keyboard map, chat copy and
	-- the wheels. No pages in the menu since 2026-12-28: a row on Settings with its switch, onSettings, its
	-- views there only while it's loaded, views.)
	{ part = "qol", label = "Quality of Life", onSettings = true,
		popup = "CINEMATIC_LOAD_PARTS", setting = "kbNumpad", why = "qol", row = "qol:loaded",
		pages = {}, views = { "Quality Settings", "Keyboard Map", "Your wheels", "Menu wheel", "Marker wheel" },
		frames = { "CinematicMenuWheel", "CinematicMenuWheelButton" } },
}

ns.loadPartsParts = PARTS -- (Tools/offline/loadparts.lua: one marked new, the quick run)

-- (Left out, a part has no line in the left list and its pages open the
-- Cinematic page's Settings > Unloaded tab, 2026-12-05: proven with Visions
-- and Quality of Life left out, q0e4f 49/49. A recheck = "..." field here
-- leaves a proven part out again on a plain run.)

-- The parts this run leaves out and checks: those not proven or being
-- checked again (recheck), or all on a full run.
local function Active(r)
	local list = {}
	for _, p in ipairs(PARTS) do
		if r.full or not p.proven or p.recheck then list[#list + 1] = p end
	end
	return list
end
local function Has(r, part)
	for _, p in ipairs(Active(r)) do
		if p.part == part then return true end
	end
	return false
end

local function Data()
	CinematicDB.loadPartsTestData = CinematicDB.loadPartsTestData or {}
	return CinematicDB.loadPartsTestData
end

-- Every frame the game has (ours, its, other addons'): a count.
local function FrameCount()
	local n, frame = 0, EnumerateFrames()
	while frame do
		n = n + 1
		frame = EnumerateFrames(frame)
	end
	return n
end

local function MemoryKB()
	local update, get = _G.UpdateAddOnMemoryUsage, _G.GetAddOnMemoryUsage
	collectgarbage("collect") -- (loadvisions run 1: 94 MB on vs 71 MB back on was garbage not yet collected)
	if update then update() end
	return get and get(ADDON_NAME) or nil
end

-- The pages there (pages registered at all: some aren't on every client) or gone.
local function Pages(r, p, want, what)
	local canvases = ns.settingsCanvases or {}
	if p.views then -- (views of Settings, not pages: there as ns.OpenOptions would find them)
		local off = {}
		for _, name in ipairs(p.views) do
			if ns.HasOptionsPage(name) ~= (want ~= false) then off[#off + 1] = name end
		end
		return r:Verdict(#off == 0, ("%s's views %s%s"):format(p.label, want ~= false and "there" or "gone",
			#off > 0 and ": not so for " .. table.concat(off, ", ") or ""))
	end
	local data = Data()
	data.pagesThere = data.pagesThere or {}
	local wrong, list = {}, want == "record" and p.pages or (data.pagesThere[p.part] or p.pages)
	if want == "record" then
		local there = {}
		for _, name in ipairs(list) do
			if canvases[name] then there[#there + 1] = name end
		end
		data.pagesThere[p.part] = there
		r:Verdict(#there >= 3, ("%s' pages there: %s"):format(p.label, table.concat(there, ", ")))
		return
	end
	for _, name in ipairs(list) do
		if (canvases[name] ~= nil) ~= want then wrong[#wrong + 1] = name end
	end
	r:Verdict(#wrong == 0, what .. (#wrong > 0 and (": not so for " .. table.concat(wrong, ", ")) or ""))
end

local function WhyRow(id)
	for _, provider in ipairs(ns.WhyProviders and ns.WhyProviders() or {}) do
		if provider.id == id then
			local ok, sections = pcall(provider.fn)
			return ok and sections and sections[1] and sections[1].rows and sections[1].rows[1]
		end
	end
end

-- Every update loop that runs for seconds (/cine debug loops' audit): label
-- (File.lua:line) -> ms, and the ms a frame in all.
local function Loops(r, seconds)
	ns.loopAudit = {}
	local frames = 0
	local counter = CreateFrame("Frame")
	counter:SetScript("OnUpdate", function() frames = frames + 1 end)
	r:Sleep(seconds)
	counter:SetScript("OnUpdate", nil)
	local audit = ns.loopAudit or {}
	ns.loopAudit = nil
	local total, labels = 0, {}
	for label, row in pairs(audit) do
		total = total + row.ms
		labels[#labels + 1] = ("%s %.2f ms/%d"):format(label, row.ms, row.calls)
	end
	table.sort(labels)
	return audit, total / math.max(1, frames), labels
end

-- A command or key into a left-out part's code: what it said.
local function Said(fn, ...)
	local said
	local print0 = ns.Print
	ns.Print = function(text) said = tostring(text) end
	local ok = pcall(fn, ...)
	ns.Print = print0
	return ok, said
end

-- Quality of Life's row on Settings (p.onSettings), Settings shown.
local function PartRow(r)
	ns.OpenCineModeSettings()
	r:Sleep(0.5)
	return ns.settingsTab and ns.settingsTab.views.home.P.helpers
end

-- A part's "Unload <part>" in its General page's menu (its top right's dots, since 2026-12-26), that page
-- shown: the entry and its bar, or nil and what the menu has.
local function Entry(p)
	local canvas = ns.settingsCanvases and ns.settingsCanvases[p.general]
	local hub = canvas and canvas:GetParent() and canvas:GetParent():GetParent()
	local bar = hub and hub.pageBar
	local words = {}
	for _, item in ipairs(bar and bar.MenuItems() or {}) do
		if item.part == p.part then return item, bar end
		words[#words + 1] = item[1]
	end
	return nil, bar and table.concat(words, ", ") or "no page menu"
end
-- The boxes clicked to wanted (only those not already so), as you would; then
-- the Reload boxes' state and a shot, the run's place saved, and a wait for
-- your click (or the kit's Reload).
local function Flip(r, wanted, only)
	local shown = {}
	local list = only and PARTS or Active(r)
	for _, p in ipairs(list) do
		if not only or only[p.part] then
			-- (Its General page's menu entry, the one you'd click; left out, its
			-- page has no line now: the button on Settings > Unloaded.)
			local box
			if p.onSettings then
				local row = PartRow(r)
				box = row and { Click = function() row.switch:GetScript("OnClick")(row.switch) end }
			elseif ns.ModuleLoaded(p.part) then
				ns.OpenOptions(p.general)
				local item = Entry(p)
				box = item and { Click = function() item[2]() end }
			else
				if ns.ShowUnloadedTab then ns.ShowUnloadedTab() end
				box = ns.unloadedButtons and ns.unloadedButtons[p.part]
			end
			if not box then
				r:Fail(("no %s Load button on %s"):format(p.label, p.onSettings and "Settings" or ns.ModuleLoaded(p.part) and p.general or "Settings > Unloaded"))
			elseif p.onSettings then -- (switched at once, nothing asked: 2026-12-28)
				if ns.ModuleWanted(p.part) ~= wanted then box:Click() end
				r:Verdict(ns.ModuleWanted(p.part) == wanted and ns.ModuleLoaded(p.part) == wanted,
					("%s %s at once"):format(p.label, wanted and "on" or "off"))
			elseif ns.ModuleWanted(p.part) ~= wanted then
				box:Click()
				local key = ns.MODULE_KEYS[p.part]
				r:Verdict(ns.ModuleWanted(p.part) == wanted and (CinematicDB[key] ~= false) == wanted,
					("the %s box saved it as %s (CinematicDB.%s = %s)"):format(p.label, wanted and "on" or "off", key,
					tostring(CinematicDB[key])))
				local popup = StaticPopup_FindVisible and StaticPopup_FindVisible(p.popup)
				r:Fields(p.label .. " Reload box", {
					found = function() return popup ~= nil end,
					name = function() return popup and popup:GetName() end,
					visible = function() return popup and popup:IsVisible() end,
					at = function() return popup and ("%s,%s"):format(tostring(popup:GetLeft()), tostring(popup:GetTop())) end,
					text = function()
						local t = popup and (popup.text or popup.Text or (popup:GetName() and _G[popup:GetName() .. "Text"]))
						return t and t.GetText and t:GetText()
					end,
					cover = function() local c = ns.ReloadCover and ns.ReloadCover() return c and c:IsVisible() end,
				})
				if popup and shown[#shown] ~= popup then shown[#shown + 1] = popup end
			end
		end
	end
	-- (One box for every change, loadparts run 1 had one each: the user, 2026-11-22.)
	local popup = shown[1]
	local t = popup and (popup.text or popup.Text or (popup:GetName() and _G[popup:GetName() .. "Text"]))
	local text = t and t.GetText and t:GetText()
	if type(text) ~= "string" then text = "" end
	-- (The parts named by ns.ReloadReasons: the box itself says one plain
	-- sentence since 7342a7f7, 2026-12-08.)
	local reasons = ns.ReloadReasons and ns.ReloadReasons() or ""
	if type(reasons) ~= "string" then reasons = "" end
	local named = 0
	for _, p in ipairs(list) do
		-- (Each part by the name the box gives it, its label: "cameras" in
		-- lowercase matched no box since it says "Cameras".)
		if not p.onSettings and (not only or only[p.part]) and reasons:find(p.label, 1, true) then
			named = named + 1
		end
	end
	local want = 0
	for _, p in ipairs(list) do if not p.onSettings and (not only or only[p.part]) then want = want + 1 end end
	if want == 0 then return end -- (only Quality of Life: no reload)
	r:Verdict(#shown == 1 and named == want, ("one Reload box for it all: %d, its reasons naming %d of %d: %s (box: %s)"):format(#shown,
		named, want, reasons, text))
	r:SaveResume()
	-- (Seen and shot in runs 1-5: the one Reload box, over the test's own.)
	if r:Proven("the game's Reload box shows and you see it (loadparts runs 1-5)") then
		r:WaitFor("Click Reload in the game's box.", { check = function() return false end, buttons = { { kind = "reload" } } })
		return
	end
	if #shown > 0 then r:Shot("the Reload boxes", { behind = shown }) end
	local _, answer = r:WaitFor("Do you see the game's box asking to reload?",
		{ check = function() return false end, buttons = { "Yes, I see it", "No box", { kind = "reload" } } })
	r:Verdict(answer == "Yes, I see it", "you see the Reload box: " .. tostring(answer))
	r:WaitFor(answer == "Yes, I see it" and "Click Reload in that box." or "Click Reload under this one.",
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end

ns.TestKit.Define({
	name = "loadparts",
	key = "loadPartsTest",
	title = "Load Visions, Cameras, Style and Atmosphere",
	about = "Visions, Cameras, Style and Atmosphere left out and back: you click Reload twice, the test does the rest",
	settings = { "visionsAll", "cameraModes", "styleGeneral", "visualEffects",
		"cardSleepBagOn", "walkCine", "abSlots", "letterboxOnDiscover", "loadVisions", "loadCameras",
		"loadStyle", "loadAtmosphere", "questTalkStyled", "questTalkStyle", "questTalk" },
	gamepad = false, -- (the settings menu, with the mouse)
	context = function()
		local start = ns.moduleStart or {}
		local parts = {}
		for _, p in ipairs(PARTS) do
			parts[#parts + 1] = ("%s loaded %s, wanted %s"):format(p.label, tostring(ns.ModuleLoaded(p.part)),
				tostring(ns.ModuleWanted(p.part)))
		end
		return ("%s; started with db %s, locale %s, combat %s, saved settings %s; music volume %s"):format(
			table.concat(parts, "; "), tostring(start.db), tostring(start.locale), tostring(start.combat),
			tostring(start.saved), tostring(GetCVar("Sound_MusicVolume")))
	end,
	-- (Stopped while one's off: on again from the next reload.)
	putBack = function()
		local back = {}
		for _, p in ipairs(PARTS) do
			if not ns.ModuleWanted(p.part) then
				ns.SetModuleWanted(p.part, true)
				back[#back + 1] = p.label
			end
		end
		return #back > 0 and ("Load %s on again (from the next /reload)"):format(table.concat(back, " and ")) or "both on"
	end,
	steps = {
		{ key = "ready", title = "both loaded to start", run = function(r)
			local off = {}
			for _, p in ipairs(PARTS) do
				if not ns.ModuleLoaded(p.part) then off[p.part] = true end
			end
			if not next(off) then
				r:Pass("both loaded already: no reload first")
				return
			end
			r:Log("left out at the start: its box ticked, a reload first")
			Flip(r, true, off)
		end },
		{ key = "on", title = "both loaded", run = function(r)
			if #Active(r) == 0 then
				r:Skip("every part proven: nothing to leave out (/cine debug loadparts full checks them all)")
				return
			end
			local start = ns.moduleStart or {}
			r:Fields("start", { db = function() return start.db end, locale = function() return start.locale end,
				combat = function() return start.combat end, saved = function() return start.saved end })
			r:Verdict(start.db == false and start.locale == ns.locale,
				"their code ran before Core.lua's settings and after the language (Locales.lua, bug B246)")
			local data = Data()
			wipe(data)
			data.settings = {}
			for _, p in ipairs(Active(r)) do
				r:Verdict(ns.ModuleLoaded(p.part), p.label .. " loaded (tick its Load box and reload first if not)")
				for _, name in ipairs(p.frames) do
					local frame = rawget(_G, name)
					r:Probe(name, function()
						return frame ~= nil, frame and frame.IsProtected and frame:IsProtected(),
							frame and frame.GetAttribute and frame:GetAttribute("type")
					end)
					r:Verdict(frame ~= nil, name .. " made by its code at ADDON_LOADED")
				end
				Pages(r, p, "record")
				data.settings[p.setting] = ns.db[p.setting] == false -- (the other way from now: on unless false)
				r:Set(p.setting, data.settings[p.setting])
			end
			if Has(r, "style") then
				-- (A Vision's look of yours, to find again with Style left out: Quest
				-- talk's Dark panels, its page on.)
				r:Set("visionsAll", true)
				r:Set("questTalkStyled", true)
				r:Set("questTalk", true) -- (its look rows go by it: greyed while Quest talk's off)
				r:Set("questTalkStyle", "dark")
			end
			if Has(r, "cameras") then
				local cameraChoice
				for _, choice in ipairs(ns.MASTER_WHEEL_CHOICES or {}) do
					if choice.key == "camera" then cameraChoice = true end
				end
				r:Verdict(cameraChoice, "the master wheel can have the camera wheel")
			end
			-- (All loaded: every line made, no Unloaded tab, 2026-12-05.)
			local hidden = ns.LeftListHiddenLines and ns.LeftListHiddenLines() or {}
			if ns.ShowUnloadedTab then ns.ShowUnloadedTab() end -- (the Cinematic page made: no tab to pick)
			local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
			r:Verdict(#hidden == 0 and main and main.leftOut and #main.leftOut == 0 and main.showUnloaded == nil,
				("all loaded: lines not made %d (%s), Settings > Unloaded tab %s"):format(#hidden,
				table.concat(hidden, ", "), main and main.showUnloaded and "there" or "not there"))
			data.music = GetCVar("Sound_MusicVolume") -- (Atmosphere's music left out: yours untouched)
			local _, perFrame, labels = Loops(r, 4)
			data.loopsOn = perFrame
			r:Log(("loops with them loaded: %.3f ms a frame; %s"):format(perFrame, table.concat(labels, ", ")))
			data.memOn, data.framesOn = MemoryKB(), FrameCount()
			r:Log(("memory %.0f KB, %d frames in the game"):format(data.memOn or -1, data.framesOn))
			r:Verdict(CinematicDB.moduleDefaults == nil, "no copy of their defaults while they're on")
		end },
		-- Each General page as you see it, its part loaded, in both states of
		-- its switch. Since 2026-12-06 one Load button, the same on every part's
		-- page (the user: "the load button is not standard at all... one clean
		-- button all the same"; a box by the switch on Visions, on the tab row on
		-- Style, twice on Quality of Life, with the off card's). On and off: the
		-- top line's button shown for this part, "Unload <part>", clear of
		-- everything (r:Overlaps), at the same spot on every page; off, no box on
		-- the off card. Then Unload and Undo on Visions' (no reload: back as it
		-- was, the reload box gone again). A shot of each.
		{ key = "layout", title = "Unload in each General page's menu, page on and off",
			run = function(r)
			local function Hide() if ns.padTestBox then ns.padTestBox:Hide() end end
			local function Back() if ns.padTestBox then ns.padTestBox:Show() end end
			local spots = {}
			local function Check(p, state)
				local item, bar = Entry(p)
				local dots = item and bar.more
				local shown = dots ~= nil and dots:IsVisible()
				local want = ns.L["Unload %s"]:format(ns.L[p.label])
				local text = item and item[1] or "none"
				local hits = shown and r:Overlaps(dots, dots:GetParent()) or { "no dots shown" }
				local spot = shown and ("%d,%d"):format(math.floor(dots:GetRight() + 0.5), math.floor(dots:GetTop() + 0.5)) or "none"
				spots[#spots + 1] = spot
				r:Verdict(shown and text == want and #hits == 0,
					("%s %s: dots %s, their menu says %q (want %q), at %s, over %s"):format(p.general, state,
					tostring(shown), text, want, spot, #hits > 0 and table.concat(hits, ", ") or "nothing"))
			end
			for _, p in ipairs(PARTS) do
				if p.onSettings then
					local row = PartRow(r)
					local loaded = ns.ModuleLoaded(p.part)
					r:Verdict(row and row:IsVisible() and row.switch.On() == loaded and row.chev:IsShown() == loaded and not row.button,
						("Settings' %s row: %s, its arrow only while loaded, no Reload"):format(p.label, loaded and "on" or "off"))
				elseif ns.ModuleLoaded(p.part) then
					r:Set(p.switch, true)
					if ns.PaintPageSwitches then ns.PaintPageSwitches() end
					ns.OpenOptions(p.general)
					r:Sleep(1)
					r:Verdict(ns.PageOffCardWanted(p.general) == false, p.general .. " on: no off card")
					Check(p, "on")
					Hide()
					r:Shot(p.general .. " on, " .. p.label .. " loaded", { behind = _G.SettingsPanel })
					Back()
					if p.generalNoSwitch then
						r:Log(p.general .. ": no switch on it, no off state to check")
					else
					-- Off: the card over the page, the top line's button still up.
					r:Set(p.switch, false)
					if ns.PaintPageSwitches then ns.PaintPageSwitches() end
					ns.OpenOptions(p.general)
					r:Sleep(1)
					local cardBox = ns.offCardBox
					r:Verdict(ns.PageOffCardWanted(p.general) == true and cardBox and cardBox:IsVisible(),
						p.general .. " off: its off card shown")
					Check(p, "off")
					Hide()
					r:Shot(p.general .. " off, its card", { behind = _G.SettingsPanel })
					Back()
					r:Set(p.switch, true)
					if ns.PaintPageSwitches then ns.PaintPageSwitches() end
					end
				else
					r:Skip(p.label .. " isn't loaded: its page as loaded can't be seen")
				end
			end
			local same = #spots > 0
			for _, spot in ipairs(spots) do
				if spot ~= spots[1] then same = false end
			end
			r:Verdict(same, "the dots at the same spot on every General page: " .. table.concat(spots, " "))
			-- Unload, then Undo, on Visions' page: no reload asked for after.
			if ns.ModuleLoaded("visions") and ns.ModuleWanted("visions") then
				ns.OpenOptions("Visions General")
				r:Sleep(1)
				local VISIONS = { part = "visions", general = "Visions General" }
				local function Words() return (Entry(VISIONS) or {})[1] end
				local item, seen = Entry(VISIONS)
				if not item then
					r:Fail(("no Unload Visions to click (Visions General shown %s; its menu: %s)"):format(
						tostring(ns.PageOnScreen and ns.PageOnScreen("Visions General")), tostring(seen)))
				else
					item[2]()
					local popup = ns.PopupVisible and ns.PopupVisible(ns.MODULES_RELOAD_POPUP)
					r:Verdict(not ns.ModuleWanted("visions") and Words() == ns.L["Undo unload"] and popup,
						("Unload Visions clicked: wanted %s, says %q, reload box %s"):format(tostring(ns.ModuleWanted("visions")),
						tostring(Words()), tostring(popup)))
					Hide()
					r:Shot("Visions General after Unload Visions", { behind = _G.SettingsPanel })
					Back()
					Entry(VISIONS)[2]()
					popup = ns.PopupVisible and ns.PopupVisible(ns.MODULES_RELOAD_POPUP)
					r:Verdict(ns.ModuleWanted("visions") and Words() == ns.L["Unload %s"]:format(ns.L["Visions"]) and not popup
						and CinematicDB.moduleDefaults == nil,
						("Undo clicked: wanted %s, says %q, reload box %s, defaults copy %s"):format(tostring(ns.ModuleWanted("visions")),
						tostring(Words()), tostring(popup), tostring(CinematicDB.moduleDefaults ~= nil)))
				end
			end
		end },
		{ key = "off", title = "both Load boxes unticked", run = function(r)
			if #Active(r) == 0 then return end
			Flip(r, false)
		end },
		{ key = "leftout", title = "the parts left out", run = function(r)
			if #Active(r) == 0 then return end
			local data = Data()
			local settings = ns.ProfileSettings and ns.ProfileSettings(ns.ActiveProfile())
			for _, p in ipairs(Active(r)) do
				r:Verdict(not ns.ModuleLoaded(p.part), p.label .. " not loaded after the reload")
				for _, name in ipairs(p.frames) do
					r:Verdict(rawget(_G, name) == nil, name .. " never made")
				end
				Pages(r, p, false, p.label .. "' pages gone")
				if p.generalGone then
					Pages(r, { label = p.label, pages = { p.general } }, false, p.general .. " gone too (its box on Settings > Unloaded)")
				elseif not p.onSettings then
					Pages(r, { label = p.label, pages = { p.general } }, true, p.general .. " kept (its Load box)")
				end
				if p.why then -- (Style has no Why tab)
					local row = WhyRow(p.why)
					r:Verdict(row and row.key == p.row, ("Why window's %s tab: %s"):format(p.why, tostring(row and row.title)))
				end
				local want = data.settings and data.settings[p.setting]
				r:Verdict(ns.db[p.setting] == want and ns.DEFAULTS[p.setting] ~= nil and settings
					and settings[p.setting] == want, ("%s' setting %s kept: %s, in the profile %s"):format(p.label,
					p.setting, tostring(ns.db[p.setting]), tostring(settings and settings[p.setting])))
			end
			-- (Each part's own checks, for the parts in this run only.)
			local ok, said
			if Has(r, "visions") then
				-- Visions: every Vision's switch off, its list empty, the plates' check no.
				local _, all = 0, #(ns.VISION_LIST or {})
				r:Verdict(all == 0, ("the Visions' list: %d left"):format(all))
				r:Verdict(ns.Setting("lowHealth") == false and ns.Setting("questVision") == false and ns.Setting("cards") == false,
					"Vitals, Quest and Card Vision read as off")
				r:Verdict(ns.IsQuestMob("target") == false, "nameplates' Quest Vision check answers no")
				ok, said = Said(ns.HandleSlash, "report")
				r:Verdict(ok and said and said:find("left out", 1, true) and not said:find(" qol", 1, true),
					"/cine report: " .. tostring(said))
			end
			if Has(r, "cameras") then
				-- Cameras: their switches off, every camera off and why, no camera wheel, their keys say so.
				r:Verdict(ns.Setting("cameraModes") == false and ns.Setting("shoulderCam") == false,
					"Enable Cameras and Shoulder Cam read as off")
				r:Verdict(ns.IsCameraOffHere("idle") and true or false, "the AFK camera is off here: " ..
					tostring(ns.CameraOffWhy and ns.CameraOffWhy("idle")))
				local cameraChoice
				for _, choice in ipairs(ns.MASTER_WHEEL_CHOICES or {}) do
					if choice.key == "camera" then cameraChoice = true end
				end
				r:Verdict(not cameraChoice, "the master wheel has no camera wheel")
				ok, said = Said(ns.HandleSlash, "flyby")
				r:Verdict(ok and said and said:find("aren't loaded", 1, true), "/cine flyby: " .. tostring(said))
				ok, said = Said(Cinematic_StartCam, "idle")
				r:Verdict(ok and said and said:find("aren't loaded", 1, true), "the AFK camera's key: " .. tostring(said))
				ok, said = Said(Cinematic_CameraWheel)
				r:Verdict(ok and said and said:find("aren't loaded", 1, true), "the camera wheel's key: " .. tostring(said))
			end
			if Has(r, "style") then
				-- Style: every Style page off whatever's saved; a page's look its defaults.
				r:Verdict(ns.StyleOn(nil) == false and ns.Setting("styleGeneral") == false,
					"Enable Style reads off (ns.StyleOn and the switch)")
			end
			if Has(r, "qol") then
				-- Quality of Life: its switches read off (the helpers, fishing, the
				-- keyboard map, every wheel), no wheel button, its commands and the
				-- camera wheel's key say so.
				r:Verdict(ns.Setting("reloadKeepWindows") == false and ns.Setting("handleFishing") == false
					and ns.Setting("keyboardMap") == false and ns.Setting("wheelsOn") == false
					and ns.Setting("wheelMenuOn") == false, "the helpers, Fishing, Keyboard Map and the wheels read as off")
				r:Verdict(rawget(_G, "CinematicMarkerWheelButton") == nil and rawget(_G, "CinematicMasterWheelButton") == nil,
					"no master or marker wheel button")
				ok, said = Said(ns.HandleSlash, "keys")
				r:Verdict(ok and said and said:find("Quality of Life is off", 1, true), "/cine keys: " .. tostring(said))
				if ns.ModuleLoaded("cameras") then
					ok, said = Said(Cinematic_CameraWheel, "down")
					r:Verdict(ok and said and said:find("Quality of Life", 1, true), "the camera wheel's key: " .. tostring(said))
				end
			end
			if Has(r, "atmosphere") then
				-- Atmosphere: Enable Visual Effects and its pages read off; nothing of
				-- Graphics Boost's left written (put back as its box was unticked);
				-- your music volume as it was; its command and key say so.
				r:Verdict(ns.Setting("visualEffects") == false and ns.Setting("letterboxPage") == false
					and ns.Setting("graphicsPlus") == false and ns.Setting("musicInCinematic") == false,
					"Enable Visual Effects, Letterbox, Graphics Boost and Audio read as off")
				r:Verdict(next(ns.db.graphicsPlusSaved or {}) == nil, "Graphics Boost: none of its values left written")
				r:Verdict(GetCVar("Sound_MusicVolume") == data.music, ("your music volume as it was: %s (on: %s)"):format(
					tostring(GetCVar("Sound_MusicVolume")), tostring(data.music)))
				r:Verdict(not (ns.letterbox or rawget(_G, "CinematicTint")), "no letterbox or tint frame")
				ok, said = Said(ns.HandleSlash, "doftest")
				r:Verdict(ok and said and said:find("left out", 1, true), "/cine doftest: " .. tostring(said))
				ok, said = Said(Cinematic_ToggleLetterbox)
				r:Verdict(ok and said and said:find("isn't loaded", 1, true), "the letterbox key: " .. tostring(said))
			end
			r:Prompt("Left out: 8 seconds of play.", "Nothing to do.", 8)
			r:Sleep(8)
			-- (The screen as it is with Style left out: the game's own look on the
			-- frames, plates and bars, no theme. Its frames, for the eye.)
			if not r:Proven("the screen with them left out, looked at (loadparts runs 1-5)") then
				r:Shot("the screen with them left out", { behind = { _G.PlayerFrame, _G.TargetFrame } })
			end
			-- The menu as you'd open it: each part's General page, its Load box
			-- showing, no off card over it (Camera > General showed "General is
			-- off" and hid its box, 2026-11-22: the run before never opened it).
			-- (Out of a fight first: in one the game holds Cinematic's pages till it
			-- ends and the menu opened on the game's own Controls, run q2197:
			-- the 8 seconds of play had pulled a mob.)
			if InCombatLockdown() then
				r:WaitFor("Waiting for the fight to end (the menu can't open in one)", { handsOff = true,
					check = function() return not InCombatLockdown() and "out" end })
				r:Sleep(1)
			end
			-- (Since 2026-12-05 a left-out part has no line in the left list, nor
			-- any line under it, and no tab on the Cinematic page; its General
			-- page, asked for, opens Settings > Unloaded, its Load box there.)
			local hidden = ns.LeftListHiddenLines and ns.LeftListHiddenLines() or {}
			local hiddenSet = {}
			for _, key in ipairs(hidden) do hiddenSet[key] = true end
			r:Log("lines not made: " .. table.concat(hidden, ", "))
			local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
			for _, p in ipairs(Active(r)) do
				if p.onSettings then
					ns.OpenOptions("Keyboard Map") -- (one of its views asked for: Settings, where its switch is)
					r:Sleep(1)
					local row = ns.settingsTab and ns.settingsTab.views.home.P.helpers
					r:Verdict(row and row:IsVisible() and row.switch.On() == ns.ModuleWanted(p.part) and not row.chev:IsShown(),
						p.label .. " asked for: Settings, its row's switch, no arrow")
					r:Shot("Settings with " .. p.label .. " left out", { behind = _G.SettingsPanel })
				else
				local hub
				for _, each in ipairs(ns.PART_HUBS or {}) do
					if each.part == p.part then hub = each.hub end
				end
				local under = 0
				for _, key in ipairs(hidden) do
					if hub and key:sub(1, #hub + 1) == hub .. "/" then under = under + 1 end
				end
				-- (Style too with Visions loaded since 2026-12-06, the user: "style
				-- should not show in the left nav when not loaded"; a short Style line
				-- held the Visions' looks till then, now tabs in the Visions hub.)
				-- (Quality of Life's hub line isn't even asked for with it left out,
				-- its panel not made: no line, by HasOptionsPage, q4b93.)
				r:Verdict(hub and (hiddenSet[hub] or ns.HasOptionsPage(hub) == false)
					and ns.HasOptionsPage(p.general) == false,
					("%s: no line for %s (%d under it not made either), its page reads as not there"):format(p.label,
					tostring(hub), under))
				ns.OpenOptions(p.general)
				r:Sleep(1)
				local box = ns.unloadedButtons and ns.unloadedButtons[p.part]
				local tabShown = false
				for _, each in ipairs(main and main.leftOut or {}) do
					if each[1] == hub then tabShown = true end -- (taken off the page's tabs)
				end
				local hits = box and box:IsVisible() and r:Overlaps(box, main, { box.what })
					or { "no button shown" }
				local want = ns.ModuleWanted(p.part) and "Undo" or "Load" -- (its name is beside it: dc79410e)
				local text = box and box:GetText() or "none"
				r:Verdict(tabShown and main and main:IsVisible() and box and box:IsVisible()
					and text == want and #hits == 0,
					("%s asked for: the Cinematic page shown %s, its %s tab gone %s, Settings > Unloaded's %s button shown %s, says %q (want %q), over %s"):format(
					p.general, tostring(main and main:IsVisible()), tostring(hub), tostring(tabShown), p.label,
					tostring(box and box:IsVisible()), text, want,
					#hits > 0 and table.concat(hits, ", ") or "nothing"))
				-- (The test's box out of the way for the shot: it covered the page's
				-- title and intro, loadparts 2026-11-22.)
				if ns.padTestBox then ns.padTestBox:Hide() end
				r:Shot("Settings > Unloaded with " .. p.label .. " left out", { behind = _G.SettingsPanel })
				if ns.padTestBox then ns.padTestBox:Show() end
				end
			end
			-- No loop of theirs running (the leak audit, 2026-11-22: the camera
			-- orbit's ran every frame with Cameras left out): each running loop's
			-- file against the files their code came from (Modules.lua).
			local audit, perFrame, labels = Loops(r, 4)
			local leaks = {}
			for label in pairs(audit) do
				local file = label:match("([%w_]+%.lua)")
				for _, p in ipairs(Active(r)) do
					-- (The orbit is Cameras' own, in Core.lua: a leak only with Cameras
					-- left out. With Visions and Quality of Life out and Cameras
					-- loaded it runs as it should, qdd0a.)
					if (file and ns.ModuleFiles(p.part)[file])
						or (p.part == "cameras" and label:find("orbit camera", 1, true)) then
						leaks[#leaks + 1] = label .. " (" .. p.label .. ")"
						break
					end
				end
			end
			r:Log(("loops with them left out: %.3f ms a frame (loaded: %.3f); %s"):format(perFrame, data.loopsOn or -1,
				table.concat(labels, ", ")))
			r:Verdict(#leaks == 0, "no loop of theirs running: " .. (#leaks > 0 and table.concat(leaks, ", ") or "none"))
			local files = 0
			for _, p in ipairs(Active(r)) do for _ in pairs(ns.ModuleFiles(p.part)) do files = files + 1 end end
			r:Verdict(files > 0, ("their files known to check against: %d"):format(files))
			data.memOff, data.framesOff = MemoryKB(), FrameCount()
			r:Log(("memory %.0f KB (on: %.0f), %d frames (on: %d)"):format(data.memOff or -1, data.memOn or -1,
				data.framesOff, data.framesOn or -1))
			r:Verdict(data.memOff and data.memOn and data.memOff < data.memOn,
				("memory down %.0f KB without them"):format((data.memOn or 0) - (data.memOff or 0)))
			r:Verdict(data.framesOff < (data.framesOn or 0),
				("%d frames fewer without them"):format((data.framesOn or 0) - data.framesOff))
			-- (After the memory and frames: opening pages makes frames.)
			if Has(r, "style") then
				-- But the Visions' looks stay (we make the Visions, 2026-12-06): their
				-- pages, your look, each opened from its Vision's palette.
				-- (Visions left out in this run too: their looks go with them.)
				local style
				for _, each in ipairs(PARTS) do if each.part == "style" then style = each end end
				local visions = ns.ModuleLoaded("visions")
				Pages(r, { label = "the Visions' looks", part = "visionlooks", pages = style.stays }, visions,
					visions and "the Visions' looks kept" or "the Visions' looks gone with Visions")
				-- (And the Atmosphere effects' looks, with Atmosphere loaded: your
				-- tint, a tab on the Tint page. Fix card
				-- Tools/audits/2026-12-06-atmosphere-looks-without-style.md.)
				local atmosphere = ns.ModuleLoaded("atmosphere")
				Pages(r, { label = "the Atmosphere effects' looks", part = "atmospherelooks",
					pages = style.staysWithAtmosphere }, atmosphere,
					atmosphere and "the Atmosphere effects' looks kept" or "the Atmosphere effects' looks gone with Atmosphere")
				if atmosphere then
					r:Set("visualEffects", true)
					r:Set("tintStyle", true)
					r:Set("zoneTints", { ["Elwynn Forest"] = "none" })
					local _, _, yours = ns.GetZoneTintInfo("Elwynn Forest")
					r:Verdict(ns.StyleOn("tintStyle") == true and yours == true,
						("the tint keeps your look: page %s, your zone tint %s"):format(tostring(ns.StyleOn("tintStyle")),
						tostring(yours)))
					r:Verdict(ns.PageHub("Tint Style") == "Atmosphere", ("Tint Style in the Atmosphere hub: %s"):format(
						tostring(ns.PageHub("Tint Style"))))
					ns.OpenOptions("Tint Style") -- (the Color tint: a page of the Atmosphere hub since 2026-12-18)
					r:Sleep(1)
					r:Verdict(ns.PageOnScreen("Tint Style"), "the Color tint page opens")
					r:Shot("Tint Style, Style left out", { behind = _G.SettingsPanel })
				end
				if visions then
				local look = ns.StyleLook("questTalkStyled")
				r:Verdict(ns.StyleOn("questTalkStyled") == true and look.questTalkStyle == "dark",
					("Quest talk keeps your look: page %s, panels %s"):format(tostring(ns.StyleOn("questTalkStyled")),
					tostring(look.questTalkStyle)))
				-- (No Style line since 2026-12-06: each look in the Visions hub, a
				-- folder tab on its Vision's page, or by a palette on a page without
				-- tabs. Quest Vision's are on its own page since 2026-12-25.)
				if ns.MakeLazyPages then ns.MakeLazyPages("loadparts", { { canvas = ns.SettingsPageCanvas("Quest Vision") } }) end -- (made now, not over frames)
				ns.OpenOptions("Quest Vision")
				r:Sleep(1)
				local quest = ns.cardPages and ns.cardPages["Quest Vision"]
				r:Verdict(ns.PageOnScreen("Quest Vision") and quest ~= nil and quest.controls.questTalkStyle ~= nil,
					"Quest Vision opens, the dialogue's look on it")
				r:Shot("Quest Vision, Style left out", { behind = _G.SettingsPanel })
				for _, pair in ipairs({ { "Visions General", "Visions Style", tab = true } }) do -- (its Style tab since 2026-12-11)
					r:Verdict(ns.PageHub(pair[2]) == "Visions", ("%s in the Visions hub: %s"):format(pair[2],
						tostring(ns.PageHub(pair[2]))))
					ns.OpenOptions(pair[1])
					r:Sleep(1)
					local canvas = ns.settingsCanvases and ns.settingsCanvases[pair[1]]
					local icon
					for _, each in ipairs(canvas and canvas.content and canvas.content.styleLinkIcons or {}) do
						if each:IsVisible() and each.linkPage == pair[2] then icon = each end
					end
					if pair.tab then
						r:Verdict(icon == nil, ("%s shows no palette to %s, a tab instead"):format(pair[1], pair[2]))
					else
						r:Verdict(icon ~= nil, ("%s shows its palette to %s"):format(pair[1], pair[2]))
					end
					if icon or pair.tab then
						if icon then
							icon:GetScript("OnClick")(icon, "LeftButton") -- (as a click: the stand-in's Click fires nothing)
						else
							ns.ShowHubPage(pair[2]) -- (as its folder tab's click does: ns.PageTabs)
						end
						r:Sleep(1)
						r:Verdict(ns.PageOnScreen(pair[2]), ("its %s opens %s"):format(pair.tab and "tab" or "palette", pair[2]))
						r:Shot(pair[2] .. ", Style left out", { behind = _G.SettingsPanel })
					end
				end
				-- (Range Vision's looks: on its own page, up with Style left out.)
				if ns.MakeLazyPages then ns.MakeLazyPages("loadparts", { { canvas = ns.SettingsPageCanvas("Range Vision") } }) end -- (made now, not over frames)
				ns.OpenOptions("Range Vision")
				r:Sleep(1)
				local range = ns.rangePage
				r:Verdict(ns.PageOnScreen("Range Vision") and range ~= nil and range.cells.You:IsVisible(), ("Range Vision opens, its places shown (page %s, made %s, cell %s)"):format(
						tostring(ns.PageOnScreen("Range Vision")), tostring(range ~= nil), tostring(range and range.cells.You:IsVisible())))
				r:Shot("Range Vision, Style left out", { behind = _G.SettingsPanel })
				end -- (Visions loaded)
			end
			-- (Ticked back and loaded again after the reload: runs 1-5. Proven, ticked
			-- back with no Reload box: they load again from your next /reload.)
			if r:Proven("ticking them back and the reload after (loadparts runs 1-5)") then
				for _, p in ipairs(Active(r)) do ns.SetModuleWanted(p.part, true) end
				if StaticPopup_Hide then StaticPopup_Hide(ns.MODULES_RELOAD_POPUP) end
				r:Log("ticked back on: they load again from your next /reload")
			else
				Flip(r, true)
			end
		end },
		{ key = "back", title = "both back",
			proven = "loadparts runs 1-5: every part loaded again, settings kept, frames and pages back",
			run = function(r)
			local data = Data()
			r:Verdict(CinematicDB.moduleDefaults == nil, "the copy of their defaults gone from the saved settings")
			for _, p in ipairs(Active(r)) do
				r:Verdict(ns.ModuleLoaded(p.part), p.label .. " loaded again")
				local want = data.settings and data.settings[p.setting]
				r:Verdict(ns.db[p.setting] == want, ("%s' setting still %s"):format(p.label, tostring(ns.db[p.setting])))
				for _, name in ipairs(p.frames) do
					r:Verdict(rawget(_G, name) ~= nil, name .. " made again")
				end
				Pages(r, p, true, p.label .. "' pages back")
			end
			r:Log(("memory %.0f KB (step 2: %.0f)"):format(MemoryKB() or -1, data.memOn or -1))
		end },
	},
})
