-- /cine debug reloadcover: is the secure Reload laid over each popup that
-- reloads, on its button, with no error? (Forever: QoL/Reload.lua's cover.
-- It was anchored to the popup's button, which Forever refuses: "Cannot
-- anchor protected frames to regions", 2026-11-20.) A kit test
-- (Dev/TestKit.lua), hands off, no clicks:
--   1 open    our settings open (as when you press Reset addon); a client
--             that reloads from addon code makes no cover: every step SKIPs
--   2-5       one popup each (Reset addon, Reset all, the language reload,
--             "Reload now?"): shown, checked a second later (after it
--             settles: the Reset one widens), shot, and closed with nothing
--             run. PASS when the cover is up on that popup, within 1 px of
--             its reload button, and hides with it; FAIL on any new
--             Reload.lua error in the log.
-- A fight waits for its end. Into CinematicDB.reloadCoverLog. Dev copy only.
local _, ns = ...

local POPUPS = {
	{ which = "CINEMATIC_ADDON_RESET", show = function() ns.ShowResetPopup() end },
	{ which = "CINEMATIC_ADDON_RESET_ALL" },
	{ which = "CINEMATIC_LANGUAGE_RELOAD" },
	{ which = "CINEMATIC_RELOAD_NOW", show = function() ns.ReloadOrAsk("Reload cover test: nothing is clicked.") end },
}

local logFrom -- (the main log's length: new lines after it are this run's)

-- Screen rect in UIParent's units.
local function Rect(frame)
	local ok, l, b, w, h, s = pcall(function()
		return frame:GetLeft(), frame:GetBottom(), frame:GetWidth(), frame:GetHeight(),
			frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	end)
	if not (ok and l and b and w and h) then return nil end
	return l * s, b * s, w * s, h * s
end
local function RectText(l, b, w, h)
	if not l then return "unreadable" end
	return ("%.1f,%.1f %.1fx%.1f"):format(l, b, w, h)
end

local function FindPopup(which)
	if StaticPopup_FindVisible then return StaticPopup_FindVisible(which) end
	for i = 1, (_G.STATICPOPUP_NUMDIALOGS or 4) do
		local dialog = _G["StaticPopup" .. i]
		if dialog and dialog:IsShown() and dialog.which == which then return dialog end
	end
end
local function PopupButton(dialog, index)
	return dialog["button" .. index] or (dialog.GetButton and dialog:GetButton(index))
		or (dialog.ButtonContainer and dialog.ButtonContainer["Button" .. index])
end

-- New log lines since the last look that name Reload.lua or the cover.
local function NewErrors()
	local log, found = ns.db and ns.db.log, {}
	if not log then return found end
	for i = (logFrom or #log) + 1, #log do
		local line = log[i]
		if type(line) == "string" and (line:find("Reload%.lua") or line:find("CinematicReloadCover")) then
			found[#found + 1] = line:sub(1, 300)
		end
	end
	logFrom = #log
	return found
end

-- Out of a fight first (the cover is made and moved out of fights only).
local function Calm(r)
	if InCombatLockdown() then
		r:WaitFor("Hands off: waiting for the fight to end, the test goes on after it.", { handsOff = true,
			check = function() return not InCombatLockdown() end })
	end
end

local function Popup(r, pos)
	if not ns.reloadBlocked then return r:Skip("this client reloads from addon code: no cover is made") end
	Calm(r)
	if not logFrom then NewErrors() end -- (a run of this step alone: errors from now)
	local entry = POPUPS[pos]
	-- (Shown first: some are made only as they're shown, the "Reload now?" one.)
	-- (ns.ShowPopup, as ours are: the game's own from here, with the gamepad UI
	-- on, left the game's bindings blamed on us; known.lua gamepad-popup-from-test-code.)
	if entry.show then entry.show() elseif StaticPopupDialogs[entry.which] then ns.ShowPopup(entry.which) end
	local info = StaticPopupDialogs[entry.which]
	if not info then return r:Fail(("popup %d %s: not made"):format(pos, entry.which)) end
	r:Log(("popup %d %s (button %s reloads)"):format(pos, entry.which, tostring(info.cineReload)))
	r:Sleep(1)
	local problems = {}
	local dialog = FindPopup(entry.which)
	local cover = ns.ReloadCover and ns.ReloadCover()
	local target = dialog and info.cineReload and PopupButton(dialog, info.cineReload)
	local tl, tb, tw, th, cl, cb, cw, ch
	if target then tl, tb, tw, th = Rect(target) end
	if cover then cl, cb, cw, ch = Rect(cover) end
	r:Log(("popup %s, button %s at %s"):format(dialog and "up" or "NOT up", target and "found" or "NOT found",
		RectText(tl, tb, tw, th)))
	r:Log(("cover %s, shown %s, protected %s, for %s, at %s, strata %s level %s (popup level %s)"):format(
		cover and "made" or "NOT made", tostring(cover and cover:IsShown()),
		tostring(cover and cover:IsProtected()), tostring(cover and cover.which), RectText(cl, cb, cw, ch),
		tostring(cover and cover:GetFrameStrata()), tostring(cover and cover:GetFrameLevel()),
		tostring(dialog and dialog:GetFrameLevel())))
	if not dialog then problems[#problems + 1] = "popup not up" end
	if not (cover and cover:IsShown()) then problems[#problems + 1] = "no cover shown" end
	if cover and cover.which ~= entry.which then problems[#problems + 1] = "cover on another popup" end
	if not (tl and cl) then
		problems[#problems + 1] = "places unreadable"
	elseif math.abs(tl - cl) > 1 or math.abs(tb - cb) > 1 or math.abs(tw - cw) > 1 or math.abs(th - ch) > 1 then
		problems[#problems + 1] = "cover not on the button"
	end
	r:Shot(entry.which, { behind = dialog })
	-- Closed with nothing run (Hide, not a button): the cover should go too.
	if dialog then dialog:Hide() end
	r:Sleep(0.6)
	if cover and cover:IsShown() then problems[#problems + 1] = "cover still up after the popup closed" end
	for _, line in ipairs(NewErrors()) do problems[#problems + 1] = "error: " .. line end
	r:Verdict(#problems == 0, ("%s: %s"):format(entry.which, #problems == 0 and "the cover on its button, gone with it"
		or table.concat(problems, "; ")))
end

local steps = {
	{ key = "open", title = "our settings open under the popups", handsOff = true, run = function(r)
		NewErrors()
		r:Log(("reloadBlocked %s, UI scale %.3f"):format(tostring(ns.reloadBlocked), UIParent:GetEffectiveScale()))
		if not ns.reloadBlocked then return r:Skip("this client reloads from addon code: no cover is made, nothing to check") end
		Calm(r)
		-- (As when you press Reset addon: our settings open under the popups.)
		if ns.OpenOptions then pcall(ns.OpenOptions) end
		r:Sleep(1)
		r:Pass("settings opened")
	end },
	{ key = "reset", title = "the Reset addon popup", handsOff = true, run = function(r) Popup(r, 1) end },
	{ key = "reset-all", title = "the Reset all popup", handsOff = true, run = function(r) Popup(r, 2) end },
	{ key = "language", title = "the language reload popup", handsOff = true, run = function(r) Popup(r, 3) end },
	{ key = "reload-now", title = "the Reload now? popup", handsOff = true, run = function(r) Popup(r, 4) end },
}

ns.TestKit.Define({
	name = "reloadcover",
	key = "reloadCover",
	title = "Reload cover",
	about = "the secure Reload laid over each popup that reloads, on its button, gone with it, no error",
	needs = "Out of a fight",
	files = { "QoL/Reload.lua" },
	setup = function() logFrom = nil end,
	steps = steps,
})
