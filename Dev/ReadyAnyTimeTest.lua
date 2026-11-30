-- /cine debug anytime [steps] [spell name]: one run checking the Cooldown Manager page's
-- When ready > Out of fights tick, out of a fight. It picks a spell in your
-- Essential or Utility bar with a cooldown (20 sec or more) that's ready now
-- (or the one you name), then steps, each setting what it checks, then
-- logging the icon (its alpha, the ready pass's target, time left) with a
-- screenshot and its own verdict. A kit test (Dev/TestKit.lua), its steps:
--   1 When ready, Out of fights off: faded
--   2 Out of fights ticked: shown
--   3 the spell follows its group, the group When ready with Out of fights: shown
--   4 its own off, a numbered line Always | Anywhere above it: shown
--   5 a line Always for another place than this one: faded (its own dropdown's)
--   6 the page opens on the spell icons: a screenshot of the new column
--   7 you cast the spell: faded while it recharges, even with Out of fights
-- The page's spell settings are put back at the end, and at the next login
-- if a /reload cuts it short (the kit's putBack). Into CinematicDB.anyTimeLog
-- (the kit's). Dev copy only (CinematicDev.toc).
local _, ns = ...

local WAIT, STEP = 2, 8 -- seconds: before a step acts, from its act to its read
local KEYS = { "cooldownReadyOnly", "cooldownReadyEarly", "cooldownEarlyOn", "cooldownRechargeOnly",
	"cooldownNeedsPower", "cooldownReadyAnyTime", "cooldownProcOnly", "cooldownAlwaysShow", "cooldownNeverShow",
	"cooldownGroupDefaults", "cooldownPlaceGroups", "cooldownSpellCells" }
local PLACES = { "world", "city", "inn", "dungeon", "raid", "bg" }

local run -- { spell, group, name } (picked once a run)

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for k, v in pairs(value) do copy[k] = Copy(v) end
	return copy
end

-- (The page's spell settings, kept whole to put back, here and at the next login.)
local function Keep()
	local kept = {}
	for _, key in ipairs(KEYS) do kept[key] = Copy(ns.db[key]) end
	CinematicDB.anyTimePending = kept
end
local function PutBack()
	local kept = CinematicDB.anyTimePending
	if type(kept) ~= "table" then return "nothing to put back" end
	for _, key in ipairs(KEYS) do
		if type(kept[key]) == "table" then ns.db[key] = kept[key] end
	end
	CinematicDB.anyTimePending = nil
	if ns.readyPace then ns.readyPace.due = true end
	return "your Cooldown Manager spell settings put back"
end

-- The spell on its own: When ready, Out of fights as asked; no numbered lines.
local function OwnReady(anyTime)
	local db, id = ns.db, run.spell
	db.cooldownSpellCells[id] = nil
	db.cooldownRechargeOnly[id], db.cooldownProcOnly[id], db.cooldownAlwaysShow[id] = nil, nil, nil
	db.cooldownNeverShow[id] = nil
	db.cooldownReadyOnly[id] = true
	db.cooldownNeedsPower[id] = nil
	db.cooldownEarlyOn[id], db.cooldownReadyEarly[id] = true, nil
	db.cooldownReadyAnyTime[id] = anyTime or nil
	ns.readyPace.due = true
end
-- A place group (the grid's, 2026-11-22) with the spell Always in it ("any":
-- anywhere), its own Otherwise When ready with Out of fights off.
local function Line(place)
	OwnReady(false)
	ns.db.cooldownPlaceGroups = { { id = 1, name = "Test", places = { [place] = true }, combat = "any" } }
	ns.db.cooldownSpellCells[run.spell] = { [1] = "always" }
	ns.CooldownRuleFactsStale()
	ns.readyPace.due = true
end
-- The place you're in now (the one a line with it alone fits).
local function PlaceNow()
	local facts = ns.RuleFactsNow()
	for _, place in ipairs(PLACES) do
		if ns.CooldownGroupFits({ places = { [place] = true }, combat = "any" }, facts) then return place end
	end
end

-- The icon now, and whether it's as expected ("shown" or "faded").
local function Look(expect)
	local probe = ns.ReadyIconProbe(run.spell)
	if not probe then return false, "the spell's icon isn't in the Essential or Utility bar" end
	local shown = probe.target ~= 0 and probe.alpha > 0.9
	local faded = probe.target == 0 and probe.alpha < 0.5
	local pass = (expect == "shown" and shown) or (expect == "faded" and faded)
	return pass and true or false, ("want %s: alpha %.2f, target %s, left %s, mode %s, out of fights %s, line %s, in combat %s"):format(
		expect, probe.alpha, tostring(probe.target),
		probe.left and ("%.1f"):format(probe.left) or "can't tell", tostring(probe.mode), tostring(probe.anyTime),
		tostring(select(2, ns.CooldownRuleMode("spell", run.spell)) or "own"), tostring(InCombatLockdown()))
end

-- A spell in the Essential or Utility bar with a cooldown of 20 sec or more,
-- one charge, ready now, castable as you are with no target (not Bash out
-- of Bear Form, not Rebirth with no one dead). wanted: a spell's name to use
-- instead (any cooldown, target or not). Gives its ID, group and name, or nil and why.
local function PickSpell(wanted)
	local GetName = (C_Spell and C_Spell.GetSpellName) or function(id) return (GetSpellInfo(id)) end
	local HasRange = (C_Spell and C_Spell.SpellHasRange) or _G.SpellHasRange
	local IsUsable = (C_Spell and C_Spell.IsSpellUsable) or _G.IsUsableSpell
	local names = {}
	for _, spell in ipairs(ns.CooldownManagerSpells()) do
		if spell.group == "essential" or spell.group == "utility" then
			local okName, name = pcall(GetName, spell.id)
			name = okName and type(name) == "string" and name or ("spell " .. spell.id)
			names[#names + 1] = name
			local probe = ns.ReadyIconProbe(spell.id)
			if wanted then
				if name:lower() == wanted:lower() then
					if not (probe and probe.left == 0) then return nil, name .. " isn't ready now: wait for it" end
					return spell.id, spell.group, name
				end
			else
				local base = GetSpellBaseCooldown and GetSpellBaseCooldown(spell.id)
				local charges = C_Spell and C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(spell.id)
				local many = type(charges) == "table" and type(charges.maxCharges) == "number" and charges.maxCharges > 1
				local ranged = HasRange and HasRange(spell.id)
				if type(base) == "number" and base >= 20000 and not many and probe and probe.left == 0
					and IsUsable(spell.id) and not ranged then
					return spell.id, spell.group, name
				end
			end
		end
	end
	if wanted then
		return nil, ("%s isn't in your Essential or Utility bar. In them: %s"):format(wanted,
			#names > 0 and table.concat(names, ", ") or "nothing")
	end
	return nil, ("none of the spells in your Essential and Utility bars (%s) has a 20 sec or longer cooldown, " ..
		"is ready now and casts on yourself as you are (form, stance). Name one: /cine debug anytime 6 7 <spell name>"):format(
		table.concat(names, ", "))
end

-- Once a run (any step first): out of a fight, the page on, the spell picked
-- (the words after the step numbers name one), the settings kept.
local function Ready(r)
	if run ~= nil then return run end -- (false: tried this run, no spell)
	if InCombatLockdown() then
		r:WaitFor("Leave the fight: the test starts out of one.", { events = { "PLAYER_REGEN_ENABLED" } })
	end
	run = false
	if not ns.PageOn("handleCooldowns") then
		r:Fail("the Cooldown Manager page is off: turn it on first")
		return nil
	end
	local wanted = (r.arg or ""):gsub("%f[%w]full%f[%W]", ""):gsub("%d+", ""):gsub("^%s+", ""):gsub("%s+$", "")
	local spell, group, name = PickSpell(wanted ~= "" and wanted or nil)
	if not spell then
		r:Fail(group)
		return nil
	end
	run = { spell = spell, group = group, name = name }
	Keep()
	r:Keep("pending", true)
	r:Log(("spell %s %d (%s, base cooldown %s ms), place %s, CineMode %s"):format(name, spell, group,
		tostring(GetSpellBaseCooldown and GetSpellBaseCooldown(spell)), tostring(PlaceNow()), tostring(ns.lastCinematic)))
	return run
end

local STEPS = {
	{ key = "faded", say = "%s is set to When ready, Out of fights OFF: its icon should fade. Just watch.",
		act = function() OwnReady(false) return "own When ready, out of fights off" end,
		after = function() return Look("faded") end },
	{ key = "shown", say = "Out of fights is ticked for %s: its icon should come back. Just watch.",
		act = function() OwnReady(true) return "own When ready, out of fights on" end,
		after = function() return Look("shown") end },
	{ key = "group", say = "%s follows its group, set to When ready with Out of fights: it should stay up. Just watch.",
		act = function()
			local db, id = ns.db, run.spell
			OwnReady(false)
			db.cooldownReadyOnly[id], db.cooldownEarlyOn[id], db.cooldownReadyAnyTime[id] = nil, nil, nil
			db.cooldownGroupDefaults[run.group] = db.cooldownGroupDefaults[run.group] or {}
			local group = db.cooldownGroupDefaults[run.group]
			group.mode, group.anyTime, group.power, group.early = "ready", true, nil, nil
			ns.readyPace.due = true
			return "group " .. run.group .. " When ready, out of fights on"
		end,
		after = function() return Look("shown") end },
	{ key = "lineOn", say = "%s gets a line 1, Always | Anywhere, over its own When ready: it should show. Just watch.",
		act = function()
			Line("any")
			return "line Always anywhere, own When ready out of fights off"
		end,
		after = function() return Look("shown") end },
	{ key = "lineOff", say = "The line is for another place than here, so its own dropdown decides: %s fades. Just watch.",
		act = function()
			local now = PlaceNow()
			Line(now == "city" and "raid" or "city")
			return "line Always for another place than " .. tostring(now)
		end,
		after = function() return Look("faded") end },
	{ key = "page", say = "The Cooldown Manager page opens on the spell icons, %s on When ready with Out of " ..
		"fights. Just watch: a screenshot of the columns.",
		act = function()
			OwnReady(true)
			if InCombatLockdown() then return "in a fight: not opened" end
			local ok, err = pcall(ns.OpenOptionsAt, "Cooldown Manager", nil, "cooldownSmartDefaults")
			return ok and "page opened" or ("couldn't open: " .. tostring(err))
		end,
		after = function()
			local panel = SettingsPanel or InterfaceOptionsFrame
			local ok, text = Look("shown")
			return ok and panel and panel:IsShown() and true or false,
				"settings open " .. tostring(panel and panel:IsShown()) .. "; " .. text
		end },
	{ key = "cast", say = "CAST %s NOW (Out of fights stays on): while it recharges its icon should fade.",
		act = function() OwnReady(true) return "waiting for your cast" end,
		cast = true,
		after = function()
			-- (Whether the cast was seen: the last few casts' spell IDs.)
			local casts = {}
			for _, cast in ipairs(ns.recentCasts or {}) do
				casts[#casts + 1] = ("%s %.0fs ago"):format(tostring(cast.id), GetTime() - (cast.at or 0))
			end
			local ok, text = Look("faded")
			return ok, text .. "; last casts: " .. (#casts > 0 and table.concat(casts, ", ") or "none")
		end },
}

local function Step(spec)
	return function(r)
		if not Ready(r) then return r:Skip("no spell to test with") end
		if not spec.cast then r:Prompt(spec.say:format(run.name), nil, WAIT + STEP, nil, true) end
		r:Sleep(WAIT)
		local okAct, acted = pcall(spec.act)
		r:Log(okAct and tostring(acted) or ("error: " .. tostring(acted)))
		if spec.cast then
			-- (Your cast: its icon starts recharging.)
			r:WaitFor(spec.say:format(run.name), { events = { "UNIT_SPELLCAST_SUCCEEDED" },
				filter = function(_, unit) return unit == "player" end })
		end
		r:Sleep(STEP)
		-- (Read first, then the shot: the box hides for it.)
		local okAfter, pass, text = pcall(spec.after)
		if okAfter then r:Verdict(pass, spec.key .. ": " .. tostring(text)) else r:Fail(spec.key .. ": error " .. tostring(pass)) end
		if ns.PadTestBoxHide then ns.PadTestBoxHide() end
		r:Shot(spec.key)
		if ns.padTestBox then ns.padTestBox:Show() end
	end
end

local steps = {}
for i, spec in ipairs(STEPS) do
	steps[i] = { key = spec.key, title = spec.say:format("the spell"):match("^[^:]+"), run = Step(spec) }
end

ns.TestKit.Define({
	name = "anytime",
	key = "anyTime",
	title = "Out of fights",
	about = "the Cooldown Manager's When ready > Out of fights tick, step by step (words after the steps: a spell's name)",
	needs = "Out of a fight, the Cooldown Manager page on, a spell with a 20 s+ cooldown ready in your Essential or Utility bar",
	settings = KEYS,
	files = { "Frames.lua", "UI/CooldownGrid.lua", "UI/CooldownRules.lua" },
	putBack = function()
		run = nil
		return PutBack()
	end,
	steps = steps,
})
