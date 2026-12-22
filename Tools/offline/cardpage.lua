-- Card Vision's one screen (dev tool, offline, Lua 5.1 via
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cardpage.lua [forever|retail] < /dev/null
-- Every card picked, both "Only this card" and "All <type> cards", Fine-tune
-- open and shut, All cards and Gains: no errors; a change writes the card's
-- setting or its card type's by what's picked; the old pages' names open what
-- they showed. PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, arg and arg[2] or "CinematicDev.toc")
GetClockTime = function() return 12, 0 end -- luacheck: ignore 111 (the stand-in's gives a table: Time of day's card)

local queue = {}
C_Timer.After = function(_, fn) queue[#queue + 1] = fn end -- luacheck: ignore 122 (the stand-in's timer)
local function RunTimers()
	for _ = 1, 10 do
		local now = queue
		if #now == 0 then return end
		queue = {}
		for _, fn in ipairs(now) do
			local ok, err = pcall(fn)
			if not ok then print("FAIL timer: " .. tostring(err)) end
		end
	end
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
db.cards = true
ns.MakeLazyPages("cardpage")
ns.OpenOptions("Card Vision")
RunTimers()
local page = ns.cardEventsPage
if not page then
	Check("the page built", false, "no ns.cardEventsPage")
	os.exit(1)
end

local bad = {}
for _, event in ipairs(ns.CARD_EVENTS) do
	-- (Time of day's sample reads the tint's clock, which the stand-in can't give.)
	if event.id == "time" then event = { id = "combatIn" } end
	for _, scope in ipairs({ "one", "all" }) do
		for _, fine in ipairs({ true, false }) do
			local ok, err = pcall(function()
				page.Pick(event.id)
				page.SetScope(scope)
				page.Fine(fine)
				RunTimers()
			end)
			if not ok then bad[#bad + 1] = event.id .. " " .. scope .. ": " .. tostring(err) end
		end
	end
end
Check("every card shows, both ways", #bad == 0, bad[1])
for _, id in ipairs({ "all", "gains" }) do
	local ok, err = pcall(function() page.Pick(id) RunTimers() end)
	Check(id .. " shows", ok and page.Picked() == id, err)
end
-- Gains' page as every card's (2026-12-21): rounded cards, a Position row, the shared Test.
page.Pick("gains")
RunTimers()
Check("Gains: its page is up and the card's isn't", page.gains:IsShown() and not page.preview:IsShown())
Check("Gains: Test is the page's own, shown", page.test:IsShown())
Check("Gains: a stage over it, as a card's", page.gainsStage:IsShown() and page.gainsStage.themeSlice ~= nil)
Check("Gains: two rounded cards (what it shows, its chat)", #page.gainsBoxes == 2 and page.gainsBoxes[1].themeSlice ~= nil
	and page.gainsBoxes[2].themeSlice ~= nil)
Check("Gains: its Position row is a rounded card with Move and Default", page.gainsSpot.themeSlice ~= nil
	and page.gainsSpot.moveButton ~= nil and page.gainsSpot.backButton ~= nil)
page.Pick("all")
RunTimers()
Check("another page: Gains' is away", not page.gains:IsShown())

-- A change writes what the segment says.
page.Pick("combatIn")
page.SetScope("one")
page.FieldOf("cardSize").set(50)
Check("only this card: its own", db[ns.CardKey("Size", "combatIn")] == 50 and db[ns.CardStyleKey("Size", "danger")] == "default")
page.SetScope("all")
page.FieldOf("cardSize").set(40)
Check("all cards: the card type's", db[ns.CardStyleKey("Size", "danger")] == 40 and db[ns.CardKey("Size", "combatIn")] == 50)
Check("...and shows it", page.FieldOf("cardSize").get() == 40, page.FieldOf("cardSize").get())

for old, want in pairs({ ["Card Styles"] = { "combatIn", "all" }, ["Card Style"] = { "combatIn", "one" },
	["Card General"] = { "all" }, ["Card Gains"] = { "gains" } }) do
	page.Pick("combatIn")
	ns.OpenOptions(old)
	RunTimers()
	Check(old .. " opens its part", page.Picked() == want[1] and (not want[2] or page.Scope() == want[2]),
		page.Picked() .. " " .. page.Scope())
end
ns.CardEventFlash("reputation")
Check("a flashed card is picked", page.Picked() == "reputation", page.Picked())

-- A group's page: every group opens (Fine-tune open and shut), a change goes to
-- every card in it, the Sleeping bag line (a line of its own) left out.
page.SetScope("one")
local badGroups = {}
for _, name in ipairs({ "Combat", "Bosses and rares", "Places and travel", "Your story", "Progress", "Player vs. player" }) do
	for _, fine in ipairs({ true, false }) do
		local ok, err = pcall(function()
			page.PickGroup(name)
			page.Fine(fine)
			RunTimers()
		end)
		if not ok then badGroups[#badGroups + 1] = name .. ": " .. tostring(err) end
	end
end
Check("every group opens", #badGroups == 0, badGroups[1])
page.PickGroup("Places and travel")
local cards = page.Targets()
local sawBag
for _, id in ipairs(cards) do if id == "sleepBag" then sawBag = true end end
Check("a group's cards: not the Sleeping bag", #cards >= 6 and not sawBag, #cards)
page.FieldOf("cardSize").set(77)
local all77 = true
for _, id in ipairs(cards) do if db[ns.CardKey("Size", id)] ~= 77 then all77 = false end end
Check("a group change goes to every card in it", all77)
Check("...and the Sleeping bag's is left", db[ns.CardKey("Size", "sleepBag")] ~= 77)
Check("a group page: the group's name is picked", page.Group() == "Places and travel" and page.Picked() == "group")
page.Pick("combatIn")
Check("a card picked leaves the group", page.Group() == nil and page.Picked() == "combatIn")

-- The search and the filter narrow the list; a group's heading goes with its last card.
local function Shown()
	local n = 0
	for _, row in ipairs(page.rows) do if row:IsShown() and row.id ~= "all" then n = n + 1 end end
	return n
end
local every = Shown()
page.Find("flight")
Check("search: flight gives its two cards", Shown() == 2, Shown())
Check("...under one heading", page.heads["Places and travel"]:IsShown() and not page.heads["Combat"]:IsShown())
page.Find("danger")
Check("search by card type (danger)", Shown() >= 4 and page.rows[1]:IsShown() == false, Shown())
page.Find("progress")
Check("search by group (progress)", Shown() >= 9, Shown())
page.Find("zzz")
Check("search with no match: none", Shown() == 0, Shown())
page.Find("")
Check("search cleared: every card", Shown() == every, Shown())
page.Filter("group", "Combat")
Check("filter: one group", Shown() == 8, Shown())
page.Filter("look", "danger")
Check("filter: one card type", Shown() >= 4 and Shown() < every, Shown())
page.Find("flight")
Check("filter and search together", Shown() == 0, Shown())
page.Find("")
page.Filter(nil)
Check("filter off: every card", Shown() == every, Shown())

-- "All <Look> cards" narrows the list to them; "Only this card" opens it again (2026-12-21).
page.Pick("combatIn")
page.SetScope("one")
page.one:GetScript("OnClick")(page.one)
page.all:GetScript("OnClick")(page.all)
local now = page.FilterNow()
Check("all cards: the filter is the card's look", now ~= nil and now[1] == "look" and now[2] == ns.CardBase("combatIn"))
Check("all cards: the list is narrowed to them", Shown() >= 2 and Shown() < every, Shown())
Check("all cards: the card's own Look says its type, not a picker", page.lookType:IsShown() and not page.look:IsShown()
	and page.lookType:GetText() ~= "")
page.one:GetScript("OnClick")(page.one)
Check("only this card: the list opens again", page.FilterNow() == nil and Shown() == every, Shown())
Check("the Type card is rounded and holds the picker", page.typeBox.themeSlice ~= nil and page.look:GetParent() == page.typeBox)
Check("only this card: its Look is the picker again", page.look:IsShown() and not page.lookType:IsShown())
page.Filter("group", "Combat")
page.all:GetScript("OnClick")(page.all)
page.one:GetScript("OnClick")(page.one)
Check("all, then only this card: no filter left", page.FilterNow() == nil)
page.Filter(nil)
page.Find("zzz")
ns.CardEventFlash("arrival")
Check("a flashed card lets go of the search", page.Picked() == "arrival" and page.rows.arrival:IsShown())
page.Find("")

-- The pickers: the filter's, then Position, Color, Animation on a card, and Position on a group.
page.OpenFilter(page.filterButton)
local spec = ns.CardPickerOpen()
Check("the filter's picker opens: groups and card types", spec and #spec.columns == 2 and #spec.columns[1].items == 6, spec and #spec.columns)
spec.pick(spec.columns[1].items[1].value)
ns.CardPickerClose()
Check("...a pick narrows the list", Shown() == 8, Shown())
page.Filter(nil)
page.Pick("combatIn")
page.SetScope("one")
RunTimers()
local choosers = page.looks.card.grid.choosers
local function Open(label)
	choosers[label]:GetScript("OnClick")(choosers[label])
	return ns.CardPickerOpen()
end
for _, label in ipairs({ "Position", "Color", "Animation" }) do
	local picked = Open(label)
	Check(label .. ": its picker opens", picked ~= nil and #picked.columns[1].items >= 5, picked and #picked.columns[1].items)
	if picked then
		picked.try(picked.columns[1].items[2].value)
		picked.try(nil)
		ns.CardPickerClose()
	end
end
local position = Open("Position")
position.pick("bottom")
ns.CardPickerClose()
Check("Position: a pick writes this card's place", db[ns.CardKey("Place", "combatIn")] == "bottom", db[ns.CardKey("Place", "combatIn")])
-- (From check.lua's old Card grid: Banner is a style, and Top off a banner puts the style back to title.)
position = Open("Position")
position.pick("banner")
ns.CardPickerClose()
Check("Position: Banner writes the banner style", db[ns.CardKey("Style", "combatIn")] == "banner", db[ns.CardKey("Style", "combatIn")])
position = Open("Position")
position.pick("top")
ns.CardPickerClose()
Check("Position: Top off a banner puts the style back to title and the place to top",
	db[ns.CardKey("Style", "combatIn")] == "title" and db[ns.CardKey("Place", "combatIn")] == "top",
	tostring(db[ns.CardKey("Style", "combatIn")]) .. "/" .. tostring(db[ns.CardKey("Place", "combatIn")]))
position = Open("Position")
position.pick("bottom")
ns.CardPickerClose()
local anim = Open("Animation")
anim.pick("slam")
ns.CardPickerClose()
Check("Animation: a pick writes this card's", db[ns.CardKey("Anim", "combatIn")] == "slam")
local color = Open("Color")
color.pick(color.columns[1].items[3].value)
ns.CardPickerClose()
Check("Color: a pick writes this card's color", math.abs((db[ns.CardKey("R", "combatIn")] or 0) - 0.89) < 0.01)
page.PickGroup("Combat")
local gp = Open("Position")
gp.pick("screen")
ns.CardPickerClose()
local allScreen = true
for _, id in ipairs(page.Targets()) do if db[ns.CardKey("Place", id)] ~= "screen" then allScreen = false end end
Check("Position on a group: a pick goes to every card", allScreen)
Check("the picker is closed after", ns.CardPickerOpen() == nil)
page.Pick("combatIn")

-- (2026-12-21: no sharp corners: the list's panels, its one pick box, the buttons and the preview.)
page.Find("")
page.Filter(nil)
local panelsShown, flatPanels = 0, 0
for _, panel in pairs(page.panels) do
	if panel:IsShown() then
		panelsShown = panelsShown + 1
		if not panel.themeSlice then flatPanels = flatPanels + 1 end
	end
end
Check("a panel for each of the 6 groups and All cards (7)", panelsShown == 7, panelsShown)
Check("...each of them rounded", flatPanels == 0, flatPanels)
local pickedRow
for _, row in ipairs(page.rows) do if row.id == "combatIn" then pickedRow = row end end
Check("one pick box, on the picked row", page.pickBox.row == pickedRow and page.pickBox:IsShown())
for name, frame in pairs({ filterButton = page.filterButton, test = page.test, one = page.one, all = page.all,
	scopeBar = page.scopeBar, panelBox = page.panelBox, preview = page.preview }) do
	Check("rounded: " .. name, frame.themeSlice ~= nil)
end
page.Find("flight")
local left = 0
for _, panel in pairs(page.panels) do if panel:IsShown() then left = left + 1 end end
Check("search flight: one panel left", left == 1, left)
page.Find("")
Check("search cleared: the pick box is back on its row", page.pickBox.row == pickedRow)

-- (2026-12-21: Fine-tune, Show in and Sounds as folded cards of their own.)
page.Pick("combatIn")
page.SetScope("one")
page.Fine(false)
page.ShowIn(false)
page.Sounds(false)
RunTimers()
Check("Fine-tune, Show in and Sounds are rounded cards", page.fineBox.themeSlice ~= nil and page.shows.themeSlice ~= nil
	and page.soundsBox.themeSlice ~= nil and page.optionsBox.themeSlice ~= nil)
Check("Sounds starts shut: its rules hidden, its card shown", not page.sounds:IsShown() and page.soundsBox:IsShown())
Check("Fine-tune starts shut and has a card of its own", page.fineBox:IsShown())
Check("Show in's row starts shut", not page.Drawers.combatIn:IsShown())
Check("Show in's pill says Always (the default) or Set below", page.showPill.text:GetText() == "Always"
	or page.showPill.text:GetText() == "Set below", page.showPill.text:GetText())
page.Sounds(true)
RunTimers()
Check("Sounds opened: its rules show", page.sounds:IsShown())
Check("Sounds says what's in it: a + or - on its name", (page.soundsHead.label:GetText() or ""):find("^%- ") ~= nil,
	page.soundsHead.label:GetText())
page.Pick("zone")
RunTimers()
Check("another card: Sounds is shut again", not page.sounds:IsShown())
Check("its name says + again", (page.soundsHead.label:GetText() or ""):find("^%+ ") ~= nil, page.soundsHead.label:GetText())
page.ShowIn(true)
RunTimers()
Check("Show in opened: its row shows", page.Drawers.zone:IsShown())
page.Pick("combatIn")
RunTimers()
Check("another card: Show in is shut again", not page.Drawers.combatIn:IsShown())
db["tabOn:Card:combatIn:sounds"] = false
page.Sounds(true)
RunTimers()
Check("Sounds off: shut whatever was asked, and it says Off", not page.sounds:IsShown()
	and page.soundsHead.summary:GetText() == "Off", page.soundsHead.summary:GetText())
db["tabOn:Card:combatIn:sounds"] = true
Check("rule counts: Entering combat has some, a card with no list none", (ns.CardSoundCount("combatIn") or 0) > 0
	and ns.CardSoundCount("nosuchcard") == nil, tostring(ns.CardSoundCount("combatIn")))
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
