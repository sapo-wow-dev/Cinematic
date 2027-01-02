-- The Addons page's judgment: finds sorted (Ready, Not sure, folded), guesses that ignore the addon's own name,
-- the row you pick, and what an addon's update brought or took away (FrameGuess.lua, UI/AddonsPage.lua):
--   python -I Tools/offline/run.py Tools/offline/addonsmart.lua [forever|retail] < /dev/null
-- PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local db = ns.db
rawset(_G, "UIPanelWindows", {})
rawset(UIParent, "GetWidth", function() return 1920 end)
rawset(UIParent, "GetHeight", function() return 1080 end)
db.handleFrames, db.handleAddonFrames = true, true
local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(got) .. (ok and "" or ", wanted " .. tostring(want)) .. ")")
end

local names = { "BagSync", "Helped", "Plain", "Sue", "SueA", "SueB" }
local versions = { BagSync = "1.0", Helped = "1.0", Sue = "1.0", SueA = "1.0" }
local up = {}
for _, name in ipairs(names) do up[name] = true end
local loadedWas = ns.AddOnLoaded
ns.AddOnLoaded = function(name) return up[name] or loadedWas(name) end
C_AddOns = C_AddOns or {}
C_AddOns.GetNumAddOns = function() return #names end
C_AddOns.GetAddOnInfo = function(i) local n = type(i) == "number" and names[i] or i return n, n, "", true, nil, "INSECURE" end
C_AddOns.GetAddOnDependencies = function(name) if name == "SueA" or name == "SueB" then return "Sue" end end
C_AddOns.GetAddOnMetadata = function(name, field) return field == "Version" and versions[name] or nil end
table.insert(ns.ADDON_FRAMES, { addon = "Helped", key = "helped", label = "Helped frame", short = "Helped frame", about = "a test's",
	names = { "HelpedMain", "HelpedNeverMade" }, patterns = { "^HelpedCell%d+$" } })
table.insert(ns.ADDON_FRAMES, { addon = "SueA", key = "sueA", label = "SueA frame", short = "SueA frame", about = "a test's", names = { "SueAMain" } })

-- frames an addon made (the global says who, as in the game)
local maker = {}
_G.issecurevariable = function(a, b)
	local name = b or a
	if maker[name] then return false, maker[name] end
	return true
