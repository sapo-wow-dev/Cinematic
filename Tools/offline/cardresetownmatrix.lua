-- A card's Style tab: "Reset all" and the gold dots, for each kind of card (the
-- audit kit's matrix; fix card Tools/audits/2026-12-12-sleepbag-reset.md):
--   python -I Tools/offline/run.py Tools/offline/cardresetownmatrix.lua forever < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardresetownmatrix.lua forever --base <ref>
-- Found by the checkup of 2026-12-12: the Sleeping bag line comes with its
-- Align in the middle; with only its Font changed, Reset all sent it to the
-- left, its card type's. Each cell: the card, its Align (as it comes, or
-- picked), its Font (as it comes, or one of its own), and what's clicked:
-- what the two settings are after ("untouched": nothing to click).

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
ns.MakeLazyPages("cardresetown")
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
-- What's on the tab to click: the dots (ownVisibility), or the Reset all button.
local function Find(way)
	local found = {}
	local function Walk(frame, depth)
		for _, child in ipairs({ frame:GetChildren() }) do
			if child._shown ~= false then
				local dot = child.ownVisibility and child.searchSkip and child:GetScript("OnClick")
				local all = child.GetText and child:GetText() == ns.L["Reset all"] and child:GetScript("OnClick")
				if way == "dots" and dot or way == "all" and all then found[#found + 1] = child end
				if depth < 6 then Walk(child, depth + 1) end
			end
		end
	end
	Walk(ns.PageCanvas("Card Style").content, 1)
	return found
end
local FONT = "Fonts\\MORPHEUS.TTF"

local cells = Matrix.Run({
	name = "card-reset-own",
	fixed = { client = client },
	dims = {
		{ "card", client == "forever" and { "sleepBag", "rested", "zone" } or { "rested", "zone" } },
		{ "align", { "start", "picked" } },
		{ "font", { "start", "own" } },
		{ "way", { "all", "dots" } },
	},
	cell = function(c)
		local align, font = ns.CardKey("Align", c.card), ns.CardKey("Font", c.card)
		for key in pairs(ns.DEFAULTS) do
			if key:find("_" .. c.card .. "$") and key:find("^card") then db[key] = ns.DEFAULTS[key] end
		end
		if c.align == "picked" then db[align] = "right" end
		if c.font == "own" then db[font] = FONT end
		Open(c.card)
		local buttons = Find(c.way)
		if #buttons == 0 then return "untouched" end
		for _, button in ipairs(buttons) do button:GetScript("OnClick")(button, "LeftButton") end
		return ("align=%s font=%s"):format(tostring(db[align]), tostring(db[font]))
	end,
	pins = {
		{ "", "align=default font=default" },
		{ "align=start font=start", "untouched" },
		{ "card=sleepBag", "align=center font=default" },
		{ "card=sleepBag align=start font=start", "untouched" },
		-- (A dot resets its own setting only.)
		{ "card=rested align=start font=own way=dots", "align=center font=default" },
		-- (The Zone card isn't in a bar to start with: no Align on its tab, so no dot for it.)
		{ "card=zone align=picked font=start way=dots", "untouched" },
		{ "card=zone align=picked font=own way=dots", "align=right font=default" },
	},
})
if (cells.fails or 0) > 0 then os.exit(1) end
