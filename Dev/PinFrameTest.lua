-- /cine debug pinframe: the pin key (Frames.lua ns.PinFrameUnderMouse, CINEMATIC_PINFRAME) in game.
-- Stand still out of a fight, UI up. One thing for you: in the last step put the mouse on the minimap and
-- press F9 (the last step). The first two steps stand in for the mouse (ns.MouseFocus) and run by themselves.
--   1 minimap  CineMode ON, the minimap hidden by its key, then pinned: it comes up, the clock goes
--              with it (a shot with the ripple), pressed again it is let go
--   2 bar      action bar 1 hidden by its key, then pinned: it and its art come up, let go again
--   3 groupkey a Hover Group's own key on its Mouseover card (F10 bound by this test, put back)
--   4 tipkey   Keybinds > Frames as built (shot); an old tooltip key moves to the one (a free key, put back)
--   5 fold     an old key group copy folds into its Hover Group's key (a sandbox; a free key bound by this test, put back)
--   6 reach   the gaps (quest tracker, chat), a custom frame under the real cursor, and the camera wheel
--   7 key     the real key (F9 bound by this test): your mouse on the minimap, one press
--   8 ctrlclick, 10-12 midclick button4 button5: probes of a click through a game binding (it never fires over a frame)
--   9 clickpin  the built click pin: the Keybinds row reads it, one real Ctrl+Left click on the minimap
-- Into CinematicDB.pinFrameTestLog. Dev copy only.
local _, ns = ...

