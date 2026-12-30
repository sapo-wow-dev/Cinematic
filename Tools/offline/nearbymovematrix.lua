-- "Enemies, any distance" folded into Enemy players and Hostile NPCs (2026-12-29: Migrations.lua's nearbyIntoKindsV1,
-- ns.NearbyForImport, and the Distance line's clicks):
--   python -I Tools/offline/many.py "nearbymovematrix forever" "nearbymovematrix retail" "nearbymovematrix forever new" "nearbymovematrix retail new"
-- 1. A player from before: moved wherever the line was on Always at any distance and nothing else had a say; left alone with
--    a distance, a rule, When ticks, or a Target line that hides such a target. Live, profiles, reset points, backups, codes.
-- 2. The names the game itself draws are held off as before the move, in every place, in fights and out, for every set of ticks.
-- 3. The page: no line at Any, "Enemies within 20 yd" with a distance, and there and back changes no setting.
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails, checks = 0, 0
local function Is(name, now, want)
	checks = checks + 1
	if now == want then return end
	fails = fails + 1
	if fails <= 30 then print(("FAIL %s%s: %s (%s, not %s)"):format(client, new and ", new" or "", name, tostring(now), tostring(want))) end
end
local KEYS = { "plateAlwaysNearbyEnemies", "plateAlwaysEnemies", "plateAlwaysEnemyNPCs", "plateNearWasPlayers", "plateNearWasMobs" }
local function Said(t) local out = {} for i, key in ipairs(KEYS) do out[i] = t[key] == nil and "-" or t[key] and "1" or "0" end return table.concat(out) end
local MOVED, LINE, OFF = "01111", "10000", "00000"
local COVERS = "enemyplayer or hostilenpc or neutralplayer or neutralnpc"
-- name -> { what it saved, what it has after }
local CASES = {
	Any = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true }, MOVED },
	Unsaid = { { plateNearYards = 0 }, MOVED },
	Junk = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true, plateCombatNearbyEnemies = true, plateInCitiesNearbyEnemies = true }, MOVED },
	Covers = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true, frameRules = { ["plate:YourTarget"] = COVERS } }, MOVED },
	Mine = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true, plateAlwaysEnemyNPCs = true }, "01110" },
	Yards = { { plateNearYards = 20, plateAlwaysNearbyEnemies = true }, LINE },
	YardsUnsaid = { { plateNearYards = 20 }, LINE },
	Never = { { plateNearYards = 0, plateAlwaysNearbyEnemies = false }, OFF },
	NeverMine = { { plateNearYards = 0, plateAlwaysNearbyEnemies = false, plateAlwaysEnemies = true, plateAlwaysEnemyNPCs = true }, "01100" },
	When = { { plateNearYards = 0, plateAlwaysNearbyEnemies = false, plateCombatNearbyEnemies = true }, OFF },
	Rule = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true, frameRules = { ["plate:NearbyEnemies"] = "combat" } }, LINE },
	KindRule = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true, frameRules = { ["plate:EnemyNPCs"] = "combat" } }, LINE },
	Target = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true, plateAlwaysYourTarget = false }, LINE },
	TargetRule = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true, frameRules = { ["plate:YourTarget"] = "hostilenpc" } }, LINE },
	-- ("enemy" in a store from before was out of fights only; as a built-in's own start, 2026-12-30, it covers.)
	TargetEnemy = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true, frameRules = { ["plate:YourTarget"] = "enemy" } }, LINE },
	["Cinema"] = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true }, MOVED },
	TargetNot = { { plateNearYards = 0, plateAlwaysNearbyEnemies = true, frameRules = { ["plate:YourTarget"] = COVERS .. " and not combat" } }, LINE },
}
local function Copy(t) local out = {} for k, v in pairs(t) do out[k] = type(v) == "table" and Copy(v) or v end return out end
if not new then
	CinematicDB = Copy(CASES.Any[1])
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true, profiles = { Live = Copy(CASES.Any[1]) },
		profileResetPoints = {}, profileBackups = {}, deletedProfiles = { Gone = { backups = {} } } }) do CinematicDB[key] = value end
	for name, case in pairs(CASES) do
		CinematicDB.profiles[name] = Copy(case[1])
		CinematicDB.profiles["wrapped " .. name] = { settings = Copy(case[1]) }
		CinematicDB.profileResetPoints[name] = Copy(case[1])
		CinematicDB.profileBackups[name] = { { settings = Copy(case[1]) } }
	end
	CinematicDB.deletedProfiles.Gone.backups[1] = { settings = Copy(CASES.Any[1]) }
	-- (Saved by the version right before this one: every older once-only step done, ours not; each profile's own marks too.)
	local file = assert(io.open("Migrations.lua", "rb"))
	local steps = file:read("*a")
	file:close()
	for key in steps:gmatch("%f[%w]db%.([%a]+V%d+) = true") do
		if key ~= "nearbyIntoKindsV1" then CinematicDB[key] = true end
	end
	for key in steps:gmatch("%f[%w]t%.([%a]+V%d+)") do
		for _, saved in pairs(CinematicDB.profiles) do saved[key] = true end
	end
end
local now, W = 1000, {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return W.fight or false end
end)
local db, S = ns.db, ns.ShowRow
Is("no update failed", ns.migrationErrors and table.concat(ns.migrationErrors, "; "), nil)
Is("the update marked done", db.nearbyIntoKindsV1, true)
Is("the start", Said(ns.DEFAULTS), MOVED)
Is("live", Said(db), MOVED)
-- 1.
if not new then
	for name, case in pairs(CASES) do
		Is("a profile, " .. name, Said(db.profiles[name]), case[2])
		Is("a wrapped one, " .. name, Said(db.profiles["wrapped " .. name].settings), case[2])
		Is("a reset point, " .. name, Said(db.profileResetPoints[name]), case[2])
		Is("a backup, " .. name, Said(db.profileBackups[name][1].settings), case[2])
	end
	Is("a deleted profile's backup", Said(db.deletedProfiles.Gone.backups[1].settings), MOVED)
	Is("ticks under its Always gone", db.profiles.Junk.plateCombatNearbyEnemies or db.profiles.Junk.plateInCitiesNearbyEnemies or false, false)
	Is("When ticks stay", db.profiles.When.plateCombatNearbyEnemies, true)
	db.plateAlwaysEnemies = false
	ns.RunMigrations()
	Is("Enemy players on Never after the update: stays", db.plateAlwaysEnemies, false)
	db.plateAlwaysEnemies = true
	ns.SwitchProfileLayout = function() end -- (no Edit Mode here)
	ns.ResetProfile()
	Is("a Reset", Said(db), MOVED)
end
local function Read(since, settings)
	settings = Copy(settings)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings
end
for name, case in pairs(CASES) do Is("a code from before, " .. name, Said(Read(20270127, case[1])), case[2]) end
Is("a code from before, no distance said", Said(Read(20270127, {})), MOVED)
Is("a code from when it was 30 yards", Said(Read(20270121, {})), LINE)
Is("a code from now", Said(Read(20270128, {})), "-----")

-- 2.
db.handlePlates, db.handleNames = true, true
for _, box in ipairs({ "followEnemyPlates", "followEnemyNames" }) do db[box] = false end
ns.GetPlaceType = function() return W.place end
ns.GetOptionPlace = function() return W.place ~= "world" and W.place or nil end
ns.InGroup = function() return W.group or false end
ns.IsPvPFlagged = function() return W.flagged or false end
ns.FightLingering = function() return W.calm or false end
ns.PlatesCinematic = function() return true end
local Facts = ns.RuleFactsNow
ns.RuleFactsNow = function() local facts = Facts() facts.enemy = W.enemy facts.friendly = nil return facts end
local held
local Apply = ns.ApplyCVarSet
ns.ApplyCVarSet = function(set, want) if set.key then held[#held + 1] = set.key .. (want and " off" or " left") end end
local function Names()
	local out = {}
	for _, place in ipairs({ "world", "dungeon", "pvp" }) do
		for mix = 0, 15 do
			W = { place = place, fight = mix % 2 == 1, calm = math.floor(mix / 2) % 2 == 1, enemy = math.floor(mix / 4) % 2 == 1 or nil,
				group = place ~= "world", flagged = mix >= 8 or place == "pvp" }
			now, held = now + 10, {}
			if ns.cvarsSeen then ns.cvarsSeen.settings = nil end
			ns.BumpSettings()
			ns.UpdateCVars(true, W.fight)
			out[#out + 1] = place .. mix .. ": " .. table.concat(held, ", ")
		end
	end
	return out
end
local TICKS = { "plateCombat", "plateCombatPvP", "plateCinematic", "plateInPvP", "plateInBGs", "plateInInstances", "plateGroup", "plateTargetEnemy" }
local WAYS = { {}, TICKS }
for _, tick in ipairs(TICKS) do WAYS[#WAYS + 1] = { tick } end
local seen = 0
for _, names in ipairs({ true, false }) do
	db.nameAlwaysEnemies = names
	for _, way in ipairs(WAYS) do
		for _, kind in ipairs({ "Enemies", "EnemyNPCs" }) do for _, tick in ipairs(TICKS) do db[tick .. kind] = false end end
		for _, tick in ipairs(way) do db[tick .. "Enemies"], db[tick .. "EnemyNPCs"] = true, true end
		db.plateNearYards, db.plateAlwaysNearbyEnemies = 0, true
		db.plateAlwaysEnemies, db.plateAlwaysEnemyNPCs, db.plateNearWasPlayers, db.plateNearWasMobs = false, false, false, false
		local before = Names()
		ns.NearbyIntoKinds(db)
		Is("moved with " .. table.concat(way, " "), Said(db), MOVED)
		for i, line in ipairs(Names()) do
			seen = seen + #line
			Is("the game's names, " .. table.concat(way, " "), line, before[i])
		end
	end
end
Is("names looked at", seen > 10000, true)
ns.ApplyCVarSet, W = Apply, { place = "world" }

-- 3.
ns.BumpSettings()
for _, entry in ipairs(ns.lazySettingsPages) do if entry.name == "Nameplates" then entry.Make("nearbymovematrix") end end
local P = ns.showPages.Nameplates
local near, page = P.lineOf.near, P.page
P.Fold(near.group, true)
local function Paint() P.Layout() P.kit.Refresh() end
local function Click(yards)
	P.OpenLine("render")
	for _, chip in ipairs(P.controls.plateNearYards.chips) do
		if chip.words:GetText() == (yards == 0 and ns.L["Any"] or yards .. " yd") then chip:GetScript("OnClick")(chip, "LeftButton") end
	end
	P.Open(P.lineOf.render, false)
	Paint()
	Is(yards .. " yd picked", db.plateNearYards, yards)
end
for _, way in ipairs(WAYS) do
	for _, kind in ipairs({ "Enemies", "EnemyNPCs" }) do for _, tick in ipairs(TICKS) do db[tick .. kind] = false end end
	for _, tick in ipairs(way) do db[tick .. "Enemies"] = true end
	Paint()
	Is("no line at Any", near:IsShown(), false)
	Is("the heading at Any", page.Sum("plates", near.group):find(ns.L["Nearby"], 1, true), nil)
	Click(20)
	Is("20 yd: the line has it", Said(db), "10011")
	Is("20 yd: its line", near:IsShown() and near.text:GetText(), "Enemies within 20 yd")
	Click(30)
	Is("30 yd: its words", near.text:GetText(), "Enemies within 30 yd")
	for _, tick in ipairs(way) do Is("their own ticks stay", db[tick .. "Enemies"], true) end
	Click(0)
	Is("Any again", Said(db), MOVED)
	Is("Any again: no line", near:IsShown(), false)
end
S.SetNever(P.lineOf.enemies.rows.plates)
Click(20)
Is("players on Never: a distance brings none back", Said(db), "00111")
Is("and its line is there to turn on", near:IsShown(), true)
S.SetAlways(near.rows.plates)
Click(0)
Is("then Any: both", Said(db):sub(1, 3), "011")
near.openSection()
Is("asked for by a search: in sight", near:IsShown(), true)
print(("%s%s: %d checks, %d failed"):format(client, new and ", new" or "", checks, fails))
print(fails == 0 and "ALL PASS" or fails .. " FAIL")
os.exit(fails == 0 and 0 or 1)
