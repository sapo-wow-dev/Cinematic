-- What the addon fight meter costs (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/addonfightbench.lua [forever|retail] < /dev/null
-- Run it in a copy of the code before the meter (git archive of the base, this file copied in, run from there) and in
-- the checkout, then compare the "us per" and "bytes per" lines. A bench, not a pass/fail check (exit 0).
-- Tools/audits/2026-12-16-addon-fight-meter.md.
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_fightBench") then
			local old = target[method]
			target[method] = function(...)
				old(...)
				fn(...)
			end
		end
	end
end)
-- luacheck: pop
ns.db.handleFrames, ns.db.handleAddonFrames = true, true
ns.MarkChatHolders, ns.Print = function() end, function() end

local HOOKED
for _, known in ipairs(ns.ADDON_FRAMES) do
	if known.hookAlpha and known.names and known.names[1] then HOOKED = HOOKED or known end
end
local function Make(name, group)
	local frame = CreateFrame("Frame", name, UIParent)
	rawset(frame, "_fightBench", true)
	frame._alpha = 1
	frame.SetAlpha = function(self, alpha) self._alpha = alpha end
	frame.GetAlpha = function(self) return self._alpha end
	ns.AddFoundFrame(frame, group, true, false)
	for _, each in ipairs(ns.managed) do
		if each.frame == frame then ns.SetEntryAlpha(each, 0) return frame, each end
	end
end

local ROUNDS = 300000
local function Bench(label, fn, rounds)
	rounds = rounds or ROUNDS
	for _ = 1, 2000 do fn() end
	collectgarbage() collectgarbage("stop")
	local kb0, t0 = collectgarbage("count"), os.clock()
	for _ = 1, rounds do fn() end
	local t1, kb1 = os.clock(), collectgarbage("count")
	collectgarbage("restart")
	print(("%-52s %7.3f us per call, %6.1f bytes per call"):format(label, (t1 - t0) / rounds * 1e6, (kb1 - kb0) * 1024 / rounds))
end

-- A hooked addon frame set by its addon, as in a fight (the hook sees it, ours goes back).
-- (Ours on the row, so the 5 s back-off of a hammered frame doesn't skip the hook: that is Auto's own design.)
if type(ns.db.addonFights) == "table" then
	ns.db.addonFights[HOOKED.key] = HOOKED.addon
	ns.db.conflictPicks[HOOKED.addon .. ":fight:" .. HOOKED.key] = "ours"
end
local hf, he = Make(HOOKED.names[1], "addon:" .. HOOKED.key)
Bench("hooked addon frame: addon sets 1, ours back to 0", function()
	hf:SetAlpha(1)
	if hf._alpha ~= 0 then ns.SetEntryAlpha(he, 0) end
end)
-- A hooked addon frame set to the alpha we already have (the hook's cheap path).
Bench("hooked addon frame: set to the alpha it already has", function() hf:SetAlpha(0) end)
-- Adding a frame (one string.sub more).
local k = 0
Bench("AddFoundFrame (a new frame each)", function()
	k = k + 1
	local f = CreateFrame("Frame", "FightBenchAdd" .. k, UIParent)
	f.SetAlpha = function(self, a) self._alpha = a end
	f.GetAlpha = function() return 1 end
	ns.AddFoundFrame(f, "addon:" .. HOOKED.key, true, false)
end, 3000)
-- The meter itself (the new code only).
if ns.NoteAddonFight then
	Bench("ns.NoteAddonFight (hooked, a flagged row)", function() ns.NoteAddonFight(he, true) end)
	local polled = select(2, Make("FightBenchPolled", "addon:" .. HOOKED.key))
	Bench("ns.NoteAddonFight (polled)", function() ns.NoteAddonFight(polled, false) end)
end
os.exit(0)
