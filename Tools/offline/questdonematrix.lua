-- The Quest progress card's done card in the letterbox's top bar, every state
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-quest-done-card.md):
--   python -I Tools/offline/run.py Tools/offline/questdonematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/questdonematrix.lua forever --base <ref>
-- An objective done ("Wolf Pelt (Complete)") with "done in the middle"
-- (cardQuestDoneCenter) on or off, the Cards page's Align for Quest progress
-- left (its Ticker's own), center or right, a count card ("Wolf Pelt: 8/8")
-- up or not when it comes. Each cell: what's up in the top bar's three spots
-- and whether the game's line stays. Right (checkup 2026-12-10): one quest
-- card at a time (the done card replaces the count, wherever it plays); the
-- middle only from the Ticker's left end, an Align picked on the page kept.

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

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-done",
	fixed = { client = client },
	dims = {
		{ "center", { "on", "off" } },
		{ "align", { "left", "center", "right" } },
		{ "count", { "up", "none" } },
	},
	cell = function(c)
		n = n + 1
		pcall(ns.Cards.Cut, "questProgress")
		Advance(40)
		errors.lines = {}
		db.cardQuestDoneCenter = c.center == "on"
		db.cardAlign_questProgress = c.align == "left" and "default" or c.align
		local name = "Pelt" .. n
		if c.count == "up" then
			GameFirst(290, name .. ": 8/8")
			Advance(0.2)
		end
		GameFirst(294, name .. " (Complete)")
		Advance(1) -- (a card put away or replaced: its fade out done)
		local out = ("left=%s center=%s right=%s line=%s"):format(In("top_left"), In("top_center"), In("top_right"),
			#errors.lines == 0 and "gone" or "stays"):gsub(name, "Pelt")
		db.cardAlign_questProgress = "default"
		return out
	end,
	pins = {
		-- Done in the middle off: the done card where the count's plays, replacing it.
		{ "center=off align=left", "left=Pelt:Complete center=- right=- line=gone" },
		{ "center=off align=center", "left=- center=Pelt:Complete right=- line=gone" },
		{ "center=off align=right", "left=- center=- right=Pelt:Complete line=gone" },
		-- On: from the Ticker's left end to the middle, the count put away.
		{ "center=on align=left", "left=- center=Pelt:Complete right=- line=gone" },
		-- On, an Align picked on the page: kept.
		{ "center=on align=center", "left=- center=Pelt:Complete right=- line=gone" },
		{ "center=on align=right", "left=- center=- right=Pelt:Complete line=gone" },
	},
})
