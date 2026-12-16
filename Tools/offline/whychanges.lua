-- Who changes it check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/whychanges.lua < /dev/null
-- UI/WhyChanges.lua: the log beside the Why window names who changes a row's
-- frame, folds a fade into one line, says a fight only when an addon puts
-- back its own value against Cinematic (not one that only follows, nor a
-- call that changes nothing), lists the calls the game refused by frame
-- (a button's under its bar) with no "moved it" beside them, marks the row,
-- keeps to its caps, pauses, clears, and records nothing once shut.
-- Arguments: forever or retail (forever with none).
local client = arg and arg[1] or "forever"
-- (As the game writes them, from run q7d46's log: the file in brackets. Without
-- them here, every change read as Cinematic's in game and passed here: q56a1.)
local HOOK = "[Interface/AddOns/CinematicDev/Checks.lua]:50: in function <Interface/AddOns/CinematicDev/Checks.lua:49>\n"
	.. "[Interface/AddOns/CinematicDev/UI/WhyChanges.lua]:300: in function <Interface/AddOns/CinematicDev/UI/WhyChanges.lua:290>\n"
	.. "[C]: in function 'SetAlpha'\n"
local THEM = HOOK .. "[Interface/AddOns/OtherFader/Fader.lua]:12: in function 'Tick'\n[C]: ?\n"
local GAME = HOOK .. "[Interface/AddOns/Blizzard_UnitFrame/Mainline/UnitFrame.lua]:1000: in function "
	.. "<...ace/AddOns/Blizzard_UnitFrame/Mainline/UnitFrame.lua:998>\n[C]: ?\n"
local OURS = HOOK .. "[Interface/AddOns/CinematicDev/Frames.lua]:440: in function 'SetFrameAlpha'\n" .. THEM
local stack, reads, clock = OURS, 0, 1000

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	debugstack = function() reads = reads + 1 return stack end
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_whyTest") then
			local old = target[method]
			target[method] = function(...)
				old(...)
				fn(...)
			end
		end
	end
end)
GetTime = function() return clock end
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

ns.db.handleFrames, ns.db.handleAddonFrames = true, true
ns.MarkChatHolders = function() end

local function TestFrame(name, parent)
	local frame = CreateFrame("Frame", name, parent or UIParent)
	rawset(frame, "_whyTest", true)
	frame._alpha, frame._shown, frame._scale, frame._parent = 1, true, 1, parent or UIParent
	frame._point = { "CENTER", UIParent, "CENTER", 0, 0 }
	frame.SetAlpha = function(self, v) self._alpha = v end
	frame.GetAlpha = function(self) return self._alpha end
	frame.Show = function(self) self._shown = true end
	frame.Hide = function(self) self._shown = false end
	frame.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
	frame.IsShown = function(self) return self._shown end
	frame.SetScale = function(self, v) self._scale = v end
	frame.GetScale = function(self) return self._scale end
	frame.SetParent = function(self, v) self._parent = v end
	frame.GetParent = function(self) return self._parent end
	frame.SetPoint = function(self, ...) self._point = { ... } end
	frame.GetPoint = function(self) return unpack(self._point) end
	return frame
end
local function Entry(frame, name)
	ns.AddFoundFrame(frame, "extra:" .. name, false, false)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return entry end
	end
end
local function As(who, fn)
	stack = who
	fn()
	stack = OURS
end
local function Text()
	local lines, heading, text = ns.ChangeLog()
	local out = {}
	for i, line in ipairs(lines or {}) do out[i] = line.who .. ": " .. line.text end
	return table.concat(out, " / "), heading, text, lines
end
local function Find(who, kind, refused)
	for _, line in ipairs(ns.ChangeLog() or {}) do
		if line.who == who and line.kind == kind and (line.refused or false) == (refused or false) then return line end
	end
end

-- 1. Whose stack.
Check("who: the addon past our hook's lines", ns.ChangeWhoOf(THEM) == "OtherFader")
Check("who: ours above the addon that set it off", ns.ChangeWhoOf(OURS) ~= "OtherFader")
Check("who: an addon calling the game's code", ns.ChangeWhoOf(GAME
	.. "Interface/AddOns/OtherFader/Fader.lua:12: in function 'Tick'\n") == "OtherFader")
Check("who: no brackets", ns.ChangeWhoOf((THEM:gsub("%[(Interface[^%]]*)%]", "%1"))) == "OtherFader")
Check("who: the game's lines the game's", ns.ChangeWhoOf(GAME) ~= ns.ChangeWhoOf("") and ns.ChangeWhoOf(GAME) ~= ns.ChangeWhoOf(OURS))
Check("who: backslashes", ns.ChangeWhoOf((THEM:gsub("/", "\\"))) == "OtherFader")
Check("who: none is unknown, not the game", ns.ChangeWhoOf("") ~= ns.ChangeWhoOf(GAME))

-- 2. Shut: nothing read; a blocked call counted without the panel.
local bar = TestFrame("WhyTestBar")
TestFrame("WhyTestBarButton1", bar)
local entry = Entry(bar, "WhyTestBar")
Check("the frame has a row", entry ~= nil)
if not entry then os.exit(1) end
local key = ns.why.RowKey(entry)
local item = { key = key, title = "Test bar", entry = entry }
local before = reads
bar:SetAlpha(0.5)
bar:SetAlpha(1)
Check("shut: no stack read", reads == before)
Check("marks: none yet", next(ns.ChangeMarks()) == nil)
for _ = 1, 3 do ns.NoteBlocked("BadBars", "WhyTestBar:SetPointBase()") end
for _ = 1, 24 do ns.NoteBlocked("BadBars", "WhyTestBarButton1:SetShown()") end
ns.NoteBlocked("BadBars", "UNKNOWN()")
ns.NoteBlocked("BadBars", "NoSuchFrameHere:Show()")
ns.NoteBlocked(nil, nil)
Check("marks: the row has 1 addon", ns.ChangeMarks()[key] == 1, ns.ChangeMarks()[key])
ns.NoteBlocked("Cinematic", "WhyTestBar:SetPointBase()")
Check("marks: ours is no other addon", ns.ChangeMarks()[key] == 1)

-- 3. The panel: opened, the refused calls on it already.
Check("opened", ns.ShowChanges(item, true) == true)
do -- Escape (CloseSpecialWindows) closes the log, as it does the Why window
	local listed = false
	for _, name in ipairs(UISpecialFrames or {}) do
		if name == "CinematicWhyChanges" then listed = true end
	end
	Check("Escape: the log is in UISpecialFrames", listed)
end
local line = Find("BadBars", "move", true)
Check("refused: the bar's placing, x3", line and line.count == 3 and line.text:find("placing it refused", 1, true), Text())
line = Find("BadBars", "show", true)
Check("refused: a button's under its bar, one line", line and line.count == 24 and line.text:find("part", 1, true))
local _, heading, says = Text()
Check("verdict: refused, names the addon", heading == "Changes refused by the game" and says:find("BadBars", 1, true), heading)
-- (Its hook runs after the blocked call as if it had worked.)
ns.NoteBlocked("BadBars", "WhyTestBar:SetPointBase()")
As(THEM, function() bar:SetPoint("CENTER", UIParent, "CENTER", 50, 50) end)
Check("refused: no \"moved it\" beside it", Find("OtherFader", "move") == nil, Text())

local _, _, _, panel = ns.ChangeLog()
local function Click(words)
	for _, name in ipairs({ "pause" }) do
		if words == name then panel[name]:GetScript("OnClick")(panel[name]) end
	end
end
-- A second row, with nothing on it.
local other = TestFrame("WhyTestOther")
local otherItem = { key = ns.why.RowKey(Entry(other, "WhyTestOther")), title = "Other", entry = nil }
Check("a row with no frame: not opened", ns.ShowChanges(otherItem, true) == false)
for _, e in ipairs(ns.managed) do if e.frame == other then otherItem.entry = e end end
clock = clock + 5
ns.ShowChanges(otherItem, true)
_, heading = Text()
Check("switched to another row: its own, empty log", #ns.ChangeLog() == 0 and heading == "Nothing has changed it yet", Text())

-- 4. Who, what; calls that change nothing left out.
As(THEM, function() other:SetAlpha(1) other:Show() other:SetScale(1) end)
Check("nothing changed: no line, no stack", #ns.ChangeLog() == 0)
clock = clock + 2
As(THEM, function() other:SetPoint("CENTER", UIParent, "CENTER", 20, 0) end)
As(GAME, function() other:SetScale(0.5) end)
As("", function() other:SetShown(false) end)
Check("an addon moved it", Find("OtherFader", "move") ~= nil, Text())
Check("the game sized it", Find("The game", "size") and Find("The game", "size").text == "sized it to 50%")
Check("unknown hid it, once (SetShown calls Hide)", Find("Unknown", "show") and Find("Unknown", "show").count == 1)
_, heading, says = Text()
Check("verdict: no fight, says who else", heading == "No one is fighting over it" and says:find("OtherFader", 1, true), says)
Check("marks: no fight, no mark", ns.ChangeMarks()[otherItem.key] == nil)

-- 5. A fade of ours: one line.
clock = clock + 2
for i = 9, 0, -1 do
	clock = clock + 0.03
	other:SetAlpha(i / 10)
end
line = Find("Cinematic", "fade")
Check("a fade: one line, its end, no count", line and line.count == 1 and line.text == "faded it to 0%", Text())

-- 6. An addon's own fade with ours over it each step: followed, no fight.
clock = clock + 20
for i = 1, 9 do
	clock = clock + 0.2
	As(THEM, function() other:SetAlpha(i / 10) end)
	other:SetAlpha(0)
end
_, heading = Text()
Check("their fade, ours after each step: no fight", heading ~= "Fighting over it", heading)

-- 7. A fight: they put back the same value against ours.
clock = clock + 20
for _ = 1, 6 do
	clock = clock + 0.2
	As(THEM, function() other:SetAlpha(1) end)
	other:SetAlpha(0)
end
_, heading, says = Text()
Check("a fight: named", heading == "Fighting over it" and says:find("OtherFader", 1, true), heading)
line = Find("OtherFader", "fade")
Check("a fight: their line counts each", line and line.count >= 5, line and line.count)
Check("a fight: the row marked", ns.ChangeMarks()[otherItem.key] == 1)
-- Two addons at it, ours not: no fight of ours to name (a slow one too).
Check("a fight far apart isn't one", (function()
	ns.HideChanges()
	ns.ShowChanges(otherItem, true)
	for _ = 1, 4 do
		clock = clock + 11
		As(THEM, function() other:SetAlpha(1) end)
		other:SetAlpha(0)
	end
	local _, now = Text()
	return now ~= "Fighting over it"
end)())

-- 7b. The same on a frame whose own alpha the game won't tell (once faded by
-- your health: every read of it secret), and one a hook of ours puts back at
-- once: its alpha is never seen changed. (q56a1: PlayerFrame.)
ns.HideChanges()
local mute = TestFrame("WhyTestMute")
local SECRET = {}
issecretvalue = function(value) return value == SECRET end -- luacheck: ignore 121
mute.GetAlpha = function() return SECRET end
local muteItem = { key = ns.why.RowKey(Entry(mute, "WhyTestMute")), title = "Mute" }
for _, e in ipairs(ns.managed) do if e.frame == mute then muteItem.entry = e end end
clock = clock + 5
ns.ShowChanges(muteItem, true)
for _ = 1, 6 do
	clock = clock + 0.2
	As(THEM, function() mute:SetAlpha(1) end)
	mute:SetAlpha(0)
	mute:SetAlpha(SECRET)
end
_, heading, says = Text()
Check("a fight over a frame that reads secret: named", heading == "Fighting over it" and says:find("OtherFader", 1, true), Text())
before = reads
for _ = 1, 50 do mute:SetAlpha(SECRET) end
Check("one secret after another: no stack each", reads == before, reads - before)
ns.HideChanges()
ns.ShowChanges(otherItem, true)

-- 8. Too many: the stacks capped, the rest counted, the lines capped.
clock = clock + 5
before = reads
for i = 1, 200 do other:SetAlpha((i % 2) * 0.5 + 0.1) end
Check("stacks: 40 a second at most", reads - before == 40, reads - before)
local _, _, _, _, w = ns.ChangeLog()
Check("the rest counted", w.skipped == 160, w.skipped)
for i = 1, 100 do
	clock = clock + 2
	other:SetAlpha(i % 2)
end
Check("lines: 60 at most", #w.lines == 60, #w.lines)
for i = 1, 400 do
	CreateFrame("Frame", "WhyCap" .. i, UIParent)
	ns.NoteBlocked("Capped", "WhyCap" .. i .. ":Show()")
end
Check("blocked calls past the cap: no error, none of them on this row", Find("Capped", "show", true) == nil)

-- 9. Pause, resume, shut.
Click("pause")
local count = #w.lines
before = reads
clock = clock + 2
As(THEM, function() other:SetAlpha(0.3) end)
Check("paused: nothing read", reads == before and #w.lines == count)
Click("pause")
As(THEM, function() other:SetAlpha(0.3) end)
Check("resumed: what's there already isn't a change", reads == before)
panel:Hide()
if panel:GetScript("OnHide") then panel:GetScript("OnHide")(panel) end
before = reads
other:SetAlpha(0.9)
Check("shut: nothing recorded", ns.ChangeLog() == nil and reads == before)

-- 10. The Why window itself still fills with the panel's parts in it.
local okWindow, why = pcall(ns.WhyWindowTab, "interface", key)
Check("the Why window opens at the row", okWindow, why)
local okFor, whyFor = pcall(ns.WhyChangesFor, entry)
Check("Inspect's button: the window and the log", okFor and ns.ChangeLog() ~= nil, whyFor)
local okGather, found, counts = pcall(ns.WhyGatherView, "interface", "addons")
local listed
for _, each in ipairs(okGather and found or {}) do listed = listed or each.key == key and each end
Check("the Addons filter lists the marked row", listed and listed.addons == 1, okGather and counts and counts.addons or found)

print(fails == 0 and "all checks passed" or (fails .. " check(s) failed"))
os.exit(fails == 0 and 0 or 1)
