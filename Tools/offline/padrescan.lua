-- The gamepad cursor's list asked to look again as a settings page / tab / icon is shown (Skin.lua ns.PadRescan, and its
-- callers in Options.lua), offline, pretend time. Run:
--   python -I Tools/offline/run.py Tools/offline/padrescan.lua forever < /dev/null
-- Why: the game's SmartNavigation lists the window's buttons only as a frame is made in it, so a page or tab already
-- made and shown again left the cursor on nothing (runs q5939, q0218); asked, it listed 133 buttons for 60 (run q7081).
-- Proves: ten asks in a row make ONE call, a moment after the last; none with the gamepad UI off, in combat, with the
-- settings closed, or with no SmartNavigation; a call that errors is caught; a page shown the first time asks no more
-- than the one made it, and shown again asks. Not here: the game's real list (the in-game run: its count before and after).
-- luacheck: ignore 111 112 113 121 122 212 431
local client = ... or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
if client == "retail" then
	print("Forever only: the gamepad UI is WoW Forever's")
	return
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(_, nsIn)
	nsIn.padMenuForce = true
end)
local now = 100
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
	end
end

local calls, boom = 0, false
SmartNavigation = { RefreshButtonGroups = function() calls = calls + 1; if boom then error("secure") end end }
local panel = CreateFrame("Frame", "SettingsPanel", UIParent)
panel:Show()
local combat = false
InCombatLockdown = function() return combat end

Check("ns.PadRescan is there", type(ns.PadRescan) == "function")
for _ = 1, 10 do ns.PadRescan() end
Check("ten asks wait for the moment, none made a call yet", calls == 0, calls)
Advance(1)
Check("ten asks make ONE call", calls == 1, calls)
Advance(1)
Check("nothing is called again by itself", calls == 1, calls)

ns.PadRescan()
Advance(1)
Check("a later ask is a new call", calls == 2, calls)

ns.padMenuForce = false
ns.PadRescan()
Advance(1)
Check("gamepad UI off: no call", calls == 2, calls)
ns.padMenuForce = true

combat = true
ns.PadRescan()
Advance(1)
Check("in combat: no call", calls == 2, calls)
combat = false
ns.PadRescan()
Advance(1)
Check("and out of it, asked again: a call (the wait was let go)", calls == 3, calls)

panel:Hide()
ns.PadRescan()
Advance(1)
Check("settings closed: no call", calls == 3, calls)
panel:Show()

boom = true
local ok = pcall(function() ns.PadRescan(); Advance(1) end)
Check("a call that errors is caught", ok and calls == 4, calls)
boom = false

local saved = SmartNavigation
SmartNavigation = nil
ns.PadRescan()
Advance(1)
Check("no SmartNavigation: no call, no error", calls == 4, calls)
SmartNavigation = saved

-- A page: first shown it asks no more than the frame OffNav made; shown again, it asks.
local pages = ns.SettingsPages()
local canvas = pages[1] and pages[1].canvas
Check("a page is there", canvas ~= nil)
if canvas then
	-- (The stand-in's Show runs no OnShow: the page's own, which the game runs on a show, is called by hand.)
	local before = calls
	local onShow = canvas:GetScript("OnShow")
	Check("the page has its show script", type(onShow) == "function")
	onShow(canvas)
	Advance(1)
	local first = calls - before
	onShow(canvas)
	Advance(1)
	local again = calls - before - first
	Check("a page shown again asks for one call", again == 1, ("first show %d, second show %d"):format(first, again))
	Check("a page shown the first time asks for none", first == 0, first)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
