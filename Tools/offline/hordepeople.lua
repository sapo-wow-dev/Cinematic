-- The previews' friendly people are your own side's (2026-12-27, the user: "horde players seeing a human there wouldnt
-- assume friendly"): Nameplates & Names' picture, Controls' pictures, Name Style's samples.
--   python -I Tools/offline/many.py "hordepeople forever" "hordepeople retail"
-- Each on an Alliance character, a Horde one, one with no side yet, and with the game's answer unreadable: who stands there,
-- under which name. The enemy and the animal are the same for all; nothing is written.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local side = "Alliance"
local asked, displays = {}, {}
local ns = dofile("Tools/offline/load.lua")(client, nil, function(stand)
	stand.Methods.SetCreature = function(self, id) asked[self] = id end
	stand.Methods.SetDisplayInfo = function(self, id) displays[self] = id end
	InCombatLockdown = function() return false end
end)
UnitFactionGroup = function()
	if side == "error" then error("secret") end
	return side, side
end
local db, L, S = ns.db, ns.L, ns.ShowRow
local checks, fails = 0, 0
local function Check(ok, text, detail)
	checks = checks + 1
	if ok then return end
	fails = fails + 1
	print("FAIL " .. client .. ": " .. text .. (detail ~= nil and (" [" .. tostring(detail) .. "]") or ""))
end
db.handlePlates, db.handleNames, db.nameServiceShow = true, true, "name" -- (the innkeeper's name, not her title alone)
db.shoulderCamNoticed, db.cameraModes, db.cameraControls = true, true, true
for _, key in ipairs({ ns.TURNING_TAB_KEY, ns.HEAD_SWAY_TAB_KEY, ns.MOUSE_LOOK_TAB_KEY, ns.WHEEL_ZOOM_TAB_KEY }) do db[key] = true end
ns.BumpSettings()
for _, entry in ipairs(ns.lazySettingsPages) do if entry.name == "Nameplates" then entry.Make("hordepeople") end end
local P = ns.showPages.Nameplates
local crowd = P.page.crowd
for _, id in ipairs({ "near", "friends", "service" }) do S.SetAlways(P.lineOf[id].rows[id == "near" and "plates" or "names"]) end
P.SetMoment("world")
ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases["Controls"] } })
local views = {}
for _, tab in ipairs({ "turning", "mouse" }) do
	local T = tab == "turning" and ns.controlsPage.turning or ns.mouseLookTab
	if T and T.view and T.view.friend then views[tab] = T.view end
end
Check(next(views) ~= nil, "a Controls picture with people was found")
local sample = ns.MakeNameSample(CreateFrame("Frame", nil, UIParent))
local function Name(row) ns.DrawNameSample(sample, row, {}) return sample.text:GetText() end
local function Shown(f) for _, model in pairs(f.figures) do if model:IsShown() then return model end end end
local function Again(model) local on = model:GetScript("OnShow") if on then on(model) end end

local ALLIANCE = { 376, 6740, "Elwyna", "Innkeeper Allison", FriendlyNPCs = "Stormwind Guard", ServiceNPCs = "Innkeeper Allison",
	ServiceInn = "Innkeeper Allison", ServiceFlight = "Dungar Longdrink", ServiceQuest = "Marshal Dughan" }
local HORDE = { ns.SHOW_HORDE_FRIEND, 6929, false, "Innkeeper Gryshka", FriendlyNPCs = "Orgrimmar Grunt", ServiceNPCs = "Innkeeper Gryshka",
	ServiceInn = "Innkeeper Gryshka", ServiceFlight = "Doras", ServiceQuest = "Gornek" }
local settings = {}
for k, v in pairs(db) do if type(v) ~= "table" then settings[k] = v end end
-- (There and back: a pandaren picks a side with the pages already made.)
for _, now in ipairs({ "Alliance", "Horde", "Neutral", "Horde", "error", "Alliance" }) do
	side = now
	local want = now == "Horde" and HORDE or ALLIANCE
	P.Paint()
	local friend, npc = Shown(crowd.Friendly), Shown(crowd.NPCs)
	Check(asked[friend] == want[1], now .. ": the friend", asked[friend])
	Check(asked[npc] == want[2], now .. ": the NPC", asked[npc])
	Check(displays[Shown(crowd.Enemy)] == 384, now .. ": the enemy is the gnoll")
	local said, host = crowd.Friendly.bits.alone[1]:GetText(), crowd.NPCs.bits.alone[1]:GetText()
	if want[3] then Check(said == want[3], now .. ": the friend's name", said) else Check(said ~= "Elwyna" and said ~= "" and said ~= nil, now .. ": the friend's name", said) end
	Check(host == L[want[4]], now .. ": the NPC's name", host)
	for tab, view in pairs(views) do
		Again(view.friend.model)
		Check(asked[view.friend.model] == want[2], now .. ": Controls, " .. tab, asked[view.friend.model])
		Check(view.friend.name:GetText() == L[want[4]], now .. ": Controls' name, " .. tab, view.friend.name:GetText())
	end
	for row, name in pairs(want) do if type(row) == "string" then Check(Name(row) == L[name], now .. ": Name Style, " .. row, Name(row)) end end
	Check(Name("HostileNPCs") == L["Gnoll Brute"] and Name("Friends") == "Thandril", now .. ": Name Style, the rest as before")
end
-- The tauren in as big a frame as the priestess: a body goes by its diagonal (forever.playermodel.sized-by-diagonal), with room over it.
do
	local mine, theirs = ns.SHOW_BODIES.hordeFriend, ns.SHOW_BODIES.friend
	local wide = math.max(130, theirs.h)
	Check(math.abs(math.sqrt(mine.w ^ 2 + mine.h ^ 2) - math.sqrt(wide ^ 2 + theirs.h ^ 2)) < 1 and mine.h > theirs.h + 8 and mine.mid == theirs.h / 2, "the tauren: as big, more room")
end
-- An NPC the game hasn't met: nothing at first, there once asked again (run q602f). Asked while it's seen, then no more.
do
	local later, seen, loaded, tries = {}, true, false, 0
	local after = C_Timer.After
	C_Timer.After = function(_, fn) later[#later + 1] = fn end
	local function Turn() local list = later later = {} for _, fn in ipairs(list) do fn() end return #list end
	local model = { GetModelFileID = function() return loaded and 1 or nil end, IsVisible = function() return seen end }
	local function Set() tries = tries + 1 end
	ns.AskForModel(model, Set)
	ns.AskForModel(model, Set) -- (shown at once after it's made: one wait, not two)
	Check(tries == 2 and #later == 1, "one wait at a time", #later)
	Turn()
	Check(tries == 3, "asked again", tries)
	loaded = true
	Check(Turn() == 1 and tries == 3 and #later == 0, "there: not asked again", tries)
	loaded = false
	ns.AskForModel(model, Set)
	for _ = 1, 40 do Turn() end
	Check(tries == 14 and #later == 0, "never there: 10 more tries, then no more", tries)
	ns.AskForModel(model, Set)
	seen = false
	Turn()
	Check(tries == 15 and #later == 0, "the page shut: not asked", tries)
	seen = true
	ns.AskForModel(model, Set)
	Check(#later == 1, "shown again: asked again")
	C_Timer.After = after
end
for k, v in pairs(settings) do Check(db[k] == v, "a setting changed: " .. k) end
print(("hordepeople %s: %d checks, %d fail"):format(client, checks, fails))
print(fails == 0 and "ALL PASS" or "FAILED")
os.exit(fails == 0 and 0 or 1)
