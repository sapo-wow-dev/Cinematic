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
ct.AddMessage = function(_, message) text:SetText(message) end
ct:SetScript("OnEvent", function(self, event)
	if event == "COMBAT_TEXT_UPDATE" and drawing then self:AddMessage("+120", nil, 0.1, 1, 0.1) end
end)
ct:RegisterEvent("COMBAT_TEXT_UPDATE")
-- luacheck: pop

local function Tick(seconds)
	for _ = 1, math.floor((seconds or 0.1) / 0.1 + 0.5) do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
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
local function Start() ns.TestKitRun("selftextstyle") end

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
local done = Has("DONE: ")
Check("DONE: all pass", done and done:find("4 pass, 0 fail", 1, true) ~= nil, done)
Check("your settings back", db.styleGeneral == false and db.selfTextStyle == false and db.selfTextSide == "over"
	and db.selfText_damageColor == beforeColor and db.selfTextBy == beforeBy)
Check("CineMode back", cine == true)
Check("the game's frame as it was", ct._alpha == 1)
Check("no Lua error", not Has("Lua error"))
-- (Each shot in its own second, so each is its own file.)
local seconds = {}
local apart = #shots == 3
for _, second in ipairs(shots) do
	if seconds[second] then apart = false end
	seconds[second] = true
end
Check("three screenshots, each its own second", apart, table.concat(shots, " "))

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
