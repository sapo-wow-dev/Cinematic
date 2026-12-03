-- The garbage cut (/perf garbage, 2026-12-03), offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/garbagecut.lua < /dev/null
-- Each fixed maker gives the same answers as its old code (ns.perfOld.<name>)
-- and makes less garbage a call:
--   scene groups (CameraRows.lua): the same lead/members after the second's
--     check, a scene edited in place still seen, no tables while unchanged;
--   the tint (Tint.lua ApplyTint): the same colors drawn for each preset;
--   quest givers (QuestGlow.lua): the same NPC id from a GUID, the tracking
--     menu read once until MINIMAP_UPDATE_TRACKING;
--   kept cooldowns (Frames.lua): a cast forgets that spell's (any rank's,
--     by name), everything on no spell, a shared category, an unreadable name;
--   the tooltip name read (Effects.lua): the same answers;
--   the frame guesser (FrameGuess.lua): our own addons left out.
-- Says PASS or FAIL per check. (Optional first argument: another .toc.)
-- luacheck: push ignore 111 112 113
CinematicDB = { profile = "Cinema", liveProfile = "Cinema" }
-- luacheck: pop
local now = 100
local trackingReads, guidNow, tooltipText = 0, nil, "Hogger"
local spellNames = { [100] = "Frost Shock", [101] = "Earth Shock", [200] = "Frost Shock", [300] = false }
local folders = { "SomeAddon", "CinematicCalibration", "CinematicRecorder" }
local ns, wow = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	GetGameTime = function() return 19, 40 end -- (evening: between two phases, both colors read)
	UnitGUID = function() return guidNow end
	C_Spell = C_Spell or {}
	C_Spell.GetSpellName = function(id)
		local name = spellNames[id]
		if name == false then error("no such spell") end
		return name
	end
	C_Minimap = C_Minimap or {}
	C_Minimap.GetNumTrackingTypes = function() return 3 end
	C_Minimap.GetTrackingInfo = function(i)
		trackingReads = trackingReads + 1
		local names = { "Find Herbs", "Low Level Quests", "Track Beasts" }
		return { name = names[i], active = i == 2 }
	end
	GameTooltipTextLeft1 = { GetText = function() return tooltipText end }
	C_AddOns.GetNumAddOns = function() return #folders end
	C_AddOns.GetAddOnInfo = function(i) return folders[i] end
	-- luacheck: pop
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
-- KB made by fn over n calls (collection paused).
local function KB(fn, n)
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, n do fn() end
	local made = collectgarbage("count") - before
	collectgarbage("restart")
	return made
end
local function Old(flag, fn)
	ns.perfOld = { [flag] = true }
	local a, b, c = fn()
	ns.perfOld = nil
	return a, b, c
end

for _, warning in ipairs(wow.warnings) do
	if warning:find("CameraRows") or warning:find("Tint") or warning:find("QuestGlow") or warning:find("Frames.lua")
		or warning:find("Effects") or warning:find("UnitStyle") or warning:find("FrameGuess")
		or warning:find("CooldownMissing") or warning:find("DeathVision") then
		Check("loads without errors", false, warning)
	end
end

