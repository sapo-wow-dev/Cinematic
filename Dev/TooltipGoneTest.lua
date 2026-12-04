-- /cine debug tooltipgone: a player's report (v2.1.39): about a minute after
-- logging in, hovering things (bag items, loot) shows no tooltip at all.
-- Steps:
--   1 watch   hands off, from the /reload to 75 s after it: every 2 s the
--             game's tooltip is filled for an item in your bags (as a bag
--             button does) and read: shown, visible, alpha, effective alpha,
--             scale, where it sits, its parent, and Cinematic's state then
--             (CineMode, the minimap cursor sweep, the UI's alpha)
--             (PASS/FAIL: every fill showed on screen)
--   2 sweep   hands off: CineMode on (the minimap faded), one cursor sweep
--             started now (/cine debug cursorsweep's), read every frame while
--             it runs; after it, the minimap's place and its frames' mouse
--             against before, and a bag item's tooltip filled again
--             (PASS/FAIL: put back as it was, and the tooltip showed)
--   3 hover   the one action: the mouse on an item in your open bags, 10 s:
--             the real hover's tooltip read every second the same way
--             (PASS/FAIL: it showed for the item hovered)
-- Into CinematicDB.tooltipGoneTestLog. Dev copy only.
local _, ns = ...

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end

local loadedAt = GetTime()

-- The first bag slot with an item in it, or nil.
local function AnyBagItem()
	if not (C_Container and C_Container.GetContainerNumSlots) then return nil end
	for bag = 0, 4 do
		local ok, slots = pcall(C_Container.GetContainerNumSlots, bag)
		for slot = 1, ok and type(slots) == "number" and slots or 0 do
			local okId, id = pcall(C_Container.GetContainerItemID, bag, slot)
			if okId and id then return bag, slot, id end
		end
	end
	return nil
end

local function Name(frame)
	if frame == nil then return "nothing" end
	local ok, name = pcall(function()
		return (frame.GetDebugName and frame:GetDebugName()) or (frame.GetName and frame:GetName())
	end)
	return ok and type(name) == "string" and not Secret(name) and name or "a frame with no name"
end

local function Num(v)
	if v == nil then return "nil" end
	if Secret(v) then return "SECRET" end
	return type(v) == "number" and ("%.2f"):format(v) or tostring(v)
end

-- The tooltip and Cinematic's state, one line.
local function State()
	local tip = GameTooltip
	local left, bottom, width, height = tip:GetLeft(), tip:GetBottom(), tip:GetWidth(), tip:GetHeight()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	local onScreen = left and bottom and not Secret(left) and not Secret(bottom)
		and left + (width or 0) > 0 and bottom + (height or 0) > 0 and left < sw and bottom < sh
	local cursorOn, job
	if ns.MinimapSweepBusy then cursorOn, job = ns.MinimapSweepBusy() end
	local line1 = _G.GameTooltipTextLeft1 and _G.GameTooltipTextLeft1:GetText()
	local focus = ns.MouseFocus and ns.MouseFocus()
	return ("shown %s visible %s alpha %s effAlpha %s scale %s at %s,%s size %sx%s onScreen %s lines %s line1 %s "
		.. "owner %s parent %s strata %s | focus %s | cine %s UIParent shown %s alpha %s | sweep %s job %s "
		.. "minimapUnderTest %s minimap alpha %s over %s"):format(
		tostring(ns.Flag(tip:IsShown())), tostring(ns.Flag(tip:IsVisible())), Num(tip:GetAlpha()),
		Num(tip:GetEffectiveAlpha()), Num(tip:GetEffectiveScale()), Num(left), Num(bottom), Num(width), Num(height),
		tostring(onScreen), Num(tip:NumLines()), Secret(line1) and "SECRET" or tostring(line1),
		Name(tip:GetOwner()), Name(tip:GetParent()), tostring(tip:GetFrameStrata()), Name(focus),
		tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ns.Flag(UIParent:IsShown())), Num(UIParent:GetAlpha()),
		tostring(cursorOn), tostring(job), tostring(ns.minimapUnderTest), Num(Minimap:GetEffectiveAlpha()),
		tostring(ns.Flag(Minimap:IsMouseOver())))
end

local function Showing()
	local tip = GameTooltip
	return ns.Flag(tip:IsVisible()) and (tip:GetEffectiveAlpha() or 0) > 0.05 and (tip:NumLines() or 0) > 0
end

-- A bag item's tooltip filled now (as a bag button does) and read: showing?
local function FillOnce(r, label)
	local bag, slot = AnyBagItem()
	if not bag then return nil end
	GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")
	local ok, err = pcall(GameTooltip.SetBagItem, GameTooltip, bag, slot)
	r:Sleep(0.3)
	local good = Showing()
	r:Log(("%s, %.0f s since the /reload: fill %s%s, showing %s | %s"):format(label, GetTime() - loadedAt,
		ok and "ok" or "ERROR ", ok and "" or tostring(err), tostring(good), State()))
	return good
end

-- The minimap's first anchor and how many of it and its children (4 deep,
-- as the sweep mutes them) take the mouse, one line, and the numbers.
local function MinimapMouse()
	local click, motion, seen = 0, 0, {}
	local function Walk(frame, depth)
		if seen[frame] or Secret(frame) then return end
		seen[frame] = true
		local okC, c = pcall(frame.IsMouseClickEnabled, frame)
		local okM, m = pcall(frame.IsMouseMotionEnabled, frame)
		if okC and c == true then click = click + 1 end
		if okM and m == true then motion = motion + 1 end
		if depth < 4 then
			for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
		end
	end
	Walk(Minimap, 0)
	local point, rel, relPoint, x, y = Minimap:GetPoint(1)
	local where = ("%s %s %s %s,%s"):format(tostring(point), Name(rel), tostring(relPoint), Num(x), Num(y))
	return ("anchor %s, mouse click on %d, motion on %d, wheel %s"):format(where, click, motion,
		tostring(Minimap.IsMouseWheelEnabled and Minimap:IsMouseWheelEnabled())), where, click, motion