local function EntryOf(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame then return entry end
	end
end
local function EntryByGroup(group)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.group == group then return entry end
	end
end

-- Waits (up to seconds) till test() holds; true if it did.
local function Until(r, seconds, test)
	local untilAt = GetTime() + seconds
	while GetTime() < untilAt do
		if test() then return true end
		r:Sleep(0.25)
	end
	return test()
end

-- A ripple is up with a ring playing (a shot of it needs it slowed: ns.pinRippleSlow, times).
-- Logs each by name, place, which way (pinned/let go) and how many of its 3 rings play.
local function RippleOn(r)
	local list = ns.PinRippleFrames and ns.PinRippleFrames() or {}
	local names = {}
	for _, f in ipairs(list) do
		local playing = 0
		for _, ring in ipairs(f.rings or {}) do
			if ring.group:IsPlaying() then playing = playing + 1 end
		end
		if f:IsShown() and playing > 0 then
			local left, bottom, w, h = f:GetRect()
			names[#names + 1] = ("%s %dx%d at %d,%d %s, start %.2fs, %d ring(s)"):format(tostring(f.label), w or 0, h or 0,
				left or 0, bottom or 0, f.release and "let go" or "pinned", f.startDelay or 0, playing)
		end
	end
	if r then r:Log(#names .. " ripple(s) playing: " .. table.concat(names, "; ")) end
	return #names > 0
end

local realFocus
local function Stand(frame)
	if not realFocus then realFocus = ns.MouseFocus end
	ns.MouseFocus = function() return frame end
end
local function Unstand()
	if realFocus then ns.MouseFocus = realFocus realFocus = nil end
end

local function Clear()
	if not ns.db or not ns.db.frameForce then return end
	for key in pairs(ns.db.frameForce) do ns.db.frameForce[key] = nil end
	if ns.db.frameForceAt then wipe(ns.db.frameForceAt) end
	if ns.RefreshFrameForce then ns.RefreshFrameForce() end
end

local function CineOn(r)
	r.cineAllowed = true
	if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		r:Log("CineMode turned ON by the test")
	end
end
local function CineOff(r)
	if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
	r.cineAllowed = nil
end

-- One mouse button as the pin key over the minimap: bound as an override from Lua, one real press, did the key run?
-- (Asked 2026-12-23 after Ctrl+Left click ran it 0 times: do the middle button, 4 and 5 reach a binding over a frame?)
local function ButtonRun(binding, label)
	return function(r)
		if not (ns.PinFrameUnderMouse and Minimap and Cinematic_PinFrame) then r:Skip("the pin key isn't in this copy") return end
		if InCombatLockdown() then r:Skip("in a fight: bindings can't be set") return end
		CineOn(r)
		Clear()
		ns.db.frameForce.minimap = "hide"
		ns.RefreshFrameForce()
		local owner = ns.pinFrameTestKeys or CreateFrame("Frame")
		ns.pinFrameTestKeys = owner
		SetOverrideBinding(owner, true, binding, "CINEMATIC_PINFRAME")
		r:Verdict(GetBindingAction(binding, true) == "CINEMATIC_PINFRAME", "override binding " .. binding .. " reads '" .. tostring(GetBindingAction(binding, true)) .. "'")
		local seen = { pins = 0, down = 0 }
		ns.pinBtnSeen = seen
		if not ns.pinCtrlPinHooked then
			ns.pinCtrlPinHooked = true
			hooksecurefunc("Cinematic_PinFrame", function() if ns.pinCtrlSeen then ns.pinCtrlSeen.pins = ns.pinCtrlSeen.pins + 1 end end)
		end
		ns.pinCtrlSeen = seen
		local watch = CreateFrame("Frame")
		watch:RegisterEvent("GLOBAL_MOUSE_DOWN")
		watch:SetScript("OnEvent", function(_, _, button)
			seen.down = seen.down + 1
			seen.button = button
			local f = GetMouseFoci and GetMouseFoci()[1]
			seen.focus = f and (f.GetName and f:GetName() or tostring(f)) or "nothing"
		end)
		r:WaitFor("Put the mouse on the minimap map and press " .. label .. " once",
			{ seconds = 120, check = function() return ns.db.frameForce.minimap == "show" or (seen.button ~= nil and seen.button ~= "LeftButton") end })
		r:Sleep(1)
		watch:UnregisterAllEvents()
		ns.pinCtrlSeen = nil
		r:Log(("after the press: mouse down %d (%s) on %s, Cinematic_PinFrame ran %d times, minimap force '%s'")
			:format(seen.down, tostring(seen.button), tostring(seen.focus), seen.pins, tostring(ns.db.frameForce.minimap)))
		r:Verdict(seen.pins > 0 and ns.db.frameForce.minimap == "show", label .. " fired the pin key over the minimap")
		ClearOverrideBindings(owner)
		Clear()
		CineOff(r)
	end
end

ns.TestKit.Define({
	name = "pinframe",
	key = "pinFrameTest",
	title = "Pin the frame under the mouse",
	about = "the key that keeps the frame under the mouse and its group up: the minimap and its clock, action bar 1 and its art, and the real key",
	needs = "Stand still out of a fight with the UI up; one thing at the end: your mouse on the minimap and a key press",
	gamepad = false,
	files = { "Frames.lua", "Bindings.xml" },
	settings = { "frameKeysReset" },
	putBack = function()
		ns.pinOver = nil
		if ns.pinReachUndo then ns.pinReachUndo() end
		if ns.pinWheelUndo then ns.pinWheelUndo() end
		if ns.pinFoldUndo then ns.pinFoldUndo() end
		if ns.pinTipUndo then ns.pinTipUndo() end
		ns.pinRippleSlow = nil
		if ns.pinClickWas then ns.SetPinClick(ns.pinClickWas[1] or false, ns.pinClickWas[2]) ns.pinClickWas = nil end
		Unstand()
		if ns.pinFrameTestKeys then ClearOverrideBindings(ns.pinFrameTestKeys) end
		Clear()
	end,
	steps = {
		{ key = "minimap", title = "the minimap and its clock kept up, then let go", run = function(r)
			if not (ns.PinFrameUnderMouse and Minimap) then r:Skip("the pin key isn't in this copy") return end
			local map, clock = EntryOf(Minimap), EntryByGroup("minimapclock")
			if not map then r:Skip("the minimap isn't a managed frame here (its page off?)") return end
			CineOn(r)
			Clear()
			ns.pinRippleSlow = 5
			ns.db.frameForce.minimap = "hide"
			ns.RefreshFrameForce()
			r:Verdict(Until(r, 8, function() return (map.alpha or 1) < 0.1 end),
				("the minimap hidden by its key first (alpha %.2f)"):format(map.alpha or -1))
			Stand(Minimap)
			ns.PinFrameUnderMouse()
			r:Verdict(ns.db.frameForce.minimap == "show", "pressed: the minimap's key reads shown")
			r:Verdict(RippleOn(r), "the ripple frame is up and playing")
			r:Sleep(0.5)
			r:Shot("rings round the minimap, pinned (slowed 5x, 0.5 s in)")
			r:Verdict(Until(r, 6, function() return (map.alpha or 0) > 0.9 end),
				("the minimap came up (alpha %.2f)"):format(map.alpha or -1))
			if clock then
				r:Verdict(Until(r, 6, function() return (clock.alpha or 0) > 0.9 end),
					("its clock came up with it (alpha %.2f)"):format(clock.alpha or -1))
			else
				r:Log("no clock frame is managed here (skipped the clock check)")
			end
			r:Sleep(1)
			r:Verdict(Until(r, 8, function() return not RippleOn() end), "the pin rings finished and are gone")
			r:Shot("the minimap kept up, the rings gone")
			ns.PinFrameUnderMouse()
			r:Verdict(ns.db.frameForce.minimap == nil, "pressed again: let go")
			r:Verdict(RippleOn(r), "the let-go rings are up and playing")
			r:Sleep(0.5)
			r:Shot("rings round the minimap, let go (silver-blue, inward; slowed 5x)")
			Unstand()
			Clear()
			ns.pinRippleSlow = nil
			CineOff(r)
		end },
		{ key = "bar", title = "action bar 1 and its art kept up, then let go", run = function(r)
			if not ns.PinFrameUnderMouse then r:Skip("the pin key isn't in this copy") return end
			local bar = EntryOf(_G.MainActionBar) or EntryOf(_G.MainMenuBar)
			local art = EntryByGroup("barart")
			if not bar then r:Skip("action bar 1 isn't a managed frame here") return end
			CineOn(r)
			Clear()
			ns.pinRippleSlow = 5
			ns.db.frameForce.mainbar = "hide"
			ns.RefreshFrameForce()
			r:Verdict(Until(r, 8, function() return (bar.alpha or 1) < 0.1 end),
				("action bar 1 hidden by its key first (alpha %.2f)"):format(bar.alpha or -1))
			Stand(bar.frame)
			-- (On YOUR groups: what a press keeps up is the Mouseover group the mouse on bar 1 shows,
			-- and nothing a key group holds beyond it.)
			local pick = ns.PinPick(bar.frame)
			local hover
			for _, group in ipairs(ns.PageOn("mouseover") and ns.GetHoverGroups() or {}) do
				for _, member in ipairs(group.members or {}) do
					if member == "mainbar" then hover = group end
				end
			end
			local inHover = {}
			for _, member in ipairs(hover and hover.members or {}) do inHover[member] = true end
			local extra = {}
			for _, target in ipairs(pick and pick.targets or {}) do
				if not inHover[target] and target ~= "mainbar" then extra[#extra + 1] = target end
			end
			r:Log(("Mouseover group of bar 1: %s (%s); the press keeps up: %s"):format(hover and hover.name or "none",
				hover and table.concat(hover.members, ",") or "", pick and table.concat(pick.targets, ",") or "nothing"))
			r:Verdict(pick ~= nil and #extra == 0, "a press on bar 1 keeps up its Mouseover group and nothing more (extra: "
				.. (#extra > 0 and table.concat(extra, ",") or "none") .. ")")
			if hover then
				local missing = {}
				for member in pairs(inHover) do
					local found = false
					for _, target in ipairs(pick and pick.targets or {}) do if target == member then found = true end end
					if not found then missing[#missing + 1] = member end
				end
				r:Verdict(#missing == 0, "and every row of that group is kept (missing: " .. (#missing > 0 and table.concat(missing, ",") or "none") .. ")")
			end
			ns.PinFrameUnderMouse()
			r:Verdict(ns.db.frameForce.mainbar == "show", "pressed: action bar 1's key reads shown")
			r:Verdict(RippleOn(r), "the ripple frame is up and playing")
			r:Sleep(1)
			r:Shot("rings round action bar 1 and the rest of its group, a wave left to right (slowed 5x, 1 s in)")
			r:Verdict(Until(r, 6, function() return (bar.alpha or 0) > 0.9 end),
				("action bar 1 came up (alpha %.2f)"):format(bar.alpha or -1))
			if art then
				r:Verdict(Until(r, 6, function() return (art.alpha or 0) > 0.9 end),
					("its art came up with it (alpha %.2f)"):format(art.alpha or -1))
			end
			r:Verdict(Until(r, 12, function() return not RippleOn() end), "the pin rings finished and are gone")
			ns.PinFrameUnderMouse()
			r:Verdict(ns.db.frameForce.mainbar == nil, "pressed again: let go")
			r:Verdict(RippleOn(r), "the let-go rings are up and playing")
			r:Sleep(1)
			r:Shot("rings round action bar 1 and its group, let go (slowed 5x, 1 s in)")
			ns.pinRippleSlow = nil
			Unstand()
			Clear()
			CineOff(r)
		end },
		{ key = "groupkey", title = "a Hover Group's own key on its Mouseover card: chip, row, hide and show", run = function(r)
			if not (ns.OpenOptions and ns.HoverKeyAction) then r:Skip("no group keys in this copy") return end
			local bar = EntryOf(_G.MainActionBar) or EntryOf(_G.MainMenuBar)
			if not bar then r:Skip("action bar 1 isn't a managed frame here") return end
			local groups = ns.GetHoverGroups()
			-- (The first card is the one opened: it must be the one holding action bar 1.)
			local group = groups[1]
			local holds = false
			for _, member in ipairs(group and group.members or {}) do
				if member == "mainbar" then holds = true end
			end
			if not holds then r:Skip("the first Hover Group doesn't hold action bar 1") return end
			local panel = _G.SettingsPanel or UIParent
			-- (Ids left by the earlier runs of this step, on a group with no key bound: cleared first.)
			for _, each in ipairs(ns.GetHoverGroups()) do
				if each.keyId and GetBindingKey(ns.HoverKeyAction(each)) == nil then
					r:Log(("an unused key id %s on %s from an earlier run: cleared"):format(tostring(each.keyId), tostring(each.name)))
					each.keyId = nil
					ns.db.hoverKeyTop = nil
				end
			end
			local hadOwn, hadTop = ns.db.hoverGroups ~= nil, ns.db.hoverKeyTop
			local had = {} -- (name -> key id, before)
			for _, each in ipairs(ns.GetHoverGroups()) do
				if each.keyId then had[each.name] = each.keyId end
			end
			local hadId = group.keyId
			local wasOn = ns.db.mouseover
			local testKey, wasKeyAction = "F10", GetBindingAction("F10")
			local function Undo()
				-- (Every id this step made, on whichever group, and its keys.)
				for _, each in ipairs(ns.GetHoverGroups()) do
					if each.keyId and not had[each.name] then
						for _, key in ipairs({ GetBindingKey(ns.HoverKeyAction(each)) }) do SetBinding(key) end
						each.keyId = nil
					end
				end
				if wasKeyAction and wasKeyAction ~= "" then SetBinding(testKey, wasKeyAction) end
				ns.db.hoverKeyTop = hadTop
				if not hadOwn then ns.db.hoverGroups = nil end
				SaveBindings(GetCurrentBindingSet())
				Clear()
			end
			CineOn(r)
			Clear()
			-- The card: opened (its band clicked), its key row there, no id made by looking.
			pcall(ns.OpenOptions, "Mouseover groups")
			r:Sleep(1)
			r:Shot("Mouseover groups, every card shut: a key chip before each switch")
			local band
			local frame = EnumerateFrames()
			while frame do
				-- (A card's heading: the wide button with an arrow, the card's width.)
				if frame.arrow and frame.GetScript and frame:GetScript("OnClick") and frame:IsVisible() and not band
					and (frame:GetWidth() or 0) > 400 then band = frame end
				frame = EnumerateFrames(frame)
			end
			r:Verdict(band ~= nil, "the first card's heading is there to open")
			-- (The first card's own key slot, shown: its band clicked, again if that shut it: a card
			-- keeps its open state.)
			local first
			local function FindFirst()
				first = nil
				local each = EnumerateFrames()
				while each do
					if each.getAction and each.slot == 1 and each.groupIndex == 1 and each:IsVisible() then first = each end
					each = EnumerateFrames(each)
				end
			end
			FindFirst()
			for _ = 1, 2 do
				if band and not first then
					band:GetScript("OnClick")(band)
					r:Sleep(1)
					FindFirst()
				end
			end
			r:Verdict(first ~= nil, "an open card shows its Hide/show key row")
			r:Verdict(group.keyId == hadId, "looking at the page made no key id")
			if first then
				local hits = r:Overlaps(first, panel)
				r:Log("key row overlaps: " .. (#hits == 0 and "none" or table.concat(hits, ", ")))
				r:Verdict(#hits == 0, "nothing over the key row")
				r:Shot("an open card with its Hide/show key row under Works", { behind = first })
				-- Setting a key the way a click does (click the slot, press the key): the id is made now.
				first:GetScript("OnClick")(first, "LeftButton")
				first:GetScript("OnKeyDown")(first, testKey)
				r:Sleep(1)
				local action = ns.HoverKeyAction(group)
				r:Verdict(action ~= nil and action:find(":h%d+$") ~= nil, "the first key makes its id (" .. tostring(action) .. ")")
				r:Verdict(action ~= nil and GetBindingKey(action) == testKey, "and binds the key (" .. tostring(action and GetBindingKey(action)) .. ")")
				r:Shot("the card's chip and slot read the key", { behind = first })
				if action then
					local id = tonumber(action:match(":h(%d+)$"))
					r:Verdict(ns.db.hoverGroups ~= nil, "the group is your own copy now")
					-- (The press with the window shut, as a player has it.)
					if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
					r:Sleep(1)
					local function KeyIds()
						local list = {}
						for i, each in ipairs(ns.GetHoverGroups()) do
							if each.keyId then list[#list + 1] = ("%d %s=%s"):format(i, tostring(each.name), tostring(each.keyId)) end
						end
						return ("hoverKeyTop %s; groups with a key id: %s; own copy %s; same table as before %s"):format(
							tostring(ns.db.hoverKeyTop), #list > 0 and table.concat(list, ", ") or "none",
							tostring(ns.db.hoverGroups ~= nil), tostring(ns.GetHoverGroups()[1] == group))
					end
					r:Log("before the press: " .. KeyIds())
					-- (A key group's rule: a row of it up now, all hide; all down, all show. In CineMode the faded
					-- bar is down, so the first press shows the group and the second hides it.)
					local wasUp = (bar.alpha or 0) > 0.5
					local firstState, secondState = wasUp and "hide" or "show", wasUp and "show" or "hide"
					r:Log(("action bar 1 is %s now (alpha %.2f): the first press should %s"):format(wasUp and "up" or "faded",
						bar.alpha or -1, firstState))
					ns.ToggleFrameKey("h" .. tostring(id))
					local forced = {}
					for key, state in pairs(ns.db.frameForce) do forced[#forced + 1] = key .. "=" .. tostring(state) end
					r:Log("after the press: frameForce " .. (#forced > 0 and table.concat(forced, ", ") or "empty"))
					local function Reads(state)
						if state == "show" then return Until(r, 8, function() return (bar.alpha or 0) > 0.9 end) end
						return Until(r, 8, function() return (bar.alpha or 1) < 0.1 end)
					end
					r:Verdict(ns.db.frameForce["h" .. tostring(id)] == firstState, "its key press sets the group to " .. firstState)
					r:Verdict(Reads(firstState), ("action bar 1 followed (alpha %.2f)"):format(bar.alpha or -1))
					r:Shot("the group after its key's first press: " .. firstState)
					ns.ToggleFrameKey("h" .. tostring(id))
					r:Verdict(ns.db.frameForce["h" .. tostring(id)] == secondState, "pressed again: " .. secondState)
					r:Verdict(Reads(secondState), ("action bar 1 followed (alpha %.2f)"):format(bar.alpha or -1))
					r:Shot("the group after its key's second press: " .. secondState)
				end
			end
			if wasOn ~= nil then ns.db.mouseover = wasOn end
			Undo()
			local left = {}
			for _, each in ipairs(ns.GetHoverGroups()) do
				if each.keyId then left[#left + 1] = tostring(each.name) .. "=" .. tostring(each.keyId) end
			end
			r:Log(("after putting back: hoverKeyTop %s, groups with a key id: %s, %s is %s"):format(tostring(ns.db.hoverKeyTop),
				#left > 0 and table.concat(left, ", ") or "none", testKey, tostring(GetBindingAction(testKey))))
			local hadCount = 0
			for _ in pairs(had) do hadCount = hadCount + 1 end
			r:Verdict(#left == hadCount and (GetBindingAction(testKey) or "") == (wasKeyAction or ""),
				"the test's id and key are put back (" .. testKey .. " was " .. tostring(wasKeyAction) .. ")")
			CineOff(r)
		end },
		{ key = "tipkey", title = "Keybinds > Frames as built: one section, no tick; the old tooltip key moves to the one", run = function(r)
			if not (ns.MoveTooltipKeys and ns.OpenOptions) then r:Skip("no tooltip key move in this copy") return end
			-- (A key nothing is bound to: the first free of these, so none of yours is touched.)
			local testKey
			for _, try in ipairs({ "ALT-CTRL-SHIFT-F11", "ALT-CTRL-SHIFT-F12", "ALT-CTRL-F11", "ALT-CTRL-F12" }) do
				local taken = GetBindingAction(try)
				if not testKey and (not taken or taken == "") then testKey = try end
			end
			if not testKey then r:Skip("no free key to test with") return end
			local own = { GetBindingKey("CINEMATIC_TOGGLETOOLTIPS") }
			if #own >= 2 then r:Skip("both slots of your Show or hide tooltips key are taken: left alone") return end
			local wasMoved = ns.db.tooltipKeysMoved
			local function Undo()
				SetBinding(testKey)
				SaveBindings(GetCurrentBindingSet())
				ns.db.tooltipKeysMoved = wasMoved
				ns.pinTipUndo = nil
			end
			ns.pinTipUndo = Undo
			-- The page first, as the player sees it: the section, its rows, no tick.
			pcall(ns.OpenOptions, "Keybinds")
			r:Sleep(1)
			local tab
			local frame = EnumerateFrames()
			while frame do
				if not tab then
					pcall(function()
						if frame.GetText and frame.GetScript and frame:GetScript("OnClick") and frame:GetText() == "Frames"
							and frame:IsVisible() then tab = frame end
					end)
				end
				frame = EnumerateFrames(frame)
			end
			if tab then pcall(tab:GetScript("OnClick"), tab) r:Sleep(1) end
			r:Shot("Keybinds > Frames as built: Frame and tooltip keys, the button, the key groups")
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			-- The old key (a key set on the action the page no longer has) moves to the one tooltip key.
			SetBinding(testKey, "CINEMATIC_SHOWTOOLTIPS")
			r:Verdict(GetBindingAction(testKey) == "CINEMATIC_SHOWTOOLTIPS", "a key on the old action reads back (so a saved one can be moved)")
			ns.db.tooltipKeysMoved = nil
			ns.MoveTooltipKeys()
			r:Log(("after the move: %s is %s; tooltipKeysMoved %s"):format(testKey, tostring(GetBindingAction(testKey)), tostring(ns.db.tooltipKeysMoved)))
			r:Verdict(GetBindingAction(testKey) == "CINEMATIC_TOGGLETOOLTIPS", "the old key is the tooltip key now")
			Undo()
			r:Verdict((GetBindingAction(testKey) or "") == "" and ns.db.tooltipKeysMoved == wasMoved, "the test key and flag are put back")
		end },
		{ key = "fold", title = "an old key group copy folds into its Hover Group's key (a sandbox, your groups untouched)", run = function(r)
			if not (ns.FoldKeyGroups and ns.HoverKeyAction) then r:Skip("no fold in this copy") return end
			local source = ns.GetHoverGroups()[1]
			if not (source and source.name) then r:Skip("no Hover Group to copy") return end
			-- (A key nothing is bound to: the first free of these, so none of yours is touched.)
			local testKey
			for _, try in ipairs({ "ALT-CTRL-SHIFT-F11", "ALT-CTRL-SHIFT-F12", "ALT-CTRL-F11", "ALT-CTRL-F12" }) do
				local taken = GetBindingAction(try)
				if not testKey and (not taken or taken == "") then testKey = try end
			end
			if not testKey then r:Skip("no free key to test with") return end
			-- (Swapped, then put back: the player's lists, their flags and ids, never read by the fold.)
			local wasKeyGroups, wasHover, wasFolded = ns.db.keyGroups, ns.db.hoverGroups, ns.db.keyGroupsFolded
			local wasTop, wasGroupTop, wasNew = ns.db.hoverKeyTop, ns.db.keyGroupTop, ns.newInstall
			local function Undo()
				SetBinding(testKey)
				SaveBindings(GetCurrentBindingSet())
				ns.db.keyGroups, ns.db.hoverGroups, ns.db.keyGroupsFolded = wasKeyGroups, wasHover, wasFolded
				ns.db.hoverKeyTop, ns.db.keyGroupTop, ns.newInstall = wasTop, wasGroupTop, wasNew
				ns.pinFoldUndo = nil
				Clear()
			end
			-- (If this step stops on an error, the kit's put-back runs it: the sandbox never stays in your settings.)
			ns.pinFoldUndo = Undo
			ns.newInstall = false
			ns.db.hoverGroups = ns.CopyHoverGroups()
			for _, each in ipairs(ns.db.hoverGroups) do each.keyId = nil end
			ns.db.hoverKeyTop = nil
			local members = {}
			for _, key in ipairs(source.members or {}) do members[#members + 1] = key end
			ns.db.keyGroups = {}
			local copy = ns.AddKeyGroup(source.name, members)
			local mine = ns.AddKeyGroup("Made by the test", { "minimap" })
			local copyAction = "CLICK " .. ns.FRAME_KEY_BUTTON .. ":g" .. tostring(copy.id)
			SetBinding(testKey, copyAction)
			r:Log(("sandbox: copy of %s (g%d) with %s bound, and a group of its own (g%d)"):format(source.name, copy.id, testKey, mine.id))
			ns.db.keyGroupsFolded = nil
			ns.FoldKeyGroups()
			local hover = ns.db.hoverGroups[1]
			local left = {}
			for _, each in ipairs(ns.db.keyGroups) do left[#left + 1] = tostring(each.name) end
			r:Log(("after the fold: key groups left: %s; the Hover Group's key id %s; %s is %s"):format(
				table.concat(left, ", "), tostring(hover.keyId), testKey, tostring(GetBindingAction(testKey))))
			r:Verdict(#ns.db.keyGroups == 1 and ns.db.keyGroups[1] == mine, "the copy went, the group of its own stayed")
			r:Verdict(hover.keyId ~= nil, "its Hover Group has a key id now")
			r:Verdict(GetBindingAction(testKey) == ns.HoverKeyAction(hover), testKey .. " is on the Hover Group's key now")
			r:Verdict(ns.db.keyGroupsFolded == true, "marked done, so it doesn't run again")
			-- The Keybinds page as it reads with the copies gone: Key groups with one group.
			pcall(ns.OpenOptions, "Keybinds")
			r:Sleep(1)
			local tab
			local frame = EnumerateFrames()
			while frame do
				-- (A frame the game holds secret answers with a secret: asked inside a pcall.)
				if not tab then
					pcall(function()
						if frame.GetText and frame.GetScript and frame:GetScript("OnClick") and frame:GetText() == "Frames"
							and frame:IsVisible() then tab = frame end
					end)
				end
				frame = EnumerateFrames(frame)
			end
			if tab then pcall(tab:GetScript("OnClick"), tab) r:Sleep(1) end
			r:Shot("Keybinds > Frames with the copy folded away: the group of its own stays")
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			Undo()
			r:Verdict(ns.db.keyGroups == wasKeyGroups and (GetBindingAction(testKey) or "") == "",
				"your key groups and " .. testKey .. " are put back")
		end },
		{ key = "reach", title = "the gaps, the chat window, a custom frame and the camera wheel", run = function(r)
			if not (ns.PinPick and ns.RegisterPin) then r:Skip("the pin key isn't in this copy") return end
			CineOn(r)
			Clear()
			-- 1: the quest tracker and the chat window, as the mouse on the frame itself and as the mouse in a gap
			-- (the game names no frame there: ns.MouseFocus nil, the place found from the frame's rectangle).
			-- (The chat window's text is ChatFrame1, not the first frame of the chat row: the dock.)
			for _, spec in ipairs({ { "quests", "the quest tracker" }, { "chat", "the chat dock" }, { "ChatFrame1", "the main chat window" } }) do
				local entry = spec[1] == "ChatFrame1" and EntryOf(_G.ChatFrame1) or EntryByGroup(spec[1])
				if not entry then
					r:Log(spec[2] .. " isn't a managed frame here (skipped)")
				else
					local onFrame = ns.PinPick(entry.frame)
					ns.pinOver = function(frame) return frame == entry.frame end
					local inGap = ns.PinPick(nil)
					ns.pinOver = nil
					r:Log(("%s (%s): on the frame -> %s; in a gap -> %s"):format(spec[2], tostring(entry.name),
						onFrame and table.concat(onFrame.targets, ",") or "nothing", inGap and table.concat(inGap.targets, ",") or "nothing"))
					r:Verdict(onFrame ~= nil and #onFrame.hovered > 0, spec[2] .. ": the mouse on the frame picks its row")
					r:Verdict(inGap ~= nil and #inGap.hovered > 0, spec[2] .. ": the mouse in a gap (no focus) picks its row too")
				end
			end
			-- 2: a custom frame, added as /cine add does, faded, then kept up where the real cursor is.
			local name = "CinematicPinTestFrame"
			if ns.pinReachUndo then ns.pinReachUndo() end
			local f = _G[name] or CreateFrame("Frame", name, UIParent)
			f:SetSize(160, 90)
			f:EnableMouse(false)
			if not f.fill then
				f.fill = f:CreateTexture(nil, "BACKGROUND")
				f.fill:SetAllPoints()
				f.fill:SetColorTexture(0.2, 0.5, 0.9, 0.9)
			end
			local cx, cy = GetCursorPosition()
			local scale = UIParent:GetEffectiveScale()
			f:ClearAllPoints()
			f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / scale, cy / scale)
			f:Show()
			local key = "extra:" .. name
			local function UndoReach()
				ns.ForgetExtraFrame(name)
				for _, list in ipairs({ "combatShow", "calmShow", "enemyShow", "friendlyShow", "frameRules" }) do
					if ns.db[list] then ns.db[list][key] = nil end
				end
				for _, place in ipairs(ns.PLACE_SHOW or {}) do
					if ns.db[place.list] then ns.db[place.list][key] = nil end
				end
				f:Hide()
				ns.pinReachUndo = nil
			end
			ns.pinReachUndo = UndoReach
			ns.AddUnderMouse(name)
			local entry = EntryOf(f)
			r:Verdict(entry ~= nil, "the test frame is a custom frame now (/cine add)")
			if entry then
				ns.pinRippleSlow = 5
				r:Verdict(Until(r, 8, function() return (entry.alpha or 1) < 0.1 end),
					("faded by its row first (alpha %.2f)"):format(entry.alpha or -1))
				Stand(nil)
				local pick = ns.PinPick(ns.MouseFocus())
				r:Verdict(pick ~= nil and pick.targets[1] == "n:" .. name,
					"the real cursor over it, no focus: picked as " .. (pick and tostring(pick.targets[1]) or "nothing"))
				ns.PinFrameUnderMouse()
				r:Verdict(ns.db.frameForce["n:" .. name] == "show", "pressed: its own key reads shown")
				r:Verdict(RippleOn(r), "the ripple frame is up and playing")
				r:Sleep(0.5)
				r:Shot("rings round a custom frame, pinned (slowed 5x)")
				r:Verdict(Until(r, 6, function() return (entry.alpha or 0) > 0.9 end),
					("the custom frame came up (alpha %.2f)"):format(entry.alpha or -1))
				ns.PinFrameUnderMouse()
				r:Verdict(ns.db.frameForce["n:" .. name] == nil, "pressed again: let go")
				r:Verdict(Until(r, 8, function() return (entry.alpha or 1) < 0.1 end),
					("and it faded back (alpha %.2f)"):format(entry.alpha or -1))
				Unstand()
				ns.pinRippleSlow = nil
			end
			UndoReach()
			Clear()
			-- 3: the camera wheel on the screen, which eases its own opacity (not a row).
			local hud, db = ns.quickHud, ns.GetDB()
			if not (hud and ns.QuickHudApply) then
				r:Log("no camera wheel in this copy (skipped)")
			else
				local wasShown = db.quickHud
				local function UndoWheel()
					db.quickHud = wasShown
					ns.QuickHudApply()
					ns.pinWheelUndo = nil
				end
				ns.pinWheelUndo = UndoWheel
				db.quickHud = true
				ns.QuickHudApply()
				local wheel = hud.frame
				if not (wheel and wheel:IsShown()) then
					r:Log("the camera wheel has no moves on its spots here, so it can't show (skipped)")
				else
					ns.pinRippleSlow = 5
					Stand(wheel)
					local rest = hud.Goal(false)
					r:Log(("the wheel rests at %.2f; the real cursor on it: %s"):format(rest, tostring(hud.over)))
					local pick = ns.PinPick(wheel)
					r:Verdict(pick ~= nil and pick.targets[1] == "p:quickhud",
						"the mouse on the wheel picks it: " .. (pick and tostring(pick.targets[1]) or "nothing"))
					ns.PinFrameUnderMouse()
					r:Verdict(ns.PinIsOn("quickhud"), "pressed: the wheel's pin reads on")
					r:Verdict(Until(r, 4, function() return wheel:GetAlpha() > 0.99 end),
						("the wheel is fully clear (alpha %.2f)"):format(wheel:GetAlpha()))
					r:Sleep(0.5)
					r:Shot("the camera wheel pinned, fully clear (rings slowed 5x)")
					ns.PinFrameUnderMouse()
					r:Verdict(not ns.PinIsOn("quickhud"), "pressed again: let go")
					if hud.over then
						r:Log("the real cursor is on the wheel, so it stays clear (the rest check is skipped)")
					else
						r:Verdict(Until(r, 4, function() return math.abs(wheel:GetAlpha() - rest) < 0.02 end),
							("and it eased back to rest (alpha %.2f, rest %.2f)"):format(wheel:GetAlpha(), rest))
					end
					Unstand()
					ns.pinRippleSlow = nil
				end
				UndoWheel()
			end
			Clear()
			CineOff(r)
		end },
		{ key = "key", title = "the real key, the mouse on the minimap", run = function(r)
			if not (ns.PinFrameUnderMouse and Minimap) then r:Skip("the pin key isn't in this copy") return end
			local map = EntryOf(Minimap)
			if not map then r:Skip("the minimap isn't a managed frame here") return end
			CineOn(r)
			Clear()
			ns.pinRippleSlow = 5
			ns.db.frameForce.minimap = "hide"
			ns.RefreshFrameForce()
			local owner = ns.pinFrameTestKeys or CreateFrame("Frame")
			ns.pinFrameTestKeys = owner
			SetOverrideBinding(owner, true, "F9", "CINEMATIC_PINFRAME")
			r:WaitFor("Put the mouse on the minimap (the map itself) and press F9 once",
				{ check = function() return ns.db.frameForce.minimap == "show" end })
			r:Verdict(RippleOn(r), "the ripple frame is up and playing after the real key")
			r:Shot("rings after the real key (slowed 5x)")
			r:Verdict(ns.db.frameForce.minimap == "show", "the real key kept the minimap up")
			r:Verdict(Until(r, 6, function() return (map.alpha or 0) > 0.9 end),
				("and it came up (alpha %.2f)"):format(map.alpha or -1))
			ns.PinFrameUnderMouse()
			r:Verdict(ns.db.frameForce.minimap == nil, "pressed again (mouse still there): let go")
			ClearOverrideBindings(owner)
			Clear()
			CineOff(r)
		end },
		-- A player asked for CTRL+Left click as the pin key (Discord, 2026-12-23). The game's own Key Bindings
		-- screen ignores BUTTON1 and BUTTON2 (BindingUtil.lua), so: does the engine take and fire the chord
		-- when a binding is set from Lua, and does the click also reach the minimap (a ping) or the world?
		{ key = "ctrlclick", title = "CTRL-BUTTON1 as the pin key: bound from Lua, then one real Ctrl+Left click on the minimap", run = function(r)
			if not (ns.PinFrameUnderMouse and Minimap) then r:Skip("the pin key isn't in this copy") return end
			if InCombatLockdown() then r:Skip("in a fight: bindings can't be set") return end
			local map = EntryOf(Minimap)
			if not map then r:Skip("the minimap isn't a managed frame here") return end
			CineOn(r)
			Clear()
			-- (1) set with SetBinding (not saved), read back, put back
			local before = GetBindingAction("CTRL-BUTTON1")
			r:Log("CTRL-BUTTON1 before: '" .. tostring(before) .. "', CTRL-BUTTON2: '" .. tostring(GetBindingAction("CTRL-BUTTON2")) .. "'")
			if before == "" or before == nil then
				local ok = SetBinding("CTRL-BUTTON1", "CINEMATIC_PINFRAME")
				r:Verdict(ok and GetBindingAction("CTRL-BUTTON1") == "CINEMATIC_PINFRAME",
					"SetBinding('CTRL-BUTTON1') took it: " .. tostring(ok) .. " reads '" .. tostring(GetBindingAction("CTRL-BUTTON1")) .. "'")
				SetBinding("CTRL-BUTTON1")
				r:Verdict(GetBindingAction("CTRL-BUTTON1") == "", "and let go again")
			else
				r:Log("CTRL-BUTTON1 is taken by '" .. tostring(before) .. "' here: SetBinding read-back skipped")
			end
			-- (2) the real click, with an override binding (nothing saved)
			ns.pinRippleSlow = 5
			ns.db.frameForce.minimap = "hide"
			ns.RefreshFrameForce()
			local owner = ns.pinFrameTestKeys or CreateFrame("Frame")
			ns.pinFrameTestKeys = owner
			SetOverrideBinding(owner, true, "CTRL-BUTTON1", "CINEMATIC_PINFRAME")
			r:Verdict(GetBindingAction("CTRL-BUTTON1", true) == "CINEMATIC_PINFRAME",
				"override binding reads '" .. tostring(GetBindingAction("CTRL-BUTTON1", true)) .. "'")
			local seen = { ping = 0, target = 0, down = 0, turn = 0 }
			-- (The minimap's own click handler, a hook that stays but counts only while this step watches.)

			if Minimap.OnClick and not ns.pinCtrlHooked then
				ns.pinCtrlHooked = true
				hooksecurefunc(Minimap, "OnClick", function() if ns.pinCtrlSeen then ns.pinCtrlSeen.ping = ns.pinCtrlSeen.ping + 1 end end)
			end
			ns.pinCtrlSeen = seen
			seen.pins = 0
			if not ns.pinCtrlPinHooked and Cinematic_PinFrame then
				ns.pinCtrlPinHooked = true
				hooksecurefunc("Cinematic_PinFrame", function() if ns.pinCtrlSeen then ns.pinCtrlSeen.pins = ns.pinCtrlSeen.pins + 1 end end)
			end
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("PLAYER_TARGET_CHANGED")
			watch:RegisterEvent("GLOBAL_MOUSE_DOWN")
			watch:RegisterEvent("PLAYER_STARTED_TURNING")
			watch:SetScript("OnEvent", function(_, event, button)
				if event == "MINIMAP_PING" then seen.ping = seen.ping + 1
				elseif event == "PLAYER_TARGET_CHANGED" then seen.target = seen.target + 1
				elseif event == "GLOBAL_MOUSE_DOWN" then seen.down = seen.down + 1; seen.button = button; if IsControlKeyDown() then seen.ctrl = true end; local f = GetMouseFoci and GetMouseFoci()[1]; seen.focus = f and (f.GetName and f:GetName() or tostring(f)) or "nothing"
				else seen.turn = seen.turn + 1 end
			end)
			r:WaitFor("Hold Ctrl and left-click the minimap map once (the map itself)",
				{ seconds = 120, check = function() return ns.db.frameForce.minimap == "show" or seen.ctrl == true end })
			r:Sleep(1)
			watch:UnregisterAllEvents()
			ns.pinCtrlSeen = nil

			r:Log(("Cinematic_PinFrame ran %d times, the mouse was on %s"):format(seen.pins or -1, tostring(seen.focus)))
			r:Log(("after the click: mouse down %d (%s), minimap OnClick %d, target changes %d, camera turns %d, minimap force '%s'")
				:format(seen.down, tostring(seen.button), seen.ping, seen.target, seen.turn, tostring(ns.db.frameForce.minimap)))
			r:Verdict(ns.db.frameForce.minimap == "show", "Ctrl+Left click fired the pin key (minimap kept up)")
			r:Verdict(seen.ping == 0, "and the click did not also ping the minimap (minimap OnClick runs: " .. seen.ping .. ")")
			r:Shot("after Ctrl+Left click (rings slowed 5x)")
			ClearOverrideBindings(owner)
			ns.pinRippleSlow = nil
			Clear()
			CineOff(r)
		end },
		-- The built click pin (ns.db.pinClick, Frames.lua; the Pin row's slots, Options.lua): the page as it reads with a click set,
		-- then one real Ctrl+Left click on the minimap. Your own pin click is put back.
		{ key = "clickpin", title = "the pin as a click: Ctrl+Left click on the minimap keeps it up, the Keybinds row shows it", run = function(r)
			if not (ns.SetPinClick and Minimap) then r:Skip("the click pin isn't in this copy") return end
			local map = EntryOf(Minimap)
			if not map then r:Skip("the minimap isn't a managed frame here") return end
			CineOn(r)
			Clear()
			if ns.pinClickWas == nil then ns.pinClickWas = { ns.db.pinClick, ns.db.pinClickSlot } end
			ns.SetPinClick("CTRL-BUTTON1", 2)
			r:Verdict(ns.db.pinClick == "CTRL-BUTTON1" and ns.db.pinClickSlot == 2, "set: the click is saved with its slot")
			-- (The page as the player sees it.)
			pcall(ns.OpenOptions, "Keybinds")
			r:Sleep(1)
			local tab
			local frame = EnumerateFrames()
			while frame do
				if not tab then
					pcall(function()
						if frame.GetText and frame.GetScript and frame:GetScript("OnClick") and frame:GetText() == "Frames"
							and frame:IsVisible() then tab = frame end
					end)
				end
				frame = EnumerateFrames(frame)
			end
			if tab then pcall(tab:GetScript("OnClick"), tab) r:Sleep(1) end
			if ns.RefreshKeybindsPage then ns.RefreshKeybindsPage() end
			r:Shot("Keybinds > Frames: the Pin row's second slot reads the click")
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			ns.pinRippleSlow = 5
			ns.db.frameForce.minimap = "hide"
			ns.RefreshFrameForce()
			r:WaitFor("Hold Ctrl and left-click the minimap map once (the map itself)",
				{ seconds = 120, check = function() return ns.db.frameForce.minimap == "show" end })
			r:Verdict(RippleOn(r), "the ripple is up after the click")
			r:Shot("rings after the Ctrl+Left click (slowed 5x)")
			r:Verdict(Until(r, 6, function() return (map.alpha or 0) > 0.9 end), ("the minimap came up (alpha %.2f)"):format(map.alpha or -1))
			-- (The same click again lets it go: the real one, no second ask: the handler by hand with the real keys up.)
			ns.PinFrameUnderMouse()
			r:Verdict(ns.db.frameForce.minimap == nil, "pressed again: let go")
			ns.pinRippleSlow = nil
			ns.SetPinClick(ns.pinClickWas[1] or false, ns.pinClickWas[2])
			ns.pinClickWas = nil
			Clear()
			CineOff(r)
		end },
		{ key = "midclick", title = "the middle button as the pin key, one real press on the minimap (Skip step if you have no such button)", run = ButtonRun("BUTTON3", "the middle button") },
		{ key = "button4", title = "mouse button 4 as the pin key, one real press on the minimap (Skip step if you have no such button)", run = ButtonRun("BUTTON4", "mouse button 4") },
		{ key = "button5", title = "mouse button 5 as the pin key, one real press on the minimap (Skip step if you have no such button)", run = ButtonRun("BUTTON5", "mouse button 5") },
	},
})
