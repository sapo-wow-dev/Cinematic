-- Card small lines check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/restedcardlines.lua < /dev/null
-- A card has a small line over its name (meta) and one under it (sub). In a
-- bar the line over isn't drawn. Two ways that went wrong (2026-12-10):
--   * the same words over and under (Rested, New pet, so a bar showed them):
--     moved off the bar, twice (a player's Rested card in the middle)
--   * words only over, nothing under (Discovered for a zone, Rare, New
--     mount, Kill streak with no name): moved into a bar, just the name
-- Draws each card (CombatVision.lua's ns.PlayCard) in a bar, in the middle
-- of the screen and in the lower third: in the bar its words beside the name,
-- off it over the name, once each; a card with different words over and
-- under keeps both. Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	C_Timer.After = function() end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- The card's lines as drawn: the words over, the words under, whether in a bar.
local function Lines(place, card)
	-- (In a bar: one of its own, no letterbox needed.)
	local look = setmetatable({ combatPlace = place, combatBarFallback = "bar" },
		{ __index = ns.CardLook("rested") })
	local frame = CreateFrame("Frame")
	ns.PlayCard(frame, look, 1920, 1080, 1, card)
	local cue = frame.cue
	local over = cue.meta:IsShown() and cue.meta:GetText() or nil
	local under = cue.sub:IsShown() and cue.sub:GetText() or nil
	return over, under, cue.barSide
end

local L = ns.L
local pet = ns.CardSequences.collect()[2]
-- (Words only over: New zone's (CardMoments.lua's NewZoneCard), the
-- Kill streak with no name; same words both: Victory's battleground.)
local cards = {
	{ "Rested", ns.CardSample("rested"), L["Rested"] },
	{ "New pet", pet, L["New pet"] },
	{ "New mount", ns.CardSample("collect"), L["New mount"] },
	{ "Rare", ns.CardSample("rare"), L["Rare elite"] },
	{ "Discovered zone", { meta = L["Discovered"], name = "Westfall", sub = "" }, L["Discovered"] },
	{ "Kill streak, no name", { meta = L["Kill streak"], name = "3 in a row", sub = "" }, L["Kill streak"] },
	{ "Victory", { meta = "Warsong Gulch", name = "Victory", sub = "Warsong Gulch" }, "Warsong Gulch" },
}
for _, case in ipairs(cards) do
	local label, card, words = case[1], case[2], case[3]
	Check(label .. ": its card built", card and card.name ~= nil, card and card.meta)
	if card then
		local over, under, bar = Lines("top", card)
		Check(label .. ", top bar: its words beside the name, once", bar ~= nil and over == nil and under == words,
			("over %s, under %s, bar %s"):format(tostring(over), tostring(under), tostring(bar)))
		for _, place in ipairs({ "screen", "third" }) do
			over, under, bar = Lines(place, card)
			Check(("%s, %s: its words over the name, once"):format(label, place),
				bar == nil and over == words and under == nil,
				("over %s, under %s"):format(tostring(over), tostring(under)))
		end
	end
end

-- Different words over and under: in a bar the one under, off it both.
local both = { meta = "Boss 2", name = "Hogger", sub = "Elwynn Forest" }
local over, under = Lines("top", both)
Check("different words, top bar: the one under", over == nil and under == "Elwynn Forest",
	tostring(over) .. " / " .. tostring(under))
over, under = Lines("screen", both)
Check("different words, screen: both", over == "Boss 2" and under == "Elwynn Forest",
	tostring(over) .. " / " .. tostring(under))
-- A card with nothing over or under: neither line.
over, under = Lines("top", { name = "Hogger", sub = "" })
Check("no small words, top bar: no line", over == nil and under == nil, tostring(over) .. " / " .. tostring(under))

-- Headline (a word to a line, Stack): stacked off the bar, one line in a bar
-- (2026-12-10: two lines over the bar's edge, carddrawmatrix.lua).
local function NameText(place)
	local look = setmetatable({ combatPlace = place, combatBarFallback = "bar" },
		{ __index = ns.CardStyleCardLook("headline", "zone") })
	local frame = CreateFrame("Frame")
	ns.PlayCard(frame, look, 1920, 1080, 1, { name = "Elwynn Forest", sub = "Goldshire" })
	return frame.cue.text:GetText()
end
local inBar, offBar = NameText("top"), NameText("screen")
Check("Headline, top bar: one line", type(inBar) == "string" and not inBar:find("\n"), inBar)
Check("Headline, screen: a word to a line", type(offBar) == "string" and offBar:find("\n") ~= nil, offBar)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
