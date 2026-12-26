-- A nameplate's fill after a full-color theme is left (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/platefullwhite.lua [forever|retail] < /dev/null
-- Audit 2026-11-22: a full-color texture (Sunset's) whitens the fill and puts
-- the bar's color on a strip under it. Going back, the fill's color came back
-- only while the strip showed, so a plate whose strip never got a color (its
-- color refused, a secret) stayed white. On a stand-in bar: whitened with its
-- strip refused, then the theme left: the game's color back on the fill; and
-- one whose strip did show, as before. PASS or FAIL per check.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- (The bench keeps no object hooks: one on a bar that takes them, run after each color set on it.)
local function Hears(bar, method, fn)
	if type(bar) == "table" and rawget(bar, "hears") and method == "SetStatusBarColor" then bar.hears[#bar.hears + 1] = fn return true end
end

-- (Full: a local of PlateHealthStyle.lua, found through the refresh's upvalues.)
local function Find(fn, name, depth, seen)
	if type(fn) ~= "function" or depth > 4 or seen[fn] then return nil end
	seen[fn] = true
	for i = 1, 60 do
		local upName, value = debug.getupvalue(fn, i)
		if not upName then break end
		if upName == name and type(value) == "function" then return value end
		local found = Find(value, name, depth + 1, seen)
		if found then return found end
	end
end
local Full = Find(ns.RefreshPlateHealthStyle, "Full", 0, {})
Check(client .. ": Full found", Full ~= nil)

-- A plate bar keeping its fill's color; its strip refuses a color (a secret).
local function Bar(refuse)
	local bar = wow.CreateFrame("StatusBar")
	local fill = { color = { 0.8, 0.1, 0.1 } }
	fill.SetVertexColor = function(_, r, g, b) fill.color = { r, g, b } end
	rawset(bar, "GetStatusBarTexture", function() return fill end)
	rawset(bar, "GetStatusBarColor", function() return 1, 1, 1 end) -- (Forever reads white)
	local create = bar.CreateTexture
	rawset(bar, "CreateTexture", function(self, ...)
		local strip = create(self, ...)
		rawset(strip, "SetVertexColor", function() if refuse then error("secret refused") end end)
		return strip
	end)
	bar.fill = fill
	return bar
end
local function Color(bar) return ("%.1f %.1f %.1f"):format(bar.fill.color[1], bar.fill.color[2], bar.fill.color[3]) end

if Full then
	for _, refuse in ipairs({ true, false }) do
		local label = refuse and "strip refused" or "strip shown"
		local bar = Bar(refuse)
		local state = { full = true, color = { 0.8, 0.1, 0.1 } }
		Full(bar, state, nil)
		Check(client .. ": " .. label .. ": fill whitened", Color(bar) == "1.0 1.0 1.0", Color(bar))
		state.full = false
		Full(bar, state, nil)
		Check(client .. ": " .. label .. ": the game's color back on the fill", Color(bar) == "0.8 0.1 0.1", Color(bar))
	end
end

-- A kind's own color and a Fades to, on and off, on a bar whose color reads back white (run q3924's shots, 2026-12-25:
-- the bars stayed white after). The game's own function gives the true one; refused (a secret, in a fight), no error.
local Tint
for _, fn in pairs({ ns.UpdatePlateParts, ns.RefreshTargetArrows, ns.PlateLooksChanged }) do Tint = Tint or Find(fn, "TintTarget", 0, {}) end
local Gradient = Find(ns.RefreshPlateHealthStyle, "Gradient", 0, {})
Check(client .. ": TintTarget and Gradient found", Tint ~= nil and Gradient ~= nil)
if Tint and Gradient then
	local function Plate(refuse)
		local bar, asked = wow.CreateFrame("StatusBar"), 0
		local fill = { color = { 0, 1, 0 } }
		fill.SetVertexColor = function(_, r, g, b) fill.color = { r, g, b } end
		fill.SetGradient = function(_, _, from) fill.color, fill.from = { 1, 1, 1 }, from end
		rawset(bar, "fill", fill)
		rawset(bar, "GetStatusBarTexture", function() return fill end)
		rawset(bar, "GetStatusBarColor", function() return 1, 1, 1 end)
		rawset(bar, "hears", {})
		rawset(bar, "SetStatusBarColor", function(self, r, g, b)
			fill.color = { r, g, b }
			for _, fn in ipairs(bar.hears) do fn(self, r, g, b) end
		end)
		local unitFrame = wow.CreateFrame("Frame")
		unitFrame.unit, unitFrame.healthBar = "nameplate1", bar
		_G.CompactUnitFrame_UpdateHealthColor = function(frame)
			asked = asked + 1
			if refuse then error("a secret compared") end
			frame.healthBar:SetStatusBarColor(0, 1, 0)
		end
		return { UnitFrame = unitFrame }, bar, function() return asked end
	end
	local was = ns.PlateKinds.Colour
	ns.PlateKinds.Colour = function() return 1, 0, 1 end
	local timers = {}
	local after, hook = ns.TimedAfter, ns.TimedHook
	ns.TimedHook = function(_, bar, method, fn) Hears(bar, method, fn) end
	ns.TimedAfter = function(_, _, fn) timers[#timers + 1] = fn end
	local function Run() for _ = 1, 5 do local list = timers timers = {} for _, fn in ipairs(list) do fn() end end end
	for _, refuse in ipairs({ false, true }) do
		local plate, bar, asked = Plate(refuse)
		Tint(plate, 0, "nameplate1", { bar = "@kind" }, 1)
		if ns.plateTargetPaint then ns.plateTargetPaint.pending = false end
		Run()
		Check(client .. ": a kind's color on" .. (refuse and " (the game's refused)" or ""), Color(bar) == "1.0 0.0 1.0", Color(bar))
		Tint(plate, 0, "nameplate1", { bar = "@kind" }, 1)
		Run()
		Check(client .. ": ...the game asked once", asked() == 1, asked())
		Tint(plate, 0, "nameplate1", { bar = "@kind" }, 0)
		if not refuse then Check(client .. ": ...off: the bar's own color back", Color(bar) == "0.0 1.0 0.0", Color(bar)) end
	end
	ns.PlateKinds.Colour, ns.TimedAfter, ns.TimedHook = was, after, hook
	local plate, bar = Plate(false)
	local fade = ns.PlateKindFade
	ns.PlateKindFade = function() return { 1, 1, 1 } end
	local state = { unit = "nameplate1", unitFrame = plate.UnitFrame }
	-- (That file's own hooksecurefunc.)
	for i = 1, 40 do
		local name = debug.getupvalue(Gradient, i)
		if not name then break end
		if name == "hooksecurefunc" then debug.setupvalue(Gradient, i, Hears) end
		if name == "states" then select(2, debug.getupvalue(Gradient, i))[bar] = state end
	end
	local env = getfenv(Gradient)
	if rawget(env, "hooksecurefunc") then env.hooksecurefunc = Hears end
	for _, name in ipairs({ "Shade", "ColorSet" }) do
		local fn = Find(Gradient, name, 0, {})
		for i = 1, fn and 40 or 0 do
			local up, value = debug.getupvalue(fn, i)
			if not up then break end
			if up == "states" then value[bar] = state end
		end
	end
	Gradient(bar, state)
	Check(client .. ": Fades to on: from the bar's own color", bar.fill.from ~= nil and state.color and state.color[1] == 0 and state.color[2] == 1)
	ns.PlateKindFade = function() end
	Gradient(bar, state)
	Check(client .. ": ...off: its own color back", Color(bar) == "0.0 1.0 0.0", Color(bar))
	ns.PlateKindFade = fade
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
