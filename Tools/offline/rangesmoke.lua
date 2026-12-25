-- /cine prerelease's Range Vision smoke check (Dev/Prerelease.lua), on the
-- stand-in before it goes in game (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/rangesmoke.lua [forever|retail]
-- It passes as it is, with Range Vision off and on before it, every setting
-- back after; it fails when a look doesn't show; and cut off in the middle
-- (its steps stop, as /cine prerelease stop does) its own timer puts all back.
IsItemInRange = function() end -- luacheck: ignore 111 121 (the game has it: the Distance look needs it)
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, Check = env.ns, env.Check
env.cvars.findYourselfAnywhere = "0" -- (a client with the game's Self Highlight)
C_Texture.GetAtlasInfo = function(atlas) -- luacheck: ignore 122
	return { file = "atlas:" .. tostring(atlas), width = 32, height = 32, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0,
		bottomTexCoord = 1 }
end
InCombatLockdown = function() return false end -- luacheck: ignore 111 121
ns.ProfileChosen = function() return true end
ns.db.enabled = true
-- (Its own timers, which the Range Vision stand-in leaves out.)
local waiting, cut = {}, false
local after = C_Timer.After
C_Timer.After = function(seconds, fn) -- luacheck: ignore 122
	local from = debug.getinfo(2, "S")
	for level = 2, 6 do
		local info = debug.getinfo(level, "S")
		if info and info.source:find("Prerelease", 1, true) then from = info end
	end
	if from and from.source:find("Prerelease", 1, true) then
		waiting[#waiting + 1] = { at = env.now + seconds, fn = fn, long = seconds > 10 }
		return
	end
	return after(seconds, fn)
end
local smoke
for _, each in ipairs(ns.PrereleaseSmoke) do if each.name:find("^range vision") then smoke = each end end
Check(smoke ~= nil, "in /cine prerelease")
-- (A run going, as its steps ask: the file's own run, past the functions that hold it.)
local function Up(fn, name)
	for i = 1, 60 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return i, v end
	end
end
local _, later = Up(smoke.fn, "Later")
debug.setupvalue(later, (Up(later, "run")), { errors = {}, results = {}, counts = {} })
local function Copy(t)
	local c = {}
	for k, v in pairs(t) do if k:find("[rR]ange") or k:find("^tabOn") then c[k] = v end end
	return c
end
local function Same(a, b)
	for k, v in pairs(a) do if b[k] ~= v and type(v) ~= "table" then return false, k end end
	for k, v in pairs(b) do if a[k] == nil and type(v) ~= "table" then return false, k end end
	return true
end
local function RunIt(seconds)
	local status, detail
	local now, why = smoke.fn(function(s, d) status, detail = s, d end)
	status, detail = status or now, detail or why
	local stop = env.now + (seconds or 40)
	while env.now < stop do
		env.Run(0.05)
		local i = 1
		while waiting[i] do
			local w = waiting[i]
			if w.at <= env.now then
				table.remove(waiting, i)
				if not cut or w.long then w.fn() end
			else
				i = i + 1
			end
		end
	end
	return status, detail
end
for _, on in ipairs({ false, true }) do
	ns.db.handleRangeHint = on
	ns.RangeLooksRefresh()
	local before = Copy(ns.db)
	local status, detail = RunIt()
	Check(status == "pass", ("Range Vision %s before: %s, %s"):format(on and "on" or "off", tostring(status), tostring(detail)))
	local same, key = Same(before, Copy(ns.db))
	Check(same, "  every setting back " .. tostring(key or ""))
end
local active = ns.RangeLooks.Active
ns.RangeLooks.Active = function()
	local copy = {}
	for look in pairs(active()) do if ns.RangeLookTab(look) ~= ns.RangeLookTab("rangeLookPlate") then copy[look] = true end end
	return copy
end
local status, detail = RunIt()
Check(status == "fail" and tostring(detail):find("rangeLookPlate brackets", 1, true), "a look that doesn't show: " .. tostring(detail))
ns.RangeLooks.Active = active
ns.db.handleRangeHint = false
local before = Copy(ns.db)
cut = true
status = RunIt()
local same, key = Same(before, Copy(ns.db))
Check(status == nil and same, "cut off in the middle: all back by its own timer " .. tostring(key or ""))
env.Done("rangesmoke")
