-- A card takes only its own line off the game's line frame, the hard cases
-- (Visions/CardMoments.lua Take; card Tools/audits/2026-12-11-card-line-own.md;
-- every plain state: cardlineclearmatrix.lua):
--   python -I Tools/offline/run.py Tools/offline/cardlinetake.lua [forever|retail] < /dev/null
-- A player's fight, 2026-12-11 (14 of 17 quest counts came within 2 s of a
-- red error), a secret line beside it, the same words up twice, a frame that
-- names its lines by kind only, one that can't be read at all (said in the log).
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

local SECRET = "secret words"
issecretvalue = function(value) return value == SECRET end -- luacheck: ignore 111 112 121 122
db.enabled, db.cards = true, true
db.cardQuestProgressOn, db.cardErrorOn = true, true
-- (A player from before 2026-12-20, Style on: No letterbox "Don't show". Style off and new installs show the words alone.)
db.styleGeneral, db.cardBarFallback_error = true, "none"
bars = false
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Left()
	local out = {}
	for _, line in ipairs(errors.lines) do if line.text ~= "" then out[#out + 1] = line.text end end
	return table.concat(out, " + ")
end
local logged = {}
local realLog = ns.Log
ns.Log = function(category, text, ...) logged[#logged + 1] = tostring(text) return realLog(category, text, ...) end
local function Said(words)
	for _, text in ipairs(logged) do if text:find(words, 1, true) then return true end end
	return false
end
local function Fresh()
	pcall(ns.Cards.Cut, "questProgress")
	now = now + 60
	errors.lines, logged = {}, {}
end
local function Red(text) errors:AddMessage(text, 1, 0.1, 0.1, 1) end
local function Count(text) errors:AddMessage(text, 1, 1, 0, 1, 291) end
-- (A count its card took, then the next half second's frames.)
local function Counted(text) Count(text) Frames(25) end

-- The player's log: errors 1 to 2 s before each count, count after count.
Fresh()
local doubled = 0
for i = 1, 12 do
	Red("Not enough energy") now = now + (i % 2 == 0 and 1 or 2)
	Count(("Wolf slain: %d/12"):format(i))
	Frames(10)
	if Left():find("Wolf", 1, true) then doubled = doubled + 1 end
	now = now + 1
	Red("Ability is not ready yet.")
	now = now + 1
end
Check("a fight's 12 counts among red errors: none left beside its card", doubled == 0, doubled .. " left")
Check("...the red errors all still there", select(2, Left():gsub("Not enough energy", "")) == 12)
Check("...nothing said of a line not found", not Said("not found on the game's frame"))

Fresh()
errors:AddMessage(SECRET, 1, 1, 0, 1)
now = now + 1
Counted("Wolf slain: 3/8")
Check("a secret line showing: kept, the count gone", Left() == SECRET, Left())

Fresh()
Red("Not enough energy")
errors.lines[#errors.lines + 1] = { text = "Wolf slain: 4/8", at = now - 1, GetText = function(l) return l.text end,
	SetText = function(l, words) l.text = words end }
Counted("Wolf slain: 4/8")
Check("the same count up twice: both go", Left() == "Not enough energy", Left())

local regions, byID = errors.GetRegions, errors.GetFontStringByID
rawset(errors, "GetRegions", function() end)
Fresh()
Red("Not enough energy")
Counted("Wolf slain: 5/8")
Check("lines named by their kind only: found, the count gone", Left() == "Not enough energy", Left())
rawset(errors, "GetFontStringByID", function() end)
Fresh()
Red("Not enough energy")
local ok, err = pcall(function() Count("Wolf slain: 6/8") Frames(60) end)
Check("lines that can't be found: no error", ok, err)
Check("...and the log says the line stays", Said("not found on the game's frame"))
rawset(errors, "GetRegions", regions)
rawset(errors, "GetFontStringByID", byID)

Fresh()
Red("Not enough energy")
Count("Wolf slain: 7/8") Count("Wolf slain: 8/8")
Frames(1)
Check("two counts at once: both gone the frame they're up", Left() == "Not enough energy", Left())
Frames(25)
Check("done looking: nothing left running each frame", not ns.cardLineLooker:IsShown())
now = now + 1
errors:AddMessage("Wolf slain: 8/8 is not a count", 1, 1, 0)
Frames(10)
Check("a later line no card took stays", Left():find("is not a count", 1, true) ~= nil, Left())
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
