-- /cine debug cardevents: Card Vision's Events tab as rebuilt 2026-11-23 (the
-- user's pick of three mockups): the card type tiles over the preview, the
-- picked type's Size, Test and Edit under it, and a folder tab for each
-- situation (Combat, Places and travel...) with its cards' rows. Nothing to
-- do: every step runs by itself.
--   1 layout  the page open: every tile and tab on the page, inside its view,
--             nothing over them, no off card; a screenshot
--   2 pick    each tile clicked: it's the type picked, the preview and the
--             Size line turn to it, the rows lit are its cards (as many as
--             the tabs' counts say); a screenshot of two
--   3 tabs    each tab clicked: only its rows shown, all of its group, the
--             page as long as they are; a screenshot of each
--   4 taboff  Combat's tab switched off by its right-click: greyed, its cards
--             off with the tab named as why (/cine why), Places' still on;
--             back on after; a screenshot
--   5 find    a card on another tab (Reputation, on Progress): its row
--             flashed and /cine find cardReputationOn both show its tab
--             and the row in view
--   6 pageoff Card Vision switched off: the page's off card shows
--   7 questline the game's own yellow quest line ("Handful of Oats: 5/8",
--             through its line frame as the game writes it): the Quest
--             progress card shows it in the top bar's left end and the
--             game's line is gone; a newer count replaces it; a shot
--   8 errorline the game's own red line ("Ability is not ready yet.", as the
--             game writes it), the letterbox brought in if it's not up: the
--             Error messages card shows it in the top bar, the game's line
--             gone; the same line again keeps the card; a newer one replaces
--             it; with the bars taken out again, the game's line stays; shots
--   9 errorcine CineMode on: "You cannot attack that target." three times
--             through the game's own handler, each as the card, the game's
--             line gone (the user's report, 2026-12-07); a shot
--  10 visions   Visions loaded: Load Visions ticked and one Reload click if
--             it wasn't (put back at the end)
--  11 questdone CineMode on: the game's "Handful of Oats: 8/8" then its
--             "(Complete)" line: the count top left, Complete top middle with
--             bigger words, the game's line gone; a shot
--  12 restedlines CineMode on: the Rested card in the top bar, the middle
--             of the screen and the lower third says Rested once in each
--             (a player, 2026-12-10: twice off the bar); a shot of each;
--             New pet, Rare and Discovered (words only over the name) in
--             the bar beside the name, in the middle over it, once each
--  13 headlinebar CineMode on: the Rested card in Headline's look: one
--             line inside the top bar, a word to a line in the middle; shots
--  14 rows    CineMode on: Entering combat and an error side by side in the
--             top bar's middle (the user, 2026-12-10), the two spread round
--             the middle, apart; the error gone, Entering combat back in the
--             middle; the Sleeping bag line (its Test) and a Rested card side
--             by side; a long name with no room: the error left to the game;
--             shots
--  15 notch   CineMode on, a stand-in camera notch in the top bar's middle
--             (2026-12-11, a Mac player's error card under the camera): Keep
--             cards clear of the camera notch shown on the Settings tab and
--             ticked by its click; off, the error card under the notch; on,
--             beside it; Entering combat and an error both beside it, apart;
--             shots
-- Settings put back after. Into CinematicDB.cardEventsTestLog. Dev copy only.
local _, ns = ...

local PAGE = "Card Vision"
local COMBAT_TAB = "tabOn:Card Vision/events:1"
local STORY_TAB = "tabOn:Card Vision/events:4"
local PLACES_TAB = "tabOn:Card Vision/events:3"

-- A part of the card on screen: its box in screen pixels (nil: not shown,
-- or unread).
local function CardBox(key)
	local screen = _G.CinematicCard
	local cue = screen and screen.cue
	local part = cue and cue[key]
	if not (part and ns.Flag(part:IsShown())) then return nil end
	local l, t = part:GetLeft(), part:GetTop()
	local s = part:GetEffectiveScale()
	if type(l) ~= "number" or type(t) ~= "number" or (issecretvalue and (issecretvalue(l) or issecretvalue(t))) then
		return nil
	end
	return l * s, t * s
end
-- The game's own quest line, as the game writes it: its line frame's
-- TryDisplayMessage with the kind (UIErrorsFrame.lua), else the line alone.
local function GameQuestLine(r, have)
	local text = ERR_QUEST_ADD_ITEM_SII:format("Handful of Oats", have, 8)
	local kind = _G.LE_GAME_ERR_QUEST_ADD_ITEM_SII
	if kind and UIErrorsFrame.TryDisplayMessage then
		UIErrorsFrame:TryDisplayMessage(kind, text, 1, 1, 0)
	else
		UIErrorsFrame:AddMessage(text, 1, 1, 0)
	end
	r:Log(("the game's line \"%s\" written (kind %s, %s)"):format(text, tostring(kind),
		kind and "TryDisplayMessage" or "AddMessage, no kind"))
	return text, kind
end
-- Whether the game's line frame still shows that line.
local function GameLineShown(text, kind)
	local line = kind and UIErrorsFrame.GetFontStringByID and UIErrorsFrame:GetFontStringByID(kind)
	return line ~= nil and ns.Flag(line:IsShown()) and line:GetText() == text
end

-- The page's parts (CardsPage.lua's ns.cardEventsPage), the page opened first.
local function Open(r)
	ns.OpenOptions(PAGE)
	r:Sleep(0.8)
	return ns.cardEventsPage
end

-- Whether a frame is drawn inside the settings' scroll view, side to side
-- and (with tall) top to bottom too.
local function InView(frame, tall)
	local panel = SettingsPanel or UIParent
	local l, rt, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	local pl, pr, pt, pb = panel:GetLeft(), panel:GetRight(), panel:GetTop(), panel:GetBottom()
	if not (l and rt and t and b and pl and pr and pt and pb) then return false end
	if l < pl or rt > pr then return false end
	return not tall or (t <= pt and b >= pb)
end

-- The page scrolled so frame sits near the view's top (run 1, 2026-11-23:
-- the tab row was below the window's bottom, its shots never showed it).
local function ScrollTo(frame)
	local scroll = frame:GetParent()
	while scroll and not scroll.SetVerticalScroll do scroll = scroll:GetParent() end
	local content = scroll and scroll.GetScrollChild and scroll:GetScrollChild()
	local top, frameTop = content and content:GetTop(), frame:GetTop()
	if not (top and frameTop) then return end
	local range = scroll:GetVerticalScrollRange() or 0
	scroll:SetVerticalScroll(math.max(0, math.min(range, top - frameTop - 40)))
end

local function LitCount(page)
	local n = 0
	for _, group in ipairs(page.groups) do
		for _, item in ipairs(group.items) do
			if ns.CardBase(item.id) == page.Picked() then n = n + 1 end
		end
	end
	return n
end

ns.TestKit.Define({
	name = "cardevents",
	key = "cardEventsTest",
	title = "Card Vision Events tab",
	about = "the Events tab's type tiles and situation tabs, the Quest progress and Error messages cards, nothing to do",
	gamepad = false,
	settings = { "cards", COMBAT_TAB, STORY_TAB, "cardQuestProgressOn", "cardErrorOn", "visualEffects", "letterboxPage",
		"cardQuestDoneCenter", "loadVisions", PLACES_TAB, "cardRestedOn", "cardPlace_rested", "cardBase_rested",
		"cardAlign_rested" },
	putBack = function()
		ns.notchFake, ns.notchKept = nil, nil -- (the notch step's stand-in notch)
		-- (Visions left out: no cards to put away. Run qfe27 errored here.)
		if not ns.Cards then return "Visions left out: no cards to put away" end
		ns.Cards.Cut("questProgress")
		ns.Cards.Cut("error")
		return "Quest progress and Error messages cards put away"
	end,
	context = function()
		return ("cards %s, Combat tab %s, picked %s"):format(tostring(ns.db.cards), tostring(ns.db[COMBAT_TAB]),
			tostring(ns.cardEventsPage and ns.cardEventsPage.Picked()))
	end,
	steps = {
		{ key = "layout", title = "the tiles and tabs on the page", proven = "queue qcb80, 2026-11-23: 6/6", run = function(r)
			r:Set("cards", true)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage: the Events tab wasn't built") end
			local panel = SettingsPanel or UIParent
			ScrollTo(page.tiles[1]) -- (the page at its top, as it opens)
			r:Sleep(0.3)
			r:Verdict(ns.PageOffCardWanted(PAGE) == false, "no off card over the page")
			local shown, inside, clear = 0, 0, 0
			for n, tile in ipairs(page.tiles) do
				if tile:IsVisible() then
					shown = shown + 1
					if InView(tile) then inside = inside + 1 else r:Log(("tile %d (%s) runs out of the view"):format(n, tostring(tile.style))) end
					local hits = r:Overlaps(tile, panel)
					if #hits == 0 then clear = clear + 1
					else r:Log(("tile %s covers: %s"):format(tostring(tile.style), table.concat(hits, ", "))) end
				end
			end
			r:Log(("tiles: %d shown, %d inside the view, %d with nothing over them"):format(shown, inside, clear))
			r:Verdict(shown >= 10 and inside == shown and clear == shown, "every card type's tile shown, inside, uncovered")
			local tabsIn = 0
			for i, tab in ipairs(page.tabs) do
				if tab:IsVisible() and InView(tab) then tabsIn = tabsIn + 1
				else r:Log(("tab %d (%s) not seen inside the view"):format(i, tostring(tab:GetText()))) end
			end
			r:Verdict(tabsIn == #page.groups, ("all %d situation tabs inside the view"):format(#page.groups))
			local hits = r:Overlaps(page.typeBox, panel)
			if #hits > 0 then r:Log("the picked type's Size, Test and Edit cover: " .. table.concat(hits, ", ")) end
			r:Verdict(#hits == 0 and InView(page.typeBox), "the picked type's Size, Test and Edit beside the preview, nothing over them")
			-- (Compact, run 2: the preview small, its settings beside it, so the
			-- tabs and the first rows are on the page's first screen.)
			local jl, jr = page.jumbo:GetLeft(), page.jumbo:GetRight()
			local bl = page.typeBox:GetLeft()
			r:Log(("preview %.0f wide, %.0f tall; its settings from x %.0f (preview's right %.0f), %.0f tall"):format(
				page.jumbo:GetWidth(), page.jumbo:GetHeight(), bl or 0, jr or 0, page.typeBox:GetHeight()))
			r:Verdict(jl and jr and bl and bl >= jr, "the type's settings right of the preview, not under it")
			local first = page.lists[page.Current()]
			r:Verdict(InView(page.tabs[1], true), "the tabs on the first screen, no scrolling")
			r:Log(("first rows: list top %s, view bottom %s"):format(tostring(first and first:GetTop()),
				tostring(panel:GetBottom())))
			r:Shot("Card Vision Events tab", { behind = panel })
		end },
		{ key = "pick", title = "each card type picked", proven = "run 1, 2026-11-23: 10/10", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			local good, tried = 0, 0
			for _, tile in ipairs(page.tiles) do
				if tile:IsVisible() then
					tried = tried + 1
					local style = tile.style
					tile:Click()
					r:Sleep(0.3)
					local users = #ns.CardStyleUsers(style)
					local badges = 0
					for _, tab in ipairs(page.tabs) do
						local n = tostring(tab:GetText()):match("%((%d+)%)")
						badges = badges + (tonumber(n) or 0)
					end
					local lit = LitCount(page)
					local ok = page.Picked() == style and lit == users and badges == users
					r:Log(("%s: picked %s, %d cards use it, %d rows lit, tabs count %d"):format(style, tostring(page.Picked()),
						users, lit, badges))
					if ok then good = good + 1 end
					if style == "danger" or style == "ticker" then
						r:Shot("picked " .. style, { behind = SettingsPanel })
					end
				end
			end
			r:Verdict(tried > 0 and good == tried, ("%d of %d types: picked, lit and counted right"):format(good, tried))
			page.Pick("danger")
		end },
		{ key = "tabs", title = "each situation tab", proven = "queue qcb80, 2026-11-23: 12/12", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			for g, tab in ipairs(page.tabs) do
				tab:Click()
				r:Sleep(0.4)
				local others = 0
				for n, list in ipairs(page.lists) do
					if n ~= g and list:IsVisible() then others = others + 1 end
				end
				local list = page.lists[g]
				local want = #page.groups[g].items
				local _, height = list:GetSize()
				r:Log(("tab %d %s: current %d, list shown %s, %d rows, %.0f tall, other lists shown %d"):format(g,
					tostring(tab:GetText()), page.Current(), tostring(list:IsVisible()), want, height or 0, others))
				r:Verdict(page.Current() == g and list:IsVisible() and others == 0 and (height or 0) >= want * 28 - 1,
					("tab %d: its %d rows, only its"):format(g, want))
				-- (Scrolled to the tabs: they and the tab's rows in view, nothing
				-- over the tab, the preview docked at the top included.)
				ScrollTo(tab)
				r:Sleep(0.4)
				local hits = r:Overlaps(tab, SettingsPanel)
				if #hits > 0 then r:Log(("tab %d covers: %s"):format(g, table.concat(hits, ", "))) end
				r:Verdict(InView(tab, true) and #hits == 0, ("tab %d in view once scrolled to, nothing over it"):format(g))
				r:Shot("tab " .. g, { behind = SettingsPanel })
			end
			page.tabs[1]:Click()
		end },
		{ key = "taboff", title = "Combat's tab switched off", proven = "queue qcb80, 2026-11-23: 5/5", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			r:Set("cards", true)
			r:Set(COMBAT_TAB, true)
			ns.FlipSettingKey(COMBAT_TAB) -- (as its right-click does)
			r:Sleep(0.4)
			local tab = page.tabs[1]
			local _, why = ns.CardAllowed("combatIn")
			local zoneOk, zoneWhy = ns.CardAllowed("zone")
			r:Log(("Combat tab %s, greyed %s; combatIn: %s; zone: %s %s"):format(tostring(ns.db[COMBAT_TAB]),
				tostring(tab.IsOff and tab.IsOff()), tostring(why), tostring(zoneOk), tostring(zoneWhy)))
			ScrollTo(tab) -- (the greyed tab in the shot)
			r:Sleep(0.3)
			r:Verdict(ns.db[COMBAT_TAB] == false and tab.IsOff and tab.IsOff(), "right-click turned it off, greyed")
			r:Verdict(not ns.CardOn("combatIn") and not ns.CardOn("death"), "its cards off (Entering combat, Death)")
			r:Verdict(type(why) == "string" and why:find(ns.L["Events"], 1, true) ~= nil, "/cine why names its tab")
			r:Verdict(not (type(zoneWhy) == "string" and zoneWhy:find(ns.L["Events"], 1, true)), "Places' cards not held by it")
			r:Shot("Combat tab off", { behind = SettingsPanel })
			ns.FlipSettingKey(COMBAT_TAB)
			r:Sleep(0.3)
			r:Verdict(ns.db[COMBAT_TAB] == true and ns.Setting("combatOnEnter") == (ns.db.combatOnEnter and true or false),
				"back on: its cards follow their ticks again")
		end },
		{ key = "find", title = "a card on another tab found", proven = "run 1, 2026-11-23: 2/2", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			page.tabs[1]:Click()
			r:Sleep(0.3)
			ns.CardEventFlash("reputation")
			r:Sleep(0.8)
			local g = page.tabOf.reputation
			r:Verdict(page.Current() == g, "its row's flash picked its tab (" .. tostring(page.groups[g].name) .. ")")
			page.tabs[1]:Click()
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			r:Sleep(0.5)
			local said = ns.FindSetting("cardReputationOn")
			r:Sleep(3.2) -- (the search looks till the row stays put)
			local entry = ns.FindEntryOf("cardReputationOn")
			local tick = entry and entry.edges and entry.edges.top
			r:Log(("/cine find cardReputationOn: said %s, tab now %d, tick shown %s"):format(tostring(said),
				page.Current(), tostring(tick and tick:IsVisible())))
			r:Verdict(page.Current() == g and tick and tick:IsVisible() and InView(tick, true), "/cine find shows its tab and row")
			r:Shot("/cine find cardReputationOn", { behind = SettingsPanel })
		end },
		{ key = "pageoff", title = "Card Vision switched off", proven = "run 1, 2026-11-23: 1/1", run = function(r)
			r:Set("cards", false)
			ns.lowHealthKit.Refresh()
			Open(r)
			r:Verdict(ns.PageOffCardWanted(PAGE) == true, "the page's off card shows")
			r:Shot("Card Vision off", { behind = SettingsPanel })
			r:Set("cards", true)
			ns.lowHealthKit.Refresh()
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		{ key = "questline", title = "the game's quest line as the Quest progress card", handsOff = true, run = function(r)
			-- (Card Vision is Visions': left out (Load Visions unticked), no cards. Run qfe27.)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			r:Set("cards", true)
			r:Set(STORY_TAB, true)
			r:Set("cardQuestProgressOn", true)
			for _, id in ipairs({ "questProgress", "levelUp", "zone", "subzone", "discover" }) do ns.Cards.Cut(id) end
			r:Sleep(1)
			local look = ns.CardLook("questProgress")
			local allowed, why = ns.CardAllowed("questProgress")
			r:Log(("look: place %s, align %s, no letterbox %s; letterbox up %s; allowed %s %s"):format(
				tostring(look.combatPlace), tostring(look.combatAlign), tostring(look.combatBarFallback),
				tostring(ns.LetterboxUp and ns.LetterboxUp()), tostring(allowed), tostring(why or "")))
			if not allowed then return r:Fail("the card isn't allowed here: " .. tostring(why)) end
			local text, kind = GameQuestLine(r, 5)
			r:Sleep(0.6)
			local card = ns.Cards.Current()
			r:Log(("card: %s \"%s\" / \"%s\"; game's line shown %s"):format(tostring(card and card.id),
				tostring(card and card.name), tostring(card and card.sub), tostring(GameLineShown(text, kind))))
			r:Verdict(card and card.id == "questProgress" and card.name == "Handful of Oats" and card.sub == "5/8",
				"the Quest progress card shows \"Handful of Oats\" with 5/8")
			r:Verdict(not GameLineShown(text, kind), "the game's yellow line is gone")
			local x, y = CardBox("text")
			local w, h = UIParent:GetWidth() * UIParent:GetEffectiveScale(), UIParent:GetHeight() * UIParent:GetEffectiveScale()
			r:Log(("card words at x %s, y %s of %.0f x %.0f"):format(tostring(x and ("%.0f"):format(x)),
				tostring(y and ("%.0f"):format(y)), w, h))
			r:Verdict(x and y and x < w * 0.25 and y > h * 0.8, "its words in the top left")
			r:Shot("Quest progress card, top left", { behind = _G.CinematicCard })
			text, kind = GameQuestLine(r, 6)
			r:Sleep(1)
			card = ns.Cards.Current()
			r:Log(("after 6/8: card %s \"%s\" / \"%s\"; game's line shown %s"):format(tostring(card and card.id),
				tostring(card and card.name), tostring(card and card.sub), tostring(GameLineShown(text, kind))))
			r:Verdict(card and card.id == "questProgress" and card.sub == "6/8" and not GameLineShown(text, kind),
				"a newer count replaces it, the game's line gone again")
			ns.Cards.Cut("questProgress")
		end },
		{ key = "errorline", title = "the game's red error line as the Error messages card", handsOff = true, run = function(r)
			-- (Card Vision is Visions': left out (Load Visions unticked), no cards. Run qfe27.)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (Cinematic_ToggleLetterbox and ns.LetterboxUp) then
				return r:Skip("Atmosphere left out (Modules.lua): no letterbox to test")
			end
			r:Set("cards", true)
			r:Set(COMBAT_TAB, true)
			r:Set("cardErrorOn", true)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			for _, id in ipairs({ "error", "questProgress", "levelUp", "zone", "subzone", "discover" }) do ns.Cards.Cut(id) end
			-- (The bars brought in by their key if they're not up; taken out after.
			-- CineMode turned off for the test: its bars given 3 s to go out first,
			-- run 1 (qb06f) found them still fading and left the no-letterbox check out.)
			local settle = GetTime()
			r:WaitFor(nil, { check = function() return not ns.LetterboxUp() or GetTime() - settle > 3 end })
			local raised = not ns.LetterboxUp()
			if raised then
				Cinematic_ToggleLetterbox()
				local t = GetTime()
				r:WaitFor(nil, { check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			end
			r:Sleep(1)
			local look = ns.CardLook("error")
			local allowed, why = ns.CardAllowed("error")
			r:Log(("look: base %s, place %s, no letterbox %s; letterbox up %s (raised by the test %s); allowed %s %s"):format(
				tostring(ns.CardBase("error")), tostring(look.combatPlace), tostring(look.combatBarFallback),
				tostring(ns.LetterboxUp()), tostring(raised), tostring(allowed), tostring(why or "")))
			if not allowed then return r:Fail("the card isn't allowed here: " .. tostring(why)) end
			-- The game's own red line, as the game writes it.
			local function Red(kindName, text)
				local kind = _G[kindName]
				if kind and UIErrorsFrame.TryDisplayMessage then
					UIErrorsFrame:TryDisplayMessage(kind, text, _G.RED_FONT_COLOR:GetRGB())
				else
					UIErrorsFrame:AddMessage(text, _G.RED_FONT_COLOR:GetRGB())
				end
				r:Log(("the game's red line \"%s\" written (kind %s)"):format(text, tostring(kind)))
				return text, kind
			end
			local function Say(when, text, kind)
				local card = ns.Cards.Current()
				r:Log(("%s: card %s \"%s\"; game's line shown %s"):format(when, tostring(card and card.id),
					tostring(card and card.name), tostring(GameLineShown(text, kind))))
				return card
			end
			local text, kind = Red("LE_GAME_ERR_ABILITY_COOLDOWN", _G.ERR_ABILITY_COOLDOWN)
			r:Sleep(0.4)
			local card = Say("first", text, kind)
			r:Verdict(card and card.id == "error" and card.name == text, "the Error messages card shows the line")
			r:Verdict(not GameLineShown(text, kind), "the game's red line is gone")
			-- (The same line again while the card's still up: its hold is 1.5 s,
			-- so before the shot, which takes about 2 s. Run 1 (qb06f) wrote it
			-- after the shot, with the card already gone.)
			Red("LE_GAME_ERR_ABILITY_COOLDOWN", _G.ERR_ABILITY_COOLDOWN)
			r:Sleep(0.2)
			Say("same again", text, kind)
			r:Verdict(ns.Cards.Current() == card and not GameLineShown(text, kind),
				"the same line again: the same card stays, the game's line gone")
			local _, y = CardBox("text")
			local h = UIParent:GetHeight() * UIParent:GetEffectiveScale()
			r:Log(("card words at y %s of %.0f"):format(tostring(y and ("%.0f"):format(y)), h))
			r:Verdict(y and y > h * 0.8, "its words in the letterbox's top bar")
			r:Shot("Error messages card in the letterbox", { behind = _G.CinematicCard })
			text, kind = Red("LE_GAME_ERR_OUT_OF_RANGE", _G.ERR_OUT_OF_RANGE)
			r:Sleep(1)
			card = Say("newer", text, kind)
			r:Verdict(card and card.id == "error" and card.name == text and not GameLineShown(text, kind),
				"a newer line replaces it, the game's line gone")
			ns.Cards.Cut("error")
			-- (Hide error messages' Out of combat box ticked: the game's line hidden
			-- by us and no card for it, letterbox up. Fix card
			-- Tools/audits/2026-12-09-error-card-hidden.md; ledger
			-- Tools/tests/card-events-tab.md.)
			if ns.ModuleLoaded and not ns.ModuleLoaded("qol") then
				-- (A SKIP, not a line: run q6591 passed with it left out unseen.)
				r:Skip("Quality of Life left out (Load Quality of Life unticked): Hide error messages is its setting, the hide box check left out")
			else
				r:Set("handleQuality", true)
				r:Set("hideErrorsOutOfCombat", true)
				local t = GetTime()
				r:WaitFor(nil, { handsOff = true, check = function() return ns.errorsHiddenByUs or GetTime() - t > 3 end })
				r:Log(("hide box ticked: hidden by us %s, the game's error frame's alpha %.2f"):format(
					tostring(ns.errorsHiddenByUs), UIErrorsFrame:GetAlpha()))
				if not ns.errorsHiddenByUs then
					r:Fail("the hide box didn't hide the game's red lines within 3 s: no card check")
				else
					text, kind = Red("LE_GAME_ERR_ABILITY_COOLDOWN", _G.ERR_ABILITY_COOLDOWN)
					r:Sleep(0.6)
					card = Say("hide box ticked", text, kind)
					r:Verdict(not (card and card.id == "error") and UIErrorsFrame:GetAlpha() == 0,
						"Hide error messages ticked: no Error messages card, the game's red lines still hidden")
				end
				r:Set("hideErrorsOutOfCombat", false)
				t = GetTime()
				r:WaitFor(nil, { handsOff = true, check = function() return not ns.errorsHiddenByUs or GetTime() - t > 3 end })
				ns.Cards.Cut("error")
			end
			if raised then
				Cinematic_ToggleLetterbox()
				local t = GetTime()
				r:WaitFor(nil, { check = function() return not ns.LetterboxUp() or GetTime() - t > 5 end })
				r:Sleep(0.5)
				text, kind = Red("LE_GAME_ERR_ABILITY_COOLDOWN", _G.ERR_ABILITY_COOLDOWN)
				r:Sleep(0.4)
				card = Say("no letterbox", text, kind)
				r:Verdict(not (card and card.id == "error") and GameLineShown(text, kind),
					"no letterbox up: no card, the game's red line stays")
				r:Shot("No letterbox: the game's red line")
			else
				r:Log("the letterbox was up already (CineMode): the no-letterbox check left out, not put down")
			end
		end },
		-- (The user, 2026-12-07: "You cannot attack that target." three times
		-- in a row, game's red lines up, no card, CineMode on. Step 8 ran with
		-- CineMode off only. The same line three times, through the game's own
		-- event handler, in CineMode.)
		{ key = "errorcine", title = "in CineMode: \"You cannot attack that target.\" three times as the Error messages card", handsOff = true, run = function(r)
			-- (Card Vision is Visions': left out (Load Visions unticked), no cards. Run qfe27.)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then
				return r:Skip("no letterbox or CineMode toggle in this build")
			end
			r:Set("cards", true)
			r:Set(COMBAT_TAB, true)
			r:Set("cardErrorOn", true)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			for _, id in ipairs({ "error", "questProgress", "levelUp", "zone", "subzone", "discover" }) do ns.Cards.Cut(id) end
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			-- (The game's own kind and words for the line, found, not guessed.)
			local text, kind = _G.ERR_BADATTACKTARGET, _G.LE_GAME_ERR_BADATTACKTARGET
			if text ~= "You cannot attack that target." then
				text, kind = nil, nil
				for name, value in pairs(_G) do
					if type(value) == "string" and value == "You cannot attack that target." and name:find("^ERR_") then
						text, kind = value, _G["LE_GAME_" .. name]
						r:Log(("its words found as %s"):format(name))
						break
					end
				end
			end
			text = text or "You cannot attack that target."
			local current = ns.Cards.Current()
			local allowed, why = ns.CardAllowed("error")
			r:Log(("CineMode %s, letterbox up %s; allowed %s %s; card on screen %s; kind %s"):format(
				tostring(ns.IsCineModeOn()), tostring(ns.LetterboxUp()), tostring(allowed), tostring(why or ""),
				tostring(current and current.id), tostring(kind)))
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			local onEvent = UIErrorsFrame:GetScript("OnEvent")
			for i = 1, 3 do
				if kind and onEvent then
					onEvent(UIErrorsFrame, "UI_ERROR_MESSAGE", kind, text)
				else
					UIErrorsFrame:AddMessage(text, _G.RED_FONT_COLOR:GetRGB())
				end
				r:Sleep(0.35)
				-- (In CineMode it plays in the top bar's own spot, not the main
				-- one ns.Cards.Current gives: run q2513 read that and failed.)
				local card = ns.Cards.Playing("error") or ns.Cards.Current()
				local shown = kind and GameLineShown(text, kind)
				r:Log(("line %d (%s): card %s \"%s\"; game's line shown %s"):format(i,
					(kind and onEvent) and "the game's OnEvent" or "AddMessage", tostring(card and card.id),
					tostring(card and card.name), tostring(shown)))
				r:Verdict(card and card.id == "error" and card.name == text and not shown,
					("line %d: the card has it, the game's red line gone"):format(i))
				if i == 1 then r:Shot("CineMode: the attack error as the card", { behind = _G.CinematicCard }) end
			end
			ns.Cards.Cut("error")
			r:Sleep(1)
			-- (Spots, 2026-12-07: the user's run had the error left to the game
			-- behind a Zone card. Zone low on the screen, the error in the top
			-- bar's middle and a Ticker card at its left, all at once; then
			-- Entering combat in the error's own spot leaves it to the game.)
			local function Spot(id) local c = ns.Cards.Playing(id) return c and c.spot or "none" end
			ns.Cards.Fire("zone", { name = GetRealZoneText() or "Zone", sub = "" }, true)
			r:Sleep(0.3)
			if kind and onEvent then onEvent(UIErrorsFrame, "UI_ERROR_MESSAGE", kind, text)
			else UIErrorsFrame:AddMessage(text, _G.RED_FONT_COLOR:GetRGB()) end
			ns.Cards.Fire("questProgress", { name = ns.L["Handful of Oats"], sub = "5/8" }, true)
			r:Sleep(0.4)
			r:Log(("together: zone %s, error %s, quest progress %s; game's line shown %s"):format(Spot("zone"),
				Spot("error"), Spot("questProgress"), tostring(kind and GameLineShown(text, kind))))
			r:Verdict(Spot("zone") == "main" and Spot("error") == "top_center" and Spot("questProgress") == "top_left",
				"Zone, the error and a Ticker card on screen together, each in its own spot")
			r:Verdict(not (kind and GameLineShown(text, kind)), "the game's red line gone with the Zone card up")
			r:Shot("Zone, the error and Quest progress together", { behind = _G.CinematicCard })
			for _, id in ipairs({ "zone", "error", "questProgress" }) do ns.Cards.Cut(id) end
			r:Sleep(1.5)
			ns.Cards.Fire("combatIn", ns.CardSample("combatIn") or { name = "Combat" }, true)
			r:Sleep(0.3)
			if kind and onEvent then onEvent(UIErrorsFrame, "UI_ERROR_MESSAGE", kind, text)
			else UIErrorsFrame:AddMessage(text, _G.RED_FONT_COLOR:GetRGB()) end
			r:Sleep(0.3)
			r:Log(("same spot: entering combat %s, error %s; game's line shown %s"):format(Spot("combatIn"),
				Spot("error"), tostring(kind and GameLineShown(text, kind))))
			-- (Since rows, 2026-12-10, the user: "you could have a combat and
			-- error message card happen at the same time": beside it now.)
			r:Verdict(Spot("combatIn") ~= "none" and Spot("error") ~= "none" and Spot("error") ~= Spot("combatIn")
				and not (kind and GameLineShown(text, kind)),
				"same place: Entering combat stays, the error card beside it, the game's red line gone")
			ns.Cards.Cut("combatIn")
			-- (The user, 2026-12-08: "Spell is not ready yet." on the card with
			-- the spell ready. The error card waited in the queue and showed
			-- late: behind a bigger card that cut in on its cut, or behind
			-- another addon's title. It shows now or never.)
			local function Line(t, k)
				if k and onEvent then onEvent(UIErrorsFrame, "UI_ERROR_MESSAGE", k, t)
				else UIErrorsFrame:AddMessage(t, _G.RED_FONT_COLOR:GetRGB()) end
			end
			local function QueuedErrors(spot)
				local _, waiting = ns.Cards.Queue({ spot = spot })
				local n = 0
				for _, c in ipairs(waiting or {}) do if c.id == "error" then n = n + 1 end end
				return n
			end
			r:Sleep(1.5)
			Line(text, kind)
			r:Sleep(0.3)
			local first = ns.Cards.Playing("error")
			-- (A newer error cuts in on the first, then Entering combat comes in
			-- the same frame. Since rows (2026-12-10) Entering combat goes
			-- beside it, cutting nothing: the newer error shows once the first's
			-- quick fade is done, the first never again. Run qa6a2 read the
			-- newer one's 0.25 s wait as "late".)
			local newer = _G.ERR_OUT_OF_RANGE or "Out of range."
			Line(newer, _G.LE_GAME_ERR_OUT_OF_RANGE)
			ns.Cards.Fire("combatIn", ns.CardSample("combatIn") or { name = "Combat" }, true)
			local queued = QueuedErrors(first and first.spot or "top_center")
			r:Sleep(0.5)
			local now = ns.Cards.Playing("error")
			r:Log(("error up %s, then a newer error and Entering combat: errors waiting %d at once; 0.5 s on: error %s, combat %s"):format(
				tostring(first and first.name), queued, tostring(now and now.name), Spot("combatIn")))
			r:Verdict(first and queued <= 1 and now and now.name == newer and Spot("combatIn") ~= "none",
				"a newer error and Entering combat together: the newer error up within 0.5 s, beside Entering combat")
			for _ = 1, 30 do
				r:Sleep(0.1)
				local up = ns.Cards.Playing("error")
				if up and up.name ~= newer then break end
			end
			local stale = ns.Cards.Playing("error")
			r:Verdict(not (stale and stale.name ~= newer), "the first error never shows again: " .. tostring(stale and stale.name))
			ns.Cards.Cut("combatIn")
			ns.Cards.Cut("error")
			r:Sleep(1)
			-- (Another addon's title on screen: the error doesn't wait for it.)
			if not ns.errorWaitProbe then
				ns.errorWaitProbe = true
				ns.AddCardWait(function(id) return ns.errorWaitBlock and id == "error" and "test: another addon's title" or nil end)
			end
			r:Sleep(0.5)
			ns.errorWaitBlock = true
			Line(text, kind)
			r:Sleep(0.3)
			local blocked = ns.Cards.Playing("error")
			r:Log(("another addon's title up: error card %s; game's line shown %s"):format(tostring(blocked and blocked.name),
				tostring(kind and GameLineShown(text, kind))))
			r:Verdict(not blocked and (not kind or GameLineShown(text, kind)),
				"another addon's title up: no error card, the game's red line stays")
			ns.errorWaitBlock = nil
			r:Sleep(1)
			r:Verdict(not ns.Cards.Playing("error"), "the title gone: the old error card doesn't show late")
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		-- (Run q2f3c: Load Visions off in the user's settings, no cards, the
		-- run stopped at once. The test brings Visions in itself: Load Visions
		-- ticked, one Reload click, picked up at the next step; put back at the
		-- end. Queue it before the steps that need cards.)
		{ key = "visions", title = "Visions loaded (Load Visions ticked, a Reload if it wasn't)", run = function(r)
			if ns.Cards then return r:Log("Visions loaded already: nothing to do") end
			r:Log(("Visions not loaded (loadVisions = %s): ticked, Reload next"):format(
				tostring(ns.GetDB and ns.GetDB().loadVisions)))
			r:Set("loadVisions", true)
			r:WaitFor("Reload, to load Visions (Card Vision is part of it)",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		-- (The user, 2026-12-09: an objective done stands out a little. In
		-- CineMode, the game's last count and its (Complete) line as the game
		-- writes them: the count in the top bar's left end, Complete in its
		-- middle, its words bigger.)
		{ key = "questdone", title = "in CineMode: an objective done as the Quest progress card, top middle and bigger", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then
				return r:Skip("no letterbox or CineMode toggle in this build")
			end
			r:Set("cards", true)
			r:Set(STORY_TAB, true)
			r:Set("cardQuestProgressOn", true)
			-- (Off for a player from before it, as the user is: questDoneCenterOffV1.)
			r:Set("cardQuestDoneCenter", true)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			for _, id in ipairs({ "error", "questProgress", "levelUp", "zone", "subzone", "discover", "combatIn" }) do
				ns.Cards.Cut(id)
			end
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			-- A spot's card words: its left edge and its font's height (nil: none up).
			local function Words(spot)
				local slot = ns.Cards.Spots()[spot]
				local cue = slot and slot.frame and slot.frame.cue
				local text = cue and cue.text
				if not (slot and slot.current and text and ns.Flag(text:IsShown())) then return nil end
				local l, s = text:GetLeft(), text:GetEffectiveScale()
				local _, size = text:GetFont()
				if type(l) ~= "number" or (issecretvalue and issecretvalue(l)) then return nil end
				return l * s, size and size * s, slot.current
			end
			local countText, countKind = GameQuestLine(r, 8)
			r:Sleep(0.4)
			local doneText = ERR_QUEST_OBJECTIVE_COMPLETE_S:format("Handful of Oats")
			local doneKind = _G.LE_GAME_ERR_QUEST_OBJECTIVE_COMPLETE_S
			if doneKind and UIErrorsFrame.TryDisplayMessage then
				UIErrorsFrame:TryDisplayMessage(doneKind, doneText, 1, 1, 0)
			else
				UIErrorsFrame:AddMessage(doneText, 1, 1, 0)
			end
			r:Log(("the game's line \"%s\" written (kind %s)"):format(doneText, tostring(doneKind)))
			r:Sleep(0.6)
			local w = UIParent:GetWidth() * UIParent:GetEffectiveScale()
			local cx, csize, count = Words("top_left")
			local dx, dsize, done = Words("top_center")
			r:Log(("top left: %s \"%s\" x %s size %s; top middle: %s \"%s\" x %s size %s; screen %.0f wide"):format(
				tostring(count and count.id), tostring(count and count.sub), tostring(cx and ("%.0f"):format(cx)),
				tostring(csize and ("%.1f"):format(csize)), tostring(done and done.id), tostring(done and done.sub),
				tostring(dx and ("%.0f"):format(dx)), tostring(dsize and ("%.1f"):format(dsize)), w))
			r:Log(("game's lines shown: count %s, done %s"):format(tostring(GameLineShown(countText, countKind)),
				tostring(doneKind and GameLineShown(doneText, doneKind))))
			r:Verdict(done and done.id == "questProgress" and done.sub == ns.L["Complete"],
				"the Complete card plays in the top bar's middle")
			r:Verdict(dx and dx > w * 0.25 and dx < w * 0.6, "its words in the middle of the screen")
			r:Verdict(dsize and csize and dsize > csize * 1.1,
				"its words bigger than the count's (x1.15)")
			r:Verdict(count and count.sub == "8/8" and cx and cx < w * 0.25, "the 8/8 count stays in the top left")
			r:Verdict(not (doneKind and GameLineShown(doneText, doneKind)), "the game's (Complete) line is gone")
			r:Shot("CineMode: 8/8 top left, Complete top middle", { behind = _G.CinematicCard })
			ns.Cards.Cut("questProgress") -- (every spot's)
			r:Sleep(1)
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		-- (The user, 2026-12-10: taking a quest that's done at once showed a
		-- bare "Objective Complete.", no quest named. Their log: the game's
		-- nameless done line and the full count 0.05 s apart, both orders
		-- (15:07:16 bare first, 15:07:33 count first). Now one card, the
		-- objective's name with Complete, top middle. Offline: questprogress.lua.)
		{ key = "questtaken", title = "in CineMode: a quest done as you take it shows one card naming its objective, Complete (both orders)", proven = "queue q3519, 2026-12-10: 10/10", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then
				return r:Skip("no letterbox or CineMode toggle in this build")
			end
			r:Set("cards", true)
			r:Set(STORY_TAB, true)
			r:Set("cardQuestProgressOn", true)
			r:Set("cardQuestDoneCenter", true)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			for _, id in ipairs({ "error", "questProgress", "levelUp", "zone", "subzone", "discover", "combatIn" }) do
				ns.Cards.Cut(id)
			end
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			-- The game's line written as its frame does (its kind's number).
			local function Write(kindName, text)
				local kind = _G["LE_GAME_" .. kindName]
				if kind and UIErrorsFrame.TryDisplayMessage then
					UIErrorsFrame:TryDisplayMessage(kind, text, 1, 1, 0)
				else
					UIErrorsFrame:AddMessage(text, 1, 1, 0)
				end
				r:Log(("the game's line \"%s\" written (kind %s)"):format(text, tostring(kind)))
				return kind
			end
			local bare, count = ERR_QUEST_UNKNOWN_COMPLETE, ERR_QUEST_ADD_ITEM_SII:format("Surplus Crops", 1, 1)
			local function Spot(spot)
				local slot = ns.Cards.Spots()[spot]
				return slot and slot.current
			end
			for _, order in ipairs({ "bare first", "count first" }) do
				local bareKind, countKind
				if order == "bare first" then
					bareKind = Write("ERR_QUEST_UNKNOWN_COMPLETE", bare)
					r:Sleep(0.05)
					countKind = Write("ERR_QUEST_ADD_ITEM_SII", count)
				else
					countKind = Write("ERR_QUEST_ADD_ITEM_SII", count)
					r:Sleep(0.05)
					bareKind = Write("ERR_QUEST_UNKNOWN_COMPLETE", bare)
				end
				r:Sleep(1.2)
				local mid, left = Spot("top_center"), Spot("top_left")
				r:Log(("%s: top middle %s \"%s|%s\"; top left %s \"%s|%s\""):format(order,
					tostring(mid and mid.id), tostring(mid and mid.name), tostring(mid and mid.sub),
					tostring(left and left.id), tostring(left and left.name), tostring(left and left.sub)))
				r:Verdict(mid and mid.id == "questProgress" and mid.name == "Surplus Crops"
					and mid.sub == ns.L["Complete"], order .. ": one card in the top middle, Surplus Crops, Complete")
				r:Verdict(not (left and left.id == "questProgress"), order .. ": no count card left in the top left")
				r:Verdict(not (bareKind and GameLineShown(bare, bareKind))
					and not (countKind and GameLineShown(count, countKind)), order .. ": both game lines gone")
				if order == "bare first" then
					r:Shot("CineMode: quest taken done, one card Surplus Crops Complete", { behind = _G.CinematicCard })
				end
				ns.Cards.Cut("questProgress")
				r:Sleep(1.5)
			end
			-- (The user, 2026-12-10 17:36: taking Wheeler's Fleeing Steeds the
			-- bare words came under a kind we didn't take and stayed, no card,
			-- nothing in the log. The bare words under another kind now: the
			-- done card, the game's line gone. Offline: questprogress.lua.)
			local otherKind = Write("ERR_INV_FULL", bare)
			r:Sleep(1.2)
			local mid = Spot("top_center")
			r:Log(("another kind: top middle %s \"%s\""):format(tostring(mid and mid.id), tostring(mid and mid.name)))
			r:Verdict(mid and mid.id == "questProgress" and mid.name == bare,
				"bare words under another kind: the done card in the top middle")
			r:Verdict(not (otherKind and GameLineShown(bare, otherKind)), "bare words under another kind: the game's line gone")
			ns.Cards.Cut("questProgress")
			r:Sleep(1)
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		-- (A player, 2026-12-10: the Rested card moved to the middle of the
		-- screen said Rested twice, over and under the place's name. Fixed in
		-- 5aa4f11a, offline check restedcardlines.lua. In CineMode, the card
		-- in the top bar, the middle of the screen and the lower third:
		-- Rested once in each.)
		{ key = "restedlines", title = "in CineMode: the Rested card says Rested once, in the bar, the middle and the lower third; New pet, Rare and Discovered in the bar too", proven = "queue q27ef, 2026-12-10: 14/14", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then
				return r:Skip("no letterbox or CineMode toggle in this build")
			end
			r:Set("cards", true)
			r:Set(PLACES_TAB, true)
			r:Set("cardRestedOn", true)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			for _, id in ipairs({ "rested", "zone", "subzone", "discover", "error", "questProgress" }) do ns.Cards.Cut(id) end
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			local rested = ns.L["Rested"]
			-- The playing Rested card's lines: over, under, and whether in a bar.
			local function Lines()
				for _, slot in pairs(ns.Cards.Spots()) do
					local cue = slot.current and slot.current.id == "rested" and slot.frame and slot.frame.cue
					if cue then
						local over = ns.Flag(cue.meta:IsShown()) and cue.meta:GetText() or nil
						local under = ns.Flag(cue.sub:IsShown()) and cue.sub:GetText() or nil
						return true, over, under, cue.barSide
					end
				end
				return false
			end
			-- (Words only over the name, nothing under: drawn as the Rested
			-- card, in its look. 2026-12-10: in a bar they showed just the
			-- name. New zone's Discovered as CardMoments.lua's NewZoneCard.)
			local others = {
				{ "New pet", ns.CardSequences.collect()[2], ns.L["New pet"] },
				{ "Rare", ns.CardSample("rare"), ns.L["Rare elite"] },
				{ "Discovered", { meta = ns.L["Discovered"], name = "Westfall", sub = "" }, ns.L["Discovered"] },
			}
			for _, place in ipairs({ "top", "screen", "third" }) do
				r:Set("cardPlace_rested", place)
				ns.Cards.Fire("rested", ns.CardSample("rested"), true)
				r:Sleep(0.8)
				local up, over, under, bar = Lines()
				r:Log(("%s: card up %s, over \"%s\", under \"%s\", bar %s"):format(place, tostring(up), tostring(over),
					tostring(under), tostring(bar)))
				local count = (over == rested and 1 or 0) + (under == rested and 1 or 0)
				r:Verdict(up and count == 1, place .. ": Rested shows once")
				if place == "top" then
					r:Verdict(bar ~= nil and under == rested, "top: in the bar, Rested beside the place's name")
				else
					r:Verdict(over == rested, place .. ": Rested over the place's name")
				end
				r:Shot("Rested card: " .. place, { behind = _G.CinematicCard })
				ns.Cards.Cut("rested")
				r:Sleep(1.2)
				-- (The others in the bar and the middle: the lower third draws
				-- as the middle, offline restedcardlines.lua.)
				if place ~= "third" then
					for _, other in ipairs(others) do
						local label, card, words = other[1], other[2], other[3]
						ns.Cards.Fire("rested", card, true)
						r:Sleep(0.8)
						up, over, under, bar = Lines()
						r:Log(("%s, %s: card up %s, over \"%s\", under \"%s\", bar %s"):format(label, place, tostring(up),
							tostring(over), tostring(under), tostring(bar)))
						if place == "top" then
							r:Verdict(up and bar ~= nil and over == nil and under == words,
								("%s, top: in the bar, \"%s\" beside the name once"):format(label, tostring(words)))
						else
							r:Verdict(up and over == words and under == nil,
								("%s, %s: \"%s\" over the name once"):format(label, place, tostring(words)))
						end
						if place == "top" and label == "Discovered" then
							r:Shot("Discovered in the bar", { behind = _G.CinematicCard })
						end
						ns.Cards.Cut("rested")
						r:Sleep(1.2)
					end
				end
			end
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		-- (2026-12-10, carddrawmatrix.lua: Headline's a word to a line made a
		-- two-word name two lines tall in a one-line bar, over its edge. In
		-- CineMode, the Rested card in Headline's look: one line in the top
		-- bar, inside it; stacked in the middle.)
		{ key = "headlinebar", title = "in CineMode: a Headline card one line in the top bar, a word to a line in the middle", proven = "queue q32f7, 2026-12-10: 5/5", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then
				return r:Skip("no letterbox or CineMode toggle in this build")
			end
			r:Set("cards", true)
			r:Set(PLACES_TAB, true)
			r:Set("cardRestedOn", true)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			r:Set("cardBase_rested", "headline")
			for _, id in ipairs({ "rested", "zone", "subzone", "discover", "error", "questProgress" }) do ns.Cards.Cut(id) end
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			local card = { meta = ns.L["Rested"], name = "Elwynn Forest", sub = "" }
			for _, place in ipairs({ "top", "screen" }) do
				r:Set("cardPlace_rested", place)
				ns.Cards.Fire("rested", card, true)
				r:Sleep(1.2)
				local cue
				for _, slot in pairs(ns.Cards.Spots()) do
					if slot.current and slot.current.id == "rested" and slot.frame then cue = slot.frame.cue end
				end
				local text = cue and cue.text:GetText()
				local h = cue and cue.text:GetHeight()
				local bar = cue and cue.barShare and cue.barShare * (cue.over:GetHeight() or 0)
				local plain = type(text) == "string" and not (issecretvalue and issecretvalue(text))
				r:Log(("%s: card up %s, words \"%s\", height %s, bar %s, in a bar %s"):format(place, tostring(cue ~= nil),
					plain and text:gsub("\n", "|") or tostring(text), h and ("%.1f"):format(h) or "?",
					bar and ("%.1f"):format(bar) or "-", tostring(cue and cue.barSide)))
				if place == "top" then
					r:Verdict(plain and cue.barSide ~= nil and not text:find("\n"), "top bar: the name on one line")
					r:Verdict(h and bar and h <= bar + 0.5, "top bar: the name no taller than the bar")
				else
					r:Verdict(plain and text:find("\n") ~= nil, "middle: a word to a line")
				end
				r:Shot("Headline card: " .. place, { behind = _G.CinematicCard })
				ns.Cards.Cut("rested")
				r:Sleep(1.2)
			end
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		-- (Rows, 2026-12-10: the user's Rested card over the Sleeping bag line,
		-- and "you could have a combat and error message card happen at the
		-- same time". Boxes read off the game's own text regions, in screen
		-- pixels, not from the row's own math.)
		{ key = "rows", title = "in CineMode: Entering combat and an error side by side; the Sleeping bag line and a Rested card side by side", proven = "queue qd9bf, 2026-12-10: 13/13", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then
				return r:Skip("no letterbox or CineMode toggle in this build")
			end
			r:Set("cards", true)
			r:Set(COMBAT_TAB, true)
			r:Set(PLACES_TAB, true)
			r:Set("cardErrorOn", true)
			r:Set("cardRestedOn", true)
			r:Set("cardPlace_rested", "top")
			r:Set("cardAlign_rested", "cardNotchClear", "center")
			r:Set("cardBase_rested", "ticker")
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			for _, id in ipairs({ "rested", "zone", "error", "questProgress", "combatIn", "combatOut" }) do ns.Cards.Cut(id) end
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			local screenW = UIParent:GetWidth() * UIParent:GetEffectiveScale()
			-- A region's left and right in screen pixels (nil: hidden or unread).
			local function Edges(region)
				if not (region and ns.Flag(region:IsVisible())) then return nil end
				local l, rt, s = region:GetLeft(), region:GetRight(), region:GetEffectiveScale()
				if type(l) ~= "number" or type(rt) ~= "number" or (issecretvalue and (issecretvalue(l) or issecretvalue(rt))) then
					return nil
				end
				return l * s, rt * s
			end
			-- A playing card's box: its words, the line beside them, its icon.
			local function CardEdges(id)
				for _, slot in pairs(ns.Cards.Spots()) do
					local cue = slot.current and slot.current.id == id and slot.frame and slot.frame.cue
					if cue then
						local left, right
						for _, part in ipairs({ cue.text, cue.sub, cue.icon }) do
							local l, rt = Edges(part)
							if l then left, right = math.min(left or l, l), math.max(right or rt, rt) end
						end
						return left, right, slot
					end
				end
			end
			local function Box(name, l, rt)
				return l and ("%s %.0f-%.0f"):format(name, l, rt) or (name .. " none")
			end
			local function Apart(al, ar, bl, br)
				return al and bl and (ar + 10 <= bl or br + 10 <= al) or false
			end
			local onEvent = UIErrorsFrame:GetScript("OnEvent")
			local text, kind = _G.ERR_OUT_OF_RANGE or "Out of range.", _G.LE_GAME_ERR_OUT_OF_RANGE
			local function Line()
				if kind and onEvent then onEvent(UIErrorsFrame, "UI_ERROR_MESSAGE", kind, text)
				else UIErrorsFrame:AddMessage(text, _G.RED_FONT_COLOR:GetRGB()) end
			end
			-- 1. Entering combat, then an error: side by side. (Held 4 s more
			-- than its look says, for the read and the shot: the user's holds
			-- under 1 s, gone by the shot in q9f75. Read first, shot after.)
			local combat = ns.CardSample("combatIn") or { name = "Combat" }
			combat.holdExtra = 4
			ns.Cards.Fire("combatIn", combat, true)
			r:Sleep(0.4)
			Line()
			r:Sleep(0.5)
			local cl, cr, cslot = CardEdges("combatIn")
			local el, er, eslot = CardEdges("error")
			r:Shot("Entering combat and an error side by side")
			r:Log(("combat then error: %s (%s), %s (%s); game's line shown %s; screen %.0f wide"):format(Box("combat", cl, cr),
				cslot and cslot.spot or "-", Box("error", el, er), eslot and eslot.spot or "-",
				tostring(kind and GameLineShown(text, kind)), screenW))
			-- (The row's own sums beside the game's boxes: where they differ, it's
			-- the sums that are off.)
			for _, pair in ipairs({ { "combat", cslot }, { "error", eslot } }) do
				local slot = pair[2]
				local sl, sr
				if slot then sl, sr = ns.CardSpan(slot.frame) end
				local cue, k = slot and slot.frame.cue, UIParent:GetEffectiveScale()
				r:Log(("%s: row's sum %s, moved %s (to %s), alpha %.2f, words \"%s\""):format(pair[1],
					sl and ("%.0f-%.0f"):format(sl * k, sr * k) or "none",
					cue and ("%.0f"):format((cue.shiftNow or 0) * k) or "-", cue and ("%.0f"):format((cue.shiftTo or 0) * k) or "-",
					cue and cue.over:GetAlpha() or -1, tostring(cue and cue.text:GetText())))
			end
			r:Verdict(cl and el and Apart(cl, cr, el, er), "Entering combat and the error both up, apart")
			r:Verdict(not (kind and GameLineShown(text, kind)), "the game's red line gone")
			r:Verdict(cl and el and cl < el, "Entering combat (first) on the left")
			r:Verdict(cl and el and math.abs((math.min(cl, el) + math.max(cr, er)) / 2 - screenW / 2) < screenW * 0.02,
				"the two spread round the middle")
			r:Verdict(cl and el and math.min(cl, el) >= 0 and math.max(cr, er) <= screenW, "both on the screen")
			-- 2. The error goes: Entering combat slides back to the middle.
			ns.Cards.Cut("error")
			r:Sleep(1.2)
			cl, cr = CardEdges("combatIn")
			r:Log("error gone: " .. Box("combat", cl, cr))
			r:Verdict(cl and math.abs((cl + cr) / 2 - screenW / 2) < screenW * 0.02 or not cl,
				"the error gone: Entering combat back in the middle (or over already)")
			ns.Cards.Cut("combatIn")
			r:Sleep(1.5)
			-- 3. No room: a name as long as the bar, then an error: left to the game.
			-- (Wider than the screen whatever its size: q9f75's 8 times fit the
			-- user's ultrawide, 2867 wide, beside the error.)
			ns.Cards.Fire("combatIn", { name = string.rep("Entering Combat ", 30), holdExtra = 2 }, true)
			r:Sleep(0.4)
			-- (Run q8312: an error went beside this. Every lane, its card, its
			-- sum and the words' own width, before and after the error.)
			local function Lanes(when)
				local parts = {}
				for spot, slot in pairs(ns.Cards.Spots()) do
					if slot.current and spot:find("^top_center") then
						local sl, sr = ns.CardSpan(slot.frame)
						local cue = slot.frame.cue
						parts[#parts + 1] = ("%s=%s (%d letters, sum %s, words %.0f, shown %s, alpha %.2f)"):format(spot,
							slot.current.id, #tostring(slot.current.name), sl and ("%.0f-%.0f"):format(sl, sr) or "none",
							cue and cue.text:GetStringWidth() or -1, tostring(cue and ns.Flag(cue.text:IsVisible())),
							cue and cue.over:GetAlpha() or -1)
					end
				end
				r:Log(when .. ": " .. (#parts > 0 and table.concat(parts, "; ") or "no cards") ..
					(" (screen %.0f)"):format(UIParent:GetWidth()))
			end
			Lanes("long name up")
			Line()
			r:Sleep(0.5)
			Lanes("after the error")
			r:Log(("long name then error: error card %s; game's line shown %s"):format(
				tostring(ns.Cards.Playing("error") ~= nil), tostring(kind and GameLineShown(text, kind))))
			r:Verdict(not ns.Cards.Playing("error") and (not kind or GameLineShown(text, kind)),
				"no room beside a long name: no error card, the game's red line stays")
			ns.Cards.Cut("combatIn")
			r:Sleep(1.5)
			-- 4. The Sleeping bag line (its Test) and a Rested card: side by side.
			if not (ns.SleepBagTest and ns.SleepBagState) then
				r:Log("no Sleeping bag line in this build (retail): its part skipped")
			else
				if ns.SleepBagTestRunning() then ns.SleepBagTest() r:Sleep(1) end
				ns.SleepBagTest()
				r:Sleep(1.5)
				local line = ns.SleepBagState().frame
				local ll, lr = Edges(line)
				r:Log(("Sleeping bag line alone: %s, alpha %.2f"):format(Box("line", ll, lr), line:GetAlpha()))
				ns.Cards.Fire("rested", ns.CardSample("rested"), true)
				r:Sleep(1.2)
				local state = ns.SleepBagState()
				ll, lr = Edges(line)
				local rl, rr, rslot = CardEdges("rested")
				r:Log(("with Rested: %s (shift %.0f, blocked %s, alpha %.2f), %s (%s)"):format(Box("line", ll, lr),
					state.shift or 0, tostring(state.blocked), line:GetAlpha(), Box("rested", rl, rr),
					rslot and rslot.spot or "-"))
				r:Verdict(state.inRow and not state.blocked and line:GetAlpha() > 0.5, "the Sleeping bag line still up, in the row")
				r:Verdict(ll and rl and Apart(ll, lr, rl, rr), "the Sleeping bag line and the Rested card apart")
				r:Verdict(ll and rl and ll < rl, "the line (first) on the left")
				r:Shot("Sleeping bag line and a Rested card side by side")
				ns.Cards.Cut("rested")
				r:Sleep(1.2)
				ll, lr = Edges(line)
				r:Log("Rested gone: " .. Box("line", ll, lr))
				r:Verdict(ll and math.abs((ll + lr) / 2 - screenW / 2) < screenW * 0.02,
					"Rested gone: the line back in the middle")
				if ns.SleepBagTestRunning() then ns.SleepBagTest() end
				r:Sleep(1)
			end
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		-- (A Mac's camera notch, 2026-12-11: a player's error card read "You ...
		-- now.", its middle under the camera. No Mac here: a stand-in notch,
		-- ns.notchFake, 240 wide in the top bar's middle, as tall as the bar;
		-- the switch ticked through its row on the Settings tab as a player
		-- would. Boxes off the game's own text regions, in screen pixels.)
		{ key = "notch", title = "in CineMode, a stand-in camera notch: Keep cards clear of the camera notch on its Settings tab; the error card under it, then beside it once ticked; Entering combat and an error both beside it", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn and ns.NotchRect) then
				return r:Skip("no letterbox, CineMode toggle or notch reading in this build")
			end
			local W, k = UIParent:GetWidth(), UIParent:GetEffectiveScale()
			ns.notchFake = { left = W / 2 - 120, right = W / 2 + 120, bottom = UIParent:GetHeight() * 0.3 }
			local notchL, notchR = ns.notchFake.left * k, ns.notchFake.right * k
			r:Set("cards", true)
			r:Set("cardErrorOn", true)
			r:Set("cardNotchClear", false)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			-- The row on the Settings tab (shown: a notch now), ticked by its click.
			ns.OpenOptions("Card General")
			r:Sleep(0.8)
			local flipped = ns.FlipSettingKey("cardNotchClear")
			r:Shot("Card Vision's Settings tab with Keep cards clear of the camera notch")
			r:Verdict(flipped and ns.db.cardNotchClear == true, "Keep cards clear of the camera notch shown on the Settings tab, ticked by its click")
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			for _, id in ipairs({ "error", "combatIn", "combatOut", "zone", "rested", "questProgress" }) do ns.Cards.Cut(id) end
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			local function Edges(region)
				if not (region and ns.Flag(region:IsVisible())) then return nil end
				local l, rt, s = region:GetLeft(), region:GetRight(), region:GetEffectiveScale()
				if type(l) ~= "number" or type(rt) ~= "number" or (issecretvalue and (issecretvalue(l) or issecretvalue(rt))) then
					return nil
				end
				return l * s, rt * s
			end
			local function CardEdges(id)
				for _, slot in pairs(ns.Cards.Spots()) do
					local cue = slot.current and slot.current.id == id and slot.frame and slot.frame.cue
					if cue then
						local left, right
						for _, part in ipairs({ cue.text, cue.sub, cue.icon }) do
							local l, rt = Edges(part)
							if l then left, right = math.min(left or l, l), math.max(right or rt, rt) end
						end
						return left, right, slot
					end
				end
			end
			local function Clear(l, rt) return l and (rt <= notchL or l >= notchR) or false end
			local function Box(name, l, rt)
				return l and ("%s %.0f-%.0f"):format(name, l, rt) or (name .. " none")
			end
			local onEvent = UIErrorsFrame:GetScript("OnEvent")
			local text, kind = _G.ERR_OUT_OF_RANGE or "Out of range.", _G.LE_GAME_ERR_OUT_OF_RANGE
			local function Line()
				if kind and onEvent then onEvent(UIErrorsFrame, "UI_ERROR_MESSAGE", kind, text)
				else UIErrorsFrame:AddMessage(text, _G.RED_FONT_COLOR:GetRGB()) end
			end
			r:Log(("stand-in notch %.0f-%.0f (screen pixels), screen %.0f wide"):format(notchL, notchR, W * k))
			-- 1. Switch off: the error under the notch (where it was for the player).
			r:Set("cardNotchClear", false)
			Line()
			r:Sleep(0.5)
			local el, er = CardEdges("error")
			r:Log("switch off: " .. Box("error", el, er))
			r:Verdict(el and not Clear(el, er), "switch off: the error card under the notch, as before")
			ns.Cards.Cut("error")
			r:Sleep(1.2)
			-- 2. Switch on: the error beside it.
			r:Set("cardNotchClear", true)
			Line()
			r:Sleep(0.5)
			el, er = CardEdges("error")
			r:Log("switch on: " .. Box("error", el, er))
			r:Shot("the error card beside the stand-in notch")
			r:Verdict(Clear(el, er), "switch on: the error card beside the notch")
			r:Verdict(el and el >= 0 and er <= W * k, "...on the screen")
			ns.Cards.Cut("error")
			r:Sleep(1.2)
			-- 3. Entering combat, then an error: both beside it, apart.
			local combat = ns.CardSample("combatIn") or { name = "Combat" }
			combat.holdExtra = 4
			ns.Cards.Fire("combatIn", combat, true)
			r:Sleep(0.4)
			Line()
			r:Sleep(0.5)
			local cl, cr = CardEdges("combatIn")
			el, er = CardEdges("error")
			r:Log(("combat then error: %s, %s"):format(Box("combat", cl, cr), Box("error", el, er)))
			r:Shot("Entering combat and an error beside the stand-in notch")
			r:Verdict(Clear(cl, cr) and Clear(el, er), "Entering combat and the error both beside the notch")
			r:Verdict(cl and el and (cr + 10 <= el or er + 10 <= cl), "...apart")
			for _, id in ipairs({ "error", "combatIn" }) do ns.Cards.Cut(id) end
			r:Sleep(1)
			ns.notchFake, ns.notchKept = nil, nil
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
	},
})
