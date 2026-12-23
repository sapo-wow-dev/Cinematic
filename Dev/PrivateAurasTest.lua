-- /cine debug privateauras: whose are the Blizzard_PrivateAurasUI errors
-- ("containerSettings" / "debuffs" a nil value, Blizzard_PrivateAurasUI.lua 408,
-- 617, 636, 667, no Cinematic line in the stack; known error
-- privateaurasui-container-not-initialized, open)? They came on every /reload
-- inside a party from 2026-12-16 10:19 on. One run, the same 30 s watch after
-- each /reload, in your party, counting the errors (and their first line):
--   1 start    in a group (you wait for one), the state and the addons on logged;
--              you click Reload, nothing changed (the baseline)
--   2 asis     30 s watch: how many errors, which lines
--   3 others   every other addon off (Cinematic alone, ns.SoloAddons "none"); Reload
--   4 alone    30 s watch: Cinematic alone
--   5 parts    the other addons back and Cinematic's parts left out (Visions,
--              Cameras, Style, Atmosphere, QoL: Modules.lua); Reload
--   6 partsoff 30 s watch: Cinematic loaded, its parts not
--   7 back     the parts back on; Reload; the answer: the errors in each state
--   Run 4 (steps 8 to 11): are Frames.lua's raid aura CVar switches (raidFramesDisplayBuffs/Debuffs 1 -> 0 and
--   back in a group, at each fight's start and end) behind them?
--   8 fighton   a fight through (you fight ~10 s, leave it), 20 s watch, errors counted: switching ON (it only
--               happens in a group: the log says how often the sets took hold, alone it is 0)
--   9 hold      the two switch sets held off (a wrapper here, ns.privateAurasHeld counts what it stopped); Reload
--   10 fightoff the same fight through, switching HELD OFF
--   11 unhold   the hold off, the answer: errors on and none held off = ours; both = not ours
-- Settings and the addon list are put back at the end and at the next login
-- if a run is stopped. Counts only; nothing is fixed. Into
-- CinematicDB.privateAurasTestLog (the numbers between reloads in
-- CinematicDB.privateAurasTestData). Dev copy only.
local _, ns = ...

-- Run 4 (steps 8 to 11): are the raid aura CVar switches (Frames.lua's "Raid raidbuffs off" and "Raid
-- raiddebuffs off" sets: raidFramesDisplayBuffs / Debuffs 1 -> 0 and back in a group, at each fight's start and
-- end) behind the errors? While CinematicDB.privateAurasHold is set, ns.ApplyCVarSet ignores those two
-- sets (counted in ns.privateAurasHeld) and the game's own settings stay as they are. Dev copy: the wrapper is
-- here, no release code is touched.
local realApply = ns.ApplyCVarSet
ns.privateAurasHeld = 0
if realApply then
	ns.ApplyCVarSet = function(set, want)
		if CinematicDB and CinematicDB.privateAurasHold and type(set) == "table" and type(set.label) == "string"
			and set.label:find("^Raid raid") then
			ns.privateAurasHeld = ns.privateAurasHeld + 1
			return
		end
		return realApply(set, want)
	end
end

local PARTS = { "loadVisions", "loadCameras", "loadStyle", "loadAtmosphere", "loadQoL" }
local WATCH = 30
local FightPass

local function Data()
	CinematicDB.privateAurasTestData = CinematicDB.privateAurasTestData or {}
	return CinematicDB.privateAurasTestData
end

