-- What a card's page shows of its look, + More open, for each kind of card (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-sleepbag-style-tab.md):
--   python -I Tools/offline/run.py Tools/offline/cardstylelinematrix.lua forever < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardstylelinematrix.lua forever --base <ref>
-- The Sleeping bag is a line of its own, not a card: of the tab's settings it
-- follows its Align, Size in the bar, Font, Color, Outline and Shadow; the rest did
-- nothing (a player, 2026-12-11). Each cell: the names of the settings in
-- sight with card picked, after another card was (before), the picked one's
-- Place in a bar or not (a bar's group goes with it) and a Size of its own or
-- not.

local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
ns.RunMigrations()
local db = ns.db
db.visions, db.cards, db.styleGeneral = true, true, true
local queue = {}
C_Timer.After = function(_, fn) queue[#queue + 1] = fn end -- luacheck: ignore 122
local function RunTimers()
	for _ = 1, 10 do
		local list = queue
		queue = {}
		for _, fn in ipairs(list) do pcall(fn) end
	end
end
ns.MakeLazyPages("cardstyleline")
ns.OpenOptions("Card Vision")
RunTimers()
local page = ns.cardPages["Card Vision"]
local function Open(id)
	page.Go("card", id, true)
	RunTimers()
end
-- The names of the look's lines in sight, + More open, in the page's order.
local function Shown()
	local out = {}
	for _, card in ipairs({ page.look, page.more, page.small, page.place }) do
		for _, row in ipairs(card.frame:IsShown() and card.lines or {}) do
			if row:IsShown() and row.label then out[#out + 1] = row.label end
		end
	end
	return table.concat(out, ",")
end

Matrix.Run({
	name = "card-style-tab",
	dims = {
		{ "card", client == "forever" and { "combatIn", "sleepBag" } or { "combatIn" } },
		{ "before", { "combatIn", "sleepBag", "zone" } },
		{ "place", { "bar", "screen" } },
		{ "own", { "none", "size" } },
	},
	fixed = { client = client },
	cell = function(c)
		db["cardPlace_" .. c.card] = c.place == "bar" and "top" or "center"
		db["cardSize_" .. c.card] = c.own == "size" and 60 or "default"
		Open(c.before)
		Open(c.card)
		return Shown()
	end,
	pins = {
		{ "card=combatIn place=bar", "Look,Position,Color,Size,Stays for,Animation,Font,Layout,Outline,Outline color,Shadow,"
			.. "Capitals,Word per line,Icon,Small font,Small size,Small color,Edge pulse,Move across,Move up,Align,"
			.. "With no letterbox,No bar size" },
		{ "card=combatIn place=screen", "Look,Position,Color,Size,Stays for,Animation,Font,Layout,Outline,Outline color,Shadow,"
			.. "Capitals,Word per line,Icon,Small font,Small size,Small color,Edge pulse,Move across,Move up" },
		{ "card=sleepBag", "Color,Size,Font,Outline,Shadow,Align" },
	},
})
