-- Card Vision's one page (Visions/CardsPage.lua, 2026-12-26; dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/many.py --clients cardpage
-- Every card's page, its Look, Sound and + More: no errors. Every setting there is a row or a Reset for. A change is the
-- card's own, and gone once it says what its type does; "All <type> cards", "All <group> cards" and Reset; a look's own
-- Reset; the five spots, by button and by a drag; the old pages' names; the switches; Gains; nothing runs at rest.
-- PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, arg and arg[2] or "CinematicDev.toc")
_G.GetGameTime = function() return 12, 0 end -- (the stand-in's gives a table: Time of day's card)
_G.GetCoinTextureString = function(money) return ("%dg"):format(math.floor(money / 10000)) end
local queue = {}
C_Timer.After = function(_, fn) queue[#queue + 1] = fn end -- luacheck: ignore 122 (the stand-in's timer)
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local function RunTimers()
	for _ = 1, 10 do
		local now = queue
		if #now == 0 then return end
		queue = {}
		for _, fn in ipairs(now) do
			local ok, err = pcall(fn)
			if not ok then Check("a timer", false, err) end
		end
	end
end
local db = ns.db
db.visions, db.cards, db.styleGeneral = true, true, true
ns.MakeLazyPages("cardpage")
ns.OpenOptions("Card Vision")
RunTimers()
local P = ns.cardPages and ns.cardPages["Card Vision"]
if not P then
	Check("the page built", false)
	os.exit(1)
end
local function Value(field, id) return db[ns.CardKey(field, id)] end
local function TypeValue(field, style) return db[ns.CardStyleKey(field, style)] end
local function Clean()
	for key, value in pairs(ns.DEFAULTS) do if key:find("^card") and type(value) ~= "table" then db[key] = value end end
end
local function Set(field, id, value) db[ns.CardKey(field, id)] = value end

-- Every card, every part of its page.
local bad = {}
local function Try(what, fn)
	local ok, err = pcall(fn)
	if not ok then bad[#bad + 1] = what .. ": " .. tostring(err) end
end
for _, event in ipairs(ns.CARD_EVENTS) do
	Try(event.id, function() P.Go("card", event.id) end)
	Try(event.id .. " More", function() P.Go("card", event.id, true) end)
	Try(event.id .. " Look", function() P.Open(P.lookLine, true) end)
	if ns.CardSoundCount(event.id) then Try(event.id .. " Sound", function() P.Open(P.soundLine, true) end) end
	Try(event.id .. " tried", function()
		P.Point(nil, { Style = "banner" })
		P.Point(nil, { Base = "danger" })
		P.Point(nil, nil)
	end)
	Try(event.id .. " pointed at on home", function()
		P.Go("home")
		P.Point(event.id, nil)
	end)
end
for i, line in ipairs(P.groupLines) do Try("group " .. i, function() P.Go("home") P.Open(line, true) end) end
Try("Gains", function() P.Go("gains") end)
Try("a card the other client has", function() P.Go("card", "nosuchcard") end)
Check("every card's page, Look, Sound, More and home opens", #bad == 0, bad[1])
Check("a card this client hasn't: home", P.View() == "home")

-- Every setting: what the page records (its Reset, search and profiles go by it).
local settings = ns.PageSettings()["Card Vision"]
local missing = {}
local function Has(key) if ns.DEFAULTS[key] ~= nil and settings.keys[key] == nil then missing[#missing + 1] = key end end
for _, field in ipairs(ns.CARD_FIELDS) do
	Has(ns.CardKey(field[1]))
	for _, style in ipairs(ns.CARD_STYLES) do Has(ns.CardStyleKey(field[1], style.id)) end
	for _, event in ipairs(ns.CARD_EVENTS) do Has(ns.CardKey(field[1], event.id)) end
end
for _, event in ipairs(ns.CARD_EVENTS) do
	for _, key in ipairs({ event.on, "cardBase_" .. event.id, "cardAlways_" .. event.id, "cardFight_" .. event.id,
		"cardSounds_" .. event.id, "cardSouls_" .. event.id, "tabOn:Card:" .. event.id .. ":sounds" }) do Has(key) end
	if (settings.rows.combatShow or {})["card:" .. event.id] == nil then missing[#missing + 1] = event.id .. "'s Show in" end
end
for key in ([[cards combatSounds cardTimeSounds combatCueVolume cardClearChat cardNotchClear cardDepartureLeatrix cardDepartureLeatrixHide
	cardThirdX cardThirdY gainsCard gainsItems gainsMoney gainsSkill gainsRep gainsXP gainsQuality gainsHideChat
	combatTextIn combatTextOut combatTextPvp combatMinFight combatBossPull combatBossTarget combatBossNear combatBossSub
	storyZoneTerritory timeOfDayMessage storyZoneGap storyZoneNotFlying storyRecapHeading storyRecapDelay storyRecapUnder
	storyRecapZone storyRecapPlayed storyRecapQuests storyRecapLevel storyRecapBosses storyRecapDeaths storyRecapGold
	storyRecapIcons cardDuelAsk cardDuelAsked cardDuelStart cardDuelResult duelTextStart duelTextWon duelTextLost
	deathBannerStyle deathBannerText cardDepartureLine cardDepartureLinePlace cardDepartureLineEdges cardDepartureClock
	bossDownWords bossDownText felledWords felledText revivedWords revivedText]]):gmatch("%S+") do Has(key) end
if client == "forever" then
	for key in ("cardBoatLine cardBoatCountdown cardPetAbilityYou cardPetAbilityPet"):gmatch("%S+") do Has(key) end
end
Check("every setting the old tabs had is on it", #missing == 0, table.concat(missing, " ", 1, math.min(6, #missing)))

-- A change: the card's own, none once it's what it shows without one.
Clean()
P.Go("card", "combatIn", true)
local function Row(field)
	for _, card in ipairs(P.cards) do
		for _, row in ipairs(card.frame:IsShown() and card.lines or {}) do
			if row:IsShown() and row.ownFields and row.ownFields[1] == field then return row end
		end
	end
end
local hold = Row("Hold").slider
local shipped = ns.CardRaw("combatIn", "Hold")
local function Slide(slider, value) slider:SetValue(value) slider:GetScript("OnValueChanged")(slider, value, true) end
Check("nothing changed: no Also change line", not P.also.list.frame:IsShown())
Slide(hold, 5)
RunTimers()
Check("a slider writes this card's own", Value("Hold", "combatIn") == 5 and TypeValue("Hold", "danger") == "default", Value("Hold", "combatIn"))
ns.lowHealthKit.Refresh()
P.Layout()
Check("...and Also change comes up", P.also.list.frame:IsShown())
Slide(hold, shipped)
RunTimers()
Check("back at what it shows without one: none of its own", Value("Hold", "combatIn") == ns.DEFAULTS[ns.CardKey("Hold", "combatIn")], Value("Hold", "combatIn"))

-- "All <type> cards".
Clean()
Set("Hold", "combatIn", 7)
Set("Hold", "combatPvp", 2)
P.Go("card", "combatIn")
P.ToType()
Check("All type: on the type, off the card", TypeValue("Hold", ns.CardBase("combatIn")) == 7 and Value("Hold", "combatIn") == "default")
Check("...the card shows it still", ns.CardRaw("combatIn", "Hold") == 7)
Check("...a card with its own keeps it", ns.CardRaw("combatPvp", "Hold") == 2)
P.Open(P.lookLine, true)
Check("Reset <type> comes up with the type changed", P.resetType:IsShown())
P.resetType:GetScript("OnClick")(P.resetType)
Check("...and puts it back", TypeValue("Hold", ns.CardBase("combatIn")) == "default" and not P.resetType:IsShown())
-- (A card that follows one with its own: off the card, it would show that one's. It keeps its own.)
Clean()
db.cardBase_subzone = "follow"
Set("Hold", "zone", 2)
Set("Hold", "subzone", 9)
P.Go("card", "subzone")
P.ToType()
Check("All type on a card that follows another: it shows the same", ns.CardRaw("subzone", "Hold") == 9, ns.CardRaw("subzone", "Hold"))

-- "All <group> cards", and Reset.
Clean()
Set("Size", "zone", 77)
P.Go("card", "zone")
P.ToGroup()
local all, n = true, 0
for _, event in ipairs(ns.CARD_EVENTS) do
	if event.group == "Places" and event.id ~= "sleepBag" then
		n = n + 1
		all = all and ns.CardRaw(event.id, "Size") == 77
	end
end
Check("All group: every card in it", all and n >= 5, n)
-- (Places and Travel are two groups since 2026-12-27.)
local travel, rides = true, 0
for _, event in ipairs(ns.CARD_EVENTS) do
	if event.group == "Travel" then
		rides = rides + 1
		travel = travel and Value("Size", event.id) == ns.DEFAULTS[ns.CardKey("Size", event.id)]
	end
end
Check("...not Travel's cards", travel and rides >= 2, rides)
if ns.CARD_BY_ID.sleepBag then Check("...not the Sleeping bag", Value("Size", "sleepBag") == ns.DEFAULTS[ns.CardKey("Size", "sleepBag")]) end
P.ResetCard()
Check("Reset: this card's off, the others' kept", Value("Size", "zone") == ns.DEFAULTS[ns.CardKey("Size", "zone")] and ns.CardRaw("rested", "Size") == 77 and ns.CardRaw("subzone", "Size") == 77
	and not P.also.list.frame:IsShown())

-- The five spots.
Clean()
for _, id in ipairs({ "zone", "combatIn", "revived" }) do
	for _, spot in ipairs({ "bottom", "banner", "third", "screen", "top" }) do
		P.Go("card", id)
		P.spotButtons[spot]:GetScript("OnClick")(P.spotButtons[spot])
		local style, place = ns.CardRaw(id, "Style"), ns.CardRaw(id, "Place")
		Check(id .. " to " .. spot, spot == "banner" and style == "banner" or spot ~= "banner" and place == spot and style ~= "banner", place .. " " .. style)
	end
end
Check("Revived, moved: no longer raised", ns.CardRaw("revived", "OffsetY") == 0, ns.CardRaw("revived", "OffsetY"))
Clean()
P.Go("card", "revived")
P.PutSpot("banner")
Check("Revived where it is: as high as it comes", Value("OffsetY", "revived") == ns.DEFAULTS[ns.CardKey("OffsetY", "revived")],
	Value("OffsetY", "revived"))
-- (And by a drag: the pointer let go over each.)
local mouse = { 0, 0 }
_G.GetCursorPosition = function() return mouse[1], mouse[2] end
local picture = P.stage:GetParent()
rawset(picture, "GetEffectiveScale", function() return 1 end)
rawset(picture, "GetLeft", function() return 100 end)
rawset(picture, "GetTop", function() return 700 end)
local mover
for _, child in ipairs({ picture:GetChildren() }) do
	if child:GetScript("OnUpdate") and child ~= P.stage then mover = child end
end
for spot, at in pairs({ top = { 280, 12 }, bottom = { 280, 210 }, third = { 230, 160 }, screen = { 280, 100 }, banner = { 520, 110 } }) do
	Clean()
	P.Go("card", spot == "top" and "zone" or "combatIn")
	mouse[1], mouse[2] = 100 + 150, 700 - 150
	P.grab:GetScript("OnDragStart")(P.grab)
	mouse[1], mouse[2] = 100 + at[1], 700 - at[2]
	if mover then mover:GetScript("OnUpdate")(mover, 0.02) end
	P.grab:GetScript("OnDragStop")(P.grab)
	local id = P.cardNow()
	Check("dragged to " .. spot, mover and P.SpotOfCard() == spot, ns.CardRaw(id, "Place") .. " " .. ns.CardRaw(id, "Style"))
end
Check("let go: nothing runs", not mover or not mover:IsShown())

-- A color, a look, a tried look saves nothing.
Clean()
P.Go("card", "combatIn")
P.dots[4]:GetScript("OnClick")(P.dots[4])
Check("a color dot: this card's color", math.abs(Value("R", "combatIn") - 0.35) < 0.01 and Value("B", "combatIn") == 1)
P.Point(nil, { Size = 200 })
P.Point(nil, nil)
Check("a look tried saves nothing", Value("Size", "combatIn") == "default")
P.Open(P.lookLine, true)
P.tiles.made.headline:GetScript("OnClick")(P.tiles.made.headline)
Check("a look picked: the card's type", db.cardBase_combatIn == "headline")

-- The old pages' names, and links.
Clean()
for old, want in pairs({ ["Card Styles"] = "home", ["Card General"] = "home", ["Card Gains"] = "gains", ["Card Style"] = "card",
	["Card Settings"] = "card", ["Card Sounds"] = "card" }) do
	P.Go("card", "combatIn")
	ns.OpenOptions(old)
	RunTimers()
	Check(old .. " opens its part", P.View() == want, P.View())
end
P.Go("home")
ns.OpenCardSettings("death")
RunTimers()
Check("a link opens its card", select(2, P.View()) == "death" and P.View() == "card")
ns.CardEventFlash("reputation")
Check("a flashed card is open", select(2, P.View()) == "reputation")

-- Switches: a group's, one that needs another, the page's.
P.Go("home")
local combat = P.groupLines[1]
P.Open(combat, true)
local function AllCombat(on)
	for _, event in ipairs(combat.group.all) do if db[event.on] ~= on then return false end end
	return true
end
combat.switch:GetScript("OnClick")(combat.switch)
if not AllCombat(true) then combat.switch:GetScript("OnClick")(combat.switch) end
Check("a group's switch: every card on", AllCombat(true))
combat.switch:GetScript("OnClick")(combat.switch)
Check("...and off", AllCombat(false))
combat.switch:GetScript("OnClick")(combat.switch)
db.storyZoneCard = false
P.Go("card", "subzone")
Check("Subzone with Zone off: held", P.cover:IsShown() and P.cover.why ~= nil, P.cover.why)
db.storyZoneCard = true
ns.lowHealthKit.Refresh()
P.Go("card", "subzone")
Check("...let go with it on", not P.cover:IsShown())
P.headSwitch:GetScript("OnClick")(P.headSwitch)
Check("its own switch, under the picture", db.storyZoneSubzones == false and P.cover:IsShown())
P.headSwitch:GetScript("OnClick")(P.headSwitch)

-- A card's sound: silent without its rules touched.
P.Go("card", "combatIn")
local rules = db.combatSounds
P.soundLine.switch:GetScript("OnClick")(P.soundLine.switch)
Check("Sound's switch: this card's alone, its rules kept", db["tabOn:Card:combatIn:sounds"] == false
	and db["tabOn:Card:combatOut:sounds"] ~= false and db.combatSounds == rules)
P.soundLine.switch:GetScript("OnClick")(P.soundLine.switch)
Check("rule counts: Entering combat has some, a card with no list none", (ns.CardSoundCount("combatIn") or 0) > 0
	and ns.CardSoundCount("nosuchcard") == nil, tostring(ns.CardSoundCount("combatIn")))
-- (The Dungeon cleared card as a souls banner: that has a look of its own, so none is offered.)
P.Go("card", "cleared")
Check("Dungeon cleared as a souls banner: no look lines", not P.look.frame:IsShown() and P.mine.frame:IsShown())

-- Gains: Move, Reset, and leaving puts it down.
P.Go("gains")
P.moveGains:GetScript("OnClick")(P.moveGains)
Check("Gains: Move", ns.Gains.State().moving and true or false)
-- (B253: the picture's line is where the real one comes up, and follows a drag at once.)
local RealSpot, spotNow = ns.Gains.Spot, nil
ns.Gains.Spot = function() return spotNow[1] * UIParent:GetWidth(), spotNow[2] * UIParent:GetHeight(), spotNow[3] end
-- (The stand-in's screen is 100 x 20.)
local realWidth, realHeight = UIParent.GetWidth, UIParent.GetHeight
UIParent.GetWidth, UIParent.GetHeight = function() return 1365 end, function() return 768 end -- luacheck: ignore 122
local putX, putY, putScale
P.gainsLine.SetPoint = function(_, _, _, _, x, y) putX, putY = x, y end
P.gainsLine.SetScale = function(_, k) putScale = k end
for _, case in ipairs({ { 0.5, 0.5, "yours" }, { 0.95, 0.9, "yours" }, { 0.6, 0.01, "left" }, { 0.99, 0.01, "gamepad" }, { 0.7, 0.3, "above" } }) do
	spotNow = case
	ns.Gains.placed()
	local x, y = putX * putScale / ns.CARD_WIDTH, putY * putScale / 220
	Check(("Gains' picture: %s at %.2f, %.2f"):format(case[3], case[1], case[2]), math.abs(x - case[1]) < 0.02
		and (case[3] == "left" or case[3] == "gamepad" or math.abs(y - case[2]) < 0.05) and y > 0 and y < 1, ("%.2f, %.2f"):format(x, y))
end
ns.Gains.Spot = RealSpot
UIParent.GetWidth, UIParent.GetHeight = realWidth, realHeight -- luacheck: ignore 122
P.Go("home")
Check("...put down on leaving", not ns.Gains.State().moving)
-- The picture's bars are always up: a top bar card is in them, big enough to read, whatever your letterbox (qa26d: with
-- it off, Revived was drawn low on the left; with it on, its words were 3 tall).
for _, on in ipairs({ true, false }) do
	ns.db.letterboxPage, ns.db.letterbox = on, on
	P.Go("card", "revived")
	P.PutSpot("top")
	local cue = P.stage.cue
	Check(("letterbox %s: the picture's top bar card is in the bar"):format(on and "on" or "off"),
		cue.barSide == "TOP" and cue.barSize >= 11, tostring(cue.barSide) .. " " .. tostring(cue.barSize))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
