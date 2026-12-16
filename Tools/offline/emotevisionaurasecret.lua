-- Emote Vision's aura watcher (Visions/EmoteVision.lua, AurasChanged, UNIT_AURA for "player", with
-- the Buff moment ticked) with the event's payload secret, as in a fight (offline, Lua 5.1 via
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/emotevisionaurasecret.lua [forever|retail] < /dev/null
-- 2026-12-16 review (Tools/secret-guard-review.md, U-A1): the debug note asks issecretvalue of
-- addedAuras and updatedAuraInstanceIDs only. A removal-only change has both nil, so the note
-- runs tostring(info.isFullUpdate) on a value the rule forever.unit_aura.payload-secret-in-combat
-- says is secret in fights, and the Fighting() return after it comes too late. A plain OnEvent
-- handler: the error goes to the game's handler, and 5 in 3 s suspend the whole addon.
-- The stand-in secret (Tools/offline/secretstandin.lua) raises on tostring, index, join, arithmetic,
-- order compares; every raise is counted, so a use hidden by a pcall shows too.
-- LIMIT: plain Lua 5.1 cannot make == / ~= on a secret raise, so a test cannot prove an == guard;
-- here the tripwire is whether issecretvalue was asked about isFullUpdate before it was used.
--   FAIL = the failure we are after (old code). The once-only skip log is counted over the whole run. Exit 1 on a FAIL.
local client = arg and arg[1] or "forever"
local Secret = dofile("Tools/offline/secretstandin.lua")
local fight = false
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Secret.Install()
	UnitAffectingCombat = function() return fight end
	InCombatLockdown = function() return fight end
	UnitIsDeadOrGhost = function() return false end
	IsInRaid = function() return false end
	IsInGroup = function() return false end
	C_UnitAuras = {
		GetAuraDataByIndex = function() return nil end,
		GetAuraDataByAuraInstanceID = function(_, id)
			return { auraInstanceID = id, isHelpful = true, expirationTime = 500, name = "Fort" }
		end,
	}
end)
UnitAffectingCombat = function() return fight end
InCombatLockdown = function() return fight end
-- luacheck: pop
local db = ns.db
db.enabled, db.visions, db.emoteVision, db.emoteVisionBuffs = true, true, true, true
ns.BumpSettings()

