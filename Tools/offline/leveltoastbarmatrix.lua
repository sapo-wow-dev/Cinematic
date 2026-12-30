-- The game's "You've Reached Level N" banner and the Level up card (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-level-toast.md):
--   python -I Tools/offline/run.py Tools/offline/leveltoastbarmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/leveltoastbarmatrix.lua forever --base <ref>
-- The Level up card ticked or not, its Show in row saying here or not here
-- (a rule), the client. Seen: the game's banner kept or skipped as it comes.
-- (leveltoastmatrix.lua with more states: card Tools/audits/2026-12-29-level-toast-no-bar.md.) Also: where its look goes (the letterbox's top bar
-- or the middle, No letterbox on Don't show), a letterbox up or none, and a fight (its In a fight row: skip, wait or show).
-- And whether the card itself comes: never neither.
local client = arg and arg[1] or "forever"
local now, fight = 5000, false
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(game)
	Enum = Enum or {}
	Enum.EventToastEventType = Enum.EventToastEventType or { LevelUp = 1 }
	EventToastManagerFrame = game.CreateFrame and game.CreateFrame("Frame", "EventToastManagerFrame") or CreateFrame("Frame", "EventToastManagerFrame")
	EventToastManagerFrame.DisplayToast = function(self) self.shown = (self.shown or 0) + 1 end
	GetTime = function() return now end
	UnitAffectingCombat = function() return fight end
	InCombatLockdown = function() return fight end
end)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
local db = ns.db
local manager = _G.EventToastManagerFrame
-- (The Level up card's Show in row: here or not, as asked.)
local rowHere = true
local RowOnNow = ns.RowOnNow
ns.RowOnNow = function(row, ...)
	if row == "card:levelUp" then return rowHere end
	return RowOnNow(row, ...)
end
local function FightOver() wow.Fire("PLAYER_REGEN_ENABLED") end
Matrix.Run({
	name = "level-toast-bar",
	fixed = { client = client },
	dims = {
		{ "card", { "ticked", "off" } },
		{ "row", { "here", "not-here" } },
		{ "spot", { "middle", "bar" } },
		{ "letterbox", { "up", "none" } },
		{ "fight", { "none", "on", "just-over" } },
		{ "infight", { "skip", "wait", "show" } },
	},
	cell = function(c)
		db.visions, db.cards = true, true
		db.cardLevelUpOn = c.card == "ticked"
		rowHere = c.row == "here"
		db[ns.CardKey("Place", "levelUp")] = c.spot == "bar" and "top" or "screen"
		db[ns.CardKey("BarFallback", "levelUp")] = "none"
		ns.LetterboxUp = function() return c.letterbox == "up" end
		db.cardFight_levelUp = c.infight
		-- (A fight on: a card asks as it fires, which marks it. Over: a second ago.)
		now, fight = now + 100, c.fight ~= "none"
		if fight then ns.Cards.Fire("levelUp", { name = "", sub = "", meta = "" }) end
		fight, now = c.fight == "on", now + 1
		if c.fight == "just-over" then FightOver() end
		ns.BumpSettings()
		manager.currentDisplayingToast = { toastInfo = { eventType = Enum.EventToastEventType.LevelUp, title = "Level 12" } }
		local ok, skipped = pcall(ns.SkipLevelToast, manager)
		if not ok then return "error" end
		local card = ns.Cards.Fire("levelUp", { name = "Level 12", sub = "", meta = "" })
		return (skipped and "banner=skipped" or "banner=kept") .. (card and " card=yes" or " card=no")
	end,
	pins = {
		-- (The card off, or not allowed here: no card comes, the game's banner stays.)
		{ "", "banner=kept card=no" },
		{ "card=ticked row=here", client == "forever" and "banner=skipped card=yes" or "banner=kept card=yes" },
		{ "card=ticked row=here spot=bar letterbox=none", "banner=kept card=no" },
		{ "card=ticked row=here fight=on infight=skip", "banner=kept card=no" },
		{ "card=ticked row=here fight=just-over infight=skip", "banner=kept card=no" },
		-- (WoW Forever, ticked and allowed: our card plays for it, the banner skipped.)
	},
})
