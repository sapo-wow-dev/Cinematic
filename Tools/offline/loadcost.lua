-- What loading the addon costs, on the stand-in (load.lua's wow.loadCost):
-- the files run in .toc order, then ADDON_LOADED and PLAYER_LOGIN. The
-- costliest files and the login handlers by file, with the Lua KB each made
-- and the frames. Lua work only: the game's side of a call isn't in the ms,
-- so read the frames count with them. Exit 1 if the figures don't add up.
--
--   python -I Tools/offline/run.py Tools/offline/loadcost.lua [forever|retail] [Cinematic.toc] [top]
local client, toc, top = ...
client, toc, top = client or "forever", toc or "Cinematic.toc", tonumber(top) or 15
local ns, wow = dofile("Tools/offline/load.lua")(client, toc, function(w) w.timeModules = true end)
local cost = wow.loadCost
local problems = {}
local function Problem(text) problems[#problems + 1] = text end

-- Every file in the .toc that's there has its row, in order.
local want = {}
for line in io.lines(toc) do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local path = line:gsub("\\", "/")
		local f = io.open(path, "r")
		if f then f:close(); want[#want + 1] = path end
	end
end
if #want ~= #cost.files then Problem(("%d files in the .toc, %d measured"):format(#want, #cost.files)) end
for i, path in ipairs(want) do
	local row = cost.files[i]
	if not row or row.path ~= path then Problem(("row %d is %s, not %s"):format(i, row and row.path or "missing", path)) break end
end

local files = { ms = 0, compile = 0, kb = 0, frames = 0 }
for _, row in ipairs(cost.files) do
	if not (row.runMs >= 0 and row.compileMs >= 0 and row.kb >= 0) then Problem(row.path .. ": a figure under 0") end
	files.ms, files.compile = files.ms + row.runMs, files.compile + row.compileMs
	files.kb, files.frames = files.kb + row.kb, files.frames + row.frames
	if row.failed then Problem(row.path .. ": failed to run (see the stand-in's warnings)") end
end
if files.frames > #wow.frames then Problem("more frames counted than made") end

local function Sorted(list, key)
	local out = {}
	for i, v in ipairs(list) do out[i] = v end
	table.sort(out, function(a, b) return a[key] > b[key] end)
	return out
end

print(("Load cost on the stand-in (%s, %s): %d files"):format(client, toc, #cost.files))
print(("  files run: %.1f ms (+ %.1f ms to compile), %.0f KB made, %d frames")
	:format(files.ms, files.compile, files.kb, files.frames))
local total = files.ms + files.compile
for _, e in ipairs(cost.events) do
	print(("  %s: %.1f ms, %.0f KB made, %d handlers, %d frames made"):format(e.event, e.ms, e.kb, e.handlers, e.frames))
	total = total + e.ms
	local sum, n = 0, 0
	for _, row in pairs(e.byFile) do sum, n = sum + row.ms, n + row.handlers end
	if math.abs(sum - e.ms) > 0.001 or n ~= e.handlers then Problem(e.event .. ": its files don't add up to its total") end
end
print(("  in all: %.1f ms"):format(total))

print(("\nCostliest files to run (top %d):"):format(top))
for i, row in ipairs(Sorted(cost.files, "runMs")) do
	if i > top then break end
	print(("  %7.2f ms  %7.0f KB  %4d frames  %s"):format(row.runMs, row.kb, row.frames, row.path))
end
print(("\nMost Lua memory made running (top %d):"):format(top))
for i, row in ipairs(Sorted(cost.files, "kb")) do
	if i > top then break end
	print(("  %7.0f KB  %7.2f ms  %s"):format(row.kb, row.runMs, row.path))
end
for _, e in ipairs(cost.events) do
	local rows = {}
	for file, row in pairs(e.byFile) do rows[#rows + 1] = { file = file, ms = row.ms, kb = row.kb, handlers = row.handlers } end
	print(("\n%s handlers by the file that made their frame (top %d of %d):"):format(e.event, top, #rows))
	for i, row in ipairs(Sorted(rows, "ms")) do
		if i > top then break end
		print(("  %7.2f ms  %7.0f KB  %3d handlers  %s"):format(row.ms, row.kb, row.handlers, row.file))
	end
end

-- The parts' code (ns.Module) and the language passes (ns.OnLanguage) by
-- file: both run in Locales.lua's ADDON_LOADED handler, so inside its
-- figure above. The wrapper mustn't change the file
-- ns.Module reads off the stack (/cine debug loadparts goes by it).
local byFile, inLoaded, n = {}, 0, 0
for _, row in ipairs(cost.modules) do
	local f = byFile[row.path]
	if not f then f = { path = row.path, ms = 0, kb = 0, parts = {} }; byFile[row.path] = f end
	f.ms, f.kb = f.ms + row.ms, f.kb + row.kb
	f.parts[row.module] = true
	if row.inEvent == "ADDON_LOADED" then inLoaded = inLoaded + row.ms end
	n = n + 1
	local base = row.path:match("([^/]+)$")
	if row.module ~= "(language)" and ns.ModuleFiles and not ns.ModuleFiles(row.module)[base] then
		Problem(("%s: ns.ModuleFiles(%q) lost it (the wrapper moved the stack)"):format(row.path, row.module))
	end
end
if n == 0 then Problem("no part's code or language pass measured (ns.Module, ns.OnLanguage not found)") end
local loadedMs = 0
for _, e in ipairs(cost.events) do if e.event == "ADDON_LOADED" then loadedMs = e.ms end end
if inLoaded > loadedMs + 0.001 then Problem("the parts' code and language passes take more than ADDON_LOADED in all") end
local rows = {}
for _, f in pairs(byFile) do
	local names = {}
	for name in pairs(f.parts) do names[#names + 1] = name end
	table.sort(names)
	f.names = table.concat(names, ", ")
	rows[#rows + 1] = f
end
print(("\nParts' code (ns.Module) and language passes by file, at ADDON_LOADED: %.1f ms of its %.1f, %d runs"
	.. " (top %d of %d files):")
	:format(inLoaded, loadedMs, n, top, #rows))
for i, f in ipairs(Sorted(rows, "ms")) do
	if i > top then break end
	print(("  %7.2f ms  %7.0f KB  %s: %s"):format(f.ms, f.kb, f.path, f.names))
end
-- (The rest of Locales.lua's handler: ns.RunModules' own bookkeeping round
-- each part, and the translation. 2026-12-04: ~115 ms and ~44 MB, its
-- copy of every DEFAULTS key per part to find the keys each part added.)
local loc = 0
for _, e in ipairs(cost.events) do
	local row = e.event == "ADDON_LOADED" and e.byFile["Locales/Locales.lua"]
	if row then loc = row.ms end
end
print(("  %7.2f ms  the rest of Locales.lua's handler (ns.RunModules' own work round the parts, the translation)")
	:format(math.max(0, loc - inLoaded)))
if #wow.warnings > 0 then print(("\n(%d stand-in warnings while loading)"):format(#wow.warnings)) end

if #problems > 0 then
	print("\nPROBLEMS:")
	for _, p in ipairs(problems) do print("  " .. p) end
	os.exit(1)
end
print("\nOK: every file measured, the events' files add up")
