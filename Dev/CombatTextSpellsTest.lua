-- /cine debug ctspells: Combat Text Style's Spells tab (Style/CombatTextSpells.lua,
-- the Combat Text by Spell plan, 2026-11-25) in one fight. The one thing
-- to do: fight a mob for about 20 seconds with two or three of your spells
-- (a DoT too, if you have one). Steps:
--   1 setup    Combat Text Style on with our numbers (put back at the end),
--              the Spells tab's list emptied for the run (yours put back)
--   2 fight    each spell of yours the first time it hits is added to the
--              list with a test color of its own: every later hit of it must
--              be drawn in that color (PASS/FAIL per spell). Logs each cast's
--              spell ID plain or secret in the fight (retail: untested, the
--              plan's one open question), the ticks matched to a DoT, and the
--              hits no spell was found for (their school's look)
--   3 page     the page on its Spells tab: a line per spell, nothing over
--              anything (r:Overlaps), a spell's Look panel, the Add list
--              (the spells you hit with at its top), a shot of each
-- Into CinematicDB.ctSpellsTestLog. Dev copy only.
local _, ns = ...

-- (Test colors, one per spell in turn: none any school's.)
local COLORS = { { 0.1, 1, 1 }, { 1, 0.1, 0.6 }, { 1, 1, 1 }, { 0.3, 0.3, 1 }, { 0.6, 1, 0.1 }, { 1, 0.55, 0.55 } }
local FIGHT_FOR = 20 -- (seconds after the first spell's hit)

local state -- (the fight's: spells added, drawn hits, casts, the old recorder)

local function Near(a, b) return math.abs((tonumber(a) or -1) - (tonumber(b) or -2)) < 0.02 end

ns.TestKit.Define({
	name = "ctspells",
	key = "ctSpellsTest",
	title = "Combat Text by Spell",
	about = "each spell of yours in a color of its own, matched from your casts; the Spells tab",
	needs = "A mob to fight, with two or three of your spells (a DoT too, if you have one)",
	settings = { "combatTextStyle", "styleGeneral", "combatTextNumbers", "combatTextDamageBy", "combatTextHealBy",
		"combatTextSpells", "tabOn:Combat Text Style/page:3" },
	context = function()
		local CT = ns.CombatTexts
		return ("spells on the list: %s; hit with on this character: %s"):format(
			CT and tostring(CT.SpellCount()) or "no Style module",
			CT and tostring((function() local n = 0 for _ in pairs(CT.Seen()) do n = n + 1 end return n end)()) or "?")
	end,
	putBack = function()
		if state and state.watch then state.watch:UnregisterAllEvents() end
		if state then ns.combatTextRecord = state.oldRecord end
		state = nil
		if ns.RefreshCombatTextStyle then ns.RefreshCombatTextStyle() end
		return "recorder and cast watch put back"
	end,
	steps = {
		{ key = "setup", title = "the page on, the list empty", run = function(r)
			local CT = ns.CombatTexts
			if not (CT and CT.AddSpell and ns.BuildCombatTextSpells) then
				return r:Fail("the Spells tab's code isn't loaded (the Style module off, or a file missing from the .toc)")
			end
			r:Set("styleGeneral", true)
			r:Set("combatTextStyle", true)
			r:Set("combatTextNumbers", true)
			r:Set("combatTextDamageBy", "ours")
			r:Set("combatTextHealBy", "ours")
			r:Set("tabOn:Combat Text Style/page:3", true)
			r:Set("combatTextSpells", {})
			ns.RefreshCombatTextStyle()
			r:Verdict(CT.SpellsOn() and CT.SpellCount() == 0, "Spells tab on, its list empty for the run")
		end },
		{ key = "fight", title = "your spells, each in its own color", run = function(r)
			local CT = ns.CombatTexts
			state = { spells = {}, order = {}, ids = {}, plain = 0, secret = 0, outPlain = 0, ticks = {}, none = 0, oldRecord = ns.combatTextRecord }
			-- (Each cast's spell ID, plain or secret, in the fight and out.)
			state.watch = CreateFrame("Frame")
			pcall(state.watch.RegisterUnitEvent, state.watch, "UNIT_SPELLCAST_SUCCEEDED", "player")
			state.watch:SetScript("OnEvent", function(_, _, _, _, spell)
				local fighting = InCombatLockdown and InCombatLockdown()
				local secret = issecretvalue and issecretvalue(spell)
				if secret then state.secret = state.secret + 1
				elseif fighting then state.plain = state.plain + 1
				else state.outPlain = state.outPlain + 1 end
				local name = not secret and ns.CombatTextSpellNameOf and ns.CombatTextSpellNameOf(spell)
				if name then state.ids[name] = spell end
			end)
			-- (The drawing's own record: a DRAWN line, then its spell's.)
			local last
			ns.combatTextRecord = function(text)
				text = tostring(text)
				if state.oldRecord then pcall(state.oldRecord, text) end
				local r1, g1, b1 = text:match("^DRAWN .- color=([%d%.]+),([%d%.]+),([%d%.]+)")
				if r1 then last = { tonumber(r1), tonumber(g1), tonumber(b1) } return end
				if text:find("^cast: none waiting") or text:find("^tick: no spell") then state.none = state.none + 1 end
				-- ("spell <name>[ (tick)]: <how>": the name may have a colon, the how never.)
				local body, how = text:match("^spell (.+): ([^:]+)$")
				if not body or not last then return end
				local isTick = body:sub(-7) == " (tick)"
				local name = isTick and body:sub(1, -8) or body
				local spell = state.spells[name]
				if not spell then
					-- (Its first hit: on the list now, in its test color.)
					local color = COLORS[(#state.order % #COLORS) + 1]
					spell = { color = color, hits = 0, right = 0, wrong = {}, first = GetTime() }
					state.spells[name] = spell
					state.order[#state.order + 1] = name
					CT.AddSpell(name)
					local id = CT.SpellId(name)
					for i, part in ipairs({ "R", "G", "B" }) do ns.db[CT.Key(id, part)] = color[i] end
					state.first = state.first or GetTime()
				else
					spell.hits = spell.hits + 1
					if how:find("its own look", 1, true) and Near(last[1], spell.color[1]) and Near(last[2], spell.color[2])
						and Near(last[3], spell.color[3]) then
						spell.right = spell.right + 1
					elseif #spell.wrong < 4 then
						spell.wrong[#spell.wrong + 1] = ("%.2f,%.2f,%.2f (%s)"):format(last[1], last[2], last[3], how)
					end
				end
				if isTick then state.ticks[name] = (state.ticks[name] or 0) + 1 end
				last = nil
			end
			r:WaitFor("Fight a mob now with two or three of your spells (a DoT too, if you have one). "
				.. "Each spell's numbers turn a color of their own after its first hit. The test goes on by itself "
				.. "20 seconds after your first spell lands.", {
				check = function()
					if not state.first then return false end
					local later = 0
					for _, spell in pairs(state.spells) do later = later + spell.hits end
					return GetTime() - state.first >= FIGHT_FOR and later >= 3 and "fought"
				end,
				-- (No Done button: run q62d6 ended on it after 1.9 s, before any hit.
				-- It goes on by itself 20 s after your first spell's hit.)
			})
			ns.combatTextRecord = state.oldRecord
			state.watch:UnregisterAllEvents()
			r:Log(("cast spell IDs: %d plain in fights, %d plain out of fights, %d secret"):format(state.plain, state.outPlain, state.secret))
			r:Verdict(state.secret == 0, "your casts' spell IDs plain (the matching needs them)")
			r:Verdict(#state.order > 0, ("%d spell(s) of yours matched to their hits: %s"):format(#state.order,
				table.concat(state.order, ", ")))
			for _, name in ipairs(state.order) do
				local spell = state.spells[name]
				if spell.hits == 0 then
					r:Skip(name .. ": only one hit, nothing to compare after it was added")
				else
					r:Verdict(spell.right == spell.hits, ("%s: %d of %d later hits in its own color%s"):format(name, spell.right,
						spell.hits, #spell.wrong > 0 and (", others: " .. table.concat(spell.wrong, "; ")) or ""))
				end
			end
			local ticked = {}
			for name, n in pairs(state.ticks) do ticked[#ticked + 1] = name .. " x" .. n end
			r:Log("ticks matched to their spell: " .. (#ticked > 0 and table.concat(ticked, ", ") or "none (no DoT, or retail)"))
			r:Log(("hits of yours no spell was found for (their school's look): %d"):format(state.none))
			-- (Each spell's school as learned against the one its description names:
			-- run q0530 learned Corruption as Fire, an Immolate tick taken first.)
			local wrong, read = {}, 0
			for _, name in ipairs(state.order) do
				local id = state.ids and state.ids[name]
				local named = id and ns.CombatTextSpellMatch.TextSchool(id) or 0
				if named > 0 then
					read = read + 1
					local base = CT.SpellBase(name)
					if base ~= "spell" and base ~= CT.SCHOOL_NODE[named] and base ~= "heal" and base ~= "pet" then
						wrong[#wrong + 1] = ("%s learned %s, its description says %s"):format(name, base, CT.SCHOOL_NODE[named] or named)
					end
				end
			end
			r:Log(("descriptions naming a school: %d of %d spells"):format(read, #state.order))
			r:Verdict(#wrong == 0, "every spell under the school its description names: " .. (#wrong > 0 and table.concat(wrong, "; ") or "yes"))
			r:Log("each spell's school as learned: " .. (function()
				local parts = {}
				for _, name in ipairs(state.order) do parts[#parts + 1] = name .. " " .. CT.SpellBase(name) end
				return table.concat(parts, ", ")
			end)())
		end },
		{ key = "page", title = "the Spells tab", run = function(r)
			local CT = ns.CombatTexts
			-- (The game's settings can't open in a fight: run q1b8f opened them mid-fight,
			-- and the page waited for the fight's end. Wait for it first.)
			if InCombatLockdown and InCombatLockdown() then
				r:WaitFor("Finish the fight: the Spells tab opens once you're out of it.", {
					handsOff = true, check = function() return not InCombatLockdown() and "out of the fight" end })
			end
			if CT.SpellCount() == 0 then
				CT.AddSpell("Test spell", { school = 4 })
				r:Log("no spell came from the fight: a stand-in added to show the tab")
			end
			ns.OpenOptions("Combat Text Style")
			r:Sleep(0.5)
			local tab = ns.combatTextSpellsTab
			if not tab then return r:Fail("the Spells tab wasn't built") end
			local host = tab.box:GetParent()
			if host and host.openSection then host.openSection() end
			r:Sleep(0.5)
			tab.Layout()
			local shown = 0
			for _, row in ipairs(tab.lines) do if row:IsShown() and row.name then shown = shown + 1 end end
			r:Verdict(tab.box:IsVisible() and shown == CT.SpellCount(), ("the tab shows, %d line(s) for %d spell(s)"):format(
				shown, CT.SpellCount()))
			-- (Against the page's content: the tab's host is a 1x1 anchor, run q62d6 read
			-- everything as past its edge.)
			local page = tab.box:GetParent() and tab.box:GetParent():GetParent()
			local hits = r:Overlaps(tab.tools, page)
			for _, row in ipairs(tab.lines) do
				if row:IsShown() then
					for _, hit in ipairs(r:Overlaps(row, tab.box)) do hits[#hits + 1] = hit end
				end
			end
			r:Verdict(#hits == 0, "nothing over anything: " .. (#hits > 0 and table.concat(hits, "; ") or "none"))
			r:Shot("the Spells tab", { behind = tab.box:GetParent() })
			local first = tab.lines[1] and tab.lines[1].name
			if first and ns.combatTextSpellLook then
				ns.combatTextSpellLook(first)
				r:Sleep(0.5)
				r:Shot(first .. "'s Look panel")
			end
			tab.add:Click()
			r:Sleep(0.5)
			local pick = ns.combatTextSpellPick
			r:Verdict(pick and pick:IsShown(), "the Add list opens")
			r:Shot("the Add list", { behind = pick })
			if pick then pick:Hide() end
		end },
		-- (2026-12-01, Forever: with the Combat Log on "What happened to me?"
		-- every hit of yours waited for a line that never came and was left
		-- out; only Thorns showed. The rule (the user): only ever your own
		-- damage and heals. So the player is told once to click My actions,
		-- and at logout (a /reload too) the saved filter is set to one that
		-- sends yours. Never switched from code mid-session: that taints the
		-- game's combat log, run qeb3b.)
		{ key = "filter", title = "Combat Log on \"What happened to me?\": told, set back at the reload", run = function(r)
			local Sends = ns.CombatTextFilterSendsYours
			local filters = rawget(_G, "Blizzard_CombatLog_Filters")
			if not Sends then return r:Fail("ns.CombatTextFilterSendsYours missing (Style/CombatTextStyle.lua not loaded?)") end
			if not (type(filters) == "table" and type(filters.filters) == "table") then
				return r:Skip("the game's Combat Log isn't loaded (no filters)")
			end
			r:Set("styleGeneral", true)
			r:Set("combatTextStyle", true)
			r:Set("combatTextNumbers", true)
			r:Set("combatTextDamageBy", "ours")
			ns.RefreshCombatTextStyle()
			local kept = filters.currentFilter
			r:Log(("Combat Log filter now: %s (%s), sends yours %s"):format(tostring(kept),
				tostring(filters.filters[kept] and filters.filters[kept].name), tostring(Sends(true))))
			-- (On a filter that sends yours: the player switches it by hand, the
			-- game's own click (from code it taints the combat log, run qeb3b).
			-- The user asked for this check 2026-12-02: the chat line had never
			-- been seen in game.)
			local logFrom = #(ns.db.log or {})
			if Sends(true) ~= false then
				r:WaitFor("Click \"What happened to me?\" above your Combat Log tab (the Combat Log tab selected).", {
					check = function() return Sends(true) == false and "switched" end })
			end
			-- (The chat line and the log line, from now on or from login.)
			local said, chat = false, false
			for _, line in ipairs(ns.db.log or {}) do
				line = tostring(line)
				if line:find("can't show till it's My actions", 1, true) then said = true end
				if line:find("chat:", 1, true) and line:find("Click My actions", 1, true) then chat = true end
			end
			r:Log(("log lines looked at: %d (from %d)"):format(#(ns.db.log or {}), logFrom))
			r:Verdict(said, "the filter that hides your hits is noticed (logged)")
			r:Verdict(chat, "the chat line asking you to click My actions was printed")
			r:Shot("chat after the switch")
			r:Verdict(ns.CombatTextStateLine():match("running=(%a+)") == "true",
				"hits still wait for lines: no one else's counted as yours")
			r:WaitFor("Reload: Cinematic sets the Combat Log back to a filter with your hits as it saves.", {
				check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "after", title = "after the reload: your filter, your hits", run = function(r)
			local Sends = ns.CombatTextFilterSendsYours
			local filters = rawget(_G, "Blizzard_CombatLog_Filters")
			if not (Sends and type(filters) == "table" and type(filters.filters) == "table") then
				return r:Skip("the game's Combat Log isn't loaded (no filters)")
			end
			local index = filters.currentFilter
			local name = tostring(filters.filters[index] and filters.filters[index].name)
			r:Verdict(Sends(true) == true, ("Combat Log filter after the reload: %s (%s), sends your hits"):format(tostring(index), name))
			r:Set("styleGeneral", true)
			r:Set("combatTextStyle", true)
			r:Set("combatTextNumbers", true)
			r:Set("combatTextDamageBy", "ours")
			ns.RefreshCombatTextStyle()
			state = state or {}
			state.oldRecord = state.oldRecord or ns.combatTextRecord
			local drawn, leftOut, first = 0, 0, nil
			local lastOnTarget, elsewhere = false, 0
			-- (Run qccaa, 2026-12-01: 4 of 9 left out alone under My actions, all
			-- hits not of school 1, their lines 0.2-0.4 s off or late. So the
			-- fight is recorded whole: each plate hit on your target with its
			-- school and flag, each line with its color and order, each cast of
			-- yours, and the page's own steps (waits, takes, LEFT OUT), timed.)
			local tape, t0 = {}, GetTime()
			local function Tape(text)
				if #tape < 400 then tape[#tape + 1] = ("%.3f %s"):format(GetTime() - t0, text) end
			end
			local function S(v)
				if issecretvalue and issecretvalue(v) then return "secret" end
				if type(v) == "number" then return ("%.3f"):format(v) end
				return tostring(v)
			end
			-- (What the fight starts with: a pet out, and the damage shields on you
			-- with who cast them (the page counts only yours or your pet's).)
			local okPet, pet = pcall(UnitExists, "pet")
			local shieldsOn = {}
			pcall(function()
				for i = 1, 40 do
					local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
					if not aura then break end
					if not (issecretvalue and issecretvalue(aura.name)) then
						shieldsOn[#shieldsOn + 1] = ("%s (%s, from %s)"):format(tostring(aura.name), tostring(aura.spellId),
							tostring(aura.sourceUnit))
					end
				end
			end)
			r:Log(("class %s, pet out %s; your buffs: %s"):format(select(2, UnitClass("player")), tostring(okPet and pet),
				#shieldsOn > 0 and table.concat(shieldsOn, ", ") or "none"))
			local spy = CreateFrame("Frame")
			pcall(spy.RegisterEvent, spy, "COMBAT_LOG_MESSAGE")
			pcall(spy.RegisterUnitEvent, spy, "UNIT_COMBAT", "target", "player", "pet")
			pcall(spy.RegisterUnitEvent, spy, "UNIT_SPELLCAST_SUCCEEDED", "player", "pet")
			pcall(spy.RegisterEvent, spy, "PLAYER_SWING") -- (your own swings only, per its docs: never seen on Forever yet)
			spy:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
				if event == "COMBAT_LOG_MESSAGE" then
					Tape(("LOG line color %s,%s,%s order %s"):format(S(a2), S(a3), S(a4), S(a5)))
				elseif event == "UNIT_COMBAT" then
					Tape(("%s UNIT_COMBAT %s flag %s school %s"):format(a1 == "player" and "ON YOU" or a1 == "pet" and "ON PET"
						or "TARGET", S(a2), S(a3), S(a5)))
				elseif event == "PLAYER_SWING" then
					Tape(("PLAYER_SWING duration %s type %s"):format(S(a1), S(a2)))
				else
					local name = not (issecretvalue and issecretvalue(a3)) and C_Spell and C_Spell.GetSpellName
						and C_Spell.GetSpellName(a3)
					Tape(("%sCAST %s (%s)"):format(a1 == "pet" and "PET " or "", tostring(name), S(a3)))
				end
			end)
			ns.combatTextRecord = function(text)
				text = tostring(text)
				if state.oldRecord then pcall(state.oldRecord, text) end
				if text:find("^DRAWN ") then
					drawn = drawn + 1 first = first or GetTime()
					Tape("page: DRAWN")
				elseif not text:find("^plate hit ") then
					Tape("page: " .. text:sub(1, 140))
				end
				-- (Only hits on your own target count as left out: run q7217 had other
				-- players fighting mobs nearby, their hits rightly left out. The pet
				-- check before a left-out hit says whether it was on your target.)
				if text:find("^pet check: ") then lastOnTarget = text:find("on your target=true", 1, true) ~= nil end
				if text == "LEFT OUT" and lastOnTarget then leftOut = leftOut + 1 end
				if text == "LEFT OUT" and not lastOnTarget then elsewhere = elsewhere + 1 end
			end
			r:WaitFor("Hit a mob for about 10 seconds (swings and spells). Your numbers should show on it.", {
				check = function() return first and GetTime() - first >= 10 and drawn >= 4 and "fought" end })
			-- (Hits still waiting decided before counting: a Thorns hit waits up
			-- to 0.8 s for the hit on you; run q2c57 stopped at its landing.)
			r:Sleep(1.5)
			ns.combatTextRecord = state.oldRecord
			spy:UnregisterAllEvents()
			r:Log(("the fight, timed from the ask (%d lines):"):format(#tape))
			for _, line in ipairs(tape) do r:Log("  " .. line) end
			r:Shot("your numbers after the reload")
			r:Log(("left out on other mobs (other players' hits, rightly): %d"):format(elsewhere))
			r:Verdict(drawn >= 4 and leftOut == 0, ("your hits drawn: %d, left out on your target: %d (none should be)"):format(drawn,
				leftOut))
		end },
		-- (2026-12-01 probe: a damage shield on you that isn't yours (another
		-- druid's Thorns on a druid) shows as yours under My actions. Known:
		-- out of a fight GetAuraDataByIndex reads sourceUnit plain ("player"
		-- for your own: engine rule in ui-frames.lua); in a fight the aura APIs
		-- error (memory forever-fight-aura-apis). Not known: whether it still
		-- reads in the instant the fight starts (PLAYER_REGEN_DISABLED), the
		-- last look the fix would take, and how your own Thorns reads.)
		{ key = "shieldaura", title = "your damage shield's caster: readable before and as a fight starts?", run = function(r)
			local SHIELDS = { Thorns = true, ["Retribution Aura"] = true, ["Lightning Shield"] = true }
			local function Secret(v) return issecretvalue and issecretvalue(v) end
			local function S(v) return Secret(v) and "<secret>" or tostring(v) end
			-- (Every buff on you that's a damage shield: name, id, caster, or the error.)
			local function Read(label, quiet)
				local found, parts = nil, {}
				local ok, err = pcall(function()
					for i = 1, 40 do
						local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
						if not aura then break end
						local name = aura.name
						if Secret(name) then
							parts[#parts + 1] = ("%d: name <secret>"):format(i)
						elseif SHIELDS[name] then
							parts[#parts + 1] = ("%d: %s id %s sourceUnit %s fromPlayerOrPet %s"):format(i, name, S(aura.spellId),
								S(aura.sourceUnit), S(aura.isFromPlayerOrPlayerPet))
							found = found or aura
						end
					end
				end)
				if quiet then return ok, found end
				r:Log(("%s: combat %s lockdown %s | %s"):format(label, tostring(UnitAffectingCombat("player")),
					tostring(InCombatLockdown()), ok and (#parts > 0 and table.concat(parts, "; ") or "no damage shield on you")
					or ("ERROR " .. tostring(err))))
				return ok, found
			end
			local okOut, mine = Read("out of a fight")
			if not (okOut and mine) then
				r:WaitFor("Cast Thorns on yourself (or your damage shield).", { check = function()
					local okNow, aura = Read("waiting", true)
					return okNow and aura and "on"
				end })
				okOut, mine = Read("out of a fight")
			end
			r:Verdict(okOut and mine and not Secret(mine.sourceUnit) and mine.sourceUnit == "player",
				"out of a fight: your damage shield reads as cast by you (sourceUnit player)")
			-- (The instant the fight starts, and a moment into it.)
			local atStart
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("PLAYER_REGEN_DISABLED")
			watch:SetScript("OnEvent", function()
				watch:UnregisterAllEvents()
				local okS, aura = Read("PLAYER_REGEN_DISABLED (the fight starting)")
				atStart = { ok = okS, aura = aura }
			end)
			r:WaitFor("Attack a mob.", { check = function() return atStart and "fighting" end })
			r:Sleep(2)
			Read("2 s into the fight")
			r:Verdict(atStart.ok and atStart.aura and not Secret(atStart.aura.sourceUnit),
				"as the fight starts (PLAYER_REGEN_DISABLED): your damage shield's caster still readable")
		end },
	},
})
