-- /cine debug namegap: hostile names that drop out for a few steps about 30
-- yards off (a player, 2026-12-21). One walk toward hostile mobs: every change
-- of each hostile plate is logged (within 28 yards or not, the plate's alpha,
-- how far our sight check shows the name, whether it is on screen), with paced
-- screenshots. The suspect: PlateParts hides a name-only name whose plate is
-- dimmed within 28 yards, and the game also dims far plates in plain view.
-- The plates must show names alone, so the game's enemy plates are off for the
-- walk (run 1 had them on: full bars, and the suspect never ran), and the
-- plate alpha settings are the game's defaults (a character can hold 1).
-- Into CinematicDB.nameGapTestLog. Dev copy only.
local _, ns = ...

local NEAR_STEP, SHOT_EVERY = 0.2, 2.5

local function Plain(ok, value)
	if not ok or (issecretvalue and issecretvalue(value)) then return nil end
	return value
end

local function Cvar(name) return tostring(Plain(pcall(GetCVar, name))) end

-- Written for the walk, with CineMode off so they are "yours" (nil: the game's
-- default).
local WALK = { nameplateShowEnemies = "0", UnitNameHostleNPC = "1", nameplateMinAlpha = false,
	nameplateMaxAlpha = false, nameplateMinAlphaDistance = false, nameplateMaxAlphaDistance = false }

local function PutCVars(values)
	for name, value in pairs(values or {}) do pcall(SetCVar, name, value) end
end

local CVARS = { "nameplateShowAll", "nameplateShowEnemies", "UnitNameHostleNPC", "UnitNameNPC",
	"nameplateMaxDistance", "nameplateMinAlpha", "nameplateMaxAlpha", "nameplateMinAlphaDistance",
	"nameplateMaxAlphaDistance", "nameplateOccludedAlphaMult" }

-- One hostile plate now: its state in words, and whether its name shows.
local function Read(plate, unit)
	local alpha = Plain(pcall(plate.GetAlpha, plate))
	local near = Plain(pcall(CheckInteractDistance, unit, 4)) == true
	local ok, words, ours = pcall(ns.DescribePlateSight, plate)
	local game = plate.UnitFrame and plate.UnitFrame.name
	local gameAlpha = game and Plain(pcall(game.GetAlpha, game))
	local gameShown = game and Plain(pcall(game.IsVisible, game)) == true and (tonumber(gameAlpha) or 0) > 0.05
	local shows = (ok and ours == true) or gameShown or false
	return ("within28 %s, %s, game's name %s"):format(tostring(near), ok and tostring(words) or "?",
		tostring(gameShown or false)), shows, near, tonumber(alpha)
end

-- (Players with odd values, 2026-12-21: a name went at one min alpha and came
-- back at another. Each variant: the plate settings at the game's defaults,
-- then these over them. Distance as this character has it unless named.)
local FADES = { "nameplateMinAlpha", "nameplateMaxAlpha", "nameplateOccludedAlphaMult",
	"nameplateNotSelectedAlpha", "nameplateSelectedAlpha", "nameplateMinAlphaDistance",
	"nameplateMaxAlphaDistance" }
local VARIANTS = {
	{ "game defaults", {} },
	{ "min alpha 1", { nameplateMinAlpha = "1" } },
	{ "min alpha 0.3", { nameplateMinAlpha = "0.3" } },
	{ "max alpha 0.7", { nameplateMaxAlpha = "0.7" } },
	{ "wall fade off", { nameplateOccludedAlphaMult = "1" } },
	{ "range 41", { nameplateMaxDistance = "41" } },
}
local TARGETED = {
	{ "targeting, game defaults", {} },
	{ "targeting, others faded 0.5", { nameplateNotSelectedAlpha = "0.5" } },
	{ "targeting, min alpha 1", { nameplateMinAlpha = "1" } },
}
-- The game's five NPC Names choices, as its menu writes them
-- (Blizzard_SettingsDefinitions_Frame/Nameplates.lua): special, all, hostile,
-- interactive; and whether that choice names enemies.
local CHOICES = {
	{ "Quest NPCs", { "1", "0", "0", "0" }, false },
	{ "Hostile and Quest", { "1", "0", "1", "0" }, true },
	{ "Hostile, Quest, Interactive", { "1", "0", "1", "1" }, true },
	{ "All NPCs", { "0", "1", "0", "0" }, true },
	{ "None", { "0", "0", "0", "0" }, false },
}
local CHOICE_CVARS = { "UnitNameFriendlySpecialNPCName", "UnitNameNPC", "UnitNameHostleNPC",
	"UnitNameInteractiveNPC" }

