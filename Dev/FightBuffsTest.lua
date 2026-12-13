-- /cine debug fightbuffs: a fight's new buffs drawn by the game's own buff
-- display (UI/FightBuffs.lua). Ledger: Tools/tests/fight-buff-display.md.
--   1 made   the display is there, what the client says of your spells, your
--            buffs' IDs in the order the game lists them (hands off; a buff
--            cast on yourself if you have none)
--   2 calm   out of a fight it's made to show your newest buff, then one by
--            its spell ID: two shots against what the buffs say; its cost
--   3 fight  Rejuvenation on yourself, then one fight of about 25 seconds with
--            Regrowth and cat form in it. Both up side by side, each till it
--            ends. Every aura change logged: casts, what came in, what was
--            asked for, ms and KB
-- The verdicts say what was asked for and that nothing errored. What it drew
-- is only in the shots: the game says nothing of it in a fight.
-- Into CinematicDB.fightBuffsTestLog. Dev copy only.
local _, ns = ...

local SETTINGS = { "buffPeek", "buffPeekOnlyNew", "buffPeekAfterCombat", "buffPeekIgnoreSelf", "buffPeekShortFull",
	"handleBuffs", "buffPeekTime" }
local WANT = { buffPeek = true, buffPeekOnlyNew = true, buffPeekAfterCombat = false, buffPeekIgnoreSelf = false,
	buffPeekShortFull = true, handleBuffs = true }
local orig, spot
local changes = {} -- each fight change: { cost, kb, spell, shown }

