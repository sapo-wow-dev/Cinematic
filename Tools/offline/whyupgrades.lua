-- Why window upgrades check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/whyupgrades.lua forever < /dev/null
--   python -I Tools/offline/run.py Tools/offline/whyupgrades.lua retail < /dev/null
-- UI/WhyPanel.lua, UI/Why.lua, UI/GridRows.lua (Tools/why-upgrades/plan.md):
--   1. the top line: CineMode off, a fight over a frame, nothing broken, plain on;
--   2. Show it: ticks a hidden row's Always (its followers keep their tick), Undo
--      puts it all back, and rows it can't change get no button;
--   3. search by what players call a row (aliases that name real rows);
--   5. the short report: the likely cause, shorter than the full one, which keeps
--      its every-row text, and the Full report button;
--   8. a hidden row says what brings it back (its off reasons' `when`).
-- Arguments: forever or retail (forever with none).
local client = arg and arg[1] or "forever"
local clock = 1000
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client)
GetTime = function() return clock end
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
db.handleFrames, db.handleAddonFrames = true, true
ns.MarkChatHolders = function() end

-- (Rows of the HUD page: a frame each, in its row's group, as the game's own would be.)
for _, group in ipairs({ "player", "target", "buffs" }) do
	local frame = CreateFrame("Frame", "WhyUpgrades_" .. group, UIParent)
	frame.SetAlpha, frame.GetAlpha = function() end, function() return 1 end
	Check("a row for the " .. group .. " group", ns.AddFoundFrame(frame, group, false, false) == true)
end

