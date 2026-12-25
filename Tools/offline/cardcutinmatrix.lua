-- A card cutting in on a bar's row (Visions/Cards.lua: Fire's row branch,
-- Next, Beside), every state (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-card-row-cut-in.md):
--   python -I Tools/offline/run.py Tools/offline/cardcutinmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardcutinmatrix.lua forever --base <ref>
-- With CineMode's letterbox up, the top bar's middle holds a row: Kill
-- streak (A, priority 55) and a Rested card (B, 25), or B alone. A third
-- card C comes: Entering combat (50, more important than B, less than A),
-- another Rested card (B's own event: it replaces B), or an error replacing
-- an error B (a now card). C's words: short (fits beside both), long (fits only in B's place)
-- or wider (fits alone, never beside A). Out of CineMode: the one spot, as
-- before. Each card as wide as its words (20 a letter), the screen 1920.
-- Each cell, over the 12 s after C comes: what Fire said, B (kept its time,
-- or cut within 1 s), C (beside at once, soon after B's fade, later, never),
-- and "overlap" if C ever drew over A.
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
-- (Each card's box: as wide as its words, where it'd be alone in its place.)
ns.CardSpan = function(frame)
	local slot = SlotOf(frame)
	local card = slot and slot.current
	if not card then return nil end
	local w = 20 * #tostring(card.name)
	local align = slot.spot:match("^%a+_(%a+)")
	if align == "left" then return 40, 40 + w end
	if align == "right" then return WIDTH - 40 - w, WIDTH - 40 end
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
-- The lane a card (the table itself) is up in, or nil.
local function LaneOf(card)
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.current == card then return slot end
	end
end
local function Box(slot)
	local left, right = ns.CardSpan(slot.frame)
	if not left then return nil end
	local shift = shifts[slot.frame] or 0
	return left + shift, right + shift
end

local WORDS = { short = 10, long = 70, wider = 85 }
local function Reset()
	for _, id in ipairs({ "error", "combatIn", "rested", "streak" }) do pcall(ns.Cards.Cut, id) end
	Advance(40)
	for _, slot in pairs(ns.Cards.Spots()) do wipe(slot.waiting) end
	for k in pairs(shifts) do shifts[k] = nil end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "card-row-cut-in",
	fixed = { client = client },
	dims = {
		{ "letterbox", { "on", "off" } },
		{ "up", { "A+B", "B" } },
		{ "comer", { "higher", "same", "sameNow" } },
		{ "words", { "short", "long", "wider" } },
	},
	cell = function(c)
		db.enabled, db.cards, db.letterbox, db.letterboxPage, db.visualEffects = true, true, true, true, true
		db.combatOnEnter, db.cardRestedOn, db.cardStreakOn, db.cardErrorOn = true, true, true, true
		ns.lastCinematic = c.letterbox == "on" or nil
		Reset()
		local bId = c.comer == "sameNow" and "error" or "rested"
		local a, b = { name = "Kill streak 5x" }, { name = "Goldshire", sub = "" } -- (280 and 180 wide)
		local cId = c.comer == "higher" and "combatIn" or bId
		local cc = { name = string.rep("W", WORDS[c.words]), sub = "" }
		if c.up == "A+B" then
			ns.Cards.Fire("streak", a, true)
			Advance(0.2)
		end
		ns.Cards.Fire(bId, b, true)
		Advance(0.2)
		local bUp = LaneOf(b) ~= nil
		if c.up == "A+B" and c.letterbox == "on" and not (LaneOf(a) and bUp) then return "setup: A or B not up" end
		local fired = ns.Cards.Fire(cId, cc, true)
		local bGone, cAt, overlap
		local start = now
		for _ = 1, 120 do
			if not cAt and LaneOf(cc) then cAt = now - start end
			if not bGone and not LaneOf(b) then bGone = now - start end
			local la, lc = LaneOf(a), LaneOf(cc)
			if la and lc and la ~= lc and not (la.frame.cue and la.frame.cue.cutAt) then
				local al, ar = Box(la)
				local cl, cr = Box(lc)
				if al and cl and al < cr and cl < ar then overlap = true end
			end
			Advance(0.1)
		end
		local bWord = not bUp and "waiting" or bGone and bGone < 1 and "cut" or "kept"
		local cWord = not cAt and "never" or cAt < 0.05 and "beside" or cAt < 1.5 and "soon" or "later"
		if cAt and cAt < 0.05 and bGone and bGone < 0.05 then cWord = "replaced" end
		return ("fire=%s B=%s C=%s%s"):format(fired and "yes" or "no", bWord, cWord, overlap and " overlap" or "")
	end,
	pins = {
		-- (A card replacing its own event's, or cutting in on the only card
		-- up: in its place soon after the quick fade, as ever.)
		{ "", "fire=yes B=cut C=soon" },
		-- (Room beside them: beside at once, nothing cut.)
		{ "letterbox=on comer=higher words=short", "fire=yes B=kept C=beside" },
		{ "letterbox=on up=B comer=higher words=long", "fire=yes B=kept C=beside" },
		-- (No room beside A even in B's place: B keeps its time, C waits for
		-- room (here A's end); an error is left to the game. Before the fix:
		-- B cut at once and C shown only later or never.)
		{ "letterbox=on up=A+B words=wider", "fire=yes B=kept C=later" },
		{ "letterbox=on up=A+B comer=sameNow words=wider", "fire=no B=kept C=never" },
		-- (No letterbox: the one spot, B waiting behind A, as before.)
		{ "letterbox=off up=A+B comer=higher", "fire=yes B=waiting C=never" },
		{ "letterbox=off up=A+B comer=same", "fire=yes B=waiting C=later" },
		{ "letterbox=off up=A+B comer=sameNow", "fire=no B=waiting C=never" },
	},
})