-- The errors of this session from Blizzard_PrivateAurasUI: how many, kinds, the first line of each kind.
local function Count()
	local total, kinds = 0, {}
	for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
		local message = type(entry.message) == "string" and entry.message or ""
		if message:find("Blizzard_PrivateAurasUI", 1, true) then
			total = total + (entry.count or 1)
			local line = message:match("PrivateAurasUI%.lua:(%d+):") or "?"
			kinds[line] = (kinds[line] or 0) + (entry.count or 1)
		end
	end
	local list = {}
	for line, n in pairs(kinds) do list[#list + 1] = ("line %s x%d"):format(line, n) end
	table.sort(list)
	return total, #list > 0 and table.concat(list, ", ") or "none"
end

local function Watch(r, name)
	local at = GetTime()
	r:Sub(("Watching for %d s. Nothing to do."):format(WATCH))
	r:Sleep(WATCH)
	local total, kinds = Count()
	Data()[name] = { total = total, kinds = kinds, group = GetNumGroupMembers(), instance = select(2, IsInInstance()),
		seconds = math.floor(GetTime() - at) }
	r:Log(("%s: Blizzard_PrivateAurasUI errors this session: %d (%s); group %d, in %s"):format(name, total, kinds,
		GetNumGroupMembers(), tostring(select(2, IsInInstance()))))
	r:Verdict(true, ("%s watched: %d error(s)"):format(name, total))
end

-- (The kit's Reload button is a secure one: it can't be made in a fight, run qcf91 showed a box with no
-- Reload button because the run began mid-fight. So out of a fight first.)
-- How often Frames.lua's two raid aura sets actually took hold (set.holds counts each take): the switching
-- only happens in a group (IsInGroup), so a pass alone can have none, and says so (user, 2026-12-16: the errors
-- came alone in a dungeon, no group needed; run q924f was skipped for asking for one).
local function Takes()
	local n = 0
	for _, set in ipairs(ns.cvarSets or {}) do
		if type(set.label) == "string" and set.label:find("^Raid raid") then n = n + (set.holds or 0) end
	end
	return n
end

-- One fight through: count the session's errors, ask for a fight and its end, wait 20 s, count again.
FightPass = function(r, name)
	local before, takesBefore = Count(), Takes()
	if not ns.TestSteps.Need(r, "fight") then return r:Abort("no fight") end
	r:Sub("Fight about 10 s, then leave it. Watching afterward.")
	if not ns.TestSteps.Need(r, "outOfFight") then return r:Abort("still in a fight") end
	r:Sleep(20)
	local total, kinds = Count()
	local takes = Takes() - takesBefore
	Data()[name] = { total = total, kinds = kinds, delta = total - before, held = ns.privateAurasHeld, group = GetNumGroupMembers(),
		takes = takes }
	r:Log(("%s: Blizzard_PrivateAurasUI errors this session: %d (%s), %d since the fight began; the raid aura sets took hold %d time(s) (IsInGroup %s, group %d); switches held off: %d; raidFramesDisplayBuffs %s"):format(
		name, total, kinds, total - before, takes, tostring(IsInGroup()), GetNumGroupMembers(), ns.privateAurasHeld,
		tostring(GetCVar("raidFramesDisplayBuffs"))))
	r:Verdict(true, ("%s: %d error(s) in the fight pass"):format(name, total - before))
end

local function Reload(r, text)
	if not ns.TestSteps.Need(r, "outOfFight") then return r:Abort("still in a fight: no Reload button can be made") end
	r:WaitFor(text, { check = function() return false end, buttons = { { kind = "reload" } } })
end

-- Run 7 (steps lab1 to lab8, user 2026-12-23: EVERY typed /reload in a party errors, the kit's Reload button
-- doesn't). The kit's Reload is the macro "/reload" (Dev/TestKit.lua:944), the same command, so the difference is
-- the session being LEFT: the kit turns CineMode off and keeps its own state before it asks for the click, a
-- typed reload leaves the player's session as it is. Each arm leaves a session in one state and the next login
-- is watched for the errors (10 s to catch the late ones too). The arms, in this order so a drift shows:
-- CineMode ON, OFF, ON with the raid aura switching held for the next login, ON without Visions and Cameras,
-- ON without Style, Atmosphere and QoL, OFF again, ON again. Reading it (the ledger's plan tree):
--   ON errors, OFF clean, hold clean            -> Frames.lua's raid aura switches
--   ON errors, OFF clean, hold errors, one parts arm clean -> that part (the other arm's parts) is in it
--   ON errors, OFF clean, both parts arms errors -> CineMode itself, bisect it next
--   ON errors, OFF errors too                    -> not the state left: the run's setup is not the cause
--   nothing errors in any arm                    -> not reproduced: a typed reload with CinematicDev off next
local LAB = {
	{ name = "ON", cine = true, off = {} },
	{ name = "OFF", cine = false, off = {} },
	{ name = "ON hold", cine = true, off = {}, hold = true },
	{ name = "ON no Visions/Cameras", cine = true, off = { "loadVisions", "loadCameras" } },
	{ name = "ON no Style/Atmosphere/QoL", cine = true, off = { "loadStyle", "loadAtmosphere", "loadQoL" } },
	{ name = "OFF again", cine = false, off = {} },
	{ name = "ON again", cine = true, off = {} },
}

local function PartyShown()
	local party = rawget(_G, "CompactPartyFrame")
	return party and party:IsShown() and true or false
end

local function LabState()
	local added, removed = 0, 0
	if ns.privateAurasCounts then added, removed = ns.privateAurasCounts() end
	return ("cine %s, party frames shown %s, group %d, raidFramesDisplayBuffs %s Debuffs %s, anchors added %d removed %d, hold %s"):format(
		tostring(ns.IsCineModeOn and ns.IsCineModeOn() or false), tostring(PartyShown()), GetNumGroupMembers(),
		tostring(GetCVar("raidFramesDisplayBuffs")), tostring(GetCVar("raidFramesDisplayDebuffs")), added, removed,
		tostring(CinematicDB.privateAurasHold == true))
end

-- The arm's numbers last session's login gave: the errors, what that session left with.
local function LabMeasure(r, k, slot)
	local d = Data()
	local prev = d[slot] and d[slot][k - 1]
	if not prev then return r:Abort("the earlier arm's numbers are missing (a step was skipped)") end
	r:Sub("Watching this login for 12 s. Nothing to do.")
	r:Sleep(12)
	local total, kinds = Count()
	prev.total, prev.kinds, prev.login = total, kinds, LabState()
	r:Log(("ARM %d %s: left with [%s]; this login: %d error(s) (%s) [%s]"):format(k - 1, prev.name, prev.leave, total, kinds, prev.login))
	r:Verdict(true, ("arm %d %s: %d error(s)"):format(k - 1, prev.name, total))
	return true
end

local function LabAnswer(r)
	local lab = Data().lab or {}
	local function n(i) return lab[i] and lab[i].total or nil end
	for i, arm in ipairs(LAB) do
		r:Log(("ANSWER arm %d %s: %s"):format(i, arm.name, n(i) and ("%d error(s): %s"):format(n(i), lab[i].kinds) or "not run"))
	end
	for i = 1, #LAB do if n(i) == nil then return r:Log("ANSWER: an arm didn't run, no reading") end end
	local onErr = n(1) > 0 or n(7) > 0
	local offClean = n(2) == 0 and n(6) == 0
	if not onErr and offClean and n(3) == 0 and n(4) == 0 and n(5) == 0 then
		r:Log("no arm errored: not reproduced here; next a typed /reload with CinematicDev switched off at the character screen (the game's own console log)")
	elseif onErr and offClean then
		if n(3) == 0 then r:Log("ON errors, OFF clean, hold clean: Frames.lua's raid aura switching is in it")
		elseif n(4) == 0 and n(5) > 0 then r:Log("hold errors; gone without Visions and Cameras: one of those two parts")
		elseif n(5) == 0 and n(4) > 0 then r:Log("hold errors; gone without Style, Atmosphere and QoL: one of those three parts")
		elseif n(4) == 0 and n(5) == 0 then r:Log("gone with either part group left out: more than one part is in it")
		else r:Log("both part groups errored: CineMode's own state, bisect it next") end
	elseif onErr then
		r:Log("OFF errors too: not the state the session is left in")
	else
		r:Log("OFF errors and ON doesn't: the opposite of the lead, read the arms above")
	end
end

-- Run 8 (cv1 to cv5): run 7 said the state left matters (ON errors 5, 5, 5, 3; OFF 0, 0; ON with the raid aura
-- switching held 0). What differed was raidFramesDisplayBuffs at the Reload (0 in every ON arm, 1 in OFF and in the held arm), so:
-- is it that setting at the Reload, or CineMode's other state, or the switching at the next login? Four arms:
-- ON as it comes (the setting 0), ON with the sets let go before the Reload (the setting 1, no hold: the login
-- switches as always), OFF with the sets forced on (the setting 0, CineMode off), ON as it comes again.
local CV = {
	{ name = "ON as it comes", cine = true, off = {} },
	{ name = "ON, sets let go before the Reload", cine = true, off = {}, after = function()
		for _, set in ipairs(ns.cvarSets or {}) do
			if type(set.label) == "string" and set.label:find("^Raid raid") and set.active then ns.ApplyCVarSet(set, false) end
		end
	end },
	{ name = "OFF, sets forced on", cine = false, off = {}, after = function()
		for _, set in ipairs(ns.cvarSets or {}) do
			if type(set.label) == "string" and set.label:find("^Raid raid") and not set.active then ns.ApplyCVarSet(set, true) end
		end
	end },
	{ name = "ON as it comes again", cine = true, off = {} },
}

local function CvAnswer(r)
	local cv = Data().cv or {}
	local function n(i) return cv[i] and cv[i].total or nil end
	for i, arm in ipairs(CV) do
		r:Log(("ANSWER arm %d %s: %s"):format(i, arm.name, n(i) and ("%d error(s): %s"):format(n(i), cv[i].kinds) or "not run"))
	end
	for i = 1, #CV do if n(i) == nil then return r:Log("ANSWER: an arm didn't run, no reading") end end
	if n(1) == 0 and n(4) == 0 then
		r:Log("ON as it comes did not error here: not reproduced in this run")
	elseif n(1) > 0 and n(2) == 0 and n(3) > 0 then
		r:Log("the raid aura setting left at 0 at the Reload is it, CineMode or not (let go before the Reload: clean; forced at 0 with CineMode off: errors)")
	elseif n(1) > 0 and n(2) == 0 then
		r:Log("let go before the Reload: clean; forced at 0 with CineMode off: clean too: the setting at 0 needs CineMode's state with it")
	elseif n(1) > 0 and n(2) > 0 then
		r:Log("let go before the Reload and still errors: not the setting left at 0; what CineMode ON does at the next login, or the login switching, is in it")
	else
		r:Log("mixed: read the arms above (arm 1 and arm 4 are the same state)")
	end
end

local function LabStep(r, k, group)
	if ns.isRetail then return r:Skip("Forever only: the errors were seen there") end
	local d = Data()
	local arms, slot, answer = LAB, "lab", LabAnswer
	if group == "cv" then arms, slot, answer = CV, "cv", CvAnswer end
	if k == 1 then
		d[slot] = {}
		if group == "cv" then
			-- (Run q65cf, 2026-12-23: the Buffs setting was already 0 and SAVED as 0, so the "back to" wrote 0: a
			-- stuck start no arm could judge. Start from the player's real value: let the sets go, both settings to
			-- 1, nothing saved; the sets take hold afresh from 1.)
			local saved = ns.db.savedCVars or {}
			r:Log(("cv start: Buffs %s Debuffs %s, saved %s / %s"):format(tostring(GetCVar("raidFramesDisplayBuffs")),
				tostring(GetCVar("raidFramesDisplayDebuffs")), tostring(saved.raidFramesDisplayBuffs), tostring(saved.raidFramesDisplayDebuffs)))
			for _, set in ipairs(ns.cvarSets or {}) do
				if type(set.label) == "string" and set.label:find("^Raid raid") and set.active then realApply(set, false) end
			end
			for _, cvar in ipairs({ "raidFramesDisplayBuffs", "raidFramesDisplayDebuffs" }) do
				saved[cvar] = nil
				SetCVar(cvar, "1")
			end
			r:Sleep(1)
			r:Log(("cv start, reset: Buffs %s Debuffs %s"):format(tostring(GetCVar("raidFramesDisplayBuffs")), tostring(GetCVar("raidFramesDisplayDebuffs"))))
		end
		if not (GetNumGroupMembers() >= 2 or PartyShown()) then
			r:WaitFor("Join a party or a dungeon with party frames showing. It goes on by itself.",
				{ check = function() return GetNumGroupMembers() >= 2 or PartyShown() end })
		end
	else
		if not LabMeasure(r, k, slot) then return end
	end
	d[slot] = d[slot] or {}
	local arm = arms[k]
	if not arm then
		answer(r)
		CinematicDB.privateAurasHold = nil
		for _, key in ipairs(PARTS) do r:Set(key, true) end
		return Reload(r, "Click Reload (the end: the parts back, the log saved).")
	end
	local before = Count()
	for _, key in ipairs(PARTS) do r:Set(key, true) end
	for _, key in ipairs(arm.off) do r:Set(key, false) end
	CinematicDB.privateAurasHold = nil
	if arm.hold then
		-- (Any of the two sets holding the settings at 0 now: let go first, the settings back to 1; then held for the next login.)
		for _, set in ipairs(ns.cvarSets or {}) do
			if type(set.label) == "string" and set.label:find("^Raid raid") and set.active then realApply(set, false) end
		end
		CinematicDB.privateAurasHold = true
		ns.privateAurasHeld = 0
	end
	if not ns.TestSteps.Cine(r, arm.cine) then return r:Abort("CineMode did not come " .. (arm.cine and "on" or "off")) end
	if arm.after then
		arm.after()
		r:Sleep(1)
	end
	local after = Count()
	if after > before then
		r:Log(("switching CineMode %s raised the session's errors from %d to %d"):format(arm.cine and "on" or "off", before, after))
	end
	d[slot][k] = { name = arm.name, leave = LabState() }
	r:Log(("ARM %d %s: leaving with [%s]"):format(k, arm.name, d[slot][k].leave))
	Reload(r, ("Click Reload (arm %d of %d, %s)."):format(k, #arms, arm.name))
end

ns.TestKit.Define({
	name = "privateauras",
	key = "privateAurasTest",
	title = "Blizzard_PrivateAurasUI errors: whose are they",
	about = "the same 30 s after a /reload in your party: as is, every other addon off, Cinematic's parts off; counts the Blizzard_PrivateAurasUI errors in each",
	needs = "in a party or a dungeon with party frames showing, out of a fight, stay in it through the Reload clicks (lab1 to lab8: seven); about 4 minutes",
	gamepad = false,
	settings = PARTS,
	context = function()
		return ("private auras: group %s, instance %s, solo %s"):format(tostring(GetNumGroupMembers()),
			tostring(select(2, IsInInstance())), tostring(type(CinematicDB.soloAddons) == "table"))
	end,
	putBack = function()
		CinematicDB.privateAurasHold = nil
		if type(CinematicDB.soloAddons) == "table" and ns.SoloAddons then pcall(ns.SoloAddons, "off", true) end
		return "the addon list back if it was solo; the parts back through the kit's undo (a Reload brings them)"
	end,
	steps = {
		{ key = "start", title = "in a group, the baseline", run = function(r)
			if ns.isRetail then return r:Skip("Forever only: the errors were seen there") end
			CinematicDB.privateAurasTestData = {}
			if GetNumGroupMembers() < 2 then
				r:WaitFor("Join a party (a dungeon group works). It goes on by itself.", { check = function() return GetNumGroupMembers() >= 2 end })
			end
			local on = {}
			for i = 1, (C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0) do
				local name = C_AddOns.GetAddOnInfo(i)
				if name and C_AddOns.IsAddOnLoaded(name) and not name:find("^Blizzard_") then on[#on + 1] = name end
			end
			r:Log(("addons loaded (not Blizzard's): %d: %s"):format(#on, table.concat(on, ", ")))
			Reload(r, "Click Reload (nothing changed: the baseline).")
		end },
		{ key = "asis", title = "30 s as is", run = function(r) Watch(r, "asis") end },
		{ key = "others", title = "every other addon off", run = function(r)
			if not ns.SoloAddons then return r:Skip("no solo here") end
			ns.SoloAddons("none", true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("solo none didn't take") end
			Reload(r, "Click Reload (Cinematic alone).")
		end },
		{ key = "alone", title = "30 s, Cinematic alone", run = function(r) Watch(r, "alone") end },
		{ key = "parts", title = "addons back, Cinematic's parts left out", run = function(r)
			if type(CinematicDB.soloAddons) == "table" then ns.SoloAddons("off", true) end
			for _, key in ipairs(PARTS) do r:Set(key, false) end
			Reload(r, "Click Reload (your addons back, Cinematic's parts left out).")
		end },
		{ key = "partsoff", title = "30 s, parts left out", run = function(r) Watch(r, "partsoff") end },
		{ key = "back", title = "the parts back, the answer", run = function(r)
			for _, key in ipairs(PARTS) do r:Set(key, true) end
			local d = Data()
			for _, name in ipairs({ "asis", "alone", "partsoff" }) do
				local v = d[name]
				r:Log(("ANSWER %s: %s"):format(name, v and ("%d error(s): %s"):format(v.total, v.kinds) or "not watched"))
			end
			local asis, alone, partsoff = d.asis and d.asis.total or 0, d.alone and d.alone.total or 0, d.partsoff and d.partsoff.total or 0
			r:Log(asis == 0 and "the errors did not come as is: not reproduced in this run"
				or alone > 0 and "still there with every other addon off: not another addon's"
				or "gone with every other addon off: another addon's (compare the addons list above)")
			if asis > 0 and alone > 0 then
				r:Log(partsoff > 0 and "still there with Cinematic's parts left out: not in a part of ours"
					or "gone with Cinematic's parts left out: a part of ours is in it (Visions, Cameras, Style, Atmosphere or QoL)")
			end
			Reload(r, "Click Reload (the parts back on).")
		end },
		-- Run 4: the raid aura switching, on and held off, each through one fight.
		{ key = "fighton", title = "a fight with the switching on", run = function(r)
			if ns.isRetail then return r:Skip("Forever only") end
			CinematicDB.privateAurasHold = nil
			Data().fighton, Data().fightoff = nil, nil -- (a run's own numbers, never an earlier run's)
			FightPass(r, "fighton")
		end },
		{ key = "hold", title = "the switching held off, Reload", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Abort("still in a fight") end
			-- (Any of the two sets holding the settings at 0 now: let go first, the settings back to 1.)
			for _, set in ipairs(ns.cvarSets or {}) do
				if type(set.label) == "string" and set.label:find("^Raid raid") and set.active then realApply(set, false) end
			end
			CinematicDB.privateAurasHold = true
			ns.privateAurasHeld = 0
			r:Log(("held off: raidFramesDisplayBuffs %s, raidFramesDisplayDebuffs %s"):format(tostring(GetCVar("raidFramesDisplayBuffs")),
				tostring(GetCVar("raidFramesDisplayDebuffs"))))
			Reload(r, "Click Reload (the raid aura switching held off from the start of the next session).")
		end },
		{ key = "fightoff", title = "a fight with the switching held off", run = function(r)
			if not CinematicDB.privateAurasHold then return r:Abort("the hold was lost") end
			FightPass(r, "fightoff")
		end },
		{ key = "unhold", title = "the switching back, the answer", run = function(r)
			CinematicDB.privateAurasHold = nil
			local d = Data()
			for _, name in ipairs({ "fighton", "fightoff" }) do
				local v = d[name]
				r:Log(("ANSWER %s: %s"):format(name, v and ("%d error(s) in the session so far (%s), %d in the fight pass; the sets took hold %d time(s); switches held %d"):format(
					v.total, v.kinds, v.delta, v.takes or 0, v.held or 0) or "not run"))
			end
			local on, off = d.fighton, d.fightoff
			if on and off then
				if on.takes == 0 and on.total > 0 then
					r:Log("errors came and the raid aura switching never took hold in that pass (alone, no group): NOT our raid aura CVar switching")
				else
					r:Log(on.total == 0 and "no errors with the switching on: nothing to compare, not reproduced in this run"
						or off.total > 0 and "errors with the switching HELD OFF too: not our raid aura CVar switching"
						or "errors with the switching on, none with it held off: our raid aura CVar switching is in it")
				end
			end
			r:Log("the held counter proves the hold was in the way: " .. tostring(ns.privateAurasHeld))
		end },
		-- Run 7: the state the session is left in (see LAB above). Queue them together: lab1 to lab8.
		{ key = "lab1", title = "reload arm 1: CineMode ON", run = function(r) LabStep(r, 1) end },
		{ key = "lab2", title = "reload arm 2: CineMode OFF", run = function(r) LabStep(r, 2) end },
		{ key = "lab3", title = "reload arm 3: ON, switching held", run = function(r) LabStep(r, 3) end },
		{ key = "lab4", title = "reload arm 4: ON, no Visions/Cameras", run = function(r) LabStep(r, 4) end },
		{ key = "lab5", title = "reload arm 5: ON, no Style/Atmosphere/QoL", run = function(r) LabStep(r, 5) end },
		{ key = "lab6", title = "reload arm 6: OFF again", run = function(r) LabStep(r, 6) end },
		{ key = "lab7", title = "reload arm 7: ON again", run = function(r) LabStep(r, 7) end },
		{ key = "lab8", title = "the answer", run = function(r) LabStep(r, 8) end },
		-- Run 8: the raid aura setting at the Reload (see CV above). Queue them together: cv1 to cv5.
		{ key = "cv1", title = "setting arm 1: ON as it comes", run = function(r) LabStep(r, 1, "cv") end },
		{ key = "cv2", title = "setting arm 2: ON, sets let go before the Reload", run = function(r) LabStep(r, 2, "cv") end },
		{ key = "cv3", title = "setting arm 3: OFF, sets forced on", run = function(r) LabStep(r, 3, "cv") end },
		{ key = "cv4", title = "setting arm 4: ON as it comes again", run = function(r) LabStep(r, 4, "cv") end },
		{ key = "cv5", title = "the answer", run = function(r) LabStep(r, 5, "cv") end },
	},
})

-- Login probe (user, 2026-12-23: the errors come on EVERY typed /reload in a group, but not after the kit's
-- Reload button). Every login, in or out of a test, adds lines to CinematicDB.privateAurasLoginLog (the last 24):
-- the private aura anchors the game already holds (unit, container or single, the type of its parent: PrivateAuraInit.lua
-- adds each one at load and Init:304 fails on a nil parent), whether Blizzard_PrivateAurasUI is loaded, the group,
-- and the Blizzard_PrivateAurasUI error count at login, 1 s and 8 s. Read it after a typed /reload and after a
-- button one. Once per login, a few calls; dev copy only.
do
	local pending = {}
	local function Add(text)
		text = date("%m-%d %H:%M:%S ") .. text
		if not CinematicDB then pending[#pending + 1] = text return end
		CinematicDB.privateAurasLoginLog = CinematicDB.privateAurasLoginLog or {}
		local log = CinematicDB.privateAurasLoginLog
		for i = 1, #pending do log[#log + 1] = pending[i] end
		wipe(pending)
		log[#log + 1] = text
		while #log > 80 do table.remove(log, 1) end
	end
	local added, removed = 0, 0
	ns.privateAurasCounts = function() return added, removed end
	local function Line(tag)
		local total, kinds = Count()
		Add(("%s: PrivateAurasUI loaded %s; group %s; errors %s (%s); anchors added %s removed %s; raidFramesDisplayBuffs %s Debuffs %s"):format(tag,
			tostring(C_AddOns.IsAddOnLoaded("Blizzard_PrivateAurasUI")), tostring(GetNumGroupMembers()), tostring(total), tostring(kinds), tostring(added), tostring(removed),
			tostring(GetCVar("raidFramesDisplayBuffs")), tostring(GetCVar("raidFramesDisplayDebuffs"))))
	end
	-- C_UnitAurasPrivate is not in an addon's reach (run 2026-12-23: nil in _G at login), so the anchors the game
	-- holds can't be listed. What can be watched is each C_UnitAuras.AddPrivateAuraAnchor call: who adds it, in what
	-- order, and whether Blizzard_PrivateAurasUI was already loaded by then (a container anchor added BEFORE it loads is
	-- the one PrivateAuraInit.lua:29 finds).
	if C_UnitAuras and C_UnitAuras.RemovePrivateAuraAnchor then
		hooksecurefunc(C_UnitAuras, "RemovePrivateAuraAnchor", function() removed = removed + 1 end)
	end
	if C_UnitAuras and C_UnitAuras.AddPrivateAuraAnchor then
		hooksecurefunc(C_UnitAuras, "AddPrivateAuraAnchor", function(args)
			added = added + 1
			if added > 12 or type(args) ~= "table" then return end
			local parent = args.parent
			Add(("add #%d: unit %s container %s parent %s %s; PrivateAurasUI loaded %s"):format(added, tostring(args.unitToken),
				tostring(args.isContainer), type(parent),
				type(parent) == "table" and parent.GetName and tostring(parent:GetName()) or "-",
				tostring(C_AddOns.IsAddOnLoaded("Blizzard_PrivateAurasUI"))))
		end)
	end
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_LOGIN")
	f:SetScript("OnEvent", function()
		Line("login")
		C_Timer.After(1, function() Line("+1s") end)
		C_Timer.After(8, function() Line("+8s") end)
	end)
end
