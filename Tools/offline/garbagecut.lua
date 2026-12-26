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
	-- (Read once at load, Frames.lua's RANGE_TESTS: section 13's spells.)
	C_Spell.IsSpellHarmful = function(id) return id == 100 or id == 101 end
	C_Spell.IsSpellHelpful = function() return false end
	C_NamePlate = C_NamePlate or {}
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

-- The second garbage cut (/perf, 2026-12-04, recording 00:47).
-- (7) The Issue Reporter looked for only where its addon can load: not
-- loaded, no walk of UIParent's children each frames list round.
-- luacheck: push ignore 122
do
	local IsLoaded = C_AddOns.IsAddOnLoaded
	local loaded = false
	C_AddOns.IsAddOnLoaded = function(name)
		if name == "Blizzard_PTRFeedback" then return loaded end
		return IsLoaded and IsLoaded(name)
	end
	Check("Issue Reporter: not possible with its addon not loaded", ns.IssueReporterPossible() == false)
	Check("old: always looked for", Old("issueReporter", function() return ns.IssueReporterPossible() end) == true)
	loaded = true
	Check("its addon loaded (a test client): looked for", ns.IssueReporterPossible() == true)
	loaded = false
	local GetChildren, walks = UIParent.GetChildren, 0
	UIParent.GetChildren = function(...) walks = walks + 1 return GetChildren(...) end
	local function Round()
		local guard = 0
		repeat guard = guard + 1 until ns.BuildManagedListStep() or guard > 200
	end
	Round()
	walks = 0
	Round()
	local newWalks = walks
	walks = 0
	Old("issueReporter", Round)
	local oldWalks = walks
	UIParent.GetChildren = GetChildren
	Check("a list round walks UIParent's children once less", newWalks == oldWalks - 1,
		("%d walks, old %d"):format(newWalks, oldWalks))
	C_AddOns.IsAddOnLoaded = IsLoaded
end
-- luacheck: pop

