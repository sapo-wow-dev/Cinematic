-- The hover probe's kept answers and boxes against the old probe (offline,
-- Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/hoverbox.lua [forever|retail] < /dev/null
-- ns.HoverProbe (Frames.lua, 2026-12-03) no longer asks every faded frame on
-- each mouse move: a frame that goes by the frame under the mouse alone is
-- asked only when that frame changes, and the ones that go by where the cursor
-- is keep a box on the screen (outside it, not hovered, no game call). Here
-- every kind it handles (a unit frame, an action bar's buttons and empty
-- slots, a shrunk minimap's spot, an addon's frame by rect, the buffs' icons,
-- a chat window and its scroll parts, the quest tracker's sections, a raid
-- frame part) stands on a pretend screen, and the cursor walks a path over
-- the world and across each. At every point the new probe must say "changed"
-- exactly when the old one does (any frame's answer differs from the last),
-- and, saying nothing changed, leave every frame's kept answer right. Then
-- the same with Frames follow you on (no boxes), and a buff showing up
-- under a still box (UNIT_AURA measures again). Counts the asks, old vs new.
-- PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local now = 100
local cx, cy = 0, 0
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return now end
	GetCursorPosition = function() return cx, cy end
	InCombatLockdown = function() return false end
end)
-- luacheck: pop
local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end

