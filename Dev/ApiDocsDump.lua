-- /cine debug apidocs: saves the game's own API documentation (the data behind
-- /api, Blizzard_APIDocumentationGenerated) for the client you are on, as one
-- short line per function, event and table, so Tools/engine/apidocs.py can
-- read it offline and check the engine rules against it (2026-11-21). Run it
-- once per client. A kit test (Dev/TestKit.lua):
--   1 dump    loads the docs, walks them a few systems per frame (hands off),
--             saves into CinematicDB.apiDocs; "apidocs clear" drops the saved
--             copy instead (it is big)
--   2 reload  your click on Reload (that's when the game writes SavedVariables)
--   3 saved   after the login: the copy (or its absence, after clear) is there
-- ns.ApiDocsDump(arg, onDone) is the walk itself: Tools/engine/apidocs.py runs
-- this file on stand-ins (no test kit there) and calls it. Dev copy only.
local _, ns = ...

local PER_FRAME = 8 -- systems walked per frame
local KNOWN = { Name = true, Type = true, Nilable = true, InnerType = true, Mixin = true, Default = true,
	Documentation = true, Arguments = true, Returns = true, Payload = true, LiteralName = true, System = true,
	Fields = true, Values = true, Functions = true, Events = true, Tables = true, Namespace = true }

local function Client()
	if ns.isRetail then return "retail" end
	return ns.isClassicEra and "classic_era" or "forever"
end

local function Scalar(v)
	local t = type(v)
	return t == "string" or t == "number" or t == "boolean"
end

-- Every field Blizzard put on an entry that isn't one of the usual ones, as
-- " {k=v,k2={a=1}}" (sorted), so new flags (secret ones above all) show up
-- without this file knowing their names.
-- (An argument's Function / Event / Table field is its parent entry: skipped.)
local PARENT = { Function = true, Event = true, Table = true }
local function Extras(entry)
	local keys = {}
	for k, v in pairs(entry) do
		if type(k) == "string" and not KNOWN[k] and type(v) ~= "function" and not (PARENT[k] and type(v) == "table") then
			keys[#keys + 1] = k
		end
	end
	if #keys == 0 then return "" end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do
		local v = entry[k]
		if Scalar(v) then
			parts[#parts + 1] = k .. "=" .. tostring(v)
		elseif type(v) == "table" then
			local inner = {}
			for k2, v2 in pairs(v) do
				if Scalar(v2) then inner[#inner + 1] = tostring(k2) .. "=" .. tostring(v2) end
			end
			table.sort(inner)
			parts[#parts + 1] = k .. "={" .. table.concat(inner, ",") .. "}"
		end
	end
	return " {" .. table.concat(parts, ",") .. "}"
end

local function Params(list)
	if type(list) ~= "table" then return "" end
	local out = {}
	for _, p in ipairs(list) do
		if type(p) == "table" then
			local s = tostring(p.Name) .. ":" .. tostring(p.Type)
			if p.InnerType then s = s .. "<" .. tostring(p.InnerType) .. ">" end
			if p.Mixin then s = s .. "(" .. tostring(p.Mixin) .. ")" end
			if p.Nilable then s = s .. "?" end
			if p.Default ~= nil then s = s .. "=" .. tostring(p.Default) end
			out[#out + 1] = s .. Extras(p)
		end
	end
	return table.concat(out, ", ")
end

local function Systems()
	local docs = _G.APIDocumentation
	local list = docs and (docs.systems or docs.Systems)
	return docs, type(list) == "table" and list or nil
end

local function LoadDocs()
	local load = (C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
	local said = {}
	for _, name in ipairs({ "Blizzard_APIDocumentationGenerated", "Blizzard_APIDocumentation" }) do
		local ok, loaded, why = pcall(load, name)
		said[#said + 1] = name .. "=" .. (ok and tostring(loaded) .. (why and (" " .. tostring(why)) or "")
			or ("error " .. tostring(loaded)))
	end
	return table.concat(said, "; ")
end

-- Shape lines: the keys Blizzard uses at each level, so the reader can tell a
-- layout change from a missing client feature.
local function Keys(t)
	local keys = {}
	if type(t) == "table" then
		for k, v in pairs(t) do keys[#keys + 1] = tostring(k) .. ":" .. type(v) end
	end
	table.sort(keys)
	return table.concat(keys, ",")
end

local function Walk(system, out, count)
	local sysName = tostring(system.Name or "?")
	local prefix = system.Namespace and (system.Namespace .. ".") or ""
	for _, f in ipairs(system.Functions or {}) do
		out[#out + 1] = ("F %s %s%s(%s) -> (%s)%s"):format(sysName, prefix, tostring(f.Name), Params(f.Arguments),
			Params(f.Returns), Extras(f))
		count.F = count.F + 1
	end
	for _, e in ipairs(system.Events or {}) do
		out[#out + 1] = ("E %s %s(%s)%s"):format(sysName, tostring(e.LiteralName or e.Name), Params(e.Payload), Extras(e))
		count.E = count.E + 1
	end
	for _, t in ipairs(system.Tables or {}) do
		out[#out + 1] = ("T %s %s %s(%s)%s"):format(sysName, tostring(t.Name), tostring(t.Type),
			Params(t.Fields or t.Values), Extras(t))
		count.T = count.T + 1
	end
end

-- The walk: into CinematicDB.apiDocs, then onDone(dump) (its own frames:
-- a few systems each). "clear" drops the copy. Returns true when it started.
local running
function ns.ApiDocsDump(arg, onDone)
	if arg == "clear" then
		if CinematicDB then CinematicDB.apiDocs = nil end
		if onDone then onDone(nil) end
		return true
	end
	if running then
		ns.Print("API docs dump already running.")
		return false
	end
	local loadSaid = LoadDocs()
	local docs, systems = Systems()
	if not systems then
		CinematicDB.apiDocs = { client = Client(), build = select(4, GetBuildInfo()), at = date("%Y-%m-%d %H:%M"),
			load = loadSaid, shape = { "APIDocumentation " .. Keys(docs) }, lines = {}, none = true }
		if onDone then onDone(CinematicDB.apiDocs) end
		return true
	end
	running = true
	local version, build, _, toc = GetBuildInfo()
	local dump = { client = Client(), version = version, build = build, toc = toc, at = date("%Y-%m-%d %H:%M"),
		load = loadSaid, shape = {}, lines = {} }
	local first = systems[1]
	dump.shape[#dump.shape + 1] = "APIDocumentation " .. Keys(docs)
	dump.shape[#dump.shape + 1] = "system " .. Keys(first)
	for _, kind in ipairs({ "Functions", "Events", "Tables" }) do
		for _, s in ipairs(systems) do
			local e = s[kind] and s[kind][1]
			if e then
				dump.shape[#dump.shape + 1] = kind .. " " .. Keys(e)
				break
			end
		end
	end
	local count = { F = 0, E = 0, T = 0 }
	local i = 1
	local ticker
	ticker = C_Timer.NewTicker(0, function()
		local ok, err = pcall(function()
			for _ = 1, PER_FRAME do
				local s = systems[i]
				if not s then break end
				if type(s) == "table" then Walk(s, dump.lines, count) end
				i = i + 1
			end
		end)
		if ok and systems[i] then return end
		ticker:Cancel()
		running = nil
		if not ok then dump.error = tostring(err) end
		dump.counts = ("%d systems, %d functions, %d events, %d tables"):format(#systems, count.F, count.E, count.T)
		CinematicDB.apiDocs = dump
		if onDone then onDone(dump) end
	end)
	return true
end

if not ns.TestKit then return end -- (Tools/engine/apidocs.py's stand-ins: the walk alone)

ns.TestKit.Define({
	name = "apidocs",
	key = "apiDocsTest",
	title = "API docs dump",
	about = "saves the game's own API docs for Tools/engine/apidocs.py (clear: drops the saved copy)",
	putBack = function()
		CinematicDB.apiDocsWant = nil -- (step 3's note: gone with the run)
		return "the saved copy left as the run made it"
	end,
	steps = {
		{ key = "dump", title = "the game's API docs read", handsOff = true, run = function(r)
			local clear = (r.arg or ""):find("clear") ~= nil
			CinematicDB.apiDocsWant = clear and "clear" or "dump"
			local result
			local started = ns.ApiDocsDump(clear and "clear" or nil, function(dump) result = { dump = dump } end)
			if not started then return r:Fail("didn't start: one already running") end
			if not result then
				r:WaitFor("Reading the game's API docs: hands off.", { handsOff = true, check = function() return result end })
			end
			local d = result.dump
			if clear then return r:Pass("copy dropped: it leaves SavedVariables at the reload") end
			r:Log(("client %s, build %s, docs loaded: %s"):format(tostring(d.client), tostring(d.build), tostring(d.load)))
			for _, line in ipairs(d.shape or {}) do r:Log("shape " .. line) end
			if d.none then return r:Pass("no API docs on this client: its shape saved, no lines") end
			if d.error then r:Log("walk stopped: " .. d.error) end
			r:Verdict(#d.lines > 0 and not d.error, ("%s, %d lines"):format(tostring(d.counts), #d.lines))
		end },
		{ key = "reload", title = "reload to save it", run = function(r)
			r:WaitFor("Click Reload: the game writes the copy to SavedVariables as it reloads.",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "saved", title = "the copy after the login", handsOff = true, run = function(r)
			local want, d = CinematicDB.apiDocsWant, CinematicDB.apiDocs
			CinematicDB.apiDocsWant = nil
			if want == "clear" then
				return r:Verdict(d == nil, "the copy is gone after the reload")
			end
			if want ~= "dump" then return r:Skip("step 1 didn't run before the reload: nothing to look for") end
			r:Verdict(type(d) == "table" and type(d.lines) == "table", ("saved: %s, %s (%s); now python -I"
				.. " Tools/engine/apidocs.py, and run it on your other clients too"):format(tostring(d and d.client),
				tostring(d and (d.counts or (d.none and "none on this client"))), tostring(d and d.at)))
		end },
	},
})
