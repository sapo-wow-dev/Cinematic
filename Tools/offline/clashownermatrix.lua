-- Whose SetAlpha it was, every stack shape (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-clash-owner-ours.md):
--   python -I Tools/offline/run.py Tools/offline/clashownermatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/clashownermatrix.lua forever --base <ref>
-- Conflicts.lua's clash finder reads the stack in its SetAlpha hook
-- (ns.Stack(1, 20, 0): the hook's own lines first) and names the addon that
-- called. Each cell: the name it gives (ns.ClashOwnerOf), for a stack of our
-- hook's lines (or none) above the callers, with / or \ in the paths, and the
-- file bare, in brackets (as the game writes it) or as [string "@..."].
-- Right: our hook's own lines and the game's (Blizzard_) are passed over;
-- the first caller left names it, and that caller being Cinematic's own code
-- (a Show hook putting the fade back) names no one.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
local Matrix = dofile("Tools/offline/matrix.lua")

local HOOK = "Interface/AddOns/Cinematic/Checks.lua:50: in function 'Stack'\n"
	.. "Interface/AddOns/Cinematic/Conflicts.lua:395: in function <Interface/AddOns/Cinematic/Conflicts.lua:380>\n"
	.. "Interface/AddOns/Cinematic/Profiler.lua:377: in function <Interface/AddOns/Cinematic/Profiler.lua:375>\n"
	.. "Interface/AddOns/Cinematic/Modules.lua:60: in function <Interface/AddOns/Cinematic/Modules.lua:59>\n"
	.. "[C]: in function 'SetAlpha'\n"
-- (Recording: the profiler's Run between the wrappers too.)
local HOOK_PROFILING = "Interface/AddOns/Cinematic/Checks.lua:50: in function 'Stack'\n"
	.. "Interface/AddOns/Cinematic/Conflicts.lua:395: in function <Interface/AddOns/Cinematic/Conflicts.lua:380>\n"
	.. "[C]: in function 'pcall'\n"
	.. "Interface/AddOns/Cinematic/Profiler.lua:365: in function 'ProfileRun'\n"
	.. "Interface/AddOns/Cinematic/Profiler.lua:379: in function <Interface/AddOns/Cinematic/Profiler.lua:375>\n"
	.. "Interface/AddOns/Cinematic/Modules.lua:61: in function <Interface/AddOns/Cinematic/Modules.lua:59>\n"
	.. "[C]: in function 'SetAlpha'\n"
local THEM = "Interface/AddOns/OtherFader/Fader.lua:12: in function 'Tick'\n"
local GAME = "Interface/AddOns/Blizzard_UnitFrame/PlayerFrame.lua:80: in function 'Update'\n"
local OURS = "Interface/AddOns/Cinematic/Frames.lua:440: in function 'ApplyAlpha'\n"
local OURS_DEV = "Interface/AddOns/CinematicDev/Dev/Test.lua:9: in function 'Step'\n"
local LIB = "Interface/AddOns/SomeSuite/Libs/LibFade/LibFade.lua:30: in function 'Fade'\n"

local STACKS = {
	theirs = THEM,
	gameThenTheirs = GAME .. THEM,
	oursThenTheirs = OURS .. THEM,
	oursThenGameThenTheirs = OURS .. GAME .. THEM,
	gameThenOursThenTheirs = GAME .. OURS .. THEM,
	devThenTheirs = OURS_DEV .. THEM,
	oursOnly = OURS,
	gameOnly = GAME,
	libThenTheirs = LIB .. THEM,
	empty = "",
}

Matrix.Run({
	name = "clash-owner",
	fixed = { client = client },
	dims = {
		{ "hook", { "none", "wrappers", "profiling" } },
		{ "callers", { "theirs", "gameThenTheirs", "oursThenTheirs", "oursThenGameThenTheirs",
			"gameThenOursThenTheirs", "devThenTheirs", "oursOnly", "gameOnly", "libThenTheirs", "empty" } },
		{ "slashes", { "forward", "back" } },
		{ "file", { "brackets", "bare", "string" } },
	},
	cell = function(c)
		local head = c.hook == "wrappers" and HOOK or c.hook == "profiling" and HOOK_PROFILING or ""
		local stack = head .. STACKS[c.callers]
		if c.file == "brackets" then
			stack = ("\n" .. stack):gsub("\n(Interface[^:]+)", "\n[%1]"):sub(2)
		elseif c.file == "string" then
			stack = ("\n" .. stack):gsub("\n(Interface[^:]+)", "\n[string \"@%1\"]"):sub(2)
		end
		if c.slashes == "back" then stack = stack:gsub("/", "\\") end
		return tostring(ns.ClashOwnerOf(stack))
	end,
	pins = {
		-- (The other addon called: named, past our hook's lines and the game's.)
		{ "", "OtherFader" },
		-- (Our own code called it: no one, whatever is under it.)
		{ "callers=oursThenTheirs", "nil" },
		{ "callers=oursThenGameThenTheirs", "nil" },
		{ "callers=gameThenOursThenTheirs", "nil" },
		{ "callers=devThenTheirs", "nil" },
		{ "callers=oursOnly", "nil" },
		{ "callers=gameOnly", "nil" },
		{ "callers=empty", "nil" },
		-- (A library in another addon's folder: named as that folder, the
		-- stack can't say more.)
		{ "callers=libThenTheirs", "SomeSuite" },
	},
})