-- (8) Rule facts: a full working out makes no closures and keeps two sets an
-- axis, swapped; the same facts as fresh sets (ns.perfOld.axisSets); last
-- time's set still read by an axis (the aura axis's fight hold); a nested
-- forced working out puts the outer one's words back.
do
	local reads, values, prevSeen = 0, { "a" }, {}
	ns.RULE_AXES.probe = { label = "Probe", read = function(set, wanted, prev)
		reads = reads + 1
		local was = {}
		for value in pairs(prev or {}) do was[#was + 1] = value end
		table.sort(was)
		prevSeen[reads] = table.concat(was, ",")
		for _, value in ipairs(values) do if wanted and wanted[value] then set[value] = true end end
	end }
	local test = ns.AxisTest("probe", { "a", "b" })
	local facts = { }
	local function Work(list)
		values = list
		ns.AxisWords(facts, function() return true end)
		return test(facts), facts.axisSig
	end
	local on1 = Work({ "a" })
	local on2, sig2 = Work({ "b" })
	local on3, sig3 = Work({})
	Check("axis sets: each working out's values seen by the rule", on1 and on2 and not on3, tostring(sig2))
	Check("axis sets: last time's set read whole (b, then nothing)", prevSeen[3] == "b" and prevSeen[2] == "a",
		prevSeen[2] .. " / " .. prevSeen[3])
	local sigOld = Old("axisSets", function() local _, s = Work({ "b" }) return s end)
	Check("axis sets: the same sig as fresh sets, none left over", sigOld == sig2 and not sig3:find("probe", 1, true),
		tostring(sigOld) .. " / " .. tostring(sig3))
	local made = KB(function() Work({ "a", "b" }) end, 200)
	local madeOld = Old("axisSets", function() return KB(function() Work({ "a", "b" }) end, 200) end)
	Check("axis sets: less garbage a working out", made < madeOld,
		("%.2f KB per 200, old %.2f"):format(made, madeOld))
	ns.RULE_AXES.probe = nil
	ns.axisWanted.probe = nil
	-- A whole working out, ns.RuleFacts: the same words old and new, and its garbage.
	ns.RuleFacts(false)
	local function Snapshot()
		ns.RefreshRuleFacts()
		local keys = {}
		for word, value in pairs(ns.sharedFacts) do
			if type(value) ~= "table" then keys[#keys + 1] = word .. "=" .. tostring(value) end
		end
		table.sort(keys)
		return table.concat(keys, " ")
	end
	local new = Snapshot()
	local old = Old("axisSets", Snapshot)
	Check("rule facts: the same words with the axes' fresh sets", new == old)
	local all = ns.RuleFactsAll(false)
	Check("rule facts: every word worked out (RuleFactsAll)", all ~= nil and Snapshot() ~= nil)
	local before = ns.garbageCount.factsFull
	local full = KB(function() ns.RefreshRuleFacts() end, 200)
	Check("rule facts: counted (ns.garbageCount.factsFull)", ns.garbageCount.factsFull - before == 200,
		ns.garbageCount.factsFull - before)
	Check("rule facts: a full working out under 0.5 KB (was ~1.66 in game)", full / 200 < 0.5,
		("%.3f KB a working out"):format(full / 200))
	-- (Nested: a forced one inside a working out's Want puts the outer's back.)
	local used = ns.factsUsed
	local inner = false
	local mt = getmetatable(used)
	setmetatable(used, { __index = function(_, field)
		if field == "indoors" and not inner then
			inner = true
			ns.RuleFactsAll(false)
		end
	end })
	ns.RefreshRuleFacts()
	setmetatable(used, mt)
	Check("rule facts: a nested working out ran", inner)
	local outerAll = ns.RuleFacts and Snapshot()
	Check("rule facts: after a nested one, the words in use again (not all)", outerAll == new, "differs")
end

-- (9) Small makers: the cooldown place groups' Anywhere kept in place, the
-- cooldown rows' test made once.
do
	ns.db.cooldownPlaceGroups = { { id = 1, name = "x", places = { any = true, city = true, bogus = true }, combat = "any" } }
	local places = ns.db.cooldownPlaceGroups[1].places
	ns.CooldownPlaceGroups()
	local group = ns.db.cooldownPlaceGroups[1]
	local keys = {}
	for key in pairs(group.places) do keys[#keys + 1] = key end
	Check("place groups: Anywhere alone, the same table", group.places == places and #keys == 1 and group.places.any,
		table.concat(keys, ","))
	local made = KB(function() ns.CooldownPlaceGroups() end, 500)
	Check("place groups: no garbage a read", made < 1, ("%.2f KB per 500"):format(made))
	ns.db.cooldownPlaceGroups = nil
	made = KB(function() ns.CooldownRowAny("showKeybinds") end, 500)
	Check("cooldown rows' test: no garbage a call", made < 1, ("%.2f KB per 500"):format(made))
end

-- (10) The swing bar's check: no text made unless /cine debug swing prints it.
do
	local bar = CreateFrame("StatusBar", "SwingTimerMainHandFrame", UIParent)
	bar._kind = "StatusBar"
	local value = 0
	bar.GetValue = function() value = value + 0.1 return value end
	ns.db.swingSmartShow = true
	ns.db.handleSwing = true
	local PageOn = ns.PageOn
	ns.PageOn = function(key) if key == "handleSwing" then return true end return PageOn(key) end
	ns.IsSwingBarUnused("SwingTimerMainHandFrame")
	local made = KB(function() ns.IsSwingBarUnused("SwingTimerMainHandFrame") end, 500)
	Check("swing bar check: no text made (debug off)", made < 1, ("%.2f KB per 500"):format(made))
	local printed = {}
	local Print = ns.Print
	ns.Print = function(text) printed[#printed + 1] = text end
	ns.swingDebug = true
	ns.db.swingHideAfter = -1 -- (fades: a change of decision, printed)
	ns.IsSwingBarUnused("SwingTimerMainHandFrame")
	ns.swingDebug, ns.Print, ns.PageOn = nil, Print, PageOn
	Check("swing debug: the line as before", printed[1] ~= nil and printed[1]:find("^swing SwingTimerMainHandFrame: fades %(bar [%d.]+ %-> [%d.]+%)$")
		~= nil, tostring(printed[1]))
end

-- (11) The plate marks' When check: no closure a call.
do
	local check = ns.plateMarkCheck
	if check and check.WhenTickAll then
		check.WhenTickAll()
		local made = KB(function() check.WhenTickAll() end, 500)
		Check("plate marks When check: no garbage with no plates", made < 1, ("%.2f KB per 500"):format(made))
	else
		Check("plate marks When check reachable (ns.plateMarkCheck.WhenTickAll)", false)
	end
end

-- The third garbage cut (2026-12-04, run q1d09's fight counts).
-- luacheck: push ignore 111 112 113 121 122
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local function SecretOn() issecretvalue = function(v) return v == SECRET end end
local function SecretOff() issecretvalue = nil end

-- (12) A Cooldown Manager icon's spell from its own kept info, no new table
-- from the Cooldown Manager; the same spell as before; a secret field or no
-- info: asked as before.
do
	local viewerInfo, viewerAsks = nil, 0
	C_CooldownViewer = C_CooldownViewer or {}
	local Was = C_CooldownViewer.GetCooldownViewerCooldownInfo
	C_CooldownViewer.GetCooldownViewerCooldownInfo = function()
		viewerAsks = viewerAsks + 1
		return viewerInfo and { spellID = viewerInfo.spellID, overrideSpellID = viewerInfo.overrideSpellID } or nil
	end
	local own
	local icon = { cooldownID = 7, GetCooldownInfo = function() return own end }
	local cases = {
		{ "an override", { spellID = 100, overrideSpellID = 200 } },
		{ "no override", { spellID = 100 } },
		{ "override 0", { spellID = 100, overrideSpellID = 0 } },
	}
	for _, case in ipairs(cases) do
		own, viewerInfo = case[2], case[2]
		now = now + 1 -- (past the Cooldown Manager answers' half second)
		viewerAsks = 0
		local new = ns.CooldownIconSpellOf(icon)
		local newAsks = viewerAsks
		now = now + 1
		local old = Old("itemInfo", function() return ns.CooldownIconSpellOf(icon) end)
		Check(("icon spell, %s: as before, the Cooldown Manager not asked"):format(case[1]),
			new == old and new ~= nil and newAsks == 0, ("%s / old %s, %d asks"):format(tostring(new), tostring(old), newAsks))
	end
	-- (No info of its own: asked as before.)
	own, viewerInfo = nil, { spellID = 101 }
	now = now + 1
	viewerAsks = 0
	Check("icon spell, no info of its own: the Cooldown Manager asked", ns.CooldownIconSpellOf(icon) == 101
		and viewerAsks == 1)
	-- (A secret field: asked as before.)
	SecretOn()
	own, viewerInfo = { spellID = 100, overrideSpellID = SECRET }, { spellID = 100, overrideSpellID = 300 }
	now = now + 1
	viewerAsks = 0
	local got = ns.CooldownIconSpellOf(icon)
	SecretOff()
	Check("icon spell, a secret field: the Cooldown Manager asked", got == 300 and viewerAsks == 1, tostring(got))
	own, viewerInfo = { spellID = 100, overrideSpellID = 200 }, { spellID = 100, overrideSpellID = 200 }
	now = now + 1
	ns.CooldownIconSpellOf(icon)
	local made = KB(function() ns.CooldownIconSpellOf(icon) now = now + 1 end, 500)
	local madeOld = Old("itemInfo", function()
		return KB(function() ns.CooldownIconSpellOf(icon) now = now + 1 end, 500)
	end)
	Check("icon spell: no garbage an ask (old made a table each)", made < 1 and madeOld > made,
		("%.2f KB per 500, old %.2f"):format(made, madeOld))
	C_CooldownViewer.GetCooldownViewerCooldownInfo = Was
end

-- (13) The bar spells' ranges: read once a minute, at once when your bars or
-- spells change, every 3 s only while a read skipped a secret (a fight).
do
	local actions = { [1] = { "spell", 100 }, [2] = { "spell", 101 } }
	local Was = { GetActionInfo = GetActionInfo, GetSpellInfo = C_Spell.GetSpellInfo }
	GetActionInfo = function(slot)
		local action = actions[slot]
		if action then return action[1], action[2] end
	end
	local ranges = { [100] = 40, [101] = 30 }
	C_Spell.GetSpellInfo = function(id) return { minRange = 0, maxRange = ranges[id] } end
	local count = ns.garbageCount
	local function Reads(fn)
		local before = count.rangeReads
		fn()
		return count.rangeReads - before
	end
	local function Ask() ns.RangeBandInfo("range40plus") end
	wow.Fire("ACTIONBAR_SLOT_CHANGED")
	Check("ranges: read at the first ask after a bar change", Reads(Ask) == 1)
	now = now + 5
	Check("ranges: not read again 5 s later", Reads(Ask) == 0)
	Check("ranges (old): read again 5 s later", Reads(function() Old("rangeLook", Ask) end) == 1)
	now = now + 30
	Check("ranges: not read 30 s later", Reads(Ask) == 0)
	now = now + 31
	Check("ranges: read again after a minute", Reads(Ask) == 1)
	wow.Fire("SPELLS_CHANGED")
	Check("ranges: read at once after your spells change", Reads(Ask) == 1)
	local band = ns.RangeBandInfo("range40plus")
	Check("ranges: the same band text as the old code", band ~= ""
		and band == Old("rangeLook", function() return ns.RangeBandInfo("range40plus") end), band)
	-- (A secret action, a fight: the 3 s pace while reads skip one.)
	SecretOn()
	actions[3] = { SECRET, SECRET }
	wow.Fire("ACTIONBAR_SLOT_CHANGED")
	Check("ranges, a secret action: read", Reads(Ask) == 1)
	now = now + 4
	Check("ranges, a secret action: read again 4 s later (the 3 s pace)", Reads(Ask) == 1)
	actions[3] = nil
	now = now + 4
	Reads(Ask)
	now = now + 4
	Check("ranges: no secret left, back to once a minute", Reads(Ask) == 0)
	SecretOff()
	GetActionInfo, C_Spell.GetSpellInfo = Was.GetActionInfo, Was.GetSpellInfo
end

-- (14) A spell's cooldown not asked when the game says its answer would be
-- secret (a table that says nothing); asked as before otherwise.
do
	local kept = ns.cooldownKept
	local secretIds, asks = { [2] = true }, 0
	local WasSpell, WasSecrets = C_Spell.GetSpellCooldown, C_Secrets
	C_Spell.GetSpellCooldown = function(id)
		asks = asks + 1
		if secretIds[id] then return { startTime = SECRET, duration = SECRET } end
		return { startTime = 5, duration = 10 }
	end
	local predictor = function(id) return secretIds[id] == true end
	C_Secrets = { ShouldSpellCooldownBeSecret = function(id) return predictor(id) end }
	SecretOn()
	Check("cooldown asks' handle (ns.cooldownKept.Ask)", type(kept.Ask) == "function")
	local count = ns.garbageCount
	local skipped = count.spellCooldownSkipped
	asks = 0
	local start, duration = kept.Ask(1)
	Check("cooldown, a plain spell: asked, its answer", start == 5 and duration == 10 and asks == 1)
	asks = 0
	start = kept.Ask(2)
	Check("cooldown, a secret one: nothing, not asked, counted", start == nil and asks == 0
		and count.spellCooldownSkipped == skipped + 1)
	asks = 0
	start = Old("cooldownSecretAsk", function() return kept.Ask(2) end)
	Check("cooldown (old), a secret one: nothing, asked", start == nil and asks == 1)
	predictor = function() return SECRET end
	asks = 0
	start = kept.Ask(1)
	Check("cooldown, the predictor's answer secret: asked as before", start == 5 and asks == 1)
	C_Secrets = nil
	asks = 0
	start = kept.Ask(1)
	Check("cooldown, no predictor (Classic): asked as before", start == 5 and asks == 1)
	SecretOff()
	local made = KB(function() kept.Ask(1) end, 200)
	C_Secrets = { ShouldSpellCooldownBeSecret = function(id) return secretIds[id] == true end }
	local madeSecret = KB(function() kept.Ask(2) end, 200)
	Check("cooldown: no table for a secret one", madeSecret < 1 and made > madeSecret,
		("%.2f KB per 200, plain %.2f"):format(madeSecret, made))
	C_Spell.GetSpellCooldown, C_Secrets = WasSpell, WasSecrets
end

-- (15) The plate marks' walk: the plates up from the kept units into one kept
-- list, not a new one from the game each check; the same plates as its list.
do
	local check = ns.plateMarkCheck
	local up, byUnit = {}, {}
	local Was = { GetNamePlates = C_NamePlate.GetNamePlates, GetNamePlateForUnit = C_NamePlate.GetNamePlateForUnit }
	C_NamePlate.GetNamePlates = function()
		local list = {}
		for _, plate in ipairs(up) do list[#list + 1] = plate end
		return list
	end
	C_NamePlate.GetNamePlateForUnit = function(unit) return byUnit[unit] end
	local function Add(unit, fire, forever)
		-- (Forever's plates: no namePlateUnitToken, the unit on UnitFrame only, run qe687.)
		local plate = forever and { UnitFrame = { unit = unit } } or { namePlateUnitToken = unit }
		up[#up + 1], byUnit[unit] = plate, plate
		if fire then wow.Fire("NAME_PLATE_UNIT_ADDED", unit) end
	end
	local function Remove(unit)
		for i, plate in ipairs(up) do
			if (plate.namePlateUnitToken or plate.UnitFrame.unit) == unit then table.remove(up, i) break end
		end
		byUnit[unit] = nil
		wow.Fire("NAME_PLATE_UNIT_REMOVED", unit)
	end
	local function Tokens(list)
		local out = {}
		for _, plate in ipairs(list) do out[#out + 1] = plate.namePlateUnitToken or plate.UnitFrame.unit end
		table.sort(out)
		return table.concat(out, ",")
	end
	Add("nameplate1")
	Add("nameplate2", false, true) -- (up before a loading screen: read from the game's list; Forever's kind)
	wow.Fire("PLAYER_ENTERING_WORLD")
	Add("nameplate3", true)
	Remove("nameplate1")
	local new = Tokens(check.PlatesUp())
	local old = Old("markList", function() return Tokens(check.PlatesUp()) end)
	Check("plate walk: the same plates as the game's list", new == old and new == "nameplate2,nameplate3",
		new .. " / old " .. old)
	Check("plate walk: one kept list", check.PlatesUp() == check.PlatesUp())
	Check("plate walk: plates counted as before", check.up == 2, check.up)
	for i = 4, 30 do Add("nameplate" .. i, true) end
	local made = KB(function() check.PlatesUp() end, 500)
	local madeOld = Old("markList", function() return KB(function() check.PlatesUp() end, 500) end)
	Check("plate walk: no garbage a check (old: a list each)", made < 1 and madeOld > made,
		("%.2f KB per 500, old %.2f"):format(made, madeOld))
	for i = 2, 30 do Remove("nameplate" .. i) end
	Check("plate walk: none up, an empty list", #check.PlatesUp() == 0 and check.up == 0)
	C_NamePlate.GetNamePlates, C_NamePlate.GetNamePlateForUnit = Was.GetNamePlates, Was.GetNamePlateForUnit
end

-- (16) The CQL audit, 2026-12-06 (cards Tools/audits/2026-12-06-cql-*.md):
-- the state words and value words the game announces asked after their
-- event, not each working out; the elite words from the kept plate units,
-- not a new list from the game each look; a rule's cast word found once
-- per rule text, not lowered and searched each frame of a cast. Each: the
-- same answers as its old code (ns.perfOld.eventWords, elitePlates, castRule).
do
	local calls = {}
	local function Count(key, value) return function() calls[key] = (calls[key] or 0) + 1 return value end end
	local Was = { UnitIsDND = UnitIsDND, IsStealthed = IsStealthed, GetShapeshiftForm = GetShapeshiftForm,
		UnitThreatSituation = UnitThreatSituation, Aura = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID,
		GetNamePlates = C_NamePlate.GetNamePlates, CheckInteractDistance = CheckInteractDistance,
		EnemyNPCRank = ns.EnemyNPCRank, UnitCastingInfo = UnitCastingInfo }
	-- luacheck: push ignore 111 112 113 121 122
	UnitIsDND = Count("dnd", true)
	IsStealthed = Count("stealthed", false)
	GetShapeshiftForm = Count("form", 0)
	UnitThreatSituation = Count("threat", 3)
	C_UnitAuras = C_UnitAuras or {}
	C_UnitAuras.GetPlayerAuraBySpellID = function(id) calls.aura = (calls.aura or 0) + 1 if id == 465 then return { spellId = 465 } end end
	-- luacheck: pop
	local test = assert(ns.CompileRule("dnd or stealthed or shapeshifted or aggro or aura:465"))
	local function Works(n)
		calls = {}
		local answers = {}
		for i = 1, n do
			now = now + 1
			local facts = ns.RuleFacts(false)
			answers[i] = tostring(test(facts) and true or false) .. (facts.dnd and "d" or "") .. (facts.aggro and "a" or "")
				.. (facts.axes and facts.axes.aura and facts.axes.aura["465"] and "u" or "")
		end
		return table.concat(answers, ","), (calls.dnd or 0) + (calls.stealthed or 0) + (calls.form or 0)
			+ (calls.threat or 0) + (calls.aura or 0)
	end
	wow.Fire("PLAYER_ENTERING_WORLD")
	-- (2026-12-26: the first look after the event asks, once; the Chat Bubbles page's code, gone with bda94b27, did it
	-- within the event, so 10 looks had none.)
	local _, first = Works(1)
	Check("event words: asked once after the loading screen", first > 0 and first <= 5, first .. " calls")
	local new, asked = Works(10)
	local old, askedOld = Old("eventWords", function() return Works(10) end)
	Check("event words: the same answers as polled", new == old, new .. " / old " .. old)
	Check("event words: the game not asked again with nothing new (old: each working out)", asked == 0 and askedOld >= 30,
		("%d calls in 10, old %d"):format(asked, askedOld))
	wow.Fire("PLAYER_FLAGS_CHANGED", "player")
	wow.Fire("UNIT_AURA", "player")
	local _, afterEvent = Works(1)
	Check("event words: asked again after their event", afterEvent >= 2, afterEvent .. " calls")
	-- Elites near: the plate units kept, the same answers as the game's list.
	local up = {}
	C_NamePlate.GetNamePlates = function()
		local list = {}
		for _, unit in ipairs(up) do list[#list + 1] = { namePlateUnitToken = unit } end
		return list
	end
	for i = 1, 20 do
		up[i] = "nameplate" .. i
		wow.Fire("NAME_PLATE_UNIT_ADDED", up[i])
	end
	ns.EnemyNPCRank = function(unit) return (unit == "nameplate7" or unit == "nameplate12") and "elite" or nil end
	-- luacheck: push ignore 111 112 113 121 122
	CheckInteractDistance = function(unit, index) return unit == "nameplate12" and index == 4 end
	-- luacheck: pop
	assert(ns.CompileRule("elite11 or elite28"))
	local function Elites()
		now = now + 1
		local facts = ns.RuleFacts(false)
		return tostring(facts.elite11) .. "," .. tostring(facts.elite28)
	end
	local e = Elites()
	local eOld = Old("elitePlates", Elites)
	Check("elites: the same answers from the kept units", e == eOld and e == "false,true", e .. " / old " .. eOld)
	local made = KB(Elites, 200)
	local madeOld = Old("elitePlates", function() return KB(Elites, 200) end)
	Check("elites: less garbage a look (old: the game's list each)", made < madeOld,
		("%.2f KB per 200, old %.2f"):format(made, madeOld))
	-- A cast: each rule's text searched once, not each frame.
	local lowered = 0
	local lower = string.lower
	string.lower = function(s) lowered = lowered + 1 return lower(s) end -- luacheck: ignore 122
	-- luacheck: push ignore 111 112 113 121 122
	UnitCastingInfo = function() return "Frostbolt" end
	-- luacheck: pop
	ns.db.frameRules = ns.db.frameRules or {}
	local keep = { ns.db.frameRules.castProbeA, ns.db.frameRules.castProbeB }
	ns.db.frameRules.castProbeA, ns.db.frameRules.castProbeB = "Cities AND Mounted", "In combat OR Casting"
	local function Frames(n)
		local out = {}
		for i = 1, n do
			now = now + 1
			out[i] = tostring(ns.CastingRuleOn())
		end
		return table.concat(out, ",")
	end
	Frames(1)
	lowered = 0
	local c = Frames(20)
	local loweredNew = lowered
	lowered = 0
	local cOld = Old("castRule", function() return Frames(20) end)
	Check("cast rule: the same answer each frame", c == cOld and c:find("true", 1, true) ~= nil, c:sub(1, 20))
	Check("cast rule: no rule lowered again (old: each frame)", loweredNew == 0 and lowered > 0,
		("%d lowered in 20 frames, old %d"):format(loweredNew, lowered))
	string.lower = lower -- luacheck: ignore 122
	ns.db.frameRules.castProbeA, ns.db.frameRules.castProbeB = keep[1], keep[2]
	-- luacheck: push ignore 111 112 113 121 122
	UnitIsDND, IsStealthed, GetShapeshiftForm, UnitThreatSituation = Was.UnitIsDND, Was.IsStealthed,
		Was.GetShapeshiftForm, Was.UnitThreatSituation
	C_UnitAuras.GetPlayerAuraBySpellID = Was.Aura
	C_NamePlate.GetNamePlates, CheckInteractDistance, UnitCastingInfo = Was.GetNamePlates, Was.CheckInteractDistance,
		Was.UnitCastingInfo
	-- luacheck: pop
	ns.EnemyNPCRank = Was.EnemyNPCRank
end
-- luacheck: pop

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
