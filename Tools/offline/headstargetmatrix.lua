-- The Nameplates & Names picture against the game code itself, person by person (the audit of 2026-12-29):
--   python -I Tools/offline/many.py "headstargetmatrix forever" "headstargetmatrix retail"
-- What the picture has over a person is what Effects.lua's own PlateAlpha and PlateAlphasOnce give a nameplate of that kind
-- (reached as upvalues: never a copy of their rules), in every mix of its three buttons, targeted or not:
-- 1. the start; 2. one line on Always, the rest Never; 3. the same with a rule on the Target line's name; 4. random mixes;
-- 5. an option off in the game's own options; 7. Grouped alone, or a rule on group. 6. A clicked choice moves only the button it's about, and picks no target.
-- Not compared: names in dungeons and raids (the game draws those itself), a friendly nameplate there (all on or all off:
-- headsplacesmatrix.lua), critters, TRP3 players, your own name.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local now, W = 1000, { place = "world" }
local U = {} -- the one pretend unit
local OFF = {} -- (a game option -> true: off)
local tok = "nameplate1"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return now end
	InCombatLockdown = function() return W.combat or false end
	UnitAffectingCombat = function(u) return u == "player" and W.combat or false end
	UnitIsDeadOrGhost = function() return false end
	UnitExists = function(u) return u == "player" or u == tok or u == "target" and (W.enemy or W.friendly) and true or u=="pet" or false end
	UnitIsFriend = function() return U.friend or false end
	UnitIsPlayer = function() return U.player or false end
	UnitPlayerControlled = function() return U.controlled or false end
	UnitReaction = function() return U.reaction end
	UnitClassification = function() return U.minus and "minus" or "normal" end
	UnitGUID = function() return U.player and "Player-1-1" or "Creature-0-0-0-0-1-1" end
	UnitCanAttack = function() return not U.friend end
	UnitIsUnit = function(a, b) if b == "target" then return W.mine or false end if b == "pet" then return U.pet or false end return a == b end
	UnitPlayerOrPetInParty = function() return U.grouped or false end
	UnitPlayerOrPetInRaid = function() return false end
end)
local db, S = ns.db, ns.ShowRow
local Own = ns.follow.Own
ns.follow.Own = function(cvar)
	if cvar:find("^nameplateShow") and cvar ~= ns.follow.NAME_ONLY or cvar:find("^UnitName") then return OFF[cvar] and "0" or "1" end
	return Own(cvar)
