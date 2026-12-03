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
-- luaProbePlainMs: the same for LUA_PROBE_PLAIN (LUA_PROBE_PLAIN_N), Lua making
-- nothing: used in its place once measured (the first probe's ratio, x1.84 in
-- q38ed, made every row about 2x heavy: SimCore.lua's note).
-- Not measured yet: measured = nil, and every tool says so instead of a number.
-- (Run q38ed: the costs among 40 plates, 200 probes, 8 half-second pairs a kind,
-- about 34 fps. Only SetPoint's frame cost stood out of the frame's own spread.)
return {
	measured = "q38ed 2026-12-02 Forever 71139, Stormwind Trade District, 40 plates",
	luaProbeMs = 29.9039,
	luaProbeN = 20000,
	calls = {
		SetFont = { direct = 0.00140, under = 0.00272 },
		SetFontObject = { direct = 0.00057, under = 0.00587 },
		SetText = { direct = 0.00099, under = 0.00458 },
		SetPoint = { direct = 0.00102, frame = 0.00398 },
		ClearAllPoints = { direct = 0.00048, under = 0.00262 },
		Show = { direct = 0.00049, under = 0.00379 },
		Hide = { direct = 0.00049, under = 0.00379 },
		SetAlpha = { direct = 0.00056, under = 0.00328 },
		SetVertexColor = { direct = 0.00060, under = 0.00824 },
		SetSize = { direct = 0.00064, under = 0.00345 },
		SetTexture = { direct = 0.00154, under = 0.00454 },
	},
	reads = { game = { direct = 0.00043, under = 0.00177 }, frame = { direct = 0.00070, under = 0.00220 } },
	-- (A call kind measured under another's name: SetShown is a Show or a Hide.)
	alias = { SetShown = "Show" },
}
