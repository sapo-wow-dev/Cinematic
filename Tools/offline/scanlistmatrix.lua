-- The frames scan's addon rows over UIParent's children (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-18-scan-kids-list.md):
--   python -I Tools/offline/run.py Tools/offline/scanlistmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/scanlistmatrix.lua forever --base <ref>
-- Frames.lua's ScanAddonFrames walked UIParent's children once for EVERY addon row with a pattern or a match
-- function, each walk a new ~570-slot table ({ UIParent:GetChildren() }, ~9 KB): 37.6 KB of the scan round's
-- 57 KB in /cine debug perf partsplit qbb6f (Forever, 2026-12-18), four rows. Now one kept list is filled
-- once a call and every row walks it, in the rows' own order: the first row to claim a frame still wins.
-- Each cell: which group each probe frame ended up in, and how many times UIParent's children were
-- asked for in the round (a stand-in for the walks: the new code asks fewer). The garbage is its own
-- check, below the matrix.
-- rows: one row with a pattern, or three (a second and a third after it). overlap: none (each row its
-- own frames); same (rows one and two want the same frames: row one wins); nameAfter (row two lists a
-- frame by name that row one's pattern also matches: row one's walk comes first and wins); nameBefore
-- (row one lists a frame by name that row two's pattern matches: its names are added first and win);
-- matchFn (row three claims unnamed frames by a function). first: row one's switch on or off (off: its
-- frames fall to the next row that wants them).
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop

local FILLER = 560
for _ = 1, FILLER do wow.CreateFrame("Frame", nil, UIParent) end

local cell = 0
local walks = 0
local GetChildren = UIParent.GetChildren
rawset(UIParent, "GetChildren", function(...) walks = walks + 1 return GetChildren(...) end)
ns.db.addonFrames = ns.db.addonFrames or {}
ns.db.handleAddonFrames = true

local function Make(name)
	local f = wow.CreateFrame("Frame", name, UIParent)
	if name then rawset(_G, name, f) end
	return f
end

