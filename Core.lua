-- Cinematic: fades the UI out between fights and slides in letterbox bars.
--
-- Only SetAlpha is used on Blizzard frames (never Show/Hide), so it is safe
-- to touch protected frames like action bars even during combat lockdown.

local ADDON_NAME, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Core.lua")
local L = ns.L

-- Retail (the main game) rather than a Classic client such as WoW Forever.
-- Most differences are handled by checking whether an API or frame exists;
-- this is for the few that differ by design (data files, retail-only options).
ns.isRetail = WOW_PROJECT_ID ~= nil and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
-- Recent allies (WoW Forever's Recent Allies list, 2026-12-03): Name Style's
-- and the Names grid's Recent allies rows. Not on retail (no rows: hidden,
-- not greyed). Here, before Effects.lua and NameRowLook.lua both list them.
ns.RECENT_ALLIES_ON = not ns.isRetail and C_RecentAllies ~= nil and C_RecentAllies.IsRecentAllyByGUID ~= nil
-- Classic Era (game 11509) rather than WoW Forever (16001): isRetail lumps
-- them, this tells them apart where the names differ. (The line sits between
-- those two numbers: Forever's is below 20000, so that's no test.)
ns.isClassicEra = not ns.isRetail and GetBuildInfo ~= nil and (select(4, GetBuildInfo()) or 0) < 16000
-- WoW Forever itself (16001), not the other Classic games (2.5, 3.8, 4.4, 5.5):
-- for what's proven there only.
ns.isForever = not ns.isRetail and not ns.isClassicEra and GetBuildInfo ~= nil and (select(4, GetBuildInfo()) or 0) < 20000
-- Players have a first and a last name (WoW Forever: one realm, no realms):
-- UnitName gives them as name, "realm"; chat, system lines, the guild list
-- and /targetexact write "First Last". Two players can share a first name,
-- so a player is known by the whole of it.
ns.SURNAMES = not ns.isRetail and not ns.isClassicEra

-- A player's name, the one way it's compared everywhere: on Forever
-- "First Last" (UnitName's two returns, or a name written "First-Last" or
-- "First Last"); elsewhere the name without its realm, as before. nil for
-- no name or a secret one. No garbage for a name already in that form.
function ns.NameKey(name, last)
	-- (Secret asked first: even == "" on a secret name errors, the minimap
	-- sweep, 2026-12-12.)
	if issecretvalue and (issecretvalue(name) or issecretvalue(last)) then return nil end
	if type(name) ~= "string" or name == "" then return nil end
	if not ns.SURNAMES then return name:match("^[^%-]+") or name end
	if type(last) == "string" and last ~= "" then return name .. " " .. last end
	if name:find("-", 1, true) then return (name:gsub("%-", " ", 1)) end
	return name
end
-- A text with its first letter capitalized, whole characters: sub(1, 1) cuts a
-- Russian letter (2 bytes) in half and shows a box (B134). ASCII, Latin-1
-- accents, Cyrillic and Greek; any other first character stays as it is.
function ns.UpperFirst(text)
	local b1, b2 = text:byte(1, 2)
	if not b1 then return text end
	if b1 < 128 then return text:sub(1, 1):upper() .. text:sub(2) end -- utf8: ascii (the first byte is ASCII here)
	if not b2 then return text end
	local n1, n2
	if b1 == 0xC3 and b2 >= 0xA0 and b2 <= 0xBE and b2 ~= 0xB7 then n1, n2 = b1, b2 - 32 -- à-þ
	elseif b1 == 0xD0 and b2 >= 0xB0 and b2 <= 0xBF then n1, n2 = 0xD0, b2 - 32 -- а-п
	elseif b1 == 0xD1 and b2 <= 0x8F then n1, n2 = 0xD0, b2 + 32 -- р-я
	elseif b1 == 0xD1 and b2 >= 0x90 and b2 <= 0x9F then n1, n2 = 0xD0, b2 - 16 -- ѐ-џ (incl. ё)
	elseif b1 == 0xCE and b2 >= 0xB1 and b2 <= 0xBF then n1, n2 = 0xCE, b2 - 32 -- α-ο
	elseif b1 == 0xCF and b2 <= 0x81 then n1, n2 = 0xCE, b2 + 32 -- π ρ
	elseif b1 == 0xCF and b2 >= 0x83 and b2 <= 0x89 then n1, n2 = 0xCE, b2 + 32 -- σ-ω
	else return text end
	return string.char(n1, n2) .. text:sub(3) -- utf8: ascii (after the first character, whole)
end
-- Where a text breaks UTF-8 (the byte's place), or nil when it is whole: a lone
-- lead byte, a stray continuation byte, a cut sequence. The labs and the card
-- checks run every shown text through it (B134). Plain English costs one find.
function ns.Utf8Broken(text)
	if type(text) ~= "string" or not text:find("[\128-\255]") then return nil end
	local i, n = 1, #text
	while i <= n do
		local b = text:byte(i)
		local more = b < 0x80 and 0 or (b >= 0xC2 and b <= 0xDF) and 1 or (b >= 0xE0 and b <= 0xEF) and 2
			or (b >= 0xF0 and b <= 0xF4) and 3 or nil
		if not more then return i end
		for k = 1, more do
			local c = text:byte(i + k)
			if not c or c < 0x80 or c > 0xBF then return i end
		end
		i = i + more + 1
	end
	return nil
end
-- A text cut to at most n bytes, whole characters only (a Russian letter is 2
-- bytes, a Chinese one 3: a plain sub leaves half of one, B134).
function ns.Utf8Cut(text, n)
	if #text <= n then return text end
	local i = n + 1
	while i > 1 do
		local b = text:byte(i)
		if b < 0x80 or b > 0xBF then break end
		i = i - 1
	end
	return text:sub(1, i - 1) -- utf8: ascii (cut at a character boundary)
end
-- The first n characters of a text (not bytes).
function ns.Utf8Left(text, n)
	local i, size = 1, #text
	while n > 0 and i <= size do
		local b = text:byte(i)
		i = i + (b < 0xC0 and 1 or b < 0xE0 and 2 or b < 0xF0 and 3 or 4)
		n = n - 1
	end
	return text:sub(1, i - 1) -- utf8: ascii (cut at a character boundary)
end
-- The same for a unit: NameKey(UnitName(unit)).
function ns.UnitNameKey(unit)
	return ns.NameKey(UnitName(unit))
end

BINDING_HEADER_CINEMATIC = "Cinematic"
-- (Set again once the language is known: see Locales.lua.)
local function SetBindingNames()
	-- (Our group's sub-headings: Bindings.xml's header="...".)
	BINDING_HEADER_CINEMATIC_GENERAL = L["General"]
	BINDING_HEADER_CINEMATIC_CAMERAS = L["Cameras"]
	BINDING_HEADER_CINEMATIC_VISIONS = L["Visions"]
	BINDING_HEADER_CINEMATIC_WHEELS = L["Wheels"]
	BINDING_HEADER_CINEMATIC_QUESTCHAT = L["Quests and chat"]
	BINDING_NAME_CINEMATIC_QUESTSENSE = L["Quest Sense"]
	BINDING_NAME_CINEMATIC_TOGGLE = L["Toggle CineMode"]
	BINDING_NAME_CINEMATIC_HIDEUI = L["Hide the UI (keep the look)"]
	BINDING_NAME_CINEMATIC_SCREENSHOT = L["Take a CineShot"]
	BINDING_NAME_CINEMATIC_TOGGLEEFFECTS = L["Toggle visual effects"]
	BINDING_NAME_CINEMATIC_TOGGLELETTERBOX = L["Toggle letterbox bars"]
	BINDING_NAME_CINEMATIC_CAMWHEEL = L["Camera wheel (hold)"]
	BINDING_NAME_CINEMATIC_CAM_IDLE = L["Start the AFK camera"]
	BINDING_NAME_CINEMATIC_CAM_COZY = L["Start the cozy camera"]
	BINDING_NAME_CINEMATIC_CAM_VISTA = L["Start the vista camera"]
	BINDING_NAME_CINEMATIC_CAM_FISH = L["Start the fish camera"]
	BINDING_NAME_CINEMATIC_CAM_TELE = L["Start the tele camera"]
	BINDING_NAME_CINEMATIC_CAM_WALK = L["Start the RP walk camera"]
	BINDING_NAME_CINEMATIC_CAM_RUN = L["Start the auto-run camera"]
	BINDING_NAME_CINEMATIC_CAM_DEATH = L["Test the death camera"]
	BINDING_NAME_CINEMATIC_STOPCAM = L["Stop the camera"]
	for n = 1, 5 do
		_G["BINDING_NAME_CINEMATIC_CUSTOMTRIGGER" .. n] = (L["Scene key %d"]):format(n)
	end
	BINDING_NAME_CINEMATIC_PINFRAME = L["Pin frame/group"]
	BINDING_NAME_CINEMATIC_TOGGLETOOLTIPS = L["Show or hide tooltips"]
	-- (The old Show hidden tooltips (hold) key: kept only so a key set on it isn't lost; it now does what
	-- the one tooltip key does, and Frames.lua's MoveTooltipKeys moves it there at login.)
	BINDING_NAME_CINEMATIC_SHOWTOOLTIPS = L["Show or hide tooltips (old key)"]
	BINDING_NAME_CINEMATIC_HIDECURSOR = L["Hide Cursor till moves"]
	BINDING_NAME_CINEMATIC_MOUSELOOK = L["Mouse Look on and off"]
	BINDING_NAME_CINEMATIC_RELOAD = L["Reload the UI"]
	BINDING_NAME_CINEMATIC_TOGGLESETTINGS = L["Toggle settings"]
	BINDING_NAME_CINEMATIC_KEYMAP = L["Keyboard map (hold, or tap to keep it up)"]
end
SetBindingNames()
ns.OnLanguage(SetBindingNames)

-- The debuffs Heroism, Bloodlust and the like leave: Sated, Exhaustion,
-- Temporal Displacement, Insanity, Fatigued (hunter pets), Exhaustion (Evoker).
ns.LUST_DEBUFFS = { 57724, 57723, 80354, 95809, 264689, 390435 }
local DEFAULTS = {
	enabled = true,
	fadeUI = true,            -- CineMode fades the UI (off: just the visual effects, over the normal UI)
	minimapButton = true,     -- show the minimap button
	addonCompartment = true,  -- list Cinematic in the game's addon compartment
	slashComplete = true,     -- suggestions over the chat box while typing /cine (SlashComplete.lua)
	shareData = true,         -- send and take data from other Cinematic players (General's switch; BoatRide.lua)
	menuBacking = false,      -- a solid backing behind the game's whole settings window (Skin.lua ApplyMenuBacking)
	menuWheelPad = false,     -- the Menu wheel looks and pages like the gamepad menu (QoL/MenuWheel.lua; Forever)
	minimapAngle = 205,       -- its position around the minimap, in degrees (clear of the dungeon finder's eye)
	hideWorldText = false,    -- no floating world text at all (XP gained, damage and healing numbers): a blank font, from the next game start
	visualEffects = true,     -- the Visual Effects page's master switch (off: none of its effects)
	timeOfDayMessage = true,  -- "Dusk" under the zone name on login and /reload, and when it
	                          -- changes, with a fitting sound (rooster, bells, frogs, owl, wolf)
	offInDungeons = false,    -- no cinematic mode in dungeons (and scenarios)
	offInRaids = false,
	offInPvP = false,         -- PvP flagged out in the world (not dungeons, raids, battlegrounds or arenas)
	offInBGs = false,         -- battlegrounds and arenas
	offInCities = false,      -- capital cities
	offInWorld = false,       -- the open world: anywhere outside instances, cities and inns
	offInParty = false,       -- while in a party (not a raid group)
	offInRaidGroup = false,   -- while in a raid group
	offWhileMoving = false,   -- while walking, running (auto-run too) or riding about yourself (not RP walking or flights)
	movingBackAfter = 15,     -- ...until you've kept moving this many seconds
	movingStillAfter = 15,    -- ...or stood still this many seconds
	exitByRow = false,        -- your own rule (its Show in row, cine:exit) takes you out of CineMode too, beside the switches above
	cineExitAlways = false,   -- that row's Always: never in CineMode
	fadeOutTime = 1.5,        -- every fade out, in fights and after them (once the Calm Timer is over) too
	fadeInTime = 1.5,
	combatFadeInTime = 0.2,   -- ...for fades in during a fight (the UI coming back as it starts)
	hiddenAlpha = 0,          -- Opacity while hidden: how much of what CineMode hides still shows (0-1); a row's own: rowHiddenAlpha
	-- (Off to start since 2026-12-18, by the row's switch then; by the page's since 2026-12-26, so the page's own switch
	-- says so. Migrations.lua: letterboxOffV1, effectPagesV1 keep players' as they were.)
	letterbox = true,       -- its Show in row's own switch
	letterboxPage = false,  -- the Letterbox page's Enable Page (off: no bars; tintPage: the Time of day page's)
	letterboxKeyAlone = false, -- the letterbox key with that page off: set by the update for who used it so (effectPagesV1)
	tintPage = true,
	tintStyle = true, -- the Zones page's switch (here, not in Style/TintStyle.lua: Blank Slate's off counts with a part left out)
	-- The Weather page's Enable Page (2026-11-23: its own icon, out of General),
	-- and its Style tab's: your color per weather and how fast it blends.
	-- (Off to start with since 2026-12-26, the user: new installs and resets only. Migrations.lua's atmosphereStartV1.)
	weatherPage = false,
	-- The Screen Effects page's Enable Page (2026-12-06: its own icon, out of
	-- General): off, no vignette, glow or haze; their rows keep their settings.
	screenEffectsPage = true,
	weatherStyle = true,
	weatherPreviewKind = "Rain", -- (the weather its Preview shows: Rain, Snow or Sandstorm)
	weatherBlendTime = 8,
	weatherRainR = 0.62, weatherRainG = 0.66, weatherRainB = 0.74,
	weatherSnowR = 0.86, weatherSnowG = 0.91, weatherSnowB = 1,
	weatherSandstormR = 1, weatherSandstormG = 0.82, weatherSandstormB = 0.6,
	letterboxSize = 0.03,  -- fraction of screen height: the top bar (both while linked)
	letterboxSizeBottom = 0.03, -- ...the bottom bar's, with letterboxLinked false
	letterboxLinked = true, -- the bottom bar goes by the top's (the Letterbox page's link, 2026-11-24)
	letterboxAlpha = 1,    -- bar opacity
	-- The bars' look: the Style hub's Letterbox page (letterboxStyle: on; off,
	-- these defaults, whatever the page's set to). Size and opacity are its too.
	letterboxStyle = true,
	letterboxSizeBy = "height", -- "height" (letterboxSize) or "aspect": what a film's frame leaves
	letterboxAspect = 2.39,     -- ...that frame's width over its height
	letterboxColor = "black",   -- "black" or "custom" (letterboxR/G/B)
	letterboxR = 0.06, letterboxG = 0.09, letterboxB = 0.13,
	letterboxEdge = "hard",     -- "hard" or "soft": feathered into the scene past the bar
	letterboxFeather = 20,      -- ...over this many UI units
	letterboxLine = "none",     -- a line along the inner edge: "none", "gold" or "custom"
	letterboxLineR = 1, letterboxLineG = 0.82, letterboxLineB = 0,
	letterboxMotion = "slide",  -- "slide" in, or "fade" in at full height
	letterboxTime = 0,          -- seconds to come in or go (0: with the UI's fades)
	-- The Visual Effects page's "Turn off in" grid for the letterbox, tint,
	-- vignette and weather:
	-- <effect>OffIn<where> (ns.EFFECT_OFF_WHERE), <effect>OffInCombat (gone in
	-- fights, back once the Calm Timer has run out after) and
	-- <effect>OnlyInCameras (only while a camera mode runs). Set below.
	calmTime = 30,            -- Calm Timer: seconds after a fight before things settle back (nameplates
	                          -- and names shown for fights go, the visual effects fade back in)
	                          -- (30 for new installs since 2026-12-17, the user; was 60: a player from
	                          -- before keeps 60, Migrations.lua CalmTimeKeepForOld.)
	calmEndsAtFull = true,    -- the Calm Timer runs out early once health and power are back to full
	calmEndsAtFullPet = true, -- ...and your pet's health too
	calmFullAfter = 6,        -- ...this many seconds after they're full
	tintPreset = "zonetime",   -- screen tint over the game world (see TINT_PRESETS)
	tintStrength = 1,
	-- Color tint (Screen Effects page, 2026-12-18): one look (Warm, Cool, a tint of yours...) laid over the
	-- world ON TOP of the time of day and zone colours, which tintPreset now only picks (zonetime,
	-- timeofday, zone, none). Off to start with; a fixed look saved in tintPreset moves here
	-- (Migrations.lua, ns.TintColorFromPreset). Its strength is its own.
	tintColorOn = false,
	tintColor = "warm",
	tintColorStrength = 1,
	holidayMoods = false,  -- during a holiday the zone's tint leans to its color, and the time-of-day title names it (Holidays.lua)
	tintClassicBoost = false, -- classic clients, on: the tint a little stronger, as their brighter world hides it (Tint.lua)
	tintCustomR = 1, tintCustomG = 0.8, tintCustomB = 0.6,
	tintDrift = true,      -- tint strength slowly wanders up and down over a few minutes
	tintDriftAmount = 0.08, -- how far it wanders, as a fraction of the strength (0.08 = +/-8%)
	mapDim = 0,            -- in CineMode the world map takes the tint's colour and goes this much darker (0 = off; Tint.lua)
	mapDimFollowTint = false, -- Match the tint: mapDim is the most, scaled by how dark the tint is now (Tint.lua)
	-- Darkened screen edges: off to start with (2026-11-23). It never showed
	-- till then (Step dropped its wanted), so on for everyone would have
	-- brought it in unasked; Migrations.lua's vignetteOffV1 turns it off once.
	vignette = false,
	vignetteStrength = 0.1,
	vignetteCavesOn = false, -- the vignette at a strength of its own in caves (Caves.lua)
	vignetteCaves = 0.3,
	innGlow = true,        -- indoors in an inn: lift the outdoor tint and add a warm glow
	innGlowAmount = 0.02,  -- light the inn glow adds at its brightest (0.1 = 10%)
	tintClock = "game",    -- time-of-day tint follows "game" (realm) time or "local" (computer) time
	timeTintStrength = 1,  -- how strongly the time-of-day colour applies (both time presets)
	tintFloor = 0,         -- Never darker than: the tint (with the weather's) is lifted to at least this brightness (0 = off; Tint.lua)
	tintPreviewHour = -2,  -- options-page preview of the time-of-day tint at this hour (-1 = now, -2 = not picked)
	alwaysShowMinimap = false, -- keep the whole minimap group visible in cinematic mode
	alwaysShowWaypoint = true, -- keep retail's quest waypoint visible in cinematic mode
	questTimerShow = true,     -- keep the quest timer visible in cinematic mode while one runs (retail: the tracker's timers)
	petUnhappyShow = false,    -- keep the pet frame visible in cinematic mode while a hunter's pet isn't happy (not retail; Hunter page)
	petUnhappyHideInCam = true, -- ...except while a camera mode is running
	-- Swing timer page (not retail), in CineMode and out:
	swingSmartShow = true,     -- melee and ranged bars only while that weapon is in use
	swingHideAfter = 5,        -- ...seconds after its last swing or shot (and the bar running down) it fades
	swingHideOffHand = false,  -- never show the off-hand bar
	questRevealOnAccept = true, -- accepting a quest shows the quest tracker as a mouseover would
	questAcceptCalm = false,    -- ...and stays up for the Calm Timer (if longer than the mouseover time)
	questRevealOnProgress = true, -- quest objective progress shows the quest tracker the same way
	questProgressCalm = false,  -- ...and stays up for the Calm Timer (if longer than the mouseover time)
	questRevealOnScenario = true, -- scenario progress (stages, raid/dungeon objectives) shows it the same way
	questScenarioCalm = false,  -- ...and stays up for the Calm Timer (if longer than the mouseover time)
	questRevealOnlyThat = true, -- those two reveals show just that quest, the rest of the tracker faded
	questRevealCollapse = true, -- ...drawn at the top of the tracker, not in its own place under the faded ones
	questSearch = false,        -- the Quest Log's search box also filters the tracker (needs questSearchBox)
	questSearchBox = false,     -- a search box of our own on the quest tracker's header (UI/QuestSearch.lua)
	questSearchKeepOpen = true, -- the tracker stays up while a search has text (off: it fades as usual)
	questSearchAll = true,      -- a search also lists the quests you aren't tracking, under their own line
	questOthers = false,        -- a section under the quest tracker lists the quests you aren't tracking (UI/QuestSearch.lua)
	questOthersCollapsed = false, -- ... starting folded to its header
	questRevealTime = 8,        -- seconds a reveal keeps the tracker up, in place of the mouseover time (0 = off)
	-- Party & Raid's Show Advanced (2026-12-13): which changes to your group are the
	-- Hover Groups' Group joins or leaves event. All on: as it was before the page.
	groupRevealYouStart = true, -- you starting a group (inviting someone)
	groupRevealYouJoin = true,  -- you joining someone's, or a queued dungeon's
	groupRevealJoins = true,    -- someone joining yours
	groupRevealLeaves = true,   -- someone leaving it (or you)
	groupRevealTime = 0,        -- seconds it keeps its frames up, in place of the mouseover time (0 = off)
	minimapRevealOnPing = true, -- a group member pinging the minimap shows it as a mouseover would
	cooldownWhileRecharging = false, -- the Cooldown Manager stays up while a cooldown recharges (Mouseover groups
	                                 -- with Cooldown recharging ticked: the Cooldowns group by default)
	cooldownAfterCombat = true,     -- ...only within the Calm Timer after a fight (these two: the Essential bar,
	                                -- with Enhanced Cooldown Manager's; the Utility bar's below)
	cooldownUtilityWhileRecharging = false,
	cooldownUtilityAfterCombat = true,
	cooldownSmartDefaults = true, -- Cooldown Manager page: spells with no cooldown default to Smart set's pick
	minimapIndoors = false,    -- keep the minimap up indoors (hidden there, its map goes stale)
	minimapKeepQuest = false,  -- keep the minimap up while a quest is tracked (off to start with since 2026-11-10)
	minimapKeepQuestFor = 1,   -- ...only this many minutes after picking one up or progress on one (0 = off)
	minimapKeepZones = "",     -- ...and in these zones: map IDs, comma-separated (ns.IsMinimapKeptInZone)
	minimapKeepPrey = true,    -- ...and while hunting your prey (retail; ns.IsHuntingPrey)
	-- Reveal (Minimap page): the faded minimap comes up while one of these is on
	-- it (NodeSweep.lua looks; with any ticked it's kept full size, icons hidden).
	minimapRevealNodes = true,   -- ore, herbs and treasure (the tracking has to be on)
	-- ...and how one is marked where it shows up (NodeSweep.lua): "mark" (a
	-- silent ring of ours, just you), "ping" (the game's ping: sound, your
	-- group sees it), "off".
	minimapNodeMark = "mark",
	-- ...and which kinds get their icon on the node, kept there while it's on
	-- the minimap (NodeSweep.lua): kinds comma-separated (ore, herb), "" none.
	minimapNodeIcons = "",
	-- ...the same box where the game stopped answering the pretend mouse (WoW
	-- Forever game 70862 on): the cursor sweep, the faded minimap moved under
	-- your real mouse (NodeSweep.lua). Off to start with: it's a workaround.
	minimapNodesByCursor = true, -- (on again 2026-11-10: the quest area outline is hidden while faded now, NodeSweep.lua)
	-- ...and pings where it heard what it found, for the kinds ticked (comma
	-- list of ore, herb, treasure, unknown; "" none: NodeSweep.lua cursor.Mark).
	-- (Was minimapNodePing, on or off, till 2026-12-01: Migrations.lua. Ore and
	-- herbs to start, the user 2026-12-01.)
	minimapDotPing = "ore,herb",
	minimapDotNames = true,       -- ...and names the ore or herb by the minimap (NodeSweep.lua cursor.NameDot, 2026-11-30)
	-- ...and under that (NodeSweep.lua cursor.Judge, cursor.Learn, cursor.SwitchTick):
	minimapDotGatherOnly = true,  -- only nodes your skill can gather bring it up
	minimapDotUnknown = "reveal", -- a dot no name fits: "reveal" (brings it up) or "skip"
	-- (A dot three or more lines tall counts as one no name fits, 2026-12-02; an
	-- unnamed dot always learns its name from its loot: no setting, the settings audit 2026-11-30.)
	minimapDotSwitch = false,     -- under Nearby Dots: switch Find Herbs and Find Minerals as you move (changes your tracking)
	-- The Dot names list: names not named, names that don't bring it up (comma
	-- lists), names you added ("kind~name", ";" between) and learned
	-- ("kind~label~width~font", ";" between).
	minimapDotNameOff = "",
	minimapDotRevealOff = "",
	minimapDotAdded = "",
	minimapDotLearned = "",
	-- ...where: its Show in row (row "minimap:dots", NodeSweep.lua: Combat and
	-- Location), Open world ticked to start with. (Since 2026-11-13; the old
	-- In combat too and Except in boxes below are read once, to move them over.)
	minimapNodesInCombat = false, -- (old: In combat too)
	nodesOffInCities = true,     -- (old: Except in. Cities have no nodes; instances and BGs
	nodesOffInDungeons = true,   -- were kept clear of the workaround, user's ask 2026-11-10)
	nodesOffInRaids = true,
	nodesOffInPvP = true,
	minimapRevealTurnIns = true, -- quests of yours that are done
	minimapRevealAreas = true,   -- the areas of quests of yours that aren't (on again 2026-11-10, user's ask)
	minimapRevealIcons = true,   -- anything else (quest givers, flight masters...)
	minimapRevealMapPin = true,  -- the game's map pin (the world map's, or a route addon's)
	minimapRevealMapPinSkipSPF = true, -- ...not while Shortest Path Forever guides a journey with it
	minimapQuestGivers = true,   -- NPC nameplates with a quest cursor (QuestGlow.lua)
	minimapQuestie = true,       -- Questie's own minimap icons too: quests on offer near you (Support/QuestieMinimap.lua)
	-- (Where these and pings bring it up: the Reveal row, ns.MINIMAP_REVEAL_ROW;
	-- the Not on flight paths box, minimapHideOnTaxi, till 2026-12-01.)
	-- The header parts (row keys, comma-separated) that come up with the map when one of those or a
	-- ping brings it up; "" = just the map (hovering shows all). Default: all of them.
	-- (Just the map to start with since 2026-11-10, every profile.)
	minimapRevealParts = "",
	-- Keep open (Minimap page's Tracking dropdown): the minimap stays up the whole time this tracking
	-- is on (Tracking.lua). (Ore, herbs, treasure on since 2026-11-07 where Reveal can't find them; on
	-- WoW Forever the cursor sweep does again since 2026-11-10, NodeSweep.lua: None there.)
	-- None to start with, every profile, since 2026-11-11. (Humanoids on for a new install and a
	-- Reset from 2026-12-22; a player from before keeps it off: Migrations.lua, humanoidsKeepV1.)
	minimapKeepOre = false,      -- gathering: ore, herbs, treasure...
	minimapKeepHerbs = false,
	minimapKeepTreasure = false,
	minimapKeepHumanoids = true, -- creatures (hunter, druid, warlock, paladin) and fish
	minimapKeepFish = false,
	minimapKeepBeasts = false,
	minimapKeepDemons = false,
	minimapKeepUndead = false,
	minimapKeepDragonkin = false,
	minimapKeepElementals = false,
	minimapKeepGiants = false,
	minimapKeepHidden = false,
	-- (Old: its Except in, read once to move onto its Show in row, 2026-11-13.)
	trackingOffInCities = true,  -- ...except in these places (no nodes there; dungeons have some)
	trackingOffInDungeons = true,
	trackingOffInRaids = true,
	trackingOffInPvP = true,
	stayInCombat = true,  -- stay cinematic in combat and when targeting enemies
	fadeInOnHostileCast = true, -- ...and fade in over a cast at an enemy, out of combat (the pull)
	revealOnCast = false,   -- casting or channeling brings the UI back
	revealAtNPCs = false,     -- vendor/bank/mail/trainer/trade/auction windows bring the UI back
	revealOnDrag = false,     -- bring the UI back while something's held on the cursor (dragging)
	returnDelay = 15,         -- seconds things must stay calm (no cast, window...) before CineMode returns
	stayWithWindows = true, -- stay cinematic when opening the spellbook, options and similar
	barsWithSpellbook = true, -- action bars show in CineMode while the spellbook or macros are open (Action bars tab)
	pauseCamsInWindows = true, -- an open window pauses a playing scene and holds new ones (Scenes page)
	buffPeek = true,          -- briefly show buffs/debuffs when a buff is gained or refreshed
	buffPeekAfterCombat = false, -- ...or only within the Calm Timer of a fight
	buffPeekIgnoreSelf = false,  -- ...or not for buffs you cast on yourself (or your pet does)
	buffPeekNotSkyriding = true, -- ...or not on a mount that can skyride, air or ground (retail)
	buffPeekOnlyNew = true,      -- ...showing just the new buff, the others staying faded
	buffPeekCollapse = true,     -- ...at the start of the row, not among the faded ones' gaps
	buffPeekShortFull = true,    -- ...a buff lasting less than (its full time: a heal over time)
	buffPeekShortSeconds = 30,   -- ...this many seconds stays up until it runs out
	buffEnding = false,       -- a long buff shows again as it runs out (UI/BuffEnding.lua)...
	buffEndingSeconds = 120,  -- ...with less than this many seconds left
	buffEndingLongMinutes = 10, -- ...one lasting at least this many minutes in full (61: only the ones on Always)
	buffEndingCastable = false, -- ...those only if you can cast them (not the ones on Always, nor what's on a weapon)
	buffEndingAlways = "",    -- ...these however short, by name or spell ID (Your buffs on the page, switched on)
	buffEndingNever = "",     -- ...and these never (switched off there: what buffEndingOwn has for one is kept)
	buffEndingInFights = false, -- ...in fights too (WoW Forever: UI/FightBuffs.lua)
	buffEndingOwn = {},       -- ...one on Always, by its name in small letters: { under = seconds, missing = true (a gray icon
	                          -- while you don't have it), mine = true (only if you can cast it), any = { the others that count as it }, show = the gray icon picked,
	                          -- last, icons, seen = what it learned (UI/BuffEnding.lua) }; "@main", "@off": a weapon's
	debuffPeek = true,        -- ...and when a debuff is
	debuffPeekAfterCombat = false, -- (any time: Hunter's Mark and the like matter out of fights too)
	debuffPeekUntilGone = true,    -- ...and keep them up until your debuffs are gone
	buffPeekIgnoreLong = true,     -- ...not for debuffs lasting longer than
	buffPeekLongMinutes = 30,      -- ...this many minutes (their full time, not what's left)
	buffPeekTime = 3,           -- seconds they stay up for a buff
	debuffPeekTime = 3,         -- ...and for a debuff
	-- Menus & Info's Show Advanced (StatusBars.lua): the XP bar, and the rep
	-- bar, for a moment each time it crosses this many percent. Off to start.
	xpPeek = false,
	xpPeekStep = 5,             -- percent
	xpPeekTime = 4,             -- seconds it stays up
	repPeek = false,
	repPeekStep = 5,
	repPeekTime = 4,
	-- Buffs or debuffs that never bring them up (spell IDs or names; 8326/20584:
	-- Ghost; 1953: Blink; Campfire Nearby: smoke of a nearby fire; Violet
	-- Flames; the rest ns.LUST_DEBUFFS).
	buffPeekIgnore = "2479, Plainsrunning, 8326, 20584, 57724, 57723, 80354, 95809, 264689, 390435, 1953, Campfire Nearby, Violet Flames",
	buffHoverPadX = 40,         -- how far beside the buff icons hovering reveals them (UI units)
	buffHoverPadY = 40,         -- ...and above and below
	mouseover = true,      -- hovering a faded element reveals it
	mouseoverHold = 3,     -- seconds a group stays after the mouse leaves it (a group's own: its stay, ns.HoverGroupHold)
	musicInCinematic = true,  -- turn game music on while cinematic, off after
	plateCombatEnemies = false, -- in cinematic mode, show these during fights (Enemies: enemy players)
	plateCombatEnemyMinions = false,
	plateCombatEnemyNPCs = true,
	plateCombatNeutralNPCs = true,
	plateCombatEnemyMinor = true,
	plateCombatNeutralMinor = true,
	plateCombatFriends = false,
	plateCombatFriendlyMinions = false,
	plateCombatFriendlyNPCs = false,
	plateCinematicEnemies = true, -- keep these up in cinematic mode in the open world (plateIn<place><kind> elsewhere)
	plateCinematicEnemyMinions = false,
	plateCinematicEnemyNPCs = false,
	plateCinematicNeutralNPCs = false,
	plateCinematicEnemyMinor = false,
	plateCinematicNeutralMinor = false,
	plateCinematicFriends = false,
	plateCinematicFriendlyMinions = false,
	plateCinematicFriendlyNPCs = false,
	nameKeepSelf = false,     -- keep these names up in cinematic mode in the open world (see nameIn<place><key>)
	nameKeepHostileNPCs = false,
	nameKeepNeutralNPCs = false,
	nameKeepFriendlyNPCs = false,
	nameKeepServiceNPCs = false, -- (friendly and neutral NPCs with a title: <Repair Vendor>, <Innkeeper>...)
	nameKeepCritters = false,
	nameKeepFriends = false,
	nameKeepGroupMembers = false, -- (on plates only: the game has no setting for them)
	nameKeepGroupMinions = false,
	nameKeepRecentAllies = false, -- (Recent allies, WoW Forever: on plates only, Always ticked below)
	nameKeepTRP3Players = false, -- (TRP3 players, with Total RP 3: on plates only, off by default)
	nameKeepFriendsFighting = false, -- (friendly players while they fight: on plates only, PlateFighting.lua)
	nameKeepFriendlyMinions = false,
	-- (Total RP 3 players' plate line under the name: its Full title and its guild line, with its colors. Off by
	-- default: the line is the game's guild line then. Names > Friendly, only with Total RP 3. 2026-12-16.)
	nameTRP3FullTitle = false,
	nameTRP3Guild = false,
	nameKeepEnemies = false,
	nameKeepEnemyMinions = false,
	nameKeepGuild = false,
	nameKeepAllNames = false, -- (the All names row: Always ticked, below)
	frameKeysReset = true,    -- Keybinds page, Frames tab: frames shown/hidden by their key back to their rows after a reload
	pinClick = false,         -- the pin key as a mouse click ("CTRL-BUTTON1", "BUTTON3"...): false = none (Frames.lua ns.SetPinClick)
	pinClickSlot = 2,         -- which slot of the Pin frame/group row shows that click (1 or 2)
	handleTooltips = false,   -- the Tooltips page's master switch (off: every tooltip shows as the game has it)
	-- In CineMode, hide tooltips always / in combat (old settings, gone over
	-- into the Tooltips row, tooltip:All: see OFF_GRID_ROWS).
	tooltipHideElse = false,
	tooltipHideCombatElse = true,
	tooltipStillMode = "hide", -- "hide": Hide when the mouse is still; "show": Hide until the mouse is still; "off"
	tooltipHideStill = 10,    -- seconds a world or unit tooltip stays up with the mouse still (0: off)
	tooltipShowStill = 2,     -- seconds the mouse is still before a world or unit tooltip shows (0: off)
	tooltipCursorMode = "corner", -- tooltips the game puts in the bottom-right corner: "corner", "cursor" or "combat" (cursor in fights; with the page on)
	tooltipFadeTime = 0.2,    -- seconds tooltips take to fade in, and out when the mouse is still too long (0: no fading; only with the page switched on)
	tooltipFullAfter = 2,     -- seconds hovering before the parts grid's After column takes over (0: never)
	tooltipNoWaitQuest = true, -- quest objective mobs' tooltips skip that wait: the After column's look at once (the slider's No wait for list)
	tooltipNeverShow = "Fishing Bobber", -- comma-separated tooltip names (first line) CineMode always hides; each matches its translation too (Effects.lua)
	musicFadeTime = 3,        -- seconds for music to fade in or out
	musicFatigue = 0,         -- minutes: don't start music again within this long of the last start
	-- Which cameras can start music as they start (when music fatigue allows).
	musicCamFlight = true,
	musicCamWalk = false,     -- RP walk
	musicCamRun = false,      -- auto-run
	musicPauseWhenMoving = false, -- music fades out once you leave the camera modes and move on
	musicOffInCombat = false, -- fade game music out while in combat
	musicOffInCities = false, -- ...and in these places
	musicOffInDungeons = false,
	musicOffInRaids = false,
	musicOffInPvP = false,
	chatPeek = true,          -- briefly show a chat window when a message arrives
	chatPeekChannels = false, -- old "include public channels"; now the default for channels not yet set
	chatPeekTime = 8,         -- seconds the chat window stays up
	chatPeekLinesOnly = true, -- a peek shows copies of just the lines that peeked, not the window (Chat.lua)
	chatUntilWhisperRead = true, -- keep chat up while a whisper tab is flashing (until it's clicked)
	stopwatchKeepRunning = true,   -- a faded stopwatch stays up while it counts (GameTimers.lua)
	stopwatchReveal = true,   -- /stopwatch (or opening it any way) brings the stopwatch up for a few seconds, faded or not (QoL/GameTimers.lua)
	chatHideTabHint = false, -- chat tabs' tooltips drop their green "<Right click for Tab Settings>" line (Chat.lua)
	plateHideTipHint = true, -- hidden: nameplates' tooltips (locked friendly plates in dungeons) drop "<Right click for Frame Settings>" (Chat.lua)
	chatShowWhileTyping = false, -- typing brings up the chat windows, not just the input box
	chatHideOwn = false, -- your own messages (emotes, say, party...) don't show chat (off to start since 2026-11-30; setups from before keep it on: Migrations.lua's hideOwnOnV1)
	chatOwnNoBubble = true, -- ...except lines you type that have no bubble (whispers, guild...)
	-- (No switch since 2026-12-26: whoever had it off keeps it off, UI/Chat.lua's PeekUnlessBubble.)
	chatHideBubbled = true, -- say/yell you can see as a bubble on screen doesn't show chat
	-- (Unread since 2026-12-26, speech from behind you gone, kept for the profiles that carry them: from here
	-- to speechBehindTailPos.)
	chatSpeechBehind = false, -- ...and one with no bubble on screen shows low on the screen instead
	chatSpeechEmotes = true, -- ...emotes (no bubble ever) show there too, in a bubble with no tail
	speechBehindName = true, -- ...with who said it ("Name says: ")
	speechBehindClassColor = true, -- ...players' names in their class colour
	speechBehindWidth = 480, -- ...wrapping past this wide
	speechBehindAlign = "CENTER", -- ...lined up "LEFT", "CENTER", "RIGHT", or by where it's moved to
	speechBehindRise = true, -- ...rising up from below the screen (Chat bubbles page)
	speechBehindSink = true, -- ...sinking a little as each line comes in (Chat bubbles page)
	speechBehindScale = 1, -- ...its size next to a bubble overhead (smaller: further away)
	speechBehindAlpha = 1, -- ...its opacity (fainter: muffled)
	speechBehindTailTop = true, -- ...its bubble's tail on top, pointing up
	speechBehindTailFlip = true, -- ...mirrored, curling the other way
	speechBehindTailPos = 0.8, -- ...along the bubble: 0 its left end, 0.5 the middle, 1 its right end
	-- (Where those lines showed, Emote Vision's card still over it: speechBehindX/Y, the Move box's middle and
	-- bottom as a share of the screen's width and height (0-1), so it keeps
	-- its place at any resolution or UI scale; none: beside the chat window.)
	chatPeekBackground = true, -- a message shows the chat window's background with it
	chatPeekTabs = false, -- ...its tabs
	chatPeekButtons = false, -- ...the buttons beside it
	chatAttackAlert = true, -- LocalDefense "... is under attack!" also shows as a title
	updateNotice = true, -- after an update, a line in chat at login with a What's new link (WhatsNew.lua)
	dropTargetOnFlights = true, -- ignore your target from takeoff (its frames fade) until you pick another
	taxiInstant = true,       -- go cinematic as soon as a flight starts (no fade delay)
	taxiFlyBy = true,         -- random fly-bys in the middle of flights
	taxiFlyByEvery = 60,      -- ...about one per this many seconds of...
	taxiFlyByFrom = 25,       -- ...the stretch between these % of the way
	taxiFlyByTo = 75,
	taxiLandZoom = true,      -- put the zoom back to your takeoff distance on landing
	flyByLook = false,        -- /look as each fly-by starts (off for now: under suspicion for a snap)
	flyByAngle = 160,         -- fly-by: degrees round from behind you
	flyByTurnTime = 8,        -- ...seconds to turn round
	flyByHold = 5,            -- ...seconds looking back
	flyByBackTime = 6,        -- ...seconds to turn back
	taxiOrbit = true,         -- slowly rotate the camera while on a flight path
	taxiSettle = true,        -- swing the camera behind the character before landing
	taxiSettleLead = 5,       -- seconds before the expected landing the camera is locked behind you
	zoneFadeTime = 3,         -- seconds a zone tint fades out (and the next fades in) at a border
	zoneGapTime = 1.5,        -- seconds untinted between zone tints on the ground
	zoneGapFlying = 6,        -- ...and in the air
	idleOrbit = true,         -- also rotate it after standing still for a while
	idleOrbitDelay = 120,     -- seconds of standing still before it starts
	-- Cozy camera: swings round to face you and sways in front, when an event
	-- picks it (Cameras page: ns.EVENTS in Camera.lua has their defaults).
	cozyOrbit = true,         -- sway in front of you
	cozyZoom = true,          -- with a close, gentle zoom
	cozyBuffs = "Welcoming Campfire", -- the campfire event's buffs: names or spell IDs, comma-separated
	cozyChairWords = "chair, bench, stool, seat, throne, pew", -- the chair event: words in a seat's name
	-- (The campfire card, Emote Vision's: hovering a campfire near the middle of the screen. Campfire.lua.)
	campfireReach = 0.1,      -- (since 2026-11-16) how near the middle the cursor must be: this share of the screen's height
	campfireReachGrow = true, -- (since 2026-11-16) ...that reach widens the longer the cursor stays on the fire (up to campfireReach + 0.3)
	campfireNames = "campfire", -- ...what counts as one: words in its name, comma-separated (your game language's by default)
	hunterRightClickShot = true, -- hunters on Classic Era: right-click on an enemy starts Auto Shot, in combat too (Hunter.lua)
	druidProwlWhen = "up",    -- druids: one key, Cat Form on key down, Prowl on key up (handleDruid, Druid.lua): Prowl when you let go of the key ("up"), or on your next press of it ("next")
	druidProwlBar = "",       -- ...an action bar whose slot's keys it borrows on druids ("": none; ACTIONBUTTON, MULTIACTIONBAR1BUTTON...)
	druidProwlButton = 1,     -- ...that slot's number on the bar (1-12)
	hunterAmmoSort = true,    -- hunters: after Clean Up Bags, the smallest ammo stack goes first, to be shot first (HunterAmmo.lua)
	hunterQuiverFill = true,  -- hunters: a Fill button on arrows and bullets at vendors fills the quiver (HunterAmmo.lua)
	-- (Settings > Quality of Life's helpers: each off till it's turned on, since 2026-12-28. Their page had a switch over
	-- them all till then, off, with most of them on under it: Migrations.lua's ns.QolPageForImport.)
	dragEquipCharacter = false, -- dragging something you can wear out of the bags opens the character window (DragEquip.lua)
	talentCalc = false,        -- Forever: a Talent calculator button on the talents window (TalentCalc.lua)
	ahDressUp = false,         -- Forever: Ctrl+Click on an auction dresses you in a small dressing room beside the AH, which stays open (AhDressUp.lua)
	talentCalcTalented = false, -- ...counting the Legacy Tree's Talented (points from level 5) for the level a build needs
	editModeLayout = "",       -- the profile's Edit Mode layout, switched to when it's picked ("": the player's own; Layouts.lua)
	cooldownManagerOn = false, -- the profile turns the game's Cooldown Manager on if it's off (the CDM part; Profiles.lua)
	prdOn = false,             -- ...and the personal resource display (the Personal Resource Centered layout)
	prdOnFights = false,       -- ...the same for fights that show it (Cinema's frames)
	centerPanels = false,     -- windows the game opens on the left move off it, clear of your character (CenterPanels.lua)
	centerPanelsMiddle = false, -- ...dead center instead (CenterPanels.lua)
	dragPanels = false,        -- ...and drag them to move them; they open where last dropped (panelSpots, CenterPanels.lua)
	chatCopyButton = false,    -- an icon on each chat window opens its lines to copy (ChatCopy.lua)
	chatCopyColours = true,    -- ...its lines in their chat colours (the Colours tick in that window)
	chatHistory = false,       -- chat windows keep their lines across a reload or logout (ChatCopy.lua)
	chatHistoryTime = false,   -- ...each brought-back line starts with the time it was said
	chatKeepTab = false,       -- the docked chat tab you had picked is picked again after a login or /reload (ChatCopy.lua)
	xpLeft = false,            -- the XP bar's text and tooltip say how much XP is left to the next level (XpLeft.lua)
	loginZoom = false,         -- after a login or /reload, zoom to loginZoomDistance (Camera.lua)
	loginZoomDistance = 15,    -- ...yards
	reloadKeepWindows = false, -- after a reload, the windows that were open open again (Reload.lua)
	addonListAll = false,      -- the game's AddOns list opens on All, not just this character (AddonListAll.lua)
	rollWindow = true,         -- a window of the group's loot rolls, instead of reading them in chat (RollWindow.lua)
	rollFade = true,           -- ...stays away while another addon has the rolls (RollWindow.lua's Competitor)
	-- ...rules per group (Party: a party or dungeon; Raid) and item quality, the Roll Vision
	-- page's tabbed grids: roll<Rule><Group><Quality> (Uncommon covers below it, Legendary above it)
	rollShowPartyUncommon = "off",     -- ...a panel for its items: "off", "winner" (once won) or "all" (every pick)
	rollShowPartyRare = "all",
	rollShowPartyEpic = "all",
	rollShowPartyLegendary = "all",
	rollShowRaidUncommon = "off",
	rollShowRaidRare = "all",
	rollShowRaidEpic = "all",
	rollShowRaidLegendary = "all",
	rollUsablePartyUncommon = true,    -- ...only items you can use (no red line on their tooltip)
	rollUsablePartyRare = true,
	rollUsablePartyEpic = false,
	rollUsablePartyLegendary = false,
	rollUsableRaidUncommon = true,
	rollUsableRaidRare = true,
	rollUsableRaidEpic = false,
	rollUsableRaidLegendary = false,
	rollBestPartyUncommon = true,      -- ...only players on the best pick made (need over greed); the rest counted
	rollBestPartyRare = true,
	rollBestPartyEpic = false,
	rollBestPartyLegendary = false,
	rollBestRaidUncommon = true,
	rollBestRaidRare = true,
	rollBestRaidEpic = false,
	rollBestRaidLegendary = false,
	rollMaxPartyUncommon = 5,          -- ...the top this many players' rolls per item (party 5: everyone)
	rollMaxPartyRare = 5,
	rollMaxPartyEpic = 5,
	rollMaxPartyLegendary = 5,
	rollMaxRaidUncommon = 3,
	rollMaxRaidRare = 3,
	rollMaxRaidEpic = 3,
	rollMaxRaidLegendary = 3,
	rollShowSelf = true,       -- ...your own roll always listed, whatever's cut
	rollAlwaysNeed = true,     -- ...every pick on an item you roll Need on, whatever its grid says
	rollMaxPanels = 4,         -- ...this many items at once, newest first (4 a column)
	rollPlace = "down",        --...under the game's roll frames ("down"), beside them ("right", "left"), or
	                           -- its own window, dragged apart ("separate"; rollSpot: where dropped).
	                           -- "down" again since 2026-12-21, with the Classic card ("right" before: saved kept)
	rollFooterParty = false,   -- ...the lines under a panel's players ("and N more", passes, "Click to..."),
	rollFooterRaid = true,     -- in a party or dungeon, in a raid (once one rollFooter)
	cozyInputPause = 2,       -- seconds after you move the camera before it carries on
	cozyZoomClose = 8,        -- yards: the distance it zooms in to (if you're further out); far side of a fire
	cozyTentClose = 5,       -- ...closer with a Camp Tent seen nearby (Campfire.lua), and no drifting further out
	cozyLevel = 15,           -- degrees it brings the camera down toward the ground as it swings round
	idleZoom = true,          -- slowly zoom out after standing still for idleOrbitDelay
	taxiZoom = true,          -- the same slow zoom during flights
	idleZoomDistance = 6,     -- yards: first pull-back, and furthest out a random zoom goes
	idleZoomIn = 2,           -- yards: furthest in (closer than the player's zoom) a random zoom goes
	idleZoomTime = 20,        -- seconds each zoom takes
	idleZoomPause = 10,       -- seconds between random zooms
	idleZoomRandom = true,    -- keep zooming in and out at random after the first pull-back
	idleZoomEase = 0.5,       -- fraction of each zoom spent speeding up (and again slowing down)
	idleZoomPastMax = true,   -- raise the max zoom distance (to 2.6) during the pull-back
	idleOpeningDrift = 5,     -- random/behind modes: seconds of slow drift before the first move
	taxiInputPause = 15,      -- seconds the flight camera waits after the player moves the camera
	idleInputPause = 15,      -- ...and the AFK camera
	-- Quest cam (eventQuestCamera on the Cameras page): talking to a quest giver, zoom in and swing behind you
	questCamDelay = 3,        -- ...seconds the window is open before it starts (picked up and gone sooner: no camera)
	questCamGossipDelay = 3,  -- ...the same for an NPC with only "(Quest)" options (eventQuestGossipCamera)
	questCamDistance = 4,     -- ...yards it zooms in to (if you're further out)
	questCamTime = 3,         -- ...seconds the swing behind you takes
	questCamZoomSpeed = 0.5,  -- ...yards a second the zoom in goes
	questCamZoomOutSpeed = 0.5, -- ...yards a second the zoom back out goes, leaving (walking off: quicker; 0: stays in)
	questCamZoomMaxTime = 8,  -- ...seconds the zoom in or back out takes at most (from far out: quicker than its speed)
	questCamAngle = 30,       -- ...degrees the camera comes round to one side of behind you (0: straight behind)
	questCamSide = "click",   -- ...the side of the screen you clicked them on (else at random), or "random", "left" or "right"
	questCamTurnTime = 4,     -- ...seconds that turn takes (once the zoom's done)
	questCamDrift = 4,        -- ...degrees it then drifts slowly to and fro, side to side (0: holds still)
	questCamLower = 0,        -- ...degrees the camera comes down, toward eye level (0: keep your angle)
	questCamAllGossip = false, -- ...for every NPC you talk to, not just quest givers
	questCamNotMounted = true, -- ...but not while you're mounted
	questCamNotDaily = true, --...nor when all the quest giver has is dailies or weeklies
	-- Shoulder Cam (ShoulderCam.lua): the camera sits over your right shoulder (a Blizzard experimental setting)
	shoulderCam = false,
	shoulderCamSpot = 0.2,     -- ...how far off the middle you sit (share of the way to the edge), held as you zoom
	shoulderCamSpotFar = false, -- ...the spot zoomed out (eased to from 5 yards away; never past the offset's cap); false: Horizontal offset's
	shoulderCamSpotFarAt = 15, -- ...yards away where you sit at shoulderCamSpotFar
	-- (2026-12-09, a player's wish) ...how much lower you sit (0 off; 1: the game's tilt, test_cameraDynamicPitch, at pad 0.2).
	-- (25% since 2026-12-10, the user: a new install's and a Reset's; a player from before keeps 0, Migrations.lua.)
	shoulderCamHeight = 0.25,
	shoulderCamSide = "right", -- ..."right" or "left" (the swap key flips it)
	shoulderCamSwapTime = 1.5, --...seconds the camera takes to cross to the other shoulder (0: the game's own quick ease)
	shoulderCamSelfTime = 1,   -- ...seconds back over your shoulder after targeting yourself (the game centers you then)
	shoulderCamFakeSelf = false, -- ...selecting yourself clears your target instead, so it stays over your shoulder
	shoulderCamPauseTime = 1.5, -- (1.5 since 2026-11-16, user) ...seconds out and back in going indoors, mounting, Show in and the gamepad UI
	shoulderCamBackAfter = 2,  -- ...seconds its Show in row's on again before it comes back in (2026-11-17)
	-- Head sway (its own Shoulder Cam tab, 2026-12-11): the game's head
	-- movement settings, written as Cinematic loads (they do nothing written
	-- later: rule forever.camera.head-movement-at-load).
	-- Its tab's own switch is its on/off, off to start (the user, 2026-12-11:
	-- the tab's box removed; a tab's switch is on to start unless set here).
	["tabOn:Shoulder Cam/page:headsway"] = false,
	-- Wheel Zoom (its own Shoulder Cam tab, 2026-12-17, a player's wish:
	-- Tools/wheel-zoom-plan.md): the mouse wheel's zoom, how far a notch goes
	-- and how long it glides there. Its tab's switch is its on/off, off to start.
	["tabOn:Shoulder Cam/page:wheelzoom"] = false,
	-- Turning and Mouse Look: off to start too since 2026-12-25 (the user), for new installs and Resets; a player from
	-- before keeps theirs (Migrations.lua's ns.ControlsStartForImport).
	["tabOn:Shoulder Cam/page:turning"] = false,
	["tabOn:Shoulder Cam/page:mouselook"] = false,
	wheelZoomStep = 1,        -- yards a notch (the game's 1)
	wheelZoomGlide = 0.15,    -- seconds a notch glides (0: the game's own)
	wheelZoomFast = true,     -- a notch while one is still far from done goes further
	wheelZoomFastStep = 2,    -- ...this many yards more
	wheelZoomRate = 1,        -- Camera speed: cameraDistanceRateMult around your scroll (1: the game's, nothing written)
	-- Action (the tab's second card, 2026-12-21, the user: so a scroll can't go all
	-- the way by accident): a scroll goes to the next stop, the next one waits.
	wheelZoomAction = false,  -- the card picked (false: Smooth, the settings above)
	wheelZoomPause = 1,       -- seconds before the same way moves on again
	wheelZoomActionSpeed = 4, -- Camera speed there: the move takes 0.6 / this seconds
	wheelZoomBehind = 5,      -- the middle stops' distances, yards
	wheelZoomMedium = 10,
	wheelZoomFar = 15,
	wheelZoomSkipFirst = false, -- a stop turned off (first person, ..., the farthest)
	wheelZoomSkipBehind = false,
	wheelZoomSkipMedium = false,
	wheelZoomSkipFar = false,
	wheelZoomSkipMax = false,
	headSwayStrength = 2,     -- test_cameraHeadMovementStrength
	headSwayMoving = 1,       -- ...MovingStrength
	headSwayStanding = 0.3,   -- ...StandingStrength (the game's)
	headSwayRange = 20,       -- ...RangeScale (yards; the game's 5 weakens it zoomed out)
	headSwayDeadZone = 0,     -- ...DeadZone
	headSwayMovingDamp = 10,  -- ...MovingDampRate (the game's)
	headSwayStandingDamp = 10, -- ...StandingDampRate (the game's)
	headSwayFirstDamp = 20,   -- ...FirstPersonDampRate (the game's)
	-- ...and while one of our cameras that frame you runs, unless allowed (the Cameras tab)
	shoulderCamAllowVista = false, shoulderCamAllowFish = false, shoulderCamAllowCozy = false,
	shoulderCamAllowAFK = false, shoulderCamAllowTele = false, shoulderCamAllowFlight = false,
	shoulderCamAllowDeath = false, shoulderCamAllowYours = false,
	-- (Walk, run, quest and chat: always kept till 2026-11-15, a tick each since; walk and run on.)
	shoulderCamAllowWalk = true, shoulderCamAllowRun = true, shoulderCamAllowQuest = false,
	shoulderCamAllowChat = false,
	-- ...and the seconds it takes to go back behind you as each starts, and back as it ends (false: 0.9)
	shoulderCamTimeVista = 10, shoulderCamTimeFish = 10, shoulderCamTimeCozy = 5,
	shoulderCamTimeAFK = 10, shoulderCamTimeTele = 5, shoulderCamTimeFlight = 5,
	shoulderCamTimeDeath = 5, shoulderCamTimeYours = 5,
	shoulderCamTimeWalk = 5, shoulderCamTimeRun = 5, shoulderCamTimeQuest = 2, shoulderCamTimeChat = 2,
	shoulderCamFrames = true, -- ...the Follow HUD: the frames picked below slide over with you (off in v2.1.56 only)
	shoulderCamFollowCast = true,       -- ...the cast bar
	shoulderCamFollowPRD = true,        -- ...the Personal Resource Display (ours too)
	shoulderCamFollowEssential = true,  -- ...the Cooldown Manager's essential row
	shoulderCamFollowUtility = true,    -- ...its utility row
	shoulderCamFollowBuffIcons = true,  -- ...its tracked buffs: icons
	shoulderCamFollowBuffBars = true,   -- ...and bars
	shoulderCamFollowSwing = true,      -- ...the swing timers
	shoulderCamFollowRangeHint = true,  -- ...Range Hint's mark (Visions/RangeHint.lua)
	shoulderCamFollowSpellAlerts = true, -- ...the game's proc alerts round the middle (SpellActivationOverlayFrame)
	shoulderCamFollowLossOfControl = true, -- ...the game's loss of control alert (LossOfControlFrame)
	shoulderCamFollowCombatText = true, -- ...the game's floating combat text about you (each message as it's placed)
	shoulderCamFollowSelfText = true, -- ...and on WoW Forever, where the game's can't be moved: a copy of it (SelfTextStyle.lua)
	shoulderCamFollowCraftVision = true, -- ...Craft Vision's hands and rings round you (Visions/CraftVision.lua)
	shoulderCamFramesStrength = 1, -- ...how far (1 = the worked-out place)
	shoulderCamFramesHeight = 0, -- ...and lifted this many UI units (all of them), over your shoulder only
	shoulderCamFramesAcross = 0, -- ...and moved this many UI units across (all of them; + right on the right shoulder, mirrored on the left)
	shoulderCamFramesFloor = 0, -- ...going down with Vertical offset no lower than this many UI units over the action bars' top
	shoulderCamFollowCastHeight = 0,        -- ...each one's own lift on top (UI units, + up)
	shoulderCamFollowPRDHeight = 0,
	shoulderCamFollowEssentialHeight = 0,
	shoulderCamFollowUtilityHeight = 0,
	shoulderCamFollowBuffIconsHeight = 0,
	shoulderCamFollowBuffBarsHeight = 0,
	shoulderCamFollowSwingHeight = 0,
	shoulderCamFollowRangeHintHeight = 0,
	shoulderCamFollowSpellAlertsHeight = 0,
	shoulderCamFollowLossOfControlHeight = 0,
	shoulderCamFollowCombatTextHeight = 0,
	shoulderCamFollowSelfTextHeight = 0,
	shoulderCamFollowCraftVisionHeight = 0,
	shoulderCamFollowCastAcross = 0,        -- ...and each one's own Left/right (UI units, + right on the right shoulder, mirrored on the left)
	shoulderCamFollowPRDAcross = 0,
	shoulderCamFollowEssentialAcross = 0,
	shoulderCamFollowUtilityAcross = 0,
	shoulderCamFollowBuffIconsAcross = 0,
	shoulderCamFollowBuffBarsAcross = 0,
	shoulderCamFollowSwingAcross = 0,
	shoulderCamFollowRangeHintAcross = 0,
	shoulderCamFollowSpellAlertsAcross = 0,
	shoulderCamFollowLossOfControlAcross = 0,
	shoulderCamFollowCombatTextAcross = 0,
	shoulderCamFollowSelfTextAcross = 0,
	shoulderCamFollowCraftVisionAcross = 0,
	shoulderCamTalkTurn = true, -- (on since 2026-12-25, user: the Turning tab is off to start instead) ...the camera turns slowly to whoever you talk to (the game's interact focus, eased in)
	shoulderCamTalkTurnAlways = false, -- (since 2026-11-16) ...everywhere: its Show in row's Always (off: the row's ticks or rule, "not indoors and nocombat" to start with)
	shoulderCamTalkTime = 3, -- (3 since 2026-11-16, user) ...seconds the turn to your target takes
	shoulderCamTargetBack = 3, -- (since 2026-11-16, 3: user; shoulderCamTalkTime did both before) ...seconds its glide back takes
	shoulderCamTalkIn = 3, -- (3 since 2026-11-16, user) ...seconds the turn to who you talk to takes
	shoulderCamTalkOut = 3, -- (3 since 2026-11-16, user) ...seconds its glide back takes as the window closes
	shoulderCamEscTarget = true, -- ...Escape in a talk window clears your target too, in the same press as it closes it
	shoulderCamMultiQuestFix = true, -- (on since 2026-11-15, MultiQuestFix.lua) the game's Accept waits for the Shoulder Cam's glide back (dev copy: a two-quest test too)
	shoulderCamTargetTurn = true, -- (on since 2026-12-25, user: as shoulderCamTalkTurn) ...the camera turns slowly toward an enemy you target (the game's enemy focus, eased in)
	shoulderCamSoftGlide = true, -- (since 2026-11-16, user: an option, on) ...Turn to enemy holds the game's soft enemy target on while turned, so clearing the target glides back (off: it snaps, soft targeting untouched)
	shoulderCamTargetTurnAlways = false, -- (off since 2026-11-15: the rule "not combat" instead) ...everywhere, in fights too: its Show in row's Always (off: the row's Combat and Location ticks or rule)
	shoulderCamTargetFollow = false, -- ...and the cast bar and PRD slide along with that turn (guessed from where you clicked; experimental; off till the PRD-too-far-left bug is found)
	shoulderCamAlways = false, -- ...everywhere: its Show in row's Always (the rest: the row's ticks and rule; its rule to start with: not indoors)
	indoorLimits = true,      -- indoors, keep the camera modes from pushing into walls:
	indoorZoomOut = 1,        -- ...zoom out at most this many yards past your own distance
	indoorSwing = 10,         -- ...swing at most this far either side of behind
	indoorNoSweep = false,    -- ...and optionally no standing-still rotation at all
	taxiOrbitSpeed = 6,       -- peak degrees per second during a sweep
	taxiOrbitMode = "back",  -- "sweep", "random" or "back" (random angles behind the character)
	taxiOrbitStep = 60,       -- degrees per sweep (sweep mode)
	taxiOrbitMinChange = 45,  -- random mode: new angle is at least this far from the current one
	taxiOrbitPitchUp = 10,    -- random modes: tilt up to this many degrees up...
	taxiOrbitPitchDown = 20,  -- ...and down
	taxiOrbitBackArc = 70,    -- behind mode: swing up to this many degrees either side of behind
	taxiOrbitMoveTime = 10,    -- random modes: seconds per move, however far it goes
	taxiOrbitEase = 0.5,      -- fraction of each move spent speeding up (and again slowing down)
	taxiOrbitDrift = true,   -- keep the camera creeping during pauses instead of stopping
	taxiOrbitDriftSpeed = 3, -- degrees per second while drifting
	taxiOrbitPause = 15,       -- seconds to hold between sweeps
	taxiOrbitRight = false,   -- rotate clockwise instead
}

-- Camera rotation settings come in two profiles: taxiOrbit* for flights and
-- idleOrbit* for standing still. The idle defaults copy the flight ones.
local ORBIT_PROFILE_KEYS = {
	"Mode", "Right", "Step", "Speed", "MinChange", "PitchUp", "PitchDown", "BackArc", "MoveTime",
	"Ease", "Pause", "Drift", "DriftSpeed",
}
for _, key in ipairs(ORBIT_PROFILE_KEYS) do
	DEFAULTS["idleOrbit" .. key] = DEFAULTS["taxiOrbit" .. key]
end
-- The standing-still camera's own defaults where they differ from the flight ones.
DEFAULTS.idleOrbitMode = "sweep"

DEFAULTS.idleOrbitBackArc = 45
DEFAULTS.idleOrbitDrift = true
DEFAULTS.idleOrbitDriftSpeed = 1
DEFAULTS.idleOrbitMoveTime = 10
DEFAULTS.idleOrbitPause = 20
DEFAULTS.idleOrbitPitchDown = 10
DEFAULTS.idleOrbitPitchUp = 10
DEFAULTS.idleOrbitStep = 40
DEFAULTS.idleOrbitRandomDir = true -- pick clockwise or not afresh each time it starts
DEFAULTS.debugCameraMode = false   -- print each camera mode change to chat
DEFAULTS.debugFlyBy = false        -- print each fly-by's plan, start and end (/cine debug flybys)
DEFAULTS.logDetail = false         -- also log game setting saves and restores, and music (/cine debug record)
-- RP walking (moving in walk mode): its own page. The rotation is always
-- "behind only" (walkOrbit* minus the mode), plus its own gentle zoom.
DEFAULTS.walkOrbit = true          -- sway the camera behind you while walking
DEFAULTS.walkZoom = true           -- and drift the zoom gently in and out
DEFAULTS.walkInstant = true        -- go cinematic as soon as you walk
DEFAULTS.walkInputPause = 2        -- seconds: picks up again quickly after you move the camera
-- Cozy camera swing (around the front) and zoom (stays close).
for key, value in pairs({
	Mode = "back", Right = false, Step = 30, Speed = 4, MinChange = 5,
	PitchUp = 4, PitchDown = 3, BackArc = 45, MoveTime = 20, Ease = 0.5,
	Pause = 5, Drift = true, DriftSpeed = 0.5,
}) do
	DEFAULTS["cozyOrbit" .. key] = value
end
-- (Around the close-up distance: a little in, a little out.)
for key, value in pairs({
	Distance = 0.5, In = 1.5, Time = 12, Pause = 6, Random = true, Ease = 0.5, PastMax = false,
}) do
	DEFAULTS["cozyZoom" .. key] = value
end
-- Vista camera (/stare, by default). Lines up behind you and sways there like
-- the RP walk camera, only gentler: slower moves, longer pauses and a softer drift.
DEFAULTS.vistaOrbit = true         -- sway the camera behind you
DEFAULTS.vistaZoom = true          -- and drift the zoom gently in and out
DEFAULTS.vistaInputPause = 2       -- seconds after you move the camera before it carries on
DEFAULTS.vistaLevel = 5            -- degrees it brings the camera down toward the ground
for key, value in pairs({
	Mode = "back", Right = false, Step = 30, Speed = 4, MinChange = 10,
	PitchUp = 5, PitchDown = 3, BackArc = 30, MoveTime = 14, Ease = 0.5,
	Pause = 8, Drift = true, DriftSpeed = 0.5,
}) do
	DEFAULTS["vistaOrbit" .. key] = value
end
for key, value in pairs({
	Distance = 4, In = 2, Time = 16, Pause = 8, Random = true, Ease = 0.5, PastMax = true,
}) do
	DEFAULTS["vistaZoom" .. key] = value
end
-- Fish camera (casting Fishing, by default): the vista camera's settings, with
-- a narrower, calmer sway either side of behind you (so the bobber stays in view).
DEFAULTS.fishOrbit = true
DEFAULTS.fishZoom = true
DEFAULTS.fishInputPause = DEFAULTS.vistaInputPause
DEFAULTS.fishLevel = DEFAULTS.vistaLevel
DEFAULTS.fishRightClickCast = true  -- right-click casts Fishing (first cast and recasts), only with a pole equipped
DEFAULTS.fishRightClickReel = true -- right-click, the Fishing action bar key and the gamepad cast button reel in while the bobber is out
DEFAULTS.fishRecastDelay = 0.3    --...seconds after a cast ends before it does
DEFAULTS.fishQuickRecast = 0       -- this many seconds after a cast, the same click or key casts again rather than reeling in (0: off)
DEFAULTS.fishLure = false          -- where a fish got away, the next casting click puts a lure on first, until your skill is higher
DEFAULTS.fishMissPause = 30        -- ...seconds it stands aside after a cast misses the water
DEFAULTS.hideFishingCastBar = true -- no cast bar while it shows Fishing (other spells still show it)
DEFAULTS.fishVolume = true         -- while fishing, the game's volumes go up to these (never down)...
DEFAULTS.fishMasterVolume = 1      -- ...master volume (0 to 1)
DEFAULTS.fishSfxVolume = 1         -- ...sound effects volume (the splash of a bite)
DEFAULTS.fishVolumeBackground = true -- ...and sound plays with the game in the background
DEFAULTS.fishGamepadCast = true    -- in gamepad mode, a gamepad button casts as right-click does...
DEFAULTS.fishGamepadKey = "PAD3"   -- ...this one (the left face button: X on an Xbox pad, square on a PlayStation one)
DEFAULTS.fishInteractCast = false  -- the game's Interact key casts Fishing too (pole on, nothing near to interact with)
DEFAULTS.fishJumpCast = false      -- the Jump key casts Fishing too (pole on, standing still: no jump then)
DEFAULTS.fishMouse3Cast = false    -- the middle mouse button casts Fishing too (as right-click: not on things)
DEFAULTS.fishMouse4Cast = false    -- mouse button 4 casts Fishing too
DEFAULTS.fishMouse5Cast = false    -- mouse button 5 casts Fishing too
DEFAULTS.gamepadPressReveal = true -- a gamepad button press shows its action bars for the mouseover time
DEFAULTS.gamepadPressHold = 3       -- ...for this long after the last press (counting the fade out)
DEFAULTS.gamepadBarsFadeIn = 0.2    -- gamepad mode's action bars fade quicker than the rest of the UI
DEFAULTS.gamepadBarsFadeOut = 0.5
-- Which input's values the live portrait, personal resource display and Frames follow you settings are
-- (Profiles.lua ns.PadValuesSync): "mouse" or "pad"; the other's kept in db.padStash. Forever's gamepad UI
-- puts its own bars on screen and gets its own Edit Mode layout (not ours), so those settings get a copy there.
DEFAULTS.padValuesMode = "mouse"
-- The Edit Mode layout the gamepad UI gets (Gamepad Frames page, Settings tab; Layouts.lua): "*gamepad" the
-- game's Gamepad layout, "" none (the one on stays), else one of the player's own by name.
DEFAULTS.padEditModeLayout = "*gamepad"
DEFAULTS.showInteractPrompt = true -- the interact prompt on a plate (gamepad's X) stays as plates fade
for _, key in ipairs({ "Mode", "Right", "Step", "Speed", "MinChange", "PitchUp", "PitchDown", "BackArc",
	"MoveTime", "Ease", "Pause", "Drift", "DriftSpeed" }) do
	DEFAULTS["fishOrbit" .. key] = DEFAULTS["vistaOrbit" .. key]
end
DEFAULTS.fishOrbitBackArc = 12     -- (vista: 30)
DEFAULTS.fishOrbitPitchUp = 3      -- (vista: 5)
DEFAULTS.fishOrbitPitchDown = 2    -- (vista: 3)
DEFAULTS.fishOrbitMinChange = 4    -- (vista: 10)
DEFAULTS.fishOrbitDriftSpeed = 0.3 -- (vista: 0.5)
for _, key in ipairs({ "Distance", "In", "Time", "Pause", "Random", "Ease", "PastMax" }) do
	DEFAULTS["fishZoom" .. key] = DEFAULTS["vistaZoom" .. key]
end
DEFAULTS.fishZoomDistance = 2      -- (vista: 4)
-- Tele camera (casting your Hearthstone or a teleport): the cozy camera's
-- swing round to face you, only quicker, then a spin round you that speeds up
-- until you go, zooming in over the cast. (Its sway settings are the cozy camera's.)
DEFAULTS.teleArriveEarly = 3       -- seconds before the cast ends that the swing gets round in front
DEFAULTS.teleSpinAccel = 14        -- degrees per second it speeds up by, each second, once round
DEFAULTS.teleSpinMax = 120         -- degrees per second, at most
DEFAULTS.teleLevel = 15            -- degrees it brings the camera down as it swings round
DEFAULTS.teleZoom = true           -- zoom in over the cast
DEFAULTS.teleZoomClose = 4         -- yards it zooms in to (if you're further out)
DEFAULTS.teleReturn = true         -- cancelled: turn back to where the camera was
DEFAULTS.teleZoomBackTime = 0.5    -- seconds to zoom back out to your distance on a cancel
-- (Its zoom is one move in over the cast, then a hold: no random zooms.)
for key, value in pairs({
	Distance = 0, In = 0, Time = 1, Pause = 1, PauseVary = 0, Random = false, Ease = 0.5, PastMax = false,
}) do
	DEFAULTS["teleZoom" .. key] = value
end
-- Death camera: a slow, steady turn round your body while you're dead.
DEFAULTS.deathOrbit = true         -- turn the camera slowly while dead (until you release)
DEFAULTS.deathOrbitDelay = 0       -- seconds after dying before it starts (0: the rise
                                   -- goes with your fall, which hides the snap the game
                                   -- gives a tilt starting on a dead character)
DEFAULTS.deathOrbitSpeed = 5       -- degrees per second
DEFAULTS.deathOrbitRight = false   -- turn clockwise instead
DEFAULTS.deathOrbitRandomDir = false -- pick clockwise or not afresh each death
DEFAULTS.deathLevel = 30           -- degrees it raises the camera to look down on you
-- Mouse Turn cap (dev copy: MouseTurn.lua): right-click turning no faster than a set speed.
DEFAULTS.mouseTurnCap = false      -- cap the turn speed while right-click turning
DEFAULTS.mouseTurnCapSpeed = 180   -- degrees per second, the fastest you turn
DEFAULTS.mouseTurnCapEase = 0.3    -- seconds to ease back to your own speed after
DEFAULTS.mouseTurnCapPitch = true  -- slow looking up and down by the same share
DEFAULTS.mouseTurnRamp = false     -- each right-click turn starts slow and ramps up to your speed
DEFAULTS.mouseTurnRampStart = 30   -- percent of your speed a turn starts at
DEFAULTS.mouseTurnRampTime = 0.5   -- seconds to ramp up to all of it
DEFAULTS.deathSong = true          -- play a song of its own meanwhile
-- Music file IDs, comma-separated; one is picked at random each death:
-- GhostMusic03 (the ghost world's music), Gloomy02, Haunted02, Haunted01,
-- Mystery01, Undercity01, KelThuzad1A.
DEFAULTS.deathSongFiles = "53519, 53232, 53235, 53234, 53240, 53216, 53602"
-- Each camera mode's "Turn off in" grid (Cameras page): <cam>OffIn<where>,
-- for the cameras in ns.CAMERA_OFF_CAMS and the places in ns.CAMERA_OFF_WHERE
-- (capital cities; instances: dungeons, scenarios and raids; battlegrounds and
-- arenas; the open world), but not those in ns.CAMERA_OFF_NEVER (no flight from there).
-- All off.
ns.CAMERA_OFF_CAMS = {
	{ "flight", L["Flight"] }, { "idle", L["AFK"] }, { "cozy", L["Cozy"] }, { "tele", L["Tele"] },
	{ "vista", L["Vista"] }, { "fish", L["Fish"] }, { "walk", L["RP Walk"] }, { "run", L["Auto-run"] },
	{ "death", L["Death"] }, { "quest", L["Quest"] },
}
ns.OnLanguage(function() ns.TranslateFields(ns.CAMERA_OFF_CAMS, 2) end)
ns.CAMERA_OFF_WHERE = { "Cities", "Instances", "BGs", "World" }
ns.CAMERA_OFF_NEVER = { flight = { Instances = true, BGs = true } }
-- The Visual Effects page's grid: the same places, by where you are now.
ns.EFFECT_OFF_WHERE = ns.CAMERA_OFF_WHERE
ns.EFFECT_GRID = { "letterbox", "tint", "vignette", "weather" }
-- The Tooltips page's parts grid (TooltipParts.lua): each part shows on
-- first hover (tooltipShow<part>First) and after tooltipFullAfter seconds
-- (...Later). To start with, just the border at first and all after.
-- (Level: NPCs you can't attack; LevelPlayer: players you can't; LevelEnemy:
-- ones you can. Hint: the
-- "<Right click for Frame Settings>" line on unit frames' tooltips, and
-- items' green "<Right Click to Read>"-style lines. Location: the zone line
-- under a party member's class on their short tooltip. Faction: the
-- Horde/Alliance and PvP lines of your faction's units and neutral ones;
-- FactionEnemy: the other faction's.)
ns.TOOLTIP_PARTS = { "Border", "Health", "Guild", "LevelPlayer", "Level", "LevelEnemy", "Spec", "Location", "Type", "Corpse", "Faction",
	"FactionEnemy", "Rep", "Threat", "Quest", "ObjQuest", "Hint" }
for _, part in ipairs(ns.TOOLTIP_PARTS) do
	DEFAULTS["tooltipShow" .. part .. "First"] = part == "Border"
	DEFAULTS["tooltipShow" .. part .. "Later"] = true
end
for _, effect in ipairs(ns.EFFECT_GRID) do
	for _, where in ipairs(ns.EFFECT_OFF_WHERE) do
		DEFAULTS[effect .. "OffIn" .. where] = false
	end
	DEFAULTS[effect .. "OnlyInCameras"] = false
end
DEFAULTS.letterboxOffInCombat = true -- (the bars slide away for fights)
DEFAULTS.letterboxWorld = false -- the world drawn only between the bars, out of fights (Letterbox.lua)
DEFAULTS.letterboxOnDiscover = false -- the bars for a while on a place new to you (Effects.lua)
DEFAULTS.letterboxDiscoverTime = 8   -- ...this many seconds
DEFAULTS.tintOffInCombat = false
DEFAULTS.vignetteOffInCombat = false
-- The Glow's and Haze's Show in rows (2026-11-23): not Always, their own
-- rules instead (ns.RULE_DEFAULTS below): in an inn, under its roof; in the
-- camera modes.
DEFAULTS.innAlways = false
DEFAULTS.hazeAlways = false
-- The Weather page (one row per weather since 2026-12-26, the user: "how come there isnt just a rain, snow, and
-- sandstom control?"): weather<Name>On, off to start with, and its parts, each a switch and a strength of its own:
-- its color, Frost, Rain on the lens, Lightning (WeatherFX.lua), the game's own rain and snow heavier (its level 1-3)
-- and a shorter view (Graphics.lua). A part at 0 is off, whatever its switch. Before, the color, Heavier weather and
-- Shorter view were one setting for every weather: Migrations.lua's weatherRowsV1.
ns.WEATHER_PARTS = {
	Rain = { on = "weatherRainOn", lens = { switch = "weatherRainLens", strength = "weatherRainLensStrength" },
		lightning = { switch = "weatherLightning", strength = "weatherLightningStrength" } },
	Snow = { on = "weatherSnowOn", frost = { switch = "weatherFrost", strength = "weatherFrostStrength" } },
	Sandstorm = { on = "weatherSandstormOn" },
}
for name, parts in pairs(ns.WEATHER_PARTS) do
	DEFAULTS[parts.on] = false
	parts.color = { switch = "weather" .. name .. "Tint", strength = "weather" .. name .. "TintStrength" }
	parts.density = { switch = "weather" .. name .. "Heavier", strength = "weather" .. name .. "HeavierLevel" }
	parts.view = { switch = "weather" .. name .. "View", strength = "weather" .. name .. "ViewStrength" }
	for _, part in pairs({ parts.color, parts.density, parts.view }) do DEFAULTS[part.switch], DEFAULTS[part.strength] = false, 0 end
end
DEFAULTS.weatherFrost, DEFAULTS.weatherRainLens, DEFAULTS.weatherLightning = true, true, true
DEFAULTS.weatherFrostStrength, DEFAULTS.weatherRainLensStrength, DEFAULTS.weatherLightningStrength = 0, 0, 0
DEFAULTS.weatherHideInFights = false
-- A player's from before that update: these three at their full strength in light weather too, and the old fades.
DEFAULTS.weatherFrostFlat, DEFAULTS.weatherRainLensFlat, DEFAULTS.weatherLightningFlat = false, false, false
DEFAULTS.weatherOldFades = false
-- A weather's part's strength as set (0: it, or its weather, off). Three settings read, no garbage.
function ns.WeatherPart(name, id)
	local db, parts = ns.db, ns.WEATHER_PARTS[name]
	local part = parts and parts[id]
	if not (db and part and db[parts.on] and db[part.switch]) then return 0 end
	return tonumber(db[part.strength]) or 0
end
-- Its rows start from rules (RULE_DEFAULTS below: snow, rain, storm, weather).
for _, fx in ipairs({ "frost", "rainlens", "lightning", "density" }) do DEFAULTS[fx .. "Always"] = false end
-- The grid's Always column: the letterbox, vignette and weather have their own
-- switches; the tint has this one.
DEFAULTS.tintOffAlways = false
DEFAULTS.weatherOffInCombat = false
-- The same grid's Calm Timer column: <cam>CalmWait, that camera holds off
-- until the Calm Timer (calmTime) has run out after a fight. By default the
-- ones you'd walk or run off into after one (RP walking, auto-running), the
-- tele camera and the quest camera; the rest start straight away. Not the death camera: you die in a fight.
ns.CALM_WAIT_NEVER = { death = true }
-- The Cameras page's Enable Cameras switch: off, no
-- camera mode starts (ns.IsCameraOffHere).
DEFAULTS.cameraModes = true
local CALM_WAIT_DEFAULT = { walk = true, run = true, tele = true, quest = true }
for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
	if not ns.CALM_WAIT_NEVER[cam[1]] then
		DEFAULTS[cam[1] .. "CalmWait"] = CALM_WAIT_DEFAULT[cam[1]] or false
	end
	for _, where in ipairs(ns.CAMERA_OFF_WHERE) do
		if not (ns.CAMERA_OFF_NEVER[cam[1]] or {})[where] then
			DEFAULTS[cam[1] .. "OffIn" .. where] = false
		end
	end
end
-- No auto-run camera in capital cities or instances. RP walking is
-- deliberate, so its camera runs everywhere.
-- RP walk and auto-run start their cameras by themselves: "none" turns one
-- off everywhere (Cameras page), as the events' "No camera" does.
DEFAULTS.walkCamera = "walk"
DEFAULTS.runCamera = "run"
-- Skyriding Cam (SkyrideCam.lua: retail): in the air, the Skyriding
-- zoom script zooms out to skyrideCamDistance over skyrideCamZoomTime, and
-- back over skyrideCamBackTime as you land. On to start with, in every profile.
DEFAULTS.skyrideCam = true
DEFAULTS.skyrideCamAlways = true -- ...everywhere: its Show in row's Always
DEFAULTS.skyrideCamZoomOut = true -- ...take-off: zoom out at all (off: it stays at your distance)
DEFAULTS.skyrideCamZoomBack = true -- ...landing: zoom back at all (off: it stays where the flight left it)
DEFAULTS.skyrideCamDistance = 20 -- ...take-off: yards out (your cruise distance: surges go out from it, come back to it)
DEFAULTS.skyrideCamZoomTime = 4 -- ...take-off: seconds zooming out
DEFAULTS.skyrideCamBackTime = 3 -- ...seconds coming back in after landing
DEFAULTS.skyrideCamStart = 0.5 -- ...seconds in the air before it starts (not for a hop)
DEFAULTS.skyrideCamLand = 0.5 -- ...seconds on the ground before it starts coming back (not for a touch between flaps)
DEFAULTS.skyrideCine = false -- ...CineMode while skyriding
-- ...its moments, each as you cast it (SkyrideCam.lua): on, how much, how long.
DEFAULTS.skyrideSurge, DEFAULTS.skyrideSurgeYards, DEFAULTS.skyrideSurgeTime = true, 6, 1 -- Surge Forward: zoom out by...
DEFAULTS.skyrideSurgeHold, DEFAULTS.skyrideSurgeBack = 1, 2.5 -- ...held, then back to cruise over
DEFAULTS.skyrideAscent, DEFAULTS.skyrideAscentDeg = true, 35 -- Skyward Ascent: tilt up by...
DEFAULTS.skyrideAscentTime, DEFAULTS.skyrideAscentHold = 1.5, 2 -- ...over, held, then back
DEFAULTS.skyrideWhirl, DEFAULTS.skyrideWhirlYards, DEFAULTS.skyrideWhirlTime = true, 39, 0.5 -- Whirling Surge: zoom out to...
DEFAULTS.skyrideWhirlHold, DEFAULTS.skyrideWhirlBack = 3, 6 -- ...held, then back to cruise over
DEFAULTS.skyrideHalt, DEFAULTS.skyrideHaltDeg = true, 150 -- Aerial Halt: swing round by...
DEFAULTS.skyrideHaltTime, DEFAULTS.skyrideHaltHold = 1.5, 2 -- ...over, held, then back
DEFAULTS.skyrideHaltYards = 15 -- ...zooming in to this meanwhile (0: no zoom)
DEFAULTS.skyrideWind, DEFAULTS.skyrideWindYards, DEFAULTS.skyrideWindTime = false, 4, 1.5 -- Second Wind: in by, and back
-- ...and while you climb, dive or turn (worked out from your speed and position): tilt or turn by, over.
DEFAULTS.skyrideClimb, DEFAULTS.skyrideClimbDeg, DEFAULTS.skyrideClimbTime = true, 40, 1.5 -- climbing: tilt up with you, up to
DEFAULTS.skyrideDive, DEFAULTS.skyrideDiveDeg, DEFAULTS.skyrideDiveTime = true, 60, 1.5 -- diving: tilt down with you, up to
DEFAULTS.skyrideTurn, DEFAULTS.skyrideTurnDeg, DEFAULTS.skyrideTurnTime = true, 20, 1.5 -- turning: into the turn
DEFAULTS.skyrideFollow, DEFAULTS.skyrideFollowAfter = true, 0.5 -- ...or follow your turns (auto-run's), gliding back after
DEFAULTS.skyrideFollowMost = 50 -- ...falling behind a turn this far at most (degrees)
-- ...Blend: the fastest each move goes (degrees or yards a second, at its top
-- speed; a move that would go faster takes longer), and seconds a move going
-- as the next moment starts slides into it instead of stopping first.
DEFAULTS.skyrideMaxTurn, DEFAULTS.skyrideMaxTilt, DEFAULTS.skyrideMaxZoom = 180, 60, 30
DEFAULTS.skyrideBlend = 1
-- Seconds of auto-walking or auto-running before its camera starts (and its
-- CineMode column with it); 0 is straight away.
DEFAULTS.walkCameraDelay = 0
DEFAULTS.runCameraDelay = 10
DEFAULTS.walkOffInCities, DEFAULTS.walkOffInInstances = false, false
DEFAULTS.runOffInCities, DEFAULTS.runOffInInstances = true, true
DEFAULTS.deathOffInInstances = true -- (no death camera in dungeons and raids: the group's waiting)
DEFAULTS.deathAfterBoss = true    -- dying in a boss fight, it waits for the encounter to end
DEFAULTS.deathOffWithSelfRes = false -- none when you can come back yourself (soulstone, Reincarnation...)
DEFAULTS.deathExitButton = true   -- an Exit camera button under the release popup meanwhile
-- No camera mode in battlegrounds and arenas (flight has none there anyway).
for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
	if not (ns.CAMERA_OFF_NEVER[cam[1]] or {}).BGs then
		DEFAULTS[cam[1] .. "OffInBGs"] = true
	end
end
DEFAULTS.deathScreen = true        -- dim, cold screen with a heavy vignette meanwhile
DEFAULTS.deathVisionDark = true  -- Death Vision's Darkness row (deathScreen: its page's switch)
DEFAULTS.deathScreenStrength = 1
DEFAULTS.deathVignetteTime = 10    -- seconds for its vignette to creep in
DEFAULTS.deathVignetteSize = 0.35  -- ...and the fraction of the screen each edge covers then
DEFAULTS.deathBannerStyle = "youdied" -- the Cards page's Death card's words: "youdied", "wasted" (a picture) or "custom" (its row: cardDeathOn)
DEFAULTS.deathBannerText = ""      -- Custom's words (blank: YOU DIED)
DEFAULTS.deathCorpseRun = true     -- released with no wave to wait for, the vignette lifts as you near your body
DEFAULTS.deathZoom = 4             -- yards it pulls back meanwhile
DEFAULTS.deathOrbitPause = 0       -- (always one continuous turn)
-- Auto-run camera: like RP walk, while auto-running (runOrbit*, runZoom*).
DEFAULTS.runOrbit = true
DEFAULTS.runZoom = true
DEFAULTS.runInstant = true
DEFAULTS.runInputPause = 2
for key, value in pairs({
	Mode = "back", Right = false, Step = 30, Speed = 4, MinChange = 6,
	PitchUp = 3, PitchDown = 10, PitchFloor = 10, BackArc = 15, MoveTime = 6, Ease = 0.5,
	Pause = 2, Drift = true, DriftSpeed = 1,
}) do
	DEFAULTS["runOrbit" .. key] = value
end
for key, value in pairs({
	Mode = "back", Right = false, Step = 30, Speed = 4, MinChange = 15,
	PitchUp = 8, PitchDown = 8, BackArc = 35, MoveTime = 8, Ease = 0.5,
	Pause = 4, Drift = true, DriftSpeed = 1,
}) do
	DEFAULTS["walkOrbit" .. key] = value
end
-- The Nameplates page's kinds of unit (see Effects), and its columns per
-- place: keep these up in cinematic mode out of combat there.
ns.PLATE_PLACES = { "PvP", "BGs", "Instances" } -- (BGs: and arenas; Instances: dungeons and raids)
ns.PLATE_KINDS = {
	"Enemies", "EnemyMinions", "EnemyNPCs", "EnemyMinor", "NeutralNPCs", "NeutralMinor", "Friends",
	"FriendlyMinions", "FriendlyNPCs",
}
for _, kind in ipairs(ns.PLATE_KINDS) do
	DEFAULTS["plateCombatPvP" .. kind] = false -- shown in fights while flagged for PvP
	for _, suffix in ipairs(ns.PLATE_PLACES) do -- (cities and inns go with the open world)
		DEFAULTS["plateIn" .. suffix .. kind] = false
	end
end
-- Kept up in dungeons and raids: friendly players and NPCs; while PvP
-- flagged: enemy players; in battlegrounds and arenas: players on both sides.
for _, key in ipairs({ "plateInInstancesFriends", "plateInInstancesFriendlyNPCs", "plateInPvPEnemies",
	"plateInBGsEnemies", "plateInBGsFriends" }) do
	DEFAULTS[key] = true
end
-- Shown in fights while flagged for PvP: players on both sides, and enemy minions.
for _, key in ipairs({ "plateCombatPvPEnemies", "plateCombatPvPFriends", "plateCombatPvPEnemyMinions" }) do
	DEFAULTS[key] = true
end
-- Friendly plates in dungeons and raids (Nameplates page): the game won't let
-- addons fade them there, so each kind is "hide", "show" or (players and
-- NPCs) "target": on while you have one of that kind targeted. See Effects.
-- To start with (fresh install, Reset; the user, 2026-12-15): all three hidden.
-- Players from before keep "target" (Migrations.lua, plateInstanceHiddenV1).
ns.PLATE_INSTANCE_KINDS = { "Friends", "FriendlyMinions", "FriendlyNPCs" }
DEFAULTS.plateInstanceFriends = "hide"
DEFAULTS.plateInstanceFriendlyMinions = "hide"
DEFAULTS.plateInstanceFriendlyNPCs = "hide"
-- And your target's plate, shown everywhere whatever its own row says.
DEFAULTS.handlePlates = true -- the Nameplates page's master switch (off: the game's own options decide)
-- The Target Indicator row's look (the Style hub's Nameplates page; see PlateParts).
-- Its grid's Target row: whether it shows, and its look.
DEFAULTS.handlePlateStyle = false -- (the Nameplates style icon's: its Default look; off, Smart and Cast Bars too; off to start, the game's look: StylePages.lua's STYLE_GAME_OFF)
DEFAULTS.plateMarks = true -- (Smart's rows, marks and their colors: under handlePlateStyle, 2026-11-17)
DEFAULTS.handleNames = true -- (the Names icon's Show: CineMode's names over heads, apart from the plates, 2026-11-17)
-- (Names show on plates with the Nameplates page off too: Effects.lua's
-- ns.NamesAlone, 2026-12-12. False: set up that way from before, when they
-- didn't (Migrations.lua); turning the Names page on makes it true.)
DEFAULTS.namesAlone = true
-- (Respect Blizzard setting on the Nameplates page's Enemy and Friendly tabs
-- and on the Names page: only what the game's own options show can show,
-- Plates/FollowGame.lua. On for everyone, players from before too (the user,
-- 2026-12-15: it is a bug fix when on).)
DEFAULTS.followEnemyPlates = true
DEFAULTS.followFriendlyPlates = true
DEFAULTS.followFriendlyNPCs = true -- (the Friendly NPCs tab's own box, split from the Friendly tab's 2026-12-15)
-- (The Names page's, a box a tab as the Nameplates page's, 2026-12-15: one for the whole page before, never released.)
DEFAULTS.followEnemyNames = true
DEFAULTS.followFriendlyNames = true
DEFAULTS.followFriendlyNPCNames = true
DEFAULTS.targetArrowShow = true
-- "arrow", "chevron", "diamond" (over the plate), "glow" (behind its bar),
-- "brackets", "carets", "corners" (round it), "underline" or "none"
DEFAULTS.targetArrowStyle = "arrow"
-- Each row's Also color: the unit's name, health bar and border in its
-- mark's color, while the row shows (<kind>ColorName, ColorBar, ColorBorder).
-- Your target's bar and your focus's name and bar to start with.
for _, kind in ipairs({ "target", "softtarget", "aggro", "focus", "mouseover", "others", "aggroother", "aggrononank",
	"aggrohealer", "tapped", "npc", "elite", "npcs", "players", "minions", "all" }) do
	local colored = kind == "target" or kind == "focus" or kind == "tapped"
	DEFAULTS[kind .. "ColorName"] = kind == "focus" or kind == "tapped"
	DEFAULTS[kind .. "ColorBar"] = colored
	DEFAULTS[kind .. "ColorBorder"] = false
end
DEFAULTS.targetArrowColor = "custom" -- "gold", "reaction" (red, yellow, green), "class" (players; else reaction) or "custom"
DEFAULTS.targetArrowR, DEFAULTS.targetArrowG, DEFAULTS.targetArrowB = 0.85, 0, 1 -- the custom color: purple
DEFAULTS.targetArrowSize = 1 -- times its own
DEFAULTS.targetArrowY = 0 -- the marks over the plate: up from just over the name (-40 to 40)
DEFAULTS.targetArrowBareY = -20 -- and with no plate showing: up from where its middle is (-40 to 40)
DEFAULTS.targetArrowBob = true -- the arrow and chevron bob, the brackets close in, the glow pulses
-- Its other rows, <kind>Mark<key> as the Target row's (Show, Style, Color, R,
-- G, B, Size, Bob, Alpha): any enemy that's after you (aggro, Aggro on
-- you: its height your target's; style and color "same" for your target's
-- too, and its Also color while its AlsoSame: then your target's ticks in
-- your target's color), your focus, the unit under the mouse, and kinds of
-- plate (MARK_ROW_KINDS below).
-- Soft target (softtarget, 2026-12-28): the enemy the game soft targets (Enable Action Targeting), a gold
-- chevron, never on your target. Not in markOrder: off, and in it once turned on (PlatePageMore's Show).
-- Which row a plate goes by when more than one fits (your target that's
-- your focus too, say): the first in this order, every row but Default's
-- own (always last) taken off or added again from the page. A row's id is
-- its kind, then a Who for just those units (Enemy, Neutral, Friendly, or
-- two of them: EnemyNeutral),
-- then a Distance for just units that far (MARK_DISTANCES), then a number
-- from 2 for another row of the same: "target", "targetEnemy", "npcEnemy3",
-- "allPast40", "npcEnemyIn282" (MarkRowBase). Its settings are keyed by its
-- id in its kind's place; one it hasn't got, the same row's without the
-- number, then without the Distance, then its kind's. Default's added rows
-- last, before Default's own.
-- (Since 2026-12-09 the Ultra responsive nameplates rows, every one unticked
-- but Default's, the user's: "the idea is to simplify". Their looks below
-- (SmartNew); their names SMART_ROW_NAMES, Fade non elite's rule RULE_DEFAULTS.npcWhen.)
DEFAULTS.markOrder = "tapped,targetOutOfRange,target,mouseover,focus,allPast40,allPast28,allIn11,npc,aggroother,aggro"
ns.MARK_REACTIONS = { "Enemy", "Neutral", "Friendly" }
ns.MARK_COPIES = 5 -- (rows of one kind and Who at most)
-- The kinds of row, and the Whos each takes (none: just Any). Aggro on not
-- you (aggroother), Aggro on non-tank (aggrononank) and Aggro on a healer
-- (aggrohealer): any enemy in a fight that's after someone friendly other
-- than you, after a player who isn't a tank (you too), or after a healer
-- (you too); other mixes below (MARK_AGGRO_FLAGS). Not your kill (tapped):
-- an NPC someone outside your group tagged first (UnitIsTapDenied). Normal NPC (npc) and Elite NPC (elite): living NPCs by
-- rank (elite, rare elite and world boss; ns.NPCRank), NPC (npcs) any of
-- them. Players and Minions (pets, totems, guardians): as the Nameplates page
-- sorts them, friendly or enemy (no neutral players). Any unit (all): every
-- plate.
ns.MARK_ROW_KINDS = {
	target = ns.MARK_REACTIONS, focus = ns.MARK_REACTIONS, mouseover = ns.MARK_REACTIONS, softtarget = {},
	aggro = {}, aggroother = {}, aggrononank = {}, aggrohealer = {}, tapped = {},
	npc = ns.MARK_REACTIONS, elite = ns.MARK_REACTIONS, npcs = ns.MARK_REACTIONS,
	players = { "Enemy", "Friendly" }, minions = { "Enemy", "Friendly" },
	all = ns.MARK_REACTIONS,
	others = ns.MARK_REACTIONS,
}
-- The Units and Aggro rows' mixes: which units each fits, as letters. Units:
-- n Normal NPC, e Elite NPC, p Players, m Minions (Neutral only with NPCs
-- among them). Aggro: who the enemy's after, y you or o someone friendly
-- other than you, and their role, t tank, h healer or d DPS (none set: DPS;
-- a pet only with all three), at least one of each. The rows the page had
-- before keep their names; any other mix is u (Units) or ag (Aggro) and its
-- letters ("unp": Normal NPCs and players; "agoh": on healers not you).
ns.MARK_UNIT_LETTERS = { "n", "e", "p", "m" }
ns.MARK_UNIT_FLAGS = { npc = "n", elite = "e", npcs = "ne", players = "p", minions = "m", all = "nepm" }
ns.MARK_AGGRO_LETTERS = { "y", "o", "t", "h", "d" }
ns.MARK_AGGRO_FLAGS = { aggro = "ythd", aggroother = "othd", aggrononank = "yohd", aggrohealer = "yoh" }
ns.MARK_MIXES = {} -- (the u and ag rows' kinds: [kind] = the named row whose look it starts with)
local MIX_NAMED = {}
local function Mixes(letters, named, prefix, look, Usable)
	MIX_NAMED[prefix] = {}
	for kind, flags in pairs(named) do MIX_NAMED[prefix][flags] = kind end
	for mask = 1, 2 ^ #letters - 1 do
		local flags = ""
		for i, letter in ipairs(letters) do
			if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then flags = flags .. letter end
		end
		if Usable(flags) and not MIX_NAMED[prefix][flags] then
			named[prefix .. flags] = flags
			ns.MARK_MIXES[prefix .. flags] = look
			ns.MARK_ROW_KINDS[prefix .. flags] = ns.MARK_ROW_KINDS[look]
		end
	end
end
Mixes(ns.MARK_UNIT_LETTERS, ns.MARK_UNIT_FLAGS, "u", "all", function() return true end)
for kind, flags in pairs(ns.MARK_UNIT_FLAGS) do
	if not flags:find("[ne]") then ns.MARK_ROW_KINDS[kind] = ns.MARK_ROW_KINDS.players end
end
Mixes(ns.MARK_AGGRO_LETTERS, ns.MARK_AGGRO_FLAGS, "ag", "aggroother", function(flags)
	return flags:find("[yo]") ~= nil and flags:find("[thd]") ~= nil
end)
-- (The Units or Aggro row kind for some letters, in any order; nil for none
-- that can be.)
local function MixKind(letters, prefix, flags)
	local sorted = ""
	for _, letter in ipairs(letters) do
		if flags:find(letter, 1, true) then sorted = sorted .. letter end
	end
	local kind = MIX_NAMED[prefix][sorted] or prefix .. sorted
	return ns.MARK_ROW_KINDS[kind] and kind or nil
end
function ns.MarkUnitKind(flags) return MixKind(ns.MARK_UNIT_LETTERS, "u", flags) end
function ns.MarkAggroKind(flags) return MixKind(ns.MARK_AGGRO_LETTERS, "ag", flags) end
-- Every kind's mark opacity (Opacity: the mark's own; Alpha is the whole
-- plate's), health bar size (PlateWidth, PlateHeight: retail; Forever the
-- width alone, PlateParts' ns.plateSizes) and plate color (PlateColor: "-" none, the next fitting row's; "game" the
-- game's; "same" its mark's; "gold", "reaction", "class" or "custom", PlateR,
-- G, B), the parts it colors its Also color ticks. The rows for one unit
-- (and aggro) their mark's to start with, the kinds of plate none.
local PLATE_SAME = { target = true, focus = true, mouseover = true, softtarget = true }
for kind in pairs(ns.MARK_AGGRO_FLAGS) do PLATE_SAME[kind] = true end
for kind in pairs(ns.MARK_ROW_KINDS) do
	local prefix = kind == "target" and "targetArrow" or kind .. "Mark"
	DEFAULTS[prefix .. "Opacity"] = 1
	DEFAULTS[prefix .. "PlateWidth"] = 1
	DEFAULTS[prefix .. "PlateHeight"] = 1
	DEFAULTS[prefix .. "PlateColor"] = PLATE_SAME[kind] and "same" or "-"
	DEFAULTS[prefix .. "PlateR"], DEFAULTS[prefix .. "PlateG"], DEFAULTS[prefix .. "PlateB"] = 1, 1, 1
end
-- A row's Distance, any kind's: its unit within about 11, 28 or 40 yards of
-- you, past 28 or 40, or out of range of your spells (ns.UnitInBand). 40
-- asks a 40-yard spell on your bars; out of range, every one on them. Near
-- aggro range: a hostile NPC about close enough to attack you (a guess from
-- the levels: ns.UnitNearAggro).
ns.MARK_DISTANCES = { "In11", "In28", "In40", "Past28", "Past40", "OutOfRange", "NearAggro" }
-- Yards (Tools/plate-distance-plan.md, 2026-11-25): "In<N>y" within N,
-- "Past<N>y" past it; the y ends the number so a copy's still reads
-- ("npcEnemyIn30y2"). The page makes ns.YARD_STEPS' only;
-- other N, 5 to 45, still read (rows made with the
-- yards box that day). The fixed ones above stay as they were (old rows,
-- built-in profiles, shared strings): In28 is within 28.
ns.MARK_YARDS_MIN, ns.MARK_YARDS_MAX = 5, 45
-- (A Distance's side and yards: "In" or "Past" and N, for the y ones and the
-- fixed In/Past ones; nil for the rest: Out of range, Near aggro range.)
function ns.MarkDistanceYards(distance)
	if type(distance) ~= "string" then return nil end
	local side, yards = distance:match("^(%u%l+)(%d+)y?$")
	if (side == "In" or side == "Past") and yards then return side, tonumber(yards) end
end
-- A row's kind, Who (nil: all its units; one or more, in MARK_REACTIONS'
-- order: "EnemyNeutral"), number (nil: the first) and Distance (nil: any):
-- "npcEnemyPast403": "npc", "Enemy", 3, "Past40".
-- (An id that won't read: itself, no kind.)
-- (Each id's answer kept: it's asked ~30 times a frame with plates up, and
-- the split made new strings each time, 2026-11-14. Ids are few.)
local markRowBases = {}
local MarkRowSplit
function ns.MarkRowBase(id)
	id = tostring(id)
	local kept = markRowBases[id]
	if not kept then
		kept = { MarkRowSplit(id) }
		markRowBases[id] = kept
	end
	return kept[1], kept[2], kept[3], kept[4]
end
function MarkRowSplit(id)
	local base, rest = id:match("^(%l+)(.*)$")
	if not base then
		return id, nil, nil, nil
	end
	local reaction, distance = ""
	for _, who in ipairs(ns.MARK_REACTIONS) do
		if rest:sub(1, #who) == who then reaction, rest = reaction .. who, rest:sub(#who + 1) end
	end
	if reaction == "" then reaction = nil end
	local side, yards, after = rest:match("^(%u%l+)(%d+)y(.*)$")
	if (side == "In" or side == "Past") and tonumber(yards) >= ns.MARK_YARDS_MIN
		and tonumber(yards) <= ns.MARK_YARDS_MAX and not yards:find("^0") then
		distance, rest = side .. yards .. "y", after
	else
		for _, band in ipairs(ns.MARK_DISTANCES) do
			if rest:sub(1, #band) == band then distance, rest = band, rest:sub(#band + 1) break end
		end
	end
	if not rest:find("^%d*$") then
		return id, nil, nil, nil
	end
	return base, reaction, tonumber(rest), distance
end
-- Whether an id names a row the grid can have (Default's own aside: always there).
function ns.MarkRowValid(id)
	local base, reaction, copy = ns.MarkRowBase(id)
	local whos = ns.MARK_ROW_KINDS[base]
	if not whos or id == "others" or (copy and (copy < 2 or copy > ns.MARK_COPIES)) then
		return false
	end
	for picked in (reaction or ""):gmatch("%u%l+") do
		local known = false
		for _, who in ipairs(whos) do known = known or who == picked end
		if not known then return false end
	end
	return true
end
-- A row's setting that's no default (a row added on the page: Target (2),
-- Normal NPC - Enemy...): the default its kind's would have, so profiles
-- keep it and shared ones bring it; nil for any other key. Its settings:
-- <id>Mark<key>, <id>Color<part>, <id>When and <id>When<word>.
-- (Each key's split, kept: the profile code asks this of every setting,
-- thousands at a time. false: not a row's setting's shape.)
local markRowSplit = {}
function ns.MarkRowDefault(key)
	if type(key) ~= "string" or DEFAULTS[key] ~= nil then
		return nil
	end
	-- (Name Style's rows' settings too: NameRowLook.lua.)
	local nameDefault = ns.NameRowDefault and ns.NameRowDefault(key)
	if nameDefault ~= nil then return nameDefault end
	-- (Combat Text Style's texts' and spells' own settings too: CombatTextTexts.lua.)
	local textDefault = ns.CombatTextOwnDefault and ns.CombatTextOwnDefault(key)
	if textDefault ~= nil then return textDefault end
	-- (The nameplates' own cast bar settings too: PlateCastStyle.lua, 2026-11-26.)
	local castDefault = ns.CastPlateDefault and ns.CastPlateDefault(key)
	if castDefault ~= nil then return castDefault end
	local split = markRowSplit[key]
	if split == nil then
		local id, rest = key:match("^(%l[%a%d]-)(Mark%u%a*)$")
		if not id then id, rest = key:match("^(%l[%a%d]-)(Color%u%a*)$") end
		if not id then id, rest = key:match("^(%l[%a%d]-)(When[%a%d]*)$") end
		-- (A row's Look, Default's and your target's own key too: PlateRowLook.lua. The third: its part
		-- of the key, "LookFont".)
		local look = id and rest:match("^Mark(Look%u%a*)$") or key:match("^targetArrow(Look%u%a*)$")
		if look then id = id or "target" end
		split = id and { id, rest, look } or false
		markRowSplit[key] = split
	end
	local id, rest = split and split[1], split and split[2]
	-- (2026-12-13: not known here, a row's look stayed on as another profile was loaded, and exports
	-- and backups left it out. Card Tools/audits/2026-12-13-row-looks-profiles.md.)
	if split and split[3] then
		return (id == "others" or ns.MarkRowValid(id)) and ns.PLATE_LOOK_DEFAULTS
			and ns.PLATE_LOOK_DEFAULTS[split[3]] or nil
	end
	if not id or not ns.MarkRowValid(id) then
		return nil
	end
	local base = ns.MarkRowBase(id)
	local own = base == "target" and rest:find("^Mark") and "targetArrow" .. rest:sub(5) or base .. rest
	local default = DEFAULTS[own]
	-- (Aggro on you's Your target's for Also color: off.)
	if default == nil and rest == "MarkAlsoSame" then default = false end
	return default
end
-- Whether a key is a Nameplates row's Look setting.
function ns.MarkLookKey(key)
	return type(key) == "string" and key:find("Look", 1, true) ~= nil and ns.MarkRowDefault(key) ~= nil
		and markRowSplit[key] and markRowSplit[key][3] ~= nil or false
end
DEFAULTS.aggroMarkShow = true
DEFAULTS.aggroMarkStyle = "same"
DEFAULTS.aggroMarkColor = "custom"
DEFAULTS.aggroMarkAlsoSame = false
DEFAULTS.aggroMarkR, DEFAULTS.aggroMarkG, DEFAULTS.aggroMarkB = 1, 0.19, 0.19
DEFAULTS.aggroMarkSize = 1
DEFAULTS.aggroMarkBob = true
-- (Aggro on not you, Aggro on non-tank and Aggro on a healer: a glow behind
-- the bar to start with, orange, red and green.)
for kind, rgb in pairs({ aggroother = { 1, 0.55, 0 }, aggrononank = { 1, 0.15, 0.15 },
	aggrohealer = { 0.2, 1, 0.4 } }) do
	DEFAULTS[kind .. "MarkShow"] = true
	DEFAULTS[kind .. "MarkStyle"] = "glow"
	DEFAULTS[kind .. "MarkColor"] = "custom"
	DEFAULTS[kind .. "MarkR"], DEFAULTS[kind .. "MarkG"], DEFAULTS[kind .. "MarkB"] = rgb[1], rgb[2], rgb[3]
	DEFAULTS[kind .. "MarkSize"] = 1
	DEFAULTS[kind .. "MarkBob"] = true
	DEFAULTS[kind .. "MarkAlpha"] = 1
end
-- (Not your kill: an NPC another player or group tagged first, so killing
-- it gives you nothing. No mark; its name and health bar grey.)
DEFAULTS.tappedMarkShow = true
DEFAULTS.tappedMarkStyle = "none"
DEFAULTS.tappedMarkColor = "custom"
DEFAULTS.tappedMarkR, DEFAULTS.tappedMarkG, DEFAULTS.tappedMarkB = 0.55, 0.55, 0.55
DEFAULTS.tappedMarkSize = 1
DEFAULTS.tappedMarkBob = false
DEFAULTS.tappedMarkAlpha = 1
DEFAULTS.tappedMarkPlateColor = "custom"
DEFAULTS.tappedMarkPlateR, DEFAULTS.tappedMarkPlateG, DEFAULTS.tappedMarkPlateB = 0.55, 0.55, 0.55
DEFAULTS.focusMarkShow = true
DEFAULTS.focusMarkStyle = "diamond"
DEFAULTS.focusMarkColor = "custom"
DEFAULTS.focusMarkR, DEFAULTS.focusMarkG, DEFAULTS.focusMarkB = 0.07, 0.91, 0.98 -- cyan
DEFAULTS.focusMarkSize = 1
DEFAULTS.focusMarkBob = false
DEFAULTS.mouseoverMarkShow = true
DEFAULTS.mouseoverMarkStyle = "chevron" -- (just "arrow", "chevron", "diamond" or "none": see PlateParts)
DEFAULTS.mouseoverMarkColor = "custom"
DEFAULTS.mouseoverMarkR, DEFAULTS.mouseoverMarkG, DEFAULTS.mouseoverMarkB = 1, 1, 1
DEFAULTS.mouseoverMarkSize = 1
DEFAULTS.mouseoverMarkBob = false
DEFAULTS.softtargetMarkShow = false
DEFAULTS.softtargetMarkStyle = "chevron"
DEFAULTS.softtargetMarkColor = "gold"
DEFAULTS.softtargetMarkR, DEFAULTS.softtargetMarkG, DEFAULTS.softtargetMarkB = 1, 0.82, 0
DEFAULTS.softtargetMarkSize = 1
DEFAULTS.softtargetMarkBob = false
-- Default (others, after all of them in the order): every other plate,
-- the game's own look (no mark, no Also color) until you change it. The
-- kinds of plate likewise: no mark, the game's colors.
for _, kind in ipairs({ "others", "npc", "elite", "npcs", "players", "minions", "all" }) do
	DEFAULTS[kind .. "MarkShow"] = true
	DEFAULTS[kind .. "MarkStyle"] = "none"
	DEFAULTS[kind .. "MarkColor"] = "reaction"
	DEFAULTS[kind .. "MarkR"], DEFAULTS[kind .. "MarkG"], DEFAULTS[kind .. "MarkB"] = 1, 1, 1
	DEFAULTS[kind .. "MarkSize"] = 1
	DEFAULTS[kind .. "MarkBob"] = false
end
-- Each row's Opacity: the whole plate's, times CineMode's own fade (Effects'
-- PlateAlphas); a plate takes the first fitting row's below 100%.
DEFAULTS.targetArrowAlpha = 1
-- (How long a plate takes to change its opacity or size when its row changes: CineMode's
-- Fading since 2026-11-25 (ns.PlateChangeTime: Combat fade in time in fights, else Fade in
-- or Fade out time). plateStyleFadeTime, its own slider, is gone: the mock, "remove it".)
-- Default's colors, one per kind of unit, and the name's (Nameplate Style's Colors part,
-- PlateParts' KindColour, 2026-11-25): "game" left alone, "class" (players), "theme",
-- "custom" with R, G, B; each kind's Fade "none", "darker", "lighter" or "custom" (into R, G, B).
for _, kind in ipairs({ "enemyPlayers", "friendlyPlayers", "hostileNpcs", "neutralNpcs", "friendlyNpcs", "tapped" }) do
	DEFAULTS["plateKindColor_" .. kind] = "game"
	DEFAULTS["plateKindColor_" .. kind .. "R"], DEFAULTS["plateKindColor_" .. kind .. "G"],
		DEFAULTS["plateKindColor_" .. kind .. "B"] = 1, 1, 1
	DEFAULTS["plateKindFade_" .. kind] = "none"
	DEFAULTS["plateKindFade_" .. kind .. "R"], DEFAULTS["plateKindFade_" .. kind .. "G"],
		DEFAULTS["plateKindFade_" .. kind .. "B"] = 0.1, 0.1, 0.1
end
DEFAULTS.plateNameColor = "game"
DEFAULTS.plateNameColorR, DEFAULTS.plateNameColorG, DEFAULTS.plateNameColorB = 1, 1, 1
-- Overlapping rules (Nameplates > Style, Your own rules' When rules overlap): on, each thing (mark, a
-- part's color, opacity, size) comes from the first rule that sets it; off, First one wins, the first
-- rule takes the plate. Players from before keep off (Migrations.lua's PlateCombineOffForOld).
DEFAULTS.plateSmartCombine = true
-- Every plate's health bar width and height (retail), times its row's
-- Width and Height; on plates no row fits too.
DEFAULTS.plateStyleWidth = 1
DEFAULTS.plateStyleHeight = 1
-- Whether CineMode may turn on the game's Show Offscreen Nameplates (Effects'
-- OFFSCREEN_PLATE_CVARS; Settings > General): plates for units out of view
-- stay, pinned to the screen's edge, so the elite rules, Heal Vision and
-- Emote Vision's plate cards find someone behind you. "auto": on only where
-- those Visions need it; "always": on all through CineMode; "never": never
-- turned on. Yours back after, and never turned off by us: on in the game's
-- own settings stays on. (Never by default: they cost, and the game's big
-- head names flash as units cross the screen's edge, Forever. The features
-- work without them, just for those in view. User's call, 2026-11-20.)
DEFAULTS.plateOffscreen = "never"
-- Blizzard's names in CineMode (Nameplates & Names, More; a player's report, 2026-12-28; a switch a kind since 2026-12-29):
-- in CineMode one without a nameplate (past its range, or past the game's ~40) shows no name, not the game's own.
-- true: hidden, the page's switch off. Which names each holds: Effects.lua's ns.HEAD_NAME_HIDES. (Friendly players' has
-- the name it had as the one switch.)
DEFAULTS.hidePlayerHeadNames = false
DEFAULTS.hideHeadNamesFriendlyMinions = false
DEFAULTS.hideHeadNamesEnemies = false
DEFAULTS.hideHeadNamesEnemyMinions = false
DEFAULTS.hideHeadNamesNPCs = false
for _, kind in ipairs({ "aggro", "focus", "mouseover", "softtarget", "others", "npc", "elite", "npcs", "players", "minions",
	"all" }) do
	DEFAULTS[kind .. "MarkAlpha"] = 1
end
-- (The mixed Units and Aggro rows' look: Any unit's, Aggro on not you's.)
for kind, look in pairs(ns.MARK_MIXES) do
	for _, key in ipairs({ "Show", "Style", "Color", "R", "G", "B", "Size", "Bob", "Alpha" }) do
		DEFAULTS[kind .. "Mark" .. key] = DEFAULTS[look .. "Mark" .. key]
	end
	DEFAULTS[kind .. "ColorName"], DEFAULTS[kind .. "ColorBar"], DEFAULTS[kind .. "ColorBorder"] = false, false, false
end
-- (Normal NPC - Enemy: the adds faded to 40% while an elite's near, below.)
DEFAULTS.npcEnemyMarkAlpha = 0.4
-- The default rows (markOrder above) each unticked, Default's the only one on
-- (the user 2026-12-09): ready with the Ultra responsive nameplates module's
-- looks, so ticking one gives what Cinema's has. (After the mixes above, which
-- start from Aggro on not you's glow and Any unit's look: theirs stay.)
-- Their When ticks below, with the rest. (Each default's value before, for
-- players from before: SMART_OLD, Migrations.lua's SmartRowsOldForOld.)
ns.SMART_OLD = { markOrder = "target,mouseover,focus,aggro" }
local function SmartNew(key, value)
	if ns.SMART_OLD[key] == nil and DEFAULTS[key] ~= nil and DEFAULTS[key] ~= value then
		ns.SMART_OLD[key] = DEFAULTS[key]
	end
	DEFAULTS[key] = value
end
for _, key in ipairs({ "tappedMarkShow", "targetArrowShow", "mouseoverMarkShow", "focusMarkShow", "npcMarkShow",
	"aggrootherMarkShow", "aggroMarkShow" }) do
	SmartNew(key, false)
end
SmartNew("aggroMarkStyle", "none") -- (Aggro on you: no mark)
-- Your target out of reach of your spells: the Target row's arrow, its bar
-- pale pink (#F8B1FF) and the plate at half.
for key, value in pairs({ Show = false, Style = "arrow", Color = "custom", R = 0.85, G = 0, B = 1, Size = 1,
	Bob = true, Alpha = 0.5, AlsoSame = false, Opacity = 1, PlateWidth = 1, PlateHeight = 1, PlateColor = "custom",
	PlateR = 0xF8 / 255, PlateG = 0xB1 / 255, PlateB = 1 }) do
	SmartNew("targetOutOfRangeMark" .. key, value)
end
for part, on in pairs({ Name = false, Bar = true, Border = false }) do SmartNew("targetOutOfRangeColor" .. part, on) end
-- Every unit by distance: no mark, just fainter.
for id, alpha in pairs({ allPast40 = 0.5, allPast28 = 0.8, allIn11 = 0.95 }) do
	SmartNew(id .. "MarkShow", false)
	SmartNew(id .. "MarkStyle", "none")
	SmartNew(id .. "MarkAlpha", alpha)
end
SmartNew("allPast40MarkColor", "custom")
-- Normal NPCs faint and narrower (while an elite's within 40 yards: its rule).
SmartNew("npcMarkAlpha", 0.5)
SmartNew("npcMarkPlateWidth", 0.7)
-- An enemy after someone else: its health bar orange, no mark.
SmartNew("aggrootherMarkStyle", "none")
SmartNew("aggrootherMarkBob", false)
SmartNew("aggrootherMarkColor", "reaction")
SmartNew("aggrootherMarkR", 1)
SmartNew("aggrootherMarkG", 1)
SmartNew("aggrootherMarkB", 1)
SmartNew("aggrootherColorBar", true)
SmartNew("aggrootherMarkPlateColor", "custom")
SmartNew("aggrootherMarkPlateR", 1)
SmartNew("aggrootherMarkPlateG", 0.54)
SmartNew("aggrootherMarkPlateB", 0)
-- When each row fits (the page's When grid, as the Standard Frames page's
-- rows): <kind>When is Always, <kind>When<Word> each of the dropdowns' ticks
-- (the rules' words, MARK_WHEN_WORDS); frameRules[<kind>When] a rule in their
-- place, and the roles lists' <kind>When. A row that doesn't fit now leaves
-- the plate to the next one. Always to start with.
ns.MARK_WHEN_WORDS = {
	{ "combat", "Combat" }, { "calm", "Calm" }, { "nocombat", "NoCombat" }, { "camera", "Camera" },
	{ "enemy", "Enemy" }, { "friendly", "Friendly" }, { "near", "Near" }, { "near28", "Near28" },
	{ "world", "World" }, { "city", "City" }, { "inn", "Inn" }, { "bg", "BG" }, { "instance", "Instance" },
	{ "dungeon", "Dungeon" }, { "raid", "Raid" }, { "group", "Group" },
}
for kind in pairs(ns.MARK_ROW_KINDS) do
	DEFAULTS[kind .. "When"] = true
	for _, word in ipairs(ns.MARK_WHEN_WORDS) do
		DEFAULTS[kind .. "When" .. word[2]] = false
	end
end
-- (The default rows' (markOrder): Mouseover and Normal NPC in fights (Fade
-- non elite's rule over it: RULE_DEFAULTS.npcWhen), the distance rows in fights
-- on enemies and friends.)
for _, id in ipairs({ "mouseover", "npc", "allPast40", "allPast28", "allIn11" }) do
	SmartNew(id .. "When", false)
	for _, word in ipairs(ns.MARK_WHEN_WORDS) do SmartNew(id .. "When" .. word[2], false) end
	SmartNew(id .. "WhenCombat", true)
end
for _, id in ipairs({ "allPast40", "allPast28", "allIn11" }) do
	SmartNew(id .. "WhenEnemy", true)
	SmartNew(id .. "WhenFriendly", true)
end
-- Their names: a row with no name of its own (markNames[id] nil) goes by
-- these; "" is one cleared on purpose, its kind's name then. (Players from
-- before keep theirs: Migrations.lua's SmartRowsOldForOld. Fade non elite's
-- rule: RULE_DEFAULTS.npcWhen.)
ns.SMART_ROW_NAMES = { allPast40 = "Fade 40", allPast28 = "Fade 28", allIn11 = "Fade 11",
	npc = "Fade non elite", aggroother = "Aggro not on you", targetOutOfRange = "Target out of range" }
-- A row's name of your own (or a default row's), nil for none.
function ns.MarkRowOwnName(db, id)
	local names = db and db.markNames
	local own = nil
	if type(names) == "table" then own = names[id] end
	if own == nil then own = ns.SMART_ROW_NAMES[id] end
	return type(own) == "string" and own:find("%S") and own or nil
end
-- (A row added with a rule as its When, in place of Always: Normal NPC -
-- Enemy, while an elite enemy is within about 28 yards. Not in the
-- dropdowns, so the row shows the rule's text; Edit changes it.)
ns.MARK_ROW_RULES = { npcEnemy = "elite28" }
-- Names on plates showing just their name (CineMode), drawn like the game's
-- names over heads (Nameplates page's tick, the Style hub's Names page; see PlateParts).
DEFAULTS.plateNameStyle = true
-- (Name Style's All names: each "inherit" to start, the game's look then:
-- NameRowLook.lua, where the rest of them are.)
DEFAULTS.plateNameColour = "inherit" -- true: by reaction; "class"; "one": one color; false: the plate's own
-- ("game": The game's, a choice only. With nothing set it's How they see you, true,
-- for everyone: NameRowLook.lua's GAME. v2.1.59 alone started on The game's, by a
-- setting since gone, plateNameColourDefault: one left in a save is never read.)
DEFAULTS.plateNameFriends = "inherit" -- friendly players: "blue" (as over heads), "class" or "white"
DEFAULTS.plateNameOutline = "inherit" -- 0 none, 1 thin, 2 thick
DEFAULTS.plateNameSize = "inherit" -- times the game's (retail)
DEFAULTS.plateNameAlpha = "inherit"
DEFAULTS.plateNameY = 0 -- up from the plate's bottom edge, where the game's own names stand (retail)
DEFAULTS.plateNameFixedSize = true -- one size at any distance (retail: Forever's plates don't scale)
DEFAULTS.plateNameHideDelay = 1.5 -- seconds a plate stays dimmed (out of sight) before its name hides
DEFAULTS.plateNameFadeTime = 0.4 -- seconds a name takes to fade out or in as its unit leaves or comes into sight
-- Forever: size and height close and far (see PlateParts' Look), measured
-- off the game's own names (2026-11-23, at UI scale 0.64): a unit 8 yards
-- away with the camera right in, and 50 yards from the camera. (Heights by
-- the name's gap over the unit's head, run 3: nearly the same at any
-- distance.)
DEFAULTS.plateNameCloseSize = 1.3
DEFAULTS.plateNameCloseY = -45
DEFAULTS.plateNameFarSize = 0.27
DEFAULTS.plateNameFarY = -38
-- Forever: how names are sized (Name Style page's Size, 2026-11-23, for the
-- user's A/B): "zoom" by the camera's zoom (the close and far points
-- above), "fixed" one size, as at zoom 4 (PlateParts' FIXED_ZOOM).
-- Fixed to start (the user, 2026-11-23: "make fixed zoom default").
DEFAULTS.plateNameSizeBy = "fixed"
-- (Set as a size control on the page is moved, 2026-12-29: names go as small as Never smaller says at any UI scale.
-- Off till then, so nobody's names changed with that update. PlateParts' Solve and Look.)
DEFAULTS.plateNameSizeFree = false
-- (2026-12-18: "flat" is Exact pixels on the page: a name is its row's Size in px, and plateNameFlatPx below
-- is no longer read; MigrateNameExactPx (NameRowLook.lua) moved it into the Size rows. It stays here for
-- that migration and for old saves. Before: "flat": every name that many letter pixels high at any zoom or distance, times its row's
-- Size, inside Min and Max size; Fixed's Raise. 2026-12-17, the user's ask. Read only with Flat.)
DEFAULTS.plateNameFlatPx = 16
-- Far names' size, of the near one, past ~18 yards from the camera (1: the same;
-- PlateParts' plateSightNear.out). Two thirds, on retail too, since 2026-12-25
-- (before: 0.8, WoW Forever only, past 28 yards from you; Migrations.lua's
-- farNamesTwoThirdsV1 takes those who had it along).
DEFAULTS.plateNameFarStep = 0.67
DEFAULTS.plateNameShadow = "inherit" -- (the game's: off, it barely shows)
DEFAULTS.plateNameShadowX = 1
DEFAULTS.plateNameShadowY = -1
DEFAULTS.plateNameShadowAlpha = "inherit"
DEFAULTS.questVision = false -- (off in every profile) the Quest Vision page's switch: off, none of the four below works
-- What of units for a quest objective you haven't finished shows in CineMode
-- (see Effects), any of: their nameplates, just their names (on their plates),
-- a quest mark (added to a plate or name shown, else alone). None ticked: as
-- the Nameplates page's rows say.
DEFAULTS.questMobsPlate = false
DEFAULTS.questMobsName = false
DEFAULTS.questMobsMark = true -- (the Marks row's switch, over the two above, targetQuestIcon and the burst)
-- How the mark looks (Visions/QuestMarks.lua's ns.QUEST_LOOKS): "medal", "bang", "beacon", "icon", "diamond", "own" (the
-- two icons below) or "none" (who had the mark off with one of the others on: Migrations.lua).
DEFAULTS.questMarkLook = "medal"
DEFAULTS.questMarkFills = true -- the medal's rim fills as you progress
DEFAULTS.questMarkBurst = true -- a burst of light as an objective is done
DEFAULTS.questMarkSize = 1
-- Your own: the quest mark's icon on friendly NPCs, and on enemies: one of QUEST_MARK_ICONS (see QuestMobs' PaintMark) (the ! where a client lacks it).
-- The track cursor where the client has it (retail, Forever), else the small gold ! (Classic Era).
local questMarkDefault = (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("crosshair_track_48"))
	and "crosshair_track_48" or "smallquestbang"
DEFAULTS.questMarkStyle = questMarkDefault
DEFAULTS.questMarkStyleEnemy = questMarkDefault
DEFAULTS.targetQuestIcon = true -- a quest icon on the target frame while your target is one of them (see QuestMobs)
-- Questie's own quest icons on nameplates and the target frame: "ours" (where
-- Cinematic's quest mark shows, Questie's is hidden), "questie" (ours stays
-- off a unit Questie marks) or "both". (Was questMarkFade: unticked = both.)
DEFAULTS.questieIcons = "ours"
-- Questie's nameplate icons moved where our quest mark would go (beside the
-- name, over the unit as its plate fades), not its plate's far left. (Quality
-- of Life > Addon Support; PlateParts' RefreshQuestIcon.)
DEFAULTS.questieMoveIcons = true
-- EnhanceQoL's nameplate quest "!" moved the same way, off the faded part of
-- the plate (Addons > General; Plates/PlateQuestMarks.lua).
DEFAULTS.eqolMoveIcons = true
-- Better Blizz Plates' Quest Indicator beside a name shown alone (elsewhere BBP's own spot).
DEFAULTS.bbpMoveIcons = true
-- The nearest tracked quest's item to use on a big button at the extra ability button's spot (see QuestItemButton)
-- (Off, and like Dialogue below on the page only for who had it on, ns.QuestRowShown: the user, 2026-12-25, "i dont see a lot
-- of value"; the tracker has its own. The mark's rows are on under the page's switch, itself off.)
DEFAULTS.questItemButton = false
DEFAULTS.questItemFade = true -- it stays away while another addon has a button for the item (ns.QuestieItemButton)
-- The quest object soft targeting picks glows (see QuestGlow; changes interact settings). Off, and its row on the page only
-- for who had it on (the user, 2026-12-25: it "doesn't work well": the game tells of one object, about 10 yards in front).
DEFAULTS.questObjectGlow = false
DEFAULTS.questObjectLook = "light" -- how: "light", "ring" or "flare" (Visions/QuestMarks.lua)
-- Quest Sense (Visions/QuestSense.lua): its key lights your quest mobs and the quest object for a while, the world dimmed.
-- Hidden for now (the user, 2026-12-25: "i dont like it"): no row, no key, nothing held to it. To bring it back: this line
-- out, and its key back in Bindings.xml (the note there) and in Changelog.lua.
ns.questSenseParked = true
DEFAULTS.questSense = true
DEFAULTS.questSenseTime = 6 -- seconds
DEFAULTS.questSenseDim = 0.4 -- how dark (0 to 0.6)
DEFAULTS.questSenseOnly = false -- the marks show only then
DEFAULTS.hideObjectIcons = false -- the game's icon over objects held off while the glow isn't (QuestGlow)
-- Talking to an NPC: their words in a bubble over them, the replies in a list,
-- instead of the game's gossip and quest windows (see QuestTalk). Off and hidden, as the item button above.
DEFAULTS.questTalk = false
-- The game's talking head closes at once on a line you've seen before (dailies,
-- world quests), seen by this character (see TalkingHeads)
DEFAULTS.talkingHeadRepeats = true
DEFAULTS.questTalkStyle = "parchment" -- or "bubble" (the game's chat bubble)
-- Where the bubble goes: "head" (over their nameplate), "fixed" (where you
-- drag it) or "opposite" (across the screen from where you clicked them).
DEFAULTS.questTalkPlace = "fixed"
DEFAULTS.questTalkShopFollow = true -- Opposite clicked: a shop window opened from the talk goes where the talk was
DEFAULTS.questTalkGameButton = true -- "Show the game's window" on the card
DEFAULTS.questTalkFade = true -- ours stay away while another addon has the conversation (QuestTalk's Competing)
DEFAULTS.questTalkStill = true -- Over the head: the quest camera holds still (no drift) while it's up
DEFAULTS.questTalkCamMove = "follow" -- Over the head, while the camera moves: "follow", "fade", "dim" or "wait" (see QuestTalk)
DEFAULTS.questTalkKeys = true         -- 1-0 pick, Space turns the page / first button
DEFAULTS.questTalkPadGame = true      -- gamepad mode: the game's own windows (they work with the controller), not ours
DEFAULTS.questTalkScale = 1
DEFAULTS.questTalkTopGap = 0.03       -- the bubble kept this share of the screen down from its top (and the bar)
DEFAULTS.questTalkLines = 7          -- the bubble's height, in lines of its words
DEFAULTS.questTalkCardSide = "below" -- the quest card beside the bubble: "below", "side" (Opposite clicked: its outer side, else the right), "right", "left" or "separate" (never beside it: its own spot)
DEFAULTS.questTalkCardSame = true    -- the card on the bubble's background
DEFAULTS.questTalkPortrait = true -- the NPC's portrait on the bubble's corner
DEFAULTS.questTalkListY = 0.46 -- the list's top edge up the screen, till it's dragged
DEFAULTS.duelPlates = true -- in CineMode, the nameplates of players dueling near you show, every duel (see Effects)
DEFAULTS.duelCC = true -- and crowd control on a duelist shows as an icon by their plate
DEFAULTS.duelInstants = true -- and the instant spells a duelist uses (no cast bar) pop up as icons by their plate
DEFAULTS.duelInstantNames = false -- and the newest one's name shows above it
DEFAULTS.duelHideOthers = true -- and none of that while you duel yourself
DEFAULTS.minimapHelper = true -- Minimap Glow Helper: the minimap button glows and lists the visions and camera in use (see MinimapButton)
DEFAULTS.handleCooldowns = true -- the Cooldown Manager page's master switch (off: left alone)
-- (The next four: what a bar's row on the Cooldown Manager page has until
-- it's set, db.cooldownRowSettings, 2026-11-19; their own boxes gone then.)
DEFAULTS.cooldownKeybinds = false -- its Show keybinds: each spell's key on its icon (Frames.lua)
DEFAULTS.cooldownFollowNumbers = true -- its icons' countdown numbers follow the game's Show Numbers for Cooldowns
DEFAULTS.cooldownShowNumbers = true -- with that off: its icons' countdown numbers shown (false: hidden)
DEFAULTS.cooldownSpellNotBuff = true -- its icons show the spell's cooldown, not a buff the game puts on them (Frames.lua)
DEFAULTS.cooldownStacks = true -- stack numbers on tracked buffs of known stacking spells, counted from casts (CooldownStacks.lua)
-- Its Flash switch (the Settings tab's Flash, the welcome window's Cooldown
-- Flash tile): off, no spell flashes, each one's own Flash kept for after.
DEFAULTS.cooldownFlash = true
-- Its Flash style, for every spell with Flash ticked: how long, and whether
-- the icon glows, grows and gets a colored border while it flashes.
DEFAULTS.cooldownFlashTime = 3
DEFAULTS.cooldownFlashGlow = true
DEFAULTS.cooldownFlashGrow = true
DEFAULTS.cooldownFlashBorder = false
DEFAULTS.cooldownFlashR, DEFAULTS.cooldownFlashG, DEFAULTS.cooldownFlashB = 1, 0.82, 0
-- The other pages' master switches likewise (see ns.HANDLE_SWITCHES): off,
-- CineMode leaves that part of the UI to the game.
DEFAULTS.handleFrames = true -- Standard Frames
DEFAULTS.visionsAll = true -- Visions > General's switch: off turns every Vision page off (ns.CascadeHub)
DEFAULTS.handleAddonFrames = true -- Advanced Frames
DEFAULTS.addonDefaultAlways = true -- its Default row's Always: addons installed later start left alone (ns.DefaultNewAddons)
DEFAULTS.smartFindBackground = true -- its Find frames tab: Smart Find now and then, while an addon is new to it (FrameGuess.lua)
DEFAULTS.handleGamepad = true
DEFAULTS.handleMinimap = true
DEFAULTS.handleQuests = true -- Quest tracker
DEFAULTS.handleBuffs = true -- Buffs/debuffs
DEFAULTS.handleChat = true
-- Chat bubbles page: gone 2026-12-26, the game's own two options decide. Unread, kept for the profiles that carry them.
DEFAULTS.handleBubbles = false
DEFAULTS.bubblesOffTop = true
DEFAULTS["tabOn:Bubble Style/page:2"] = true
-- Its grid: bubbles<Say|Yell|Party|NPC>OffAlways, and OffIn<where> (ns.EFFECT_OFF_WHERE),
-- ticked = no bubbles there. Say, Yell and Party are players'; NPC all NPCs'
-- speech. (Yell and NPC were never old settings: they only get their defaults
-- from here.)
for _, kind in ipairs({ "Say", "Yell", "Party", "NPC" }) do
	DEFAULTS["bubbles" .. kind .. "OffAlways"] = false
	for _, where in ipairs(ns.EFFECT_OFF_WHERE) do
		DEFAULTS["bubbles" .. kind .. "OffIn" .. where] = false
	end
end
-- Their look (Style > Chat Bubbles): gone 2026-12-27, the game's own. Unread too, kept the same way.
for key, value in pairs({ Style = false, Back = "game", BackR = 0.2, BackG = 0.12, BackB = 0.3, Alpha = 1, Edge = "general",
	EdgeSize = 1, EdgeR = 0, EdgeG = 0, EdgeB = 0, Tail = true, Font = "general", Outline = -1, TextScale = 1 }) do
	DEFAULTS["bubbles" .. key] = value
end
DEFAULTS["tabOn:Bubble Style/page:1"] = true
DEFAULTS.styleThemeReachBubbles, DEFAULTS.styleOwnKeptBubbles = true, ""
-- Graphics+ page (Graphics.lua): on, each setting ticked. Each slider's value
-- (graphicsPlus<name>) has no default: nil until it's moved, it changes
-- nothing, so on changes nothing either till then. Not in profiles.
DEFAULTS.graphicsPlus = true
for _, setting in ipairs(ns.GRAPHICS_PLUS) do
	DEFAULTS[setting.key .. "On"] = true
end
DEFAULTS.handleSwing = true -- Swing timer
-- The development copy (the CinematicDev folder), for features not ready to
-- ship: they show only there.
ns.isDev = ADDON_NAME == "CinematicDev"
-- Whether Forever's Character Models setting is on Standard Definition (its
-- Settings proxy is true then; not a CVar). nil on clients without it.
function ns.StandardModels()
	local ok, value = pcall(function()
		local setting = Settings.GetSetting("PROXY_CHARACTER_MODELS_TOGGLE")
		return setting and setting:GetValue()
	end)
	if ok and type(value) == "boolean" then return value end
end
-- The look of Cinematic's settings pages, "HD" (flat) or "SD" (the game's
-- own buttons and windows): CinematicDB.menuSkin, for the account, or Auto
-- (ns.AutoMenuSkin): HD on retail, as the Character Models setting is on
-- Forever, and SD on classic (Skin.lua).
function ns.AutoMenuSkin()
	if ns.isRetail then return "HD" end
	local standard = ns.StandardModels()
	if standard ~= nil then return standard and "SD" or "HD" end
	return "SD"
end
function ns.MenuSkin()
	local chosen = CinematicDB and CinematicDB.menuSkin
	if chosen == "HD" or chosen == "SD" then return chosen end
	return ns.AutoMenuSkin()
end
-- Heal Vision (CineMode page, HealVisionFrames.lua): the game's party and raid
-- frames show the tanks always, and everyone else only while hurt. Its row of
-- the Vision grid: healVision is Always, healVisionIn<where> (ns.VISION_WHERE:
-- the open world, capital cities included, dungeons and scenarios, raids, and
-- battlegrounds and arenas), healVisionInParty and healVisionInRaid (in one,
-- wherever you are; not healVisionInRaids, the place). All off to start with.
ns.VISION_WHERE = { "World", "Cities", "Dungeons", "Raids", "BGs" }
local VISION_PLACE = { city = "Cities", dungeon = "Dungeons", raid = "Raids", pvp = "BGs" }
DEFAULTS.healVision = false
-- (Damage and the rest, tanks, healers and pets: each kind has its health and opacity.)
DEFAULTS.healVisionMinAlpha = 0.25 -- how much of the members it hides still shows (0-1)
DEFAULTS.healVisionShowBelow = 0.8 -- members show below this much health (0-1; 1: any damage)
DEFAULTS.healVisionTankBelow = 0.95 -- tanks below this (1: always, full health too)
DEFAULTS.healVisionTankAlpha = 0.25
DEFAULTS.healVisionHealerBelow = 0.7 -- healers below this
DEFAULTS.healVisionHealerAlpha = 0.25
DEFAULTS.healVisionPetBelow = 0.35 -- and pets below this
DEFAULTS.healVisionPetAlpha = 0.25
-- How much health above each kind's line they fade in over, not switch at
-- once (0-1; 0: the old hard switch). Show below 80%, 10%: hidden from 90% up,
-- fully shown from 80% down, eased in between (HealVisionFrames.lua's curves).
DEFAULTS.healVisionFadeRange = 0.1
DEFAULTS.healVisionDeadAlpha = 0.25 -- the dead: always hidden, this much shows
DEFAULTS.healVisionOfflineAlpha = 0.25 -- and the offline
DEFAULTS.healVisionFarAlpha = 0.25 -- those more than 100 yards away (another zone...), whatever else: 1, off
DEFAULTS.healVisionTargetAlpha = 1 -- your target while hidden, if more than their kind's (1: always shown)
DEFAULTS.healVisionMouseoverAlpha = 0 -- the member under the mouse fades in to this, in fights too (0: off)
-- Ready check marks on the raid frames: shown on hidden members too (the
-- game's mark ignores the frame's fade), or off: faded with their member.
DEFAULTS.healVisionReadyCheck = true
-- Aura icons and the dispel glow on raid-style frames: shown on hidden
-- members too (faded by parts, HealVisionFrames.lua's KeepAuras), or off:
-- faded with their member. On for new installs and Reset; setups from
-- before keep it off (Migrations.lua's keepAurasOffV1, 2026-11-25).
DEFAULTS.healVisionKeepAuras = true
-- (2026-12-25, with the one-page redesign, all off to start with:)
DEFAULTS.healVisionYou = false -- you always show
DEFAULTS.healVisionCritical = false -- members below healVisionCriticalBelow glow red, hidden ones too
DEFAULTS.healVisionCriticalBelow = 0.35
DEFAULTS.healVisionCountHeals = false -- a member a heal being cast takes past their line hides at once
DEFAULTS.healVisionDispel = true -- so do members with a debuff you can dispel
DEFAULTS.healVisionAnyDebuff = false -- or with any debuff
-- The page's Tank, Healer and Damage tabs: while you're that role, with
-- healVisionOwn_<ROLE> on, these settings are its own, <key>_<ROLE>; off
-- (to start with), the Default tab's. ns.HealVisionSetting reads them. Each
-- role starts from its own values: the Default tab's but for HEAL_VISION_ROLE_STARTS.
ns.HEAL_VISION_ROLE_KEYS = { "healVisionTankBelow", "healVisionTankAlpha", "healVisionHealerBelow",
	"healVisionHealerAlpha", "healVisionShowBelow", "healVisionMinAlpha", "healVisionPetBelow",
	"healVisionPetAlpha", "healVisionTargetAlpha", "healVisionMouseoverAlpha", "healVisionDeadAlpha",
	"healVisionOfflineAlpha",
	"healVisionFarAlpha", "healVisionDispel", "healVisionAnyDebuff", "healVisionFadeRange", "healVisionReadyCheck",
	"healVisionKeepAuras", "healVisionYou", "healVisionCritical", "healVisionCriticalBelow", "healVisionCountHeals" }
ns.HEAL_VISION_ROLES = { "TANK", "HEALER", "DAMAGER" }
-- Its tabs, each a container (2026-11-17, the user's rule): off, Heal Vision
-- does nothing while it's the one your role goes by (a role on Default's
-- settings: Default's), and the Nameplates tab's settings are off. Since
-- 2026-11-19 the role tabs sit inside a Unit Frames tab (FRAMES: off, no
-- Heal Vision on frames; its plates go on), beside Nameplates. (The role
-- tabs and Nameplates kept their keys: players' switches carry over.)
ns.HEAL_VISION_TABS = { DEFAULT = "tabOn:Heal Vision:1", TANK = "tabOn:Heal Vision:2", HEALER = "tabOn:Heal Vision:3",
	DAMAGER = "tabOn:Heal Vision:4", PLATES = "tabOn:Heal Vision:5", FRAMES = "tabOn:Heal Vision:frames" }
for _, key in pairs(ns.HEAL_VISION_TABS) do DEFAULTS[key] = true end
-- (The Nameplates tab's switch is its on switch since 2026-11-20, the user's
-- call: off to start with, as its picker's Off was. Migrations.lua's
-- healVisionPlatesTabV1.)
DEFAULTS[ns.HEAL_VISION_TABS.PLATES] = false
-- Health fill (the Nameplates tab's tick, 2026-11-20, the user's call:
-- unticked to start, for everyone): names drawn grey past the unit's missing
-- health (PlateParts.lua's Fill). A new key: the old plateNameHealthFill is
-- still ticked in profiles from before 2026-11-19.
DEFAULTS.healVisionNameFill = false
local HEAL_VISION_ROLE_STARTS = {
	TANK = { healVisionTankBelow = 1, healVisionHealerBelow = 0.95, healVisionShowBelow = 0.95 },
	HEALER = { healVisionTankBelow = 1, healVisionHealerBelow = 0.95, healVisionShowBelow = 0.95 },
	DAMAGER = { healVisionTankBelow = 0.5, healVisionHealerBelow = 0.5, healVisionShowBelow = 0.35,
		healVisionPetBelow = 0.25 },
}
for _, role in ipairs(ns.HEAL_VISION_ROLES) do
	DEFAULTS["healVisionOwn_" .. role] = false
	for _, key in ipairs(ns.HEAL_VISION_ROLE_KEYS) do
		local start = HEAL_VISION_ROLE_STARTS[role][key]
		if start == nil then start = DEFAULTS[key] end
		DEFAULTS[key .. "_" .. role] = start
	end
end
do
	local HEAL_VISION_KEYS = { "healVision" }
	for _, column in ipairs({ "World", "Cities", "Dungeons", "Raids", "BGs", "Party", "Raid" }) do
		DEFAULTS["healVisionIn" .. column] = false
		HEAL_VISION_KEYS[#HEAL_VISION_KEYS + 1] = "healVisionIn" .. column
	end
	-- Its Combat and Target dropdowns, as the Standard Frames page's: on in
	-- fights (and, with healVisionCalm, for the Calm Timer after), and while
	-- you have an enemy targeted, or anything else.
	for _, key in ipairs({ "healVisionInCombat", "healVisionCalm", "healVisionTargetEnemy", "healVisionTargetFriendly" }) do
		DEFAULTS[key] = false
		HEAL_VISION_KEYS[#HEAL_VISION_KEYS + 1] = key
	end

	-- Your role ("TANK", "HEALER" or "DAMAGER"): your specialization's, or
	-- without one the one you picked in the group finder. nil when there's no telling.
	function ns.PlayerRole()
		if GetSpecialization and GetSpecializationRole then
			local spec = GetSpecialization()
			local role = spec and GetSpecializationRole(spec)
			if type(role) == "string" then return role end
		end
		if UnitGroupRolesAssigned then
			local role = UnitGroupRolesAssigned("player")
			if type(role) == "string" and role ~= "NONE" then return role end
		end
	end

	-- Whether Heal Vision is on where you are now (in a party or raid or not,
	-- a healer or not).
	-- (plates: for its nameplates, which the Unit Frames tab's switches don't
	-- touch: only the page, the rule and the place.)
	function ns.HealVisionHere(db, plates)
		db = db or ns.db
		if not db then return false end
		if not ns.Setting("handleHealVision") then return false end -- (its page's switch, and the Visions')
		-- (The game's frames only: off while an addon's own party and raid
		-- frames stand in for them, its Addon Conflicts row: EllesmereUI's.)
		if not plates and ns.FeatureYieldedTo and ns.FeatureYieldedTo("healVisionFrames") then return false end
		-- (The tab your role goes by off: its role's own, or Default's; or Unit Frames, over them.)
		local role = ns.PlayerRole()
		local tab = ns.HEAL_VISION_TABS[(role and db["healVisionOwn_" .. role]) and role or "DEFAULT"]
		if not plates and tab and not (ns.PageOn(tab) and ns.PageOn(ns.HEAL_VISION_TABS.FRAMES)) then return false end
		-- (Its rule, edited on its row, decides instead of its ticks. The
		-- plates have their own row, its Nameplates tab's; with no rule there,
		-- the Unit Frames row's ticks.)
		local facts = ns.RuleFactsNow and ns.RuleFactsNow()
		local rule = facts and ns.RuleShows(plates and ns.HEAL_VISION_PLATE_ROW or "healVision", facts)
		if rule ~= nil then return rule end
		if db.healVision or db["healVisionIn" .. (VISION_PLACE[ns.GetPlaceType()] or "World")] then return true end
		if facts then
			local fighting = facts.combat
			if (db.healVisionInCombat and fighting) or (db.healVisionCalm and facts.calm) then return true end
			if not fighting and ((db.healVisionTargetEnemy and facts.enemy)
				or (db.healVisionTargetFriendly and facts.friendly)) then
				return true
			end
		end
		if IsInRaid() then return db.healVisionInRaid end
		return IsInGroup() and db.healVisionInParty
	end

	-- A setting of ns.HEAL_VISION_ROLE_KEYS as it is now: your role's own,
	-- if its tab has "Use default settings" unticked, else the Default tab's.
	function ns.HealVisionSetting(key, db)
		db = db or ns.db
		if not db then return nil end
		local role = ns.PlayerRole()
		if role and db["healVisionOwn_" .. role] then
			local value = db[key .. "_" .. role]
			if value ~= nil then return value end
		end
		return db[key]
	end

	-- Whether any of its boxes is ticked, or its row has a rule (which decides
	-- instead of the ticks: none ticked then, its page's boxes stayed greyed).
	function ns.HealVisionAny(db)
		db = db or ns.db
		if not db then return false end
		if db == ns.db and ns.RuleTest and ns.RuleTest("healVision") then return true end
		for _, key in ipairs(HEAL_VISION_KEYS) do
			if db[key] then return true end
		end
		return false
	end

	-- Whether Heal Vision is set up to dim the party and raid frames: its page's
	-- switch (and the Visions'), its Unit Frames tab and the tab your role goes by
	-- on, no addon's frames standing in, and a box of its ticked or a rule. Not
	-- "this second" (ns.HealVisionHere reads the place and the fight): the Party &
	-- Raid cards' line about it, said when it does so at all. Ticks alone
	-- (ns.HealVisionAny) said so with its page switched off.
	-- Cost: a few setting reads, when the page is laid out.
	function ns.HealVisionFramesOn(db)
		db = db or ns.db
		if not db or not ns.Setting("handleHealVision") then return false end
		if ns.FeatureYieldedTo and ns.FeatureYieldedTo("healVisionFrames") then return false end
		local role = ns.PlayerRole()
		local tab = ns.HEAL_VISION_TABS[(role and db["healVisionOwn_" .. role]) and role or "DEFAULT"]
		if tab and not (ns.PageOn(tab) and ns.PageOn(ns.HEAL_VISION_TABS.FRAMES)) then return false end
		return ns.HealVisionAny(db)
	end
end

-- Swing timer page: the ranged bar on top (it and the main hand's trade
-- places), per class so one profile suits them all. Off for every class to
-- start with.
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE",
	"WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER" }) do
	DEFAULTS["swingRangedOnTop" .. class] = false
end
DEFAULTS.handleFishing = false -- right-click casting and the cast bar
-- The Nameplates grid's rows for particular units, over the kinds above (see
-- Effects): your target, your pet, and your party or raid's players and their
-- pets. Same columns as the kinds. Your target and group members (with their
-- pets) are kept up everywhere to start with.
-- Your target's plate row, the Target section's Nameplates: YourTarget (its
-- rule names kinds: the rules' enemyplayer, hostilenpc...).
-- ns.PLATE_TARGET_ROWS: the kinds your target can be, its rows before (for
-- the settings' upgrades).
ns.PLATE_TARGET_ROWS = { "MyEnemyPlayerTarget", "MyEnemyNPCTarget", "MyNeutralPlayerTarget", "MyNeutralNPCTarget",
	"MyFriendlyPlayerTarget", "MyFriendlyNPCTarget" }
-- YourMouseover: the Target section's Mouseover row, under Your target: the
-- unit under the mouse has its whole plate up while it's there (off to start).
-- NearbyEnemies: Enemies in, top of the enemy grid: hostile
-- NPCs' and enemy players' plates within plateNearYards of you (Frames'
-- ns.UnitWithinYards), whatever their kind's row
-- says. Only with a distance set since 2026-12-29 (the user: "Enemies, any
-- distance" said the same as Enemy players and Hostile NPCs on Always, and
-- hid what those two said): at Any those two are Always and it's off,
-- Migrations.lua's ns.NearbyIntoKinds and back, ns.KindsIntoNearby.
-- ServiceNPCs: Service NPCs, under Friendly NPCs in the friendly grid:
-- friendly and neutral NPCs whose title fits a kind ticked under this row
-- (its own plateService<kind> ticks, all off to start since fcbaade0),
-- whatever their kind's row says.
-- Off to start (2026-12-11).
ns.PLATE_UNIT_ROWS = { "MyPet", "GroupMembers", "GroupMinions", "YourTarget", "YourMouseover", "NearbyEnemies",
	"ServiceNPCs", "FriendsFighting" }
-- (FriendsFighting, Friendly players: Fighting, 2026-12-27. Not FightingFriends: Effects.lua's ListKeys goes by a
-- key's end, and would take its boxes for the Friends row's.)
-- Recent allies' and TRP3 players' plate rows (2026-12-15, mirroring the Names grid's):
-- off to start. Listed where the client has them (Recent Allies: WoW Forever;
-- TRP3 players: ns.TRP3_NAMES_ON, added in Effects.lua with the Names row).
if ns.RECENT_ALLIES_ON then ns.PLATE_UNIT_ROWS[#ns.PLATE_UNIT_ROWS + 1] = "RecentAllies" end
local defaultRows = { "TRP3Players" } -- (its default made here, its row listed in Effects.lua)
for _, row in ipairs(ns.PLATE_UNIT_ROWS) do defaultRows[#defaultRows + 1] = row end
for _, row in ipairs(defaultRows) do
	for _, prefix in ipairs({ "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup" }) do
		DEFAULTS[prefix .. row] = false
	end
	for _, suffix in ipairs(ns.PLATE_PLACES) do
		DEFAULTS["plateIn" .. suffix .. row] = false
	end
end
DEFAULTS.plateAlwaysYourTarget = true
ns.NEAR_YARDS = 30 -- (Smart rows' Within / Past too)
-- The distances to pick from (2026-12-25, Tools/plate-distance-ladder-plan.md):
-- those the game can measure, 5 being melee; 40 for enemies only.
ns.YARD_STEPS = { 5, 10, 15, 20, 30, 40 }
ns.FRIEND_YARDS_MAX = 30
-- The Distance line's Enemy: how far, one of the steps, or 0: any distance. (The start since 2026-12-27, the user: new
-- installs and Resets; it was 30, kept for players from before: Migrations.lua's enemyAnyDistanceV1.)
DEFAULTS.plateNearYards = 0
-- Show within, on the Friendly and Friendly NPCs tabs: past it their plates
-- and names fade out (Plates/PlateWithin.lua). 0: any distance.
DEFAULTS.plateWithinFriendly = 0
DEFAULTS.plateWithinNPCs = 0
-- Your target's name row, the Target section's Names: YourTarget, as its
-- plate's (its rule names kinds), the Names grid's Target row. See Effects.
ns.NAME_TARGET_ROWS = { "YourTarget" }
-- The Target section's Mouseover names row (YourMouseover, a Names group of
-- its own in Effects): the unit under the mouse shows its name while it's
-- there, whatever its kind's names row says. Off to start.
ns.NAME_MOUSE_ROWS = { "YourMouseover" }
DEFAULTS.plateAlwaysGroupMembers = true
DEFAULTS.plateAlwaysGroupMinions = true
-- The Plate parts grid's rows (see PlateParts): each part of the plates that
-- are up, with the same columns (keys plate<column>Part<part>). All shown
-- everywhere to start with, as the game has them.
ns.PLATE_PARTS = { "Health", "Name", "CastBar", "Buffs", "Debuffs", "RaidMarker", "Classification", "Level",
	"Threat", "Highlight", "Widgets" }
-- The Names grid's Raid marker row (see KeepRaidMarker in Effects), the same
-- columns: raid markers (skull, moon...) kept up over units as their plates
-- fade, or show their names alone (keys plate<column>PartMarker). Kept
-- everywhere to start with. (It was a grid of its own, friendly and enemy
-- markers apart: see the migration below.)
ns.PLATE_MARKER_PARTS = { "Marker" }
for _, list in ipairs({ ns.PLATE_PARTS, ns.PLATE_MARKER_PARTS }) do
	for _, part in ipairs(list) do
		for _, prefix in ipairs({ "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup" }) do
			DEFAULTS[prefix .. "Part" .. part] = prefix == "plateAlways"
		end
		for _, suffix in ipairs(ns.PLATE_PLACES) do
			DEFAULTS["plateIn" .. suffix .. "Part" .. part] = false
		end
	end
end
-- A kind's own Plate parts (a Friendly or Enemy grid's kind row, opened):
-- with plateOwnParts<kind> ticked its plates' parts go by rows of their own
-- (keys plate<column>Part<kind><part>), copied from the default rows as it's
-- ticked (ns.CopyDefaultPlateParts). Unticked, the default rows decide.
ns.PLATE_OWN_PART_KINDS = { "Friends", "FriendlyMinions", "FriendlyNPCs", "Enemies", "EnemyMinions", "EnemyNPCs",
	"EnemyMinor", "NeutralNPCs", "NeutralMinor" }
for _, kind in ipairs(ns.PLATE_OWN_PART_KINDS) do
	DEFAULTS["plateOwnParts" .. kind] = false
	for _, part in ipairs(ns.PLATE_PARTS) do
		for _, prefix in ipairs({ "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup" }) do
			DEFAULTS[prefix .. "Part" .. kind .. part] = prefix == "plateAlways"
		end
		for _, suffix in ipairs(ns.PLATE_PLACES) do
			DEFAULTS["plateIn" .. suffix .. "Part" .. kind .. part] = false
		end
	end
end
-- Gives a kind the default Plate parts rows' choices (ticks and rules), as
-- its Use custom parts is ticked, unless it has choices of its own from before.
function ns.CopyDefaultPlateParts(kind)
	local db = ns.db
	local rules = type(db.frameRules) == "table" and db.frameRules or nil
	local prefixes = { "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup",
		"plateTargetEnemy", "plateTargetFriendly", "plateInCities" }
	for _, suffix in ipairs(ns.PLATE_PLACES) do prefixes[#prefixes + 1] = "plateIn" .. suffix end
	for _, part in ipairs(ns.PLATE_PARTS) do
		if rules and rules["plate:Part" .. kind .. part] then return end
		for _, prefix in ipairs(prefixes) do
			local key = prefix .. "Part" .. kind .. part
			local start = DEFAULTS[key]
			if db[key] ~= nil and (db[key] and true or false) ~= (start and true or false) then return end
		end
	end
	for _, part in ipairs(ns.PLATE_PARTS) do
		for _, prefix in ipairs(prefixes) do
			db[prefix .. "Part" .. kind .. part] = db[prefix .. "Part" .. part]
		end
		if rules then rules["plate:Part" .. kind .. part] = rules["plate:Part" .. part] end
	end
end
-- The Unit Frames page's Unit frame parts (see Frames): a section per frame,
-- a Standard Frames row per part, its Always the setting
-- unitPart<frame><part> (frames: UNIT_PART_FRAMES). The focus and the targets
-- of target go as the target's section says until their "Same as target" is
-- unticked. All shown to start with, as the game has them. The hit text only
-- on your and your pet's portraits, the strip behind the name and the "Dead"
-- label only on the target's and focus's frames, the ring behind the level on yours, the target's
-- and the focus's (UNIT_PART_ONLY). (The cast bar: the
-- target's and focus's only, the frames that have one. The threat percent:
-- theirs too, and off to start with, as the game has it: FRAMES.ThreatNumbers.)
ns.UNIT_PART_FRAMES = { "Player", "Pet", "Target", "ToT", "Focus", "FocusToT" }
ns.UNIT_PARTS = { "Portrait", "Name", "NameBack", "Level", "LevelBack", "Health", "DeadText", "Power", "Numbers", "Art", "PvP", "Icons", "Auras", "CombatText",
	"Threat", "ThreatPercent", "CastBar" }
ns.UNIT_PART_ONLY = {
	CombatText = { Player = true, Pet = true },
	NameBack = { Target = true, Focus = true },
	DeadText = { Target = true, Focus = true },
	LevelBack = { Player = true, Target = true, Focus = true },
	ThreatPercent = { Target = true, Focus = true },
}
for _, part in ipairs(ns.UNIT_PARTS) do
	local only = ns.UNIT_PART_ONLY[part]
	for _, frame in ipairs(ns.UNIT_PART_FRAMES) do
		if not only or only[frame] then
			DEFAULTS["unitPart" .. frame .. part] = part ~= "ThreatPercent"
		end
	end
end
-- Pages of helpers, each ticked on its own, with an Enable Page switch
-- (handle<page>): off, none of the page's helpers work. ns.Setting reads one
-- of them as its page's switch leaves it.
DEFAULTS.handleHunter = false
DEFAULTS.handleDruid = false
DEFAULTS.handleAddonSupport = true -- Addons > General (only built with one of its addons loaded)
DEFAULTS.handleHealVision = true -- (read by ns.HealVisionHere; Quest Vision's switch is questVision)
local PAGE_SWITCH = {}
for page, keys in pairs({
	handleHunter = { "hunterRightClickShot", "hunterAmmoSort", "hunterQuiverFill", "petUnhappyShow" },
	-- Wheels' switch over each wheel's own (MarkerWheel.lua): one page since 2026-12-28.
	wheelsOn = { "wheelMasterOn", "wheelYoursOn", "wheelCameraOn", "wheelMenuOn", "wheelMarkerOn", "wheelWorldOn" },
	handleAddonSupport = { "questieMoveIcons", "eqolMoveIcons", "bbpMoveIcons" },
	duelPlates = { "duelCC", "duelInstants", "duelInstantNames", "duelHideOthers" }, -- Duel Vision's page
	-- The Cards page's rows (Cards.lua) and the time of day at login.
	cards = { "combatOnEnter", "combatOnLeave", "cardBossOn", "storyZoneCard", "storyZoneSubzones", "storyRecap",
		"timeOfDayMessage", "timeOfDayChange", "chatAttackAlert", "cardDuelOn", "cardDeathOn", "cardLevelUpOn",
		"cardDiscoverOn", "cardNewZoneOn", "cardDepartureOn", "cardArrivalOn", "cardBoatDockOn", "cardBoatDepartureOn", "cardBoatArrivalOn", "cardRestedOn", "cardSleepBagOn", "cardAchievementOn", "cardExploreOn", "cardAlmostOn", "cardStepOn",
		"cardReputationOn", "cardCollectOn",
		"cardProfessionOn", "cardPetAbilityOn", "cardQuestOn", "cardClearedOn", "cardRareOn", "cardBattlegroundOn", "cardStreakOn",
		"cardBossDownOn", "cardFelledOn", "cardRevivedOn", "cardCombatPvpOn", "cardQuestProgressOn", "cardErrorOn" },
	cameraModes = { "shoulderCam", "skyrideCam" }, -- Cameras > General's Enable Cameras: Shoulder Cam, Skyriding Cam
	-- Visions > General's Enable Visions over every Vision page's switch: a master,
	-- as Enable Style is (the user, 2026-11-25: it was a cascade that wrote the
	-- pages' switches, so one ticked back by hand or a profile ran with it off).
	visionsAll = { "handleHealVision", "damageVision", "lowHealth", "questVision", "rollWindow", "duelPlates",
		"deathScreen", "teleportVision", "emoteVision", "cards", "windGuide", "craftVision",
		"handleRangeHint", -- (Range Vision, 2026-12-02: Visions/RangeHint.lua)
		"rangeHintStyle", -- (its looks: on its own page, not Style's, since 2026-12-25. ns.StyleOn.)
		"damageVisionLook", -- (Damage Vision's too, since 2026-12-26)
		"questTalkStyled", "questItemStyle" }, -- (Quest Vision's: no switch of their own any more, Migrations.lua's questPageV1)
	visualEffects = { "letterboxPage", "tintPage", "weatherPage", "screenEffectsPage", "graphicsPlus", "musicInCinematic", -- (the Atmosphere hub's pages' switches)
		-- (These two looks: on their effect's own page, not Style's, since 2026-12-26. ns.StyleOn.)
		"letterboxStyle", "weatherStyle" },
	-- Style > General's Enable Style: the Style hub's pages' switches.
	-- (Only the game's own frames since 2026-12-25, the user: "if someone disables style it will break a lot of
	-- things they dont intend". Names, Zones and the Visions go by their own pages' switches. Name Style's only
	-- one over it is its feature's, LOOK_FEATURE. Fix card Tools/audits/2026-12-25-style-only-the-games-frames.md.)
	styleGeneral = { "ufStyle", "rfStyle", "abStyle", "prdStyle", "tooltipStyle", "handlePlateStyle",
		"plateCastStyle", "irStyle", "minimapStyle", "chatStyle", "combatTextStyle", "cdmStyle",
		-- (Audit 2026-11-25: Text on You too: off with Enable Style, as ns.StyleOn already read it.)
		"selfTextStyle",
		-- (And the Overrides tab: its master was set in Style's part, so lost with it left out. Audit 2026-11-25.)
		"styleOverrides" },
}) do
	for _, key in ipairs(keys) do PAGE_SWITCH[key] = page end
end
-- (keys put under master's switch, or taken off it: nil.)
function ns.SetPageMaster(keys, master)
	for _, key in ipairs(keys) do PAGE_SWITCH[key] = master end
end
-- (Heal Vision's tabs under its page's switch; its Nameplates tab's settings under that tab.)
for _, key in pairs(ns.HEAL_VISION_TABS) do PAGE_SWITCH[key] = "handleHealVision" end
PAGE_SWITCH.healVisionNameFill = ns.HEAL_VISION_TABS.PLATES -- (off with the tab, and the page)
-- (The role tabs inside Unit Frames: under its switch.)
for _, role in ipairs({ "DEFAULT", "TANK", "HEALER", "DAMAGER" }) do
	PAGE_SWITCH[ns.HEAL_VISION_TABS[role]] = ns.HEAL_VISION_TABS.FRAMES
end
-- (No Timers master switch, 2026-11-16: Cooldown Manager and Swing Timer are
-- tabs of the Timers icon, each with its own; Migrations.lua's step 16.)
-- Allow outside CineMode (CineMode page): a vision's switch -> its tick there.
-- Unticked, the vision works only while CineMode is on (2026-11-13). The
-- Camera and Audio groups too (2026-11-15): Shoulder Cam, Skyriding Cam, and
-- the Audio page's music.
local OUTSIDE_CINE = {
	handleHealVision = "outsideCineHeal", damageVision = "outsideCineDamage", lowHealth = "outsideCineVitals",
	questVision = "outsideCineQuest", rollWindow = "outsideCineRoll", teleportVision = "outsideCineTeleport",
	duelPlates = "outsideCineDuel", emoteVision = "outsideCineEmote", cards = "outsideCineCards",
	shoulderCam = "outsideCineShoulder", skyrideCam = "outsideCineSkyride", musicInCinematic = "outsideCineMusic",
	deathScreen = "outsideCineDeath", -- (Death Vision too, as every other Vision: the user, 2026-11-25. Audit 2026-11-25)
	handleRangeHint = "outsideCineRange", craftVision = "outsideCineCraft", -- (2026-12-25, a player: B172. Migrations.lua's rangeCraftCineV1)
}
for _, tick in pairs(OUTSIDE_CINE) do DEFAULTS[tick] = true end
-- (CineMode to start with, 2026-12-18, the user: "the 4 main triple options should be CineMode, new
-- installs/resets only": the Cameras and Visions headings' ticks. Migrations.lua headersCineV1 keeps
-- them on for players from before. Shoulder and Skyriding keep their own, on.)
ns.HEADER_TICKS = { "outsideCineCameras", "outsideCineHeal", "outsideCineDamage", "outsideCineVitals",
	"outsideCineQuest", "outsideCineRoll", "outsideCineTeleport", "outsideCineDuel", "outsideCineEmote",
	"outsideCineCards", "outsideCineDeath", "outsideCineRange", "outsideCineCraft" }
ns.OUTSIDE_CINE = OUTSIDE_CINE
-- And the Camera group's master tick (2026-11-15, on to start with): off, none
-- of Cinematic's cameras move the view while CineMode is off. A scene whose
-- CineMode tick is on still plays, bringing CineMode on with it.
for _, tick in ipairs(ns.HEADER_TICKS) do DEFAULTS[tick] = false end -- (Cameras' master tick and the twelve Visions')
DEFAULTS.outsideCineMusic = false -- (Audio too since 2026-12-26, the user. Migrations.lua's atmosphereStartV1)
local CAMERA_SWITCHES = { shoulderCam = true, skyrideCam = true, cameraControls = true }
local function OutsideBlocked(db, key)
	if ns.lastCinematic then return false end
	if CAMERA_SWITCHES[key] and db.outsideCineCameras == false then return true end
	local tick = OUTSIDE_CINE[key]
	return tick ~= nil and db[tick] == false
end
-- Whether the master tick holds a scene (its key on the Scenes page) back now:
-- off, CineMode off, and the scene doesn't bring CineMode on itself. (Started
-- by hand, from the wheel or a key: it plays anyway.)
-- (Its tick counts only with Start in CineMode off, 2026-12-25, the user: its row is hidden with it on,
-- ns.PlaceCineRow, and still let the camera play with CineMode out for now. But for a scene of yours that starts as
-- you travel, whose tick keeps CineMode on as you move: ns.TravelSceneCine. Tools/offline/cinerow.lua.)
function ns.SceneHeldToCine(key)
	local db = ns.db
	if not db or db.outsideCineCameras ~= false or ns.lastCinematic or key == nil or key == "Manual" then
		return false
	end
	if key == "Skyride" then return db.skyrideCine ~= true end
	if not (ns.TriggerSetting and ns.TriggerSetting(key, "cine") == true) then return true end
	return db.fadeUI ~= false and not (ns.SceneTravels and ns.SceneTravels(key))
end
-- The cameras whose own code can run with CineMode off, and the scene each
-- goes by (ns.CameraOffBesidesRows holds them back by it).
local OUTSIDE_CAM_SCENES = {
	flight = function() return { "Flight" } end, walk = function() return { "Walk" } end,
	run = function() return { "Run" } end, death = function() return { "Death" } end,
	quest = function() return { ns.QuestCamEvent and ns.QuestCamEvent() or "Quest" } end,
	chatcam = function()
		local scene = ns.ChatCamScene and ns.ChatCamScene()
		return scene and { scene } or { "Chat", "ChatNearby" }
	end,
}
local function CamHeldToCine(cam)
	local scenes = OUTSIDE_CAM_SCENES[cam]
	if not scenes or ns.lastCinematic or ns.db.outsideCineCameras ~= false then return false end
	for _, key in ipairs(scenes()) do
		if not ns.SceneHeldToCine(key) then return false end
	end
	return true
end
-- Visions left out (Visions General's Load Visions, Modules.lua): the switches
-- of every Vision page read as off, so code outside Visions that goes by them
-- (Heal Vision's plates, Quest Vision's icons, the death camera's screen...)
-- stops too. Their saved values are
-- kept: loaded again, it's all as it was.
local LEFT_OUT = {}
ns.LEFT_OUT_SWITCHES = LEFT_OUT
ns.ModuleLeftOut("visions", function()
	for _, key in ipairs({ "handleHealVision", "questVision", "rollWindow", "duelPlates", "damageVision",
		"emoteVision", "cards", "lowHealth", "teleportVision", "deathScreen", "handleRangeHint", "visionsAll" }) do -- (Enable Visions too: Audit 2026-11-25)
		LEFT_OUT[key] = true
	end
end)
-- (Style left out: Enable Style, so every Style page under it.)
ns.ModuleLeftOut("style", function() LEFT_OUT.styleGeneral = true end)
-- The Visions' looks (their Style pages' switches, and Card, Emote, Damage
-- Vision's and Quest talk's own, the switches their look rows go by
-- (ns.StyleRows: greyed by ns.StyleOn), read as looks): we make the Visions, so they keep their looks with
-- Style left out (the user, 2026-12-06: "we still need to style our visions
-- because we make them"), under Enable Visions. With Style loaded and Enable
-- Style off too since 2026-12-25 (OWN_LOOKS, below). Fix cards
-- Tools/audits/2026-12-06-vision-looks-without-style.md, 2026-12-25-style-only-the-games-frames.md.
-- The same for the Atmosphere effects' looks (Tint, Letterbox and Weather
-- Style): we draw the tint, the bars and the weather, so with Style left out
-- they're under the Atmosphere hub's Enable (the user, 2026-12-06: "i think
-- we have the same issue with tint"). Fix card
-- Tools/audits/2026-12-06-atmosphere-looks-without-style.md.
-- KEPT_LOOKS: each such switch -> the master it's under with Style left out.
local KEPT_LOOKS = {}
for _, key in ipairs({ "damageVisionLook", "lowHealthStyle", "questTalkStyled", "questItemStyle", "rollStyle",
	"emoteStyle", "visionsStyle", "rangeHintStyle", "emoteVision", "cards",
	"questTalk", "damageVision" }) do -- (qe379's shot: Quest Talk Style's rows greyed, by questTalk)
	KEPT_LOOKS[key] = "visionsAll"
end
for _, key in ipairs({ "tintStyle", "letterboxStyle", "weatherStyle" }) do KEPT_LOOKS[key] = "visualEffects" end
ns.KEPT_LOOKS = KEPT_LOOKS
-- The looks Enable Style held till 2026-12-25. Who had it off at that update keeps seeing what they saw
-- (styleOffOld, Migrations.lua's styleOwnLooksV1): these stay under it, till they turn Style on
-- (ns.StyleTurnedOn). Nothing of theirs is written over. With Style loaded they're under no switch but their own
-- (as with Enable Style on before), left out under KEPT_LOOKS' as before.
local OWN_LOOKS = { lowHealthStyle = true, rollStyle = true, emoteStyle = true, visionsStyle = true, tintStyle = true }
DEFAULTS.styleOffOld = false
-- Whether Enable Style, off, holds them still. (Style left out never did.)
local function StyleHoldsOwn(db)
	return db ~= nil and db.styleOffOld == true and db.styleGeneral == false and not LEFT_OUT.styleGeneral
end
ns.StyleHoldsOwn = StyleHoldsOwn
function ns.StyleTurnedOn()
	local db = ns.db
	if db and db.styleOffOld and db.styleGeneral then db.styleOffOld = false end
end
-- The switch a switch is under now. (Per step of ns.Setting's walk: two table
-- reads, no garbage.)
local function MasterOf(key, db)
	if OWN_LOOKS[key] then
		if LEFT_OUT.styleGeneral then return KEPT_LOOKS[key] end
		return StyleHoldsOwn(db) and "styleGeneral" or nil
	end
	return PAGE_SWITCH[key]
end
-- Whether Enable Style is over key, any level up: a look of the game's frames.
function ns.UnderStyle(key, db)
	db = db or ns.db
	local master, steps = MasterOf(key, db), 0
	while master and steps < 10 do
		if master == "styleGeneral" then return true end
		master, steps = MasterOf(master, db), steps + 1
	end
	return false
end
-- A look's second master, its feature's switch (the user, 2026-12-11: a look,
-- its feature's Style tab since 5a57ca8b, goes off with that feature too, not
-- only with Enable Style). Look's switch -> the feature's. A walk up the tree
-- asks it at each step: off with either. (Per step: one more table read, no garbage.)
-- (The Interface hub's looks only: the switch of the icon each is a tab of, its
-- first, Show, tab (Dev/Sweep.lua's TreeCheck roots). A list: off only with all
-- of them off (Raid Style: party and raid frames). Their sub-looks (Nameplate
-- Layout, Your Cast Bar...) by the walk through theirs. Left out: Combat Text's
-- and Text on You's (an icon of only looks, no feature switch over them), and
-- the Visions' and Atmosphere effects' looks (the user 2026-12-11, "Interface
-- looks only"): those draw nothing with their feature off anyway, and their own
-- code reads its values through its look (Vitals' theme: with Vitals off a
-- Reset wrote the default theme's look over the one picked, check.lua).)
local LOOK_FEATURE = {
	ufStyle = "showInUnits", prdStyle = "showInPrd", rfStyle = { "showInParty", "showInRaid" },
	abStyle = "showInBars", cdmStyle = "showInCooldowns",
	minimapStyle = "showInMinimap", chatStyle = "showInChat", tooltipStyle = "mouseover", handlePlateStyle = "handlePlates",
	plateNameStyle = "handleNames",
	-- (Not a look: Party & Raid's Show Advanced, the Party and Raid tabs' both, 2026-12-13.)
	handleGroupReveal = { "showInParty", "showInRaid" },
}
ns.LOOK_FEATURE = LOOK_FEATURE
-- (One feature switch: off, its own switch only. Not the switches over it: the
-- user, checkup 2026-12-11, "Feature's own switch only": with the HUD's
-- Standard Frames off every Interface look went back to the game's (813c496b).
-- Fix card Tools/audits/2026-12-11-look-feature-own-switch.md. Cost: no walk.)
local function OneHeld(db, feature, outside)
	if db[feature] == false or LEFT_OUT[feature] or outside and OutsideBlocked(db, feature) then return true end
	return false
end
-- Whether node's feature (LOOK_FEATURE) is off (its own switch).
-- (outside: Allow outside CineMode asked too, as ns.Setting does.)
local function FeatureHeld(db, node, outside)
	local feature = LOOK_FEATURE[node]
	if not feature then return false end
	if type(feature) == "string" then return OneHeld(db, feature, outside) end
	for i = 1, #feature do
		if not OneHeld(db, feature[i], outside) then return false end
	end
	return true
end
-- (Cameras left out: Enable Cameras, the Scenes page and the Special Cams.)
ns.ModuleLeftOut("cameras", function()
	for _, key in ipairs({ "cameraModes", "cameraScenes", "shoulderCam", "skyrideCam" }) do
		LEFT_OUT[key] = true
	end
end)
-- (Atmosphere left out: Enable Visual Effects and each of its pages, the
-- Letterbox's, Tint's, Graphics Boost's and Audio's, and their Style pages.)
-- (Quality of Life left out, 2026-12-05: its switches, so the parts
-- loaded either way read off: Center Panels and the windows kept over a
-- reload, pet happiness (Hunter), fishing
-- and login zoom (in the cameras' code), the wheels' and the keyboard map's.)
-- (Switched with no reload, Modules.lua's ns.LivePart: on, each reads as saved again.)
ns.LivePart("qol", function(on)
	for _, key in ipairs({ "dragEquipCharacter", "talentCalc", "ahDressUp", "centerPanels", "centerPanelsMiddle",
		"dragPanels", "chatCopyButton", "chatHistory", "chatHistoryTime", "chatKeepTab", "loginZoom",
		"reloadKeepWindows", "addonListAll", "xpLeft",
		"handleHunter", "handleDruid", "handleFishing", "keyboardMap", "wheelsOn", "wheelMasterOn", "wheelYoursOn", "wheelCameraOn", "wheelMenuOn", "wheelMarkerOn", "wheelWorldOn" }) do
		LEFT_OUT[key] = not on or nil
	end
end)
ns.ModuleLeftOut("atmosphere", function()
	for _, key in ipairs({ "visualEffects", "letterboxPage", "tintPage", "weatherPage", "screenEffectsPage", "graphicsPlus",
		"musicInCinematic", "letterboxStyle", "tintStyle", "weatherStyle", "depthOfField" }) do
		LEFT_OUT[key] = true
	end
end)
-- (A page's switch can be under another's: Duel Vision's ticks under its page's
-- switch, under Enable Visions.)
function ns.Setting(key)
	local db = ns.db
	if not db then return false end
	if LEFT_OUT[key] or OutsideBlocked(db, key) or FeatureHeld(db, key, true) then return false end
	local page, steps = MasterOf(key, db), 0
	while page and steps < 10 do -- (10 steps at most, as ns.MasterOff: a loop in the tree can't hang it. Audit 2026-11-25)
		if db[page] == false or LEFT_OUT[page] or OutsideBlocked(db, page) or FeatureHeld(db, page, true) then return false end
		page, steps = MasterOf(page, db), steps + 1
	end
	return db[key]
end
-- As ns.Setting, but not asking Allow outside CineMode: for the options
-- pages' greying (they're open out of CineMode).
function ns.PageSetting(key)
	local db = ns.db
	if not db then return false end
	if LEFT_OUT[key] or FeatureHeld(db, key) then return false end
	local page, steps = MasterOf(key, db), 0
	while page and steps < 10 do -- (capped too. Audit 2026-11-25)
		if db[page] == false or LEFT_OUT[page] or FeatureHeld(db, page) then return false end
		page, steps = MasterOf(page, db), steps + 1
	end
	return db[key]
end
-- CineMode just came on or went off: the visions held to it with
-- Allow outside CineMode put their frames and plates right. (force: one of
-- its ticks just changed.)
function ns.RefreshOutsideCine(force)
	local db = ns.db
	if not db then return end
	local any = force or false
	for _, tick in pairs(OUTSIDE_CINE) do
		if db[tick] == false then any = true break end
	end
	-- (The Cameras heading's tick holds the Shoulder Cam to CineMode too, ns.Setting; it's not one of
	-- OUTSIDE_CINE's. 2026-12-18, the Overview audit.)
	if db.outsideCineCameras == false then any = true end
	if not any then return end
	-- (The Shoulder Cam held by that gate isn't looking: its driver rests while it's off, so nothing woke it
	-- as CineMode came on (a reload, a calm) or the heading was picked Always. On a flip or a pick only; a
	-- look of its own that finds nothing to change. Tools/offline/shouldercinegate.lua.)
	if ns.ApplyShoulderCam then ns.Guard(ns.ApplyShoulderCam) end
	for _, name in ipairs({ "RefreshNameCVars", "ApplyHealVisionFrames", "ApplyHealVisionPlates", "RefreshPlateNameStyle",
		"RefreshTargetQuestIcon", "UpdateQuestGlow", "RefreshQuestItemButton", "RefreshRollWindow",
		"WakeQuestTalkLoops", -- (Quest Talk's loops, by Allow outside CineMode: Audit 2026-11-25)
		"MouseLookApply", -- (its right button and key armed as CineMode comes on: MouseLook.lua)
		"RangeHintOutside", "CraftVisionSync",
		"RefreshLowHealth" }) do -- (Vitals: asleep with secret health its edges stayed up. Audit 2026-11-25)
		if ns[name] then ns.Guard(ns[name]) end
	end
end
-- Watched rows (2026-12-03): a feature that only has work while its Show in
-- row is on (Cursor Hide's driver) runs nothing the rest of the time, and is
-- told when that changes: onChange(on) when read's answer differs from the
-- last (the first ask always). read(key, fresh): fresh, the rule facts were
-- just worked out (after ns.FramesWatch, every framesPass.WATCH in CineMode
-- out of fights, and after each whole frames pass: a rule word changing
-- brings one), so it may read its row (ns.RowOnNow) at no extra working
-- out; not fresh (the tick's second half, right after ns.lastCinematic is
-- set), only its own cheap gates (its switch, CineMode) and its last row
-- answer: a read there can work the shared facts out afresh, more work at
-- the second half's own times. While the frames rest (neither of those
-- runs), fresh from the second half every REST_SAFE.
-- (No table or closure per ask: the list is made once, at load.)
local rowWatchers = {}
function ns.WatchRow(key, read, onChange)
	rowWatchers[#rowWatchers + 1] = { key = key, read = read, onChange = onChange, on = nil }
end
function ns.CheckRowWatchers(fresh)
	for i = 1, #rowWatchers do
		local w = rowWatchers[i]
		local ok, on = pcall(w.read, w.key, fresh or false)
		on = ok and on and true or false
		if on ~= w.on then
			w.on = on
			ns.Guard(w.onChange, on)
		end
	end
end
-- (Tests: the last answer a watcher was told, nil before its first.)
function ns.RowWatcherOn(key)
	for i = 1, #rowWatchers do
		if rowWatchers[i].key == key then return rowWatchers[i].on end
	end
end
-- Whether a switch is held off by one it's under, any level up (2026-11-17:
-- the HUD's General over an icon's Show over that icon's other tabs).
function ns.MasterOff(key, db)
	db = db or ns.db
	if LEFT_OUT[key] then return true end -- (its own part left out too, as ns.Setting reads it. Audit 2026-11-25)
	if db and FeatureHeld(db, key) then return true end -- (a look: its feature's off)
	local master, steps = MasterOf(key, db), 0
	while master and steps < 10 do
		if db and db[master] == false or LEFT_OUT[master] then return true end
		if db and FeatureHeld(db, master) then return true end
		master, steps = MasterOf(master, db), steps + 1
	end
	return false
end
-- A texture faded across, from one alpha to another. (Here, not with the themes: Quest Vision's dialogue draws with it
-- while Style's unloaded too, 2026-12-26.)
function ns.ThemeGradient(texture, r, g, b, from, to)
	texture:SetColorTexture(1, 1, 1, 1)
	if texture.SetGradient and CreateColor then
		texture:SetGradient("HORIZONTAL", CreateColor(r, g, b, from), CreateColor(r, g, b, to))
	elseif texture.SetGradientAlpha then
		texture:SetGradientAlpha("HORIZONTAL", r, g, b, from, r, g, b, to)
	else
		texture:SetColorTexture(r, g, b, (from + to) / 2)
	end
end

-- Whether any look's feature went off or on since the last ask (the options'
-- Refresh, after each change there): a look's own code reads ns.StyleOn when it
-- refreshes, and Enable Style refreshes them all itself, but a feature's switch
-- (Action Bars' Show...) doesn't, so the options ask this and refresh the looks.
-- (Per settings change: ~20 short walks, no garbage. First asked as the
-- settings load, ADDON_LOADED below, to note how they start.)
local lookHeld = {}
function ns.LookFeaturesChanged()
	local db = ns.db
	if not db then return false end
	local changed = false
	for key in pairs(LOOK_FEATURE) do
		local held = FeatureHeld(db, key)
		if lookHeld[key] ~= held then
			lookHeld[key] = held
			changed = true
		end
	end
	return changed
end
-- Whether key (a look, or a setting under one) is held off by its feature's
-- switch rather than Enable Style: the options' "Off with ..." line says which.
function ns.FeatureHeldOff(key, db)
	db = db or ns.db
	if not db then return false end
	local node, steps = key, 0
	while node and steps < 10 do
		if FeatureHeld(db, node) then return true end
		node, steps = MasterOf(node, db), steps + 1
	end
	return false
end
-- Whether names over heads take Name Style's look (our own text on a plate
-- showing its name alone): the Style part loaded (Load Style: its themes are
-- there), its own switch (its default when unset), and the Names icon's switch
-- too. Not Enable Style since 2026-12-25 (the user: names must outlast it).
-- Otherwise the game's plate text. Another addon's own look (Addon Conflicts'
-- Theirs) stands it aside. Fix card
-- Tools/audits/2026-12-25-style-only-the-games-frames.md.
-- (Per name-only plate as it's laid out: a few table reads, no garbage.)
function ns.NameStyleOn(db)
	db = db or ns.db
	if not db then return false end
	if LEFT_OUT.styleGeneral then return false end
	local on = db.plateNameStyle
	if on == nil then on = DEFAULTS.plateNameStyle end
	if not on or ns.MasterOff("plateNameStyle", db) then return false end
	local names = db.handleNames
	if names == nil then names = DEFAULTS.handleNames end
	if not names or ns.MasterOff("handleNames", db) then return false end
	if db == ns.db and ns.StyleSwitchYielded and ns.StyleSwitchYielded("plateNameStyle") then return false end
	return true
end
-- The switch a setting's page is under, or nil (the options pages grey by it).
function ns.PageSwitchOf(key)
	return MasterOf(key, ns.db)
end
-- A Quest Vision tick as its Enable leaves it (off while another addon's own
-- version of it is on: ns.FeatureYieldedTo).
function ns.QuestVisionSetting(key)
	if ns.FeatureYieldedTo and ns.FeatureYieldedTo(key) then return false end
	-- (Quest Sense lights the object too, its own row on or not: QuestSense.lua.)
	if ns.questSensing and key == "questObjectGlow" then return true end
	if key == "questSense" and ns.questSenseParked then return false end
	return ns.Setting("questVision") and ns.Setting(key) or false
end
-- Whether the settings show one of Quest Vision's features kept only for who has it on (questObjectGlow, questItemButton,
-- questTalk): on now, or seen on since the last reload, so turning it off doesn't take its row away at once.
ns.questRowsSeen = {}
function ns.QuestRowShown(key)
	if ns.db and ns.db[key] == true then ns.questRowsSeen[key] = true end
	return ns.questRowsSeen[key] == true
end

-- Whether Quest Vision shows that of quest mobs now ("plate", "name", "mark",
-- "target" or "burst"), or with none given, any of the first three. All under the Marks row's
-- switch (questMobsMark); held to Quest Sense by Marks show only then. While that
-- lights them the mark shows, Marks on or not. (Asked per plate: a few table reads, no garbage.)
local QUEST_MOBS_SHOW = { plate = "questMobsPlate", name = "questMobsName", target = "targetQuestIcon", burst = "questMarkBurst" }
function ns.QuestMobsShow(what)
	local sensing = ns.questSensing
	if sensing and (what == nil or what == "mark") then return true end
	if not ns.QuestVisionSetting("questMobsMark") then return false end
	if not sensing and what ~= "burst" and ns.Setting("questSenseOnly") and ns.QuestVisionSetting("questSense") then return false end
	local mark = ns.Setting("questMarkLook") ~= "none"
	if what == "mark" then return mark end
	if what then return ns.QuestVisionSetting(QUEST_MOBS_SHOW[what]) and true or false end
	return mark or ns.QuestVisionSetting("questMobsPlate") or ns.QuestVisionSetting("questMobsName") or false
end
-- Whether the plates' own Quest Icon row may show (it starts ticked): under the Marks row's switch, and held to
-- Quest Sense as the marks are. (It kept them up with either: q3967, 2026-12-25. Once a plates' pass, no garbage.)
function ns.QuestIconRowOn()
	if not (ns.Setting("questVision") and ns.Setting("questMobsMark")) then return false end
	return ns.questSensing or not (ns.Setting("questSenseOnly") and ns.QuestVisionSetting("questSense")) or false
end
DEFAULTS.unitPartsFocusSame = true
DEFAULTS.unitPartsToTSame = true
DEFAULTS.unitPartsFocusToTSame = true
DEFAULTS.unitPartsFocusToT = true -- the focus's target of target frame shows at all
-- Raid-style party frames go by the raid frames' rows (Standard Frames page)
DEFAULTS.raidStylePartySame = true
-- The key names on the action bar buttons hidden (Standard Frames page,
-- Action bars tab; Frames.lua's ns.ApplyHideKeybinds)
DEFAULTS.hideKeybinds = false
DEFAULTS.hideMacroText = false -- (and the macro names on them)
-- The game's breath, fatigue and Feign Death bars (Standard Frames page,
-- Trackers tab; MirrorTimerStyle.lua): hidden always, their words hidden,
-- their fill ("game" or a Style texture), their words' font and size.
DEFAULTS.mirrorHide = false
DEFAULTS.mirrorHideText = false
DEFAULTS.mirrorTexture = "game"
DEFAULTS.mirrorFont = "game"
DEFAULTS.mirrorTextScale = 1
-- And rows of our own: a class icon by friendly and by enemy players' health
-- bars (as Duel Vision shows), and a role icon by group members' (tank,
-- healer, damage), and a quest icon by quest mobs' (see QuestMobs), and an
-- arrow over your target's. Off everywhere to start with, except enemy class
-- icons, tank and healer role icons and quest icons: shown always.
ns.PLATE_CLASS_PARTS = { "ClassFriendly", "ClassEnemy" }
ns.PLATE_ROLE_PARTS = { "RoleTank", "RoleHealer", "RoleDamager" }
ns.PLATE_ICON_PARTS = { "ClassFriendly", "ClassEnemy", "RoleTank", "RoleHealer", "RoleDamager", "QuestIcon",
	"TargetArrow" }
ns.PLATE_ICONS_ALWAYS = { "ClassEnemy", "RoleTank", "RoleHealer", "QuestIcon" }
for _, part in ipairs(ns.PLATE_ICON_PARTS) do
	for _, prefix in ipairs({ "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup" }) do
		DEFAULTS[prefix .. "Part" .. part] = false
	end
	for _, suffix in ipairs(ns.PLATE_PLACES) do
		DEFAULTS["plateIn" .. suffix .. "Part" .. part] = false
	end
end
for _, part in ipairs(ns.PLATE_ICONS_ALWAYS) do
	DEFAULTS["plateAlwaysPart" .. part] = true
end
-- Names likewise (the groups are in Effects): kept up in fights, and in each place.
for _, key in ipairs({ "Self", "HostileNPCs", "NeutralNPCs", "FriendlyNPCs", "ServiceNPCs", "Critters", "Friends",
	"GroupMembers", "GroupMinions", "RecentAllies", "TRP3Players", "FriendsFighting", "FriendlyMinions", "Enemies",
	"EnemyMinions", "Guild", "AllNames" }) do
	DEFAULTS["nameCombat" .. key], DEFAULTS["nameCombatPvP" .. key] = false, false
	for _, suffix in ipairs(ns.PLATE_PLACES) do
		DEFAULTS["nameIn" .. suffix .. key] = false
	end
end
for _, key in ipairs({ ns.NAME_TARGET_ROWS[1], ns.NAME_MOUSE_ROWS[1] }) do
	for _, prefix in ipairs({ "nameAlways", "nameGroup", "nameCombat", "nameCombatPvP", "nameKeep" }) do
		DEFAULTS[prefix .. key] = false
	end
	for _, suffix in ipairs(ns.PLATE_PLACES) do
		DEFAULTS["nameIn" .. suffix .. key] = false
	end
end
-- The Names grid's Service NPCs row: which NPCs it keeps, by the title under
-- their names (ns.SERVICE_KINDS in PlateGuild.lua: Vendors, Repair...; Other
-- any other title), and whether it shows their names and titles ("name") or
-- just the titles, in the names' place ("title").
-- All on by default but Other titles and Quest givers. (Flight masters, Innkeepers, Bankers and Stable
-- masters since 2026-12-25: those from before keep them off, Migrations.lua's ns.ServiceKindsKeepOld.)
DEFAULTS.nameServiceShow = "title"
DEFAULTS.nameServiceBrackets = false -- the < > round NPC titles under names
DEFAULTS.nameServiceBracketsWithName = true -- ...kept while the NPC's name shows over its title
-- Trainers: another class's trainer (<Hunter Trainer>) left out.
DEFAULTS.nameServiceClassOnly = true
-- Past 28 yards the game's out-of-sight dim can't be trusted (it dims units in
-- plain view too), so names stay up there, showing through walls. This is how
-- much (0 to 100) of a far Service NPCs name still shows while its plate is
-- dimmed (PlateParts' far watch): 0 hides it, 100 leaves it as before.
DEFAULTS.nameServiceFarDim = 0
-- Each kind's icon in place of titles (PlateGuild's SERVICE_ICONS); Other's
-- names instead.
DEFAULTS.nameServiceIcons = false
DEFAULTS.nameServiceIconScale = 1 -- (their size, 0.5 to 2)
for _, kind in ipairs({ "Vendor", "Repair", "Trainer", "Profession", "Flight", "Inn", "Bank", "Stable" }) do
	DEFAULTS["nameService" .. kind] = true
end
DEFAULTS.nameServiceOther, DEFAULTS.nameServiceQuest = false, false
-- Quest givers by Questie's "!" and "?" rather than the game's quest cursor.
DEFAULTS.nameServiceQuestie = false
-- The Nameplates grid's Service NPCs row has Kinds of its own, the same list
-- (plateService<kind>, plateServiceClassOnly, plateServiceQuestie: the user
-- chose own ticks, 2026-12-11), so a vendor's title can show by Names with
-- no plate. Every kind starts unticked, a setup's Names ticks not copied:
-- titles show by Names, plates only for the kinds a player ticks (the user,
-- 2026-12-11).
DEFAULTS.plateServiceClassOnly = true
for _, kind in ipairs({ "Vendor", "Repair", "Trainer", "Profession", "Flight", "Inn", "Bank", "Stable", "Other",
	"Quest" }) do
	DEFAULTS["plateService" .. kind] = false
end
DEFAULTS.plateServiceQuestie = false
DEFAULTS.nameInPvPEnemies = true
DEFAULTS.nameInPvPEnemyMinions = true
DEFAULTS.nameInBGsEnemies = true
DEFAULTS.nameInBGsEnemyMinions = true
-- Both grids' Grouped column: the row stays up in a party or raid, in fights
-- and out, whatever its other boxes say. None by default since 2026-11-12
-- (friendly players and their minions had it: every stranger's plate up in a
-- party; the Group members rows cover your own group). Their Always column
-- likewise, everywhere (just Service NPCs' and group members' names by default).
for _, kind in ipairs(ns.PLATE_KINDS) do
	DEFAULTS["plateGroup" .. kind] = false
	DEFAULTS["plateAlways" .. kind] = false
end
-- (But enemy players' and hostile NPCs' nameplates, 2026-12-29: what the nearby enemies' line did at any distance, moved to
-- them. plateNearWas...: that Always is the line's: it goes back to it as a distance is picked, and doesn't leave the
-- game's own names on past nameplate range, as the line never did: ns.plates.NamesOnPlates.)
DEFAULTS.plateAlwaysEnemies, DEFAULTS.plateAlwaysEnemyNPCs = true, true
DEFAULTS.plateNearWasPlayers, DEFAULTS.plateNearWasMobs = true, true
for _, key in ipairs({ "Self", "HostileNPCs", "NeutralNPCs", "FriendlyNPCs", "ServiceNPCs", "Critters", "Friends",
	"GroupMembers", "GroupMinions", "RecentAllies", "TRP3Players", "FriendsFighting", "FriendlyMinions", "Enemies",
	"EnemyMinions", "Guild", "AllNames" }) do
	DEFAULTS["nameGroup" .. key] = false
	DEFAULTS["nameAlways" .. key] = false
end
-- The All names row (2026-11-24): every Names row shows only where it does
-- (Effects.lua's NameKeptHere). Always, so nothing changes till it's edited.
DEFAULTS.nameAlwaysAllNames = true
-- Enemy players' names up always (2026-12-27, the user: new installs and Resets; before, while you're PvP flagged and in
-- battlegrounds, kept for players from before: Migrations.lua's enemyNamesAlwaysV1). One with no PvP flag has no nameplate, only this.
DEFAULTS.nameAlwaysEnemies = true
-- Service NPCs' titles (Repair Vendor, Innkeeper...) up always, in every profile.
-- Your target's name (Target: Names) up always, in every profile (2026-12-15;
-- before, only Cinema and Shoulder Cam had it: Migrations.lua targetNameDefaultV1).
DEFAULTS.nameAlwaysYourTarget = true
DEFAULTS.nameAlwaysServiceNPCs = true
-- The players you're grouped with: their names up always, on their plates.
DEFAULTS.nameAlwaysGroupMembers = true
-- Recent allies (WoW Forever's list): their names up always, on their plates,
-- in the game's light blue for them (Name Style's row). 2026-12-03.
DEFAULTS.nameAlwaysRecentAllies = true
-- Both grids' Target dropdown: the row stays up out of fights while you have
-- an enemy targeted (plateTargetEnemy<row>, nameTargetEnemy<row>), or anything
-- else (...Friendly), as the Standard Frames page's Target columns. Off for
-- every row (each has a plateAlways or nameAlways by now).
do
	local rows = {}
	for key in pairs(DEFAULTS) do
		local plate, name = key:match("^plateAlways(.+)"), key:match("^nameAlways(.+)")
		if plate then rows[#rows + 1] = "plateTarget%s" .. plate end
		if name then rows[#rows + 1] = "nameTarget%s" .. name end
	end
	for _, row in ipairs(rows) do
		DEFAULTS[row:format("Enemy")], DEFAULTS[row:format("Friendly")] = false, false
	end
end
-- Both grids' Cities (capital cities, apart from the open world now:
-- plateInCities<row>, nameInCities<row>): as the row's open world to start with.
do
	local cities = {}
	for key, value in pairs(DEFAULTS) do
		local plate, name = key:match("^plateCinematic(.+)"), key:match("^nameKeep(.+)")
		if plate then cities["plateInCities" .. plate] = value end
		if name then cities["nameInCities" .. name] = value end
	end
	for key, value in pairs(cities) do DEFAULTS[key] = value end
end
-- The grids that turned things off (Chat bubbles' Hide in, Tooltips' Hide
-- tooltips, Visual Effects' and Camera Modes' Turn off in, Audio's Stop
-- Music) are Show in rows now, as the frames tables' (GridRows.lua): each a
-- key in the frames tables' lists, on where ns.RowOnNow says, with an Always
-- of its own. Their old settings (offAlways, the places, in combat, outside
-- camera modes) go over by ns.ConvertOffGrids: as ticks where they can be,
-- else a rule; and their defaults are worked out the same way from the old
-- defaults (kept in OLD_GRID_DEFAULTS: they're settings no more).
-- calm: off in combat meant till the Calm Timer had run out too (Out of
-- combat alone; without, Out of combat and Calm Timer). music: its places
-- were its own (Cities, Dungeons, Raids, PvP).
ns.LIST_DEFAULTS = {}
for _, list in ipairs({ "combatShow", "calmShow", "quietShow", "camShow", "worldShow", "cityShow",
	"bgShow", "instanceShow", "groupShow", "enemyShow", "friendlyShow" }) do
	ns.LIST_DEFAULTS[list] = {}
end
-- Rows' own rules to start from (row key -> rule text): in every profile's
-- base unless its modules give the row one (Profiles.lua's WithRuleDefaults),
-- so Reset page, a profile's reset and Reset Settings put them back.
ns.RULE_DEFAULTS = {}
-- Smart Style's Fade non elite (the Normal NPC row, unticked to start with):
-- while an elite's within 40 yards, in fights. (Players from before: theirs
-- pinned "", Migrations.lua's SmartRowsOldForOld.)
ns.RULE_DEFAULTS.npcWhen = "combat and elite40"
-- The Names grid's Service NPCs row: titles up whenever no camera plays.
ns.RULE_DEFAULTS["name:ServiceNPCs"] = "not camera"
-- The damaged gear figure's row (2026-12-10, Frames.lua's durability): the
-- game shows it only while gear needs repair, so up then, but in camera
-- modes (the old Damaged gear and Hide in camera modes switches' start).
ns.RULE_DEFAULTS.durability = "not camera"
-- Heal Vision: two Show in rows (2026-11-20, the user's call), one per tab.
-- Unit Frames: dungeons and raids, not while you're dead (no healing to
-- aim). Out in the world it faded healthy party members' frames, which
-- players took for a bug (v2.1.17 to v2.1.20, Migrations.lua's
-- healVisionTwoRulesV1). Nameplates: everywhere but cities (crowds: every
-- friendly player's plate), and its tab starts switched off.
ns.HEAL_VISION_PLATE_ROW = "healVisionNameplates"
ns.RULE_DEFAULTS.healVision = "(dungeon or raid) and not dead"
ns.RULE_DEFAULTS[ns.HEAL_VISION_PLATE_ROW] = "not (city and not taxi) and not dead"
-- The Visual Effects page's Glow and Haze (2026-11-23, the user: "just call it
-- glow and make the default show in only in Inns, same thing with camera
-- haze"): where they showed before they had rows, now rules you can change.
-- (The Glow's "inn and indoors" before 2026-12-26, the user: "the default CQL should just be inn". Players from
-- before keep it: Migrations.lua's atmosphereStartV1.)
ns.RULE_DEFAULTS["effect:inn"] = "inn"
ns.RULE_DEFAULTS["effect:haze"] = "camera"
-- The Weather page's screen effects (WeatherFX.lua): with their weather.
ns.RULE_DEFAULTS["effect:frost"] = "snow"
ns.RULE_DEFAULTS["effect:rainlens"] = "rain"
ns.RULE_DEFAULTS["effect:lightning"] = "storm"
ns.RULE_DEFAULTS["effect:density"] = "weather"
-- The Revived card's Show in row (2026-12-16, the user): not in a fight, and
-- not in a battleground or arena (bg is both): a battle res or a spirit
-- healer's mid-match was a card over the action. New installs only: players
-- from before keep it unset, Migrations.lua's revivedRuleOldV1.
ns.RULE_DEFAULTS["card:revived"] = "nocombat and not bg"
do
	local OFF_GRID_ROWS, OLD_GRID_DEFAULTS = {}, {}

	-- (An old setting's default; for an effect's switch, still a setting, its own.)
	local SetUp
	function ns.OldGridDefault(key)
		SetUp()
		local value = OLD_GRID_DEFAULTS[key]
		if value == nil then value = DEFAULTS[key] end
		return value
	end

	-- Each place's list and rule word.
	local PLACE_LIST = { World = "worldShow", Cities = "cityShow", Instances = "instanceShow", BGs = "bgShow" }
	local PLACE_WORD = { World = "world", Cities = "city", Instances = "instance", BGs = "bg" }
	local ROW_LISTS = { "worldShow", "cityShow", "instanceShow", "bgShow", "quietShow", "camShow" }

	-- A row's old settings (Old(key): true or false) as its new ones: always,
	-- lists (list -> true or false) and a rule, when ticks can't say it.
	local function ConvertRow(row, Old)
		local result = { lists = {} }
		for _, list in ipairs(ROW_LISTS) do result.lists[list] = false end
		result.lists.calmShow = false
		if (row.offAlways and Old(row.offAlways)) or (row.switch and not Old(row.switch)) then
			result.always = false
			return result
		end
		-- Where it shows: the places not off, as words; ticks unless a word isn't one.
		local words, anyOff, needsRule = {}, false, false
		if row.music then
			local off = {}
			for _, where in ipairs({ "Cities", "Dungeons", "Raids", "PvP" }) do off[where] = Old("musicOffIn" .. where) end
			anyOff = off.Cities or off.Dungeons or off.Raids or off.PvP
			-- (PvP: flagged anywhere but dungeons and raids, and battlegrounds and arenas.)
			words[#words + 1] = { "World", off.PvP and "(world and not flagged)" or "world" }
			if not off.Cities then words[#words + 1] = { "Cities", off.PvP and "(city and not flagged)" or "city" } end
			if not off.PvP then words[#words + 1] = { "BGs", "bg" } end
			if off.Dungeons == off.Raids then
				if not off.Dungeons then words[#words + 1] = { "Instances", "instance" } end
			else
				words[#words + 1] = { nil, off.Dungeons and "raid" or "dungeon" }
				needsRule = true
			end
			needsRule = needsRule or off.PvP
		elseif row.places then
			for _, where in ipairs(ns.CAMERA_OFF_WHERE) do
				if Old(row.places[where]) then
					anyOff = true
				else
					words[#words + 1] = { where, PLACE_WORD[where] }
				end
			end
		end
		local combat = row.offCombat and Old(row.offCombat)
		local cams = row.onlyCams and Old(row.onlyCams)
		if not anyOff and not combat and not cams then
			result.always = true
			return result
		end
		result.always = false
		-- The ticks (all of them, under a rule too: what Reset to grid leaves).
		if anyOff then
			for _, word in ipairs(words) do
				if word[1] then result.lists[PLACE_LIST[word[1]]] = true end
			end
		end
		result.lists.quietShow = combat or false
		-- (Off just for the fight, back as it ends: the Calm Timer as well.)
		result.lists.calmShow = combat and not row.calm or false
		result.lists.camShow = cams or false
		-- One of them, in words the dropdowns hold: just the ticks. More: a rule.
		local parts = (anyOff and 1 or 0) + (combat and 1 or 0) + (cams and 1 or 0)
		if parts > 1 or needsRule then
			local terms = {}
			if anyOff then
				local list = {}
				for _, word in ipairs(words) do list[#list + 1] = word[2] end
				terms[#terms + 1] = #list == 0 and "never" or #list == 1 and list[1] or "(" .. table.concat(list, " or ") .. ")"
			end
			if combat then terms[#terms + 1] = row.calm and "nocombat" or "(nocombat or calm)" end
			if cams then terms[#terms + 1] = "camera" end
			result.rule = table.concat(terms, " and ")
		end
		return result
	end

	-- Made the first time they're needed (as the settings load): by then every
	-- file's added its own (the Chat camera, ChatCam.lua).
	local setUp
	function SetUp()
		if setUp then return end
		setUp = true
		do
			local function Places(prefix)
				local places = {}
				for _, where in ipairs(ns.CAMERA_OFF_WHERE) do places[where] = prefix .. where end
				return places
			end
			for _, kind in ipairs({ "Say", "Yell", "Party", "NPC" }) do
				OFF_GRID_ROWS[#OFF_GRID_ROWS + 1] = { key = "bubble:" .. kind, always = "bubbles" .. kind .. "Always",
					offAlways = "bubbles" .. kind .. "OffAlways", places = Places("bubbles" .. kind .. "OffIn") }
			end
			-- (One row for every tooltip now: its rule tells them apart by kind,
			-- the words tipenemy and the rest. Everything else's settings were
			-- the ones for most tooltips.)
			OFF_GRID_ROWS[#OFF_GRID_ROWS + 1] = { key = "tooltip:All", always = "tooltipAlways",
				offAlways = "tooltipHideElse", offCombat = "tooltipHideCombatElse" }
			-- (The letterbox, vignette and weather: off altogether by their own
			-- switches, which stay, kept on while their rows show anywhere.)
			-- (And the inn glow's and haze's rows, 2026-11-23: their switches as their sliders' Off had them.)
			local SWITCHES = { letterbox = "letterbox", vignette = "vignette", weather = "weatherTint", inn = "innGlow",
				haze = "depthOfField", frost = "weatherFrost", rainlens = "weatherRainLens",
				lightning = "weatherLightning", density = "weatherDensityOn" }
			for _, effect in ipairs(ns.EFFECT_GRID) do
				OFF_GRID_ROWS[#OFF_GRID_ROWS + 1] = { key = "effect:" .. effect, always = effect .. "Always",
					offAlways = effect .. "OffAlways", switch = SWITCHES[effect], places = Places(effect .. "OffIn"),
					offCombat = effect .. "OffInCombat", onlyCams = effect .. "OnlyInCameras", calm = true }
			end
			ns.EFFECT_SWITCHES = SWITCHES
			OFF_GRID_ROWS[#OFF_GRID_ROWS + 1] = { key = "music", always = "musicAlways", music = true,
				offCombat = "musicOffInCombat", calm = true }
			for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
				OFF_GRID_ROWS[#OFF_GRID_ROWS + 1] = { key = "cam:" .. cam[1], always = "camAlways" .. cam[1],
					places = Places(cam[1] .. "OffIn") }
			end
			for _, row in ipairs(OFF_GRID_ROWS) do
				row.old = {}
				for _, field in ipairs({ "offAlways", "offCombat", "onlyCams" }) do
					if row[field] then row.old[#row.old + 1] = row[field] end
				end
				for _, key in pairs(row.places or {}) do row.old[#row.old + 1] = key end
				if row.music then
					for _, where in ipairs({ "Cities", "Dungeons", "Raids", "PvP" }) do row.old[#row.old + 1] = "musicOffIn" .. where end
				end
			end
		end
		ns.OFF_GRID_ROWS = OFF_GRID_ROWS
		-- The old settings' defaults, out of DEFAULTS (not settings now).
		for _, row in ipairs(OFF_GRID_ROWS) do
			for _, key in ipairs(row.old) do
				OLD_GRID_DEFAULTS[key] = DEFAULTS[key]
				DEFAULTS[key] = nil
			end
		end
		-- (The letterbox's switch started off from 2026-12-18; its Show in row still starts as the
		-- old default had it: shown. Left at the switch's, ConvertRow made the row "nowhere".)
		OLD_GRID_DEFAULTS.letterbox = true
		-- (And the weather's two, not settings since weatherRowsV1.)
		OLD_GRID_DEFAULTS.weatherTint, OLD_GRID_DEFAULTS.weatherDensityOn = true, true
		-- The defaults: the old defaults, gone over.
		for _, row in ipairs(OFF_GRID_ROWS) do
			local result = ConvertRow(row, function(key) return ns.OldGridDefault(key) and true or false end)
			DEFAULTS[row.always] = result.always
			for list, value in pairs(result.lists) do ns.LIST_DEFAULTS[list][row.key] = value end
			-- (The vignette's row: nowhere to start with, as its switch. 2026-11-23.)
			if row.key == "effect:vignette" then
				DEFAULTS[row.always] = false
				for _, list in pairs(ns.LIST_DEFAULTS) do list[row.key] = nil end
			end
			if result.rule then
				-- (No default needs a rule: if one did, its ticks would stand in for it.)
				geterrorhandler()("Cinematic: " .. row.key .. "'s default would need a rule: " .. result.rule)
			end
		end

	end
	ns.SetUpOffGrids = SetUp

	-- Goes over t's old grid settings (each row that has one, or every row with
	-- opts.all), writing its new ones into t and taking the old out. fallback(key):
	-- an old setting t hasn't (a built-in's, or the default). opts.listBase: the
	-- lists a list t hasn't yet starts from (a saved profile's: its built-in's);
	-- opts.compare: new settings the same as these aren't written (they're the
	-- profile's own already); opts.switches: an effect switched off counts as an
	-- old setting too (a saved profile's: the live ones keep their switches).
	function ns.ConvertOffGrids(t, fallback, opts)
		SetUp()
		opts = opts or {}
		local function List(name)
			local list = t[name]
			if type(list) ~= "table" or rawequal(list, DEFAULTS[name]) then
				local from = type(list) == "table" and list or (opts.listBase and opts.listBase[name])
				list = {}
				for key, value in pairs(type(from) == "table" and from or {}) do list[key] = value end
				t[name] = list
			end
			return list
		end
		for _, row in ipairs(OFF_GRID_ROWS) do
			local present = opts.all or (opts.switches and row.switch and t[row.switch] == false)
			for _, key in ipairs(row.old) do
				if t[key] ~= nil then present = true end
			end
			if present then
				local result = ConvertRow(row, function(key)
					local value = t[key]
					if value == nil then value = fallback(key) end
					return value and true or false
				end)
				t[row.always] = result.always
				if opts.compare and opts.compare[row.always] == result.always then t[row.always] = nil end
				for list, value in pairs(result.lists) do List(list)[row.key] = value end
				if result.rule then
					List("frameRules")[row.key] = result.rule
				elseif type(t.frameRules) == "table" then
					t.frameRules[row.key] = nil
				end
			end
			for _, key in ipairs(row.old) do t[key] = nil end
		end
	end
end
-- Slow zoom settings likewise: idleZoom* for standing still, taxiZoom* for
-- flights, with the flight defaults copying the standing-still ones.
local ZOOM_PROFILE_KEYS = { "Distance", "In", "Time", "Pause", "Random", "Ease", "PastMax" }
for key, value in pairs({
	Distance = 4, In = 3, Time = 10, Pause = 4, Random = true, Ease = 0.5, PastMax = true,
}) do
	DEFAULTS["walkZoom" .. key] = value
	DEFAULTS["runZoom" .. key] = value
end
-- Auto-run zooms in and out more often, over a little more range.
DEFAULTS.runZoomPause = 1.5
DEFAULTS.runZoomTime = 7
DEFAULTS.runZoomDistance = 8
DEFAULTS.runZoomIn = 4
for _, key in ipairs(ZOOM_PROFILE_KEYS) do
	DEFAULTS["taxiZoom" .. key] = DEFAULTS["idleZoom" .. key]
end
DEFAULTS.taxiZoomPause = 7
-- Seconds the pause between random zooms may run over or under <prefix>Pause.
for _, prefix in ipairs({ "idleZoom", "taxiZoom", "walkZoom", "runZoom", "cozyZoom", "vistaZoom", "fishZoom" }) do
	DEFAULTS[prefix .. "PauseVary"] = 0
end
DEFAULTS.taxiZoomPauseVary = 3
-- Depth of field (faked): a soft pale mist round the screen edges, the
-- Visual Effects page's Haze (its row: the camera modes to start with). One
-- switch (depthOfField) and one strength for every camera since 2026-11-23,
-- dofScale 0-1 (it was 0-2 times each mode's own dof<Mode>, 2.5% then 15%:
-- the haze could hardly be seen). Migrations.lua's dofScaleV2 sets it once
-- (a haze you'd picked yourself carried over, the old defaults to this one).
-- 0 to start with (the user, 2026-11-23: "default should be 0 going
-- forward"): no haze till you set one.
DEFAULTS.depthOfField = true
DEFAULTS.dofScale = 0

-- While any of these windows is open, keep the UI visible.
local REVEAL_WHILE_SHOWN = {
	"SpellBookFrame", "PlayerSpellsFrame", "MacroFrame", "CharacterFrame",
	"TalentFrame", "PlayerTalentFrame", "SettingsPanel",
	"KeyBindingFrame", "InterfaceOptionsFrame", "EditModeManagerFrame",
}
-- More game windows that bring the UI back with them (the same switch,
-- stayWithWindows), but don't pause the cameras the way the ones above do
-- (through MENU_WINDOWS): bags, professions, the map, the journals...
-- Names a client doesn't have are skipped.
local REVEAL_ALSO = {
	"ContainerFrameCombinedBags", "WorldMapFrame", "QuestLogFrame", "ProfessionsFrame", "TradeSkillFrame",
	"CraftFrame", "FriendsFrame", "PVEFrame", "CollectionsJournal", "EncounterJournal", "AchievementFrame",
	"CommunitiesFrame", "GuildFrame", "InspectFrame", "AddonList", "ChatConfigFrame", "VideoOptionsFrame",
}
for i = 1, 13 do REVEAL_ALSO[#REVEAL_ALSO + 1] = "ContainerFrame" .. i end
-- Windows opened by talking to an NPC; these only reveal the UI if the player
-- chooses (revealAtNPCs). The windows themselves aren't faded either way.
local REVEAL_AT_NPCS = {
	"MerchantFrame", "TradeFrame", "AuctionFrame", "AuctionHouseFrame", "BankFrame",
	"MailFrame", "ClassTrainerFrame", "GossipFrame", "QuestFrame",
}

local lastBusy = 0
-- After a fight, login, /reload or turning it on, cinematic mode starts at
-- once instead of waiting the fade delay (until something else brings the UI back).
local quickStart = false
-- Switched profile: the next time CineMode comes in (after closing the
-- settings, say), it's straight in and the UI hidden at once, as at login,
-- rather than the old profile's frames fading out. A fight first drops it.
local switchedProfile = false

function ns.Print(msg)
	print("|cffe0b050Cinematic:|r " .. msg)
	ns.Log("chat", msg)
end

local function AnyShown(names)
	for _, name in ipairs(names) do
		local frame = _G[name]
		if frame and ns.Flag(frame:IsShown()) then
			return true
		end
	end
	return false
end

-- fn's answer kept for the rest of the frame: for lookups asked many times a
-- frame (the camera modes ask a dozen) whose answer only changes with events,
-- which come between frames.
local function OncePerFrame(fn)
	local at, value = -1, nil
	return function()
		local now = GetTime()
		if now ~= at then
			at, value = now, fn()
		end
		return value
	end
end
ns.OncePerFrame = OncePerFrame
-- The cursor's place, read once a frame for everything that asks (the tick,
-- the hover checks, the cameras...): GetCursorPosition's two values.
-- (reads: the game's GetCursorPosition calls so far, for Dev/PerfTest.lua's
-- hoverprobe step: ns.CursorReads.)
do
	local cursor = { at = -1, x = 0, y = 0, reads = 0 }
	function ns.CursorPosition()
		local now = GetTime()
		if now ~= cursor.at then
			cursor.at, cursor.x, cursor.y = now, GetCursorPosition()
			cursor.reads = cursor.reads + 1
		end
		return cursor.x, cursor.y
	end
	function ns.CursorReads() return cursor.reads end
end

-- Talking to an NPC: their windows, plus quest givers, gossip and the flight
-- map. The camera modes wait while one is open.
local NPC_WINDOWS = {
	"TaxiFrame", "ItemTextFrame", -- (and gossip and quest givers: in REVEAL_AT_NPCS)
}
for _, name in ipairs(REVEAL_AT_NPCS) do NPC_WINDOWS[#NPC_WINDOWS + 1] = name end
-- Windows /cine add must never fade (see Frames.lua).
ns.WINDOWS = {}
for _, list in ipairs({ REVEAL_WHILE_SHOWN, REVEAL_ALSO, NPC_WINDOWS }) do
	for _, name in ipairs(list) do ns.WINDOWS[name] = true end
end
function ns.NPCWindowOpen()
	return AnyShown(NPC_WINDOWS)
end
ns.NPCWindowOpen = ns.Profiled("NPCWindowOpen", OncePerFrame(ns.NPCWindowOpen))

-- Menus and game windows (the Escape menu, options, spellbook, character
-- sheet, map...). The camera modes wait while one is open. The barbershop's
-- chair counts too: it sets up its own camera.
local MENU_WINDOWS = {
	"GameMenuFrame", "WorldMapFrame", "QuestLogFrame", "FriendsFrame", "PVEFrame",
	"CollectionsJournal", "EncounterJournal", "AchievementFrame", "CommunitiesFrame",
	"ProfessionsFrame", "TradeSkillFrame", "CraftFrame", "AddonList", "ChatConfigFrame",
	"VideoOptionsFrame", "BarberShopFrame",
}
for _, name in ipairs(REVEAL_WHILE_SHOWN) do MENU_WINDOWS[#MENU_WINDOWS + 1] = name end
-- On a flight path, or a flight camera test pretending to be (CameraTests.lua:
-- the game's UnitOnTaxi everywhere else).
function ns.OnTaxi()
	return ns.testTravel == "flight" or UnitOnTaxi("player")
end
ns.OnTaxi = OncePerFrame(ns.OnTaxi) -- (asked about 5 times a frame)

function ns.MenuWindowOpen()
	return AnyShown(MENU_WINDOWS)
end
ns.MenuWindowOpen = ns.Profiled("MenuWindowOpen", OncePerFrame(ns.MenuWindowOpen))

-- Whether an open window pauses the cameras (Scenes page's pauseCamsInWindows):
-- no scene triggers, and a playing one waits where it is and carries on as the
-- window closes. Every trigger asks, but those a window starts: a quest giver's
-- or an Interaction's, whose window is the point. Not for a camera's Test
-- button: the options are open then.
function ns.WindowPausesCams()
	if ns.cameraTesting or (ns.db and not ns.db.pauseCamsInWindows) then return false end
	return ns.NPCWindowOpen() or ns.MenuWindowOpen()
end

-- What takes you out of CineMode (Settings > Turns off in): the switches, and your own rule beside them (exitByRow: its
-- Show in row, cine:exit, counts). (Till 2026-12-25 the rule counted in the switches' place: Migrations.lua, cinePageV1.)
function ns.StaysInCombat(db)
	db = db or ns.db
	return db.stayInCombat and true or false
end
-- (No locals of their own: this file's main chunk is near Lua's 200.)
ns.EXIT_ROW = "cine:exit"
function ns.ExitRowOn()
	return ns.db.exitByRow and ns.RowOnNow and ns.RowOnNow(ns.EXIT_ROW, ns.db.cineExitAlways, true) or false
end
function ns.WindowsExit()
	return not ns.db.stayWithWindows
		and (AnyShown(REVEAL_WHILE_SHOWN) or AnyShown(REVEAL_ALSO)) or false
end
function ns.NPCsExit()
	return ns.db.revealAtNPCs and AnyShown(REVEAL_AT_NPCS) or false
end

local function AnyRevealFrameShown()
	return ns.WindowsExit() or ns.NPCsExit()
end

-- Each file keeps its own "last fight" time for the Calm Timer. With
-- calmEndsAtFull on, the timer runs out early once your health and power are
-- back to full: ns.EndCalm moves them all back to just past the Calm Timer.
-- Files register with ns.OnCalmEnd(function(cut) ... end), cut being that time.
ns.calmEnders = {}
function ns.OnCalmEnd(fn)
	ns.calmEnders[#ns.calmEnders + 1] = fn
end
function ns.EndCalm(now)
	local cut = now - (ns.db.calmTime or 0) - 0.01
	for _, fn in ipairs(ns.calmEnders) do
		fn(cut)
	end
end

-- Cinematic's own events, for things the game has no event for (the cursor
-- resting on a campfire...): one file finds it once and signals it, any
-- other listens. ns.Listen(name, fn, wanted): fn(...) on each signal;
-- wanted, a function, says whether it needs the signal now (nil: always),
-- so a watch costing something runs only while a listener wants it
-- (ns.SignalWanted). A listener's error is logged, the others still hear it.
-- Names (Campfire.lua): CAMPFIRE_REST (name), the cursor stayed on a fire;
-- CAMPFIRE_LEFT, you moved away after; CAMP_BENEFITS, it arrived or renewed;
-- CAMP_BENEFITS_DONE, you're up or moving after.
ns.listeners = {}
function ns.Listen(name, fn, wanted)
	local list = ns.listeners[name] or {}
	ns.listeners[name] = list
	list[#list + 1] = { fn = fn, wanted = wanted }
end
function ns.SignalWanted(name)
	for _, each in ipairs(ns.listeners[name] or {}) do
		if not each.wanted then return true end
		local ok, want = pcall(each.wanted)
		if ok and want then return true end
	end
	return false
end
function ns.Signal(name, ...)
	for _, each in ipairs(ns.listeners[name] or {}) do
		local ok, err = pcall(each.fn, ...)
		if not ok and ns.Log then ns.Log("signal", name .. ": " .. tostring(err)) end
	end
end

-- On but unchanged costs nothing (the user, 2026-12-03: "if I have styling on
-- but everything defaulted to game, that should have no effect on
-- performance. I want this mentality applied everywhere"; Tools/inert-plan.md,
-- checked by Tools/sim/inert.py). A feature asks "is anything of mine changed
-- from the game's?" before it hooks, listens or loops, and the answer is kept:
-- ns.SettingsGate(compute) gives a function answering compute()'s yes or no,
-- worked out again only once the settings may have changed. That is: a bump
-- (ns.BumpSettings: a profile loaded or reset, a theme picked, a test's
-- settings), or our settings window or Style Studio open (anything can change
-- there, so asked each time: rare) and once more as it closes. Otherwise one
-- number compared: nothing made, no setting read.
ns.settingsStamp = 0
function ns.BumpSettings()
	ns.settingsStamp = ns.settingsStamp + 1
	if ns.tryingLook then return end -- (below: kept answers asked again, nobody told)
	ns.framesWake = "settings" -- (a row or rule changed: the frames' pass at once, not at its safety timer)
	if ns.RestDirty then ns.RestDirty("settings changed") end -- (the tick's second half: it runs on changes)
	ns.Signal("SETTINGS_CHANGED")
end
-- run() with settings only tried for a sample, put back before it returns: nothing on screen hears of them. Told, the real
-- player frame went to the game's look for 0.4 s as Style opened, and its sample was drawn from it (2026-12-26).
function ns.TryLook(run)
	local outer = ns.tryingLook
	ns.tryingLook = true
	local ok, err = pcall(run)
	ns.tryingLook = outer
	ns.settingsStamp = ns.settingsStamp + 1
	if not ok then error(err, 0) end
end
local function SettingsOpen()
	local canvases = ns.shownSettingsCanvases
	if canvases and next(canvases) ~= nil then return true end
	return ns.StudioOpen and ns.StudioOpen() or false
end
-- (The tick's second half and the plates' skip: with our settings window or
-- Style Studio open anything can change with no bump, so they look as before.)
ns.SettingsWindowOpen = SettingsOpen
-- (Second return: a function that makes it ask again at its next call, for a
-- feature's own refresh that only runs after its settings were written
-- (a page's row, a slash command, an offline test setting ns.db by hand).
-- Never from an event's or frame's path: that's the cost this saves.)
function ns.SettingsGate(compute)
	local stamp, value, open = -1, false, false
	local function Ask()
		local nowOpen = SettingsOpen()
		if stamp ~= ns.settingsStamp or nowOpen or open then
			open = nowOpen
			stamp = ns.settingsStamp
			local ok, got = pcall(compute)
			value = ok and got and true or false
		end
		return value
	end
	return Ask, function() stamp = -1 end
end

-- An answer from the settings that every nameplate asks for, kept for the frame: ns.FrameKept(flag, compute)
-- gives a function(key) answering compute(key) (key may be nil). Turning in a city, plates coming and going,
-- each asked the same few switches afresh, ~15% of our own work (Tools/perf/ledger.md, 2026-12-28).
-- Worked out again: the next frame, a settings bump, another profile, CineMode or Quest Sense going on or
-- off, ns.FrameKeptDrop() (every refresh that follows a change calls it first), and always while our settings
-- window or Style Studio is open. No garbage. For per-plate callers only: anything a click asks reads live.
-- (ns.perfOld[flag]: asked each time, as before.)
do
	local at, stamp, cine, sense, db, open, turn = -1, nil, nil, nil, nil, false, 0
	function ns.FrameKeptDrop() at = -1 end
	function ns.FrameKept(flag, compute)
		local seen, answers = -1, {}
		return function(key)
			local now = GetTime()
			if now ~= at or stamp ~= ns.settingsStamp or cine ~= ns.lastCinematic or sense ~= ns.questSensing or db ~= ns.db then
				at, stamp, cine, sense, db = now, ns.settingsStamp, ns.lastCinematic, ns.questSensing, ns.db
				open, turn = SettingsOpen(), turn + 1
			end
			if open or (ns.perfOld and ns.perfOld[flag]) then return compute(key) end
			if seen ~= turn then
				seen = turn
				wipe(answers)
			end
			local slot = key or ""
			local answer = answers[slot]
			if answer == nil then
				answer = compute(key) or false
				answers[slot] = answer
			end
			return answer
		end
	end
	-- ns.QuestMobsShow and ns.StyleOn, for the plates' own passes.
	ns.QuestMobsShowKept = ns.FrameKept("questKept", function(what) return ns.QuestMobsShow(what) end)
	ns.StyleOnKept = ns.FrameKept("styleKept", function(switch) return ns.StyleOn ~= nil and ns.StyleOn(switch) end)
end

-- How long things take to fade out: always the Fade out time. (After a fight,
-- the Calm Timer keeps things up first; there's no slower fade on top.)
-- (ns.testFadeTime, set only while the addon test's rows run, stands in for
-- both: it checks hide and come back, not the fade. Never saved.)
function ns.FadeOutTime()
	return ns.testFadeTime or ns.db.fadeOutTime
end

-- How long things take to fade in: the Combat fade in time during a fight
-- (the UI coming back as one starts) or a cast a rule names, the Fade in time
-- otherwise.
function ns.FadeInTime()
	local db = ns.db
	if ns.testFadeTime then return ns.testFadeTime end
	if InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")) or ns.CastingRuleOn() then
		return db.combatFadeInTime
	end
	return db.fadeInTime
end

-- Unit queries can return "secret" values during combat, which can't even be
-- tested for truth. Treat those as false.
local function Flag(value)
	if issecretvalue and issecretvalue(value) then
		return false
	end
	return value and true or false
end

-- How many anchors a frame has, 0 when that can't be read. In a fight on WoW
-- Forever another addon's frame can give a secret count (a for loop over it
-- errors: "'for' limit must be a number", EllesmereUI's chat, 2026-11-22) or
-- refuse tainted code outright ("bad self"). Loop with this, never with
-- frame:GetNumPoints() (Tools/errors/known.lua: points-count-secret).
function ns.NumPoints(frame)
	if type(frame) ~= "table" or type(frame.GetNumPoints) ~= "function" then return 0 end
	local ok, count = pcall(frame.GetNumPoints, frame)
	if not ok or (issecretvalue and issecretvalue(count)) or type(count) ~= "number" then return 0 end
	return count
end

-- A function's results as a table with their count in n, so a nil in the
-- middle or at the end isn't lost: unpack(t, 1, t.n) gives them all back
-- (a plain { ... } with unpack(t) stops at Lua 5.1's idea of # instead).
function ns.Pack(...)
	return { n = select("#", ...), ... }
end

-- The frame under the mouse, or nil. Retail's GetMouseFoci gives a list (its
-- first is the top one); older clients have GetMouseFocus. A secret one
-- counts as nil, since comparing it would error.
function ns.MouseFocus()
	local focus
	if GetMouseFoci then
		local foci = GetMouseFoci()
		focus = type(foci) == "table" and foci[1] or nil
	elseif GetMouseFocus then
		focus = GetMouseFocus()
	end
	if focus ~= nil and issecretvalue and issecretvalue(focus) then
		return nil
	end
	return focus
end

-- Whether a unit counts as an enemy for the enemy target choices: one you can
-- attack (neutral mobs too), or the other faction's player even while they
-- aren't flagged for PvP. nil when the game won't say (secret values).
function ns.IsEnemyUnit(unit)
	local ok, attackable = pcall(UnitCanAttack, "player", unit)
	if not ok or (issecretvalue and issecretvalue(attackable)) then
		return nil
	end
	if attackable then
		return true
	end
	local okPlayer, isPlayer = pcall(UnitIsPlayer, unit)
	local okFriend, friend = pcall(UnitIsFriend, "player", unit)
	if okPlayer and okFriend and Flag(isPlayer) and not (issecretvalue and issecretvalue(friend)) then
		return not friend
	end
	return false
end

-- Flights "drop" the target: addons can't clear it (ClearTarget is protected),
-- so the target you had at takeoff is ignored until you pick a new one or land.
local targetDropped = false
local wasOnTaxiForTarget = false
local targetWatcher = CreateFrame("Frame")
targetWatcher:RegisterEvent("PLAYER_TARGET_CHANGED")
targetWatcher:SetScript("OnEvent", function() targetDropped = false end)

local function UpdateDroppedTarget()
	local onTaxi = ns.OnTaxi()
	if onTaxi ~= wasOnTaxiForTarget then
		wasOnTaxiForTarget = onTaxi
		targetDropped = onTaxi and ns.db.dropTargetOnFlights
	end
end

-- A target counts (exists and wasn't dropped at takeoff).
function ns.HasTarget()
	return not targetDropped and Flag(UnitExists("target"))
end

-- Confirming that an item will bind (Bind on Equip and the like) holds the item
-- on the cursor until you answer; that isn't dragging something about.
local BIND_POPUPS = {
	"EQUIP_BIND", "AUTOEQUIP_BIND", "EQUIP_BIND_TRADEABLE", "EQUIP_BIND_REFUNDABLE",
	"USE_BIND", "CONFIRM_BINDER",
}
local function BindPopupShown()
	if not StaticPopup_FindVisible then
		return false
	end
	for _, which in ipairs(BIND_POPUPS) do
		local ok, shown = pcall(StaticPopup_FindVisible, which)
		if ok and shown then
			return true
		end
	end
	return false
end

-- Something on the cursor (dragging an item or spell to your bars, say).
local function CursorBusy()
	return ns.db.revealOnDrag and GetCursorInfo() ~= nil and not BindPopupShown()
end

-- "Turn off in" Moving: walking, running (auto-run too) or riding about
-- yourself. RP walking and flights carry on in CineMode. It comes back once
-- you've moved for movingBackAfter seconds, or stood still for
-- movingStillAfter. Timed from when you started moving, or ended an RP walk
-- (say, pressing forward) without stopping.
local movingOffSince
local function MovingFor()
	if not ns.db.offWhileMoving or not ns.playerMoving or ns.OnTaxi()
		or (ns.IsRPWalking and ns.IsRPWalking()) then
		movingOffSince = nil
		return nil
	end
	local started = ns.movingSince or GetTime()
	if movingOffSince == nil or movingOffSince < started then
		movingOffSince = movingOffSince and started or GetTime()
	end
	return GetTime() - movingOffSince
end

local function MovingWait()
	return math.max(1, ns.db.movingBackAfter or DEFAULTS.movingBackAfter)
end

local function StillWait()
	return math.max(1, ns.db.movingStillAfter or DEFAULTS.movingStillAfter)
end

local function MovingOff()
	local moving = MovingFor()
	return moving ~= nil and moving < MovingWait()
end

local function LongMove()
	local moving = MovingFor()
	return moving ~= nil and moving >= MovingWait()
end
local lastMovingOff = -math.huge -- when Moving last kept CineMode off

-- ns.cineOffCorpse: CineMode is off only because you lie dead (no death camera): Death Vision still counts it as on.
local function IsBusy()
	local inCombat = InCombatLockdown() or Flag(UnitAffectingCombat("player"))
	-- (Off for fights: the Calm Timer after one is the fight still, CineMode
	-- comes back once it runs out.)
	if (inCombat or (ns.InCalm and ns.InCalm())) and not ns.StaysInCombat() then
		return true
	end
	-- Targeting never brings the whole UI back; it shows the Standard Frames page's
	-- target lists instead (see GetCombatShownFrames).
	-- Dead: the UI comes back, unless the death camera is watching (then the
	-- release button, a popup, shows anyway). A ghost keeps cinematic mode as
	-- usual: the corpse run is just travel (Return to Graveyard isn't faded).
	local corpse = Flag(UnitIsDead("player")) and not Flag(UnitIsGhost("player"))
	corpse = corpse and not (ns.DeathCinematicWanted and ns.DeathCinematicWanted())
	local busy = (ns.db.revealOnCast and (Flag(UnitCastingInfo("player")) or Flag(UnitChannelInfo("player")))
			and not (ns.IsFishingEvent and ns.IsFishingEvent())
			and not (ns.IsDepartEvent and ns.IsDepartEvent())
			and not (ns.CustomCastCounts and ns.CustomCastCounts()))
		or CursorBusy()
		or AnyRevealFrameShown()
	if corpse and not busy then ns.cineOffCorpse = true end
	return corpse or busy
end

-- Places the player chose to keep the normal UI. Cities have no API of their
-- own, so they're detected as rest areas, which also covers inns. Flights
-- that leave from a city still go cinematic.
-- Capital cities, by zone (area) ID from Wowhead's Forever zone list. Names
-- are looked up from the IDs at login, so matching works in any language. IDs
-- this client doesn't have are skipped.
local CITY_AREA_IDS = {
	1519, 16509, -- Stormwind City
	1537,        -- Ironforge
	1657,        -- Darnassus
	1637,        -- Orgrimmar
	1638,        -- Thunder Bluff
	1497,        -- Undercity
	-- (Not 16544, 16560, City of Dalaran: on WoW Forever a 5-player dungeon in
	-- the group finder (map 2959), not a capital. Listed here, a player's
	-- grouped run there read as a city, 2026-12-10: every friendly plate up.)
	-- Retail
	15969,       -- Silvermoon City
	3557,        -- The Exodar
	3703,        -- Shattrath City
	4395, 7502,  -- Dalaran (Northrend, Broken Isles)
	8568, 8670,  -- Boralus, Dazar'alor
	10565,       -- Oribos
	13862,       -- Valdrakken
	14771,       -- Dornogal
}
ns.CITY_AREA_IDS = CITY_AREA_IDS -- (Dev/EventFactsTest.lua's capitals step reads them)

-- A capital (2026-12-10): never in a dungeon, raid, scenario, battleground or
-- arena (IsInInstance: a capital's name lags a loading screen into one, rule
-- forever.zone.stale-name-after-instance, and a dungeon can be named like a
-- capital, WoW Forever's City of Dalaran). Else the zone's name is a capital's
-- AND the map you're on says so: up from it through its sub-maps (a city's
-- floors and rooms: the Dungeon, Micro and Orphan kinds) to its zone, whose
-- name is on the list. The map is a number (C_Map.GetBestMapForUnit: no
-- garbage), each map's answer kept (ns.cityByMap): the tint asks every pass.
-- Forever's Stormwind is map 1453, a zone (q-logs 2026-12-09). No map (none
-- for this client or place): the name alone, as before.
-- (Enum.UIMapType Dungeon 4, Micro 5, Orphan 6: the game's own docs, Forever's
-- export MapConstantsDocumentation.lua; Zone is 3.)
local SUB_MAP = { [4] = true, [5] = true, [6] = true }
-- Capitals with no zone map of their name (retail 12.1.7, run q6290): their maps
-- are floors (Dungeon) under another zone or a continent. Dalaran: Northrend's
-- 125, 126 (under Crystalsong Forest), the Broken Isles' 626-629; Oribos
-- 1670-1673 (under The Shadowlands). Same-name maps of unknown use stay out
-- (Dalaran 41, 501, 502, 2305-2307). The zone's name still gates first.
local CITY_MAPS = { [125] = true, [126] = true, [626] = true, [627] = true, [628] = true, [629] = true,
	[1670] = true, [1671] = true, [1672] = true, [1673] = true }
ns.cityByMap = {}
local function CityNames()
	if not ns.cityNames then
		ns.cityNames = {}
		for _, areaID in ipairs(CITY_AREA_IDS) do
			local name = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(areaID)
			if name then
				ns.cityNames[name] = true
			end
		end
	end
	return ns.cityNames
end
-- The zone a map sits in (itself when it's one), its name and map id.
function ns.CityMapZone(mapID)
	local info = C_Map.GetMapInfo(mapID)
	for _ = 1, 8 do -- (a few floors deep at most; never a loop)
		if not info or not SUB_MAP[info.mapType] or not info.parentMapID or info.parentMapID == 0 then break end
		local parent = C_Map.GetMapInfo(info.parentMapID)
		if not parent then break end
		info = parent
	end
	return info and info.name, info and info.mapID
end
function ns.IsInCity()
	local inInstance, kind = IsInInstance()
	if inInstance and (kind == "party" or kind == "raid" or kind == "scenario" or kind == "pvp" or kind == "arena") then
		return false
	end
	-- (The name first: a capital's name, then the map says whether it's really
	-- one. Elsewhere the map isn't asked: Tools/offline/valuewords.lua pins it
	-- unasked unless a rule names a zone.)
	local names = CityNames()
	if not names[GetRealZoneText() or ""] then
		return false
	end
	local ok, mapID = false, nil
	if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
		ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
	end
	if not ok or type(mapID) ~= "number" or (issecretvalue and issecretvalue(mapID)) then
		return true
	end
	local city = ns.cityByMap[mapID]
	if city == nil then
		city = CITY_MAPS[mapID] or names[ns.CityMapZone(mapID) or ""] or false
		ns.cityByMap[mapID] = city
	end
	return city
end

-- What kind of place the player is in, for the per-place options: "city",
-- "dungeon", "raid", "pvp", "inn" (resting outside a capital) or nil. Dungeons,
-- raids and battlegrounds come before cities (a dungeon named like a city, a
-- city's name lagging a loading screen). A flight leaving a city or
-- inn doesn't count as being there.
-- (The game asked only when it says the place may have changed: a zone, a
-- loading screen, resting (ns.placeWatch), and again for 0.5 s after each;
-- a flight read live. The 2026-11-25 audit, fix card
-- Tools/audits/2026-11-25-event-fact-place.md: it was asked every frame.)
ns.placeWatch = { fresh = false, settleTill = -math.huge, frame = CreateFrame("Frame") }
for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD",
	"PLAYER_UPDATE_RESTING" }) do
	ns.placeWatch.frame:RegisterEvent(event)
end
ns.placeWatch.frame:SetScript("OnEvent", function()
	ns.placeWatch.fresh, ns.placeWatch.settleTill = false, GetTime() + 0.5
end)
function ns.GetPlaceType()
	local w, now = ns.placeWatch, GetTime()
	if not w.fresh or now <= w.settleTill then
		w.fresh, w.place = true, nil
		-- (The instance first, a capital's name after: a player's grouped run in
		-- WoW Forever's City of Dalaran dungeon read "city" throughout (2026-12-10
		-- report: every plate kept on, Hidden never held), and the zone's name
		-- lags a loading screen (rule forever.zone.stale-name-after-instance;
		-- q8012 read "Ironforge" in The Hall of Thanes at PLAYER_ENTERING_WORLD
		-- while IsInInstance already said party).)
		local inInstance, instanceType = IsInInstance()
		if inInstance and (instanceType == "party" or instanceType == "scenario") then
			w.place = "dungeon"
		elseif inInstance and instanceType == "raid" then
			w.place = "raid"
		elseif inInstance and (instanceType == "pvp" or instanceType == "arena") then
			w.place = "pvp"
		elseif ns.IsInCity() then
			w.place = "city"
		elseif IsResting() then
			w.place = "inn"
		end
	end
	if (w.place == "city" or w.place == "inn") and ns.OnTaxi() then
		return nil
	end
	return w.place
end
ns.GetPlaceType = ns.Profiled("GetPlaceType", OncePerFrame(ns.GetPlaceType))

-- Flagged for PvP (or free-for-all PvP).
local function IsPvPFlagged()
	return Flag(UnitIsPVP("player")) or (UnitIsPVPFreeForAll and Flag(UnitIsPVPFreeForAll("player")))
end
ns.IsPvPFlagged = IsPvPFlagged

-- The place for the per-place options: as ns.GetPlaceType, except that an
-- inn counts as the open world (nil), and being flagged for PvP counts as
-- PvP (battlegrounds and arenas too) anywhere but dungeons and raids, and
-- not on flights. (The inn glow still tells inns apart.)
function ns.GetOptionPlace()
	local place = ns.GetPlaceType()
	if place == "pvp" or place == "dungeon" or place == "raid" then
		return place
	end
	if IsPvPFlagged() and not ns.OnTaxi() then
		return "pvp"
	end
	return place ~= "inn" and place or nil
end
ns.GetOptionPlace = OncePerFrame(ns.GetOptionPlace) -- (asked ~10 times a frame in CineMode)

local OFF_IN = {
	city = "offInCities", dungeon = "offInDungeons", raid = "offInRaids", pvp = "offInPvP",
}

local PLACE_SUFFIX = { city = "Cities", dungeon = "Dungeons", raid = "Raids", pvp = "PvP" }

-- The place you're in as the options' keys name it ("Cities", "Dungeons"...),
-- or nil for the open world (inns too).
function ns.PlaceSuffix()
	local place = ns.GetOptionPlace()
	return place and PLACE_SUFFIX[place]
end
ns.PlaceSuffix = OncePerFrame(ns.PlaceSuffix)

-- The same for the Nameplates page, whose columns are its own: capital
-- cities ("Cities"), dungeons and raids as one ("Instances"), and
-- battlegrounds and arenas ("BGs") apart from being flagged elsewhere ("PvP").
function ns.PlateSuffix()
	if ns.GetPlaceType() == "pvp" then
		return "BGs"
	end
	local place = ns.GetOptionPlace()
	if place == "dungeon" or place == "raid" then
		return "Instances"
	end
	return place and PLACE_SUFFIX[place]
end
ns.PlateSuffix = OncePerFrame(ns.PlateSuffix)

-- A camera mode ("flight", "idle", "cozy"... see ns.CAMERA_OFF_CAMS) turned
-- off where you are. Where: a capital city, an
-- instance (dungeons, scenarios, raids, battlegrounds and arenas) or the open
-- world (inns too, PvP flagged or not). A flight doesn't count as being in a
-- city (see ns.GetPlaceType): for it, Cities means taking off from one
-- (db.takeoffInCity, noted at takeoff), and the open world anywhere else.
local CAMERA_OFF_PLACE = { city = "Cities", dungeon = "Instances", raid = "Instances", pvp = "BGs" }
-- Where you are, as those grids' columns name it.
function ns.EffectPlace()
	return CAMERA_OFF_PLACE[ns.GetPlaceType()] or "World"
end
local SWITCHED_CAMS = { walk = "walkCamera", run = "runCamera" }
-- When this auto-walk and auto-run started, for their cameras' delays: noted
-- every frame by the orbit (ns.NoteTravel), and on first asking.
ns.travelSince = {}
function ns.NoteTravel(walking, autoRunning)
	local now = GetTime()
	ns.travelSince.walk = walking and (ns.travelSince.walk or now) or nil
	ns.travelSince.run = autoRunning and (ns.travelSince.run or now) or nil
end
-- Off for everything but its rows: Enable Cameras, Stop camera, the waits.
-- (A camera playing its script goes by this too: CameraScripts.lua.)
function ns.CameraOffBesidesRows(cam)
	local db = ns.db
	if not db then return false end
	-- (Cameras left out, Modules.lua: off, and no delay timed.)
	if db.cameraModes == false or LEFT_OUT.cameraModes then
		return true
	end
	-- Stopped (ns.StopCamera): off until what started it is over.
	local stopped = ns.stoppedCam
	if stopped and (stopped == cam or (stopped == "still" and ns.STILL_CAMS[cam])) then
		return true
	end
	-- Started by hand (camera wheel or key binding): runs wherever you are.
	if (ns.manualCam and ns.manualCam == (cam == "idle" and "afk" or cam))
		or (cam == "death" and GetTime() < (ns.deathTestUntil or 0)) then
		return false
	end
	-- Cameras held to CineMode (CineMode page, Outside CineMode's Cameras).
	if CamHeldToCine(cam) then
		return true
	end
	-- Not auto-walking or auto-running long enough yet (the delay sliders).
	if SWITCHED_CAMS[cam] and (db[cam .. "CameraDelay"] or 0) > 0 then
		local since = ns.travelSince[cam] or GetTime()
		ns.travelSince[cam] = since
		if GetTime() - since < db[cam .. "CameraDelay"] then
			return true
		end
	end
	return false
end
function ns.IsCameraOffHere(cam)
	if not ns.db then return false end
	-- The row its trigger goes by now (Cameras page) not set to it: a
	-- flight's, auto-walk's, dying's... (The cameras events start go by the
	-- event's row as it picks one: CameraRows.lua.) Set to its script, its
	-- own code is off too: the script plays it.
	return ns.CameraOffBesidesRows(cam) or ns.CameraRowsOff(cam)
end
ns.IsCameraOffHere = ns.Profiled("IsCameraOffHere", ns.IsCameraOffHere)
-- Whether a camera plays here, its own code or as its script (off by
-- ns.IsCameraOffHere then, but its row picked it): for what goes with it
-- rather than what moves the view, like its row's CineMode tick.
function ns.CameraPlaysHere(cam)
	return not ns.IsCameraOffHere(cam) or (ns.CameraRowsScripted(cam) and not ns.CameraOffBesidesRows(cam))
end
-- Why ns.IsCameraOffHere has a camera off, in words (nil: it isn't), for
-- /cine debug mode.
function ns.CameraOffWhy(cam)
	local db = ns.db
	if not db or not ns.IsCameraOffHere(cam) then return nil end
	if db.cameraModes == false then return "Enable Cameras is off" end
	local stopped = ns.stoppedCam
	if stopped and (stopped == cam or (stopped == "still" and ns.STILL_CAMS[cam])) then
		return "stopped with Stop camera, until what started it is over"
	end
	if CamHeldToCine(cam) then return "Cameras unticked under Outside CineMode (CineMode page)" end
	local delay = SWITCHED_CAMS[cam] and db[cam .. "CameraDelay"] or 0
	if delay > 0 and GetTime() - (ns.travelSince[cam] or GetTime()) < delay then
		return ("its Wait (%s sec) hasn't run out"):format(delay)
	end
	return ns.CameraRowsOffWhy(cam)
end

-- The Stop camera key binding and the death camera's Exit camera button: the
-- camera running now (ns.activeCam) stops, and stays off until what started
-- it is over (ns.UpdateStoppedCam): released or revived, landed, auto-walk or
-- auto-run ended, the quest window closed, or you move. The standing-still
-- cameras go together, so stopping one doesn't hand over to another.
ns.STILL_CAMS = { idle = true, cozy = true, vista = true, fish = true, tele = true }
function ns.StopCamera()
	local cam = ns.activeCam
	if not cam then
		return false
	end
	ns.manualCam = nil -- (one started from a key binding or the camera wheel)
	if GetTime() < (ns.deathTestUntil or 0) then
		ns.deathTestUntil = 0
		ns.StandUpFromDeathTest()
	end
	ns.stoppedCam = ns.STILL_CAMS[cam] and "still" or cam
	ns.Log("camera", "stopped by hand: " .. cam)
	return true
end

-- Every frame from the orbit: a stopped camera's trigger over, it may run again.
function ns.UpdateStoppedCam(dead, onTaxi, walking, autoRunning, atNPC)
	local cam = ns.stoppedCam
	if not cam then
		return
	end
	local on
	if cam == "death" then
		on = dead
	elseif cam == "flight" then
		on = onTaxi
	elseif cam == "walk" then
		on = walking
	elseif cam == "run" then
		on = autoRunning
	elseif cam == "quest" then
		on = atNPC
	else
		on = not ns.playerMoving -- (the standing-still cameras and Chat Cam)
	end
	if not on then
		ns.stoppedCam = nil
	end
end

function Cinematic_StopCamera()
	if not ns.ModuleLoaded("cameras") then return ns.Print(ns.ModuleLeftOutLine("cameras")) end -- (Modules.lua)
	if ns.db and not ns.StopCamera() then
		ns.Print(L["no camera running"])
	end
end

-- Tracking doesn't keep the minimap up here: its Show in row (Minimap page,
-- Combat and Location; it was an Except in row till 2026-11-13). Open world
-- ticked to start with, and Combat, as tracking kept it up in fights before.
-- (Going by where you are, not your PvP flag: flagged out in the world is
-- still gathering country.)
ns.MINIMAP_TRACKING_ROW = "minimap:tracking"
ns.LIST_DEFAULTS.worldShow[ns.MINIMAP_TRACKING_ROW] = true
ns.LIST_DEFAULTS.combatShow[ns.MINIMAP_TRACKING_ROW] = true
function ns.IsTrackingOffHere()
	if not ns.RowOnNow then return false end
	local ok, on = pcall(ns.RowOnNow, ns.MINIMAP_TRACKING_ROW, nil, true)
	return ok and not on
end
-- (Not on flight paths, as the Not on flight paths box had it till
-- 2026-12-01: in its rule now. A player's own ticks were made a rule with
-- it, Migrations.lua's minimapRevealRowV1.)
ns.RULE_DEFAULTS[ns.MINIMAP_TRACKING_ROW] = "(combat or calm or world) and not taxi"

-- Where pings and the Reveal tab's reveals bring the minimap up: its Reveal
-- row (Minimap page, Reveal tab, 2026-12-01, the user: "a show in row for
-- reveal"), in place of the Not on flight paths box: its rule "not taxi" to
-- start; cleared, its ticks: everywhere, in fights too.
ns.MINIMAP_REVEAL_ROW = "minimap:reveal"
for _, list in ipairs({ "combatShow", "bgShow", "worldShow", "cityShow", "groupShow", "instanceShow" }) do
	ns.LIST_DEFAULTS[list][ns.MINIMAP_REVEAL_ROW] = true
end
ns.RULE_DEFAULTS[ns.MINIMAP_REVEAL_ROW] = "not taxi"
function ns.IsMinimapRevealHere()
	if not ns.RowOnNow then return true end
	local ok, on = pcall(ns.RowOnNow, ns.MINIMAP_REVEAL_ROW, nil, true)
	return not ok or on and true or false
end
-- How long a ping keeps the minimap up once faded in (Frames.lua; its
-- Override Default Reveal Time slider went 2026-12-01, 30 its default).
ns.MINIMAP_PING_TIME = 30

-- The zone map you're on (its ID), up through the small maps inside it
-- (caves, city districts) to the zone or dungeon map they're in, or nil.
function ns.CurrentZoneMap()
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo and Enum and Enum.UIMapType) then return nil end
	local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
	if not ok or type(map) ~= "number" then return nil end
	for _ = 1, 5 do
		local okInfo, info = pcall(C_Map.GetMapInfo, map)
		if not okInfo or type(info) ~= "table" then return map end
		local mapType, parent = info.mapType, info.parentMapID
		if type(mapType) ~= "number" or mapType <= Enum.UIMapType.Dungeon
			or type(parent) ~= "number" or parent == 0 then
			return map
		end
		map = parent
	end
	return map
end

-- Keep open in these zones (Minimap page): you're in one of minimapKeepZones.
local keepZonesText, keepZones
function ns.IsMinimapKeptInZone()
	local text = ns.db and ns.db.minimapKeepZones
	if type(text) ~= "string" or text == "" then return false end
	if text ~= keepZonesText then
		keepZonesText, keepZones = text, {}
		for id in text:gmatch("%d+") do keepZones[tonumber(id)] = true end
	end
	local map = ns.CurrentZoneMap()
	return map ~= nil and keepZones[map] or false
end
ns.IsMinimapKeptInZone = OncePerFrame(ns.IsMinimapKeptInZone)

local function IsInDisabledZone()
	local place = ns.GetOptionPlace()
	if place == nil then
		-- The open world (inns too). Flights still go cinematic, as they do leaving a city.
		return ns.db.offInWorld and not ns.OnTaxi() and not IsInInstance() or false
	end
	-- (PvP here is flagged out in the world: battlegrounds and arenas have a box of their own.)
	if place == "pvp" and ns.GetPlaceType() == "pvp" then
		return ns.db.offInBGs or false
	end
	return ns.db[OFF_IN[place]] or false
end

-- /cine debug group: Cinematic acts as if you're in a party or raid ("party"
-- or "raid"; nil: as you are), to try its group options on your own. Session
-- only. The game's own frames (raid frames and the like) still go by the real group.
ns.fakeGroup = nil
function ns.InGroup()
	return ns.fakeGroup ~= nil or IsInGroup()
end
function ns.InRaid()
	return ns.fakeGroup == "raid" or IsInRaid()
end

-- "Turn off in" a party or raid group: who you're with, not where you are.
local function IsInDisabledGroup()
	if ns.InRaid() then
		return ns.db.offInRaidGroup
	end
	return ns.InGroup() and ns.db.offInParty
end

-- "Turn off for a while" from the minimap menu. Session only: a reload or
-- logout clears it.
local snoozeUntil = 0

-- A change to the CineMode page's "Turn off in" boxes (Combat among them)
-- that lets CineMode back starts it at once, with no "Back into CineMode
-- after" wait. Until CineMode starts.
local switchedOn = false
local OFF_IN_KEYS = {
	"stayInCombat", "offInWorld", "offInCities", "offInDungeons", "offInRaids", "offInPvP", "offInBGs", "offInParty",
	"offInRaidGroup", "offWhileMoving", "exitByRow",
}
local offInWas = {}
local function OffInChanged()
	local changed = false
	for _, key in ipairs(OFF_IN_KEYS) do
		local on = ns.db[key] and true or false
		if offInWas[key] ~= nil and offInWas[key] ~= on then
			changed = true
		end
		offInWas[key] = on
	end
	return changed
end

-- (Why CineMode's off with no trigger, made into words only when read:
-- tostring(ns.cineOffWhy).)
local noTriggerWhy = setmetatable({}, { __tostring = function()
	return ("no CineMode trigger (place %s, moving %s, auto-run flag %s, auto-running %s, run cam off here %s)")
		:format(tostring(ns.GetPlaceType()), tostring(ns.playerMoving), tostring(ns.autoRunning),
			tostring(ns.IsAutoRunning and ns.IsAutoRunning()), tostring(ns.IsCameraOffHere("run")))
end })
local function ShouldBeCinematic(now)
	ns.cineOffWhy = "an error (see /cine log)" -- (until a return below says otherwise)
	ns.cineOffCode = "error" -- (the same, for ns.CineOffReason: the Why window's words)
	local lay = ns.cineOffCorpse
	ns.cineOffCorpse = nil
	local changed = OffInChanged()
	MovingFor() -- (each tick, so its timer sees every auto-run and stop)
	-- Switched off, or in a place or group where it's off: once that ends
	-- (switched on, or you leave), straight back, at the fade out time. With
	-- "Start in CineMode" off, only while a camera ticked in the Camera
	-- Triggers page's CineMode column runs.
	-- (Asked once a tick: with Start in CineMode off, the Subtle profile, it's
	-- asked every tick.)
	local triggered = ns.db.enabled and (ns.db.fadeUI or ns.cineKeyOn or ns.TriggerStartsCine())
	-- (Exit CineMode's Show in row, exitByRow: on here, off as a place is, and
	-- straight back as it ends.)
	local rowOff = triggered and ns.ExitRowOn()
	if not triggered or not ns.ProfileChosen()
		or GetTime() < snoozeUntil
		or rowOff or IsInDisabledZone() or IsInDisabledGroup() then
		quickStart = false
		-- (For the log: why CineMode is off. See OnUpdate. The no-trigger
		-- one's details are worked out only when it's read.)
		ns.cineOffWhy = (not ns.db.enabled and "switched off")
			or (not triggered and noTriggerWhy)
			or (GetTime() < snoozeUntil and "snoozed")
			or (not ns.ProfileChosen() and "no profile chosen")
			or (rowOff and "Exit CineMode's Show in row is on here")
			or (IsInDisabledZone() and ("turned off here (" .. tostring(ns.GetOptionPlace() or "world") .. ")"))
			or "turned off in this group"
		ns.cineOffCode = (not ns.db.enabled and "off") or (not triggered and "notrigger")
			or (not ns.ProfileChosen() and "profile") or (GetTime() < snoozeUntil and "snoozed")
			or (rowOff and "row") or (IsInDisabledZone() and "place") or "group"
		ns.exitRowWasOn = rowOff and true or nil
		return false
	end
	if changed then
		switchedOn = true
	end
	-- (The row ended, by a change or by where you are: straight back and
	-- staying, as after a fight, not after Back into CineMode after. switchedOn
	-- lasts one tick only: just after a /reload the next tick waited again.)
	if ns.exitRowWasOn then
		ns.exitRowWasOn = nil
		quickStart = true
	end
	if IsBusy() then
		lastBusy = now
		-- Only the fight itself counts: anything else (a cast, a window) still
		-- busy as it ends waits the full fade delay.
		local fight = InCombatLockdown() or Flag(UnitAffectingCombat("player"))
		if fight then switchedProfile = false end
		-- (The Calm Timer after it too: it was the wait already.)
		quickStart = switchedProfile
			or (not ns.StaysInCombat() and (fight or (ns.InCalm and ns.InCalm()))) and true or false
		ns.cineOffWhy = "busy (combat, cast, window or cursor)"
		ns.cineOffCode = "busy"
		return false
	end
	-- Flights: right away with the option on, or as the flight event's delay ends.
	local instant = (ns.FlightStarted and ns.FlightStarted() and ns.db.taxiInstant)
		or (ns.db.walkInstant and ns.IsRPWalking())
		or (ns.db.runInstant and ns.IsAutoRunning())
		or (ns.ActiveEvent and ns.ActiveEvent())
		or (ns.DeathCinematicWanted and ns.DeathCinematicWanted())
		or LongMove()
	-- Moving: back once you've moved on, or stood still, for its own time
	-- (not the "Back into CineMode after" one).
	-- (A scene of yours on the move, its CineMode ticked: Off while moving waits.)
	local travelCine = ns.TravelSceneCine and ns.TravelSceneCine()
	if MovingOff() and not travelCine then
		lastMovingOff = now
		ns.cineOffWhy = "moving (Off while moving)"
		ns.cineOffCode = "moving"
		return false
	end
	if instant or travelCine or not ns.db.offWhileMoving then
		lastMovingOff = -math.huge
	elseif now - lastMovingOff < StillWait() then
		ns.cineOffWhy = "just moved (Off while moving)"
		ns.cineOffCode = "moved"
		return false
	end
	-- Otherwise things must stay calm (no cast, window or the like) for the
	-- "Back into CineMode after" time first. After fights and at login, at once.
	local delay = (instant or travelCine or quickStart or switchedOn) and 0 or ns.db.returnDelay
	if now - lastBusy >= delay then
		switchedOn = false
		return true
	end
	ns.cineOffCorpse = lay -- (released: a ghost, on its way back in)
	ns.cineOffWhy = ("waiting out Back into CineMode after (%.0f of %d sec)"):format(now - lastBusy, delay)
	ns.cineOffCode = "waiting"
	ns.cineOffLeft = delay - (now - lastBusy)
	return false
end

-- Why CineMode is off right now, in a player's words (the Why window and
-- Inspect's card, Why.lua), and the settings page that says so (nil: the main
-- page). Read from what ShouldBeCinematic last found (ns.cineOffCode), with
-- "busy" looked at again here for which of its things it is.
-- What takes you out of CineMode, each { setting, name }, in the order Settings > Turns off in has them.
ns.CINE_EXITS = { { "stayInCombat", "Fights" }, { "offInParty", "Parties" }, { "offInWorld", "The open world" },
	{ "offInRaidGroup", "Raid groups" }, { "offInCities", "Cities" }, { "offInPvP", "PvP, flagged" }, { "offInDungeons", "Dungeons" },
	{ "stayWithWindows", "Game windows" }, { "offInRaids", "Raids" }, { "revealAtNPCs", "Talking to NPCs" },
	{ "offInBGs", "Battlegrounds" }, { "offWhileMoving", "Moving" }, { "revealOnCast", "Casting" }, { "revealOnDrag", "Dragging something" } }
function ns.CineOffReason()
	local code = ns.cineOffCode
	local function Exit(why, setting)
		for _, exit in ipairs(ns.CINE_EXITS) do
			if exit[1] == setting then return why .. " " .. L["Settings, Turns off in: %s is on."]:format(L[exit[2]]) end
		end
	end
	if ns.IsSuspended() then
		return L["Cinematic stopped itself for this session after an error. Type /cine resume to start it again."]
	elseif code == "off" or not ns.db.enabled then
		return L["Cinematic is switched off. Type /cine on to turn it back on."]
	elseif code == "profile" then
		return L["You haven't picked a profile yet: finish the welcome window first."]
	elseif code == "notrigger" then
		return L["Start in CineMode is off, so CineMode only comes on while one of your camera scenes runs."]
	elseif code == "snoozed" then
		return L["You turned it off for a while from the minimap button's menu."]
	elseif code == "place" then
		return Exit(L["CineMode is set to stay off here."], ns.GetPlaceType() == "pvp" and "offInBGs"
			or OFF_IN[ns.GetOptionPlace()] or "offInWorld")
	elseif code == "row" then
		return L["Your own rule in Settings, Turns off in, is on here."]
	elseif code == "group" then
		return Exit(L["CineMode is set to stay off in your group."], ns.InRaid() and "offInRaidGroup" or "offInParty")
	elseif code == "moving" then
		return Exit(L["You're moving."], "offWhileMoving")
	elseif code == "moved" then
		return L["You just moved: CineMode comes back once you've stood still, or kept going, for a moment."]
	elseif code == "waiting" then
		return L["CineMode comes back in %d sec."]
			:format(math.max(1, math.ceil(ns.cineOffLeft or 1))), "CineMode"
	elseif code == "busy" then
		if (InCombatLockdown() or Flag(UnitAffectingCombat("player"))) and not ns.StaysInCombat() then
			return Exit(L["You're in combat."], "stayInCombat")
		elseif ns.InCalm and ns.InCalm() and not ns.StaysInCombat() then
			return L["A fight just ended: CineMode comes back once the Calm Timer runs out."], "CineMode"
		elseif Flag(UnitIsDead("player")) and not Flag(UnitIsGhost("player")) then
			return L["You're dead: the UI comes back until you release or get up."]
		elseif ns.db.revealOnCast and (Flag(UnitCastingInfo("player")) or Flag(UnitChannelInfo("player"))) then
			return Exit(L["You're casting."], "revealOnCast"), "CineMode"
		elseif CursorBusy() then
			return Exit(L["You're holding something on the cursor."], "revealOnDrag"), "CineMode"
		elseif ns.WindowsExit() then
			return Exit(L["A game window is open."], "stayWithWindows"), "CineMode"
		elseif ns.NPCsExit() then
			return Exit(L["An NPC's window is open."], "revealAtNPCs"), "CineMode"
		end
		return L["Something just brought the UI back (a fight, a cast or a window)."], "CineMode"
	end
	return L["Something went wrong: type /cine log and send it to us."]
end

-- Settings held by a set marked playerWins, and the value written: if the
-- player (or another addon) changes one meanwhile, theirs stands. It's let go
-- rather than put back later, which would undo their change. A set also
-- marked keep has a page choice of its own for the game's value (Combat Text
-- Style's "Game's"): a change outside it (a reset of the game's options too)
-- is written back instead, unless Keep yours on the Game Settings page.
-- (Two sets holding one setting: your change is judged by both. A kept one
-- among them writes it back; else yours stands and neither writes its value
-- over it as it lets go (yoursNow). Before, only the last to take hold was
-- asked: with CineMode's Hide combat text (gone since 2026-12-28) holding the game's Damage numbers
-- after Combat Text Style, your tick in the game's options let go and wiped
-- your saved value, the page's set wrote off again as CineMode let go, and
-- nothing of yours was left to put back. 2026-12-10, fix card
-- Tools/audits/2026-12-10-cvar-two-holders.md.)
-- (A set marked cineHold has the game's nameplates on because CineMode needs
-- them: it hides them by fading. While CineMode is on its value stays,
-- whatever changes it, and yours waits for CineMode to end (CineHoldChanged,
-- below). Out of CineMode your change wins, as for any other. Till 2026-12-12
-- it won in CineMode too: one press of the game's "all nameplates" key and
-- nothing could show. Fix card Tools/audits/2026-12-12-friend-plates-retake.md.)
local heldCVars = {} -- [lowercased cvar] = { name = cvar, value = written, keep = set.keep, set = set }
local activeCVars = {} -- [cvar] = { [set] = true } while sets (ns.ApplyCVarSet) have it on
local yoursNow = {} -- [lowercased cvar] = YoursNow's entry: your change won while sets still have it on
-- The settings not held whose change is looked at: yoursNow's, and those the
-- game's nameplate keys write (ns.PlateKeyUnheld). One look for any other.
local PLATE_KEY_CVARS = { nameplateshowenemies = "nameplateShowEnemies",
	nameplateshowfriendlyplayers = "nameplateShowFriendlyPlayers", nameplateshowfriends = "nameplateShowFriends" }
local unheldWatch = {}
for key in pairs(PLATE_KEY_CVARS) do unheldWatch[key] = true end
local writingCVar = false

-- Whether a set holding this setting now is kept (its page holds the value).
local function HeldKept(cvar)
	for set in pairs(activeCVars[cvar] or {}) do
		if set.keep and set.playerWins then return true end
	end
	return false
end

local function SameValue(a, b)
	return a == b or (tonumber(a) ~= nil and tonumber(a) == tonumber(b))
end

-- Your change won: the setting's value as of now, and how many later changes
-- have been logged (LogLaterChange).
local function YoursNow(cvar)
	yoursNow[cvar:lower()] = { name = cvar, value = GetCVar(cvar), lines = 0 }
	unheldWatch[cvar:lower()] = true
end
local function NotYoursNow(key)
	yoursNow[key] = nil
	unheldWatch[key] = PLATE_KEY_CVARS[key] and true or nil
end
function ns.CVarIsYoursNow(cvar) return yoursNow[cvar:lower()] ~= nil end

-- Held settings another addon changed in a pass of its own (see
-- ns.RunOthersCVarPass), to be written back after it: [lowercased cvar] = true.
local othersPass = 0
local overridden = {}
-- They go back next frame, all in one go: not inside the change itself (the
-- game's Settings code guards against that), one timer however many changed.
local BackSoon
do
	local soon = false
	local function Run()
		soon = false
		ns.PlateKeySettle() -- (a nameplate key's press, below: the same timer)
		ns.writeBackOverridden()
	end
	function BackSoon()
		if soon then return end
		soon = true
		C_Timer.After(0, Run)
	end
end

-- Addons whose own writes to the game's settings count as passes of their
-- own (see ns.RunOthersCVarPass) though they can't be wrapped, their code
-- being private (Support/Platynator.lua): [AddOns folder] = true. Told by
-- the file the write came from, and only for a setting held.
ns.OTHERS_CVAR_ADDONS = {}
local function FromOthersAddon()
	if not next(ns.OTHERS_CVAR_ADDONS) then
		return false
	end
	local stack = ns.Stack():gsub("\\", "/")
	for folder in pairs(ns.OTHERS_CVAR_ADDONS) do
		if stack:find("AddOns/" .. folder .. "/", 1, true) then
			return true
		end
	end
	return false
end

-- Who changed a held setting, for the log (a setting has just changed: never
-- run otherwise). The call stack from the write up, past our own check and the
-- game's SetCVar (CvarUtil.lua: a level of its own), [C] and tail call lines
-- (ns.Profiled's own return fn(...) is one: "by tail call", support
-- 2026-12-12). The first addon's file is who, or code run as text (a key
-- binding, a /run: its name or its words where the file would be), with what
-- ran it; the game's files before it are only what it went through (its
-- nameplate key bindings go through its Settings code, as its Settings window
-- does). Only the game's: the first and the last. (Tools/offline/heldcvarwho.lua)
-- Third, for a key: its binding's name.
-- Second, what kind: "ours" (a plain SetCVar of ours, no writingCVar around
-- it; not the dev tests', they stand in for others), "addon", "key" (one of
-- the game's nameplate keys, told by its name: they go through the same
-- Settings code as the options window) or "you" (the game's options, the
-- console, a /run or a macro).
local WhoWroteCVar
do
	local PLATE_KEYS = { ALLNAMEPLATES = "ALLNAMEPLATES", NAMEPLATES = "NAMEPLATES", FRIENDNAMEPLATES = "FRIENDNAMEPLATES" }
	local PASSED = {} -- (our levels between the write and the check)
	for _, file in ipairs({ "Core", "Checks", "Modules", "Profiler" }) do
		PASSED[ADDON_NAME .. "/" .. file .. ".lua"] = true
	end
	PASSED[ADDON_NAME .. "/Plates/FollowGame.lua"] = true -- (asks from its own event)
	function WhoWroteCVar()
		local who, text, through, last, wrote, ours, key, addon
		for line in ns.Stack(4, 40, 10):gmatch("[^\n]+") do
			local name, at = line:match("^%[?(.*)%]:(%d+):")
			if not name then name, at = line:match("^([^%[%]:]+):(%d+):") end
			if name then
				name = name:match('^string "(.*)"$') or name
				if name:find("%.lua$") or name:find("%.xml$") then
					local file = name:gsub("\\", "/"):gsub("^@", ""):gsub("^.*AddOns/", "")
					if file:find("/CvarUtil%.lua$") then
						wrote = true
					elseif PASSED[file] then
						-- (Past the game's SetCVar with nobody named yet: our own code wrote it.)
						ours = ours or (wrote and not (text or through))
					else
						local place = file .. ":" .. at
						local games = file:find("^Blizzard_") or file:find("^Interface/")
						if text then
							who, addon = text .. ", run by " .. place, not games
							break
						elseif not games then
							who, addon = place, true
							ours = ours or (file:find(ADDON_NAME .. "/", 1, true) == 1
								and not file:find(ADDON_NAME .. "/Dev/", 1, true))
							break
						end
						through, last = through or place, place
					end
				elseif not text then
					key = PLATE_KEYS[name] and name
					text = ('"%s":%s (a key binding, /run or other code run as text)'):format(
						ns.Utf8Cut((name:gsub("%s+", " ")), 60), at)
				end
			end
		end
		who = who or text
		local kind = ours and "ours" or addon and "addon" or key and "key" or "you"
		if who then return through and (who .. ", through the game's " .. through) or who, kind, key end
		if not through then return "unknown: the call stack names no file", kind end
		return "the game's " .. through .. (last ~= through and (", from " .. last) or ""), kind
	end
end

-- A setting your change won, changed once more while a set is still on for
-- it: logged with who did it, nothing else. Never our own writes. An addon
-- writing it over and over gets LATER_LINES lines, then one last saying so,
-- till a set takes it afresh: past that, no call stack is read. (A player's
-- log, 2026-12-12: the first change had a line, the later ones none.)
local LATER_LINES = 5
local function LogLaterChange(won)
	if won.lines > LATER_LINES then return end
	local now = GetCVar(won.name)
	if now == nil or SameValue(now, won.value) then return end
	won.value = now
	local who, kind = WhoWroteCVar()
	if kind == "ours" then return end
	won.lines = won.lines + 1
	if won.lines > LATER_LINES then
		ns.Log("cvar", ("%s keeps changing outside the addon: no more lines till Cinematic holds it again"):format(won.name))
	else
		ns.Log("cvar", ("%s changed again to %s outside the addon (by %s)"):format(won.name, tostring(now), who))
	end
end

-- A fight stops a setting being written: the ones the game flags secure
-- (C_CVar.GetCVarInfo), not every nameplate one. On WoW Forever enemy and
-- friendly players' plates aren't flagged (rule forever.cvar.secure-flag).
-- Read once each; no answer: every one of them.
local FightStops
do
	local secure = {} -- [cvar] = flagged
	function FightStops(cvar)
		if not InCombatLockdown() then return false end
		if secure[cvar] == nil then
			local ok, flag
			if C_CVar and C_CVar.GetCVarInfo then ok, flag = pcall(function() return (select(6, C_CVar.GetCVarInfo(cvar))) end) end
			if not ok or type(flag) ~= "boolean" then flag = true end
			secure[cvar] = flag
		end
		return secure[cvar]
	end
	-- One to leave till the fight's end: those, and on Retail the UnitName ones.
	-- They aren't flagged and the write takes, but each also sets off a row of
	-- blocked actions named after us (rule retail.cvar.unitname-fight-blocked).
	-- Not for a logout's give-back: there the value counts, not the noise.
	function ns.CVarFightWaits(cvar)
		return FightStops(cvar) or ns.isRetail and InCombatLockdown() and cvar:find("^UnitName") ~= nil or false
	end
end

-- A nameplate setting CineMode needs on (a cineHold set's), changed by
-- something else while CineMode is on: ours goes back next frame, the hold
-- never let go of. Yours, put back as CineMode ends: the new value if you set
-- it (the game's options, the console, a /run or a macro) or another addon did
-- (as out of CineMode, its change stands after; not the addons written back
-- anyway, ns.OTHERS_CVAR_ADDONS). The game's nameplate keys turn yours over
-- (ns.PlateKeyPressed, below). An addon switching one off over and over: LOOP_MAX write-backs in
-- LOOP_TIME seconds, then its value is left till CineMode next turns on.
-- (Nothing here runs unless a held setting really changed.)
local LOOP_MAX, LOOP_TIME = 5, 10
local afterCine = {} -- [lowercased cvar] = cvar: yours changed in CineMode, put back as it ends
-- You set a held setting in CineMode: yours from now on. Yours from before the
-- Nameplates rows wrote theirs is this one too, as ns.SetYourCVar has it. And
-- the rows' value is dropped: a logout in a fight gives nothing back, and the
-- next login wrote it over yours.
local function YouSet(key, held, now)
	ns.db.savedCVars[held.name] = now
	if ns.lastCinematic then afterCine[key] = held.name end
	local before = ns.db.cvarsBefore
	if before and before[held.name] ~= nil then before[held.name] = now end
	local ours = (ns.chardb or ns.db).cvarsOurs
	if ours and ours[held.name] ~= nil and not SameValue(ours[held.name], now) then
		ns.NoteOwnCVar(held.name, nil)
	end
end
-- The game's nameplate keys in CineMode. With ours always back on, a key only
-- ever finds it on and says off. So a press turns yours over instead, as it
-- would out of CineMode: the enemies', the friendly players', or both (both
-- on: off, else on). The next frame, after the game's own message: where that
-- said the wrong way, the right one. (All nameplates writes two settings: the
-- first one seen settles the press.) plateKey: its binding's name; cvar, now:
-- the setting it changed and to what; held: whether ours goes back on it (else
-- it's yours that changed). Nothing runs without a press. Fix card
-- Tools/audits/2026-12-13-nameplate-keys.md.
do
	local ENEMY = "nameplateShowEnemies"
	local WORD = { NAMEPLATES = "ENEMY", FRIENDNAMEPLATES = "FRIENDLY", ALLNAMEPLATES = "ALL" }
	local pressed = {} -- (key, on, said: the press not settled yet)
	local function IsOn(value) return value ~= nil and tonumber(value) ~= 0 end
	local function Friend()
		return GetCVar("nameplateShowFriendlyPlayers") ~= nil and "nameplateShowFriendlyPlayers" or "nameplateShowFriends"
	end
	local function Yours(cvar)
		local held = heldCVars[cvar:lower()]
		local saved = held and not held.parked and ns.db.savedCVars[cvar]
		return saved or GetCVar(cvar)
	end
	local function SetYours(cvar, value)
		local key = cvar:lower()
		local held = heldCVars[key]
		if held and not held.parked then
			YouSet(key, held, value)
		elseif GetCVar(cvar) ~= nil and not SameValue(GetCVar(cvar), value) and not FightStops(cvar) then
			writingCVar = true
			pcall(SetCVar, cvar, value)
			writingCVar = false
		end
	end
	function ns.PlateKeySettle()
		if not pressed.key then return end
		local plateKey, on = pressed.key, pressed.on
		pressed.key = nil
		if plateKey ~= "FRIENDNAMEPLATES" then SetYours(ENEMY, on and "1" or "0") end
		if plateKey ~= "NAMEPLATES" then SetYours(Friend(), on and "1" or "0") end
		-- (Right already: the way it went, and for on, Always show nameplates as you have it.)
		local always = IsOn(Yours("nameplateShowAll"))
		if pressed.said == on and (not on or always == IsOn(GetCVar("nameplateShowAll"))) or not UIErrorsFrame then return end
		local words = _G["NAMEPLATES_MESSAGE_" .. WORD[plateKey] .. (not on and "_OFF" or always and "_ON" or "_ON_AUTO")]
		if words then
			pcall(UIErrorsFrame.Clear, UIErrorsFrame) -- (the wrong one goes)
			UIErrorsFrame:AddMessage(words, 1, 1, 0)
		end
	end
	function ns.PlateKeyPressed(plateKey, cvar, now, held)
		if pressed.key then return end
		-- (Yours before the press: one not held has changed already.)
		local function Was(each)
			if not held and each == cvar then return not IsOn(now) end
			return IsOn(Yours(each))
		end
		pressed.key, pressed.said = plateKey, IsOn(now)
		-- (A fight that keeps ours from going back: the key's own value stays
		-- till it's over, so yours goes the way it says.)
		if held and FightStops(cvar) then pressed.on = pressed.said
		elseif plateKey == "NAMEPLATES" then pressed.on = not Was(ENEMY)
		elseif plateKey == "FRIENDNAMEPLATES" then pressed.on = not Was(Friend())
		else pressed.on = not (Was(ENEMY) and Was(Friend())) end
		BackSoon()
	end
	-- A key changing one CineMode doesn't hold on: for All nameplates the other,
	-- held, may read on already, so no change of it tells of the press.
	function ns.PlateKeyUnheld(key)
		local cvar = PLATE_KEY_CVARS[key]
		if not cvar or not ns.lastCinematic or pressed.key then return end
		local _, _, plateKey = WhoWroteCVar()
		if plateKey and not (ns.follow and ns.follow.KeyPressed(plateKey, cvar, GetCVar(cvar), false)) then
			ns.PlateKeyPressed(plateKey, cvar, GetCVar(cvar), false)
		end
	end
end
local function CineHoldChanged(key, held, now)
	if held.gaveUp then
		if held.gaveUp == "theirs" then ns.db.savedCVars[held.name] = now end
		return
	end
	if now == held.seen then return end -- (one write, checked twice: its event, then the hook)
	held.seen = now
	local who, kind, plateKey = WhoWroteCVar()
	-- (Its page respecting the game's options: the key turns yours over there, Plates/FollowGame.lua;
	-- else here, as for any other key.)
	if plateKey and not (ns.follow and ns.follow.KeyPressed(plateKey, held.name, now, true)) then
		ns.PlateKeyPressed(plateKey, held.name, now, true)
	end
	held.byAddon = kind == "addon" and (FromOthersAddon() and "listed" or "theirs") or nil
	local yours = kind ~= "key" and held.byAddon ~= "listed"
	if yours and kind == "you" then
		YouSet(key, held, now)
	elseif yours then
		ns.db.savedCVars[held.name] = now
		afterCine[key] = held.name
	end
	local back = not SameValue(now, held.value)
	overridden[key] = back and "cine" or nil
	ns.Log("cvar", ("%s changed to %s outside the addon in CineMode (by %s): %s%s"):format(held.name, tostring(now), who,
		not back and "ours already" or ns.CVarFightWaits(held.name) and "ours back after the fight" or "ours goes back",
		plateKey and ", yours turned over" or yours and ", yours is this once CineMode ends" or ""))
	if back then BackSoon() end
end

-- Yours set to value by one of the game's nameplate keys in CineMode: where
-- it's held, what's put back as it's let go; else written.
function ns.SetYoursInCine(cvar, value)
	local now, held = GetCVar(cvar), heldCVars[cvar:lower()]
	if now == nil then return end
	if held and not held.parked then
		YouSet(cvar:lower(), held, value)
	elseif not SameValue(now, value) and not FightStops(cvar) then
		SetCVar(cvar, value)
	end
end

-- Whether the change being made now is the player's, from the game's own
-- Settings window (its code, Blizzard_Settings*, in the stack), and not its
-- Defaults button: SettingsPanel:CheckIsSettingDefaults() is true while the
-- window resets options (Blizzard_SettingsPanel.lua), and a reset is no
-- choice of yours. Only the kept sets ask (a pick of their page).
local function SettingsTick()
	local panel = _G.SettingsPanel
	if panel and panel.CheckIsSettingDefaults then
		local ok, defaults = pcall(panel.CheckIsSettingDefaults, panel)
		if ok and defaults then return false end
	end
	return ns.Stack(2, 40, 0):gsub("\\", "/"):find("AddOns/Blizzard_Settings", 1, true) ~= nil
end
ns.SettingsTick = SettingsTick

-- The kept sets of this setting with a pick of their page (onPlayerChange):
-- your tick in the game's Settings window turns the pick to The game's, as
-- for a plate pick, and the value stands. (Combat Text Style's "Game's ...
-- numbers off/on": the page's kept sets wrote your tick back to the page's
-- value for good, the user 2026-12-21: Damage under Text on Target.)
local function KeptPicks(cvar, held)
	local picks
	for set in pairs(activeCVars[cvar] or {}) do
		if set.keep and set.onPlayerChange then
			picks = picks or {}
			picks[#picks + 1] = set
		end
	end
	if held.set and held.set.onPlayerChange and not held.set.keep then
		picks = picks or {}
		picks[#picks + 1] = held.set
	end
	return picks
end

local function CheckHeldCVar(name)
	if writingCVar or type(name) ~= "string" then
		return
	end
	local key = name:lower()
	local held = heldCVars[key]
	if not held then
		if unheldWatch[key] then
			if yoursNow[key] then LogLaterChange(yoursNow[key]) end
			ns.PlateKeyUnheld(key)
		end
		return
	end
	if held.parked then
		-- (The game's Nameplates page is open, yours in place: what changes is yours.)
		local now = GetCVar(held.name)
		if othersPass == 0 and now ~= nil and not SameValue(now, ns.db.savedCVars[held.name]) and not FromOthersAddon() then
			held.parked = "changed"
			YouSet(key, held, now)
			ns.Log("cvar", ("%s set to %s with the game's Nameplates page open: yours"):format(held.name, tostring(now)))
		end
		return
	end
	if othersPass > 0 then
		overridden[key] = overridden[key] or true
		return
	end
	local now = GetCVar(held.name)
	if held.set.cineHold and ns.lastCinematic then
		if now ~= nil and (overridden[key] or held.gaveUp or not SameValue(now, held.value)) then
			CineHoldChanged(key, held, now)
		end
		return
	end
	if FromOthersAddon() then
		-- (Written back once its write is done: ns.writeBackOverridden, below.)
		overridden[key] = true
		BackSoon()
		return
	end
	local picks
	if now ~= nil and not SameValue(now, held.value) and (held.keep or HeldKept(held.name)) then
		picks = KeptPicks(held.name, held)
		if picks and not SettingsTick() then picks = nil end
	end
	if now ~= nil and not SameValue(now, held.value) and not picks and (held.keep or HeldKept(held.name)) then
		overridden[key] = "keep"
		BackSoon()
		return
	end
	if now ~= nil and not SameValue(now, held.value) then
		heldCVars[key] = nil
		ns.db.savedCVars[held.name] = nil
		if activeCVars[held.name] then YoursNow(held.name) end
		ns.PlateKeyUnheld(key)
		ns.Log("cvar", ("%s changed to %s outside the addon: left as is (by %s)"):format(held.name, tostring(now), WhoWroteCVar()))
		-- (A hold that is one of our own settings, a Style page's "The game's" or a pick (the game's
		-- nameplate settings: PlateHealthStyle.lua): that setting turns to The game's, so the next
		-- login doesn't take the hold again over the player's change. Only a change made in the game's
		-- own Settings window (its code, Blizzard_Settings_Shared / Blizzard_SettingsDefinitions_*, in
		-- the stack): another addon, a /run, the console or other game code only let the hold go for
		-- the session, as before b5bb7995 (any of them turned the pick to The game's for good). The
		-- user, checkup 2026-12-11; fix card Tools/audits/2026-12-11-plate-holds-settings-only.md.)
		local set = held.set
		if picks then
			-- (A kept set's pick: the Settings window's tick, checked above.)
			for _, pick in ipairs(picks) do
				local ok, err = pcall(pick.onPlayerChange, held.name, now)
				if not ok then ns.Log("cvar", "a hold's player-change step failed: " .. tostring(err)) end
			end
		elseif set and set.onPlayerChange then
			if ns.Stack(2, 40, 0):gsub("\\", "/"):find("AddOns/Blizzard_Settings", 1, true) then
				local ok, err = pcall(set.onPlayerChange, held.name, now)
				if not ok then ns.Log("cvar", "a hold's player-change step failed: " .. tostring(err)) end
			else
				ns.Log("cvar", ("%s: not the game's Settings window: ours let go for this session only"):format(held.name))
			end
		end
	end
end

-- (The game's SetCVar calls C_CVar.SetCVar (Forever's Blizzard_SharedXMLBase
-- CvarUtil.lua), so both hooks ran for one write: the same check twice, two
-- calls in the profiler. SetCVar's hook skips the write its C_CVar.SetCVar
-- hook just checked: the hook right before it, the same setting, this frame.
-- A client whose SetCVar doesn't forward has no such hook before it. 2026-11-28 audit.)
local cvarHook = { Check = ns.Profiled("SetCVar hook", CheckHeldCVar) }
ns.heldCVarCheck = CheckHeldCVar -- (offline: Tools/offline/heldcvarwho.lua counts what it costs)
function cvarHook.ViaC(name)
	cvarHook.name, cvarHook.at = name, GetTime()
	cvarHook.Check(name)
end
function cvarHook.Global(name)
	local forwarded = cvarHook.name == name and cvarHook.at == GetTime()
	cvarHook.name = nil
	if not forwarded then cvarHook.Check(name) end
end
if C_CVar and C_CVar.SetCVar then
	hooksecurefunc(C_CVar, "SetCVar", cvarHook.ViaC)
end
hooksecurefunc("SetCVar", cvarHook.Global)
-- Changes made outside Lua (console commands) only show up as this event.
local heldWatcher = CreateFrame("Frame")
heldWatcher:RegisterEvent("CVAR_UPDATE") -- (its script is below)

-- Whether a set has this setting switched off for now (and will put it back).
function ns.IsCVarHeld(cvar)
	return heldCVars[cvar:lower()] ~= nil
end

-- Called after each setting the addon writes, with its name: for addons that
-- keep their own copy of settings (see Support/Plater.lua).
ns.cvarWrittenHooks = {}

-- A camera speed setting the addon wrote (a crawl for a slow move, a swing
-- speed): noted, so the watch below can tell one of ours left behind from a
-- low speed you set yourself (/console cameraYawMoveSpeed 30), which stays.
function ns.NoteOwnSpeed(cvar, value)
	if ns.db and ns.db.ownSpeeds and cvar:find("Speed$") then
		ns.db.ownSpeeds[cvar] = tonumber(value)
	end
	ns.NoteOwnCameraWrite(cvar, value)
end

-- Our own camera writes (the cameras' speeds, the Shoulder Cam's offset and
-- turn strengths), so the CVAR_UPDATE each one sends doesn't wake what waits
-- on the player's settings: the update tick's second half, the director, the
-- Shoulder Cam's self select and its resting driver. A camera at work writes
-- many a second (the run camera ~23, a Shoulder Cam turn two a frame), and
-- each woke them all (/perf 2026-12-06). Told apart by value: the setting
-- still holding what we last wrote is ours, so a change from anyone else (the
-- player, another addon) still wakes them, whether the event comes inside
-- SetCVar or after. (ns.perfOld.ownCameraWake: every one wakes them, as before.)
local ownCameraWrites = {} -- (lower-cased name -> the value we last wrote, as text)
function ns.NoteOwnCameraWrite(cvar, value)
	if type(cvar) == "string" then ownCameraWrites[cvar:lower()] = tostring(value) end
end
function ns.IsOwnCameraWrite(name)
	if type(name) ~= "string" or (ns.perfOld and ns.perfOld.ownCameraWake) then return false end
	local mine = ownCameraWrites[name:lower()]
	if mine == nil then return false end
	local ok, now = pcall(GetCVar, name)
	if not ok or now == nil then return false end
	return now == mine or (tonumber(now) ~= nil and tonumber(now) == tonumber(mine))
end

-- WoW Forever's gamepad UI lays temporary values of its own over these
-- settings, and these are the values (the game's Blizzard_Gamepad/Core.lua;
-- engine rule forever.gamepad.softtarget-temp). While it's on, GetCVar reads
-- the game's value, not yours, and SetCVar stores under it with nothing to
-- see. Saving "yours" there kept the game's, and yours was lost for good: so
-- while it's on ours aren't written, nor yours saved (ns.PadLays). Switching
-- it on or off reloads the UI, so none is held across that. A set with
-- padTemps = true lays its own temporary value over the game's instead.
-- (Tools/padcheck.py: a feature that names one is in its ledger;
-- Tools/offline/gamepadcvarsmatrix.lua: every set, with it on and off.)
ns.PAD_LAID = { SoftTargetEnemy = "1", SoftTargetFriend = "0", SoftTargetIconEnemy = "0", SoftTargetIconFriend = "0",
	SoftTargetWithLocked = "1", SoftTargetMatchLocked = "1", SoftTargetIconInteract = "1",
	SoftTargetNameplateEnemy = "0", SoftTargetNameplateInteract = "0", SoftTargetTooltipEnemy = "0",
	SoftTargetTooltipFriend = "0", SoftTargetInteract = "1", SoftTargetInteractRange = "20",
	SoftTargetIconGameObject = "1", SoftTargetEnemyArc = "1", SoftTargetFriendArc = "2", SoftTargetInteractArc = "1",
	SoftTargetForce = "0", SoftTargetNameplateSize = "20", TargetAutoEnemy = "1", TargetAutoFriend = "1",
	TargetEnemyAttacker = "1", TargetAutoLock = "1", CameraFollowYawSpeed = "1.0", CameraFollowPitchSpeed = "0.5",
	CameraFollowPitchStrength = "1.0", CameraFollowPitchDeadZone = "0.0", CameraReduceUnexpectedMovement = "0",
	CameraKeepCharacterCentered = "1" }
function ns.PadLays(cvar)
	return ns.PAD_LAID[cvar] ~= nil and ns.GamepadUIOn()
end
-- Our temporary value over the game's (nil: the game's back). Returns whether
-- it reads so. One the game won't take isn't tried again this session.
local tempRefused = {}
function ns.LayPadTemp(cvar, value)
	value = value or ns.PAD_LAID[cvar]
	if GetCVar(cvar) == value then return true end
	if tempRefused[cvar] or not (C_CVar and C_CVar.SetTempCVar) or ns.CVarFightStops(cvar) then return false end
	local ok, err = pcall(C_CVar.SetTempCVar, cvar, value)
	local took = ok and GetCVar(cvar) == value
	tempRefused[cvar] = not took or nil
	ns.Log("cvar", ("%s: %s laid over the gamepad UI's%s"):format(cvar, value,
		took and "" or ", refused: " .. tostring(err or GetCVar(cvar))))
	return took
end

-- (A write of the value it has already: not sent, 2026-12-03 spike hunt. At
-- each fight's end and the next pull 2 of the 6 enemy name writes were
-- 0 -> 0 (log 20:13:29, recording forever-1796346838), each a SetCVar the
-- game pays for in that one frame. The game sends no CVAR_UPDATE for one, so
-- nothing of ours or another addon's waited on it. ns.perfOld.cvarSameWrite:
-- written as before.)
-- (Not one the gamepad UI lays its own value over, below: what reads back may
-- be the game's, with ours still stored under it.)
local function SameCVar(cvar, value)
	if ns.perfOld and ns.perfOld.cvarSameWrite or ns.PAD_LAID[cvar] then return false end
	local now = GetCVar(cvar)
	return now ~= nil and value ~= nil and tostring(now) == tostring(value)
end
ns.SameCVarValue = SameCVar -- (offline: Tools/offline/cvarsamewrite.lua)

local function WriteCVar(cvar, value)
	-- (pcall: a write that errors still lets the flag go, or the held
	-- settings' change check above stayed off for the session. The error
	-- goes on to the caller as before.)
	writingCVar = true
	-- (The game's own time for it, while profiling: 2026-12-03, about 0.5 ms
	-- a name setting at a fight's change, untimed till now.)
	local started = ns.profiling and debugprofilestop()
	local ok, err = pcall(SetCVar, cvar, value)
	if started then
		ns.ProfileAdd("SetCVar (the game's)", debugprofilestop() - started, 0, started)
		ns.ProfileCount("CVar writes")
		-- (Which ones, profiling only: a pull's two writes, ~1 ms each, went
		-- unnamed, /perf 2026-12-04.)
		ns.ProfileCount("CVar written: " .. tostring(cvar))
	end
	writingCVar = false
	if not ok then error(err, 0) end
	for _, hook in ipairs(ns.cvarWrittenHooks) do
		hook(cvar)
	end
end

-- Held settings changed in another addon's pass written back. Plate and name
-- settings wait for the end of a fight.
-- (Those CineMode needs on, "cine": only the ones the game flags, FightStops.
-- One written in a fight that didn't take waits for its end too.)
local function WriteBackCine(key, held)
	if ns.CVarFightWaits(held.name) or (held.fightNo and InCombatLockdown()) then return end
	held.seen, held.fightNo = nil, nil
	if SameValue(GetCVar(held.name), held.value) then
		overridden[key] = nil
		return
	end
	if held.byAddon then
		-- (On for Duel Vision alone: it lets go at so many, however slowly they come.)
		if ns.DuelPlatesRefused and ns.DuelPlatesRefused(held.name, LOOP_MAX) then return end
		local now = GetTime()
		if not held.backAt or now - held.backAt >= LOOP_TIME then held.backAt, held.backs = now, 0 end
		if held.backs >= LOOP_MAX then
			held.gaveUp = held.byAddon
			overridden[key] = nil
			ns.Log("cvar", ("%s: another addon keeps changing it, left as it is till CineMode next turns on"):format(held.name))
			return
		end
		held.backs = held.backs + 1
	end
	ns.NoteOwnSpeed(held.name, held.value)
	WriteCVar(held.name, held.value)
	if SameValue(GetCVar(held.name), held.value) then
		overridden[key] = nil
		ns.Log("cvar", ("%s put back to %s: CineMode needs it on"):format(held.name, tostring(held.value)))
	else
		held.fightNo = InCombatLockdown() or nil
		if not held.fightNo then overridden[key] = nil end
		ns.Log("cvar", ("%s: the game didn't take it back to %s%s"):format(held.name, tostring(held.value),
			held.fightNo and " in this fight: again after it" or ""))
	end
end
local function WriteBackOverridden()
	for key, why in pairs(overridden) do
		local held = heldCVars[key]
		if not held or held.parked then
			overridden[key] = nil
		elseif why == "cine" then
			WriteBackCine(key, held)
		elseif not ((held.name:find("^nameplate") or held.name:find("^UnitName") or held.name:find("^SoftTarget")) and InCombatLockdown()) then
			overridden[key] = nil
			if not SameValue(GetCVar(held.name), held.value) then
				ns.Log("cvar", ("%s changed %s: put back to %s"):format(held.name,
					why == "keep" and "outside the addon (its page holds it)" or "by another addon", tostring(held.value)))
				ns.NoteOwnSpeed(held.name, held.value)
				WriteCVar(held.name, held.value)
			end
		end
	end
end
ns.writeBackOverridden = WriteBackOverridden

-- The game's own Nameplates options page, open in CineMode: what it shows is
-- yours, not ours, and what you set there is yours. Ours come back as it
-- closes. (Support 2026-12-12: it showed CineMode's values, so a box that
-- already looked right got no click, and yours from before came back as
-- CineMode ended.) A hold is only parked, never let go of: heldCVars keeps it,
-- marked, and savedCVars follows what you set. Told by the window's own events
-- (its shown state is secret on WoW Forever), and by the left list line's
-- click, before the page is drawn (Options.lua): its NPC Names list doesn't
-- follow a setting changed after. Only settings that page shows, and not one
-- a Style page holds as a pick (a change there turns the pick to The game's,
-- CheckHeldCVar). Nothing runs till an options page is picked.
local TakeHold -- (a set's value written and held, or parked while the page is open)
do
	local PAGE = {}
	for _, cvar in ipairs({ "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyMinions", "nameplateShowEnemyMinus",
		"nameplateShowFriendlyPlayers", "nameplateShowFriendlyPlayerMinions", "nameplateShowOnlyNameForFriendlyPlayerUnits",
		"nameplateShowFriendlyNPCs", "nameplateShowOffscreen", "UnitNameOwn", "UnitNameNPC", "UnitNameHostleNPC",
		"UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName", "UnitNameNonCombatCreatureName",
		"UnitNameFriendlyPlayerName", "UnitNameFriendlyMinionName", "UnitNameEnemyPlayerName", "UnitNameEnemyMinionName" }) do
		PAGE[cvar:lower()] = true
	end
	local pageOpen, picked = false, false
	local function OnPage(key, set)
		return PAGE[key] and set.playerWins and not set.keep and not set.onPlayerChange
	end
	function TakeHold(cvar, set, value)
		local key = cvar:lower()
		local parked = pageOpen and OnPage(key, set) and ns.db.savedCVars[cvar] ~= nil or nil
		if not parked then
			ns.NoteOwnSpeed(cvar, value)
			if not SameCVar(cvar, value) then WriteCVar(cvar, value) end
		end
		if set.playerWins then
			heldCVars[key] = { name = cvar, value = value, keep = set.keep, set = set, parked = parked }
		end
	end
	local function Park(held)
		local yours = ns.db.savedCVars[held.name]
		if yours == nil then return true end
		held.parked = true
		if not SameCVar(held.name, yours) then WriteCVar(held.name, yours) end
		if SameValue(GetCVar(held.name), yours) then return true end
		held.parked = nil
		return false
	end
	local function Unpark(key, held)
		if held.parked == "changed" and not ns.lastCinematic then
			-- (CineMode ended meanwhile: your change wins, as out of it.)
			heldCVars[key], ns.db.savedCVars[held.name] = nil, nil
			if activeCVars[held.name] then YoursNow(held.name) end
			return true
		end
		if not SameCVar(held.name, held.value) then WriteCVar(held.name, held.value) end
		if not SameValue(GetCVar(held.name), held.value) then return false end
		held.parked, held.seen = nil, nil
		return true
	end
	local function Sync(clicked)
		ns.platesPageDue = nil
		local keys = {}
		for key, held in pairs(heldCVars) do
			if held.parked and not pageOpen or pageOpen and ns.lastCinematic and not held.parked and OnPage(key, held.set) then
				keys[#keys + 1] = key
			end
		end
		local done = 0
		for _, key in ipairs(keys) do
			local held = heldCVars[key]
			if held then
				local ok = not ns.CVarFightWaits(held.name)
				if ok then
					if pageOpen then ok = Park(held) else ok = Unpark(key, held) end
				end
				if ok then done = done + 1 elseif InCombatLockdown() then ns.platesPageDue = true end
			end
		end
		if #keys > 0 then
			ns.Log("cvar", ("the game's Nameplates page or search %s%s: %d of %d settings %s%s"):format(pageOpen and "open" or "closed",
				clicked and " (its line clicked)" or "", done, #keys, pageOpen and "back to yours while it's open" or "held again", ns.platesPageDue and ", the rest after the fight" or ""))
		end
	end
	ns.SyncPlatesPage = Sync
	-- The window's search box lists the same settings, and a search picks no
	-- page (the game's OnSearchTextChanged draws the list and sends no event):
	-- it showed CineMode's values, and a click there turned yours off (B230,
	-- 2026-12-27). So yours are in place from the click into the box, before a
	-- result is drawn, till it's left empty or the window closes.
	local searching = false
	local function Settle()
		local open = picked or searching
		if pageOpen ~= open then
			pageOpen = open
			Sync()
		end
	end
	local HookSearch
	do
		local hooked = false
		local function Ask(box, method)
			local ok, value = pcall(box[method], box)
			if not ok or (issecretvalue and issecretvalue(value)) then return nil end
			return value
		end
		local function Look(box)
			local text = Ask(box, "GetText")
			searching = Ask(box, "HasFocus") == true or (text ~= nil and text ~= "")
			if searching then Settle() elseif pageOpen and not picked then C_Timer.After(0, Settle) end
		end
		-- (From the first page shown, which the window sends as it opens: nothing before.)
		function HookSearch()
			local box = not hooked and _G.SettingsPanel and _G.SettingsPanel.SearchBox
			if not box then return end
			hooked = true
			for _, script in ipairs({ "OnEditFocusGained", "OnEditFocusLost", "OnTextChanged" }) do box:HookScript(script, Look) end
		end
	end
	local function IsPlatesPage(category)
		local id = _G.Settings and _G.Settings.NAMEPLATE_OPTIONS_CATEGORY_ID
		if id == nil or type(category) ~= "table" or not category.GetID then return false end
		local ok, its = pcall(category.GetID, category)
		return ok and not (issecretvalue and issecretvalue(its)) and its == id
	end
	-- (A line of the left list about to be clicked: the page's before it's drawn.)
	function ns.PlatesPageClick(category)
		if pageOpen or not IsPlatesPage(category) then return end
		pageOpen = true
		Sync(true)
		C_Timer.After(0, Settle) -- (the click didn't open it after all: ours again)
	end
	local events = _G.EventRegistry
	if events and events.RegisterCallback then
		events:RegisterCallback("Settings.CategoryChanged", function(_, category)
			picked = IsPlatesPage(category)
			HookSearch()
			if picked then Settle() elseif pageOpen then C_Timer.After(0, Settle) end
		end, "CinematicPlatesPage")
		events:RegisterCallback("SettingsPanel.OnHide", function()
			picked, searching = false, false
			if pageOpen then C_Timer.After(0, Settle) end
		end, "CinematicPlatesPage")
	end
end
heldWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")
heldWatcher:SetScript("OnEvent", ns.Profiled("CVAR_UPDATE event", function(_, event, name)
	if event == "PLAYER_REGEN_ENABLED" then
		-- (CineMode went on or off in the fight: its step waited, yours first.)
		if ns.cineHoldsDue and ns.plates and ns.plates.FriendsYours then ns.plates.FriendsYours(ns.lastCinematic) end
		if ns.platesPageDue then ns.SyncPlatesPage() end
		WriteBackOverridden()
	else
		CheckHeldCVar(name)
	end
end))

-- Runs fn(...), an addon setting the game's settings of its own accord (not
-- the player's doing): settings held meanwhile stay held and are written back
-- after it, rather than let go.
function ns.RunOthersCVarPass(fn, ...)
	othersPass = othersPass + 1
	local results = { pcall(fn, ...) }
	othersPass = othersPass - 1
	if othersPass == 0 then
		WriteBackOverridden()
	end
	if not results[1] then
		error(results[2], 0)
	end
	return unpack(results, 2)
end

-- Every set of game settings the addon holds, for the dev copy's Held Game
-- Settings page (HeldSettingsPage.lua): named where it's made, or listed the
-- first time it's applied. label and why: what it is and what it's for (nil
-- keeps what it has). Returns the set.
ns.cvarSets = {}
function ns.CVarSet(label, why, set)
	set.label, set.why = label or set.label, why or set.why
	if not set.listed then
		set.listed = true
		ns.cvarSets[#ns.cvarSets + 1] = set
	end
	return set
end

-- The cineHold set to have on over your own change now (nil: none): on, with
-- no other set holding the setting at another value (dungeons' friendly plates
-- off, every plate off), nor yours kept.
local function CineSetFor(cvar)
	local found
	for set in pairs(activeCVars[cvar] or {}) do
		if not set.cineHold then return nil end
		found = set
	end
	if found and (ns.db.cvarsLeftAlone or {})[cvar] then return nil end
	return found
end
-- Your change stood (made out of CineMode): ours taken again, yours put back
-- as CineMode ends.
local function TakeAgain(cvar, set)
	local key, value = cvar:lower(), set.values[cvar]
	local yours = GetCVar(cvar)
	ns.db.savedCVars[cvar] = yours
	afterCine[key] = cvar
	NotYoursNow(key)
	ns.LogDetail("cvar", ("%s %s -> %s, CineMode again"):format(cvar, tostring(yours), tostring(value)))
	TakeHold(cvar, set, value)
end

-- CineMode just came on (cinematic) or went off, or a fight it did so in
-- ended (Effects.lua's ns.plates.FriendsYours). On: each cineHold setting
-- your own change still stands for (a row keeps its set on out of CineMode,
-- so it isn't taken afresh) is ours again. Off: one you changed in CineMode,
-- its set still on, is yours again. Returns whether any was taken.
function ns.CineHolds(cinematic)
	if InCombatLockdown() then
		ns.cineHoldsDue = true
		return false
	end
	ns.cineHoldsDue = nil
	local taken = false
	if cinematic then
		for _, won in pairs(yoursNow) do
			local set = CineSetFor(won.name)
			if set then
				TakeAgain(won.name, set)
				taken = true
			end
		end
	else
		for key, cvar in pairs(afterCine) do
			local held, yours = heldCVars[key], ns.db.savedCVars[cvar]
			if held and held.set.cineHold and yours ~= nil and not SameValue(yours, held.value) then
				heldCVars[key], overridden[key] = nil, nil
				ns.db.savedCVars[cvar] = nil
				ns.LogDetail("cvar", ("%s back to %s, yours (%s still on)"):format(cvar, tostring(yours),
					tostring(held.set.label)))
				if not SameCVar(cvar, yours) then WriteCVar(cvar, yours) end
				YoursNow(cvar)
			end
			afterCine[key] = nil
		end
	end
	-- (One left to an addon that kept changing it: ours again.)
	for key, held in pairs(heldCVars) do
		if held.gaveUp then
			held.gaveUp, held.backAt, held.seen = nil, nil, nil
			overridden[key] = cinematic and "cine" or true
			BackSoon()
		end
	end
	return taken
end

function ns.ApplyCVarSet(set, want)
	if (set.active or false) == want then
		return
	end
	if set.secure and InCombatLockdown() then
		return -- try again once combat ends
	end
	-- (None taken between a reset and its reload: yours is back, and its note wiped, ns.ResetAddon.)
	if want and ns.resetUnderWay then return end
	set.active = want
	-- (For the page: when it last took hold or let go, and how often.)
	ns.CVarSet(nil, nil, set)
	if want then
		set.heldAt, set.holds = GetTime(), (set.holds or 0) + 1
	else
		set.letGoAt = GetTime()
	end
	local leftAlone = ns.db.cvarsLeftAlone or {}
	-- (WoW Forever: writing a Minions setting moves that side's pets, guardians
	-- and totems with it. So yours are all read before the first write, and the
	-- Minions go first in a take and a let go, the others after them, written
	-- as asked: kit runs q0b35, q9138, 2026-12-16, EnemyTotems and
	-- FriendlyPlayerPets taken as 1 after Minions was written, the put back's
	-- Minions 0 undoing the guardians and totems it had just put back.)
	if want then
		for cvar in pairs(set.values) do
			if not leftAlone[cvar] and ns.db.savedCVars[cvar] == nil and not ns.PadLays(cvar) then
				local original = GetCVar(cvar)
				if original ~= nil then ns.db.savedCVars[cvar] = original end
			end
		end
	end
	for pass = 1, 2 do for cvar, value in pairs(set.values) do if (pass == 1) == (cvar:find("Minions$") ~= nil) then
		-- (Two sets can hold one setting, sharing one saved value of yours:
		-- the last to let go puts yours back. One letting go before then
		-- writes the other's value, and leaves yours saved.)
		local holders = activeCVars[cvar] or {}
		holders[set] = want or nil
		if not want and set.padTemps and ns.PadLays(cvar) then ns.LayPadTemp(cvar, nil) end
		activeCVars[cvar] = next(holders) and holders or nil
		local other = next(holders)
		if leftAlone[cvar] then
			-- (Yours kept on the Game Settings page: still counted as held, so
			-- Ours there can write it at once, but never written.)
			heldCVars[cvar:lower()] = nil
		elseif want then
			local original = GetCVar(cvar)
			NotYoursNow(cvar:lower()) -- (a hold taken afresh: yours as it is now saved below)
			if ns.PadLays(cvar) then
				if set.padTemps then ns.LayPadTemp(cvar, value) end
			elseif original ~= nil then
				if ns.db.savedCVars[cvar] == nil then
					ns.db.savedCVars[cvar] = original
				end
				ns.LogDetail("cvar", ("%s %s -> %s"):format(cvar, tostring(original), tostring(value)))
				TakeHold(cvar, set, value)
			end
		elseif other and yoursNow[cvar:lower()] and ns.lastCinematic and CineSetFor(cvar) then
			-- (What held it off let go, and CineMode needs it on.)
			TakeAgain(cvar, CineSetFor(cvar))
		elseif other and yoursNow[cvar:lower()] then
			-- (Your change won while both held it: the other's value not
			-- written over yours, nor held again.)
			heldCVars[cvar:lower()] = nil
			ns.LogDetail("cvar", ("%s left as yours (%s), %s still on"):format(cvar, tostring(GetCVar(cvar)),
				tostring(other.label)))
		elseif other then
			heldCVars[cvar:lower()] = nil
			local theirs = other.values[cvar]
			if theirs ~= nil and not ns.PadLays(cvar) then
				ns.LogDetail("cvar", ("%s -> %s (still held: %s)"):format(cvar, tostring(theirs),
					tostring(other.label)))
				TakeHold(cvar, other, theirs)
			end
		else
			heldCVars[cvar:lower()] = nil
			NotYoursNow(cvar:lower())
			if ns.db.savedCVars[cvar] ~= nil then
				ns.LogDetail("cvar", ("%s back to %s"):format(cvar, tostring(ns.db.savedCVars[cvar])))
				if not SameCVar(cvar, ns.db.savedCVars[cvar]) then WriteCVar(cvar, ns.db.savedCVars[cvar]) end
				ns.db.savedCVars[cvar] = nil
			end
		end
	end end end
end

-- The Game Settings page (GameSettingsPage.lua): the set holding a setting
-- now (nil: none), and your lasting choice per setting. Keep yours: your
-- value back now and the addon never writes it again (db.cvarsLeftAlone),
-- until Ours: ours written again at once if a set holds it now (yours
-- saved first, even after you changed it yourself and the set let it go),
-- else the next time one takes hold. Returns false in a fight for plate
-- and name settings (the game won't change them then).
function ns.CVarHolder(cvar)
	return activeCVars[cvar] and next(activeCVars[cvar]) or nil
end

do
local function SecureCVar(cvar)
	-- (Soft targeting too: Tools/errors/known.lua, softtarget-held-in-fight.)
	return cvar:find("^nameplate") or cvar:find("^UnitName") or cvar:find("^SoftTarget")
end

function ns.KeepYourCVar(cvar)
	if SecureCVar(cvar) and InCombatLockdown() then
		return false
	end
	ns.db.cvarsLeftAlone[cvar] = true
	heldCVars[cvar:lower()], overridden[cvar:lower()], afterCine[cvar:lower()] = nil, nil, nil
	local yours = ns.db.savedCVars[cvar]
	if yours ~= nil then
		ns.db.savedCVars[cvar] = nil
		if ns.PAD_LAID[cvar] or not SameValue(GetCVar(cvar), yours) then
			ns.Log("cvar", ("%s: yours kept (%s), from the Game Settings page"):format(cvar, tostring(yours)))
			WriteCVar(cvar, yours)
		end
	end
	if ns.ApplyProfileSwitches then ns.ApplyProfileSwitches() end
	return true
end

function ns.UseOurCVar(cvar)
	if SecureCVar(cvar) and InCombatLockdown() then
		return false
	end
	ns.db.cvarsLeftAlone[cvar] = nil
	NotYoursNow(cvar:lower()) -- (ours again: the sets holding it write theirs as they let go)
	afterCine[cvar:lower()] = nil -- (nor yours put back as CineMode ends: ns.CineHolds)
	local set = ns.CVarHolder(cvar)
	local ours = set and set.values[cvar]
	if ours ~= nil and GetCVar(cvar) ~= nil and not ns.PadLays(cvar) then
		if not SameValue(GetCVar(cvar), ours) then
			if ns.db.savedCVars[cvar] == nil then
				ns.db.savedCVars[cvar] = GetCVar(cvar)
			end
			ns.Log("cvar", ("%s: ours again (%s), from the Game Settings page"):format(cvar, tostring(ours)))
			WriteCVar(cvar, ours)
		end
		if set.playerWins then
			heldCVars[cvar:lower()] = { name = cvar, value = ours, keep = set.keep, set = set }
		end
	end
	if ns.ApplyProfileSwitches then ns.ApplyProfileSwitches() end
	return true
end

-- "Use ours" or "Keep yours" undone on a setting you had changed yourself while a set holds it: your value stands again, as
-- when you changed it (the write is read as yours: CheckHeldCVar lets go of the hold). value, saved: the game's and
-- savedCVars' from before the pick. False in a fight for plate and name settings. Cost: a click.
function ns.PutBackYourChange(cvar, value, saved)
	if SecureCVar(cvar) and InCombatLockdown() then
		return false
	end
	ns.db.cvarsLeftAlone[cvar] = nil
	if value ~= nil and not SameValue(GetCVar(cvar), value) then
		ns.Log("cvar", ("%s: your change back (%s), undone on the Game Settings page"):format(cvar, tostring(value)))
		SetCVar(cvar, value)
	end
	ns.db.savedCVars[cvar] = saved
	return true
end

-- The Game Settings page's Yours column: your own value for a setting, set
-- there. While a set holds it (ours written, yours saved to put back), the
-- saved one becomes this: written now it would read as your own change and
-- let go of the hold early. Else written now (kept as yours stays kept).
-- False in a fight for plate and name settings, or for a setting this
-- client doesn't have.
function ns.SetYourCVar(cvar, value)
	if SecureCVar(cvar) and InCombatLockdown() then
		return false
	end
	if GetCVar(cvar) == nil or value == nil then
		return false
	end
	value = tostring(value)
	-- (Yours from before the Nameplates rows wrote theirs, given back at
	-- logout (Effects.lua's ns.GiveBackOwnCVars), is this one now: else the
	-- next logout gave the old one back over it.)
	if ns.db.cvarsBefore and ns.db.cvarsBefore[cvar] ~= nil then
		ns.db.cvarsBefore[cvar] = value
	end
	local leftAlone = ns.db.cvarsLeftAlone and ns.db.cvarsLeftAlone[cvar]
	if not leftAlone and ns.CVarHolder(cvar) and (heldCVars[cvar:lower()] or ns.db.savedCVars[cvar] ~= nil) then
		ns.db.savedCVars[cvar] = value
		ns.Log("cvar", ("%s: yours set to %s (put back when it's let go), from the Game Settings page"):format(cvar,
			value))
		return true
	end
	ns.db.savedCVars[cvar] = nil
	if ns.PAD_LAID[cvar] or not SameValue(GetCVar(cvar), value) then
		ns.Log("cvar", ("%s: yours set to %s, from the Game Settings page"):format(cvar, value))
		SetCVar(cvar, value)
	end
	return true
end
end

-- The game's warning about experimental camera settings kept quiet, till the
-- next /reload: the test_camera... settings, which Shoulder Cam and Range
-- Vision's Camera leans write, bring it up. (Since WoW 12.1 its event goes
-- through GameEvent; before, UIParent heard it.) who: for the log.
function ns.QuietCameraWarning(who)
	if ns.cameraWarningQuiet then return end
	ns.cameraWarningQuiet = true
	local event = "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED"
	local game = _G.GameEvent
	if game and game.UnregisterInternalEvent then pcall(game.UnregisterInternalEvent, event) end
	pcall(UIParent.UnregisterEvent, UIParent, event)
	ns.Log("cvar", who .. ": the game's experimental camera warning kept quiet")
end

-- One camera at a time. Our cameras that move the view on their own (Camera.lua's
-- modes: the standing-still, travel, flight, fly-by, cozy, death... cameras; the
-- quest cam; the Chat Cam) each move it by lowering your turn or zoom speed
-- setting and stepping it, and keep yours in the one place (savedCVars) to put
-- back. Two at once fight over the view, and over that setting: one put yours
-- back while the other still had it lowered, the other then saved its own low
-- setting as yours, and the mouse barely turned the camera after. So a camera
-- claims the view before it starts a move (ns.ClaimCamera), and can't while
-- another holds it: from its first move until it's done and your settings are
-- back (each says, ns.RegisterCamera's busy). Nor while you're moving the
-- camera yourself: you hold it then, and your input stops ours at once
-- (ns.PlayerTookCamera; each puts your setting back as it stops). Worked out
-- afresh from each camera's own state, so a camera that's stopped can't leave
-- it held.
do
	local cameras = {} -- [who] = { busy = function, letGo = function }
	local claims = {} -- [who] = when it last claimed: held CLAIM_HOLD after, whatever busy says
	local CLAIM_HOLD = 0.5
	local PLAYER_HOLD = 0.5 -- seconds after your camera input that none of ours starts a move
	local playerAt = -math.huge
	local waitedFor = {} -- [who] = the holder it was last logged waiting for
	ns.zoomWhileSteering = {} -- [who] = true: its zooms go on while you steer (CameraHolder's zoomOnly)

	-- who: its name ("modes", "quest", "chatcam"). busy(): whether it's moving
	-- the view, or has a speed setting still to put back. letGo(what): you
	-- took the camera: stop at once (nothing put back that you'd fight).
	function ns.RegisterCamera(who, busy, letGo)
		cameras[who] = { busy = busy, letGo = letGo }
	end

	-- Who holds the view, other than `except`: one of ours, "you", or nil.
	-- zoomOnly: for a zoom that may go on while you steer with the mouse (a
	-- camera script on the move, ns.zoomWhileSteering): only your own zooming
	-- holds it then.
	function ns.CameraHolder(except, zoomOnly)
		local now = GetTime()
		if zoomOnly then
			if now - (ns.lastPlayerZoomAt or -math.huge) < PLAYER_HOLD then return "you" end
		elseif now - playerAt < PLAYER_HOLD or (ns.IsMouseOnCamera and ns.IsMouseOnCamera()) then
			return "you"
		end
		for who, camera in pairs(cameras) do
			-- (Follow Turns only turns the view: no zoom waits for its glide.)
			if who ~= except and not (zoomOnly and who == "turns") and (now - (claims[who] or -math.huge) < CLAIM_HOLD or camera.busy()) then
				return who
			end
		end
	end

	-- Whether `who` may move the view now; if so it's held for it.
	function ns.ClaimCamera(who, zoomOnly)
		local holder = ns.CameraHolder(who, zoomOnly)
		if holder then
			if holder ~= "you" and waitedFor[who] ~= holder then
				ns.Log("state", ("%s camera waits: the %s camera has the view"):format(who, holder))
			end
			waitedFor[who] = holder
			return false, holder
		end
		waitedFor[who] = nil
		claims[who] = GetTime()
		return true
	end

	-- You moved the camera (what: "zoom" for the wheel, "mouse" for a drag):
	-- every camera of ours stops at once, and none starts a move again till
	-- you've let go PLAYER_HOLD. (Your speed setting comes back as each stops:
	-- put back here, one still stepping it for a frame, the fly-by say, would
	-- find nothing to put back after and leave its own.)
	function ns.PlayerTookCamera(what)
		playerAt = GetTime()
		for who, camera in pairs(cameras) do
			claims[who] = nil
			if camera.letGo and camera.busy() then
				camera.letGo(what)
			end
		end
	end

	-- Your turn, tilt and zoom speed settings (and camera follow's swing
	-- speeds). There's no asking the game for a slow camera move, so our
	-- cameras lower one of your speed settings and step it. They change them
	-- only here: a piece of a camera holds a setting while it has it lowered
	-- (ns.SetHeldSpeed, who = "camera:piece") and lets go once done
	-- (ns.ReleaseSpeed). Yours is noted as the first takes it (a setting left
	-- stuck low doesn't count: your last good one, or the game's default) and
	-- goes back as the last lets go, in whatever order they stop. Each camera
	-- kept its own copy before, and every slip (two at once, the watch below
	-- putting yours back mid-tilt) left a crawl behind as yours, which the
	-- game then saved: 15.14 for tilting, after the death tilt.
	-- Stuck: low (the death tilt peaks near 15 deg/s; the quest camera's
	-- zoom crawls at 0.3-0.5 yards a second) AND the very value one of ours
	-- last wrote (ns.db.ownSpeeds). A low speed you set yourself is yours:
	-- players slow the turn speed to 30 by console, and the watch used to
	-- put that back to 180 within a second.
	local SPEEDS = { cameraYawMoveSpeed = 180, cameraPitchMoveSpeed = 90, cameraZoomSpeed = 20,
		cameraYawSmoothSpeed = 180, cameraPitchSmoothSpeed = 45 }
	local STUCK_SPEED = { cameraYawMoveSpeed = 60, cameraPitchMoveSpeed = 30, cameraZoomSpeed = 1,
		cameraYawSmoothSpeed = 10, cameraPitchSmoothSpeed = 10 }
	local getDefault = (C_CVar and C_CVar.GetCVarDefault) or GetCVarDefault
	local holders = {} -- [cvar] = { [who] = true }

	local function DefaultSpeed(cvar)
		return getDefault and tonumber(getDefault(cvar)) or SPEEDS[cvar]
	end

	-- A low value one of ours wrote and left behind (a crawl). A low one
	-- you set yourself doesn't count: it's yours.
	local function LeftByUs(cvar, value)
		local own = ns.db.ownSpeeds[cvar]
		return value < (STUCK_SPEED[cvar] or 0) and own ~= nil and math.abs(own - value) < 0.01
	end

	local function Sane(cvar, value)
		value = tonumber(value)
		return value and value > 0 and not LeftByUs(cvar, value) and value or nil
	end

	local function Held(cvar)
		return holders[cvar] ~= nil and next(holders[cvar]) ~= nil
	end

	-- Your setting (a number): as noted while one of ours holds it, else as
	-- it is now (or your last good one, or the game's default, if stuck low).
	function ns.YourSpeed(cvar)
		local noted = ns.db.heldSpeeds[cvar]
		if noted then
			return tonumber(noted)
		end
		return Sane(cvar, GetCVar(cvar)) or Sane(cvar, ns.db.goodSpeeds[cvar]) or DefaultSpeed(cvar)
	end

	-- who takes the setting (yours noted if it's the first); returns yours.
	function ns.HoldSpeed(who, cvar)
		if not Held(cvar) and not ns.db.heldSpeeds[cvar] then
			local yours = ns.YourSpeed(cvar)
			ns.db.heldSpeeds[cvar] = tostring(yours)
			ns.db.goodSpeeds[cvar] = tostring(yours)
			ns.LogDetail("cvar", ("%s taken by %s (yours %s)"):format(cvar, who, tostring(yours)))
		end
		holders[cvar] = holders[cvar] or {}
		holders[cvar][who] = true
		return tonumber(ns.db.heldSpeeds[cvar])
	end

	-- Sets it (degrees, or yards, a second), held for who.
	function ns.SetHeldSpeed(who, cvar, value)
		ns.HoldSpeed(who, cvar)
		value = ("%.2f"):format(value)
		ns.NoteOwnSpeed(cvar, value)
		SetCVar(cvar, value)
		if cvar == "cameraZoomSpeed" and ns.WantZoomKeys then
			ns.WantZoomKeys(tonumber(value) < (tonumber(ns.db.heldSpeeds[cvar]) or 0))
		end
	end

	-- who's done with it; the last one done puts yours back.
	function ns.ReleaseSpeed(who, cvar)
		if holders[cvar] then
			holders[cvar][who] = nil
		end
		if Held(cvar) then
			return
		end
		-- (Its empty list gone too: the speed watch sleeps only with none left.
		-- Release review 2026-12-03: one hold kept it awake for the session.)
		holders[cvar] = nil
		if cvar == "cameraZoomSpeed" and ns.WantZoomKeys then ns.WantZoomKeys(false) end
		local yours = ns.db.heldSpeeds[cvar]
		if yours then
			ns.db.heldSpeeds[cvar] = nil
			ns.db.ownSpeeds[cvar] = nil
			ns.LogDetail("cvar", ("%s back to %s"):format(cvar, yours))
			SetCVar(cvar, yours)
		end
	end

	-- Whether who (or, with no who, any of ours) holds it.
	function ns.SpeedHeld(cvar, who)
		if who then
			return holders[cvar] ~= nil and holders[cvar][who] == true
		end
		return Held(cvar)
	end

	-- Your zoom keys while one of ours holds the zoom speed down: the game
	-- takes a scroll at the speed set right then and keeps it going that long,
	-- so a scroll taken at a crawl crept, then shot out to your max once the
	-- speed came back (the fish and auto-run cameras, 2026-11-05). So while
	-- it's held low, your zoom keys go to a button that puts your speed back
	-- first (every holder let go: their own code sees your zoom and stops
	-- its zoom), then zooms. (Not in a fight: bindings are locked then.)
	local ZOOM_CVAR = "cameraZoomSpeed"
	-- (And the smooth wheel, 2026-12-09: Height on screen's tilt jumps at once
	-- to each zoom notch's end, a ladder as you scroll (rule
	-- forever.dynamicpitch.zoom-snap); each notch split into SPLIT small
	-- zooms, one a frame, slides instead (split-zoom-smooth, run q6780). So
	-- while it's on, the keys bound to the zoom that are a mouse wheel go to
	-- the same buttons, which spread each notch over SPLIT frames (a step a
	-- frame per notch still to go, so a fast scroll ends as fast). Only the
	-- wheel: a held zoom key keeps the game's own held zoom. Not with
	-- DynamicCam's zoom on (ns.zoomBypass: it eases its own).
	-- wanted: speed = one of ours holds the speed (every zoom key), smooth =
	-- Height on screen (the wheel). armed: what the keys are set for now.)
	-- (wheel = the Shoulder Cam's Wheel Zoom tab on (ApplyShoulderCam): the
	-- wheel's notches by its settings, glided by time (Timed, below).)
	local zoomKeys = { owner = nil, armed = false, speed = false, smooth = false, wheel = false, SPLIT = 10, pending = 0,
		step = 0, per = 1, timed = false, glideLeft = 0, FAST_GAP = 0.25, lastAt = -1000, lastOut = false }
	-- Wheel Zoom's glide (Tools/wheel-zoom-plan.md): what's still to go asked
	-- by time, not frames, so a glide takes as long at 30, 60 or 144 fps: each
	-- frame the share of it this frame is of the glide's time left, in whole
	-- fiftieths (ns.ZoomAsk, rule forever.camera.zoom-ask-fiftieths), the part
	-- under one left for the next frame. Cost: a CameraZoomIn/Out and a floor a
	-- frame, only while a glide runs; no garbage.
	function zoomKeys.Timed(elapsed)
		local left = zoomKeys.pending
		local glide = zoomKeys.glideLeft
		local all = glide <= elapsed
		local size = math.abs(left)
		local ask = ns.ZoomAsk(all and size or size * elapsed / glide, size)
		zoomKeys.glideLeft = glide - elapsed
		if ask > 0 then
			if left > 0 then
				zoomKeys.pending = math.max(0, left - ask)
				CameraZoomOut(ask)
			else
				zoomKeys.pending = math.min(0, left + ask)
				CameraZoomIn(ask)
			end
		end
		if math.abs(zoomKeys.pending) < 1e-6 or (all and ask == 0) then
			zoomKeys.pending = 0
			if not zoomKeys.rateLeft then zoomKeys.slider:Hide() end
		end
	end
	-- Camera speed (the Wheel Zoom tab, 2026-12-18, a player's report, B89): the
	-- game's camera eases to every zoom goal, and cameraDistanceRateMult 3 about
	-- halves that ease (runs qbb01, qa299). Held only around your own scroll
	-- (our cameras' zooms are timed at the game's rate): the first notch takes it
	-- (ns.SetHeldSpeed: yours noted, put back at the next login after a crash),
	-- and it goes back RATE_HOLD seconds after the glide's last ask, by the
	-- slider frame's own OnUpdate (no new frame, no timer closure). A change you
	-- make meanwhile is yours: not written over. Cost: nothing at rate 1; at
	-- more, two CVar calls a scroll (not a notch), a compare a frame while held.
	local RATE_CVAR, RATE_HOLD = "cameraDistanceRateMult", 0.5
	function zoomKeys.RateOn(rate, glide)
		if zoomKeys.rateSet ~= rate or not Held(RATE_CVAR) then -- (or let go from outside: logout, the watch)
			if not tonumber(GetCVar(RATE_CVAR)) then return end -- (a client without it)
			ns.SetHeldSpeed("wheelzoom", RATE_CVAR, rate)
			zoomKeys.rateSet = rate
		end
		zoomKeys.rateLeft = glide + RATE_HOLD
		zoomKeys.slider:Show()
	end
	function zoomKeys.RateOff()
		if not zoomKeys.rateSet then return end
		local set = zoomKeys.rateSet
		zoomKeys.rateSet, zoomKeys.rateLeft = nil, nil
		local now = tonumber(GetCVar(RATE_CVAR))
		if now and math.abs(now - set) > 0.01 then
			-- (You changed it meanwhile: it's yours, not put back over.)
			local held = holders[RATE_CVAR]
			if held then held.wheelzoom = nil end
			if not Held(RATE_CVAR) then
				holders[RATE_CVAR] = nil
				ns.db.heldSpeeds[RATE_CVAR], ns.db.ownSpeeds[RATE_CVAR] = nil, nil
			end
		else
			ns.ReleaseSpeed("wheelzoom", RATE_CVAR)
		end
		if zoomKeys.pending == 0 and not zoomKeys.dollyTo and not zoomKeys.settleTo and zoomKeys.slider then zoomKeys.slider:Hide() end
	end
	-- Camera speed over 1: the camera is driven itself, a dolly (the user,
	-- 2026-12-21; a named goal the game eases to took 0.30 s, a drive 0.10 s,
	-- run qe12c). The game follows a drive only when the same move was started
	-- at speed 0 the frame before (6 of 6, any other lead-in 0 of 24, run
	-- qa4dd): the notch wakes it, the next frames set the speed, fast and
	-- easing off over Glide, and it stops as GetCameraZoom gets there, then
	-- names the goal. Not followed, the read is past the goal on the first
	-- frame, so it stops at once and the game's own zoom goes there.
	-- Glide Off drives too, over DRIVE seconds: Camera speed alone is the
	-- dolly (with Off on the game's zoom, a 5 there never showed it,
	-- 2026-12-21).
	-- Cost: a MoveView call, a GetCameraZoom and a GetCVar a frame for Glide
	-- (or DRIVE) seconds after a notch (0.15 s); no garbage.
	zoomKeys.DRIVE = 0.15
	function zoomKeys.DollyHalt()
		MoveViewOutStart(0)
		MoveViewInStart(0)
		MoveViewInStop()
		MoveViewOutStop()
	end
	function zoomKeys.DollyStop()
		local to = zoomKeys.dollyTo
		if not to then return end
		zoomKeys.dollyTo, zoomKeys.dollyWake = nil, nil
		zoomKeys.DollyHalt()
		local d = to - GetCameraZoom()
		if d >= 0.01 then
			CameraZoomOut(d)
		elseif d <= -0.01 then
			CameraZoomIn(-d)
		else
			-- (There already: still asked, so the game aims here and not where
			-- the drive left it.)
			CameraZoomOut(0.02)
			CameraZoomIn(0.02)
		end
	end
	-- (The stop's own ask can come up short: into first person it stayed at
	-- 0.76 and 1.42, and the same asked again got there every time, runs
	-- q12bf, q8c9c. So one look SETTLE seconds after a drive ends.)
	zoomKeys.SETTLE = 0.1
	function zoomKeys.Settle(elapsed)
		zoomKeys.settleIn = zoomKeys.settleIn - elapsed
		if zoomKeys.settleIn > 0 then return end
		local d = zoomKeys.settleTo - GetCameraZoom()
		zoomKeys.settleTo = nil
		if d >= 0.05 then CameraZoomOut(d) elseif d <= -0.05 then CameraZoomIn(-d) end
	end
	function zoomKeys.DollyTo(to, out, time)
		-- (Under a yard heading in: first person, nothing sits between.)
		if not out and to < 1 then to = 0 end
		zoomKeys.settleTo = nil
		if zoomKeys.dollyTo and zoomKeys.dollyOut ~= out then
			zoomKeys.DollyHalt()
			zoomKeys.dollyTo = nil
		end
		if not zoomKeys.dollyTo then
			if out then MoveViewOutStart(0) else MoveViewInStart(0) end
			zoomKeys.dollyWake = true
		end
		zoomKeys.dollyTo, zoomKeys.dollyOut, zoomKeys.dollyTime = to, out, time
		zoomKeys.dollyFar, zoomKeys.dollyAt, zoomKeys.dollyMoved = math.abs(to - GetCameraZoom()), 0, false
		zoomKeys.slider:Show()
	end
	function zoomKeys.Dolly(elapsed)
		-- (The notch's own frame: the wake has this one to itself.)
		if zoomKeys.dollyWake then
			zoomKeys.dollyWake = false
			return
		end
		local t, time, to, out = zoomKeys.dollyAt, zoomKeys.dollyTime, zoomKeys.dollyTo, zoomKeys.dollyOut
		local now = GetCameraZoom()
		if t >= time or (zoomKeys.dollyMoved and ((out and now >= to) or (not out and now <= to))) then
			zoomKeys.settleTo, zoomKeys.settleIn = to, zoomKeys.SETTLE
			return zoomKeys.DollyStop()
		end
		local share = 2 * zoomKeys.dollyFar * (1 - t / time) / time / (tonumber(GetCVar(ZOOM_CVAR)) or 20)
		if out then MoveViewOutStart(share) else MoveViewInStart(share) end
		zoomKeys.dollyAt, zoomKeys.dollyMoved = t + elapsed, true
	end
	-- (For the test: where a drive under way is headed.)
	function ns.WheelDolly() return zoomKeys.dollyTo end
	-- A notch with Wheel Zoom on: Each notch's yards (more with Faster when you
	-- scroll fast: a notch the same way within FAST_GAP seconds of the last one
	-- adds Extra each notch; by the time between notches, not by what's left to
	-- glide, which stayed under the old 1.2 yards at a normal scroll and never
	-- showed with Glide 0, a player 2026-12-17), out +, in -. The other way drops
	-- what's left first (the user, 2026-12-17: turns at once). Never in past 0 nor
	-- out past the farthest (rule forever.zoom.out-past-farthest-snaps-in: asked
	-- out from past it goes IN). Cost: a few sums, one GetTime, one GetCameraZoom
	-- and one GetCVar a notch; no garbage.
	-- Camera speed over 1 also makes a quick notch go further, by a share of
	-- the distance you're headed for (REACH for each step over 1: at 5, 40%), so
	-- a flick crosses the whole range and each notch keeps its size on screen.
	-- The first notch never does: a single scroll stays fine. The game's own
	-- ease alone did nothing you'd see at 1 yard a notch (run qa52a; a player,
	-- 2026-12-20: 5 looked like 1).
	zoomKeys.REACH = 0.1
	-- Action: the stops, nearest first. at: yards (nil: the farthest).
	zoomKeys.STOPS = {
		{ skip = "wheelZoomSkipFirst", at = 0 },
		{ skip = "wheelZoomSkipBehind", key = "wheelZoomBehind" },
		{ skip = "wheelZoomSkipMedium", key = "wheelZoomMedium" },
		{ skip = "wheelZoomSkipFar", key = "wheelZoomFar" },
		{ skip = "wheelZoomSkipMax" },
	}
	ns.WHEEL_ZOOM_STOPS = zoomKeys.STOPS
	-- A notch on Action: on to the next stop that way, from where the camera is.
	-- More notches the same way wait wheelZoomPause from that move; the other way
	-- acts at once, and mid-move goes back to the stop it left. Cost: a locked
	-- notch a GetTime and two compares; a move five stops looked at, one
	-- GetCameraZoom, one GetCVar, then the dolly's own; no garbage.
	function zoomKeys.ActionNotch(out)
		local db = ns.db
		local at = GetTime()
		-- (The pause runs from the notch that started the move, not from
		-- later ones: keep scrolling and the next stop comes when it ends.
		-- The user, 2026-12-21.)
		if zoomKeys.actOut == out and at < zoomKeys.actUntil then return end
		local now = GetCameraZoom()
		local far = 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1)
		local goal
		if zoomKeys.dollyTo and zoomKeys.dollyOut ~= out then goal = zoomKeys.actFrom end
		if not goal then
			for _, stop in ipairs(zoomKeys.STOPS) do
				if db[stop.skip] ~= true then
					local d = stop.at or math.min(tonumber(stop.key and db[stop.key]) or far, far)
					if out and d > now + 0.5 then goal = d break end
					if not out and d < now - 0.5 then goal = d end
				end
			end
		end
		if not goal then return end
		zoomKeys.actOut, zoomKeys.actUntil = out, at + (tonumber(db.wheelZoomPause) or 1)
		zoomKeys.actFrom = zoomKeys.dollyTo or now
		zoomKeys.pending = 0
		local speed = math.max(1, math.min(tonumber(db.wheelZoomActionSpeed) or 4, 5))
		local time = 0.6 / speed
		if speed > 1 then zoomKeys.RateOn(speed, time) end
		-- (Out of first person the game's own zoom goes first.)
		if now < 1 and out then
			zoomKeys.DollyStop()
			zoomKeys.settleTo = nil
			local ask = ns.ZoomAsk(goal - now, goal - now)
			if ask > 0 then CameraZoomOut(ask) end
			return
		end
		return zoomKeys.DollyTo(goal, out, time)
	end
	-- (The page's stop line, a dot dragged: the camera goes where it says. from:
	-- where the last call sent it, the game adding each ask to its own goal.)
	function ns.WheelZoomShow(yards, from)
		from = from or GetCameraZoom()
		local d = yards - from
		if d >= 0.05 then CameraZoomOut(d) elseif d <= -0.05 then CameraZoomIn(-d) end
		return yards
	end
	function zoomKeys.Notch(out)
		local db = ns.db
		if db.wheelZoomAction then return zoomKeys.ActionNotch(out) end
		-- (A drive under way: what's left is from the camera to where it's headed.)
		local now = GetCameraZoom()
		local left = zoomKeys.dollyTo and zoomKeys.dollyTo - now or zoomKeys.pending
		if left ~= 0 and (left > 0) ~= out then left = 0 end
		local at = GetTime()
		local quick = zoomKeys.lastOut == out and at - zoomKeys.lastAt < zoomKeys.FAST_GAP
		zoomKeys.lastAt, zoomKeys.lastOut = at, out
		-- (Each notch Off, 0: the game's own notch, 1 yard, not a wheel that does
		-- nothing.)
		local add = tonumber(db.wheelZoomStep) or 1
		if add <= 0 then add = 1 end
		if quick and db.wheelZoomFast ~= false then
			add = add + (tonumber(db.wheelZoomFastStep) or 2)
		end
		local speed = tonumber(db.wheelZoomRate) or 1
		if quick and speed > 1 then
			add = add + math.max(0, now + left) * zoomKeys.REACH * (math.min(speed, 5) - 1)
		end
		left = left + (out and add or -add)
		local far = 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1)
		left = math.max(-now, math.min(left, math.max(0, far - now)))
		local glide = tonumber(db.wheelZoomGlide) or 0
		zoomKeys.timed, zoomKeys.pending, zoomKeys.glideLeft = true, left, glide
		-- (Past 3 the camera arrives no sooner, run q1e24 (the game takes 12, 5 to 12 all
		-- read 0.11 to 0.12 s); the slider stops at 5, a saved value past 12 is held to it.)
		local rate = math.min(tonumber(db.wheelZoomRate) or 1, 12)
		if rate > 1 then zoomKeys.RateOn(rate, glide) end
		-- (Out of first person the game's own zoom goes first.)
		if rate > 1 and left ~= 0 and (now >= 1 or not out) then
			zoomKeys.pending = 0
			return zoomKeys.DollyTo(now + left, out, glide > 0 and glide or zoomKeys.DRIVE)
		end
		zoomKeys.DollyStop()
		zoomKeys.settleTo = nil
		if glide <= 0 then -- (no glide: all of it at once, the game's own zoom moving it)
			zoomKeys.pending = 0
			local ask = ns.ZoomAsk(math.abs(left), math.abs(left))
			if ask > 0 then
				if left > 0 then CameraZoomOut(ask) else CameraZoomIn(ask) end
			end
			return
		end
		if left ~= 0 then zoomKeys.slider:Show() end
	end
	function zoomKeys.Slide(_, elapsed)
		-- (For the test, the dev copy only: run q4b81 saw 0.2 a frame. The
		-- checkup of 20c59257: not counted in the player copy.)
		if ns.isDev then zoomKeys.calls = (zoomKeys.calls or 0) + 1 end
		local hold = zoomKeys.rateLeft
		if hold then
			hold = hold - (elapsed or 0)
			if hold <= 0 then zoomKeys.RateOff() else zoomKeys.rateLeft = hold end
		end
		if zoomKeys.dollyTo then return zoomKeys.Dolly(elapsed or 0) end
		if zoomKeys.settleTo then return zoomKeys.Settle(elapsed or 0) end
		if zoomKeys.pending == 0 then
			if not zoomKeys.rateLeft then zoomKeys.slider:Hide() end
			return
		end
		if zoomKeys.timed then return zoomKeys.Timed(elapsed or 0) end
		-- (One step a frame per notch still to go, so a fast scroll keeps up:
		-- one step a frame whatever was queued crept, 5 notches in 50 frames,
		-- "sluggish", the user 2026-12-10. More calls of the same tenth, not a
		-- bigger step: odd sizes come up short (0.15 moves 0.14), 10 x 0.1 in
		-- one frame is exact (rule forever.dynamicpitch.split-zoom-smooth).
		-- Cost: a call or a few a frame, only while a scroll slides, no garbage.
		-- The count set at the notch (ZoomKeyClick), not each frame: counted
		-- each frame it tailed off, 5 notches in 22 frames, not 10.)
		for _ = 1, zoomKeys.per do
			local left = zoomKeys.pending
			if left == 0 then break end
			local d = math.min(math.abs(left), zoomKeys.step)
			zoomKeys.pending = left > 0 and math.max(0, left - d) or math.min(0, left + d)
			if math.abs(zoomKeys.pending) < 1e-6 then zoomKeys.pending = 0 end
			if left > 0 then CameraZoomOut(d) else CameraZoomIn(d) end
		end
	end
	local function ZoomKeyClick(name, amount)
		if zoomKeys.speed then
			holders[ZOOM_CVAR] = nil
			local yours = ns.db.heldSpeeds[ZOOM_CVAR]
			if yours then
				ns.db.heldSpeeds[ZOOM_CVAR], ns.db.ownSpeeds[ZOOM_CVAR] = nil, nil
				ns.LogDetail("cvar", ("%s back to %s (your zoom key)"):format(ZOOM_CVAR, yours))
				SetCVar(ZOOM_CVAR, yours)
			end
			ns.WantZoomKeys(false)
		end
		-- (Not "_G[name] is the game's": a hooksecurefunc swaps the global for
		-- a wrapper, and ours do (the Shoulder Cam's driver), so that was never
		-- true and nothing slid, run q7c4e. DynamicCam, which eases its own,
		-- says so: ns.zoomBypass, Support/DynamicCam.lua.)
		if not (zoomKeys.smooth or zoomKeys.wheel) or ns.zoomBypass then
			return _G[name](amount)
		end
		if zoomKeys.wheel then return zoomKeys.Notch(name == "CameraZoomOut") end
		-- (The Vertical offset's own split from here: a Wheel Zoom glide left
		-- running as its tab went off is dropped.)
		if zoomKeys.timed then zoomKeys.timed, zoomKeys.pending = false, 0 end
		-- (Out +, in -, added up as the game does: in, in, in, out ends 2 in.
		-- Till 2026-12-09 the other way dropped what was left of a slide, so a
		-- stray notch out cut a scroll short; the user chose the game's way.)
		zoomKeys.pending = zoomKeys.pending + (name == "CameraZoomOut" and amount or -amount)
		zoomKeys.step = amount / zoomKeys.SPLIT
		-- (Steps a frame: what's left over SPLIT frames, so it ends SPLIT
		-- frames after this notch however many came before it.)
		zoomKeys.per = math.max(1, math.ceil(math.abs(zoomKeys.pending) / amount - 1e-6))
		-- (No small zoom here at once: the slide's own step came the same
		-- frame, so each notch's frame moved 0.2, double, and a few quick
		-- notches went 0.1, 0.1, 0.2, 0.1, 0.2: jittery (the user, run q28fa's
		-- trace, 2026-12-09). Shown, the slide's first step is this frame's.)
		zoomKeys.slider:Show()
	end
	local function SyncZoomKeys()
		local want = (zoomKeys.speed and "all") or ((zoomKeys.smooth or zoomKeys.wheel) and "wheel") or false
		if not zoomKeys.owner then
			local owner = CreateFrame("Frame")
			owner:RegisterEvent("PLAYER_REGEN_ENABLED")
			owner:SetScript("OnEvent", SyncZoomKeys)
			zoomKeys.owner = owner
			zoomKeys.slider = CreateFrame("Frame")
			zoomKeys.slider:Hide()
			zoomKeys.slider:SetScript("OnUpdate", zoomKeys.Slide)
			for _, each in ipairs({ { "CinematicZoomKeyIn", "CameraZoomIn", "CAMERAZOOMIN" },
				{ "CinematicZoomKeyOut", "CameraZoomOut", "CAMERAZOOMOUT" } }) do
				local button = CreateFrame("Button", each[1])
				button:SetScript("OnClick", function() ZoomKeyClick(each[2], 1) end)
				button.action = each[3]
			end
		end
		-- (Not in a fight: bindings are locked then; done as it ends.)
		if want == zoomKeys.armed or InCombatLockdown() then return end
		ClearOverrideBindings(zoomKeys.owner)
		if want then
			for _, name in ipairs({ "CinematicZoomKeyIn", "CinematicZoomKeyOut" }) do
				for _, key in ipairs({ GetBindingKey(_G[name].action) }) do
					if want == "all" or key:find("MOUSEWHEEL", 1, true) then
						SetOverrideBindingClick(zoomKeys.owner, true, key, name)
					end
				end
			end
		end
		zoomKeys.armed = want
		if ns.Log then ns.Log("cvar", ("zoom keys: %s"):format(want or "the game's")) end
	end
	-- (Held low by one of ours, or not: the keys follow.)
	local function WantZoomKeys(want)
		zoomKeys.speed = want and true or false
		if CameraZoomIn and CameraZoomOut and GetBindingKey and SetOverrideBindingClick then SyncZoomKeys() end
	end
	-- Height on screen on (the Shoulder Cam, ApplyShoulderCam, every poll:
	-- only a change does anything).
	function ns.WantSmoothZoom(want)
		want = want and true or false
		if want == zoomKeys.smooth then return end
		zoomKeys.smooth = want
		if CameraZoomIn and CameraZoomOut and GetBindingKey and SetOverrideBindingClick then SyncZoomKeys() end
	end
	-- Wheel Zoom on (the Shoulder Cam on, not paused, its tab on: ApplyShoulderCam,
	-- every poll: only a change does anything).
	function ns.WantWheelZoom(want)
		want = want and true or false
		if want == zoomKeys.wheel then return end
		zoomKeys.wheel = want
		if not want then
			zoomKeys.DollyStop()
			zoomKeys.settleTo = nil
		end
		if not want and zoomKeys.RateOff then zoomKeys.RateOff() end -- (the tab off mid-scroll: yours back now)
		if ns.Log then ns.Log("cvar", "Wheel Zoom " .. (want and "on" or "off") ..
			(want and ns.zoomBypass and " (standing aside: DynamicCam's zoom is on)" or "")) end
		if CameraZoomIn and CameraZoomOut and GetBindingKey and SetOverrideBindingClick then SyncZoomKeys() end
	end
	-- Our cameras' own zooms while the tilt's on (CameraScripts.lua's and
	-- QuestCam.lua's steered zooms): each zoom asked moves your height at once
	-- (rule forever.dynamicpitch.zoom-snap), so one ask every 0.1 s, 0.25 s
	-- ahead of the path, made a step each time and the pad's glide the other
	-- way between (the Shoulder Cam sim's camall, 2026-12-10: the idle
	-- camera's way back 43 reversals, 32 px/s rough against 3.7 with the tilt
	-- at 0; the Hearthstone's cancel 94 px in one 0.02 s tick). Asked every
	-- frame instead, the path's own step (no lead), in whole ZOOM_ASK_STEPs:
	-- the part under one waits for the next frame, unless it's all that's
	-- left of the zoom. (Hundredths: whole tenths still made a 1 px staircase
	-- at 14 yards, ~7 at 5.) In fiftieths: asks a frame land as asked only in
	-- them (rule forever.camera.zoom-ask-fiftieths, run qdaeb: 0.02 and 0.1
	-- exact, 0.01 went 0.02, 0.05 went 0.04), so what's left under one goes
	-- as a whole one or none. (Cost: a compare and a floor per steered zoom's
	-- frame; a CameraZoomIn/Out a frame while one moves; no garbage.)
	ns.ZOOM_ASK_STEP = 0.02
	function ns.SmoothZoomOn() return zoomKeys.smooth end
	function ns.ZoomAsk(ask, left)
		local step = ns.ZOOM_ASK_STEP
		if left < step then return left >= step / 2 and step or 0 end
		return math.floor(ask / step + 1e-6) * step
	end
	-- (For the test: what the keys are set for, and a scroll as the wheel's.)
	function ns.SmoothZoomState() return zoomKeys.armed, zoomKeys.smooth, zoomKeys.pending, zoomKeys.slider, zoomKeys.calls or 0,
		zoomKeys.wheel end
	function ns.SmoothZoomClick(name) ZoomKeyClick(name, 1) end
	ns.WantZoomKeys = WantZoomKeys

	-- Everything back at once (logging out; and at login, anything a reload
	-- or crash left held).
	function ns.ReleaseAllSpeeds(why)
		for cvar in pairs(holders) do
			holders[cvar] = nil
		end
		for cvar, yours in pairs(ns.db.heldSpeeds) do
			ns.Log("cvar", ("%s back to %s (%s)"):format(cvar, yours, why))
			SetCVar(cvar, yours)
			ns.db.heldSpeeds[cvar] = nil
			ns.db.ownSpeeds[cvar] = nil
		end
		WantZoomKeys(false)
	end

	-- One of ours moving the view or holding a speed setting, whether or not
	-- you're on the camera too (CameraHolder says "you" first). A hold by
	-- something that isn't a camera (the test commands) counts too.
	local function OursBusy()
		local now = GetTime()
		for who, camera in pairs(cameras) do
			if now - (claims[who] or -math.huge) < CLAIM_HOLD or camera.busy() then
				return true
			end
		end
		for _, held in pairs(holders) do
			for who in pairs(held) do
				if not cameras[who:match("^[^:]+")] then
					return true
				end
			end
		end
		return false
	end

	-- And a watch, should anything still slip through: once none of ours has
	-- been busy for FREE_WAIT, a setting still held is let go (a camera that
	-- stopped without saying), and one stuck low gets the game's default.
	-- Your mouse held on the camera counts as camera input too.
	-- (Not "nothing holds the view": that's you while you touch the camera,
	-- and putting yours back then, mid death tilt, left the tilt's own.)
	local FREE_WAIT = 1
	local WATCH_EVERY = 0.25
	local freeSince, watched, mouseWas = nil, 0, false
	local watch = CreateFrame("Frame")
	-- Whether a gamepad may be moving the camera now (its stick has no event,
	-- so the camera loops stay awake for it): the gamepad UI shown (Forever,
	-- ns.IsGamePadOn) or the game saying the pad is the input in use
	-- (GAME_PAD_ACTIVE_CHANGED, isActive). Not GamePadEnable: on Forever it
	-- stays 1 with the gamepad UI off (forever-gamepad), so the speed watch,
	-- the director guard and the Shoulder Cam driver never slept there (run
	-- q866c, 2026-12-03). (ns.perfOld.padGate: the setting, as before.)
	-- Not known: whether the event fires on Forever with the gamepad UI off,
	-- and the pad's state before its first event (taken as not in use).
	local padCam = { active = false }
	function ns.PadCameraLive()
		if ns.perfOld and ns.perfOld.padGate then return GetCVarBool("GamePadEnable") end
		if padCam.active then return true end
		if ns.isRetail then return false end
		return ns.IsGamePadOn ~= nil and ns.IsGamePadOn()
	end
	function ns.PadCameraActive() return padCam.active end -- (the perf bench's probe)
	-- Whether a gamepad is in use at all: only then is its state read (Camera.lua's PadState, Frames.lua's
	-- ns.ReadPad). The game hands out a new table each read: a pad plugged in but not used, about a third of
	-- all our garbage (2026-12-27 recording). Known as you log in or /reload (a gamepad addon, which can run
	-- with the gamepad UI off), then by the game's own word: its event, the gamepad UI. Retail: the setting,
	-- as before. (Two calls to the game, no garbage. ns.perfOld.padRead: always, as before.)
	function ns.PadInUse()
		return padCam.active or padCam.addon or ns.IsGamePadOn ~= nil and ns.IsGamePadOn()
			or ns.GamepadUIOn ~= nil and ns.GamepadUIOn() or (ns.perfOld and ns.perfOld.padRead) or false
	end
	local padEvents = CreateFrame("Frame")
	pcall(padEvents.RegisterEvent, padEvents, "GAME_PAD_ACTIVE_CHANGED")
	padEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
	padEvents:SetScript("OnEvent", function(_, event, isActive)
		if event == "PLAYER_ENTERING_WORLD" then
			padCam.addon = ns.AddonUp ~= nil and ns.AddonUp("ConsolePort") or false
			return
		end
		padCam.active = isActive and true or false
		padCam.changes = (padCam.changes or 0) + 1
		if padCam.active then
			if ns.WakeSpeedWatch then ns.WakeSpeedWatch("gamepad active") end
			if ns.ShoulderRestWake then ns.ShoulderRestWake("gamepad active") end
		end
	end)
	function ns.PadCameraChanges() return padCam.changes or 0 end -- (the perf bench's probe)
	-- (The gamepad UI coming up (Forever): the three loops woken to see it.)
	local padBar = not ns.isRetail and _G.GamepadMainActionBarFrame
	if padBar and padBar.HookScript then
		padBar:HookScript("OnShow", function()
			if ns.WakeSpeedWatch then ns.WakeSpeedWatch("gamepad UI") end
			if ns.ShoulderRestWake then ns.ShoulderRestWake() end
			if ns.WakeDirector and ns.DirectorLive and ns.DirectorLive() then ns.WakeDirector("gamepad UI") end
		end)
	end
	-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
	ns.SetOnUpdate(watch, ns.Profiled("Camera speed watch", function(_, elapsed)
		if not ns.db then
			return
		end
		local mouse = ns.IsMouseOnCamera and ns.IsMouseOnCamera() or false
		if mouse and not mouseWas then
			ns.PlayerTookCamera("mouse")
		end
		mouseWas = mouse
		watched = watched + elapsed
		if watched < WATCH_EVERY then
			return
		end
		watched = 0
		local now = GetTime()
		if OursBusy() then
			freeSince = nil
			return
		end
		freeSince = freeSince or now
		if now - freeSince < FREE_WAIT then
			return
		end
		for cvar, held in pairs(holders) do
			for who in pairs(held) do
				ns.Log("cvar", ("%s still held by %s with no camera moving: let go"):format(cvar, who))
				ns.ReleaseSpeed(who, cvar)
			end
		end
		for cvar in pairs(SPEEDS) do
			-- (From before the keeper: a camera's copy of yours.)
			if ns.db.savedCVars[cvar] ~= nil and not activeCVars[cvar] then
				ns.Log("cvar", ("%s left over with no camera moving: put back"):format(cvar))
				ns.RestoreCVar(cvar)
			end
			local value = tonumber(GetCVar(cvar))
			if value and LeftByUs(cvar, value) and not activeCVars[cvar] and not Held(cvar) then
				local default = DefaultSpeed(cvar)
				ns.Log("cvar", ("%s was %s (left over from a camera move): back to %s"):format(cvar,
					tostring(value), tostring(default)))
				ns.db.ownSpeeds[cvar] = nil
				SetCVar(cvar, default)
			end
		end
		-- Asleep once all's let go (2026-12-03, the rest sleep): nothing held,
		-- no button down on the camera and no mouselook, no gamepad on (its stick
		-- has no event). It looked every frame for a mouse press to pass on and
		-- every quarter second for a speed to let go: both now come by hooks
		-- and events (below). (ns.perfOld.speedWatch: awake as before.)
		if next(holders) == nil and not mouse and not (ns.MouseCameraPressed and ns.MouseCameraPressed())
			and not (IsMouselooking and IsMouselooking()) and not ns.PadCameraLive()
			and not (ns.perfOld and ns.perfOld.speedWatch) then
			ns.SpeedWatchSleep()
		end
	end))
	-- (Its OnUpdate as set, kept to put back as it wakes: one wrapper, no garbage.)
	local watchRun = watch:GetScript("OnUpdate")
	local watchAsleep = false
	function ns.SpeedWatchSleep()
		if watchAsleep then return end
		watchAsleep, freeSince, watched = true, nil, 0
		watch:SetScript("OnUpdate", nil)
	end
	-- why: a fixed name (ns.NoteLoopWake). A press on the camera is passed on
	-- at once (ns.PlayerTookCamera), as the every-frame look did.
	function ns.WakeSpeedWatch(why)
		if not watchAsleep then return end
		watchAsleep = false
		watch:SetScript("OnUpdate", watchRun)
		ns.NoteLoopWake("Camera speed watch", why)
	end
	function ns.SpeedWatchAsleep() return watchAsleep end -- (tests)
	-- What wakes it: a speed taken or a camera claiming the view (HoldSpeed,
	-- ClaimCamera, hooked here), a mouse press on the camera (the game's own
	-- functions), mouselook starting, the gamepad turned on.
	local function WakeHeld() ns.WakeSpeedWatch("speed held") end
	local function WakeClaim() ns.WakeSpeedWatch("camera claimed") end
	local function WakePress() ns.WakeSpeedWatch("camera press") end
	hooksecurefunc(ns, "HoldSpeed", WakeHeld)
	hooksecurefunc(ns, "ClaimCamera", WakeClaim)
	for _, name in ipairs({ "CameraOrSelectOrMoveStart", "TurnOrActionStart" }) do
		if _G[name] then hooksecurefunc(name, WakePress) end
	end
	local wakeEvents = CreateFrame("Frame")
	pcall(wakeEvents.RegisterEvent, wakeEvents, "PLAYER_STARTED_LOOKING")
	wakeEvents:RegisterEvent("CVAR_UPDATE")
	wakeEvents:SetScript("OnEvent", function(_, event, name)
		if event == "CVAR_UPDATE" then
			if type(name) == "string" and name:lower() == "gamepadenable" then ns.WakeSpeedWatch(event) end
			return
		end
		ns.WakeSpeedWatch(event)
	end)
end

-- Puts back anything left over from a session that ended without restoring.
-- Plate and name settings can't change in combat: they wait for it to end.
-- A set already on again (applied before login) keeps its saved values: put
-- back and dropped here, its own settings would stay on as "yours".
-- (The wait, for a /reload in a fight: till 2026-12-12 nothing tried again,
-- and they came back only as the next CineMode ended.)
local restoreWait
local RestoreSavedCVars
function RestoreSavedCVars(waited)
	for cvar, value in pairs(ns.db.savedCVars) do
		local secure = cvar:find("^nameplate") or cvar:find("^UnitName") or cvar:find("^SoftTarget")
		if waited == true and not secure then -- luacheck: ignore 542
			-- (The fight's over: only what waited for it. The rest were put back
			-- at the login; one saved since is in use, the fight music's mute
			-- say, and came back on at once. Checkup 2026-12-12.)
		elseif secure and InCombatLockdown() and not activeCVars[cvar] then
			if not restoreWait then
				restoreWait = CreateFrame("Frame")
				restoreWait:SetScript("OnEvent", function(self, event)
					self:UnregisterEvent(event)
					ns.Guard(RestoreSavedCVars, true)
				end)
			end
			restoreWait:RegisterEvent("PLAYER_REGEN_ENABLED")
		elseif not activeCVars[cvar] then
			-- Skip values that are already right: writing a test_ CVar at all
			-- brings up Blizzard's experimental-camera warning.
			local now = GetCVar(cvar)
			local same = now == value or (tonumber(now) ~= nil and tonumber(now) == tonumber(value))
			if not same or ns.PAD_LAID[cvar] then
				ns.Log("cvar", ("%s put back to %s (left over)"):format(cvar, tostring(value)))
				WriteCVar(cvar, value)
			end
			heldCVars[cvar:lower()] = nil
			ns.db.savedCVars[cvar] = nil
		end
	end
end

-- Logging out: every game setting still held goes back to yours, so that's
-- what the game saves, CineMode on or not; taken again after the next login.
-- Till 2026-12-12 CineMode's plate settings and others stayed ours in the
-- game's files, yours only in savedCVars for the next login to put back: a
-- player who logged out in CineMode and deleted Cinematic kept ours for good
-- (Always Show Nameplates on). Once a logout, nothing while you play. Before
-- ns.GiveBackOwnCVars (its rows' values are what's held as yours).
-- A set that can't let go (a fight): its settings the game still takes are
-- written one by one. One it refuses is kept in savedCVars for the next login
-- (after a /reload in a fight the game says none is on, and may refuse).
-- yours: savedCVars as the logout began (ns.SavedForLogout), so one an
-- earlier step let go of and the game refused is kept too.
function ns.SavedForLogout()
	local yours = {}
	for cvar, value in pairs(ns.db and ns.db.savedCVars or yours) do yours[cvar] = value end
	return yours
end
function ns.LetGoForLogout(yours)
	local saved = ns.db and ns.db.savedCVars
	if not saved then return end
	for _, set in ipairs(ns.cvarSets) do
		if set.active then ns.Guard(ns.ApplyCVarSet, set, false) end
	end
	for cvar, value in pairs(yours) do
		local now = GetCVar(cvar)
		if now ~= nil and (ns.PAD_LAID[cvar] or not SameValue(now, value)) and not FightStops(cvar) then
			ns.Guard(WriteCVar, cvar, value)
			now = GetCVar(cvar)
		end
		if now == nil or SameValue(now, value) then
			-- (Nor watched any more, its set still on in a fight: the rows'
			-- give-back after this would read as your own change.)
			saved[cvar], heldCVars[cvar:lower()] = nil, nil
		else
			saved[cvar] = value
		end
	end
end
ns.CVarFightStops = FightStops -- (Effects.lua's ns.GiveBackOwnCVars)

function ns.Approach(current, target, elapsed, duration)
	local step = duration > 0 and elapsed / duration or 1
	if current < target then
		return math.min(target, current + step)
	end
	return math.max(target, current - step)
end

-- Whether the game's settings window (ours are in it) is open: one of our
-- pages up (Options.lua), else the window itself, when the game says
-- (secret on Forever).
function ns.SettingsPanelShown()
	if ns.OurSettingsShown and ns.OurSettingsShown() then return true end
	local panel = SettingsPanel or InterfaceOptionsFrame
	if not panel then return false end
	local ok, shown = pcall(panel.IsShown, panel)
	return ok and type(shown) == "boolean" and shown or false
end

-- /cine debug framepass: a part's slowest call while it times (started: a
-- debugprofilestop() from before the call, or nil when not timing). Listed
-- in its report, Slash.lua.
function ns.NoteSlowCall(name, started)
	local t = ns.framePassTimes
	if not (t and started) then return end
	local ms = debugprofilestop() - started
	t.jobs = t.jobs or {}
	if ms > (t.jobs[name] or 0) then t.jobs[name] = ms end
end

function ns.SaveCVar(cvar)
	if ns.db.savedCVars[cvar] == nil then
		ns.db.savedCVars[cvar] = GetCVar(cvar)
		ns.LogDetail("cvar", ("%s saved (%s)"):format(cvar, tostring(ns.db.savedCVars[cvar])))
	end
end

-- (Let go too, and written as ours: a plain SetCVar looked like an outside
-- change to a kept set (Combat Text Style's), which wrote its value back a
-- frame later; a Reset not reloaded in that frame lost yours for good.
-- Audit 2026-11-23, Tools/audits/2026-11-23-cvar-reset-restore.md.)
function ns.RestoreCVar(cvar)
	local value = ns.db.savedCVars[cvar]
	if value ~= nil then
		ns.LogDetail("cvar", ("%s back to %s"):format(cvar, tostring(value)))
		heldCVars[cvar:lower()] = nil
		overridden[cvar:lower()] = nil
		WriteCVar(cvar, value)
		ns.db.savedCVars[cvar] = nil
	end
end

local ticker = CreateFrame("Frame")
local accumulated = 0
local sinceScan = 0
local TICK = 0.03

-- Each step of the update runs protected: an error in one (the music, say)
-- is logged and the rest carry on, and one that keeps repeating stops the
-- addon for the session (see ns.ReportError in Diagnostics.lua).
-- (Up to four values handed on: with two, the tint's call lost the
-- vignette's and weather's wanted, 2026-10-13 to 11-23, so neither showed
-- unless previewed; and LetterboxExtra its cinematic.)
local stepFn, stepA, stepB, stepC, stepD, stepStack
local function RunStep()
	return stepFn(stepA, stepB, stepC, stepD)
end
local function StepHandler(err)
	stepStack = ns.Stack(3)
	return err
end
-- (The field alarm: a step over this many ms is noted in the log, see
-- ns.NoteSlowStep. B79's 100 ms hitch ran 38 days unseen: nothing timed the
-- steps outside a profiler recording. Cost per step: two debugprofilestop
-- calls and a compare, no garbage.)
local SLOW_STEP_MS = 16
local function Step(fn, a, b, c, d)
	if ns.IsSuspended() then
		return nil -- stopped by an earlier step this tick: leave the rest
	end
	stepFn, stepA, stepB, stepC, stepD = fn, a, b, c, d
	local started, memory
	if ns.profiling then
		started, memory = ns.ProfileMark()
	end
	local began = debugprofilestop()
	local ok, result = xpcall(RunStep, StepHandler)
	local took = debugprofilestop() - began
	if took > SLOW_STEP_MS then
		ns.NoteSlowStep(fn, took)
	end
	if started then
		ns.ProfileStep(fn, started, memory) -- (/cine debug cpu)
	end
	stepFn, stepA, stepB, stepC, stepD = nil, nil, nil, nil, nil
	if not ok then
		ns.ReportError(result, stepStack, true)
		return nil
	end
	return result
end

ns.RunStep = Step -- (the offline tests drive the alarm through it)

-- The orbit changes camera speed continuously, so it runs every frame; on the
-- throttled tick its speed would change in visible steps.
ns.orbitFrame = CreateFrame("Frame")
local function OnOrbitUpdate(_, elapsed)
	Step(ns.UpdateOrbit, ns.lastCinematic, elapsed)
end
OnOrbitUpdate = ns.Profiled("Orbit camera (every frame)", OnOrbitUpdate)
do -- (timed for /cine debug loops, like the loops set with ns.SetOnUpdate)
	local orbit = OnOrbitUpdate
	OnOrbitUpdate = function(self, elapsed)
		if not ns.loopAudit then return orbit(self, elapsed) end
		local started = debugprofilestop()
		orbit(self, elapsed)
		ns.LoopAuditAdd("Core.lua orbit camera", debugprofilestop() - started)
	end
	-- (Timed as "Orbit camera (every frame)" inside: left as it is, as above.)
	if ns.timedWrappers then ns.timedWrappers[OnOrbitUpdate] = true end
end
ns.OrbitOnUpdate = OnOrbitUpdate -- (Director.lua wakes the orbit with it)

-- Set at login (and on turning it on) when cinematic mode starts at once: the first cinematic tick
-- within this window snaps straight to cinematic. Expires so a busy login
-- (say, an enemy targeted) falls back to the normal fade later.
-- Frames found during the window snap too (UI addons make some a moment after
-- login), so it's scanned for them more often meanwhile. snapRound marks the
-- frames already snapped, so one shown again (hovered, say) stays shown.
local START_SNAP_WINDOW = 5
local START_SCAN_INTERVAL = 0.5
local startSnapUntil = 0
local snapRound = 0

-- The field alarm's note (Step, above): a tick step that ran over 16 ms,
-- logged as "cpu" with what scales a scan (managed frames, added frames).
-- Once per step per session, again only when a later one is twice as slow as
-- the last one logged, at most 3 lines per step. Not while logging in (the
-- first scan is all at once). ns.slowSteps[name] = {n, worst, logged, lines}.
local slowStepNames = {} -- [function] = name; only filled on this slow path
function ns.NoteSlowStep(fn, ms)
	if GetTime() < startSnapUntil then return end
	local name = slowStepNames[fn]
	if not name then
		name = "(local step)"
		for key, value in pairs(ns) do
			if value == fn and type(key) == "string" then name = key break end
		end
		slowStepNames[fn] = name
	end
	local seen = ns.slowSteps
	if not seen then seen = {} ns.slowSteps = seen end
	local row = seen[name]
	if not row then row = { n = 0, worst = 0, logged = 0, lines = 0 } seen[name] = row end
	row.n = row.n + 1
	if ms > row.worst then row.worst = ms end
	if row.lines < 3 and ms >= row.logged * 2 then
		row.lines = row.lines + 1
		row.logged = ms
		local added = 0
		if ns.db and ns.db.extraFrames then
			for _ in pairs(ns.db.extraFrames) do added = added + 1 end
		end
		ns.Log("cpu", ("slow step: %s took %d ms (managed frames %d, added frames %d), %d so far"):format(
			name, ms, ns.managed and #ns.managed or 0, added, row.n))
	end
end

-- The effects in the Visual Effects page's grid: off where ticked, off in
-- fights (and until the Calm Timer, db.calmTime, has run out after one), or
-- only while a camera mode runs.
-- (inn and haze, the inn glow's and camera haze's rows on the Visual Effects
-- page since 2026-11-23: the inn glow out of CineMode as the tint's tick says,
-- the haze in CineMode only, as Focus.lua has it.)
-- (frost, rainlens, lightning, density: the Weather page's screen effects,
-- 2026-11-23, out of CineMode as the weather's own tick says: OUTSIDE_SHARED.)
local GRID_EFFECTS = { "letterbox", "tint", "vignette", "weather", "inn", "haze", "frost", "rainlens", "lightning",
	"density" }
ns.OUTSIDE_SHARED = { inn = "outsideCineTint", frost = "outsideCineWeather", rainlens = "outsideCineWeather",
	lightning = "outsideCineWeather", density = "outsideCineWeather" }
-- The page switch of an effect on another effect's page (else <effect>Page):
-- the Weather page's four (frostPage... don't exist, so the page off left
-- them wanted, release review 2026-11-23).
local EFFECT_PAGE = { frost = "weatherPage", rainlens = "weatherPage", lightning = "weatherPage",
	density = "weatherPage",
	-- (The Screen Effects page's three, 2026-12-06: its Enable Page.)
	vignette = "screenEffectsPage", inn = "screenEffectsPage", haze = "screenEffectsPage" }
-- Allow outside CineMode's tick for each (CineMode page; off: CineMode only).
local OUTSIDE_EFFECT = { letterbox = "outsideCineLetterbox", tint = "outsideCineTint",
	vignette = "outsideCineVignette", weather = "outsideCineWeather",
	-- (The tint's other two parts, each on its own since 2026-12-26: Zones and Color tint. tint: Time of day's.)
	tintZones = "outsideCineZones", tintColor = "outsideCineTintColor" }
for _, tick in pairs(OUTSIDE_EFFECT) do DEFAULTS[tick] = false end
ns.OUTSIDE_EFFECT = OUTSIDE_EFFECT
-- And the Nameplates hub's rules (its Interface group): ticked, plates, their
-- parts, names, icons and marks go by them with CineMode off too, as though
-- it were on. Off to start with: the game's own plates outside CineMode.
DEFAULTS.outsideCinePlates = false
-- (ns.plateDemo: the welcome window's Nameplates demo, the plates as in CineMode, ShowMe.lua.)
function ns.PlatesCinematic(cinematic)
	return (cinematic or ns.plateDemo or (ns.db and ns.db.outsideCinePlates)) and true or false
end
local WEATHER_EFFECT = { weather = true, frost = true, rainlens = true, lightning = true, density = true } -- (Hide in fights)
local EFFECT_ROWS = {} -- (their Show in rows' keys, made once)
for _, key in ipairs(GRID_EFFECTS) do EFFECT_ROWS[key] = "effect:" .. key end
-- The tint's three parts, equal since 2026-12-26 (the user): the Time of day, Zones and Color tint pages each have a
-- switch and an Allow outside CineMode tick of their own; the Show in row is theirs together. ns.tintGate: which may
-- draw now (CineMode, or their tick), read by Tint.lua. It keeps its last answer while none is wanted, so what was
-- showing fades out as it was. Cost: a few settings read where one was, only as the effects' rows are asked.
ns.TINT_TICKS = { "outsideCineTint", "outsideCineZones", "outsideCineTintColor" }
ns.tintGate = { time = true, zone = true, color = true }
function ns.SetTintGate(time, zone, color)
	local gate = ns.tintGate
	if gate.time ~= time or gate.zone ~= zone or gate.color ~= color then
		gate.time, gate.zone, gate.color, gate.changed = time, zone, color, true
	end
end
function ns.TintAsked(cinematic)
	local db = ns.db
	local time = cinematic or db.outsideCineTint == true
	local zone = cinematic or db.outsideCineZones == true
	local color = cinematic or db.outsideCineTintColor == true
	if not (db.visualEffects and (time and db.tintPage ~= false or zone and db.tintStyle ~= false or color and db.tintColorOn)
		and ns.RowOnNow(EFFECT_ROWS.tint, db.tintAlways, true)) then return false end
	ns.SetTintGate(time and true or false, zone and true or false, color and true or false)
	return true
end
-- Whether any part of the tint is on (settings: the live ones, or a profile's), and all of it off or on at once (the
-- welcome window's Tint). Off keeps which were on for the next On, this session; on with none kept: Time of day and Zones.
function ns.TintPartOn(settings)
	return settings.tintPage ~= false or settings.tintStyle ~= false or settings.tintColorOn == true
end
function ns.SetTint(on)
	local db, kept = ns.db, ns.tintKept
	if ns.TintPartOn(db) == on then return end
	if not on then
		ns.tintKept = { db.tintPage ~= false, db.tintStyle ~= false, db.tintColorOn == true }
		db.tintPage, db.tintStyle, db.tintColorOn = false, false, false
	elseif kept then
		db.tintPage, db.tintStyle, db.tintColorOn = kept[1], kept[2], kept[3]
	else
		db.tintPage, db.tintStyle = true, true
	end
end
local effectWanted = {}
ns.effectWanted = effectWanted -- (read only: /cine debug atmosphere's "live" step)
local effectAsk = { at = -math.huge } -- (the effects' rows' answers, when last asked, and for what)
local EFFECT_ASK = 0.1 -- (seconds, in CineMode too: every tick, 10 rows were ~6 RowOnNow a frame, ledger 2026-11-23)
-- Whether the effects' rows are asked this tick (and if so, noted as asked):
-- every EFFECT_ASK, or at once on a fight's start or end, CineMode coming on
-- or off, and while the effects demo runs and as it ends.
-- (ns.effectAsk: for Tools/offline/effectask.lua.)
-- (Since 2026-12-07: not on a clock. A run with something changed (changed:
-- idleTick.rest.changed: a wake, a rule word the facts watch saw change, the
-- Calm Timer's end, a part's time) asks them; a run only for a fade doesn't.
-- Their answers move only with the rule facts, which move only then.
-- ns.perfOld.restEvent: every EFFECT_ASK, as before.)
function effectAsk.Due(now, inCombat, effectsOn, demo, changed)
	local timed = (ns.perfOld and ns.perfOld.restEvent) or changed == nil
	-- (Not timed, 2026-12-07: what the rows read changing asks them too: the
	-- rule words (ns.factsGen: the frames pass's working out moves it, in a
	-- fight too, where the facts watch doesn't run) and the settings (a bump,
	-- or our settings window open: each run then). Two numbers compared.)
	local inputs = not timed and (effectAsk.facts ~= ns.factsGen or effectAsk.settings ~= ns.settingsStamp
		or (ns.SettingsWindowOpen and ns.SettingsWindowOpen()))
	if not (demo or effectAsk.demo or effectAsk.fight ~= inCombat or effectAsk.on ~= effectsOn
		or (timed and now - effectAsk.at >= EFFECT_ASK) or (not timed and (changed or inputs))) then
		return false
	end
	effectAsk.facts, effectAsk.settings = ns.factsGen, ns.settingsStamp
	effectAsk.fight, effectAsk.on, effectAsk.at = inCombat, effectsOn, now
	effectAsk.demo = demo and true or nil
	return true
end
-- Whether an effect's wanted: CineMode (or its tick for outside it), its page on, its row; the weather's not in a fight
-- with Hide in fights.
function effectAsk.Wanted(key, cinematic, inCombat)
	local db = ns.db
	return (cinematic or db[ns.OUTSIDE_SHARED[key] or OUTSIDE_EFFECT[key]] == true)
		and db.visualEffects and db[EFFECT_PAGE[key] or (key .. "Page")] ~= false
		and not (inCombat and WEATHER_EFFECT[key] and db.weatherHideInFights)
		and ns.RowOnNow(EFFECT_ROWS[key], db[key .. "Always"], true) or false
end
ns.effectAsk = effectAsk
local lastFightAt = -math.huge
ns.OnCalmEnd(function(cut) lastFightAt = math.min(lastFightAt, cut) end)
local calmHealthySince -- (Exit Calm Timer when healthy: when you were last back to full)
local calmTrace = { fighting = false } -- (and for its log lines: a fight was on last tick)
-- (The Why window's Calm Timer bar: with Exit Calm Timer when healthy on and
-- you back to full, the seconds till that ends it; nil while not.)
function ns.CalmFullLeft()
	if not (calmHealthySince and ns.db.calmEndsAtFull) then return nil end
	return math.max(0, (ns.db.calmFullAfter or 0) - (GetTime() - calmHealthySince))
end
-- The tick is done in two halves, the frames in one frame and the rest (effects,
-- CVars, music, nameplates...) in the next, so no one frame takes it all: its
-- cinematic and elapsed, waiting for the second half. (At low frame rates, with a
-- tick due every frame, both halves still run in one.)
local tickRest = {}
local framesPass = { elapsed = 0, stepped = 0, sinceFull = 0, fightWait = 0.125, fightSettledWait = 0.5, rowFreshAt = -math.huge, shortTill = 0 } -- (sinceFull: seconds since the last whole pass)
local IDLE_PASS = 0.5 -- (seconds: the frames pass out of CineMode, all settled)
local CINE_IDLE_PASS = 0.25 -- (seconds: in CineMode, out of fights, all settled and nothing changed)
local CINE_SLOW_PASS = 1 -- (seconds: the same, and the Calm Timer over with the settings closed, ns.SlowChecks)
-- (The three above: the timer as it was, ns.perfOld.passTimer. Now each thing
-- it was there for wakes the pass itself (2026-12-03, Tools/perf/ledger.md:
-- run q0083 had every timer pass change no frame's target and no rule word):
-- the events (Frames.lua's wake), a known end time (ns.WakeFramesAt: a hold,
-- a peek, the Calm Timer, a minimap sweep due), and the watch (Frames.lua's
-- ns.FramesWatch, every WATCH seconds out of fights: the rule words in use
-- and the frame groups' own checks, waking the pass only on a change). The
-- timer stays a long safety net: SAFE in CineMode, OFF_SAFE out of it, where
-- a wake brings the pass no sooner than OFF_WOKEN after the last (the old
-- IDLE_PASS: as before for what changes). Fights as they were, till
-- 2026-12-28: the watch there too, at fightSettledWait.)
framesPass.SAFE, framesPass.OFF_SAFE, framesPass.OFF_WOKEN, framesPass.WATCH = 5, 2, 0.5, 0.25
framesPass.watchAt, framesPass.looked, framesPass.lookEventAt = 0, 0, -math.huge
-- The pass again at t (GetTime seconds) at the latest: the soonest asked is
-- kept, and each whole pass starts it afresh (what it reads asks again).
-- why: a fixed name ("end: calm"), what woke it as /cine debug framepass and a
-- CPU recording say (no string made).
function ns.WakeFramesAt(t, why)
	if t and t > GetTime() and (framesPass.wakeAt == nil or t < framesPass.wakeAt) then
		framesPass.wakeAt, framesPass.wakeWhy = t, why
	end
end
-- Your health or power, your pet's, or a cooldown changed (ns.framesLook, Frames.lua's wake events), out of fights with
-- every frame settled: a small look first (ns.CalmLook), and the frames' pass only when that found something. Else, and
-- where the look can't say (still fading, the last pass had no look before it: calmSeen), the pass at once, as before.
-- same: nothing else the pass goes by changed since the last (OnUpdate).
-- since: seconds since the last pass. A fade starting after a look counts from that look, as from the pass it saves
-- (looked, taken off in OnUpdate), or its first step would jump ahead.
function framesPass.EventLook(same, fadeOn, fight, immersive, framesRest, since)
	local event = ns.framesLook
	if not event then return end
	ns.framesLook, framesPass.lookEventAt = nil, GetTime()
	if ns.framesWake then return end -- (the pass runs anyway)
	if same and fadeOn and framesPass.calmSeen and not (fight or immersive or framesRest or ns.previewRows
		or ns.layoutFadeUntil) then
		framesPass.calmAt = GetTime()
		if Step(ns.CalmLook, true) == false then
			framesPass.looked = since
			if ns.profiling then ns.ProfileCount("frames look, no pass needed: " .. event) end
			return
		end
	end
	ns.framesWake = event
end
-- The mouse moved (ns.Pace's read, every idleTick.MOUSE_EVERY seconds): with
-- the frames faded at the last pass, the hover probe at once (Frames.lua's
-- ns.HoverProbe: on or off a faded frame?). true: the tick must run now, for
-- the frames pass (something changed, the probe errored, or nothing to probe:
-- out of CineMode with unit frame parts hidden, the pass decides as before).
-- false: the move counts as where the pass last was (pass.x, pass.y), and the
-- tick keeps its quiet pace. It held the full pace the whole move before.
function framesPass.MouseProbe(p)
	local pass = framesPass
	local fadeOn = (ns.lastCinematic and ns.fadeDemo ~= "show") or ns.previewRows ~= nil or ns.layoutFadeUntil ~= nil
		or ns.fadeDemo == true
	if not (fadeOn and pass.fadeOn and pass.x and ns.HoverProbe) then return true end
	if p.x == pass.x and p.y == pass.y then return false end
	pass.probedAt = p.readAt
	if Step(ns.HoverProbe) == false then
		pass.x, pass.y = p.x, p.y
		return false
	end
	return true
end

-- The idle tick: with nothing moving (every frame settled, no fight, camera,
-- move, fade or effect under way, the mouse and keys still), the tick runs
-- only CINE seconds apart in CineMode (what brings the UI back: a tenth of a
-- second at most) and OFF seconds apart out of it (CineMode starting, the UI
-- fading out: within a second). Each tick asked again the same questions 33
-- times a second for nothing: three quarters of our time standing still, an
-- offline profile, 2026-11-20. What the frames go by (ns.framesWake, in
-- CineMode) brings the tick at once, and a change (CineMode, a fight, an
-- effect wanted, a woken pass) keeps the full pace until its fades are done.
-- (One table: this file's main chunk is near Lua's 200 locals.)
local idleTick = { CINE = 0.1, OFF = 1, MAX_STEP = 0.25, busyUntil = 0, effects = {}, runs = 0 }
-- (The longest fade a change can start: the UI's, music, the zone tint, the
-- letterbox, plates. The full pace that long after one, and a little more.)
function idleTick.Settle()
	local db = ns.db
	return math.max(db.fadeOutTime or 0, db.fadeInTime or 0, db.musicFadeTime or 0, db.zoneFadeTime or 0,
		db.letterboxTime or 0, db.plateNameFadeTime or 0) + 0.5 -- (plates' changes: the fade times above, 2026-11-25)
end
-- A shown tooltip keeps the full pace only while the Tooltips page handles
-- tooltips (ns.UpdateTooltip's checks, Effects.lua). Off, the default, the
-- tick doesn't read it: a unit coming under the mouse wakes the pass anyway.
-- Only for TOOLTIP_HOLD after it shows or gets its unit (ns.tooltipShownAt,
-- Effects.lua): its checks catch the game's reuse then; after, a tooltip
-- left up under a still mouse is quiet like the rest (its checks ten times
-- a second; the mouse moving, a new mouseover or a fade bring the full pace
-- back). Held the whole time it was up: in a city, with the cursor resting on
-- an NPC, the tick ran its jobs every other frame, 48% of frames busy for a
-- tooltip (run q2b27, 2026-12-02).
idleTick.TOOLTIP_HOLD = 1
function idleTick.TooltipHolds()
	return ns.TooltipsHandled ~= nil and ns.TooltipsHandled() and Flag(GameTooltip:IsShown())
		and ((ns.perfOld and ns.perfOld.tooltip) or GetTime() - (ns.tooltipShownAt or -math.huge) < idleTick.TOOLTIP_HOLD)
		or false
end
-- (The mouse read every MOUSE_EVERY seconds while it can bring a frame up:
-- ns.Pace. A tooltip shown with the Tooltips page on: the mouse moving keeps
-- the full pace for its checks.)
idleTick.MOUSE_EVERY = 0.06
function idleTick.TooltipUp()
	return ns.TooltipsHandled ~= nil and ns.TooltipsHandled() and Flag(GameTooltip:IsShown()) or false
end
-- (Profiling only: the first of ns.Pace's reasons that holds, as its count's
-- whole name: made once each, idleTick.CountName.)
function idleTick.BusyWhy(now, fight, cine, mouseMoved, unitParts)
	if fight and ns.perfOld and ns.perfOld.fight then return "tick busy: fight" end
	if idleTick.Held(now) then return idleTick.CountName("tick busy: settling: ", idleTick.busyWhy) end
	-- (Fade-only first: it is never settled, so the line below took it and the
	-- two couldn't be told apart, 2026-12-06.)
	if ns.framesFadeOnly then return "tick busy: frames fade-only" end
	if not ns.framesSettled then return "tick busy: frames fading" end
	if idleTick.restFading then return idleTick.CountName("tick busy: fading: ", idleTick.restFading) end
	if cine and (ns.framesWake or ns.framesLook) then
		return idleTick.CountName("tick busy: wake: ", ns.framesWake or ns.framesLook)
	end
	if ns.playerMoving or ns.stopWhileGliding then return "tick busy: moving" end
	if ns.OnTaxi() then return "tick busy: flight" end
	if idleTick.TooltipHolds() then return "tick busy: tooltip shown (Tooltips page on)" end
	if ns.IsChatActive and ns.IsChatActive() then return "tick busy: chat typing" end
	if mouseMoved and (cine or unitParts) then return "tick busy: mouse moved" end
	return "tick busy: other (dead, keys, preview, demo, immersive)"
end
-- The pace, one answer a frame for every loop that slows down while nothing
-- happens (this tick, the camera director), so they all go quiet and wake
-- together rather than each asking the same questions its own way:
--   fight, fightStarted: in a fight; and it began this frame (the UI's combat
--     fade in: the one thing that can't wait, so every loop runs at once);
--   quiet: nothing moving (no flight, death, fade, effect or change under
--     way, the mouse and keys still, no tooltip or chat input; walking and a
--     fight count as quiet on their own: pace.moving, pace.fight);
--   wait: seconds a quiet loop may wait between looks (0: not quiet): CINE in
--     CineMode (the UI coming back), OFF out of it (CineMode starting), CINE
--     there too with something of it kept up outside CineMode, walking or in
--     a fight.
local pace = { at = -1, fight = false, fightStarted = false, quiet = false, wait = 0 }
function ns.Pace()
	local now = GetTime()
	if pace.at == now then return pace end
	pace.at = now
	local fight = (InCombatLockdown() or Flag(UnitAffectingCombat("player"))) and true or false
	pace.fightStarted = fight and not pace.fight
	pace.fight = fight
	if not ns.db then
		pace.quiet, pace.wait, pace.fadeStep = false, 0, false
		return pace
	end
	local cine = ns.lastCinematic
	-- (The mouse moving: in CineMode it may come onto a faded frame; out of it
	-- it matters over unit frames with parts hidden. Read only then, every
	-- MOUSE_EVERY seconds: the hover probe's own pace, so a frame under the
	-- mouse still starts fading in within it. A move found brings the tick's
	-- probe at once (the tick, Core.lua's OnUpdate: framesPass.MouseProbe), not
	-- the full pace: the tick ran ~33 times a second for a probe that answers
	-- at most ~16, and read the cursor every frame out of CineMode for nothing.
	-- pace.x, pace.y: the last read (nil when not read). ns.perfOld.hover: every
	-- frame and the full pace, as before.)
	local unitParts = ns.AnyUnitPartHidden and ns.AnyUnitPartHidden() or false
	local hoverOld = ns.perfOld and ns.perfOld.hover
	local watch = cine or unitParts or ns.previewRows or ns.layoutFadeUntil or ns.fadeDemo
	local mouseMoved = false
	if hoverOld or (watch and now - (pace.readAt or -math.huge) >= idleTick.MOUSE_EVERY) then
		pace.readAt = now
		local x, y = ns.CursorPosition()
		mouseMoved = x ~= pace.x or y ~= pace.y
		pace.x, pace.y = x, y
	elseif not watch then
		pace.x, pace.y, pace.readAt = nil, nil, nil
	end
	pace.mouseMoved = mouseMoved and (cine or unitParts) and true or false
	-- (The game's answers that change slower than a frame and have events
	-- of their own (a flight, death, chat typing, a tooltip, Chat Cam's
	-- immersive): asked again every CINE seconds while it's been quiet,
	-- every frame otherwise. Fights, moving, the mouse, fades and wakes stay
	-- every frame. Asked every frame standing still, they were most of the
	-- pace's 0.03 ms a frame, run q335a 2026-12-02.)
	-- (Only once the quick ones say nothing's going on. In a fight too since
	-- it's no longer busy on its own, 2026-12-03: a tooltip hold, chat typing
	-- or a modifier key held there keeps the full pace, as out of one.)
	-- (Walking: not busy on its own. Its start and stop are events, and what
	-- goes by it on this tick (CineMode off after moving N s, N 1 s at least;
	-- the frames' moving rows, on the pass's own timer) needs a tenth of a
	-- second at most: wait below. It held the full pace 33 times a second the
	-- whole walk, 72% of frames in the 12-03 13:12 city run. pace.moving: the
	-- camera director still steps at its walking pace. ns.perfOld.walk: as before.)
	local moving = (ns.playerMoving or ns.stopWhileGliding) and true or false
	pace.moving = moving
	local walkOld = moving and ns.perfOld and ns.perfOld.walk
	-- (A fight: not busy on its own either. Its start runs this frame
	-- (fightStarted, OnUpdate) and holds the full pace for its fade in
	-- (idleTick.Note); after, all it does has a timer or event of its own:
	-- the frames pass its fightWait / fightSettledWait and its wakes, the
	-- ready icons their 0.1 s, CVars, plates, tint, letterbox and music only
	-- while moving (idleTick.RestMoving). It held the full pace the whole
	-- fight, 53% of frames in the 12-03 10:24 open world run. Quiet, it waits
	-- CINE, in CineMode or out. pace.fight: the camera director and the plate
	-- keeper keep their fight pace. ns.perfOld.fight: as before.)
	local fightOld = fight and ns.perfOld and ns.perfOld.fight
	-- (The hold: idleTick.Held, let go while nothing it covers moves, back
	-- if something starts before its end.)
	local held = idleTick.Held(now)
	-- (The frames' fades are kept apart: with only frames fading, each able to
	-- go on alone (ns.framesFadeOnly) and nothing else going on, the tick steps
	-- just those fades each frame and runs the rest at its quiet wait,
	-- pace.fadeStep (OnUpdate). The minimap's quest giver reveal fading in and
	-- out as givers come and go turning in a city held the whole tick every
	-- frame, a quarter of the frames, /perf 2026-12-06. Still not quiet: the
	-- other loops see the fades as before. ns.perfOld.fadeStep: the whole tick.)
	local framesFading = not ns.framesSettled or ns.framesFadeOnly
	local busy = fightOld or pace.fightStarted or held
		or (cine and (ns.framesWake or ns.framesLook)) or ns.previewRows or ns.layoutFadeUntil
		or ns.fadeDemo or ns.effectsDemo or ns.plateDemo
		or walkOld
		-- (The mouse moving keeps the full pace only as before (ns.perfOld.hover)
		-- or under a shown tooltip the Tooltips page handles: its checks ran at
		-- the full pace while the mouse moved, kept.)
		or (pace.mouseMoved and (hoverOld or idleTick.TooltipUp()))
		-- (A fade of the tick's second half, no hold needed: idleTick.RestFading,
		-- kept at its last run. Audit 2026-12-03, F1.)
		or idleTick.restFading
	-- (The slow checks' kept answer below goes by calm last frame, fades aside,
	-- so fades going on don't ask them every frame.)
	local calmBefore = pace.calm
	pace.calm = false
	if not busy then
		-- (ns.perfOld.pace: asked every frame as before 9348222, Dev/PerfTest.lua's turn step.)
		if not (calmBefore and pace.slowAt and now - pace.slowAt < idleTick.CINE) or (ns.perfOld and ns.perfOld.pace) then
			pace.slowAt = now
			pace.slowBusy = ns.OnTaxi() or Flag(UnitIsDeadOrGhost("player")) or IsModifierKeyDown()
				or (ns.IsChatActive and ns.IsChatActive()) or idleTick.TooltipHolds()
				or (ns.ChatCamImmersive and ns.ChatCamImmersive()) or false
		end
		busy = pace.slowBusy
		pace.calm = not busy -- (as pace.quiet was, fades aside)
	end
	pace.fadeStep = not busy and not fight and ns.framesFadeOnly and not ns.framesSettled
		and not (ns.perfOld and ns.perfOld.fadeStep) or false
	busy = busy or framesFading
	pace.quiet = not busy
	if not pace.quiet then
		pace.wait = 0
		-- (/cine debug cpu: what kept it busy, a frame's count each.)
		if ns.profiling and ns.ProfileCount then ns.ProfileCount(idleTick.BusyWhy(now, fight, cine,
			mouseMoved, unitParts)) end
		-- (The tick asleep (idleTick.Sleep): any look that finds something to
		-- do wakes it, its sleep timer's or another loop's. A fight's start
		-- kept for it: the next frame's pace no longer says so.)
		if idleTick.sleep.on then
			if pace.fightStarted then idleTick.sleep.fightLatch = true end
			idleTick.Resume(pace.fightStarted and "fight started" or "busy")
		end
	elseif cine or unitParts or ns.db.outsideCinePlates or moving or fight then
		pace.wait = idleTick.CINE
		if ns.profiling and ns.ProfileCount then
			if fight then ns.ProfileCount("tick quiet: fight")
			elseif moving then ns.ProfileCount("tick quiet: walking") end
		end
	else
		pace.wait = idleTick.OFF
		for _, key in pairs(OUTSIDE_EFFECT) do
			if ns.db[key] then pace.wait = idleTick.CINE break end
		end
	end
	-- (Asleep, the mouse moved where it matters: the tick's probe, kept for it.)
	if pace.mouseMoved and idleTick.sleep.on then
		idleTick.sleep.mouseLatch = true
		idleTick.Resume("mouse moved")
	end
	return pace
end
-- Whether the "in case" re-checks may slow down: out of a fight, the Calm
-- Timer after one run out, the settings window closed (a setting changed
-- there counts at once), and no preview or demo. What changes in a fight is
-- partly hidden from addons there (secret values, events held back), so
-- every check keeps its full pace then. Out of one, the game's events bring
-- each check on at once as before (your target, a cast, mount, zone, group,
-- plates coming and going...); only the timers for what has no event (a
-- distance, a setting changed by a command) wait longer. Once a frame.
idleTick.slow = { at = -1, on = false }
function ns.SlowChecks()
	local slow, now = idleTick.slow, GetTime()
	if slow.at ~= now then
		slow.at = now
		local why
		if ns.db == nil then why = "loading"
		elseif InCombatLockdown() or Flag(UnitAffectingCombat("player")) then why = "in a fight"
		elseif (ns.InCalm and ns.InCalm()) or (ns.FightLingering and ns.FightLingering()) then why = "Calm Timer"
		elseif ns.SettingsPanelShown() then why = "settings open"
		elseif ns.previewRows or ns.layoutFadeUntil or ns.fadeDemo or ns.effectsDemo or ns.plateDemo then
			why = "a preview or demo"
		end
		slow.on = why == nil
		-- (/cine debug cpu: a frame's count each, on or what kept them off.)
		if ns.profiling and ns.ProfileCount then ns.ProfileCount("slow checks " .. (why and ("off: " .. why) or "on")) end
	end
	return slow.on
end
-- Seconds the tick waits now: the pace's, and TICK at least; TICK while
-- something of the tick's own is under way.
function idleTick.Wait(p)
	if idleTick.wake then
		idleTick.wake = nil
		return TICK
	end
	if framesPass.scanning or switchedProfile or GetTime() < startSnapUntil or calmTrace.endedAt then
		return TICK
	end
	return math.max(TICK, p.wait)
end
-- After a tick: a change starts the full pace for its fades.
-- Only a wake that starts a fade of its own outside the frames' pass (plates,
-- the target's, tint, music, letterbox: your target or focus, the place, the
-- group, resting, a form or mount, your pet) holds it Settle() seconds. A
-- peek, a reveal, a chat line or the mouse on a unit fades frames, and the
-- pass's own fades keep the full pace already (ns.framesSettled, ns.Pace).
-- (Every wake held it: in a city, chat lines and peeks kept the tick at 26 a
-- second standing still, not 10. 2026-11-22, Tools/perf/ledger.md.)
idleTick.HARD_WAKE = { PLAYER_TARGET_CHANGED = true, PLAYER_FOCUS_CHANGED = true, GROUP_ROSTER_UPDATE = true,
	ZONE_CHANGED = true, ZONE_CHANGED_INDOORS = true, ZONE_CHANGED_NEW_AREA = true, PLAYER_UPDATE_RESTING = true,
	UPDATE_SHAPESHIFT_FORM = true, PLAYER_MOUNT_DISPLAY_CHANGED = true, UNIT_PET = true,
	UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_START = true,
	UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true, ["group changed"] = true,
	["fade demo"] = true, ["mouseover demo"] = true }
function idleTick.Note(now, cinematic, fight, wakeEvent)
	local hard = wakeEvent and idleTick.HARD_WAKE[wakeEvent]
	-- (The tick's second half at once after a hard wake: its fades start there.)
	if hard and idleTick.rest then idleTick.rest.hard = true end
	if cinematic ~= idleTick.cine or fight ~= idleTick.fight or (cinematic and hard) then
		-- (busyHard: only a hard wake, CineMode and the fight as they were: for
		-- /cine debug perf settlecheck's log. Every hold lets go alike, SettleDone.)
		idleTick.busyHard = cinematic == idleTick.cine and fight == idleTick.fight
		-- (In a fight, a cast's or your target's hold only till the second half
		-- has run once after it: FIGHT_WAKE, SettleDone.)
		idleTick.busyShort = idleTick.busyHard and fight and idleTick.FIGHT_WAKE[wakeEvent] or nil
		idleTick.cine, idleTick.fight = cinematic, fight
		idleTick.busyUntil, idleTick.busyAt = now + idleTick.Settle(), now
		idleTick.busyWhy = hard and wakeEvent or "CineMode or a fight changed"
	end
end
-- In a fight, these wakes' holds end as soon as the second half has run once
-- after them (it marks what they started: your target's plate, the ready
-- icons) and nothing moves, not SETTLE_GRACE later: with a cast every second
-- or two, each start, stop and target change held the full pace 0.2 s, about
-- half the fight's frames (run q9f9c, 2026-12-03: 70 ticks a second, 0.23 ms
-- a frame, "settling: UNIT_SPELLCAST_START" 27 frames a second). A fade they
-- start later is still caught: the second half runs every CINE in a fight,
-- and Held takes the pace back once something moves. ns.perfOld.castHold:
-- SETTLE_GRACE, as before.
idleTick.FIGHT_WAKE = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_START = true,
	UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true, PLAYER_TARGET_CHANGED = true,
	PLAYER_FOCUS_CHANGED = true }
-- A hard wake's hold (your target, focus, a cast, the place...) ends once,
-- SETTLE_GRACE after it, nothing is moving: no frame fading, nothing of the
-- second half's (plates, tint, letterbox, music, ready icons: RestMoving).
-- It held the full pace the whole longest fade time + 0.5 s after every one
-- of them, fading or not: 29% of frames in the 12-03 10:24 open world run,
-- mostly target changes. The grace lets the second half run once (the
-- frame after the wake's tick) and mark what it started. CineMode or a fight
-- changing, and an effect wanted on or off, let go the same way since
-- 2026-12-03 (Tools/audits/2026-12-03-settle-hold-whole.md): each of their
-- fades raises its flag within a frame (the frames pass runs before Note;
-- the second half the next frame, its tint, letterbox, music and plates
-- asked at once on CineMode or the fight changing). They held the whole
-- fade time + 0.5 s, fading or not. (ns.perfOld.settle: as before 7bd34667.)
idleTick.SETTLE_GRACE = 0.2
function idleTick.SettleDone(now)
	local since = now - (idleTick.busyAt or now)
	local short = idleTick.busyShort and not (ns.perfOld and ns.perfOld.castHold)
	if short then
		-- (The second half run since the wake: its tick's run, the frame after.)
		local rest = idleTick.rest
		if not (rest and rest.ranAt and rest.ranAt > (idleTick.busyAt or now)) then return false end
	elseif since < idleTick.SETTLE_GRACE then
		return false
	end
	if not ns.framesSettled or ns.framesFadeOnly or (ns.perfOld and ns.perfOld.settle) then
		return false
	end
	return idleTick.RestMoving() == nil
end
-- Whether a hold keeps the full pace now: till its end (busyUntil), but not
-- while SettleDone says nothing moves. Let go, it comes back if something
-- starts moving before the end: a fade starting a moment after the change
-- (your target's plate coming up, a zone's tint seen at its 0.2 s look)
-- stepped 10 times a second once 7bd34667 ended the hold early for good
-- (audit 2026-12-03, Tools/audits/2026-12-03-settle-hold-end.md). Never
-- longer than the old whole hold. Each frame of a hold: SettleDone, ~9 us.
function idleTick.Held(now)
	if now >= idleTick.busyUntil then return false end
	if idleTick.SettleDone(now) then
		if ns.profiling and ns.ProfileCount then ns.ProfileCount("tick settle let go early") end
		return false
	end
	return true
end
ns.idleTick = idleTick -- (tests: Tools/offline/idletick.lua)
-- After the effects are asked: one wanted on or off now starts the full pace too.
function idleTick.NoteEffects(now, wanted)
	local was = idleTick.effects
	for _, key in ipairs(GRID_EFFECTS) do
		if was[key] ~= wanted[key] then
			was[key] = wanted[key]
			-- (busyAt: its own grace, not the last change's, SettleDone; the whole grace, not a fight wake's.)
			idleTick.busyUntil, idleTick.busyAt, idleTick.busyShort = now + idleTick.Settle(), now, nil
		end
	end
end
-- The most of a wait a fade takes as one step: a fade starting as an idle
-- wait ends doesn't jump ahead by the whole wait (a slow frame still counts in full).
function idleTick.Step(elapsed, frameElapsed)
	return math.min(elapsed, math.max(idleTick.MAX_STEP, frameElapsed))
end
-- The tick's second half (tickRest: the effects, letterbox, tint, CVars,
-- music, plates, ready icons, tooltip, taxi) has a pace of its own: ~0.53 ms
-- a run, and it ran with every busy tick, 28 a second walking with none of
-- its own fades moving (/perf 2026-12-03). Every tick while it matters
-- (RestWhy: a fight starting or ending, CineMode changing, a hard wake, plates woken, a tooltip
-- hold, a demo or preview, or one of its own parts still moving); else every
-- CINE seconds, its held time capped at MAX_STEP. Test: Tools/offline/idletick.lua.
-- (held: seconds since it last ran; hard: a hard wake since; ranAt: GetTime.)
idleTick.rest = { held = 0, ranAt = -math.huge, hard = false, followUntil = -math.huge }
-- The second half at rest (2026-12-03, the rest sleep): standing still, out
-- of fights, the "in case" checks slowed (ns.SlowChecks: no Calm Timer, the
-- settings closed, no preview) and nothing of its own moving, it runs only
-- when something it goes by may have changed (rest.dirty: a frames pass ran,
-- a wake, plates coming or going, a game setting, a flight's start or end,
-- your flags, the settings) or REST_SAFE after its last run, for what has no
-- event. It ran every CINE (10 a second in CineMode), ~0.5 ms each, for the
-- same answer. Walking, a fight, a hold, a fade: every CINE as before.
-- (ns.perfOld.restSleep: as before.)
idleTick.REST_SAFE = 1
-- (After a run with a reason (a change, a wake, dirty): every CINE for
-- REST_FOLLOW more. Its parts look on clocks of their own, fed by its runs
-- (the tint's and music's 0.2 s, the plates' 0.5 s): asleep straight after,
-- a fight's end started the tint's fade up to 1 s late. tickrestmatrix.)
-- (The plates' timed roll, ns.plates.rollOnly: a sweep a few plates a step,
-- every CINE till it's done, as before; asleep it took 10 times as long.)
idleTick.REST_FOLLOW = 0.6
idleTick.CALM_LOOK = 0.25 -- (Exit Calm Timer when healthy: its look while waiting, see the tick)
idleTick.MOVING = { plates = true, tint = true, letterbox = true, music = true, ["ready icons"] = true, flight = true,
	-- (Not a change of the whole half either, 2026-12-07: a plate coming or
	-- going the plates pass takes (ns.plates.WakeFor) runs it once; the
	-- follow after it made a third of the walking runs, city walks. A
	-- tooltip's first second: its own checks, the "tooltip only" runs.)
	["plates woken"] = true, ["tooltip hold"] = true }
-- Event-based since 2026-12-07 (the event audit; the user: "unless something
-- 100% has to be on a tick, it doesn't stay there"). The second half runs on
-- what changed (rest.dirty: the WAKE events below, the frames' wakes and
-- passes, the settings, a rule word the facts watch saw change), on a time a
-- part of it asked for (ns.RestAt: the Calm Timer's end, a new place's bars
-- going, the tint's weather and clock looks, the music's camera handover, a
-- cooldown's end...), while one of its parts moves (RestMoving: fades, the
-- plates' roll, a flight), and REST_FOLLOW after a change (its parts' own
-- look paces, 0.2-0.5 s: bounded, ends with the change). Gone: its 0.1 s
-- clock walking and in fights (commit 6668a330 kept it "as before", no input
-- named) and the 1 s REST_SAFE at rest. Walking changes only the position
-- words (indoors, swimming...): the facts watch looks at those while you move
-- (Frames.lua tickTables.FactsLookDue). ns.perfOld.restEvent: as before.
function idleTick.RestWaits(now, fight)
	local rest = idleTick.rest
	if ns.perfOld and (ns.perfOld.restEvent or ns.perfOld.restSleep) then
		if rest.dirty or fight or ns.playerMoving or ns.stopWhileGliding or ns.perfOld.restSleep
			or now < rest.followUntil or (ns.plates and ns.plates.rollOnly) then
			return false
		end
		return now - rest.ranAt < idleTick.REST_SAFE - 0.01 and ns.SlowChecks()
	end
	if rest.dirty or now < rest.followUntil or (ns.plates and ns.plates.rollOnly)
		or (rest.dueAt and now >= rest.dueAt) then
		return false
	end
	-- (Our settings window or Style Studio open: a setting can change with no
	-- bump (ns.SettingsGate asks each time then too), so a whole run every
	-- REST_SAFE as before, taken as a change. Rare; the window's own rows
	-- wake what they change at once anyway.)
	if ns.SettingsWindowOpen and ns.SettingsWindowOpen() and now - rest.ranAt >= idleTick.REST_SAFE - 0.01 then
		rest.settingsLook = true
		return false
	end
	return true
end
-- Something the second half goes by changed (why: a fixed name): it runs
-- at the tick's next run (asleep: its next look, CINE in CineMode).
function ns.RestDirty(why)
	idleTick.rest.dirty = true
	if ns.profiling and ns.ProfileCount and why then ns.ProfileCount(idleTick.CountName("tick rest dirty: ", why)) end
end
idleTick.RestDirty = ns.RestDirty
-- A part of the second half needs a run at t (GetTime) for what has no event
-- (a known end: the Calm Timer, a new place's bars, a cooldown...). One slot
-- each (why: a fixed name), so a far time (the Calm Timer's minute) isn't
-- lost to a nearer one; t nil lets the slot go. rest.dueAt: the soonest.
-- Kept when it passes till the run takes it (RestDue). No garbage.
idleTick.restDue = {}
-- (Times that are changes of their own when they come: RestDue.)
idleTick.CHANGE_TIMES = { ["calm timer end"] = true }
function idleTick.RestDueSoonest()
	local rest, soonest, soonestWhy = idleTick.rest, nil, nil
	for why, t in pairs(idleTick.restDue) do
		if soonest == nil or t < soonest then soonest, soonestWhy = t, why end
	end
	rest.dueAt, rest.dueWhy = soonest, soonestWhy
end
function ns.RestAt(t, why)
	local slots, rest = idleTick.restDue, idleTick.rest
	why = why or "a part's time"
	local was = slots[why]
	if was == t then return end
	slots[why] = t
	if t and (rest.dueAt == nil or t < rest.dueAt) then
		rest.dueAt, rest.dueWhy = t, why
	elseif was and was == rest.dueAt then
		idleTick.RestDueSoonest()
	end
end
-- The tick asleep (idleTick.Sleep, below the tick): its OnUpdate off while
-- it waits, a timer at its next due time. (on, at: since; dueAt; every: its
-- look's pace; the fight start and the mouse move kept for its next run.)
idleTick.sleep = { on = false, at = 0, dueAt = 0, every = 0.1, pending = false }
-- What of its own is still moving (or nil): each part's flag, set as it runs.
function idleTick.RestMoving()
	local plates = ns.plates
	if plates and plates.quiet == false and not plates.rollOnly then return "plates" end
	return idleTick.RestMovingBesidesPlates()
end
-- The same, the plates left out (idleTick.RestDue's plates-only runs).
function idleTick.RestMovingBesidesPlates()
	if ns.tintPace and (ns.tintPace.busy or (ns.tintPace.Hot and ns.tintPace.Hot())) then return "tint" end
	if ns.letterboxMoving or ns.letterboxDirty then return "letterbox" end
	if ns.musicPace and ns.musicPace.busy then return "music" end
	if ns.readyPace and ns.readyPace.moving then return "ready icons" end
	if ns.taxiBusy then return "flight" end
	return nil
end
-- What of its own is fading where you see it (or nil): RestMoving's fades,
-- not its redraws (the tint's drift and clock, the letterbox marked dirty,
-- the plates' timed roll) or the flight. ns.Pace keeps the full pace for it,
-- so it steps every frame: with no hold under way (a plate added, a ready
-- icon in a fight, the death screen after you revive, the tint's inn or
-- weather, music for a camera, any of them out of CineMode) it stepped once
-- per quiet wait, 0.1 s or 1 s. Asked once a second-half run (NoteRest),
-- the pace reads the answer kept: ~7 us a call, 0.66 ms a second asked
-- every frame (q8666). Audit 2026-12-03, F1; Tools/offline/restpacematrix.lua.
function idleTick.RestFading()
	local plates = ns.plates
	if plates and plates.quiet == false and not plates.rollOnly then return "plates" end
	if ns.tintPace and ns.tintPace.fading then return "tint" end
	if ns.DeathScreenBusy and ns.DeathScreenBusy() then return "death screen" end
	if ns.letterboxMoving then return "letterbox" end
	if ns.musicPace and ns.musicPace.busy then return "music" end
	if ns.readyPace and ns.readyPace.moving then return "ready icons" end
	return nil
end
-- A part's step this run: its held time while it moves; starting from rest,
-- this frame's own. The held time is the wait since the half last ran (up to
-- MAX_STEP, 0.25 s), with nothing moving through it: the letterbox's fight
-- fade out (Fade in time in fights, 0.2 s) took the bars out in that one
-- step, no slide (the user, 2026-12-09: "there used to be a letterbox
-- transition but now its instant"). Tools/offline/letterboxfightout.lua.
function idleTick.StartStep(moving, held, frameElapsed)
	if moving or not frameElapsed or frameElapsed >= held then return held end
	return frameElapsed
end
ns.StartStep = idleTick.StartStep -- (the tint's and music's fades too, with ns.restFrameStep)
-- (After the second half ran: its answer for ns.Pace till the next run.
-- ns.perfOld.restPace: not read, as before.)
function idleTick.NoteRest()
	idleTick.restFading = not (ns.perfOld and ns.perfOld.restPace) and idleTick.RestFading() or nil
end
-- Why it runs this tick (nil: it may wait). fight: in one now.
function idleTick.RestWhy(fight, cinematic)
	local rest = idleTick.rest
	-- (A fight itself: its 0.1 s since 2026-12-03, as walking. Each of its
	-- parts with a fade moving says so (RestMoving), the ready icons keep
	-- their own 0.1 s in fights, CVars a 0.5 s recheck, the combat rows'
	-- warm-up skips settled fights; the start and end still run it at once.
	-- Every tick only mattered while the tick ran full pace for a fading
	-- frame, ~2 runs of ~0.5 ms for one. ns.perfOld.fight: as before.)
	if fight and ns.perfOld and ns.perfOld.fight then return "fight" end
	if fight ~= idleTick.restFight then return "fight changed" end
	if cinematic ~= ns.lastCinematic then return "CineMode changed" end
	if rest.hard then return "hard wake" end
	if ns.plates and ns.plates.seen and ns.plates.seen.at == nil then return "plates woken" end
	if idleTick.TooltipHolds() then return "tooltip hold" end
	if idleTick.DemoUp() then return "demo or preview" end
	return idleTick.RestMoving()
end
function idleTick.DemoUp()
	return ns.previewRows or ns.layoutFadeUntil or ns.fadeDemo or ns.effectsDemo or ns.plateDemo
		or (ns.atmoPreview and ns.atmoPreview.kind)
end
-- (Profiling only: a count's name made once per reason, not a new string
-- each frame: the recordings counted those texts as the tick's garbage.)
idleTick.countNames = {}
function idleTick.CountName(prefix, why)
	local names = idleTick.countNames[prefix]
	if not names then
		names = {}
		idleTick.countNames[prefix] = names
	end
	local key = why == nil and "nil" or why
	local name = names[key]
	if not name then
		name = prefix .. tostring(why)
		names[key] = name
	end
	return name
end
-- Whether the second half runs now; the elapsed time to give it if so, its
-- plates' own (platesElapsed), and whether only the plates run (platesOnly).
-- (restElapsed: this tick's step, idleTick.Step's.)
-- Plates only: when the one thing moving is the plates' fade step
-- (ns.plates.fadeOnly: your target's or the mouse's fade), between whole
-- runs every CINE. Each tick of a 1.5 s target fade ran every part (the
-- ready icons, tint, CVars, music, combat rows...: ~0.32 ms besides the
-- plates) for the plates' sake. A part of its own moving, a wake, a change:
-- the whole run as before. ns.perfOld.restPlatesOnly: every part, as before.
function idleTick.RestDue(now, fight, cinematic, restElapsed)
	local rest = idleTick.rest
	rest.held = rest.held + restElapsed
	rest.platesHeld = (rest.platesHeld or 0) + restElapsed
	local why = idleTick.RestWhy(fight, cinematic)
	-- (A time a part asked for, ns.RestAt: due now. Taken below as it runs.)
	local timeDue = rest.dueAt ~= nil and now >= rest.dueAt
	-- (A fight's start: the second half the frame after, not in the fight's
	-- first frame with the frames pass's combat fade in (the one thing that
	-- can't wait) and the fight's events: its cooldown icons (0.6 ms), plates
	-- pass (0.45) and combat rows' warm-up sat in that frame, /perf 2026-12-05
	-- q0b0c. Its time is kept (rest.held); the tick that frame sets the next
	-- one going. ns.perfOld.restFightNow: in that frame, as before.)
	-- (A fight's end the same, 2026-12-05 qf05a: its combat rows' warm-up
	-- (0.7 ms) and ready icons (0.7) sat in the end frame with the fight's
	-- end events and the frames' fade out. ns.perfOld.restFightEndNow: in
	-- that frame, as before. rest.fightSeenFor: which change was seen,
	-- cleared once none is waiting, so a fight flicked off and on before a
	-- run still waits its frame.)
	if why ~= "fight changed" then
		rest.fightSeenAt, rest.fightSeenFor = nil, nil
	elseif not (ns.perfOld and (fight and ns.perfOld.restFightNow or not fight and ns.perfOld.restFightEndNow)) then
		if rest.fightSeenFor ~= fight then rest.fightSeenAt, rest.fightSeenFor = now, fight end
		if rest.fightSeenAt == now then
			if ns.profiling and ns.ProfileCount then
				ns.ProfileCount(fight and "tick rest: a fight's first frame, the next"
					or "tick rest: a fight's end frame, the next")
			end
			return false
		end
	end
	-- (A hundredth under CINE: ticks a frame apart land a hair either side of it.)
	if not why and now - rest.ranAt < idleTick.CINE - 0.01 and not (ns.perfOld and ns.perfOld.rest) then
		if ns.profiling and ns.ProfileCount then ns.ProfileCount("tick rest: waited") end
		return false
	end
	if not why and idleTick.RestWaits(now, fight) then
		if ns.profiling and ns.ProfileCount then ns.ProfileCount("tick rest: at rest, nothing changed") end
		return false
	end
	local cap = math.max(idleTick.MAX_STEP, restElapsed)
	local platesElapsed = math.min(rest.platesHeld, cap)
	rest.platesHeld = 0
	if why == "plates" and not rest.dirty and ns.plates and ns.plates.fadeOnly
		and now - rest.ranAt < idleTick.CINE - 0.01 and idleTick.RestMovingBesidesPlates() == nil
		and not (ns.perfOld and ns.perfOld.restPlatesOnly) then
		if ns.profiling and ns.ProfileCount then ns.ProfileCount("tick rest ran: plates only") end
		return true, 0, platesElapsed, true
	end
	-- (Tooltip only: a tooltip's first second, TOOLTIP_HOLD, is for its own
	-- checks (UpdateTooltip, ~0.015 ms), between whole runs every CINE. It ran
	-- every part each tick of that second: ~0.53 ms, 3.6 times a second in a
	-- CineMode fight, 0.039 runs a frame, /perf 2026-12-05. Nothing else
	-- moving, nothing changed: those still run it whole. Their held time kept
	-- for the next whole run. ns.perfOld.restTooltipOnly: every part, as before.)
	if why == "tooltip hold" and not rest.dirty and now - rest.ranAt < idleTick.CINE - 0.01
		and idleTick.RestMoving() == nil and not idleTick.DemoUp()
		and not (ns.perfOld and ns.perfOld.restTooltipOnly) then
		rest.platesHeld = rest.platesHeld + platesElapsed -- (not stepped: kept, as rest.held)
		if ns.profiling and ns.ProfileCount then ns.ProfileCount("tick rest ran: tooltip only") end
		return true, 0, 0, false, true
	end
	if ns.profiling and ns.ProfileCount then
		ns.ProfileCount(idleTick.CountName("tick rest ran: ", why or (rest.dirty and "something changed")
			or (timeDue and rest.dueWhy) or (now < rest.followUntil and "after a change")
			or (rest.settingsLook and "settings window open") or (ns.plates and ns.plates.rollOnly and "plates rolling")
			or "its 0.1 s"))
	end
	local elapsed = math.min(rest.held, cap)
	-- (Something changed for this run, not just a part moving or the follow:
	-- the effects' rows are asked again (effectAsk.Due) and the watched rows
	-- worked out fresh. ns.perfOld.restEvent: every EFFECT_ASK as before.
	-- A part's own time (timeDue) is neither: the part that asked does its
	-- look; one whose answer changes the rows marks it (the Calm Timer's end,
	-- ns.OnCalmEnd). Each timed look also kept the follow going: the duel
	-- scan's half second held it at CINE for good, 2.7x the runs standing
	-- still (tickrestmatrix, 2026-12-07). The times in CHANGE_TIMES are
	-- changes themselves: the Calm Timer running out (no event, no signal).
	-- rest.settingsLook: our settings window's once a second, RestWaits.)
	-- (The times passed: taken; each part asks again for what it still waits on.)
	local timeChange = false
	if timeDue then
		for slot, t in pairs(idleTick.restDue) do
			if t <= now then
				idleTick.restDue[slot] = nil
				if idleTick.CHANGE_TIMES[slot] then timeChange = true end
			end
		end
		idleTick.RestDueSoonest()
	end
	rest.changed = rest.dirty or timeChange or rest.settingsLook or (why ~= nil and not idleTick.MOVING[why]) or false
	-- (Not for a part still moving (RestMoving's answers): that runs it
	-- already, and the tint's drift would keep it at CINE for good.)
	if rest.dirty or timeChange or (why and not idleTick.MOVING[why]) then rest.followUntil = now + idleTick.REST_FOLLOW end
	rest.held, rest.ranAt, rest.hard, rest.dirty, rest.settingsLook = 0, now, false, false, false
	idleTick.restFight = fight
	return true, elapsed, platesElapsed, false
end
-- (idleTick.wake: the next tick at once, set by the CineMode key's snooze and turning it on or off.)

-- (In a fight or not, once a run of the tick: OnUpdate clears it first, so
-- no event comes between the reads. Read up to three times a run, /perf
-- 2026-12-06. ns.perfOld.fightOnce: each read as before.)
function idleTick.Fight()
	if idleTick.fightRead == nil or (ns.perfOld and ns.perfOld.fightOnce) then
		idleTick.fightRead = (InCombatLockdown() or Flag(UnitAffectingCombat("player"))) and true or false
	end
	return idleTick.fightRead
end
-- Whether own alphas are checked every frame: an addon's support asks for it
-- (ns.syncEveryFrame), /cine debug alpha, or the old way is back for a test
-- (ns.syncOldFlag: that flag's name in ns.perfOld, Support/FlareUI.lua).
function idleTick.SyncAlways()
	return ns.syncEveryFrame or ns.alphaWatch or (ns.syncOldFlag and ns.perfOld and ns.perfOld[ns.syncOldFlag]) or false
end
local function OnUpdate(_, elapsed)
	idleTick.fightRead = nil
	-- Every frame (with EllesmereUI, or watching with /cine debug alpha): frames
	-- setting their own alpha are faded again before they're drawn.
	if idleTick.SyncAlways() and ns.SyncOwnAlphas then
		ns.syncFromFrame = true -- (for the profiler's count of who finds a change, Frames.lua)
		Step(ns.SyncOwnAlphas)
		ns.syncFromFrame = nil
	end
	local frameElapsed = elapsed -- (this frame's own, for idleTick.Step)
	accumulated = accumulated + elapsed
	local restNow, restElapsed, platesElapsed, platesOnly, tooltipOnly
	-- (Recording: the tick's parts no step times, as "tick: <part>". Its own
	-- time was 1.8 ms in a fight's end frame with nothing named, /perf
	-- 2026-12-05.)
	local mark = ns.profiling and debugprofilestop()
	if tickRest.cinematic ~= nil then
		local fightNow = idleTick.Fight()
		restNow, restElapsed, platesElapsed, platesOnly, tooltipOnly = idleTick.RestDue(GetTime(), fightNow,
			tickRest.cinematic, tickRest.elapsed)
		if not restNow then tickRest.cinematic = nil end
	end
	if mark then ns.ProfileAdd("tick: rest due", debugprofilestop() - mark, 0, mark) end
	-- (Only the tooltip's checks: idleTick.RestDue's tooltip-only run.)
	if tooltipOnly then
		tickRest.cinematic = nil
		Step(ns.UpdateTooltip)
	end
	-- (Only the plates' fade step: idleTick.RestDue's plates-only run.)
	if platesOnly then
		local cinematic = tickRest.cinematic
		tickRest.cinematic = nil
		Step(ns.UpdatePlates, ns.PlatesCinematic(cinematic), platesElapsed)
		Step(idleTick.NoteRest)
	end
	if tickRest.cinematic ~= nil then
		local cinematic = tickRest.cinematic
		tickRest.cinematic = nil
		-- The letterbox, tint, vignette and weather each show except where their grid row says. One
		-- kept out of fights waits out the Calm Timer after one before fading back in.
		local now = GetTime()
		mark = ns.profiling and debugprofilestop()
		local inCombat = idleTick.Fight()
		-- (The fight's end, as this half first sees it over: since 2026-12-07 it
		-- runs in a fight only when something changes, so with no frame
		-- fading (the frames pass resting) the last run in it can be the
		-- fight's start; a fight's end wakes this run at once
		-- (PLAYER_REGEN_ENABLED, UNIT_FLAGS). The checkup 2026-12-09, fix card
		-- Tools/audits/2026-12-09-calm-fight-end.md.)
		if inCombat or calmTrace.fighting then
			lastFightAt = now
		end
		if inCombat ~= calmTrace.fighting then
			calmTrace.fighting = inCombat
			if not inCombat and ns.db.calmEndsAtFull then
				ns.Log("calm", "fight ended")
			end
		end
		-- Exit Calm Timer when healthy: the Calm Timer ends calmFullAfter seconds
		-- after your health and power (and your pet's, if ticked) are back to full.
		if not inCombat and ns.db.calmEndsAtFull and now - lastFightAt < ns.db.calmTime then
			local healthy = ns.IsPlayerRecovering and Step(ns.IsPlayerRecovering) == false
				and not (ns.db.calmEndsAtFullPet and Step(ns.IsPetRecovering) ~= false)
			-- (Its end has no event: health and power come back by events
			-- (UNIT_HEALTH...), but secret on Forever in and after fights, where
			-- ns.IsPlayerRecovering goes by time windows. A look every
			-- CALM_LOOK while it waits, only inside the Calm Timer with Exit
			-- Calm Timer when healthy on; then its own end time.)
			if not healthy then
				calmHealthySince = nil
				ns.RestAt(now + idleTick.CALM_LOOK, "calm: back to full")
			else
				if not calmHealthySince then
					calmHealthySince = now
					ns.Log("calm", ("healthy %.1f sec after the fight%s: %s"):format(now - lastFightAt,
						ns.db.calmEndsAtFullPet and " (with pet)" or "", ns.VitalsReadout and Step(ns.VitalsReadout) or "?"))
				end
				ns.RestAt(calmHealthySince + (ns.db.calmFullAfter or 0), "calm: back to full")
				if now - calmHealthySince >= (ns.db.calmFullAfter or 0) then
					ns.RestAt(nil, "calm: back to full")
					local sinceFight = now - lastFightAt
					Step(ns.EndCalm, now)
					ns.Log("calm", ("calm timer ended %.1f sec after the fight, %.1f sec after healthy; fading out over %.1f sec")
						:format(sinceFight, now - calmHealthySince, ns.FadeOutTime()))
					calmTrace.endedAt = now
					calmTrace.checkAt = now + ns.FadeOutTime() + 1
				end
			end
		else
			calmHealthySince = nil
			ns.RestAt(nil, "calm: back to full")
		end
		-- (For the log: how long after that the UI is all faded; a second past the
		-- fade time, what's still up; given up after 30 sec.)
		if calmTrace.endedAt and (inCombat or now - calmTrace.endedAt > 30) then
			ns.Log("calm", (inCombat and "a fight started before the UI faded" or "the UI still isn't all faded after 30 sec")
				.. "; still up: " .. (ns.NotFadedList and Step(ns.NotFadedList) or "?"))
			calmTrace.endedAt = nil
		elseif calmTrace.endedAt and ns.AllFaded and Step(ns.AllFaded) then
			ns.Log("calm", ("all faded %.1f sec after the calm timer ended"):format(now - calmTrace.endedAt))
			calmTrace.endedAt = nil
		elseif calmTrace.endedAt and calmTrace.checkAt and now >= calmTrace.checkAt then
			calmTrace.checkAt = nil
			ns.Log("calm", ("%.1f sec after the calm timer ended, still up: %s"):format(now - calmTrace.endedAt,
				ns.NotFadedList and Step(ns.NotFadedList) or "?"))
		end
		if mark then
			ns.ProfileAdd("tick: calm checks", debugprofilestop() - mark, 0, mark)
			mark = debugprofilestop()
		end
		-- In CineMode; out of it only the effects ticked in Allow outside CineMode
		-- (CineMode page, 2026-11-13: outsideCine<Effect>, off to start with).
		local effectsOn = cinematic or false -- (a change asks the rows at once, below)
		-- (Each on while its Show in row, effect:<effect>, is: Visual Effects page;
		-- the letterbox and tint while their own page's Enable Page is on too.)
		-- (Show me's effects demo, ShowMe.lua: just its effects, for its few seconds.)
		-- (The rows asked only every EFFECT_ASK seconds, in CineMode or not, or
		-- at once when the fight or effectsOn (CineMode) changes: their fades
		-- still run every tick. Asked every tick in CineMode, the 10 rows were
		-- ~6 RowOnNow + RuleFacts a frame, Tools/perf/ledger.md 2026-11-23.)
		-- (Atmosphere left out, Modules.lua: no effect's row asked at all, none
		-- wanted; the tint's call still runs Death Vision's screen, a Vision.)
		local atmo = not LEFT_OUT.visualEffects
		if atmo and effectAsk.Due(now, inCombat, effectsOn, ns.effectsDemo, idleTick.rest.changed or false) then
			for _, key in ipairs(GRID_EFFECTS) do
				if ns.effectsDemo then
					effectAsk[key] = ns.effectsDemo[key] or false
					if key == "tint" and effectAsk[key] then ns.SetTintGate(true, true, true) end
				elseif key == "tint" then
					effectAsk[key] = ns.TintAsked(cinematic)
				else
					effectAsk[key] = effectAsk.Wanted(key, cinematic, inCombat)
				end
			end
		end
		for _, key in ipairs(GRID_EFFECTS) do
			effectWanted[key] = effectAsk[key]
		end
		if mark then ns.ProfileAdd("tick: effect rows asked", debugprofilestop() - mark, 0, mark) end
		-- (The letterbox key and a new place's few seconds: Effects.lua.)
		if atmo and not ns.effectsDemo and ns.LetterboxExtra then
			effectWanted.letterbox = Step(ns.LetterboxExtra, effectWanted.letterbox, inCombat, cinematic)
				or false
		end
		idleTick.NoteEffects(now, effectWanted)
		if atmo then
			Step(ns.UpdateLetterbox, effectWanted.letterbox, idleTick.StartStep(ns.letterboxMoving, restElapsed, frameElapsed))
		end
		-- (This frame's own time for the tint's and music's fades starting from
		-- rest, ns.StartStep: only while the tick runs them, so a call from
		-- elsewhere (the shutdown's 1e6) keeps its own step.)
		ns.restFrameStep = frameElapsed
		-- (The vignette and weather share the tint's overlay, each fading on its own.)
		Step(ns.UpdateTint, effectWanted.tint, restElapsed, effectWanted.vignette, effectWanted.weather)
		Step(ns.UpdateCVars, cinematic)
		Step(ns.UpdateReadyOnly, restElapsed) -- (Cooldown Manager icons: Frames.lua)
		Step(ns.WarmCombatShown) -- (the next frames' pass's combat rows, worked out here: Frames.lua)
		if atmo then Step(ns.UpdateMusic, cinematic, restElapsed) end
		ns.restFrameStep = nil
		Step(ns.UpdatePlates, ns.PlatesCinematic(cinematic), platesElapsed) -- (Allow outside CineMode's Nameplates)
		Step(ns.UpdateTooltip)
		Step(ns.UpdateTaxi)
		Step(idleTick.NoteRest) -- (what of it is fading: ns.Pace's full pace for it)
		if not ns.IsSuspended() then
			local changed = cinematic ~= ns.lastCinematic
			ns.lastCinematic = cinematic
			-- (The visions held to CineMode by Allow outside CineMode.)
			if changed then
				Step(ns.plates.FriendsYours, cinematic) -- (the plate settings you changed yourself: ours, or yours again)
				Step(ns.RefreshOutsideCine)
			end
		end
		-- (Watched rows, ns.WatchRow: after CineMode's set, suspended too, where
		-- ns.lastCinematic stays false. Fresh only while the frames rest, every
		-- REST_SAFE: no watch or pass works the facts out then. Since 2026-12-07
		-- on a run with something changed: the facts watch looks while the
		-- frames rest too and marks the run. ns.perfOld.restEvent: REST_SAFE.)
		local rowFresh
		if ns.perfOld and ns.perfOld.restEvent then
			rowFresh = framesPass.rested and now - framesPass.rowFreshAt >= idleTick.REST_SAFE or false
		else
			rowFresh = framesPass.rested and idleTick.rest.changed and true or false
		end
		if rowFresh then framesPass.rowFreshAt = now end
		Step(ns.CheckRowWatchers, rowFresh)
	end
	-- (A fight starting: this frame, not at the next tick: the UI's combat fade
	-- in is the one thing that can't wait. Nothing moving otherwise: a longer
	-- wait, ns.Pace above.)
	mark = ns.profiling and debugprofilestop()
	local p = ns.Pace()
	-- (Timed apart from the mouse probe below: one window held both, and the
	-- probe's ns.HoverProbe, its own row too, made the pace look costlier than
	-- the probe, 2026-12-08. Profiling only.)
	if mark then
		ns.ProfileAdd("tick: pace", debugprofilestop() - mark, 0, mark)
		mark = debugprofilestop()
	end
	-- (The mouse moved (ns.Pace's read): the hover probe now, and the tick only
	-- when it found something to do, framesPass.MouseProbe.)
	-- (A fight's start or a mouse move found while it slept: kept for this run, idleTick.sleep.)
	local sleep = idleTick.sleep
	local fightStarted, mouseMoved = p.fightStarted or sleep.fightLatch, p.mouseMoved or sleep.mouseLatch
	sleep.fightLatch, sleep.mouseLatch = nil, nil
	local mouseTick = false
	if mouseMoved and not (ns.perfOld and ns.perfOld.hover) then
		mouseTick = framesPass.MouseProbe(p)
		-- (Only when it ran: its row's calls are the moves. Holds ns.HoverProbe's
		-- time, which is its own row as well.)
		if mark then ns.ProfileAdd("tick: mouse probe", debugprofilestop() - mark, 0, mark) end
	end
	-- (Only the frames' fades going on, each able to go on alone, nothing else
	-- (ns.Pace's fadeStep): those fades stepped each TICK, ns.UpdateFadingFrames,
	-- and the rest of the tick at its quiet wait, idleTick.CINE. The whole tick
	-- ran every frame for them: the minimap's quest giver reveal fading in and
	-- out turning in a city, a quarter of the frames, /perf 2026-12-06. Time
	-- given to the steps comes off the frames pass's own (framesPass.elapsed),
	-- so the tick's next run steps only what's left. Anything that needs the
	-- tick at once (a wake, a fight, the mouse onto a frame, a scan, the
	-- second half due, CineMode on or off) takes the whole tick as before.
	-- ns.perfOld.fadeStep: the whole tick, as before.)
	if p.fadeStep and not fightStarted and not mouseTick and idleTick.wake == nil and tickRest.cinematic == nil
		and not (framesPass.scanning or switchedProfile or calmTrace.endedAt or idleTick.SyncAlways())
		and accumulated < idleTick.CINE and GetTime() >= startSnapUntil then
		local dt = accumulated - framesPass.stepped
		if dt >= TICK then
			framesPass.stepped = accumulated
			framesPass.elapsed = framesPass.elapsed - dt
			framesPass.sinceFull = framesPass.sinceFull + dt
			Step(ns.UpdateFadingFrames, dt)
			if ns.profiling then ns.ProfileCount("tick: the frames' fades stepped alone") end
		end
		return
	end
	if not fightStarted and not mouseTick and (accumulated < TICK or accumulated < idleTick.Wait(p)) then
		-- Asleep till it's due (2026-12-03, the rest sleep): quiet, nothing of
		-- its own under way (the second half, a scan, a start, a snooze or
		-- CineMode key's wake, a Calm Timer trace, frames syncing their own
		-- alpha every frame), its OnUpdate goes and a timer brings it back at
		-- its wait (idleTick.Sleep). It woke every frame only to count time:
		-- 60 runs a second for 10 (in CineMode) or 1 (out of it).
		-- (A scan under way, a piece a TICK: asleep between its pieces too. It
		-- kept the tick awake every frame for the scan's ~0.3 s every 5 s, 7% of
		-- frames standing still in CineMode (bench, calibrate-still, 2026-12-04).
		-- ns.perfOld.scanSleep: awake, as before.)
		local scanSleep = framesPass.scanning and not (ns.perfOld and ns.perfOld.scanSleep)
		local due = scanSleep and TICK or p.wait
		if p.quiet and tickRest.cinematic == nil and idleTick.wake == nil and accumulated < due
			and not (idleTick.SyncAlways() or (framesPass.scanning and not scanSleep) or switchedProfile
				or calmTrace.endedAt)
			and GetTime() >= startSnapUntil and not (ns.perfOld and ns.perfOld.tickSleep) then
			idleTick.Sleep(due - accumulated, p.readAt ~= nil)
		end
		return
	end
	elapsed, accumulated = accumulated, 0
	framesPass.stepped = 0 -- (the fades' own steps since the last run: off framesPass.elapsed already)
	idleTick.runs = idleTick.runs + 1 -- (counted for the tests: Tools/offline/tickrestmatrix.lua)
	local wakeEvent = ns.framesWake or ns.framesLook -- (for idleTick.Note: the pass below clears it)
	-- (A wake: the second half's inputs may have changed, idleTick.RestWaits.)
	if wakeEvent then idleTick.rest.dirty = true end

	-- A stop that came mid-glide (see PLAYER_STOPPED_MOVING): once the glide
	-- ends, stop for real if you're not moving any more.
	if ns.stopWhileGliding and not ns.GlidingSpeed() then
		ns.stopWhileGliding = nil
		if IsPlayerMoving and not IsPlayerMoving() then
			ns.playerMoving = false
			ns.autoRunning = false
		end
	end

	-- Some frames (like the damage meter) are created on demand, so keep looking.
	local starting = GetTime() < startSnapUntil
	sinceScan = sinceScan + elapsed
	-- (On but unchanged: no row able to fade a frame and nothing else fading
	-- one, the frames rest, let go once: no scan, no pass. ns.FramesPassWanted,
	-- Frames.lua, wakes them. An error in it: as before. Inert plan 2026-12-03.)
	local framesRest = ns.FramesPassWanted ~= nil
		and Step(ns.FramesPassWanted, ns.ChatCamImmersive and ns.ChatCamImmersive() or false) == false
	if framesRest then framesPass.scanning = false end
	framesPass.rested = framesRest -- (the watched rows' fallback, the second half)
	ns.framesRested = framesRest -- (read only: Why.lua's "isn't fading" line)
	-- (Logging in, all at once, so the frames are found quickly. Then a piece
	-- of the scan a tick, ns.BuildManagedListStep, so no one frame takes it all.)
	if framesPass.scanning and not starting then
		if Step(ns.BuildManagedListStep) then framesPass.scanning = false end
	end
	if sinceScan >= (starting and START_SCAN_INTERVAL or ns.SCAN_INTERVAL) then
		sinceScan = 0
		-- (Every page that fades frames off, as on Blank Slate: nothing it could
		-- find would be faded, so no scan. One more round as the last one goes
		-- off, so what it had is let go.)
		local wanted = not ns.AnyFramePageOn or ns.AnyFramePageOn()
		if (wanted or framesPass.scanWanted ~= false) and not framesRest then
			if starting or not ns.BuildManagedListStep then
				Step(ns.BuildManagedList)
			else
				framesPass.scanning = true
			end
		end
		framesPass.scanWanted = wanted
		if ns.UpdateMinimapButton then Step(ns.UpdateMinimapButton) end
	end

	Step(UpdateDroppedTarget)
	local cinematic = Step(ShouldBeCinematic, GetTime()) or false -- (an error: the normal UI)
	if cinematic and (starting or switchedProfile) then
		switchedProfile = false
		-- Start in cinematic mode: hide the UI at once instead of fading. The
		-- letterbox bars still slide in at their usual pace.
		for _, entry in ipairs(ns.managed) do
			if entry.snapRound ~= snapRound then
				entry.snapRound = snapRound
				Step(ns.SetEntryAlpha, entry, 0)
			end
		end
	end
	if cinematic ~= ns.lastCinematic then
		ns.Log("state", cinematic and "cinematic" or ("normal UI: " .. tostring(ns.cineOffWhy)))
	end
	-- (Off for a lasting reason (switched off, a place or group, no trigger):
	-- logged as it starts, at login too, where no change above says why.)
	local offCode = not cinematic and ns.cineOffCode
	local stickyOff = (offCode == "off" or offCode == "notrigger" or offCode == "profile" or offCode == "snoozed"
		or offCode == "place" or offCode == "group") and offCode or nil
	if stickyOff ~= ns.loggedStickyOff and not starting then
		if stickyOff then ns.Log("state", "CineMode stays off: " .. tostring(ns.cineOffWhy)) end
		ns.loggedStickyOff = stickyOff
	end
	-- Just picked a profile on the Profiles page or in the welcome window: the
	-- frames fade as in CineMode for a moment, its preview group up
	-- (ns.PreviewProfile). Not the letterbox or the other effects.
	if ns.previewRows and GetTime() >= ns.previewUntil then
		ns.previewRows = nil
	end
	-- (A profile's layout change waiting for the UI to fade out: Layouts.lua.)
	if ns.layoutFadeUntil and (GetTime() >= ns.layoutFadeUntil or ns.AllFaded() or InCombatLockdown()) then
		Step(ns.FinishLayoutFade)
	end
	-- The frames pass: with every frame settled at its alpha last time, and
	-- nothing new since (CineMode, a fight, the mouse, a key down), every
	-- other tick only, the skipped tick's time added to the next (a profile
	-- showed it the tick's biggest part).
	-- (The welcome window's Fading UI demo: the frames as in CineMode, ShowMe.lua;
	-- "show": as out of it, the UI CineMode had hidden back a moment.)
	local fadeOn = (cinematic and ns.fadeDemo ~= "show") or ns.previewRows ~= nil or ns.layoutFadeUntil ~= nil
		or ns.fadeDemo == true
	local fight = idleTick.Fight()
	-- (Out of CineMode the mouse only matters over a unit frame with parts
	-- hidden, Unit Frames page: they come up under it. Where it matters, ns.Pace's
	-- last read, every MOUSE_EVERY seconds (read here only when it had none:
	-- CineMode just starting); otherwise not read at all. ns.perfOld.hover: read
	-- every tick, as before.)
	local hoverOld = ns.perfOld and ns.perfOld.hover
	local x, y = 0, 0
	if fadeOn or (ns.AnyUnitPartHidden and ns.AnyUnitPartHidden()) then
		x, y = p.x, p.y
		if hoverOld or x == nil then x, y = ns.CursorPosition() end
	end
	-- Out of CineMode (the Subtle profile's normal UI) with every frame
	-- settled, nearly every frame is just up as usual: the pass then runs
	-- only every IDLE_PASS seconds (for slow changes: an unused swing bar,
	-- the quest tracker), or at once when something above changes.
	local pass = framesPass
	local immersive = ns.ChatCamImmersive and ns.ChatCamImmersive() or false
	-- The mouse moved, in CineMode: that alone brings on the whole pass only
	-- when it's now on or off a faded frame, ns.HoverProbe (Frames.lua), asked
	-- every 0.06 seconds at most (the pass's old pace for a moving mouse).
	-- Otherwise it counts as where it was. (An error in it: the pass, as before.)
	-- (Now asked as ns.Pace reads the move, framesPass.MouseProbe, before the
	-- tick: here only as before, ns.perfOld.hover, or when that read found no
	-- pass to compare with yet.)
	if fadeOn and pass.fadeOn and pass.x and (x ~= pass.x or y ~= pass.y) and ns.HoverProbe
		and (hoverOld or pass.probedAt ~= p.readAt) then
		local now = GetTime()
		if now - (pass.probedAt or 0) < 0.06 then
			x, y = pass.x, pass.y -- (asked again next tick)
		else
			pass.probedAt = now
			if Step(ns.HoverProbe) == false then
				pass.x, pass.y = x, y
			end
		end
	end
	-- (Not a modifier key held: nothing in the pass reads one, and a frame key
	-- (Keybinds page) wakes it itself, ns.RefreshFrameForce. Held, it ran the
	-- whole pass every other tick, 60 a minute in a fight, run q770a 2026-12-02.)
	local same = ns.framesSettled and fadeOn == pass.fadeOn and fight == pass.fight and immersive == pass.immersive
		and x == pass.x and y == pass.y and not (ns.IsChatActive and ns.IsChatActive())
	-- In CineMode too, out of fights: every CINE_IDLE_PASS seconds, or at once
	-- when something the pass goes by changes (ns.framesWake: Frames.lua's
	-- events, the reveals and peeks).
	-- (In a fight, an eighth of a second, pass.fightWait: it ran every other
	-- tick whatever happened, 14 passes a second, 2026-11-11. A frame still
	-- fading, the mouse on or off a frame, your target, a cast or the fight
	-- itself changing still bring it at once; health, power, auras and
	-- cooldowns wait for it, Frames.lua's wake.soft.)
	-- (CINE_SLOW_PASS while the "in case" checks may slow, ns.SlowChecks: its
	-- events still bring the pass at once.)
	-- (In a fight once its fade in is done, every frame at its alpha: half a
	-- second, pass.fightSettledWait. What's up for the fight stays up and
	-- what's hidden stays hidden; what can change it (your target, a cast, the
	-- mouse on or off a frame, a peek, a frame still fading) still brings the
	-- pass at once. The timer is for what has no event: your target's range,
	-- its plate going off screen. It ran 8 times a second, about a fifth of
	-- our time in a fight, 2026-11-21.)
	-- (And with only fades left, each going on alone between passes
	-- (ns.framesFadeOnly): the steps carry them, so the whole pass waits
	-- fightSettledWait too, not fightWait: ~2 fewer 2 ms passes a second in
	-- fights. Asked 2026-12-03; ns.perfOld.fightWait: as before.)
	-- (The safety timer: framesPass.SAFE / OFF_SAFE, what it was there for
	-- waking the pass itself, above framesPass.SAFE; ns.perfOld.passTimer, as
	-- before. A known end time due, or the watch's look due: here.)
	local passOld = ns.perfOld and ns.perfOld.passTimer
	if not passOld then
		local now = GetTime()
		if pass.wakeAt and now >= pass.wakeAt then
			pass.wakeAt = nil
			ns.framesWake = ns.framesWake or pass.wakeWhy or "end: other"
		end
		-- (While the frames rest too since 2026-12-07: it is the second half's
		-- look at the rule words with no event too (the effects' rows), which
		-- ran every 0.1 s walking and every second standing still for it.
		-- ns.perfOld.restEvent: not while they rest, as before.)
		local watchOld = ns.perfOld and ns.perfOld.restEvent
		if not fight and (not framesRest or not watchOld) and now >= pass.watchAt and ns.FramesWatch then
			pass.watchAt = now + pass.WATCH
			Step(ns.FramesWatch, fadeOn, framesRest)
			if not framesRest then Step(ns.CheckRowWatchers, true) end -- (the facts just worked out: ns.WatchRow)
		end
	end
	-- (In a fight too since 2026-12-28, once every frame's settled: the watch
	-- at the pass's old pace there, fightSettledWait, with a look of its own
	-- (Frames.lua's tickTables.FightLook), and the pass only when it found
	-- something, or SAFE seconds on. The second half keeps the pace the passes
	-- gave it: marked each look. Not while a frame needs the pass itself
	-- (ns.framesFightShort: then no look either for SAFE seconds, shortTill), nor after a rare event that waits for the timer
	-- (ns.framesSoftDue): the timer as it was. ns.perfOld.fightWatch: as before.)
	local fightLong = fight and fadeOn and not immersive and not framesRest and not passOld and ns.framesSettled
		and fight == pass.fight and ns.FramesWatch and not (ns.perfOld and ns.perfOld.fightWatch) or false
	if fightLong then
		if GetTime() >= pass.watchAt and GetTime() >= pass.shortTill then
			pass.watchAt = GetTime() + pass.fightSettledWait
			ns.framesFightShort = true -- (the look says otherwise as it ends: one that errors leaves the old timer)
			Step(ns.FramesWatch, fadeOn, false, true)
			if ns.framesFightShort then pass.shortTill = GetTime() + pass.SAFE end
			Step(ns.CheckRowWatchers, true)
			idleTick.rest.dirty = true
		end
		fightLong = pass.fightSeen and not ns.framesFightShort and not ns.framesSoftDue
	end
	local wait = not immersive and (not fadeOn and (passOld and IDLE_PASS or pass.OFF_SAFE) or (fight and ((ns.framesSettled
		or (ns.framesFadeOnly and not (ns.perfOld and ns.perfOld.fightWait))) and fight == pass.fight
		and (fightLong and pass.SAFE or pass.fightSettledWait) or pass.fightWait)
		or (passOld and (ns.SlowChecks() and CINE_SLOW_PASS or CINE_IDLE_PASS) or pass.SAFE))) or nil
	-- (Out of CineMode nothing it goes by needs the pass at once: kept to its
	-- IDLE_PASS whatever comes, as before. Now a wake there brings it once that
	-- long has gone by since the last (OFF_WOKEN, the old IDLE_PASS), not at once.)
	pass.EventLook(same, fadeOn, fight, immersive, framesRest, pass.elapsed + elapsed)
	local woken = (fadeOn or (not passOld and pass.elapsed + elapsed >= pass.OFF_WOKEN)) and ns.framesWake
	local idle = same and wait and not woken and pass.elapsed + elapsed < wait
	-- (Only frames still fading, every one able to go on alone, and nothing
	-- else changed: just those, ns.UpdateFadingFrames, till the whole pass is
	-- due by its timer. Not immersive, where wait is nil: the whole pass as ever.)
	local fadeOnly = ns.framesFadeOnly and not ns.framesSettled and wait and not woken and fadeOn == pass.fadeOn
		and fight == pass.fight and immersive == pass.immersive and x == pass.x and y == pass.y
		and not (ns.IsChatActive and ns.IsChatActive())
		and pass.sinceFull + pass.elapsed + elapsed < wait
	-- (Resting, above: nothing to fade. Waking, the pass runs at once, its
	-- state from before the rest not the same as now.)
	if framesRest then
		pass.elapsed, pass.sinceFull, pass.looked, pass.fadeOn = 0, 0, 0, nil
		ns.framesWake, pass.wakeAt = nil, nil
	elseif fadeOnly then
		pass.sinceFull = pass.sinceFull + pass.elapsed + elapsed
		Step(ns.UpdateFadingFrames, pass.elapsed + elapsed)
		pass.elapsed = 0
	-- (The skipped tick only at the full pace: after an idle wait, the wait was it.)
	elseif (pass.skip and same and not woken and elapsed < idleTick.CINE) or idle then
		pass.skip = false
		pass.elapsed = pass.elapsed + elapsed
	else
		-- (/cine debug framepass: why this pass ran, Slash.lua. Counted in a CPU
		-- recording too, "frames pass ran: ...": why it runs ~6 a second in
		-- fights, for a fast path, /perf 2026-11-30.)
		local times = ns.framePassTimes
		if times or ns.profiling then
			local why
			if not ns.framesSettled then why = "a frame still fading"
			elseif fadeOn ~= pass.fadeOn or fight ~= pass.fight or immersive ~= pass.immersive then why = "CineMode, fight or immersive changed"
			elseif x ~= pass.x or y ~= pass.y then why = "mouse moved"
			elseif ns.IsChatActive and ns.IsChatActive() then why = "typing in chat"
			elseif woken then why = "woken: " .. (type(woken) == "string" and woken or "other")
			elseif not wait then why = "fight or immersive (every other tick)"
			else why = "its timer" end
			if times then
				times.why[why] = (times.why[why] or 0) + 1
				times.lastWhy = why -- (for the slowest pass's line)
			end
			if ns.profiling then ns.ProfileCount("frames pass ran: " .. why) end
			-- (Profiling: the pass knows it came by its timer, to count whether it
			-- changed anything then, Frames.lua's timerProbe.)
			ns.framesPassWhy = ns.profiling and why or nil
			-- (A frame still fading, and this a whole pass, not the in-between
			-- steps (ns.UpdateFadingFrames): why. The last pass's reason (Frames.lua's
			-- ns.framesNotCheap), or, the steps allowed, what stopped them here.)
			if ns.profiling and not ns.framesSettled then
				local stop = ns.framesNotCheap
				if not stop then
					stop = not ns.framesFadeOnly and "nothing left fading"
						or not wait and "immersive or out of CineMode (no wait)"
						or woken and "woken: " .. (type(woken) == "string" and woken or "other")
						or (fadeOn ~= pass.fadeOn or fight ~= pass.fight or immersive ~= pass.immersive)
							and "CineMode, fight or immersive changed"
						or (x ~= pass.x or y ~= pass.y) and "mouse moved"
						or ns.IsChatActive and ns.IsChatActive() and "typing in chat"
						or "the whole pass due by its timer"
					stop = "tick: " .. stop
				end
				ns.ProfileCount("frames pass not cheap: " .. stop)
			end
		end
		-- (In a fight: the watch's look first, so what its next one compares with
		-- is what this pass draws. fightSeen: it did. Not while a frame still fades:
		-- those passes come one after the other, and the old timer, half a second,
		-- brings the one that looks once they're done: B296.)
		pass.fightSeen = ns.framesSettled and fight and fadeOn and not immersive and not passOld and ns.FramesWatch
			and GetTime() >= pass.shortTill and not (ns.perfOld and ns.perfOld.fightWatch) or false
		if pass.fightSeen and pass.watchAt ~= GetTime() + pass.fightSettledWait then
			ns.framesFightShort = true
			Step(ns.FramesWatch, fadeOn, false, true)
			pass.watchAt = GetTime() + pass.fightSettledWait
			if ns.framesFightShort then pass.shortTill = GetTime() + pass.SAFE end
		end
		-- (Out of one the same for the next event's look, framesPass.EventLook: while such events
		-- come, one in the last SAFE seconds. The first after a lull has the pass, as before.)
		pass.calmSeen = GetTime() - pass.lookEventAt < pass.SAFE and ns.framesSettled and not fight and fadeOn and not immersive and not ns.previewRows
			and not ns.layoutFadeUntil and ns.CalmLook and not (ns.perfOld and ns.perfOld.calmLook)
			and (pass.calmAt == GetTime() or Step(ns.CalmLook) ~= nil) or false
		ns.framesWake, ns.framesSoftDue = nil, nil
		pass.wakeAt = nil -- (the pass asks again for what it still waits on: ns.WakeFramesAt)
		pass.skip = true
		pass.fadeOn, pass.fight, pass.immersive, pass.x, pass.y = fadeOn, fight, immersive, x, y
		Step(ns.UpdateFrames, fadeOn, idleTick.Step(elapsed + pass.elapsed - pass.looked, frameElapsed))
		Step(ns.CheckRowWatchers, true) -- (the facts just worked out: ns.WatchRow)
		pass.elapsed, pass.sinceFull, pass.looked = 0, 0, 0
		idleTick.rest.dirty = true -- (the ready icons and combat rows go by the pass: the second half next)
	end
	idleTick.Note(GetTime(), cinematic, fight, wakeEvent)
	-- (The rest next frame, see tickRest. Its fades a step at most, idleTick.Step.)
	tickRest.cinematic, tickRest.elapsed = cinematic, idleTick.Step(elapsed, frameElapsed)
end
OnUpdate = ns.Profiled("Update tick", OnUpdate)
do -- (timed for /cine debug loops)
	local tick = OnUpdate
	OnUpdate = function(self, elapsed)
		if not ns.loopAudit then return tick(self, elapsed) end
		local started = debugprofilestop()
		tick(self, elapsed)
		ns.LoopAuditAdd("Core.lua main tick", debugprofilestop() - started)
	end
	-- (Timed as "Update tick" inside: the file's ns.TimedFile leaves it as it is.)
	if ns.timedWrappers then ns.timedWrappers[OnUpdate] = true end
end
ns.ProfileName(UpdateDroppedTarget, "UpdateDroppedTarget")
ns.ProfileName(ShouldBeCinematic, "ShouldBeCinematic")

-- The safety net: put everything the addon changes back as it was, each part
-- on its own so one that fails doesn't stop the rest. Used when an error keeps
-- repeating and by /cine panic.
local function Try(fn, ...)
	if fn then
		local ok, err = pcall(fn, ...)
		if not ok then
			ns.Log("safety", "a restore step failed: " .. tostring(err))
		end
	end
end

local function RestoreEverything()
	-- The camera: stop any turn or zoom in progress.
	Try(ns.StopOrbitNow)
	Try(ns.StopIdleZoomNow)
	Try(ns.CancelDeathZoom)
	for _, name in ipairs({ "MoveViewLeftStop", "MoveViewRightStop", "MoveViewUpStop", "MoveViewDownStop",
		"MoveViewInStop", "MoveViewOutStop" }) do
		Try(_G[name])
	end
	-- Sound, names and nameplates.
	Try(ns.UpdateCVars, false)
	Try(ns.StopMusicNow)
	Try(ns.StopCombatMusicNow)
	Try(ns.ShowPlatesNow)
	Try(ns.plates and ns.plates.Release)
	-- (The Style pages' holds of the game's nameplate tick settings: not sets, so the loop below misses them.)
	if ns.ReleaseStyleHolds then Try(ns.ReleaseStyleHolds, "stopped") end
	if ns.FLIGHT_CVARS then -- (none with Cameras left out, Modules.lua)
		Try(ns.ApplyCVarSet, ns.FLIGHT_CVARS, false)
		Try(ns.ApplyCVarSet, ns.RECENTER_CVARS, false)
	end
	-- (And every other set still holding game settings: the death camera's,
	-- the fly-by's, the turn and script follows... Only those two were let go,
	-- so a stop mid fly-by or while dead left camera follow at 0 for the
	-- session; the rest skipped them as held. A secure one waits for the
	-- fight's end, as ApplyCVarSet does. Audit 2026-11-22.)
	for _, set in ipairs(ns.cvarSets) do
		if set.active then Try(ns.ApplyCVarSet, set, false) end
	end
	-- The UI: every faded frame back, the bars and tint off (hidden outright
	-- if their own update is what's failing).
	for _, entry in ipairs(ns.managed or {}) do
		Try(ns.SetEntryAlpha, entry, 1)
	end
	if not pcall(ns.UpdateLetterbox, false, 1e6) and ns.letterbox then
		ns.letterbox:Hide()
	end
	if ns.LetterboxWorldBack then Try(ns.LetterboxWorldBack) end -- (the world on the whole screen)
	if not pcall(ns.UpdateTint, false, 1e6) and _G.CinematicTint then
		ns.HideTintWash()
	end
	if _G.CinematicFocus then
		_G.CinematicFocus:Hide()
	end
	-- (The weather's frost, rain and lightning too: they drew on, and its
	-- loop held the density again. Shown again on /cine resume. Audit 2026-11-25, C16.)
	if _G.CinematicWeatherFX then
		_G.CinematicWeatherFX:Hide()
	end
	-- (Every other overlay: the Visions, the death screen, cards, the camera
	-- wheel... each put away and reset by its own clean-up. They stayed as they
	-- were, frozen if the error was theirs. Audit 2026-11-25.)
	Try(ns.RunSafetyClears)
	Try(GameTooltip.SetAlpha, GameTooltip, 1)
	if not UIParent:IsShown() then
		Try(ns.BringBackUI) -- hidden with the Hide the UI key (in a fight: once it ends)
	end
	-- Anything still held (a game setting the parts above didn't cover).
	Try(RestoreSavedCVars)
	ns.lastCinematic = false
end

-- Stopped for the session (ns.Suspend), until /cine resume.
local started, suspended = false, false
local combatRetry = CreateFrame("Frame")
combatRetry:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")
	if suspended then
		RestoreEverything() -- nameplate settings can only change out of combat
	end
end)

function ns.IsSuspended()
	return suspended
end

-- The tick asleep (2026-12-03, the rest sleep; its OnUpdate's early return
-- puts it here). Its look every sleep.every seconds (MOUSE_EVERY while the
-- mouse can bring a frame up, CINE otherwise: the pace's own reads, as when
-- it asked every frame) is ns.Pace, which wakes it on anything to do: busy,
-- a fight starting, the mouse moving where it matters. Its wait over: woken.
-- Woken sooner by what needs the tick at once (ns.WakeTick: the frames'
-- wakes, a demo, a fight, a game setting...). One function, made once: no
-- garbage a look. (ns.perfOld.tickSleep: awake every frame, as before.)
do
	local sleep = idleTick.sleep
	local function Look()
		sleep.pending = false
		if not sleep.on then return end
		local now = GetTime()
		if now >= sleep.dueAt then return idleTick.Resume("its wait") end
		ns.Pace() -- (wakes it itself)
		if not sleep.on or sleep.pending then return end
		sleep.pending = true
		C_Timer.After(math.min(sleep.dueAt - now, sleep.every), Look)
	end
	function idleTick.Sleep(remaining, watching)
		if suspended or not started then return end
		local now = GetTime()
		sleep.on, sleep.at, sleep.dueAt = true, now, now + remaining
		-- (Out of CineMode with nothing mouse-watched: no look till its wait's
		-- over (OFF, a second). What the look found there comes by events
		-- (watch, below) or ns.WakeTickLook: chat typing, a tooltip with the
		-- Tooltips page on, Chat Cam, Show me's demos. It looked 10 times a
		-- second at rest for them, run qa976 2026-12-03. ns.perfOld.offLook:
		-- CINE, as before.)
		sleep.every = watching and idleTick.MOUSE_EVERY
			or ((ns.lastCinematic or (ns.perfOld and ns.perfOld.offLook)) and idleTick.CINE or idleTick.OFF)
		ticker:SetScript("OnUpdate", nil)
		if not sleep.pending then
			sleep.pending = true
			C_Timer.After(math.min(remaining, sleep.every), Look)
		end
	end
	-- why: a fixed name, counted in a CPU recording (ns.NoteLoopWake).
	function idleTick.Resume(why)
		if not sleep.on then return end
		sleep.on = false
		accumulated = accumulated + (GetTime() - sleep.at)
		if started and not suspended then ticker:SetScript("OnUpdate", OnUpdate) end
		ns.NoteLoopWake("Update tick", why)
	end
	function ns.WakeTick(why)
		if sleep.on then idleTick.Resume(why) end
	end
	-- What only the sleep's look (ns.Pace) found and has no event: woken here
	-- only while that look waits longer than CINE (out of CineMode, above);
	-- otherwise the look finds it as ever. One compare when awake.
	function ns.WakeTickLook(why)
		if sleep.on and sleep.every > idleTick.CINE then idleTick.Resume(why) end
	end
	-- (A tooltip shown or given a unit: the pace's tooltip hold, only while
	-- the Tooltips page handles them, idleTick.TooltipHolds.)
	function idleTick.TooltipWake()
		if sleep.on and sleep.every > idleTick.CINE and ns.TooltipsHandled and ns.TooltipsHandled() then
			idleTick.Resume("tooltip")
		end
	end
	-- (Chat typing, ns.IsChatActive: no event, so the game's own call that
	-- starts it. Forever: ChatFrameUtil.ActivateChat, its ChatEdit_ActivateChat
	-- an old name for the same function, called by addons; both hooked, each
	-- caller's way in. Older clients: ChatEdit_ActivateChat alone.)
	function idleTick.HookChatTyping()
		local function Typing() ns.WakeTickLook("chat typing") end
		local util = _G.ChatFrameUtil
		if type(util) == "table" and type(util.ActivateChat) == "function" then
			hooksecurefunc(util, "ActivateChat", Typing)
		end
		if type(_G.ChatEdit_ActivateChat) == "function" then hooksecurefunc("ChatEdit_ActivateChat", Typing) end
	end
	-- (Asleep or not, for the perf bench and the offline tests.)
	function ns.TickAsleep() return sleep.on end
	-- What has an event among what the tick and its second half go by:
	-- woken at once (a fight, your flags, death, a modifier key, moving, a
	-- flight's start or end, plates, the settings), and the second half told
	-- its inputs changed (idleTick.RestWaits). Rare events, no garbage. What
	-- has none is the sleep's look's (ns.Pace) or its wait's.
	local watch = CreateFrame("Frame")
	local WAKE = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
		"MODIFIER_STATE_CHANGED", "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "PLAYER_CONTROL_LOST",
		"PLAYER_CONTROL_GAINED", "TAXIMAP_CLOSED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "CVAR_UPDATE",
		"PLAYER_FLAGS_CHANGED", "WEATHER_CHANGED" }
	for _, event in ipairs(WAKE) do pcall(watch.RegisterEvent, watch, event) end
	pcall(watch.RegisterUnitEvent, watch, "UNIT_FLAGS", "player")
	watch:SetScript("OnEvent", function(_, event, name)
		-- (A camera's own write: nothing the tick goes by. ns.IsOwnCameraWrite.)
		if event == "CVAR_UPDATE" and ns.IsOwnCameraWrite(name) then return end
		-- (A plate coming or going: only one the plates' pass would take, its
		-- own wake's answer (ns.plates.WakeFor: your target's, focus's or the
		-- mouse's, one a fade holds, a duelist's, the elite words'), the pass
		-- being all the tick takes from plates. Every one woke it and marked its
		-- second half changed: turning in a city ~10 times a second, ~0.35 ms
		-- each, /perf 2026-12-06. ns.perfOld.plateTickWake: every one, as before.)
		if (event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED") and ns.plates and ns.plates.WakeFor
			and not (ns.perfOld and ns.perfOld.plateTickWake) and not ns.plates.WakeFor(event, name) then
			if ns.profiling then ns.ProfileCount("tick wake: plate not taken") end
			return
		end
		-- (A plate the plates pass takes: its own wake (seen.at cleared, RestWhy's
		-- "plates woken"), not the whole half's change and its follow, 2026-12-07.)
		if event ~= "NAME_PLATE_UNIT_ADDED" and event ~= "NAME_PLATE_UNIT_REMOVED" then
			idleTick.rest.dirty = true
		end
		-- (A fight's end: the Calm Timer's end is the next change with no
		-- event (rows by combat or calm, the music back, the plates' and
		-- names' fight kinds let go): the second half then, a moment after.)
		if event == "PLAYER_REGEN_ENABLED" and ns.db then
			ns.RestAt(GetTime() + (ns.db.calmTime or 0) + 0.1, "calm timer end")
		end
		if sleep.on then idleTick.Resume(event) end
	end)
	-- (The Calm Timer cut short (Exit Calm Timer when healthy, a key): its rows at once.)
	ns.OnCalmEnd(function()
		ns.RestDirty("calm timer cut")
		ns.RestAt(nil, "calm timer end")
	end)
	ns.Listen("SETTINGS_CHANGED", function()
		idleTick.rest.dirty = true
		if sleep.on then idleTick.Resume("settings") end
	end)
end

function ns.Suspend(reason)
	if suspended then
		return
	end
	suspended = true
	tickRest.cinematic = nil
	ticker:SetScript("OnUpdate", nil)
	ns.orbitFrame:SetScript("OnUpdate", nil)
	if ns.SetDirectorRunning then ns.SetDirectorRunning(false) end
	RestoreEverything()
	if InCombatLockdown() then
		combatRetry:RegisterEvent("PLAYER_REGEN_ENABLED")
	end
	-- (A dev test pausing on purpose, ns.suspendQuiet: logged as a test
	-- line, no red chat line or dev error window. NameScaleTest.lua.)
	if ns.suspendQuiet then
		ns.Log("test", "paused: " .. reason)
		return
	end
	ns.Log("safety", "stopped: " .. reason)
	ns.Print(L["|cffff4040stopped for this session|r (%s) and put your UI and settings back. " ..
		"/cine log has the details for a bug report; /cine resume starts it again."]:format(reason))
end

function ns.Resume()
	if not suspended then
		return false
	end
	suspended = false
	ns.ResetErrorWindows()
	if ns.ReviveLoops then ns.ReviveLoops() end -- (the loops their breakers turned off: Audit 2026-11-25)
	lastBusy = GetTime()
	ns.letterboxDirty = true
	if ns.RefreshTint then ns.RefreshTint() end
	if _G.CinematicFocus then _G.CinematicFocus:Show() end
	if _G.CinematicWeatherFX then _G.CinematicWeatherFX:Show() end -- (Audit 2026-11-25, C16)
	if ns.ApplyHealVisionFrames then ns.ApplyHealVisionFrames() end
	-- (Shoulder Cam, off while stopped (ShoulderCam.lua): on again. Camera
	-- scripts need nothing: their trigger starts them, as before.)
	if ns.ApplyShoulderCam then ns.Guard(ns.ApplyShoulderCam) end
	-- (The game settings a safety stop let go (RestoreEverything, every set
	-- held) and that are written only as a setting changes: written again
	-- now, or combat text, Text on You and the plate style stayed the game's
	-- till a reload. Release review 2026-11-22.) And the Nameplate Style tabs' game settings (Plate size,
	-- the aura, cast, aggro, info, stacking ticks: ns.ApplyStyleHolds), worked out only on a settings change,
	-- login, a fight's end or a loading screen: they stayed yours till one of those. Checkup 2026-12-11, fix
	-- card Tools/audits/2026-12-11-plate-holds-resume.md.
	for _, name in ipairs({ "RefreshCombatTextStyle", "RefreshSelfTextStyle", "RefreshPlateHealthStyle", "ApplyStyleHolds" }) do
		if ns[name] then ns.Guard(ns[name]) end
	end
	if started then
		ticker:SetScript("OnUpdate", OnUpdate)
		-- (Cameras left out, Modules.lua: no orbit to run, and nothing of theirs to put it to sleep.)
		if ns.ModuleLoaded("cameras") then ns.orbitFrame:SetScript("OnUpdate", OnOrbitUpdate) end
		if ns.SetDirectorRunning then ns.SetDirectorRunning(true) end
	end
	ns.Log(ns.suspendQuiet and "test" or "safety", "resumed")
	return true
end

-- Global entry points for Bindings.xml
function ns.SetEnabled(enabled)
	ns.db.enabled = enabled
	idleTick.wake = true
	ns.WakeTick("cine key")
	lastBusy = GetTime()
	quickStart = enabled
	if enabled then
		snoozeUntil = 0 -- (the Toggle CineMode key's pause: turned on means on)
		-- Starting at once covers turning it on too: straight in, as at login.
		startSnapUntil = GetTime() + START_SNAP_WINDOW
		snapRound = snapRound + 1
	end
	-- (The Unit Frames grid's parts hide CineMode or not, but not switched off.)
	if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
end

-- Switching profiles starts afresh: CineMode comes in now rather than after
-- the fade delay (or as soon as the settings close), hiding the UI at once,
-- and a Calm Timer running from the last fight is dropped (not mid-fight).
-- oneSetting: one setting switched (the welcome window's switches, a Show me
-- tile), not a profile: no snap. The snap sets every frame to 0 at once, the
-- ones that stay shown too (the minimap faded out and back, 2026-12-08).
function ns.RestartTimers(oneSetting)
	lastBusy = GetTime()
	quickStart = true
	if not oneSetting then
		switchedProfile = true
		snapRound = snapRound + 1
	end
	if not (InCombatLockdown() or Flag(UnitAffectingCombat("player"))) then
		lastFightAt = -math.huge
	end
end

-- A supported addon made a frame after the login window (Questie's tracker
-- comes seconds after the loading screen): scanned for at once and, in
-- CineMode, hidden at once as at login, rather than showing until the next
-- scan finds it and fades it. Frames already snapped stay as they are.
function ns.SnapLateFrames()
	startSnapUntil = math.max(startSnapUntil, GetTime() + 1)
	sinceScan = START_SCAN_INTERVAL
end

-- Off is all or nothing: our hooks can't be taken out once in, so off is the
-- game's own AddOns list (for every character, as the dev copy found by name
-- didn't stick) and a reload, with nothing of ours loaded after. Back on is
-- ticking it in that list. Asked first; onCancel puts a switch back.
-- (An off saved before this, db.enabled false, still works as it did, and
-- turning on clears it.)
function ns.TurnOffCompletely(onCancel)
	local text = L["Turn Cinematic off completely?\n\nThe game reloads and Cinematic doesn't load at all, " ..
		"so you can tell whether a problem is ours. Your settings are kept.\n\nTo bring it back, " ..
		"tick Cinematic in the AddOns list (Game Menu or character select)."]
	-- (The game's floating text drawn blank now, Hide all floating text: it
	-- keeps that font till you log out, our numbers gone with us meanwhile.)
	local live = ns.db and ns.db.worldTextLive
	if live == nil then live = ns.blankWorldFont ~= nil end
	if live then
		text = text .. "\n\n|cffff8040" .. L["The game's floating text stays hidden until you log out and back in."] .. "|r"
	end
	StaticPopupDialogs.CINEMATIC_TURN_OFF = {
		text = text,
		button1 = L["Turn off and reload"],
		button2 = CANCEL,
		OnAccept = function()
			local DisableAddOn = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn -- dont-ok: lua-local-before-defined (the game's)
			local SaveAddOns = (C_AddOns and C_AddOns.SaveAddOns) or SaveAddOns -- dont-ok: lua-local-before-defined (the game's)
			DisableAddOn(ADDON_NAME)
			SaveAddOns()
			ns.Reload()
		end,
		OnCancel = function() if onCancel then onCancel() end end,
		cineReload = 1, -- (Forever: a secure Reload over it, QoL/Reload.lua)
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
	}
	ns.ShowPopup("CINEMATIC_TURN_OFF")
end

function Cinematic_Toggle()
	-- No profile picked yet: nothing to turn on; ask for one.
	if not ns.ProfileChosen() then
		ns.ShowWelcome()
		return
	end
	if ns.db.enabled then
		ns.TurnOffCompletely()
		return
	end
	ns.SetEnabled(true)
	ns.Print(L["enabled"])
	if ns.IsSuspended() then
		ns.Print(L["(still stopped after an error: /cine resume starts it again)"])
	end
end

-- The Toggle CineMode key: CineMode alone, the rest of Cinematic (cameras,
-- styling) carrying on. Off is a snooze with no end (the minimap button's
-- tooltip says Paused), till the key again or a reload; on comes in at once,
-- as turning Cinematic on does. With Start in CineMode off nothing brings it
-- on by itself, so the key does (ns.cineKeyOn, till the key again or a reload);
-- off then just drops that, leaving the camera triggers free to start it.
-- On as the key sees it: not paused, and Start in CineMode, a camera trigger
-- or the key itself bringing it in. (The minimap menu's tick.)
function ns.IsCineModeOn()
	if not (ns.db and ns.db.enabled) or ns.GetSnoozeLeft() then return false end
	return (ns.db.fadeUI or ns.TriggerStartsCine() or ns.cineKeyOn) and true or false
end

-- On, but out of it for now as Exit CineMode's In combat has it: in a fight,
-- or its Calm Timer after. (The minimap menu's tick shows it off then.)
function ns.CineOutForFight()
	if ns.lastCinematic or ns.cineOffCode ~= "busy" or ns.StaysInCombat() or not ns.IsCineModeOn() then
		return false
	end
	return (InCombatLockdown() or Flag(UnitAffectingCombat("player")) or (ns.InCalm and ns.InCalm())) and true
		or false
end

function Cinematic_ToggleCineMode()
	if not ns.ProfileChosen() then
		ns.ShowWelcome()
		return
	end
	if not ns.db.enabled then
		ns.Print(L["Cinematic is off (/cine on turns it on)"])
		return
	end
	local triggered = ns.db.fadeUI or ns.TriggerStartsCine()
	if not ns.IsCineModeOn() then
		ns.Unsnooze()
		ns.cineKeyOn = not ns.db.fadeUI or nil
		quickStart = true
		startSnapUntil = GetTime() + START_SNAP_WINDOW
		snapRound = snapRound + 1
		ns.Print(L["CineMode on"])
	else
		ns.cineKeyOn = nil
		if triggered then ns.Snooze(math.huge) end
		ns.Print(L["CineMode off"])
	end
	if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
end

function Cinematic_FlyBy()
	local _, message = ns.ToggleFlyBy()
	if message then
		ns.Print(L["fly-by: %s"]:format(message))
	end
end

-- Key bindings for the standing-still cameras: each starts its camera now, as
-- if its event had happened, and pressing it again stops it. Moving or jumping
-- ends it, like an emote. "death" runs the death camera test (/cine deathtest).
-- quiet: no messages in chat (the camera wheel). via: what started it, for
-- the camera mode log (a key binding if not given).
local CAM_NAMES = { idle = "AFK camera", cozy = "cozy camera", vista = "vista camera", fish = "fish camera",
	tele = "tele camera", walk = "RP walk camera", run = "auto-run camera" }
function Cinematic_StartCam(camera, quiet, via)
	if not ns.db then
		return
	end
	if not ns.ModuleLoaded("cameras") then -- (Cameras left out, Modules.lua)
		if not quiet then ns.Print(ns.ModuleLeftOutLine("cameras")) end
		return
	end
	local Print = quiet and function() end or ns.Print
	local now = GetTime()
	if camera == "death" then
		if now < (ns.deathTestUntil or 0) then
			ns.deathTestUntil = 0
			ns.StandUpFromDeathTest()
			Print(L["death camera test stopped"])
		elseif not ns.db.enabled then
			Print(L["Cinematic is off: turn it on first"])
		elseif ns.Setting("cameraModes") == false then -- (Audit 2026-11-25: as every camera of ours)
			Print(L["Enable Cameras is off"])
		elseif not ns.db.deathOrbit then
			Print(L["the death camera is off: turn it on for Death on the Scenes page"])
		elseif ns.playerMoving then
			-- (Moving ends the test, like the other cameras.)
			Print(L["stand still to start the %s"]:format(L["death camera"]))
		else
			ns.deathTestUntil, ns.deathTestLoud = now + 30, false
			ns.LieDownForDeathTest() -- (you lie down as if dead)
			Print(L["death camera test for 30 seconds: stand still and it starts after %.1f sec. " ..
				"Press the key again to stop it."]:format(ns.db.deathOrbitDelay))
		end
		return
	end
	if not ns.db.enabled then
		Print(L["Cinematic is off: turn it on first"])
		return
	end
	-- Its script's You walk rule unticked (its Stop rules tab), or a moving
	-- camera (RP walk, auto-run): the key plays the script instead, walking or
	-- not, its stop rules deciding when it ends.
	local scriptId = camera == "idle" and "afk" or camera
	-- (As the Scripts page has it; that page off, ours as shipped. Audit 2026-11-25:
	-- it played your edited copy with the page off.)
	local script = ns.CameraScriptToPlay and ns.CameraScriptToPlay(scriptId)
	local moving = camera == "walk" or camera == "run"
	-- (Enable Cameras off: nothing starts, but what's on stops. Audit 2026-11-25:
	-- a script still played.)
	local camerasOff = ns.Setting("cameraModes") == false
	if script and (moving or script.rules.walkOn == false) then
		local playing = ns.PlayingCameraScript()
		if playing and playing.id == scriptId then
			ns.StopCameraScript()
			Print(L["%s stopped"]:format(L[CAM_NAMES[camera]]))
			return
		end
		if camerasOff then
			Print(L["Enable Cameras is off"])
			return
		end
		if camera == "tele" then
			ns.PretendDepartCast(10) -- (the usual Hearthstone cast: its Until the cast ends needs one)
		end
		local ok, why = ns.PlayCameraScript(script)
		if ok then
			Print(L["%s on: press the key again to stop it"]:format(L[CAM_NAMES[camera]]))
		else
			Print(why)
		end
		return
	end
	if ns.playerMoving or ns.OnTaxi() then
		Print(L["stand still to start the %s"]:format(L[CAM_NAMES[camera]]))
		return
	end
	local idleOn = camera == "idle" and ns.stillSince ~= nil and now - ns.stillSince >= ns.db.idleOrbitDelay
		and not ns.manualCam
	-- (The AFK camera's key runs it as an event set to it, so it starts even
	-- with Stand still set to another camera or none.)
	local manual = camera == "idle" and "afk" or camera
	if ns.manualCam == manual or idleOn then
		ns.manualCam = nil
		ns.stillSince = now -- the standing-still timer starts afresh
		Print(L["%s stopped"]:format(L[CAM_NAMES[camera]]))
		return
	end
	if camerasOff then -- (Audit 2026-11-25: it set the camera, which then never played)
		Print(L["Enable Cameras is off"])
		return
	end
	if camera == "idle" and not ns.db.idleOrbit then
		Print(L["the AFK camera's rotation is off: see its Scripts page"])
		return
	end
	ns.manualCam, ns.manualCamVia = manual, via or "key binding"
	if camera == "tele" then
		ns.PretendDepartCast(10) -- (the usual Hearthstone cast: the spin and zoom need one)
	end
	ns.stillSince = now - ns.db.idleOrbitDelay -- counts as stood still long enough
	lastBusy = 0 -- fade the UI now
	Print(L["%s on: move, jump or press the key again to stop it"]:format(L[CAM_NAMES[camera]]))
end

function Cinematic_ToggleUI()
	ns.ToggleUI()
end

function Cinematic_TakeScreenshot()
	ns.TakeScreenshot()
end

function ns.EnsureTables()
	ns.db.extraFrames = ns.db.extraFrames or {}
	ns.db.ignoredFrames = ns.db.ignoredFrames or {}
	ns.db.addonFrames = ns.db.addonFrames or {} -- Advanced Frames page: key -> false when switched off
	ns.db.addonSupportOff = ns.db.addonSupportOff or {} -- the same, a supported addon's support: addon -> true (the account's)
	ns.db.conflictPicks = ns.db.conflictPicks or {} -- Addon Conflicts: row id -> "theirs", "ours" or "both" (the account's)
	ns.db.frameMethods = ns.db.frameMethods or {} -- Addon Conflicts: row id -> how its frame is held (Conflicts.lua, absent = Auto; the account's)
	ns.db.frameMaps = ns.db.frameMaps or {} -- Addons > Frames, Scan frames: addon folder -> the frames you turned on from a scan (FrameMaps.lua; the account's)
	ns.db.joinedFrames = ns.db.joinedFrames or {} -- Addons: a box you added that holds a row's frames -> { row, group } it fades with (FrameGuess.lua; the account's)
	ns.db.clashesFound = ns.db.clashesFound or {} -- Addon Conflicts: frame name -> addon folder found fighting its fade (Conflicts.lua)
	ns.db.addonFights = ns.db.addonFights or {} -- Addon Conflicts: an Addons row's key -> its addon folder, once its frames were seen setting their own alpha against the fade (Conflicts.lua; empty to start with, so nothing changes for anyone till it happens)
	-- Keybinds page, Frames tab: rows hidden by their key, row key -> "hide" (the account's; Frames.lua)
	ns.db.frameForce = ns.db.frameForce or {}
	-- (Key groups on that tab: id, name and rows, keys "CLICK CinematicFrameKey:g<id>"; Frames.lua.)
	ns.db.keyGroups = ns.db.keyGroups or {}
	if ns.SeedKeyGroups then ns.SeedKeyGroups() end -- (a copy of the Mouseover groups, once)
	if ns.NameKeyGroupBinding then
		for _, group in ipairs(ns.db.keyGroups) do ns.NameKeyGroupBinding(group) end
	end
	if ns.NameHoverKeyBinding and ns.GetHoverGroups and (ns.db.hoverGroups or ns.HOVER_GROUPS_DEFAULT) then
		for _, group in ipairs(ns.GetHoverGroups()) do ns.NameHoverKeyBinding(group) end -- (a Hover Group's key, Mouseover page)
	end
	if ns.RefreshFrameForce then ns.RefreshFrameForce() end
	if ns.ApplyPinClick then ns.ApplyPinClick() end -- (the pin key as a mouse click: listens only when one is set, Frames.lua)
	-- Advanced Frames page: an addon's group (its name, or its suite's) ->
	-- true when closed (they start open).
	ns.db.addonGroupsClosed = ns.db.addonGroupsClosed or {}
	ns.db.addonSuitesOpen, ns.db.addonSuitesClosed = nil, nil -- (before they were all grouped)
	-- Frames the page found (FrameGuess.lua), and the addon each added frame
	-- belongs to, remembered for when it isn't loaded: name -> addon.
	ns.db.foundFrames = ns.db.foundFrames or {}
	ns.db.frameAddons = ns.db.frameAddons or {}
	-- Smart Find in the background: addon -> how many looks it has had (FrameGuess.lua).
	ns.db.smartFindLooks = ns.db.smartFindLooks or {}
	-- What each addon had when last looked at, so an update of it shows (FrameGuess.lua; the account's).
	ns.db.addonLooks = ns.db.addonLooks or {}
	-- Options pages' sections opened or closed with a click: "page/section" -> true or false.
	ns.db.sectionsOpen = ns.db.sectionsOpen or {}
	ns.db.savedCVars = ns.db.savedCVars or {}
	-- Game settings you kept as yours on the Game Settings page: cvar -> true.
	ns.db.cvarsLeftAlone = ns.db.cvarsLeftAlone or {}
	-- Your camera speed settings while one of ours holds them, and your last
	-- good ones (the speed keeper, ns.HoldSpeed): cvar -> value.
	ns.db.heldSpeeds = ns.db.heldSpeeds or {}
	ns.db.goodSpeeds = ns.db.goodSpeeds or {}
	ns.db.ownSpeeds = ns.db.ownSpeeds or {}
	ns.db.chatPeekTypes = ns.db.chatPeekTypes or {}
	ns.db.chatPeekChannelList = ns.db.chatPeekChannelList or { General = false, LocalDefense = false }
	ns.db.flightTimes = ns.db.flightTimes or {}
	ns.db.zoneTints = ns.db.zoneTints or {} -- zone name -> "none", a mood key or { r, g, b }
	ns.db.zoneTintStrength = ns.db.zoneTintStrength or {} -- zone name -> strength (0-1) for the Zone presets
	ns.db.zonePresets = ns.db.zonePresets or {} -- zone or area name -> tint preset key used there instead of tintPreset
	ns.db.timePhaseColors = ns.db.timePhaseColors or {} -- "Night", "Dawn"... -> { r, g, b } of your own
	ns.db.timePhaseStrength = ns.db.timePhaseStrength or {} -- "Night", "Dawn"... -> strength (0-1) of your own
	ns.db.myTints = ns.db.myTints or {} -- tints you made on the Tint Style page (Tint.lua's MyTint)
	ns.db.combatShow = ns.db.combatShow or {}
	-- (The Combat dropdown's old Calm Timer ticks: row -> true/false. Read no
	-- more since 2026-11-10, the Calm Timer being the fight still; kept so
	-- older versions and copies of rows find their table.)
	ns.db.calmShow = ns.db.calmShow or {}
	-- The Combat dropdown's Out of combat and In a camera mode, for the grids
	-- that offer them (Visual Effects, music, tooltips...): row -> true/false.
	ns.db.quietShow = ns.db.quietShow or {}
	ns.db.camShow = ns.db.camShow or {}
	ns.db.cooldownReadyOnly = ns.db.cooldownReadyOnly or {} -- Cooldown Manager page: spell ID -> true
	ns.db.cooldownReadyEarly = ns.db.cooldownReadyEarly or {} -- ...spell ID -> seconds early it comes back
	ns.db.cooldownEarlyOn = ns.db.cooldownEarlyOn or {} -- ...spell ID -> true: Show early ticked
	ns.db.cooldownRechargeOnly = ns.db.cooldownRechargeOnly or {} -- ...spell ID -> true: only while recharging
	ns.db.cooldownNeedsPower = ns.db.cooldownNeedsPower or {} -- ...spell ID -> true: ready needs its resources
	ns.db.cooldownReadyAnyTime = ns.db.cooldownReadyAnyTime or {} -- ...spell ID -> true: When ready out of fights too
	ns.db.cooldownProcOnly = ns.db.cooldownProcOnly or {} -- ...spell ID -> true: only while it glows (a proc)
	ns.db.cooldownMissingOnly = ns.db.cooldownMissingOnly or {} -- ...spell ID -> true: only while its aura is off (a DoT off your target)
	ns.db.cooldownAlwaysShow = ns.db.cooldownAlwaysShow or {} -- ...spell ID -> true: Always, whatever its group's
	ns.db.cooldownNeverShow = ns.db.cooldownNeverShow or {} -- ...spell ID -> true: Never, faded all the time
	ns.db.cooldownGroupDefaults = ns.db.cooldownGroupDefaults or {} -- ...group -> { mode, power, early, anyTime }
	ns.db.cooldownBuffMode = ns.db.cooldownBuffMode or {} -- ...tracked buff's spell ID -> its own mode
	ns.db.cooldownBuffGroups = ns.db.cooldownBuffGroups or {} -- ...lead buff ID -> { lead, members... }: count as one (UI/CooldownMissing.lua)
	-- ...a bar (its group) or spell ID -> { numbers, keybinds, notBuff }: its row's own (Frames.lua's ns.CooldownRowSetting)
	ns.db.cooldownRowSettings = ns.db.cooldownRowSettings or {}
	ns.db.cooldownFlashReady = ns.db.cooldownFlashReady or {} -- ...spell ID -> true/false: Flash, its own
	-- ...the place groups, and each row's cell per group (CooldownRules.lua): spell ID, tracked buff, bar ->
	ns.db.cooldownPlaceGroups = ns.db.cooldownPlaceGroups or {}
	ns.db.cooldownSpellCells = ns.db.cooldownSpellCells or {}
	ns.db.cooldownBuffCells = ns.db.cooldownBuffCells or {}
	ns.db.cooldownGroupCells = ns.db.cooldownGroupCells or {}
	ns.db.cooldownNoBuff = nil -- (a test build's per-spell Only cooldown, not buff)
	ns.db.cooldownEarlyOff = nil -- (a test build's, when Show early started ticked)
	ns.db.gamepadPressButtons = ns.db.gamepadPressButtons or {} -- Gamepad page: button -> reveals the bars
	ns.db.cineFade = nil -- (a test build's CineMode column, before it became cineShow)
	ns.db.tooltipCineMode = nil -- (a test build's: the Tooltips page's master switch decides now)
	ns.db.cineShow = ns.db.cineShow or {} -- Standard Frames row -> true: shown all through CineMode
	ns.db.frameRules = ns.db.frameRules or {} -- row key -> rule text (Custom Visibility Rules, Advanced Frames page)
	-- (A row's own default rule wherever it has none: after any reset, a
	-- profile loaded, a fresh install. Cleared, it's "", not nil: stays so.)
	for key, rule in pairs(ns.RULE_DEFAULTS) do
		if ns.db.frameRules[key] == nil then ns.db.frameRules[key] = rule end
	end
	ns.db.rowFollow = ns.db.rowFollow or {} -- row key -> the row it follows (a grid's Follow column)
	ns.db.rowHiddenAlpha = ns.db.rowHiddenAlpha or {} -- row key -> its own Opacity while hidden, 0-1 (its Rule editor)
	ns.db.markNames = ns.db.markNames or {} -- Nameplates page row id -> a name of your own for it
	ns.db.cameraRows = ns.db.cameraRows or {} -- the Cameras page's rows (CameraRows.lua)
	-- Vitals Vision: players' versions of its themes, and their own (LowHealth.lua)
	ns.db.lowHealthThemeEdits = ns.db.lowHealthThemeEdits or {}
	ns.db.lowHealthMyThemes = ns.db.lowHealthMyThemes or {}
	ns.db.playerRule = nil -- (a test build's one rule, the player frame's)
	-- The minimap button's old spot, 225 (never dragged: dragging never lands
	-- exactly on it), covered the dungeon finder's eye: the new default.
	if ns.db.minimapAngle == 225 then ns.db.minimapAngle = 205 end
	-- The frames pages' place columns (ns.PLACE_SHOW): row -> true, shown all through CineMode there.
	for _, place in ipairs(ns.PLACE_SHOW) do
		ns.db[place.list] = ns.db[place.list] or {}
	end
	ns.db.targetShow = ns.db.targetShow or {}
	-- The target list used to cover friend and foe alike; both new lists start from it.
	local function copy(source)
		local result = {}
		for k, v in pairs(source) do result[k] = v end
		return result
	end
	ns.db.enemyShow = ns.db.enemyShow or copy(ns.db.targetShow)
	ns.db.friendlyShow = ns.db.friendlyShow or copy(ns.db.targetShow)
end

-- Puts the active profile back to how it started (Profiles.lua): its
-- settings only, so the player's added/ignored frames are kept.
-- (Straight back into CineMode after, as on switching: ResetProfile restarts the timers.)
-- True once done (false: in a fight, and it says so).
function ns.ResetSettings()
	return ns.ResetProfile()
end

-- Shared with Options.lua
ns.DEFAULTS = DEFAULTS
-- (For the once-only updates, Migrations.lua.)
ns.ORBIT_PROFILE_KEYS, ns.ZOOM_PROFILE_KEYS = ORBIT_PROFILE_KEYS, ZOOM_PROFILE_KEYS

-- Your speed in yards per second, or nil when the game won't say (secret).
-- Walking is 2.5, running backwards 4.5, running 7.
local WALK_SPEED_MAX = 3.5
local AUTORUN_INFER_AFTER = 1 -- seconds of moving with no movement key held = auto-run
-- Skyriding (retail): your speed through the air while gliding, else nil.
-- The usual speed reading and the moving/stopped events don't follow a glide
-- well, so the gliding info is asked instead.
function ns.GlidingSpeed()
	if not (C_PlayerInfo and C_PlayerInfo.GetGlidingInfo) then
		return nil
	end
	local ok, gliding, _, speed = pcall(C_PlayerInfo.GetGlidingInfo)
	if not ok or (issecretvalue and (issecretvalue(gliding) or issecretvalue(speed))) or not gliding then
		return nil
	end
	return type(speed) == "number" and speed or 0
end

-- Your speed now, yards a second (a glide's, skyriding), or 0 when the game
-- won't say (a secret value in restricted stats). For the rules' fast.
function ns.PlayerSpeedNow()
	local glide = ns.GlidingSpeed()
	if glide then return glide end
	local ok, speed = pcall(GetUnitSpeed, "player")
	if not ok or type(speed) ~= "number" or (issecretvalue and issecretvalue(speed)) then return 0 end
	return speed
end

-- The weather here (2026-11-23, the rules' weather words): "rain", "snow" or
-- "sandstorm" and its intensity (0-1), as the tint reads it (C_Weather);
-- nil under a roof, in clear or other weather, or when the game won't say.
local WEATHER_WORD = {}
do
	local kinds = Enum and Enum.WeatherType or {}
	WEATHER_WORD[kinds.Rain or 1], WEATHER_WORD[kinds.Snow or 2], WEATHER_WORD[kinds.Sandstorm or 3] =
		"rain", "snow", "sandstorm"
end
function ns.WeatherNow()
	if not (C_Weather and C_Weather.GetCurrentWeather) then return nil end
	local inside = IsIndoors and ns.Flag(IsIndoors())
	if inside then return nil end
	local ok, info = pcall(C_Weather.GetCurrentWeather)
	if not ok or type(info) ~= "table" or (issecretvalue and issecretvalue(info)) then return nil end
	local kind, intensity = info.type, info.intensity
	if (issecretvalue and (issecretvalue(kind) or issecretvalue(intensity))) or type(intensity) ~= "number" then
		return nil
	end
	local word = WEATHER_WORD[kind]
	if not word or intensity <= 0 then return nil end
	return word, math.min(1, intensity)
end

-- The time of day's word by the tint's clock (Game or Local, the Tint Style
-- page's tintClock), as its phases go: "dawn" 5:00-8:00, "day" to 17:30,
-- "dusk" to 21:30 (golden hour too), "night" the rest. (The rules' words.)
function ns.TimeOfDayWord()
	local clock = ns.TintParts and ns.TintParts.GetClockTime
	local hour, minute = 12, 0
	if clock then hour, minute = clock() end
	local at = (tonumber(hour) or 12) * 60 + (tonumber(minute) or 0)
	if at >= 300 and at < 480 then return "dawn" end
	if at >= 480 and at < 1050 then return "day" end
	if at >= 1050 and at < 1290 then return "dusk" end
	return "night"
end

-- Skyriding (retail): gliding, or able to (on the ground on a mount that can).
-- False when the game won't say.
function ns.OnSkyridingMount()
	if not (C_PlayerInfo and C_PlayerInfo.GetGlidingInfo) then
		return false
	end
	local ok, gliding, canGlide = pcall(C_PlayerInfo.GetGlidingInfo)
	if not ok or (issecretvalue and (issecretvalue(gliding) or issecretvalue(canGlide))) then
		return false
	end
	return gliding == true or (canGlide == true and ns.Flag(IsMounted()) and true or false)
end

function ns.GetPlayerSpeed()
	local gliding = ns.GlidingSpeed()
	if gliding and gliding > 0 then
		return gliding
	end
	local ok, speed = pcall(GetUnitSpeed, "player")
	if not ok or speed == nil or (issecretvalue and issecretvalue(speed)) then
		return nil
	end
	return speed
end
ns.GetPlayerSpeed = OncePerFrame(ns.GetPlayerSpeed) -- (asked 2-3 times a frame)

-- How long things stay up after a mouseover or a peek. While a flight, travel
-- or standing-still camera plays these use their default values instead of
-- the player's, so a long hold set for normal play doesn't keep the quest
-- tracker (or chat, or buffs) up over the view.
local FLIGHT_USES_DEFAULT = { mouseoverHold = true, buffPeekTime = true, debuffPeekTime = true, chatPeekTime = true,
	questRevealTime = true, groupRevealTime = true }
-- ...except the general hold, which goes at once there (normal play holds it a while), and the
-- quest tracker's own reveal time, which goes with it.
local FLIGHT_HOLD = { mouseoverHold = 0, questRevealTime = 0 }

-- The flight, auto-walk or auto-run camera playing, or a standing-still one
-- past the standing-still delay. By the camera really running (ns.activeCam,
-- Camera.lua), not by what you're doing: flying, auto-running or standing
-- still with that camera off (or still waiting out its delay, or out of
-- CineMode) keeps the player's own times.
local function InCameraMode()
	local cam = ns.activeCam
	if cam == "flight" or cam == "walk" or cam == "run" then
		return true
	end
	if cam == "idle" or cam == "cozy" or cam == "vista" or cam == "fish" then
		local still = ns.GetStillSince()
		return still ~= nil and GetTime() - still >= ns.db.idleOrbitDelay
	end
	return false
end


-- Which camera mode you're in: "flight", "walk", "run", "vista", "fish", "cozy", "idle", or nil.
-- (Not one turned off where you are; see ns.IsCameraOffHere.)
-- (One of ours playing as its script: its mode; the tele camera's is cozy's.)
local SCRIPT_MODE = { idle = "idle", cozy = "cozy", vista = "vista", fish = "fish", tele = "cozy", flight = "flight",
	walk = "walk", run = "run" }
function ns.CameraMode()
	local scripted = ns.PlayingCameraKey and ns.PlayingCameraKey(true)
	if ns.OnTaxi() then
		return "flight"
	elseif scripted and SCRIPT_MODE[scripted] then
		return SCRIPT_MODE[scripted]
	elseif ns.IsRPWalking and ns.IsRPWalking() then
		return not ns.IsCameraOffHere("walk") and "walk" or nil
	elseif ns.IsAutoRunning and ns.IsAutoRunning() then
		return not ns.IsCameraOffHere("run") and "run" or nil
	elseif ns.IsVista and ns.IsVista() then
		return "vista"
	elseif ns.IsFish and ns.IsFish() then
		return "fish"
	elseif ns.IsCozy and ns.IsCozy() then
		return "cozy"
	end
	local still = ns.GetStillSince()
	if still ~= nil and GetTime() - still >= ns.db.idleOrbitDelay and not ns.IsCameraOffHere("idle")
		and ns.StillRunsAFK() then
		return "idle"
	end
	return nil
end

-- (own: a Hover Group's own time, in place of the setting's; the camera modes' rule the same.)
function ns.HoldTime(key, own)
	local db = ns.db or DEFAULTS -- (before settings load: an error alert at load time peeks chat)
	local value = own or db[key]
	-- (Chat's and the buffs' Override Default Reveal Time: Off, all the way left, uses the mouseover time.)
	if (key == "chatPeekTime" or key == "buffPeekTime" or key == "debuffPeekTime") and (tonumber(value) or 0) <= 0 then
		value = db.mouseoverHold
	end
	if FLIGHT_USES_DEFAULT[key] and InCameraMode() then
		return math.min(FLIGHT_HOLD[key] or DEFAULTS[key], value)
	end
	return value
end
ns.GetDB = function() return ns.db end
ns.Snooze = function(seconds)
	snoozeUntil = GetTime() + seconds
	idleTick.wake = true -- (out of CineMode at once, not at the next idle tick)
	ns.WakeTick("cine key") -- (asleep, its next look could be a second off. Release review 2026-12-03.)
end
ns.Unsnooze = function()
	snoozeUntil = 0
	idleTick.wake = true
	ns.WakeTick("cine key")
	lastBusy = GetTime()
	quickStart = false
end
-- Seconds left on a snooze (math.huge until a reload), or nil if not snoozed.
ns.GetSnoozeLeft = function()
	local left = snoozeUntil - GetTime()
	return left > 0 and left or nil
end
ns.RefreshLetterbox = function() ns.letterboxDirty = true end
-- Subtle's letterbox was off; now it's the row's CineMode tick alone (the
-- module letterbox-in-cinemode). t: the live settings or Subtle's saved ones.
-- Only bars still off with nothing else asking for them: Always or a rule of
-- your own stays as it is.
function ns.SubtleCineBars(t)
	local key = "effect:letterbox"
	if type(t) ~= "table" or t.letterbox ~= false or t.letterboxAlways == true
		or (type(t.frameRules) == "table" and t.frameRules[key]) then
		return
	end
	t.letterbox = true
	t.cineModeShow = t.cineModeShow or {}
	t.cineModeShow[key] = true
	t.quietShow = t.quietShow or {}
	t.quietShow[key] = false
end
-- The same for Subtle's other effects (tint, vignette, weather), which were on
-- the whole time: the row's Always ticked (unticked, or a rule: your own, left
-- as it is).
function ns.SubtleCineEffect(t, effect)
	local key, always = "effect:" .. effect, effect .. "Always"
	if type(t) ~= "table" or t[always] ~= true or (type(t.frameRules) == "table" and t.frameRules[key]) then
		return
	end
	t[always] = false
	t.cineModeShow = t.cineModeShow or {}
	t.cineModeShow[key] = true
end
-- Subtle's flights, teleports and AFK bring CineMode on now, AFK with its camera
-- (the module travel-cinemode). Only a Subtle still on its flights and teleports
-- with no AFK camera: the Never choice, or an AFK camera of your own, stays.
function ns.SubtleCineTravel(t)
	if type(t) ~= "table" or t.eventAFKCamera ~= "none"
		or (t.eventFlightCamera == "none" and t.eventHearthCamera == "none") then
		return
	end
	t.eventAFKCamera = "afk"
	for _, event in ipairs({ "Flight", "Hearth", "Teleport", "AFK" }) do t["event" .. event .. "Cine"] = true end
end
-- Balanced's cameras (Sometimes: the module some-cameras) have the Cozy
-- moments and Looking out scenes and death too now. Only a Balanced with all
-- of those still off as it had them: one you ticked on yourself stays as it is.
function ns.BalancedMoreScenes(t)
	if type(t) ~= "table" then return end
	local keys = {}
	for _, scene in ipairs({ "Campfire", "SitButton", "Sleep", "Dance", "Kneel", "Chair", "Weapon", "Logout",
		"Sit", "Stare", "Death" }) do
		local trigger = ns.CAMERA_TRIGGER and ns.CAMERA_TRIGGER[scene]
		if trigger and trigger.sceneOff then
			if t[trigger.sceneOff] ~= true then return end
			keys[#keys + 1] = trigger.sceneOff
		end
	end
	for _, key in ipairs(keys) do t[key] = false end
end
-- Every profile's tint is at full strength to start with now. Subtle's 33%
-- and Balanced's 66% go (the slider's steps of 5 can't have made them).
function ns.FullTint(t)
	if type(t) == "table" and (t.tintStrength == 0.33 or t.tintStrength == 0.66) then t.tintStrength = 1 end
end
-- The grids whose rows only act in CineMode (HUD, Gamepad, Tooltips,
-- Cursor Hide) have no CineMode column now: there it was Always again. A
-- row's CineMode tick goes onto its Always (t: the live settings or a saved
-- profile), which shows it the same.
function ns.CineTicksToAlways(t)
	local ticks = type(t) == "table" and t.cineModeShow
	if type(ticks) ~= "table" then return end
	local function Move(key, Set)
		if ticks[key] == true then Set() end
		ticks[key] = nil
	end
	for _, item in ipairs(ns.COMBAT_SHOW or {}) do
		local key = item.key
		if type(key) == "string" and not key:find("^addon:") then
			Move(key, function()
				local setting = ns.CINE_SHOW_SETTING and ns.CINE_SHOW_SETTING[key]
				if setting then
					t[setting] = true
				else
					t.cineShow = type(t.cineShow) == "table" and t.cineShow or {}
					t.cineShow[key] = true
				end
			end)
		end
	end
	Move("tooltip:All", function() t.tooltipAlways = true end)
	Move("cursor:hide", function() t.cursorHideAlways = true end)
end
-- The effects (letterbox, tint, vignette, weather) only show in CineMode now
-- (2026-11-10), so their rows lost the CineMode column too: its tick goes
-- onto the row's Always the same way.
function ns.EffectCineTicksToAlways(t)
	local ticks = type(t) == "table" and t.cineModeShow
	if type(ticks) ~= "table" then return end
	for _, effect in ipairs(ns.EFFECT_GRID or {}) do
		local key = "effect:" .. effect
		if ticks[key] == true then t[effect .. "Always"] = true end
		ticks[key] = nil
	end
end
-- The CineMode column left every Show in table, and its word (cinemode, cine)
-- left CQL (2026-11-15, the user). Its ticks are dropped, not put on Always
-- (there Always shows a row outside CineMode too), and the word comes out of
-- saved rules: with any NOT before it and the AND or OR joining it, and an
-- emptied ( ) after it. Gives the text (nil: nothing left), as it came if it
-- hasn't the word or doesn't read.
local CINE_WORDS = { cinemode = true, cine = true }
local RULE_JOINS = { ["and"] = true, ["or"] = true, ["&&"] = true, ["||"] = true, ["&"] = true, ["|"] = true }
function ns.StripCineWord(text)
	if type(text) ~= "string" then return text end
	local tokens, found, i = {}, false, 1
	while i <= #text do
		local c = text:sub(i, i)
		if c:find("%s") then
			i = i + 1
		elseif c == "(" or c == ")" or c == "!" then
			tokens[#tokens + 1] = c
			i = i + 1
		else
			local token = text:match("^[&|]+", i) or text:match("^[%w_]+", i)
			if not token then return text end
			tokens[#tokens + 1] = token
			found = found or CINE_WORDS[token:lower()] or false
			i = i + #token
		end
	end
	if not found then return text end
	local function Lower(at) return tokens[at] and tokens[at]:lower() end
	local removed = true
	while removed do
		removed = false
		for at = 1, #tokens do
			local width = CINE_WORDS[Lower(at)] and 1 or (tokens[at] == "(" and tokens[at + 1] == ")") and 2 or nil
			if width then
				local first, last = at, at + width - 1
				while first > 1 and (Lower(first - 1) == "not" or tokens[first - 1] == "!") do first = first - 1 end
				if RULE_JOINS[Lower(last + 1)] then
					last = last + 1
				elseif first > 1 and RULE_JOINS[Lower(first - 1)] then
					first = first - 1
				end
				for _ = first, last do table.remove(tokens, first) end
				removed = true
				break
			end
		end
	end
	if #tokens == 0 then return nil end
	return (table.concat(tokens, " "):gsub("%( ", "("):gsub(" %)", ")"):gsub("! ", "!"))
end
-- Once, in t (the live settings, a saved profile or a reset point): the
-- CineMode ticks gone, the word out of the rows' rules, the fight and card
-- sounds' rules (edge#rule#sounds;...) and the triggers' conditions.
function ns.DropCineModeWord(t)
	if type(t) ~= "table" then return end
	t.cineModeShow = nil
	if type(t.frameRules) == "table" then
		for key, text in pairs(t.frameRules) do
			if type(text) == "string" then t.frameRules[key] = ns.StripCineWord(text) end
		end
	end
	for key, value in pairs(t) do
		if type(value) == "string" and (key == "combatSounds" or key == "cardTimeSounds" or key:find("^cardSounds_")) then
			local chunks = {}
			for chunk in value:gmatch("[^;]+") do
				local edge, rule, list = chunk:match("^(%a+)#([^#]*)#(.*)$")
				if edge then chunk = edge .. "#" .. (ns.StripCineWord(rule) or "") .. "#" .. list end
				chunks[#chunks + 1] = chunk
			end
			t[key] = table.concat(chunks, ";")
		end
	end
	if type(t.cameraRows) == "table" then
		for key, text in pairs(t.cameraRows) do
			if type(key) == "string" and key:find("%.cond$") and type(text) == "string" then
				t.cameraRows[key] = ns.StripCineWord(text)
			end
		end
	end
end
ns.GetStillSince = function() return ns.stillSince end
ns.Flag = Flag
-- Whether a unit is a player: true, false, or nil when the game won't say. The one check for it (bug B363): a hidden
-- (secret) ID is no proof it isn't one, and UnitIsPlayer alone says no for a friend you just buffed (rule
-- forever.unit.unitisplayer-false). That friend with a hidden ID: a player's, friendly by reaction, yet "not your
-- friend", and no one's pet. saidNo: UnitIsPlayer was asked already and said no. No garbage.
do
	local function Read(fn, ...)
		local ok, value = pcall(fn, ...)
		if ok and not (issecretvalue and issecretvalue(value)) then return value end
	end
	function ns.IsPlayerUnit(unit, saidNo)
		local guid = Read(UnitGUID, unit)
		if type(guid) == "string" then return guid:find("^Player%-") ~= nil end -- dont-ok: player-by-guid-only (the shared check)
		if not saidNo and Read(UnitIsPlayer, unit) then return true end
		local controlled = Read(UnitPlayerControlled, unit)
		if controlled == nil then return nil end
		if not controlled then return false end
		local reaction = Read(UnitReaction, unit, "player")
		return type(reaction) == "number" and reaction >= 5 and Read(UnitIsFriend, "player", unit) == false
			and not (UnitIsOtherPlayersPet and Read(UnitIsOtherPlayersPet, unit))
	end
end
ns.GetLetterbox = function() return ns.letterbox end
-- Keep a built-in frame visible, or let it fade again (re-added immediately).
ns.SetFrameKept = function(name, keep)
	if keep then
		ns.StopFading(name)
	else
		ns.UnignoreFrame(name)
		ns.BuildManagedList()
	end
end

ticker:RegisterEvent("ADDON_LOADED")
ticker:RegisterEvent("PLAYER_LOGIN")
ticker:RegisterEvent("PLAYER_REGEN_DISABLED")
ticker:RegisterEvent("PLAYER_LOGOUT")
ticker:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(ticker.RegisterEvent, ticker, "LOADING_SCREEN_DISABLED") -- (not on every client)
ticker:RegisterEvent("NAME_PLATE_UNIT_ADDED")
ticker:RegisterEvent("PLAYER_STARTED_MOVING")
ticker:RegisterEvent("PLAYER_LEVEL_UP")
ticker:RegisterEvent("PLAYER_STOPPED_MOVING")
ticker:SetScript("OnEvent", ns.Profiled("Core events", function(self, event, arg1, arg2)
	-- Font addons (ElvUI's combat font, NaowhForever, DaylightUI...) set the
	-- floating text font too, after us; set the blank one again after each
	-- addon loads and at login, so ours is the one the game reads. (Not while
	-- an addon's own damage font wins: its Addon Conflicts row on Theirs.)
	if ns.blankWorldFont and (event == "ADDON_LOADED" or event == "PLAYER_LOGIN")
		and not ns.ConflictStandsAside("style:damageFont") then
		DAMAGE_TEXT_FONT = ns.blankWorldFont
	end
	if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
		-- (for the welcome window: Welcome.lua. resetKept: Reset addon's, Profiles.lua)
		ns.newInstall = CinematicDB == nil or CinematicDB.resetKept == true
		CinematicDB = CinematicDB or {}
		CinematicDB.resetKept = nil
		-- (A new install starts with Quality of Life left out: Modules.lua's OFF_FOR_NEW.)
		if ns.newInstall and ns.NewInstallParts then ns.NewInstallParts(CinematicDB) end
		ns.db = CinematicDB
		ns.LookFeaturesChanged() -- (notes how the looks' features start: the options' Refresh asks again)
		-- Floating world text (the XP gained over you, and damage numbers with it:
		-- one font) drawn in a font whose letters are specks too small to see.
		-- The game reads the font as you log in (a /reload keeps the one it
		-- has), so changes need a log out and back in (/cine debug xprelog).
		-- (On the Combat Text Style page since 2026-11-10, gated by it: one who
		-- had it on gets the page on, its own numbers off, so nothing changes.)
		if ns.db.hideWorldText and ns.db.combatTextStyle == nil then
			ns.db.combatTextStyle = true
			ns.db.combatTextNumbers = false
			ns.db.combatTextHideGame = false
		end
		-- The once-only settings updates (Migrations.lua).
		ns.RunMigrations()
		-- New settings start as the active profile has them (a built-in's
		-- changes to the defaults included). A fresh install (or Reset addon)
		-- starts with all of them so: the once-only updates above write theirs
		-- into an empty db too, which made the profile show "(changed)".
		local base = ns.ProfileBase and ns.ProfileBase() or DEFAULTS
		for k, v in pairs(DEFAULTS) do
			if ns.db[k] == nil or (ns.newInstall and type(ns.db[k]) ~= "table") then
				if base[k] ~= nil and type(base[k]) ~= "table" then ns.db[k] = base[k] else ns.db[k] = v end
			end
		end
		-- (Keybinds page, Frames tab: frames hidden by their key back, unless
		-- Reset frame keys after a reload is unticked. Ticked for everyone once,
		-- 2026-11-14: the page showed it unticked while it was on.)
		if not ns.db.frameKeysResetV1 then
			ns.db.frameKeysReset = true
			ns.db.frameKeysResetV1 = true
		end
		if ns.db.frameKeysReset ~= false and type(ns.db.frameForce) == "table" then
			wipe(ns.db.frameForce)
			if type(ns.db.frameForceAt) == "table" then wipe(ns.db.frameForceAt) end
		end
		ns.EnsureTables()
		-- A new install's Advanced Frames > Loaded Default row starts In combat and
		-- Enemy target ticked, Always off (existing players keep theirs: this runs
		-- for a fresh install or Reset addon only). Costs 3 table writes, once.
		ns.MigrateRoleHides() -- (the grids' old Roles column, as rules: Frames.lua)
		-- (Other addons' rows split a frame a row: theirs, the live settings'
		-- and each saved profile's, so none shows as changed for it.)
		ns.SplitAddonRows(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				ns.SplitAddonRows(saved)
				ns.SplitAddonRows(saved.settings)
			end
		end
		ns.InitProfiles()
		-- (After InitProfiles: it loads the profile's settings over the lists.)
		if ns.newInstall and ns.SeedAddonDefaultRow then ns.SeedAddonDefaultRow() end
		-- (The blank font from the settings this character logs in with: after
		-- its own profile is loaded over the last character's. Picked before,
		-- one character's XP choice went to the next: Tools/offline/xpfont.lua.)
		if ns.db.hideWorldText and ns.db.combatTextStyle and ns.db.styleGeneral ~= false and ns.ModuleLoaded("style") then
			ns.blankWorldFont = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Fonts\\Blank.ttf"
			DAMAGE_TEXT_FONT = ns.blankWorldFont
		end
		-- (Head sway: the game reads its settings only as the UI loads, so
		-- now, with this character's profile in. Camera/ShoulderCam.lua.)
		if ns.ApplyHeadSwayAtLoad then ns.Guard(ns.ApplyHeadSwayAtLoad) end
		ns.InitLog()
		SLASH_CINEMATIC1 = "/cine"
		SLASH_CINEMATIC2 = "/cinematic"
		SlashCmdList.CINEMATIC = ns.HandleSlash
	elseif event == "PLAYER_LOGIN" then
		-- Each setup step protected (ns.Guard): one failing (a client
		-- difference, say) is reported and the rest, and the update loop, still start.
		local Guard = ns.Guard
		Guard(function()
			ns.MusicTrace(("LOGIN volume %s music %s"):format(GetCVar("Sound_MusicVolume"), GetCVar("Sound_EnableMusic")))
		end)
		Guard(RestoreSavedCVars)
		Guard(ns.ApplyMenuBacking) -- (off by default: a no-op till the player turns it on)
		Guard(ns.ReleaseAllSpeeds, "left held when the game last closed")
		Guard(function()
			if ns.musicBackOn and GetCVar("Sound_EnableMusic") == "0" then
				SetCVar("Sound_EnableMusic", 1)
			end
		end)
		ns.musicBackOn = nil
		Guard(ns.RestoreMusicVolume)
		Guard(ns.PruneBuiltInExtras)
		Guard(ns.DefaultNewAddons) -- (Advanced Frames: supported addons installed since, the Default row's settings)
		Guard(ns.StyleGameOffOnce) -- (the Style hub's Interface pages at the game's look off, once: Migrations.lua)
		Guard(function() ns.wasOnTaxi = ns.OnTaxi() end) -- don't re-center after a /reload mid-flight
		Guard(ns.RegisterChatPeek)
		Guard(ns.HookCameraInput)
		-- Walk mode: there's no "am I walking" API, so the walk/run toggle is
		-- followed (you log in running), and corrected from your actual speed
		-- whenever you move and the speed can be read (it's secret at times).
		ns.walking = false
		-- RP walking: auto-walking (auto-run in walk mode). Walking by hand
		-- cancels the camera modes like any other movement (ns.MovingManually).
		-- (Each kept for the frame: asked a few times a frame.)
		ns.IsRPWalking = OncePerFrame(function()
			if ns.testTravel then
				return ns.testTravel == "walk" -- (a camera test pretending: CameraTests.lua)
			end
			if not ns.playerMoving then
				return false
			end
			local speed = ns.GetPlayerSpeed()
			if speed and speed > 0 then
				ns.walking = speed < WALK_SPEED_MAX
				ns.walkingFromSpeed = true
			else
				ns.walkingFromSpeed = false
			end
			return ns.walking and not ns.MovingManually()
		end)
		if ToggleRun then
			Guard(hooksecurefunc, "ToggleRun", function() ns.walking = not ns.walking end)
		end
		-- Auto-run: no "am I auto-running" API either, so follow the auto-run key
		-- and the things that end it (forward/back, stopping, a flight).
		ns.autoRunning = false
		-- Also worked out from what you're doing, for when the key was missed
		-- (say, a /reload mid-auto-run): moving for a moment with no movement key
		-- held and not steering with both mouse buttons is auto-run, unless
		-- you're on the game's /follow.
		local movementKeys = {}
		-- /follow counts as moving by hand: you move hands-free, but the game
		-- keeps turning you and stops whenever they do, which the travel cameras
		-- would take for your own turns and for auto-run ending and starting.
		do
			local followWatcher = CreateFrame("Frame")
			for _, name in ipairs({ "AUTOFOLLOW_BEGIN", "AUTOFOLLOW_END", "PLAYER_ENTERING_WORLD" }) do
				pcall(followWatcher.RegisterEvent, followWatcher, name)
			end
			followWatcher:SetScript("OnEvent", function(_, name)
				ns.autoFollowing = name == "AUTOFOLLOW_BEGIN"
			end)
		end
		-- Strafing doesn't end an auto-run (you drift sideways and carry on),
		-- so once auto-run is on, the strafe keys don't count as moving by hand.
		-- The turn keys strafe too while the right mouse button steers
		-- (mouselook): held then, they're movement keys like the strafe ones
		-- (running sideways with them passed for auto-run after a moment).
		local STRAFE = { StrafeLeft = true, StrafeRight = true, TurnLeft = true, TurnRight = true }
		local TURN = { TurnLeft = true, TurnRight = true }
		local function KeyCounts(key)
			if ns.autoRunning and STRAFE[key] then return false end
			return not TURN[key] or (IsMouselooking ~= nil and ns.Flag(IsMouselooking()))
		end
		local function AnyMovementKey()
			if ns.autoFollowing then return true end
			for key, held in pairs(movementKeys) do
				if held and KeyCounts(key) then return true end
			end
			if ns.PadMovementHeld and ns.PadMovementHeld() then -- (gamepad mode's left stick)
				return true
			end
			return IsMouseButtonDown("LeftButton") and IsMouseButtonDown("RightButton")
		end
		-- Moving by hand: a movement key held, or steering with both mouse
		-- buttons. The camera modes only carry on through auto-run and
		-- auto-walk: moving by hand cancels them all, and the standing-still
		-- timer starts over once you stop (a safety net, so a camera never
		-- carries on, or starts, while you're steering yourself).
		ns.MovingManually = function()
			return ns.playerMoving and AnyMovementKey()
		end
		-- (In words, for /cine debug mode: what counts as moving by hand now.)
		function ns.HeldMovementWhat()
			local held = {}
			if ns.autoFollowing then held[#held + 1] = "/follow" end
			for key, down in pairs(movementKeys) do
				if down and KeyCounts(key) then held[#held + 1] = key end
			end
			if ns.PadMovementHeld and ns.PadMovementHeld() then held[#held + 1] = "gamepad stick" end
			if IsMouseButtonDown("LeftButton") and IsMouseButtonDown("RightButton") then
				held[#held + 1] = "both mouse buttons"
			end
			return #held > 0 and table.concat(held, ", ") or nil
		end
		ns.IsAutoRunning = OncePerFrame(function()
			if ns.testTravel then
				return ns.testTravel == "run"
			end
			if not ns.playerMoving or ns.OnTaxi() or AnyMovementKey() then
				return false
			end
			-- Moving by our flag but the game says you're standing (a speed read
			-- wrong while loading set the flag, and no stop event ever comes for a
			-- move that never started): not moving at all. (Not mid-glide, where
			-- the game can say you've stopped, see stopWhileGliding.)
			if IsPlayerMoving and not ns.GlidingSpeed() then
				local okMoving, moving = pcall(IsPlayerMoving)
				if okMoving and not (issecretvalue and issecretvalue(moving)) and moving == false then
					ns.playerMoving, ns.autoRunning = false, false
					return false
				end
			end
			-- (Not while flying on retail: a skyriding glide carries you on with
			-- no key held, so it would pass for auto-run.)
			if not ns.autoRunning and GetTime() - (ns.movingSince or GetTime()) > AUTORUN_INFER_AFTER
				and not AnyMovementKey() and not (ns.isRetail and IsFlying and ns.Flag(IsFlying())) then
				ns.autoRunning = true
			end
			return ns.autoRunning and not ns.IsRPWalking()
		end)
		-- When moving with no key held turns into auto-run (above), or nil: not moving, a key held, or
		-- auto-running already. Nothing in the game fires then: the camera director (Director.lua) rests
		-- till that moment and steps then, rather than looking 10 times a second the whole walk. A table
		-- walk of a few keys; asked as it rests, not each frame. 2026-12-08.
		function ns.AutoRunInferAt()
			if ns.autoRunning or not ns.playerMoving or not ns.movingSince or AnyMovementKey() then return nil end
			return ns.movingSince + AUTORUN_INFER_AFTER
		end
		local function Hook(name, fn)
			if _G[name] then Guard(hooksecurefunc, name, fn) end
		end
		for _, key in ipairs({ "MoveForward", "MoveBackward", "StrafeLeft", "StrafeRight", "MoveAndSteer",
			"TurnLeft", "TurnRight" }) do
			Hook(key .. "Start", function() movementKeys[key] = true end)
			Hook(key .. "Stop", function() movementKeys[key] = false end)
		end
		-- The toggle: if it's on and you're moving, you're stopping it; any other
		-- press starts it. (A plain flip could get out of step for good if an
		-- auto-run ever ended unseen.) Also called for gamepad mode's left stick
		-- click (Frames.lua); one press seen both ways only counts once.
		local lastToggle = 0
		function ns.OnAutoRunToggle()
			if GetTime() - lastToggle < 0.2 then
				return
			end
			lastToggle = GetTime()
			ns.autoRunning = not (ns.autoRunning and ns.playerMoving)
		end
		Hook("ToggleAutoRun", ns.OnAutoRunToggle)
		Hook("StartAutoRun", function() ns.autoRunning = true end)
		Hook("StopAutoRun", function() ns.autoRunning = false end)
		Hook("MoveForwardStart", function() ns.autoRunning = false end)
		Hook("MoveBackwardStart", function() ns.autoRunning = false end)
		Guard(ns.HookTaxiRoutes)
		Guard(function()
			GameTooltip:HookScript("OnShow", ns.Profiled("Tooltip shown", ns.OnTooltipShow))
			ns.TimedHookScript("Core.lua", GameTooltip, "OnHide", ns.OnTooltipHide)
		end)
		Guard(hooksecurefunc, GameTooltip, "SetUnit", ns.OnTooltipSetUnit)
		-- (After ns.OnTooltipShow's: the tick asleep with its long look, woken for the tooltip hold.)
		Guard(function() GameTooltip:HookScript("OnShow", idleTick.TooltipWake) end)
		Guard(hooksecurefunc, GameTooltip, "SetUnit", idleTick.TooltipWake)
		Guard(idleTick.HookChatTyping)
		Guard(hooksecurefunc, "GameTooltip_SetDefaultAnchor", ns.OnTooltipDefaultAnchor)
		Guard(ns.HookTooltipParts)
		-- The minimap button first, so the fade list picks it up straight away
		-- (otherwise it stays visible until the next scan).
		Guard(ns.UpdateMinimapButton)
		Guard(ns.BuildManagedList)
		Guard(ns.CreateLetterbox)
		Guard(ns.CreateTint)
		-- (The Style pages' holds of the game's nameplate settings taken again, as given back at logout
		-- (PlateHealthStyle.lua): here, so no frame of its own keeps the login heard. Fix card
		-- Tools/audits/2026-12-11-plate-holds-inert.md.)
		if ns.ApplyStyleHolds then Guard(ns.ApplyStyleHolds) end
		lastBusy = GetTime()
		started = true
		if not suspended then
			self:SetScript("OnUpdate", OnUpdate)
			if ns.ModuleLoaded("cameras") then ns.orbitFrame:SetScript("OnUpdate", OnOrbitUpdate) end -- (as above)
			if ns.SetDirectorRunning then ns.SetDirectorRunning(true) end
		end
	elseif event == "LOADING_SCREEN_DISABLED" then
		ns.stillSince = nil -- the AFK timer starts once you can see the world
		-- (A long load used up the plates' window before the first frame: counted from here.)
		if ns.plates and ns.plates.snapUntil and not ns.plates.snapping then ns.plates.snapUntil = GetTime() + START_SNAP_WINDOW end
		if ns.ClearMouseCameraHeld then ns.ClearMouseCameraHeld() end -- (a release lost in the load)
	elseif event == "PLAYER_ENTERING_WORLD" then
		-- A real login (not a /reload) forgets the tab last open under each
		-- settings icon (Options.lua's Select): each opens on its own page again.
		-- (First, so nothing below can stop it.)
		if arg1 and not arg2 and ns.db then ns.db.hubLastTab, ns.db.hubLastLook = nil, nil end
		-- After a login, /reload or any loading screen, the AFK timer starts
		-- afresh (the orbit has been running since login, counting the loading
		-- screen as standing still).
		ns.stillSince = nil
		-- Movement is only reported as it starts and stops, so after a login or
		-- /reload already on the move, check your speed instead.
		local function CheckMoving()
			local speed = ns.GetPlayerSpeed()
			if speed and speed > 0 and not ns.OnTaxi() and not ns.playerMoving then
				ns.playerMoving = true
				ns.movingSince = GetTime() - 5 -- (long enough to count as auto-run if no key's held)
			end
		end
		CheckMoving()
		C_Timer.After(1, CheckMoving) -- (the speed can read 0 for a moment while loading)
		-- arg1 is isInitialLogin (a real login), arg2 isReloadingUi (a /reload).
		-- Other loading screens never start straight in cinematic mode.
		-- Under the zone name: the time of day, and on a real login out of combat
		-- what you did last time (Story Vision's rows; Recap.lua starts a new
		-- session either way).
		if arg1 or arg2 then
			local recap = ns.RecapLogin and ns.RecapLogin(arg1)
			-- (Visions left out: none, not a call into its stand-in: modules.lua. Audit 2026-11-25)
			if not (ns.ModuleLoaded("visions") and ns.CardOn("login")) or InCombatLockdown() or UnitAffectingCombat("player") then
				recap = nil
			end
			local timeOfDay = ns.Setting("timeOfDayMessage")
			-- (With Story Vision's zone card, the time of day goes on it.)
			if timeOfDay and ns.ProfileChosen() and ns.ZoneCardTime and ns.ZoneCardTime() then timeOfDay = false end
			if (timeOfDay or recap) and ns.ProfileChosen() then
				-- (Last time on a card of its own, if Story Vision's Style tab says.)
				if recap and ns.RecapCard and ns.RecapCard() then recap = nil end
				if timeOfDay or recap then ns.ShowTimeOfDayTitle(timeOfDay, recap) end
			end
		end
		if arg1 or arg2 then
			lastBusy = GetTime()
			quickStart = true -- straight in rather than after the fade delay
			startSnapUntil = GetTime() + START_SNAP_WINDOW
			snapRound = snapRound + 1
			-- (The nameplates too, CineMode's first second: ns.UpdatePlates. Not logging in mid-fight.)
			if ns.plates and not (InCombatLockdown() or Flag(UnitAffectingCombat("player"))) then
				ns.plates.snapUntil, ns.plates.snapping = startSnapUntil, nil
			end
			-- (The tick's first run was the SECOND frame: the first one's time is near 0, under TICK, so it
			-- returned early. After a /reload the second frame came 1.9 s later (a stall), so the first frame's
			-- picture, the whole UI, stayed up that long: the minimap a blank box in FlareUI's frame. Run qbc49,
			-- frame by frame: frame 1 at alpha 1, frame 2 1.89 s long, our fade in it. Started at TICK, the
			-- snap is in frame 1, before it is drawn. One assignment per login.)
			if accumulated < TICK then accumulated = TICK end
			ns.LoginZoom()
		end
	elseif event == "PLAYER_LOGOUT" then
		-- (Each step protected, so one failing doesn't leave the rest undone.)
		local Guard = ns.Guard
		local yours = ns.SavedForLogout()
		Guard(ns.RunLogoutGiveBacks) -- (a run of its own cut short: Diagnostics.lua's ns.OnLogout)
		-- (A dot sweep cut by a /reload: your quest tracking back on before the game saves it.)
		if ns.EndCursorSweep then Guard(ns.EndCursorSweep, "logging out") end
		Guard(ns.SaveProfile)
		Guard(function()
			ns.MusicTrace(("LOGOUT volume %s music %s"):format(GetCVar("Sound_MusicVolume"), GetCVar("Sound_EnableMusic")))
		end)
		-- Put the player's music/name/nameplate settings back before they're saved.
		Guard(ns.UpdateCVars, false)
		Guard(ns.StopIdleZoomNow)
		Guard(ns.StopDeathSongNow)
		Guard(ns.StopMusicNow)
		Guard(ns.StopCombatMusicNow)
		Guard(ns.ShowPlatesNow)
		Guard(ns.StopOrbitNow)
		if ns.FLIGHT_CVARS then -- (none with Cameras left out, Modules.lua)
			Guard(ns.ApplyCVarSet, ns.FLIGHT_CVARS, false)
			Guard(ns.ApplyCVarSet, ns.RECENTER_CVARS, false)
		end
		-- (The game's damage numbers back as yours were, saved so: with Cinematic
		-- turned off before the next login they stay; on, it turns them off again.)
		if ns.COMBAT_TEXT_GAME_NUMBERS then Guard(ns.ApplyCVarSet, ns.COMBAT_TEXT_GAME_NUMBERS, false) end -- (none with Style left out)
		Guard(ns.ReleaseAllSpeeds, "logging out")
		-- (Everything else held, CineMode's nameplate settings among them.)
		Guard(ns.LetGoForLogout, yours)
		-- (The Nameplates page's rows' plate and name settings, and the switches a
		-- profile turned on, back to yours as the game saves them; on again at
		-- login. So removing Cinematic never leaves them: Effects.lua, Profiles.lua.)
		Guard(ns.GiveBackOwnCVars)
		Guard(ns.GiveBackProfileSwitches)
		-- (The Style pages' holds of the game's nameplate settings (its Style, Size, ticks): yours back
		-- as the game saves them, taken again at login (PlateHealthStyle.lua). The game keeps some for
		-- the whole account: held, one character's pick reached its alts, and stayed with Cinematic gone.)
		if ns.ReleaseStyleHolds then Guard(ns.ReleaseStyleHolds, "logging out") end
		Guard(function()
			ns.MusicTrace(("LOGOUT done volume %s music %s"):format(GetCVar("Sound_MusicVolume"), GetCVar("Sound_EnableMusic")))
		end)
	elseif event == "PLAYER_LEVEL_UP" then
		ns.levelUpUntil = GetTime() + ns.LEVEL_UP_WINDOW
	elseif event == "PLAYER_STARTED_MOVING" then
		ns.playerMoving = true
		ns.movingSince = GetTime()
	elseif event == "PLAYER_STOPPED_MOVING" then
		if ns.GlidingSpeed() then
			-- Skyriding: this can come mid-glide. You're still flying (on
			-- auto-run, say), so carry on; the tick checks again once you land.
			ns.stopWhileGliding = true
		else
			ns.playerMoving = false
			ns.autoRunning = false -- auto-run ends when you stop
		end
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		-- New plates start fully visible; match them to the current fade and
		-- the Nameplates page's choices.
		if C_NamePlate and issecretvalue and issecretvalue(arg1) then
			ns.NoteSecretSkip("Core plate added")
		elseif C_NamePlate then
			ns.RefreshPlate(C_NamePlate.GetNamePlateForUnit(arg1), arg1)
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		if ns.plates then ns.plates.snapUntil, ns.plates.snapping = nil, nil end -- (a fight: the plates fade back after it)
		-- Snap back instantly when a fight starts rather than waiting for a tick.
		-- This fires just before combat lockdown starts, which is the last chance
		-- to restore nameplate settings until the fight ends.
		-- (Its parts timed while profiling: 2026-12-03 spike hunt, 4.4 ms here
		-- at each pull with nothing under it named.)
		local started = ns.profiling and debugprofilestop()
		ns.ShowPlatesNow()
		if started then
			local now = debugprofilestop()
			ns.ProfileAdd("fight start: plates up", now - started, 0, started)
			started = now
		end
		ns.StopOrbitNow()
		if ns.StaysInCombat() then
			ns.UpdateCVarsForFight()
			if started then
				ns.ProfileAdd("fight start: camera and settings", debugprofilestop() - started, 0, started)
			end
		else
			lastBusy = GetTime()
			ns.plates.LetGoForFight()
			ns.UpdateCVars(false)
			for _, entry in ipairs(ns.managed) do
				ns.SetEntryAlpha(entry, 1)
			end
		end
	end
end))

-- The development copy (CinematicDev) wins over the released Cinematic: with
-- both enabled (a new character starts with every addon on) they'd run twice
-- on the same settings and their key bindings clash. The dev copy turns the
-- released one off for every character (turning it off for just one, by name,
-- didn't stick) and offers a reload. Released installs
-- never have a CinematicDev folder, so this does nothing there.
if ADDON_NAME == "CinematicDev" then
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	local DisableAddOn = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn
	-- Changes to the enabled list are only kept once saved (the AddOn List's
	-- Okay button does the same before it reloads).
	local SaveAddOns = (C_AddOns and C_AddOns.SaveAddOns) or SaveAddOns
	local devWins = CreateFrame("Frame")
	devWins:RegisterEvent("PLAYER_LOGIN")
	devWins:SetScript("OnEvent", function()
		if not IsLoaded("Cinematic") then
			return
		end
		DisableAddOn("Cinematic")
		SaveAddOns()
		ns.Print("the released Cinematic is also enabled; turned it off for all characters so the dev copy runs alone. Reload to finish.")
		StaticPopupDialogs.CINEMATIC_DEV_WINS = {
			text = "Cinematic (Dev) turned off the released Cinematic for all characters. Reload now?",
			button1 = RELOADUI or "Reload UI",
			button2 = CANCEL,
			OnAccept = function() ns.Reload() end,
			cineReload = 1,
			timeout = 0,
			whileDead = true,
			hideOnEscape = true,
		}
		ns.ShowPopup("CINEMATIC_DEV_WINS")
	end)
end

-- The game's Edit Mode (retail, Forever; Classic Era has none): our own
-- movable frames show there too, with the game's (only its open and close are
-- listened to: nothing of Edit Mode's is touched, each spot stays in our
-- settings). ns.OnEditMode(enter, exit): called as it opens and closes.
-- ns.EditModeLook(mover, on): a Move box in Edit Mode's blue (below its
-- window, as its frames are), or back in our gold. ns.EditModeName(text): a
-- box's words in Edit Mode with "Cinematic: " before them, so ours can be told
-- from the game's (the addon's name: never translated).
do
	local hooked = {}
	local registered = false
	function ns.EditModeActive()
		local manager = _G.EditModeManagerFrame
		return manager and manager.IsEditModeActive and Flag(manager:IsEditModeActive()) or false
	end
	function ns.OnEditMode(enter, exit)
		local events = _G.EventRegistry
		if not (events and events.RegisterCallback and _G.EditModeManagerFrame) then
			return
		end
		hooked[#hooked + 1] = { enter = enter, exit = exit }
		if registered then
			return
		end
		registered = true
		-- (One callback each, calling them all: the same owner again would
		-- replace the last one.)
		events:RegisterCallback("EditMode.Enter", function()
			for _, each in ipairs(hooked) do
				if each.enter then each.enter() end
			end
		end, "CinematicEditMode")
		events:RegisterCallback("EditMode.Exit", function()
			for _, each in ipairs(hooked) do
				if each.exit then each.exit() end
			end
		end, "CinematicEditMode")
	end
	function ns.EditModeName(text)
		return "Cinematic: " .. (text or "")
	end
	function ns.EditModeLook(mover, on)
		mover:SetFrameStrata(on and "HIGH" or "FULLSCREEN_DIALOG")
		if on then
			mover:SetBackdropColor(0.1, 0.35, 0.7, 0.45)
			mover:SetBackdropBorderColor(0.35, 0.7, 1, 1)
		else
			mover:SetBackdropColor(0, 0, 0, 0.6)
			mover:SetBackdropBorderColor(1, 0.82, 0, 1)
		end
	end
end
