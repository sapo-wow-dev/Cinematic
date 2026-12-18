-- /cine debug tintzonedump: every zone and city the map knows (C_Map, all
-- continents, every depth) against the Tint zone moods (ns.GetMoodZones, by
-- name, as the tint itself looks them up). Hands off, no screenshots. The log
-- lists each map name that has NO mood, with its map id and parent, in lines
-- of 8. Names are the map's; the tint matches GetRealZoneText, so a name that
-- differs there (a map "Zul'Aman" vs an area "Zul'Aman") shows as a miss and
-- needs a look. Into CinematicDB.tintZoneDumpTestLog. Dev copy only.
local _, ns = ...

ns.TestKit.Define({
	name = "tintzonedump",
	key = "tintZoneDumpTest",
	title = "Tint zone dump",
	about = "lists every map zone and city with no Tint zone mood: nothing to do",
	context = function() return "tint zone dump: no setup needed" end,
	steps = {
		{ key = "dump", title = "zones with no mood", run = function(r)
			if not (C_Map and C_Map.GetMapChildrenInfo and ns.GetMoodZones) then
				r:Skip("C_Map.GetMapChildrenInfo or ns.GetMoodZones missing")
				return
			end
			local moods = {}
			local moodCount = 0
			for _, z in ipairs(ns.GetMoodZones()) do moods[z.name] = z.mood; moodCount = moodCount + 1 end
			r:Log(("zones with a mood (by name): %d"):format(moodCount))
			local ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3
			local seen, missing, withMood = {}, {}, 0
			-- (Cosmic 946, then each world map's continents: all descendants.)
			-- (run q1838: 946 alone gave nothing on Forever. So every known
			-- world and continent map is a root, and each root logs how many
			-- children it gave and their map types.)
			local roots = { 946, 947, 13, 12, 101, 113, 424, 572, 619, 875, 876, 1550, 1978, 2274, 2537, 2248 }
			for _, root in ipairs(roots) do
				local kids = C_Map.GetMapChildrenInfo(root, nil, true)
				local byType = {}
				for _, info in ipairs(kids or {}) do
					byType[info.mapType or -1] = (byType[info.mapType or -1] or 0) + 1
				end
				local rootInfo = C_Map.GetMapInfo(root)
				local parts = {}
				for t, n in pairs(byType) do parts[#parts + 1] = ("type %s x%d"):format(tostring(t), n) end
				table.sort(parts)
				r:Log(("root %d (%s): %d children: %s"):format(root, rootInfo and rootInfo.name or "no such map",
					kids and #kids or 0, table.concat(parts, ", ")))
				for _, info in ipairs(kids or {}) do
					if info.mapType == ZONE and info.name and not seen[info.mapID] then
						seen[info.mapID] = true
						if moods[info.name] then
							withMood = withMood + 1
						else
							local parent = C_Map.GetMapInfo(info.parentMapID or 0)
							missing[#missing + 1] = ("%s [%d] in %s"):format(info.name, info.mapID,
								parent and parent.name or "?")
						end
					end
				end
			end
			table.sort(missing)
			r:Log(("map zones with a mood: %d, without: %d"):format(withMood, #missing))
			for i = 1, #missing, 8 do
				r:Log("no mood: " .. table.concat(missing, "; ", i, math.min(i + 7, #missing)))
			end
			r:Verdict(withMood + #missing > 0, "the map walk found zones")
			-- Area IDs for the zones with no mood (ZONE_AREA_IDS is by area ID,
			-- the map walk gives map IDs): scan every area ID for their names.
			if C_Map.GetAreaInfo then
				local WANT = { ["Riverglades"] = true, ["Shen'dralas"] = true, ["Zephras Isle"] = true }
				local found = 0
				for id = 1, 40000 do
					local name = C_Map.GetAreaInfo(id)
					if name and WANT[name] then
						found = found + 1
						r:Log(("area id %d = %s"):format(id, name))
					end
				end
				r:Verdict(found >= 3, ("area IDs found for the three zones: %d"):format(found))
			end
		end },
	},
})
