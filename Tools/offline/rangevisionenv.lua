-- The game stood in for Range Vision's offline checks (Tools/offline/
-- rangelookssnap.lua, rangevisionevents.lua): Cinematic's files loaded, a
-- target, its range answers, a clock (GetTime) with C_Timer driven by it,
-- the game's range-check event (SPELL_RANGE_CHECK_UPDATE) when wanted, the
-- game's CreateColor (a table of ColorMixin's 14 methods: its garbage is
-- real), and every frame call the looks make kept on the frame, to read
-- back what's on screen. (Built for Range Vision's cost work, 2026-12-02.)
-- luacheck: push ignore 111 112 113 121 122 143
package.path = "Tools/offline/?.lua;" .. package.path
local env = {}
local client = arg and arg[1] or "forever"
env.client = client
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
env.wow = wow

-- The clock and timers (wow.lua's never fire).
env.now = 100
GetTime = function() return env.now end
-- (Only Range Vision's own timers run: the rest of Cinematic's never fire,
-- as with wow.lua's.)
local timers = {}
-- (The caller past the profiler's timer, Modules.lua's ns.TimedFile, which
-- Range Vision's files call C_Timer through since 2a418e08: a tail call
-- there, so its frame shows as "=(tail call)".)
local function Ours()
	for level = 3, 6 do
		local info = debug.getinfo(level, "S")
		local source = info and type(info.source) == "string" and info.source or ""
		if not source:find("Modules.lua", 1, true) and source ~= "=(tail call)" then
			return source:find("Visions[/\\]Range") ~= nil
		end
	end
	return false
end
local function Dead() local t = {} function t.Cancel() end function t.IsCancelled() return true end return t end
C_Timer = {
	After = function(seconds, fn)
		if Ours() then timers[#timers + 1] = { at = env.now + math.max(0, seconds or 0), fn = fn } end
	end,
	NewTicker = function(seconds, fn)
		if not Ours() then return Dead() end
		local ticker = { every = seconds, fn = fn, at = env.now + seconds, ticker = true }
		function ticker:Cancel() self.cancelled = true end
		function ticker:IsCancelled() return self.cancelled == true end
		timers[#timers + 1] = ticker
		return ticker
	end,
	NewTimer = function(seconds, fn)
		if not Ours() then return Dead() end
		local timer = { at = env.now + seconds, fn = fn }
		function timer:Cancel() self.cancelled = true end
		timers[#timers + 1] = timer
		return timer
	end,
}
env.ticks = 0
env.timers = timers
function env.FireTimers()
	local i = 1
	while i <= #timers do
		local t = timers[i]
		if t.cancelled then
			table.remove(timers, i)
		elseif t.at <= env.now + 1e-9 then
			if t.ticker then
				t.at = t.at + t.every
				env.ticks = env.ticks + 1
				t.fn(t)
				i = i + 1
			else
				table.remove(timers, i)
				t.fn()
			end
		else
			i = i + 1
		end
	end
end
function env.LiveTickers()
	local n = 0
	for _, t in ipairs(timers) do if t.ticker and not t.cancelled then n = n + 1 end end
	return n
end

-- The game's CreateColor: a fresh table with ColorMixin's methods (14) and r, g, b, a.
local ColorMixin = {}
for i = 1, 12 do ColorMixin["Method" .. i] = function() end end
function ColorMixin:GetRGBA() return self.r, self.g, self.b, self.a end
function ColorMixin:SetRGBA(r, g, b, a) self.r, self.g, self.b, self.a = r, g, b, a end
CreateColor = function(r, g, b, a)
	local c = {}
	for k, v in pairs(ColorMixin) do c[k] = v end
	c:SetRGBA(r, g, b, a)
	return c
end

-- Every frame call the looks make, kept on the frame (env.record on), or just
-- its alpha (off: no garbage of our own, for the garbage checks). On from
-- the files' load with RANGE_ENV_RECORD = true set before this file runs:
-- frames made at load (the old code) and on first use (the new) then read
-- back the same.
env.record = rawget(_G, "RANGE_ENV_RECORD") == true
local M = wow.Methods
local function R(name, fn)
	M[name] = function(self, ...)
		if env.record then
			rawset(self, "_touched", true)
			fn(self, ...)
		end
	end
end
function M:SetAlpha(a) rawset(self, "_a", a) if env.record then rawset(self, "_touched", true) end end
function M:GetAlpha() return rawget(self, "_a") or 1 end
R("SetVertexColor", function(self, r, g, b, a) self._color = ("%.3f %.3f %.3f %s"):format(r, g, b, tostring(a and ("%.3f"):format(a))) end)
R("SetTextColor", function(self, r, g, b) self._color = ("%.3f %.3f %.3f"):format(r, g, b) end)
R("SetTexture", function(self, tex) self._tex = (tostring(tex):gsub("^.*\\", "")) end)
R("SetColorTexture", function(self, r, g, b, a) self._tex = ("color %.3f %.3f %.3f %.3f"):format(r, g, b, a) end)
R("SetTexCoord", function(self, ...) -- (tostring: a page's own cut may be a stub's)
	local parts = { ... }
	for i = 1, #parts do parts[i] = tostring(parts[i]) end
	self._coord = table.concat(parts, " ")
end)
R("SetSize", function(self, w, h) self._w, self._h = ("%.3f"):format(w), ("%.3f"):format(h) end)
R("SetWidth", function(self, w) self._w = ("%.3f"):format(w) end)
R("SetHeight", function(self, h) self._h = ("%.3f"):format(h) end)
R("SetRotation", function(self, a) self._rot = ("%.3f"):format(a) end)
R("SetBlendMode", function(self, mode) self._blend = mode end)
R("SetFont", function(self, font, size, flags) self._font = ("%s %s %s"):format(tostring(font), tostring(size), tostring(flags)) end)
R("ClearAllPoints", function(self) self._points = {} end)
env.names = {}
local function NameOf(frame)
	if frame == nil then return "parent" end
	if type(frame) == "string" then return frame end
	return env.names[frame] or rawget(frame, "_name") or "?"
end
R("SetPoint", function(self, point, rel, relPoint, x, y)
	self._points = self._points or {}
	if type(rel) == "number" then rel, relPoint, x, y = nil, nil, rel, relPoint end
	self._points[#self._points + 1] = ("%s>%s:%s %.3f,%.3f"):format(point, NameOf(rel), tostring(relPoint or point),
		x or 0, y or 0)
end)
R("SetAllPoints", function(self, rel) self._points = { "all>" .. NameOf(rel) } end)
R("SetGradient", function(self, orientation, from, to)
	local fr, fg, fb, fa = from:GetRGBA()
	local tr, tg, tb, ta = to:GetRGBA()
	self._gradient = ("%s %.3f %.3f %.3f %.3f > %.3f %.3f %.3f %.3f"):format(orientation, fr, fg, fb, fa, tr, tg, tb, ta)
end)
-- SetText: kept (wow.lua's) and noted.
local setText = M.SetText
function M:SetText(text) if env.record then rawset(self, "_touched", true) end return setText(self, text) end

-- Shown on screen: shown itself and every parent up, and not clear.
function env.Visible(region)
	local f = region
	while f do
		if rawget(f, "_shown") == false then return false end
		f = rawget(f, "_parent")
	end
	return (rawget(region, "_a") or 1) > 0.001
end
-- What a region shows, one line (only what's set on it).
function env.Describe(region)
	local parts = {}
	for _, k in ipairs({ "_tex", "_coord", "_color", "_gradient", "_w", "_h", "_rot", "_blend", "_font", "_text" }) do
		local v = rawget(region, k)
		if v ~= nil then parts[#parts + 1] = k:sub(2) .. "=" .. tostring(v) end
	end
	local a = rawget(region, "_a")
	parts[#parts + 1] = ("a=%.3f"):format(a or 1)
	local points = rawget(region, "_points")
	if points and #points > 0 then parts[#parts + 1] = "at=" .. table.concat(points, "; ") end
	return table.concat(parts, " ")
end

-- Cinematic's files.
-- (RANGE_ENV_TOC, set before this file runs: the player copy's Cinematic.toc, rangehintplayer.lua.)
local toc = rawget(_G, "RANGE_ENV_TOC") or "CinematicDev.toc"
local addonName = toc:match("([^/]+)%.toc$")
local ns = {}
env.ns = ns
for line in io.lines(toc) do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, addonName, ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", addonName)
wow.Fire("PLAYER_LOGIN")
env.startedOn = ns.db.handleRangeHint -- (as a new player has it: off)

-- The spells (a mage's: Frostbolt 30, Fireball 35, Fire Blast 20), the target, its answers.
local SPELLS = {
	[116] = { name = "Frostbolt", range = 30 }, [133] = { name = "Fireball", range = 35 },
	[2136] = { name = "Fire Blast", range = 20 },
}
local bars = { [1] = 116, [2] = 133, [3] = 2136 }
local target = { exists = false, dead = false }
env.target = target
env.bars, env.SPELLS = bars, SPELLS
local answer = {}
env.answer = answer
env.asked = 0
GetActionInfo = function(slot) if bars[slot] then return "spell", bars[slot] end end
C_Spell = {}
C_Spell.GetSpellInfo = function(id)
	local spell = SPELLS[id]
	if spell then return { name = spell.name, maxRange = spell.range, minRange = 0 } end
end
C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end
C_Spell.IsSpellHarmful = function(id) return SPELLS[id] ~= nil end
C_Spell.IsSpellHelpful = function() return false end
C_Spell.IsSpellInRange = function(id, unit)
	env.asked = env.asked + 1
	if unit == "target" and target.exists then return answer[id] end
end
UnitExists = function(unit) return unit == "target" and target.exists or unit == "player" end
UnitIsDeadOrGhost = function(unit) return unit == "target" and target.dead or false end
UnitCanAttack = function(_, unit) return unit == "target" and target.exists and not target.friend or false end
UnitIsFriend = function(_, unit) return unit == "player" or (unit == "target" and target.friend == true) end
UnitClass = function() return "Mage", "MAGE" end
UnitIsUnit = function(a, b) return a == b end
GetCursorPosition = function() return 600, 500 end
GetPlayerFacing = function() return 1 end
local plate = CreateFrame("Frame")
plate.UnitFrame = CreateFrame("Frame", nil, plate)
plate.UnitFrame.healthBar = CreateFrame("Frame", nil, plate.UnitFrame)
plate.UnitFrame.name = plate.UnitFrame:CreateFontString()
plate.UnitFrame.name.GetText = function() return "Gnarlpine Warrior" end
plate.UnitFrame.name.GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "OUTLINE" end
env.names[plate] = "plate"
env.names[plate.UnitFrame.healthBar] = "bar"
env.names[plate.UnitFrame.name] = "name"
env.names[UIParent] = "UIParent"
C_NamePlate = { GetNamePlateForUnit = function(unit) return unit == "target" and target.exists and plate or nil end }
local zoom = 0
CameraZoomOut = function(v) zoom = zoom + v end
CameraZoomIn = function(v) zoom = zoom - v end
GetCameraZoom = function() return 10 + zoom end
local cvars = { test_cameraTargetFocusEnemyEnable = "0", test_cameraTargetFocusEnemyStrengthYaw = "0.7",
	test_cameraTargetFocusEnemyStrengthPitch = "0.3", cameraFov = "90" }
env.cvars = cvars
GetCVar = function(name) return cvars[name] end
SetCVar = function(name, value) cvars[name] = tostring(value) end
-- luacheck: pop

-- (A real screen's height: the edge looks are shares of it.)
UIParent.GetHeight = function() return 768 end -- luacheck: ignore 122
env.RH, env.RL = ns.RangeHint, ns.RangeLooks
ns.db.outsideCineRange = true -- (Always, as a player from before: these run with CineMode off. rangecraftcine.lua has the other)
ns.db.handleRangeHint, ns.db.handleFrames = true, true
ns.RangeHintPickSpell(116) -- (Frostbolt 30: Fireball 35 counts as a step, Fire Blast 20 doesn't)
if env.RH then env.RH.frame:Show() end

-- Every look drawn as it was before 2026-12-25's better motion: the switches that came with it off (each one's its own on
-- Range Vision's page). For the checks that pin the older drawing; the new: rangemotion.lua.
function env.AsBefore()
	local list = { "rangeLookBracketsMotion", "rangeLookLetterboxMotion", "rangeLookReticleMotion", "rangeLookTrailMotion", "rangeLookVignetteMotion" }
	for key in pairs(ns.DEFAULTS) do
		if type(key) == "string" and key:find("^rangeLook%a+Arrive$") then list[#list + 1] = key end
	end
	for _, key in ipairs(list) do ns.DEFAULTS[key], ns.db[key] = false, false end
end

-- The game's range checks and their event (event mode): which spells have
-- them on, and the event sent for those whose answer changes (env.Answer).
env.checksOn = {}
function env.EventMode()
	C_Spell.EnableSpellRangeCheck = function(id, on) env.checksOn[id] = on and true or nil end -- luacheck: ignore 122
	if env.RH.SetEventMode then env.RH.SetEventMode(true) end
end
-- An answer changes: the event for it when its check is on (and quiet:
-- no event, as if the game missed it).
function env.Answer(id, value, quiet)
	local was = answer[id]
	answer[id] = value
	if not quiet and was ~= value and env.checksOn[id] and target.exists then
		wow.Fire("SPELL_RANGE_CHECK_UPDATE", id, value == true, value ~= nil)
	end
end
function env.Target(exists, dead, friend)
	target.exists, target.dead, target.friend = exists, dead or false, friend or false
	wow.Fire("PLAYER_TARGET_CHANGED")
	if exists then
		for id in pairs(env.checksOn) do
			wow.Fire("SPELL_RANGE_CHECK_UPDATE", id, answer[id] == true, answer[id] ~= nil)
		end
	end
end

-- Time passes, dt a frame: the timers, then the frames' OnUpdates (Range
-- Hint's, its motion's and the looks'), each only while its frame is shown,
-- as in the game.
local function Step(frame, dt)
	if not frame or not frame:IsShown() then return end
	local fn = frame:GetScript("OnUpdate")
	if fn then fn(frame, dt) end
end
function env.Run(seconds, dt)
	dt = dt or 0.05
	local t = 0
	while t < seconds - 1e-9 do
		env.now = env.now + dt
		env.FireTimers()
		Step(env.RH.frame, dt)
		Step(env.RH.motionFrame, dt)
		Step(env.RL.driver, dt)
		Step(env.ns.RangeMarksSlider and env.ns.RangeMarksSlider(), dt)
		t = t + dt
	end
end

-- The looks' frames by name (rig region: its look), for the checks.
function env.Regions()
	local F = env.RL.frames
	local list = {}
	local function Add(name, region, look)
		list[#list + 1] = { name = name, region = region, look = look }
		env.names[region] = name
		-- (A two-layer piece: its gold rim too, over it, ns.RangeArtPair.)
		local rim = rawget(region, "rim")
		if rim then
			list[#list + 1] = { name = name .. "Rim", region = rim, look = look }
			env.names[rim] = name .. "Rim"
		end
	end
	Add("you", F.you, "frame")
	Add("plateHolder", F.plate, "frame")
	Add("edgeLayer", F.edge, "frame")
	Add("clickLayer", F.clickLayer, "frame")
	for i, t in ipairs(F.pips) do Add("pip" .. i, t, "rangeLookTrail") end
	for i, t in ipairs(F.ringsYou) do Add("ringYou" .. i, t, "rangeLookRippleYou") end
	for i, t in ipairs(F.retHooks) do Add("retHook" .. i, t, "rangeLookReticle") end
	Add("retDot", F.retDot, "rangeLookReticle")
	for i, t in ipairs(F.retRows) do Add("retRow" .. i, t, "rangeLookReticle") end
	Add("retGlint", F.retGlint, "rangeLookReticle")
	for i, t in ipairs(F.corners) do Add("corner" .. i, t, "rangeLookBrackets") end
	-- (The vignette since 2026-12-05: Warm edge, Focus pull, Top edge and One
	-- edge flash gone, the user's notes.)
	for _, part in ipairs({ "topLeft", "topRight", "bottomLeft", "bottomRight", "top", "bottom", "left", "right" }) do
		Add("vignette:" .. part, F.vignette[part], "rangeLookVignette")
	end
	Add("barTop", F.barTop, "rangeLookLetterbox")
	Add("barBottom", F.barBottom, "rangeLookLetterbox")
	Add("featherTop", F.featherTop, "rangeLookLetterbox")
	Add("featherBottom", F.featherBottom, "rangeLookLetterbox")
	-- (The line: beams of Lines since 2026-12-04; the sprites gone 2026-12-05.)
	for i, seg in ipairs(F.clickBeams or {}) do
		Add("beamGlow" .. i, seg.glow, "rangeLookClickLine")
		Add("beamCore" .. i, seg.core, "rangeLookClickLine")
	end
	Add("clickRing", F.clickRing, "rangeLookClickRing") -- (its own look and style since 2026-12-03)
	env.names[env.RH.frame] = "rangeHint"
	env.names[env.RH.mark] = "mark"
	return list
end

-- What's on screen now: one line per region shown, sorted.
function env.Snapshot()
	local lines = {}
	for _, each in ipairs(env.Regions()) do
		if each.look ~= "frame" and env.Visible(each.region) then
			lines[#lines + 1] = each.name .. ": " .. env.Describe(each.region)
		end
	end
	lines[#lines + 1] = ("mark: a=%.3f"):format(rawget(env.RH.mark, "_a") or 0)
	lines[#lines + 1] = ("camera: zoom %.2f, lean %s %s %s"):format(GetCameraZoom(),
		tostring(cvars.test_cameraTargetFocusEnemyEnable), tostring(cvars.test_cameraTargetFocusEnemyStrengthYaw),
		tostring(cvars.test_cameraTargetFocusEnemyStrengthPitch))
	table.sort(lines)
	return lines
end

-- Every look off, then the ones named on (names as ns.RANGE_LOOKS; a trail
-- with its shape: "rangeLookTrail:arc").
function env.Only(...)
	local db = ns.db
	db.rangeLookYou, db.rangeLookPlate, db.rangeLookEdge, db.rangeLookCamera = "none", "none", "none", "none"
	db.rangeLookClick, db.rangeLookClickRing, db.rangeLookSelfHighlight = "none", false, false
	db.rangeLookFrame = "none"
	for _, name in ipairs({ ... }) do
		local look, shape = name:match("^([^:]+):?(.*)$")
		ns.RangeLookSet(look, true, shape ~= "" and shape or nil)
	end
	ns.RangeLooksRefresh()
end

-- (These check the looks apart from Show for at least, 2026-12-12, which keeps
-- one up 1.5 s: at 0, gone as you cross, as before it. Its own: rangekeep.lua.)
for _, key in pairs(ns.RANGE_KEEP_KEY or {}) do ns.db[key] = 0 end

env.failed = 0
function env.Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. text)
	if not ok then env.failed = env.failed + 1 end
end
function env.Done(name)
	if env.failed > 0 then
		print(("%d FAILED %s"):format(env.failed, client))
		os.exit(1)
	end
	print(("ALL PASS %s %s"):format(client, name or ""))
end
return env
