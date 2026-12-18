-- /cine debug procdocsupport (dev copy only): ProcDoc's proc alerts under our
-- "ProcDoc proc alerts" row (Support/ProcDoc.lua). Its alert pieces are frames
-- of no name, so the first step is that our scan found one; the second is the
-- game's aura container (the in-fight copies): is it ours to fade in a fight?
-- One real action: a pull (step 3, optional).
--   1 found    an alert piece is on screen and our scanner holds it
--   2 container ProcDocAuraContainer is held by the row, out of a fight
--   3 fight    the same in a fight: protected? does SetAlpha take? Logged.
-- Into CinematicDB.procDocSupportTestLog. Tools/addon-kit/addons/ProcDoc.md.
local _, ns = ...

local ADDON = "ProcDoc"
local Steps = ns.TestSteps

local function Container() return rawget(_G, "ProcDocAuraContainer") end

-- An alert piece or cap picture: unnamed child of UIParent with its fields.
local function FindPiece()
	for _, child in ipairs({ UIParent:GetChildren() }) do
		if ns.Reachable(child) and not child:GetName() and type(rawget(child, "alert")) == "table"
			and type(rawget(child, "bounds")) == "table" and type(rawget(child, "timerFrame")) == "table" then
			return child
		end
	end
end

local ticker

