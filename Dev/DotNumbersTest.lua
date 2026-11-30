-- /cine debug dotnumbers: one run checking whether the Cooldown Manager
-- page's "Use the spell's cooldown, not its buff" takes the countdown
-- numbers off a DoT's icon in the Essential bar (a player's report
-- 2026-11-20: Corruption, Bane of Agony and Siphon Life showed no numbers,
-- with Numbers on Game's option (on)). A DoT has no cooldown of its own, so
-- swapping its debuff's timer for the spell's cooldown may leave nothing.
-- It sets itself up (the page and its switches on, the game's Show Numbers
-- for Cooldowns on, the Essential bar's Numbers on Game's option; CineMode
-- the kit's), then rounds, each waiting (no time limit) for you to cast (and
-- for a DoT, its icon to show its debuff). Each logs the round's icons (aura
-- or not, the sweep, the countdown text's visibility, width, font, color,
-- levels) with a screenshot. The text is secret in fights, so the
-- screenshots say whether a number drew (a first version counted a secret
-- text as drawn: wrong). Everything is put back at the end, and at the next
-- login if a /reload cuts it short (the kit's putBack).
-- A kit test (Dev/TestKit.lua), its steps:
--   1 setup  the switches on, the DoTs in your Essential bar found (none:
--            FAIL, add Corruption to it in the game's Cooldown Settings)
--   2 on     DoT, Use the spell's cooldown, not its buff: On
--   3 off    DoT, Use the spell's cooldown, not its buff: Off
--   4 judge  PASS when no DoT's icon was swapped for its spell's cooldown
-- Into CinematicDB.dotNumbersLog (the kit's). Dev copy only (CinematicDev.toc).
local ADDON_NAME, ns = ...

local AFTER = 2.5 -- seconds after the DoT shows before it's read (the game sets the icon)

local run -- { dots, cooldownSpell, cooldownName, castAt, round, swapped, casts }

local function Secret(value)
	return issecretvalue and issecretvalue(value) or false
end
local function Show(value)
	if Secret(value) then return "secret" end
	return tostring(value)
end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for k, v in pairs(value) do copy[k] = Copy(v) end
	return copy
end
local function SpellName(id)
	local GetName = (C_Spell and C_Spell.GetSpellName) or function(spell) return (GetSpellInfo(spell)) end
	local ok, name = pcall(GetName, id)
	return ok and type(name) == "string" and not Secret(name) and name or ("spell " .. tostring(id))
end

-- What's kept to put back: the row settings, the old page keys, the page
-- switches the test turned on, and the game's option.
local KEYS = { "handleCooldowns", "cooldownRowSettings", "cooldownFollowNumbers", "cooldownShowNumbers", "cooldownSpellNotBuff" }
local function Keep(switches)
	local kept = { db = {}, switches = switches }
	for _, key in ipairs(KEYS) do kept.db[key] = Copy(ns.db[key]) end
	local ok, value = pcall(GetCVar, "countdownForCooldowns")
	kept.cvar = ok and value or nil
	CinematicDB.dotNumbersPending = kept
end
local function PutBack()
	local kept = CinematicDB.dotNumbersPending
	if type(kept) ~= "table" then return "nothing to put back" end
	for _, key in ipairs(KEYS) do ns.db[key] = Copy(kept.db[key]) end
	for _, key in ipairs(kept.switches or {}) do ns.db[key] = false end
	if kept.cvar ~= nil then pcall(SetCVar, "countdownForCooldowns", kept.cvar) end
	CinematicDB.dotNumbersPending = nil
	if ns.ApplyCooldownNumbers then pcall(ns.ApplyCooldownNumbers) end
	if ns.readyPace then ns.readyPace.due = true end
	return "your Cooldown Manager settings put back"
end

-- The page's switch and every switch above it on (each one turned on is
-- listed, to turn off again at the end).
local function SwitchesOn()
	local turned = {}
	local switch = "handleCooldowns"
	while switch do
		if ns.db[switch] == false then
			ns.db[switch] = true
			turned[#turned + 1] = switch
		end
		switch = ns.PageSwitchOf(switch)
	end
	return turned
end

-- The Essential bar's spells with no cooldown of their own (DoTs and the like).
local function FindDots()
	local dots, names, all = {}, {}, {}
	for _, spell in ipairs(ns.CooldownManagerSpells()) do
		if spell.group == "essential" then
			local name = SpellName(spell.id)
			all[#all + 1] = name
			local base = GetSpellBaseCooldown and GetSpellBaseCooldown(spell.id)
			if type(base) == "number" and not Secret(base) and base == 0 then
				dots[spell.id] = true
				names[#names + 1] = ("%s %d"):format(name, spell.id)
			end
		end
	end
	return dots, names, all
end

local function ShowsAura(icon)
	local fromAura = icon.wasSetFromAura
	if Secret(fromAura) then return type(icon.auraInstanceID) == "number" or Secret(icon.auraInstanceID) end
	return fromAura == true
end

-- A spell in the Essential or Utility bar with a cooldown of its own
-- (5 sec or more), for a round that checks numbers on a plain cooldown.
local function FindCooldownSpell()
	for _, spell in ipairs(ns.CooldownManagerSpells()) do
		if spell.group == "essential" or spell.group == "utility" then
			local base = GetSpellBaseCooldown and GetSpellBaseCooldown(spell.id)
			if type(base) == "number" and not Secret(base) and base >= 5000 then
				return spell.id, spell.group
			end
		end
	end
end

local VIEWER_GROUP = { EssentialCooldownViewer = "essential", UtilityCooldownViewer = "utility" }

-- (A method's results shown: "secret", the value, or "error"; "-" when it has none.)
local function Ask(object, method, ...)
	if type(object) ~= "table" or type(object[method]) ~= "function" then return "-" end
	local results = { pcall(object[method], object, ...) }
	if not results[1] then return "error" end
	local parts = {}
	for i = 2, #results do
		local value = results[i]
		parts[#parts + 1] = type(value) == "number" and not Secret(value) and ("%.2f"):format(value) or Show(value)
	end
	return table.concat(parts, "/")
end

-- The round's icons now (the DoTs): lines with everything that decides
-- whether the countdown draws, and whether any shows its debuff.
local function Look(wanted)
	local lines, anyAura, count = {}, false, 0
	ns.EachCooldownIcon(function(icon, id, bar)
		local group = VIEWER_GROUP[bar]
		local base = ns.BaseSpell and ns.BaseSpell(id) or id
		if not group or not (wanted[base] or wanted[id]) then return end
		count = count + 1
		anyAura = anyAura or ShowsAura(icon)
		local cd = icon.Cooldown
		local font
		if type(cd) == "table" and cd.GetCountdownFontString then
			local ok, value = pcall(cd.GetCountdownFontString, cd)
			font = ok and value or nil
		end
		lines[#lines + 1] = ("%s %d (%s): up %s alpha %s, from aura %s, aura id %s, picture %s"):format(
			SpellName(id), id, group, Ask(icon, "IsShown"), Ask(icon, "GetEffectiveAlpha"),
			Show(icon.wasSetFromAura), Show(icon.auraInstanceID), Ask(icon.Icon, "GetTexture"))
		-- (What makes it round: masks on its picture, and how many of its own textures have one.)
		local masked, textures = 0, 0
		for _, region in ipairs({ icon:GetRegions() }) do
			if region.GetObjectType and region:GetObjectType() == "Texture" then
				textures = textures + 1
				local ok, n = pcall(region.GetNumMaskTextures, region)
				if ok and type(n) == "number" and n > 0 then masked = masked + 1 end
			end
		end
		lines[#lines + 1] = ("  shape: picture masks %s, crop %s, its textures masked %d of %d, swipe round %s"):format(
			Ask(icon.Icon, "GetNumMaskTextures"), Ask(icon.Icon, "GetTexCoord"), masked, textures,
			tostring(ns.CooldownSwipeTexture and ns.CooldownSwipeTexture() ~= nil))
		lines[#lines + 1] = ("  sweep: shown %s visible %s alpha %s level %s (icon %s), times %s, draw swipe %s, " ..
			"paused %s, numbers hidden %s"):format(Ask(cd, "IsShown"), Ask(cd, "IsVisible"),
			Ask(cd, "GetEffectiveAlpha"), Ask(cd, "GetFrameLevel"), Ask(icon, "GetFrameLevel"),
			Ask(cd, "GetCooldownTimes"), Ask(cd, "GetDrawSwipe"), Ask(cd, "IsPaused"),
			Ask(cd, "GetHideCountdownNumbers"))
		lines[#lines + 1] = ("  countdown text: %s, shown %s visible %s alpha %s, width %s, font %s, color %s, " ..
			"layer %s | row numbers %s, not buff %s, swapped %s"):format(font and "found" or "none",
			Ask(font, "IsShown"), Ask(font, "IsVisible"), Ask(font, "GetEffectiveAlpha"), Ask(font, "GetStringWidth"),
			Ask(font, "GetFont"), Ask(font, "GetTextColor"), Ask(font, "GetDrawLayer"),
			tostring(ns.CooldownRowSetting("numbers", id, group)), tostring(ns.CooldownRowSetting("notBuff", id, group)),
			tostring(ns.CooldownNoBuffOn(id, group)))
		-- (The fix: a DoT has no cooldown of its own, so it's never swapped.)
		if ns.CooldownNoBuffOn(id, group) then run.swapped = true end
	end, true)
	return lines, anyAura, count
end

-- Each round: what it sets, what it asks; its icons are read once a cast of
-- yours shows a DoT's debuff on its icon. (Found with these, 2026-11-20,
-- kept for later: a square round, a plain cooldown round, a page-off round.
-- Now the fix's check: on vs off.)
local ROUNDS = {
	{ key = "on", notBuff = true, say = "Use the spell's cooldown, not its buff is ON. " ..
		"Put CORRUPTION (or another DoT) on a target dummy or a mob with lots of health." },
	{ key = "off", notBuff = false, say = "Use the spell's cooldown, not its buff is OFF. " ..
		"Cast your DoT again (refresh it or put it on another target)." },
}

-- Step 1: set up, the DoTs found. (A later step run alone sets up too.)
local function Setup(r)
	if run ~= nil then return run end -- (false: tried this run, not set up)
	local switches = SwitchesOn()
	local dots, names, all = FindDots()
	if #names == 0 then
		run = false
		for _, key in ipairs(switches) do ns.db[key] = false end
		r:Fail(("no spell without a cooldown in your Essential bar (in it: %s): add Corruption to it in the game's " ..
			"Cooldown Settings, then run it again"):format(#all > 0 and table.concat(all, ", ") or "nothing"))
		return nil
	end
	run = { dots = dots }
	run.cooldownSpell = FindCooldownSpell()
	run.cooldownName = run.cooldownSpell and SpellName(run.cooldownSpell)
	Keep(switches)
	r:Keep("pending", true)
	pcall(SetCVar, "countdownForCooldowns", "1")
	r:Log(("start: %s (game %s), version %s, DoTs in Essential: %s; switches turned on: %s; " ..
		"cooldown spell %s; handled %s, page on %s, CDM shown %s"):format(ns.isRetail and "retail" or "Forever",
		tostring((select(4, GetBuildInfo()))), tostring(select(2, pcall(C_AddOns.GetAddOnMetadata, ADDON_NAME, "Version"))),
		table.concat(names, ", "), #switches > 0 and table.concat(switches, ", ") or "none",
		run.cooldownSpell and ("%s %d"):format(run.cooldownName, run.cooldownSpell) or "none",
		tostring(ns.GroupHandled("cooldowns")),
		tostring(ns.PageOn("handleCooldowns")), tostring(ns.CooldownViewersShown and ns.CooldownViewersShown())))
	-- (Your casts, secret IDs in fights or not: any one counts. A DoT round:
	-- one of the DoTs' own casts, when the ID can be read. A Shadow Bolt read
	-- the page-off round with the debuff gone, 2026-11-20.)
	run.casts = CreateFrame("Frame")
	run.casts:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	run.casts:SetScript("OnEvent", function(_, _, _, _, spellID)
		if not (run and run.round) or run.castAt then return end
		if not Secret(spellID) and not (run.dots[spellID] or run.dots[ns.BaseSpell and ns.BaseSpell(spellID) or spellID]) then
			return
		end
		run.castAt = GetTime()
		r:Log("cast " .. Show(spellID))
	end)
	return run
end

local function Round(round)
	return function(r)
		if not Setup(r) then return r:Skip("not set up: no DoT in your Essential bar") end
		run.round, run.castAt = round, nil
		ns.db.handleCooldowns = true
		ns.SetCooldownRow("essential", "notBuff", round.notBuff)
		ns.SetCooldownRow("essential", "numbers", "game")
		ns.SetCooldownRow("utility", "numbers", "game")
		-- (The round's spells' own rows follow their bar for this.)
		for id in pairs(run.dots) do
			ns.SetCooldownRow(id, "notBuff", nil)
			ns.SetCooldownRow(id, "numbers", nil)
		end
		if run.cooldownSpell then ns.SetCooldownRow(run.cooldownSpell, "numbers", nil) end
		if ns.ApplyCooldownNumbers then pcall(ns.ApplyCooldownNumbers) end
		if ns.ApplyCooldownKeybinds then pcall(ns.ApplyCooldownKeybinds) end
		ns.readyPace.due = true
		r:Log(("round %s: not buff %s, page on %s (in combat %s)"):format(round.key, tostring(round.notBuff),
			tostring(ns.PageOn("handleCooldowns")), tostring(InCombatLockdown())))
		-- (A cast of yours since the round started, and its debuff on its icon.)
		r:WaitFor(round.say, { check = function()
			if not run.castAt then return false end
			local _, anyAura = Look(run.dots)
			return anyAura
		end })
		r:Log("seen: reading in a moment")
		r:Sleep(AFTER)
		local lines, _, count = Look(run.dots)
		r:Log(("%d icon(s), CVar countdownForCooldowns %s, in combat %s, CineMode %s, round icons %s:"):format(count,
			tostring(GetCVar("countdownForCooldowns")), tostring(InCombatLockdown()), tostring(ns.lastCinematic),
			tostring(ns.CooldownRoundArt and ns.CooldownRoundArt() ~= nil)))
		for _, line in ipairs(lines) do r:Log("  " .. line) end
		-- (The box out of the shot: it sits over the bars.)
		if ns.PadTestBoxHide then ns.PadTestBoxHide() end
		r:Shot("round " .. round.key, { behind = _G.EssentialCooldownViewer })
		if ns.padTestBox then ns.padTestBox:Show() end
		run.round = nil
	end
end

local function Judge(r)
	if not run then return r:Skip("no round ran") end
	r:Verdict(not run.swapped, (run.swapped and "a DoT's icon was still swapped for its spell's cooldown"
		or "no DoT's icon swapped for its spell's cooldown, even with the setting on")
		.. "; the countdown text is secret, so the screenshots (round on and off, the DoT icons that show the "
		.. "debuff) show whether a number drew: both should")
end

ns.TestKit.Define({
	name = "dotnumbers",
	key = "dotNumbers",
	title = "DoT numbers",
	about = "whether \"Use the spell's cooldown, not its buff\" hides a DoT's countdown numbers",
	needs = "A DoT in your Essential bar (Corruption), a target dummy or a mob with lots of health",
	settings = KEYS,
	cvars = { "countdownForCooldowns" },
	files = { "Frames.lua", "UI/CooldownGrid.lua" },
	putBack = function()
		if run and run.casts then run.casts:UnregisterAllEvents() end
		run = nil
		return PutBack()
	end,
	steps = {
		{ key = "setup", title = "the page and its switches on, your DoTs found", handsOff = true, seconds = 1,
			run = function(r) if Setup(r) then r:Pass("set up: DoTs found in your Essential bar") end end },
		{ key = "on", title = "your DoT, Use the spell's cooldown, not its buff ON", run = Round(ROUNDS[1]) },
		{ key = "off", title = "your DoT, Use the spell's cooldown, not its buff OFF", run = Round(ROUNDS[2]) },
		{ key = "judge", title = "no DoT swapped for its spell's cooldown", handsOff = true, seconds = 1, run = Judge },
	},
})
