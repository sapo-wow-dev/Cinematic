-- Card Vision's card types and their spots (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cardspots.lua [forever|retail] < /dev/null
-- 2026-12-11: the types sit in a spot each (Top bar, Screen center, Lower third, Banner), and the
-- type dropdowns list them under their spot's name, each type once, in the spots' order.
-- 2026-12-21: Card Vision is one screen (Visions/CardsPage.lua). The spot groups, the panel's header
-- and chips and "Show which" went with the Events tab; what stays is each type's spot and the types'
-- grouping in the Type picker. The page's own rows are checked in Tools/offline/cardpage.lua.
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

local db = ns.db
db.cards = true
ns.MakeLazyPages("cardspots")
ns.OpenOptions("Card Vision")
RunTimers()
local page = ns.cardEventsPage
if not page then
	Check("the page built", false, "no ns.cardEventsPage")
	os.exit(1)
end
page.Pick("danger")

-- Each shipped type in its spot.
local WANT = { danger = "top", respite = "top", ticker = "top", triumph = "top", place = "third",
	milestone = "screen", rare = "screen", headline = "screen", victory = "banner", death = "banner" }
for style, spot in pairs(WANT) do
	Check(style .. " in " .. spot, page.SpotOf(style) == spot, page.SpotOf(style))
end

-- A type moved to the top bar is in that spot.
local placeKey = ns.CardStyleKey("Place", "milestone")
local wasPlace, wasStyle = db[placeKey], db.styleGeneral
db.styleGeneral = true
db[placeKey] = "top"
Check("Milestone moved to the top bar: its spot follows", page.SpotOf("milestone") == "top", page.SpotOf("milestone"))
db[placeKey], db.styleGeneral = wasPlace, wasStyle

-- The card type choices (the Type picker, a row's Starts from): the types under their spot's name, in
-- the spots' order, each type once and under its own spot; a card that follows another has "Follows" first.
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

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
