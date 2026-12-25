-- A line in a bar's row (the Sleeping bag line's way: ns.Cards.RowMember)
-- when a card comes and the row doesn't fit with it (Visions/Cards.lua:
-- Arrange's "the cards alone" step), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-card-row-lines-give-way.md):
--   python -I Tools/offline/run.py Tools/offline/cardrowlinesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardrowlinesmatrix.lua forever --base <ref>
-- With CineMode's letterbox up, a line in the top bar's middle (off, 200
-- wide, 1500 wide), Entering combat up there or not (300 wide), then an
-- error comes: its words fit beside both (short), only without the line
-- (long), or not even beside Entering combat alone (wider). Lines give way
-- to cards: a line that doesn't fit is put away, never a card. Each card as
-- wide as its words (20 a letter), the screen 1920.
-- Each cell: the error (card: shown; left: to the game), the line (placed,
-- put away, off), and "overlap" if any two shown things touch.
local client = arg and arg[1] or "forever"
local now = 100
local timers = {}
local WIDTH = 1920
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
rawset(UIParent, "GetWidth", function() return WIDTH end)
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
	return (WIDTH - w) / 2, (WIDTH + w) / 2
end
local shifts = {}
local realShift = ns.ShiftCard
ns.ShiftCard = function(frame, x, at)
	shifts[frame] = x
	return realShift(frame, x, at)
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

local lineWidth = 200
ns.Cards.RowMember("linesMatrix", "top_center", function()
	return (WIDTH - lineWidth) / 2, (WIDTH + lineWidth) / 2
end)
local WORDS = { short = 10, long = 70, wider = 85 }
local LINES = { small = 200, wide = 1500 }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "card-row-lines",
	fixed = { client = client },
	dims = {
		{ "line", { "off", "small", "wide" } },
		{ "combat", { "up", "none" } },
		{ "words", { "short", "long", "wider" } },
	},
	cell = function(c)
		db.enabled, db.cards, db.visualEffects, db.letterboxPage, db.letterbox = true, true, true, true, true
		db.combatOnEnter, db.cardErrorOn = true, true
		ns.lastCinematic = true
		for _, id in ipairs({ "error", "combatIn" }) do pcall(ns.Cards.Cut, id) end
		ns.Cards.RowJoin("linesMatrix", false)
		Advance(40)
		for _, slot in pairs(ns.Cards.Spots()) do wipe(slot.waiting) end
		for k in pairs(shifts) do shifts[k] = nil end
		if c.line ~= "off" then
			lineWidth = LINES[c.line]
			ns.Cards.RowJoin("linesMatrix", true)
			Advance(0.2)
		end
		local combat = { name = "Entering Combat" } -- (300)
		if c.combat == "up" then
			ns.Cards.Fire("combatIn", combat, true)
			Advance(0.2)
		end
		local card = { name = string.rep("W", WORDS[c.words]), sub = "" }
		ns.Cards.Fire("error", card, true)
		Advance(0.2)
		-- What's shown, each as moved: left, right.
		local boxes, errorUp = {}, false
		for _, slot in pairs(ns.Cards.Spots()) do
			if slot.current and slot.frame then
				local left, right = ns.CardSpan(slot.frame)
				local shift = shifts[slot.frame] or 0
				if left then boxes[#boxes + 1] = { left + shift, right + shift } end
				if slot.current == card then errorUp = true end
			end
		end
		local shift, blocked = ns.Cards.RowShift("linesMatrix")
		local lineWord = c.line == "off" and "off" or blocked and "away" or "placed"
		if lineWord == "placed" then
			boxes[#boxes + 1] = { (WIDTH - lineWidth) / 2 + shift, (WIDTH + lineWidth) / 2 + shift }
		end
		local overlap = false
		for i = 1, #boxes do
			for j = i + 1, #boxes do
				if boxes[i][1] < boxes[j][2] and boxes[j][1] < boxes[i][2] then overlap = true end
			end
		end
		ns.Cards.RowJoin("linesMatrix", false)
		return ("error=%s line=%s%s"):format(errorUp and "card" or "left", lineWord, overlap and " overlap" or "")
	end,
	pins = {
		-- (Room for all: the error shown, the line placed beside.)
		{ "", "error=card line=placed" },
		{ "line=off", "error=card line=off" },
		{ "line=off combat=up words=wider", "error=left line=off" },
		-- (No room for the line too: the line put away, the card shown.)
		{ "line=small combat=up words=long", "error=card line=away" },
		{ "line=small combat=none words=wider", "error=card line=away" },
		{ "line=wide combat=up", "error=card line=away" },
		{ "line=wide combat=none words=long", "error=card line=away" },
		{ "line=wide combat=none words=wider", "error=card line=away" },
		-- (No room beside Entering combat even without the line: the error left
		-- to the game, the line stays. Before: the error went beside anyway,
		-- over Entering combat, and the line was put away.)
		{ "combat=up words=wider line=small", "error=left line=placed" },
		{ "combat=up words=wider line=wide", "error=left line=placed" },
	},
})
