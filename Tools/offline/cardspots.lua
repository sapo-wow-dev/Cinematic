-- Card Vision's card types and their spots (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cardspots.lua [forever|retail] < /dev/null
-- 2026-12-11: the types sit in a spot each (Top bar, Screen center, Lower third, Banner).
-- 2026-12-26: Card Vision is one page of lines (Visions/CardsPage.lua): the types are Look's tiles, no headings.
-- What stays is each type's spot, and every type once. The page's own rows: Tools/offline/cardpage.lua.
-- PASS or FAIL per check. (Optional second argument: another .toc.)
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, arg and arg[2] or "CinematicDev.toc")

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
local page = ns.cardPages and ns.cardPages["Card Vision"]
if not page then
	Check("the page built", false, "no page")
	os.exit(1)
end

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

-- Look's tiles: the ten, then every type once; a card that follows another has "Same as" first.
local function Tiles()
	local seen, count, follow = {}, 0, nil
	for value, tile in pairs(page.tiles.made) do
		if tile:IsShown() then
			if value == "follow" then follow = true else count = count + 1 end
			seen[value] = true
		end
	end
	return seen, count, follow
end
page.Go("card", "combatIn")
page.Open(page.lookLine, true)
local seen, count, follow = Tiles()
Check("Look opens on ten types, its own there", count == 10 and seen.danger and not follow, count)
page.tiles.all = true
page.Layout()
seen, count = Tiles()
local missing
for _, style in ipairs(ns.CARD_STYLES) do if not seen[style.id] then missing = style.id end end
Check("More looks: every type", count == #ns.CARD_STYLES and not missing, missing or count)
page.tiles.all = nil
db.cardBase_combatIn = "film"
page.Go("card", "zone")
page.Go("card", "combatIn")
page.Open(page.lookLine, true)
seen = Tiles()
Check("a type past the ten picked: it's shown", seen.film)
db.cardBase_combatIn = "danger"
page.Go("card", "subzone")
page.Open(page.lookLine, true)
count, follow = select(2, Tiles())
Check("a card that follows another: Same as is there", follow, count)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
