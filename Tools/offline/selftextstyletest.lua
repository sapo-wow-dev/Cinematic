-- /cine debug selftextstyle (Dev/SelfTextStyleTest.lua, a kit test), offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/selftextstyletest.lua < /dev/null
-- One run, one thing to do: the kit starts it, the page goes on and CineMode
-- off, steps 1-2 draw samples by themselves, step 3 waits (no time limit) for
-- one message from the game, step 4 gives the game's back, every step gets a
-- verdict, each screenshot its own second, your settings and CineMode come
-- back; typed again it stops. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 213
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local now = 100
GetTime = function() return now end
local timers, tickers = {}, {}
C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
hooksecurefunc = function(obj, name, fn)
	if type(obj) == "string" then obj, name, fn = _G, obj, name end
	local old = obj[name]
	obj[name] = function(...)
		local a, b, c, d = old(...)
		fn(...)
		return a, b, c, d
	end
end
local shots = {}
Screenshot = function() shots[#shots + 1] = math.floor(now) end
local cine = true
ns.IsCineModeOn = function() return cine end
_G.Cinematic_ToggleCineMode = function() cine = not cine end
local box = ""
ns.PadTestBox = function(text, sub) box = tostring(text) .. " | " .. tostring(sub) end
ns.PadTestBoxHide = function() end
local ct = CreateFrame("Frame")
ct._alpha = 1
ct.SetAlpha = function(self, a) self._alpha = a end
ct.GetAlpha = function(self) return self._alpha end
_G.CombatText = ct
local text = ct:CreateFontString()
text.GetTextColor = function() return 1, 0.1, 0.1 end
-- (As the game draws, Blizzard_CombatText: its OnEvent calls AddMessage, which
-- sets a line's words, then its color. Audit 2026-12-03: this stand-in set the
-- line's words with no AddMessage, which the game never does.)
local drawing = false
-- (Step 6, the mirror: the game's own new texts as its AddMessage leaves them,
-- their place secret, and its OnUpdate.)
local SECRET = {}
issecretvalue = function(v) return SECRET[v] == true end
local function Standard(frame, value)
	local t = value.scrollTime / 1.9
	return value.startX, value.startY + (value.endY - frame.textLocations.startY) * t
end
ct.textLocations = { startX = 0, startY = 384, endX = 0, endY = 609 }
ct.textSpacing, ct.textOffsetMax, ct.scrollFunction = 10, 130, Standard
ct.activeFontStrings = {}
_G.CombatTextConstants = { NumCombatTextLines = 20, MessageScrollSpeed = 1.9, MessageFadeOutTime = 1.3,
	MessageHeight = 25, CriticalHitMaxHeight = 60, CriticalHitMinHeight = 30, CriticalHitScaleTime = 0.05,
	CriticalHitShrinkTime = 0.2 }
_G.CombatTextFont = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 25, "" end }
ct.AddMessage = function(self, message, scroll, _, _, _, displayType)
	text:SetText(message)
	local y = {}
	SECRET[y] = true
	table.insert(self.activeFontStrings, { scrollTime = 0, startX = 0, startY = y, xDir = 1, scrollFunction = scroll,
		endY = displayType == "crit" and 384 or 609, isCrit = displayType == "crit" and 1 or nil })
end
ct:SetScript("OnUpdate", function(self, elapsed)
	for index = #self.activeFontStrings, 1, -1 do
		local t = self.activeFontStrings[index]
		t.scrollTime = t.scrollTime + elapsed
		if t.scrollTime >= 1.9 then table.remove(self.activeFontStrings, index) end
	end
end)
local critNext = false
ct:SetScript("OnEvent", function(self, event)
	if event == "COMBAT_TEXT_UPDATE" and drawing then
		self:AddMessage("+120", Standard, 0.1, 1, 0.1, critNext and "crit" or nil)
	end
end)
ct:RegisterEvent("COMBAT_TEXT_UPDATE")
-- (Alpha, as the game: a frame's own times its parents'; the twin's frame is 0.)
local W = wow.Methods
W.SetAlpha = function(self, a) rawset(self, "_a", a) end
W.GetAlpha = function(self) return rawget(self, "_a") or 1 end
W.GetEffectiveAlpha = function(self)
	-- (As Forever: a FontString has none, rule forever.fontstring.no-effective-alpha, q3f7e.)
	if rawget(self, "_kind") == "FontString" then error("attempt to call a nil value (GetEffectiveAlpha)") end
	local alpha, at = 1, self
	while type(at) == "table" do
		alpha = alpha * (rawget(at, "_a") or 1)
		at = rawget(at, "_parent")
	end
	return alpha
end
-- luacheck: pop

local function Tick(seconds)
	for _ = 1, math.floor((seconds or 0.1) / 0.1 + 0.5) do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		ct:GetScript("OnUpdate")(ct, 0.1)
		for _, frame in ipairs(ns.selfTextFrames) do
			local update = frame._scripts.OnUpdate
			if update and frame._shown then pcall(update, frame, 0.1) end
		end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
-- (A run that turns CineMode off waits 1.5 s before its first step, for your
-- game settings to come back, Dev/TestKit.lua since 48cec31c: passed here.)
do
	local Run = ns.TestKitRun
	ns.TestKitRun = function(...)
		local was, started = cine, Run(...)
		if was and not cine then Tick(1.6) end
		return started
	end
end
local function Has(want)
	for _, line in ipairs(CinematicDB.selfTextStyleLog or {}) do if line:find(want, 1, true) then return line end end
end
-- The game's own message: its event, its text drawn.
local function Message()
	drawing = true
	wow.Fire("COMBAT_TEXT_UPDATE", "HEAL")
	drawing = false
	Tick(0.3)
end
-- (The kit, not the old start function; Slash.lua's old branch catches the
-- command till it's gone, so through the kit's own entry.)
-- (Steps 1-4 and 6 by name: 7 combopair and 8 comboreal, added 2026-12-16, judge the real layout and the
-- game's own combo texts, which this stand-in has neither of; they ask for the Follow HUD row here, as they should.)
local function Start() ns.TestKitRun("selftextstyle samples looks real games mirror") end

Check("the old start function is gone", ns.SelfTextStyleTest == nil)
Check("a kit test", ns.TestKit.Has("selftextstyle") ~= nil)

local db = ns.db
db.styleGeneral, db.selfTextStyle, db.selfTextSide = false, false, "over"
local beforeColor, beforeBy = db.selfText_damageColor, db.selfTextBy
Start()
Tick(0.5)
Check("CineMode off", cine == false)
Check("page on for the run", db.styleGeneral == true and db.selfTextStyle == true)
Tick(6)
Check("verdict 1: samples drawn", Has("verdict PASS samples: 6 of 6 drawn") ~= nil)
Tick(6)
Check("verdict 2: looks drawn", Has("verdict PASS looks: 6 of 6 drawn") ~= nil)
Check("step 3 asks for one heal or hit", box:find("HEAL YOURSELF ONCE", 1, true) ~= nil, box)
Check("the game's hidden while waiting", ct._alpha == 0)
Tick(30)
Check("no time limit: still waiting", box:find("HEAL YOURSELF ONCE", 1, true) ~= nil and not Has("verdict PASS real"))
Message()
Tick(4)
Check("verdict 3: the real one copied", Has("verdict PASS real: 1 copied, 1 shown, the game's hidden true") ~= nil)
Check("verdict 3: named by its event, in the game's color",
	Has("hooked true, with no event 0, color game 0.10 1.00 0.10 ours 0.10 1.00 0.10 (tap true)") ~= nil,
	Has("verdict") and Has("real:"))
Tick(3)
Check("verdict 4: the game's back", Has("verdict PASS games:") ~= nil)
-- 6, the mirror (5 is proven, left out): a message, then a crit.
Check("step 6 asks for a fight", box:find("FIGHT A MOB", 1, true) ~= nil, box)
Check("step 6: the game's own shown beside ours", ct._alpha == 1 and ns.selfTextGameShown == true, ct._alpha)
Message()
Check("step 6: mirrored at once", #ns.SelfTextMirrorBoard.live >= 1, #ns.SelfTextMirrorBoard.live)
Tick(4)
Check("step 6 waits for a crit", box:find("CRIT", 1, true) ~= nil, box)
critNext = true
Message()
critNext = false
Tick(8)
Check("verdict 6: mirrored, a crit, the twin unseen", Has("verdict PASS mirror: mirrored ") ~= nil, Has("mirror:"))
Check("the test's flag cleared", ns.selfTextGameShown == nil)
local done = Has("DONE: ")
Check("DONE: all pass", done and done:find("5 pass, 0 fail", 1, true) ~= nil, done)
Check("your settings back", db.styleGeneral == false and db.selfTextStyle == false and db.selfTextSide == "over"
	and db.selfText_damageColor == beforeColor and db.selfTextBy == beforeBy)
Check("CineMode back", cine == true)
Check("the game's frame as it was", ct._alpha == 1)
Check("no Lua error", not Has("Lua error"))
-- (Each shot in its own second, so each is its own file.)
local seconds = {}
local apart = #shots == 7 -- (steps 1-3 one each, the mirror four)
for _, second in ipairs(shots) do
	if seconds[second] then apart = false end
	seconds[second] = true
end
Check("seven screenshots, each its own second", apart, table.concat(shots, " "))

-- An error during a step: that step FAILs.
Start()
Tick(1)
ns.Log("deverror", "boom")
Tick(5)
Check("an error fails its step", Has("verdict FAIL samples: ERRORS 1 (first: boom)") ~= nil)
Start()
Tick(0.5)
Check("stopped", Has("STOPPED") ~= nil or box:find("STOPPED", 1, true) ~= nil, box)
Check("settings back after a stop", db.selfTextStyle == false and cine == true and ct._alpha == 1)

for _, warning in ipairs(wow.warnings) do
	if warning:find("SelfText", 1, true) then Check("load: " .. warning, false) end
end
if fails > 0 then for _, line in ipairs(CinematicDB.selfTextStyleLog or {}) do print("  log: " .. line) end end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