-- Ready: out of its wizard, and a preview of its alerts up (its /procdoc test
-- runs 30 s, so it's started again every 25 s while the test is on).
ns.TestKit.DefineAddonReady(ADDON, {
	about = "its wizard out of the way and a preview of its proc alerts up",
	ready = function()
		if not rawget(_G, "ProcDocAlertFrame") then return false, "ProcDoc isn't loaded" end
		local wizard = rawget(_G, "ProcDocSetupFrame")
		if wizard and wizard:IsShown() then return false, "its setup wizard is open" end
		local piece = FindPiece()
		if not piece then return false, "no alert is up (no proc ticked for this class?)" end
		return ns.Flag(piece:IsShown()), "its preview alert is hidden"
	end,
	make = function(r)
		local db = rawget(_G, "ProcDocDB")
		if type(db) == "table" then
			if db.wizardSeen ~= true or db.wizardStep ~= nil then
				r:Keep("pdWizardSeen", db.wizardSeen == nil and "nil" or db.wizardSeen)
				r:Keep("pdWizardStep", db.wizardStep == nil and "nil" or db.wizardStep)
				db.wizardSeen, db.wizardStep = true, nil
			end
		end
		local wizard = rawget(_G, "ProcDocSetupFrame")
		if wizard and wizard:IsShown() then wizard:Hide() end
		local run = SlashCmdList and SlashCmdList.PROCDOC
		if run and not InCombatLockdown() then
			run("test")
			r:Keep("pdPreview", true)
			if not ticker then ticker = C_Timer.NewTicker(25, function() run("test") end) end
		end
		r:Sleep(1)
	end,
	putBack = function(extra)
		if ticker then ticker:Cancel() ticker = nil end
		local run = SlashCmdList and SlashCmdList.PROCDOC
		if extra.pdPreview and run then run("hide") end
		local db = rawget(_G, "ProcDocDB")
		if type(db) == "table" and extra.pdWizardSeen ~= nil then
			db.wizardSeen = extra.pdWizardSeen ~= "nil" and extra.pdWizardSeen or nil
			db.wizardStep = extra.pdWizardStep ~= "nil" and extra.pdWizardStep or nil
		end
	end,
	guide = { "Type /procdoc, open the Procs tab and tick at least one proc for your class" },
})

local function Missing(r)
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if not IsLoaded(ADDON) then r:Skip("ProcDoc isn't loaded") return true end
end

-- ProcDoc's logout setup (its cdmFrame, PLAYER_LOGOUT -> CDM.Setup: puts ticked
-- buffs into Blizzard's Tracked Buffs and un-hides rows, through the Cooldown
-- Manager's own data and Edit Mode calls). Three Cooldown Viewer errors tainted
-- by 'ProcDoc' fired at exactly its PLAYER_LOGOUT in run qd7a5 (08:29:05.28, a
-- reload 19 s after a pull). Its script, called by hand: the same code without
-- logging out, so each state can be tried. Logs what it raised and its own
-- last-error global; the kit's step end line counts Blizzard's errors.
local function LogoutSetup(r, label)
	local frame = rawget(_G, "ProcDocCooldownManagerFrame")
	local fn = frame and frame:GetScript("OnEvent")
	if not fn then r:Fail("ProcDoc's event script isn't there") return end
	local before = rawget(_G, "ProcDoc_LastError")
	local ok, err = pcall(fn, frame, "PLAYER_LOGOUT")
	r:Log(("%s: its logout setup, in a fight %s: pcall %s %s; ProcDoc_LastError before %s, after %s"):format(label,
		tostring(InCombatLockdown()), tostring(ok), ok and "" or tostring(err), tostring(before),
		tostring(rawget(_G, "ProcDoc_LastError"))))
	r:Sleep(1) -- (a viewer's refresh may come a moment after)
end

ns.TestKit.Define({
	name = "procdocsupport",
	key = "procDocSupportTest",
	title = "ProcDoc support",
	about = "ProcDoc's alert pieces (no names) found by our scan, and its aura container held by the row, out of a fight and in one",
	needs = "A mob to pull (step 3, optional)",
	gamepad = false,
	cineMode = true,
	context = function()
		local piece = FindPiece()
		return ("ProcDoc up: %s, a piece: %s, container: %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(piece ~= nil), tostring(Container() ~= nil))
	end,
	putBack = function()
		if ticker then ticker:Cancel() ticker = nil end
	end,
	steps = {
		{ key = "found", title = "an alert piece found by our scan", run = function(r)
			if Missing(r) then return end
			r:AddonReady(ADDON)
			local piece = FindPiece()
			if not piece then r:Fail("no alert piece on screen: nothing to look for") return end
			r:Sleep(6) -- (a scan round)
			r:Log(("piece alpha %.2f, our scan holds it: %s"):format(piece:GetAlpha(), tostring(ns.IsFaded(piece))))
			r:Verdict(ns.IsFaded(piece), "our scan holds ProcDoc's alert piece")
			r:Shot("ProcDoc alert preview")
		end },
		{ key = "traceon", title = "ProcDoc's trace on (its /procdoc trace)", run = function(r)
			if Missing(r) then return end
			local db = rawget(_G, "ProcDocDB")
			local run = SlashCmdList and SlashCmdList.PROCDOC
			if type(db) ~= "table" or not run then return r:Skip("no ProcDocDB or slash command") end
			if type(db.globalVars) == "table" and db.globalVars.trace then
				return r:Log("its trace was already on")
			end
			run("trace") -- (a toggle: on, a fresh log, saved at the reload)
			r:Log(("trace on: %s"):format(tostring(type(db.globalVars) == "table" and db.globalVars.trace)))
		end },
		{ key = "container", title = "its aura container held by the row", run = function(r)
			if Missing(r) then return end
			local c = Container()
			if not c then return r:Skip("no aura container made yet (it is made with the first buff proc copy)") end
			r:Log(("container alpha %.2f, held: %s, protected: %s"):format(c:GetAlpha(), tostring(ns.IsFaded(c)),
				tostring(ns.Flag(c:IsProtected()))))
			r:Verdict(ns.IsFaded(c), "our row holds ProcDocAuraContainer")
		end },
		{ key = "logoutout", title = "its logout setup, out of a fight", run = function(r)
			if Missing(r) then return end
			if InCombatLockdown() then return r:Skip("in a fight already") end
			LogoutSetup(r, "out of a fight")
		end },
		{ key = "fight", title = "the container in a fight", run = function(r)
			if Missing(r) then return end
			local c = Container()
			if not c then return r:Skip("no aura container made yet") end
			-- (Steps.Need "fight" reads InCombatLockdown(): the lock itself. The
			-- PLAYER_REGEN_DISABLED event fires a moment before it, and qd7a5
			-- measured at "in a fight false".)
			if not Steps.Need(r, "fight", { ask = "Pull a mob (attack anything). It goes on by itself.", handsOff = true }) then
				r:Fail("never in a fight: nothing measured")
				return
			end
			for _, label in ipairs({ "at the lock", "3 s in" }) do
				if label ~= "at the lock" then
					r:Sleep(3)
					if not InCombatLockdown() then r:Skip("the fight ended before " .. label) return end
				end
				local alpha = c:GetAlpha()
				local ok, err = pcall(c.SetAlpha, c, alpha)
				r:Log(("%s, in a fight %s: alpha %.2f, protected %s, SetAlpha %s %s, held %s, our row's mouse %s"):format(
					label, tostring(InCombatLockdown()), alpha, tostring(ns.Flag(c:IsProtected())), tostring(ok),
					ok and "" or tostring(err), tostring(ns.IsFaded(c)), tostring(c:IsMouseEnabled())))
				r:Verdict(ok and InCombatLockdown(), "SetAlpha on ProcDocAuraContainer works " .. label .. " (locked down)")
				LogoutSetup(r, label)
			end
		end },
		{ key = "logoutafter", title = "its logout setup, 18 s after the fight", run = function(r)
			if Missing(r) then return end
			Steps.Need(r, "outOfFight", { ask = "Leave the fight (kill it or run off). It goes on by itself.", handsOff = true })
			r:Sleep(18) -- (qd7a5's logout came 19 s after the pull, out of the fight)
			LogoutSetup(r, "18 s after the fight")
		end },
		{ key = "logout", title = "a real logout, as in qd7a5", run = function(r)
			if Missing(r) then return end
			r:WaitFor("Reload now (the real PLAYER_LOGOUT, out of the fight). Errors it raises are in the log.",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "tracelines", title = "what ProcDoc's setup did at that logout", run = function(r)
			if Missing(r) then return end
			local db = rawget(_G, "ProcDocDB")
			local log = type(db) == "table" and db.trace
			if type(log) ~= "table" then return r:Skip("no trace log saved") end
			local shown = 0
			for i = 1, #log do
				local line = tostring(log[i])
				if line:find("setup", 1, true) or line:find("Cooldown Manager", 1, true) then
					shown = shown + 1
					if shown <= 25 then r:Log("trace: " .. line) end
				end
			end
			r:Log(("trace: %d line(s) in all, %d about setup or the Cooldown Manager"):format(#log, shown))
			local run = SlashCmdList and SlashCmdList.PROCDOC
			if type(db.globalVars) == "table" and db.globalVars.trace and run then run("trace") end -- (off again)
			r:Log(("its trace now: %s"):format(tostring(type(db.globalVars) == "table" and db.globalVars.trace)))
		end },
	},
})
