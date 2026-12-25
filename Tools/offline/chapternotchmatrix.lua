-- A card's words and a Mac's camera notch, by style (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-chapter-notch.md):
--   python -I Tools/offline/run.py Tools/offline/chapternotchmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/chapternotchmatrix.lua forever --base <ref>
-- A Chapter card draws a line 60% of the screen wide in a bar: counted as
-- part of the card it fits on neither side of the notch, so a lone one (a
-- battleground's Victory, as it comes) stayed with its words under the camera.
-- Right: the words clear it, as a Title's do, whenever there's room for them.
-- Style x Align x short words or ones too long for either side x a notch or
-- none x another card up beside it or not, on the style lab's real-layout
-- stand-in at a player's screen (3456 x 2234, UI scale 0.64) and notch. Each
-- cell: where the words are drawn, read off them (not the code's own sums),
-- and the other card: beside it, or given way to it.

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
db.styleGeneral, db.visualEffects, db.letterboxPage, db.letterbox, db.cardNotchClear = true, true, true, true, true
ns.lastCinematic = true -- (the letterbox up: else a card has a bar of its own, in no row)
local BAR = 36
local barUp = true
ns.LetterboxHeight = function() return BAR, BAR end
ns.LetterboxUp = function() return barUp end
ns.letterbox = { IsShown = function() return barUp end, top = { GetHeight = function() return BAR end } }

local LEFT, RIGHT, BOTTOM = 828, 1027, 34
local function Run(seconds)
	for _ = 1, seconds * 10 do
		now = now + 0.1
		for _, slot in pairs(ns.Cards.Spots()) do
			local up = slot.frame and slot.frame:GetScript("OnUpdate")
			if up then pcall(up, slot.frame, 0.1) end
		end
	end
end
-- A card's words on the screen: left, right.
local function Words(id)
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.current and slot.current.id == id then
			local text = slot.frame.cue.text
			local left, _, width = F.Rect(text)
			local words = text:GetStringWidth() * (slot.frame.cue.textBoost or 1)
			local justify = text:GetJustifyH()
			if justify == "RIGHT" then left = left + width - words
			elseif justify ~= "LEFT" then left = left + (width - words) / 2 end
			return left, left + words
		end
	end
end

Matrix.Run({
	name = "chapter-notch",
	fixed = { client = client },
	dims = {
		{ "style", { "title", "subtitle", "chapter" } },
		{ "align", { "left", "center", "right" } },
		{ "words", { "short", "long" } },
		{ "notch", { "none", "there" } },
		{ "other", { "none", "up" } },
	},
	cell = function(c)
		ns.Cards.Cut("combatIn")
		ns.Cards.Cut("rested")
		Run(6)
		ns.notchFake, ns.notchKept = c.notch == "there" and { left = LEFT, right = RIGHT, bottom = BOTTOM } or nil, nil
		for _, id in ipairs({ "combatIn", "rested" }) do
			db["cardPlace_" .. id], db["cardAnim_" .. id], db["cardAlign_" .. id] = "top", "fade", c.align
		end
		db.cardStyle_combatIn, db.cardStyle_rested = c.style, "title"
		if c.other == "up" then
			ns.Cards.Fire("rested", { name = "Rested", sub = "" }, true)
			Run(0.5)
		end
		ns.Cards.Fire("combatIn", { name = c.words == "long" and ("Victory "):rep(16) or "Victory", sub = "" }, true)
		Run(0.8)
		local left, right = Words("combatIn")
		if not left then return "not up" end
		local at = (left + right) / 2 < W * 0.2 and "left" or (left + right) / 2 > W * 0.8 and "right"
			or math.abs((left + right) / 2 - W / 2) < W * 0.02 and "middle" or "aside"
		local out = at .. ((c.notch == "there" and left < RIGHT and right > LEFT) and ", under the notch" or "")
		if c.other == "none" then return out end
		local a, b = Words("rested")
		return out .. (not a and ", the other gave way" or (b <= left or a >= right) and ", beside" or ", on the other")
	end,
	pins = {
		-- Nothing in the way: each where its Align says; another card beside it.
		{ "words=short other=none align=left", "left" },
		{ "words=short other=none align=center notch=none", "middle" },
		{ "words=short other=none align=right", "right" },
		{ "words=long other=none align=left notch=none", "aside" },
		{ "words=long other=none align=center notch=none", "middle" },
		{ "words=long other=none align=right notch=none", "aside" },
		{ "words=short other=up align=left", "left, beside" },
		{ "words=short other=up align=center", "aside, beside" },
		{ "words=short other=up align=right", "right, beside" },
		{ "words=long other=up notch=none", "aside, beside" },
		-- The notch in the middle's way: the words beside it, a Chapter's too.
		{ "words=short other=none align=center notch=there", "aside" },
		-- Words too long for either side: they stay where they'd be.
		{ "words=long other=none align=left notch=there", "aside, under the notch" },
		{ "words=long other=none align=center notch=there", "middle, under the notch" },
		{ "words=long other=none align=right notch=there", "aside, under the notch" },
		{ "words=long other=up align=left notch=there", "aside, under the notch, the other gave way" },
		{ "words=long other=up align=center notch=there", "middle, under the notch, the other gave way" },
		{ "words=long other=up align=right notch=there", "aside, under the notch, the other gave way" },
		-- A Chapter's line leaves no room beside it with a notch there: the card before it goes.
		{ "style=chapter words=short other=up align=left notch=there", "left, the other gave way" },
		{ "style=chapter words=short other=up align=center notch=there", "aside, the other gave way" },
		{ "style=chapter words=short other=up align=right notch=there", "right, the other gave way" },
	},
})
