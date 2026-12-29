-- /cine debug platerange: distance on nameplates in game: the Smart rows'
-- Within / Past ~30 yards and the Nameplates page's Enemies within ~30 yd
-- (Tools/plate-distance-plan.md, ledger Tools/tests/plate-distance.md). ~30
-- is ns.NEAR_YARDS, measured by your spell nearest 30 yards, in fights and
-- out (2026-11-25: no yards box, it promised any number). Your one action:
-- stand near red mobs, out of a fight (a step asks you closer if none is in
-- reach). Steps:
--   1 rows    two Smart rows for the run, NPC within ~30 yd (green arrow) and
--             NPC past ~30 yd (red glow), every Style switch over them on;
--             both ids valid, what measures ~30 here (PASS/FAIL)
--   2 plates  10 samples over 5 s of every plate: the row it goes by
--             (ns.PlateRowNow) against ns.UnitWithinYards(unit, 30), no plate
--             both within and past, marks drawn, the cost of 40 asks; a shot
--   3 drawer  Nameplate Marks open: the NPC row's line says Within ~30 yards
--             with "N yd" after it, inside the drawer, no dropdown cut; a shot
--   4 nearby  Enemies within ~30 yd, the Hostile NPCs and Enemy players rows
--             emptied, CineMode on (and back): enemy plates within shown by
--             that row (ns.PlateItemsWhy), further hidden, both ways on the
--             same mobs by the test's own distance (ns.plates.nearYards), each
--             fade eased; the row's label on the Nameplates page; a shot
--   5 fight   both on in a fight: no blocked action, the yards still answered
--             (proven, run 10 q44a9)
--   6 ladder  the picks of 2026-12-25 (Tools/plate-distance-ladder-plan.md): the tabs' new rows shot, both
--             render distances set and put back, Show within 15 as you walk up to a friendly NPC in CineMode
--   7 fighting Friendly players: Fighting (Tools/fighting-friends-plan.md): the page's line shot; near players who
--             fight mobs, whose plate is up and when, their target, whether UNIT_FLAGS says it; what a city asks
--             for if you start in one; the cost on and off
-- Settings put back at the end (your rows, switches, CineMode as it was).
-- Into CinematicDB.plateRangeTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
-- (Step 4's: the kinds' ticks emptied, the row on.)
local KIND_PREFIXES = { "plateAlways", "plateGroup", "plateCombat", "plateCombatPvP", "plateCinematic", "plateInCities",
	"plateInInstances", "plateInPvP", "plateInBGs", "plateTargetEnemy", "plateTargetFriendly" }
local NEAR_SETTINGS = { "handlePlates", "plateAlwaysNearbyEnemies", "plateWithinNPCs", "plateAlwaysFriendlyNPCs",
	"followFriendlyNPCs" }
