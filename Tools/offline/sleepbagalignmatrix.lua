-- Where the Sleeping bag line goes, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-sleepbag-align.md):
--   python -I Tools/offline/run.py Tools/offline/sleepbagalignmatrix.lua forever < /dev/null
--   python -I Tools/audit.py diff Tools/offline/sleepbagalignmatrix.lua forever --base <ref>
-- A player, 2026-12-11 (v2.1.53, a Mac with a camera notch): Align Left picked
-- for Sleeping bag and for its card type, the line stayed in the middle,
-- pushed right of the notch. Its row's Align (untouched: one from before the
-- update, following its card type; or picked), the letterbox up or not, a
-- camera notch or none, and a Rested card with the same Align up beside it or
-- none. On the style lab's real-layout stand-in, at that player's screen size
-- (3456 x 2234, UI scale 0.64) and notch. Each cell: the line's place, and
-- with a card up whether the two are apart (no letterbox: a card in a bar of
-- its own there, the line gives way). Forever only: the bag's a Forever item.

local F = dofile("Tools/style-lab/frames.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
local W, H = 1200 * 3456 / 2234, 1200
local now = 1000

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.SetUISize(W, H)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	GetTime = function() return now end
	C_Timer.After = function() end
	UnitAffectingCombat = function() return false end
	InCombatLockdown = function() return false end
end)
-- luacheck: pop
local db = ns.db
ns.RunMigrations()
db.enabled, db.visions, db.cards, db.cardSleepBagOn, db.cardRestedOn = true, true, true, true, true
db.styleGeneral, db.letterbox = true, true -- (the cards' own looks read only with Style on)
-- (A player from before 2026-12-16: its card types keep their bar of their own with no letterbox up, as
-- Migrations.lua's cardOwnBarKeptV1 sets them; a new install's fall to the lower third.)
for _, style in ipairs({ "ticker", "danger", "triumph" }) do db["cardLookBarFallback_" .. style] = "bar" end
local BAR = 36
local barUp = true
ns.LetterboxHeight = function() return BAR, BAR end
ns.LetterboxUp = function() return barUp end
ns.letterbox = { IsShown = function() return barUp end, top = { GetHeight = function() return BAR end } }

local line = ns.SleepBagState().frame
local function Run(seconds)
	for _ = 1, seconds * 10 do
		now = now + 0.1
		local update = line:IsShown() and line:GetScript("OnUpdate")
		if update then update(line, 0.1) end
		for _, slot in pairs(ns.Cards.Spots()) do
			local up = slot.frame and slot.frame:GetScript("OnUpdate")
			if up then pcall(up, slot.frame, 0.1) end
		end
	end
end
local function Place(left, right)
	if left < W * 0.05 then return "left" end
	if right > W * 0.95 then return "right" end
	if math.abs((left + right) / 2 - W / 2) < W * 0.02 then return "middle" end
	return "aside"
end
local function Rested()
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.current and slot.current.id == "rested" then
			local left, right = ns.CardSpan(slot.frame)
			local shift = slot.frame.cue.shiftTo or 0
			return left + shift, right + shift
		end
	end
end

Matrix.Run({
	name = "sleepbag-align",
	fixed = { client = client },
	dims = {
		{ "align", { "untouched", "left", "center", "right" } },
		{ "bar", { "up", "none" } },
		{ "notch", { "none", "there" } },
		{ "card", { "none", "rested" } },
	},
	cell = function(c)
		ns.Cards.Cut("rested")
		if ns.SleepBagTestRunning() then ns.SleepBagTest() end
		Run(4)
		barUp = c.bar == "up"
		ns.lastCinematic = barUp
		ns.notchFake, ns.notchKept = c.notch == "there" and { left = 828, right = 1027, bottom = 34 } or nil, nil
		db.cardAlign_sleepBag = c.align == "untouched" and "default" or c.align
		if ns.SleepBagAlignKeep then ns.SleepBagAlignKeep({ profiles = { db } }) end
		db.cardAlign_rested = c.align == "untouched" and "center" or c.align
		ns.SleepBagTest()
		Run(1.5)
		if c.card == "rested" then
			ns.Cards.Fire("rested", { meta = "Rested", name = "Kharanos", sub = "" }, true)
			Run(1.5)
		end
		if line:GetAlpha() < 0.5 then return "gives way" end
		local left, _, width = F.Rect(line)
		local right = left + width
		local out = Place(left, right)
		if c.notch == "there" and barUp and left < 1027 and right > 828 then out = out .. ", under the notch" end
		if c.card == "rested" then
			local a, b = Rested()
			out = out .. (not a and ", no card" or (b <= left or a >= right) and ", apart" or ", on the card")
		end
		return out
	end,
	pins = {
		-- Untouched: the middle, as before the update; a card beside it moves it.
		{ "align=untouched", "middle" },
		{ "align=center", "middle" },
		{ "align=untouched bar=up notch=there", "aside" },
		{ "align=center bar=up notch=there", "aside" },
		{ "align=left", "left" },
		{ "align=right", "right" },
		{ "align=untouched card=rested", "aside, apart" },
		{ "align=center card=rested", "aside, apart" },
		{ "align=left card=rested", "left, apart" },
		{ "align=right card=rested", "right, apart" },
		-- No letterbox: a card's own bar is there, the line gives way.
		{ "bar=none card=rested", "gives way" },
	},
})
