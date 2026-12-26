-- Quest Vision's marks (Visions/QuestMarks.lua, QuestMobs.lua) and Quest Sense: what each mob's mark says (its kind, how
-- far along, by the quest log's own words), its looks, the burst (once as an objective is done; not at login, for a quest
-- dropped or handed in, with it off) and where it goes, the light over an object, and Quest Sense from its key to its end.
--   python -I Tools/offline/run.py Tools/offline/questmarks.lua [forever|retail] < /dev/null
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local now, timers = 1000, {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
end)
local loops = {} -- (run each frame while shown)
local function Advance(seconds)
	local stop = now + seconds
	while now < stop - 1e-9 do
		now = now + 0.05
		for i = #timers, 1, -1 do
			local timer = timers[i]
			if timer.at <= now + 1e-9 then
				table.remove(timers, i)
				pcall(timer.fn)
			end
		end
		loops.sense = select(7, ns.QuestSenseState())
		for _, loop in pairs(loops) do
			local update = loop:IsShown() and loop:GetScript("OnUpdate")
			if update then update(loop, 0.05) end
		end
	end
end
local fails, tried = 0, 0
local function Check(name, ok, detail)
	tried = tried + 1
	if ok then return end
	fails = fails + 1
	print("FAIL " .. client .. ": " .. name .. " (" .. tostring(detail) .. ")")
end
local db = ns.db
ns.newInstall = false
for key, value in pairs({ questVision = true, visionsAll = true, handlePlates = true, enabled = true, outsideCineQuest = true,
	outsideCineAll = true }) do db[key] = value end

-- The log: a kill, a collect, an object and one with no count; and what a mob's tooltip says of it.
local QUESTS = {
	[11] = { { text = "Gnoll Brute slain: 3/8", type = "monster", numFulfilled = 3, numRequired = 8, finished = false },
		{ text = "Gnoll Paw: 2/5", type = "item", numFulfilled = 2, numRequired = 5, finished = false } },
	[12] = { { text = "Crate opened: 0/1", type = "object", numFulfilled = 0, numRequired = 1, finished = false },
		{ text = "Speak with Brennick", type = "event", finished = false } },
}
local ORDER = { 11, 12 }
C_QuestLog.GetNumQuestLogEntries = function() return #ORDER end
C_QuestLog.GetInfo = function(i) return ORDER[i] and { questID = ORDER[i], title = "Quest " .. ORDER[i], isHeader = false } end
C_QuestLog.GetQuestIDForLogIndex = function(i) return ORDER[i] end
C_QuestLog.GetQuestObjectives = function(id) return QUESTS[id] end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.ReadyForTurnIn = function() return false end
ns.LogQuestID = function(i) return ORDER[i] end
ns.QuestDone = function(id)
	for _, objective in ipairs(QUESTS[id] or {}) do if not objective.finished then return false end end
	return true
end
rawset(Enum, "TooltipDataLineType", { None = 0, UnitName = 2, QuestObjective = 8, QuestTitle = 17 })
local LINES = { nameplate1 = "Gnoll Brute slain: 3/8", nameplate2 = "Gnoll Paw: 2/5", nameplate3 = "Speak with Brennick",
	nameplate4 = "Some other words: 1/4", nameplate5 = "Gnoll Paw: 2/5" }
local FRIENDLY = { nameplate3 = true, nameplate5 = true }
UnitExists = function(unit) return LINES[unit] ~= nil end
UnitGUID = function(unit) return LINES[unit] and ("Creature-0-0-0-0-" .. unit:sub(-1) .. "-0") or nil end
UnitCanAttack = function(_, unit) return not FRIENDLY[unit] end
UnitIsPlayer = function() return false end
UnitPlayerControlled = function() return false end
UnitIsDead, UnitIsDeadOrGhost = function() return false end, function() return false end
UnitName = function(unit) return LINES[unit] and ("Mob " .. unit:sub(-1)) or "You" end
IsInInstance = function() return false, "none" end
local MORE = {} -- [unit] = more lines of its tooltip
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetUnit = function(unit)
	if not LINES[unit] then return nil end
	return { lines = { { type = 2, leftText = UnitName(unit) }, { type = 17, leftText = "Quest 11", id = 11 },
		{ type = 8, leftText = " - " .. LINES[unit], completed = false }, unpack(MORE[unit] or {}) } }
