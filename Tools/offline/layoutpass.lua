-- One game layout pass on a plate (its UpdateAnchors) and Plate Layout's apply
-- after it (Plates/PlateLayout.lua's UpdateAnchors hook), offline (Lua 5.1 via
-- run.py), on Tools/offline/platelayout.lua's stand-in plate:
--   python -I Tools/offline/run.py Tools/offline/layoutpass.lua < /dev/null
-- Run q464a (2026-12-05, walking in a city, 40 plates): the hook ran 33 times a
-- second, 0.118 ms a frame and 39 KB a second (~1.2 KB a pass). Here a live
-- plate (its places unreadable, as the game's) is laid out 400 times with a
-- layout like the tested one (name in the bar at 80% width, debuffs hung over
-- the bar lined up center, crowd control centered, health and cast bars moved
-- down), then with each of its settings taken out alone: the KB a pass each
-- costs, the game's own stand-in pass taken off; PASS or FAIL on the hook's garbage, old and new.
-- luacheck: ignore 111 112 113 121 122 212 213 431 432
local text = assert(io.open("Tools/offline/platelayout.lua")):read("*a")
local cut = text:find("local function Flush%(%) inner%.Flush%(%) end")
assert(cut, "platelayout.lua's harness end not found")
local env = assert(loadstring(text:sub(1, cut - 1) .. "\nreturn ns, MakePlate, live\n", "=platelayout harness"))
local ns, MakePlate, live = env()

-- (The stand-in's points kept in tables it fills again: the game's are C, no Lua garbage, so a new table a
-- SetPoint here would be counted as ours.)
do
	local Frame = getmetatable(MakePlate(false))
	function Frame:ClearAllPoints()
		local spare = self.spare or {}
		self.spare = spare
		for i = #self.points, 1, -1 do spare[#spare + 1] = self.points[i] self.points[i] = nil end
	end
	function Frame:SetPoint(point, a, b, c, d)
		local rel, rp, x, y
		if type(a) == "number" then rel, rp, x, y = self.parent, point, a, b
		elseif a == nil and b == nil then rel, rp, x, y = self.parent, point, 0, 0
		else rel, rp, x, y = a or self.parent, b or point, c or 0, d or 0 end
		local at
		for i, each in ipairs(self.points) do if each[1] == point then at = each break end end
		if not at then
			at = self.spare and table.remove(self.spare) or {}
			self.points[#self.points + 1] = at
		end
		at[1], at[2], at[3], at[4], at[5] = point, rel, rp, x, y
	end
end

-- (The bar's width, as the game gives it: Name width's cut needs it.)
C_NamePlate.GetNamePlateSize = function() return 110, 45 end
NamePlateSetupOptions = { insetWidth = 12, useClassicHealthBar = true, horizontalScale = 1 }

local LAYOUT = {
	cast = { y = -12.2 },
	debuffs = { align = "center", to = "healthBar", gap = 5, side = "aboveleft" },
	name = { width = 0.8, inbar = true },
	castIcon = { scale = 0.98 },
	crowd = { center = true },
	health = { y = -12.5 },
	castText = { y = -2.3 },
}
local function Copy(t)
	local out = {}
	for k, v in pairs(t) do out[k] = type(v) == "table" and Copy(v) or v end
	return out
end

local PASSES = 400
VERBOSE = false
local function Measure(parts)
	local plate = MakePlate(true)
	live[#live + 1] = plate
	local uf = plate.UnitFrame
	ns.db.plateLayoutData = { all = { parts = parts } }
	ns.PlateLayoutChanged()
	ns.plateLayoutInner.Flush() -- (watched and hooked, as a plate seen)
	uf:UpdateAnchors()
	uf:UpdateAnchors()
	collectgarbage("collect")
	collectgarbage("stop")
	local kb0, t0 = collectgarbage("count"), os.clock()
	for _ = 1, PASSES do uf:UpdateAnchors() end
	local kb, ms = collectgarbage("count") - kb0, (os.clock() - t0) * 1000
	collectgarbage("restart")
	local hp = uf.HealthBarsContainer.points[1]
	local np = uf.name.points
	if VERBOSE then
		print(("    (health's first point y %s; name's points %d, first %s %s)"):format(tostring(hp and hp[5]), #np,
			tostring(np[1] and np[1][1]), tostring(np[1] and np[1][4])))
	end
	for i = #live, 1, -1 do if live[i] == plate then table.remove(live, i) end end
	return kb / PASSES, ms / PASSES
end

-- The game's own stand-in pass, no layout: what the hook adds is the rest.
local baseKb, baseMs = Measure({})
local allKb, allMs = Measure(Copy(LAYOUT))
print(("LAYOUT PASS (stand-in), %d passes: the game's alone %.3f KB, %.4f ms; with the layout %.3f KB, %.4f ms"):format(
	PASSES, baseKb, baseMs, allKb, allMs))
print(("  the hook's own: %.3f KB a pass, %.4f ms (stand-in Lua, not the game's speed)"):format(allKb - baseKb,
	allMs - baseMs))
-- (Checked since the fix, 2026-12-05: the recipe's anchors kept and one hang table, ns.perfOld.layoutAnchors the
-- old code. The old made 0.74 KB a pass here, all the debuffs' hang.)
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
ns.perfOld = { layoutAnchors = true }
local oldKb = Measure(Copy(LAYOUT))
ns.perfOld = nil
print(("  old code (perfOld.layoutAnchors): %.3f KB a pass"):format(oldKb - baseKb))
Check("old: the debuffs' hang made garbage each pass", oldKb - baseKb > 0.3, ("%.3f KB"):format(oldKb - baseKb))
Check("new: the hook makes next to none a pass", allKb - baseKb < 0.05, ("%.3f KB"):format(allKb - baseKb))
local keys = {}
for k in pairs(LAYOUT) do keys[#keys + 1] = k end
table.sort(keys)
for _, key in ipairs(keys) do
	local parts = Copy(LAYOUT)
	parts[key] = nil
	local kb = Measure(parts)
	print(("  without %-9s %.3f KB a pass (%+.3f)"):format(key, kb - baseKb, kb - allKb))
end
for _, sub in ipairs({ { "name", "width" }, { "name", "inbar" }, { "debuffs", "align" } }) do
	local parts = Copy(LAYOUT)
	parts[sub[1]][sub[2]] = nil
	local kb = Measure(parts)
	print(("  without %s.%s %.3f KB a pass (%+.3f)"):format(sub[1], sub[2], kb - baseKb, kb - allKb))
end

-- The hang's loop check alone (Loops: does the bar already hang on the debuffs?), each pass.
do
	local function Find(fn, name, depth, seen)
		if type(fn) ~= "function" or seen[fn] or depth > 5 then return nil end
		seen[fn] = true
		for i = 1, 200 do
			local n, v = debug.getupvalue(fn, i)
			if not n then break end
			if n == name and type(v) == "function" then return v end
		end
		for i = 1, 200 do
			local n, v = debug.getupvalue(fn, i)
			if not n then break end
			local found = Find(v, name, depth + 1, seen)
			if found then return found end
		end
	end
	local Loops = Find(ns.PlateLayoutApply, "Loops", 1, {})
	local AnchorsOf = Find(ns.PlateLayoutApply, "AnchorsOf", 1, {})
	local ReadAnchors = Find(ns.PlateLayoutApply, "ReadAnchors", 1, {})
	if Loops then
		local plate = MakePlate(true)
		live[#live + 1] = plate
		ns.db.plateLayoutData = { all = { parts = Copy(LAYOUT) } }
		ns.PlateLayoutChanged()
		ns.plateLayoutInner.Flush()
		local uf = plate.UnitFrame
		local debuffs, bar = uf.AurasFrame.DebuffListFrame, uf.HealthBarsContainer.healthBar
		local function KB(fn)
			collectgarbage("collect")
			collectgarbage("stop")
			local kb0 = collectgarbage("count")
			for _ = 1, PASSES do fn() end
			local kb = collectgarbage("count") - kb0
			collectgarbage("restart")
			return kb / PASSES
		end
		local t0 = os.clock()
		for _ = 1, PASSES do Loops(debuffs, bar, uf) end
		local ms = (os.clock() - t0) * 1000 / PASSES
		print(("  Loops(debuffs on the bar) alone: %.3f KB, %.4f ms a call (stand-in Lua)"):format(
			KB(function() Loops(debuffs, bar, uf) end), ms))
		if ReadAnchors then
			print(("  ReadAnchors on a live part (refused): %.3f KB a call"):format(KB(function() ReadAnchors(bar) end)))
		end
		if AnchorsOf then
			for _, f in ipairs({ bar, uf.HealthBarsContainer, uf.CastBarsContainer }) do
				print(("  AnchorsOf a chain frame: %.3f KB a call"):format(KB(function() AnchorsOf(f, uf) end)))
			end
		end
	else
		print("  (Loops not found)")
	end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
