-- /cine debug findtabs: /cine find landing on the wrong tab or card. Nothing
-- to do: it runs /cine find on ids one after another, each from where the
-- last one left the settings, and says DONE. (A test kit test, Dev/TestKit.lua,
-- since 2026-11-25: before, the queue couldn't tell it had ended.)
--   1 plates  ids on the Nameplates and Names icons' tabs (2026-11-20:
--             /cine find row:plate:FriendlyNPCs opened the Nameplates page on
--             its Dungeons & raids tab, the glow where the Friendly tab's row
--             would be). Traced: every save of the page's picked tab (with
--             who called it) and every Nameplates or Names icon pick.
--   2 cards   Card Vision's Settings tab shows one event's settings at a
--             time: /cine find on another event's setting opened it on the
--             last event, the glow on an empty spot (2026-11-25). Now it
--             picks the setting's event first.
--   prdlook   Personal Resources' Look box: its Bar / Size / Border tabs
--             picked, its own list scrolled (2026-12-10)
--   hub       from the Style hub, from another line, from the window shut
--   kinds     a shared page's other icon (PRD Keep up rows), Tint's Zones
--             tab, a Nameplate Style row's drawer, a Style editor marker,
--             a tab's own switch (tabOn:...)
--   rest      a Combat Text word (no default), the gamepad button list
--             (closed under its +), the Settings sub-tabs' switches
--   off      the flight line's slider at 0 reads Off (your value put back)
-- /cine debug findtabspad (its own test: the gamepad UI on): from the window
-- shut, the user's case where find stopped on the Style tab's overview.
-- For each id: what /cine find said, whether its control is on screen (its
-- frame visible, its page shown, whole inside every list it scrolls in), and
-- a screenshot. PASS when on screen. Out of a fight. Into
-- CinematicDB.findTabsTestLog. Dev copy only. Offline, every id at once:
-- Tools/offline/findcheck.lua all.
local _, ns = ...


local tracing -- the run's r while a step traces

local function SavedTab()
	local open = ns.db and ns.db.sectionsOpen
	return tostring(open and open["Nameplates/tab"])
end

