-- The Profiler page's By feature tab: each timer of a CPU recording filed under
-- the feature it belongs to (the Profiler's sections and the Update tick's
-- parts), added up. Done when the page is drawn, from the saved recording: no
-- timer, no event, nothing run while you play.
--
-- RULES is read by Tools/perf/analyze.py too (its --features report): keep each
-- rule on one line as { "Feature", "kind", "text" }, so both read the same table.
-- The first rule that matches wins; a label's leading "ns." (a deep recording's
-- twin of a name) is left off before it's matched. Kinds:
--   exact   the whole label
--   prefix  the label starts with it
--   has     the label contains it
--   file    the first "<name>.lua" in the label has this name ("Camera/Director.lua timer")
--   fileend that name ends with it (every "...Test" file)
-- A label no rule matches is "Unmapped": the page lists them, and
-- Tools/perf/analyze.py --features --check fails while a recording's biggest ones are.
-- Tools/offline/profilerfeatures.lua checks both readers agree on a saved recording.
local _, ns = ...

-- The one part that isn't a feature's: what every feature goes through.
local SHARED = "Shared engine"
ns.PROFILE_SHARED = SHARED

local RULES = {
	-- Shared engine: the update tick's own work and the rules every row asks
	{ "Shared engine", "prefix", "tick:" },
	{ "Shared engine", "prefix", "Update tick" },
	{ "Shared engine", "exact", "ShouldBeCinematic" },
	{ "Shared engine", "prefix", "RuleFacts" },
	{ "Shared engine", "prefix", "RowOnNow" },
	{ "Shared engine", "prefix", "RuleShows" },
	{ "Shared engine", "prefix", "RuleTest" },
	{ "Shared engine", "prefix", "IsCineShowOn" },
	{ "Shared engine", "prefix", "IsCombatShowOn" },
	{ "Shared engine", "exact", "Pace" },
	{ "Shared engine", "exact", "UpdateCVars" },
	{ "Shared engine", "exact", "WarmCombatShown" },
	{ "Shared engine", "exact", "SlowChecks" },
	{ "Shared engine", "exact", "CheckRowWatchers" },
	{ "Shared engine", "exact", "PageOn" },
	{ "Shared engine", "exact", "Core events" },
	{ "Shared engine", "exact", "Feature loop gates" },
	{ "Shared engine", "exact", "SyncFeatureLoops" },
	{ "Shared engine", "exact", "GetPlaceType" },
	{ "Shared engine", "exact", "IsCameraOffHere" },
	{ "Shared engine", "exact", "Reachable" },
	{ "Shared engine", "exact", "ReapplyIfChanged" },
	{ "Shared engine", "exact", "Guard" },
	{ "Shared engine", "exact", "FollowKey" },
	{ "Shared engine", "exact", "Setting" },
	{ "Shared engine", "exact", "SettingSlot" },
	{ "Shared engine", "exact", "MarkRowDefault" },
	{ "Shared engine", "exact", "MarkRowBase" },
	{ "Shared engine", "exact", "ApplyModules" },
	{ "Shared engine", "prefix", "SetCVar" },
	{ "Shared engine", "exact", "IsPlayerRecovering" },
	{ "Shared engine", "exact", "IsPetRecovering" },
	{ "Shared engine", "exact", "UpdateDroppedTarget" },
	{ "Shared engine", "exact", "UpdateTaxi" },
	{ "Shared engine", "exact", "AllFaded" },
	{ "Shared engine", "exact", "EndCalm" },
	{ "Shared engine", "exact", "(step)" },
	{ "Visual effects", "exact", "LetterboxExtra" },
	{ "Shared engine", "file", "Core" },
	{ "Shared engine", "file", "Checks" },
	{ "Shared engine", "file", "RuleAxes" },
	{ "Shared engine", "file", "Modules" },
	{ "Shared engine", "file", "Migrations" },
	{ "Shared engine", "file", "Options" },
	-- Profiler, log and the test tools
	{ "Profiler and log", "file", "Profiler" },
	{ "Profiler and log", "file", "ProfilerPage" },
	{ "Profiler and log", "file", "Diagnostics" },
	{ "Dev tests", "fileend", "Test" },
	{ "Dev tests", "prefix", "Dev/" },
	{ "Dev tests", "prefix", "Test kit" },
	{ "Dev tests", "file", "TestKit" },
	-- Cameras (the specific ones first)
	{ "Shoulder Cam", "has", "Shoulder" },
	{ "Shoulder Cam", "file", "ShoulderCam" },
	{ "Shoulder Cam", "file", "ShoulderCalibrate" },
	{ "Quest Cam", "has", "Quest cam" },
	{ "Quest Cam", "file", "QuestCam" },
	{ "Indoors camera", "file", "IndoorCam" },
	{ "Quest Cam", "file", "MultiQuestFix" },
	{ "Chat Cam", "file", "ChatCam" },
	{ "Chat Cam", "file", "ChatCamSubtitles" },
	{ "Chat Cam", "exact", "Speech behind" },
	{ "Camera director", "prefix", "Camera director" },
	{ "Camera director", "prefix", "Camera script" },
	{ "Camera director", "prefix", "Camera speed" },
	{ "Camera director", "file", "Director" },
	{ "Camera director", "file", "CameraScripts" },
	{ "Camera director", "file", "ZoomGuard" },
	{ "Camera director", "has", "Orbit camera" },
	{ "Camera director", "exact", "SetHeldSpeed" },
	{ "Camera director", "exact", "NoteHeldCameraInput" },
	{ "Camera director", "exact", "IsMouseOnCamera" },
	{ "Camera director", "exact", "OrbitAsleep" },
	{ "Camera director", "exact", "DirectorRunning" },
	{ "Camera director", "exact", "WindowPausesCams" },
	{ "Camera director", "exact", "PlayingCameraScript" },
	{ "Camera director", "exact", "DialogueUICameraOn" },
	{ "Camera director", "prefix", "Camera/" },
	{ "Camera director", "file", "MouseLook" },
	{ "Camera director", "file", "SkyrideCam" },
	{ "Camera director", "file", "CameraDemos" },
	{ "Camera director", "file", "CustomTriggers" },
	-- Nameplates
	{ "Nameplates", "has", "Plate" },
	{ "Nameplates", "has", "plate" },
	{ "Nameplates", "prefix", "Plates/" },
	{ "Nameplates", "exact", "Target colors" },
	{ "Nameplates", "exact", "Enemies in yd fade" },
	{ "Nameplates", "exact", "Quest givers plate look" },
	{ "Nameplates", "exact", "RefreshAllPlates" },
	{ "Nameplates", "exact", "UpdatePlates" },
	{ "Nameplates", "exact", "Combat text plates" },
	{ "Nameplates", "file", "PlateParts" },
	{ "Nameplates", "file", "PlateCastStyle" },
	{ "Nameplates", "file", "PlateHealthStyle" },
	{ "Nameplates", "file", "PlateLayout" },
	{ "Nameplates", "exact", "Cast bar update hook" },
	-- Cooldown icons
	{ "Cooldown icons", "prefix", "Cooldown" },
	{ "Cooldown icons", "prefix", "Drain ring" },
	{ "Cooldown icons", "exact", "UpdateReadyOnly" },
	{ "Cooldown icons", "exact", "CenterCooldownIcons" },
	{ "Cooldown icons", "exact", "EachCooldownIcon" },
	{ "Cooldown icons", "exact", "IconCooldownInfo" },
	{ "Cooldown icons", "exact", "Tick pips" },
	{ "Cooldown icons", "file", "CooldownRing" },
	{ "Cooldown icons", "file", "CooldownStacks" },
	{ "Cooldown icons", "file", "CooldownMissing" },
	{ "Cooldown icons", "file", "CooldownTicks" },
	{ "Cooldown icons", "file", "CooldownRules" },
	{ "Cooldown icons", "file", "CooldownPage" },
	-- Vitals, Visions
	{ "Vitals", "prefix", "Vitals" },
	{ "Vitals", "file", "LowHealth" },
	{ "Vitals", "file", "LowHealthThemes" },
	{ "Vitals", "file", "VitalsSound" },
	{ "Card moments", "prefix", "Card moments" },
	{ "Card moments", "exact", "CardValue" },
	{ "Card moments", "file", "CardMoments" },
	{ "Card moments", "file", "Cards" },
	{ "Combat Vision", "file", "CombatVision" },
	{ "Combat Vision", "file", "CombatSoundRules" },
	{ "Combat Vision", "file", "DamageVision" },
	{ "Combat Vision", "file", "DamageTypes" },
	{ "Combat Vision", "file", "DamagePage" },
	{ "Combat Vision", "file", "DamageReport" },
	{ "Combat Vision", "prefix", "ActiveEvent" },
	{ "Heal Vision", "has", "Heal Vision" },
	{ "Heal Vision", "has", "HealVision" },
	{ "Mana Vision", "has", "Mana Vision" },
	{ "Mana Vision", "file", "ManaVision" },
	{ "Range Vision", "file", "RangeLooks" },
	{ "Range Vision", "file", "RangeHint" },
	{ "Range Vision", "file", "RangeHintStyle" },
	{ "Range Vision", "file", "RangeArrive" },
	{ "Range Vision", "file", "RangeMarks" },
	{ "Range Vision", "file", "RangeYards" },
	{ "Range Vision", "file", "RangeStage" },
	{ "Range Vision", "file", "RangePage" },
	{ "Other Visions", "file", "EmoteVision" },
	{ "Other Visions", "file", "EmotePage" },
	{ "Other Visions", "file", "TeleportVision" },
	{ "Other Visions", "file", "DeathVision" },
	{ "Other Visions", "file", "BreathVision" },
	{ "Other Visions", "file", "ZoneCard" },
	{ "Other Visions", "file", "RollPage" },
	{ "Other Visions", "prefix", "Visions/" },
	{ "Other Visions", "prefix", "Atmosphere/TeleportVision" },
	{ "Other Visions", "exact", "DeathCinematicWanted" },
	-- Quest tracker and quest looks
	{ "Quest tracker", "prefix", "quest focus" },
	{ "Quest tracker", "exact", "QuestFocusTick" },
	{ "Quest tracker", "has", "Quest givers" },
	{ "Quest tracker", "file", "QuestStandIn" },
	{ "Quest tracker", "file", "QuestGlow" },
	{ "Quest tracker", "file", "QuestMobs" },
	{ "Quest tracker", "file", "QuestMarks" },
	{ "Quest tracker", "file", "QuestSense" },
	{ "Quest tracker", "file", "QuestPage" },
	{ "Quest tracker", "file", "QuestTalk" },
	{ "Quest tracker", "file", "QuestTrackerStyle" },
	{ "Quest tracker", "file", "QuestItemStyle" },
	-- Minimap
	{ "Minimap", "prefix", "Minimap" },
	{ "Minimap", "prefix", "minimap" },
	{ "Minimap", "exact", "IsMinimapRevealed" },
	{ "Minimap", "exact", "UpdateMinimapButton" },
	{ "Minimap", "file", "NodeSweep" },
	{ "Minimap", "file", "MinimapStyle" },
	{ "Minimap", "file", "MinimapButton" },
	{ "Minimap", "file", "QuestieMinimap" },
	-- Chat and bubbles
	{ "Chat", "prefix", "Chat" },
	{ "Chat", "prefix", "chat" },
	{ "Chat", "prefix", "Server message" },
	{ "Chat", "file", "Chat" },
	{ "Chat", "file", "ChatCopy" },
	{ "Chat", "file", "ChatStyle" },
	{ "Chat", "file", "Bubbles" },
	-- Tooltips
	{ "Tooltips", "prefix", "Tooltip" },
	{ "Tooltips", "exact", "UpdateTooltip" },
	{ "Tooltips", "file", "TooltipParts" },
	{ "Tooltips", "file", "TooltipStyle" },
	-- Unit and raid frames
	{ "Unit frames", "prefix", "Unit " },
	{ "Unit frames", "prefix", "UnitStyle" },
	{ "Unit frames", "prefix", "UnitTheme" },
	{ "Unit frames", "prefix", "Raid frame" },
	{ "Unit frames", "prefix", "Party frame" },
	{ "Unit frames", "prefix", "Health/power" },
	{ "Unit frames", "exact", "RefreshUnitStyle" },
	{ "Unit frames", "exact", "ApplyUnitFrameParts" },
	{ "Unit frames", "exact", "RefreshRaidStyle" },
	{ "Unit frames", "prefix", "UNIT_AURA" },
	{ "Unit frames", "file", "UnitStyle" },
	{ "Unit frames", "file", "UnitFrameParts" },
	{ "Unit frames", "file", "UnitFrameWatch" },
	{ "Unit frames", "file", "UnitFrameCopy" },
	{ "Unit frames", "file", "UnitAuraLift" },
	{ "Unit frames", "file", "RaidStyle" },
	-- Combat text, personal resources, cursor
	{ "Combat text", "prefix", "Combat text" },
	{ "Combat text", "file", "CombatTextStyle" },
	{ "Combat text", "file", "CombatTextTexts" },
	{ "Personal resources", "prefix", "Personal mana" },
	{ "Personal resources", "file", "PersonalMana" },
	{ "Personal resources", "file", "PersonalManaCost" },
	{ "Personal resources", "file", "PersonalManaText" },
	{ "Personal resources", "file", "PersonalResources" },
	{ "Personal resources", "file", "SelfTextStyle" },
	{ "Personal resources", "file", "PersonalStyle" },
	{ "Cursor", "file", "CursorHide" },
	-- Visual effects and music
	{ "Music", "exact", "UpdateMusic" },
	{ "Music", "file", "Music" },
	{ "Visual effects", "exact", "UpdateTint" },
	{ "Visual effects", "exact", "UpdateLetterbox" },
	{ "Visual effects", "prefix", "Depth of field" },
	{ "Visual effects", "file", "Tint" },
	{ "Visual effects", "file", "Caves" },
	{ "Visual effects", "file", "Letterbox" },
	{ "Visual effects", "file", "WeatherFX" },
	{ "Visual effects", "file", "AtmosphereDemos" },
	{ "Visual effects", "file", "ScreenEffects" },
	{ "Visual effects", "file", "Holidays" },
	{ "Visual effects", "file", "Focus" },
	{ "Visual effects", "file", "TintStyle" },
	{ "Visual effects", "file", "VisualsPages" },
	-- Fading UI (the frames pass: what fades every managed frame)
	{ "Fading UI", "prefix", "frames pass" },
	{ "Fading UI", "prefix", "combat list" },
	{ "Fading UI", "prefix", "Frames" },
	{ "Fading UI", "exact", "UpdateFrames" },
	{ "Fading UI", "exact", "UpdateFadingFrames" },
	{ "Fading UI", "exact", "UpdateEntryClicks" },
	{ "Fading UI", "exact", "GetCombatShownFrames" },
	{ "Fading UI", "exact", "SetEntryAlpha" },
	{ "Fading UI", "exact", "SetFrameAlpha" },
	{ "Fading UI", "exact", "IsEntryHovered" },
	{ "Fading UI", "exact", "HoverProbe" },
	{ "Fading UI", "exact", "BuildManagedList" },
	{ "Fading UI", "exact", "BuildManagedListStep" },
	{ "Fading UI", "exact", "FramesWatch" },
	{ "Fading UI", "exact", "Detached parts walk" },
	{ "Fading UI", "exact", "Find found frames" },
	{ "Fading UI", "exact", "Clash finder hook" },
	{ "Fading UI", "file", "Frames" },
	{ "Fading UI", "file", "FadeDetached" },
	{ "Fading UI", "file", "FrameGuess" },
	{ "Fading UI", "file", "Effects" },
	-- Look (Style pages), quality of life, other addons, profiles
	{ "Look (Style)", "prefix", "Style/" },
	{ "Look (Style)", "prefix", "StyleOverride" },
	{ "Look (Style)", "prefix", "StyleLook" },
	{ "Look (Style)", "prefix", "StyleOn" },
	{ "Look (Style)", "prefix", "StyleTexture" },
	{ "Look (Style)", "exact", "SetBarTexture" },
	{ "Look (Style)", "exact", "SetTextShadow" },
	{ "Look (Style)", "exact", "RecolorOf" },
	{ "Look (Style)", "file", "StyleOverrides" },
	{ "Look (Style)", "file", "GeneralStyle" },
	{ "Look (Style)", "file", "ActionBarStyle" },
	{ "Look (Style)", "file", "XpBarStyle" },
	{ "Look (Style)", "file", "SwingTimerStyle" },
	{ "Look (Style)", "file", "DamageMeterStyle" },
	{ "Look (Style)", "file", "InterfaceRecolor" },
	{ "Look (Style)", "file", "StyleDemos" },
	{ "Quality of life", "prefix", "QoL/" },
	{ "Quality of life", "prefix", "Campfire" },
	{ "Quality of life", "file", "XpLeft" },
	{ "Other addon support", "prefix", "Support/" },
	{ "Other addon support", "file", "QuestieTracker" },
	{ "Profiles and welcome", "prefix", "Profiles/" },
	{ "Profiles and welcome", "file", "Welcome" },
	{ "Profiles and welcome", "file", "ShowMe" },
	{ "Profiles and welcome", "exact", "OpenOptions" },
	{ "Fading UI", "prefix", "UI/" },
}

