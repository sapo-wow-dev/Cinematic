-- The Visions list's demos (Visions/VisionDemos.lua, Profiles/ShowMe.lua), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/many.py --clients visiondemos
-- Each played from its eye on pretend time, with the page on, off, and nothing picked: it shows something, the window all
-- the way out and back, its end by itself, no setting changed; Craft Vision's professions in turn; Stop, and a fight.
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local fails = 0
local function Check(ok, name, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now, timers = 100, {}
GetTime = function() return now end
C_Timer.NewTicker = function(every, fn)
	local t = { next = now + every, every = every, fn = fn, Cancel = function(self) self.cancelled = true end }
	timers[#timers + 1] = t
	return t
end
C_Timer.After = function(after, fn) timers[#timers + 1] = { next = now + after, fn = fn } end
local loops = {}
local SetOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, clear) loops[frame] = fn return SetOnUpdate(frame, fn, clear) end
local function Run(seconds, each)
	for _ = 1, math.floor(seconds / 0.05 + 0.5) do
		now = now + 0.05
		local due = {}
		for frame, fn in pairs(loops) do due[#due + 1] = { frame, fn } end
		for _, d in ipairs(due) do if d[1]:IsShown() then d[2](d[1], 0.05) end end
		for _, t in ipairs(timers) do
			if not t.cancelled and t.next <= now then
				if t.every then t.next = now + t.every else t.cancelled = true end
				t.fn(t)
			end
		end
		if each then each() end
	end
end
local function Snapshot()
	local out = {}
	for k, v in pairs(ns.db) do if type(v) ~= "table" then out[k] = v end end
	return out
end
local function Changed(a)
	local b = Snapshot()
	for k, v in pairs(a) do if b[k] ~= v then return k end end
	for k in pairs(b) do if a[k] == nil then return k end end
end

local db, alpha = ns.db, 1
db.visionsAll = true
local window = CreateFrame("Frame")
window.SetAlpha = function(_, a) alpha = a end
window.GetAlpha = function() return alpha end
local function Click(key)
	local eye = ns.MakeDemoEye(CreateFrame("Button"), key, { notice = true, hide = true, fade = function() return window end })
	eye:GetScript("OnClick")(eye)
end
-- Plays key to its end; watch(run) each frame while it does. Gives how long it took.
local function Whole(key, label, watch)
	Check(ns.ShowMeAvailable(key) and ns.ShowMeBlocked(key, true) == nil, label .. ": can play")
	local name, line = ns.DemoInfo(key)
	Check(name and line, label .. ": named", name)
	local was, started = Snapshot(), now
	Click(key)
	Check(ns.ShowMeRunning(key) and alpha == 0 and ns.DemoNotice():IsShown(), label .. ": plays, the notice up, the window out", alpha)
	local run, last = ns.VisionDemoNow(), now
	if not run then return end
	Check(run.card == nil or run.card:IsShown(), label .. ": its card is up")
	Run(20, function()
		if ns.ShowMeRunning(key) then
			last = now
			watch(run)
		end
	end)
	Check(not ns.ShowMeRunning(key) and ns.showMeEndedBy == "itself" and alpha == 1 and not ns.DemoNotice():IsShown(),
		label .. ": ends by itself, the window back", ("%.1f s"):format(last - started))
	Check(not (run.card and run.card:IsShown()), label .. ": its card is gone")
	Check(Changed(was) == nil and db.showMeRestore == nil, label .. ": no setting changed", Changed(was))
end

-- Range Vision
local function Range(label)
	local near, far, out = 99, 0, false
	Whole("range", label, function(run)
		near, far = math.min(near, run.stage.Distance()), math.max(far, run.stage.Distance())
		for _, pl in pairs(run.stage.rows) do out = out or pl.used and pl.show end
	end)
	Check(near < 10 and far > 38, label .. ": the enemy walks in and out", ("%.0f to %.0f yd"):format(near, far))
	Check(out, label .. ": a look shows")
end
db.handleRangeHint = true
Range("Range Vision on")
db.handleRangeHint = false
Range("Range Vision off")
db.handleRangeHint, db.rangeLookYou = true, "none"
Range("Range Vision, no look picked")
db.rangeLookYou = nil

-- Quest Vision
local function Quest(label)
	local mark, burst = false, false
	Whole("quest", label, function(run)
		mark = mark or run.story.foeMark:IsShown() or run.story.light:IsShown()
		burst = burst or run.story.burst:IsShown()
	end)
	Check(mark, label .. ": a mark or a light shows")
end
db.questVision = true
Quest("Quest Vision on")
db.questVision = false
Quest("Quest Vision off")
db.questMobsMark = false
Quest("Quest Vision, nothing picked")
db.questMobsMark, db.questMarkLook = true, "none"
Quest("Quest Vision, look None")
db.questMarkLook, db.questTalk = "medal", true
Quest("Quest Vision, Dialogue on")
db.questTalk = false

-- Craft Vision
local learned
ns.CraftVisionLearned = function() return learned end
for _, each in ipairs({ { nil, "blacksmithing,enchanting,alchemy", "none learned" }, { { tailoring = true }, "tailoring", "one learned" },
	{ { mining = "Mining" }, "blacksmithing", "a miner" },
	{ { alchemy = true, engineering = true, cooking = true, tailoring = true }, 3, "four learned" } }) do
	learned = each[1]
	local seen, drawn = {}, true
	Whole("craft", "Craft Vision, " .. each[3], function()
		local state = ns.CraftVisionState()
		if state.running and seen[#seen] ~= state.look then seen[#seen + 1] = state.look end
		drawn = drawn and state.shown
	end)
	local all = table.concat(seen, ",")
	Check(type(each[2]) == "number" and #seen == each[2] or all == each[2], "Craft Vision, " .. each[3] .. ": its crafts in turn", all)
	Check(drawn and not ns.CraftVisionState().running, "Craft Vision, " .. each[3] .. ": drawn, and none left after")
end
Check(ns.DemoSteps.craft()[1].name ~= nil, "Craft Vision: named on the notice")

-- Vitals Vision: from full to low, the notice saying it, with its switches off too.
for _, on in ipairs({ true, false }) do
	db.lowHealth, db.lowHealthEdges = on, on
	local label, said = "Vitals Vision " .. (on and "on" or "off"), {}
	Whole("vitalsFall", label, function()
		local share = ns.VitalsTestShare()
		if share and said[#said] ~= share then said[#said + 1] = share end
	end)
	Check(#said >= 6 and said[1] > 0.8 and said[#said] < 0.11, label .. ": falls in hits, full to low",
		("%d, %.2f to %.2f"):format(#said, said[1] or 0, said[#said] or 0))
	Check(ns.VitalsTestShare() == nil, label .. ": over after")
end
db.lowHealth, db.lowHealthEdges = nil, nil

-- Card Vision: its three cards in turn, the last one cut at the end.
do
	local fired, cut = {}, {}
	local Fire, Cut = ns.Cards.Fire, ns.Cards.Cut
	ns.Cards.Fire = function(id, card, force) fired[#fired + 1] = id .. (force and "" or "!") return Fire(id, card, force) end
	ns.Cards.Cut = function(id) cut[#cut + 1] = id return Cut(id) end
	Whole("cardMoments", "Card Vision", function() end)
	Check(table.concat(fired, ",") == "zone,levelUp,combatIn", "Card Vision: its cards in turn", table.concat(fired, ","))
	Check(table.concat(cut, ",") == "zone,levelUp,combatIn", "Card Vision: each put away", table.concat(cut, ","))
	-- (The stand-in frames keep no point and no scale: what they're told, noted.)
	local notice, point = ns.DemoNotice(), nil
	notice.SetPoint = function(_, to) point = to end
	Click("cardMoments")
	Check(point == "BOTTOM", "Card Vision: the notice at the bottom, clear of its cards", point)
	Run(1)
	ns.StopShowMe()
	local count = #fired
	Run(8)
	Check(#fired == count and cut[#cut] == "zone", "Card Vision, Stop: its card put away, no more come", #fired)
	ns.Cards.Fire, ns.Cards.Cut = Fire, Cut
	Click("quest")
	Check(point == "TOP", "Quest Vision's after it: the notice back at the top", point)
	ns.StopShowMe()
	notice.SetPoint = nil
end

-- The welcome window's demos a list row plays with its window all the way out: in the middle, or where they really come
-- up, not beside a window nobody sees. hide false (the welcome window): beside it, as before.
do
	local beside
	local Beside = ns.BesideWindow
	ns.BesideWindow = function(...) beside = true return Beside(...) end
	local function Play(key, hide)
		ns.StopShowMe()
		beside = false
		return ns.ShowMe(key, window, true, nil, hide and "hide" or nil)
	end
	Check(Play("heal", true) and not beside, "Heal Vision, the window out: not beside it")
	local frame, scale = select(3, ns.HealDemoState()), nil
	frame.SetScale = function(_, to) scale = to end
	Play("heal", true)
	Check(scale == 1.6, "Heal Vision, the window out: bigger", scale)
	local at
	frame.SetPoint = function(_, point, _, _, x) at = point == "CENTER" and x end
	Play("heal", true)
	Check(at and at < 0, "Heal Vision, the window out: left of your character", at)
	frame.SetPoint = nil
	Check(Play("heal", false) and beside and scale == 1, "Heal Vision in the welcome window: beside it, its own size", scale)
	frame.SetScale = nil
	Play("damage", true)
	local up
	local bar = CreateFrame("Frame")
	bar.SetPoint = function(_, point, _, _, _, y) up = point == "CENTER" and y end
	Check(ns.damageDemoSpot(bar) == true and not beside and up and up > 0, "Damage Vision, the window out: over your character", up)
	Play("damage", false)
	ns.damageDemoSpot(CreateFrame("Frame"))
	Check(beside, "Damage Vision in the welcome window: beside it")
	Play("roll", true)
	Check(ns.rollDemoSpot == nil, "Roll Vision, the window out: where it really comes up")
	Play("roll", false)
	Check(ns.rollDemoSpot ~= nil, "Roll Vision in the welcome window: beside it")
	-- Death Vision: quicker in, with its banner when its row's ticked; the welcome window's as before.
	local CardOn, Fire, Cut, died, gone = ns.CardOn, ns.Cards.Fire, ns.Cards.Cut, 0, 0
	local on = true
	ns.CardOn = function(id) if id == "death" then return on end return CardOn(id) end
	ns.Cards.Fire = function(id, ...) if id == "death" then died = died + 1 return true end return Fire(id, ...) end
	ns.Cards.Cut = function(id) if id == "death" then gone = gone + 1 end return Cut(id) end
	db.deathVignetteTime = 10
	Play("deathVision", true)
	Check(ns.deathVisionTest and ns.deathVisionTest.creep == 4, "Death Vision, the window out: its edges in within 4 s",
		ns.deathVisionTest and ns.deathVisionTest.creep)
	Run(3)
	Check(died == 1, "Death Vision, the window out: its banner", died)
	ns.StopShowMe()
	Check(ns.deathVisionTest == nil and gone == 1, "Death Vision, Stop: the banner put away", gone)
	Play("deathVision", true)
	ns.StopShowMe()
	Run(3)
	Check(died == 1, "Death Vision, stopped before its banner: none comes", died)
	on = false
	Play("deathVision", true)
	Run(3)
	Check(died == 1, "Death Vision, its card's row off: no banner", died)
	on = true
	Play("deathVision", false)
	Check(ns.deathVisionTest and ns.deathVisionTest.creep == nil, "Death Vision in the welcome window: its own time")
	Run(3)
	Check(died == 1, "Death Vision in the welcome window: no banner, as before", died)
	ns.StopShowMe()
	db.deathVignetteTime = 2
	Play("deathVision", true)
	Check(ns.deathVisionTest.creep == 2, "Death Vision, your time shorter: yours", ns.deathVisionTest.creep)
	ns.StopShowMe()
	db.deathVignetteTime = nil
	ns.CardOn, ns.Cards.Fire, ns.Cards.Cut, ns.BesideWindow = CardOn, Fire, Cut, Beside
end

-- Stopped halfway, and one started over another.
local was = Snapshot()
db.handleRangeHint = false
was.handleRangeHint = false
Click("range")
Run(2)
Check(db.handleRangeHint == true, "Range Vision off: its switch is on while it plays")
Click("quest")
Check(ns.ShowMeRunning("quest") and db.handleRangeHint == false, "Quest Vision's over Range Vision's: its switch back at once")
Run(1)
Click("craft")
Run(1)
ns.StopShowMe()
Check(not ns.CraftVisionState().running and ns.VisionDemoNow() == nil and alpha == 1 and Changed(was) == nil, "Stop halfway: all gone, no setting changed", Changed(was))

print(fails == 0 and "ALL PASS" or ("FAILED: " .. fails))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
