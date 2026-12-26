-- /cine debug stylewalk (Dev/StyleWalkTest.lua) run in the Menu Lab's window before it's queued: each step finishes,
-- nothing errors, your settings are as they were.
--   python -I Tools/offline/run.py Tools/offline/stylewalkkit.lua <forever|retail> <step number, 1 to 11>
-- (What it finds wrong with a page is printed, not failed: the lab lacks much of what the game shows. The run's own.)
-- luacheck: ignore 111 112 113 121 122 143 212 431
local client, step = arg and arg[1] or "forever", arg and arg[2] or "1"
local fails = 0
local function Check(ok, text, more)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text .. (not ok and more and " (" .. more .. ")" or ""))
end
local function Ser(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, words = {}, {}
	for key in pairs(v) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do
		local each = Ser(v[key])
		if each ~= "{}" then words[#words + 1] = tostring(key) .. "=" .. each end
	end
	return "{" .. table.concat(words, ",") .. "}"
end
-- (Edit Mode, for the minimap's size: q5181 and q1c03 left the player's layout at another. start: its size before the run,
-- 2 as those left retail's, which the test mends to 1.)
local EditMode = dofile("Tools/offline/editmodefake.lua")
local start = tonumber(arg and arg[3] or "") or 1.2
local real = dofile
dofile = function(path, ...)
	local made = real(path, ...)
	if step ~= "7" or not path:find("offline/load.lua", 1, true) then return made end
	return function(c, toc, before, ...)
		return made(c, toc, function(...)
			if before then before(...) end
			EditMode.Install()
			EditMode.Set(start)
		end, ...)
	end
end
_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
	local db = ns.GetDB()
	local function Snap()
		local made = {}
		for key, value in pairs(db) do
			if type(key) == "string" and not key:find("Log$") and not key:find("^styleWalkTest") and not key:find("^testQueue") and not key:find("^slashUsage") and key ~= "log"
				and not key:find("^hub") and not key:find("^savedCVar") and key ~= "sectionsOpen"
				and key ~= "farNamesLeftoversV2" then -- (a login's own note, written a moment after it)
				made[key] = Ser(value) ~= "{}" and Ser(value) or nil
			end
		end
		return made
	end
	local before = Snap()
	local now, timers = 1000, {}
	GetTime = function() return now end
	IsShiftKeyDown = function() return false end
	debugprofilestop = function() return os.clock() * 1000 end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
		timers[#timers + 1] = t
		return t
	end
	local shots = 0
	Screenshot = function() shots = shots + 1 end
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	ns.IsCineModeOn = function() return false end
	ns.HandleSlash("debug stylewalk " .. step)
	local log, done
	for _ = 1, 40000 do
		now = now + 0.05
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.off then
				table.remove(timers, i)
			elseif t.at <= now then
				if t.every then t.at = now + t.every else table.remove(timers, i) end
				t.fn(t)
			end
		end
		Flush(SettingsPanel, 0.05)
		log = CinematicDB.styleWalkTestLog
		done = log and log[#log] and log[#log]:find("DONE: ", 1, true) and log[#log] or done
		if not done then
			for i = math.max(1, #(log or {}) - 6), #(log or {}) do if log[i]:find("DONE: ", 1, true) then done = log[i] end end
		end
		if done then break end
	end
	for _, line in ipairs(log or {}) do
		if line:find("verdict", 1, true) or line:find("FAIL", 1, true) or line:find("DONE", 1, true) or line:find("rror", 1, true) or line:find("put back", 1, true) or line:find("the picture never follows: ", 1, true)
			or line:find("font ways", 1, true) or line:find("fonts given back", 1, true) then
			print("  | " .. line:sub(1, 300))
		end
	end
	Check(done, "the run finishes")
	print(("  %.0f s of the game's time, %d shots"):format(now - 1000, shots))
	local left, after = {}, Snap()
	for key, value in pairs(before) do
		if after[key] ~= value and not (after[key] == nil and value == Ser(ns.DEFAULTS[key])) then left[#left + 1] = key .. ": " .. value:sub(1, 60) .. " > " .. tostring(after[key]):sub(1, 60) end
	end
	for key, value in pairs(after) do if before[key] == nil and value ~= Ser(ns.DEFAULTS[key]) then left[#left + 1] = key .. ": none > " .. value:sub(1, 60) end end
	table.sort(left)
	Check(#left == 0, "your settings are as they were", table.concat(left, " | "):sub(1, 600))
	if step == "7" then
		local want = client == "retail" and start == 2 and 1 or start
		Check(EditMode.fake.saves > 0, "Edit Mode is written by the page")
		Check(math.abs(MinimapCluster:GetSettingValue(2) - want * 100) < 0.01 and MinimapCluster:GetSettingValue(0) == 0, "Edit Mode's minimap is as it was",
			tostring(MinimapCluster:GetSettingValue(2)) .. ", " .. tostring(MinimapCluster:GetSettingValue(0)))
	end
end
local out = ("Tools/style-lab/out/stylewalkkit-%s-%s.json"):format(client, step)
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=personal style,on=styleGeneral")
os.remove(out)
print(("%s stylewalkkit %s %s"):format(fails == 0 and "PASS" or "FAIL", client, step))
os.exit(fails == 0 and 0 or 1)
