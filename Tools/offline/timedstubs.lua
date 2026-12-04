-- The profiler's timing helpers (Modules.lua's ns.TimedFile and the rest) as
-- plain pass-throughs, for a check that loads one player file with its own
-- ns: since 2a418e08 (2026-12-03) player files start with
-- `local CreateFrame = ns.TimedFile("X.lua")` or call ns.TimedFrame /
-- ns.TimedAfter / ns.TimedHookScript. Each reads CreateFrame, hooksecurefunc
-- and C_Timer at the call, from env (the player file's setfenv table, if the
-- check gives it one) or the globals, so a check may set them after.
-- Use: assert(loadfile("Tools/offline/timedstubs.lua"))(ns[, env])
local ns, env = ...
env = env or _G
local function Frame(...) return env.CreateFrame(...) end
local function Hook(...) return env.hooksecurefunc(...) end
local timer = setmetatable({}, { __index = function(_, key) return env.C_Timer[key] end })
ns.TimedFile = ns.TimedFile or function() return Frame, Hook, timer end
ns.TimedFrame = ns.TimedFrame or function(_, name, parent) return env.CreateFrame("Frame", name, parent) end
ns.TimedHook = ns.TimedHook or function(_, ...) return env.hooksecurefunc(...) end
ns.TimedTicker = ns.TimedTicker or function(_, ...) return env.C_Timer.NewTicker(...) end
ns.TimedAfter = ns.TimedAfter or function(_, ...) return env.C_Timer.After(...) end
ns.TimedHookScript = ns.TimedHookScript or function(_, frame, script, fn, ...) return frame:HookScript(script, fn, ...) end
ns.TimedSetScript = ns.TimedSetScript or function(_, frame, script, fn, ...) return frame:SetScript(script, fn, ...) end
return ns