local function Default(name)
	local get = C_CVar and C_CVar.GetCVarDefault or GetCVarDefault
	return Plain(pcall(get, name))
end

-- Names alone with CineMode on, and what's yours kept for after. False: skip.
local function NamesAloneUp(r, extraCVars)
	r:Set("handlePlates", false)
	r:Set("handleNames", true)
	r:Set("namesAlone", true)
	r:Set("followEnemyNames", true)
	r:Set("nameAlwaysHostileNPCs", true)
	r:Set("nameAlwaysNeutralNPCs", true)
	if not ns.TestSteps.Cine(r, false) then return nil end
	local was = {}
	for name in pairs(WALK) do was[name] = Plain(pcall(GetCVar, name)) end
	for _, name in ipairs(extraCVars) do was[name] = Plain(pcall(GetCVar, name)) end
	r:Keep("gapCVars", was)
	PutCVars({ nameplateShowEnemies = "0", UnitNameHostleNPC = "1" })
	if not ns.TestSteps.Cine(r, true) then return nil end
	return was
end

local function PutBack(r, was)
	ns.TestSteps.Cine(r, false)
	PutCVars(was)
	ns.TestSteps.Cine(r, true)
end

-- Every hostile (or neutral) plate up now.
local function Hostiles()
	local found = {}
	local ok, list = pcall(C_NamePlate.GetNamePlates)
	if not (ok and type(list) == "table") then return found end
	for _, plate in ipairs(list) do
		local unit = ns.TestSteps.UnitOf(plate)
		if unit and Plain(pcall(UnitCanAttack, "player", unit)) == true then
			found[#found + 1] = { plate = plate, unit = unit, id = Plain(pcall(UnitGUID, unit)) or unit }
		end
	end
	return found
end

-- Waits until you stand still with a hostile plate within 28 yards whose alpha
-- the step wants (qa865: clicked Ready while running, six variants saw no mob).
local function WaitNear(r, text, wanted)
	local function Ready()
		if Plain(pcall(GetUnitSpeed, "player")) ~= 0 then return false end
		for _, mob in ipairs(Hostiles()) do
			local _, _, near, alpha = Read(mob.plate, mob.unit)
			if near and alpha and wanted(alpha) then return true end
		end
		return false
	end
	-- (Already so: the kit would wait for it to change first.)
	if not Ready() then r:WaitFor(text, { check = Ready }) end
end

-- One variant: set, wait out the hide delay and fade, log every plate. Hands
-- each (mob, name shows, within 28 yards) to seen.
local function Variant(r, label, over, was, seen)
	local values = {}
	for _, name in ipairs(FADES) do values[name] = Default(name) end
	values.nameplateMaxDistance = was.nameplateMaxDistance
	for name, value in pairs(over) do values[name] = value end
	PutCVars(values)
	r:Sleep((tonumber(ns.db.plateNameHideDelay) or 1.5) + (tonumber(ns.db.plateNameFadeTime) or 0.5) + 1)
	local read = {}
	for _, name in ipairs(FADES) do read[#read + 1] = name:gsub("nameplate", "") .. " " .. Cvar(name) end
	read[#read + 1] = "MaxDistance " .. Cvar("nameplateMaxDistance")
	r:Log(("== %s: %s"):format(label, table.concat(read, ", ")))
	-- (The rule as built: under the lowest fade a plate in view can have.)
	local low = 1
	for _, name in ipairs(ns.plateSightNear.FADES) do
		local value = tonumber(Cvar(name))
		if value and value >= 0 and value < low then low = value end
	end
	local planned = low - 0.05
	for i, mob in ipairs(Hostiles()) do
		-- (seen's last: the name did what the rule says for that alpha.)
		local words, shows, near, alpha = Read(mob.plate, mob.unit)
		r:Log(("mob %d %s, reaction %s: NAME %s, alpha %.2f, hides at under %.2f; %s"):format(i,
			tostring(Plain(pcall(UnitName, mob.unit))), tostring(Plain(pcall(UnitReaction, mob.unit, "player"))),
			shows and "SHOWS" or "HIDDEN", alpha or -1, planned, words))
		seen(mob, shows, near, alpha, shows == ((alpha or 1) >= planned))
	end
	r:Shot(label)
end

ns.TestKit.Define({
	name = "namegap",
	key = "nameGapTest",
	title = "Enemy names by distance",
	about = "one walk toward enemies, to see where their names drop out",
	needs = "Hostile mobs close by (and a yellow one if you can), and a wall or hill to stand behind",
	cineMode = true,
	settings = { "handlePlates", "handleNames", "namesAlone", "followEnemyNames" },
	cvars = CVARS,
	files = { "Plates/PlateParts.lua", "Effects.lua" },
	context = function()
		return ("yours: Nameplates page %s, Names %s, names alone %s, Respect Blizzard (enemy names) %s, "
			.. "Name Style %s, hide delay %s"):format(tostring(ns.db.handlePlates), tostring(ns.db.handleNames),
			tostring(ns.db.namesAlone), tostring(ns.db.followEnemyNames), tostring(ns.db.plateNameStyle),
			tostring(ns.db.plateNameHideDelay))
	end,
	putBack = function(extra)
		if not InCombatLockdown() then PutCVars(extra.gapCVars) end
	end,
	steps = {
		-- (The hunter friend's log, 2026-12-21: their own NPC names setting is
		-- All NPCs, the Hostile and Neutral names rows ticked, Friendly not.
		-- CineMode holds All NPCs off: is the enemy one on in its place?)
		{ key = "allnpcs", title = "far enemy names with All NPC names",
			proven = "namegap q58fa: UnitNameHostleNPC 1 with CineMode on, far enemies named", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			if not ns.TestSteps.Cine(r, false) then return end
			local was = {}
			for _, name in ipairs({ "UnitNameNPC", "UnitNameHostleNPC" }) do was[name] = Plain(pcall(GetCVar, name)) end
			r:Keep("gapCVars", was)
			r:Set("handleNames", true)
			r:Set("followEnemyNames", true)
			r:Set("followFriendlyNPCNames", true)
			r:Set("nameAlwaysHostileNPCs", true)
			r:Set("nameAlwaysNeutralNPCs", true)
			r:Set("nameAlwaysFriendlyNPCs", false)
			-- (The game's own "All NPC Names" choice, as its menu writes it.)
			PutCVars({ UnitNameNPC = "1", UnitNameHostleNPC = "0" })
			r:WaitFor("Stand well away from hostile mobs (60 yards or so), looking at them, then click Ready",
				{ buttons = { "Ready" } })
			r:Shot("CineMode off, All NPC names: far enemy names")
			if not ns.TestSteps.Cine(r, true) then return end
			local all, hostile = Cvar("UnitNameNPC"), Cvar("UnitNameHostleNPC")
			r:Log(("CineMode on: UnitNameNPC %s, UnitNameHostleNPC %s"):format(all, hostile))
			r:Shot("CineMode on: far enemy names")
			r:Verdict(all == "1" or hostile == "1", "CineMode leaves a game setting on that names far enemies")
			ns.TestSteps.Cine(r, false)
			PutCVars(was)
			ns.TestSteps.Cine(r, true)
		end },
		{ key = "walk", title = "walk toward enemies",
			proven = "namegap q58fa: no name hidden within 28 yards at min alpha 0.6", run = function(r)
			local was
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			-- (Names alone, the game's hostile names and plates on: the state
			-- the reports describe, whatever this character has.)
			r:Set("handlePlates", false)
			r:Set("handleNames", true)
			r:Set("namesAlone", true)
			r:Set("followEnemyNames", true)
			if not ns.TestSteps.Cine(r, false) then return end
			was = {}
			for name in pairs(WALK) do was[name] = Plain(pcall(GetCVar, name)) end
			r:Keep("gapCVars", was)
			local GetDefault = C_CVar and C_CVar.GetCVarDefault or GetCVarDefault
			for name, value in pairs(WALK) do
				value = value or Plain(pcall(GetDefault, name))
				if value then pcall(SetCVar, name, value) end
			end
			if not ns.TestSteps.Cine(r, true) then return end
			local line = {}
			for _, name in ipairs(CVARS) do line[#line + 1] = name .. " " .. Cvar(name) end
			r:Log("game settings for the walk: " .. table.concat(line, ", "))

			local seen, gaps = {}, {}
			local nextShot, started = 0, GetTime()
			local plates, nearCrossed, hostileSeen = 0, false, 0
			local wall = (tonumber(Cvar("nameplateOccludedAlphaMult")) or 0.4) + 0.01
			local function Sample()
				local now = GetTime()
				local ok, list = pcall(C_NamePlate.GetNamePlates)
				if not (ok and type(list) == "table") then return end
				local present = {}
				for _, plate in ipairs(list) do
					local unit = ns.TestSteps.UnitOf(plate)
					if unit and Plain(pcall(UnitCanAttack, "player", unit)) == true then
						local id = Plain(pcall(UnitGUID, unit)) or unit
						present[id] = true
						local words, shows, near, alpha = Read(plate, unit)
						local s = seen[id]
						if not s then
							hostileSeen = hostileSeen + 1
							s = { n = hostileSeen, far = false }
							seen[id] = s
						end
						-- (A wall's dim hides a name by design, and it comes back a
						-- moment after: only a plate a second clear of walls counts.)
						if alpha and alpha < wall then s.walled = now end
						-- (Only a name alone can be hidden by the rule.)
						local alone = words:find("body share 0", 1, true) ~= nil
						if alone and not near then s.far = true elseif alone and s.far then nearCrossed = true end
						local state = ("%s %s %s %s %.1f"):format(tostring(near), tostring(shows), tostring(alone),
							words:match("sight [^,]+") or "?", alpha or -1)
						if state ~= s.state or s.gone then
							s.state, s.gone = state, nil
							r:Log(("%6.1f mob %d %s: NAME %s, %s"):format(now - started, s.n,
								tostring(Plain(pcall(UnitName, unit))), shows and "SHOWS" or "HIDDEN", words))
						end
						-- (The bug: hidden, within 28 yards, the plate only distance dimmed.)
						if not shows and near and alpha and alpha < 0.99 and now - (s.walled or -10) > 1 then
							gaps[s.n] = (gaps[s.n] or 0) + NEAR_STEP
						end
					end
				end
				for id, s in pairs(seen) do
					if not present[id] and not s.gone then
						s.gone = true
						r:Log(("%6.1f mob %d: plate gone"):format(now - started, s.n))
					end
				end
				plates = #list
			end

			r:Prompt("Find hostile mobs far off in the open. Walk slowly toward them, target nothing, "
				.. "stop before they attack, then click Done")
			local done = false
			r:Buttons({ { label = "Done", click = function() done = true end } })
			while not done do
				Sample()
				if GetTime() >= nextShot then
					nextShot = GetTime() + SHOT_EVERY
					r:Log(("%6.1f shot, %d plates up"):format(GetTime() - started, plates))
					r:Shot("walking toward enemies")
				end
				r:Sleep(NEAR_STEP)
			end
			r:Buttons()

			local total = {}
			for n, secs in pairs(gaps) do total[#total + 1] = ("mob %d %.1f s"):format(n, secs) end
			r:Log(("hostile plates seen %d; hidden within 28 yards with the plate dimmed: %s"):format(hostileSeen,
				#total > 0 and table.concat(total, ", ") or "none"))
			if not nearCrossed then
				return r:Skip("no name alone was followed from past 28 yards to within it (see body share in the lines)")
			end
			r:Verdict(#total == 0, "no name hidden within 28 yards while its plate was only distance dimmed")
			ns.TestSteps.Cine(r, false)
			PutCVars(was)
		end },
		{ key = "odd", title = "odd plate settings, enemies in plain view", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			local extra = { "nameplateMaxDistance" }
			for _, name in ipairs(FADES) do extra[#extra + 1] = name end
			local was = NamesAloneUp(r, extra)
			if not was then return end
			WaitNear(r, "Run up to hostile mobs in plain view (20 yards or so), target nothing, and stand still",
				function(alpha) return alpha > 0.41 end)
			local nearSeen, hidden = 0, {}
			local label
			local function Seen(_, _, near, _, right)
				if not near then return end
				nearSeen = nearSeen + 1
				if not right then
					hidden[label] = true
				end
			end
			for _, variant in ipairs(VARIANTS) do
				label = variant[1]
				Variant(r, label, variant[2], was, Seen)
			end
			if ns.TestSteps.Need(r, "enemyTarget") then
				for _, variant in ipairs(TARGETED) do
					label = variant[1]
					Variant(r, label, variant[2], was, Seen)
				end
			else
				r:Skip("no enemy targeted: the targeting variants")
			end
			PutBack(r, was)
			if nearSeen == 0 then return r:Skip("no hostile plate within 28 yards") end
			local list = {}
			for name in pairs(hidden) do list[#list + 1] = name end
			r:Verdict(#list == 0, "within 28 yards a name hides only under the rule's alpha; wrong under: "
				.. (#list > 0 and table.concat(list, "; ") or "none"))
		end },
		{ key = "wall", title = "odd plate settings, enemies behind a wall", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			local extra = { "nameplateMaxDistance" }
			for _, name in ipairs(FADES) do extra[#extra + 1] = name end
			local was = NamesAloneUp(r, extra)
			if not was then return end
			WaitNear(r, "Target nothing. Stand still within 20 yards of a hostile mob with a wall or hill between you",
				function(alpha) return alpha <= 0.41 end)
			local count, shown, wrong = 0, 0, 0
			local first = true
			for _, variant in ipairs(VARIANTS) do
				Variant(r, "behind a wall, " .. variant[1], variant[2], was, function(_, shows, near, alpha, right)
					if near and not right then wrong = wrong + 1 end
					if first and near and alpha and alpha <= 0.41 then
						count = count + 1
						if shows then shown = shown + 1 end
					end
				end)
				first = false
			end
			PutBack(r, was)
			if count == 0 then return r:Skip("no plate within 28 yards read as behind a wall at the defaults") end
			r:Verdict(shown == 0 and wrong == 0, ("at the game's defaults, names behind a wall are hidden "
				.. "(%d of %d showed; %d wrong for their alpha)"):format(shown, count, wrong))
		end },
		{ key = "choices", title = "each NPC Names choice, far enemies", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Set("followFriendlyNPCNames", true)
			r:Set("nameAlwaysHostileNPCs", true)
			r:Set("nameAlwaysNeutralNPCs", true)
			r:Set("nameAlwaysFriendlyNPCs", false)
			r:WaitFor("Look at hostile mobs more than 20 yards off (a yellow one too if you can), then click Ready",
				{ buttons = { "Ready" } })
			local extra = { "nameplateMaxDistance" }
			for _, name in ipairs(CHOICE_CVARS) do extra[#extra + 1] = name end
			local was = NamesAloneUp(r, extra)
			if not was then return end
			local lost = {}
			for _, choice in ipairs(CHOICES) do
				if not ns.TestSteps.Cine(r, false) then break end
				local values = { nameplateMaxDistance = "20" }
				for i, name in ipairs(CHOICE_CVARS) do values[name] = choice[2][i] end
				PutCVars(values)
				if not ns.TestSteps.Cine(r, true) then break end
				r:Sleep(2)
				local read = {}
				for _, name in ipairs(CHOICE_CVARS) do read[#read + 1] = name .. " " .. Cvar(name) end
				r:Log(("choice %s, CineMode on: %s"):format(choice[1], table.concat(read, ", ")))
				if choice[3] and Cvar("UnitNameNPC") ~= "1" and Cvar("UnitNameHostleNPC") ~= "1" then
					lost[#lost + 1] = choice[1]
				end
				r:Shot("CineMode on, choice " .. choice[1] .. ", plate range 20")
			end
			PutBack(r, was)
			r:Verdict(#lost == 0, "every choice that names enemies still does in CineMode; lost under: "
				.. (#lost > 0 and table.concat(lost, "; ") or "none"))
		end },
	},
})
