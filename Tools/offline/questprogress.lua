-- Quest progress card check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/questprogress.lua < /dev/null
-- The game's yellow "Handful of Oats: 5/8" line as a quest's objective counts
-- up shows as the Cards page's Quest progress card (CardMoments.lua), and
-- the game's line goes while the card's on screen. On the stand-in game with
-- a clock and a game line frame of its own: heard by the event first and by
-- the line first, a newer count replacing the last, (Complete) and
-- Objective Complete., other yellow lines, red lines, the row off and a
-- bigger card playing leave the game's line. Then the update (a player from
-- before: off in their settings and profile copies, not their reset
-- points) and a profile's Reset bringing it on. Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)
local now = 100
local timers = {}
local KINDS = { [290] = "ERR_QUEST_ADD_ITEM_SII", [291] = "ERR_QUEST_ADD_KILL_SII",
	[294] = "ERR_QUEST_OBJECTIVE_COMPLETE_S", [295] = "ERR_QUEST_UNKNOWN_COMPLETE", [50] = "ERR_INV_FULL",
	[60] = "ERR_LOOT_ROLL_STATUS", [299] = "ERR_QUEST_UNLISTED_TEST" }

-- luacheck: push ignore 111 112 113 121 122 212
-- (A player from before the card: settings, a saved profile copy, one that
-- had it on, and a reset point.)
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", combatOnEnter = true, plateNameFriendsV2 = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { cardQuestProgressOn = true } },
	profileResetPoints = { Cinema = { combatOnEnter = true } },
}
local ns, wow = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	ERR_QUEST_ADD_ITEM_SII = "%s: %d/%d"
	ERR_QUEST_ADD_KILL_SII = "%s slain: %d/%d"
	ERR_QUEST_ADD_FOUND_SII = "%s: %d/%d"
	ERR_QUEST_ADD_PLAYER_KILL_SII = "Players slain: %d/%d"
	ERR_QUEST_OBJECTIVE_COMPLETE_S = "%s (Complete)"
	ERR_QUEST_UNKNOWN_COMPLETE = "Objective Complete."
	GetGameMessageInfo = function(kind) return KINDS[kind] end
	-- (Hooks run, as in the game: the stand-in's never do.)
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		rawset(target, name, function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end)
	end
	-- The game's line frame: the lines on it now.
	local errors = CreateFrame("Frame", "UIErrorsFrame", UIParent)
	errors.lines = {}
	rawset(errors, "AddMessage", function(self, text) self.lines[#self.lines + 1] = text end)
	rawset(errors, "Clear", function(self) self.lines = {} end)
end)
-- luacheck: pop

local function Advance(seconds)
	local stop = now + seconds
	while now < stop - 1e-9 do
		now = math.min(stop, now + 0.1)
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now + 1e-9 then
				due[#due + 1] = timers[i]
				table.remove(timers, i)
			end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do pcall(timer.fn) end
		-- (Every spot's: a card in a letterbox bar plays on its own frame.)
		for _, slot in pairs(ns.Cards.Spots()) do
			local screen = slot.frame
			local update = screen and screen._scripts and screen._scripts.OnUpdate
			if update then pcall(update, screen, 0.1) end
		end
	end
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
local errors = _G.UIErrorsFrame

-- The update, for a player from before it.
Check("not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
Check("on to start with (a new install's)", ns.DEFAULTS.cardQuestProgressOn == true)
Check("player from before: the row off", db.cardQuestProgressOn == false, tostring(db.cardQuestProgressOn))
Check("...in a saved profile copy", db.profiles.Mine.cardQuestProgressOn == false,
	tostring(db.profiles.Mine.cardQuestProgressOn))
Check("...a copy that had it on keeps it", db.profiles.Theirs.cardQuestProgressOn == true,
	tostring(db.profiles.Theirs.cardQuestProgressOn))
Check("...not in a reset point", db.profileResetPoints.Cinema.cardQuestProgressOn == nil,
	tostring(db.profileResetPoints.Cinema.cardQuestProgressOn))
Check("the update marked done", db.questProgressOffV1 == true)
db.cardQuestProgressOn = true
ns.RunMigrations()
Check("ticked after the update: stays on", db.cardQuestProgressOn == true)
-- An objective done in the top middle: off to start with again (the user,
-- 2026-12-26); who had it on keeps it (revivedhigher.lua).
Check("done in the middle: off to start with", ns.DEFAULTS.cardQuestDoneCenter == false)
Check("done in the middle: player from before off", db.cardQuestDoneCenter == false,
	tostring(db.cardQuestDoneCenter))
Check("...in a saved profile copy", db.profiles.Mine.cardQuestDoneCenter == false,
	tostring(db.profiles.Mine.cardQuestDoneCenter))
Check("...not in a reset point", db.profileResetPoints.Cinema.cardQuestDoneCenter == nil,
	tostring(db.profileResetPoints.Cinema.cardQuestDoneCenter))
Check("...the update marked done", db.questDoneCenterOffV1 == true)
do
	local fresh = { profiles = { Mine = {} } }
	local was, real = ns.newInstall, ns.db
	ns.newInstall, ns.db = true, fresh
	local ok, err = pcall(ns.RunMigrations)
	ns.db, ns.newInstall = real, was
	Check("done in the middle: new install's updates ran", ok, tostring(err))
	Check("done in the middle: new install left at the start (nothing written)",fresh.questDoneCenterOffV1 == true
		and fresh.cardQuestDoneCenter == nil and fresh.profiles.Mine.cardQuestDoneCenter == nil,
		tostring(fresh.cardQuestDoneCenter))
end
Check("done in the middle, off: a (Complete) card has no look of its own (top left as before)",
	ns.CardQuestProgressCard("Handful of Oats (Complete)", "ERR_QUEST_OBJECTIVE_COMPLETE_S").look == nil
	and ns.CardSequences.questProgress()[3].look == nil)
db.cardQuestDoneCenter = true

-- The card.
db.cards = true
db.cardQuestProgressOn = true
local function Playing() local card = ns.Cards.Current() return card and card.id or nil end
local function Shown() local card = ns.Cards.Current() return card and (card.name .. "|" .. card.sub) or "none" end
local function Reset()
	for _, id in ipairs({ "questProgress", "levelUp" }) do pcall(ns.Cards.Cut, id) end
	Advance(40)
	errors.lines = {}
end
-- The game's frame hearing the event before us (its line written first),
-- or after us.
-- (The game's own line carries its kind: UIErrorsMixin:TryDisplayMessage.)
local function GameFirst(kind, text)
	errors:AddMessage(text, 1, 1, 0, 1, kind)
	wow.Fire("UI_INFO_MESSAGE", kind, text)
end
local function OursFirst(kind, text)
	wow.Fire("UI_INFO_MESSAGE", kind, text)
	errors:AddMessage(text, 1, 1, 0, 1, kind)
end
Check("Quest progress allowed on the stand-in", ns.CardAllowed("questProgress"))
Check("in the Your story group", (function()
	for _, group in ipairs(ns.CARD_GROUPS) do
		if group.name == "Your story" then
			for _, id in ipairs(group) do
				if id == "questProgress" then return true end
			end
		end
	end
end)())
Check("starts from the Ticker style (top bar, left end)", ns.CardBase("questProgress") == "ticker"
	and ns.CardLook("questProgress").combatPlace == "top" and ns.CardLook("questProgress").combatAlign == "left",
	ns.CardBase("questProgress"))

Reset()
OursFirst(290, "Handful of Oats: 5/8")
Advance(0.2)
Check("event first: the card", Playing() == "questProgress" and Shown() == "Handful of Oats|5/8", Shown())
Check("event first: the game's line gone", #errors.lines == 0, table.concat(errors.lines, ", "))

Reset()
GameFirst(290, "Handful of Oats: 5/8")
Advance(0.2)
Check("line first: the card", Playing() == "questProgress" and Shown() == "Handful of Oats|5/8", Shown())
Check("line first: the game's line gone", #errors.lines == 0, table.concat(errors.lines, ", "))
Check("heard both ways: one card", #select(2, ns.Cards.Queue()) == 0)

-- A newer count while the last one's on screen: it replaces it.
Advance(0.5)
GameFirst(290, "Handful of Oats: 6/8")
Advance(1)
Check("newer count: replaces the last", Shown() == "Handful of Oats|6/8", Shown())
Check("newer count: the game's line gone", #errors.lines == 0, table.concat(errors.lines, ", "))

Reset()
OursFirst(291, "Kobold Vermin slain: 3/10")
Advance(0.2)
Check("kill count", Shown() == "Kobold Vermin slain|3/10", Shown())

Reset()
GameFirst(294, "Handful of Oats (Complete)")
Advance(0.2)
Check("objective done", Shown() == "Handful of Oats|Complete", Shown())
Check("objective done: the game's line gone", #errors.lines == 0)

Reset()
OursFirst(295, "Objective Complete.")
Advance(0.2)
Check("Objective Complete.", Shown() == "Objective Complete.|", Shown())

-- A quest done the moment it's taken (the user, 2026-12-10, Forever log
-- 15:07:16 and 15:07:33): the game's full count and its nameless
-- "Objective Complete." 0.05 s apart, in either order. One card, the
-- quest's objective named, Complete; both game lines gone.
Reset()
GameFirst(295, "Objective Complete.")
Advance(0.05)
GameFirst(290, "Surplus Crops: 1/1")
Advance(1)
Check("taken done, bare first: one named card", Shown() == "Surplus Crops|Complete", Shown())
Check("...nothing waiting", #select(2, ns.Cards.Queue()) == 0)
Check("...both game lines gone", #errors.lines == 0, table.concat(errors.lines, ", "))
Reset()
OursFirst(290, "Surplus Crops: 1/1")
Advance(0.05)
OursFirst(295, "Objective Complete.")
Advance(1.5)
Check("taken done, count first: one named card", Shown() == "Surplus Crops|Complete", Shown())
Check("...both game lines gone", #errors.lines == 0, table.concat(errors.lines, ", "))
-- (Words only, no kind: the same.)
Reset()
errors:AddMessage("Surplus Crops: 1/1", 1, 1, 0)
Advance(0.05)
errors:AddMessage("Objective Complete.", 1, 1, 0)
Advance(1.5)
Check("taken done, words only: one named card", Shown() == "Surplus Crops|Complete", Shown())
-- (Not together: as ever. A count not full and then the bare line; a full
-- count long after the bare line.)
Reset()
GameFirst(290, "Surplus Crops: 1/2")
Advance(0.05)
GameFirst(295, "Objective Complete.")
Advance(1.5)
Check("count not full, then bare: the bare words", Shown() == "Objective Complete.|", Shown())
Reset()
GameFirst(290, "Surplus Crops: 1/1")
Advance(1)
GameFirst(295, "Objective Complete.")
Advance(1.5)
Check("full count 1 s before: the bare words", Shown() == "Objective Complete.|", Shown())
Reset()
GameFirst(295, "Objective Complete.")
Advance(1)
GameFirst(290, "Surplus Crops: 1/1")
Advance(1)
Check("full count 1 s after: the count", Shown() == "Surplus Crops|1/1", Shown())
-- The bare words under a kind we don't list (the user, 2026-12-10 17:36:
-- taking Wheeler's Fleeing Steeds, the game's "Objective Complete." stayed
-- and the log had no quest line: dropped by its kind before its words were
-- read). 299 stands for any such kind; the real one isn't known yet.
for _, order in ipairs({ "event first", "line first" }) do
	Reset()
	local Send = order == "event first" and OursFirst or GameFirst
	Send(299, "Objective Complete.")
	Advance(0.2)
	Check("bare words, a kind we don't list (" .. order .. "): the done card",
		Playing() == "questProgress" and Shown() == "Objective Complete.|", Shown())
	Check("...the game's line gone", #errors.lines == 0, table.concat(errors.lines, ", "))
	Reset()
	Send(290, "Surplus Crops: 1/1")
	Advance(0.05)
	Send(299, "Objective Complete.")
	Advance(1.5)
	Check("...with a full count just before (" .. order .. "): one named card",
		Shown() == "Surplus Crops|Complete", Shown())
	Check("...both game lines gone", #errors.lines == 0, table.concat(errors.lines, ", "))
end
-- (A quest kind we don't take, other words: no card, and the log names it.)
Reset()
local logged = #ns.db.log
OursFirst(299, "Something new: quest words")
Advance(0.2)
Check("a quest kind we don't take: no card", Playing() == nil, Shown())
Check("...the game's line stays", #errors.lines == 1, #errors.lines)
Check("...the log names its kind", (ns.db.log[logged + 1] or ""):find("ERR_QUEST_UNLISTED_TEST", 1, true) ~= nil,
	ns.db.log[logged + 1])

-- Not a quest's line: no card, the game's line stays.
Reset()
GameFirst(50, "Inventory is full.")
Advance(0.2)
Check("other yellow line: no card", Playing() == nil, Playing())
Check("other yellow line: stays", #errors.lines == 1)
Reset()
OursFirst(60, "Need roll: 3/5")
Advance(0.2)
Check("another kind with a count in it: no card", Playing() == nil, Shown())
Check("another kind with a count in it: stays", #errors.lines == 1)
Reset()
GameFirst(60, "Greed roll: 2/5")
Advance(0.2)
Check("...the game's frame hearing it first: no card", Playing() == nil, Shown())
Check("...the game's frame hearing it first: stays", #errors.lines == 1)
-- (The quest map writes its line straight there, with no kind: its words.)
Reset()
errors:AddMessage("Scout the farm: 1/1", 1, 1, 0)
Advance(0.2)
Check("quest map's own line (no kind): the card", Shown() == "Scout the farm|1/1", Shown())
Check("quest map's own line: gone", #errors.lines == 0)
Reset()
errors:AddMessage("Ammo: 3/5", 1, 0.1, 0.1)
Advance(0.2)
Check("red line with a count: no card", Playing() == nil, Shown())
Check("red line with a count: stays", #errors.lines == 1)

-- The row off: the game's line as it is.
Reset()
db.cardQuestProgressOn = false
GameFirst(290, "Handful of Oats: 7/8")
Advance(0.2)
Check("row off: no card", Playing() == nil, Shown())
Check("row off: the game's line stays", #errors.lines == 1)
db.cardQuestProgressOn = true

-- A bigger card playing: ours waits, the game's line stays.
Reset()
ns.Cards.Fire("levelUp", { name = "Level 12", sub = "" }, true)
Advance(0.2)
GameFirst(290, "Handful of Oats: 8/8")
Advance(0.2)
Check("bigger card playing: it stays on screen", Playing() == "levelUp", Playing())
Check("bigger card playing: the game's line stays", #errors.lines == 1, #errors.lines)

-- An objective done stands out (the user, 2026-12-09): with CineMode's
-- letterbox up, the top bar's middle and its words a bit bigger; the counts
-- stay in the left end. Both on screen at once, each in its own spot.
do
	local wasHeight, wasLetterbox = ns.LetterboxHeight, db.letterbox
	ns.LetterboxHeight = function() return 60, 60 end
	local function In(spot)
		local slot = ns.Cards.Spots()[spot]
		local card = slot and slot.current
		return card and (card.id .. ":" .. card.name .. "|" .. card.sub) or "none"
	end
	local function CutAll()
		for _, id in ipairs({ "questProgress", "levelUp", "error", "combatIn" }) do pcall(ns.Cards.Cut, id) end
		Advance(40)
		errors.lines = {}
	end
	db.letterbox, ns.lastCinematic = true, true
	CutAll()
	local own = ns.CardLook("questProgress")
	local done = ns.CardQuestProgressCard("Handful of Oats (Complete)", "ERR_QUEST_OBJECTIVE_COMPLETE_S")
	local count = ns.CardQuestProgressCard("Handful of Oats: 8/8", "ERR_QUEST_ADD_ITEM_SII")
	Check("done: its own look, centered", done.look and done.look.combatAlign == "center",
		done.look and done.look.combatAlign)
	Check("done: its words bigger in a bar", done.look and math.abs(done.look.combatBarScale
		- own.combatBarScale * 1.15) < 1e-6, done.look and (done.look.combatBarScale .. " vs " .. own.combatBarScale))
	Check("done: ...and off one", done.look and math.abs(done.look.combatSize - own.combatSize * 1.15) < 1e-6,
		done.look and done.look.combatSize)
	Check("done: the rest its event's (color)", done.look and done.look.combatInR == own.combatInR
		and done.look.combatHoldIn == own.combatHoldIn)
	Check("a count: no look of its own (the Cards page's)", count.look == nil)
	Check("Objective Complete.: the done look too",
		ns.CardQuestProgressCard("Objective Complete.", "ERR_QUEST_UNKNOWN_COMPLETE").look == done.look)
	Check("...heard by its words only", ns.CardQuestProgressCard("Objective Complete.").look == done.look)
	Check("done look made once", ns.CardQuestProgressCard("Wolf Pelt (Complete)").look == done.look)
	-- (The Cards page's size for Quest progress: the done card's follows it.)
	local wasScale = db.cardBarScale_questProgress
	db.cardBarScale_questProgress = 0.7
	Check("done: follows the Cards page's size", math.abs(done.look.combatBarScale - 0.7 * 1.15) < 1e-6,
		done.look.combatBarScale)
	db.cardBarScale_questProgress = wasScale
	Check("spots: a done card goes top middle", select(2, ns.Cards.InSpot("questProgress", done)) == "top_center",
		select(2, ns.Cards.InSpot("questProgress", done)))
	Check("spots: a count stays top left", select(2, ns.Cards.InSpot("questProgress", count)) == "top_left",
		select(2, ns.Cards.InSpot("questProgress", count)))
	-- (The last count and its (Complete) one after the other: both on screen.)
	GameFirst(290, "Handful of Oats: 8/8")
	Advance(0.2)
	GameFirst(294, "Handful of Oats (Complete)")
	Advance(0.2)
	Check("8/8 then Complete: the count top left", In("top_left") == "questProgress:Handful of Oats|8/8",
		In("top_left"))
	Check("...Complete top middle", In("top_center") == "questProgress:Handful of Oats|Complete", In("top_center"))
	Check("...both game lines gone", #errors.lines == 0, table.concat(errors.lines, ", "))
	-- (The count is put away as the done card comes: at 0.2 s it's still
	-- fading out above, then gone; one quest card at a time. Checkup
	-- 2026-12-10, card Tools/audits/2026-12-10-quest-done-card.md.)
	Advance(1)
	Check("...then the count gone, Complete still top middle", In("top_left") == "none"
		and In("top_center") == "questProgress:Handful of Oats|Complete", In("top_left") .. " / " .. In("top_center"))
	-- (The top middle's other cards: an error gives way, Entering combat doesn't.)
	CutAll()
	ns.Cards.Fire("error", { name = "Ability is not ready yet.", sub = "" }, true)
	Advance(0.2)
	GameFirst(294, "Handful of Oats (Complete)")
	Advance(1.5)
	Check("an error card up: Complete cuts in", In("top_center") == "questProgress:Handful of Oats|Complete",
		In("top_center"))
	CutAll()
	ns.Cards.Fire("combatIn", { name = "Combat", sub = "" }, true)
	Advance(0.2)
	GameFirst(294, "Handful of Oats (Complete)")
	Advance(0.2)
	Check("Entering combat up: it stays", In("top_center"):match("^combatIn") ~= nil, In("top_center"))
	Check("...the game's line stays", #errors.lines == 1, #errors.lines)
	-- (The Cards page's Test: its last card, the done one, top middle too.)
	local sequence = ns.CardSequences.questProgress()
	Check("Test's Complete card: the done look", sequence[#sequence].look == done.look
		and sequence[1].look == nil)
	-- (No letterbox: the one main spot, as ever.)
	CutAll()
	ns.lastCinematic = nil
	Check("out of CineMode: the main spot", select(2, ns.Cards.InSpot("questProgress", done)) == "main",
		select(2, ns.Cards.InSpot("questProgress", done)))
	CutAll()
	ns.LetterboxHeight = wasHeight
	db.letterbox = wasLetterbox
end

-- A profile's Reset brings it on: with its reset point from before the
-- update, and a built-in with none.
Reset()
db.cardQuestProgressOn = false
ns.SaveProfile()
ns.ResetProfile()
Check("Reset to a reset point from before: on", ns.Setting("cardQuestProgressOn") == true,
	tostring(ns.Setting("cardQuestProgressOn")))
db.cardQuestProgressOn = false
ns.SaveProfile()
db.profileResetPoints.Cinema = nil
ns.ResetProfile()
-- (What the Reset stores, not ns.Setting: that also asks the Quest heading's tick, off after a Reset since
-- 5bfd869d. The user OK'd the change 2026-12-19.)
Check("Reset of a built-in profile: on", db.cardQuestProgressOn == true,
	tostring(db.cardQuestProgressOn))
-- (Done in the middle: a Reset turns it off, with a reset point that has
-- none saved and with no reset point.)
db.profileResetPoints.Cinema = { combatOnEnter = true }
db.cardQuestDoneCenter = true
ns.SaveProfile()
ns.ResetProfile()
Check("done in the middle: Reset to a reset point from before: off", ns.Setting("cardQuestDoneCenter") == false,
	tostring(ns.Setting("cardQuestDoneCenter")))
db.cardQuestDoneCenter = true
ns.SaveProfile()
db.profileResetPoints.Cinema = nil
ns.ResetProfile()
Check("done in the middle: Reset of a built-in profile: off", ns.Setting("cardQuestDoneCenter") == false,
	tostring(ns.Setting("cardQuestDoneCenter")))
Check("...and the (Complete) card is top left again",
	ns.CardQuestProgressCard("Handful of Oats (Complete)", "ERR_QUEST_OBJECTIVE_COMPLETE_S").look == nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
