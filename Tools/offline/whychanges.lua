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
-- (Recent's lines for a refused call: the first, the 10th, 100th, 1000th; no stack read.)
do
	local loud = TestFrame("WhyTestLoud")
	local moments, real = {}, ns.WhyMoment
	ns.WhyMoment = function(kind, momentKey, title, _, status, text)
		moments[#moments + 1] = { kind = kind, key = momentKey, title = title, status = status, text = text }
	end
	local readsBefore = reads
	for _ = 1, 1000 do ns.NoteBlocked("LoudAddon", "WhyTestLoud:Show()") end
	ns.WhyMoment = real
	Check("recent: a refused call noted at 1, 10, 100 and 1000, no stack read", #moments == 4 and reads == readsBefore, #moments)
	Check("recent: it says who, what and how many", moments[4] and moments[4].kind == "fight" and moments[4].status == "off"
		and moments[4].text:find("LoudAddon", 1, true) and moments[4].text:find("1000", 1, true), moments[4] and moments[4].text)
	Check("recent: one key per addon and frame", moments[1] and moments[1].key == "refused:LoudAddon:WhyTestLoud" and moments[1].title == "WhyTestLoud")
	rawset(loud, "_done", true)
end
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
Check("verdict: refused, names the addon", heading == "28 changes refused" and says:find("BadBars", 1, true), heading)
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
Check("switched to another row: its own, empty log", #ns.ChangeLog() == 0 and heading == "Nothing yet", Text())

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
Check("verdict: no fight, says who else", heading == "No fights" and says:find("OtherFader", 1, true), says)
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
Check("their fade, ours after each step: no fight", heading == "No fights", heading)

-- 7. A fight: they put back the same value against ours.
clock = clock + 20
for _ = 1, 6 do
	clock = clock + 0.2
	As(THEM, function() other:SetAlpha(1) end)
	other:SetAlpha(0)
end
_, heading, says = Text()
Check("a fight: named", heading == "OtherFader fights over it" and says:find("OtherFader", 1, true), heading)
ns.RedrawChanges()
Check("a fight: its line in the red box, Cinematic's under it", panel.badBox:IsShown() and panel.box:IsShown()
	and panel.rows[1].line.who == "OtherFader" and panel.box.from >= panel.badBox.to, tostring(panel.rows[1].line.who))
line = Find("OtherFader", "fade")
Check("a fight: their line counts each", line and line.count >= 5, line and line.count)
Check("a fight: the row marked", ns.ChangeMarks()[otherItem.key] == 1)
-- Undone slower than once a second (retail, q1b10: 9 lines in 5 s): still one line each, counted.
ns.HideChanges()
ns.ShowChanges(otherItem, true)
clock = clock + 20
for _ = 1, 8 do
	clock = clock + 0.6
	As(THEM, function() other:SetAlpha(1) end)
	clock = clock + 0.7
	other:SetAlpha(0)
end
do
	local slowLines = ns.ChangeLog()
	Check("a slow fight: a line each once it's a fight, not one a second", #slowLines <= 4 and slowLines[1].count + slowLines[2].count >= 12,
		#slowLines .. " lines")
end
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
	return now == "No fights"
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
Check("a fight over a frame that reads secret: named", heading == "OtherFader fights over it" and says:find("OtherFader", 1, true), Text())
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

-- 11. The frame log: every row's frame at once, its frame named on each line,
-- one shared stack budget, moves only when asked for, fights and refused calls
-- counted across all of them.
ns.HideChanges()
if panel:GetScript("OnHide") then panel:GetScript("OnHide")(panel) end
local second = TestFrame("WhyTestSecond")
Entry(second, "WhyTestSecond")
Check("the frame log: opens with no row", ns.ShowChanges(nil, true, true) == true)
local _, _, _, panelAll, all = ns.ChangeLog()
Check("the frame log: recording the frames of the rows", all and all.all and all.nframes >= 3 and all.nframes <= 300,
	all and all.nframes)
Check("the frame log: our frames among them", all.frames[bar] and all.frames[other] and all.frames[second])
panelAll.clear:GetScript("OnClick")(panelAll.clear) -- (the refused calls so far are from earlier in this check)
clock = clock + 5
before = reads
As(THEM, function() second:SetPoint("CENTER", UIParent, "CENTER", 90, 90) end)
Check("the frame log: a move isn't read till asked for", reads == before and #ns.ChangeLog() == 0, reads - before)
As(THEM, function() other:SetAlpha(0.2) end)
As(GAME, function() second:SetShown(false) end)
local lines = ns.ChangeLog()
local byFrame = {}
for _, each in ipairs(lines) do byFrame[each.frame or "?"] = each end
local seen = 0
for _ in pairs(byFrame) do seen = seen + 1 end
Check("the frame log: two frames, each line says whose frame", #lines == 2 and seen == 2 and not byFrame["?"], Text())
local _, headingAll, saysAll = ns.ChangeLog()
Check("the frame log: verdict says how many frames changed", headingAll == "No fights"
	and saysAll:find("2 frames changed", 1, true) and saysAll:find("OtherFader", 1, true), saysAll)
-- Filter: shut at first; open, its three lines; a line opens to its choices, one picked shuts it again.
ns.RedrawChanges() -- (the panel does this four times a second)
local function Press(button) button:GetScript("OnClick")(button) end
local function PickOf(words)
	for _, pick in ipairs(panelAll.picks) do
		if pick:IsShown() and pick.id == words then return pick end
	end
end
local function Picks()
	local names = {}
	for _, pick in ipairs(panelAll.picks) do
		if pick:IsShown() then names[#names + 1] = pick.id end
	end
	return table.concat(names, ",")
end
local function RowsUp()
	local n = 0
	for _, row in ipairs(panelAll.rows) do n = n + (row:IsShown() and 1 or 0) end
	return n
end
Check("filter: shut as it opens", Picks() == "" and not panelAll.filterBox:IsShown(), Picks())
Press(panelAll.filter)
Check("filter: its three lines", Picks() == "Changed by,Change,Record moves", Picks())
Check("filter: the list goes under it", panelAll.rows[1].top >= panelAll.filterBox.to, panelAll.rows[1].top)
Press(PickOf("Change"))
Check("filter: a line opens to what's in the log", Picks() == "Changed by,Change,Any,Fades,Shows and hides,Record moves", Picks())
Press(PickOf("Changed by"))
Check("filter: one line's choices at a time", PickOf("Anyone") and PickOf("OtherFader") and PickOf("The game")
	and not PickOf("Fades"), Picks())
Press(PickOf("OtherFader"))
Check("filter: one picked: only its lines, the choices shut", RowsUp() == 1 and panelAll.rows[1].line.who == "OtherFader"
	and Picks() == "Changed by,Change,Record moves", Picks() .. " " .. RowsUp())
Check("filter: it says what's picked", tostring(panelAll.filter.said):find("OtherFader", 1, true), panelAll.filter.said)
Press(PickOf("Changed by"))
Press(PickOf("Anyone"))
Check("filter: Anyone: all of them again", RowsUp() == 2, RowsUp())
-- A fight on one of them, and refused calls on another.
clock = clock + 20
for _ = 1, 6 do
	clock = clock + 0.2
	As(THEM, function() other:SetAlpha(1) end)
	other:SetAlpha(0)
end
local fightsHeading
_, fightsHeading, saysAll = ns.ChangeLog()
Check("the frame log: a fight on one frame, its name in the verdict", fightsHeading == "OtherFader fights over 1 frame"
	and saysAll:find(", put back %d+ times$") ~= nil, fightsHeading .. " / " .. tostring(saysAll))
Check("the frame log: the fight marks its row", ns.ChangeMarks()[ns.why.RowKey(Entry(other, "WhyTestOther"))] == 1)
for _ = 1, 3 do ns.NoteBlocked("BadBars", "WhyTestBar:SetPointBase()") end
_, fightsHeading, saysAll = ns.ChangeLog()
Check("the frame log: refused calls counted beside the fight", fightsHeading == "OtherFader fights over 1 frame"
	and saysAll:find("%d+ changes refused") ~= nil, saysAll)
local refusedFrame
for _, each in ipairs(ns.ChangeLog()) do
	if each.refused then refusedFrame = refusedFrame or each.frame end
end
Check("the frame log: a refused line names its frame too", type(refusedFrame) == "string" and refusedFrame ~= "", refusedFrame)
Press(panelAll.showProblems)
local problemRows = RowsUp()
Check("the frame log: Problems leaves the fight's and the refused lines, not the game's hide", problemRows >= 2
	and problemRows < #ns.ChangeLog(), problemRows .. " of " .. #ns.ChangeLog())
Press(panelAll.showAll)
Check("the frame log: All: every line again", RowsUp() == #ns.ChangeLog(), RowsUp())
-- Moves on: hooked now, read from now on.
Press(PickOf("Record moves"))
clock = clock + 3
As(THEM, function() second:SetPoint("CENTER", UIParent, "CENTER", 10, 10) end)
Check("the frame log: moves, once asked for", Find("OtherFader", "move") ~= nil, Text())
-- One stack budget for all the frames: 40 a second in all.
clock = clock + 5
before = reads
for i = 1, 100 do
	other:SetAlpha((i % 2) * 0.4 + 0.1)
	second:SetAlpha((i % 2) * 0.4 + 0.2)
end
Check("the frame log: 40 stacks a second across every frame", reads - before == 40, reads - before)
-- Pause, clear, copy.
Check("the frame log: lines kept to 200 at most", #all.lines <= 200, #all.lines)
ns.ShowChanges(otherItem, true)
local _, _, _, _, now = ns.ChangeLog()
Check("the frame log: to one row's own log, its name in the title, the filter shut", now and not now.all and now.key ~= "*"
	and panelAll.title:GetText() == "Log: Other" and Picks() == "", panelAll.title:GetText())
ns.ShowChanges(nil, true, true)
local _, _, _, _, again = ns.ChangeLog()
Check("the frame log: all frames again, a fresh log", again and again.all and #again.lines == 0)

-- 12. Recent's fight lines: from login, with no panel and no hook of ours.
ns.HideChanges()
if panel:GetScript("OnHide") then panel:GetScript("OnHide")(panel) end
local moments = {}
local realMoment = ns.WhyMoment
ns.WhyMoment = function(kind, momentKey, title, outcome, status, text, page)
	moments[#moments + 1] = { kind = kind, key = momentKey, title = title, outcome = outcome, status = status, text = text,
		page = page }
end
moments = {}
ns.NoteFight("WhyTestBar", entry)
ns.NoteFight("WhyTestBar", nil, "OtherFader")
ns.NoteFight("WhyTestBar", nil, false)
Check("recent: a fight found, named, and not named: one key, three texts", #moments == 3 and moments[1].key == "fight:WhyTestBar"
	and moments[2].key == moments[1].key and moments[2].text:find("OtherFader", 1, true)
	and moments[3].text:find("no addon is named", 1, true) and moments[1].title == moments[2].title, #moments)
Check("recent: kind fight, so the Frame fights chip finds it", moments[1].kind == "fight" and moments[1].outcome == "Fighting")
ns.WhyMoment = realMoment
local okRows, rows = pcall(ns.WhyGatherView, "recent", "fight")
Check("recent: the tab lists them under the Frame fights chip", okRows, rows)

-- 13. The fold: Cinematic's own fades of many frames in a moment are one line,
-- with no stack read for them; an addon's fade among them isn't folded and is
-- still named; a fight is still found; the line opens to the frames' names, each
-- opening that frame's own log; Copy log has them.
ns.HideChanges()
if panel:GetScript("OnHide") then panel:GetScript("OnHide")(panel) end
local folded, entries = {}, {}
for i = 1, 168 do
	folded[i] = TestFrame("WhyFold" .. i)
	entries[i] = Entry(folded[i], "WhyFold" .. i)
end
local function Ours(i, alpha)
	local e = entries[i]
	e.applied, e.settingAlpha = alpha, true -- (Frames.lua's ApplyAlpha: applied, then the write)
	folded[i]:SetAlpha(alpha)
	e.settingAlpha = nil
end
ns.ShowChanges(nil, true, true)
local _, _, _, foldPanel, foldW = ns.ChangeLog()
foldPanel.clear:GetScript("OnClick")(foldPanel.clear)
Check("fold: every frame recorded", foldW.nframes >= 168 and foldW.nframes <= 300, foldW.nframes)
clock = clock + 10
before = reads
for i = 1, 168 do
	clock = clock + 0.004
	Ours(i, 0)
end
Check("fold: ours, 168 frames in a second: no stack read", reads == before, reads - before)
lines = ns.ChangeLog()
Check("fold: one line for all of them", #lines == 1 and lines[1].group == 168 and lines[1].who == "Cinematic"
	and lines[1].text == "faded them to 0%", #lines .. " " .. tostring(lines[1] and lines[1].text))
Check("fold: no change skipped as too fast", foldW.skipped == 0, foldW.skipped)
-- An addon's fade among ours: its own line, named, with a stack read; a fight found.
clock = clock + 0.1
before = reads
for _ = 1, 4 do
	clock = clock + 0.2
	As(THEM, function() folded[100]:SetAlpha(1) end)
	Ours(100, 0)
end
lines = ns.ChangeLog()
local theirs, groupLine
for _, each in ipairs(lines) do
	if each.who == "OtherFader" then theirs = each end
	if each.group then groupLine = each end
end
Check("fold: an addon's fade isn't folded, and is named", theirs and theirs.frame and theirs.frame ~= "" and theirs.text:find("100%%"),
	theirs and theirs.text)
Check("fold: only its own stacks were read", reads - before == 4, reads - before)
Check("fold: the fold is still there, one line", groupLine and groupLine.group == 168)
_, headingAll, saysAll = ns.ChangeLog()
Check("fold: each time they put it back counted, ours being in the fold", theirs and theirs.count == 4
	and saysAll:find("put back 3 times", 1, true), tostring(theirs and theirs.count) .. " / " .. tostring(saysAll))
Check("fold: the fight is still found", headingAll == "OtherFader fights over 1 frame",
	headingAll .. " / " .. tostring(saysAll))
Check("fold: 168 frames changed counted once each", foldW.changed == 168, foldW.changed)
Check("fold: one context for it (its first), not 168", groupLine and groupLine.start and groupLine.start.fight ~= nil
	and groupLine.finish == nil and groupLine.context and groupLine.burst == nil, groupLine and groupLine.context)
-- Ours by the write's own words only: an addon's hook inside our call sets another value.
clock = clock + 5
before = reads
entries[3].applied, entries[3].settingAlpha = 0, true
As(THEM, function() folded[3]:SetAlpha(1) end)
entries[3].settingAlpha = nil
Check("fold: another value inside our write isn't ours", reads - before == 1, reads - before)
-- Opening it.
ns.RedrawChanges()
local function Shown()
	local out = {}
	for _, row in ipairs(foldPanel.rows) do
		if row:IsShown() then out[#out + 1] = row end
	end
	return out
end
local closedRows = #Shown()
local groupRow
for _, row in ipairs(Shown()) do
	if row.line and row.line.group then groupRow = row end
end
Check("fold: its row is clickable", groupRow ~= nil)
-- (A pool with no spare rows, as the game's first fill has: dropped, they're made again as needed.)
for i = #foldPanel.rows, closedRows + 1, -1 do
	foldPanel.rows[i]:Hide()
	foldPanel.rows[i] = nil
end
-- Opened, its names are read a few a frame (not all on the click).
local function FoldLine()
	for _, each in ipairs(ns.ChangeLog()) do
		if each.group then return each end
	end
end
local function Ticks(most)
	local n = 0
	while ns.FillChanges() and n < most do n = n + 1 end
	return n
end
groupRow:GetScript("OnClick")(groupRow)
Check("fold: opened: none of its names read on the click", #Shown() == closedRows and FoldLine().open and FoldLine().filled == 0,
	#Shown() - closedRows)
ns.FillChanges()
local firstFrame = #Shown() - closedRows
Check("fold: a frame reads a few names at most (6)", firstFrame >= 1 and firstFrame <= 6, firstFrame)
for _ = 1, 2 do ns.FillChanges() end
local midFill = FoldLine().filled
Check("fold: three frames in, a few more names, the rest not yet", midFill >= 3 and midFill <= 18 and #Shown() == closedRows + midFill,
	midFill)
-- Shut mid-fill: it stops cleanly, what was read stays.
groupRow:GetScript("OnClick")(groupRow)
Ticks(10)
Check("fold: shut mid-fill: the fill stops, none read after", FoldLine().filled == midFill and not FoldLine().open
	and #Shown() == closedRows, FoldLine().filled .. " vs " .. midFill)
Check("fold: and nothing waits to be read", ns.FillChanges() == false)
-- Opened again: the names read are there at once, the fill goes on from them.
groupRow:GetScript("OnClick")(groupRow)
Check("fold: opened again: the names read are still there", #Shown() == closedRows + midFill, #Shown() - closedRows)
-- (The list's row pool grows a few rows a frame at most, as the fill goes: the first frames
-- of the first fill cost most in game, q6a74's worst 1.60 ms.)
local ticks, mostNew, pool = 0, 0, #foldPanel.rows
ns.profileFill = true
local plainTrace = FoldLine().fillTrace
while ns.FillChanges() and ticks < 300 do
	ticks = ticks + 1
	mostNew = math.max(mostNew, #foldPanel.rows - pool)
	pool = #foldPanel.rows
end
ns.profileFill = nil
Check("fold: the row pool grew 3 rows a frame at most", mostNew <= 3, mostNew)
-- Only the new rows drawn, after the first full draw: almost every frame of the fill.
Check("fold: the fill drew only new rows (a fast frame for nearly all)", (FoldLine().fillFast or 0) >= ticks - 3, FoldLine().fillFast)
local trace = FoldLine().fillTrace
Check("fold: the dev trace: nothing kept unasked, a line a frame asked", plainTrace == nil and trace and #trace == ticks
	and trace[1].read and trace[1].draw and trace[1].pool and trace[1].upto
	and (trace[1].how == "fast" or (trace[1].how == "full" and trace[1].why)), trace and #trace)
local openRows = Shown()
Check("fold: opened, a row for each frame", #openRows == closedRows + 168, #openRows - closedRows)
Check("fold: the fill ended, in several frames, not one", ticks >= 20 and ticks <= 60, ticks)
local seenState, twice = {}, false
for _, row in ipairs(openRows) do
	if row.state then
		twice = twice or seenState[row.state] == true
		seenState[row.state] = true
	end
end
Check("fold: no name twice", not twice)
local filledLine = FoldLine()
Check("fold: the fill's frames and its worst are kept", filledLine.fillFrames and filledLine.fillFrames >= 20
	and filledLine.fillWorst ~= nil, tostring(filledLine.fillFrames))
local at, laid = 0, true
for _, row in ipairs(openRows) do
	if row.top == foldPanel.box.from then at = foldPanel.box.from end -- (the red box over it, and the gap between)
	laid = laid and row.top == at
	at = at + row.height
end
Check("fold: the rows one under the other, none over another", laid, at)
Check("fold: the box goes on to its last name", foldPanel.box.to == at, tostring(foldPanel.box.to) .. " vs " .. at)
local nameRow
for _, row in ipairs(openRows) do
	if row.state == entries[7] and false then nameRow = row end
	if row.state and row.state.entry == entries[7] then nameRow = row end
end
Check("fold: a name per frame, each clickable", nameRow ~= nil)
-- Rows after the fold ("CineMode on" is one whenever the switch made it: qad31, every frame drawn in full, 2.56 ms):
-- still only the new names drawn, what follows moved down under them.
do
	local group = groupRow.line
	group.open = false
	ns.RedrawChanges()
	table.insert(foldW.lines, 1, { event = true, kind = "event", text = "CineMode on", count = 1, at = 0, clock = 0, seq = 0 })
	group.fillAt, group.fillFast, group.fillFrames = 1, 0, 0
	local click
	for _, row in ipairs(Shown()) do if row.line == group then click = row end end
	click:GetScript("OnClick")(click)
	local n = Ticks(300)
	Check("fold with a row after it: the quick way too", group.fillFast >= n - 3, group.fillFast .. " of " .. n)
	local rows, down, ok, names = Shown(), 0, true, 0
	for _, row in ipairs(rows) do
		if row.top == foldPanel.box.from then down = foldPanel.box.from end
		ok = ok and row.top == down
		down = down + row.height
		if row.state then names = names + 1 end
	end
	Check("fold with a row after it: 168 names, in order, none over another", ok and names == 168, names)
	Check("fold with a row after it: it's last, under the names, in the box", rows[#rows].line and rows[#rows].line.event
		and foldPanel.box.to == down, tostring(foldPanel.box.to) .. " vs " .. down)
	local tops = {}
	for i, row in ipairs(rows) do tops[i] = row.top end
	ns.RedrawChanges()
	local same = #Shown() == #tops
	for i, row in ipairs(Shown()) do same = same and row.top == tops[i] end
	Check("fold with a row after it: drawn whole, the same", same)
	table.remove(foldW.lines, 1)
	ns.RedrawChanges()
	for _, row in ipairs(Shown()) do if row.line == group then groupRow = row end end
end
-- No frame listed by its id in the code (qad31's list had "questtimer").
do
	local raw
	for _, each in ipairs(ns.managed) do
		local ok, title = pcall(ns.why.Explain, each)
		if ok and title == each.group and not tostring(title):find("[%u ]") then raw = title end
	end
	Check("names: no frame by its id", raw == nil and ns.why.Explain({ group = "questtimer", frame = folded[1] }) == "Quest timer", raw)
end
-- A frame that goes by your health: our fade, then the game's secret value for it, inside our call or just after it.
do
	local was, lines0 = reads, #foldW.lines
	clock = clock + 5
	for step = 1, 60 do
		clock = clock + 0.016
		Ours(5, 1 - step / 60)
		entries[5].ease = {}
		folded[5]:SetAlpha(SECRET)
	end
	local line = foldW.lines[#foldW.lines]
	Check("health frame: 60 steps of our fade read no stack, none too fast", reads == was and foldW.skipped == 0,
		(reads - was) .. ", " .. foldW.skipped)
	Check("health frame: one line, once, no value said", #foldW.lines == lines0 + 1 and line.count == 1 and line.value == nil,
		#foldW.lines - lines0 .. ", " .. tostring(line.count))
	-- Faded, and drawn again as it is each pass: nothing changed, nothing to redraw (q3e99).
	local writes = line.writes
	for _ = 1, 30 do
		clock = clock + 0.05
		Ours(5, 0)
		folded[5]:SetAlpha(SECRET)
	end
	Check("health frame: drawn again at the same value: no change", line.writes == writes and #foldW.lines == lines0 + 1
		and reads == was, line.writes - writes)
	-- An addon in between is still seen, and our putting it back.
	for _ = 1, 4 do
		clock = clock + 0.2
		As(THEM, function() folded[5]:SetAlpha(1) end)
		Ours(5, 0)
		folded[5]:SetAlpha(SECRET)
	end
	local _, fightHead = ns.ChangeLog()
	Check("health frame: an addon fighting over it is still found", reads == was + 4 and fightHead:find("OtherFader", 1, true)
		and foldW.fightTitle ~= nil, fightHead)
	while #foldW.lines > lines0 + 1 do table.remove(foldW.lines) end
	clock = clock + 5
	was = reads
	folded[5]:SetAlpha(0.3)
	clock = clock + 0.5
	folded[5]:SetAlpha(SECRET)
	Check("health frame: a secret value on its own is looked up as before", reads == was + 2, reads - was)
	entries[5].ease = nil
	while #foldW.lines > lines0 do table.remove(foldW.lines) end
	ns.RedrawChanges()
end
-- Copy log: the line, then the names.
local copied
local drawnAt -- (the stand-in frames don't keep an alpha)
rawset(foldPanel, "SetAlpha", function(_, alpha) drawnAt = alpha end)
foldPanel.copy:GetScript("OnClick")(foldPanel.copy)
copied = _G.CinematicWhyReport.text
Check("fold: Copy log opens the report over the log, nothing to pick in it", _G.CinematicWhyReport:IsShown() and foldPanel:IsShown()
	and not _G.CinematicWhyReport.showFull:IsShown())
Check("report: the log under it isn't drawn", drawnAt == 0, drawnAt)
ns.HideWhyReport()
if _G.CinematicWhyReport:GetScript("OnHide") then _G.CinematicWhyReport:GetScript("OnHide")(_G.CinematicWhyReport) end
Check("report: shut, the log is drawn again", drawnAt == 1, drawnAt)
rawset(foldPanel, "SetAlpha", nil)
local _, nameCount = (copied or ""):gsub("\n    [^\n]+", "")
Check("fold: Copy log has the line with its count, then the names", copied and copied:find("168 frames, Cinematic: faded them to 0%", 1, true)
	and nameCount == 168, nameCount)
-- Shut by a click on its line again, and opened once more.
groupRow:GetScript("OnClick")(groupRow)
local shutRows = #Shown()
Check("fold: clicked again, shut: its names gone", shutRows == closedRows, shutRows .. " vs " .. closedRows)
groupRow:GetScript("OnClick")(groupRow)
Check("fold: and opened once more", #Shown() == closedRows + 168)
-- A newer line comes above the fold: its row is another row now. A row kept from before
-- (the in-game step did, q45c4/q5de6: "a second click doesn't shut it") is some other line's.
clock = clock + 3
As(THEM, function() other:SetAlpha(0.77) end)
ns.RedrawChanges()
local freshRow
for _, row in ipairs(Shown()) do
	if row.line and row.line.group then freshRow = row end
end
Check("fold: a newer line above it moves the fold's row", freshRow ~= nil and freshRow ~= groupRow and groupRow.line ~= nil
	and not groupRow.line.group)
freshRow:GetScript("OnClick")(freshRow)
Check("fold: the row found again shuts it", not FoldLine().open and #Shown() == closedRows + 1, #Shown())
freshRow:GetScript("OnClick")(freshRow)
Ticks(200)
nameRow = nil
for _, row in ipairs(Shown()) do
	if row.state and row.state.entry == entries[7] then nameRow = row end
end
Check("fold: opened again with its names", nameRow ~= nil)
-- A name opens that frame's own log.
nameRow:GetScript("OnClick")(nameRow)
local _, _, _, _, one = ns.ChangeLog()
Check("fold: a name opens that frame's own log", one and not one.all and one.frames[folded[7]] ~= nil)
-- Shut again, by the same row object (as the in-game step clicks it).
ns.ShowChanges(nil, true, true)
foldPanel.clear:GetScript("OnClick")(foldPanel.clear)
clock = clock + 10
for i = 1, 9 do
	clock = clock + 0.01
	Ours(i, 0.3)
end
lines = ns.ChangeLog()
local groups = 0
for _, each in ipairs(lines) do groups = groups + (each.group and 1 or 0) end
Check("fold: 9 frames are 9 lines, none folded", #lines == 9 and groups == 0, #lines)
clock = clock + 10
for i = 1, 12 do
	clock = clock + 2
	Ours(i, 0.6)
end
lines = ns.ChangeLog()
groups = 0
for _, each in ipairs(lines) do groups = groups + (each.group and 1 or 0) end
Check("fold: 12 frames two seconds apart are not a burst", groups == 0 and #lines == 21, #lines)
ns.RedrawChanges()
ns.HideChanges()

-- 14. Context on each line: the fight flag, the Calm Timer, our entry's fade, and the burst's
-- timing (writes, bursts, the longest gap, whether the last write was secret). Read when a line
-- is made or takes a write, never with the panel shut.
if panel:GetScript("OnHide") then panel:GetScript("OnHide")(panel) end
local inFight, calmCause, calmAgo = false, "fight", 3
local calmCalls = 0
InCombatLockdown = function() return inFight end -- luacheck: ignore 121
local realCalm, realIn = ns.AfterFightCause, InCombatLockdown
ns.AfterFightCause = function() calmCalls = calmCalls + 1 return calmCause, calmAgo end
local c1, c2, c3 = TestFrame("WhyCtx1"), TestFrame("WhyCtx2"), TestFrame("WhyCtx3")
local e1, e2, e3 = Entry(c1, "WhyCtx1"), Entry(c2, "WhyCtx2"), Entry(c3, "WhyCtx3")
e1.alpha, e1.fadeTarget = 1, 1
ns.ShowChanges(nil, true, true)
local _, _, _, ctxPanel, ctxW = ns.ChangeLog()
ctxPanel.clear:GetScript("OnClick")(ctxPanel.clear)
local function LineOf(frame)
	local _, _, _, _, cw = ns.ChangeLog()
	local state = cw and cw.frames[frame]
	for _, each in ipairs(ns.ChangeLog()) do
		if state and each.frame == state.title and not each.refused then return each end
	end
end
local function CopyText()
	return ns.WhyCopyText()
end
-- A merged fade: its first write's state and its last, and how many writes.
clock = clock + 100
calmCalls = 0
c1:SetAlpha(0.9)
clock = clock + 0.1
-- (A fight flipping would start a new line now: section 15. The other fields flip here.)
calmAgo = 4
e1.alpha, e1.fadeTarget, e1.curveDrawn, e1.ease = 0.2, 0, true, { n = 1 }
c1:SetAlpha(0.2)
line = LineOf(c1)
Check("context: a merged fade keeps the state of its first write and of its last", line and line.writes == 2 and line.start
	and line.finish and line.start.fight == false and line.finish.fight == false and line.start.ago == 3
	and line.finish.ago == 4 and line.start.fade == 1 and line.finish.fade == 0.2 and line.start.curve == false
	and line.finish.curve == true and line.finish.ease == 1, line and line.context)
Check("context: read per line or merge, not more (two writes: the event look and the line each)", calmCalls == 4, calmCalls)
Check("context: the text says start -> end", line and line.context:find("fight no", 1, true)
	and line.context:find("calm fight 3 s -> fight 4 s", 1, true) and line.context:find("fade 1.00 -> 0.20", 1, true)
	and line.context:find("curve no -> yes", 1, true), line and line.context)
Check("context: one burst, its length and last write plain", line and line.bursts == 1 and line.burst:find("2 writes over 0.10 s", 1, true)
	and line.burst:find("last write plain", 1, true), line and line.burst)
-- A dip: write, half a second, write: two bursts, the gap kept.
inFight, calmCause, calmAgo = false, nil, nil
e2.alpha = 0
clock = clock + 5
c2:SetAlpha(0)
clock = clock + 0.05
c2:SetAlpha(0.1)
clock = clock + 0.5
e2.alpha = 1
c2:SetAlpha(1)
line = LineOf(c2)
Check("context: a dip (write, 0.5 s, write) is two bursts with the gap kept", line and line.writes == 3 and line.bursts == 2
	and math.abs(line.gap - 0.5) < 0.001 and line.burst:find("2 bursts, longest gap 0.50 s", 1, true), line and line.burst)
-- A secret write: the line says so, the context is still plain, no error.
clock = clock + 5
e3.alpha = 0.5
c3:SetAlpha(0.5)
clock = clock + 0.1
local okSecret = pcall(function() c3:SetAlpha(SECRET) end)
line = LineOf(c3)
Check("context: a secret write: no error, the line says secret, the context is plain", okSecret and line and line.lastSecret
	and line.burst:find("last write secret", 1, true) and line.context:find("fade 0.50", 1, true)
	and not line.context:find("secret", 1, true), line and line.burst)
-- Copy log: the context under each line, two spaces in; a refused line has none.
clock = clock + 2
ns.NoteBlocked("BadBars", "WhyCtx1:SetPointBase()")
local text = CopyText()
Check("copy: the context and the burst under each line", text and text:find("\n  fight no, calm fight 3 s -> fight 4 s", 1, true)
	and text:find("\n  2 writes over 0.10 s, 1 burst, longest gap 0.10 s, last write plain", 1, true), text)
Check("copy: says the opacity and health aren't in it", text and text:find("read secret on this game", 1, true))
local refusedLine
for _, each in ipairs(ns.ChangeLog()) do refusedLine = refusedLine or (each.refused and each) end
Check("copy: a refused line has no context", not refusedLine or refusedLine.context == nil)
-- Caps unchanged, and nothing read with the panel shut.
for i = 1, 260 do
	clock = clock + 2
	c1:SetAlpha((i % 2) * 0.5 + 0.2)
end
Check("caps: lines still 200 at most", #ctxW.lines <= 200, #ctxW.lines)
ns.HideChanges()
if ctxPanel:GetScript("OnHide") then ctxPanel:GetScript("OnHide")(ctxPanel) end
calmCalls = 0
c1:SetAlpha(0.33)
c1:SetAlpha(0.66)
Check("shut: no context read", calmCalls == 0 and ns.ChangeLog() == nil, calmCalls)
-- A part left out (no Calm Timer function): no calm field, no error.
ns.AfterFightCause = nil
ns.ShowChanges(nil, true, true)
local okNil = pcall(function()
	clock = clock + 5
	c2:SetAlpha(0.4)
end)
line = LineOf(c2)
Check("context: no Calm Timer function: no calm field, no error", okNil and line and line.context and not line.context:find("calm", 1, true)
	and line.context:find("fight ", 1, true), line and line.context)
ns.AfterFightCause = realCalm
ns.HideChanges()
InCombatLockdown = realIn -- luacheck: ignore 121

-- 15. Event lines: a fight, the Calm Timer and a target, in order around the changes; none while
-- shut or paused; not counted as a change or as anyone's.
do
	local fight, cause, ago, target = false, nil, nil, false
	local oldCalm, oldIn, oldExists = ns.AfterFightCause, InCombatLockdown, UnitExists
	InCombatLockdown = function() return fight end -- luacheck: ignore 121
	UnitExists = function() return target end -- luacheck: ignore 121
	ns.AfterFightCause = function() return cause, ago end
	ns.db.calmTime = 30
	local frame = TestFrame("WhyEvents")
	local eventItem = { key = ns.why.RowKey(Entry(frame, "WhyEvents")), title = "Events", entry = Entry(frame, "WhyEvents") }
	ns.HideChanges()
	ns.ShowChanges(eventItem, true)
	local _, _, _, eventPanel = ns.ChangeLog()
	if eventPanel:GetScript("OnHide") then eventPanel.clear:GetScript("OnClick")(eventPanel.clear) end
	local function Tick()
		clock = clock + 2
		eventPanel:GetScript("OnUpdate")(eventPanel, 0.3)
	end
	local function Said()
		local out = {}
		local lines = ns.ChangeLog()
		for i = #lines, 1, -1 do out[#out + 1] = lines[i].text end
		return table.concat(out, " | ")
	end
	Tick()
	Check("events: opening says nothing", Said() == "", Said())
	frame:SetAlpha(0.5)
	fight, cause, ago = true, "fight", 0
	clock = clock + 0.1
	frame:SetAlpha(0.6) -- (no tick between: the change itself notices the fight, and does not merge)
	local said = Said()
	Check("events: a fight's line is before the change after it, which has its own line",
		said == "faded it to 50% | Fight started | faded it to 60%", said)
	fight = false
	ago = 0.1
	Tick()
	said = Said()
	Check("events: leaving the fight, then the Calm Timer", said:find("Fight ended | Calm Timer started (after a fight)", 1, true), said)
	ago = 12
	Tick()
	cause, ago = nil, nil
	Tick()
	Check("events: ended early says so, with its seconds", Said():find("Calm Timer ended early, back to full (12 s)", 1, true), Said())
	cause, ago = "fight", 0
	Tick()
	ago = 29.9
	Tick()
	cause, ago = nil, nil
	Tick()
	Check("events: ran its time", Said():find("Calm Timer ended (30 s)", 1, true), Said())
	-- (q90e6: a fall restarted it 4 s in, and "ended (30 s)" came 39 s after "started".)
	cause, ago = "fight", 0
	Tick()
	ago = 4
	Tick()
	cause, ago = "fall", 0
	Tick()
	Check("events: a restart while it runs says so", Said():find("Calm Timer restarted (after a fall)", 1, true), Said())
	for _ = 1, 2 do -- (a DoT: it restarts again and again)
		cause, ago = "health", 2
		Tick()
		ago = 0
		Tick()
	end
	local _, restarts = Said():gsub("restarted %(after losing health%)", "")
	Check("events: repeats of one restart stay one line", restarts == 1, Said())
	cause, ago = nil, nil
	Tick()
	-- Drinking and eating: the buff by the name its spell has; none in a fight, nothing while hidden.
	local oldSpell, oldAuras, oldSecrets = C_Spell, C_UnitAuras, C_Secrets
	local buffs, hidden = {}, false
	C_Spell = { GetSpellName = function(id) return id == 430 and "Drink" or id == 433 and "Food" or nil end } -- luacheck: ignore 121
	C_UnitAuras = { GetAuraDataBySpellName = function(_, name) return buffs[name] and {} or nil end } -- luacheck: ignore 121
	C_Secrets = { ShouldAurasBeSecret = function() return hidden end } -- luacheck: ignore 121
	Tick()
	buffs.Drink, buffs.Food = true, true
	Tick()
	Check("events: drinking and eating start", Said():find("Started drinking | Started eating", 1, true), Said())
	hidden = true
	buffs.Drink, buffs.Food = nil, nil
	Tick()
	Check("events: buffs hidden, no line", not Said():find("Stopped", 1, true), Said())
	hidden = false
	Tick()
	Check("events: drinking and eating stop", Said():find("Stopped drinking | Stopped eating", 1, true), Said())
	C_Spell, C_UnitAuras, C_Secrets = oldSpell, oldAuras, oldSecrets -- luacheck: ignore 121
	target = true
	Tick()
	Check("events: a target", Said():find("You targeted something", 1, true), Said())
	-- (Your camera input, 2026-12-22: a line as something starts counting as you on the camera, and one
	-- as it stops, the cause in the first: a player's scenes all ended "(camera)" with it unseen.)
	local oldOn, oldWhy = ns.IsMouseOnCamera, ns.CameraInputWhy
	local camOn = false
	ns.IsMouseOnCamera = function() return camOn end
	ns.CameraInputWhy = function(short) return short and "pad stick" or "long" end
	Tick() -- (settles from the stand-in's own state)
	local before = Said()
	Tick()
	Check("events: camera input quiet while nothing counts", Said() == before, Said())
	camOn = true
	Tick()
	Check("events: camera input starts, with its cause", Said():find("Camera input started (pad stick)", 1, true), Said())
	Tick()
	local _, started = Said():gsub("Camera input started", "")
	Check("events: held, it is one line", started == 1, Said())
	camOn = false
	Tick()
	Check("events: camera input stops", Said():find("Camera input stopped", 1, true), Said())
	ns.IsMouseOnCamera, ns.CameraInputWhy = oldOn, oldWhy
	-- (Walking and jumping, 2026-12-22.)
	local oldMoving, oldFalling = ns.playerMoving, IsFalling
	ns.playerMoving = false
	local falling = false
	IsFalling = function() return falling end -- luacheck: ignore 121
	Tick() -- (settles)
	local quietBefore = Said()
	Tick()
	Check("events: walking and jumping quiet while still", Said() == quietBefore, Said())
	ns.playerMoving = true
	Tick()
	Check("events: you started moving", Said():find("You started moving", 1, true), Said())
	ns.playerMoving = false
	Tick()
	Check("events: you stopped moving", Said():find("You stopped moving", 1, true), Said())
	falling = true
	Tick()
	Check("events: you left the ground", Said():find("You left the ground", 1, true), Said())
	falling = false
	Tick()
	Check("events: you landed", Said():find("You landed", 1, true), Said())
	local beforeNil = Said()
	ns.playerMoving = nil
	Tick()
	Tick()
	Check("events: Cameras left out (no moving flag), no moving line", Said() == beforeNil, Said())
	ns.playerMoving, IsFalling = oldMoving, oldFalling -- luacheck: ignore 121
	local text = ns.WhyCopyText()
	Check("events: in Copy log, marked", text:find("  --- Fight started ---", 1, true), text)
	local _, head = ns.ChangeLog()
	Check("events: no one's, no addon named", not text:find("Also changed by", 1, true), head)
	eventPanel.pause:GetScript("OnClick")(eventPanel.pause)
	local held = Said()
	target = false
	Tick()
	Check("events: none while paused", Said() == held, Said())
	eventPanel.pause:GetScript("OnClick")(eventPanel.pause)
	Tick()
	Check("events: resuming says nothing for what passed", Said() == held, Said())
	ns.HideChanges()
	eventPanel:GetScript("OnHide")(eventPanel)
	fight = true
	frame:SetAlpha(0.2)
	Check("events: shut, nothing kept", ns.ChangeLog() == nil)
	ns.AfterFightCause, InCombatLockdown, UnitExists = oldCalm, oldIn, oldExists -- luacheck: ignore 121
end

print(fails == 0 and "all checks passed" or (fails .. " check(s) failed"))
os.exit(fails == 0 and 0 or 1)
