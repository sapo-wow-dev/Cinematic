-- Rested card's lines check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/restedcardlines.lua < /dev/null
-- The Rested card (CardMoments.lua) has "Rested" over and under the place's
-- name: in a bar the line over isn't drawn, so the one under says it. Off the
-- bar (a player 2026-12-10 moved it to the middle of the screen) both showed:
-- "Rested" twice. Draws the card (CombatVision.lua's ns.PlayCard) in a bar,
-- in the middle of the screen and in the lower third: "Rested" shows once in
-- each. A card with different words over and under keeps both. Says PASS or
-- FAIL per check.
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

-- The card's lines as drawn: the words over, the name, the words under.
local function Lines(place, card)
	-- (In a bar: one of its own, no letterbox needed.)
	local look = setmetatable({ combatPlace = place, combatBarFallback = "bar" },
		{ __index = ns.CardLook("rested") })
	local frame = CreateFrame("Frame")
	ns.PlayCard(frame, look, 1920, 1080, 1, card or ns.CardSample("rested"))
	local cue = frame.cue
	local over = cue.meta:IsShown() and cue.meta:GetText() or nil
	local under = cue.sub:IsShown() and cue.sub:GetText() or nil
	return over, under, cue.barSide
end

local function Count(over, under, word)
	return (over == word and 1 or 0) + (under == word and 1 or 0)
end

local rested = ns.L and ns.L["Rested"] or "Rested"
for _, place in ipairs({ "top", "screen", "third" }) do
	local over, under, bar = Lines(place)
	Check(place .. ": Rested once", Count(over, under, rested) == 1,
		("over %s, under %s, bar %s"):format(tostring(over), tostring(under), tostring(bar)))
end
local _, under, bar = Lines("top")
Check("top: in a bar, under the name", bar ~= nil and under == rested, tostring(bar))
local over = Lines("screen")
Check("screen: over the name", over == rested, tostring(over))

-- Different words over and under: both stay.
local both = { meta = "Boss 2", name = "Hogger", sub = "Elwynn Forest" }
over, under = Lines("screen", both)
Check("different words: both lines off the bar", over == "Boss 2" and under == "Elwynn Forest",
	tostring(over) .. " / " .. tostring(under))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