end
local function LogChanged()
	wow.Fire("QUEST_LOG_UPDATE")
end
local function Goal(unit)
	local quest = ns.IsQuestMob(unit)
	return quest, ns.QuestMobGoal(unit)
end

local holder = CreateFrame("Frame", nil, UIParent)
local function Mark()
	local texture = holder:CreateTexture(nil, "OVERLAY")
	texture:SetSize(20, 20)
	local alpha = 1 -- (the pretend textures don't keep theirs)
	rawset(texture, "SetAlpha", function(_, a) alpha = a end)
	rawset(texture, "GetAlpha", function() return alpha end)
	return texture
end
local reads = {}
for unit in pairs(LINES) do reads[unit] = { Goal(unit) } end
if reads.nameplate1[1] then
	Check("a kill", reads.nameplate1[2] and reads.nameplate1[2].kind == "kill" and reads.nameplate1[2].share == 3 / 8,
		reads.nameplate1[2] and reads.nameplate1[2].kind)
	Check("a collect", reads.nameplate2[2] and reads.nameplate2[2].kind == "loot" and reads.nameplate2[2].share == 0.4)
	Check("a talk: no count", reads.nameplate3[2] and reads.nameplate3[2].share == nil)
	Check("words not in the log: a quest mob, no guess", reads.nameplate4[1] and reads.nameplate4[2] == nil)
	db.questMarkLook = "medal"
	local texture = Mark()
	ns.SetQuestMark(texture, "nameplate1")
	local art = ns.QuestMarkArt(texture)
	Check("a medal: the sword, three eighths round", art and art.look == "medal" and art.kind == "kill" and art.share == 3 / 8
		and art.ring:IsShown() and not art.full:IsShown() and texture:GetAlpha() == 0, art and art.kind)
	local friend = Mark()
	ns.SetQuestMark(friend, "nameplate5")
	Check("someone you can't fight: to talk to", ns.QuestMarkArt(friend).kind == "talk", ns.QuestMarkArt(friend).kind)
	local unknown = Mark()
	ns.SetQuestMark(unknown, "nameplate4")
	Check("not known: the !, a full rim", ns.QuestMarkArt(unknown).kind == "bang" and ns.QuestMarkArt(unknown).full:IsShown()
		and not ns.QuestMarkArt(unknown).ring:IsShown())
	db.questMarkFills = false
	ns.RepaintQuestMarks(true)
	Check("Fills off: no rim", not art.ring:IsShown() and not art.full:IsShown())
	db.questMarkFills = true
	for _, look in ipairs({ "bang", "beacon", "icon", "diamond", "own", "none", "medal" }) do
		db.questMarkLook = look
		ns.RepaintQuestMarks()
		local drawn = ns.QuestLookDrawn(look)
		Check("look " .. look, art:IsShown() == drawn and (texture:GetAlpha() == 0) == drawn,
			("%s, art up %s, plain alpha %s"):format(tostring(art.look), tostring(art:IsShown()), tostring(texture:GetAlpha())))
	end
	-- Set again and again with nothing new: no garbage.
	ns.SetQuestMark(texture, "nameplate1")
	collectgarbage() collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 1000 do ns.SetQuestMark(texture, "nameplate1") end
	local kept = collectgarbage("count") - before
	collectgarbage("restart")
	Check("the same mark again: nothing made", kept < 40, ("%.1f KB for 1000"):format(kept))

	-- Two objectives: the rim in two.
	do
		local paw = QUESTS[11][2]
		local function Line(text, completed) return { type = 8, leftText = text, completed = completed or false } end
		local function Two(more)
			MORE.nameplate1 = more
			LogChanged()
			local _, goal, second = Goal("nameplate1")
			ns.SetQuestMark(texture, "nameplate1")
			return goal, second
		end
		Check("one objective: no halves made", art.bars == nil and art.left == nil)
		local goal, second = Two({ Line(" - Gnoll Paw: 2/5") })
		Check("two: the first's and the second's", goal.share == 3 / 8 and second and second.share == 0.4 and second.kind == "loot")
		Check("the first's icon, two halves, no whole rim", art.kind == "kill" and art.bars:IsShown() and art.left:IsShown()
			and art.right:IsShown() and not art.ring:IsShown() and not art.full:IsShown())
		Check("left from the bottom up, right too", art.left.share > 0.5 and art.left.share < 0.75 and art.right.share < 0.5
			and art.right.share > 0.25, tostring(art.left.share) .. " " .. tostring(art.right.share))
		local lit = 0
		local Play = art.lit.Play
		art.lit.Play = function(...) lit = lit + 1 return Play(...) end
		paw.numFulfilled = 3
		Two(MORE.nameplate1)
		Check("the second goes up: it flashes", lit == 1 and art.share2 == 0.6, lit)
		paw.numFulfilled = 0
		Two(MORE.nameplate1)
		Check("none of the second: its half empty, still split", art.bars:IsShown() and art.left:IsShown() and not art.right:IsShown())
		paw.numFulfilled = 2
		art.lit.Play = nil
		_, second = Two({ Line(" - Gnoll Brute slain: 5/8") })
		Check("a party member's line, the same words: one rim", second == nil and not art.bars:IsShown() and art.ring:IsShown())
		_, second = Two({ Line(" - Gnoll Brute slain: 5/8"), Line(" - Gnoll Paw: 2/5") })
		Check("...and yours past it found", second ~= nil and art.bars:IsShown())
		_, second = Two({ Line(" - Gnoll Paw: 5/5", true) })
		Check("the second done: one rim", second == nil and art.ring:IsShown() and not art.left:IsShown() and not art.right:IsShown())
		_, second = Two({ Line("Speak with Brennick") })
		Check("a second with no count: one rim", second == nil and art.ring:IsShown())
		_, second = Two({ Line(" - Some other words: 1/4") })
		Check("a second not in the log: one rim", second == nil and art.ring:IsShown())
		-- (A line past the first that can't be read: still a quest mob, its first objective shown.)
		goal, second = Two({ setmetatable({}, { __index = function() error("a secret was compared") end }) })
		Check("an unreadable second line: the first's still there", goal and goal.share == 3 / 8 and second == nil)
		Two({ Line(" - Gnoll Paw: 2/5") })
		db.questMarkFills = false
		ns.RepaintQuestMarks(true)
		Check("Fills off: no halves", not art.bars:IsShown() and not art.left:IsShown() and not art.right:IsShown())
		db.questMarkFills = true
		db.questMarkLook = "bang"
		ns.RepaintQuestMarks()
		Check("another look: no halves", not art.bars:IsShown() and not art.left:IsShown())
		db.questMarkLook = "medal"
		ns.RepaintQuestMarks()
		Check("the medal back: split again", art.bars:IsShown())
		local at
		local Burst = ns.PlayQuestBurst
		ns.PlayQuestBurst = function(anchor) at = anchor end
		ns.QuestMarkShows()[friend].key = nil -- (a mark of the same objective, as good a place)
		ns.QuestBurstFor(ns.QuestMarkShows()[texture].key2)
		Check("the second done: its burst on the same mark", at == texture)
		ns.PlayQuestBurst = Burst
		collectgarbage() collectgarbage("stop")
		local had = collectgarbage("count")
		for _ = 1, 1000 do ns.SetQuestMark(texture, "nameplate1") end
		had = collectgarbage("count") - had
		collectgarbage("restart")
		Check("a split one again: nothing made", had < 40, had)
		Two(nil)
	end

	-- The burst.
	local bursts = {}
	local Play = ns.PlayQuestBurst
	ns.PlayQuestBurst = function(anchor) bursts[#bursts + 1] = anchor or "you" return Play(anchor) end
	local function After(change)
		wipe(bursts)
		change()
		LogChanged()
		Advance(0.3)
		return #bursts, bursts[1]
	end
	db.questMarkBurst = true
	ns.BumpSettings()
	LogChanged()
	Advance(6)
	local kill, paw = QUESTS[11][1], QUESTS[11][2]
	Check("one more, not done: none", After(function() kill.numFulfilled, kill.text = 4, "Gnoll Brute slain: 4/8" end) == 0, #bursts)
	kill.key = nil
	local n = After(function() paw.finished, paw.numFulfilled, paw.text = true, 5, "Gnoll Paw: 5/5" end)
	Check("an objective done: one", n == 1, n)
	Check("the same log again: none", After(function() end) == 0, #bursts)
	Check("a quest dropped: none", After(function() ORDER = { 12 } end) == 0, #bursts)
	Check("a quest taken, one part done already: none", After(function() ORDER = { 11, 12 } end) == 0, #bursts)
	db.questMarkBurst = false
	Check("Burst off: none", After(function() QUESTS[12][1].finished = true end) == 0, #bursts)
	db.questMarkBurst = true
	QUESTS[12][1].finished = false
	LogChanged()
	Advance(0.3)
	Check("back on: only what's done from now", #bursts == 0, #bursts)
	wow.Fire("PLAYER_ENTERING_WORLD")
	Check("just in the world: none", After(function() QUESTS[12][1].finished = true end) == 0, #bursts)
	ns.PlayQuestBurst = Play
	local live = ns.PlayQuestBurst(nil)
	Check("a burst with no mark: up, over you", ns.QuestBurstPlaying() == live)
	live.At(1.3)
	Check("and gone after 1.2 seconds", ns.QuestBurstPlaying() == nil)
else
	Check("the pretend mobs are quest mobs", false, "none")
end

-- Quest Sense: hidden for now, its key does nothing and holds nothing back, whatever's saved. Then as it is unhidden.
Check("hidden for now", ns.questSenseParked)
db.questSense, db.questMobsMark, db.questSenseOnly = true, true, true
Cinematic_QuestSense()
Check("hidden: its key does nothing", not (ns.QuestSenseState()) and not ns.questSensing)
Check("hidden: Marks show only then hides no marks", ns.QuestMobsShow("mark") and ns.QuestIconRowOn())
db.questSenseOnly = false
ns.questSenseParked = nil
db.questSense, db.questMobsMark, db.questObjectGlow, db.questSenseTime, db.questSenseDim = true, false, false, 6, 0.4
db.questMarkLook = "medal"
Check("before: no marks, Marks off", not ns.QuestMobsShow("mark") and not ns.QuestVisionSetting("questObjectGlow"))
Cinematic_QuestSense()
Check("its key: marks and the object, their rows off", ns.QuestMobsShow("mark") and ns.QuestMobsShow() and ns.QuestVisionSetting("questObjectGlow"))
Check("only the mark: no plate or name kept up", not ns.QuestMobsShow("plate") and not ns.QuestMobsShow("name"))
Advance(1)
local lit, left, level = ns.QuestSenseState()
Check("dark as set after its fade", lit and math.abs(level - 0.4) < 0.01 and left > 4.5, level)
Advance(1)
local looping = select(4, ns.QuestSenseState())
Check("its loop runs while it's lit (a soft ring every 2 s)", looping)
Advance(5)
lit, left, level, looping = ns.QuestSenseState()
_ = left
Check("over by itself", not lit and level == 0 and not looping and not ns.QuestMobsShow("mark"), level)
Cinematic_QuestSense()
Advance(0.5)
Cinematic_QuestSense()
Check("its key again ends it", not (ns.QuestSenseState()))
Advance(2)
Cinematic_QuestSense()
Cinematic_QuestSense()
Cinematic_QuestSense()
Advance(5)
Check("pressed three times: the last one's whole time", (ns.QuestSenseState()))
db.questVision = false
ns.BumpSettings()
Check("the page off: ends it", not (ns.QuestSenseState()))
Cinematic_QuestSense()
Check("and its key does nothing", not (ns.QuestSenseState()))
db.questVision = true
Advance(2)
db.questMobsMark, db.questSenseOnly = true, true
Check("Marks show only then: none before", not ns.QuestMobsShow("mark") and not ns.QuestMobsShow("target"))
Cinematic_QuestSense()
Check("...all of them while it's lit", ns.QuestMobsShow("mark") and ns.QuestMobsShow("target"))
Cinematic_QuestSense()
db.questSense = false
Check("Quest Sense off: the marks show as ever", ns.QuestMobsShow("mark"))

-- The wave: to your feet, out, a soft ring each 2 s, gone as it ends.
db.questSenseDim, db.questMarkLook = 0.4, "medal"
db.questSense, db.questSenseOnly, db.questMobsMark = true, false, false
ns.ShoulderYouShift = function() return -120 end
Cinematic_QuestSense()
local wave = select(5, ns.QuestSenseState())
-- (The stand-in keeps no size or alpha of a texture: kept here.)
local function Keep(texture)
	if texture.kept then return texture.kept end
	local kept = { alpha = 1, wide = 0 }
	texture.kept = kept
	texture.SetSize = function(_, w) kept.wide = w end
	texture.SetAlpha = function(_, a) kept.alpha = a end
	return kept
end
local edge = Keep(wave.rings[1])
Advance(0.1)
Check("it gathers first, nothing dark", wave.rings[1]:IsShown() and select(3, ns.QuestSenseState()) == 0)
local close = edge.wide
Advance(0.3)
Check("then runs out, bright, from where you stand", edge.wide > close * 3 and wave.rings[4]:IsShown() and wave.x < 0 and wave.y < 0,
	edge.wide)
local most = 0
for _ = 1, 8 do Advance(0.05) most = math.max(most, (select(3, ns.QuestSenseState()))) end
Check("a touch darker than set for a moment, never past 60%", most <= 0.6, most)
Advance(0.9)
Check("out: no ring up", not wave.rings[1]:IsShown() and not wave.up)
Advance(0.6)
Check("a soft one 2 s on", wave.rings[1]:IsShown() and edge.alpha < 0.35, edge.alpha)
Advance(5)
Check("over: nothing up, no loop", not wave.up and not select(4, ns.QuestSenseState()))
db.questSenseDim = 0
Cinematic_QuestSense()
Advance(0.4)
Check("Dims the world at 0: never dark", select(3, ns.QuestSenseState()) == 0)
Cinematic_QuestSense()
Advance(2)
db.questSenseDim = 0.4

-- The marks answer: near, then further off; bigger while it's lit, as they were after.
do
	local a, b, targets = CreateFrame("Frame"), CreateFrame("Frame"), CreateFrame("Frame")
	local near, far, tex = a:CreateTexture(), b:CreateTexture(), targets:CreateTexture()
	for texture, unit in pairs({ [near] = "nameplate1", [far] = "nameplate2", [tex] = "target" }) do
		ns.SizeQuestMark(texture, texture:GetParent())
		ns.SetQuestMark(texture, unit)
	end
	local fight = false
	local Lock, Close = InCombatLockdown, CheckInteractDistance
	InCombatLockdown = function() return fight end
	CheckInteractDistance = function(unit) if fight then error("ADDON_ACTION_BLOCKED") end return unit == "nameplate1" end
	local function Big(texture) return ns.QuestMarkArt(texture).senseScale or 1 end
	db.questMobsMark = true
	Cinematic_QuestSense()
	Advance(0.3)
	local answers, shines = ns.QuestSenseAnswers()
	Check("before the wave gets there: as they were", Big(near) == 1 and Big(far) == 1, Big(near))
	Advance(0.15)
	Check("the near one first", Big(near) > 1 and Big(far) == 1, Big(near) .. " " .. Big(far))
	Advance(0.2)
	Check("then the further", Big(far) > 1 and shines[far].flash:IsShown(), Big(far))
	Advance(2)
	Check("they stay a little bigger", Big(near) == 1.25 and Big(far) == 1.25 and answers[near].done, Big(near))
	Check("not the target frame's", answers[tex] == nil and Big(tex) == 1)
	b:Hide()
	far.IsVisible = function() return false end
	Advance(0.5)
	Check("a plate gone: its mark as it was", Big(far) == 1 and answers[far] == nil, Big(far))
	b:Show()
	far.IsVisible = nil
	Advance(0.6)
	Check("one that comes up later answers at once", Big(far) > 1, Big(far))
	Cinematic_QuestSense()
	Advance(1.5)
	Check("over: all as they were", Big(near) == 1 and Big(far) == 1 and not shines[near]:IsShown() and next(answers, "round") == nil
		or Big(near) == 1 and Big(far) == 1 and not shines[near]:IsShown() and answers[near] == nil and answers[far] == nil, Big(near))
	fight = true
	Cinematic_QuestSense()
	Advance(1)
	Check("in a fight: no distance asked, all answer", Big(near) > 1 and Big(far) > 1, Big(near))
	local shaft = Keep(shines[near].shaft)
	for _, look in ipairs({ "diamond", "beacon", "none" }) do
		Cinematic_QuestSense()
		Advance(1.5)
		db.questMarkLook = look
		ns.RepaintQuestMarks()
		Cinematic_QuestSense()
		Advance(1)
		Check(look .. ": answers as it can", (answers[near] ~= nil) == (look ~= "none") and (look ~= "beacon" or shaft.alpha == 0))
	end
	Cinematic_QuestSense()
	Advance(1.5)
	db.questMarkLook, db.questMobsMark = "medal", false
	ns.RepaintQuestMarks()
	InCombatLockdown, CheckInteractDistance = Lock, Close
	for _, frame in ipairs({ a, b, targets }) do frame:Hide() end
end

-- A real plate's mark goes as the marks stop, and comes back at once (PlateParts' own pass; it stayed up: q3967).
local plate = CreateFrame("Frame")
plate.UnitFrame = CreateFrame("Frame", nil, plate)
plate.UnitFrame.unit, plate.namePlateUnitToken = "nameplate7", "nameplate7"
plate.UnitFrame.healthBar = CreateFrame("Frame", nil, plate.UnitFrame)
C_NamePlate.GetNamePlates = function() return { plate } end
ns.Reachable = function() return true end
ns.IsQuestMob = function(unit) return unit == "nameplate7" end
ns.QuestMarkLevel = function() return ns.QuestMobsShow("mark") and 1 or 0 end
db.questSense, db.questSenseOnly, db.questMobsMark = true, false, true
local function Up()
	for texture, what in pairs(ns.QuestMarkShows()) do
		if what.unit == "nameplate7" then return texture:GetParent():IsShown() and true or false end
	end
	return false
end
local function Pass() -- (2 s: a fade over)
	for _ = 1, 40 do
		now = now + 0.05
		ns.UpdatePlateParts(false, 0.05, false)
	end
end
Pass()
Check("a quest mob's plate has its mark", Up())
db.questSenseOnly = true
ns.BumpSettings()
Pass()
Check("Marks show only then ticked: it goes", not Up())
Cinematic_QuestSense()
Pass()
Check("Quest Sense: up again", Up())
Cinematic_QuestSense()
Pass()
Check("and gone as it ends", not Up())
db.questSenseOnly = false
Pass()
Check("Marks show only then off: back", Up())
db.questMobsMark = false
Pass()
Check("the Marks switch off: gone, the plates' own row ticked or not", db.plateAlwaysPartQuestIcon == true and not Up())
db.questMobsMark, db.questMarkLook = true, "none"
Pass()
Check("No mark, that row ticked: its icon still up", Up())
db.plateAlwaysPartQuestIcon = false
Pass()
Check("No mark, that row off: none", not Up())

print(fails == 0 and ("PASS questmarks %s: %d checks"):format(client, tried) or ("FAIL questmarks %s: %d of %d"):format(client, fails, tried))
if fails > 0 then os.exit(1) end
