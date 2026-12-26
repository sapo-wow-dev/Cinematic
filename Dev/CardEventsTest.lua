-- /cine debug cardevents: Card Vision's Events tab as the mockup the user
-- picked (2026-12-11, "Drop the preview"): the card type tiles in a group
-- per spot, a panel under them saying what its settings change, then one
-- list of the picked type's or spot's cards (no situation tabs, no
-- preview). Nothing to do: every step runs by itself.
--   1 layout  the page open: the groups in the mockup's rows (Top bar and
--             Screen center, then Lower third and Banner), every tile inside
--             its group and the view, the panel as wide as the groups, the
--             list under it, nothing over any, no off card; a screenshot
--   2 pick    each tile clicked: it's the type picked, the panel says "this
--             card type only" with its count, the list holds its cards only,
--             each row's situation after its name, clear of its chips; shots
--     spots   the Top bar's group clicked: the panel names its 4 types as
--             chips and its cards, the list holds them, Letterbox scale says
--             Mixed then moved to 70% for all four; Screen center's: Size;
--             Danger's tile: that type only; nothing over the panel's parts;
--             shots
--     which   Kill streak given its own Letterbox scale: the top bar's panel
--             counts it, Show which cuts the list to its row, Show all back;
--             a shot
--   5 find    a card of another type (Reputation): its row flashed picks its
--             type, the row in the list; /cine find cardReputationOn shows
--             the row in view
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
--             the middle, apart; the error gone, Entering combat staying put (2026-12-16);
--             the Sleeping bag line (its Test) and a Rested card side
--             by side; a long name with no room: the error left to the game;
--             shots
--  15 notch   no notch: the Settings tab's row shown greyed; CineMode on, a stand-in camera notch in the top bar's middle
--             (2026-12-11, a Mac player's error card under the camera): Keep
--             cards clear of the camera notch shown on the Settings tab and
--             ticked by its click; off, the error card under the notch; on,
--             beside it; Entering combat and an error both beside it, apart;
--             shots
--  linetake   a red error, then a quest's count (a player's fight,
--             2026-12-11): our card shows it, the game's yellow line gone,
--             the red one still up; two counts at once, a line with no
--             kind, the Error messages card the same; shots
--  bagalign CineMode on, a stand-in camera notch (a Mac player, 2026-12-11,
--             four fixes): the Sleeping bag's Style tab has only what its
--             line follows, its Left click saved, another card's tab whole;
--             the line at the top bar's left, beside the notch, at its
--             right; a finished objective on the left with Left picked, in
--             the middle with nothing picked; Victory's words beside the
--             notch in the Chapter style; shots
-- Settings put back after. Into CinematicDB.cardEventsTestLog. Dev copy only.
local _, ns = ...