-- Who called: the first few lines of the stack below the hook, file:line only.
local function Caller()
	local stack = debugstack(3, 6, 0) or ""
	local lines = {}
	for file, line in stack:gmatch("([%w_]+%.lua)\"?%]?:(%d+)") do
		lines[#lines + 1] = file .. ":" .. line
		if #lines >= 5 then break end
	end
	return table.concat(lines, " < ")
end

-- The traces, put in once (they log only while a step traces).
local traced
local function Trace()
	if traced then return end
	traced = true
	local kit = ns.lowHealthKit and ns.lowHealthKit.SectionState
	if kit and kit.Save then
		local save = kit.Save
		kit.Save = function(section, open, ...)
			if tracing and type(section) == "table" and section.id == "Nameplates/tab" then
				tracing:Log(("    tab saved: %s -> %s (%s)"):format(tostring(section.open), tostring(open), Caller()))
			end
			return save(section, open, ...)
		end
	end
end

-- (ns.PickPlatesIcon is made as the Nameplates page is built, lazily: wrapped
-- once it's there, and again if it's made anew.)
local pickWrap
local function TracePick()
	local pick = ns.PickPlatesIcon
	if pick and pick ~= pickWrap then
		pickWrap = function(names, ...)
			if tracing then
				tracing:Log(("    icon picked: %s, tab before %s (%s)"):format(names and "Names" or "Nameplates", SavedTab(),
					Caller()))
			end
			local results = { pick(names, ...) }
			if tracing then tracing:Log("      tab after the pick: " .. SavedTab()) end
			return unpack(results)
		end
		ns.PickPlatesIcon = pickWrap
	end
end

-- One /cine find, waited on, checked.
local function Find(r, id, where)
	r:Log(("--- /cine find %s (should open %s); tab before %s ---"):format(id, where, SavedTab()))
	TracePick()
	local asked = GetTime()
	local ok, text, pageName = pcall(ns.FindSetting, id)
	r:Log(("  /cine find said: %s"):format(ok and (tostring(text) .. " on " .. tostring(pageName))
		or ("error " .. tostring(text))))
	-- (Till it says it settled (ns.findSettledAt), 5 s at most: a fixed 1.5 s
	-- checked a gamepad find from a shut window mid-scroll, qc9a0's prdBack
	-- FAIL while its shot a second later had it whole.)
	r:Sleep(0.3)
	for _ = 1, 47 do
		if (ns.findSettledAt or 0) >= asked then break end
		r:Sleep(0.1)
	end
	r:Log(("  settled after %.1f s"):format(GetTime() - asked))
	r:Sleep(0.2)
	TracePick()
	local entry = ns.FindEntryOf and ns.FindEntryOf(id)
	local frame = entry and entry.edges and entry.edges.top
	local page = entry and entry.page and entry.page.canvas
	-- (A page's or tab's own switch has no control of its own: what the glow
	-- sits on, its header or its tab.)
	if not frame and entry and entry.pageSwitch and page and page.searchGlow and page.searchGlow:IsShown() then
		frame = select(2, page.searchGlow:GetPoint(1))
	end
	-- (A Style editor's search marker (Studio.lua) sits in a frame hidden by
	-- design, the glow over the editor it covers: in sight when what holds
	-- the markers is.)
	local shownBy, holder = frame, frame and frame:GetParent()
	while holder do
		if holder.searchMarkers then
			shownBy = holder:GetParent()
			break
		end
		holder = holder:GetParent()
	end
	local visible = shownBy and shownBy:IsVisible() and true or false
	-- (Shown isn't in sight: each list it scrolls in (the page's, a Look box's
	-- own) must hold it whole. prdBack passed shown while cut off at its Look
	-- box's bottom edge, q4297 2026-12-10.)
	local cut
	if visible then
		-- (Its whole span, edges.bottom: a Look slider's bar under its title,
		-- q930d 2026-12-10.)
		local under = entry and entry.edges and entry.edges.bottom or frame
		local top, bottom = frame:GetTop(), under:GetBottom()
		local object = frame:GetParent()
		while object and top and bottom do
			if object:GetObjectType() == "ScrollFrame" then
				local viewTop, viewBottom = object:GetTop(), object:GetBottom()
				-- (A few px past the edge is a frame's own room under its slider, as
				-- prdBack's 3 px at its scrolled-to-the-end list, q9791, its
				-- shot whole: cut is a quarter of it out, or 6 px.)
				local slack = math.max(6, (top - bottom) / 4)
				if viewTop and viewBottom and (top > viewTop + slack or bottom < viewBottom - slack) then
					cut = ("cut by a list %d px tall: control %.0f..%.0f, list %.0f..%.0f"):format(
						viewTop - viewBottom, bottom, top, viewBottom, viewTop)
					break
				end
			end
			object = object:GetParent()
		end
	end
	local inSight = visible and not cut
	r:Verdict(inSight, ("%s: its control %s on screen (tab %s; control %s, shown flag %s; its page %s shown %s%s)"):format(
		id, inSight and "is" or "is NOT", SavedTab(), frame and "found" or "NOT in the index",
		tostring(frame and frame:IsShown()), tostring(entry and entry.page and entry.page.key),
		tostring(page and page:IsVisible()), cut and ("; " .. cut) or ""))
	-- (Where it sits: its parents up, each shown or not, so a hidden tab or
	-- box on the way names itself. And the page the settings show now.)
	local chain, object = {}, frame
	for _ = 1, 8 do
		if not object then break end
		local okName, name = pcall(object.GetDebugName, object)
		name = okName and type(name) == "string" and name:gsub("^.*%.", "") or "?"
		chain[#chain + 1] = ("%s%s"):format(name, object:IsShown() and "" or " (HIDDEN)")
		object = object:GetParent()
	end
	r:Log("  its control's parents: " .. (#chain > 0 and table.concat(chain, " < ") or "none"))
	local current = SettingsPanel and SettingsPanel.GetCurrentCategory and SettingsPanel:GetCurrentCategory()
	r:Log(("  settings show: %s; its page key %s, page shown %s"):format(
		tostring(current and current.GetName and current:GetName()), tostring(entry and entry.page and entry.page.key),
		tostring(page and page:IsVisible())))
	r:Shot(id, { behind = SettingsPanel })
end

local function Cases(cases)
	return function(r)
		if InCombatLockdown() then return r:Fail("in a fight: settings can't open") end
		if not ns.FindSetting then return r:Fail("no ns.FindSetting") end
		Trace()
		tracing = r
		for _, case in ipairs(cases) do Find(r, case[1], case[2]) end
		tracing = nil
	end
end

ns.TestKit.Define({
	name = "findtabs",
	key = "findTabsTest",
	title = "/cine find lands on its tab",
	about = "/cine find on ids in Nameplates, Names and Card Vision tabs: each control on screen, nothing to do",
	settings = { "cardDepartureLineEdges", "prdStyle", "prdBorder", "plateAlwaysRecentAllies" },
	cvars = { "UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameNPC" }, -- (respect)
	gamepad = false, -- (the gamepad UI's Settings opens its own way)
	finish = function()
		tracing = nil
		if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
	end,
	steps = {
		{ key = "plates", title = "Nameplates and Names tabs", run = Cases({
			-- (First right after a /reload, the page not built yet: the player's
			-- way. The Dungeons & raids tab's dropdowns have no ids.)
			{ "row:plate:FriendlyNPCs", "Nameplates, Friendly (page not built yet)" },
			{ "row:plate:EnemyNPCs", "Nameplates, Enemy" },
			{ "row:name:ServiceNPCs", "Names, Friendly NPCs" },
			{ "row:plate:FriendlyNPCs", "Nameplates, Friendly (from Names)" },
			{ "row:name:ServiceNPCs", "Names, Friendly NPCs (from Nameplates)" },
		}) },
		-- (2026-12-15: Names' tabs mirror Nameplates': Target, Enemy, Friendly, Friendly NPCs,
		-- Extras, enemy players' names on the Enemy tab; Recent allies' and TRP3 players'
		-- rows on the Nameplates Friendly tab. Each id's control on screen is the proof its
		-- tab exists and holds the row; the rows' ticked state then asks the game what an
		-- ally's plate would do (no ally near: nothing shows, nothing to see.))
		{ key = "mirror", title = "Names and Nameplates tabs mirrored, Recent allies' plate row", run = function(r)
			Cases({
				{ "row:name:Enemies", "Names, Enemy tab (enemy players)" },
				{ "row:name:EnemyMinions", "Names, Enemy tab (their minions)" },
				{ "row:name:HostileNPCs", "Names, Enemy tab (hostile NPCs)" },
				{ "row:name:Critters", "Names, Enemy tab (critters)" },
				{ "row:name:Friends", "Names, Friendly tab (friendly players)" },
				{ "row:name:GroupMembers", "Names, Friendly tab (group members)" },
				{ "row:plate:Enemies", "Nameplates, Enemy tab (enemy players)" },
				{ "row:name:Guild", "Names, Extras tab" },
			})(r)
			if ns.RECENT_ALLIES_ON then
				Cases({
					{ "row:name:RecentAllies", "Names, Friendly tab (Recent allies)" },
					{ "row:plate:RecentAllies", "Nameplates, Friendly tab (Recent allies, the new row)" },
				})(r)
				-- Ticked: what the plate side says with it up (a real ally near is
				-- the one thing this can't give: it needs an ally in the zone).
				r:Set("plateAlwaysRecentAllies", true)
				ns.RefreshAllPlates()
				r:Sleep(1)
				r:Log(("  Recent allies: row ticked %s, ally in your zone %s, allies listed %s"):format(
					tostring(ns.db.plateAlwaysRecentAllies), tostring(ns.RecentAllyHere and ns.RecentAllyHere()),
					tostring(ns.RecentAlliesCount and ns.RecentAlliesCount())))
				local okWhy, status, reasons = pcall(ns.PlatesWhy)
				r:Verdict(okWhy, "/cine why's Nameplates line runs with the row ticked: " .. tostring(okWhy and status or status))
				for _, reason in ipairs(okWhy and reasons or {}) do r:Log("    why: " .. tostring(reason.text)) end
			else
				r:Skip("this client has no Recent Allies list")
			end
			if ns.TRP3_NAMES_ON then
				Cases({ { "row:plate:TRP3Players", "Nameplates, Friendly tab (TRP3 players)" } })(r)
			end
		end },
		-- (2026-12-15: each Names tab its own Respect Blizzard box, the game's options beside it. The NPC Names
		-- dropdown is four settings: each of its five choices written as the game writes it, then what the GAME
		-- says is picked (its own setting, PROXY_NPC_NAMES) against our line's words.)
		{ key = "respect", title = "Names tabs' Respect Blizzard boxes and the NPC Names choice", run = function(r)
			Cases({
				{ "followFriendlyNames", "Names, Friendly tab, its box (your own options)" },
				{ "followFriendlyNPCNames", "Names, Friendly NPCs tab, its box (your own options)" },
				{ "followEnemyNames", "Names, Enemy tab, its box (your own options)" },
			})(r)
			local NPC = { "UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameNPC" }
			local WORDS = { "NPC_NAMES_DROPDOWN_TRACKED", "NPC_NAMES_DROPDOWN_HOSTILE", "NPC_NAMES_DROPDOWN_INTERACTIVE",
				"NPC_NAMES_DROPDOWN_ALL", "NPC_NAMES_DROPDOWN_NONE" }
			local function Line(id)
				local entry = ns.FindEntryOf(id)
				local box = entry and entry.edges and entry.edges.top
				local state = box and box.state
				local text = state and state:GetText()
				return text and text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " / ") or nil, state
			end
			for choice, digits in ipairs({ "1000", "1100", "1110", "0001", "0000" }) do
				if InCombatLockdown() then return r:Fail("in a fight: the name options can't change") end
				for i, cvar in ipairs(NPC) do SetCVar(cvar, digits:sub(i, i)) end
				r:Sleep(0.5)
				local words = _G[WORDS[choice]]
				local okGame, game = pcall(function() return Settings.GetValue("PROXY_NPC_NAMES") end)
				local ours = ns.follow.NPCChoice(true)
				r:Log(("  choice %d: the game's words %s, the game says %s, ours %s"):format(choice, tostring(words),
					okGame and tostring(game) or "can't be read", tostring(ours)))
				r:Verdict(type(words) == "string" and words ~= "", ("choice %d has the game's own words here"):format(choice))
				if okGame and game ~= nil then
					r:Verdict(game == ours, ("choice %d: the game's dropdown and our line agree"):format(choice))
				end
				for _, id in ipairs({ "followEnemyNames", "followFriendlyNPCNames" }) do
					-- (A tab not picked refreshes as it shows: q9021 read the Friendly NPCs line stale from the tab the
					-- run left. Picked first, as the player does.)
					Find(r, id, ("Names, %s tab, choice %d"):format(id == "followEnemyNames" and "Enemy" or "Friendly NPCs", choice))
					local text, state = Line(id)
					r:Verdict(text ~= nil and words ~= nil and text:find(words, 1, true) ~= nil,
						("%s, choice %d, its line: %s"):format(id, choice, tostring(text)))
					if id == "followEnemyNames" and state and state:IsVisible() then
						local right, edge = state:GetRight(), ns.follow.page and ns.follow.page:GetRight()
						r:Verdict(right and edge and right <= edge, ("its line ends inside the page (%s, page %s)"):format(
							tostring(right), tostring(edge)))
						r:Shot("Names, Enemy tab, " .. tostring(words), { behind = SettingsPanel })
					end
				end
			end
			-- (A line as long as French makes it: three lines, the rows under it moved down. The offline lab can't measure it.)
			Find(r, "followEnemyNames", "Names, Enemy tab, for the long line (the loop ended on the Friendly NPCs tab)")
			local _, state = Line("followEnemyNames")
			local box = ns.FindEntryOf("followEnemyNames").edges.top
			if state and state:IsVisible() and box.under then
				state:Fit("Joueurs ennemis: Désactivé    Serviteurs: Désactivé    Bestioles et mascottes: Désactivé\n"
					.. "Noms des PNJ: PNJ hostiles, de quête et interactifs")
				r:Sleep(0.3)
				local bottom, rows = state:GetBottom(), box.under:GetTop()
				r:Verdict(bottom and rows and bottom >= rows, ("a French-length line (%s lines) ends above the rows (%s, rows %s)"):format(
					tostring(state:GetNumLines()), tostring(bottom), tostring(rows)))
				r:Shot("Names, Enemy tab, a French-length line", { behind = SettingsPanel })
				state:Refresh()
			else
				r:Fail("the Enemy tab's line isn't on screen for the long one")
			end
		end },
		{ key = "cards", title = "Card Vision events", run = Cases({
			{ "storyZoneGap", "Card Vision, Settings, New zone" },
			{ "cardDepartureLineEdges", "Card Vision, Settings, Flight departure (from New zone)" },
		}) },
		-- (2026-12-10, support case: /cine find prdBack landed on the Style
		-- hub's top, not Personal Resources' Look box, Bar tab, Background.
		-- The slider shows only with a border of ours: tried both ways, and a
		-- Size tab slider and a Bar tab pick beside it.)
		{ key = "prdlook", title = "Personal Resources' Look box tabs", run = function(r)
			if InCombatLockdown() then return r:Fail("in a fight: settings can't open") end
			Trace()
			tracing = r
			r:Set("prdStyle", true)
			r:Set("prdBorder", "custom")
			if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
			Find(r, "prdBack", "Personal Resources, Look, Bar tab, Background (border Custom)")
			Find(r, "prdPowerHeight", "Personal Resources, Look, Size tab, Power height")
			Find(r, "prdTexture", "Personal Resources, Look, Bar tab, Texture")
			Find(r, "prdBorder", "Personal Resources, Look, Border tab, Border")
			Find(r, "prdGradDir", "Personal Resources, Look, Bar tab, Gradient way (low in its list)")
			r:Set("prdBorder", "game")
			if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
			Find(r, "prdBack", "Personal Resources, Look, Bar tab, Background (border The game's: hidden, what then?)")
			tracing = nil
		end },
		-- (From where a player sits: the Style hub (the user's case,
		-- 2026-12-10, though there with the gamepad UI on: findtabspad),
		-- another line, the window shut.)
		{ key = "hub", title = "from the Style hub, another line, the window shut", run = function(r)
			if InCombatLockdown() then return r:Fail("in a fight: settings can't open") end
			tracing = r
			r:Set("prdStyle", true)
			r:Set("prdBorder", "custom")
			if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
			ns.OpenOptions("Style General")
			r:Sleep(1)
			Find(r, "prdBack", "Personal Resources, Look, Background (from the Style hub's General page)")
			ns.OpenOptions("Nameplates")
			r:Sleep(1)
			Find(r, "prdPowerHeight", "Personal Resources, Look, Size tab (from the Nameplates line)")
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			Find(r, "prdBack", "Personal Resources, Look, Bar tab (from the window shut)")
			tracing = nil
		end },
		-- (One of each kind the offline sweep found hidden, 2026-12-10.)
		{ key = "kinds", title = "shared page icons, Tint tabs, row drawers, editor markers, tab switches", run = Cases({
			{ "prHealthPrd", "Health & Resources on the PRD icon, PRD: Health row" },
			{ "prHealthPlayer", "Health & Resources on the Unit Frames icon (from the PRD's)" },
			{ "holidayMoods", "Tint, Zones tab, Holidays" },
			{ "aggroMarkAlpha", "Nameplate Style, Aggro on you row's drawer open" },
			{ "othersMarkAlpha", "Nameplate Style, the editor's Opacity row flashed" },
			-- (Card Vision's Bosses and rares tab's switch was one: the tabs are
			-- gone, 2026-12-11.)
			-- (A part's switch and an icon's switch: both FAIL in q17b2, fixed,
			-- PASS in q1773.)
			{ "showInHighlight", "HUD, Unit Frames icon, Highlight tab's switch" },
			{ "handleNames", "Nameplates, Names icon's switch" },
		}) },
		-- (The last the offline sweep found off, 2026-12-10: a setting with no
		-- default (fell to the word search), a list closed under its +, and the
		-- Cinematic page's Settings sub-tabs' switches (nothing glowed).)
		-- (Combat Text Style turned on first, put back after: off, its page is
		-- its off card and no setting on it shows, q8a24 2026-12-10, a find
		-- that can't land by design.)
		{ key = "rest", title = "Combat Text words, the gamepad button list, Settings sub-tab switches", run = function(r)
			r:Set("combatTextStyle", true)
			if ns.Refresh then ns.Refresh() end
			Cases({
				{ "ct_missParry_Word", "Combat Text Style, Texts, Parry's own word" },
				{ "gamepadPressButtons", "Gamepad Frames, Action bars tab, the button list opened" },
				{ "tabOn:CineMode/settings:2", "Cinematic, Settings, Exit CineMode sub-tab's switch" },
				{ "tabOn:Keybinds:4", "Cinematic, Settings, Keybinds, Cameras tab's switch" },
			})(r)
		end },
		-- (The flight line's slider all the way left reads Off, the line up the
		-- whole way: "0 s" read as never shown, 2026-11-25.)
		{ key = "off", title = "flight line slider at 0 reads Off", run = function(r)
			-- (Its slider found first: it stood after the cards step, and
			-- read off screen once steps came between, q17b2 2026-12-10.)
			Find(r, "cardDepartureLineEdges", "Card Vision, Settings, Flight departure")
			local entry = ns.FindEntryOf and ns.FindEntryOf("cardDepartureLineEdges")
			local slider = entry and entry.edges and entry.edges.bottom
			if not (slider and slider.Refresh and slider.title) then return r:Fail("the slider wasn't found") end
			r:Set("cardDepartureLineEdges", 0)
			slider:Refresh()
			local off = slider.title:GetText() or ""
			r:Verdict(off:find(ns.L["Off"], 1, true) ~= nil and slider:IsVisible(), ("at 0 it reads %q, on screen %s"):format(
				off, tostring(slider:IsVisible())))
			r:Shot("slider at 0", { behind = SettingsPanel })
		end },
	},
})

-- The gamepad UI's way (Forever): opened from the window shut, the game shows
-- its first line before ours and the Cinematic page hidden on the way put the
-- Style hub away, so /cine find prdBack stopped on the Style tab's overview
-- (the user's game, 2026-12-10; Tools/offline/findcheck.lua's @pad showed
-- it). ShowMatch opens it again once when it didn't end up shown.
ns.TestKit.Define({
	name = "findtabspad",
	key = "findTabsPadTest",
	title = "/cine find with the gamepad UI",
	about = "/cine find on Personal Resources' Look box ids from the window shut and from the Style hub, the gamepad UI on: nothing to do",
	settings = { "prdStyle", "prdBorder" },
	gamepad = true,
	finish = function()
		tracing = nil
		if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
	end,
	steps = {
		{ key = "shut", title = "from the window shut and the Style hub", run = function(r)
			if InCombatLockdown() then return r:Fail("in a fight: settings can't open") end
			tracing = r
			r:Set("prdStyle", true)
			r:Set("prdBorder", "custom")
			if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
			ns.OpenOptions("Style General")
			r:Sleep(1)
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			Find(r, "prdBack", "Personal Resources, Look, Bar tab (window shut, last on the Style hub)")
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			Find(r, "prdPowerHeight", "Personal Resources, Look, Size tab (window shut, last on Personal Resources)")
			Find(r, "prdBack", "Personal Resources, Look, Bar tab (window open on it)")
			tracing = nil
		end },
	},
})