local function GroupOf(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame then return entry.group end
	end
	return "-"
end

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "scan-list",
	fixed = { client = client },
	dims = {
		{ "rows", { "one", "three" } },
		{ "overlap", { "none", "same", "nameAfter", "nameBefore", "matchFn" } },
		{ "first", { "on", "off" } },
	},
	cell = function(c)
		cell = cell + 1
		local p = "Sl" .. cell
		local probes = {}
		local function P(suffix, unnamed)
			local f = Make(not unnamed and (p .. suffix) or nil)
			probes[#probes + 1] = { suffix, f }
			return f
		end
		local rows = {}
		local rowOne = { key = "slA", loaded = true }
		local rowTwo = { key = "slB", loaded = true }
		local rowThree = { key = "slC", loaded = true }
		if c.overlap == "none" then
			P("_a") P("_b") P("_c")
			rowOne.patterns = { "^" .. p .. "_a$" }
			rowTwo.patterns = { "^" .. p .. "_b$" }
			rowThree.patterns = { "^" .. p .. "_c$" }
		elseif c.overlap == "same" then
			P("_a") P("_b")
			rowOne.patterns = { "^" .. p .. "_[ab]$" }
			rowTwo.patterns = { "^" .. p .. "_[ab]$" }
			rowThree.patterns = { "^" .. p .. "_b$" }
		elseif c.overlap == "nameAfter" then
			P("_a") P("_b")
			rowOne.patterns = { "^" .. p .. "_a$" }
			rowTwo.names = { p .. "_a" }
			rowTwo.patterns = { "^" .. p .. "_b$" }
			rowThree.patterns = { "^" .. p .. "_b$" }
		elseif c.overlap == "nameBefore" then
			P("_a") P("_b")
			rowOne.names = { p .. "_a" }
			rowOne.patterns = { "^" .. p .. "_b$" }
			rowTwo.patterns = { "^" .. p .. "_a$" }
			rowThree.patterns = { "^" .. p .. "_a$" }
		else -- matchFn
			local u1, u2 = P("_u", true), P("_v", true)
			rawset(u1, "slTag", p .. "u")
			rawset(u2, "slTag", p .. "v")
			rowOne.patterns = { "^" .. p .. "_none$" }
			rowTwo.patterns = { "^" .. p .. "_none$" }
			rowThree.match = function(frame) return rawget(frame, "slTag") == p .. "u" or rawget(frame, "slTag") == p .. "v" end
			rowOne.match = function(frame) return rawget(frame, "slTag") == p .. "u" end
		end
		rows[1] = rowOne
		if c.rows == "three" then rows[2], rows[3] = rowTwo, rowThree end
		ns.ADDON_FRAMES = rows
		ns.db.addonFrames.slA = c.first == "on"
		ns.db.addonFrames.slB, ns.db.addonFrames.slC = true, true
		ns.managed = ns.managed or {}
		walks = 0
		ns.BuildManagedList()
		local parts = {}
		for _, probe in ipairs(probes) do parts[#parts + 1] = probe[1] .. "=" .. GroupOf(probe[2]):gsub("^addon:", "") end
		table.sort(parts)
		return ("%s walks=%d"):format(table.concat(parts, " "), walks)
	end,
	pins = {
		-- (What each frame ends up claimed by is what the old code gave: the rows' order decides. Walks: one
		-- fetch a call when any row with a pattern or match function is on, else none.)
		{ "rows=one overlap=none first=on", "_a=slA _b=- _c=- walks=1" },
		{ "rows=one overlap=none first=off", "_a=- _b=- _c=- walks=0" },
		{ "rows=one overlap=same first=on", "_a=slA _b=slA walks=1" },
		{ "rows=one overlap=same first=off", "_a=- _b=- walks=0" },
		{ "rows=one overlap=nameAfter first=on", "_a=slA _b=- walks=1" },
		{ "rows=one overlap=nameAfter first=off", "_a=- _b=- walks=0" },
		{ "rows=one overlap=nameBefore first=on", "_a=slA _b=slA walks=1" },
		{ "rows=one overlap=nameBefore first=off", "_a=- _b=- walks=0" },
		{ "rows=one overlap=matchFn first=on", "_u=slA _v=- walks=1" },
		{ "rows=one overlap=matchFn first=off", "_u=- _v=- walks=0" },
		{ "rows=three overlap=none first=on", "_a=slA _b=slB _c=slC walks=1" },
		{ "rows=three overlap=none first=off", "_a=- _b=slB _c=slC walks=1" },
		{ "rows=three overlap=same first=on", "_a=slA _b=slA walks=1" },
		{ "rows=three overlap=same first=off", "_a=slB _b=slB walks=1" },
		{ "rows=three overlap=nameAfter first=on", "_a=slA _b=slB walks=1" },
		{ "rows=three overlap=nameAfter first=off", "_a=slB _b=slB walks=1" },
		{ "rows=three overlap=nameBefore first=on", "_a=slA _b=slA walks=1" },
		{ "rows=three overlap=nameBefore first=off", "_a=slB _b=- walks=1" },
		{ "rows=three overlap=matchFn first=on", "_u=slA _v=slC walks=1" },
		{ "rows=three overlap=matchFn first=off", "_u=slC _v=slC walks=1" },
	},
})

-- The garbage: four rows with a pattern, one whole scan, the new way against the old (ns.perfOld.scanKids:
-- a fresh table for each row). Each table is a ~570-slot table, ~9 KB.
if os.getenv("MATRIX_NOPINS") ~= "1" then
	local failed = (cells and cells.fails or 0) > 0
	local function Check(ok, text)
		print((ok and "PASS " or "FAIL ") .. "scan-list | client=" .. client .. ": " .. text)
		if not ok then failed = true end
	end
	local rows = {}
	for i = 1, 4 do rows[i] = { key = "slG" .. i, loaded = true, patterns = { "^SlNoSuchFrame" .. i .. "$" } } ns.db.addonFrames["slG" .. i] = true end
	ns.ADDON_FRAMES = rows
	local function KB()
		collectgarbage("collect")
		collectgarbage("stop")
		local before = collectgarbage("count")
		ns.BuildManagedList()
		local used = collectgarbage("count") - before
		collectgarbage("restart")
		return used
	end
	KB() -- (warm: first calls build kept tables)
	ns.perfOld = { scanKids = true }
	local oldKB = KB()
	ns.perfOld = nil
	KB()
	local newKB = KB()
	ns.ADDON_FRAMES = {}
	KB()
	local baseKB = KB() -- (no rows: what the rest of a whole scan makes)
	print(("a whole scan, four rows with a pattern: %.1f KB, old way %.1f KB, no rows %.1f KB"):format(newKB, oldKB, baseKB))
	Check(oldKB - newKB > 20, ("saves over 20 KB a scan (%.1f -> %.1f)"):format(oldKB, newKB))
	-- (The stand-in's own GetChildren makes a ~9 KB table each call, and the game's makes none: the
	-- numbers here are the stand-in's. The real figure is /cine debug perf partsplit's "addon frames" part.)
	Check(newKB - baseKB < (oldKB - baseKB) * 0.6,
		("the four rows add well under the old way's (%.1f against %.1f)"):format(newKB - baseKB, oldKB - baseKB))
	Check(oldKB - baseKB > 25, ("old way: the four rows added over 25 KB (%.1f)"):format(oldKB - baseKB))
	if failed then os.exit(1) end
end
