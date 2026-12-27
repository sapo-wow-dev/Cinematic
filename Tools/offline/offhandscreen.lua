-- Offhand support (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/offhandscreen.lua <forever|retail> < /dev/null
--   ... without     (Offhand not loaded: nothing of ours runs, the covers stay on UIParent)
-- Support/Offhand.lua on a stand-in of Offhand's geometry calls. With the
-- window spanned across two monitors the game is on one of them (Offhand's
-- Mainhand frame): every full-screen cover (ns.CoverWorld) sits on it, the
-- letterbox bars and edges are sized by its width and height (ns.CoverSize),
-- and "Draw the world between the bars" leaves WorldFrame to Offhand. Span
-- ended or never made: the covers on UIParent as before. A player, 2026-12-16:
-- the letterbox showed over the second monitor. PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local without = arg and arg[2] == "without"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local callbacks, anchor = {}, nil
local rectNow = { isSpanned = false, width = 3840, height = 1080 }
local F = dofile("Tools/style-lab/frames.lua")
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "Offhand" and not without end)
	if not without then
		anchor = CreateFrame("Frame", "OffhandMainhandFrame", UIParent)
		_G.Offhand = { API = {
			GetMainhandFrame = function() return anchor end,
			GetMainhandRect = function() return rectNow end,
			RegisterGeometryCallback = function(owner, fn) callbacks[owner] = fn return true end,
		} }
	end
end)

-- Records a frame's points (the stand-in's SetPoint does nothing).
local function Track(frame)
	frame._points = {}
	frame.ClearAllPoints = function(self) self._points = {} end
	frame.SetPoint = function(self, point, rel, relPoint, x, y)
		self._points[point] = { rel = rel, relPoint = relPoint, x = x or 0, y = y or 0 }
	end
	return frame
end
local function Fire(rect)
	rectNow = rect
	for _, fn in pairs(callbacks) do fn(rect, "test", 1) end
end

local UI, World = _G.UIParent, _G.WorldFrame
UI.GetWidth = function() return 3840 end
UI.GetHeight = function() return 1080 end

if without then
	Check("Offhand not loaded: no game screen", ns.GameScreen == nil)
	local w, h = ns.CoverSize()
	Check("covers sized by UIParent", w == 3840 and h == 1080, w .. "x" .. h)
	print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
	os.exit(fails == 0 and 0 or 1)
end

Check("setup ran (the area is asked for)", ns.GameScreen ~= nil)
Check("not spanned: no game screen", ns.GameScreen() == nil)
local w0, h0 = ns.CoverSize()
Check("not spanned: sized by UIParent", w0 == 3840 and h0 == 1080, w0 .. "x" .. h0)

