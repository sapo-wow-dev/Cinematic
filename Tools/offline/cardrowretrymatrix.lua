-- The same card coming again to a bar's row that had no room for it
-- (Visions/Cards.lua: Beside's kept no room), every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-card-row-cut-in.md):
--   python -I Tools/offline/run.py Tools/offline/cardrowretrymatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardrowretrymatrix.lua forever --base <ref>
-- With CineMode's letterbox up, Entering combat and a Rested card in the top
-- bar's middle; an error comes with no room beside them (a long Rested name,
-- or a Quest progress card in the top left the row would touch). Then
-- something changes, or nothing, and the same error (or one with fewer
-- words) comes again: does it show beside them now? The answer must be the
-- one a fresh look gives, whatever was kept from the first try. Each card as
-- wide as its words (20 a letter), the screen 1920 (2560 when it grows).
-- Each cell: the first try and the second (card: shown beside; left: to the
-- game).
local client = arg and arg[1] or "forever"
local now = 100
local timers = {}
local width = 1920
local function Install()
	-- luacheck: push ignore 111 112 113 121 122 212
	CinematicDB = CinematicDB or {}
	CinematicDB.loadVisions = true
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	GetGameMessageInfo = function() return nil end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
ns.LetterboxUp = function() return true end
ns.LetterboxHeight = function() return 60, 60 end
rawset(UIParent, "GetWidth", function() return width end)
rawset(UIParent, "GetHeight", function() return 1080 end)
ns.PlayCardCueSound = function() end

local function SlotOf(frame)
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.frame == frame then return slot end
	end
end
ns.CardSpan = function(frame)
	local slot = SlotOf(frame)
	local card = slot and slot.current
	if not card then return nil end
	local w = 20 * #tostring(card.name)
	local align = slot.spot:match("^%a+_(%a+)")
	if align == "left" then return 40, 40 + w end
	if align == "right" then return width - 40 - w, width - 40 end
	return (width - w) / 2, (width + w) / 2
end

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
		for _, slot in pairs(ns.Cards.Spots()) do
			local update = slot.frame and slot.frame._scripts and slot.frame._scripts.OnUpdate
			if update then pcall(update, slot.frame, 0.1) end
		end
	end
end
local function Up(card)
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.current == card then return true end
	end
	return false
end
local function Try(words)
	local card = { name = words, sub = "" }
	local fired = ns.Cards.Fire("error", card, true)
	if fired and Up(card) then return "card" end
	return fired and "queued" or "left"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "card-row-retry",
	fixed = { client = client },
	dims = {
		{ "blocker", { "longName", "leftCard" } },
		-- (A line joining between isn't a dimension: Arrange's strict check
		-- drops the newest card, not the line, when the two don't fit (Lay
		-- sorts the list by age first), so the error went beside a long name it
		-- doesn't fit beside, on the old code too. Fixed on its own card,
		-- 2026-12-10-card-row-lines-give-way.md, cardrowlinesmatrix.lua.)
		{ "between", { "nothing", "restedGone", "leftGone", "wider", "fewerWords", "otherWords" } },
	},
	cell = function(c)
		db.enabled, db.cards, db.visualEffects, db.letterboxPage, db.letterbox = true, true, true, true, true
		db.combatOnEnter, db.cardRestedOn, db.cardErrorOn, db.cardQuestProgressOn = true, true, true, true
		ns.lastCinematic = true
		width = 1920
		for _, id in ipairs({ "error", "combatIn", "rested", "questProgress" }) do pcall(ns.Cards.Cut, id) end
		Advance(40)
		for _, slot in pairs(ns.Cards.Spots()) do wipe(slot.waiting) end
		ns.Cards.Fire("combatIn", { name = "Entering Combat" }, true) -- (300)
		Advance(0.2)
		local long = c.blocker == "longName"
		ns.Cards.Fire("rested", { name = long and string.rep("R", 60) or "Goldshire", sub = "" }, true)
		Advance(0.2)
		if not long then
			-- (Its right end at 540 + the gap: the middle's row with an error
			-- (876 wide, from 522) would touch it, without (528, from 696) not.)
			ns.Cards.Fire("questProgress", { name = string.rep("Q", 25), sub = "" }, true)
			Advance(0.2)
		end
		local first = Try("Not enough rage") -- (300)
		Advance(0.2)
		local words = "Not enough rage"
		if c.between == "restedGone" then
			ns.Cards.Cut("rested")
			Advance(1)
		elseif c.between == "leftGone" then
			ns.Cards.Cut("questProgress")
			Advance(1)
		elseif c.between == "wider" then
			width = 2560
		elseif c.between == "fewerWords" then
			words = "No"
		elseif c.between == "otherWords" then
			words = "Not enough mana"
		end
		local second = Try(words)
		return ("first=%s second=%s"):format(first, second)
	end,
	pins = {
		-- (Nothing changed, or other words as wide: still no room, the game's
		-- line left as the first time.)
		{ "", "first=left second=left" },
		-- (Room made: the card that blocked it gone, the screen wider, fewer
		-- words: beside them now.)
		{ "between=restedGone", "first=left second=card" },
		{ "between=wider", "first=left second=card" },
		{ "between=fewerWords", "first=left second=card" },
		{ "blocker=leftCard between=leftGone", "first=left second=card" },
	},
})
