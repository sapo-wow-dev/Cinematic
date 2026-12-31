-- Cinematic: Controller Forever, a whole controller layer on Forever's
-- gamepad UI (its buttons and wheels round the game's gamepad bar, and 14
-- parts of its own: loot rolls, a flight timer, a talk box, a meter...).
-- (How it works: Tools/addon-kit/addons/ControllerForever.md.)
--
-- Its Layout fade (Layout Opacity under 100%, Show on Press, Hide While
-- Mounted / Resting) sets Forever's gamepad bar and its own buttons to its
-- alpha ten times a second and never lets go of the bar: with CineMode fading
-- the same bar, the two took turns and it flickered (a player's "my button
-- layers... trying to fade but then can't", run q4ce7). The bar and its
-- buttons follow its alpha now, hooked, so CineMode fades on top of what it
-- sets: nothing to fight, and the bar still fades (the clash finder's Ours,
-- from the start: Conflicts.lua).
--
-- Its button picture (ControllerForeverPadDisplay), trigger icons and the
-- icons inside the game's buttons copy the bar's own alpha themselves: left
-- to that. Its frames that stand in for the game's fade with that row (its
-- cast bar, crosshair, totem bar, meter, stance chip, bag counter); its own
-- parts get rows of their own on the Addons page.
--
-- Its skins set the game's frames' alpha (chat, minimap, meter, unit
-- frames), and its "Off" windows, Hide Your Frame in a Party and the XP Ring
-- hold game frames at alpha 0 with a SetAlpha hook: each one it touches is
-- followed from then on, and those it holds at 0 are left to it.
local _, ns = ...
local _, hooksecurefunc = ns.TimedFile("Support/ControllerForever.lua")
local L = ns.L

local ADDON = "ControllerForever"
local LABEL = "Controller Forever"

