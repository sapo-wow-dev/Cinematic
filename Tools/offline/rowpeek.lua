-- Hover a frames-table row in the settings, its frames come up (UI/RowPeek.lua).
--   python -I Tools/offline/run.py Tools/offline/rowpeek.lua < /dev/null
-- PASS or FAIL per check. 2026-12-16.
-- luacheck: ignore 111 112 113 121 122 142 143
-- (A clock of our own, for the frames pass's part at the end.)
local now, cx = 100, 900
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return now end
	GetCursorPosition = function() return cx, 100 end
	IsMouselooking = function() return false end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return { WorldFrame } end
	GetMouseFocus = function() return WorldFrame end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)

local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(got) .. ")")
end

Check("hooks there", type(ns.PeekRegister) == "function" and type(ns.PeekPoll) == "function", true)
if type(ns.PeekRegister) ~= "function" or type(ns.PeekPoll) ~= "function" then os.exit(1) end

-- A row: a frame whose mouse test we set.
local function MakeRow()
	local row = CreateFrame("Frame", nil, UIParent)
	row.mouse = false
	row.IsMouseOver = function(self) return self.mouse end
	return row
end
local playerRow, targetRow, artRow = MakeRow(), MakeRow(), MakeRow()
_G.PlayerFrame = CreateFrame("Frame", "PlayerFrame", UIParent)
_G.TargetFrame = CreateFrame("Frame", "TargetFrame", UIParent)
_G.TargetFrame:Hide() -- no target

ns.PeekRegister(playerRow, { key = "player", frames = { "PlayerFrame" } }, 100)
ns.PeekRegister(targetRow, { key = "target", frames = { "TargetFrame", "NoSuchFrame" } }, 100)
ns.PeekRegister(artRow, { key = "art" }, 100) -- no frames: not registered

local function State()
	local key, shown = ns.PeekState()
	return key, shown
end

-- (the rows show with their page)
playerRow:Show() targetRow:Show() artRow:Show()
local _, shown = State()
Check("two rows on screen (the one with no frames isn't counted)", shown, 2)
Check("nothing kept up before the mouse", ns.peekFrames, nil)

playerRow.mouse = true
ns.PeekPoll()
Check("player row hovered", (State()), "player")
Check("player frame kept up", ns.peekFrames and ns.peekFrames.PlayerFrame, true)
Check("target frame not kept up yet", ns.peekFrames and ns.peekFrames.TargetFrame, nil)

local table1 = ns.peekFrames
playerRow.mouse, targetRow.mouse = false, true
ns.PeekPoll()
Check("moved to the target row", (State()), "target")
Check("target frame kept up (no target: the ghost outline)", ns.peekFrames and ns.peekFrames.TargetFrame, true)
Check("an unknown frame name is carried, not an error", ns.peekFrames and ns.peekFrames.NoSuchFrame, true)
Check("player frame let go", ns.peekFrames and ns.peekFrames.PlayerFrame, nil)
Check("the same table is reused, no garbage per move", ns.peekFrames == table1, true)

ns.framesWake = nil
ns.PeekPoll() -- still on the target row: nothing changes, no wake
Check("same row again: no frames pass woken", ns.framesWake, nil)

targetRow.mouse = false
ns.PeekPoll()
Check("mouse away: nothing hovered", (State()), nil)
Check("mouse away: nothing kept up", ns.peekFrames, nil)
Check("mouse away: the frames pass woken", ns.framesWake, "row peek")

