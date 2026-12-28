-- /cine find on a line in a folded section of Nameplates & Names: the section unfolds and the line shows, for every line's
-- both answers; a line whose section is open already changes nothing; the page's other sections stay one at a time.
--   python -I Tools/offline/run.py Tools/offline/findfolded.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() end)
local broken = arg and arg[2] == "broken" -- (the fix taken out: has to fail)
local fails, checks = 0, 0
local function Check(ok, what)
	checks = checks + 1
	if not ok then fails = fails + 1 print("FAIL " .. what) end
end
ns.OpenSettingByKey("row:plate:Friends") -- (the page is made on its first open)
local P = ns.showPages.Nameplates
local lines = {}
for _, line in pairs(P.lineOf) do
	if line.person and line.group and line.group.key ~= "" and not lines[line] then
		lines[line] = true
		lines[#lines + 1] = line
	end
end
if broken then for _, line in ipairs(lines) do line.openSection = nil end end
table.sort(lines, function(a, b) return a.person < b.person end)
Check(#lines >= 10, "the page's lines found: " .. #lines)
local groups, first = {}, {}
for _, line in ipairs(lines) do
	if not groups[line.group] then
		groups[line.group] = true
		first[#first + 1] = line
	end
end
Check(#first >= 2, "in two sections or more: " .. #first)
local function Shut() for group in pairs(groups) do P.Fold(group, false) end P.Layout() end
for _, line in ipairs(lines) do
	for side, row in pairs(line.rows) do
		local what = ("row:%s"):format(row.key)
		Shut()
		Check(not line:IsShown(), what .. ": folded away before")
		Check(ns.OpenSettingByKey(what) and true or false, what .. ": found")
		Check(line:IsVisible() and line.cells[side]:IsVisible(), what .. ": shows after")
		for _, other in ipairs(first) do
			if other.group ~= line.group then Check(not other:IsShown(), what .. ": " .. other.group.key .. " stays folded") end
		end
	end
end
-- Open already, with a line's answer open in it: left as it is.
local a, b = first[1], first[2]
P.OpenSide(a, a.side, true)
ns.OpenSettingByKey("row:" .. a.rows[a.side].key)
Check(P.OpenNow() == a and a:IsShown(), "its section open already: the open line stays open")
-- Another section's: that one unfolds, the open line shuts with its own.
ns.OpenSettingByKey("row:" .. b.rows[b.side].key)
Check(b:IsShown() and not a:IsShown() and P.OpenNow() ~= a, "another section's: it unfolds, the open line shut")
print(("findfolded %s: %d checks, %s"):format(client, checks, fails == 0 and "all passed" or fails .. " FAIL"))
if fails > 0 then os.exit(1) end
