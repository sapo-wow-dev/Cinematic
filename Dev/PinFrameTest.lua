-- /cine debug pinframe: the pin key (Frames.lua ns.PinFrameUnderMouse, CINEMATIC_PINFRAME) in game.
-- Stand still out of a fight, UI up. One thing for you: in step 3 put the mouse on the minimap and
-- press F9. The first two steps stand in for the mouse (ns.MouseFocus) and run by themselves.
--   1 minimap  CineMode ON, the minimap hidden by its key, then pinned: it comes up, the clock goes
--              with it (a shot with the ripple), pressed again it is let go
--   2 bar      action bar 1 hidden by its key, then pinned: it and its art come up, let go again
--   3 key      the real key (F9 bound by this test): your mouse on the minimap, one press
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
		ns.pinRippleSlow = nil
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
	},
})