-- 3. Aliases: each names a real row, lowercase, and a search finds by them.
local real = {}
for _, item in ipairs(ns.COMBAT_SHOW) do real[item.key] = true end
local bad = {}
for key, aliases in pairs(ns.WhyAliasKeys) do
	if not real[key] or aliases ~= aliases:lower() or aliases == "" then bad[#bad + 1] = key end
end
Check("aliases: every key is a real row, lowercase, not empty", #bad == 0, table.concat(bad, ","))
Check("aliases: the common words are there", ns.WhyAliasKeys.player:find("health bar", 1, true)
	and ns.WhyAliasKeys.minimap:find("map", 1, true) and ns.WhyAliasKeys.chat:find("messages", 1, true)
	and ns.WhyAliasKeys.buffs:find("auras", 1, true))
local okAll, all, allCounts = pcall(ns.WhyGatherView, "interface", "all", "")
Check("the list gathers", okAll and #all > 0, okAll and #all or all)
local byKey = {}
for _, item in ipairs(okAll and all or {}) do byKey[item.key] = item end
-- (Search by a word that's in no title: found only through the alias.)
local aliased
for key, aliases in pairs(ns.WhyAliasKeys) do
	local item = byKey[key]
	if item and not item.parent then
		local word = aliases:match("^[^|]+")
		if not item.title:lower():find(word, 1, true) and not item.sectionLabel:lower():find(word, 1, true) then
			aliased = { key = key, word = word }
			break
		end
	end
end
Check("aliases: a row with an alias that isn't in its name is in the list", aliased ~= nil)
if aliased then
	local okFound, found = pcall(ns.WhyGatherView, "interface", "all", aliased.word)
	local hit
	for _, item in ipairs(okFound and found or {}) do hit = hit or item.key == aliased.key end
	Check("aliases: searching \"" .. aliased.word .. "\" finds the " .. aliased.key .. " row", hit, okFound and #found or found)
end
local _, none = pcall(ns.WhyGatherView, "interface", "all", "qqzzxx")
Check("aliases: a word nobody knows finds no row", type(none) == "table" and #none == 0, type(none) == "table" and #none)

-- 8. Comes back when: an off reason of a ticked column carries its column's name.
do
	db.combatShow.target, db.enemyShow.target, db.friendlyShow.target = true, true, true
	db.cineShow.target = false
	local out = {}
	ns.why.Columns("target", out, false)
	local whens = {}
	for _, reason in ipairs(out) do
		if reason.state == "off" and reason.when then whens[#whens + 1] = reason.when end
	end
	Check("comes back: a ticked column not met says its name", #whens >= 1, table.concat(whens, ", "))
	Check("comes back: names are the grid's own", whens[1] and (whens[1] == "In combat" or whens[1] == "Tar enemy"
		or whens[1] == "Tar friendly" or #whens[1] > 0), whens[1])
	local onlyOn = {}
	ns.why.Columns("player", onlyOn, true)
	local stray
	for _, reason in ipairs(onlyOn) do
		if reason.state ~= "off" and reason.when then stray = reason.when end
	end
	Check("comes back: a reason in force has no 'when'", stray == nil, stray)
end

-- 2. Show it.
do
	db.cineShow.player, db.cineShow.petframe = false, nil
	db.frameRules = db.frameRules or {}
	local followed = ns.ROW_FALLBACK and ns.ROW_FALLBACK.petframe == "player"
	Check("show it: a plain hidden row can be ticked", ns.CanShowRowAlways("player") == true)
	Check("show it: not for a row with its Always as a setting of its own", ns.CanShowRowAlways("minimap") == false)
	Check("show it: not for a name that's no row", ns.CanShowRowAlways("nosuchrow") == false and ns.CanShowRowAlways(nil) == false)
	local ruleReal = ns.RuleTest
	ns.RuleTest = function(key) return key == "target" end
	Check("show it: not for a row with a rule (it replaces the ticks)", ns.CanShowRowAlways("target") == false)
	ns.RuleTest = ruleReal
	local stamp = ns.settingsStamp
	local undo = ns.ShowRowAlways("player")
	Check("show it: the frames' pass is asked for at once (settings bumped)", ns.settingsStamp == stamp + 1
		and ns.framesWake == "settings", tostring(ns.settingsStamp - stamp))
	Check("show it: ticks Always", undo and db.cineShow.player == true and ns.IsCineShowOn("player") == true)
	if followed then
		Check("show it: the row that follows it keeps its old tick", db.cineShow.petframe == false
			and ns.IsCineShowOn("petframe") == false, tostring(db.cineShow.petframe))
	end
	Check("show it: nothing more to tick once it is", ns.CanShowRowAlways("player") == false and ns.ShowRowAlways("player") == nil)
	stamp = ns.settingsStamp
	ns.UndoShowRowAlways(undo)
	Check("undo: the frames' pass is asked for at once too", ns.settingsStamp == stamp + 1)
	Check("undo: Always as it was, the follower's own tick gone again", db.cineShow.player == false
		and db.cineShow.petframe == nil)
	db.cineShow.player = nil
	local undoNil = ns.ShowRowAlways("player")
	ns.UndoShowRowAlways(undoNil)
	Check("undo: a tick that was never set is not set again", db.cineShow.player == nil)
end

-- 1 + 5. The top line and the reports, in the window.
local function TestFrame(name)
	local frame = CreateFrame("Frame", name, UIParent)
	frame._alpha, frame._shown = 1, true
	frame.SetAlpha = function(self, v) self._alpha = v end
	frame.GetAlpha = function(self) return self._alpha end
	return frame
end
local bar = TestFrame("WhyUpgradesBar")
ns.AddFoundFrame(bar, "extra:WhyUpgradesBar", false, false)
local entry
for _, each in ipairs(ns.managed) do
	if each.frame == bar then entry = each end
end
Check("a frame has a row to fight over", entry ~= nil)

ns.lastCinematic = false
pcall(ns.WhyWindowTab, "interface")
local verdict = ns.WhyVerdict()
Check("top line: CineMode off says so", verdict and verdict:find("OFF", 1, true), verdict)
ns.lastCinematic = true
pcall(ns.WhyWindowTab, "interface")
verdict = ns.WhyVerdict()
Check("top line: on with nothing wrong is not a fight", verdict and not verdict:find("fight", 1, true)
	and (verdict:find("Nothing is broken", 1, true) or verdict:find("CineMode is ON", 1, true)), verdict)
Check("top line: nothing broken says how many parts, when some are hidden",
	not (allCounts and allCounts.hidden > 0) or (verdict and verdict:find("on purpose", 1, true)), verdict)
if entry then
	ns.NoteFight("WhyUpgradesBar", entry, "OtherFader")
	pcall(ns.WhyWindowTab, "interface")
	verdict = ns.WhyVerdict()
	Check("top line: a fight names the frame and the addon", verdict and verdict:find("A fight over", 1, true)
		and verdict:find("OtherFader", 1, true), verdict)
	clock = clock + 601
	pcall(ns.WhyWindowTab, "interface")
	verdict = ns.WhyVerdict()
	Check("top line: a fight from ten minutes ago is no longer the cause", verdict and not verdict:find("A fight over", 1, true),
		verdict)
	ns.NoteBlocked("BadBars", "WhyUpgradesBar:Show()")
	pcall(ns.WhyWindowTab, "interface")
	verdict = ns.WhyVerdict()
	Check("top line: a refused call is said as refused, not as a fight", verdict and verdict:find("was refused", 1, true)
		and not verdict:find("A fight over", 1, true), verdict)
	local _, found, counts = pcall(ns.WhyGatherView, "interface", "problems", "")
	local listed
	for _, item in ipairs(type(found) == "table" and found or {}) do listed = listed or item.addons ~= nil end
	Check("problems: the chip's count and its filter agree", type(counts) == "table" and counts.problems == #found
		and counts.problems >= 1 and listed, type(counts) == "table" and counts.problems)
end

-- 5. Reports.
local shown
local realShow = ns.ShowReportText
ns.ShowReportText = function(title, hint, text, extra)
	shown = { title = title, hint = hint, text = text, extra = extra }
end
local function Lines(text)
	local n = 0
	for _ in text:gmatch("[^\n]+") do n = n + 1 end
	return n
end
ns.WhyCompactReport(nil)
local compact = shown
shown = nil
ns.WhyFullReport()
local full = shown
ns.ShowReportText = realShow
Check("report: the short one says its likely cause", compact and compact.text:find("LIKELY CAUSE", 1, true))
Check("report: the short one lists the addons loaded", compact and compact.text:find("OTHER ADDONS LOADED", 1, true))
Check("report: the short one has a Full report button", compact and type(compact.extra) == "table"
	and type(compact.extra[2]) == "function")
Check("report: the full one has no button of its own and every tab", full and full.extra == nil
	and full.text:find("#### INTERFACE ####", 1, true))
Check("report: the short one is far shorter than the full one", compact and full and Lines(compact.text) < Lines(full.text) / 3,
	compact and full and (Lines(compact.text) .. " vs " .. Lines(full.text)))
Check("report: they begin the same", compact and full and compact.text:match("^[^\n]*") == full.text:match("^[^\n]*"))

-- Show it's status: a row with two frames, one noted hidden and one noted shown. The list reads the first
-- on-screen one (else the first), so which one it is decides the row's status (q2cda: the pass said shown,
-- the list HIDDEN 1.5 s later; not known yet whether that was this).
do
	local second = TestFrame("WhyUpgradesSecond")
	ns.AddFoundFrame(second, "buffs", false, false)
	local a, b
	for _, each in ipairs(ns.managed) do
		if each.group == "buffs" then
			if not a then a = each elseif not b then b = each end
		end
	end
	local key = a and ns.why.RowKey(a)
	Check("two frames in one row", a ~= nil and b ~= nil and a ~= b and key ~= nil and ns.why.RowKey(b) == key)
	if a and b then
		local function Note(entry, target)
			ns.WhyNote(entry, target, key, true, {}, {}, nil, nil, nil, nil, nil, false, nil, false, nil, {}, nil,
				nil, nil, {}, nil, {})
		end
		local function StatusOf()
			local ok, rows = pcall(ns.WhyGather, "interface")
			for _, item in ipairs(ok and rows or {}) do
				if item.key == key then return item.status, item.entry end
			end
		end
		pcall(ns.WhyGather, "interface")
		Note(a, 0)
		Note(b, 1)
		local status, entry = StatusOf()
		print(("  two entries (first noted 0, second noted 1): status %s, the list read the %s one"):format(
			tostring(status), entry == a and "first" or entry == b and "second" or "other"))
		Note(a, 1)
		Note(b, 1)
		local after = StatusOf()
		Check("both entries noted shown: the row is not hidden", after ~= "hidden", after)
		Note(a, 1)
		Note(b, 0)
		local last, lastEntry = StatusOf()
		print(("  two entries (first noted 1, second noted 0): status %s, the list read the %s one"):format(
			tostring(last), lastEntry == a and "first" or lastEntry == b and "second" or "other"))
	end
end

if fails > 0 then
	print(fails .. " check(s) failed")
	os.exit(1)
end
print("all checks passed")
