-- What a card's Style tab shows, for each kind of card (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-sleepbag-style-tab.md):
--   python -I Tools/offline/run.py Tools/offline/cardstylelinematrix.lua forever < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardstylelinematrix.lua forever --base <ref>
-- The Sleeping bag is a line of its own, not a card: of the tab's settings it
-- follows its Align, Scale, Font, Color, Outline and Shadow; the rest did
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
-- The tab with a card picked: a "Card Vision" link's own click (it picks the
-- card and opens its Settings tab), then the Style tab.
local links = {}
local function Open(id)
	if not links[id] then
		local holder = ns.CardsLink(UIParent, "x", id)
		for _, child in ipairs({ holder:GetChildren() }) do
			if child:GetScript("OnClick") then links[id] = child end
		end
	end
	links[id]:GetScript("OnClick")(links[id])
	ns.OpenOptions("Card Style")
	RunTimers()
	ns.lowHealthKit.Refresh()
end

local WORDS = { "Where", "Move across", "Timing and extras", "Stays", "Edge pulse", "Icon", "In the bar", "Align", "Scale",
	"No letterbox", "Text", "Animation", "Font", "Size", "Capitals", "Word per line", "Color", "Outline", "Shadow",
	"Small lines" }
local want = {}
for i, word in ipairs(WORDS) do want[ns.L[word]] = i end
local function Content() return ns.PageCanvas("Card Style").content end
-- The names in sight on it, in the list's order.
local function Shown()
	local have = {}
	local function Note(object)
		if object._shown == false then return end
		for _, text in ipairs({ object.GetText and object:GetText() or "", object.tooltipLabel and object.tooltipLabel:GetText() or "" }) do
			local i = type(text) == "string" and want[text]
			if i then have[i] = true end
		end
	end
	for _, region in ipairs({ Content():GetRegions() }) do Note(region) end
	for _, child in ipairs({ Content():GetChildren() }) do
		Note(child)
		if child._shown ~= false then
			for _, region in ipairs({ child:GetRegions() }) do Note(region) end
		end
	end
	local out = {}
	for i, word in ipairs(WORDS) do if have[i] then out[#out + 1] = word end end
	return table.concat(out, ",")
end

Matrix.Run({
	name = "card-style-tab",
	dims = {
		{ "card", { "combatIn", "sleepBag" } },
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
		{ "card=combatIn place=bar", "Where,Move across,Timing and extras,Stays,Edge pulse,Icon,In the bar,Align,Scale,"
			.. "No letterbox,Text,Animation,Font,Size,Capitals,Word per line,Color,Outline,Shadow,Small lines" },
		{ "card=combatIn place=screen", "Where,Move across,Timing and extras,Stays,Edge pulse,Icon,Text,Animation,Font,"
			.. "Size,Capitals,Word per line,Color,Outline,Shadow,Small lines" },
		{ "card=sleepBag", "In the bar,Align,Scale,Text,Font,Color,Outline,Shadow" },
	},
})
