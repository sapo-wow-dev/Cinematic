-- On but nothing picked costs what off costs, in eight Visions files (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-inert-visions.md; the user's rule 2026-12-03,
-- Tools/inert-plan.md):
--   python -I Tools/offline/run.py Tools/offline/inertvisionsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/inertvisionsmatrix.lua forever --base <ref>
-- The part (Quest talk, Heal Vision's frames, the quest mob answers, the
-- quest item button, Card moments, Emote Vision, Combat Vision's near-a-boss
-- look, Quest Glow, the quest givers' learning), and its state: "off" (its
-- page off), "inert" (its page on, every tick under it off), "picked" (its
-- page on, one thing ticked). (The part left out is the replay bench's floor,
-- Tools/sim/inert.py: one load here can't leave a part out and back.)
-- Each cell: what it costs (events listened to, a loop on, a hook or event
-- doing work, the quest log read) and what's seen (a card fired, a buff read,
-- the near look shown). The rule: off and inert cost nothing; picked works
-- as before.
local client = arg and arg[1] or "forever"
local tickers, hooks, timers = {}, {}, 0
local reads = { log = 0, message = 0, gossip = 0, aura = 0 }
local fired = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_Timer.NewTicker = function(_, fn)
		local handle = { fn = fn }
		function handle.Cancel() handle.cancelled = true end
		tickers[#tickers + 1] = handle
		return handle
	end
	local after = C_Timer.After
	C_Timer.After = function(...)
		timers = timers + 1
		return after(...)
	end
	-- (Hooks kept, by what they hook: the stand-in's own does nothing.)
	hooksecurefunc = function(a, b, c)
		local name, fn = b, c
		if type(a) == "string" then name, fn = a, b end
		hooks[#hooks + 1] = { name = name, fn = fn }
	end
	UIErrorsFrame = UIErrorsFrame or { AddMessage = function() end }
	GetGameMessageInfo = function() reads.message = reads.message + 1 return "ERR_TEST" end
	C_GossipInfo = C_GossipInfo or {}
	C_GossipInfo.GetAvailableQuests = function() reads.gossip = reads.gossip + 1 return {} end
	C_QuestLog = C_QuestLog or {}
	local count = C_QuestLog.GetNumQuestLogEntries
	C_QuestLog.GetNumQuestLogEntries = function(...)
		reads.log = reads.log + 1
		if count then return count(...) end
		return 0, 0
	end
	GetNumQuestLogEntries = function() reads.log = reads.log + 1 return 0, 0 end
	C_UnitAuras = C_UnitAuras or {}
	C_UnitAuras.GetAuraDataByIndex = function() reads.aura = reads.aura + 1 return nil end
	UnitAura = function() reads.aura = reads.aura + 1 return nil end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
if ns.Cards and ns.Cards.Fire then
	local fire = ns.Cards.Fire
	ns.Cards.Fire = function(id, ...)
		fired[id] = (fired[id] or 0) + 1
		return fire(id, ...)
	end
end

-- (Whether fn leads to a function of file: the loops' wrappers hold it as an
-- upvalue, or in their loop's table.)
local function From(fn, file)
	local seen = {}
	local function Walk(f, depth)
		if depth > 6 or seen[f] or type(f) ~= "function" then return false end
		seen[f] = true
		local info = debug.getinfo(f, "S")
		if info and info.source and info.source:find(file, 1, true) then return true end
		for i = 1, 60 do
			local name, value = debug.getupvalue(f, i)
			if not name then break end
			if Walk(value, depth + 1) then return true end
			if type(value) == "table" and Walk(rawget(value, "run"), depth + 1) then return true end
		end
		return false
	end
	return Walk(fn, 0)
end
-- A loop of file's running: an update loop or a timer ticking.
local function LoopOn(file)
	for _, frame in ipairs(wow.frames) do
		local update = frame._scripts and frame._scripts.OnUpdate
		if update and frame:IsShown() and From(update, file) then return true end
	end
	for _, handle in ipairs(tickers) do
		if not handle.cancelled and From(handle.fn, file) then return true end
	end
	return false
end
-- Whether one of file's frames listens to event.
-- (Its handler may be wrapped, ns.Profiled's: followed to file's function.)
local function Listens(file, event)
	for _, frame in ipairs(wow.frames) do
		local onEvent = frame._scripts and frame._scripts.OnEvent
		if onEvent and frame._events[event] and From(onEvent, file) then return frame end
	end
end
local function Send(frame, ...)
	if frame then pcall(frame._scripts.OnEvent, frame, ...) end
end
local function YesNo(value) return value and "yes" or "no" end
local function HookOf(name, file)
	for _, hook in ipairs(hooks) do
		if hook.name == name and (not file or From(hook.fn, file)) then return hook.fn end
	end
end

local QUEST_TICKS = { "questTalk", "questObjectGlow", "hideObjectIcons", "targetQuestIcon", "questItemButton",
	"questMobsPlate", "questMobsName", "questMobsMark" }
local HEAL_KEYS = { "healVision", "healVisionInWorld", "healVisionInCities", "healVisionInDungeons",
	"healVisionInRaids", "healVisionInBGs", "healVisionInParty", "healVisionInRaid", "healVisionInCombat",
	"healVisionCalm", "healVisionTargetEnemy", "healVisionTargetFriendly" }
local EMOTE_TICKS = { "emoteVisionBuffs", "emoteVisionRes", "emoteVisionEmotes", "emoteVisionSummon",
	"emoteVisionTrade", "emoteVisionLevel", "emoteVisionDungeon", "emoteVisionDuel", "emoteVisionJoin",
	"emoteVisionLeave", "emoteVisionJoined", "emoteVisionAchievement", "emoteVisionBoss", "emoteVisionGuild",
	"emoteVisionAlly", "emoteVisionEyes", "emoteVisionStalked", "emoteVisionYouLevel", "emoteVisionCampfire",
	"emoteVisionCampBenefits", "emoteVisionNearLevel" }
local function CardKey(id) return ns.CARD_BY_ID and ns.CARD_BY_ID[id] and ns.CARD_BY_ID[id].on end

-- Everything of the nine parts off, then this cell's part as asked.
local function Reset()
	db.enabled, db.visions = true, true
	ns.lastCinematic = true
	db.questVision = false
	for _, key in ipairs(QUEST_TICKS) do db[key] = false end
	db.handleHealVision = false
	for _, key in ipairs(HEAL_KEYS) do db[key] = false end
	-- (Its row's rule decides in place of the ticks: none, so the ticks do.)
	db.frameRules = db.frameRules or {}
	db.frameRules.healVision = ""
	db.cards = false
	-- (Every Cards page row, not a list: each on to start with since
	-- 2026-12-10, and a list missed Error messages, which reads the lines.)
	for _, event in ipairs(ns.CARD_EVENTS or {}) do
		if event.on and ns.DEFAULTS[event.on] ~= nil then db[event.on] = false end
	end
	db.emoteVision = false
	for _, key in ipairs(EMOTE_TICKS) do db[key] = false end
	db.combatBossNear = false
	db.minimapQuestGivers = false
end
local function Settle()
	if ns.BumpSettings then ns.BumpSettings() end -- (the settings set by hand: every kept answer asked again)
	ns.SyncFeatureLoops()
	if ns.ApplyHealVisionFrames then pcall(ns.ApplyHealVisionFrames) end
	if ns.SyncFeatureLoops then ns.SyncFeatureLoops() end
end

local PARTS = {}
-- Quest talk: its loops with no talk up, the plates listened to, and a
-- talk's opening event making a timer.
function PARTS.talk(state)
	db.questVision = state ~= "off"
	db.questTalk = state == "picked"
	Settle()
	local before = timers
	Send(Listens("QuestTalk.lua", "GOSSIP_SHOW"), "GOSSIP_SHOW")
	return ("loop=%s plates=%s timer=%s"):format(YesNo(LoopOn("QuestTalk.lua")),
		YesNo(Listens("QuestTalk.lua", "NAME_PLATE_UNIT_ADDED")), YesNo(timers > before))
end
-- Heal Vision's frames: their unit events listened to, the group frames'
-- update hooks set. (Solo: no member frames, so picked listens to the
-- group's events only, and sets no hook.)
function PARTS.heal(state)
	db.handleHealVision = state ~= "off"
	db.healVisionInParty = state == "picked"
	Settle()
	return ("unit=%s group=%s hooks=%s"):format(YesNo(Listens("HealVisionFrames.lua", "UNIT_HEALTH")),
		YesNo(Listens("HealVisionFrames.lua", "GROUP_ROSTER_UPDATE")),
		YesNo(HookOf("CompactUnitFrame_UpdateAll") ~= nil))
end
-- The quest mob answers: their events listened to, and a cast reading the
-- quest log. Picked: a quest mob's plate (Quest Vision's Plate), whose
-- plates ask about a unit as they show, asked here as they would.
function PARTS.mobs(state)
	db.questVision = state ~= "off"
	db.questMobsMark, db.questMobsPlate = state == "picked", state == "picked" -- (the Marks row over it since 2026-12-25)
	Settle()
	if ns.QuestMobsShow and ns.QuestMobsShow() and ns.IsQuestMob then pcall(ns.IsQuestMob, "target") end
	local cast = Listens("QuestMobs.lua", "UNIT_SPELLCAST_SENT")
	if ns.ForgetQuestLogItems then ns.ForgetQuestLogItems() end
	local before = reads.log
	Send(cast, "UNIT_SPELLCAST_SENT", "player", "Someone", "Cast-1", 1234)
	return ("listen=%s castread=%s target=%s"):format(YesNo(Listens("QuestMobs.lua", "QUEST_LOG_UPDATE")),
		YesNo(reads.log > before), YesNo(Listens("QuestMobs.lua", "PLAYER_TARGET_CHANGED")))
end
-- The quest item button: its loop, its bag and cast events.
function PARTS.item(state)
	db.questVision = state ~= "off"
	db.questItemButton = state == "picked"
	Settle()
	return ("loop=%s bags=%s cast=%s"):format(YesNo(LoopOn("QuestItemButton.lua")),
		YesNo(Listens("QuestItemButton.lua", "BAG_UPDATE_DELAYED")),
		YesNo(Listens("QuestItemButton.lua", "UNIT_SPELLCAST_SENT")))
end
-- Card moments: the combat log (Kill streak, where a client lets addons
-- have it), the mouse (Rare spotted), the target's health (Rare felled),
-- and the game's yellow lines read (Quest progress, Discovered). Picked:
-- Kill streak.
function PARTS.cards(state)
	db.cards = state ~= "off"
	local key = CardKey("streak")
	if key then db[key] = state == "picked" end
	Settle()
	local before = reads.message
	local hook = HookOf("AddMessage", "CardMoments.lua")
	if hook then pcall(hook, UIErrorsFrame, "Wolf slain: 3/8", 1, 1, 0, nil, 287) end
	local log = Listens("CardMoments.lua", "COMBAT_LOG_EVENT_UNFILTERED")
	return ("log=%s mouse=%s health=%s lines=%s"):format(
		(issecretvalue and "client" or YesNo(log)), YesNo(Listens("CardMoments.lua", "UPDATE_MOUSEOVER_UNIT")),
		YesNo(Listens("CardMoments.lua", "UNIT_HEALTH")), YesNo(reads.message > before))
end
-- Emote Vision: your buffs read (UNIT_AURA, and after a fight), plates
-- and the mouse listened to. Picked: Someone buffs you.
function PARTS.emote(state)
	db.emoteVision = state ~= "off"
	db.emoteVisionBuffs = state == "picked"
	Settle()
	local before = reads.aura
	-- (Its own frame, found by an event it always has.)
	local frame = Listens("EmoteVision.lua", "CHAT_MSG_TEXT_EMOTE")
	Send(frame, "PLAYER_REGEN_ENABLED")
	return ("aura=%s fightread=%s plates=%s"):format(YesNo(Listens("EmoteVision.lua", "UNIT_AURA")),
		YesNo(reads.aura > before), YesNo(Listens("EmoteVision.lua", "NAME_PLATE_UNIT_ADDED")))
end
-- Combat Vision's near-a-boss look, in a dungeon. Picked: Near, with the
-- Boss card ticked.
function PARTS.near(state)
	db.cards = state ~= "off"
	local key = CardKey("boss")
	if key then db[key] = state ~= "off" end
	db.combatBossNear = state == "picked"
	-- luacheck: push ignore 121
	local real = GetInstanceInfo
	GetInstanceInfo = function() return "Deadmines", "party", 1, "", 5, 0, false, 36 end
	Settle()
	Send(Listens("CombatVision.lua", "PLAYER_ENTERING_WORLD"), "PLAYER_ENTERING_WORLD")
	GetInstanceInfo = real
	-- luacheck: pop
	return "near=" .. (LoopOn("CombatVision.lua") and "on" or "off")
end
-- Quest Glow: plates and soft targets listened to. Picked: its glow.
function PARTS.glow(state)
	db.questVision = state ~= "off"
	db.questObjectGlow = state == "picked"
	Settle()
	return ("plates=%s soft=%s"):format(YesNo(Listens("QuestGlow.lua", "NAME_PLATE_UNIT_ADDED")),
		YesNo(Listens("QuestGlow.lua", "PLAYER_SOFT_INTERACT_CHANGED")))
end
-- The quest givers' low-level learning: a talk's offers read. Its page: the
-- minimap's; picked: Quest givers.
function PARTS.giver(state)
	db.handleMinimap = state ~= "off"
	db.minimapQuestGivers = state == "picked"
	Settle()
	local before = reads.gossip
	-- luacheck: push ignore 121
	local real = UnitGUID
	UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-4567-0000" end return real(unit) end
	Send(Listens("QuestGlow.lua", "GOSSIP_SHOW"), "GOSSIP_SHOW")
	UnitGUID = real
	-- luacheck: pop
	return "read=" .. YesNo(reads.gossip > before)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "inert-visions",
	fixed = { client = client },
	dims = {
		{ "part", { "talk", "heal", "mobs", "item", "cards", "emote", "near", "glow", "giver" } },
		{ "state", { "off", "inert", "picked" } },
	},
	cell = function(c)
		Reset()
		Settle()
		local out = PARTS[c.part](c.state)
		Reset()
		Settle()
		return out
	end,
	pins = {
		{ "part=talk", "loop=no plates=no timer=no" },
		{ "part=talk state=picked", "loop=no plates=no timer=yes" },
		{ "part=heal", "unit=no group=no hooks=no" },
		{ "part=heal state=picked", "unit=no group=yes hooks=no" },
		{ "part=mobs", "listen=no castread=no target=no" },
		-- (Picked: its answers kept right as targets change, a cast read for the quests with items.)
		{ "part=mobs state=picked", "listen=yes castread=yes target=yes" },
		{ "part=item", "loop=no bags=no cast=no" },
		{ "part=item state=picked", "loop=yes bags=yes cast=yes" },
		{ "part=cards", "log=no mouse=no health=no lines=no" },
		{ "part=cards state=picked", "log=yes mouse=no health=no lines=no" },
		{ "part=emote", "aura=no fightread=no plates=no" },
		{ "part=emote state=picked", "aura=yes fightread=yes plates=no" },
		{ "part=near", "near=off" },
		{ "part=near state=picked", "near=on" },
		{ "part=glow", "plates=no soft=no" },
		{ "part=glow state=picked", "plates=yes soft=yes" },
		{ "part=giver", "read=no" },
		{ "part=giver state=picked", "read=yes" },
	},
})

-- vision-toggle (release review 2026-12-03, card
-- Tools/audits/2026-12-03-vision-toggle-bump.md): a vision turned on or off
-- by its key, the wheel or the welcome window (ns.ToggleVision), or in the
-- settings (its switch written, the settings bumped). Card Vision with Rare
-- spotted ticked: the mouse listened to. Emote Vision with Someone buffs you:
-- your buffs listened to. Seen: what's listened to right after.
local function VisionEntry(setting)
	for _, vision in ipairs(ns.VISION_LIST or {}) do
		if vision.setting == setting then return vision end
	end
end
local TOGGLED = {
	card = { setting = "cards", tick = function(on) local key = CardKey("rare") if key then db[key] = on end end,
		seen = function() return YesNo(Listens("CardMoments.lua", "UPDATE_MOUSEOVER_UNIT")) end },
	emote = { setting = "emoteVision", tick = function(on) db.emoteVisionBuffs = on end,
		seen = function() return YesNo(Listens("EmoteVision.lua", "UNIT_AURA")) end },
}
Matrix.Run({
	name = "vision-toggle",
	fixed = { client = client },
	dims = {
		{ "vision", { "card", "emote" } },
		{ "by", { "settings", "key" } },
		{ "to", { "on", "off" } },
	},
	cell = function(c)
		local part = TOGGLED[c.vision]
		Reset()
		part.tick(true)
		db[part.setting] = c.to == "off"
		Settle()
		if c.by == "settings" then
			db[part.setting] = c.to == "on"
			Settle()
		else
			local vision = VisionEntry(part.setting)
			if not vision or not ns.ToggleVision then return "no toggle" end
			ns.ToggleVision(vision, true)
			ns.SyncFeatureLoops()
		end
		local out = "listening=" .. part.seen()
		Reset()
		Settle()
		return out
	end,
	pins = {
		-- (On: listening at once, however it was turned on. Off: not.)
		{ "to=on", "listening=yes" },
		{ "to=off", "listening=no" },
	},
})
