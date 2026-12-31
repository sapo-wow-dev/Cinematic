-- /cine debug euiaurahover: EllesmereUI's player aura bars (off by default: turned on
-- for the run) in CineMode. Two bugs seen in run qcfad (2026-12-31):
--   1 hover  the bar hidden, YOU rest the mouse on a marked spot over it: the bar comes
--            up, and by the mouse (B333, a player's report: "hovering them while in
--            Cinemode, doesn't show them, just the tooltip"). Buff running out and the
--            new buff's peek are off for it: one of them brought the bar up in qcfad,
--            a PASS with "hovered false".
--   2 copy   the mouse away from the buffs, else hands off: Just the new one with Close the gaps, for a buff you have. With
--            EllesmereUI's bar up, no copy of ours over it (B334); then its bars off, the
--            game's row back: the copy is drawn there as before.
-- Into CinematicDB.euiAuraHoverTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local BAR = "EllesmereUIPlayerAuraBars_Buffs"
local mark, barsNoted

local function Name(frame)
	if type(frame) ~= "table" then return tostring(frame) end
	local ok, name = pcall(frame.GetDebugName, frame)
	return ok and tostring(name) or "?"
end
local function Module()
	local eui = rawget(_G, "EllesmereUI")
	local all = type(eui) == "table" and eui._ModuleNS
	return type(all) == "table" and all.EllesmereUIUnitFrames or nil
end
local function Entry(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return entry end
	end
end
local function Alpha(frame) return Steps.Num(frame:GetEffectiveAlpha()) or -1 end
local function Up(frame) return Alpha(frame) > 0.9 end
local function Down(frame) return Alpha(frame) >= 0 and Alpha(frame) < 0.05 end
local function Wait(r, seconds, fn, ...)
	local stop = GetTime() + seconds
	while GetTime() < stop do
		if fn(...) then return true end
		r:Sleep(0.1)
	end
	return fn(...)
end

-- EllesmereUI's buff bar on, its row kept up by nothing but the mouse or a new buff, CineMode on, the bar gone.
local function Ready(r, peek)
	if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
	local module = Module()
	if not (module and module.PAB_Enabled and module.PAB_SetEnabled) then
		return r:Abort("EllesmereUI's aura bars can't be reached (its Unit Frames part is off?)")
	end
	r:Log(("EllesmereUI %s, its aura bars on: %s"):format(tostring(C_AddOns.GetAddOnMetadata("EllesmereUI", "Version")),
		tostring(module.PAB_Enabled())))
	-- (As before the run: the first step's reading, not one a step here changed.)
	if module.PAB_Enabled() then
		if not barsNoted then r:Keep("euiAuraBars", "on") end
	else
		if not barsNoted then r:Keep("euiAuraBars", "off") end
		module.PAB_SetEnabled(true)
	end
	barsNoted = true
	local bar, entry
	local till = GetTime() + 20
	r:WaitFor("Waiting for EllesmereUI's buff bar", { handsOff = true, check = function()
		bar = rawget(_G, BAR)
		entry = bar and Entry(bar)
		return entry ~= nil or GetTime() >= till
	end })
	if not bar then return r:Abort("EllesmereUI made no " .. BAR .. " (Use Blizzard Buffs on?)") end
	if not entry then return r:Fail(BAR .. " isn't faded by us at all") end
	local show, rules = {}, {}
	for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
	for key, value in pairs(ns.db.frameRules or {}) do rules[key] = value end
	show.buffs, rules.buffs = false, ""
	for _, key in ipairs({ "handleFrames", "handleAddonFrames", "handleBuffs", "buffPeekOnlyNew", "buffPeekCollapse" }) do
		r:Set(key, true)
	end
	for _, key in ipairs({ "mouseover", "buffEnding", "debuffPeek", "buffPeekAfterCombat" }) do r:Set(key, false) end
	r:Set("buffPeek", peek)
	r:Set("cineShow", show)
	r:Set("frameRules", rules)
	ns.BumpSettings()
	if not Steps.Cine(r, true, { keep = "euiAuraCine" }) then return end
	if not Wait(r, 12, Down, bar) then
		r:Log(("still up: alpha %.2f"):format(Alpha(bar)))
		return r:Abort("the bar is kept up by something else: nothing to judge")
	end
	r:Log("the bar is gone (the control)")
	return bar, entry, module
end

-- Our copies of the game's buffs drawn now? And a line on them.
local function Copies()
	local holder, count = ns.buffMirrorHolder, 0
	if not (holder and holder:IsVisible()) then return false, "holder not shown" end
	for _, copy in ipairs(ns.buffMirrors) do if copy:IsShown() then count = count + 1 end end
	return count > 0 and Alpha(holder) > 0.05, ("%d copies, holder alpha %.2f"):format(count, Alpha(holder))
end
-- A buff of yours with a picture that can be read.
local function Picture()
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then return end
		local icon = Steps.Num(aura.icon)
		if icon then return icon end
	end
end

ns.TestKit.Define({
	name = "euiaurahover",
	key = "euiAuraHoverTest",
	title = "EllesmereUI's buff bar comes up under the mouse",
	about = "its buff bar hidden in CineMode comes up under the mouse, with no second copy of a buff over it",
	settings = { "cineShow", "frameRules", "mouseover", "handleFrames", "handleAddonFrames", "handleBuffs", "buffEnding",
		"buffPeek", "debuffPeek", "buffPeekOnlyNew", "buffPeekCollapse", "buffPeekAfterCombat" },
	files = { "Frames.lua", "UI/FightBuffs.lua", "Support/EllesmereUI.lua" },
	cineMode = true,
	gamepad = false,
	addons = { "EllesmereUI", "EllesmereUIUnitFrames" },
	needs = "WoW Forever, out of a fight, with at least one buff on you",
	putBack = function(extra)
		if mark then mark:Hide() end
		barsNoted = nil
		if extra.euiAuraCine == false and ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
		local module = Module()
		if module and module.PAB_SetEnabled and not InCombatLockdown() then
			if extra.euiAuraBars == "off" then module.PAB_SetEnabled(false) end
			if extra.euiAuraBars == "on" and not module.PAB_Enabled() then module.PAB_SetEnabled(true) end
		end
		ns.BumpSettings()
		return "CineMode and EllesmereUI's aura bars as they were"
	end,
	steps = {
		{ key = "hover", title = "the mouse on EllesmereUI's hidden buff bar brings it up",
			proven = "euiaurahover run 2 (qda5f): gone, then up under the mouse, hovered true, shot 114403", run = function(r)
			local bar, entry = Ready(r, false)
			if not bar then return end
			local works = false
			for _, group in ipairs(ns.GetHoverGroups()) do
				for _, member in ipairs(group.members or {}) do
					if member == "buffs" and not group.off then works = true end
				end
			end
			if not works then return r:Abort("no Hover Group holds the buffs row: the mouse isn't meant to bring it up") end
			r:Set("mouseover", true)
			ns.BumpSettings()
			-- (Where its first icons are: its top right corner, shot 113304.)
			mark = mark or CreateFrame("Frame", nil, UIParent)
			if not mark.fill then
				mark.fill = mark:CreateTexture(nil, "BACKGROUND")
				mark.fill:SetAllPoints()
				mark.fill:SetColorTexture(0.2, 0.6, 1, 0.45)
			end
			mark:ClearAllPoints()
			mark:SetPoint("TOPRIGHT", bar, "TOPRIGHT")
			mark:SetSize(70, 30)
			mark:Show()
			local since
			r:WaitFor("Rest the mouse on the blue box (top right) and leave it there.", { check = function()
				if not ns.Flag(mark:IsMouseOver()) then since = nil return false end
				since = since or GetTime()
				return GetTime() - since >= 0.6
			end })
			mark:Hide()
			r:Prompt("Hands off: leave the mouse there.", nil, 12, nil, true)
			local up = Wait(r, 5, Up, bar)
			local focus = ns.MouseFocus()
			local hovered = ns.FrameEntryHovered(entry, focus) and true or false
			r:Log(("alpha %.2f, hovered %s, kind %s, the mouse on the bar %s, focus %s"):format(Alpha(bar), tostring(hovered),
				tostring(ns.HoverProbeKind(entry)), tostring(ns.Flag(bar:IsMouseOver())), Name(focus)))
			if not ns.Flag(bar:IsMouseOver()) then return r:Abort("the mouse left the bar: nothing to judge") end
			r:Verdict(up and hovered, "the mouse on EllesmereUI's hidden buff bar brings it up")
			r:Shot("the mouse on EllesmereUI's buff bar", { behind = bar })
		end },
		{ key = "copy", title = "no second copy of a buff over EllesmereUI's bar",
			proven = "euiaurahover run 3 (q5455): no copy over its bar, one on the game's own row, shots 115115 and 115123", run = function(r)
			local bar, _, module = Ready(r, true)
			if not bar then return end
			-- (A new buff brings its row up through its Hover Group: none while the mouse setting is off, run qda5f.)
			local function Away()
				return not ns.Flag(bar:IsMouseOver(60, -60, -60, 60)) and not ns.Flag(_G.BuffFrame:IsMouseOver(60, -60, -60, 60))
			end
			-- (Asked only when it's there: a wait whose check is true already waits for it to change, 39 s in run q5455.)
			if not Away() then
				r:WaitFor("Move the mouse away from the top right corner, to the middle of the screen.", { check = Away })
			end
			r:Set("mouseover", true)
			ns.BumpSettings()
			r:Sleep(1)
			if not Wait(r, 8, Down, bar) then return r:Abort("the bar is up before the new buff: nothing to judge") end
			local icon = Picture()
			if not icon then return r:Abort("no buff on you with a picture we can read") end
			ns.StartBuffPeek(6, { icon })
			local up = Wait(r, 4, Up, bar)
			local drawn, line = Copies()
			r:Log(("a new buff with its bar on: bar alpha %.2f, the game's row hidden %s, %s"):format(Alpha(bar),
				tostring(ns.BuffRowHidden()), line))
			if not up then return r:Abort("the new buff never brought its bar up: nothing to judge") end
			r:Verdict(not drawn, "no copy of ours over EllesmereUI's bar")
			r:Shot("a new buff with EllesmereUI's bar", { behind = bar })
			-- (Its bars off: the game's row again, where the copy belongs.)
			local row = _G.BuffFrame
			if not Wait(r, 14, Down, bar) then return r:Abort("its bar never went after the new buff") end
			if InCombatLockdown() then return r:Abort("a fight began") end
			module.PAB_SetEnabled(false)
			r:Sleep(1)
			if ns.BuffRowHidden() then return r:Abort("the game's buffs didn't come back with its bars off") end
			ns.StartBuffPeek(6, { icon })
			local rowUp = Wait(r, 4, Up, row)
			drawn, line = Copies()
			r:Log(("a new buff with the game's row: row alpha %.2f, %s"):format(Alpha(row), line))
			r:Verdict(rowUp and drawn, "with the game's own buffs the copy is drawn as before")
			r:Shot("a new buff with the game's row", { behind = row })
		end },
	},
})
