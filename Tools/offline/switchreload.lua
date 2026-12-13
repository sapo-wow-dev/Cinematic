
-- Switch against reload: a change made while playing must leave everything as
-- a fresh login with the same settings would (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/switchreload.lua <forever|retail> profiles [from [to]]
--   python -I Tools/offline/run.py Tools/offline/switchreload.lua <forever|retail> settings <profile> [from-to] [words]
--   python -I Tools/offline/run.py Tools/offline/switchreload.lua <forever|retail> plant <profile> [from-to] [words]
-- On the replay bench (Tools/sim/bench.lua: the game's frames from the last
-- calibration, alpha, points, colors and game settings kept). Each case:
--   1. log in on the starting settings, play a few seconds, make the change as
--      a player does (a profile picked, a setting's control clicked), play on;
--   2. look at everything: in the open, walking (CineMode), in a fight, after it;
--   3. log out, and log in again with what was saved (CinematicDB, the
--      character's, the game's settings), play the same, look the same way;
--   4. every difference is printed: the game's frames (by path), the game's
--      settings, Cinematic's own frames in view, and errors on one side only.
-- The same steps with no change made first (the control): what differs there
-- is the login itself or the bench, and is left out of every case.
-- A difference is a lead, not a verdict: read the code before calling it a bug.
-- "plant": a known break put in (settings written with nothing refreshed), which must
-- be found, or a clean run means nothing. (One that needs no refresh shows nothing, rightly.)
-- luacheck: push ignore 111 112 113 121 122 142 143
local client, mode, argA, argB, argC = arg[1] or "forever", arg[2] or "profiles", arg[3], arg[4], arg[5]
local FPS = 20
local BATCH = 30 -- settings clicked at once (settings mode)
-- (SETTLE after the login, CHANGED after the change: a switch keeps the UI up a while before it fades.)
local SETTLE, CHANGED, WALK, FIGHT, AFTER = 6, 40, 10, 4, 45 -- seconds played before each look
local realDofile = dofile
local Bench = realDofile("Tools/sim/bench.lua")
local TMP = (os.getenv("TEMP") or os.getenv("TMPDIR") or "."):gsub("\\", "/")
local RUN = tostring(os.time()) .. tostring(math.floor((os.clock() * 1000) % 100000)) .. tostring({}):gsub("%W", "")

-- Every setter's last values kept on the frame (_set[name] = text), from before
-- Cinematic loads: the bench keeps only some.
local function Text(v)
	local kind = type(v)
	if v == Bench.SECRET then return "secret" end
	if kind == "number" then return ("%.3g"):format(v) end
	if kind == "table" then
		return rawget(v, "_gamePath") or rawget(v, "_name") or rawget(v, "_simMade") and "frame:" .. rawget(v, "_simMade")
			or "table"
	end
	if kind == "function" then return "function" end
	return tostring(v)
end
-- (Not a look: what runs, data, or a setter whose value moves by itself.)
local SKIP = { SetScript = true, SetParent = true, SetValue = true, SetMinMaxValues = true, SetCooldown = true,
	SetAttribute = true, SetID = true, SetPropagateKeyboardInput = true, SetPoint = true, SetAllPoints = true,
	SetShown = true, SetAlpha = true, SetHitRectInsets = true, SetOwner = true, SetFormattedText = true,
	SetChecked = true, SetUserPlaced = true, SetPassThroughButtons = true, SetFrameRef = true }
dofile = function(path)
	if path ~= "Tools/offline/load.lua" then return realDofile(path) end
	local load = realDofile(path)
	return function(who, toc, onInstall)
		return load(who, toc, function(wow, ns)
			onInstall(wow, ns)
			local M = wow.Methods
			local function Keep(name, was)
				return function(f, ...)
					local set = rawget(f, "_set")
					if not set then
						set = {}
						rawset(f, "_set", set)
					end
					local parts = {}
					for i = 1, select("#", ...) do parts[i] = Text((select(i, ...))) end
					set[name] = table.concat(parts, ",")
					if was then return was(f, ...) end
				end
			end
			for name, fn in pairs(M) do
				if type(fn) == "function" and name:find("^Set%u") and not SKIP[name] then M[name] = Keep(name, fn) end
			end
			-- (Where each texture and text is made: the style pages draw on the game's own frames.)
			for _, name in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture" }) do
				local was = rawget(M, name)
				if was then
					M[name] = function(f, ...)
						local made = was(f, ...)
						local info
						for level = 2, 8 do
							info = debug.getinfo(level, "Sl")
							if not info or (info.currentline > 0 and not info.source:find("Tools/")) then break end
						end
						if type(made) == "table" and info then
							rawset(made, "_srMade", info.short_src:gsub("\\", "/") .. ":" .. info.currentline)
						end
						return made
					end
				end
			end
			-- (The ones the stand-in has no method for: kept, answering as its stub did.)
			for _, name in ipairs({ "SetScale", "SetSize", "SetWidth", "SetHeight", "SetFont", "SetTextColor",
				"SetDesaturated", "SetTexCoord", "SetFrameStrata", "SetFrameLevel", "SetShadowOffset", "SetShadowColor",
				"SetBlendMode", "SetColorTexture", "SetClampedToScreen", "SetMouseClickEnabled", "SetDrawLayer" }) do
				if not rawget(M, name) then M[name] = Keep(name, nil) end
			end
		end)
	end
end

-- (A stand-in's stub or a frame in the settings, or a table holding itself: not saved, and said.)
local unsaved = {}
local function Serialize(value, out, indent)
	local kind = type(value)
	if kind == "table" and (tostring(value) == "stub" or rawget(value, "_scripts") or #indent > 14) then
		local at = table.concat(out, "", math.max(1, #out - 6)):gsub("%s+", " ")
		if not unsaved[at] then
			unsaved[at] = true
			print("NOTE not saved, a frame or stub in the settings: " .. at:sub(-120))
		end
		out[#out + 1] = "nil"
	elseif kind == "table" then
		out[#out + 1] = "{\n"
		for k, v in pairs(value) do
			local tv = type(v)
			if (type(k) == "string" or type(k) == "number" or type(k) == "boolean")
				and (tv == "table" or tv == "string" or tv == "number" or tv == "boolean") and getmetatable(v) ~= getmetatable(Bench.SECRET) then
				out[#out + 1] = indent .. "[" .. (type(k) == "string" and ("%q"):format(k) or tostring(k)) .. "] = "
				Serialize(v, out, indent .. " ")
				out[#out + 1] = ",\n"
			end
		end
		out[#out + 1] = indent .. "}"
	elseif kind == "string" then out[#out + 1] = ("%q"):format(value)
	elseif kind == "number" then out[#out + 1] = value == math.huge and "math.huge" or value == -math.huge and "-math.huge"
		or value ~= value and "0" or ("%.17g"):format(value)
	else out[#out + 1] = tostring(value) end
end
local function Write(path, name, value)
	assert(name ~= "CinematicDB" or type(value) == "table" and tostring(value) ~= "stub" and next(value),
		"no settings to save: every case would start from a fresh install")
	local out = { name .. " = " }
	Serialize(value or {}, out, "")
	local f = assert(io.open(path, "w"))
	f:write((table.concat(out):gsub("math%.huge", "1e308")))
	f:close()
end

-- Playing -------------------------------------------------------------------------
local frameMap = Bench.FrameMap(nil, client)
assert(frameMap, "no frame map: Tools/sim/blizzard/" .. client .. ".lua")
-- (The map was taken with Cinematic fading the UI: its alphas are ours, not the game's. A login starts with
-- every frame drawn; left as they were, a faded frame nobody brings back read as a bug on the fresh side.)
for _, info in pairs(frameMap) do info.alpha = "1" end
local function Play(bench, seconds)
	for _ = 1, math.floor(seconds * FPS) do bench:Step(1 / FPS) end
end
local function Login(state)
	local opts = { client = client, fps = FPS, frameMap = frameMap, cvars = state and state.cvars,
		saved = state and state.account, savedChar = state and state.char }
	local bench = Bench.New(opts)
	bench.seenErrors = {}
	bench:Fire("PLAYER_ENTERING_WORLD", true, false)
	bench:Fire("LOADING_SCREEN_DISABLED")
	return bench
end
local made = 0
-- Logs out: the game saves both files and its settings, as Cinematic left them.
local function Logout(bench)
	bench:Fire("PLAYER_LOGOUT")
	made = made + 1
	local state = { account = ("%s/cine-sr-%s-%d.lua"):format(TMP, RUN, made),
		char = ("%s/cine-sr-%s-%dc.lua"):format(TMP, RUN, made), cvars = {} }
	Write(state.account, "CinematicDB", rawget(_G, "CinematicDB"))
	Write(state.char, "CinematicCharDB", rawget(_G, "CinematicCharDB"))
	for k, v in pairs(bench.cvars) do state.cvars[k] = v end
	return state
end
local function Forget(state)
	if state then os.remove(state.account) os.remove(state.char) end
end

-- Looking -------------------------------------------------------------------------
-- A setter never called reads as the one it starts from.
local UNSET = { SetScale = { ["1"] = true }, SetIgnoreParentAlpha = { ["false"] = true, ["nil"] = true },
	SetDesaturated = { ["false"] = true, ["nil"] = true, ["0"] = true }, SetVertexColor = { ["1,1,1"] = true, ["1,1,1,1"] = true },
	SetTexCoord = { ["0,1,0,1"] = true }, SetText = { [""] = true, ["nil"] = true } }
local function InView(f)
	local n = 0
	while type(f) == "table" and rawget(f, "_children") and n < 60 do
		if rawget(f, "_shown") == false then return false end
		local a = rawget(f, "_alpha")
		if type(a) == "number" and a < 0.01 then return false end
		f, n = rawget(f, "_parent"), n + 1
	end
	return true
end
local function Points(f)
	local list, out = rawget(f, "_simPoints"), {}
	for i, p in ipairs(list or {}) do
		out[i] = ("%s>%s.%s %s,%s"):format(Text(p[1]), p[2] and Text(p[2]) or "?", Text(p[3]), Text(p[4]), Text(p[5]))
	end
	table.sort(out)
	return table.concat(out, "; ")
end
local function Look(bench)
	local look = {}
	local function Put(key, value) look[key] = value end
	for path, f in pairs(bench.gameFrames or {}) do
		local at = "game " .. path .. " | "
		Put(at .. "shown", tostring(rawget(f, "_shown") ~= false))
		Put(at .. "alpha", Text(rawget(f, "_alpha") or 1))
		local points = Points(f)
		if points ~= "" then Put(at .. "points", points) end
		for name, value in pairs(rawget(f, "_set") or {}) do
			if not (UNSET[name] and UNSET[name][value]) then Put(at .. name, value) end
		end
	end
	for name, value in pairs(bench.cvars) do
		local default = bench.data.CVarDefault(name)
		if value ~= (default or "0") then Put("cvar " .. name, value) end
	end
	-- Cinematic's own, in view: how many of them by where they're made (the order they're made in differs).
	local own = {}
	for _, f in ipairs(bench.wow.frames) do
		local at = rawget(f, "_simMade")
		if at and not at:find("^Dev/") and not at:find("^Tools/") and not rawget(f, "_gamePath") and InView(f) then
			local regions = 0
			for _, r in ipairs(rawget(f, "_regions") or {}) do if InView(r) then regions = regions + 1 end end
			if regions > 0 or (rawget(f, "_kind") or "Frame") ~= "Frame" then own[at] = (own[at] or 0) + 1 end
		end
	end
	for at, n in pairs(own) do Put("ours " .. at .. " | in view", tostring(n)) end
	-- (Its textures and texts in view, the same way, with what was set on them.)
	local art, many = {}, {}
	local function Art(f)
		if not InView(f) then return end
		for _, region in ipairs(rawget(f, "_regions") or {}) do
			local at = rawget(region, "_srMade")
			if at and not at:find("Dev/") and InView(region) then
				local parts = { "a" .. Text(rawget(region, "_alpha") or 1) }
				for name, value in pairs(rawget(region, "_set") or {}) do
					if not (UNSET[name] and UNSET[name][value]) then parts[#parts + 1] = name .. " " .. value end
				end
				table.sort(parts)
				art[at], many[at] = art[at] or {}, (many[at] or 0) + 1
				art[at][table.concat(parts, " ")] = true
			end
		end
	end
	for _, f in pairs(bench.gameFrames or {}) do Art(f) end
	for _, f in ipairs(bench.wow.frames) do if not rawget(f, "_gamePath") then Art(f) end end
	for at, kinds in pairs(art) do
		local list = {}
		for kind in pairs(kinds) do list[#list + 1] = kind end
		table.sort(list)
		Put("art " .. at .. " | in view", many[at] .. "x " .. table.concat(list, " / "))
	end
	Put("cinemode", tostring(bench.ns.lastCinematic))
	Put("cinemode off why", tostring(bench.ns.cineOffWhy))
	-- The settings in use: one a login changes by itself isn't what you had.
	local function Settings(at, t, depth)
		for k, v in pairs(t) do
			local key = at .. tostring(k)
			if not (depth == 0 and (k == "profiles" or k == "log")) then
				if type(v) == "table" and depth < 3 then Settings(key .. ".", v, depth + 1) else Put("setting " .. key, Text(v)) end
			end
		end
	end
	if bench.ns.db then Settings("", bench.ns.db, 0) end
	for text in pairs(bench.count.errors) do Put("error " .. text, "yes") end
	for text in pairs(bench.count.stops) do Put("stopped " .. text, "yes") end
	return look
end
local function LookAround(bench)
	local looks, S = {}, bench.state
	looks.open = Look(bench)
	-- (Walking: CineMode comes on, what fades is gone. Standing only, no fade setting showed.)
	S.player.speed = 7
	bench:Fire("PLAYER_STARTED_MOVING")
	Play(bench, WALK)
	looks.walk = Look(bench)
	S.player.speed = 0
	bench:Fire("PLAYER_STOPPED_MOVING")
	Play(bench, 3)
	S.units.target = { exists = true, guid = "Creature-0-0-0-0-99-0", name = "Mob", reaction = 2, hp = 60, combat = true }
	bench:Fire("PLAYER_TARGET_CHANGED")
	S.player.combat = true
	bench:Fire("PLAYER_REGEN_DISABLED")
	Play(bench, FIGHT)
	looks.fight = Look(bench)
	S.player.combat = false
	S.units.target = nil
	bench:Fire("PLAYER_REGEN_ENABLED")
	bench:Fire("PLAYER_TARGET_CHANGED")
	Play(bench, AFTER)
	looks.after = Look(bench)
	return looks
end

-- One case: state -> change -> looks; saved -> fresh -> looks.
local WHEN = { "open", "walk", "fight", "after" }
local function Case(state, change)
	local bench = Login(state)
	Play(bench, SETTLE)
	local ok, note = true, nil
	if change then ok, note = pcall(change, bench) end
	Play(bench, CHANGED)
	local live = LookAround(bench)
	local saved = Logout(bench)
	bench = nil -- luacheck: ignore 311
	collectgarbage("collect")
	local again = Login(saved)
	Play(again, SETTLE + CHANGED)
	local fresh = LookAround(again)
	Forget(saved)
	again = nil -- luacheck: ignore 311
	collectgarbage("collect")
	local diffs = {}
	for _, when in ipairs(WHEN) do
		local keys = {}
		for k in pairs(live[when]) do keys[k] = true end
		for k in pairs(fresh[when]) do keys[k] = true end
		for k in pairs(keys) do
			local a, b = live[when][k], fresh[when][k]
			if a ~= b then
				diffs[k] = diffs[k] or {}
				diffs[k][when] = { tostring(a or "-"), tostring(b or "-") }
			end
		end
	end
	return diffs, ok, note
end

-- The first look each difference shows in, its values, and which looks have it.
local function Print(label, diffs, control, most)
	-- (Frames with no name, a bar's icons, as one line: "ViewerX.* (29)".)
	local keys, hidden, grouped, many = {}, 0, {}, {}
	for k, d in pairs(diffs) do
		if control and control[k] then
			hidden = hidden + 1
		else
			local short = k:gsub("%.%x%x%x%x%x%x%x%x+", ".*")
			many[short] = (many[short] or 0) + 1
			if not grouped[short] then keys[#keys + 1] = short end
			grouped[short] = d
		end
	end
	diffs = grouped
	table.sort(keys)
	print(("CASE %s: %d differ (%d more as with no change)"):format(label, #keys, hidden))
	for i, k in ipairs(keys) do
		if i > (most or 400) then print(("  ... %d more"):format(#keys - i + 1)) break end
		local whens, value = {}, nil
		for _, when in ipairs(WHEN) do
			if diffs[k][when] then
				whens[#whens + 1] = when
				value = value or diffs[k][when]
			end
		end
		print(("DIFF %s | %s%s | switched %s | reloaded %s | %s"):format(label, k,
			many[k] > 1 and (" (%d of them)"):format(many[k]) or "", value[1]:sub(1, 120), value[2]:sub(1, 120),
			table.concat(whens, " ")))
	end
	io.stdout:flush()
	return #keys
end

-- A player on a profile: a fresh install, the profile picked, logged out.
local function Base(profile)
	local bench = Login(nil)
	Play(bench, 2)
	assert(bench.ns.SetProfile(profile), "no profile " .. tostring(profile))
	Play(bench, SETTLE)
	local names = {}
	for _, p in ipairs(bench.ns.BUILTIN_PROFILES) do names[#names + 1] = p.name end
	local state = Logout(bench)
	-- (What was saved, read back: the login on it must be on this profile, its settings there.)
	local was = 0
	for _ in pairs(bench.ns.db) do was = was + 1 end
	local again = Login(state)
	local now = 0
	for _ in pairs(again.ns.db) do now = now + 1 end
	assert(now >= was * 0.9, ("the settings weren't kept over a login: %d of %d"):format(now, was))
	print(("BASE %s: %d settings saved, %d after the login"):format(profile, was, now))
	return state, names
end

if mode == "profiles" then
	local first, names = Base("Cinema")
	Forget(first)
	local found = 0
	for _, from in ipairs(names) do
		if not argA or from:lower() == argA:lower() then
			local state = Base(from)
			local control = Case(state, nil)
			Print(from .. " (no change)", control, nil, 40)
			for _, to in ipairs(names) do
				if to ~= from and (not argB or to:lower() == argB:lower()) then
					local diffs, ok, note = Case(state, function(bench)
						assert(bench.ns.SetProfile(to), "not switched")
					end)
					if not ok then print("FAIL " .. from .. " > " .. to .. ": " .. tostring(note)) end
					found = found + Print(from .. " > " .. to, diffs, control)
				end
			end
			Forget(state)
		end
	end
	print(("done: %d differences"):format(found))
elseif mode == "settings" or mode == "plant" then
	-- The settings' controls, as the sweep finds them (Dev/Sweep.lua Collect); each
	-- changed as a click would, a batch at a time: argB "1-60" does those only.
	local profile = argA or "Cinema"
	local function Controls(ns)
		ns.MakeLazyPages("switch against reload")
		if ns.MapTabContainers then ns.MapTabContainers() end
		if ns.RefreshOptions then ns.RefreshOptions() end
		local list, seen, had = {}, {}, {}
		for _, page in ipairs(ns.SettingsPages()) do
			local function Walk(f, depth)
				if depth > 40 or seen[f] then return end
				seen[f] = true
				if type(f.Refresh) == "function" and f.GetObjectType and f:GetObjectType() == "CheckButton" and f:GetScript("OnClick")
					and f.sweepValue == nil then
					local id = ns.SettingIdOf(f)
					if id and not had[id] then
						had[id] = true
						list[#list + 1] = { id = id, frame = f, page = tostring(page.name or "Cinematic") }
					end
				end
				for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth + 1) end
			end
			Walk(page.canvas, 0)
		end
		table.sort(list, function(a, b) return a.id < b.id end)
		return list
	end
	local state = Base(profile)
	local probe = Login(state)
	Play(probe, 1)
	local ids = {}
	for _, c in ipairs(Controls(probe.ns)) do
		if not argC or (c.id .. " " .. c.page):lower():find(argC:lower(), 1, true) then ids[#ids + 1] = c.id end
	end
	probe = nil -- luacheck: ignore 311
	collectgarbage("collect")
	local from, to = (argB or ""):match("^(%d+)%-(%d+)$")
	from, to = tonumber(from) or 1, math.min(tonumber(to) or #ids, #ids)
	print(("%d checkboxes; doing %d to %d"):format(#ids, from, to))
	local control = Case(state, function(bench) Controls(bench.ns) end)
	Print(profile .. " (pages opened, nothing changed)", control, nil, 40)
	-- (A batch clicked at once; what differs is narrowed to the one setting it
	-- takes by halves. A difference that needs two is said so.)
	local found, told, taken, untaken = 0, {}, {}, {}
	local function Try(list)
		local want, left = {}, 0
		for _, id in ipairs(list) do want[id] = true left = left + 1 end
		local diffs, ok, note = Case(state, function(bench)
			local controls = Controls(bench.ns)
			-- (The settings window open while it's clicked and a moment after, as a player has it: kept
			-- answers ask again only then, ns.SettingsGate. Closed, the vignette read as a bug, 2026-12-12.)
			local open = bench.ns.shownSettingsCanvases
			open.switchreload = true
			Play(bench, 1)
			for _, c in ipairs(controls) do
				if want[c.id] then
					c.frame:Refresh()
					local was = c.frame:GetChecked() and true or false
					c.frame:SetChecked(not was)
					local good, err = pcall(c.frame:GetScript("OnClick"), c.frame, "LeftButton")
					if not good then print("FAIL click " .. c.id .. ": " .. tostring(err)) end
					-- (A click that took reads back changed: one that didn't tests nothing, and is said.)
					c.frame:Refresh()
					if good and (c.frame:GetChecked() and true or false) == was then untaken[c.id] = true else taken[c.id] = true end
				end
			end
			Play(bench, 2)
			open.switchreload = nil
		end)
		if not ok then print("FAIL " .. table.concat(list, " ", 1, math.min(#list, 4)) .. ": " .. tostring(note)) end
		for k in pairs(diffs) do if control[k] or told[k] then diffs[k] = nil end end
		return diffs
	end
	-- (The planted break: each setting written as its click would, with nothing
	-- refreshed, the mistake this looks for. Found, or the check sees nothing.)
	if mode == "plant" then
		local function Copy(v)
			if type(v) ~= "table" then return v end
			local out = {}
			for k, x in pairs(v) do out[k] = Copy(x) end
			return out
		end
		local function Same(a, b)
			if type(a) ~= "table" or type(b) ~= "table" then return a == b end
			for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
			for k in pairs(b) do if a[k] == nil then return false end end
			return true
		end
		local tried, caught = 0, 0
		for n = from, to do
			local bench, set = Login(state), {}
			Play(bench, 1)
			local list, before = Controls(bench.ns), {}
			for k, v in pairs(bench.ns.db) do if k ~= "profiles" and k ~= "log" then before[k] = Copy(v) end end
			for _, c in ipairs(list) do
				if c.id == ids[n] then
					c.frame:Refresh()
					c.frame:SetChecked(not c.frame:GetChecked())
					pcall(c.frame:GetScript("OnClick"), c.frame, "LeftButton")
				end
			end
			for k, v in pairs(bench.ns.db) do
				if k ~= "profiles" and k ~= "log" and not Same(before[k], v) then set[k] = { Copy(v) } end
			end
			for k in pairs(before) do if bench.ns.db[k] == nil then set[k] = {} end end
			local diffs = Case(state, function(b)
				Controls(b.ns)
				for k, v in pairs(set) do b.ns.db[k] = v[1] end
			end)
			for k in pairs(diffs) do if control[k] or k:find("^setting ") then diffs[k] = nil end end
			tried = tried + 1
			if next(diffs) then caught = caught + 1 end
			Print("planted " .. ids[n], diffs, nil, 3)
		end
		print(("done: %d of %d settings written with no refresh were found"):format(caught, tried))
		Forget(state)
		return
	end
	local function Narrow(list, key)
		while #list > 1 do
			local half = math.floor(#list / 2)
			local a, b = {}, {}
			for i, id in ipairs(list) do if i <= half then a[#a + 1] = id else b[#b + 1] = id end end
			if Try(a)[key] then list = a elseif Try(b)[key] then list = b else return nil, list end
		end
		return list[1]
	end
	local i = from
	while i <= to do
		local batch = {}
		for k = i, math.min(i + BATCH - 1, to) do batch[#batch + 1] = ids[k] end
		for _ = 1, 12 do -- (so many finds a batch at most)
			local diffs = Try(batch)
			local key
			for k in pairs(diffs) do if not key or k < key then key = k end end
			if not key then break end
			local one, few = Narrow(batch, key)
			local alone = one and Try({ one }) or diffs
			found = found + Print(one and ("setting " .. one) or ("settings together (" .. #few .. "): " .. table.concat(few, " ")),
				alone, nil, 30)
			for k in pairs(alone) do told[k] = true end
			told[key] = true
			if one then
				for n = #batch, 1, -1 do if batch[n] == one then table.remove(batch, n) end end
			end
		end
		print(("%d-%d done"):format(i, math.min(i + BATCH - 1, to)))
		io.stdout:flush()
		i = i + BATCH
	end
	Forget(state)
	local yes, no = 0, {}
	for _ in pairs(taken) do yes = yes + 1 end
	for id in pairs(untaken) do if not taken[id] then no[#no + 1] = id end end
	table.sort(no)
	print(("clicks: %d changed their setting, %d didn't: %s"):format(yes, #no, table.concat(no, " ")))
	print(("done: %d differences"):format(found))
else
	print("usage: switchreload.lua <forever|retail> profiles|settings|plant ...")
	os.exit(1)
end
-- luacheck: pop
