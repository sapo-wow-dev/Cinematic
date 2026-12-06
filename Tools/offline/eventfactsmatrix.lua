-- The rule words the game announces by event (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix cards Tools/audits/2026-11-25-event-fact-*.md):
--   python -I Tools/offline/run.py Tools/offline/eventfactsmatrix.lua [forever|retail] [word] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/eventfactsmatrix.lua forever class --base <ref>
-- Frames.lua's ns.RuleFacts asked the game every word on each full working
-- out (every 0.1 s, 0.5 s idle), class and role too, which the game announces
-- by event (the 2026-11-25 audit). Each word here: a rule naming it, the
-- game's answer off or on, then nothing changed or the answer flipped with
-- the game's own event for it. Each cell: the word as a rule reads it after
-- the change (the next full working out), still right a while later, and
-- whether the game was asked again with nothing new (polled). Right: the
-- word always the game's answer, and not polled (asked again only after its
-- event). class has no event: it never changes in a session (flip = none).
-- word: one word's cells only (each fix card runs its own); none: all.

local client = arg and arg[1] or "forever"
local only = arg and arg[2]
local now = 100
-- (The game's answers, per word, and how often each was asked.)
local state, reads, counting = {}, {}, nil
local function Read(word)
	if counting == word then reads[word] = (reads[word] or 0) + 1 end
	return state[word]
end
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitClass = function(unit)
		if unit ~= "player" then return nil end
		local warrior = Read("class")
		-- (Off: a druid, so the shapeshifted word's class reads it.)
		return warrior and "Warrior" or "Druid", warrior and "WARRIOR" or "DRUID", warrior and 1 or 11
	end
	GetSpecialization = function() Read("role") return 1 end
	GetSpecializationRole = function() return state.role and "TANK" or "DAMAGER" end
	UnitGroupRolesAssigned = function() return "NONE" end
	IsInGroup = function() return Read("group") or false end
	UnitIsPVP = function(unit) if unit == "player" then return Read("flagged") or false end return false end
	UnitIsPVPFreeForAll = function() return false end
	UnitIsAFK = function(unit) if unit == "player" then return Read("afk") or false end return false end
	IsResting = function() return Read("resting") or false end
	UnitIsDeadOrGhost = function(unit) if unit == "player" then return Read("dead") or false end return false end
	UnitCastingInfo = function(unit) if unit == "player" and Read("casting") then return "Frostbolt" end end
	UnitChannelInfo = function() return nil end
	-- (The state words and value words moved onto events, 2026-12-06: card
	-- Tools/audits/2026-12-06-cql-event-words.md and -cql-event-axes.md.)
	UnitIsGhost = function(unit) if unit == "player" then return Read("ghost") or false end return false end
	UnitIsDND = function(unit) if unit == "player" then return Read("dnd") or false end return false end
	UnitInVehicle = function(unit) if unit == "player" then return Read("vehicle") or false end return false end
	UnitHasVehicleUI = function() return false end
	local exists = UnitExists
	UnitExists = function(unit) if unit == "pet" then return Read("pet") or false end return exists(unit) end
	IsInGroup = function() return Read("group") or state.leader or false end
	UnitIsGroupLeader = function(unit) if unit == "player" then return Read("leader") or false end return false end
	IsInRaid = function() return Read("raidgroup") or false end
	GetMaxLevelForPlayerExpansion = function() return 60 end
	GetMaxPlayerLevel = function() return 60 end
	UnitLevel = function(unit) if unit == "player" then return Read("maxlevel") and 60 or 59 end return 60 end
	UnitThreatSituation = function(unit) if unit == "player" then return Read("aggro") and 3 or 0 end end
	GetShapeshiftForm = function() return Read("shapeshifted") and 1 or 0 end
	IsStealthed = function() return Read("stealthed") or false end
	C_PvP = C_PvP or {}
	C_PvP.IsWarModeActive = function() return Read("warmode") or false end
	local function ZonePvP() return Read("zonepvp") and "sanctuary" or "contested" end
	C_PvP.GetZonePVPInfo, GetZonePVPInfo = ZonePvP, ZonePvP
	IsInInstance = function()
		if Read("scenario") then return true, "scenario" end
		return false, "none"
	end
	GetInstanceInfo = function()
		local delve, inside = Read("delve"), Read("instance")
		if delve then return "Delve", "scenario", 208, "", 5, 0, false, 2600 end
		if inside then return "Deadmines", "party", 1, "", 5, 0, false, 36 end
		return "Elwynn Forest", "none", 0, "", 0, 0, false, 0
	end
	C_ChallengeMode = C_ChallengeMode or {}
	C_ChallengeMode.IsChallengeModeActive = function() return Read("mythicplus") or false end
	C_UnitAuras = C_UnitAuras or {}
	C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 465 and Read("aura") then return { spellId = 465 } end end
	GetNumShapeshiftForms = function() return 1 end
	GetShapeshiftFormInfo = function(i) if i == 1 then return nil, Read("form") or false, nil, 768 end end
	GetSubZoneText = function() return Read("subzone") and "Goldshire" or "Elwynn" end
	local specs = function() Read("spec") return state.spec and 62 or 63, "Spec", "", nil, "DAMAGER" end
	GetSpecializationInfo = specs
	if C_SpecializationInfo then
		C_SpecializationInfo.GetSpecialization = function() return 1 end
		C_SpecializationInfo.GetSpecializationInfo = specs
	end
	UnitRace = function() if Read("race") then return "Human", "Human", 1 end return "Orc", "Orc", 2 end
	C_MountJournal = C_MountJournal or {}
	C_MountJournal.GetMountInfoByID = function(id) if tonumber(id) == 6 then return "Horse", 458, nil, Read("mount") or false end end
	IsMounted = function() return Read("mounted") or state.mount or false end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.OnTaxi = function() return false end

-- Each word: its rule word (the field read), and the game's event as the
-- answer turns on and off (unit events for the player, as the game sends them).
local WORDS = {
	{ "class", "warrior" },
	{ "role", "tank", on = { "PLAYER_SPECIALIZATION_CHANGED", "player" } },
	-- (group: also "fake", /cine debug group party: no game event, the
	-- game's answer unchanged, ns.fakeGroup.)
	{ "group", "group", on = { "GROUP_ROSTER_UPDATE" }, changes = { "none", "flip", "fake" } },
	{ "flagged", "flagged", on = { "UNIT_FLAGS", "player" } },
	{ "afk", "afk", on = { "PLAYER_FLAGS_CHANGED", "player" } },
	{ "resting", "resting", on = { "PLAYER_UPDATE_RESTING" } },
	{ "dead", "dead", on = { "PLAYER_DEAD" }, off = { "PLAYER_UNGHOST" } },
	{ "mounted", "mounted", on = { "PLAYER_MOUNT_DISPLAY_CHANGED" } },
	{ "casting", "casting", on = { "UNIT_SPELLCAST_START", "player" }, off = { "UNIT_SPELLCAST_STOP", "player" } },
	-- (The state words, 2026-12-06: Tools/audits/2026-12-06-cql-event-words.md.)
	{ "ghost", "ghost", on = { "PLAYER_ALIVE" }, off = { "PLAYER_UNGHOST" } },
	{ "dnd", "dnd", on = { "PLAYER_FLAGS_CHANGED", "player" } },
	{ "vehicle", "vehicle", on = { "UNIT_ENTERED_VEHICLE", "player" }, off = { "UNIT_EXITED_VEHICLE", "player" } },
	{ "pet", "pet", on = { "UNIT_PET", "player" } },
	{ "leader", "leader", on = { "PARTY_LEADER_CHANGED" } },
	{ "raidgroup", "raidgroup", on = { "GROUP_ROSTER_UPDATE" } },
	{ "maxlevel", "maxlevel", on = { "PLAYER_LEVEL_UP" } },
	{ "aggro", "aggro", on = { "UNIT_THREAT_SITUATION_UPDATE", "player" } },
	{ "shapeshifted", "shapeshifted", on = { "UPDATE_SHAPESHIFT_FORM" } },
	{ "stealthed", "stealthed", on = { "UPDATE_STEALTH" } },
	{ "warmode", "warmode", on = { "PLAYER_FLAGS_CHANGED", "player" } },
	{ "zonepvp", "sanctuary", on = { "ZONE_CHANGED" } },
	{ "scenario", "scenario", on = { "ZONE_CHANGED_NEW_AREA" } },
	{ "delve", "delve", on = { "ZONE_CHANGED_NEW_AREA" } },
	{ "mythicplus", "mythicplus", on = { "CHALLENGE_MODE_START" }, off = { "CHALLENGE_MODE_COMPLETED" } },
	-- (The value words, rule = the rule's text: Tools/audits/2026-12-06-cql-event-axes.md.
	-- classaxis and race: no event, they never change in a session.)
	{ "aura", "aura", rule = "aura:465", on = { "UNIT_AURA", "player" } },
	{ "form", "form", rule = "form:768", on = { "UPDATE_SHAPESHIFT_FORM" } },
	{ "subzone", "subzone", rule = "subzone:goldshire", on = { "ZONE_CHANGED" } },
	{ "instance", "instance", rule = "instance:36", on = { "ZONE_CHANGED_NEW_AREA" } },
	{ "spec", "spec", rule = "spec:62", on = { "PLAYER_SPECIALIZATION_CHANGED", "player" } },
	{ "mount", "mount", rule = "mount:6", on = { "PLAYER_MOUNT_DISPLAY_CHANGED" } },
	{ "classaxis", "classaxis", rule = "class:warrior", reads = "class" },
	{ "race", "race", rule = "race:human" },
}

local function Fire(event)
	if event then wow.Fire(event[1], event[2]) end
end
local function Facts()
	return ns.RuleFacts(false)
end
-- (A rule's answer as the facts give it: the field, or a value word's test.)
local function Word(test)
	return (test(Facts()) and "on" or "off")
end

local Matrix = dofile("Tools/offline/matrix.lua")
for _, w in ipairs(WORDS) do
	local word, field = w[1], w[2]
	if not only or only == word then
		Matrix.Run({
			name = "event-facts-" .. word,
			fixed = { client = client, word = word },
			dims = { { "start", { "off", "on" } }, { "change", w.changes or { "none", "flip" } } },
			cell = function(c)
				for _, other in ipairs(WORDS) do state[other[1]] = false end
				ns.fakeGroup = nil
				-- (A rule naming it: the word read, ns.factsUsed.)
				local test = assert(ns.CompileRule(w.rule or field), "rule " .. (w.rule or field))
				-- (The game's answer: class:warrior reads the class word's.)
				local game = w.reads or word
				-- The game's answer as the cell starts, its event as it came.
				state[game] = c.start == "on"
				Fire(w.on)
				if not state[game] then Fire(w.off or w.on) end
				wow.Fire("PLAYER_ENTERING_WORLD")
				now = now + 1
				Facts()
				-- Then nothing new, or the answer flipped with its event.
				if c.change == "flip" and w.on then
					state[game] = not state[game]
					if state[game] then Fire(w.on) else Fire(w.off or w.on) end
				elseif c.change == "fake" then
					ns.fakeGroup = "party"
				end
				now = now + 0.6 -- (past the facts' hold, idle or not)
				local after = Word(test)
				-- A while later, nothing new: still right, and asked again or not.
				counting, reads[game] = game, 0
				for _ = 1, 3 do
					now = now + 1
					Facts()
				end
				counting = nil
				local later = Word(test)
				local want = (state[game] or ns.fakeGroup ~= nil) and "on" or "off"
				ns.fakeGroup = nil
				return ("after=%s later=%s right=%s polled=%s"):format(after, later,
					tostring(after == want and later == want), reads[game] > 0 and "yes" or "no")
			end,
			pins = {
				-- (Right: the game's answer, asked again only after its event.)
				{ "start=off change=none", "after=off later=off right=true polled=no" },
				{ "start=on change=none", "after=on later=on right=true polled=no" },
				{ "start=off change=flip", "after=on later=on right=true polled=no" },
				{ "start=on change=flip", "after=off later=off right=true polled=no" },
				-- (class: no event, never changes in a session: flip is none.)
				{ "word=class start=off change=flip", "after=off later=off right=true polled=no" },
				{ "word=class start=on change=flip", "after=on later=on right=true polled=no" },
				{ "word=classaxis start=off change=flip", "after=off later=off right=true polled=no" },
				{ "word=classaxis start=on change=flip", "after=on later=on right=true polled=no" },
				{ "word=race start=off change=flip", "after=off later=off right=true polled=no" },
				{ "word=race start=on change=flip", "after=on later=on right=true polled=no" },
				-- (/cine debug group party: in a group, either way.)
				{ "word=group change=fake", "after=on later=on right=true polled=no" },
			},
		})
	end
end
