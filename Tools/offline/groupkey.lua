-- A Hover Group's own key (Frames.lua "h<keyId>", the Mouseover page's card), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/groupkey.lua [forever|retail] < /dev/null
-- The key id is made when the first key is set (none before, none reused after a delete); its press
-- hides the group's rows and the next shows them (the key groups' own rule); a group without a key
-- or a deleted one does nothing; the copy a first edit makes keeps the id; key groups made before
-- stay as they are and nothing new is seeded. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local bound = {}
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return 100 end
	InCombatLockdown = function() return false end
	GetBindingKey = function(action) return bound[action] end
	SetBinding = function(key, action)
		for a, k in pairs(bound) do if k == key then bound[a] = nil end end
		if action then bound[action] = key end
	end
	SaveBindings = function() end
	GetCurrentBindingSet = function() return 1 end
end)
ns.db.enabled = true
ns.db.frameForce, ns.db.frameForceAt = {}, {}
ns.db.rowFollow = ns.db.rowFollow or {}
ns.db.keyGroups, ns.db.keyGroupsSeeded = {}, nil

-- (Two Hover Groups of your own, neither with a key yet.)
local bars = { name = "Bars", members = { "mainbar", "bottomleft" }, triggers = {} }
local map = { name = "Map", members = { "minimap" }, triggers = {} }
ns.db.hoverGroups = { bars, map }
local saved = ns.managed
ns.managed = {
	{ frame = CreateFrame("Frame", "GKBar1", UIParent), name = "MainActionBar", alpha = 1 },
	{ frame = CreateFrame("Frame", "GKBar2", UIParent), name = "MultiBarBottomLeft", alpha = 1 },
	{ frame = CreateFrame("Frame", "GKMap", UIParent), group = "minimap", alpha = 1 },
}

Check("no key id to start with", bars.keyId == nil and ns.HoverKeyAction(bars) == nil)
Check("a press of a key no group has does nothing", (ns.ToggleFrameKey("h1")) == nil and next(ns.db.frameForce) == nil)

-- Its first key set: the id is made.
local id = ns.NewHoverKeyId(bars)
Check("the first id is 1", id == 1 and bars.keyId == 1, id)
Check("its action names it", ns.HoverKeyAction(bars) == "CLICK " .. ns.FRAME_KEY_BUTTON .. ":h1", ns.HoverKeyAction(bars))
Check("the game's list names it", _G["BINDING_NAME_CLICK " .. ns.FRAME_KEY_BUTTON .. ":h1"] ~= nil
	and _G["BINDING_NAME_CLICK " .. ns.FRAME_KEY_BUTTON .. ":h1"]:find("Bars", 1, true) ~= nil,
	_G["BINDING_NAME_CLICK " .. ns.FRAME_KEY_BUTTON .. ":h1"])
Check("the other group still has none", map.keyId == nil)
Check("a second group gets 2", ns.NewHoverKeyId(map) == 2)

-- The press.
ns.ToggleFrameKey("h1")
Check("pressed: its rows read hidden", ns.db.frameForce.h1 == "hide", ns.db.frameForce.h1)
Check("its first bar is forced hidden", ns.FrameForced(ns.managed[1]) == "hide")
Check("its second row follows it", ns.FrameForced(ns.managed[2]) == "hide")
Check("the other group's frame is left alone", not ns.FrameForced(ns.managed[3]))
Check("a press stamps its order", ns.db.frameForceAt.h1 ~= nil)
ns.ToggleFrameKey("h1")
Check("pressed again: shown", ns.db.frameForce.h1 == "show", ns.db.frameForce.h1)
Check("shown: its bar is forced up", ns.FrameForced(ns.managed[1]) == "show")

-- A key group made before still works beside it, and the Frames tab's button puts both back.
local old = ns.AddKeyGroup("Old", { "minimap" })
ns.ToggleFrameKey("g" .. old.id)
Check("a key group works as before", ns.db.frameForce["g" .. old.id] == "hide")
ns.ShowAllFrameKeys()
Check("the Frames tab's button clears both kinds", next(ns.db.frameForce) == nil)

