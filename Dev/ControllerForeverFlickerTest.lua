-- /cine debug cfflicker (dev copy only): a player on Forever (v2.1.49, the
-- gamepad UI on, ControllerForever 3.9.67) saw "a flashing thing" and
-- guessed ControllerForever (support case, Discord, 2026-12-10). What flashes
-- wasn't said, so this watches everything it can: every frame CineMode
-- manages, the game's HUD frames, UIParent, and every top-level frame named
-- ControllerForever* or Cinematic*. Per frame, every frame drawn: its alpha's
-- turns (a fade is none; a tug-of-war is one a frame) and its Show/Hide
-- flips. Hands off but for one short walk.
--   solo      ControllerForever (and its parts) alone with Cinematic
--   setup     a fresh profile: the defaults and the player's 13 changes
--             (their /cine log), Quality of Life left out as on a new install
--   idle      CineMode off, hands off: 6 s watched
--   cine      CineMode on, hands off: 6 s watched
--   walk      CineMode on, walk forward ~3 s and stop (their Walk and Run
--             turn CineMode off): 10 s watched, CineMode's flips counted
--   chatskin  ControllerForever's Chat Skin on (Opacity 70%, Fade When Quiet
--             10 s), CineMode on, 4 chat lines: 20 s watched, who set the
--             chat's alpha counted; your Chat Skin back after
--   layoutfade ControllerForever's menu closed, the bar's saved clash cleared,
--             Layout Opacity 50, CineMode on: 15 s with no flicker and no
--             clash needed (its support follows the bar's alpha; run 7 needed
--             the clash finder), 8 s more, then CineMode off 6 s; the bar's
--             SetAlpha callers and hand-offs each time
--   back      your profile, Quality of Life and addon list back
-- Into CinematicDB.cfFlickerTestLog.
local _, ns = ...

local ADDON = "ControllerForever"
local SETTLE = 3
local GAME = { "UIParent", "MinimapCluster", "Minimap", "ObjectiveTrackerFrame", "QuestWatchFrame", "ChatFrame1",
	"GeneralDockManager", "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
	"PlayerFrame", "TargetFrame", "BuffFrame", "MicroMenuContainer", "BagsBar", "StatusTrackingBarManager" }
-- The player's changed settings (their /cine log, "changed settings (13)").
local PLAYER = { cards = false, deathScreen = false, duelPlates = false, graphicsPlus = false,
	handleHealVision = false, lowHealthGameReach = 0.1, lowHealthGameReachSides = 0.1, rollWindow = false,
	sceneOffFishing = true, sceneOffQuest = true, sceneOffQuestGossip = true, sceneOffRun = true, sceneOffWalk = true }
-- The player's ControllerForever parts (their /cine log): solo keeps only
-- these (run qed8e loaded all 14 of ours, not their 5).
local PARTS = { "ControllerForever_Gathering", "ControllerForever_LootRoll", "ControllerForever_Meter",
	"ControllerForever_Quests", "ControllerForever_WindowSkins" }
