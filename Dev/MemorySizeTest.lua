-- /cine debug memsize: where the dev copy's memory goes (the AddOns list's
-- "Memory Usage"), in game. Nothing for you to do: it runs and says DONE.
-- Steps:
--   1 total    the AddOns list's number (no collection first, as the list
--              shows it) and after a full collection: the difference was
--              garbage waiting
--   2 tables   every table Cinematic keeps, sized: CinematicDB by key,
--              CinematicCharDB, ns by key, Cinematic's other globals; the
--              size worked out per object (Lua 5.1's sizes) and scaled by a
--              sample measured here; frames reached counted, not walked (the
--              game's own hang off them); what's left over is code, closures'
--              upvalues and frames' fields
--   3 store    the calibration minutes' own saved file (CinematicCalibration,
--              2026-12-03): not loaded at login, nothing left in CinematicDB,
--              and what loading it costs (it's then loaded for this session).
--              Already loaded (the first login after the move loads it): a
--              Reload button
--   4 storeafter  after that reload: not loaded, then measured (skipped
--              when step 3 measured it)
-- Its numbers in CinematicDB.memSizeTestData (each run's, by date). Into
-- CinematicDB.memSizeTestLog. Dev copy only. (No gamepad gate: nothing here
-- depends on the input mode.)
local ADDON_NAME, ns = ...

local STORE = "CinematicCalibration"
local MB = 1024 -- (KB in a MB: the game's numbers are KB)

-- (Looked up when called: the offline stand-in sets them after load.)
local function Update() _G.UpdateAddOnMemoryUsage() end
local function Memory() return _G.GetAddOnMemoryUsage(ADDON_NAME) end
local function Collected()
	collectgarbage("collect")
	Update()
	return Memory()
end

local function Data()
	CinematicDB.memSizeTestData = CinematicDB.memSizeTestData or {}
	local key = date("%Y-%m-%d %H:%M")
	CinematicDB.memSizeTestData[key] = CinematicDB.memSizeTestData[key] or {}
	return CinematicDB.memSizeTestData[key]
end

-- Bytes per object, Lua 5.1 on 64 bits: a table 56, an array slot 16, a
-- hash slot 40, a string 25 + its length (each string once: they're shared).
-- The scale from a sample measured in this run puts it right.
local function IsSecret(v) return issecretvalue and issecretvalue(v) or false end
local function IsFrame(t)
	return type(rawget(t, 0)) == "userdata"
end

local Sizer = {}
Sizer.__index = Sizer
local function NewSizer(r)
	-- (_G and the game's own tables Cinematic holds aren't walked into.)
	local seen = { [_G] = true }
	return setmetatable({ seen = seen, frames = 0, gameFrames = 0, frameBytes = 0, nodes = 0, r = r }, Sizer)
end
-- (A frame's own fields are walked when it's Cinematic's: named Cinematic...
-- or unnamed. A named game frame isn't: the game's fields hang off it. Run
-- q5245: 113 MB of 127 MB was left over with no frame walked.)
local function OwnFrame(frame)
	local ok, name = pcall(frame.GetName, frame)
	if not ok or IsSecret(name) then return false end
	return name == nil or (type(name) == "string" and name:find("^Cinematic") ~= nil)
end
-- (Yields now and then: a walk of tens of MB would hold the frame.)
function Sizer:Tick()
	self.nodes = self.nodes + 1
	if self.nodes % 40000 == 0 and self.r then self.r:Sleep(0) end
end
function Sizer:Size(root)
	local total, stack = 0, { root }
	while #stack > 0 do
		local v = table.remove(stack)
		local kind = type(v)
		if IsSecret(v) or self.seen[v] then -- luacheck: ignore 542
		elseif kind == "string" then
			self.seen[v] = true
			total = total + 25 + #v
		elseif kind == "table" then
			self.seen[v] = true
			self:Tick()
			local frame = IsFrame(v)
			if frame and not OwnFrame(v) then
				self.gameFrames = self.gameFrames + 1
			else
				if frame then self.frames = self.frames + 1 end
				local n, hash = #v, 0
				for k, x in pairs(v) do
					if not (type(k) == "number" and k >= 1 and k <= n and k % 1 == 0) then hash = hash + 1 end
					stack[#stack + 1] = k
					stack[#stack + 1] = x
				end
				local slots = 0
				if hash > 0 then slots = 1 while slots < hash do slots = slots * 2 end end
				local bytes = 56 + 16 * n + 40 * slots
				total = total + bytes
				if frame then self.frameBytes = self.frameBytes + bytes end
			end
		end
	end
	return total
end

-- A sample like the saved tables (string keys, short strings, lists),
-- measured with the collector stopped: its real size over the worked-out one.
local function Scale(r)
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	local sample = {}
	for i = 1, 20000 do
		sample[i] = { header = "row " .. i, at = i * 0.5, ["key" .. (i % 50)] = "value " .. i, list = { i, i + 1 } }
	end
	local real = (collectgarbage("count") - before) * 1024
	collectgarbage("restart")
	local worked = NewSizer(nil):Size(sample)
	sample = nil -- luacheck: ignore 311
	r:Log(("sample: %.0f KB measured, %.0f KB worked out: scale %.2f"):format(real / 1024, worked / 1024, real / worked))
	return real / worked
end

local function Rows(t, sizer, scale)
	local rows = {}
	for k, v in pairs(t) do
		if type(v) == "table" and not IsSecret(v) then
			rows[#rows + 1] = { k = tostring(k), kb = sizer:Size(v) * scale / 1024 }
		end
	end
	table.sort(rows, function(a, b) return a.kb > b.kb end)
	local sum = 0
	for _, row in ipairs(rows) do sum = sum + row.kb end
	return rows, sum
end

local function LogRows(r, label, rows, sum, top)
	r:Log(("%s: %.1f MB"):format(label, sum / MB))
	local shown = 0
	for i = 1, math.min(top, #rows) do
		if rows[i].kb < 100 then break end
		r:Log(("  %7.2f MB  %s"):format(rows[i].kb / MB, rows[i].k))
		shown = shown + rows[i].kb
	end
	if sum - shown >= 100 then r:Log(("  %7.2f MB  the other %d"):format((sum - shown) / MB, #rows - math.min(top, #rows))) end
end

-- The store not loaded: loaded now, memory before and after.
local function MeasureStore(r)
	r:Verdict(true, "not loaded at login")
	local before = Collected()
	local minutes, why = ns.SimCalibrationMinutes()
	local after = Collected()
	if not minutes then return r:Fail("the store: " .. tostring(why)) end
	local names = {}
	for key in pairs(minutes) do names[#names + 1] = tostring(key) end
	table.sort(names)
	-- (Its saved table counts on the store's own line in the AddOns list, not
	-- the dev copy's: run q5245 read -0.0 MB on the dev copy's.)
	local store = _G.GetAddOnMemoryUsage(STORE)
	local data = Data()
	data.store, data.withoutStore, data.devAfterStore = store, before, after
	r:Log(("minutes there: %d (%s)"):format(#names, table.concat(names, ", ")))
	r:Log(("the store, loaded now (till the next reload): %.1f MB on its own line; the dev copy %.1f MB without "
		.. "it, %.1f MB with it"):format(store / MB, before / MB, after / MB))
	r:Verdict(store > 1024, ("the minutes' memory is the store's: %.1f MB"):format(store / MB))
	r:Verdict(#names > 0, "the minutes are in the store")
end

ns.TestKit.Define({
	name = "memsize",
	key = "memSizeTest",
	title = "Where the memory goes",
	about = "the dev copy's memory taken apart: garbage, saved settings, ns, the rest; nothing to do",
	context = function()
		local loaded = C_AddOns.IsAddOnLoaded(STORE)
		return ("calibration store loaded: %s; moved: %s"):format(tostring(loaded),
			tostring(CinematicDB.simCalibrationMoved))
	end,
	steps = {
		{ key = "total", title = "the AddOns list's number and after a collection", handsOff = true, seconds = 5,
			run = function(r)
				Update()
				local shown = Memory()
				local collected = Collected()
				local data = Data()
				data.shown, data.collected = shown, collected
				r:Log(("memory: %.1f MB as the AddOns list shows it, %.1f MB after a full collection: %.1f MB was "
					.. "garbage waiting"):format(shown / MB, collected / MB, (shown - collected) / MB))
				r:Verdict(collected > 0 and shown >= collected, "both read")
			end },
		{ key = "tables", title = "every table Cinematic keeps, sized", handsOff = true, seconds = 20, run = function(r)
			local scale = Scale(r)
			local collected = Collected()
			local sizer = NewSizer(r)
			local data = Data()
			-- (Saved settings first: ns.db and the rest reach into them, counted there once.)
			local dbRows, dbSum = Rows(CinematicDB, sizer, scale)
			LogRows(r, "CinematicDB (saved settings)", dbRows, dbSum, 12)
			local charSum = sizer:Size(CinematicCharDB or {}) * scale / 1024
			r:Log(("CinematicCharDB: %.2f MB"):format(charSum / MB))
			local nsRows, nsSum = Rows(ns, sizer, scale)
			LogRows(r, "ns (the addon's own tables, not reached from the saved settings)", nsRows, nsSum, 20)
			local globals = {}
			for name, v in pairs(_G) do
				if type(name) == "string" and name:find("^Cinematic") and type(v) == "table" and not IsSecret(v)
					and not IsFrame(v) and name ~= "CinematicCalibrationDB" and name ~= "CinematicRecorderDB" then
					globals[name] = v
				end
			end
			local gRows, gSum = Rows(globals, sizer, scale)
			LogRows(r, "other Cinematic globals", gRows, gSum, 5)
			-- (Cinematic's named frames held only in file locals: found by the
			-- game's own list of frames.)
			local held, frame, ownNamed = {}, EnumerateFrames(), 0
			while frame do
				if not sizer.seen[frame] and frame:IsForbidden() ~= true then
					local ok, name = pcall(frame.GetName, frame)
					if ok and type(name) == "string" and not IsSecret(name) and name:find("^Cinematic") then
						held[name], ownNamed = frame, ownNamed + 1
					end
				end
				frame = EnumerateFrames(frame)
			end
			local hRows, hSum = Rows(held, sizer, scale)
			LogRows(r, ("Cinematic's named frames not reached from ns (%d)"):format(ownNamed), hRows, hSum, 5)
			local tables = dbSum + charSum + nsSum + gSum + hSum
			local rest = collected - tables
			r:Log(("frames walked: %d, Cinematic's or unnamed, their fields %.1f MB (in the numbers above); game "
				.. "frames reached and not walked: %d"):format(sizer.frames, sizer.frameBytes * scale / 1024 / MB,
				sizer.gameFrames))
			r:Log(("tables %.1f MB of %.1f MB; the rest %.1f MB: code, closures' upvalues (file locals)"):format(
				tables / MB, collected / MB, rest / MB))
			data.scale, data.db, data.char, data.ns, data.globals, data.rest = scale, dbSum, charSum, nsSum, gSum, rest
			data.frames, data.frameKb = hSum, sizer.frameBytes * scale / 1024
			data.dbTop = {}
			for i = 1, math.min(8, #dbRows) do data.dbTop[dbRows[i].k] = ("%.0f"):format(dbRows[i].kb) end
			data.nsTop = {}
			for i = 1, math.min(12, #nsRows) do data.nsTop[nsRows[i].k] = ("%.0f"):format(nsRows[i].kb) end
			r:Verdict(scale > 0.5 and scale < 2, ("the sample's scale is sane: %.2f"):format(scale))
			r:Verdict(tables > 0 and tables <= collected * 1.1, ("tables %.1f MB, within the %.1f MB total"):format(
				tables / MB, collected / MB))
		end },
		{ key = "store", title = "the calibration minutes' own saved file", handsOff = true, seconds = 10,
			run = function(r)
				CinematicDB.memSizeTestStoreReload = nil
				r:Verdict(CinematicDB.simCalibration == nil, "no minutes left in CinematicDB: "
					.. tostring(CinematicDB.simCalibrationMoved))
				if C_AddOns.IsAddOnLoaded(STORE) then
					-- (The first login after the move loads it: a reload shows a normal login.)
					r:Log("loaded already (the move at this login loads it): one reload, then it's measured")
					CinematicDB.memSizeTestStoreReload = true
					r:WaitFor("Reload, to see a login without the minutes", { check = function() return false end,
						buttons = { { kind = "reload" } }, handsOff = true })
					return
				end
				MeasureStore(r)
			end },
		{ key = "storeafter", title = "the store after the reload", handsOff = true, seconds = 10, run = function(r)
			if not CinematicDB.memSizeTestStoreReload then return r:Skip("measured in the step before: no reload needed") end
			CinematicDB.memSizeTestStoreReload = nil
			if C_AddOns.IsAddOnLoaded(STORE) then return r:Fail("still loaded after the reload: something loads it at login") end
			MeasureStore(r)
		end },
	},
})
