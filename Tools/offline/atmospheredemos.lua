-- The Atmosphere list's demos (Atmosphere/AtmosphereDemos.lua), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/atmospheredemos.lua <forever|retail> < /dev/null
-- Each played from its eye on pretend time: its steps named and lit in turn, what each draws, the window all the way out and
-- back, its end by itself, no setting changed; Screen Effects ends at the player's strengths; Audio leaves the game's music as
-- it was (off, on, at 0, stopped halfway); a fight ends them. Says PASS or FAIL per check; exits 1 on any FAIL.
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local fails = 0
local function Check(ok, name, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.02 end

local now, tickers = 100, {}
GetTime = function() return now end
C_Timer.NewTicker = function(every, fn)
	local t = { next = now + every, every = every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local cvars = { Sound_EnableMusic = "0", Sound_MusicVolume = "0.4", Sound_EnableAllSound = "1" }
local writes = 0
local oldGet, oldSet = GetCVar, SetCVar
GetCVar = function(name) if cvars[name] then return cvars[name] end return oldGet(name) end
SetCVar = function(name, value)
	if cvars[name] then cvars[name] = tostring(value) writes = writes + 1 return true end
	return oldSet(name, value)
end
if C_CVar then C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar end
local loops = {}
local SetOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, clear) loops[frame] = fn return SetOnUpdate(frame, fn, clear) end

local function Snapshot()
	local out = {}
	for k, v in pairs(ns.db) do if type(v) ~= "table" then out[k] = v end end
	return out
end
local function Same(a)
	local b = Snapshot()
	for k, v in pairs(a) do if b[k] ~= v then return false, k end end
	for k in pairs(b) do if a[k] == nil then return false, k end end
	return true
end
local function Run(seconds, each)
	for _ = 1, math.floor(seconds / 0.05 + 0.5) do
		now = now + 0.05
		local due = {}
		for _, fn in pairs(loops) do due[#due + 1] = fn end
		for _, fn in ipairs(due) do fn(nil, 0.05) end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
		if each then each() end
	end
end

local db, look = ns.db, ns.atmosphereDemoLook
Check(look ~= nil, "the demos are there")
if not look then os.exit(1) end
local alpha = 1
local window = CreateFrame("Frame")
window.SetAlpha = function(_, a) alpha = a end
window.GetAlpha = function() return alpha end
local function Eye(key) return ns.MakeDemoEye(CreateFrame("Button"), key, { notice = true, hide = true, fade = function() return window end }) end
local function Click(frame) frame:GetScript("OnClick")(frame) end
local function Darkest() return math.min(look.top[1], look.top[2], look.top[3], look.bottom[1], look.bottom[2], look.bottom[3]) end

db.vignette, db.vignetteStrength, db.innGlow, db.innGlowAmount, db.depthOfField, db.dofScale = true, 0.1, true, 0.02, true, 0
db.screenEffectsPage, db.visualEffects = true, true
for _, each in ipairs({ { "atmoTime", 5 }, { "atmoZones", 5 }, { "atmoColor", 5 }, { "atmoWeather", 3 }, { "screenEffects", 3 },
	{ "atmoAudio", 3 } }) do
	local key, count = each[1], each[2]
	Check(ns.ShowMeAvailable(key), key .. ": a demo here")
	local label, line = ns.DemoInfo(key)
	Check(label ~= nil and line ~= nil, key .. ": named", label)
	local eye, was, seen, peak = Eye(key), Snapshot(), {}, { drawn = 0 }
	Click(eye)
	local notice = ns.DemoNotice()
	Check(ns.ShowMeRunning(key) and notice:IsShown() and alpha == 0, key .. ": plays, the notice up, the window all the way out", alpha)
	Check(ns.effectsDemo ~= nil and next(ns.effectsDemo) == nil, key .. ": the real effects are out meanwhile")
	local list = ns.DemoSteps[key]()
	Check(#list == count, key .. ": its steps", #list)
	local named = true
	for i, step in ipairs(list) do named = named and notice.steps[i]:GetText() == step.name and step.name ~= "" end
	Check(named, key .. ": each step named on the notice")
	local step = ns.DemoNoticeStep
	ns.DemoNoticeStep = function(i, words) seen[#seen + 1] = i .. " " .. words return step(i, words) end
	local total, started = 0, now
	for _, s in ipairs(list) do total = total + s.sec end
	Run(total + 1, function()
		if ns.ShowMeRunning(key) then
			peak.ended = now
			if key == "atmoAudio" then peak.drawn = math.max(peak.drawn, tonumber(cvars.Sound_MusicVolume)) return end
			peak.drawn = math.max(peak.drawn, 1 - Darkest(), look.lightTop[1], look.vignette, look.haze, look.frost, look.rain)
			for _, k in ipairs({ "vignette", "glow", "haze", "frost", "rain", "flash", "sand" }) do peak[k] = math.max(peak[k] or 0, look[k]) end
		end
	end)
	ns.DemoNoticeStep = step
	Check(not ns.ShowMeRunning(key) and Near(math.min(1, (peak.ended - started) / total), 1) and alpha == 1 and not notice:IsShown(),
		key .. ": ends by itself, the window back", peak.ended - started .. " of " .. total)
	Check(ns.effectsDemo == nil, key .. ": the real effects are let back")
	local order, last = true, 0
	for _, s in ipairs(seen) do local i = tonumber(s:match("^%d+")) order = order and i >= last last = i end
	Check(order and last == count, key .. ": every step lit in turn", table.concat(seen, ", "))
	Check(peak.drawn > 0.1, key .. ": it shows", peak.drawn)
	local same, which = Same(was)
	Check(same, key .. ": no setting changed", which)
	if key == "screenEffects" then
		Check(Near(peak.vignette, 0.7) and Near(peak.glow, 0.3) and Near(peak.haze, 0.8), "Screen Effects: each shown strong")
		local all = table.concat(seen, ",")
		Check(all:find("1 Yours: 10%%") and all:find("2 Yours: 2%%") and all:find("3 Yours: off"), "Screen Effects: each named as yours at its end", all)
	elseif key == "atmoWeather" then
		Check(Near(peak.rain, 0.6) and Near(peak.frost, 0.7) and peak.flash > 0.3, "Weather: rain, a flash and frost all show")
		local sand = ns.atmosphereDemoSand
		Check(Near(peak.sand, 1) and sand and #sand > 0, "Weather: the sandstorm has blowing sand, not its color alone", peak.sand)
		if sand then
			local line, x, moved = sand[1], nil, 0
			local Set = line.SetPoint
			line.SetPoint = function(self, point, to, from, at, y)
				if x and at ~= x then moved = moved + 1 end
				x = at
				return Set(self, point, to, from, at, y)
			end
			Click(eye)
			Run(3)
			Check(moved == 0 and not line:IsShown(), "Weather: no sand in the rain")
			Run(6.5)
			Check(moved > 10 and line:IsShown(), "Weather: the sand blows", moved)
			ns.StopShowMe()
			Click(eye)
			Run(1)
			Check(not line:IsShown(), "Weather: stopped in the sandstorm, played again: no sand left over in the rain")
			ns.StopShowMe()
			line.SetPoint = nil
		end
	elseif key == "atmoAudio" then
		Check(Near(peak.drawn, 0.4), "Audio: up to your own volume, no further", peak.drawn)
		Check(cvars.Sound_EnableMusic == "0" and cvars.Sound_MusicVolume == "0.4", "Audio, music off: off again, your volume back")
	end
end

-- At the end of a step of Screen Effects: yours exactly, a stronger one of yours never shown weaker first.
db.vignetteStrength = 0.9
Click(Eye("screenEffects"))
Run(1.9)
Check(Near(look.vignette, 0.9), "Screen Effects: yours past strong: strong is yours", look.vignette)
ns.StopShowMe()
db.vignetteStrength, db.screenEffectsPage = 0.1, false
Check(ns.ShowMeBlocked("screenEffects", true) == nil, "Screen Effects: plays with the page off too")
Click(Eye("screenEffects"))
Run(3.4)
Check(Near(look.vignette, 0) and ns.DemoNotice().says:GetText() == "Yours: off", "Screen Effects, its page off: ends at none")
ns.StopShowMe()
Check(alpha == 1, "Stop: the window back")
db.screenEffectsPage = true

-- Audio with your own music on: down to none, back up to yours; and stopped halfway.
cvars.Sound_EnableMusic, writes = "1", 0
Click(Eye("atmoAudio"))
Run(1.2)
Check(tonumber(cvars.Sound_MusicVolume) == 0, "Audio, your music on: down to none first", cvars.Sound_MusicVolume)
Run(5)
Check(Near(tonumber(cvars.Sound_MusicVolume), 0.4), "Audio, your music on: back up", cvars.Sound_MusicVolume)
Run(6)
Check(cvars.Sound_EnableMusic == "1" and cvars.Sound_MusicVolume == "0.4" and not ns.ShowMeRunning("atmoAudio"), "Audio, your music on: as it was after")
Check(writes < 220, "Audio: the game's setting written only as it moves", writes)
Click(Eye("atmoAudio"))
Run(1.2)
ns.StopShowMe()
Check(cvars.Sound_EnableMusic == "1" and cvars.Sound_MusicVolume == "0.4" and next(db.savedCVars) == nil, "Audio stopped halfway: as it was, nothing left saved")
cvars.Sound_MusicVolume = "0"
Click(Eye("atmoAudio"))
Run(1)
Check(ns.DemoNotice().says:GetText() == "Your music is at 0", "Audio at volume 0: it says so", ns.DemoNotice().says:GetText())
ns.StopShowMe()
Check(cvars.Sound_MusicVolume == "0", "Audio at volume 0: still 0")
cvars.Sound_MusicVolume = "0.4"
local managing = ns.music.managing
ns.music.managing = true
Check(ns.ShowMeBlocked("atmoAudio", true) ~= nil, "Audio: greyed while CineMode has the music")
ns.music.managing = managing

-- The bars, with no steps: the notice's plain line again after one with steps.
Click(Eye("bars"))
local notice = ns.DemoNotice()
Check(ns.ShowMeRunning("bars") and alpha == 0 and notice.line:IsShown() and not notice.steps[1]:IsShown() and not notice.says:IsShown(),
	"Letterbox: the window out, its plain line, no steps left over")
ns.StopShowMe()
-- (The welcome window's: faint, not gone.)
ns.ShowMe("bars", window, true, nil, true)
Check(Near(alpha, 0.3), "the welcome window still only fades", alpha)
ns.StopShowMe()

print(fails == 0 and "ALL PASS" or ("FAILED: " .. fails))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
