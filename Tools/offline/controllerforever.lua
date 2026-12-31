-- Controller Forever support checks (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/controllerforever.lua < /dev/null
-- A player (Discord, 2026-12-10): "my button layers... trying to fade but
-- then can't". Its Layout fade sets Forever's gamepad bar back to its own
-- alpha ten times a second (Layout Opacity under 100%); CineMode fading the
-- same bar took turns with it (run q4ce7). A stand-in Controller Forever
-- here, as v3.9.68 does it:
-- 1. Its Layout fade at 50% while our row fades the bar: the bar ends up
--    faded on top of its 50%, and at its 50% when our fade lets go.
-- 2. Its bind buttons on UIParent fade with the gamepad bars; its button
--    picture (which copies the bar) is left to it.
-- 3. A game frame its skins set (Skins.windowAlphaSet), and a chat tab its
--    skin pushes back, are followed from then on.
-- 4. A game frame it holds at 0 (its Off list) is left to it.
-- 5. Quest talk stands aside while its talk box is on; Shoulder Cam only
--    with one of its camera views.
-- 6. Its aura containers fade with their rows. 7. Keyboard Mode: its bars with
--    the game's rows, the game's held at 0. 8. Its parts on the screen itself.
-- 9. Bar 1's art. 10. Its login veil over parts we hide.
-- Says PASS or FAIL per check. (Optional first argument: another .toc, to run
-- it on older code: 1-5 fail there.)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- luacheck: push ignore 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")("forever", arg and arg[1] or "CinematicDev.toc", function()
	-- (Real hooks only on the stand-in's tables and the test frames: the rest
	-- of the stand-in as before.)
	local plain = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_cfHook") then
			local old = target[method]
			target[method] = function(...)
				local a, b = old(...)
				fn(...)
				return a, b
			end
			return
		end
		return plain(target, method, fn)
	end
end)
-- luacheck: pop
ns.db.handleFrames, ns.db.handleGamepad = true, true
for _, start in ipairs({ "handleGamepad", "handleChat" }) do
	local switch = start
	while switch do
		ns.db[switch] = true
		switch = ns.PageSwitchOf(switch)
	end
