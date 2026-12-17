-- The offline loader's compile cache (Tools/offline/load.lua's Compile): every login after the first
-- in a process takes each addon file's bytecode instead of compiling it again (a login was 3.9 s, 1.8 s
-- of it compiling 287 files; panelpagematrix logs in about 90 times a profile). Pins:
--   1 a second login in the same process shares nothing with the first (its ns and the functions its
--     files made are new ones; a value put on the first's ns isn't on the second's)
--   2 a function from the cache reads as the one compiled from the file (same source name, same lines)
--   3 the second login's compile time is under half the first's (about a tenth)
--   4 a file that changed between two logins is compiled again (the new text runs)
--   5 loadcost.lua's run (wow.timeModules) never takes bytes: its compile time is a real one
--   python -I Tools/offline/run.py Tools/offline/loadcache.lua [forever|retail] < /dev/null
-- Says PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and detail ~= "" and (" (" .. tostring(detail) .. ")") or ""))
end

local function CompileMs(wow)
	local ms = 0
	for _, row in ipairs(wow.loadCost.files) do ms = ms + row.compileMs end
	return ms
end

local ns1, wow1 = dofile("Tools/offline/load.lua")(client)
local first = CompileMs(wow1)
ns1.LoadCacheMarker = "login 1"
local kept = 0
for _ in pairs(package.loaded["cine.compiled"] or {}) do kept = kept + 1 end
Check("1 the first login kept its files' bytecode", kept >= 200, kept .. " files")

local ns2, wow2 = dofile("Tools/offline/load.lua")(client)
local second = CompileMs(wow2)
Check("1 a second login has its own ns", ns2 ~= ns1 and rawget(ns2, "LoadCacheMarker") == nil)

local same, differ, shared = 0, 0, {}
for k, v in pairs(ns1) do
	local w = rawget(ns2, k)
	if type(v) == "function" and type(w) == "function" then
		same = same + 1
		if v == w then shared[#shared + 1] = tostring(k) end
		local a, b = debug.getinfo(v, "S"), debug.getinfo(w, "S")
		if a.source ~= b.source or a.linedefined ~= b.linedefined or a.lastlinedefined ~= b.lastlinedefined then
			differ = differ + 1
		end
	end
end
table.sort(shared)
Check("1 no function is shared between the two logins", #shared == 0 and same > 100,
	same .. " compared, shared: " .. table.concat(shared, ", ", 1, math.min(#shared, 5)))
Check("2 a function from the bytes has the source name and lines of the compiled one", differ == 0, differ .. " differ")
Check("3 the second login compiles in under half the first's time", second < first / 2,
	string.format("%.0f ms then %.0f ms", first, second))

-- 4: a file that changed between logins.
local luaPath, tocPath = "Tools/offline/_loadcache_tmp.lua", "Tools/offline/_loadcache_tmp.toc"
local function Write(path, text)
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
end
Write(tocPath, luaPath .. "\n")
local seen = {}
for _, text in ipairs({ "local _, ns = ...\nns.LoadCacheTemp = 'one'\n", "local _, ns = ...\nns.LoadCacheTemp = 'two'\n",
	"local _, ns = ...\nns.LoadCacheTemp = 'two'\n" }) do
	Write(luaPath, text)
	local ns = dofile("Tools/offline/load.lua")(client, tocPath)
	seen[#seen + 1] = ns.LoadCacheTemp
end
os.remove(luaPath)
os.remove(tocPath)
Check("4 a file changed between logins runs its new text, an unchanged one its kept bytes",
	seen[1] == "one" and seen[2] == "two" and seen[3] == "two", table.concat(seen, ","))

-- 5: loadcost's run asks for a real compile.
package.loaded["cine.compiled"] = {}
dofile("Tools/offline/load.lua")(client, nil, function(wow) wow.timeModules = true end)
local kept2 = 0
for _ in pairs(package.loaded["cine.compiled"]) do kept2 = kept2 + 1 end
Check("5 a run that measures compiling (wow.timeModules) keeps and takes no bytes", kept2 == 0, kept2 .. " kept")

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
