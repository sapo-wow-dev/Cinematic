-- The replay bench's frame scripts the game runs itself (Tools/sim/bench.lua
-- Install calls this once, after its hooksecurefunc): OnShow and OnHide as a
-- frame comes into view or goes out of it, IsVisible through the parents, and
-- a note of every hook Cinematic sets (hooksecurefunc, HookScript), where,
-- and how often each runs, for the coverage report (Tools/sim/coverage.lua).
--
-- Why (2026-12-02, "Simulator: bench first"): the stand-in's Show and Hide
-- only set a flag. Cinematic hooks OnShow and OnHide about 160 times (on the
-- game's frames: the quest log, the map, chat, bags, the unit frames; and on
-- its own), and sets them on its own frames, and none ever ran offline, so
-- a question about what opening a window or a frame popping up costs had no
-- answer on the bench.
--
-- How the game does it (engine, C; not in Blizzard's Lua): a frame is
-- visible when it and all its parents are shown. OnShow runs on each frame
-- that goes from not visible to visible, OnHide on each that goes the other
-- way, its shown children first (deepest first), the frame whose Show or
-- Hide was called last. Seen in the game: /cine debug simhere's first step
-- (Dev/SimCalibrateTest.lua), run q9fd9 on Forever 2026-12-02; engine rule
-- all.frame.onshow-children-first. Tools/offline/simcoverage.lua holds the
-- bench to that answer.
-- luacheck: push ignore 111 112 113 212
return function(bench, M, wow)
	-- (CINE_BENCH_NO_SCRIPTS=1: the bench as before this file, for an A/B.)
	if os.getenv and (os.getenv("CINE_BENCH_NO_SCRIPTS") or "") ~= "" then return end
	local show, hide, setShown = M.Show, M.Hide, M.SetShown
	local hookScript, hookFunc = M.HookScript, _G.hooksecurefunc

	-- Visible: shown, and every parent shown (the stand-in's said shown only).
	local function Visible(f)
		while type(f) == "table" do
			if rawget(f, "_shown") == false then return false end
			f = rawget(f, "_parent")
		end
		return true
	end
	M.IsVisible = function(f) return Visible(f) end

	-- (A frame's children: frames, not its textures and font strings.)
	local function Children(f)
		return rawget(f, "_children") or {}
	end

	-- Runs one script on a frame. Set off by the game (a recorded Show, the
	-- bench's own work) it's an entry job of its own: "script OnShow <frame>";
	-- by Cinematic's own call, part of the job running it.
	-- (The stand-in's own garbage, its names and counts, is the bench's, taken
	-- off Cinematic's as the hooks' wrapper's is: made on each Show, it was
	-- counted in the jobs showing frames, UpdateTint x2 the game's, 2026-12-02.)
	local real = rawget(_G, "BENCH_REAL_COLLECTGARBAGE") or collectgarbage
	local fires, keys = {}, setmetatable({}, { __mode = "k" })
	bench.scriptFires = fires
	local function Name(f)
		return rawget(f, "_gamePath") or rawget(f, "_name") or ("frame made at " .. tostring(rawget(f, "_simMade")))
	end
	local function Key(f, script)
		local byScript = keys[f]
		if not byScript then
			byScript = {}
			keys[f] = byScript
		end
		local key = byScript[script]
		if not key then
			key = script .. " " .. Name(f)
			byScript[script] = key
		end
		return key
	end
	local function Run(f, script)
		local fn = rawget(f, "_scripts") and f._scripts[script]
		if not fn then return end
		local kb0 = bench.counting and real("count")
		local key = Key(f, script)
		fires[key] = (fires[key] or 0) + 1
		local entry = bench.counting and (bench.gameCall or #(bench.stacks[coroutine.running() or "main"] or {}) == 0)
		local label = entry and ("script " .. key)
		if kb0 then bench.benchKb = bench.benchKb + (real("count") - kb0) end
		local depth = entry and bench:JobOpen(label, bench.gameCall and "game call" or "bench")
		local ok, err = pcall(fn, f)
		if depth then bench:JobClose(depth) end
		if not ok and bench.count then
			local errors = bench.count.errors
			local line = ("script %s: %s"):format(key, tostring(err):sub(1, 140))
			errors[line] = (errors[line] or 0) + 1
		end
	end
	-- Every frame under f that is shown on its own, so whose view follows
	-- f's, each told its script: the deepest first, f last, for OnShow and
	-- OnHide alike (the game's order, run q9fd9: P:Show = G+ C+ P+).
	local function Walk(f, script)
		for _, child in ipairs(Children(f)) do
			if rawget(child, "_shown") ~= false then Walk(child, script) end
		end
		Run(f, script)
	end
	-- (No table or closure made per call: these run thousands of times a minute.)
	local function After(f, was)
		local now = Visible(f)
		if was ~= now then Walk(f, now and "OnShow" or "OnHide") end
	end
	M.Show = function(f, ...)
		local was = Visible(f)
		show(f, ...)
		After(f, was)
	end
	M.Hide = function(f, ...)
		local was = Visible(f)
		hide(f, ...)
		After(f, was)
	end
	M.SetShown = function(f, shown, ...)
		local was = Visible(f)
		setShown(f, shown, ...)
		After(f, was)
	end

	-- Where each of Cinematic's hooks is set, and on what.
	local sites = {}
	bench.hookSites = sites
	-- (The first caller that is Cinematic's: tail calls and the bench's,
	-- the stand-in's and Diagnostics.lua's helpers skipped.)
	local SKIP = { ["wow.lua"] = true, ["bench.lua"] = true, ["scripts.lua"] = true, ["Diagnostics.lua"] = true }
	local function Site(level)
		for l = level, level + 12 do
			local info = debug.getinfo(l, "Sl")
			if not info then break end
			local source = tostring(info.source)
			local file = source:match("([^/\\@]+)$") or "?"
			if info.what ~= "C" and info.what ~= "tail" and source:sub(1, 1) == "@" and not SKIP[file] then
				return (source:gsub("^@", "")) .. ":" .. tostring(info.currentline)
			end
		end
		return "?"
	end
	-- (The notes' garbage is the bench's: Cinematic sets hooks as it plays,
	-- on each new plate's parts.)
	local function Note(rec, kb0)
		sites[#sites + 1] = rec
		if kb0 then bench.benchKb = bench.benchKb + (real("count") - kb0) end
		return rec
	end
	-- (Setting a hook is C in the game: the whole of it here is the bench's, the
	-- note and the stand-in's hook alike (bench.lua's hooksecurefunc: its table,
	-- label string, getinfo and wrapper closure). Counted as Cinematic's before,
	-- ~97 of the 113 KB a new plate's first layout made on the replay bench,
	-- 2026-12-06. The hook's own function, made by Cinematic before the call,
	-- stays Cinematic's. was: benchKb before, so a part counted inside isn't twice.)
	local function Settle(kb0, was)
		if kb0 then bench.benchKb = was + (real("count") - kb0) end
	end
	_G.hooksecurefunc = function(a, b, c)
		local kb0, was = bench.counting and real("count"), bench.benchKb
		local target, name, post
		if type(a) == "string" then target, name, post = _G, a, b else target, name, post = a, b, c end
		Note({ kind = "func", site = Site(3), target = target, name = name, post = post })
		hookFunc(a, b, c)
		Settle(kb0, was)
	end
	M.HookScript = function(f, script, fn)
		local kb0, was = bench.counting and real("count"), bench.benchKb
		local rec = { kind = "script", site = Site(3), target = f, name = script, fires = 0 }
		local wrapped = type(fn) == "function" and function(...)
			rec.fires = rec.fires + 1
			return fn(...)
		end or fn
		Note(rec)
		hookScript(f, script, wrapped)
		Settle(kb0, was)
	end
	-- (A hooksecurefunc post's runs: every run goes through RunPost.)
	local postRuns = setmetatable({}, { __mode = "k" })
	bench.postRuns = postRuns
	local runPost = bench.RunPost
	bench.RunPost = function(self, h, post, ...)
		local kb0 = bench.counting and real("count")
		postRuns[post] = (postRuns[post] or 0) + 1
		if kb0 then bench.benchKb = bench.benchKb + (real("count") - kb0) end
		return runPost(self, h, post, ...)
	end
end
-- luacheck: pop
