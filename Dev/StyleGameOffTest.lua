-- /cine debug stylegameoff: the Style hub's Interface pages Off at the game's
-- look (Tools/audits/2026-12-10-interface-style-game-off.md), in the real
-- game. Hands off. Steps:
--   settle    every Interface page On, the Action Bars dressed (Round): the
--             update's login step (ns.StyleGameOffOnce) run again: each page
--             at the game's look Off, the Action Bars kept On with Round; the
--             Style hub drawn with the rows Off (a shot), the frames (a shot)
--   themes    Crimson Vanguard: its pages On, the minimap and nameplates too
--             (a shot); The game's: the pages it reaches Off (a shot)
--   welcome   Forever: the welcome window's Cinematic layout clicked on:
--             Nameplates and Unit Frames On, names (Name Style) untouched;
--             clicked off: what it turned on Off again (a shot each)
-- Every setting put back after (the kit's undo). Into
-- CinematicDB.styleGameOffTestLog. Dev copy only.
local _, ns = ...

local PAGES = ns.STYLE_GAME_OFF or {}

local function OnList()
	local on = {}
	for _, key in ipairs(PAGES) do
		if ns.StyleOn(key) then on[#on + 1] = key end
	end
	return #on > 0 and table.concat(on, ", ") or "none"
end

local function Frames()
	local out = {}
	for _, name in ipairs({ "PlayerFrame", "TargetFrame", "MainMenuBar", "MainActionBar", "Minimap" }) do
		local frame = _G[name]
		if frame and frame.IsVisible and frame:IsVisible() then out[#out + 1] = frame end
	end
	return out
end

-- Every setting a theme writes, with its undo first.
local function KeepTheme(r)
	if r.keptTheme then return end
	r.keptTheme = true
	for _, key in ipairs(ns.StyleThemeSettingKeys()) do r:Set(key, ns.db[key]) end
	for _, key in ipairs(PAGES) do r:Set(key, ns.db[key]) end
	r:Set("styleTheme", ns.db.styleTheme)
end

local function Refresh()
	if ns.RefreshAllStyles then pcall(ns.RefreshAllStyles) end
	if ns.RefreshOutsideCine then pcall(ns.RefreshOutsideCine, true) end
end

-- The character profile's login (checkup 2026-12-10: 9559bf63 and 8f52606f
-- not proven offline; 30772cd8's addon bars too, on the same Reload).
local TEST_PROFILE = "Cinematic login test"
local NIL = "<nil>" -- (how r:Keep hands back a value that was nil)
local function Was(v) if v == NIL then return nil end return v end
local BAR_ADDONS = { "EllesmereUI", "EllesmereUIActionBars" }
local function Loaded(addon)
	return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon) and true or false
end
-- Smart's rows as a new install has them, but your target's row shown with
-- its arrow and the marks' Always on (as the Cinema and Shoulder Cam profiles
-- have it): the plates otherwise at the game's look.
local MARK_ROW = "platemark:show"
local function MarkKey(kind, key)
	if key == "ColorName" or key == "ColorBar" or key == "ColorBorder" then return kind .. key end
	return kind == "target" and "targetArrow" .. key or kind .. "Mark" .. key
end
local MARK_KEYS = { "Show", "Style", "Alpha", "PlateWidth", "PlateHeight", "PlateColor", "ColorName", "ColorBar",
	"ColorBorder", "LookTextSize", "LookOutline", "LookShadow", "LookFont", "LookTexture", "LookBorder", "LookLevel",
	"LookGradient" }
local function PlatesAtGameButArrow()
	local db = ns.db
	local lists = { "cineShow", "combatShow", "enemyShow", "friendlyShow", "quietShow", "camShow", "worldShow" }
	for _, place in ipairs(ns.PLACE_SHOW or {}) do lists[#lists + 1] = place.list end
	for _, list in ipairs(lists) do
		if type(db[list]) == "table" then db[list][MARK_ROW] = nil end
	end
	if type(db.frameRules) == "table" then db.frameRules[MARK_ROW] = nil end
	local kinds = {}
	for _, kind in ipairs(ns.TargetMarkOrder and ns.TargetMarkOrder() or {}) do kinds[#kinds + 1] = kind end
	kinds[#kinds + 1] = "others"
	for _, kind in ipairs(kinds) do
		for _, key in ipairs(MARK_KEYS) do db[MarkKey(kind, key)] = ns.DEFAULTS[MarkKey(kind, key)] end
	end
	db.plateNameOutline, db.plateNameShadow = "inherit", "inherit"
	db.handlePlateStyle, db.plateMarks = true, true
	db.targetArrowAlways, db.targetArrowShow = true, true
	ns.BumpSettings()
end
-- The log's lines since a mark (ns.Log's, ns.db.log), the last 300 at most.
local function LogHas(words)
	local log = ns.db and ns.db.log
	if type(log) ~= "table" then return false end
	for i = #log, math.max(1, #log - 300), -1 do
		local line = log[i]
		if type(line) == "string" and line:find(words, 1, true) then return line end
	end
	return false
end

ns.TestKit.Define({
	name = "stylegameoff",
	key = "styleGameOffTest",
	title = "Interface Style pages Off at the game's look",
	about = "the Style hub's Interface pages: Off when they draw the game's look, On with a look of yours or a theme",
	needs = "Out of a fight, anywhere",
	gamepad = false,
	settings = { "styleGeneral", "abShape", "styleGameOffV1", "welcomeStyleOn", "plateNameStyle" },
	files = { "Style/StylePages.lua", "Style/StyleThemes.lua", "Migrations.lua", "Profiles/Welcome.lua",
		"Profiles/Profiles.lua", "Options.lua" },
	context = function()
		return ("theme %s; pages on: %s; Name Style %s"):format(tostring(ns.db.styleTheme), OnList(),
			tostring(ns.db.plateNameStyle))
	end,
	steps = {
		{ key = "settle", title = "the update's login step: pages at the game's look Off, a dressed one kept",
			handsOff = true, seconds = 12, run = function(r)
			if not (ns.SettleStyleToGame and ns.StyleGameOffOnce) then return r:Skip("Style isn't loaded") end
			r:Require(not InCombatLockdown(), "out of a fight")
			KeepTheme(r)
			r:Set("styleGeneral", true)
			r:Set("styleTheme", "game")
			ns.ApplyStyleTheme("game", true)
			for _, key in ipairs(PAGES) do r:Set(key, true) end
			r:Set("abShape", "round")
			r:Set("styleGameOffV1", nil)
			for _, key in ipairs(PAGES) do
				r:Log(("  before: %s on, changes the game's look: %s"):format(key, tostring(ns.StylePageChanges(key))))
			end
			ns.StyleGameOffOnce()
			-- (A session that started as a new install skips it, as nothing was on:
			-- here the pages were turned on by hand, so its settle is run as an update's.)
			r:Log("new install this session: " .. tostring(ns.newInstall))
			if ns.newInstall then r:Log("  settled as an update: " .. tostring(ns.SettleStyleToGame("update"))) end
			Refresh()
			r:Sleep(1)
			r:Log("after: pages on: " .. OnList())
			r:Verdict(ns.db.styleGameOffV1 == true, "the login step ran once (styleGameOffV1 set)")
			r:Verdict(ns.StyleOn("abStyle") and ns.db.abShape == "round", "Action Bars dressed (Round): kept On with its look")
			for _, key in ipairs(PAGES) do
				if key ~= "abStyle" then
					local changes = ns.StylePageChanges(key)
					r:Verdict(ns.StyleOn(key) == changes, ("%s: %s (changes the game's look: %s)"):format(key,
						ns.StyleOn(key) and "On" or "Off", tostring(changes)))
				end
			end
			-- (The Pages tab, where each page's On/Off is: "Style" opened on General, run qde50.)
			ns.OpenOptions("Style Pages")
			r:Sleep(1)
			r:Shot("Style > Pages: the Interface rows Off but those changing the game's look",
				{ behind = SettingsPanel and SettingsPanel:IsShown() and SettingsPanel or nil })
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			r:Shot("the frames as the game draws them, the action bars Round", { behind = Frames() })
		end },
		{ key = "themes", title = "a theme of ours turns its pages on, The game's turns them off",
			handsOff = true, seconds = 12, run = function(r)
			if not ns.ApplyStyleTheme then return r:Skip("Style isn't loaded") end
			r:Require(not InCombatLockdown(), "out of a fight")
			KeepTheme(r)
			r:Set("styleGeneral", true)
			ns.ApplyStyleTheme("vanguard", true)
			Refresh()
			r:Sleep(1)
			r:Log("Crimson Vanguard: pages on: " .. OnList())
			-- (A page standing aside for another addon's own look (Addon Conflicts'
			-- Theirs: FlareUI's tooltip and minimap, run qde50) reads off whatever
			-- its switch says: the switch is what the theme writes.)
			for _, key in ipairs({ "ufStyle", "abStyle", "tooltipStyle", "minimapStyle", "handlePlateStyle" }) do
				local yielded = ns.StyleSwitchYielded and ns.StyleSwitchYielded(key)
				r:Verdict(ns.db[key] == true and (yielded or ns.StyleOn(key)), ("%s On with Crimson Vanguard%s"):format(key,
					yielded and " (its switch: standing aside for " .. tostring(yielded) .. ")" or ""))
			end
			r:Shot("Crimson Vanguard: its frames", { behind = Frames() })
			ns.ApplyStyleTheme("game", true)
			Refresh()
			r:Sleep(1)
			r:Log("The game's: pages on: " .. OnList())
			for _, key in ipairs({ "ufStyle", "prdStyle", "rfStyle", "abStyle", "tooltipStyle", "bubblesStyle" }) do
				r:Verdict(not ns.StyleOn(key) or ns.StylePageChanges(key), ("%s %s with The game's (changes: %s)"):format(key,
					ns.StyleOn(key) and "On" or "Off", tostring(ns.StylePageChanges(key))))
			end
			r:Shot("The game's: the frames as the game draws them", { behind = Frames() })
		end },
		{ key = "welcome", title = "the welcome window's Cinematic layout turns Nameplates and Unit Frames on, and off",
			handsOff = true, seconds = 15, run = function(r)
			local W = ns.WelcomeForever
			if not W then return r:Skip("no welcome window switches on this client") end
			r:Require(not InCombatLockdown(), "out of a fight")
			KeepTheme(r)
			r:Set("plateNameStyle", ns.db.plateNameStyle)
			r:Set("welcomeStyleOn", nil)
			-- (What the switch writes besides: the nameplates' Quick theme, as /cine debug welcomewin keeps it.)
			r:Set("plateQuickTheme", ns.db.plateQuickTheme)
			r:Set("plateLayout", ns.db.plateLayout)
			if ns.PlateQuickThemeWrites then
				for _, key in ipairs({ "cinematic", "game" }) do
					for _, wr in ipairs(ns.PlateQuickThemeWrites(key)) do
						if type(wr[1]) == "string" then r:Set(wr[1], ns.db[wr[1]]) end
					end
				end
			end
			ns.ApplyStyleTheme("game", true)
			ns.db.ufStyle, ns.db.handlePlateStyle = false, false
			ns.BumpSettings()
			if not (W.Window() and W.Window():IsShown()) then ns.HandleSlash("welcome demo") r:Sleep(0.5) end
			local w = W.Window()
			if not (w and w:IsShown()) then return r:Skip("no window (/cine welcome demo didn't open it)") end
			if W.Page() ~= 1 then W.ShowPage(1) end
			r:Sleep(0.3)
			local row = W.Rows().layout
			if not row then return r:Skip("no Cinematic layout row (no Edit Mode here)") end
			local names = ns.db.plateNameStyle
			local was = row.control.on
			if was then
				row.control:Click()
				r:Sleep(0.8)
				r:Log("Cinematic layout was on: clicked off first")
				ns.db.ufStyle, ns.db.handlePlateStyle = false, false
				ns.BumpSettings()
			end
			row.control:Click()
			r:Sleep(0.8)
			r:Log(("Cinematic layout on: pages on: %s; marked %s"):format(OnList(),
				type(ns.db.welcomeStyleOn) == "table" and "yes" or "no"))
			if ns.isRetail then
				-- (Retail: no Quick tab theme rows, the switch leaves the plates' look and their page.)
				r:Verdict(not ns.StyleOn("handlePlateStyle"), "on (retail): Nameplates left Off, no plate theme here")
			else
				r:Verdict(ns.StyleOn("handlePlateStyle"), "on: Nameplates On (its Quick theme)")
			end
			r:Verdict(ns.StyleOn("ufStyle"), "on: Unit Frames On")
			r:Verdict(ns.db.plateNameStyle == names, "on: Name Style untouched (" .. tostring(names) .. ")")
			r:Shot("Cinematic layout on", { behind = w })
			row.control:Click()
			r:Sleep(0.8)
			r:Log("Cinematic layout off: pages on: " .. OnList())
			r:Verdict(not ns.StyleOn("handlePlateStyle") or ns.StylePageChanges("handlePlateStyle"),
				"off: Nameplates Off again at the game's look")
			r:Verdict(not ns.StyleOn("ufStyle") or ns.StylePageChanges("ufStyle"), "off: Unit Frames Off again at the game's look")
			r:Verdict(ns.db.plateNameStyle == names, "off: Name Style untouched")
			r:Shot("Cinematic layout off", { behind = w })
			if was and not row.control.on then row.control:Click() r:Sleep(0.8) end
			r:Verdict(row.control.on == was, "the switch back as it was (" .. tostring(was) .. ")")
		end },
		-- (9559bf63: a character with its own profile, logging in after another
		-- profile was live: InitProfiles loads it at ADDON_LOADED, the settle runs
		-- at PLAYER_LOGIN with the frames up. A throwaway profile, a copy of
		-- yours, at the game's look but a page On and your target's arrow shown;
		-- your character set to it; EllesmereUI's action bars on for the bars
		-- step; then Reload. Your profile, character and addons back at the end.)
		{ key = "charsetup", title = "a character profile at the game's look, an addon bar, then Reload",
			seconds = 20, proven = "q32fb and qfef5 2026-12-10 Forever: the test profile made, the character's set, Reload",
			run = function(r)
			if not (ns.NewProfile and ns.SetProfile and ns.chardb and ns.SettleStyleToGame) then
				return r:Skip("no profiles or Style here")
			end
			r:Require(not InCombatLockdown(), "out of a fight")
			-- (An earlier step's r:Set values back into your profile first: the kit puts
			-- them back into whichever profile is live at the end, the test's by then.)
			local undo = CinematicDB.styleGameOffTestUndo
			for key, value in pairs(undo and undo.settings or {}) do ns.db[key] = Was(value) end
			local mine = ns.ActiveProfile()
			if mine == TEST_PROFILE then return r:Fail("already on " .. TEST_PROFILE .. ": a run cut off before? Stop, then run it again") end
			r:Keep("loginProfile", mine)
			r:Keep("loginChar", ns.chardb.profile == nil and NIL or ns.chardb.profile)
			r:Keep("loginAccount", ns.db.profile == nil and NIL or ns.db.profile)
			if ns.ProfileExists(TEST_PROFILE) then ns.DeleteProfile(TEST_PROFILE) end
			r:Verdict(ns.NewProfile(TEST_PROFILE) and ns.ActiveProfile() == TEST_PROFILE, "the test profile made, a copy of " .. tostring(mine))
			ns.ApplyStyleTheme("game", true)
			PlatesAtGameButArrow()
			-- (A page On at the game's look, for the settle to turn Off.)
			local page
			for _, key in ipairs(PAGES) do
				if key ~= "handlePlateStyle" and not page then
					local was = ns.db[key]
					ns.db[key] = true
					ns.BumpSettings()
					if ns.StyleOn(key) and not ns.StylePageChanges(key) then page = key else ns.db[key] = was end
				end
			end
			ns.BumpSettings()
			if not page then return r:Fail("no Interface page at the game's look to leave On") end
			r:Keep("loginPage", page)
			r:Log(("test profile: %s On at the game's look; Nameplates changes the game's look: %s (your target's arrow, Always)"):format(
				page, tostring(ns.StylePageChanges("handlePlateStyle"))))
			r:Verdict(ns.StylePageChanges("handlePlateStyle"), "before: Nameplates counts as changed while it draws your target's arrow")
			ns.SaveProfile()
			-- (Back to yours, then your character set to the test profile: logging in,
			-- the account's live profile isn't the character's.)
			r:Verdict(ns.SetProfile(mine) and ns.ActiveProfile() == mine, "back on " .. tostring(mine) .. " (live)")
			ns.chardb.profile = TEST_PROFILE
			r:Log(("character profile: %s; account's live: %s"):format(tostring(ns.chardb.profile), tostring(ns.db.liveProfile)))
			-- (EllesmereUI's action bars for the bars step: its core and that part only.)
			local off = {}
			if C_AddOns and C_AddOns.EnableAddOn and C_AddOns.GetAddOnInfo then
				for _, addon in ipairs(BAR_ADDONS) do
					if C_AddOns.GetAddOnInfo(addon) and not Loaded(addon) then off[#off + 1] = addon end
				end
				-- (No character argument, then SaveAddOns: rule forever.addons.enable-no-character.)
				for _, addon in ipairs(off) do C_AddOns.EnableAddOn(addon) end
				if C_AddOns.SaveAddOns then pcall(C_AddOns.SaveAddOns) end
			end
			r:Keep("loginAddons", off)
			r:Log("turned on for the bars step: " .. (#off > 0 and table.concat(off, ", ") or "none (loaded already, or not installed)"))
			r:WaitFor(("Click Reload. Your character logs in on %s (a copy of yours); %s.\nAll of it goes back when the test ends."):format(
				TEST_PROFILE, #off > 0 and (table.concat(off, " and ") .. " come on for it") or "no addon changes"),
				{ buttons = { { kind = "reload" } }, check = function() return false end })
		end },
		{ key = "charlogin", title = "after the login: the character's profile, its page at the game's look Off, Nameplates On",
			handsOff = true, seconds = 6,
			proven = "q32fb and qfef5 2026-12-10 Forever: the character's profile, its page Off, the log line, Nameplates On",
			run = function(r)
			local undo = CinematicDB.styleGameOffTestUndo
			local extra = undo and undo.extra or {}
			local page = extra.loginPage
			if not page then return r:Skip("charsetup didn't run (no test profile)") end
			r:Sleep(1)
			r:Verdict(ns.ActiveProfile() == TEST_PROFILE, ("logged in on the character's profile: %s"):format(tostring(ns.ActiveProfile())))
			r:Verdict(ns.settleStyleAtLogin == nil, "the login's settle ran (ns.settleStyleAtLogin used up)")
			r:Verdict(ns.db[page] == false, ("%s Off after the login (%s)"):format(page, tostring(ns.db[page])))
			local line = LogHas("style pages at the game's look turned off (profile)")
			r:Verdict(line and line:find(page, 1, true) ~= nil, "the log says so: " .. tostring(line))
			r:Verdict(ns.StyleOn("handlePlateStyle"), "Nameplates On: it draws your target's arrow (8f52606f)")
			r:Log("pages on: " .. OnList())
		end },
		{ key = "arrow", title = "your target's arrow on its real plate after the login", seconds = 10,
			proven = "qfef5 2026-12-10 Forever: Defias Bandit's plate, the arrow made, shown, alpha 1.00, level 1",
			run = function(r)
			if ns.ActiveProfile() ~= TEST_PROFILE then return r:Skip("not on the test profile (charsetup, charlogin)") end
			local function Arrow()
				local plate = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
				local mark = plate and ns.PlateMarkFrame and ns.PlateMarkFrame(plate)
				if mark and mark:IsVisible() and (mark:GetEffectiveAlpha() or 0) > 0.5 then return mark end
			end
			-- (What the arrow rests on, logged either way: run q32fb's "No arrow shows" said
			-- nothing of the target, its plate or the marks' level.)
			local function Why(when)
				local plate = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
				local mark = plate and ns.PlateMarkFrame and ns.PlateMarkFrame(plate)
				local levels = ns.plateMarkCheck and ns.plateMarkCheck.levels or {}
				r:Fields("arrow " .. when, {
					target = function() return UnitExists("target") and (UnitName("target") or "?") or "none" end,
					plate = function() return plate and "yes" or "none" end,
					mark = function() return mark and "made" or "none" end,
					shown = function() return mark and tostring(mark:IsShown()) .. "/" .. tostring(mark:IsVisible()) or "-" end,
					alpha = function() return mark and ("%.2f"):format(mark:GetEffectiveAlpha() or -1) or "-" end,
					level = function() return tostring(levels.TargetArrow) end,
					marksOn = function() return tostring(ns.StyleOn("plateMarks")) end,
					platesOn = function() return tostring(ns.StyleOn("handlePlateStyle")) end,
					showIn = function() return tostring(ns.RowOnAnywhere and ns.RowOnAnywhere(MARK_ROW, ns.IsCineShowOn(MARK_ROW))) end,
					styleTab = function() return tostring(ns.PlateStyleTabOff and ns.PlateStyleTabOff()) .. " (tab off)" end,
					always = function() return tostring(ns.db.targetArrowAlways) end,
					targetRow = function() return ("show %s style %s"):format(tostring(ns.TargetMarkSetting("Show", "target")),
						tostring(ns.TargetMarkSetting("Style", "target"))) end,
				})
			end
			Why("before")
			local woke, label = r:WaitFor("Target a mob or NPC whose nameplate shows (enemies' plates on).\nIt goes on by itself once the arrow is over its plate.",
				{ check = Arrow, buttons = { "No arrow shows" } })
			Why("then")
			local mark = Arrow()
			r:Verdict(mark ~= nil and label ~= "No arrow shows", ("the arrow over your target's plate (%s)"):format(
				mark and "shown" or tostring(label or woke)))
			-- (No behind: its dark box covered the plate itself, run qfef5.)
			r:Shot("your target's arrow on its plate, Nameplates otherwise at the game's look")
		end },
		{ key = "bars", title = "Shoulder Cam's floor on EllesmereUI's action bars (30772cd8)", handsOff = true, seconds = 6,
			proven = "q32fb 2026-12-10 Forever: EABBar_MainBar top 46.7, the floor 47.0 (the game's MainActionBar, kept at alpha 0 by EllesmereUI, counted too)",
			run = function(r)
			if not Loaded("EllesmereUIActionBars") then return r:Skip("EllesmereUI's action bars aren't loaded") end
			local tilt = ns.ShoulderTilt
			if not (tilt and tilt.BarsTop) then return r:Skip("no Shoulder Cam here") end
			r:Sleep(1)
			local middle = UIParent:GetHeight() / 2
			local want, seen, bars = 0, {}, {}
			for _, row in ipairs({ "mainbar", "bottomleft", "bottomright" }) do
				for _, name in ipairs(ns.rowStandIns and ns.rowStandIns[row] or {}) do
					local bar = _G[name]
					if type(bar) == "table" and bar.GetTop and not (tilt.NOT_BARS and tilt.NOT_BARS[name]) then
						local visible = ns.Flag(bar:IsVisible())
						local top, bottom = tilt.Edge(bar, true), tilt.Edge(bar, false)
						seen[#seen + 1] = ("%s %s top %s bottom %s"):format(name, visible and "shown" or "hidden",
							top and ("%.1f"):format(top) or "?", bottom and ("%.1f"):format(bottom) or "?")
						if visible and top and bottom and bottom < middle then
							want = math.max(want, top)
							bars[#bars + 1] = bar
						end
					end
				end
			end
			for _, line in ipairs(seen) do r:Log("  " .. line) end
			for _, name in ipairs(tilt.BARS or {}) do
				local bar = _G[name]
				if type(bar) == "table" and bar.IsVisible and ns.Flag(bar:IsVisible()) then
					local top = tilt.Edge(bar, true)
					r:Log(("  the game's %s shown, top %s"):format(name, top and ("%.1f"):format(top) or "?"))
					if top and (tilt.Edge(bar, false) or middle) < middle then want = math.max(want, top) end
				end
			end
			local got = tilt.BarsTop()
			r:Verdict(#bars > 0, ("EllesmereUI's bars shown low on the screen: %d"):format(#bars))
			r:Verdict(math.abs(got - want) < 0.5 and got > 0, ("the floor at their top: %.1f (the highest shown bar's top %.1f)"):format(got, want))
			r:Shot("EllesmereUI's action bars: the floor at their top", { behind = #bars > 0 and bars or nil })
		end },
	},
	-- (charsetup's: your profile, character and addons back; the test profile gone.)
	putBack = function(extra)
		local said = {}
		local mine = extra.loginProfile
		if mine then
			ns.chardb.profile = Was(extra.loginChar)
			if ns.ActiveProfile() ~= mine then ns.SetProfile(mine) end
			ns.db.profile = Was(extra.loginAccount)
			said[#said + 1] = "profile " .. tostring(ns.ActiveProfile()) .. ", character's " .. tostring(ns.chardb.profile)
		end
		if ns.ProfileExists and ns.ProfileExists(TEST_PROFILE) and ns.ActiveProfile() ~= TEST_PROFILE then
			ns.DeleteProfile(TEST_PROFILE)
			said[#said + 1] = TEST_PROFILE .. " deleted"
		end
		if type(extra.loginAddons) == "table" and #extra.loginAddons > 0 and C_AddOns and C_AddOns.DisableAddOn then
			for _, addon in ipairs(extra.loginAddons) do C_AddOns.DisableAddOn(addon) end
			if C_AddOns.SaveAddOns then pcall(C_AddOns.SaveAddOns) end
			said[#said + 1] = table.concat(extra.loginAddons, ", ") .. " off again (at the next Reload)"
		end
		return #said > 0 and table.concat(said, "; ") or nil
	end,
})
