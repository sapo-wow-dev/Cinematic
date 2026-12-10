-- The Quest progress done card's sound, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-quest-done-sound.md):
--   python -I Tools/offline/run.py Tools/offline/questdonesoundmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/questdonesoundmatrix.lua forever --base <ref>
-- An objective done ("Wolf Pelt (Complete)"), Quest progress's Align left (the
-- Ticker's own), with "done in the middle" (cardQuestDoneCenter) on or off;
-- its count card ("Wolf Pelt: 8/8") up, being cut, or none; another card
-- (Discovered) in the top bar's right spot up, being cut, or none; Quest
-- progress's Sounds tab on or off; the letterbox up or not (not: every card in
-- the middle spot, one at a time). Each cell: the done card's sound played or
-- not. Right (checkup 2026-12-10): one card's sound at a time, so not while
-- ANOTHER spot's card is up; a card being cut (fading out) doesn't count.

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

local db = ns.db
db.cards, db.cardQuestProgressOn = true, true
db.styleGeneral = true -- (the Cards page's own looks read only with Style on: ns.StyleOn)
db.cardAlign_questProgress = "default" -- (left: the Ticker's own)
ns.lastCinematic = true
ns.LetterboxHeight = function() return 60, 60 end
local sounds = 0
ns.PlayCardCueSound = function(id) if id == "questProgress" then sounds = sounds + 1 end end
local n = 0

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-done-sound",
	fixed = { client = client },
	dims = {
		{ "letterbox", { "up", "off" } },
		{ "center", { "on", "off" } },
		{ "count", { "up", "cut", "none" } },
		{ "other", { "up", "cut", "none" } },
		{ "sounds", { "on", "off" } },
	},
	cell = function(c)
		n = n + 1
		db.letterbox = true
		pcall(ns.Cards.Cut, "questProgress")
		pcall(ns.Cards.Cut, "discover")
		Advance(40)
		errors.lines = {}
		db.letterbox = c.letterbox == "up"
		db.cardQuestDoneCenter = c.center == "on"
		if c.sounds == "off" then db["tabOn:Card:questProgress:sounds"] = false end
		local name = "Pelt" .. n
		if c.other ~= "none" then
			-- (Its own look: the top bar's right spot, wherever Discovered's is.)
			local look = setmetatable({ combatPlace = "top", combatAlign = "right" },
				{ __index = ns.CardLook("discover") })
			ns.Cards.Fire("discover", { name = "Goldshire", sub = "", look = look }, true)
			Advance(0.2)
		end
		if c.count ~= "none" then
			GameFirst(290, name .. ": 8/8")
			Advance(0.2)
		end
		if c.other == "cut" then ns.Cards.Cut("discover") end
		if c.count == "cut" then ns.Cards.Cut("questProgress") end
		sounds = 0
		GameFirst(294, name .. " (Complete)")
		Advance(c.letterbox == "up" and 1 or 15) -- (no letterbox: one at a time, it may wait its turn)
		local out = sounds == 0 and "silent" or sounds == 1 and "sound" or ("sound x" .. sounds)
		db["tabOn:Card:questProgress:sounds"] = nil
		db.letterbox = true
		return out
	end,
	pins = {
		-- Nothing else up, or what is is being cut (fading out): its sound.
		-- (No letterbox: every card in the middle, one at a time, its sound
		-- as it shows.)
		{ "", "sound" },
		-- Another spot's card up (not being cut): the first one's sound only.
		{ "letterbox=up other=up", "silent" },
		-- Its Sounds tab off: never.
		{ "sounds=off", "silent" },
	},
})
