-- DaylightUI's ready recipe (Support/DaylightUI.lua): what its Advanced
-- Frames rows cover, set up so a test sees real frames. Notes on how it
-- works: Tools/addon-kit/addons/DaylightUI.md (code read, not yet proven by a
-- run).
-- Ready means: its setup guide and options window closed; its default-off
-- parts on (cursor ring, data bar, quest marker and arrow, the damage meter
-- and threat meter in their own windows); a meter window of your own; a quest
-- picked for the game's marker; and its test mode on, so the flight timer,
-- loot feed, threat meter, buff reminder, leader tab and quest progress show
-- their samples. A part that isn't loaded is skipped.
-- By code: its settings are written in its module tables (as its options do,
-- but without DaylightUI:Set, which would mark a character that isn't set up
-- as set up), test mode through DaylightUI.SetTestMode (what /dui test does),
-- the quest pick through the game's C_SuperTrack. All put back after.
-- By your clicks: a meter window (its call is inside the addon), its setup
-- guide, and a quest in your log if it's empty. Its pull timer only shows
-- for a countdown: a test step does that (DaylightUI.RunCommand("leader test
-- party")), not this recipe. Same on both clients. Dev copy only.
local _, ns = ...

local function DUI() return _G.DaylightUI end

-- The settings it needs, by its module: { module, dotted path, value }.
local WANT = {
	{ "QoL", "cursorRing", true },
	{ "QoL", "cursorRingWhen", "always" },
	{ "QoL", "bgTimers", true },
	{ "InfoPanel", "databar.enabled", true },
	{ "InfoPanel", "meter.detached", true },
	{ "InfoPanel", "threat.at", "free" },
	{ "Quests", "nav.marker", true },
	{ "Quests", "nav.arrow", true },
}
-- Its test mode's parts whose samples our rows cover (its tick box can hide them).
-- (procs, 2.5: its proc alerts' test flare, the proc its Alerts page has
-- picked, else the character's first: no click needed, Procs/Options.lua.)
local PARTS = { "flight", "loot", "questprogress", "meter", "threat", "buffreminder", "party", "datatexts", "procs",
	"bgtimers" }

-- A module that's up, or nil (each is its own addon, and can be off).
local function Module(name)
	local dui = DUI()
	if not (dui and dui.GetModule) then return nil end
	local ok, mod = pcall(dui.GetModule, dui, name)
	if ok and type(mod) == "table" and mod.enabled and type(mod.db) == "table" then return mod end
end

-- Its saved table for a module, up or not (the same table as mod.db).
local function ModuleTable(name)
	local mod = Module(name)
	if mod then return mod.db end
	local ok, t = pcall(function() return DUI().DB.Active().modules[name] end)
	return ok and type(t) == "table" and t or nil
end

local function Get(t, path)
	for part in path:gmatch("[^%.]+") do
		if type(t) ~= "table" then return nil end
		t = t[part]
	end
	return t
end

local function Put(t, path, value)
	local keys = {}
	for part in path:gmatch("[^%.]+") do keys[#keys + 1] = part end
	for i = 1, #keys - 1 do
		if type(t[keys[i]]) ~= "table" then return false end
		t = t[keys[i]]
	end
	t[keys[#keys]] = value
	return true
end

-- Tells a module its settings changed, as its options do (out of fights only:
-- it lays out frames). Quests wants the path.
local function Refresh(name, path)
	local mod = Module(name)
	if not mod or InCombatLockdown() or type(mod.OnSettingChanged) ~= "function" then return end
	pcall(mod.OnSettingChanged, mod, path)
end

local function Shown(name)
	local frame = _G[name]
	return frame and frame.IsShown and ns.Flag(frame:IsShown()) or false
end

local function OptionsOpen()
	local ok, open = pcall(function() return DUI().OptionsPanel.IsShown() end)
	return ok and open == true
end

local function HiddenParts()
	local ok, t = pcall(function() return DUI().DB.Root().testHidden end)
	return ok and type(t) == "table" and t or nil
end

local function SuperTracked()
	local st = _G.C_SuperTrack
	if not (st and st.GetSuperTrackedQuestID) then return nil end
	local ok, id = pcall(st.GetSuperTrackedQuestID)
	return ok and type(id) == "number" and id or nil
end

-- The first quest in your log (not a header), or nil.
local function FirstQuest()
	local log = _G.C_QuestLog
	if not (log and log.GetNumQuestLogEntries and log.GetInfo) then return nil end
	local ok, n = pcall(log.GetNumQuestLogEntries)
	if not ok or type(n) ~= "number" then return nil end
	for i = 1, n do
		local got, info = pcall(log.GetInfo, i)
		if got and type(info) == "table" and not info.isHeader and type(info.questID) == "number" and info.questID > 0 then
			return info.questID
		end
	end
end

ns.TestKit.DefineAddonReady("DaylightUI", {
	about = "its setup guide closed, its default-off parts on, a meter window, a quest picked, its test mode on"
		.. " (a test proc flare up)",
	ready = function()
		if not DUI() then return false, "DaylightUI's core isn't there" end
		if Shown("DaylightUIInstaller") then return false, "its setup guide is open" end
		if OptionsOpen() then return false, "its options window is open (it holds its frames at full)" end
		for _, want in ipairs(WANT) do
			if Module(want[1]) and Get(Module(want[1]).db, want[2]) ~= want[3] then
				return false, ("%s %s isn't %s"):format(want[1], want[2], tostring(want[3]))
			end
		end
		local info = Module("InfoPanel")
		local order = info and Get(info.db, "meters.order")
		if info and not (type(order) == "table" and #order > 0) then return false, "no meter window of your own" end
		if Module("Quests") and (SuperTracked() or 0) == 0 then return false, "no quest picked for the game's marker" end
		if DUI().testMode ~= true then return false, "its test mode is off (a fight ends it)" end
		local hidden = HiddenParts()
		for _, part in ipairs(PARTS) do
			if hidden and hidden[part] then return false, "its test mode hides the " .. part .. " sample" end
		end
		return true
	end,
	make = function(r)
		local dui = DUI()
		if not dui then return end
		if InCombatLockdown() then
			r:Log("in a fight: DaylightUI's setup waits (its frames lay out out of fights only)")
			return
		end
		local changed = {}
		for _, want in ipairs(WANT) do
			local mod = Module(want[1])
			local old = mod and Get(mod.db, want[2])
			if mod and old ~= want[3] then
				r:Keep("dl:set:" .. want[1] .. ":" .. want[2], old)
				if Put(mod.db, want[2], want[3]) then
					changed[want[1]] = want[2]
					r:Log(("DaylightUI %s %s = %s"):format(want[1], want[2], tostring(want[3])))
				end
			end
		end
		for name, path in pairs(changed) do Refresh(name, path) end
		if Module("Quests") and (SuperTracked() or 0) == 0 then
			local id = FirstQuest()
			if id and pcall(_G.C_SuperTrack.SetSuperTrackedQuestID, id) then
				r:Keep("dl:superTrack", id)
				r:Log("picked quest " .. id .. " for the game's marker")
			end
		end
		local hidden = HiddenParts()
		for _, part in ipairs(PARTS) do
			if hidden and hidden[part] then
				r:Keep("dl:hidden:" .. part, true)
				hidden[part] = nil
			end
		end
		if dui.testMode ~= true and type(dui.SetTestMode) == "function" then
			r:Keep("dl:testMode", true)
			local ok, on = pcall(dui.SetTestMode, true)
			r:Log("DaylightUI test mode (as /dui test): " .. tostring(ok and on))
		end
		r:Sleep(1)
	end,
	putBack = function(extra)
		local dui = DUI()
		if not dui then return end
		local said, changed = {}, {}
		for key, old in pairs(extra) do
			local name, path
			if type(key) == "string" then name, path = key:match("^dl:set:([^:]+):(.+)$") end
			local t = name and ModuleTable(name)
			local value = old
			if value == "<nil>" then value = nil end
			if t and Put(t, path, value) then
				changed[name] = path
				said[#said + 1] = name .. " " .. path
			end
		end
		for name, path in pairs(changed) do Refresh(name, path) end
		local hidden = HiddenParts()
		for _, part in ipairs(PARTS) do
			if extra["dl:hidden:" .. part] and hidden then hidden[part] = true end
		end
		local picked = extra["dl:superTrack"]
		local st = _G.C_SuperTrack
		if type(picked) == "number" and SuperTracked() == picked and st and st.SetSuperTrackedQuestID then
			pcall(st.SetSuperTrackedQuestID, 0)
			said[#said + 1] = "quest pick"
		end
		if extra["dl:testMode"] and dui.testMode == true and type(dui.SetTestMode) == "function" then
			pcall(dui.SetTestMode, false)
			said[#said + 1] = "test mode off"
		end
		if #said == 0 then return nil end
		return "DaylightUI put back: " .. table.concat(said, ", ")
	end,
	guide = {
		"Its setup guide is open: close it with its X, top right (Play now there sets this character up for good, with a Reload).",
		"Type /dui to open Daylight UI's options.",
		"Click Info Panel, then Meters.",
		"Click New window and pick Damage (remove it later with its Delete, clicked twice).",
		"Close Daylight UI's options with its X.",
		"Empty quest log? Pick up any quest from a quest giver (a yellow !).",
		"Its sample frames went away (a fight ends them)? Type /dui test.",
	},
})

-- /cine debug dlprocs (dev copy only): DaylightUI 2.5's proc alerts with
-- Shoulder Cam's Frames follow you (the user, 2026-12-01: they stand in for
-- the game's spell alerts, as SpellActivationOverlay's do). Its holder,
-- DaylightUIProcs, is in the "Spell alerts" pick; its aura layer is anchored
-- to it, so it comes along. No real action (out of a fight: DaylightUI's test
-- mode, which shows the test flare, ends in one).
--   solo/back  DaylightUI alone for the run, then your addons back
--   1 follow   its test flare up, over your shoulder: the holder slides as
--              far as the other frames, its aura layer with it; unticked,
--              back where it was
--   timers     its battleground timers (2.7, off till asked for) on its own
--              sample: up on Always, gone with their row, back with it
-- Into CinematicDB.dlProcsTestLog.
local function Holder() return rawget(_G, "DaylightUIProcs") end
local function Auras() return rawget(_G, "DaylightUIProcsAuras") end

-- Its first point's offset across, as Shoulder Cam moves it (plain), and
-- what that point hangs from; nil when it can't be read plain. (Its middle,
-- GetCenter, read back secret on Forever: run q1da4's Lua error.)
local function PointX(frame)
	if not frame then return nil end
	local ok, _, to, _, x = pcall(frame.GetPoint, frame, 1)
	if not ok or type(x) ~= "number" or (issecretvalue and issecretvalue(x)) then return nil end
	return x, to
end

-- DaylightUI's test mode on (its test flare up: the proc its Alerts page
-- picked, else the character's first), kept to put back. Only that: this
-- test needs no more of its ready recipe (which asked for a quest and its
-- setup guide closed, run q1da4).
local function TestFlare(r)
	local dui = rawget(_G, "DaylightUI")
	if not (dui and type(dui.SetTestMode) == "function") then return false end
	if dui.testMode ~= true then
		r:Keep("dlProcsTestMode", true)
		local ok, on = pcall(dui.SetTestMode, true)
		r:Log("DaylightUI test mode (as /dui test): " .. tostring(ok and on))
		r:Sleep(1)
	end
	return dui.testMode == true
end

ns.TestKit.Define({
	name = "dlprocs",
	key = "dlProcsTest",
	title = "DaylightUI proc alerts",
	about = "its proc alerts (and their aura layer) slide with Shoulder Cam's Spell alerts pick",
	gamepad = false,
	settings = { "shoulderCam", "shoulderCamFrames", "shoulderCamFollowSpellAlerts",
		"shoulderCamFollowSpellAlertsHeight", "shoulderCamFramesHeight" },
	context = function()
		return ("holder %s, aura layer %s"):format(tostring(Holder() ~= nil), tostring(Auras() ~= nil))
	end,
	putBack = function(extra)
		local said = {}
		local dui = rawget(_G, "DaylightUI")
		if extra.dlProcsTestMode and dui and dui.testMode == true and type(dui.SetTestMode) == "function" then
			pcall(dui.SetTestMode, false)
			said[#said + 1] = "DaylightUI test mode off"
		end
		-- (The timers step: its row, and DaylightUI's own setting.)
		local function Was(key)
			if extra[key] == "<nil>" then return nil end
			return extra[key]
		end
		if extra.dlBgFades ~= nil then
			ns.db.frameForce["addon:dlBgTimers"] = Was("dlBgForce")
			ns.RefreshFrameForce()
			ns.SetAddonFramesOn("dlBgTimers", ns.IsAddonFramesOn("dlBgTimers"))
			ns.db.addonFrames.dlBgTimers = Was("dlBgFades")
			if not ns.IsAddonFramesOn("dlBgTimers") then ns.RemoveGroupFrames("addon:dlBgTimers") end
			said[#said + 1] = "the battleground timers' row as it was"
		end
		local qol = extra.dlBgSetting ~= nil and ModuleTable("QoL")
		if qol then
			qol.bgTimers = Was("dlBgSetting")
			Refresh("QoL", "bgTimers")
			local hidden = HiddenParts()
			if extra.dlBgHidden and hidden then hidden.bgtimers = true end
			said[#said + 1] = "DaylightUI's battleground timers setting as it was"
		end
		return #said > 0 and table.concat(said, "; ") or nil
	end,
	steps = {
		{ key = "solo", title = "DaylightUI loaded", run = function(r)
			local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
			if IsLoaded("DaylightUI_Procs") then return r:Log("DaylightUI's proc alerts already loaded") end
			if not ns.SoloAddons then return r:Skip("no solo here") end
			-- (Another run's solo still on refuses a new one ("already on"): off
			-- first, as the addon kit does. Runs q388c and q89d6 reloaded with
			-- DaylightUI still off, a stopped kit run's solo left on.)
			if type(CinematicDB.soloAddons) == "table" then
				r:Log("an earlier solo was still on: turned off first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons("DaylightUI", true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Fail("solo for DaylightUI didn't take") end
			CinematicDB.dlProcsSolo = true
			r:WaitFor("Reload, for DaylightUI alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "follow", title = "its proc alerts slide over your shoulder", run = function(r)
			local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
			if not IsLoaded("DaylightUI_Procs") then
				-- (After step 1's solo it must be: a fail, not a quiet skip.)
				if CinematicDB.dlProcsSolo then return r:Fail("DaylightUI's proc alerts didn't load after the solo reload") end
				return r:Skip("DaylightUI's proc alerts aren't loaded")
			end
			if InCombatLockdown() then r:WaitFor("Leave the fight. It goes on by itself.", {
				events = { "PLAYER_REGEN_ENABLED" } }) end
			-- (Shoulder Cam waits while you ride (ns.ShoulderPausedMounted): run
			-- qe156 was mounted, and the camera never went over.)
			if IsMounted() then
				r:WaitFor("Get off your mount. It goes on by itself.", {
					check = function() return not IsMounted() or nil end })
				r:Sleep(1)
			end
			if not TestFlare(r) then r:Log("DaylightUI's test mode didn't come on: no test flare, positions still read") end
			local holder, auras = Holder(), Auras()
			if not holder then return r:Fail("DaylightUIProcs isn't made (its proc alerts off?)") end
			-- (Home read with the pick off: with Shoulder Cam already over your
			-- shoulder and it ticked, home was the slid place, run qd85a.)
			r:Set("shoulderCamFollowSpellAlerts", false)
			r:Sleep(1)
			local home = PointX(holder)
			if not home then return r:Fail("its holder's place can't be read plain") end
			r:Set("shoulderCamFollowSpellAlerts", true)
			r:Set("shoulderCamFollowSpellAlertsHeight", 0)
			r:Set("shoulderCamFramesHeight", 0)
			r:Set("shoulderCamFrames", true)
			r:Set("shoulderCam", true)
			local giveUp = GetTime() + 8
			r:WaitFor(nil, { handsOff = true, check = function()
				local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
				return (math.abs(shift) > 5 or GetTime() > giveUp) or nil
			end })
			local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
			if math.abs(shift) <= 5 then
				return r:Fail(("the camera didn't go over your shoulder in 8 s (shift %.0f)"):format(shift))
			end
			r:Sleep(1.5) -- (the frames ease over in ~0.3 s)
			shift = ns.ShoulderYouShift()
			local now = PointX(holder)
			local moved = now and now - home
			r:Log(("holder moved %s, Shoulder Cam's slide %.0f"):format(tostring(moved and ("%.0f"):format(moved)), shift))
			r:Verdict(moved and math.abs(moved - shift) < 12, "its proc alerts slid over with you, as far as the other frames")
			if auras then
				-- (Anchored to the holder, it moves with it: still hung from it.)
				local _, to = PointX(auras)
				if to == nil then
					local ok, _, rel = pcall(auras.GetPoint, auras, 1)
					to = ok and rel or nil
				end
				r:Verdict(to == holder, "its aura layer still hangs from the holder, so it came along")
			else
				r:Log("no aura layer on this client (DaylightUI says so in chat)")
			end
			r:Shot("DaylightUI proc alerts over the shoulder")
			r:Set("shoulderCamFollowSpellAlerts", false)
			r:Sleep(1)
			local back = PointX(holder)
			r:Log(("unticked: holder off home by %s"):format(tostring(back and ("%.0f"):format(back - home))))
			r:Verdict(back and math.abs(back - home) < 2, "Spell alerts unticked, its proc alerts back where they were")
		end },
		-- Its battleground timers (dlBgTimers), on its own sample (its test mode
		-- shows one outside a battleground). Hands off: the row as it stands,
		-- its strip up; Always unticked and the row hidden, gone, and gone still
		-- as its own tween brings it up again; the row shown, back.
		{ key = "timers", title = "its battleground timers fade with their own row (hands off)", seconds = 14, run = function(r)
			if InCombatLockdown() then r:WaitFor("Leave the fight. It goes on by itself.", {
				events = { "PLAYER_REGEN_ENABLED" } }) end
			local mod = Module("QoL")
			if not mod then return r:Fail("DaylightUI's QoL part isn't up") end
			r:Log(("row as it stands: fades %s (saved %s), Default row on Always %s"):format(
				tostring(ns.IsAddonFramesOn("dlBgTimers")), tostring(ns.db.addonFrames.dlBgTimers),
				tostring(ns.db.addonDefaultAlways)))
			r:Keep("dlBgFades", ns.db.addonFrames.dlBgTimers)
			r:Keep("dlBgForce", ns.db.frameForce["addon:dlBgTimers"])
			r:Keep("dlBgSetting", mod.db.bgTimers)
			mod.db.bgTimers = true
			local hidden = HiddenParts()
			if hidden and hidden.bgtimers then
				r:Keep("dlBgHidden", true)
				hidden.bgtimers = nil
			end
			TestFlare(r)
			Refresh("QoL", "bgTimers")
			r:Sleep(1)
			local strip = rawget(_G, "DaylightUIBgTimers")
			if not (strip and ns.Flag(strip:IsShown())) then
				return r:Fail(("its sample didn't show: strip made %s, test mode %s"):format(tostring(strip ~= nil),
					tostring(DUI().testMode)))
			end
			local function Alpha()
				local alpha = strip:GetEffectiveAlpha()
				return not (issecretvalue and issecretvalue(alpha)) and alpha or nil
			end
			local function Force(state)
				ns.db.frameForce["addon:dlBgTimers"] = state
				if ns.db.frameForceAt then ns.db.frameForceAt["addon:dlBgTimers"] = state and GetTime() or nil end
				ns.RefreshFrameForce()
			end
			ns.SetAddonFramesOn("dlBgTimers", false)
			r:Sleep(1)
			local up = Alpha()
			r:Verdict(up and up > 0.9 and not ns.IsFaded(strip), ("on Always: up, not faded by us (%s)"):format(tostring(up)))
			r:Shot("DaylightUI battleground timers up", { behind = strip })
			ns.SetAddonFramesOn("dlBgTimers", true)
			Force("hide")
			r:Sleep(1.5)
			local gone = Alpha()
			r:Verdict(ns.IsFaded(strip) and gone and gone < 0.05, ("its row hidden: gone (%s)"):format(tostring(gone)))
			-- (Its setting off and on: it tweens out, hides, and tweens in again.)
			mod.db.bgTimers = false
			Refresh("QoL", "bgTimers")
			r:Sleep(1)
			mod.db.bgTimers = true
			Refresh("QoL", "bgTimers")
			local most, till = 0, GetTime() + 1.5
			while GetTime() < till do
				most = math.max(most, Alpha() or 1)
				r:Sleep(0.05)
			end
			r:Verdict(ns.Flag(strip:IsShown()) and most < 0.05, ("its own tween in while hidden: stays gone (most %.2f)"):format(most))
			r:Shot("DaylightUI battleground timers hidden by their row")
			Force("show")
			r:Sleep(1.5)
			local back = Alpha()
			r:Verdict(back and back > 0.9, ("its row shown: back (%s)"):format(tostring(back)))
			Force(nil)
			-- (Its setting back now: after the last Reload it may not be loaded.)
			local was = CinematicDB.dlProcsTestUndo and CinematicDB.dlProcsTestUndo.extra
				and CinematicDB.dlProcsTestUndo.extra.dlBgSetting
			if was == "<nil>" then was = nil end
			mod.db.bgTimers = was
			Refresh("QoL", "bgTimers")
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.dlProcsSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.dlProcsSolo = nil
			ns.SoloAddons("off", true)
			-- (Last in a test queue: the queue's own Reload at the end brings
			-- them back, as the addon kit's does. Its own Reload as the last
			-- step read as a cut-off: runs q388c, q89d6, qd85a.)
			local queue = ns.TestQueue
			if queue and queue.FoldReload and queue.FoldReload("get your addons back") then
				return r:Log("your addons come back at the test queue's Reload at the end")
			end
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
	lastInQueue = true,
})
