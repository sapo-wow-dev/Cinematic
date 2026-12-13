-- Two in-game steps dry-run on stand-ins, so a run isn't spent on a mistake in
-- them (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/suitetextkit.lua < /dev/null
--  * /cine debug dlprocs timers: DaylightUI's battleground timers, its sample
--    made and tweened as its own code does;
--  * /cine debug flareui text: FlareUI's scrolling combat text against Text
--    on You, the fight's messages sent to whichever is listening;
--  * /cine debug flareui quiet: CineMode's Hide combat text out of combat, its
--    page switch and the Calm Timer as they start.
-- Each ends DONE with no FAIL, and puts everything it changed back; with the
-- thing it's there to catch broken, it FAILs. Only the pieces the steps ask
-- for are stood in: the fades themselves are daylightuitimers.lua's, the
-- picks selftextstyle.lua's. Forever only, where both addons run.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

-- (With our Quality of Life part loaded, as the texton step's Reload brings it.)
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
local now = 100
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local each -- (what the stand-ins do as time passes)
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.05
		if each then each() end
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for i = #tickers, 1, -1 do
			local t = tickers[i]
			if t.cancelled then
				table.remove(tickers, i)
			elseif t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
local fighting = false
InCombatLockdown = function() return fighting end
UnitAffectingCombat = function() return fighting end
IsMounted = function() return false end
Screenshot = function() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
local db = ns.db

local function Alpha(frame)
	frame._alpha, frame._shown = 1, true
	frame.SetAlpha = function(self, a) self._alpha = a end
	frame.GetAlpha = function(self) return self._alpha end
	frame.GetEffectiveAlpha = frame.GetAlpha
	frame.Show = function(self) self._shown = true end
	frame.Hide = function(self) self._shown = false end
	frame.IsShown = function(self) return self._shown end
	return frame
end

-- One run of some steps; its FAIL lines and whether it ended DONE.
local function Play(cmd, key, words, seconds)
	CinematicDB[key .. "Log"] = nil
	ns.TestKitRun(cmd .. " " .. words)
	Advance(seconds)
	local log, bad, done = CinematicDB[key .. "Log"] or {}, 0, false
	for _, line in ipairs(log) do
		-- (Its own count, on its DONE line; none there: unread, a fail.)
		if line:find("DONE", 1, true) then bad, done = tonumber(line:match("(%d+) fail")) or -1, true end
	end
	if not done then ns.TestKitRun(cmd) end -- (stuck: typed again, it stops)
	return bad, done, log
end
local function Judge(name, bad, done, log)
	Check(name .. ": ends DONE", done)
	Check(name .. ": no FAIL", bad == 0, bad)
	if not done or bad ~= 0 then for _, line in ipairs(log) do print("    " .. line) end end
end

-- DaylightUI's timers -------------------------------------------------------
do
	local strip = Alpha(CreateFrame("Frame", "DaylightUIBgTimers"))
	strip._shown = false
	_G.DaylightUIBgTimers = strip
	local faded, force = false, nil
	local mod = { enabled = true, db = { bgTimers = false } }
	local dui = { testMode = false }
	local breaks = false -- (true: our fade doesn't hold through its tween)
	local function Draw(own)
		strip._alpha = (faded and force == "hide" and not breaks) and 0 or own
	end
	local function Update()
		strip._shown = mod.db.bgTimers == true and dui.testMode == true
		Draw(1)
	end
	mod.OnSettingChanged = Update
	dui.GetModule = function(_, name) return name == "QoL" and mod or nil end
	dui.SetTestMode = function(on) dui.testMode = on Update() return on end
	dui.DB = { Root = function() return {} end, Active = function() return { modules = { QoL = mod.db } } end }
	_G.DaylightUI = dui
	ns.IsFaded = function(frame) return frame == strip and faded end
	ns.SetAddonFramesOn = function(key, on) db.addonFrames[key] = on faded = on Draw(1) end
	ns.RemoveGroupFrames = function() faded = false Draw(1) end
	ns.RefreshFrameForce = function() force = db.frameForce["addon:dlBgTimers"] Draw(1) end
	Judge("dlprocs timers", Play("dlprocs", "dlProcsTest", "timers", 40))
	Check("dlprocs timers: DaylightUI's setting, its test mode, the row and its key back",
		mod.db.bgTimers == false and dui.testMode == false and db.addonFrames.dlBgTimers == nil
		and db.frameForce["addon:dlBgTimers"] == nil and not faded)
	breaks = true
	local bad = Play("dlprocs", "dlProcsTest", "timers", 40)
	Check("dlprocs timers: a fade that doesn't hold FAILs", bad == 2, bad)
	_G.DaylightUI = false
end

-- FlareUI's combat text -----------------------------------------------------
do
	local ct = Alpha(CreateFrame("Frame"))
	ct._shown = false
	_G.CombatText = ct
	local boxes = {}
	for _, key in ipairs({ "damage", "healing", "other" }) do
		local box = Alpha(CreateFrame("Frame", "FlareUI_ScrollingText_" .. key))
		box.lines = {}
		_G["FlareUI_ScrollingText_" .. key] = box
		boxes[#boxes + 1] = box
	end
	local tweaks = { enabled = true, scrollingText = true }
	local floating = "1"
	C_CVar.GetCVar = function(name) return name == "enableFloatingCombatText" and floating or nil end
	_G.FlareUI = { db = { profile = { tweaks = tweaks } }, ScrollingText = { Live = function() return floating == "1" end } }
	ns.AddonUp = function(name) return name == "FlareUI" end
	local pick = "theirs"
	local row = { key = "style:selftext", addon = "FlareUI", id = "FlareUI:style:selftext" }
	ns.CONFLICTS[#ns.CONFLICTS + 1] = row
	ns.ConflictPick = function() return pick end
	ns.SelfTextBy = function() return pick == "ours" and "ours" or "game" end
	local draws = true -- (false: the game's frame stays hidden, so nothing to copy)
	ns.SetConflictPick = function(_, to)
		pick = to
		ct._shown, ct._alpha = to == "ours" and draws, to == "ours" and 0 or 1
		for _, box in ipairs(boxes) do box._alpha = to == "ours" and 0 or 1 end
	end
	ns.RefreshSelfTextStyle = function() end
	ns.UpdateConflictHolds = function() end
	ns.SelfTextStats = { copied = 0, shown = 0 }
	-- The fight: starts 3 s in, a hit on you each second, over 15 s later.
	local counters, start, hit = {}, nil, 0
	local fought, quiets = -1000, true -- (quiets false: CineMode's option doesn't reach the game's setting)
	local Make = CreateFrame
	CreateFrame = function(...)
		local frame = Make(...)
		local Register = frame.RegisterEvent
		frame.RegisterEvent = function(self, event, ...)
			self._events = self._events or {}
			self._events[event] = true
			counters[#counters + 1] = self
			return Register and Register(self, event, ...)
		end
		frame.UnregisterAllEvents = function(self) self._events = nil end
		return frame
	end
	local function Send(event)
		for i = 1, #counters do
			local frame = counters[i]
			if frame._events and frame._events[event] then
				local fn = frame:GetScript("OnEvent")
				if fn then fn(frame, event, "DAMAGE") end
			end
		end
	end
	each = function()
		start = start or now
		local at = now - start
		local was = fighting
		fighting = at > 3 and at < 18
		if was and not fighting then Send("PLAYER_REGEN_ENABLED") end
		if fighting and now - hit >= 1 then
			hit = now
			Send("COMBAT_TEXT_UPDATE")
			boxes[1].lines[1] = {}
			if pick == "ours" and ct._shown then ns.SelfTextStats.shown = ns.SelfTextStats.shown + 1 end
		end
		-- (As Effects.lua has it: the option through its page's switch, and not
		-- till the Calm Timer is out. Run q0129 failed on both.)
		if fighting then fought = now end
		floating = quiets and cine and ns.Setting("hideCombatText") and not fighting
			and now - fought >= db.calmTime and "0" or "1"
	end
	db.calmTime, db.handleQuality = 60, false -- (as they start)
	Judge("flareui text", Play("flareui", "flareUISupportTest", "text", 60))
	start = -1000 -- (no fight: just after the one above)
	Judge("flareui quiet", Play("flareui", "flareUISupportTest", "quiet", 40))
	Check("flareui quiet: the Calm Timer, the page switch and CineMode back",
		db.calmTime == 60 and db.handleQuality == false and cine == false)
	local ModuleLoaded = ns.ModuleLoaded
	ns.ModuleLoaded = function(name) return name ~= "qol" and ModuleLoaded(name) end
	CinematicDB.loadQoL = false
	local out = Play("flareui", "flareUISupportTest", "quiet", 40)
	Check("flareui quiet: Quality of Life left out, it says so at once", out == 1, out)
	Play("flareui", "flareUISupportTest", "texton", 5) -- (stopped at its Reload)
	Check("flareui texton: stopped at its Reload, Quality of Life left out as it was", CinematicDB.loadQoL == false,
		CinematicDB.loadQoL)
	CinematicDB.loadQoL, ns.ModuleLoaded = true, ModuleLoaded
	quiets = false
	local loud = Play("flareui", "flareUISupportTest", "quiet", 40)
	Check("flareui quiet: the game's text staying on FAILs", loud == 1, loud)
	Check("flareui text: CineMode and the pick back, FlareUI's switch left on", cine == false
		and (ns.GetDB().conflictPicks or {})[row.id] == nil and tweaks.scrollingText == true)
	draws, start, hit = false, nil, 0
	local bad, done = Play("flareui", "flareUISupportTest", "text", 60)
	Check("flareui text: Ours with nothing to copy FAILs, and still ends", bad == 2 and done, bad)
	each = nil
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
