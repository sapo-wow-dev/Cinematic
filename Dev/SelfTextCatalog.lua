-- /cine debug selftextall: every kind of combat text message about you the
-- game can show (Tools/self-combat-text-plan.md, 2026-11-20), collected
-- while you play. The first probe (/cine debug selftext) saw only DAMAGE,
-- SPELL_MISS and ENERGIZE; the page needs every kind, its look and what
-- comes with it. While it runs:
--   - every "Text on Me" setting of the game's is on (put back at the end),
--     so no kind is held back; CineMode off
--   - each COMBAT_TEXT_UPDATE: its kind, what GetCurrentEventInfo gives
--     (each value plain / secret, and its type), the UNIT_COMBAT on you in
--     the same instant (action, flag), and the color the game drew it in
--   - a message the game draws with no event (Low Health, Low Mana): caught
--     by its color with no event, logged as "no event"
--   - the first of each kind: a screenshot
--   - a kind not on the list: logged as NEW, screenshot too
-- The big box keeps the count and what to try next for the kinds still
-- missing. Kept across runs (CinematicDB.selfTextCatalog: run it on more
-- characters and classes and it adds up). A kit test (Dev/TestKit.lua), one
-- step:
--   1 collect  all of the above while you play, till you click Finish (or
--              Stop, or a /reload ends it): then the summary (seen, missing,
--              new) and a PASS with the counts.
-- The settings back at the end (the kit's putBack, at the next login after
-- a /reload or a crash); CineMode the kit's. Log: CinematicDB.selfTextAllLog
-- (the kit's). Dev copy only.
local _, ns = ...

-- The kinds, by group, with what to do to get them.
local GROUPS = {
	{ "Hits on you", "let a mob hit you", { "DAMAGE", "DAMAGE_CRIT", "SPLIT_DAMAGE" } },
	{ "Spells on you", "fight a caster; get a damage-over-time on you",
		{ "SPELL_DAMAGE", "SPELL_DAMAGE_CRIT", "PERIODIC_DAMAGE", "DAMAGE_SHIELD" } },
	{ "Missed you", "fight in melee (dodge, parry, block...)",
		{ "MISS", "DODGE", "PARRY", "BLOCK", "DEFLECT", "EVADE", "IMMUNE", "REFLECT", "RESIST", "ABSORB" } },
	{ "Spells missed you", "fight a caster (resists, absorbs...)",
		{ "SPELL_MISS", "SPELL_DODGE", "SPELL_PARRY", "SPELL_BLOCK", "SPELL_DEFLECT", "SPELL_EVADE", "SPELL_IMMUNE",
			"SPELL_REFLECT", "SPELL_RESIST", "SPELL_ABSORB", "PROC_RESISTED" } },
	{ "Heals", "heal yourself, a heal over time, a potion, food",
		{ "HEAL", "HEAL_CRIT", "PERIODIC_HEAL", "PERIODIC_HEAL_CRIT" } },
	{ "Shields", "a shield on you (Power Word: Shield, Ice Barrier...)",
		{ "ABSORB_ADDED", "HEAL_ABSORB", "HEAL_CRIT_ABSORB", "PERIODIC_HEAL_ABSORB" } },
	{ "Power", "gain mana/rage/energy, combo points",
		{ "ENERGIZE", "PERIODIC_ENERGIZE", "COMBO_POINTS", "RUNE" } },
	{ "Auras", "gain a buff, let it end; get a debuff",
		{ "SPELL_AURA_START", "SPELL_AURA_END", "SPELL_AURA_START_HARMFUL", "SPELL_AURA_END_HARMFUL" } },
	{ "Alerts", "a proc or reactive skill (Overpower, Revenge...)", { "SPELL_ACTIVE", "SPELL_CAST" } },
	{ "Combat", "start and end a fight", { "ENTERING_COMBAT", "LEAVING_COMBAT" } },
	{ "Rewards", "kill for reputation or honor", { "FACTION", "HONOR_GAINED" } },
	{ "Low", "drop under ~20% health or mana", { "no event" } },
}
local KNOWN = {}
for _, group in ipairs(GROUPS) do for _, kind in ipairs(group[3]) do KNOWN[kind] = group end end

-- The game's "Text on Me" settings (and the rest of its self text ones),
-- on for the run.
local CVARS = { "enableFloatingCombatText", "floatingCombatTextAuras_v2", "floatingCombatTextAuraFade_v2",
	"floatingCombatTextCombatState_v2", "floatingCombatTextComboPoints_v2", "floatingCombatTextDamageReduction_v2",
	"floatingCombatTextDodgeParryMiss_v2", "floatingCombatTextEnergyGains_v2", "floatingCombatTextFriendlyHealers_v2",
	"floatingCombatTextHonorGains_v2", "floatingCombatTextLowManaHealth_v2", "floatingCombatTextPeriodicEnergyGains_v2",
	"floatingCombatTextReactives_v2", "floatingCombatTextRepChanges_v2", "floatingCombatTextSpellMechanics_v2",
	"floatingCombatTextSpellMechanicsOther_v2", "floatingCombatTextCombatHealingAbsorbSelf_v2" }

local SAME = 0.05     -- seconds: an event, a hit and a color this close are one message
local SETTLE = 0.25   -- seconds before a color with no event counts as "no event"
local KEEP = 3        -- messages logged in full per kind

local run
local hooked = {}

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Say(text)
	if run and run.r then run.r:Log(("%.1f %s"):format(GetTime() - run.at, text)) end
end
local function T(v)
	if Secret(v) then return "secret" end
	if type(v) == "number" then return ("%.2f"):format(v) end
	return tostring(v)
end
-- One value's shape: "nil", "secret number", "plain string 'x'".
local function Shape(v)
	if v == nil then return "nil" end
	local ok, kind = pcall(type, v)
	kind = ok and kind or "?"
	if Secret(v) then return "secret " .. kind end
	return ("plain %s %s"):format(kind, T(v))
end
local function Catalog()
	CinematicDB.selfTextCatalog = CinematicDB.selfTextCatalog or {}
	return CinematicDB.selfTextCatalog
end
local function Seen(kind) return Catalog()[kind] ~= nil end
local function Counts()
	local seen, all = 0, 0
	for kind in pairs(KNOWN) do
		all = all + 1
		if Seen(kind) then seen = seen + 1 end
	end
	return seen, all
end
local function Shot(what)
	local ok = pcall(function() Screenshot() end)
	Say(("screenshot %s at %s%s"):format(what, date("%m%d%y_%H%M%S"), ok and "" or " (failed)"))
end

-- Groups with at least one kind seen: done (the rest of a group takes its
-- look, 2026-11-20, user: categories, not every kind). The box asks only for
-- groups with none, so nothing already had is asked for again.
local function GroupsDone()
	local done, open = 0, {}
	for _, group in ipairs(GROUPS) do
		local any = false
		for _, kind in ipairs(group[3]) do if Seen(kind) then any = true break end end
		if any then done = done + 1 else open[#open + 1] = group end
	end
	return done, open
end

-- The counts and what to try next, under the kit's box (and in the log
-- when they change).
local function ShowBox()
	if not run then return end
	local seen, all = Counts()
	local done, open = GroupsDone()
	local new = run.newCount > 0 and (" (+%d new kinds)"):format(run.newCount) or ""
	local names = {}
	for i = 2, #open do names[#names + 1] = open[i][1] end
	local text = ("%d of %d groups (%d of %d kinds%s). Try next: %s\nstill none: %s\nClick Finish below when you're done.")
		:format(done, #GROUPS, seen, all, new, open[1] and ("%s: %s"):format(open[1][1], open[1][2])
			or "every group seen! Rare kinds still count.", #names > 0 and table.concat(names, ", ") or "-")
	if text == run.box then return end
	run.box = text
	Say("box: " .. text:gsub("\n", " | "))
	local box = ns.padTestBox
	if box and box.sub and box:IsShown() then
		box.sub:SetText(text)
		if box.Fit then box:Fit() end
	end
end

-- The first probe's kinds (/cine debug selftext, its log), into the catalog
-- once: kind and info shape (no color or hit was matched there).
local function FromFirstProbe()
	local catalog, added = Catalog(), {}
	for _, line in ipairs(CinematicDB.selfTextLog or {}) do
		local kind, shape = line:match("COMBAT_TEXT_UPDATE (%S+) | info (.*)$")
		if kind and not catalog[kind] then
			-- (Its shape as this one writes it: "secret" values, trailing nils off.)
			shape = shape:gsub("secret", "secret ?")
			local cut
			repeat shape, cut = shape:gsub(", nil$", "") until cut == 0
			catalog[kind] = { count = 1, shapes = { [shape] = true }, colors = {}, actions = {}, from = "selftext" }
			added[#added + 1] = kind
		end
	end
	return added
end

-- A message: an event's kind (or "no event"), what came with it.
local function Record(kind, message)
	local catalog = Catalog()
	local entry = catalog[kind]
	local first = entry == nil
	if first then
		entry = { count = 0, shapes = {}, colors = {}, actions = {} }
		catalog[kind] = entry
	end
	entry.count = entry.count + 1
	entry.shapes[message.shape or "-"] = true
	if message.color then entry.colors[message.color] = true end
	if message.action then entry.actions[message.action] = true end
	entry.drawn = entry.drawn or { yes = 0, no = 0 }
	local drawnKey = message.drawn and "yes" or "no"
	entry.drawn[drawnKey] = entry.drawn[drawnKey] + 1
	entry.withs = entry.withs or {}
	if message.with then entry.withs[message.with] = true end
	if not KNOWN[kind] and first then
		run.newCount = run.newCount + 1
		Say("NEW kind: " .. kind)
	end
	local seenRun = (run.counts[kind] or 0) + 1
	run.counts[kind] = seenRun
	if seenRun <= KEEP then
		Say(("%s #%d: info %s | drawn %s, color %s | your hit %s | with %s | in combat %s"):format(kind, entry.count,
			message.shape or "-", message.drawn and "yes" or "NO", message.color or "-", message.action or "none",
			message.with or "nothing", tostring(InCombatLockdown())))
	end
	if first and not run.ending then
		local name = kind
		C_Timer.After(0.3, function() if run then Shot("first " .. name) end end)
	end
	ShowBox()
end

-- A drawn text's color, read once it settled (plain on Forever, run 1).
local function ColorOf(region)
	local ok, r, g, b = pcall(region.GetTextColor, region)
	if not ok then return "error" end
	if Secret(r) or Secret(g) or Secret(b) then return "secret" end
	return ("%.2f %.2f %.2f"):format(tonumber(r) or -1, tonumber(g) or -1, tonumber(b) or -1)
end
-- What else happened in that instant (your power's type, your health, a
-- fight starting or ending): tells combo points from mana, Low Health from
-- Low Mana, +Combat from -Combat.
local function With(at)
	local seen, list = {}, {}
	for _, ctx in ipairs(run.ctx) do
		if math.abs(ctx.at - at) <= SAME and not seen[ctx.text] then
			seen[ctx.text] = true
			list[#list + 1] = ctx.text
		end
	end
	table.sort(list)
	return #list > 0 and table.concat(list, " + ") or nil
end

-- Messages waiting a moment for their drawn text and hit to come in.
-- all: settle everything now (the run ending).
local function Match(all)
	if not run then return end
	local now = GetTime()
	local function Settled(at) return all or now - at >= SETTLE end
	-- (Each drawn text to the event of the same instant; one with none, settled: "no event".)
	for i = #run.drawn, 1, -1 do
		local drawn = run.drawn[i]
		local owner
		for _, message in ipairs(run.pending) do
			if not message.drawn and math.abs(message.at - drawn.at) <= SAME then owner = message break end
		end
		if owner then
			owner.drawn, owner.region = true, drawn.region
			table.remove(run.drawn, i)
		elseif Settled(drawn.at) then
			table.remove(run.drawn, i)
			Record("no event", { shape = "-", drawn = true, color = ColorOf(drawn.region), with = With(drawn.at) })
		end
	end
	for i = #run.hits, 1, -1 do
		local hit = run.hits[i]
		for _, message in ipairs(run.pending) do
			if not message.action and math.abs(message.at - hit.at) <= SAME then
				message.action = hit.text
				table.remove(run.hits, i)
				break
			end
		end
		if run.hits[i] == hit and Settled(hit.at) then table.remove(run.hits, i) end
	end
	for i = #run.pending, 1, -1 do
		local message = run.pending[i]
		if Settled(message.at) then
			table.remove(run.pending, i)
			if message.region then message.color = ColorOf(message.region) end
			message.with = With(message.at)
			Record(message.kind, message)
		end
	end
	-- (Old context gone.)
	for i = #run.ctx, 1, -1 do
		if now - run.ctx[i].at > 1 then table.remove(run.ctx, i) end
	end
end

local function HookTexts()
	local frame = _G.CombatText
	if type(frame) ~= "table" or not frame.GetRegions then return end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "FontString" and not hooked[region] then
			hooked[region] = true
			-- (Every message the game draws gets its text set, whatever its
			-- color: drawn or not. Its color is read once settled.)
			hooksecurefunc(region, "SetText", function(self)
				if run then run.drawn[#run.drawn + 1] = { at = GetTime(), region = self } end
			end)
		end
	end
end

local CONTEXT = { PLAYER_REGEN_DISABLED = "fight start", PLAYER_REGEN_ENABLED = "fight end", UNIT_HEALTH = "health" }
local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function(_, event, ...)
	if not run then return end
	if event == "COMBAT_TEXT_UPDATE" then
		local kind = ...
		kind = Secret(kind) and "secret kind" or tostring(kind)
		local values = { pcall(C_CombatText.GetCurrentEventInfo) }
		local shape
		if values[1] then
			local parts = {}
			for i = 2, 7 do parts[#parts + 1] = Shape(values[i]) end
			-- (Trailing nils trimmed.)
			while #parts > 1 and parts[#parts] == "nil" do parts[#parts] = nil end
			shape = table.concat(parts, ", ")
		else
			shape = "error " .. T(values[2])
		end
		run.pending[#run.pending + 1] = { at = GetTime(), kind = kind, shape = shape }
		HookTexts()
	elseif event == "UNIT_COMBAT" then
		local _, action, flag = ...
		run.hits[#run.hits + 1] = { at = GetTime(), text = ("%s %s"):format(T(action), T(flag)) }
	elseif event == "UNIT_POWER_UPDATE" then
		local _, power = ...
		run.ctx[#run.ctx + 1] = { at = GetTime(), text = "power " .. T(power) }
	else
		run.ctx[#run.ctx + 1] = { at = GetTime(), text = CONTEXT[event] or event }
	end
end)

-- What a run changed is kept as it starts (the kit's undo, r:Keep), so a
-- /reload, a logout or a crash mid-run still gets it all put back (the
-- first catalog run was ended by a /reload and left the game's Text on Me
-- settings on, 2026-11-20).
local function PutBack(extra)
	local back = {}
	for key, value in pairs(extra or {}) do
		local name = type(key) == "string" and key:match("^cvar:(.+)$")
		if name then
			pcall(SetCVar, name, value)
			back[#back + 1] = name
		end
	end
	table.sort(back)
	return #back > 0 and ("Text on Me settings put back: " .. table.concat(back, " ")) or "no Text on Me settings to put back"
end

local function Summary()
	local catalog = Catalog()
	local function List(set)
		local list = {}
		for key in pairs(set or {}) do list[#list + 1] = key end
		table.sort(list)
		return #list > 0 and table.concat(list, " / ") or "none"
	end
	Say("=== summary (all runs) ===")
	for _, group in ipairs(GROUPS) do
		local have, lack = {}, {}
		for _, kind in ipairs(group[3]) do
			local entry = catalog[kind]
			if entry then
				local drawn = entry.drawn and ("%d yes %d no"):format(entry.drawn.yes, entry.drawn.no) or "?"
				have[#have + 1] = ("%s x%d [info %s | drawn %s | color %s | hit %s | with %s]"):format(kind, entry.count,
					List(entry.shapes), drawn, List(entry.colors), List(entry.actions), List(entry.withs))
			else
				lack[#lack + 1] = kind
			end
		end
		Say(("%s %s: missing %s"):format(#have > 0 and "[done]" or "[NONE]", group[1],
			#lack > 0 and table.concat(lack, ", ") or "none"))
		for _, line in ipairs(have) do Say("  " .. line) end
	end
	for kind, entry in pairs(catalog) do
		if not KNOWN[kind] then Say(("NEW %s x%d"):format(kind, entry.count)) end
	end
	local seen, all = Counts()
	Say(("seen %d of %d groups, %d of %d known kinds"):format((GroupsDone()), #GROUPS, seen, all))
	return seen, all
end

-- The end: every message still waiting settled, the watch off, the summary.
-- why: how it ended (Finish, Stop, a /reload or logout). Returns the counts.
local function End(why)
	if not run then return end
	run.ending = true
	Match(true)
	if run.ticker then run.ticker:Cancel() end
	watcher:UnregisterAllEvents()
	Say("ended: " .. why)
	local seen, all = Summary()
	Say("done")
	run = nil
	return seen, all
end

-- (A /reload or logout mid-run: the summary still written; the settings
-- the kit's putBack at the next login.)
local ender = CreateFrame("Frame")
ender:RegisterEvent("PLAYER_LOGOUT")
ender:SetScript("OnEvent", function()
	if run then pcall(End, "a /reload or logout (settings put back at the next login)") end
end)

-- The one step: the watch on till you click Finish.
local function Collect(r)
	ns.debugNoCopyWindow = true
	run = { r = r, at = GetTime(), pending = {}, drawn = {}, hits = {}, ctx = {}, counts = {}, newCount = 0 }
	local added = FromFirstProbe()
	local seen, all = Counts()
	local done = GroupsDone()
	if #added > 0 then Say("from the first probe's log: " .. table.concat(added, " ")) end
	Say(("groups seen before %d of %d"):format(done, #GROUPS))
	Say(("start: %s (game %s), class %s, level %s, kinds seen before %d of %d"):format(
		ns.isRetail and "retail" or "Forever", tostring((select(4, GetBuildInfo()))), tostring(select(2, UnitClass("player"))),
		tostring(UnitLevel("player")), seen, all))
	local turned = {}
	for _, name in ipairs(CVARS) do
		local ok, value = pcall(GetCVar, name)
		if ok and value ~= nil and value ~= "1" then
			r:Keep("cvar:" .. name, value)
			pcall(SetCVar, name, "1")
			turned[#turned + 1] = name
		end
	end
	Say("turned on for the run: " .. (#turned > 0 and table.concat(turned, " ") or "none"))
	HookTexts()
	watcher:RegisterEvent("COMBAT_TEXT_UPDATE")
	watcher:RegisterUnitEvent("UNIT_COMBAT", "player")
	watcher:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
	watcher:RegisterUnitEvent("UNIT_HEALTH", "player")
	watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	run.ticker = C_Timer.NewTicker(0.1, function()
		local ok, err = pcall(Match)
		if not ok and run then Say("error: " .. tostring(err)) end
	end)
	-- (The box first, the counts under it, then the wait for your Finish.)
	r:Prompt("Play as normal: every combat text message about you is recorded.", nil, nil, { "Finish" })
	ShowBox()
	r:WaitFor(nil, { buttons = { "Finish" } })
	local seenAll, known = End("you clicked Finish")
	r:Pass(("catalog: %d of %d groups, %d of %d known kinds seen (all runs)"):format((GroupsDone()), #GROUPS,
		seenAll or 0, known or 0))
end

ns.TestKit.Define({
	name = "selftextall",
	key = "selfTextAll",
	title = "Combat text catalog",
	about = "every kind of combat text message about you, collected while you play (adds up across runs)",
	needs = "Somewhere to fight (a mob that hits you, a caster), heals, buffs",
	cvars = CVARS,
	files = { "Style/CombatTextStyle.lua" },
	-- (Stop, or the run cut short: the summary, then the settings back.)
	finish = function() End("the run stopped") end,
	putBack = PutBack,
	steps = {
		{ key = "collect", title = "every combat text message about you, while you play", run = Collect },
	},
})