-- The file name in a label ("Camera/Director.lua timer" -> "Director"), nil if none.
local function FileOf(label)
	return label:match("([%w_]+)%.lua")
end

local cache = {}

-- The feature a label belongs to, or nil (unmapped).
function ns.ProfileFeature(label)
	local hit = cache[label]
	if hit ~= nil then return hit or nil end
	local name = label:gsub("^ns%.", "")
	local file = FileOf(name)
	local found
	for i = 1, #RULES do
		local rule = RULES[i]
		local kind, text = rule[2], rule[3]
		if kind == "exact" then
			if name == text then found = rule[1] end
		elseif kind == "prefix" then
			if name:sub(1, #text) == text then found = rule[1] end
		elseif kind == "has" then
			if name:find(text, 1, true) then found = rule[1] end
		elseif kind == "file" then
			if file == text then found = rule[1] end
		elseif kind == "fileend" then
			if file and #file > #text and file:sub(-#text) == text then found = rule[1] end
		end
		if found then break end
	end
	cache[label] = found or false
	return found
end

-- (Rules a test or a new label can't see: the table itself, for the offline check.)
ns.ProfileFeatureRules = RULES

local TICK = "Update tick"

-- A recording's summary (ns.lastProfile: sections in ms a frame, each with its
-- biggest parts) as features: { { name, ms, parts = { { name, ms } ... } } ... },
-- biggest first, "Shared engine" and "Unmapped" last and flagged; and the total.
-- The update tick is split by its parts (the frames pass, the plates, the cooldown
-- icons...); what its parts don't name stays with the shared engine, as one row
-- "Update tick: its own code and small parts".
function ns.ProfileRollup(summary)
	local byName, list = {}, {}
	local approx = false
	local function Feature(name)
		local f = byName[name]
		if not f then
			f = { name = name, ms = 0, parts = {}, shared = name == SHARED, unmapped = name == "Unmapped" }
			byName[name] = f
			list[#list + 1] = f
		end
		return f
	end
	local function Put(label, ms)
		local f = Feature(ns.ProfileFeature(label) or "Unmapped")
		f.ms = f.ms + ms
		f.parts[#f.parts + 1] = { name = label, ms = ms }
	end
	for _, section in ipairs(summary.sections or {}) do
		if section.name == TICK and section.children and #section.children > 0 then
			-- (Each part's own time: what none of its own parts covers, Profiler.lua kidMs, so
			-- nothing is counted twice and the rows add up to the tick. A recording saved
			-- before that has none: its parts overlap, the page says so, and a deep
			-- recording's "ns.X" is the same call as "X", counted once.)
			local named, seen = 0, {}
			for _, child in ipairs(section.children) do
				seen[child.name] = true
				if child.own == nil then approx = true end
			end
			for _, child in ipairs(section.children) do
				local twin = child.own == nil and child.name:sub(1, 3) == "ns." and seen[child.name:sub(4)] -- utf8: ascii (a prefix test)
				if not twin then
					local ms = child.own or child.ms
					if ms > 0 then Put(child.name, ms) end
					named = named + ms
				end
			end
			local rest = section.own or (section.ms - named)
			if rest > 0 then
				Put("Update tick: its own code and small parts", rest)
			end
		else
			Put(section.name, section.ms)
		end
	end
	for _, f in ipairs(list) do
		table.sort(f.parts, function(a, b) return a.ms > b.ms or (a.ms == b.ms and a.name < b.name) end)
	end
	table.sort(list, function(a, b)
		local ra, rb = ns.ProfileFeatureRank(a), ns.ProfileFeatureRank(b)
		if ra ~= rb then return ra < rb end
		return a.ms > b.ms or (a.ms == b.ms and a.name < b.name)
	end)
	return list, summary.total, approx
end

-- One timer's ms a frame in a recording, wherever it ran: a section of its own, a part of
-- the update tick (its own time, as the roll-up counts it) or a part of another section
-- (the Plate names loop: ns.PerfPaced's wrapper is the section, the timer inside it). The
-- places added up; nil when it isn't in the recording. For the Performance mode tab, once
-- a recording. A Detailed recording names a function on ns "ns.<label>": the same timer.
-- Both as parts of one section are one call inside the other: added up only by own time.
function ns.ProfilePartCost(summary, label)
	local deep = "ns." .. label
	local ms = 0
	for _, section in ipairs(summary.sections or {}) do
		if section.name == label or section.name == deep then
			ms = ms + section.ms
		else
			local plain, twin
			for _, child in ipairs(section.children or {}) do
				if child.name == label then plain = child elseif child.name == deep then twin = child end
			end
			local own = section.name == TICK
			if plain then ms = ms + (own and plain.own or plain.ms) end
			if twin and (not plain or (own and twin.own)) then ms = ms + (own and twin.own or twin.ms) end
		end
	end
	return ms > 0 and ms or nil
end

-- Where a feature sorts: the features, then the shared engine, then what no rule names.
function ns.ProfileFeatureRank(feature)
	return feature.unmapped and 2 or (feature.shared and 1 or 0)
end
