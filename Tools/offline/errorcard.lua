-- Error messages card check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/errorcard.lua < /dev/null
-- The game's red error line ("Ability is not ready yet.") shows as the Cards
-- page's Error messages card in the letterbox (CardMoments.lua), the game's
-- line gone while it's up. On the stand-in game with a clock, a letterbox
-- switch and a game line frame of its own: on for a new install and off for
-- a player from before (a profile's Reset bringing it on), the card and
-- the line gone, the same words again keep the card (no new one), newer
-- words replace it, no letterbox / a bigger card / the row off leave the
-- game's line and nothing waiting, yellow lines aren't errors, and a quest's
-- count still goes to its own card; with no letterbox, a new install's words
-- alone at the top with no bar, a player from before's red line kept
-- (2026-12-20). Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)
local now = 100
local timers = {}
local letterbox = true

-- luacheck: push ignore 111 112 113 121 122 212
-- (A player from before the card: settings, a saved profile copy, one that
-- had it on, and a reset point.)
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", combatOnEnter = true, plateNameFriendsV2 = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { cardErrorOn = true } },
	profileResetPoints = { Cinema = { combatOnEnter = true } },
}
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	ERR_QUEST_ADD_ITEM_SII = "%s: %d/%d"
	ERR_QUEST_ADD_KILL_SII = "%s slain: %d/%d"
	ERR_QUEST_ADD_FOUND_SII = "%s: %d/%d"
	ERR_QUEST_ADD_PLAYER_KILL_SII = "Players slain: %d/%d"
	ERR_QUEST_OBJECTIVE_COMPLETE_S = "%s (Complete)"
	ERR_QUEST_UNKNOWN_COMPLETE = "Objective Complete."
	GetGameMessageInfo = function() return nil end
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		rawset(target, name, function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end)
	end
	local errors = CreateFrame("Frame", "UIErrorsFrame", UIParent)
	errors.lines = {}
	rawset(errors, "AddMessage", function(self, text) self.lines[#self.lines + 1] = text end)
	rawset(errors, "Clear", function(self) self.lines = {} end)
end)
-- luacheck: pop
local errors = _G.UIErrorsFrame
ns.LetterboxUp = function() return letterbox end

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
		-- (Every spot's frame: the main one and the letterbox bars' own.)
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
ns.RunMigrations()
-- The update: off for a player from before, on for a new install, a reset
-- bringing it on (the user, 2026-12-07).
Check("on to start with (a new install's)", ns.DEFAULTS.cardErrorOn == true)
Check("player from before: the row off", db.cardErrorOn == false, tostring(db.cardErrorOn))
Check("...in a saved profile copy", db.profiles.Mine.cardErrorOn == false, tostring(db.profiles.Mine.cardErrorOn))
Check("...a copy that had it on keeps it", db.profiles.Theirs.cardErrorOn == true,
	tostring(db.profiles.Theirs.cardErrorOn))
Check("...not in a reset point", db.profileResetPoints.Cinema.cardErrorOn == nil,
	tostring(db.profileResetPoints.Cinema.cardErrorOn))
Check("the update marked done", db.errorCardOffV1 == true)
db.cardErrorOn = true
ns.RunMigrations()
Check("ticked after the update: stays on", db.cardErrorOn == true)
-- A new install: the update leaves it on.
do
	local fresh = { profiles = { Mine = {} } }
	local was = ns.newInstall
	ns.newInstall = true
	ns.db.errorCardOffV1 = nil
	local real = ns.db
	ns.db = fresh
	local ok, err = pcall(ns.RunMigrations)
	ns.db = real
	ns.newInstall = was
	Check("new install: the updates ran", ok, tostring(err))
	Check("new install: left on (nothing written)", fresh.errorCardOffV1 == true and fresh.cardErrorOn == nil
		and fresh.profiles.Mine.cardErrorOn == nil, tostring(fresh.cardErrorOn))
	ns.db.errorCardOffV1 = true
end
Check("in the Combat group, after Leaving combat", (function()
	for _, group in ipairs(ns.CARD_GROUPS) do
		if group.name == "Combat" then
			for i, id in ipairs(group) do
				if id == "error" then return group[i - 1] == "combatOut" end
			end
		end
	end
end)())
local look = ns.CardLook("error")
Check("starts from Danger, in the top bar, letterbox only", ns.CardBase("error") == "danger"
	and look.combatPlace == "top" and look.combatBarFallback == "none",
	tostring(ns.CardBase("error")) .. " " .. tostring(look.combatPlace) .. " " .. tostring(look.combatBarFallback))
Check("the lowest priority", (function()
	for _, event in ipairs(ns.CARD_EVENTS) do
		if event.id ~= "error" and event.priority <= ns.CARD_BY_ID.error.priority then return false end
	end
	return true
end)())

db.cards = true
db.cardErrorOn = true
db.cardQuestProgressOn = true
local function Playing() local card = ns.Cards.Current() return card and card.id or nil end
local function Shown() local card = ns.Cards.Current() return card and card.name or "none" end
local function Waiting() return #select(2, ns.Cards.Queue()) end
local function Reset()
	for _, id in ipairs({ "error", "questProgress", "levelUp" }) do pcall(ns.Cards.Cut, id) end
	Advance(40)
	errors.lines = {}
	letterbox = true
end
-- The game's own red line: RED_FONT_COLOR, its kind.
local function Red(text) errors:AddMessage(text, 1, 0.125, 0.125, 1, 50) end
Check("Error messages allowed on the stand-in", ns.CardAllowed("error"))

Reset()
Red("Ability is not ready yet.")
Advance(0.2)
Check("red line: the card", Playing() == "error" and Shown() == "Ability is not ready yet.", Shown())
Check("red line: the game's line gone", #errors.lines == 0, table.concat(errors.lines, ", "))

-- The same words again (a key pressed again): the same card, the line gone.
local first = ns.Cards.Current()
Advance(0.3)
Red("Ability is not ready yet.")
Advance(0.1)
Check("same words again: the same card", ns.Cards.Current() == first and Waiting() == 0)
Check("same words again: the game's line gone", #errors.lines == 0)

-- Newer words: they replace it.
Red("Out of range.")
Advance(1)
Check("newer words: replace the last", Shown() == "Out of range.", Shown())
Check("newer words: the game's line gone", #errors.lines == 0)
Advance(10)
Check("gone after its time", Playing() == nil, Playing())

-- No letterbox up: the game's line, no card, none waiting.
Reset()
letterbox = false
Red("Not enough mana.")
Advance(0.2)
Check("no letterbox: no card", Playing() == nil and Waiting() == 0, Shown())
Check("no letterbox: the game's line stays", #errors.lines == 1)

-- A bigger card on screen: the game's line, nothing waiting behind it.
Reset()
ns.Cards.Fire("levelUp", { name = "Level 20", sub = "" }, true)
Advance(0.2)
Red("Target not in line of sight.")
Advance(0.2)
Check("bigger card: it stays", Playing() == "levelUp", Playing())
Check("bigger card: none waiting", Waiting() == 0, Waiting())
Check("bigger card: the game's line stays", #errors.lines == 1)

-- The row off: the game's line as it is.
Reset()
db.cardErrorOn = false
Red("Ability is not ready yet.")
Advance(0.2)
Check("row off: no card", Playing() == nil)
Check("row off: the game's line stays", #errors.lines == 1)
db.cardErrorOn = true

-- Never late (the user, 2026-12-08: "Spell is not ready yet." on the card
-- with the spell ready). A newer error cuts in on the first, then a bigger
-- card cuts in on that cut: the newer error used to wait behind it and show
-- once it was over, seconds after its moment.
Reset()
Red("Spell is not ready yet.")
Advance(0.3)
Red("Out of range.")
ns.Cards.Fire("levelUp", { name = "Level 20", sub = "" }, true)
local lateWaiting = 0
for _, card in ipairs(select(2, ns.Cards.Queue())) do if card.id == "error" then lateWaiting = lateWaiting + 1 end end
Check("cut in on by a bigger card: no error waiting", lateWaiting == 0, lateWaiting)
local lateShown
for _ = 1, 150 do
	Advance(0.1)
	if Playing() == "error" and Shown() == "Out of range." then lateShown = true end
end
Check("...and none shown after the bigger card", not lateShown)
-- Another addon's title up: no card, the game's line, and none shown after.
Reset()
local titleUp = true
ns.AddCardWait(function(id) return titleUp and id == "error" and "another addon's title" or nil end)
Red("Spell is not ready yet.")
Advance(0.2)
Check("another addon's title: no card", Playing() == nil, Shown())
Check("another addon's title: the game's line stays", #errors.lines == 1)
titleUp = false
Advance(3)
Check("another addon's title gone: the old error not shown late", Playing() == nil, Shown())

-- Yellow lines aren't errors; a quest's count still gets its own card.
Reset()
errors:AddMessage("Inventory is full.", 1, 1, 0, 1, 51)
Advance(0.2)
Check("yellow line: no error card", Playing() == nil and #errors.lines == 1, Shown())
Reset()
errors:AddMessage("Handful of Oats: 5/8", 1, 1, 0)
Advance(0.2)
Check("quest count: its own card", Playing() == "questProgress", Playing())

-- Spots (the user, 2026-12-07: an error left to the game while a Zone card
-- played low on the screen). In CineMode with its letterbox up, the bars'
-- left, middle and right each play their own card alongside the main spot's;
-- the main spot (Zone, Discovered) still one at a time.
do
	local wasHeight, wasSound = ns.LetterboxHeight, ns.PlayCardCueSound
	local sounds = {}
	ns.LetterboxHeight = function() return 60, 60 end
	ns.PlayCardCueSound = function(id) sounds[#sounds + 1] = id end
	local function Spot(id) local card = ns.Cards.Playing(id) return card and card.spot or "none" end
	local function CutAll()
		for _, id in ipairs({ "error", "questProgress", "levelUp", "zone", "subzone", "discover", "combatIn" }) do
			pcall(ns.Cards.Cut, id)
		end
		Advance(40)
		errors.lines = {}
		letterbox = true
		sounds = {}
	end
	db.letterbox = true
	ns.lastCinematic = true
	CutAll()
	Check("Zone's card starts low on the screen, not in a bar", ns.CardLook("zone").combatPlace ~= "top"
		and ns.CardLook("zone").combatPlace ~= "bottom", tostring(ns.CardLook("zone").combatPlace))
	ns.Cards.Fire("zone", { name = "Elwynn Forest", sub = "" }, true)
	Advance(0.2)
	Red("You cannot attack that target.")
	Advance(0.2)
	Check("spots: the Zone card plays in the main spot", Spot("zone") == "main", Spot("zone"))
	Check("spots: the error plays alongside it, top middle", Spot("error") == "top_center", Spot("error"))
	Check("spots: the game's red line gone", #errors.lines == 0, table.concat(errors.lines, ", "))
	Check("spots: the same words twice more, still the card", (function()
		for _ = 1, 2 do
			Red("You cannot attack that target.")
			Advance(0.3)
			if Spot("error") ~= "top_center" or #errors.lines > 0 then return false end
		end
		return true
	end)())
	Check("spots: the first card's sound only", #sounds == 1 and sounds[1] == "zone", table.concat(sounds, ", "))
	errors:AddMessage("Handful of Oats: 5/8", 1, 1, 0)
	Advance(0.2)
	Check("spots: a Ticker card plays too, top left", Spot("questProgress") == "top_left"
		and Spot("zone") == "main" and Spot("error") == "top_center",
		Spot("questProgress") .. " " .. Spot("zone") .. " " .. Spot("error"))
	-- (The main spot as ever: Discovered cuts in on Zone, never both.)
	ns.Cards.Fire("discover", { name = "Goldshire", sub = "" }, true)
	Advance(1)
	Check("spots: Discovered replaces Zone, never both", Spot("discover") == "main" and Spot("zone") == "none",
		Spot("discover") .. " " .. Spot("zone"))
	Check("spots: Cut finds a bar's card", (function()
		ns.Cards.Cut("questProgress")
		Advance(2)
		return Spot("questProgress") == "none"
	end)())
	-- (Same spot, no room beside it (the stand-in's cards are all 100 wide, its
	-- screen too): Entering combat in the top middle, the error left to the
	-- game. With room: side by side, cardrows.lua.)
	CutAll()
	ns.Cards.Fire("combatIn", { name = "Combat" }, true)
	Advance(0.2)
	Red("You cannot attack that target.")
	Advance(0.2)
	Check("same spot: Entering combat stays", Spot("combatIn") == "top_center", Spot("combatIn"))
	Check("same spot: no error card, none waiting", Spot("error") == "none"
		and #select(2, ns.Cards.Queue(ns.Cards.Playing("combatIn"))) == 0, Spot("error"))
	Check("same spot: the game's line stays", #errors.lines == 1)
	-- (Out of CineMode: one spot for all, as before.)
	CutAll()
	ns.lastCinematic = nil
	ns.Cards.Fire("zone", { name = "Elwynn Forest", sub = "" }, true)
	Advance(0.2)
	Red("You cannot attack that target.")
	Advance(0.2)
	Check("out of CineMode: Zone keeps the one spot, the game's line stays", Spot("zone") == "main"
		and Spot("error") == "none" and #errors.lines == 1, Spot("error"))
	CutAll()
	ns.LetterboxHeight, ns.PlayCardCueSound = wasHeight, wasSound
end

-- A profile's Reset brings it on: with its reset point from before the
-- update, and a built-in with none.
Reset()
db.cardErrorOn = false
ns.SaveProfile()
ns.ResetProfile()
Check("Reset to a reset point from before: on", ns.Setting("cardErrorOn") == true, tostring(ns.Setting("cardErrorOn")))
db.cardErrorOn = false
ns.SaveProfile()
db.profileResetPoints.Cinema = nil
ns.ResetProfile()
-- (What the Reset stores, not ns.Setting: that also asks the Cards heading's tick, off after a Reset since
-- 5bfd869d. The user OK'd the change 2026-12-19.)
Check("Reset of a built-in profile: on", db.cardErrorOn == true, tostring(db.cardErrorOn))

-- With no letterbox up (2026-12-20): a player from before keeps the game's red
-- line (saved as "none"); a new install and a Reset show the words alone at the
-- top, no bar drawn.
do
	Check("no letterbox: the words alone to start with", ns.DEFAULTS.cardBarFallback_error == "words",
		tostring(ns.DEFAULTS.cardBarFallback_error))
	local old = { profiles = { Mine = {}, Theirs = { cardBarFallback_error = "bar" } },
		profileResetPoints = { Cinema = {} } }
	ns.ErrorCardNoBarOffForOld(old)
	Check("player from before: kept on Don't show", old.cardBarFallback_error == "none"
		and old.profiles.Mine.cardBarFallback_error == "none", tostring(old.cardBarFallback_error))
	Check("...their pick stays", old.profiles.Theirs.cardBarFallback_error == "bar")
	Check("...not in a reset point", old.profileResetPoints.Cinema.cardBarFallback_error == nil)
	local fresh, real, was = { profiles = { Mine = {} } }, ns.db, ns.newInstall
	ns.db, ns.newInstall = fresh, true
	pcall(ns.RunMigrations)
	ns.db, ns.newInstall = real, was
	Check("new install: nothing written", fresh.errorCardNoBarKeptV1 == true and fresh.cardBarFallback_error == nil
		and fresh.profiles.Mine.cardBarFallback_error == nil, tostring(fresh.cardBarFallback_error))
	db.profileResetPoints.Cinema = nil
	ns.ResetProfile()
	Check("Reset: the words alone", db.cardBarFallback_error == "words", tostring(db.cardBarFallback_error))
	db.cards, db.cardErrorOn = true, true
	-- (A Reset leaves Card Vision to CineMode: outside it, the game's line.)
	Reset()
	letterbox, db.letterbox, ns.lastCinematic = false, false, nil
	Red("Interrupted")
	Advance(0.2)
	Check("out of CineMode, Card Vision in CineMode only: the game's line", ns.Cards.Playing("error") == nil
		and #errors.lines == 1 and db.outsideCineCards == false, tostring(db.outsideCineCards))
	db.outsideCineCards = true
	for _, cinema in ipairs({ false, true }) do
		local who = cinema and "CineMode, letterbox off" or "out of CineMode"
		Reset()
		letterbox = false
		db.letterbox = false
		ns.lastCinematic = cinema or nil
		Red("Interrupted")
		Advance(0.2)
		local card = ns.Cards.Playing("error")
		Check(who .. ": the card, the game's line gone", card ~= nil and #errors.lines == 0, card and card.name or "none")
		local slot = card and ns.Cards.Spots()[card.spot]
		local cue = slot and slot.frame and slot.frame.cue
		Check(who .. ": no bar drawn", cue ~= nil and cue.barSide == "TOP" and cue.ownBar == false
			and cue.barLead == 0, cue and (tostring(cue.barSide) .. " " .. tostring(cue.ownBar)))
		-- (One spot with no letterbox, as the other choices: never over a Zone card.)
		Reset()
		letterbox = false
		ns.Cards.Fire("zone", { name = "Elwynn Forest", sub = "" }, true)
		Advance(0.2)
		Red("Interrupted")
		Advance(0.2)
		Check(who .. ": a Zone card up, the game's line stays", ns.Cards.Playing("error") == nil
			and #errors.lines == 1 and ns.Cards.Playing("zone") ~= nil, #errors.lines)
		pcall(ns.Cards.Cut, "zone")
	end
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