-- Delete: keys unbound, id not reused.
bound[ns.HoverKeyAction(bars)] = "F5"
ns.ToggleFrameKey("h1")
ns.ForgetHoverKey(bars)
Check("deleting unbinds its key", bound[ns.HoverKeyAction(bars)] == nil)
Check("and puts its rows back", ns.db.frameForce.h1 == nil and ns.db.frameForceAt.h1 == nil)
ns.db.hoverGroups = { map }
local third = { name = "Third", members = { "mainbar" }, triggers = {} }
ns.db.hoverGroups[2] = third
Check("an id is never reused", ns.NewHoverKeyId(third) == 3, third.keyId)
ns.ToggleFrameKey("h1")
Check("a deleted group's key does nothing", ns.db.frameForce.h1 == nil)

-- The copy a first edit makes keeps the id.
ns.db.hoverGroups = { { name = "Copy", members = { "mainbar" }, triggers = {}, keyId = 7 } }
Check("the copy keeps the id", ns.CopyHoverGroups()[1].keyId == 7)

-- Seeding: none for a new profile; key groups from before are left alone.
ns.db.keyGroups, ns.db.keyGroupsSeeded = {}, nil
ns.newInstall = true
ns.SeedKeyGroups()
Check("nothing seeded for a new install", #ns.db.keyGroups == 0 and ns.db.keyGroupsSeeded == true)
ns.db.keyGroups, ns.db.keyGroupsSeeded = {}, nil
ns.newInstall = false
ns.SeedKeyGroups()
Check("a player from before is still seeded, once", #ns.db.keyGroups == 1 and ns.db.keyGroups[1].name == "Copy")
ns.SeedKeyGroups()
Check("and not again", #ns.db.keyGroups == 1)
ns.db.keyGroups = { { id = 4, name = "Action bars", members = { "mainbar", "micro" } } }
ns.db.keyGroupsSeeded = true
ns.SeedKeyGroups()
Check("key groups from before stay as they were", #ns.db.keyGroups == 1 and #ns.db.keyGroups[1].members == 2)

-- Folding the old copies into the Hover Groups' keys (once, at login).
local function Fold(hovers, groups)
	for action in pairs(bound) do bound[action] = nil end
	ns.db.hoverGroups = hovers
	ns.db.keyGroups = groups
	ns.db.keyGroupsFolded = nil
	ns.newInstall = false
end
local function GAction(group) return "CLICK " .. ns.FRAME_KEY_BUTTON .. ":g" .. group.id end
local function Copy(name, members) return ns.AddKeyGroup(name, members) end

-- an exact copy with no key goes; one that was made, renamed or changed stays
local hBars = { name = "Bars", members = { "mainbar", "bottomleft" }, triggers = {} }
local hMap = { name = "Map", members = { "minimap" }, triggers = {} }
Fold({ hBars, hMap }, {})
ns.db.keyGroups = {}
Copy("Bars", { "bottomleft", "mainbar" })
Copy("Mine", { "minimap" })
Copy("Map", { "minimap", "micro" })
ns.FoldKeyGroups()
local names = {}
for _, g in ipairs(ns.db.keyGroups) do names[g.name] = true end
Check("an exact copy with no key goes", not names.Bars)
Check("a group of your own stays", names.Mine)
Check("a copy with other frames stays", names.Map)
Check("no key id made for nothing", hBars.keyId == nil)
Check("it ran once", ns.db.keyGroupsFolded == true)
ns.db.keyGroups[#ns.db.keyGroups + 1] = { id = 99, name = "Bars", members = { "mainbar", "bottomleft" } }
ns.FoldKeyGroups()
Check("and not again", #ns.db.keyGroups == 3)

-- a copy with a key: the key moves to the Hover Group, then the copy goes
hBars = { name = "Bars", members = { "mainbar", "bottomleft" }, triggers = {} }
Fold({ hBars }, {})
ns.db.keyGroups = {}
local c4 = Copy("Bars", { "mainbar", "bottomleft" })
bound[GAction(c4)] = "F9"
ns.FoldKeyGroups()
Check("the copy is gone", #ns.db.keyGroups == 0)
Check("its Hover Group has a key id now", hBars.keyId ~= nil)
Check("the key is on the Hover Group", bound[ns.HoverKeyAction(hBars)] == "F9", bound[ns.HoverKeyAction(hBars)])
Check("and off the copy", bound[GAction(c4)] == nil)

-- the defaults (no list of your own yet): the key makes your own copy of the list
local defaultName = ns.HOVER_GROUPS_DEFAULT[1].name
local defaultMembers = {}
for _, key in ipairs(ns.HOVER_GROUPS_DEFAULT[1].members or {}) do defaultMembers[#defaultMembers + 1] = key end
Fold(nil, {})
ns.db.keyGroups = {}
local c5 = Copy(defaultName, defaultMembers)
bound[GAction(c5)] = "F6"
ns.FoldKeyGroups()
local mine = ns.db.hoverGroups and ns.db.hoverGroups[1]
Check("a default's key makes your own list", mine ~= nil and mine.keyId ~= nil and #ns.db.keyGroups == 0)
if mine and mine.keyId then
	Check("the key moved", bound[ns.HoverKeyAction(mine)] == "F6")
end

-- the Hover Group has its own key already: the copy stays with its key
local hKeyed = { name = "Bars", members = { "mainbar" }, triggers = {}, keyId = 5 }
Fold({ hKeyed }, {})
ns.db.keyGroups = {}
local c6 = Copy("Bars", { "mainbar" })
bound[GAction(c6)] = "F7"
bound[ns.HoverKeyAction(hKeyed)] = "F8"
ns.FoldKeyGroups()
Check("the copy stays when its Hover Group has a key", #ns.db.keyGroups == 1 and bound[GAction(c6)] == "F7")
Check("and the Hover Group's key is untouched", bound[ns.HoverKeyAction(hKeyed)] == "F8")

-- its Hover Group deleted: the copy stays
Fold({ { name = "Other", members = { "mainbar" }, triggers = {} } }, {})
ns.db.keyGroups = {}
local c7 = Copy("Bars", { "mainbar" })
bound[GAction(c7)] = "F4"
ns.FoldKeyGroups()
Check("no Hover Group, the copy stays with its key", #ns.db.keyGroups == 1 and bound[GAction(c7)] == "F4")

-- a new install is left alone (and marked done)
Fold({ { name = "Bars", members = { "mainbar" }, triggers = {} } }, {})
ns.db.keyGroups = {}
Copy("Bars", { "mainbar" })
ns.newInstall = true
ns.FoldKeyGroups()
Check("a new install is left alone, marked done", #ns.db.keyGroups == 1 and ns.db.keyGroupsFolded == true)

-- The Show hidden tooltips key moves to the one tooltip key (Show or hide tooltips), once.
local keyOf = {}
local function Moves(oldKeys, toggleKeys)
	for action in pairs(bound) do bound[action] = nil end
	-- (GetBindingKey here returns the first key only: the real one returns every key, so the stand-in lists them.)
	keyOf = {}
	GetBindingKey = function(action) return unpack(keyOf[action] or {}) end
	SetBinding = function(key, action)
		for _, list in pairs(keyOf) do
			for i = #list, 1, -1 do if list[i] == key then table.remove(list, i) end end
		end
		if action then keyOf[action] = keyOf[action] or {}; table.insert(keyOf[action], key) end
	end
	keyOf.CINEMATIC_SHOWTOOLTIPS, keyOf.CINEMATIC_TOGGLETOOLTIPS = oldKeys, toggleKeys
	ns.db.tooltipKeysMoved = nil
	ns.MoveTooltipKeys()
	return keyOf
end
local k = Moves({ "F5" }, {})
Check("a lone old key becomes the tooltip key", k.CINEMATIC_TOGGLETOOLTIPS[1] == "F5" and #k.CINEMATIC_SHOWTOOLTIPS == 0)
k = Moves({ "F5" }, { "F6" })
Check("beside the tooltip key's own, in its second slot", #k.CINEMATIC_TOGGLETOOLTIPS == 2 and k.CINEMATIC_TOGGLETOOLTIPS[1] == "F6")
k = Moves({ "F5" }, { "F6", "F7" })
Check("both slots taken: its own stay, the old one is let go", #k.CINEMATIC_TOGGLETOOLTIPS == 2 and k.CINEMATIC_TOGGLETOOLTIPS[1] == "F6" and #k.CINEMATIC_SHOWTOOLTIPS == 0)
k = Moves({}, { "F6" })
Check("no old key: nothing changes", #k.CINEMATIC_TOGGLETOOLTIPS == 1 and ns.db.tooltipKeysMoved == true)
Moves({ "F5" }, {})
SetBinding("F8", "CINEMATIC_SHOWTOOLTIPS")
ns.MoveTooltipKeys()
Check("it runs once: an old key set later is left", #keyOf.CINEMATIC_SHOWTOOLTIPS == 1)

ns.managed = saved
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
