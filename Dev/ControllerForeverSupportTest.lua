-- /cine debug cfsupport: Controller Forever with ours (Support/ControllerForever.lua).
-- What the addon kit's generic stages can't see (its rows, hide and come back
-- and every frame on screen covered, are the kit's):
--   solo      Controller Forever and all its parts alone with Cinematic (a Reload)
--   setup     its ready recipe; how we hold its parts (the bar followed, its
--             buttons with the gamepad bars, its button picture left to it,
--             Quest talk and Shoulder Cam yields as its settings have them)
--   showpress its Layout fade at 50% with Show on Press (its busiest loop,
--             0.05 s): CineMode on 8 s, off 6 s, every frame watched for
--             flicker; the bar faded on top of its 50% (hands off)
--   skins     its Chat Skin on: the chat windows and tabs it sets followed,
--             CineMode on 8 s with no flicker; your Chat Skin back (hands off)
--   parts     its parts that are off to start with turned on (your settings
--             kept), a Reload: each of its own rows on the Addons page
--             hidden and shown (hands off)
--   purge     (4.2.12) its purge radar's own sample, on any class: hidden and
--             shown by its row, not brought up by the mouse (hands off)
--   veil      the Gamepad action bars row hidden, a Reload: its login veil
--             (5 s of its own alpha on its buttons) mustn't undo our fade,
--             and they come back when the row's let go (hands off)
--   talk      talk to any NPC: its talk box has the conversation, Quest talk
--             stays away (your one action)
--   off       its Edit Layout Off on the minimap (gameWindowToggle reaches
--             the same local toggleOff as its X): left to it, then On: ours
--             again; your Edit Layout as it was (hands off; audit 2026-12-11)
--   rows      its Quest talk and Shoulder Cam rows on Addons > Conflicts:
--             listed, Ours stops each standing aside, your picks back
--             (hands off; audit 2026-12-11)
--   back      your addon list and its settings back (a Reload)
-- Into CinematicDB.cfSupportTestLog.
--
-- /cine debug cfkeyboard: its Keyboard Mode (the gamepad UI off), its own bars
-- and the parts that came with 4.2 (its own test: the gamepad UI is on above).
--   solo      as above
--   turnon    Keyboard Mode, its compass, info bar, rotation strip, orbs, arcs
--             and target marker on (your settings kept), a Reload
--   bars      each of its bars up fades with its game row; every frame of the
--             row hidden, then shown: the game's own bar never drawn, bar 1's
--             art neither (hands off)
--   cinemode  the same watch with CineMode on, then off (hands off)
--   parts     each new row hidden, then shown (hands off)
--   marker    target an enemy: its target marker hidden and shown, its plate
--             up all along (your one action)
--   back      its settings and your addon list back (a Reload)
-- Into CinematicDB.cfKeyboardTestLog.
--
-- /cine debug cfpadrow: its gamepad buttons through a login, and under the
-- Gamepad action bars row (run q7f8a: LB, RB and the sticks at 0 after a login
-- with CineMode on, its D-pad and face buttons up with the row hidden).
--   solo      as above
--   loginoff  CineMode off, a Reload; then the look it gives each button itself
--   loginon   CineMode on, a Reload; CineMode off: the same looks again
--   row       the row hidden, then shown: the game's bar, its picture of it and
--             its buttons, both sides of each logged (hands off)
--   back      your CineMode and addon list back (a Reload)
-- Into CinematicDB.cfPadRowTestLog. Dev copy only.
local _, ns = ...

local ADDON = "ControllerForever"
local LABEL = "Controller Forever"
local NIL = "<nil>"
local function Was(v) if v == NIL then return nil end return v end
local loadedAt = GetTime() -- (this file loads at each login: the veil step's clock)

local function DB()
	local db = rawget(_G, "ControllerForeverDB")
	return type(db) == "table" and db or nil
end
local function Part(key)
	local cf = rawget(_G, "ControllerForever")
	local part = type(cf) == "table" and rawget(cf, key)
	return type(part) == "table" and part or nil
end
local function Bar() return rawget(_G, "GamepadMainActionBarFrame") end
local function GamepadUI() return ns.GamepadUIOn and ns.GamepadUIOn() and true or false end

-- Everything both sides hold on one frame, for a log line (q4441 and q8576:
-- its buttons and missing-buffs row read 0 where we wanted them up, and the
-- log couldn't say whose 0 it was).
-- Its own last write on one frame, as we follow it (nil: not ours).
local function OwnBase(frame)
	for _, each in ipairs(ns.managed or {}) do
		if each.frame == frame then return each.baseAlpha end
	end
end

local function Probe(frame)
	if type(frame) ~= "table" then return "not made" end
	local entry
	for _, each in ipairs(ns.managed or {}) do
		if each.frame == frame then entry = each break end
	end
	local cf = rawget(_G, "ControllerForever")
	local layout = cf and rawget(cf, "Layout")
	local function N(v) return type(v) == "number" and ("%.2f"):format(v) or tostring(v) end
	return ("%s: alpha %s, shown %s | its: lastFade %s, fadedOut %s, veilBase %s, veilSet %s, dim %s | ours: %s"):format(
		tostring(frame:GetName()), N(frame:GetAlpha()), tostring(ns.Flag(frame:IsShown())),
		N(type(layout) == "table" and rawget(layout, "lastFadeAlpha")), tostring(rawget(frame, "crFadedOut")),
		N(rawget(frame, "crVeilBase")), N(rawget(frame, "crVeilSet")), N(rawget(frame, "crDim")),
		entry and ("group %s, alpha %s, base %s, applied %s, own %s, told %s"):format(tostring(entry.group),
			N(entry.alpha), N(entry.baseAlpha), N(entry.applied), tostring(entry.ownAlpha),
			tostring(rawget(frame, "cinematicOwnAlpha") ~= nil)) or "not managed")
end

local function Seen(frame)
	if type(frame) ~= "table" then return nil end
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(frame:IsVisible()) and alpha or 0
end

-- Its bind buttons that are drawn now (the default binds bind most).
local function Shoulders()
	local list = {}
	for _, name in ipairs(ns.ControllerForeverLayoutFaded and ns.ControllerForeverLayoutFaded() or {}) do
		local f = rawget(_G, name)
		if type(f) == "table" and name:find("Shoulder") and ns.Flag(f:IsShown()) then list[#list + 1] = f end
	end
	return list
end

local function MenuClosed()
	local menu = Part("Menu")
	if menu and type(menu.isOpen) == "function" and menu.isOpen() and type(menu.close) == "function" then
		pcall(menu.close)
	end
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "the gamepad UI on, Controller Forever loaded with its buttons by the gamepad bar, no first-run popup",
	ready = function()
		if not DB() then return false, "Controller Forever's settings aren't loaded" end
		if not GamepadUI() then return false, "the gamepad UI is off" end
		local bar = Bar()
		if not (bar and ns.Flag(bar:IsShown())) then return false, "Forever's gamepad bar isn't up" end
		if DB().tutorialDone ~= true then return false, "its first-run tutorial is still due" end
		local menu = Part("Menu")
		if menu and type(menu.isOpen) == "function" and menu.isOpen() then return false, "its menu is open" end
		return true
	end,
	make = function(r)
		local db = DB()
		if not db then return end
		-- (Its tutorial chooser 9 s after a login, and "Your buttons are
		-- ready" after it: Menu.lua:36217-36266, BindGuide.lua:1414-1468.)
		if db.tutorialDone ~= true then
			r:Keep("cf:tutorialDone", db.tutorialDone == nil and NIL or db.tutorialDone)
			db.tutorialDone = true
		end
		if db.tutorialPick == nil then
			r:Keep("cf:tutorialPick", NIL)
			db.tutorialPick = "later"
		end
		-- (Turning the gamepad UI on reloads the UI by itself: the pick-up
		-- saved first, or the run ends there as cut off, run q2bb7. The addon
		-- kit's probes run again in its next step: AddonKitTest.lua addonKitRetry.)
		if not GamepadUI() then
			CinematicDB.testPadWasOn = true -- (the end box offers to turn it off again)
			r:SaveResume()
			local _, label = r:WaitFor("Turn on your controller, then click Turn on the gamepad UI. The UI reloads by itself.", {
				check = GamepadUI, buttons = { { kind = "padui" }, "Can't do it" } })
			if label == "Can't do it" then
				CinematicDB[r.def.key .. "Resume"] = nil
				return
			end
			r:WaitFor("Reload, so its gamepad buttons are made", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end
		r:Sleep(1)
		MenuClosed()
	end,
	putBack = function(extra)
		local db, said = DB(), {}
		if not db then return nil end
		if extra["cf:tutorialDone"] ~= nil then
			db.tutorialDone = Was(extra["cf:tutorialDone"])
			said[#said + 1] = "tutorial flag"
		end
		if extra["cf:tutorialPick"] ~= nil then
			db.tutorialPick = Was(extra["cf:tutorialPick"])
			said[#said + 1] = "tutorial pick"
		end
		if #said == 0 then return nil end
		return "Controller Forever put back: " .. table.concat(said, ", ")
	end,
	guide = {
		"Plug in your controller and press a button on it.",
		"Type /console InputDeviceInterfaceStyle 1 (or Escape, Options, Gamepad: tick Enable Gamepad UI). The UI reloads.",
	},
})

-- Its parts that are off to start with, by their saved switch, and our row
-- for each (Support/ControllerForever.lua ROWS).
local PARTS = {
	{ "missingBuffs", "cfMissingBuffs", "ControllerForeverMissingBuffs" },
	{ "petAbilities", "cfPetAbilities", "ControllerForeverPetAbilities" },
	{ "procAlerts", "cfProcAlerts", "ControllerForeverProcAlerts" },
	{ "buffRadar", "cfBuffRadar", "ControllerForeverBuffRadar" },
	{ "dispelRadar", "cfDispelRadar", "ControllerForeverDispelRadar" },
	{ "rezRadar", "cfRezRadar", "ControllerForeverRezRadar" },
	{ "enemyList", "cfEnemyList", "ControllerForeverEnemyList" },
	{ "gatherLabels", "cfGatherList", "ControllerForeverGatherList" },
	{ "bagCounter", nil, "ControllerForeverBagCounter" },
}

local function Force(key, state)
	ns.db.frameForce[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

local function PutBackAll(extra)
	local said = {}
	local db = DB()
	if db then
		for _, part in ipairs(PARTS) do
			local was = extra["cfpart:" .. part[1]]
			if was ~= nil then db[part[1]] = Was(was) said[#said + 1] = part[1] end
		end
		if extra["cf:barOpacity"] ~= nil then db.barOpacity = Was(extra["cf:barOpacity"]) said[#said + 1] = "Layout Opacity" end
		if extra["cf:showOnPress"] ~= nil then
			local layout = Part("Layout")
			local was = Was(extra["cf:showOnPress"])
			if layout and type(layout.setShowOnPress) == "function" then pcall(layout.setShowOnPress, was) end
			said[#said + 1] = "Show on Press"
		end
		if extra["cf:chat"] ~= nil then
			db.skins = type(db.skins) == "table" and db.skins or {}
			db.skins.chat = Was(extra["cf:chat"])
			local skins = Part("Skins")
			if skins and type(skins.applyChat) == "function" then pcall(skins.applyChat) end
			said[#said + 1] = "Chat Skin"
		end
	end
	if extra["cf:addonFrames"] ~= nil then
		for key, was in pairs(extra["cf:addonFrames"]) do ns.db.addonFrames[key] = Was(was) end
		said[#said + 1] = "Addons page rows"
	end
	for _, key in ipairs({ "gamepadbars" }) do
		local was = extra["force:" .. key]
		if was ~= nil then Force(key, Was(was)) said[#said + 1] = "row " .. key end
	end
	if extra["cf:purgePreview"] then
		local purge = Part("PurgeRadar")
		if purge and type(purge.preview) == "function" then pcall(purge.preview, false) end
		Force("addon:cfPurgeRadar", nil)
		said[#said + 1] = "purge radar sample"
	end
	if extra["cf:frameKeysReset"] ~= nil then
		ns.db.frameKeysReset = Was(extra["cf:frameKeysReset"])
		said[#said + 1] = "Reset frame keys after a reload"
	end
	if extra.cineWas ~= nil and ns.IsCineModeOn and Cinematic_ToggleCineMode
		and (ns.IsCineModeOn() and true or false) ~= extra.cineWas then
		Cinematic_ToggleCineMode()
		said[#said + 1] = "CineMode"
	end
	return #said > 0 and ("put back: " .. table.concat(said, ", ")) or nil
end

local function CineOn(r)
	r.cineAllowed = true
	if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end
end
local function CineOff(r)
	if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end
	r.cineAllowed = nil
end

local function Solo(r)
	if not ns.SoloAddons then return r:Skip("no solo here") end
	local other = CinematicDB.soloAddons
	if type(other) == "table" then
		local ours = false
		for _, name in ipairs(other.keep or {}) do if name == ADDON then ours = true end end
		if not ours then
			return r:Fail("another solo is on (" .. table.concat(other.keep or {}, ", ") ..
				"): finish that test, or /cine debug solo off, then run this again")
		end
		if ns.AddonUp(ADDON) then return r:Log("already alone with Cinematic") end
	end
	ns.SoloAddons(ADDON, true)
	CinematicDB.cfSupportSolo = true
	r:Log("solo for " .. ADDON .. ": " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
	r:WaitFor("Reload, for Controller Forever alone with Cinematic", { check = function() return false end,
		buttons = { { kind = "reload" } } })
end

ns.TestKit.Define({
	name = "cfsupport",
	key = "cfSupportTest",
	title = "Controller Forever support",
	about = "Controller Forever's own fades, skins, login veil, parts and talk box with CineMode's",
	needs = "WoW Forever, the gamepad UI, out of a fight, an NPC to talk to nearby",
	gamepad = true,
	settings = { "questTalk" },
	context = function()
		return ("Controller Forever up %s, gamepad UI %s, CineMode %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(GamepadUI()), tostring(ns.IsCineModeOn and ns.IsCineModeOn()))
	end,
	putBack = PutBackAll,
	steps = {
		{ key = "solo", title = "Controller Forever and its parts alone with Cinematic", run = Solo },
		{ key = "setup", title = "set up; how we hold its parts", run = function(r)
			if not ns.AddonUp(ADDON) then return r:Fail(LABEL .. " isn't loaded") end
			r:AddonReady(ADDON)
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			r:Keep("force:gamepadbars", ns.db.frameForce.gamepadbars or NIL)
			r:Sleep(2)
			local bar, pad = Bar(), rawget(_G, "ControllerForeverPadDisplay")
			r:Verdict(bar and not ns.FrameYieldedTo(bar), "Forever's gamepad bar isn't left to it: CineMode still fades it")
			r:Verdict(ns.IsLeftAlone("ControllerForeverPadDisplay"), "its button picture is left to it (it copies the bar)")
			local shoulders = Shoulders()
			local faded = 0
			for _, f in ipairs(shoulders) do if ns.IsFaded(f) then faded = faded + 1 end end
			r:Log(("its bind buttons drawn: %d, faded by us: %d; button picture shown %s"):format(#shoulders, faded,
				tostring(pad and ns.Flag(pad:IsShown()))))
			r:Verdict(#shoulders > 0 and faded == #shoulders, "its bind buttons fade with the Gamepad action bars row")
			local talk = Part("TalkBox")
			local style = talk and type(talk.style) == "function" and talk.style() or "not loaded"
			r:Log("its talk box style: " .. tostring(style) .. "; Quest talk yields to: " ..
				tostring(ns.FeatureYieldedTo("questTalk")))
			r:Verdict((style ~= "off" and style ~= "not loaded") == (ns.FeatureYieldedTo("questTalk") == LABEL),
				"Quest talk stands aside exactly while its talk box is on")
			local camera = Part("Camera")
			local view = camera and type(camera.view) == "function" and camera.view() or "?"
			r:Verdict((view ~= "game") == (ns.FeatureYieldedTo("shoulderCam") == LABEL),
				"Shoulder Cam stands aside only with one of its camera views (" .. tostring(view) .. ")")
			r:Shot("set up: its buttons by the gamepad bar")
		end },
		{ key = "showpress", title = "its Layout fade at 50% with Show on Press, CineMode on then off (hands off)",
			run = function(r)
			local db, layout, bar = DB(), Part("Layout"), Bar()
			if not (db and layout and bar and ns.CFWatch) then return r:Fail("its Layout, the bar or the watch not found") end
			MenuClosed()
			r:Keep("cf:barOpacity", db.barOpacity == nil and NIL or db.barOpacity)
			local wasPress = type(layout.isShowOnPress) == "function" and layout.isShowOnPress() or db.barOpacityPress
			r:Keep("cf:showOnPress", wasPress == nil and NIL or wasPress)
			if type(layout.setOpacity) == "function" then pcall(layout.setOpacity, 50) else db.barOpacity = 50 end
			if type(layout.setShowOnPress) == "function" then pcall(layout.setShowOnPress, true) end
			r:Sleep(2)
			r:Log(("Layout Opacity 50 + Show on Press: bar alpha %.2f"):format(bar:GetAlpha()))
			Force("gamepadbars", nil)
			CineOn(r)
			ns.CFWatchSetters("GamepadMainActionBarFrame", true)
			local badOn = ns.CFWatch(r, "Show on Press, CineMode on", 8)
			local by, handoffs = ns.CFWatchSetters("GamepadMainActionBarFrame", false)
			r:Log("  bar SetAlpha by: " .. (#by > 0 and table.concat(by, ", ") or "none") .. "; hand-offs " .. handoffs)
			local seen = Seen(bar)
			r:Verdict(#badOn == 0, "CineMode on: no flicker (" .. (#badOn == 0 and "none" or table.concat(badOn, ", ")) .. ")")
			r:Verdict(not ns.IsFaded(bar) or (seen ~= nil and seen < 0.05),
				("the bar as CineMode wants it (faded %s, seen %s)"):format(tostring(ns.IsFaded(bar)), tostring(seen)))
			r:Shot("Show on Press, CineMode on")
			CineOff(r)
			local badOff = ns.CFWatch(r, "Show on Press, CineMode off", 6)
			r:Verdict(#badOff == 0, "CineMode off: no flicker (" .. (#badOff == 0 and "none" or table.concat(badOff, ", ")) .. ")")
			local back = bar:GetAlpha()
			r:Verdict(type(back) == "number" and back > 0.3 and back < 0.7,
				("CineMode off: the bar back at its own 50%% (%.2f)"):format(type(back) == "number" and back or -1))
			local undo = CinematicDB.cfSupportTestUndo
			r:Log(tostring(PutBackAll({ ["cf:barOpacity"] = undo and undo.extra and undo.extra["cf:barOpacity"],
				["cf:showOnPress"] = undo and undo.extra and undo.extra["cf:showOnPress"] })))
			if undo and undo.extra then undo.extra["cf:barOpacity"], undo.extra["cf:showOnPress"] = nil, nil end
		end },
		{ key = "skins", title = "its Chat Skin on, CineMode on (hands off)", run = function(r)
			local db, skins = DB(), Part("Skins")
			if not (db and skins and type(skins.applyChat) == "function") then return r:Fail("its skins not found") end
			db.skins = type(db.skins) == "table" and db.skins or {}
			r:Keep("cf:chat", db.skins.chat == nil and NIL or db.skins.chat)
			db.skins.chat = { on = true, opacity = 70, idleFade = 10 }
			local ok, err = pcall(skins.applyChat)
			r:Sleep(1)
			local followed = ns.ControllerForeverFollowed or {}
			local list = {}
			for name in pairs(followed) do list[#list + 1] = name end
			table.sort(list)
			r:Log(("Chat Skin applied %s; followed now: %s"):format(ok and "ok" or tostring(err),
				#list > 0 and table.concat(list, ", ") or "none"))
			r:Verdict(followed.ChatFrame1 == true, "the chat window its skin sets is followed")
			CineOn(r)
			local bad = ns.CFWatch(r, "Chat Skin on, CineMode on", 8)
			r:Verdict(#bad == 0, "no flicker with its Chat Skin (" .. (#bad == 0 and "none" or table.concat(bad, ", ")) .. ")")
			r:Shot("its Chat Skin, CineMode on")
			CineOff(r)
			local undo = CinematicDB.cfSupportTestUndo
			r:Log(tostring(PutBackAll({ ["cf:chat"] = undo and undo.extra and undo.extra["cf:chat"] })))
			if undo and undo.extra then undo.extra["cf:chat"] = nil end
		end },
		{ key = "parts", title = "its parts that start off, turned on (a Reload)", run = function(r)
			local db = DB()
			if not db then return r:Fail("its settings not found") end
			local rows = {}
			for _, part in ipairs(PARTS) do
				r:Keep("cfpart:" .. part[1], db[part[1]] == nil and NIL or db[part[1]])
				db[part[1]] = true
				if part[2] then rows[part[2]] = ns.db.addonFrames[part[2]] == nil and NIL or ns.db.addonFrames[part[2]] end
			end
			rows.cfFlightTimer = ns.db.addonFrames.cfFlightTimer == nil and NIL or ns.db.addonFrames.cfFlightTimer
			r:Keep("cf:addonFrames", rows)
			for key in pairs(rows) do ns.db.addonFrames[key] = true end
			r:WaitFor("Reload, for Controller Forever's parts", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "rows", title = "each of its rows hidden, then shown (hands off)", seconds = 40, run = function(r)
			r:AddonReady(ADDON)
			-- (Its login veil, about 5 s, holds every frame of its on the
			-- screen down and gives each back the last alpha it saw at its end,
			-- Layout.lua:2990-3075: q4441's missing-buffs row read 0 shown,
			-- 3 s in. Past it, so a row's check is the row's.)
			r:Sleep(math.max(3, 9 - (GetTime() - loadedAt)))
			for _, part in ipairs(PARTS) do
				local f = rawget(_G, part[3])
				if not part[2] then
					r:Verdict(type(f) ~= "table" or ns.IsFaded(f), part[3] .. ": with the bags row")
				elseif type(f) ~= "table" or not ns.Flag(f:IsShown()) then
					r:Log(("%s: not shown here (made %s): its row not judged"):format(part[3], tostring(type(f) == "table")))
				elseif (OwnBase(f) or 1) < 0.05 then
					-- (Shown but at its own 0, which we follow: q6c32's
					-- missing-buffs row. Our row can't bring it above that.)
					r:Verdict(ns.IsFaded(f), part[3] .. ": faded by its own row")
					r:Log(part[3] .. ": at its own 0, its row not judged: " .. Probe(f))
				else
					r:Verdict(ns.IsFaded(f), part[3] .. ": faded by its own row")
					-- (The alpha we set, shown or not: its missing-buffs row hides
					-- itself once nothing's missing, MissingBuffs.lua:1419, and
					-- run q8b7e read that as 0 both times. Its own shown state logged.)
					r:Log(("before, %.1f s since the login: %s"):format(GetTime() - loadedAt, Probe(f)))
					Force("addon:" .. part[2], "hide")
					r:Sleep(1.2)
					local hidden, hiddenUp = f:GetAlpha(), ns.Flag(f:IsShown())
					r:Log("hidden: " .. Probe(f))
					Force("addon:" .. part[2], "show")
					r:Sleep(1.2)
					local shown, shownUp = f:GetAlpha(), ns.Flag(f:IsShown())
					r:Log("shown: " .. Probe(f))
					Force("addon:" .. part[2], nil)
					r:Verdict(hidden < 0.05 and shown > 0.3, ("%s: hidden %.2f (up %s), shown %.2f (up %s)"):format(
						part[3], hidden, tostring(hiddenUp), shown, tostring(shownUp)))
				end
			end
			r:Shot("its parts on")
		end },
		{ key = "purge", title = "its purge radar's sample hidden, then shown (hands off)", seconds = 20,
			gameOnly = "its real frame and sample", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return end
			r:AddonReady(ADDON)
			r:Sleep(math.max(1, 9 - (GetTime() - loadedAt))) -- (past its login veil)
			local purge = Part("PurgeRadar")
			if not (purge and type(purge.preview) == "function") then return r:Fail("its purge radar isn't in this version") end
			r:Keep("cf:addonFrames", { cfPurgeRadar = ns.db.addonFrames.cfPurgeRadar == nil and NIL or ns.db.addonFrames.cfPurgeRadar })
			r:Keep("cf:purgePreview", true)
			ns.db.addonFrames.cfPurgeRadar = true
			pcall(purge.preview, true)
			local f = rawget(_G, "ControllerForeverPurgeRadar")
			if type(f) ~= "table" then return r:Fail("its purge radar wasn't made: " .. tostring(purge.problem)) end
			local till = GetTime() + 8
			while not ns.IsFaded(f) and GetTime() < till do r:Sleep(0.25) end
			r:Verdict(ns.IsFaded(f), "faded by its own row")
			local entry = ns.managedOf[f]
			r:Verdict(entry and entry.group == "addon:cfPurgeRadar" and not ns.HoverByRect(entry),
				"the mouse at its spot doesn't bring it up")
			-- (Till it's there, our fade time and a second over: a fixed wait failed good rows, qeca9.)
			local function Wait(up)
				local limit = GetTime() + (up and ns.FadeInTime() or ns.FadeOutTime()) + 3
				repeat r:Sleep(0.1) until (up and f:GetEffectiveAlpha() > 0.95) or (not up and f:GetEffectiveAlpha() < 0.05)
					or GetTime() > limit
				return f:GetEffectiveAlpha()
			end
			Force("addon:cfPurgeRadar", "show")
			local first = Wait(true)
			r:Shot("purge radar sample, up")
			Force("addon:cfPurgeRadar", "hide")
			Wait(false)
			local most, stop = 0, GetTime() + 2.5
			while GetTime() < stop do
				most = math.max(most, f:GetEffectiveAlpha())
				r:Sleep(0.05)
			end
			r:Log("hidden: " .. Probe(f))
			r:Shot("purge radar sample, hidden")
			Force("addon:cfPurgeRadar", "show")
			local back = Wait(true)
			r:Verdict(first > 0.95 and most < 0.05 and back > 0.95,
				("up %.2f, hidden and stays hidden (most %.2f), back %.2f"):format(first, most, back))
			Force("addon:cfPurgeRadar", nil)
			pcall(purge.preview, false)
		end },
		{ key = "veil", title = "the Gamepad action bars row hidden, then a Reload", run = function(r)
			-- (Rows hidden by their key come back at every login unless Reset
			-- frame keys after a reload is unticked, Core.lua:7177: run q8b7e's
			-- row was let go before its veil ran. Unticked here, as a player can.)
			if ns.db.frameKeysReset ~= false then
				r:Keep("cf:frameKeysReset", ns.db.frameKeysReset == nil and NIL or ns.db.frameKeysReset)
				ns.db.frameKeysReset = false
			end
			for _, f in ipairs(Shoulders()) do r:Log("its own, before our row: " .. Probe(f)) end
			Force("gamepadbars", "hide")
			r:Sleep(1.5)
			local list = Shoulders()
			r:Verdict(#list > 0 and (Seen(list[1]) or 1) < 0.05, "its bind buttons hidden with the row before the Reload")
			r:WaitFor("Reload: its login veil runs on its buttons", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "afterveil", title = "after the login veil: still hidden, then back (hands off)", seconds = 14, run = function(r)
			-- (Its own verdict first: q8b7e's row was let go at login, which
			-- read as the veil's fault.)
			r:Verdict(ns.db.frameForce and ns.db.frameForce.gamepadbars == "hide",
				"the Gamepad action bars row still hidden after the Reload")
			local samples = {}
			for _ = 1, 16 do
				local list = Shoulders()
				local a = list[1] and Seen(list[1])
				samples[#samples + 1] = ("%.1fs:%s"):format(GetTime() - loadedAt, a and ("%.2f"):format(a) or "-")
				r:Sleep(0.5)
			end
			r:Log("its first bind button through the login (time since load: seen): " .. table.concat(samples, " "))
			-- (Judged on the buttons it has up itself, by its own last write,
			-- which we follow: it keeps LB, RB, L3, R3, ST and SE at 0 on
			-- purpose, run q6c32, which q4441 and q8576 took for ours.)
			local list = Shoulders()
			local seenHeld = 0
			for i = 1, #list do
				r:Log("held, after its veil: " .. Probe(list[i]))
				if (Seen(list[i]) or 0) > 0.05 then seenHeld = seenHeld + 1 end
			end
			r:Verdict(seenHeld == 0, ("every shown button of its hidden after its veil lifts (%d of %d seen)"):format(
				seenHeld, #list))
			Force("gamepadbars", nil)
			r:Sleep(2)
			list = Shoulders() -- (again: q6c32 had none shown while held)
			local want, up = 0, 0
			for i = 1, #list do
				r:Log("let go: " .. Probe(list[i]))
				if (OwnBase(list[i]) or 0) > 0.3 then
					want = want + 1
					if (Seen(list[i]) or 0) > 0.3 then up = up + 1 end
				end
			end
			if want == 0 then
				r:Log(("let go: none of its %d shown buttons up by its own look: not judged (the shot shows the bar)"):format(#list))
			else
				r:Verdict(up == want, ("back when the row's let go: %d of the %d it has up"):format(up, want))
			end
			r:Shot("after the veil, the row let go")
		end },
		{ key = "talk", title = "talk to an NPC: its talk box, not ours", run = function(r)
			local talk = Part("TalkBox")
			local style = talk and type(talk.style) == "function" and talk.style()
			if not style or style == "off" then return r:Skip("its talk box is off or not loaded") end
			r:Set("questTalk", true)
			r:WaitFor("Talk to any NPC nearby (a vendor or a quest giver)", { check = function()
				local g, q = rawget(_G, "GossipFrame"), rawget(_G, "QuestFrame")
				return (g and ns.Flag(g:IsShown())) or (q and ns.Flag(q:IsShown()))
			end })
			r:Sleep(1.5)
			-- (One frame per style, TalkBox.lua:878, 1014, 1157: run q8b7e read
			-- only the Box one, while its default Cinematic band was up.)
			local up
			for _, name in ipairs({ "ControllerForeverTalkBox", "ControllerForeverDialogueBand", "ControllerForeverDialogueBanner" }) do
				local f = rawget(_G, name)
				if f and ns.Flag(f:IsShown()) then up = name end
			end
			local ours = rawget(_G, "CinematicQuestTalkPanel")
			r:Log(("its talk box (%s) shown: %s; ours shown %s; Quest talk active %s"):format(style, tostring(up),
				tostring(ours and ns.Flag(ours:IsShown())), tostring(ns.QuestTalkActive and ns.QuestTalkActive())))
			r:Verdict(up ~= nil, "its talk box is up for the talk")
			r:Verdict(not (ours and ns.Flag(ours:IsShown())), "Quest talk stays away: no window of ours over its box")
			r:Shot("talking: its talk box only")
		end },
		{ key = "off", title = "its Edit Layout Off on the minimap, then On (hands off)", run = function(r)
			local layout, cluster, map = Part("Layout"), rawget(_G, "MinimapCluster"), rawget(_G, "Minimap")
			if not (layout and type(layout.gameWindowToggle) == "function" and cluster) then
				return r:Fail("its Layout or the minimap not found")
			end
			local db = DB()
			if db and type(db.gameWindowsOff) == "table" and db.gameWindowsOff.MinimapCluster then
				return r:Skip("the minimap is Off in its Edit Layout already: left as you set it")
			end
			local function Ours() return ns.IsFaded(cluster) or (map and ns.IsFaded(map)) or false end
			if not Ours() then return r:Skip("CineMode isn't fading the minimap (its page off?)") end
			-- (Off and back On before any verdict: your Edit Layout as it was.)
			pcall(layout.gameWindowToggle, cluster)
			r:Sleep(1)
			local offWho, offOurs, offAlpha = ns.FrameYieldedTo(map or cluster), Ours(), cluster:GetAlpha()
			pcall(layout.gameWindowToggle, cluster)
			r:Sleep(1.5)
			local onWho, onOurs = ns.FrameYieldedTo(map or cluster), Ours()
			r:Log(("Off: left to %s, ours %s, alpha %s; On: left to %s, ours %s"):format(tostring(offWho),
				tostring(offOurs), tostring(offAlpha), tostring(onWho), tostring(onOurs)))
			r:Verdict(offWho == LABEL and not offOurs, "Off: the minimap left to it, not faded by us")
			r:Verdict(onWho == nil and onOurs, "On: the minimap ours again")
		end },
		{ key = "rows", title = "its Quest talk and Shoulder Cam rows on Addons > Conflicts (hands off)", run = function(r)
			local rows = {}
			for _, row in ipairs(ns.CONFLICTS or {}) do
				if row.addon == LABEL then rows[row.key] = row end
			end
			r:Verdict(rows.questTalk ~= nil and rows.shoulderCam ~= nil, "Quest talk and Shoulder Cam rows listed")
			for _, key in ipairs({ "questTalk", "shoulderCam" }) do
				local row = rows[key]
				if row then
					local was = ns.GetDB().conflictPicks[row.id]
					local pick, picked = ns.ConflictPick(row)
					r:Log(("%s: pick %s (%s), its version on %s, asked at login %s"):format(key, tostring(pick),
						picked and "picked" or "not picked", tostring(ns.ConflictTheirsOn(row)),
						tostring(ns.ConflictUndecided(row))))
					r:Verdict(picked or not ns.ConflictUndecided(row), key .. ": an unpicked row isn't asked at login")
					ns.SetConflictPick(row, "ours")
					local yielded = ns.FeatureYieldedTo(key)
					ns.SetConflictPick(row, was)
					r:Verdict(yielded == nil, key .. ": Ours, it doesn't stand aside (" .. tostring(yielded) .. ")")
				end
			end
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			local undo = CinematicDB.cfSupportTestUndo
			r:Log(tostring(PutBackAll(undo and undo.extra or {})))
			if not CinematicDB.cfSupportSolo then return r:Log("addon list left as it was") end
			CinematicDB.cfSupportSolo = nil
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})

-- Its Keyboard Mode test: see the top.
local KEY_SETTINGS = {
	__keyboardMode = true, compass = true, infoBar = true, rotStrip = true, orbs = true, bodyArcs = true, targetMark = true,
	tutorialDone = true,
	__keysTour = "later", -- (its Keyboard Mode welcome window 9 s after a login, over every shot: run qeca9)
}
-- Its bar, our row, the game's bar it stands in for.
local KEY_PAIRS = {
	{ "ControllerForeverKeyBar1", "mainbar", "MainActionBar" },
	{ "ControllerForeverKeyBar2", "bottomleft", "MultiBarBottomLeft" },
	{ "ControllerForeverKeyBar3", "bottomright", "MultiBarBottomRight" },
	{ "ControllerForeverKeyBar4", "right1", "MultiBarRight" },
	{ "ControllerForeverKeyBar5", "right2", "MultiBarLeft" },
	{ "ControllerForeverKeyBar6", "bar6", "MultiBar5" },
	{ "ControllerForeverKeyBar7", "bar7", "MultiBar6" },
	{ "ControllerForeverKeyBar8", "bar8", "MultiBar7" },
	{ "ControllerForeverKeyBarstance", "stance", "StanceBar" },
	{ "ControllerForeverKeyBarpet", "pet", "PetActionBar" },
	{ "ControllerForeverCornerBag", "bags", "BagsBar" },
}
-- The other parts: our row, its frame (by name, or found).
local KEY_PARTS = {
	{ "cfCompass", "ControllerForeverCompass" }, { "cfInfoBar", "ControllerForeverInfoBar" },
	{ "cfMyKeys", "ControllerForeverKeyBarmine" }, { "cfRotationStrip", "ControllerForeverRotationStrip" },
	{ "cfHealthOrb", "ControllerForeverHealthOrb" }, { "cfPowerOrb", "ControllerForeverPowerOrb" },
	{ "cfBodyArcs", function() local arcs = Part("BodyArcs") return arcs and rawget(arcs, "frame") end },
}

local function KeysPutBack(extra)
	ns.testFadeTime = nil
	local said, db = {}, DB()
	if db then
		for key in pairs(KEY_SETTINGS) do
			local was = extra["cfkey:" .. key]
			if was ~= nil then db[key] = Was(was) said[#said + 1] = key end
		end
	end
	if extra["cf:addonFrames"] ~= nil then
		for key, was in pairs(extra["cf:addonFrames"]) do ns.db.addonFrames[key] = Was(was) end
		said[#said + 1] = "Addons page rows"
	end
	for key, was in pairs(extra["cf:forces"] or {}) do Force(key, Was(was)) end
	if extra["cf:forces"] then said[#said + 1] = "rows hidden or shown by key" end
	if extra.cineWas ~= nil and ns.IsCineModeOn and Cinematic_ToggleCineMode
		and (ns.IsCineModeOn() and true or false) ~= extra.cineWas then
		Cinematic_ToggleCineMode()
		said[#said + 1] = "CineMode"
	end
	return #said > 0 and ("put back: " .. table.concat(said, ", ")) or nil
end

-- Bar 1's art, as drawn: 0 with nothing of it on screen.
local function ArtSeen()
	local bar, most = rawget(_G, "MainActionBar"), 0
	for _, key in ipairs({ "EndCaps", "BorderArt" }) do
		local art = type(bar) == "table" and bar[key]
		if type(art) == "table" and art.GetEffectiveAlpha and ns.Flag(art:IsVisible()) then
			local alpha = art:GetEffectiveAlpha()
			if not (issecretvalue and issecretvalue(alpha)) then most = math.max(most, alpha) end
		end
	end
	return most
end
-- Every frame drawn while fn runs: how many had one of the game's bars, or bar
-- 1's art, on screen. (Late: our driver's OnUpdate, after the fades'.)
local watcher
local function WatchGame(fn)
	local frames, bad, worst, art = 0, 0, {}, 0
	watcher = watcher or CreateFrame("Frame")
	watcher:SetScript("OnUpdate", function()
		frames = frames + 1
		local any = false
		for _, pair in ipairs(KEY_PAIRS) do
			local seen = Seen(rawget(_G, pair[3]))
			if seen and seen > 0.01 then
				any = true
				worst[pair[3]] = math.max(worst[pair[3]] or 0, seen)
			end
		end
		if any then bad = bad + 1 end
		if ArtSeen() > 0.01 then art = art + 1 end
	end)
	fn()
	watcher:SetScript("OnUpdate", nil)
	local list = {}
	for name, seen in pairs(worst) do list[#list + 1] = ("%s %.2f"):format(name, seen) end
	table.sort(list)
	return frames, bad, table.concat(list, ", "), art
end
local function JudgeWatch(r, label, fn)
	local frames, bad, worst, art = WatchGame(fn)
	r:Verdict(frames > 10 and bad == 0, ("%s: the game's own bars never drawn (%d of %d frames%s)"):format(label, bad, frames,
		worst ~= "" and (": " .. worst) or ""))
	r:Verdict(frames > 10 and art == 0, ("%s: bar 1's art never drawn (%d of %d frames)"):format(label, art, frames))
end

-- One of its frames through its row: hidden, then shown.
local function JudgeRow(r, f, key, name)
	if type(f) ~= "table" or not ns.Flag(f:IsShown()) then
		return r:Log(("%s: not shown here (made %s): not judged"):format(name, tostring(type(f) == "table")))
	end
	r:Verdict(ns.IsFaded(f), name .. ": faded by its row")
	-- (None of these sets itself to 0: a 0 here is ours taken for its own by
	-- its login veil, Support/ControllerForever.lua VeilRule. Run qeca9.)
	if (OwnBase(f) or 1) < 0.05 then return r:Fail(name .. ": stuck at 0 as its own: " .. Probe(f)) end
	-- (Waits for each fade to land: out of CineMode a row's key can take half a
	-- second to start one, and the player's fade is 1.5 s. Run qeca9 read both at 1.2 s.)
	local function Until(done)
		local till = GetTime() + 4
		repeat r:Sleep(0.1) until done(Seen(f)) or GetTime() > till
		return Seen(f)
	end
	ns.testFadeTime = 0.3
	Force(key, "hide")
	local hidden = Until(function(seen) return seen and seen < 0.01 end)
	Force(key, "show")
	local want = 0.95 * (OwnBase(f) or 1) * UIParent:GetEffectiveAlpha()
	local shown = Until(function(seen) return seen and seen >= want end)
	Force(key, nil)
	ns.testFadeTime = nil
	r:Verdict(hidden ~= nil and hidden < 0.05 and shown ~= nil and shown > 0.2, ("%s: hidden %s, shown %s"):format(name,
		tostring(hidden), tostring(shown)))
end

ns.TestKit.Define({
	name = "cfkeyboard",
	key = "cfKeyboardTest",
	title = "Controller Forever: Keyboard Mode and its new parts",
	about = "Controller Forever's own keyboard bars, compass, info bar, orbs, arcs and target marker with CineMode's fades",
	needs = "WoW Forever, the gamepad UI off, out of a fight, an enemy to target nearby",
	gamepad = false,
	context = function()
		local mode = Part("Mode")
		return ("Controller Forever up %s, its mode %s, gamepad UI %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(mode and type(mode.now) == "function" and mode.now()), tostring(GamepadUI()))
	end,
	putBack = KeysPutBack,
	steps = {
		{ key = "solo", title = "Controller Forever and its parts alone with Cinematic", run = Solo },
		{ key = "turnon", title = "Keyboard Mode and its new parts on (a Reload)", run = function(r)
			local db = DB()
			if not db then return r:Fail("its settings not found") end
			for key, value in pairs(KEY_SETTINGS) do
				r:Keep("cfkey:" .. key, db[key] == nil and NIL or db[key])
				db[key] = value
			end
			local rows, forces = {}, {}
			for _, part in ipairs(KEY_PARTS) do rows[part[1]] = true end
			rows.cfTargetMarker = true
			for key in pairs(rows) do
				rows[key] = ns.db.addonFrames[key] == nil and NIL or ns.db.addonFrames[key]
				forces["addon:" .. key] = ns.db.frameForce["addon:" .. key] or NIL
			end
			for _, pair in ipairs(KEY_PAIRS) do forces[pair[2]] = ns.db.frameForce[pair[2]] or NIL end
			r:Keep("cf:addonFrames", rows)
			r:Keep("cf:forces", forces)
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			for key in pairs(rows) do ns.db.addonFrames[key] = true end
			r:WaitFor("Reload, for Controller Forever's Keyboard Mode", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "bars", title = "its keyboard bars with the game's rows (hands off)", seconds = 45, run = function(r)
			local mode = Part("Mode")
			local now = mode and type(mode.now) == "function" and mode.now()
			if now ~= "keys" then return r:Fail("its Keyboard Mode isn't on (" .. tostring(now) .. ")") end
			r:Sleep(math.max(3, 9 - (GetTime() - loadedAt))) -- (past its login veil)
			MenuClosed()
			CineOff(r)
			local judged = 0
			for _, pair in ipairs(KEY_PAIRS) do
				local f = rawget(_G, pair[1])
				if type(f) == "table" and ns.Flag(f:IsShown()) then
					judged = judged + 1
					JudgeWatch(r, pair[2], function() JudgeRow(r, f, pair[2], pair[1]) end)
				else
					r:Log(pair[1] .. ": not up here")
				end
			end
			r:Verdict(judged >= 2, ("its own bars are up (%d)"):format(judged))
			r:Shot("its keyboard bars, no game bar behind them")
		end },
		{ key = "cinemode", title = "CineMode on, then off (hands off)", seconds = 16, run = function(r)
			JudgeWatch(r, "CineMode on", function() CineOn(r) r:Sleep(6) end)
			for _, name in ipairs({ "ControllerForeverKeyBar1", "ControllerForeverCornerBag" }) do
				local f = rawget(_G, name)
				r:Log(("CineMode on: %s seen %s"):format(name, tostring(Seen(f))))
			end
			r:Shot("CineMode on: its bars faded")
			JudgeWatch(r, "CineMode off", function() CineOff(r) r:Sleep(5) end)
			r:Verdict((Seen(rawget(_G, "ControllerForeverKeyBar1")) or 0) > 0.2, "CineMode off: its bar 1 back")
		end },
		{ key = "parts", title = "each of its new parts hidden, then shown (hands off)", seconds = 25, run = function(r)
			CineOff(r)
			r:Shot("its compass, info bar, orbs and arcs on")
			for _, part in ipairs(KEY_PARTS) do
				local f = part[2]
				if type(f) == "function" then f = f() else f = rawget(_G, f) end
				JudgeRow(r, f, "addon:" .. part[1], part[1])
			end
		end },
		{ key = "marker", title = "target an enemy: its target marker", run = function(r)
			local function Marker()
				local f = rawget(_G, "ControllerForeverPlateMarker_target")
				return type(f) == "table" and ns.Flag(f:IsVisible()) and f or nil
			end
			if not ns.TestSteps.Need(r, "enemyTarget", { ask = "Target any enemy whose nameplate you can see" }) then
				return r:Skip("no enemy to target")
			end
			CineOff(r)
			r:Sleep(1.5)
			local f = Marker()
			if not f then return r:Fail("the marker went before it could be judged") end
			r:Shot("its target marker up")
			JudgeRow(r, f, "addon:cfTargetMarker", "its target marker")
			local plate = f:GetParent()
			r:Log("its plate still shown: " .. tostring(plate and ns.Flag(plate:IsShown())))
		end },
		{ key = "back", title = "its settings and your addon list back", run = function(r)
			local undo = CinematicDB.cfKeyboardTestUndo
			r:Log(tostring(KeysPutBack(undo and undo.extra or {})))
			if not CinematicDB.cfSupportSolo then return r:Log("addon list left as it was") end
			CinematicDB.cfSupportSolo = nil
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})

-- Its bind buttons' own look, by name: what's on screen with ours at full.
local function ButtonLooks(r, when)
	local looks, up = {}, 0
	for _, f in ipairs(Shoulders()) do
		looks[f:GetName()] = f:GetAlpha()
		if f:GetAlpha() > 0.05 then up = up + 1 end
		r:Log(when .. ": " .. Probe(f))
	end
	return looks, up
end
local function PadState(r, when)
	local pad, own, close = rawget(_G, "ControllerForeverPadDisplay"), rawget(_G, "ControllerForeverPad1"), Part("UpClose")
	local bar = Bar()
	local shares = close and rawget(close, "shares")
	r:Log(("%s: %s; left to %s, forced %s | its picture %s, a button of it %s, by its own count %s, its Up Close %s, UI %s"):format(
		when, Probe(bar), tostring(bar and ns.FrameYieldedTo(bar)),
		tostring(ns.managedOf[bar] and ns.FrameForced(ns.managedOf[bar])), tostring(pad and pad:GetAlpha()),
		tostring(own and own:GetEffectiveAlpha()),
		tostring(close and type(close.alphaOf) == "function" and bar and close.alphaOf(bar)),
		tostring(type(shares) == "table" and shares.close), tostring(UIParent:GetAlpha())))
	return Seen(bar) or 1, Seen(pad) or 1
end
local function PastVeil(r)
	-- (Gone mid-test, q7526's three steps judged the game's bar alone.)
	if not ns.AddonUp(ADDON) then r:Abort(LABEL .. " isn't loaded any more: its solo was undone") return false end
	r:AddonReady(ADDON)
	r:Sleep(math.max(2, 9 - (GetTime() - loadedAt)))
	return true
end
local function PadRowPutBack(extra)
	extra = extra or {}
	local was = extra["force:gamepadbars"]
	if was ~= nil then Force("gamepadbars", Was(was)) end
	if extra.cineWas ~= nil and ns.IsCineModeOn and Cinematic_ToggleCineMode
		and (ns.IsCineModeOn() and true or false) ~= extra.cineWas then
		Cinematic_ToggleCineMode()
	end
	return "put back: the row, CineMode"
end
local function ReloadStep(r, why)
	r:WaitFor(why, { check = function() return false end, buttons = { { kind = "reload" } } })
end

ns.TestKit.Define({
	name = "cfpadrow",
	key = "cfPadRowTest",
	title = "Controller Forever: its gamepad buttons through a login and under their row",
	about = "Controller Forever's bind buttons back after a login with CineMode on, and its D-pad and face buttons with the row",
	needs = "WoW Forever, the gamepad UI, out of a fight",
	gamepad = true,
	cineMode = true, -- (each step sets it itself)
	context = function()
		return ("Controller Forever up %s, gamepad UI %s, CineMode %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(GamepadUI()), tostring(ns.IsCineModeOn and ns.IsCineModeOn()))
	end,
	putBack = PadRowPutBack,
	steps = {
		{ key = "solo", title = "Controller Forever and its parts alone with Cinematic", run = Solo },
		{ key = "loginoff", title = "CineMode off, a Reload", run = function(r)
			r:AddonReady(ADDON)
			r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() and true or false)
			r:Keep("force:gamepadbars", ns.db.frameForce.gamepadbars or NIL)
			-- (Its own switch: CineMode turned off by its key is back on at the next login, run q7526.)
			r:Set("fadeUI", false)
			ReloadStep(r, "Reload: a login with CineMode off")
		end },
		{ key = "looksoff", title = "the look it gives its buttons itself (hands off)", seconds = 12,
			gameOnly = "its real login fade", run = function(r)
			local atLogin = ns.IsCineModeOn() and true or false
			if not PastVeil(r) then return end
			if atLogin then return r:Abort("CineMode came on at this login: nothing to compare with") end
			local looks, up = ButtonLooks(r, "CineMode off all along")
			r:Keep("cf:looks", looks)
			r:Log(("its bind buttons it has up itself: %d"):format(up))
			r:Shot("CineMode off all along")
			r:Set("fadeUI", true)
			ReloadStep(r, "Reload: a login with CineMode on")
		end },
		{ key = "lookson", title = "the same after a login with CineMode on (hands off)", seconds = 16,
			gameOnly = "its real login fade", run = function(r)
			local atLogin = ns.IsCineModeOn() and true or false
			r:Log("CineMode at this login: " .. tostring(atLogin))
			if not PastVeil(r) then return end
			PadState(r, "CineMode on")
			r:Shot("CineMode on")
			CineOff(r)
			r:Sleep(3)
			local before = CinematicDB.cfPadRowTestUndo and CinematicDB.cfPadRowTestUndo.extra["cf:looks"] or {}
			local looks = ButtonLooks(r, "CineMode off again")
			local wrong, judged = {}, 0
			for name, want in pairs(before) do
				judged = judged + 1
				if math.abs((looks[name] or 0) - want) > 0.05 then
					wrong[#wrong + 1] = ("%s %.2f, was %.2f"):format(name, looks[name] or 0, want)
				end
			end
			r:Verdict(atLogin and judged > 0 and #wrong == 0, ("its bind buttons as without CineMode at login: %d of %d%s"):format(
				judged - #wrong, judged, #wrong > 0 and (" (" .. table.concat(wrong, "; ") .. ")") or ""))
			r:Shot("CineMode off again")
		end },
		{ key = "row", title = "the Gamepad action bars row hidden, then shown (hands off)", seconds = 14,
			gameOnly = "its picture of the bar", run = function(r)
			if not PastVeil(r) then return end
			CineOff(r)
			r:Sleep(2)
			PadState(r, "before")
			ns.CFWatchSetters("GamepadMainActionBarFrame", true)
			Force("gamepadbars", "hide")
			local bar, pad
			for i = 1, 6 do
				r:Sleep(0.5)
				bar, pad = PadState(r, ("hidden %.1f s"):format(i / 2))
			end
			local by, handoffs = ns.CFWatchSetters("GamepadMainActionBarFrame", false)
			r:Log("bar SetAlpha by: " .. (#by > 0 and table.concat(by, ", ") or "none") .. "; hand-offs " .. tostring(handoffs))
			r:Verdict(bar < 0.05, ("the game's bar hidden with its row: %.2f"):format(bar))
			r:Verdict(pad < 0.05, ("its picture of the bar hidden with it: %.2f"):format(pad))
			r:Shot("the row hidden")
			Force("gamepadbars", "show")
			r:Sleep(3)
			bar, pad = PadState(r, "shown")
			r:Verdict(bar > 0.3 and pad > 0.3, ("both back: %.2f, %.2f"):format(bar, pad))
			Force("gamepadbars", nil)
			r:Shot("the row shown")
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			local undo = CinematicDB.cfPadRowTestUndo
			r:Log(PadRowPutBack(undo and undo.extra or {}))
			if not CinematicDB.cfSupportSolo then return r:Log("addon list left as it was") end
			CinematicDB.cfSupportSolo = nil
			ns.SoloAddons("off", true)
			ReloadStep(r, "Reload, to get your addons back")
		end },
	},
})
