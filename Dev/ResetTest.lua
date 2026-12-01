-- /cine debug resettest: one run checking what a reset puts back (a
-- player's report 2026-11-17: removing the addon left Edit Mode layouts
-- and plate settings behind), across one reload. Without wiping your
-- settings: it runs the reset's own steps, not the reset.
--
-- A kit test (Dev/TestKit.lua). /cine debug resettest runs steps 1-4,
-- /cine debug resettest logout steps 5-7 (the other steps SKIP), step
-- numbers just those:
--   1 plate:   a plate setting set off as yours, the Nameplates row's write
--              (ns.EnablePlateRow) turns it on and keeps "off" as yours, and
--              ns.PutBackOwnCVars puts "off" back; then as it was.
--   2 layouts: ns.ResetLayouts deletes every one of ours and keeps all of
--              yours, then the profile's own layout (if it has one of ours)
--              is made again as on picking it (ns.ApplyProfileLayout).
--   3 reload:  your click on Reload.
--   4 login:   no layout of ours made just for logging in, only the profile's.
-- logout: the rows' plate settings going back at logout and on again at
-- login (2026-11-17), across one reload, nothing deleted:
--   5 now:     a plate setting set off as yours, the row's write turns it on;
--   6 reload:  your click on Reload; as the addon loads after it (before
--              login) it reads: yours (off) back, ours still noted;
--   7 login:   that load-time read judged; ours (on) written again; then as
--              it was.
-- A verdict per check, into CinematicDB.resetTestLog. Dev copy only.
local _, ns = ...

local RESUME = 6 -- seconds after the login before steps 4 and 7

-- Which steps this run's words want: "reset" (1-4), "logout" (5-7) or
-- "steps" (step numbers: each as asked). Kept in the undo, so it lives
-- through the reload.
local function Mode()
	local undo = CinematicDB.resetTestUndo
	return undo and undo.extra and undo.extra.mode or "steps"
end
local function Wanted(r, mode)
	local now = Mode()
	if now ~= "steps" and now ~= mode then
		r:Skip(("not this run's part (%s): /cine debug resettest%s runs it"):format(now,
			mode == "logout" and " logout" or ""))
		return false
	end
	return true
end
local function NoEditMode(r)
	if not (C_EditMode and C_EditMode.GetLayouts) then r:Skip("no Edit Mode on this client") return true end
	if InCombatLockdown() then r:Skip("in a fight") return true end
end

