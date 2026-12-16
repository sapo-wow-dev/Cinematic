-- Card rows check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cardrows.lua < /dev/null
-- The user, 2026-12-10: "for the letterbox cards we should have something
-- that allows multiple cards to be placed side by side if needed. you could
-- have a combat and error message card happen at the same time" (and the
-- Rested card drew over the Sleeping bag line). Cards.lua's rows: with the
-- letterbox up, a card coming to a bar's busy place plays beside the ones up
-- if the row fits, the middle's spread evenly round the middle (the user's
-- pick), the left's growing right, the right's growing left; when one goes
-- the rest slide back; no room: the rules as before. The Sleeping bag line
-- joins the top middle's row and is put away while there's no room.
-- On the stand-in game, each card as wide as its words (20 a letter), the
-- screen 1920 wide. Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)
local now = 100
local timers = {}
local letterbox = true
local WIDTH = 1920

-- luacheck: push ignore 111 112 113 121 122 212
CinematicDB = { profile = "Cinema", liveProfile = "Cinema", combatOnEnter = true, cardErrorOn = true,
	errorCardOffV1 = true }
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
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
rawset(UIParent, "GetWidth", function() return WIDTH end)
rawset(UIParent, "GetHeight", function() return 1080 end)

-- Each card's box: as wide as its words, where it'd be alone in its place.
local secretName = {}
local spanTop = {} -- name -> where its words start under the top (nil: not known)
local realSpan = ns.CardSpan
local function SlotOf(frame)
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.frame == frame then return slot end
	end
end
ns.CardSpan = function(frame)
	local slot = SlotOf(frame)
	local card = slot and slot.current
	if not card or secretName[card.name] then return nil end
	local w = 20 * #tostring(card.name) + (card.sub and card.sub ~= "" and 12 * #card.sub or 0)
	local align = slot.spot:match("^%a+_(%a+)")
	local top = spanTop[card.name]
	if align == "left" then return 40, 40 + w, top end
	if align == "right" then return WIDTH - 40 - w, WIDTH - 40, top end
	return (WIDTH - w) / 2, (WIDTH + w) / 2, top
end
local shifts = {} -- frame -> { to, now }
local realShift = ns.ShiftCard
ns.ShiftCard = function(frame, x, at)
	shifts[frame] = { to = x, now = at and x or (shifts[frame] and shifts[frame].now or 0) }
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
db.cards, db.cardErrorOn, db.combatOnEnter, db.cardRestedOn, db.cardQuestProgressOn = true, true, true, true, true
db.letterbox = true
ns.lastCinematic = true
ns.LetterboxHeight = function() return 60, 60 end

-- Where each card of a spot is: its slot, and its box as moved (left, right).
local function Lane(id)
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.current and slot.current.id == id then return slot end
	end
end
local function Box(id)
	local slot = Lane(id)
	if not slot then return nil end
	local left, right = ns.CardSpan(slot.frame)
	local shift = shifts[slot.frame] and shifts[slot.frame].to or 0
	return left + shift, right + shift, slot
end
local function Spot(id) local slot = Lane(id) return slot and slot.spot or "none" end
local function Apart(a, b)
	local al, ar = Box(a)
	local bl, br = Box(b)
	if not (al and bl) then return false, "not both up" end
	local gap = math.max(bl - ar, al - br)
	return gap >= 24, ("%s %.0f-%.0f, %s %.0f-%.0f, gap %.0f"):format(a, al, ar, b, bl, br, gap)
end
local function CutAll()
	for _, id in ipairs({ "error", "combatIn", "combatOut", "rested", "questProgress", "streak", "zone" }) do
		pcall(ns.Cards.Cut, id)
	end
	Advance(40)
	errors.lines = {}
	letterbox, ns.lastCinematic = true, true
	for k in pairs(secretName) do secretName[k] = nil end
	for _, key in ipairs({ "cardAlign_rested", "cardAlign_streak" }) do db[key] = ns.DEFAULTS[key] end
end
local function Red(text) errors:AddMessage(text, 1, 0.125, 0.125, 1, 50) end

