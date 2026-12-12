-- /cine debug totemtimers: the totem timers' own Show in row (Unit Frames,
-- 2026-12-12; ledger Tools/tests/totemtimers.md). On a shaman, out of a fight:
-- put one totem down when asked, the rest is hands off.
--   1 follow   the row as it starts: CineMode hides the portrait, the timers with it
--   2 ownup    its own settings, Always: the timers up, the portrait gone
--   3 owngone  its own, not shown, the Player frame Always: only the timers gone
--   4 back     following the Player frame again: both up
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

ns.TestKit.Define({
	name = "totemtimers",
	key = "totemTimersTest",
	title = "Totem timers' own row",
	about = "The totem timers with the portrait, then apart from it, in CineMode",
	needs = "A shaman, out of a fight; put one totem down when asked",
	gamepad = false,
	cineMode = true, -- (what the rows are for: the run turns it on itself)
	files = { "Frames.lua", "UI/GridRows.lua" },
	settings = { "cineShow", "frameRules", "rowFollow", "rowHiddenAlpha", "showInUnits", "portraitWhenNotFull",
		"hiddenAlpha", "mouseover" },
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
	},
	putBack = function(extra)
		if extra.cine ~= nil and (ns.IsCineModeOn() == true) ~= extra.cine then _G.Cinematic_ToggleCineMode() end
		ns.BumpSettings()
	end,
})