end
local kids = {}
rawset(UIParent, "GetChildren", function() return unpack(kids) end)
rawset(UIParent, "GetNumChildren", function() return #kids end)
local function Frame(name, addon, parent, rect)
	local frame = CreateFrame("Frame", name, parent or UIParent)
	rawset(frame, "GetFrameStrata", function() return "LOW" end)
	rawset(frame, "GetRect", function() return unpack(rect or { 10, 10, 200, 100 }) end)
	rawset(frame, "GetName", function() return name end)
	rawset(frame, "GetNumRegions", function() return 101 end) -- (enough to count as drawing)
	-- (the stand-in's SetAlpha is a callable table: the walk over the globals wants the game's kind, a function)
	local setAlpha = frame.SetAlpha
	rawset(frame, "SetAlpha", function(...) return setAlpha(...) end)
	frame:Show()
	rawset(_G, name, frame)
	maker[name] = addon
	if not parent then kids[#kids + 1] = frame end
	return frame
end
local function Drop(name)
	rawset(_G, name, false) -- (nil would bring the stand-in's own copy back)
	for i = #kids, 1, -1 do if kids[i]:GetName() == name then table.remove(kids, i) end end
end
local function Sort(name) return (ns.FoundSort(name, db.foundFrames[name])) end

-- Guesses: the addon's own name says nothing ------------------------------------------------
Frame("BagSyncThing", "BagSync")
Frame("BagSyncQuestList", "BagSync")
Frame("BagSyncOptionsPanel2", "BagSync")
Frame("OddlyNamedTarget", "BagSync")
Frame("BagSyncSearchBox", "BagSync")
ns.FindFoundFrames()
local f = db.foundFrames
Check("the addon's own name is no clue", f.BagSyncThing and tostring(f.BagSyncThing.follow), "nil")
Check("a word past it is", f.BagSyncQuestList and f.BagSyncQuestList.follow, "quests")
Check("sort: a word and its addon's name: ready", Sort("BagSyncQuestList"), "ready")
Check("sort: no clue: not sure", Sort("BagSyncThing"), "unsure")
Check("sort: not named after its addon: not sure", Sort("OddlyNamedTarget"), "unsure")
Check("sort: named like a window: folded", Sort("BagSyncSearchBox"), "fold")
f.BagSyncQuestList.byName = true
Check("sort: never seen on screen: not sure", Sort("BagSyncQuestList"), "unsure")
f.BagSyncQuestList.byName = nil
do
	local root = Frame("BagSyncBar", "BagSync")
	Frame("BagSyncBarTarget", "BagSync", root)
	f.BagSyncBarTarget = { addon = "BagSync", follow = "target", clue = "name", word = "target" }
	Check("sort: a piece of another of its frames: folded", Sort("BagSyncBarTarget"), "fold")
	f.BagSyncBarTarget.picked = true
	Check("sort: one you picked yourself is never folded", Sort("BagSyncBarTarget"), "ready")
	f.BagSyncBarTarget, f.BagSyncBar = nil, nil
	Drop("BagSyncBar") Drop("BagSyncBarTarget")
end

-- Found by an older version (no clue kept): a wrong guess by the addon's name isn't sure, and the next scan
-- puts it right; one you had added keeps its row.
f.BagSyncThing = { addon = "BagSync", follow = "bags" }
Check("an older find guessed by its addon's name: not sure", Sort("BagSyncThing"), "unsure")
f.BagSyncQuestList = { addon = "BagSync", follow = "quests" }
Check("an older find with a good word: ready", Sort("BagSyncQuestList"), "ready")
ns.FindFoundFrames()
Check("the next scan puts the wrong one right", tostring(f.BagSyncThing.follow), "nil")
f.BagSyncThing = { addon = "BagSync", follow = "bags" }
db.extraFrames.BagSyncThing = true
ns.FindFoundFrames()
Check("one you added keeps its row", f.BagSyncThing.follow, "bags")
db.extraFrames.BagSyncThing = nil

-- The row you pick
ns.SetFoundRow("BagSyncThing", "minimap")
Check("your pick: ready", Sort("BagSyncThing"), "ready")
ns.FindFoundFrames()
Check("your pick: kept by later scans", f.BagSyncThing.follow, "minimap")
Check("your pick: Add follows it", ns.FrameMapAccept("BagSync", "BagSyncThing", "minimap") and ns.ROW_FALLBACK["extra:BagSyncThing"], "minimap")
ns.FrameMapRemove("BagSync", "BagSyncThing")
f.BagSyncThing = { addon = "BagSync", follow = "bags" }
ns.SetFoundRow("BagSyncThing", nil)
Check("your pick of its own row: no row followed", tostring(ns.ROW_FALLBACK["extra:BagSyncThing"]), "nil")

-- The page: Ready first, Not sure after, the folds; Add all takes the ready ones
local AP = ns.AddonsPage
ns.MakeLazyPages("addonsmart")
do
	local canvas = ns.PageCanvas("Advanced Frames")
	canvas:Show()
	local onShow = canvas:GetScript("OnShow")
	if onShow then onShow(canvas) end
	ns.ShowHubPage("Advanced Frames")
end
local D = AP.detailView
-- what the page shows: its headings and links, and its cards
local function Page()
	local words, cards = {}, {}
	for _, item in ipairs(D.pool) do
		if item.kind == "text" and item.fs:IsShown() then words[#words + 1] = item.fs:GetText() end
		if item.kind == "link" and item.btn:IsShown() then words[#words + 1] = item.btn.text:GetText() end
		if item.kind == "row" and item.frame:IsShown() then cards[item.name:GetText()] = item end
	end
	return table.concat(words, "|"), cards
end
local function Click(b) b:GetScript("OnClick")(b, "LeftButton") end
ns.SetFoundRow("BagSyncThing", nil)
f.BagSyncThing.rowPicked = nil
Frame("BagSyncTargetBox", "BagSync")
ns.FindFoundFrames()
AP.Open("BagSync")
local words, cards = Page()
Check("page: the headings and the fold", words, "Ready|Not sure|Likely windows and parts · 1 >")
Check("page: the row on its button", cards.BagSyncQuestList and cards.BagSyncQuestList.b[2].text:GetText(), ns.RowLabel("quests"))
Check("page: why, under its name", cards.BagSyncQuestList and cards.BagSyncQuestList.sub:GetText(), "Its name has \"quest\"")
Check("page: an unsure one still has Add", cards.BagSyncThing and cards.BagSyncThing.b[3]:IsShown(), true)
Check("page: Add all is up for the two ready ones", D.addAll:IsShown(), true)
-- the row button's list with a search: every row, a pick moves the find to Ready
do
	local function Names()
		local _, shown = ns.PickListShown()
		local out = {}
		for i, e in ipairs(shown or {}) do out[i] = e.label .. (e.where and " (" .. e.where .. ")" or "") end
		return out
	end
	local function Type(text)
		local win = ns.PickListShown()
		win.box:SetText(text)
		win.box:GetScript("OnTextChanged")(win.box, true)
	end
	local function Key(script, ...)
		local win = ns.PickListShown()
		win.box:GetScript(script)(win.box, ...)
	end
	local function Button() return select(2, Page()).BagSyncThing.b[2] end
	Click(Button())
	local win, shown, lit = ns.PickListShown()
	local rows = 1
	for _, row in ipairs(ns.COMBAT_SHOW) do
		if row.label and (row.retail == nil or row.retail == ns.isRetail) and (not row.key:find("^addon:") or up[row.addon]) then rows = rows + 1 end
	end
	Check("list: its own row, the game's and the loaded addons', no other addon's", #shown .. "/" .. tostring(rows < 150), rows .. "/true")
	Check("list: its own row first, picked now and lit", shown[1].label .. "/" .. tostring(win.rows[1].check:IsShown()) .. "/" .. lit, "Own row/true/1")
	local values = {}
	for _, entry in ipairs(shown) do values[entry.value or "own"] = true end
	Check("list: this client's rows only", tostring(values.extra) .. "/" .. tostring(values.gamepadbars), ns.isRetail and "true/nil" or "nil/true")
	local seen, twice = {}, {}
	for _, name in ipairs(Names()) do
		if seen[name] then twice[#twice + 1] = name end
		seen[name] = true
	end
	Check("list: no two rows read the same", table.concat(twice, ", "), "")
	Type("minimap")
	Check("search: the name that starts with it first, and lit", Names()[1] .. "/" .. select(3, ns.PickListShown()), "Minimap/1")
	Type("RAID role")
	Check("search: words in any case, the dim ones too", table.concat(Names(), "|"):find("Role icons (Raid)", 1, true), 1)
	Type("zzqx")
	Check("search: nothing fits says so", #Names() .. "/" .. tostring(win.none:IsShown()) .. "/" .. tostring(win.rows[1]:IsShown()), "0/true/false")
	Key("OnEnterPressed")
	Check("search: Enter on nothing picks nothing, stays up", tostring(ns.PickListShown() ~= nil) .. "/" .. tostring(f.BagSyncThing.follow), "true/nil")
	Type("")
	Check("search: emptied, every row again", #Names(), rows)
	for _ = 1, 20 do Key("OnArrowPressed", "DOWN") end
	local _, _, at, offset = ns.PickListShown()
	Check("keys: Down 20 times lights the 21st, scrolled into view", at .. "/" .. tostring(at > offset and at <= offset + 13), "21/true")
	Key("OnArrowPressed", "UP")
	Check("keys: Up goes back one", (select(3, ns.PickListShown())), 20)
	for _ = 1, 100 do win:GetScript("OnMouseWheel")(win, -1) end
	Check("wheel: stops at the last row", win.rows[13].entry == shown[#shown], true)
	Key("OnEscapePressed")
	Check("Escape closes it, nothing picked", tostring((ns.PickListShown())) .. "/" .. tostring(f.BagSyncThing.follow), "nil/nil")
	local b = Button()
	Click(b)
	Click(b)
	Check("its button again closes it", ns.PickListShown(), nil)
	Click(Button())
	win:GetScript("OnEvent")(win, "PLAYER_REGEN_DISABLED")
	Check("a fight closes it", ns.PickListShown(), nil)
	-- (opened in a fight: your keys stay yours)
	local lockWas, focusWas, focused = InCombatLockdown, rawget(win.box, "SetFocus"), 0
	rawset(win.box, "SetFocus", function() focused = focused + 1 end)
	InCombatLockdown = function() return true end
	Click(Button())
	local inFight = focused
	Key("OnEscapePressed")
	InCombatLockdown = lockWas
	Click(Button())
	Check("opened in a fight the search doesn't take the keys, out of one it does", inFight .. "/" .. focused, "0/1")
	Key("OnEscapePressed")
	rawset(win.box, "SetFocus", focusWas)
	Click(Button())
	local overWas = rawget(win, "IsMouseOver")
	rawset(win, "IsMouseOver", function() return true end)
	win:GetScript("OnEvent")(win, "GLOBAL_MOUSE_DOWN")
	Check("a click on it leaves it up", ns.PickListShown() == win, true)
	local b2 = Button()
	local overWas2 = rawget(b2, "IsMouseOver")
	rawset(win, "IsMouseOver", function() return false end)
	rawset(b2, "IsMouseOver", function() return false end)
	win:GetScript("OnEvent")(win, "GLOBAL_MOUSE_DOWN")
	Check("a click off it closes it, and it says so", tostring((ns.PickListShown())) .. "/" .. tostring(win.closedBy), "nil/GLOBAL_MOUSE_DOWN")
	rawset(win, "IsMouseOver", overWas)
	rawset(b2, "IsMouseOver", overWas2)
	-- (typed and Enter at once, before the game says the text changed)
	Click(Button())
	local want = ns.RowLabel("buffs")
	win.box:SetText(want)
	Key("OnEnterPressed")
	Check("Enter picks the best match and closes", tostring((ns.PickListShown())) .. "/" .. tostring(f.BagSyncThing.follow), "nil/buffs")
	local _, now = Page()
	Check("list: the pick shows on its card", now.BagSyncThing.b[2].text:GetText() .. "/" .. now.BagSyncThing.sub:GetText(),
		want .. "/The row you picked")
	Check("list: and it is ready", AP.ScanOf("BagSync").ready, 3)
	Click(Button())
	Key("OnTextChanged", false) -- (the emptied search, said a frame late as the game does)
	local _, list, on, from = ns.PickListShown()
	Check("open again: the pick is lit and in view", list[on].value .. "/" .. tostring(on > from and on <= from + 13), "buffs/true")
	Key("OnEscapePressed")
	-- letters string.lower leaves as they are
	local picked
	ns.OpenPickList(b, { { label = "Own" }, { label = "\208\166\208\181\208\187\209\140", value = "ru" }, { label = "\195\137quipe", value = "fr" } }, nil,
		function(value) picked = value end)
	Type("\209\134\208\181\208\187")
	Check("search: Russian in small letters", #Names(), 1)
	Type("\195\169q")
	win.rows[1]:GetScript("OnClick")(win.rows[1])
	Check("search: an accented capital, picked with a click", picked, "fr")
	-- the gamepad UI on: our gamepad menu, as it was
	local was, menus = ns.ContextMenu, 0
	ns.padMenuForce = true
	ns.ContextMenu = function() menus = menus + 1 end
	Click(Button())
	ns.ContextMenu, ns.padMenuForce = was, nil
	Check("gamepad UI on: the gamepad menu, not the list", menus .. "/" .. tostring((ns.PickListShown())), "1/nil")
	f.BagSyncThing = { addon = "BagSync", clue = "none" }
	AP.Redraw()
end
Click(D.addAll)
Check("Add all: the ready ones only", tostring(db.extraFrames.BagSyncQuestList) .. tostring(db.extraFrames.BagSyncTargetBox)
	.. tostring(db.extraFrames.BagSyncThing) .. tostring(db.extraFrames.OddlyNamedTarget) .. tostring(db.extraFrames.BagSyncSearchBox),
	"truetruenilnilnil")
Check("Find by name's Load all: the same rule", AP.FoundList().toAdd, 0)
-- A find on file whose frame isn't there now (a window made only when it opens, Skycoat's setup,
-- 2027-01-02): not offered, its Add could do nothing; listed again once it's there.
do
	local function Named()
		local n, m = 0, 0
		for _, each in ipairs(AP.ScanOf("BagSync").named) do if each.name == "BagSyncSetup" then n = n + 1 end end
		for _, each in ipairs(AP.FoundList().rows) do if each.name == "BagSyncSetup" then m = m + 1 end end
		return n .. "/" .. m .. "/" .. AP.ClearedOf("BagSync")
	end
	f.BagSyncSetup = { addon = "BagSync", byName = true, clue = "none" }
	Check("no frame for it now: on neither list", Named(), "0/0/0")
	f.BagSyncSetup.dismissed = true
	Check("... nor counted as cleared", Named(), "0/0/0")
	f.BagSyncSetup.dismissed = nil
	Frame("BagSyncSetup", "BagSync")
	Check("its frame made: listed again", Named(), "1/1/0")
	f.BagSyncSetup = nil
	Drop("BagSyncSetup")
end

-- Updates -----------------------------------------------------------------------------------
local driver
UnitGUID = function() return "Player-1-ME" end
ns.SetOnUpdate = function(_, fn) driver = fn end
local combat = false
InCombatLockdown = function() return combat end
local function Look()
	local started = ns.CheckAddonUpdates()
	local n = 0
	while driver and n < 5000 do n = n + 1 driver() end
	return started, n
end
Frame("HelpedMain", "Helped")
for i = 1, 4 do Frame("HelpedCell" .. i, "Helped") end
Frame("HelpedOldBuffs", "Helped") -- (never on a row, there from the start)
Frame("SueAMain", "SueA")
local function Sub(addon) return select(2, AP.StateOf({ name = addon, loaded = true })) end
local before = Sub("Helped")
Check("first look: starts", (Look()), true)
Check("first look: only takes note", f.HelpedOldBuffs == nil and ns.AddonGone("Helped") == nil, true)
Check("first look: the page says what it did", Sub("Helped"), before)
Check("same versions: no look", (Look()), false)
Check("an addon with no support and nothing of yours: never looked at", db.addonLooks.Plain, nil)
Check("one with frames you added is", db.addonLooks.BagSync ~= nil, true)

Frame("HelpedTargetInfo", "Helped") Frame("HelpedNewSettings", "Helped") Frame("HelpedMoverBuffs", "Helped")
Check("a frame made with no update: no look, no news", (Look()) == false and AP.NewOf("Helped"), 0)
versions.Helped = "1.1"
combat = true
Check("in a fight: waits", ns.CheckAddonUpdates(), false)
combat = false
Look()
Check("an update: its new frame is listed", f.HelpedTargetInfo and f.HelpedTargetInfo.update, true)
Check("an update: a settings window isn't", f.HelpedNewSettings, nil)
Check("an update: one there before isn't", f.HelpedOldBuffs, nil)
Check("an update: the count leaves out the folded one", AP.NewOf("Helped"), 1)
Check("an update: said on the list's line", Sub("Helped"), before .. " · 1 new")
Check("an update: nothing gone", ns.AddonGone("Helped"), nil)
AP.Open("Helped")
words, cards = Page()
Check("an update: its page", words:find("New since its update|Ready|Likely windows and parts · 1 >", 1, true) ~= nil and cards.HelpedTargetInfo ~= nil, true)
Click(cards.HelpedTargetInfo.dismiss)
Check("an update: its X puts it away", AP.NewOf("Helped"), 0)
versions.Helped = "1.2"
Look()
Check("the next update doesn't bring it back", AP.NewOf("Helped"), 0)

-- Gone: the row's main frame, of two kinds (HelpedCell# counts once)
Drop("HelpedMain")
versions.Helped = "1.3"
Look()
local gone, from = ns.AddonGone("Helped")
Check("gone: named, with the version that had it", gone and table.concat(gone, ",") .. " " .. tostring(from), "HelpedMain 1.2")
Check("gone: one never seen isn't", gone and #gone, 1)
Check("gone: Needs a look", (AP.StateOf({ name = "Helped", loaded = true })), "look")
AP.Open("Helped")
_, cards = Page()
Check("gone: a card says it", cards["1 frame gone"] and cards["1 frame gone"].sub:GetText(), "Since version 1.2 · HelpedMain")
versions.Helped = "1.4"
Look()
Check("gone: still said after another update", select(2, ns.AddonGone("Helped")), "1.2")
Frame("HelpedMain", "Helped")
Check("gone: back, so no longer said", ns.AddonGone("Helped"), nil)
Check("gone: and Working again", (AP.StateOf({ name = "Helped", loaded = true })), "ok")
Drop("HelpedMain")
AP.Redraw()
_, cards = Page()
Click(cards["1 frame gone"].dismiss)
Check("gone: its X puts it away", ns.AddonGone("Helped"), nil)
Frame("HelpedMain", "Helped")

-- Another character: its own rows, so nothing of the first one's is gone; no news twice
do
	local was = UnitGUID
	UnitGUID = function() return "Player-1-OTHER" end
	Drop("HelpedMain")
	versions.Helped = "1.5"
	Frame("HelpedFocusBox", "Helped")
	Look()
	Check("another character's first look: nothing gone, no news", ns.AddonGone("Helped") == nil and AP.NewOf("Helped"), 0)
	UnitGUID = was
	Frame("HelpedMain", "Helped")
end

-- One frame of many gone isn't said (an option of theirs turned off)
for i = 1, 6 do table.insert(ns.ADDON_FRAMES, { addon = "Helped", key = "helpedMore" .. i, label = "x", names = { "HelpedRow" .. ("abcdef"):sub(i, i) } })
	Frame("HelpedRow" .. ("abcdef"):sub(i, i), "Helped") end
versions.Helped = "1.6" Look()
Drop("HelpedRowa")
versions.Helped = "1.7" Look()
Check("one of eight gone: not said", ns.AddonGone("Helped"), nil)

-- A suite says its modules' news on its one line and page
Frame("SueATargetBox", "SueA")
versions.SueA = "2.0"
Look()
AP.SetFilter("loaded", "all", "")
AP.Home()
local line
for _, row in ipairs(AP.homeView.rows) do if row:IsShown() and row.addon == "Sue" then line = row.sub:GetText() end end
Check("a suite's line counts its modules' news", line, "Suite · 2 modules · 2 loaded · 1 new")
AP.Open("Sue")
words, cards = Page()
Check("a suite's page lists it", cards.SueATargetBox ~= nil and words:find("New since its update", 1, true) ~= nil, true)
Click(cards.SueATargetBox.b[3])
Check("a suite's page: Add saves it under its module", db.frameMaps.SueA and db.frameMaps.SueA.SueATargetBox, "target")

-- The support switched off: not looked at, nothing said
versions.Helped = "9"
local offWas = ns.AddonSupportOffAtLoad
ns.AddonSupportOffAtLoad = function(a) return a == "Helped" end
Check("support switched off: no look", (Look()), false)
ns.AddonSupportOffAtLoad = offWas

-- Kept over Reset Settings and out of profiles is checked by the profile checks; here: the look's size
local size = 0
for _ in pairs(db.addonLooks.Helped.roots) do size = size + 1 end
Check("what is kept is by kind, not by frame", size < 12, true)
print(fails == 0 and "PASS all" or ("FAIL " .. fails))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
