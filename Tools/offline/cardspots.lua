-- Card Vision's Events tab as the mockup the user picked (dev tool, offline,
-- Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cardspots.lua [forever|retail] < /dev/null
-- 2026-12-11 (the user: "if i want to change all cards that appear in
-- letterbox its a bit hard", then "this doesnt really look like your mock
-- up", "Drop the preview"): the tiles sit in a group for each spot on the
-- screen (Top bar and Screen center side by side, then Lower third and
-- Banner); under them one panel, its header naming what its settings change
-- ("this card type only", or "all 4 types here" with the types as chips);
-- Letterbox scale in a bar, else Size; Font; how many cards keep their own,
-- "Show which" cutting the list to them. Under it one list of the picked
-- type's or spot's cards (no situation tabs). A row flashed of another type
-- picks that type.
-- PASS or FAIL per check. (Optional second argument: another .toc.)
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, arg and arg[2] or "CinematicDev.toc")
local L = ns.L

local queue = {}
C_Timer.After = function(_, fn) queue[#queue + 1] = fn end -- luacheck: ignore 122 (the stand-in's timer)
local function RunTimers()
	for _ = 1, 10 do
		local now = queue
		if #now == 0 then return end
		queue = {}
		for _, fn in ipairs(now) do pcall(fn) end
	end
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Shown(frame) return frame ~= nil and frame._shown ~= false end

local db = ns.db
db.cards = true
ns.MakeLazyPages("cardspots")
ns.OpenOptions("Card Vision")
RunTimers()
local page = ns.cardEventsPage
if not page then
	Check("the Events tab built", false, "no ns.cardEventsPage")
	os.exit(1)
end
local parts = page.parts
-- (The stand-in keeps no points or heights: the groups' and the list's
-- recorded here, then laid out again.)
for _, group in pairs(page.spotGroups) do
	rawset(group, "SetPoint", function(self, _, _, _, x, y) self.atX, self.atY = x, y end)
	rawset(group, "GetPoint", function(self) return "TOPLEFT", nil, "TOPLEFT", self.atX, self.atY end)
	rawset(group, "SetSize", function(self, w, h) self.w, self.h = w, h end)
	rawset(group, "GetWidth", function(self) return self.w or 0 end)
end
rawset(page.list, "SetHeight", function(self, h) self.h = h end)
rawset(page.list, "GetHeight", function(self) return self.h or 0 end)
page.Pick("danger")

-- Each shipped type in its spot, the groups in the mockup's order.
local WANT = { danger = "top", respite = "top", ticker = "top", triumph = "top", place = "third",
	milestone = "screen", rare = "screen", headline = "screen", victory = "banner", death = "banner" }
for style, spot in pairs(WANT) do
	Check(style .. " in " .. spot, page.SpotOf(style) == spot, page.SpotOf(style))
end
for _, key in ipairs({ "top", "third", "screen", "banner" }) do
	Check("a group for " .. key, Shown(page.spotGroups[key]))
end
Check("no Bottom bar group (no type there)", not Shown(page.spotGroups.bottom))
local function Spot(key)
	local _, _, _, x, y = page.spotGroups[key]:GetPoint(1)
	return tonumber(x) or -1, tonumber(y) or 1
end
local topX, topY = Spot("top")
local screenX, screenY = Spot("screen")
local thirdX, thirdY = Spot("third")
local bannerX, bannerY = Spot("banner")
Check("row 1: Top bar, then Screen center beside it", topX == 0 and screenY == topY and screenX > topX,
	("%s,%s %s,%s"):format(topX, topY, screenX, screenY))
Check("row 2: Lower third, then Banner beside it", thirdX == 0 and thirdY < topY and bannerY == thirdY and bannerX > 0,
	("%s,%s %s,%s"):format(thirdX, thirdY, bannerX, bannerY))
local _, _, _, sx = page.spotGroups.screen:GetPoint(1)
Check("row 1 fits the page's width", (tonumber(sx) or 0) + page.spotGroups.screen:GetWidth() <= 600,
	(tonumber(sx) or 0) + page.spotGroups.screen:GetWidth())

-- (The cards using some types.)
local function Cards(spot)
	local n = 0
	for style, at in pairs(WANT) do
		if at == spot or style == spot then n = n + #ns.CardStyleUsers(style) end
	end
	return n
end
-- (The rows the list shows: its height, each row 28 tall, no drawer open.)
local function Rows()
	local n, wrong = 0, {}
	for _, item in ipairs(page.items) do
		if page.Shown(item.id) then n = n + 1 end
	end
	return n, page.list:GetHeight(), wrong
end
local function Chips()
	local names = {}
	for _, chip in ipairs(parts.chips) do
		if Shown(chip) then names[#names + 1] = chip.text:GetText() end
	end
	return names
end

-- A type picked: "this card type only", Test and Edit, its rows only.
page.Pick("danger")
Check("Danger picked: no spot", page.Spot() == nil)
Check("Danger: the panel's header", parts.title:GetText() == L["Danger"] and parts.scope:GetText() ==
	L["· changes this card type only (%d cards)"]:format(#ns.CardStyleUsers("danger")),
	tostring(parts.title:GetText()) .. " " .. tostring(parts.scope:GetText()))
Check("Danger: no chips, Test and Edit shown", #Chips() == 0 and Shown(parts.test) and Shown(parts.edit))
-- (A bar's types: Letterbox scale, then Size too, used with no letterbox up.
-- Was Size hidden; the user's OK, 2026-12-11, fix card 2026-12-11-card-panel-size.md.)
Check("Danger (top bar): Letterbox scale, then Size", Shown(parts.scale) and Shown(parts.size)
	and parts.sizeName:GetText() == L["Letterbox scale"], parts.sizeName:GetText())
Check("Danger: its line shown, the spot's note not", Shown(parts.line) and not Shown(parts.note))
local n, h = Rows()
Check("Danger: the list holds its cards only", n == #ns.CardStyleUsers("danger") and math.abs(h - 28 * n) < 1,
	n .. " rows, " .. h .. " tall")
for _, item in ipairs(page.items) do
	if page.Shown(item.id) ~= (ns.CardBase(item.id) == "danger") then
		Check("Danger: " .. item.id .. " shown only if a Danger card", false)
	end
	if not item.suffix or item.suffix == "" then Check(item.id .. ": its situation after its name", false) end
end

page.Pick("milestone")
Check("Milestone (screen center): Size, not Letterbox scale", Shown(parts.size) and not Shown(parts.scale)
	and parts.sizeName:GetText() == L["Size"], parts.sizeName:GetText())

-- The top bar picked.
page.PickSpot("top")
Check("top bar picked", page.Spot() == "top", page.Spot())
Check("top bar: the panel's header", parts.title:GetText() == L["Top bar"] and parts.scope:GetText() ==
	L["· changes all %d types here (%d cards):"]:format(4, Cards("top")), parts.scope:GetText())
local chips = table.concat(Chips(), ",")
Check("top bar: its types as chips", chips == table.concat({ L["Danger"], L["Respite"], L["Ticker"], L["Triumph"] }, ","), chips)
Check("top bar: no Test or Edit, the note shown", not Shown(parts.test) and not Shown(parts.edit) and Shown(parts.note))
Check("top bar: Letterbox scale and Size shown", Shown(parts.scale) and Shown(parts.size))
n, h = Rows()
Check("top bar: the list holds its cards", n == Cards("top") and math.abs(h - 28 * n) < 1, n .. " rows, " .. h .. " tall")

-- Mixed while the types differ (as they come: Ticker 55%, Danger 62%).
local keys = {}
for _, style in ipairs({ "danger", "respite", "ticker", "triumph", "milestone" }) do
	keys[style] = ns.CardStyleKey("BarScale", style)
	db[keys[style]] = "default"
end
parts.scale:Refresh()
local title = parts.scale.title:GetText() or ""
Check("top bar: Letterbox scale says Mixed", title:find(L["Mixed"], 1, true) ~= nil, title)

-- Moved: every top bar type gets it, nothing else.
parts.scale:GetScript("OnValueChanged")(parts.scale, 70)
local all = true
for _, style in ipairs({ "danger", "respite", "ticker", "triumph" }) do
	if math.abs((tonumber(db[keys[style]]) or 0) - 0.7) > 1e-6 then all = false end
end
Check("moved to 70%: every top bar type at 70%", all)
Check("moved to 70%: Milestone (not in it) left alone", db[keys.milestone] == "default", db[keys.milestone])
title = parts.scale.title:GetText() or ""
Check("moved: no longer Mixed", not title:find(L["Mixed"], 1, true) and title:find("70", 1, true) ~= nil, title)

-- A card keeping its own: counted, Show which cuts the list to it.
local ownKey = ns.CardKey("BarScale", "streak")
local wasOwn = db[ownKey]
db[ownKey] = 0.8
page.PickSpot("top")
local own = parts.own:GetText() or ""
Check("Kill streak's own Letterbox scale counted", Shown(parts.own) and own:find(L["%d keep their own %s"]:format(1,
	L["Letterbox scale"]), 1, true) ~= nil, own)
Check("Show which shown", Shown(parts.which) and parts.which.text:GetText() == L["Show which"], parts.which.text:GetText())
parts.which:GetScript("OnClick")(parts.which)
n, h = Rows()
Check("Show which: only Kill streak listed", page.OwnOnly() and page.Shown("streak") and n == 1 and math.abs(h - 28) < 1,
	n .. " rows, " .. h .. " tall")
Check("Show which: now says Show all", parts.which.text:GetText() == L["Show all"], parts.which.text:GetText())
parts.which:GetScript("OnClick")(parts.which)
n = Rows()
Check("Show all: every top bar card again", not page.OwnOnly() and n == Cards("top"), n)
-- (Cut down, a row flashed that Show which hid: all shown again.)
parts.which:GetScript("OnClick")(parts.which)
local other
for _, item in ipairs(page.items) do
	if item.id ~= "streak" and ns.CardBase(item.id) == "danger" then other = item.id break end
end
page.list:Flash(other)
Check("a hidden row flashed: Show which let go, the row shown", not page.OwnOnly() and page.Shown(other), other)
db[ownKey] = wasOwn
page.PickSpot("top")
Check("...and nothing counted once it follows its type", not Shown(parts.own) and not Shown(parts.which), parts.own:GetText())

-- A row of another type flashed (found by search, moved): that type picked.
local rareId = ns.CardStyleUsers("rare")[1] and ns.CardStyleUsers("rare")[1].id
page.list:Flash(rareId)
RunTimers()
Check("a Rare row flashed from the top bar: Rare picked", page.Spot() == nil and page.Picked() == "rare" and
	page.Shown(rareId), tostring(page.Spot()) .. " " .. tostring(page.Picked()))

-- The screen center: Size, not Letterbox scale.
page.PickSpot("screen")
Check("screen center: Size shown, Letterbox scale hidden", Shown(parts.size) and not Shown(parts.scale))
n = Rows()
Check("screen center: the list holds its cards", n == Cards("screen"), n .. " vs " .. Cards("screen"))

-- All card types (the user, 2026-12-11: "select all ... if anything just to
-- change font"): every type in scope, Font alone, no chips, every tile lit.
local allGroup = page.spotGroups.all
Check("an All card types group shown after the others", Shown(allGroup))
page.PickSpot("all")
local types = 0
for _, tile in ipairs(page.tiles) do if Shown(tile) then types = types + 1 end end
local allCards = 0
for _, item in ipairs(page.items) do if item.id then allCards = allCards + 1 end end
Check("all: every type picked", page.Spot() == "all", tostring(page.Spot()))
Check("all: Font shown, no size row", Shown(parts.font) and not Shown(parts.scale) and not Shown(parts.size)
	and not Shown(parts.sizeName))
local chipsShown = 0
for _, chip in ipairs(parts.chips) do if Shown(chip) then chipsShown = chipsShown + 1 end end
Check("all: no type chips", chipsShown == 0, chipsShown .. " shown")
local lit = 0
for _, tile in ipairs(page.tiles) do if Shown(tile) and tile.inSpot then lit = lit + 1 end end
Check("all: every tile lit", lit == types, lit .. " of " .. types)
n = Rows()
Check("all: the list holds every card", n == allCards, n .. " vs " .. allCards)
local scopeText = parts.scope:GetText() or ""
Check("all: the header says every card type", scopeText:find(tostring(types), 1, true) ~= nil, scopeText)

-- A type moved to the top bar on the Card Types tab goes into its group.
-- (The groups follow the look as the cards draw it: Card Vision's look
-- under Enable Style, so that on here.)
local placeKey = ns.CardStyleKey("Place", "milestone")
local wasPlace, wasStyle = db[placeKey], db.styleGeneral
db.styleGeneral = true
print(("(Style on for the cards' look: %s)"):format(tostring(ns.StyleOn("cards"))))
db[placeKey] = "top"
page.PickSpot("top")
chips = table.concat(Chips(), ",")
Check("Milestone moved to the top bar: in its group", page.SpotOf("milestone") == "top" and
	chips:find(L["Milestone"], 1, true) ~= nil, chips)
db[placeKey], db.styleGeneral = wasPlace, wasStyle

-- A tile clicked: back to that one type.
page.tiles[1]:GetScript("OnClick")(page.tiles[1]) -- (the stand-in's Click runs no script)
Check("a tile clicked: that type, no spot", page.Spot() == nil and page.Picked() == page.tiles[1].style,
	tostring(page.Spot()) .. " " .. tostring(page.Picked()))

-- The card type dropdowns (a row's right-click menu, its Style drawer,
-- Starts from): the types under their spot's name, in the groups' order,
-- each type once and under its own spot (2026-12-11, the user: "group by
-- sections"); a subzone's "Follows" first, over every heading.
local SPOT_ORDER = { top = 1, bottom = 2, screen = 3, third = 4, banner = 5 }
local function CheckChoices(label, list)
	local seen, under, lastOrder, wrong, count = {}, nil, 0, {}, 0
	for i, choice in ipairs(list) do
		if choice.title then
			under = nil
			for key, name in pairs({ top = "Top bar", bottom = "Bottom bar", screen = "Screen center", third = "Lower third",
				banner = "Banner" }) do
				if choice.title == L[name] then under = key end
			end
			if not under or SPOT_ORDER[under] <= lastOrder then wrong[#wrong + 1] = "heading " .. tostring(choice.title) end
			lastOrder = under and SPOT_ORDER[under] or lastOrder
			if not list[i + 1] or list[i + 1].title then wrong[#wrong + 1] = "empty " .. tostring(choice.title) end
		elseif choice.value == "follow" then
			if i ~= 1 then wrong[#wrong + 1] = "Follows not first" end
		else
			count = count + 1
			if seen[choice.value] then wrong[#wrong + 1] = "twice " .. choice.value end
			seen[choice.value] = true
			if page.SpotOf(choice.value) ~= under then wrong[#wrong + 1] = choice.value .. " under " .. tostring(under) end
		end
	end
	Check(label .. ": every type once, under its spot, spots in order", #wrong == 0 and count == #ns.CARD_STYLES,
		#wrong > 0 and table.concat(wrong, "; ") or count .. " of " .. #ns.CARD_STYLES)
end
CheckChoices("danger's types", page.StyleChoices("danger"))
local child
for id, event in pairs(ns.CARD_BY_ID) do
	if event.parent then child = id break end
end
if child then
	local list = page.StyleChoices(child)
	Check(child .. ": Follows first", list[1] and list[1].value == "follow", list[1] and list[1].text)
	CheckChoices(child .. "'s types", list)
end
-- (The right-click menu as built: a heading row per spot, a radio per type.)
local menuItem = page.items[1]
if menuItem and menuItem.menu then
	local rows = {}
	local root = { padMenu = true,
		CreateTitle = function(_, text) rows[#rows + 1] = { title = text } end,
		CreateRadio = function(_, text) rows[#rows + 1] = { text = text } return {} end }
	local was = ns.ContextMenu
	ns.ContextMenu = function(_, build) build(nil, root) end
	menuItem.menu({})
	ns.ContextMenu = was
	local want = page.StyleChoices(menuItem.id)
	local same = #rows == #want
	for i = 1, #want do
		if not rows[i] or (rows[i].title or rows[i].text) ~= (want[i].title or want[i].text) then same = false end
	end
	Check("a row's right-click menu: the headings and types as the list", same, #rows .. " rows vs " .. #want)
else
	print("(No right-click menu here: no MenuUtil.CreateContextMenu stand-in)")
end
-- The Style tab's Editing dropdown: the same groups (2026-12-11, the user:
-- "update the dropdown in style to have groups"), no Follows.
ns.OpenOptions("Card Styles")
RunTimers()
if ns.cardStylesPicker then
	local list = ns.cardStylesPicker()
	Check("the Style tab's dropdown: no Follows", list[1] and list[1].title ~= nil, list[1] and (list[1].title or list[1].value))
	CheckChoices("the Style tab's dropdown", list)
else
	Check("the Style tab built", false, "no ns.cardStylesPicker")
end

for _, key in pairs(keys) do db[key] = "default" end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
