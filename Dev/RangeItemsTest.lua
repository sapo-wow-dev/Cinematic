-- /cine debug rangeitems: the probe of Tools/range-vision-menu-plan.md ("Probe
-- first"). Can the game tell any distance to your target from items you don't
-- own? An item's use spell has a range; C_Item.IsItemInRange(item, "target")
-- would then be a ring at that many yards. The items are found here, from the
-- game's own data (no list). One thing for you to do: target an enemy from far
-- away, then walk up to it and fight it. Steps:
--   1 art    the new looks' game art is in this client (PASS/FAIL per file,
--            a made-up file as the control; one shot of them all)
--   2 find   with an enemy targeted: items whose use has a range, asked on it,
--            up to 3 that answer per yards; before and after their data loads;
--            ms per question (PASS if any ring answers)
--   3 walk   you walk up and fight: every ring 5 times a second, a line per
--            change, out of the fight and in it: true / false / nil / secret /
--            error / blocked, whether the rings nest (in 10 => in 20), and
--            agree with your own attacks of the same yards. In the fight your
--            attacks with a cooldown show as icons with the game's swipe (shot)
--   4 result one RESULT line per question of Tools/tests/range-items.md, and
--            the items kept in CinematicDB.rangeItemsProbe[client]
-- Never asks about anything but an enemy: a friend in a fight may be blocked.
-- Into CinematicDB.rangeItemsTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...
local Steps = ns.TestSteps

local WANTED = { 5, 8, 10, 15, 20, 25, 30, 35, 40, 45 }
local LAST_ID = 60000 -- (item ids looked through)
local PER_YARDS = 3 -- (answering items kept per yards: they check each other)
local WAITING_MAX = 12 -- (per yards: found, answered nothing, asked again once loaded)
local ASK_MAX = 8000 -- (items whose data is asked for, 500 a second)
local GAP = 0.2
local FIGHT_SECONDS = 8
local MAX_LINES = 60

local ART = {
	{ "Ready glow", "Interface\\HUD\\UIActionBarFXx2" },
	{ "Golden corners", "Interface\\CharacterSelection\\TimerunningFXFlipbook" },
	{ "Claws", "Interface\\HUD\\UIDruidComboPoints2x" },
	{ "Spell circle", "Interface\\SpellShadow\\Spell-Shadow-Acceptable" },
	{ "Cone", "Interface\\SpellShadow\\ConeSplat_Static_90d_30yd" },
	{ "Rune ring", "Interface\\Challenges\\ChallengeModeRunes" },
	{ "Beam", "Interface\\AnimaChannelingDevice\\AnimaChannelingDeviceLineAnima" },
}

local found -- { rings = { { yards, id, name, before } }, spells = {...}, calm = tally, fight = tally, ms = {} }

local function Client()
	if ns.isRetail then return "retail" end
	return ns.isClassicEra and "classic_era" or "forever"
end
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end
local function EnemyUp()
	return ns.Flag(UnitExists("target")) and ns.Flag(UnitCanAttack("player", "target"))
		and not ns.Flag(UnitIsDead("target")) and true or false
end

-- One question's answer as a word. A secret is never compared.
local function Word(ok, value)
	if not ok then return "error" end
	if Secret(value) then return "secret" end
	if value == nil then return "nil" end
	return (value == true or value == 1) and "true" or "false"
end
local function AskItem(id) return Word(pcall(C_Item.IsItemInRange, id, "target")) end
local function AskSpell(id) return Word(pcall(C_Spell.IsSpellInRange, id, "target")) end

-- A spell's yards, nil with none or a least range (then "too close" is a no too).
local function YardsOf(spell)
	local ok, info = pcall(C_Spell.GetSpellInfo, spell)
	if not ok or type(info) ~= "table" then return end
	local least, most = Steps.Num(info.minRange), Steps.Num(info.maxRange)
	if most and most > 0 and most <= 100 and (least or 0) == 0 then return math.floor(most + 0.5), info.name end
