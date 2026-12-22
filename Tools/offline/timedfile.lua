-- ns.TimedFile (Modules.lua): each file's events, scripts, hooks and timers
-- timed by the profiler under where they are, offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/timedfile.lua <forever|retail>
-- 2026-12-03: the analyzer's "(not timed)" (the game's figure minus our
-- timers) was 0.07-2.0 ms a frame with ~470 often-run handlers untimed.
-- Checked, on the whole addon loaded:
--   a plain frame's OnEvent is timed per event ("<file> <EVENT>"), OnUpdate
--   and OnShow by script, HookScript too; the handler gets self, the event
--   and every argument (nil holes too) and its returns come back;
--   a frame with a template, or not a "Frame", is left as the game made it;
--   a handler timed already (ns.Profiled, ns.SetOnUpdate) keeps its name;
--   the same handler set again gets the same wrapper (no new closure);
--   hooks timed as "<file> hook <name>", both hooksecurefunc forms;
--   tickers timed always, After only while recording (else the same fn);
--   not recording, nothing reaches the profiler;
--   the label set stays the same run to run (no line numbers in it).
-- PASS or FAIL; exits 1 on a FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, loadErr = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. " doesn't compile: " .. tostring(loadErr)) end
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
-- (The game's, recorded: the stand-in's do nothing.)
local hooked, afters, tickers = {}, {}, {}
hooksecurefunc = function(a, b, c) hooked[#hooked + 1] = { a, b, c } end
C_Timer.After = function(_, fn) afters[#afters + 1] = fn end
C_Timer.NewTicker = function(_, fn) tickers[#tickers + 1] = fn return {} end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- What reached the profiler: names, in order.
local ran = {}
local realRun = ns.ProfileRun
ns.ProfileRun = function(name, fn, ...)
	ran[#ran + 1] = name
	return realRun(name, fn, ...)
end

local CF, Hook, Timer = ns.TimedFile("Test.lua")
-- (What the game holds: the frame's own GetScript, under ours.)
local function Installed(frame, script)
	local index = getmetatable(frame).__index
	local get = type(index) == "table" and index.GetScript or index(frame, "GetScript")
	return get(frame, script)
end

-- A plain frame's OnEvent.
local frame = CF("Frame")
local got
local function OnEvent(self, event, a, b, c, ...)
	got = { self = self, event = event, a = a, b = b, c = c, n = select("#", ...) }
	return "one", nil, "three"
end
frame:SetScript("OnEvent", OnEvent)
local handler = Installed(frame, "OnEvent")
Check(handler ~= nil and handler ~= OnEvent, "plain frame: OnEvent set through a timed wrapper")
Check(frame:GetScript("OnEvent") == OnEvent, "plain frame: GetScript hands back the handler set (code comparing it works)")
local r1, r2, r3 = handler(frame, "UNIT_AURA", "player", nil, 3, nil, nil)
Check(got and got.self == frame and got.event == "UNIT_AURA" and got.a == "player" and got.b == nil and got.c == 3
	and got.n == 2, "plain frame: self, event and every argument passed (nil holes too)")
Check(r1 == "one" and r2 == nil and r3 == "three", "plain frame: the handler's returns come back")
Check(#ran == 0, ("not recording: nothing reached the profiler (%d)"):format(#ran))

-- Same handler set again: the same wrapper.
frame:SetScript("OnEvent", OnEvent)
Check(Installed(frame, "OnEvent") == handler, "the same handler set again: the same wrapper")
frame:SetScript("OnEvent", nil)
Check(frame:GetScript("OnEvent") == nil, "nil clears the script")
frame:SetScript("OnEvent", OnEvent)

-- Template, other kinds, cold scripts: untouched.
local templated = CF("Frame", nil, nil, "BackdropTemplate")
Check(rawget(templated, "SetScript") == nil, "a frame with a template is left as the game made it")
local button = CF("Button")
Check(rawget(button, "SetScript") == nil, "a Button is left as the game made it")
local function OnClick() end
frame:SetScript("OnEnter", OnClick)
Check(frame:GetScript("OnEnter") == OnClick, "a script not timed (OnEnter) is set as it was")

-- Timed already: kept.
local profiled = ns.Profiled("Already named", function() return "x" end)
frame:SetScript("OnUpdate", profiled)
Check(frame:GetScript("OnUpdate") == profiled, "a handler timed already keeps its own name (ns.Profiled)")
local loopFrame = CF("Frame")
ns.SetOnUpdate(loopFrame, function() end)
local loop = loopFrame:GetScript("OnUpdate")
Check(loop ~= nil and ns.timedWrappers[loop], "ns.SetOnUpdate's loop on a timed frame isn't wrapped twice")
-- Each wrapper's row name kept (ns.timedNames: /cine debug perf restloops
-- names every frame's OnUpdate by it, 2026-12-03).
local plainUpdate = function() end
frame:SetScript("OnUpdate", plainUpdate)
Check(ns.timedNames[Installed(frame, "OnUpdate")] == "Test.lua OnUpdate", ("a plain OnUpdate's name kept (%s)")
	:format(tostring(ns.timedNames[Installed(frame, "OnUpdate")])))
Check(ns.timedNames[profiled] == "Already named", "ns.Profiled's name kept")
Check(type(ns.timedNames[loop]) == "string" and ns.timedNames[loop]:find("^loop ") ~= nil,
	("ns.SetOnUpdate's loop named by where it was set (%s)"):format(tostring(ns.timedNames[loop])))
local namedLoopFrame = CF("Frame")
ns.SetOnUpdate(namedLoopFrame, ns.Profiled("Named loop", function() end))
Check(ns.timedNames[namedLoopFrame:GetScript("OnUpdate")] == "Named loop", "ns.SetOnUpdate's loop keeps its ns.Profiled name")
local featureFrame = CF("Frame")
ns.FeatureLoop(featureFrame, ns.Profiled("Named feature", function() end), function() return true end)
Check(ns.timedNames[featureFrame:GetScript("OnUpdate")] == "Named feature", "ns.FeatureLoop's loop keeps its ns.Profiled name")
frame:SetScript("OnUpdate", nil)

-- While recording.
ns.StartProfile(30, true)
handler(frame, "UNIT_AURA", "player")
handler(frame, "PLAYER_TARGET_CHANGED")
local onShow = function() end
frame:SetScript("OnShow", onShow)
Installed(frame, "OnShow")(frame)
local hidden
frame:HookScript("OnHide", function(self) hidden = self end)
Installed(frame, "OnHide")(frame)
Check(hidden == frame, "HookScript: the hook runs with its frame")
-- (A game frame, not shadowed: ns.TimedHookScript / TimedSetScript time the one site.)
local gameButton = CreateFrame("Button", "TimedTestButton", nil, "UIPanelButtonTemplate")
local seen
ns.TimedHookScript("Game.lua", gameButton, "OnShow", function(self, a) seen = { self = self, a = a } end)
gameButton:GetScript("OnShow")(gameButton, 7)
Check(seen and seen.self == gameButton and seen.a == 7, "TimedHookScript: the hook runs with its frame and arguments")
local setFn = function(_, x) return x end
ns.TimedSetScript("Game.lua", gameButton, "OnHide", setFn)
Check(gameButton:GetScript("OnHide") ~= setFn and gameButton:GetScript("OnHide")(gameButton, "back") == "back",
	"TimedSetScript: wrapped, the handler's return comes back")
ns.TimedSetScript("Game.lua", gameButton, "OnEnter", profiled)
Check(gameButton:GetScript("OnEnter") == profiled, "TimedSetScript: a handler timed already is set as it was")
Hook("ToggleSheath", function(x) got = x end)
Hook(ns, "SomeMethod", function() end)
for _, h in ipairs(hooked) do
	local fn = h[3] or h[2]
	fn("sheathed")
end
Check(got == "sheathed", "a hook gets its arguments")
Timer.After(0, OnClick)
Check(afters[#afters] ~= OnClick, "After while recording: wrapped")
afters[#afters]()
local tick = Timer.NewTicker(1, OnClick)
Check(tickers[#tickers] ~= OnClick and tick ~= nil, "a ticker is wrapped")
tickers[#tickers]()
profiled()
ns.StopProfile()
local names = {}
for _, name in ipairs(ran) do names[name] = (names[name] or 0) + 1 end
for _, want in ipairs({ "Test.lua UNIT_AURA", "Test.lua PLAYER_TARGET_CHANGED", "Test.lua OnShow", "Test.lua OnHide",
	"Test.lua hook ToggleSheath", "Test.lua hook SomeMethod", "Test.lua timer", "Test.lua ticker",
	"Game.lua TimedTestButton OnShow", "Game.lua TimedTestButton OnHide" }) do
	Check(names[want] == 1, ("recording: %s timed once (%s)"):format(want, tostring(names[want])))
end
Check(names["Already named"] == nil, "a handler timed already isn't timed again under the file's name")
local sections = {}
for _, row in ipairs(ns.lastProfile and ns.lastProfile.sections or {}) do sections[row.name] = row end
Check(sections["Test.lua UNIT_AURA"] ~= nil and sections["Already named"] ~= nil,
	"the recording lists them as sections")

-- Not recording again: After hands the game the handler itself.
Timer.After(0, OnClick)
Check(afters[#afters] == OnClick, "After not recording: the handler itself (no closure)")

-- Labels carry no line numbers (stable run to run).
local stable = true
for name in pairs(names) do
	if name:find(":%d") then stable = false end
end
Check(stable, "labels have no line numbers")

-- Already timed inside: kept a section of its own, not put under "Core.lua
-- OnUpdate" (run qbe98: the Update tick's /cine debug loops closure was).
Check(ns.OrbitOnUpdate == nil or ns.timedWrappers[ns.OrbitOnUpdate],
	"the orbit's loops-audit closure counts as timed (its own label stays a section)")

-- Every file that opens with ns.TimedFile names itself.
local mismatched = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", ""):gsub("\\", "/")
	if line ~= "" and not line:find("^#") then
		local file = io.open(line)
		local text = file and file:read("*a") or ""
		if file then file:close() end
		local named = text:match("\nlocal [%w_, ]+= ns%.TimedFile%(\"([^\"]+)\"%)")
		if named and named ~= line then mismatched[#mismatched + 1] = line .. " says " .. named end
	end
end
Check(#mismatched == 0, "each ns.TimedFile names its own file" .. (#mismatched > 0 and (": " .. table.concat(mismatched, "; ")) or ""))

print(failed == 0 and "timedfile: all passed" or ("timedfile: %d failed"):format(failed))
os.exit(failed == 0 and 0 or 1)
