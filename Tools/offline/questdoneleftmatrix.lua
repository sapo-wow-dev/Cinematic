-- Where a finished objective's card plays, by who picked its Align (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-quest-done-left.md; its other states:
-- questdonematrix.lua):
--   python -I Tools/offline/run.py Tools/offline/questdoneleftmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/questdoneleftmatrix.lua forever --base <ref>
-- "Done in the middle" (cardQuestDoneCenter) moves it from the Ticker's left
-- end to the middle. Right (a player, 2026-12-11, had every ticker card on
-- Left): only while nobody picked Left, on Quest progress's Style tab or the
-- Ticker's (Card Types). Style off, or the card's Style tab off: what was
-- picked there doesn't count. Each cell: what's up in the top bar's spots.

local client = arg and arg[1] or "forever"
local now = 100
local timers = {}
local KINDS = { [290] = "ERR_QUEST_ADD_ITEM_SII", [294] = "ERR_QUEST_OBJECTIVE_COMPLETE_S" }
local errors
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	ERR_QUEST_ADD_ITEM_SII = "%s: %d/%d"
	ERR_QUEST_ADD_KILL_SII = "%s slain: %d/%d"
	ERR_QUEST_ADD_FOUND_SII = "%s: %d/%d"
	ERR_QUEST_ADD_PLAYER_KILL_SII = "Players slain: %d/%d"
	ERR_QUEST_OBJECTIVE_COMPLETE_S = "%s (Complete)"
	ERR_QUEST_UNKNOWN_COMPLETE = "Objective Complete."
	GetGameMessageInfo = function(kind) return KINDS[kind] end
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		rawset(target, name, function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end)
	end
	errors = CreateFrame("Frame", "UIErrorsFrame", UIParent)
	errors.lines = {}
	rawset(errors, "AddMessage", function(self, text) self.lines[#self.lines + 1] = text end)
	rawset(errors, "Clear", function(self) self.lines = {} end)
	-- luacheck: pop
end)

local function Advance(seconds)
	local stop = now + seconds
	while now < stop - 1e-9 do
		now = math.min(stop, now + 0.1)
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now + 1e-9 then
				due[#due + 1] = timers[i]
				table.remove(timers, i)
			end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do pcall(timer.fn) end
		for _, slot in pairs(ns.Cards.Spots()) do
			local screen = slot.frame
			local update = screen and screen._scripts and screen._scripts.OnUpdate
			if update then pcall(update, screen, 0.1) end
		end
	end
end
local function GameFirst(kind, text)
	errors:AddMessage(text, 1, 1, 0, 1, kind)
	wow.Fire("UI_INFO_MESSAGE", kind, text)
end
local function In(spot)
	local slot = ns.Cards.Spots()[spot]
	local card = slot and slot.current
	return card and (card.name .. ":" .. card.sub) or "-" -- (no "|": the card's tables split on it)
end

local db = ns.db
db.cards, db.cardQuestProgressOn = true, true
db.styleGeneral = true -- (the Cards page's own looks read only with Style on: ns.StyleOn)
db.letterbox, ns.lastCinematic = true, true
ns.LetterboxHeight = function() return 60, 60 end
db.letterboxPage, db.visualEffects = true, true -- (its page's switch, off on a new install since then)
local n = 0
local OWN, TYPE, TAB = "cardAlign_questProgress", ns.CardStyleKey("Align", ns.CardBase("questProgress")),
	"tabOn:Card:questProgress:style"

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-done-left",
	fixed = { client = client },
	dims = {
		{ "center", { "on", "off" } },
		{ "own", { "none", "left", "center", "right" } },
		{ "type", { "none", "left", "right" } },
		{ "style", { "on", "off", "taboff" } },
		{ "count", { "up", "none" } },
	},
	cell = function(c)
		n = n + 1
		pcall(ns.Cards.Cut, "questProgress")
		Advance(40)
		errors.lines = {}
		db.cardQuestDoneCenter = c.center == "on"
		db[OWN] = c.own == "none" and "default" or c.own
		db[TYPE] = c.type == "none" and "default" or c.type
		db.styleGeneral = c.style ~= "off"
		db.styleOffOld = c.style == "off" or nil -- (whose Style was off before 2026-12-25: it holds the page's looks)
		db[TAB] = c.style ~= "taboff"
		ns.CardPageForImport(db) -- (the Style tab's switch went on 2026-12-26: as the update leaves an old player's)
		local name = "Pelt" .. n
		if c.count == "up" then
			GameFirst(290, name .. ": 8/8")
			Advance(0.2)
		end
		GameFirst(294, name .. " (Complete)")
		Advance(1) -- (a card put away or replaced: its fade out done)
		local out = ("left=%s center=%s right=%s"):format(In("top_left"), In("top_center"), In("top_right")):gsub(name, "Pelt")
		db[OWN], db[TYPE], db.styleGeneral, db[TAB] = "default", "default", true, nil
		return out
	end,
	pins = {
		-- Nobody picked: the middle (on), the Ticker's left end (off).
		{ "center=on own=none type=none", "left=- center=Pelt:Complete right=-" },
		{ "center=off own=none type=none", "left=Pelt:Complete center=- right=-" },
		-- The Ticker's, for every card of it.
		{ "own=none type=left", "left=Pelt:Complete center=- right=-" },
		{ "own=none type=right", "left=- center=- right=Pelt:Complete" },
		-- Its own wins over the type's.
		{ "own=left", "left=Pelt:Complete center=- right=-" },
		{ "own=center", "left=- center=Pelt:Complete right=-" },
		{ "own=right", "left=- center=- right=Pelt:Complete" },
		-- Its Style tab off: its own doesn't count, the type's does.
		{ "center=on style=taboff type=none", "left=- center=Pelt:Complete right=-" },
		{ "center=off style=taboff type=none", "left=Pelt:Complete center=- right=-" },
		{ "style=taboff type=left", "left=Pelt:Complete center=- right=-" },
		{ "style=taboff type=right", "left=- center=- right=Pelt:Complete" },
		-- Style off: as it comes.
		{ "center=on style=off", "left=- center=Pelt:Complete right=-" },
		{ "center=off style=off", "left=Pelt:Complete center=- right=-" },
	},
})
