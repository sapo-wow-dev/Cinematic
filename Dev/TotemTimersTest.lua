-- /cine debug totemtimers: the totem timers' own Show in row (Unit Frames,
-- 2026-12-12; ledger Tools/tests/totemtimers.md). On a shaman, out of a fight:
-- put one totem down when asked, the rest is hands off.
--   1 follow   the row as it starts: CineMode hides the portrait, the timers with it
--   2 ownup    its own settings, Always: the timers up, the portrait gone
--   3 owngone  its own, not shown, the Player frame Always: only the timers gone
--   4 back     following the Player frame again: both up
--   5 leaf     the Leaf portrait (Unit Frames Style) with a totem down (a player's
--              report, 2026-12-12: totems mess the Leaf up, slid partly upward):
--              whether any part moves as the totem lands or as the look's put on
--              again with it up, what the timers cover, a shot of each look
--              (Leaf, Leaf in Moonlit Glade, Circle, the game's)
-- What's drawn: our own fade level of each, and a shot. The rows' lists are
-- copies for the run, put back after. Into CinematicDB.totemTimersTestLog.
-- Dev copy only.
local _, ns = ...

local LISTS = { "cineShow", "frameRules", "rowFollow", "rowHiddenAlpha" }

-- (Ours, entry.alpha, not the frame's: the portrait's alpha follows your health
-- by a secret curve, and reads secret from then on, plain SetAlpha or not: rule
-- forever.alpha.secret-sticks. Run qdb43 read nil at every step for it.)
local function Drawn(name)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == name then
			-- (Inside a frame that fades, it's drawn as that one.)
			if entry.nested and name ~= "PlayerFrame" then return Drawn("PlayerFrame") end
			return entry.alpha
		end
	end
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.03 end
local function TimersUp()
	local shown = _G.TotemFrame and _G.TotemFrame:IsVisible()
	if issecretvalue and issecretvalue(shown) then return false end
	return shown == true
end
-- The rows' lists: copies, the Player frame's and the timers' entries as given.
local function Rows(r, player, timers, follow)
	for _, name in ipairs(LISTS) do
		local list = {}
		for key, value in pairs(ns.db[name] or {}) do list[key] = value end
		list.player, list.totemtimers = nil, nil
		if name == "cineShow" then list.player, list.totemtimers = player, timers end
		if name == "rowFollow" then list.totemtimers = follow end
		r:Set(name, list)
	end
	ns.BumpSettings()
end
local function Judge(r, label, player, timers)
	r:Sleep(2.5)
	local frame = _G.TotemFrame
	local parents, parent = {}, frame and frame:GetParent()
	while parent and #parents < 5 do
		parents[#parents + 1] = parent.GetName and parent:GetName() or "unnamed"
		parent = parent:GetParent()
	end
	local portrait, drawn = Drawn("PlayerFrame"), Drawn("TotemFrame")
	r:Log(("%s: portrait %s, timers %s (visible %s, apart %s, starts as %s; in %s)"):format(label, tostring(portrait),
		tostring(drawn), tostring(TimersUp()), tostring(frame and frame:IsIgnoringParentAlpha()),
		tostring(ns.FOLLOW_DEFAULTS.totemtimers), table.concat(parents, " < ")))
	if not TimersUp() then
		r:Skip("no timers on screen any more (the totem ran out?): what's drawn can't be judged")
		return
	end
	r:Verdict(Near(portrait, player), ("the portrait %s: %s"):format(player == 1 and "up" or "gone", tostring(portrait)))
	r:Verdict(Near(drawn, timers), ("the timers %s: %s"):format(timers == 1 and "up" or "gone", tostring(drawn)))
	r:Shot(label)
end

-- The leaf step: a region's box on the screen, or nil (secret, or no place).
local function Box(region)
	if not (region and region.GetRect) then return nil end
	local left, low, wide, tall = region:GetRect()
	local scale = region:GetEffectiveScale()
	for _, value in ipairs({ left or false, low or false, wide or false, tall or false, scale or false }) do
		if (issecretvalue and issecretvalue(value)) or type(value) ~= "number" then return nil end
	end
	return { l = left * scale, b = low * scale, r = (left + wide) * scale, t = (low + tall) * scale, scale = scale }
end
local function Said(box)
	return box and ("%.1f..%.1f x %.1f..%.1f"):format(box.l, box.r, box.b, box.t) or "no place read"
end
local function Level(region)
	local frame = region and (region.GetFrameLevel and region or region:GetParent())
	return frame and ("%s %s"):format(tostring(frame:GetFrameStrata()), tostring(frame:GetFrameLevel())) or "none"
end
-- The player frame's parts a look of ours draws or moves, each by name.
local function LeafParts()
	local frame = _G.PlayerFrame
	local list = { frame = frame, portrait = frame.portrait or frame.Portrait,
		health = _G.PlayerFrame_GetHealthBar and _G.PlayerFrame_GetHealthBar() }
	for i, region in ipairs(ns.UnitPartRegions and ns.UnitPartRegions(frame, "Level") or {}) do list["level" .. i] = region end
	for i, region in ipairs(ns.UnitThemeArt and ns.UnitThemeArt(frame) or {}) do
		if region:IsShown() then list["art" .. i] = region end
	end
	return list
end
local function LeafBoxes()
	local boxes = {}
	for name, region in pairs(LeafParts()) do boxes[name] = Box(region) end
	return boxes
end
-- Each part that isn't where it was: "portrait 0.0,3.0 (size 0.0,0.0)", or nil.
local function Moved(was, now)
	if not was.portrait then return "the portrait's place couldn't be read" end
	local moved = {}
	for name, a in pairs(was) do
		local b = now[name]
		if not b then
			moved[#moved + 1] = name .. " gone"
		elseif math.abs(a.l - b.l) > 0.3 or math.abs(a.b - b.b) > 0.3 or math.abs(a.r - b.r) > 0.3 or math.abs(a.t - b.t) > 0.3 then
			moved[#moved + 1] = ("%s %.1f,%.1f (size %.1f,%.1f)"):format(name, b.l - a.l, b.b - a.b,
				(b.r - b.l) - (a.r - a.l), (b.t - b.b) - (a.t - a.b))
		end
	end
	for name in pairs(now) do
		if not was[name] then moved[#moved + 1] = name .. " new" end
	end
	table.sort(moved)
	return moved[1] and table.concat(moved, "; ") or nil
end
-- Where everything is, and how far each timer reaches into the shape's ring.
local function LeafSay(r, label)
	local shape, holder, grow = ns.UnitPortraitShape(_G.PlayerFrame)
	for name, region in pairs(LeafParts()) do
		r:Log(("%s: %s %s, %s"):format(label, name, Said(Box(region)), Level(region)))
	end
	r:Log(("%s: shape %s, grow %s; totem frame %s, %s"):format(label, tostring(shape), tostring(grow),
		Said(Box(_G.TotemFrame)), Level(_G.TotemFrame)))
	local ring, deep = Box(holder or _G.PlayerFrame.portrait), nil
	if ring and holder then
		local out = ((grow or 0) - 2) * ring.scale -- (RING_INSET, UnitStyle.lua)
		ring.l, ring.r, ring.b, ring.t = ring.l - out, ring.r + out, ring.b - out, ring.t + out
	end
	for _, button in ipairs({ _G.TotemFrame:GetChildren() }) do
		if button.Icon and button:IsShown() then
			for name, region in pairs({ icon = button.Icon, border = button.Border, time = button.Duration }) do
				local box = Box(region)
				local x = ring and box and math.min(ring.r, box.r) - math.max(ring.l, box.l)
				local y = ring and box and math.min(ring.t, box.t) - math.max(ring.b, box.b)
				r:Log(("%s: timer %s's %s %s, %s; over the portrait's square by %s x %s"):format(label,
					tostring(button.slot), name, Said(box), Level(region), x and ("%.1f"):format(x) or "?", y and ("%.1f"):format(y) or "?"))
				-- (The icon, not its border: the border's box is wider than its drawn ring,
				-- so run qa1a8 failed on 1.3 px of empty corner; its shots show a gap.)
				if name == "icon" and x and y then deep = math.max(deep or -999, math.min(x, y)) end
			end
		end
	end
	return deep
end
local function LeafLook(r, label)
	ns.RefreshUnitStyle()
	r:Sleep(1) -- (its settling pass comes 0.4 s later)
	if not TimersUp() then
		r:WaitFor("Put one totem down again", { events = { "PLAYER_TOTEM_UPDATE" }, filter = TimersUp, check = TimersUp })
		r:Sleep(0.5)
	end
	local deep = LeafSay(r, label)
	r:Shot(label, { behind = _G.PlayerFrame, pad = 30 })
	return deep
end

ns.TestKit.Define({
	name = "totemtimers",
	key = "totemTimersTest",
	title = "Totem timers' own row",
	about = "The totem timers with the portrait, then apart from it, in CineMode",
	needs = "A shaman, out of a fight; put one totem down when asked",
	gamepad = false,
	cineMode = true, -- (what the rows are for: the run turns it on itself)
	files = { "Frames.lua", "UI/GridRows.lua", "Style/UnitStyle.lua" },
	settings = { "cineShow", "frameRules", "rowFollow", "rowHiddenAlpha", "showInUnits", "portraitWhenNotFull",
		"hiddenAlpha", "mouseover", "styleTheme", "styleGeneral", "ufStyle", "ufShape", "ufOwn_PLAYER" },
	steps = {
		{ key = "follow", title = "with the portrait", run = function(r)
			r:Set("showInUnits", true)
			r:Set("portraitWhenNotFull", false) -- (a totem costs mana: the portrait would come back for it)
			r:Set("hiddenAlpha", 0)
			r:Set("mouseover", false)
			Rows(r, false, nil, nil)
			if not TimersUp() then
				r:WaitFor("Put one totem down", { events = { "PLAYER_TOTEM_UPDATE" }, filter = TimersUp, check = TimersUp })
			end
			r:Keep("cine", ns.IsCineModeOn() == true)
			if ns.IsCineModeOn() ~= true then _G.Cinematic_ToggleCineMode() end
			r:Verdict(ns.IsCineModeOn() == true, "CineMode on")
			Judge(r, "following the Player frame, both hidden", 0, 0)
		end },
		{ key = "ownup", title = "the timers alone", run = function(r)
			Rows(r, false, true, false)
			Judge(r, "their own settings, Always: the timers without the portrait", 0, 1)
		end },
		{ key = "owngone", title = "the portrait alone", run = function(r)
			Rows(r, true, false, false)
			Judge(r, "their own settings, hidden: the portrait without the timers", 1, 0)
		end },
		{ key = "back", title = "together again", run = function(r)
			Rows(r, true, false, "player")
			Judge(r, "following the Player frame again, both up", 1, 1)
		end },
		{ key = "leaf", title = "the Leaf portrait with a totem",
			proven = "totemtimers run 2 (qa1a8): nothing moves, the timers clear of it in its shots", run = function(r)
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first (a look can't change in one)", { events = { "PLAYER_REGEN_ENABLED" } })
			end
			r:Keep("themeKept", ns.StyleSnapshot())
			-- (Each as you have it, kept for the undo before a theme writes over it.)
			for _, key in ipairs({ "styleTheme", "styleGeneral", "ufStyle", "ufShape", "ufOwn_PLAYER" }) do r:Set(key, ns.db[key]) end
			Rows(r, true, true, nil) -- (both up, CineMode or not)
			ns.ApplyStyleTheme("game", true)
			local key = "ufStyle"
			while key do
				if not ns.db[key] then r:Set(key, true) end
				key = ns.PageSwitchOf(key)
			end
			r:Set("ufOwn_PLAYER", false)
			r:Set("ufShape", "petal")
			ns.RefreshUnitStyle()
			r:Sleep(1)
			local shape = ns.UnitPortraitShape(_G.PlayerFrame)
			r:Verdict(shape == "petal", "the player frame wears the Leaf: " .. tostring(shape))
			if TimersUp() then
				r:WaitFor("Right-click the totem's icon under your portrait to take it down (or let it run out)",
					{ check = function() return not TimersUp() end })
				r:Sleep(0.5)
			end
			LeafSay(r, "Leaf, no totem")
			r:Shot("Leaf, no totem", { behind = _G.PlayerFrame, pad = 30 })
			local before = LeafBoxes()
			r:WaitFor("Put one totem down, one that lasts (Stoneskin: 2 minutes)",
				{ events = { "PLAYER_TOTEM_UPDATE" }, filter = TimersUp, check = TimersUp })
			-- (As it lands: looked at every frame or so for 2 s, so a jump and back shows.)
			local jump
			for i = 1, 40 do
				local moved = Moved(before, LeafBoxes())
				if moved and moved ~= jump then
					jump = moved
					r:Log(("moved %.2f s after the totem: %s"):format(i * 0.05, moved))
				end
				r:Sleep(0.05)
			end
			r:Verdict(jump == nil, "nothing of the Leaf moves as a totem lands: " .. tostring(jump))
			local deep = LeafLook(r, "Leaf, a totem down")
			local again = Moved(before, LeafBoxes())
			r:Verdict(again == nil, "nor as the look's put on again with it up: " .. tostring(again))
			-- (Off and on with the totem up: sized anew, as at a login or a theme pick.)
			r:Set("ufShape", "game")
			local game = LeafLook(r, "the game's portrait, a totem down")
			r:Set("ufShape", "petal")
			LeafLook(r, "Leaf picked with the totem up")
			again = Moved(before, LeafBoxes())
			r:Verdict(again == nil, "nor picked with the totem already up: " .. tostring(again))
			r:Set("ufShape", "circle")
			local circle = LeafLook(r, "Circle, a totem down")
			ns.ApplyStyleTheme("glade", true)
			LeafLook(r, "Moonlit Glade (Leaf), a totem down")
			r:Log(("a timer's icon into the portrait's square: Leaf %s, Circle %s, the game's %s"):format(
				tostring(deep), tostring(circle), tostring(game)))
			r:Verdict(deep ~= nil and deep <= 0, "the timers clear of the Leaf: " .. tostring(deep))
		end },
	},
	putBack = function(extra)
		if type(extra.themeKept) == "table" and not InCombatLockdown() then ns.RestoreStyleSnapshot(extra.themeKept) end
		if extra.cine ~= nil and (ns.IsCineModeOn() == true) ~= extra.cine then _G.Cinematic_ToggleCineMode() end
		ns.BumpSettings()
	end,
})
