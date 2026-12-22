-- The game's line frame (UIErrorsFrame) when a card takes its line
-- (Visions/CardMoments.lua: the AddMessage hook, Error messages' and Quest
-- progress's Clear), every state (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-card-line-clear.md):
--   python -I Tools/offline/run.py Tools/offline/cardlineclearmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardlineclearmatrix.lua forever --base <ref>
-- A card takes a line (a red error, or a quest's count) with another line
-- written on the frame before it or not: a yellow line ("Inventory is
-- full."), a quest's count or a red error, 1 s or 10 s before, the Quest
-- progress row on or off, the letterbox up or not (down: no error card, so
-- a fight's red errors stay on the frame: the state this test had left out
-- while players saw every quest count twice, card 2026-12-11-card-line-own.md).
-- The frame's Clear wipes every line on it, so with another line written in
-- the frame's visible time (5 s when it can't be read: this stand-in has
-- none) only the card's own line is blanked. Each cell: the lines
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
	-- (Each line a text of the frame's, as the game's MessageFrame has them:
	-- there to find a frame after it's written, not at once. In game, run
	-- q244d 2026-12-11; a stand-in that had it at once passed a fix that did
	-- nothing in game.)
	rawset(errors, "AddMessage", function(self, text, _, _, _, _, id)
		self.lines[#self.lines + 1] = { text = text, id = id, at = now,
			GetText = function(line) return line.text end,
			SetText = function(line, words) line.text = words end }
	end)
	rawset(errors, "GetRegions", function(self)
		local up = {}
		for _, line in ipairs(self.lines) do if line.at < now then up[#up + 1] = line end end
		return unpack(up)
	end)
	rawset(errors, "GetFontStringByID", function(self, id)
		for i = #self.lines, 1, -1 do
			if self.lines[i].id == id and self.lines[i].at < now then return self.lines[i] end
		end
	end)
	rawset(errors, "Clear", function(self) self.lines = {} end)
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
local errors = _G.UIErrorsFrame
local bars = true
ns.LetterboxUp = function() return bars end

-- (The next frames: the addon's look for a line it took, if it has one.)
local function Frames(count)
	for _ = 1, count do
		now = now + 0.02
		local looker = ns.cardLineLooker
		if looker and looker:IsShown() then looker._scripts.OnUpdate(looker, 0.02) end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
local n = 0
-- (Short names for the lines left: the test's own words.)
local function Left()
	local out = {}
	for _, line in ipairs(errors.lines) do
		local text = line.text
		if text ~= "" then out[#out + 1] = text:match("^Inventory") and "info" or text:match("^Wolf") and "count"
			or text:match("^Boar") and "count" or text:match("^Not ready") and "error"
			or text:match("^Discovered") and "discover" or text end
	end
	return #out == 0 and "none" or table.concat(out, "+")
end
Matrix.Run({
	name = "card-line-clear",
	fixed = { client = client },
	dims = {
		{ "taker", { "error", "quest", "discover" } },
		{ "other", { "none", "info", "count", "error" } },
		{ "age", { "1s", "10s" } },
		{ "questRow", { "on", "off" } },
		{ "bars", { "up", "down" } },
	},
	cell = function(c)
		db.enabled, db.cards = true, true
		db.cardErrorOn, db.cardDiscoverOn = true, true
		-- (A player from before 2026-12-20, Style on: No letterbox "Don't show". Style off and new installs show the words alone.)
		db.styleGeneral, db.cardBarFallback_error = true, "none"
		db.cardQuestProgressOn = c.questRow == "on"
		for _, id in ipairs({ "error", "questProgress", "discover", "newZone", "zone", "subzone" }) do
			pcall(ns.Cards.Cut, id)
		end
		bars = c.bars == "up"
		now = now + 60
		timers = {} -- (the last cell's, long gone)
		errors.lines = {}
		-- (New words each cell: no repeat check answers for it.)
		n = n + 1
		if c.other == "info" then
			errors:AddMessage("Inventory is full.", 1, 1, 0, 1, 50)
		elseif c.other == "count" then
			errors:AddMessage(("Wolf %d slain: 1/8"):format(n), 1, 1, 0, 1, 291)
		elseif c.other == "error" then
			errors:AddMessage(("Not ready, other %d."):format(n), 1, 0.1, 0.1, 1)
		end
		Frames(10)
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
		Frames(10)
		return Left()
	end,
	-- (What's right: a line a card took is never up beside it, and a line no
	-- card took is never lost while it would still show. Later pins win.)
	pins = {
		-- (The card took its line, nothing else showing: an empty frame.)
		{ "", "none" },
		-- (Another line 1 s before, still on the frame: it stays, alone.)
		{ "age=1s other=info", "info" },
		{ "age=1s other=count questRow=off", "count" },
		{ "age=1s other=error bars=down", "error" },
		-- (No letterbox: no error card, the game's red line stays, and the
		-- stand-in's Clear is the only thing that ever takes an older one.)
		{ "taker=error bars=down other=none", "error" },
		{ "taker=error bars=down other=info", "info+error" },
		{ "taker=error bars=down other=count questRow=on", "error" },
		{ "taker=error bars=down other=count questRow=off", "count+error" },
		{ "taker=error bars=down other=error", "error+error" },
		-- (Quest progress off: its count isn't taken, the game's line stays.)
		{ "taker=quest questRow=off other=none", "count" },
		{ "taker=quest questRow=off other=info", "info+count" },
		{ "taker=quest questRow=off other=count", "count+count" },
		{ "taker=quest questRow=off other=error bars=up", "count" },
		{ "taker=quest questRow=off other=error bars=down", "error+count" },
	},
})