-- (1) Scene groups.
do
	local function Shape(state)
		local out = {}
		for key, lead in pairs(state.lead) do out[#out + 1] = key .. ">" .. lead end
		table.sort(out)
		return table.concat(out, " ")
	end
	ns.SceneGroupsAged()
	local first = ns.SceneGroupState()
	local shape, version = Shape(first), first.version
	Check("scene groups worked out", shape ~= "", shape:sub(1, 60))
	now = now + 2
	ns.SceneGroupState()
	Check("unchanged after the second's check", Shape(ns.SceneGroupState()) == shape
		and ns.SceneGroupState().version == version)
	local made = KB(function() ns.SceneGroupsAged() ns.SceneGroupState() end, 200)
	local madeOld = Old("sceneGroups", function()
		return KB(function() ns.SceneGroupsAged() ns.SceneGroupState() end, 200)
	end)
	Check("the second's check makes no tables while unchanged", made < 1,
		("%.2f KB per 200 checks, old %.2f"):format(made, madeOld))
	-- A scene edited in place (a profile loaded elsewhere): a grouped
	-- member given a scene of its own, no invalidation.
	local rows = ns.db.cameraRows
	local member
	for key, lead in pairs(first.lead) do
		if key ~= lead then member = key break end
	end
	Check("a grouped member to edit", member ~= nil)
	if member and rows then
		rows["scene:" .. member] = ""
		now = now + 2
		local after = Shape(ns.SceneGroupState())
		local old = Old("sceneGroups", function()
			ns.SceneGroupsAged()
			return Shape(ns.SceneGroupState())
		end)
		Check("a scene edited in place is seen at the second's check", after ~= shape and after == old,
			member .. " in its own scene")
		rows["scene:" .. member] = nil
		ns.InvalidateSceneGroups()
		Check("and back", Shape(ns.SceneGroupState()) == shape)
	end
end

-- (2) The tint: each preset drawn, old and new.
do
	local db = ns.db
	local function Drawn()
		local d = ns.tintDrawn or {}
		local m = ns.mapDim and ns.mapDim.color or {}
		return ("%s %s %.6f %s %s %s | %s %s %s | %s %s %s"):format(tostring(d.preset), tostring(d.mode),
			d.strength or -1, tostring(d.r), tostring(d.g), tostring(d.b), tostring(d.wr), tostring(d.wg),
			tostring(d.wb), tostring(m[1]), tostring(m[2]), tostring(m[3]))
	end
	if ns.CreateTint and not ns.tintDrawn then pcall(ns.CreateTint) end
	-- (Faded in: CineMode, a few long ticks.)
	for _ = 1, 20 do
		now = now + 1
		pcall(ns.UpdateTint, true, 1, true, true)
	end
	local presets = { "zonetime", "timeofday", "custom", "zone" }
	for _, preset in ipairs(presets) do
		db.tintPreset = preset
		for _ = 1, 5 do
			now = now + 1
			pcall(ns.UpdateTint, true, 1, true, true)
		end
		local ok, err = pcall(ns.ApplyTintNow)
		local new = Drawn()
		local okOld = Old("tint", function() return pcall(ns.ApplyTintNow) end)
		local old = Drawn()
		Check(("tint %s drawn as before"):format(preset), ok and okOld and new == old, ok and new or err)
		local made = KB(ns.ApplyTintNow, 100)
		local madeOld = Old("tint", function() return KB(ns.ApplyTintNow, 100) end)
		Check(("tint %s: less garbage"):format(preset), made <= madeOld,
			("%.2f vs %.2f KB per 100 redraws"):format(made, madeOld))
	end
	db.tintPreset = nil
end

-- (3) Quest givers: the NPC id and the tracking menu.
do
	local low = ns.questGiverLow
	Check("quest givers' handle", type(low) == "table" and type(low.NpcID) == "function")
	if low then
		for _, guid in ipairs({ "Creature-0-3299-0-12345-344-0000ABCDEF", "Vehicle-0-1-2-3-55-x", "Player-1-ABC",
			"Pet-0-1-2-3-77-x", "Creature-0-1", "Creature-0-1-2-3--x", "", "Creature-0-1-2-3-12a-4" }) do
			guidNow = guid
			local new = low.NpcID("target")
			local old = Old("questLook", function() return low.NpcID("target") end)
			Check(("NPC id of %q as before"):format(guid), new == old, tostring(new))
		end
		guidNow = nil
		trackingReads = 0
		local a, b = low.ShownKept(), low.ShownKept()
		local reads = trackingReads
		Check("low-level quests read once and kept", a == true and b == true and reads == 2,
			("reads %d (2: up to its entry)"):format(reads))
		wow.Fire("MINIMAP_UPDATE_TRACKING")
		low.ShownKept()
		Check("read again after the tracking menu changes", trackingReads == reads + 2)
		local live = select(2, pcall(low.Shown)) == true
		Check("kept answer = a live read", live == low.ShownKept())
	end
end

-- (4) Kept cooldowns forgotten by spell.
do
	local kept = ns.cooldownKept
	Check("kept cooldowns' handle", type(kept) == "table")
	if kept then
		local function Seed()
			kept.at[100], kept.name[100] = now, "Frost Shock"
			kept.at[101], kept.name[101] = now, "Earth Shock"
			kept.at[102], kept.name[102] = now, false
		end
		Seed()
		kept.Forget(nil, "SPELL_UPDATE_COOLDOWN", 200, nil, nil)
		Check("a cast forgets its spell's answers, any rank", kept.at[100] == nil and kept.at[101] ~= nil
			and kept.at[102] ~= nil)
		Seed()
		kept.Forget(nil, "SPELL_UPDATE_COOLDOWN", 200, nil, 7)
		Check("a shared category: all forgotten", next(kept.at) == nil)
		Seed()
		kept.Forget(nil, "SPELL_UPDATE_COOLDOWN", nil)
		Check("no spell: all forgotten", next(kept.at) == nil)
		Seed()
		kept.Forget(nil, "SPELL_UPDATE_COOLDOWN", 300)
		Check("an unreadable name: all forgotten", next(kept.at) == nil)
		Seed()
		kept.Forget(nil, "SPELL_UPDATE_CHARGES")
		Check("another event: all forgotten", next(kept.at) == nil)
		Seed()
		Old("cooldownForget", function() kept.Forget(nil, "SPELL_UPDATE_COOLDOWN", 200) end)
		Check("old code: all forgotten", next(kept.at) == nil)
	end
end

-- (5) The tooltip's name.
do
	local tip = ns.tooltipNameRead
	Check("tooltip name handle", type(tip) == "table")
	if tip then
		for _, text in ipairs({ "Hogger", "", false }) do
			tooltipText = text or nil
			local new = tip.Name()
			local old = Old("tooltipName", function() return tip.Name() end)
			Check(("tooltip name %s as before"):format(tostring(text)), new == old)
			for _, other in ipairs({ "Hogger", "Kobold", nil }) do
				Check(("same name %s/%s as before"):format(tostring(new), tostring(other)), tip.Same(new, other)
					== Old("tooltipName", function() return tip.Same(new, other) end))
			end
		end
		tooltipText = "Hogger"
		local made = KB(function() tip.Same(tip.Name(), "x") end, 1000)
		Check("no garbage reading the tooltip's name", made < 1, ("%.2f KB per 1000"):format(made))
	end
end

-- (6) The frame guesser leaves ours out.
do
	local loaded = ns.AddOnLoaded
	ns.AddOnLoaded = function() return true end
	now = now + 3600 -- (the loaded list read again)
	local new = table.concat(ns.NewAddons(), ",")
	local old = Old("ownAddons", function() return table.concat(ns.NewAddons(), ",") end)
	Check("our own addons left out, others kept", new == "SomeAddon", new)
	Check("the old code listed ours", old:find("CinematicCalibration", 1, true) ~= nil, old)
	ns.AddOnLoaded = loaded
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