local SETTINGS = {}
for key in pairs(PLAYER) do SETTINGS[#SETTINGS + 1] = key end
table.sort(SETTINGS)

local TEST_PROFILE = "Cinematic CF test"
local NIL = "<nil>" -- (how r:Keep hands back a value that was nil)
local function Was(v) if v == NIL then return nil end return v end

-- ControllerForever's skins table, and a flat copy (its saved skin rows).
local BAR = "GamepadMainActionBarFrame" -- (the gamepad bar both fade: run 6)
local function ControllerForeverMenu()
	local cf = rawget(_G, "ControllerForever")
	return type(cf) == "table" and cf.Menu or nil
end
local function CFSkins()
	local cf = rawget(_G, "ControllerForever")
	return type(cf) == "table" and cf.Skins or nil
end
local function Copy(t)
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	return out
end

-- Your profile, character's profile and Quality of Life back; the test
-- profile gone. (The back step, and the kit's putBack on a cut-off run.)
local function PutBack(extra)
	local said = {}
	local mine = extra and extra.loginProfile
	if mine and ns.SetProfile then
		if ns.ActiveProfile() ~= mine then ns.SetProfile(mine) end
		ns.chardb.profile = Was(extra.loginChar)
		ns.db.profile = Was(extra.loginAccount)
		said[#said + 1] = "profile " .. tostring(ns.ActiveProfile())
	end
	if ns.ProfileExists and ns.ProfileExists(TEST_PROFILE) and ns.ActiveProfile() ~= TEST_PROFILE then
		ns.DeleteProfile(TEST_PROFILE)
		said[#said + 1] = TEST_PROFILE .. " deleted"
	end
	if extra and extra.loadQoL ~= nil then
		CinematicDB.loadQoL = Was(extra.loadQoL)
		extra.loadQoL = nil
		said[#said + 1] = "Quality of Life " .. tostring(CinematicDB.loadQoL) .. " (at the next reload)"
	end
	-- (ControllerForever's Chat Skin as you had it: chatskin's.)
	if extra and extra.cfChat ~= nil then
		local cfdb = rawget(_G, "ControllerForeverDB")
		if type(cfdb) == "table" then
			cfdb.skins = type(cfdb.skins) == "table" and cfdb.skins or {}
			local was = Was(extra.cfChat)
			cfdb.skins.chat = type(was) == "table" and Copy(was) or nil
			local skins = CFSkins()
			if skins and skins.applyChat then pcall(skins.applyChat) end
		end
		extra.cfChat = nil
		said[#said + 1] = "ControllerForever's Chat Skin as it was"
	end
	-- (The bar's saved clash as it was: layoutfade's. A new one the finder
	-- made is forgotten; an old one goes back with its pick, live at the
	-- next reload.)
	if extra and extra.cfClash ~= nil then
		local was, pick = Was(extra.cfClash), Was(extra.cfClashPick)
		local found = ns.db.clashesFound
		if type(found) == "table" and found[BAR] ~= was then
			if was == nil then
				if ns.ForgetClash then ns.ForgetClash(BAR) end
			else
				if found[BAR] and ns.ForgetClash then ns.ForgetClash(BAR) end
				found[BAR] = was
				ns.db.conflictPicks[was .. ":clash:" .. BAR] = pick
			end
		elseif type(found) == "table" and was ~= nil then
			ns.db.conflictPicks[was .. ":clash:" .. BAR] = pick
		end
		extra.cfClash, extra.cfClashPick = nil, nil
		said[#said + 1] = "the bar's saved clash as it was (" .. tostring(was) .. ")"
	end
	-- (ControllerForever's Layout Opacity as you had it: layoutfade's.)
	if extra and extra.cfBarOpacity ~= nil then
		local cfdb = rawget(_G, "ControllerForeverDB")
		if type(cfdb) == "table" then cfdb.barOpacity = Was(extra.cfBarOpacity) end
		extra.cfBarOpacity = nil
		said[#said + 1] = "ControllerForever's Layout Opacity as it was"
	end
	return #said > 0 and table.concat(said, ", ") or nil
end

-- Who set a frame's alpha while a watch runs: each caller's addon and alpha
-- counted, plus the order (run 5 only had counts, so a fight couldn't be
-- told from one fade): hand-offs = how often the caller changed, and the
-- first 30 calls in order. (One hook per frame for the session: dev only,
-- gone at the next reload; costs only while a watch runs.)
local setters, hooked = {}, {}
local function WatchSetters(name, on)
	local frame = rawget(_G, name)
	if on and frame and not hooked[name] then
		hooked[name] = true
		hooksecurefunc(frame, "SetAlpha", function(_, alpha)
			local s = setters[name]
			if not s then return end
			local stack = debugstack(3, 1, 0) or "?"
			local who = stack:match("AddOns[/\\]([^/\\]+)") or stack:match("^[^:]+") or "?"
			local a = type(alpha) == "number" and ("%.2f"):format(alpha) or "secret"
			local key = who .. " " .. a
			s.counts[key] = (s.counts[key] or 0) + 1
			if s.last and s.last ~= who then s.handoffs = s.handoffs + 1 end
			s.last = who
			if #s.order < 30 then s.order[#s.order + 1] = who:gsub("^ControllerForever", "CF") .. ">" .. a end
		end)
	end
	if on then
		setters[name] = { counts = {}, order = {}, handoffs = 0 }
		return
	end
	local s = setters[name] or { counts = {}, order = {}, handoffs = 0 }
	setters[name] = nil
	local out = {}
	for key, n in pairs(s.counts) do out[#out + 1] = key .. " x" .. n end
	table.sort(out)
	return out, s.handoffs, s.order
end

local function Loaded()
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	return IsLoaded(ADDON)
end
local function Version()
	local Get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	return Get and Get(ADDON, "Version") or "?"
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

-- The frames to watch, made once per watch (one walk of _G: a dev test).
local function Frames()
	local list, seen = {}, {}
	local function Add(f, name)
		if seen[f] or type(f) ~= "table" or type(f.GetAlpha) ~= "function" or type(f.IsShown) ~= "function" then return end
		if f.IsForbidden and f:IsForbidden() then return end
		seen[f] = true
		list[#list + 1] = { name = name, f = f, turns = 0, flips = 0, low = 1, high = 0, secret = 0 }
	end
	for _, name in ipairs(GAME) do
		local f = rawget(_G, name)
		if f then Add(f, name) end
	end
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame then Add(entry.frame, "managed:" .. tostring(entry.name or entry.group)) end
	end
	for name, f in pairs(_G) do
		if type(name) == "string" and type(f) == "table" and (name:find("^ControllerForever") or name:find("^Cinematic"))
			and type(f.GetParent) == "function" and type(f.GetObjectType) == "function" then
			local ok, parent = pcall(f.GetParent, f)
			if ok and (parent == nil or parent == UIParent or parent == WorldFrame) then Add(f, name) end
		end
	end
	return list
end

-- Each frame's alpha and Show state every frame for `seconds`; CineMode's
-- own flips too. Returns the frames that flickered (4+ turns or 4+ flips).
local function Watch(r, label, seconds, prompt)
	r.cfSettleEnd = GetTime() + SETTLE
	r:WaitFor(("Hands off: settling (%s)"):format(label), { handsOff = true, seconds = SETTLE,
		check = function() return GetTime() >= r.cfSettleEnd end })
	local frames = Frames()
	local cineFlips, cineWas = 0, ns.IsCineModeOn and ns.IsCineModeOn()
	local samples = 0
	local sampler = CreateFrame("Frame")
	sampler:SetScript("OnUpdate", function()
		samples = samples + 1
		for i = 1, #frames do
			local w = frames[i]
			local shown = w.f:IsShown() and true or false
			if w.shown ~= nil and shown ~= w.shown then w.flips = w.flips + 1 end
			w.shown = shown
			local a = w.f:GetAlpha()
			if issecretvalue and issecretvalue(a) then
				w.secret = w.secret + 1
			else
				if w.last then
					local d = a - w.last
					if d > 0.02 or d < -0.02 then
						local dir = d > 0 and 1 or -1
						if w.dir and dir ~= w.dir then w.turns = w.turns + 1 end
						w.dir = dir
					end
				end
				w.last = a
				if a < w.low then w.low = a end
				if a > w.high then w.high = a end
			end
		end
		local cine = ns.IsCineModeOn and ns.IsCineModeOn()
		if cine ~= cineWas then cineFlips = cineFlips + 1 cineWas = cine end
	end)
	local stop = GetTime() + seconds
	r:WaitFor(prompt or ("Hands off: watching every frame (%s)"):format(label), { handsOff = not prompt,
		seconds = seconds, check = function() return GetTime() >= stop end })
	sampler:SetScript("OnUpdate", nil)
	table.sort(frames, function(a, b) return a.turns + a.flips > b.turns + b.flips end)
	local bad, moved = {}, 0
	for _, w in ipairs(frames) do
		if w.turns + w.flips > 0 then
			moved = moved + 1
			if moved <= 25 then
				r:Log(("  %s: %d alpha turns, %d show flips, alpha %.2f-%.2f, shown now %s, secret %d"):format(w.name, w.turns,
					w.flips, w.low, w.high, tostring(w.shown), w.secret))
			end
		end
		if w.turns >= 4 or w.flips >= 4 then bad[#bad + 1] = ("%s (%d turns, %d flips)"):format(w.name, w.turns, w.flips) end
	end
	r:Log(("  %s: %d frames watched over %d draws, %d moved, CineMode flips %d, CineMode now %s"):format(label, #frames,
		samples, moved, cineFlips, tostring(ns.IsCineModeOn and ns.IsCineModeOn())))
	return bad, cineFlips
end
-- (Dev/ControllerForeverSupportTest.lua watches the same way.)
ns.CFWatch, ns.CFWatchSetters = Watch, WatchSetters

ns.TestKit.Define({
	name = "cfflicker",
	key = "cfFlickerTest",
	title = "ControllerForever flicker",
	about = "a player's flashing with ControllerForever: every frame's alpha turns and show flips, CineMode off, on and a walk",
	needs = "WoW Forever, out of a fight, no target, room to walk forward",
	gamepad = true,
	settings = {},
	putBack = function(extra) return PutBack(extra) end,
	context = function()
		return ("ControllerForever loaded %s, version %s, CineMode %s, gamepad UI %s"):format(tostring(Loaded()),
			tostring(Version()), tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
			tostring(ns.GamepadUIOn and ns.GamepadUIOn()))
	end,
	steps = {
		{ key = "solo", title = "ControllerForever alone with Cinematic", run = function(r)
			if not ns.SoloAddons then return r:Skip("no solo here") end
			-- (Another test's solo on: never ours to take over or turn off. Run
			-- q5f6b found totalRP3's on, solo refused, ControllerForever never
			-- loaded, and back's solo off ended that other test's solo.)
			local other = CinematicDB.soloAddons
			if type(other) == "table" then
				local ours = false
				for _, name in ipairs(other.keep or {}) do if name == ADDON then ours = true end end
				if not ours then
					return r:Fail("another solo is on (" .. table.concat(other.keep or {}, ", ") ..
						"): finish that test, or /cine debug solo off, then run this again")
				end
				if Loaded() then return r:Log("already alone with Cinematic") end
			end
			ns.SoloAddons(ADDON, true, PARTS)
			local kept = false
			for _, name in ipairs(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}) do
				if name == ADDON then kept = true end
			end
			if not kept then return r:Fail("solo didn't take ControllerForever: nothing switched") end
			CinematicDB.cfFlickerSolo = true
			-- (A new install leaves Quality of Life out, v2.1.49's Modules.lua
			-- OFF_FOR_NEW: the player started fresh. Kept, put back in back.)
			r:Keep("loadQoL", CinematicDB.loadQoL == nil and NIL or CinematicDB.loadQoL)
			CinematicDB.loadQoL = false
			r:Log("Quality of Life left out from this reload, as on a new install")
			r:Log("solo for " .. ADDON .. ": " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, for ControllerForever alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "setup", title = "the player's changed settings", run = function(r)
			if not Loaded() then return r:Skip(ADDON .. " isn't loaded") end
			r:Log("ControllerForever " .. tostring(Version()) .. " (the player's: 3.9.67)")
			-- Its parts loaded now: just the player's five.
			local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
			local want, loaded, extra = {}, {}, {}
			for _, part in ipairs(PARTS) do want[part] = true end
			local GetNum = (C_AddOns and C_AddOns.GetNumAddOns) or GetNumAddOns
			local GetInfo = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
			for i = 1, GetNum() do
				local name = GetInfo(i)
				if name and name ~= ADDON and name:find("^" .. ADDON) and IsLoaded(name) then
					if want[name] then loaded[#loaded + 1] = name else extra[#extra + 1] = name end
				end
			end
			r:Verdict(#loaded == #PARTS and #extra == 0, ("ControllerForever parts as the player's: %d of %d loaded%s"):format(
				#loaded, #PARTS, #extra > 0 and (", extra: " .. table.concat(extra, ", ")) or ""))
			r:Verdict(ns.ModuleWanted and not ns.ModuleWanted("qol"), "Quality of Life left out, as on the player's new install")
			-- A fresh profile as the Welcome window's new-player start made theirs:
			-- the defaults (an empty profile) and their 13 changes. (Runs qed8e and
			-- q30f2 were your profile with the 13 on top.) Set straight into it,
			-- not r:Set: the kit's undo writes into whichever profile is live at
			-- the end; the profile is deleted in back.
			local mine = ns.ActiveProfile()
			if mine == TEST_PROFILE then return r:Fail("already on " .. TEST_PROFILE .. ": a run cut off before? Stop, then run it again") end
			r:Keep("loginProfile", mine)
			r:Keep("loginChar", ns.chardb.profile == nil and NIL or ns.chardb.profile)
			r:Keep("loginAccount", ns.db.profile == nil and NIL or ns.db.profile)
			if ns.ProfileExists(TEST_PROFILE) then ns.DeleteProfile(TEST_PROFILE) end
			-- (A profile is kept as its changes from the defaults: the 13 are it.
			-- Switching to it loads and applies them as for a player.)
			local saved = {}
			for _, key in ipairs(SETTINGS) do saved[key] = PLAYER[key] end
			ns.db.profiles[TEST_PROFILE] = saved
			ns.db.profileNotes[TEST_PROFILE] = "cfflicker test"
			r:Verdict(ns.SetProfile(TEST_PROFILE) and ns.ActiveProfile() == TEST_PROFILE, "on a fresh profile, " .. TEST_PROFILE)
			-- (Read back against the defaults: the same 13 as their /cine log.)
			local changed = {}
			for key, default in pairs(ns.DEFAULTS) do
				local value = ns.db[key]
				if value ~= default and type(value) ~= "table" and not key:find("^debug") then
					changed[#changed + 1] = key .. "=" .. tostring(value)
				end
			end
			table.sort(changed)
			r:Log(("changed settings (%d): %s"):format(#changed, table.concat(changed, ", ")))
			r:Verdict(#changed == #SETTINGS, ("the profile's changes match the player's: %d of %d"):format(#changed, #SETTINGS))
			if UnitAffectingCombat("player") or UnitExists("target") then
				r:WaitFor("Leave the fight and clear your target (Esc)", { check = function()
					return not UnitAffectingCombat("player") and not UnitExists("target")
				end })
			end
		end },
		{ key = "idle", title = "CineMode off, hands off", run = function(r)
			if not Loaded() then return r:Skip(ADDON .. " isn't loaded") end
			CineOff(r)
			local bad = Watch(r, "CineMode off", 6)
			r:Shot("CineMode off")
			r:Verdict(#bad == 0, "no frame flickers with CineMode off: " .. (#bad == 0 and "none" or table.concat(bad, ", ")))
		end },
		{ key = "cine", title = "CineMode on, hands off", run = function(r)
			if not Loaded() then return r:Skip(ADDON .. " isn't loaded") end
			CineOn(r)
			local bad = Watch(r, "CineMode on", 6)
			r:Shot("CineMode on")
			r:Verdict(#bad == 0, "no frame flickers with CineMode on: " .. (#bad == 0 and "none" or table.concat(bad, ", ")))
		end },
		{ key = "walk", title = "CineMode on, a short walk", run = function(r)
			if not Loaded() then return r:Skip(ADDON .. " isn't loaded") end
			CineOn(r)
			local bad, flips = Watch(r, "walk", 10, "Walk forward for about 3 seconds, then stop and wait")
			r:Shot("after the walk")
			r:Log(("  CineMode went off and on %d times (their Walk and Run turn it off)"):format(flips))
			r:Verdict(#bad == 0, "no frame flickers on a walk: " .. (#bad == 0 and "none" or table.concat(bad, ", ")))
			CineOff(r)
		end },
		{ key = "chatskin", title = "ControllerForever's Chat Skin on, CineMode on, chat lines arriving", run = function(r)
			-- (Runs 1-4 had ControllerForever fading nothing: your Chat Skin is
			-- off, its default. Its skin sets the chat windows' alpha itself at an
			-- apply, a fight's start and end, and each line with Fade When Quiet
			-- on (ControllerForever_Skins.lua:2069-2110, 2353, 8089); CineMode
			-- fades the same windows. On here: Opacity 70%, Fade When Quiet 10 s.)
			if not Loaded() then return r:Skip(ADDON .. " isn't loaded") end
			local skins = CFSkins()
			local cfdb = rawget(_G, "ControllerForeverDB")
			if not (skins and skins.applyChat and type(cfdb) == "table") then
				return r:Fail("ControllerForever's skins (ControllerForever.Skins.applyChat) not found")
			end
			cfdb.skins = type(cfdb.skins) == "table" and cfdb.skins or {}
			local was = cfdb.skins.chat
			r:Keep("cfChat", type(was) == "table" and Copy(was) or NIL)
			cfdb.skins.chat = { on = true, opacity = 70, idleFade = 10 }
			local okA, errA = pcall(skins.applyChat)
			local plan = skins.chatState and skins.chatState.plan
			r:Verdict(okA and plan and plan.skinned, ("Chat Skin on: applied %s, skinned %s, opacity %s, fade when quiet %s"):format(
				tostring(okA and "ok" or errA), tostring(plan and plan.skinned), tostring(plan and plan.alpha),
				tostring(plan and plan.idleFade)))
			CineOn(r)
			-- Chat lines while the watch runs (after its 3 s settle): each wakes
			-- the skin's Fade When Quiet; then quiet for 10 s, it fades to 0.
			local lines = 0
			for i, at in ipairs({ 4, 5.5, 7, 8.5 }) do
				C_Timer.After(at, function()
					local chat = rawget(_G, "ChatFrame1")
					if chat then
						chat:AddMessage(("Cinematic test line %d (cfflicker)"):format(i))
						lines = lines + 1
					end
				end)
			end
			WatchSetters("ChatFrame1", true)
			local bad = Watch(r, "Chat Skin on", 20)
			local by, handoffs, order = WatchSetters("ChatFrame1", false)
			r:Log(("  chat lines added: %d; ChatFrame1:SetAlpha by: %s"):format(lines,
				#by > 0 and table.concat(by, ", ") or "none"))
			r:Log(("  ChatFrame1 hand-offs %d; first calls: %s"):format(handoffs, table.concat(order, " ")))
			r:Shot("Chat Skin on, CineMode on, after the lines")
			r:Verdict(#bad == 0, "no frame flickers with ControllerForever's Chat Skin on: " ..
				(#bad == 0 and "none" or table.concat(bad, ", ")))
			-- (Your Chat Skin back now, not only at the end.)
			local undo = CinematicDB.cfFlickerTestUndo
			r:Log("put back: " .. tostring(PutBack({ cfChat = undo and undo.extra and undo.extra.cfChat })))
			if undo and undo.extra then undo.extra.cfChat = nil end
			CineOff(r)
		end },
		{ key = "layoutfade", title = "ControllerForever's Layout Opacity at 50, CineMode on then off", run = function(r)
			-- (ControllerForever's layout fade: below 100 it sets the gamepad
			-- bar and its buttons back to its own alpha about 10 times a second,
			-- and never yields that bar to anything else
			-- (ControllerForever_Layout.lua:2903-2915, 3202-3255). Cinematic
			-- fades the same bar (gamepadbars). Yours is 100: the loop sat idle.)
			if not Loaded() then return r:Skip(ADDON .. " isn't loaded") end
			local cfdb = rawget(_G, "ControllerForeverDB")
			local bar = rawget(_G, "GamepadMainActionBarFrame")
			if type(cfdb) ~= "table" or not bar then
				return r:Fail("ControllerForeverDB or GamepadMainActionBarFrame not found")
			end
			-- (Run 6's shot had ControllerForever's own menu up, its one-time
			-- "Your Buttons Are Ready" on a new character: closed first.)
			local menu = ControllerForeverMenu()
			if menu and menu.isOpen and menu.isOpen() then
				pcall(menu.close)
				r:Log("  ControllerForever's menu was open: closed (" .. tostring(not menu.isOpen()) .. ")")
			end
			-- (Run 7: no clash saved, so the clash finder (Conflicts.lua,
			-- unreleased bd40f14f) has to find ControllerForever itself. Run 6
			-- left one; not known if it was found there or earlier.)
			local found = ns.db.clashesFound or {}
			local wasClash = found[BAR]
			r:Keep("cfClash", wasClash or NIL)
			r:Keep("cfClashPick", wasClash and ns.db.conflictPicks[wasClash .. ":clash:" .. BAR] or NIL)
			if ns.ForgetClash then ns.ForgetClash(BAR) end
			r:Verdict(found[BAR] == nil and ns.ForgetClash ~= nil, "no clash saved for the bar before the watch (was " ..
				tostring(wasClash) .. ")")
			r:Keep("cfBarOpacity", cfdb.barOpacity == nil and NIL or cfdb.barOpacity)
			cfdb.barOpacity = 50
			r:Log(("  Layout Opacity 50; bar shown %s, alpha %.2f"):format(tostring(bar:IsShown()), bar:GetAlpha()))
			local fadeEnd = GetTime() + 2
			r:WaitFor("Hands off: ControllerForever's fade settling", { handsOff = true, seconds = 2,
				check = function() return GetTime() >= fadeEnd end })
			r:Verdict(math.abs(bar:GetAlpha() - 0.5) < 0.05, ("ControllerForever's fade runs: the bar at %.2f (50%% wanted)"):format(bar:GetAlpha()))
			-- When the finder names it: seconds after CineMode came on.
			local onAt, foundAfter = GetTime(), nil
			local ticker = C_Timer.NewTicker(0.1, function(self)
				if (ns.db.clashesFound or {})[BAR] then foundAfter = GetTime() - onAt self:Cancel() end
			end)
			CineOn(r)
			-- (First window: it flashes until the finder catches it, 6 put-backs
			-- in 10 s then up to 15 s of listening: only logged.)
			WatchSetters(BAR, true)
			local badFirst = Watch(r, "Layout Opacity 50, CineMode on, finder at work", 15)
			local by, handoffs, order = WatchSetters(BAR, false)
			r:Log(("  first window: bar alpha now %.2f; flicker %s; SetAlpha by: %s"):format(bar:GetAlpha(),
				#badFirst == 0 and "none" or table.concat(badFirst, ", "), #by > 0 and table.concat(by, ", ") or "none"))
			r:Log(("  bar hand-offs %d; first calls: %s"):format(handoffs, table.concat(order, " ")))
			-- (Run 7 needed the clash finder: 8 s of flicker, then the bar left to
			-- ControllerForever. Support/ControllerForever.lua now follows the
			-- bar's alpha from the start: no flicker, no clash, the bar faded.)
			local named = (ns.db.clashesFound or {})[BAR]
			r:Verdict(named == nil, ("no clash needed for the bar (%s named%s)"):format(tostring(named),
				foundAfter and (", %.1f s after CineMode came on"):format(foundAfter) or ""))
			r:Verdict(#badFirst == 0, "CineMode on, from the start: no flicker (" ..
				(#badFirst == 0 and "none" or table.concat(badFirst, ", ")) .. ")")
			local barSeen = bar:GetEffectiveAlpha()
			r:Verdict(not ns.IsCineModeOn() or (type(barSeen) == "number" and barSeen < 0.05)
				or not ns.IsFaded(bar), ("the bar faded by CineMode on top of its 50%% (seen %.2f, faded %s)"):format(
				type(barSeen) == "number" and barSeen or -1, tostring(ns.IsFaded(bar))))
			-- (Second window, CineMode still on: after the finder, no flicker.)
			WatchSetters(BAR, true)
			local badOn = Watch(r, "Layout Opacity 50, CineMode on, after the finder", 8)
			local by1, handoffs1, order1 = WatchSetters(BAR, false)
			ticker:Cancel()
			r:Log(("  after the finder: bar alpha now %.2f; SetAlpha by: %s"):format(bar:GetAlpha(),
				#by1 > 0 and table.concat(by1, ", ") or "none"))
			r:Log(("  bar hand-offs %d; first calls: %s"):format(handoffs1, table.concat(order1, " ")))
			r:Shot("Layout Opacity 50, CineMode on, after the finder")
			-- (Judged by what's drawn, not hand-offs: the support follows its
			-- SetAlpha with a hook, ours inside its own call, so its 0.50 and
			-- our 0.00 swap every time and the bar is never drawn between.
			-- Run qf674: 209 hand-offs, no flicker, the bar at 0.00.)
			local onAlpha = bar:GetAlpha()
			r:Verdict(#badOn == 0 and onAlpha < 0.05, ("CineMode on after the finder: no flicker (%s), the bar at %.2f (%d hand-offs)"):format(
				#badOn == 0 and "none" or table.concat(badOn, ", "), onAlpha, handoffs1))
			CineOff(r)
			WatchSetters("GamepadMainActionBarFrame", true)
			local badOff = Watch(r, "Layout Opacity 50, CineMode off", 6)
			local by2, handoffs2, order2 = WatchSetters("GamepadMainActionBarFrame", false)
			r:Log(("  CineMode off: bar alpha now %.2f; SetAlpha by: %s"):format(bar:GetAlpha(),
				#by2 > 0 and table.concat(by2, ", ") or "none"))
			r:Log(("  bar hand-offs %d; first calls: %s"):format(handoffs2, table.concat(order2, " ")))
			local offAlpha = bar:GetAlpha()
			r:Verdict(#badOff == 0 and math.abs(offAlpha - 0.5) < 0.05, ("CineMode off: no flicker (%s), the bar at its own %.2f (%d hand-offs)"):format(
				#badOff == 0 and "none" or table.concat(badOff, ", "), offAlpha, handoffs2))
			-- (Your Layout Opacity back now, not only at the end.)
			local undo = CinematicDB.cfFlickerTestUndo
			r:Log("put back: " .. tostring(PutBack({ cfBarOpacity = undo and undo.extra and undo.extra.cfBarOpacity })))
			if undo and undo.extra then undo.extra.cfBarOpacity = nil end
		end },
		{ key = "back", title = "your profile and addon list back", run = function(r)
			-- (Before the reload, so Quality of Life loads again with it.)
			local undo = CinematicDB.cfFlickerTestUndo
			local said = PutBack(undo and undo.extra)
			if undo and undo.extra then undo.extra.loginProfile = nil end
			r:Log("put back: " .. tostring(said or "nothing"))
			r:Verdict(not (ns.ProfileExists and ns.ProfileExists(TEST_PROFILE)), "the test profile is gone")
			if not CinematicDB.cfFlickerSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.cfFlickerSolo = nil
			ns.SoloAddons("off", true)
			-- (No reload of its own: runs qed8e and q30f2 reloaded here, before the
			-- queue saved the result, and were marked cut off. The queue's Reload
			-- at the end saves it and loads your list.)
			r:Log("addon list put back: your addons load at the next reload (the queue's Reload)")
		end },
	},
})
