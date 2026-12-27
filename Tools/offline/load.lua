-- Loads the addon outside WoW (Lua 5.1, from the repo root): the .toc's
-- files in order, on a stand-in for the game (wow.lua), then the saved
-- settings arriving (ADDON_LOADED) and logging in, as a fresh install.
-- Returns ns, the addon's namespace, and the stand-in.
--
--   local ns, wow = dofile("Tools/offline/load.lua")("forever")
--
-- What the load cost is kept in wow.loadCost (loadcost.lua shows it): per
-- file, the ms to compile and to run it, the Lua KB it made and the frames;
-- per login event, its handlers' ms and KB by the file that made their frame.
-- Lua work on the stand-in only: the game's own side of a call (a frame made,
-- a texture set) isn't in it, so the frames count stands in for that.

return function(client, toc, onInstall)
	package.path = "Tools/offline/?.lua;" .. package.path
	local wow = dofile("Tools/offline/wow.lua")
	wow.Install(client)
	-- (Touch mode: Tools/addon-kit/touchmap.lua sets CINE_TOUCH_MODE to a table.)
	local touchMode = rawget(_G, "CINE_TOUCH_MODE")
	local ns = {}
	if type(touchMode) == "table" then
		touchMode.wow, touchMode.ns = wow, ns
		wow.touchSetting = function() return ns.SweepCurrentKey and ns.SweepCurrentKey() or nil end
		wow.StartTouches()
	end
	-- (Tools/style-lab: real layout, before any frame is made. ns too, still
	-- empty: the replay bench catches ns.Profiled as Profiler.lua makes it.)
	if onInstall then onInstall(wow, ns) end
	toc = toc or "Cinematic.toc"
	local addonName = toc:match("([^/]+)%.toc$")

	-- (run.py's fine clock, else os.clock: whole ms on Windows.)
	local clock = rawget(_G, "CINE_CLOCK") or os.clock
	local frames = wow.frames
	-- The collector held off while a piece runs, so the KB it made is all
	-- there (not less what a collection took back in the middle). A piece's
	-- garbage is at most a few MB: held off per piece, never the whole load.
	-- (Only for loadcost.lua's run, the one that shows the KB: stopping and restarting the collector
	-- around every file and handler, with files loaded from the kept bytecode, corrupted the heap and
	-- ended about 1 run in 4 of panelpagematrix with no message, exit 0xC0000374, 2026-12-19.)
	local function Measure(fn, ...)
		local held = wow.timeModules
		if held then collectgarbage("stop") end
		local kb, at = collectgarbage("count"), clock()
		local ok, err = pcall(fn, ...)
		local ms, made = (clock() - at) * 1000, collectgarbage("count") - kb
		if held then collectgarbage("restart") end
		return ok, err, ms, math.max(0, made)
	end
	local cost = { files = {}, events = {}, madeBy = {}, modules = {} }
	wow.loadCost = cost
	local current, inEvent -- (the file running now; the event being sent)

	-- A part's code (Modules.lua's ns.Module) waits for ADDON_LOADED and runs
	-- in Locales.lua's handler there: with wow.timeModules (set in onInstall:
	-- loadcost.lua), each part's run is measured and put down to its file.
	-- (A tail call, so ns.Module still reads its caller's file off the stack.)
	-- Likewise the functions files hand to ns.OnLanguage (Locales.lua: run
	-- in the same handler, after the parts), as part "(language)".
	local function Timed(name, fn)
		local row = { path = current or "(after load)", module = name, ms = 0, kb = 0 }
		return function(...)
			row.inEvent = inEvent
			local made, kb, at = #frames, collectgarbage("count"), clock()
			local ok, err = pcall(fn, ...)
			row.ms, row.kb = (clock() - at) * 1000, math.max(0, collectgarbage("count") - kb)
			-- (Frames it made are its file's, not the handler's it ran in.)
			for i = made + 1, #frames do cost.madeBy[frames[i]] = row.path end
			cost.modules[#cost.modules + 1] = row
			if not ok then error(err, 0) end
		end
	end
	local function TimeModules()
		local real = ns.Module
		ns.Module = function(name, fn) return real(name, Timed(name, fn)) end
	end
	local function TimeLanguage()
		local real = ns.OnLanguage
		ns.OnLanguage = function(fn) return real(Timed("(language)", fn)) end
	end

	-- A file's bytecode is kept for the rest of the process, by its path and exact text (so a file that
	-- changed between two logins is compiled again): a login took 3.9 s, 1.8 s of it compiling the
	-- addon's 287 files, and one check logs in dozens of times (panelpagematrix about 90 a profile).
	-- Every login still gets its own new function from the bytes, as loadfile gives, so nothing is shared.
	-- Not kept: loadcost.lua's run (it measures compiling), a file starting with "#" (loadfile skips that
	-- line), and what a patched loadfile returns that isn't a plain chunk (the bench wraps Diagnostics.lua).
	local compiled = package.loaded["cine.compiled"]
	if not compiled then
		compiled = {}
		package.loaded["cine.compiled"] = compiled
	end
	local function Compile(path)
		if wow.timeModules or os.getenv("CINE_NO_COMPILE_CACHE") then return loadfile(path) end
		local f = io.open(path, "rb")
		local text = f and f:read("*a")
		if f then f:close() end
		if not text or text:byte(1) == 35 then return loadfile(path) end
		local kept = compiled[path]
		if kept and kept.text == text then return loadstring(kept.bytes) end
		local chunk, err = loadfile(path)
		if chunk and debug.getinfo(chunk, "S").what == "main" then
			compiled[path] = { text = text, bytes = string.dump(chunk) }
		end
		return chunk, err
	end

	for line in io.lines(toc) do
		-- (A trailing [AllowLoadGameType ...] is the game's: every file is loaded here, and gates itself.)
		line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
		if line ~= "" and not line:find("^#") then
			local path = line:gsub("\\", "/")
			local at = clock()
			local chunk, err = Compile(path)
			local compileMs = (clock() - at) * 1000
			-- (A file the build makes, like the dev copy's ChangelogCommits.dev.lua: skipped.)
			if not chunk and not err:find("cannot open") then error(err) end
			if chunk then
				local before = #frames
				current = path
				local ok, runErr, ms, kb = Measure(chunk, addonName, ns)
				if wow.timeModules and ns.Module and not cost.timingModules then
					cost.timingModules = true
					TimeModules()
				end
				if wow.timeModules and ns.OnLanguage and not cost.timingLanguage then
					cost.timingLanguage = true
					TimeLanguage()
				end
				if not ok then wow.Warn(path .. ": " .. tostring(runErr)) end
				for i = before + 1, #frames do cost.madeBy[frames[i]] = path end
				cost.files[#cost.files + 1] = { path = path, compileMs = compileMs, runMs = ms, kb = kb,
					frames = #frames - before, failed = not ok or nil }
			end
		end
	end

	-- As wow.Fire (every frame registered, in the order made, each handler in
	-- a pcall), each handler measured and put down to the file that made its
	-- frame, or whose handler made it ("(made later)": by neither, a timer say).
	local function Fire(event, ...)
		local entry = { ms = 0, kb = 0, handlers = 0, byFile = {} }
		cost.events[#cost.events + 1] = entry
		entry.event = event
		local before = #frames
		current, inEvent = nil, event
		for _, frame in ipairs(frames) do
			local handler = frame._events[event] and frame._scripts.OnEvent
			if handler then
				local made = #frames
				local ok, err, ms, kb = Measure(handler, frame, event, ...)
				if not ok then wow.Warn(event .. ": " .. tostring(err)) end
				local file = cost.madeBy[frame] or "(made later)"
				-- (Frames the handler made are its file's: their handlers at a later event too.)
				for i = made + 1, #frames do cost.madeBy[frames[i]] = cost.madeBy[frames[i]] or file end
				local row = entry.byFile[file]
				if not row then row = { ms = 0, kb = 0, handlers = 0 }; entry.byFile[file] = row end
				row.ms, row.kb, row.handlers = row.ms + ms, row.kb + kb, row.handlers + 1
				entry.ms, entry.kb, entry.handlers = entry.ms + ms, entry.kb + kb, entry.handlers + 1
			end
		end
		entry.frames = #frames - before
		inEvent = nil
	end
	Fire("ADDON_LOADED", addonName)
	Fire("PLAYER_LOGIN")
	-- The Cameras and Visions headings' ticks start off for a new install since 2026-12-18 (5bfd869d), so
	-- every check written before then, on a fresh install, ran with its effect off outside CineMode: about
	-- 30 of them failed at once (found by the v2.1.67 release run, bisected to that commit). They get the
	-- ticks on here, as a player from before has them; a check about the new start sets
	-- CINE_NEW_HEADER_TICKS = true before it loads (headerscinedefault.lua), and one that sets a tick
	-- itself still does (this is only the starting value, in the live settings).
	if ns.HEADER_TICKS and ns.db and not rawget(_G, "CINE_NEW_HEADER_TICKS") then
		for _, tick in ipairs(ns.HEADER_TICKS) do ns.db[tick] = true end
		ns.db.outsideCineMusic = true -- (Audio's too, off to start with since 2026-12-26: atmospherestart.lua)
	end
	return ns, wow
end
