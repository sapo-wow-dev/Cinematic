-- A plate setting the Nameplates rows wrote, given back at logout while a set
-- of ours holds it (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/givebackhold.lua < /dev/null
-- 2026-12-01: a Druid's logout (ns.GiveBackOwnCVars) wrote its own enemy
-- plates value (0) past CineMode's "All plates on" hold; the hold's change
-- check took it for the player's change ("changed to 0 outside the addon"),
-- forgot the value it kept, and the next hold saved the 0 as yours: from then
-- on every CineMode off switched enemy plates off, on every character. Now
-- the give-back puts yours in the hold's saved value. Runs the kit's own
-- check (Dev/CVarTraceTest.lua, ns.CVarTraceGiveBackCheck) and the chain
-- through a logout and the next login. Says PASS or FAIL per check.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local CVAR = "nameplateShowEnemies"
local cvars = { [CVAR] = "1", nameplateShowAll = "1", Sound_MusicVolume = "1", Sound_EnableMusic = "1" }

local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_CVar = {
		SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) end end,
		GetCVar = function(name) return cvars[name] end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
	InCombatLockdown = function() return false end
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	debugstack = function() return "Interface/AddOns/CinematicDev/Effects.lua:1: in function 'GiveBackOwnCVars'" end
	-- luacheck: pop
end

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
ns.db.cvarsLeftAlone = ns.db.cvarsLeftAlone or {}

-- 1: the kit's check, no hold of ours on it (the stand-in alone), then under a
-- real hold (as CineMode's "All plates on").
local ok, detail = ns.CVarTraceGiveBackCheck()
Check("1a kit check, the stand-in hold alone", ok == true, detail)
Check("1a nothing left changed", cvars[CVAR] == "1" and ns.db.savedCVars[CVAR] == nil and not ns.IsCVarHeld(CVAR),
	("%s saved %s held %s"):format(cvars[CVAR], tostring(ns.db.savedCVars[CVAR]), tostring(ns.IsCVarHeld(CVAR))))
local hold = { playerWins = true, values = { [CVAR] = "1" } }
ns.CVarSet("All plates on (stand-in)", "offline", hold)
cvars[CVAR] = "0" -- (yours: off)
ns.ApplyCVarSet(hold, true)
ok, detail = ns.CVarTraceGiveBackCheck()
Check("1b kit check under a real hold (yours 0, held at 1)", ok == true, detail)
Check("1b the real hold as it was", cvars[CVAR] == "1" and ns.db.savedCVars[CVAR] == "0" and ns.IsCVarHeld(CVAR),
	("%s saved %s held %s"):format(cvars[CVAR], tostring(ns.db.savedCVars[CVAR]), tostring(ns.IsCVarHeld(CVAR))))
ns.ApplyCVarSet(hold, false)
Check("1b let go: yours back", cvars[CVAR] == "0" and ns.db.savedCVars[CVAR] == nil, cvars[CVAR])

-- 2: the chain. Yours on (1). The rows wrote theirs (1) over a before of 0
-- (a character's own, from before the rows), then CineMode held it. Logout:
-- the give-back. The hold must stay, nothing logged as an outside change, and
-- yours (the before) is what letting go puts back.
cvars[CVAR] = "1"
local keep = ns.chardb or ns.db
keep.cvarsBefore, keep.cvarsOurs = { [CVAR] = "0" }, { [CVAR] = "1" }
ns.ApplyCVarSet(hold, true) -- (yours saved: 1, the rows' value)
local logWas = #(ns.db.log or {})
ns.GiveBackOwnCVars()
local outside = false
for i = logWas + 1, #(ns.db.log or {}) do
	if tostring(ns.db.log[i]):find("outside the addon", 1, true) then outside = true end
end
Check("2 the give-back under the hold: still held", ns.IsCVarHeld(CVAR))
Check("2 no outside change logged", not outside)
Check("2 the held value as it was", cvars[CVAR] == "1", cvars[CVAR])
Check("2 yours (the before) in the hold's saved value", ns.db.savedCVars[CVAR] == "0", tostring(ns.db.savedCVars[CVAR]))
Check("2 the rows' value still kept for the next login", keep.cvarsOurs[CVAR] == "1", tostring(keep.cvarsOurs[CVAR]))
ns.ApplyCVarSet(hold, false)
Check("2 let go: the before back", cvars[CVAR] == "0" and ns.db.savedCVars[CVAR] == nil, cvars[CVAR])

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
