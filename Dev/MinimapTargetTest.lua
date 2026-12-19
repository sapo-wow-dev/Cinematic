-- /cine debug minimaptarget: why your soft target shows on the minimap
-- (the user, 2026-12-03: a gold-and-red mark ahead of the arrow on the
-- Skeletal Warder, Forever). The game's own code says Forever's minimap
-- tracking has a "Target" filter (Enum.MinimapTrackingFilter.Target) that
-- its menu never lists and its Uncheck all leaves on
-- (Blizzard_Minimap/Camelot/MinimapConstants.lua CONDITIONAL_FILTERS,
-- Mainline/Minimap.lua CanDisplayTrackingInfo). Cinematic never sets it.
-- Steps:
--   1 read  the tracking list with each entry's filter (Target, Focus),
--           minimapTrackingShowAll, IsFilteredOut / GetDefaultTrackingValue
--           for Target and Focus, the soft target CVars, the units now
--           (proven by run qf0e1: left out unless `full`)
--   2 soft  YOUR TURN: no target, face an enemy so it's your soft target.
--           Every softenemy change logged with its time; is it kept through
--           A nothing, B a same-value SetTracking, C a shot alone? Then
--           minimap shots with the Target filter off and on, each while a
--           soft target is held (else asked again and retaken, 3 tries);
--           the filter put back at the end/next login
--           (proven by run q4589)
--   3 reveal YOUR TURN: your target or soft target held, the Target filter
--           on, CineMode turned on by the step: real Reveal sweeps watched
--           twice, the target rule OFF (ns.devTargetKindOff, as before the
--           fix: the minimap should come up) then ON (it must stay faded);
--           every finished sweep's names logged. The user 2026-12-05.
-- Gamepad left unset on purpose: the filter is the same in either mode, and
-- the context line logs the mode you were in. Into
-- CinematicDB.minimapTargetTestLog. Dev copy only.
local _, ns = ...

local FILTER = Enum and Enum.MinimapTrackingFilter or {}

-- The tracking list's index for a filter id, and whether it's on.
local function FilterIndex(filterID)
	if not (filterID and C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingFilter) then return end
	for i = 1, C_Minimap.GetNumTrackingTypes() do
		local ok, filter = pcall(C_Minimap.GetTrackingFilter, i)
		if ok and type(filter) == "table" and filter.filterID == filterID then
			local okInfo, info = pcall(C_Minimap.GetTrackingInfo, i)
			return i, okInfo and type(info) == "table" and info.active or false, okInfo and info
		end
	end
end

-- The first of Find Minerals, Herbs, Treasure this character has in its
-- tracking list: its index and info, or nil. (Forever's only sweep, the
-- cursor one, runs only with one on: run q307c, none on, no sweep.)
local GATHER = { [2580] = true, [2383] = true, [2481] = true }
local function GatherTracking()
	if not (C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo) then return end
	for i = 1, C_Minimap.GetNumTrackingTypes() do
		local ok, info = pcall(C_Minimap.GetTrackingInfo, i)
		if ok and type(info) == "table" and GATHER[info.spellID] then return i, info end
	end
end

local function Guid(unit)
	local ok, guid = pcall(UnitGUID, unit)
	if not ok then return "error" end
	if issecretvalue and issecretvalue(guid) then return "<secret>" end
	return tostring(guid)
end

local function Units(r, label)
	for _, unit in ipairs({ "target", "softenemy", "softinteract", "softfriend", "focus" }) do
		r:Fields(label .. " " .. unit, {
			exists = function() return UnitExists(unit) end,
			name = function() return UnitName(unit) end,
			guid = function() return Guid(unit) end,
		})
	end
	r:Fields(label .. " same unit", {
		target_is_softenemy = function() return UnitIsUnit("target", "softenemy") end,
		focus_is_softenemy = function() return UnitIsUnit("focus", "softenemy") end,
	})
end

