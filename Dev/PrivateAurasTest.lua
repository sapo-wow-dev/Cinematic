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

ns.TestKit.Define({
	name = "privateauras",
	key = "privateAurasTest",
	title = "Blizzard_PrivateAurasUI errors: whose are they",
	about = "the same 30 s after a /reload in your party: as is, every other addon off, Cinematic's parts off; counts the Blizzard_PrivateAurasUI errors in each",
	needs = "in a party (the dungeon group works), stay in it through four /reload clicks; about 4 minutes",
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
	},
})
