-- /cine debug shotrate: how fast can screenshots be taken, and how soon can
-- the test's box come back after one? (The user, 2026-12-18: the box blinks
-- off for 2.7 s every r:Shot; "can we make a probe to see how fast we can take
-- screenshots?") Nothing to do: hands off, about a minute. Steps:
--   1 gaps  28 Screenshot() calls in 7 blocks of 4, the gap between calls
--           1.2, 1.05, 1.0, 0.8, 0.5, 0.25, 0.1 s. Per call: its name (the
--           game names a file by the second, rule forever.screenshot.
--           per-second-name), the call's cost in ms, the real gap, fps. Per
--           block: SCREENSHOT_SUCCEEDED / FAILED counts, how late each came,
--           distinct names. The files on disk are counted after the run:
--           python -I Tools/shotrate.py
--   2 box   the test's box in five shots: left up (control), hidden and
--           shown again in the same frame, after 0.03 s, 0.15 s, 0.5 s: which
--           of them shows the box in the picture (open each shot).
-- Into CinematicDB.shotRateTestLog. Dev copy only.
local _, ns = ...
if not ns.TestKit then return end

local GAPS = { 1.2, 1.05, 1.0, 0.8, 0.5, 0.25, 0.1 }
local PER = 4

-- (The game's two screenshot events, counted per block.)
local listener, watch
local function Listen(on)
	if on and not listener then
		listener = CreateFrame("Frame")
		listener:SetScript("OnEvent", function(_, event)
			if not watch then return end
			local list = event == "SCREENSHOT_SUCCEEDED" and watch.ok or watch.fail
			list[#list + 1] = { t = GetTime(), name = date("%m%d%y_%H%M%S") }
		end)
	end
	if on then
		watch = { ok = {}, fail = {} }
		listener:RegisterEvent("SCREENSHOT_SUCCEEDED")
		listener:RegisterEvent("SCREENSHOT_FAILED")
	else
		watch = nil
		if listener then listener:UnregisterAllEvents() end
	end
end

-- One Screenshot() call, as r:Shot makes it: wrapped (the game's function
-- handed to a timer errors, rule forever.c_timer.after-game-function).
local function Call()
	local began = debugprofilestop()
	local ok = pcall(function() Screenshot() end)
	return ok, debugprofilestop() - began
end

ns.TestKit.Define({
	name = "shotrate",
	key = "shotRateTest",
	title = "Screenshot rate",
	about = "how fast screenshots can be taken, and how soon the test's box can come back after one",
	context = function() return ("screenshot rate: %d blocks of %d calls, gaps %s"):format(#GAPS, PER, table.concat(GAPS, ", ")) end,
	steps = {
		{ key = "gaps", title = "calls from 1.2 s apart down to 0.1 s", handsOff = true, run = function(r)
			-- (One normal shot first: it puts the shot format on png as the other tests have it.)
			r:Shot("warm-up, sets the shot format")
			Listen(true)
			r:Log(("settings: screenshotFormat %s, quality %s, size override %s"):format(tostring(GetCVar("screenshotFormat")),
				tostring(GetCVar("screenshotQuality")), tostring(GetCVar("screenshotSizeOverride"))))
			for _, gap in ipairs(GAPS) do
				watch.ok, watch.fail = {}, {}
				local calls = {}
				for i = 1, PER do
					local ok, cost = Call()
					local at = GetTime()
					local call = { t = at, name = date("%m%d%y_%H%M%S"), ok = ok }
					calls[i] = call
					r:Log(("SHOT gap=%.2f n=%d call=WoWScrnShot_%s called=%s cost=%.2f ms real gap=%s fps=%.0f"):format(gap, i,
						call.name, tostring(ok), cost, i > 1 and ("%.3f"):format(at - calls[i - 1].t) or "-", GetFramerate() or 0))
					if i < PER then r:Sleep(gap) end
				end
				r:Sleep(1.5) -- (late events come in; the next block starts well apart)
				local late, names, distinct, seen = {}, {}, 0, {}
				for i, ev in ipairs(watch.ok) do
					late[#late + 1] = calls[i] and ("%.0f"):format((ev.t - calls[i].t) * 1000) or "?"
					names[#names + 1] = ev.name
				end
				for _, call in ipairs(calls) do
					if not seen[call.name] then seen[call.name] = true distinct = distinct + 1 end
				end
				r:Log(("GAP %.2f: %d calls, %d succeeded, %d failed, %d distinct names, event late (ms): %s, event names: %s"):format(
					gap, #calls, #watch.ok, #watch.fail, distinct, table.concat(late, " "), table.concat(names, " ")))
				-- (Not a verdict: calls inside one second make ONE file and about one event, q4dec 2026-12-18: gap 0.25 gave 2 events for 4 calls.)
				r:Verdict(#watch.fail == 0 and #watch.ok >= distinct,
					("gap %.2f: no failed event, at least one per distinct file name (%d events, %d names)"):format(gap, #watch.ok, distinct))
			end
			Listen(false)
			r:Log("files on disk: python -I Tools/shotrate.py (counts them against these SHOT lines)")
		end },
		{ key = "box", title = "when the box can come back", handsOff = true, run = function(r)
			local box = ns.padTestBox
			if not box then return r:Skip("no test box") end
			-- (The five: label, seconds the box stays hidden after the call; nil = never hidden.)
			local variants = {
				{ "A box left up (control)", nil },
				{ "B hidden, shown the same frame", 0 },
				{ "C shown 0.03 s after", 0.03 },
				{ "D shown 0.15 s after", 0.15 },
				{ "E shown 0.5 s after", 0.5 },
			}
			for _, variant in ipairs(variants) do
				local label, wait = variant[1], variant[2]
				r:Sleep(1.2)
				if wait then box:Hide() end
				r:Sleep(0.1) -- (a frame or two drawn without it)
				local ok = Call()
				local name = date("%m%d%y_%H%M%S")
				if wait then
					if wait > 0 then r:Sleep(wait) end
					box:Show()
				end
				r:Log(("BOX %s: WoWScrnShot_%s called=%s"):format(label, name, tostring(ok)))
			end
			r:Sleep(1.5)
			r:Log("open the five BOX shots: which show the box? (A must; the rest say how long it has to stay hidden)")
		end },
	},
})
