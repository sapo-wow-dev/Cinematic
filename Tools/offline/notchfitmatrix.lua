-- A top bar card too wide for either side of a Mac's camera notch (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-notch-long-cards.md):
--   python -I Tools/offline/run.py Tools/offline/notchfitmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/notchfitmatrix.lua forever --base <ref>
-- Its words stayed under the camera, the middle of the message hidden. Right:
-- the words smaller, just enough to fit beside it, never under a readable
-- size; longer ones still: as they were, full size. With no notch in the way
-- or the switch off: never smaller.
-- Letterbox height (a share of the screen: the words grow with it) x style x
-- Align x words x the notch (none; there; there, the switch off) x another
-- card up beside it or not, on the style lab's real-layout stand-in, a 16"
-- MacBook Pro's screen and notch (Dev/FakeNotch.lua). Each cell: whether the
-- words, read off them, are clear of the notch, and their font's size against
-- what the bar gives; the other card's fate.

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
db.enabled, db.visions, db.cards = true, true, true
db.styleGeneral, db.visualEffects, db.letterboxPage, db.letterbox = true, true, true, true
ns.lastCinematic = true
local bar = 36
ns.LetterboxHeight = function() return bar, bar end
ns.LetterboxUp = function() return true end
ns.letterbox = { IsShown = function() return true end, top = { GetHeight = function() return bar end } }

local mac = ns.MAC_NOTCHES.pro16
local LEFT, RIGHT, BOTTOM = mac.left / mac.width * W, mac.right / mac.width * W, mac.bottom / mac.height * H
local function Run(seconds)
	for _ = 1, seconds * 10 do
		now = now + 0.1
		for _, slot in pairs(ns.Cards.Spots()) do
			local up = slot.frame and slot.frame:GetScript("OnUpdate")
			if up then up(slot.frame, 0.1) end
		end
	end
end
-- A card's words on the screen: left, right, their middle's distance under
-- the top, their font's size.
local function Words(id)
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.current and slot.current.id == id then
			local text = slot.frame.cue.text
			local left, bottom, width, height = F.Rect(text)
			-- (GetStringWidth has the text scale in already, as the game's does: not times the boost again.)
			local words = text:GetStringWidth()
			local justify = text:GetJustifyH()
			if justify == "RIGHT" then left = left + width - words
			elseif justify ~= "LEFT" then left = left + (width - words) / 2 end
			local _, size = text:GetFont()
			return left, left + words, H - bottom - height / 2, size * (slot.frame.cue.textBoost or 1)
		end
	end
end
local SAID = { short = "Victory", medium = "Not enough rage to do that",
	long = "You can't do that while you are moving around right now", huge = ("Victory "):rep(16) }
local BARS = { ["3%"] = 0.03, ["5%"] = 0.05, ["8%"] = 0.08, ["17%"] = 0.17 }
local SCALE = 0.62

Matrix.Run({
	name = "notch-fit",
	fixed = { client = client },
	dims = {
		{ "bar", { "3%", "5%", "8%", "17%" } },
		{ "style", { "title", "subtitle", "chapter" } },
		{ "align", { "left", "center", "right" } },
		{ "words", { "short", "medium", "long", "huge" } },
		{ "notch", { "none", "there", "off" } },
		{ "other", { "none", "up" } },
	},
	cell = function(c)
		ns.Cards.Cut("combatIn")
		ns.Cards.Cut("rested")
		Run(8)
		bar = H * BARS[c.bar]
		ns.notchFake, ns.notchKept = c.notch ~= "none" and { left = LEFT, right = RIGHT, bottom = BOTTOM } or nil, nil
		db.cardNotchClear = c.notch ~= "off"
		for _, id in ipairs({ "combatIn", "rested" }) do
			db["cardPlace_" .. id], db["cardAnim_" .. id], db["cardAlign_" .. id] = "top", "fade", c.align
			db["cardBarScale_" .. id] = SCALE
		end
		db.cardStyle_combatIn, db.cardStyle_rested = c.style, "title"
		if c.other == "up" then
			ns.Cards.Fire("rested", { name = "Rested", sub = "" }, true)
			Run(0.5)
		end
		ns.Cards.Fire("combatIn", { name = SAID[c.words], sub = "" }, true)
		Run(0.8)
		local left, right, middle, size = Words("combatIn")
		if not left then return "not up" end
		local full = bar * SCALE
		local out = size < full - 1 and "smaller" or "full size"
		if size < full - 1 and size < H * 0.0105 then out = "too small" end
		if c.notch ~= "none" and left < RIGHT and right > LEFT and middle - size / 2 < BOTTOM then
			out = out .. ", under the notch"
		end
		if right - left < W - 32 and (left < 0 or right > W) then out = out .. ", off the screen" end
		if c.other == "none" then return out end
		local a, b = Words("rested")
		return out .. (a and not (b <= left or a >= right) and ", on the other" or "")
	end,
	pins = {
		{ "", "full size" },
		-- The switch off: where its Align says, the words under the notch if they reach it, never smaller.
		{ "notch=off bar=3% align=center", "full size, under the notch" },
		{ "notch=off bar=3% align=left words=huge", "full size, under the notch" },
		{ "notch=off bar=3% align=right words=huge", "full size, under the notch" },
		{ "notch=off bar=5% align=center", "full size, under the notch" },
		{ "notch=off bar=5% align=left words=huge", "full size, under the notch" },
		{ "notch=off bar=5% align=left words=long", "full size, under the notch" },
		{ "notch=off bar=5% align=right words=huge", "full size, under the notch" },
		{ "notch=off bar=5% align=right words=long", "full size, under the notch" },
		{ "notch=off bar=8% align=center", "full size, under the notch" },
		{ "notch=off bar=8% align=left words=huge", "full size, under the notch" },
		{ "notch=off bar=8% align=left words=long", "full size, under the notch" },
		{ "notch=off bar=8% align=left words=medium other=up", "full size, under the notch" },
		{ "notch=off bar=8% align=right words=huge", "full size, under the notch" },
		{ "notch=off bar=8% align=right words=long", "full size, under the notch" },
		{ "notch=off bar=8% align=right words=medium other=up", "full size, under the notch" },
		-- On, too wide for either side: smaller, clear of it (the 17% bar's words start below it anyway).
		{ "notch=there words=long bar=5%", "smaller" },
		{ "notch=there words=long bar=8%", "smaller" },
		{ "notch=there words=huge bar=8%", "smaller" },
		-- Too long even at the smallest readable size: as it was.
		{ "notch=there words=huge bar=3%", "full size, under the notch" },
		{ "notch=there words=huge bar=5%", "full size, under the notch" },
	},
})