-- (The game's plain yes/no for "auras are hidden now": a battleground's match, a boss, a key, a fight.)
-- luacheck: push ignore 111 112 121 122
local hiddenNow = false
C_Secrets = C_Secrets or {}
C_Secrets.ShouldAurasBeSecret = function() return hiddenNow end
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- (Every 'safety' line of the whole run: a skip is logged once a session, and the cases before the last one
-- already used it, so the once-only check counts them all.)
local safetyLines = {}
do
	local realLog = ns.Log
	ns.Log = function(category, text)
		if category == "safety" then safetyLines[#safetyLines + 1] = tostring(text) end
		return realLog(category, text)
	end
end

-- (The watcher: the frame EmoteVision.lua made for UNIT_AURA and the emote lines; its handler is
-- the profiler's wrapper around the file's function, which is called alone, as emoteeventsmatrix.lua.)
local function Unwrapped(fn)
	if fn and ns.timedWrappers and ns.timedWrappers[fn] then
		for i = 1, 10 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			if name == "fn" then return value end
		end
	end
	return fn
end
local watcher
for _, frame in ipairs(wow.frames) do
	local onEvent = Unwrapped(frame._scripts and frame._scripts.OnEvent)
	local info = onEvent and debug.getinfo(onEvent, "S")
	if info and info.source:find("EmoteVision.lua", 1, true) and frame._events.UNIT_AURA
		and frame._events.CHAT_MSG_TEXT_EMOTE then
		watcher = frame
	end
end
Check("0: the Emote Vision watcher exists and listens to UNIT_AURA", watcher ~= nil and ns.EmoteVisionListening("UNIT_AURA"))
if not watcher then os.exit(1) end

-- One UNIT_AURA event: ok, the error's first EmoteVision.lua line (from a traceback), the debug note.
local printed
local realPrint = ns.Print
local function Send(info)
	Secret.Reset()
	-- (A closure: Lua 5.1's xpcall passes no arguments on.)
	local ok, err = xpcall(function() return watcher._scripts.OnEvent(watcher, "UNIT_AURA", "player", info) end,
		debug.traceback)
	local at = not ok and tostring(err):match("EmoteVision%.lua:(%d+)") or nil
	return ok, err, at
end
local function NoteOf()
	printed = {}
	ns.Print = function(text) printed[#printed + 1] = tostring(text) end
	ns.EmoteVisionDebug()
	ns.Print = realPrint
	for _, line in ipairs(printed) do
		local last = line:match("aura events %d+, last: (.-); buffs' end times")
		if last then return last end
	end
end

-- 1. The case under test: a removal-only change, isFullUpdate secret (added and updated nil).
for _, inFight in ipairs({ false, true }) do
	fight = inFight
	local full = Secret.New("boolean")
	local ok, err, at = Send({ isFullUpdate = full, removedAuraInstanceIDs = { 1 } })
	local tag = inFight and "in a fight" or "out of a fight"
	Check("1 removal-only, isFullUpdate secret, " .. tag .. ": no error", ok,
		not ok and ("EmoteVision.lua:" .. tostring(at) .. ": " .. tostring(err):match("^[^\n]*")) or nil)
	Check("1 removal-only, isFullUpdate secret, " .. tag .. ": nothing used a secret", Secret.touches == 0,
		Secret.touches .. " uses")
	Check("1 removal-only, isFullUpdate secret, " .. tag .. ": issecretvalue asked about isFullUpdate first",
		(Secret.asked[full] or 0) > 0)
	local last = NoteOf()
	Check("1 removal-only, isFullUpdate secret, " .. tag .. ": the note says secret or skipped", last ~= nil
		and (last:find("secret", 1, true) or last:find("skipped", 1, true)) ~= nil, last)
end

-- 2. Plain payloads: the same notes as before any fix (what the old code gave).
fight = false
local cases = {
	{ "full update", { isFullUpdate = true }, "full true, added 0, updated 0, removed 0" },
	{ "added", { isFullUpdate = false, addedAuras = { { auraInstanceID = 8, name = "Mark", expirationTime = 600,
		isHelpful = true } } }, "full false, added 1, updated 0, removed 0" },
	{ "removed", { isFullUpdate = false, removedAuraInstanceIDs = { 1, 2 } }, "full false, added 0, updated 0, removed 2" },
}
for _, each in ipairs(cases) do
	for _, inFight in ipairs({ false, true }) do
		fight = inFight
		local ok, err = Send(each[2])
		local last = NoteOf()
		local want = each[3] .. (inFight and "; skipped, fighting" or "")
		Check("2 plain " .. each[1] .. (inFight and ", in a fight" or "") .. ": no error", ok, not ok and tostring(err):match("^[^\n]*") or nil)
		Check("2 plain " .. each[1] .. (inFight and ", in a fight" or "") .. ": same note as before", last == want, last)
	end
end

-- 3. The guard that is there already (a secret added list): still skipped, no error.
fight = false
do
	local list = Secret.New("table")
	local ok, err = Send({ isFullUpdate = false, addedAuras = list, removedAuraInstanceIDs = { 1 } })
	local last = NoteOf()
	Check("3 secret added list: no error, noted secret", ok and last == "secret", ok and last or tostring(err):match("^[^\n]*"))
end

-- 4. No 'safety' line any more: a hidden aura update is skipped quietly (it showed as a dev error in every
-- battleground, 2026-12-16).
do
	Check("4 a secret payload logs no 'safety' line over the whole run", #safetyLines == 0, #safetyLines .. " lines")
end

-- 5. A match hides auras with no fight on (rule forever.pvpmatch.auras-secret): skipped quietly, no read
-- of the payload; the first update after it ends learns the buffs again, no card for what came during it.
do
	fight = false
	hiddenNow = true
	local list = Secret.New("table")
	local ok, err = Send({ isFullUpdate = Secret.New("boolean"), addedAuras = list })
	local last = NoteOf()
	Check("5 hidden, no fight: no error, nothing used a secret", ok and Secret.touches == 0, not ok and tostring(err):match("^[^\n]*") or nil)
	Check("5 hidden, no fight: the note says skipped", last ~= nil and last:find("the game hides auras", 1, true) ~= nil, last)
	hiddenNow = false
	ok, err = Send({ isFullUpdate = false, addedAuras = { { auraInstanceID = 9, name = "Mark", expirationTime = 700, isHelpful = true } } })
	Check("5 after the match: the first update learns again, no error", ok, not ok and tostring(err):match("^[^\n]*") or nil)
	local again = NoteOf()
	Check("5 after the match: the next update reads as before", select(1, Send({ isFullUpdate = false, removedAuraInstanceIDs = { 9 } }))
		and NoteOf() == "full false, added 0, updated 0, removed 1", again)
	Check("5 still no 'safety' line", #safetyLines == 0, #safetyLines .. " lines")
end

print(fails == 0 and ("all passed") or (fails .. " failed"))
if fails > 0 then os.exit(1) end