local PAGE = "Card Vision"
local STREAK_OWN = "cardBarScale_streak" -- (Kill streak's own Letterbox scale: the which step)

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

-- (What the spots step changes: the top bar's types' Letterbox scale, the
-- screen center's Size. Put back at the end.)
local SPOT_KEYS = {}
local ALL_TYPES = { "danger", "respite", "ticker", "triumph", "milestone", "rare", "headline", "place", "victory", "death" }
for _, style in ipairs(ALL_TYPES) do
	SPOT_KEYS[#SPOT_KEYS + 1] = "cardLookBarScale_" .. style
	SPOT_KEYS[#SPOT_KEYS + 1] = "cardLookSize_" .. style
	SPOT_KEYS[#SPOT_KEYS + 1] = "cardLookFont_" .. style
end

-- The parts of the one screen clear (nothing over them) and in view.
local function PartsClear(r, parts)
	local panel, good, all = SettingsPanel or UIParent, 0, 0
	for name, part in pairs(parts) do
		all = all + 1
		local hits = part:IsVisible() and r:Overlaps(part, panel)
		if hits and #hits == 0 and InView(part, true) then good = good + 1
		else r:Log(("%s: shown %s, covers %s"):format(name, tostring(part:IsVisible()), hits and table.concat(hits, ", ") or "-")) end
	end
	return good == all, ("%d of %d parts shown, in view, nothing over them"):format(good, all)
end

-- The notchfit step: what a card's words should be beside a notch, worked out
-- from how wide they came out (run q0b3c guessed it from the stand-in's letters,
-- a quarter wider than the game's: 3 false FAILs). width, the notch's and
-- the screen's sides: screen pixels; the rest: UIParent's units, k its scale.
-- "full" (fits at its own size), "smaller", "stays" (too long at the
-- smallest size). Replayed offline on that run: Tools/offline/notchfitwant.lua.
function ns.CardTestNotchWant(width, size, full, middle, notchB, notchL, notchR, screen, high, k)
	local each = width / size -- (pixels wide for each unit of size)
	local edge, gap = 16 * k, math.max(24 * k, screen * 0.025)
	local room = math.max(notchL - gap - edge, screen - edge - notchR - gap)
	local best = room / each
	if best >= full - 0.5 then return "full" end
	local below = (middle - notchB) * 2
	if below > best and each * below <= screen - edge * 2 then best = below end
	return best >= high * 0.011 and "smaller" or "stays"
end

ns.TestKit.Define({
	name = "cardevents",
	key = "cardEventsTest",
	title = "Card Vision page",
	about = "the one-screen page: the list, the picked card's settings, the Quest progress and Error messages cards, " ..
		"nothing to do",
	gamepad = false,
	settings = { "cards", "cardPetAbilityOn", "cardPetAbilityYou", "cardPetAbilityPet", "cardQuestProgressOn", "cardErrorOn", "cardBarFallback_error", "visualEffects", "letterboxPage",
		"cardQuestDoneCenter", "loadVisions", "cardRestedOn", "cardPlace_rested", "cardBase_rested",
		"cardAlign_rested", "cardNotchClear", "cardSleepBagOn", "cardAlign_sleepBag", "cardAlign_questProgress", "cardBase_questProgress",
		"cardRevivedOn", "cardFelledOn", "cardOffsetY_revived", "cardOffsetY_felled",
		"cardLookAlign_ticker", "cardBattlegroundOn", "cardPlace_battleground", "cardAlign_battleground",
		"cardStyle_battleground", "styleGeneral", STREAK_OWN,
		"cardBarFallback_error", "outsideCineCards", unpack(SPOT_KEYS) },
	putBack = function()
		if ns.FakeNotch then ns.FakeNotch(nil) end -- (the notchfit step's)
		ns.notchFake, ns.notchKept = nil, nil -- (the notch step's stand-in notch)
		-- (Visions left out: no cards to put away. Run qfe27 errored here.)
		if not ns.Cards then return "Visions left out: no cards to put away" end
		ns.Cards.Cut("questProgress")
		ns.Cards.Cut("error")
		ns.Cards.Cut("battleground")
		if ns.SleepBagTestRunning and ns.SleepBagTestRunning() then ns.SleepBagTest() end
		return "Quest progress and Error messages cards put away"
	end,
	context = function()
		return ("cards %s, picked %s, scope %s"):format(tostring(ns.db.cards),
			tostring(ns.cardEventsPage and ns.cardEventsPage.Picked()), tostring(ns.cardEventsPage and ns.cardEventsPage.Scope()))
	end,
	steps = {
		-- (2026-12-21: one screen in place of the tabs; the tiles' steps went with them.)
		{ key = "screen", title = "the page open: the list on the left, the picked card on the right", run = function(r)
			r:Set("cards", true)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage: the page wasn't built") end
			page.Pick("combatIn")
			page.SetScope("one")
			page.Fine(false)
			r:Sleep(0.5)
			r:Verdict(ns.PageOffCardWanted(PAGE) == false, "no off card over the page")
			-- (The list by its scroll frame, not what it scrolls; the preview's own
			-- words cover it, so only its place is checked.)
			r:Verdict(PartsClear(r, { list = page.listScroll, one = page.one, all = page.all, look = page.look }))
			r:Verdict(page.preview:IsVisible() and InView(page.preview, true), "the preview shown, in view")
			local scroll = page.canvas.scroll or page.canvas
			local range = scroll.GetVerticalScrollRange and scroll:GetVerticalScrollRange()
			r:Verdict(range and range < 1, ("the page itself doesn't scroll (range %s)"):format(tostring(range)))
			r:Shot("Card Vision: Entering combat", { behind = SettingsPanel })
		end },
		{ key = "rowclicks", title = "every card in the list clicked: it's the one shown", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			local good, bad = 0, {}
			for _, row in ipairs(page.rows) do
				row:Click()
				r:Sleep(0.15)
				if page.Picked() == row.id then good = good + 1 else bad[#bad + 1] = tostring(row.id) end
				if row.id == "sleepBag" or row.id == "death" or row.id == "departure" then
					r:Shot("picked " .. row.id, { behind = SettingsPanel })
				end
			end
			r:Verdict(#bad == 0 and good > 20, ("%d of %d rows picked by their click%s"):format(good, #page.rows,
				#bad > 0 and (", not: " .. table.concat(bad, ", ")) or ""))
		end },
		{ key = "scopes", title = "All cards of a look: the others lit, a change for them all; back to one", run = function(r)
			r:Set("cards", true)
			for _, key in ipairs(SPOT_KEYS) do r:Set(key, "default") end
			r:Set(STREAK_OWN, nil)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			page.Pick("combatIn")
			page.all:Click()
			r:Sleep(0.4)
			local style = ns.CardBase("combatIn")
			r:Verdict(page.Scope() == "all", "the All cards button picks all")
			r:Shot("All cards of the look", { behind = SettingsPanel })
			-- (A font the list has: one it lacks left the Font box blank in the shots, run q1794.)
			page.FieldOf("cardFont").set("friz")
			r:Verdict(ns.GetDB()[ns.CardStyleKey("Font", style)] == "friz", "a change is the look's: " .. style)
			page.one:Click()
			r:Sleep(0.3)
			r:Verdict(page.Scope() == "one", "Only this card picks one again")
			page.Fine(true)
			r:Sleep(0.4)
			r:Shot("Fine-tune open", { behind = SettingsPanel })
			local room = page.bodyScroll:GetVerticalScrollRange() or 0
			page.bodyScroll:SetVerticalScroll(room / 2)
			r:Sleep(0.3)
			r:Shot("Fine-tune, its middle", { behind = SettingsPanel })
			page.bodyScroll:SetVerticalScroll(room)
			r:Sleep(0.3)
			r:Shot("the card's lower end", { behind = SettingsPanel })
			page.bodyScroll:SetVerticalScroll(0)
			page.Fine(false)
		end },
		-- (Run q1794: the sound rules were made for a wider page, their move,
		-- remove and play buttons past its edge. Every card's settings walked.)
		{ key = "fit", title = "every card's settings, Fine-tune open: nothing past the column's edge", run = function(r)
			r:Set("cards", true)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			local body = page.bodyScroll:GetScrollChild()
			local found, names, looked = {}, {}, 0
			local function Past(id, object, right, edge)
				local text = object.GetText and object:GetText()
				local name = ("%s %q"):format(object:GetObjectType(), tostring(text or object:GetName() or ""):sub(1, 40))
				if not found[name] then
					found[name] = true
					names[#names + 1] = ("%s on %s, %d past"):format(name, id, right - edge)
				end
			end
			local function Walk(id, frame, edge)
				if not frame:IsVisible() then return end
				local kind = frame:GetObjectType()
				if kind == "Button" or kind == "CheckButton" or kind == "Slider" or kind == "EditBox" or kind == "DropdownButton" then
					local right = frame:GetRight()
					looked = looked + 1
					if right and right > edge + 2 then Past(id, frame, right, edge) end
				end
				for _, region in ipairs({ frame:GetRegions() }) do
					if region:GetObjectType() == "FontString" and region:IsVisible() and (region:GetText() or "") ~= "" then
						local left, width = region:GetLeft(), region:GetWidth()
						local words = region.GetUnboundedStringWidth and region:GetUnboundedStringWidth()
						if left and width and words then
							looked = looked + 1
							local right = left + math.min(width, words)
							if right > edge + 2 then Past(id, region, right, edge) end
						end
					end
				end
				for _, child in ipairs({ frame:GetChildren() }) do Walk(id, child, edge) end
			end
			local ids = {}
			for _, row in ipairs(page.rows) do ids[#ids + 1] = row.id end
			for _, id in ipairs(ids) do
				page.Pick(id)
				page.Fine(true)
				r:Sleep(0.2)
				local edge = page.bodyScroll:GetRight()
				if edge then Walk(tostring(id), body, edge) end
			end
			for i = 1, #names, 4 do r:Log("past the edge: " .. table.concat(names, "; ", i, math.min(i + 3, #names))) end
			r:Verdict(#names == 0 and looked > 500,
				("%d parts over %d rows looked at, %d past the column's edge"):format(looked, #ids, #names))
			page.Pick("combatIn")
			page.Fine(false)
			r:Sleep(0.3)
			page.bodyScroll:SetVerticalScroll(page.bodyScroll:GetVerticalScrollRange() or 0)
			r:Sleep(0.3)
			r:Shot("Entering combat's sound rules", { behind = SettingsPanel })
			page.bodyScroll:SetVerticalScroll(0)
		end },
		{ key = "extras", title = "the All cards and Gains rows", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			for _, id in ipairs({ "all", "gains" }) do
				page.Pick(id)
				r:Sleep(0.4)
				r:Verdict(page.Picked() == id, id .. " picked")
				r:Shot("the " .. id .. " row", { behind = SettingsPanel })
			end
			page.Pick("combatIn")
		end },
		{ key = "findrow", title = "/cine find on a card picks it", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			page.Pick("combatIn")
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			r:Sleep(0.5)
			local said = ns.FindSetting("cardReputationOn")
			r:Sleep(3.2) -- (the search looks till the row stays put)
			local entry = ns.FindEntryOf("cardReputationOn")
			local tick = entry and entry.edges and entry.edges.top
			r:Log(("/cine find cardReputationOn: said %s, picked now %s, its switch shown %s"):format(tostring(said),
				tostring(page.Picked()), tostring(tick and tick:IsVisible())))
			r:Verdict(page.Picked() == "reputation" and tick and tick:IsVisible(), "/cine find picks the card")
			r:Shot("/cine find cardReputationOn", { behind = SettingsPanel })
		end },
		-- (2026-12-21: the search, the filter, a group's page and the pop-up pickers.)
		{ key = "search", title = "the list searched and filtered: by name, group and card type", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			page.Pick("combatIn")
			local function Shown()
				local n = 0
				for _, row in ipairs(page.rows) do
					if row:IsShown() and row.id ~= "all" then n = n + 1 end
				end
				return n
			end
			local every = Shown()
			page.Find("flight")
			r:Sleep(0.4)
			r:Verdict(Shown() == 2, ("typing flight: %d cards in the list (flight departure and arrival)"):format(Shown()))
			r:Verdict(page.search:IsVisible() and InView(page.search, true) and InView(page.filterButton, true),
				"the search box and the filter button shown, in view")
			r:Shot("search: flight", { behind = SettingsPanel })
			page.Find("progress")
			r:Sleep(0.3)
			r:Verdict(Shown() >= 8, ("typing a group's name (progress): %d cards"):format(Shown()))
			page.Find("danger")
			r:Sleep(0.3)
			r:Verdict(Shown() >= 4 and Shown() < every, ("typing a card type's name (danger): %d cards"):format(Shown()))
			page.Find("zzz")
			r:Sleep(0.3)
			r:Verdict(Shown() == 0, "no match: no card")
			r:Shot("search: nothing found", { behind = SettingsPanel })
			page.Find("")
			r:Sleep(0.3)
			r:Verdict(Shown() == every, ("cleared: every card back (%d)"):format(every))
			-- The filter button: a picker of the groups and the card types, a real click on a tile.
			page.filterButton:Click()
			r:Sleep(0.5)
			local picker = ns.CardPickerFrame()
			r:Verdict(picker and picker:IsShown() and ns.CardPickerOpen() ~= nil, "the filter button opens its picker")
			r:Verdict(picker and picker:GetLeft() >= 0 and picker:GetBottom() >= 0
				and picker:GetRight() <= UIParent:GetRight() and picker:GetTop() <= UIParent:GetTop(),
				"the picker is on the screen")
			r:Shot("the filter's picker", { behind = picker })
			local clicked
			for _, tile in ipairs(picker.tiles) do
				if tile:IsShown() and tile.value and tile.value[1] == "group" and tile.value[2] == "Combat" then
					tile:Click()
					clicked = true
					break
				end
			end
			r:Sleep(0.4)
			r:Verdict(clicked and ns.CardPickerOpen() == nil and Shown() == 8,
				("Combat clicked: the picker closes, %d cards in the list"):format(Shown()))
			r:Shot("filtered: Combat", { behind = SettingsPanel })
			page.Filter(nil)
			r:Sleep(0.3)
			r:Verdict(Shown() == every, "filter taken off: every card")
		end },
		{ key = "group", title = "a group's name clicked: its page, a change for every card in it, one switch for them all", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			page.Pick("combatIn")
			local db = ns.GetDB()
			-- (Every setting the step writes goes back after: each saved first.)
			page.PickGroup("Combat")
			local ids = page.Targets()
			for _, id in ipairs(ids) do
				r:Set(ns.CardKey("Place", id), db[ns.CardKey("Place", id)])
				r:Set(ns.CardKey("Style", id), db[ns.CardKey("Style", id)])
				r:Set(ns.CardKey("Size", id), db[ns.CardKey("Size", id)])
				r:Set(ns.CARD_BY_ID[id].on, db[ns.CARD_BY_ID[id].on])
			end
			page.Pick("combatIn")
			page.heads["Combat"]:Click()
			r:Sleep(0.5)
			r:Verdict(page.Group() == "Combat", "a click on Combat's name opens the group")
			r:Verdict(page.nextCard:IsVisible() and page.groupPill:IsVisible(), "its Next button and its switch shown")
			r:Verdict(#ids == 8, ("%d cards in the group (the Sleeping bag isn't one)"):format(#ids))
			local choosers = page.looks.card.grid.choosers
			local position = choosers["Position"]
			-- (Mixed only where the saved settings really differ: the spots as the cards draw them.)
			local spots, differ = {}, false
			for _, id in ipairs(ids) do
				local spot = ns.CardRaw(id, "Style") == "banner" and "banner" or ns.CardRaw(id, "Place")
				spots[#spots + 1] = spot
				if spot ~= spots[1] then differ = true end
			end
			if differ then
				r:Verdict(position.text:GetText() == ns.L["Mixed"], "Position says Mixed (the cards sit in different spots): " .. tostring(position.text:GetText()))
			else
				r:Log("every card of Combat is in one spot already: Mixed not checked")
			end
			r:Verdict(PartsClear(r, { position = position, color = choosers["Color"], animation = choosers["Animation"], look = page.look }))
			r:Shot("Combat's page", { behind = SettingsPanel })
			-- Next: the preview plays another card of the group.
			local first = page.Viewed()
			page.nextCard:Click()
			r:Sleep(0.6)
			r:Verdict(page.Viewed() ~= first, ("Next: the preview plays %s, not %s"):format(page.Viewed(), first))
			r:Shot("Combat's page: Next", { behind = SettingsPanel })
			-- Position, by a real click on a tile: every card moves.
			position:Click()
			r:Sleep(0.4)
			local picker = ns.CardPickerFrame()
			local tile
			for _, each in ipairs(picker.tiles) do
				if each:IsShown() and each.value == "screen" then tile = each end
			end
			r:Verdict(tile ~= nil, "the Position picker has the Screen center tile")
			if tile then
				tile:GetScript("OnEnter")(tile)
				r:Sleep(0.6)
				r:Verdict(next(page.Trial) ~= nil, "pointing at it: the preview shows it (nothing saved)")
				r:Shot("Combat: pointing at Screen center", { behind = SettingsPanel })
				tile:Click()
			end
			r:Sleep(0.5)
			local all = true
			for _, id in ipairs(ids) do
				if db[ns.CardKey("Place", id)] ~= "screen" or db[ns.CardKey("Style", id)] == "banner" then all = false end
			end
			r:Verdict(all and next(page.Trial) == nil, "clicked: every card of the group is at the screen center, nothing left pointed at")
			r:Verdict(position.text:GetText() == ns.L["Screen center"], "...and Position now says " .. tostring(position.text:GetText()))
			-- Size on the group: the number box writes every card's.
			page.FieldOf("cardSize").set(55)
			local sizes = true
			for _, id in ipairs(ids) do if db[ns.CardKey("Size", id)] ~= 55 then sizes = false end end
			r:Verdict(sizes, "a number changed on the group is every card's")
			-- The group's one switch.
			page.groupPill:Click()
			r:Sleep(0.3)
			local off = true
			for _, id in ipairs(ids) do if db[ns.CARD_BY_ID[id].on] then off = false end end
			r:Verdict(off, "its switch clicked: every card in the group off")
			r:Shot("Combat switched off", { behind = SettingsPanel })
			page.groupPill:Click()
			r:Sleep(0.3)
			local on = true
			for _, id in ipairs(ids) do if not db[ns.CARD_BY_ID[id].on] then on = false end end
			r:Verdict(on, "clicked again: every card back on")
			-- Fine-tune on a group, and each group opened.
			page.Fine(true)
			r:Sleep(0.4)
			r:Shot("Combat: Fine-tune", { behind = SettingsPanel })
			page.Fine(false)
			local opened = 0
			for _, name in ipairs({ "Bosses and rares", "Places and travel", "Your story", "Progress", "Player vs. player" }) do
				page.heads[name]:Click()
				r:Sleep(0.25)
				if page.Group() == name then opened = opened + 1 end
			end
			r:Verdict(opened == 5, ("%d of 5 other groups opened by a click on their name"):format(opened))
			r:Shot("Player vs. player's page", { behind = SettingsPanel })
			page.Pick("combatIn")
		end },
		{ key = "pickers", title = "Position, Color, Animation, Look and Style: one value, a click for the rest, pointing shows it", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			local db = ns.GetDB()
			for _, field in ipairs({ "Place", "Style", "Anim", "R", "G", "B" }) do
				r:Set(ns.CardKey(field, "combatIn"), db[ns.CardKey(field, "combatIn")])
			end
			r:Set("cardBase_combatIn", db["cardBase_combatIn"])
			page.Pick("combatIn")
			page.SetScope("one")
			page.Fine(true)
			r:Sleep(0.5)
			local choosers = page.looks.card.grid.choosers
			local function Tile(value)
				for _, each in ipairs(ns.CardPickerFrame().tiles) do
					if each:IsShown() and each.value == value then return each end
				end
			end
			-- Each row: its one value shown, a click opens the picker, a shot, pointing at a tile.
			for _, label in ipairs({ "Position", "Color", "Animation", "Style" }) do
				local button = choosers[label]
				r:Verdict(button and button:IsVisible() and InView(button, true), label .. "'s row shown, in view")
				if button then
					button:Click()
					r:Sleep(0.5)
					local picker = ns.CardPickerFrame()
					local spec = ns.CardPickerOpen()
					r:Verdict(spec ~= nil and picker:IsShown(), label .. ": the click opens its picker")
					r:Verdict(picker:GetLeft() >= 0 and picker:GetBottom() >= 0 and picker:GetRight() <= UIParent:GetRight()
						and picker:GetTop() <= UIParent:GetTop(), label .. "'s picker is on the screen")
					r:Shot(label .. "'s picker", { behind = picker })
					-- Animation: its tiles play (the word changes as the animation goes).
					if label == "Animation" then
						local seen, tile = {}, Tile("type")
						for _ = 1, 16 do
							if tile then seen[tile.word:GetText() or ""] = true end
							r:Sleep(0.1)
						end
						local n = 0
						for _ in pairs(seen) do n = n + 1 end
						r:Verdict(n >= 3, ("the Type tile types its word out (%d different texts in 1.6 s)"):format(n))
					end
					local tile = Tile(label == "Position" and "bottom" or label == "Animation" and "slam"
						or label == "Style" and "subtitle" or nil)
					-- (Run qd5b3 pointed at Red, the card's own color: the shot showed no change. Blue is tile 4.)
					if label == "Color" then tile = ns.CardPickerFrame().tiles[4] end
					if tile then
						tile:GetScript("OnEnter")(tile)
						r:Sleep(0.6)
						r:Verdict(next(page.Trial) ~= nil, label .. ": pointing at a tile puts it on the preview")
						if label == "Color" then
							r:Verdict((page.Trial.B or 0) > 0.9 and (page.Trial.R or 1) < 0.5,
								("Color: the trial is blue (r %s, b %s), not the card's red"):format(tostring(page.Trial.R), tostring(page.Trial.B)))
						end
						r:Shot(label .. ": pointing at one", { behind = SettingsPanel })
						tile:GetScript("OnLeave")(tile)
						r:Sleep(0.3)
						r:Verdict(next(page.Trial) == nil, label .. ": pointing away puts the preview back")
					end
					-- Esc closes it, nothing saved.
					picker:GetScript("OnKeyDown")(picker, "ESCAPE")
					r:Sleep(0.2)
					r:Verdict(ns.CardPickerOpen() == nil and next(page.Trial) == nil, label .. ": Esc closes it, nothing left shown")
				end
			end
			-- A click on a tile keeps it.
			choosers["Position"]:Click()
			r:Sleep(0.3)
			Tile("bottom"):Click()
			r:Sleep(0.3)
			r:Verdict(db[ns.CardKey("Place", "combatIn")] == "bottom", "Position: a click on Bottom bar saves it")
			choosers["Animation"]:Click()
			r:Sleep(0.3)
			Tile("slam"):Click()
			r:Sleep(0.3)
			r:Verdict(db[ns.CardKey("Anim", "combatIn")] == "slam", "Animation: a click on Slam saves it")
			choosers["Color"]:Click()
			r:Sleep(0.3)
			ns.CardPickerFrame().tiles[4]:Click()
			r:Sleep(0.3)
			r:Verdict(math.abs((db[ns.CardKey("B", "combatIn")] or 0) - 1) < 0.01, "Color: a click on Blue saves it")
			r:Verdict(choosers["Color"].text:GetText() == ns.L["Blue"], "...and the row says " .. tostring(choosers["Color"].text:GetText()))
			r:Shot("after the three picks", { behind = SettingsPanel })
			-- Look: the card types, a click on a tile outside the picker closes it.
			page.look:Click()
			r:Sleep(0.5)
			local spec = ns.CardPickerOpen()
			r:Verdict(spec ~= nil and #spec.columns[1].items >= 20, ("Look: its picker holds the card types (%d)"):format(spec and #spec.columns[1].items or 0))
			r:Shot("the Look picker", { behind = ns.CardPickerFrame() })
			local before = db["cardBase_combatIn"]
			local other
			for _, each in ipairs(ns.CardPickerFrame().tiles) do
				if each:IsShown() and each.value and each.value ~= "follow" and each.value ~= ns.CardBase("combatIn") then other = each break end
			end
			if other then other:Click() end
			r:Sleep(0.4)
			r:Verdict(other ~= nil and db["cardBase_combatIn"] == other.value and db["cardBase_combatIn"] ~= before,
				"Look: a click on another card type saves it as the card's start")
			page.Fine(false)
			page.Pick("combatIn")
		end },
		--[==[ (The tabs' page's steps, gone 2026-12-21.)
		{ key = "layout", title = "the tile groups, the panel and the list on the page", run = function(r)
			r:Set("cards", true)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage: the Events tab wasn't built") end
			if not page.panel then return r:Fail("no panel on the page (an old CardsPage.lua?)") end
			local panel = SettingsPanel or UIParent
			page.Pick("danger")
			ScrollTo(page.tiles[1]) -- (the page at its top, as it opens)
			r:Sleep(0.4)
			r:Verdict(ns.PageOffCardWanted(PAGE) == false, "no off card over the page")
			-- Every tile inside its group and the view, nothing over it.
			local shown, good = 0, 0
			for _, tile in ipairs(page.tiles) do
				if tile:IsVisible() then
					shown = shown + 1
					local group = tile:GetParent()
					local l, rt, t, b = tile:GetLeft(), tile:GetRight(), tile:GetTop(), tile:GetBottom()
					local gl, gr, gt, gb = group:GetLeft(), group:GetRight(), group:GetTop(), group:GetBottom()
					local inside = l and gl and l >= gl - 0.5 and rt <= gr + 0.5 and t <= gt + 0.5 and b >= gb - 0.5
					local hits = r:Overlaps(tile, panel)
					if inside and InView(tile) and #hits == 0 then good = good + 1
					else r:Log(("tile %s: inside its group %s, in view %s, covers %s"):format(tostring(tile.style),
						tostring(inside), tostring(InView(tile)), table.concat(hits, ", "))) end
				end
			end
			r:Verdict(shown >= 10 and good == shown, ("%d of %d tiles inside their group and the view, nothing over them"):format(good, shown))
			-- The groups in the mockup's rows.
			local g = page.spotGroups
			local function Top(key) return g[key] and g[key]:IsVisible() and g[key]:GetTop() end
			r:Log(("groups' tops: top bar %s, screen center %s, lower third %s, banner %s"):format(tostring(Top("top")),
				tostring(Top("screen")), tostring(Top("third")), tostring(Top("banner"))))
			r:Verdict(Top("top") and Top("screen") and math.abs(Top("top") - Top("screen")) < 1 and Top("third")
				and Top("third") < Top("top") - 10 and Top("banner") and math.abs(Top("third") - Top("banner")) < 1,
				"Top bar and Screen center side by side, Lower third and Banner under them")
			local groupsClear = 0
			for key, group in pairs(g) do
				if group:IsVisible() then
					local hits = r:Overlaps(group, panel)
					if #hits == 0 and InView(group) then groupsClear = groupsClear + 1
					else r:Log(("group %s covers %s, in view %s"):format(key, table.concat(hits, ", "), tostring(InView(group)))) end
				end
			end
			r:Verdict(groupsClear >= 4, groupsClear .. " groups in view, nothing over them")
			-- The panel under them, as wide; the list under it.
			local p = page.panel
			local hits = r:Overlaps(p, panel)
			if #hits > 0 then r:Log("the panel covers: " .. table.concat(hits, ", ")) end
			local tl, tr = g.top:GetLeft(), (g.screen:GetRight() or 0)
			r:Log(("panel %.0f to %.0f (groups %.0f to %.0f), %.0f tall; list top %.0f, panel bottom %.0f"):format(
				p:GetLeft() or 0, p:GetRight() or 0, tl or 0, tr, p:GetHeight(), page.list:GetTop() or 0, p:GetBottom() or 0))
			r:Verdict(#hits == 0 and InView(p) and math.abs((p:GetLeft() or 0) - (tl or -99)) < 1 and (p:GetRight() or 0) >= tr - 1,
				"the panel under the groups, as wide as them, nothing over it")
			r:Verdict(page.list:GetTop() and page.list:GetTop() <= (p:GetBottom() or 0) and InView(page.list),
				"the list under the panel, in view")
			-- (The user, 2026-12-11: no fill behind the panel, a thin edge only.)
			local fills = 0
			for _, region in ipairs({ p:GetRegions() }) do
				if region.GetDrawLayer and region:IsShown() and region:GetDrawLayer() == "BACKGROUND" then fills = fills + 1 end
			end
			r:Verdict(fills == 0, ("no fill behind the panel (%d background textures)"):format(fills))
			r:Shot("Card Vision Events tab", { behind = panel })
		end },
		{ key = "pick", title = "each card type picked: the panel says this type only, the list holds its cards", run = function(r)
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
					local n, wrong = ListRows(page, function(id) return ns.CardBase(id) == style end)
					local scope = page.parts.scope:GetText()
					local ok = page.Picked() == style and page.Spot() == nil and n == users and #wrong == 0
						and scope == ns.L["· changes this card type only (%d cards)"]:format(users)
					r:Log(("%s: picked %s, %d cards use it, %d rows shown%s; panel \"%s %s\""):format(style,
						tostring(page.Picked()), users, n, #wrong > 0 and (", not its: " .. table.concat(wrong, ", ")) or "",
						tostring(page.parts.title:GetText()), tostring(scope)))
					if ok then good = good + 1 end
					if style == "danger" or style == "ticker" then
						r:Shot("picked " .. style, { behind = SettingsPanel })
					end
				end
			end
			r:Verdict(tried > 0 and good == tried, ("%d of %d types: picked, the panel and the list right"):format(good, tried))
			-- Each shown row's situation after its name, clear of its chips.
			page.Pick("danger")
			r:Sleep(0.3)
			local rows, clear = 0, 0
			for i, row in ipairs(page.list.rows) do
				if row:IsVisible() then
					rows = rows + 1
					local suffix = row.suffix
					local text = suffix and suffix:GetText() or ""
					local right = suffix and suffix:GetLeft() and suffix:GetLeft() + suffix:GetStringWidth()
					local chipsLeft = row:GetLeft() and row:GetLeft() + 256
					if text:find(page.items[i].suffix or "?", 1, true) and right and chipsLeft and right <= chipsLeft then
						clear = clear + 1
					else
						r:Log(("%s: situation \"%s\", ends %s, chips from %s"):format(page.items[i].id, text, tostring(right),
							tostring(chipsLeft)))
					end
				end
			end
			r:Verdict(rows > 0 and clear == rows, ("%d of %d rows: their situation after the name, clear of the chips"):format(clear, rows))
		end },
		-- (2026-12-11: a group's click picks every type in it, the panel then
		-- changing them all; rebuilt for the mockup's panel and list.)
		{ key = "spots", title = "the top bar picked and changed at once; the screen center; back to one type",
			proven = "queue q234a, 2026-12-11: 14/14 (Letterbox scale, Size, Font in order and clear)", run = function(r)
			r:Set("cards", true)
			for _, key in ipairs(SPOT_KEYS) do r:Set(key, "default") end
			r:Set(STREAK_OWN, nil) -- (Kill streak following its type: the own line empty)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			if not page.panel then return r:Fail("no panel on the page (an old CardsPage.lua?)") end
			local panel = SettingsPanel or UIParent
			page.Pick("danger")
			ScrollTo(page.spotGroups.top)
			r:Sleep(0.4)
			r:Verdict(page.SpotOf("danger") == "top" and page.SpotOf("ticker") == "top" and page.SpotOf("place") == "third"
				and page.SpotOf("milestone") == "screen" and page.SpotOf("victory") == "banner", "each type in its spot")
			-- The top bar's group clicked.
			page.spotGroups.top:Click()
			r:Sleep(0.4)
			local parts = page.parts
			local TOP = { "danger", "respite", "ticker", "triumph" }
			local cards = CardsOf(TOP)
			local chips = {}
			for _, chip in ipairs(parts.chips) do
				if chip:IsVisible() then chips[#chips + 1] = chip.text:GetText() end
			end
			r:Log(("panel: \"%s %s\" chips %s"):format(tostring(parts.title:GetText()), tostring(parts.scope:GetText()),
				table.concat(chips, ", ")))
			r:Verdict(page.Spot() == "top" and parts.scope:GetText() == ns.L["· changes all %d types here (%d cards):"]:format(4, cards)
				and #chips == 4, "the top bar's group: the panel says all 4 types and their cards, the types as chips")
			local n, wrong = ListRows(page, function(id)
				local base = ns.CardBase(id)
				return base == "danger" or base == "respite" or base == "ticker" or base == "triumph"
			end)
			r:Log(("list: %d rows of %d cards%s"):format(n, cards, #wrong > 0 and (", others: " .. table.concat(wrong, ", ")) or ""))
			r:Verdict(n == cards and #wrong == 0, "the list holds the top bar's cards, no others")
			r:Verdict(parts.scale:IsVisible() and parts.size:IsVisible() and not parts.test:IsVisible() and parts.note:IsVisible(),
				"Letterbox scale and Size (used with no letterbox up), no Test or Edit, the note shown")
			r:Verdict(PanelClear(r, page, { "title", "scope", "sizeName", "scale", "barSizeName", "size", "fontName", "font", "note" }),
				"the panel's header, Letterbox scale, Size, Font and note clear and in view")
			r:Verdict(PanelOrder(r, page, { "sizeName", "barSizeName", "fontName" }),
				"the top bar's rows in order: Letterbox scale, then Size, then Font")
			local chipsClear = 0
			for _, chip in ipairs(parts.chips) do
				if chip:IsVisible() and InView(chip) and #r:Overlaps(chip, panel) == 0 then chipsClear = chipsClear + 1 end
			end
			r:Verdict(chipsClear == 4, chipsClear .. " of 4 type chips clear and in view")
			parts.scale:Refresh()
			local before = tostring(parts.scale.title:GetText())
			r:Shot("top bar picked", { behind = panel })
			parts.scale:SetValue(70)
			r:Sleep(0.3)
			local all = true
			for _, style in ipairs({ "danger", "respite", "ticker", "triumph" }) do
				local value = tonumber(ns.db[ns.CardStyleKey("BarScale", style)])
				if not (value and math.abs(value - 0.7) < 1e-6) then all = false end
			end
			local after = tostring(parts.scale.title:GetText())
			r:Log(("Letterbox scale: before %s, after %s; Milestone's %s"):format(before, after,
				tostring(ns.db[ns.CardStyleKey("BarScale", "milestone")])))
			r:Verdict(before:find(ns.L["Mixed"], 1, true) ~= nil, "as they come (Ticker 55%, Danger 62%): Mixed")
			r:Verdict(all and not after:find(ns.L["Mixed"], 1, true), "moved to 70%: every top bar type at 70%, no longer Mixed")
			-- The screen center: Size, not Letterbox scale.
			page.spotGroups.screen:Click()
			r:Sleep(0.4)
			r:Verdict(page.Spot() == "screen" and parts.size:IsVisible() and not parts.scale:IsVisible(),
				"the screen center's group: Size, no Letterbox scale")
			r:Shot("screen center picked", { behind = panel })
			-- A tile: back to that one type, the panel saying so.
			for _, tile in ipairs(page.tiles) do
				if tile.style == "danger" then tile:Click() end
			end
			r:Sleep(0.4)
			r:Log("Danger's panel: " .. tostring(parts.scope:GetText()))
			r:Verdict(page.Spot() == nil and parts.scope:GetText() ==
				ns.L["· changes this card type only (%d cards)"]:format(#ns.CardStyleUsers("danger"))
				and parts.test:IsVisible() and parts.edit:IsVisible() and not parts.note:IsVisible(),
				"Danger's tile: that type only, Test and Edit shown")
			r:Verdict(parts.scale:IsVisible() and parts.size:IsVisible()
				and parts.sizeName:GetText() == ns.L["Letterbox scale"] and parts.barSizeName:GetText() == ns.L["Size"],
				"Danger (a top bar type): Letterbox scale and Size both shown, named so")
			r:Verdict(PanelClear(r, page, { "title", "scope", "test", "edit", "line", "sizeName", "scale", "barSizeName", "size",
				"fontName", "font" }), "Danger's panel: its parts clear and in view")
			r:Verdict(PanelOrder(r, page, { "sizeName", "barSizeName", "fontName" }),
				"Danger's rows in order: Letterbox scale, then Size, then Font")
			r:Shot("Danger picked", { behind = panel })
		end },
		-- (2026-12-11, the mockup's "Show which": the list cut to the cards
		-- keeping their own.)
		-- (The user, 2026-12-11: "select all with a settings box for it? if
		-- anything just to change font".)
		{ key = "all", title = "All card types clicked: every type lit, Font alone, one font reaching all 10 types", run = function(r)
			r:Set("cards", true)
			for _, key in ipairs(SPOT_KEYS) do r:Set(key, "default") end
			r:Set(STREAK_OWN, nil)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			local allGroup = page.spotGroups.all
			if not allGroup or not page.SetAll then return r:Fail("no All card types group (an old CardsPage.lua?)") end
			local panel = SettingsPanel or UIParent
			page.Pick("danger")
			ScrollTo(allGroup)
			r:Sleep(0.3)
			r:Verdict(allGroup:IsVisible() and InView(allGroup) and #r:Overlaps(allGroup, panel) == 0,
				"the All card types group shown, in view, nothing over it")
			allGroup:Click()
			r:Sleep(0.4)
			local parts = page.parts
			local lit, shown = 0, 0
			for _, tile in ipairs(page.tiles) do
				if tile:IsVisible() then
					shown = shown + 1
					if tile.inSpot then lit = lit + 1 end
				end
			end
			local cards = CardsOf(ALL_TYPES)
			local n = ListRows(page, function() return true end)
			r:Log(("panel: \"%s %s\"; %d of %d tiles lit; list %d rows of %d cards"):format(tostring(parts.title:GetText()),
				tostring(parts.scope:GetText()), lit, shown, n, cards))
			r:Verdict(page.Spot() == "all" and lit == shown and shown == #ALL_TYPES, "every type picked, every tile lit")
			r:Verdict(n == cards, "the list holds every card")
			local chipsShown = 0
			for _, chip in ipairs(parts.chips) do if chip:IsVisible() then chipsShown = chipsShown + 1 end end
			r:Verdict(parts.font:IsVisible() and not parts.scale:IsVisible() and not parts.size:IsVisible()
				and not parts.sizeName:IsVisible() and chipsShown == 0 and not parts.test:IsVisible(),
				"Font alone: no size row, no chips, no Test")
			r:Verdict(PanelClear(r, page, { "title", "scope", "fontName", "font", "note" }),
				"the header, Font and the note clear and in view")
			r:Shot("All card types picked", { behind = panel })
			-- One font for all: every type's own Font key.
			local font = ns.CardStyleRaw("danger", "Font")
			local pickFont = "Friz Quadrata TT"
			page.SetAll("Font", pickFont)
			local db, missed = ns.GetDB(), {}
			for _, style in ipairs(ALL_TYPES) do
				if db[ns.CardStyleKey("Font", style)] ~= pickFont then missed[#missed + 1] = style end
			end
			r:Log(("font was %s; types not set: %s"):format(tostring(font), #missed > 0 and table.concat(missed, ", ") or "none"))
			r:Verdict(#missed == 0, "one font set reaches all " .. #ALL_TYPES .. " types")
			page.Pick("milestone")
			r:Sleep(0.2)
			r:Verdict(parts.size:IsVisible() and page.Spot() == nil, "a tile clicked after: one type again, its Size back")
		end },
		{ key = "which", title = "a card keeping its own Letterbox scale: counted, Show which lists it alone", run = function(r)
			r:Set("cards", true)
			r:Set(STREAK_OWN, 0.8)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			if not page.panel then return r:Fail("no panel on the page (an old CardsPage.lua?)") end
			-- (Set with the page already open: its rows' chips read again, as
			-- coming back from the Card Style tab, where a player sets it, does.
			-- Run q7d6c read them stale: "Ticker" alone.)
			ns.lowHealthKit.Refresh()
			page.PickSpot("top")
			ScrollTo(page.spotGroups.top)
			r:Sleep(0.4)
			local parts = page.parts
			local own = tostring(parts.own:GetText())
			r:Log(("own line \"%s\", link \"%s\""):format(own, tostring(parts.which.text:GetText())))
			r:Verdict(parts.own:IsVisible() and own:find(ns.L["%d keep their own %s"]:format(1, ns.L["Letterbox scale"]), 1, true)
				and parts.which:IsVisible(), "the panel counts Kill streak's own Letterbox scale, Show which beside it")
			r:Verdict(PanelClear(r, page, { "own", "which", "note" }), "the own line, Show which and the note clear and in view")
			parts.which:Click()
			r:Sleep(0.4)
			local n, wrong = ListRows(page, function(id) return id == "streak" end)
			r:Log(("Show which: %d rows%s, link now \"%s\""):format(n, #wrong > 0 and (" (" .. table.concat(wrong, ", ") .. ")") or "",
				tostring(parts.which.text:GetText())))
			r:Verdict(n == 1 and #wrong == 0 and parts.which.text:GetText() == ns.L["Show all"],
				"Show which: Kill streak's row alone, the link says Show all")
			local rowIndex
			for i, item in ipairs(page.items) do if item.id == "streak" then rowIndex = i end end
			local chipText = ""
			local row = rowIndex and page.list.rows[rowIndex]
			for _, chip in ipairs(row and row.chipList or {}) do chipText = chipText .. chip[1] .. "; " end
			r:Log("Kill streak's chips: " .. chipText)
			r:Verdict(chipText:find(ns.L["Own: %s"]:format(ns.L["Letterbox scale"]), 1, true) ~= nil,
				"its row's chip says Own: Letterbox scale")
			r:Shot("Show which: Kill streak", { behind = SettingsPanel })
			parts.which:Click()
			r:Sleep(0.3)
			n = ListRows(page)
			r:Verdict(n == CardsOf({ "danger", "respite", "ticker", "triumph" }) and parts.which.text:GetText() == ns.L["Show which"],
				"Show all: every top bar card again")
			r:Set(STREAK_OWN, nil)
		end },
		-- (The user, 2026-12-11: a blue box under the row's arrow on hover, the
		-- game's round glow wider than the arrow. Now the arrow brightens.)
		{ key = "arrowhover", title = "a row's type arrow hovered: the arrow brightens, no blue box", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			page.Pick("danger")
			r:Sleep(0.3)
			local arrow = page.list.rows[1] and page.list.rows[1].menuArrow
			if not arrow then return r:Fail("no type arrow on the first row") end
			local normal, glow = arrow:GetNormalTexture(), arrow:GetHighlightTexture()
			local nt, gt = normal and normal:GetTexture(), glow and glow:GetTexture()
			r:Log(("arrow's texture %s, its hover texture %s (blend %s, alpha %.2f)"):format(tostring(nt), tostring(gt),
				tostring(glow and glow:GetBlendMode()), glow and glow:GetAlpha() or -1))
			r:Verdict(nt ~= nil and gt == nt and glow:GetBlendMode() == "ADD",
				"the hover texture is the arrow itself, added over it")
			ScrollTo(arrow)
			arrow:LockHighlight() -- (hovered, as the mouse over it shows it)
			r:Sleep(0.3)
			r:Shot("type arrow hovered", { behind = SettingsPanel })
			arrow:UnlockHighlight()
		end },
		-- (The user, 2026-12-11: "can we make this dropdown better? group by
		-- sections". The row's type menu: each spot's name over its types.)
		{ key = "typemenu", title = "a row's type menu opened: the types under Top bar, Screen center, Lower third, Banner", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			if not page.StyleChoices then return r:Fail("no page.StyleChoices (an old CardsPage.lua?)") end
			page.Pick("danger")
			r:Sleep(0.3)
			local row = page.list.rows[1]
			local arrow = row and row.menuArrow
			if not arrow then return r:Fail("no type arrow on the first row") end
			ScrollTo(arrow)
			r:Sleep(0.3)
			-- (What the menu builds, caught on the way: the headings and radios
			-- in order, and the menu frame the game hands back.)
			local built, menu = {}, nil
			local wasMenu, wasTitle = ns.ContextMenu, ns.MenuTitle
			ns.MenuTitle = function(root, text, ...)
				built[#built + 1] = "# " .. tostring(text)
				return wasTitle(root, text, ...)
			end
			ns.ContextMenu = function(owner, generator)
				menu = wasMenu(owner, function(o, root, ...)
					local radio = root.CreateRadio
					root.CreateRadio = function(self, text, ...)
						built[#built + 1] = tostring(text)
						return radio(self, text, ...)
					end
					generator(o, root, ...)
					root.CreateRadio = radio -- (back as it was)
				end)
				return menu
			end
			local ok, err = pcall(arrow.Click, arrow)
			ns.ContextMenu, ns.MenuTitle = wasMenu, wasTitle
			if not ok then return r:Fail("the arrow's click errored: " .. tostring(err)) end
			r:Sleep(0.4)
			r:Log("menu rows: " .. table.concat(built, " | "))
			-- (The first row may follow another card: "Follows ..." first, one row more.)
			local follows = built[1] and built[1]:find(ns.L["Follows %s"]:format(""), 1, true) == 1
			local want = #page.StyleChoices("danger") + (follows and 1 or 0)
			local headings = 0
			for _, text in ipairs(built) do if text:sub(1, 2) == "# " then headings = headings + 1 end end
			local first = built[follows and 2 or 1] or ""
			r:Verdict(headings >= 4 and first:sub(1, 2) == "# ", headings .. " spot headings, the types opening with one")
			r:Verdict(#built == want, ("%d menu rows, the page's list has %d"):format(#built, want))
			r:Verdict(menu ~= nil and menu.IsShown and menu:IsShown(), "the menu is open on screen")
			r:Shot("a row's type menu, grouped by spot", { behind = SettingsPanel })
			if menu and menu.Close then menu:Close()
			elseif _G.Menu and _G.Menu.GetManager then _G.Menu.GetManager():CloseMenus() end
		end },
		-- (2026-12-11: no tabs; a card of another type found picks its type.)
		{ key = "find", title = "a card of another type found: its type picked, its row shown", run = function(r)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			if not page.panel then return r:Fail("no panel on the page (an old CardsPage.lua?)") end
			local base = ns.CardBase("reputation")
			page.Pick(base == "danger" and "ticker" or "danger")
			r:Sleep(0.3)
			ns.CardEventFlash("reputation")
			r:Sleep(0.8)
			r:Log(("Reputation's type %s; picked now %s, spot %s, its row shown %s"):format(tostring(base),
				tostring(page.Picked()), tostring(page.Spot()), tostring(page.Shown("reputation"))))
			r:Verdict(page.Picked() == base and page.Spot() == nil and page.Shown("reputation"),
				"its row's flash picked its type, the row in the list")
			page.Pick(base == "danger" and "ticker" or "danger")
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			r:Sleep(0.5)
			local said = ns.FindSetting("cardReputationOn")
			r:Sleep(3.2) -- (the search looks till the row stays put)
			local entry = ns.FindEntryOf("cardReputationOn")
			local tick = entry and entry.edges and entry.edges.top
			r:Log(("/cine find cardReputationOn: said %s, picked now %s, tick shown %s"):format(tostring(said),
				tostring(page.Picked()), tostring(tick and tick:IsVisible())))
			r:Verdict(page.Picked() == base and tick and tick:IsVisible() and InView(tick, true), "/cine find picks its type and shows its row")
			r:Shot("/cine find cardReputationOn", { behind = SettingsPanel })
		end },
		]==]
		-- (2026-12-26, a player: a card for a pet's new ability. The game's lines given to its own reader; the
		-- hunter's lookup is offline, petabilitycard.lua.)
		{ key = "petability", title = "Pet ability: its two ticks clicked, the game's line as a card in CineMode", handsOff = true, run = function(r)
			r:Require(ns.isForever, "Forever: retail has no Pet ability card")
			r:Require(ns.Cards ~= nil and ns.PetAbilityLine ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			r:Set("cards", true)
			r:Set("cardPetAbilityOn", true)
			r:Set("cardPetAbilityYou", true)
			r:Set("cardPetAbilityPet", true)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			r:Verdict(ns.PageOffCardWanted(PAGE) == false, "no off card over the page")
			page.Pick("petAbility")
			page.SetScope("one")
			page.Fine(false)
			r:Sleep(0.6)
			r:Verdict(page.Picked() == "petAbility", "Pet ability picked in the list")
			r:Verdict(PartsClear(r, { one = page.one, all = page.all, look = page.look }))
			-- (Run q41da: no card's Options showed. Now this one's and three others', each in view and clear.)
			for _, id in ipairs({ "zone", "duel", "boatDeparture", "petAbility" }) do
				page.Pick(id)
				r:Sleep(0.4)
				page.bodyScroll:SetVerticalScroll(page.bodyScroll:GetVerticalScrollRange() or 0)
				r:Sleep(0.3)
				local box = page.optionsBox
				r:Verdict(box:IsVisible() and box:GetHeight() > 40 and page.soundsBox:GetTop() < box:GetBottom() + 0.5,
					("%s: its Options shown (%s tall), Sounds under them"):format(id, ns.TestSteps.Show(box:GetHeight())))
				local clash = {}
				for _, line in ipairs(ns.TestSteps.Collisions(page.options)) do
					if line:find("overlap", 1, true) or line:find("cut short", 1, true) then clash[#clash + 1] = line end
				end
				r:Verdict(#clash == 0, id .. ": nothing over or cut in its Options" .. (#clash > 0 and ": " .. table.concat(clash, "; ") or ""))
				if id == "zone" then -- (its value ran past the card, run q17b6)
					local entry = ns.FindEntryOf("storyZoneGap")
					local slider = entry and entry.edges and entry.edges.bottom
					local right = slider and slider.title and slider.title:GetRight()
					r:Verdict(right ~= nil and right <= box:GetRight() - 2, ("Not again within: its value inside the card (%s of %s)"):format(
						ns.TestSteps.Show(right), ns.TestSteps.Show(box:GetRight())))
				end
				if id ~= "petAbility" then r:Shot(id .. "'s Options", { behind = SettingsPanel }) end
			end
			local ticks = {}
			for _, key in ipairs({ "cardPetAbilityYou", "cardPetAbilityPet" }) do
				local entry = ns.FindEntryOf(key)
				local tick = entry and entry.edges and entry.edges.top
				ticks[key] = tick
				if tick and page.bodyScroll and not InView(tick, true) then
					page.bodyScroll:SetVerticalScroll(page.bodyScroll:GetVerticalScrollRange() or 0)
					r:Sleep(0.3)
				end
				r:Verdict(tick ~= nil and tick:IsVisible() and InView(tick, true), key .. ": its tick shown, in view")
				if tick and tick.Click then
					tick:Click()
					local off = ns.GetDB()[key]
					tick:Click()
					r:Verdict(off == false and ns.GetDB()[key] == true, key .. ": a click turns it off, another on")
				else
					r:Fail(key .. ": no tick to click")
				end
			end
			if ticks.cardPetAbilityYou and ticks.cardPetAbilityPet then
				r:Verdict(PartsClear(r, { you = ticks.cardPetAbilityYou, pet = ticks.cardPetAbilityPet }))
			end
			r:Shot("Card Vision: Pet ability", { behind = SettingsPanel })
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			for _, id in ipairs({ "rested", "zone", "subzone", "discover", "error", "questProgress", "petAbility" }) do ns.Cards.Cut(id) end
			local _, class = UnitClass("player")
			r:Verdict(ns.PetAbilityHearing() == (class == "WARLOCK" or class == "HUNTER"),
				("listening %s on a %s"):format(tostring(ns.PetAbilityHearing()), tostring(class)))
			if not ns.TestSteps.Cine(r, true, { keep = "cine" }) then return end
			-- The card up: its name, whose line, whether in a bar, its icon's texture.
			local function Up()
				for _, slot in pairs(ns.Cards.Spots()) do
					local cue = slot.current and slot.current.id == "petAbility" and slot.frame and slot.frame.cue
					if cue then
						return cue.text:GetText(), ns.Flag(cue.sub:IsShown()) and cue.sub:GetText() or nil,
							cue.barSide, ns.Flag(cue.icon:IsShown()) and cue.icon:GetTexture() or nil, cue.icon:GetLeft()
					end
				end
			end
			local function See(label, name, whose)
				r:Sleep(1)
				local text, sub, bar, icon, left = Up()
				r:Log(("%s: \"%s\", beside \"%s\", bar %s, icon %s"):format(label, tostring(text), tostring(sub),
					tostring(bar), tostring(icon)))
				r:Verdict(text == name and (whose == nil or sub == whose), label .. ": the ability and whose it is")
				r:Verdict(icon ~= nil and left ~= nil and left >= 0, ("%s: an icon beside it, all on the screen (left edge %s)"):format(label,
					ns.TestSteps.Show(left)))
				r:Shot(label, { behind = _G.CinematicCard })
				ns.Cards.Cut("petAbility")
				r:Sleep(1.2)
			end
			ns.PetAbilityLine(_G.ERR_PET_LEARN_SPELL_S:format("Fire Shield (Rank 1)"))
			See("your pet learned one", "Fire Shield (Rank 1)")
			local both = ns.CardSequences.petAbility()
			ns.Cards.Fire("petAbility", both[2], true)
			See("you learned one (the Test's)", both[2].name, ns.L["You learned"])
			r:Set("cardPetAbilityPet", false)
			ns.PetAbilityLine(_G.ERR_PET_LEARN_SPELL_S:format("Fire Shield (Rank 1)"))
			r:Sleep(1)
			r:Verdict(Up() == nil, "Your pet learns one off: no card")
			ns.TestSteps.Cine(r, false)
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
			-- (Hide all error text outside CineMode ticked, the Error Messages page's:
			-- the game's line hidden by us and no card for it, letterbox up, CineMode
			-- off. Quality of Life's box till 2026-12-11. Fix card
			-- Tools/audits/2026-12-09-error-card-hidden.md; ledger
			-- Tools/tests/card-events-tab.md.)
			for _, key in ipairs({ "handleFrames", "showInInterface", "handleErrors", "errorsOutsideInCombat",
				"errorsOutsideOutOfCombat", "errorsHideOutside" }) do r:Set(key, true) end
			local since = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function() return ns.errorsHiddenByUs or GetTime() - since > 3 end })
			r:Log(("hide box ticked: hidden by us %s, the game's error frame's alpha %.2f"):format(
				tostring(ns.errorsHiddenByUs), UIErrorsFrame:GetAlpha()))
			if not ns.errorsHiddenByUs then
				r:Fail("the hide box didn't hide the game's red lines within 3 s: no card check")
			else
				text, kind = Red("LE_GAME_ERR_ABILITY_COOLDOWN", _G.ERR_ABILITY_COOLDOWN)
				r:Sleep(0.6)
				card = Say("hide box ticked", text, kind)
				r:Verdict(not (card and card.id == "error") and UIErrorsFrame:GetAlpha() == 0,
					"error text hidden: no Error messages card, the game's red lines still hidden")
			end
			r:Set("errorsHideOutside", false)
			since = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function() return not ns.errorsHiddenByUs or GetTime() - since > 3 end })
			ns.Cards.Cut("error")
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
		{ key = "errornobar", title = "in CineMode, the letterbox off: the red error's words alone at the top, no bar", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then
				return r:Skip("no letterbox or CineMode toggle in this build")
			end
			r:Set("cards", true)
			r:Set("cardErrorOn", true)
			r:Set("cardBarFallback_error", "words") -- (a new install's; yours is saved as Don't show)
			r:Set("outsideCineCards", false) -- (a new install's: Card Vision in CineMode)
			r:Set("visualEffects", true)
			local text = _G.ERR_ABILITY_COOLDOWN or "Ability is not ready yet."
			local function Red() UIErrorsFrame:AddMessage(text, _G.RED_FONT_COLOR:GetRGB()) end
			-- (No message kind here: the game's line found by its words.)
			local function LineUp()
				for _, region in ipairs({ UIErrorsFrame:GetRegions() }) do
					if region.GetText and region:GetText() == text and ns.Flag(region:IsShown()) then return true end
				end
				return false
			end
			-- (Where the card's words are, as shares of the screen's height; nil: unreadable.)
			local function Draw(label, up)
				for _, id in ipairs({ "error", "questProgress", "levelUp", "zone", "subzone", "discover" }) do ns.Cards.Cut(id) end
				r:Set("letterboxPage", up)
				local t = GetTime()
				r:WaitFor(nil, { check = function() return (ns.LetterboxUp() and true or false) == up and GetTime() - t > 3 or GetTime() - t > 8 end })
				UIErrorsFrame:Clear()
				Red()
				-- (Read at once: a real game error right after takes the card, the
				-- newest wins, and run q49c3 read "There is nothing to attack." as a FAIL.)
				local now = ns.Cards.Playing("error")
				local took = now ~= nil and now.name == text and not LineUp()
				r:Sleep(0.6)
				local card = ns.Cards.Playing("error")
				local slot = card and ns.Cards.Spots()[card.spot]
				local cue = slot and slot.frame and slot.frame.cue
				local y = cue and ns.TestSteps.Num(cue.text:GetTop())
				local height = y and ns.TestSteps.Num(UIParent:GetTop())
				local share = height and y * cue.text:GetEffectiveScale() / (height * UIParent:GetEffectiveScale())
				r:Log(("%s: CineMode %s, letterbox up %s, card %s, spot %s, words' top %s of the screen, own bar %s, bars shown %s, game's line shown %s")
					:format(label, tostring(ns.IsCineModeOn()), tostring(ns.LetterboxUp()), tostring(card and card.name),
						tostring(card and card.spot), share and ("%.3f"):format(share) or "unreadable",
						tostring(cue and cue.ownBar), tostring(cue and cue.bars:IsShown()), tostring(LineUp())))
				return card, cue, share, took
			end
			-- Out of CineMode first: Card Vision is CineMode's there, so the game's line.
			local card = Draw("out of CineMode", false)
			r:Verdict(not card and LineUp(), "out of CineMode: no card, the game's red line stays")
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local c, cue, bare, took = Draw("CineMode, letterbox off", false)
			r:Verdict(ns.IsCineModeOn() and not ns.LetterboxUp(), "CineMode on, no letterbox")
			r:Verdict(c and took, "the card took the words, the game's red line gone")
			r:Verdict(cue and cue.ownBar == false and not cue.bars:IsShown(), "no bar drawn")
			r:Verdict(bare and bare > 0.85, "the words at the top of the screen")
			r:Shot("letterbox off: the words alone, no bar")
			local c2, _, barred = Draw("CineMode, letterbox up", true)
			r:Verdict(c2 and bare and barred and math.abs(bare - barred) < 0.03, "the same spot as in the letterbox")
			r:Shot("letterbox on: the card in the bar, for the same spot")
			ns.Cards.Cut("error")
		end },
		{ key = "errorcine", title = "in CineMode: \"You cannot attack that target.\" three times as the Error messages card", handsOff = true, run = function(r)
			-- (Card Vision is Visions': left out (Load Visions unticked), no cards. Run qfe27.)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then
				return r:Skip("no letterbox or CineMode toggle in this build")
			end
			r:Set("cards", true)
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
		-- (2026-12-23, the user: VITALITY RESTORED starts higher, Move up 15% by Cards.lua's
		-- DEFAULTS.cardOffsetY_revived; Felled, on the same Victory style, stays in the middle.
		-- Each card's words' middle read off the game's own text, as it shows: the new default
		-- puts Revived above the middle, a Move up of 0 puts it back, Felled never moves.)
		{ key = "revivedhigher", title = "in CineMode: VITALITY RESTORED starts above the middle with the new default, at the middle with Move up 0, ENEMY FELLED in the middle", proven = "queue qd8fa, 2026-12-23 (Forever): 6/6", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then
				return r:Skip("no letterbox or CineMode toggle in this build")
			end
			r:Set("cards", true)
			r:Set("cardRevivedOn", true)
			r:Set("cardFelledOn", true)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			r:Set("cardOffsetY_felled", "default")
			for _, id in ipairs({ "revived", "felled", "zone", "error", "questProgress" }) do ns.Cards.Cut(id) end
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			local function Middle(id, card)
				ns.Cards.Fire(id, card, true)
				r:Sleep(1.8)
				local cue
				for _, slot in pairs(ns.Cards.Spots()) do
					if slot.current and slot.current.id == id and slot.frame then cue = slot.frame.cue end
				end
				local top, bottom = cue and cue.text:GetTop(), cue and cue.text:GetBottom()
				top, bottom = ns.TestSteps.Num(top), ns.TestSteps.Num(bottom)
				local high = ns.TestSteps.Num(UIParent:GetTop())
				local at = top and bottom and high and high > 0 and ((top + bottom) / 2) / high
				r:Log(("%s: card up %s, middle at %s of the screen's height from the bottom"):format(id,
					tostring(cue ~= nil), at and ("%.3f"):format(at) or "?"))
				r:Shot("revivedhigher: " .. id, { behind = _G.CinematicCard })
				ns.Cards.Cut(id)
				r:Sleep(1.2)
				return at
			end
			r:Set("cardOffsetY_revived", ns.DEFAULTS.cardOffsetY_revived)
			local higher = Middle("revived", { name = (ns.SoulsWords("revived")) })
			r:Set("cardOffsetY_revived", 0)
			local middle = Middle("revived", { name = (ns.SoulsWords("revived")) })
			local felled = Middle("felled", { name = (ns.SoulsWords("felled", "Mor'Ladim")) })
			r:Verdict(higher ~= nil and middle ~= nil and felled ~= nil, "all three cards came up, their words readable")
			if higher and middle and felled then
				r:Verdict(higher - middle > 0.12 and higher - middle < 0.18, ("new default: %.3f above Move up 0 (wants about 0.15)"):format(higher - middle))
				r:Verdict(math.abs(middle - felled) < 0.02, ("Move up 0 and ENEMY FELLED level (%.3f apart)"):format(math.abs(middle - felled)))
				r:Verdict(higher > felled + 0.1, "VITALITY RESTORED over ENEMY FELLED by default")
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
			r:Set("cardErrorOn", true)
			r:Set("cardRestedOn", true)
			r:Set("cardPlace_rested", "top")
			r:Set("cardAlign_rested", "center")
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
			-- 2. The error goes: Entering combat stays where it started (the
			-- user, 2026-12-16: cards shifted around as one faded out). Its
			-- box read before the cut, during the fade and after it's gone.
			local bl, br = CardEdges("combatIn")
			ns.Cards.Cut("error")
			r:Sleep(0.15)
			local fl, fr = CardEdges("combatIn")
			r:Sleep(1.1)
			cl, cr = CardEdges("combatIn")
			r:Shot("the error gone: Entering combat where it was")
			r:Log(("error gone: %s, before the cut %s, mid-fade %s; the error's lane %s"):format(Box("combat", cl, cr),
				Box("combat", bl, br), Box("combat", fl, fr), tostring(select(3, CardEdges("error")) and "still up" or "gone")))
			r:Verdict(bl and cl and math.abs(cl - bl) < 2 and math.abs(cr - br) < 2,
				"the error gone: Entering combat stays where it was, not slid to the middle")
			r:Verdict(not (fl and bl) or math.abs(fl - bl) < 2, "...and did not move while the error faded")
			r:Verdict(bl and math.abs((bl + br) / 2 - screenW / 2) > 5, "...off the middle (it started beside the error)")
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
				r:Set("cardAlign_sleepBag", "center") -- (as it comes: this step's checks are the middle's)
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
			r:Set("cards", true)
			r:Set("cardErrorOn", true)
			r:Set("cardNotchClear", false)
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			-- No notch (this PC): the row shown, greyed, its click doing nothing
			-- (the user, 2026-12-11: "show the setting even without a notch but
			-- make it look disabled").
			ns.notchFake, ns.notchKept = nil, nil
			local realNotch = ns.NotchPresent()
			ns.OpenOptions("Card General")
			r:Sleep(0.8)
			if realNotch then
				r:Log("this screen has a real notch: the greyed row can't be shown here")
			else
				local clicked = ns.FlipSettingKey("cardNotchClear")
				r:Shot("Card Vision's Settings tab, no notch: Keep cards clear of the camera notch greyed")
				r:Verdict(not clicked and ns.db.cardNotchClear == false,
					"no notch: Keep cards clear of the camera notch shown greyed, its click does nothing")
			end
			-- A stand-in notch: the row comes alive, ticked by its click.
			ns.notchFake = { left = W / 2 - 120, right = W / 2 + 120, bottom = UIParent:GetHeight() * 0.3 }
			local notchL, notchR = ns.notchFake.left * k, ns.notchFake.right * k
			ns.RefreshOptions()
			r:Sleep(0.3)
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
		-- (Cards too wide for either side of the notch: smaller, just enough to
		-- clear it, 2026-12-12. Card Tools/audits/2026-12-12-notch-long-cards.md,
		-- offline notchfitmatrix.lua: what's asked here is the game's own font
		-- widths. The dev copy's fake MacBook Pro notch, FakeNotch.lua; the words'
		-- places off the game's own text, in screen pixels.)
		{ key = "notchfit", title = "in CineMode, a fake MacBook Pro notch: a long message's card smaller, clear of it, in a 5% and an 8% letterbox; too long a one stays full size", proven = "queue qee95, 2026-12-12 (Forever): 21/21, shots match", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn and ns.FakeNotch) then
				return r:Skip("no letterbox, CineMode toggle or fake notch in this build")
			end
			for _, key in ipairs({ "cards", "styleGeneral", "visualEffects", "letterbox", "letterboxPage", "letterboxLinked",
				"cardNotchClear", "cardBattlegroundOn" }) do
				r:Set(key, true)
			end
			r:Set("letterboxSizeBy", "height")
			r:Set("letterboxSize", 0.05)
			r:Set("cardPlace_battleground", "top")
			r:Set("cardAlign_battleground", "center")
			r:Set("cardAnim_battleground", "fade")
			r:Set("cardBarScale_battleground", 0.62)
			for _, id in ipairs({ "error", "combatIn", "combatOut", "zone", "subzone", "rested", "questProgress", "battleground" }) do
				ns.Cards.Cut(id)
			end
			if ns.notchFake then ns.FakeNotch(nil) end
			ns.FakeNotch("pro16")
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			local k, screen = UIParent:GetEffectiveScale(), UIParent:GetWidth() * UIParent:GetEffectiveScale()
			local high = UIParent:GetHeight()
			local notchL, notchR = ns.notchFake.left * k, ns.notchFake.right * k
			local notchB = ns.notchFake.bottom
			r:Log(("fake notch %.0f-%.0f, screen %.0f wide (screen pixels)"):format(notchL, notchR, screen))
			local LONG = "You can't do that while you are moving around right now"
			for _, case in ipairs({
				{ 0.05, "title", "Not enough rage to do that" },
				{ 0.05, "title", LONG },
				{ 0.05, "chapter", LONG },
				{ 0.08, "title", LONG },
				{ 0.08, "title", ("Victory "):rep(16) },
				{ 0.05, "title", ("Victory "):rep(20) },
				{ 0.05, "title", ("Victory "):rep(30) },
			}) do
				local bar, style, words = unpack(case)
				r:Set("letterboxSize", bar)
				if ns.RefreshLetterbox then ns.RefreshLetterbox() end
				r:Set("cardStyle_battleground", style)
				r:Sleep(0.6)
				ns.Cards.Fire("battleground", { name = words, sub = "", holdExtra = 3 }, true)
				r:Sleep(1.2)
				local cue
				for _, slot in pairs(ns.Cards.Spots()) do
					if slot.current and slot.current.id == "battleground" then cue = slot.frame and slot.frame.cue end
				end
				local what = ("%d%% letterbox, %s, %d letters"):format(bar * 100, style, #words)
				local text = cue and cue.text
				local scale = text and text:GetEffectiveScale()
				local l, rt = text and text:GetLeft(), text and text:GetRight()
				if type(l) ~= "number" or type(rt) ~= "number" then
					r:Verdict(false, what .. ": the card's words read")
				else
					l, rt = l * scale, rt * scale
					local size = select(2, text:GetFont()) * (cue.textBoost or 1)
					local full = high * bar * 0.62
					local top = high * bar / 2 - size / 2
					local clear = rt <= notchL or l >= notchR or top >= notchB - 0.5
					local want = ns.CardTestNotchWant(rt - l, size, full, high * bar / 2, notchB, notchL, notchR, screen, high, k)
					r:Log(("%s: words %.0f-%.0f, size %.1f of %.1f, top %.1f (notch bottom %.1f), want %s"):format(what, l, rt,
						size, full, top, notchB, want))
					r:Shot(what)
					if want == "stays" then
						r:Verdict(size >= full - 1, what .. ": too long to shrink, full size as before")
					else
						r:Verdict(clear and l >= 0 and rt <= screen, what .. ": clear of the notch, on the screen")
						r:Verdict((size < full - 1) == (want == "smaller"), what .. ": " .. (want == "full" and "it fits: full size" or "too wide: smaller"))
						r:Verdict(size >= high * 0.0105, what .. ": still big enough to read")
					end
				end
				ns.Cards.Cut("battleground")
				r:Sleep(1)
			end
			ns.FakeNotch(nil)
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		-- (A player, 2026-12-11: every quest count in a fight showed twice, ours
		-- and the game's, a red error having come just before. Card
		-- Tools/audits/2026-12-11-card-line-own.md, ledger Tools/tests/card-line-own.md.)
		{ key = "linetake", title = "a card takes only its own line off the game's: a red error just before stays",
			proven = "queue q91d1, 2026-12-11 (Forever): every card check, shots match; its own 5-line check dropped", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			local frame = UIErrorsFrame
			-- The game's lines on screen now: { text, bottom }, as its frame has them.
			local function Lines()
				local out = {}
				for _, region in ipairs({ frame:GetRegions() }) do
					local text = region.GetText and region:GetText()
					if text ~= nil and not (issecretvalue and issecretvalue(text)) and text ~= "" and ns.Flag(region:IsShown()) then
						out[#out + 1] = { text = text, bottom = region:GetBottom(), region = region }
					end
				end
				return out
			end
			local function Up(text)
				for _, line in ipairs(Lines()) do if line.text == text then return line end end
				return nil
			end
			local function Say(when)
				local parts = {}
				for _, line in ipairs(Lines()) do
					parts[#parts + 1] = ("\"%s\" at %s"):format(line.text, type(line.bottom) == "number" and ("%.0f"):format(line.bottom) or "?")
				end
				local card = ns.Cards.Current()
				r:Log(("%s: the game's lines: %s; card %s \"%s\" / \"%s\""):format(when, #parts > 0 and table.concat(parts, ", ") or "none",
					tostring(card and card.id), tostring(card and card.name), tostring(card and card.sub)))
				return card
			end
			local redWords, redKind = _G.ERR_OUT_OF_ENERGY or "Not enough energy", _G.LE_GAME_ERR_OUT_OF_ENERGY
			-- (Once: a line isn't up to read as it's written, so run q244d wrote it twice.)
			local blocked = _G.BLACK_LISTED_MESSAGE_TYPES
			local function Red()
				if redKind and not (blocked and blocked[redKind]) then
					frame:TryDisplayMessage(redKind, redWords, _G.RED_FONT_COLOR:GetRGB())
				else
					frame:AddMessage(redWords, _G.RED_FONT_COLOR:GetRGB())
				end
			end
			-- Every frame from now: in how many a line was up, and the first one
			-- (onUp: called then, with its region).
			local watch = CreateFrame("Frame")
			ns.cardLineWatch = watch -- (for the offline rehearsal)
			local function Watch(text, onUp)
				local seen = { frames = 0, up = 0, from = GetTime() }
				watch:SetScript("OnUpdate", function()
					seen.frames = seen.frames + 1
					local line = Up(text)
					if not line then return end
					seen.up = seen.up + 1
					if not seen.first then
						seen.first, seen.after = seen.frames, GetTime() - seen.from
						if onUp then onUp() end
					end
				end)
				return seen
			end
			local function Watched(what, seen)
				watch:SetScript("OnUpdate", nil)
				r:Log(("%s: watched %d frames, up in %d, first in frame %s, %s s on"):format(what, seen.frames, seen.up,
					tostring(seen.first), seen.after and ("%.3f"):format(seen.after) or "never"))
			end
			-- (No error hidden by the player's own settings, no letterbox: no error card.)
			r:Set("hideErrorTypes", "")
			r:Set("errorsHideOutside", false)
			r:Set("cardQuestProgressOn", true)
			r:Set("cardErrorOn", true)
			-- (A player from before 2026-12-20, Style on, has No letterbox "Don't show" for this card; Style off
			-- and a new install show the words alone, which would take the red line too.)
			r:Set("styleGeneral", true)
			r:Set("cardBarFallback_error", "none")
			r:Set("visualEffects", true)
			r:Set("letterboxPage", true)
			r:Set("cards", false)
			for _, id in ipairs({ "error", "questProgress", "levelUp", "zone", "subzone", "discover" }) do ns.Cards.Cut(id) end
			local t = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function() return not ns.LetterboxUp() or GetTime() - t > 5 end })
			if ns.LetterboxUp() then return r:Fail("setup: the letterbox didn't go down within 5 s") end
			r:Sleep(3)

			-- 1. The game's frame by itself, our cards off: what one line's blanking does.
			r:Fields("the frame's times", { visible = function() return frame:GetTimeVisible() end,
				fade = function() return frame:GetFadeDuration() end })
			-- (Two lines: the frame holds 3, run q91d1 wrote 5 and lost the oldest.
			-- Answered there: up from the next frame, 0.03 s on; alpha 0 and Hide
			-- hold too.)
			Red()
			local count, countKind = GameQuestLine(r, 1)
			local byKind
			local seen = Watch(count, function() byKind = countKind and frame:GetFontStringByID(countKind) end)
			r:Sleep(0.4)
			Watched("the count, cards off", seen)
			Say("cards off")
			r:Log("found by its kind too: " .. tostring(byKind ~= nil and byKind:GetText() == count))
			r:Verdict(seen.first ~= nil and Up(count) ~= nil and Up(redWords) ~= nil, "cards off: both lines up, and can be read")
			r:Sleep(3)

			-- 2. Our card, as in the player's fight: an error, then a count.
			r:Set("cards", true)
			local allowed, why = ns.CardAllowed("questProgress")
			if not allowed then return r:Fail("the Quest progress card isn't allowed here: " .. tostring(why)) end
			Red()
			r:Sleep(0.3)
			count = GameQuestLine(r, 3)
			seen = Watch(count)
			r:Sleep(0.4)
			Watched("3/8 with our card", seen)
			r:Verdict(seen.frames > 5 and seen.up <= 1, ("the game's 3/8 was up for a frame at most (%d)"):format(seen.up))
			local card = Say("an error, then 3/8")
			r:Verdict(card and card.id == "questProgress" and card.sub == "3/8", "our card shows 3/8")
			r:Verdict(Up(count) == nil, "the game's 3/8 isn't beside it")
			r:Verdict(Up(redWords) ~= nil, "the red error's still up")
			r:Shot("an error, then a count: our card, the red line, no yellow line", { behind = { frame, _G.CinematicCard } })
			r:Sleep(3)
			-- A newer count right after, the frame's blanked line used again.
			Red()
			count = GameQuestLine(r, 4)
			local newer = GameQuestLine(r, 5)
			r:Sleep(1) -- (the 4/8 card fades out first; the red line stays 2.5 s)
			card = Say("an error, then 4/8 and 5/8 at once")
			r:Verdict(card and card.sub == "5/8" and not Up(count) and not Up(newer) and Up(redWords) ~= nil,
				"two counts at once: our card shows the newer, both yellow lines gone, the red one up")
			r:Sleep(3)
			-- The quest map writes its line with no kind. (Its card in the counts' spot.)
			r:Set("cardQuestDoneCenter", false)
			ns.Cards.Cut("questProgress")
			r:Sleep(1)
			Red()
			local done = _G.ERR_QUEST_UNKNOWN_COMPLETE
			frame:AddMessage(done, 1, 1, 0)
			r:Sleep(0.5)
			card = Say("an error, then \"" .. tostring(done) .. "\" with no kind")
			r:Verdict(card and card.id == "questProgress" and card.name == done and not Up(done) and Up(redWords) ~= nil,
				"a line with no kind: our card has it, the game's gone, the red one up")
			ns.Cards.Cut("questProgress")
			r:Sleep(3)

			-- 3. The Error messages card, the letterbox up: a yellow line before it stays.
			Cinematic_ToggleLetterbox()
			t = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			local kept = "Cinematic test: a line written just before"
			frame:AddMessage(kept, 1, 1, 0)
			r:Sleep(0.2)
			Red()
			r:Sleep(0.3)
			card = Say("letterbox up: a yellow line, then an error")
			r:Verdict(card and card.id == "error" and not Up(redWords), "the Error messages card has the error, the game's red line gone")
			r:Verdict(Up(kept) ~= nil, "the yellow line written before it still up")
			r:Shot("letterbox up: the error as our card, the yellow line kept", { behind = { frame, _G.CinematicCard } })
			ns.Cards.Cut("error")
			if ns.LetterboxUp() then Cinematic_ToggleLetterbox() end
			r:Sleep(1)
		end },
		-- (A player, 2026-12-11, on a MacBook: every ticker card on Left, the
		-- Sleeping bag line and finished objectives still in the middle, right
		-- of the camera. Cards 2026-12-11-sleepbag-align, -sleepbag-style-tab,
		-- -quest-done-left, -chapter-notch.)
		{ key = "bagalign", title = "in CineMode, a stand-in camera notch: the Sleeping bag line at its Align's end, its Style tab's own rows; a finished objective kept left; Victory's words beside the notch",
			proven = "queue qeb22, 2026-12-12 (Forever): 12/12, shots match", handsOff = true, run = function(r)
			r:Require(ns.Cards ~= nil, "Visions loaded (Load Visions ticked): Card Vision is part of it")
			if not (ns.LetterboxUp and _G.Cinematic_ToggleCineMode and ns.IsCineModeOn and ns.NotchRect) then
				return r:Skip("no letterbox, CineMode toggle or notch reading in this build")
			end
			local W, k = UIParent:GetWidth(), UIParent:GetEffectiveScale()
			for _, key in ipairs({ "cards", "styleGeneral", "visualEffects", "letterboxPage", "cardNotchClear", "cardSleepBagOn",
				"cardQuestProgressOn", "cardQuestDoneCenter", "cardBattlegroundOn" }) do
				r:Set(key, true)
			end
			r:Set("cardAlign_sleepBag", "center")
			local bag = ns.SleepBagTest ~= nil and not ns.isRetail

			-- (The settings' side went with the tabs, 2026-12-21: the screen and rowclicks steps.)
			-- CineMode's top bar, a stand-in notch in its middle.
			local ids = { "error", "combatIn", "combatOut", "zone", "subzone", "discover", "rested", "questProgress", "battleground" }
			for _, id in ipairs(ids) do ns.Cards.Cut(id) end
			ns.notchFake = { left = W / 2 - 120, right = W / 2 + 120, bottom = UIParent:GetHeight() * 0.3 }
			local notchL, notchR = ns.notchFake.left * k, ns.notchFake.right * k
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			local t = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function() return ns.LetterboxUp() or GetTime() - t > 5 end })
			r:Sleep(1)
			r:Verdict(ns.IsCineModeOn() and ns.LetterboxUp(), "CineMode on, its letterbox up")
			local screen = W * k
			local function Edges(region)
				if not (region and ns.Flag(region:IsVisible())) then return nil end
				local l, rt, s = region:GetLeft(), region:GetRight(), region:GetEffectiveScale()
				if type(l) ~= "number" or type(rt) ~= "number" or (issecretvalue and (issecretvalue(l) or issecretvalue(rt))) then
					return nil
				end
				return l * s, rt * s
			end
			local function Box(l, rt) return l and ("%.0f-%.0f"):format(l, rt) or "none" end
			r:Log(("stand-in notch %.0f-%.0f, screen %.0f wide (screen pixels)"):format(notchL, notchR, screen))
			if bag then
				if ns.SleepBagTestRunning() then ns.SleepBagTest() r:Sleep(1) end
				r:Set("cardAlign_sleepBag", "left") -- (as its row's pick did, before the tabs went)
				ns.SleepBagTest()
				r:Sleep(1.5)
				local line = ns.SleepBagState().frame
				local l, rt = Edges(line)
				r:Log(("line, Align Left: %s, alpha %.2f"):format(Box(l, rt), line:GetAlpha()))
				r:Shot("the Sleeping bag line on the left")
				r:Verdict(l and l < screen * 0.06 and l >= 0 and line:GetAlpha() > 0.5, "Align Left: the line at the top bar's left end")
				r:Set("cardAlign_sleepBag", "center")
				r:Sleep(1.5)
				l, rt = Edges(line)
				r:Log("line, Align Center: " .. Box(l, rt))
				r:Verdict(l and (rt <= notchL or l >= notchR) and l > screen * 0.15 and rt < screen * 0.85,
					"Align Center, picked with it up: the line beside the notch, as before")
				r:Set("cardAlign_sleepBag", "right")
				r:Sleep(1.5)
				l, rt = Edges(line)
				r:Log("line, Align Right: " .. Box(l, rt))
				r:Verdict(l and rt > screen * 0.94 and rt <= screen + 1, "Align Right: the line at its right end")
				if ns.SleepBagTestRunning() then ns.SleepBagTest() end
				r:Sleep(1)
			end

			-- 3. A finished objective, as the game writes it.
			local function Card(id)
				for spot, slot in pairs(ns.Cards.Spots()) do
					if slot.current and slot.current.id == id and slot.frame and slot.frame.cue then return spot, slot.frame.cue, slot.current end
				end
			end
			r:Set("cardBase_questProgress", "ticker")
			r:Set("cardLookAlign_ticker", "default")
			for _, pick in ipairs({ { "left", "top_left", "Left picked: a finished objective stays on the left" },
				{ "default", "top_center", "nothing picked: in the middle, as before" } }) do
				r:Set("cardAlign_questProgress", pick[1])
				local doneKind = _G.LE_GAME_ERR_QUEST_OBJECTIVE_COMPLETE_S
				local doneText = ERR_QUEST_OBJECTIVE_COMPLETE_S:format("Handful of Oats")
				if doneKind and UIErrorsFrame.TryDisplayMessage then UIErrorsFrame:TryDisplayMessage(doneKind, doneText, 1, 1, 0)
				else UIErrorsFrame:AddMessage(doneText, 1, 1, 0) end
				r:Sleep(0.8)
				local spot, cue, card = Card("questProgress")
				r:Log(("Align %s: \"%s\" / \"%s\" in %s, words %s"):format(pick[1], tostring(card and card.name), tostring(card and card.sub),
					tostring(spot), Box(Edges(cue and cue.text))))
				r:Verdict(spot == pick[2] and card.sub == ns.L["Complete"], pick[3])
				if pick[1] == "left" then r:Shot("a finished objective on the left", { behind = _G.CinematicCard }) end
				ns.Cards.Cut("questProgress")
				r:Sleep(1.5)
			end

			-- 4. A battleground won, its card in the Chapter style in the bar's middle.
			r:Set("cardPlace_battleground", "top")
			r:Set("cardAlign_battleground", "center")
			r:Set("cardStyle_battleground", "chapter")
			local won = ns.CardSample("battleground")
			won.holdExtra = 3
			ns.Cards.Fire("battleground", won, true)
			r:Sleep(1.2)
			local spot, cue = Card("battleground")
			local l, rt = Edges(cue and cue.text)
			local ll, lr = Edges(cue and cue.line)
			r:Log(("Victory: %s, words %s, its line %s"):format(tostring(spot), Box(l, rt), Box(ll, lr)))
			r:Shot("Victory in the Chapter style beside the stand-in notch", { behind = _G.CinematicCard })
			r:Verdict(l and (rt <= notchL or l >= notchR) and l >= 0 and rt <= screen, "Victory's words beside the notch")
			ns.Cards.Cut("battleground")
			r:Sleep(1)
			ns.notchFake, ns.notchKept = nil, nil
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		-- (2026-12-21, the user: "i hate sharp corners", "the mock looks a lot better than the game": the
		-- page's boxes rounded, the list in a panel a group, one moving pick, and a card at rest.)
		{ key = "round", title = "no sharp corners: panels, buttons, pickers, the preview; the card rests in the preview", run = function(r)
			r:Set("cards", true)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			page.Find("")
			page.Filter(nil)
			page.Pick("combatIn")
			page.SetScope("one")
			page.Fine(false)
			r:Sleep(0.6)
			local function Round(frame) return frame and frame.themeSlice ~= nil end
			local function Named(list)
				local bad = {}
				for name, frame in pairs(list) do if not Round(frame) then bad[#bad + 1] = name end end
				table.sort(bad)
				return #bad == 0, table.concat(bad, ", ")
			end
			local ok, bad = Named({ filterButton = page.filterButton, test = page.test, one = page.one, all = page.all,
				scopeBar = page.scopeBar, panelBox = page.panelBox, pickBox = page.pickBox, preview = page.preview,
				look = page.look, position = page.looks.card.grid.choosers["Position"] })
			r:Verdict(ok, "the page's boxes are rounded" .. (ok and "" or (": not " .. bad)))
			local count, flat = 0, {}
			for group, panel in pairs(page.panels) do
				if panel:IsShown() then
					count = count + 1
					if not Round(panel) then flat[#flat + 1] = group end
				end
			end
			r:Verdict(count == 7 and #flat == 0, ("a rounded panel for each of the 6 groups and All cards (%d%s)"):format(count,
				#flat > 0 and (", flat: " .. table.concat(flat, ", ")) or ""))
			local picked
			for _, row in ipairs(page.rows) do if row.id == "combatIn" then picked = row end end
			r:Verdict(picked and page.pickBox:IsShown() and page.pickBox.row == picked,
				"one pick box, on the picked row")
			local inside = true
			for _, row in ipairs(page.rows) do
				local panel = page.panels[row.group or "all"]
				if row:IsShown() and not (panel and row:GetLeft() >= panel:GetLeft() and row:GetRight() <= panel:GetRight()
					and row:GetTop() <= panel:GetTop() and row:GetBottom() >= panel:GetBottom()) then inside = false end
			end
			r:Verdict(inside, "every row inside its group's panel")
			page.Find("flight")
			r:Sleep(0.3)
			local gone = 0
			for _, panel in pairs(page.panels) do if panel:IsShown() then gone = gone + 1 end end
			r:Verdict(gone == 1, ("searching: one panel left (%d)"):format(gone))
			page.Find("")
			-- The picker and its tiles.
			local position = page.looks.card.grid.choosers["Position"]
			position:Click()
			r:Sleep(0.5)
			local picker = ns.CardPickerFrame()
			local tiles = 0
			for _, tile in ipairs(picker and picker.tiles or {}) do
				if tile:IsShown() and not Round(tile) then tiles = tiles + 1 end
			end
			r:Verdict(picker and picker:IsShown() and Round(picker) and tiles == 0,
				("the picker and its tiles are rounded (%d flat)"):format(tiles))
			r:Shot("the Position picker, rounded", { behind = SettingsPanel })
			ns.CardPickerClose()
			-- The card rests in the preview: after it has faded in and a long wait, its words are still there.
			page.Pick("combatIn")
			r:Sleep(7)
			local function Words(frame, depth, found)
				for _, region in ipairs({ frame:GetRegions() }) do
					if region.GetText and region:GetText() and region:GetText() ~= "" and region:IsVisible()
						and frame:GetEffectiveAlpha() * (region:GetAlpha() or 1) > 0.5 then found[#found + 1] = region:GetText() end
				end
				if depth < 6 then
					for _, child in ipairs({ frame:GetChildren() }) do
						if child:IsVisible() and child ~= page.nextCard and child ~= page.test then Words(child, depth + 1, found) end
					end
				end
				return found
			end
			-- (The card's lens is moved onto a scroll clip, not left inside page.preview: start there.)
			local canvas = page.canvas or page.preview
			local root = ((canvas.scroll or canvas).cardLensClip) or page.preview
			local words = Words(root, 0, {})
			r:Log("words showing in the preview after 7 s: " .. table.concat(words, " | "))
			r:Verdict(#words > 0, ("the card rests in the preview (%d words)"):format(#words))
			r:Shot("the Card Vision page: rounded, the card at rest", { behind = SettingsPanel })
			page.PickGroup("Combat")
			r:Sleep(0.8)
			r:Verdict(page.nextCard:IsVisible() and Round(page.nextCard), "a group's Next button rounded too")
			r:Shot("a group's page, rounded", { behind = SettingsPanel })
			page.Pick("combatIn")
		end },
		-- (2026-12-21: "fine tune is weird and overlaps", "sounds needs an update or to start collapsed",
		-- "look at our tint page for the nice new show in".)
		{ key = "folds", title = "Fine-tune, Show in and Sounds: cards that open, one under the other, none over another; Sounds starts shut", run = function(r)
			r:Set("cards", true)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			page.Find("")
			page.Filter(nil)
			page.Pick("combatIn")
			page.SetScope("one")
			page.Fine(false)
			page.ShowIn(false)
			page.Sounds(false)
			r:Sleep(0.8)
			-- Upper's bottom is at or above lower's top.
			local function Over(upper, lower)
				local bottom, top = upper:GetBottom(), lower:GetTop()
				return bottom ~= nil and top ~= nil and bottom >= top - 0.5
			end
			local function Order(label)
				local gaps = {}
				if not Over(page.panelBox, page.fineBox) then gaps[#gaps + 1] = "look/Fine-tune" end
				if not Over(page.fineBox, page.shows) then gaps[#gaps + 1] = "Fine-tune/Show in" end
				if not Over(page.shows, page.soundsBox) then gaps[#gaps + 1] = "Show in/Sounds" end
				r:Verdict(#gaps == 0, label .. ": the look's card, Fine-tune, Show in and Sounds one under the other" ..
					(#gaps > 0 and (", overlapping: " .. table.concat(gaps, ", ")) or ""))
			end
			Order("all shut")
			local flat = {}
			for name, frame in pairs({ fineBox = page.fineBox, shows = page.shows, soundsBox = page.soundsBox,
				showPill = page.showPill }) do
				if frame.themeSlice == nil then flat[#flat + 1] = name end
			end
			r:Verdict(#flat == 0, "the new cards are rounded" .. (#flat > 0 and (": not " .. table.concat(flat, ", ")) or ""))
			r:Verdict(not page.sounds:IsShown(), "Sounds starts shut: its rules aren't shown")
			r:Log("Sounds says: " .. tostring(page.soundsHead.summary:GetText()) .. "; Show in says: " ..
				tostring(page.showPill.text:GetText()))
			r:Verdict((page.soundsHead.summary:GetText() or "") ~= "", "Sounds' head says what's in it")
			r:Verdict(not page.Drawers.combatIn:IsShown(), "Show in's row starts shut")
			r:Shot("Fine-tune, Show in and Sounds, all shut", { behind = SettingsPanel })
			-- Fine-tune open: its rows inside its card, the cards under it moved down.
			local showsTop = page.shows:GetTop()
			page.Fine(true)
			r:Sleep(0.8)
			Order("Fine-tune open")
			r:Verdict(showsTop and page.shows:GetTop() < showsTop - 100, "Fine-tune open: Show in moved down under it")
			r:Verdict(page.fineBox:GetHeight() > 150, ("Fine-tune's card holds its rows (%d tall)"):format(page.fineBox:GetHeight() or 0))
			local room = page.bodyScroll:GetVerticalScrollRange() or 0
			page.bodyScroll:SetVerticalScroll(room / 2)
			r:Sleep(0.3)
			r:Shot("Fine-tune open, its middle", { behind = SettingsPanel })
			page.bodyScroll:SetVerticalScroll(room)
			r:Sleep(0.3)
			r:Shot("Fine-tune open, the lower end", { behind = SettingsPanel })
			page.bodyScroll:SetVerticalScroll(0)
			page.Fine(false)
			-- Show in open: its row inside its card.
			page.ShowIn(true)
			r:Sleep(0.8)
			Order("Show in open")
			local drawer = page.Drawers.combatIn
			r:Verdict(drawer:IsShown() and drawer:GetBottom() and page.shows:GetBottom() and
				drawer:GetBottom() >= page.shows:GetBottom() - 0.5, "Show in open: its row inside its card")
			local hits = r:Overlaps(page.showPill, page.canvas)
			r:Verdict(#hits == 0, "the Show in pill covers nothing" .. (#hits > 0 and (": " .. table.concat(hits, ", ")) or ""))
			page.bodyScroll:SetVerticalScroll(page.bodyScroll:GetVerticalScrollRange() or 0)
			r:Sleep(0.4)
			r:Shot("Show in open, scrolled down to its row", { behind = SettingsPanel })
			page.bodyScroll:SetVerticalScroll(0)
			page.ShowIn(false)
			-- Sounds open: its rules inside its card, each rule in a card of its own.
			page.Sounds(true)
			r:Sleep(1)
			Order("Sounds open")
			r:Verdict(page.sounds:IsShown() and page.sounds:GetBottom() and page.soundsBox:GetBottom()
				and page.soundsBox:GetBottom() <= page.sounds:GetBottom() + 0.5, "Sounds open: its rules inside its card")
			r:Verdict(page.sounds:GetRight() and page.soundsBox:GetRight() and page.sounds:GetRight() <= page.soundsBox:GetRight(),
				"Sounds open: nothing past its card's right edge")
			page.bodyScroll:SetVerticalScroll(page.bodyScroll:GetVerticalScrollRange() or 0)
			r:Sleep(0.4)
			r:Shot("Sounds open", { behind = SettingsPanel })
			page.bodyScroll:SetVerticalScroll(0)
			-- Another card: both shut again.
			page.Pick("zone")
			r:Sleep(0.8)
			r:Verdict(not page.sounds:IsShown() and not page.Drawers.zone:IsShown(), "another card: Sounds and Show in start shut")
			page.Pick("combatIn")
		end },
		-- (2026-12-21: "plan to visual inspect layout issues like overlap, placements", and "clicking the card
		-- type 'All Victory cards' should filter the list on the left to those".)
		{ key = "inspect", title = "Layout inspection in every state: no overlap, one step between rows, no holes, labels in the middle of their cards; All cards narrows the list", run = function(r)
			local Steps = ns.TestSteps
			r:Set("cards", true)
			local page = Open(r)
			if not page then return r:Fail("no ns.cardEventsPage") end
			page.Find("")
			page.Filter(nil)
			page.Fine(false)
			page.ShowIn(false)
			page.Sounds(false)
			local function Click(button) button:GetScript("OnClick")(button) end
			-- The Type card sits under the scope bar and over the settings' card, none over another (2026-12-21).
			do
				page.Pick("combatIn")
				page.SetScope("one")
				r:Sleep(0.6)
				local scopeBar, typeBox, panel = page.scopeBar, page.typeBox, page.panelBox
				r:Verdict(scopeBar:GetBottom() and typeBox:GetTop() and scopeBar:GetBottom() >= typeBox:GetTop() - 0.5
					and typeBox:GetBottom() >= panel:GetTop() - 0.5, "the scope bar, the Type card and the settings' card: one under the other")
				r:Verdict(typeBox.themeSlice ~= nil, "the Type card is rounded")
				r:Verdict(page.look:IsShown() and page.look:GetParent() == typeBox, "the Type picker is in the Type card")
			end
			local function Boxes()
				return { { "Type card", page.typeBox }, { "settings card", page.panelBox }, { "Fine-tune", page.fineBox }, { "Show in", page.shows },
					{ "Options", page.optionsBox }, { "Sounds", page.soundsBox } }
			end
			-- The page as it is: what the eye would catch, as lines; none is a PASS.
			local function Inspect(label, opts)
				r:Sleep(0.6)
				opts = opts or {}
				opts.loose = { Sounds = 50 } -- (a rule's rows are not one step: only a hole counts)
				local lines, count = Steps.Rhythm(page.canvas, opts.boxes or Boxes(), opts)
				local clash = {}
				-- (The preview's letters are drawn over one another by the animation: not the page.)
				local lens = (page.canvas.scroll or page.canvas).cardLensClip
				local function InPreview(region)
					local p = region:GetParent()
					while p do
						if p == page.preview or p == lens then return true end
						p = p:GetParent()
					end
				end
				for _, line in ipairs(Steps.Collisions(page.canvas, { skip = InPreview })) do
					if line:find("overlap", 1, true) or line:find("cut short", 1, true) then clash[#clash + 1] = line end
				end
				for _, line in ipairs(clash) do lines[#lines + 1] = line end
				r:Verdict(#lines == 0, ("%s: layout clear (%d things looked at)%s"):format(label, count,
					#lines > 0 and ("; " .. table.concat(lines, "; ")) or ""))
			end
			-- One card of each look, as the card and as all its type: the first of each in the list.
			local firsts, order = {}, {}
			for _, row in ipairs(page.rows) do
				if row.id ~= "all" and ns.CARD_BY_ID[row.id] then
					local style = ns.CardBase(row.id)
					if style and not firsts[style] then firsts[style] = row.id order[#order + 1] = style end
				end
			end
			r:Log("looks to inspect: " .. table.concat(order, ", "))
			local shots = 0
			for _, style in ipairs(order) do
				local id = firsts[style]
				page.Pick(id)
				if page.Scope() == "all" then Click(page.one) end
				Inspect(style .. " (" .. id .. ") as the card")
				if shots == 0 then r:Shot("a card, its own settings", { behind = SettingsPanel }) end
				Click(page.all)
				local now = page.FilterNow()
				r:Verdict(now ~= nil and now[1] == "look" and now[2] == style, style .. ": All cards sets the look filter")
				local wrong, shown = {}, 0
				for _, row in ipairs(page.rows) do
					if row.id ~= "all" and row:IsShown() then
						shown = shown + 1
						if ns.CardBase(row.id) ~= style then wrong[#wrong + 1] = row.id end
					end
				end
				r:Verdict(#wrong == 0 and shown >= 1, ("%s: the list shows only its %d cards%s"):format(style, shown,
					#wrong > 0 and (", not " .. table.concat(wrong, ", ")) or ""))
				Inspect(style .. " as all its cards")
				if shots == 0 then r:Shot("all of a card type: the list narrowed", { behind = SettingsPanel }) end
				shots = shots + 1
				Click(page.one)
				r:Verdict(page.FilterNow() == nil, style .. ": Only this card opens the list again")
			end
			-- The folds open, on a card and on all its type.
			page.Pick("combatIn")
			page.Fine(true)
			Inspect("Fine-tune open", { stepTol = 8 })
			r:Shot("Fine-tune open", { behind = SettingsPanel })
			Click(page.all)
			Inspect("Fine-tune open, all its cards", { stepTol = 8 })
			r:Shot("Fine-tune open, all its cards", { behind = SettingsPanel })
			Click(page.one)
			page.Fine(false)
			page.ShowIn(true)
			Inspect("Show in open")
			page.bodyScroll:SetVerticalScroll(page.bodyScroll:GetVerticalScrollRange() or 0)
			r:Sleep(0.4)
			r:Shot("Show in open, its row", { behind = SettingsPanel })
			page.bodyScroll:SetVerticalScroll(0)
			page.ShowIn(false)
			page.Sounds(true)
			Inspect("Sounds open")
			page.Sounds(false)
			page.Fine(true)
			page.ShowIn(true)
			page.Sounds(true)
			Inspect("all three open", { stepTol = 8 })
			page.Fine(false)
			page.ShowIn(false)
			page.Sounds(false)
			-- The bag line, a group, a search and a filter by hand.
			page.Pick("sleepBag")
			Inspect("the Sleeping bag")
			r:Shot("the Sleeping bag", { behind = SettingsPanel })
			-- Gains' page, as the others (2026-12-21: "this new card is not like the rest").
			page.Pick("gains")
			r:Sleep(0.8)
			local g1, g2, spot = page.gainsBoxes[1], page.gainsBoxes[2], page.gainsSpot
			r:Verdict(page.gains:IsShown() and page.test:IsShown() and page.gainsStage:IsShown() and not page.preview:IsShown(),
				"Gains: its page, its stage and the shared Test are up")
			r:Verdict(g1.themeSlice ~= nil and g2.themeSlice ~= nil and spot.themeSlice ~= nil, "Gains: its cards are rounded")
			r:Verdict(g1:GetBottom() and g2:GetTop() and spot:GetTop() and g1:GetBottom() >= g2:GetTop() - 0.5
				and g2:GetBottom() >= spot:GetTop() - 0.5, "Gains: what it shows, its chat and Position, one under the other")
			Inspect("Gains' page", { boxes = { { "Shows", g1 }, { "Chat", g2 }, { "Position", spot } } })
			r:Shot("Gains' page", { behind = SettingsPanel })
			-- Its switches and the quality picker write what they say; a Move ends as another card is picked.
			do
				local db = ns.GetDB()
				local pill = g1.pills and g1.pills.gainsMoney
				local was = db.gainsMoney
				if pill then
					Click(pill)
					local flipped = db.gainsMoney == (not was)
					Click(pill)
					r:Verdict(flipped and db.gainsMoney == was, "Gains: a switch writes its setting, and back")
				else
					r:Fail("Gains: no Money switch")
				end
				local quality, oldQuality = g1.quality, db.gainsQuality
				Click(quality)
				local open = ns.CardPickerOpen()
				r:Verdict(open ~= nil, "Gains: the quality row opens its picker")
				if open then
					open.pick(2)
					r:Verdict(db.gainsQuality == 2, "Gains: picking a quality writes it")
				end
				db.gainsQuality = oldQuality
				ns.CardPickerClose()
				Click(spot.moveButton)
				r:Verdict(ns.Gains.State().moving == true, "Gains: Move the card starts a move")
				page.Pick("combatIn")
				r:Sleep(0.4)
				r:Verdict(not ns.Gains.State().moving, "Gains: another card picked ends the move")
				page.Pick("gains")
			end
			page.Pick("combatIn")
			page.PickGroup("Combat")
			r:Sleep(0.8)
			Inspect("a group's page")
			page.Pick("combatIn")
			page.Find("danger")
			Inspect("a search on")
			r:Shot("a search on", { behind = SettingsPanel })
			page.Find("")
			page.Filter("group", "Combat")
			Inspect("a group filter on")
			page.Filter(nil)
			page.Pick("combatIn")
		end },
	},
})