end
ns.GetPlaceType = function() return W.place end
ns.GetOptionPlace = function() return W.place ~= "world" and W.place or nil end
ns.InGroup = function() return W.group or false end
ns.IsPvPFlagged = function() return W.flagged or false end
ns.HasTarget = function() return (W.enemy or W.friendly) and true or false end
ns.IsEnemyUnit = function() return not U.friend end
ns.FightLingering = function() return false end
ns.SoftPlateHidden = function() return false end
ns.HealVisionPlateUnit = nil
ns.QuestMobsShow = function() return false end
ns.PlateStyleOpacity = nil
ns.IsRecentAlly = function() return U.ally or false end
ns.RecentAllyHere = function() return true end
ns.IsTRP3Player = function() return U.trp or false end
ns.TRP3PlayersHere = function() return true end
ns.PlateFighting.Level = function() return U.fighting and 1 or 0 end
ns.PlateWithin.Level = function() return 1 end
ns.PlateServiceUnit = function() return U.service and db.plateServiceInn and true or false end
ns.PlateServiceMatch = function() return U.service and db.nameServiceInn and true or false, false end
for _, k in ipairs({"followEnemyPlates","followFriendlyPlates","followFriendlyNPCs","followEnemyNames","followFriendlyNames","followFriendlyNPCNames"}) do db[k] = false end
local function Find(fn, name)
	local queue, seen, at = { fn }, { [fn] = true }, 1
	for _, f in pairs(ns.plates) do if type(f) == 'function' and not seen[f] then seen[f] = true queue[#queue + 1] = f end end
	while queue[at] and at < 20000 do
		local f = queue[at] at = at + 1
		for i = 1, 250 do
			local n, v = debug.getupvalue(f, i)
			if n == nil then break end
			if n == name then return f, i, v end
			if type(v) == "function" and not seen[v] then seen[v] = true queue[#queue + 1] = v end
		end
	end
end
local root = ns.PlateNameLevel
local function Get(name) local f,i,v = Find(root, name, nil, 7) assert(f, "no " .. name) return f,i,v end
local Set = {}
for _, n in ipairs({ "platesActive", "platesForced", "placeSuffix" }) do local f,i = Get(n) Set[n] = function(v) debug.setupvalue(f, i, v) end end
local _,_,kept = Get("keptLevel"); local _,_,rows = Get("unitRowLevel"); local _,_,names = Get("nameLevel")
local _,_,tFade = Get("targetFade"); local _,_,tHide = Get("targetHidden")
local _,_,KeptHere = Find(ns.plates.NamesOnPlates, "KeptHere", nil, 3)
local _,_,NameKept = Find(ns.plates.NamesOnPlates, "NameKeptHere", nil, 3)
local pf, pi = Find(NameKept, "pvpNamesFight", nil, 4)
local plateF = { UnitFrame = { unit = tok }, namePlateUnitToken = tok }
C_NamePlate.GetNamePlateForUnit = function(u) if u == "player" then return nil end return plateF end
ns.plates.nearLevels[tok] = 1
local Facts = ns.RuleFactsNow
ns.RuleFactsNow = function()
	local f = Facts()
	f.flagged, f.group, f.pvpfight = W.flagged or false, W.group or false, W.combat and W.flagged or false
	f.bg, f.instance, f.world, f.city, f.camera = W.place == "pvp", W.place == "dungeon", W.place == "world", false, false
	f.combat, f.nocombat, f.enemy, f.friendly = W.combat, not W.combat, W.enemy, W.friendly
	f.target = W.enemy or W.friendly
	local r = W.tkind or ""
	f.enemyplayer, f.hostilenpc, f.neutralplayer, f.neutralnpc = r=="TargetEnemyPlayer", r=="TargetEnemyNPC", r=="TargetNeutralPlayer", r=="TargetNeutralNPC"
	f.friendlyplayer, f.friendlynpc = r=="TargetFriendlyPlayer", r=="TargetFriendlyNPC"
	return f
end
db.handlePlates, db.handleNames = true, true
ns.BumpSettings()
for _, e in ipairs(ns.lazySettingsPages) do if e.name == "Nameplates" then e.Make("audit") end end
local P = ns.showPages.Nameplates
local page = P.page
local WHO = {
 enemies={"Enemy",{player=true,reaction=2}}, eminions={"Enemy",{controlled=true,reaction=2}}, hostile={"Enemy",{reaction=2}},
 minor={"Enemy",{reaction=2,minus=true}}, neutral={"Enemy",{reaction=4}}, nminor={"Enemy",{reaction=4,minus=true}},
 friends={"Friendly",{friend=true,player=true,reaction=5}}, group={"Friendly",{friend=true,player=true,reaction=5,grouped=true}},
 gminions={"Friendly",{friend=true,controlled=true,reaction=5,grouped=true}}, fminions={"Friendly",{friend=true,controlled=true,reaction=5}},
 fighting={"Friendly",{friend=true,player=true,reaction=5,fighting=true}}, allies={"Friendly",{friend=true,player=true,reaction=5,ally=true}},
 pet={"Friendly",{friend=true,controlled=true,reaction=5,pet=true}},
 npcs={"NPCs",{friend=true,reaction=5}}, service={"NPCs",{friend=true,reaction=5,service=true}} }
local ids = {} for id in pairs(WHO) do if P.lineOf[id] then ids[#ids+1]=id end end table.sort(ids)
local UnitRowActive = select(3, Find(ns.plates.HoverWanted, "UnitRowWanted", nil, 3))
local function Game(id)
	U = WHO[id][2]
	ns.plates.nearLevels[tok] = (id == 'enemies' or id == 'hostile') and 1 or 0
	now = now + 10
	Set.platesActive(true) Set.platesForced(W.place ~= "dungeon") Set.placeSuffix(ns.PlateSuffix())
	debug.setupvalue(pf, pi, ns.InPvPFight())
	W.tkind = nil
	if W.enemy or W.friendly then
		if W.mine then W.tkind = ns.TargetNameRow(tok) else W.tkind = W.enemy and "TargetEnemyNPC" or "TargetFriendlyPlayer" end
	end
	now = now + 10
	ns.plates.level = W.combat and 1 or 0
	for _, k in ipairs(ns.PLATE_KINDS) do kept[k] = KeptHere(k) and 1 or 0 end
	for r in pairs(rows) do local on = r ~= "QuestMobs" and UnitRowActive(r)
		if (r=="GroupMembers" or r=="GroupMinions") and not W.group then on = false end
		rows[r] = on and 1 or 0 end
	for _, g in ipairs(ns.NAME_GROUPS) do if g.plate then for _, k in ipairs(g.keys) do
		names[k] = NameKept(k, W.combat) and (not g.unitRow or k=="FriendsFighting" or k=="RecentAllies" or k=="TRP3Players" or W.group) and 1 or 0 end end end
	tFade.plate, tFade.level, tHide.plate, tHide.level = nil, 0, nil, 1
	if W.mine then
		if UnitRowActive("YourTarget") then tFade.plate, tFade.level = plateF, 1 else tHide.plate, tHide.level = plateF, 0 end
	end
	local body, name = ns.PlateBodyLevel(tok, plateF), ns.PlateNameLevel(tok, plateF)
	return body > 0.5 and "plates" or name > 0.5 and "names" or "nothing"
end

local checks, fails = 0, 0
local FIGHTS, TARGETS, PLACES = { "in a fight", "out of fights" }, { "an enemy targeted", "a friend targeted", "nobody targeted" }, { "open world", "dungeon", "battleground" }
local function Check(ok, text)
	checks = checks + 1
	if ok then return end
	fails = fails + 1
	if fails <= 30 then print("FAIL " .. client .. ": " .. text) end
end
local function Compare(label)
	ns.BumpSettings()
	for place = 1, 3 do for fight = 1, 2 do for target = 1, 3 do for _, id in ipairs(ids) do
		local key = WHO[id][1]
		if place ~= 2 or key == "Enemy" then
			P.pic.now[1], P.pic.now[2], P.pic.now[3] = fight, target, place
			P.SetMoment("mix")
			for _, other in ipairs({ "Enemy", "Friendly", "NPCs" }) do page.Stand(other, nil) end -- (one of your group left there: you're grouped)
			page.Stand(key, id == "service" and "service:Inn" or id)
			page.tgt = target == 2 and key == "NPCs" and "NPCs" or nil
			W = { place = ({ "world", "dungeon", "pvp" })[place], combat = fight == 1, enemy = target == 1, friendly = target == 2,
				group = place ~= 1, flagged = place == 3 }
			W.mine = target == 1 and key == "Enemy" or target == 2 and key ~= "Enemy" or false
			if (id == "gminions" or id == "group") and place == 1 then W.group = true end -- (the picture says so itself)
			local want, got = Game(id), page.Over(key) or "nothing"
			if place == 2 then want, got = want == "plates", got == "plates" end
			Check(want == got, ("%s: %s%s, %s, %s, %s: the picture %s, the game %s"):format(label, id, W.mine and " (your target)" or "",
				FIGHTS[fight], TARGETS[target], PLACES[place], tostring(got), tostring(want)))
		end
	end end end end
end
local LINES = {}
for _, line in ipairs(page.persons) do
	if not ({ all = 1, mouse = 1, trp = 1, self = 1, critters = 1 })[line.person] then
		for side, row in pairs(line.rows) do LINES[#LINES + 1] = { line.person .. " " .. side, row } end
	end
end
table.sort(LINES, function(a, b) return a[1] < b[1] end)
local function AllNever()
	db.frameRules = {}
	for _, line in ipairs(LINES) do S.SetNever(line[2]) end
	db.nameServiceInn, db.plateServiceInn = true, true
end

-- 1.
Compare("the start")
-- 5. (The game's options, respected.)
local BOXES = { "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs", "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames" }
local function Look()
	ns.follow.Changed()
	ns.follow.Look()
	now = now + 10
	ns.follow.Look()
end
for _, key in ipairs(BOXES) do db[key] = true end
for _, off in ipairs({ {}, { "nameplateShowEnemies" }, { "nameplateShowEnemyMinions" }, { "nameplateShowEnemyMinus" },
	{ "nameplateShowFriendlyPlayers", "nameplateShowFriends" }, { "nameplateShowFriendlyNPCs" }, { "nameplateShowAll" },
	{ "nameplateShowEnemies", "UnitNameEnemyPlayerName", "UnitNameHostleNPC", "UnitNameNPC" } }) do
	OFF = {}
	for _, cvar in ipairs(off) do OFF[cvar] = true end
	db.savedCVars, db.cvarsBefore = {}, {}
	Look()
	Compare((off[1] or "no option") .. " off")
end
OFF = {}
for _, key in ipairs(BOXES) do db[key] = false end
Look()
-- 2.
for _, line in ipairs(LINES) do
	AllNever()
	S.SetAlways(line[2])
	Compare("only " .. line[1])
end
-- 3.
for _, rule in ipairs({ "enemyplayer", "hostilenpc", "friendlyplayer" }) do
	for _, line in ipairs(LINES) do
		AllNever()
		S.SetAlways(line[2])
		db.frameRules["name:YourTarget"] = rule
		Compare("only " .. line[1] .. ", Target's name: " .. rule)
	end
end
-- 7. (Grouped, by a tick and by a rule.)
for _, line in ipairs(LINES) do
	for _, how in ipairs({ "Grouped", "group", "not group" }) do
		AllNever()
		if how ~= "Grouped" then db.frameRules[line[2].key] = how elseif line[2].ticks.group then db[line[2].ticks.group] = true end
		Compare("only " .. line[1] .. ": " .. how)
	end
end
-- 4. (The same ones each run.)
math.randomseed(7)
for n = 1, 15 do
	AllNever()
	for _, line in ipairs(LINES) do
		local pick = math.random(4)
		if pick == 1 then S.SetAlways(line[2]) elseif pick == 2 then db[line[2].ticks.combat] = true end
	end
	Compare("mix " .. n)
end
-- 6.
AllNever()
local ABOUT = { combat = { 1, 1 }, pvpfight = { 1, 1 }, enemy = { 2, 1 }, friendly = { 2, 2 }, world = { 3, 1 }, city = { 3, 1 }, flagged = { 3, 1 },
	bg = { 3, 3 }, instance = { 3, 2 }, group = {} }
local clicked = {}
P.OpenSide(P.lineOf.hostile, "plates", true)
S.SetWhen(P.lineOf.hostile.rows.plates)
P.asked[P.lineOf.hostile.rows.plates.key] = true
P.MakeAll()
P.Layout()
local WORD = {}
for word in pairs(ABOUT) do WORD[S.WORD_NAMES[word]] = word end
local function Walk(frame, fn)
	for _, child in ipairs({ frame:GetChildren() }) do
		fn(child)
		Walk(child, fn)
	end
end
Walk(P.lineOf.hostile.sub.host, function(chip)
	local word = chip.how and chip.words and WORD[chip.words:GetText() or ""]
	if not word or clicked[word] then return end
	clicked[word] = true
	for fight = 1, 2 do for target = 1, 3 do for place = 1, 3 do
		for _ = 1, 2 do -- (ticked, then unticked)
			local at = { fight, target, place }
			P.pic.now[1], P.pic.now[2], P.pic.now[3] = fight, target, place
			P.SetMoment("mix")
			chip:GetScript("OnClick")(chip, "LeftButton")
			local about = ABOUT[word]
			if about[1] then at[about[1]] = about[2] end
			local now3 = P.pic.now
			Check(now3[1] == at[1] and now3[2] == at[2] and now3[3] == at[3], ("%s clicked at %d %d %d: the buttons at %d %d %d"):format(word, fight, target, place, now3[1], now3[2], now3[3]))
			Check((P.facts.enemy or false) == (at[2] == 1) and (P.facts.friendly or false) == (at[2] == 2) and (P.facts.combat or false) == (at[1] == 1),
				word .. " clicked: the picture's facts are its buttons'")
			Check(word ~= "flagged" and word ~= "pvpfight" or P.facts.flagged == true, word .. " clicked: flagged for PvP")
			Check(word ~= "city" or P.facts.city == true and not P.facts.world, "Cities clicked: in one")
		end
	end end end
end)
for word in pairs(ABOUT) do Check(clicked[word], "no chip for " .. word) end
print(("%s: %d checks, %d failed"):format(client, checks, fails))
print(fails == 0 and "ALL PASS" or fails .. " FAIL")
os.exit(fails == 0 and 0 or 1)
