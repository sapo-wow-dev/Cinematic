-- The replay bench's coverage of the game's own UI work (Lua 5.1, or
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/simcoverage.lua
-- 2026-12-02, "Simulator: bench first" (Tools/sim/coverage.md). Holds:
--  - the frame scripts the game runs itself (Tools/sim/blizzard/scripts.lua):
--    OnShow and OnHide as frames come into view and go, through the parents,
--    IsVisible through them, and the probe /cine debug simhere runs in the
--    game (ns.SimScriptsProbe) answered as the bench's stand-in expects
--    (EXPECTED below; the game's own answer, once logged, goes in GAME and
--    must match);
--  - a hook Cinematic sets on a game frame's OnShow running when the
--    recording has the game show it, as an entry job of its own;
--  - the recorder writing every game function Cinematic hooks
--    (Core.HOOKED_FUNCTIONS: each global hooked on the bench listed there,
--    but the ones left out on purpose), and the frames and methods added for
--    the gaps (Core.EXTRA_ROOTS, SetUnit);
--  - a key the test presses for you (Core.asPlayer) written as the game's
--    call, Cinematic's own left out;
--  - Tools/sim/coverage.lua's report: every hook set, the game's tooltip
--    OnShow among those that ran.
-- luacheck: push ignore 111 112 113 211 212 213
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- What the stand-in answers to the probe (P > C > G, P hidden at the start).
local EXPECTED = "C:Hide under hidden P=; C:Show under hidden P=; P:Show=G+ C+ P+; P:Show again=; C:Hide=G- C-; "
	.. "C:SetShown(true)=G+ C+; P:Hide=G- C- P-; P:SetShown(true)=G+ C+ P+; C:IsVisible=true; P:Hide, C:IsVisible=G- C- P- false"
-- The game's answer (the "simhere scripts|" line of /cine debug simhere): run
-- q9fd9, Forever 1.60.1 (71139), 2026-12-02. Children first, the frame last.
-- Retail 12.1.7 (71263) answered the same (qc00e, 2026-12-03).
local GAME = "C:Hide under hidden P=; C:Show under hidden P=; P:Show=G+ C+ P+; P:Show again=; C:Hide=G- C-; "
	.. "C:SetShown(true)=G+ C+; P:Hide=G- C- P-; P:SetShown(true)=G+ C+ P+; C:IsVisible=true; P:Hide, C:IsVisible=G- C- P- false"

local Bench = dofile("Tools/sim/bench.lua")
local Synthetic = dofile("Tools/sim/synthetic.lua")

-- The probe, on the dev copy (it holds Dev/SimCalibrateTest.lua).
do
	local bench = Bench.New({ client = "forever", toc = "CinematicDev.toc" })
	local probe = bench.ns.SimScriptsProbe
	Check("the dev copy's probe loads on the bench (ns.SimScriptsProbe)", type(probe) == "function")
	if type(probe) == "function" then
		local ok, line = pcall(probe)
		Check("OnShow/OnHide/IsVisible on the bench as the stand-in expects", ok and line == EXPECTED,
			ok and line or tostring(line))
		if GAME then
			Check("the bench's answer is the game's (simhere scripts)", line == GAME, GAME)
		else
			print("SKIP the game's answer not logged yet (GAME: /cine debug simhere's \"simhere scripts|\" line)")
		end
	end
	-- Cinematic's own frame: a script it set runs as the frame comes into view.
	local M = bench.wow.Methods
	local f = CreateFrame("Frame", nil, UIParent)
	local ran = 0
	f:Hide()
	f:SetScript("OnShow", function() ran = ran + 1 end)
	f:Show()
	f:Show()
	Check("OnShow once as a hidden frame shows, not again while shown", ran == 1, ran)
	local hooked = 0
	f:HookScript("OnHide", function() hooked = hooked + 1 end)
	UIParent:Hide()
	UIParent:Show()
	Check("a hooked OnHide runs as its parent hides", hooked == 1, hooked)
	Check("IsVisible through the parents", (function()
		local p = CreateFrame("Frame", nil, UIParent)
		local c = CreateFrame("Frame", nil, p)
		p:Hide()
		local hidden = c:IsVisible() == false and c:IsShown() ~= false
		p:Show()
		return hidden and c:IsVisible() == true
	end)())
	-- The hook sites noted, with where they were set.
	local sites, withFile = 0, 0
	for _, rec in ipairs(bench.hookSites or {}) do
		sites = sites + 1
		if tostring(rec.site):find("%.lua:%d+$") then withFile = withFile + 1 end
	end
	Check("every hook Cinematic sets noted with its file and line", sites > 50 and withFile == sites,
		("%d of %d"):format(withFile, sites))

	-- Recorder: every game function Cinematic hooks is written, but the ones
	-- left out on purpose (the bench writes settings itself; a reload or the
	-- test helpers aren't play; CreateFrame is Cinematic's own frames).
	local LEFT_OUT = { SetCVar = true, ConsoleExec = true, ReloadUI = true, ResetTestCvars = true, CreateFrame = true }
	local text = io.open("Tools/sim/recorder/SimCore.lua"):read("*a")
	local list = text:match("Core%.HOOKED_FUNCTIONS = (%b{})") or ""
	local recorded = {}
	for name in list:gmatch('"([%w_]+)"') do recorded[name] = true end
	local missing = {}
	for _, rec in ipairs(bench.hookSites or {}) do
		if rec.target == _G and not recorded[rec.name] and not LEFT_OUT[rec.name] then
			missing[#missing + 1] = rec.name .. " (" .. rec.site .. ")"
		end
	end
	table.sort(missing)
	Check("the recorder writes every game function Cinematic hooks (Core.HOOKED_FUNCTIONS)", #missing == 0,
		table.concat(missing, ", "))
	local methods = text:match("Core%.HOOKED_METHODS = (%b{})") or ""
	Check("the tooltip over a unit written (SetUnit among Core.HOOKED_METHODS)", methods:find('"SetUnit"') ~= nil)
	local extra = text:match("Core%.EXTRA_ROOTS = (%b{})") or ""
	local want = { "TargetFrame.spellbar", "PlayerCastingBarFrame", "ExtraActionBarFrame", "GameTooltip" }
	local lacking = {}
	for _, path in ipairs(want) do
		if not extra:find('"' .. path:gsub("%.", "%%.") .. '"') then lacking[#lacking + 1] = path end
	end
	Check("the cast bars, extra action button and tooltip mapped (Core.EXTRA_ROOTS)", #lacking == 0,
		table.concat(lacking, ", "))
end

-- A hook on a game frame's OnShow runs when the recording has the game show
-- it: an entry job of its own ("script OnShow <path>").
do
	local bench = Bench.New({ client = "forever" })
	local tip = bench:GameFrame("UIParent, TestTip")
	local runs = 0
	tip:Hide()
	tip:HookScript("OnShow", function() runs = runs + 1 end)
	bench.counting = true
	bench:GameCall("F:UIParent, TestTip:Show")
	bench.counting = false
	Check("a game frame's OnShow hook runs on the game's recorded Show", runs == 1, runs)
	local job = bench.jobs["script OnShow UIParent, TestTip"]
	Check("as an entry job of its own", job and job.runs == 1 and job.entry ~= false, job and job.runs)
end

-- The recorder: a key pressed for you is written as the game's; Cinematic's
-- own call left out.
do
	local stack = "Interface/AddOns/CinematicDev/Dev/SimCalibrateTest.lua:400: in function <x>"
	rawset(_G, "debugstack", function() return stack end)
	-- (The frame walk ends as the game's does: the stand-in's catch-all stub
	-- would answer forever.)
	local enumerate = rawget(_G, "EnumerateFrames")
	rawset(_G, "EnumerateFrames", function() return nil end)
	local ns = {}
	local chunk = assert(loadfile("Tools/sim/recorder/SimCore.lua"))
	chunk("CinematicDev", ns)
	local Core = ns.SimCore
	local target = { header = {}, lines = {}, frames = {} }
	local ok, err = pcall(Core.StartStream, target, { calls = true })
	Check("the recorder streams on the stand-in", ok, not ok and err or nil)
	if ok then
		local before = #target.lines
		Core.WriteCall("MoveViewLeftStart", 0.75)
		Check("Cinematic's own call left out", #target.lines == before)
		Core.asPlayer = true
		Core.WriteCall("MoveViewLeftStart", 0.75)
		Core.asPlayer = false
		local last = target.lines[#target.lines] or ""
		Check("a key pressed for you (Core.asPlayer) written as the game's", #target.lines == before + 1
			and last:find("\th\tMoveViewLeftStart", 1, true) ~= nil, last)
		Core.StopStream()
		-- (A key the frame hasn't: nil. Not an unknown global: the stand-in's
		-- answer to one is its catch-all stub, the game's nil.)
		Check("Core.Resolve: a path through a global's keys", Core.Resolve("UIParent") == UIParent
			and Core.Resolve("UIParent.nosuchkey") == nil,
			("%s, %s"):format(tostring(Core.Resolve("UIParent")), tostring(Core.Resolve("UIParent.nosuchkey"))))
	end
	rawset(_G, "debugstack", nil)
	rawset(_G, "EnumerateFrames", enumerate)
end

-- The coverage report runs and finds a hook that ran.
do
	local pipe = io.popen((os.getenv("CINE_LUA") or "lua5.1") .. " Tools/sim/coverage.lua --synthetic-check 2>&1")
	local out = pipe and pipe:read("*a") or ""
	if pipe then pipe:close() end
	Check("Tools/sim/coverage.lua reports hooks (on a synthetic city)", out:find("hooks ran in some scenario", 1, true)
		~= nil and out:find("\nran ", 1, true) ~= nil, out:sub(-300))
end

print(fails == 0 and "simcoverage: all passed" or ("simcoverage: %d failed"):format(fails))
if fails > 0 then os.exit(1) end
-- luacheck: pop
