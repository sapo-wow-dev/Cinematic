-- The game's red error line and the Error messages card (Visions/CardMoments.lua's
-- ErrorLine), every state (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-09-error-card-hidden.md):
--   python -I Tools/offline/run.py Tools/offline/errorcardmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/errorcardmatrix.lua forever --base <ref>
-- A red line comes ("Ability is not ready yet.") with the Error messages row
-- on or off, Hide error messages' In combat and Out of combat boxes each on
-- or off, in a fight or not, CineMode's letterbox up or not. Each cell: the
-- card took the line ("card") or it was left to the game's frame, with that
-- frame's alpha (0: hidden by our boxes, 1 shown).
-- The rule (the checkup 2026-12-09; the Options row is "Hide error
-- messages"): a line the player's boxes hide stays hidden; the card never
-- brings it back.
local client = arg and arg[1] or "forever"
local fighting = false
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	-- (A player with Quality of Life and Visions loaded: a new install leaves
	-- Quality of Life out, and its hide boxes read off then.)
	CinematicDB = CinematicDB or {}
	CinematicDB.loadQoL, CinematicDB.loadVisions = true, true
	CinematicDB.resetKept = true -- (still a new install: a player from before keeps the game's line with no letterbox)
	InCombatLockdown = function() return fighting end
	UnitAffectingCombat = function() return fighting end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
local alpha = 1
-- luacheck: push ignore 111 112 113 121 122
UIErrorsFrame = UIErrorsFrame or CreateFrame("Frame", "UIErrorsFrame", UIParent)
-- luacheck: pop
rawset(UIErrorsFrame, "SetAlpha", function(_, a) alpha = a end)
rawset(UIErrorsFrame, "GetAlpha", function() return alpha end)
local letterbox = false
ns.LetterboxUp = function() return letterbox end

local Matrix = dofile("Tools/offline/matrix.lua")
local n = 0
Matrix.Run({
	name = "error-card",
	fixed = { client = client },
	dims = {
		{ "card", { "on", "off" } },
		{ "boxIn", { "on", "off" } },
		{ "boxOut", { "on", "off" } },
		{ "fight", { "yes", "no" } },
		{ "letterbox", { "up", "down" } },
		-- (The HUD, where the text's row and page are: off, nothing's hidden, so the card may show.)
		{ "hud", { "on", "off" } },
	},
	cell = function(c)
		db.enabled, db.cards = true, true -- (cards: Card Vision's own switch, off on a new install)
		fighting = c.fight == "yes"
		letterbox = c.letterbox == "up"
		-- (Quality of Life's two boxes till 2026-12-11: both set, for a diff against older code.)
		db.hideErrorsInCombat, db.hideErrorsOutOfCombat = c.boxIn == "on", c.boxOut == "on"
		db.handleFrames, db.showInInterface, db.handleErrors = c.hud == "on", true, true
		db.errorsHideOutside, db.errorsOutsideInCombat, db.errorsOutsideOutOfCombat = true, c.boxIn == "on", c.boxOut == "on"
		db.cardErrorOn = c.card == "on"
		-- (Our pass, past its wait: the frame's alpha for these boxes.)
		ns.cvarsSeen.at = -math.huge
		local ok, err = pcall(ns.UpdateCVars, false)
		if not ok then return "error " .. tostring(err) end
		if ns.Cards and ns.Cards.Stop then pcall(ns.Cards.Stop) end
		-- (A new line each cell: the card's own repeat check never answers for it.)
		n = n + 1
		local took
		ok, took = pcall(ns.CardErrorLine, "Ability is not ready yet. " .. n)
		if not ok then return "error " .. tostring(took) end
		return took and "card" or ("game alpha=" .. tostring(alpha))
	end,
	pins = {
		-- (Hidden by the box for now's state: hidden, card or not.)
		{ "fight=yes boxIn=on", "game alpha=0" },
		{ "fight=no boxOut=on", "game alpha=0" },
		-- (Not hidden: the card with its row on, letterbox up or not (a new
		-- install's words alone, 2026-12-20), else the game's line.)
		{ "card=off fight=yes boxIn=off", "game alpha=1" },
		{ "card=off fight=no boxOut=off", "game alpha=1" },
		{ "card=on fight=yes boxIn=off", "card" },
		{ "card=on fight=no boxOut=off", "card" },
		-- (The HUD off: the Error Messages tab off with it, nothing hidden. The user's OK, 2026-12-11.)
		{ "hud=off card=off", "game alpha=1" },
		{ "hud=off card=on", "card" },
	},
})
