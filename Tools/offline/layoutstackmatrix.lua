-- The Cinematic layout's lift (Profiles/Layouts.lua, ns.LayoutStack's block): the game's stack of the cast bar,
-- cooldown rows, Tracked Buffs and swing timers raised over our bars. A stand-in of the game's own placing
-- (UIParentPanelManager.lua's ManageBottomFrameContainer, EditModeUtil.lua's count, ManagedFrameSystem.lua's
-- order), checked first against what was measured in game without the lift (queues qe0e0, qeb51), then every
-- state: ours / another layout, bar 2 ours / the game's, both settings on / off, the pet and stance bars long /
-- short, in and out of a fight with the stack locked or not, switches, Edit Mode, /reload, an old saved copy, a
-- frame the player moved, the UI faded or hidden, a vehicle, Frames follow you, another addon, the other clients.
-- What it can't say: whether the game locks the stack in a fight, or taints. That's the in-game run's.
--   python -I Tools/offline/run.py Tools/offline/layoutstackmatrix.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails, checks = 0, 0
local function Check(name, ok, detail)
	checks = checks + 1
	if not ok then fails = fails + 1 end
	if not ok or os.getenv("SHOW") then
		print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
	end
end
local Game = dofile("Tools/offline/layoutstackgame.lua")
local function Near(a, b) return a and math.abs(a - b) < 0.6 end
-- Nothing in the stack over a shown bar.
local function Clear(g)
	for _, name in ipairs({ "UtilityCooldownViewer", "EssentialCooldownViewer", "BuffIconCooldownViewer", "SwingTimerMainHandFrame",
		"PlayerCastingBarFrame" }) do
		local f = g.frames[name]
		if f.up and f.default then
			local l, b, r, t = f:Edges()
			for _, bar in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "StanceBar", "PetActionBar",
				"PossessActionBar", "MultiCastActionBarFrame" }) do
				local other = g.frames[bar]
				local bl, bb, br, bt = other:Edges()
				if bar == "MultiCastActionBarFrame" and bl then br = bl + g.totemsEnd end -- (by its buttons)
				if other.up and l < br and r > bl and b < bt and t > bb then return false, name .. " over " .. bar end
			end
		end
	end
	return true
end

-- The stand-in against the game, no lift: another layout's name on our places.
local g = Game()
local unlifted = { name = "Cinematic probe", design = true }
g.Apply(unlifted)
local _, b1, _, t1 = g.frames.MainActionBar:Edges()
local _, b2, _, t2 = g.frames.MultiBarBottomLeft:Edges()
local pl, pb, pr, pt = g.frames.PetActionBar:Edges()
Check("stand-in: bar 1 42-87, bar 2 89-134 as measured", Near(b1, 42) and Near(t1, 87) and Near(b2, 89) and Near(t2, 134),
	("%s-%s %s-%s"):format(b1, t1, b2, t2))
Check("stand-in: the pet bar 538-856 across, 138-168 up as measured", Near(pl, 538) and Near(pr, 856) and Near(pb, 138) and Near(pt, 168),
	("%s-%s %s-%s"):format(pl, pr, pb, pt))
Check("stand-in, both on: the cast bar 255 as measured (qe0e0)", math.abs(g.Cast() - 255) <= 2, g.Cast())
g.Settings(false, false)
Check("stand-in, both off: the cast bar 43 as measured (qeb51)", Near(g.Cast(), 43), g.Cast())
Check("not our layout: nothing written", g.writes == 0, g.writes)

