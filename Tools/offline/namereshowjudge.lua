-- Dev/NameReshowTest.lua's verdict on made-up recordings (the in-game test logs
-- each show's first 8 frames; a spike is a frame drawn over 20% off the settled one):
--   python -I Tools/offline/run.py Tools/offline/namereshowjudge.lua forever < /dev/null
-- luacheck: ignore 111 112 121 122 211 311
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local R = ns.NameReshow
Check("the recorder is there", R ~= nil and R.Tick ~= nil and R.Judge ~= nil)
if not R then os.exit(1) end

-- One fake plate whose text is shown from frame `from`; its size on the first
-- shown frame is `first` times the settled one.
local function Run(first, held, group, drop)
	local shown, size, low = false, 10, false
	local text = {
		GetFont = function() return "f", size end,
		GetEffectiveScale = function() return 1 end,
		GetAlpha = function() return 1 end,
		GetBottom = function() return low and 500 - (drop or 0) or 500 end,
		size = 1, px = held or 10, pxPer = 10, scaleRatio = 1, minPx = 8, maxPx = 0,
	}
	local plate = { UnitFrame = {}, namePlateUnitToken = "npc1", IsShown = function() return true end,
		GetEffectiveScale = function() return 1 end }
	C_NamePlate.GetNamePlates = function() return { plate } end
	ns.PlateNameText = function() return shown and text or nil end
	GetPhysicalScreenSize = function() return 1024, 768 end
	UnitName = function() return "Vesprystus" end
	R.Start("test", group)
	local lines, verdicts = {}, {}
	local r = {
		Log = function(_, t) lines[#lines + 1] = t end,
		Verdict = function(_, ok, t) verdicts[#verdicts + 1] = { ok, t } end,
		Skip = function(_, why) verdicts[#verdicts + 1] = { "skip", why } end,
	}
	for i = 1, 14 do
		shown = i >= 3
		size = (i == 3) and 10 * first or 10
		low = i == 3
		R.Tick()
	end
	R.Judge(r, group or "on")
	return lines, verdicts[#verdicts]
end

local _, steady = Run(1)
Check("a steady show passes", steady and steady[1] == true, steady and steady[2])
local _, off = Run(1, 16)
Check("a name steady at a height other than its held px fails", off and off[1] == false, off and off[2])
local lines, spiked = Run(1.5)
local joined = table.concat(lines, "\n")
Check("a first frame 1.5x too big fails", spiked and spiked[1] == false, spiked and spiked[2])
Check("the spike frame is named and its values logged", joined:find("SPIKE at frames 1", 1, true) and joined:find("pxPer", 1, true) ~= nil, joined)
-- The target groups also judge where the name sits: the video 2026-12-15 13-27-19's
-- first frame was ~40 px lower with the size 1.5x. A size right but 40 px low fails;
-- the same drop in a hide-and-show group (not judged for place) passes.
local _, low = Run(1, nil, "target", 40)
Check("target group: a first frame 40 px lower fails", low and low[1] == false, low and low[2])
local _, steadyT = Run(1, nil, "target", 0)
Check("target group: a steady show passes", steadyT and steadyT[1] == true, steadyT and steadyT[2])
local _, lowOn = Run(1, nil, "on", 40)
Check("hide-and-show group: place is not judged", lowOn and lowOn[1] == true, lowOn and lowOn[2])
-- The target's name whoever draws it (the game's UnitFrame.name or ours): a visible
-- first frame 1.5x or 40 px low fails; the same on an invisible name (alpha 0) does not.
local function Event(who, first, alpha1, drop)
	local rows = {}
	for i = 1, 10 do
		local one = i == 1
		local x = { shown = true, alpha = (one and alpha1 or 1), drawn = one and 10 * first or 10, y = 500 - (one and drop or 0) }
		local none = { shown = false }
		rows[i] = { n = i, game = who == "game" and x or none, ours = who == "ours" and x or none, bar = 1, barShown = true }
	end
	return { rows = rows, who = "Boar", hostile = true }
end
local function TJudge(ev)
	local verdict
	local r = { Log = function() end, Verdict = function(_, ok) verdict = ok end, Skip = function() verdict = "skip" end }
	R.TargetJudge(r, { ev })
	return verdict
end
Check("target name: steady passes", TJudge(Event("game", 1, 1, 0)) == true)
Check("target name: the game's name 1.5x on frame 1 fails", TJudge(Event("game", 1.5, 1, 0)) == false)
Check("target name: our text 40 px low on frame 1 fails", TJudge(Event("ours", 1, 1, 40)) == false)
Check("target name: a 1.5x frame at alpha 0 passes (not seen)", TJudge(Event("game", 1.5, 0, 0)) == true)
-- A big first frame held at alpha 0 (the settle hold) is not seen: it passes.
do
	local shown, size = false, 10
	local text = { GetFont = function() return "f", size end, GetEffectiveScale = function() return 1 end,
		GetAlpha = function() return (size == 15) and 0 or 1 end, GetBottom = function() return 500 end,
		size = 1, px = 10, pxPer = 10, scaleRatio = 1, minPx = 8, maxPx = 0 }
	local plate = { UnitFrame = {}, namePlateUnitToken = "npc1", IsShown = function() return true end, GetEffectiveScale = function() return 1 end }
	C_NamePlate.GetNamePlates = function() return { plate } end
	ns.PlateNameText = function() return shown and text or nil end
	R.Start("held")
	for i = 1, 14 do
		shown = i >= 3
		size = (i == 3) and 15 or 10
		R.Tick()
	end
	local v
	local r = { Log = function() end, Verdict = function(_, ok) v = ok end, Skip = function() v = "skip" end }
	R.Judge(r, "on")
	Check("a 1.5x first frame held at alpha 0 passes", v == true)
end
-- (The settle hold, ns.plateNameSettle, was deleted 2026-12-16: parked texts have no wrong first frame, q17cc.)
do
	Check("the settle hold is gone", ns.plateNameSettle == nil)
end
-- The 90-frame recorder of our text from a target: seen frames drawn off the held px fail.
do
	local function Ev(offUntil, alpha)
		local rows = {}
		for i = 1, 90 do
			rows[i] = { n = i, shown = true, alpha = alpha, drawn = i <= offUntil and 15.6 or 10, px = 10 }
		end
		return { rows = rows, who = "Spider" }
	end
	local function LJudge(ev)
		local v
		local r = { Log = function() end, Verdict = function(_, ok) v = ok end, Skip = function() v = "skip" end }
		R.LongJudge(r, { ev })
		return v
	end
	Check("long: steady passes", LJudge(Ev(0, 1)) == true)
	Check("long: 8 seen frames 1.56x off the held px fails", LJudge(Ev(8, 0.2)) == false)
	Check("long: the same unseen (alpha 0.01) passes", LJudge(Ev(8, 0.01)) == true)
end
-- The title-line recorder: a seen first frame of the second line 1.54x wide and 64 px low
-- (the user's video 2026-12-16) fails; unseen, steady, or no line at all do not.
do
	local function Ev(first, alpha1, drop, lineShown)
		local rows = {}
		for i = 1, 10 do
			local one = i == 1
			local line = lineShown and { shown = true, alpha = one and alpha1 or 1, drawn = one and 10 * first or 10, y = 500 - (one and drop or 0) } or { shown = false }
			rows[i] = { n = i, line = line, ours = { shown = false }, game = { shown = false } }
		end
		return { rows = rows, who = "Pherry" }
	end
	local function TitleJudge(ev)
		local v
		local r = { Log = function() end, Verdict = function(_, ok) v = ok end, Skip = function() v = "skip" end }
		R.TitleJudge(r, { ev })
		return v
	end
	Check("title: steady passes", TitleJudge(Ev(1, 1, 0, true)) == true)
	Check("title: line 1.54x on frame 1 fails", TitleJudge(Ev(1.54, 1, 0, true)) == false)
	Check("title: line 64 px low on frame 1 fails", TitleJudge(Ev(1, 1, 64, true)) == false)
	Check("title: 1.54x at alpha 0 passes", TitleJudge(Ev(1.54, 0, 0, true)) == true)
	Check("title: no line seen skips", TitleJudge(Ev(1, 1, 0, false)) == "skip")
end
-- The parked-text judge (plan 2026-12-16): our name visible by frame 2, never off size or place,
-- never beside the game's name; its line visible by frame 2 where there is one.
do
	local function Ev(oursFrom, gameBoth, lineFrom, firstScale)
		local rows = {}
		for i = 1, 10 do
			local ours = i >= oursFrom and { shown = true, alpha = 1, drawn = (i == oursFrom and firstScale or 1) * 20, y = 500 } or { shown = true, alpha = 0, drawn = 20, y = 500 }
			local line = lineFrom and (i >= lineFrom and { shown = true, alpha = 1, drawn = 12, y = 480 } or { shown = true, alpha = 0, drawn = 12, y = 480 }) or { shown = false }
			rows[i] = { n = i, ours = ours, line = line, game = { shown = true, alpha = (gameBoth and i >= oursFrom) and 1 or 0, drawn = 21, y = 500 } }
		end
		return { rows = rows, who = "Boar" }
	end
	local function Park(ev)
		local v
		local r = { Log = function() end, Verdict = function(_, ok) v = ok end, Skip = function() v = "skip" end }
		R.ParkJudge(r, { ev })
		return v
	end
	Check("park: ours and its line on frame 1 pass", Park(Ev(1, false, 1, 1)) == true)
	Check("park: ours on frame 2 passes", Park(Ev(2, false, nil, 1)) == true)
	Check("park: ours first visible on frame 4 fails (the hold's delay)", Park(Ev(4, false, nil, 1)) == false)
	Check("park: its line first visible on frame 3 fails", Park(Ev(1, false, 3, 1)) == false)
	Check("park: ours never visible fails (the game's name drew)", Park(Ev(11, false, nil, 1)) == false)
	Check("park: the game's name and ours both showing fails", Park(Ev(1, true, nil, 1)) == false)
	Check("park: a seen first frame 1.56x fails", Park(Ev(1, false, nil, 1.56)) == false)
end
print(fails == 0 and "ALL PASS" or ("FAILED " .. fails))
os.exit(fails == 0 and 0 or 1)
