-- What a hub costs with its pages on and nothing in them changed from the
-- game's, on the replay bench (the user, 2026-12-03: "if I have styling on
-- but everything defaulted to game, that should have no effect on
-- performance. I want this mentality applied everywhere").
-- One case a run (each its own process: Tools/sim/inert.py runs them all and
-- sets them side by side). From the repo root:
--   python -I Tools/offline/run.py Tools/sim/inert.lua <scenario> <client> <hub> <case> [fps] < /dev/null
-- <scenario>: as Tools/sim/run.lua's (a recording under Tools/sim/scenarios/,
-- or idle, city, fight). <hub>: style, visions, atmosphere, cameras.
-- <case>:
--   leftout  the hub's part left out (CinematicDB.load<Part> = false): the floor,
--            none of its code runs.
--   off      loaded, its master switch off (Enable Style...): the page-off
--            rule's floor (Tools/offline/perfgatesmatrix.lua and kin), which
--            should already cost what leftout does.
--   inert    loaded, its master and every page switch and tab under it on,
--            and nothing in it changed: Style's settings at their defaults
--            (the game's look, theme "game"), the other hubs' ticks under
--            their pages off. Must cost what leftout does: the new rule.
-- Prints tab-separated lines for inert.py:
--   HOOK  <where the hook's function is>          one a hooksecurefunc set
--   EVENT <event> <where it was registered>      one a frame registered
--   LOOP  <the loop's frame> <share of frames>    an OnUpdate that ran
--   TIMER <where it was made> <every s>           a ticker left running
--   JOB   <job> <ms a frame> <KB a s> <runs a frame> <entry | inside>
--         (inside: it ran in another job, whose numbers have its own in them)
--   READ  <game function> <calls a s>
--   SET   <key> <value>                           what the case saved
-- luacheck: push ignore 111 112 113
local args = arg or {}
local name, client, hub, case = args[1] or "idle", args[2] or "forever", args[3] or "style", args[4] or "inert"
local fps = tonumber(args[5] or "") or 60

-- Each hub: its part's load key, its master switch, and what "nothing
-- changed" means for the settings under it.
local HUBS = {
	style = { part = "loadStyle", masters = { "styleGeneral" }, leaves = "defaults",
		-- (Combat text and Text on You default to ours, not the game's: set
		-- to the game's here, the user's case, "everything defaulted to game".)
		also = { styleTheme = "game", nameTheme = "game", plateTheme = "game", combatTextDamageBy = "game",
			combatTextHealBy = "game", combatTextPetBy = "game", selfTextBy = "game" } },
	visions = { part = "loadVisions", masters = { "visionsAll" }, leaves = "off" },
	atmosphere = { part = "loadAtmosphere", masters = { "visualEffects" }, leaves = "off" },
	cameras = { part = "loadCameras", masters = { "cameraModes" }, leaves = "off", rowsOff = true },
}
local info = HUBS[hub]
if not info then
	print("no hub " .. tostring(hub) .. " (style, visions, atmosphere, cameras)")
	os.exit(1)
end

local function Literal(value)
	if type(value) == "string" then return ("%q"):format(value) end
	if type(value) == "table" then -- (one level: the scene rows)
		local parts = {}
		for key, each in pairs(value) do
			parts[#parts + 1] = ("[%q] = %s"):format(tostring(key), type(each) == "string" and ("%q"):format(each) or tostring(each))
		end
		table.sort(parts)
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	return tostring(value)
end

-- The settings the case saves: what a fresh install writes first (the
-- migrations' done-flags among them), as a player's file has. (2026-12-03:
-- without them every migration ran on the case's settings, and step 30's
-- Combat Text tree move took combatTextHealBy away as an old combatTextHeal...
-- key: combat text read "ours" in the "everything the game's" case.)
local saved = {}
do
	local fresh = dofile("Tools/offline/load.lua")(client)
	for key, value in pairs(fresh.db) do
		-- (Not the profile picked: with one, the login loads its settings over the
		-- case's, and the bench picks none for a saved file.)
		if fresh.DEFAULTS[key] == nil and type(value) ~= "table" and key ~= "profile" and key ~= "liveProfile"
			and key ~= "profileChosen" then
			saved[key] = value
		end
	end
end
collectgarbage("collect")
if case == "leftout" then
	saved[info.part] = false
elseif case == "off" then
	for _, master in ipairs(info.masters) do saved[master] = false end
elseif case == "inert" then
	-- The switch tree, from a load of the addon as it is (ns.PageSwitchOf):
	-- every key whose chain of switches reaches the hub's master.
	local ns = dofile("Tools/offline/load.lua")(client)
	local D = ns.DEFAULTS
	local function Under(key)
		local up, steps = ns.PageSwitchOf(key), 0
		while up and steps < 10 do
			for _, master in ipairs(info.masters) do
				if up == master then return true end
			end
			up, steps = ns.PageSwitchOf(up), steps + 1
		end
		return false
	end
	local isSwitch = {}
	for key in pairs(D) do
		local up = ns.PageSwitchOf(key)
		if up then isSwitch[up] = true end
	end
	for _, master in ipairs(info.masters) do saved[master] = true end
	local function IsMaster(key)
		for _, master in ipairs(info.masters) do
			if key == master then return true end
		end
		return false
	end
	for key, value in pairs(D) do
		if Under(key) then
			-- (A page: right under the master and a switch over others. A tick
			-- there over nothing is a feature (Shoulder Cam): off with the rest.
			-- 2026-12-03: it was on as a "page", and the director rightly ran.)
			-- (And on by default, as pages are: Shoulder Cam, a switch over its own
			-- settings, is off by default, a feature.)
			local page = IsMaster(ns.PageSwitchOf(key)) and value == true and isSwitch[key]
			if info.leaves == "defaults" and (isSwitch[key] or page) then
				saved[key] = true -- (Style: every page's and tab's switch on, their looks the defaults)
			elseif info.leaves == "off" and page then
				saved[key] = true -- (the other hubs: each page on...)
			elseif info.leaves == "off" and type(value) == "boolean" then
				-- (...and what's under it off, its tabs too: a tab is a feature
				-- picked (Heal Vision's Nameplates tab fades hurt plates), so on
				-- it isn't "nothing picked". 2026-12-03: the first run had them
				-- on, and Heal Vision's plates read 664 KB/s as an inert cost.)
				saved[key] = false
			end
		end
	end
	-- (Cameras: a scene row ticked with its default camera is a camera
	-- picked, so "nothing picked" is every scene row off, through the
	-- page's own setter: what it writes, saved. 2026-12-03: with them on the
	-- director rightly ran, and the case showed nothing of its gate.)
	if info.rowsOff and ns.CameraRowOrder and ns.SetCameraRowOn then
		local db = ns.GetDB()
		local before = {}
		for key, value in pairs(db) do
			if type(value) ~= "table" then before[key] = value end
		end
		for _, id in ipairs(ns.CameraRowOrder()) do pcall(ns.SetCameraRowOn, id, false) end
		for key, value in pairs(db) do
			if type(value) ~= "table" and before[key] ~= value and saved[key] == nil then saved[key] = value end
		end
		local rows = {}
		for key, value in pairs(type(db.cameraRows) == "table" and db.cameraRows or {}) do
			if type(value) ~= "table" then rows[key] = value end
		end
		saved.cameraRows = rows
	end
	for key, value in pairs(info.also or {}) do saved[key] = value end
	ns = nil
	collectgarbage("collect")
else
	print("no case " .. tostring(case) .. " (leftout, off, inert)")
	os.exit(1)
end

-- Written as a SavedVariables file, for the bench's saved settings.
local dir = os.getenv("TEMP") or os.getenv("TMPDIR") or "."
local path = ("%s/cine-inert-%s-%s-%s.lua"):format(dir, hub, case, client)
local out = assert(io.open(path, "w"))
local keys = {}
for key in pairs(saved) do keys[#keys + 1] = key end
table.sort(keys)
out:write("CinematicDB = {\n")
for _, key in ipairs(keys) do out:write(("\t[%q] = %s,\n"):format(key, Literal(saved[key]))) end
out:write("}\n")
out:close()

-- The scenario, as run.lua finds it.
local scenario
local file = name:find("%.lua$") and name or ("Tools/sim/scenarios/" .. name .. ".lua")
local f = io.open(file, "r")
if f then
	f:close()
	scenario = dofile(file)
else
	local Synthetic = dofile("Tools/sim/synthetic.lua")
	if not Synthetic[name] then
		print("no scenario " .. name)
		os.exit(1)
	end
	scenario = Synthetic[name]()
end
local Bench = dofile("Tools/sim/bench.lua")
local frameMap = scenario.header and Bench.FrameMap(scenario, client) or nil
local bench = Bench.New({ client = client, fps = fps, saved = path, frameMap = frameMap, plateMap = scenario.plateMap })
bench:Play(scenario, { plain = true })
os.remove(path)

local function Line(...)
	local parts = { ... }
	for i = 1, #parts do parts[i] = tostring(parts[i]):gsub("[\t\n]", " ") end
	print(table.concat(parts, "\t"))
end
local function Short(where)
	return (tostring(where):gsub("^.-([%w_]+/[%w_]+%.lua:)", "%1"):gsub("^.-([%w_]+%.lua:)", "%1"))
end

for _, key in ipairs(keys) do Line("SET", key, Literal(saved[key])) end
-- Hooks set (each a hooksecurefunc's function, by where it was written).
for _, byName in pairs(bench.hooks) do
	for hookName, h in pairs(byName) do
		for _, label in pairs(h.labels) do
			Line("HOOK", (label:gsub("^hook " .. hookName:gsub("%p", "%%%0") .. " ", "")) .. " on " .. hookName)
		end
	end
end
-- Events still registered at the end.
for event, frames in pairs(bench.byEvent) do
	for frame in pairs(frames) do
		local at = rawget(frame, "_simRegAt")
		Line("EVENT", event, Short(at and at[event] or "?"))
	end
end
for frame in pairs(bench.allEvents) do Line("EVENT", "(all)", Short(rawget(frame, "_simMade") or "?")) end
-- Loops: share of frames each ran (the report's own count).
local frames = math.max(bench.count.frames, 1)
for loop, n in pairs(bench.count.onupdate or {}) do Line("LOOP", Short(loop), ("%.3f"):format(n / frames)) end
-- Tickers still running.
for _, t in ipairs(bench.timers) do
	if t.every and not t.cancelled then Line("TIMER", Short(t.made), t.every) end
end
-- Jobs (as the bench's report counts them) and the game's reads.
for _, row in ipairs(bench:JobRows()) do
	Line("JOB", row.name, ("%.4f"):format(row.ms), ("%.3f"):format(row.kbs), ("%.3f"):format(row.perFrame),
		row.entry and "entry" or "inside")
end
local seconds = math.max(bench:Seconds(), 1e-6)
for fn, n in pairs(bench.count.reads or {}) do Line("READ", fn, ("%.2f"):format(n / seconds)) end
-- luacheck: pop