-- A row listing one thing's variants (the Cast bar's five): an outline for each place
-- they show in, one; none showing, one ghost. (A user shot 2026-12-16: three boxes.)
local function Variant(name, shown, left, unplaced)
	local frame = rawget(_G, name) or CreateFrame("Frame", name, UIParent)
	_G[name] = frame
	frame.GetRect = function() return left, 100, 250, 20 end
	-- (placed: an anchor with a real offset; the game's default, unplaced: 0, 0)
	frame.GetPoint = function() return "TOPLEFT", UIParent, "TOPLEFT", unplaced and 0 or left, unplaced and 0 or 100 end
	if shown then frame:Show() else frame:Hide() end
	return frame
end
local function Outlines()
	local count = 0
	for i = 1, 6 do
		local out = ns.PeekOutline(i)
		if out and out:IsShown() then count = count + 1 end
	end
	return count
end
local castRow = MakeRow()
Variant("CastA", false, 300) Variant("CastB", false, 300) Variant("CastC", false, 500)
Variant("CastD", false, 700) Variant("CastE", false, 900)
ns.PeekRegister(castRow, { key = "castbar", frames = { "CastA", "CastB", "CastC", "CastD", "CastE" } }, 100)
castRow.mouse = true
ns.PeekPoll()
Check("five hidden variants: one ghost outline, not five", Outlines(), 1)
castRow.mouse = false
ns.PeekPoll()
Check("mouse away: no outlines", Outlines(), 0)
Variant("CastB", true, 300) Variant("CastC", true, 300) Variant("CastD", true, 700)
castRow.mouse = true
ns.PeekPoll()
Check("three showing, two at one place: an outline for each place, two", Outlines(), 2)
castRow.mouse = false
ns.PeekPoll()
Check("mouse away again: no outlines", Outlines(), 0)

-- Hidden and never placed (the cast bars' default anchor, run q1010 2026-12-17: the
-- ghost sat in the screen's corner): no ghost at all, and one hung on an unplaced
-- hidden frame is as unplaced.
for _, name in ipairs({ "CastA", "CastB", "CastC", "CastD", "CastE" }) do Variant(name, false, 300, true) end
castRow.mouse = true
ns.PeekPoll()
Check("five hidden, all at the default anchor: no ghost", Outlines(), 0)
Check("one at 0, 0 on the screen is unplaced", ns.PeekUnplaced(_G.CastA), true)
_G.CastB.GetPoint = function() return "BOTTOM", _G.CastA, "TOP", 0, 18 end
Check("hung on an unplaced hidden frame: unplaced too", ns.PeekUnplaced(_G.CastB), true)
Variant("CastC", false, 500)
Check("a real offset: placed", ns.PeekUnplaced(_G.CastC), false)
castRow.mouse = false
ns.PeekPoll()
castRow.mouse = true
ns.PeekPoll()
Check("one hidden frame with a real place among them: its ghost", Outlines(), 1)
castRow.mouse = false
ns.PeekPoll()

playerRow.mouse = true
ns.PeekPoll()
-- (the stand-in's Hide() runs no scripts, the game's does: run each row's OnHide)
for _, row in ipairs({ playerRow, targetRow, artRow, castRow }) do
	row:Hide()
	local onHide = row:GetScript("OnHide")
	if onHide then onHide(row) end
end
local _, stillShown = State()
Check("page closed: no rows on screen", stillShown, 0)
Check("page closed: nothing hovered", (State()), nil)
Check("page closed: nothing kept up", ns.peekFrames, nil)

-- The frames pass itself: a hidden frame comes up at the first pass after the
-- hover, not at the next whole walk (a user shot 2026-12-20: outlines, and the
-- micro menu and bags still hidden), one following another row too.
do
	local db = ns.db
	db.handleFrames, db.mouseover, db.mouseoverHold = true, true, 0
	ns.MarkChatHolders = function() end
	ns.IsChatActive = function() return false end
	ns.EditModeActive = function() return false end
	ns.SpellbookOpen = function() return false end
	wipe(ns.managed)
	local entries = {}
	for i, bar in ipairs({ { "MultiBarBottomLeft", "bottomleft" }, { "MultiBar5", "bar6" } }) do
		local frame = CreateFrame("Frame", nil, UIParent)
		frame.IsVisible = function() return true end
		frame.IsShown = frame.IsVisible
		frame.IsMouseOver = function() return false end
		entries[i] = { frame = frame, name = bar[1], group = "bars", alpha = 1 }
		ns.managed[i] = entries[i]
		ns.KEEP_UP[bar[1]] = nil
		for _, list in ipairs({ "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
			"bgShow", "worldShow", "cityShow", "groupShow", "instanceShow" }) do
			db[list] = db[list] or {}
			db[list].mainbar, db[list][bar[2]] = false, false
		end
	end
	ns.managedVersion = (ns.managedVersion or 0) + 1
	db.hoverGroups = {}
	local function Pass(n, step)
		for _ = 1, n do
			now = now + step
			ns.UpdateFrames(true, 0.2)
		end
	end
	local function Alpha(i) return math.floor(entries[i].alpha * 100 + 0.5) / 100 end
	for _, follow in ipairs({ false, true }) do
		local what = follow and "following row: " or ""
		db.rowFollow = follow and { bar6 = "bottomleft" } or {}
		ns.BumpSettings()
		ns.PeekSet(nil)
		now = now + 300
		Pass(30, 0.2)
		local i = follow and 2 or 1
		Check(what .. "faded before the hover", Alpha(i), 0)
		-- (Passes well inside one whole walk's 2 seconds of the last one.)
		ns.PeekSet({ key = "bar", frames = { entries[i].name } })
		Pass(20, 0.02)
		Check(what .. "up under the hover, before any whole walk is due", Alpha(i), 1)
		ns.PeekSet(nil)
		Pass(20, 0.02)
		Check(what .. "faded again as the mouse leaves", Alpha(i), 0)
	end
end

-- a row may paint itself: its hover callback is called with true on the mouse coming, false on leaving
do
	local log = {}
	local row = CreateFrame("Frame", nil, UIParent)
	row:Show()
	ns.PeekRegisterRefs(row, function() return {} end, "hovercb", function(on) log[#log + 1] = on end)
	local entry = ns.PeekEntryOf(row)
	ns.PeekSet(entry)
	Check("hover callback: true on coming", log[1], true)
	ns.PeekSet(nil)
	Check("hover callback: false on leaving", log[2], false)
	ns.PeekSet(entry)
	ns.PeekSet(entry)
	Check("hover callback: once per coming", #log, 3)
	ns.PeekForget(row)
	Check("hover callback: false when the row is let go", log[4], false)
end

-- A frame that can't be measured ("Can't measure restricted regions", what hangs on a nameplate): no error, and the
-- row's other frames still get their outline (B357).
do
	local function Refuse() error("Can't measure restricted regions") end
	local function Shown(name, x)
		local f = CreateFrame("Frame", name, UIParent)
		f.IsShown = function() return true end
		f.GetRect = function() return x, 10, 100, 50 end
		f.GetPoint = function() return "CENTER", UIParent, "CENTER", x, 10 end
		return f
	end
	local refuses, other = Shown("PeekRefuses", 0), Shown("PeekOther", 300)
	refuses.GetRect, refuses.GetPoint = Refuse, Refuse
	ns.PeekSet(nil)
	local ok, err = pcall(ns.PeekSet, { key = "refuses", frames = { "PeekRefuses", "PeekOther" } })
	Check("a frame refuses: no error" .. (ok and "" or ": " .. tostring(err)), ok, true)
	Check("a frame refuses: the row's other frame is kept up", ns.peekFrames and ns.peekFrames.PeekOther, true)
	local okPlace, has = pcall(ns.PeekHasPlace, refuses)
	Check("a frame refuses: no place for a ghost", okPlace and has == false, true)
	-- (Its rect told, its anchor not.)
	refuses.GetRect = other.GetRect
	okPlace, has = pcall(ns.PeekHasPlace, refuses)
	Check("only its anchor refuses: no place for a ghost", okPlace and has == false, true)
	Check("one that answers has its place", ns.PeekHasPlace(other), true)
	pcall(ns.PeekSet, nil)
end

print(fails == 0 and "ALL PASS" or ("FAILS: " .. fails))
os.exit(fails == 0 and 0 or 1)
