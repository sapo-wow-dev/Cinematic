-- /cine debug resetcvars: does Reset Settings give your game settings back,
-- the game's Damage numbers above all, with two of Cinematic's features
-- holding them (fixes ca8a9fb and 553ff33, audit 2026-11-23; ledger
-- Tools/tests/reset-cvars.md)? The REAL reset, then your whole setup put
-- back: a copy of your saved settings (account and character) rides
-- through the reset in what it keeps, and goes back after it.
--   1 setup  Combat Text Style on with Your damage Cinematic's, CineMode's
--            Hide combat text on, CineMode on: both hold the game's Damage
--            numbers (off). Yours set to on for the run if they were off.
--   2 reset  ns.ResetAddon(true), its own reload held back (as Forever's
--            "Type /reload to finish"): yours right away, every set let go,
--            nothing of yours left saved; your copy put in what it kept.
--            Then the Reload button.
--   3 after  after the reload, Cinematic as a fresh reset left it: your
--            Damage numbers yours? (PASS/FAIL) Then your copy put back, and
--            the Reload button again.
--   4 back   your setup back: the profile, the profiles' count, and every
--            game setting Cinematic holds or saved as before step 2
--            (PASS/FAIL per one; yours: the saved value
--            while one of ours holds it). At the end the run's settings go back.
-- Don't touch the welcome window in step 3: the next reload takes it away.
-- Stopped midway (or /cine debug resetcvars restore): your copy goes back
-- and it asks to reload. Into CinematicDB.resetCvarsTestLog. Dev copy only.
local _, ns = ...

local KEY = "resetCvarsTest"
local BACKUP = KEY .. "Backup"
local DAMAGES = { "floatingCombatTextCombatDamage", "floatingCombatTextCombatDamage_v2" }

-- A deep copy (a table met twice is copied once, so both keys share it).
local function DeepCopy(source, seen)
	if type(source) ~= "table" then return source end
	seen = seen or {}
	if seen[source] then return seen[source] end
	local copy = {}
	seen[source] = copy
	for k, v in pairs(source) do copy[DeepCopy(k, seen)] = DeepCopy(v, seen) end
	return copy
end

local function SetByLabel(label)
	for _, set in ipairs(ns.cvarSets or {}) do
		if set.label == label then return set end
	end
end

