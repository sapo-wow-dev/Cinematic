-- Where a top bar's card is drawn, with a letterbox up and with none (the audit kit's matrix):
--   python -I Tools/offline/run.py Tools/offline/cardnobarmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardnobarmatrix.lua forever --base <ref>
-- 2026-12-27, a player: Quest progress came up low on the left, where its page says the top bar. With no letterbox up
-- the Ticker, Danger and Triumph cards and a battleground's result fell to the lower third. Now their words sit at the
-- same spot, no bar. saved: what the player has for it: nothing (a new install, and everyone since v2.1.60 who never
-- picked one), "bar" (a player from before v2.1.60: Migrations.lua's cardOwnBarKeptV1) or their own pick, "third".
-- Read off the words drawn, by the game's own drawing code.
local F = dofile("Tools/style-lab/frames.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	C_Timer.After = function() end
	GetGameTime = function() return 14, 30 end
end)
-- luacheck: pop
local db, W, H = ns.db, UIParent:GetWidth(), UIParent:GetHeight()
db.cards, db.styleGeneral = true, true
local frame = CreateFrame("Frame", nil, UIParent)
frame:SetAllPoints(UIParent)

local STYLE = { questProgress = "ticker", explore = "ticker", rested = "ticker", attack = "danger", bossDown = "triumph" }
local function Draw(c)
	db.visualEffects = true
	db.letterbox, db.letterboxPage, ns.lastCinematic = true, c.letterbox == "up", c.letterbox == "up"
	for _, style in pairs(STYLE) do db["cardLookBarFallback_" .. style] = "default" end
	db.cardResultOwnBar = nil
	if c.card == "battleground" then
		db.cardResultOwnBar = c.saved == "bar" or nil
	elseif c.saved ~= "nothing" then
		db["cardLookBarFallback_" .. STYLE[c.card]] = c.saved
	end
	local card = ns.CardSample(c.card)
	ns.PlayCard(frame, card.look or ns.CardLook(c.card), W, H, 1, card)
	local cue = frame.cue
	local left, bottom, width, height = F.Rect(cue.text)
	local up, across = (bottom + height / 2) / H, (left + width / 2) / W
	return ("%s %s%s"):format(up > 0.9 and "top" or up < 0.4 and "low" or "middle",
		across < 0.4 and "left" or across > 0.6 and "right" or "center", cue.barSide and cue.ownBar and ", own bar" or "")
end

local result = Matrix.Run({
	name = "card-no-bar",
	fixed = { client = client },
	dims = { { "card", { "questProgress", "explore", "rested", "attack", "bossDown", "battleground" } },
		{ "saved", { "nothing", "bar", "third" } }, { "letterbox", { "up", "none" } } },
	cell = Draw,
	expect = function(c)
		local spot = (c.card == "questProgress" or c.card == "explore") and "top left" or "top center"
		if c.letterbox == "up" then return spot end
		if c.saved == "bar" then return spot .. ", own bar" end
		-- (The result card has no pick of its own: as with nothing saved.)
		if c.saved == "third" and c.card ~= "battleground" then return "low left" end
		return spot
	end,
})
os.exit(result and result.fails and result.fails > 0 and 1 or 0)
