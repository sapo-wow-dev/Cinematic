-- The raid and party frame scan, each part's entry looked up (ns.managedOf) against the walk over every
-- managed frame it replaced (ns.perfOld.raidWalk); fix card Tools/audits/2026-12-28-raid-scan-lookup.md:
--   python -I Tools/offline/run.py Tools/offline/raidscanlookup.lua [forever|retail] < /dev/null
-- The same raid, the same changes, old way and new, each in a fresh load: after every step the managed list
-- must be the same, in the same order, with the same groups, and the lookup must match the list exactly.
-- Then the work of one scan, in Lua steps, old and new, for 5 to 40 members. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local PARTS = { "roleIcon", "aggroHighlight", "selectionHighlight", "name" }
local function World(old)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	ns.perfOld = old and { raidWalk = true } or nil
	for _, key in ipairs(ns.HANDLE_SWITCHES) do ns.db[key] = true end
	ns.BumpSettings()
	local holder = CreateFrame("Frame", "CompactRaidFrameContainer", UIParent)
	local party = CreateFrame("Frame", "CompactPartyFrame", UIParent)
	local label, members, steps = {}, {}, {}
	label[holder], label[party] = "holder", "party"
	local function Member(parent, unit, tag)
		local member = CreateFrame("Button", nil, parent)
		member.unit, member.displayedUnit = unit, unit
		label[member] = tag
		for _, part in ipairs(PARTS) do
			member[part] = member:CreateTexture()
			label[member[part]] = tag .. "." .. part
		end
		local ready = CreateFrame("Frame", nil, member)
		ready.Icon = ready:CreateTexture()
		member.readyCheckIcon = ready
		label[ready.Icon] = tag .. ".ready"
		-- (Retail's older raid frames: aura icons as frames.)
		member.buffFrames = { CreateFrame("Button", nil, member), CreateFrame("Button", nil, member) }
		for i, aura in ipairs(member.buffFrames) do label[aura] = tag .. ".buff" .. i end
		members[#members + 1] = member
		return member
	end
	local function Take(step)
		local list, right, n = {}, true, 0
		for _, entry in ipairs(ns.managed) do
			if ns.managedOf and ns.managedOf[entry.frame] ~= entry then right = false end
			local tag = label[entry.frame]
			if tag then
				list[#list + 1] = ("%s=%s/%s/%s"):format(tag, entry.group, tostring(entry.rspGroup), tostring(entry.rsParty))
			end
		end
		for _ in pairs(ns.managedOf or {}) do n = n + 1 end
		steps[#steps + 1] = { step = step, list = table.concat(list, " "), count = #list, right = right and n == #ns.managed }
	end
	for i = 1, 5 do Member(party, i == 1 and "player" or "party" .. (i - 1), "p" .. i) end
	for i = 1, 5 do Member(holder, "raid" .. i, "r" .. i) end
	ns.BuildManagedList() Take("found")
	ns.BuildManagedList() Take("scanned again")
	members[7].unit = "raidpet2" ns.BuildManagedList() Take("a player's frame given a pet")
	members[7].unit = "raid2" ns.BuildManagedList() Take("and back")
	ns.RemoveGroupFrames("raidplayers") Take("the players let go")
	ns.BuildManagedList() Take("found again")
	repeat until ns.BuildManagedListStep()
	Take("a stepped round")
	-- One scan's work, in Lua steps, as the raid grows.
	local work = {}
	for _, size in ipairs({ 5, 10, 25, 40 }) do
		for i = #holder._children + 1, size do Member(holder, "raid" .. i, "r" .. i) end
		ns.BuildManagedList()
		local found, scan = 0, nil
		for i = 1, 5 do
			local name, list = debug.getupvalue(ns.AddScanner, i)
			if name == "scanners" then
				for _, fn in ipairs(list) do
					for k = 1, 20 do
						local up, value = debug.getupvalue(fn, k)
						if not up then break end
						if up == "SortUnitFrame" and value then scan = fn end
					end
				end
			end
		end
		debug.sethook(function() found = found + 1 end, "", 10)
		scan()
		debug.sethook()
		work[size] = found * 10
	end
	Take("a raid of 40")
	return steps, work
end

local newSteps, newWork = World(false)
-- (The audit kit's matrix: each step's frames, counted by group, on the old code and the new.)
local names, byStep = {}, {}
for i, is in ipairs(newSteps) do
	names[i] = is.step:gsub("%W+", "-")
	local groups, order = {}, {}
	for group in is.list:gmatch("=([^/ ]+)/") do
		if not groups[group] then groups[group] = 0 order[#order + 1] = group end
		groups[group] = groups[group] + 1
	end
	table.sort(order)
	for k, group in ipairs(order) do order[k] = group .. "=" .. groups[group] end
	byStep[names[i]] = table.concat(order, " ")
end
local cells = dofile("Tools/offline/matrix.lua").Run({
	name = "raid-scan-lookup",
	fixed = { client = client },
	dims = { { "step", names } },
	cell = function(c) return byStep[c.step] end,
	pins = {
		{ "", "raidbuffs=20 raidnames=10 raidplayers=10 raidready=10 raidroles=10 raidtarget=10 raidthreat=10" },
		{ "step=a-player-s-frame-given-a-pet", "raidbuffs=20 raidnames=9 raidpetnames=1 raidpets=1 raidplayers=9 "
			.. "raidready=10 raidroles=10 raidtarget=10 raidthreat=10" },
		{ "step=the-players-let-go", "raidbuffs=20 raidnames=10 raidready=10 raidroles=10 raidtarget=10 raidthreat=10" },
		{ "step=a-raid-of-40", "raidbuffs=90 raidnames=45 raidplayers=45 raidready=45 raidroles=45 raidtarget=45 raidthreat=45" },
	},
})
if os.getenv("MATRIX_NOPINS") == "1" then return end
fails = fails + (cells and cells.fails or 0)
local oldSteps, oldWork = World(true)
for i, was in ipairs(oldSteps) do
	local is = newSteps[i]
	Check(was.step .. ": the same frames, groups and order", was.list == is.list and was.count > 0, was.count .. " raid frames and parts")
	if was.list ~= is.list then print("  old " .. was.list) print("  new " .. is.list) end
	Check(was.step .. ": the lookup is the list", is.right and was.right)
end
Check("the pet step moved a frame", oldSteps[3].list ~= oldSteps[2].list)
Check("letting go took frames out", oldSteps[5].count < oldSteps[4].count)
for _, size in ipairs({ 5, 10, 25, 40 }) do
	print(("a scan with %d raid members: %d Lua steps, old way %d (%.1fx)"):format(size, newWork[size], oldWork[size],
		oldWork[size] / newWork[size]))
end
Check("40 members: under a quarter of the old way's work", newWork[40] * 4 < oldWork[40])
Check("the work grows with the raid, not its square", newWork[40] < newWork[10] * 5)
print(fails == 0 and "OK" or ("FAILED " .. fails))
if fails > 0 then os.exit(1) end
-- luacheck: pop
