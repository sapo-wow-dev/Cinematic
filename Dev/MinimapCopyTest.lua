-- /cine debug copydots: the drawn minimap copy with the scan's dots on it
-- (the user, 2026-12-21: "Add the dots"). CineMode on, the real minimap faded
-- and scanned over and over, the copy in its place. Pictures standing and
-- walking, then the real minimap from the same spot to compare. Ledger:
-- Tools/tests/second-map.md. Into CinematicDB.copyDotsTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local REVEALS = { "minimapRevealTurnIns", "minimapRevealAreas", "minimapRevealMapPin", "minimapRevealIcons",
	"minimapQuestGivers", "minimapQuestie", "minimapRevealOnPing", "minimapIndoors", "minimapKeepQuest" }

local function Pass(r, label)
	local passes, dots = ns.MinimapCopyDotState()
	r:Log(("  %s: %d whole pass(es), %d cut short (%s); last: %d points heard, %d dot(s), %.1f s; %d on the copy now;"
		.. " waited %.0f s for your pointer"):format(label, passes.done, passes.cut, tostring(passes.why), passes.points,
		passes.dots, passes.seconds or 0, #dots, passes.held or 0))
	return passes
end

-- The pointer on nothing but the world: resting on a button brings its bar up,
-- and the scan stops on a window (run qc53e: the action bars).
local function PointerClear(r)
	local function Under()
		local focus = ns.MouseFocus()
		if focus and focus ~= WorldFrame and focus ~= Minimap then return ns.FrameName(focus) end
	end
	if not Under() then return end
	r:Log("  the pointer is on " .. Under())
	r:WaitFor("Your pointer is on a button or window. Move it up toward the middle of the screen.", {
		check = function() return not Under() and "clear" end })
	r:Prompt("Good: leave the mouse there.", nil, nil, nil, true)
end

local function Picture(r, label)
	local _, _, copy = ns.MinimapCopyDotState()
	r:Fields(label .. " copy", {
		left = function() return copy:GetLeft() end,
		top = function() return copy:GetTop() end,
		alpha = function() return copy:GetAlpha() end,
		placed = function() return copy.placedBy end,
	})
	r:Shot(label, { behind = copy })
end

-- The real minimap from the same spot, the scan stopped and CineMode off for it.
local function Compare(r, label)
	ns.MinimapCopyDots(false)
	if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
	r:Sleep(2)
	r:Shot(label, { behind = Minimap })
	_G.Cinematic_ToggleCineMode()
end

-- What the game says about the dot under your mouse, every field: does a dot
-- above or below you (dimmed, with an arrow) read any differently?
local function Said()
	local focus = ns.MouseFocus()
	if focus ~= Minimap then return end
	local data = C_TooltipInfo.GetMinimapMouseover()
	if data and data.lines and #data.lines > 0 then return data end
end

local function Value(v)
	if issecretvalue and issecretvalue(v) then return "secret " .. type(v) end
	if type(v) == "table" then
		if v.GetRGB then
			local ok, text = pcall(function() return ("color %.2f %.2f %.2f"):format(v:GetRGB()) end)
			return ok and text or "color unreadable"
		end
		return "table"
	end
	return tostring(v)
end

local function Fields(t)
	local keys, out = {}, {}
	for k in pairs(t) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	for _, k in ipairs(keys) do
		if k ~= "lines" then out[#out + 1] = k .. "=" .. Value(t[k]) end
	end
	return table.concat(out, ", ")
end

local function Hover(r, label, ask)
	-- (A check can't sleep: it's called under a pcall. Held by the clock.)
	local data, since
	r:WaitFor(ask, { check = function()
		data = Said()
		if not data then since = nil return end
		since = since or GetTime()
		return GetTime() - since >= 1.5 and "hovering"
	end })
	if not data then r:Fail(label .. ": no hover data came") return end
	r:Log(("  %s: %d line(s); data: %s"):format(label, #data.lines, Fields(data)))
	for i, line in ipairs(data.lines) do r:Log(("  %s line %d: %s"):format(label, i, Fields(line))) end
	for i = 1, 6 do
		local text = _G["GameTooltipTextLeft" .. i]
		if text and text:IsVisible() then
			local w, h = Steps.Num(text:GetStringWidth()), Steps.Num(text:GetStringHeight())
			local cr, cg, cb = text:GetTextColor()
			r:Log(("  %s shown line %d: %s wide, %s high, color %s %s %s"):format(label, i, Steps.Show(w),
				Steps.Show(h), Steps.Show(Steps.Num(cr)), Steps.Show(Steps.Num(cg)), Steps.Show(Steps.Num(cb))))
		end
	end
	r:Verdict(true, label .. " read")
	r:Shot(label, { behind = { Minimap, GameTooltip } })
end

ns.TestKit.Define({
	name = "copydots",
	key = "copyDotsTest",
	title = "Minimap copy with dots",
	about = "a drawn minimap in the real one's place, with the scan's dots on it",
	needs = "Outdoors, where your minimap shows a plain dot and one with a down or up arrow",
	gamepad = false, -- (the scan needs the mouse pointer on screen)
	cineMode = true,
	files = { "Dev/MinimapCopy.lua", "Dev/MinimapCopyTest.lua", "UI/NodeSweep.lua" },
	putBack = function(extra)
		if extra.keep then return "the copy and its scan left on, as you chose (till /reload, or /cine debug minimapcopy dots)" end
		ns.MinimapCopyDots(false)
		return "the copy and its scan off"
	end,
	steps = {
		{ key = "plain", title = "hover a plain dot",
			proven = "copydots run qe9f5: one line, name and color secret",
			run = function(r)
				if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
				Hover(r, "plain dot", "Hover a bright dot with NO arrow on your minimap and hold still.")
			end },
		{ key = "arrow", title = "hover a dot with an arrow",
			proven = "copydots run qe9f5: the same fields as a plain dot",
			run = function(r)
				Hover(r, "arrow dot", "Now hover a faded dot WITH an arrow and hold still.")
			end },
		{ key = "layer", title = "the game's own dots over the copy",
			proven = "copydots run qb9e2: 5 of 5 with arrows and dimming between passes",
			run = function(r)
				for _, key in ipairs(REVEALS) do
					if ns.db[key] then r:Set(key, false) end
				end
				if ns.SetDotsOnly then ns.SetDotsOnly(false) end
				if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
				r:WaitFor("Stand where a dot has an arrow. Put the mouse on empty ground, click Ready and don't move it.",
					{ buttons = { "Ready" } })
				PointerClear(r)
				r:Prompt("Hands off the mouse: scanning.", nil, nil, nil, true)
				ns.MinimapCopyDots(true)
				local function Busy() return (ns.MinimapSweepBusy()) end
				local function State(label)
					local _, _, copy = ns.MinimapCopyDotState()
					r:Fields(label, {
						scanning = Busy,
						alpha = function() return Minimap:GetEffectiveAlpha() end,
						left = function() return Minimap:GetLeft() end,
						copyLeft = function() return copy:GetLeft() end,
						strata = function() return Minimap:GetFrameStrata() .. " over " .. copy:GetFrameStrata() end,
						icons = function() return ns.MinimapIconState() end,
					})
				end
				local function PassEnds()
					local began = r:WaitStable(Busy, 0, 30)
					return began and r:WaitStable(function() return not Busy() end, 0, 30)
				end
				if not r:Verdict(PassEnds(), "a pass ran and ended") then return end
				State("between passes")
				-- (The picture is taken 1.5 s after the call: well inside the 4 s gap.)
				Picture(r, "1 between scans: the game's dots over the copy")
				r:Verdict((Minimap:GetEffectiveAlpha() or 1) <= 0.01, "the real minimap still invisible")
				-- (And one inside a pass: called 1 s before the next one starts.)
				PassEnds()
				r:Sleep(3)
				Picture(r, "2 during a scan: our dots")
				Pass(r, "layer")
				Compare(r, "3 the real minimap from the same spot")
			end },
		{ key = "stand", title = "standing: the dots on the copy",
			proven = "copydots run qe9f5: 5 of 5 in place with the game's art",
			run = function(r)
				for _, key in ipairs(REVEALS) do
					if ns.db[key] then r:Set(key, false) end
				end
				if ns.SetDotsOnly then ns.SetDotsOnly(false) end
				if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
				r:WaitFor("Stand still near a dot. Put the mouse on empty ground, then click Ready and don't move it.",
					{ buttons = { "Ready" } })
				r:Prompt("Hands off the mouse: scanning.", nil, nil, nil, true)
				PointerClear(r)
				ns.MinimapCopyDots(true)
				local got = r:WaitStable(function() return ns.MinimapCopyDotState().done >= 2 end, 0, 40)
				local passes = Pass(r, "standing")
				r:Verdict(got, "two whole passes of the faded minimap")
				r:Verdict(passes.dots > 0, ("the scan found dots (%d)"):format(passes.dots))
				Picture(r, "1 the copy with dots, standing")
				Compare(r, "2 the real minimap from the same spot")
			end },
		{ key = "walk", title = "walking: do the dots keep up",
			proven = "copydots run q5e54: dots held their places over 80 yd",
			run = function(r)
				ns.MinimapCopyDots(true)
				r:WaitFor("Click Ready, then walk for half a minute with the keys (don't turn with the mouse).",
					{ buttons = { "Ready" } })
				PointerClear(r)
				local north, west = UnitPosition("player")
				local function Walked()
					local n, w = UnitPosition("player")
					return math.sqrt((n - north) ^ 2 + (w - west) ^ 2)
				end
				r:WaitFor("Walk now, with the keys, and keep going.", { check = function() return Walked() > 5 and "walking" end })
				r:Prompt("Keep walking: pictures are being taken.", nil, nil, nil, true)
				for i = 1, 4 do
					r:Sleep(7)
					Pass(r, "walk " .. i)
					r:Log(("  walked %.0f yd from the start"):format(Walked()))
					Picture(r, ("3 the copy while walking, %d of 4"):format(i))
				end
				r:Verdict(Walked() > 30, ("you walked while the pictures were taken (%.0f yd)"):format(Walked()))
				Compare(r, "4 the real minimap after the walk")
			end },
		{ key = "keep", title = "keep it on?",
			run = function(r)
				ns.MinimapCopyDots(true)
				local _, answer = r:WaitFor("The copy with dots is on. Keep it on to try it?",
					{ buttons = { "Keep it on", "Turn it off" } })
				r:Keep("keep", answer == "Keep it on")
				r:Log("  you chose: " .. tostring(answer))
			end },
	},
})

-- /cine debug copyplay and copypad: can it be played with (the audit,
-- 2026-12-21)? What the scan takes from the mouse pointer, the quest areas
-- blinking, and whether it works at all with the gamepad UI.
local sampler = CreateFrame("Frame")
sampler:Hide()
ns.devCopySampler = sampler -- (the offline check drives it)
local seen -- what the sampler has counted
local function Sweeping() return (ns.MinimapSweepBusy()) end

ns.SetOnUpdate(sampler, function(_, elapsed)
	local s = seen
	if not s then return end
	local busy = Sweeping()
	s.time = s.time + elapsed
	if busy then s.busy = s.busy + elapsed end
	if IsMouselooking and IsMouselooking() then s.look = s.look + elapsed end
	if ns.Flag(UnitExists("mouseover")) then
		if busy then s.overBusy = s.overBusy + elapsed else s.overFree = s.overFree + elapsed end
	end
	local focus = ns.MouseFocus()
	local on = focus == nil and "nothing" or focus == WorldFrame and "the world" or focus == Minimap and "the minimap"
		or ns.FrameName(focus)
	s.on[on] = (s.on[on] or 0) + elapsed
	if s.was and not busy then
		local _, _, _, why = ns.MinimapSweepLast()
		why = why and tostring(why) or "ran to the end"
		s.ends[why] = (s.ends[why] or 0) + 1
	end
	s.was = busy
end)

local function List(t, form)
	local parts = {}
	for key, value in pairs(t) do parts[#parts + 1] = form:format(key, value) end
	table.sort(parts)
	return #parts > 0 and table.concat(parts, ", ") or "none"
end

local function Sample(r, label, seconds)
	seen = { time = 0, busy = 0, look = 0, overBusy = 0, overFree = 0, on = {}, ends = {} }
	sampler:Show()
	r:Sleep(seconds)
	sampler:Hide()
	local s = seen
	seen = nil
	local x, y = GetCursorPosition()
	r:Log(("  %s: %.1f s, scanning %.1f s of it, camera turning (mouselook) %.1f s, pointer at %s, %s"):format(label,
		s.time, s.busy, s.look, Steps.Show(Steps.Num(x)), Steps.Show(Steps.Num(y))))
	r:Log(("  %s: passes ended: %s"):format(label, List(s.ends, "%s x%d")))
	r:Log(("  %s: the pointer was on: %s"):format(label, List(s.on, "%s %.1f s")))
	Pass(r, label)
	return s
end

local function Start(r)
	for _, key in ipairs(REVEALS) do
		if ns.db[key] then r:Set(key, false) end
	end
	if ns.SetDotsOnly then ns.SetDotsOnly(false) end
	if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
	ns.MinimapCopyDots(true)
end

local function PutBack()
	sampler:Hide()
	seen = nil
	ns.devKeepQuestTrackingTill = nil
	if ns.MinimapCopyPings then ns.MinimapCopyPings(nil) end
	if ns.MinimapCopyArea then
		ns.MinimapCopyArea(false)
		ns.MinimapCopyHideRealBlobs(false)
	end
	ns.MinimapCopyDots(false)
	return "the copy and its scan off"
end

-- "tracking menu QuestPOIs entry: yes, on": the sweep turns it off and on.
local function QuestTracking()
	local lines = ns.MinimapGameSettings()
	return lines[3]
end

local function FilterRounds(r, many, Passes, Picture)
			-- (2026-12-21, "plan for adding filters": D = the sweep's own judgement and your Ping ticks. A quest ?, a
			-- known spot, a quest area, your target's mark and a dot your filters skip are not pinged; a kind
			-- you have not ticked is remembered but not pinged. E = every tick off: nothing pinged at all.)
			local function Left(fp)
				local n = 0
				for _, c in pairs(fp.dropped) do n = n + c end
				return n
			end
			local function Filtered(label, ticks)
				r:Set("minimapDotPing", ticks)
				local fp = ns.MinimapCopyPings(true, true, true)
				r:WaitStable(function() return fp.decided > 0 end, 0, 40)
				fp.early = #fp.rings -- (pulses up the moment it was pinged: they are gone after 3 s)
				Picture(r, label .. " just after the first ping")
				local target = Passes() + 2
				r:WaitStable(function() return Passes() >= target end, 0, 40)
				local left = {}
				for why, n in pairs(fp.dropped) do left[#left + 1] = ("%s x%d"):format(why, n) end
				table.sort(left)
				local kinds = {}
				for kind, n in pairs(fp.kinds) do kinds[#kinds + 1] = ("%s x%d"):format(kind, n) end
				table.sort(kinds)
				r:Log(("  %s (ticks %q): %d dot(s) judged, %d pinged [%s], %d of a kind not ticked, left out as not a node: %s;"
					.. " game ring calls %d, pulses up %d"):format(label, ticks, fp.decided, fp.pinged, table.concat(kinds, ", "),
					fp.unwanted, #left > 0 and table.concat(left, "; ") or "none", fp.calls, #fp.rings))
				for i, rec in ipairs(fp.records) do
					r:Log(("    dot %d: kind %s, %s"):format(i, tostring(rec.kind), rec.why or "pinged"))
				end
				r:Verdict(fp.pinged + fp.unwanted + Left(fp) == fp.decided,
					label .. ": every dot judged was pinged, not ticked, or left out as no node")
				return fp
			end
			local fd = Filtered("D filtered, your Ping ticks", ns.db.minimapDotPing or "ore,herb")
			if many == "Two or more dots" and fd.pinged >= 2 then
				r:Verdict(fd.calls == 1 and fd.early >= 2, ("D: the game's ring once (%d call) and our pulse on each of %d nodes")
					:format(fd.calls, fd.pinged))
				Picture(r, "D2 our pulses on every node, the game's ring on the nearest")
			end
			local fe = Filtered("E filtered, all kinds unticked", "")
			r:Verdict(fe.pinged == 0 and fe.calls == 0, ("E: nothing pinged with every tick off (%d pinged, %d ring calls)")
				:format(fe.pinged, fe.calls))
end

ns.TestKit.Define({
	name = "copyplay",
	key = "copyPlayTest",
	title = "Minimap copy: the mouse while it scans",
	about = "how much the scan takes from your mouse, and what quest areas do",
	needs = "Outdoors next to an NPC, a dot on your minimap; best with a quest area on it too",
	gamepad = false,
	cineMode = true,
	files = { "Dev/MinimapCopy.lua", "Dev/MinimapCopyTest.lua", "UI/NodeSweep.lua" },
	putBack = PutBack,
	steps = {
		{ key = "ground", title = "mouse on empty ground",
			proven = "copyplay run qdc67: 3 passes, the pointer taken 20% of the time",
			run = function(r)
				r:WaitFor("Put the mouse on empty ground, click Ready and don't move it.", { buttons = { "Ready" } })
				PointerClear(r)
				r:Prompt("Hands off the mouse for 20 seconds.", nil, nil, nil, true)
				Start(r)
				local s = Sample(r, "ground", 20)
				r:Verdict(ns.MinimapCopyDotState().done >= 2, ("whole passes with the mouse still: %d"):format(
					ns.MinimapCopyDotState().done))
				r:Log(("  the pointer is taken %.0f%% of the time"):format(100 * s.busy / math.max(s.time, 1)))
			end },
		{ key = "npc", title = "mouse on an NPC",
			run = function(r)
				Start(r)
				r:WaitFor("Put the mouse on an NPC, so its tooltip shows, and hold it there.", { check = function()
					return ns.Flag(UnitExists("mouseover")) and "over" end })
				r:Prompt("Keep the mouse on the NPC for 20 seconds. Watch your cursor.", nil, nil, nil, true)
				-- (A pass started before your mouse got there ends first.)
				r:WaitStable(function() return not Sweeping() end, 0, 5)
				r:Sleep(1)
				local s = Sample(r, "npc", 20)
				local over = s.overFree + s.overBusy
				r:Verdict(s.busy < 0.5, ("no scan while you point at the NPC (%.1f s of %.1f)"):format(s.busy, s.time))
				r:Verdict(over > s.time - 1, ("the NPC stayed under your mouse (%.1f of %.1f s)"):format(over, s.time))
				r:Prompt("Now move the mouse to empty ground and leave it.", nil, nil, nil, true)
				r:WaitFor("Move the mouse to empty ground.", { check = function()
					return not ns.Flag(UnitExists("mouseover")) and "off" end })
				r:Verdict(r:WaitStable(Sweeping, 0, 10), "scanning came back once you moved off")
			end },
		{ key = "areas", title = "quest areas",
			run = function(r)
				Start(r)
				local _, answer = r:WaitFor("Get a blue quest area onto your minimap: click a quest in your tracker whose"
					.. " area is near, and walk until the blue shows. Then put the mouse on empty ground, click I see one"
					.. " and don't move it.", { buttons = { "I see one", "Can't get one" } })
				if answer ~= "I see one" then return r:Skip("no quest area here") end
				r:Fields("quest", {
					tracked = function() return C_SuperTrack.GetSuperTrackedQuestID() end,
					inside = function() return C_Minimap.IsInsideQuestBlob(C_SuperTrack.GetSuperTrackedQuestID()) end,
				})
				PointerClear(r)
				r:Prompt("Hands off the mouse: pictures.", nil, nil, nil, true)
				local function Edge() return r:WaitStable(Sweeping, 0, 30)
					and r:WaitStable(function() return not Sweeping() end, 0, 30) end
				if not r:Verdict(Edge(), "a pass ran and ended") then return end
				r:Log("  between passes, " .. QuestTracking())
				Picture(r, "1 quest area between scans")
				Edge()
				r:Sleep(3)
				-- (The pass starts 1 s from here: read inside it, while the shot waits.)
				C_Timer.After(1.5, function()
					r:Log(("  during the next one (scanning %s), %s"):format(tostring(Sweeping()), QuestTracking()))
				end)
				Picture(r, "2 quest area during a scan")
				Compare(r, "3 the real minimap, for the quest area")
			end },
		-- (2026-12-21, the user: "Test it": the scan leaves Track Quest POIs on, so the area and the ?
		-- stop blinking. The game's earlier finding: left on, an area's edge drew an arc at the pointer
		-- while the map moved under it (dotsweep q5565). Is that arc seen on the copy, are dots still
		-- heard, and does the pass still end the same? ns.devKeepQuestTrackingTill is the hook.)
		{ key = "areaon", title = "quest areas, tracking left on",
			run = function(r)
				Start(r)
				local _, answer = r:WaitFor("Same spot, the blue quest area on your minimap, a dot near if you can. Put the"
					.. " mouse on empty ground, click Ready and don't move it.", { buttons = { "Ready", "Can't get one" } })
				if answer ~= "Ready" then return r:Skip("no quest area here") end
				PointerClear(r)
				r:Prompt("Hands off the mouse: pictures.", nil, nil, nil, true)
				ns.devKeepQuestTrackingTill = GetTime() + 120
				local p0 = ns.MinimapCopyDotState()
				local before = { done = p0.done, points = p0.points, cut = p0.cut }
				local function Edge() return r:WaitStable(Sweeping, 0, 30)
					and r:WaitStable(function() return not Sweeping() end, 0, 30) end
				local ok = Edge()
				ns.devKeepQuestTrackingTill = GetTime() + 120
				if not r:Verdict(ok, "a pass ran and ended with tracking left on") then
					ns.devKeepQuestTrackingTill = nil
					return
				end
				r:Log("  between passes, " .. QuestTracking())
				Edge()
				r:Sleep(3)
				C_Timer.After(1.5, function()
					r:Log(("  during the next one (scanning %s), %s"):format(tostring(Sweeping()), QuestTracking()))
				end)
				-- (Whole-screen shots: your house's blob is in them too. Three in a row, a second apart, so
				-- one lands inside a pass and one between; each says whether a scan was on.)
				for i = 1, 3 do
					r:Log(("  shot %d: scanning %s"):format(i, tostring(Sweeping())))
					Picture(r, ("4%s quest area, tracking left on, a shot a second"):format(("abc"):sub(i, i)))
				end
				r:Sleep(8)
				local after = ns.MinimapCopyDotState()
				ns.devKeepQuestTrackingTill = nil
				r:Log(("  whole passes %d -> %d, cut %d -> %d, points heard %d -> %d"):format(before.done, after.done,
					before.cut, after.cut, before.points, after.points))
				r:Verdict(after.done > before.done, "passes kept finishing with tracking on")
			end },
		-- (2026-12-21, the user: "Build and queue", the plan in Tools/tests/second-map.md "Plan: quest
		-- areas that don't blink and don't arc": P1-P10. Our own area from a QuestPOIFrame on the copy,
		-- the game's hidden for the arc question. Combat and the gamepad UI are not in this run.)
		{ key = "areamine", title = "quest area drawn by us",
			run = function(r)
				Start(r)
				local _, answer = r:WaitFor("Stand inside a tracked quest's blue area (it shows on your minimap). Mouse on"
					.. " empty ground, click Ready and don't move it.", { buttons = { "Ready", "Can't get one" } })
				if answer ~= "Ready" then return r:Skip("no quest area here") end
				local function Pos()
					local map = C_Map.GetBestMapForUnit("player")
					local pos = map and C_Map.GetPlayerMapPosition(map, "player")
					if not pos then return "none" end
					local x, y = pos:GetXY()
					return Steps.Show(Steps.Num(x)) .. ", " .. Steps.Show(Steps.Num(y))
				end
				r:Fields("where", {
					map = function() return C_Map.GetBestMapForUnit("player") end,
					size = function() return table.concat({ C_Map.GetMapWorldSize(C_Map.GetBestMapForUnit("player")) }, " x ") end,
					position = Pos,
					quest = C_SuperTrack.GetSuperTrackedQuestID,
					rotate = function() return GetCVar("rotateMinimap") end,
					radius = C_Minimap.GetViewRadius,
					indoors = function() return IsIndoors() end,
				})
				local mem0 = collectgarbage("count")
				-- P1: can it be made?
				local ok, why = ns.MinimapCopyArea(true)
				if not r:Verdict(ok, "P1 a QuestPOIFrame can be made here and has the methods: " .. tostring(why)) then
					return
				end
				local frame = ns.MinimapCopyAreaState().frame
				r:Fields("frame", {
					type = function() return frame:GetObjectType() end,
					mouse = function() return frame:IsMouseEnabled() end,
					strata = function() return frame:GetFrameStrata() end,
				})
				PointerClear(r)
				r:Prompt("Hands off the mouse: pictures.", nil, nil, nil, true)
				local function Edge() return r:WaitStable(Sweeping, 0, 30)
					and r:WaitStable(function() return not Sweeping() end, 0, 30) end
				local function Counts()
					local p = ns.MinimapCopyDotState()
					return { done = p.done, cut = p.cut, points = p.points }
				end
				local function Say(a, b)
					r:Log(("  whole passes %d -> %d, cut %d -> %d, points heard %d -> %d"):format(a.done, b.done, a.cut, b.cut,
						a.points, b.points))
				end
				if not r:Verdict(Edge(), "a pass ran and ended") then return end
				local state = ns.MinimapCopyAreaState()
				-- P2 and P5, between scans: ours with the game's, then the game's alone.
				r:Log(("  ours placed: %s, quest %s, map %s (%s x %s yards), at %s, %d draw(s), %s"):format(
					state.why or "yes", tostring(state.quest), tostring(state.map), tostring(state.w), tostring(state.h),
					Steps.Show(state.x) .. ", " .. Steps.Show(state.y), state.draws or 0, tostring(state.box:IsShown())))
				Picture(r, "1 ours over the game's area, between scans")
				ns.MinimapCopyArea(false)
				Edge()
				Picture(r, "2 the game's area alone, between scans")
				-- P3 and P4: the game's hidden, tracking left on, ours on.
				ns.MinimapCopyArea(true)
				ns.devKeepQuestTrackingTill = GetTime() + 300
				ns.MinimapCopyHideRealBlobs(true)
				local c0 = Counts()
				Edge()
				r:Log("  the game's area hidden, " .. QuestTracking())
				Picture(r, "3 ours alone, the game's hidden, between scans")
				Edge()
				r:Sleep(3)
				C_Timer.After(1.5, function()
					r:Log(("  during the next one (scanning %s), %s"):format(tostring(Sweeping()), QuestTracking()))
				end)
				for i = 1, 3 do
					r:Log(("  shot %d: scanning %s"):format(i, tostring(Sweeping())))
					Picture(r, ("4%s ours alone, tracking left on, a shot a second"):format(("abc"):sub(i, i)))
				end
				r:Sleep(8)
				Say(c0, Counts())
				ns.devKeepQuestTrackingTill = nil
				ns.MinimapCopyHideRealBlobs(false)
				-- P7: the quest changes.
				local _, again = r:WaitFor("Click a different quest in your tracker (one with a blue area if you have it), then"
					.. " click Done. Mouse on empty ground.", { buttons = { "Done", "Can't" } })
				if again == "Done" then
					r:Fields("quest now", { quest = C_SuperTrack.GetSuperTrackedQuestID })
					Edge()
					r:Log(("  ours: quest %s, %d draw(s)"):format(tostring(state.quest), state.draws or 0))
					Picture(r, "5 after another quest, ours over the game's")
				end
				-- P5 at the edge, P9 cost.
				local _, edge = r:WaitFor("Walk until the edge of the blue crosses your minimap (stay close to it). Mouse on empty"
					.. " ground, click Ready and don't move.", { buttons = { "Ready", "Can't" } })
				if edge == "Ready" then
					PointerClear(r)
					Edge()
					r:Log(("  at the edge, ours at %s, %d draw(s)"):format(Pos(), state.draws or 0))
					Picture(r, "6 the edge, ours over the game's, between scans")
					ns.MinimapCopyArea(false)
					Edge()
					Picture(r, "7 the edge, the game's alone, between scans")
					ns.MinimapCopyArea(true)
				end
				r:Log(("  cost of placing ours: %.3f ms a frame on average over %d frames, worst %.2f ms; memory %+.1f KB since the start"):format(
					state.n > 0 and state.ms / state.n or 0, state.n, state.worst, collectgarbage("count") - mem0))
				ns.MinimapCopyArea(false)
				r:Log("  Note: the game's area was hidden by writing its alphas (B75): another quest's area on the world map"
					.. " may stay off until a /reload.")
			end },
		-- (2026-12-21, the user: "Build and queue": the real Nearby Dots pings only the first node and
		-- scans no more till the minimap fades; the copy's scan hears them all, so each new dot gets
		-- one ping. Round A the game's ring only, B our pulse only (is the game's seen over the copy?),
		-- C both, and a NEW dot walked into while the first ones are remembered.)
		{ key = "ping", title = "a ping for every dot",
			run = function(r)
				Start(r)
				local _, many = r:WaitFor("Stand where dots show on your minimap (ore, herbs, anything). Mouse on empty ground,"
					.. " click what fits, and don't move.", { buttons = { "Two or more dots", "One dot", "Can't get one" } })
				if many == "Can't get one" then return r:Skip("no dots here") end
				PointerClear(r)
				r:Prompt("Hands off the mouse: pings and pictures.", nil, nil, nil, true)
				local function Passes() return ns.MinimapCopyDotState().done end
				local function Report(label, p)
					r:Log(("  %s: %d node(s) remembered, %d pinged, %d game ping call(s), %d pulse(s) up now, whole passes %d"):format(
						label, #p.records, p.decided, p.calls, #p.rings, Passes()))
				end
				local function Round(label, game, own)
					local p = ns.MinimapCopyPings(game, own)
					r:WaitStable(function() return p.decided > 0 end, 0, 40)
					Picture(r, label .. " just after the first ping")
					Picture(r, label .. " a second later")
					local decided, target = p.decided, Passes() + 2
					r:WaitStable(function() return Passes() >= target end, 0, 40)
					Report(label, p)
					r:Verdict(p.decided == decided and #p.records >= 1,
						("%s: no node was pinged again over two more passes (%d, then %d)"):format(label, decided, p.decided))
					if many == "Two or more dots" then
						r:Verdict(#p.records >= 2, ("%s: two or more nodes were each pinged (%d)"):format(label, #p.records))
					end
					return p
				end
				Round("A the game's ring only", true, false)
				Round("B our pulse only", false, true)
				local p = Round("C both", true, true)
				local before = #p.records
				local _, walked = r:WaitFor("Walk until a NEW dot comes onto your minimap, mouse on empty ground, click Done"
					.. " and don't move.", { buttons = { "Done", "Can't" } })
				if walked == "Done" then
					PointerClear(r)
					local target = Passes() + 2
					r:WaitStable(function() return Passes() >= target end, 0, 40)
					Report("C after the walk", p)
					r:Verdict(#p.records > before, ("C: a new dot was pinged (%d node(s) before, %d now)"):format(before, #p.records))
					r:Verdict(p.decided == #p.records, ("C: each node pinged once (%d pinged, %d remembered)"):format(p.decided,
						#p.records))
					Picture(r, "D after the walk, a new dot")
				end
				FilterRounds(r, many, Passes, Picture)
				ns.MinimapCopyPings(nil)
			end },
		-- (2026-12-21, "Queue it": run 17 had one wanted node because the user was moving. Standing still, two or
		-- more ore or herb nodes: the game's ring once on the nearest, our pulse on each, in kind colours.)
		{ key = "pingmany", title = "pings for several wanted nodes, standing still",
			run = function(r)
				Start(r)
				local _, ok = r:WaitFor("Stand still where TWO or more ore or herb nodes show on your minimap. Mouse on empty ground,"
					.. " click Ready and don't move.", { buttons = { "Ready", "Can't get two" } })
				if ok ~= "Ready" then return r:Skip("no two nodes here") end
				PointerClear(r)
				r:Prompt("Hands off the mouse and don't move: pings and pictures.", nil, nil, nil, true)
				local function Passes() return ns.MinimapCopyDotState().done end
				FilterRounds(r, "Two or more dots", Passes, Picture)
				ns.MinimapCopyPings(nil)
			end },
		-- (2026-12-21, the user: "add a button here to try this new experimental scan feature". The dev-only row on the
		-- Minimap page, Nearby Dots: its box turns the copy and its scan on and off live, a click each way.)
		{ key = "row", title = "the dev-only box on the Minimap page", handsOff = true,
			run = function(r)
				ns.OpenOptions("Minimap")
				r:Sleep(1)
				local row = ns.copyTryRow
				r:Verdict(row ~= nil, "the Try the copy scan box was made on the Minimap page")
				if not row then return end
				r:Log(("  box: shown %s, label %q, scanning now %s"):format(tostring(ns.Flag(row:IsVisible())),
					tostring(row.labelText and row.labelText:GetText()), tostring(ns.MinimapCopyIsScanning())))
				r:Verdict(not ns.MinimapCopyIsScanning(), "it starts off (nothing is saved)")
				row:Click()
				r:Sleep(3)
				r:Verdict(ns.MinimapCopyIsScanning() and row:GetChecked(), "one click: the copy scan is on and the box ticked")
				r:Shot("the box ticked, the copy up", { behind = SettingsPanel })
				-- (Run q1fb1: with the options window open the minimap is shown, not faded, so no pass ran in 30 s: the scan
				-- waits for the fade. Close the window, as the user would, then wait for a pass.)
				ns.TestKit.CloseSettings()
				r:Verdict(r:WaitStable(function() return ns.MinimapCopyDotState().done >= 1 end, 0, 40),
					"the scan finished a whole pass once the options window was closed")
				ns.OpenOptions("Minimap")
				r:Sleep(1)
				row:Click()
				r:Sleep(1)
				row:Refresh()
				r:Verdict(not ns.MinimapCopyIsScanning() and not row:GetChecked(), "a second click: the scan is off and the box clear")
			end },
		{ key = "play", title = "play for a minute",
			run = function(r)
				Start(r)
				r:WaitFor("Click Ready, then play as you normally would for a minute: walk, turn, point at things, click them.",
					{ buttons = { "Ready" } })
				r:Prompt("Play normally for one minute.", nil, nil, nil, true)
				Sample(r, "playing", 60)
				local _, answer = r:WaitFor("Did the scanning get in your way?",
					{ buttons = { "Didn't notice", "A bit", "Annoying" } })
				r:Log("  you said: " .. tostring(answer))
				r:Verdict(true, "played for a minute, answer: " .. tostring(answer))
			end },
	},
})

ns.TestKit.Define({
	name = "copypad",
	key = "copyPadTest",
	title = "Minimap copy: with the gamepad",
	about = "whether the scan finds dots at all with the gamepad UI on",
	needs = "Outdoors, a dot on your minimap",
	gamepad = true,
	cineMode = true,
	files = { "Dev/MinimapCopy.lua", "Dev/MinimapCopyTest.lua", "UI/NodeSweep.lua" },
	putBack = PutBack,
	steps = {
		{ key = "still", title = "gamepad, standing",
			run = function(r)
				r:Prompt("Don't touch the mouse or the gamepad for 20 seconds.", nil, nil, nil, true)
				r:Sleep(3)
				Start(r)
				Sample(r, "pad, as it is", 20)
				if ns.MinimapCopyDotState().done == 0 then
					r:WaitFor("No scan finished. Move the MOUSE to the middle of the screen, above your character.", {
						check = function() local focus = ns.MouseFocus()
						return (focus == nil or focus == WorldFrame) and "clear" end })
					r:Prompt("Hands off for 20 seconds.", nil, nil, nil, true)
					Sample(r, "pad, mouse on the world", 20)
				end
				local passes = ns.MinimapCopyDotState()
				r:Verdict(passes.done > 0, ("whole passes with the gamepad UI: %d"):format(passes.done))
				r:Verdict(passes.points > 0, ("it heard dots (%d points)"):format(passes.points))
				Picture(r, "1 the copy with the gamepad UI")
			end },
		{ key = "move", title = "gamepad, walking and turning",
			run = function(r)
				Start(r)
				r:Prompt("Walk and turn the camera with the sticks for 30 seconds.", "Don't touch the mouse.", nil, nil)
				local s = Sample(r, "pad, moving", 30)
				r:Verdict(ns.MinimapCopyDotState().done > 0, ("whole passes while moving: %d (camera turning %.0f s of %.0f)")
					:format(ns.MinimapCopyDotState().done, s.look, s.time))
				Picture(r, "2 the copy after moving")
			end },
	},
})

-- /cine debug copycursor: ways to leave the world under your mouse while the
-- map is moved under it (the user, 2026-12-21: the quest giver's ! cursor turns
-- back to the plain one while it scans; run qdc67: the NPC lost 4.4 of 4.4 s).
local WAYS = {
	{ key = "asis", name = "as it is now", on = function() end },
	{ key = "motion", name = "minimap ignores mouse movement",
		on = function() Minimap:SetMouseMotionEnabled(false) end },
	{ key = "nomouse", name = "minimap ignores the mouse", on = function() Minimap:EnableMouse(false) end },
	{ key = "through", name = "mouse movement passed through",
		on = function() Minimap:SetPropagateMouseMotion(true) end },
	{ key = "hitrect", name = "nothing of the minimap clickable",
		on = function() Minimap:SetHitRectInsets(5000, 5000, 5000, 5000) end },
}

local before -- the minimap's own mouse settings
local function Remember()
	if before then return end
	before = { click = Minimap:IsMouseClickEnabled(), motion = Minimap:IsMouseMotionEnabled(),
		inset = { Minimap:GetHitRectInsets() } }
end
local function Restore()
	if not before then return end
	pcall(Minimap.SetPropagateMouseMotion, Minimap, false)
	Minimap:SetMouseClickEnabled(before.click)
	Minimap:SetMouseMotionEnabled(before.motion)
	Minimap:SetHitRectInsets(before.inset[1] or 0, before.inset[2] or 0, before.inset[3] or 0, before.inset[4] or 0)
end

-- One way, measured with the mouse on the NPC. Returns what it did.
local function Try(r, way, seconds)
	ns.MinimapCopyDots(false)
	Restore()
	local ok, err = pcall(way.on)
	if not ok then
		r:Log(("  %s: the game refused: %s"):format(way.name, tostring(err)))
		return nil
	end
	Start(r)
	local s = Sample(r, way.key, seconds)
	local passes = ns.MinimapCopyDotState()
	local got = { busy = s.busy, kept = s.overBusy, done = passes.done, points = passes.points, dots = passes.dots }
	ns.MinimapCopyDots(false)
	Restore()
	r:Log(("  RESULT %s: NPC under the mouse %.1f of %.1f s of scanning, %d whole pass(es), %d points, %d dot(s)")
		:format(way.name, got.kept, got.busy, got.done, got.points, got.dots))
	return got
end

local function Works(got) return got and got.busy > 1 and got.kept > 0.9 * got.busy and got.points > 0 end

ns.TestKit.Define({
	name = "copycursor",
	key = "copyCursorTest",
	title = "Minimap copy: keep the NPC under your mouse",
	about = "five ways to scan without your cursor losing the NPC",
	needs = "Outdoors next to an NPC who stands still, a dot on your minimap",
	gamepad = false,
	cineMode = true,
	files = { "Dev/MinimapCopy.lua", "Dev/MinimapCopyTest.lua", "UI/NodeSweep.lua" },
	putBack = function()
		ns.devSweepNoPeek = nil
		ns.MinimapCopyDots(false)
		Restore()
		before = nil
		return PutBack()
	end,
	steps = {
		{ key = "ways", title = "five ways, mouse on the NPC",
			run = function(r)
				r:WaitFor("Put the mouse on a standing NPC (a quest giver is best) and hold it there for a minute and a half.",
					{ check = function() return ns.Flag(UnitExists("mouseover")) and "over" end })
				r:Prompt("Keep the mouse on the NPC. Hands off till the next question.", nil, nil, nil, true)
				Remember()
				-- (The sweep's own look for a world thing would stop a pass that works.)
				ns.devSweepNoPeek = true
				local best
				for _, way in ipairs(WAYS) do
					local got = Try(r, way, 14)
					if way.key ~= "asis" and not best and Works(got) then best = way end
				end
				r:Verdict(best ~= nil, best and ("a way that keeps the NPC and still hears dots: " .. best.name)
					or "no way both kept the NPC and heard dots")
				if not best then return end
				pcall(best.on)
				Start(r)
				local _, answer = r:WaitFor("Scanning the new way now. Watch your cursor on the NPC for a while: did it stay?",
					{ buttons = { "It stayed", "It flickered" } })
				r:Log("  you said: " .. tostring(answer))
				r:Verdict(answer == "It stayed", "your cursor with " .. best.name .. ": " .. tostring(answer))
			end },
	},
})