local function SetFilter(r, index, on)
	local ok, err = pcall(C_Minimap.SetTracking, index, on)
	local _, active = FilterIndex(FILTER.Target)
	r:Log(("  SetTracking(%d, %s): ok=%s err=%s, Target active now %s"):format(index, tostring(on), tostring(ok),
		tostring(err), tostring(active)))
	return ok and active == on
end

ns.TestKit.Define({
	name = "minimaptarget",
	key = "minimapTargetTest",
	title = "Minimap target mark",
	about = "why your soft target shows on the minimap: the game's hidden Target tracking filter, on and off",
	needs = "Near an enemy you can face (no target selected)",
	-- (Step 3's sweep runs only with gathering tracking: the queue holds the
	-- test till you're on a character that has it. The user, 2026-12-05.)
	character = function()
		if GatherTracking() then return true end
		return false, "a character with Find Herbs or Find Minerals (Herbalism or Mining)"
	end,
	files = { "Dev/MinimapTargetTest.lua" },
	cvars = { "minimapTrackingShowAll", "SoftTargetEnemy", "SoftTargetInteract", "SoftTargetFriend",
		"SoftTargetEnemyRange", "SoftTargetEnemyArc", "SoftTargetIconEnemy", "SoftTargetForce" },
	context = function()
		local pad = C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()
		return ("gamepad enabled %s, GetCVar GamePadEnable %s"):format(tostring(pad), tostring(GetCVar("GamePadEnable")))
	end,
	putBack = function(extra)
		ns.devTargetKindOff = nil -- (stopped during step 3's OFF watch)
		local gather = ""
		if type(extra.gatherIndex) == "number" then
			local ok = pcall(C_Minimap.SetTracking, extra.gatherIndex, false)
			gather = ("gathering tracking %d off again: ok=%s; "):format(extra.gatherIndex, tostring(ok))
		end
		local was = extra.targetFilter
		if type(was) ~= "boolean" then return gather .. "Target filter: nothing to put back" end
		local index = FilterIndex(FILTER.Target)
		if not index then return gather .. "Target filter: not in the list, not put back" end
		local ok = pcall(C_Minimap.SetTracking, index, was)
		local _, active = FilterIndex(FILTER.Target)
		return gather .. ("Target filter put back to %s: ok=%s, now %s"):format(tostring(was), tostring(ok), tostring(active))
	end,
	steps = {
		{ key = "read", title = "the tracking list and the units",
			proven = "minimaptarget run qf0e1 (2026-12-03): Target filter index 21 of 24, on, menu-hidden",
			run = function(r)
			r:Log(("Enum.MinimapTrackingFilter.Target=%s Focus=%s"):format(tostring(FILTER.Target), tostring(FILTER.Focus)))
			local okN, n = r:Probe("C_Minimap.GetNumTrackingTypes()", C_Minimap.GetNumTrackingTypes)
			for i = 1, (okN and tonumber(n) or 0) do
				local okF, filter = pcall(C_Minimap.GetTrackingFilter, i)
				local okI, info = pcall(C_Minimap.GetTrackingInfo, i)
				r:Log(("  tracking %d: filterID=%s spellID=%s name=%s active=%s type=%s subType=%s"):format(i,
					tostring(okF and type(filter) == "table" and filter.filterID),
					tostring(okF and type(filter) == "table" and filter.spellID),
					tostring(okI and type(info) == "table" and info.name),
					tostring(okI and type(info) == "table" and info.active),
					tostring(okI and type(info) == "table" and info.type),
					tostring(okI and type(info) == "table" and info.subType)))
			end
			for _, which in ipairs({ "Target", "Focus" }) do
				local id = FILTER[which]
				r:Probe(("C_Minimap.IsFilteredOut(%s)"):format(which), C_Minimap.IsFilteredOut, id)
				r:Probe(("C_Minimap.GetDefaultTrackingValue(%s)"):format(which), C_Minimap.GetDefaultTrackingValue, id)
			end
			local index, active = FilterIndex(FILTER.Target)
			r:Verdict(index ~= nil, ("the Target filter is in the tracking list: index %s, active %s"):format(
				tostring(index), tostring(active)))
			Units(r, "now")
		end },
		{ key = "soft", title = "soft target on the minimap, Target filter on and off",
			proven = "minimaptarget run q4589 (2026-12-03): mark with the filter on, gone off, same soft target held",
			run = function(r)
			-- (A soft target only, already: asked only when not, as an ask
			-- already true waits for a change, 2026-12-10.)
			if UnitExists("softenemy") and not UnitExists("target") then
				r:Log("a soft target only already: not asked")
			else
				r:WaitFor("Clear your target (Esc), then face an enemy so its name shows. Don't target it.", {
					check = function() return UnitExists("softenemy") and not UnitExists("target") and "soft only" end })
			end
			Units(r, "soft only")
			r:Fields("minimap", {
				shown = function() return Minimap:IsVisible() end,
				alpha = function() return Minimap:GetEffectiveAlpha() end,
				scale = function() return Minimap:GetEffectiveScale() end,
			})
			local index, active = FilterIndex(FILTER.Target)
			if not index then return r:Skip("no Target filter in the tracking list (step 1 says why)") end
			r:Keep("targetFilter", active)
			-- Runs 1 and 2 (qf0e1, q8891) lost the soft target within 3 s of
			-- a SetTracking call + shot, and run 2 never got it back while
			-- you faced an enemy (it wanted the SAME one). So: every change of
			-- softenemy is logged with its time, the soft target is lost or
			-- kept through nothing / a no-change SetTracking / a shot alone,
			-- each timed on its own, and any soft enemy counts for a shot.
			local last, changes = Guid("softenemy"), 0
			local watch
			watch = C_Timer.NewTicker(0.1, function()
				if r.stopped or ns.TestKit.Running() ~= r then watch:Cancel() return end -- (stopped mid-step)
				local now = Guid("softenemy")
				if now ~= last then
					r:Log(("  softenemy changed: %s -> %s (%s), target %s"):format(last, now,
						tostring(UnitName("softenemy")), tostring(UnitExists("target"))))
					last, changes = now, changes + 1
				end
			end)
			local function Soft() return UnitExists("softenemy") and not UnitExists("target") end
			local function Hold(label, seconds)
				local guid = Guid("softenemy")
				r:Sleep(seconds)
				local held = Soft() and Guid("softenemy") == guid
				r:Log(("  hold %s, %.1f s: soft target %s (%s -> %s)"):format(label, seconds,
					held and "KEPT" or "LOST", guid, Guid("softenemy")))
				return held
			end
			local function Face()
				if Soft() then return end
				r:WaitFor("Face an enemy so its name shows (any enemy, no target).", {
					check = function() return Soft() and "soft" end })
			end
			local function HeldShot(label, on)
				if on ~= nil then SetFilter(r, index, on) end
				for try = 1, 3 do
					Face()
					local guid, before = Guid("softenemy"), changes
					r:Shot(("minimap, soft target only, Target filter %s (try %d)"):format(label, try), { behind = Minimap })
					-- (Not just the same guid after: run 3's shot C flickered
					-- off and back during the shot and counted as held.)
					local held = Soft() and Guid("softenemy") == guid and changes == before
					Units(r, "after shot " .. label)
					if held then return true end
					r:Log("  the soft target changed or was lost during the shot: taken again")
				end
				return false
			end
			r:Log(("A: nothing done, soft target kept? %s"):format(tostring(Hold("A nothing", 3))))
			Face()
			SetFilter(r, index, active)
			r:Log(("B: SetTracking to the same value, soft target kept? %s"):format(tostring(Hold("B same-value SetTracking", 3))))
			Face()
			r:Log(("C: a shot, no tracking call, soft target kept? %s"):format(tostring(HeldShot("as is (C)", nil))))
			r:Verdict(HeldShot("OFF", false), "shot with the filter OFF, a soft target held through it")
			r:Verdict(HeldShot("ON", true), "shot with the filter ON, a soft target held through it")
			watch:Cancel()
			r:Verdict(SetFilter(r, index, active), "the Target filter is back as it was (" .. tostring(active) .. ")")
			r:Log("look: the gold-and-red mark in the ON and as-is shots, gone in the OFF one")
		end },
		-- The user 2026-12-05: the faded minimap came up for the soft target.
		-- The Reveal sweep heard its mark as an icon (Other icons, or a dot no
		-- node name fits); now its name is "target", which reveals nothing
		-- (UI/NodeSweep.lua NodeKind, cursor.TargetDot). Real sweeps, with the
		-- Target filter on and a soft target held: the minimap stays faded.
		{ key = "reveal", title = "your target's mark: the minimap up without the fix, faded with it",
			proven = "minimaptarget run qad0d (2026-12-05): OFF a secret dot (other) brought it up, ON heard as your target's mark twice, stayed faded",
			run = function(r)
			r:Fields("reveal settings", {
				icons = function() return ns.db.minimapRevealIcons end,
				nodes = function() return ns.db.minimapRevealNodes end,
				dotNames = function() return ns.db.minimapDotNames end,
				dotUnknown = function() return ns.db.minimapDotUnknown end,
				nearbyDots = function() return ns.db.minimapNodesByCursor end,
				canSweep = function() return ns.CanSweepMinimap() end,
				cursorSweep = function() return ns.CanCursorSweepMinimap() end,
				cineMode = function() return ns.IsCineModeOn() end,
			})
			local index, active = FilterIndex(FILTER.Target)
			if not index then return r:Skip("no Target filter in the tracking list (step 1 says why)") end
			r:Keep("targetFilter", active)
			if not active then SetFilter(r, index, true) end
			-- Only the reveals a target's mark can set off stay on: Other icons
			-- (its name heard) and Nearby Dots (a secret dot no name fits).
			-- Run q0c04 had a quest's reveal (The Defias Brotherhood) hold the
			-- minimap up the whole time. Put back by the kit.
			for _, key in ipairs({ "minimapRevealTurnIns", "minimapRevealAreas", "minimapRevealMapPin",
				"minimapQuestGivers", "minimapQuestie", "minimapRevealOnPing", "minimapIndoors",
				"minimapKeepQuest", "minimapKeepOre", "minimapKeepHerbs", "minimapKeepTreasure", "minimapKeepHumanoids",
				"minimapKeepFish", "minimapKeepBeasts", "minimapKeepDemons", "minimapKeepUndead", "minimapKeepDragonkin",
				"minimapKeepElementals", "minimapKeepGiants", "minimapKeepHidden" }) do
				if ns.db[key] then r:Set(key, false) end
			end
			if (ns.db.minimapKeepZones or "") ~= "" then r:Set("minimapKeepZones", "") end
			if not ns.db.minimapRevealIcons then r:Set("minimapRevealIcons", true) end
			-- Forever's only sweep, the cursor one, runs only with ore, herb or
			-- treasure tracking on (run q307c: none on, no sweep in 30 s). The
			-- first of Find Minerals, Herbs, Treasure in the list turned on if
			-- none is; put back by putBack (extra.gatherIndex).
			local gatherIndex, gatherInfo = GatherTracking()
			if not gatherIndex then
				-- (The queue holds this test till you're on such a character,
				-- def.character: here only when run by hand.)
				return r:Verdict(false, "this character has Find Herbs, Find Minerals or Find Treasure (Herbalism, Mining "
					.. "or a dwarf): Forever's sweep never runs without one")
			end
			if ns.IsGatheringTrackingOn and not ns.IsGatheringTrackingOn() then
				r:Keep("gatherIndex", gatherIndex)
				local okSet = pcall(C_Minimap.SetTracking, gatherIndex, true)
				r:Log(("  gathering tracking turned on: %s (index %d): ok=%s"):format(tostring(gatherInfo.name), gatherIndex,
					tostring(okSet)))
			end
			if not r:Verdict(ns.IsGatheringTrackingOn and ns.IsGatheringTrackingOn() == true,
				"ore, herb or treasure tracking on (the sweep needs it)") then
				return
			end
			-- (CineMode on, so the minimap fades and the sweep runs: the kit
			-- turns it off for tests, run q95c4 never faded it. Off again at
			-- the step's end, by the kit.)
			r.cineAllowed = true
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("  CineMode turned ON by the test")
			end
			-- (Your target or your soft target, either: run q95c4 waited for a
			-- soft one only and you were stuck; the mark is the same Target
			-- entry's for both.)
			local function Unit()
				if UnitExists("target") and UnitCanAttack("player", "target") then return "target" end
				if UnitExists("softenemy") then return "softenemy" end
			end
			-- Waits (10 s at most) for the minimap to be faded: after CineMode
			-- came on, and after the OFF watch brought it up.
			local function Faded(label)
				for _ = 1, 100 do
					if (Minimap:GetEffectiveAlpha() or 1) < 0.05 then return true end
					r:Sleep(0.1)
				end
				r:Log(("    %s: the minimap didn't fade in 10 s (alpha %.2f)"):format(label, Minimap:GetEffectiveAlpha() or -1))
				return false
			end
			-- One watch with the same target held, the target rule off (as
			-- before the fix) or on: the minimap's alpha every 0.1 s, its
			-- highest kept, and the names of every sweep that FINISHED (run
			-- q4c0a read only the last one's, once: nil). Ends after two
			-- finished sweeps, the minimap coming up (no sweep runs then), or
			-- 15 s. Mouselook and the mouse buttons counted (the sweep's own
			-- gate, run qaa6b: none ran), each reason a sweep couldn't run
			-- logged once.
			local function Watch(label, off)
				ns.devTargetKindOff = off or nil
				if not Unit() then
					r:WaitFor("Away from ore, herbs and quest givers: target an enemy, put the mouse pointer on empty ground (not on a mob or the minimap), then let go of the mouse and sticks.", {
						check = function() return Unit() end })
				end
				local unit = Unit()
				local guid, name, top, lost = Guid(unit), UnitName(unit), 0, false
				local faded = Faded(label)
				local started = GetTime()
				local _, lastAt, byStart = ns.MinimapSweepLast()
				local doneAt, lastBy, lastWait = lastAt, byStart, nil
				-- (Run qfbc0: no sweep started in 15 s, and why wasn't logged.
				-- The sweep's own wait reason (cursor.NotReady, through
				-- MinimapSweepState) each time it changes; what brings the
				-- minimap up, as it does.)
				r:Log(("    %s: gathering tracking on %s"):format(label,
					tostring(ns.IsGatheringTrackingOn and ns.IsGatheringTrackingOn())))
				local function Waits()
					local state = ns.MinimapSweepState and ns.MinimapSweepState() or ""
					local wait = state:match("waits: (.-)%), reveal held") or state
					if wait ~= lastWait then
						lastWait = wait
						r:Log(("    %s %.1f s: the sweep waits for: %s"):format(label, GetTime() - started, wait))
					end
				end
				local started2, done, ticks, looking, buttons, whys, heard = 0, 0, 0, 0, 0, {}, {}
				for _ = 1, 150 do
					r:Sleep(0.1)
					if Unit() ~= unit or Guid(unit) ~= guid then lost = true break end
					top = math.max(top, Minimap:GetEffectiveAlpha() or 0)
					ticks = ticks + 1
					if IsMouselooking and IsMouselooking() then looking = looking + 1 end
					if IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) then
						buttons = buttons + 1
					end
					Waits()
					local names, at, byNow, why = ns.MinimapSweepLast()
					-- (Up already by the first look, under the same name as before:
					-- still logged once.)
					if byNow ~= lastBy or (byNow and top >= 0.5) then
						lastBy = byNow
						r:Log(("    %s %.1f s: the minimap brought up by %s (alpha %.2f, mouse over it %s)"):format(label,
							GetTime() - started, tostring(byNow), Minimap:GetEffectiveAlpha() or -1,
							tostring(Minimap:IsMouseOver())))
					end
					if at and at ~= lastAt then
						lastAt, started2 = at, started2 + 1
						if why and not whys[why] then whys[why] = true r:Log("    a sweep couldn't run: " .. tostring(why)) end
					end
					-- (A sweep's names are set as it ends: a new at with names.)
					if at and at ~= doneAt and names ~= nil then
						doneAt, done = at, done + 1
						heard[#heard + 1] = names
						r:Log(("    %s sweep %d (%.1f s in) heard: %s"):format(label, done, at - started,
							names ~= "" and names or "nothing"))
					end
					if done >= 2 or top >= 0.5 then break end
				end
				local lastNames, _, by, why = ns.MinimapSweepLast()
				-- (Up before a sweep finished in the watch: the one that ended
				-- just before it may be what brought it up.)
				if done == 0 and lastNames ~= nil then
					heard[#heard + 1] = lastNames
					r:Log(("    %s: the sweep before the watch heard: %s"):format(label,
						lastNames ~= "" and lastNames or "nothing"))
				end
				r:Log(("  %s: %s %s %s, minimap alpha at most %.2f; %d sweep(s) started, %d finished; mouselook %d of %d ticks, "
					.. "a mouse button down %d; last reveal by %s%s")
					:format(label, unit, tostring(name), lost and "LOST" or "held", top, started2, done, looking, ticks, buttons,
					tostring(by), why and (", couldn't sweep: " .. tostring(why)) or ""))
				ns.devTargetKindOff = nil
				-- (What brought it up is your target's: its name (heard by name),
				-- or a name this watch heard as "other" (a secret dot's too).
				-- Run q0c04 counted a quest's reveal as the target's.)
				local list = table.concat(heard, "; ")
				local byTarget = type(by) == "string" and by ~= "" and (by:find(tostring(name), 1, true) ~= nil
					or list:find(by .. " (other)", 1, true) ~= nil)
				return not lost, top, list, done, faded, by, byTarget
			end
			-- Each watch held through, 3 tries; nil if never.
			local function Held(label, off)
				for _ = 1, 3 do
					local held, top, heard, done, faded, by, byTarget = Watch(label, off)
					if held then return { top = top, heard = heard, done = done, faded = faded, by = by, byTarget = byTarget } end
					r:Log("  the target changed or was lost during the watch: watched again")
				end
			end
			-- OFF first: does the mark bring the minimap up without the fix
			-- (the cause)? Then ON: does it stay faded with it?
			local off = Held("rule OFF", true)
			-- (The dot OFF found let go: standing by it, Nearby Dots held the
			-- minimap up past the ON watch's 10 s wait, run q8376.)
			if ns.CursorSweepLetGo then
				ns.CursorSweepLetGo()
				r:Log("  the OFF watch's found dot let go, so the minimap can fade")
			end
			local on = Held("rule ON", false)
			r.cineAllowed = nil
			if not (off and on) then
				return r:Verdict(false, "a target held through both watches (3 tries each)")
			end
			r:Log(("  rule OFF: the mark heard as %s"):format(off.heard:find("(other)", 1, true) and "other (an icon)" or "nothing named other"))
			-- (The proof the OFF dot was your target's mark: ON hears it as
			-- the target's, at a time its secret dot is still "other" in OFF.)
			r:Verdict(on.heard:find("(target)", 1, true) ~= nil, ("rule ON: the mark heard as your target's (%s)")
				:format(on.heard ~= "" and on.heard or "nothing heard"))
			r:Verdict(off.faded and on.faded, ("the minimap faded before each watch (OFF %s, ON %s; else held up by %s)")
				:format(tostring(off.faded), tostring(on.faded), tostring(on.by)))
			r:Verdict(on.done > 0, ("rule ON: a sweep finished (%d)"):format(on.done))
			r:Verdict(off.top >= 0.5 and off.byTarget, ("rule OFF (as before the fix): the minimap came up for your target "
				.. "(alpha at most %.2f, by %s)"):format(off.top, tostring(off.by)))
			r:Verdict(on.top < 0.5, ("rule ON: the minimap stayed faded (alpha at most %.2f)"):format(on.top))
			r:Log(("  sweeps finished: OFF %d, ON %d"):format(off.done, on.done))
		end },
	},
})