for _, kind in ipairs({ "EnemyNPCs", "Enemies" }) do
	for _, prefix in ipairs(KIND_PREFIXES) do NEAR_SETTINGS[#NEAR_SETTINGS + 1] = prefix .. kind end
end

local X = ns.NEAR_YARDS
local IN, PAST = "npcsIn" .. X .. "y", "npcsPast" .. X .. "y"
local SETTINGS = { "styleGeneral", "handlePlateStyle", "plateMarks", "markOrder", "markNames",
	IN .. "MarkStyle", IN .. "MarkColor", IN .. "MarkR", IN .. "MarkG", IN .. "MarkB",
	PAST .. "MarkStyle", PAST .. "MarkColor", PAST .. "MarkR", PAST .. "MarkG", PAST .. "MarkB",
	IN .. "When", PAST .. "When" }
for _, key in ipairs(NEAR_SETTINGS) do SETTINGS[#SETTINGS + 1] = key end
local PLATES = ns.CVarSet("Plate range test: plates", "/cine debug platerange: enemy and friendly plates on for the run",
	{ values = { nameplateShowEnemies = "1", nameplateShowFriends = "1", nameplateShowFriendlyNpcs = "1" } })

local nearSeen, farSeen -- (step 4: within and up, past and fading out, seen while watching a fade)
local function Plates()
	local list = {}
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(ok and plates or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if type(unit) == "string" then list[#list + 1] = { plate = plate, unit = unit } end
	end
	return list
end
local function Enemies()
	local list = {}
	for _, each in ipairs(Plates()) do
		local okR, reaction = pcall(UnitReaction, each.unit, "player")
		local okA, attack = pcall(UnitCanAttack, "player", each.unit)
		if okR and type(reaction) == "number" and reaction <= 3 and okA and attack == true then
			list[#list + 1] = each
		end
	end
	return list
end
-- (CineMode as each step needs it, yours kept for the put back: the Smart
-- rows' marks off it, run q76d2 had CineMode on and every plate hidden.)
local function Cine(r, on)
	r:Keep("cineWas", ns.IsCineModeOn() and "on" or "off")
	if (ns.IsCineModeOn() and true or false) ~= on and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
end
local function CineOn(r) Cine(r, true) end
-- (Your target's plate stays up by its own row: left out of the judging.)
local function IsTarget(unit)
	local ok, same = pcall(UnitIsUnit, unit, "target")
	return ok and same == true
end

ns.TestKit.Define({
	name = "platerange",
	key = "plateRangeTest",
	title = "Distance on nameplates (~30 yd)",
	about = "Smart rows Within / Past ~30 yd and Enemies within ~30 yd on real plates",
	needs = "Stand near red mobs, out of a fight",
	settings = SETTINGS,
	cvars = { "nameplateShowEnemies", "nameplateShowFriendlyNpcs", "nameplateMaxDistance" },
	-- (CineMode left alone by the kit: steps 4-5 need it on, and put it back.)
	cineMode = true,
	putBack = function(extra)
		local said = {}
		ns.plates.nearYards = nil
		if extra.plates then
			ns.ApplyCVarSet(PLATES, false)
			said[#said + 1] = "plates put back"
		end
		for _, cvar in pairs(ns.PlateWithin.RENDER) do
			local was = tonumber(extra["render_" .. cvar])
			if was and ns.PlateWithin.GetRender(cvar) ~= was then ns.PlateWithin.SetRender(cvar, was) end
		end
		if extra.cineWas and (extra.cineWas == "on") ~= (ns.IsCineModeOn() and true or false)
			and Cinematic_ToggleCineMode then
			pcall(Cinematic_ToggleCineMode)
			said[#said + 1] = "CineMode back " .. extra.cineWas
		end
		return #said > 0 and table.concat(said, ", ") or nil
	end,
	steps = {
		{ key = "rows", title = "two rows for the run", run = function(r)
			r:Keep("plates", true)
			ns.ApplyCVarSet(PLATES, true)
			Cine(r, false)
			r:Sleep(1)
			r:Verdict(not ns.IsCineModeOn(), "CineMode off for the Smart rows' steps")
			for _, key in ipairs({ "styleGeneral", "handlePlateStyle", "plateMarks" }) do r:Set(key, true) end
			r:Set("markOrder", IN .. "," .. PAST)
			r:Set(IN .. "MarkStyle", "arrow")
			r:Set(IN .. "MarkColor", "custom")
			r:Set(IN .. "MarkR", 0.2) r:Set(IN .. "MarkG", 1) r:Set(IN .. "MarkB", 0.3)
			r:Set(PAST .. "MarkStyle", "glow")
			r:Set(PAST .. "MarkColor", "custom")
			r:Set(PAST .. "MarkR", 1) r:Set(PAST .. "MarkG", 0.2) r:Set(PAST .. "MarkB", 0.2)
			-- (Always, as Add row sets it: run q88d3 left When unset and no mark showed.)
			r:Set(IN .. "When", true)
			r:Set(PAST .. "When", true)
			r:Verdict(ns.MarkRowValid(IN) and ns.MarkRowValid(PAST), "both row ids valid")
			r:Verdict(ns.StyleOn("plateMarks") == true, "Nameplate Marks on (every switch over it)")
			local calm, calmName, fight, fightName = ns.YardsRingInfo(X)
			r:Log(("~%d yd measured with: out of fights %s yd (%s), in fights %s yd (%s)"):format(X, tostring(calm),
				tostring(calmName), tostring(fight), tostring(fightName)))
			r:Verdict(calm ~= nil and calm == fight, "the same spell in fights and out: " .. tostring(calmName))
			local rings, short, long = ns.YardsRings()
			local list = {}
			for key, each in pairs(rings) do
				for _, ring in ipairs(each) do list[#list + 1] = key .. " " .. ring.yards end
			end
			r:Log(("rings: spells %s; interact %d and %d (no spell can say only)"):format(
				#list > 0 and table.concat(list, ", ") or "none", short, long))
		end },
		{ key = "plates", title = "plates against the rows", run = function(r)
			local count = r:WaitFor("Stand where mobs or NPCs have plates, out of a fight. No need to move.", {
				check = function() return not InCombatLockdown() and #Plates() >= 1 and #Plates() end })
			r:Log("plates up: " .. tostring(count))
			local looks, agree, both, unsure, wrong, marked, unmarked = 0, 0, 0, 0, {}, 0, 0
			for i = 1, 10 do
				r:Prompt(("Checking plates: %d of 10"):format(i), "Stay where you are.", (11 - i) * 0.5)
				for _, each in ipairs(Plates()) do
					looks = looks + 1
					local within = ns.UnitWithinYards(each.unit, X)
					local past = ns.UnitWithinYards(each.unit, X, true)
					local okRow, row = pcall(ns.PlateRowNow, each.plate, each.unit)
					row = okRow and row or nil
					if within == true and past == true then both = both + 1 end
					if row == IN or row == PAST then
						local mark = ns.PlateMarkFrame and ns.PlateMarkFrame(each.plate)
						if mark and mark:IsVisible() then marked = marked + 1 else unmarked = unmarked + 1 end
					end
					local want = within == true and IN or within == false and PAST or nil
					if within == nil then
						unsure = unsure + 1
					elseif row == want then
						agree = agree + 1
					elseif #wrong < 6 then
						local okName, name = pcall(UnitName, each.unit)
						wrong[#wrong + 1] = ("%s %s: within %s, row %s"):format(each.unit,
							okName and type(name) == "string" and name or "?", tostring(within), tostring(row))
					end
				end
				r:Sleep(0.5)
			end
			r:Log(("%d plate looks: %d on the right row, %d nothing could say, %d both"):format(looks, agree, unsure, both))
			if #wrong > 0 then r:Log("wrong row: " .. table.concat(wrong, "; ")) end
			r:Verdict(looks > 0 and agree + unsure == looks, ("every plate on the row its distance says (%d of %d)"):format(
				agree, looks - unsure))
			r:Verdict(both == 0, "no plate both within and past ~30")
			-- (A plate just come up can be a sample short of its mark: 1 in 10
			-- let off, as the rows, run q25e1 9 of 10.)
			r:Verdict(marked > 0 and unmarked <= math.max(1, (marked + unmarked) / 10),
				("the row's mark drawn on its plates: %d shown, %d not"):format(marked, unmarked))
			local plates = Plates()
			if #plates > 0 then
				local start = debugprofilestop()
				for i = 1, 40 do ns.UnitInBand(plates[(i - 1) % #plates + 1].unit, "In" .. X .. "y") end
				r:Log(("40 asks (kept answers): %.3f ms"):format(debugprofilestop() - start))
			end
			r:Shot("plates: green arrow within ~30 yd, red glow past")
		end },
		{ key = "drawer", title = "the drawer says Within ~30 yards", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: the settings stay shut") end
			local ok, err = pcall(ns.OpenOptionsAt, "Nameplate Marks")
			if not ok then return r:Fail("couldn't open Nameplate Marks: " .. tostring(err)) end
			r:Sleep(0.5)
			local function Shown()
				for hint, pick in pairs(ns.yardsHints or {}) do
					if hint:IsVisible() and pick.distance == "In" .. X .. "y" then return hint end
				end
			end
			if not Shown() then
				r:WaitFor("Click the NPC - Within ~30 yards row to open its drawer.", { check = function() return (Shown()) end })
			end
			local hint = Shown()
			if not hint then return r:Fail("no Within ~30 yards line shown") end
			local drawer = hint:GetParent()
			r:Verdict((hint:GetText() or ""):find("yd") ~= nil, "after it, what measures it: " .. tostring(hint:GetText()))
			local right, edge = hint:GetRight(), drawer:GetRight()
			r:Verdict(right and edge and right <= edge, ("the hint ends inside the drawer (%s of %s)"):format(
				tostring(right and math.floor(right)), tostring(edge and math.floor(edge))))
			-- (The line's dropdowns: none cut short, "Within ~30 yards" among them.)
			local cut, seen, says = {}, 0, false
			local _, hintY = hint:GetCenter()
			for _, child in ipairs({ drawer:GetChildren() }) do
				local text = child:IsVisible() and (child.Text or child.text)
				local _, y = child:GetCenter()
				if text and text.IsTruncated and y and hintY and math.abs(y - hintY) < 6 then
					seen = seen + 1
					if text:IsTruncated() then cut[#cut + 1] = tostring(text:GetText()) end
					if text:GetText() == ns.L["Within %d yd"]:format(X) then says = true end
				end
			end
			r:Verdict(says, "the Distance dropdown says Within 30 yd")
			r:Verdict(#cut == 0, ("%d dropdowns on the line, cut short: %s"):format(seen,
				#cut > 0 and table.concat(cut, ", ") or "none"))
			r:Shot("the drawer: Within ~30 yards and what measures it", { behind = drawer })
		end },
		{ key = "nearby", title = "Enemies within ~30 yd, in CineMode", run = function(r)
			r:Keep("plates", true)
			ns.ApplyCVarSet(PLATES, true)
			r:Set("handlePlates", true)
			r:Set("plateAlwaysNearbyEnemies", true)
			for _, kind in ipairs({ "EnemyNPCs", "Enemies" }) do
				for _, prefix in ipairs(KIND_PREFIXES) do r:Set(prefix .. kind, false) end
			end
			local rules = ns.db.frameRules or {}
			for _, kind in ipairs({ "EnemyNPCs", "Enemies" }) do
				local rule = rules["plate:" .. kind]
				if type(rule) == "string" and rule:find("%S") then
					r:Log(("note: your %s row has a rule (%s): it may keep plates up too"):format(kind, rule))
				end
			end
			local count = r:WaitFor("Stand where red mobs have plates. No need to move.", {
				check = function() return not InCombatLockdown() and #Enemies() >= 1 and #Enemies() end })
			r:Log("enemy plates up: " .. tostring(count))
			CineOn(r)
			r:Prompt("CineMode on: watching the enemy plates.", "Stay where you are.", 3)
			r:Sleep(3)
			r:Verdict(ns.IsCineModeOn(), "CineMode on")
			-- Both ways on the same mobs, no walking: the row's distance set past
			-- the nearest enemy (it must show), then short of every enemy (it
			-- must hide), by the test's own ns.plates.nearYards (the page has
			-- none to set). Waits for an enemy in reach of any spell first.
			local function Reach()
				for _, yards in ipairs({ 5, 8, 11, 15, 20, 25, 28, 30, 35, 40, 45 }) do
					for _, each in ipairs(Enemies()) do
						if ns.UnitWithinYards(each.unit, yards) == true then return yards end
					end
				end
			end
			local reach = Reach()
			if not reach then
				local longest = select(1, ns.YardsRingInfo(45)) or 28
				reach = r:WaitFor(("Step a little closer: a red mob within about %d yards of you."):format(longest), {
					check = function() return not InCombatLockdown() and Reach() end })
			end
			if type(reach) ~= "number" then return r:Skip("no enemy in reach of any spell") end
			local short
			r:Log(("nearest enemy first within %d yd"):format(reach))
			local right, wrong, near, far, examples, fades = 0, 0, 0, 0, {}, {}
			nearSeen, farSeen = false, false
			for i = 1, 10 do
				if i == 6 then
					short = nil
					for _, yards in ipairs({ 5, 8, 11, 15, 20, 25, 28, 30, 35, 40 }) do
						local outside = true
						for _, each in ipairs(Enemies()) do
							if ns.UnitWithinYards(each.unit, yards) ~= false then outside = false end
						end
						if outside then short = yards end
					end
					r:Log("short of every enemy now: " .. tostring(short) .. " yd")
				end
				local yards = (i <= 5 or not short) and reach or short
				if ns.plates.nearYards ~= yards then
					ns.plates.nearYards = yards
					r:Log(("row set to %d yd"):format(yards))
					-- (The fade: some plate's level seen part way as it eases;
					-- judged only when a level moved at all.)
					local partWay, before, moved = false, {}, false
					for unit, level in pairs(ns.plates.nearLevels or {}) do before[unit] = level end
					for _ = 1, 30 do
						for unit, level in pairs(ns.plates.nearLevels or {}) do
							if level > 0.02 and level < 0.98 then partWay = true end
							if level ~= (before[unit] or 0) then moved = true end
							-- (Seen within and up while watching: counts for both ways,
							-- a wandering mob may be off again by the samples, q76d2.)
							if level >= 0.98 and not IsTarget(unit) and ns.UnitWithinYards(unit, yards) == true then
								nearSeen = true
							end
							-- (And a plate fading out as it's past: the hidden side, q25e1.)
							if level < (before[unit] or 0) and not IsTarget(unit) and ns.UnitWithinYards(unit, yards) == false then
								farSeen = true
							end
						end
						for unit in pairs(before) do
							if not (ns.plates.nearLevels or {})[unit] then moved = true end
						end
						r:Sleep(0.05)
					end
					fades[#fades + 1] = { yards = yards, partWay = partWay, moved = moved }
					r:Sleep(1.5) -- (the rest of the fade)
				end
				r:Prompt(("Checking enemy plates at %d yd: %d of 10"):format(yards, i), "Stay where you are.",
					(11 - i) * 0.5)
				local items = {}
				for _, item in ipairs(ns.PlateItemsWhy and ns.PlateItemsWhy() or {}) do items[item.key] = item end
				for _, each in ipairs(Enemies()) do
					local within = not IsTarget(each.unit) and ns.UnitWithinYards(each.unit, yards) or nil
					local okG, guid = pcall(UnitGUID, each.unit)
					local item = okG and type(guid) == "string" and items[guid]
					local shown = item and item.status ~= "hidden" or false
					local byRow = false
					for _, reason in ipairs(item and item.reasons or {}) do
						if (reason.text or ""):find(ns.L["Nearby enemies"], 1, true) then byRow = true end
					end
					if within == true then near = near + 1 elseif within == false then far = far + 1 end
					local ok = within == true and shown and byRow or within == false and not shown or within == nil
					if ok then right = right + 1 else
						wrong = wrong + 1
						if #examples < 6 then
							local okN, name = pcall(UnitName, each.unit)
							examples[#examples + 1] = ("%s: within %s, shown %s, by the row %s"):format(
								okN and type(name) == "string" and name or each.unit, tostring(within), tostring(shown),
								tostring(byRow))
						end
					end
				end
				r:Sleep(0.5)
			end
			r:Log(("enemy plate looks: %d within, %d further; %d right, %d wrong"):format(near, far, right, wrong))
			if #examples > 0 then r:Log("wrong: " .. table.concat(examples, "; ")) end
			-- (A plate moving across the line between samples: 1 in 10 let off.)
			r:Verdict(right + wrong > 0 and wrong <= math.max(1, (right + wrong) / 10),
				("enemies within the row's distance shown by it, further hidden (%d of %d)"):format(right, right + wrong))
			r:Verdict((near > 0 or nearSeen) and (far > 0 or farSeen or not short),
				("both ways seen: %d within (up while watching: %s), %d further (fading out while watching: %s)"):format(
					near, tostring(nearSeen), far, tostring(farSeen)))
			local said = {}
			for _, fade in ipairs(fades) do
				if fade.moved then
					said[#said + 1] = ("%d yd %s"):format(fade.yards, fade.partWay and "eased" or "JUMPED")
					r:Verdict(fade.partWay, ("the plate eased as the row went to %d yd, not popped"):format(fade.yards))
				else
					said[#said + 1] = ("%d yd: no plate crossed"):format(fade.yards)
				end
			end
			r:Log("fades: " .. table.concat(said, ", ") .. (" (Fade in %.1f s, out %.1f s)"):format(
				ns.db.fadeInTime or 0, ns.db.fadeOutTime or 0))
			ns.plates.nearYards = nil
			r:Sleep(2)
			r:Shot("CineMode: Enemies within ~30 yd")
		end },
		-- 5 fight: both on (a Smart row within ~30 and Enemies within ~30 yd,
		-- CineMode on), your pet's plate up if you have one: no blocked action
		-- (2026-11-25: 36 in one Forever fight from the interact distance, now
		-- never asked in fights) and the rows still answered by your spells.
		{ key = "fight", title = "a fight with both on: nothing blocked",
			proven = "run 10 q44a9 (Forever): 0 blocked, 30/30 answered", run = function(r)
			r:Keep("plates", true)
			ns.ApplyCVarSet(PLATES, true)
			for _, key in ipairs({ "styleGeneral", "handlePlateStyle", "plateMarks", "handlePlates" }) do r:Set(key, true) end
			r:Set("markOrder", IN)
			r:Set(IN .. "When", true)
			r:Set(IN .. "MarkStyle", "arrow")
			r:Set("plateAlwaysNearbyEnemies", true)
			CineOn(r)
			local blocked, answered, asked = 0, 0, 0
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("ADDON_ACTION_BLOCKED")
			watch:SetScript("OnEvent", function(_, _, addon)
				if addon == "CinematicDev" or addon == "Cinematic" then blocked = blocked + 1 end
			end)
			local answer, which = r:WaitFor("Pull a mob and fight it for about 10 seconds.", {
				check = function() return InCombatLockdown() and "fighting" end, buttons = { "No fight" } })
			if answer == "button" and which == "No fight" then
				watch:UnregisterAllEvents()
				return r:Skip("no fight")
			end
			for i = 1, 20 do
				if not InCombatLockdown() then break end
				r:Prompt(("In the fight: %d of 20"):format(i), "Keep fighting.", (21 - i) * 0.5)
				for _, each in ipairs(Plates()) do
					asked = asked + 1
					if ns.UnitWithinYards(each.unit, X) ~= nil then answered = answered + 1 end
				end
				r:Sleep(0.5)
			end
			watch:UnregisterAllEvents()
			r:Log(("in the fight: %d plate asks, %d answered by a spell"):format(asked, answered))
			r:Verdict(blocked == 0, ("no blocked action from us in the fight: %d"):format(blocked))
			r:Verdict(asked > 0 and answered > 0, "the yards still answered in the fight, by your spells")
		end },
		-- 6 ladder: the picks of 2026-12-25 (Tools/plate-distance-ladder-plan.md). The three tabs' new rows shot; the
		-- players' render distance set and put back; then Show within 15 on friendly NPCs in CineMode while you walk up
		-- to one: each NPC's plate against the distance, crossing in. What each step says of every plate, enemies too, logged.
		{ key = "ladder", title = "Show within, Enemies in and the render distances", run = function(r)
			local W = ns.PlateWithin
			if InCombatLockdown() then return r:Skip("in a fight") end
			for _, tab in ipairs({ { "plateWithinNPCs", "Friendly NPCs" }, { "plateNearYards", "Enemies" },
				{ W.RENDER.NPCs, "Nameplate range" } }) do
				r:Verdict(ns.OpenSettingByKey(tab[1]) and true or false, tab[2] .. ": its choice found on the Nameplates page")
				r:Sleep(1)
				local entry = ns.FindEntryOf(tab[1])
				local spot = entry and entry.edges and entry.edges.top
				r:Verdict(spot and spot:IsVisible() or false, tab[2] .. ": its choice is on screen")
				r:Shot("Nameplates page, " .. tab[2], { behind = SettingsPanel })
			end
			-- (What each step measures with: qc10b's 20 answered as 30 and nothing said so. Looked for as long as
			-- it takes to load, 15 s at most.)
			for _, key in ipairs({ "helpful", "harmful" }) do
				local list, by
				for _ = 1, 30 do
					list, by = ns.YardsItems(key), {}
					local waiting = false
					for _, ring in ipairs(list) do
						by[ring.yards] = by[ring.yards] or ring.ready or false
						if ring.ready == nil then waiting = true end
					end
					if not waiting then break end
					r:Sleep(0.5)
				end
				local said, missing = {}, {}
				for _, ring in ipairs(list) do
					said[#said + 1] = ("%d:%d %s range %s looks %d"):format(ring.yards, ring.item, ring.ready and "ready"
						or ring.ready == nil and "NOT LOADED" or "WRONG RANGE", tostring(ring.range), ring.tries or 0)
				end
				for yards, ready in pairs(by) do if not ready then missing[#missing + 1] = yards end end
				r:Log(key .. " items: " .. table.concat(said, ", "))
				r:Verdict(#list > 0 and #missing == 0, ("every %s step has its item (missing: %s)"):format(key,
					#missing > 0 and table.concat(missing, ", ") or "none"))
			end
			for _, cvar in pairs(W.RENDER) do
				local was = GetCVar(cvar)
				if was == nil then
					r:Log(cvar .. ": not on this client")
				else
					r:Keep("render_" .. cvar, was)
					local set = W.SetRender(cvar, 40)
					r:Verdict(set and tonumber(GetCVar(cvar)) == 40, cvar .. " set to 40, was " .. was .. ", now " .. tostring(GetCVar(cvar)))
					W.SetRender(cvar, tonumber(was))
					r:Log(cvar .. " back to " .. tostring(GetCVar(cvar)))
				end
			end
			ns.TestKit.CloseSettings()
			r:Keep("plates", true)
			ns.ApplyCVarSet(PLATES, true)
			r:Set("handlePlates", true)
			r:Set("followFriendlyNPCs", false)
			r:Set("plateAlwaysFriendlyNPCs", true)
			r:Set("plateWithinNPCs", 15)
			CineOn(r)
			W.Changed()
			local steady, crossed, shown, hidden, wrong, bad = {}, {}, 0, 0, 0, {}
			local tally, nextAt = {}, 0
			local fade = math.max(ns.FadeInTime(), ns.FadeOutTime()) + 0.6
			local function Look()
				local now = GetTime()
				if now < nextAt then return end
				nextAt = now + 0.25
				for _, each in ipairs(Plates()) do
					local unit, kind = each.unit, ns.PlateKind(each.unit)
					if kind then
						local line = {}
						for _, yards in ipairs(ns.YARD_STEPS) do
							line[#line + 1] = yards .. (({ [true] = "y", [false] = "n" })[ns.UnitWithinYards(unit, yards)] or "?")
						end
						line = kind .. " " .. table.concat(line, " ")
						tally[line] = (tally[line] or 0) + 1
					end
					if kind == "FriendlyNPCs" and not IsTarget(unit) then
						local okG, guid = pcall(UnitGUID, unit)
						guid = okG and type(guid) == "string" and not (issecretvalue and issecretvalue(guid)) and guid or unit
						local near, seen = ns.UnitWithinYards(unit, 15), steady[guid]
						if not seen or seen.near ~= near then
							if seen and seen.near == false and near == true then crossed[guid] = true end
							steady[guid] = { near = near, at = now }
						elseif now - seen.at > fade then
							local level = W.State(unit)
							local want = near == false and 0 or 1
							if want == 1 then shown = shown + 1 else hidden = hidden + 1 end
							if math.abs((level or 1) - want) > 0.02 then
								wrong = wrong + 1
								if #bad < 6 then bad[#bad + 1] = ("%s: within 15 %s, level %s"):format(unit, tostring(near), tostring(level)) end
							end
						end
					end
				end
			end
			r:WaitFor("Start about 40 yards from a friendly NPC, walk up and stand beside them.", {
				check = function()
					Look()
					return next(crossed) ~= nil and shown >= 8 and hidden >= 8
				end })
			r:Shot("CineMode, Show within 15: the near NPC's name up, the far ones gone")
			local list = {}
			for line, count in pairs(tally) do list[#list + 1] = line .. " x" .. count end
			table.sort(list)
			for i = 1, math.min(#list, 60) do r:Log("  " .. list[i]) end
			r:Log(("friendly NPC looks once settled: %d near, %d far, %d wrong"):format(shown, hidden, wrong))
			if #bad > 0 then r:Log("wrong: " .. table.concat(bad, "; ")) end
			r:Verdict(next(crossed) ~= nil, "a friendly NPC crossed 15 yards")
			r:Verdict(shown > 0 and hidden > 0 and wrong == 0, "near ones shown, far ones hidden")
		end },
		{ key = "fighting", title = "Friendly players: Fighting, on real players", run = function(r)
			local F, ROW = ns.PlateFighting, "FriendsFighting"
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first" })
			-- The page, its line open.
			r:Verdict(ns.OpenSettingByKey("row:plate:" .. ROW) and true or false, "the line is found on Nameplates & Names")
			r:Sleep(1)
			local P = ns.showPages and ns.showPages.Nameplates
			local line = P and P.lineOf.fighting
			-- (Found in a folded section, it unfolds: Tools/offline/findfolded.lua.)
			r:Verdict(line ~= nil and ns.Flag(line:IsVisible()) or false, "the Fighting line is on screen")
			if line then P.OpenSide(line, "plates", true) end
			r:Sleep(1)
			r:Shot("Nameplates & Names, Friendly players: Fighting", { behind = SettingsPanel })
			ns.TestKit.CloseSettings()
			-- That line alone, in the open world and in your fights: every other friendly player's row off, rules too.
			r:Set("handlePlates", true)
			r:Set("followFriendlyPlates", false)
			r:Set("plateWithinFriendly", 0)
			local rules = {}
			for key, rule in pairs(type(ns.db.frameRules) == "table" and ns.db.frameRules or {}) do rules[key] = rule end
			for _, row in ipairs({ "Friends", "GroupMembers", "RecentAllies", "TRP3Players", ROW }) do
				for _, prefix in ipairs(KIND_PREFIXES) do
					if ns.db[prefix .. row] then r:Set(prefix .. row, false) end
				end
				rules["plate:" .. row] = nil
			end
			r:Set("frameRules", rules)
			r:Set("plateCinematic" .. ROW, true)
			r:Set("plateCombat" .. ROW, true)
			CineOn(r)
			r:Sleep(3)
			local wants = ns.plates.friendWants
			local function City()
				local place = ns.GetPlaceType()
				wants.at = -math.huge
				ns.plates.FriendWants(ns.PlateSuffix())
				r:Log(("place %s: the line asks for plates %s, bars %s; all of friendly players' plates %s"):format(tostring(place or "open world"),
					tostring(wants.fighting), tostring(wants.fightingBody), tostring(wants.shownPlayers)))
				r:Verdict((wants.fighting and true or false) == (place ~= "city"), place == "city" and "in a city it asks for no plates"
					or "out of a city it asks for them")
			end
			if ns.GetPlaceType() == "city" then City() end
			-- Every friendly player's plate, five times a second: when they fight, with whom, how the game says it, what shows.
			local seen, n = {}, { up = 0, idle = 0, wrong = 0, hostile = 0, noTarget = 0, friendTarget = 0, group = 0, secret = 0,
				eventStart = 0, eventEnd = 0, lookStart = 0, lookEnd = 0, fades = 0, flags = 0 }
			local bad, holds = {}, {}
			local settle = math.max(ns.FadeInTime(), ns.FadeOutTime()) + 0.6
			local function Fights(unit)
				local ok, yes = pcall(UnitAffectingCombat, unit)
				if not ok or (issecretvalue and issecretvalue(yes)) then n.secret = n.secret + 1 return nil end
				return yes == true
			end
			local function Turned(rec, fights, how)
				rec.fights, rec.at = fights, GetTime()
				local key = how .. (fights and "Start" or "End")
				n[key] = n[key] + 1
				rec.ended, rec.fell = not fights and rec.at or nil, nil
			end
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("UNIT_FLAGS")
			watch:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
			watch:SetScript("OnEvent", function(_, event, unit)
				if issecretvalue and issecretvalue(unit) then return end
				local rec = unit and seen[unit]
				if not rec then return end
				if event == "NAME_PLATE_UNIT_REMOVED" then seen[unit] = nil return end
				n.flags = n.flags + 1
				local fights = Fights(unit)
				if fights ~= nil and fights ~= rec.fights then Turned(rec, fights, "event") end
			end)
			local function Look()
				local now = GetTime()
				local heal = ns.HealVisionPlatesOn and ns.HealVisionPlatesOn()
				for _, each in ipairs(Plates()) do
					local unit = each.unit
					if ns.PlateKind(unit) == "Friends" and not IsTarget(unit) then
						local fights, rec = Fights(unit), seen[unit]
						if fights ~= nil and not rec then
							rec = { fights = fights, at = now }
							seen[unit] = rec
						elseif fights ~= nil and fights ~= rec.fights then
							Turned(rec, fights, "look")
						end
						local body = Steps.Num(ns.PlateBodyLevel(unit, each.plate))
						if rec and body then
							local rest = now - rec.at
							if rec.fights then
								local with = unit .. "target"
								if not ns.Flag(UnitExists(with)) then n.noTarget = n.noTarget + 1
								elseif ns.Flag(UnitCanAttack(unit, with)) then n.hostile = n.hostile + 1
								else n.friendTarget = n.friendTarget + 1 end
								if ns.Flag(UnitInParty(unit)) or ns.Flag(UnitInRaid(unit)) then n.group = n.group + 1 end
							end
							-- (How long it stayed whole after their fight, seen from its end to nothing.)
							if rec.ended then
								if not rec.fell and body < 0.97 then rec.fell = now - rec.ended end
								if body <= 0.03 and rec.fell then
									holds[#holds + 1], n.fades, rec.ended = rec.fell, n.fades + 1, nil
								end
							end
							local want = rec.fights and rest > settle and 1 or not rec.fights and rest > 3.4 + settle and 0 or nil
							if want and not (want == 0 and heal) then
								local key = want == 1 and "up" or "idle"
								n[key] = n[key] + 1
								if math.abs(body - want) > 0.05 then
									n.wrong = n.wrong + 1
									if #bad < 6 then bad[#bad + 1] = ("%s fights %s for %.1f s, plate at %.2f, the line's level %s"):format(unit,
										tostring(rec.fights), rest, body, Steps.Show((F.State(unit)))) end
								end
							end
						end
					end
				end
			end
			local shot
			local function Done() return n.up >= 8 and n.idle >= 8 and n.hostile > 0 and n.fades >= 1 end
			local function Enough()
				Look()
				if n.up >= 3 and n.hostile > 0 and not shot then return true end
				return Done()
			end
			local ASK = "Stand where other players of your side fight mobs, outside a city. Don't target them."
			local _, answer = r:WaitFor(ASK, { check = Enough, buttons = { "Nobody fights here" } })
			if answer ~= "Nobody fights here" then
				shot = true
				r:Shot("CineMode: the plate of the player who fights is up")
				if not Done() then
					r:WaitFor("Stay near them till their fight is over", { check = Enough, buttons = { "Nobody fights here" } })
				end
			end
			watch:UnregisterAllEvents()
			r:Log(("looks: fighting %d, not fighting %d, wrong %d; Heal Vision's plates %s"):format(n.up, n.idle, n.wrong,
				tostring(ns.HealVisionPlatesOn and ns.HealVisionPlatesOn())))
			r:Log(("while fighting, their target: hostile %d, friendly %d, none %d; in your group %d; reads kept from us %d"):format(n.hostile,
				n.friendTarget, n.noTarget, n.group, n.secret))
			r:Log(("UNIT_FLAGS said %d starts and %d ends; found only by looking: %d and %d; it came %d times (this test asks the line itself 5 times a second)"):format(n.eventStart,
				n.eventEnd, n.lookStart, n.lookEnd, n.flags))
			table.sort(holds)
			r:Log(("whole after their fight: %s s"):format(#holds > 0 and ("%.1f to %.1f"):format(holds[1], holds[#holds]) or "none seen"))
			if #bad > 0 then r:Log("wrong: " .. table.concat(bad, "; ")) end
			if ns.GetPlaceType() ~= "city" and not InCombatLockdown() then City() end
			if n.up > 0 then
				r:Verdict(n.hostile > 0, "a friendly player seen fighting a hostile one or a mob")
				r:Verdict(n.idle > 0 and n.wrong == 0, "the fighting ones' plates up, the others' not")
				if #holds > 0 then r:Verdict(holds[1] > 2.5 and holds[#holds] < 4, "about 3 s more, then it fades") end
			end
			if #holds == 0 then
				-- (Nothing to judge, not a FAIL: q1836, run in Stormwind.)
				r:Skip(n.up > 0 and "no fight's end seen: the 3 s not tested" or "nobody fought near you: real fights not tested")
			end
			-- What it costs here, the same plates with the line on and off.
			Steps.Need(r, "outOfFight", { ask = "Leave the fight" })
			local function Cost()
				local plates = Plates()
				local start = debugprofilestop()
				for _ = 1, 50 do
					for _, each in ipairs(plates) do ns.RefreshPlateAlpha(each.plate) end
				end
				return (debugprofilestop() - start) / 50, #plates
			end
			local on, count = Cost()
			r:Set("plateCinematic" .. ROW, false)
			r:Set("plateCombat" .. ROW, false)
			r:Sleep(settle + 1)
			local off, after = Cost()
			r:Log(("a pass over the plates: %.3f ms with the line on (%d plates), %.3f ms off (%d plates)"):format(on, count, off, after))
			local _, _, listens = F.State("none")
			r:Verdict(not listens, "off: it hears no events")
		end },
	},
})
