-- /cine debug questarea: when does Forever's minimap draw a quest's area, and
-- when only the gold arrow on its rim? Quest areas (Minimap page, Reveal) on
-- Forever reads the quest log, not the minimap (the sweep gets no answer
-- there): a quest counts as on the minimap when its spot from
-- C_QuestLog.GetQuestsOnMap is within the view radius + 25 yards
-- (NodeSweep.lua QuestsOnMinimap). 2026-12-05 in Stranglethorn: Tiger Mastery
-- (91 yd) and Panther Mastery (180 yd) brought it up, view radius 233 yd, yet
-- the minimap drew no area, only a gold arrow on its rim.
-- A kit test (Dev/TestKit.lua), hands off, standing where you are. Steps:
--   1 look       every quest on the map: its spot, our yards (and the quick
--                corners way, /cine debug tracking's line), the game's own
--                distance (GetDistanceSqToQuest), inside its area
--                (C_Minimap.IsInsideQuestBlob), watched, super tracked, done,
--                its blob count, and the clock hour it lies at on the
--                minimap (to match the arrow); a shot of the minimap
--   2 watch      the quests Quest areas counts now, their watch flipped
--                (watched <-> not): a shot, the reads again; flipped back
--   3 supertrack the super tracking moved to the nearest other unfinished
--                quest, then to none: a shot each (does the drawn area go
--                with it?); put back
--   4 inside     you walk into the super tracked quest's drawn area: the
--                game says you're inside, Quest areas keeps the minimap up
--                for it, by name (the one walk)
--   5 fix        nothing super tracked: no unfinished quest counts; the Why
--                line names what keeps the minimap up
-- Watch and super tracking are put back at the end, or at the next login
-- after a /reload mid-run (putBack). Ledger: Tools/tests/quest-area-reveal.md.
-- Into CinematicDB.questAreaTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local Steps = ns.TestSteps
local REACH = 25 -- yards past the view radius Quest areas counts an area (NodeSweep.lua QUEST_AREA_REACH)

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function Num(v) return type(v) == "number" and not Secret(v) end

-- CineMode on for the run (CineMode is always on for a player's report); what it was
-- is kept once, by the first step that turns it on (putBack: areaCine).
local function CineOn(r)
	local was = ns.IsCineModeOn and ns.IsCineModeOn() and true or false
	return Steps.Cine(r, true, not was and { keep = "areaCine" } or nil)
end

-- What's on screen of the minimap, against a UI at full (0 when it isn't shown).
local function Seen()
	if not ns.Flag(Minimap:IsVisible()) then return 0 end
	return (Num(Minimap:GetEffectiveAlpha()) and Minimap:GetEffectiveAlpha() or 1)
		/ math.max(Num(UIParent:GetEffectiveAlpha()) and UIParent:GetEffectiveAlpha() or 1, 0.01)
end
local MAP_ROWS = { "minimap", "minimapheader", "minimapzone", "minimaptracking", "minimapcalendar", "minimapclock",
	"minimapaddons" }
-- The minimap forced up or off in CineMode (every setting through r:Set: put back by the kit).
local function MapShows(r, up)
	local show = {}
	for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
	for _, key in ipairs(MAP_ROWS) do show[key] = up end
	r:Set("cineShow", show)
	r:Set("alwaysShowMinimap", up)
	-- (Run q0142: the user's profile "My setup" had Show in: Minimap OFF, so Cinematic made no
	-- entry for the minimap and nothing faded it in q2ad2, qe11a and q0142 (/cine debug minimap:
	-- "not faded by Cinematic now ... minimap page handled false"). The test sets it, as a
	-- player's report has it on.)
	r:Set("showInMinimap", true)
	ns.BumpSettings()
end
-- Waits up to `secs` for the minimap to be up (or gone); whether it came.
local function WaitMap(r, up, secs)
	for _ = 1, secs * 2 do
		local seen = Seen()
		if up and seen > 0.95 or not up and seen < 0.02 then return true end
		r:Sleep(0.5)
	end
	return false
end

-- The managed entry of a frame (Frames.lua's ns.managed).
local function EntryOf(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame then return entry end
	end
end
-- What Inspect (/cine why) says about the minimap now: its status and every reason, logged.
local function WhyMinimap(r, label)
	local entry = EntryOf(Minimap)
	if not (entry and ns.WhyExplainForTest) then r:Log(label .. ": no managed minimap entry or no Inspect") return end
	local ok, title, status, out = pcall(ns.WhyExplainForTest, entry)
	if not ok then r:Log(label .. ": Inspect errored: " .. tostring(title)) return end
	r:Log(("%s: Inspect says %s is %s"):format(label, tostring(title), tostring(status)))
	for _, item in ipairs(out or {}) do
		r:Log(("    %s: %s (%s%s)"):format(tostring(item.state), tostring(item.text), tostring(item.page),
			item.setting and (", " .. tostring(item.setting)) or ""))
	end
end

-- Where you are in world yards (x north, y west), or nil and why.
local function Here()
	local mapID = C_Map.GetBestMapForUnit("player")
	if not Num(mapID) then return nil, "no map here" end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then return nil, "no position on the map here" end
	local continent, world = C_Map.GetWorldPosFromMapPos(mapID, pos)
	if not (world and Num(world.x) and Num(world.y)) then return nil, "no world position" end
	return { map = mapID, continent = continent, x = world.x, y = world.y }
end

-- The clock hour a spot north / west of you lies at on the minimap (12 up),
-- with the minimap turning with you when rotateMinimap is on.
local function Clock(north, west)
	local deg = math.deg(math.atan2(-west, north)) -- (clockwise from north)
	if GetCVar("rotateMinimap") == "1" then
		local ok, facing = pcall(GetPlayerFacing)
		if ok and Num(facing) then deg = deg + math.deg(facing) end -- (facing turns left)
	end
	local hour = math.floor((deg % 360) / 30 + 0.5) % 12
	return hour == 0 and 12 or hour
end

local function Watched(id)
	local ok, kind = pcall(C_QuestLog.GetQuestWatchType, id)
	if not ok then return "err" end
	return kind == nil and "no" or kind == 1 and "manual" or kind == 0 and "auto" or tostring(kind)
end

local function SuperTracked()
	local ok, id = pcall(C_SuperTrack.GetSuperTrackedQuestID)
	return ok and Num(id) and id ~= 0 and id or nil
end

-- Every quest on your map now, one line each; the ones Quest areas counts.
local function Look(r, label)
	local here, why = Here()
	if not here then
		r:Log(label .. ": CAN'T TELL: " .. why)
		return nil
	end
	local okRadius, radius = pcall(C_Minimap.GetViewRadius)
	radius = okRadius and Num(radius) and radius or nil
	local okZoom, zoom = pcall(Minimap.GetZoom, Minimap)
	r:Log(("%s: map %d, view radius %s yd, zoom %s, rotateMinimap %s, questPOI %s, map for POIs %s, super tracked %s"):format(
		label, here.map, radius and ("%.0f"):format(radius) or "?", okZoom and tostring(zoom) or "?",
		tostring(GetCVar("rotateMinimap")), tostring(GetCVar("questPOI")),
		tostring(select(2, pcall(C_QuestLog.GetMapForQuestPOIs))), tostring(SuperTracked())))
	if ns.QuestRevealReport then r:Log(label .. ": tracking line: " .. tostring(ns.QuestRevealReport())) end
	local quests = C_QuestLog.GetQuestsOnMap(here.map)
	if type(quests) ~= "table" then
		r:Log(label .. ": GetQuestsOnMap gave " .. type(quests))
		return nil
	end
	local counted, all, any = {}, {}, {}
	local blobCount = _G.GetQuestPOIBlobCount
	for _, q in ipairs(quests) do
		local id = q.questID
		if Num(id) and Num(q.x) and Num(q.y) then
			local _, world = C_Map.GetWorldPosFromMapPos(here.map, CreateVector2D(q.x, q.y))
			local north, west = world and world.x - here.x, world and world.y - here.y
			local yards = north and math.sqrt(north ^ 2 + west ^ 2)
			local okD, distSq, onContinent = pcall(C_QuestLog.GetDistanceSqToQuest, id)
			local game = okD and Num(distSq) and math.sqrt(distSq)
			local okIn, inside = pcall(C_Minimap.IsInsideQuestBlob, id)
			local done = C_QuestLog.IsComplete(id) == true
			local okB, blobs = pcall(blobCount or error, id)
			-- (As Quest areas counts since run q183a: a turn-in in the view, or
			-- the super tracked quest's spot in it (+REACH) or you inside its area.)
			local super = SuperTracked()
			local counts = yards and radius and (done and yards <= radius
				or id == super and (yards <= radius + REACH or (okIn and inside == true))) or false
			local entry = { id = id, title = C_QuestLog.GetTitleForQuestID(id) or tostring(id), yards = yards,
				counts = counts }
			all[#all + 1] = entry
			if counts and not done then counted[#counted + 1] = entry end
			if counts then any[#any + 1] = entry end
			r:Log(("  %s (%d): spot %.4f, %.4f; ours %s yd at %s o'clock; game's %s yd (on continent %s); inside area %s; watched %s; done %s; inProgress %s; indicator %s; depth %s; objectives %s; blobs %s; Quest areas counts it %s"):format(
				entry.title, id, q.x, q.y, yards and ("%.0f"):format(yards) or "?",
				north and tostring(Clock(north, west)) or "?", game and ("%.0f"):format(game) or tostring(distSq),
				tostring(onContinent), okIn and tostring(inside) or "err", Watched(id), tostring(done),
				tostring(q.inProgress), tostring(q.isMapIndicatorQuest), tostring(q.childDepth),
				tostring(q.numObjectives), blobCount and (okB and tostring(blobs) or "err") or "no such function",
				tostring(counts)))
		end
	end
	table.sort(counted, function(a, b) return a.yards < b.yards end)
	table.sort(any, function(a, b) return a.yards < b.yards end)
	r:Log(("%s: %d quests on the map, %d areas Quest areas counts, %d counted in all (turn-ins too)"):format(label,
		#all, #counted, #any))
	return counted, all, any
end

local function MinimapShot(r, label)
	r:Shot(label, { behind = Minimap })
end

ns.TestKit.Define({
	name = "questarea",
	key = "questAreaTest",
	title = "Minimap quest areas: area or rim arrow",
	about = "when the minimap draws a quest's area and when only its rim arrow; hands off, where you stand",
	needs = "Out in the open world with quests nearby (where a gold arrow sits on the minimap's rim)",
	-- (No gamepad gate: the minimap draws quest areas the same with either input.)
	files = { "UI/NodeSweep.lua" },
	settings = { "cineShow", "alwaysShowMinimap", "showInMinimap", "minimapRevealAreas", "minimapRevealTurnIns", "minimapRevealIcons",
		"minimapRevealNodes", "minimapRevealMapPin", "minimapQuestGivers" },
	context = function()
		local zone = GetZoneText and GetZoneText() or "?"
		return ("zone %s; Quest areas %s, Quest turn-ins %s; quests-only reveal %s"):format(zone,
			tostring(ns.db.minimapRevealAreas), tostring(ns.db.minimapRevealTurnIns),
			tostring(ns.CanRevealQuestsOnly and ns.CanRevealQuestsOnly()))
	end,
	putBack = function(extra)
		local said = {}
		for key, was in pairs(extra) do
			local id = tonumber(key:match("^watch:(%d+)$") or "")
			if id then
				if was == "no" then C_QuestLog.RemoveQuestWatch(id) else C_QuestLog.AddQuestWatch(id) end
				said[#said + 1] = ("watch %d %s"):format(id, was == "no" and "off" or "on")
			end
		end
		if extra.superTracked ~= nil then
			C_SuperTrack.SetSuperTrackedQuestID(extra.superTracked == "<nil>" and 0 or extra.superTracked)
			said[#said + 1] = "super tracked " .. tostring(extra.superTracked)
		end
		-- (Step 6: the game's own switches and CineMode, put back after a /reload too.)
		if extra["cvar:questPOI"] ~= nil then
			pcall(SetCVar, "questPOI", extra["cvar:questPOI"])
			said[#said + 1] = "questPOI " .. tostring(extra["cvar:questPOI"])
		end
		local trackIndex = tonumber(extra.trackingIndex or "")
		if trackIndex and extra.trackingWas ~= nil and C_Minimap and C_Minimap.SetTracking then
			pcall(C_Minimap.SetTracking, trackIndex, extra.trackingWas == true or extra.trackingWas == "true")
			said[#said + 1] = "Quest POIs tracking " .. tostring(extra.trackingWas)
		end
		if extra.areaCine == false and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			Cinematic_ToggleCineMode()
			said[#said + 1] = "CineMode off again"
		end
		return #said > 0 and table.concat(said, ", ") or "nothing changed"
	end,
	steps = {
		{ key = "look", proven = "questarea run q7525: 8 quests read, our yards = the game's", title = "every quest on the map, and the minimap", run = function(r)
			local counted, all = Look(r, "look")
			MinimapShot(r, "minimap as it is")
			if not all then return r:Fail("couldn't read the quests on this map") end
			r:Verdict(#all > 0, ("%d quests read, %d counted by Quest areas"):format(#all, #(counted or {})))
		end },
		{ key = "watch", proven = "questarea run q65d6: watch flipped and back, super tracking put back", title = "the counted quests' watch flipped", run = function(r)
			local counted = Look(r, "before")
			-- (Run q7525: Tiger Mastery was done by then, a turn-in, and this step
			-- skipped. Only an unfinished quest has an area to draw.)
			if not counted or #counted == 0 then
				return r:Skip("no unfinished quest's spot is within the minimap's view here: stand nearer one")
			end
			-- (Run qfd20: taking the super tracked quest off the tracker dropped
			-- its super tracking too, and this step didn't put it back: the
			-- player's was lost. Kept first, put back here and in putBack.)
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			local flipped = {}
			for i = 1, math.min(3, #counted) do
				local q = counted[i]
				local was = Watched(q.id)
				r:Keep("watch:" .. q.id, was)
				local ok, did
				if was == "no" then ok, did = pcall(C_QuestLog.AddQuestWatch, q.id)
				else ok, did = pcall(C_QuestLog.RemoveQuestWatch, q.id) end
				q.was = was
				flipped[#flipped + 1] = q
				r:Log(("%s: watched %s -> %s (call %s %s)"):format(q.title, was, Watched(q.id), tostring(ok), tostring(did)))
			end
			r:Sleep(1.5)
			Look(r, "flipped")
			MinimapShot(r, "watch flipped")
			local changed = 0
			for _, q in ipairs(flipped) do
				local was = q.was
				if (Watched(q.id) == "no") ~= (was == "no") then changed = changed + 1 end
				if was == "no" then C_QuestLog.RemoveQuestWatch(q.id) else C_QuestLog.AddQuestWatch(q.id) end
			end
			r:Sleep(1)
			if SuperTracked() ~= superWas then
				r:Log(("super tracking %s after the watch flip (was %s): put back"):format(tostring(SuperTracked()),
					tostring(superWas)))
				pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
				r:Sleep(1)
			end
			Look(r, "put back")
			r:Verdict(changed == #flipped, ("%d of %d watches flipped, then put back"):format(changed, #flipped))
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (Run q7525: the gold rim arrow is the super tracked quest's, rule
		-- forever.minimap.supertrack-rim-arrow. Run q6808: with Panther Mastery
		-- super tracked, its area was drawn around you though its spot was 332 yd
		-- off, and no other quest's area showed. Asked now, wherever you stand:
		-- does the area go with the super tracking? A shot with the super
		-- tracking moved to another unfinished quest, one with none.)
		{ key = "supertrack", proven = "questarea run q183a: the area and arrow follow the super tracking", title = "super tracking moved, then none", run = function(r)
			local _, all = Look(r, "before")
			if not all then return r:Fail("couldn't read the quests on this map") end
			local was = SuperTracked()
			r:Keep("superTracked", was or "<nil>")
			local other
			for _, q in ipairs(all) do
				if q.id ~= was and not C_QuestLog.IsComplete(q.id) and (not other or q.yards < other.yards) then other = q end
			end
			local moved
			if other then
				pcall(C_SuperTrack.SetSuperTrackedQuestID, other.id)
				r:Sleep(1.5)
				moved = SuperTracked() == other.id
				Look(r, "super tracked " .. other.title)
				MinimapShot(r, "super tracked " .. other.title)
			else
				r:Log("no other unfinished quest on this map to move the super tracking to")
			end
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1.5)
			local cleared = SuperTracked() == nil
			Look(r, "super tracked none")
			MinimapShot(r, "super tracked none")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, was or 0)
			r:Sleep(1)
			r:Log(("super tracked put back: %s (was %s)"):format(tostring(SuperTracked()), tostring(was)))
			r:Verdict((moved or not other) and cleared and SuperTracked() == was,
				("moved to %s %s, cleared %s, put back"):format(other and other.title or "-", tostring(moved), tostring(cleared)))
		end },
		-- (Run q183a: only the super tracked quest's area is drawn, and it
		-- reaches far past its spot. Quest areas now also counts it while
		-- you're inside it, by C_Minimap.IsInsideQuestBlob, false at every look
		-- so far, never inside one. One walk: into the drawn outline.)
		{ key = "inside", proven = "questarea run q5d28: inside true in the middle, minimap up, named", title = "inside the super tracked quest's area", run = function(r)
			local id = SuperTracked()
			if not id or C_QuestLog.IsComplete(id) then
				return r:Skip("no unfinished quest is super tracked: super track one whose area is near (its blue outline)")
			end
			if not (ns.CanRevealQuestsOnly and ns.CanRevealQuestsOnly()) then
				return r:Skip("Quest areas doesn't use the quest log on this client (the sweep answers, or no quest APIs)")
			end
			-- (Run q2ad2: this step ran with CineMode off and "keeps the minimap up" failed,
			-- reveal up false: the earlier runs had it on. A report is always with it on.)
			if not CineOn(r) then return end
			local title = C_QuestLog.GetTitleForQuestID(id) or tostring(id)
			Look(r, "outside")
			-- (Run qe2ff: "I'm inside it" clicked standing on the outline's edge
			-- (its shot), IsInsideQuestBlob false: no answer. Now the middle, and
			-- the button only for "it never said so".)
			local how = r:WaitFor(("Walk to the MIDDLE of %s's blue outline on the minimap, well inside its edge, then stop."):format(title), {
				buttons = { "I'm in the middle: nothing happened" },
				check = function()
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, id)
					return ok and isIn == true and not ns.playerMoving and "inside" or nil
				end })
			local okIn, isIn = pcall(C_Minimap.IsInsideQuestBlob, id)
			r:Log(("woke by %s; IsInsideQuestBlob(%d) %s %s"):format(tostring(how), id, tostring(okIn), tostring(isIn)))
			r:Sleep(2) -- (the next quest look: on stopping, NodeSweep.lua questLook.Due)
			Look(r, "inside")
			MinimapShot(r, "inside " .. title)
			local up, names = false, nil
			if ns.MinimapRevealWhy then up, names = ns.MinimapRevealWhy(GetTime()) end
			r:Log(("reveal now: up %s, by %s"):format(tostring(up), tostring(names)))
			r:Verdict(okIn and isIn == true, "the game says you're inside the super tracked quest's area")
			r:Verdict(up and type(names) == "string" and names:find(title, 1, true) ~= nil,
				("Quest areas keeps the minimap up for %s, named"):format(title))
		end },
		-- (The fix itself, where you stand: with nothing super tracked no
		-- unfinished quest counts; the Why line names what keeps it up.)
		{ key = "fix", proven = "questarea run q5d28: none super tracked, none counts; Why line named", title = "nothing super tracked: no quest area counts", run = function(r)
			if not (ns.CanRevealQuestsOnly and ns.CanRevealQuestsOnly()) then
				return r:Skip("Quest areas doesn't use the quest log on this client (the sweep answers, or no quest APIs)")
			end
			local was = SuperTracked()
			r:Keep("superTracked", was or "<nil>")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1)
			local report = ns.QuestRevealReport and ns.QuestRevealReport() or ""
			r:Log("tracking line: " .. tostring(report))
			r:Verdict(not report:find("area, [%d]+ yd[^)]*reveals"),
				"no unfinished quest's area counts with nothing super tracked")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, was or 0)
			r:Sleep(1)
			local why = ns.WhyTriggerNowForTest and ns.WhyTriggerNowForTest("tracking")
			r:Log(("put back: super tracked %s; Why's line: %s"):format(tostring(SuperTracked()), tostring(why)))
			if why ~= nil then
				local up, names = ns.MinimapRevealWhy(GetTime())
				r:Verdict(not (up and names) or why:find(names, 1, true) ~= nil, "the Why line names what keeps it up")
			end
		end },
		-- (B75, a player: the blue areas are gone with Cinematic on, with every other
		-- addon off, the map up (our hide flags false in his /cine debug minimap), his
		-- tracking menu at the default with Quest POIs on. Left: does one of the game's
		-- own two switches take the areas away by itself? questPOI (a character CVar,
		-- "the quest POI system will be used") and the minimap Tracking menu's Quest
		-- POIs entry. Stand INSIDE the super tracked quest's drawn area (the step 4 walk;
		-- run 4 and 6 together), CineMode on: each switch flipped, the area read by
		-- IsInsideQuestBlob and the blob count and a shot, then put back and read again.)
		{ key = "settings", title = "the game's own quest area switches: questPOI and the Quest POIs tracking", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local id = SuperTracked()
			if not id or C_QuestLog.IsComplete(id) then
				return r:Skip("super track an unfinished quest and stand inside its blue outline (run steps 4 and 6 together)")
			end
			local okIn0, isIn0 = pcall(C_Minimap.IsInsideQuestBlob, id)
			if not (okIn0 and isIn0 == true) then
				return r:Skip("not inside the super tracked quest's area (IsInsideQuestBlob " .. tostring(isIn0) .. "): run 4 and 6 together")
			end
			if not CineOn(r) then return end
			local blobCount = _G.GetQuestPOIBlobCount
			local function Read(label)
				local okIn, isIn = pcall(C_Minimap.IsInsideQuestBlob, id)
				local okB, blobs = pcall(blobCount or error, id)
				local alpha = Minimap:IsVisible() and Minimap:GetEffectiveAlpha() or 0
				r:Log(("%s: inside area %s; blobs %s; minimap on screen %s; CineMode %s; questPOI %s; %s"):format(label,
					okIn and tostring(isIn) or "err", blobCount and (okB and tostring(blobs) or "err") or "no such function",
					Num(alpha) and ("%.2f"):format(alpha) or "?", tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
					tostring(GetCVar("questPOI")), ns.MinimapIconState and ns.MinimapIconState() or "no state"))
				MinimapShot(r, label)
				return okIn and isIn, okB and blobs
			end
			Read("as it is")
			-- questPOI
			local was = GetCVar("questPOI")
			r:Keep("cvar:questPOI", was)
			local flip = was == "0" and "1" or "0"
			pcall(SetCVar, "questPOI", flip)
			r:Sleep(2.5)
			r:Verdict(GetCVar("questPOI") == flip, ("questPOI set to %s (was %s)"):format(flip, tostring(was)))
			local inFlip, blobsFlip = Read("questPOI " .. flip)
			pcall(SetCVar, "questPOI", was)
			r:Sleep(2.5)
			local inBack, blobsBack = Read("questPOI back to " .. tostring(was))
			r:Verdict(GetCVar("questPOI") == was, "questPOI put back")
			r:Log(("ANSWER questPOI %s: inside area %s, blobs %s; back to %s: inside area %s, blobs %s"):format(flip,
				tostring(inFlip), tostring(blobsFlip), tostring(was), tostring(inBack), tostring(blobsBack)))
			-- the Tracking menu's Quest POIs entry
			local want = Enum and Enum.MinimapTrackingFilter and Enum.MinimapTrackingFilter.QuestPOIs
			local index, active, name
			if want and C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingFilter then
				for i = 1, C_Minimap.GetNumTrackingTypes() do
					local ok, filter = pcall(C_Minimap.GetTrackingFilter, i)
					if ok and type(filter) == "table" and filter.filterID == want then
						local okI, info = pcall(C_Minimap.GetTrackingInfo, i)
						index, active, name = i, okI and type(info) == "table" and info.active == true, okI and type(info) == "table" and info.name
						break
					end
				end
			end
			if not index then
				r:Log("ANSWER tracking: no Quest POIs entry in this character's Tracking menu")
				return r:Skip("no Quest POIs tracking entry here (the questPOI half is above)")
			end
			r:Keep("trackingIndex", index)
			r:Keep("trackingWas", active)
			local okSet = pcall(C_Minimap.SetTracking, index, not active)
			r:Sleep(2.5)
			local _, nowInfo = pcall(C_Minimap.GetTrackingInfo, index)
			local nowActive = type(nowInfo) == "table" and nowInfo.active == true
			r:Verdict(okSet and nowActive == (not active), ("Quest POIs tracking (%s, index %d) set %s (was %s)"):format(
				tostring(name), index, tostring(not active), tostring(active)))
			local inT, blobsT = Read("Quest POIs tracking " .. tostring(not active))
			pcall(C_Minimap.SetTracking, index, active)
			r:Sleep(2.5)
			local _, backInfo = pcall(C_Minimap.GetTrackingInfo, index)
			local inB, blobsB = Read("Quest POIs tracking back to " .. tostring(active))
			r:Verdict(type(backInfo) == "table" and (backInfo.active == true) == active, "Quest POIs tracking put back")
			r:Log(("ANSWER tracking %s: inside area %s, blobs %s; back to %s: inside area %s, blobs %s"):format(
				tostring(not active), tostring(inT), tostring(blobsT), tostring(active), tostring(inB), tostring(blobsB)))
		end },
		-- (B75: the player has NOTHING super tracked (his /run: 1 nil), the areas gone with
		-- Cinematic on. Run q2ad2 and his screenshot show the game drawing SEVERAL areas
		-- at once, so Q7 (only the super tracked quest's) is wrong. Quest areas counts
		-- an unfinished quest only when it's super tracked (NodeSweep.lua QuestsOnMinimap,
		-- drawn = done or id == tracked): with nothing super tracked no area brings the
		-- faded minimap up, and the faded minimap hides the areas by design. Stand inside
		-- one or two quests' blue outlines (run 4 and 7 together). CineMode on, Reveal
		-- boxes ticked.
		--   P1 nothing super tracked: which areas the game says you are inside
		--   P2 the minimap off in CineMode: does our reveal keep it up (reveal state, seen)?
		--   P3 and are the areas then hidden by us (flags, a shot)?
		--   P4 the minimap forced up: areas drawn, our flags false (a shot)
		--   P6 the watch of one such quest taken off: does its area go (a shot)? put back
		--   P5 that quest super tracked, the minimap off again: does the reveal now keep it up?
		-- Super tracking, watch, CineMode and the settings put back.)
		{ key = "unselected", title = "nothing super tracked: are the areas drawn, does the map come up", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local _, all = Look(r, "before")
			if not all then return r:Fail("couldn't read the quests on this map") end
			local function Inside()
				local list = {}
				for _, q in ipairs(all) do
					if not C_QuestLog.IsComplete(q.id) then
						local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
						if ok and isIn == true then list[#list + 1] = q end
					end
				end
				return list
			end
			local function Names(list)
				local names = {}
				for _, q in ipairs(list) do names[#names + 1] = ("%s (%d)"):format(q.title, q.id) end
				return #names > 0 and table.concat(names, ", ") or "none"
			end
			local inside = Inside()
			if #inside == 0 then
				return r:Skip("not inside any unfinished quest's blue outline: stand inside one (best two), or run 4 and 7 together")
			end
			if not CineOn(r) then return end
			r:Set("minimapRevealAreas", true)
			r:Set("minimapRevealTurnIns", true)
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			local function Reveal()
				local up, names = false, nil
				if ns.MinimapRevealWhy then up, names = ns.MinimapRevealWhy(GetTime()) end
				return tostring(up), tostring(names)
			end
			-- P1
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1.5)
			r:Verdict(SuperTracked() == nil, "nothing is super tracked now")
			inside = Inside()
			r:Log(("P1 nothing super tracked: the game says you are inside %d unfinished quest areas: %s"):format(#inside, Names(inside)))
			if #inside == 0 then return r:Fail("inside no area once the super tracking was cleared: moved?") end
			-- P2, P3
			MapShows(r, false)
			local gone = WaitMap(r, false, 20)
			local up, by = Reveal()
			r:Log(("P2 minimap off in CineMode, nothing super tracked: it went away %s; on screen %.2f; reveal up %s by %s"):format(
				tostring(gone), Seen(), up, by))
			r:Log("  tracking line: " .. tostring(ns.QuestRevealReport and ns.QuestRevealReport()))
			r:Log(("P3 areas hidden by us %s; %s"):format(tostring(ns.minimapBlobsHidden == true),
				ns.MinimapIconState and ns.MinimapIconState() or "no state"))
			r:Shot("P3 minimap faded, nothing super tracked")
			-- P4
			MapShows(r, true)
			r:Verdict(WaitMap(r, true, 20), "P4 the minimap is up")
			r:Sleep(1.5)
			inside = Inside()
			r:Log(("P4 minimap up, nothing super tracked: on screen %.2f; inside %d: %s; areas hidden by us %s"):format(Seen(),
				#inside, Names(inside), tostring(ns.minimapBlobsHidden == true)))
			MinimapShot(r, "P4 minimap up, nothing super tracked")
			-- P6
			local target = inside[1]
			if target then
				local was = Watched(target.id)
				r:Keep("watch:" .. target.id, was)
				if was == "no" then pcall(C_QuestLog.AddQuestWatch, target.id) else pcall(C_QuestLog.RemoveQuestWatch, target.id) end
				r:Sleep(2)
				local okIn, isIn = pcall(C_Minimap.IsInsideQuestBlob, target.id)
				r:Log(("P6 %s watched %s -> %s, nothing super tracked: inside its area %s %s"):format(target.title, was,
					Watched(target.id), tostring(okIn), tostring(isIn)))
				MinimapShot(r, "P6 watch flipped: " .. target.title)
				if was == "no" then pcall(C_QuestLog.RemoveQuestWatch, target.id) else pcall(C_QuestLog.AddQuestWatch, target.id) end
				r:Sleep(1.5)
				r:Verdict(Watched(target.id) == was, "P6 the watch is back as it was")
				-- P5
				pcall(C_SuperTrack.SetSuperTrackedQuestID, target.id)
				r:Sleep(1.5)
				MapShows(r, false)
				local gone5 = WaitMap(r, false, 20)
				local up5, by5 = Reveal()
				r:Log(("P5 %s super tracked, minimap off in CineMode: it went away %s; on screen %.2f; reveal up %s by %s"):format(
					target.title, tostring(gone5), Seen(), up5, by5))
				r:Shot("P5 minimap off, " .. target.title .. " super tracked")
			end
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (Run q2ad2 and qe11a: with the minimap rows off and always-show off in CineMode,
		-- the minimap NEVER went away in 20 s, the Quest areas reveal saying nothing, and
		-- our sweep never looked ("last look never"). Something else holds it up. Here:
		-- try to fade it with every Reveal box as it is, then with all of them off, then
		-- each one alone, and log Inspect's status and reasons, the mouse, moving, the
		-- shrink state each time. Which one holds it, or none (then what Inspect names).
		-- Hands off, nothing to stand in; the mouse off the minimap.)
		{ key = "holder", title = "what holds the minimap up when it should fade", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			if not CineOn(r) then return end
			local BOXES = { "minimapRevealAreas", "minimapRevealTurnIns", "minimapRevealIcons", "minimapRevealNodes",
				"minimapRevealMapPin", "minimapQuestGivers" }
			local function Hold(label)
				local entry = EntryOf(Minimap)
				local up, by = false, nil
				if ns.MinimapRevealWhy then up, by = ns.MinimapRevealWhy(GetTime()) end
				r:Log(("%s: on screen %.2f; mouse on the minimap %s; moving %s; shrunk %s; kept full size %s; reveal up %s by %s"):format(
					label, Seen(), tostring(Minimap.IsMouseOver and Minimap:IsMouseOver()), tostring(ns.playerMoving),
					tostring(entry and entry.shrunk), tostring(ns.KeepMinimapFullSize and ns.KeepMinimapFullSize()),
					tostring(up), tostring(by)))
				WhyMinimap(r, label)
			end
			local db = ns.db
			local boxes = {}
			for _, key in ipairs(BOXES) do boxes[#boxes + 1] = key .. "=" .. tostring(db[key]) end
			r:Log(("start: handleMinimap %s, always show %s, rows %s, sweep by cursor %s; %s"):format(tostring(db.handleMinimap),
				tostring(db.alwaysShowMinimap), tostring((db.cineShow or {}).minimap), tostring(db.minimapNodesByCursor),
				table.concat(boxes, " ")))
			-- A: the boxes as you have them
			MapShows(r, false)
			local goneA = WaitMap(r, false, 15)
			Hold("A boxes as they are, rows off")
			r:Log("ANSWER A: the minimap went away " .. tostring(goneA))
			-- B: every box off
			for _, key in ipairs(BOXES) do r:Set(key, false) end
			ns.BumpSettings()
			local goneB = WaitMap(r, false, 20)
			Hold("B every Reveal box off")
			r:Log("ANSWER B: the minimap went away " .. tostring(goneB))
			r:Shot("B every Reveal box off")
			-- C: each box alone (only when B faded it, else there is nothing to compare)
			if not goneB then
				return r:Log("C skipped: the minimap stays up with every box off, so it is not a Reveal box; Inspect's reasons above name what")
			end
			for _, key in ipairs(BOXES) do
				r:Set(key, true)
				ns.BumpSettings()
				r:Sleep(8)
				local up = Seen() > 0.5
				Hold("C " .. key .. " alone")
				r:Log(("ANSWER C %s alone: the minimap is up %s"):format(key, tostring(up)))
				r:Set(key, false)
				ns.BumpSettings()
				WaitMap(r, false, 15)
			end
		end },
		-- (Run q55da: the map raised by always-show after it faded, nothing super tracked, the
		-- game saying inside Zanzil's Secret, our hide flags false: NO ring drawn. Run qe11a
		-- (Cinematic never fading it) drew both. Here, in one run, same spot: A map up, never
		-- faded in this step; B faded then raised; C the same 10 s later; then what brings the
		-- ring back: D the blob values put back by hand (hide then show), E a zoom nudge, F
		-- Cinematic off the minimap (Show in: Minimap off, the entry removed), G super tracking
		-- it then clearing it. A shot each; the ring is read from the shots, the game has no
		-- getter for what is drawn. Stand inside one unfinished quest's outline.)
		{ key = "raised", title = "raised map shows no quest area: what brings it back", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local target
			for _, q in ipairs(select(2, Look(r, "before")) or {}) do
				if not C_QuestLog.IsComplete(q.id) then
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
					if ok and isIn == true then target = target or q end
				end
			end
			if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
			MapShows(r, true) -- (before CineMode comes on, so the minimap is never faded before A)
			if not CineOn(r) then return end
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			local function InArea(label)
				local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, target.id)
				r:Log(("%s: on screen %.2f; areas hidden by us %s; %s inside its area %s %s; watched %s; super tracked %s"):format(
					label, Seen(), tostring(ns.minimapBlobsHidden == true), target.title, tostring(ok), tostring(isIn),
					Watched(target.id), tostring(SuperTracked())))
			end
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1.5)
			-- A (run q44b5: the map was faded at the start, so A was not a baseline. Type /reload
			-- first and run this alone: then the map is up, never faded, when A is read.)
			local upAtStart = Seen() > 0.95
			r:Log(("A start: map up at start %s; areas hidden by us %s (a valid baseline needs both: true, false)"):format(
				tostring(upAtStart), tostring(ns.minimapBlobsHidden == true)))
			MapShows(r, true)
			r:Verdict(WaitMap(r, true, 20), "A the minimap is up")
			r:Sleep(1.5)
			InArea("A map up, never faded in this step")
			MinimapShot(r, "A map up, never faded")
			-- B, C
			MapShows(r, false)
			local gone = WaitMap(r, false, 20)
			r:Log("B the minimap went away " .. tostring(gone) .. "; areas hidden by us " .. tostring(ns.minimapBlobsHidden == true))
			MapShows(r, true)
			r:Verdict(WaitMap(r, true, 20), "B the minimap is up again")
			r:Sleep(1.5)
			InArea("B faded then raised")
			MinimapShot(r, "B faded then raised")
			r:Sleep(10)
			InArea("C ten seconds later")
			MinimapShot(r, "C ten seconds later")
			-- D
			ns.SetMinimapBlobsHidden(true)
			r:Sleep(0.5)
			ns.SetMinimapBlobsHidden(false)
			r:Sleep(1.5)
			InArea("D blob values hidden then put back by hand")
			MinimapShot(r, "D blobs hidden then put back")
			-- E
			local zoom = Minimap.GetZoom and Minimap:GetZoom()
			if type(zoom) == "number" and Minimap.SetZoom then
				pcall(Minimap.SetZoom, Minimap, zoom == 0 and 1 or zoom - 1)
				r:Sleep(1.5)
				InArea("E zoom nudged")
				MinimapShot(r, "E zoom nudged")
				pcall(Minimap.SetZoom, Minimap, zoom)
				r:Sleep(1)
			end
			-- F
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			r:Sleep(3)
			InArea("F Cinematic off the minimap (entry " .. tostring(EntryOf(Minimap) ~= nil) .. ")")
			MinimapShot(r, "F Cinematic off the minimap")
			r:Set("showInMinimap", true)
			ns.BumpSettings()
			r:Sleep(2)
			-- (Run q44b5: no ring after B, C, D, E or F, only while super tracked (G); so D to F
			-- do not bring it back. H and I: the game's own refreshes that leave the super
			-- tracking alone.)
			-- H
			local mapID = Here()
			mapID = mapID and mapID.map
			if mapID and C_QuestLog.SetMapForQuestPOIs then
				pcall(C_QuestLog.SetMapForQuestPOIs, mapID)
				r:Sleep(1.5)
				InArea("H map for quest POIs set again")
				MinimapShot(r, "H map for quest POIs set again")
			end
			-- I: the watch off and on again
			local watchWas = Watched(target.id)
			r:Keep("watch:" .. target.id, watchWas)
			pcall(C_QuestLog.RemoveQuestWatch, target.id)
			r:Sleep(1)
			pcall(C_QuestLog.AddQuestWatch, target.id, watchWas == "auto" and 0 or 1)
			r:Sleep(1.5)
			InArea("I watch off and on")
			MinimapShot(r, "I watch off and on")
			-- G
			pcall(C_SuperTrack.SetSuperTrackedQuestID, target.id)
			r:Sleep(1.5)
			InArea("G super tracked")
			MinimapShot(r, "G super tracked")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1.5)
			InArea("G cleared again")
			MinimapShot(r, "G cleared again")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
	},
})
