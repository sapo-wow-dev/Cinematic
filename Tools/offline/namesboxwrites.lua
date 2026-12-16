-- What the Names page's Respect Blizzard boxes let its rows write to the game's name options
-- (Plates/FollowGame.lua's KeepsName, Effects.lua's SyncNameRow and EnsureNameRows):
--   python -I Tools/offline/run.py Tools/offline/namesboxwrites.lua [forever|retail] < /dev/null
-- Every combination of the three boxes x the game's five NPC Names choices x each row ticked on and
-- then off x the other rows ticked or not:
--   a ticked box: none of its options ever written. All NPCs (UnitNameNPC) is one option for two tabs:
--     not written while either NPC tab's box is ticked.
--   a box ticked after its rows wrote: its options back as they were, the other boxes' as written.
--   a box unticked: its ticked rows' options on, none turned off; in a fight, once it ends.
-- Told when KeepsName is broken (the second run must fail). Written 2026-12-15.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local cvars, fight = {}, false
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(wow)
	local gameGet = GetCVar
	GetCVar = function(name)
		local value = cvars[name:lower()]
		if value ~= nil then return value end
		return gameGet(name)
	end
	SetCVar = function(name, value)
		assert(not (fight and name:find("^UnitName")), "a name option written in a fight: " .. name)
		local was = cvars[name:lower()]
		cvars[name:lower()] = tostring(value)
		if was ~= tostring(value) then wow.Fire("CVAR_UPDATE", name, tostring(value)) end
		return true
	end
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	InCombatLockdown = function() return fight end
end)
local E, F, N = "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames"
-- By hand: each option, the boxes that keep it yours.
local KEEP = {
	UnitNameOwn = { F }, UnitNameFriendlyPlayerName = { F }, UnitNameFriendlyMinionName = { F }, UnitNameFriendlyPetName = { F },
	UnitNameFriendlyGuardianName = { F }, UnitNameFriendlyTotemName = { F },
	UnitNameEnemyPlayerName = { E }, UnitNameEnemyMinionName = { E }, UnitNameEnemyPetName = { E },
	UnitNameEnemyGuardianName = { E }, UnitNameEnemyTotemName = { E }, UnitNameNonCombatCreatureName = { E },
	UnitNameHostleNPC = { E }, UnitNameInteractiveNPC = { N }, UnitNameFriendlySpecialNPCName = { N },
	UnitNameNPC = { E, N }, UnitNameFocused = { E, F, N },
}
-- The dropdown's choices: quest, hostile, interactive, all.
local CHOICES = { quest = "1000", hostile = "1100", interactive = "1110", all = "0001", none = "0000" }
local NPC = { "UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameNPC" }
local PREFIXES = { "nameAlways", "nameGroup", "nameCombat", "nameCombatPvP", "nameKeep", "nameInCities", "nameInInstances",
	"nameInPvP", "nameInBGs", "nameTargetEnemy", "nameTargetFriendly" }