local function Say(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end

-- Out of fights: your buffs as the game lists them.
local function Buffs()
	local list = {}
	for index = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
		if not ok or type(aura) ~= "table" or (issecretvalue and issecretvalue(aura.spellId)) then break end
		list[index] = aura
	end
	return list
end
local function Newest(list)
	local newest
	for _, aura in ipairs(list) do
		-- (Not the ignore list's: the display leaves those out, run q3c2e.)
		local ids, names = ns.BuffIgnoreLists()
		if not ids[aura.spellId] and not names[aura.name:lower()]
			and (not newest or aura.auraInstanceID > newest.auraInstanceID) then newest = aura end
	end
	return newest
end

local function Asked()
	local out = {}
	local state = ns.FightBuffsState()
	for i, entry in ipairs(state.entries) do
		out[i] = ("%d%s (%.1f s left)"):format(entry.spell, entry.short and ", short only" or "", entry.untilAt - GetTime())
	end
	for _, untilAt in ipairs(state.procs) do out[#out + 1] = ("a newest (%.1f s left)"):format(untilAt - GetTime()) end
	return #out > 0 and table.concat(out, "; ") or "nothing"
end

-- Where the shots look: the buff row's first places, a plain frame there.
local function Spot()
	if not spot then
		spot = CreateFrame("Frame", nil, UIParent)
		spot:SetFrameStrata("LOW")
		spot:SetSize(330, 110)
	end
	spot:ClearAllPoints()
	spot:SetPoint("TOPRIGHT", _G.BuffFrame, "TOPRIGHT", 4, 4)
	return spot
end

local function Row(r, what)
	local state, frame = ns.FightBuffsState(), _G.BuffFrame
	r:Fields(what, {
		asked = Asked,
		holder = function() return state.holder and state.holder:IsShown() end,
		holderAlpha = function() return state.holder:GetAlpha() end,
		holderScale = function() return state.holder:GetScale() end,
		rowAlpha = function() return frame:GetAlpha() end,
		total = function() return ns.shownBuffTotal end,
		failed = function() return state.failed end,
	})
end

local function Watch(r)
	if orig then return end
	orig = ns.FightBuffChange
	ns.FightBuffChange = function(grew, added, updated)
		local at, kb = debugprofilestop(), collectgarbage("count")
		local dealt = orig(grew, added, updated)
		local cost, garbage = debugprofilestop() - at, collectgarbage("count") - kb
		changes[#changes + 1] = { cost = cost, kb = garbage }
		local spells = {}
		for i, cast in ipairs(ns.FightBuffsState().recent) do spells[i] = ("%d %.2f s ago"):format(cast.spell, GetTime() - cast.at) end
		r:Log(("change: %s more buffs, casts %s, added %s, updated %s -> %s, asked for: %s (%.3f ms, %.1f KB)"):format(
			Say(grew), #spells > 0 and table.concat(spells, " and ") or "none", Say(added), Say(updated), tostring(dealt), Asked(),
			cost, garbage))
		return dealt
	end
end

local function Cinema(r)
	if not ns.lastCinematic then
		r:WaitFor("Turn CineMode ON.", { check = function() return ns.lastCinematic end,
			buttons = { { label = "Turn CineMode on", fn = function() if Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end end } } })
	end
	for key, value in pairs(WANT) do
		if ns.db[key] ~= value then r:Set(key, value) end
	end
end

-- (The display's state cleared between checks: its entries run out at once.)
local function Clear()
	local state = ns.FightBuffsState()
	wipe(state.recent)
	state.Drop()
	ns.FightBuffsShow(false)
end

ns.TestKit.Define({
	name = "fightbuffs",
	key = "fightBuffsTest",
	title = "New buffs in a fight",
	about = "the game's own buff display shows the buffs you gain in a fight, several at once: Rejuvenation and Regrowth",
	needs = "Your druid in cat form, next to an easy mob (one fight of about 25 s)",
	cineMode = true,
	gamepad = false,
	settings = SETTINGS,
	files = { "UI/FightBuffs.lua", "Frames.lua" },
	finish = function()
		if orig then ns.FightBuffChange, orig = orig, nil end
		if spot then spot:Hide() end
	end,
	steps = {
		{ key = "made", title = "the display is there",
			proven = "run q511f: made, side by side, buff IDs go up", run = function(r)
			if not ns.FightBuffsState then return r:Skip("not WoW Forever") end
			Cinema(r)
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
			end
			local state = ns.FightBuffsState()
			local ready = state.Ready()
			state = ns.FightBuffsState()
			r:Verdict(ready and state.container ~= nil and not state.failed, "the game's display made")
			if #Buffs() == 0 then
				r:WaitFor("Cast any buff on yourself.", { check = function() return #Buffs() > 0 end })
				r:Sleep(1)
			end
			for index, aura in ipairs(Buffs()) do
				r:Log(("buff %d: %s %s, ID %s, from %s, full time %s, picture %s"):format(index, Say(aura.name),
					Say(aura.spellId), Say(aura.auraInstanceID), Say(aura.sourceUnit), Say(aura.duration), Say(aura.icon)))
			end
			for _, name in ipairs({ "Rejuvenation", "Cat Form", "Regrowth", "Moonfire", "Claw" }) do
				r:Fields("spell " .. name, {
					id = function() return (C_Spell.GetSpellInfo(name) or {}).spellID end,
					helpful = function() return C_Spell.IsSpellHelpful(name) end,
					harmful = function() return C_Spell.IsSpellHarmful(name) end,
				})
			end
		end },
		{ key = "calm", title = "it shows the right buffs out of a fight",
			proven = "run q511f: the newest, three at once with no gap, one by its spell", run = function(r)
			if not ns.FightBuffsState then return r:Skip("not WoW Forever") end
			local state = ns.FightBuffsState()
			if not state.container or state.failed then return r:Fail("no display") end
			Cinema(r)
			local list = Buffs()
			local newest = Newest(list)
			if not newest then return r:Skip("no buff on you") end
			r:Prompt("Hands off", "Two screenshots of your buff row.", nil, nil, true)
			r:Shot("your buff row before", { behind = Spot(), before = 0.5 })
			wipe(state.before)
			Clear()
			ns.FightBuffChange(1, true, false)
			r:Sleep(0.8)
			Row(r, "the newest, asked for")
			r:Log(("the shot should show one buff: %s (%s)"):format(Say(newest.name), Say(newest.icon)))
			r:Shot("only your newest buff: " .. Say(newest.name), { behind = Spot(), before = 0.3 })
			Clear()
			-- Two newest and one by its spell: three side by side.
			ns.FightBuffChange(2, true, false)
			ns.FightBuffCast(list[#list].spellId)
			ns.FightBuffChange(0, false, true)
			r:Sleep(0.8)
			Row(r, "three at once")
			r:Log(("the shot should show %s first, then your two newest others"):format(Say(list[#list].name)))
			r:Shot("three side by side", { behind = Spot(), before = 0.3 })
			Clear()
			-- By a spell ID: one that isn't the newest, when there is one.
			local other = newest
			for _, aura in ipairs(list) do if aura ~= newest then other = aura break end end
			ns.FightBuffCast(other.spellId)
			ns.FightBuffChange(0, false, true)
			r:Sleep(0.8)
			Row(r, "by its spell, asked for")
			r:Log(("the shot should show one buff: %s (%s)"):format(Say(other.name), Say(other.icon)))
			r:Shot("only " .. Say(other.name) .. ", by its spell", { behind = Spot(), before = 0.3 })
			-- What a change costs, 20 in a row, and a frame with it up.
			local at, kb = debugprofilestop(), collectgarbage("count")
			for i = 1, 20 do
				ns.FightBuffCast(other.spellId)
				ns.FightBuffChange(i % 2, true, true)
			end
			r:Log(("cost of a change: %.3f ms, %.1f KB"):format((debugprofilestop() - at) / 20, (collectgarbage("count") - kb) / 20))
			Clear()
			r:Verdict(not state.failed and not ns.FightBuffsState().failed, "no call refused")
		end },
		{ key = "fight", title = "Rejuvenation before a fight, Regrowth in it", run = function(r)
			if not ns.FightBuffsState then return r:Skip("not WoW Forever") end
			local state = ns.FightBuffsState()
			if not state.container or state.failed then return r:Fail("no display") end
			Cinema(r)
			Clear()
			Watch(r)
			wipe(changes)
			Spot() -- (placed while the buff row's place can be read)
			local at = {} -- spell name -> when it was cast in the fight, its ID
			local function Cast(name, base, inFight)
				return { events = { "UNIT_SPELLCAST_SUCCEEDED" }, filter = function(_, unit, _, spellID)
					if unit ~= "player" or InCombatLockdown() ~= inFight or (issecretvalue and issecretvalue(spellID)) then return false end
					if C_Spell.GetSpellName(spellID) ~= C_Spell.GetSpellName(base) then return false end
					at[name] = { at = GetTime(), id = spellID }
					return true
				end }
			end
			-- Still asked for, and the display fully up.
			local function Up(name)
				for _, entry in ipairs(state.entries) do
					if entry.spell == at[name].id and entry.untilAt > GetTime() then return state.holder:GetAlpha() > 0.9 end
				end
				return false
			end
			local function Till(when)
				r:WaitFor(nil, { handsOff = true, check = function() return GetTime() >= when end })
			end
			-- (Before the pull, then in the fight: a short one dropped as the
			-- fight started, 2026-12-13, and one dropped after 3 s when another
			-- spell came right after it, run qeaa8.)
			r:WaitFor("By an easy mob, out of the fight: cast Rejuvenation on yourself.", Cast("Rejuvenation", 774, false))
			r:WaitFor("Count to two, then attack the mob.", { check = InCombatLockdown })
			local pulledAt = GetTime()
			r:Sleep(0.3)
			Row(r, "the fight on")
			r:Log(("Rejuvenation cast %.1f s before the fight"):format(pulledAt - at.Rejuvenation.at))
			if pulledAt < at.Rejuvenation.at + 11 then
				r:Verdict(Up("Rejuvenation"), "Rejuvenation from before the pull goes on in the fight")
			end
			r:WaitFor("Now cast Regrowth on yourself, then cat form right after it.", Cast("Regrowth", 8936, true))
			r:Prompt("Keep fighting (about 20 s)", "Cat form is fine. No second Rejuvenation or Regrowth.", 20, nil, true)
			local rejuvenation, regrowth = at.Rejuvenation, at.Regrowth
			r:Sleep(0.6)
			Row(r, "both cast")
			local both = regrowth.at < rejuvenation.at + 10
			if both then r:Verdict(Up("Rejuvenation") and Up("Regrowth"), "both asked for, the display up: " .. Asked()) end
			r:Shot(both and "both up side by side: Rejuvenation, Regrowth" or "Regrowth (Rejuvenation may be over)", { behind = spot, before = 0.2 })
			Till(rejuvenation.at + 10.5)
			Row(r, "Rejuvenation about to end")
			-- (Never a pass for one already over, run q511f.)
			if GetTime() < rejuvenation.at + 11.5 then
				r:Verdict(Up("Rejuvenation"), "Rejuvenation still up near its end")
			else
				r:Log("Rejuvenation was over by now: not checked")
			end
			r:Verdict(Up("Regrowth"), "Regrowth still up beside it")
			r:Shot("both still up, in the same places", { behind = spot, before = 0.1 })
			Till(rejuvenation.at + 13)
			Row(r, "Rejuvenation over")
			r:Verdict(Up("Regrowth"), "Regrowth still up, Rejuvenation over")
			r:Shot("only Regrowth, first in the row", { behind = spot, before = 0.2 })
			local lasted = InCombatLockdown()
			Till(regrowth.at + 18.5)
			-- (The fight over early: a new buff takes the display's over to the row's own icons.)
			if InCombatLockdown() then r:Verdict(Up("Regrowth"), "Regrowth up to its end") end
			r:Shot("Regrowth near its end", { behind = spot, before = 0.1 })
			Till(regrowth.at + 22)
			Row(r, "both over")
			r:Shot("both over: no old buff in their place", { behind = spot, before = 0.2 })
			r:Verdict(lasted, "the fight lasted through the shots that need it")
			r:Verdict(not ns.FightBuffsState().failed, "no call refused in the fight")
			local most, kb = 0, 0
			for _, change in ipairs(changes) do most, kb = math.max(most, change.cost), math.max(kb, change.kb) end
			r:Verdict(#changes > 0 and most < 2, ("%d changes, the costliest %.3f ms, %.1f KB"):format(#changes, most, kb))
			if InCombatLockdown() then
				r:WaitFor("Done: finish the fight. It goes on by itself.", { check = function() return not InCombatLockdown() end })
			end
			r:Sleep(2)
			for index, aura in ipairs(Buffs()) do
				r:Log(("after the fight, buff %d: %s %s, ID %s, full time %s"):format(index, Say(aura.name), Say(aura.spellId),
					Say(aura.auraInstanceID), Say(aura.duration)))
			end
		end },
	},
})
