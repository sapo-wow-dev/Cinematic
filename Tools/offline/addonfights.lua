-- Addon rows' fight meter check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/addonfights.lua < /dev/null
-- The frames on the Addons > Loaded rows are counted while they set their own
-- alpha against CineMode's fade (Conflicts.lua's ns.NoteAddonFight, called from
-- Frames.lua). A frame that keeps doing it is followed at once, one seen 6 times
-- gets a row on Addons > Conflicts (Both = Auto, Ours, Theirs), Theirs lets the
-- frames go, a frame set at more than 30 a second is let be a few seconds (not
-- with Ours), the dot's tooltip lines say the numbers and a name that isn't
-- there. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_fightTest") then
			local old = target[method]
			target[method] = function(...)
				old(...)
				fn(...)
			end
		end
	end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- Existing players: a saved db from before this has no addonFights; it gets an
-- empty one and no other setting changes (no row, nothing followed at once).
Check("a fresh db starts with no saved fights", type(ns.db.addonFights) == "table" and next(ns.db.addonFights) == nil)
do
	local before = {}
	for k, v in pairs(ns.db) do if k ~= "addonFights" then before[k] = v end end
	ns.db.addonFights = nil
	ns.EnsureTables()
	local same = type(ns.db.addonFights) == "table" and next(ns.db.addonFights) == nil
	for k, v in pairs(before) do if ns.db[k] ~= v then same = false end end
	Check("an old saved db gets an empty addonFights, every other key the same", same)
	Check("nothing saved: no fight followed at once, no Theirs yield", ns.AddonFightHooked("anyRow") == false
		and ns.FrameYieldedTo(CreateFrame("Frame", "FightNoSavedFrame", UIParent)) == nil)
end

ns.db.handleFrames = true
ns.db.handleAddonFrames = true
ns.MarkChatHolders = function() end
ns.Print = function() end

-- A row of an addon that's "loaded" (the real rows come from Support/).
table.insert(ns.ADDON_FRAMES, { key = "fightTest", addon = "FightAddon", label = "Fight test", short = "Fight test",
	about = "its frame", names = { "FightTestFrame", "FightTestMissing" }, addon_loaded = true, loaded = true })

local frame = CreateFrame("Frame", "FightTestFrame", UIParent)
rawset(frame, "_fightTest", true)
frame._alpha = 1
frame.SetAlpha = function(self, alpha) self._alpha = alpha end
frame.GetAlpha = function(self) return self._alpha end
ns.AddFoundFrame(frame, "addon:fightTest", true, false)
local entry
for _, each in ipairs(ns.managed) do
	if each.frame == frame then entry = each end
end
Check("faded, with its row's key", entry ~= nil and entry.addonKey == "fightTest")
if not entry then
	print("1 check(s) failed")
	os.exit(1)
end
ns.SetEntryAlpha(entry, 0)
pcall(ns.SyncSwitches)

-- The addon sets its alpha, then the pass finds it changed and puts ours back.
local function Fight(times)
	for _ = 1, times do
		frame:SetAlpha(1)
		if not ns.EntryHooked(entry) then pcall(ns.SyncOwnAlphas) end -- (the pass finds it, as in game)
		if entry.applied ~= 0 or frame._alpha ~= 0 then ns.SetEntryAlpha(entry, 0) end
	end
end

Check("not followed at once to start with", not ns.EntryHooked(entry))
Check("no lines before any fight (its names: one is there, one not)", (function()
	local lines = ns.AddonFightLines("fightTest")
	return lines and #lines == 1 and lines[1]:find("FightTestMissing", 1, true) and not lines[1]:find("FightTestFrame,", 1, true)
end)(), (ns.AddonFightLines("fightTest") or { "none" })[1])
Fight(2)
Check("2 fights counted", entry.fN == 2, entry.fN)
Check("2 fights: still not followed at once", not ns.EntryHooked(entry))
Fight(1)
Check("3 fights in a minute: followed at once", ns.EntryHooked(entry))
Check("3 fights: no row yet", ns.db.addonFights.fightTest == nil)
Fight(3)
Check("6 fights: saved", ns.db.addonFights.fightTest == "FightAddon", tostring(ns.db.addonFights.fightTest))
local row
for _, each in ipairs(ns.CONFLICTS) do
	if each.key == "fight:fightTest" then row = each end
