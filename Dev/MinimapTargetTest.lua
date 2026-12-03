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
	files = { "Dev/MinimapTargetTest.lua" },
	cvars = { "minimapTrackingShowAll", "SoftTargetEnemy", "SoftTargetInteract", "SoftTargetFriend",
		"SoftTargetEnemyRange", "SoftTargetEnemyArc", "SoftTargetIconEnemy", "SoftTargetForce" },
	context = function()
		local pad = C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()
		return ("gamepad enabled %s, GetCVar GamePadEnable %s"):format(tostring(pad), tostring(GetCVar("GamePadEnable")))
	end,
	putBack = function(extra)
		local was = extra.targetFilter
		if type(was) ~= "boolean" then return "Target filter: nothing to put back" end
		local index = FilterIndex(FILTER.Target)
		if not index then return "Target filter: not in the list, not put back" end
		local ok = pcall(C_Minimap.SetTracking, index, was)
		local _, active = FilterIndex(FILTER.Target)
		return ("Target filter put back to %s: ok=%s, now %s"):format(tostring(was), tostring(ok), tostring(active))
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
			r:WaitFor("Clear your target (Esc), then face an enemy so its name shows. Don't target it.", {
				check = function() return UnitExists("softenemy") and not UnitExists("target") and "soft only" end })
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
	},
})