end

ns.TestKit.Define({
	name = "tooltipgone",
	key = "tooltipGoneTest",
	title = "Tooltips: still showing a minute after login",
	about = "a player's report: a minute after login no tooltip shows (bags, loot)",
	needs = "An item in your bags",
	gamepad = false,
	cineMode = true, -- (step sweep turns it on; put back after)
	putBack = function(extra)
		if extra and extra.cineTurnedOn and ns.IsCineModeOn() then
			pcall(Cinematic_ToggleCineMode)
			return "CineMode off again"
		end
		return ""
	end,
	steps = {
		{ key = "watch", title = "a bag item's tooltip every 2 s, to 75 s after the /reload (hands off)",
			run = function(r)
			local bag, slot, id = AnyBagItem()
			if not bag then return r:Skip("no item in your bags") end
			r:Log(("item %s in bag %d slot %d; %.0f s since the /reload; cursor sweep on %s"):format(tostring(id), bag,
				slot, GetTime() - loadedAt, tostring(ns.CanCursorSweepMinimap and ns.CanCursorSweepMinimap())))
			local bad, fills = 0, 0
			while GetTime() - loadedAt < 75 do
				fills = fills + 1
				local good = FillOnce(r, ("fill %d"):format(fills))
				if not good then bad = bad + 1 end
				if not good and bad == 1 then r:Shot("the first fill that didn't show", { behind = GameTooltip }) end
				GameTooltip:Hide()
				r:Sleep(1.7)
			end
			r:Verdict(bad == 0, ("every fill showed on screen (%d of %d didn't)"):format(bad, fills))
		end },
		{ key = "sweep", title = "one minimap cursor sweep now, then a bag item's tooltip (hands off)",
			run = function(r)
			if not (ns.CanCursorSweepMinimap and ns.CanCursorSweepMinimap()) then
				return r:Skip("this client has no cursor sweep (WoW Forever only)")
			end
			if not AnyBagItem() then return r:Skip("no item in your bags") end
			if not ns.IsCineModeOn() then
				pcall(Cinematic_ToggleCineMode)
				r:Keep("cineTurnedOn", true)
			end
			GameTooltip:Hide()
			-- (Faded: up to 5 s.)
			r:WaitFor("Hands off: the minimap fading", { handsOff = true, seconds = 5,
				check = function() return Minimap:GetEffectiveAlpha() <= 0.01 and "faded" end })
			local beforeLine, beforeWhere, beforeClick, beforeMotion = MinimapMouse()
			r:Log("before: " .. beforeLine .. " | " .. ns.MinimapSweepState())
			ns.CursorSweepTest()
			-- (Read each frame while it goes: up to 10 s for it to start and end.)
			local started, frames, overFrames, tipFrames = false, 0, 0, 0
			local t0 = GetTime()
			while GetTime() - t0 < 10 do
				local on, job = ns.MinimapSweepBusy()
				if on or job then
					started = true
					frames = frames + 1
					if ns.Flag(Minimap:IsMouseOver()) then overFrames = overFrames + 1 end
					if ns.Flag(GameTooltip:IsShown()) then tipFrames = tipFrames + 1 end
					if frames == 1 or frames % 30 == 0 then r:Log(("during, frame %d | %s"):format(frames, State())) end
				elseif started then
					break
				end
				r:Sleep(0)
			end
			r:Log(("the sweep: started %s, %d frames, mouse over the minimap %d, game tooltip up %d; %s"):format(
				tostring(started), frames, overFrames, tipFrames, ns.MinimapSweepState()))
			r:Sleep(0.5) -- (its 0.2 s hover hold and 0.3 s quiet over)
			local afterLine, afterWhere, afterClick, afterMotion = MinimapMouse()
			r:Log("after: " .. afterLine)
			local putBack = afterWhere == beforeWhere and afterClick == beforeClick and afterMotion == beforeMotion
			r:Verdict(started, "a cursor sweep ran (else the log says why not, in the chat lines above)")
			r:Verdict(putBack, "the minimap's place and mouse are as before the sweep")
			r:Verdict(FillOnce(r, "after the sweep") == true, "a bag item's tooltip shows after the sweep")
			GameTooltip:Hide()
		end },
		{ key = "hover", title = "your mouse on a bag item, 10 s", run = function(r)
			pcall(OpenAllBags)
			r:WaitFor("Put your mouse on an item in your bags and leave it there for 10 seconds",
				{ check = function()
					local owner = GameTooltip:GetOwner()
					local focus = ns.MouseFocus and ns.MouseFocus()
					return focus ~= nil and focus ~= WorldFrame and (owner == focus or Name(focus):find("Item"))
						and "on an item"
				end })
			local shown, samples = 0, 0
			for i = 1, 10 do
				samples = samples + 1
				if Showing() then shown = shown + 1 end
				r:Log(("%d s: %.0f s since the /reload | %s"):format(i, GetTime() - loadedAt, State()))
				if i == 3 then r:Shot("the hovered item's tooltip", { behind = GameTooltip }) end
				r:Sleep(1)
			end
			pcall(CloseAllBags)
			r:Verdict(shown == samples, ("the hovered item's tooltip showed every second (%d of %d)"):format(shown, samples))
		end },
	},
})
