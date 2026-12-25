-- /cine debug euiaddonmenu: EllesmereUI's addon buttons menu (its minimap's
-- group button opens it) with the minimap on Mouseover, CineMode on: the
-- minimap must stay up, and the menu in place, while the mouse is on the menu.
-- A player's report (Discord, 2026-12-25): hovering that menu "doesn't allow
-- the minimap to stay visible, so it just disappears and moves the frame".
-- Lead from the code: the menu is an unnamed panel on UIParent (its
-- EUI_Minimap_Flyout.lua EnsureFlyoutPanel), so the mouse on it isn't inside
-- the Minimap (Frames.lua FocusChain), and it's anchored to the group button,
-- a child of the Minimap, so it goes where the faded map is parked.
-- (Run q87bd had only OUR button in the menu: MinimapButton.lua's inDrawer
-- keeps it on the Addon buttons row, so the mouse on it holds the map up. So
-- ours is hidden here and two stand-ins for other addons' buttons are in it.)
--   1 hover  the minimap's rows set to Mouseover for the run; YOU open the
--            menu and rest the mouse on it; 12 s sampled every 0.25 s; then
--            the mouse off it for 8 s, the menu still open; then it's closed
--            and the map fades again
-- Into CinematicDB.euiAddonMenuTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local SAMPLE, SAMPLES = 0.25, 48
local MAP_ROWS = { "minimap", "minimapheader", "minimapzone", "minimaptracking", "minimapcalendar", "minimapclock",
	"minimapdial", "minimapaddons", "minimapcompartment", "minimapcoords", "minimapmail" }
-- (Whatever else could bring the map up or keep it there.)
local OFF = { "alwaysShowMinimap", "minimapKeepOpen", "minimapRevealOnPing", "minimapRevealNodes",
	"minimapRevealTurnIns", "minimapRevealAreas", "minimapRevealIcons", "minimapRevealMapPin", "minimapQuestGivers" }

local settings = { "cineShow", "frameRules", "mouseover", "handleMinimap", "minimapButton" }
for _, key in ipairs(OFF) do settings[#settings + 1] = key end

local function Name(frame)
	if type(frame) ~= "table" then return tostring(frame) end
	local ok, name = pcall(frame.GetDebugName, frame)
	return ok and tostring(name) or "?"
end
local function Chain(frame)
	local out = {}
	while frame and #out < 6 do
		out[#out + 1] = Name(frame)
		if frame:IsForbidden() then break end
		frame = frame:GetParent()
	end
	return #out > 0 and table.concat(out, " < ") or "none"
end
local function Inside(frame, ancestor)
	while frame do
		if frame == ancestor then return true end
		if frame:IsForbidden() then return false end
		frame = frame:GetParent()
	end
	return false
end
local function MapAlpha() return Steps.Num(Minimap:GetEffectiveAlpha()) or 1 end
local function MapEntry()
	for _, entry in ipairs(ns.managed) do
		if entry.frame == Minimap then return entry end
	end
end
-- Two buttons as other addons make them, on the minimap (two: a single one
-- stays out of the menu, its GatherMinimapButtons' solo rule).
local testButtons = {}
local function MakeButtons()
	for i, name in ipairs({ "CineEuiMenuTestButton", "CineEuiMenuTestButtonB" }) do
		local button = testButtons[i] or CreateFrame("Button", name, Minimap)
		testButtons[i] = button
		button:SetSize(31, 31)
		button:SetPoint("CENTER", Minimap, "CENTER", i * 34 - 51, 0)
		if not button.icon then
			button.icon = button:CreateTexture(nil, "ARTWORK")
			button.icon:SetAllPoints()
			button.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
		end
		button:Show()
	end
	if type(rawget(_G, "_EBS_RelayoutAddonButtons")) == "function" then _G._EBS_RelayoutAddonButtons() end
end
local function OnTestButton(focus)
	return Inside(focus, testButtons[1]) or Inside(focus, testButtons[2])
end
-- Our frames that count as under the mouse now, by row.
local function HoveredRows(focus)
	local out = {}
	for _, entry in ipairs(ns.managed) do
		if ns.FrameEntryHovered(entry, focus) then out[#out + 1] = tostring(entry.row) .. "=" .. Name(entry.frame) end
	end
	return #out > 0 and table.concat(out, ", ") or "none"
end
-- Its menu: the parent of the buttons it gathered (made at its first open).
local function Menu()
	local buttons = rawget(_G, "_EBS_CachedAddonButtons")
	for _, button in ipairs(type(buttons) == "table" and buttons or {}) do
		local parent = button:GetParent()
		if parent and parent ~= Minimap and parent:GetParent() ~= Minimap then return parent end
	end
end

ns.TestKit.Define({
	name = "euiaddonmenu",
	key = "euiAddonMenuTest",
	title = "EllesmereUI's addon buttons menu keeps the minimap up",
	about = "the minimap on Mouseover, the mouse on EllesmereUI's addon buttons menu: the map stays up, the menu stays put",
	settings = settings,
	files = { "Frames.lua", "Support/EllesmereUI.lua" },
	cineMode = true,
	gamepad = false,
	addons = { "EllesmereUI", "EllesmereUIMinimap" },
	needs = "WoW Forever, out of a fight",
	putBack = function(extra)
		if extra.euiMenuCine == false and ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
		for _, button in ipairs(testButtons) do button:Hide() end
		ns.UpdateMinimapButton()
		ns.BumpSettings()
		return "CineMode, the minimap rows and the test buttons"
	end,
	steps = {
		{ key = "hover", title = "rest the mouse on the addon buttons menu: the minimap stays up",
			proven = "euiaddonmenu run q0b01: up and in place with the mouse on the menu and off it, gone 1.3 s after it closed", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			r:Set("minimapButton", false)
			ns.UpdateMinimapButton()
			MakeButtons()
			for _, key in ipairs(OFF) do r:Set(key, false) end
			r:Set("handleMinimap", true)
			r:Set("mouseover", true)
			local show, rules = {}, {}
			for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
			for key, value in pairs(ns.db.frameRules or {}) do rules[key] = value end
			for _, key in ipairs(MAP_ROWS) do show[key], rules[key] = false, "" end
			-- (No reveal at all: q8e29 ran beside three quest givers with minimapQuestGivers on.)
			rules[ns.MINIMAP_REVEAL_ROW] = "never"
			r:Set("cineShow", show)
			r:Set("frameRules", rules)
			ns.BumpSettings()
			if not Steps.Cine(r, true, { keep = "euiMenuCine" }) then return end
			local entry
			local till = GetTime() + 15
			r:WaitFor("Waiting for the minimap to be picked up", { handsOff = true, check = function()
				entry = MapEntry()
				return entry ~= nil or GetTime() >= till
			end })
			if not entry then return r:Abort("the minimap isn't a managed frame of ours") end
			local buttons = rawget(_G, "_EBS_CachedAddonButtons")
			r:Log(("EllesmereUI minimap %s, gathered buttons %s, our button's parent %s, gathered by our reading %s"):format(
				tostring(C_AddOns.GetAddOnMetadata("EllesmereUIMinimap", "Version")),
				type(buttons) == "table" and tostring(#buttons) or "no list",
				Name(_G.CinematicMinimapButton and _G.CinematicMinimapButton:GetParent()),
				tostring(ns.MinimapButtonGathered())))
			for _, button in ipairs(testButtons) do
				r:Log(("test button %s: in its list as shown %s, managed by us %s"):format(Name(button),
					tostring(_G._EBS_AddonVisible and _G._EBS_AddonVisible[button]), tostring(ns.IsFaded(button))))
			end
			-- The control: with the mouse away the map goes, so what holds it up below is the menu.
			r:WaitFor("Keep the mouse off the minimap, in the middle of the screen, till the minimap is gone", {
				check = function() return not Inside(ns.MouseFocus(), Minimap) end })
			local gone = r:WaitStable(function() return MapAlpha() < 0.02 end, 1, 20)
			r:Verdict(gone, ("control: the mouse away, no menu: the minimap is gone (alpha %.2f)"):format(MapAlpha()))
			if not gone then
				return r:Abort("something else keeps the minimap up here, the mouse on " .. Chain(ns.MouseFocus())
					.. ": rest of the step would prove nothing")
			end
			local said = GetTime()
			r:WaitFor("Point at the minimap, click EllesmereUI's addon buttons icon at its edge, then rest the mouse on a red "
				.. "question mark in the menu that opens. Keep it still there.", { check = function()
				local menu, focus = Menu(), ns.MouseFocus()
				if menu and ns.Flag(menu:IsVisible()) and OnTestButton(focus) then return true end
				if GetTime() - said >= 10 then
					said = GetTime()
					r:Log(("waiting: menu %s shown %s, the mouse is on %s, map alpha %s"):format(Name(menu),
						tostring(menu and ns.Flag(menu:IsShown())), Chain(focus), Steps.Show(Minimap:GetEffectiveAlpha())))
				end
				return false
			end })
			local menu = Menu()
			if not menu then return r:Abort("the menu was never found") end
			local left0, bottom0 = Steps.Num(menu:GetLeft()), Steps.Num(menu:GetBottom())
			local on, notHovered, low, moved, shot = 0, 0, 1, 0, false
			local started, rowsWas = GetTime(), nil
			for i = 1, SAMPLES do
				local focus = ns.MouseFocus()
				local onMenu = Inside(focus, menu)
				local shown = ns.Flag(menu:IsVisible())
				local hovered = ns.FrameEntryHovered(entry, focus) and true or false
				local alpha = Steps.Num(Minimap:GetEffectiveAlpha())
				local left, bottom = Steps.Num(menu:GetLeft()), Steps.Num(menu:GetBottom())
				local x, y = ns.CursorPosition()
				if shown and left and left0 and bottom and bottom0 then
					moved = math.max(moved, math.abs(left - left0), math.abs(bottom - bottom0))
				end
				if onMenu then
					on = on + 1
					if not hovered then notHovered = notHovered + 1 end
				end
				-- (The fade in takes about a second.)
				if shown and alpha and GetTime() - started > 1.5 then low = math.min(low, alpha) end
				r:Log(("t %.2f mouse %s,%s on the menu %s (%s) | map hovered %s alpha %s shrunk %s | menu shown %s at %s,%s"):format(
					GetTime() - started, Steps.Show(x), Steps.Show(y), tostring(onMenu), Chain(focus), tostring(hovered),
					Steps.Show(alpha), tostring(entry.shrunk or entry.parkedFullSize or false), tostring(shown),
					Steps.Show(left), Steps.Show(bottom)))
				local rows = HoveredRows(focus)
				if rows ~= rowsWas then
					rowsWas = rows
					r:Log("  our rows under the mouse now: " .. rows)
				end
				if not shot and (moved > 2 or i == SAMPLES) then
					shot = true
					r:Shot("the menu open, the map and where the menu is")
				end
				r:Sleep(SAMPLE)
			end
			r:Verdict(on > 0, ("the mouse was on the menu for %d of %d samples"):format(on, SAMPLES))
			r:Verdict(notHovered == 0, ("with the mouse on the menu, %d samples didn't count as on the minimap"):format(notHovered))
			r:Verdict(low > 0.95, ("the minimap stayed up while the menu was open (lowest alpha %.2f)"):format(low))
			r:Verdict(moved <= 2, ("the menu stayed in place (moved %.0f)"):format(moved))
			-- The mouse off it, the menu still open: up all the same (longer than
			-- the hold, 3 s, and the fade). Then closed: the map goes again.
			r:WaitFor("Now move the mouse off the menu and the minimap, to the middle of the screen. Don't click.", {
				check = function()
					local focus = ns.MouseFocus()
					return not Inside(focus, menu) and not Inside(focus, Minimap)
				end })
			if not ns.Flag(menu:IsVisible()) then return r:Fail("the menu closed before the mouse was off it") end
			local lowOff, movedOff, back = 1, 0, 0
			for _ = 1, 32 do
				local focus = ns.MouseFocus()
				if Inside(focus, menu) or Inside(focus, Minimap) then back = back + 1 end
				lowOff = math.min(lowOff, Steps.Num(Minimap:GetEffectiveAlpha()) or 0)
				movedOff = math.max(movedOff, math.abs((Steps.Num(menu:GetLeft()) or 0) - (left0 or 0)))
				r:Sleep(SAMPLE)
			end
			r:Shot("the mouse off the open menu, 8 s on")
			r:Verdict(ns.Flag(menu:IsVisible()) and back == 0, ("8 s with the menu open and the mouse off it (%d samples back on it)"):format(back))
			r:Verdict(lowOff > 0.95, ("the minimap stayed up with the menu open (lowest alpha %.2f)"):format(lowOff))
			r:Verdict(movedOff <= 2, ("the menu stayed in place with the mouse off it (moved %.0f)"):format(movedOff))
			menu:Hide()
			local closedAt, wentAt, mouseWas = GetTime(), nil, nil
			while GetTime() - closedAt < 15 and not wentAt do
				local focus = ns.MouseFocus()
				local line = ("mouse on %s, our rows under it %s"):format(Chain(focus), HoveredRows(focus))
				if line ~= mouseWas then
					mouseWas = line
					r:Log(("closed %.1f s: %s, map alpha %.2f"):format(GetTime() - closedAt, line, MapAlpha()))
				end
				if MapAlpha() < 0.02 then wentAt = GetTime() - closedAt end
				r:Sleep(SAMPLE)
			end
			r:Verdict(wentAt ~= nil, ("the menu closed: the minimap fades again (%s)"):format(
				wentAt and ("gone %.1f s after"):format(wentAt) or "still up after 15 s"))
		end },
	},
})
