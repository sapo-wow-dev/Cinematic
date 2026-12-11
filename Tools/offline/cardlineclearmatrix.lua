-- The game's line frame (UIErrorsFrame) when a card takes its line
-- (Visions/CardMoments.lua: the AddMessage hook, Error messages' and Quest
-- progress's Clear), every state (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-card-line-clear.md):
--   python -I Tools/offline/run.py Tools/offline/cardlineclearmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardlineclearmatrix.lua forever --base <ref>
-- A card takes a line (a red error, or a quest's count) with another line
-- written on the frame before it or not: a yellow line ("Inventory is
-- full.") or a quest's count, 1 s or 10 s before, the Quest progress row on
-- or off. The frame's Clear wipes every line on it, so the card's line is
-- cleared only when no other line was written in the frame's visible time
-- (5 s when it can't be read: this stand-in has none). Each cell: the lines
-- still on the frame after ("none": cleared), the next frame's timers run
-- (the stand-in's own never do: Discovered's second Clear, a frame after its
-- card, went unseen here till 2026-12-11, card 2026-12-11-discover-keeps-lines.md).
local client = arg and arg[1] or "forever"
local now = 100
local timers = {}
local KINDS = { [291] = "ERR_QUEST_ADD_KILL_SII", [50] = "ERR_INV_FULL" }
local function Install()
	-- luacheck: push ignore 111 112 113 121 122 212
	CinematicDB = CinematicDB or {}
	CinematicDB.loadVisions = true
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	ERR_QUEST_ADD_ITEM_SII = "%s: %d/%d"
	ERR_QUEST_ADD_KILL_SII = "%s slain: %d/%d"
	ERR_QUEST_ADD_FOUND_SII = "%s: %d/%d"
	ERR_QUEST_ADD_PLAYER_KILL_SII = "Players slain: %d/%d"
	ERR_QUEST_OBJECTIVE_COMPLETE_S = "%s (Complete)"
	ERR_QUEST_UNKNOWN_COMPLETE = "Objective Complete."
	ERR_ZONE_EXPLORED = "Discovered: %s"
	ERR_ZONE_EXPLORED_XP = "Discovered %s: %d experience gained"
	GetRealZoneText = function() return "Alterac Mountains" end
	GetSubZoneText = function() return "" end
	GetGameMessageInfo = function(kind) return KINDS[kind] end
	-- (Hooks run, as in the game: the stand-in's never do.)
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		rawset(target, name, function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end)
	end
	local errors = CreateFrame("Frame", "UIErrorsFrame", UIParent)
	errors.lines = {}
	rawset(errors, "AddMessage", function(self, text) self.lines[#self.lines + 1] = text end)
	rawset(errors, "Clear", function(self) self.lines = {} end)
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
local errors = _G.UIErrorsFrame
ns.LetterboxUp = function() return true end

local Matrix = dofile("Tools/offline/matrix.lua")
local n = 0
-- (Short names for the lines left: the test's own words.)
local function Left()
	local out = {}
	for _, text in ipairs(errors.lines) do
		out[#out + 1] = text:match("^Inventory") and "info" or text:match("^Wolf") and "count"
			or text:match("^Boar") and "count" or text:match("^Not ready") and "error"
			or text:match("^Discovered") and "discover" or text
	end
	return #out == 0 and "none" or table.concat(out, "+")
end
Matrix.Run({
	name = "card-line-clear",
	fixed = { client = client },
	dims = {
		{ "taker", { "error", "quest", "discover" } },
		{ "other", { "none", "info", "count" } },
		{ "age", { "1s", "10s" } },
		{ "questRow", { "on", "off" } },
	},
	cell = function(c)
		db.enabled, db.cards = true, true
		db.cardErrorOn, db.cardDiscoverOn = true, true
		db.cardQuestProgressOn = c.questRow == "on"
		for _, id in ipairs({ "error", "questProgress", "discover", "newZone", "zone", "subzone" }) do
			pcall(ns.Cards.Cut, id)
		end
		now = now + 60
		timers = {} -- (the last cell's, long gone)
		errors.lines = {}
		-- (New words each cell: no repeat check answers for it.)
		n = n + 1
		if c.other == "info" then
			errors:AddMessage("Inventory is full.", 1, 1, 0, 1, 50)
		elseif c.other == "count" then
			errors:AddMessage(("Wolf %d slain: 1/8"):format(n), 1, 1, 0, 1, 291)
		end
		now = now + (c.age == "1s" and 1 or 10)
		local ok, err
		if c.taker == "error" then
			ok, err = pcall(errors.AddMessage, errors, ("Not ready %d."):format(n), 1, 0.1, 0.1, 1)
		elseif c.taker == "quest" then
			ok, err = pcall(errors.AddMessage, errors, ("Boar %d slain: 2/8"):format(n), 1, 1, 0, 1, 291)
		else
			ok, err = pcall(errors.AddMessage, errors, ("Discovered: Hollow %d"):format(n), 1, 1, 0)
		end
		if not ok then return "error " .. tostring(err) end
		-- (The next frame: what's due now runs, the clock still.)
		for _ = 1, 5 do
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then
					due[#due + 1] = timers[i].fn
					table.remove(timers, i)
				end
			end
			if #due == 0 then break end
			for _, fn in ipairs(due) do pcall(fn) end
		end
		return Left()
	end,
	pins = {
		-- (The card took its line, nothing else written: cleared.)
		{ "other=none taker=error", "none" },
		{ "other=none taker=quest questRow=on", "none" },
		-- (Quest progress off: its count isn't taken, the game's line stays.)
		{ "taker=quest questRow=off other=none", "count" },
		{ "taker=quest questRow=off other=info", "info+count" },
		{ "taker=quest questRow=off other=count", "count+count" },
		-- (A count its own card took went with it: not another line.)
		{ "other=count questRow=on", "none" },
		-- (Another line 10 s before: gone from the frame by now, cleared.)
		{ "age=10s other=info taker=error", "none" },
		{ "age=10s other=info taker=quest questRow=on", "none" },
		{ "age=10s other=count questRow=off taker=error", "none" },
		-- (Another line 1 s before, still on the frame: both stay, the
		-- card's line beside its card.)
		{ "age=1s other=info taker=error", "info+error" },
		{ "age=1s other=info taker=quest questRow=on", "info+count" },
		{ "age=1s other=count questRow=off taker=error", "count+error" },
		-- (Discovered's card the same way: a new place each cell, its card
		-- shown. Checkup follow-up 2026-12-10, card 2026-12-10-discover-line-clear.md.)
		{ "other=none taker=discover", "none" },
		{ "age=10s other=info taker=discover", "none" },
		{ "age=10s other=count questRow=off taker=discover", "none" },
		{ "age=1s other=info taker=discover", "info+discover" },
		{ "age=1s other=count questRow=off taker=discover", "count+discover" },
	},
})
