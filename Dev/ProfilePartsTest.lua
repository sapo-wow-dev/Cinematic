-- /cine debug profileparts: picking Auto-Hide UI or Blank Slate leaves
-- Visions and Cameras out (their Load boxes unticked) and asks to reload with
-- the Load boxes' own Reload box (ns.AskModulesReload, Modules.lua: same box,
-- same words, where the game puts its boxes); another built-in ticks them
-- back (ns.ProfilePartsPicked, Profiles/Profiles.lua). Through the real
-- Reload UI button both ways: your two clicks (three if they start left out).
-- (Run 1, 2026-11-22: the box had a spot of its own, under the welcome window:
-- "look at where we display it for others", so it's the shared box now. Run 2:
-- both were already left out, the pick changed nothing, no box came, and it
-- waited on one: now loaded first, and never a wait with no box.) Steps:
--   1 ready    any left out at the start: all ticked, the box says load
--              them; you click Reload UI (none: no reload)
--   (Run 4, 2026-11-22: "make the windows popout at the same location": the
--   boxes all open at the game's spot. Moving the window under each box was
--   wrong: "the cine welcome windows moves down each time a popup shows".
--   Now the window stays put and the box draws over it (the window one layer
--   under the game's boxes). Steps 2 and 4 put the window high, as a drag
--   would, so the box lands on it.)
--   2 pick     the welcome window open, Auto-Hide UI's card clicked: both
--              wanted out; the box up, the Load boxes' one, its words, the
--              game's spot and layer (as the game's other boxes), clear of
--              the window (shot); you click Reload UI in it
--   3 leftout  after that reload: neither loaded, the copy of their defaults
--              kept, still Auto-Hide UI; Balanced's card: both wanted, the
--              box says load them (shot); you click Reload UI again
--   4 back     after it: both loaded, the copy gone, on Balanced; then
--              /cine profile blank slate (the box, no welcome window) and
--              /cine profile balanced (no box: nothing to reload)
--   5 offswitches  nothing to click (run alone: /cine debug profileparts 5):
--              Balanced, then Auto-Hide UI's card and /cine profile blank
--              slate: every wheel switch and the Keyboard Map's off, the
--              shelf's two links drawn off, the menu wheel's key dead, an
--              open map closed and not opening again (Balanced: all on)
-- Your profile and both Load boxes put back at the end. (Stopped while
-- they're out: wanted again, from your next /reload.)
-- Into CinematicDB.profilePartsTestLog. Dev copy only.
local _, ns = ...

-- (Style and Atmosphere too since 2026-11-22, where the copy has them: Modules.lua's parts.)
local PARTS = {}
for _, part in ipairs({ "visions", "cameras", "style", "atmosphere" }) do
	if ns.MODULE_KEYS and ns.MODULE_KEYS[part] then PARTS[#PARTS + 1] = part end
end
-- (The parts kept and put back: PARTS and Quality of Life, which the
-- profiles' picks leave out too. Not in PARTS: its words aren't the box's.)
local KEPT = {}
for _, part in ipairs(PARTS) do KEPT[#KEPT + 1] = part end
if ns.MODULE_KEYS and ns.MODULE_KEYS.qol then KEPT[#KEPT + 1] = "qol" end
-- (Modules.lua's reasons, ns.ReloadReasons: "Reload now to unload Visions, Cameras, Atmosphere".)
local NAMES = { visions = "Visions", cameras = "Cameras", style = "Style", atmosphere = "Atmosphere" }
local function Words(kind, parts)
	local list = { "Reload now to " .. kind .. " " }
	for _, part in ipairs(parts or PARTS) do list[#list + 1] = NAMES[part] end
	return list
end

-- The welcome audit's checks (2026-11-22), on the window as it is.
-- Each shown text in a frame, its children walked.
local function EachText(frame, fn)
	if not (frame and frame.IsVisible and frame:IsVisible()) then return end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.GetText and region.IsVisible and region:IsVisible() and region:GetObjectType() == "FontString" then
			fn(region)
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do EachText(child, fn) end
end
local function WelcomeHas(words)
	local found
	EachText(rawget(_G, "CinematicWelcome"), function(fs)
		local t = fs:GetText()
		if type(t) == "string" and t:find(words, 1, true) then found = found or fs end
	end)
	return found
end
-- A shown button of the window by its words.
local function WelcomeButton(words)
	local fs
	EachText(rawget(_G, "CinematicWelcome"), function(each) if not fs and each:GetText() == words then fs = each end end)
	local b = fs and fs:GetParent()
	while b and not (b.Click and b:GetObjectType() == "Button") do b = b:GetParent() end
	return b
end
-- Nothing cut off ("Out..." for Out of fights, "Shoulder C...": run 8), and
-- the tour only with two stops or more (parts left out: Fading UI alone).
local function WelcomeLook(r, what)
	local welcome = rawget(_G, "CinematicWelcome")
	if not (welcome and welcome:IsVisible()) then
		r:Verdict(false, what .. ": the welcome window is up")
		return
	end
	local cut = {}
	EachText(welcome, function(fs)
		if fs.IsTruncated and fs:IsTruncated() then cut[#cut + 1] = tostring(fs:GetText()) end
	end)
	r:Verdict(#cut == 0, ("%s: no words cut off in the window (%s)"):format(what, table.concat(cut, " | ")))
	if welcome.page == 1 then
		local allIn = true
		for _, part in ipairs(PARTS) do allIn = allIn and ns.ModuleLoaded(part) end
		-- (Both the row's tour button and the open shelf's play button: either
		-- saying Watch the tour with parts out promises what won't play.)
		local tour = WelcomeHas(ns.L["Watch the tour"]) ~= nil
		r:Verdict(tour == allIn, ("%s: Watch the tour %s (all parts loaded %s)"):format(what,
			tour and "shown" or "gone", tostring(allIn)))
	end
end
-- Customize (Next) and back: with Atmosphere out, no Look or Sound section
-- (they did nothing), no greyed Show me; nothing cut off there either.
local function CustomizeLook(r, what)
	local next = WelcomeButton(ns.L["Next"])
	if not next then
		r:Verdict(false, what .. ": a Next button to Customize")
		return false
	end
	next:Click()
	r:Sleep(0.5)
	local welcome = rawget(_G, "CinematicWelcome")
	r:Verdict(welcome and welcome.page == 2 or false, what .. ": Customize open (page " .. tostring(welcome and welcome.page) .. ")")
	WelcomeLook(r, what .. " Customize")
	if not ns.ModuleLoaded("atmosphere") then
		local look, sound = WelcomeHas(ns.L["How should the world look?"]), WelcomeHas(ns.L["How much music?"])
		local look2 = false
		EachText(welcome, function(fs)
			local t = fs:GetText()
			if t == ns.L["Look"] or t == ns.L["Sound"] then look2 = true end
		end)
		r:Verdict(not look and not sound and not look2,
			what .. ": Atmosphere out: no Look or Sound section in Customize")
	end
	r:Verdict(WelcomeHas(ns.L["Nothing to show here."]) == nil, what .. ": no greyed Show me in Customize")
	return true
end
local function BackToLevels(r)
	local back = WelcomeButton(ns.L["< Back"])
	if back then back:Click() end
	r:Sleep(0.3)
end

local TOUCHED = { "Auto-Hide UI", "Balanced", "Blank Slate", "Shoulder Cam" }

local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end

local function Data()
	CinematicDB.profilePartsTestData = CinematicDB.profilePartsTestData or {}
	return CinematicDB.profilePartsTestData
end

local function Popup(which)
	return StaticPopup_FindVisible and StaticPopup_FindVisible(which or ns.MODULES_RELOAD_POPUP)
end

local function PopupText(popup)
	local t = popup and (popup.text or popup.Text or (popup:GetName() and _G[popup:GetName() .. "Text"]))
	local text = t and t.GetText and t:GetText()
	return type(text) == "string" and text or ""
end

-- The frame's edges in screen pixels (scales apart); nil if not placed.
local function Edges(frame)
	if not frame then return nil end
	local s = frame:GetEffectiveScale()
	local l, b, w, h = frame:GetRect()
	if not (l and b and w and h) then return nil end
	return { left = l * s, bottom = b * s, right = (l + w) * s, top = (b + h) * s }
end

local function Overlaps(a, b)
	return a and b and a.left < b.right and b.left < a.right and a.bottom < b.top and b.bottom < a.top
end

local function Cards()
	local list, byName = ns.WelcomeCards and ns.WelcomeCards() or {}, {}
	for i, level in ipairs(ns.WELCOME_LEVELS or {}) do byName[level.profile] = list[i] end
	return byName
end

-- The welcome window high, as if you'd dragged it up: right where the
-- game's boxes open. Its top (screen pixels).
local function WindowHigh()
	local welcome = rawget(_G, "CinematicWelcome")
	if not welcome then return nil end
	welcome:ClearAllPoints()
	welcome:SetPoint("TOP", UIParent, "TOP", 0, -60)
	local e = Edges(welcome)
	return e and e.top
end

-- (A pick on the welcome window that asks to reload: the window back after
-- it, the user 2026-11-22. Welcome.lua opens it 1 s after the reload.)
local function WelcomeBack(r, what)
	r:Sleep(1.5)
	local welcome = rawget(_G, "CinematicWelcome")
	r:Verdict(welcome and welcome:IsShown() and true or false,
		what .. " picked on the welcome window: the window back after the reload")
	-- (Where it was, not the middle: run 6.)
	local was, e = Data().windowTop, Edges(welcome)
	r:Verdict(was and e and math.abs(e.top - was) < 2 or false,
		("%s: the window back where it was (top %.0f, was %.0f)"):format(what, e and e.top or -1, was or -1))
	r:Verdict(CinematicDB.welcomeAfterReload == nil, what .. ": the mark gone once back")
end
-- The window stays where it was while the box is up, and the box draws over
-- it (a higher layer).
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6,
	FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local function CheckStill(r, what, popup, highTop)
	local welcome = rawget(_G, "CinematicWelcome")
	local box, win = Edges(popup), Edges(welcome)
	local boxLayer, winLayer = popup:GetFrameStrata(), welcome and welcome:GetFrameStrata()
	r:Fields(what .. " window", {
		top = function() return win and math.floor(win.top + 0.5) end,
		was = function() return highTop and math.floor(highTop + 0.5) end,
		boxBottom = function() return box and math.floor(box.bottom + 0.5) end,
		layers = function() return ("box %s, window %s"):format(tostring(boxLayer), tostring(winLayer)) end,
	})
	if not (win and highTop) then
		r:Log(what .. ": the window's place unreadable (offline): not checked")
	else
		r:Verdict(math.abs(win.top - highTop) < 2,
			("%s: the welcome window stayed put (top %.0f, was %.0f)"):format(what, win.top, highTop))
	end
	r:Verdict((STRATA[boxLayer] or 0) > (STRATA[winLayer] or 0),
		("%s: the box draws over the window (box %s, window %s)"):format(what, tostring(boxLayer), tostring(winLayer)))
end

local function Wanted(r, want, what)
	for _, part in ipairs(PARTS) do
		local key = ns.MODULE_KEYS[part]
		r:Verdict(ns.ModuleWanted(part) == want, ("%s: %s %s (CinematicDB.%s = %s, loaded %s)"):format(what, part,
			want and "wanted" or "left out", key, tostring(CinematicDB[key]), tostring(ns.ModuleLoaded(part))))
	end
end

local function Loaded(r, want, what)
	for _, part in ipairs(PARTS) do
		r:Verdict(ns.ModuleLoaded(part) == want, ("%s: %s %s"):format(what, part, want and "loaded" or "not loaded"))
	end
end

-- The box: the Load boxes' (one name), its words, the game's own spot and
-- layer: where the game's first box sits (StaticPopup1, its strata as made),
-- and, with the welcome window open, not on it.
-- Every box's width, by name (CinematicDB: across the reloads).
local function NoteBoxWidth(r, what, popup)
	local widths = Data().boxWidths or {}
	Data().boxWidths = widths
	widths[what] = math.floor(popup:GetWidth() + 0.5)
	r:Log(("%s: box %d wide"):format(what, widths[what]))
end
-- All the boxes seen this run, ours and the game's notice, one width.
local function BoxesMatch(r)
	local widths, list, first, same = Data().boxWidths or {}, {}, nil, true
	for what, w in pairs(widths) do
		list[#list + 1] = what .. " " .. w
		first = first or w
		if w ~= first then same = false end
	end
	table.sort(list)
	r:Verdict(#list >= 3 and same, "every box one width: " .. table.concat(list, ", "))
end
local function CheckBox(r, what, words)
	local popup = Popup()
	local text = PopupText(popup)
	local edges = Edges(popup)
	r:Fields(what .. " box", {
		found = function() return popup ~= nil end,
		name = function() return popup and popup:GetName() end,
		strata = function() return popup and popup:GetFrameStrata() end,
		at = function() return edges and ("%.0f,%.0f-%.0f,%.0f"):format(edges.left, edges.bottom, edges.right, edges.top) end,
		point = function()
			if not popup then return nil end
			local p, rel, rp, x, y = popup:GetPoint(1)
			return ("%s %s %s %s %s"):format(tostring(p), rel and rel.GetName and rel:GetName() or tostring(rel),
				tostring(rp), tostring(x), tostring(y))
		end,
		text = function() return text end,
		why = function() return ns.ReloadReasons and ns.ReloadReasons() end,
		cover = function() local c = ns.ReloadCover and ns.ReloadCover() return c and c:IsVisible() end,
		others = function()
			local n = 0
			for i = 1, (_G.STATICPOPUP_NUMDIALOGS or 4) do
				local d = _G["StaticPopup" .. i]
				if d and d:IsShown() and d ~= popup then n = n + 1 end
			end
			return n
		end,
	})
	r:Verdict(popup ~= nil, what .. ": the Load boxes' Reload box is up (" .. tostring(ns.MODULES_RELOAD_POPUP) .. ")")
	if not popup then return nil end
	-- (The box says one plain sentence; the reasons by name only in
	-- ns.ReloadReasons: new players didn't know "Quality of Life", the user
	-- 2026-12-08.)
	local plain = ns.L["Cinematic needs a reload for some changes to take effect."]
	r:Verdict(text == plain, ("%s: the box says the plain sentence: %s"):format(what, text))
	local why = ns.ReloadReasons and ns.ReloadReasons() or ""
	local ok = true
	for _, word in ipairs(words) do
		if not why:find(word, 1, true) then ok = false end
	end
	r:Verdict(ok, ("%s: says %s: %s"):format(what, table.concat(words, " + "), why))
	-- (Every box one width, the game's: ours widened to one line didn't match
	-- the game's other boxes, run 7. Each box's width, kept across reloads,
	-- for BoxesMatch.)
	local region = popup.text or popup.Text or _G[(popup:GetName() or "") .. "Text"]
	local textEdges, boxEdges = Edges(region), Edges(popup)
	r:Verdict(textEdges and boxEdges and textEdges.left >= boxEdges.left and textEdges.right <= boxEdges.right or false,
		("%s: the words inside the box (words %.0f-%.0f, box %.0f-%.0f)"):format(what,
			textEdges and textEdges.left or -1, textEdges and textEdges.right or -1,
			boxEdges and boxEdges.left or -1, boxEdges and boxEdges.right or -1))
	NoteBoxWidth(r, what, popup)
	-- (One box of ours at a time: Shoulder Cam showed the parts' box and
	-- Edit Mode's together, run 8. The game's own, a group invite, may be up.)
	local ours = {}
	for i = 1, (_G.STATICPOPUP_NUMDIALOGS or 4) do
		local d = _G["StaticPopup" .. i]
		if d and d ~= popup and d:IsShown() and type(d.which) == "string" and d.which:find("^CINEMATIC_") then
			ours[#ours + 1] = d.which
		end
	end
	r:Verdict(#ours == 0, ("%s: no other box of ours up (%s)"):format(what, table.concat(ours, ", ")))
	r:Verdict(popup:GetFrameStrata() == "DIALOG", what .. ": the game's layer for its boxes: " .. tostring(popup:GetFrameStrata()))
	-- (The game's spot: the first of its boxes, top middle, as the Edit Mode
	-- box in the user's screenshot.)
	-- (Under another of the game's boxes when one's up first: the game stacks
	-- them, run 4 had a group invite.)
	local p, rel = popup:GetPoint(1)
	local relName = rel and rel.GetName and rel:GetName() or ""
	r:Verdict(p == "TOP" and (rel == UIParent or rel == nil or relName:find("^StaticPopup%d") ~= nil),
		("%s: at the game's spot (top middle, or under its box before: %s), not moved"):format(what, relName))
	local welcome = rawget(_G, "CinematicWelcome")
	if welcome and welcome:IsShown() then
		local win = Edges(welcome)
		r:Log(("%s: box %.0f-%.0f, window %.0f-%.0f high, on it %s (fine: the box draws over it)"):format(
			what, edges and edges.bottom or -1, edges and edges.top or -1, win and win.bottom or -1, win and win.top or -1,
			tostring(Overlaps(edges, win))))
	end
	return popup
end

-- You click Reload UI in the box (the real button: on Forever the secure one
-- over it): the run picks up at the next step after the reload.
local function ClickReload(r, popup)
	if not (popup and popup:IsShown()) then
		r:Fail("no Reload box up: no reload to click, the rest can't run")
		return
	end
	r:SaveResume()
	Data().reloadAsked = time()
	r:WaitFor("Click Reload UI in the game's box.", { check = function() return false end })
	-- (Never here: the reload ends the run's session. Still waiting: no reload.)
	r:Fail("no reload: " .. tostring(popup and popup:IsShown()))
end

ns.TestKit.Define({
	name = "profileparts",
	key = "profilePartsTest",
	-- (The game's own popup, the Edit Mode box shown from here: with the
	-- gamepad UI on it'd leave the game's bindings blamed on us till /reload,
	-- every later test too; known.lua gamepad-popup-from-test-code.)
	gamepad = false,
	title = "Profiles leave out Visions, Cameras and Style",
	about = "Auto-Hide UI leaves Visions + Cameras out, Balanced loads them: two clicks on Reload UI",
	settings = { "fadeUI" },
	context = function()
		local each = {}
		for _, part in ipairs(PARTS) do
			each[#each + 1] = ("%s loaded %s wanted %s"):format(part, tostring(ns.ModuleLoaded(part)), tostring(ns.ModuleWanted(part)))
		end
		return ("profile %s; %s; defaults copy %s"):format(tostring(ns.ActiveProfile and ns.ActiveProfile()),
			table.concat(each, "; "), tostring(CinematicDB.moduleDefaults ~= nil))
	end,
	putBack = function(extra)
		if StaticPopup_Hide then StaticPopup_Hide(ns.MODULES_RELOAD_POPUP) end
		local welcome = rawget(_G, "CinematicWelcome")
		if welcome and welcome:IsShown() then welcome:Hide() end
		local said = {}
		if type(extra.profile) == "string" and ns.ActiveProfile() ~= extra.profile and not InCombatLockdown() then
			ns.SetProfile(extra.profile)
			said[#said + 1] = "profile " .. extra.profile
		end
		for _, name in ipairs(TOUCHED) do
			local saved = extra["saved:" .. name]
			if saved ~= nil and ns.db.profiles then ns.db.profiles[name] = saved ~= false and Copy(saved) or nil end
		end
		local reload = false
		for _, part in ipairs(KEPT) do
			local was = extra["wanted:" .. part]
			if was ~= nil and ns.ModuleWanted(part) ~= was then
				ns.SetModuleWanted(part, was)
				said[#said + 1] = ("%s %s"):format(part, was and "wanted" or "left out")
			end
			if ns.ModuleWanted(part) ~= ns.ModuleLoaded(part) then reload = true end
		end
		if extra.shoulderNoticed ~= nil then ns.db.shoulderCamNoticed = extra.shoulderNoticed or nil end
		ns.db.fadeUI = false
		CinematicDB.profilePartsTestData = nil
		if reload then said[#said + 1] = "takes your next /reload" end
		return #said > 0 and ("put back: " .. table.concat(said, ", ")) or "profile and Load boxes as they were"
	end,
	steps = {
		{ key = "ready", title = "all loaded to start", run = function(r)
			-- (The new welcome window (Forever, retail) since 2026-12-08 has no profile
			-- cards: Dev/WelcomeWinTest.lua tests its leaving parts out.)
			r:Require(not (ns.WelcomeForever and ns.WelcomeForever.Default), "the old welcome window: the new one (Forever, retail) has no profile cards (welcomewin tests it)")
			r:Keep("profile", ns.ActiveProfile())
			r:Keep("shoulderNoticed", ns.db.shoulderCamNoticed or false)
			for _, part in ipairs(KEPT) do r:Keep("wanted:" .. part, ns.ModuleWanted(part)) end
			for _, name in ipairs(TOUCHED) do
				local saved = ns.db.profiles and ns.db.profiles[name]
				r:Keep("saved:" .. name, saved and Copy(saved) or false)
			end
			CinematicDB.profilePartsTestData = nil
			local out = {}
			for _, part in ipairs(PARTS) do
				if not ns.ModuleLoaded(part) then out[#out + 1] = part end
			end
			if #out == 0 then
				r:Pass("all loaded already: no reload first")
				return
			end
			r:Log("left out at the start: " .. table.concat(out, ", ") .. "; all ticked, a reload first")
			for _, part in ipairs(PARTS) do ns.SetModuleWanted(part, true) end
			ns.AskModulesReload()
			local popup = CheckBox(r, "Loading them", Words("load", out))
			ClickReload(r, popup)
		end },
		{ key = "pick", title = "Auto-Hide UI on the welcome window", run = function(r)
			if not ns.ProfileChosen() then
				r:Fail("no profile picked yet on this character: the first pick asks about game settings first")
				return
			end
			Loaded(r, true, "to start")
			r:Verdict(CinematicDB.moduleDefaults == nil, "no copy of their defaults while they're loaded")
			ns.ShowWelcome()
			r:Sleep(0.5)
			local cards = Cards()
			-- (Already on Auto-Hide UI: Balanced first, so the click picks it.)
			if ns.ActiveProfile() == "Auto-Hide UI" and cards.Balanced then
				cards.Balanced:Click()
				r:Sleep(0.3)
			end
			if not cards["Auto-Hide UI"] then
				r:Fail("no Auto-Hide UI card on the welcome window")
				return
			end
			local highTop = WindowHigh()
			r:Log(("the welcome window put high (as a drag would): top %.0f"):format(highTop or -1))
			cards["Auto-Hide UI"]:Click()
			ns.db.fadeUI = false
			r:Sleep(0.5)
			r:Verdict(ns.ActiveProfile() == "Auto-Hide UI", "Auto-Hide UI picked: " .. tostring(ns.ActiveProfile()))
			Wanted(r, false, "Auto-Hide UI")
			local copied = type(CinematicDB.moduleDefaults) == "table"
			for _, part in ipairs(PARTS) do copied = copied and CinematicDB.moduleDefaults[part] ~= nil end
			r:Verdict(copied, "every part's defaults copied as they're switched off")
			local popup = CheckBox(r, "Auto-Hide UI", Words("unload"))
			if popup then CheckStill(r, "Auto-Hide UI", popup, highTop) end
			Data().windowTop = highTop
			if popup then r:Shot("the box with the welcome window", { behind = { popup, rawget(_G, "CinematicWelcome") } }) end
			ClickReload(r, popup)
		end },
		{ key = "leftout", title = "left out, then Balanced", run = function(r)
			r:Log(("reloaded %s s after the box"):format(tostring(Data().reloadAsked and (time() - Data().reloadAsked))))
			Loaded(r, false, "after Reload UI")
			Wanted(r, false, "after Reload UI")
			r:Verdict(ns.ActiveProfile() == "Auto-Hide UI", "still Auto-Hide UI: " .. tostring(ns.ActiveProfile()))
			local kept = type(CinematicDB.moduleDefaults) == "table"
			for _, part in ipairs(PARTS) do kept = kept and CinematicDB.moduleDefaults[part] ~= nil end
			r:Verdict(kept, "their defaults' copy kept while they're out")
			r:Verdict(not ns.settingsCanvases or ns.settingsCanvases["Roll Vision"] == nil, "Visions' pages gone")
			r:Verdict(not ns.settingsCanvases or ns.settingsCanvases["Scenes"] == nil, "Cameras' pages gone")
			WelcomeBack(r, "Auto-Hide UI")
			ns.ShowWelcome()
			r:Sleep(0.5)
			WelcomeLook(r, "parts out")
			if CustomizeLook(r, "parts out") then BackToLevels(r) end
			local cards = Cards()
			-- Shoulder Cam's card with Cameras out: the card's yes kept (it
			-- was lost: ns.ShoulderCamAgree is Cameras' own), one box.
			if cards["Shoulder Cam"] then
				ns.db.shoulderCamNoticed = nil
				cards["Shoulder Cam"]:Click()
				ns.db.fadeUI = false
				r:Sleep(0.5)
				r:Verdict(ns.db.shoulderCamNoticed == true,
					("Shoulder Cam with Cameras out: its yes kept (%s; ShoulderCamAgree there %s)"):format(
						tostring(ns.db.shoulderCamNoticed), tostring(ns.ShoulderCamAgree ~= nil)))
				local up = 0
				for i = 1, (_G.STATICPOPUP_NUMDIALOGS or 4) do
					local d = _G["StaticPopup" .. i]
					if d and d:IsShown() and type(d.which) == "string" and d.which:find("^CINEMATIC_") then up = up + 1 end
				end
				r:Verdict(up == 1, ("Shoulder Cam: one box of ours (%d)"):format(up))
				WelcomeLook(r, "Shoulder Cam picked")
			end
			if not cards.Balanced then
				r:Fail("no Balanced card on the welcome window")
				return
			end
			cards.Balanced:Click()
			ns.db.fadeUI = false
			r:Sleep(0.5)
			r:Verdict(ns.ActiveProfile() == "Balanced", "Balanced picked: " .. tostring(ns.ActiveProfile()))
			Wanted(r, true, "Balanced")
			local popup = CheckBox(r, "Balanced", Words("load"))
			-- A layout switch wanting a reload too (Shoulder Cam's, run 8), by
			-- its own call (Layouts.lua OfferReload; the layout on now, so the
			-- switch after the reload is to where it is): still one box, both
			-- reasons in it.
			local layout = ns.ActiveLayoutName and ns.ActiveLayoutName()
			if layout and ns.OfferLayoutReload then
				ns.OfferLayoutReload(layout)
				r:Sleep(0.3)
				popup = CheckBox(r, "Balanced + Edit Mode layout", { "Reload now to load ", "Visions", "switch Edit Mode layouts" })
			else
				r:Log("no Edit Mode here: the layout's reason not tried")
			end
			if popup then r:Shot("the one box: the parts and the layout", { behind = { popup, rawget(_G, "CinematicWelcome") } }) end
			ClickReload(r, popup)
		end },
		{ key = "back", title = "both back; /cine profile", run = function(r)
			r:Log(("reloaded %s s after the box"):format(tostring(Data().reloadAsked and (time() - Data().reloadAsked))))
			Loaded(r, true, "after Reload UI")
			r:Verdict(CinematicDB.moduleDefaults == nil, "the copy of their defaults gone once loaded")
			r:Verdict(ns.ActiveProfile() == "Balanced", "still Balanced: " .. tostring(ns.ActiveProfile()))
			r:Verdict(ns.settingsCanvases and ns.settingsCanvases["Roll Vision"] ~= nil and ns.settingsCanvases["Scenes"] ~= nil
				and true or false, "their pages back")
			WelcomeBack(r, "Balanced")
			WelcomeLook(r, "all loaded")
			-- Customize a choice: your own profile from Balanced. Back on the
			-- levels it still reads as Balanced (it read as nothing picked).
			if CustomizeLook(r, "all loaded") then
				local option
				local function Find(frame)
					if option or not (frame and frame:IsVisible()) then return end
					local c = frame.choice
					if c and c.part and not c.vision and not c.theme and not c.custom and not frame.active then option = frame end
					for _, child in ipairs({ frame:GetChildren() }) do Find(child) end
				end
				Find(rawget(_G, "CinematicWelcome"))
				if option then
					option:Click()
					r:Sleep(0.5)
					local own = ns.ActiveProfile()
					r:Log(("Customize: %s %s picked: on %s, from %s"):format(tostring(option.choice.part),
						tostring(option.choice.label), tostring(own), tostring(ns.ProfileFrom and ns.ProfileFrom(own))))
					BackToLevels(r)
					local gold = {}
					for name, card in pairs(Cards()) do if card.active then gold[#gold + 1] = name end end
					r:Verdict(#gold == 1 and gold[1] == "Balanced",
						("your own setup from Balanced: Balanced's card gold (%s)"):format(table.concat(gold, ", ")))
					WelcomeLook(r, "your own setup")
					if own ~= "Balanced" and ns.ProfileExists(own) then
						ns.SetProfile("Balanced")
						ns.DeleteProfile(own)
						r:Log("your own setup removed: " .. tostring(own))
					end
				else
					r:Log("Customize: no choice to click")
					BackToLevels(r)
				end
			end
			r:Verdict(ns.ReloadBoxText and ns.ReloadBoxText() == nil or false,
				"after the reload: nothing left to reload (" .. tostring(ns.ReloadBoxText and ns.ReloadBoxText()) .. ")")
			local welcome = rawget(_G, "CinematicWelcome")
			if welcome and welcome:IsShown() then welcome:Hide() end
			ns.HandleSlash("profile blank slate")
			ns.db.fadeUI = false
			r:Sleep(0.5)
			r:Verdict(ns.ActiveProfile() == "Blank Slate", "Blank Slate picked: " .. tostring(ns.ActiveProfile()))
			Wanted(r, false, "Blank Slate")
			r:Verdict(CinematicDB.welcomeAfterReload == nil, "/cine profile: no welcome window after its reload")
			local popup = CheckBox(r, "Blank Slate", Words("unload"))
			if popup then r:Shot("the box, no welcome window", { behind = popup }) end
			ns.HandleSlash("profile balanced")
			ns.db.fadeUI = false
			r:Sleep(0.5)
			Wanted(r, true, "Balanced again")
			r:Verdict(Popup() == nil, "Balanced again: nothing to reload, the box gone")
			-- Another of our boxes (Edit Mode's, never clicked: hidden by the test)
			-- with the window high: moved under it, then back to that spot.
			ns.ShowWelcome()
			r:Sleep(0.5)
			local highTop = WindowHigh()
			r:Sleep(0.2)
			StaticPopup_Show("CINEMATIC_LAYOUT_RELOAD") -- dont-ok: gamepad-popup-from-test-code (the game's own box; gamepad = false)
			r:Sleep(0.5)
			local editBox = Popup("CINEMATIC_LAYOUT_RELOAD")
			r:Verdict(editBox ~= nil, "the Edit Mode box is up")
			if editBox then
				NoteBoxWidth(r, "Edit Mode box", editBox)
				CheckStill(r, "Edit Mode box", editBox, highTop)
				r:Shot("the Edit Mode box over the window, which stayed put", { behind = { editBox, rawget(_G, "CinematicWelcome") } })
				StaticPopup_Hide("CINEMATIC_LAYOUT_RELOAD")
			end
			r:Sleep(0.5)
			welcome = rawget(_G, "CinematicWelcome")
			local e = Edges(welcome)
			r:Verdict(e and highTop and math.abs(e.top - highTop) < 2 or false,
				("box gone: the window still where it was (top %.0f, was %.0f)"):format(e and e.top or -1, highTop or -1))
			-- The first pick's notice (Agree / Cancel), shown for a moment as
			-- on a new character: no profile picked, not seen. Both put back,
			-- the box hidden (no Agree, no Cancel).
			local realChosen, seen = ns.ProfileChosen, ns.db.gameSettingsNoticeSeen
			ns.ProfileChosen = function() return false end
			ns.db.gameSettingsNoticeSeen = nil
			local okAsk, askErr = pcall(ns.GameSettingsAgreed, nil)
			ns.ProfileChosen, ns.db.gameSettingsNoticeSeen = realChosen, seen
			if not okAsk then r:Log("the notice: " .. tostring(askErr)) end
			r:Sleep(0.5)
			local notice = Popup("CINEMATIC_GAME_SETTINGS_NOTICE")
			r:Verdict(notice ~= nil, "the first pick's notice is up")
			if notice then
				NoteBoxWidth(r, "first pick's notice", notice)
				r:Shot("the first pick's notice, the game's width", { behind = { notice, rawget(_G, "CinematicWelcome") } })
				StaticPopup_Hide("CINEMATIC_GAME_SETTINGS_NOTICE")
			end
			BoxesMatch(r)
			if welcome then welcome:Hide() end
		end },
		-- (2026-11-22, the user: Blank Slate and Auto-Hide UI had Wheels and
		-- Keyboard Map on. Nothing to click: run alone with "5".)
		{ key = "offswitches", title = "Auto-Hide UI and Blank Slate: wheels + Keyboard Map off",
			proven = "profileparts 5 run 1 (Forever, 2026-11-22): 23 pass, 0 fail", run = function(r)
			r:Keep("profile", ns.ActiveProfile())
			for _, part in ipairs(KEPT) do r:Keep("wanted:" .. part, ns.ModuleWanted(part)) end
			for _, name in ipairs(TOUCHED) do
				local saved = ns.db.profiles and ns.db.profiles[name]
				r:Keep("saved:" .. name, saved and Copy(saved) or false)
			end
			if not ns.ProfileChosen() then
				r:Fail("no profile picked yet on this character: the first pick asks about game settings first")
				return
			end
			local KEYS = { "wheelMasterOn", "wheelYoursOn", "wheelCameraOn", "wheelMenuOn", "wheelMarkerOn",
				"wheelWorldOn", "wheelVisionOn", "keyboardMap" }
			local function Keys(want, what)
				local wrong = {}
				for _, key in ipairs(KEYS) do
					if (ns.db[key] ~= false) ~= want then wrong[#wrong + 1] = key .. "=" .. tostring(ns.db[key]) end
				end
				r:Verdict(#wrong == 0, ("%s: all 8 %s (wrong: %s)"):format(what, want and "on" or "off",
					#wrong > 0 and table.concat(wrong, ", ") or "none"))
			end
			-- The shelf's two links' switches, as drawn, and as ShowMe reads them.
			local function Links(want, what)
				for _, page in ipairs({ "Your wheels", "Keyboard Map" }) do
					local sw
					local function Find(f)
						if sw or not f then return end
						if f.link and f.link.page == page and f.switch then sw = f.switch return end
						for _, child in ipairs({ f:GetChildren() }) do Find(child) end
					end
					Find(rawget(_G, "CinematicWelcome"))
					local on = ns.ShowMeOn("page:" .. page)
					r:Verdict(on == want, ("%s: %s link reads %s"):format(what, page, on and "on" or "off"))
					-- (Painted while the shelf shows: a hidden one isn't judged.)
					if sw and sw:IsVisible() then
						r:Verdict(sw.on == want, ("%s: %s link's switch drawn %s"):format(what, page, sw.on and "on" or "off"))
					else
						r:Log(("%s: %s link's switch not on screen (built %s)"):format(what, page, tostring(sw ~= nil)))
					end
				end
			end
			local function Wheel(off, what)
				local menu = rawget(_G, "CinematicMenuWheel")
				if menu then
					r:Verdict((menu:GetAttribute("cineoff") == true) == off, ("%s: the menu wheel's key %s (cineoff %s)"):format(
						what, off and "does nothing" or "opens it", tostring(menu:GetAttribute("cineoff"))))
				else
					r:Log(what .. ": no menu wheel frame")
				end
			end
			local function Map(what)
				ns.KeyboardMapOpen()
				r:Verdict(not ns.KeyboardMapShown(), what .. ": the Keyboard Map won't open")
				if ns.KeyboardMapShown() then ns.KeyboardMapClose() end
			end
			local function Pick(name, how)
				if how == "card" then
					local card = Cards()[name]
					if not card then
						r:Fail("no " .. name .. " card on the welcome window")
						return false
					end
					card:Click()
				else
					ns.HandleSlash("profile " .. name:lower())
				end
				ns.db.fadeUI = false
				r:Sleep(0.5)
				r:Verdict(ns.ActiveProfile() == name, name .. " picked: " .. tostring(ns.ActiveProfile()))
				return ns.ActiveProfile() == name
			end
			ns.ShowWelcome()
			r:Sleep(0.5)
			-- (Balanced first, and the next click a real pick. Off in Balanced too
			-- since 400907d7, 2026-12-04: Quality of life starts off in every profile.)
			if Pick("Balanced", "card") then
				Keys(false, "Balanced")
				Links(false, "Balanced")
				Wheel(true, "Balanced")
				Map("Balanced")
			end
			-- An open map closes when a profile turns its page off (Profiles.lua):
			-- its page turned on by hand first, as a player who wants it.
			ns.db.keyboardMap = true
			ns.KeyboardMapOpen(true)
			r:Verdict(ns.KeyboardMapShown(), "Balanced, its page turned on: the Keyboard Map opens")
			if Pick("Auto-Hide UI", "card") then
				r:Verdict(not ns.KeyboardMapShown(), "Auto-Hide UI: the open Keyboard Map closed")
				Keys(false, "Auto-Hide UI")
				Links(false, "Auto-Hide UI")
				Wheel(true, "Auto-Hide UI")
				Map("Auto-Hide UI")
				local welcome = rawget(_G, "CinematicWelcome")
				if welcome then r:Shot("Auto-Hide UI: the shelf's Wheels and Keyboard Map off", { behind = welcome }) end
			end
			if ns.KeyboardMapShown() then ns.KeyboardMapClose() end
			local welcome = rawget(_G, "CinematicWelcome")
			if welcome and welcome:IsShown() then welcome:Hide() end
			if Pick("Blank Slate", "slash") then
				Keys(false, "Blank Slate")
				Links(false, "Blank Slate")
				Wheel(true, "Blank Slate")
				Map("Blank Slate")
			end
			-- (Never reloaded: the parts' box hidden, the rest put back at the end.)
			if StaticPopup_Hide then StaticPopup_Hide(ns.MODULES_RELOAD_POPUP) end
		end },
	},
})

-- /cine debug profileshare: does a long profile code survive the game's own
-- copy and paste? (Support, 2026-12-08: a player's export, sent through Steam
-- chat, reached their friend exactly 5000 letters long, cut mid-settings, so
-- Import said it wasn't whole. Profiles/Share.lua's box has no letter limit.)
-- Steps:
--   1 sizes   hands off: each of your profiles' export length (how many go
--             past 5000), and the long test code's
--   short     hands off: each profile's short code (CINE2) next to its CINE1,
--             both read back the same; a cut or changed one refused
--   2 paste   you press Ctrl+V: a 12002-letter text put on the clipboard
--             outside the game before the run; its pasted length
--   3 copy    the long code (a real profile code, 12000+ letters) in the
--             Export box: its length there; you press Ctrl+C, click Copied;
--             then the Import box: you press Ctrl+V; the pasted length, where
--             it first differs, and whether Import reads it as whole (shot)
-- The clipboard is still the copied text after: its length read outside the game.
-- Into CinematicDB.profileShareTestLog. Dev copy only.
local function LongCode()
	-- (A whole profile code: no settings, a long note-like field Import ignores.)
	return ns.PackShared("CINE", 1, { format = 1, version = "test", name = "Long code test", settings = {},
		npcWord = "target", pad = ("0123456789"):rep(900) })
end

ns.TestKit.Define({
	name = "profileshare", key = "profileShareTest", title = "Profile share: a long code through copy and paste",
	about = "a 12000-letter profile code through Export Ctrl+C and Import Ctrl+V: is any of it lost?",
	gamepad = false,
	steps = {
		{ key = "sizes", title = "export lengths", handsOff = true, run = function(r)
			local over = 0
			for _, name in ipairs(ns.ProfileNames()) do
				local ok, text = pcall(ns.ExportProfile, name)
				local length = ok and type(text) == "string" and #text or -1
				if length > 5000 then over = over + 1 end
				r:Log(("profile %q: export %d letters%s"):format(name, length, ok and "" or " (error: " .. tostring(text) .. ")"))
			end
			r:Log(("%d profile(s) over 5000 letters; the test code: %d"):format(over, #LongCode()))
			r:Pass("lengths logged")
		end },
		-- The short codes (CINE2, the game's Deflate, 2026-12-09): every profile's
		-- next to its CINE1 form, both read back to the same settings; a cut or
		-- changed one is refused. (Offline, Tools/offline/sharepack.lua, on a
		-- stand-in codec: here the game's own.)
		{ key = "short", title = "short codes: sizes and both forms read", handsOff = true, run = function(r)
			r:Log("C_EncodingUtil: " .. (ns.CanPackShared() and "all four calls there" or "MISSING (Export writes CINE1)"))
			local function Same(a, b)
				if type(a) ~= type(b) then return false end
				if type(a) ~= "table" then return a == b end
				for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
				for k in pairs(b) do if a[k] == nil then return false end end
				return true
			end
			local allShort, allSame, total, totalLong, last = true, true, 0, 0, nil
			for _, name in ipairs(ns.ProfileNames()) do
				local short, long = ns.ExportProfile(name), ns.ExportProfile(name, true)
				local start = debugprofilestop()
				local a, whyA = ns.ReadSharedProfile(short)
				local readMs = debugprofilestop() - start
				local b = ns.ReadSharedProfile(long)
				local same = a ~= nil and b ~= nil and Same(a.settings, b.settings) and a.count == b.count
				allShort = allShort and short:find("^CINE2:") ~= nil
				allSame = allSame and same
				total, totalLong, last = total + #short, totalLong + #long, short
				r:Log(("profile %q: CINE2 %d letters, CINE1 %d (%d%%), read %.1f ms, %s%s"):format(name, #short, #long,
					math.floor(#short * 100 / #long), readMs, same and "same settings" or "DIFFERENT",
					a and "" or " (" .. tostring(whyA) .. ")"))
			end
			r:Log(("all profiles: %d letters short, %d long"):format(total, totalLong))
			r:Verdict(allShort, "every export is a CINE2 short code")
			r:Verdict(allSame, "every short code reads back to the same settings as its CINE1 form")
			if last then
				local body = last:sub(7)
				r:Verdict(select(2, ns.ReadSharedProfile("CINE2:" .. body:sub(1, -5))) == "broken", "a cut short code is refused")
				local flip = body:sub(30, 30) == "A" and "B" or "A"
				r:Verdict(select(2, ns.ReadSharedProfile("CINE2:" .. body:sub(1, 29) .. flip .. body:sub(31))) == "broken",
					"a short code with one letter changed is refused")
			end
		end },
		-- (Run q6132: the paste came out empty and the clipboard was empty after,
		-- so the copy and the paste are now told apart: this round pastes a
		-- 12000-letter text put on the clipboard outside the game, "<" ... ">"
		-- around 1200 rounds of 0123456789, before the game copies anything.)
		{ key = "paste", title = "Ctrl+V of a 12000-letter clipboard", run = function(r)
			ns.ShowImport()
			local box = _G.CinematicShareWindow.box
			r:WaitFor("Press Ctrl+V to paste into the Import box (don't copy anything first).", {
				check = function() return #(box:GetText() or "") > 0 end })
			r:Sleep(0.5) -- (a long paste: let it land)
			local raw = box:GetText() or ""
			local want = "<" .. ("0123456789"):rep(1200) .. ">"
			r:Log(("pasted raw %d letters (want %d); starts %q, ends %q"):format(#raw, #want, raw:sub(1, 12), raw:sub(-12)))
			r:Verdict(raw == want, "the game's paste kept every letter of the 12002")
			_G.CinematicShareWindow:Hide()
		end },
		{ key = "copy", title = "Ctrl+C from Export, Ctrl+V into Import", run = function(r)
			local code = LongCode()
			local back = ns.ReadSharedProfile(code)
			r:Verdict(back ~= nil, ("the test code reads back whole before any copy (%d letters)"):format(#code))
			ns.ShowReportText("Long code test", "Press Ctrl+C now (it's all selected), then click Copied below.", code)
			local window = _G.CinematicShareWindow
			local shown = window and window.box:GetText() or ""
			r:Verdict(shown == code, ("the Export box holds all of it: %d of %d letters"):format(#shown, #code))
			-- (Run qa5f9: the user had "issues copying", the clipboard unchanged
			-- after: who has the keyboard while the copy is asked for.)
			local function Focus()
				local f = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
				return f == window.box and "the Export box" or f and (f:GetName() or tostring(f)) or "nothing"
			end
			r:Log("keyboard focus as the box opens: " .. Focus())
			local ticker = C_Timer.NewTicker(1, function() r:Log("keyboard focus while asking: " .. Focus()) end, 20)
			r:WaitFor("Press Ctrl+C (the code is selected), then click Copied.", { buttons = { "Copied" } })
			ticker:Cancel()
			ns.ShowImport()
			local box = window.box
			r:WaitFor("Press Ctrl+V to paste it into the Import box.", {
				check = function() return #(box:GetText() or "") > 0 end })
			r:Sleep(0.5) -- (a long paste: let it land)
			local raw = box:GetText() or ""
			r:Log(("pasted raw %d letters; starts %q, ends %q"):format(#raw, raw:sub(1, 12), raw:sub(-12)))
			local got = raw:gsub("%s", "")
			local first
			for i = 1, math.max(#got, #code) do
				if got:byte(i) ~= code:byte(i) then first = i break end
			end
			r:Log(("pasted %d letters of %d; first difference at %s"):format(#got, #code, tostring(first or "none")))
			r:Verdict(got == code, "copy and paste kept every letter")
			local info, why = ns.ReadSharedProfile(got)
			r:Verdict(info ~= nil, "Import reads the pasted code as whole" .. (info and "" or " (" .. tostring(why) .. ")"))
			r:Shot("Import box after the paste", { behind = window })
			window:Hide()
		end },
	},
})
