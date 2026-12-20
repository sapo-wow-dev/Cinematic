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

-- (What the spots step changes: the top bar's types' Letterbox scale, the
-- screen center's Size. Put back at the end.)
local SPOT_KEYS = {}
local ALL_TYPES = { "danger", "respite", "ticker", "triumph", "milestone", "rare", "headline", "place", "victory", "death" }
for _, style in ipairs(ALL_TYPES) do
	SPOT_KEYS[#SPOT_KEYS + 1] = "cardLookBarScale_" .. style
	SPOT_KEYS[#SPOT_KEYS + 1] = "cardLookSize_" .. style
	SPOT_KEYS[#SPOT_KEYS + 1] = "cardLookFont_" .. style
end

-- The list's rows shown, and how many; each shown row's id must pass want(id).
local function ListRows(page, want)
	local n, wrong = 0, {}
	for i, row in ipairs(page.list.rows) do
		if row:IsShown() then
			n = n + 1
			local id = page.items[i].id
			if want and not want(id) then wrong[#wrong + 1] = id end
		end
	end
	return n, wrong
end
-- The cards using some types.
local function CardsOf(styles)
	local n = 0
	for _, style in ipairs(styles) do n = n + #ns.CardStyleUsers(style) end
	return n
end
-- The panel's parts clear (nothing over them) and in view; logs any that aren't.
-- Whether the panel's rows go down the page in this order (each row's top below the one before), logged.
local function PanelOrder(r, page, names)
	local tops, last, ok = {}, nil, true
	for _, name in ipairs(names) do
		local part = page.parts[name]
		local top = part and part:IsVisible() and part:GetTop()
		tops[#tops + 1] = ("%s %s"):format(name, top and ("%.0f"):format(top) or "not shown")
		if not top or (last and top >= last) then ok = false end
		last = top or last
	end
	r:Log("panel rows, top to bottom: " .. table.concat(tops, ", "))
	return ok
end

local function PanelClear(r, page, names)
	local panel, clear = SettingsPanel or UIParent, 0
	for _, name in ipairs(names) do
		local part = page.parts[name]
		if part and part:IsVisible() then
			local hits = r:Overlaps(part, panel)
			if #hits == 0 and InView(part) then clear = clear + 1
			else r:Log(("%s: covers %s, in view %s"):format(name, #hits > 0 and table.concat(hits, ", ") or "nothing",
				tostring(InView(part)))) end
		else
			r:Log(name .. " not shown")
		end
	end
	return clear == #names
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
	title = "Card Vision Events tab",
	about = "the Events tab's type tiles, panel and list, the Quest progress and Error messages cards, nothing to do",
	gamepad = false,
	settings = { "cards", "cardQuestProgressOn", "cardErrorOn", "visualEffects", "letterboxPage",
		"cardQuestDoneCenter", "loadVisions", "cardRestedOn", "cardPlace_rested", "cardBase_rested",
		"cardAlign_rested", "cardNotchClear", "cardSleepBagOn", "cardAlign_sleepBag", "cardAlign_questProgress", "cardBase_questProgress",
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
		return ("cards %s, picked %s, spot %s"):format(tostring(ns.db.cards),
			tostring(ns.cardEventsPage and ns.cardEventsPage.Picked()), tostring(ns.cardEventsPage and ns.cardEventsPage.Spot()))
	end,
	steps = {
		-- (Rebuilt 2026-12-11 for the mockup's page: no preview or tabs.)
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

			-- 1. The Style tab, a card picked by a "Card Vision" link's own click.
			local function StyleTab(id)
				local holder = ns.CardsLink(UIParent, "", id)
				holder:SetAlpha(0)
				for _, child in ipairs({ holder:GetChildren() }) do
					if child:GetScript("OnClick") then child:GetScript("OnClick")(child) end
				end
				holder:Hide()
				ns.OpenOptions("Card Style")
				r:Sleep(0.8)
				return ns.PageCanvas("Card Style").content
			end
			-- Which of words are in sight on the tab (its own labels).
			local function Names(content, words)
				local have, found = {}, {}
				for _, region in ipairs({ content:GetRegions() }) do
					if region.GetText and region:GetText() and region:IsVisible() then have[region:GetText()] = region end
				end
				for _, word in ipairs(words) do
					if have[ns.L[word]] then found[#found + 1] = word end
				end
				return #found, table.concat(found, ", "), have
			end
			local CARD_ONLY = { "Where", "Timing and extras", "Stays", "Animation", "Size", "Small lines" }
			local LINE = { "In the bar", "Align", "Scale", "Font", "Color", "Outline", "Shadow" }
			if bag then
				local content = StyleTab("sleepBag")
				local extra, which = Names(content, CARD_ONLY)
				local own, has, have = Names(content, LINE)
				r:Log(("the Sleeping bag's Style tab: %s; of a card's only: %s"):format(has, extra > 0 and which or "none"))
				r:Verdict(own == #LINE and extra == 0, "the Sleeping bag's Style tab: the settings its line follows, no others")
				local panel = SettingsPanel or UIParent
				local clear = true
				for _, word in ipairs(LINE) do
					local hits = have[ns.L[word]] and r:Overlaps(have[ns.L[word]], panel) or {}
					if #hits > 0 then clear = false r:Log(word .. " covers " .. table.concat(hits, ", ")) end
				end
				r:Verdict(clear, "...none over another")
				local left
				for _, child in ipairs({ content:GetChildren() }) do
					if child.searchLabel == ns.L["Left"] and child:IsVisible() then left = child end
				end
				if left then left:Click() end
				r:Sleep(0.6)
				r:Verdict(left and ns.db.cardAlign_sleepBag == "left", "its Align: Left clicked, saved as its own")
				r:Shot("the Sleeping bag's Style tab, Left picked")
			end
			local content = StyleTab("combatIn")
			local whole, all = Names(content, CARD_ONLY)
			r:Log("Entering combat's Style tab: " .. all)
			r:Verdict(whole == #CARD_ONLY, "Entering combat's Style tab: every card setting there")
			r:Shot("Entering combat's Style tab")
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)

			-- 2. CineMode's top bar, a stand-in notch in its middle.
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
	},
})
