-- The Target line's rule from the Cinema nameplates is just "enemy" (2026-12-30, the user: new installs and Resets only):
--   python -I Tools/offline/many.py "targetstartrule forever" "targetstartrule retail" "targetstartrule forever new" "targetstartrule retail new"
-- 1 it says what the four kind words said, for every target, in a fight, in the Calm Timer and out; 2 a new install's and a
-- Reset's rule; 3 a player from before keeps the old text, and it still matches its choice (the welcome window's Cinematic layout).
-- luacheck: ignore 111 112 113 121 122 212
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local OLD, ROW = "enemyplayer or hostilenpc or neutralplayer or neutralnpc", "plate:YourTarget"
local fails, checks = 0, 0
local function Is(what, got, want)
	checks = checks + 1
	if got == want then return end
	fails = fails + 1
	print(("FAIL %s%s: %s (%s, not %s)"):format(client, new and ", new" or "", what, tostring(got), tostring(want)))
end
if not new then
	CinematicDB = { profile = "Mine", liveProfile = "Mine", profileChosen = true, frameRules = { [ROW] = OLD },
		profiles = { Mine = { frameRules = { [ROW] = OLD } }, Other = { frameRules = { [ROW] = OLD } } },
		profileResetPoints = { Other = { frameRules = { [ROW] = OLD } } } }
	-- (Saved by the version right before this one: every once-only step done.)
	local file = assert(io.open("Migrations.lua", "rb"))
	for key in file:read("*a"):gmatch("%f[%w]db%.([%a]+V%d+) = true") do CinematicDB[key] = true end
	file:close()
end
local ns = dofile("Tools/offline/load.lua")(client)
local db = ns.db
Is("no update failed", ns.migrationErrors and table.concat(ns.migrationErrors, "; "), nil)

-- 3. (First: nothing touched yet.)
if not new then
	Is("live keeps its text", db.frameRules[ROW], OLD)
	Is("a saved profile keeps it", db.profiles.Other.frameRules[ROW], OLD)
	Is("a reset point keeps it", db.profileResetPoints.Other.frameRules[ROW], OLD)
end

-- 2. Every built-in and choice that wrote the old text.
ns.SwitchProfileLayout = function() end -- (no Edit Mode here)
local found = 0
for _, profile in ipairs(ns.BUILTIN_PROFILES or {}) do
	local rule = (ns.ProfileBase(profile.name).frameRules or {})[ROW]
	Is(profile.name .. "'s start", rule, ns.ProfileHasModule(profile.name, "pure-plates") and "enemy" or nil)
end
for _, choice in ipairs(ns.SLOT_CHOICES.frames.choices) do
	ns.ApplyPart("frames", choice.part)
	local rule = db.frameRules[ROW]
	Is("no choice writes the old text: " .. choice.part, rule == OLD, false)
	if rule == "enemy" then
		found = found + 1
		Is(choice.part .. " matches itself", ns.SlotPartMatches("frames", choice.part), true)
		db.frameRules[ROW] = OLD
		Is(choice.part .. " matches with the old text", ns.SlotPartMatches("frames", choice.part), true)
		db.frameRules[ROW] = "hostilenpc"
		Is(choice.part .. " doesn't with a rule of theirs", ns.SlotPartMatches("frames", choice.part), false)
		db.frameRules[ROW] = "enemy"
		ns.RunMigrations()
		Is(choice.part .. " after the updates run again", db.frameRules[ROW], "enemy")
	end
end
Is("choices with the rule found", found > 0, true)

-- 1.
local now, moment, unit = 5000, "quiet", nil
GetTime = function() return now end
InCombatLockdown = function() return moment == "fight" end
UnitAffectingCombat = function(u) return u == "player" and moment == "fight" end
ns.InCalm = function() return moment == "calm" end
UnitExists = function(u) return u == "player" or u == "target" and unit ~= nil end
UnitGUID = function(u) return u == "target" and unit and "Unit-target" or nil end
UnitIsUnit = function(a, b) return a == b end
UnitIsDeadOrGhost = function(u) return u == "target" and unit and unit.dead or false end
UnitIsPlayer = function(u) return u == "player" or unit and unit.player or false end
UnitCanAttack = function(_, u) return u == "target" and unit and unit.attack or false end
UnitIsFriend = function(_, u) return u == "target" and unit and unit.friend or false end
UnitReaction = function() return unit and unit.reaction or 5 end
ns.HasTarget = function() return unit ~= nil end
local was, is = ns.CompileRule(OLD), ns.CompileRule("enemy")
local yes = 0
local function Both(what)
	for _, when in ipairs({ "quiet", "fight", "calm" }) do
		moment, now = when, now + 60
		ns.RefreshRuleFacts()
		local facts = ns.RuleFactsNow()
		local a, b = was(facts) and true or false, is(facts) and true or false
		if b then yes = yes + 1 end
		Is(what .. ", " .. when, b, a)
	end
end
Both("no target")
for mix = 0, 15 do
	for reaction = 1, 8 do
		unit = { player = mix % 2 == 1, attack = math.floor(mix / 2) % 2 == 1, friend = math.floor(mix / 4) % 2 == 1, dead = mix >= 8, reaction = reaction }
		-- (One you can attack and is your friend isn't a unit the game has.)
		if not (unit.attack and unit.friend) then
			Both(("player %s, attack %s, friend %s, dead %s, reaction %d"):format(tostring(unit.player), tostring(unit.attack),
				tostring(unit.friend), tostring(unit.dead), reaction))
		end
	end
end
Is("some targets are enemies", yes > 0, true)
print(("targetstartrule %s%s: %d choices with the rule, %d yes, %d checks, %d failed"):format(client, new and " new" or "", found, yes, checks, fails))
os.exit(fails == 0 and 0 or 1)
