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
-- Into CinematicDB.cfSupportTestLog. Dev copy only.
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
		{ key = "solo", title = "Controller Forever and its parts alone with Cinematic", run = function(r)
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
		end },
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