-- Its own parts, each a row of its own (one frame, one row). All but the
-- flight timer are off in its menu to start with.
local ROWS = {
	{ "cfFlightTimer", "ControllerForeverFlightTimer", "Controller Forever flight timer", "CF flight timer",
		L["its bar with where you fly to and the time left, on a flight path"] },
	{ "cfEnemyList", "ControllerForeverEnemyList", "Controller Forever enemy list", "CF enemy list",
		L["its list of the enemies in your fight, and their letters on the nameplates"], true },
	{ "cfMissingBuffs", "ControllerForeverMissingBuffs", "Controller Forever missing buffs", "CF missing buffs",
		L["its icons for the buffs you're missing"] },
	{ "cfBuffsUp", "ControllerForeverBuffsUp", "Controller Forever buffs up", "CF buffs up",
		L["its icons for the watched buffs you have, with their time left"] },
	{ "cfPetAbilities", "ControllerForeverPetAbilities", "Controller Forever pet abilities", "CF pet abilities",
		L["its row of your pet's abilities"], true },
	{ "cfProcAlerts", "ControllerForeverProcAlerts", "Controller Forever proc alerts", "CF proc alerts",
		L["its icons when a spell lights up"], true },
	{ "cfBuffRadar", "ControllerForeverBuffRadar", "Controller Forever buff radar", "CF buff radar",
		L["its line for the party members missing a buff"] },
	{ "cfBuffRadar2", "ControllerForeverBuffRadar2", "Controller Forever buff radar 2", "CF buff radar 2",
		L["its second buff radar line"] },
	{ "cfBuffRadar3", "ControllerForeverBuffRadar3", "Controller Forever buff radar 3", "CF buff radar 3",
		L["its third buff radar line"] },
	{ "cfDispelRadar", "ControllerForeverDispelRadar", "Controller Forever dispel radar", "CF dispel radar",
		L["its line for the party members you can dispel"] },
	{ "cfPurgeRadar", "ControllerForeverPurgeRadar", "Controller Forever purge radar", "CF purge radar",
		L["its picture of the Magic buff you can take off your target"] },
	{ "cfRezRadar", "ControllerForeverRezRadar", "Controller Forever rez radar", "CF rez radar",
		L["its line for the dead party members you can bring back"] },
	{ "cfGatherList", "ControllerForeverGatherList", "Controller Forever gather list", "CF gather list",
		L["its list of the herbs and ore near you"] },
	{ "cfCompass", "ControllerForeverCompass", "Controller Forever compass", "CF compass",
		L["its strip with the way you face, and the way to your map pin or quest"] },
	{ "cfInfoBar", "ControllerForeverInfoBar", "Controller Forever info bar", "CF info bar",
		L["its slim bar with your gold, bags, clock and more"] },
	{ "cfMyKeys", "ControllerForeverKeyBarmine", "Controller Forever My Keys", "CF My Keys",
		L["its Keyboard Mode bar with what you put on keys yourself"], true },
	{ "cfRotationStrip", "ControllerForeverRotationStrip", "Controller Forever rotation", "CF rotation",
		L["its strip of the spells your rotation casts next"] },
	{ "cfHealthOrb", "ControllerForeverHealthOrb", "Controller Forever health orb", "CF health orb",
		L["its glass ball with your health"], true },
	{ "cfPowerOrb", "ControllerForeverPowerOrb", "Controller Forever power orb", "CF power orb",
		L["its glass ball with your mana, rage or energy"], true },
	-- (One marker on a nameplate for each kind of target, one look. Each
	-- ignores its plate's alpha, PlateMarker.lua:264: the plate's row can't fade it.)
	{ "cfTargetMarker", { "ControllerForeverPlateMarker_target", "ControllerForeverPlateMarker_enemy",
		"ControllerForeverPlateMarker_friend", "ControllerForeverPlateMarker_interact" },
		"Controller Forever marker", "CF marker",
		L["its marker over the nameplate of your target, or of who you'd target next"], true },
	-- (No names: found by ScanFrames.)
	{ "cfBodyArcs", nil, "Controller Forever arcs", "CF arcs",
		L["its arcs of your health and power around your character"], true },
	{ "cfDotGlow", nil, "Controller Forever DoT glows", "CF DoT glows",
		L["its glowing pictures of your damage over time spells on your target"], true },
}
-- Mid-screen, or on a nameplate: the mouse there isn't the mouse on it (ns.HoverByRect).
local NO_RECT = { cfProcAlerts = true, cfPurgeRadar = true, cfRotationStrip = true, cfTargetMarker = true, cfBodyArcs = true, cfDotGlow = true }
for _, row in ipairs(ROWS) do
	table.insert(ns.ADDON_FRAMES, {
		key = row[1], addon = ADDON, names = type(row[2]) == "table" and row[2] or { row[2] }, label = row[3], short = row[4], about = row[5],
		-- (Those that set their own alpha: followed at once.)
		hookAlpha = row[6] or nil,
		noRectHover = NO_RECT[row[1]],
	})
end

-- Its buttons its Layout fade sets (Layout.lua:2872-2880: fadeTargets), and
-- the face spells' holder: on UIParent, not the bar, so they need the bar's
-- row of their own (PadDisplay.lua:1692, Shoulders.lua:6875, RuleBar.lua:2540,
-- SideBars.lua:641).
local SHOULDER_KEYS = { "LB", "RB", "L3", "R3", "L4", "R4", "L5", "R5", "E1", "E2", "E3", "E4", "XB",
	"G1", "G2", "G3", "G4", "G5", "ST", "SE", "LT", "RT" }
local function LayoutFaded()
	local names = {}
	for _, key in ipairs(SHOULDER_KEYS) do names[#names + 1] = "ControllerForeverShoulder" .. key end
	for _, side in ipairs({ "Left", "Right", "3", "4", "5", "6" }) do
		names[#names + 1] = "ControllerForeverSideBar" .. side
	end
	return names
end
ns.ControllerForeverLayoutFaded = LayoutFaded -- (Tools/offline/controllerforever.lua)

local function CF() return rawget(_G, "ControllerForever") end
local function Part(key)
	local cf = CF()
	local part = type(cf) == "table" and rawget(cf, key)
	return type(part) == "table" and part or nil
end
local function Call(part, fn, ...)
	if not part or type(part[fn]) ~= "function" then return nil end
	local ok, a = pcall(part[fn], ...)
	if ok then return a end
	return nil
end

-- Game frames its skins set (Skins.lua:6066 windowAlphaSet: chat windows,
-- the chat dock, MinimapCluster, the damage meter, unit frames and party
-- holders) and its chat tabs (pushed back to their skin alpha: Skins.lua:2232,
-- 2387): followed, hooked, from the first time it touches one.
local followed = {}
local function Follow(frame)
	if type(frame) ~= "table" or type(frame.GetName) ~= "function" then return end
	local ok, name = pcall(frame.GetName, frame)
	if not ok or type(name) ~= "string" or followed[name] or name:find("^ControllerForever") then return end
	followed[name] = true
	-- (Let go at the alpha it just set: put back to the one ours faded from,
	-- your first opacity change each session snapped back. Audit 2026-12-11.)
	ns.FollowOwnAlpha({ name }, true, nil, true)
	ns.Log("support", ("Controller Forever: %s's alpha set by its skin: followed"):format(name))
end
ns.ControllerForeverFollowed = followed -- (the support test)

local function FollowChatTabs()
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local tab = _G["ChatFrame" .. i .. "Tab"]
		if type(tab) == "table" and rawget(tab, "crSkinAlpha") ~= nil then Follow(tab) end
	end
end

-- Its "Off" windows, your frame in a party and the XP bar under its XP Ring
-- (Layout.lua:4659 isOff, held at 0 by its SetAlpha hook: :4583): left to it.
local function HeldOff(frame)
	local layout = Part("Layout")
	if not layout or type(layout.gameWindowOff) ~= "function" then return nil end
	local ok, name = pcall(frame.GetName, frame)
	if not ok or type(name) ~= "string" then return nil end
	local okOff, off = pcall(layout.gameWindowOff, name)
	if okOff and off then return LABEL end
	return nil
end
-- The names it holds at 0 now, kept: our frames are gone over again (a
-- whole rebuild) only when they change. Its XP Ring asks on every XP gain and
-- its party hide on every roster change, each a rebuild before (audit
-- 2026-12-11). Only the names it can hold: its Off list
-- (ControllerForeverDB.gameWindowsOff), the XP bar and your frame
-- (Layout.lua:4659 isOff). No garbage: two tables swapped, wiped.
local offNow, offWas, askOff, offPrimed = {}, {}, nil, false
local function AskOff(name)
	if type(name) ~= "string" or offNow[name] then return end
	local ok, off = pcall(askOff, name)
	if ok and off then offNow[name] = true end
end
local function OffChanged()
	local layout = Part("Layout")
	askOff = layout and rawget(layout, "gameWindowOff")
	if type(askOff) ~= "function" then return end
	wipe(offNow)
	local db = rawget(_G, "ControllerForeverDB")
	local list = type(db) == "table" and rawget(db, "gameWindowsOff")
	if type(list) == "table" then
		for name in pairs(list) do AskOff(name) end
	end
	AskOff(rawget(layout, "RING_HIDE_FRAME"))
	AskOff(rawget(layout, "GROUP_HIDE_FRAME"))
	local same = true
	for name in pairs(offNow) do
		if not offWas[name] then same = false break end
	end
	if same then
		for name in pairs(offWas) do
			if not offNow[name] then same = false break end
		end
	end
	offNow, offWas = offWas, offNow
	-- (The first look, as it loads: what the frames pass asks anyway.)
	if same or not offPrimed then
		offPrimed = true
		return
	end
	ns.frameYieldStamp = (ns.frameYieldStamp or 0) + 1
	ns.framesWake = "Controller Forever window off"
	if ns.WakeTick then ns.WakeTick("Controller Forever window off") end
	ns.Log("support", "Controller Forever: the frames it holds at 0 changed: ours gone over again")
end

-- The game's aura containers it draws its buff icons in: each made on UIParent
-- and only anchored to its row (MissingBuffs.lua:1013 lights, :1228 Buffs Up,
-- ProcAlerts.lua:710), so fading the row left the icons up (the user,
-- 2026-12-19). It sets their alpha itself (shown 1, idle 0): followed, hooked.
local function AddOwn(frame, key)
	if type(frame) == "table" and not ns.IsFaded(frame) and ns.IsAddonFramesOn(key) then
		ns.AddFoundFrame(frame, "addon:" .. key, true, true)
	end
end
local function AddContainer(owner, key)
	AddOwn(type(owner) == "table" and rawget(owner, "container"), key)
end
local function AddEach(list, field, key)
	if type(list) ~= "table" then return end
	for _, item in pairs(list) do AddOwn(type(item) == "table" and rawget(item, field), key) end
end
local function ScanContainers()
	local buffs = Part("MissingBuffs")
	if buffs then
		AddContainer(rawget(buffs, "up"), "cfBuffsUp")
		local lights = rawget(buffs, "lights")
		if type(lights) == "table" then
			for _, light in pairs(lights) do AddContainer(light, "cfMissingBuffs") end
		end
	end
	local procs = Part("ProcAlerts")
	if procs then AddContainer(rawget(procs, "light"), "cfProcAlerts") end
	-- Its proc art round you (Proc Alerts: Show As), a container a buff and a
	-- frame of its own an ability (ProcArt.lua:533, 683): with its proc alerts.
	local art = Part("ProcArt")
	if art then
		AddEach(rawget(art, "lights"), "c", "cfProcAlerts")
		AddEach(rawget(art, "mine"), "f", "cfProcAlerts")
	end
	local glows = Part("DotGlow") -- (DotGlow.lua:301)
	if glows then AddEach(rawget(glows, "lights"), "c", "cfDotGlow") end
	local arcs = Part("BodyArcs") -- (BodyArcs.lua:350)
	if arcs then AddOwn(rawget(arcs, "frame"), "cfBodyArcs") end
	-- Its lockout icons, hung on its cooldown row, which fades with the gamepad
	-- bars (Lockouts.lua:426).
	local locks = Part("Lockouts")
	local state = locks and rawget(locks, "state")
	local units = type(state) == "table" and rawget(state, "units")
	if type(units) == "table" then
		for _, unit in pairs(units) do
			local holder = type(unit) == "table" and rawget(unit, "container")
			if type(holder) == "table" and not ns.IsFaded(holder) then
				ns.AddFoundFrame(holder, "gamepadbars", true, true)
			end
		end
	end
end

-- Frames with no name: its totem range covers over its totem bar's slots
-- (TotemRange.lua:205, on UIParent), its enemy letters' holder
-- (EnemyList.lua:1458) and its aura containers above. Picked up by the frames
-- pass's search.
-- (No look of its buttons taken from its Layout state here: its own writes,
-- followed, are its look. After its login fade alone it's given back once,
-- VeilOver above.)
local function ScanFrames()
	ScanContainers()
	local totems = Part("Totems")
	local range = totems and rawget(totems, "range")
	local covers = type(range) == "table" and rawget(range, "covers")
	if type(covers) == "table" then
		for _, cover in pairs(covers) do
			local holder = type(cover) == "table" and rawget(cover, "holder")
			if type(holder) == "table" and not ns.IsFaded(holder) then ns.AddFoundFrame(holder, "totems", false, false) end
		end
	end
	local list = Part("EnemyList")
	local letters = list and rawget(list, "letterFS")
	if type(letters) == "table" and ns.IsAddonFramesOn("cfEnemyList") then
		for _, fs in pairs(letters) do
			local ok, holder = pcall(fs.GetParent, fs)
			if ok and type(holder) == "table" and holder ~= UIParent and not ns.IsFaded(holder) then
				ns.AddFoundFrame(holder, "addon:cfEnemyList")
				break
			end
		end
	end
end

-- Its talk box (TalkBox part, style Box, Banner or Cinematic: on, Cinematic
-- to start with; TalkBox.lua:22-31) takes the conversation: it keeps the
-- game's gossip and quest windows at 0 with an animation (:140, :1631), which
-- Quest talk can't see as another addon's, so ours stood over its box.
local function TalkBoxOn()
	local talk = Part("TalkBox")
	local style = Call(talk, "style")
	if style and style ~= "off" then return LABEL end
	return nil
end
-- Its camera views (Camera.lua:263: "game" to start with, writing no camera
-- setting) set the shoulder offset again at every login, fight end and
-- indoors change: Shoulder Cam stands aside while one is on.
local function CameraViewOn()
	local view = Call(Part("Camera"), "view")
	if view and view ~= "game" then return LABEL end
	return nil
end
-- Keyboard Mode (4.2.7: the gamepad UI off): its own bars over the same slots
-- (KeyBars.lua:43 LIST), each with the game's bar it stands in for; its Leave
-- buttons with bar 1, as the game's; its one bag with the bags.
local KEY_BARS = {
	{ "mainbar", "bars", { "ControllerForeverKeyBar1", "ControllerForeverKeyBarLeave", "ControllerForeverKeyBarLeavePossess" } },
	{ "bottomleft", "bars", { "ControllerForeverKeyBar2" } },
	{ "bottomright", "bars", { "ControllerForeverKeyBar3" } },
	{ "right1", "sidebars", { "ControllerForeverKeyBar4" } },
	{ "right2", "sidebars", { "ControllerForeverKeyBar5" } },
	{ "bar6", "bars", { "ControllerForeverKeyBar6" } },
	{ "bar7", "bars", { "ControllerForeverKeyBar7" } },
	{ "bar8", "bars", { "ControllerForeverKeyBar8" } },
	{ "stance", "bars", { "ControllerForeverKeyBarstance" } },
	{ "pet", "bars", { "ControllerForeverKeyBarpet" } },
	{ "bags", "bars", { "ControllerForeverCornerBag" } },
}
-- The game's, which it puts back at 0 twice a second meanwhile (KeyBars.lua
-- gameBars, its clock; KeyCorner.lua gameBags): followed, or ours brought them
-- up in between.
local GAME_BARS = { "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
	"MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar", "MultiCastActionBarFrame",
	"BagsBar" }
-- Bar 1 held at 0 by it: its art isn't to fade apart from it (Frames.lua AddBarArt).
local function MainBarHeld()
	local bars = Part("KeyBars")
	local state = bars and rawget(bars, "state")
	local hid = type(state) == "table" and rawget(state, "hid")
	return type(hid) == "table" and hid.MainActionBar and true or false
end

-- Its loot roll window (on to start with: lootRollWindow ~= "game",
-- LootRoll.lua:102).
local function RollsTheirs()
	local loot = Part("LootRoll")
	return Call(loot, "isOn") and true or false
end

-- Its login veil (Layout.lua:3289 holdDown, :3337 veilOthers): for some 5 s
-- after a login every piece it hangs on the screen is held toward 0, then put
-- back at the alpha last set on it: ours, 0 with CineMode on, which we then
-- followed as its own, so the piece never came up again (run qeca9: its
-- compass, info bar and orbs). Its own alpha is kept here meanwhile, and what
-- the veil writes isn't followed. The pieces of its Layout fade set theirs
-- through the same mark (crVeilBusy, applyFade): followed, and set right once
-- it's over. Nothing of this is left once the veil's done (its afterVeil).
local veiledOwn, layoutFaded = {}, { GamepadMainActionBarFrame = true }
local function VeilRule(frame, name)
	if not name or veiledOwn[frame] or layoutFaded[name] or not name:find("^ControllerForever") then return end
	local base = rawget(frame, "crVeilSet") ~= nil and rawget(frame, "crVeilBase") or nil
	if not base then
		base = frame:GetAlpha()
		if issecretvalue and issecretvalue(base) then return end
	end
	veiledOwn[frame] = base -- (ours isn't on it yet: what the veil noted is its own)
	ns.IgnoreOwnAlpha(frame, function(alpha)
		local set = rawget(frame, "crVeilSet")
		if rawget(frame, "crVeilBusy") or (set ~= nil and math.abs(alpha - set) < 0.01) then return veiledOwn[frame] end
		if set ~= nil then veiledOwn[frame] = alpha end -- (its own write, under the veil)
		return false
	end)
end
local function VeilOver()
	ns.beforeOwnAlpha = nil
	-- (Ours put back on each at once: the veil's last write is the alpha the piece set itself meanwhile, and
	-- one we hide stayed up till the next frames pass. B299.)
	for frame in pairs(veiledOwn) do
		ns.IgnoreOwnAlpha(frame, nil)
		ns.SyncFrameAlpha(frame)
	end
	wipe(veiledOwn)
	-- Its Layout fade leaves a piece at 0 alone unless it faded it out itself
	-- (fadeOne, Layout.lua:3168): one we had at 0 never got its look back, LB,
	-- RB and the sticks gone with CineMode off too (run q7f8a). Given here, as
	-- its fade would: ours stays on top.
	local layout = Part("Layout")
	local fade = layout and rawget(layout, "lastFadeAlpha") or 1
	for name in pairs(layoutFaded) do
		local frame = _G[name]
		local entry = type(frame) == "table" and ns.managedOf[frame]
		if entry and entry.alpha < 1 then
			frame:SetAlpha(fade * (rawget(frame, "crDim") or 1) * (rawget(frame, "crBarDim") or 1))
		end
	end
end

ns.WhenAddonLoads(ADDON, function()
	local veil = Part("Layout")
	if veil and type(veil.afterVeil) == "function" then
		for _, name in ipairs(LayoutFaded()) do layoutFaded[name] = true end
		ns.beforeOwnAlpha = VeilRule
		hooksecurefunc(veil, "afterVeil", VeilOver)
	end
	-- Its moving faces on the unit frames take their box's alpha ten times a
	-- second by themselves (CFFrames.lua:2251, cf.fadeModel).
	ns.AddModelFade(function(model) return model.cfUnit and "own" or nil end)
	-- Forever's gamepad bar: its Layout fade's (the flicker, above).
	ns.FollowOwnAlpha({ "GamepadMainActionBarFrame" }, true)
	-- Its buttons on that fade, and the face spells' holder: with the bar.
	ns.FadeWithRow("gamepadbars", "gamepadbars", LayoutFaded(), true, true)
	ns.FadeWithRow("gamepadbars", "gamepadbars", { "ControllerForeverSpellClusterMover",
		"ControllerForeverLayerCooldowns", "ControllerForeverLayerName", "ControllerForeverEndCapLeft",
		"ControllerForeverEndCapRight" })
	-- Stand-ins for the game's: its cast bar (mode Own; the game's then held
	-- at 0), crosshair, totem bar, meter panels, stance chip and bag counter.
	ns.FadeWithRow("castbar", "castbar", { "ControllerForeverCastBar" }, true, true)
	ns.FadeWithRow("gamepadreticle", "gamepadreticle", { "ControllerForeverReticle" }, true, true)
	ns.FadeWithRow("totems", "totems", { "ControllerForeverTotemBar" }, true, true)
	ns.FadeWithRow("meters", "meters", { "ControllerForeverMeterPanel", "ControllerForeverMeterPanel2",
		"ControllerForeverMeterPanel3", "ControllerForeverMeterPanel4", "ControllerForeverMeterPanel5" }, true, true)
	-- (The game's stance bar and bags bar are both in the bars group, Frames.lua;
	-- run q9206: "stance" and "bags" aren't groups, so neither was taken over.)
	ns.FadeWithRow("stance", "bars", { "ControllerForeverFormIndicator" })
	ns.FadeWithRow("bags", "bars", { "ControllerForeverBagCounter" })
	for _, each in ipairs(KEY_BARS) do ns.FadeWithRow(each[1], each[2], each[3], true, true) end
	ns.FollowOwnAlpha(GAME_BARS, true)
	local keyBars = Part("KeyBars")
	if keyBars and type(keyBars.gameBars) == "function" then
		ns.barArtHeld = MainBarHeld
		local held = MainBarHeld()
		hooksecurefunc(keyBars, "gameBars", function()
			local now = MainBarHeld()
			if now ~= held then
				held = now
				ns.RefreshDetached()
			end
		end)
	end
	-- What it holds at 0 itself while its own stands in: the game's cast bar
	-- (CastBar.lua:146-185) and Questie's tracker on its Quests bind
	-- (QuestTracker.lua:123, 130).
	ns.FollowOwnAlpha({ "PlayerCastingBarFrame", "Questie_BaseFrame" }, true)
	-- Its pieces that copy the bar's alpha themselves (PadDisplay.lua:6194,
	-- 6616; TriggerTap.lua:3513-3569) or the minimap's (MinimapDocker.lua:1260):
	-- fading them too would fight it.
	ns.LeaveAlone({ "ControllerForeverPadDisplay", "ControllerForeverTriggerHint", "ControllerForeverTriggerHintL",
		"ControllerForeverTriggerHintR", "ControllerForeverMinimapDockerToggle" })

	ns.AddFrameYield(HeldOff)
	ns.AddScanner(ScanFrames)

	local skins, layout = Part("Skins"), Part("Layout")
	if skins and type(skins.windowAlphaSet) == "function" then
		hooksecurefunc(skins, "windowAlphaSet", function(frame) Follow(frame) end)
	end
	if skins and type(skins.applyChat) == "function" then
		hooksecurefunc(skins, "applyChat", FollowChatTabs)
	end
	FollowChatTabs()
	if layout then
		for _, fn in ipairs({ "gameWindowToggle", "setRingHidesXP", "applyFrameInGroup" }) do
			if type(layout[fn]) == "function" then hooksecurefunc(layout, fn, OffChanged) end
		end
	end
	-- (Edit Layout's Off / On calls a local of its own, never gameWindowToggle
	-- (Layout.lua:4627, 5043); it tells its Split Frames each time, after the
	-- list is changed (:4654), as Hide Your Frame in a Party does on a change.)
	local split = Part("SplitFrames")
	if split and type(split.playerFrameChanged) == "function" then
		hooksecurefunc(split, "playerFrameChanged", OffChanged)
	end
	OffChanged()

	-- Its talk box and camera views: a row each on Addons > Conflicts, Theirs
	-- to start with (theirs plays: Quest talk and the Shoulder Cam stand aside
	-- while it's on, as before). Ours: Quest talk plays and its talk box is
	-- held hidden; the Shoulder Cam plays. (ours reads off while standing
	-- aside, so an unpicked row is never asked about in the login window:
	-- Theirs, as before, till you pick.)
	ns.AddFeatureYield("questTalk", TalkBoxOn, { addon = LABEL, label = "Quest talk", group = "quest",
		about = "Talking to an NPC: Quest talk's bubble, or Controller Forever's talk box",
		-- (Off in gamepad mode with questTalkPadGame, as QuestTalk.lua's Setting.)
		ours = function()
			local db = ns.db
			if not db or (db.questTalkPadGame and ns.IsGamePadOn and ns.IsGamePadOn()) then return false end
			return ns.QuestVisionSetting("questTalk") and true or false
		end,
		hide = { "ControllerForeverTalkBox", "ControllerForeverDialogueBand", "ControllerForeverDialogueBanner" } })
	ns.AddFeatureYield("shoulderCam", CameraViewOn, { addon = LABEL, label = "Shoulder Cam", group = "scenes",
		about = "Your camera off to the side: the Shoulder Cam, or Controller Forever's camera views",
		ours = function()
			return ns.db and ns.Setting("shoulderCam") and not ns.FeatureYieldedTo("shoulderCam") and true or false
		end,
		onPick = function() if ns.ApplyShoulderCam then ns.Guard(ns.ApplyShoulderCam) end end })
	if ns.ApplyShoulderCam then ns.Guard(ns.ApplyShoulderCam) end
end)

ns.WhenAddonLoads("ControllerForever_LootRoll", function()
	ns.AddConflict({ key = "rolls", addon = LABEL, label = "Loot roll window", group = "windows",
		about = "Group loot rolls: Roll Vision's window, or Controller Forever's loot roll window",
		theirs = RollsTheirs,
		ours = function() return ns.Setting("rollWindow") end,
		hide = { "ControllerForeverLootRoll" },
		onPick = function() if ns.RefreshRollWindow then ns.RefreshRollWindow() end end })
end)

-- The addon kit's expectations (Tools/addon-kit/diff.py, ns.AddonKitExpect):
-- declared from its first run's differences (q9206), not guessed. Each is a
-- secure post-hook of its, which keeps ours: none replaces the game's code.
-- (Literal calls: diff.py reads them from this text.)
ns.AddonKitExpect("ControllerForever", "*JumpOrAscendStart", "*",
	"post-hooked: its rumble on a jump and its flight part (Vibration.lua:379, Flight.lua:636)")
ns.AddonKitExpect("ControllerForever", "*TakeTaxiNode", "*",
	"post-hooked: its flight timer starts on the flight picked (FlightTimer.lua:509)")
ns.AddonKitExpect("ControllerForever", "touch.*Bag*", "sameAsLogin",
	"post-hooked: its taint watch notes who called it (TaintWatch.lua:564-571)")
ns.AddonKitExpect("ControllerForever", "touch.ToggleBackpack", "sameAsLogin",
	"post-hooked: its taint watch notes who called it (TaintWatch.lua:564-571)")
ns.AddonKitExpect("ControllerForever", "touch.CloseAllWindows", "sameAsLogin",
	"post-hooked: its taint watch notes who called it (TaintWatch.lua:564-571)")
ns.AddonKitExpect("ControllerForever", "touch.SharedTooltip_SetBackdropStyle", "sameAsLogin",
	"post-hooked: its tooltip skin, which only colors with its Dark tooltip look on (Skins.lua:7981)")
ns.AddonKitExpect("ControllerForever", "touch.GameTooltip_SetDefaultAnchor", "sameAsLogin",
	"post-hooked: its world tooltip look and spot (TargetTooltip.lua:764) and its meter's tooltip (Meter.lua:2659)")
ns.AddonKitExpect("ControllerForever", "touch.PlayerFrame_ToPlayerArt", "sameAsLogin",
	"post-hooked: its bar gap and its own player frames, after a vehicle (BarGap.lua:101, CFFrames.lua:2995)")