-- Ours in Edit Mode now, by name, and the player's own (not ours).
local function Layouts()
	local ours, yours = {}, {}
	for name in pairs(ns.EDIT_MODE_LAYOUTS) do
		if ns.LayoutState(name) then ours[#ours + 1] = name end
	end
	for _, layout in ipairs(C_EditMode.GetLayouts().layouts) do
		local name = layout.layoutName
		if not ns.EDIT_MODE_LAYOUTS[ns.LAYOUT_RENAMED[name] or name] then yours[#yours + 1] = name end
	end
	table.sort(ours)
	table.sort(yours)
	return ours, yours
end

-- The profile's layout if it's one of ours, else nil.
local function ProfileOurs()
	local want = ns.db.editModeLayout or ""
	want = ns.LAYOUT_RENAMED[want] or want
	return ns.EDIT_MODE_LAYOUTS[want] and want or nil
end

local function State(r, label)
	local ours, yours = Layouts()
	r:Log(("%s: active %s; ours [%s]; yours [%s]; profile %s, its layout %q"):format(label,
		tostring(ns.ActiveLayoutName()), table.concat(ours, ", "), table.concat(yours, ", "),
		tostring(ns.ActiveProfile and ns.ActiveProfile()), tostring(ns.db.editModeLayout)))
	return ours, yours
end

local function PlateStep(r)
	if not Wanted(r, "reset") or NoEditMode(r) then return end
	local cvar, kind
	for _, try in ipairs({ { "nameplateShowFriendlyNPCs", "FriendlyNPCs" }, { "nameplateShowEnemyMinus", "EnemyMinor" } }) do
		if GetCVar(try[1]) ~= nil then cvar, kind = try[1], try[2] break end
	end
	if not cvar then return r:Fail("1 plate: no plate setting to try on this client") end
	local keep = ns.chardb or ns.db
	local was, wasBefore, wasHeld = GetCVar(cvar), ns.db.cvarsBefore, ns.IsCVarHeld(cvar)
	local wasOurs, wasChars = keep.cvarsOurs, ns.db.cvarsOursChars
	local n = 0
	for _ in pairs(wasBefore or {}) do n = n + 1 end
	r:Log(("%s is %s, held %s, cvarsBefore had %d"):format(cvar, tostring(was), tostring(wasHeld), n))
	ns.db.cvarsBefore = nil
	SetCVar(cvar, "0")
	ns.EnablePlateRow(kind)
	local on, saved = GetCVar(cvar), ns.db.cvarsBefore and ns.db.cvarsBefore[cvar]
	r:Verdict(on == "1" or wasHeld, ("1a row writes it on: %s now %s (held %s)"):format(cvar, tostring(on), tostring(wasHeld)))
	r:Verdict(saved == "0", ("1b yours kept first: cvarsBefore %s = %s"):format(cvar, tostring(saved)))
	ns.PutBackOwnCVars()
	local back = GetCVar(cvar)
	r:Verdict(back == "0" and ns.db.cvarsBefore == nil,
		("1c reset puts yours back: %s now %s, cvarsBefore %s"):format(cvar, tostring(back), tostring(ns.db.cvarsBefore)))
	SetCVar(cvar, was)
	ns.db.cvarsBefore, keep.cvarsOurs, ns.db.cvarsOursChars = wasBefore, wasOurs, wasChars
	r:Log(("%s back to %s"):format(cvar, tostring(GetCVar(cvar))))
end

local function LayoutStep(r)
	if not Wanted(r, "reset") or NoEditMode(r) then return end
	local manager = _G.EditModeManagerFrame
	if manager and manager:IsShown() then return r:Skip("Edit Mode is open: close it and run step 2 again") end
	local _, yoursBefore = State(r, "before")
	local ok = ns.ResetLayouts()
	local ours, yours = State(r, "after reset")
	r:Verdict(ok and #ours == 0, ("2a reset deletes ours: returned %s, ours left [%s]"):format(tostring(ok),
		table.concat(ours, ", ")))
	r:Verdict(table.concat(yours, "|") == table.concat(yoursBefore, "|"),
		("2b yours all kept: before [%s] after [%s]"):format(table.concat(yoursBefore, ", "), table.concat(yours, ", ")))
	local active = ns.ActiveLayoutName()
	r:Verdict(active ~= nil and not ns.EDIT_MODE_LAYOUTS[active], "2c on a layout not ours: " .. tostring(active))
	local want = ProfileOurs()
	ns.ApplyProfileLayout()
	ours = State(r, "profile's applied")
	if want then
		r:Verdict(#ours == 1 and ours[1] == want and ns.ActiveLayoutName() == want,
			("2d profile's made on picking: want %s, ours [%s], active %s"):format(want, table.concat(ours, ", "),
			tostring(ns.ActiveLayoutName())))
	else
		r:Verdict(#ours == 0, ("2d none made (profile uses yours): ours [%s]"):format(table.concat(ours, ", ")))
	end
end

local function Reload(r, mode, text)
	if not Wanted(r, mode) then return end
	r:WaitFor(text, { check = function() return false end, buttons = { { kind = "reload" } } })
end

local function LoginStep(r)
	if not Wanted(r, "reset") or NoEditMode(r) then return end
	r:Prompt("Logging in, hands off: the check runs in a moment.", nil, RESUME, nil, true)
	r:Sleep(RESUME)
	local want = ProfileOurs()
	local ours = State(r, "after login")
	if want then
		r:Verdict(#ours == 1 and ours[1] == want, ("3 login made no others: want %s, ours [%s]"):format(want,
			table.concat(ours, ", ")))
	else
		r:Verdict(#ours == 0, ("3 login made none: ours [%s]"):format(table.concat(ours, ", ")))
	end
end

local CVAR, KIND = "nameplateShowFriendlyNPCs", "FriendlyNPCs"

local function LogoutStart(r)
	if not Wanted(r, "logout") then return end
	if InCombatLockdown() then return r:Skip("in a fight") end
	local keep = ns.chardb or ns.db
	local was = GetCVar(CVAR)
	if was == nil then return r:Fail("L1 now: " .. CVAR .. " not on this client") end
	CinematicDB.resetTest = { stage = "L2", was = was, before = ns.db.cvarsBefore and ns.db.cvarsBefore[CVAR],
		ours = keep.cvarsOurs and keep.cvarsOurs[CVAR] }
	r:Keep("logout", true)
	if ns.db.cvarsBefore then ns.db.cvarsBefore[CVAR] = nil end
	if keep.cvarsOurs then keep.cvarsOurs[CVAR] = nil end
	SetCVar(CVAR, "0")
	ns.EnablePlateRow(KIND)
	local held = ns.IsCVarHeld(CVAR)
	local before, ours = ns.db.cvarsBefore or {}, keep.cvarsOurs or {}
	r:Verdict((GetCVar(CVAR) == "1" or held) and before[CVAR] == "0" and ours[CVAR] == "1",
		("L1 row writes on, off kept as yours: %s now %s (held %s, saved %s), before %s, ours %s; enabled %s, plates page %s")
		:format(CVAR, tostring(GetCVar(CVAR)), tostring(held), tostring(ns.db.savedCVars[CVAR]),
		tostring(before[CVAR]), tostring(ours[CVAR]), tostring(ns.db.enabled), tostring(ns.db.handlePlates)))
end

-- As the addon loads after the reload (before PLAYER_LOGIN writes ours
-- again): what it reads kept for step 7 to judge.
local function LogoutLoaded()
	local char = CinematicCharDB or {}
	local now = GetCVar(CVAR)
	CinematicDB.resetTest.loaded = { ok = now == "0" and char.cvarsOurs and char.cvarsOurs[CVAR] == "1" or false,
		detail = ("%s at load %s, ours noted %s, before %s"):format(CVAR, tostring(now),
		tostring(char.cvarsOurs and char.cvarsOurs[CVAR]),
		tostring(CinematicDB.cvarsBefore and CinematicDB.cvarsBefore[CVAR])) }
	CinematicDB.resetTest.stage = "L3"
end

-- Your plate setting and the noted values as they were before step 5.
local function LogoutPutBack(saved)
	local keep = ns.chardb or ns.db
	if ns.db.cvarsBefore then ns.db.cvarsBefore[CVAR] = saved.before end
	if keep.cvarsOurs then keep.cvarsOurs[CVAR] = saved.ours end
	if ns.IsCVarHeld(CVAR) then ns.db.savedCVars[CVAR] = saved.was else SetCVar(CVAR, saved.was) end
end

local function LogoutLogin(r)
	if not Wanted(r, "logout") then return end
	local saved = CinematicDB.resetTest
	if type(saved) ~= "table" or not saved.stage then return r:Skip("step 5 didn't run before the reload") end
	r:Prompt("Logging in, hands off: the check runs in a moment.", nil, RESUME, nil, true)
	r:Sleep(RESUME)
	local loaded = saved.loaded
	if loaded then
		r:Verdict(loaded.ok, "L2 logout put yours back: " .. tostring(loaded.detail))
	else
		r:Fail("L2: nothing read as the addon loaded (no reload since step 5?)")
	end
	CinematicDB.resetTest = nil
	local now, held = GetCVar(CVAR), ns.IsCVarHeld(CVAR)
	r:Verdict(now == "1" or (held and ns.db.savedCVars[CVAR] == "1"),
		("L3 login wrote ours again: %s now %s (held %s, saved %s)"):format(CVAR, tostring(now), tostring(held),
		tostring(ns.db.savedCVars[CVAR])))
	LogoutPutBack(saved)
	r:Log(("%s back to %s"):format(CVAR, tostring(saved.was)))
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, addon)
	if addon ~= "CinematicDev" and addon ~= "Cinematic" then return end
	self:UnregisterAllEvents()
	local saved = CinematicDB and CinematicDB.resetTest
	if type(saved) == "table" and saved.stage == "L2" then ns.Guard(LogoutLoaded) end
end)

