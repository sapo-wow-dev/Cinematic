-- The Style hub's Text on You (Tools/self-combat-text-plan.md, the page's
-- redesign: Tools/self-text-page-plan.md): the game's floating combat text
-- about you ("-26", "+120 [Healer]", "<2 Combo Points>", "Mana Low"), drawn
-- by us beside you, our way. The page: SelfTextPage.lua.
--
-- How (proved by /cine debug selftext, Forever 2026-11-20): the game keeps
-- deciding what shows and its words. Its CombatText frame is hidden (alpha
-- 0; with its own setting off it draws nothing, so there'd be nothing to
-- copy) and each message it draws (its AddMessage) is copied into a text of
-- ours: the words are secret, but SetText takes them. The event its OnEvent
-- drew it for (COMBAT_TEXT_UPDATE's kind, plain; UNIT_HEALTH for Low Health...)
-- says what it is, for each kind's look. Its color: the game's (as it gave
-- it, plain), or the kind's own. (Audit 2026-12-03.)
--
-- Where: your spot on the screen. With Follow the Shoulder Cam on and the
-- camera over your shoulder, across by where it puts you
-- (ns.ShoulderYouShift, ShoulderCam.lua), eased; else the middle. Across and
-- Height move it from there.
--
-- Boards: the texts are drawn on a board, the screen's (on UIParent) or the
-- page's preview's (its own frame, smaller): the same code draws both, so
-- the preview is what a fight gives.
--
-- Each kind (a group of the game's message kinds) has its own look, each
-- part its General one's till changed: selfText_<kind><Part>.
--
-- With the page off, the Shoulder Cam's Follow HUD tab can have the game's
-- text slide with you (its Text on You row, WoW Forever; the user,
-- 2026-12-13): the same copy with every look at its default (the game's),
-- placed by that tab (ns.ShoulderTextSpot). The game's floating text setting
-- isn't touched then: off in the game, there's none to move.
--
-- The game's Text on Me ticks still decide which kinds it makes at all
-- (Options > Combat): a kind it's told not to show never reaches us.
-- Page off, or its Show in row off here: the game's text as it was.

local _, ns = ...
local _, hooksecurefunc = ns.TimedFile("Style/SelfTextStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L
local DEFAULTS = ns.DEFAULTS

DEFAULTS.selfTextStyle = false   -- the page's Enable Page
DEFAULTS.selfTextAlways = true   -- its Show in row's Always (the rest: ROW_KEY's ticks and rule)
DEFAULTS.selfTextBy = "ours"     -- who draws your combat text: "ours", "game" (as it is) or "none"
DEFAULTS.selfTextFollow = true   -- beside you while the Shoulder Cam is over your shoulder
-- (Defaults: the game's own text, only moved with the Shoulder Cam, the user
-- 2026-12-09: "default exactly as the games but just move it with the
-- shoulder cam". Before: Free side, Up, Merge repeats on.)
DEFAULTS.selfTextSide = "over"   -- "over" you, your "free" side (away from the screen's middle), "split",
                                 -- "lanes" (each kind's lane: heals left, damage right, the rest over you)
DEFAULTS.selfTextMotion = "game" -- "game" (the game's, mirrored), "up", "down", "arc", "pop"
DEFAULTS.selfTextHeight = 0      -- UI units up from your spot
DEFAULTS.selfTextAcross = 0      -- UI units right from your spot
DEFAULTS.selfTextSize = 1        -- times the base size
DEFAULTS.selfTextCrit = 1.5      -- a crit's size, times a hit's
DEFAULTS.selfTextLife = 1.6      -- seconds a text shows
DEFAULTS.selfTextFade = 0.6      -- of its life, when a text starts fading
DEFAULTS.selfTextShadow = 0.9    -- the shadow's strength (its alpha)
DEFAULTS.selfTextFont = "game"   -- "game": the game's combat text font; else a Style font
DEFAULTS.selfTextEdge = "game"   -- "game" (a drop shadow, as the game's), "edge", "both", "none"
DEFAULTS.selfTextMerge = false   -- the same kind within MERGE_WINDOW: one text, "x3"
DEFAULTS.selfTextMost = 20       -- texts at once (the oldest goes first)
DEFAULTS.selfTextSticky = false  -- crits hold a moment where they popped
DEFAULTS.selfTextLook = "game"   -- the quick look last picked (the page's tiles; changing a part keeps it)

ns.SELF_TEXT_ROW = "style:selfText" -- its Show in row

-- The kinds of text, each a group. crit: it can crit (its Crit size row).
-- taken: on the taken side when Split. lane: its side when Lanes (-1 left,
-- 1 right; none: over you). tick: the game's Text on Me setting
-- that decides whether it makes this kind at all (read, never set).
local GROUPS = {
	{ id = "damage", label = L["Damage taken"], taken = true, lane = 1, crit = true, color = { 1, 0.1, 0.1 },
		sample = "-26", critSample = "-74" },
	{ id = "miss", label = L["Misses on you"], taken = true, lane = 1, color = { 1, 1, 1 }, sample = "Dodge",
		tick = { "floatingCombatTextDodgeParryMiss_v2" } },
	{ id = "heal", label = L["Heals"], lane = -1, crit = true, color = { 0.1, 1, 0.1 }, sample = "+120", critSample = "+412" },
	{ id = "shield", label = L["Shields"], lane = -1, color = { 0.6, 0.85, 1 }, sample = "Absorb" },
	{ id = "power", label = L["Power gains"], color = { 0.3, 0.55, 1 }, sample = "+20 Mana",
		tick = { "floatingCombatTextEnergyGains_v2" } },
	{ id = "combo", label = L["Combo points"], color = { 1, 0.82, 0 }, sample = "<2 Combo Points>",
		tick = { "floatingCombatTextComboPoints_v2" } },
	{ id = "aura", label = L["Auras gained and lost"], color = { 1, 0.9, 0.4 }, sample = "<Demon Skin>",
		tick = { "floatingCombatTextAuras_v2" } },
	{ id = "alert", label = L["Spell alerts"], color = { 1, 0.82, 0 }, sample = "Overpower!",
		tick = { "floatingCombatTextReactives_v2" } },
	{ id = "low", label = L["Low health and mana"], taken = true, color = { 1, 0.1, 0.1 }, sample = "Mana Low",
		tick = { "floatingCombatTextLowManaHealth_v2" } },
	{ id = "combat", label = L["Entering and leaving combat"], taken = true, color = { 1, 1, 1 }, sample = "+Combat",
		tick = { "floatingCombatTextCombatState_v2" } },
	{ id = "reward", label = L["Reputation and honor"], color = { 0.5, 0.5, 1 }, sample = "+25 Stormwind",
		tick = { "floatingCombatTextRepChanges_v2", "floatingCombatTextHonorGains_v2" } },
	{ id = "other", label = L["Anything else"], color = { 1, 1, 1 }, sample = "Immune" },
}
local BY_ID = {}
-- A kind's parts: Show (on/off), Color ("game", "custom"; "off" from before
-- 2026-11-21 = hidden), R/G/B, Size (times General's), Crit (0: General's),
-- Font, Side, Motion ("general": General's), Sound ("none", or SOUNDS').
local PART_DEFAULTS = { Show = true, Color = "game", Size = 1, Crit = 0, Font = "general", Side = "general",
	Motion = "general", Sound = "none" }
ns.SELF_TEXT_PARTS = { "Show", "Color", "R", "G", "B", "Size", "Crit", "Font", "Side", "Motion", "Sound" }
for _, group in ipairs(GROUPS) do
	BY_ID[group.id] = group
	local key = "selfText_" .. group.id
	for part, value in pairs(PART_DEFAULTS) do DEFAULTS[key .. part] = value end
	DEFAULTS[key .. "R"], DEFAULTS[key .. "G"], DEFAULTS[key .. "B"] = group.color[1], group.color[2], group.color[3]
end
ns.SELF_TEXT_GROUPS = GROUPS

-- The game's message kinds (COMBAT_TEXT_UPDATE), by group.
local KIND = {}
for group, kinds in pairs({
	damage = { "DAMAGE", "DAMAGE_CRIT", "SPLIT_DAMAGE", "SPELL_DAMAGE", "SPELL_DAMAGE_CRIT", "PERIODIC_DAMAGE",
		"DAMAGE_SHIELD" },
	miss = { "MISS", "DODGE", "PARRY", "BLOCK", "DEFLECT", "EVADE", "IMMUNE", "REFLECT", "RESIST", "ABSORB",
		"SPELL_MISS", "SPELL_DODGE", "SPELL_PARRY", "SPELL_BLOCK", "SPELL_DEFLECT", "SPELL_EVADE", "SPELL_IMMUNE",
		"SPELL_REFLECT", "SPELL_RESIST", "SPELL_ABSORB", "PROC_RESISTED" },
	heal = { "HEAL", "HEAL_CRIT", "PERIODIC_HEAL", "PERIODIC_HEAL_CRIT" },
	shield = { "ABSORB_ADDED", "HEAL_ABSORB", "HEAL_CRIT_ABSORB", "PERIODIC_HEAL_ABSORB" },
	power = { "ENERGIZE", "PERIODIC_ENERGIZE", "RUNE" },
	combo = { "COMBO_POINTS" },
	low = { "HEALTH_LOW", "MANA_LOW" },
	aura = { "SPELL_AURA_START", "SPELL_AURA_END", "SPELL_AURA_START_HARMFUL", "SPELL_AURA_END_HARMFUL" },
	alert = { "SPELL_ACTIVE", "SPELL_CAST" },
	combat = { "ENTERING_COMBAT", "LEAVING_COMBAT" },
	reward = { "FACTION", "HONOR_GAINED" },
}) do
	for _, kind in ipairs(kinds) do KIND[kind] = group end
end

-- Sounds a kind can play as it shows (the screen's only; once per SOUND_GAP).
local SOUNDS = { tick = "IG_MAINMENU_OPTION_CHECKBOX_ON", ping = "MAP_PING", alarm = "RAID_WARNING" }
ns.SELF_TEXT_SOUNDS = SOUNDS

local BASE_SIZE = 24      -- a hit's text at Size 1 (the game's, by eye)
local CLIMB = 90          -- UI units a text moves over its life
local SIDE = 90           -- UI units from you to the side a text sits on
local GAP = 1.1           -- texts on one side kept this many lines apart
local EASE = 10           -- how fast the spot follows you (per second)
local SAME = 0.02         -- seconds: an event and a text this close are one message
local MERGE_WINDOW = 0.5  -- seconds: the same kind this close merges (Merge repeats)
local STICK = 1           -- seconds more a crit holds (Crits stay)
local SOUND_GAP = 0.3     -- seconds: one kind's sound at most this often
local POP_TIME = 0.25     -- seconds a popping crit settles in
local STICKY_LANE = 45     -- UI units a staying crit sits further out
local MIDDLE_Y = 50       -- the game's look: UI units up from the middle (where it draws its own)

-- Motion "game" on the screen: the mirror (below, MirrorStart). This one, the
-- game's worked out from its numbers, draws the preview and the samples (no
-- message of the game's to mirror).
-- Motion "game": the game's own (Blizzard_CombatText, CombatText.lua and
-- CombatTextUtil.lua, read 2026-12-09; numbers logged in game by
-- /cine debug gametextmove, q8506): each text's top starts 384 x the screen's
-- height scale (WorldFrame height / 768) up from the bottom, in UI units, and
-- climbs 225 x that over 1.9 s (Float mode 1; mode 2 falls as far; mode 3, the
-- fountain, curves 150 out to a side that swaps each text, crits still climb).
-- Fades from 1.3 s. A hit is 25 tall, a crit 30, popping to 60 in 0.05 s and
-- back by 0.2 s; crits don't climb. Damage and misses start up to 10 to
-- either side. A new text starts just under the lowest one up (16 + 10 x the
-- scale below its top); past 130 x the scale under the start it starts there
-- instead, 80 x the width scale to one side, the side swapping each time.
-- Placed from your spot (the Shoulder Cam's), Side, Across and Height; the
-- game can't be moved itself (rule forever.combattext.place-table-taints).
-- drop: how far under the start the first text's top sits. The game uses its
-- new text's GetBottom there (a secret, unread); measured from screenshots,
-- ours beside the game's: 52.5 UI units, not the text's 25 (run q8677, 3440 x
-- 1440 at UI scale 0.64; other screens not measured).
local GAME = { life = 1.9, fade = 1.3, height = 25, critLow = 30, critHigh = 60, critGrow = 0.05,
	critShrink = 0.2, start = 384, climb = 225, spacing = 10, line = 16, most = 130, aside = 80, stagger = 20,
	radius = 150, drop = 52.5 }
ns.SELF_TEXT_GAME_MOTION = GAME
local GAME_STAGGER = { DAMAGE = true, MISS = true, DODGE = true, PARRY = true, EVADE = true }
-- (Drawn as crits by the game though not named _CRIT.)
local GAME_CRIT = { HEAL_CRIT_ABSORB = true, SPELL_ACTIVE = true }

local function Secret(v) return issecretvalue and issecretvalue(v) end
-- (Its settings as read: one on a tab switched off gives its default, a tab
-- is a container; a kind's parts are its Kinds tab's. forced: the game's own
-- look for its sample, ns.SelfTextGameSample. Audit 2026-11-25: the tabs
-- gated nothing, every read was the saved one.)
local SELF_TABS, KINDS_TAB = "tabOn:Self Text Style/", "tabOn:Self Text Style/page:3"
-- (bare: a message drawn for the Follow HUD's row: the defaults, the game's
-- look, whatever this page has saved.)
local forced, bare = {}, false
local held = { active = false, row = false } -- (what it holds: its loop's gate; row: for the Follow HUD's row)
local look = setmetatable({}, { __index = function(_, key)
	if forced[key] ~= nil then return forced[key] end
	if bare then return DEFAULTS[key] end
	local db = ns.db
	if not db then return nil end
	local tab = ns.PageSwitchOf(key)
	if tab == nil and key:sub(1, 9) == "selfText_" then tab = KINDS_TAB end
	if tab and db[tab] == false and tab:sub(1, #SELF_TABS) == SELF_TABS then return DEFAULTS[key] end
	return db[key]
end })
local function DB() return look end
local function Part(group, part)
	local value = DB()["selfText_" .. group .. part]
	if value == nil then value = PART_DEFAULTS[part] end
	return value
end
ns.SelfTextPart = Part

-- Its Show in row: read four times a second at most.
local row = { at = -1, on = true }
local function RowOn()
	local db = DB()
	if db.selfTextAlways ~= false then return true end
	local now = GetTime()
	if now - row.at >= 0.25 then
		row.at = now
		local ok, on = pcall(ns.RowOnNow, ns.SELF_TEXT_ROW, false, true)
		row.on = ok and on and true or false
	end
	return row.on
end
-- (And its General tab on: who draws your text is on it. Audit 2026-11-25.)
local function On()
	return ns.StyleOn("selfTextStyle") and (ns.db or {})["tabOn:Self Text Style/page:1"] ~= false and RowOn()
end
local function PageBy() return On() and (DB().selfTextBy or "ours") or "game" end
ns.SelfTextBy = PageBy
local function By() return held.row and "ours" or PageBy() end
-- Whether its settings draw anything of ours (or none) at all, its Show in
-- row aside (that one changes with where you are: the loop below asks it).
-- Kept (ns.SettingsGate, Tools/inert-plan.md): with the page off, or the
-- game's text, no loop, no event, nothing written. (Asked only once the
-- settings are in: ns.db.)
local function PageDraws()
	return ns.StyleOn("selfTextStyle") and ns.db["tabOn:Self Text Style/page:1"] ~= false
		and (DB().selfTextBy or "ours") ~= "game"
end
ns.SelfTextPageDraws = PageDraws -- (the Follow HUD's row stands aside then)
-- (Or the Follow HUD's row has it: told of a change by ShoulderCam.lua's UpdateFollow.)
local function RowWants() return not PageDraws() and ns.ShoulderTextFollows ~= nil and ns.ShoulderTextFollows() or false end
local Live, LiveAgain = ns.SettingsGate(function() return PageDraws() or held.row or RowWants() end)

-- What's going on, for the page's chips, /cine debug and the tests. fight:
-- this fight's (or the last one's), from its start.
local stats = { copied = 0, shown = 0, dropped = 0, noEvent = 0, merged = 0, kinds = {},
	fight = { copied = 0, shown = 0, dropped = 0 } }
ns.SelfTextStats = stats

-- The game's Text on Me tick for a kind: "on", "off", or nil (no tick: it
-- always comes). Read only ([[no-mirror-blizzard-settings]]).
function ns.SelfTextGameTick(group)
	local ticks = BY_ID[group] and BY_ID[group].tick
	if not ticks then return nil end
	for _, cvar in ipairs(ticks) do
		local ok, value = pcall(GetCVar, cvar)
		if ok and value ~= nil and not Secret(value) and tostring(value) ~= "0" then return "on" end
	end
	return "off"
end

-- Boards -----------------------------------------------------------------------
-- board: { layer (its frame), anchor (the frame the texts' places are from),
-- scale (UI units to the board's), live, pool, you (fn: your spot across, in
-- UI units, from the anchor's middle), preview (no sounds, no stats) }.
local boards = {}
local function NewBoard(layer, anchor, scale, you, preview)
	local board = { layer = layer, anchor = anchor or layer, scale = scale or 1, live = {}, pool = {}, you = you,
		preview = preview }
	boards[#boards + 1] = board
	return board
end

local function FontFile(font)
	local value = font or DB().selfTextFont
	if value and value ~= "game" then
		local file = ns.StyleFontFile and ns.StyleFontFile(value)
		if file then return file end
	end
	local object = _G.CombatTextFont
	local ok, file = pcall(function() return object and object:GetFont() end)
	if ok and type(file) == "string" and not Secret(file) then return file end
	return "Fonts\\FRIZQT__.TTF"
end
ns.SelfTextFontFile = FontFile
local function Edge(fs, size, font)
	local db = DB()
	local edge = db.selfTextEdge or "game"
	local flags = (edge == "edge" or edge == "both") and "OUTLINE" or ""
	fs:SetFont(FontFile(font), size, flags)
	if edge == "game" or edge == "both" then
		fs:SetShadowColor(0, 0, 0, math.max(0, math.min(1, db.selfTextShadow or 0.9)))
		fs:SetShadowOffset(math.max(1, size / 16), -math.max(1, size / 16))
	else
		fs:SetShadowOffset(0, 0)
	end
end

-- Which side a text goes: +1 right, -1 left (from your spot), 0 over you.
local SideOf
ns.SELF_TEXT_SIDE = 90 -- (SIDE, for the page's drag mark)
function ns.SelfTextSideOf(group, youX) return SideOf(group, youX) end
SideOf = function(group, youX)
	local own = Part(group, "Side")
	if own == "over" then return 0 end
	if own == "left" then return -1 end
	if own == "right" then return 1 end
	local side = DB().selfTextSide or "free"
	if side == "over" then return 0 end
	-- (Lanes: from you, wherever the camera puts you; a kind with no lane over you.)
	if side == "lanes" then return BY_ID[group] and BY_ID[group].lane or 0 end
	-- (Away from the screen's middle. In it (no Shoulder Cam, or Follow off):
	-- over you, there's no free side; it sat 90 to your right and read off
	-- center, the user 2026-11-21. Split keeps its two sides there: right and left.)
	local x = youX or 0
	local away = x < -1 and -1 or x > 1 and 1 or 0
	if side == "split" then
		local out = away ~= 0 and away or 1
		return BY_ID[group].taken and out or -out
	end
	return away
end

local function Retire(board, index)
	local text = table.remove(board.live, index)
	text:Hide()
	text.born, text.words, text.count = nil, nil, nil
	board.pool[#board.pool + 1] = text
end
local function Clear(board)
	for index = #board.live, 1, -1 do Retire(board, index) end
end

local soundAt = {}
local function Sound(group)
	local sound = Part(group, "Sound")
	local name = SOUNDS[sound]
	local kit = name and _G.SOUNDKIT and _G.SOUNDKIT[name]
	if not kit then return end
	local now = GetTime()
	if soundAt[group] and now - soundAt[group] < SOUND_GAP then return end
	soundAt[group] = now
	pcall(PlaySound, kit, "Master")
end

-- The game's scales: WorldFrame's height / 768 and width / 1024 (its
-- CombatTextMixin:UpdateDisplayedMessages), 1 if unread.
local function GameScales()
	local okH, h = pcall(WorldFrame.GetHeight, WorldFrame)
	local okW, w = pcall(WorldFrame.GetWidth, WorldFrame)
	local sy = okH and type(h) == "number" and not Secret(h) and h > 0 and h / 768 or 1
	local sx = okW and type(w) == "number" and not Secret(w) and w > 0 and w / 1024 or 1
	return sy, sx
end
-- The game's Float mode: "1" up, "2" down, "3" the fountain (its CVar, read only).
local function GameMode()
	local ok, value = pcall(GetCVar, "floatingCombatTextFloatMode_v2")
	value = ok and not Secret(value) and tostring(value) or "1"
	return (value == "2" or value == "3") and value or "1"
end

-- Texts born together (<2 Combo Points> and <3 Combo Points>, the user 2026-12-16):
-- the game puts a new one 16 + its spacing under the last (CombatText.lua), but a
-- line is ~25 tall, so two in one moment touch. Ours leaves the missing height
-- (a line less 16) between them, only for one born under TOGETHER s before it;
-- hits seconds apart stay as the game has them. Cost: one subtraction per text up.
-- (Used by GameStart too, for the Follow HUD's row's combo texts only: one lane,
-- the user 2026-12-17. Other game texts keep the game's own spacing.)
local TOGETHER = 0.3
local function Together(v, line)
	if not v.born or GetTime() - v.born >= TOGETHER then return 0 end
	return line > 16 and line - 16 or 0
end

-- Where a "game" motion text starts, as the game's AddMessage picks it: under
-- the lowest one up on its side, or set aside when they reach too far.
-- h: its height (UI units). Its top's place is kept in text.gy (from the
-- game's start, UI units), for the next one.
local function GameStart(board, text, h, kind, together)
	local sy, sx = GameScales()
	local mode = GameMode()
	local down = mode == "2"
	local lowest = down and 0 or -GAME.drop
	local step = GAME.line + GAME.spacing * sy
	for _, other in ipairs(board.live) do
		if other.motion == "game" and other.side == text.side and other.gy then
			-- (Born together: the missing height too, so two in one lane don't touch.)
			local gap = step + (together and Together(other, h) or 0)
			if down then
				if lowest <= other.gy + gap then lowest = other.gy + gap end
			elseif lowest >= other.gy - gap then
				lowest = other.gy - gap
			end
		end
	end
	local aside = 0
	local most = GAME.most * sy
	if (down and lowest > most) or (not down and lowest < -most) then
		if text.gcrit then
			lowest = down and 0 or -GAME.drop
		else
			board.gameAside = -(board.gameAside or GAME.aside * sx)
			aside = board.gameAside
			lowest = down and most or -most
		end
	end
	board.gameDir = -(board.gameDir or 1)
	if aside ~= 0 then board.gameDir = aside > 0 and -1 or 1 end
	local stagger = GAME_STAGGER[kind] and (math.random(0, GAME.stagger) - GAME.stagger / 2) or 0
	text.gx0, text.gy0, text.gy, text.gdir, text.gh = stagger + aside, lowest, lowest, board.gameDir, h
	text.gfountain = mode == "3" and not text.gcrit
	text.gclimb = text.gcrit and 0 or (down and -GAME.climb * sy or GAME.climb * sy)
end

-- A "game" motion text at e seconds: its place (x from the game's start,
-- y of its top), alpha, and a crit's pop (its scale).
local function GameAt(text, e)
	local x, y
	if text.gfountain then
		local a = math.rad(90 * e / GAME.life)
		x = text.gx0 - text.gdir * GAME.radius * (1 - math.cos(a))
		y = text.gy0 + GAME.radius * math.sin(a)
	else
		x, y = text.gx0, text.gy0 + text.gclimb * e / GAME.life
	end
	local alpha = e < GAME.fade and 1 or math.max(0, 1 - (e - GAME.fade) / (GAME.life - GAME.fade))
	local scale = 1
	if text.gcrit then
		local height = GAME.critLow
		if e <= GAME.critGrow then
			height = GAME.critLow + (GAME.critHigh - GAME.critLow) * e / GAME.critGrow
		elseif e <= GAME.critShrink then
			height = GAME.critHigh - (GAME.critHigh - GAME.critLow) * (e - GAME.critGrow) / (GAME.critShrink - GAME.critGrow)
		end
		scale = height / GAME.critLow
	end
	return x, y, alpha, scale
end
ns.SelfTextGameAt = GameAt -- (the offline tests)

-- The mirror (the user's plan 2026-12-09, Tools/tests/self-text-mirror.md):
-- on the screen, motion "game" is the game's own text made again, not worked
-- out. For each message the game draws (our hook after its AddMessage: nothing
-- of the game's written, the place table can't be, rule
-- forever.combattext.place-table-taints), its new text's own startX (its
-- stagger and set-aside in it), endY, xDir, crit and scroll function are read
-- (plain, qf469: 10 of 10), and ours is made as its AddMessage makes
-- its: CombatTextFont, height 25 or 30, its top pinned to WorldFrame's bottom.
-- Each frame it moves by the game's own scroll function, stepped from the
-- game's own OnUpdate (a hook after it: the same elapsed, the same frame; our
-- own clock ran a frame ahead in qf469). The only thing added: your spot
-- (the Shoulder Cam's), Side, Across and Height (0 by default).
-- Its start: the game's is its new text's bottom (GetBottom, secret), under
-- the lowest one up; ours is a plain twin's made the same way (CombatTextFont,
-- the same point, one line), under ours. qf469: within 1 px of the game's.
local function MirrorFont()
	return _G.CombatTextFont
end
local twin -- (made on first use: its own see-through frame; SetFontObject put
-- a twin's own alpha 0 back to 1, the "+46" seen in all of qf469's shots)
local function TwinBottom(game)
	local font = MirrorFont()
	if not font then return nil end
	if not twin then
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetSize(1, 1)
		frame:SetPoint("CENTER")
		frame:SetAlpha(0)
		twin = frame:CreateFontString(nil, "BACKGROUND")
	end
	local loc = game.textLocations
	twin:SetFontObject(font)
	twin:SetAlpha(0)
	twin:ClearAllPoints()
	twin:SetPoint("TOP", WorldFrame, "BOTTOM", loc.startX, loc.startY)
	twin:SetText("0")
	local ok, bottom = pcall(twin.GetBottom, twin)
	if not ok or type(bottom) ~= "number" or Secret(bottom) then return nil end
	return bottom, bottom + (twin:GetStringHeight() or 0)
end
ns.SelfTextTwinBottom = TwinBottom
-- Where a mirrored text's top starts (the game's AddMessage, word for word,
-- over our own texts up): nil if unread.
local function MirrorStart(board, game, crit)
	local loc = game.textLocations
	local spacing, most = game.textSpacing, game.textOffsetMax
	if type(loc) ~= "table" or Secret(loc.startY) or Secret(spacing) or Secret(most) then return nil end
	local bottom, top = TwinBottom(game)
	if not bottom then return nil end
	local lowest
	if loc.startY < loc.endY then
		lowest = bottom
		for _, v in ipairs(board.live) do
			if v.mirror then
				local gap = 16 + spacing + Together(v, top - bottom)
				if lowest >= v.yPos - gap then lowest = v.yPos - gap end
			end
		end
		if lowest < loc.startY - most then lowest = crit and bottom or (loc.startY - most) end
	else
		lowest = top
		for _, v in ipairs(board.live) do
			if v.mirror then
				local gap = 16 + spacing + Together(v, top - bottom)
				if lowest <= v.yPos + gap then lowest = v.yPos + gap end
			end
		end
		if lowest > loc.startY + most then lowest = crit and top or (loc.startY + most) end
	end
	return lowest
end
-- The game's new text for the message it just drew (its AddMessage puts it
-- last), read into message (its startX, endY, xDir, isCrit, scroll):
-- "read"; "dropped" if it drew none (its 20 up: the game drops the new one);
-- "none" if this client has none to read or it's secret (then the worked-out
-- motion draws it).
local mirrorLast
local function TheirNew(game, message)
	local list = game and game.activeFontStrings
	if type(list) ~= "table" then return "none" end
	local theirs = list[#list]
	-- (The same newest as last time with 20 up: none was made, the pool's full.)
	local full = _G.CombatTextConstants and _G.CombatTextConstants.NumCombatTextLines or 20
	if not theirs or (theirs == mirrorLast and #list >= full) then return "dropped" end
	mirrorLast = theirs
	local x, endY, dir, scroll = theirs.startX, theirs.endY, theirs.xDir, theirs.scrollFunction
	if type(x) ~= "number" or type(endY) ~= "number" or Secret(x) or Secret(endY) or Secret(dir) or Secret(scroll)
		or Secret(theirs.isCrit) or type(scroll) ~= "function" then
		return "none"
	end
	message.startX, message.endY, message.xDir, message.isCrit, message.scroll = x, endY, dir, theirs.isCrit and true
		or false, scroll
	return "read"
end

-- One text on a board: words (secret or not), its group, crit, a color, the
-- game's kind (nil: a sample), theirs (the mirror's: the game's new text as
-- read, TheirNew; only on the mirror's board). Gives the text (nil: merged
-- into one already up).
local MirrorPlace, screen -- (below: the mirror's place, the screen's board)
local function Show(board, words, group, crit, r, g, b, kind, theirs)
	local db = DB()
	-- (Merge repeats: the same kind, not a crit, just shown: that one counts
	-- it, "x3". The words can't be added up (secret), so it shows the latest.)
	-- (And the same color: one kind has several, a power gain's is its power's
	-- (mana blue, rage red). "+20 Mana x2" took the rage text's red, audit
	-- 2026-12-03, Tools/audits/2026-12-03-self-text-merge-color.md.)
	if db.selfTextMerge ~= false and not crit then
		local now = GetTime()
		-- (ns.selfTextMergeWindow: the fight test's own, a run only: real hits
		-- come seconds apart, /cine debug selftextmerge.)
		local window = ns.selfTextMergeWindow or MERGE_WINDOW
		for index = #board.live, 1, -1 do
			local text = board.live[index]
			if text.group == group and not text.crit and text.born and now - text.born <= window
				and text.r == r and text.g == g and text.b == b then
				local count = (text.count or 1) + 1
				local ok = pcall(text.SetFormattedText, text, "%s x%d", words, count)
				if ok then
					text.count, text.words = count, words
					if not board.preview then
						stats.merged = stats.merged + 1
						if Secret(words) then stats.mergedSecret = (stats.mergedSecret or 0) + 1 end
						stats.lastMerged = text
					end
					return nil
				end
				break
			end
		end
	end
	local most = math.max(1, math.floor(tonumber(db.selfTextMost) or 20))
	while #board.live >= most do Retire(board, 1) end
	local text = table.remove(board.pool) or board.layer:CreateFontString(nil, "OVERLAY")
	local motion = Part(group, "Motion")
	motion = motion ~= "general" and motion or (db.selfTextMotion or "up")
	local critSize = Part(group, "Crit")
	if not critSize or critSize == 0 then critSize = db.selfTextCrit or 1.5 end
	local grow = (db.selfTextSize or 1) * (Part(group, "Size") or 1)
	local size = BASE_SIZE * grow * (crit and critSize or 1) * board.scale
	-- (The game's: its own heights, a crit's 30 by the game's crit kinds; the
	-- mirror's: the game's own text's crit, max power's energize too.)
	local gameCrit = crit or (kind ~= nil and GAME_CRIT[kind]) or false
	if theirs then gameCrit = theirs.isCrit end
	if motion == "game" then size = (gameCrit and GAME.critLow or GAME.height) * grow * board.scale end
	local font = Part(group, "Font")
	font = font ~= "general" and font or nil
	-- (The mirror, nothing of ours changing its look: the game's own font
	-- calls, its font object's file, flags and shadow, then its height.)
	local exact = theirs ~= nil and grow == 1 and (font or db.selfTextFont or "game") == "game"
		and (db.selfTextEdge or "game") == "game" and MirrorFont() ~= nil
	-- (A mirror's text: its scale back to 1, either look. A crit at our look
	-- pops by scale in MirrorStep; one cut mid-pop (At most, Clear) came back
	-- from the pool still popped, and nothing else on this board sets it.
	-- Audit 2026-12-09, Tools/audits/2026-12-09-self-text-mirror-scale.md.)
	if theirs then
		if text.SetTextScale and text.atScale ~= 1 then text:SetTextScale(1) end
		text.atScale = 1
	end
	if exact then
		text:SetFontObject(MirrorFont())
	else
		Edge(text, math.max(4, math.min(120, size)), font) -- (SetFont's top, Forever)
	end
	-- (Blanked before its words: a text that held secret words stays secret
	-- till then, MSBT Forever's finding, read 2026-11-21. After its font: a
	-- new text has none, and SetText with no font errors "Font not set",
	-- Forever 2026-11-21, the page's Test.)
	text:SetText("")
	text:SetTextColor(r, g, b)
	text:SetText(words)
	if exact then text:SetTextHeight(gameCrit and GAME.critLow or GAME.height) end
	text.motion = motion
	if held.row and not board.preview then board.youX, board.youY = ns.ShoulderTextSpot() end
	-- (A board not drawn yet: where you are now, so its first text picks the right side.)
	if board.youX == nil and board.you then board.youX = board.you() or 0 end
	text.group, text.crit, text.side = group, crit, SideOf(group, board.youX or 0)
	-- (Lanes: a kind with the middle lane (<2 Combo Points>) with one of its own
	-- still up: this one beside it, the other side of the middle, so two at once
	-- aren't stacked in one column. Only on Lanes, and not a kind set to Over you.
	-- Free and Over you keep their middle: no side to be free on, the user 2026-11-21.)
	-- (The Follow HUD's row, Text on You off: combo texts born together stay in ONE
	-- lane over you, kept apart by height (GameStart's Together), the user
	-- 2026-12-17. The side flip of 2026-12-16 put them in two lanes.)
	local lanes = DB().selfTextSide == "lanes"
	if text.side == 0 and Part(group, "Side") == "general" and lanes then
		for index = #board.live, 1, -1 do
			local other = board.live[index]
			if other.group == group and other.born and not other.middle then
				text.side = other.side ~= 0 and -other.side or (board.youX or 0) < 0 and -1 or 1
				break
			end
		end
	end
	text.gcrit, text.gy = gameCrit, nil
	text.mirror, text.exact = nil, nil
	if theirs then
		local game = _G.CombatText
		local y = MirrorStart(board, game, gameCrit)
		if not y then
			-- (Unread: back to the pool, counted, and drawn on the screen's
			-- board with the worked-out motion, as one with none to read. Was
			-- drawn by no one, the game's own hidden: that text lost. Audit
			-- 2026-12-09, Tools/audits/2026-12-09-self-text-mirror-unread.md.)
			text:Hide()
			board.pool[#board.pool + 1] = text
			stats.mirrorUnread = (stats.mirrorUnread or 0) + 1
			return Show(screen, words, group, crit, r, g, b, kind)
		end
		text.mirror, text.exact = true, exact
		text.scrollTime, text.scrollFunction, text.isCrit = theirs.late or 0, theirs.scroll, gameCrit or nil
		text.startX, text.startY, text.yPos, text.endY, text.xDir = theirs.startX, y, y, theirs.endY, theirs.xDir
		text:ClearAllPoints()
		text.atX, text.atY, text.atAnchor = nil, nil, nil
		MirrorPlace(board, text, theirs.startX, y)
		stats.mirrorLastAt = GetTime()
		if gameCrit then
			stats.mirrorCrits = (stats.mirrorCrits or 0) + 1
			stats.mirrorCritAt, stats.mirrorCritText = stats.mirrorLastAt, text
		end
	elseif motion == "game" then
		GameStart(board, text, size / board.scale, kind, held.row and group == "combo")
	end
	text.r, text.g, text.b = r, g, b
	text.born, text.push, text.words, text.count, text.middle = GetTime(), 0, words, 1, nil
	text.sticky = crit and db.selfTextSticky and true or false
	text.line = size * GAP
	-- (Room for it: the texts already on its side pushed along, as the game's.)
	for _, other in ipairs(board.live) do
		if other.side == text.side then other.push = other.push + text.line end
	end
	board.live[#board.live + 1] = text
	text:SetAlpha(1)
	-- (Update sets only what changed: its scale asked afresh. A mirror's: set
	-- to 1 above, kept, so a reused one isn't set again.)
	text.atAlpha = 1
	if not text.mirror then text.atScale = nil end
	text:Show()
	board.layer:Show()
	if not board.preview then
		stats.shown = stats.shown + 1
		stats.fight.shown = stats.fight.shown + 1
		stats.lastShown = text -- (its color for /cine debug selftextstyle's step 3)
		Sound(group)
	end
	return text
end

-- A text's place at t (0..1 of its life), in UI units from your spot.
local function Offset(text, t)
	local x = text.side * SIDE
	-- (A staying crit: a lane out of the way, so the hits after it climb past,
	-- not through it: run 3's "-74" and "-20" on top of each other.)
	if text.sticky then x = x + (text.side ~= 0 and text.side or 1) * STICKY_LANE end
	local along = t * CLIMB + text.push
	-- (Crits stay: barely move till their last third.)
	if text.sticky then along = text.push + t * CLIMB * math.max(0, (t - 0.66) / 0.34) end
	local motion = text.motion
	if motion == "down" then
		return x, -along
	elseif motion == "arc" then
		local dir = text.side ~= 0 and text.side or 1
		return x + dir * math.sin(t * math.pi / 2) * 60, math.sin(t * math.pi) * 50 + text.push
	elseif motion == "pop" then
		-- (Half the climb, the room between texts whole: halving that too piled
		-- Bold's texts on each other, /cine debug selftextpage run 2.)
		return x, (along - text.push) * 0.5 + text.push
	end
	return x, along
end

local function Update(board, elapsed)
	-- (For the Follow HUD's row: its spot, eased already, and the defaults.)
	local row = held.row and not board.preview
	local db = row and DEFAULTS or DB()
	if row then
		board.youX, board.youY = ns.ShoulderTextSpot()
	else
		local you = board.you and board.you() or 0
		board.youX = (board.youX or you) + (you - (board.youX or you)) * math.min(1, (elapsed or 0) * EASE)
	end
	local baseX = board.youX + (db.selfTextAcross or 0)
	local baseY = (db.selfTextHeight or 0) + (row and board.youY or 0)
	local life = math.max(0.3, db.selfTextLife or 1.6)
	local fade = math.max(0.05, math.min(0.98, db.selfTextFade or 0.6))
	local now = GetTime()
	-- (Only what changed is set: a text's one point (CENTER, nothing else is
	-- ever set on it) moved in place, its alpha while it fades, its scale
	-- while a crit pops. Every call every frame was ~0.045 ms a frame in a
	-- fight with numbers up 80% of it (bench perf otherloops, q866c,
	-- 2026-12-03). ns.perfOld.selfTextBoard: every call, as before.)
	local old = ns.perfOld and ns.perfOld.selfTextBoard
	local gameBase -- (the game's start, from the board's middle: asked once, at the first "game" text)
	for index = #board.live, 1, -1 do
		local text = board.live[index]
		local game = text.motion == "game"
		local own = game and GAME.life or text.sticky and life + STICK or life
		local t = (now - text.born) / own
		if text.mirror then
			-- (Moved by the game's own OnUpdate, MirrorStep. Gone here only if
			-- that stopped, its frame hidden by something else, a second late.)
			if t >= 1 + 1 / own then Retire(board, index) end
		elseif t >= 1 then
			Retire(board, index)
		elseif game then
			if not gameBase then
				-- (The screen's: 384 x the scale up from the bottom; a preview: its spot.)
				gameBase = 0
				if not board.preview then
					local sy = GameScales()
					local okH, _, height = pcall(ns.CoverSize)
					height = okH and type(height) == "number" and not Secret(height) and height or 768
					gameBase = GAME.start * sy - height / 2
				end
			end
			local gx, gy, alpha, scale = GameAt(text, now - text.born)
			text.gy = gy
			-- (The text's middle: its top less half its height.)
			local x = (baseX + text.side * SIDE + gx) * board.scale
			local y = (baseY + (board.lift or 0) + gameBase + gy - text.gh / 2) * board.scale
			if not text.SetTextScale then scale = 1 end
			if text.atX ~= x or text.atY ~= y or text.atAnchor ~= board.anchor then
				if text.atAnchor == nil then text:ClearAllPoints() end
				text:SetPoint("CENTER", board.anchor, "CENTER", x, y)
				text.atX, text.atY, text.atAnchor = x, y, board.anchor
			end
			if text.atAlpha ~= alpha then
				text:SetAlpha(alpha)
				text.atAlpha = alpha
			end
			if text.SetTextScale and text.atScale ~= scale then
				text:SetTextScale(scale)
				text.atScale = scale
			end
		else
			local dx, dy = Offset(text, t)
			-- (The game's look: where the game draws it, the middle, whatever
			-- your spot, Across and Height.)
			local x, y = baseX + dx, baseY + dy + (board.lift or 0)
			-- (A board's own middle spot: the preview frames you big, its middle
			-- is your chest; the game draws above your head.)
			if text.middle then x, y = dx, (board.middleY or MIDDLE_Y) + dy end
			x, y = x * board.scale, y * board.scale
			local alpha = t < fade and 1 or (1 - t) / (1 - fade)
			local scale = 1
			if text.SetTextScale then
				-- (Pop: a crit starts twice its size and settles.)
				local grow = t * own
				scale = text.motion == "pop" and text.crit and grow < POP_TIME and (2 - grow / POP_TIME) or 1
			end
			if old then
				text:ClearAllPoints()
				text:SetPoint("CENTER", board.anchor, "CENTER", x, y)
				text:SetAlpha(alpha)
				if text.SetTextScale then text:SetTextScale(scale) end
				text.atX, text.atY, text.atAnchor, text.atAlpha, text.atScale = nil, nil, nil, nil, nil
			else
				if text.atX ~= x or text.atY ~= y or text.atAnchor ~= board.anchor then
					-- (A new text has no point yet; one from the pool keeps its CENTER, moved.)
					if text.atAnchor == nil then text:ClearAllPoints() end
					text:SetPoint("CENTER", board.anchor, "CENTER", x, y)
					text.atX, text.atY, text.atAnchor = x, y, board.anchor
				end
				if text.atAlpha ~= alpha then
					text:SetAlpha(alpha)
					text.atAlpha = alpha
				end
				if text.SetTextScale and text.atScale ~= scale then
					text:SetTextScale(scale)
					text.atScale = scale
				end
			end
		end
	end
	if #board.live == 0 then board.layer:Hide() end
end

-- The screen's board, your spot following the Shoulder Cam.
local layer = CreateFrame("Frame", "CinematicSelfText", UIParent)
layer:SetAllPoints(UIParent)
layer:SetFrameStrata("HIGH")
layer:Hide()
screen = NewBoard(layer, UIParent, 1, function()
	if DB().selfTextFollow ~= false and ns.ShoulderYouShift then return ns.ShoulderYouShift() or 0 end
	return 0
end)
ns.SetOnUpdate(layer, function(_, elapsed) Update(screen, elapsed) end)
-- (Its middle is the game's screen's, with Offhand's two monitors: told as that changes, Effects.lua's ns.RefitWorldCovers.)
function ns.RefitSelfText() screen.anchor = ns.ScreenFrame() end

-- The mirror's board: its own frame, at the game's CombatText's strata and
-- level (MEDIUM 1, qf469), so it sits among the other frames where the game's
-- does. Its spot follows the Shoulder Cam as the screen's.
local mirrorLayer = CreateFrame("Frame", "CinematicSelfTextMirror", UIParent)
mirrorLayer:SetAllPoints(UIParent)
mirrorLayer:SetFrameStrata("MEDIUM")
mirrorLayer:Hide()
local mirror = NewBoard(mirrorLayer, UIParent, 1, screen.you)
ns.SetOnUpdate(mirrorLayer, function(_, elapsed) Update(mirror, elapsed) end)
-- A mirrored text's place: as the game's SetPoint, your spot, Side, Across
-- and Height added (UI units, as the game's own offsets).
function MirrorPlace(board, text, x, y)
	local db = held.row and DEFAULTS or DB()
	text:SetPoint("TOP", WorldFrame, "BOTTOM", x + (board.youX or 0) + (db.selfTextAcross or 0) + text.side * SIDE,
		y + (db.selfTextHeight or 0) + (held.row and board.youY or 0))
end
-- Each frame, from the game's own OnUpdate (after it): its steps, word for
-- word (CombatText.lua's OnUpdate), on ours.
local function MirrorStep(game, elapsed)
	local live = mirror.live
	if #live == 0 then return end
	local C = _G.CombatTextConstants
	for index = #live, 1, -1 do
		local text = live[index]
		if text.mirror then
			if text.scrollTime >= C.MessageScrollSpeed then
				Retire(mirror, index)
			else
				text.scrollTime = text.scrollTime + elapsed
				local x, y = text.scrollFunction(game, text)
				text.yPos = y
				MirrorPlace(mirror, text, x, y)
				if text.scrollTime >= C.MessageFadeOutTime then
					text:SetAlpha(math.max(0, 1 - (text.scrollTime - C.MessageFadeOutTime)
						/ (C.MessageScrollSpeed - C.MessageFadeOutTime)))
				end
				if text.isCrit then
					local low, high = C.CriticalHitMinHeight, C.CriticalHitMaxHeight
					local height
					if text.scrollTime <= C.CriticalHitScaleTime then
						height = math.floor(low + (high - low) * text.scrollTime / C.CriticalHitScaleTime)
					elseif text.scrollTime <= C.CriticalHitShrinkTime then
						height = math.floor(high - (high - low) * (text.scrollTime - C.CriticalHitScaleTime)
							/ (C.CriticalHitShrinkTime - C.CriticalHitScaleTime))
					else
						text.isCrit = nil
						height = low
					end
					-- (A look of ours: its own font at its size, popped by scale.)
					if text.exact then
						if text.isCrit then text:SetTextHeight(height) end
					elseif text.SetTextScale then
						text:SetTextScale(height / low)
						text.atScale = height / low
					end
				end
			end
		end
	end
end
local mirrorHooked = false
local function HookMirror()
	if mirrorHooked then return true end
	local game = _G.CombatText
	if type(game) ~= "table" or not game.HookScript or not _G.CombatTextConstants then return false end
	if not game:GetScript("OnUpdate") then return false end
	mirrorHooked = true
	-- (Every frame the game's runs: one count read while none of ours are up.)
	game:HookScript("OnUpdate", function(self, elapsed)
		if #mirror.live > 0 then ns.Guard(MirrorStep, self, elapsed) end
	end)
	local ok, strata = pcall(game.GetFrameStrata, game)
	if ok and type(strata) == "string" and not Secret(strata) then mirrorLayer:SetFrameStrata(strata) end
	local okL, level = pcall(game.GetFrameLevel, game)
	if okL and type(level) == "number" and not Secret(level) then mirrorLayer:SetFrameLevel(level + 1) end
	return true
end

-- The page's preview's board: texts on layer, placed from anchor, scale UI
-- units to it, you() your spot across (UI units), lift (UI units) where
-- they start from its middle. Its own update loop.
function ns.SelfTextNewBoard(previewLayer, anchor, scale, you, lift)
	local board = NewBoard(previewLayer, anchor, scale, you, true)
	board.lift = lift
	ns.SetOnUpdate(previewLayer, function(_, elapsed) Update(board, elapsed) end)
	board.Clear = Clear
	return board
end

-- Copying the game's -----------------------------------------------------------
-- The game draws each message with its CombatText's AddMessage (Blizzard_CombatText:
-- CombatTextMixin:AddMessage; older, the global CombatText_AddMessage), called
-- from its OnEvent. Our hook on AddMessage keeps the words and color as given
-- (the words secret or not); our hook on its OnEvent (after the game's) gives
-- the event that drew it: the kind is the game's own, whatever order the
-- frames get an event in. Shown as its OnEvent ends (DrewFor), in the frame
-- the game drew its own; drawn outside an OnEvent, or a power gain (combo
-- points told by a later event), a frame later (Settle).
-- (Audit 2026-12-03, Tools/audits/2026-12-03-self-text-copy.md: the kind
-- matched by time from our own COMBAT_TEXT_UPDATE swapped two messages of one
-- frame when ours got the event first; a line the game made after our hook on
-- its lines wasn't copied till the next refresh, up to 2 s; two messages of
-- one frame showed newest first.)
-- Each: { at, words, r, g, b, kind }.
local waiting = {}
local open -- the message AddMessage just gave, till its OnEvent names it
local comboAt = -1 -- when your combo points last changed (UNIT_POWER_UPDATE COMBO_POINTS)

-- The kind the game's OnEvent drew for (its messageType, CombatText.lua).
local EVENT_KIND = { UNIT_HEALTH = "HEALTH_LOW", PLAYER_REGEN_DISABLED = "ENTERING_COMBAT",
	PLAYER_REGEN_ENABLED = "LEAVING_COMBAT", RUNE_POWER_UPDATE = "RUNE" }
local function KindOf(event, arg1, arg2)
	if event == "COMBAT_TEXT_UPDATE" then
		if Secret(arg1) or type(arg1) ~= "string" then return nil end
		return arg1
	elseif event == "UNIT_POWER_UPDATE" then
		return (not Secret(arg2) and arg2 == "COMBO_POINTS") and "COMBO_POINTS" or "MANA_LOW"
	end
	return EVENT_KIND[event]
end

local function Classify(message)
	local kind = message.kind
	if not kind then
		stats.noEvent = stats.noEvent + 1
		return "other", false
	end
	stats.kinds[kind] = (stats.kinds[kind] or 0) + 1
	local group = KIND[kind] or "other"
	-- (Combo points come as ENERGIZE: told by your combo points changing in that instant.)
	if group == "power" and math.abs(comboAt - message.at) <= SAME then group = "combo" end
	return group, kind:find("_CRIT$") ~= nil
end

-- A kind's color: its own, or the game's (as it drew it; nil: its usual).
local function ColorOf(group, r, g, b)
	if Part(group, "Color") == "custom" then
		return Part(group, "R") or 1, Part(group, "G") or 1, Part(group, "B") or 1
	end
	if r ~= nil and not (Secret(r) or Secret(g) or Secret(b)) and type(r) == "number" then return r, g, b end
	local own = BY_ID[group].color
	return own[1], own[2], own[3]
end
ns.SelfTextColorOf = ColorOf
-- Whether a kind shows (its switch; "off" its color before 2026-11-21).
local function Shows(group)
	return Part(group, "Show") ~= false and Part(group, "Color") ~= "off"
end
ns.SelfTextShows = Shows

local function Drop()
	stats.dropped = stats.dropped + 1
	stats.fight.dropped = stats.fight.dropped + 1
end

-- A kind's motion ("general": General's).
local function MotionOf(group)
	local motion = Part(group, "Motion")
	if motion == "general" then motion = DB().selfTextMotion or "game" end
	return motion
end
-- One message, drawn (or dropped). The mirror's board for motion "game" with
-- the game's own text read; else the screen's.
local function DrawNow(message)
	local group, crit = Classify(message)
	-- (The game drew none, its 20 up: mirrored, so none of ours. Only for
	-- motion The game's: another motion is ours, the game's limit isn't. Was
	-- dropped for every motion, audit 2026-12-09.)
	local motion = MotionOf(group)
	if not Shows(group) or By() ~= "ours" or message.words == nil
		or (message.mirror == "dropped" and motion == "game") then
		Drop()
		return
	end
	local r, g, b = ColorOf(group, message.r, message.g, message.b)
	if message.mirror == "read" and motion == "game" then
		-- (Drawn a frame after the game's, Settle: the game's has moved that
		-- long already; ours starts as far along.)
		message.late = GetTime() - message.at
		-- (Unread, it's drawn on the screen's board instead: not counted here.)
		local text = Show(mirror, message.words, group, crit, r, g, b, message.kind, message)
		if text and text.mirror then
			stats.mirrored = (stats.mirrored or 0) + 1
		end
	else
		Show(screen, message.words, group, crit, r, g, b, message.kind)
	end
end
local function Draw(message)
	if not held.row then return DrawNow(message) end
	bare = true
	local ok, err = pcall(DrawNow, message)
	bare = false
	if not ok then error(err, 0) end
end
-- (Oldest first: in the order the game drew them. Only those drawn outside
-- its OnEvent wait here: the rest are drawn as its OnEvent ends, DrewFor.)
local function Settle()
	local now = GetTime()
	local index = 1
	while waiting[index] do
		local message = waiting[index]
		if now > message.at then
			table.remove(waiting, index)
			-- (Drawn outside its OnEvent, no event named it: as it is.)
			if message == open then open = nil end
			Draw(message)
		else
			index = index + 1
		end
	end
end
local settler = CreateFrame("Frame")
settler:Hide()
ns.SetOnUpdate(settler, function(self)
	Settle()
	if #waiting == 0 then self:Hide() end
end)

local function Drawn(game, words, r, g, b)
	if not Live() or By() == "game" then return end -- (Live first: one number, after it went back to the game's)
	stats.copied = stats.copied + 1
	stats.fight.copied = stats.fight.copied + 1
	open = { at = GetTime(), words = words, r = r, g = g, b = b }
	-- (Its new text read now, as the game left it: the mirror's.)
	open.mirror = TheirNew(game, open)
	waiting[#waiting + 1] = open
	settler:Show()
end
-- (After the game's OnEvent: the kind it drew for, then drawn at once, in the
-- frame the game drew its own, before its OnUpdate moves it. Was a frame
-- later, at the next Settle.)
local function DrewFor(_, event, arg1, arg2)
	local message = open
	if not message then return end
	open = nil
	message.kind = KindOf(event, arg1, arg2)
	-- (A power gain waits for the next Settle: combo points are told by your
	-- power's event, which may come after it in this frame.)
	if message.kind and KIND[message.kind] == "power" then return end
	-- (Only with none before it waiting: in the order the game drew them.)
	if waiting[1] == message then
		table.remove(waiting, 1)
		Draw(message)
	end
end
-- (Hooked once, when the game's CombatText is there: it loads on demand.)
local hookedGame = false
local function HookGame()
	if hookedGame then return true end
	local frame = _G.CombatText
	if type(frame) ~= "table" or not frame.HookScript then return false end
	if type(frame.AddMessage) == "function" then
		hooksecurefunc(frame, "AddMessage", function(self, words, _, r, g, b) Drawn(self, words, r, g, b) end)
	elseif type(_G.CombatText_AddMessage) == "function" then
		hooksecurefunc("CombatText_AddMessage", function(words, _, r, g, b) Drawn(nil, words, r, g, b) end)
	else
		return false
	end
	frame:HookScript("OnEvent", DrewFor)
	hookedGame = true
	return true
end

-- The game's frame hidden while ours draw (or none): alpha 0, put back as
-- it was. Kept at 0 if the game sets it again.
local hidden = { on = false, was = nil, hooked = false }
local function HideGame(want)
	local frame = _G.CombatText
	if type(frame) ~= "table" then return end
	if want and not hidden.on then
		-- (A secret alpha is not kept: put back at 1 below, as for no copy. Not
		-- seen on this frame; rule forever.alpha.secret-sticks says it can come.)
		local alpha = frame:GetAlpha()
		if Secret(alpha) then
			hidden.was = nil
			ns.NoteSecretSkip("Text on You game alpha")
		else
			hidden.was = alpha
		end
		hidden.on = true
		frame:SetAlpha(0)
		if not hidden.hooked then
			hidden.hooked = true
			hooksecurefunc(frame, "SetAlpha", function(self, alpha)
				if hidden.on and not hidden.busy and alpha ~= 0 then
					hidden.busy = true
					self:SetAlpha(0)
					hidden.busy = false
				end
			end)
		end
	elseif not want and hidden.on then
		hidden.on = false
		hidden.busy = true
		frame:SetAlpha(hidden.was or 1)
		hidden.busy = false
	end
end

-- An addon with combat text of its own may have hidden the game's frame
-- (Hide, not alpha: FlareUI's scrolling combat text). Hidden, the game draws
-- nothing (CombatText.lua's OnEvent asks IsVisible), so there's nothing to
-- copy: shown again while ours draw, at alpha 0 as HideGame has it, and
-- hidden again once they don't.
local woken = false
local function WakeGame(want)
	local frame = _G.CombatText
	if type(frame) ~= "table" then return end
	if want then
		if not frame:IsShown() then
			frame:Show()
			woken = true
		end
	elseif woken then
		woken = false
		frame:Hide()
	end
end

local Refresh, Watch -- (below)
local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then
		-- (The game's CombatText to hook, an addon turning its text off: only
		-- while ours draw or something is held. Not: these go, till a refresh
		-- that wants them (Watch).)
		if not ns.db then return end
		if held.active or Live() then
			ns.Guard(Refresh)
		elseif event == "PLAYER_ENTERING_WORLD" then
			Watch(false)
		end
		return
	end
	if By() == "game" then return end
	if event == "UNIT_POWER_UPDATE" then
		local _, power = ...
		if not Secret(power) and power == "COMBO_POINTS" then comboAt = GetTime() end
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- (A new fight: its own counts, for the page's Last fight chip.)
		stats.fight = { copied = 0, shown = 0, dropped = 0 }
	end
end)
watcher:RegisterEvent("ADDON_LOADED")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
local watching = true
function Watch(on)
	if on == watching then return end
	watching = on
	if on then
		watcher:RegisterEvent("ADDON_LOADED")
		watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	else
		watcher:UnregisterEvent("ADDON_LOADED")
		watcher:UnregisterEvent("PLAYER_ENTERING_WORLD")
	end
end

-- (Settings changed elsewhere, a profile, Style's own switch, its Show in
-- row: caught up within two seconds.) (Only while its settings draw ours or
-- none, or what it holds isn't let go yet: put back, it stops. Audit
-- 2026-11-25: it ran forever; 2026-12-03: and with the game's text picked.)
ns.FeatureLoop(CreateFrame("Frame"), function() ns.RefreshSelfTextStyle() end, function()
	return held.active or (ns.db ~= nil and Live())
end, 2)
-- (A profile loaded, a theme picked, the settings window closed.)
ns.Listen("SETTINGS_CHANGED", function()
	if ns.db and (held.active or Live()) then ns.Guard(Refresh) end
end)

-- The game's floating combat text kept on while ours copies it: with it off
-- the game draws nothing to copy (/cine debug selftext, step off), and an
-- addon like BattleText Forever turns it off. The one game setting this page
-- needs ([[no-mirror-blizzard-settings]]'s exception); let go when off, and
-- at logout.
local GAME_TEXT_ON = ns.CVarSet("Floating combat text on", "Text on You (copies the game's text)",
	{ playerWins = true, keep = true, values = { enableFloatingCombatText = "1" } })
ns.SELF_TEXT_GAME_ON = GAME_TEXT_ON
local letGo = CreateFrame("Frame")
letGo:RegisterEvent("PLAYER_LOGOUT")
letGo:SetScript("OnEvent", function() pcall(ns.ApplyCVarSet, GAME_TEXT_ON, false) end)

function Refresh()
	-- (Stopped for the session, ns.Suspend: its game settings were let go,
	-- so none written again till /cine resume, which runs this. Release
	-- review 2026-11-22: this every-2-s refresh undid the stop.)
	if ns.IsSuspended and ns.IsSuspended() then return end
	held.row = RowWants()
	local by = By()
	local active = by ~= "game"
	held.active = active -- (Audit 2026-11-25: its loop's gate)
	Watch(active or Live())
	-- (For the Follow HUD's row the game's setting and frame are left as they
	-- are: what it doesn't draw, there's nothing to move.)
	local pageOurs = by == "ours" and not held.row
	ns.ApplyCVarSet(GAME_TEXT_ON, pageOurs)
	if active then
		HookGame()
		HookMirror()
	end
	-- (Let go: hidden again before its alpha comes back. Woken: after it's at 0.)
	if not pageOurs then WakeGame(false) end
	-- (ns.selfTextGameShown: a test's, the game's own beside ours.)
	HideGame(active and not ns.selfTextGameShown)
	if pageOurs then WakeGame(true) end
	if active then
		watcher:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
		watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
	else
		watcher:UnregisterEvent("UNIT_POWER_UPDATE")
		watcher:UnregisterEvent("PLAYER_REGEN_DISABLED")
	end
	if by ~= "ours" then
		Clear(screen)
		Clear(mirror)
		wipe(waiting)
		open = nil
	end
end
-- After a setting changes (its page, a profile, a test): asked afresh.
function ns.RefreshSelfTextStyle()
	LiveAgain()
	Refresh()
end

-- A sample, as a message of that kind would show: on the screen, or on a
-- preview's board (board). Plain words; its color as its look says.
-- Gives the text (nil: merged, or its kind is off).
function ns.SelfTextSample(words, group, crit, board)
	group = BY_ID[group] and group or "other"
	if not Shows(group) then return nil end
	return Show(board or screen, words, group, crit, ColorOf(group))
end
-- The game's own look, as it'd draw it (the preview's The game's): its
-- middle, its font and color, no look of ours.
function ns.SelfTextGameSample(words, group, board)
	group = BY_ID[group] and group or "other"
	local own = BY_ID[group].color
	-- (Over what's read, not written into the saved ones. Audit 2026-11-25.)
	forced.selfTextSize, forced.selfTextFont, forced.selfTextEdge, forced.selfTextMotion, forced.selfTextMerge =
		1, "game", "game", "up", false
	local ok, text = pcall(Show, board or screen, words, group, false, own[1], own[2], own[3])
	wipe(forced)
	if not ok then error(text, 0) end
	if text then text.side, text.motion, text.middle = 0, "up", true end
	return text
end

-- For the page and tests: how it stands.
function ns.SelfTextState()
	return {
		on = On(), by = By(), row = held.row, hidden = hidden.on, hooked = HookGame(), live = #screen.live, waiting = #waiting,
		spot = screen.youX or 0, stats = stats, rowOn = RowOn(), mirrorHooked = mirrorHooked,
		mirrorLive = #mirror.live, mirrorSpot = mirror.youX or 0,
		-- (Its frame's effective alpha times its own: a FontString has no
		-- GetEffectiveAlpha on Forever, "attempt to call a nil value", q3f7e.)
		twinAlpha = twin and twin:GetParent():GetEffectiveAlpha() * twin:GetAlpha() or nil,
	}
end
ns.selfTextFrames = { layer, mirrorLayer, settler } -- (the offline test runs just these)
ns.SelfTextScreenBoard = screen
ns.SelfTextMirrorBoard = mirror -- (Dev/SelfTextStyleTest.lua's combo step reads both boards)
end) -- (ns.Module "style")
