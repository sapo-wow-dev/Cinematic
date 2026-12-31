-- The game's brightness settings in /cine log (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/brightnesslog.lua < /dev/null
-- The setup summary (ns.SetupSummary, Diagnostics.lua) lists the brightness, contrast,
-- gamma, glow and HDR settings that aren't at the game's default, and only those.
-- For a player's "why is my Redridge so bright with CineMode off" (2026-12-31).
-- (Optional first argument: another .toc to load, to run it on older code.)
local Kit = dofile("Tools/offline/checkkit.lua")
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	C_AddOns = C_AddOns or {}
	C_AddOns.GetNumAddOns = function() return 0 end
end)

local DEFAULTS = { Brightness = "50", Contrast = "50", Gamma = "1.0", ffxGlow = "1", HDROutput = "0",
	useHDRPeakBrightness = "0", HDRPeakBrightness = "400", HDRFactor = "2", useHDRBrightness = "0",
	HDRBrightness = "203" }
local now = {}
local wasGet = GetCVar
C_CVar = C_CVar or {}
local wasDefault = C_CVar.GetCVarDefault
GetCVar = function(name)
	if DEFAULTS[name] == nil then return wasGet(name) end
	if now[name] == "missing" then return nil end
	if now[name] == "error" then error("no such setting") end
	return now[name] or DEFAULTS[name]
end
C_CVar.GetCVarDefault = function(name)
	if DEFAULTS[name] then return DEFAULTS[name] end
	return wasDefault and wasDefault(name) or nil
end
-- luacheck: pop

local function Line(values)
	now = values
	local ok, summary = pcall(ns.SetupSummary)
	if not ok then return "summary failed: " .. tostring(summary) end
	return summary:match("game brightness settings changed: ([^\n]*)")
end

local line = Line({})
Kit.Check("all at default: no line", line == nil, line)
line = Line({ Gamma = "1", ffxGlow = "true", HDROutput = "false" })
Kit.Check("the same value written another way: no line", line == nil, line)
for cvar, default in pairs(DEFAULTS) do
	local other = default == "0" and "1" or "0"
	line = Line({ [cvar] = other })
	Kit.Check(cvar .. " changed: listed alone", line == ("%s=%s (default %s)"):format(cvar, other, default), line)
end
line = Line({ Brightness = "70", Gamma = "1.4", HDROutput = "true" })
Kit.Check("several, in order", line == "Brightness=70 (default 50), Gamma=1.4 (default 1.0), HDROutput=true (default 0)", line)
line = Line({ Brightness = "missing", Contrast = "error", Gamma = "1.4" })
Kit.Check("a setting this client lacks is left out", line == "Gamma=1.4 (default 1.0)", line)

Kit.Done()
