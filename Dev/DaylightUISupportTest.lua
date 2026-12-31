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
	{ "UnitFrames", "healerMana.enabled", true },
}
-- Its test mode's parts whose samples our rows cover (its tick box can hide them).
-- (procs, 2.5: its proc alerts' test flare, the proc its Alerts page has
-- picked, else the character's first: no click needed, Procs/Options.lua.)
local PARTS = { "flight", "loot", "questprogress", "meter", "threat", "buffreminder", "party", "datatexts", "procs",
	"bgtimers", "healermana" }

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

-- One of its settings set (its saved table; a fade is read again within a second),
-- kept to put back: PutItsBack.
local function SetItsFade(r, name, path, mode)
	local db = Module(name) and Module(name).db
	if not db then return false end
	local key = "dl:set:" .. name .. ":" .. path
	if not r.dlKept then r.dlKept = {} end
	if not r.dlKept[key] then
		r.dlKept[key] = true
		r:Keep(key, Get(db, path))
	end
	local ok = Put(db, path, mode)
	Refresh(name, path)
	return ok
end

-- Waits for a fade to be done (up: at full, else gone), then says how long it
-- took and whether that was in time: our own fade time and a second over. A
-- fixed wait shorter than the player's fade time failed good rows (q1935).
-- Late: where it was each quarter second, with our level, the alpha the addon
-- set, and whether we let the frame be (">30 a second", Conflicts.lua).
local function Faded(r, frame, up)
	local limit = (up and ns.FadeInTime() or ns.FadeOutTime()) + 1
	local entry
	for _, each in ipairs(ns.managed) do
		if each.frame == frame then entry = each end
	end
	local function Plain(value)
		if issecretvalue and issecretvalue(value) then return "secret" end
		return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
	end
	local start, nextLine, trace = GetTime(), 0, {}
	while true do
		local alpha, took = frame:GetEffectiveAlpha(), GetTime() - start
		local plain = not (issecretvalue and issecretvalue(alpha)) and alpha or nil
		local there = plain and (up and plain > 0.95 or not up and plain < 0.05)
		if took >= nextLine then
			nextLine = nextLine + 0.25
			trace[#trace + 1] = ("%.2fs %s (ours %s, its %s%s)"):format(took, Plain(alpha), Plain(entry and entry.alpha),
				Plain(entry and entry.baseAlpha), entry and entry.backoff and ", let be" or "")
		end
		if there or took > limit + 2 then
			local inTime = there and took <= limit
			if not inTime then r:Log("late: " .. table.concat(trace, "; ")) end
			return inTime, ("%s after %.1f s of %.1f"):format(Plain(alpha), took, limit)
		end
		r:Sleep(0.05)
	end
end

-- What SetItsFade kept, back as it was (a test's putBack); what it put back goes in said.
local function PutItsBack(extra, said)
	for key, old in pairs(extra) do
		local name, path
		if type(key) == "string" then name, path = key:match("^dl:set:([^:]+):(.+)$") end
		local t = name and ModuleTable(name)
		if t then
			if old == "<nil>" then old = nil end
			Put(t, path, old)
			Refresh(name, path)
			said[#said + 1] = name .. " " .. path
		end
	end
end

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
--   healers    (3.4, bug B307) its healer mana list, off till asked for, on its
--              own sample: the same with its own row
--   piece      its player power bar standing on its own with a fade of its own:
--              goes and comes with the Player frame row, its own fade still works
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
	about = "its proc alerts (and their aura layer) slide with Shoulder Cam's Spell alerts pick; its timers,"
		.. " healer mana and power bar fade with their rows",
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
		PutItsBack(extra, said)
		if extra.dlHiddenHealers and HiddenParts() then HiddenParts().healermana = true end
		-- (The timers step: its row, and DaylightUI's own setting.)
		local function Was(key)
			if extra[key] == "<nil>" then return nil end
			return extra[key]
		end
		if extra.dlPieceForce ~= nil then
			ns.db.frameForce.player = Was("dlPieceForce")
			ns.RefreshFrameForce()
			said[#said + 1] = "the Player frame row as it was"
		end
		if extra.dlHmFades ~= nil then
			ns.db.frameForce["addon:dlHealerMana"] = Was("dlHmForce")
			ns.RefreshFrameForce()
			ns.db.addonFrames.dlHealerMana = Was("dlHmFades")
			if not ns.IsAddonFramesOn("dlHealerMana") then ns.RemoveGroupFrames("addon:dlHealerMana") end
			said[#said + 1] = "the healer mana row as it was"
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
		-- Its healer mana list (dlHealerMana) on its own sample, as the timers.
		{ key = "healers", title = "its healer mana list fades with its own row (hands off)", seconds = 12, run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return end
			if not Module("UnitFrames") then return r:Fail("DaylightUI's unit frames aren't up") end
			r:Log(("row as it stands: fades %s (saved %s)"):format(tostring(ns.IsAddonFramesOn("dlHealerMana")),
				tostring(ns.db.addonFrames.dlHealerMana)))
			r:Keep("dlHmFades", ns.db.addonFrames.dlHealerMana)
			r:Keep("dlHmForce", ns.db.frameForce["addon:dlHealerMana"])
			-- (Its sample is made as its test mode comes on: off first.)
			if DUI().testMode == true then pcall(DUI().SetTestMode, false) end
			SetItsFade(r, "UnitFrames", "healerMana.enabled", true)
			local hidden = HiddenParts()
			if hidden and hidden.healermana then
				r:Keep("dlHiddenHealers", true)
				hidden.healermana = nil
			end
			TestFlare(r)
			r:Sleep(1)
			local list = rawget(_G, "DaylightUIHealerMana")
			local rows = 0
			for _, row in ipairs(list and { list:GetChildren() } or {}) do
				if ns.Flag(row:IsShown()) then rows = rows + 1 end
			end
			if rows == 0 then
				return r:Fail(("its sample didn't show: list made %s, test mode %s"):format(tostring(list ~= nil),
					tostring(DUI().testMode)))
			end
			local function Alpha()
				local alpha = list:GetEffectiveAlpha()
				return not (issecretvalue and issecretvalue(alpha)) and alpha or nil
			end
			local function Force(state)
				ns.db.frameForce["addon:dlHealerMana"] = state
				if ns.db.frameForceAt then ns.db.frameForceAt["addon:dlHealerMana"] = state and GetTime() or nil end
				ns.RefreshFrameForce()
			end
			ns.SetAddonFramesOn("dlHealerMana", false)
			local up, how = Faded(r, list, true)
			r:Verdict(up and not ns.IsFaded(list), ("on Always: up, not faded by us (%s, %d healers)"):format(how, rows))
			r:Shot("DaylightUI healer mana up", { behind = list })
			ns.SetAddonFramesOn("dlHealerMana", true)
			Force("hide")
			local gone, goneHow = Faded(r, list, false)
			-- (Its fade engine paints a resting area again each second.)
			local most, till = 0, GetTime() + 2.5
			while GetTime() < till do
				most = math.max(most, Alpha() or 1)
				r:Sleep(0.05)
			end
			r:Verdict(ns.IsFaded(list) and gone and most < 0.05, ("its row hidden: gone (%s), and stays gone (most %.2f)"):format(
				goneHow, most))
			r:Shot("DaylightUI healer mana hidden by its row")
			Force("show")
			local back, backHow = Faded(r, list, true)
			r:Verdict(back, ("its row shown: back (%s)"):format(backHow))
			Force(nil)
			pcall(DUI().SetTestMode, false)
		end },
		-- A piece of a unit frame with a fade of its own (its power bar, which
		-- every class has; a class resource leaves the same way). On at login is
		-- Tools/offline/daylightuiown.lua's.
		{ key = "piece", title = "its power bar with its own fade goes with the Player frame row (hands off)", seconds = 20,
			run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return end
			if not Module("UnitFrames") then return r:Fail("DaylightUI's unit frames aren't up") end
			-- (Its test mode holds its areas at full.)
			if DUI().testMode == true then pcall(DUI().SetTestMode, false) end
			r:Keep("dlPieceForce", ns.db.frameForce.player)
			SetItsFade(r, "UnitFrames", "player.powerFade.mode", "never")
			SetItsFade(r, "UnitFrames", "player.powerOwnFade", true)
			SetItsFade(r, "UnitFrames", "player.powerAt", "free")
			r:Sleep(2)
			local bar, scans = rawget(_G, "DaylightUIPowerBar_player"), ns.DaylightUIScans
			if not (bar and ns.Flag(bar:IsShown())) then return r:Fail("its power bar didn't stand on its own") end
			local area = scans and scans.list["UnitFrames.power.player"]
			local ok, list = pcall(area or error)
			r:Verdict(ok and type(list) == "table" and list[1] == bar, "it has a fade area of its own, and we know it")
			local function Alpha()
				local alpha = bar:GetEffectiveAlpha()
				return not (issecretvalue and issecretvalue(alpha)) and alpha or nil
			end
			local function Force(state)
				ns.db.frameForce.player = state
				if ns.db.frameForceAt then ns.db.frameForceAt.player = state and GetTime() or nil end
				ns.RefreshFrameForce()
			end
			Force("show")
			local up, how = Faded(r, bar, true)
			r:Verdict(ns.IsFaded(bar) and up, ("Player frame row shown: up (%s)"):format(how))
			r:Shot("DaylightUI power bar on its own, up")
			Force("hide")
			local gone, goneHow = Faded(r, bar, false)
			local most, till = 0, GetTime() + 2.5
			while GetTime() < till do
				most = math.max(most, Alpha() or 1)
				r:Sleep(0.05)
			end
			r:Verdict(gone and most < 0.05, ("Player frame row hidden: gone (%s), and stays gone (most %.2f)"):format(goneHow, most))
			r:Shot("DaylightUI power bar on its own, hidden")
			Force("show")
			local back, backHow = Faded(r, bar, true)
			r:Verdict(back, ("Player frame row shown again: back (%s)"):format(backHow))
			SetItsFade(r, "UnitFrames", "player.powerFade.mode", "always")
			r:Sleep(7) -- (it waits 4.5 s, then takes 0.6 s)
			local own = Alpha()
			r:Verdict(own and own < 0.05, ("row shown, its own fade on: DaylightUI fades it (%s)"):format(tostring(own)))
			Force(nil)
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

-- /cine debug dlshow (dev copy only): a player on DaylightUI (2026-12-14):
-- the cooldowns never up in fights, the minimap fading whatever was forced.
--   solo/back  DaylightUI alone for the run, then your addons back
--   1 map      CineMode on, the Minimap row: nothing ticked (hidden), Always,
--              forced to show; then the same two with DaylightUI's own fade on
--              for its info panel, which holds the map. What's on screen each time
--   2 fight    its own cooldown layout on (its /dui cdm place icon), In combat
--              ticked before the fight: its icons up in it. (Ticks are read as a
--              fight starts and kept till it ends, Frames.lua's fightTicks: run
--              q367c ticked mid-fight and failed on that. Unticked: hidden, proven there.)
--   scan       what our two DaylightUI scanners cost a round, a real chat bubble up (you
--              click once to say a line): the bubble search old against new
--              (ns.perfOld.bubbleCopies), its fade areas, and ns.FillChildren against a
--              new table on the real UIParent. Fix card 2026-12-28-daylight-bubble-search.md
-- Into CinematicDB.dlShowTestLog.
local function CopyOf(t)
	local out = {}
	for k, v in pairs(type(t) == "table" and t or {}) do out[k] = v end
	return out
end

-- A frame's alpha on screen, or nil (no frame, hidden, or not readable).
local function OnScreen(frame)
	if type(frame) ~= "table" or not ns.Flag(frame:IsVisible()) then return nil end
	local alpha = frame:GetEffectiveAlpha()
	if type(alpha) ~= "number" or (issecretvalue and issecretvalue(alpha)) then return nil end
	return alpha
end

local function Two(n) return n and ("%.2f"):format(n) or "none" end

-- What we hold for a frame: our alpha, its own, and the row's group.
local function Ours(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then
			return ("ours %s its own %s nested %s shrunk %s in %s"):format(Two(entry.alpha), Two(entry.baseAlpha),
				tostring(entry.nested), tostring(entry.shrunk), tostring(entry.group))
		end
	end
	return "not faded by us"
end

-- DaylightUI's fade for one area: where it is, and where it's going.
local function ItsFade(key)
	local ok, now, goal = pcall(function() return DUI().Fade.State(key) end)
	return ok and ("its fade %s to %s"):format(Two(now), Two(goal)) or "its fade can't be read"
end

local CDM_ROWS = { "cooldowns", "cooldownsutility", "cooldownsbuffs", "cooldownsbars" }
local CDM_VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer" }

local function CdmPieces()
	local out = {}
	for g = 1, 2 do
		local layout = rawget(_G, "DaylightUICdmLayout" .. g)
		if layout and ns.Flag(layout:IsShown()) then
			for _, child in ipairs({ layout:GetChildren() }) do
				local name = child:GetName()
				if name and name:find("^DaylightUICdmPiece") and ns.Flag(child:IsShown()) then out[#out + 1] = child end
			end
			return layout, out
		end
	end
	return nil, out
end

local function CineOn(r)
	if not ns.IsCineModeOn() then
		r:Keep("cineTurnedOn", true)
		_G.Cinematic_ToggleCineMode()
	end
	local till = GetTime() + 20
	r:WaitFor("Waiting for CineMode", { handsOff = true,
		check = function() return ns.lastCinematic or GetTime() >= till end })
	if not ns.lastCinematic then r:Fail("CineMode not on: " .. tostring(ns.cineOffWhy)) end
	return ns.lastCinematic
end

ns.TestKit.Define({
	name = "dlshow",
	key = "dlShowTest",
	title = "DaylightUI cooldowns and minimap",
	about = "its cooldown rows come up in fights, and the minimap stays up on Always",
	needs = "Out of a city, a mob nearby you can fight for about 8 seconds",
	gamepad = false,
	cineMode = true,
	settings = { "alwaysShowMinimap", "combatShow", "cineShow", "enemyShow", "friendlyShow", "worldShow", "frameRules",
		"rowFollow", "frameForce", "stayInCombat", "exitByRow", "handleFrames", "handleMinimap", "minimapIndoors",
		"buffPeekOnlyNew", "buffPeekCollapse" },
	context = function()
		local parts = {}
		for _, key in ipairs(CDM_ROWS) do
			parts[#parts + 1] = ("%s: combat %s always %s rule %s"):format(key, tostring(ns.IsCombatShowOn(key)),
				tostring(ns.IsCineShowOn(key)), tostring(ns.db.frameRules and ns.db.frameRules[key]))
		end
		return "as it stands here: " .. table.concat(parts, "; ")
	end,
	putBack = function(extra)
		local said = {}
		PutItsBack(extra, said)
		if extra.dlBubbleCVar then
			pcall(SetCVar, "chatBubbles", extra.dlBubbleCVar)
			said[#said + 1] = "chatBubbles " .. tostring(extra.dlBubbleCVar)
		end
		local dui = DUI()
		if extra.dlPlaced and dui then
			pcall(function()
				-- (A layout of the player's own that was empty is emptied again,
				-- never deleted; only one the command made goes.)
				local use, all = dui.DB.Character().cdm.use, dui.DB.Root().cdmProfiles
				local now, was = use[extra.dlPlaced], extra.dlLayoutWas
				if was == "<nil>" then was = nil end
				if was ~= nil and all[was] then
					all[was].set.pieces, all[was].set.chains = {}, {}
				elseif now ~= nil then
					all[now] = nil
				end
				use[extra.dlPlaced] = was
			end)
			Refresh("ActionBars", "cdm")
			said[#said + 1] = "its cooldown layout taken away"
		end
		if extra.cineTurnedOn and ns.IsCineModeOn() then
			_G.Cinematic_ToggleCineMode()
			said[#said + 1] = "CineMode off"
		end
		return #said > 0 and "put back: " .. table.concat(said, ", ") or nil
	end,
	steps = {
		{ key = "solo", title = "DaylightUI loaded", run = function(r)
			local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
			if IsLoaded("DaylightUI_InfoPanel") and IsLoaded("DaylightUI_ActionBars") then
				return r:Log("DaylightUI already loaded")
			end
			if type(CinematicDB.soloAddons) == "table" then
				r:Log("an earlier solo was still on: turned off first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons("DaylightUI", true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Fail("solo for DaylightUI didn't take") end
			CinematicDB.dlShowSolo = true
			r:WaitFor("Reload, for DaylightUI alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "map", title = "the minimap: unticked, Always, forced, and with DaylightUI's own fade", seconds = 45,
			proven = "dlshow run q367c (2026-12-14): Always and forced keep it up; DaylightUI's own fade on takes it down past both",
			run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: leave it first") end
			local info, holder = Module("InfoPanel"), rawget(_G, "DaylightUIInfoPanel")
			if not (info and holder) then return r:Fail("DaylightUI's info panel isn't up") end
			r:Log(("DaylightUI: map in its panel %s, the panel's fade %s"):format(tostring(Get(info.db, "map.enabled")),
				tostring(Get(info.db, "fade.mode"))))
			r:Set("handleFrames", true)
			r:Set("handleMinimap", true)
			r:Set("minimapIndoors", false)
			r:Set("exitByRow", false)
			r:Set("stayInCombat", true)
			r:Set("frameForce", {})
			local rules = CopyOf(ns.db.frameRules)
			rules.minimap = ""
			r:Set("frameRules", rules)
			for _, list in ipairs({ "cineShow", "worldShow", "combatShow", "enemyShow", "friendlyShow" }) do
				local ticks = CopyOf(ns.db[list])
				ticks.minimap = false
				r:Set(list, ticks)
			end
			SetItsFade(r, "InfoPanel", "fade.mode", "never")
			if not CineOn(r) then return end
			local function Look(what, always, force, mode)
				r:Set("alwaysShowMinimap", always)
				ns.db.frameForce.minimap = force
				ns.RefreshFrameForce()
				SetItsFade(r, "InfoPanel", "fade.mode", mode)
				ns.BumpSettings()
				-- (Its own fade waits 4.5 s, then takes 0.6 s.)
				r:Sleep(mode == "never" and 3 or 7)
				local map, panel = OnScreen(Minimap), OnScreen(holder)
				r:Log(("%s: map %s, panel %s | map %s | panel %s | %s"):format(what, Two(map), Two(panel), Ours(Minimap),
					Ours(holder), ItsFade("InfoPanel.panel")))
				r:Shot("minimap " .. what)
				return map or 0, panel or 0
			end
			local map, panel = Look("unticked", false, nil, "never")
			r:Verdict(map < 0.05 and panel < 0.05, "unticked: the minimap is hidden in CineMode")
			map, panel = Look("Always", true, nil, "never")
			r:Verdict(map > 0.9 and panel > 0.9, "Always: the minimap and its panel are up")
			map, panel = Look("forced", false, "show", "never")
			r:Verdict(map > 0.9 and panel > 0.9, "forced to show: the minimap and its panel are up")
			-- (Findings, not verdicts: whose fade wins is the question.)
			map = Look("Always, DaylightUI fading its panel", true, nil, "always")
			r:Log("FINDING: Always with DaylightUI's own fade on: the map is " .. (map > 0.9 and "UP" or "GONE"))
			map = Look("forced, DaylightUI fading its panel", false, "show", "always")
			r:Log("FINDING: forced with DaylightUI's own fade on: the map is " .. (map > 0.9 and "UP" or "GONE"))
			SetItsFade(r, "InfoPanel", "fade.mode", "never")
			ns.db.frameForce.minimap = nil
			ns.RefreshFrameForce()
		end },
		{ key = "fight", title = "its cooldowns in a fight, In combat ticked", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight already: start out of one") end
			local dui = DUI()
			if not Module("ActionBars") then return r:Fail("DaylightUI's action bars aren't up") end
			local layout, pieces = CdmPieces()
			if not layout then
				local ok, group = pcall(dui.DB.SpecGroup)
				group = ok and group or 1
				local had, was = pcall(function() return dui.DB.Character().cdm.use[group] end)
				r:Keep("dlPlaced", group)
				r:Keep("dlLayoutWas", had and was or nil)
				r:Log("its /dui cdm place icon: " .. tostring((pcall(dui.RunCommand, "cdm place icon"))))
				r:Sleep(3)
				layout, pieces = CdmPieces()
			end
			r:Log(("its cooldown layout %s, %d icons up, game Cooldown Manager %s"):format(tostring(layout ~= nil), #pieces,
				tostring(ns.CooldownViewersShown())))
			if not (layout and pieces[1]) then return r:Fail("its cooldown layout didn't come up: nothing to look at") end
			r:Set("handleFrames", true)
			r:Set("exitByRow", false)
			r:Set("stayInCombat", true)
			r:Set("frameForce", {})
			r:Set("rowFollow", {})
			local rules = CopyOf(ns.db.frameRules)
			for _, key in ipairs(CDM_ROWS) do rules[key] = "" end
			r:Set("frameRules", rules)
			for _, list in ipairs({ "cineShow", "worldShow", "enemyShow", "friendlyShow", "combatShow" }) do
				local ticks = CopyOf(ns.db[list])
				for _, key in ipairs(CDM_ROWS) do ticks[key] = list == "combatShow" end
				r:Set(list, ticks)
			end
			SetItsFade(r, "ActionBars", "cdmFade.mode", "never")
			if not CineOn(r) then return end
			-- (The last fight over for our ticks too, its Calm Timer with it: kept
			-- ticks go only then.)
			ns.ForgetCombatShown()
			r:WaitFor("Attack any mob and stay in the fight for about 8 seconds", { events = { "PLAYER_REGEN_DISABLED" } })
			local function Fighting() return InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")) end
			r:Sleep(0.3)
			r:Sleep(4)
			if not Fighting() then return r:Fail("the fight ended before its cooldowns were looked at") end
			local now, icons = CdmPieces()
			local least
			for _, icon in ipairs(icons) do
				local alpha = OnScreen(icon)
				if alpha and (not least or alpha < least) then least = alpha end
			end
			local viewers = {}
			for _, name in ipairs(CDM_VIEWERS) do
				viewers[#viewers + 1] = ("%s %s (%s)"):format(name, Two(OnScreen(_G[name])), _G[name] and Ours(_G[name]) or "none")
			end
			r:Log(("layout %s, %d icons, faintest %s | layout %s | %s | %s"):format(Two(OnScreen(now)), #icons,
				Two(least), now and Ours(now) or "gone", ItsFade("ActionBars.cdm"), table.concat(viewers, "; ")))
			local essential = OnScreen(_G.EssentialCooldownViewer)
			r:Verdict((least or 0) > 0.9 and (essential or 0) > 0.9,
				"In combat ticked before the fight: its cooldowns are up in it")
			r:Shot("cooldowns in a fight, In combat ticked")
			if InCombatLockdown() then r:WaitFor("End the fight. It goes on by itself.", {
				events = { "PLAYER_REGEN_ENABLED" } }) end
		end },
		{ key = "buffs", title = "the game's buff frames stay hidden beside its bars", seconds = 25,
			run = function(r)
			-- (2026-12-24: the game's buff frame showed beside DaylightUI's bar.
			-- With its "Show the game's buff frames" off, Support/DaylightUI.lua
			-- leaves BuffFrame and DebuffFrame alone.)
			local mod = Module("Buffs")
			if not mod then return r:Skip("DaylightUI's buffs part isn't up") end
			if Get(mod.db, "settings.hideBlizzardFrames") == false then
				return r:Skip("its Show the game's buff frames is on: both are meant")
			end
			r:Set("handleFrames", true)
			r:Set("frameForce", {})
			r:Set("buffPeekOnlyNew", true)
			r:Set("buffPeekCollapse", true)
			if not CineOn(r) then return end
			ns.db.frameForce.buffs = "show"
			ns.RefreshFrameForce()
			ns.BumpSettings()
			r:Sleep(3)
			local function Report(what)
				local out = {}
				for _, name in ipairs({ "BuffFrame", "DebuffFrame" }) do
					local frame = _G[name]
					out[#out + 1] = ("%s on screen %s, %s, left alone %s"):format(name, Two(OnScreen(frame)),
						frame and Ours(frame) or "none", tostring(ns.IsLeftAlone(name)))
				end
				local holder = ns.buffMirrorHolder
				r:Log(("%s: %s | copies %s | its bar %s"):format(what, table.concat(out, "; "),
					holder and tostring(ns.Flag(holder:IsShown())) or "none", Two(OnScreen(rawget(_G, "DaylightUIBuffs")))))
			end
			Report("buffs row forced to show")
			r:Shot("DaylightUI buffs, row forced to show")
			for _, name in ipairs({ "BuffFrame", "DebuffFrame" }) do
				r:Verdict(not OnScreen(_G[name]) and not ns.IsFaded(_G[name]),
					name .. ": hidden, and not held by us")
			end
			local holder = ns.buffMirrorHolder
			r:Verdict(not (holder and ns.Flag(holder:IsShown())), "no copy of the game's buffs on screen")
			ns.db.frameForce.buffs = "hide"
			ns.RefreshFrameForce()
			r:Sleep(1.5)
			Report("buffs row forced to hide")
			ns.db.frameForce.buffs = nil
			ns.RefreshFrameForce()
		end },
		{ key = "scan", title = "what our DaylightUI scans cost, a chat bubble up", run = function(r)
			local Steps, scans = ns.TestSteps, ns.DaylightUIScans
			if not (scans and Module("Chat")) then return r:Fail("DaylightUI's chat part isn't up") end
			if IsInInstance() then return r:Skip("in an instance: no bubbles of its own there") end
			if GetCVar("chatBubbles") ~= "1" then
				r:Keep("dlBubbleCVar", GetCVar("chatBubbles"))
				SetCVar("chatBubbles", "1")
			end
			SetItsFade(r, "Chat", "bubbles", true)
			-- One scanner, as the regular scan calls it: 5 goes of 12 rounds (12: the gate's whole
			-- cycle, its one forced walk in it). The middle ms, the most KB a round: the collector running
			-- in a go only takes away.
			local function Cost(fn)
				local ms, kb = {}, {}
				for go = 1, 5 do
					local mem, at = collectgarbage("count"), debugprofilestop()
					for _ = 1, 12 do
						ns.scanRound = true
						fn()
						ns.scanRound = nil
					end
					ms[go], kb[go] = (debugprofilestop() - at) / 12, (collectgarbage("count") - mem) / 12
				end
				table.sort(ms)
				table.sort(kb)
				return ms[3], kb[5]
			end
			local function Bubbles() return #C_ChatBubbles.GetAllChatBubbles(false) end
			local LINE = "Testing, one two"
			local function Copy()
				for _, child in ipairs({ UIParent:GetChildren() }) do
					if ns.Reachable(child) and rawget(child, "balloon") and rawget(child, "said") == LINE
						and ns.Flag(child:IsShown()) then return child end
				end
			end
			r:Click("Say a line, so a chat bubble comes up over you. Then hands off.", function()
				local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
				send(LINE, "SAY")
			end, "Say it")
			local by, copy = GetTime() + 5, nil
			r:WaitFor("Waiting for the bubble", { handsOff = true, check = function()
				copy = copy or Copy()
				return copy ~= nil or GetTime() >= by
			end })
			if not copy then return r:Fail(("no DaylightUI bubble came up (%d of the game's)"):format(Bubbles())) end
			ns.scanRound = true
			scans.bubbles()
			ns.scanRound = nil
			r:Verdict(ns.IsLeftAloneFrame(copy), "the new way finds the new bubble in one round")
			r:Log(("%d children of UIParent, %d bubbles up"):format(UIParent:GetNumChildren(), Bubbles()))
			local kbs = {}
			Steps.AB(r, { flag = "bubbleCopies", what = "the bubble search costs less a round (microseconds)",
				measure = function(label)
					local ms, kb = Cost(scans.bubbles)
					kbs[label] = kb
					r:Log(("bubble search %s: %.4f ms, %.2f KB a round"):format(label, ms, kb))
					return ms * 1000
				end })
			r:Verdict((kbs.on or 0) < (kbs.off or 0), "and makes less garbage")
			r:Verdict(Bubbles() > 0 and ns.Flag(copy:IsShown()), "the bubble was still up at the end of it")
			local frames, keys = 0, 0
			for _, fn in pairs(scans.list) do
				local ok, list = pcall(fn)
				if ok and type(list) == "table" then frames, keys = frames + #list, keys + 1 end
			end
			local ms, kb = Cost(scans.areas)
			r:Log(("fade areas: %d areas, %d frames: %.4f ms, %.2f KB a round, group of %d"):format(keys, frames, ms, kb,
				GetNumGroupMembers()))
			local list = {}
			ms, kb = Cost(function() ns.FillChildren(list, UIParent:GetChildren()) end)
			r:Log(("ns.FillChildren on UIParent: %.4f ms, %.2f KB a call"):format(ms, kb))
			ms, kb = Cost(function() list = { UIParent:GetChildren() } end)
			r:Log(("a new table of the same: %.4f ms, %.2f KB a call"):format(ms, kb))
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.dlShowSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.dlShowSolo = nil
			ns.SoloAddons("off", true)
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

-- /cine debug dlpad (dev copy only): its drawing of the gamepad bars, and the
-- extra buttons on it (3.5), with the Gamepad action bars row. All hands off;
-- a button press bringing them up is Tools/offline/daylightuiown.lua's.
--   solo/back  DaylightUI alone for the run, then your addons back
--   bars       the row shown, hidden and shown: the buttons it draws, and the game's bar
--   cine       CineMode on with the row on its own settings: its drawing always as the game's bar
-- Into CinematicDB.dlPadTestLog.
local function PadForce(state)
	ns.db.frameForce.gamepadbars = state
	if ns.db.frameForceAt then ns.db.frameForceAt.gamepadbars = state and GetTime() or nil end
	ns.RefreshFrameForce()
end
-- The most any button it draws shows on screen, and how many are up. (Its
-- holder > a frame a set > the buttons, PadBars.lua:541-556, PadExtra.lua:1001.)
local function PadDrawn(holder)
	local most, up = 0, 0
	for _, set in ipairs({ holder:GetChildren() }) do
		for _, button in ipairs({ set:GetChildren() }) do
			local alpha = OnScreen(button)
			if alpha then most, up = math.max(most, alpha), up + (alpha > 0.05 and 1 or 0) end
		end
	end
	return most, up
end
local function PadPutBack(extra)
	local said = {}
	PutItsBack(extra, said)
	local dui = DUI()
	if extra["dl:set:ActionBars:padBars.extra"] ~= nil and dui and type(dui.Fire) == "function" then
		pcall(dui.Fire, "SettingChanged", "ActionBars", "padBars.extra")
	end
	if extra.dlPadForce ~= nil then
		PadForce(extra.dlPadForce ~= "<nil>" and extra.dlPadForce or nil)
		said[#said + 1] = "the Gamepad action bars row"
	end
	if extra.dlPadCine ~= nil and (ns.IsCineModeOn() and true or false) ~= extra.dlPadCine then
		Cinematic_ToggleCineMode()
		said[#said + 1] = "CineMode"
	end
	return #said > 0 and table.concat(said, "; ") or nil
end

ns.TestKit.Define({
	name = "dlpad",
	key = "dlPadTest",
	title = "DaylightUI gamepad bars",
	about = "its drawing of the gamepad bars, and its extra buttons, fade with the Gamepad action bars row",
	needs = "WoW Forever, the gamepad UI, out of a fight",
	gamepad = true,
	cineMode = true, -- (each step sets it itself)
	context = function()
		return ("its gamepad bars made %s, CineMode %s"):format(tostring(rawget(_G, "DaylightUIPadBars") ~= nil),
			tostring(ns.IsCineModeOn()))
	end,
	putBack = PadPutBack,
	steps = {
		{ key = "solo", title = "DaylightUI loaded", run = function(r)
			if ns.AddonUp("DaylightUI_ActionBars") then return r:Log("DaylightUI's action bars already loaded") end
			if type(CinematicDB.soloAddons) == "table" then
				r:Log("an earlier solo was still on: turned off first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons("DaylightUI", true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Fail("solo for DaylightUI didn't take") end
			CinematicDB.dlPadSolo = true
			r:WaitFor("Reload, for DaylightUI alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "bars", title = "its gamepad bars with their row (hands off)", seconds = 25,
			gameOnly = "its real gamepad bars", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return end
			if not Module("ActionBars") then return r:Fail("DaylightUI's action bars aren't up") end
			r:Sleep(3) -- (its setup guide comes 1 s after a login)
			if Shown("DaylightUIInstaller") then
				r:WaitFor("Close DaylightUI's setup guide with its X. It goes on by itself.", {
					check = function() return not Shown("DaylightUIInstaller") end })
			end
			r:Keep("dlPadForce", ns.db.frameForce.gamepadbars or "<nil>")
			r:Keep("dlPadCine", ns.IsCineModeOn() and true or false)
			if ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
			SetItsFade(r, "ActionBars", "padBarsFade.mode", "never")
			SetItsFade(r, "ActionBars", "padBars.enabled", true)
			SetItsFade(r, "ActionBars", "padBars.extra", true)
			pcall(DUI().Fire, "SettingChanged", "ActionBars", "padBars.extra", true)
			r:Sleep(2)
			local holder, game = rawget(_G, "DaylightUIPadBars"), rawget(_G, "GamepadMainActionBarFrame")
			if not (holder and game) then return r:Fail("its gamepad bars weren't made") end
			r:Verdict(rawget(_G, "DaylightUIPadExtraL3") ~= nil, "its extra buttons are on")
			-- (The scan for frames comes round every few seconds: run qfaaa looked before it.)
			local start, took = GetTime(), {}
			while GetTime() - start < 15 and not (took.drawing and took.bar) do
				if not took.drawing and ns.IsFaded(holder) then took.drawing = GetTime() - start end
				if not took.bar and ns.IsFaded(game) then took.bar = GetTime() - start end
				r:Sleep(0.1)
			end
			r:Verdict(took.drawing, ("its drawing is ours to fade (after %s s)"):format(tostring(took.drawing)))
			r:Verdict(took.bar, ("the game's bar is ours to fade (after %s s)"):format(tostring(took.bar)))
			r:Log(("shown: its drawing %s, the game's bar %s; Gamepad page on %s"):format(tostring(ns.Flag(holder:IsVisible())),
				tostring(ns.Flag(game:IsVisible())), tostring(ns.PageOn("handleGamepad"))))
			PadForce("show")
			local up, how = Faded(r, holder, true)
			local most, count = PadDrawn(holder)
			r:Verdict(up and most > 0.9 and count > 8, ("row shown: %s, %d buttons drawn (most %.2f)"):format(how, count, most))
			r:Shot("DaylightUI gamepad bars, up")
			PadForce("hide")
			local gone, goneHow = Faded(r, holder, false)
			local worst, till = 0, GetTime() + 3
			while GetTime() < till do
				worst = math.max(worst, (PadDrawn(holder)), OnScreen(game) or 0)
				r:Sleep(0.05)
			end
			r:Verdict(gone and worst < 0.05, ("row hidden: %s, and nothing drawn after (most %.2f)"):format(goneHow, worst))
			r:Shot("DaylightUI gamepad bars, hidden")
			PadForce("show")
			local back, backHow = Faded(r, holder, true)
			r:Verdict(back and PadDrawn(holder) > 0.9, "row shown again: " .. backHow)
			PadForce(nil)
		end },
		{ key = "cine", title = "CineMode on: its drawing goes with the game's bar (hands off)", seconds = 14,
			gameOnly = "its real gamepad bars", run = function(r)
			local holder, game = rawget(_G, "DaylightUIPadBars"), rawget(_G, "GamepadMainActionBarFrame")
			if not (holder and game) then return r:Fail("its gamepad bars weren't made") end
			PadForce(nil)
			if not ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
			local apart, frames, till = 0, 0, GetTime() + 10
			while GetTime() < till do
				frames = frames + 1
				apart = math.max(apart, math.abs((OnScreen(holder) or 0) - (OnScreen(game) or 0)))
				r:Sleep(0.05)
			end
			r:Log(("CineMode on 10 s: its drawing %.2f, the game's bar %.2f"):format(OnScreen(holder) or 0, OnScreen(game) or 0))
			r:Verdict(frames > 50 and apart < 0.05, ("never apart from the game's bar: %.2f at most, %d looks"):format(apart, frames))
			r:Shot("DaylightUI gamepad bars, CineMode on")
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.dlPadSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.dlPadSolo = nil
			ns.SoloAddons("off", true)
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
