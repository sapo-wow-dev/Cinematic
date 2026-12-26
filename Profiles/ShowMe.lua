-- Cinematic: Show me, the welcome window's Customize choices tried for a few
-- seconds (and the Profiles page's, the same panel: Welcome.lua). A choice
-- with something to see has a demo: the letterbox and tint, a camera, a
-- Vision's test. One runs at a time; its button says Stop while it does.
--
-- ns.ShowMeFor(slot, choice): the demo key for a choice, or nil.
-- ns.ShowMe(key, hideFrame, force): start it (again: stop). A camera demo
--   fades hideFrame to FADED_ALPHA while the camera moves, and lets clicks
--   and camera drags through it to the world; as it was after. force: a
--   Vision's test with its switch off (the levels page's See it first row).
--   ns.ShowMe(key, hideFrame, force, seconds, fadeAll): fadeAll, every demo
--   fades hideFrame (WoW Forever's new welcome window); "hide": all the way out
--   (the Atmosphere list's: a faint window still covered what they show).
-- ns.ShowMeRunning(key), ns.ShowMeBlocked(key) (why it can't run now, or
-- nil), ns.StopShowMe(), ns.ShowMeListen(fn) (fn runs when one starts or
-- stops), ns.ShowMeInProfile(key, profile) (whether a profile has that look),
-- ns.ShowMeWhen(key, profile) (when it shows there: the row's tags).
--
-- The effects demos set ns.effectsDemo, which Core.lua's effects step reads
-- in place of the effects' own Show in rows (Effects.lua's letterbox shows
-- for it with its setting off, too). The camera demos are a slow orbit of
-- their own (below), not one of Cinematic's cameras: those need their own
-- moment (standing still a while, a campfire), and Cinematic switched on.
local _, ns = ...
local CreateFrame = ns.TimedFile("Profiles/ShowMe.lua")
local L = ns.L

local ALL_EFFECTS = { letterbox = true, tint = true, vignette = true, weather = true }

-- Fading UI: the UI fades out as CineMode fades it, holds, and comes back.
-- With a level picked, its own CineMode's fade: the frames pass told it's
-- CineMode (ns.fadeDemo, Core.lua), so each frame goes as that level's Show
-- in rows and fade times have it (not mouseover: the mouse is on the window,
-- over the bars, Frames.lua). Before one's picked
-- nothing's looked after (Profiles.lua's OFF_UNTIL_PICKED), and on a level
-- that fades nothing (Blank Slate) there's nothing to see: then the whole UI
-- fades, UIParent's alpha, the welcome window kept out of it. Not in a fight
-- (and stopped as one starts, before the lock: UIParent's alpha put back).
local FADE_HOLD = 5   -- seconds from the start until the UI comes back
local WHOLE_FADE = 0.8 -- seconds the whole UI takes to fade, each way
local SHOW_HOLD = 3    -- with CineMode's UI hidden already: seconds it's back before fading again
local fadeFrame = CreateFrame("Frame")
local fade -- { startAt, whole, window, ignored, alpha, back }

local function StopFade()
	local was = fade
	if not was then return end
	fade = nil
	ns.SetOnUpdate(fadeFrame, nil)
	fadeFrame:UnregisterEvent("PLAYER_REGEN_DISABLED")
	if ns.fadeDemo then
		ns.fadeDemo = nil
		ns.framesWake = "fade demo" -- (the frames' pass at once: Core.lua)
	end
	if was.whole then
		UIParent:SetAlpha(was.alpha)
		if was.window then was.window:SetIgnoreParentAlpha(was.ignored) end
		for frame, ignored in pairs(was.kept or {}) do frame:SetIgnoreParentAlpha(ignored) end
	end
end

local function FadeStep()
	local t = GetTime() - fade.startAt
	if not fade.whole then
		if t >= fade.hold then
			-- (back as CineMode would bring it: the demo goes on a moment, the window faded)
			ns.fadeDemo = nil
			ns.framesWake = "fade demo"
			ns.SetOnUpdate(fadeFrame, nil)
		end
		return
	end
	local hold = fade.hold
	local p = t >= hold and math.min(1, (t - hold) / WHOLE_FADE) or math.max(0, 1 - t / WHOLE_FADE)
	UIParent:SetAlpha(fade.alpha * p * p * (3 - 2 * p))
	if t >= hold + WHOLE_FADE then ns.SetOnUpdate(fadeFrame, nil) end
end

-- hold: seconds until the UI comes back (FADE_HOLD). keep: frames of ours on
-- UIParent kept out of the whole UI's fade, as the window is (Death Vision's
-- screen, which the fade took with the rest). flip: the Auto-hide UI demo's,
-- the UI shown and faded again when CineMode has it hidden already (Death
-- Vision's keeps it hidden).
local function StartFade(window, hold, keep, flip)
	StopFade()
	local whole = not ns.ProfileChosen() or not (ns.AnyFramePageOn and ns.AnyFramePageOn())
	-- (the window kept out of the whole UI's fade: a client without the call, none)
	if whole and not (window and window.SetIgnoreParentAlpha) then error("can't fade the UI here") end
	fade = { startAt = GetTime(), whole = whole, alpha = UIParent:GetAlpha(), hold = hold or FADE_HOLD }
	if whole then
		fade.window, fade.ignored = window, window:IsIgnoringParentAlpha()
		window:SetIgnoreParentAlpha(true)
		fade.kept = {}
		for _, frame in ipairs(keep or {}) do
			if frame.SetIgnoreParentAlpha then
				fade.kept[frame] = frame:IsIgnoringParentAlpha()
				frame:SetIgnoreParentAlpha(true)
			end
		end
	else
		-- (CineMode on, the UI hidden already: fading it showed nothing, the
		-- user 2026-12-07. Then the other way: back as out of CineMode for
		-- SHOW_HOLD, then CineMode fades it away again, its own fade times.)
		local hidden = flip and ns.lastCinematic and true or false
		if hidden then fade.hold = SHOW_HOLD end
		fade.shown = hidden
		ns.fadeDemo = hidden and "show" or true
		ns.framesWake = "fade demo"
		if ns.WakeTickLook then ns.WakeTickLook("fade demo") end -- (the tick's full pace, ns.Pace)
	end
	fadeFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
	ns.SetOnUpdate(fadeFrame, FadeStep)
end
fadeFrame:SetScript("OnEvent", function() ns.StopShowMe() end)

-- Mouseover: the UI faded as CineMode fades it, then one mouseover group
-- back as if you'd pointed at where it lives (a pointer drawn there), then
-- faded again. The frames pass's profile preview does the showing (Core.lua,
-- Frames.lua: ns.previewRows, just those rows up, the rest faded), so it's
-- your level's own frames and fade times. The Action bars group, else the
-- first with members. Only where your frames are looked after: a level that
-- fades nothing (Blank Slate) has nothing to bring back.
local HOVER_FADE, HOVER_SHOW, HOVER_AFTER = 2.5, 3.5, 2 -- seconds: faded, the group up, faded again
local hoverFrame = CreateFrame("Frame")
local hoverDemo -- { startAt, rows, pointer, phase }
-- (The Unit Frames row's eye: your Player group and your Target and focus group
-- up together, by their presets, 2026-12-18; the Action Bars row's eye and the
-- shelf's tile: the Action bars group, below.)
local UNIT_PRESETS = { player = true, target = true }
local MockShow, MockSpot -- (the mock party's: below, after Heal Vision's tiles)
local function HoverGroupRows(presets)
	local groups = ns.GetHoverGroups and ns.GetHoverGroups() or {}
	if presets then
		local rows, any = {}, nil
		for _, group in ipairs(groups) do
			if not group.off and group.members and presets[group.preset] then
				for _, key in ipairs(group.members) do rows[key] = true any = group end
			end
		end
		return any and rows, any
	end
	local pick, first
	for _, group in ipairs(groups) do
		if not group.off and group.members and #group.members > 0 then
			first = first or group
			for _, key in ipairs(group.members) do
				if key == "mainbar" then pick = pick or group end
			end
		end
	end
	pick = pick or first
	if not pick then return nil end
	local rows = {}
	for _, key in ipairs(pick.members) do rows[key] = true end
	return rows, pick
end
-- Where to point: the main action bar's middle if it's in the group, else
-- the group's first shown frame (in UIParent's units), and its name.
-- (2026-11-20: the first shown frame could be the XP bar or the bags; no
-- pointer was seen on the bar.)
-- (The Buffs row: BuffFrame is a wide container, its middle is no buff: the pointer goes to the first
-- icon shown. 2026-12-18, q8a9e's shot. One function made once, nothing per call.)
local firstIcon
local function PickIcon(button)
	if not firstIcon and button.IsShown and button:IsShown() then firstIcon = button end
end
local function HoverSpot(rows)
	local best
	for _, entry in ipairs(ns.managed or {}) do
		local frame = entry.frame
		if entry.row == "buffs" and rows[entry.row] and ns.ForEachBuffIcon then
			firstIcon = nil
			ns.ForEachBuffIcon(PickIcon)
			frame = firstIcon -- (none shown: this entry gives no spot)
		end
		if rows[entry.row] and frame and frame.GetCenter and ns.Reachable(frame)
			and ns.Flag(frame:IsVisible()) then
			local x, y = frame:GetCenter()
			if type(x) == "number" and type(y) == "number" and not (issecretvalue and issecretvalue(x)) then
				local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
				local spot = { x * scale, y * scale, entry.name or tostring(entry.row) }
				if entry.row == "mainbar" or entry.row == "player" then return spot[1], spot[2], spot[3] end
				best = best or spot
			end
		end
	end
	if best then return best[1], best[2], best[3] end
end
local function StopHoverDemo()
	local was = hoverDemo
	if not was then return end
	hoverDemo = nil
	ns.SetOnUpdate(hoverFrame, nil)
	if was.pointer then was.pointer:Hide() end
	if was.mock then MockShow(false) end
	ns.previewRows = nil
	ns.framesWake = "mouseover demo"
end
local NO_ROWS = {}
local function HoverStep()
	local d = hoverDemo
	local t = GetTime() - d.startAt
	local phase = t < HOVER_FADE and 1 or t < HOVER_FADE + HOVER_SHOW and 2 or 3
	-- (kept on: the frames pass drops a preview at its time, Core.lua)
	ns.previewUntil = GetTime() + 1
	if phase ~= d.phase then
		d.phase = phase
		ns.previewRows = phase == 2 and d.rows or NO_ROWS
		ns.framesWake = "mouseover demo"
		if d.mock then MockShow(phase == 2) end
		if d.pointer then
			local x, y, name
			if d.mock then x, y, name = MockSpot() else x, y, name = HoverSpot(d.rows) end
			d.spot = x and ("%s at %.0f, %.0f"):format(tostring(name), x, y) or "none found"
			if phase == 2 and x then
				d.pointer:ClearAllPoints()
				d.pointer:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
				d.pointer:Show()
			else
				d.pointer:Hide()
			end
		end
	end
	if t >= HOVER_FADE + HOVER_SHOW + HOVER_AFTER then
		ns.previewRows = nil
		ns.framesWake = "mouseover demo"
		ns.SetOnUpdate(hoverFrame, nil)
	end
end
local hoverPointer
-- (For the shelf's test: its phase (1 faded, 2 the group up, 3 faded again) and the pointer up.)
function ns.MouseoverDemoState()
	local art = hoverPointer and hoverPointer.art
	return hoverDemo and hoverDemo.phase, hoverPointer ~= nil and hoverPointer:IsShown(),
		hoverDemo and hoverDemo.spot, art and tostring(art:GetTexture()),
		hoverPointer and hoverPointer:GetLeft() and ("%.0f, %.0f, strata %s, alpha %.2f"):format(hoverPointer:GetLeft(),
			hoverPointer:GetTop(), hoverPointer:GetFrameStrata(), hoverPointer:GetEffectiveAlpha()) or nil
end
function ns.MouseoverPointer() return hoverPointer end -- (the tests': the pointer's frame)
local function StartHoverDemo(presets, mockOK)
	StopHoverDemo()
	local rows = HoverGroupRows(presets)
	-- (mockOK, the Party & Raid row: not in a group (frames of an empty raid are "visible", q8a9e), so the
	-- demo's own five, as Heal Vision's, come up where the game's party frames go.)
	local mock = mockOK and not (IsInGroup and IsInGroup() and rows and HoverSpot(rows)) or nil
	if mock then rows = NO_ROWS end
	if not rows then error("no mouseover group") end
	if not hoverPointer then
		-- (A pointer of its own, not the mouse: drawn over the faded frames,
		-- out of UIParent's way.)
		hoverPointer = CreateFrame("Frame", nil, UIParent)
		hoverPointer:SetFrameStrata("TOOLTIP")
		hoverPointer:SetSize(32, 32)
		local art = hoverPointer:CreateTexture(nil, "OVERLAY")
		art:SetAllPoints()
		art:SetTexture("Interface\\Cursor\\Point")
		hoverPointer.art = art
		hoverPointer:Hide()
	end
	hoverDemo = { startAt = GetTime(), rows = rows, pointer = hoverPointer, mock = mock }
	if ns.WakeTickLook then ns.WakeTickLook("mouseover demo") end -- (the tick's full pace, ns.Pace)
	ns.SetOnUpdate(hoverFrame, HoverStep)
	HoverStep()
end

-- The Interface > Combat rows' eyes (2026-12-18, the user: a demo for each, like the Unit Frames
-- one): the same demo, each with its own row's groups by preset. none: what to say when
-- nothing of it is on the screen (a key of L). mock: Party & Raid, the demo's own party
-- when you have none. Unit Frames and Action Bars keep mouseoverUnits and mouseover, above.
local ROW_HOVER = {
	mouseoverPrd = { presets = { prd = true }, none = "Your Personal Resource Display isn't on screen: turn it on in the game's settings." },
	mouseoverParty = { presets = { party = true, raid = true }, mock = true },
	mouseoverGamepad = { presets = { gamepad = true }, none = "Gamepad frames show only in gamepad mode." },
	mouseoverBuffs = { presets = { buffs = true }, none = "None of your buffs are on screen." },
}
local function HoverBlocked(def)
	if not (ns.ProfileChosen() and ns.AnyFramePageOn and ns.AnyFramePageOn()) then
		return L["It brings back a faded frame: pick a level that fades your UI."]
	end
	if def.mock then return nil end
	local rows = HoverGroupRows(def.presets)
	if not rows then return L["No Mouseover group holds this."] end
	if not HoverSpot(rows) then return L[def.none] end
end

-- Heal Vision: it works on the game's party and raid frames, which aren't
-- there with no group, so a party of five of its own, drawn where the game's
-- party frames go: all at full health, then Heal Vision fading them away
-- (full: nothing to heal), one taking hits and coming back as their health
-- drops, healed, and fading again. A picture of what it does, not the
-- feature itself (Visions/HealVisionFrames.lua). Lore names, the user's pick
-- 2026-12-08 (as Roll Vision's and the unit frame preview's): a real party,
-- a tank, a healer and three damage dealers ("theres no tank in here").
local HEAL_PARTY = { { "Varian", "WARRIOR" }, { "Anduin", "PRIEST" }, { "Thrall", "SHAMAN" },
	{ "Sylvanas", "HUNTER" }, { "Jaina", "MAGE" } }
local HEAL_HURT = 1 -- the one who takes the hits: the tank
-- (seconds: faded from, hits from, hits to, healed from, healed to, end)
local HEAL_FADE, HEAL_HIT, HEAL_LOW, HEAL_UP, HEAL_FULL, HEAL_END = 1.5, 3.2, 4.4, 6.6, 7.8, 10
local HEAL_GONE = 0.06 -- a faded frame's alpha (Heal Vision's hidden)
-- One or two of the damage dealers, picked at random each play, take a
-- smaller hit too, at a random moment, and are healed (the user 2026-12-08:
-- not just the tank). Each: hit from 2-5 s, falling for HEAL_DPS_FALL to a
-- random low, healed 1-1.8 s later over HEAL_DPS_RISE: full again by 8.2 s,
-- faded before the demo ends.
local HEAL_DPS = { 3, 4, 5 }
local HEAL_DPS_FALL, HEAL_DPS_RISE = 0.6, 0.8
local healFrame
local healDemo -- { startAt, tiles, hits = { [member] = { at, low, up } } }
local function HealTiles()
	if healFrame then return healFrame.tiles end
	healFrame = CreateFrame("Frame", nil, UIParent)
	healFrame:SetSize(120, #HEAL_PARTY * 44)
	healFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24, -220)
	healFrame:SetFrameStrata("MEDIUM")
	healFrame.tiles = {}
	for i, member in ipairs(HEAL_PARTY) do
		local tile = CreateFrame("Frame", nil, healFrame)
		tile:SetSize(120, 40)
		tile:SetPoint("TOPLEFT", 0, -(i - 1) * 44)
		local ground = tile:CreateTexture(nil, "BACKGROUND")
		ground:SetAllPoints()
		ground:SetColorTexture(0, 0, 0, 0.8)
		tile.health = CreateFrame("StatusBar", nil, tile)
		tile.health:SetPoint("TOPLEFT", 1, -1)
		tile.health:SetPoint("BOTTOMRIGHT", -1, 1)
		tile.health:SetStatusBarTexture("Interface\\RaidFrame\\Raid-Bar-Hp-Fill")
		tile.health:SetMinMaxValues(0, 1)
		local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[member[2]]
		tile.health:SetStatusBarColor(color and color.r or 0, color and color.g or 0.8, color and color.b or 0)
		tile.name = tile.health:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		tile.name:SetPoint("TOPLEFT", 5, -4)
		tile.name:SetText(L[member[1]])
		healFrame.tiles[i] = tile
	end
	healFrame:Hide()
	return healFrame.tiles
end
local function Ease(from, to, t0, t1, t)
	local p = math.max(0, math.min(1, (t - t0) / (t1 - t0)))
	p = p * p * (3 - 2 * p)
	return from + (to - from) * p
end
-- (A member's health at t seconds into the demo, and the alpha Heal Vision
-- wants for it: worked out from the time alone, so a test can ask any moment.)
local function HealAt(i, t, hits)
	local health = 1
	if i == HEAL_HURT then
		-- (three hits down to under half, then healed back up)
		health = t < HEAL_UP and Ease(1, 0.42, HEAL_HIT, HEAL_LOW, t) or Ease(0.42, 1, HEAL_UP, HEAL_FULL, t)
	elseif hits and hits[i] then
		local hit = hits[i]
		health = t < hit[3] and Ease(1, hit[2], hit[1], hit[1] + HEAL_DPS_FALL, t)
			or Ease(hit[2], 1, hit[3], hit[3] + HEAL_DPS_RISE, t)
	end
	health = math.floor(health * 20 + 0.5) / 20
	-- (Heal Vision on from HEAL_FADE: below full shows, full fades)
	return health, (t < HEAL_FADE or health < 0.99) and 1 or HEAL_GONE
end
local healStepFrame = CreateFrame("Frame")
local function HealStep(_, elapsed)
	local d = healDemo
	local t = GetTime() - d.startAt
	for i, tile in ipairs(d.tiles) do
		local health, want = HealAt(i, t, d.hits)
		tile.health:SetValue(health)
		local alpha = tile:GetAlpha()
		local speed = math.min(1, (elapsed or 0) * 3)
		tile:SetAlpha(alpha + (want - alpha) * speed)
	end
end
local function StopHealDemo()
	if not healDemo then return end
	healDemo = nil
	ns.SetOnUpdate(healStepFrame, nil)
	if healFrame then healFrame:Hide() end
end
local HEAL_OUT = 1.6 -- (its size with the window all the way out, over the game's own frames')
local HEAL_ASIDE = 0.16 -- (and how far left of the middle, a share of the screen's width: in it, it covered your character, q387d)
local function StartHealDemo(window, out)
	StopHealDemo()
	local tiles = HealTiles()
	healFrame:SetScale(out and HEAL_OUT or 1)
	-- (Beside the window that plays it: by the screen's left edge it was too
	-- far from the welcome window to see, the user 2026-12-08. The window all
	-- the way out, a list row's eye: left of your character.)
	if out then
		healFrame:ClearAllPoints()
		healFrame:SetPoint("CENTER", UIParent, "CENTER", -UIParent:GetWidth() * HEAL_ASIDE / HEAL_OUT, 0)
	elseif not (window and ns.BesideWindow(healFrame, window)) then
		healFrame:ClearAllPoints()
		healFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24, -220)
	end
	for _, tile in ipairs(tiles) do
		tile:SetAlpha(1)
		tile.health:SetValue(1)
	end
	healFrame:Show()
	-- (Who of the damage dealers gets hit this play, and when: picked once
	-- here. Cost: a small table or three per play, nothing per frame.)
	local hits, first = {}, math.random(#HEAL_DPS)
	for n = 1, math.random(2) do
		local at = 2 + math.random() * 3
		hits[HEAL_DPS[(first + n - 2) % #HEAL_DPS + 1]] =
			{ at, 0.55 + math.random() * 0.25, at + HEAL_DPS_FALL + 1 + math.random() * 0.8 }
	end
	healDemo = { startAt = GetTime(), tiles = tiles, hits = hits }
	ns.SetOnUpdate(healStepFrame, HealStep)
end
-- The mock party of the Party & Raid row's eye (the Mouseover demo, above): Heal Vision's five,
-- all at full health, up while the pointer is on them. Made on the first play, nothing runs.
local MOCK_X, MOCK_Y = 24, 220 -- (where StartHealDemo puts them without a window)
function MockShow(on)
	if not on then
		if healFrame and not healDemo then healFrame:Hide() end
		return
	end
	for _, tile in ipairs(HealTiles()) do
		tile:SetAlpha(1)
		tile.health:SetValue(1)
	end
	healFrame:SetScale(1)
	healFrame:ClearAllPoints()
	healFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", MOCK_X, -MOCK_Y)
	healFrame:Show()
end
function ns.MockPartyShown() return healFrame ~= nil and healFrame:IsShown() end -- (the tests')
function MockSpot()
	return MOCK_X + 60, UIParent:GetHeight() - MOCK_Y - 14, L["Party frames"]
end
-- (For the tests: each member's { alpha, health } now, the tank's number,
-- the frame, this play's damage dealer hits and the time into the demo; with
-- t, each member's { wanted alpha, health } at t seconds instead.)
function ns.HealDemoState(t)
	if not healDemo then return nil end
	local out = {}
	for i, tile in ipairs(healDemo.tiles) do
		if t then
			local health, want = HealAt(i, t, healDemo.hits)
			out[i] = { want, health }
		else
			out[i] = { tile:GetAlpha(), tile.health:GetValue() }
		end
	end
	return out, HEAL_HURT, healFrame, healDemo.hits, t or GetTime() - healDemo.startAt
end

-- Duel Vision: a pretend duel of its own, two nameplates near the top of the
-- screen in Duel Vision's look (Effects.lua's ns.DuelLook: the duel's colored
-- border, each one's class badge, the crowd control icon left of it, the
-- instant spells right of the bar, then Won and Lost). The real one marks
-- real players' plates in CineMode, which the welcome window keeps off; this
-- plays anywhere, alone, the user's pick 2026-12-08. Each frame is worked
-- out from the time alone (DuelAt), so a test can ask any moment of it.
-- Cost: frames made on its first play; its OnUpdate only while it plays, a
-- dozen setters a frame, no tables.
local DUEL_IN, DUEL_OVER, DUEL_OUT, DUEL_END = 0.6, 8.6, 11, 12
local DUEL_CC_FROM, DUEL_CC_FOR = 4, 3 -- the Warrior polymorphed
local DUEL_CC_SPELL, DUEL_CC_ICON = 118, "Interface\\Icons\\Spell_Nature_Polymorph"
-- Each side: name, class, health keys { at, health } (eased between), and
-- its instant spells { at, spell id, icon if the game won't say }.
local DUEL_SIDES = {
	{ name = "Varian", class = "WARRIOR", x = -150,
		health = { { 0, 1 }, { 2.6, 1 }, { 3.6, 0.64 }, { 5.8, 0.64 }, { 6.4, 0.52 } },
		instants = { { 1.8, 100, "Interface\\Icons\\Ability_Warrior_Charge" },
			{ 3.0, 1715, "Interface\\Icons\\Ability_ShockWave" },
			{ 7.3, 12294, "Interface\\Icons\\Ability_Warrior_SavageBlow" } } },
	{ name = "Jaina", class = "MAGE", x = 150,
		health = { { 0, 1 }, { 1.9, 1 }, { 3.3, 0.7 }, { 7.3, 0.7 }, { 8.5, 0.04 } },
		instants = { { 2.6, 122, "Interface\\Icons\\Spell_Frost_FrostNova" },
			{ 3.5, 1953, "Interface\\Icons\\Spell_Arcane_Blink" },
			{ 6.0, 2136, "Interface\\Icons\\Spell_Fire_Fireball" } } },
}
local DUEL_WINNER = 1
local DUEL_LIFE, DUEL_FLASH, DUEL_FADE = 4.5, 0.15, 0.4 -- an instant's icon, as Duel Vision's
-- (A spell's name and icon as the game has them: read once, as the plates are made.)
local function SpellArt(id, fallback)
	local SpellName = (C_Spell and C_Spell.GetSpellName) or function(each) return (GetSpellInfo(each)) end
	local SpellIcon = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
	local okName, name = pcall(SpellName, id)
	if not (okName and name) and id == 2136 then -- (Fire Blast: retail's is another)
		id = 108853
		okName, name = pcall(SpellName, id)
	end
	local okIcon, icon = pcall(SpellIcon, id)
	return okName and type(name) == "string" and name or "", okIcon and icon or fallback
end
local duelFrame
local duelDemo -- { startAt }
local function DuelPlates()
	if duelFrame then return duelFrame.plates end
	local look = ns.DuelLook
	duelFrame = CreateFrame("Frame", nil, UIParent)
	duelFrame:SetSize(1, 1)
	duelFrame:SetFrameStrata("HIGH")
	duelFrame.plates = {}
	local r, g, b = unpack(look.colors[1])
	for i, side in ipairs(DUEL_SIDES) do
		local plate = CreateFrame("Frame", nil, duelFrame)
		plate:SetSize(120, 10)
		plate:SetPoint("CENTER", duelFrame, "CENTER", side.x, 0)
		plate.name = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		plate.name:SetPoint("BOTTOM", plate, "TOP", 0, 4)
		plate.name:SetText(L[side.name])
		plate.name:SetTextColor(1, 1, 1)
		local ground = plate:CreateTexture(nil, "BACKGROUND")
		ground:SetAllPoints()
		ground:SetColorTexture(0, 0, 0, 0.7)
		plate.health = CreateFrame("StatusBar", nil, plate)
		plate.health:SetAllPoints()
		plate.health:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
		plate.health:SetMinMaxValues(0, 1)
		local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[side.class]
		plate.health:SetStatusBarColor(color and color.r or 0, color and color.g or 0.8, color and color.b or 0)
		-- (The border, badge, result, crowd control and instants: as Effects.lua's Overlay.)
		local overlay = CreateFrame("Frame", nil, plate)
		overlay:SetPoint("TOPLEFT", -2, 2)
		overlay:SetPoint("BOTTOMRIGHT", 2, -2)
		overlay:SetFrameLevel(plate.health:GetFrameLevel() + 5)
		for _, edge in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
			local t = overlay:CreateTexture(nil, "OVERLAY")
			t:SetColorTexture(1, 1, 1)
			t:SetVertexColor(r, g, b)
			if edge == "TOP" or edge == "BOTTOM" then
				t:SetPoint(edge .. "LEFT")
				t:SetPoint(edge .. "RIGHT")
				t:SetHeight(2)
			else
				t:SetPoint("TOP" .. edge)
				t:SetPoint("BOTTOM" .. edge)
				t:SetWidth(2)
			end
		end
		plate.badge = overlay:CreateTexture(nil, "OVERLAY")
		plate.badge:SetPoint("RIGHT", overlay, "LEFT", -1, 0)
		plate.result = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		plate.result:SetPoint("TOP", overlay, "BOTTOM", 0, -1)
		local cc = CreateFrame("Frame", nil, overlay)
		cc:SetSize(look.ccSize, look.ccSize)
		cc:SetPoint("RIGHT", plate.badge, "LEFT", -2, 0)
		local back = cc:CreateTexture(nil, "BACKGROUND")
		back:SetPoint("TOPLEFT", -1, 1)
		back:SetPoint("BOTTOMRIGHT", 1, -1)
		back:SetColorTexture(0, 0, 0, 0.8)
		cc.icon = cc:CreateTexture(nil, "ARTWORK")
		cc.icon:SetAllPoints()
		cc.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		cc.cooldown = CreateFrame("Cooldown", nil, cc, "CooldownFrameTemplate")
		cc.cooldown:SetAllPoints()
		if cc.cooldown.SetHideCountdownNumbers then cc.cooldown:SetHideCountdownNumbers(true) end
		local front = CreateFrame("Frame", nil, cc)
		front:SetAllPoints()
		front:SetFrameLevel(cc.cooldown:GetFrameLevel() + 2)
		cc.time = front:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		cc.time:SetPoint("CENTER", 0, 0)
		cc:Hide()
		plate.cc = cc
		plate.slots = {}
		for s = 1, 3 do
			local slot = CreateFrame("Frame", nil, overlay)
			slot:SetSize(look.instant, look.instant)
			slot:SetPoint("LEFT", s == 1 and overlay or plate.slots[s - 1], "RIGHT", 2, 0)
			local sb = slot:CreateTexture(nil, "BACKGROUND")
			sb:SetPoint("TOPLEFT", -1, 1)
			sb:SetPoint("BOTTOMRIGHT", 1, -1)
			sb:SetColorTexture(0, 0, 0, 0.8)
			slot.icon = slot:CreateTexture(nil, "ARTWORK")
			slot.icon:SetAllPoints()
			slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			slot:Hide()
			plate.slots[s] = slot
		end
		plate.spell = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		plate.spell:SetPoint("BOTTOMLEFT", plate.slots[1], "TOPLEFT", 0, 2)
		plate.spell:SetWordWrap(false)
		-- (Spell names and icons read once, as the game has them.)
		plate.art = {}
		for n, each in ipairs(side.instants) do
			local name, icon = SpellArt(each[2], each[3])
			plate.art[n] = { name = name, icon = icon }
		end
		duelFrame.plates[i] = plate
	end
	duelFrame.ccIcon = select(2, SpellArt(DUEL_CC_SPELL, DUEL_CC_ICON))
	duelFrame:Hide()
	return duelFrame.plates
end
local function HealthAt(keys, t)
	for i = #keys, 2, -1 do
		if t >= keys[i - 1][1] then
			return Ease(keys[i - 1][2], keys[i][2], keys[i - 1][1], keys[i][1], t)
		end
	end
	return keys[1][2]
end
-- An instant's icon's alpha at its age (Duel Vision's: in, a soft blink, out).
local function InstantAlpha(age)
	if age < DUEL_FLASH then return age / DUEL_FLASH end
	local left = DUEL_LIFE - age
	local wave = 0.85 + 0.15 * math.cos(2 * math.pi * (age - DUEL_FLASH) / 0.6)
	return wave * math.min(left / DUEL_FADE, 1)
end
-- The duel as it is t seconds in.
local function DuelAt(t)
	local look = ns.DuelLook
	local over = t >= DUEL_OVER
	duelFrame:SetAlpha(t < DUEL_IN and t / DUEL_IN or t > DUEL_OUT and math.max(0, (DUEL_END - t) / (DUEL_END - DUEL_OUT)) or 1)
	for i, side in ipairs(DUEL_SIDES) do
		local plate = duelFrame.plates[i]
		plate.health:SetValue(HealthAt(side.health, t))
		local state = over and (i == DUEL_WINNER and "won" or "lost") or "class"
		if plate.state ~= state then
			plate.state = state
			local badge = plate.badge
			if state == "class" then
				local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[side.class]
				badge:SetSize(look.badge, look.badge)
				badge:SetTexture(look.classes)
				if coords then badge:SetTexCoord(unpack(coords)) end
				plate.result:SetText("")
			else
				badge:SetSize(look.result, look.result)
				badge:SetTexture(state == "won" and look.won or look.lost)
				badge:SetTexCoord(0, 1, 0, 1)
				plate.result:SetText(state == "won" and L["Won"] or L["Lost"])
				plate.result:SetTextColor(unpack(state == "won" and look.wonColor or look.lostColor))
			end
		end
		-- (The Warrior's Polymorph: its icon, swipe and time left.)
		local cc = plate.cc
		local ccLeft = i == 1 and not over and DUEL_CC_FROM + DUEL_CC_FOR - t
		if ccLeft and t >= DUEL_CC_FROM and ccLeft > 0 then
			if not cc:IsShown() then
				cc.icon:SetTexture(duelFrame.ccIcon)
				cc.cooldown:SetCooldown(duelDemo.startAt + DUEL_CC_FROM, DUEL_CC_FOR)
				cc:Show()
			end
			cc.left = ccLeft
			cc.time:SetText(("%.1f"):format(ccLeft))
		elseif cc:IsShown() then
			cc.left = nil
			cc:Hide()
		end
		-- (The instants used lately, newest nearest the bar; none once it's over.)
		local slot = 0
		for n = #side.instants, 1, -1 do
			local age = t - side.instants[n][1]
			if not over and age >= 0 and age < DUEL_LIFE and slot < #plate.slots then
				slot = slot + 1
				local each = plate.slots[slot]
				if each.n ~= n then
					each.n = n
					each.icon:SetTexture(plate.art[n].icon)
				end
				each:SetAlpha(InstantAlpha(age))
				each:Show()
				if slot == 1 then
					plate.spell:SetText(plate.art[n].name)
					plate.spell:SetAlpha(each:GetAlpha())
				end
			end
		end
		plate.shown = slot
		for s = slot + 1, #plate.slots do
			plate.slots[s].n = nil
			plate.slots[s]:Hide()
		end
		-- (No name where the game gave none: the icon alone.)
		plate.spell:SetShown(slot > 0 and (plate.spell:GetText() or "") ~= "")
	end
end
local duelStepFrame = CreateFrame("Frame")
local function DuelStep()
	DuelAt(GetTime() - duelDemo.startAt)
end
local function StopDuelDemo()
	if not duelDemo then return end
	duelDemo = nil
	ns.SetOnUpdate(duelStepFrame, nil)
	if duelFrame then duelFrame:Hide() end
end
-- (window: the window the demo fades; the duel just under it, clear of the
-- Playing notice at the top of the screen. With none, a third of the way down.)
local function StartDuelDemo(window, out)
	StopDuelDemo()
	if not ns.DuelLook then error("no Duel Vision here") end
	local plates = DuelPlates()
	duelFrame:ClearAllPoints()
	if window and window.GetBottom and not out then
		duelFrame:SetPoint("CENTER", window, "BOTTOM", 0, -50)
	else
		duelFrame:SetPoint("CENTER", UIParent, "TOP", 0, -260)
	end
	for _, plate in ipairs(plates) do plate.state = nil end
	duelDemo = { startAt = GetTime() }
	DuelAt(0)
	duelFrame:Show()
	ns.SetOnUpdate(duelStepFrame, DuelStep)
end
-- (For the tests: the duel at t seconds in (now when not given), as drawn:
-- each side's { health, badge ("class", "won" or "lost"), result, crowd control left, instants
-- shown, spell name }, and the frame.)
function ns.DuelDemoState(t)
	if not duelDemo then return nil end
	if t then DuelAt(t) end
	local out = {}
	for i, plate in ipairs(duelFrame.plates) do
		out[i] = { health = plate.health:GetValue(), badge = plate.state, result = plate.result:GetText(),
			cc = plate.cc:IsShown() and plate.cc.left or nil, instants = plate.shown,
			spell = plate.spell:IsShown() and plate.spell:GetText() or nil }
	end
	return out, duelFrame
end

-- Audio: CineMode's music (the Audio page, Effects.lua's ns.UpdateMusic), as
-- a camera starts it: the game's music switched on at no volume, faded up to
-- your own, held, faded out, and your settings back (saved as Cinematic saves
-- them, so a /reload mid-demo puts them back too). Your own music already on
-- is left alone, as CineMode leaves it. (Before, this played the Vitals
-- heartbeat, not the Audio page's at all: the user's ask, 2026-11-20.)
local MUSIC_HOLD = 6
local musicFrame = CreateFrame("Frame")
local musicDemo -- { startAt, fade, volume, ours }
local function StopMusicDemo()
	local was = musicDemo
	if not was then return end
	musicDemo = nil
	ns.SetOnUpdate(musicFrame, nil)
	if was.ours then
		ns.RestoreCVar("Sound_EnableMusic")
		ns.RestoreCVar("Sound_MusicVolume")
	end
end
local function MusicStep()
	local d = musicDemo
	local t = GetTime() - d.startAt
	local up = math.min(1, t / d.fade)
	local down = math.min(1, math.max(0, (t - d.fade - MUSIC_HOLD) / d.fade))
	SetCVar("Sound_MusicVolume", ("%.3f"):format(d.volume * up * (1 - down)))
	if down >= 1 then ns.SetOnUpdate(musicFrame, nil) end
end
local function StartMusicDemo()
	StopMusicDemo()
	if ns.music and ns.music.managing then error("CineMode's music is playing already") end
	local volume = tonumber(GetCVar("Sound_MusicVolume")) or 1
	local on = GetCVar("Sound_EnableMusic") == "1"
	musicDemo = { startAt = GetTime(), fade = math.max(0.5, ns.db.musicFadeTime or 3), volume = volume, ours = not on }
	if on then return end
	if volume < 0.05 then -- (near silent too: 0.0000186 seen, 2026-11-20)
		ns.Print(L["your game music volume is 0, so cinematic music can't be heard. " ..
			"Turn Music up in the game's Sound settings."])
	end
	ns.SaveCVar("Sound_EnableMusic")
	ns.SaveCVar("Sound_MusicVolume")
	SetCVar("Sound_MusicVolume", "0")
	SetCVar("Sound_EnableMusic", 1)
	ns.SetOnUpdate(musicFrame, MusicStep)
end
-- (For the shelf's test: playing, your own music or ours, and the volume now.)
function ns.MusicDemoState()
	return musicDemo ~= nil, musicDemo and not musicDemo.ours, GetCVar("Sound_EnableMusic"), GetCVar("Sound_MusicVolume")
end

-- Where the Roll window goes in its demo (RollWindow.lua's Place: its top
-- centre, in its own units): left of the welcome window, by its top, kept on
-- the screen.
local ROLL_GAP = 12
local TINT_STOP = 2 -- seconds on each time of day in the Tint demo (the 4 with a color)
local function RollBeside(roll, window)
	if not (window:IsShown() and roll) then return nil end
	local left, top = window:GetLeft(), window:GetTop()
	local width = roll:GetWidth()
	if type(left) ~= "number" or type(top) ~= "number" or type(width) ~= "number" then return nil end
	local mine, its = window:GetEffectiveScale(), roll:GetEffectiveScale()
	local x = left * mine / its - ROLL_GAP - width / 2
	return math.max(width / 2 + 8, x), top * mine / its
end
-- A demo's frame beside the window that plays it (the Heal and Damage Vision
-- demos; by the screen's edges they were too far from the welcome window to
-- see, the user 2026-12-08): its top right by the window's top left, or on
-- the right with no room on the left. down: its top that far below the
-- window's (in its own units). False when the window's not placed.
function ns.BesideWindow(frame, window, down)
	local left, right = window:GetLeft(), window:GetRight()
	if type(left) ~= "number" or type(right) ~= "number" then return false end
	local k = window:GetEffectiveScale() / frame:GetEffectiveScale()
	frame:ClearAllPoints()
	if left * k >= frame:GetWidth() + ROLL_GAP + 8 then
		frame:SetPoint("TOPRIGHT", window, "TOPLEFT", -ROLL_GAP, -(down or 0))
	else
		frame:SetPoint("TOPLEFT", window, "TOPRIGHT", ROLL_GAP, -(down or 0))
	end
	return true
end

-- Letterbox: the bars as they come in, the UI faded; with them up already (it showed
-- nothing, the user 2026-12-07), out for BARS_OUT seconds, then back in.
-- (One timer a play; the effects step reads ns.effectsDemo each tick while
-- a demo's on, so the swap needs nothing else.)
local BARS_OUT = 2.5
local BARS_ON, BARS_OFF = { letterbox = true }, { letterbox = false }
local barsTimer
local function BarsStop()
	if barsTimer then
		barsTimer:Cancel()
		barsTimer = nil
	end
end
local function BarsOpening()
	BarsStop()
	if not (ns.LetterboxUp and ns.LetterboxUp()) then return BARS_ON end
	barsTimer = C_Timer.NewTimer(BARS_OUT, function()
		barsTimer = nil
		if ns.effectsDemo == BARS_OFF then
			ns.effectsDemo = BARS_ON
			ns.letterboxDirty = true
		end
	end)
	return BARS_OFF
end

-- Cinematic layout: where its Edit Mode layout (Layouts.lua's DESIGN) puts
-- the action bars, the menu and the bags, outlined on the screen, on or off
-- (the user 2026-12-07: a demo for it). Not the layout switched for real: one
-- made this session moves no frame till a /reload (rule ui-frames, Edit
-- Mode), and Edit Mode saves every switch. Bars 1 and 2 stacked, bar 3's two
-- rows beside them, the three centered at the bottom, 42 up; the menu in the
-- bottom right corner, the bags over it. A button's size is the game's
-- (ActionButton1, its scale too), 45 without one. Built at the first play;
-- nothing runs while it shows.
local GHOST_GAP, GHOST_UP = 2, 42
local ghost
local function GhostBox(label)
	local box = CreateFrame("Frame", nil, ghost, BackdropTemplateMixin and "BackdropTemplate")
	box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
	box:SetBackdropColor(1, 0.82, 0, 0.15)
	box:SetBackdropBorderColor(1, 0.82, 0, 0.9)
	box.text = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	box.text:SetPoint("CENTER")
	box.text:SetText(label)
	return box
end
-- (A frame's size in UIParent's units; fallback without one. pcall: a
-- protected frame's size can be secret on Forever.)
local function GhostSize(frame, w0, h0)
	if not (frame and frame.GetWidth) then return w0, h0 end
	local ok, w, h = pcall(function()
		local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local w, h = frame:GetWidth() * k, frame:GetHeight() * k
		if w > 0 and h > 0 then return w, h end
	end)
	if ok and w then return w, h end
	return w0, h0
end
local function LayoutStart()
	if not ghost then
		ghost = CreateFrame("Frame", nil, nil)
		ghost:SetFrameStrata("FULLSCREEN")
		ghost:SetAllPoints(UIParent)
		ghost.bar1, ghost.bar2, ghost.bar3 = GhostBox(L["Action bar 1"]), GhostBox(L["Action bar 2"]),
				GhostBox(L["Action bar 3"])
		ghost.menu, ghost.bags = GhostBox(L["Menu"]), GhostBox(L["Bags"])
	end
	-- (Not a child of UIParent: the UI faded, the outlines still show.)
	ghost:SetScale(UIParent:GetEffectiveScale())
	local b = GhostSize(_G.ActionButton1, 45, 45)
	local g = GHOST_GAP
	local w1, w3 = 12 * b + 11 * g, 6 * b + 5 * g
	local x = -(w3 + g) / 2
	ghost.bar1:SetSize(w1, b)
	ghost.bar1:ClearAllPoints()
	ghost.bar1:SetPoint("BOTTOM", ghost, "BOTTOM", x, GHOST_UP)
	ghost.bar2:SetSize(w1, b)
	ghost.bar2:ClearAllPoints()
	ghost.bar2:SetPoint("BOTTOM", ghost, "BOTTOM", x, GHOST_UP + b + g)
	ghost.bar3:SetSize(w3, 2 * b + g)
	ghost.bar3:ClearAllPoints()
	ghost.bar3:SetPoint("BOTTOMLEFT", ghost.bar1, "BOTTOMRIGHT", g, 0)
	local mw, mh = GhostSize(_G.MicroMenuContainer or _G.MicroMenu, 300, 40)
	ghost.menu:SetSize(mw, mh)
	ghost.menu:ClearAllPoints()
	ghost.menu:SetPoint("BOTTOMRIGHT", ghost, "BOTTOMRIGHT", -2, 2)
	local bw, bh = GhostSize(_G.BagsBar, 210, 44)
	ghost.bags:SetSize(bw, bh)
	ghost.bags:ClearAllPoints()
	ghost.bags:SetPoint("BOTTOMRIGHT", ghost.menu, "TOPRIGHT", 0, 4)
	ghost:Show()
	ns.Log("showme", ("layout: outlines drawn, button %.1f"):format(b))
end
local function LayoutStop()
	if ghost then ghost:Hide() end
end
-- (For the test: the outlines' frames.)
function ns.LayoutGhost() return ghost end

-- seconds: how long it runs; effects: which effects show; camera: the
-- orbit runs (stopped by your input too); start, stop, running: a
-- Vision's own test; once: a test that shows and is done (no Stop);
-- setting: the Vision's switch, which has to be on.
-- seconds is each demo's real length, or a function giving it from your
-- settings (the user 2026-12-08: the welcome window's time-left line ran
-- from Roll Vision's 60 s cap while its window closed by itself at ~14 s,
-- "looks bad"). A demo that ends by itself (running) is given the time it
-- takes + about 0.5 s, so it ends by itself as the line empties (its own
-- check clears a tick late: run q3cd1 cut Damage, Death and Teleport at
-- exactly their times); the time is also its cap, its stop called then.
-- Each is checked in game: WelcomeWinTest's lengths (ns.showMeEndedBy).
-- (start and seconds are also told whether that window goes all the way out, not just faint: ns.ShowMe's "hide".)
local DAMAGE_DEMO = 10 -- seconds of Damage Vision's made-up fight in its demo
local DEATH_CREEP = 4 -- seconds Death Vision's edges take at most, from a list row's eye
local DEMOS = {
	-- (start: given the window the demo fades, as the camera demos fade it)
	fadeUI = { seconds = 7, fade = true, start = function(window) StartFade(window, nil, nil, true) end,
		stop = StopFade },
	-- (opening: the effects it starts with, then def.effects. The bars up
	-- already showed nothing, the user 2026-12-07: then they slide out and back.)
	-- (The UI faded meanwhile, as CineMode fades it: out of CineMode thin bars
	-- sat behind the action bars and showed nothing, run qa64c; the user's
	-- pick 2026-12-07. pcall: no fade where it can't, the bars still play.)
	bars = { seconds = 7, effects = BARS_ON, opening = BarsOpening, fade = true,
		start = function(window) pcall(StartFade, window, 6) end,
		stop = function()
			BarsStop()
			StopFade()
		end },
	-- (Only where the game has Edit Mode: the layout's a part of it.)
	layout = C_EditMode and C_EditMode.GetLayouts and { seconds = 6, fade = true, start = LayoutStart,
		stop = LayoutStop } or nil,
	letterbox = { seconds = 6, effects = ALL_EFFECTS },
	-- (The Atmosphere list's own demos, screenEffects with them: Atmosphere/AtmosphereDemos.lua, 2026-12-26.)
	-- (The day's colors in turn, quietly: the tint as it is now, at night,
	-- only darkened the scene, no color seen, 2026-11-20. The user's pick.)
	tint = { seconds = 4 * TINT_STOP + 1, effects = { tint = true, vignette = true, weather = true },
		start = function() if ns.DaySweep then ns.DaySweep(TINT_STOP, nil, true) end end,
		stop = function() if ns.DaySweep then ns.DaySweep() end end },
	cameraLook = { seconds = 5, camera = true, effects = ALL_EFFECTS },
	-- (turn: the orbit's degrees, ORBIT_TURN if none; Auto Cams' goes all the
	-- way round, the user's ask, 2026-12-08; zoom: yards out and back in as
	-- it turns, StartOrbit, the user's ask 2026-12-09)
	camera = { seconds = 6, camera = true, turn = 360, zoom = 4 },
	-- (switches: its feature's switches, on while a forced demo plays, below)
	vitals = { seconds = 5, setting = "lowHealth", switches = { "lowHealth" },
		start = function() ns.FlashVitals(3) end,
		stop = function() if ns.StopVitalsFlash then ns.StopVitalsFlash() end end },
	-- (TeleportVision.lua's 8 s test cast, started 3 s in: 5 s, + 0.5.)
	tele = { seconds = 5.5, setting = "teleportVision",
		-- (3 seconds into its pretend cast: the portal's already opening; no
		-- timer in the middle, the settings page's)
		start = function() ns.TestTeleportVision(3, true) end,
		running = function() return ns.TeleportVisionTesting() end,
		-- (its test again: it stops)
		stop = function() if ns.TeleportVisionTesting() then ns.TestTeleportVision() end end },
	-- (Emote and Roll: up until they go as they would, or Stop)
	-- (Its card stays your Emote Vision hold, 10 s by default, then fades
	-- 0.4 s; pointing at it holds it, cut at the time then.)
	emote = { seconds = function() return (ns.db.emoteVisionHold or 10) + 0.9 end, setting = "emoteVision", start = function() ns.TestEmoteVision() end,
		running = function() return ns.EmoteCardShown() end,
		stop = function() ns.HideEmoteCard() end },
	-- (Its window opened behind the welcome window, where the game's roll
	-- frames go: beside it on the left meanwhile, the user's pick 2026-11-20.)
	-- (RollWindow.lua's test: five picks 1.2 s apart, the rolls at 7.2 s,
	-- revealed ~1.4 s, LINGER 3 s, three cards out 0.8 s each: ~14 s.)
	roll = { seconds = 14.5, setting = "rollWindow", switches = { "rollWindow" },
		-- (The window all the way out: where it really comes up.)
		start = function(window, out)
			ns.rollDemoSpot = window and not out and function(roll) return RollBeside(roll, window) end or nil
			ns.TestRollWindow(true)
		end,
		running = function() return ns.RollVisionActive() end,
		stop = function()
			ns.rollDemoSpot = nil
			ns.CloseRollWindow()
		end },
	-- (DamageVision.lua's TEST_TIME: 25 s.)
	-- (Beside the window that plays it, not over the meter or at your X and
	-- Y: DamageVision.lua's SpotOn asks ns.damageDemoSpot while the test runs.
	-- 24 down: the place line over it stays below the window's top.)
	-- (Its made-up fight for DAMAGE_DEMO seconds, not the page Test's 25 s:
	-- "way too long", the user 2026-12-08. It ends by itself just before.)
	damage = { seconds = DAMAGE_DEMO + 0.5, setting = "damageVision",
		start = function(window, out)
			ns.damageDemoSpot = window and function(f)
				if not out then return ns.BesideWindow(f, window, 24) end
				-- (The window all the way out: over your character's head. In the middle it was on it, q387d.)
				f:ClearAllPoints()
				f:SetPoint("CENTER", UIParent, "CENTER", 0, UIParent:GetHeight() * 0.18 / f:GetScale())
				return true
			end or nil
			ns.TestDamageVision(true, nil, DAMAGE_DEMO)
		end,
		running = function() return ns.DamageVisionTesting() end,
		stop = function()
			ns.damageDemoSpot = nil
			ns.StopDamageVisionTest()
		end },
	-- (The Shoulder Cam: ShoulderCam.lua's test, in and out by itself, your
	-- settings untouched; starting it is the one-time question's yes. fade:
	-- the window faded while it runs, as for a camera demo. blocked: why it
	-- can't run now.)
	-- (ShoulderCam.lua's demo: in, swap, out at 5.2 s, then its 1.5 s ease
	-- back: ~6.7 s; with the Shoulder Cam on already it ends at 5.2 s.)
	shoulder = { seconds = function() return ns.Setting("shoulderCam") and 5.8 or 7.2 end, fade = true,
		start = function() if not ns.ShoulderCamDemo() then error("can't start now") end end,
		running = function() return ns.ShoulderCamDemoRunning() end,
		stop = function() ns.StopShoulderCamDemo() end,
		blocked = function() return ns.ShoulderCamDemoBlocked() end },
	-- The welcome window's See all shelf (Welcome.lua): each feature's own Test.
	-- (once: a card, a flash or a sound, shown and done. No Weather: it drew
	-- nothing without rain or snow in the zone; the user took it off, 2026-11-20.)
	-- (A card held up for its seconds, not once: its switches stay on till it's gone.)
	timeTitle = { seconds = 6, switches = { "cards", "timeOfDayChange" },
		start = function() ns.TestTimeChangeTitle() end },
	cards = { once = true, start = function() ns.CardTest("zone") end },
	recap = { once = true, start = function() ns.TestDamageRecap() end },
	-- (Flashes the game's Cooldown Manager's icons: only once a level that
	-- shows it is picked, and its Cooldowns page is on.)
	cooldowns = { once = true, start = function() ns.TestCooldownFlash() end,
		blocked = function()
			if not (ns.PageOn and ns.PageOn("handleCooldowns") and ns.CooldownViewersShown
				and ns.CooldownViewersShown()) then
				return L["It flashes the game's Cooldown Manager icons: pick a level that shows them."]
			end
		end },
	speech = { once = true, start = function() ns.TestSpeechBehind() end },
	-- (Nameplates: the plate code told it's CineMode (Core.lua's
	-- ns.PlatesCinematic), so the plates that don't matter fade and your
	-- target's stays, as your level has them; its switch on meanwhile.)
	plates = { seconds = 7, fade = true, switches = { "handlePlates" },
		start = function() ns.plateDemo = true end,
		stop = function() ns.plateDemo = nil end },
	-- (Combat Text: the Combat Text Style page's preview, its hits playing, CombatTextPage.lua.)
	combatText = { seconds = 9, fade = true,
		start = function() if not ns.ShowCombatTextDemo(true) then error("no preview") end end,
		stop = function() ns.ShowCombatTextDemo(false) end },
	-- (Style: a theme on your real frames for a moment, yours back after,
	-- StyleDemos.lua. Themes: three in turn; Unit Frames and Nameplates: one
	-- theme on just those. The window faded, to see them. The user, 2026-11-22.)
	styleThemes = { seconds = 10, fade = true,
		start = function() if not ns.StyleDemo("themes") then error("can't now") end end,
		running = function() return ns.StyleDemoRunning() end,
		stop = function() ns.StyleDemo(nil) end },
	unitStyle = { seconds = 6, fade = true,
		start = function() if not ns.StyleDemo("frames") then error("can't now") end end,
		running = function() return ns.StyleDemoRunning() end,
		stop = function() ns.StyleDemo(nil) end },
	plateStyle = { seconds = 6, fade = true,
		start = function() if not ns.StyleDemo("plates") then error("can't now") end end,
		running = function() return ns.StyleDemoRunning() end,
		stop = function() ns.StyleDemo(nil) end },
	-- (Chat Bubbles: two in your bubble look over the world, Bubbles.lua.)
	bubbles = { seconds = 7, fade = true, start = function() ns.ShowBubbleDemo(true) end,
		stop = function() ns.ShowBubbleDemo(false) end },
	-- (Heal Vision: its own party, above; the window faded.)
	heal = { seconds = HEAL_END, fade = true, start = StartHealDemo, stop = StopHealDemo,
		running = function() return healDemo ~= nil end },
	-- (Mouseover: above. Only with your frames looked after.)
	mouseover = { seconds = HOVER_FADE + HOVER_SHOW + HOVER_AFTER + 1.5, fade = true,
		start = function() StartHoverDemo() end, stop = StopHoverDemo,
		-- (Mouseover on while it plays: a level with it off still shows it,
		-- and its tile keeps its switch, 2026-11-20.)
		switches = { "mouseover" },
		blocked = function()
			if not (ns.ProfileChosen() and ns.AnyFramePageOn and ns.AnyFramePageOn()) then
				return L["It brings back a faded frame: pick a level that fades your UI."]
			end
		end },
	-- (The Unit Frames row's eye on the Overview, not on the shelf: the same
	-- demo with your Player and Target groups.)
	mouseoverUnits = { seconds = HOVER_FADE + HOVER_SHOW + HOVER_AFTER + 1.5, fade = true,
		start = function() StartHoverDemo(UNIT_PRESETS) end, stop = StopHoverDemo,
		switches = { "mouseover" },
		blocked = function()
			if not (ns.ProfileChosen() and ns.AnyFramePageOn and ns.AnyFramePageOn()) then
				return L["It brings back a faded frame: pick a level that fades your UI."]
			end
			if not HoverGroupRows(UNIT_PRESETS) then
				return L["No Mouseover group holds your unit frames."]
			end
		end },
	-- (CineMode's music: in, held, out; above. Its fades and hold, and a moment.)
	audio = { seconds = 14, start = StartMusicDemo, stop = StopMusicDemo,
		running = function() return musicDemo ~= nil end },
	-- (The UI fades with it, as it does while you're dead (CineMode's death
	-- fade), the window too, the user's ask 2026-11-20; the death screen kept
	-- out of the whole UI's fade.)
	-- (DeathVision.lua's test: your vignette time, 10 s by default, + 5.)
	-- (From a list row's eye, the window all the way out: the edges in within DEATH_CREEP, and the banner with them.)
	deathVision = { seconds = function(out)
			local creep = ns.db.deathVignetteTime or 10
			return (out and math.min(creep, DEATH_CREEP) or creep) + 5.5
		end,
		switches = { "deathScreen" }, fade = true,
		start = function(window, out)
			StartFade(window, 13, { ns.DeathScreenFrame and ns.DeathScreenFrame() })
			if not ns.DeathVisionTesting() then
				ns.TestDeathVision(out and math.min(ns.db.deathVignetteTime or 10, DEATH_CREEP) or nil, out)
			end
		end,
		running = function() return ns.DeathVisionTesting() end,
		stop = function()
			StopFade()
			if ns.DeathVisionTesting() then ns.TestDeathVision() end
		end },
	-- (Duel Vision: its own pretend duel, above; the window faded. The real
	-- one needs CineMode and two players near you, 2026-12-08. Like Heal
	-- Vision's, it plays with Visions left out too: it's ShowMe's own.)
	duel = { seconds = DUEL_END, fade = true, start = StartDuelDemo, stop = StopDuelDemo,
		running = function() return duelDemo ~= nil end },
}
for key, def in pairs(ROW_HOVER) do
	DEMOS[key] = { seconds = HOVER_FADE + HOVER_SHOW + HOVER_AFTER + 1.5, fade = true,
		start = function() StartHoverDemo(def.presets, def.mock) end, stop = StopHoverDemo,
		switches = { "mouseover" }, blocked = function() return HoverBlocked(def) end }
end
-- (Visions left out, Modules.lua: their demos gone, so nothing offers them.)
ns.ModuleLeftOut("visions", function()
	for _, key in ipairs({ "vitals", "tele", "emote", "roll", "damage", "timeTitle", "cards", "recap", "deathVision" }) do
		DEMOS[key] = nil
	end
end)
-- The cameras' Tests (CameraTests.lua), as the Camera Settings page's Test
-- buttons run them, for CAM_TEST seconds (its 30 at most), the window faded.
-- They're Cinematic's own cameras: not before a level's picked.
local CAM_TEST = 15
local CAM_DEMOS = { afk = "AFK Cam", questCam = "Quest Cam", flight = "Flight Cam", cozy = "Cozy Cam",
	vista = "Vista Cam", fish = "Fish Cam", deathCam = "Death Cam", walk = "RP Walk Cam", run = "Auto-run Cam" }
for key, section in pairs(CAM_DEMOS) do
	DEMOS[key] = { seconds = CAM_TEST, fade = true, profile = true,
		-- (Refused: why, in the log; the quest camera's own checks with it, the
		-- one that refused on Blank Slate with the cameras on, 2026-11-20.)
		start = function()
			if not ns.CameraTestStart(section) then
				error(("refused: %s off here %s%s"):format(section,
					tostring(ns.CameraOffWhy and ns.CameraOffWhy(section == "Quest Cam" and "quest" or "") or "no"),
					section == "Quest Cam" and (", Quest scene camera %s, calm wait over %s, moving %s"):format(
						tostring(ns.TriggerHasCamera and ns.TriggerHasCamera("Quest")),
						tostring(ns.CombatWaitOver and ns.CombatWaitOver("quest", GetTime())),
						tostring(ns.playerMoving)) or ""), 0)
			end
		end,
		running = function() return ns.CameraTestLeft(section) ~= nil end,
		stop = function() if ns.CameraTestLeft(section) then ns.CameraTestStop() end end }
end
-- Each test's function, which a client without that Vision lacks.
local NEEDS = { vitals = "FlashVitals", tele = "TestTeleportVision", emote = "TestEmoteVision",
	roll = "TestRollWindow", damage = "TestDamageVision", shoulder = "ShoulderCamDemo",
	timeTitle = "TestTimeChangeTitle", cards = "CardTest", recap = "TestDamageRecap", cooldowns = "TestCooldownFlash",
	speech = "TestSpeechBehind", audio = "SaveCVar", bubbles = "ShowBubbleDemo", combatText = "ShowCombatTextDemo", deathVision = "TestDeathVision",
	styleThemes = "StyleDemo", unitStyle = "StyleDemo", plateStyle = "StyleDemo" }
for key in pairs(CAM_DEMOS) do NEEDS[key] = "CameraTestStart" end
-- (Cameras left out, Modules.lua: no camera demo at all, the half turn too.)
ns.ModuleLeftOut("cameras", function()
	for _, key in ipairs({ "camera", "cameraLook", "shoulder" }) do DEMOS[key] = nil end
	for key in pairs(CAM_DEMOS) do DEMOS[key] = nil end
end)
-- (Atmosphere left out: no letterbox, tint, vignette or music demo. The cameras' look
-- plays its camera alone.)
ns.ModuleLeftOut("atmosphere", function()
	for _, key in ipairs({ "bars", "letterbox", "tint", "audio" }) do DEMOS[key] = nil end
end)
-- A page's own demo (Craft Vision's, one a profession): def as the DEMOS' above. Made
-- once, when the page is (made again: the new page's).
function ns.ShowMeAdd(key, def)
	DEMOS[key] = def
end
function ns.ShowMeAvailable(key)
	return DEMOS[key] ~= nil and not (NEEDS[key] and not ns[NEEDS[key]])
end

-- Which choices have one: a slot's parts, and the Visions by key.
local BY_PART = {
	vfx = { standard = "letterbox", pure = "letterbox", noletterbox = "tint", cameras = "cameraLook" },
	camera = { pure = "camera", immersive = "camera", lite = "camera" },
}

function ns.ShowMeFor(slot, choice)
	local key
	if choice.vision then
		key = DEMOS[choice.vision.key] and choice.vision.key
	elseif slot and BY_PART[slot] then
		key = BY_PART[slot][choice.part]
	end
	if key and NEEDS[key] and not ns[NEEDS[key]] then return nil end
	-- (Its demo's part left out, Atmosphere's letterbox and tint: no demo, no
	-- Show me. It greyed with "Nothing to show here", the welcome audit 2026-11-22.)
	if key and not DEMOS[key] then return nil end
	return key
end

local current -- { key, def, untilAt, hidden, alpha, mice }
local FADED_ALPHA = 0.3 -- the window's while a camera demo runs
-- The tour (below): its steps one after another. advancing: the tour itself
-- moving on (a demo's natural end, its next start), which doesn't end it.
local tour -- { steps, i, hideFrame, hidden, alpha, mice, timer, holdKey }
local advancing = false
local TourNext, TourEnd

-- A frame and every frame in it no longer taking the mouse (each one's
-- setting kept in mice, to put back): a faded window still takes the clicks
-- and camera drags over it, its buttons too. And the backgrounds inside it
-- (not its own) cleared while it's faded: each a layer over the window's,
-- the boxes showed darker than the window round them, uneven.
local function MouseOff(frame, mice, inside)
	-- (A frame with GetBackdropColor but no GetBackdrop: the game's own settings window has them,
	-- qd039 2026-12-18, the first window faded here that wasn't ours: none then.)
	if inside and frame.GetBackdropColor and frame.GetBackdrop and frame:GetBackdrop() then
		local r, g, b, a = frame:GetBackdropColor()
		if a and a > 0 then
			mice[#mice + 1] = { frame = frame, backdrop = { r, g, b, a } }
			frame:SetBackdropColor(r, g, b, 0)
		end
	end
	if frame.IsMouseEnabled then
		local click, wheel = frame:IsMouseEnabled(), frame.IsMouseWheelEnabled and frame:IsMouseWheelEnabled()
		if click or wheel then
			mice[#mice + 1] = { frame = frame, click = click, wheel = wheel }
			if click then frame:EnableMouse(false) end
			if wheel then frame:EnableMouseWheel(false) end
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do MouseOff(child, mice, true) end
end
local ticker
local listeners = {}

local function Notify()
	for _, fn in ipairs(listeners) do pcall(fn) end
end

function ns.ShowMeListen(fn)
	listeners[#listeners + 1] = fn
end

function ns.ShowMeRunning(key)
	return current ~= nil and current.key == key
end

-- (force: a Vision's test with its switch off too, the welcome window's
-- See it first row: its tests show without it)
-- (None in a fight, the shelf's plan: every demo greys together, one line
-- saying why, rather than a tooltip each. profile: Cinematic's own cameras,
-- which need a level picked.)
function ns.ShowMeBlocked(key, force)
	local def = DEMOS[key]
	if not def then return L["Nothing to show here."] end
	if InCombatLockdown() then return L["Not in a fight: try it once the fight ends."] end
	if def.blocked then
		local why = def.blocked()
		if why then return why end
	end
	-- (Before a level's picked too: their switches go on while they play. A
	-- tile that can't play isn't on the shelf at all, the user's rule.)
	-- (Turned off, the welcome window's Turn off: the cameras won't start, and said so in chat each click)
	if def.profile and not ns.db.enabled then return L["Cinematic is off: turn it on first"] end
	if def.setting and not force and not ns.Setting(def.setting) then
		return L["Click the row to turn it on first."]
	end
end

-- Whether a profile has a demo's look (the See it first row's In and Not in):
-- its settings, under their pages' switches. Camera: the Cameras page's
-- Enable switch (off on Blank Slate, which leaves the camera as the game has it).
local IN_PROFILE = { fadeUI = { "handleFrames" }, bars = { "letterboxPage", "letterbox" }, tint = { "visualEffects" }, -- (any of its three parts: ns.TintPartOn)
	screenEffects = { "screenEffectsPage", "vignette" },
	camera = { "cameraModes" }, vitals = { "lowHealth" }, tele = { "teleportVision" }, shoulder = { "shoulderCam" },
	timeTitle = { "cards", "timeOfDayChange" }, cards = { "cards" },
	recap = { "damageVision" }, damage = { "damageVision" }, emote = { "emoteVision" }, roll = { "rollWindow" },
	deathVision = { "deathScreen" }, duel = { "duelPlates" }, audio = { "musicInCinematic" },
	mouseover = { "handleFrames", "mouseover" }, mouseoverUnits = { "handleFrames", "mouseover" },
	heal = { "handleHealVision" }, plates = { "handlePlates" },
	bubbles = { "handleBubbles" }, combatText = { "combatTextStyle" },
	-- (Style's: Themes by Style's own switch (General), the pages by theirs.)
	styleThemes = { "styleGeneral" }, unitStyle = { "ufStyle" }, plateStyle = { "handlePlateStyle" },
	-- (Speech: the Chat bubbles page's off-screen bubbles, with the chat peeks
	-- it hangs on, as Speech.lua checks; Cooldown Manager: its page's switch,
	-- the whole feature, the user 2026-11-22.)
	speech = { "handleBubbles", "chatPeek", "chatHideBubbled", "chatSpeechBehind" },
	cooldowns = { "handleCooldowns" } }
-- Features on with any one of theirs (all of them for Turn on, none for Turn
-- off): Fight Recap's two (a boss, a dungeon), under Damage Vision, which its
-- switch leaves on (it turned the whole Vision off before).
local ANY_OF = { recap = { "damageVisionRecapBoss", "damageVisionRecapRun" } }
-- The shelf's page links ("page:<page>", Welcome.lua): their page's Enable
-- switch (or every one of a page's group), from the settings window
-- (Options.lua's ns.PageSwitchKeys: an empty list for none).
local function PageOf(key)
	return type(key) == "string" and key:match("^page:(.+)$")
end
local function PageKeys(key)
	local page = PageOf(key)
	local keys = page and ns.PageSwitchKeys and ns.PageSwitchKeys(page)
	return keys and #keys > 0 and keys or nil
end
-- A camera's Test by its scene (CameraRows.lua's triggers): on with the Cameras
-- page's switch, the scene ticked and a camera picked (camera: the one to pick
-- for Turn on).
local CAM_SCENE = { afk = { "AFK", "afk" }, questCam = { "Quest", "quest" }, flight = { "Flight", "flight" },
	cozy = { "Campfire", "cozy" }, vista = { "Stare", "vista" }, fish = { "Fishing", "fish" },
	deathCam = { "Death", true }, walk = { "Walk", "walk" }, run = { "Run", "run" } }
for key in pairs(CAM_SCENE) do IN_PROFILE[key] = { "cameraModes" } end
for key in pairs(ROW_HOVER) do IN_PROFILE[key] = { "handleFrames", "mouseover" } end
-- (Their demos: Cinematic's cameras on while they play, the scene ticked with
-- a camera picked, and cameras outside CineMode (the welcome window keeps it
-- off). Blank Slate has them all off: every camera's Test ran and nothing
-- moved, 2026-11-20. Back after, as a Vision's switches.)
for key, scene in pairs(CAM_SCENE) do
	DEMOS[key].switches = { "cameraModes" }
	DEMOS[key].sets = function()
		local trigger = ns.CAMERA_TRIGGER and ns.CAMERA_TRIGGER[scene[1]]
		local values = { outsideCineCameras = true }
		if trigger then
			values[trigger.sceneOff] = false
			if ns.db[trigger.camera] == trigger.off then values[trigger.camera] = scene[2] end
		end
		-- (Death Vision's page off holds its camera: on for the demo, without its dark. CameraRows.lua)
		if key == "deathCam" and ns.DeathPageHolds() then values.deathScreen, values.deathVisionDark = true, false end
		return values
	end
end
local function SceneOn(base, key)
	local trigger = CAM_SCENE[key] and ns.CAMERA_TRIGGER and ns.CAMERA_TRIGGER[CAM_SCENE[key][1]]
	if not trigger then return true end
	if key == "deathCam" and base.deathScreen == false and base.visionsAll ~= false then return false end -- (its page off)
	return not base[trigger.sceneOff] and base[trigger.camera] ~= trigger.off
end
local function On(base, key)
	local page = ns.PageSwitchOf(key)
	while page do
		if base[page] == false then return false end
		page = ns.PageSwitchOf(page)
	end
	return base[key] and true or false
end
-- The settings a profile's tags go by: the live ones for the profile being
-- tried (so a tile's switch, below, and your own changes show), with a
-- forced demo's switches as they were before it (db.showMeRestore); another
-- profile's, its base.
local function LiveSettings()
	local db = ns.db
	local restore = type(db.showMeRestore) == "table" and db.showMeRestore
	if not restore then return db end
	return setmetatable({}, { __index = function(_, k)
		local v = restore[k]
		if v == nil then return db[k] end
		if v == "nil" then return nil end
		return v
	end })
end
local function IsLive(name)
	return ns.db ~= nil and name ~= nil and ns.ProfileChosen() and name == ns.ActiveProfile()
end
local function SettingsOf(name)
	if IsLive(name) then return LiveSettings() end
	return ns.ProfileBase and ns.ProfileBase(name)
end
local function InSettings(key, base)
	local keys = IN_PROFILE[key]
	if not (keys and base) then return nil end
	if base.visualEffects == false and (key == "bars" or key == "tint") then return false end
	if key == "tint" and not ns.TintPartOn(base) then return false end
	if key == "tint" and base.tintPreset == "none" and not base.tintColorOn then return false end
	for _, each in ipairs(keys) do
		if not On(base, each) then return false end
	end
	if ANY_OF[key] then
		local any = false
		for _, each in ipairs(ANY_OF[key]) do
			if On(base, each) then any = true end
		end
		if not any then return false end
	end
	return SceneOn(base, key)
end
function ns.ShowMeInProfile(key, name)
	if not name then return nil end
	return InSettings(key, SettingsOf(name))
end

-- When a profile's look shows (the See it first row's tags): ns.ShowMeWhen(key,
-- profile) gives the tag ("In CineMode", "4 scenes", "Off"...), whether the
-- profile has it, and a sentence for the description box (nil for none).
-- The letterbox and tint by their Show in rows: Always, the CineMode tick
-- alone, Out of fights alone, else Sometimes. The camera by its scenes ticked
-- on (a built-in's own rows: copies and triggers of your own aren't in a profile).
local SHOW_LISTS = { "combatShow", "calmShow", "quietShow", "camShow", "worldShow", "cityShow", "bgShow",
	"instanceShow", "groupShow", "enemyShow", "friendlyShow" }
local EFFECT_OF = { bars = "letterbox", tint = "tint" }
local function Ticked(base, list, key)
	local on = type(base[list]) == "table" and base[list][key]
	if on == nil then on = ns.LIST_DEFAULTS[list] and ns.LIST_DEFAULTS[list][key] end
	return on and true or false
end
-- The names in a list, "A, B and C" (past max: "A, B and 3 more").
local function Names(list, max)
	if #list > max then
		local shown = {}
		for i = 1, max - 1 do shown[i] = list[i] end
		return (L["%s and %d more"]):format(table.concat(shown, ", "), #list - max + 1)
	end
	if #list == 1 then return list[1] end
	return (L["%s and %s"]):format(table.concat(list, ", ", 1, #list - 1), list[#list])
end
-- A profile's scenes ticked on, by name; cine: those that bring CineMode on;
-- picks: up to three of these to name for many (the scenes' own names don't
-- all read in a sentence: "resting with a listed buff (campfire)").
local PICKS = { { "Campfire", "sit by a campfire" }, { "Flight", "take a flight" }, { "Dance", "dance" },
	{ "Fishing", "fish" }, { "Sit", "sit down" } }
local function Scenes(base)
	local all, cine, on = {}, {}, {}
	for _, trigger in ipairs(ns.CAMERA_TRIGGERS or {}) do
		-- (A teleport's camera: Teleport Vision's own switch.)
		local paged = ns.TeleportPageCast and ns.TeleportPageCast(trigger.key)
		local plays = trigger.sceneOff and not base[trigger.sceneOff] and base[trigger.camera] ~= trigger.off
		if paged then plays = base.teleportVision and base.teleportVisionCamera end
		if plays then
			-- (its name, "Take a flight", mid-sentence: "take a flight")
			local name = ns.CameraTriggerName and ns.CameraTriggerName(trigger.key) or trigger.key
			name = tostring(name):gsub("^%u%l", string.lower)
			all[#all + 1] = name
			on[trigger.key] = true
			if trigger.cine and base[trigger.cine] then cine[#cine + 1] = name end
		end
	end
	local picks = {}
	for _, pick in ipairs(PICKS) do
		if on[pick[1]] and #picks < 3 then picks[#picks + 1] = L[pick[2]] end
	end
	return all, cine, picks
end
function ns.ShowMeWhen(key, name)
	local has = ns.ShowMeInProfile(key, name)
	if has == nil then return nil end
	if not has then return L["Off"], false, L["Not in this profile."] end
	local base = SettingsOf(name)
	local effect = EFFECT_OF[key]
	if effect then
		local row = "effect:" .. effect
		local rule = type(base.frameRules) == "table" and base.frameRules[row]
		if base[effect .. "Always"] then return L["Always"], true, L["All the time."] end
		local others = type(rule) == "string" and rule:find("%S") and true or false
		local quiet = false
		for _, list in ipairs(SHOW_LISTS) do
			if Ticked(base, list, row) then
				if list == "quietShow" then quiet = true else others = true end
			end
		end
		if quiet and not others then
			return L["Out of fights"], true, L["Whenever you're out of a fight."]
		end
		if not (others or quiet) then return L["Off"], false, L["Not in this profile."] end
		return L["Sometimes"], true, L["When its Show in row has it ticked."]
	end
	if key == "camera" then
		local scenes, _, picks = Scenes(base)
		if #scenes == 0 then return L["Off"], false, L["Not in this profile."] end
		local tag = #scenes == 1 and L["1 scene"] or (L["%d scenes"]):format(#scenes)
		if #scenes > 5 and #picks > 0 then
			return tag, true, (L["Plays at %d moments, like when you %s."]):format(#scenes, Names(picks, 3))
		end
		return tag, true, (L["Plays when you %s."]):format(Names(scenes, 5))
	end
	-- (Start in CineMode, the row's tick: as saved, which the tick changes for the level picked)
	if key == "fadeUI" then
		local fade
		if IsLive(name) then fade = base.fadeUI else fade = ns.ProfileSettings(name).fadeUI end
		if fade ~= false then
			return L["Out of fights"], true, L["Whenever you're out of a fight."]
		end
		return L["With cameras"], true, L["Only while a camera brings CineMode on: Start in CineMode is off."]
	end
	if key == "vitals" then return L["Low health"], true, L["As your health drops."] end
	if key == "tele" then return L["On hearth"], true, L["As you hearth or teleport."] end
	if key == "shoulder" then
		return L["On"], true, L["Over your shoulder outdoors, off your mount and out of dungeons and raids."]
	end
	return L["On"], true, nil
end

-- A feature's switch (the welcome window's tiles): on or off in the profile
-- being tried, its live settings. ns.ShowMeCanSwitch(key): it has one;
-- ns.ShowMeOn(key): it's on now (as ShowMeInProfile has it, a demo's own
-- switches not counted); ns.ShowMeSwitch(key, on): turned on or off, and
-- what it changed, { setting = value before } ("nil" for none; a list's row
-- as "list|row"), for an Undo. Not in a fight. batch: several in a row, the
-- settings refreshed once after (ns.ShowMeSwitched()).
-- On: its settings and every page switch over them; a Show in look (the
-- letterbox, the tint) with nothing ticked gets Out of fights; the camera
-- with no scenes gets the cameras' scenes; the Shoulder Cam's one-time
-- question answered yes (its line on the tile says so). Off: only its own
-- setting (the last of IN_PROFILE's), the pages over it left as they are; a
-- camera's scene; the camera, the Cameras page.
local OWN_OFF = { camera = "cameraModes", fadeUI = "handleFrames" }
function ns.ShowMeCanSwitch(key)
	if PageOf(key) then return PageKeys(key) ~= nil end
	return IN_PROFILE[key] ~= nil and DEMOS[key] ~= nil
end
function ns.ShowMeOn(key)
	if not ns.db then return false end
	-- (a page link's: its switch as the settings window shows it)
	local page = PageOf(key)
	if page then return ns.PageSwitchOff ~= nil and not ns.PageSwitchOff(page) end
	-- (the tag's: a Show in look with nothing ticked is off too)
	local name = ns.ActiveProfile()
	if IsLive(name) then return select(2, ns.ShowMeWhen(key, name)) == true end
	return InSettings(key, LiveSettings()) and true or false
end
function ns.ShowMeSwitch(key, on, batch)
	if not ns.ShowMeCanSwitch(key) or InCombatLockdown() or not ns.db then return nil end
	-- (A demo's own switches back first: they'd be put back over this after.)
	ns.StopShowMe()
	local db, changed = ns.db, {}
	local function Set(k, v)
		if db[k] == v then return end
		if changed[k] == nil then changed[k] = db[k] == nil and "nil" or db[k] end
		db[k] = v
	end
	local function SetRow(list, row, v)
		if type(db[list]) ~= "table" then db[list] = {} end
		local id = list .. "|" .. row
		if db[list][row] == v then return end
		if changed[id] == nil then
			local was = db[list][row]
			changed[id] = was == nil and "nil" or was
		end
		db[list][row] = v
	end
	-- (A page link: the pages over it on first, then its own switch flipped as
	-- a click on it would, so the page does what its box does; what it changed
	-- kept for Undo.)
	local pageKeys = PageKeys(key)
	if pageKeys then
		if on then
			for _, each in ipairs(pageKeys) do
				local k = ns.PageSwitchOf(each)
				while k do
					Set(k, true)
					k = ns.PageSwitchOf(k)
				end
			end
		end
		if ns.ShowMeOn(key) ~= on then
			local before = {}
			for _, each in ipairs(pageKeys) do before[each] = db[each] end
			ns.FlipPageSwitch(PageOf(key))
			for _, each in ipairs(pageKeys) do
				if db[each] ~= before[each] and changed[each] == nil then
					changed[each] = before[each] == nil and "nil" or before[each]
				end
			end
		end
		if not batch then ns.ShowMeSwitched() end
		return changed
	end
	local trigger = CAM_SCENE[key] and ns.CAMERA_TRIGGER and ns.CAMERA_TRIGGER[CAM_SCENE[key][1]]
	if on then
		for _, each in ipairs(ANY_OF[key] or {}) do Set(each, true) end
		for _, each in ipairs(IN_PROFILE[key]) do
			local k = each
			while k do
				Set(k, true)
				k = ns.PageSwitchOf(k)
			end
		end
		if trigger then
			Set(trigger.sceneOff, false)
			if db[trigger.camera] == trigger.off then Set(trigger.camera, CAM_SCENE[key][2]) end
		end
		local effect = EFFECT_OF[key]
		if effect then
			Set("visualEffects", true)
			if key == "tint" and not ns.TintPartOn(db) then
				Set("tintPage", true)
				Set("tintStyle", true)
			end
			if key == "tint" and db.tintPreset == "none" and not db.tintColorOn then
				Set("tintPreset", ns.DEFAULTS.tintPreset ~= "none" and ns.DEFAULTS.tintPreset or "zonetime")
			end
			if not ns.ShowMeOn(key) then
				SetRow("quietShow", "effect:" .. effect, true)
			end
		end
		if key == "camera" and #(Scenes(db)) == 0 then
			for _, scene in pairs(CAM_SCENE) do
				local t = ns.CAMERA_TRIGGER and ns.CAMERA_TRIGGER[scene[1]]
				if t then
					Set(t.sceneOff, false)
					if db[t.camera] == t.off then Set(t.camera, scene[2]) end
				end
			end
		end
		if key == "shoulder" and ns.ShoulderCamAgree then ns.ShoulderCamAgree() end
	else
		if trigger then
			Set(trigger.sceneOff, true)
		elseif ANY_OF[key] then
			for _, each in ipairs(ANY_OF[key]) do Set(each, false) end
		elseif key == "tint" then
			for _, each in ipairs({ "tintPage", "tintStyle", "tintColorOn" }) do Set(each, false) end
		else
			local keys = IN_PROFILE[key]
			Set(OWN_OFF[key] or keys[#keys], false)
		end
	end
	if not batch then ns.ShowMeSwitched() end
	return changed
end
function ns.ShowMeSwitched()
	if ns.SettingsChanged then ns.SettingsChanged(true) end -- (one switch, not a profile: no snap)
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	if ns.RefreshOutsideCine then ns.RefreshOutsideCine(true) end
	Notify()
end
-- Changes from ns.ShowMeSwitch put back (the welcome window's Undo).
function ns.ShowMeUnswitch(changed)
	local db = ns.db
	if not (db and type(changed) == "table") or InCombatLockdown() then return false end
	ns.StopShowMe()
	for id, was in pairs(changed) do
		if was == "nil" then was = nil end
		local list, row = id:match("^([^|]+)|(.+)$")
		if list then
			if type(db[list]) == "table" then db[list][row] = was end
		else
			db[id] = was
		end
	end
	ns.ShowMeSwitched()
	return true
end

-- The orbit: the camera turns round you, easing in and out. It claims the
-- view as Cinematic's cameras do (Core.lua's camera lock), and turns by
-- stepping your turn speed setting, held while it does and put back after,
-- as Chat Cam does (ChatCam.lua, which has the why of each step): from rest
-- the lowest setting goes in with a creep too slow to see, the move sent
-- over it a moment later (a move started at speed jumps a frame); the
-- setting's sent only once it's changed enough, and never under 1 (lower,
-- the game turns at full speed); your setting's back a moment after the
-- move stops (else its last frame can run at yours). Your own camera input
-- stops it at once.
-- zoom (yards): the camera also goes out that far and back in as it turns,
-- out to the middle of the turn and back by its end, easing each way (Auto
-- Cams', the user 2026-12-09). Steered as Camera.lua's slow zoom is
-- (CorrectZoomToward: the game doesn't go exactly the distance asked): each
-- frame a small part of the gap to the path asked for, never past where the
-- commands sent already have it heading, at your own zoom speed (no setting
-- held: a scroll of yours mid-demo stops it with nothing to put back). From
-- too near your farthest to go out, it goes in and back out instead.
local WHO, YAW = "showme", "cameraYawMoveSpeed"
local ZOOM_GAIN, ZOOM_DEADBAND = 0.15, 0.05 -- (Camera.lua's: share of the gap a frame, yards close enough)
local ZOOM_BACK_BY = 0.4 -- seconds before the end the path's back where it began
local ORBIT_TURN = 180    -- degrees, over the demo's seconds
local ORBIT_EASE = 1      -- seconds to full speed, and from it at the end
local MIN_SETTING = 1     -- the lowest speed setting sent
local PRIME_SHARE = 0.001 -- the creep's share of the setting
local PRIME_TIME = 0.2    -- seconds the creep runs before the move
local SETTING_CHANGE = 0.05 -- setting changes smaller than this share aren't sent (each write costs the game ~0.7 ms)
local RESTORE_DELAY = 0.3 -- seconds after the move stops before your setting's back
local orbitFrame = CreateFrame("Frame")
local orbit -- { startAt, endAt, speed, moving, sent; zoomFrom, zoomBy, aim, lastZoom }
local restoring = 0 -- (stops whose setting isn't back yet: the lock counts them)

-- back: the demo stopped (its Stop, the window closed): the zoom sent back to
-- where it began, in one move. Not when you took the camera (the camera lock's
-- letGo, what you did as the first argument) or another camera has it: nothing
-- that fights yours. (Till 2026-12-10 stopped partway, it stayed up to 4 yd out.)
local function StopOrbit(_, back)
	if not orbit then return end
	local was = orbit
	orbit = nil
	ns.SetOnUpdate(orbitFrame, nil)
	ns.CallCameraFunction("MoveViewRightStop")
	if back and was.zoomBy then
		-- (From where the moves sent have it heading, not where it is yet.)
		local gap = was.zoomFrom - was.aim
		if math.abs(gap) > ZOOM_DEADBAND then
			ns.CameraCall(WHO, gap > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(gap))
		end
	end
	restoring = restoring + 1
	C_Timer.After(RESTORE_DELAY, function()
		restoring = restoring - 1
		-- (not if another orbit's begun: it holds the setting now)
		if not orbit then ns.ReleaseSpeed(WHO, YAW) end
	end)
end

local function OrbitStep()
	local now = GetTime()
	if now >= orbit.endAt then
		StopOrbit()
		return
	end
	if not orbit.moving then
		-- (the creep's run long enough: the move over it, at full share)
		if now < orbit.startAt then return end
		if not ns.CameraCall(WHO, "MoveViewRightStart", 1) then
			StopOrbit()
			return
		end
		orbit.moving = true
	end
	local p = math.max(0, math.min(1, (now - orbit.startAt) / ORBIT_EASE, (orbit.endAt - now) / ORBIT_EASE))
	p = p * p * (3 - 2 * p)
	local setting = math.max(MIN_SETTING, orbit.speed * p)
	if math.abs(setting - orbit.sent) > orbit.sent * SETTING_CHANGE then
		ns.SetHeldSpeed(WHO, YAW, setting)
		orbit.sent = setting
	end
	if orbit.zoomBy then
		-- (Out and back: sin² of the turn's share, still at both ends and at
		-- the farthest. Then the gap to it, as CorrectZoomToward.)
		local u = math.min(1, (now - orbit.startAt) / (orbit.endAt - ZOOM_BACK_BY - orbit.startAt))
		local s = math.sin(math.pi * u)
		local desired = orbit.zoomFrom + orbit.zoomBy * s * s
		local zoom = GetCameraZoom()
		if math.abs(zoom - orbit.lastZoom) < 0.002 then orbit.aim = zoom end
		orbit.lastZoom = zoom
		local err, ahead = desired - zoom, desired - orbit.aim
		if math.abs(err) > ZOOM_DEADBAND and (ahead > 0) == (err > 0) then
			local ask = math.min(math.abs(err) * ZOOM_GAIN, math.abs(ahead))
			if ns.CameraCall(WHO, err > 0 and "CameraZoomOut" or "CameraZoomIn", ask) then
				orbit.aim = orbit.aim + (err > 0 and ask or -ask)
			end
		end
	end
end

local function StartOrbit(seconds, turn, zoom)
	if not ns.ClaimCamera(WHO) then return false end
	ns.SetHeldSpeed(WHO, YAW, MIN_SETTING)
	if not ns.CameraCall(WHO, "MoveViewRightStart", PRIME_SHARE) then
		ns.ReleaseSpeed(WHO, YAW)
		return false
	end
	local now = GetTime()
	-- (Full speed for the turn in all: each ease covers half its time's
	-- worth, so the two together one ease's.)
	local turning = seconds - PRIME_TIME
	orbit = { startAt = now + PRIME_TIME, endAt = now + seconds, sent = MIN_SETTING,
		speed = (turn or ORBIT_TURN) / math.max(1, turning - ORBIT_EASE) }
	if zoom and GetCameraZoom then
		local from = GetCameraZoom()
		-- (Your farthest: 15 yards a step of the max zoom factor, as
		-- ShoulderCalibrate.lua reads it. No room out: in instead.)
		local farthest = 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1)
		if from + zoom > farthest then zoom = -math.min(zoom, math.max(0, from - 1)) end
		orbit.zoomFrom, orbit.zoomBy, orbit.aim, orbit.lastZoom = from, zoom, from, from
	end
	ns.SetOnUpdate(orbitFrame, OrbitStep)
	return true
end

if ns.RegisterCamera then
	ns.RegisterCamera(WHO, function() return orbit ~= nil or restoring > 0 end, StopOrbit)
end

-- A forced demo's switches (def.switches): a Vision's test reads its own
-- settings through its switch, so with the switch off (before a level's
-- picked every one is: Profiles.lua's OFF_UNTIL_PICKED) it drew nothing,
-- 2026-11-20 (Vitals, Roll, Death Vision, the time of day title). On while
-- it plays, with every switch over them, and back after; kept in
-- db.showMeRestore meanwhile, so a /reload mid-demo puts them back at login.
local function SwitchesOn(def)
	local db, saved = ns.db, {}
	for _, key in ipairs(def.switches) do
		local each = key
		while each do
			if db[each] ~= true and saved[each] == nil then
				saved[each] = db[each] == nil and "nil" or db[each]
				db[each] = true
			end
			each = ns.PageSwitchOf(each)
		end
	end
	-- (and other values it needs, def.sets: a camera's scene and camera)
	for key, value in pairs(def.sets and def.sets() or {}) do
		if db[key] ~= value and saved[key] == nil then
			saved[key] = db[key] == nil and "nil" or db[key]
			db[key] = value
		end
	end
	db.showMeRestore = next(saved) and saved or nil
	if ns.RefreshOutsideCine then ns.RefreshOutsideCine(true) end
	if def.sets and ns.CameraRowsChanged then ns.CameraRowsChanged() end
end
local function SwitchesBack()
	local db = ns.db
	local saved = db and db.showMeRestore
	if type(saved) ~= "table" then return end
	db.showMeRestore = nil
	for key, value in pairs(saved) do
		if value == "nil" then db[key] = nil else db[key] = value end
	end
	if ns.RefreshOutsideCine then ns.RefreshOutsideCine(true) end
	if ns.RefreshRollWindow then ns.RefreshRollWindow() end
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
end
local loginFrame = CreateFrame("Frame")
loginFrame:RegisterEvent("PLAYER_LOGIN")
loginFrame:SetScript("OnEvent", function() SwitchesBack() end)
-- (A profile switched mid-demo, a level picked: the demo stops first, its
-- switches back on the profile it was on. After, they'd go onto the new
-- one's settings, a Vision it has turned off. Profiles.lua loads first.)
if ns.SetProfile then
	local SetProfile = ns.SetProfile
	ns.SetProfile = function(...)
		if ns.StopShowMe then ns.StopShowMe() end
		return SetProfile(...)
	end
end

-- A frame faded and its mouse let through (MouseOff), and back.
local function Unfade(frame, alpha, mice)
	frame:SetAlpha(alpha)
	for _, each in ipairs(mice) do
		if each.click then each.frame:EnableMouse(true) end
		if each.wheel then each.frame:EnableMouseWheel(true) end
		if each.backdrop then each.frame:SetBackdropColor(unpack(each.backdrop)) end
	end
end

-- (Anything but the tour moving on also ends the tour: a Stop, the window
-- closing, a profile switched, a fight.)
function ns.StopShowMe()
	local run = current
	if run then
		current = nil
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
		if run.def.effects then
			ns.effectsDemo = nil
			ns.letterboxDirty = true
			if ns.RefreshTint then ns.RefreshTint() end
		end
		if run.def.camera then StopOrbit(nil, true) end
		if run.def.stop then pcall(run.def.stop) end
		if run.switched then SwitchesBack() end
		if run.hidden then Unfade(run.hidden, run.alpha, run.mice) end
	end
	if not advancing and tour then TourEnd() end
	if run then Notify() end
end

-- A demo running for at least seconds more (the welcome window's tint
-- strength slider, dragged while the Tint demo plays).
function ns.ShowMeKeep(key, seconds)
	local run = current
	if run and run.key == key then run.untilAt = math.max(run.untilAt, GetTime() + seconds) end
end

local function Tick()
	local run = current
	if not run then return end
	local itself = (run.def.camera and not orbit) or (run.def.running and not run.def.running())
	if itself or GetTime() >= run.untilAt then
		-- (Ended by itself, its time up or you moved: a tour goes on to its next.
		-- Which, kept for the kit test's lengths step: "itself" or "time".)
		ns.showMeEndedBy = itself and "itself" or "time"
		advancing = true
		ns.StopShowMe()
		advancing = false
		if tour then TourNext() end
	end
end

-- seconds: how long, in place of the demo's own (the tour's Emote Vision).
-- fadeAll: hideFrame faded for every demo, not just the camera and fade ones;
-- a once demo then held ONCE_HOLD seconds, the window faded, its eye
-- searching (WoW Forever's new welcome window, the user 2026-12-08: "why
-- dont all the demos fade the menu?"; the old window and the Profiles page
-- as they were).
-- True if it started (a once demo: shown).
local ONCE_HOLD = 6
function ns.ShowMe(key, hideFrame, force, seconds, fadeAll)
	if ns.ShowMeRunning(key) then
		ns.StopShowMe()
		return false
	end
	ns.StopShowMe()
	local def = DEMOS[key]
	if not def or ns.ShowMeBlocked(key, force) then return false end
	-- (Another camera of ours moving the view, or you: none.)
	-- (def.seconds: a number, or a function giving it from your settings.)
	local out = hideFrame ~= nil and fadeAll == "hide"
	seconds = seconds or (type(def.seconds) == "function" and def.seconds(out)) or def.seconds
	if def.camera and not StartOrbit(seconds, def.turn, def.zoom) then return false end
	-- (Not for a once demo: nothing's left running to put them back after.)
	local switched = force and def.switches and not def.once and not InCombatLockdown()
	if switched then SwitchesOn(def) end
	local started, err = true, nil
	if def.start then started, err = pcall(def.start, hideFrame, out) end
	if not started then
		ns.Log("showme", ("%s didn't start: %s"):format(key, tostring(err)))
		if switched then SwitchesBack() end
		return false
	end
	if def.once and not (fadeAll and hideFrame) then return true end
	if def.effects then
		ns.effectsDemo = def.opening and def.opening() or def.effects
		ns.letterboxDirty = true
		if ns.RefreshTint then ns.RefreshTint() end
	end
	current = { key = key, def = def, startAt = GetTime(), untilAt = GetTime() + (seconds or ONCE_HOLD),
		switched = switched }
	if (def.camera or def.fade or fadeAll) and hideFrame then
		-- (Faded, the world showing through, and the mouse passing through
		-- it to the world: Escape still closes it.)
		current.hidden, current.alpha, current.mice = hideFrame, hideFrame:GetAlpha(), {}
		hideFrame:SetAlpha(fadeAll == "hide" and 0 or FADED_ALPHA)
		MouseOff(hideFrame, current.mice)
		GameTooltip:Hide()
	end
	ticker = C_Timer.NewTicker(0.2, Tick)
	-- (Its demo flags hold the update tick's full pace, ns.Pace: asleep out of CineMode, at once.)
	if ns.WakeTickLook then ns.WakeTickLook("show me") end
	Notify()
	return true
end

-- The tour (the welcome window's Watch the tour, and the shelf's Play all):
-- steps, each { key, seconds (nil: its own), skip (true: left out) }, played
-- one after another, the window faded the whole way (the plan's open
-- question, leaned yes). Each goes on as the last ends by itself, its time
-- up or you moved (the AFK Cam stops on input): a step that can't play is
-- passed over. A once demo (a card) is held TOUR_ONCE seconds. Stop, the
-- window closing, a profile switched or a fight ends it.
local TOUR_ONCE = 6
function TourEnd()
	local was = tour
	if not was then return end
	tour = nil
	if was.timer then was.timer:Cancel() end
	if was.hidden then Unfade(was.hidden, was.alpha, was.mice) end
	Notify()
end
function TourNext()
	local t = tour
	if not t then return end
	t.holdKey = nil
	t.i = t.i + 1
	local step = t.steps[t.i]
	if not step then return TourEnd() end
	advancing = true
	local started = ns.ShowMe(step.key, t.hideFrame, true, step.seconds)
	advancing = false
	if tour ~= t or current then return end
	if started then
		-- (shown and done: held a moment, then on)
		t.holdKey = step.key
		t.timer = C_Timer.NewTimer(TOUR_ONCE, function()
			t.timer = nil
			if tour == t then TourNext() end
		end)
		Notify()
	else
		ns.Log("showme", "tour: passed over " .. step.key)
		return TourNext()
	end
end
-- Starts it (again: stops). False with nothing it can play now.
function ns.ShowMeTour(steps, hideFrame)
	if tour then
		ns.StopShowMe()
		return false
	end
	ns.StopShowMe()
	if InCombatLockdown() then return false end
	local list = {}
	for _, step in ipairs(steps) do
		if not step.skip and ns.ShowMeAvailable(step.key) and not ns.ShowMeBlocked(step.key, true) then
			list[#list + 1] = step
		end
	end
	if #list == 0 then return false end
	tour = { steps = list, i = 0, hideFrame = hideFrame }
	if hideFrame then
		tour.hidden, tour.alpha, tour.mice = hideFrame, hideFrame:GetAlpha(), {}
		hideFrame:SetAlpha(FADED_ALPHA)
		MouseOff(hideFrame, tour.mice)
		GameTooltip:Hide()
	end
	TourNext()
	return true
end
function ns.ShowMeTouring() return tour ~= nil end
-- What's playing now, for the notice: its key (a tour's held card too), and
-- during a tour its place: n of N.
function ns.ShowMeNow()
	local key = current and current.key or (tour and tour.holdKey)
	if not key then return nil end
	return key, tour and tour.i, tour and #tour.steps
end
-- How much of the playing demo is left, 1 at its start to 0 at its end (the
-- welcome window's time-left line); nil with none playing. (A demo that ends
-- by itself sooner, its camera stopped, just ends before 0.)
function ns.ShowMeLeft()
	local run = current
	if not run then return nil end
	-- (Its length too, second: the kit test's lengths step reads it.)
	local span = run.untilAt - run.startAt
	if span <= 0 then return 0, 0 end
	return math.max(0, math.min(1, (run.untilAt - GetTime()) / span)), span
end
-- (A fight begins: the tour ends, before the lock.)
local tourFrame = CreateFrame("Frame")
tourFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
tourFrame:SetScript("OnEvent", function() if tour then ns.StopShowMe() end end)
