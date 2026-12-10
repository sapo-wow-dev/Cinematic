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
	},
})
