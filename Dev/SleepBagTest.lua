-- /cine debug sleepbagtest: why the Sleeping bag line sometimes doesn't show
-- (Discord 2026-11-27, "Inconsistent Progress Bars"; ledger
-- Tools/tests/sleepbag.md). One thing to do: lie in a Cozy Sleeping Bag and
-- stay till DONE (about 3 minutes). Steps:
--   1 setup  hands off: the saved Resting ID and what spell it is, the
--            language, Well-Rested now, may the row show here (and why not);
--            the saved ID cleared so this stay learns it afresh (put back after).
--            Already lying in the bag: the card's read vs the game's buffs, is
--            it on screen, a shot; the ID kept and step 2 skipped
--            (started where you are)
--   2 bag    YOUR TURN: use the bag. Every buff new or refreshed in the 6 s
--            after Unroll Bag (what Learn() picks from), the ID it learned and
--            its name: Resting or another buff (cause 1)
--   3 stay   hands off, lying: every change of in bag / stacks / shown / alpha /
--            may show, till 3/3 has faded or you get up. Shown the whole stay
--            below 3/3 (PASS/FAIL); already 3/3 at the start = only 5 s (cause 3)
-- Into CinematicDB.sleepBagTestLog. Dev copy only.
local _, ns = ...

local UNROLL = 429961
local WELL_RESTED = 429959
local WINDOW = 6 -- seconds after Unroll Bag watched (Learn's 5, and a bit)

local function SpellName(id)
	if not id then return nil end
	local ok, name = pcall(function()
		if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
		return (GetSpellInfo(id))
	end)
	return ok and name or nil
end

-- Your buffs: { [id] = { name, duration, ends, count } }.
local function Buffs()
	local list = {}
	for i = 1, 40 do
		local ok, id, name, count, duration, ends = pcall(function()
			if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
				local a = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
				if not a then return end
				return a.spellId, a.name, a.applications, a.duration, a.expirationTime
			end
			local n, _, c, _, d, e, _, _, _, sid = UnitBuff("player", i)
			return sid, n, c, d, e
		end)
		if not ok or (id == nil and name == nil) then break end
		if type(id) == "number" and not (issecretvalue and issecretvalue(id)) then
			list[id] = { name = name, count = count, duration = duration, ends = ends }
		end
	end
	return list
end

local function BuffLine(list)
	local parts = {}
	for id, b in pairs(list) do
		local left = type(b.ends) == "number" and b.ends > 0 and ("%.0f"):format(b.ends - GetTime()) or "-"
		parts[#parts + 1] = ("%s (%d, %s s of %s, x%s)"):format(tostring(b.name), id, left,
			tostring(b.duration), tostring(b.count))
	end
	table.sort(parts)
	return #parts > 0 and table.concat(parts, ", ") or "none"
end

local function StateLine(s)
	return ("in bag %s, stacks %s, full for %s, unread %s, saved ID %s, learning %s, may show %s%s, frame shown %s, alpha %.2f, wanted %s, text %q"):format(
		tostring(s.inBag), tostring(s.stacks), s.fullAt and ("%.0f s"):format(GetTime() - s.fullAt) or "-",
		tostring(s.unread), tostring(s.savedID), tostring(s.learning),
		tostring(s.allowed), s.why and (" (" .. s.why .. ")") or "", tostring(s.shown), s.alpha or 0,
		tostring(s.wanted), tostring(s.text))
end

-- In the bag by the game's own buffs: the saved Resting ID on you, or a buff
-- named Resting (English).
local function GameInBag(buffs, savedID)
	if savedID and buffs[savedID] then return true end
	for _, b in pairs(buffs) do
		if b.name == "Resting" then return true end
	end
	return false
end

local startStacks, learnedID, alreadyIn

ns.TestKit.Define({
	name = "sleepbagtest",
	key = "sleepBagTest",
	title = "Sleeping bag: why it sometimes doesn't show",
	about = "lie in a Cozy Sleeping Bag once; the test watches what it learns and whether the line shows",
	needs = "A Cozy Sleeping Bag in your bags; out of combat, not in an instance",
	settings = { "sleepBagRestingID", "cardSleepBagOn", "cards" },
	files = { "Visions/SleepingBag.lua", "Visions/Cards.lua" },
	context = function()
		return ("locale %s, GetPlayerAuraBySpellID %s"):format(GetLocale(),
			tostring(C_UnitAuras ~= nil and C_UnitAuras.GetPlayerAuraBySpellID ~= nil))
	end,
	steps = {
		{ key = "setup", title = "what it has saved, may it show here", handsOff = true, run = function(r)
			if not ns.SleepBagState then
				r:Fail("ns.SleepBagState missing: Visions not loaded (loadVisions?) or an old SleepingBag.lua")
				return
			end
			local s = ns.SleepBagState()
			r:Log("state: " .. StateLine(s))
			r:Log(("saved Resting ID %s = %s (the English name is Resting)"):format(tostring(s.savedID),
				tostring(SpellName(s.savedID))))
			local buffs = Buffs()
			r:Log("buffs now: " .. BuffLine(buffs))
			startStacks = buffs[WELL_RESTED] and math.max(1, tonumber(buffs[WELL_RESTED].count) or 1) or 0
			r:Log(("Well-Rested now %d/3%s"):format(startStacks,
				startStacks >= 3 and ": already full, so the line shows Fully rested and the time left the whole stay" or ""))
			r:Verdict(s.allowed, "the row may show here: " .. tostring(s.allowed) .. (s.why and (" (" .. s.why .. ")") or ""))
			-- (Already lying in the bag as it starts: started where you are, the
			-- saved ID kept and the bag step skipped. 2026-12-01: "im in a
			-- sleeping bag and the card isnt showing".)
			local gameIn = GameInBag(buffs, s.savedID)
			alreadyIn = gameIn or s.inBag == true
			r:Log(("in the bag by the game's buffs %s, by the card %s"):format(tostring(gameIn), tostring(s.inBag)))
			if alreadyIn then
				r:Verdict(s.inBag == gameIn, ("the card reads you in the bag as the game's buffs do: card %s, buffs %s"):format(
					tostring(s.inBag), tostring(gameIn)))
				r:Verdict(s.shown and (s.alpha or 0) > 0.5,
					("the card is on screen now: frame shown %s, alpha %.2f"):format(tostring(s.shown), s.alpha or 0))
				r:Shot("lying in the bag as the test starts", { behind = s.frame })
				return
			end
			r:Set("sleepBagRestingID", nil) -- (this stay learns it afresh; the old one put back after)
		end },
		{ key = "bag", title = "use the bag: what it learns", run = function(r)
			if alreadyIn then
				r:Log("already lying in the bag: nothing to use, the saved ID kept")
				return
			end
			local before = Buffs()
			r:WaitFor("Use your Cozy Sleeping Bag now and lie in it. Stay lying till DONE (about 3 minutes).", {
				events = { "UNIT_SPELLCAST_SUCCEEDED" },
				filter = function(_, unit, guid, spellID)
					if unit ~= "player" then return false end
					local id = type(spellID) == "number" and not (issecretvalue and issecretvalue(spellID)) and spellID
					if not id and type(guid) == "string" and not (issecretvalue and issecretvalue(guid)) then
						id = tonumber(guid:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
					end
					return id == UNROLL
				end })
			local at = GetTime()
			r:Log("Unroll Bag cast seen")
			-- Every buff new or refreshed in the window, as Learn() would see it.
			local seen, candidates = {}, {}
			while GetTime() - at < WINDOW do
				local now = Buffs()
				for id, b in pairs(now) do
					local was = before[id]
					local fresh = type(b.duration) == "number" and b.duration > 0 and type(b.ends) == "number"
						and b.duration - (b.ends - GetTime()) <= GetTime() - at + 1.5
					if not seen[id] and id ~= WELL_RESTED and (not was or fresh) then
						seen[id] = true
						candidates[#candidates + 1] = id
						r:Log(("  +%.2f s: %s %s (%d, %s s, x%s)"):format(GetTime() - at, was and "refreshed" or "new",
							tostring(b.name), id, tostring(b.duration), tostring(b.count)))
					end
				end
				r:Sleep(0.2)
			end
			local s = ns.SleepBagState()
			learnedID = s.savedID
			local name = SpellName(learnedID)
			r:Log(("learned %s = %s; %d buff(s) new or refreshed in the window"):format(tostring(learnedID),
				tostring(name), #candidates))
			r:Log("state: " .. StateLine(s))
			r:Verdict(learnedID ~= nil, "a Resting ID was learned: " .. tostring(learnedID))
			if GetLocale():match("^en") then
				r:Verdict(name == "Resting", ("the learned buff is Resting: %s (another buff = cause 1)"):format(tostring(name)))
			else
				r:Log("not an English client: the learned buff's name above, by eye")
			end
			r:Verdict(#candidates <= 1, ("only one buff could be taken for Resting: %d (more = cause 1 can happen)"):format(#candidates))
			r:Verdict(s.inBag == true, "it reads you as in the bag: " .. tostring(s.inBag))
		end },
		{ key = "stay", title = "lying in the bag: does the line show", say = "Hands off: stay lying in the bag till DONE.", handsOff = true, run = function(r)
			local start, last, shot = GetTime(), nil, false
			local below, missed = 0, 0
			local full, fullMissed, fullTimed = 0, 0, false
			while GetTime() - start < 240 do
				local s = ns.SleepBagState()
				local line = StateLine(s)
				if line:gsub("alpha [%d.]+", "") ~= (last or ""):gsub("alpha [%d.]+", "") then
					r:Log(("  +%.0f s: %s"):format(GetTime() - start, line))
					last = line
				end
				if s.inBag and (s.stacks or 0) < 3 and GetTime() - start > 2 then
					below = below + 1
					if not (s.shown and (s.alpha or 0) > 0.5) then missed = missed + 1 end
				end
				if not shot and s.shown and (s.alpha or 0) > 0.9 then
					shot = true
					r:Shot("the Sleeping bag line", { behind = s.frame })
				end
				if not s.inBag and GetTime() - start > 5 then
					r:Log("out of the bag (got up, or Resting not read)")
					break
				end
				-- (At 3/3 it stays up with the time left, 2026-12-01: watched 15 s on.)
				if s.inBag and s.fullAt and GetTime() - s.fullAt > 2 then
					full = full + 1
					if not (s.shown and (s.alpha or 0) > 0.5) then fullMissed = fullMissed + 1 end
					if type(s.text) == "string" and s.text:find("%(") then fullTimed = true end
				end
				if s.fullAt and GetTime() - s.fullAt > 15 then
					r:Log(("3/3 for 15 s; shown now %s, text %q"):format(tostring(s.shown and s.alpha > 0.05), tostring(s.text)))
					break
				end
				r:Sleep(1)
			end
			if below == 0 then
				r:Skip("never in the bag below 3/3 (started full, or never read as in the bag): see the lines above")
			else
				r:Verdict(missed == 0, ("shown the whole stay below 3/3: missed %d of %d checks"):format(missed, below))
			end
			if full == 0 then
				r:Skip("never in the bag at 3/3 for long: see the lines above")
			else
				r:Verdict(fullMissed == 0, ("still shown at 3/3 (no fade): missed %d of %d checks"):format(fullMissed, full))
				r:Verdict(fullTimed, "at 3/3 it says Fully rested with the time left: " .. tostring(fullTimed))
			end
			r:Verdict(shot, "the line was seen on screen: " .. tostring(shot))
		end },
	},
})
