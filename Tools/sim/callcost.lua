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
-- Not measured yet: measured = nil, and every tool says so instead of a number.
return {
	measured = nil,
	luaProbeMs = nil,
	calls = {},
	-- (A call kind measured under another's name: SetShown is a Show or a Hide.)
	alias = { SetShown = "Show" },
}
