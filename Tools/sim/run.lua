-- Plays a scenario through Cinematic on the replay bench and prints the report.
-- From the repo root (Lua 5.1, or python -I Tools/offline/run.py instead of lua5.1):
--   lua5.1 Tools/sim/run.lua <scenario> [client] [fps] [profile] [plain] [saved] [settle]
-- (Each in its place: "-" for no profile, "profiled" for not plain, "" for no saved file.)
-- <scenario>: a file (Tools/sim/scenarios/<name>.lua, returning one), or a
-- synthetic one by name: idle, city, fight (Tools/sim/synthetic.lua; made up,
-- for testing the bench). client: forever (default), retail, classic_era.
-- plain: Cinematic's own profiling off, as players run it (its texts and
-- counts aren't made; the garbage column is then a player's).
-- [saved]: a SavedVariables file (the dev copy's CinematicDev.lua) whose
-- settings the bench runs with instead of a fresh install (profile then "-"
-- keeps theirs), as the calibration does: features set up as yours are.
-- luacheck: push ignore 113
local args = arg or {}
local name, client, fps, profile = args[1] or "idle", args[2] or "forever", tonumber(args[3] or "") or 60, args[4]
local plain = args[5] == "plain"
local saved = args[6] ~= "" and args[6] or nil
-- [settle]: seconds played after the login before counting (a recording's
-- header.sinceLogin, else 3).
local settle = tonumber(args[7] or "")
if profile == "-" or profile == "" then profile = nil end -- (none: the default profile, with plain after it)
local scenario
local path = name:find("%.lua$") and name or ("Tools/sim/scenarios/" .. name .. ".lua")
local f = io.open(path, "r")
if f then
	f:close()
	scenario = dofile(path)
else
	local Synthetic = dofile("Tools/sim/synthetic.lua")
	if not Synthetic[name] then
		print("no scenario " .. name .. " (a file under Tools/sim/scenarios/, or idle, city, fight)")
		os.exit(1)
	end
	scenario = Synthetic[name]()
end
local Bench = dofile("Tools/sim/bench.lua")
-- (The game's frames as the recording mapped them, and its plates: stand-ins
-- with their places, parts and bars, as the calibration plays it. Without, every
-- game frame was a bare stand-in. 2026-12-02.)
local frameMap = scenario.header and Bench.FrameMap(scenario, client) or nil
-- (CINE_BENCH_TOC: another file list, CinematicDev.toc for the dev copy's
-- features, Range Vision among them; compare.py --toc. Default: Cinematic.toc.)
local toc = os.getenv and os.getenv("CINE_BENCH_TOC")
if toc == "" then toc = nil end
local bench = Bench.New({ client = client, fps = fps, saved = saved, frameMap = frameMap, plateMap = scenario.plateMap,
	toc = toc })
bench:Play(scenario, { profile = profile, plain = plain, settle = settle })
print(bench:Report())
-- luacheck: pop
