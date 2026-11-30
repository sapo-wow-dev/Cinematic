-- /cine debug offscreen: whether a plate pinned to the screen's edge (the
-- game's Show Offscreen Nameplates, held on where Emote Vision's cards or Heal
-- Vision need it, 2026-11-19) can be told from one in view. Combat Text
-- Style draws numbers on plates, so a hit on someone behind you shows at the
-- edge. Plates can't be measured (GetCenter: restricted).
-- Run 1 (Forever, 2026-11-20): GetPoint on the plate, its UnitFrame and
-- health bar errored too; only frame level differed (102 -> 101); and only one
-- unit matched, the others' GUIDs secret. So this one keys plates by the plate
-- frame itself (and its unit token), keeps the whole error text, and walks
-- every piece of each plate (children and regions, a few levels down), reading
-- each piece's points, size, shown, alpha and art: the health bar's
-- background texture's points were readable before (PlateRowLook.lua).
--
-- A kit test (Dev/TestKit.lua). Out of a fight, CineMode off (the kit's),
-- Show Offscreen on for the run and yours put back (a /reload too):
--   1 front   plates up in front of you, still: every readable value of
--             each plate
--   2 behind  turn your character around (it waits, no time limit, for you
--             to face the other way): the same values again for the same
--             plates, now pinned to the edge; then per plate, which values
--             differ between the two, and each error text once (PASS: some
--             plates in both)
-- Into CinematicDB.offscreenProbeLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local SETTLE = 2
local SAMPLES = 4
local TURNED = 2.4 -- radians your facing must change for step 2 (about 140 degrees)
local DEPTH = 3 -- levels of children walked under each plate
local MAX_PIECES = 80 -- pieces read per plate, at most

local run -- { kit, front, back, facing, errors, errorIds }
local function Say(text)
	if run and run.kit then run.kit:Log(text) end
end
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Show(value)
	if Secret(value) then return "secret" end
	if type(value) == "number" then return ("%.1f"):format(value) end
	if type(value) == "table" then
		local ok, name = pcall(function() return value.GetDebugName and value:GetDebugName() or value:GetName() end)
		return ok and name and not Secret(name) and tostring(name) or "frame"
	end
	return tostring(value)
end
-- Every return of a method, or "error #n" (the text kept once in run.errors).
local function ErrorId(err)
	local text = tostring(err):gsub("^Interface[^:]*:%d+: ", ""):sub(1, 160)
	local id = run.errorIds[text]
	if not id then
		run.errors[#run.errors + 1] = text
		id = #run.errors
		run.errorIds[text] = id
	end
	return "error #" .. id
end
local function Read(frame, method, ...)
	if not (frame and frame[method]) then return nil end
	-- (Counted with select: a nil among the returns, GetPoint's relativeTo,
	-- would cut # short and lose the offsets after it.)
	local function Pack(...) return select("#", ...), { ... } end
	local count, out = Pack(pcall(frame[method], frame, ...))
	if not out[1] then return ErrorId(out[2]) end
	local parts = {}
	for i = 2, count do parts[#parts + 1] = Show(out[i]) end
	return #parts > 0 and table.concat(parts, " ") or "nil"
end

local function Plates()
	return C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
end
local function Facing()
	local ok, facing = pcall(GetPlayerFacing)
	return ok and not Secret(facing) and facing or nil
end

-- One piece's readings into r, each field "<path>.<what>".
local PIECE_READS = { "GetNumPoints", "GetWidth", "GetHeight", "GetLeft", "GetTop", "GetAlpha",
	"GetEffectiveAlpha", "IsShown", "IsVisible", "GetScale", "GetFrameLevel", "IsRectValid", "IsClampedToScreen" }
local function ReadPiece(r, path, piece)
	for _, method in ipairs(PIECE_READS) do
		local value = Read(piece, method)
		if value then r[path .. "." .. method] = value end
	end
	local points = 0
	local ok, count = pcall(piece.GetNumPoints, piece)
	if ok and type(count) == "number" and not Secret(count) then points = count end
	for i = 1, math.max(points, 1) do r[path .. ".point" .. i] = Read(piece, "GetPoint", i) end
	local art = Read(piece, "GetAtlas") or Read(piece, "GetTexture")
	if art then r[path .. ".art"] = art end
end

-- Walks a plate: the plate, then its children and regions, by parent key
-- where they have one, else by place in the list.
local function Walk(r, path, frame, depth, seen)
	if seen.count >= MAX_PIECES or seen[frame] then return end
	seen[frame], seen.count = true, seen.count + 1
	ReadPiece(r, path, frame)
	if depth >= DEPTH then return end
	local function Each(method, kind)
		if not frame[method] then return end
		local list = { pcall(frame[method], frame) }
		if not table.remove(list, 1) then
			r[path .. "." .. method] = ErrorId(list[1])
			return
		end
		for i, child in ipairs(list) do
			local okKey, key = pcall(function() return child.GetParentKey and child:GetParentKey() end)
			local name = okKey and type(key) == "string" and not Secret(key) and key or (kind .. i)
			Walk(r, path .. "/" .. name, child, depth + 1, seen)
		end
	end
	Each("GetChildren", "c")
	Each("GetRegions", "r")
end

-- One plate's readings: [field] = text.
local function Readings(plate)
	local r = {}
	Walk(r, "plate", plate, 0, { count = 0 })
	-- (The pieces the first run read by name, in case the walk misses them.)
	local frame = plate.UnitFrame
	local bar = frame and frame.healthBar
	if bar and bar.bgTexture then ReadPiece(r, "named.healthBar.bgTexture", bar.bgTexture) end
	local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
	for _, check in ipairs({ "UnitIsVisible", "UnitInRange", "CheckInteractDistance" }) do
		local fn = _G[check]
		if fn then
			local ok, value = pcall(fn, unit or "none", check == "CheckInteractDistance" and 4 or nil)
			r["unit." .. check] = ok and Show(value) or ErrorId(value)
		end
	end
	return r
end

-- [plate frame] = { token, readings }: the plate frame itself is the key (a
-- plate stays with its unit while that unit has one; GUIDs can be secret).
local function Snapshot()
	local out = {}
	for _, plate in ipairs(Plates()) do
		out[plate] = { token = tostring(plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)), r = Readings(plate) }
	end
	return out
end
local function Count(snap)
	local n = 0
	for _ in pairs(snap) do n = n + 1 end
	return n
end

-- (Every field for the first 2 plates only: the compare covers the rest.)
local function LogSnapshot(label, snap)
	local logged = 0
	for _, entry in pairs(snap) do
		local fields = {}
		for field, value in pairs(entry.r) do fields[#fields + 1] = field .. "=" .. value end
		table.sort(fields)
		logged = logged + 1
		Say(("  %s %s (%d fields)%s"):format(label, entry.token, #fields,
			logged <= 2 and (": " .. table.concat(fields, ", ")) or ""))
	end
end

-- Values that differ for the same plate, in front vs behind: how many plates
-- were in both.
local function Compare()
	Say("--- compare: values that differ for the same plate, in front vs behind ---")
	local both, gone = 0, 0
	local sameEverywhere = {}
	for plate, front in pairs(run.front) do
		local back = run.back[plate]
		if back and back.token == front.token then
			both = both + 1
			local diffs = {}
			for field, value in pairs(front.r) do
				local after = back.r[field]
				if after ~= value then
					diffs[#diffs + 1] = ("%s: %s -> %s"):format(field, value, tostring(after))
					sameEverywhere[field] = (sameEverywhere[field] or 0) + 1
				end
			end
			for field, value in pairs(back.r) do
				if front.r[field] == nil then diffs[#diffs + 1] = ("%s: nil -> %s"):format(field, value) end
			end
			table.sort(diffs)
			Say(("  %s: %d fields, %s"):format(front.token, Count(front.r),
				#diffs > 0 and table.concat(diffs, "; ") or "nothing differs"))
		else
			gone = gone + 1
		end
	end
	-- (A field that changed on every plate is the likeliest tell.)
	local always = {}
	for field, n in pairs(sameEverywhere) do
		if n == both then always[#always + 1] = field end
	end
	table.sort(always)
	Say(("changed on every plate (%d): %s"):format(both, #always > 0 and table.concat(always, ", ") or "none"))
	Say(("%d plates in both, %d in front had no plate behind you (or a new unit)"):format(both, gone))
	for i, text in ipairs(run.errors) do Say(("error #%d: %s"):format(i, text)) end
	return both, always
end

local function OutOfFight(r)
	if InCombatLockdown() then
		r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
	end
end

local function Front(r)
	run = { kit = r, front = {}, back = {}, errors = {}, errorIds = {} }
	OutOfFight(r)
	-- (CineMode holds Show Offscreen itself: off for the run (the kit's), ours for the run.)
	r:Keep("offscreen", GetCVar("nameplateShowOffscreen"))
	pcall(SetCVar, "nameplateShowOffscreen", "1")
	Say(("Show Offscreen now %s, CineMode %s"):format(tostring(GetCVar("nameplateShowOffscreen")),
		tostring(ns.lastCinematic)))
	if #Plates() < 3 then
		r:WaitFor("Stand where 3 or more mobs or players with plates are IN FRONT of you, close by. Stay still.",
			{ check = function() return #Plates() >= 3 end })
	end
	r:Prompt("In front of you, hands off: reading plates.", nil, SETTLE + SAMPLES * 0.25, nil, true)
	r:Sleep(SETTLE)
	for _ = 1, SAMPLES do
		run.front = Snapshot()
		r:Sleep(0.25)
	end
	local count = Count(run.front)
	Say(("--- in front: %d plates, facing %s ---"):format(count, Show(Facing())))
	LogSnapshot("front", run.front)
	r:Shot("in front")
	run.facing = Facing()
	if not run.facing then Say("note: facing unreadable: step 2 waits for 8 s instead") end
	r:Verdict(count > 0, count .. " plates read in front")
end

local function Behind(r)
	if not (run and next(run.front)) then return r:Skip("no plates read in front (step 1)") end
	run.kit = r
	local from = GetTime()
	r:WaitFor("TURN AROUND so those plates are BEHIND you. Then stay still.", { check = function()
		local now = Facing()
		if run.facing and now then
			local diff = math.abs(now - run.facing) % (2 * math.pi)
			if diff > math.pi then diff = 2 * math.pi - diff end
			return diff >= TURNED
		end
		return GetTime() - from >= 8
	end })
	r:Prompt("Behind you, hands off: reading plates.", nil, SETTLE, nil, true)
	r:Sleep(SETTLE)
	run.back = Snapshot()
	Say(("--- behind: %d plates, facing %s ---"):format(#Plates(), Show(Facing())))
	LogSnapshot("back", run.back)
	r:Shot("behind you")
	local both, always = Compare()
	r:Verdict(both > 0, ("%d plates in both, changed on every one: %s"):format(both,
		#always > 0 and table.concat(always, ", ") or "none"))
end

ns.TestKit.Define({
	name = "offscreen",
	key = "offscreenProbe",
	title = "Offscreen plates",
	about = "can an edge-pinned plate be told from one in view: every readable value, in front and behind",
	needs = "Out of a fight, 3 or more mobs or players with plates close by",
	cvars = { "nameplateShowOffscreen" },
	files = { "Style/CombatTextStyle.lua", "Effects.lua" },
	putBack = function(extra)
		run = nil
		local was = extra.offscreen
		if was == nil or was == "<nil>" then return "nothing of its own" end
		if InCombatLockdown() then return "Show Offscreen NOT put back (in a fight): it was " .. tostring(was) end
		pcall(SetCVar, "nameplateShowOffscreen", was)
		return "Show Offscreen back to " .. tostring(was)
	end,
	steps = {
		{ key = "front", title = "plates in front of you", run = Front },
		{ key = "behind", title = "the same plates behind you", run = Behind },
	},
})
