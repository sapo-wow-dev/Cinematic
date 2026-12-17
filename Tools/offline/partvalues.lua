-- The Profiles page's choices worked out ahead (Profiles/Profiles.lua's
-- PartValues, warmed by ns.WarmPartValues 15 s after login), offline:
--   python -I Tools/offline/run.py Tools/offline/partvalues.lua [forever|retail] < /dev/null
-- 2026-12-03: each choice was a whole copy of the defaults (~8400 keys, 640 KB
-- a choice, 29 choices on Forever), kept for the session: 3-4 ms of every
-- frame and ~8-9 MB a second from 15 to 18 s after each login (run q0df8's
-- minute after load; the first window of /cine debug perf's turn step in
-- q85ff, q9e16, qc9ff). Now only what the choice's modules write is its own,
-- the rest read from the defaults. Pins:
--   1 for every choice, the thin values read the same as a whole copy with the
--     modules on it (every key, the Nameplates rows' settings found the same);
--   2 all of them worked out keep under 2 MB (a whole copy each: fails);
--   3 a warm step (its timer's) makes under 100 KB, every choice worked out
--     (was ~690 KB a step on the bench, a whole copy and a walk it threw away);
--   4 each choice put on (ns.ApplyPart) then matches (ns.SlotPartMatches).
-- Says PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local choices = {}
for _, slot in ipairs(ns.PROFILE_SLOTS or {}) do
	for _, choice in ipairs(ns.SlotChoices(slot.key) or {}) do choices[#choices + 1] = { slot.key, choice.part } end
end
Check("choices found", #choices > 10, #choices)

-- 1: thin against a whole copy, every key.
local Serial = ns.SerialValue
local differ, rowsDiffer = {}, {}
for _, c in ipairs(choices) do
	local modules = ns.ChoiceModules(c[1], c[2], ns.CLIENT) or {}
	local full = {}
	for k, v in pairs(ns.DEFAULTS) do full[k] = v end
	full = ns.ApplyModules(modules, full, ns.CLIENT)
	local thin = ns.ApplyModules(modules, setmetatable({}, { __index = ns.DEFAULTS }), ns.CLIENT)
	local keys = {}
	for k in pairs(ns.DEFAULTS) do keys[k] = true end
	for k in pairs(full) do keys[k] = true end
	for k in pairs(thin) do keys[k] = true end
	for k in pairs(keys) do
		if Serial(full[k]) ~= Serial(thin[k]) then differ[#differ + 1] = c[1] .. "|" .. tostring(c[2]) .. " " .. k end
	end
	-- (The rows' settings, as EachRowSetting finds them: own keys only on the thin one.)
	local rowsFull, rowsThin = {}, {}
	for k in pairs(full) do if ns.MarkRowDefault(k) ~= nil then rowsFull[#rowsFull + 1] = k end end
	for k in pairs(thin) do if ns.MarkRowDefault(k) ~= nil then rowsThin[#rowsThin + 1] = k end end
	table.sort(rowsFull)
	table.sort(rowsThin)
	if table.concat(rowsFull, ",") ~= table.concat(rowsThin, ",") then rowsDiffer[#rowsDiffer + 1] = c[1] .. "|" .. tostring(c[2]) end
end
Check("1 every choice reads the same as a whole copy", #differ == 0, #differ .. " " .. table.concat(differ, "; "):sub(1, 300))
Check("1 the rows' settings found the same", #rowsDiffer == 0, table.concat(rowsDiffer, "; "))
-- (EachRowSetting skips a key with a default without asking: true only while MarkRowDefault says nil to each.)
do
	local ns = dofile("Tools/offline/load.lua")("forever")
	local asked = {}
	for k in pairs(ns.DEFAULTS) do if ns.MarkRowDefault(k) ~= nil then asked[#asked + 1] = tostring(k) end end
	table.sort(asked)
	Check("1 a setting with a default is never a row's (EachRowSetting skips it unasked)", #asked == 0,
		table.concat(asked, ", ", 1, math.min(#asked, 5)))
end

-- 2: all of them worked out, through the real code (SlotPartMatches asks PartValues).
ns.ForgetPartValues()
collectgarbage("collect")
local before = collectgarbage("count")
for _, c in ipairs(choices) do ns.SlotPartMatches(c[1], c[2]) end
collectgarbage("collect")
local kept = collectgarbage("count") - before
Check("2 every choice worked out keeps under 2 MB", kept < 2048, ("%.0f KB for %d choices"):format(kept, #choices))

-- 3: the warm itself (ns.WarmPartValues, its timer steps run here one by one):
-- each step's garbage and time on the bench (was a whole copy, ~690 KB and
-- ~2.9 ms a step on the bench, with a walk of the live settings it threw away).
-- luacheck: push ignore 122
ns.ForgetPartValues()
local steps, after = {}, C_Timer.After
C_Timer.After = function(_, fn) steps[#steps + 1] = fn end
local blank = ns.OnBlankSlate
ns.OnBlankSlate = function() return false end
ns.WarmPartValues()
C_Timer.After, ns.OnBlankSlate = after, blank
local ran, kbWarm, msWarm = 0, 0, 0
while #steps > 0 and ran < 200 do
	local fn = table.remove(steps, 1)
	C_Timer.After = function(_, nextFn) steps[#steps + 1] = nextFn end
	collectgarbage("collect")
	collectgarbage("stop")
	local m0, t0 = collectgarbage("count"), os.clock()
	fn()
	kbWarm, msWarm = kbWarm + collectgarbage("count") - m0, msWarm + (os.clock() - t0) * 1000
	collectgarbage("restart")
	C_Timer.After = after
	ran = ran + 1
end
-- (The first step waits WARM_DELAY: one more than the choices.)
-- luacheck: pop
Check("3 the warm worked every choice out", ran == #choices + 1, ran)
Check("3 a warm step makes under 100 KB", kbWarm / #choices < 100,
	("%.0f KB, %.2f ms a step (the bench's Lua)"):format(kbWarm / #choices, msWarm / #choices))

-- 4: each put on, then it matches. (The Edit Mode layout switch after it left
-- out: the stand-in's layout info isn't the game's, and it isn't what's tested.)
ns.SwitchProfileLayout = nil
local wrong = {}
for _, c in ipairs(choices) do
	ns.ApplyPart(c[1], c[2])
	if not ns.SlotPartMatches(c[1], c[2]) then wrong[#wrong + 1] = c[1] .. "|" .. tostring(c[2]) end
end
Check("4 each choice put on then matches", #wrong == 0, table.concat(wrong, "; "))

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