-- The client's Damage numbers settings (one or both).
local function Damages()
	local list = {}
	for _, cvar in ipairs(DAMAGES) do
		if GetCVar(cvar) ~= nil then list[#list + 1] = cvar end
	end
	return list
end

-- Your value as Cinematic sees it: the saved one while a set holds it.
local function Yours(cvar)
	local saved = ns.db and ns.db.savedCVars and ns.db.savedCVars[cvar]
	if saved ~= nil and ns.CVarHolder(cvar) then return saved end
	return GetCVar(cvar)
end

-- Every game setting Cinematic holds or keeps a value of: the sets', the
-- saved ones, the Nameplates rows', Graphics+'s.
local function Watched()
	local seen, list = {}, {}
	local function Add(cvar)
		if type(cvar) == "string" and not seen[cvar] and GetCVar(cvar) ~= nil then
			seen[cvar] = true
			list[#list + 1] = cvar
		end
	end
	for _, set in ipairs(ns.cvarSets or {}) do
		for cvar in pairs(set.values or {}) do Add(cvar) end
	end
	for _, store in ipairs({ ns.db and ns.db.savedCVars, ns.db and ns.db.cvarsBefore,
		ns.chardb and ns.chardb.cvarsBefore, ns.db and ns.db.graphicsPlusSaved }) do
		if type(store) == "table" then
			for cvar in pairs(store) do Add(cvar) end
		end
	end
	table.sort(list)
	return list
end

local function ActiveSets()
	local names = {}
	for _, set in ipairs(ns.cvarSets or {}) do
		if set.active then names[#names + 1] = tostring(set.label) end
	end
	return names
end

local function Count(t)
	local n = 0
	for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end
	return n
end

-- Your copy back as the saved settings, the run's own lines kept: true if
-- there was one. Takes hold at the next reload.
local function PutCopyBack()
	local backup = CinematicDB and CinematicDB[BACKUP]
	if type(backup) ~= "table" or type(backup.db) ~= "table" then return false end
	local db = backup.db
	for _, suffix in ipairs({ "Log", "PrevLog", "Undo", "Resume" }) do
		db[KEY .. suffix] = CinematicDB[KEY .. suffix]
	end
	db[BACKUP] = nil
	CinematicDB = db
	if type(backup.char) == "table" then CinematicCharDB = backup.char end
	return true
end

ns.TestKit.Define({
	name = "resetcvars",
	key = KEY,
	title = "Reset gives game settings back",
	about = "the real Reset Settings with two features holding Damage numbers, then your setup put back",
	needs = "Out of fights",
	settings = { "combatTextStyle", "combatTextDamageBy", "hideCombatText" },
	cvars = DAMAGES,
	cineMode = true,
	context = function()
		local parts = {}
		for _, cvar in ipairs(Damages()) do
			parts[#parts + 1] = ("%s now %s yours %s holder %s left alone %s"):format(cvar, tostring(GetCVar(cvar)),
				tostring(Yours(cvar)), tostring(ns.CVarHolder(cvar) and ns.CVarHolder(cvar).label),
				tostring(ns.db.cvarsLeftAlone and ns.db.cvarsLeftAlone[cvar]))
		end
		return ("profile %s; %s; sets held: %s"):format(tostring(ns.ActiveProfile and ns.ActiveProfile()),
			table.concat(parts, "; "), table.concat(ActiveSets(), ", "))
	end,
	putBack = function(extra)
		local said = {}
		-- (Quality of Life loaded for the run by step qol: left out again
		-- from the next reload.)
		if extra.qolWas == false and ns.SetModuleWanted then
			ns.SetModuleWanted("qol", false)
			said[#said + 1] = "Quality of Life left out again from the next reload"
		end
		if PutCopyBack() then
			said[#said + 1] = "your saved settings copy put back (reload to load it)"
			if ns.ReloadOrAsk then
				C_Timer.After(1, function() ns.ReloadOrAsk("Reset test: your settings are put back. Reload to load them.") end)
			end
		end
		for _, cvar in ipairs(DAMAGES) do
			local was = extra["yours_" .. cvar]
			if was ~= nil and was ~= "<nil>" and ns.SetYourCVar then
				ns.SetYourCVar(cvar, was)
				said[#said + 1] = cvar .. " yours back to " .. tostring(was)
			end
			if extra["leftAlone_" .. cvar] and ns.KeepYourCVar then
				ns.KeepYourCVar(cvar)
				said[#said + 1] = cvar .. " Keep yours ticked again"
			end
		end
		return #said > 0 and table.concat(said, ", ") or "nothing of its own"
	end,
	steps = {
		-- (CineMode's Hide combat text is Quality of Life's, a part a new
		-- install, and Reset Settings, leave out: qe972 2026-12-10, loadQoL
		-- false, its hold never came. Loaded for the run, left out again at
		-- the end.)
		{ key = "qol", title = "Quality of Life loaded (Hide combat text is in it)", run = function(r)
			if ns.ModuleLoaded("qol") then
				r:Verdict(true, "Quality of Life loaded")
				return
			end
			r:Keep("qolWas", false)
			ns.SetModuleWanted("qol", true)
			r:Log("  Quality of Life was left out: loaded from this reload, left out again when the test ends")
			r:WaitFor("Click Reload: CineMode's Hide combat text is in Quality of Life, left out on this setup.",
				{ buttons = { { kind = "reload" } }, check = function() return false end })
		end },
		{ key = "setup", title = "two features hold Damage numbers",
			proven = "resetcvars runs 1 (retail) + 2 (forever) 2026-11-23: both hold", run = function(r)
			local damages = Damages()
			if #damages == 0 then
				r:Skip("this client has no Damage numbers setting")
				return
			end
			for _, cvar in ipairs(damages) do
				if ns.db.cvarsLeftAlone and ns.db.cvarsLeftAlone[cvar] then
					r:Keep("leftAlone_" .. cvar, true)
					ns.UseOurCVar(cvar)
					r:Log("  " .. cvar .. ": Keep yours was ticked: Ours for the run")
				end
				local was = Yours(cvar)
				if was ~= "1" then
					r:Keep("yours_" .. cvar, was)
					ns.SetYourCVar(cvar, "1")
					r:Log(("  %s: yours set to 1 for the run (was %s)"):format(cvar, tostring(was)))
				end
			end
			-- (Each page and every switch above it on: ns.StyleOn and
			-- ns.Setting need the whole chain.)
			for _, key in ipairs({ "combatTextStyle", "hideCombatText" }) do
				local seen = {}
				while key and not seen[key] do
					seen[key] = true
					if ns.db[key] ~= true then r:Set(key, true) end
					key = ns.PageSwitchOf and ns.PageSwitchOf(key)
				end
			end
			if ns.db.styleGeneral ~= true then r:Set("styleGeneral", true) end
			r:Set("combatTextDamageBy", "ours")
			if ns.RefreshCombatTextStyle then ns.RefreshCombatTextStyle() end
			local page, cine = SetByLabel("Game's damage numbers off"), SetByLabel("Combat text off")
			if not ns.ModuleLoaded("qol") then
				r:Fail("Quality of Life isn't loaded: run step qol first (CineMode's Hide combat text is in it)")
				return
			end
			local function Both()
				return page and page.active and cine and cine.active and not InCombatLockdown() and "both held"
			end
			-- (CineMode already on: the hold comes at the next pass, nothing
			-- to do. qe972: "Turn CineMode on" asked with it on already.)
			if ns.IsCineModeOn() then
				r:WaitFor("CineMode is on: both take hold by themselves.", { handsOff = true, seconds = 10, check = Both })
			else
				r:WaitFor("Turn CineMode on (the button does it) and stay out of fights.",
					{ buttons = { { label = "CineMode on", fn = function()
						if not ns.IsCineModeOn() and Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end
					end } }, check = Both })
			end
			r:Log(("  CineMode's Hide combat text reads %s, CineMode %s"):format(tostring(ns.Setting("hideCombatText")),
				tostring(ns.IsCineModeOn())))
			for _, cvar in ipairs(damages) do
				r:Fields(cvar, { now = function() return GetCVar(cvar) end, yours = function() return Yours(cvar) end,
					holder = function() return ns.CVarHolder(cvar) and ns.CVarHolder(cvar).label end })
			end
			r:Verdict(page and page.active and cine and cine.active,
				"Combat Text Style and CineMode's combat text off both hold Damage numbers")
		end },
		-- (2026-12-10, the user's Damage numbers off for good: fix card
		-- Tools/audits/2026-12-10-cvar-two-holders.md. Offline:
		-- Tools/offline/cvarholdersmatrix.lua. This step: the game's real
		-- SetCVar hooks and CVAR_UPDATE, with the two real sets.)
		{ key = "twoheld", title = "your change while two features hold Damage numbers", run = function(r)
			local damages = Damages()
			if #damages == 0 then
				r:Skip("this client has no Damage numbers setting")
				return
			end
			local page, cine = SetByLabel("Game's damage numbers off"), SetByLabel("Combat text off")
			if not (page and page.active and cine and cine.active) then
				r:Fail("both don't hold Damage numbers (run step setup first): page "
					.. tostring(page and page.active) .. ", CineMode's " .. tostring(cine and cine.active))
				return
			end
			-- Your change, as the game's options make it: SetCVar from outside
			-- the addon's own writes.
			for _, cvar in ipairs(damages) do
				r:Log(("  %s before: now %s yours %s holder %s"):format(cvar, tostring(GetCVar(cvar)), tostring(Yours(cvar)),
					tostring(ns.CVarHolder(cvar) and ns.CVarHolder(cvar).label)))
				SetCVar(cvar, "1")
			end
			r:Sleep(1)
			for _, cvar in ipairs(damages) do
				r:Verdict(GetCVar(cvar) == "0" and Yours(cvar) == "1",
					("%s after your change: %s, yours %s (want 0 written back by Combat Text Style, yours 1 kept)"):format(
						cvar, tostring(GetCVar(cvar)), tostring(Yours(cvar))))
			end
			-- CineMode's hold lets go: Combat Text Style's still holds.
			r:Set("hideCombatText", false)
			r:WaitFor("CineMode's Hide combat text lets go.", { handsOff = true, seconds = 10,
				check = function() return not cine.active and "let go" end })
			r:Sleep(0.5)
			for _, cvar in ipairs(damages) do
				r:Verdict(GetCVar(cvar) == "0" and Yours(cvar) == "1",
					("%s with CineMode's let go: %s, yours %s (want 0, yours 1)"):format(cvar, tostring(GetCVar(cvar)),
						tostring(Yours(cvar))))
			end
			-- Combat Text Style's lets go: yours back.
			r:Set("combatTextDamageBy", "game")
			if ns.RefreshCombatTextStyle then ns.RefreshCombatTextStyle() end
			r:WaitFor("Combat Text Style lets go.", { handsOff = true, seconds = 10,
				check = function() return not page.active and "let go" end })
			r:Sleep(0.5)
			for _, cvar in ipairs(damages) do
				r:Verdict(GetCVar(cvar) == "1", ("%s with both let go: %s (want yours, 1)"):format(cvar, tostring(GetCVar(cvar))))
			end
		end },
		{ key = "reset", title = "the real Reset Settings",
			proven = "resetcvars runs 1 (retail) + 2 (forever) 2026-11-23: yours right after, none held", run = function(r)
			local damages = Damages()
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { events = { "PLAYER_REGEN_ENABLED" } })
			end
			-- (Before: your value of every watched setting and the profile, for step 4.)
			local before = {}
			for _, cvar in ipairs(Watched()) do before[cvar] = Yours(cvar) end
			r:Keep("before", before)
			r:Keep("profile", ns.ActiveProfile and ns.ActiveProfile() or "?")
			r:Keep("profiles", Count(CinematicDB.profiles))
			r:Log(("  watched: %d game settings; sets held: %s"):format(Count(before), table.concat(ActiveSets(), ", ")))
			-- Your copy (the reset changes the old tables too), then the reset,
			-- its reload held back: nothing yields from here to the copy's move.
			local old, char = CinematicDB, CinematicCharDB
			local copy = DeepCopy(old)
			copy[BACKUP] = nil
			local charCopy = type(char) == "table" and DeepCopy(char) or nil
			local Reload = ns.Reload
			ns.Reload = function() end
			local ok, err = pcall(ns.ResetAddon, true)
			ns.Reload = Reload
			local kept = CinematicDB
			if kept == old then
				r:Fail("the reset didn't run: " .. tostring(err))
				return
			end
			if type(kept) ~= "table" then
				kept = { resetKept = true }
				CinematicDB = kept
			end
			for _, suffix in ipairs({ "Log", "PrevLog", "Undo" }) do kept[KEY .. suffix] = old[KEY .. suffix] end
			kept[BACKUP] = { db = copy, char = charCopy }
			r:Verdict(ok, "Reset Settings ran: " .. tostring(err or "no error"))
			-- Right away (fix 1: yours written, nothing to write ours back).
			for _, cvar in ipairs(damages) do
				r:Verdict(GetCVar(cvar) == "1", ("%s right after the reset: %s (yours 1)"):format(cvar, tostring(GetCVar(cvar))))
			end
			local held = ActiveSets()
			r:Verdict(#held == 0, "every set let go by the reset (fix 2): " .. (#held > 0 and table.concat(held, ", ") or "none held"))
			r:Verdict(Count(ns.db.savedCVars) == 0, ("nothing of yours left saved: %d"):format(Count(ns.db.savedCVars)))
			-- (A moment later: features still running on the old settings may
			-- hold them again till the reload; logged, not judged.)
			r:Sleep(1)
			for _, cvar in ipairs(damages) do
				r:Log(("  a second later %s = %s, holder %s, saved yours %s"):format(cvar, tostring(GetCVar(cvar)),
					tostring(ns.CVarHolder(cvar) and ns.CVarHolder(cvar).label), tostring(ns.db.savedCVars[cvar])))
			end
			r:WaitFor("Click Reload. (A welcome window comes up after it: leave it, the test puts your setup back.)",
				{ buttons = { { kind = "reload" } } })
		end },
		{ key = "after", title = "after the reset's reload",
			proven = "resetcvars runs 1 (retail) + 2 (forever) 2026-11-23: yours after the reload", run = function(r)
			local damages = Damages()
			r:Log(("  CinematicDB as the reset left it: profiles %d, your copy %s"):format(Count(CinematicDB.profiles),
				tostring(type(CinematicDB[BACKUP]) == "table")))
			for _, cvar in ipairs(damages) do
				r:Fields(cvar, { now = function() return GetCVar(cvar) end, yours = function() return Yours(cvar) end,
					holder = function() return ns.CVarHolder(cvar) and ns.CVarHolder(cvar).label end })
				r:Verdict(Yours(cvar) == "1", ("%s after the reload: yours %s (want 1)"):format(cvar, tostring(Yours(cvar))))
			end
			local back = PutCopyBack()
			r:Verdict(back, "your saved settings copy put back")
			if not back then return end
			r:WaitFor("Click Reload to load your setup again.", { buttons = { { kind = "reload" } } })
		end },
		{ key = "back", title = "your setup back",
			proven = "resetcvars runs 1 (retail) + 2 (forever) 2026-11-23: profile, profiles, every game setting back", run = function(r)
			r:Sleep(4) -- (the features hold their settings again: the page's two-second refresh)
			local undo = CinematicDB[KEY .. "Undo"]
			local extra = undo and undo.extra or {}
			r:Verdict(ns.ActiveProfile and ns.ActiveProfile() == extra.profile,
				("profile %s (was %s)"):format(tostring(ns.ActiveProfile and ns.ActiveProfile()), tostring(extra.profile)))
			r:Verdict(Count(CinematicDB.profiles) == extra.profiles,
				("profiles %d (was %s)"):format(Count(CinematicDB.profiles), tostring(extra.profiles)))
			r:Verdict(CinematicDB[BACKUP] == nil, "no copy left in your saved settings")
			local diffs, n = {}, 0
			for cvar, was in pairs(type(extra.before) == "table" and extra.before or {}) do
				n = n + 1
				if was ~= "<nil>" and Yours(cvar) ~= nil and Yours(cvar) ~= was then
					diffs[#diffs + 1] = ("%s %s -> %s"):format(cvar, tostring(was), tostring(Yours(cvar)))
				end
			end
			table.sort(diffs)
			r:Verdict(#diffs == 0, ("%d game settings yours as before step 2%s"):format(n - #diffs,
				#diffs > 0 and ("; changed: " .. table.concat(diffs, ", ")) or ""))
			for _, cvar in ipairs(Damages()) do
				r:Fields(cvar, { now = function() return GetCVar(cvar) end, yours = function() return Yours(cvar) end })
			end
		end },
	},
})

-- /cine debug gfxlive: do Graphics Boost's settings (Graphics.lua's
-- ns.GRAPHICS_PLUS) show on screen as soon as they're written, or only after
-- a graphics restart (gxRestart)? Decided whether the page's Restart graphics
-- button was needed: no, removed 2026-12-11 (ledger
-- Tools/tests/graphics-restart.md). Hands off: stand still with the camera
-- still, outdoors, grass, water, far land and buildings in view. In this file,
-- not its own, so a /reload loads it (a new .toc line needs a game restart).
--   1 setup    Graphics+ on through its real path (Atmosphere loaded, its
--              switches ticked), GX_RESTARTED / CVAR_UPDATE counted from here
--   2 live     each setting written low then high by Graphics+ itself
--              (ns.ApplyGraphicsPlus), a shot after each, NO gxRestart,
--              then back to as it stood before the next one:
--              read back, whether the game restarted graphics by itself.
--              HDR's left out (needs an HDR display; its own comment: the
--              picture can go dark); four show nowhere a still shot sees
--              (written and read back only)
--   3 restart  every one high: a shot, gxRestart, a shot; every one low:
--              the same. A pair that matches = nothing waited for a restart.
--   4 control  qcde3's lit ground got ~15% brighter after the all-low
--              restart: a setting that waited, or the restart itself? Yours
--              untouched: a shot, gxRestart, shots 3 s and 12 s later, twice;
--              every one low: a shot, 12 s more and a shot (time alone), then
--              the same restart; then each setting that could change the whole
--              picture low on its own: a shot, gxRestart, a shot.
-- The shots are compared offline (pixel diffs). At the end your Graphics+
-- settings are put back and applied, and the graphics restarted once more
-- if step 3 ran. Into CinematicDB.gfxLiveTestLog. Dev copy only.
do
	local SKIP_GROUP = { HDR = "needs an HDR display; Graphics.lua: the picture can go dark" }
	-- (Written and read back, no shot: nothing a still shot from here shows.)
	local NO_SHOT = {
		nameplateMaxDistance = "shows only with a far mob's nameplate",
		cameraDistanceMaxZoomFactor = "shows only zooming out",
		ffxDeath = "shows only while dead",
		violenceLevel = "shows only in a fight",
	}
	local function Ends(setting)
		local values = setting.values
		if values then return values[1], values[#values] end
		return setting.min, setting.max
	end
	local function Tested()
		local list = {}
		for _, setting in ipairs(ns.GRAPHICS_PLUS or {}) do
			if not SKIP_GROUP[setting.group] and GetCVar(setting.cvar) ~= nil then list[#list + 1] = setting end
		end
		return list
	end
	local counts = { gx = 0, cvar = 0 }
	local watcher
	local function Write(r, setting, value)
		r:Set(setting.key, value)
		r:Set(setting.key .. "On", true)
	end
	local function ReadAll(list)
		local parts = {}
		for _, setting in ipairs(list) do parts[#parts + 1] = setting.cvar .. "=" .. tostring(GetCVar(setting.cvar)) end
		return table.concat(parts, " ")
	end
	-- Standing still outdoors before a pair of shots: q9519's run moved
	-- (7.1 yd/s) through 5 pairs and ended indoors, where these settings barely
	-- show: those pairs told nothing. Waits (YOUR TURN) only when not so.
	local function Still(r)
		local function Ok()
			local speed = GetUnitSpeed("player")
			return speed == 0 and not IsIndoors() and not IsFalling()
		end
		if Ok() then return true end
		r:Log(("waited: moving %s, indoors %s"):format(tostring(GetUnitSpeed("player") ~= 0), tostring(IsIndoors())))
		r:WaitFor("Stand still outdoors, camera still (the shots compare one setting)", { check = Ok })
		r:Sleep(1.5)
	end
	-- A shot taken again if you moved or jumped during it (qcde3's shadow pair
	-- had a jump in it, speed 0: nothing to compare).
	local function StillShot(r, label)
		for try = 1, 3 do
			Still(r)
			r:Shot(label .. (try > 1 and (" (again, try " .. try .. ")") or ""))
			if GetUnitSpeed("player") == 0 and not IsFalling() then return end
			r:Log("moved during that shot")
		end
	end
	-- gxRestart, waited for; false when no GX_RESTARTED came in 20 s.
	local function Restart(r)
		local gx = counts.gx
		r:Keep("gfxRestarted", true)
		r:Log("gxRestart: " .. tostring(pcall(ConsoleExec, "gxRestart")))
		local at = GetTime() + 20
		r:WaitFor("Restarting graphics (hands off)", { handsOff = true,
			check = function() return counts.gx > gx or GetTime() > at end })
		return counts.gx > gx
	end
	-- What could change the light or color of the whole picture.
	local WHOLE = { shadowTextureSize = true, skyCloudLod = true, volumeFog = true, reflectionMode = true,
		particleMTDensity = true, ffxGlow = true, ResampleAlwaysSharpen = true }
	-- Every one to its low or high end, a shot, gxRestart, a shot.
	local function Pair(r, list, high)
		Still(r)
		local word = high and "high" or "low"
		for _, setting in ipairs(list) do
			local low, top = Ends(setting)
			Write(r, setting, high and top or low)
		end
		ns.ApplyGraphicsPlus()
		r:Sleep(3) -- (far land streaming in)
		local before = ReadAll(list)
		r:Log("all " .. word .. " read back: " .. before)
		r:Shot("all " .. word .. ", no restart")
		local gx = counts.gx
		r:Keep("gfxRestarted", true)
		r:Log("gxRestart: " .. tostring(pcall(ConsoleExec, "gxRestart")))
		local at = GetTime() + 20
		local woke = r:WaitFor("Restarting graphics (hands off)", { handsOff = true,
			check = function() return counts.gx > gx and "GX_RESTARTED" or GetTime() > at and "no GX_RESTARTED in 20 s" end })
		r:Log("after gxRestart: " .. tostring(woke))
		r:Sleep(3)
		local after = ReadAll(list)
		r:Verdict(after == before, "the settings read back the same after the restart" ..
			(after == before and "" or (": " .. after)))
		r:Shot("all " .. word .. ", after gxRestart")
	end

	ns.TestKit.Define({
		name = "gfxlive",
		key = "gfxLiveTest",
		title = "Graphics Boost: live or after a restart",
		about = "each Graphics Boost setting written low/high with a shot, no restart; then gxRestart pairs",
		needs = "Out of fights, outdoors: grass, water, far land and buildings in view; stand still, camera still (~5 min)",
		settings = { "visualEffects", "graphicsPlus" },
		cvars = { "gxApi", "gxMaxFrameLatency" },
		context = function()
			return ("Atmosphere %s, Graphics+ %s; %s"):format(tostring(ns.ApplyGraphicsPlus ~= nil),
				tostring(ns.Setting and ns.Setting("graphicsPlus")), ReadAll(Tested()))
		end,
		putBack = function(extra)
			if ns.ApplyGraphicsPlus then ns.ApplyGraphicsPlus() end
			local said = "Graphics+ applied with your settings"
			if extra.gfxRestarted and ConsoleExec then
				pcall(ConsoleExec, "gxRestart")
				said = said .. ", graphics restarted"
			end
			if watcher then watcher:UnregisterAllEvents() end
			return said
		end,
		steps = {
			{ key = "setup", title = "Graphics+ on, events counted", run = function(r)
				r:Require(ns.ApplyGraphicsPlus ~= nil and ns.GRAPHICS_PLUS ~= nil, "Graphics+ loaded (Load Atmosphere ticked)")
				r:Require(not InCombatLockdown(), "out of a fight")
				for _, setting in ipairs(ns.GRAPHICS_PLUS) do
					if SKIP_GROUP[setting.group] then
						r:Log(("left out: %s (%s): %s"):format(setting.cvar, setting.group, SKIP_GROUP[setting.group]))
					elseif GetCVar(setting.cvar) == nil then
						r:Log("left out: " .. setting.cvar .. " (not on this client)")
					end
					-- (Every key the run writes, undo saved first.)
					r:Set(setting.key, ns.db[setting.key])
					r:Set(setting.key .. "On", ns.db[setting.key .. "On"])
				end
				r:Set("visualEffects", true)
				r:Set("graphicsPlus", true)
				r:Require(ns.Setting("graphicsPlus") and true or false, "Graphics+'s switch reads on (ns.Setting)")
				counts.gx, counts.cvar = 0, 0
				watcher = watcher or CreateFrame("Frame")
				watcher:UnregisterAllEvents()
				r:Probe("register GX_RESTARTED", watcher.RegisterEvent, watcher, "GX_RESTARTED")
				watcher:RegisterEvent("CVAR_UPDATE")
				watcher:SetScript("OnEvent", function(_, event)
					if event == "GX_RESTARTED" then counts.gx = counts.gx + 1 else counts.cvar = counts.cvar + 1 end
				end)
				Still(r)
				r:Shot("as you had it")
				-- (Nothing changed: how much two shots differ by themselves, grass
				-- and water moving. q9519 had none, so small diffs read nothing.)
				r:Shot("as you had it, again (noise floor)")
			end },
			{ key = "live", title = "each setting low, then high, no restart", seconds = 240,
				proven = "qcde3 2026-12-11: all read back at once, no GX_RESTARTED; grass density and view distance show live", handsOff = true,
				say = "Writing each graphics setting low, then high (hands off, camera still)", run = function(r)
				local list = Tested()
				for i, setting in ipairs(list) do
					local low, high = Ends(setting)
					local gx = counts.gx
					local own = tonumber(GetCVar(setting.cvar))
					local reads = {}
					if not NO_SHOT[setting.cvar] then Still(r) end
					for _, value in ipairs({ low, high }) do
						Write(r, setting, value)
						ns.ApplyGraphicsPlus()
						r:Sleep(setting.cvar == "horizonStart" and 3 or 1)
						reads[#reads + 1] = tostring(GetCVar(setting.cvar))
						if not NO_SHOT[setting.cvar] then
							r:Shot(("%d %s=%s"):format(i, setting.cvar, tostring(value)))
						end
					end
					r:Verdict(reads[1] ~= reads[2], ("%s written live: low %s read %s, high %s read %s%s"):format(setting.cvar,
						tostring(low), reads[1], tostring(high), reads[2],
						NO_SHOT[setting.cvar] and (" (no shot: " .. NO_SHOT[setting.cvar] .. ")") or ""))
					r:Log(("  %s: graphics restarted by the game meanwhile: %s"):format(setting.cvar, tostring(counts.gx > gx)))
					-- (Back to as it stood, so the next one's shots differ by it alone
					-- and far land isn't cut off for the rest by horizonStart's low end.)
					Write(r, setting, own)
					ns.ApplyGraphicsPlus()
				end
				r:Log(("CVAR_UPDATE events: %d, GX_RESTARTED: %d"):format(counts.cvar, counts.gx))
			end },
			{ key = "restart", title = "gxRestart pairs: all high, all low", seconds = 90,
				proven = "qcde3 2026-12-11: values kept, the event once each; the light shift is the restart's own, step 4", handsOff = true,
				say = "A shot, graphics restart, a shot: twice (hands off; the screen goes black)", run = function(r)
				local list = Tested()
				Pair(r, list, true)
				Pair(r, list, false)
				r:Log(("GX_RESTARTED events in the run: %d (2 expected)"):format(counts.gx))
				r:Verdict(counts.gx == 2, "each gxRestart fired GX_RESTARTED once")
			end },
			{ key = "control", title = "is it the setting or the restart itself", seconds = 240,
				proven = "q7443 2026-12-11: the restart itself brightens the picture ~18%, fading, yours untouched too", handsOff = true,
				say = "Shots around graphics restarts (hands off, camera still; the screen goes black 10 times)", run = function(r)
				local list, came, asked = Tested(), 0, 0
				local function Again(label, late)
					asked = asked + 1
					if Restart(r) then came = came + 1 end
					r:Sleep(3)
					StillShot(r, label .. ", restarted 3 s ago")
					if late then
						r:Sleep(7)
						StillShot(r, label .. ", restarted 12 s ago")
					end
				end
				local own = {}
				for _, setting in ipairs(list) do own[setting] = tonumber(GetCVar(setting.cvar)) end
				for pass = 1, 2 do
					StillShot(r, "yours " .. pass .. ", before")
					Again("yours " .. pass, true)
				end
				for _, setting in ipairs(list) do Write(r, setting, (Ends(setting))) end
				ns.ApplyGraphicsPlus()
				r:Sleep(3)
				StillShot(r, "all low, written 3 s ago")
				r:Sleep(9)
				StillShot(r, "all low, written 12 s ago")
				Again("all low", true)
				for _, setting in ipairs(list) do Write(r, setting, own[setting]) end
				ns.ApplyGraphicsPlus()
				for _, setting in ipairs(list) do
					if WHOLE[setting.cvar] then
						local low = Ends(setting)
						r:Log(("%s: yours %s, low %s"):format(setting.cvar, tostring(own[setting]), tostring(low)))
						Write(r, setting, low)
						ns.ApplyGraphicsPlus()
						r:Sleep(1)
						StillShot(r, setting.cvar .. " low, no restart")
						Again(setting.cvar .. " low")
						Write(r, setting, own[setting])
						ns.ApplyGraphicsPlus()
					end
				end
				r:Verdict(came == asked, ("GX_RESTARTED came for %d of %d restarts"):format(came, asked))
			end },
		},
	})
end