-- 1. Entering combat, then an error: side by side in the top middle, the
-- middle's row spread evenly round the middle, Entering combat (first) on
-- the left; the game's red line gone.
CutAll()
local sounds = {}
local wasSound = ns.PlayCardCueSound
ns.PlayCardCueSound = function(id) sounds[#sounds + 1] = id end
ns.Cards.Fire("combatIn", { name = "Entering Combat" }, true)
Advance(0.2)
Red("Not enough rage")
Advance(0.2)
ns.PlayCardCueSound = wasSound
Check("combat then error: both up", Spot("combatIn") == "top_center" and Spot("error") == "top_center_2",
	Spot("combatIn") .. " " .. Spot("error"))
Check("combat then error: the game's red line gone", #errors.lines == 0, table.concat(errors.lines, ", "))
Check("combat then error: apart, a gap between", Apart("combatIn", "error"))
do
	local cl = Box("combatIn")
	local _, er = Box("error")
	Check("combat then error: the row centered", cl and er and math.abs((cl + er) / 2 - WIDTH / 2) < 1,
		cl and ("%.0f-%.0f"):format(cl, er))
	local el = Box("error")
	Check("combat then error: the first on the left", cl and el and cl < el)
end
Check("combat then error: the first card's sound only", #sounds == 1 and sounds[1] == "combatIn",
	table.concat(sounds, ", "))
-- (The card already up really slides there, its words' frame moved: run
-- q8312 had the slide inside the lower third's chat check, never run.)
Advance(0.6)
do
	local cue = Lane("combatIn") and Lane("combatIn").frame.cue
	local target = shifts[Lane("combatIn").frame] and shifts[Lane("combatIn").frame].to
	Check("combat then error: Entering combat slid to its place", cue and target and target < 0
		and math.abs(cue.shiftNow - target) < 0.5, cue and ("%s of %s"):format(tostring(cue.shiftNow), tostring(target)))
end
-- 2. The error goes: Entering combat stays put where it started (user,
-- 2026-12-16: cards shifted around as one faded out).
do
	local frame = Lane("combatIn").frame
	local before = shifts[frame].to
	local cueBefore = frame.cue and frame.cue.shiftNow
	ns.Cards.Cut("error")
	Advance(1)
	Check("error gone: Entering combat stays where it was", Spot("error") == "none"
		and shifts[frame].to == before and before ~= 0, tostring(shifts[frame].to) .. " was " .. tostring(before))
	Check("error gone: its words' frame not moved", frame.cue and cueBefore and math.abs(frame.cue.shiftNow - cueBefore) < 0.5,
		frame.cue and tostring(frame.cue.shiftNow) .. " was " .. tostring(cueBefore))
end

-- 3. An error first, then Entering combat: beside it, nothing cut.
CutAll()
Red("Not enough rage")
Advance(0.2)
ns.Cards.Fire("combatIn", { name = "Entering Combat" }, true)
Advance(0.2)
Check("error then combat: both up, the error not cut", Spot("error") == "top_center"
	and Spot("combatIn") == "top_center_2" and not (Lane("error").frame.cue and Lane("error").frame.cue.cutAt),
	Spot("error") .. " " .. Spot("combatIn"))
Check("error then combat: apart", Apart("error", "combatIn"))

-- 4. The same event again: a newer error replaces the first, never two.
Red("Out of range.")
Advance(0.5)
local errorsUp = 0
for _, slot in pairs(ns.Cards.Spots()) do
	if slot.current and slot.current.id == "error" then errorsUp = errorsUp + 1 end
end
Check("a newer error replaces the first, one error card", errorsUp == 1 and Lane("error").current.name == "Out of range.",
	errorsUp)
Check("...still beside Entering combat", Spot("combatIn") ~= "none" and Apart("error", "combatIn"))

-- 5. No room: Entering combat's name too long for both; the error's left to
-- the game, as before.
CutAll()
ns.Cards.Fire("combatIn", { name = string.rep("W", 80) }, true)
Advance(0.2)
Red("Not enough rage")
Advance(0.2)
Check("no room: Entering combat stays alone", Spot("combatIn") == "top_center" and Spot("error") == "none",
	Spot("error"))
Check("no room: the game's line stays", #errors.lines == 1)
Check("no room: Entering combat not moved", shifts[Lane("combatIn").frame] == nil
	or shifts[Lane("combatIn").frame].to == 0)

-- 6. A name that can't be read (secret in a fight): no row, the rules as before.
CutAll()
secretName["Bossname"] = true
ns.Cards.Fire("combatIn", { name = "Bossname" }, true)
Advance(0.2)
Red("Not enough rage")
Advance(0.2)
Check("secret name: the error left to the game", Spot("error") == "none" and #errors.lines == 1, Spot("error"))

-- 7. Three in a row, a fourth waits or is turned away; the left's row grows
-- right with its first card staying put.
CutAll()
db.cardAlign_rested = "left"
db.cardAlign_streak = "left"
ns.Cards.Fire("questProgress", { name = "Oats", sub = "5/8" }, true)
Advance(0.2)
ns.Cards.Fire("rested", { meta = "Rested", name = "Goldshire", sub = "" }, true)
Advance(0.2)
Check("left row: both up", Spot("questProgress") == "top_left" and Spot("rested") == "top_left_2",
	Spot("questProgress") .. " " .. Spot("rested"))
do
	local ql = Box("questProgress")
	local rl = Box("rested")
	Check("left row: the first stays put, the next to its right", ql == 40 and rl and rl > ql,
		tostring(ql) .. " " .. tostring(rl))
	Check("left row: apart", Apart("questProgress", "rested"))
end

-- 8. Out of CineMode: one spot for all, as before, nothing side by side.
CutAll()
ns.lastCinematic = nil
ns.Cards.Fire("combatIn", { name = "Entering Combat" }, true)
Advance(0.2)
ns.Cards.Fire("rested", { meta = "Rested", name = "Goldshire", sub = "" }, true)
Advance(0.2)
Check("out of CineMode: one spot, no rows", Spot("rested") ~= "top_center_2" and Spot("combatIn") ~= "top_center_2",
	Spot("combatIn") .. " " .. Spot("rested"))
ns.lastCinematic = true

-- 9. A line in the row (the Sleeping bag line's way): beside a card, put
-- away while there's no room, back once the card's gone.
CutAll()
local lineWidth = 300
local function LineSpan() return (WIDTH - lineWidth) / 2, (WIDTH + lineWidth) / 2 end
ns.Cards.RowMember("testLine", "top_center", LineSpan)
ns.Cards.RowJoin("testLine", true)
local shift, blocked = ns.Cards.RowShift("testLine")
Check("line alone: where it'd be, not put away", shift == 0 and not blocked, tostring(shift))
db.cardAlign_rested = "center"
ns.Cards.Fire("rested", { meta = "Rested", name = "Goldshire", sub = "" }, true)
Advance(0.2)
shift, blocked = ns.Cards.RowShift("testLine")
do
	local rl, rr = Box("rested")
	local ll, lr = (WIDTH - lineWidth) / 2 + shift, (WIDTH + lineWidth) / 2 + shift
	Check("line and Rested: both placed", not blocked and Spot("rested") == "top_center", tostring(blocked))
	Check("line and Rested: apart, the line (first) on the left", rl and lr + 24 <= rl,
		("line %.0f-%.0f, rested %s-%s"):format(ll, lr, tostring(rl), tostring(rr)))
	Check("line and Rested: centered together", rr and math.abs((ll + rr) / 2 - WIDTH / 2) < 1)
end
ns.Cards.Cut("rested")
Advance(1)
shift, blocked = ns.Cards.RowShift("testLine")
Check("Rested gone: the line back in the middle", shift == 0 and not blocked, tostring(shift))
-- (No room: the line put away, the card shown.)
lineWidth = 1700
ns.Cards.RowChanged("testLine")
ns.Cards.Fire("rested", { meta = "Rested", name = "Goldshire", sub = "" }, true)
Advance(0.2)
shift, blocked = ns.Cards.RowShift("testLine")
Check("no room: the card shows, the line put away (not moved)", Spot("rested") == "top_center" and blocked
	and shift == 0, tostring(blocked))
ns.Cards.Cut("rested")
Advance(1)
shift, blocked = ns.Cards.RowShift("testLine")
Check("card gone: the line back", not blocked and shift == 0, tostring(blocked))
ns.Cards.RowJoin("testLine", false)
lineWidth = 300

-- 10. The real Sleeping bag line (its Test): in the top middle's row with a
-- Rested card, side by side, and out of it after.
CutAll()
if ns.SleepBagTest and ns.SleepBagState then
	local wasLetterbox = ns.letterbox
	ns.letterbox = { IsShown = function() return true end, top = { GetHeight = function() return 60 end } }
	ns.SleepBagTest()
	local line = ns.SleepBagState().frame
	local function Tick(seconds)
		for _ = 1, math.floor(seconds / 0.1 + 0.5) do
			Advance(0.1)
			local update = line:GetScript("OnUpdate")
			if update then pcall(update, line, 0.1) end
		end
	end
	Tick(1)
	local state = ns.SleepBagState()
	Check("Sleeping bag Test: in the bar's row", state.inBar and state.inRow, tostring(state.inBar) .. " " ..
		tostring(state.inRow))
	ns.Cards.Fire("rested", { meta = "Rested", name = "Goldshire", sub = "" }, true)
	Tick(1)
	state = ns.SleepBagState()
	Check("Sleeping bag + Rested: the line moved left, not put away",
		state.shift < 0 and not state.blocked and Spot("rested") == "top_center",
		("shift %s blocked %s, rested %s"):format(tostring(state.shift), tostring(state.blocked), Spot("rested")))
	local restedShift = Lane("rested") and shifts[Lane("rested").frame] and shifts[Lane("rested").frame].to
	Check("...the Rested card moved right", restedShift and restedShift > 0, tostring(restedShift))
	ns.SleepBagTest() -- (again: stopped)
	ns.Cards.Cut("rested")
	Tick(3)
	state = ns.SleepBagState()
	Check("Test over: out of the row", not state.inRow, tostring(state.inRow))
	ns.letterbox = wasLetterbox
else
	Check("Sleeping bag line loaded", false)
end

-- 11. The real span (CombatVision.lua's Setup): summed from the words'
-- widths (the stand-in's: 50 each), not read off the screen (run qa6a2:
-- read in the frame it was set, a long name came out 56 wide).
CutAll()
do
	local stub = ns.CardSpan
	ns.CardSpan = realSpan
	ns.Cards.Fire("combatIn", { name = "Entering Combat" }, true)
	Advance(0.2)
	local slot = Lane("combatIn")
	local cue = slot and slot.frame.cue
	local l, rt = realSpan(slot and slot.frame)
	Check("real span: a middle card centered in the bar", l and math.abs((l + rt) / 2 - WIDTH / 2) < 1,
		l and ("%.1f-%.1f"):format(l, rt))
	Check("real span: as wide as its words (and icon)", l and cue and (math.abs(rt - l - 50 * cue.textBoost) < 0.5
		or (ns.Flag(cue.icon:IsShown()) and rt - l > 50)), l and ("%.1f"):format(rt - l))
	db.cardAlign_rested = "left"
	ns.Cards.Fire("rested", { meta = "Rested", name = "Goldshire", sub = "" }, true)
	Advance(0.2)
	slot = Lane("rested")
	cue = slot and slot.frame.cue
	l, rt = realSpan(slot and slot.frame)
	Check("real span: a left card with its line beside it", l and cue and cue.barSide and rt - l >= 100,
		l and ("%.1f-%.1f"):format(l, rt))
	ns.CardSpan = stub
end

-- 12. A Mac's camera notch (the user, 2026-12-11: a player's error card read
-- "You ... now.", its middle under the camera). A stand-in notch 860-1060,
-- 32 high (ns.notchFake), the row's gap 48 round it.
local NOTCH_L, NOTCH_R, ROOM = 860, 1060, 48
local function Clear(id)
	local l, r = Box(id)
	if not l then return false, "not up" end
	return r <= NOTCH_L - ROOM + 0.5 or l >= NOTCH_R + ROOM - 0.5, ("%.0f-%.0f"):format(l, r)
end
local function Shift(id)
	local slot = Lane(id)
	return slot and shifts[slot.frame] and shifts[slot.frame].to or 0
end
ns.notchFake = { left = NOTCH_L, right = NOTCH_R, bottom = 32 }
-- 12a. On by default (the user, 2026-12-11: it acts only with a notch in the
-- way); switched off: nothing moves.
CutAll()
Check("notch, switch on by default", ns.DEFAULTS.cardNotchClear == true and db.cardNotchClear == true)
Check("notch on, no notch in the way (none on this screen): the error stays in the middle", (function()
	ns.notchFake = nil
	ns.notchKept = {}
	Red("Not enough rage")
	Advance(0.2)
	local ok = Spot("error") == "top_center" and Shift("error") == 0
	CutAll()
	ns.notchKept = nil
	ns.notchFake = { left = NOTCH_L, right = NOTCH_R, bottom = 32 }
	return ok
end)())
db.cardNotchClear = false
Red("Not enough rage")
Advance(0.2)
Check("notch, switch off: the error stays in the middle", Spot("error") == "top_center" and Shift("error") == 0,
	tostring(Shift("error")))
-- 12b. On: the error alone moves beside the notch, at once (it starts there).
CutAll()
db.cardNotchClear = true
Red("Not enough rage")
Advance(0.2)
Check("notch on: the error beside the camera", Clear("error"))
Check("notch on: the game's red line gone", #errors.lines == 0)
do
	local slot = Lane("error")
	local cue = slot and slot.frame.cue
	Check("notch on: started there, no slide", cue and shifts[slot.frame] and cue.shiftNow == shifts[slot.frame].to,
		cue and tostring(cue.shiftNow))
end
-- 12c. Words that start under the notch's bottom: left where they are.
CutAll()
spanTop["Not enough rage"] = 40
Red("Not enough rage")
Advance(0.2)
Check("notch on, words below it: not moved", Spot("error") == "top_center" and Shift("error") == 0,
	tostring(Shift("error")))
spanTop["Not enough rage"] = 10
-- 12d. Two cards: the row beside the notch, apart.
CutAll()
ns.Cards.Fire("combatIn", { name = "Entering Combat" }, true)
Advance(0.2)
Red("Not enough rage")
Advance(0.2)
Check("notch on, two cards: both up", Spot("combatIn") == "top_center" and Spot("error") == "top_center_2",
	Spot("combatIn") .. " " .. Spot("error"))
Check("notch on, two cards: Entering combat clear", Clear("combatIn"))
Check("notch on, two cards: the error clear", Clear("error"))
Check("notch on, two cards: apart", Apart("combatIn", "error"))
-- 12e. The error goes: Entering combat stays clear of the notch.
ns.Cards.Cut("error")
Advance(1)
Check("notch on, one gone: the other still clear", Clear("combatIn"))
-- 12e2. Two cards up beside the notch, then the row laid out again with no
-- room either side for both (a wider notch: the UI's scale changed): each
-- where it'd be alone, beside the notch, never back under it (the release
-- review 2026-12-11: they went to shift 0, under the camera and on each
-- other). The audit kit's matrix; fix card Tools/audits/2026-12-11-notch-row-fallback.md.
do
	local Matrix = dofile("Tools/offline/matrix.lua")
	local WIDE_L, WIDE_R = 600, 1320 -- (552 either side: one card's 300 fits, two's 648 don't)
	Matrix.Run({
		name = "notch-row-fallback",
		fixed = { client = "forever" },
		dims = { { "notch", { "as was", "wider" } } },
		cell = function(c)
			CutAll()
			ns.notchFake = { left = NOTCH_L, right = NOTCH_R, bottom = 32 }
			ns.Cards.Fire("combatIn", { name = "Entering Combat" }, true)
			Advance(0.2)
			Red("Not enough rage")
			Advance(0.2)
			if c.notch == "wider" then ns.notchFake = { left = WIDE_L, right = WIDE_R, bottom = 32 } end
			ns.Cards.RowJoin("testLine", true) -- (a row change: the row laid out again, not strict)
			Advance(0.1)
			ns.Cards.RowJoin("testLine", false)
			Advance(0.1)
			local l, r = ns.notchFake.left, ns.notchFake.right
			local out = {}
			for _, id in ipairs({ "combatIn", "error" }) do
				local a, b = Box(id)
				out[#out + 1] = id .. "=" .. (not a and "gone"
					or (b <= l - ROOM + 0.5 or a >= r + ROOM - 0.5) and "clear" or "under")
			end
			ns.notchFake = { left = NOTCH_L, right = NOTCH_R, bottom = 32 }
			return table.concat(out, " ")
		end,
		pins = { { "", "combatIn=clear error=clear" } },
	})
end
-- 12f. A left card away from the notch: not moved.
CutAll()
db.cardAlign_rested = "left"
ns.Cards.Fire("rested", { meta = "Rested", name = "Goldshire", sub = "" }, true)
Advance(0.2)
Check("notch on: a left card not moved", Spot("rested") == "top_left" and Shift("rested") == 0,
	tostring(Shift("rested")))
-- 12g. The bottom bar: no notch there.
CutAll()
db.cardPlace_error = "bottom"
Red("Not enough rage")
Advance(0.2)
Check("notch on: a bottom bar card not moved", Spot("error") == "bottom_center" and Shift("error") == 0,
	Spot("error") .. " " .. tostring(Shift("error")))
db.cardPlace_error = nil
-- 12h. No notch in the way (ns.NotchRect nil): not moved.
CutAll()
ns.notchFake = nil
ns.notchKept = { }
Red("Not enough rage")
Advance(0.2)
Check("no notch in the way: not moved", Spot("error") == "top_center" and Shift("error") == 0,
	tostring(Shift("error")))
ns.notchKept = nil
db.cardNotchClear = false
spanTop["Not enough rage"] = nil
-- 12i. The real span's top (CombatVision.lua's Setup): a top bar card's words
-- start inside the 60 high bar, round its middle less half their size.
CutAll()
do
	local stub = ns.CardSpan
	ns.CardSpan = realSpan
	ns.Cards.Fire("combatIn", { name = "Entering Combat" }, true)
	Advance(0.2)
	local slot = Lane("combatIn")
	local _, _, top = realSpan(slot and slot.frame)
	local size = 60 * ns.CardLook("combatIn").combatBarScale
	Check("real span: a top card's words start in the bar", top and math.abs(top - (30 - size / 2)) < 0.01,
		tostring(top))
	ns.CardSpan = stub
end

CutAll()
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