ns.TestKit.Define({
	name = "resettest",
	key = "resetTest",
	title = "Reset test",
	about = "what a reset puts back: plate settings and layouts (logout: plate settings at logout and login)",
	needs = "Out of a fight, Edit Mode closed",
	cvars = { CVAR },
	files = { "Profiles/Layouts.lua", "Effects.lua" },
	setup = function(r)
		-- (The words pick the part; kept through the reload, a fresh run only.)
		local words = r.arg or ""
		r:Keep("mode", words:find("logout") and "logout" or words:find("%d") and "steps" or "reset")
		r:Log("part: " .. Mode())
	end,
	putBack = function(extra)
		local saved = CinematicDB.resetTest
		CinematicDB.resetTest = nil
		if extra.logout and type(saved) == "table" and saved.stage then
			LogoutPutBack(saved)
			return CVAR .. " and its noted values put back"
		end
		return "nothing of its own"
	end,
	steps = {
		{ key = "plate", title = "1 a plate setting through the row and the reset", handsOff = true, run = PlateStep },
		{ key = "layouts", title = "2 the reset's layouts", handsOff = true, run = LayoutStep },
		{ key = "reload", title = "3 reload", run = function(r)
			Reload(r, "reset", "Click Reload: step 4 checks the layouts after the login.")
		end },
		{ key = "login", title = "4 the layouts after the login", seconds = RESUME, handsOff = true, run = LoginStep },
		{ key = "now", title = "L1 a plate setting through the row", handsOff = true, run = LogoutStart },
		{ key = "logoutreload", title = "L2 reload", run = function(r)
			Reload(r, "logout", "Click Reload: the plate setting is read as the addon loads, then at login.")
		end },
		{ key = "logoutlogin", title = "L3 the plate setting after the login", seconds = RESUME, handsOff = true,
			run = LogoutLogin },
	},
})
