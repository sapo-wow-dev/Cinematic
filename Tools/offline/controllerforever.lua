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
rawset(_G, "ControllerForever", {
	Skins = skins, Layout = layout,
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

-- 2b. A button it keeps at 0 on purpose (run q6c32: LB, RB, L3, R3, ST and
-- SE at 0 with its Layout fade at 1 and no row of ours on them) stays at its
-- 0 through our row hiding and letting go: never brought up by us. (Runs
-- q4441 and q8576 took that 0 for ours and a fix brought it up; taken out.)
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

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
