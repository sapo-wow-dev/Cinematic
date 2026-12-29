-- Add on a box that other rows' frames sit inside (ns.AdoptFoundFrame, FrameGuess.lua), and Daylight Polestar's
-- box (Support/DaylightPolestar.lua):
--   python -I Tools/offline/run.py Tools/offline/heldjoin.lua [forever|retail] < /dev/null
-- A player, 2026-12-28: Add on DaylightPolestarGuide did nothing. It holds Polestar's guide window, a row's own,
-- so it was refused, and only the chat said so. Now: no row inside = a row of its own, as before; one = the box
-- joins that row; several = refused, no Add button, the card names them. A joined box stays through rescans and
-- the next login, leaves by its X, and is let go when another row's frame turns up in it.
-- PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local db = ns.db
rawset(_G, "UIPanelWindows", {})
rawset(UIParent, "GetWidth", function() return 1920 end) -- (the stand-in's screen is 100 x 20: any box fills it)
rawset(UIParent, "GetHeight", function() return 1080 end)
db.handleFrames, db.handleAddonFrames = true, true
local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(got) .. ")")
end
local said = {}
ns.Print = function(text) said[#said + 1] = tostring(text) end

local loaded = { BoxAddon = true, Polestar = true, DaylightPolestar = true }
local loadedWas = ns.AddOnLoaded
ns.AddOnLoaded = function(name) return loaded[name] or loadedWas(name) end
C_AddOns = C_AddOns or {}
local installed = { "BoxAddon", "Polestar", "DaylightPolestar" }
C_AddOns.GetNumAddOns = function() return #installed end
C_AddOns.GetAddOnInfo = function(i) return installed[i] end
C_AddOns.GetAddOnDependencies = function() end

local function Frame(name, parent)
	local frame = CreateFrame("Frame", name, parent or UIParent)
	rawset(frame, "GetFrameStrata", function() return "LOW" end)
	rawset(frame, "IsIgnoringParentAlpha", function() return false end)
	rawset(frame, "GetRect", function() return 10, 10, 200, 100 end)
	frame:Show()
	if name then rawset(_G, name, frame) end
	return frame
end
local function GroupOf(frame)
	for _, entry in ipairs(ns.managed) do if entry.frame == frame then return entry.group end end
	return "-"
end
local function EntryOf(frame)
	for _, entry in ipairs(ns.managed) do if entry.frame == frame then return entry end end
end
local function Found(name) db.foundFrames[name] = { addon = "BoxAddon" } end
local function Count(list, name)
	local n = 0
	for _, each in ipairs(list) do if each == name then n = n + 1 end end
	return n
end

-- Two rows of a supported addon, a frame each.
local one = { key = "boxOne", addon = "BoxAddon", label = "Box one", short = "Box one", names = { "BoxOneFrame" }, loaded = true }
local two = { key = "boxTwo", addon = "BoxAddon", label = "Box two", short = "Box two", names = { "BoxTwoFrame" }, loaded = true }
table.insert(ns.ADDON_FRAMES, one)
table.insert(ns.ADDON_FRAMES, two)
db.addonFrames.boxOne, db.addonFrames.boxTwo = true, true

-- None inside: a row of its own, as before.
Frame("BoxEmpty") Found("BoxEmpty")
Check("nothing inside: added", (ns.FrameMapAccept("BoxAddon", "BoxEmpty")), true)
Check("nothing inside: a row of its own", db.extraFrames.BoxEmpty, true)
Check("nothing inside: joined to none", ns.JoinedRow("BoxEmpty"), nil)

-- One addon row inside, a few unnamed frames down.
local box = Frame("BoxOfOne") Found("BoxOfOne")
local inside = Frame("BoxOneFrame", Frame(nil, Frame(nil, box)))
ns.BuildManagedList()
said = {}
Check("one row inside: added", (ns.FrameMapAccept("BoxAddon", "BoxOfOne")), true)
Check("one row inside: not a row of its own", db.extraFrames.BoxOfOne, nil)
Check("one row inside: joins it", ns.JoinedRow("BoxOfOne"), "addon:boxOne")
Check("one row inside: the box fades by that row", GroupOf(box), "addon:boxOne")
Check("one row inside: what's in it still does", GroupOf(inside), "addon:boxOne")
Check("one row inside: its alpha isn't taken twice", EntryOf(inside) and EntryOf(inside).nested, true)
Check("one row inside: nothing said in the chat", #said, 0)
ns.BuildManagedList() ns.PruneBuiltInExtras() ns.BuildManagedList()
Check("kept through rescans and login's prune", ns.JoinedRow("BoxOfOne") and GroupOf(box), "addon:boxOne")
Check("Add again: still fine", (ns.FrameMapAccept("BoxAddon", "BoxOfOne")), true)
Check("listed once on the row", Count(one.names, "BoxOfOne"), 1)

-- That row on Always: the box still joins it, so it comes along whichever way the row goes.
db.addonFrames.boxTwo = false
local always = Frame("BoxOfAlways") Found("BoxOfAlways")
Frame("BoxTwoFrame", always)
ns.BuildManagedList()
Check("a row on Always inside: joins it", (ns.FrameMapAccept("BoxAddon", "BoxOfAlways")) and ns.JoinedRow("BoxOfAlways"), "addon:boxTwo")
Check("a row on Always inside: the box stays up", GroupOf(always), "-")
db.addonFrames.boxTwo = true
ns.BuildManagedList()
Check("off Always: the box goes with it", GroupOf(always), "addon:boxTwo")

-- A row's frame inside another row's counts once: it goes with the outer one already.
local outer = Frame("BoxOfNested") Found("BoxOfNested")
_G.BoxOneFrame:SetParent(outer)
_G.BoxTwoFrame:SetParent(_G.BoxOneFrame)
Check("a row inside a row: the outer one's", table.concat(ns.HeldRows({ BoxOfNested = true }).BoxOfNested, ","), "addon:boxOne")

-- Several inside: refused, and the page can say which.
_G.BoxTwoFrame:SetParent(outer)
said = {}
local ok, why = ns.FrameMapAccept("BoxAddon", "BoxOfNested")
Check("two rows inside: refused", ok, false)
Check("two rows inside: why", why, "held by a row")
Check("two rows inside: nothing saved", (db.extraFrames.BoxOfNested or db.joinedFrames.BoxOfNested) == nil, true)
local joins, words = ns.HeldSays("BoxOfNested", ns.HeldRows({ BoxOfNested = true }).BoxOfNested)
Check("two rows inside: Add can't", joins, false)
Check("two rows inside: both named", words:find("Box one", 1, true) and words:find("Box two", 1, true) and true, true)
said = {}
ns.AdoptFoundFrame("BoxOfNested", true)
Check("two rows inside, one of many: quiet", #said, 0)

-- The page: the cards, Add all's count, what was added.
local AP = ns.AddonsPage
-- (BoxAddon is supported here: its page lists what an update brought. Add all takes the sure ones, with a clue.)
Found("BoxFree") Frame("BoxFree")
db.foundFrames.BoxFree.update, db.foundFrames.BoxFree.follow, db.foundFrames.BoxFree.clue = true, "player", "name"
db.foundFrames.BoxFree.rowPicked = true
db.foundFrames.BoxOfNested.update = true
local scan = AP.ScanOf("BoxAddon")
local rows = {}
for _, f in ipairs(scan.rows) do rows[f.name] = f end
Check("page: the refused one is marked", rows.BoxOfNested and rows.BoxOfNested.blocked, true)
Check("page: a free one isn't", rows.BoxFree and rows.BoxFree.blocked, false)
Check("page: Add all counts only what it can add", scan.toAdd, 1)
Check("page: a joined one is no longer waiting", rows.BoxOfOne, nil)
Check("page: a joined one counts as added", Count(AP.AddedOf("BoxAddon"), "BoxOfOne"), 1)
local list = AP.FoundList()
for _, f in ipairs(list.rows) do rows[f.name] = f end
Check("Find frames: joined = loaded", rows.BoxOfOne and rows.BoxOfOne.added, true)
Check("Find frames: refused, no Load", rows.BoxOfNested.blocked, true)

-- A screen-sized holder never joins: what an addon puts in it later would go too.
do
	local rect = box.GetRect
	rawset(box, "GetRect", function() return 0, 0, 1920, 1080 end)
	Check("a screen-sized box: refused", (ns.HeldSays("BoxOfOne", { "addon:boxOne" })), false)
	rawset(box, "GetRect", rect)
end

-- Another row's frame turns up in a joined box: let go, said once.
_G.BoxOneFrame:SetParent(box) _G.BoxTwoFrame:SetParent(box)
ns.managedVersion = (ns.managedVersion or 0) + 1
said = {}
-- (the scanner login adds; run through the scan when login ran, else by hand)
ns.CheckJoins()
Check("a second row's frame in it: let go", ns.JoinedRow("BoxOfOne"), nil)
Check("a second row's frame in it: said once", #said >= 1 and said[1]:find("BoxOfOne", 1, true) and true, true)
Check("let go: off the row's list", Count(one.names, "BoxOfOne"), 0)
Check("let go: no longer faded", GroupOf(box), "-")

-- The next login: saved joins put back; the X takes one off.
_G.BoxTwoFrame:SetParent(UIParent)
db.joinedFrames.BoxOfOne = { row = "addon:boxOne", group = "addon:boxOne" }
db.joinedFrames.BoxOfAlways = nil
ns.ApplyJoins()
ns.BuildManagedList()
Check("next login: back with its row", GroupOf(box), "addon:boxOne")
ns.FrameMapRemove("BoxAddon", "BoxOfOne")
Check("X: off the row", GroupOf(box), "-")
Check("X: forgotten", db.joinedFrames.BoxOfOne, nil)
Check("X: what's inside fades on", GroupOf(_G.BoxOneFrame), "addon:boxOne")
db.joinedFrames.BoxGone = { row = "addon:notThere", group = "addon:notThere" }
Check("a saved row this version hasn't: no error", pcall(ns.ApplyJoins), true)
db.joinedFrames.BoxGone = nil

-- One of the game's rows inside an addon's box (its quest tracker): joins that row, and leaves it whole.
do
	local item
	for _, row in ipairs(ns.COMBAT_SHOW) do if row.key == "quests" then item = row end end
	local tracker = Frame("ObjectiveTrackerFrame")
	for _, name in ipairs(item.frames or {}) do
		if name ~= "ObjectiveTrackerFrame" then rawset(_G, name, false) end
	end
	local holder = Frame("BoxOfQuests") Found("BoxOfQuests")
	tracker:SetParent(holder)
	local held = ns.HeldRows({ BoxOfQuests = true }).BoxOfQuests
	Check("the game's tracker inside: its row", held and table.concat(held, ","), "quests")
	Check("the game's tracker inside: added", (ns.FrameMapAccept("BoxAddon", "BoxOfQuests")), true)
	Check("the game's tracker inside: fades with it", GroupOf(holder), "quests")
	Check("the game's tracker inside: by the row's own key", ns.HoverRowFor(EntryOf(holder) or { group = "?" }), "quests")
	ns.PruneBuiltInExtras() ns.BuildManagedList()
	Check("the game's tracker inside: kept", ns.JoinedRow("BoxOfQuests"), "quests")
	ns.FrameMapRemove("BoxAddon", "BoxOfQuests")
	Check("X: off the game's row", GroupOf(holder) == "-" and Count(item.frames or {}, "BoxOfQuests"), 0)
	-- the game's own holder never joins (its PartyFrame)
	db.foundFrames.BoxOfQuests, db.frameAddons.BoxOfQuests = nil, nil
	local addonWas = ns.FrameAddon
	ns.FrameAddon = function() return nil end
	Check("the game's own holder: refused", (ns.HeldSays("BoxOfQuests", { "quests" })), false)
	ns.FrameAddon = addonWas
end

-- Daylight Polestar, as the player had it, with its support: nothing to add, it's on Polestar's guide row.
do
	local guideRow
	for _, known in ipairs(ns.ADDON_FRAMES) do if known.key == "plsGuide" then guideRow = known end end
	guideRow.loaded = true
	db.addonFrames.plsGuide = true
	local view = Frame("DaylightPolestarGuide")
	local guide = Frame("PolestarGuideFrame", Frame(nil, Frame(nil, Frame(nil, view))))
	ns.BuildManagedList()
	Check("Daylight Polestar: supported", ns.IsSupportedAddon("DaylightPolestar"), true)
	Check("Daylight Polestar: its box on the guide's row", GroupOf(view), "addon:plsGuide")
	Check("Daylight Polestar: the guide in it too", GroupOf(guide), "addon:plsGuide")
	Check("Daylight Polestar: its alpha isn't taken twice", EntryOf(guide).nested, true)
	-- The mouse on the flyout's tab (a frame of its own, no name) counts as on the box.
	local other, tab = Frame(nil), Frame(nil)
	for _, f in ipairs({ other, tab }) do
		rawset(f, "GetObjectType", function() return "Button" end)
		rawset(f, "GetName", function() return nil end)
		f.icon = {}
	end
	rawset(other, "GetSize", function() return 14, 34 end) -- (DaylightUI's own fold tab)
	rawset(tab, "GetSize", function() return 17, 34 end)
	rawset(UIParent, "GetChildren", function() return view, other, tab end)
	wow.Fire("ADDON_LOADED", "Cinematic")
	wow.Fire("ADDON_LOADED", "DaylightPolestar")
	ns.BuildManagedList()
	-- DaylightUI's fade writes every frame as it eases: never let be for it (run q8a5c: the hidden box came back).
	local entry = EntryOf(view)
	entry.addonKey = "plsGuide"
	local function Eases()
		entry.backoff, entry.noBackoff, entry.fS, entry.fSn = nil, nil, GetTime(), 0
		for _ = 1, 100 do ns.NoteAddonFight(entry, true) end
		return entry.backoff == true
	end
	Check("Daylight Polestar: 100 writes in a second, still held", Eases(), false)
	guideRow.noBackoff = nil
	Check("Daylight Polestar: without that, let go (the bug)", Eases(), true)
	guideRow.noBackoff, entry.backoff, entry.noBackoff = true, nil, nil
	Check("Daylight Polestar: its tab stands in for the box", ns.hoverStandIn[tab], view)
	Check("Daylight Polestar: DaylightUI's fold tab doesn't", ns.hoverStandIn[other], nil)
	rawset(UIParent, "GetChildren", nil)
	guide:SetParent(UIParent)
	ns.BuildManagedList()
	Check("Daylight Polestar: off the tracker, the guide keeps its row", GroupOf(guide), "addon:plsGuide")
	-- and without the support (the plugin's next box, a new name): Add alone does it
	for i = #guideRow.names, 1, -1 do if guideRow.names[i] == "DaylightPolestarGuide" then table.remove(guideRow.names, i) end end
	ns.LetGoOf("addon:plsGuide", function(frame) return frame == view end)
	guide:SetParent(view)
	db.foundFrames.DaylightPolestarGuide = { addon = "DaylightPolestar" }
	Check("without the support: Add works", (ns.FrameMapAccept("DaylightPolestar", "DaylightPolestarGuide")), true)
	Check("without the support: on the guide's row", GroupOf(view), "addon:plsGuide")
end
print(fails == 0 and "PASS all" or ("FAIL " .. fails))
-- luacheck: pop