end
local function ItemYards(id)
	local ok, name, spell = pcall(C_Item.GetItemSpell, id)
	if not ok or Secret(name) or not (spell or name) then return end
	return YardsOf(spell or name), true
end

-- Your own attacks: one per yards to compare with, and those with a cooldown.
local function OwnAttacks()
	local byYards, cooling, seen = {}, {}, {}
	pcall(function()
		local bank = Enum.SpellBookSpellBank.Player
		for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
			for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
				local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
				local id = item and not item.isPassive and not item.isOffSpec and (item.spellID or item.actionID)
				if id and not seen[id] then
					seen[id] = true
					local okHarm, harm = pcall(C_Spell.IsSpellHarmful, id)
					if okHarm and ns.Flag(harm) then
						local yards, name = YardsOf(id)
						if yards and not byYards[yards] then byYards[yards] = { yards = yards, id = id, name = name } end
						local okBase, base = pcall(GetSpellBaseCooldown, id)
						base = okBase and Steps.Num(base) or 0
						if base > 0 then cooling[#cooling + 1] = { id = id, base = base } end
					end
				end
			end
		end
	end)
	local list = {}
	for _, spell in pairs(byYards) do list[#list + 1] = spell end
	table.sort(list, function(a, b) return a.yards < b.yards end)
	table.sort(cooling, function(a, b) return a.base < b.base end)
	return list, cooling
end

-- Finds the rings on the target. Your items' data comes from the server only
-- when asked for: first what's there already, then the rest, till every wanted
-- yards has its items.
local function Find(r)
	local byYards, waiting, unread = {}, {}, {}
	local count = { usable = 0, spell = 0, asked = 0 }
	local function Full()
		for _, yards in ipairs(WANTED) do
			if #(byYards[yards] or {}) < PER_YARDS then return false end
		end
		return true
	end
	local function Try(id, before)
		local yards, hasSpell = ItemYards(id)
		if hasSpell then count.spell = count.spell + 1 end
		if not yards then return hasSpell end
		byYards[yards] = byYards[yards] or {}
		if #byYards[yards] >= PER_YARDS then return true end
		local word = AskItem(id)
		if word == "nil" then
			waiting[yards] = waiting[yards] or {}
			if #waiting[yards] < WAITING_MAX then table.insert(waiting[yards], id) end
		else
			table.insert(byYards[yards], { yards = yards, id = id, before = before or word })
		end
		return true
	end
	-- (Consumables, quest and other items: gear has no use at a target.)
	local CLASSES = { [0] = true, [12] = true, [15] = true }
	for id = 1, LAST_ID do
		local ok, _, _, _, _, _, class = pcall(C_Item.GetItemInfoInstant, id)
		if ok and CLASSES[class] then
			count.usable = count.usable + 1
			if not Try(id) then unread[#unread + 1] = id end
		end
		if id % 1000 == 0 then r:Sleep(0.03) end
		if not EnemyUp() then return nil, "the target went" end
	end
	r:Log(("ids 1-%d: %d usable items, %d gave a use with nothing loaded, %d gave none"):format(
		LAST_ID, count.usable, count.spell, #unread))
	local from = 1
	while from <= #unread and count.asked < ASK_MAX and not Full() do
		local batch, before = {}, {}
		for i = from, math.min(from + 499, #unread) do
			local id = unread[i]
			batch[#batch + 1] = id
			before[id] = AskItem(id) -- (its answer with its data not here yet)
			pcall(C_Item.RequestLoadItemDataByID, id)
			count.asked = count.asked + 1
			if i % 50 == 0 then r:Sleep(0.1) end
		end
		r:Sleep(1)
		if not EnemyUp() then return nil, "the target went" end
		for _, id in ipairs(batch) do Try(id, before[id]) end
		from = from + 500
	end
	r:Log(("asked the server for %d items' data; uses found in all: %d"):format(count.asked, count.spell))
	-- Those that answered nothing: again, their data asked for.
	for _, ids in pairs(waiting) do
		for _, id in ipairs(ids) do pcall(C_Item.RequestLoadItemDataByID, id) end
	end
	-- (Right after so much loading an item can answer nothing, then settle:
	-- q05f4 read nil from 15 of 21 rings, all plain a moment later, and called
	-- 45 yd's two items silent on one question. So each is asked for 6 seconds.)
	local silent
	local began = GetTime()
	repeat
		r:Sleep(0.5)
		if not EnemyUp() then return nil, "the target went" end
		silent = {}
		for yards, ids in pairs(waiting) do
			for i = #ids, 1, -1 do
				if AskItem(ids[i]) == "nil" then silent[yards] = (silent[yards] or 0) + 1
				elseif #byYards[yards] < PER_YARDS then
					table.insert(byYards[yards], { yards = yards, id = table.remove(ids, i), before = "nil" })
				end
			end
		end
		local unsettled = 0
		for _, list in pairs(byYards) do
			for _, ring in ipairs(list) do if AskItem(ring.id) == "nil" then unsettled = unsettled + 1 end end
		end
	until GetTime() - began >= 6 and (unsettled == 0 or GetTime() - began >= 15)
	r:Log(("settled after %.1f s"):format(GetTime() - began))
	local rings, all = {}, {}
	for yards in pairs(byYards) do all[#all + 1] = yards end
	table.sort(all)
	for _, yards in ipairs(all) do
		local parts = {}
		for _, ring in ipairs(byYards[yards]) do
			rings[#rings + 1] = ring
			parts[#parts + 1] = ("%d (%s, before its data %s)"):format(ring.id, AskItem(ring.id), ring.before)
		end
		r:Log(("%d yd: %s; %d answered nothing"):format(yards, #parts > 0 and table.concat(parts, ", ") or "none",
			silent[yards] or 0))
	end
	return rings
end

-- ms for one question, over many.
local function Cost(ring)
	local start = debugprofilestop()
	for _ = 1, 200 do pcall(C_Item.IsItemInRange, ring.id, "target") end
	return (debugprofilestop() - start) / 200
end

local function NewTally()
	return { samples = 0, count = { ["true"] = 0, ["false"] = 0, ["nil"] = 0, secret = 0, error = 0 },
		nest = 0, nestBad = 0, twin = 0, twinBad = 0, own = 0, ownBad = 0, seen = {}, bad = {}, blocked = 0 }
end

-- Every ring once. Returns the pattern ("5- 10+ 20+ | own 30+").
local function Sample(tally)
	tally.samples = tally.samples + 1
	local answers, parts, own = {}, {}, {}
	local function Note(kind, yards, text)
		local key = kind .. yards
		if not tally.bad[key] then tally.bad[key] = text end
	end
	for _, ring in ipairs(found.rings) do
		local word = AskItem(ring.id)
		tally.count[word] = tally.count[word] + 1
		tally.seen[ring.id] = tally.seen[ring.id] or {}
		tally.seen[ring.id][word] = true
		parts[#parts + 1] = ring.yards .. (word == "true" and "+" or word == "false" and "-" or word:sub(1, 1))
		if word == "true" or word == "false" then
			local yes = word == "true"
			for _, other in ipairs(answers) do
				if other.yards == ring.yards then
					tally.twin = tally.twin + 1
					if other.yes ~= yes then
						tally.twinBad = tally.twinBad + 1
						Note("twin", ring.yards, ("%d yd: item %d says %s, %d says %s"):format(ring.yards, other.id,
							tostring(other.yes), ring.id, tostring(yes)))
					end
				else
					tally.nest = tally.nest + 1
					if other.yes and not yes then
						tally.nestBad = tally.nestBad + 1
						Note("nest", ring.yards, ("in %d yd (item %d) but not in %d yd (item %d)"):format(other.yards,
							other.id, ring.yards, ring.id))
					end
				end
			end
			answers[#answers + 1] = { yards = ring.yards, id = ring.id, yes = yes }
		end
	end
	for _, spell in ipairs(found.spells) do
		local word = AskSpell(spell.id)
		own[#own + 1] = spell.yards .. (word == "true" and "+" or word == "false" and "-" or word:sub(1, 1))
		for _, answer in ipairs(answers) do
			if answer.yards == spell.yards and (word == "true" or word == "false") then
				tally.own = tally.own + 1
				if answer.yes ~= (word == "true") then
					tally.ownBad = tally.ownBad + 1
					Note("own", spell.yards, ("%d yd: item %d says %s, your %s says %s"):format(spell.yards, answer.id,
						tostring(answer.yes), tostring(spell.name), word))
				end
			end
		end
	end
	return table.concat(parts, " ") .. " | own " .. (#own > 0 and table.concat(own, " ") or "none")
end

local function TallyLine(tally)
	local c = tally.count
	return ("%d samples: true %d, false %d, nil %d, secret %d, error %d, blocked %d; nest broke %d of %d, same yards"
		.. " differ %d of %d, against your attacks %d of %d"):format(tally.samples, c["true"], c["false"], c["nil"],
		c.secret, c.error, tally.blocked, tally.nestBad, tally.nest, tally.twinBad, tally.twin, tally.ownBad, tally.own)
end

-- (Only ours, only while a step samples.)
local asking
local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function(_, _, addon)
	if asking and type(addon) == "string" and addon:find("Cinematic", 1, true) then asking.blocked = asking.blocked + 1 end
end)
local function Watch(on)
	for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
		if on then watcher:RegisterEvent(event) else watcher:UnregisterEvent(event) end
	end
	if not on then asking = nil end
end

-- Up to four of your attacks with a cooldown, as icons with the game's swipe.
local icons
local function Icons(cooling)
	icons = icons or CreateFrame("Frame", nil, UIParent)
	icons:SetSize(4 * 54, 48)
	icons:ClearAllPoints()
	icons:SetPoint("CENTER", UIParent, "CENTER", 0, -160)
	icons.list = icons.list or {}
	for _, icon in ipairs(icons.list) do icon:Hide() end
	icons.used = math.min(4, #cooling)
	for i = 1, icons.used do
		local icon = icons.list[i]
		if not icon then
			icon = CreateFrame("Frame", nil, icons)
			icon:SetSize(48, 48)
			icon:SetPoint("LEFT", icons, "LEFT", (i - 1) * 54, 0)
			icon.art = icon:CreateTexture(nil, "ARTWORK")
			icon.art:SetAllPoints()
			icon.swipe = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
			icon.swipe:SetAllPoints()
			icons.list[i] = icon
		end
		icon.spell = cooling[i].id
		local ok, file = pcall(C_Spell.GetSpellTexture, icon.spell)
		if ok and file then icon.art:SetTexture(file) end
		icon:Show()
	end
	icons:Show()
end
-- Returns how many swipes were handed a length, and the first error.
local function Swipes()
	local given, err = 0, nil
	for i = 1, icons.used do
		local icon = icons.list[i]
		local ok, length = pcall(C_Spell.GetSpellCooldownDuration, icon.spell, true)
		if ok and type(length) ~= "nil" then
			local okSet, why = pcall(icon.swipe.SetCooldownFromDurationObject, icon.swipe, length, true)
			if okSet then given = given + 1 else err = err or tostring(why) end
		elseif not ok then
			err = err or tostring(length)
		end
	end
	return given, err
end

local artFrame
local function Stop()
	Watch(false)
	if icons then icons:Hide() end
	if artFrame then artFrame:Hide() end
end

ns.TestKit.Define({
	name = "rangeitems",
	key = "rangeItemsTest",
	title = "Range Vision: any distance",
	about = "whether the game can tell any distance to your target, for the new Range row; the new looks' art",
	needs = "an enemy to fight, seen from far off (one you don't kill in two hits)",
	files = { "Dev/RangeItemsTest.lua" },
	putBack = Stop,
	steps = {
		{ key = "art", title = "the new looks' game art", run = function(r)
			r:Keep("shown", true) -- (so a Stop runs putBack: nothing left up)
			artFrame = artFrame or CreateFrame("Frame", nil, UIParent)
			artFrame:SetSize(#ART * 130, 130)
			artFrame:ClearAllPoints()
			artFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -60)
			artFrame:Show()
			artFrame.list = artFrame.list or {}
			artFrame.control = artFrame.control or artFrame:CreateTexture()
			artFrame.control:SetTexture("Interface\\Challenges\\CinematicNoSuchFile")
			local none = artFrame.control:GetTextureFileID()
			artFrame.control:Hide()
			r:Log("a made-up file's id: " .. Steps.Show(none))
			for i, art in ipairs(ART) do
				local texture = artFrame.list[i] or artFrame:CreateTexture(nil, "ARTWORK")
				artFrame.list[i] = texture
				texture:SetSize(120, 120)
				texture:SetPoint("LEFT", artFrame, "LEFT", (i - 1) * 130 + 5, 0)
				texture:SetTexture(art[2])
				local id = texture:GetTextureFileID()
				r:Verdict(id ~= nil and id ~= 0 and id ~= none, ("%s: %s is in this client (id %s)"):format(art[1], art[2],
					Steps.Show(id)))
			end
			r:Shot("the new art, left to right: Ready glow, Golden corners, Claws, Spell circle, Cone, Rune ring, Beam",
				{ behind = artFrame })
			artFrame:Hide()
		end },
		{ key = "find", title = "items that answer about your target", run = function(r)
			found = nil
			if not (C_Item and C_Item.IsItemInRange and C_Item.GetItemSpell and C_Item.GetItemInfoInstant) then
				return r:Fail("this client has no item range calls")
			end
			if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			local rings, why
			for try = 1, 3 do
				if not Steps.Need(r, "enemyTarget", { ask = "Target an enemy you can fight, from as far off as you can" }) then
					return r:Skip("no enemy targeted")
				end
				r:Prompt("Looking through the game's items. Stand still, keep your target", nil, nil, nil, true)
				rings, why = Find(r)
				if rings then break end
				r:Log(("try %d stopped: %s"):format(try, why))
			end
			if not rings then return r:Fail("couldn't finish: " .. tostring(why)) end
			local spells, cooling = OwnAttacks()
			found = { rings = rings, spells = spells, cooling = cooling, ms = {}, has = {} }
			for _, ring in ipairs(rings) do found.has[ring.yards] = true end
			local missing = {}
			for _, yards in ipairs(WANTED) do if not found.has[yards] then missing[#missing + 1] = yards end end
			found.missing = #missing > 0 and table.concat(missing, ", ") or "none"
			local names = {}
			for _, spell in ipairs(spells) do names[#names + 1] = ("%s %d yd"):format(tostring(spell.name), spell.yards) end
			r:Log(("your attacks to compare: %s; with a cooldown: %d"):format(
				#names > 0 and table.concat(names, ", ") or "none", #cooling))
			r:Verdict(#rings > 0, ("%d items answer about an enemy; wanted yards with none: %s"):format(#rings, found.missing))
			if #rings > 0 then
				found.ms.calm = Cost(rings[1])
				r:Log(("one question: %.4f ms out of a fight"):format(found.ms.calm))
			end
		end },
		{ key = "walk", title = "walk up to it and fight", run = function(r)
			if not found or #found.rings == 0 then return r:Skip("no item answered in step 2") end
			if not Steps.Need(r, "enemyTarget") then return r:Skip("no enemy targeted") end
			found.calm, found.fight = NewTally(), NewTally()
			r:Keep("shown", true)
			Icons(found.cooling)
			local gaveUp, last, lines, fought, shot, given, swipeErr = false, nil, 0, 0, false, 0, nil
			r:Prompt("Walk up to your target, then fight it for about 10 seconds. Use attacks with a cooldown",
				nil, nil, { { label = "Can't do it", fn = function() gaveUp = true end } })
			Watch(true)
			while not gaveUp and fought < FIGHT_SECONDS do
				local fight = InCombatLockdown() and true or false
				if EnemyUp() then
					local tally = fight and found.fight or found.calm
					asking = tally
					local pattern = (fight and "fight " or "calm  ") .. Sample(tally)
					if pattern ~= last and lines < MAX_LINES then
						lines = lines + 1
						r:Log(pattern)
					end
					last = pattern
				end
				if fight then
					fought = fought + GAP
					local n, err = Swipes()
					given, swipeErr = math.max(given, n), swipeErr or err
					if EnemyUp() and not found.ms.fight then found.ms.fight = Cost(found.rings[1]) end
					if not shot and fought >= 4 and icons.used > 0 then
						shot = true
						r:Shot("your attacks' icons with the game's cooldown swipe, in the fight", { behind = icons, before = 0.3 })
					end
				elseif fought > 0 and found.fight.samples >= 10 then
					break -- (it died: enough was read)
				end
				r:Sleep(GAP)
			end
			Watch(false)
			icons:Hide()
			found.given, found.swipeErr = given, swipeErr
			r:Log("out of the fight: " .. TallyLine(found.calm))
			r:Log("in the fight: " .. TallyLine(found.fight))
			for name, tally in pairs({ calm = found.calm, fight = found.fight }) do
				for _, text in pairs(tally.bad) do r:Log(name .. " odd: " .. text) end
			end
			if found.calm.samples == 0 and found.fight.samples == 0 then return r:Skip("nothing was read") end
			local far, near = found.calm.count["false"], found.calm.count["true"]
			if far > 0 and near > 0 then r:Pass("the walk crossed rings: answers went both ways")
			else r:Skip("the walk crossed no ring (out of range " .. far .. ", in range " .. near .. ")") end
			if found.fight.samples == 0 then return r:Skip("no fight") end
			local c = found.fight.count
			r:Verdict(c["true"] + c["false"] > 0 and c.secret == 0 and c.error == 0 and found.fight.blocked == 0,
				"in the fight: plain answers, none secret, no error, nothing blocked")
			if icons.used == 0 then r:Skip("swipe: no attack of yours has a cooldown")
			else
				r:Verdict(given > 0 and not swipeErr, ("swipe: %d of %d icons took the game's length in the fight%s"):format(
					given, icons.used, swipeErr and ", error " .. swipeErr or ""))
			end
		end },
		{ key = "result", title = "results", run = function(r)
			if not (found and found.calm) then return r:Skip("steps 2 and 3 didn't run") end
			-- An item counts only if it said both yes and no: one that always says no may refuse this kind of enemy.
			local proven, keep = {}, {}
			for _, ring in ipairs(found.rings) do
				local calm, fight = found.calm.seen[ring.id] or {}, found.fight.seen[ring.id] or {}
				local both = (calm["true"] or fight["true"]) and (calm["false"] or fight["false"]) and true or false
				if both then proven[#proven + 1] = ring.yards .. " (" .. ring.id .. ")" end
				keep[#keep + 1] = { yards = ring.yards, id = ring.id, both = both }
			end
			CinematicDB.rangeItemsProbe = CinematicDB.rangeItemsProbe or {}
			CinematicDB.rangeItemsProbe[Client()] = keep
			local function Ms(v) return v and ("%.4f ms"):format(v) or "not measured" end
			r:Log("RESULT Q1 rings that answer: " .. #found.rings .. ", wanted yards with none: " .. found.missing)
			r:Log("RESULT Q2 out of a fight: " .. TallyLine(found.calm))
			r:Log("RESULT Q3 in a fight: " .. TallyLine(found.fight))
			r:Log("RESULT Q4 seen both in and out: " .. (#proven > 0 and table.concat(proven, ", ") or "none"))
			r:Log(("RESULT Q5 one question: %s calm, %s in a fight"):format(Ms(found.ms.calm), Ms(found.ms.fight)))
			r:Log(("RESULT Q7 swipe: %d of %d icons, error %s"):format(found.given or 0, icons and icons.used or 0,
				tostring(found.swipeErr)))
			r:Verdict(#proven > 0, #proven .. " items seen saying both yes and no")
		end },
	},
})