end
Check("6 fights: a Frames row on Conflicts", row ~= nil and row.group == "frames" and row.addon == "FightAddon")
Check("the row starts at Both (Auto), not asked at login",
	row and ns.ConflictPick(row) == "both" and not ns.ConflictUndecided(row))
Check("followed at once for a new frame of the row", ns.AddonFightHooked("fightTest") == true)

local lines = ns.AddonFightLines("fightTest")
Check("dot lines: the count, the last minute and the pick", lines and #lines >= 3
	and lines[1]:find("6 times", 1, true) and lines[3] and lines[3]:find("Auto", 1, true), lines and lines[1])

-- The dot's pick line says when the page isn't made yet (Conflicts.lua:643): the
-- in-game test (qfb3e..qdd81) never had the page missing, so it is pinned here.
do
	local was = ns.conflictsPageMade
	ns.conflictsPageMade = false
	local without = ns.AddonFightLines("fightTest")
	ns.conflictsPageMade = true
	local with = ns.AddonFightLines("fightTest")
	ns.conflictsPageMade = was
	Check("page not made: the pick line says (after a /reload)", without and without[3] and without[3]:find("after a /reload", 1, true), without and without[3])
	Check("page made: no such words", with and with[3] and not with[3]:find("after a /reload", 1, true), with and with[3])
end

-- Theirs: the frames go; back to Both: faded again.
ns.SetConflictPick(row, "theirs")
Check("Theirs: yielded to the addon", ns.FrameYieldedTo(frame) == "FightAddon")
Check("Theirs: not followed at once for a new frame", ns.AddonFightHooked("fightTest") == false)
ns.SetConflictPick(row, "both")
Check("the row's Both is called Auto, the others keep their words", ns.ConflictPickLabel("both", row) == "Auto"
	and ns.ConflictPickLabel("both") == "Both" and ns.ConflictPickLabel("ours", row) == "Ours")
Check("Both: not yielded", ns.FrameYieldedTo(frame) == nil)

-- A fight loop: more than 30 in a second.
local now = GetTime()
entry.fS, entry.fSn, entry.backoff = now, 0, nil
for _ = 1, 31 do ns.NoteAddonFight(entry, true) end
Check("more than 30 a second: let be", entry.backoff == true and (entry.backoffs or 0) == 1)
entry.backoff, entry.fS, entry.fSn = nil, now, 0
ns.SetConflictPick(row, "ours")
for _ = 1, 31 do ns.NoteAddonFight(entry, true) end
Check("Ours: never let be", entry.backoff == nil)
ns.SetConflictPick(row, "both")

-- A row with noBackoff (HealKit's cooldown icons, set every frame by design):
-- never let be, even on Both; the count and the flag still run.
do
	local known
	for _, each in ipairs(ns.ADDON_FRAMES) do
		if each.key == "fightTest" then known = each end
	end
	known.noBackoff = true
	entry.backoff, entry.noBackoff, entry.fS, entry.fSn = nil, nil, GetTime(), 0
	local before = entry.fN
	for _ = 1, 100 do ns.NoteAddonFight(entry, true) end
	Check("noBackoff: 100 in a second, never let be", entry.backoff == nil and (entry.backoffs or 0) == 1
		and entry.fN == before + 100, tostring(entry.backoffs))
	known.noBackoff, entry.noBackoff = nil, nil
	entry.fS, entry.fSn = GetTime(), 0
	for _ = 1, 31 do ns.NoteAddonFight(entry, true) end
	Check("without noBackoff: let be again", entry.backoff == true)
	entry.backoff, entry.noBackoff, entry.fS, entry.fSn = nil, nil, GetTime(), 0
end

-- Nothing for a row that isn't an addon's.
local plain = CreateFrame("Frame", "FightPlainFrame", UIParent)
plain._alpha = 1
plain.SetAlpha = function(self, alpha) self._alpha = alpha end
plain.GetAlpha = function(self) return self._alpha end
ns.AddFoundFrame(plain, "extra:FightPlainFrame", false, false)
local plainEntry
for _, each in ipairs(ns.managed) do
	if each.frame == plain then plainEntry = each end
end
Check("a frame of no addon row: no key, nothing counted", plainEntry and plainEntry.addonKey == nil and plainEntry.fN == nil)

print(fails == 0 and "all passed" or (fails .. " check(s) failed"))
os.exit(fails == 0 and 0 or 1)
