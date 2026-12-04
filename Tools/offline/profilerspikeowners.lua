-- The profiler's frames over 5 ms by owner (Profiler.lua NoteFrameEnd, 2026-12-03):
--   python -I Tools/offline/run.py Tools/offline/profilerspikeowners.lua [forever|retail] < /dev/null
-- Profiler.lua alone, on a clock the test moves, the game's own figure stood
-- in (C_AddOnProfiler LastTime). Frames:
--   1 the first update (only starts the count)
--   2 A 6 ms holding B 4: ours over 5, owner "A > B" (B has the most own time)
--   3 C 2 then D 3.5: ours 5.5, owner D (the biggest section, no parts)
--   4 E 1, the game's 8 for the frame before (D's): covered by our 5.5, owner D
--   5 F 0.5, the game's 9: half or more not timed, owner "(not timed...)"
--   6 G 4 alone, the game's 4.5: not over 5, nothing kept
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local now = 0
debugprofilestop = function() return now end
GetTime = function() return now / 1000 end
InCombatLockdown = function() return false end
local gameLast
Enum = Enum or {}
Enum.AddOnProfilerMetric = { LastTime = 1, RecentAverageTime = 2, CountTimeOver1Ms = 3, CountTimeOver5Ms = 4,
	CountTimeOver10Ms = 5 }
C_AddOnProfiler = {
	GetAddOnMetric = function(_, id) return id == 1 and gameLast or 0 end,
	GetOverallMetric = function() return 0 end,
	GetApplicationMetric = function() return 0 end,
}
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
local onUpdate
ns.SetOnUpdate = function(frame, fn) frame._onUpdate = fn; onUpdate = fn end
ns.Log, ns.Print, ns.ShowText, ns.Version = function() end, function() end, function() end, function() return "?" end
assert(loadfile("Profiler.lua"))("Cinematic", ns)
-- luacheck: pop

local function Work(ms) now = now + ms end
local function Section(name, ms, inner)
	return ns.Profiled(name, function()
		Work(ms)
		if inner then inner() end
	end)
end
local B = Section("B", 4)
local A = Section("A", 2, B)
local C, D, E, F, G = Section("C", 2), Section("D", 3.5), Section("E", 1), Section("F", 0.5), Section("G", 4)

collectgarbage("stop")
ns.StartProfile(9999, true, false)
local function EndFrame(game)
	gameLast = game
	onUpdate(nil, 0.016)
end
EndFrame(nil)              -- 1
A() EndFrame(0.1)          -- 2
C() D() EndFrame(6)        -- 3 (the game's 6 for frame 2: ours covers it)
E() EndFrame(8)            -- 4
F() EndFrame(9)            -- 5
G() EndFrame(4.5)          -- 6
-- 7: H 5.4 of 13 parts under 0.5 ms (tiny 10 x 0.2, tiny2 3 x 0.3) and its
-- own 2.5, with a collection step in it (2026-12-04: such a frame named no
-- part, and only 8 ms calls said a collection ran).
local tiny, tiny2 = Section("tiny", 0.2), Section("tiny2", 0.3)
local H = Section("H", 0, function()
	collectgarbage("collect")
	Work(2.5)
	for _ = 1, 10 do tiny() end
	for _ = 1, 3 do tiny2() end
end)
-- (Garbage for that collection to free.)
for i = 1, 20000 do local _ = { i } end
H() EndFrame(0.1)
EndFrame(0.1)
ns.StopProfile()
collectgarbage("restart")

local lines = ns.lastProfile.lines
local fails = 0
local function Has(pattern, what)
	for _, line in ipairs(lines) do
		if line:find(pattern, 1, true) then
			print("PASS " .. what)
			return line
		end
	end
	fails = fails + 1
	print("FAIL " .. what .. ": no line with " .. pattern)
end
local function Not(pattern, what)
	for _, line in ipairs(lines) do
		if line:find(pattern, 1, true) then
			fails = fails + 1
			print("FAIL " .. what .. ": " .. line)
			return
		end
	end
	print("PASS " .. what)
end
Has("frames over 5 ms by owner, ours figure", "ours: the owner block")
Has("    A > B: 1 frames (0 over 16 ms), average 6.0 ms, worst 6.0 ms", "ours: frame 2 owned by A > B")
Has("    D: 1 frames (0 over 16 ms), average 5.5 ms, worst 5.5 ms", "ours: frame 3 owned by D")
Has("frames over 5 ms by owner, the game's figure", "the game's: the owner block")
-- (the game's 6 (frame 2's, covered by our 6) and 8 (frame 3's, covered by our 5.5))
Has("    A > B: 1 frames (0 over 16 ms), average 6.0 ms", "the game's: frame 2 owned by A > B")
Has("    D: 1 frames (0 over 16 ms), average 8.0 ms, worst 8.0 ms", "the game's: frame 3 owned by D")
Has("    (not timed: the game counted it, no timer of ours did): 1 frames (0 over 16 ms), average 9.0 ms",
	"the game's: frame 4 not timed")
Has("frames over 5 ms, slowest first", "the frame list")
Has("owner (not timed: the game counted it, no timer of ours did): E 1.0", "the frame list: the untimed one's sections")
Has("owner A > B: A 6.0 (own: B 4.0, A 2.0)", "the frame list: A's own times")
Has("owner D: D 3.5, C 2.0", "the frame list: the sections biggest first")
Not("G 4.0", "frame 6 (not over 5) kept nowhere")
Has("H 5.4 [13 parts under 0.5 ms, 2.9 ms in all (some inside the parts above): tiny 2.00, tiny2 0.90]",
	"the frame list: a section's parts under 0.5 ms, counted and named")
local hLine = Has("owner H:", "the frame list: frame 7")
if hLine and hLine:find("KB: a collection ran in it, owner H", 1, true) then
	print("PASS the frame list: a collection in a 5 ms frame said")
else
	fails = fails + 1
	print("FAIL the frame list: a collection in a 5 ms frame said: " .. tostring(hLine))
end
local dLine = Has("owner D: D 3.5", "frame 3 again")
if dLine and not dLine:find("collection", 1, true) and not dLine:find("parts under", 1, true) then
	print("PASS no collection or small parts said where none were")
else
	fails = fails + 1
	print("FAIL no collection or small parts said where none were: " .. tostring(dLine))
end
local owners = ns.lastProfile.spikeOwners
if owners and owners.ours["A > B"] and owners.game["D"] then
	print("PASS the summary keeps the owners")
else
	fails = fails + 1
	print("FAIL the summary keeps the owners")
end
print(("profilerspikeowners: %d failed"):format(fails))
if fails > 0 then os.exit(1) end
