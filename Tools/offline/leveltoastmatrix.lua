-- The game's "You've Reached Level N" banner and the Level up card (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-level-toast.md):
--   python -I Tools/offline/run.py Tools/offline/leveltoastmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/leveltoastmatrix.lua forever --base <ref>
-- The Level up card ticked or not, its Show in row saying here or not here
-- (a rule), the client. Seen: the game's banner kept or skipped as it comes.
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(wow)
	Enum = Enum or {}
	Enum.EventToastEventType = Enum.EventToastEventType or { LevelUp = 1 }
	EventToastManagerFrame = wow.CreateFrame and wow.CreateFrame("Frame", "EventToastManagerFrame") or CreateFrame("Frame", "EventToastManagerFrame")
	EventToastManagerFrame.DisplayToast = function(self) self.shown = (self.shown or 0) + 1 end
	UnitAffectingCombat = function() return false end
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
Matrix.Run({
	name = "level-toast",
	fixed = { client = client },
	dims = {
		{ "card", { "ticked", "off" } },
		{ "row", { "here", "not-here" } },
	},
	cell = function(c)
		db.visions, db.cards = true, true
		db.cardLevelUpOn = c.card == "ticked"
		rowHere = c.row == "here"
		ns.BumpSettings()
		manager.currentDisplayingToast = { toastInfo = { eventType = Enum.EventToastEventType.LevelUp, title = "Level 12" } }
		local ok, skipped = pcall(ns.SkipLevelToast, manager)
		if not ok then return "error" end
		return skipped and "banner=skipped" or "banner=kept"
	end,
	pins = {
		-- (The card off, or not allowed here: no card comes, the game's banner stays.)
		{ "", "banner=kept" },
		-- (WoW Forever, ticked and allowed: our card plays for it, the banner skipped.)
		client == "forever" and { "card=ticked row=here", "banner=skipped" } or nil,
	},
})