-- A pretend screen: each frame a rect (its own units) and a scale; the
-- cursor in screen pixels. hits: what takes the mouse, top first.
local hits, shown = {}, {}
local function Make(name, parent, rect, opts)
	opts = opts or {}
	local frame = CreateFrame(opts.kind or "Frame", name, parent or UIParent)
	frame.rect, frame.scale = rect, opts.scale or 1
	shown[frame] = opts.shown ~= false
	frame.GetRect = function(self)
		if not self.rect then return nil end
		return self.rect[1], self.rect[2], self.rect[3], self.rect[4]
	end
	frame.GetEffectiveScale = function(self) return self.scale end
	frame.IsShown = function(self) return shown[self] end
	frame.IsVisible = function(self)
		local f = self
		while f do
			if shown[f] == false then return false end
			f = f:GetParent()
		end
		return true
	end
	-- (As the game: SetMouseClickEnabled(false) makes IsMouseEnabled read false while
	-- motion stays on, so hover and tooltips still work. Set frame.clicksOff.)
	frame.IsMouseEnabled = function(self) return opts.mouse ~= false and not self.clicksOff end
	frame.IsMouseMotionEnabled = function() return opts.mouse ~= false end
	frame.IsForbidden = function() return false end
	frame.IsMouseOver = function(self, top, bottom, left, right)
		local r = self.rect
		if not r or not self:IsVisible() then return false end
		local x, y = cx / self.scale, cy / self.scale
		return x >= r[1] + (left or 0) and x <= r[1] + r[3] + (right or 0) and y >= r[2] + (bottom or 0)
			and y <= r[2] + r[4] + (top or 0)
	end
	if opts.hit then hits[#hits + 1] = frame end
	return frame
end
local focus
local function FocusAt()
	for _, frame in ipairs(hits) do
		if frame:IsVisible() and frame:IsMouseOver() then return frame end
	end
	return WorldFrame
end
rawset(_G, "GetMouseFoci", function() return { focus } end)

local managed = {}
local function Entry(frame, group, extra)
	local entry = { frame = frame, name = frame:GetName(), group = group, alpha = 0, row = group }
	for k, v in pairs(extra or {}) do entry[k] = v end
	managed[#managed + 1] = entry
	return entry
end
-- A unit frame (goes by the frame under the mouse), its portrait button on it.
local unit = Make("HoverBoxUnit", UIParent, { 100, 600, 200, 80 })
Make(nil, unit, { 110, 610, 60, 60 }, { kind = "Button", hit = true })
Entry(unit, "unitframes")
-- An action bar: 6 buttons, the 3rd and 5th empty (hidden), a reach of 6.
local bar = Make("HoverBoxBar", UIParent, { 300, 50, 400, 40 }, { mouse = false })
bar.actionButtons = {}
for i = 1, 6 do
	local button = Make(nil, bar, { 300 + (i - 1) * 45, 52, 36, 36 }, { kind = "Button", hit = true,
		shown = i ~= 3 and i ~= 5 })
	bar.actionButtons[i] = button
end
Entry(bar, "bars")
ns.hoverReach.bars = 6
-- A shrunk minimap's spot (scale 1.25 when saved).
local mini = Make("HoverBoxMini", UIParent, { 900, 600, 5, 5 }, { scale = 1.25 })
Entry(mini, "minimap", { shrunk = true, shrinkWhenFaded = true, savedRect = { 720, 460, 120, 120 },
	savedEffectiveScale = 1.25 })
-- An addon's frame by rect (lets the mouse through once faded).
local rectFrame = Make("HoverBoxRect", UIParent, { 500, 300, 60, 20 }, { mouse = false })
ns.HOVER_BY_RECT.HoverBoxRect = true
Entry(rectFrame, "other")
-- The buffs: 4 icons in a row (and one not shown yet), each a child's child.
local buffs = Make("HoverBoxBuffs", UIParent, { 1000, 700, 10, 10 }, { mouse = false })
local icons = {}
for i = 1, 5 do
	local holder = Make(nil, buffs, { 1000 - i * 40, 690, 32, 32 }, { mouse = false, shown = i <= 4 })
	icons[i] = Make(nil, holder, { 1000 - i * 40, 690, 32, 32 }, { hit = true })
end
Entry(buffs, "buffs")
ns.db.buffHoverPadX, ns.db.buffHoverPadY = 20, 20
-- A chat window, its scroll bar outside its rect.
local chat = Make("HoverBoxChat", UIParent, { 20, 120, 300, 150 }, { hit = true })
chat.ScrollBar = Make(nil, chat, { 322, 120, 12, 150 }, { hit = true })
Entry(chat, "chat")
-- The quest tracker: two sections, the background over all.
local tracker = Make("HoverBoxTracker", UIParent, { 1100, 300, 200, 300 }, { mouse = false })
tracker.NineSlice = Make(nil, tracker, { 1100, 300, 200, 300 }, { mouse = false })
Make(nil, tracker, { 1100, 520, 200, 80 }, { hit = true })
Make(nil, tracker, { 1100, 400, 200, 100 }, { mouse = false })
rawset(_G, "ObjectiveTrackerFrame", tracker)
Entry(tracker, "quests")
-- A raid frame's part: never hovered itself.
Entry(Make("HoverBoxPart", UIParent, { 600, 600, 50, 50 }), "raidnames")

ns.managed = managed
ns.db.mouseover = true
ns.FadedEntryCount = function() return #managed end
ns.FramesFollowing = function() return false end
ns.EditModeActive = function() return false end
for _, entry in ipairs(managed) do Check(ns.HoverProbeKind(entry) ~= nil, "kind of " .. entry.name .. ": "
	.. tostring(ns.HoverProbeKind(entry))) end

-- The truth at a point: every frame asked as the old probe asks (the pass's
-- own answer).
local function Truth()
	local out = {}
	local f = ns.MouseFocus()
	if f == WorldFrame then f = nil end
	for i, entry in ipairs(managed) do out[i] = ns.FrameEntryHovered(entry, f) end
	return out
end
-- The path: across the world, then over and around each frame, small steps.
local path = {}
local function Line(x1, y1, x2, y2, steps)
	for i = 0, steps do path[#path + 1] = { x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps } end
end
Line(10, 10, 1400, 900, 60)                -- (the world, diagonally across all)
Line(250, 70, 620, 70, 80)                 -- (along the bar: buttons, empty slots, the gaps, past its ends)
Line(310, 30, 310, 110, 20)                -- (up through a button and its reach)
Line(395, 30, 395, 110, 20)                -- (up through an empty slot)
Line(880, 560, 1080, 800, 40)              -- (the minimap's spot, at 1.25)
Line(480, 300, 600, 330, 30)               -- (the addon's rect)
Line(780, 720, 1060, 720, 50)              -- (the buffs' row, and past its pad)
Line(10, 200, 360, 200, 50)                -- (the chat window and its scroll bar)
Line(1080, 280, 1320, 620, 50)             -- (the tracker: sections, the gap, the background)
Line(120, 640, 140, 650, 10)               -- (the unit frame's portrait)
Line(130, 645, 260, 660, 20)               -- (off it, onto the unit frame's empty part, then the world)
Line(620, 620, 640, 640, 5)                -- (over the raid part)

-- Walk the path: the new probe, its answers checked against the truth. A
-- "changed" runs the pass (every frame asked afresh, as Core.lua's tick does).
local function Walk(label, perfOld)
	ns.perfOld = perfOld
	local probe = ns.HoverProbe
	local last = nil
	local bad, missed, extra = 0, 0, 0
	local counts = { asked = 0, boxed = 0, kept = 0, measured = 0 }
	local tt = ns.hoverProbeState and ns.hoverProbeState()
	if tt then tt.counts = counts end
	for _, point in ipairs(path) do
		now = now + 1 / 16
		cx, cy = point[1], point[2]
		focus = FocusAt()
		local truth = Truth()
		local changed = probe()
		local real = false
		if last then
			for i = 1, #truth do if truth[i] ~= last[i] then real = true end end
		end
		if last then
			if changed and not real then extra = extra + 1 end
			if not changed and real then
				missed = missed + 1
				if missed <= 3 then print(("  missed a change at %.0f, %.0f"):format(cx, cy)) end
			end
		end
		if not changed then
			for i, entry in ipairs(managed) do
				if (entry.hoverWas or false) ~= truth[i] then
					bad = bad + 1
					if bad <= 3 then print(("  %s kept %s, is %s at %.0f, %.0f"):format(entry.name, tostring(entry.hoverWas),
						tostring(truth[i]), cx, cy)) end
				end
			end
		else
			-- (The pass: every frame asked with this frame under the mouse.)
			for i, entry in ipairs(managed) do entry.hoverWas = truth[i] end
			if tt then tt.focus = (focus ~= WorldFrame) and focus or nil end
		end
		last = truth
	end
	if tt then tt.counts = nil end
	ns.perfOld = nil
	local asks = counts.asked
	if perfOld then
		print(("  %s: %d points, %d asks (every frame each probe)"):format(label, #path, #path * #managed))
	else
		print(("  %s: %d points, %d asks, %d answered by a box, %d left as they were, %d boxes measured"):format(label,
			#path, asks, counts.boxed, counts.kept, counts.measured))
	end
	return missed, bad, extra, counts
end

local m, b = Walk("old", { hover = true })
Check(m == 0 and b == 0, "old probe: every change caught, every kept answer right", ("%d missed, %d wrong"):format(m, b))
local nm, nb, ne, counts = Walk("new")
Check(nm == 0, "new probe: says changed wherever the old one does", ("%d missed"):format(nm))
Check(ne == 0, "new probe: never says changed where nothing did", ("%d extra"):format(ne))
Check(nb == 0, "new probe: every kept answer right when it says nothing changed", ("%d wrong"):format(nb))
local oldAsks = #path * (#managed)
Check(counts.asked < oldAsks / 3, ("new probe asks a third or fewer of the old's: %d of %d"):format(counts.asked, oldAsks))
Check(counts.boxed > 0 and counts.kept > 0, ("boxes and kept answers both used: %d boxed, %d kept"):format(counts.boxed,
	counts.kept))

-- Frames follow you on: no box trusted, still right.
ns.FramesFollowing = function() return true end
local fm, fb, fe = Walk("new, Frames follow you")
Check(fm == 0 and fb == 0 and fe == 0, "Frames follow you on: boxes left out, every answer right",
	("%d missed, %d wrong, %d extra"):format(fm, fb, fe))
ns.FramesFollowing = function() return false end

-- Frames follow you done moving: the boxes measured afresh, not the ones from
-- before (run q9305: the follow held the boxes off even resting).
local state = ns.hoverProbeState()
local genBefore = state.boxGen
path = { { 40, 40 } }
Walk("new, after the follow")
Check(state.boxGen == genBefore + 1, "trusted again after frames moved: every box measured afresh",
	("%d -> %d"):format(genBefore, state.boxGen))

-- The lists made again a second on with nothing changed: the frame under the
-- mouse kept, the focus frames not asked again (run q9305: 70 asked each second).
path = {}
Line(40, 40, 60, 40, 3)
Walk("new, settling")
local c = { asked = 0, boxed = 0, kept = 0, measured = 0 }
state.counts = c
now = now + 1.2
cx, cy = 62, 40
focus = FocusAt()
ns.HoverProbe()
state.counts = nil
Check(c.kept >= 1 and c.asked < 8, ("a second on, nothing changed: focus frames kept (%d kept, %d asked)"):format(c.kept,
	c.asked))

-- A buff showing up where the box didn't reach, the cursor on its spot: the
-- aura event measures the box again at once.
path = {}
Line(780, 705, 790, 705, 4) -- (the 5th icon's spot, not shown yet)
Walk("new, warming the box")
shown[icons[5]:GetParent()] = true
local gen = ns.hoverProbeState().boxGen
wow.Fire("UNIT_AURA", "player")
Check(ns.hoverProbeState().boxGen == gen + 1, "UNIT_AURA (player): the boxes measured again")
path = {}
Line(790, 705, 792, 706, 2)
local am, ab = Walk("new, a buff shown")
Check(am == 0 and ab == 0, "a buff shown under a still box: caught (UNIT_AURA measures again)",
	("%d missed, %d wrong"):format(am, ab))

-- The frames pass with the mouse parked, its answers only aged (0.6 s on):
-- brought up to date the probe's way (ns.HoverProbeAged), not each frame
-- asked afresh. Calm passes come ~1 s apart, so it was nearly every one,
-- ~0.78 ms (/perf 2026-12-04). Parked at every point of the whole path, the
-- answers as the pass left them, then aged: every frame's answer right, and
-- far fewer asks than the #managed a fresh pass makes. Then a buff shows up
-- under the parked cursor (UNIT_AURA): caught.
path = {}
Line(10, 10, 1400, 900, 60)
Line(250, 70, 620, 70, 80)
Line(395, 30, 395, 110, 20)
Line(880, 560, 1080, 800, 40)
Line(480, 300, 600, 330, 30)
Line(780, 720, 1060, 720, 50)
Line(10, 200, 360, 200, 50)
Line(1080, 280, 1320, 620, 50)
Line(120, 640, 140, 650, 10)
Line(620, 620, 640, 640, 5)
shown[icons[5]:GetParent()] = false
wow.Fire("UNIT_AURA", "player")
local tt = ns.hoverProbeState()
local agedWrong, agedCounts = 0, { asked = 0, boxed = 0, kept = 0, measured = 0 }
local function Parked(x, y)
	now = now + 0.25
	cx, cy = x, y
	focus = FocusAt()
	local f = focus ~= WorldFrame and focus or nil
	local truth = Truth()
	-- (The pass, fresh: every frame asked with this frame under the mouse.)
	for i, entry in ipairs(managed) do entry.hoverWas = truth[i] end
	tt.focus = f
	-- (Aged: 0.7 s on, nothing moved.)
	now = now + 0.7
	tt.counts = agedCounts
	ns.HoverProbeAged(now, f, cx, cy)
	tt.counts = nil
	truth = Truth()
	local wrong = 0
	for i, entry in ipairs(managed) do
		if entry.hoverWas ~= truth[i] then
			wrong = wrong + 1
			if agedWrong + wrong <= 3 then print(("  aged: %s kept %s, is %s at %.0f, %.0f"):format(entry.name,
				tostring(entry.hoverWas), tostring(truth[i]), cx, cy)) end
		end
	end
	agedWrong = agedWrong + wrong
end
for _, point in ipairs(path) do Parked(point[1], point[2]) end
Check(ns.HoverProbeAged ~= nil and agedWrong == 0, ("parked, answers aged: every frame's answer right at %d points"):format(#path),
	("%d wrong"):format(agedWrong))
local fresh = #path * #managed
Check(agedCounts.asked < fresh / 3, ("parked, answers aged: a third or fewer of a fresh pass's asks: %d of %d (%d boxed, %d kept)")
	:format(agedCounts.asked, fresh, agedCounts.boxed, agedCounts.kept))
-- (A buff shows under the parked cursor, the box measured before it: the
-- aura event measures again, the aged answer says hovered.)
Parked(790, 705)
local buffEntry
for _, entry in ipairs(managed) do if entry.frame == buffs then buffEntry = entry end end
local wasOver = buffEntry.hoverWas
shown[icons[5]:GetParent()] = true
wow.Fire("UNIT_AURA", "player")
now = now + 0.7
ns.HoverProbeAged(now, nil, cx, cy)
local isOver = ns.FrameEntryHovered(buffEntry, nil)
Check(wasOver == false and isOver == true and buffEntry.hoverWas == true,
	"parked, a buff shown under the cursor: caught when aged", ("was %s, is %s, kept %s"):format(tostring(wasOver),
	tostring(isOver), tostring(buffEntry.hoverWas)))
-- (Frames follow you on: no box trusted, every answer still right.)
shown[icons[5]:GetParent()] = false
ns.FramesFollowing = function() return true end
agedWrong = 0
for i = 1, #path, 7 do Parked(path[i][1], path[i][2]) end
Check(agedWrong == 0, "parked, Frames follow you on: every aged answer right", ("%d wrong"):format(agedWrong))
ns.FramesFollowing = function() return false end

-- The aged passes keep their boxes 5 s (BOX_AGE_STILL), not 0.5: a second
-- apart, each measured all of them again, 0.34 ms a pass, more than asking
-- afresh (bench q87b0). Parked, aged a second at a time: measured only once
-- in 5 s; ns.perfOld.boxAgeStill: every pass, as before. Every answer still
-- right, and a buff shown under the cursor still caught at once (UNIT_AURA).
do
	local function AgedRun(old)
		ns.perfOld = old and { boxAgeStill = true } or nil
		local c = { asked = 0, boxed = 0, kept = 0, measured = 0 }
		cx, cy = 900, 300 -- (over the world, near nothing)
		focus = FocusAt()
		local wrong = 0
		for _ = 1, 10 do
			now = now + 1
			tt.counts = c
			ns.HoverProbeAged(now, nil, cx, cy)
			tt.counts = nil
			local truth = Truth()
			for i, entry in ipairs(managed) do
				if entry.hoverWas ~= truth[i] then wrong = wrong + 1 end
			end
		end
		ns.perfOld = nil
		return c.measured, wrong
	end
	local oldMeasured, oldWrong = AgedRun(true)
	local newMeasured, newWrong = AgedRun(false)
	Check(oldWrong == 0 and newWrong == 0, "aged a second at a time: every answer right, old and new",
		("%d, %d wrong"):format(oldWrong, newWrong))
	Check(newMeasured > 0 and newMeasured * 3 <= oldMeasured, ("aged a second at a time: boxes measured about once in 5 s "
		.. "(%d in 10 passes, the 0.5 s way %d)"):format(newMeasured, oldMeasured))
	-- (A buff shown under the parked cursor, within the 5 s: caught at once.)
	Parked(790, 705)
	shown[icons[5]:GetParent()] = true
	wow.Fire("UNIT_AURA", "player")
	now = now + 1
	ns.HoverProbeAged(now, nil, cx, cy)
	Check(buffEntry.hoverWas == true, "kept 5 s: a buff shown under the parked cursor still caught at once (UNIT_AURA)",
		tostring(buffEntry.hoverWas))
	shown[icons[5]:GetParent()] = false
end

-- The frames pass with the mouse moved since its last answers but over the same
-- frame (2026-12-06): aged the probe's way too, not every faded frame asked
-- afresh. Passes come ~3 s apart while you move about, the cursor rarely just
-- where it was: ~0.5 ms a pass asked afresh, its 9 slowest frames in a city
-- (/perf 2026-12-06). Answers as a pass left them at one point, the cursor
-- moved to the next over the same frame (the world, a bar...), aged: every
-- frame's answer right at the new point.
do
	local pairsSeen, wrong = 0, 0
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		cx, cy = a[1], a[2]
		focus = FocusAt()
		local fa = focus ~= WorldFrame and focus or nil
		cx, cy = b[1], b[2]
		focus = FocusAt()
		local fb = focus ~= WorldFrame and focus or nil
		if fa == fb and (a[1] ~= b[1] or a[2] ~= b[2]) then
			pairsSeen = pairsSeen + 1
			cx, cy = a[1], a[2]
			focus = FocusAt()
			now = now + 0.25
			local truth = Truth()
			for k, entry in ipairs(managed) do entry.hoverWas = truth[k] end
			tt.focus = fa
			cx, cy = b[1], b[2]
			focus = FocusAt()
			now = now + 0.7
			ns.HoverProbeAged(now, fb, cx, cy)
			truth = Truth()
			for k, entry in ipairs(managed) do
				if entry.hoverWas ~= truth[k] then
					wrong = wrong + 1
					if wrong <= 3 then print(("  moved: %s kept %s, is %s at %.0f, %.0f"):format(entry.name,
						tostring(entry.hoverWas), tostring(truth[k]), cx, cy)) end
				end
			end
		end
	end
	Check(pairsSeen > 50 and wrong == 0, ("moved over the same frame, answers aged: every frame's answer right, %d moves")
		:format(pairsSeen), ("%d wrong"):format(wrong))
end

-- Hidden buffs take no clicks (7d5d761e, 2026-12-17): the icons' clicks off, the mouse
-- on an icon still counts as the buffs hovered (IsMouseEnabled read false: the buffs
-- never came up under the mouse, though their tooltip did).
do
	for i = 1, 4 do icons[i].clicksOff = true end
	cx, cy = 1000 - 2 * 40 + 16, 706
	focus = FocusAt()
	Check(not icons[2]:IsMouseEnabled() and icons[2]:IsMouseMotionEnabled(), "icons' clicks off: IsMouseEnabled false, motion on")
	Check(ns.IsEntryHovered(buffEntry) == true, "buffs with their icons' clicks off: the mouse on an icon counts as hovered")
	cx, cy = 100, 100
	focus = FocusAt()
	Check(ns.IsEntryHovered(buffEntry) == false, "buffs with their icons' clicks off: the mouse far away is not hovered")
	for i = 1, 4 do icons[i].clicksOff = nil end
end

print(failed == 0 and "ALL PASSED"or (failed .. " FAILED"))