local groups = {}
for _, group in ipairs(ns.NAME_GROUPS) do
	if not group.mouse and group.key ~= "Guild" then groups[#groups + 1] = group end
end
local fails, cells, quiet = 0, 0, false
local function Cell(name, ok, detail)
	cells = cells + 1
	if not ok then
		fails = fails + 1
		if fails <= 12 and not quiet then print("FAIL " .. name .. ": " .. tostring(detail)) end
	end
end
local function Kept(cvar, boxes)
	for _, box in ipairs(KEEP[cvar]) do if boxes[box] then return true end end
	return false
end
local function Setup(boxes, choice, others)
	fight = false
	ns.db.handleNames, ns.db.handlePlates = true, true
	ns.db.frameRules = {} -- (a row with a rule counts as ticked: Service NPCs has one to start)
	ns.db.savedCVars, ns.db.cvarsBefore, ns.db.cvarsOursChars = {}, nil, nil;
	(ns.chardb or ns.db).cvarsOurs = nil
	for cvar in pairs(KEEP) do cvars[cvar:lower()] = "0" end
	for i, cvar in ipairs(NPC) do cvars[cvar:lower()] = choice:sub(i, i) end
	for _, box in ipairs({ E, F, N }) do ns.db[box] = boxes[box] or false end
	for _, group in ipairs(ns.NAME_GROUPS) do
		for _, key in ipairs(group.keys) do
			for _, prefix in ipairs(PREFIXES) do ns.db[prefix .. key] = false end
			ns.db["nameAlways" .. key] = others
		end
	end
	ns.BumpSettings()
	ns.follow.Changed()
end
local function Now() local now = {} for cvar in pairs(KEEP) do now[cvar] = cvars[cvar:lower()] end return now end
local function Diff(was, want)
	local out = {}
	for cvar, value in pairs(Now()) do
		if want(cvar, was[cvar], value) then out[#out + 1] = ("%s %s -> %s"):format(cvar, was[cvar], value) end
	end
	table.sort(out)
	return table.concat(out, ", ")
end
local function RunAll()
	for bits = 0, 7 do
		local boxes = { [E] = bits % 2 == 1, [F] = math.floor(bits / 2) % 2 == 1, [N] = bits >= 4 }
		for choice, digits in pairs(CHOICES) do
			for _, others in ipairs({ true, false }) do
				local tag = ("%s: boxes %s%s%s, %s, others %s"):format(client, boxes[E] and "E" or "-", boxes[F] and "F" or "-",
					boxes[N] and "N" or "-", choice, others and "ticked" or "not")
				for _, group in ipairs(groups) do
					Setup(boxes, digits, others)
					local was = Now()
					for _, value in ipairs({ true, false }) do
						ns.db["nameAlways" .. group.keys[1]] = value
						ns.SyncNameRow(group)
						local bad = Diff(was, function(cvar, old, new) return Kept(cvar, boxes) and new ~= old end)
						Cell(("%s, %s %s"):format(tag, group.key, value and "ticked" or "unticked"), bad == "", bad)
					end
				end
				-- Each unticked box ticked: its options back, the others' left as written.
				for _, box in ipairs({ E, F, N }) do
					if not boxes[box] then
						Setup(boxes, digits, others)
						local was = Now()
						for _, group in ipairs(groups) do ns.SyncNameRow(group) end
						local written = Now()
						ns.follow.SetBox(box, true)
						local after = { [E] = boxes[E], [F] = boxes[F], [N] = boxes[N], [box] = true }
						local bad = Diff(was, function(cvar, old, new)
							if Kept(cvar, after) then return new ~= old end
							return new ~= written[cvar]
						end)
						Cell(tag .. ", " .. box .. " ticked after the rows wrote", bad == "", bad)
					else
						-- Unticked: on only, and only its own; what's ticked comes on.
						Setup(boxes, digits, others)
						local was = Now()
						ns.follow.SetBox(box, false)
						local after = { [E] = boxes[E], [F] = boxes[F], [N] = boxes[N], [box] = false }
						local bad = Diff(was, function(cvar, old, new)
							return new ~= old and (new ~= "1" or Kept(cvar, after) or not others)
						end)
						Cell(tag .. ", " .. box .. " unticked: on only", bad == "", bad)
						local player = box == E and "UnitNameEnemyPlayerName" or box == F and "UnitNameFriendlyPlayerName"
						if player and others then Cell(tag .. ", " .. box .. " unticked: its players' names on", GetCVar(player) == "1", "0") end
					end
				end
			end
		end
	end
end
RunAll()
-- In a fight: nothing written (SetCVar above would say), then as the fight ends.
Setup({ [E] = true, [F] = true, [N] = true }, CHOICES.quest, true)
fight = true
ns.follow.SetBox(E, false)
Cell("unticked in a fight: waits", GetCVar("UnitNameEnemyPlayerName") == "0", GetCVar("UnitNameEnemyPlayerName"))
fight = false
ns.UpdatePlates(false, 0.5)
Cell("the fight over: written", GetCVar("UnitNameEnemyPlayerName") == "1", GetCVar("UnitNameEnemyPlayerName"))
-- Its tab switched off, or the page: none written.
Setup({ [E] = true, [F] = true, [N] = true }, CHOICES.quest, true)
ns.db["tabOn:Nameplates:Names"] = false
ns.follow.SetBox(E, false)
Cell("unticked with its tab off: nothing written", GetCVar("UnitNameEnemyPlayerName") == "0", GetCVar("UnitNameEnemyPlayerName"))
ns.db["tabOn:Nameplates:Names"] = true
local good = fails == 0
print(("%s every cell (%d cells, %d fail)"):format(good and "PASS" or "FAIL", cells, fails))
quiet, fails, cells = true, 0, 0
local real = ns.follow.KeepsName
ns.follow.KeepsName = function(cvar) return cvar ~= "UnitNameNPC" and real(cvar) end
RunAll()
ns.follow.KeepsName = real
local told = fails > 0
print(("%s All NPCs no longer shared: told (%d fail)"):format(told and "PASS" or "FAIL", fails))
print(good and told and "ALL PASS" or "FAIL")
-- luacheck: pop
os.exit(good and told and 0 or 1) -- luacheck: ignore 122