local cover = Track(_G.CreateFrame("Frame", nil, UI))
-- (Art bigger than its cover is cut at the game screen's edge, only while spanned. B95.)
local cuts = {}
local function TrackCut(frame) frame.SetClipsChildren = function(_, on) cuts[#cuts + 1] = on end return frame end
TrackCut(cover)
ns.CoverWorld(cover)
Check("not spanned: cover on UIParent", cover._points.TOPLEFT and cover._points.TOPLEFT.rel == UI
	and cover._points.BOTTOMRIGHT.rel == UI)
Check("not spanned: a cover's cut never touched", #cuts == 0, #cuts)

-- Spanned: the game on a 1920x1080 screen of the 3840 wide window.
Fire({ isSpanned = true, width = 1920, height = 1080 })
local screen, w, h = ns.GameScreen()
Check("spanned: the game screen is Offhand's Mainhand frame", screen == anchor and w == 1920 and h == 1080,
	tostring(screen) .. " " .. tostring(w) .. "x" .. tostring(h))
Check("spanned: covers sized by it", select(1, ns.CoverSize()) == 1920 and select(2, ns.CoverSize()) == 1080)
Check("spanned: ratio by it", math.abs(ns.CoverRatio() - 1080 / 1920) < 1e-9, ns.CoverRatio())
Check("spanned: an existing cover refits onto it", cover._points.TOPLEFT.rel == anchor
	and cover._points.BOTTOMRIGHT.rel == anchor and cover._points.TOPLEFT.relPoint == "TOPLEFT"
	and cover._points.BOTTOMRIGHT.relPoint == "BOTTOMRIGHT")
Check("spanned: an existing cover cuts what's past its edges, set once", #cuts == 1 and cuts[1] == true, #cuts)
local fresh = TrackCut(Track(_G.CreateFrame("Frame", nil, UI)))
ns.CoverWorld(fresh)
Check("spanned: a cover made now sits on it", fresh._points.TOPLEFT.rel == anchor)
Check("spanned: a cover made now cuts too", #cuts == 2 and cuts[2] == true, #cuts)
ns.RefitWorldCovers()
Check("spanned: fitted again, the cut not set again", #cuts == 2, #cuts)
-- (A hidden cover is fitted as it shows.)
cover._points = {}
cover.notchGap = nil
cover._scripts.OnShow(cover)
Check("spanned: fitted on show", cover._points.TOPLEFT and cover._points.TOPLEFT.rel == anchor)

-- The letterbox: the bars' height from the game screen's, not the window's.
if ns.letterbox then
	Track(ns.letterbox)
	ns.letterbox.notchGap = nil
	ns.letterbox:Fit()
	Check("spanned: the letterbox on it, no gap", ns.letterbox._points.TOPLEFT.rel == anchor and ns.letterbox.gap == 0)
	local look = { letterboxSizeBy = "aspect", letterboxAspect = 2.35 }
	local top = ns.LetterboxHeight(look, ns.CoverSize())
	Check("spanned: 2.35 bars from 1920x1080", math.abs(top - (1080 - 1920 / 2.35) / 2) < 0.01, top)
	local wide = ns.LetterboxHeight(look, UI:GetWidth(), UI:GetHeight())
	Check("(the whole window's would be none: why it mattered)", wide == 0, wide)
end

-- "Draw the world between the bars": WorldFrame left to Offhand while spanned.
if ns.letterbox then
	local moved = 0
	local setPoint, clear, setAll = World.SetPoint, World.ClearAllPoints, World.SetAllPoints
	World.SetPoint = function(...) moved = moved + 1 end
	World.ClearAllPoints = function() moved = moved + 1 end
	World.SetAllPoints = function() moved = moved + 1 end
	local db = ns.db
	db.letterboxWorld, db.letterbox = true, true
	ns.UpdateLetterbox(true, 10)
	ns.UpdateLetterbox(true, 10)
	Check("spanned: the world between the bars leaves WorldFrame alone", moved == 0, moved)
	Check("spanned: no squeeze kept", ns.worldSqueeze == nil and ns.worldSqueezeTop == nil)
	Fire({ isSpanned = false, width = 3840, height = 1080 })
	ns.UpdateLetterbox(true, 10)
	Check("not spanned again: the world between the bars as before", moved > 0, moved)
	db.letterboxWorld = false
	ns.UpdateLetterbox(false, 10)
	World.SetPoint, World.ClearAllPoints, World.SetAllPoints = setPoint, clear, setAll
	Fire({ isSpanned = true, width = 1920, height = 1080 })
end

-- Cards (Visions/Cards.lua): their slot frame sits on the game screen too, and a
-- card is sized by it (a player, 2026-12-18: a combat card centered on the whole
-- window, its band across both monitors).
if ns.Cards and ns.Cards.Fire and ns.RefitCards then
	local sizes = {}
	local play = ns.PlayCard
	ns.PlayCard = function(frame, look, width, height, ...)
		sizes[#sizes + 1] = { frame = frame, width = width, height = height }
		return play(frame, look, width, height, ...)
	end
	Fire({ isSpanned = true, width = 1920, height = 1080 })
	ns.Cards.Fire("zone", { name = "Elwynn Forest", sub = "" }, true)
	local card = _G.CinematicCard
	Check("spanned: a card's frame is made on the game screen", card ~= nil and card.cardScreen == anchor)
	Check("spanned: a card is drawn at the game screen's size", sizes[1] and sizes[1].width == 1920 and sizes[1].height == 1080,
		sizes[1] and (sizes[1].width .. "x" .. sizes[1].height))
	if card then
		Track(card)
		Fire({ isSpanned = false, width = 3840, height = 1080 })
		Check("span ended: the card frame back on the whole window", card.cardScreen == nil and card._points.TOPLEFT == nil)
		Fire({ isSpanned = true, width = 1920, height = 1080 })
		Check("spanned again: the card frame refits onto the game screen", card._points.TOPLEFT and card._points.TOPLEFT.rel == anchor
			and card._points.BOTTOMRIGHT.rel == anchor)
	end
	ns.PlayCard = play
end

-- The Camp Benefits and Sleeping bag line (Visions/SleepingBag.lua) goes by the
-- game screen too. At the top of the whole window it was off a game monitor set
-- lower than the other: Offhand's rescue of off-screen frames (every 2 s) put
-- it mid-screen, its own half-second placing took it out again (B105, a player,
-- 2026-12-24: "just pops up, then disappears, then pops up").
if ns.SleepBagState and ns.Cards and ns.Cards.RowMember then
	local spans = {} -- the line's own left and right, by its row's key
	local rowMember, cardLook, campOn, isResting = ns.Cards.RowMember, ns.CardLook, ns.CampTimerOn, ns.IsResting
	local box, clock, getTime = ns.letterbox, 1000, _G.GetTime
	local align, barUp = "center", true
	ns.Cards.RowMember = function(key, spot, span) spans[key] = span return rowMember(key, spot, span) end
	ns.CardLook = function(id, ...)
		local look = cardLook(id, ...)
		return id == "sleepBag" and setmetatable({ combatAlign = align }, { __index = look }) or look
	end
	ns.CampTimerOn = function() return true end
	ns.IsResting = function() return true end
	ns.letterbox = { IsShown = function() return barUp end, top = { GetHeight = function() return 140 end } }
	_G.GetTime = function() return clock end
	local line = Track(ns.SleepBagState().frame)
	line.GetWidth = function() return 200 end
	local function Placed(seconds)
		for _ = 1, seconds * 10 do
			clock = clock + 0.1
			line._scripts.OnUpdate(line, 0.1)
		end
		local point, at = next(line._points)
		return point, at or {}, next(line._points, point) == nil
	end
	ns.SleepBagTest("camp")
	-- (relPoint, and the line's left on a 1920 wide game screen and a 3840 window.)
	local WANT = { left = { "LEFT", "TOPLEFT", 84, 84 }, center = { "CENTER", "TOP", 860, 1820 },
		right = { "RIGHT", "TOPRIGHT", 1636, 3556 } }
	local KEY = { left = "sleepBagLeft", center = "sleepBag", right = "sleepBagRight" }
	for _, spanned in ipairs({ true, false }) do
		Fire({ isSpanned = spanned, width = spanned and 1920 or 3840, height = spanned and 1000 or 1080 })
		local on, name = spanned and anchor or UI, spanned and "spanned" or "not spanned"
		for _, to in ipairs({ "left", "center", "right" }) do
			align, barUp = to, true
			ns.SleepBagTest("camp") -- (its Test stopped...
			ns.SleepBagTest("camp") -- ...and started again: up for each)
			local want = WANT[to]
			local point, at, one = Placed(1)
			Check(name .. ": the Camp Benefits line, " .. to .. ", in the bar", one and point == want[1] and at.rel == on
				and at.relPoint == want[2] and at.y == -70, tostring(point) .. " " .. tostring(at.relPoint) .. " " .. tostring(at.y))
			local left, right = nil, nil
			if spans[KEY[to]] then left, right = spans[KEY[to]]() end
			Check(name .. ": ...its place in the row", left == want[spanned and 3 or 4] and right == left + 200, left)
			barUp = false
			point, at = Placed(1)
			Check(name .. ": ...with no letterbox", point == want[1] and at.rel == on
				and math.abs(at.y + (spanned and 1000 or 1080) * 0.025) < 0.01, at.y)
		end
	end
	ns.SleepBagTest("camp")
	ns.Cards.RowMember, ns.CardLook, ns.CampTimerOn, ns.IsResting = rowMember, cardLook, campOn, isResting
	ns.letterbox, _G.GetTime = box, getTime
end

-- The span ended: back on UIParent.
Fire({ isSpanned = true, width = 1920, height = 1080 })
cuts = {}
Fire({ isSpanned = false, width = 3840, height = 1080 })
Check("span ended: nothing cut", #cuts == 2 and cuts[1] == false and cuts[2] == false, #cuts)
Check("span ended: no game screen", ns.GameScreen() == nil)
Check("span ended: covers back on UIParent", cover._points.TOPLEFT.rel == UI and cover._points.BOTTOMRIGHT.rel == UI)
Check("span ended: sized by UIParent", select(1, ns.CoverSize()) == 3840)

-- Unreadable sizes (a display change half done): the whole window, no error.
Fire({ isSpanned = true, width = 0, height = 0 })
Check("spanned with no size: the whole window", ns.GameScreen() == nil and select(1, ns.CoverSize()) == 3840)
Fire({ isSpanned = true })
Check("spanned with no numbers: the whole window", ns.GameScreen() == nil)
Fire({ isSpanned = true, width = 0 / 0, height = 1080 })
Check("spanned with NaN: the whole window", ns.GameScreen() == nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