-- Sapo-Sham as run qcd00 had it (its rows' sizes), the stack then 186 up for the totem bar: 42 lower now.
g = Game()
for name, size in pairs({ UtilityCooldownViewer = { 58, 30 }, EssentialCooldownViewer = { 146, 50 }, BuffIconCooldownViewer = { 286, 40 } }) do
	g.frames[name].w, g.frames[name].h = size[1], size[2]
end
g.Apply(g.ours)
g.Bar("MultiCastActionBarFrame", true)
Check("Sapo-Sham, both on: the stack 144, the cast bar 336", Near(g.Bottom(), 144) and Near(g.Cast(), 378 - 42) and Clear(g), g.Cast())
g.Settings(false, false)
Check("Sapo-Sham, both off: the cast bar 152", Near(g.Bottom(), 144) and Near(g.Cast(), 194 - 42) and Clear(g), g.Cast())

-- Ours, every mix of the two settings and the bar above bar 2.
local BESIDE = {
	{ "none", false, nil, 144 }, { "pet, 10 buttons", "PetActionBar", 318, 178 }, { "stance, 3", "StanceBar", 96, 144 },
	{ "stance, 5", "StanceBar", 160, 144 }, { "stance, 10", "StanceBar", 318, 178 },
	{ "possess, 2", "PossessActionBar", 62, 144 },
	-- (Sapo-Sham's, run qcd00: 5 buttons to 723, nothing of the stack over them.)
	{ "totems, 3 known", "MultiCastActionBarFrame", 230, 144 },
	-- (6 buttons, to 761: under a swing timer's end, 747, only when nothing holds the timer higher.)
	{ "totems, 4 known", "MultiCastActionBarFrame", 230, 144, 186, 4 },
}
for _, both in ipairs({ { true, true }, { true, false }, { false, true }, { false, false } }) do
	for _, beside in ipairs(BESIDE) do
		g = Game()
		g.Apply(g.ours)
		g.Settings(both[1], both[2])
		local label = ("ours, cooldowns %s, swing timer %s, %s"):format(tostring(both[1]), tostring(both[2]), beside[1])
		if beside[6] then g.Totems(beside[6], true) end
		if beside[2] then g.Bar(beside[2], true, beside[3]) end
		local want = beside[5] and both[2] and not both[1] and beside[5] or beside[4]
		Check(label .. ": the stack's bottom", Near(g.Bottom(), want), g.Bottom())
		-- (A cast, a Tracked Buff, a fight: nothing jumps.)
		g.frames.PlayerCastingBarFrame:Turn(false) g.Layout()
		g.frames.PlayerCastingBarFrame:Turn(true) g.Layout()
		g.fight = true g.Manage()
		Check(label .. ": the same through a cast and a fight", Near(g.Bottom(), want), g.Bottom())
		g.fight = false
		Check(label .. ": nothing over a bar", Clear(g))
		if beside[2] then
			g.Bar(beside[2], false)
			Check(label .. ", gone again: down", Near(g.Bottom(), 144), g.Bottom())
		end
	end
end
g = Game() g.Apply(g.ours)
print(("the cast bar's bottom: both on %d"):format(g.Cast() + 0.5))
g.Settings(false, false)
print(("the cast bar's bottom: both off %d"):format(g.Cast() + 0.5))
-- (Frames coming and going lay the stack out again, the stack itself not placed: it holds.)
for _ = 1, 20 do g.Settings(true, true) g.Settings(false, true) g.Settings(false, false) end
Check("60 shows and hides in the stack: not moved", Near(g.Bottom(), 144) and g.writes == 1, g.writes)
for _ = 1, 20 do g.Manage() end
Check("20 of the game's placings: one write of ours each", g.writes == 21 and Near(g.Bottom(), 144), g.writes)

-- Bar 2 in the game's place; switches; Edit Mode.
g = Game()
g.Apply({ name = "Cinematic", design = true, bar2 = "game" })
Check("ours, bar 2 in the game's place: the game's 129, nothing written", Near(g.Bottom(), 129) and g.writes == 0, g.Bottom())
g.Apply(g.ours)
Check("bar 2 ours again", Near(g.Bottom(), 144), g.Bottom())
g.Apply({ name = "Modern" })
Check("switched to Modern: the game's own, no offset left", Near(g.Bottom(), 129) and g.stack:GetNumPoints() == 1, g.Bottom())
g.Apply({ name = "Mine", design = true })
Check("your own layout with bar 2 moved: the game's own 35", Near(g.Bottom(), 35), g.Bottom())
g.Apply(g.ours)
g.manager.overrideLayoutInfo = {}
g.Manage()
Check("the game's override layout up: the game's own", Near(g.Bottom(), 35), g.Bottom())
g.manager.overrideLayoutInfo = nil
g.Manage()
Check("... gone: lifted again", Near(g.Bottom(), 144), g.Bottom())
for _, name in ipairs({ "Retail Inspired", "CINE_FOREVER_RETAIL_LAYOUT" }) do
	g = Game()
	g.Apply({ name = name, design = true })
	Check("under its name " .. name .. ": lifted", Near(g.Bottom(), 144), g.Bottom())
end
for _, name in ipairs({ "Shoulder Cam", "Personal Resource Centered", "Follow HUD" }) do
	g = Game()
	g.Apply({ name = name, design = true })
	Check("our old layout " .. name .. ": left as it was", Near(g.Bottom(), 35) and g.writes == 0, g.Bottom())
end
g = Game({ db = { cinematicLayoutV1 = false } })
C_EditMode = { GetLayouts = function() return { activeLayout = 1, layouts = {} } end }
g.Apply({ name = "Cinematic", design = true })
Check("a layout you named Cinematic yourself (not ours by its frames): left", Near(g.Bottom(), 35) and g.writes == 0, g.Bottom())

-- An old saved copy (before 2026-12-13): its cast bar and the rest placed, so out of the stack.
g = Game()
local two = g.frames.MultiBarBottomLeft
g.Apply({ name = "Cinematic", design = true, moved = { PlayerCastingBarFrame = { "BOTTOM", two, "TOP", 141, 282 },
	SwingTimerMainHandFrame = { "BOTTOM", two, "TOP", 141, 40 }, UtilityCooldownViewer = { "BOTTOM", two, "TOP", 141, 80 },
	EssentialCooldownViewer = { "BOTTOM", two, "TOP", 141, 140 }, BuffIconCooldownViewer = { "BOTTOM", two, "TOP", 141, 300 } } })
Check("an old saved copy: its cast bar where it was (416)", Near(g.Cast(), 416), g.Cast())
g.Bar("PetActionBar", true)
Check("... with a pet too", Near(g.Cast(), 416), g.Cast())
g = Game()
g.Apply({ name = "Cinematic", design = true, moved = { PlayerCastingBarFrame = { "CENTER", UIParent, "CENTER", 0, -200 } } })
Check("the cast bar moved in Edit Mode: where you put it, the rest lifted", Near(g.Cast(), 394.5) and Near(g.Bottom(), 144), g.Cast())
-- A bar the player moved up the screen, or off to a side.
g = Game()
g.Apply({ name = "Cinematic", design = true, moved = { MultiBarBottomLeft = { "BOTTOM", UIParent, "BOTTOM", 0, 700 } } })
Check("bar 2 moved up the screen: over the bars still down there", Near(g.Bottom(), 144), g.Bottom())
g.frames.MultiBarBottomRight.up = false
g.Manage()
Check("... and bar 3 off: over bar 1", Near(g.Bottom(), 97), g.Bottom())

-- Fights.
for _, locked in ipairs({ false, true }) do
	local label = locked and "the stack locked in fights" or "the stack free in fights"
	g = Game({ locked = locked })
	g.Apply(g.ours)
	Check(label .. ": lifted before one", Near(g.Bottom(), 144), g.Bottom())
	g.fight = true
	g.Settings(true, true) g.Settings(false, false)
	Check(label .. ": holds through a fight the game doesn't place it in", Near(g.Bottom(), 144), g.Bottom())
	for _ = 1, 3 do g.Manage() end
	Check(label .. ": placed by the game in the fight", Near(g.Bottom(), locked and 35 or 144), g.Bottom())
	Check(label .. ": nothing of ours refused", g.blocked == 0, g.blocked)
	g.fight = false
	g.wow.Fire("PLAYER_REGEN_ENABLED")
	Check(label .. ": lifted after it", Near(g.Bottom(), 144), g.Bottom())
	g.fight = true
	g.Manage()
	g.fight = false
	g.manager.layoutInfo.layouts[1].layoutName = "Modern"
	g.wow.Fire("PLAYER_REGEN_ENABLED")
	if locked then Check(label .. ": another layout by the fight's end: the game's", Near(g.Bottom(), 35), g.Bottom()) end
end

-- The UI faded (alpha only), hidden (Alt+Z), the bars taken by another addon, a vehicle.
g = Game() g.Apply(g.ours)
local writes = g.writes
for _, f in pairs(g.frames) do f.alpha = 0 end
g.Manage()
Check("the bars faded: the same height", Near(g.Bottom(), 144) and g.writes == writes + 1, g.Bottom())
g.uiUp = false
g.Manage()
Check("the whole UI hidden: kept up", Near(g.Bottom(), 144), g.Bottom())
g.uiUp = true
g.Manage()
Check("... and back", Near(g.Bottom(), 144), g.Bottom())
for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight" }) do g.frames[name].away = true end
g.Manage()
Check("another addon has put the bars away: the game's", Near(g.Bottom(), 35), g.Bottom())
g = Game() g.Apply(g.ours)
for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight" }) do g.frames[name].up = false end
g.Bar("OverrideActionBar", true)
Check("in a vehicle: the game's own count", Near(g.Bottom(), 125), g.Bottom())
for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight" }) do g.frames[name].up = true end
g.Bar("OverrideActionBar", false)
Check("... out of it: lifted", Near(g.Bottom(), 144), g.Bottom())

-- Frames follow you: the stack slides over a short stance bar too. Ticked and unticked.
g = Game({ db = { shoulderCam = true, shoulderCamFrames = true } })
g.wow.Fire("PLAYER_ENTERING_WORLD", true, false)
g.Apply(g.ours)
Check("Frames follow you, no bar beside it", Near(g.Bottom(), 144), g.Bottom())
g.Bar("StanceBar", true, 96)
Check("Frames follow you, a short stance bar: over it", Near(g.Bottom(), 178), g.Bottom())
writes = g.writes
for _ = 1, 50 do g.ns.ApplyShoulderCam() end
Check("the camera easing: nothing written", g.writes == writes, g.writes - writes)
g.ns.db.shoulderCamFrames = false
g.ns.ApplyShoulderCam()
Check("unticked: down at once", Near(g.Bottom(), 144), g.Bottom())
g.ns.db.shoulderCamFrames = true
g.ns.ApplyShoulderCam()
Check("ticked: up at once", Near(g.Bottom(), 178), g.Bottom())
g.ns.db.shoulderCamFollowUtility, g.ns.db.shoulderCamFollowEssential, g.ns.db.shoulderCamFollowBuffIcons = false, false, false
g.ns.db.shoulderCamFollowCast, g.ns.db.shoulderCamFollowSwing = false, false
g.ns.ApplyShoulderCam()
Check("ticked, none of the stack's frames picked to slide: down", Near(g.Bottom(), 144), g.Bottom())
g.ns.db.shoulderCamFollowCast = true
g.ns.ApplyShoulderCam()
Check("the cast bar picked: up", Near(g.Bottom(), 178), g.Bottom())
g.Bar("StanceBar", false)
g.Bar("MultiCastActionBarFrame", true)
Check("Frames follow you, a totem bar: over it", Near(g.Bottom(), 186), g.Bottom())
-- A swing timer set wider reaches over a short stance bar, only with no cooldown row holding it higher.
g = Game() g.frames.SwingTimerMainHandFrame.w = 852
g.Apply(g.ours)
g.Bar("StanceBar", true, 96)
Check("a swing timer 852 wide over the cooldown rows, a short stance bar: clear as it is", Near(g.Bottom(), 144) and Clear(g), g.Bottom())
g.Settings(false, true)
Check("... the Cooldown Manager off: over it at once", Near(g.Bottom(), 178) and Clear(g), g.Bottom())
g.Settings(false, false)
Check("... the swing timer off too: down at once", Near(g.Bottom(), 144) and Clear(g), g.Bottom())
g.Settings(true, true)
Check("... both on again", Near(g.Bottom(), 144) and Clear(g), g.Bottom())
-- The cooldown rows only in fights: the timer can sit low, so it counts all the time: no jump as one starts.
g = Game()
for _, name in ipairs({ "UtilityCooldownViewer", "EssentialCooldownViewer", "BuffIconCooldownViewer" }) do g.frames[name].visibleSetting = 1 end
g.Apply(g.ours)
g.Totems(4, true)
g.Bar("MultiCastActionBarFrame", true)
for _, up in ipairs({ false, true, false }) do
	for _, name in ipairs({ "UtilityCooldownViewer", "EssentialCooldownViewer", "BuffIconCooldownViewer" }) do g.frames[name]:Turn(up) end
	g.Layout() g.Manage()
	Check("cooldown rows in fights only, " .. (up and "in one" or "out of one") .. ": the same", Near(g.Bottom(), 186) and Clear(g), g.Bottom())
end
-- The bottom row moved in Edit Mode, or made small: the next one holds the timer up, or doesn't.
g = Game()
g.Apply({ name = "Cinematic", design = true, moved = { UtilityCooldownViewer = { "CENTER", UIParent, "CENTER", 0, 0 } } })
g.Totems(4, true) g.Bar("MultiCastActionBarFrame", true)
Check("the bottom row moved away: the next holds the timer up", Near(g.Bottom(), 144) and Clear(g), g.Bottom())
g = Game() g.frames.UtilityCooldownViewer.h, g.frames.EssentialCooldownViewer.h = 5, 5
g.frames.UtilityCooldownViewer.w = 60
g.Apply(g.ours)
g.Totems(4, true) g.Bar("MultiCastActionBarFrame", true)
Check("the rows made tiny: the timer is low, over the totems", Near(g.Bottom(), 186) and Clear(g), g.Bottom())
-- The bottom row wide enough to reach over the totems itself.
g = Game() g.frames.UtilityCooldownViewer.w = 500
g.Apply(g.ours) g.Bar("MultiCastActionBarFrame", true)
Check("a bottom row 500 wide: over the totems", Near(g.Bottom(), 186) and Clear(g), g.Bottom())
-- A fourth totem learned, the swing timer on alone: up with it.
g = Game() g.Apply(g.ours) g.Settings(false, true) g.Bar("MultiCastActionBarFrame", true)
Check("swing timer alone, 3 totems: down", Near(g.Bottom(), 144) and Clear(g), g.Bottom())
g.Totems(4, true)
Check("... a fourth learned: up", Near(g.Bottom(), 186) and Clear(g), g.Bottom())

-- Logging in with the stack already placed, or not at all yet.
g = Game({ placedFirst = function(_, stack) stack:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 35) end })
g.writes = 0
g.manager.layoutInfo = { activeLayout = 1, layouts = { { layoutName = "Cinematic", systems = {} } } }
for name, at in pairs({ MainActionBar = 42, MultiBarBottomLeft = 89, MultiBarBottomRight = 42 }) do
	g.frames[name]:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, at)
	g.frames[name].default = false
end
g.wow.Fire("PLAYER_ENTERING_WORLD", false, true)
Check("placed before our file: lifted as you log in", Near(g.Bottom(), 144), g.Bottom())
g.wow.Fire("PLAYER_ENTERING_WORLD", false, false)
Check("... once", g.writes == 1, g.writes)
g = Game()
g.wow.Fire("PLAYER_ENTERING_WORLD", true, false)
Check("not placed yet: left", g.stack:GetNumPoints() == 0 and g.writes == 0)
-- Another addon's own place for it.
g = Game() g.Apply(g.ours)
g.stack:ClearAllPoints()
g.stack:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
g.wow.Fire("PLAYER_REGEN_ENABLED")
Check("put elsewhere by another addon: left there", g.stack:GetNumPoints() == 1 and g.stack:GetPoint(1) == "CENTER")

-- The other clients, and one without the stack.
g = Game({ client = "retail" })
g.Apply({ name = "Cinematic", design = true })
Check("retail: nothing written", g.writes == 0 and Near(g.Bottom(), 35), g.writes)
Check("no such stack: loads", pcall(Game, { container = false }))
-- luacheck: pop
print(("%d checks, %s"):format(checks, fails == 0 and "ALL PASS" or (fails .. " FAIL")))
os.exit(fails == 0 and 0 or 1)