end
ns.MarkChatHolders = function() end
ns.GamepadUIOn = function() return true end -- (its bar is only Forever's with the gamepad UI)

-- Alpha kept per frame; its SetAlpha hookable (ours, the follow).
local function Track(frame, start)
	rawset(frame, "_a", start or 1)
	rawset(frame, "_cfHook", true)
	rawset(frame, "GetAlpha", function(self) return rawget(self, "_a") end)
	rawset(frame, "GetEffectiveAlpha", function(self) return rawget(self, "_a") end)
	rawset(frame, "SetAlpha", function(self, alpha) rawset(self, "_a", alpha) end)
	return frame
end
local function Named(kind, name, parent)
	local frame = rawget(_G, name)
	if type(frame) ~= "table" then frame = CreateFrame(kind, name, parent or UIParent) end
	return frame
end
local bar = Track(Named("Frame", "GamepadMainActionBarFrame"), 1)
local chat = Track(Named("ScrollingMessageFrame", "ChatFrame1"), 1)
local tab = Track(Named("Button", "ChatFrame1Tab"), 1)
local player = Track(Named("Frame", "PlayerFrame"), 1)
pcall(ns.BuildManagedList)

-- The stand-in Controller Forever.
local offList, style, view = { PlayerFrame = true }, "cinematic", "game"
local skins = { _cfHook = true }
function skins.windowAlphaSet() end
function skins.applyChat() rawset(tab, "crSkinAlpha", 0.7) end
local layout = { _cfHook = true }
function layout.gameWindowOff(name) return offList[name] == true end
function layout.gameWindowToggle() end
function layout.afterVeil() end
local keyBars = { _cfHook = true, state = {} } -- (as KeyBars.lua:939 marks what it holds)
function keyBars.gameBars(hide) keyBars.state.hid = { MainActionBar = hide or nil } end
rawset(_G, "ControllerForever", {
	Skins = skins, Layout = layout, KeyBars = keyBars,
	TalkBox = { style = function() return style end },
	Camera = { view = function() return view end },
})
rawset(_G, "ControllerForeverDB", {})
local shoulder = Track(CreateFrame("Button", "ControllerForeverShoulderLB", UIParent), 1)
local pad = Track(CreateFrame("Frame", "ControllerForeverPadDisplay", UIParent), 1)
local loaded = { ControllerForever = true }
local IsLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return loaded[name] or IsLoaded(name) end -- luacheck: ignore 122
wow.Fire("ADDON_LOADED", "ControllerForever")
pcall(ns.BuildManagedList)
pcall(ns.BuildManagedList)

local function Entry(frame)
	for _, each in ipairs(ns.managed) do
		if each.frame == frame then return each end
	end
end

-- 1. Its Layout fade at 50%, ours fading the bar.
local barEntry = Entry(bar)
Check("1 Forever's gamepad bar still on our row", barEntry ~= nil)
bar:SetAlpha(0.5) -- (its fade)
local function Row(state)
	ns.db.frameForce.gamepadbars = state
	ns.RefreshFrameForce()
end
if barEntry then
	-- (Its row hidden: our passes fade the bar out, while its fade puts its
	-- 50% back ten times a second. Counted: each time the bar is drawn seen.)
	Row("hide")
	Check("1 its row hidden: the bar aimed at 0", ns.FrameForcedTarget(barEntry, 1) == 0,
		ns.FrameForcedTarget(barEntry, 1))
	ns.SetEntryAlpha(barEntry, 0)
	local seen = 0
	for _ = 1, 30 do
		bar:SetAlpha(0.5) -- (its fade's put-back, through our hook)
		if bar:GetAlpha() > 0.05 then seen = seen + 1 end
	end
	Check("1 its put-backs never show the faded bar", seen == 0 and bar:GetAlpha() < 0.05,
		seen .. " of 30 seen, now " .. bar:GetAlpha())
	Row(nil)
	ns.SetEntryAlpha(barEntry, 1)
	Check("1 our fade let go: the bar at its own 50%", math.abs(bar:GetAlpha() - 0.5) < 0.05, bar:GetAlpha())
end

-- 2. Its buttons.
local shoulderEntry = Entry(shoulder)
Check("2 its bind button fades with the gamepad bars", shoulderEntry ~= nil and shoulderEntry.group == "gamepadbars",
	shoulderEntry and shoulderEntry.group)
Check("2 its button picture is left to it", ns.IsLeftAlone("ControllerForeverPadDisplay") and Entry(pad) == nil)
-- (Run q9206: its stance chip and bag counter given groups that aren't ones,
-- so never taken over.)
Check("2 every group it fades with is a real one", ns.fadeGroupMisses == nil,
	ns.fadeGroupMisses and table.concat(ns.fadeGroupMisses, ", "))
for _, part in ipairs({ { "ControllerForeverFormIndicator", "stance" }, { "ControllerForeverBagCounter", "bags" } }) do
	local frame = CreateFrame("Frame", part[1], UIParent)
	frame:Show()
	pcall(ns.BuildManagedList)
	local entry = Entry(frame)
	Check("2 its " .. part[2] .. " stand-in is taken over, in the bars group", entry ~= nil and entry.group == "bars",
		entry and entry.group)
end

-- 2b. A button it puts at 0 itself stays at its 0 through our row hiding and
-- letting go: never brought up by us. (LB, RB, L3, R3, ST and SE at 0 after a
-- login, run q6c32, were NOT that but our own 0: check 11, run qf3c4.)
if shoulderEntry then
	shoulder:SetAlpha(0) -- (its choice, through our hook)
	layout.lastFadeAlpha = 1
	Row("hide")
	ns.SetEntryAlpha(shoulderEntry, 0)
	Row(nil)
	ns.SetEntryAlpha(shoulderEntry, 1)
	Check("2b a button it keeps at 0 stays at 0 when our row lets go", shoulder:GetAlpha() < 0.05, shoulder:GetAlpha())
	shoulder:SetAlpha(1) -- (its look again: ours lets it through)
	Check("2b and comes up when it brings it up", shoulder:GetAlpha() > 0.95, shoulder:GetAlpha())
end

-- 3. Its skins.
skins.windowAlphaSet(chat, 0.7)
local followed = ns.ControllerForeverFollowed or {}
Check("3 the chat window its skin set is followed", followed.ChatFrame1 == true)
skins.applyChat()
Check("3 the chat tab its skin pushes back is followed", followed.ChatFrame1Tab == true)
Check("3 its own frames aren't taken for the game's", followed.ControllerForeverShoulderLB == nil)

-- 4. A game frame it holds at 0.
Check("4 your frame in its Off list is left to it", ns.FrameYieldedTo(player) == "Controller Forever",
	ns.FrameYieldedTo(player))
offList.PlayerFrame = nil
Check("4 out of its Off list: ours again", ns.FrameYieldedTo(player) == nil)

-- 5. Its talk box and camera views.
Check("5 Quest talk stands aside while its talk box is on", ns.FeatureYieldedTo("questTalk") == "Controller Forever")
style = "off"
Check("5 its talk box off: Quest talk plays", ns.FeatureYieldedTo("questTalk") == nil)
Check("5 its camera view 'game': Shoulder Cam plays", ns.FeatureYieldedTo("shoulderCam") == nil)
view = "right"
Check("5 one of its camera views: Shoulder Cam stands aside", ns.FeatureYieldedTo("shoulderCam") == "Controller Forever")

-- 6. Its aura containers: on UIParent, only anchored to their rows, so the
-- rows' fade never reached the icons (the user, 2026-12-19). Its own alpha:
-- 1 shown, 0 idle.
local function Box(alpha) return Track(CreateFrame("Frame", nil, UIParent), alpha) end
local up, lit, proc, kept = Box(1), Box(0), Box(1), Box(1)
local cf = rawget(_G, "ControllerForever")
cf.MissingBuffs = { up = { container = up }, lights = { { container = lit }, {} } }
cf.ProcAlerts = {}
ns.db.handleAddonFrames = true
pcall(ns.BuildManagedList)
cf.ProcAlerts.light = { container = proc } -- (made later: the next search has it)
ns.db.addonFrames.cfProcAlerts = nil
pcall(ns.BuildManagedList)
for _, each in ipairs({ { "Buffs Up", up, "addon:cfBuffsUp" }, { "a missing buff light", lit, "addon:cfMissingBuffs" },
	{ "proc alerts", proc, "addon:cfProcAlerts" } }) do
	local entry = Entry(each[2])
	Check("6 " .. each[1] .. " container fades with its row", entry ~= nil and entry.group == each[3],
		entry and entry.group)
	if entry then
		local own = each[2]:GetAlpha()
		ns.SetEntryAlpha(entry, 0)
		each[2]:SetAlpha(1) -- (it shows its icons again, mid-fade)
		Check("6 " .. each[1] .. " stays hidden as it shows them", each[2]:GetAlpha() < 0.05, each[2]:GetAlpha())
		ns.SetEntryAlpha(entry, 1)
		Check("6 " .. each[1] .. " back with its row", each[2]:GetAlpha() > 0.95, each[2]:GetAlpha())
		each[2]:SetAlpha(own == 0 and 0 or 1)
		Check("6 " .. each[1] .. " still at its own say", math.abs(each[2]:GetAlpha() - (own == 0 and 0 or 1)) < 0.05,
			each[2]:GetAlpha())
	end
end
ns.db.addonFrames.cfBuffsUp = false -- (its row Always)
cf.MissingBuffs.up = { container = kept }
pcall(ns.BuildManagedList)
Check("6 a row set to Always leaves its container alone", Entry(kept) == nil)

-- 7. Its Keyboard Mode (4.2.8): its own bars fade with the game bar each stands
-- in for, and the game's, which it puts back at 0 twice a second, never show
-- in between; bar 1's art goes with the bar meanwhile, apart from it otherwise.
ns.db.handleActionBars = true
local game = {}
for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarRight", "StanceBar", "PetActionBar", "BagsBar" }) do
	game[name] = Track(Named("Frame", name), 1)
end
local STANDINS = { KeyBar1 = "bars", KeyBarLeave = "bars", KeyBarLeavePossess = "bars", KeyBar2 = "bars", KeyBar3 = "bars",
	KeyBar4 = "sidebars", KeyBar5 = "sidebars", KeyBar6 = "bars", KeyBar7 = "bars", KeyBar8 = "bars",
	KeyBarstance = "bars", KeyBarpet = "bars", CornerBag = "bars", KeyBarmine = "addon:cfMyKeys" }
local made = {}
for part in pairs(STANDINS) do made[part] = Track(CreateFrame("Frame", "ControllerForever" .. part, UIParent), 1) end
pcall(ns.BuildManagedList)
for part, group in pairs(STANDINS) do
	local entry = Entry(made[part])
	Check("7 its " .. part .. " fades in " .. group, entry ~= nil and entry.group == group, entry and entry.group)
end
for name, frame in pairs(game) do
	local entry = Entry(frame)
	Check("7 the game's " .. name .. " still managed", entry ~= nil)
	if entry then
		frame:SetAlpha(0) -- (its gameBars, through our hook)
		local shown = 0
		for step = 0, 10 do
			ns.SetEntryAlpha(entry, step / 10)
			if frame:GetAlpha() > 0.01 then shown = shown + 1 end
		end
		Check("7 the game's " .. name .. " held at 0 never shows as ours come up", shown == 0, shown .. " of 11")
		frame:SetAlpha(1) -- (Keyboard Mode off)
		Check("7 the game's " .. name .. " back with it", frame:GetAlpha() > 0.95, frame:GetAlpha())
	end
end

-- 8. Its parts on the screen itself: each with its row, still at its own say.
local arcs, glow, artLight, artMine, lock = Box(1), Box(1), Box(1), Box(1), Box(1)
cf.BodyArcs = { frame = arcs }
cf.DotGlow = { lights = { corruption = { c = glow }, none = {} } }
cf.ProcArt = { lights = { a = { c = artLight } }, mine = { b = { f = artMine } } }
cf.Lockouts = { state = { units = { { container = lock }, {} } } }
local named = {}
for name, key in pairs({ Compass = "cfCompass", PurgeRadar = "cfPurgeRadar", InfoBar = "cfInfoBar", RotationStrip = "cfRotationStrip", HealthOrb = "cfHealthOrb",
	PowerOrb = "cfPowerOrb", PlateMarker_target = "cfTargetMarker", PlateMarker_enemy = "cfTargetMarker",
	PlateMarker_friend = "cfTargetMarker", PlateMarker_interact = "cfTargetMarker" }) do
	named[name] = { Track(CreateFrame("Frame", "ControllerForever" .. name, UIParent), 1), "addon:" .. key }
end
named["health and power arcs"], named["DoT glow"] = { arcs, "addon:cfBodyArcs" }, { glow, "addon:cfDotGlow" }
named["proc art (a buff)"], named["proc art (an ability)"] = { artLight, "addon:cfProcAlerts" }, { artMine, "addon:cfProcAlerts" }
named["lockout icons"] = { lock, "gamepadbars" }
pcall(ns.BuildManagedList)
for name, each in pairs(named) do
	local entry = Entry(each[1])
	Check("8 its " .. name .. " fades in " .. each[2], entry ~= nil and entry.group == each[2], entry and entry.group)
	if entry then
		ns.SetEntryAlpha(entry, 0)
		Check("8 its " .. name .. " hidden", each[1]:GetAlpha() < 0.05, each[1]:GetAlpha())
		ns.SetEntryAlpha(entry, 1)
		Check("8 its " .. name .. " back", each[1]:GetAlpha() > 0.95, each[1]:GetAlpha())
	end
end
for _, each in ipairs(ns.ADDON_FRAMES) do
	if each.key == "cfPurgeRadar" then
		Check("8 its purge radar, mid-screen: not brought up by the mouse there", each.noRectHover == true)
	end
end

-- 9. Bar 1's art: apart from the bar, but not while its Keyboard Mode holds the bar.
Check("9 bar 1's art fades apart from the bar", ns.BarArtApart() == true)
local refreshed, Refresh = 0, ns.RefreshDetached
ns.RefreshDetached = function(...) refreshed = refreshed + 1 return Refresh(...) end
keyBars.gameBars(true)
Check("9 not while its Keyboard Mode holds the bar at 0", ns.BarArtApart() == false)
keyBars.gameBars(true)
Check("9 told once, not each time it says so", refreshed == 1, refreshed)
keyBars.gameBars(false)
Check("9 apart again with Keyboard Mode off", ns.BarArtApart() == true and refreshed == 2, refreshed)
ns.RefreshDetached = Refresh

-- 10. Its login veil (Layout.lua:3289 holdDown, :3337 veilOthers) with CineMode
-- hiding its parts: it took our 0 for their own alpha and put that back as it
-- ended, so they never came up again (run qeca9: compass, info bar, orbs).
local veil = 0
local beforeOwn = ns.beforeOwnAlpha -- (its rule, gone once a veil ends)
local function VeilHook(f)
	hooksecurefunc(f, "SetAlpha", function(self, alpha)
		if veil >= 1 or rawget(self, "crVeilBusy") then return end
		self.crVeilBase, self.crVeilBusy = alpha, true
		self:SetAlpha(alpha * veil)
		self.crVeilSet, self.crVeilBusy = self:GetAlpha(), nil
	end)
end
local function VeilStep(f, finish)
	local current = f:GetAlpha()
	if rawget(f, "crVeilSet") == nil or math.abs(current - f.crVeilSet) > 0.01 then f.crVeilBase = current end
	f.crVeilBusy = true
	if finish then
		f:SetAlpha(f.crVeilBase or 1)
		f.crVeilSet, f.crVeilBase = nil, nil
	else
		f:SetAlpha((f.crVeilBase or 1) * veil)
		f.crVeilSet = f:GetAlpha()
	end
	f.crVeilBusy = nil
end
-- (Its alpha, veiled before or after we take it, ours hidden or up meanwhile.)
local veiled = {}
for i, case in ipairs({ { "BuffRadar", 1, true, 0 }, { "FlightTimer", 1, false, 0 }, { "EnemyList", 0.8, true, 0 },
	{ "PetAbilities", 0.8, false, 0 }, { "BuffRadar2", 1, true, 1 }, { "GatherList", 0.8, true, 1 } }) do
	local f = Track(CreateFrame("Frame", "ControllerForever" .. case[1], UIParent), case[2])
	veiled[i] = { f, case }
	if case[3] then VeilHook(f) VeilStep(f) end
end
pcall(ns.BuildManagedList)
for _, each in ipairs(veiled) do
	local f, case = each[1], each[2]
	if not case[3] then VeilHook(f) VeilStep(f) end
	local entry = Entry(f)
	Check("10 its " .. case[1] .. " managed", entry ~= nil)
	if entry then
		ns.SetEntryAlpha(entry, case[4])
		for step = 1, 4 do
			veil = step / 5
			VeilStep(f)
			ns.SyncOwnAlphas()
		end
		veil = 1
		VeilStep(f, true)
		each[3] = entry
	end
	veil = 0
end
veil = 1
if cf.Layout.afterVeil then cf.Layout.afterVeil() end
for _, each in ipairs(veiled) do
	local f, case, entry = each[1], each[2], each[3]
	if entry then
		local name = ("10 its %s (own %.1f, %s, ours %d)"):format(case[1], case[2], case[3] and "veiled first" or "ours first", case[4])
		ns.SyncOwnAlphas()
		Check(name .. " as ours says once the veil ends", math.abs(f:GetAlpha() - case[2] * case[4]) < 0.02, f:GetAlpha())
		ns.SetEntryAlpha(entry, 1)
		Check(name .. " back at its own", math.abs(f:GetAlpha() - case[2]) < 0.02, f:GetAlpha())
		f:SetAlpha(0.6)
		ns.SyncOwnAlphas()
		Check(name .. " its own writes followed after", math.abs(f:GetAlpha() - 0.6) < 0.02 and math.abs((entry.baseAlpha or 1) - 0.6) < 0.02,
			entry.baseAlpha)
	end
end

-- 10b. The veil ending on one of its parts, ours hiding it or not, set by its own code under the veil or left
-- alone: where it is at once, before the next frames pass (B299), and its own look known after.
local spare = { "DispelRadar", "RezRadar", "BuffRadar3", "MissingBuffs" }
dofile("Tools/offline/matrix.lua").Run({
	name = "cf-veil-end",
	dims = { { "ours", { "hides", "shows" } }, { "its", { "sets its own", "left alone" } } },
	cell = function(c)
		local f = Track(CreateFrame("Frame", "ControllerForever" .. table.remove(spare), UIParent), 1)
		ns.beforeOwnAlpha = beforeOwn
		veil = 0
		VeilHook(f)
		VeilStep(f)
		pcall(ns.BuildManagedList)
		local entry = Entry(f)
		if not entry then return "not managed" end
		ns.SetEntryAlpha(entry, c.ours == "hides" and 0 or 1)
		ns.SyncOwnAlphas()
		veil = 0.5
		if c.its == "sets its own" then f:SetAlpha(0.9) end
		VeilStep(f)
		veil = 1
		VeilStep(f, true)
		cf.Layout.afterVeil()
		local ends = f:GetAlpha()
		ns.SyncOwnAlphas()
		ns.SetEntryAlpha(entry, 1)
		return ("ends %.1f, its own %.1f"):format(ends, f:GetAlpha())
	end,
	pins = {
		{ "ours=hides its=sets its own", "ends 0.0, its own 0.9" },
		{ "ours=shows its=sets its own", "ends 0.9, its own 0.9" },
		{ "ours=hides its=left alone", "ends 0.0, its own 1.0" },
		{ "ours=shows its=left alone", "ends 1.0, its own 1.0" },
	},
})

-- 11. Its bind buttons (LB, RB, the sticks...) through that login with CineMode
-- hiding them: its Layout fade (Layout.lua:3168 fadeOne) leaves a piece alone
-- that's at 0 and not by it, so our 0 kept them at 0 for good, CineMode off too
-- (runs q6c32 and q7f8a: veilBase 0, dim nil, its fade at 1). One it dims to 0
-- itself (crDim, its target icons off) stays at 0.
local function FadeOne(f, alpha)
	local current = f:GetAlpha()
	if current <= 0.001 and not rawget(f, "crFadedOut") and alpha > 0.001 then return end
	local want = alpha * (rawget(f, "crDim") or 1) * (rawget(f, "crBarDim") or 1)
	if math.abs(current - want) > 0.000001 then
		f.crVeilBusy = true
		f:SetAlpha(want)
		f.crVeilBusy = nil
	end
	if alpha <= 0.001 then
		if current > 0.001 then f.crFadedOut = true end
	else
		f.crFadedOut = nil
	end
end
cf.Layout.lastFadeAlpha = 0.8
ns.beforeOwnAlpha = nil
local pieces = {}
for i, case in ipairs({ { "RB", 0, nil, 0.8 }, { "L3", 0, 0, 0 }, { "R3", 1, nil, 0.8 }, { "ST", 0, 0.5, 0.4 } }) do
	local f = Track(CreateFrame("Button", "ControllerForeverShoulder" .. case[1], UIParent), 1)
	f.crDim = case[3]
	pieces[i] = { f, case }
end
veil = 0
for _, each in ipairs(pieces) do FadeOne(each[1], 0) VeilHook(each[1]) end
pcall(ns.BuildManagedList)
for _, each in ipairs(pieces) do
	local entry = Entry(each[1])
	Check("11 its " .. each[2][1] .. " managed", entry ~= nil)
	each[3] = entry
	if entry then ns.SetEntryAlpha(entry, each[2][2]) end
end
for step = 0, 5 do
	veil = step / 5
	for _, each in ipairs(pieces) do FadeOne(each[1], 0.8 * veil) end
	ns.SyncOwnAlphas()
end
cf.Layout.afterVeil()
for _, each in ipairs(pieces) do
	local f, case, entry = each[1], each[2], each[3]
	if entry then
		Check("11 its " .. case[1] .. " as ours says once the veil ends", math.abs(f:GetAlpha() - case[4] * case[2]) < 0.02, f:GetAlpha())
		ns.SetEntryAlpha(entry, 1)
		Check("11 its " .. case[1] .. " at its own look with CineMode off", math.abs(f:GetAlpha() - case[4]) < 0.02, f:GetAlpha())
	end
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
