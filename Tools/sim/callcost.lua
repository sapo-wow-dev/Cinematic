-- What Cinematic's calls into the game cost the game, a call, measured in the
-- game once (/cine debug simcalturn's "costs" step, Dev/SimCalibrateTest.lua:
-- each call alone on probe text and textures on the nameplates of a busy
-- city, standing still, the collector paused). Read by the replay bench
-- (Tools/sim/bench.lua: its report's "the game's work for our calls", its
-- rows' estimated ms) and Tools/sim/compare.py ("this change adds N ms a
-- second of the game's work").
--   direct: ms a call inside the call itself (debugprofilestop around it):
--           what the game's profiler counts in the row making it.
--   frame:  ms a call on the frame as a whole (the frame's length with the
--           calls against without, each probe once a frame): the direct part
--           and the work the game does later in the frame (text laid out
--           again after SetFont, points worked out after SetPoint). nil where
--           the frame couldn't tell it from the frame's own spread (under).
--   under:  the spread's size there (ms a call): the frame cost is below it.
-- luaProbeMs: the game's ms for one run of Tools/sim/recorder/SimCore.lua's
-- LUA_PROBE (LUA_PROBE_N); the bench's own run of the same text gives its
-- Lua time in the game's ms (Bench.LuaScale).
-- luaProbeFitMs: used in luaProbeMs' place: the probe ms a run that makes the
-- bench's us the game's own on a recording's profiled rows (frametime.lua's
-- "fits" line, the middle of 3 runs). The probe's own game ms made every row
-- about 2x heavy; the bench's probe run stays as the bench's pace (its Lua
-- swings with other work on the PC, the probe with it).
-- Not measured yet: measured = nil, and every tool says so instead of a number.
-- (Run q79b7: the costs among 40 plates, 200 probes, 8 half-second pairs a kind,
-- about 44 fps. SetPoint's and SetAlpha's frame costs stood out of the frame's
-- own spread. q38ed before it gave the first probe 29.90 ms, close to this 30.36.)
return {
	measured = "q79b7 2026-12-03 Forever 71139, Stormwind Trade District, 40 plates",
	luaProbeMs = 30.364,
	luaProbeN = 20000,
	-- (Fitted 2026-12-03 on calibrate-turn-forever, q79b7's minute: 16.39, 16.48, 14.29 over 3 runs.)
	luaProbeFitMs = 16.39,
	luaProbeFitFrom = "q79b7's turning minute, us 1.688 ms a frame",
	calls = {
		SetFont = { direct = 0.00134, under = 0.00280 },
		SetFontObject = { direct = 0.00048, under = 0.00503 },
		SetText = { direct = 0.00078, under = 0.00406 },
		SetPoint = { direct = 0.00076, frame = 0.00418 },
		ClearAllPoints = { direct = 0.00032, under = 0.00564 },
		Show = { direct = 0.00036, under = 0.00408 },
		Hide = { direct = 0.00036, under = 0.00408 },
		SetAlpha = { direct = 0.00045, frame = 0.00503 },
		SetVertexColor = { direct = 0.00039, under = 0.00535 },
		SetSize = { direct = 0.00044, under = 0.00359 },
		SetTexture = { direct = 0.00124, under = 0.00441 },
	},
	reads = { game = { direct = 0.00038, under = 0.00682 }, frame = { direct = 0.00054, under = 0.00680 } },
	-- (A call kind measured under another's name: SetShown is a Show or a Hide.)
	alias = { SetShown = "Show" },
}
